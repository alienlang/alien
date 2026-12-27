(suite
  (name "jpeg_checked")
  (source "lib/checked_media_mods/jpeg_checked.aln")
  (copy-libs ("result.aln"))
  (roots-file "bench/verify/jpeg_checked/jpeg_roots.txt")
  (roots-module "JpegCheckedExtracted")
  (extracted-mod "JpegCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/jpeg_checked/JpegCheckedProof.lean")
  (mutants (
    ("J01_meta_new_slots_11" "jpeg_meta_new_and_undersized_meta_universal" "(i64-vec-make 12 -1)" "(i64-vec-make 11 -1)")
    ("J02_meta_new_init_0" "jpeg_meta_new_and_undersized_meta_universal" "(i64-vec-make 12 -1)" "(i64-vec-make 12 0)")
    ("J03_meta_rc_small_0" "jpeg_meta_new_and_undersized_meta_universal"
      "(if (< (i64-vec-len meta) 12) -1 (get-i64 meta 0)))" "(if (< (i64-vec-len meta) 12) 0 (get-i64 meta 0)))")
    ("J04_validate_into_err_m14" "jpeg_meta_cleared_on_every_error_universal" "(meta-fail meta -1))" "(meta-fail meta -14))")
    ("J05_meta_fail_slot11_0" "witness_error_meta_clearing_end_to_end"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 -1 -1))" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 -1 0))")
    ("J06_flags_hi_64" "jpeg_wrapper_propagation_universal" "(and (>= flags 0) (<= flags 63)))" "(and (>= flags 0) (<= flags 64)))")
    ("J07_flags_lo_m1" "jpeg_wrapper_propagation_universal"
      "(and (>= flags 0) (<= flags 63)))" "(and (>= flags -1) (<= flags 63)))")
    ("J08_valid_p_eq_m1" "jpeg_wrapper_propagation_universal"
      "(= (jpeg-validate buf pos end flags max-dim max-pixels max-decoded-bytes\n                      max-scans max-meta-bytes) 0))"
      "(= (jpeg-validate buf pos end flags max-dim max-pixels max-decoded-bytes\n                      max-scans max-meta-bytes) -1))")
    ("J09_checked_err_ok" "jpeg_wrapper_propagation_universal"
      "(if (= rc 0) (res/Ok (get-i64 m 11)) (res/Err (jpeg-err-msg rc)))))" "(if (= rc 0) (res/Ok (get-i64 m 11)) (res/Ok rc))))")
    ("J10_sof0_allow_12bit" "jpeg_sof_mode_and_policy_gating_universal"
      "(prec-ok (or (= prec 8) (and (= m 194) (flag-set? flags 32) (= prec 12))))"
      "(prec-ok (or (= prec 8) (and (flag-set? flags 32) (= prec 12))))")
    ("J11_dqt_pq1_before_sof0" "jpeg_sof_mode_and_policy_gating_universal"
      "((and (= prec 8) (= seen-pq1 1)) -7)" "((and (= prec 8) (= seen-pq1 2)) -7)")
    ("J12_dht_12bit_before_sof0" "jpeg_sof_mode_and_policy_gating_universal"
      "((and (= prec 8) (= seen-12-dht 1)) -8)" "((and (= prec 8) (= seen-12-dht 2)) -8)")
    ("J13_soi_first_byte_fe" "jpeg_soi_mismatch_and_short_input_rejection_universal"
      "(<= (- end pos) 2)\n           (not (= (get-u8 buf pos) 255))" "(<= (- end pos) 2)\n           (not (= (get-u8 buf pos) 254))")
    ("J14_soi_second_byte_d9" "jpeg_soi_mismatch_and_short_input_rejection_universal"
      "(not (= (get-u8 buf (+ pos 1)) 216)))" "(not (= (get-u8 buf (+ pos 1)) 217)))")
    ("J15_sof_12bit_1byte_cap" "jpeg_fixnum61_and_overflow_free_bounds_universal"
      "((> (* w h) (if (= prec 12) (/ (/ max-dec comps) 2) (/ max-dec comps))) -4)" "((> (* w h) (/ max-dec comps)) -4)")
    ("J16_soi_err_code_m3" "witness_all_14_error_codes_pinned"
      "(meta-fail meta -2))\n      (t\n       (parse-markers-loop" "(meta-fail meta -3))\n      (t\n       (parse-markers-loop")
    ("J17_skip_ff_cap_17" "jpeg_skip_ff_fill_cap_universal"
      "(if (>= fills 16) -3 (skip-ff-loop buf (+ i 1) end (+ fills 1) (- rem 1))))"
      "(if (>= fills 17) -3 (skip-ff-loop buf (+ i 1) end (+ fills 1) (- rem 1))))")
    ("J18_skip_ff_cap_err_m2" "jpeg_skip_ff_fill_cap_universal"
      "(if (>= fills 16) -3 (skip-ff-loop buf (+ i 1) end (+ fills 1) (- rem 1))))"
      "(if (>= fills 16) -2 (skip-ff-loop buf (+ i 1) end (+ fills 1) (- rem 1))))")
    ("J19_skip_ff_cap_15" "witness_mjpeg_default_dht_and_fill_bytes"
      "(if (>= fills 16) -3 (skip-ff-loop buf (+ i 1) end (+ fills 1) (- rem 1))))"
      "(if (>= fills 15) -3 (skip-ff-loop buf (+ i 1) end (+ fills 1) (- rem 1))))")
    ("J20_eoi_allow_trailing_default" "witness_trailing_polyglot_and_meta_budget"
      "((and (not (flag-set? flags 2)) (< p end)) (meta-fail meta -3))" "((and (flag-set? flags 2) (< p end)) (meta-fail meta -3))")
    ("J21_eoi_allow_zero_scans" "witness_all_14_error_codes_pinned"
      "((or (= sof-m 0) (= scans 0)) (meta-fail meta -11))" "((= sof-m 0) (meta-fail meta -11))")
    ("J22_mask_bit4_k3_4" "jpeg_mask_algebra_universal"
      "(case k (0 1) (1 2) (2 4) (3 8) (else 0)))" "(case k (0 1) (1 2) (2 4) (3 4) (else 0)))")
    ("J23_mask_set_double_add" "jpeg_mask_algebra_universal" "(if (mask-has? m k) m (+ m (bit4 k))))" "(if (mask-has? m k) (+ m (bit4 k)) (+ m (bit4 k))))")
    ("J24_mask_subset_drop_bit3" "jpeg_mask_algebra_universal"
      "(or (not (mask-has? req 3)) (mask-has? have 3))))" "(or (not (mask-has? req 3)) t)))")
    ("J25_sof_allow_duplicate" "jpeg_sof_mode_and_policy_gating_universal" "((not (= sof-m 0)) -6)" "((not (= sof-m 0)) 0)")
    ("J26_sof2_allow_no_flag" "jpeg_sof_mode_and_policy_gating_universal"
      "((and (= m 194) (not (flag-set? flags 1))) -6)" "((and (= m 194) (flag-set? flags 1)) -6)")
    ("J27_sof_unsup_drop_193" "jpeg_sof_mode_and_policy_gating_universal" "(or (= m 193) (= m 195)" "(or (= m 192) (= m 195)")
    ("J28_sof_unsup_drop_195" "jpeg_sof_mode_and_policy_gating_universal" "(or (= m 193) (= m 195)" "(or (= m 193) (= m 194)")
    ("J29_sof_unsup_drop_201" "jpeg_sof_mode_and_policy_gating_universal"
      "(and (>= m 201) (<= m 207))" "(and (>= m 202) (<= m 207))")
    ("J30_sof_unsup_drop_220" "jpeg_sof_mode_and_policy_gating_universal" "(= m 220) (= m 222) (= m 223)))" "(= m 222) (= m 223)))")
    ("J31_sof_prec_allow_12_noflag" "jpeg_sof_mode_and_policy_gating_universal"
      "(prec-ok (or (= prec 8) (and (= m 194) (flag-set? flags 32) (= prec 12))))"
      "(prec-ok (or (= prec 8) (and (= m 194) (= prec 12))))")
    ("J32_sof_comps_allow_2" "jpeg_sof_mode_and_policy_gating_universal"
      "(comps-ok (or (= comps 1) (= comps 3)" "(comps-ok (or (= comps 1) (= comps 2) (= comps 3)")
    ("J33_sof_comps_allow_cmyk_noflag" "jpeg_sof_mode_and_policy_gating_universal"
      "(and (flag-set? flags 4) (= comps 4)))))" "(= comps 4))))")
    ("J34_sof_len_relax" "jpeg_sof_mode_and_policy_gating_universal"
      "((not (= sl (+ 8 (* 3 comps)))) -5)" "((< sl (+ 8 (* 3 comps))) -5)")
    ("J35_sof_h0_err_m5" "witness_all_14_error_codes_pinned" "((<= h 0) -4)" "((<= h 0) -5)")
    ("J36_sof_allow_w0" "jpeg_fixnum61_and_overflow_free_bounds_universal"
      "((or (< w 1) (> w max-dim) (> h max-dim)) -4)" "((or (< w 0) (> w max-dim) (> h max-dim)) -4)")
    ("J37_sof_drop_max_dim_w" "jpeg_fixnum61_and_overflow_free_bounds_universal"
      "((or (< w 1) (> w max-dim) (> h max-dim)) -4)" "((or (< w 1) (> h max-dim)) -4)")
    ("J38_sof_drop_max_dim_h" "jpeg_fixnum61_and_overflow_free_bounds_universal"
      "((or (< w 1) (> w max-dim) (> h max-dim)) -4)" "((or (< w 1) (> w max-dim)) -4)")
    ("J39_sof_drop_max_pixels" "jpeg_fixnum61_and_overflow_free_bounds_universal"
      "((> w (/ max-pixels h)) -4)" "((> w max-pixels) -4)")
    ("J40_sof_drop_max_dec" "jpeg_fixnum61_and_overflow_free_bounds_universal"
      "((> (* w h) (if (= prec 12) (/ (/ max-dec comps) 2) (/ max-dec comps))) -4)" "((> (* w h) max-dec) -4)")
    ("J41_sof_hs_allow_0" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)" "(or (< hs 0) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)")
    ("J42_sof_hs_allow_5" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)" "(or (< hs 1) (> hs 5) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)")
    ("J43_sof_vs_allow_0" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)" "(or (< hs 1) (> hs 4) (< vs 0) (> vs 4) (> nmcu 10) (> tq 3)")
    ("J44_sof_vs_allow_5" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)" "(or (< hs 1) (> hs 4) (< vs 1) (> vs 5) (> nmcu 10) (> tq 3)")
    ("J45_sof_mcu_allow_11" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)" "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 11) (> tq 3)")
    ("J46_sof_tq_allow_4" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 3)" "(or (< hs 1) (> hs 4) (< vs 1) (> vs 4) (> nmcu 10) (> tq 4)")
    ("J47_sof_mcu_err_m4" "jpeg_sof_sampling_and_mcu_budget_universal"
      "(cid-seen? cids idx cid))\n           -5" "(cid-seen? cids idx cid))\n           -4")
    ("J48_sof_dup_cid_drop" "jpeg_sof_sampling_and_mcu_budget_universal" "(cid-seen? cids idx cid))" "nil)")
    ("J49_dqt_tq_allow_4" "jpeg_dqt_zero_entry_and_pt_bounds_universal" "((> tq 3) -7)" "((> tq 4) -7)")
    ("J50_dqt_pq1_allow_noflag" "jpeg_dqt_zero_entry_and_pt_bounds_universal" "((and (= pq 1) allow-pq1)" "((= pq 1)")
    ("J51_dqt_zero_entry_skip_8bit" "jpeg_dqt_zero_entry_and_pt_bounds_universal"
      "(if (or (> (+ cur 65) seg-end) (not (dqt-nonzero-loop buf (+ cur 1) 1 64 64)))" "(if (> (+ cur 65) seg-end)")
    ("J52_dqt_zero_entry_skip_16bit" "jpeg_dqt_zero_entry_and_pt_bounds_universal"
      "(if (or (> (+ cur 129) seg-end) (not (dqt-nonzero-loop buf (+ cur 1) 2 64 64)))" "(if (> (+ cur 129) seg-end)")
    ("J53_dqt_nonzero_63_entries" "jpeg_dqt_zero_entry_and_pt_bounds_universal"
      "(dqt-nonzero-loop buf (+ cur 1) 1 64 64)" "(dqt-nonzero-loop buf (+ cur 1) 1 63 63)")
    ("J54_dqt_nonzero_16bit_63" "jpeg_dqt_zero_entry_and_pt_bounds_universal"
      "(dqt-nonzero-loop buf (+ cur 1) 2 64 64)" "(dqt-nonzero-loop buf (+ cur 1) 2 63 63)")
    ("J55_dqt_pq_else_m8" "jpeg_dqt_zero_entry_and_pt_bounds_universal" "(t -7))))))" "(t -8))))))")
    ("J56_dqt_seg_sl_lt2" "witness_all_14_error_codes_pinned" "((< sl 3) -7)" "((< sl 2) -7)")
    ("J57_dht_sum_allow_257" "jpeg_dht_symbol_sum_and_kraft_universal"
      "(if (or (> nsum 256) (>= nkraft 65536))" "(if (or (> nsum 257) (>= nkraft 65536))")
    ("J58_dht_kraft_allow_65536" "jpeg_dht_symbol_sum_and_kraft_universal"
      "(if (or (> nsum 256) (>= nkraft 65536))" "(if (or (> nsum 256) (> nkraft 65536))")
    ("J59_dht_tc_allow_2" "jpeg_dht_symbol_sum_and_kraft_universal"
      "(if (or (> tc 1) (> th 3) (and is-sof0 (> th 1)))" "(if (or (> tc 2) (> th 3) (and is-sof0 (> th 1)))")
    ("J60_dht_th_allow_4" "jpeg_dht_symbol_sum_and_kraft_universal"
      "(if (or (> tc 1) (> th 3) (and is-sof0 (> th 1)))" "(if (or (> tc 1) (> th 4) (and is-sof0 (> th 1)))")
    ("J61_dht_seg_sl_lt2" "witness_all_14_error_codes_pinned" "((< sl 3) -8)" "((< sl 2) -8)")
    ("J62_dht_zero_sym_allow" "jpeg_dht_symbol_sum_and_kraft_universal"
      "(if (or (<= nsym 0) (> (+ cur (+ 17 nsym)) seg-end))" "(if (or (< nsym 0) (> (+ cur (+ 17 nsym)) seg-end))")
    ("J63_dht_16_loop_15" "jpeg_dht_symbol_sum_and_kraft_universal" "((>= k 16) sum)" "((>= k 15) sum)")
    ("J64_sos_before_sof_err" "jpeg_sos_spectral_and_table_mask_universal" "((= sof-m 0) -9)" "((= sof-m 0) -11)")
    ("J65_sos_max_scans_gt" "jpeg_sos_spectral_and_table_mask_universal" "((>= scans max-scans) -11)" "((> scans max-scans) -11)")
    ("J66_sos_missing_dqt_err" "jpeg_sos_spectral_and_table_mask_universal"
      "((not (mask-subset? sof-tq dqt-m)) -7)" "((not (mask-subset? sof-tq dqt-m)) -9)")
    ("J67_sos_base_ss_allow_1" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (= ss 0) (= se 63) (= ah 0) (= al 0))" "(and (<= ss 1) (= se 63) (= ah 0) (= al 0))")
    ("J68_sos_base_se_allow_62" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (= ss 0) (= se 63) (= ah 0) (= al 0))" "(and (= ss 0) (>= se 62) (= ah 0) (= al 0))")
    ("J69_sos_base_ah_allow_1" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (= ss 0) (= se 63) (= ah 0) (= al 0))" "(and (= ss 0) (= se 63) (<= ah 1) (= al 0))")
    ("J70_sos_base_al_allow_1" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (= ss 0) (= se 63) (= ah 0) (= al 0))" "(and (= ss 0) (= se 63) (= ah 0) (<= al 1))")
    ("J71_sos_prog_se_allow_64" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (>= ss 0) (<= ss se) (<= se 63)" "(and (>= ss 0) (<= ss se) (<= se 64)")
    ("J72_sos_prog_ah_allow_14" "jpeg_sos_spectral_and_table_mask_universal"
      "(>= ah 0) (<= ah 13) (>= al 0) (<= al 13)" "(>= ah 0) (<= ah 14) (>= al 0) (<= al 13)")
    ("J73_sos_prog_al_allow_14" "jpeg_sos_spectral_and_table_mask_universal"
      "(>= ah 0) (<= ah 13) (>= al 0) (<= al 13)" "(>= ah 0) (<= ah 13) (>= al 0) (<= al 14)")
    ("J74_sos_prog_drop_dc_se0" "jpeg_sos_spectral_and_table_mask_universal" "(or (> ss 0) (= se 0))" "(or (> ss 0) (<= se 1))")
    ("J75_sos_prog_drop_ac_ns1" "jpeg_sos_spectral_and_table_mask_universal" "(or (= ss 0) (= ns 1))" "(or (= ss 0) (<= ns 2))")
    ("J76_sos_prog_drop_refine_step" "jpeg_sos_spectral_and_table_mask_universal"
      "(or (= ah 0) (= ah (+ al 1)))" "(or (= ah 0) (>= ah (+ al 1)))")
    ("J77_sos_comp_allow_td4" "jpeg_sos_spectral_and_table_mask_universal"
      "((or (<= slot prev-slot) (> td 3) (> ta 3)) -9)" "((or (<= slot prev-slot) (> td 4) (> ta 3)) -9)")
    ("J78_sos_comp_allow_ta4" "jpeg_sos_spectral_and_table_mask_universal"
      "((or (<= slot prev-slot) (> td 3) (> ta 3)) -9)" "((or (<= slot prev-slot) (> td 3) (> ta 4)) -9)")
    ("J79_sos_comp_drop_need_dc" "jpeg_sos_spectral_and_table_mask_universal"
      "((and need-dc (not (mask-has? dc-m td))) -9)" "((and nil (not (mask-has? dc-m td))) -9)")
    ("J80_sos_comp_drop_need_ac" "jpeg_sos_spectral_and_table_mask_universal"
      "((and need-ac (not (mask-has? ac-m ta))) -9)" "((and nil (not (mask-has? ac-m ta))) -9)")
    ("J81_scan_allow_rst_no_dri" "witness_dri_rst_sequence_and_byte_stuffing"
      "((and (>= b2 208) (<= b2 215))\n            (if (or (and (= dri 0) (not allow-rst-no-dri)) (not (= (- b2 208) exp-rst)))"
      "((and (>= b2 208) (<= b2 215))\n            (if (not (= (- b2 208) exp-rst))")
    ("J82_scan_drop_rst_seq" "witness_dri_rst_sequence_and_byte_stuffing"
      "((and (>= b2 208) (<= b2 215))\n            (if (or (and (= dri 0) (not allow-rst-no-dri)) (not (= (- b2 208) exp-rst)))"
      "((and (>= b2 208) (<= b2 215))\n            (if (and (= dri 0) (not allow-rst-no-dri))")
    ("J83_scan_allow_unstuffed_01" "witness_all_14_error_codes_pinned"
      "((= b2 0)\n            (scan-entropy-loop buf (+ i 2) end dri allow-rst-no-dri exp-rst 1 (- rem 1)))"
      "((or (= b2 0) (= b2 1))\n            (scan-entropy-loop buf (+ i 2) end dri allow-rst-no-dri exp-rst 1 (- rem 1)))")
    ("J84_app_meta_budget_drop" "witness_trailing_polyglot_and_meta_budget"
      "(if (or (< nmb 0) (> nmb max-meta)) -12 nmb)))))))" "(if (< nmb 0) -12 nmb)))))))")
    ("J85_app_drop_app0" "witness_trailing_polyglot_and_meta_budget"
      "(or (and (>= m 224) (<= m 239)) (= m 254)))" "(or (and (>= m 225) (<= m 239)) (= m 254)))")
    ("J86_illegal_marker_err_m3" "witness_all_14_error_codes_pinned"
      "(t (meta-fail meta -13))))))))" "(t (meta-fail meta -3))))))))")
    ("J87_mjpeg_flag_ignored" "witness_mjpeg_default_dht_and_fill_bytes"
      "(eff-dc (if (flag-set? flags 8) (mask-set (mask-set dc-m 0) 1) dc-m))" "(eff-dc dc-m)")
    ("J88_enc_size_145" "jpeg_encode_1x1_size_and_error_safety_universal"
      "(def jpeg-encode-1x1-gray-size () -> i64 146)" "(def jpeg-encode-1x1-gray-size () -> i64 145)")
    ("J89_enc_check_allow_neg" "jpeg_encode_1x1_size_and_error_safety_universal"
      "(if (and (>= gray 0) (<= gray 255) (check-span dst-len wp 146)) 146 -14))"
      "(if (and (>= gray -1) (<= gray 255) (check-span dst-len wp 146)) 146 -14))")
    ("J90_enc_check_allow_256" "jpeg_encode_1x1_size_and_error_safety_universal"
      "(if (and (>= gray 0) (<= gray 255) (check-span dst-len wp 146)) 146 -14))"
      "(if (and (>= gray 0) (<= gray 256) (check-span dst-len wp 146)) 146 -14))")
    ("J91_enc_check_span_145" "jpeg_encode_1x1_size_and_error_safety_universal"
      "(if (and (>= gray 0) (<= gray 255) (check-span dst-len wp 146)) 146 -14))"
      "(if (and (>= gray 0) (<= gray 255) (check-span dst-len wp 145)) 146 -14))")
    ("J92_enc_check_err_m1" "jpeg_encode_1x1_size_and_error_safety_universal"
      "(if (and (>= gray 0) (<= gray 255) (check-span dst-len wp 146)) 146 -14))"
      "(if (and (>= gray 0) (<= gray 255) (check-span dst-len wp 146)) 146 -1))")
    ("J93_enc_entropy_dc0_ff" "jpeg_encode_1x1_entropy_no_ff_universal" "(if (= dc 0)\n        32895" "(if (= dc 0)\n        65535")
    ("J94_enc_soi_corrupt" "witness_encode_1x1_baseline_roundtrip_and_hygiene"
      "(put-u8 (put-u8 dst wp 255) (+ wp 1) 216))" "(put-u8 (put-u8 dst wp 255) (+ wp 1) 215))")
    ("J95_enc_eoi_corrupt" "witness_encode_1x1_baseline_roundtrip_and_hygiene"
      "(+ wp 144) 255) (+ wp 145) 217)))" "(+ wp 144) 255) (+ wp 145) 216)))")
    ("J96_prog_scans_no_inc" "witness_progressive_sof2_multiscan_and_max_scans"
      "(put-i64 meta 5 (+ scans 1))" "(put-i64 meta 5 scans)")
    ("J97_cmyk_flag_bit8" "witness_sof_mcu_budget_and_12bit_cmyk_flags"
      "(and (flag-set? flags 4) (= comps 4)))))" "(and (flag-set? flags 8) (= comps 4)))))")
    ("J98_meta_fail_slot10_0" "witness_error_meta_clearing_end_to_end"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 -1 -1))" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1 0 -1))")
    ("J99_dri_allow_len3" "witness_dri_rst_sequence_and_byte_stuffing" "((not (= sl 4)) -11)" "((< sl 3) -11)")
    ("J100_dqt_nonzero_never_zero" "witness_dqt_zero_and_dht_kraft_cve"
      "((= (if (= step 1) (get-u8 buf i) (be16 buf i)) 0) nil)" "((= (if (= step 1) (get-u8 buf i) (be16 buf i)) 256) nil)")
    ("J101_dht_dc_sym_allow_12_8bit" "jpeg_dht_symbol_sum_and_kraft_universal" "((<= sym 11) 0)" "((<= sym 12) 0)")
    ("J102_dht_ac_sym_allow_0x10" "jpeg_dht_symbol_sum_and_kraft_universal" "((= ssss 0) (if allow-eob 2 -8))" "((= ssss 0) 2)")
    ("J103_dht_ac_sym_allow_0x0b_8bit" "jpeg_dht_symbol_sum_and_kraft_universal" "((<= ssss 10) 0)" "((<= ssss 11) 0)")
    ("J104_dht_sof0_allow_th2" "jpeg_dht_symbol_sum_and_kraft_universal"
      "(if (or (> tc 1) (> th 3) (and is-sof0 (> th 1)))" "(if (or (> tc 1) (> th 3) (and is-sof0 (> th 2)))")
    ("J105_sof0_allow_pre_ac_th3" "jpeg_sof_mode_and_policy_gating_universal"
      "(mask-has? ac-m 2) (mask-has? ac-m 3))) -8)" "(mask-has? ac-m 2) nil)) -8)")
    ("J106_sos_drop_decl_order" "jpeg_sos_spectral_and_table_mask_universal"
      "((or (<= slot prev-slot) (> td 3) (> ta 3)) -9)" "((or (< slot 0) (> td 3) (> ta 3)) -9)")
    ("J107_ecs_allow_empty" "jpeg_sos_spectral_and_table_mask_universal"
      "(if (and (< (+ scan-start 1) end) (= (get-u8 buf (+ scan-start 1)) 0))" "(if (< (+ scan-start 1) end)")
    ("J108_prog_allow_ac_before_dc" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (mask-subset? cmask dc-init)\n            (or (= ah 0) (mask-subset? cmask ac-init))))))"
      "(and t\n            (or (= ah 0) (mask-subset? cmask ac-init))))))")
    ("J109_prog_allow_dup_dc_init" "jpeg_sos_spectral_and_table_mask_universal" "(not (masks-overlap? cmask dc-init))" "t")
    ("J110_sof0_allow_missing_comp_eoi" "witness_t81_sos_and_ecs_hardening"
      "((and (= sof-m 192) (not (= scanned-m (all-comps-mask comps)))) (meta-fail meta -9))"
      "((and (= sof-m 192) (= scanned-m 0)) (meta-fail meta -9))")
    ("J111_dqt_pq1_after_sof0" "witness_t81_precision_dqt_and_dht_hardening"
      "(let ((allow-pq1 (and (flag-set? flags 32) (or (= sof-m 0) (= sof-12 1)))))" "(let ((allow-pq1 (flag-set? flags 32)))")
    ("J112_prog_allow_acref_before_init" "witness_t81_progressive_scan_order_hardening"
      "(or (= ah 0) (mask-subset? cmask ac-init))))))" "(or (>= ah 0) (mask-subset? cmask ac-init))))))")
    ("J113_sof0_allow_pre_eobrun" "jpeg_sof_mode_and_policy_gating_universal"
      "((and (= m 192) (= seen-eob-dht 1)) -8)" "((and (= m 192) (= seen-eob-dht 2)) -8)")
    ("J114_sof0_allow_pre_th23" "jpeg_sof_mode_and_policy_gating_universal"
      "(or (mask-has? dc-m 2) (mask-has? dc-m 3)" "(or nil (mask-has? dc-m 3)")
    ("J115_sof0_allow_dup_comp_scan" "witness_t81_sos_and_ecs_hardening"
      "((and (= sof-m 192) (masks-overlap? scanned-m cmask)) -9)" "((and (= sof-m 192) nil) -9)")
    ("J116_prog_dcref_require_dc_dht" "witness_t81_progressive_scan_order_hardening"
      "(need-dc (and (= ss 0) (= ah 0)))" "(need-dc (= ss 0))")
    ("J117_prog_allow_dc_bp_skip" "jpeg_sos_spectral_and_table_mask_universal"
      "(and (mask-subset? cmask dc-init) (dc-al-match-mask? dc-al cmask ah))))" "(mask-subset? cmask dc-init)))"))))
