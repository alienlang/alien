;;; tests/ml/ffi/cuda_leaves/pure_drivers/etbe_mocks.als -- What the runtime sees around the ETBE dispatcher: a clock of whole
;;; seconds, an allocator and a file system with injected failures, and a recording CUDA and NCCL driver.
;;; The runtime reaches the h_* leaves through compiler flags that rename its calls, and the d_* leaves through its driver tables.
;;; Unloading and freeing always succeed, because the runtime ignores their results.

(extern-leaf c_errno_at "etbe_errno_at" () -> i64)
(extern-leaf c_getspecific "pthread_getspecific" ((k i64)) -> i64)
(extern-leaf c_setspecific "pthread_setspecific" ((k i64) (v i64)) -> i64)
(extern-leaf c_fsync "fsync" ((fd i64)) -> i64)
(extern-leaf c_close "close" ((fd i64)) -> i64)

;; ---- Libc of the runtime ----

;; Every thread reads whole seconds that advance by one, so that times are the same in every run and exact.
(def h_clock ((id i64) (ts i64)) -> i64
  (let* ((k i64 (call-leaf gget (offsetof G clock_key))) (s i64 (+ (call-leaf c_getspecific k) 1)))
    (call-leaf c_setspecific k s)
    (call-leaf st64 ts s)
    (call-leaf st64 (+ ts 8) 0)
    (return 0)))

;; Allocations of the request thread are numbered, and one of them can fail.
(def- out_of_memory () -> i64
  (if (= (call-leaf on_main) 0) (return 0))
  (let ((n i64 (+ (call-leaf gget (offsetof G allocs)) 1)))
    (call-leaf gset (offsetof G allocs) n)
    (return (if (= n (call-leaf gget (offsetof G oom))) 1 0))))
(def h_malloc ((n i64)) -> i64
  (if (= (call-leaf out_of_memory) 1) (return 0))
  (return (call-leaf c_malloc n)))
(def h_calloc ((k i64) (n i64)) -> i64
  (if (= (call-leaf out_of_memory) 1) (return 0))
  (return (call-leaf c_calloc k n)))
(def h_realloc ((p i64) (n i64)) -> i64
  (if (= (call-leaf out_of_memory) 1) (return 0))
  (return (call-leaf c_realloc p n)))

;; ENOSPC from fsync and EIO from close, after the file is closed.
(def h_fsync ((fd i64)) -> i64
  (if (= (call-leaf gget (offsetof G wfail)) 3) (progn (call-leaf st32 (call-leaf c_errno_at) 28) (return -1)))
  (return (call-leaf c_fsync fd)))
(def h_close ((fd i64)) -> i64
  (let ((r i64 (call-leaf c_close fd)))
    (if (= (call-leaf gget (offsetof G wfail)) 4) (progn (call-leaf st32 (call-leaf c_errno_at) 5) (return -1)))
    (return r)))

;; ---- CUDA: modules and kernels ----

;; Number this driver call and return its result.
(def- step () -> i64
  (let ((n i64 (+ (call-leaf gget (offsetof G calls)) 1)))
    (call-leaf gset (offsetof G calls) n)
    (return (if (= n (call-leaf gget (offsetof G fail))) 700 0))))
;; 1 when the call that step just numbered returns no module or kernel.
(def- nulled () -> i64
  (return (if (= (call-leaf gget (offsetof G calls)) (call-leaf gget (offsetof G null_at))) 1 0)))

(def- d_load ((m i64) (image i64) (n i64) (opts i64) (vals i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " load("))
      (call-leaf lg_c (if (= image (call-leaf gget (offsetof G ptx))) 49 48))
      (call-leaf lg_c 41)))
  (let ((r i64 (call-leaf step)))
    (call-leaf st64 m (if (= (call-leaf nulled) 1) 0 0x77))
    (return r)))
(def- d_unload ((m i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " unload(")) (call-leaf lg_p m) (call-leaf lg_c 41)))
  (return 0))

