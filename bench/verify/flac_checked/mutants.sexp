(suite
  (name "flac_checked")
  (source "lib/checked_media_mods/flac_checked.aln")
  (roots-file "bench/verify/flac_checked/flac_roots.txt")
  (roots-module "FlacCheckedExtracted")
  (extracted-mod "FlacCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/flac_checked/FlacCheckedProof.lean")
  (mutants (
    ("FL01_flags_allow_neg2" "flac_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31)" "(and (>= flags -2) (<= flags 31)")
    ("FL02_flags_allow_32" "flac_flags_and_bounds_exact_universal"
      "(and (>= flags 0) (<= flags 31)" "(and (>= flags 0) (<= flags 32)")
    ("FL03_flags_allow_both_1_and_2" "flac_flags_and_bounds_exact_universal"
      "(not (and (flag-set? flags 1) (flag-set? flags 2)))" "t")
    ("FL04_check_bounds_pos_neg1" "flac_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("FL05_check_bounds_end_over_n" "flac_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos 0) (<= pos end) (<= end (+ n 1)))")
    ("FL06_check_span_pos_neg1" "flac_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))" "(and (>= n 0) (>= pos -1) (<= pos n) (>= k 0) (<= k (- n pos)))")
    ("FL07_check_span_k_over" "flac_flags_and_bounds_exact_universal"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (- n pos)))"
      "(and (>= n 0) (>= pos 0) (<= pos n) (>= k 0) (<= k (+ (- n pos) 1)))")
    ("FL08_meta_new_len_9" "flac_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("FL09_meta_new_init_0" "flac_meta_undersized_and_reuse_hygiene_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("FL10_meta_rc_short_ret_0" "flac_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("FL11_meta_rc_short_thresh_9" "flac_meta_undersized_and_reuse_hygiene_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("FL12_meta_fail_short_skip_slot0" "flac_meta_undersized_and_reuse_hygiene_universal"
      "(if (< mlen 10)\n        (clear-short-meta meta 0 mlen mlen)\n        (meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1))"
      "(if (< mlen 10)\n        (clear-short-meta meta 1 mlen mlen)\n        (meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1))")
    ("FL13_meta_fail_short_skip_last" "flac_meta_undersized_and_reuse_hygiene_universal"
      "(if (< mlen 10)\n        (clear-short-meta meta 0 mlen mlen)\n        (meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1))"
      "(if (< mlen 10)\n        (clear-short-meta meta 0 (- mlen 1) mlen)\n        (meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1))")
    ("FL14_magic_min_len_3" "flac_magic_and_truncation_universal" "(>= (- end pos) 4)" "(>= (- end pos) 3)")
    ("FL15_magic_byte0_corrupt" "flac_magic_and_truncation_universal" "(= (get-u8 buf pos) 102)" "(= (get-u8 buf pos) 103)")
    ("FL16_magic_byte1_corrupt" "flac_magic_and_truncation_universal"
      "(= (get-u8 buf (+ pos 1)) 76)" "(= (get-u8 buf (+ pos 1)) 77)")
    ("FL17_magic_byte2_corrupt" "flac_magic_and_truncation_universal"
      "(= (get-u8 buf (+ pos 2)) 97)" "(= (get-u8 buf (+ pos 2)) 98)")
    ("FL18_magic_byte3_corrupt" "flac_magic_and_truncation_universal"
      "(= (get-u8 buf (+ pos 3)) 67)" "(= (get-u8 buf (+ pos 3)) 68)")
    ("FL19_streaminfo_trunc_lt41" "flac_magic_and_truncation_universal"
      "((or (< (- end pos) 42) (not (flac-has-magic? buf pos end)))" "((or (< (- end pos) 41) (not (flac-has-magic? buf pos end)))")
    ("FL20_first_blk_allow_ty1" "flac_streaminfo_mandatory_and_duplicate_universal"
      "(if (or (not (= ty 0)) (not (= blen 34)))" "(if (or (not (or (= ty 0) (= ty 1))) (not (= blen 34)))")
    ("FL21_first_blk_allow_len33" "flac_streaminfo_mandatory_and_duplicate_universal"
      "(if (or (not (= ty 0)) (not (= blen 34)))" "(if (or (not (= ty 0)) (not (or (= blen 34) (= blen 33))))")
    ("FL22_first_blk_err_neg2" "flac_streaminfo_mandatory_and_duplicate_universal"
      "(if (or (not (= ty 0)) (not (= blen 34)))\n           (meta-fail meta -3)"
      "(if (or (not (= ty 0)) (not (= blen 34)))\n           (meta-fail meta -2)")
    ("FL23_dup_streaminfo_allow" "flac_streaminfo_mandatory_and_duplicate_universal" "((= ty 0) -3)" "((= ty 0) 0)")
    ("FL24_si_minb_allow_15" "flac_streaminfo_bounds_universal" "(< minb 16)" "(< minb 15)")
    ("FL25_si_maxb_lt_minb_allow" "flac_streaminfo_bounds_universal" "(< minb 16) (< maxb minb)" "(< minb 16) nil")
    ("FL26_si_maxb_cap_off_by_one" "flac_streaminfo_bounds_universal" "(> maxb max-block-size)" "(> maxb (+ max-block-size 1))")
    ("FL27_si_minf_gt_maxf_allow" "flac_streaminfo_bounds_universal" "(and (> maxf 0) (> minf maxf))" "nil")
    ("FL28_si_rate_zero_allow" "flac_streaminfo_bounds_universal"
      "(= rate 0) (> rate max-sample-rate)" "nil (> rate max-sample-rate)")
    ("FL29_si_rate_cap_off_by_one" "flac_streaminfo_bounds_universal" "(> rate max-sample-rate)" "(> rate (+ max-sample-rate 1))")
    ("FL30_si_ch_cap_off_by_one" "flac_streaminfo_bounds_universal" "(> ch max-channels)" "(> ch (+ max-channels 1))")
    ("FL31_si_bps_allow_3" "flac_streaminfo_bounds_universal" "(< bps 4) (> bps 32)" "(< bps 3) (> bps 32)")
    ("FL32_si_total_cap_off_by_one" "flac_streaminfo_bounds_universal" "(> total max-samples)" "(> total (+ max-samples 1))")
    ("FL33_si_bounds_err_neg3" "flac_streaminfo_bounds_universal" "(meta-fail meta -4)" "(meta-fail meta -3)")
    ("FL34_meta_ty127_allow" "flac_meta_block_framing_and_dos_universal" "((= ty 127) -5)" "((= ty 127) 0)")
    ("FL35_meta_reserved_allow_default" "flac_meta_block_framing_and_dos_universal"
      "((flag-set? flags 16) 0)\n      (t -5)" "((flag-set? flags 16) 0)\n      (t 0)")
    ("FL36_flags_seen_xor_bug" "flac_meta_block_framing_and_dos_universal"
      "(nseen (fxor seen (block-seen-bit ty)))" "(nseen (fxxor seen (block-seen-bit ty)))")
    ("FL37_meta_storm_cap_off_by_one" "flac_meta_block_framing_and_dos_universal"
      "((>= count max-blocks) (meta-fail meta -6))" "((> count max-blocks) (meta-fail meta -6))")
    ("FL38_meta_storm_err_neg5" "flac_meta_block_framing_and_dos_universal"
      "((>= count max-blocks) (meta-fail meta -6))" "((>= count max-blocks) (meta-fail meta -5))")
    ("FL39_meta_body_trunc_err_neg6" "flac_meta_block_framing_and_dos_universal"
      "(if (> blen (- end body))\n           (meta-fail meta -5)" "(if (> blen (- end body))\n           (meta-fail meta -6)")
    ("FL40_dup_seektable_allow" "flac_seektable_validation_universal"
      "((= ty 3) (if (flag-set? seen 8) -7 (check-seektable buf body blen)))" "((= ty 3) (check-seektable buf body blen))")
    ("FL41_seektable_zero_fs_allow" "flac_seektable_validation_universal" "(= (get-be16 buf (+ cur 16)) 0)" "nil")
    ("FL42_seektable_after_ph_allow" "flac_seektable_validation_universal" "(not (= seen-ph 0))" "nil")
    ("FL43_seektable_nonmono_allow" "flac_seektable_validation_universal"
      "(and (>= prev-cur 0) (not (be-gt-loop buf cur prev-cur 8)))" "nil")
    ("FL44_vorbis_forbid_flag_ignore" "flac_vorbis_comment_validation_universal"
      "(or (flag-set? flags 4) (< blen 8)" "(or nil (< blen 8)")
    ("FL45_vorbis_trailing_allow" "flac_vorbis_comment_validation_universal"
      "((= count 0) (if (= cur blk-end) 0 -8))" "((= count 0) 0)")
    ("FL46_vorbis_vlen_err_neg7" "flac_vorbis_comment_validation_universal"
      "((or (flag-set? flags 4) (< blen 8) (> vlen (- blk-end p1)) (< (- blk-end q) 4)) -8)"
      "((or (flag-set? flags 4) (< blen 8) (> vlen (- blk-end p1)) (< (- blk-end q) 4)) -7)")
    ("FL47_vorbis_max_comments_off_by_one" "flac_vorbis_comment_validation_universal"
      "(> cnt max-comments)" "(> cnt (+ max-comments 1))")
    ("FL48_dup_vorbis_allow" "flac_vorbis_comment_validation_universal"
      "((= ty 4) (if (flag-set? seen 16) -8 (check-vorbis buf body blen flags max-comments)))"
      "((= ty 4) (check-vorbis buf body blen flags max-comments))")
    ("FL49_vorbis_entry_trunc_err_neg7" "flac_vorbis_comment_validation_universal"
      "(if (> clen (- blk-end next))\n           -8" "(if (> clen (- blk-end next))\n           -7")
    ("FL50_pic_forbid_flag_ignore" "flac_picture_validation_universal" "(or (flag-set? flags 8) (< blen 32)" "(or (flag-set? 0 8) (< blen 32)")
    ("FL51_pic_ptype_allow_21" "flac_picture_validation_universal" "(> ptype 20)" "(> ptype 21)")
    ("FL52_pic_first_cond_err_neg8" "flac_picture_validation_universal"
      "((or (flag-set? flags 8) (< blen 32) (> ptype 20) (> mlen (- blk-end p1)) (< (- blk-end p2) 4)) -9)"
      "((or (flag-set? flags 8) (< blen 32) (> ptype 20) (> mlen (- blk-end p1)) (< (- blk-end p2) 4)) -8)")
    ("FL53_pic_dlen_err_neg8" "flac_picture_validation_universal"
      "(if (or (> dlen (- blk-end p3)) (< (- blk-end p4) 20))\n             -9"
      "(if (or (> dlen (- blk-end p3)) (< (- blk-end p4) 20))\n             -8")
    ("FL54_pic_max_bytes_off_by_one" "flac_picture_validation_universal"
      "(> datalen max-pic-bytes)" "(> datalen (+ max-pic-bytes 1))")
    ("FL55_pic_trailing_allow" "flac_picture_validation_universal"
      "(not (= datalen (- blk-end (+ p4 20))))" "(> datalen (- blk-end (+ p4 20)))")
    ("FL56_pic_datalen_err_neg8" "flac_picture_validation_universal"
      "(if (or (> datalen max-pic-bytes) (not (= datalen (- blk-end (+ p4 20))))) -9 0)"
      "(if (or (> datalen max-pic-bytes) (not (= datalen (- blk-end (+ p4 20))))) -8 0)")
    ("FL57_app_err_neg10" "flac_cuesheet_application_and_metadata_only_universal"
      "((= ty 2) (if (< blen 4) -11 0))" "((= ty 2) (if (< blen 4) -10 0))")
    ("FL58_app_len_lt3" "flac_cuesheet_application_and_metadata_only_universal"
      "((= ty 2) (if (< blen 4) -11 0))" "((= ty 2) (if (< blen 3) -11 0))")
    ("FL59_cuesheet_len_err_neg10" "flac_cuesheet_application_and_metadata_only_universal"
      "(if (< blen 396)\n      -11" "(if (< blen 396)\n      -10")
    ("FL60_cuesheet_zero_tracks_allow" "flac_cuesheet_application_and_metadata_only_universal"
      "(if (< ntracks 1) -11" "(if (< ntracks 0) -11")
    ("FL61_cuesheet_idx_over_err_neg10" "flac_cuesheet_application_and_metadata_only_universal"
      "(if (> idx-bytes (- blk-end after-trk))\n           -11" "(if (> idx-bytes (- blk-end after-trk))\n           -10")
    ("FL62_frame_num_nonzero_allow" "flac_utf8_coded_num_validation_universal" "(not (= b4 0))" "nil")
    ("FL63_frame_rt12_zero_allow" "flac_utf8_coded_num_validation_universal"
      "((and (= rt-code 12) (= (get-u8 buf (+ q0 nb)) 0)) -10)" "(nil -10)")
    ("FL64_frame_rt13_14_zero_allow" "flac_utf8_coded_num_validation_universal"
      "((and (or (= rt-code 13) (= rt-code 14)) (= (get-be16 buf (+ q0 nb)) 0)) -10)" "(nil -10)")
    ("FL65_padding_nonzero_allow" "flac_meta_block_framing_and_dos_universal"
      "((all-zero-loop buf body blen) 0)\n         (t -5)" "((all-zero-loop buf body blen) 0)\n         (t 0)")
    ("FL66_frame_min_len_err_neg9" "flac_first_frame_hdr_sync_and_crc8_universal"
      "(if (< (- end p) 6)\n      -10" "(if (< (- end p) 6)\n      -9")
    ("FL67_frame_sync_b0_254" "flac_first_frame_hdr_sync_and_crc8_universal" "(not (= b0 255))" "(not (or (= b0 255) (= b0 254)))")
    ("FL68_frame_sync_b1_mask_252" "flac_first_frame_hdr_sync_and_crc8_universal"
      "(not (= (fxand b1 254) 248))" "(not (= (fxand b1 252) 248))")
    ("FL69_frame_bs_code_0_allow" "flac_first_frame_hdr_sync_and_crc8_universal" "(= bs-code 0)" "nil")
    ("FL70_frame_rt_code_15_allow" "flac_first_frame_hdr_sync_and_crc8_universal" "(= rt-code 15)" "nil")
    ("FL71_frame_ch_code_11_allow" "flac_first_frame_hdr_sync_and_crc8_universal" "(>= ch-code 11)" "(>= ch-code 12)")
    ("FL72_frame_bp_code_3_allow" "flac_first_frame_hdr_sync_and_crc8_universal" "(= bp-code 3)" "nil")
    ("FL73_frame_bp_code_7_reject" "flac_first_frame_hdr_sync_and_crc8_universal"
      "(= bp-code 3) (not (= res-bit 0))" "(= bp-code 3) (= bp-code 7) (not (= res-bit 0))")
    ("FL74_frame_res_bit_allow" "flac_first_frame_hdr_sync_and_crc8_universal" "(not (= res-bit 0))" "nil")
    ("FL75_frame_nch_mismatch_allow" "flac_first_frame_hdr_sync_and_crc8_universal" "(not (= nch si-ch))" "nil")
    ("FL76_frame_bs_gt_si_max_allow" "flac_first_frame_hdr_sync_and_crc8_universal"
      "((> (frame-block-size buf bs-code q0) si-max-bs) -10)" "(nil -10)")
    ("FL77_frame_crc8_mismatch_allow" "flac_first_frame_hdr_sync_and_crc8_universal"
      "((not (= (crc8-loop buf p crcp 0 (- crcp p)) (get-u8 buf crcp))) -10)" "(nil -10)")
    ("FL78_crc8_oob_ret_0" "flac_crc8_step_and_range_universal"
      "(def flac-crc8 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (cond\n      ((< clen 0) -1)\n      ((not (check-span (u8-vec-len buf) pos clen)) -1)"
      "(def flac-crc8 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (cond\n      ((< clen 0) -1)\n      ((not (check-span (u8-vec-len buf) pos clen)) 0)")
    ("FL79_crc8_init_1" "flac_crc8_step_and_range_universal"
      "(crc8-loop buf pos (+ pos clen) 0 clen)" "(crc8-loop buf pos (+ pos clen) 1 clen)")
    ("FL80_crc16_oob_ret_0" "flac_crc16_step_and_range_universal"
      "(def flac-crc16 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (cond\n      ((< clen 0) -1)\n      ((not (check-span (u8-vec-len buf) pos clen)) -1)"
      "(def flac-crc16 ((buf &u8-vec) (pos i64) (clen i64)) -> i64\n    (cond\n      ((< clen 0) -1)\n      ((not (check-span (u8-vec-len buf) pos clen)) 0)")
    ("FL81_crc16_init_1" "flac_crc16_step_and_range_universal"
      "(crc16-loop buf pos (+ pos clen) 0 clen)" "(crc16-loop buf pos (+ pos clen) 1 clen)")
    ("FL82_val_max_meta_0_allow" "flac_validate_into_bad_args_and_flags_universal" "(< max-meta-blocks 1)" "(< max-meta-blocks 0)")
    ("FL83_val_max_comments_neg1_allow" "flac_validate_into_bad_args_and_flags_universal"
      "(< max-comments 0)" "(< max-comments -1)")
    ("FL84_val_max_pic_neg1_allow" "flac_validate_into_bad_args_and_flags_universal"
      "(< max-picture-bytes 0)" "(< max-picture-bytes -1)")
    ("FL85_val_meta_only_le_end" "witness_metadata_only_stream_accepted"
      "((and (flag-set? flags 2) (< audio-off end)) (meta-fail m1 -11))"
      "((and (flag-set? flags 2) (<= audio-off end)) (meta-fail m1 -11))")
    ("FL86_valid_p_allow_neg1" "flac_valid_iff_rc_pos_universal"
      "(>= (flac-validate buf pos end flags max-meta-blocks max-sample-rate max-channels\n                       max-block-size max-samples max-comments max-picture-bytes)\n        0)"
      "(>= (flac-validate buf pos end flags max-meta-blocks max-sample-rate max-channels\n                       max-block-size max-samples max-comments max-picture-bytes)\n        -1)")
    ("FL87_enc_size_rate_0_allow" "flac_encode_silent_size_and_check_universal"
      "(< sample-rate 1) (> sample-rate 1048575)" "(< sample-rate 0) (> sample-rate 1048575)")
    ("FL88_enc_size_ch_9_allow" "flac_encode_silent_size_and_check_universal"
      "(< channels 1) (> channels 8)" "(< channels 1) (> channels 9)")
    ("FL89_enc_size_bps_3_allow" "flac_encode_silent_size_and_check_universal"
      "(< bits-per-sample 4) (> bits-per-sample 32)" "(< bits-per-sample 3) (> bits-per-sample 32)")
    ("FL90_enc_size_base_51" "flac_encode_silent_size_and_check_universal"
      "(+ 52 (/ (+ (* channels (+ 8 bits-per-sample)) 7) 8))" "(+ 51 (/ (+ (* channels (+ 8 bits-per-sample)) 7) 8))")
    ("FL91_enc_check_wp_neg1" "flac_encode_silent_size_and_check_universal"
      "((or (< sz 0) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)" "((or (< sz 0) (< dst-len 0) (< wp -1) (> wp dst-len)) -1)")
    ("FL92_enc_check_undersized_err_neg1" "flac_encode_silent_size_and_check_universal"
      "((< (- dst-len wp) sz) -12)" "((< (- dst-len wp) sz) -1)")
    ("FL93_enc_into_touch_dst_on_err" "flac_encode_silent_error_leaves_dst_untouched_universal"
      "(if (< (flac-encode-silent-check sample-rate channels bits-per-sample block-size (u8-vec-len dst) wp) 0)\n      dst"
      "(if (< (flac-encode-silent-check sample-rate channels bits-per-sample block-size (u8-vec-len dst) wp) 0)\n      (put-u8 dst 0 0)")
    ("FL94_si_meta_slot4_zero" "witness_encode_silent_roundtrip"
      "(meta-write meta (+ pos 42) rate ch bps total minb maxb 1 (+ pos 42) 1)"
      "(meta-write meta (+ pos 42) rate ch bps 0 minb maxb 1 (+ pos 42) 1)")
    ("FL95_si_meta_slot5_zero" "witness_encode_silent_roundtrip"
      "(meta-write meta (+ pos 42) rate ch bps total minb maxb 1 (+ pos 42) 1)"
      "(meta-write meta (+ pos 42) rate ch bps total 0 maxb 1 (+ pos 42) 1)")
    ("FL96_walk_meta_count_skip" "witness_full_metadata_chain_and_frame_accepted" "(ncount (+ count 1))" "(ncount count)")
    ("FL97_val_frame_seen_bit_skip" "witness_full_metadata_chain_and_frame_accepted"
      "(put-i64 (put-i64 m1 0 fend) 9 (fxor seen 256))" "(put-i64 (put-i64 m1 0 fend) 9 seen)")
    ("FL98_val_require_frame_ignore" "witness_metadata_only_stream_accepted"
      "((and (flag-set? flags 1) (= audio-off end)) (meta-fail m1 -10))" "((and nil (= audio-off end)) (meta-fail m1 -10))")
    ("FL99_crc8_poly_m0_corrupt" "witness_rfc9639_crc8_crc16_check_vectors"
      "(m0 (fxand (fx- 0 (fxand x 1)) 7))" "(m0 (fxand (fx- 0 (fxand x 1)) 6))")
    ("FL100_crc16_poly_m0_corrupt" "witness_rfc9639_crc8_crc16_check_vectors"
      "(m0 (fxand (fx- 0 (fxand x 1)) 32773))" "(m0 (fxand (fx- 0 (fxand x 1)) 32772))")
    ("FL101_metadata_only_rc_zero" "flac_validate_into_error_hygiene_universal"
      "((= audio-off end) m1)" "((= audio-off end) (put-i64 m1 0 0))"))))
