;;; Allocator hooks of the diffusion LD_PRELOAD audit. They count calls of 7 families (0 malloc, 1 calloc, 2 realloc,
;;; 3 posix_memalign, 4 aligned_alloc, 5 mmap, 6 sbrk) in the armed CUDA Graph replay window, except calls from
;;; libcuda and libcupti. build_interpose.aln joins this file to ../rt_aln/engines/engine_diffusion_interpose.als, which
;;; holds the policy, and adds the thunks: every exported function enters here through one, with its return address.
;;;
;;; A hook runs before the C library has started, inside malloc and on any thread, so nothing here may allocate. While
;;; dlsym looks up the real functions it calls back into the hooks, which then serve small blocks from ad_pool.
;;;
;;; Two limits are those of the C version. The pool doesn't record the size of a block, so a realloc that grows one also
;;; copies bytes of the blocks after it, up to the end of the pool. And a child that is forked while another thread looks
;;; up the functions waits in its first allocation for a thread that it doesn't have.

(extern-leaf c_dlsym "dlsym" ((handle i64) (name i64)) -> i64)
(extern-leaf c_dladdr "dladdr" ((addr i64) (info i64)) -> i32)
(extern-leaf c_strlen "strlen" ((s i64)) -> i64)
;; __errno_location, a name that a leaf can't import directly.
(extern-leaf ad_errno_at () -> i64)
;; Calls fn with six argument words. The word that a shorter function doesn't expect is harmless.
(extern-leaf ad_call ((fn i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
;; Address of this thread's block: the hook depth in 4 bytes, and at 8 the 32 bytes of a Dl_info.
(extern-leaf ad_tls () -> i64)
;; Address of ad_pool as a number, which is what callers of malloc get.
(extern-leaf ad_pool_at () -> i64)
;; Address of the C library's name of function i of ad_real.
(extern-leaf ad_name ((i i64)) -> i64)

;; State words of the policy, the bootstrap pool, and the real functions: the 7 families in order, then free.
(static-buf ad_state 128 :align 64 :export)
(static-buf ad_pool 65536 :align 64 :export)
(static-buf ad_real 64 :align 64)

(def- as_words ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- as_bytes ((addr i64)) -> (values (ptr u8 mut) i64) (return (values addr 0)))
(def- word_at ((addr i64)) -> i64
  (let ((word (slice u8) (slice-from-addr addr 4))) (return (load-u32 word 0))))
(def- set_word ((addr i64) (v i64)) -> void
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_words addr) (ptr-put-u32! p z (bit-and v 0xffffffff))))

;; Nonzero while this thread is inside a hook.
(def- depth () -> i64 (return (call-leaf word_at (call-leaf ad_tls))))
(def- deepen ((by i64)) -> void
  (let ((tls i64 (call-leaf ad_tls))) (call-leaf set_word tls (+ (call-leaf word_at tls) by))))

(def- errno_get () -> i64 (return (call-leaf word_at (call-leaf ad_errno_at))))
(def- errno_set ((v i64)) -> void (call-leaf set_word (call-leaf ad_errno_at) v))

;; Real function i, or 0.
(def- real ((i i64)) -> i64 (return (load-u64 ad_real (* i 8))))
;; Calls real function i one level deeper, so that a hook it enters doesn't count again.
(def- call_real ((i i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64
  (call-leaf deepen 1)
  (let ((r i64 (call-leaf ad_call (call-leaf real i) a0 a1 a2 a3 a4 a5)))
    (call-leaf deepen -1)
    (return r)))

;; Looks up the real functions once. Other threads wait for the first one. dlsym may change errno, so it is restored.
(def- resolve () -> void
  (let ((saved i64 (call-leaf errno_get)) (i i64 0))
    (if (!= (call-leaf ad_ia_init_state ad_state) 2)
      (if (!= (call-leaf ad_ia_init_begin ad_state) 0)
        (progn
          (call-leaf deepen 1)
          (while (< i 8)
            (put-u64! ad_real (* i 8) (call-leaf c_dlsym -1 (call-leaf ad_name i))) ;; -1 is RTLD_NEXT
            (set! i (+ i 1)))
          (call-leaf deepen -1)
          (call-leaf ad_ia_init_done ad_state))
        (while (!= (call-leaf ad_ia_init_state ad_state) 2))))
    (call-leaf errno_set saved)))

;; True (1) if dladdr finds the code address ra in libcuda or libcupti.
(def- from_driver ((ra i64)) -> i64
  (let* ((info i64 (+ (call-leaf ad_tls) 8)) (found i64 (call-leaf c_dladdr ra info)))
    (if (= found 0) (return 0))
    (let ((name i64 (bit-or (call-leaf word_at info) (shl (call-leaf word_at (+ info 4)) 32)))) ;; dli_fname
      (if (= name 0) (return 0))
      (let ((path (slice u8) (slice-from-addr name (call-leaf c_strlen name))))
        (return (call-leaf ad_ia_is_driver_lib path))))))

;; Counts a call of family fam from ra while armed. errno is restored, because dladdr may change it.
(def- record ((fam i64) (ra i64)) -> void
  (if (= (call-leaf ad_ia_armed ad_state) 0) (return))
  (if (!= (call-leaf depth) 0) (return))
  (let ((saved i64 (call-leaf errno_get)))
    (call-leaf deepen 1)
    (let ((skip i64 (call-leaf from_driver ra)))
      (call-leaf deepen -1)
      (if (= skip 0) (call-leaf ad_ia_hit ad_state fam)))
    (call-leaf errno_set saved)))

;; Offset of p in the bootstrap pool, or -1.
(def- pool_off ((p i64)) -> i64 (return (call-leaf ad_ia_pool_off (call-leaf ad_pool_at) p 65536)))

;; What family fam returns when it can't serve a call. posix_memalign returns ENOMEM and leaves errno alone, mmap sets
;; ENOSYS, and the others set ENOMEM.
(def- refuse ((fam i64)) -> i64
  (if (= fam 3) (return 12))
  (call-leaf errno_set (if (= fam 5) 38 12))
  (return (if (>= fam 5) -1 0)))

;; Carves n bytes from the pool.
(def- boot_alloc ((n i64)) -> i64
  (let ((off i64 (call-leaf ad_ia_boot_alloc ad_state n 65536)))
    (if (< off 0) (return (call-leaf refuse 0)))
    (return (+ (call-leaf ad_pool_at) off))))

;; Serves a call that dlsym makes during the lookup. The pool is zeroed and never reused, which is enough for calloc,
;; and realloc can only move pool blocks. The other families have no fallback.
(def- boot ((fam i64) (a0 i64) (a1 i64)) -> i64
  (cond
    ((= fam 0) (return (call-leaf boot_alloc a0)))
    ((= fam 1)
     (let ((n i64 (call-leaf ad_ia_calloc_bytes a0 a1)))
       (return (if (< n 0) (call-leaf refuse 1) (call-leaf boot_alloc n)))))
    ((!= fam 2) (return (call-leaf refuse fam)))
    ((= a0 0) (return (call-leaf boot_alloc a1))))
  (let ((from i64 (call-leaf pool_off a0)))
    (if (< from 0) (return (call-leaf refuse 2)))
    (if (= a1 0) (return 0))
    (let ((new i64 (call-leaf boot_alloc a1)))
      (if (!= new 0) (call-leaf ad_ia_boot_copy ad_pool from (call-leaf pool_off new) a1))
      (return new))))

;; Moves the pool block at offset from to n bytes of the real heap, after the lookup.
(def- leave_pool ((from i64) (n i64)) -> i64
  (if (= n 0) (return 0))
  (let ((new i64 (if (= (call-leaf real 0) 0) 0 (call-leaf call_real 0 n 0 0 0 0 0))))
    (if (= new 0) (return (call-leaf refuse 2)))
    (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_bytes new)
      (call-leaf ad_ia_pool_copy_out p (if (u< n 65536) n 65536) ad_pool from))
    (return new)))

;; malloc, calloc, realloc, posix_memalign, aligned_alloc, mmap and sbrk: family fam, called from ra.
(def ad_hook ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (ra i64) (fam i64)) -> i64
  (if (!= (call-leaf ad_ia_init_state ad_state) 2)
    (progn
      (if (!= (call-leaf depth) 0) (return (call-leaf boot fam a0 a1)))
      (call-leaf resolve)))
  (call-leaf record fam ra)
  (if (and (= fam 2) (!= a0 0))
    (let ((from i64 (call-leaf pool_off a0)))
      (if (>= from 0) (return (call-leaf leave_pool from a1)))))
  (if (= (call-leaf real fam) 0) (return (call-leaf refuse fam)))
  (return (call-leaf call_real fam a0 a1 a2 a3 a4 a5)))

;; free. Pool blocks stay, and a block that dlsym frees during the lookup is lost.
(def ad_s_free ((p i64)) -> void
  (if (or (= p 0) (>= (call-leaf pool_off p) 0)) (return))
  (if (!= (call-leaf ad_ia_init_state ad_state) 2)
    (progn
      (if (!= (call-leaf depth) 0) (return))
      (call-leaf resolve)))
  (if (!= (call-leaf real 7) 0) (call-leaf call_real 7 p 0 0 0 0 0)))

;; The audit's own functions: open the window, close it, and hits of a family or, for any other number, of all 7.
(def ad_s_reset_and_arm () -> void
  (call-leaf resolve)
  (call-leaf ad_ia_arm ad_state))
(def ad_s_disarm () -> void (call-leaf ad_ia_disarm ad_state))
(def ad_s_hits ((family i32)) -> u64 (return (call-leaf ad_ia_hits ad_state family)))