;; 1 when the text at p starts with the literal.
(def- starts ((p i64) (s (slice u8))) -> i64
  (let ((i i64 0))
    (while (< i (len s)) (if (!= (call-leaf ld8 (+ p i)) (at s i)) (return 0)) (set! i (+ i 1)))
    (return 1)))
;; The number at p, or -1 when there is no digit.
(def- number ((p i64)) -> i64
  (let ((v i64 0) (c i64 (- (call-leaf ld8 p) 48)))
    (if (u>= c 10) (return -1))
    (while (u< c 10)
      (set! v (+ (* v 10) c))
      (set! p (+ p 1))
      (set! c (- (call-leaf ld8 p) 48)))
    (return v)))
;; Position after the digits at p.
(def- after_number ((p i64)) -> i64
  (while (u< (- (call-leaf ld8 p) 48) 10) (set! p (+ p 1)))
  (return p))
;; Size of the parameter declared at p: ".param .align A .b8 NAME[N]" has N bytes, ".param .u64 NAME" 8 and any other 4.
(def- param_size ((p i64)) -> i64
  (let ((q i64 0) (n i64 -1))
    (if (= (call-leaf starts p (bytes ".param .align ")) 1)
      (progn
        (set! q (call-leaf after_number (+ p 14)))
        (if (= (call-leaf starts q (bytes " .b8 ")) 1)
          (progn
            (set! q (call-leaf c_strchr q 91))
            (if (!= q 0) (set! n (call-leaf number (+ q 1))))))))
    (if (>= n 0) (return n))
    (return (if (= (call-leaf starts (+ p 9) (bytes "64 ")) 1) 8 4))))

;; A kernel whose parameter sizes come from its declaration in the PTX.
(def- new_kernel ((name i64)) -> i64
  (let ((n i64 (call-leaf c_strlen name)) (key i64 0) (p i64 0) (e i64 0) (q i64 0) (param i64 0) (k i64 0) (i i64 0)
        (nfn i64 (call-leaf gget (offsetof G nfn))))
    (if (or (>= n 64) (>= nfn 64)) (call-leaf die (bytes "kernel name or table size")))
    (set! key (call-leaf alloc (+ n 9)))
    (call-leaf put_cstr key (bytes ".entry "))
    (call-leaf c_memcpy (+ key 7) name n)
    (call-leaf put_cstr (+ key (+ n 7)) (bytes "("))
    (set! p (call-leaf c_strstr (call-leaf gget (offsetof G ptx)) key))
    (if (= p 0) (call-leaf die (bytes "kernel without a declaration")))
    (set! e (call-leaf c_strchr (+ p (+ n 8)) 41))
    (if (= e 0) (call-leaf die (bytes "kernel declaration without an end")))
    (call-leaf c_free key)
    (set! k (call-leaf zalloc (sizeof Kernel)))
    (call-leaf c_memcpy k name n)
    (set! param (call-leaf cstr (bytes ".param ")))
    (set! q (call-leaf c_strstr p param))
    (while (and (!= q 0) (u< q e))
      (if (>= i (countof Kernel size)) (call-leaf die (bytes "kernel with too many parameters")))
      (call-leaf st64 (+ k (+ (offsetof Kernel size) (* i 8))) (call-leaf param_size q))
      (set! i (+ i 1))
      (set! q (call-leaf c_strstr (+ q 1) param)))
    (call-leaf c_free param)
    (call-leaf st64 (+ k (offsetof Kernel n)) i)
    (call-leaf gset (+ (offsetof G fns) (* nfn 8)) k)
    (call-leaf gset (offsetof G nfn) (+ nfn 1))
    (return k)))
(def- lg_fn ((i i64)) -> i64
  (if (= (call-leaf logging) 0) (return 0))
  (call-leaf lg_s (bytes " fn"))
  (return (call-leaf lg_u i)))
