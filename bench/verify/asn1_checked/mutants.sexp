(suite
  (name "asn1_checked")
  (source "lib/asn1_checked.aln")
  (roots-file "bench/verify/asn1_checked/asn1_roots.txt")
  (roots-module "Asn1CheckedExtracted")
  (extracted-mod "Asn1CheckedExtracted")
  (proof-file "bench/verify/asn1_checked/Asn1CheckedProof.lean")
  (mutants (
    ("A01_pc_allow_tag0" "asn1_universal_pc_ok_exact" "((= tag 0) nil)" "((= tag 0) t)")
    ("A02_pc_cons_allow_prim" "asn1_universal_pc_ok_exact"
      "((or (= tag 8) (= tag 11) (= tag 16) (= tag 17) (= tag 29)) (if pc t nil))"
      "((or (= tag 8) (= tag 11) (= tag 16) (= tag 17) (= tag 29)) t)")
    ("A03_pc_prim_allow_cons" "asn1_universal_pc_ok_exact" "(t (if pc nil t))))" "(t t)))")
    ("A04_tag_high_lead_80" "asn1_scan_tag_high_form_minimal_and_bounds" "((= b1 128) -4)" "((= b1 128) (+ pos 1))")
    ("A05_tag_high_lt31" "asn1_scan_tag_high_form_minimal_and_bounds"
      "(if (and (>= b1 31) (asn1-universal-pc-ok? cls b1 pc)) (+ pos 1) -4))"
      "(if (and (>= b1 30) (asn1-universal-pc-ok? cls b1 pc)) (+ pos 1) -4))")
    ("A06_len_size_128" "asn1_len_size_exact" "((< n 128) 1)" "((<= n 128) 1)")
    ("A07_len_indef_80" "asn1_scan_len_rejects_non_der" "((or (= b0 128) (= b0 255)) -5)" "((= b0 255) -5)")
    ("A08_len_lead_zero" "asn1_scan_len_rejects_non_der" "((= f0 0) -5)" "((= f0 256) -5)")
    ("A09_len_4byte_msb" "asn1_scan_len_rejects_non_der" "((and (= k 4) (>= f0 128)) -5)" "((and (= k 4) (>= f0 256)) -5)")
    ("A10_len_nonmin_lt128" "asn1_scan_len_rejects_non_der" "((< v 128) -5)" "((< v 127) -5)")
    ("A11_len_short_overrun" "asn1_scan_len_short_form_exact" "(if (> b0 (- end nx)) -3 nx))" "(if (> b0 (+ 1 (- end nx))) -3 nx))")
    ("A12_bool_allow_01" "asn1_bool_valid_exact" "(or (= b 0) (= b 255)))))" "(or (= b 0) (= b 1) (= b 255)))))")
    ("A13_null_allow_len1" "asn1_null_valid_exact"
      "(and (= n 0) (check-span (u8-vec-len buf) pos 0)))" "(and (<= n 1) (check-span (u8-vec-len buf) pos 0)))")
    ("A14_int_lead_00" "asn1_int_valid_exact" "(and (not (and (= b0 0) (< b1 128)))" "(and (not (and (= b0 0) (< b1 127)))")
    ("A15_int_lead_ff" "asn1_int_valid_exact" "(not (and (= b0 255) (>= b1 128))))))))" "(not (and (= b0 255) (>= b1 129))))))))")
    ("A16_bitstr_unused_8" "asn1_bitstring_valid_exact" "((> unused 7) nil)" "((> unused 8) nil)")
    ("A17_bitstr_len1_unused" "asn1_bitstring_valid_exact" "((= n 1) (= unused 0))" "((= n 1) t)")
    ("A18_bitstr_trailing_bit" "asn1_bitstring_valid_exact" "((= unused 3) (= (mod last 8) 0))" "((= unused 3) (= (mod last 4) 0))")
    ("A19_oid_lead_80" "asn1_oid_valid_sound" "((and (= arc-len 0) (= b 128)) nil)" "((and (= arc-len 0) (= b 256)) nil)")
    ("A20_oid_unterm" "asn1_oid_valid_sound" "((>= (+ pos 1) end) nil)" "((>= (+ pos 1) end) t)")
    ("A21_utf8_overlong_c0" "asn1_utf8_valid_iff_rfc3629" "((and (>= b0 194) (<= b0 223))" "((and (>= b0 192) (<= b0 223))")
    ("A22_utf8_surrogate_ed" "asn1_utf8_valid_iff_rfc3629"
      "(let ((b1 (get-u8 buf (+ pos 1)))) (and (>= b1 128) (<= b1 159)))"
      "(let ((b1 (get-u8 buf (+ pos 1)))) (and (>= b1 128) (<= b1 191)))")
    ("A23_printable_allow_at" "asn1_printable_char_exact"
      "(= b 45) (= b 46) (= b 47) (= b 58) (= b 61) (= b 63)))" "(= b 45) (= b 46) (= b 47) (= b 58) (= b 61) (= b 63) (= b 64)))")
    ("A24_ia5_allow_80" "asn1_ia5_valid_exact" "((> (get-u8 buf pos) 127) nil)" "((> (get-u8 buf pos) 128) nil)")
    ("A25_leap_year_100" "asn1_days_in_month_exact"
      "(if (or (and (= (mod year 4) 0) (not (= (mod year 100) 0))) (= (mod year 400) 0)) 29 28))" "(if (= (mod year 4) 0) 29 28))")
    ("A26_utctime_z_check" "asn1_utctime_valid_exact"
      "((not (= (get-u8 buf (+ pos 12)) 90)) nil)" "((not (= (get-u8 buf (+ pos 12)) 90)) t)")
    ("A27_gentime_trailing_0" "asn1_gentime_valid_exact"
      "((= (get-u8 buf (+ pos (- n 2))) 48) nil)" "((= (get-u8 buf (+ pos (- n 2))) 256) nil)")
    ("A28_slice_le_order" "asn1_slice_le_iff" "((> ba bb) nil)" "((> ba bb) t)")
    ("A29_walk_max_depth" "asn1_walk_step_rejects_items_depth_set_and_prim"
      "((>= depth max-depth) (st-ret st1 -9))" "((> depth max-depth) (st-ret st1 -9))")
    ("A30_walk_set_bypass" "asn1_walk_step_rejects_items_depth_set_and_prim"
      "(if (not (set-order-ok? buf st base pos elem-end))" "(if nil")
    ("A31_validate_empty_stack" "asn1_validate_bounds_and_guards"
      "(if (or (< need 1) (< (i64-vec-len st) 1) (< (i64-vec-len st) need))" "(if (< need 1)")
    ("A32_valid_trailing_bytes" "asn1_validate_bounds_and_guards" "(and (>= res 0) (= res (+ off n))))))" "(>= res 0))))")
    ("A33_encode_bool_01" "asn1_encode_bool_roundtrip" "(put-u8 o1 (+ wp 2) (if v 255 0)))))" "(put-u8 o1 (+ wp 2) (if v 1 0)))))")
    ("A34_encode_i64_tag" "asn1_encode_i64_roundtrip" "((o0 !u8-vec) (put-u8 out wp 2))" "((o0 !u8-vec) (put-u8 out wp 4))")
    ("A35_parse_2d_nondigit_zero" "asn1_parse_2d_exact"
      "(if (and (digit? a) (digit? b)) (+ (* (- a 48) 10) (- b 48)) -1)))"
      "(if (and (digit? a) (digit? b)) (+ (* (- a 48) 10) (- b 48)) 0)))")
    ("A36_set_record_elem_noop" "asn1_set_record_elem_exact" "(st-set (st-set st (+ base 2) pos) (+ base 3) elem-end)" "st")
    ("A37_pc_allow_reserved15_high" "asn1_universal_pc_ok_exact" "((or (< tag 0) (= tag 15) (> tag 30)) nil)" "((< tag 0) nil)")
    ("A38_prim_drop_enumerated" "asn1_prim_content_valid_exact" "((= tag 10) (asn1-int-valid? buf pos n))" "((= tag 10) t)")
    ("A39_walk_drop_nested_strict_set" "asn1_walk_loop_der_tree_sound"
      "((st2 !i64-vec) (push-child-frame st1 depth elem-end strict-set cls tag)))"
      "((st2 !i64-vec) (push-child-frame st1 depth elem-end nil cls tag)))")
    ("A40_walk_skip_child_descent" "asn1_walk_loop_der_tree_sound"
      "(let (((st2 !i64-vec) (push-child-frame st1 depth elem-end strict-set cls tag)))\n                            (st-cont st2 vpos (+ depth 1) (- rem-items 1)))"
      "(st-cont st1 elem-end depth (- rem-items 1))")
    ("A41_prim_drop_relative_oid" "asn1_prim_content_valid_exact" "((= tag 13) (asn1-oid-valid? buf pos n))" "((= tag 13) t)")
    ("A42_pc_bmpstring_like_29_prim" "asn1_universal_pc_ok_iff"
      "((or (= tag 8) (= tag 11) (= tag 16) (= tag 17) (= tag 29)) (if pc t nil))"
      "((or (= tag 8) (= tag 11) (= tag 16) (= tag 17)) (if pc t nil))")
    ("A43_scan_tag_empty_code" "asn1_scan_tag_rejects_bad_bounds_and_empty"
      "((= pos end) -2)\n      (t\n       (let* ((b0" "((= pos end) -4)\n      (t\n       (let* ((b0")
    ("A44_scan_tag_bad_pc_code" "asn1_scan_tag_short_form_exact"
      "(if (asn1-universal-pc-ok? cls low pc) (+ pos 1) -4)" "(if (asn1-universal-pc-ok? cls low pc) (+ pos 1) -2)")
    ("A45_len_long_overrun_by_one" "asn1_scan_len_success_bounds_and_minimality"
      "((> v (- end nx)) -3)" "((> v (- (+ end 1) nx)) -3)")
    ("A46_utf8_overlong_4byte" "asn1_utf8_step_sound" "(>= b1 144)" "(>= b1 143)")
    ("A47_printable_skips_last_byte" "asn1_printable_valid_exact"
      "(printable-loop buf pos (+ pos n) n)" "(printable-loop buf pos (- (+ pos n) 1) n)")
    ("A48_prim_drop_ia5" "asn1_prim_content_valid_sound" "((= tag 22) (asn1-ia5-valid? buf pos n))" "((= tag 22) t)")
    ("A49_stack_len_off_by_one" "asn1_stack_len_exact" "(+ 4 (* max-depth 4))" "(+ 5 (* max-depth 4))")
    ("A50_primitive_root_next_off_by_one" "asn1_validate_sound" "(st-ret st elem-end)" "(st-ret st (+ elem-end 1))")
    ("A51_root_set_wrong_tag" "asn1_validate_der_tree_sound"
      "(is-set (if (and strict-set (= cls 0) (= tag 17)) 1 0))"
      "(is-set (if (and strict-set (= cls 0) (= tag 16)) 1 0))")
    ("A52_valid_allows_trailing" "asn1_valid_der_tree_sound"
      "(and (>= res 0) (= res (+ off n))))))" "(and (>= res 0) (<= res (+ off n))))))")
    ("A53_encode_len_3byte_marker" "asn1_encode_len_roundtrip"
      "(let* (((o0 !u8-vec) (put-u8 out wp 130))" "(let* (((o0 !u8-vec) (put-u8 out wp 131))")
    ("A54_tlv_hdr_len_offset" "asn1_encode_tlv_hdr_roundtrip"
      "(asn1-encode-len (put-u8 out wp tag-byte) (+ wp 1) content-len))))"
      "(asn1-encode-len (put-u8 out wp tag-byte) (+ wp 2) content-len))))")
    ("A55_encode_null_len_1" "asn1_encode_null_roundtrip"
      "(put-u8 (put-u8 out wp 5) (+ wp 1) 0)" "(put-u8 (put-u8 out wp 5) (+ wp 1) 1)")
    ("A56_i64_two_byte_range" "asn1_i64_content_len_and_wire_size_exact"
      "((and (>= v -32768) (<= v 32767)) 2)" "((and (>= v -32768) (<= v 32768)) 2)")
    ("A57_len_checked_rejects_5_bytes" "asn1_encode_checked_sound"
      "(if (or (< sz 1) (> sz 5))\n        (res/Err \"asn1_checked: DER length out of range\")"
      "(if (or (< sz 1) (> sz 4))\n        (res/Err \"asn1_checked: DER length out of range\")")
    ("A58_i64_neg_magnitude_off_by_one" "asn1_encode_i64_guarded_61_correspondence"
      "(m (if neg (- -1 v) v))" "(m (if neg (- 0 v) v))")
    ("A59_i64_checked_rejects_10_bytes" "asn1_encode_i64_checked_guarded_61_correspondence"
      "(if (or (< sz 3) (> sz 10))" "(if (or (< sz 3) (> sz 9))")
    ("A60_walk_end_off_by_one" "asn1_walk_loop_der_tree_sound"
      "(if (= top 0)\n           (st-ret st pos)" "(if (= top 0)\n           (st-ret st (+ pos 1))")
    ("A61_primitive_root_returns_start" "asn1_validate_der_tree_sound" "(st-ret st elem-end)" "(st-ret st off)"))))
