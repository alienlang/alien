(suite
  (name "x509_checked")
  (source "lib/x509_checked.aln")
  (roots-file "bench/verify/x509_checked/x509_roots.txt")
  (roots-module "X509CheckedExtracted")
  (extracted-mod "X509CheckedExtracted")
  (proof-file "bench/verify/x509_checked/X509CheckedProof.lean")
  (mutants (
    ("X01_meta_new_slots_15" "x509_meta_new_exact" "(i64-vec-make 16 -1)" "(i64-vec-make 15 -1)")
    ("X02_meta_new_init_0" "x509_meta_new_exact" "(i64-vec-make 16 -1)" "(i64-vec-make 16 0)")
    ("X03_meta_fail_slot1_0" "x509_meta_fail_clears_all_spans"
      "(meta-write-lo meta err -1 -1 -1 -1 -1 -1 -1)" "(meta-write-lo meta err 0 -1 -1 -1 -1 -1 -1)")
    ("X04_meta_fail_slot15_0" "x509_meta_fail_clears_all_spans" ") -1 -1 -1 -1 -1 -1 -1 -1))" ") -1 -1 -1 -1 -1 -1 -1 0))")
    ("X05_flags_hi_8" "x509_flags_bounds_exact" "(and (>= flags 0) (<= flags 7))" "(and (>= flags 0) (<= flags 8))")
    ("X06_flags_lo_m1" "x509_flags_bounds_exact" "(and (>= flags 0) (<= flags 7))" "(and (>= flags -1) (<= flags 7))")
    ("X07_der_allow_indef_80" "x509_der_read_len_nonmalleable_universal" "((= b0 128) -3)" "((= b0 999) -3)")
    ("X08_alg_allow_tag0" "x509_name_and_alg_id_strict_universal"
      "(and (not (= tag 0))\n         (not (= tag 15))" "(and (not (= tag 999))\n         (not (= tag 15))")
    ("X09_der_allow_5_octets" "x509_der_read_len_nonmalleable_universal" "((> k 4) -3)" "((> k 5) -3)")
    ("X10_der_allow_lead_zero" "x509_der_read_len_nonmalleable_universal" "((= f0 0) -3)" "((= f0 999) -3)")
    ("X11_der_allow_k4_highbit" "x509_der_read_len_nonmalleable_universal"
      "((and (= k 4) (>= f0 128)) -3)" "((and (= k 4) (>= f0 256)) -3)")
    ("X12_der_allow_nonmin_long" "x509_der_read_len_nonmalleable_universal" "((< v 128) -3)" "((< v 127) -3)")
    ("X13_ver_allow_explicit_v1" "x509_version_explicit_v1_and_reqv3_universal"
      "((and (not (= v 1)) (not (= v 2))) -6)" "((and (not (= v 0)) (not (= v 1)) (not (= v 2))) -6)")
    ("X14_ver_allow_v4" "x509_version_explicit_v1_and_reqv3_universal"
      "((and (not (= v 1)) (not (= v 2))) -6)" "((and (not (= v 1)) (not (= v 2)) (not (= v 3))) -6)")
    ("X15_ver_reqv3_allow_v2" "x509_version_explicit_v1_and_reqv3_universal"
      "((and (flag-set? flags 1) (not (= v 2))) -6)" "((and (flag-set? flags 1) (not (= v 2)) (not (= v 1))) -6)")
    ("X16_ver_reqv3_allow_v1" "x509_version_explicit_v1_and_reqv3_universal" "((flag-set? flags 1) -6)" "((flag-set? flags 1) 0)")
    ("X17_alg_sub_wrong_code" "x509_alg_substitution_impossibility_universal"
      "((not (slice-eq? buf ser-end tsig-end tbs-end osig-end)) (meta-fail meta -7))"
      "((not (slice-eq? buf ser-end tsig-end tbs-end osig-end)) (meta-fail meta -5))")
    ("X18_slice_eq_len_drop" "x509_alg_substitution_impossibility_universal"
      "(not (= (- a-end a) (- b-end b))))" "(= (- a-end a) -1))")
    ("X19_v1_allow_uid" "x509_v1_v2_version_gated_fields_universal" "(if (= ver 0)\n        -8" "(if (= ver -1)\n        -8")
    ("X20_v2_allow_exts" "x509_v1_v2_version_gated_fields_universal"
      "(if (not (= ver 2))\n               -8" "(if (= ver 0)\n               -8")
    ("X21_v1_allow_exts" "x509_v1_v2_version_gated_fields_universal"
      "(if (not (= ver 2))\n               -8" "(if (= ver 1)\n               -8")
    ("X22_allow_empty_exts" "x509_v1_v2_version_gated_fields_universal"
      "((or (not (= xse x3e)) (>= xsvp xse)) -8)" "((not (= xse x3e)) -8)")
    ("X23_outer_sig_allow_unused" "x509_all_15_error_codes_pinned"
      "(or (not (= sig-end cert-end)) (< svl 2) (not (= unused 0))))" "(or (not (= sig-end cert-end)) (< svl 2) (> unused 7)))")
    ("X24_outer_allow_trail_default" "x509_all_15_error_codes_pinned"
      "(and (not (flag-set? flags 4)) (not (= cert-end end))))" "(and (flag-set? flags 4) (not (= cert-end end))))")
    ("X25_serial_allow_neg" "x509_serial_strict_universal" "((>= b0 128) nil)" "((>= b0 256) nil)")
    ("X26_serial_allow_zero_default" "x509_serial_strict_universal" "((= n 1) (if (= b0 0) (flag-set? flags 2) t))" "((= n 1) t)")
    ("X27_serial_allow_nonmin_zero" "x509_serial_strict_universal" "((= b0 0) (>= (get-u8 buf (+ pos 1)) 128))" "((= b0 0) t)")
    ("X28_serial_allow_21_octets" "x509_serial_strict_universal"
      "(if (or (< n 1) (> n 20) (not (check-span (u8-vec-len buf) pos n)))"
      "(if (or (< n 1) (> n 21) (not (check-span (u8-vec-len buf) pos n)))")
    ("X29_alg_allow_nonempty_null" "x509_name_and_alg_id_strict_universal" "((= tag 5) (= vl 0))" "((= tag 5) (= vl 99))")
    ("X30_leap_drop_div100" "x509_validity_inverted_and_calendar_universal"
      "(if (or (and (= (mod year 4) 0) (not (= (mod year 100) 0))) (= (mod year 400) 0)) 29 28))" "(if (= (mod year 4) 0) 29 28))")
    ("X31_leap_drop_div400" "x509_validity_inverted_and_calendar_universal"
      "(if (or (and (= (mod year 4) 0) (not (= (mod year 100) 0))) (= (mod year 400) 0)) 29 28))"
      "(if (and (= (mod year 4) 0) (not (= (mod year 100) 0))) 29 28))")
    ("X32_days_bad_month_30" "x509_validity_inverted_and_calendar_universal"
      "(if (or (and (= (mod year 4) 0) (not (= (mod year 100) 0))) (= (mod year 400) 0)) 29 28))\n      (t 0)))"
      "(if (or (and (= (mod year 4) 0) (not (= (mod year 100) 0))) (= (mod year 400) 0)) 29 28))\n      (t 30)))")
    ("X33_gentime_allow_pre2050" "x509_validity_inverted_and_calendar_universal"
      "(if (< year 2050) -10 (pack-timestamp year mo da hh mi ss)))))))"
      "(if (< year 1950) -10 (pack-timestamp year mo da hh mi ss)))))))")
    ("X34_validity_allow_inverted" "x509_validity_inverted_and_calendar_universal"
      "((or (not (= (time-tlv-next buf p2) val-end)) (> nb na)) (meta-fail meta -10))"
      "((not (= (time-tlv-next buf p2) val-end)) (meta-fail meta -10))")
    ("X35_enc_val_allow_inverted" "x509_validity_inverted_and_calendar_universal"
      "(if (or (< s1 0) (< s2 0) (> nb-ts na-ts))\n        -10" "(if (or (< s1 0) (< s2 0))\n        -10")
    ("X36_utctime_century_1900" "x509_end_to_end_valid_certs_witnesses"
      "(pack-timestamp (if (>= yy 50) (+ 1900 yy) (+ 2000 yy)) mo da hh mi ss)))))" "(pack-timestamp (+ 1900 yy) mo da hh mi ss)))))")
    ("X37_dup_oid_drop" "x509_all_15_error_codes_pinned"
      "(def- dup-oid-needed? ((ext-cnt i64)) -> bool\n    (> ext-cnt 0))"
      "(def- dup-oid-needed? ((ext-cnt i64)) -> bool\n    (> ext-cnt 99))")
    ("X38_crit_allow_false_wire" "x509_all_15_error_codes_pinned"
      "(and has-crit (or (not (= clen 1)) (not (= cbyte 255)))))"
      "(and has-crit (or (not (= clen 1)) (and (not (= cbyte 255)) (not (= cbyte 0))))))")
    ("X39_bc_allow_pathlen_noca" "x509_basic_constraints_rules_universal"
      "((not (= (get-u8 buf vp) 1)) -12)" "((not (= (get-u8 buf vp) 1)) 0)")
    ("X40_bc_allow_explicit_false" "x509_basic_constraints_rules_universal"
      "(if (or (not (= bvl 1)) (not (= (get-u8 buf bvp) 255)))\n                     -12"
      "(if (not (= bvl 1))\n                     -12")
    ("X41_bc_allow_pathlen_65" "x509_basic_constraints_rules_universal"
      "(if (and (>= pl 0) (<= pl 64)) (+ 1 pl) -12)" "(if (and (>= pl 0) (<= pl 65)) (+ 1 pl) -12)")
    ("X42_enc_bc_allow_noca_pl" "x509_basic_constraints_rules_universal"
      "((not is-ca) (if (= pathlen -1) 2 -12))" "((not is-ca) 2)")
    ("X43_enc_bc_allow_pl_65" "x509_basic_constraints_rules_universal"
      "((and (>= pathlen 0) (<= pathlen 64)) 8)" "((and (>= pathlen 0) (<= pathlen 65)) 8)")
    ("X44_ku_allow_kcs_noca" "x509_key_cert_sign_without_ca_universal"
      "((and key-cert-sign (< ca-state 0)) -13)" "((and key-cert-sign (< ca-state -2)) -13)")
    ("X45_ku_wrong_kcs_mask" "x509_key_cert_sign_without_ca_universal"
      "(let ((key-cert-sign (= (mod (/ ku-bits 1024) 2) 1)))" "(let ((key-cert-sign (= (mod (/ ku-bits 2048) 2) 1)))")
    ("X46_ku_allow_zero_val" "x509_key_cert_sign_without_ca_universal"
      "(if (and (> b1 0) (= unused (ctz-byte b1))) (* b1 256) -13)))" "(if (and (>= b1 0) (= unused (ctz-byte b1))) (* b1 256) -13)))")
    ("X47_enc_ku_allow_zero" "x509_key_cert_sign_without_ca_universal"
      "((or (< ku-bits 128) (> ku-bits 65408) (not (= (mod ku-bits 128) 0))) -13)"
      "((or (< ku-bits 0) (> ku-bits 65408) (not (= (mod ku-bits 128) 0))) -13)")
    ("X48_unk_crit_allow" "x509_unknown_critical_ext_universal"
      "((and crit (not (x509-known-crit-oid? buf ovp ovl))) -14)" "((and crit nil) -14)")
    ("X49_known_crit_drop_37" "x509_unknown_critical_ext_universal"
      "(15 t) (17 t) (19 t) (37 t) (else nil))))" "(15 t) (17 t) (19 t) (else nil))))")
    ("X50_san_dns_allow_nul" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(and (>= b 33) (<= b 126)))" "(or (= b 0) (and (>= b 33) (<= b 126))))")
    ("X51_san_dns_allow_sp" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(and (>= b 33) (<= b 126)))" "(and (>= b 32) (<= b 126)))")
    ("X52_san_dns_allow_del" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(and (>= b 33) (<= b 126)))" "(and (>= b 33) (<= b 127)))")
    ("X53_san_dns_allow_empty" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(def- san-dns-len-ok? ((n i64)) -> bool\n    (> n 0))" "(def- san-dns-len-ok? ((n i64)) -> bool\n    (>= n 0))")
    ("X54_san_ip_allow_8" "x509_san_nul_cve_2009_2408_and_ip_universal" "(or (= n 4) (= n 16)))" "(or (= n 4) (= n 8) (= n 16)))")
    ("X55_san_ip_drop_16" "x509_end_to_end_valid_certs_witnesses" "(or (= n 4) (= n 16)))" "(= n 4))")
    ("X56_enc_san_allow_nul" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "((or (< n 1) (not (san-dns-ok-loop dns pos (+ pos n) n))) -15)" "((< n 1) -15)")
    ("X57_tag_allow_constr_univ" "x509_name_and_alg_id_strict_universal"
      "(not (and (>= tag 32) (< tag 64) (not (= tag 48)) (not (= tag 49))))))"
      "(not (and (>= tag 32) (< tag 33) (not (= tag 48)) (not (= tag 49))))))")
    ("X58_der_len_size_max_hi" "x509_encoders_roundtrip_and_untouched_witnesses"
      "((or (< n 0) (> n 2147483647)) -1)" "((or (< n 0) (> n 2147483648)) -1)")
    ("X59_enc_san_size_allow_0" "x509_encoders_roundtrip_and_untouched_witnesses"
      "(if (< dns-len 1)\n      -15" "(if (< dns-len 0)\n      -15")
    ("X60_wrapper_valid_p_ge_m1" "x509_wrapper_propagation_universal"
      "(> (x509-validate buf pos n flags max-cert max-exts) 0))" "(>= (x509-validate buf pos n flags max-cert max-exts) -1))")
    ("X61_wrapper_val_empty_m1" "x509_wrapper_propagation_universal" "((= n 0) -2)" "((= n 0) -1)")
    ("X62_cap_oversize_m1" "x509_wrapper_propagation_universal"
      "((and (not (flag-set? flags 4)) (> n max-cert)) -3)" "((and (not (flag-set? flags 4)) (> n max-cert)) -1)")
    ("X63_meta_rc_small_0" "x509_validate_into_undersized_meta_universal"
      "(if (< (i64-vec-len meta) 16) -1 (get-i64 meta 0)))" "(if (< (i64-vec-len meta) 16) 0 (get-i64 meta 0)))")
    ("X64_enc_bc_ca_byte_0" "x509_encoders_roundtrip_and_untouched_witnesses"
      "(+ dst-off 2) 1) (+ dst-off 3) 1) (+ dst-off 4) 255))" "(+ dst-off 2) 1) (+ dst-off 3) 1) (+ dst-off 4) 0))")
    ("X65_enc_ku_ctz_corrupt" "x509_encoders_roundtrip_and_untouched_witnesses" "((= (mod b 4) 2) 1)" "((= (mod b 4) 2) 0)")
    ("X66_enc_val_gen_tag" "x509_encoders_roundtrip_and_untouched_witnesses"
      "((d0 !u8-vec) (put-u8 (put-u8 dst wp 24) (+ wp 1) 15))" "((d0 !u8-vec) (put-u8 (put-u8 dst wp 23) (+ wp 1) 15))")
    ("X67_san_allow_a2" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(= tag 160) (= tag 163) (= tag 164) (= tag 165)))" "(= tag 160) (= tag 162) (= tag 163) (= tag 164) (= tag 165)))")
    ("X68_san_allow_a7" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(= tag 160) (= tag 163) (= tag 164) (= tag 165)))" "(= tag 160) (= tag 163) (= tag 164) (= tag 165) (= tag 167)))")
    ("X69_san_rfc822_skip_nul" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(or (= tag 129) (= tag 130) (= tag 134)))" "(or (= tag 130) (= tag 134)))")
    ("X70_known_crit_allow_30_nc" "x509_unknown_critical_ext_universal"
      "(15 t) (17 t) (19 t) (37 t) (else nil))))" "(15 t) (17 t) (19 t) (30 t) (37 t) (else nil))))")
    ("X71_known_crit_allow_14_ski" "x509_unknown_critical_ext_universal"
      "(15 t) (17 t) (19 t) (37 t) (else nil))))" "(14 t) (15 t) (17 t) (19 t) (37 t) (else nil))))")
    ("X72_eku_allow_empty" "x509_unknown_critical_ext_universal"
      "((>= vp se) -12)\n            (t (eku-loop buf vp se (- se vp))))))))"
      "((> vp se) -12)\n            (t (eku-loop buf vp se (- se vp))))))))")
    ("X73_ku_drop_ctz_check" "x509_key_cert_sign_without_ca_universal"
      "(if (and (> b1 0) (= unused (ctz-byte b1))) (* b1 256) -13)))" "(if (> b1 0) (* b1 256) -13)))")
    ("X74_ku_allow_undef_bits" "x509_key_cert_sign_without_ca_universal"
      "(if (and (= b2 128) (= unused (ctz-byte b2))) (+ (* b1 256) b2) -13))))))))"
      "(if (and (> b2 0) (= unused (ctz-byte b2))) (+ (* b1 256) b2) -13))))))))")
    ("X75_enc_ku_allow_undef_bit" "x509_key_cert_sign_without_ca_universal"
      "((or (< ku-bits 128) (> ku-bits 65408) (not (= (mod ku-bits 128) 0))) -13)" "((or (< ku-bits 128) (> ku-bits 65408)) -13)")
    ("X76_pathlen_drop_kcs_req" "x509_key_cert_sign_without_ca_universal"
      "((and (>= ca-state 0) (<= ca-state 64) (not key-cert-sign)) -13)"
      "((and (>= ca-state 0) (<= ca-state -1) (not key-cert-sign)) -13)")
    ("X77_name_allow_empty_iss" "x509_name_and_alg_id_strict_universal" "((= vp ne) (if allow-empty ne -5))" "((= vp ne) ne)")
    ("X78_name_allow_empty_sub" "x509_name_and_alg_id_strict_universal"
      "((and (= (der-len-val buf (+ val-end 1)) 0)\n                               (not (= (/ opt 536870912) 1)))"
      "((and (= (der-len-val buf (+ val-end 1)) -1)\n                               (not (= (/ opt 536870912) 1)))")
    ("X79_name_allow_cn_nul" "x509_name_and_alg_id_strict_universal"
      "(not (and (= hi 0) (= lo 0)))" "(not (and (= hi 999) (= lo 0)))")
    ("X80_alg_allow_tag32" "x509_name_and_alg_id_strict_universal"
      "(not (and (>= tag 32) (< tag 64) (not (= tag 48)) (not (= tag 49))))))"
      "(not (and (>= tag 33) (< tag 64) (not (= tag 48)) (not (= tag 49))))))")
    ("X81_utf8_allow_overlong_c0" "x509_name_and_alg_id_strict_universal"
      "((and (>= b0 194) (<= b0 223))" "((and (>= b0 192) (<= b0 223))")
    ("X82_rdn_drop_set_order" "x509_name_and_alg_id_strict_universal"
      "((and (>= prev-s 0) (der-slice-lt? buf p ne prev-s prev-e)) -5)"
      "((and (>= prev-s 999999) (der-slice-lt? buf p ne prev-s prev-e)) -5)")
    ("X83_atv_skip_constr_der" "x509_name_and_alg_id_strict_universal"
      "((and (der-constructed-tag? vtag) (> vvl 0))\n                          (let ((cr (x509-der-validate-seq-tlvs buf vvp ae -5)))"
      "((and (der-constructed-tag? vtag) (> vvl 999999))\n                          (let ((cr (x509-der-validate-seq-tlvs buf vvp ae -5)))")
    ("X84_san_a4_skip_validate_name" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "((= tag 164) (if (= (validate-name buf gvp ge nil) ge) 0 -15))" "((= tag 164) (x509-der-validate-seq-tlvs buf gvp ge -15))")
    ("X85_san_a0_skip_explicit_0" "x509_san_nul_cve_2009_2408_and_ip_universal" "((= oe end) -15)" "((= oe end) 0)")
    ("X86_san_a5_skip_ediparty" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "((= tag 165) (validate-san-ediparty buf gvp ge))" "((= tag 165) (x509-der-validate-seq-tlvs buf gvp ge -15))")
    ("X87_san_a5_allow_missing_1" "x509_san_nul_cve_2009_2408_and_ip_universal" "((= p1 end) -15)" "((= p1 end) 0)")
    ("X88_der_canon_skip_nested" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "((> vl 0) (der-canon-tlvs-loop buf vp nxt (+ d 1) cur e1 e2 e3 err (- rem 1)))"
      "((> vl 999999) (der-canon-tlvs-loop buf vp nxt (+ d 1) cur e1 e2 e3 err (- rem 1)))")
    ("X89_prim_bool_allow_01" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(or (= b 0) (= b 255))" "(or (= b 0) (= b 1) (= b 255))")
    ("X90_prim_printable_allow_at" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(= b 58) (= b 61) (= b 63)))" "(= b 58) (= b 61) (= b 63) (= b 64)))")
    ("X91_prim_int_allow_nonmin" "x509_name_and_alg_id_strict_universal"
      "(not (and (= b0 0) (< b1 128)))" "(not (and (= b0 0) (< b1 0)))")
    ("X92_tag_allow_prim_seq" "x509_name_and_alg_id_strict_universal" "(not (= tag 16))" "(not (= tag 999))")
    ("X93_der_canon_skip_empty_depth" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "((>= d 4) err)" "((and (>= d 4) (> vl 0)) err)")
    ("X94_rdn_reject_equal_atvs" "x509_name_and_alg_id_strict_universal"
      "((and (>= prev-s 0) (der-slice-lt? buf p ne prev-s prev-e)) -5)"
      "((and (>= prev-s 0) (not (der-slice-lt? buf prev-s prev-e p ne))) -5)")
    ("X95_t61_allow_ff" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(and (>= b 230) (<= b 252))))" "(and (>= b 230) (<= b 255))))")
    ("X96_bmp_allow_surrogate" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(not (and (>= hi 216) (<= hi 223)))))" "(not (and (>= hi 217) (<= hi 223)))))")
    ("X97_univ_allow_gt_10ffff" "x509_san_nul_cve_2009_2408_and_ip_universal" "(<= b1 16)" "(<= b1 17)")
    ("X98_univ_allow_surrogate" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(not (and (= b1 0) (>= b2 216) (<= b2 223)))))))" "(not (and (= b1 0) (>= b2 217) (<= b2 223)))))))")
    ("X99_tag_allow_reserved_0f" "x509_name_and_alg_id_strict_universal" "(not (= tag 15))" "(not (= tag 999))")
    ("X100_prim_enum_skip_int_check" "x509_name_and_alg_id_strict_universal"
      "((or (= tag 2) (= tag 10)) (der-int-valid? buf vp vl))" "((= tag 2) (der-int-valid? buf vp vl))")
    ("X101_t61_allow_dangling_diacritic" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(def- t61-diacritic? ((b i64)) -> bool (and (>= b 193) (<= b 207)))"
      "(def- t61-diacritic? ((b i64)) -> bool (and (>= b 250) (<= b 207)))")
    ("X102_prim_rel_oid_skip_check" "x509_san_nul_cve_2009_2408_and_ip_universal"
      "(def- der-oid-tag? ((tag i64)) -> bool (or (= tag 6) (= tag 13)))" "(def- der-oid-tag? ((tag i64)) -> bool (= tag 6))")
    ("X103_tag_allow_prim_ext_08" "x509_name_and_alg_id_strict_universal"
      "(not (= tag 8))" "(not (= tag 999))")
    ("X104_tag_allow_prim_epdv_0b" "x509_name_and_alg_id_strict_universal"
      "(not (= tag 11))" "(not (= tag 999))")
    ("X105_tag_allow_prim_cstr_1d" "x509_name_and_alg_id_strict_universal"
      "(not (= tag 29))" "(not (= tag 999))")
    ("X106_str_drop_tag_07" "x509_name_and_alg_id_strict_universal"
      "(or (= tag 7) (= tag 18)" "(or (= tag 999) (= tag 18)")
    ("X107_str_drop_tag_21" "x509_name_and_alg_id_strict_universal"
      "(= tag 19) (= tag 21)" "(= tag 19) (= tag 999)")
    ("X108_str_drop_tag_25" "x509_name_and_alg_id_strict_universal"
      "(= tag 22) (= tag 25)" "(= tag 22) (= tag 999)")
    ("X109_str_drop_tag_27" "x509_name_and_alg_id_strict_universal"
      "(= tag 26) (= tag 27)))" "(= tag 26) (= tag 999)))")
    ("X110_str_byte_24_drop_digit" "x509_name_and_alg_id_strict_universal"
      "((= tag 24) (ascii-digit? b))" "((= tag 24) t)")
    ("X111_gentime_drop_z" "x509_name_and_alg_id_strict_universal"
      "(not (= (get-u8 buf (- (+ pos n) 1)) 90)))" "nil)")
    ("X112_gentime_drop_calendar" "x509_name_and_alg_id_strict_universal"
      "(< (pack-timestamp (+ (* cc 100) yy) mo da hh mi ss) 0))" "nil)")
    ("X113_gentime_allow_n16" "x509_name_and_alg_id_strict_universal"
      "((< n 17) nil)" "((< n 16) nil)")
    ("X114_gentime_allow_comma" "x509_name_and_alg_id_strict_universal"
      "(not (= (get-u8 buf (+ pos 14)) 46))" "nil")
    ("X115_gentime_allow_trail0" "x509_name_and_alg_id_strict_universal"
      "(= (get-u8 buf (- (+ pos n) 2)) 48))" "nil)")
    ("X116_gentime_skip_frac_digits" "x509_name_and_alg_id_strict_universal"
      "(str-bytes-ok-loop buf 24 (+ pos 15) (- (+ pos n) 1) (- n 16))" "t")
    ("X117_prim_utc_skip" "x509_name_and_alg_id_strict_universal"
      "((= tag 23) (>= (x509-parse-time-utc buf vp vl) 0))" "((= tag 23) t)")
    ("X118_prim_gen_skip" "x509_name_and_alg_id_strict_universal"
      "((= tag 24) (der-gentime-valid? buf vp vl))" "((= tag 24) t)")
    ("X119_ext_unk_allow_empty" "x509_unknown_critical_ext_universal"
      "(if (or (< pos 0) (>= pos end) (> end (u8-vec-len buf)))"
      "(if (or (< pos 0) (> pos end) (> end (u8-vec-len buf)))")
    ("X120_ext_unk_allow_bad_tag" "x509_unknown_critical_ext_universal"
      "(if (der-tag-valid? b0) (+ pos 1) -12)" "(+ pos 1)")
    ("X121_ext_unk_allow_bad_len" "x509_unknown_critical_ext_universal"
      "(if (< ivp 0)\n              ivp" "(if (< ivp 0)\n              0")
    ("X122_ext_unk_allow_trail" "x509_unknown_critical_ext_universal"
      "((not (= (+ ivp ivl) end)) -12)" "(nil -12)")
    ("X123_ext_unk_allow_bad_prim" "x509_unknown_critical_ext_universal"
      "((der-prim-val-ok? buf itag ivp ivl) 0)" "(t 0)")
    ("X124_bc_drop_noncrit_kcs" "x509_key_cert_sign_without_ca_universal"
      "((and key-cert-sign (not bc-crit)) -13)" "((and key-cert-sign nil) -13)")
    ("X125_bc_force_crit_true" "x509_key_cert_sign_without_ca_universal"
      "(pack-ext-step bcr ku-bits san-crit (or bc-crit crit))))"
      "(pack-ext-step bcr ku-bits san-crit t)))")
    ("X126_ext_unk_skip_der" "x509_unknown_critical_ext_universal"
      "(let ((ur (validate-ext-der-tlv buf vvp ve)))\n         (if (< ur 0)\n           ur"
      "(let ((ur 0))\n         (if (< ur 0)\n           ur")
    ("X127_exts_loop_drop_nbc" "x509_key_cert_sign_without_ca_universal"
      "((nbc (= (/ pr 16777216) 1))" "((nbc t)")
    ("X128_ext_tag_drop_high_form" "x509_unknown_critical_ext_universal"
      "((not (= (mod b0 32) 31))" "(t")
    ("X129_ext_tag_allow_0x3f" "x509_unknown_critical_ext_universal"
      "((= b0 63) -12)" "((= b0 999) -12)")
    ("X130_ext_tag_drop_trunc1" "x509_unknown_critical_ext_universal"
      "((>= (+ pos 1) end) -2)" "((>= (+ pos 1) (+ end 1)) -2)")
    ("X131_ext_tag_allow_b1_lt31" "x509_unknown_critical_ext_universal"
      "((or (< b1 31) (= b1 128)) -12)" "((or (< b1 30) (= b1 128)) -12)")
    ("X132_ext_tag_allow_b1_128" "x509_unknown_critical_ext_universal"
      "((or (< b1 31) (= b1 128)) -12)" "((or (< b1 31) (= b1 999)) -12)")
    ("X133_ext_tag_drop_trunc2" "x509_unknown_critical_ext_universal"
      "((>= (+ pos 2) end) -2)" "((>= (+ pos 2) (+ end 1)) -2)")
    ("X134_ext_tag_drop_trunc3" "x509_unknown_critical_ext_universal"
      "((>= (+ pos 3) end) -2)" "((>= (+ pos 3) (+ end 1)) -2)")
    ("X135_ext_tag_drop_trunc4" "x509_unknown_critical_ext_universal"
      "((>= (+ pos 4) end) -2)" "((>= (+ pos 4) (+ end 1)) -2)")
    ("X136_ext_tag_allow_overlong" "x509_unknown_critical_ext_universal"
      "((< (get-u8 buf (+ pos 4)) 128) (+ pos 5))\n             (t -12)"
      "((< (get-u8 buf (+ pos 4)) 128) (+ pos 5))\n             (t (+ pos 5))")
    ("X137_ext_tlv_ignore_lpos_err" "x509_unknown_critical_ext_universal"
      "(if (< lpos 0)\n          lpos" "(if (< lpos 0)\n          0")
    ("X138_tag_reject_end1" "x509_unknown_critical_ext_universal"
      "((< b1 128) (+ pos 2))" "((< b1 127) (+ pos 2))")
    ("X139_tag_reject_end2" "x509_unknown_critical_ext_universal"
      "((< (get-u8 buf (+ pos 2)) 128)" "((< (get-u8 buf (+ pos 2)) 127)")
    ("X140_tag_reject_end3" "x509_unknown_critical_ext_universal"
      "((< (get-u8 buf (+ pos 3)) 128)" "((< (get-u8 buf (+ pos 3)) 127)")
    ("X141_tag_reject_end4" "x509_unknown_critical_ext_universal"
      "((< (get-u8 buf (+ pos 4)) 128)" "((< (get-u8 buf (+ pos 4)) 127)")
    ("X142_san_force_ca" "x509_key_cert_sign_without_ca_universal"
      "(pack-ext-step (ca-state-code ca-state) ku-bits (or san-crit crit)"
      "(pack-ext-step 100 ku-bits (or san-crit crit)")
    ("X143_eku_force_ca" "x509_key_cert_sign_without_ca_universal"
      "er\n           (pack-ext-step (ca-state-code ca-state) ku-bits"
      "er\n           (pack-ext-step 100 ku-bits")
    ("X144_unk_force_ca" "x509_key_cert_sign_without_ca_universal"
      "ur\n           (pack-ext-step (ca-state-code ca-state) ku-bits"
      "ur\n           (pack-ext-step 100 ku-bits")
    ("X145_seed_force_ca" "x509_key_cert_sign_without_ca_universal"
      "-1 0 nil nil (+ max-exts 1)" "100 0 nil nil (+ max-exts 1)")
    ("X146_unk_san_as_bc" "x509_key_cert_sign_without_ca_universal"
      "ku-bits san-crit bc-crit))))))" "ku-bits san-crit (or bc-crit san-crit)))))))")
    ("X147_ku_san_as_bc" "x509_key_cert_sign_without_ca_universal"
      "kur san-crit bc-crit)" "kur san-crit (or bc-crit san-crit))"))))
