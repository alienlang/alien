;;; Read the C runtime's FP32 return bits before any FP32 -> FP64 widening can quiet a signaling NaN.
;;; The imported functions use the scalar C ABI; the host suite supplies their signature companions.

(extern-leaf f16 "w103_rt_f16_to_f32" ((h i64)) -> f32)
(extern-leaf bf16 "w103_rt_bf16_to_f32" ((h i64)) -> f32)
(extern-leaf to-bf16 "w103_rt_f32_to_bf16" ((f f32)) -> i64)

;; Bitcast the returned FP32 register directly, preserving the quiet/signaling bit and NaN payload.
(def w103_f16_f32_bits ((h i64)) -> i64
  (return (bit-and (f32->bits (call-leaf f16 h)) 4294967295)))

;; BF16 signaling NaNs must also reach the integer oracle without widening.
(def w103_bf16_f32_bits ((h i64)) -> i64
  (return (bit-and (f32->bits (call-leaf bf16 h)) 4294967295)))

;; Pass raw FP32 bits to the runtime without quieting signaling NaNs through FP64.
(def w103_f32_bf16_bits ((u i64)) -> i64
  (return (bit-and (call-leaf to-bf16 (bits->f32 u)) 65535)))
