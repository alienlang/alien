;;; tests/ml_mobile/harness/w7_wasm_timers.als -- The timing loops of the Wave 7 Wasm32 benchmark.
;;;
;;; w7_wasm_shim.mjs reads its clock, calls the leaf named after the operation once, and reads the
;;; clock again. The kernels are imports: w7 is the C ABI of w7_lib_entry.aln and tier is
;;; the shipped SIMD128 tier. Both modules stay as they are, and the same bare loop times every kernel. An
;;; iteration costs one call from this module into the kernel's module, which noop measures. The
;;; native loops of rt_w7_harness.aln work the same way. A loop walks m rows that are already in linear
;;; memory, so its time includes no copy made by the host.
;;;
;;; The host passes every leaf the same arguments: n iterations, m rows of nb blocks, the resident mode,
;;; the library's operands w and a, its output, and the tier operands cw and ca. A leaf declares only those
;;; up to the last one that it uses. The addresses belong to the kernel's memory, which this module cannot
;;; access.
;;;
;;; w7_wasm_test.aln checks every return value. The row products depend on each iteration and its row. The
;;; other values prove less: noop and copy_only return what a loop without a call could compute, copy_only
;;; does not show which row it read, gemv counts successes, bench_gemv_resident returns only a status, and
;;; modes 0 and 2 of bench_resident return the same sum. The test therefore also reads the output of both
;;; matrix products.

(extern-leaf k_noop "noop" ((x i64)) -> i64 :module "w7")
(extern-leaf k_copy "copy_only" ((w c-ptr) (a c-ptr) (nb i64)) -> i64 :module "w7")
(extern-leaf k_dot "dot_row" ((w c-ptr) (a c-ptr) (nb i64)) -> f32 :module "w7")
(extern-leaf k_dot_nocopy "dot_row_nocopy" ((w c-ptr) (a c-ptr) (nb i64)) -> f32 :module "w7")
(extern-leaf k_gemv "gemv" ((w c-ptr) (a c-ptr) (m i64) (nb i64) (out c-ptr)) -> i64 :module "w7")
(extern-leaf k_resident "bench_resident" ((w c-ptr) (a c-ptr) (m i64) (nb i64) (n i64) (mode i64)) -> f64 :module "w7")
(extern-leaf k_gemv_resident "bench_gemv_resident"
  ((w c-ptr) (a c-ptr) (m i64) (nb i64) (n i64) (out c-ptr)) -> i64 :module "w7")
(extern-leaf c_dot "dot" ((w c-ptr) (a c-ptr) (nb u32)) -> f32 :module "tier")

;; The sum of n calls of the empty function.
(def noop ((n u32)) -> f64
  (let ((i i64 0) (acc i64 0))
    (while (< i n)
      (set! acc (+ acc (call-leaf k_noop i)))
      (set! i (+ i 1)))
    (return (i64->f64 acc))))

;; The bytes that n calls copied into the library's arena.
(def copy_only ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32)) -> f64
  (let* ((step i64 (* nb 34)) (end i64 (* m step)) (r i64 0) (i i64 0) (acc i64 0))
    (while (< i n)
      (set! acc (+ acc (call-leaf k_copy (+ w r) a nb)))
      (set! r (+ r step))
      (if (>= r end) (set! r 0))
      (set! i (+ i 1)))
    (return (i64->f64 acc))))

;; The sum of n row products that copy their operands into the library's arena.
(def dot_row ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32)) -> f64
  (let* ((step i64 (* nb 34)) (end i64 (* m step)) (r i64 0) (i i64 0) (acc f64 0.0))
    (while (< i n)
      (let ((v f32 (call-leaf k_dot (+ w r) a nb)))
        (set! acc (f64+ acc (f32->f64 v))))
      (set! r (+ r step))
      (if (>= r end) (set! r 0))
      (set! i (+ i 1)))
    (return acc)))

;; The sum of n row products that read their operands in place.
(def dot_row_nocopy ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32)) -> f64
  (let* ((step i64 (* nb 34)) (end i64 (* m step)) (r i64 0) (i i64 0) (acc f64 0.0))
    (while (< i n)
      (let ((v f32 (call-leaf k_dot_nocopy (+ w r) a nb)))
        (set! acc (f64+ acc (f32->f64 v))))
      (set! r (+ r step))
      (if (>= r end) (set! r 0))
      (set! i (+ i 1)))
    (return acc)))

;; How many of n matrix products reported success.
(def gemv ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32) (out u32)) -> f64
  (let ((i i64 0) (ok i64 0))
    (while (< i n)
      (if (= (call-leaf k_gemv w a m nb out) 0) (set! ok (+ ok 1)))
      (set! i (+ i 1)))
    (return (i64->f64 ok))))

;; The sum of n row products. The library has its own loop for them.
(def bench_resident ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32)) -> f64
  (return (call-leaf k_resident w a m nb n mode)))

;; The status of n matrix products. The library has its own loop for them.
(def bench_gemv_resident ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32) (out u32)) -> f64
  (return (i64->f64 (call-leaf k_gemv_resident w a m nb n out))))

;; The sum of n tier row products.
(def c_dot_row ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32) (out u32) (cw u32) (ca u32)) -> f64
  (let* ((step i64 (* nb 34)) (end i64 (* m step)) (r i64 0) (i i64 0) (acc f64 0.0))
    (while (< i n)
      (let ((v f32 (call-leaf c_dot (+ cw r) ca nb)))
        (set! acc (f64+ acc (f32->f64 v))))
      (set! r (+ r step))
      (if (>= r end) (set! r 0))
      (set! i (+ i 1)))
    (return acc)))

;; The sum of the rows of n tier matrix products.
(def c_gemv ((n u32) (m u32) (nb u32) (mode u32) (w u32) (a u32) (out u32) (cw u32) (ca u32)) -> f64
  (return (call-leaf c_dot_row (* n m) m nb mode w a out cw ca)))
