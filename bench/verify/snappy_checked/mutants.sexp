(suite
  (name "snappy_checked")
  (source "lib/checked_mods/snappy_checked.aln")
  (roots-file "bench/verify/snappy_checked/snappy_roots.txt")
  (roots-module "SnappyCheckedExtracted")
  (extracted-mod "SnappyCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/snappy_checked/SnappyCheckedProof.lean")
  (mutants (
    ("S01_flags_allow_16" "snappy_flags_valid_iff_universal" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("S02_flags_reject_0" "snappy_flags_valid_iff_universal" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 1) (<= flags 15))")
    ("S03_flag_bit1_inv" "snappy_flags_valid_iff_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("S04_flag_bit2_inv" "snappy_flags_valid_iff_universal" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("S05_flag_bit4_inv" "snappy_flags_valid_iff_universal" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("S06_flag_bit8_inv" "snappy_flags_valid_iff_universal" "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("S07_magic_min_11" "snappy_has_frame_magic_iff_universal" "(< (- end pos) 10)" "(< (- end pos) 11)")
    ("S08_magic_min_9" "snappy_has_frame_magic_iff_universal" "(< (- end pos) 10)" "(< (- end pos) 9)")
    ("S09_magic_b0_254" "snappy_has_frame_magic_iff_universal" "(= (get-u8 buf p) 255)" "(= (get-u8 buf p) 254)")
    ("S10_magic_b1_7" "snappy_has_frame_magic_iff_universal" "(= (get-u8 buf (+ p 1)) 6)" "(= (get-u8 buf (+ p 1)) 7)")
    ("S11_magic_b4_116" "snappy_has_frame_magic_iff_universal" "(= (get-u8 buf (+ p 4)) 115)" "(= (get-u8 buf (+ p 4)) 116)")
    ("S12_crc32c_bad_span_neg2" "snappy_crc32c_empty_bad_args_and_mask_universal"
      "(if (not (check-span (u8-vec-len buf) pos clen))\n      -1" "(if (not (check-span (u8-vec-len buf) pos clen))\n      -2")
    ("S13_crc32c_init_0" "snappy_crc32c_empty_bad_args_and_mask_universal"
      "(crc32c-loop buf pos (+ pos clen) 4294967295 clen)" "(crc32c-loop buf pos (+ pos clen) 0 clen)")
    ("S14_crc32c_no_final_xor" "snappy_crc32c_empty_bad_args_and_mask_universal"
      "((>= i end) (fxxor c 4294967295))" "((>= i end) c)")
    ("S15_crc32c_m0_corrupt" "snappy_crc32c_step_exact_universal"
      "(m0 (fxand (fx- 0 (fxand x 1)) 4067132163))" "(m0 (fxand (fx- 0 (fxand x 1)) 4067132162))")
    ("S16_crc32c_m1_corrupt" "snappy_crc32c_step_exact_universal"
      "(m1 (fxand (fx- 0 (fxand (fxshr x 1) 1)) 3778769143))" "(m1 (fxand (fx- 0 (fxand (fxshr x 1) 1)) 3778769142))")
    ("S17_crc32c_m4_corrupt" "snappy_crc32c_step_exact_universal"
      "(m4 (fxand (fx- 0 (fxand (fxshr x 4) 1)) 274646895))" "(m4 (fxand (fx- 0 (fxand (fxshr x 4) 1)) 274646894))")
    ("S18_crc32c_m6_corrupt" "snappy_crc32c_step_exact_universal"
      "(m6 (fxand (fx- 0 (fxand (fxshr x 6) 1)) 1098587580))" "(m6 (fxand (fx- 0 (fxand (fxshr x 6) 1)) 1098587581))")
    ("S19_crc32c_m7_corrupt" "witness_crc32c_123456789_and_mask"
      "(m7 (fxand (fx- 0 (fxshr x 7)) 2197175160))" "(m7 (fxand (fx- 0 (fxshr x 7)) 2197175161))")
    ("S20_mask_const_plus1" "witness_crc32c_123456789_and_mask"
      "(fxand (fx+ rot 2726488792) 4294967295)" "(fxand (fx+ rot 2726488793) 4294967295)")
    ("S21_meta_new_init0" "snappy_meta_new_clear_short_and_fail_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("S22_meta_new_len9" "snappy_meta_new_clear_short_and_fail_universal" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("S23_meta_fail_slot2_0" "snappy_meta_new_clear_short_and_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 0 -1 -1 -1 -1 -1 -1)")
    ("S24_meta_fail_slot1_0" "snappy_meta_new_clear_short_and_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("S25_meta_fail_slot9_0" "snappy_meta_new_clear_short_and_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("S26_varint_empty_zero" "snappy_parse_varint_u32_universal"
      "(if (>= pos end) -4 (read-varint-loop buf pos end 0 0 1 5))" "(if (>= pos end) 0 (read-varint-loop buf pos end 0 0 1 5))")
    ("S27_varint_5th_ge17" "snappy_parse_varint_u32_universal" "(if (>= b 16)\n              -4" "(if (>= b 17)\n              -4")
    ("S28_varint_5th_ge15" "snappy_parse_varint_u32_universal" "(if (>= b 16)\n              -4" "(if (>= b 15)\n              -4")
    ("S29_varint_mul_64" "snappy_parse_varint_u32_universal" "(* mul 128) (- rem 1))))))))" "(* mul 64) (- rem 1))))))))")
    ("S30_lit_inline_lt59" "snappy_step_raw_lit_universal" "(if (< c 60)" "(if (< c 59)")
    ("S31_lit_inline_plus2" "snappy_step_raw_lit_universal" "(let ((lit-len (+ c 1)))" "(let ((lit-len (+ c 2)))")
    ("S32_lit_inline_err_neg6" "snappy_step_raw_lit_universal"
      "(if (or (> lit-len avail) (> lit-len need))\n            -5" "(if (or (> lit-len avail) (> lit-len need))\n            -6")
    ("S33_lit_ext_w_58" "snappy_step_raw_lit_universal" "(let ((w (- c 59)))" "(let ((w (- c 58)))")
    ("S34_lit_ext_plus2" "snappy_step_raw_lit_universal"
      "(let ((lit-len (+ (get-le-width buf p1 w) 1))" "(let ((lit-len (+ (get-le-width buf p1 w) 2))")
    ("S35_copy1_len_plus5" "snappy_step_raw_copy_universal"
      "(let ((copy-len (+ 4 (fxand (fxshr tag 2) 7)))" "(let ((copy-len (+ 5 (fxand (fxshr tag 2) 7)))")
    ("S36_copy1_off_no_high" "snappy_step_raw_copy_universal"
      "(off (+ (* (fxand tag 224) 8) (get-u8 buf p1))))" "(off (get-u8 buf p1)))")
    ("S37_copy1_allow_off0" "snappy_step_raw_copy_universal"
      "(if (or (= off 0) (> off dec) (> copy-len need))\n               -6\n               (+ (* 4 4294967296) copy-len)))))"
      "(if (or (> off dec) (> copy-len need))\n               -6\n               (+ (* 4 4294967296) copy-len)))))")
    ("S38_copy2_avail_lt3" "snappy_step_raw_copy_universal"
      "((= kind 2)\n         (if (< avail 2)" "((= kind 2)\n         (if (< avail 3)")
    ("S39_copy2_len_plus2" "snappy_step_raw_copy_universal"
      "((= kind 2)\n         (if (< avail 2)\n           -6\n           (let ((copy-len (+ 1 (fxshr tag 2)))"
      "((= kind 2)\n         (if (< avail 2)\n           -6\n           (let ((copy-len (+ 2 (fxshr tag 2)))")
    ("S40_copy4_avail_lt5" "snappy_step_raw_copy_universal" "(t\n         (if (< avail 4)" "(t\n         (if (< avail 5)")
    ("S41_raw_short_meta_untouched" "snappy_validate_raw_into_guards_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))\n      ((or (not (check-bounds (u8-vec-len buf) pos end))\n           (< max-uncomp-bytes 0))"
      "((< (i64-vec-len meta) 10) meta)\n      ((or (not (check-bounds (u8-vec-len buf) pos end))\n           (< max-uncomp-bytes 0))")
    ("S42_raw_max_uncomp_le0" "snappy_validate_raw_into_guards_universal"
      "(or (not (check-bounds (u8-vec-len buf) pos end))\n           (< max-uncomp-bytes 0))"
      "(or (not (check-bounds (u8-vec-len buf) pos end))\n           (<= max-uncomp-bytes 0))")
    ("S43_raw_varint_err_neg5" "snappy_validate_raw_into_guards_universal"
      "(if (< vp 0)\n           (meta-fail meta -4)" "(if (< vp 0)\n           (meta-fail meta -5)")
    ("S44_raw_max_uncomp_ge" "snappy_validate_raw_into_guards_universal"
      "(if (> uncomp max-uncomp-bytes)\n               (meta-fail meta -4)"
      "(if (>= uncomp max-uncomp-bytes)\n               (meta-fail meta -4)")
    ("S45_raw_kind_1" "snappy_validate_raw_into_empty_and_errors_universal"
      "(meta-write meta end 0 uncomp 1 1 1 0 0 0 tags)" "(meta-write meta end 1 uncomp 1 1 1 0 0 0 tags)")
    ("S46_raw_chunks_0" "snappy_validate_raw_into_empty_and_errors_universal"
      "(meta-write meta end 0 uncomp 1 1 1 0 0 0 tags)" "(meta-write meta end 0 uncomp 0 1 1 0 0 0 tags)")
    ("S47_raw_mismatch_neg6" "snappy_validate_raw_into_empty_and_errors_universal"
      "((>= p end) (if (= dec decl-uncomp) tags -7))" "((>= p end) (if (= dec decl-uncomp) tags -6))")
    ("S48_raw_trail_neg6" "snappy_validate_raw_into_empty_and_errors_universal"
      "((>= dec decl-uncomp) -7)" "((>= dec decl-uncomp) -6)")
    ("S49_raw_tags_plus1" "witness_raw_block_lit_and_copy_accepted_and_rejected"
      "(meta-write meta end 0 uncomp 1 1 1 0 0 0 tags)" "(meta-write meta end 0 uncomp 1 1 1 0 0 0 (+ tags 1))")
    ("S50_raw_uncomp_plus1" "witness_raw_block_lit_and_copy_accepted_and_rejected"
      "(meta-write meta end 0 uncomp 1 1 1 0 0 0 tags)" "(meta-write meta end 0 (+ uncomp 1) 1 1 1 0 0 0 tags)")
    ("S51_comp_clen_lt4_neg11" "snappy_validate_comp_chunk_universal" "((< clen 4) -7)" "((< clen 4) -11)")
    ("S52_comp_clen_lt6" "snappy_validate_comp_chunk_universal" "((< clen 5) -11)" "((< clen 6) -11)")
    ("S53_comp_bomb_err_neg4" "snappy_validate_comp_chunk_universal"
      "((> uncomp (- max-uncomp total-uncomp)) -7)" "((> uncomp (- max-uncomp total-uncomp)) -4)")
    ("S54_comp_err_neg7" "snappy_validate_comp_chunk_universal" "((< clen 5) -11)" "((< clen 5) -7)")
    ("S55_comp_uncomp_65535" "snappy_validate_comp_chunk_universal" "((> uncomp 65536) -4)" "((> uncomp 65535) -4)")
    ("S56_comp_uncomp_err_neg7" "snappy_validate_comp_chunk_universal" "((> uncomp 65536) -4)" "((> uncomp 65536) -7)")
    ("S57_uncomp_clen_lt4_neg3" "snappy_validate_uncomp_chunk_universal" "(if (< clen 4)\n      -7" "(if (< clen 4)\n      -3")
    ("S58_uncomp_max_65535" "snappy_validate_uncomp_chunk_universal" "((> ulen 65536) -7)" "((> ulen 65535) -7)")
    ("S59_uncomp_max_err_neg4" "snappy_validate_uncomp_chunk_universal" "((> ulen 65536) -7)" "((> ulen 65536) -4)")
    ("S60_uncomp_bomb_ge" "snappy_validate_uncomp_chunk_universal"
      "((> ulen (- max-uncomp total-uncomp)) -7)" "((>= ulen (- max-uncomp total-uncomp)) -7)")
    ("S61_uncomp_crc_err_neg7" "snappy_validate_uncomp_chunk_universal" "-8)\n          (t ulen)))))" "-7)\n          (t ulen)))))")
    ("S62_sid_mid_allow_clen5" "snappy_step_frame_chunk_dispatch_universal"
      "(if (or (not (flag-set? flags 1)) (not (= clen 6)) (not (stream-id-at? buf cur))) -3 0))"
      "(if (or (not (flag-set? flags 1)) (not (= clen 5)) (not (stream-id-at? buf cur))) -3 0))")
    ("S63_sid_mid_err_neg2" "snappy_step_frame_chunk_dispatch_universal"
      "(if (or (not (flag-set? flags 1)) (not (= clen 6)) (not (stream-id-at? buf cur))) -3 0))"
      "(if (or (not (flag-set? flags 1)) (not (= clen 6)) (not (stream-id-at? buf cur))) -2 0))")
    ("S64_skip_ge129" "snappy_step_frame_chunk_dispatch_universal"
      "((>= ctype 128) (if (flag-set? flags 4) -9 0))" "((>= ctype 129) (if (flag-set? flags 4) -9 0))")
    ("S65_skip_err_neg3" "snappy_step_frame_chunk_dispatch_universal"
      "((>= ctype 128) (if (flag-set? flags 4) -9 0))" "((>= ctype 128) (if (flag-set? flags 4) -3 0))")
    ("S66_unskip_err_neg9" "snappy_step_frame_chunk_dispatch_universal" "(t -3))))" "(t -9))))")
    ("S67_frame_short_meta_untouched" "snappy_validate_frame_into_guards_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))\n      ((or (not (check-bounds (u8-vec-len buf) pos end))\n           (not (snappy-flags-valid? flags))"
      "((< (i64-vec-len meta) 10) meta)\n      ((or (not (check-bounds (u8-vec-len buf) pos end))\n           (not (snappy-flags-valid? flags))")
    ("S68_frame_max_chunks_lt2" "snappy_validate_frame_into_guards_universal"
      "(< max-chunks 1) (> max-chunks 1000000))" "(< max-chunks 2) (> max-chunks 1000000))")
    ("S69_frame_max_chunks_gt999999" "snappy_validate_frame_into_guards_universal"
      "(< max-chunks 1) (> max-chunks 1000000))" "(< max-chunks 1) (> max-chunks 999999))")
    ("S70_frame_bad_args_neg2" "snappy_validate_frame_into_guards_universal"
      "(> max-chunks 1000000))\n       (meta-fail meta -1))" "(> max-chunks 1000000))\n       (meta-fail meta -2))")
    ("S71_frame_bad_magic_neg3" "snappy_validate_frame_into_guards_universal"
      "((not (snappy-has-frame-magic? buf pos end)) (meta-fail meta -2))"
      "((not (snappy-has-frame-magic? buf pos end)) (meta-fail meta -3))")
    ("S72_empty_stream_err_neg9" "snappy_scan_frame_chunks_terminal_and_bounds_universal"
      "(if (and (= dchunks 0) (flag-set? flags 8))\n         (meta-fail meta -10)"
      "(if (and (= dchunks 0) (flag-set? flags 8))\n         (meta-fail meta -9)")
    ("S73_chunk_hdr_lt5" "snappy_scan_frame_chunks_terminal_and_bounds_universal"
      "((< (- end cur) 4) (meta-fail meta -3))" "((< (- end cur) 5) (meta-fail meta -3))")
    ("S74_max_chunks_gt" "snappy_scan_frame_chunks_terminal_and_bounds_universal"
      "((>= chunks max-chunks) (meta-fail meta -7))" "((> chunks max-chunks) (meta-fail meta -7))")
    ("S75_chunk_trunc_neg7" "snappy_scan_frame_chunks_terminal_and_bounds_universal"
      "(if (> clen (- end body))\n           (meta-fail meta -3)" "(if (> clen (- end body))\n           (meta-fail meta -7)")
    ("S76_enc_size_max_minus1" "snappy_encode_frame_size_and_check_universal"
      "(if (or (< src-len 0) (> src-len 67108864))" "(if (or (< src-len 0) (> src-len 67108863))")
    ("S77_enc_size_base_11" "snappy_encode_frame_size_and_check_universal"
      "(+ (+ 10 src-len) (* nchunks 8))))" "(+ (+ 11 src-len) (* nchunks 8))))")
    ("S78_enc_size_hdr_9" "snappy_encode_frame_size_and_check_universal"
      "(+ (+ 10 src-len) (* nchunks 8))))" "(+ (+ 10 src-len) (* nchunks 9))))")
    ("S79_enc_check_wp_ge" "snappy_encode_frame_size_and_check_universal"
      "((or (< sz 0) (< dst-len 0) (< wp 0) (> wp dst-len)) -1)" "((or (< sz 0) (< dst-len 0) (< wp 0) (>= wp dst-len)) -1)")
    ("S80_enc_check_le" "snappy_encode_frame_size_and_check_universal" "((< (- dst-len wp) sz) -12)" "((<= (- dst-len wp) sz) -12)")
    ("S81_enc_check_neg1" "snappy_encode_frame_size_and_check_universal" "((< (- dst-len wp) sz) -12)" "((< (- dst-len wp) sz) -1)")
    ("S82_enc_touch_on_err" "snappy_encode_frame_into_error_untouched_universal"
      "(< (snappy-encode-frame-check src-len (u8-vec-len dst) wp) 0))\n      dst"
      "(< (snappy-encode-frame-check src-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("S83_frame_init_chunks_2" "snappy_encode_frame_into_empty_roundtrip_universal"
      "0 1 0 0 0 0 1 0 meta max-chunks)" "0 2 0 0 0 0 1 0 meta max-chunks)")
    ("S84_frame_init_sids_0" "snappy_encode_frame_into_empty_roundtrip_universal"
      "0 1 0 0 0 0 1 0 meta max-chunks)" "0 1 0 0 0 0 0 0 meta max-chunks)")
    ("S85_frame_init_tags_1" "snappy_encode_frame_into_empty_roundtrip_universal"
      "0 1 0 0 0 0 1 0 meta max-chunks)" "0 1 0 0 0 0 1 1 meta max-chunks)")
    ("S86_enc_chunk_type_0" "snappy_encode_frame_into_single_chunk_roundtrip_universal"
      "((d0 !u8-vec) (put-u8 dst dp 1))" "((d0 !u8-vec) (put-u8 dst dp 0))")
    ("S87_enc_chunk_len_plus5" "snappy_encode_frame_into_single_chunk_roundtrip_universal"
      "((d1 !u8-vec) (put-le24 d0 (+ dp 1) (+ chunk 4)))" "((d1 !u8-vec) (put-le24 d0 (+ dp 1) (+ chunk 5)))")
    ("S88_enc_chunk_crc_xor1" "snappy_encode_frame_into_single_chunk_roundtrip_universal"
      "((d2 !u8-vec) (put-le32 d1 (+ dp 4) mcrc))" "((d2 !u8-vec) (put-le32 d1 (+ dp 4) (fxxor mcrc 1)))")
    ("S89_err_msg_neg1" "snappy_err_msg_and_wrappers_universal"
      "(-1 \"snappy: bad args, bounds, flags, caps, or undersized meta\")" "(-1 \"\")")
    ("S90_err_msg_neg4" "snappy_err_msg_and_wrappers_universal"
      "(-4 \"snappy: invalid raw-block varint uncompressed_length or exceeds ceiling\")" "(-4 \"\")")
    ("S91_err_msg_neg8" "snappy_err_msg_and_wrappers_universal"
      "(-8 \"snappy: uncompressed chunk masked CRC-32C mismatch\")" "(-8 \"\")")
    ("S92_err_msg_neg11" "snappy_err_msg_and_wrappers_universal"
      "(-11 \"snappy: compressed chunk missing raw-block payload (chunk_len < 5)\")" "(-11 \"\")")
    ("S93_err_msg_neg12" "snappy_err_msg_and_wrappers_universal"
      "(-12 \"snappy: encoder destination buffer too small\")" "(-12 \"\")")
    ("S94_valid_ge_neg1" "snappy_err_msg_and_wrappers_universal"
      "(> (snappy-validate buf pos end flags max-uncomp-bytes max-chunks) 0)"
      "(>= (snappy-validate buf pos end flags max-uncomp-bytes max-chunks) -1)")
    ("S95_frame_kind_0" "snappy_scan_frame_chunks_terminal_and_bounds_universal"
      "(meta-write meta end 1 total-uncomp chunks dchunks cchunks uchunks schunks sids tags)"
      "(meta-write meta end 0 total-uncomp chunks dchunks cchunks uchunks schunks sids tags)")
    ("S96_frame_cchunks_0" "witness_framed_compressed_and_uncompressed_accepted"
      "(cinc (if (= ctype 0) 1 0))" "(cinc (if (= ctype 0) 0 0))")
    ("S97_frame_schunks_0" "witness_framed_compressed_and_uncompressed_accepted"
      "(sinc (if (and (>= ctype 128) (< ctype 255)) 1 0))" "(sinc (if (and (>= ctype 128) (< ctype 255)) 0 0))")
    ("S98_frame_magic_b9_88" "snappy_has_frame_magic_iff_universal" "(= (get-u8 buf (+ p 9)) 89)))" "(= (get-u8 buf (+ p 9)) 88)))")
    ("S99_enc_check_neg11" "witness_framed_anti_cve_rejections" "((< (- dst-len wp) sz) -12)" "((< (- dst-len wp) sz) -11)")
    ("S100_enc_size_hdr_7" "witness_encode_frame_roundtrip_and_canary_preservation"
      "(+ (+ 10 src-len) (* nchunks 8))))" "(+ (+ 10 src-len) (* nchunks 7))))"))))
