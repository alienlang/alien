;;; Stand-in for libcuda.so.1 under vec8_probe.aln. It knows three kernels by name: the warp-per-row LayerNorm for BF16 and F16,
;;; which it computes in doubles, and stage 1 of the BF16 column sum, which only traps here. No GPU kernel runs, and the
;;; symbol cuda_stand_in says so to the probe. cuda_handles.als gives out tagged handles and device addresses.
;;;
;;; As on a GPU, an odd address in a launch traps: the launch works, the next synchronize returns 719, and then every call
;;; does until the context is destroyed. VEC8_STAND_IN_FAULT plants an error: 1 a wrong last value, 2 a NaN there, 3 a write
;;; before the output, 4 one behind it, 5 no trap for odd addresses, 6 a launch that fails.

(extern-leaf c_getenv "getenv" ((name (slice u8) :borrowed)) -> i64)
(extern-leaf c_strstr "strstr" ((text i64) (part (slice u8) :borrowed)) -> i64)
(extern-leaf c_strcmp "strcmp" ((text i64) (other (slice u8) :borrowed)) -> i64)
(extern-leaf c_memcpy "memcpy" ((d i64) (s i64) (n i64)) -> i64)
;; Handles and memory blocks of cuda_handles.als: kind 1 is a context, 4 a module and 5 a function.
(extern-leaf cu_open ((out i64) (kind i64) (a i64) (b i64) (c i64)) -> i64)
(extern-leaf cu_check ((kind i64) (h i64)) -> i64)
(extern-leaf cu_close ((kind i64) (h i64)) -> i64)
(extern-leaf cu_word ((kind i64) (h i64) (i i64)) -> i64)
(extern-leaf cu_alloc ((out i64) (kind i64) (n i64) (backed i64)) -> i64)
(extern-leaf cu_free ((kind i64) (p i64)) -> i64)
(extern-leaf cu_span ((p i64) (n i64)) -> i64)
(extern-leaf cu_note ((a i64) (b i64) (c i64)) -> i64)
(extern-leaf cu_reclaim () -> i64)

(static-data fault-name (array u8 20) (86 69 67 56 95 83 84 65 78 68 95 73 78 95 70 65 85 76 84 0) :ro)
;; "alien_pk_ln_fwd_w32_bf16_c384", "alien_pk_ln_fwd_w32_f16_c384" and "alien_pk_colsum_s1_bf16".
(static-data ln-bf16 (array u8 30)
             (97 108 105 101 110 95 112 107 95 108 110 95 102 119 100 95 119 51 50 95 98 102 49 54 95 99 51 56 52 0) :ro)
(static-data ln-f16 (array u8 29)
             (97 108 105 101 110 95 112 107 95 108 110 95 102 119 100 95 119 51 50 95 102 49 54 95 99 51 56 52 0) :ro)
(static-data colsum (array u8 24) (97 108 105 101 110 95 112 107 95 99 111 108 115 117 109 95 115 49 95 98 102 49 54 0) :ro)

;; Whether there is a context, and whether a trap is waiting (1) or was reported (2).
(static-i64 current 0)
(static-i64 trap 0)

(def cuda_stand_in () -> i64 (return 1))

(def- as_u64p ((a i64)) -> (values (ptr u64 mut) i64) (return (values a 0)))
(def- as_u32p ((a i64)) -> (values (ptr u32 mut) i64) (return (values a 0)))
(def- as_u16p ((a i64)) -> (values (ptr u16 mut) i64) (return (values a 0)))
(def- as_u8p ((a i64)) -> (values (ptr u8 mut) i64) (return (values a 0)))
(def- ld64 ((a i64)) -> i64
  (let-mv ((p (ptr u64 mut)) (z i64)) (call-leaf as_u64p a) (return (ptr-load-u64 p z))))
(def- ld32 ((a i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (return (ptr-load-u32 p z))))
(def- ld8 ((a i64)) -> i64
  (let-mv ((p (ptr u8 mut)) (z i64)) (call-leaf as_u8p a) (return (ptr-load-u8 p z))))
(def- give32 ((a i64) (v i64)) -> i64
  (let-mv ((p (ptr u32 mut)) (z i64)) (call-leaf as_u32p a) (ptr-put-u32! p z v) (return 0)))

;; The digit in VEC8_STAND_IN_FAULT, or 0.
(def- fault () -> i64
  (let ((v i64 (call-leaf c_getenv fault-name)))
    (return (if (= v 0) 0 (- (call-leaf ld8 v) 48)))))
;; Status of any call: no context, after a trap, or fine.
(def- ready () -> i64 (return (cond ((= (static-get current) 0) 201) ((= (static-get trap) 2) 719) (else 0))))

;; Element i of a half array as a double, and the reverse. half is 1 for F16 and 0 for BF16.
(def- get_half ((a i64) (i i64) (half i64)) -> f64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p (+ a (* 2 i)))
    (let ((h i64 (ptr-load-u16 p z)))
      (return (f32->f64 (if (= half 1) (f16-bits->f32 h) (bf16-bits->f32 h)))))))
