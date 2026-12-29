;;; Hooks of the DW-GPU Gate Z preload library. Layer 1 counts host and CUDA allocations while armed and logs the first
;;; eight host callers. Layer 2, which is optional, counts allocations that CUPTI reports. build_gate_z.aln joins this
;;; file to ../rt_aln/engines/engine_dw_gpu_gate.als, which holds the accounting, and adds the thunks: every exported
;;; function enters here through one. The engine library links none of this.
;;;
;;; A hook runs inside malloc, on any thread and before the C library has started, so nothing here may allocate. dlsym may
;;; allocate during a lookup, and then it calls back into the hooks. calloc, and a malloc that is itself being looked up,
;;; then get a block of dw_boot. dlsym must not pass such a block to free or realloc: free isn't hooked, and the C library
;;; doesn't know the address. That was so in the C version too.

(extern-leaf c_dlsym "dlsym" ((handle i64) (name i64)) -> i64)
(extern-leaf c_dlopen "dlopen" ((name i64) (flags i32)) -> i64)
(extern-leaf c_dladdr "dladdr" ((addr i64) (info i64)) -> i32)
;; Calls fn with six argument words. The words that a shorter function doesn't expect are harmless.
(extern-leaf dw_call ((fn i64) (a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64)) -> i64)
;; Address of this thread's block: in 4 bytes how many lookups and calls of the gate itself it is inside, in the next 4 a
;; bit for each function that it is looking up, and at 8 a word or Dl_info that a C function fills in.
(extern-leaf dw_tls () -> i64)
;; __errno_location, a name that a leaf can't import directly.
(extern-leaf dw_errno_at () -> i64)
;; Address of string i of build_gate_z.aln: the hooks in order, then what cupti_init looks up, then "?".
(extern-leaf dw_name ((i i64)) -> i64)
;; Addresses of dw_boot, dw_bufs and the three CUPTI callbacks as numbers, for C to use.
(extern-leaf dw_boot_at () -> i64)
(extern-leaf dw_bufs_at () -> i64)
(extern-leaf dw_on_request_at () -> i64)
(extern-leaf dw_on_complete_at () -> i64)
(extern-leaf dw_on_call_at () -> i64)

;; State words of the accounting, and the real functions: the hooks in order, then CUPTI's next record, flush and drop.
(static-buf dw_state 256 :align 64)
(static-buf dw_real 256 :align 64)
;; Blocks for calls that dlsym makes during a lookup, how many bytes of them are taken, and the 4 CUPTI activity buffers of
;; 256 KiB.
(static-buf dw_boot 4096 :align 64 :export)
(static-buf dw_boot_used 8 :align 8)
(static-buf dw_bufs 1048576 :align 64 :export)

(def- as_words ((addr i64)) -> (values (ptr u32 mut) i64) (return (values addr 0)))
(def- as_longs ((addr i64)) -> (values (ptr u64 mut) i64) (return (values addr 0)))
(def- word_at ((addr i64)) -> i64
  (let ((word (slice u8) (slice-from-addr addr 4))) (return (load-u32 word 0))))
(def- long_at ((addr i64)) -> i64
  (let ((word (slice u8) (slice-from-addr addr 8))) (return (load-u64 word 0))))
(def- set_long ((addr i64) (v i64)) -> void
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_longs addr) (ptr-put-u64! p z v)))

(def- set_word ((addr i64) (v i64)) -> void
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_words addr) (ptr-put-u32! p z (bit-and v 0xffffffff))))

;; Nonzero while this thread is inside a lookup or a call of the gate itself. It is a depth, because a lookup can call a
;; function that needs a lookup of its own, and the end of that one must not end the outer one.
(def- inside () -> i64 (return (call-leaf word_at (call-leaf dw_tls))))
(def- deepen ((by i64)) -> void
  (let ((tls i64 (call-leaf dw_tls))) (call-leaf set_word tls (+ (call-leaf word_at tls) by))))
