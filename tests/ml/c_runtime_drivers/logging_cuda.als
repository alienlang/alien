;;; Three functions that stand in front of those of the Pure Alien mock CUDA driver and add their arguments to its log of
;;; calls: the address and size of new memory, a memset, and the name of a launched kernel. build_logging_cuda.aln links both.

(extern-leaf base_alloc "base_cuMemAlloc_v2" ((out i64) (n i64)) -> i64)
(extern-leaf base_memset "base_cuMemsetD8Async" ((dst i64) (v i64) (n i64) (stream i64)) -> i64)
(extern-leaf base_launch "base_cuLaunchKernel"
  ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (stream i64) (args i64) (extra i64)) -> i64)
;; A slice passes its address and then its length, which the mock's test-seam log function ignores.
(extern-leaf log_line "mbx_mock_log_call" ((line (slice u8))) -> void)

;; The 64-bit word and the byte at an address.
(def- words ((p i64)) -> (values (ptr u64) i64) (return (values p 0)))
(def- chars ((p i64)) -> (values (ptr u8) i64) (return (values p 0)))
(def- word-at ((p i64)) -> i64 (let-mv ((a (ptr u64)) (z i64)) (call-leaf words p) (return (ptr-load-u64 a z))))
(def- char-at ((p i64)) -> i64 (let-mv ((a (ptr u8)) (z i64)) (call-leaf chars p) (return (ptr-load-u8 a z))))

;; Writes text, or the decimal digits of an unsigned number, to line from i on. Returns the end.
(def- put-text ((line (slice u8 mut)) (i i64) (text (slice u8))) -> i64
  (let ((k i64 0))
    (while (< k (len text)) (put! line (+ i k) (at text k)) (set! k (+ k 1)))
    (return (+ i k))))
(def- put-number ((line (slice u8 mut)) (i i64) (v i64)) -> i64
  (let ((p i64 1) (k i64 i))
    (while (u>= (udiv v p) 10) (set! p (* p 10)))
    (while (!= p 0) (put! line k (+ 48 (urem (udiv v p) 10))) (set! k (+ k 1)) (set! p (udiv p 10)))
    (return k)))

(def alloc ((out i64) (n i64)) -> i64 (attrs (link-name "cuMemAlloc_v2"))
  (let ((r i64 (call-leaf base_alloc out n)))
    (if (and (= (bit-and r 0xffffffff) 0) (!= out 0))
      (progn
        (local-buf line 128)
        (let ((i i64 (call-leaf put-text line 0 (bytes "cuMemAlloc_v2_res "))))
          (set! i (call-leaf put-number line i (call-leaf word-at out)))
          (set! i (call-leaf put-text line i (bytes " ")))
          (call-leaf put-number line i n)
          (call-leaf log_line line))))
    (return r)))

(def memset ((dst i64) (v i64) (n i64) (stream i64)) -> i64 (attrs (link-name "cuMemsetD8Async"))
  (local-buf line 128)
  (let ((i i64 (call-leaf put-text line 0 (bytes "cuMemsetD8Async_args "))) (b i64 (bit-and v 255)))
    (set! i (call-leaf put-number line i dst))
    (set! i (call-leaf put-text line i (bytes " ")))
    (set! i (call-leaf put-number line i b))
    (set! i (call-leaf put-text line i (bytes " ")))
    (call-leaf put-number line i n)
    (call-leaf log_line line)
    (return (call-leaf base_memset dst b n stream))))

;; A kernel of the mock starts with its name, which the freestanding leaf's function layout pins at offset zero.
(def launch ((f i64) (gx i64) (gy i64) (gz i64) (bx i64) (by i64) (bz i64) (shared i64) (stream i64) (args i64) (extra i64)) -> i64
  (attrs (link-name "cuLaunchKernel"))
  (if (!= f 0)
    (progn
      (local-buf line 192)
      (let ((i i64 (call-leaf put-text line 0 (bytes "cuLaunchKernel_fn "))) (k i64 0))
        (while (and (< k 128) (!= (call-leaf char-at (+ f k)) 0))
          (put! line (+ i k) (call-leaf char-at (+ f k)))
          (set! k (+ k 1)))
        (call-leaf log_line line))))
  (return (call-leaf base_launch f gx gy gz bx by bz shared stream args extra)))
