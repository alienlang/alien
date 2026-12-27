(suite
  (name "webp_checked")
  (source "lib/checked_media_mods/webp_checked.aln")
  (roots-file "bench/verify/webp_checked/webp_roots.txt")
  (roots-module "WebpCheckedExtracted")
  (extracted-mod "WebpCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/webp_checked/WebpCheckedProof.lean")
  (mutants (
    ("W01_flags_allow_neg1" "webp_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("W02_flags_allow_32" "webp_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("W03_check_bounds_pos_neg1" "webp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("W04_check_bounds_pos_over_end" "webp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos (+ end 1)) (<= end n))")
    ("W05_check_bounds_end_over_n" "webp_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("W06_flag_set_bit1_broken" "webp_flags_and_bounds_exact_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 2))")
    ("W07_meta_new_len_9" "webp_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("W08_meta_new_init_0" "webp_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("W09_meta_rc_short_ret_0" "webp_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("W10_meta_rc_short_thresh_9" "webp_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("W11_val_short_meta_thresh_9" "webp_meta_undersized_and_reuse_hygiene_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 9) (clear-short-meta meta))")
    ("W12_meta_fail_stale_slot1" "webp_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("W13_val_magic_err_neg3" "webp_validate_bad_args_and_magic_universal"
      "((not (webp-has-magic? buf pos end)) (meta-fail meta -2))" "((not (webp-has-magic? buf pos end)) (meta-fail meta -3))")
    ("W14_magic_riff_corrupt" "webp_validate_bad_args_and_magic_universal"
      "(= (get-le32 buf pos) 1179011410)" "(= (get-le32 buf pos) 1179011411)")
    ("W15_magic_webp_corrupt" "webp_validate_bad_args_and_magic_universal"
      "(= (get-le32 buf (+ pos 8)) 1346520407)" "(= (get-le32 buf (+ pos 8)) 1346520408)")
    ("W16_magic_rsz_min_11" "webp_validate_bad_args_and_magic_universal" "(>= rsz 12)" "(>= rsz 11)")
    ("W17_magic_rsz_max_off1" "webp_validate_bad_args_and_magic_universal"
      "(<= rsz (- (- end pos) 8))" "(<= rsz (- (- end pos) 7))")
    ("W18_val_max_dim_neg1" "webp_validate_bad_args_and_magic_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-frames 0)" "(< max-dim -1) (< max-pixels 0) (< max-frames 0)")
    ("W19_val_max_pixels_neg1" "webp_validate_bad_args_and_magic_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-frames 0)" "(< max-dim 0) (< max-pixels -1) (< max-frames 0)")
    ("W20_val_max_frames_neg1" "webp_validate_bad_args_and_magic_universal"
      "(< max-dim 0) (< max-pixels 0) (< max-frames 0)" "(< max-dim 0) (< max-pixels 0) (< max-frames -1)")
    ("W21_val_max_total_px_neg1" "webp_validate_bad_args_and_magic_universal"
      "(< max-total-pixels 0) (< max-chunks 0))" "(< max-total-pixels -1) (< max-chunks 0))")
    ("W22_val_max_chunks_0_allow" "webp_validate_bad_args_and_magic_universal"
      "((< max-chunks 1) (meta-fail meta -10))" "((< max-chunks 0) (meta-fail meta -10))")
    ("W23_step_chunk_over_off1" "webp_chunk_framing_pad_and_unknown_universal"
      "((or (< sz 0) (> sz rem)) -3)" "((or (< sz 0) (> sz (+ rem 1))) -3)")
    ("W24_step_chunk_odd_nopad_allow" "webp_chunk_framing_pad_and_unknown_universal" "((< rem (+ sz 1)) -3)" "((< rem sz) -3)")
    ("W25_step_chunk_strict_pad_ignore" "webp_chunk_framing_pad_and_unknown_universal"
      "((and (flag-set? flags 2) (not (= (get-u8 buf (+ (+ cur 8) sz)) 0))) -3)" "(nil -3)")
    ("W26_step_chunk_odd_no_pad_inc" "webp_chunk_framing_pad_and_unknown_universal"
      "(t (+ (+ (+ cur 8) sz) 1))" "(t (+ (+ cur 8) sz))")
    ("W27_vp8x_forbid_unk_ignore" "webp_chunk_framing_pad_and_unknown_universal"
      "((flag-set? flags 4) (meta-fail meta -3))\n        (t (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 meta 0 nxt) 3 st)"
      "(nil (meta-fail meta -3))\n        (t (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 meta 0 nxt) 3 st)")
    ("W28_vp8x_forbid_unk_err_neg7" "webp_chunk_framing_pad_and_unknown_universal"
      "((flag-set? flags 4) (meta-fail meta -3))\n        (t (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 meta 0 nxt) 3 st)"
      "((flag-set? flags 4) (meta-fail meta -7))\n        (t (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 meta 0 nxt) 3 st)")
    ("W29_walk_vp8x_chunks_gt" "webp_chunk_storm_dos_cap_universal"
      "((>= chunks max-chunks) (meta-fail meta -10))\n      (t\n       (let* (((m1 !i64-vec) (handle-vp8x-chunk"
      "((> chunks max-chunks) (meta-fail meta -10))\n      (t\n       (let* (((m1 !i64-vec) (handle-vp8x-chunk")
    ("W30_walk_vp8x_chunks_err_neg9" "webp_chunk_storm_dos_cap_universal"
      "((>= chunks max-chunks) (meta-fail meta -10))\n      (t\n       (let* (((m1 !i64-vec) (handle-vp8x-chunk"
      "((>= chunks max-chunks) (meta-fail meta -9))\n      (t\n       (let* (((m1 !i64-vec) (handle-vp8x-chunk")
    ("W31_scan_anmf_chunks_gt" "webp_chunk_storm_dos_cap_universal"
      "((>= chunks max-chunks) (meta-fail meta -10))\n      (t\n       (let* (((m1 !i64-vec) (handle-anmf-sub"
      "((> chunks max-chunks) (meta-fail meta -10))\n      (t\n       (let* (((m1 !i64-vec) (handle-anmf-sub")
    ("W32_scan_anmf_chunks_err_neg9" "webp_chunk_storm_dos_cap_universal"
      "((>= chunks max-chunks) (meta-fail meta -10))\n      (t\n       (let* (((m1 !i64-vec) (handle-anmf-sub"
      "((>= chunks max-chunks) (meta-fail meta -9))\n      (t\n       (let* (((m1 !i64-vec) (handle-anmf-sub")
    ("W33_vp8_allow_h0" "webp_vp8_header_universal"
      "(if (or (= w 0) (= h 0)) -4 (+ (* w 32768) h))" "(if (= w 0) -4 (+ (* w 32768) h))")
    ("W34_vp8_allow_interframe" "webp_vp8_header_universal"
      "(or (not (= ftype 0)) (> ver 3) (= show 0) (> p0 (- sz 10)))" "(or (> ver 3) (= show 0) (> p0 (- sz 10)))")
    ("W35_vp8_allow_ver4" "webp_vp8_header_universal"
      "(or (not (= ftype 0)) (> ver 3) (= show 0) (> p0 (- sz 10)))" "(or (not (= ftype 0)) (> ver 4) (= show 0) (> p0 (- sz 10)))")
    ("W36_vp8_allow_show0" "webp_vp8_header_universal"
      "(or (not (= ftype 0)) (> ver 3) (= show 0) (> p0 (- sz 10)))" "(or (not (= ftype 0)) (> ver 3) (> p0 (- sz 10)))")
    ("W37_vp8_allow_p0_over" "webp_vp8_header_universal"
      "(or (not (= ftype 0)) (> ver 3) (= show 0) (> p0 (- sz 10)))" "(or (not (= ftype 0)) (> ver 3) (= show 0) (> p0 (- sz 9)))")
    ("W38_vp8_sync_byte0_corrupt" "webp_vp8_header_universal"
      "(not (= (get-u8 buf (+ data 3)) 157))" "(not (= (get-u8 buf (+ data 3)) 158))")
    ("W39_vp8_sync_byte1_corrupt" "webp_vp8_header_universal"
      "(not (= (get-u8 buf (+ data 4)) 1))" "(not (= (get-u8 buf (+ data 4)) 2))")
    ("W40_vp8_allow_w0" "webp_vp8_header_universal"
      "(if (or (= w 0) (= h 0)) -4 (+ (* w 32768) h))" "(if (= h 0) -4 (+ (* w 32768) h))")
    ("W41_vp8l_short_len_4" "webp_vp8l_header_universal"
      "(if (or (< sz 5) (not (= (get-u8 buf data) 47)))" "(if (or (< sz 4) (not (= (get-u8 buf data) 47)))")
    ("W42_vp8l_sig_corrupt" "webp_vp8l_header_universal"
      "(if (or (< sz 5) (not (= (get-u8 buf data) 47)))" "(if (or (< sz 5) (not (= (get-u8 buf data) 48)))")
    ("W43_vp8l_allow_ver1" "webp_vp8l_header_universal" "(if (not (= ver 0))\n          -5" "(if (> ver 1)\n          -5")
    ("W44_vp8l_w_off_by_one" "webp_vp8l_header_universal" "(w (+ (fxand hd 16383) 1))" "(w (+ (fxand hd 16383) 2))")
    ("W45_simple_extra_chunk_err_neg3" "webp_simple_container_trailing_and_extra_universal"
      "(if (not (= nxt riff-end))\n      (meta-fail meta -6)" "(if (not (= nxt riff-end))\n      (meta-fail meta -3)")
    ("W46_simple_extra_chunk_allow" "webp_simple_container_trailing_and_extra_universal"
      "(if (not (= nxt riff-end))\n      (meta-fail meta -6)" "(if nil\n      (meta-fail meta -6)")
    ("W47_simple_trailing_allow" "webp_simple_container_trailing_and_extra_universal"
      "((and (not (flag-set? flags 1)) (< riff-end end)) (meta-fail meta -11))\n          (t (meta-write meta riff-end kind"
      "(nil (meta-fail meta -11))\n          (t (meta-write meta riff-end kind")
    ("W48_simple_trailing_err_neg3" "webp_simple_container_trailing_and_extra_universal"
      "((and (not (flag-set? flags 1)) (< riff-end end)) (meta-fail meta -11))\n          (t (meta-write meta riff-end kind"
      "((and (not (flag-set? flags 1)) (< riff-end end)) (meta-fail meta -3))\n          (t (meta-write meta riff-end kind")
    ("W49_vp8x_len_not10_err_neg3" "webp_vp8x_header_and_dup_universal"
      "(if (not (= sz 10))\n      (meta-fail meta -6)" "(if (not (= sz 10))\n      (meta-fail meta -3)")
    ("W50_vp8x_rsv_ignore" "webp_vp8x_header_and_dup_universal" "((not (= rsv 0)) (meta-fail meta -6))" "(nil (meta-fail meta -6))")
    ("W51_vp8x_rsv_mask_192" "webp_vp8x_header_and_dup_universal" "(fxand fl 193)" "(fxand fl 192)")
    ("W52_vp8x_rfc_u32_ovf_ignore" "webp_vp8x_header_and_dup_universal"
      "((> ch (div-pos 4294967295 cw)) (meta-fail meta -6))" "(nil (meta-fail meta -6))")
    ("W53_vp8x_dup_err_neg7" "webp_vp8x_header_and_dup_universal"
      "((= tag 1480085590) (meta-fail meta -6))" "((= tag 1480085590) (meta-fail meta -7))")
    ("W54_vp8x_forbid_anim_ignore" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (flag-set? flags 8) (not (= (fxand fl 2) 0))) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W55_vp8x_forbid_meta_ignore" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (flag-set? flags 16) (not (= (fxand fl 44) 0))) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W56_finish_vp8x_iccp_miss_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (not (= (fxand st 1) 0)) (= (fxand st 32) 0)) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W57_finish_vp8x_exif_miss_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (not (= (fxand st 4) 0)) (= (fxand st 64) 0)) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W58_finish_vp8x_xmp_miss_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (not (= (fxand st 8) 0)) (= (fxand st 128) 0)) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W59_finish_vp8x_anim_no_frames_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and is-anim (or (= (fxand st 256) 0) (< frames 1))) (meta-fail meta -7))"
      "((and is-anim (= (fxand st 256) 0)) (meta-fail meta -7))")
    ("W60_finish_vp8x_still_no_img_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (not is-anim) (= (fxand st 6144) 0)) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W61_finish_vp8x_trailing_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (not (flag-set? flags 1)) (< riff-end end)) (meta-fail meta -11))\n        (t (meta-write meta riff-end (if is-anim 4 3)"
      "(nil (meta-fail meta -11))\n        (t (meta-write meta riff-end (if is-anim 4 3)")
    ("W62_vp8x_alph_must_follow_vp8_ignore" "webp_vp8x_chunk_order_and_still_rules_universal"
      "((and (not (= (fxand st 512) 0)) (not (= tag 540561494))) (meta-fail meta -7))" "(nil (meta-fail meta -7))")
    ("W63_finish_vp8x_still_alpha_no_alph_allow" "webp_vp8x_policy_and_flag_consistency_universal"
      "((and (not is-anim) (not (= (fxand st 2) 0)) (not (= (fxand st 2048) 0)) (= (fxand st 1024) 0))\n         (meta-fail meta -7))"
      "(nil\n         (meta-fail meta -7))")
    ("W64_vp8x_exif_noflag_allow" "webp_vp8x_chunk_order_and_still_rules_universal"
      "(if (or (flag-set? flags 16) (= (fxand st 4) 0) (not (= (fxand st 64) 0)))"
      "(if (or (flag-set? flags 16) (not (= (fxand st 64) 0)))")
    ("W65_vp8x_xmp_dup_allow" "webp_vp8x_chunk_order_and_still_rules_universal"
      "(if (or (flag-set? flags 16) (= (fxand st 8) 0) (not (= (fxand st 128) 0)))" "(if (or (flag-set? flags 16) (= (fxand st 8) 0))")
    ("W66_vp8x_anmf_before_anim_allow" "webp_vp8x_chunk_order_and_still_rules_universal"
      "(if (or (= (fxand st 16) 0) (= (fxand st 256) 0))\n           (meta-fail meta -7)"
      "(if (= (fxand st 16) 0)\n           (meta-fail meta -7)")
    ("W67_vp8x_still_alph_noflag_allow" "webp_vp8x_chunk_order_and_still_rules_universal"
      "((or (not (= (fxand st 16) 0)) (= (fxand st 2) 0)\n              (not (= (fxand st 1024) 0)) (not (= (fxand st 6144) 0)))"
      "((or (not (= (fxand st 16) 0))\n              (not (= (fxand st 1024) 0)) (not (= (fxand st 6144) 0)))")
    ("W68_anim_noflag_err_neg8" "webp_anim_and_alph_rules_universal"
      "((= (fxand st 16) 0) (meta-fail meta -7))" "((= (fxand st 16) 0) (meta-fail meta -8))")
    ("W69_anim_bad_len_allow" "webp_anim_and_alph_rules_universal"
      "((or (not (= (fxand st 256) 0)) (> frames 0) (not (= sz 6))) (meta-fail meta -8))"
      "((or (not (= (fxand st 256) 0)) (> frames 0)) (meta-fail meta -8))")
    ("W70_anim_dup_allow" "webp_anim_and_alph_rules_universal"
      "((or (not (= (fxand st 256) 0)) (> frames 0) (not (= sz 6))) (meta-fail meta -8))"
      "((or (> frames 0) (not (= sz 6))) (meta-fail meta -8))")
    ("W71_alph_rsv_allow" "webp_anim_and_alph_rules_universal"
      "((or (not (= rsv 0)) (> pre 1) (> comp 1)) nil)" "((or (> pre 1) (> comp 1)) nil)")
    ("W72_alph_comp2_allow" "webp_anim_and_alph_rules_universal"
      "((or (not (= rsv 0)) (> pre 1) (> comp 1)) nil)" "((or (not (= rsv 0)) (> pre 1) (> comp 2)) nil)")
    ("W73_alph_raw_len_ignore" "webp_anim_and_alph_rules_universal"
      "((= comp 0) (and (> w 0) (> h 0) (= (- sz 1) (* w h))))" "((= comp 0) (and (> w 0) (> h 0)))")
    ("W74_anmf_short_len_15" "webp_anmf_header_and_canvas_containment_universal"
      "(if (< sz 16)\n      (meta-fail meta -8)" "(if (< sz 15)\n      (meta-fail meta -8)")
    ("W75_anmf_rsv_bits_allow" "webp_anmf_header_and_canvas_containment_universal"
      "((not (= (fxand af 252) 0)) (meta-fail meta -8))" "(nil (meta-fail meta -8))")
    ("W76_anmf_escape_x_allow" "webp_anmf_header_and_canvas_containment_universal"
      "((or (> (+ fx fw) cw) (> (+ fy fh) ch)) (meta-fail meta -8))" "((> (+ fy fh) ch) (meta-fail meta -8))")
    ("W77_anmf_escape_y_allow" "webp_anmf_header_and_canvas_containment_universal"
      "((or (> (+ fx fw) cw) (> (+ fy fh) ch)) (meta-fail meta -8))" "((> (+ fx fw) cw) (meta-fail meta -8))")
    ("W78_anmf_max_frames_gt" "webp_anmf_header_and_canvas_containment_universal"
      "((>= frames max-frames) (meta-fail meta -9))" "((> frames max-frames) (meta-fail meta -9))")
    ("W79_anmf_sub_alph_dangle_allow" "webp_anmf_nested_bitstream_rules_universal"
      "((and (= alph-st 1) (not (= tag 540561494))) (meta-fail meta -8))" "(nil (meta-fail meta -8))")
    ("W80_anmf_sub_vp8_dim_mis_allow" "webp_anmf_nested_bitstream_rules_universal"
      "(if (or (not (= seen-img 0)) (< wh 0)\n                   (not (= (fxshr wh 15) fw)) (not (= (fxand wh 32767) fh)))"
      "(if (or (not (= seen-img 0)) (< wh 0))")
    ("W81_anmf_empty_allow" "webp_anmf_nested_bitstream_rules_universal"
      "(if (or (= alph-st 1) (= seen-img 0))\n         (meta-fail meta -8)" "(if (= alph-st 1)\n         (meta-fail meta -8)")
    ("W82_anmf_sub_trunc_err_neg8" "webp_anmf_nested_bitstream_rules_universal"
      "((< (- aend cur) 8) (meta-fail meta -3))" "((< (- aend cur) 8) (meta-fail meta -8))")
    ("W83_vp8x_max_dim_ch_off1" "webp_bomb_caps_overflow_free_universal"
      "((or (> cw max-dim) (> ch max-dim) (> ch (div-pos max-pixels cw))) (meta-fail meta -9))"
      "((or (> cw max-dim) (> ch (+ max-dim 1)) (> ch (div-pos max-pixels cw))) (meta-fail meta -9))")
    ("W84_vp8x_max_dim_cw_off1" "webp_bomb_caps_overflow_free_universal"
      "((or (> cw max-dim) (> ch max-dim) (> ch (div-pos max-pixels cw))) (meta-fail meta -9))"
      "((or (> cw (+ max-dim 1)) (> ch max-dim) (> ch (div-pos max-pixels cw))) (meta-fail meta -9))")
    ("W85_vp8x_max_pixels_ignore" "webp_bomb_caps_overflow_free_universal"
      "((or (> cw max-dim) (> ch max-dim) (> ch (div-pos max-pixels cw))) (meta-fail meta -9))"
      "((or (> cw max-dim) (> ch max-dim)) (meta-fail meta -9))")
    ("W86_vp8x_still_vp8_mtp_ignore" "webp_bomb_caps_overflow_free_universal"
      "((or (< max-frames 1) (> ch (div-pos max-total-px cw))) (meta-fail meta -9))\n           (t\n            (let ((st0"
      "((< max-frames 1) (meta-fail meta -9))\n           (t\n            (let ((st0")
    ("W87_meta_fail_stale_slot5" "webp_validate_into_error_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 0 -1 -1 -1 -1)")
    ("W88_meta_fail_stale_slot9" "webp_validate_into_error_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("W89_valid_p_allow_neg1" "webp_valid_iff_rc_pos_universal"
      "(> (webp-validate buf pos end flags max-dim max-pixels max-frames\n                      max-total-pixels max-chunks)\n       0)"
      "(> (webp-validate buf pos end flags max-dim max-pixels max-frames\n                      max-total-pixels max-chunks)\n       -2)")
    ("W90_valid_p_reject_32" "webp_valid_iff_rc_pos_universal"
      "(> (webp-validate buf pos end flags max-dim max-pixels max-frames\n                      max-total-pixels max-chunks)\n       0)"
      "(> (webp-validate buf pos end flags max-dim max-pixels max-frames\n                      max-total-pixels max-chunks)\n       32)")
    ("W91_enc_size_31" "webp_encode_vp8l_1x1_size_and_check_universal"
      "(def webp-encode-vp8l-1x1-size () -> i64 32)" "(def webp-encode-vp8l-1x1-size () -> i64 31)")
    ("W92_enc_u8_ok_allow_256" "webp_encode_vp8l_1x1_size_and_check_universal"
      "(and (>= c 0) (<= c 255))" "(and (>= c 0) (<= c 256))")
    ("W93_enc_check_dst_31_ok" "webp_encode_vp8l_1x1_size_and_check_universal"
      "((< (- dst-len wp) 32) -12)" "((< (- dst-len wp) 31) -12)")
    ("W94_enc_touch_dst_on_err" "webp_encode_vp8l_1x1_error_leaves_dst_untouched_universal"
      "(if (< (webp-encode-vp8l-1x1-check r g b a (u8-vec-len dst) wp) 0)\n      dst"
      "(if (< (webp-encode-vp8l-1x1-check r g b a (u8-vec-len dst) wp) 0)\n      (put-u8 dst 0 0)")
    ("W95_enc_alpha_flag_inverted" "witness_encode_vp8l_1x1_roundtrip" "(if (= a 255) 0 268435456)" "(if (= a 255) 268435456 0)")
    ("W96_enc_riff_size_23" "witness_encode_vp8l_1x1_roundtrip"
      "(put-le32 (put-le32 dst wp 1179011410) (+ wp 4) 24)" "(put-le32 (put-le32 dst wp 1179011410) (+ wp 4) 23)")
    ("W97_simple_meta_kind_0" "witness_simple_vp8_accepted"
      "(meta-write meta riff-end kind w h 1 1 (* w h) a riff-end fseen)" "(meta-write meta riff-end 0 w h 1 1 (* w h) a riff-end fseen)")
    ("W98_vp8x_still_alph_fseen_drop2" "witness_vp8x_still_alph_vp8_accepted"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 (fxor st 1536)) 4 frames) 6 total-px)\n                     9 (fxor fseen 2))"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 (fxor st 1536)) 4 frames) 6 total-px)\n                     9 fseen)")
    ("W99_vp8x_still_vp8_frames_2" "witness_vp8x_still_alph_vp8_accepted"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 st0) 4 1) 6 (* cw ch)) 9 fseen)"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 st0) 4 2) 6 (* cw ch)) 9 fseen)")
    ("W100_vp8x_anim_fseen_drop16" "witness_vp8x_anim_anmf_vp8l_accepted"
      "(put-i64 (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 meta 0 nxt) 3 (fxor st 256)) 4 frames) 5 c1) 6 total-px)\n                       9 (fxor fs1 16))"
      "(put-i64 (put-i64 (put-i64 (put-i64 (put-i64 (put-i64 meta 0 nxt) 3 (fxor st 256)) 4 frames) 5 c1) 6 total-px)\n                       9 fs1)")
    ("W101_anmf_vp8l_alpha_err_neg8" "webp_anmf_nested_bitstream_rules_universal"
      "((and (= (fxshr wha 30) 1) (= vp8x-alpha 0)) (meta-fail meta -7))"
      "((and (= (fxshr wha 30) 1) (= vp8x-alpha 0)) (meta-fail meta -8))"))))
