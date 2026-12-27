(suite
  (name "multipart_checked")
  (source "lib/checked_net_mods/multipart_checked.aln")
  (roots-file "bench/verify/multipart_checked/multipart_roots.txt")
  (roots-module "MultipartCheckedExtracted")
  (extracted-mod "MultipartCheckedExtracted")
  (proof-file "bench/verify/multipart_checked/MultipartCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("M01_flags_hi_16" "mp_flags_valid_iff" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("M02_flags_lo_m1" "mp_flags_valid_iff" "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("M03_flag_set_bit1_inv" "witness_preamble_and_epilogue_caps_neg3_neg4" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("M04_flag_set_bit2_inv" "witness_preamble_and_epilogue_caps_neg3_neg4"
      "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("M05_flag_set_bit8_always_t" "witness_bare_cr_and_lf_rejected_neg5" "(8 (= (mod (/ flags 8) 2) 1))" "(8 t)")
    ("M06_meta_new_slots_7" "witness_dup_cd_rejected_neg9" "(i64-vec-make 8 -1)" "(i64-vec-make 7 -1)")
    ("M07_meta_rc_small_9" "witness_dup_cd_rejected_neg9"
      "(if (< (i64-vec-len meta) 8) -1 (get-i64 meta 0)))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0)))")
    ("M08_buf_new_size_short" "witness_valid_multipart_field_and_file_index"
      "(let ((n (+ 8 (* 8 max-parts))))" "(let ((n (+ 7 (* 8 max-parts))))")
    ("M09_meta_write_skip_s0" "meta_fail_hygiene"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 s0) 1 s1) 2 s2) 3 s3)"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 -1) 1 s1) 2 s2) 3 s3)")
    ("M10_meta_fail_slot1_0" "meta_fail_hygiene"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1)")
    ("M11_meta_fail_slot7_0" "meta_fail_hygiene"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 0)")
    ("M12_meta_write_guard_9" "meta_fail_hygiene"
      "(if (< (i64-vec-len meta) 8)\n      meta" "(if (< (i64-vec-len meta) 9)\n      meta")
    ("M13_hdr_next_pos_cr_plus1" "witness_valid_multipart_field_and_file_index"
      "(if (= (get-u8 buf eol) 13) (+ eol 2) (+ eol 1))" "(if (= (get-u8 buf eol) 13) (+ eol 1) (+ eol 1))")
    ("M14_bad_flags_skip_check" "mp_validate_bad_flags_clears_meta" "             (not (mp-flags-valid? flags))" "             nil")
    ("M15_bchar_allow_at_64" "mp_bchar_rfc2046_iff" "(= b 61) (= b 63) (= b 95)))" "(= b 61) (= b 63) (= b 64) (= b 95)))")
    ("M16_bchar_drop_underscore" "mp_bchar_rfc2046_iff" "(= b 61) (= b 63) (= b 95)))" "(= b 61) (= b 63)))")
    ("M17_bchar_drop_space" "mp_bchar_rfc2046_iff"
      "(= b 32)\n        (and (>= b 39) (<= b 41))" "(and (>= b 39) (<= b 41))")
    ("M18_bchar_digit_hi_59" "mp_bchar_rfc2046_iff" "(and (>= b 48) (<= b 57))" "(and (>= b 48) (<= b 59))")
    ("M19_bchar_upper_hi_91" "mp_bchar_rfc2046_iff"
      "(and (>= b 48) (<= b 57))\n        (and (>= b 65) (<= b 90))" "(and (>= b 48) (<= b 57))\n        (and (>= b 65) (<= b 91))")
    ("M20_bchar_lower_hi_123" "mp_bchar_rfc2046_iff" "(and (>= b 97) (<= b 122))" "(and (>= b 97) (<= b 123))")
    ("M21_bchar_drop_hyphen" "mp_bchar_rfc2046_iff" "(and (>= b 43) (<= b 47))" "(and (>= b 43) (<= b 47) (not (= b 45)))")
    ("M22_bnd_allow_len_71" "mp_boundary_valid_bounds" "((or (< n 1) (> n 70)) nil)" "((or (< n 1) (> n 71)) nil)")
    ("M23_bnd_allow_empty" "mp_boundary_valid_bounds" "((or (< n 1) (> n 70)) nil)" "((or (< n 0) (> n 70)) nil)")
    ("M24_bnd_allow_trailing_sp" "mp_boundary_valid_bounds"
      "((= (get-u8 buf (- (+ pos n) 1)) 32) nil)" "((= (get-u8 buf (- (+ pos n) 1)) 9) nil)")
    ("M25_bnd_skip_scan_all" "mp_boundary_valid_all_bchar" "(t (= (scan-while buf pos (+ pos n) 0) (+ pos n)))))" "(t t)))")
    ("M26_extract_ct_len_wrong" "witness_extract_boundary_content_type"
      "(if (< pk 0) pk (mod pk 128)))" "(if (< pk 0) pk (+ (mod pk 128) 1)))")
    ("M27_extract_ct_into_skip_copy" "witness_extract_boundary_content_type"
      "(copy-u8-span dst dst-off ct boff blen))))))" "dst)))))")
    ("M28_extract_ct_match_len_20" "witness_extract_boundary_content_type"
      "(and (= (- end pos) 19)\n         (ci-eq? buf pos 109)" "(and (= (- end pos) 20)\n         (ci-eq? buf pos 109)")
    ("M29_match_form_data_len_10" "witness_valid_multipart_field_and_file_index" "(and (= (- end pos) 9)" "(and (= (- end pos) 10)")
    ("M30_match_cd_hdr_len_20" "witness_valid_multipart_field_and_file_index"
      "(and (= (- end pos) 19) (match-content-pfx? buf pos)" "(and (= (- end pos) 20) (match-content-pfx? buf pos)")
    ("M31_match_ct_hdr_len_13" "witness_valid_multipart_field_and_file_index"
      "(and (= (- end pos) 12) (match-content-pfx? buf pos)" "(and (= (- end pos) 13) (match-content-pfx? buf pos)")
    ("M32_match_name_key_len_5" "witness_valid_multipart_field_and_file_index" "(and (= (- end pos) 4)" "(and (= (- end pos) 5)")
    ("M33_match_filename_key_len_9" "witness_valid_multipart_field_and_file_index"
      "(and (= (- end pos) 8)\n         (ci-eq? buf pos 102)" "(and (= (- end pos) 9)\n         (ci-eq? buf pos 102)")
    ("M34_match_boundary_key_len_9" "witness_extract_boundary_content_type"
      "(and (= (- end pos) 8)\n         (ci-eq? buf pos 98)" "(and (= (- end pos) 9)\n         (ci-eq? buf pos 98)")
    ("M35_starts_dash_bnd_byte43" "witness_valid_multipart_field_and_file_index"
      "(= (get-u8 buf pos) 45)" "(= (get-u8 buf pos) 43)")
    ("M36_fn_allow_ctl_nul" "witness_path_traversal_rejected_neg10"
      "((or (ascii-ctl? b) (= b 34) (= b 47) (= b 58) (= b 92)) nil)" "((or (= b 34) (= b 47) (= b 58) (= b 92)) nil)")
    ("M37_is_closing_delim_byte43" "witness_valid_multipart_field_and_file_index"
      "(= (get-u8 buf after) 45)\n         (= (get-u8 buf (+ after 1)) 45)))"
      "(= (get-u8 buf after) 45)\n         (= (get-u8 buf (+ after 1)) 43)))")
    ("M38_set_bit_1_noop" "witness_valid_multipart_field_and_file_index" "(1 (if (= (mod mask 2) 1) mask (+ mask 1)))" "(1 mask)")
    ("M39_cd_unsafe_fn_err_m9" "witness_path_traversal_rejected_neg10"
      "((and is-fn (not (mp-filename-safe? buf vs vlen)))\n                  (put-i64 out (+ base 6) -10))"
      "((and is-fn (not (mp-filename-safe? buf vs vlen)))\n                  (put-i64 out (+ base 6) -9))")
    ("M40_cd_skip_fn_safe_check" "cd_apply_unsafe_filename_rejects_neg10"
      "((and is-fn (not (mp-filename-safe? buf vs vlen)))\n                  (put-i64 out (+ base 6) -10))"
      "((and is-fn nil)\n                  (put-i64 out (+ base 6) -10))")
    ("M41_fn_qstr_disallow_ctl" "witness_path_traversal_rejected_neg10"
      "(scan-qstr buf (+ v0 1) end (or is-name is-fn))" "(scan-qstr buf (+ v0 1) end nil)")
    ("M42_cte_err_m8" "witness_cte_rejected_neg13" "(3 (set-hdr-rc out base -13))" "(3 (set-hdr-rc out base -8))")
    ("M43_cte_allow_as_unknown" "witness_cte_rejected_neg13" "(3 (set-hdr-rc out base -13))" "(3 (set-hdr-rc out base -1))")
    ("M44_classify_drop_cte" "witness_cte_rejected_neg13" "((match-cte-hdr? buf pos end) 3)" "((match-cte-hdr? buf pos end) 0)")
    ("M45_match_cte_len_24" "witness_cte_rejected_neg13"
      "(= (- end pos) 25) (match-content-pfx? buf pos)" "(= (- end pos) 24) (match-content-pfx? buf pos)")
    ("M46_obs_fold_err_m9" "witness_obs_fold_rejected_neg8"
      "((ows? (get-u8 buf pos)) (set-hdr-rc out base -8))" "((ows? (get-u8 buf pos)) (set-hdr-rc out base -9))")
    ("M47_set_bit_2_noop" "witness_valid_multipart_field_and_file_index"
      "(2 (if (= (mod (/ mask 2) 2) 1) mask (+ mask 2)))" "(2 mask)")
    ("M48_ascii_lower_noop" "witness_valid_multipart_field_and_file_index" "(if (and (>= b 65) (<= b 90)) (+ b 32) b)" "b")
    ("M49_hdr_val_allow_ctl" "parse_one_hdr_obs_fold_and_ctl_rejects_neg8"
      "(else (set-hdr-rc out base (if (hdr-val-ok? buf vs eol) -1 -8))))))))))" "(else (set-hdr-rc out base -1)))))))))")
    ("M50_dup_cd_err_m8" "witness_dup_cd_rejected_neg9"
      "(1 (if seen-cd (set-hdr-rc out base -9) (parse-cd-into buf vs eol out base)))"
      "(1 (if seen-cd (set-hdr-rc out base -8) (parse-cd-into buf vs eol out base)))")
    ("M51_fcount_not_incremented" "witness_valid_multipart_field_and_file_index" "(if has-fn (+ fcount 1) fcount)" "fcount")
    ("M52_hdr_loop_forget_seen_cd" "witness_valid_multipart_field_and_file_index"
      "(or seen-cd (= hk 1)) (or seen-ct (= hk 2))" "nil (or seen-ct (= hk 2))")
    ("M53_ct_slots_swap" "witness_valid_multipart_field_and_file_index"
      "(put-i64 (put-i64 out (+ base 4) cs) (+ base 5) clen)" "(put-i64 (put-i64 out (+ base 4) clen) (+ base 5) cs)")
    ("M54_ctype_reject_slash" "witness_valid_multipart_field_and_file_index"
      "(not (= (get-u8 buf t1) 47))" "(not (= (get-u8 buf t1) 58))")
    ("M55_finish_delim_bare_cr_m4" "strict_crlf_rejects_bare_cr_and_bare_lf"
      "(if (and (< (+ p 1) end) (= (get-u8 buf (+ p 1)) 10)) (+ p 2) -5))"
      "(if (and (< (+ p 1) end) (= (get-u8 buf (+ p 1)) 10)) (+ p 2) -4))")
    ("M56_finish_delim_bare_lf_allow" "strict_crlf_rejects_bare_cr_and_bare_lf"
      "((= b 10) (if allow-lf (+ p 1) -5))" "((= b 10) (+ p 1))")
    ("M57_finish_delim_bare_lf_m4" "strict_crlf_rejects_bare_cr_and_bare_lf"
      "((= b 10) (if allow-lf (+ p 1) -5))" "((= b 10) (if allow-lf (+ p 1) -4))")
    ("M58_hdr_eol_bare_cr_eof_m7" "strict_crlf_rejects_bare_cr_and_bare_lf" "((>= (+ i 1) end) -5)" "((>= (+ i 1) end) -7)")
    ("M59_hdr_eol_bare_cr_m7" "strict_crlf_rejects_bare_cr_and_bare_lf"
      "((= (get-u8 buf (+ i 1)) 10) (if (> (+ i 2) limit) -7 0))\n              (t -5)))"
      "((= (get-u8 buf (+ i 1)) 10) (if (> (+ i 2) limit) -7 0))\n              (t -7)))")
    ("M60_hdr_eol_bare_lf_allow" "strict_crlf_rejects_bare_cr_and_bare_lf" "((= b 10) (if allow-lf 0 -5))" "((= b 10) 0)")
    ("M61_preamble_forbid_err_m4" "witness_preamble_and_epilogue_caps_neg3_neg4"
      "((not (flag-set? flags 1))\n              (fail-out out part-base max-parts -3))"
      "((not (flag-set? flags 1))\n              (fail-out out part-base max-parts -4))")
    ("M62_epilogue_forbid_err_m3" "witness_preamble_and_epilogue_caps_neg3_neg4"
      "((and (< cend end) (not (flag-set? flags 2))) (fail-out out part-base max-parts -4))"
      "((and (< cend end) (not (flag-set? flags 2))) (fail-out out part-base max-parts -3))")
    ("M63_epilogue_allow_always" "witness_preamble_and_epilogue_caps_neg3_neg4"
      "((and (< cend end) (not (flag-set? flags 2))) (fail-out out part-base max-parts -4))"
      "(nil (fail-out out part-base max-parts -4))")
    ("M64_max_parts_err_m12" "witness_max_parts_and_max_part_bytes_neg6_neg12"
      "(fail-out out part-base max-parts -6)))" "(fail-out out part-base max-parts -12)))")
    ("M65_max_parts_off_by_one" "witness_max_parts_and_max_part_bytes_neg6_neg12"
      "(if (or (is-closing-delim? buf after end) (>= pcount max-parts))"
      "(if (or (is-closing-delim? buf after end) (> pcount max-parts))")
    ("M66_max_part_bytes_err_m6" "witness_max_parts_and_max_part_bytes_neg6_neg12"
      "(eof-rc (if bounded -12 -4))" "(eof-rc (if bounded -6 -4))")
    ("M67_max_part_bytes_skip" "witness_max_parts_and_max_part_bytes_neg6_neg12"
      "(let ((cap (if (< max-part rem-total) max-part rem-total))" "(let ((cap rem-total)")
    ("M68_enc_part_size_hdr48" "witness_encode_part_close_roundtrip_and_injection"
      "(hdr-tot (+ (+ (+ (+ 49 bnd-len) name-len) f-extra) c-extra))" "(hdr-tot (+ (+ (+ (+ 48 bnd-len) name-len) f-extra) c-extra))")
    ("M69_enc_part_size_fextra12" "witness_encode_part_close_roundtrip_and_injection"
      "(f-extra (if (> fname-len 0) (+ fname-len 13) 0))" "(f-extra (if (> fname-len 0) (+ fname-len 12) 0))")
    ("M70_enc_part_size_cextra15" "witness_encode_part_close_roundtrip_and_injection"
      "(c-extra (if (> ctype-len 0) (+ ctype-len 16) 0))" "(c-extra (if (> ctype-len 0) (+ ctype-len 15) 0))")
    ("M71_enc_part_inj_err_m13" "mp_encode_part_error_leaves_dst_untouched"
      "((body-has-boundary? body body-pos body-len bnd blen) -14)" "((body-has-boundary? body body-pos body-len bnd blen) -13)")
    ("M72_enc_part_skip_inj" "mp_encode_part_error_leaves_dst_untouched"
      "((body-has-boundary? body body-pos body-len bnd blen) -14)" "(nil -14)")
    ("M73_enc_part_touch_dst_on_err" "mp_encode_part_error_leaves_dst_untouched"
      "(if (< sz 0)\n        dst\n        (let* ((blen (u8-vec-len bnd))\n               (nlen (u8-vec-len name))"
      "(if (< sz 0)\n        (put-u8 dst dst-off 0)\n        (let* ((blen (u8-vec-len bnd))\n               (nlen (u8-vec-len name))")
    ("M74_enc_part_corrupt_dash" "witness_encode_part_close_roundtrip_and_injection"
      "((d0 !u8-vec) (put-u8 (put-u8 dst dst-off 45) (+ dst-off 1) 45))\n               ((d1 !u8-vec) (copy-u8-span d0 (+ dst-off 2) bnd 0 blen))\n               (p1 (+ (+ dst-off 2) blen))\n               ((d2 !u8-vec) (write-crlf d1 p1))"
      "((d0 !u8-vec) (put-u8 (put-u8 dst dst-off 43) (+ dst-off 1) 45))\n               ((d1 !u8-vec) (copy-u8-span d0 (+ dst-off 2) bnd 0 blen))\n               (p1 (+ (+ dst-off 2) blen))\n               ((d2 !u8-vec) (write-crlf d1 p1))")
    ("M75_enc_part_corrupt_cd_quote" "witness_encode_part_close_roundtrip_and_injection"
      "((d5 !u8-vec) (put-u8 d4 p3 34))" "((d5 !u8-vec) (put-u8 d4 p3 39))")
    ("M76_enc_close_size_5" "witness_encode_part_close_roundtrip_and_injection"
      "(if (or (< bnd-len 1) (> bnd-len 70)) -14 (+ bnd-len 6))" "(if (or (< bnd-len 1) (> bnd-len 70)) -14 (+ bnd-len 5))")
    ("M77_enc_close_bad_bnd_m2" "mp_encode_close_error_leaves_dst_untouched"
      "(if (not (mp-boundary-valid? bnd 0 blen))\n        -14" "(if (not (mp-boundary-valid? bnd 0 blen))\n        -2")
    ("M78_enc_close_touch_dst_on_err" "mp_encode_close_error_leaves_dst_untouched"
      "(if (< sz 0)\n        dst\n        (let* ((blen (u8-vec-len bnd))\n               ((d0 !u8-vec)"
      "(if (< sz 0)\n        (put-u8 dst dst-off 0)\n        (let* ((blen (u8-vec-len bnd))\n               ((d0 !u8-vec)")
    ("M79_enc_close_corrupt_end_dash" "witness_encode_part_close_roundtrip_and_injection"
      "((d2 !u8-vec) (put-u8 (put-u8 d1 p1 45) (+ p1 1) 45)))" "((d2 !u8-vec) (put-u8 (put-u8 d1 p1 45) (+ p1 1) 43)))")
    ("M80_body_has_bnd_mode2_skip" "witness_encode_part_close_roundtrip_and_injection"
      "(t (>= (find-delim-loop body pos end end bnd blen t 2 -1 n) 0)))))" "(t nil))))")
    ("M81_fn_star_err_m9" "cd_apply_ext_param_star_rejected"
      "((match-filename-star-key? buf k0 k1)\n         (put-i64 out (+ base 6) -10))"
      "((match-filename-star-key? buf k0 k1)\n         (put-i64 out (+ base 6) -9))")
    ("M82_fn_star_skip" "witness_rfc5987_filename_star_and_name_star_rejected"
      "((match-filename-star-key? buf k0 k1)\n         (put-i64 out (+ base 6) -10))" "(nil\n         (put-i64 out (+ base 6) -10))")
    ("M83_name_star_skip" "cd_apply_ext_param_star_rejected"
      "((match-name-star-key? buf k0 k1)\n         (put-i64 out (+ base 6) -9))" "(nil\n         (put-i64 out (+ base 6) -9))")
    ("M84_match_fn_star_byte43" "witness_rfc5987_filename_star_and_name_star_rejected"
      "(= (get-u8 buf (+ pos 8)) 42)))" "(= (get-u8 buf (+ pos 8)) 43)))")
    ("M85_clear_tail_parts_noop" "clear_tail_parts_clears_unused" "(clear-slots out start end))))" "out)))")
    ("M86_fail_out_base0_skip_clear" "fail_out_clears_part_table" "(clear-slots out 0 end)))" "out))")
    ("M87_fail_out_base8_skip_clear" "fail_out_clears_part_table"
      "(meta-fail (clear-slots out part-base end) err)))))" "(meta-fail out err)))))")
    ("M88_early_err3_skip_fail_out" "witness_stale_table_cleared_shorter_and_error"
      "((not (flag-set? flags 1))\n              (fail-out out part-base max-parts -3))"
      "((not (flag-set? flags 1))\n              (if (= part-base 0) out (meta-fail out -3)))")
    ("M89_body_scan_unbounded" "part_body_len_bounded_cap_zero_neg12" "(let* ((bounded (> avail cap))" "(let* ((bounded nil)")
    ("M90_body_scan_limit_off_by_one" "witness_bounded_body_scan_exact_and_over"
      "(limit (if bounded (+ (+ bstart cap) 1) end))" "(limit (if bounded (+ bstart cap) end))")
    ("M91_delim_lws_cap_65" "witness_delim_lws_64_accept_65_reject" "((> (- p after) 64) -5)" "((> (- p after) 65) -5)")
    ("M92_delim_lws_err_m8" "finish_delim_line_rejects_over_64_lws" "((> (- p after) 64) -5)" "((> (- p after) 64) -8)")
    ("M93_enc_part_dst_cap_err_m13" "mp_encode_part_undersized_dst_rejects_neg14"
      "((or (< sz 0) (< dst-len 0) (< dst-off 0)\n                  (> dst-off dst-len) (> sz (- dst-len dst-off)))\n              -14)"
      "((or (< sz 0) (< dst-len 0) (< dst-off 0)\n                  (> dst-off dst-len) (> sz (- dst-len dst-off)))\n              -13)")
    ("M94_fn_loop_allows_colon" "mp_filename_safe_rejects_bad_byte"
      "((or (ascii-ctl? b) (= b 34) (= b 47) (= b 58) (= b 92)) nil)"
      "((or (ascii-ctl? b) (= b 34) (= b 47) (= b 92)) nil)")
    ("M95_fn_loop_forgets_prev_dot" "mp_filename_safe_rejects_dot_and_dotdot"
      "((= b 46) (if prev-dot nil (filename-safe-loop buf (+ i 1) end t (- rem 1))))"
      "((= b 46) (if prev-dot nil (filename-safe-loop buf (+ i 1) end nil (- rem 1))))")
    ("M96_cte_before_cd_as_unknown" "parse_one_hdr_cte_smuggling_impossible"
      "(3 (set-hdr-rc out base -13))" "(3 (set-hdr-rc out base (if seen-cd -13 -1)))"))))