(def- kernel_at ((i i64)) -> i64 (return (call-leaf gget (+ (offsetof G fns) (* i 8)))))
(def- d_getfn ((f i64) (m i64) (name i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf gget (offsetof G nfn))) (r i64 0))
    (if (!= m 0x77) (call-leaf die (bytes "kernel lookup in a module that nobody loaded")))
    (while (< i n)
      (if (= (call-leaf c_int (call-leaf c_strcmp (call-leaf kernel_at i) name)) 0)
        (progn
          (set! r (call-leaf step))
          (call-leaf st64 f (if (= (call-leaf nulled) 1) 0 (call-leaf kernel_at i)))
          (call-leaf lg_fn i)
          (return r)))
      (set! i (+ i 1)))
    (call-leaf st64 f (call-leaf new_kernel name))
    (call-leaf lg_fn n)
    (return (call-leaf step))))

;; Log the parameters behind the array p: a digest of each one that is larger than 8 bytes, and the value of the others.
(def- lg_params ((k i64) (p i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf ld64 (+ k (offsetof Kernel n)))) (size i64 0) (a i64 0))
    (while (< i n)
      (set! size (call-leaf ld64 (+ k (+ (offsetof Kernel size) (* i 8)))))
      (set! a (call-leaf ld64 (+ p (* i 8))))
      (call-leaf lg_c 32)
      (call-leaf lg_x (cond ((> size 8) (call-leaf digest a size)) ((= size 8) (call-leaf ld64 a)) (else (call-leaf ld32 a))))
      (set! i (+ i 1)))
    (return 0)))
(def- lg_dims ((a i64) (b i64) (c i64)) -> i64
  (call-leaf lg_u (call-leaf c_uint a))
  (call-leaf lg_cu (call-leaf c_uint b))
  (return (call-leaf lg_cu (call-leaf c_uint c))))
;; 1 when k is a handle that a lookup returned.
(def- known_kernel ((k i64)) -> i64
  (let ((i i64 0) (n i64 (call-leaf gget (offsetof G nfn))))
    (while (< i n) (if (= (call-leaf kernel_at i) k) (return 1)) (set! i (+ i 1)))
    (return 0)))
(def- d_launch ((k i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (smem i64) (s i64) (p i64) (extra i64)) -> i64
  (if (= (call-leaf known_kernel k) 0) (call-leaf die (bytes "launch of a handle that no lookup returned")))
  (if (!= extra 0) (call-leaf die (bytes "launch with extra options")))
  (if (= (call-leaf gget (offsetof G plain)) 1) (call-leaf st64 (+ k (offsetof Kernel used)) 1))
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_c 32) (call-leaf lg_z k) (call-leaf lg_c 40)
      (call-leaf lg_dims gx gy gz) (call-leaf lg_c 47) (call-leaf lg_dims bx by bz)
      (call-leaf lg_s (bytes " sm=")) (call-leaf lg_u (call-leaf c_uint smem))
      (call-leaf lg_s (bytes " s=")) (call-leaf lg_p s)
      (call-leaf lg_params k p)
      (call-leaf lg_c 41)))
  (return (call-leaf step)))

;; ---- CUDA: memory ----

(def- d_set32 ((d i64) (v i64) (n i64) (s i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " m32(")) (call-leaf lg_x d) (call-leaf lg_cu (call-leaf c_uint v)) (call-leaf lg_cu n)
      (call-leaf lg_c 44) (call-leaf lg_p s) (call-leaf lg_c 41)))
  (return (call-leaf step)))
;; Device addresses are far from every host block, 256 MiB apart.
(def- d_alloc ((p i64) (n i64)) -> i64
  (let ((k i64 (+ (call-leaf gget (offsetof G nalloc)) 1)))
    (call-leaf gset (offsetof G nalloc) k)
    (call-leaf st64 p (+ 0x500000000000 (* k 0x10000000)))
    (if (= (call-leaf logging) 1)
      (progn (call-leaf lg_s (bytes " alloc(")) (call-leaf lg_u n) (call-leaf lg_c 41)))
    (return (call-leaf step))))
