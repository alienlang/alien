(suite
  (name "gif_checked")
  (source "lib/checked_media_mods/gif_checked.aln")
  (roots-file "bench/verify/gif_checked/gif_roots.txt")
  (roots-module "GifCheckedExtracted")
  (extracted-mod "GifCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/gif_checked/GifCheckedProof.lean")
  (mutants (
    ("F01_flags_allow_neg1" "gif_flags_and_color_table_entries_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("F02_flags_allow_32" "gif_flags_and_color_table_entries_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("F03_ct_entries_drop_present_bit" "gif_flags_and_color_table_entries_universal"
      "(if (= (fxand packed 128) 0)\n      0" "(if (= (fxand packed 64) 0)\n      0")
    ("F04_ct_entries_size0_3" "gif_flags_and_color_table_entries_universal" "(0 2)\n        (1 4)" "(0 3)\n        (1 4)")
    ("F05_ct_entries_size3_15" "gif_flags_and_color_table_entries_universal" "(3 16)\n        (4 32)" "(3 15)\n        (4 32)")
    ("F06_ct_entries_size7_255" "gif_flags_and_color_table_entries_universal"
      "(6 128)\n        (else 256)" "(6 128)\n        (else 255)")
    ("F07_check_bounds_pos_neg1" "gif_bounds_u8_le16_div_pos_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("F08_check_bounds_pos_over_end" "gif_bounds_u8_le16_div_pos_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos (+ end 1)) (<= end n))")
    ("F09_check_bounds_end_over_n" "gif_bounds_u8_le16_div_pos_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("F10_div_pos_add1" "gif_bounds_u8_le16_div_pos_universal"
      "(if (<= den 0) 0 (/ num den))" "(if (<= den 0) 0 (+ (/ num den) 1))")
    ("F11_meta_new_len_9" "gif_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("F12_meta_rc_short_ret_0" "gif_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("F13_meta_rc_short_thresh_9" "gif_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("F14_meta_fail_stale_slot1" "gif_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("F15_meta_fail_stale_slot9" "gif_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("F16_meta_fail_stale_slot5" "gif_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 0 -1 -1 -1 -1)")
    ("F17_lsd_max_dim_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-dim 0) (< max-pixels 0))\n       (meta-fail meta -1))" "(< max-dim -1) (< max-pixels 0))\n       (meta-fail meta -1))")
    ("F18_lsd_max_pixels_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-dim 0) (< max-pixels 0))\n       (meta-fail meta -1))" "(< max-dim 0) (< max-pixels -1))\n       (meta-fail meta -1))")
    ("F19_val_max_dim_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-frames 0)" "(< max-dim -1) (< max-pixels 0) (< max-frames 0)")
    ("F20_val_max_pixels_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-frames 0)" "(< max-dim 0) (< max-pixels -1) (< max-frames 0)")
    ("F21_val_max_frames_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-frames 0)" "(< max-dim 0) (< max-pixels 0) (< max-frames -1)")
    ("F22_val_max_total_px_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-total-pixels 0) (< max-lzw-bytes 0) (< max-subblocks 0))"
      "(< max-total-pixels -1) (< max-lzw-bytes 0) (< max-subblocks 0))")
    ("F23_val_max_lzw_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-total-pixels 0) (< max-lzw-bytes 0) (< max-subblocks 0))"
      "(< max-total-pixels 0) (< max-lzw-bytes -1) (< max-subblocks 0))")
    ("F24_val_max_sb_neg1" "gif_validate_and_lsd_invalid_args_universal"
      "(< max-total-pixels 0) (< max-lzw-bytes 0) (< max-subblocks 0))"
      "(< max-total-pixels 0) (< max-lzw-bytes 0) (< max-subblocks -1))")
    ("F25_ver_hdr_len_12" "gif_version_and_magic_header_universal" "(< (- end pos) 13)" "(< (- end pos) 12)")
    ("F26_ver_magic_G_corrupt" "gif_version_and_magic_header_universal"
      "(not (= (get-u8 buf pos) 71))" "(not (= (get-u8 buf pos) 72))")
    ("F27_ver_magic_I_corrupt" "gif_version_and_magic_header_universal"
      "(not (= (get-u8 buf (+ pos 1)) 73))" "(not (= (get-u8 buf (+ pos 1)) 74))")
    ("F28_ver_magic_F_corrupt" "gif_version_and_magic_header_universal"
      "(not (= (get-u8 buf (+ pos 2)) 70))" "(not (= (get-u8 buf (+ pos 2)) 71))")
    ("F29_ver_magic_8_corrupt" "gif_version_and_magic_header_universal"
      "(not (= (get-u8 buf (+ pos 3)) 56))" "(not (= (get-u8 buf (+ pos 3)) 57))")
    ("F30_ver_magic_a_corrupt" "gif_version_and_magic_header_universal"
      "(not (= (get-u8 buf (+ pos 5)) 97))" "(not (= (get-u8 buf (+ pos 5)) 98))")
    ("F31_ver_87_ret_88" "gif_version_and_magic_header_universal" "((= v 55) 87)" "((= v 55) 88)")
    ("F32_has_magic_allow_neg2" "gif_version_and_magic_header_universal"
      "(> (gif-version buf pos end) 0)" "(> (gif-version buf pos end) -3)")
    ("F33_lsd_allow_sw_0" "gif_lsd_dims_bg_and_canvas_bomb_universal"
      "((or (= sw 0) (= sh 0) (> sw max-dim) (> sh max-dim)) (meta-fail meta -3))"
      "((or (= sh 0) (> sw max-dim) (> sh max-dim)) (meta-fail meta -3))")
    ("F34_lsd_allow_sh_0" "gif_lsd_dims_bg_and_canvas_bomb_universal"
      "((or (= sw 0) (= sh 0) (> sw max-dim) (> sh max-dim)) (meta-fail meta -3))"
      "((or (= sw 0) (> sw max-dim) (> sh max-dim)) (meta-fail meta -3))")
    ("F35_lsd_sw_max_dim_plus1" "gif_lsd_dims_bg_and_canvas_bomb_universal"
      "((or (= sw 0) (= sh 0) (> sw max-dim) (> sh max-dim)) (meta-fail meta -3))"
      "((or (= sw 0) (= sh 0) (> sw (+ max-dim 1)) (> sh max-dim)) (meta-fail meta -3))")
    ("F36_lsd_drop_canvas_bomb" "gif_lsd_dims_bg_and_canvas_bomb_universal"
      "((> sh (div-pos max-pixels sw)) (meta-fail meta -9))" "(nil (meta-fail meta -9))")
    ("F37_lsd_bg_idx_gt_instead_ge" "gif_lsd_dims_bg_and_canvas_bomb_universal"
      "((and (> gct-entries 0) (>= bg-idx gct-entries)) (meta-fail meta -3))"
      "((and (> gct-entries 0) (> bg-idx gct-entries)) (meta-fail meta -3))")
    ("F38_lsd_fseen_gct_zero" "gif_lsd_dims_bg_and_canvas_bomb_universal" "(fseen (if (> gct-entries 0) 1 0))" "(fseen 0)")
    ("F39_gct_trunc_err_neg6" "gif_gct_and_lct_truncation_universal"
      "((< (- end after-lsd) gct-bytes) (meta-fail meta -4))" "((< (- end after-lsd) gct-bytes) (meta-fail meta -6))")
    ("F40_gct_trunc_off_by_one" "gif_gct_and_lct_truncation_universal"
      "((< (- end after-lsd) gct-bytes) (meta-fail meta -4))" "((< (- end after-lsd) (- gct-bytes 1)) (meta-fail meta -4))")
    ("F41_lct_trunc_err_neg6" "gif_gct_and_lct_truncation_universal"
      "((< (- end lct-start) lct-bytes) (meta-fail meta -4))" "((< (- end lct-start) lct-bytes) (meta-fail meta -6))")
    ("F42_lct_trunc_off_by_one" "gif_gct_and_lct_truncation_universal"
      "((< (- end lct-start) lct-bytes) (meta-fail meta -4))" "((< (- end lct-start) (- lct-bytes 1)) (meta-fail meta -4))")
    ("F43_blocks_eof_err_neg5" "gif_unknown_introducer_and_eof_truncation_universal"
      "((>= cur end) (meta-fail meta -6))" "((>= cur end) (meta-fail meta -5))")
    ("F44_unk_intro_err_neg6" "gif_unknown_introducer_and_eof_truncation_universal"
      "(t (meta-fail meta -5))" "(t (meta-fail meta -6))")
    ("F45_img_desc_trunc_len_9" "gif_unknown_introducer_and_eof_truncation_universal"
      "(if (< (- end cur) 10)\n      (meta-fail meta -6)" "(if (< (- end cur) 9)\n      (meta-fail meta -6)")
    ("F46_img_allow_w0" "gif_image_descriptor_rect_interlace_and_ct_universal"
      "((or (= w 0) (= h 0) (> (+ left w) sw) (> (+ top h) sh)) (meta-fail meta -7))"
      "((or (= h 0) (> (+ left w) sw) (> (+ top h) sh)) (meta-fail meta -7))")
    ("F47_img_allow_h0" "gif_image_descriptor_rect_interlace_and_ct_universal"
      "((or (= w 0) (= h 0) (> (+ left w) sw) (> (+ top h) sh)) (meta-fail meta -7))"
      "((or (= w 0) (> (+ left w) sw) (> (+ top h) sh)) (meta-fail meta -7))")
    ("F48_img_canvas_escape_x" "gif_image_descriptor_rect_interlace_and_ct_universal"
      "((or (= w 0) (= h 0) (> (+ left w) sw) (> (+ top h) sh)) (meta-fail meta -7))"
      "((or (= w 0) (= h 0) (> (+ left w) (+ sw 1)) (> (+ top h) sh)) (meta-fail meta -7))")
    ("F49_img_canvas_escape_y" "gif_image_descriptor_rect_interlace_and_ct_universal"
      "((or (= w 0) (= h 0) (> (+ left w) sw) (> (+ top h) sh)) (meta-fail meta -7))"
      "((or (= w 0) (= h 0) (> (+ left w) sw) (> (+ top h) (+ sh 1))) (meta-fail meta -7))")
    ("F50_img_ignore_forbid_interlace" "gif_image_descriptor_rect_interlace_and_ct_universal"
      "((and (= interlace 1) (flag-set? flags 4)) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("F51_img_allow_missing_ct" "gif_image_descriptor_rect_interlace_and_ct_universal"
      "((and (= gct-entries 0) (= lct-entries 0)) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("F52_zero_frame_allow" "gif_zero_frame_and_trailing_bytes_universal"
      "((< frames 1) (meta-fail meta -7))" "((< frames 0) (meta-fail meta -7))")
    ("F53_zero_frame_err_neg6" "gif_zero_frame_and_trailing_bytes_universal"
      "((< frames 1) (meta-fail meta -7))" "((< frames 1) (meta-fail meta -6))")
    ("F54_trailing_allow_default" "gif_zero_frame_and_trailing_bytes_universal"
      "((and (not (flag-set? flags 1)) (< next-pos end)) (meta-fail meta -12))" "(nil (meta-fail meta -12))")
    ("F55_trailing_err_neg6" "gif_zero_frame_and_trailing_bytes_universal"
      "((and (not (flag-set? flags 1)) (< next-pos end)) (meta-fail meta -12))"
      "((and (not (flag-set? flags 1)) (< next-pos end)) (meta-fail meta -6))")
    ("F56_lzw_eof_err_neg8" "gif_lzw_min_code_size_hardening_universal"
      "(if (>= lzw-start end)\n               (meta-fail meta -6)" "(if (>= lzw-start end)\n               (meta-fail meta -8)")
    ("F57_lzw_mcs_allow_1" "gif_lzw_min_code_size_hardening_universal"
      "(if (or (< mcs 2) (> mcs 8))\n                   (meta-fail meta -8)"
      "(if (or (< mcs 1) (> mcs 8))\n                   (meta-fail meta -8)")
    ("F58_lzw_mcs_allow_9" "gif_lzw_min_code_size_hardening_universal"
      "(if (or (< mcs 2) (> mcs 8))\n                   (meta-fail meta -8)"
      "(if (or (< mcs 2) (> mcs 9))\n                   (meta-fail meta -8)")
    ("F59_lzw_mcs_err_neg7" "gif_lzw_min_code_size_hardening_universal"
      "(if (or (< mcs 2) (> mcs 8))\n                   (meta-fail meta -8)"
      "(if (or (< mcs 2) (> mcs 8))\n                   (meta-fail meta -7)")
    ("F60_lzw_empty_stream_allow" "gif_lzw_subblocks_empty_trunc_cap_storm_universal"
      "(if (< frame-lzw 1)\n              (meta-fail meta -8)" "(if (< frame-lzw 0)\n              (meta-fail meta -8)")
    ("F61_lzw_sb_storm_gt" "gif_lzw_subblocks_empty_trunc_cap_storm_universal"
      "((>= sb-count max-sb) (meta-fail meta -11))\n           ((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           ((> sb-len (- max-lzw total-lzw))"
      "((> sb-count max-sb) (meta-fail meta -11))\n           ((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           ((> sb-len (- max-lzw total-lzw))")
    ("F62_lzw_sb_storm_err_neg8" "gif_lzw_subblocks_empty_trunc_cap_storm_universal"
      "((>= sb-count max-sb) (meta-fail meta -11))\n           ((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           ((> sb-len (- max-lzw total-lzw))"
      "((>= sb-count max-sb) (meta-fail meta -8))\n           ((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           ((> sb-len (- max-lzw total-lzw))")
    ("F63_lzw_sb_trunc_off1" "gif_lzw_subblocks_empty_trunc_cap_storm_universal"
      "((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           ((> sb-len (- max-lzw total-lzw))"
      "((> sb-len (- end p)) (meta-fail meta -6))\n           ((> sb-len (- max-lzw total-lzw))")
    ("F64_lzw_max_bytes_off1" "gif_lzw_subblocks_empty_trunc_cap_storm_universal"
      "((> sb-len (- max-lzw total-lzw)) (meta-fail meta -8))" "((> sb-len (+ (- max-lzw total-lzw) 1)) (meta-fail meta -8))")
    ("F65_img_forbid_anim_ignore" "gif_frame_count_and_total_pixels_bomb_universal"
      "(eff-max-frames (if (and (flag-set? flags 2) (> max-frames 1)) 1 max-frames))" "(eff-max-frames max-frames)")
    ("F66_img_max_frames_gt" "gif_frame_count_and_total_pixels_bomb_universal"
      "((>= frames eff-max-frames) (meta-fail meta -9))" "((> frames eff-max-frames) (meta-fail meta -9))")
    ("F67_img_max_total_px_drop" "gif_frame_count_and_total_pixels_bomb_universal"
      "((> h (div-pos (- max-total-px total-px) w)) (meta-fail meta -9))" "(nil (meta-fail meta -9))")
    ("F68_img_max_total_px_err_neg7" "gif_frame_count_and_total_pixels_bomb_universal"
      "((> h (div-pos (- max-total-px total-px) w)) (meta-fail meta -9))"
      "((> h (div-pos (- max-total-px total-px) w)) (meta-fail meta -7))")
    ("F69_ext_ignore_forbid_flag8" "gif_ext_policy_and_unknown_label_universal"
      "((or (flag-set? flags 8) (and (flag-set? flags 16) (= ver 87))) (meta-fail meta -10))"
      "((and (flag-set? flags 16) (= ver 87)) (meta-fail meta -10))")
    ("F70_ext_ignore_strict87_flag16" "gif_ext_policy_and_unknown_label_universal"
      "((or (flag-set? flags 8) (and (flag-set? flags 16) (= ver 87))) (meta-fail meta -10))"
      "((flag-set? flags 8) (meta-fail meta -10))")
    ("F71_ext_trunc_hdr_err_neg10" "gif_ext_policy_and_unknown_label_universal"
      "((< (- end cur) 2) (meta-fail meta -6))" "((< (- end cur) 2) (meta-fail meta -10))")
    ("F72_ext_unk_label_err_neg5" "gif_ext_policy_and_unknown_label_universal"
      "(t (meta-fail meta -10)))))))" "(t (meta-fail meta -5)))))))")
    ("F73_gce_allow_dup" "gif_ext_gce_structure_and_dup_universal"
      "((= gce-pending 1) (meta-fail meta -10))\n              ((< (- end cur) 3)"
      "(nil (meta-fail meta -10))\n              ((< (- end cur) 3)")
    ("F74_gce_bad_size_allow" "gif_ext_gce_structure_and_dup_universal"
      "((not (= (get-u8 buf (+ cur 2)) 4)) (meta-fail meta -10))" "(nil (meta-fail meta -10))")
    ("F75_gce_trunc_len7" "gif_ext_gce_structure_and_dup_universal"
      "((< (- end cur) 8) (meta-fail meta -6))" "((< (- end cur) 7) (meta-fail meta -6))")
    ("F76_gce_bad_term_allow" "gif_ext_gce_structure_and_dup_universal"
      "((not (= (get-u8 buf (+ cur 7)) 0)) (meta-fail meta -10))" "(nil (meta-fail meta -10))")
    ("F77_app_bad_size_allow" "gif_ext_app_plaintext_and_subblock_storm_universal"
      "((not (= (get-u8 buf (+ cur 2)) 11)) (meta-fail meta -10))" "(nil (meta-fail meta -10))")
    ("F78_gce_skip_sb_count" "gif_ext_gce_structure_and_dup_universal"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 (+ cur 8)) 4 1) 8 (fxor f1 32)) 9 (+ sb-count 1))"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 (+ cur 8)) 4 1) 8 (fxor f1 32)) 9 sb-count)")
    ("F79_pt_bad_size_allow" "gif_ext_app_plaintext_and_subblock_storm_universal"
      "((not (= (get-u8 buf (+ cur 2)) 12)) (meta-fail meta -10))" "(nil (meta-fail meta -10))")
    ("F80_trailer_allow_dangling_gce" "gif_zero_frame_and_trailing_bytes_universal"
      "((= gce-pending 1) (meta-fail meta -10))\n                ((< frames 1) (meta-fail meta -7))"
      "(nil (meta-fail meta -10))\n                ((< frames 1) (meta-fail meta -7))")
    ("F81_ext_sb_storm_gt" "gif_ext_app_plaintext_and_subblock_storm_universal"
      "((>= sb-count max-sb) (meta-fail meta -11))\n           ((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           (t (scan-ext-subblocks"
      "((> sb-count max-sb) (meta-fail meta -11))\n           ((> sb-len (- (- end p) 1)) (meta-fail meta -6))\n           (t (scan-ext-subblocks")
    ("F82_valid_p_allow_neg1" "gif_valid_iff_validate_pos_universal"
      "(> (gif-validate buf pos end flags max-dim max-pixels max-frames\n                     max-total-pixels max-lzw-bytes max-subblocks)\n       0)"
      "(> (gif-validate buf pos end flags max-dim max-pixels max-frames\n                     max-total-pixels max-lzw-bytes max-subblocks)\n       -2)")
    ("F83_valid_p_reject_35" "gif_valid_iff_validate_pos_universal"
      "(> (gif-validate buf pos end flags max-dim max-pixels max-frames\n                     max-total-pixels max-lzw-bytes max-subblocks)\n       0)"
      "(> (gif-validate buf pos end flags max-dim max-pixels max-frames\n                     max-total-pixels max-lzw-bytes max-subblocks)\n       35)")
    ("F84_enc1x1_size_34" "gif_encode_1x1_bounds_and_untouched_universal"
      "(def gif-encode-1x1-size () -> i64 35)" "(def gif-encode-1x1-size () -> i64 34)")
    ("F85_enc1x1_check_allow_c256" "gif_encode_1x1_bounds_and_untouched_universal"
      "(and (>= c 0) (<= c 255))" "(and (>= c 0) (<= c 256))")
    ("F86_enc1x1_check_dst_34_ok" "gif_encode_1x1_bounds_and_untouched_universal"
      "((< (- dst-len wp) 35) -13)" "((< (- dst-len wp) 34) -13)")
    ("F87_enc1x1_touch_dst_on_err" "gif_encode_1x1_bounds_and_untouched_universal"
      "(if (< (gif-encode-1x1-check r g b (u8-vec-len dst) wp) 0)\n      dst"
      "(if (< (gif-encode-1x1-check r g b (u8-vec-len dst) wp) 0)\n      (put-u8 dst 0 0)")
    ("F88_enc_rect_allow_w0" "gif_encode_rect_size_check_and_untouched_universal"
      "(if (or (< w 1) (> w 65535) (< h 1) (> h 65535))" "(if (or (< w 0) (> w 65535) (< h 1) (> h 65535))")
    ("F89_enc_rect_allow_w65536" "gif_encode_rect_size_check_and_untouched_universal"
      "(if (or (< w 1) (> w 65535) (< h 1) (> h 65535))" "(if (or (< w 1) (> w 65536) (< h 1) (> h 65535))")
    ("F90_enc_rect_pixels_len_off1" "gif_encode_rect_size_check_and_untouched_universal"
      "(< pixels-len (* w h))" "(< pixels-len (- (* w h) 1))")
    ("F91_enc_rect_check_dst_off1" "gif_encode_rect_size_check_and_untouched_universal"
      "((< (- dst-len wp) sz) -13)" "((< (- dst-len wp) (- sz 1)) -13)")
    ("F92_enc_rect_touch_dst_on_err" "gif_encode_rect_size_check_and_untouched_universal"
      "(if (< (gif-encode-rect-check w h r0 g0 b0 r1 g1 b1 (u8-vec-len pixels) (u8-vec-len dst) wp) 0)\n      dst"
      "(if (< (gif-encode-rect-check w h r0 g0 b0 r1 g1 b1 (u8-vec-len pixels) (u8-vec-len dst) wp) 0)\n      (put-u8 dst 0 0)")
    ("F93_scan_img_err_swallow" "gif_scan_blocks_error_propagation_universal"
      "(if (< next-pos 0)\n                m1\n                (let ((npx"
      "(if (< next-pos -20)\n                m1\n                (let ((npx")
    ("F94_scan_ext_err_swallow" "gif_scan_blocks_error_propagation_universal"
      "(if (< next-pos 0)\n                m1\n                (let ((ngce"
      "(if (< next-pos -20)\n                m1\n                (let ((ngce")
    ("F95_enc1x1_lzw_mcs_3" "witness_gif_encode_1x1_roundtrip"
      "(put-u8 (put-u8 d0 (+ wp 29) 2) (+ wp 30) 2)" "(put-u8 (put-u8 d0 (+ wp 29) 3) (+ wp 30) 2)")
    ("F96_enc1x1_lzw_data_corrupt" "witness_gif_encode_1x1_roundtrip" "(+ wp 31) 68)" "(+ wp 31) 69)")
    ("F97_enc_rect_size_hdr_31" "witness_gif_encode_rect_roundtrip" "(+ (+ 32 num-sb) lzw-b)" "(+ (+ 31 num-sb) lzw-b)")
    ("F98_enc_rect_eoi_code_6" "witness_gif_encode_rect_roundtrip"
      "(bb1 (+ bb (* 5 (pow2-u3 bits))))" "(bb1 (+ bb (* 6 (pow2-u3 bits))))")
    ("F99_ext_cmt_fseen_drop128" "witness_gif89a_with_gce_comment_app_ext_valid"
      "(put-i64 (put-i64 m1 4 gce-pending) 8 (fxor f1 128))" "(put-i64 (put-i64 m1 4 gce-pending) 8 f1)")
    ("F100_ext_app_fseen_drop64" "witness_gif89a_with_gce_comment_app_ext_valid"
      "(put-i64 (put-i64 m1 4 gce-pending) 8 (fxor f1 64))" "(put-i64 (put-i64 m1 4 gce-pending) 8 f1)"))))
