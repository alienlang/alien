(suite
  (name "quic_checked")
  (source "lib/checked_mods/quic_checked.aln")
  (roots-file "bench/verify/quic_checked/quic_roots.txt")
  (roots-module "QuicCheckedExtracted")
  (extracted-mod "QuicCheckedExtracted")
  (proof-file "bench/verify/quic_checked/QuicCheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("Q01_u62_valid_hi_cap" "quic_u62_valid_iff"
      "(<= hi 1073741823) (>= lo 0) (<= lo 4294967295))" "(<= hi 1073741824) (>= lo 0) (<= lo 4294967295))")
    ("Q02_u62_le_strict_lo" "quic_u62_le_iff_val"
      "(or (< ahi bhi) (and (= ahi bhi) (<= alo blo)))" "(or (< ahi bhi) (and (= ahi bhi) (< alo blo)))")
    ("Q03_u62_add_fits_carry" "quic_u62_add_fits_iff_val" "(carry (if (>= lsum 4294967296) 1 0))" "(carry 0)")
    ("Q04_u62_le_2p60_eq_lo" "quic_u62_le_2p60_iff_val"
      "(or (< hi 268435456) (and (= hi 268435456) (= lo 0)))" "(or (< hi 268435456) (and (= hi 268435456) (<= lo 1)))")
    ("Q05_u62_sub_borrow" "quic_u62_sub_no_underflow" "(- (- ahi bhi) (if (< alo blo) 1 0))" "(- (- ahi bhi) 0)")
    ("Q06_varint_sz_64" "quic_varint_size_u62_classification" "((< lo 64) 1)" "((<= lo 64) 1)")
    ("Q07_varint_sz_16384" "quic_varint_size_u62_classification" "((< lo 16384) 2)" "((<= lo 16384) 2)")
    ("Q08_varint_encode_tag2" "quic_varint_encode_scan_roundtrip"
      "(put-u8 out wp (+ 64 (/ lo 256)))" "(put-u8 out wp (+ 128 (/ lo 256)))")
    ("Q09_varint_nonmin_2b" "quic_scan_varint_strict_rejects_nonminimal"
      "((and strict-minimal (< (varint-lo buf pos) 64)) -3)" "((and strict-minimal (< (varint-lo buf pos) 63)) -3)")
    ("Q10_varint_nonmin_4b" "quic_scan_varint_strict_rejects_nonminimal"
      "((and strict-minimal (< (varint-lo buf pos) 16384)) -3)" "((and strict-minimal (< (varint-lo buf pos) 16383)) -3)")
    ("Q11_varint_nonmin_8b" "quic_scan_varint_strict_rejects_nonminimal"
      "((and strict-minimal (= (varint-hi buf pos) 0) (< (varint-lo buf pos) 1073741824))"
      "((and strict-minimal (= (varint-hi buf pos) 0) (< (varint-lo buf pos) 1073741823))")
    ("Q12_long_pkt_type_v2" "quic_long_pkt_type_v1_v2"
      "(cond ((= raw-type 1) 0) ((= raw-type 2) 1) ((= raw-type 3) 2) (t 3))"
      "(cond ((= raw-type 1) 1) ((= raw-type 2) 1) ((= raw-type 3) 2) (t 3))")
    ("Q13_short_hdr_fixed_bit" "quic_validate_short_hdr_exact"
      "((>= b0 128) -4)\n           ((not (= (mod (/ b0 64) 2) 1)) -5)"
      "((>= b0 128) -4)\n           ((and (not t) (not (= (mod (/ b0 64) 2) 1))) -5)")
    ("Q14_short_hdr_dcid_20" "quic_validate_short_hdr_exact"
      "((or (< dcid-len 0) (> dcid-len 20)) -6)" "((or (< dcid-len 0) (> dcid-len 21)) -6)")
    ("Q15_long_hdr_fixed_bit" "quic_validate_long_hdr_rejects_form_fixed_cid"
      "((not (= (mod (/ b0 64) 2) 1)) (long-hdr-err -5))" "((and nil (not (= (mod (/ b0 64) 2) 1))) (long-hdr-err -5))")
    ("Q16_long_hdr_dcid_20" "quic_validate_long_hdr_rejects_form_fixed_cid"
      "((> dlen 20) (long-hdr-err -6))" "((> dlen 21) (long-hdr-err -6))")
    ("Q17_long_hdr_scid_20" "quic_validate_long_hdr_rejects_form_fixed_cid"
      "((> slen 20) (long-hdr-err -6))" "((> slen 21) (long-hdr-err -6))")
    ("Q18_long_hdr_vn_mod4" "quic_validate_long_hdr_vn_exact" "(if (or (< rem 4) (not (= (mod rem 4) 0)))" "(if (< rem 4)")
    ("Q19_long_hdr_retry_17b" "quic_validate_long_hdr_retry_min_tag"
      "(if (< rem 17)\n                          (long-hdr-err -2)" "(if (< rem 16)\n                          (long-hdr-err -2)")
    ("Q20_utf8_overlong_c0" "quic_utf8_step_rfc3629_sound" "((and (>= b0 194) (<= b0 223))" "((and (>= b0 192) (<= b0 223))")
    ("Q21_utf8_surrogate_ed" "quic_utf8_step_rfc3629_sound"
      "(let ((b1 (get-u8 buf (+ pos 1)))) (and (>= b1 128) (<= b1 159)))"
      "(let ((b1 (get-u8 buf (+ pos 1)))) (and (>= b1 128) (<= b1 191)))")
    ("Q22_utf8_above_10ffff" "quic_utf8_step_rfc3629_sound"
      "(let ((b1 (get-u8 buf (+ pos 1)))) (and (>= b1 128) (<= b1 143)))"
      "(let ((b1 (get-u8 buf (+ pos 1)))) (and (>= b1 128) (<= b1 191)))")
    ("Q23_ack_range_underflow" "quic_ack_range_no_underflow" "(if (not (quic-u62-le? g2hi g2lo shi slo))" "(if nil")
    ("Q24_ack_first_range_underflow" "quic_scan_ack_frame_rejects_underflow_and_excess_ranges"
      "((not (quic-u62-le? fhi flo lhi llo)) -7)" "((and nil (not (quic-u62-le? fhi flo lhi llo))) -7)")
    ("Q25_crypto_u62_overflow" "quic_scan_crypto_frame_rejects_u62_overflow_and_truncation"
      "((not (quic-u62-add-fits? ohi olo lhi llo)) -8)\n                ((not (u62-fits-rem? lhi llo (- end p2))) -2)"
      "((and nil (not (quic-u62-add-fits? ohi olo lhi llo))) -8)\n                ((not (u62-fits-rem? lhi llo (- end p2))) -2)")
    ("Q26_stream_u62_overflow" "quic_scan_stream_frame_rejects_u62_overflow_and_bounds"
      "((not (quic-u62-add-fits? ohi olo lhi llo)) -8)\n                        ((not (u62-fits-rem? lhi llo (- end p3))) -2)"
      "((and nil (not (quic-u62-add-fits? ohi olo lhi llo))) -8)\n                        ((not (u62-fits-rem? lhi llo (- end p3))) -2)")
    ("Q27_max_streams_2p60" "quic_scan_max_streams_rejects_over_2p60"
      "((quic-u62-le-2p60? (varint-hi buf pos) (varint-lo buf pos)) p1)" "(t p1)")
    ("Q28_new_cid_retire_seq" "quic_scan_new_cid_enforces_retire_and_cid_len"
      "((not (quic-u62-le? rhi rlo shi slo)) -11)" "((and (not t) (not (quic-u62-le? rhi rlo shi slo))) -11)")
    ("Q29_new_cid_len_range" "quic_scan_new_cid_enforces_retire_and_cid_len"
      "((or (< clen 1) (> clen 20)) -6)" "((or (< clen 0) (> clen 20)) -6)")
    ("Q30_new_token_zero_len" "quic_scan_new_token_rejects_zero_len"
      "((and (= lhi 0) (= llo 0)) -9)" "((and (not t) (= lhi 0) (= llo 0)) -9)")
    ("Q31_unknown_frame_accept" "quic_scan_frame_rejects_unknown"
      "((= ft 29) (scan-close-frame buf p0 end strict-minimal nil check-utf8))\n            (t -13)"
      "((= ft 29) (scan-close-frame buf p0 end strict-minimal nil check-utf8))\n            (t p0)")
    ("Q32_valid_neg_bounds" "quic_validate_frames_exact_and_fail_closed"
      "(def quic-valid? ((buf u8-vec) (off i64) (n i64) (max-frames i64)) -> bool\n    (if (or (< off 0) (<= n 0) (not (check-span (u8-vec-len buf) off n)))\n      nil"
      "(def quic-valid? ((buf u8-vec) (off i64) (n i64) (max-frames i64)) -> bool\n    (if (or (< off 0) (<= n 0) (not (check-span (u8-vec-len buf) off n)))\n      t")
    ("Q33_frame_type_nonminimal" "quic_scan_frame_rejects_nonminimal_type"
      "(let ((p0 (scan-varint-next buf pos end t)))" "(let ((p0 (scan-varint-next buf pos end strict-minimal)))")
    ("Q34_long_hdr_zero_len" "quic_validate_long_hdr_ok_bounds"
      "(if (or (and (= lhi 0) (= llo 0))\n                                            (not (u62-fits-rem? lhi llo (- end ppos))))"
      "(if (not (u62-fits-rem? lhi llo (- end ppos)))")
    ("Q35_long_hdr_unsup_ver" "quic_validate_long_hdr_rejects_unsupported_version"
      "((and (not (= ver 1)) (not (= ver 1798521807))) (long-hdr-err -14))"
      "((and nil (not (= ver 1)) (not (= ver 1798521807))) (long-hdr-err -14))")
    ("Q36_ack_loop_stale_smallest" "quic_ack_ranges_loop_sound"
      "(ack-ranges-loop buf p2 end strict-minimal\n                                   (ack-next-shi ghi glo rhi rlo shi slo)\n                                   (ack-next-slo glo rlo slo)\n                                   (- rem 1))"
      "(ack-ranges-loop buf p2 end strict-minimal\n                                   shi\n                                   slo\n                                   (- rem 1))")
    ("Q37_ack_next_slo_drops_rlo" "quic_ack_range_no_underflow"
      "(u62-sub-lo (u62-sub-lo slo (u62-add-lo glo 2)) rlo)" "(u62-sub-lo (u62-sub-lo slo (u62-add-lo glo 2)) 0)")
    ("Q38_reset_stream_2_varints" "quic_scan_frame_sound"
      "((= ft 4) (skip-varints buf p0 end strict-minimal 3))" "((= ft 4) (skip-varints buf p0 end strict-minimal 2))")
    ("Q39_ack_ecn_2_varints" "quic_scan_ack_frame_sound"
      "(skip-varints buf p5 end strict-minimal 3)" "(skip-varints buf p5 end strict-minimal 2)")
    ("Q40_path_chal_7_bytes" "quic_scan_frame_sound"
      "((or (= ft 26) (= ft 27)) (if (< (- end p0) 8) -2 (+ p0 8)))" "((or (= ft 26) (= ft 27)) (if (< (- end p0) 7) -2 (+ p0 7)))")
    ("Q41_close_skip_utf8" "quic_scan_close_frame_exact"
      "((and check-utf8 (not (quic-utf8-valid? buf p3 llo))) -12)" "((and nil (not (quic-utf8-valid? buf p3 llo))) -12)")
    ("Q42_close_swap_1c_1d" "quic_scan_frame_sound"
      "((= ft 28) (scan-close-frame buf p0 end strict-minimal t check-utf8))\n            ((= ft 29) (scan-close-frame buf p0 end strict-minimal nil check-utf8))"
      "((= ft 28) (scan-close-frame buf p0 end strict-minimal nil check-utf8))\n            ((= ft 29) (scan-close-frame buf p0 end strict-minimal t check-utf8))")
    ("Q43_utf8_loop_accept_invalid" "quic_utf8_valid_iff_rfc3629"
      "(if (<= step 0) nil (utf8-valid-loop buf (+ pos step) end (- rem 1)))"
      "(if (<= step 0) t (utf8-valid-loop buf (+ pos step) end (- rem 1)))")
    ("Q44_new_cid_bypass_dispatch" "quic_scan_frame_sound"
      "((= ft 24) (scan-new-cid-frame buf p0 end strict-minimal))" "((= ft 24) p0)")
    ("Q45_max_data_2_varints" "quic_scan_frame_sound"
      "((or (= ft 16) (= ft 20) (= ft 25)) (skip-varints buf p0 end strict-minimal 1))"
      "((or (= ft 16) (= ft 20) (= ft 25)) (skip-varints buf p0 end strict-minimal 2))")
    ("Q46_scan_next_8b_width" "quic_scan_varint_bounds_and_aRet61"
      "-3)\n              (t (+ pos 8))" "-3)\n              (t (+ pos 9))")
    ("Q47_scan_empty_code" "quic_scan_varint_rejects_invalid_and_truncated"
      "(> pos end) (> end (u8-vec-len buf))) -1)\n      ((= pos end) -2)\n      (t\n       (let* ((b0"
      "(> pos end) (> end (u8-vec-len buf))) -1)\n      ((= pos end) -3)\n      (t\n       (let* ((b0")
    ("Q48_utf8_overlong_e0" "quic_utf8_rejects_overlong_and_surrogates"
      "(and (>= b1 160) (<= b1 191)))" "(and (>= b1 128) (<= b1 191)))")
    ("Q49_utf8_valid_bad_span" "quic_utf8_valid_bounds_and_ascii"
      "(if (not (check-span (u8-vec-len buf) pos n))\n      nil\n      (utf8-valid-loop"
      "(if (not (check-span (u8-vec-len buf) pos n))\n      t\n      (utf8-valid-loop")
    ("Q50_valid_skip_close_utf8" "quic_validate_frames_stream_sound"
      "(quic-validate-frames buf off n max-frames t nil t)" "(quic-validate-frames buf off n max-frames t nil nil)")
    ("Q51_checked_varint_extra_byte" "quic_encode_varint_u62_checked_roundtrip"
      "(quic-encode-varint-u62 (u8-vec-make sz 0) 0 hi lo)" "(quic-encode-varint-u62 (u8-vec-make (+ sz 1) 0) 0 hi lo)")
    ("Q52_checked_crypto_extra_byte" "quic_encode_crypto_hdr_checked_roundtrip"
      "(quic-encode-crypto-hdr (u8-vec-make sz 0) 0 ohi olo lhi llo)"
      "(quic-encode-crypto-hdr (u8-vec-make (+ sz 1) 0) 0 ohi olo lhi llo)")
    ("Q53_checked_stream_extra_byte" "quic_encode_stream_hdr_checked_bounds"
      "(quic-encode-stream-hdr (u8-vec-make sz 0) 0 fin" "(quic-encode-stream-hdr (u8-vec-make (+ sz 1) 0) 0 fin")
    ("Q54_ping_writes_padding" "quic_encode_ping_valid_frame" "out (put-u8 out wp 1)))" "out (put-u8 out wp 0)))")
    ("Q55_short_hdr_fixnum_overflow" "quic_aval_guarded_correspondence"
      "(t (+ pos (+ 1 dcid-len))))" "(t (+ pos (+ 1152921504606846975 dcid-len))))"))))