(def- d_free ((p i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " free(")) (call-leaf lg_x p) (call-leaf lg_c 41)))
  (return 0))
(def- d_h2d ((d i64) (s i64) (n i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " h2d(")) (call-leaf lg_x d) (call-leaf lg_cu n) (call-leaf lg_c 44)
      (call-leaf lg_x (call-leaf digest s (if (u> n 65536) 65536 n))) (call-leaf lg_c 41)))
  (return (call-leaf step)))
;; Fills up to 4 MiB with a pattern that depends on the source and the size. Four bytes are the number 3, a count of rows.
(def- d_d2h ((d i64) (s i64) (n i64) (q i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " d2h(")) (call-leaf lg_x s) (call-leaf lg_cu n) (call-leaf lg_c 44) (call-leaf lg_p q)
      (call-leaf lg_c 41)))
  (let ((m i64 (if (u> n 4194304) 4194304 n)) (i i64 0) (base i64 (+ (shr s 8) n)))
    (if (> m 0)
      (let-mv ((b (ptr u8 mut)) (z i64)) (call-leaf as_u8 d)
        (while (< i m)
          (ptr-put-u8! b i (bit-and (+ (* i 7) base) 255))
          (set! i (+ i 1)))))
    (if (= n 4) (call-leaf st32 d 3))
    (return (call-leaf step))))
(def- d_d2d ((d i64) (s i64) (n i64) (q i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " d2d(")) (call-leaf lg_x d) (call-leaf lg_c 44) (call-leaf lg_x s) (call-leaf lg_cu n)
      (call-leaf lg_c 44) (call-leaf lg_p q) (call-leaf lg_c 41)))
  (return (call-leaf step)))
;; Pinned host memory. The build exports both as cuMemHostAlloc and cuMemFreeHost, because the runtime finds them with dlsym.
(def d_host_alloc ((p i64) (n i64) (flags i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " hal(")) (call-leaf lg_u n) (call-leaf lg_cu (call-leaf c_uint flags)) (call-leaf lg_c 41)))
  (let ((r i64 (call-leaf step)))
    (call-leaf st64 p (if (= r 0) (call-leaf c_malloc n) 0))
    (return r)))
(def d_host_free ((p i64)) -> i64
  (if (= (call-leaf logging) 1) (call-leaf lg_s (bytes " hfree")))
  (call-leaf c_free p)
  (return 0))

;; ---- CUDA: streams and events ----

(def- d_sync ((s i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " sync(")) (call-leaf lg_p s) (call-leaf lg_c 41)))
  (return (call-leaf step)))
(def- d_query ((s i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " query(")) (call-leaf lg_p s) (call-leaf lg_c 41)))
  (return (call-leaf step)))
(def- d_event ((e i64) (flags i64)) -> i64
  (let ((k i64 (+ (call-leaf gget (offsetof G nev)) 1)))
    (if (= (call-leaf logging) 1)
      (progn (call-leaf lg_s (bytes " ev(")) (call-leaf lg_u (call-leaf c_uint flags)) (call-leaf lg_c 41)))
    (call-leaf gset (offsetof G nev) k)
    (call-leaf st64 e (+ 0x90 k))
    (return (call-leaf step))))
(def- d_record ((e i64) (s i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " rec(")) (call-leaf lg_p e) (call-leaf lg_c 44) (call-leaf lg_p s) (call-leaf lg_c 41)))
  (return (call-leaf step)))
;; The snapshot writer waits for an event on a thread of its own.
(def- d_event_sync ((e i64)) -> i64
  (if (= (call-leaf on_main) 1) (return (call-leaf step)))
  (return (if (= (call-leaf gget (offsetof G wfail)) 1) 701 0)))
(def- d_event_free ((e i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " evdel(")) (call-leaf lg_p e) (call-leaf lg_c 41)))
  (return 0))
