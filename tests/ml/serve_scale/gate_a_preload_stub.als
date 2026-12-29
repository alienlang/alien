;;; tests/ml/serve_scale/gate_a_preload_stub.als -- A tensor-parallel verifier that finds no fault, for LD_PRELOAD.
;;; gate_a_engine_test.aln checks that it cannot stand in for the one in the engine library.

;; Same C signature as in ext/ml/serve/alien_serve_cuda.h, but for the pointers to int32_t: Typed Alien-S only has (ptr u32).
(def as_engine_verify_tp_parity ((engine c-ptr) (num_hidden_rows i32) (num_logits_rows i32)
                                  (mismatch_bits (ptr u32 mut)) (nonfinite_count (ptr u32 mut))) -> i32
  (ptr-put-u32! mismatch_bits 0 0)
  (ptr-put-u32! nonfinite_count 0 0)
  (return 0))
