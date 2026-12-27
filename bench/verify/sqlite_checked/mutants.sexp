(suite
  (name "sqlite_checked")
  (source "lib/checked_mods/sqlite_checked.aln")
  (roots-file "bench/verify/sqlite_checked/sqlite_roots.txt")
  (roots-module "SqliteCheckedExtracted")
  (extracted-mod "SqliteCheckedExtracted")
  (proof-file "bench/verify/sqlite_checked/SqliteCheckedProof.lean")
  (extract-args ("--import-prelude" "--typed"))
  (mutants (
    ("S01_flags_allow_16" "sqlite_flags_valid_iff_universal" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("S02_flags_reject_0" "sqlite_flags_valid_iff_universal" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 1) (<= flags 15))")
    ("S03_flag_bit1_inv" "sqlite_flags_valid_iff_universal" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("S04_flag_bit2_inv" "sqlite_flags_valid_iff_universal" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("S05_flag_bit8_inv" "sqlite_flags_valid_iff_universal" "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("S06_vps_reject_512" "sqlite_valid_page_size_and_div_universal" "(512 t)" "(512 nil)")
    ("S07_vps_reject_4096" "sqlite_valid_page_size_and_div_universal" "(4096 t)" "(4096 nil)")
    ("S08_vps_reject_65536" "sqlite_valid_page_size_and_div_universal" "(65536 t)" "(65536 nil)")
    ("S09_div_ps_512_1024" "sqlite_valid_page_size_and_div_universal" "(512 (/ avail 512))" "(512 (/ avail 1024))")
    ("S10_div_ps_4096_2048" "sqlite_valid_page_size_and_div_universal" "(4096 (/ avail 4096))" "(4096 (/ avail 2048))")
    ("S11_ver_wal_allow_3" "sqlite_version_ok_iff_universal" "(or (= v 1) (= v 2))" "(or (= v 1) (= v 3))")
    ("S12_ver_nowal_eq2" "sqlite_version_ok_iff_universal"
      "(or (= v 1) (= v 2))\n      (= v 1))" "(or (= v 1) (= v 2))\n      (= v 2))")
    ("S13_ver_wal_ignore" "sqlite_version_ok_iff_universal" "(or (= v 1) (= v 2))\n      (= v 1))" "(= v 1)\n      (= v 1))")
    ("S14_magic_min_101" "sqlite_has_magic_iff_universal" "(< (- end pos) 100)" "(< (- end pos) 101)")
    ("S15_magic_min_99" "sqlite_has_magic_iff_universal" "(< (- end pos) 100)" "(< (- end pos) 99)")
    ("S16_magic_b0_84" "sqlite_has_magic_iff_universal" "(= (get-u8 buf pos) 83)" "(= (get-u8 buf pos) 84)")
    ("S17_magic_b14_52" "sqlite_has_magic_iff_universal" "(= (get-u8 buf (+ pos 14)) 51)" "(= (get-u8 buf (+ pos 14)) 52)")
    ("S18_magic_b15_1" "sqlite_has_magic_iff_universal" "(= (get-u8 buf (+ pos 15)) 0)" "(= (get-u8 buf (+ pos 15)) 1)")
    ("S19_meta_new_init0" "sqlite_meta_new_and_rc_universal" "(i64-vec-make 2058 -1)" "(i64-vec-make 2058 0)")
    ("S20_meta_new_len2057" "sqlite_meta_new_and_rc_universal" "(i64-vec-make 2058 -1)" "(i64-vec-make 2057 -1)")
    ("S21_meta_rc_min11" "sqlite_meta_new_and_rc_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 11) -1 (get-i64 meta 0))")
    ("S22_meta_rc_short_neg2" "sqlite_meta_new_and_rc_universal"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) -2 (get-i64 meta 0))")
    ("S23_short_meta_untouched" "sqlite_clear_short_meta_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 10) meta)")
    ("S24_short_meta_lt9" "sqlite_clear_short_meta_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 9) (clear-short-meta meta))")
    ("S25_short_meta_only_s0" "sqlite_clear_short_meta_universal"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 10) (put-i64 meta 0 -1))")
    ("S26_meta_fail_slot1_0" "sqlite_meta_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("S27_meta_fail_slot9_0" "sqlite_meta_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("S28_meta_fail_clobber_rc" "sqlite_meta_fail_universal"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta -1 -1 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("S29_mps_allow_511" "sqlite_validate_bad_args_universal"
      "(< max-page-size 512) (> max-page-size 65536)" "(< max-page-size 511) (> max-page-size 65536)")
    ("S30_mps_allow_65537" "sqlite_validate_bad_args_universal"
      "(< max-page-size 512) (> max-page-size 65536)" "(< max-page-size 512) (> max-page-size 65537)")
    ("S31_mpg_allow_0" "sqlite_validate_bad_args_universal"
      "(< max-pages 1) (> max-pages 1073741823)" "(< max-pages 0) (> max-pages 1073741823)")
    ("S32_mpg_allow_1073741824" "sqlite_validate_bad_args_universal"
      "(< max-pages 1) (> max-pages 1073741823)" "(< max-pages 1) (> max-pages 1073741824)")
    ("S33_mc_allow_neg1" "sqlite_validate_bad_args_universal"
      "(< max-cells 0) (> max-cells 32768)" "(< max-cells -1) (> max-cells 32768)")
    ("S34_mc_allow_32769" "sqlite_validate_bad_args_universal"
      "(< max-cells 0) (> max-cells 32768)" "(< max-cells 0) (> max-cells 32769)")
    ("S35_bad_args_neg2" "sqlite_validate_bad_args_universal"
      "(< max-cells 0) (> max-cells 32768))\n       (meta-fail meta -1)"
      "(< max-cells 0) (> max-cells 32768))\n       (meta-fail meta -2)")
    ("S36_bad_magic_neg3" "sqlite_validate_bad_magic_and_page_size_universal"
      "((not (sqlite-has-magic? buf pos end)) (meta-fail meta -2))" "((not (sqlite-has-magic? buf pos end)) (meta-fail meta -3))")
    ("S37_raw_ps1_512" "sqlite_validate_bad_magic_and_page_size_universal"
      "(ps (if (= raw-ps 1) 65536 raw-ps))" "(ps (if (= raw-ps 1) 512 raw-ps))")
    ("S38_ps_gt_mps_plus1" "sqlite_validate_bad_magic_and_page_size_universal" "(> ps max-page-size)" "(> ps (+ max-page-size 1))")
    ("S39_avail_lt_ps_minus1" "sqlite_validate_bad_magic_and_page_size_universal" "(< (- end pos) ps)" "(< (- end pos) (- ps 1))")
    ("S40_usable_lt_479" "sqlite_validate_bad_magic_and_page_size_universal"
      "(< usable 480))\n            (meta-fail meta -3)" "(< usable 479))\n            (meta-fail meta -3)")
    ("S41_bad_ps_neg4" "sqlite_validate_bad_magic_and_page_size_universal" "(meta-fail meta -3)" "(meta-fail meta -4)")
    ("S42_frac_max_63" "sqlite_validate_bad_version_and_fractions_universal"
      "(not (= (get-u8 buf (+ pos 21)) 64))" "(not (= (get-u8 buf (+ pos 21)) 63))")
    ("S43_frac_min_31" "sqlite_validate_bad_version_and_fractions_universal"
      "(not (= (get-u8 buf (+ pos 22)) 32))" "(not (= (get-u8 buf (+ pos 22)) 31))")
    ("S44_frac_leaf_33" "sqlite_validate_bad_version_and_fractions_universal"
      "(not (= (get-u8 buf (+ pos 23)) 32))" "(not (= (get-u8 buf (+ pos 23)) 33))")
    ("S45_bad_ver_neg5" "sqlite_validate_bad_version_and_fractions_universal" "(meta-fail meta -4)" "(meta-fail meta -5)")
    ("S46_rv_check_uses_wv" "sqlite_validate_bad_version_and_fractions_universal"
      "(not (version-ok? rv flags))" "(not (version-ok? wv flags))")
    ("S47_all_zero_ret_t" "sqlite_all_zero_loop_iff_universal" "((not (= (get-u8 buf p) 0)) nil)" "((not (= (get-u8 buf p) 0)) t)")
    ("S48_all_zero_le1" "sqlite_all_zero_loop_iff_universal" "((<= rem 0) t)" "((<= rem 1) t)")
    ("S49_schema_fmt_gt5" "sqlite_validate_db_fields_err5_universal" "(> schema-fmt 4)" "(> schema-fmt 5)")
    ("S50_enc0_schema1" "sqlite_validate_db_fields_err5_universal"
      "(not (and (= enc 0) (= schema-fmt 0)))" "(not (and (= enc 0) (= schema-fmt 1)))")
    ("S51_vvf_gt1_sver0" "sqlite_validate_db_fields_err5_universal" "(and (> vvf 0) (= sver 0))" "(and (> vvf 1) (= sver 0))")
    ("S52_err5_neg6" "sqlite_validate_db_fields_err5_universal" "(meta-fail meta -5)" "(meta-fail meta -6)")
    ("S53_schema_fmt_gt3" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(> schema-fmt 4)" "(> schema-fmt 3)")
    ("S54_pages_ge_max" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(> pages max-pages)" "(>= pages max-pages)")
    ("S55_fl_trunk_ge_pages" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(> fl-trunk pages)" "(>= fl-trunk pages)")
    ("S56_fl_cnt_gt_pages" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(>= fl-cnt pages)" "(> fl-cnt pages)")
    ("S57_fl_trunk_lt1" "sqlite_validate_db_fields_err6_err8_err10_err11_universal"
      "(and (> fl-cnt 0) (< fl-trunk 2))" "(and (> fl-cnt 0) (< fl-trunk 1))")
    ("S58_err6_neg7" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(meta-fail meta -6)" "(meta-fail meta -7)")
    ("S59_err8_neg6" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(meta-fail meta -8)" "(meta-fail meta -6)")
    ("S60_hdr_pages_ignore_chg" "sqlite_validate_db_fields_err6_err8_err10_err11_universal"
      "(and (> db-pages 0) (= chg vvf))" "(> db-pages 0)")
    ("S61_nonmult_avail_allow" "sqlite_validate_db_fields_err6_err8_err10_err11_universal"
      "(and (not use-hdr-pages) (not (= avail (* avail-pages page-size))))" "nil")
    ("S62_err11_neg6" "sqlite_validate_db_fields_err6_err8_err10_err11_universal" "(meta-fail meta -11)" "(meta-fail meta -6)")
    ("S63_ptype_allow_10" "sqlite_validate_page1_hdr_err7_universal"
      "(and (not (= ptype 13)) (not (= ptype 5)))" "(and (not (= ptype 13)) (not (= ptype 10)))")
    ("S64_rmost_allow_1" "sqlite_validate_page1_hdr_err7_universal"
      "(or (< rmost 2) (> rmost pages))" "(or (< rmost 1) (> rmost pages))")
    ("S65_cells_gt_mc_plus1" "sqlite_validate_page1_hdr_err7_universal" "(> cells max-cells)" "(> cells (+ max-cells 1))")
    ("S66_raw_ccs0_512" "sqlite_validate_page1_hdr_err7_universal"
      "(ccs (if (= raw-ccs 0) 65536 raw-ccs))" "(ccs (if (= raw-ccs 0) 512 raw-ccs))")
    ("S67_frag_gt_61" "sqlite_validate_page1_hdr_err7_universal" "(> frag 60)" "(> frag 61)")
    ("S68_ccs_gt_usable_plus1" "sqlite_validate_page1_hdr_err7_universal" "(> ccs usable)" "(> ccs (+ usable 1))")
    ("S69_first_fb_usable_m3" "sqlite_validate_page1_hdr_err7_universal"
      "(or (< first-fb ccs) (> first-fb (- usable 4)))" "(or (< first-fb ccs) (> first-fb (- usable 3)))")
    ("S70_fb_size_lt3" "sqlite_mark_freeblocks_chain_sound_universal"
      "((or (< fb-size 4) (> fb-size (- usable fb))) (put-i64 meta 0 -9))"
      "((or (< fb-size 3) (> fb-size (- usable fb))) (put-i64 meta 0 -9))")
    ("S71_fb_size_gt_plus1" "sqlite_mark_freeblocks_chain_sound_universal"
      "((or (< fb-size 4) (> fb-size (- usable fb))) (put-i64 meta 0 -9))"
      "((or (< fb-size 4) (> fb-size (+ (- usable fb) 1))) (put-i64 meta 0 -9))")
    ("S72_fb_gap_lt3" "sqlite_mark_freeblocks_chain_sound_universal"
      "((or (< next-fb (+ fb (+ fb-size 4))) (> next-fb (- usable 4)))"
      "((or (< next-fb (+ fb (+ fb-size 3))) (> next-fb (- usable 4)))")
    ("S73_fb_term_neg9" "sqlite_mark_freeblocks_chain_sound_universal"
      "((= next-fb 0) (put-i64 (mark-fb-bits-loop meta fb fb-size) 0 0))"
      "((= next-fb 0) (put-i64 (mark-fb-bits-loop meta fb fb-size) 0 -9))")
    ("S74_cptr_le_ccs" "sqlite_check_cells_loop_iff_universal"
      "((or (< cptr ccs) (> cptr (- usable 4))) -9)" "((or (<= cptr ccs) (> cptr (- usable 4))) -9)")
    ("S75_cptr_gt_usable_m3" "sqlite_check_cells_loop_iff_universal"
      "((or (< cptr ccs) (> cptr (- usable 4))) -9)" "((or (< cptr ccs) (> cptr (- usable 3))) -9)")
    ("S76_cptr_step2" "sqlite_check_cells_loop_iff_universal"
      "(check-cells-loop buf meta ptr-base ccs usable check-fb (+ i 1) (- rem 1))"
      "(check-cells-loop buf meta ptr-base ccs usable check-fb (+ i 2) (- rem 1))")
    ("S77_mark_fb_step2" "sqlite_bitmap_freeblock_equiv_universal"
      "(mark-fb-bits-loop (fb-bit-mark meta p) (+ p 1) (- rem 1))" "(mark-fb-bits-loop (fb-bit-mark meta p) (+ p 2) (- rem 1))")
    ("S78_clear_bm_ones" "sqlite_bitmap_freeblock_equiv_universal"
      "(clear-bitmap-loop (put-i64 meta (+ 10 i) 0) (+ i 1) (- rem 1))"
      "(clear-bitmap-loop (put-i64 meta (+ 10 i) 1) (+ i 1) (- rem 1))")
    ("S79_pow2_lo8_bit0_zero" "sqlite_bitmap_freeblock_equiv_universal" "(0 1)\n      (1 2)" "(0 0)\n      (1 2)")
    ("S80_empty_p1_fb_allow" "sqlite_validate_page1_cells_errors_and_ok_universal"
      "((and (= cells 0) (not (= first-fb 0)))\n       (put-i64 meta 0 -9))"
      "((and (= cells 0) (not (= first-fb 0)))\n       (put-i64 meta 0 0))")
    ("S81_ovl_err_neg9" "sqlite_check_cells_loop_iff_universal"
      "((and check-fb (fb-bit-set? meta cptr 0)) -10)" "((and check-fb (fb-bit-set? meta cptr 0)) -9)")
    ("S82_cells_skip_fb_check" "sqlite_validate_page1_cells_errors_and_ok_universal"
      "(check-cells-loop buf m1 ptr-base ccs usable t 0 cells)" "(check-cells-loop buf m1 ptr-base ccs usable nil 0 cells)")
    ("S83_meta_slot1_usable" "sqlite_validate_page1_accept_and_fixnum_cap_universal"
      "(meta-write m1 (+ pos (* pages page-size)) page-size usable pages"
      "(meta-write m1 (+ pos (* pages page-size)) usable usable pages")
    ("S84_meta_next_pos_1page" "sqlite_validate_page1_accept_and_fixnum_cap_universal"
      "(meta-write m1 (+ pos (* pages page-size)) page-size usable pages" "(meta-write m1 (+ pos page-size) page-size usable pages")
    ("S85_meta_cells_plus1" "sqlite_validate_page1_accept_and_fixnum_cap_universal"
      "enc schema-fmt ptype cells ccs fl-cnt)))))))" "enc schema-fmt ptype (+ cells 1) ccs fl-cnt)))))))")
    ("S86_meta_flcnt_plus1" "sqlite_validate_page1_accept_and_fixnum_cap_universal"
      "enc schema-fmt ptype cells ccs fl-cnt)))))))" "enc schema-fmt ptype cells ccs (+ fl-cnt 1))))))))")
    ("S87_enc_size_plus1" "sqlite_encode_empty_size_and_check_universal"
      "(if (valid-page-size? page-size) page-size -1)" "(if (valid-page-size? page-size) (+ page-size 1) -1)")
    ("S88_enc_cap_le" "sqlite_encode_empty_size_and_check_universal"
      "((< (- dst-len wp) page-size) -12)" "((<= (- dst-len wp) page-size) -12)")
    ("S89_enc_cap_neg1" "sqlite_encode_empty_size_and_check_universal"
      "((< (- dst-len wp) page-size) -12)" "((< (- dst-len wp) page-size) -1)")
    ("S90_enc_touch_on_err" "sqlite_encode_empty_size_and_check_universal"
      "(if (or (< page-size 0) (< (sqlite-encode-empty-check page-size (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (< page-size 0) (< (sqlite-encode-empty-check page-size (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("S91_enc_canary_trail" "sqlite_encode_empty_canary_universal"
      "(zero-fill-loop dst wp page-size)" "(zero-fill-loop dst wp (+ page-size 1))")
    ("S92_enc_canary_lead" "sqlite_encode_empty_canary_universal"
      "(zero-fill-loop dst wp page-size)" "(zero-fill-loop dst (- wp 1) (+ page-size 1))")
    ("S93_enc_schema_fmt_5" "sqlite_concrete_witnesses_and_canary" "(+ wp 44) 4)" "(+ wp 44) 5)")
    ("S94_enc_ptype_10" "sqlite_encode_empty_roundtrip_universal"
      "(put-be16 (put-u8 d3 (+ wp 100) 13) (+ wp 105) raw-ccs)" "(put-be16 (put-u8 d3 (+ wp 100) 10) (+ wp 105) raw-ccs)")
    ("S95_enc_text_enc_4" "sqlite_concrete_witnesses_and_canary" "(+ wp 56) 1)" "(+ wp 56) 4)")
    ("S96_valid_ge_neg1" "sqlite_validate_convenience_and_err_msg_universal"
      "(> (sqlite-validate buf pos end flags max-page-size max-pages max-cells) 0)"
      "(>= (sqlite-validate buf pos end flags max-page-size max-pages max-cells) -1)")
    ("S97_err_msg_neg1_empty" "sqlite_validate_convenience_and_err_msg_universal"
      "(-1 \"sqlite: bad args, bounds, flags, caps, or undersized meta\")" "(-1 \"\")")
    ("S98_err_msg_neg12_empty" "sqlite_validate_convenience_and_err_msg_universal"
      "(-12 \"sqlite: destination buffer too small\")" "(-12 \"\")")
    ("S99_enc_db_pages_2" "sqlite_concrete_witnesses_and_canary" "(+ wp 28) 1)" "(+ wp 28) 2)")
    ("S100_p1_cells_meta_2059" "sqlite_validate_page1_cells_errors_and_ok_universal"
      "(< (i64-vec-len meta) 2058))\n       (put-i64 meta 0 -9)" "(< (i64-vec-len meta) 2059))\n       (put-i64 meta 0 -9)"))))
