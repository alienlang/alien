(suite
  (name "wav_checked")
  (source "lib/checked_media_mods/wav_checked.aln")
  (roots-file "bench/verify/wav_checked/wav_roots.txt")
  (roots-module "WavCheckedExtracted")
  (extracted-mod "WavCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/wav_checked/WavCheckedProof.lean")
  (mutants (
    ("W01_flags_allow_neg1" "wav_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("W02_flags_allow_32" "wav_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("W03_flag_bit1_invert" "wav_flags_and_bounds_exact_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("W04_flag_bit2_invert" "wav_flags_and_bounds_exact_universal" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("W05_flag_bit4_invert" "wav_flags_and_bounds_exact_universal" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("W06_flag_bit8_invert" "wav_flags_and_bounds_exact_universal" "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("W07_flag_bit16_invert" "wav_flags_and_bounds_exact_universal"
      "(16 (= (mod (/ flags 16) 2) 1))" "(16 (= (mod (/ flags 16) 2) 0))")
    ("W08_check_bounds_end_over_n" "wav_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("W09_check_span_k_over" "wav_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ (- n pos) 1)))")
    ("W10_meta_new_len_9" "wav_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("W11_meta_new_init_0" "wav_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("W12_meta_rc_short_ret_0" "wav_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("W13_meta_rc_short_thresh_9" "wav_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("W14_meta_fail_stale_slot1" "wav_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("W15_meta_fail_stale_slot9" "wav_meta_undersized_and_reuse_hygiene_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("W16_val_mch_neg1" "wav_validate_bad_args_and_header_universal"
      "(< max-channels 0) (> max-channels 64)\n           (< max-rate 0) (> max-rate 768000)\n           (< max-frames 0)"
      "(< max-channels -1) (> max-channels 64)\n           (< max-rate 0) (> max-rate 768000)\n           (< max-frames 0)")
    ("W17_val_mch_over64" "wav_validate_bad_args_and_header_universal"
      "(< max-channels 0) (> max-channels 64)\n           (< max-rate 0) (> max-rate 768000)\n           (< max-frames 0)"
      "(< max-channels 0) (> max-channels 65)\n           (< max-rate 0) (> max-rate 768000)\n           (< max-frames 0)")
    ("W18_val_mr_neg1" "wav_validate_bad_args_and_header_universal"
      "(< max-channels 0) (> max-channels 64)\n           (< max-rate 0) (> max-rate 768000)\n           (< max-frames 0)"
      "(< max-channels 0) (> max-channels 64)\n           (< max-rate -1) (> max-rate 768000)\n           (< max-frames 0)")
    ("W19_val_mr_over768k" "wav_validate_bad_args_and_header_universal"
      "(< max-channels 0) (> max-channels 64)\n           (< max-rate 0) (> max-rate 768000)\n           (< max-frames 0)"
      "(< max-channels 0) (> max-channels 64)\n           (< max-rate 0) (> max-rate 768001)\n           (< max-frames 0)")
    ("W20_val_mf_neg1" "wav_validate_bad_args_and_header_universal"
      "(< max-frames 0) (< max-data-bytes 0) (< max-chunks 0))" "(< max-frames -1) (< max-data-bytes 0) (< max-chunks 0))")
    ("W21_val_md_neg1" "wav_validate_bad_args_and_header_universal"
      "(< max-frames 0) (< max-data-bytes 0) (< max-chunks 0))" "(< max-frames 0) (< max-data-bytes -1) (< max-chunks 0))")
    ("W22_val_mc_neg1" "wav_validate_bad_args_and_header_universal"
      "(< max-frames 0) (< max-data-bytes 0) (< max-chunks 0))" "(< max-frames 0) (< max-data-bytes 0) (< max-chunks -1))")
    ("W23_val_bad_args_err_neg2" "wav_validate_bad_args_and_header_universal"
      "(< max-frames 0) (< max-data-bytes 0) (< max-chunks 0))\n       (meta-fail meta -1))"
      "(< max-frames 0) (< max-data-bytes 0) (< max-chunks 0))\n       (meta-fail meta -2))")
    ("W24_riff_size_off_5" "wav_validate_bad_args_and_header_universal"
      "(let ((rsize (get-le32 buf (+ pos 4))))" "(let ((rsize (get-le32 buf (+ pos 5))))")
    ("W25_riff_magic_corrupt" "wav_validate_bad_args_and_header_universal"
      "(= (get-le32 buf pos) 1179011410)" "(= (get-le32 buf pos) 1179011411)")
    ("W26_wave_magic_corrupt" "wav_validate_bad_args_and_header_universal"
      "(= (get-le32 buf (+ pos 8)) 1163280727)" "(= (get-le32 buf (+ pos 8)) 1163280728)")
    ("W27_riff_size_min_3" "wav_validate_bad_args_and_header_universal"
      "(and (>= rsize 4) (<= rsize (- (- end pos) 8)))" "(and (>= rsize 3) (<= rsize (- (- end pos) 8)))")
    ("W28_riff_size_over_avail" "wav_validate_bad_args_and_header_universal"
      "(and (>= rsize 4) (<= rsize (- (- end pos) 8)))" "(and (>= rsize 4) (<= rsize (- (- end pos) 7)))")
    ("W29_riff_fail_err_neg3" "wav_validate_bad_args_and_header_universal"
      "((not (wav-has-riff-wave? buf pos end)) (meta-fail meta -2))" "((not (wav-has-riff-wave? buf pos end)) (meta-fail meta -3))")
    ("W30_finish_allow_missing_data" "wav_finish_scan_missing_and_trailing_universal"
      "((or (<= fmt-tag 0) (< data-off 0)) (meta-fail meta -4))" "((<= fmt-tag 0) (meta-fail meta -4))")
    ("W31_finish_missing_err_neg3" "wav_finish_scan_missing_and_trailing_universal"
      "((or (<= fmt-tag 0) (< data-off 0)) (meta-fail meta -4))" "((or (<= fmt-tag 0) (< data-off 0)) (meta-fail meta -3))")
    ("W32_finish_allow_trailing_default" "wav_finish_scan_missing_and_trailing_universal"
      "((and (< riff-end end) (not (flag-set? flags 1))) (meta-fail meta -12))" "(nil (meta-fail meta -12))")
    ("W33_finish_trailing_err_neg3" "wav_finish_scan_missing_and_trailing_universal"
      "((and (< riff-end end) (not (flag-set? flags 1))) (meta-fail meta -12))"
      "((and (< riff-end end) (not (flag-set? flags 1))) (meta-fail meta -3))")
    ("W34_finish_rc_end_not_riff_end" "wav_finish_scan_missing_and_trailing_universal"
      "(t (meta-write meta riff-end fmt-tag ch rate bits align data-off data-size nframes riff-end))"
      "(t (meta-write meta end fmt-tag ch rate bits align data-off data-size nframes riff-end))")
    ("W35_chunk_hdr_len_9" "wav_chunk_framing_truncation_and_pad_universal"
      "(if (< (- riff-end cur) 8)\n      -3" "(if (< (- riff-end cur) 9)\n      -3")
    ("W36_chunk_hdr_err_neg4" "wav_chunk_framing_truncation_and_pad_universal"
      "(if (< (- riff-end cur) 8)\n      -3" "(if (< (- riff-end cur) 8)\n      -4")
    ("W37_chunk_payload_over_avail" "wav_chunk_framing_truncation_and_pad_universal"
      "(if (> ck-size avail)\n          -3" "(if (> ck-size (+ avail 1))\n          -3")
    ("W38_chunk_odd_mid_drop_pad" "wav_chunk_framing_truncation_and_pad_universal"
      "((< payload-end riff-end) (+ payload-end 1))" "((< payload-end riff-end) payload-end)")
    ("W39_chunk_odd_eof_allow_default" "wav_chunk_framing_truncation_and_pad_universal"
      "((flag-set? flags 2) payload-end)" "((flag-set? 2 2) payload-end)")
    ("W40_chunk_odd_eof_err_neg4" "wav_chunk_framing_truncation_and_pad_universal"
      "((flag-set? flags 2) payload-end)\n              (t -3)" "((flag-set? flags 2) payload-end)\n              (t -4)")
    ("W41_chunk_storm_off_by_one" "wav_chunk_storm_dos_cap_universal"
      "((>= chunks max-chunks) (meta-fail meta -11))" "((> chunks max-chunks) (meta-fail meta -11))")
    ("W42_chunk_storm_err_neg8" "wav_chunk_storm_dos_cap_universal"
      "((>= chunks max-chunks) (meta-fail meta -11))" "((>= chunks max-chunks) (meta-fail meta -8))")
    ("W43_fmt_allow_duplicate" "wav_fmt_data_ordering_universal"
      "(if (or (> fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -4)" "(if nil\n                  (meta-fail meta -4)")
    ("W44_fmt_dup_err_neg5" "wav_fmt_data_ordering_universal"
      "(if (or (> fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -4)"
      "(if (or (> fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -5)")
    ("W45_data_allow_before_fmt" "wav_fmt_data_ordering_universal"
      "(if (or (<= fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -4)"
      "(if (>= data-off 0)\n                  (meta-fail meta -4)")
    ("W46_data_allow_duplicate" "wav_fmt_data_ordering_universal"
      "(if (or (<= fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -4)"
      "(if (<= fmt-tag 0)\n                  (meta-fail meta -4)")
    ("W47_data_order_err_neg7" "wav_fmt_data_ordering_universal"
      "(if (or (<= fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -4)"
      "(if (or (<= fmt-tag 0) (>= data-off 0))\n                  (meta-fail meta -7)")
    ("W48_bits_pcm_drop_8" "wav_bits_valid_and_extensible_guid_universal"
      "(1 (or (= bits 8) (= bits 16) (= bits 24) (= bits 32)))" "(1 (or (= bits 16) (= bits 24) (= bits 32)))")
    ("W49_bits_pcm_drop_24" "wav_bits_valid_and_extensible_guid_universal"
      "(1 (or (= bits 8) (= bits 16) (= bits 24) (= bits 32)))" "(1 (or (= bits 8) (= bits 16) (= bits 32)))")
    ("W50_bits_pcm_allow_64" "wav_bits_valid_and_extensible_guid_universal"
      "(1 (or (= bits 8) (= bits 16) (= bits 24) (= bits 32)))" "(1 (or (= bits 8) (= bits 16) (= bits 24) (= bits 32) (= bits 64)))")
    ("W51_bits_float_allow_16" "wav_bits_valid_and_extensible_guid_universal"
      "(3 (or (= bits 32) (= bits 64)))" "(3 (or (= bits 16) (= bits 32) (= bits 64)))")
    ("W52_bits_float_drop_64" "wav_bits_valid_and_extensible_guid_universal" "(3 (or (= bits 32) (= bits 64)))" "(3 (= bits 32))")
    ("W53_guid_w1_corrupt" "wav_bits_valid_and_extensible_guid_universal" "(= w1 1048576)" "(= w1 1048577)")
    ("W54_guid_w2_corrupt" "wav_bits_valid_and_extensible_guid_universal" "(= w2 2852126848)" "(= w2 2852126849)")
    ("W55_guid_w3_corrupt" "wav_bits_valid_and_extensible_guid_universal" "(= w3 1905997824)" "(= w3 1905997825)")
    ("W56_guid_float_ret_1" "wav_bits_valid_and_extensible_guid_universal" "((= w0 3) 3)" "((= w0 3) 1)")
    ("W57_fmt_pcm18_ignore_cbsize" "wav_fmt_format_tags_pcm_float_universal"
      "(or (= clen 16) (and (= clen 18) (= (get-le16 buf (+ off 16)) 0)))" "(or (= clen 16) (= clen 18))")
    ("W58_fmt_pcm_reject_18" "wav_fmt_format_tags_pcm_float_universal"
      "(or (= clen 16) (and (= clen 18) (= (get-le16 buf (+ off 16)) 0)))" "(= clen 16)")
    ("W59_fmt_reject_ieee_float_tag" "wav_fmt_format_tags_pcm_float_universal" "((or (= tag 1) (= tag 3))" "((= tag 1)")
    ("W60_fmt_short_err_neg6" "wav_fmt_format_tags_pcm_float_universal" "(if (< clen 16)\n      -5" "(if (< clen 16)\n      -6")
    ("W61_fmt_bad_tag_err_neg6" "wav_fmt_format_tags_pcm_float_universal"
      "(if (not (check-fmt-format buf off clen flags tag bits))\n          -5"
      "(if (not (check-fmt-format buf off clen flags tag bits))\n          -6")
    ("W62_ext_ignore_forbid_flag16" "wav_fmt_extensible_rules_universal"
      "(and (not (flag-set? flags 16))\n            (= clen 40)" "(and t\n            (= clen 40)")
    ("W63_ext_allow_clen_over_40" "wav_fmt_extensible_rules_universal"
      "(and (not (flag-set? flags 16))\n            (= clen 40)" "(and (not (flag-set? flags 16))\n            (>= clen 40)")
    ("W64_ext_allow_cbsize_over_22" "wav_fmt_extensible_rules_universal"
      "(= (get-le16 buf (+ off 16)) 22)" "(>= (get-le16 buf (+ off 16)) 22)")
    ("W65_ext_allow_vbits_0" "wav_fmt_extensible_rules_universal" "(>= vbits 1)" "(>= vbits 0)")
    ("W66_ext_allow_vbits_over_bits" "wav_fmt_extensible_rules_universal" "(<= vbits bits)" "(<= vbits (+ bits 1))")
    ("W67_cve_allow_ch_0" "wav_fmt_cve_consistency_universal"
      "(if (or (< ch 1) (> ch max-channels)" "(if (or (< ch 0) (> ch max-channels)")
    ("W68_cve_ch_over_max" "wav_fmt_cve_consistency_universal"
      "(if (or (< ch 1) (> ch max-channels)" "(if (or (< ch 1) (> ch (+ max-channels 1))")
    ("W69_cve_allow_rate_0" "wav_fmt_cve_consistency_universal" "(< rate 1) (> rate max-rate)" "(< rate 0) (> rate max-rate)")
    ("W70_cve_rate_over_max" "wav_fmt_cve_consistency_universal"
      "(< rate 1) (> rate max-rate)" "(< rate 1) (> rate (+ max-rate 1))")
    ("W71_cve_drop_align_check" "wav_fmt_cve_consistency_universal" "(not (= align exp-align))" "nil")
    ("W72_cve_drop_avg_check" "wav_fmt_cve_consistency_universal" "(not (= avg exp-avg))" "nil")
    ("W73_cve_err_neg5" "wav_fmt_cve_consistency_universal" "-6\n              0))))))" "-5\n              0))))))")
    ("W74_parse_fmt_rc_drop_off" "wav_fmt_cve_consistency_universal" "(meta-write meta (+ off clen)" "(meta-write meta clen")
    ("W75_data_allow_empty_default" "wav_data_alignment_and_bomb_caps_universal"
      "((and (= ck-size 0) (not (flag-set? flags 4))) -7)" "((and (= ck-size -1) (not (flag-set? flags 4))) -7)")
    ("W76_data_drop_align_mod" "wav_data_alignment_and_bomb_caps_universal"
      "((or (<= block-align 0) (not (= (mod-pos ck-size block-align) 0))) -7)"
      "((or (<= block-align 0) (not (= (mod-pos ck-size 1) 0))) -7)")
    ("W77_data_empty_err_neg8" "wav_data_alignment_and_bomb_caps_universal"
      "((and (= ck-size 0) (not (flag-set? flags 4))) -7)" "((and (= ck-size 0) (not (flag-set? flags 4))) -8)")
    ("W78_data_max_bytes_off_by_one" "wav_data_alignment_and_bomb_caps_universal"
      "(if (or (> ck-size max-data-bytes) (> nframes max-frames)) -8 nframes)"
      "(if (or (> ck-size (+ max-data-bytes 1)) (> nframes max-frames)) -8 nframes)")
    ("W79_data_max_frames_off_by_one" "wav_data_alignment_and_bomb_caps_universal"
      "(if (or (> ck-size max-data-bytes) (> nframes max-frames)) -8 nframes)"
      "(if (or (> ck-size max-data-bytes) (> nframes (+ max-frames 1))) -8 nframes)")
    ("W80_data_bomb_err_neg7" "wav_data_alignment_and_bomb_caps_universal"
      "(if (or (> ck-size max-data-bytes) (> nframes max-frames)) -8 nframes)"
      "(if (or (> ck-size max-data-bytes) (> nframes max-frames)) -7 nframes)")
    ("W81_aux_strict_err_neg4" "wav_unknown_aux_chunk_strict_vs_skip_universal"
      "((flag-set? flags 8) (meta-fail meta -9))" "((flag-set? flags 8) (meta-fail meta -4))")
    ("W82_aux_skip_drop_chunk_inc" "wav_unknown_aux_chunk_strict_vs_skip_universal"
      "nchunks fmt-tag ch rate bits align data-off data-size nframes\n                                  meta (- rem 1)"
      "chunks fmt-tag ch rate bits align data-off data-size nframes\n                                  meta (- rem 1)")
    ("W83_val_riff_end_off_by_one" "wav_validate_into_error_hygiene_universal"
      "(let ((riff-end (+ (+ pos 8) (get-le32 buf (+ pos 4)))))" "(let ((riff-end (+ (+ pos 7) (get-le32 buf (+ pos 4)))))")
    ("W84_valid_p_allow_neg1" "wav_valid_iff_rc_nonneg_universal"
      "(> (wav-validate buf pos end flags max-channels max-rate max-frames\n                     max-data-bytes max-chunks)\n       0)"
      "(> (wav-validate buf pos end flags max-channels max-rate max-frames\n                     max-data-bytes max-chunks)\n       -2)")
    ("W85_enc_size_allow_ch_0" "wav_encode_pcm16_size_and_check_universal"
      "(if (or (< channels 1) (> channels 64) (< num-frames 0))" "(if (or (< channels 0) (> channels 64) (< num-frames 0))")
    ("W86_enc_size_allow_ch_65" "wav_encode_pcm16_size_and_check_universal"
      "(if (or (< channels 1) (> channels 64) (< num-frames 0))" "(if (or (< channels 1) (> channels 65) (< num-frames 0))")
    ("W87_enc_size_allow_nf_neg1" "wav_encode_pcm16_size_and_check_universal"
      "(if (or (< channels 1) (> channels 64) (< num-frames 0))" "(if (or (< channels 1) (> channels 64) (< num-frames -1))")
    ("W88_enc_size_u32_ovf_plus1" "wav_encode_pcm16_size_and_check_universal"
      "(div-pos 4294967259 block-align)" "(div-pos 4294967260 block-align)")
    ("W89_enc_chk_allow_rate_0" "wav_encode_pcm16_size_and_check_universal"
      "((or (< total 0) (< sample-rate 1) (> sample-rate 768000)" "((or (< total 0) (< sample-rate 0) (> sample-rate 768000)")
    ("W90_enc_chk_allow_rate_768001" "wav_encode_pcm16_size_and_check_universal"
      "((or (< total 0) (< sample-rate 1) (> sample-rate 768000)" "((or (< total 0) (< sample-rate 1) (> sample-rate 768001)")
    ("W91_enc_chk_src_short_1" "wav_encode_pcm16_size_and_check_universal"
      "((> (- total 44) (- src-len src-off)) -1)" "((> (- total 44) (+ (- src-len src-off) 1)) -1)")
    ("W92_enc_chk_dst_short_1" "wav_encode_pcm16_size_and_check_universal"
      "((> total (- dst-len dst-off)) -10)" "((> total (+ (- dst-len dst-off) 1)) -10)")
    ("W93_enc_into_touch_dst_on_err" "wav_encode_pcm16_error_leaves_dst_untouched_universal"
      "(if (< total 44)\n        dst" "(if (< total 44)\n        (put-u8 dst dst-off 0)")
    ("W94_err_msg_neg1_empty" "wav_err_msg_nonempty_universal" "(-1 \"wav: bad bounds/flags/caps/args\")" "(-1 \"\")")
    ("W95_enc_hdr_riff_size_35" "witness_encode_pcm16_roundtrip" "(+ 36 data-bytes)" "(+ 35 data-bytes)")
    ("W96_enc_hdr_bits_8" "witness_encode_pcm16_roundtrip"
      "(put-le16 (put-le16 d3 (+ p 32) block-align) (+ p 34) 16)" "(put-le16 (put-le16 d3 (+ p 32) block-align) (+ p 34) 8)")
    ("W97_enc_hdr_data_bytes_plus1" "witness_encode_pcm16_roundtrip"
      "(put-le32 (put-le32 d4 (+ p 36) 1635017060) (+ p 40) data-bytes)"
      "(put-le32 (put-le32 d4 (+ p 36) 1635017060) (+ p 40) (+ data-bytes 1))")
    ("W98_bits_float_drop_32" "witness_ieee_float32_accepted" "(3 (or (= bits 32) (= bits 64)))" "(3 (= bits 64))")
    ("W99_guid_pcm_drop" "witness_extensible_pcm_guid_accepted" "((= w0 1) 1)" "((= w0 1) 0)")
    ("W100_chunk_drop_odd_pad_flag" "witness_odd_junk_pad_accepted" "(pad (fxand ck-size 1))" "(pad 0)"))))