;; Bits of the functions that this thread is looking up.
(def- looking () -> i64 (return (call-leaf word_at (+ (call-leaf dw_tls) 4))))
(def- set_looking ((bits i64)) -> void (call-leaf set_word (+ (call-leaf dw_tls) 4) bits))
(def- errno_get () -> i64 (return (call-leaf word_at (call-leaf dw_errno_at))))
(def- errno_set ((v i64)) -> void (call-leaf set_word (call-leaf dw_errno_at) v))
;; Low half of a C int result, sign-extended.
(def- int ((v i64)) -> i64 (return (sar (shl v 32) 32)))
(def- state ((i i64)) -> i64 (return (call-leaf dw_gz_get dw_state i)))
;; Real function i, which is below 32, or 0.
(def- real ((i i64)) -> i64 (return (atomic-load-u64 dw_real (* (bit-and i 31) 8) :acquire)))
(def- set_real ((i i64) (fn i64)) -> void (atomic-store-u64! dw_real (* (bit-and i 31) 8) fn :release))

;; ---- Layer 1 ----

;; Bytes that host hook i was asked for.
(def- host_size ((i i64) (a0 i64) (a1 i64) (a2 i64)) -> i64
  (cond
    ((= i 1) (return (* a0 a1)))                                        ;; calloc
    ((= i 3) (return a2))                                               ;; posix_memalign
    ((or (= i 0) (= i 6) (= i 7)) (return a0)))                         ;; malloc, valloc, pvalloc
  (return a1))                                                          ;; realloc, aligned_alloc, memalign, mmap

;; What hook i returns when it can't serve a call. posix_memalign returns ENOMEM and leaves errno alone, mmap sets ENOSYS
;; and the other host functions ENOMEM. A CUDA function returns 3, CUDA's status for a missing initialization. The
;; diffusion audit and the VLM gate do the same.
(def- refuse ((i i64)) -> i64
  (if (> i 8) (return 3))
  (if (= i 3) (return 12))
  (call-leaf errno_set (if (= i 8) 38 12))
  (return (if (= i 8) -1 0)))

;; Takes a zeroed block of a0 bytes, or of a0 times a1 for calloc (i is 1), from dw_boot. Blocks are aligned to 16 and never
;; reused. Without enough room for all of it the call fails.
(def- boot_alloc ((i i64) (a0 i64) (a1 i64)) -> i64
  (if (and (= i 1) (!= a0 0) (u> a1 (udiv 4096 a0))) (return (call-leaf refuse i)))
  (let ((n i64 (if (= i 1) (* a0 a1) a0)))
    (if (u> n 4096) (return (call-leaf refuse i)))
    (let ((size i64 (if (= n 0) 16 (bit-and (+ n 15) -16))) (used i64 (atomic-load-u64 dw_boot_used 0 :acquire)))
      (while (<= (+ used size) 4096)
        (let ((prev i64 (atomic-cas-u64! dw_boot_used 0 used (+ used size))))
          (if (= prev used) (return (+ (call-leaf dw_boot_at) used)))
          (set! used prev)))
      (return (call-leaf refuse i)))))

;; Looks up real function i and returns it, or 0. dlsym may change errno, so it is restored.
(def- resolve ((i i64)) -> i64
  (let ((saved i64 (call-leaf errno_get)) (outer i64 (call-leaf looking)) (fn i64 0))
    (call-leaf set_looking (bit-or outer (shl 1 (bit-and i 31))))
    (call-leaf deepen 1)
    (set! fn (call-leaf c_dlsym -1 (call-leaf dw_name i)))              ;; -1 is RTLD_NEXT
    (call-leaf deepen -1)
    (call-leaf set_looking outer)
    (call-leaf set_real i fn)
    (call-leaf errno_set saved)
    (return fn)))

;; Hook i, called from ra: 0 to 8 are host functions, the others CUDA ones. Looks up the real function on the first call,
;; counts the call and forwards it. A call that dlsym makes during a lookup must not look the same function up again, so
;; dw_boot serves it if it can. A call without a real function counts too, but fails.
(def dw_hook ((a0 i64) (a1 i64) (a2 i64) (a3 i64) (a4 i64) (a5 i64) (ra i64) (i i64)) -> i64
  (let ((fn i64 (call-leaf real i)))
    (if (= fn 0)
      (let ((again i64 (bit-and (shr (call-leaf looking) (bit-and i 31)) 1)))
        (if (or (and (= i 1) (!= (call-leaf looking) 0)) (and (= i 0) (!= again 0)))
          (return (call-leaf boot_alloc i a0 a1)))
        (if (!= again 0) (return (call-leaf refuse i)))
        (set! fn (call-leaf resolve i))))
    (if (< i 9)
      (call-leaf dw_gz_note_host dw_state ra (call-leaf host_size i a0 a1 a2) (call-leaf inside))
      (call-leaf dw_gz_note_cuda dw_state (call-leaf inside)))
    (if (= fn 0) (return (call-leaf refuse i)))
    (return (call-leaf dw_call fn a0 a1 a2 a3 a4 a5))))