(def- put_half ((a i64) (i i64) (v f64) (half i64)) -> i64
  (let-mv ((p (ptr u16 mut)) (z i64)) (call-leaf as_u16p (+ a (* 2 i)))
    (ptr-put-u16! p z (if (= half 1) (f32->f16-bits (f64->f32 v)) (f32->bf16-bits (f64->f32 v))))
    (return 0)))

(def cuinit ((flags i32)) -> i64 (return 0))
(def cudeviceget ((out i64) (ordinal i32)) -> i64 (return (if (= ordinal 0) (call-leaf give32 out 0) 101)))
(def cuctxcreate_v2 ((out i64) (flags i32) (dev i32)) -> i64
  (if (or (!= (static-get current) 0) (!= dev 0)) (return 201))
  (static-set! current 1)
  (return (call-leaf cu_open out 1 0 0 0)))
;; Ends the context with its trap, modules, functions and memory.
(def cuctxdestroy_v2 ((ctx i64)) -> i64
  (if (!= (call-leaf cu_close 1 ctx) 0) (return 201))
  (static-set! current 0)
  (static-set! trap 0)
  (return (call-leaf cu_reclaim)))

;; A module keeps the number of the kernel that its text defines: 1 or 2 for the LayerNorms, 3 for the column sum.
(def cumoduleloaddata ((out i64) (image i64)) -> i64
  (let ((rc i64 (call-leaf ready)) (kernel i64 0))
    (if (!= rc 0) (return rc))
    (if (= image 0) (return 1))
    (cond
      ((!= (call-leaf c_strstr image ln-bf16) 0) (set! kernel 1))
      ((!= (call-leaf c_strstr image ln-f16) 0) (set! kernel 2))
      ((!= (call-leaf c_strstr image colsum) 0) (set! kernel 3))
      (else (return 218)))
    (return (call-leaf cu_open out 4 kernel 0 0))))
;; Whether name is the one of a kernel.
(def- named ((kernel i64) (name i64)) -> i64
  (return (cond ((= kernel 1) (call-leaf c_strcmp name ln-bf16)) ((= kernel 2) (call-leaf c_strcmp name ln-f16))
                (else (call-leaf c_strcmp name colsum)))))
(def cumodulegetfunction ((out i64) (m i64) (name i64)) -> i64
  (let ((rc i64 (call-leaf ready)) (kernel i64 0))
    (if (!= rc 0) (return rc))
    (if (!= (call-leaf cu_check 4 m) 0) (return 400))
    (set! kernel (call-leaf cu_word 4 m 0))
    (if (!= (bit-and (call-leaf named kernel name) 0xffffffff) 0) (return 500))
    (return (call-leaf cu_open out 5 kernel m 0))))

(def cumemalloc_v2 ((out i64) (n i64)) -> i64
  (let ((rc i64 (call-leaf ready))) (return (if (= rc 0) (call-leaf cu_alloc out 1 n 1) rc))))
(def cumemfree_v2 ((p i64)) -> i64
  (let ((rc i64 (call-leaf ready))) (return (if (= rc 0) (call-leaf cu_free 1 p) rc))))
(def cumemcpyhtod_v2 ((d i64) (p i64) (n i64)) -> i64
  (let ((rc i64 (call-leaf ready)) (host i64 0))
    (if (!= rc 0) (return rc))
    (set! host (call-leaf cu_span d n))
    (if (= host -1) (return 1))
    (call-leaf c_memcpy host p n)
    (return 0)))
(def cumemcpydtoh_v2 ((p i64) (d i64) (n i64)) -> i64
  (let ((rc i64 (call-leaf ready)) (host i64 0))
    (if (!= rc 0) (return rc))
    (set! host (call-leaf cu_span d n))
    (if (= host -1) (return 1))
    (call-leaf c_memcpy p host n)
    (return 0)))

;; Kernel parameter i: params points to the address of each.
(def- wide ((params i64) (i i64)) -> i64 (return (call-leaf ld64 (call-leaf ld64 (+ params (* 8 i))))))
(def- narrow ((params i64) (i i64)) -> i64 (return (call-leaf ld32 (call-leaf ld64 (+ params (* 8 i))))))

