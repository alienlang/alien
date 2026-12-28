;;; tests/ml/ffi/cuda_leaves/nccl_host_drivers/export_probe.als
;;; The one exported function of the private library in which the suite looks for leaked leaf symbols. It calls a leaf of each of the
;;; three objects.
;;;
;;; Build: --alien-s --verify-ir --allow-extern-leaf hr_as_chunk,os_as_align_sz,p2p_as_align_up_256.

(extern-leaf chunk "hr_as_chunk" ((bytes i64)) -> i64)
(extern-leaf align "os_as_align_sz" ((n i64) (g i64)) -> i64)
(extern-leaf align-256 "p2p_as_align_up_256" ((n i64)) -> i64)

;; Number of the three calls that return what they should.
(def w3c_probe () -> i64
  (return (+ (if (> (call-leaf chunk 65536) 0) 1 0)
             (+ (if (= (call-leaf align 100 64) 128) 1 0) (if (= (call-leaf align-256 1) 256) 1 0)))))