(def dw_s_arm ((on i32)) -> void (call-leaf dw_gz_arm dw_state on))
(def dw_s_host_allocs () -> u64 (return (call-leaf state 1)))
(def dw_s_cuda_allocs () -> u64 (return (call-leaf state 2)))
(def dw_s_host_caller ((i i32)) -> i64 (return (call-leaf dw_gz_caller dw_state i 0)))
(def dw_s_host_size ((i i32)) -> u64 (return (call-leaf dw_gz_caller dw_state i 1)))
;; File name of the module that logged caller i is in, or "?".
(def dw_s_host_caller_so ((i i32)) -> i64
  (let ((ra i64 (call-leaf dw_gz_caller dw_state i 0)) (info i64 (+ (call-leaf dw_tls) 8)) (name i64 0))
    (if (!= ra 0)
      (progn
        (call-leaf deepen 1)
        (if (!= (call-leaf c_dladdr ra info) 0) (set! name (call-leaf long_at info)))
        (call-leaf deepen -1)))
    (return (if (= name 0) (call-leaf dw_name 38) name))))

;; ---- Layer 2: CUPTI driver callbacks and MEMORY2 activity records ----

;; CUPTI asks for a buffer: its address, its size and the most records it may hold, which is 0 for any number.
(def dw_on_request ((buffer i64) (size i64) (max i64)) -> void
  (let ((i i64 (call-leaf dw_gz_cbuf_req dw_state)))
    (call-leaf set_long buffer (if (< i 0) 0 (+ (call-leaf dw_bufs_at) (* i 262144))))
    (call-leaf set_long size (if (< i 0) 0 262144))
    (call-leaf set_long max 0)))

;; CUPTI returns a buffer with size valid bytes of records.
(def dw_on_complete ((ctx i64) (stream u32) (buffer i64) (capacity i64) (size i64)) -> void
  (let* ((next i64 (call-leaf real 28)) (out i64 (+ (call-leaf dw_tls) 8)) (st i64 0) (i i64 0)
         (idx i64 (- buffer (call-leaf dw_bufs_at))))
    (call-leaf set_long out 0)
    (while (and (!= next 0) (= st 0))
      (set! st (call-leaf int (call-leaf dw_call next buffer size out 0 0 0)))
      (if (= st 0)
        (let ((rec i64 (call-leaf long_at out)))
          (let ((kind (slice u8) (slice-from-addr rec (if (= rec 0) 0 8)))) (call-leaf dw_gz_rec dw_state kind)))))
    (while (and (< i 4) (!= idx (* i 262144))) (set! i (+ i 1)))
    (call-leaf dw_gz_cbuf_done dw_state (if (< i 4) i -1) st)))

;; CUPTI reports a driver call. The first word of data tells its start from its end.
(def dw_on_call ((user i64) (domain u32) (id u32) (data i64)) -> void
  (if (and (!= data 0) (!= (call-leaf state 3) 0)) (call-leaf dw_gz_cb dw_state domain id (call-leaf word_at data))))

;; Function i of the lookups from library lib.
(def- cupti_fn ((lib i64) (i i64)) -> i64 (return (call-leaf c_dlsym lib (call-leaf dw_name (+ i 31)))))
;; True (1) if fn(a0, a1, a2) returns 0, CUPTI's success.
(def- accepts ((fn i64) (a0 i64) (a1 i64) (a2 i64)) -> i64
  (return (if (= (call-leaf int (call-leaf dw_call fn a0 a1 a2 0 0 0)) 0) 1 0)))