(def- d_wait ((s i64) (e i64) (flags i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn
      (call-leaf lg_s (bytes " wait(")) (call-leaf lg_p s) (call-leaf lg_c 44) (call-leaf lg_p e)
      (call-leaf lg_cu (call-leaf c_uint flags)) (call-leaf lg_c 41)))
  (return (call-leaf step)))
(def- d_stream ((s i64) (flags i64)) -> i64
  (let ((k i64 (+ (call-leaf gget (offsetof G nst)) 1)))
    (if (= (call-leaf logging) 1)
      (progn (call-leaf lg_s (bytes " stream(")) (call-leaf lg_u (call-leaf c_uint flags)) (call-leaf lg_c 41)))
    (call-leaf gset (offsetof G nst) k)
    (call-leaf st64 s (+ 0x31 k))
    (return (call-leaf step))))
(def- d_stream_free ((s i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " sdel(")) (call-leaf lg_p s) (call-leaf lg_c 41)))
  (return 0))
(def- d_context ((c i64)) -> i64 (return 0))

;; ---- NCCL ----

(def- nccl_step () -> i64 (return (if (= (call-leaf step) 0) 0 3)))
(def- n_start () -> i64
  (if (= (call-leaf logging) 1) (call-leaf lg_s (bytes " gs")))
  (return (call-leaf nccl_step)))
(def- n_end () -> i64
  (if (= (call-leaf logging) 1) (call-leaf lg_s (bytes " ge")))
  (return (call-leaf nccl_step)))
(def- lg_transfer ((b i64) (n i64) (type i64) (peer i64) (c i64) (s i64)) -> i64
  (call-leaf lg_p b) (call-leaf lg_cu n) (call-leaf lg_c 44) (call-leaf lg_d type) (call-leaf lg_c 44)
  (call-leaf lg_d peer) (call-leaf lg_c 44) (call-leaf lg_p c) (call-leaf lg_c 44) (call-leaf lg_p s)
  (return (call-leaf lg_c 41)))
(def- n_send ((b i64) (n i64) (type i64) (peer i64) (c i64) (s i64)) -> i64
  (if (= (call-leaf logging) 1) (progn (call-leaf lg_s (bytes " send(")) (call-leaf lg_transfer b n type peer c s)))
  (return (call-leaf nccl_step)))
(def- n_recv ((b i64) (n i64) (type i64) (peer i64) (c i64) (s i64)) -> i64
  (if (= (call-leaf logging) 1) (progn (call-leaf lg_s (bytes " recv(")) (call-leaf lg_transfer b n type peer c s)))
  (return (call-leaf nccl_step)))
(def- n_abort ((c i64)) -> i64
  (if (= (call-leaf logging) 1)
    (progn (call-leaf lg_s (bytes " abort(")) (call-leaf lg_p c) (call-leaf lg_c 41)))
  (return 0))
(def- n_async_error ((c i64) (r i64)) -> i64 (return (call-leaf st32 r 0)))

;; ---- Addresses, in the order of the struct-layout Mock in etbe_requests.als ----

(static-data mocks (array u64 26)
  ((leaf-addr d_load) (leaf-addr d_unload) (leaf-addr d_getfn) (leaf-addr d_launch) (leaf-addr d_set32) (leaf-addr d_context)
   (leaf-addr d_alloc) (leaf-addr d_free) (leaf-addr d_h2d) (leaf-addr d_d2h) (leaf-addr d_d2d) (leaf-addr d_sync)
   (leaf-addr d_event) (leaf-addr d_record) (leaf-addr d_event_sync) (leaf-addr d_event_free) (leaf-addr d_wait)
   (leaf-addr d_stream) (leaf-addr d_stream_free) (leaf-addr n_start) (leaf-addr n_end) (leaf-addr n_send) (leaf-addr n_recv)
   (leaf-addr n_abort) (leaf-addr n_async_error) (leaf-addr d_query)) :ro)
;; Address of the mock at byte offset k of that layout.
(def etbe_mock ((k i64)) -> i64 (return (table-ref mocks (shr k 3))))
