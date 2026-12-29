;;; tests/ml/recsys/fp8_symbols.als -- Address-only linker imports for the compiled FP8 header helpers.
;;; The Alien caller uses the live header's narrow C ABI, never a copied implementation.
(extern-data decode "fp8pure_decode")
(extern-data pack_row "fp8pure_pack_row")
(extern-data native_allowed "fp8pure_native_allowed")
(extern-data encode_bits "fp8_as_encode_f64_bits")

;; Return the actual compiled header or leaf helper's address, never a copied implementation.
(def fp8_pure_fn ((kind i64)) -> i64
  (return (cond ((= kind 0) (extern-addr decode))
                ((= kind 1) (extern-addr pack_row))
                ((= kind 2) (extern-addr native_allowed))
                ((= kind 3) (extern-addr encode_bits))
                (t 0))))
