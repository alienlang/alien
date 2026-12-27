(suite
  (name "proto_checked")
  (source "lib/checked_net_mods/proto_checked.aln")
  (roots-file "bench/verify/proto_checked/proto_roots.txt")
  (roots-module "ProtoCheckedExtracted")
  (extracted-mod "ProtoCheckedExtracted")
  (proof-file "bench/verify/proto_checked/ProtoCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("M01_proto_field_allow_zero" "proto_field_valid_iff"
      "(and (>= field 1) (<= field 536870911)" "(and (>= field 0) (<= field 536870911)")
    ("M02_proto_field_max_ovf" "proto_field_valid_iff"
      "(and (>= field 1) (<= field 536870911)" "(and (>= field 1) (<= field 536870912)")
    ("M03_proto_field_res_lo" "proto_field_valid_iff"
      "(or (not strict-reserved) (< field 19000) (> field 19999))" "(or (not strict-reserved) (< field 19001) (> field 19999))")
    ("M04_proto_field_res_hi" "proto_field_valid_iff"
      "(or (not strict-reserved) (< field 19000) (> field 19999))" "(or (not strict-reserved) (< field 19000) (> field 19998))")
    ("M05_proto_wire_allow_6" "proto_wire_valid_iff"
      "((or (= wire 0) (= wire 1) (= wire 2) (= wire 5)) t)" "((or (= wire 0) (= wire 1) (= wire 2) (= wire 5) (= wire 6)) t)")
    ("M06_proto_wire_group_leak" "proto_wire_valid_iff"
      "((and allow-groups (or (= wire 3) (= wire 4))) t)" "((or (= wire 3) (= wire 4)) t)")
    ("M07_proto_vsize_128" "proto_varint_size_bounds" "((< lo 128) 1)" "((<= lo 128) 1)")
    ("M08_proto_vsize_hi8" "proto_varint_size_bounds" "((< hi 8) 5)" "((<= hi 8) 5)")
    ("M09_proto_vsize_hi2g" "proto_varint_size_bounds" "((< hi 2147483648) 9)" "((<= hi 2147483648) 9)")
    ("M10_proto_tag_size_wire6" "proto_tag_size_bounds"
      "(if (and (proto-field-valid? field strict-reserved) (>= wire 0) (<= wire 5))"
      "(if (and (proto-field-valid? field strict-reserved) (>= wire 0) (<= wire 6))")
    ("M11_proto_zigzag_enc_neg" "proto_zigzag64_checked_bijection"
      "(t (let ((u (- -1 x))) (+ (+ u u) 1)))" "(t (let ((u (- -1 x))) (+ (+ u u) 2)))")
    ("M12_proto_zigzag_dec_odd" "proto_zigzag64_checked_bijection" "(- (- 0 (/ z 2)) 1)" "(- 0 (/ z 2))")
    ("M13_proto_write_v64_cont" "proto_write_read_varint64_loop" "(b (if (= rem 1) d (+ d 128)))" "(b (if (= rem 2) d (+ d 128)))")
    ("M14_proto_scan_v_skip_b9" "proto_scan_varint_skip_loop_equiv" "((> b 1) -4)" "((> b 3) -4)")
    ("M15_proto_scan_v_10b_ovf" "proto_scan_varint_sound"
      "((>= b 128) (ProtoVarintRes 0 0 -3))" "((>= b 128) (ProtoVarintRes 0 0 -4))")
    ("M16_proto_scan_v_b9_gt1" "proto_scan_varint_sound" "((> b 1) (ProtoVarintRes 0 0 -4))" "((> b 3) (ProtoVarintRes 0 0 -4))")
    ("M17_proto_scan_v_noncanon" "proto_scan_varint_sound"
      "(if (and strict-canon (> step 0) (= b 0))\n             (ProtoVarintRes 0 0 -10)"
      "(if (and strict-canon (> step 1) (= b 0))\n             (ProtoVarintRes 0 0 -10)")
    ("M18_proto_scan_tag_res" "proto_scan_tag_sound"
      "((and strict-reserved (>= fld 19000) (<= fld 19999)) (ProtoTagRes 0 0 -6))"
      "((and strict-reserved (>= fld 19000) (<= fld 19998)) (ProtoTagRes 0 0 -6))")
    ("M19_proto_scan_tag_wire67" "proto_scan_tag_sound"
      "((or (= wt 6) (= wt 7)) (ProtoTagRes 0 0 -8))" "((= wt 7) (ProtoTagRes 0 0 -8))")
    ("M20_proto_packed_f32_mod" "proto_packed_fixed_sound" "((not (= (mod n 4) 0)) -2)" "((not (= (mod n 2) 0)) -2)")
    ("M21_proto_packed_f64_mod" "proto_packed_fixed_sound" "((not (= (mod n 8) 0)) -2)" "((not (= (mod n 4) 0)) -2)")
    ("M22_proto_msg_i64_trunc" "proto_validate_message_sound"
      "((= wt 1)\n                 (if (< (- end q) 8) -2" "((= wt 1)\n                 (if (< (- end q) 4) -2")
    ("M23_proto_msg_unclosed_grp" "proto_validate_message_sound"
      "((>= pos end) (if (and (= pos end) (= gsp 0)) end -7))" "((>= pos end) (if (= pos end) end -7))")
    ("M24_proto_msg_proto3_grp" "proto_validate_message_sound" "((or (= wt 3) (= wt 4)) -7)" "((= wt 4) -7)")
    ("P25_proto_egroup_any_field" "proto_group_invariants"
      "(if (or (<= gsp 0) (not (= (get-i64 stk (+ 3 (- gsp 1))) fld)))" "(if (or (<= gsp 0) nil)")
    ("P26_proto_group_depth_off_by_one" "proto_group_invariants"
      "(if (or (< gsp 0) (>= gsp max-depth))" "(if (or (< gsp 0) (> gsp max-depth))")
    ("P27_proto_packed_max_items_off_by_one" "proto_packed_varint_budget_sound" "((>= cnt max-items) -9)" "((> cnt max-items) -9)")
    ("M28_proto_zigzag_dec_neg_code" "proto_decode_zigzag64_checked_rejects_neg"
      "(if (< z 0) (res/Err -1)" "(if (< z 0) (res/Err -2)")
    ("M29_proto_zigzag_limb_dec_hi" "proto_zigzag64_limbs_bijection"
      "(if (= (mod zlo 2) 1) (- 4294967295 hi1) hi1)" "(if (= (mod zlo 2) 1) (- 4294967294 hi1) hi1)")
    ("M30_proto_enc_v64_exact_fit" "proto_encode_decode_varint64_roundtrip"
      "(<= sz (- (u8-vec-len out) wp)))\n        (write-varint64-loop"
      "(< sz (- (u8-vec-len out) wp)))\n        (write-varint64-loop")
    ("M31_proto_skip_empty_code" "proto_scan_varint_skip_equiv"
      "((= pos end) -2)\n      (t (scan-varint-skip-loop" "((= pos end) -3)\n      (t (scan-varint-skip-loop")
    ("M32_proto_enc_tag_exact_fit" "proto_encode_decode_tag_roundtrip"
      "(<= sz (- (u8-vec-len out) wp)))\n        (proto-encode-varint64 out wp 0"
      "(< sz (- (u8-vec-len out) wp)))\n        (proto-encode-varint64 out wp 0")
    ("M33_proto_valid_neg_off" "proto_valid_rejects_neg_bounds"
      "(and (>= off 0) (>= n 0) (<= off blen) (<= n (- blen off))\n           (= (proto-validate-message"
      "(and (>= n 0) (<= off blen) (<= n (- blen off))\n           (= (proto-validate-message"))))
