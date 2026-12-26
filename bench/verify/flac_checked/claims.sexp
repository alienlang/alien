;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  ;; Lemmas that definitions or statements use, so their proofs are checked even when proofs are skipped.
  (keep "dirtyMeta_exists" "frame_crcp_ge" "sparseBuf_exists")
  (cases
    ("FL01_flags_allow_neg2" "(h [] (-2) 0 0 0 0 0 0).1")
    ("FL02_flags_allow_32" "(h [] 32 0 0 0 0 0 0).1")
    ("FL03_flags_allow_both_1_and_2" "(h [] 19 0 0 0 0 0 0).1")
    ("FL04_check_bounds_pos_neg1" "(h [] 0 0 (-1) 0 0 0 0).2.1")
    ("FL05_check_bounds_end_over_n" "(h [] 0 15 0 16 0 0 0).2.1")
    ("FL06_check_span_pos_neg1" "(h [] 0 0 (-1) 0 0 0 0).2.2.1")
    ("FL07_check_span_k_over" "(h [] 0 0 0 0 1 0 0).2.2.1")
    ("FL08_meta_new_len_9" "(h [] 0 0 0 0 0 0 0 0 0 0 0).1")
    ("FL09_meta_new_init_0" "(h [] 0 0 0 0 0 0 0 0 0 0 0).2.1")
    ("FL10_meta_rc_short_ret_0" "((h [] 0 0 0 0 0 0 0 0 0 0 0).2.2.1!).1")
    ("FL11_meta_rc_short_thresh_9" "((h [0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 0 0 0).2.2.1!).1")
    ("FL12_meta_fail_short_skip_slot0" "((h [0] 0 0 0 0 0 0 0 0 0 0 0).2.2.1!).2.2.2.1 0")
    ("FL13_meta_fail_short_skip_last" "((h [0] 0 0 0 0 0 0 0 0 0 0 0).2.2.1!).2.2.2.1 0")
    ("FL14_magic_min_len_3" "(h [102, 76, 97, 67] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 3 0 0 0 0!).1")
    ("FL15_magic_byte0_corrupt" "(h [102, 76, 97, 67] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 4 0 0 0 0!).1")
    ("FL16_magic_byte1_corrupt" "(h [102, 76, 97, 67] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 4 0 0 0 0!).1")
    ("FL17_magic_byte2_corrupt" "(h [102, 76, 97, 67] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 4 0 0 0 0!).1")
    ("FL18_magic_byte3_corrupt" "(h [102, 76, 97, 67] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 4 0 0 0 0!).1")
    ("FL19_streaminfo_trunc_lt41"
      "(h [102, 76, 97, 67, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 41 1 1 16 0!).2")
    ("FL22_first_blk_err_neg2"
      "(h [102, 76, 97, 67, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 42 1 1 16 0!).1")
    ("FL23_dup_streaminfo_allow" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0!).2 0 0 0 0 0 0")
    ("FL25_si_maxb_lt_minb_allow"
      "h [102, 76, 97, 67, 0, 0, 0, 34, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 196, 66, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0, 0] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 42 12 3 16 8589934592")
    ("FL33_si_bounds_err_neg3"
      "h [102, 76, 97, 67, 0, 0, 0, 34, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 0, 0] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 42 1 1 16 0")
    ("FL34_meta_ty127_allow" "(h [] [] 0 0 0 0 0 0 0 0 0 0 0 0!).1")
    ("FL35_meta_reserved_allow_default" "(h [] [] 7 0 0 0 0 0 0 0 0 0 0 0!).2.2.1")
    ("FL36_flags_seen_xor_bug"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 129] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 42 46 0 1 0 0 0 0 1!).2.2.2.2.2.2")
    ("FL37_meta_storm_cap_off_by_one" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 4 0 0 0 0 0 0 1!).2.2.2.2.1")
    ("FL38_meta_storm_err_neg5" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 4 0 0 0 0 0 0 1!).2.2.2.2.1")
    ("FL39_meta_body_trunc_err_neg6" "(h [0, 1] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 4 0 1 0 0 0 0 1!).2.2.2.2.2.1")
    ("FL40_dup_seektable_allow" "(h [] 0 0 0 0 0 0 0!).1 8 0 0 0")
    ("FL41_seektable_zero_fs_allow" "(h [] 0 0 6 24 (-1) 0 1!).2.2.2")
    ("FL42_seektable_after_ph_allow"
      "(h [0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 0 0 2 20 0 1 1!).2.2.2")
    ("FL43_seektable_nonmono_allow" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 0 0 0 18 0 0 1!).2.2.2")
    ("FL44_vorbis_forbid_flag_ignore" "(h [] 0 8 4 0 0 0 0 0!).2.1")
    ("FL45_vorbis_trailing_allow" "(h [] 0 0 0 0 1 0 0 0!).2.2.2.1")
    ("FL46_vorbis_vlen_err_neg7" "(h [] 0 0 0 0 0 0 0 0!).2.1")
    ("FL47_vorbis_max_comments_off_by_one" "(h [] 0 8 0 (-1) 0 0 0 0!).2.2.1")
    ("FL48_dup_vorbis_allow" "(h [] 0 8 0 0 0 0 0 0!).1 16 0")
    ("FL49_vorbis_entry_trunc_err_neg7" "(h [1] 0 0 0 0 0 4 1 1!).2.2.2.2")
    ("FL50_pic_forbid_flag_ignore" "h [] 0 32 40 0")
    ("FL52_pic_first_cond_err_neg8" "h [] 0 0 0 0")
    ("FL53_pic_dlen_err_neg8" "h [0, 0, 0, 0, 0, 0, 0, 1] 0 32 0 0")
    ("FL54_pic_max_bytes_off_by_one" "h [] 0 32 0 (-1)")
    ("FL55_pic_trailing_allow" "h [] 0 33 0 0")
    ("FL56_pic_datalen_err_neg8" "h [] 0 32 0 (-1)")
    ("FL57_app_err_neg10" "(h [] 0 0 0 0 0 0 0 0 0 0!).1")
    ("FL58_app_len_lt3" "(h [] 0 3 0 0 0 0 0 0 0 0!).1")
    ("FL59_cuesheet_len_err_neg10" "(h [] 0 0 0 0 0 0 0 0 0 0!).2.1")
    ("FL60_cuesheet_zero_tracks_allow" "(h [] 0 396 0 0 0 0 0 0 0 0!).2.1")
    ("FL61_cuesheet_idx_over_err_neg10" "(h [0, 1] 0 0 0 0 0 0 (-34) 2 1 1!).2.2")
    ("FL62_frame_num_nonzero_allow" "(h [255, 248, 25, 24, 1, 234] 0 6 2 65535).1")
    ("FL65_padding_nonzero_allow" "(h [0, 0, 0, 0, 0, 0, 0, 1] [] 0 7 1 0 0 0 0 0 0 0 0 0!).2.1")
    ("FL66_frame_min_len_err_neg9" "(h [] 0 0 0 0).1")
    ("FL69_frame_bs_code_0_allow" "(h [255, 248, 9, 24, 0, 79] 0 6 2 65535).2.1!")
    ("FL75_frame_nch_mismatch_allow"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 255, 248, 112, 16, 0, 15, 255, 253] 42 50 0 4096).2.1")
    ("FL76_frame_bs_gt_si_max_allow"
      "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0,
      0, 0, 0, 0, 0, 0, 255, 248, 112, 16, 0, 15, 255, 253] 42 50 _ 0).2.2!!!!!!!! rfl")
    ("FL77_frame_crc8_mismatch_allow" "(h [255, 248, 25] 0 6 _ 192).2.2!!!!!!!! rfl")
    ("FL78_crc8_oob_ret_0" "(h [] 0 0 0 1).2.1")
    ("FL79_crc8_init_1" "(h [] 0 0 0 0).2.2.2")
    ("FL80_crc16_oob_ret_0" "(h [] 0 0 0 1).2.1")
    ("FL81_crc16_init_1" "(h [] 0 0 0 0).2.2.2")
    ("FL82_val_max_meta_0_allow" "h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 1 1 16 0 0 0")
    ("FL85_val_meta_only_le_end" "h.1")
    ("FL86_valid_p_allow_neg1" "(h [] [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 0 0 0 0 0 0!).2")
    ("FL87_enc_size_rate_0_allow" "(h 0 1 4 16 0 0).1")
    ("FL88_enc_size_ch_9_allow" "(h 1 9 4 16 0 0).1")
    ("FL89_enc_size_bps_3_allow" "(h 1 1 3 16 0 0).1")
    ("FL90_enc_size_base_51" "(h 1 1 4 16 0 0).1")
    ("FL91_enc_check_wp_neg1" "(h 1 1 4 16 0 (-1)).2.2")
    ("FL92_enc_check_undersized_err_neg1" "(h 1 1 4 16 0 0).2.2")
    ("FL93_enc_into_touch_dst_on_err" "(h 0 0 0 0 0 [1]).1")
    ("FL94_si_meta_slot4_zero" "h.2.2.2.2.2.2.2.1")
    ("FL95_si_meta_slot5_zero" "h.2.2.2.2.2.2.2.2.1")
    ("FL96_walk_meta_count_skip" "h.2.2.2.2.1")
    ("FL97_val_frame_seen_bit_skip" "h.2.2.2.2.2.2.1")
    ("FL98_val_require_frame_ignore" "h.2.2.2.2.2.2.2.2")
    ("FL99_crc8_poly_m0_corrupt" "h.1")
    ("FL100_crc16_poly_m0_corrupt" "h.2")
    ("FL101_metadata_only_rc_zero"
      "((h ((List.range 50).map metaOnlyByte) (List.replicate 10 (7 : Int)) 0 50 2 16 1048575 8 65535 1000000 16
      1024).2!).2")))
