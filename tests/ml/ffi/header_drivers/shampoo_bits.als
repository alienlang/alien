;;; Binary32 arguments and results of C functions as their bits, for m14_shampoo_cabi_test.aln. A signaling NaN would not survive
;;; the way through a double that an Alien float takes.
;;;
;;; Build: --alien-s --allow-fp-simd --verify-ir --allow-extern-leaf, with shampoo-contracts of the runner.

(extern-leaf c_fmaf "fmaf" ((a f32) (b f32) (c f32)) -> f32)
(extern-leaf c_sqrtf "sqrtf" ((a f32)) -> f32)
(extern-leaf c_narrow "w50_rt_shampoo_narrow" ((dtype i64) (f f32)) -> i64)
(extern-leaf c_read "w50_rt_shampoo_read" ((p i64) (i i64) (dtype i64)) -> f32)

;; fmaf and sqrtf.
(def sh_fmaf_bits ((a i64) (b i64) (c i64)) -> i64
  (return (f32->bits (call-leaf c_fmaf (bits->f32 a) (bits->f32 b) (bits->f32 c)))))
(def sh_sqrtf_bits ((a i64)) -> i64 (return (f32->bits (call-leaf c_sqrtf (bits->f32 a)))))

;; uint16_t rt_shampoo_narrow(float, dtype), whose first integer argument is the dtype, and float rt_shampoo_read(p, i, dtype).
(def sh_narrow_bits ((b i64) (dtype i64)) -> i64 (return (bit-and (call-leaf c_narrow dtype (bits->f32 b)) 65535)))
(def sh_read_bits ((p i64) (i i64) (dtype i64)) -> i64 (return (f32->bits (call-leaf c_read p i dtype))))