;; Loads CUPTI and subscribes. Returns 1 when both monitors run.
(def dw_s_cupti_init () -> i32
  (if (!= (call-leaf state 4) 0) (return 1))
  (call-leaf deepen 1)
  (let ((lib i64 0) (i i64 0) (ok i64 0) (out i64 (+ (call-leaf dw_tls) 8)))
    (while (and (= lib 0) (< i 3))
      (set! lib (call-leaf c_dlopen (call-leaf dw_name (+ i 28)) 1))   ;; 1 is RTLD_LAZY
      (set! i (+ i 1)))
    (if (!= lib 0)
      (let ((subscribe i64 (call-leaf cupti_fn lib 0)) (enable i64 (call-leaf cupti_fn lib 1))
            (register i64 (call-leaf cupti_fn lib 2)) (activity i64 (call-leaf cupti_fn lib 3))
            (next i64 (call-leaf cupti_fn lib 4)) (flush i64 (call-leaf cupti_fn lib 5)) (drop i64 (call-leaf cupti_fn lib 6)))
        (call-leaf set_real 28 next)
        (call-leaf set_real 29 flush)
        (call-leaf set_real 30 drop)
        (call-leaf set_long out 0)
        (if (and (!= subscribe 0) (!= enable 0) (!= register 0) (!= activity 0) (!= next 0) (!= flush 0) (!= drop 0)
                 (= (call-leaf accepts subscribe out (call-leaf dw_on_call_at) 0) 1)
                 (= (call-leaf accepts enable 1 (call-leaf long_at out) 1) 1) ;; driver API calls
                 (= (call-leaf accepts register (call-leaf dw_on_request_at) (call-leaf dw_on_complete_at) 0) 1)
                 (= (call-leaf accepts activity 49 0 0) 1))              ;; MEMORY2 records
          (set! ok 1))))
    (call-leaf deepen -1)
    (if (= ok 1) (call-leaf dw_gz_set dw_state 4 1))
    (return ok)))

;; Result of a flush of CUPTI's buffers, or the injected one.
(def- flush_rc ((injected i64)) -> i64
  (if (!= injected 0) (return (call-leaf int (call-leaf state 29))))
  (return (call-leaf int (call-leaf dw_call (call-leaf real 29) 1 0 0 0 0 0))))

;; Opens the window of the CUPTI counters, or closes it. Both flush the buffers first, so that records of the other side
;; don't count, and closing also counts records that CUPTI dropped.
(def dw_s_cupti_arm ((on i32)) -> void
  (let ((injected i64 (call-leaf int (call-leaf state 28))) (out i64 (+ (call-leaf dw_tls) 8)) (rc i64 0) (drop i64 0))
    (if (and (= (call-leaf state 4) 0) (= injected 0)) (return))
    (if (!= on 0)
      (progn
        (call-leaf dw_gz_cupti_reset dw_state)
        (call-leaf deepen 1)
        (set! rc (call-leaf flush_rc injected))
        (call-leaf deepen -1)
        (call-leaf dw_gz_check_rc dw_state rc 0 0)
        (call-leaf dw_gz_set dw_state 3 1))
      (progn
        (call-leaf deepen 1)
        (set! rc (call-leaf flush_rc injected))
        (call-leaf set_long out (if (!= injected 0) (call-leaf state 31) 0))
        (set! drop (if (!= injected 0) (call-leaf state 30) (call-leaf dw_call (call-leaf real 30) 0 0 out 0 0 0)))
        (call-leaf deepen -1)
        (call-leaf dw_gz_check_rc dw_state rc (call-leaf int drop) (call-leaf long_at out))
        (call-leaf dw_gz_set dw_state 3 0)))))

;; Sets the results that cupti_arm uses instead of CUPTI's, for tests.
(def dw_s_cupti_inject_rc ((on i32) (flush i32) (drop i32) (dropped u64)) -> void
  (call-leaf dw_gz_inject dw_state on flush drop dropped))
(def dw_s_cupti_cbs () -> u64 (return (call-leaf state 5)))
(def dw_s_cupti_mem2 () -> u64 (return (call-leaf state 6)))
(def dw_s_cupti_errs () -> u64 (return (call-leaf state 7)))
