;;; tests/ml/recsys/fp8_encode_bridge.als -- Splits the 64-bit FP8 encode bits so a fixnum caller fits.
(extern-leaf fp8_as_encode_f64_bits ((bits i64)) -> i64)

;; Encode hi/lo halves of an IEEE-754 binary64 value as one E4M3FN code.
(def fp8pure_encode_hilo ((hi i64) (lo i64)) -> i64
  (return (call-leaf fp8_as_encode_f64_bits (bit-or (shl hi 32) lo))))