;; Normalizes a row of cols values at x to mean 0 and variance 1, then scales by w and shifts by b.
(def- norm_row ((x i64) (w i64) (b i64) (y i64) (cols i64) (half i64)) -> i64
  (let ((c i64 0) (sum f64 0.0) (squares f64 0.0) (mean f64 0.0) (d f64 0.0) (scale f64 0.0))
    (while (< c cols) (set! sum (f64+ sum (call-leaf get_half x c half))) (set! c (+ c 1)))
    (set! mean (f64/ sum (i64->f64 cols)))
    (set! c 0)
    (while (< c cols)
      (set! d (f64- (call-leaf get_half x c half) mean))
      (set! squares (f64+ squares (f64* d d)))
      (set! c (+ c 1)))
    (set! scale (f64/ 1.0 (f64-sqrt (f64+ (f64/ squares (i64->f64 cols)) 0.00001))))
    (set! c 0)
    (while (< c cols)
      (set! d (f64* (f64* (f64- (call-leaf get_half x c half) mean) scale) (call-leaf get_half w c half)))
      (call-leaf put_half y c (f64+ d (call-leaf get_half b c half)) half)
      (set! c (+ c 1)))
    (return 0)))

;; LayerNorm of x, n, w, n, b, n, y, n, rows, cols and epsilon in 1e-5.
(def- layer_norm ((params i64) (half i64)) -> i64
  (let ((rows i64 (call-leaf narrow params 8)) (cols i64 (call-leaf narrow params 9)) (n i64 0) (r i64 0)
        (kind i64 (call-leaf fault))
        (x i64 0) (w i64 0) (b i64 0) (y i64 0))
    (set! n (* rows cols))
    (if (or (!= (call-leaf wide params 1) n) (!= (call-leaf wide params 3) cols) (!= (call-leaf wide params 5) cols)
            (!= (call-leaf wide params 7) n) (!= (call-leaf narrow params 10) 0x3727c5ac)) (return 1))
    (set! x (call-leaf cu_span (call-leaf wide params 0) (* 2 n)))
    (set! w (call-leaf cu_span (call-leaf wide params 2) (* 2 cols)))
    (set! b (call-leaf cu_span (call-leaf wide params 4) (* 2 cols)))
    (set! y (call-leaf cu_span (call-leaf wide params 6) (* 2 n)))
    (if (or (= x -1) (= w -1) (= b -1) (= y -1)) (return 1))
    (while (< r rows)
      (call-leaf norm_row (+ x (* 2 (* r cols))) w b (+ y (* 2 (* r cols))) cols half)
      (set! r (+ r 1)))
    (cond
      ((= kind 1) (call-leaf put_half y (- n 1) (f64+ (call-leaf get_half y (- n 1) half) 0.0625) half))
      ((= kind 2) (call-leaf put_half y (- n 1) (f64/ 0.0 (f64- 1.0 1.0)) half))
      ((= kind 3) (call-leaf put_half y -1 1.0 half))
      ((= kind 4) (call-leaf put_half y n 1.0 half)))
    (return 0)))

;; 1 if one of the first count addresses, which are every second parameter, is odd.
(def- any_odd ((params i64) (count i64)) -> i64
  (let ((i i64 0) (bits i64 0))
    (while (< i count) (set! bits (bit-or bits (call-leaf wide params (* 2 i)))) (set! i (+ i 1)))
    (return (bit-and bits 1))))

;; Launches of 2 x 1 blocks for the LayerNorms and 3 x 2 for the column sum, of 256 threads, on the default stream.
(def culaunchkernel ((fn i64) (gx i32) (gy i32) (gz i32) (bx i32) (by i32) (bz i32) (shmem i32) (stream i64)
                     (params i64) (extra i64)) -> i64
  (let ((rc i64 (call-leaf ready)) (kernel i64 0))
    (if (!= rc 0) (return rc))
    (if (!= (call-leaf cu_check 5 fn) 0) (return 400))
    (set! kernel (call-leaf cu_word 5 fn 0))
    (call-leaf cu_note (+ gx (shl gy 32)) (+ gz (shl bx 32)) (+ by (+ (shl bz 16) (shl shmem 32))))
    (if (or (= params 0) (!= stream 0) (!= extra 0) (!= shmem 0) (!= gz 1) (!= bx 256) (!= by 1) (!= bz 1)
            (!= gx (if (= kernel 3) 3 2)) (!= gy (if (= kernel 3) 2 1))) (return 1))
    (if (= (call-leaf fault) 6) (return 700))
    (if (and (= (call-leaf any_odd params (if (= kernel 3) 2 4)) 1) (!= (call-leaf fault) 5))
      (progn (static-set! trap 1) (return 0)))
    (if (or (= kernel 3) (= (call-leaf any_odd params 4) 1)) (return 0))
    (return (call-leaf layer_norm params (- kernel 1)))))
(def custreamsynchronize ((stream i64)) -> i64
  (if (= (static-get trap) 1) (static-set! trap 2))
  (if (!= stream 0) (return 400))
  (return (call-leaf ready)))
