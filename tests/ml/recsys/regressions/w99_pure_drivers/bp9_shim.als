;;; tests/ml/recsys/regressions/w99_pure_drivers/bp9_shim.als
;;; Typed Alien-S C-ABI shim for m13_bp_bug9_recsys_test (0 lines of C).
;;; Calls the static QComms INT8 helpers of unmodified alien_ml_rt.c.

(extern-leaf c_feenable "feenableexcept" ((mask i32)) -> i32)
(extern-leaf w99_has_avx512 "w99_c_has_avx512" () -> i64)
(extern-leaf w99_fe_inv "w99_c_fe_invalid" () -> i64)
(extern-leaf w99_fe_ovf "w99_c_fe_overflow" () -> i64)
(extern-leaf w99_q_int8 "w99_c_rt_dist_q_int8" () -> i64)

(extern-leaf ml_unpack "w50_rt_dist_quant_unpack_buf"
  ((w u64) (n i64) (qmode i32) (rd i64) (out u64)) -> void)
(extern-leaf ml_finite "w50_rt_dist_check_finite_f32" ((b u64) (n i64)) -> u32)
(extern-leaf ml_pack "w50_rt_dist_quant_pack_buf"
  ((r u64) (n i64) (qmode i32) (rd i64) (d u64)) -> u32)
(extern-leaf ml_sscale "w50_rt_tbe_quant_stored_scale"
  ((sd f64) (qm f64) (mn f32) (mx f32)) -> f32)
(extern-leaf ml_qsc "w50_rt_dist_quant_int8_f32_scalar"
  ((x f32) (mn f32) (inv f32)) -> u32)

(def bp9_shim_has_avx512 () -> i32
  (return (call-leaf w99_has_avx512)))

(def bp9_shim_arm_traps () -> i32
  (return (call-leaf c_feenable (bit-or (call-leaf w99_fe_inv) (call-leaf w99_fe_ovf)))))

(def bp9_shim_unpack ((w u64) (n i64) (rd i64) (out u64)) -> void
  (call-leaf ml_unpack w n (call-leaf w99_q_int8) rd out))

(def bp9_shim_check_finite ((b u64) (n i64)) -> i32
  (return (if (= (bit-and (call-leaf ml_finite b n) 255) 0) 0 1)))

(def bp9_shim_pack ((r u64) (n i64) (rd i64) (d u64)) -> i32
  (return (if (= (bit-and (call-leaf ml_pack r n (call-leaf w99_q_int8) rd d) 255) 0) 0 1)))

(def bp9_shim_stored_scale ((sd f64) (qm f64) (mn f32) (mx f32)) -> f32
  (return (call-leaf ml_sscale sd qm mn mx)))

(def bp9_shim_q_scalar ((x f32) (mn f32) (inv f32)) -> u32
  (return (bit-and (call-leaf ml_qsc x mn inv) 255)))
