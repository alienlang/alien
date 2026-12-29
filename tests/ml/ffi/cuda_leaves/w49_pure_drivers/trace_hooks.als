;;; Parts of the plan trace driver that the C runtime calls from any thread, and the byte hash of the traces. The runtime is
;;; compiled with malloc and calloc renamed to t_malloc and t_calloc, so its host allocations are numbered and one can fail.

(extern-leaf c_malloc "malloc" ((n i64)) -> i64)
(extern-leaf c_calloc "calloc" ((n i64) (size i64)) -> i64)
(static-i64 allocs 0 :atomic)
(static-i64 refused 0)
(static-i64 block 0)

;; n, or for the allocation that must fail a size that no allocator can serve, so errno becomes ENOMEM as usual.
(def- counted ((n i64)) -> i64
  (let ((k i64 (+ (static-atomic-xadd! allocs 1) 1)) (bad i64 (static-get refused)))
    (return (if (= k bad) 0x7ffffffffffffff0 n))))

(def t_malloc ((n i64)) -> i64 (return (call-leaf c_malloc (call-leaf counted n))))
;; An allocation of 0 bytes must fail as well, so a refused one asks for elements of one byte, whatever n and size are.
(def t_calloc ((n i64) (size i64)) -> i64
  (let ((bad i64 (call-leaf counted 0)))
    (return (if (= bad 0) (call-leaf c_calloc n size) (call-leaf c_calloc bad 1)))))

;; Starts a new count, in which allocation n fails, or none when n is 0. Only call it while the pool is idle.
(def heap_start ((n i64)) -> i64
  (static-set! refused n)
  (static-atomic-store! allocs 0)
  (return 0))

;; Allocations since heap_start.
(def heap_count () -> i64 (return (static-atomic-load allocs)))

;; Address of the driver's native state, which its callbacks share.
(def trace_block_set ((p i64)) -> i64 (static-set! block p) (return 0))
(def trace_block () -> i64 (return (static-get block)))

;; FNV-1a of the bytes s, continued from h.
(def fnv1a ((h u64) (s (slice u8))) -> u64
  (let ((i i64 0) (x u64 h))
    (while (< i (len s))
      (set! x (* (bit-xor x (at s i)) 1099511628211))
      (set! i (+ i 1)))
    (return x)))

;; CPU kernel of the KERNEL_LAUNCH plans. Pool threads run it.
(def ck_kernel ((bx i64) (by i64) (bz i64) (gx i64) (gy i64) (gz i64) (args i64) (n i64) (err i64)) -> i64 (return 0))
