;;; cuBLASLt and the part of cuBLAS that bench_gpu_a100 links. The build appends this file to libcuda.als, whose handles,
;;; checks and controls it uses.

;; Which heuristics find nothing: 0 none, 1 all of them, 2 only those with a BF16 output.
(static-i64 no-heuristic 0)
(def standin_no_heuristic ((mode i64)) -> i64 (static-set! no-heuristic mode) (return 0))

(def cublasltcreate ((out i64)) -> i64 (return (call-leaf standin_create out 9 0 (bytes "cublasLtCreate") 0)))
(def cublasltdestroy ((h i64)) -> i64 (return (call-leaf standin_destroy h 9 (bytes "cublasLtDestroy") 0)))
(def cublasltmatmuldesccreate ((out i64) (compute i64) (scale i64)) -> i64
  (return (call-leaf standin_create out 10 0 (bytes "cublasLtMatmulDescCreate") 13)))
;; Counts a second destruction of the same descriptor.
(def cublasltmatmuldescdestroy ((d i64)) -> i64
  (if (= (call-leaf standin_dead d 10) 1) (progn (call-leaf standin_add 14 1) (return 0)))
  (return (call-leaf standin_destroy d 10 (bytes "cublasLtMatmulDescDestroy") 0)))
(def cublasltmatmuldescsetattribute ((d i64) (attr i64) (v i64) (n i64)) -> i64
  (return (call-leaf standin_check (if (= v 0) 0 (call-leaf standin_live d 10)) (bytes "cublasLtMatmulDescSetAttribute") 0)))
(def cublasltmatrixlayoutcreate ((out i64) (dtype i64) (nrows i64) (ncols i64) (ld i64)) -> i64
  (if (or (< nrows 1) (< ncols 1) (< ld nrows)) (return (call-leaf standin_check 0 (bytes "cublasLtMatrixLayoutCreate") 0)))
  (return (call-leaf standin_create out 11 (bit-and dtype 0xffffffff) (bytes "cublasLtMatrixLayoutCreate") 0)))
(def cublasltmatrixlayoutdestroy ((m i64)) -> i64 (return (call-leaf standin_destroy m 11 (bytes "cublasLtMatrixLayoutDestroy") 0)))
(def cublasltmatmulpreferencecreate ((out i64)) -> i64
  (return (call-leaf standin_create out 12 0 (bytes "cublasLtMatmulPreferenceCreate") 0)))
(def cublasltmatmulpreferencedestroy ((p i64)) -> i64
  (return (call-leaf standin_destroy p 12 (bytes "cublasLtMatmulPreferenceDestroy") 0)))
(def cublasltmatmulpreferencesetattribute ((p i64) (attr i64) (v i64) (n i64)) -> i64
  (return (call-leaf standin_check (if (= v 0) 0 (call-leaf standin_live p 12)) (bytes "cublasLtMatmulPreferenceSetAttribute") 0)))

;; Whether a problem has a live handle, descriptor and four live layouts.
(def- problem ((h i64) (d i64) (a i64) (b i64) (c i64) (out i64)) -> i64
  (return (bit-and (bit-and (call-leaf standin_live h 9) (call-leaf standin_live d 10))
                   (bit-and (bit-and (call-leaf standin_live a 11) (call-leaf standin_live b 11))
                            (bit-and (call-leaf standin_live c 11) (call-leaf standin_live out 11))))))
;; Finds up to two algorithms, each a result of 96 zero bytes. It counts the ones for an FP32 output in mode 2.
(def cublasltmatmulalgogetheuristic ((h i64) (d i64) (a i64) (b i64) (c i64) (out i64) (p i64) (want i64) (results i64)
                                     (found i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (bit-and (call-leaf problem h d a b c out) (call-leaf standin_live p 12))
                                         (bytes "cublasLtMatmulAlgoGetHeuristic") 0))
        (mode i64 (static-get no-heuristic)) (dtype i64 (call-leaf standin_word out 11))
        (n i64 (if (>= (sar (shl want 32) 32) 2) 2 1)))
    (if (!= rc 0) (return rc))
    (if (or (= mode 1) (and (= mode 2) (= dtype 14))) (return (call-leaf give32 found 0)))
    (if (and (= mode 2) (= dtype 0)) (call-leaf standin_add 13 1))
    (call-leaf c_memset results 0 (* n 96))
    (return (call-leaf give32 found n))))
(def cublasltmatmulalgocheck ((h i64) (d i64) (a i64) (b i64) (c i64) (out i64) (algo i64) (result i64)) -> i64
  (let ((rc i64 (call-leaf standin_check (if (= algo 0) 0 (call-leaf problem h d a b c out)) (bytes "cublasLtMatmulAlgoCheck") 0)))
    (if (= rc 0) (call-leaf c_memset result 0 96))
    (return rc)))
(def cublasltmatmulalgocapgetattribute ((algo i64) (attr i64) (v i64) (n i64) (written i64)) -> i64
  (if (and (!= v 0) (>= n 4)) (call-leaf give32 v 16))
  (if (!= written 0) (progn (call-leaf give32 written 4) (call-leaf give32 (+ written 4) 0)))
  (return 0))
;; Operands and workspace must be on the device, and the scales on the host. cuBLASLt picks the algorithm if algo is null.
(def cublasltmatmul ((h i64) (d i64) (alpha i64) (a i64) (am i64) (b i64) (bm i64) (beta i64) (c i64) (cm i64) (out i64)
                     (outm i64) (algo i64) (ws i64) (wsn i64) (s i64)) -> i64
  (let* ((operands i64 (bit-and (bit-and (call-leaf standin_holds a 1) (call-leaf standin_holds b 1))
                                (bit-and (call-leaf standin_holds c 1) (call-leaf standin_holds out 1))))
         (space i64 (if (= wsn 0) 1 (call-leaf standin_holds ws wsn)))
         (host i64 (if (or (= alpha 0) (= beta 0)) 0 (call-leaf standin_stream s)))
         (rc i64 (call-leaf standin_check (bit-and (bit-and operands space) (bit-and host (call-leaf problem h d am bm cm outm)))
                                  (bytes "cublasLtMatmul") 14)))
    (if (= rc 0) (call-leaf standin_add 12 1))
    (return rc)))

;; Only linked, never called: bench_gpu_a100 needs a GPU to run.
(def cublascreate_v2 ((out i64)) -> i64 (return 1))
(def cublasdestroy_v2 ((h i64)) -> i64 (return 1))
(def cublassetstream_v2 ((h i64) (s i64)) -> i64 (return 1))
(def cublashgemm ((h i64) (ta i64) (tb i64) (m i64) (n i64) (k i64) (alpha i64) (a i64) (lda i64) (b i64) (ldb i64) (beta i64)
                  (c i64) (ldc i64)) -> i64
  (return 1))
