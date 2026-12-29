;;; The one exported function of the private library in which m18_w3d_streams_tp4_ep8_skinny_fs_test.aln looks for leaked leaf
;;; symbols. It calls a leaf of each of the four objects.

(extern-leaf clamp "stm_as_clamp_prio" ((p i64) (greatest i64) (least i64)) -> i64)
(extern-leaf agree "l3tp_as_agree_meta3" ((sig i64) (graphs i64)) -> i64)
(extern-leaf dequantize "ep8_as_dequant_gx" ((n i64) (k i64)) -> i64)
(extern-leaf repeats "sk_as_abba_reps" ((a i64) (b i64) (c i64)) -> i64)

;; Number of the four calls that return what they should.
(def w3d_probe () -> i64
  (return (+ (+ (if (<= (call-leaf clamp 0 -1 0) 0) 1 0) (if (>= (call-leaf agree 1 1) 0) 1 0))
             (+ (if (>= (call-leaf dequantize 4 128) 0) 1 0) (if (>= (call-leaf repeats 4 4 4) 0) 1 0)))))
