(suite
  (name "bmp_checked")
  (source "lib/checked_media_mods/bmp_checked.aln")
  (roots-file "bench/verify/bmp_checked/bmp_roots.txt")
  (roots-module "BmpCheckedExtracted")
  (extracted-mod "BmpCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/bmp_checked/BmpCheckedProof.lean")
  (mutants (
    ("B01_flags_allow_neg1" "bmp_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 3))" "(and (>= flags -1) (<= flags 3))")
    ("B02_flags_allow_4" "bmp_flags_and_bounds_exact_universal" "(and (>= flags 0) (<= flags 3))" "(and (>= flags 0) (<= flags 4))")
    ("B03_flag_bit1_invert" "bmp_flags_and_bounds_exact_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("B04_flag_bit2_invert" "bmp_flags_and_bounds_exact_universal" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("B05_check_bounds_pos_neg1" "bmp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("B06_check_bounds_end_over_n" "bmp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("B07_check_span_k_over" "bmp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ (- n pos) 1)))")
    ("B08_check_span_pos_neg1" "bmp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))" "(and (>= n 0) (>= pos -1) (<= pos n) (>= k 0) (<= k (- n pos)))")
    ("B09_meta_new_len_9" "bmp_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("B10_meta_new_init_0" "bmp_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("B11_meta_rc_short_ret_0" "bmp_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("B12_meta_rc_thresh_9" "bmp_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("B13_meta_fail_stale_slot1" "bmp_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("B14_meta_fail_stale_slot9" "bmp_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("B15_hdr_max_dim_neg1" "bmp_header_bad_args_magic_and_bfsize_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0))" "(< max-dim -1) (< max-pixels 0) (< max-decoded-bytes 0))")
    ("B16_hdr_max_pixels_neg1" "bmp_header_bad_args_magic_and_bfsize_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0))" "(< max-dim 0) (< max-pixels -1) (< max-decoded-bytes 0))")
    ("B17_hdr_max_dec_neg1" "bmp_header_bad_args_magic_and_bfsize_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0))" "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes -1))")
    ("B18_hdr_bad_args_err_neg2" "bmp_header_bad_args_magic_and_bfsize_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0))\n       (meta-fail meta -1))"
      "(< max-dim 0) (< max-pixels 0) (< max-decoded-bytes 0))\n       (meta-fail meta -2))")
    ("B19_hdr_len14_err_neg3" "bmp_header_bad_args_magic_and_bfsize_universal"
      "((or (< (- end pos) 14) (not (bmp-has-sig? buf pos end))) (meta-fail meta -2))"
      "((or (< (- end pos) 14) (not (bmp-has-sig? buf pos end))) (meta-fail meta -3))")
    ("B20_sig_byte0_corrupt" "bmp_header_bad_args_magic_and_bfsize_universal" "(= (get-u8 buf pos) 66)" "(= (get-u8 buf pos) 65)")
    ("B21_sig_byte1_corrupt" "bmp_header_bad_args_magic_and_bfsize_universal"
      "(= (get-u8 buf (+ pos 1)) 77)" "(= (get-u8 buf (+ pos 1)) 78)")
    ("B22_bfsize_min_25" "bmp_header_bad_args_magic_and_bfsize_universal"
      "((or (< bf-size 26) (> bf-size avail)) (meta-fail meta -2))" "((or (< bf-size 25) (> bf-size avail)) (meta-fail meta -2))")
    ("B23_bfsize_min_27" "bmp_header_bad_args_magic_and_bfsize_universal"
      "((or (< bf-size 26) (> bf-size avail)) (meta-fail meta -2))" "((or (< bf-size 27) (> bf-size avail)) (meta-fail meta -2))")
    ("B24_bfsize_drop_avail_cap" "bmp_header_bad_args_magic_and_bfsize_universal"
      "((or (< bf-size 26) (> bf-size avail)) (meta-fail meta -2))" "((< bf-size 26) (meta-fail meta -2))")
    ("B25_bfsize_err_neg3" "bmp_header_bad_args_magic_and_bfsize_universal"
      "((or (< bf-size 26) (> bf-size avail)) (meta-fail meta -2))" "((or (< bf-size 26) (> bf-size avail)) (meta-fail meta -3))")
    ("B26_dib_drop_12" "bmp_strict_reserved_and_dib_size_universal"
      "(or (= bi-size 12) (= bi-size 40) (= bi-size 52)" "(or (= bi-size 13) (= bi-size 40) (= bi-size 52)")
    ("B27_dib_drop_52" "bmp_strict_reserved_and_dib_size_universal"
      "(or (= bi-size 12) (= bi-size 40) (= bi-size 52)" "(or (= bi-size 12) (= bi-size 40) (= bi-size 53)")
    ("B28_dib_drop_56" "bmp_strict_reserved_and_dib_size_universal"
      "(= bi-size 56) (= bi-size 108) (= bi-size 124))" "(= bi-size 57) (= bi-size 108) (= bi-size 124))")
    ("B29_dib_drop_108" "bmp_strict_reserved_and_dib_size_universal"
      "(= bi-size 56) (= bi-size 108) (= bi-size 124))" "(= bi-size 56) (= bi-size 109) (= bi-size 124))")
    ("B30_dib_drop_124" "bmp_strict_reserved_and_dib_size_universal"
      "(= bi-size 56) (= bi-size 108) (= bi-size 124))" "(= bi-size 56) (= bi-size 108) (= bi-size 125))")
    ("B31_strict_res_drop_res1" "bmp_strict_reserved_and_dib_size_universal"
      "((and (flag-set? flags 2) (or (not (= res1 0)) (not (= res2 0)))) (meta-fail meta -3))"
      "((and (flag-set? flags 2) (not (= res2 0))) (meta-fail meta -3))")
    ("B32_strict_res_drop_res2" "bmp_strict_reserved_and_dib_size_universal"
      "((and (flag-set? flags 2) (or (not (= res1 0)) (not (= res2 0)))) (meta-fail meta -3))"
      "((and (flag-set? flags 2) (not (= res1 0))) (meta-fail meta -3))")
    ("B33_dib_trunc_drop_check" "bmp_strict_reserved_and_dib_size_universal"
      "(if (or (not (bmp-dib-size-valid? bi-size)) (> (+ 14 bi-size) bf-size))" "(if (not (bmp-dib-size-valid? bi-size))")
    ("B34_os2_allow_w0" "bmp_dimensions_and_int_min_cve_guard_universal" "(if (or (< w 1) (< h 1))" "(if (< h 1)")
    ("B35_os2_allow_h0" "bmp_dimensions_and_int_min_cve_guard_universal" "(if (or (< w 1) (< h 1))" "(if (< w 1)")
    ("B36_win_allow_w0" "bmp_dimensions_and_int_min_cve_guard_universal"
      "(if (or (<= w 0) (= h 0) (= h -2147483648))" "(if (or (< w 0) (= h 0) (= h -2147483648))")
    ("B37_win_allow_h0" "bmp_dimensions_and_int_min_cve_guard_universal"
      "(if (or (<= w 0) (= h 0) (= h -2147483648))" "(if (or (<= w 0) (= h -2147483648))")
    ("B38_win_allow_int_min" "bmp_dimensions_and_int_min_cve_guard_universal"
      "(if (or (<= w 0) (= h 0) (= h -2147483648))" "(if (or (<= w 0) (= h 0))")
    ("B39_max_dim_w_off_by_one" "bmp_dimensions_and_int_min_cve_guard_universal"
      "((or (> w max-dim) (> abs-h max-dim)) (meta-fail meta -4))" "((or (> w (+ max-dim 1)) (> abs-h max-dim)) (meta-fail meta -4))")
    ("B40_max_dim_h_off_by_one" "bmp_dimensions_and_int_min_cve_guard_universal"
      "((or (> w max-dim) (> abs-h max-dim)) (meta-fail meta -4))" "((or (> w max-dim) (> abs-h (+ max-dim 1))) (meta-fail meta -4))")
    ("B41_bpp_os2_allow_16" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(or (= bpp 1) (= bpp 4) (= bpp 8) (= bpp 24))" "(or (= bpp 1) (= bpp 4) (= bpp 8) (= bpp 16) (= bpp 24))")
    ("B42_bpp_win_drop_32" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(or (= bpp 1) (= bpp 4) (= bpp 8) (= bpp 16) (= bpp 24) (= bpp 32))" "(or (= bpp 1) (= bpp 4) (= bpp 8) (= bpp 16) (= bpp 24))")
    ("B43_fmt_drop_planes_check" "bmp_format_planes_bpp_comp_bitfields_universal"
      "((or (not (= planes 1)) (not (bpp-valid? bi-size bpp))) -5)" "((not (bpp-valid? bi-size bpp)) -5)")
    ("B44_fmt_rle8_allow_top_down" "bmp_format_planes_bpp_comp_bitfields_universal"
      "((= comp 1) (if (and (= bpp 8) (= top-down 0)) 0 -5))" "((= comp 1) (if (= bpp 8) 0 -5))")
    ("B45_fmt_rle4_allow_top_down" "bmp_format_planes_bpp_comp_bitfields_universal"
      "((= comp 2) (if (and (= bpp 4) (= top-down 0)) 0 -5))" "((= comp 2) (if (= bpp 4) 0 -5))")
    ("B46_fmt_rle4_allow_bpp8" "bmp_format_planes_bpp_comp_bitfields_universal"
      "((= comp 2) (if (and (= bpp 4) (= top-down 0)) 0 -5))" "((= comp 2) (if (and (or (= bpp 4) (= bpp 8)) (= top-down 0)) 0 -5))")
    ("B47_fmt_bitfields_allow_bpp24" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(if (and (>= bi-size 40) (or (= bpp 16) (= bpp 32))" "(if (and (>= bi-size 40) (or (= bpp 16) (= bpp 24) (= bpp 32))")
    ("B48_fmt_allow_unknown_comp" "bmp_format_planes_bpp_comp_bitfields_universal"
      "         0\n         -5))\n      (t -5)))" "         0\n         -5))\n      (t 0)))")
    ("B49_bfmask_allow_rm_0" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(and (mask-contiguous? rm) (mask-contiguous? gm) (mask-contiguous? bm)"
      "(and (or (= rm 0) (mask-contiguous? rm)) (mask-contiguous? gm) (mask-contiguous? bm)")
    ("B50_bfmask_allow_rm_gm_overlap" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(= (fxand rm gm) 0) (= (fxand rm bm) 0) (= (fxand gm bm) 0)" "t (= (fxand rm bm) 0) (= (fxand gm bm) 0)")
    ("B51_bfmask_allow_gm_bm_overlap" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(= (fxand rm gm) 0) (= (fxand rm bm) 0) (= (fxand gm bm) 0)" "(= (fxand rm gm) 0) (= (fxand rm bm) 0) t")
    ("B52_bfmask_16bit_drop_range" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(max-m (if (= bpp 32) 4294967295 65535))" "(max-m 4294967295)")
    ("B53_max_pal_bpp4_17" "bmp_palette_and_bfoffbits_bounds_universal" "(4 16)\n      (8 256)" "(4 17)\n      (8 256)")
    ("B54_max_pal_bpp8_255" "bmp_palette_and_bfoffbits_bounds_universal" "(4 16)\n      (8 256)" "(4 16)\n      (8 255)")
    ("B55_pal_entry_os2_4" "bmp_palette_and_bfoffbits_bounds_universal"
      "(pal-entry-sz (if (= bi-size 12) 3 4))" "(pal-entry-sz (if (= bi-size 12) 4 4))")
    ("B56_pal_extra_masks_drop" "bmp_palette_and_bfoffbits_bounds_universal"
      "(extra-masks (if (and (= bi-size 40) (= comp 3)) 12 0))" "(extra-masks 0)")
    ("B57_pal_clr_used_indexed_drop" "bmp_palette_and_bfoffbits_bounds_universal"
      "((and (<= bpp 8) (> clr-used max-pal)) -6)" "((= 0 1) -6)")
    ("B58_pal_clr_used_truecolor_drop" "bmp_palette_and_bfoffbits_bounds_universal"
      "((and (> bpp 8) (> clr-used 256)) -6)" "((= 0 1) -6)")
    ("B59_pal_bfoff_lt_min_drop" "bmp_palette_and_bfoffbits_bounds_universal"
      "(if (or (< bf-off min-off) (> bf-off bf-size)) -6 0)" "(if (> bf-off bf-size) -6 0)")
    ("B60_pal_bfoff_gt_bfsize_drop" "bmp_palette_and_bfoffbits_bounds_universal"
      "(if (or (< bf-off min-off) (> bf-off bf-size)) -6 0)" "(if (< bf-off min-off) -6 0)")
    ("B61_stride_allow_w0" "bmp_row_stride_and_decoded_bytes_overflow_safe_universal"
      "(if (or (< w 1) (> w 2147483647) (< bpp 1) (> bpp 32))" "(if (or (< w 0) (> w 2147483647) (< bpp 1) (> bpp 32))")
    ("B62_stride_allow_bpp33" "bmp_row_stride_and_decoded_bytes_overflow_safe_universal"
      "(if (or (< w 1) (> w 2147483647) (< bpp 1) (> bpp 32))" "(if (or (< w 1) (> w 2147483647) (< bpp 1) (> bpp 33))")
    ("B63_stride_round_down" "bmp_row_stride_and_decoded_bytes_overflow_safe_universal"
      "(* (/ (+ (* w bpp) 31) 32) 4)" "(* (/ (* w bpp) 32) 4)")
    ("B64_bitfields_skip_contiguous" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(= (fxand (fx+ m (fxand m (fx- 0 m))) m) 0)))" "t))")
    ("B65_decoded_drop_ovf_guard" "bmp_row_stride_and_decoded_bytes_overflow_safe_universal"
      "((> h (div-pos (div-pos (max-fixnum) 4) w)) -1)" "((= 0 1) -1)")
    ("B66_decoded_mul_3" "bmp_row_stride_and_decoded_bytes_overflow_safe_universal" "(t (* (* w h) 4))))" "(t (* (* w h) 3))))")
    ("B67_bomb_drop_dec_lt_4" "bmp_bomb_caps_and_bisizeimage_desync_universal"
      "((or (< stride 4) (< dec 4)) (meta-fail meta -7))" "((< stride 4) (meta-fail meta -7))")
    ("B68_bomb_drop_max_pixels" "bmp_bomb_caps_and_bisizeimage_desync_universal" "(> abs-h (div-pos max-pixels w))" "nil")
    ("B69_bomb_max_pixels_ge" "bmp_bomb_caps_and_bisizeimage_desync_universal"
      "(> abs-h (div-pos max-pixels w))" "(>= abs-h (div-pos max-pixels w))")
    ("B70_bomb_drop_max_decoded" "bmp_bomb_caps_and_bisizeimage_desync_universal" "(> dec max-decoded-bytes))" "nil)")
    ("B71_bisizeimg_drop_gt_avail" "bmp_bomb_caps_and_bisizeimage_desync_universal" "(if (or (> img-size avail-pix)" "(if (or nil")
    ("B72_bisizeimg_drop_lt_pixbytes" "bmp_bomb_caps_and_bisizeimage_desync_universal"
      "(and (or (= comp 0) (= comp 3)) (> img-size 0) (< img-size pix-bytes)))" "nil)")
    ("B73_bisizeimg_err_neg8" "bmp_bomb_caps_and_bisizeimage_desync_universal" "(meta-fail meta -10)" "(meta-fail meta -8)")
    ("B74_val_trunc_drop_comp3" "bmp_validate_uncompressed_truncation_and_trailing_universal"
      "((and (or (= comp 0) (= comp 3)) (< (- (- cend pos) bf-off) (* stride abs-h)))"
      "((and (= comp 0) (< (- (- cend pos) bf-off) (* stride abs-h)))")
    ("B75_val_trunc_err_neg9" "bmp_validate_uncompressed_truncation_and_trailing_universal"
      "(meta-fail m1 -8))" "(meta-fail m1 -9))")
    ("B76_val_rle_drop_comp2" "bmp_validate_uncompressed_truncation_and_trailing_universal"
      "((and (or (= comp 1) (= comp 2))" "((and (= comp 1)")
    ("B77_val_rle_err_neg8" "bmp_validate_uncompressed_truncation_and_trailing_universal" "(meta-fail m1 -9))" "(meta-fail m1 -8))")
    ("B78_val_trailing_allow_default" "bmp_validate_uncompressed_truncation_and_trailing_universal"
      "((and (not (flag-set? flags 1)) (< cend end))" "(nil")
    ("B79_val_trailing_err_neg8" "bmp_validate_uncompressed_truncation_and_trailing_universal"
      "(meta-fail m1 -12))" "(meta-fail m1 -8))")
    ("B80_rle_trunc_2b_off_by_one" "bmp_rle_eob_and_truncation_universal" "((> (+ p 2) limit) -9)" "((> (+ p 1) limit) -9)")
    ("B81_rle_eob_val_2" "bmp_rle_eob_and_truncation_universal" "((= val 1) 0)" "((= val 2) 0)")
    ("B82_rle_run_drop_y_oob" "bmp_rle_run_and_eol_oob_universal"
      "(if (or (>= y h) (> (+ x cnt) w)\n                      (>= hi pal-entries)"
      "(if (or nil (> (+ x cnt) w)\n                      (>= hi pal-entries)")
    ("B83_rle_run_drop_x_oob" "bmp_rle_run_and_eol_oob_universal"
      "(if (or (>= y h) (> (+ x cnt) w)\n                      (>= hi pal-entries)"
      "(if (or (>= y h) nil\n                      (>= hi pal-entries)")
    ("B84_rle_eol_drop_y_oob" "bmp_rle_run_and_eol_oob_universal"
      "((= val 0)\n            (if (>= y h)\n              -9" "((= val 0)\n            (if nil\n              -9")
    ("B85_rle_delta_drop_x_oob" "bmp_rle_delta_escape_oob_universal"
      "(if (or (>= (+ x dx) w) (>= (+ y dy) h))" "(if (>= (+ y dy) h)")
    ("B86_rle_delta_drop_y_oob" "bmp_rle_delta_escape_oob_universal"
      "(if (or (>= (+ x dx) w) (>= (+ y dy) h))" "(if (>= (+ x dx) w)")
    ("B87_rle_abs_drop_pad" "bmp_rle_absolute_mode_oob_universal" "(padded (+ raw (mod raw 2)))" "(padded raw)")
    ("B88_rle_abs_drop_x_oob" "bmp_rle_absolute_mode_oob_universal"
      "(if (or (> q2 limit) (>= y h) (> (+ x val) w)" "(if (or (> q2 limit) (>= y h)")
    ("B89_val_trunc_leak_stale_meta" "bmp_validate_into_error_hygiene_universal" "(meta-fail m1 -8))" "(put-i64 m1 0 -8))")
    ("B90_val_trailing_leak_stale_meta" "bmp_validate_into_error_hygiene_universal" "(meta-fail m1 -12))" "(put-i64 m1 0 -12))")
    ("B91_valid_p_allow_neg1" "bmp_valid_iff_rc_nonneg_universal"
      "(if (> (bmp-validate buf pos end flags max-dim max-pixels max-decoded-bytes) 0) t nil)"
      "(if (> (bmp-validate buf pos end flags max-dim max-pixels max-decoded-bytes) -2) t nil)")
    ("B92_bitfields_skip_alpha_mask" "bmp_format_planes_bpp_comp_bitfields_universal"
      "(am (if (>= bi-size 56) (get-u32le buf (+ pos 66)) 0))" "(am 0)")
    ("B93_enc_size_stride_round_down" "bmp_encode_rgb24_size_and_check_universal"
      "(let ((stride (* (/ (+ (* w 3) 3) 4) 4)))" "(let ((stride (* (/ (* w 3) 4) 4)))")
    ("B94_enc_check_dst_off_by_one" "bmp_encode_rgb24_size_and_check_universal"
      "((< (- dst-len wp) total) -11)" "((< (- dst-len wp) (- total 1)) -11)")
    ("B95_enc_check_dst_err_neg1" "bmp_encode_rgb24_size_and_check_universal"
      "((< (- dst-len wp) total) -11)" "((< (- dst-len wp) total) -1)")
    ("B96_enc_into_touch_dst_on_err" "bmp_encode_rgb24_error_leaves_dst_untouched_universal"
      "(if (< total 0)\n        dst" "(if (< total 0)\n        (put-u8 dst wp 0)")
    ("B97_enc_hdr_bpp_32" "witness_encode_rgb24_roundtrip"
      "(put-u16le (put-u16le d2 (+ wp 26) 1) (+ wp 28) 24)" "(put-u16le (put-u16le d2 (+ wp 26) 1) (+ wp 28) 32)")
    ("B98_fmt_bitfields_v3_only" "witness_bmp32_v4_bitfields_accepted"
      "(if (and (>= bi-size 40) (or (= bpp 16) (= bpp 32))" "(if (and (= bi-size 40) (or (= bpp 16) (= bpp 32))")
    ("B99_val_rle_swap_rle4_flag" "witness_rle8_stream_accepted"
      "(< (rle-validate buf (+ pos bf-off) rle-end w abs-h (= comp 2) pal-entries) 0)))"
      "(< (rle-validate buf (+ pos bf-off) rle-end w abs-h (= comp 1) pal-entries) 0)))")
    ("B100_fmt_rle4_require_top_down" "witness_rle4_stream_accepted"
      "((= comp 2) (if (and (= bpp 4) (= top-down 0)) 0 -5))" "((= comp 2) (if (and (= bpp 4) (= top-down 1)) 0 -5))"))))
