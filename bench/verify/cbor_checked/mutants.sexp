(suite
  (name "cbor_checked")
  (source "lib/checked_mods/cbor_checked.aln")
  (roots-file "bench/verify/cbor_checked/cbor_roots.txt")
  (roots-module "CborCheckedExtracted")
  (extracted-mod "CborCheckedExtracted")
  (proof-file "bench/verify/cbor_checked/CborCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("M01_cbor_canon_ai24_thresh" "cbor_canon_ai_iff"
      "((= ai 24) (and (= hi 0) (>= lo 24) (<= lo 255)))" "((= ai 24) (and (= hi 0) (>= lo 23) (<= lo 255)))")
    ("M02_cbor_canon_ai25_thresh" "cbor_canon_ai_iff"
      "((= ai 25) (and (= hi 0) (>= lo 256) (<= lo 65535)))" "((= ai 25) (and (= hi 0) (>= lo 255) (<= lo 65535)))")
    ("M03_cbor_canon_ai26_thresh" "cbor_canon_ai_iff"
      "((= ai 26) (and (= hi 0) (>= lo 65536)))" "((= ai 26) (and (= hi 0) (>= lo 65535)))")
    ("M04_cbor_canon_ai27_hi0" "cbor_canon_ai_iff" "((= ai 27) (> hi 0))" "((= ai 27) (>= hi 0))")
    ("M05_cbor_simple_below32" "cbor_simple_valid_iff"
      "((= ai 24) (and (>= b1 32) (<= b1 255)))" "((= ai 24) (and (>= b1 24) (<= b1 255)))")
    ("M06_cbor_f16_noncanon_nan" "cbor_float_canon_iff"
      "(or (<= (mod lo 32768) 31744) (= lo 32256))" "(or (<= (mod lo 32768) 31744) (= lo 32257))")
    ("M07_cbor_f32_allow_inf" "cbor_float_canon_iff" "((= e 255) nil)" "((= e 255) t)")
    ("M08_cbor_f32_allow_zero" "cbor_float_canon_iff" "((= e 0) (> m 0))" "((= e 0) (>= m 0))")
    ("M09_cbor_f32_narrow_f16" "cbor_float_canon_iff"
      "((and (>= e 113) (<= e 142)) (not (= (mod m 8192) 0)))" "((and (>= e 113) (<= e 142)) t)")
    ("M10_cbor_f64_allow_inf" "cbor_float_canon_iff" "((= e 2047) nil)" "((= e 2047) t)")
    ("M11_cbor_f64_narrow_f32" "cbor_float_canon_iff"
      "((and (>= e 897) (<= e 1150)) (not (= (mod lo 536870912) 0)))" "((and (>= e 897) (<= e 1150)) t)")
    ("M12_cbor_utf8_overlong_c0" "cbor_utf8_step_iff" "((< b 194) 0)" "((< b 192) 0)")
    ("M13_cbor_utf8_e0_overlong" "cbor_utf8_step_iff" "(if (= b 224) 160 128)" "(if (= b 224) 128 128)")
    ("M14_cbor_utf8_surrogate" "cbor_utf8_step_iff" "(if (= b 237) 159 191)" "(if (= b 237) 191 191)")
    ("M15_cbor_utf8_f4_ovf" "cbor_utf8_step_iff" "(if (= b 244) 143 191)" "(if (= b 244) 191 191)")
    ("M16_cbor_bytes_lt_dup_key" "cbor_bytes_lt_loop_iff" "((>= s1 e1) (< s2 e2))" "((>= s1 e1) (<= s2 e2))")
    ("M17_cbor_head_size_24" "cbor_head_size_exact" "((< lo 24) 1)" "((<= lo 24) 1)")
    ("M18_cbor_encode_head_be16" "cbor_encode_decode_head_roundtrip"
      "(write-be16 (put-u8 out wp (+ base 25)) (+ wp 1) lo)" "(write-be16 (put-u8 out wp (+ base 25)) (+ wp 1) (+ lo 1))")
    ("M19_cbor_decode_reserved_ai" "cbor_decode_head_sound"
      "((<= ai 30) (CborHeadRes mt ai 0 0 -3))" "((<= ai 30) (CborHeadRes mt ai 0 0 -2))")
    ("M20_cbor_decode_ai31_mt0" "cbor_decode_head_sound"
      "(if (or det-mode (= mt 0) (= mt 1) (= mt 6))\n             (CborHeadRes mt ai 0 0 -4)"
      "(if (or det-mode (= mt 1) (= mt 6))\n             (CborHeadRes mt ai 0 0 -4)")
    ("M21_cbor_encode_simple_24_31" "cbor_encode_simple_sound"
      "((or (< wp 0) (>= wp (u8-vec-len out)) (< sv 0) (> sv 255) (and (>= sv 24) (<= sv 31))) out)"
      "((or (< wp 0) (>= wp (u8-vec-len out)) (< sv 0) (> sv 255) (and (>= sv 25) (<= sv 31))) out)")
    ("M22_cbor_encode_text_no_utf8" "cbor_encode_text_utf8_guarded"
      "(not (cbor-utf8-valid? src sp (+ sp slen))))\n      out" "nil)\n      out")
    ("M23_cbor_map_key_order_skip" "cbor_complete_item_rejects_unsorted_or_dup_key" "(not (cbor-bytes-lt? buf ps pe cs pos))" "nil")
    ("M24_cbor_val_exact_trailing" "cbor_validate_into_exact"
      "(if (and (>= r 0) exact (not (= r end)))\n            (put-i64 stk1 0 -1)"
      "(if (and (>= r 0) exact nil)\n            (put-i64 stk1 0 -1)")
    ("C25_cbor_allow_nested_indef_chunk" "cbor_scan_indef_rejects_bad_chunks"
      "((= cai 31) (put-res2 sh -4 items))" "((and nil (= cai 31)) (put-res2 sh -4 items))")
    ("C26_cbor_chunk_mt_mismatch" "cbor_scan_indef_rejects_bad_chunks"
      "((not (= cmt mt)) (put-res2 sh -9 items))" "((and nil (not (= cmt mt))) (put-res2 sh -9 items))")
    ("C27_cbor_skip_chunk_utf8" "cbor_scan_indef_rejects_bad_chunks"
      "((and (= mt 3) (not (cbor-utf8-valid? buf cnext (+ cnext clo)))) (put-res2 sh -7 items))"
      "((and nil (= mt 3)) (put-res2 sh -7 items))")
    ("C28_cbor_map_items_not_pairs" "cbor_container_invariants"
      "((or (> hi 0) (< lo 0) (> lo (/ (- end npos) 2))) (put-step4 stk0 -1 pos sp items1))"
      "((or (> hi 0) (< lo 0) (> lo (- end npos))) (put-step4 stk0 -1 pos sp items1))")
    ("C29_cbor_odd_indef_map_break" "cbor_container_invariants"
      "(if (or (= kind 4) (= kind 5))" "(if (or (= kind 4) (= kind 5) (= kind 7))")
    ("C30_cbor_neg_zero_flag_32769" "cbor_validate_signed_zero_e2e" "((= lo 32768) 2)" "((= lo 32769) 2)")
    ("C31_cbor_sz_hash_no_norm" "cbor_sz_hash_signed_zero_invariant"
      "(nlo (if (and (= mt 7) (= ai 25) (= lo 32768)) 0 lo))" "(nlo lo)")
    ("M32_cbor_utf8_bad_range_true" "cbor_utf8_valid_iff"
      "(> end (u8-vec-len buf)))\n      nil\n      (cbor-utf8-loop"
      "(> end (u8-vec-len buf)))\n      t\n      (cbor-utf8-loop")
    ("M33_cbor_bytes_lt_bad_range_true" "cbor_bytes_lt_iff"
      "(< e2 s2) (> e2 n))\n        nil" "(< e2 s2) (> e2 n))\n        t")
    ("M34_cbor_bytes_lt_accepts_equal" "cbor_bytes_lt_rejects_duplicate" "((>= s1 e1) (< s2 e2))" "((>= s1 e1) t)")
    ("M35_cbor_head_into_next" "cbor_decode_head_into_equiv"
      "((<= ai 23) (put-head5 stk mt ai 0 ai (+ pos 1)))" "((<= ai 23) (put-head5 stk mt ai 0 ai (+ pos 2)))")
    ("M36_cbor_sz_dup_error_lost" "cbor_complete_item_rejects_signed_zero_conflict"
      "(if (< chk 0)\n                     (put-res2 stk chk sp)"
      "(if (< chk -8)\n                     (put-res2 stk chk sp)")
    ("M37_cbor_mt7_reserved_code" "cbor_validate_mt7_sound"
      "(cbor-float-canon? ai hi lo)) next-pos -5))\n      (t -3)))"
      "(cbor-float-canon? ai hi lo)) next-pos -5))\n      (t -4)))")
    ("M38_cbor_with_stack_wrong_slot" "cbor_validate_sound" "(get-i64 stk1 0))))" "(get-i64 stk1 1))))")
    ("M39_cbor_head_simple_code" "cbor_decode_head_det_mt7" "(CborHeadRes mt ai 0 0 -6)" "(CborHeadRes mt ai 0 0 -5)")
    ("M40_cbor_stack_len_bad_depth" "cbor_wrapper_bounds_sound"
      "(+ 6 (* max-depth 6))\n      -1))" "(+ 6 (* max-depth 6))\n      -2))")
    ("M41_cbor_sz_flag_default" "cbor_head_sz_flag_exact"
      "((= lo 32768) 2)\n        (t 0))" "((= lo 32768) 2)\n        (t 3))")
    ("M42_cbor_sz_loop_no_zero_norm" "cbor_items_sz_eq_sound"
      "(> (cbor-head-sz-flag 7 25 (read-be16 buf (+ p1 1))) 0)\n                      (> (cbor-head-sz-flag 7 25 (read-be16 buf (+ p2 1))) 0))"
      "nil)"))))
