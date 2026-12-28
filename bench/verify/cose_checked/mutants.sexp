(suite
  (name "cose_checked")
  (source "lib/checked_mods/cose_checked.aln")
  (roots-file "bench/verify/cose_checked/cose_roots.txt")
  (roots-module "CoseCheckedExtracted")
  (extracted-mod "CoseCheckedExtracted")
  (proof-file "bench/verify/cose_checked/CoseCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("C01_meta_new_slots_13" "witness_valid_es256_sign1" "(i64-vec-make 14 -1)" "(i64-vec-make 13 -1)")
    ("C02_meta_rc_min_15" "cose_meta_fail_clears_stale_slots"
      "(if (< (i64-vec-len meta) 14) -1 (get-i64 meta 0)))" "(if (< (i64-vec-len meta) 15) -1 (get-i64 meta 0)))")
    ("C03_meta_fail_stale_slot1" "cose_meta_fail_clears_stale_slots"
      "(meta-write-hi (meta-write-lo meta err -1 -1 -1 -1 -1 -1) -1 -1 -1 -1 -1 -1 -1))"
      "(meta-write-hi (meta-write-lo meta err 0 -1 -1 -1 -1 -1) -1 -1 -1 -1 -1 -1 -1))")
    ("C04_meta_fail_stale_slot7" "cose_meta_fail_clears_stale_slots"
      "(meta-write-hi (meta-write-lo meta err -1 -1 -1 -1 -1 -1) -1 -1 -1 -1 -1 -1 -1))"
      "(meta-write-hi (meta-write-lo meta err -1 -1 -1 -1 -1 -1) 0 -1 -1 -1 -1 -1 -1))")
    ("C05_meta_fail_stale_slot13" "cose_meta_fail_clears_stale_slots"
      "(meta-write-hi (meta-write-lo meta err -1 -1 -1 -1 -1 -1) -1 -1 -1 -1 -1 -1 -1))"
      "(meta-write-hi (meta-write-lo meta err -1 -1 -1 -1 -1 -1) -1 -1 -1 -1 -1 -1 0))")
    ("C06_flags_lo_allow_neg1" "cose_validate_invalid_flags_rejected"
      "(< flags 0) (> flags 15)\n           (< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< flags -1) (> flags 15)\n           (< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))")
    ("C07_flags_hi_allow_16" "cose_validate_invalid_flags_rejected"
      "(< flags 0) (> flags 15)\n           (< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< flags 0) (> flags 16)\n           (< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))")
    ("C08_alg_mask_allow_0" "cose_validate_invalid_alg_mask_rejected"
      "(< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< alg-mask 0) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))")
    ("C09_alg_mask_allow_1024" "cose_validate_invalid_alg_mask_rejected"
      "(< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< alg-mask 1) (> alg-mask 1024)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))")
    ("C10_max_payload_allow_neg1" "cose_validate_oob_span_or_max_payload_rejected"
      "(< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< max-payload -1) (> max-payload 16777216))\n       (meta-fail meta -1))")
    ("C11_max_payload_over_16m" "cose_validate_oob_span_or_max_payload_rejected"
      "(< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< max-payload 0) (> max-payload 16777217))\n       (meta-fail meta -1))")
    ("C12_n_over_16m_allowed" "cose_validate_oob_span_or_max_payload_rejected"
      "(> n 16777216)\n           (< flags 0) (> flags 15)\n           (< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(> n 16777217)\n           (< flags 0) (> flags 15)\n           (< alg-mask 1) (> alg-mask 1023)\n           (< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))")
    ("C13_bad_args_err_m2" "cose_validate_oob_span_or_max_payload_rejected"
      "(< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -1))"
      "(< max-payload 0) (> max-payload 16777216))\n       (meta-fail meta -2))")
    ("C14_empty_input_err_m1" "cose_validate_empty_input_rejected" "((= n 0) (meta-fail meta -2))" "((= n 0) (meta-fail meta -1))")
    ("C15_alg_bit_es256_0" "cose_alg_bit_bounds_and_roundtrip" "(-7 1)" "(-7 0)")
    ("C16_alg_bit_es384_0" "cose_alg_bit_bounds_and_roundtrip" "(-35 2)" "(-35 0)")
    ("C17_alg_bit_es512_0" "cose_alg_bit_bounds_and_roundtrip" "(-36 4)" "(-36 0)")
    ("C18_alg_bit_eddsa_0" "cose_alg_bit_bounds_and_roundtrip" "(-8 8)" "(-8 0)")
    ("C19_alg_bit_ps256_0" "cose_alg_bit_bounds_and_roundtrip" "(-37 16)" "(-37 0)")
    ("C20_alg_bit_ps384_0" "cose_alg_bit_bounds_and_roundtrip" "(-38 32)" "(-38 0)")
    ("C21_alg_bit_ps512_0" "cose_alg_bit_bounds_and_roundtrip" "(-39 64)" "(-39 0)")
    ("C22_alg_bit_hmac256_0" "cose_alg_bit_bounds_and_roundtrip" "(5 128)" "(5 0)")
    ("C23_alg_bit_hmac384_0" "cose_alg_bit_bounds_and_roundtrip" "(6 256)" "(6 0)")
    ("C24_alg_bit_hmac512_0" "cose_alg_bit_bounds_and_roundtrip" "(7 512)" "(7 0)")
    ("C25_idx_to_alg_eddsa_swap" "cose_alg_bit_bounds_and_roundtrip" "(3 -8)" "(3 -7)")
    ("C26_sign1_allow_hmac_confusion" "cose_sign1_forbids_mac_algs"
      "((and (= kind 18) (> bit 64)) nil)" "((and (= kind 18) (> bit 128)) nil)")
    ("C27_mac0_allow_sig_confusion" "cose_mac0_forbids_sig_algs"
      "((and (= kind 17) (< bit 128)) nil)" "((and (= kind 17) (< bit 64)) nil)")
    ("C28_alg_mask_bit_inverted" "witness_valid_es256_sign1"
      "(t (= (mod (/ alg-mask bit) 2) 1)))))" "(t (= (mod (/ alg-mask bit) 2) 0)))))")
    ("C29_disallowed_alg_err_m8" "cose_disallowed_alg_rejected_with_neg9"
      "((not (alg-allowed? kind alg-mask (idx-to-alg aidx))) -9)" "((not (alg-allowed? kind alg-mask (idx-to-alg aidx))) -8)")
    ("C30_siglen_es256_63" "cose_alg_sig_len_exact_characterization" "(-7 (= slen 64))" "(-7 (= slen 63))")
    ("C31_siglen_es384_95" "cose_alg_sig_len_exact_characterization" "(-35 (= slen 96))" "(-35 (= slen 95))")
    ("C32_siglen_es512_131" "cose_alg_sig_len_exact_characterization" "(-36 (= slen 132))" "(-36 (= slen 131))")
    ("C33_siglen_eddsa_65" "cose_alg_sig_len_exact_characterization" "(-8 (= slen 64))" "(-8 (= slen 65))")
    ("C34_siglen_ps256_min_255" "cose_alg_sig_len_exact_characterization"
      "(-37 (and (>= slen 256) (<= slen 512)))" "(-37 (and (>= slen 255) (<= slen 512)))")
    ("C35_siglen_ps384_max_513" "cose_alg_sig_len_exact_characterization"
      "(-38 (and (>= slen 256) (<= slen 512)))" "(-38 (and (>= slen 256) (<= slen 513)))")
    ("C36_siglen_hmac256_31" "cose_alg_sig_len_exact_characterization" "(5 (= slen 32))" "(5 (= slen 31))")
    ("C37_siglen_hmac384_47" "cose_alg_sig_len_exact_characterization" "(6 (= slen 48))" "(6 (= slen 47))")
    ("C38_siglen_hmac512_63" "cose_alg_sig_len_exact_characterization" "(7 (= slen 64))" "(7 (= slen 63))")
    ("C39_unprot_alg_err_m6" "cose_unprot_alg_and_crit_forbidden" "((= lbl 1) -7)" "((= lbl 1) -6)")
    ("C40_unprot_crit_err_m7" "cose_unprot_alg_and_crit_forbidden" "((= lbl 2) -11)" "((= lbl 2) -7)")
    ("C41_unprot_shadow_ctype_err_m6" "cose_unprot_alg_and_crit_forbidden"
      "((= lbl 3)\n              (if (= (mod (/ prot-seen 2) 2) 1)\n                -7"
      "((= lbl 3)\n              (if (= (mod (/ prot-seen 2) 2) 1)\n                -6")
    ("C42_unprot_shadow_kid_err_m6" "cose_unprot_alg_and_crit_forbidden"
      "((= lbl 4)\n              (if (= (mod (/ prot-seen 4) 2) 1)\n                -7"
      "((= lbl 4)\n              (if (= (mod (/ prot-seen 4) 2) 1)\n                -6")
    ("C43_unprot_shadow_kid_disabled" "cose_unprot_alg_and_crit_forbidden"
      "((= lbl 4)\n              (if (= (mod (/ prot-seen 4) 2) 1)\n                -7"
      "((= lbl 4)\n              (if (= (mod (/ prot-seen 4) 2) 2)\n                -7")
    ("C44_prot_crit_noflag_err_m5" "cose_prot_crit_forbidden_without_flag"
      "((= lbl 2)\n              (if (not (flag-set? flags 8))\n                -11"
      "((= lbl 2)\n              (if (not (flag-set? flags 8))\n                -5")
    ("C45_prot_crit_allow_noflag" "cose_prot_crit_forbidden_without_flag"
      "((= lbl 2)\n              (if (not (flag-set? flags 8))\n                -11"
      "((= lbl 2)\n              (if (flag-set? flags 8)\n                -11")
    ("C46_flag_bit1_req_tag_inv" "witness_valid_eddsa_sign1" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("C47_flag_bit2_detached_inv" "witness_cve_forbidden_crit_and_detached_payload"
      "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("C48_flag_bit4_cwt_inv" "witness_valid_cwt_claims_map" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("C49_flag_bit8_crit_inv" "witness_cve_forbidden_crit_and_detached_payload"
      "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("C50_missing_alg_err_m5" "witness_cve_header_shadowing_and_unprot_alg" "((= (mod seen 2) 0) -8)" "((= (mod seen 2) 0) -5)")
    ("C51_crit_label1_bit_drop" "witness_cve_forbidden_crit_and_detached_payload"
      "(case lo (1 1) (3 2) (4 4) (else 0)))" "(case lo (1 0) (3 2) (4 4) (else 0)))")
    ("C52_decode_alg_neg_off" "witness_valid_es256_sign1" "(t (- -1 lo)))))" "(t (- 0 lo)))))")
    ("C53_hdr_known_label_drop4" "witness_valid_es256_sign1"
      "(if (and (= mt 0) (= hi 0) (>= lo 1) (<= lo 4)) lo 0)))" "(if (and (= mt 0) (= hi 0) (>= lo 1) (<= lo 3)) lo 0)))")
    ("C54_sign1_kind_17" "witness_valid_es256_sign1"
      "(validate-cose-into buf off n flags alg-mask max-payload 18 meta))"
      "(validate-cose-into buf off n flags alg-mask max-payload 17 meta))")
    ("C55_mac0_kind_18" "witness_valid_hmac256_mac0"
      "(validate-cose-into buf off n flags alg-mask max-payload 17 meta))"
      "(validate-cose-into buf off n flags alg-mask max-payload 18 meta))")
    ("C56_tagged_flag_0" "witness_valid_es256_sign1"
      "(validate-cose-body buf off anext end flags kind 1 alg-mask max-payload meta))"
      "(validate-cose-body buf off anext end flags kind 0 alg-mask max-payload meta))")
    ("C57_untagged_flag_1" "witness_valid_eddsa_sign1"
      "(validate-cose-body buf off hnext end flags kind 0 alg-mask max-payload meta))"
      "(validate-cose-body buf off hnext end flags kind 1 alg-mask max-payload meta))")
    ("C58_outer_arr_len_3" "witness_valid_es256_sign1"
      "((and (= (cbor-mt buf hnext) 4) (= (cbor-arg-hi buf hnext) 0)\n                            (= (cbor-arg-lo buf hnext) 4))"
      "((and (= (cbor-mt buf hnext) 4) (= (cbor-arg-hi buf hnext) 0)\n                            (= (cbor-arg-lo buf hnext) 3))")
    ("C59_untagged_arr_len_3" "witness_valid_eddsa_sign1" "((and (= mt 4) (= hi 0) (= lo 4))" "((and (= mt 4) (= hi 0) (= lo 3))")
    ("C60_detached_null_err_m2" "witness_cve_forbidden_crit_and_detached_payload"
      "((and is-null (not (flag-set? flags 2))) (meta-fail meta -10))" "((and is-null (not (flag-set? flags 2))) (meta-fail meta -2))")
    ("C61_cwt_nonmap_err_m5" "witness_valid_cwt_claims_map"
      "((and (not is-null) (flag-set? flags 4) (< (validate-cwt-payload buf pnext plo) 0))\n             (meta-fail meta -10))"
      "((and (not is-null) (flag-set? flags 4) (< (validate-cwt-payload buf pnext plo) 0))\n             (meta-fail meta -5))")
    ("C62_trailing_bytes_check_inv" "witness_valid_es256_sign1"
      "((not (= (+ snext slo) end)) (meta-fail meta -4))" "((= (+ snext slo) end) (meta-fail meta -4))")
    ("C63_sig_not_bstr_check_inv" "witness_valid_es256_sign1"
      "((not (= smt 2)) (meta-fail meta -12))" "((= smt 2) (meta-fail meta -12))")
    ("C64_bad_sig_len_err_m10" "witness_cve_alg_confusion_and_bad_sig_len"
      "((not (cose-alg-sig-len-ok? alg slo)) (meta-fail meta -12))" "((not (cose-alg-sig-len-ok? alg slo)) (meta-fail meta -10))")
    ("C65_sig_len_check_disabled" "witness_cve_alg_confusion_and_bad_sig_len"
      "((not (cose-alg-sig-len-ok? alg slo)) (meta-fail meta -12))"
      "((and nil (not (cose-alg-sig-len-ok? alg slo))) (meta-fail meta -12))")
    ("C66_pay_max_payload_inv" "witness_valid_es256_sign1"
      "((and (not is-null) (> plo max-payload)) (meta-fail meta -10))" "((and (not is-null) (<= plo max-payload)) (meta-fail meta -10))")
    ("C67_sig_struct_size_hdr11" "witness_encode_sig_structure_roundtrip"
      "(if (or (< ps 0) (< as 0) (< ys 0)) -14 (+ 12 (+ (+ ps as) ys)))))"
      "(if (or (< ps 0) (< as 0) (< ys 0)) -14 (+ 11 (+ (+ ps as) ys)))))")
    ("C68_mac_struct_size_hdr5" "witness_encode_mac_structure_roundtrip"
      "(if (or (< ps 0) (< as 0) (< ys 0)) -14 (+ 6 (+ (+ ps as) ys)))))"
      "(if (or (< ps 0) (< as 0) (< ys 0)) -14 (+ 5 (+ (+ ps as) ys)))))")
    ("C69_sig1_prefix_arr_len" "witness_encode_sig_structure_roundtrip"
      "(put-u8 (put-u8 (put-u8 (put-u8 dst wp 132) (+ wp 1) 106) (+ wp 2) 83) (+ wp 3) 105))"
      "(put-u8 (put-u8 (put-u8 (put-u8 dst wp 131) (+ wp 1) 106) (+ wp 2) 83) (+ wp 3) 105))")
    ("C70_sig1_prefix_char_48" "witness_encode_sig_structure_roundtrip"
      "(put-u8 (put-u8 (put-u8 (put-u8 d1 (+ wp 8) 117) (+ wp 9) 114) (+ wp 10) 101) (+ wp 11) 49)))"
      "(put-u8 (put-u8 (put-u8 (put-u8 d1 (+ wp 8) 117) (+ wp 9) 114) (+ wp 10) 101) (+ wp 11) 48)))")
    ("C71_mac0_prefix_char_49" "witness_encode_mac_structure_roundtrip"
      "(+ wp 4) 67)\n      (+ wp 5) 48))" "(+ wp 4) 67)\n      (+ wp 5) 49))")
    ("C72_encode_sig_dst_clobber" "cose_encode_sig_mac_error_leaves_dst_untouched"
      "(not (check-span (u8-vec-len dst) dst-off total)))\n        dst\n        (let* ((p1 (+ dst-off 12))"
      "(not (check-span (u8-vec-len dst) dst-off total)))\n        (put-u8 dst 0 1)\n        (let* ((p1 (+ dst-off 12))")
    ("C73_encode_mac_dst_clobber" "cose_encode_sig_mac_error_leaves_dst_untouched"
      "(not (check-span (u8-vec-len dst) dst-off total)))\n        dst\n        (let* ((p1 (+ dst-off 6))"
      "(not (check-span (u8-vec-len dst) dst-off total)))\n        (put-u8 dst 0 1)\n        (let* ((p1 (+ dst-off 6))")
    ("C74_encode_sign1_dst_clobber" "cose_encode_sign1_error_leaves_dst_untouched"
      "(not (check-span (u8-vec-len sig) sig-off sig-len))\n              (not (check-span (u8-vec-len dst) dst-off total)))\n        dst"
      "(not (check-span (u8-vec-len sig) sig-off sig-len))\n              (not (check-span (u8-vec-len dst) dst-off total)))\n        (put-u8 dst 0 1)")
    ("C75_encode_sign1_tag_209" "witness_encode_sign1_roundtrip"
      "((d0 !u8-vec) (if tagged (put-u8 dst dst-off 210) dst))" "((d0 !u8-vec) (if tagged (put-u8 dst dst-off 209) dst))")
    ("C76_encode_sign1_prot_es256_5" "witness_encode_sign1_roundtrip" "(-7 4)" "(-7 5)")
    ("C77_encode_sign1_kid_lbl3" "witness_encode_sign1_roundtrip"
      "((d2 !u8-vec) (write-sign1-prot d1 p-prot alg))\n               ((d3 !u8-vec)\n                (if (= kid-len 0)\n                  (put-u8 d2 p-unprot 160)\n                  (write-cbor-bstr (put-u8 (put-u8 d2 p-unprot 161) (+ p-unprot 1) 4)"
      "((d2 !u8-vec) (write-sign1-prot d1 p-prot alg))\n               ((d3 !u8-vec)\n                (if (= kid-len 0)\n                  (put-u8 d2 p-unprot 160)\n                  (write-cbor-bstr (put-u8 (put-u8 d2 p-unprot 161) (+ p-unprot 1) 3)")
    ("C78_pack_prot_res_neg" "cose_pack_fix61_bounds"
      "(+ (* (+ (* (+ (* (+ kid-rel 1) 66) (+ kid-len 1)) 8) seen) 16) alg-idx))"
      "(+ (* (+ (* (+ (* (+ kid-rel 0) 66) (+ kid-len 1)) 8) seen) 16) alg-idx))")
    ("C79_cbor_uint_head_max_drop" "cose_pack_fix61_bounds" "((or (< v 0) (> v 16777216)) -14)" "((or (< v 0) (> v 16777215)) -14)")
    ("C80_cbor_bstr_head_24_break" "witness_encode_sign1_roundtrip" "((< v 24) 1)" "((< v 65) 1)")
    ("C81_float16_neg_nan_0xfe00_accepted" "cose_float16_canon_nan_rejects_neg_nan"
      "(or (<= (mod lo 32768) 31744) (= lo 32256))" "(or (<= (mod lo 32768) 31744) (= (mod lo 32768) 32256))")
    ("C82_float16_nan_0x7e00_rejected" "cose_float16_canon_nan_rejects_neg_nan"
      "(or (<= (mod lo 32768) 31744) (= lo 32256))" "(or (<= (mod lo 32768) 31744) (= lo 32257))")
    ("C83_encode_sign1_16m_cap_off_by_one" "cose_encode_total_16m_wire_cap"
      "(let ((total (+ (+ (+ hdr-sz prot-sz) unprot-sz) (+ pay-sz sig-sz))))\n               (if (> total 16777216) -14 total))"
      "(let ((total (+ (+ (+ hdr-sz prot-sz) unprot-sz) (+ pay-sz sig-sz))))\n               (if (> total 16777217) -14 total))")
    ("C84_encode_sign1_16m_cap_disabled" "cose_encode_total_16m_wire_cap"
      "(let ((total (+ (+ (+ hdr-sz prot-sz) unprot-sz) (+ pay-sz sig-sz))))\n               (if (> total 16777216) -14 total))"
      "(let ((total (+ (+ (+ hdr-sz prot-sz) unprot-sz) (+ pay-sz sig-sz))))\n               total)")
    ("C85_encode_mac0_16m_cap_off_by_one" "cose_encode_total_16m_wire_cap"
      "(let ((total (+ (+ (+ hdr-sz prot-sz) unprot-sz) (+ pay-sz tag-sz))))\n               (if (> total 16777216) -14 total))"
      "(let ((total (+ (+ (+ hdr-sz prot-sz) unprot-sz) (+ pay-sz tag-sz))))\n               (if (> total 16777217) -14 total))")
    ("C86_encode_mac0_dst_clobber" "cose_encode_mac0_error_leaves_dst_untouched"
      "(not (check-span (u8-vec-len tag) tag-off tag-len))\n              (not (check-span (u8-vec-len dst) dst-off total)))\n        dst"
      "(not (check-span (u8-vec-len tag) tag-off tag-len))\n              (not (check-span (u8-vec-len dst) dst-off total)))\n        (put-u8 dst 0 1)")
    ("C87_encode_mac0_tag_210" "witness_encode_mac0_roundtrip"
      "((d0 !u8-vec) (if tagged (put-u8 dst dst-off 209) dst))" "((d0 !u8-vec) (if tagged (put-u8 dst dst-off 210) dst))")
    ("C88_headers_disjoint_skip_eq" "witness_cve_header_shadowing_and_unprot_alg" "((= cmp 0) nil)" "((= cmp 0) t)")
    ("C89_float16_nan_window_widened" "witness_float16_nan_0xfe00_rejected"
      "(or (<= (mod lo 32768) 31744)" "(or (<= (mod lo 32768) 32256)"))))
