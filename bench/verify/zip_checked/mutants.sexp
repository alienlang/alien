(suite
  (name "zip_checked")
  (source "lib/checked_mods/zip_checked.aln")
  (roots-file "bench/verify/zip_checked/zip_roots.txt")
  (roots-module "ZipCheckedExtracted")
  (extracted-mod "ZipCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/zip_checked/ZipCheckedProof.lean")
  (mutants (
    ("Z01_flags_lo_m1" "zip_flags_bounds_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("Z02_flags_hi_32" "zip_flags_bounds_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("Z03_flag_const_zip64" "zip_flags_bounds_exact" "(def FLAG-ALLOW-ZIP64 () -> i64 1)" "(def FLAG-ALLOW-ZIP64 () -> i64 2)")
    ("Z04_flag_const_preamble" "zip_flags_bounds_exact"
      "(def FLAG-ALLOW-PREAMBLE () -> i64 2)" "(def FLAG-ALLOW-PREAMBLE () -> i64 4)")
    ("Z05_flag_const_data_desc" "zip_flags_bounds_exact"
      "(def FLAG-ALLOW-DATA-DESC () -> i64 4)" "(def FLAG-ALLOW-DATA-DESC () -> i64 8)")
    ("Z06_flag_const_stored_only" "zip_flags_bounds_exact"
      "(def FLAG-STORED-ONLY () -> i64 8)" "(def FLAG-STORED-ONLY () -> i64 16)")
    ("Z07_flag_const_symlinks" "zip_flags_bounds_exact"
      "(def FLAG-ALLOW-SYMLINKS () -> i64 16)" "(def FLAG-ALLOW-SYMLINKS () -> i64 32)")
    ("Z08_add_bounded_no_ovf" "zip_fixnum61_bounds_safe"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))" "(if (or (< a 0) (< b 0) (> a (max-fixnum))) -1 (+ a b))")
    ("Z09_read_u64_top_17" "zip_fixnum61_bounds_safe" "(if (>= top 16)" "(if (>= top 17)")
    ("Z10_meta_rc_guard_11" "zip_meta_fail_and_undersized_hygiene"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 11) -1 (get-i64 meta 0))")
    ("Z11_meta_write_guard_11" "zip_meta_fail_and_undersized_hygiene"
      "(if (< (i64-vec-len meta) 10)\n      meta" "(if (< (i64-vec-len meta) 11)\n      meta")
    ("Z12_meta_fail_stale_slot1" "witness_err_neg1_and_neg2_args_eocd_trailing"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("Z13_meta_fail_stale_slot9" "witness_err_neg12_and_neg13_zip_bombs"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 0)")
    ("Z14_meta_new_len9" "zip_wrapper_propagation_exact" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("Z15_valid_p_ge_neg1" "zip_wrapper_propagation_exact"
      "(>= (zip-validate-archive buf start end flags max-entries max-total-uncomp max-ratio) 0)"
      "(>= (zip-validate-archive buf start end flags max-entries max-total-uncomp max-ratio) -1)")
    ("Z16_bounds_allow_oob1" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(and (>= n 0) (>= start 0) (<= start end) (<= end n))" "(and (>= n 0) (>= start 0) (<= start end) (<= end (+ n 1)))")
    ("Z17_max_entries_allow_0" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< max-entries 1) (> max-entries 65536)" "(< max-entries 0) (> max-entries 65536)")
    ("Z18_max_entries_allow_65537" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< max-entries 1) (> max-entries 65536)" "(< max-entries 1) (> max-entries 65537)")
    ("Z19_max_total_allow_neg" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< max-total-uncomp 0) (> max-total-uncomp (max-fixnum))" "(< max-total-uncomp -1) (> max-total-uncomp (max-fixnum))")
    ("Z20_max_ratio_allow_neg" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< max-total-uncomp 0) (> max-total-uncomp (max-fixnum))\n           (< max-ratio 0) (> max-ratio 1048576)"
      "(< max-total-uncomp 0) (> max-total-uncomp (max-fixnum))\n           (< max-ratio -1) (> max-ratio 1048576)")
    ("Z21_max_ratio_allow_hi" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< max-total-uncomp 0) (> max-total-uncomp (max-fixnum))\n           (< max-ratio 0) (> max-ratio 1048576)"
      "(< max-total-uncomp 0) (> max-total-uncomp (max-fixnum))\n           (< max-ratio 0) (> max-ratio 1048577)")
    ("Z22_entry_hdr_cd_pos_oob" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< cd-pos cd-off-limit) (> cd-pos cd-end))" "(< cd-pos cd-off-limit) (> cd-pos (+ cd-end 1)))")
    ("Z23_entry_hdr_max_ratio_hi" "zip_validate_bad_args_and_undersized_meta_rejected"
      "(< max-ratio 0) (> max-ratio 1048576)\n             (< (i64-vec-len meta) 10)\n             (< cd-off-limit 0)"
      "(< max-ratio 0) (> max-ratio 1048577)\n             (< (i64-vec-len meta) 10)\n             (< cd-off-limit 0)")
    ("Z24_find_eocd_min_23" "witness_err_neg1_and_neg2_args_eocd_trailing" "(if (< span 22)\n      -2" "(if (< span 23)\n      -2")
    ("Z25_eocd_sentinel_cd_off_0" "witness_err_neg1_and_neg2_args_eocd_trailing" "(= cd-off 4294967295)" "(= cd-off 0)")
    ("Z26_eocd_sentinel_dent_0" "witness_err_neg1_and_neg2_args_eocd_trailing" "(= d-ent 65535)" "(= d-ent 0)")
    ("Z27_eocd_max_comment_0" "witness_err_neg1_and_neg2_args_eocd_trailing"
      "(lim (if (> max-c 65535) 65535 max-c))" "(lim (if (> max-c 0) 0 max-c))")
    ("Z28_eocd_multidisk_err_neg3" "witness_err_neg1_and_neg2_args_eocd_trailing"
      "((or (not (= disk 0)) (not (= cd-disk 0)) (not (= d-ent t-ent)))\n             (meta-fail meta -2))"
      "((or (not (= disk 0)) (not (= cd-disk 0)) (not (= d-ent t-ent)))\n             (meta-fail meta -3))")
    ("Z29_eocd_not_found_err_neg3" "zip_eocd_bounds_and_janus_preamble_gate"
      "(if (or (< eocd-off 0) (comment-has-eocd-sig? buf start eocd-off span))\n        (meta-fail meta -2)"
      "(if (or (< eocd-off 0) (comment-has-eocd-sig? buf start eocd-off span))\n        (meta-fail meta -3)")
    ("Z30_z64_sentinel_noflag_err_neg2" "witness_err_neg3_and_valid_zip64"
      "((and has-sent (not (flag-set? flags 1))) (meta-fail meta -3))" "((and has-sent (not (flag-set? flags 1))) (meta-fail meta -2))")
    ("Z31_z64_eocd_rec_sz_45" "witness_err_neg3_and_valid_zip64"
      "(z-end (if (< rec-sz 44) -1 (add-bounded z64-off (add-bounded 12 rec-sz))))"
      "(z-end (if (< rec-sz 45) -1 (add-bounded z64-off (add-bounded 12 rec-sz))))")
    ("Z32_z64_loc_sig_corrupt" "witness_err_neg3_and_valid_zip64"
      "(and (>= eocd-off 20) (= (read-u32 buf (+ start (- eocd-off 20))) 117853008))"
      "(and (>= eocd-off 20) (= (read-u32 buf (+ start (- eocd-off 20))) 117853009))")
    ("Z33_z64_eocd_sig_corrupt" "witness_err_neg3_and_valid_zip64"
      "((or (not (= sig 101075792)) (not (= z-end loc-off))" "((or (not (= sig 101075793)) (not (= z-end loc-off))")
    ("Z34_z64_loc_oob_err_neg2" "witness_err_neg3_and_valid_zip64"
      "(< z64-off 0) (>= z64-off loc-off) (< (- loc-off z64-off) 56))\n           (meta-fail meta -3))"
      "(< z64-off 0) (>= z64-off loc-off) (< (- loc-off z64-off) 56))\n           (meta-fail meta -2))")
    ("Z35_z64_lfh_extra_dsz_17" "witness_err_neg3_and_valid_zip64"
      "(if (< dsz 16)\n               -3\n               (let ((lu (read-u64-safe buf ds))\n                     (lc (read-u64-safe buf (+ ds 8))))\n                 (cond\n                   ((or (< lu 0) (< lc 0)) -3)\n                   ((or (and (not (= lruncomp 4294967295)) (not (= lu lruncomp)))\n                        (and (not (= lrcomp 4294967295)) (not (= lc lrcomp))))\n                    -3)\n                   ((and (= lcrc cd-crc) (= lc cd-comp) (= lu cd-uncomp)) data-end)"
      "(if (< dsz 17)\n               -3\n               (let ((lu (read-u64-safe buf ds))\n                     (lc (read-u64-safe buf (+ ds 8))))\n                 (cond\n                   ((or (< lu 0) (< lc 0)) -3)\n                   ((or (and (not (= lruncomp 4294967295)) (not (= lu lruncomp)))\n                        (and (not (= lrcomp 4294967295)) (not (= lc lrcomp))))\n                    -3)\n                   ((and (= lcrc cd-crc) (= lc cd-comp) (= lu cd-uncomp)) data-end)")
    ("Z36_z64_feature_bit_0" "witness_err_neg3_and_valid_zip64"
      "(t (meta-write meta 0 zte zcoff zcsz eocd-off z64-off 0 0 0 1)))))))))"
      "(t (meta-write meta 0 zte zcoff zcsz eocd-off z64-off 0 0 0 0)))))))))")
    ("Z37_janus_cd_sum_err_neg5" "zip_eocd_bounds_and_janus_preamble_gate"
      "((or (< cd-sum 0) (not (= cd-sum cd-end))) (meta-fail meta -4))"
      "((or (< cd-sum 0) (not (= cd-sum cd-end))) (meta-fail meta -5))")
    ("Z38_janus_entry_min_allow" "zip_eocd_bounds_and_janus_preamble_gate"
      "(if (= idx 0) (if (flag-set? flags 2) 0 -1) prev-end)" "(if (= idx 0) 0 prev-end)")
    ("Z39_janus_finish_err_neg12" "zip_eocd_bounds_and_janus_preamble_gate"
      "((and (= min-lfh-off -1) (> lfh-off 0)) (meta-fail meta -4))" "((and (= min-lfh-off -1) (> lfh-off 0)) (meta-fail meta -12))")
    ("Z40_janus_feature_bit_drop" "witness_err_neg4_janus_preamble"
      "(f0 (if (and (= idx 0) (> lfh-off 0)) (set-flag-bit fseen 2) fseen))" "(f0 fseen)")
    ("Z41_janus_pick_first_lfh_0" "witness_err_neg4_janus_preamble" "(if (= idx 0) lfh-off first-lfh)" "(if (= idx 0) 0 first-lfh)")
    ("Z42_cd_bad_sig_err_neg6" "witness_err_neg5_cd_malformed"
      "((not (= sig 33639248)) (meta-fail meta -5))" "((not (= sig 33639248)) (meta-fail meta -6))")
    ("Z43_cd_bad_sig_allow" "witness_err_neg5_cd_malformed"
      "((not (= sig 33639248)) (meta-fail meta -5))" "(nil (meta-fail meta -5))")
    ("Z44_cd_zero_ent_nonzero_sz_ok" "witness_err_neg5_cd_malformed"
      "((not (= cd-sz 0)) (meta-fail meta -5))" "(nil (meta-fail meta -5))")
    ("Z45_cd_multidisk_allow" "witness_err_neg5_cd_malformed"
      "(if (not (= raw-disk 0))\n           (meta-fail meta -5)" "(if nil\n           (meta-fail meta -5)")
    ("Z46_lfh_oob_err_neg5" "zip_lfh_cd_cross_validation_impossibility"
      "(if (or (< lfh-off 0) (> lfh-off cd-off-limit) (< (- cd-off-limit lfh-off) 30))\n      -6"
      "(if (or (< lfh-off 0) (> lfh-off cd-off-limit) (< (- cd-off-limit lfh-off) 30))\n      -5")
    ("Z47_lfh_bad_sig_err_neg7" "zip_lfh_cd_cross_validation_impossibility"
      "((not (= lsig 67324752)) -6)" "((not (= lsig 67324752)) -7)")
    ("Z48_lfh_hdr_over_cd_err_neg7" "witness_err_neg6_lfh_malformed"
      "((> hdr-tot (- cd-off-limit lfh-off)) -6)" "((> hdr-tot (- cd-off-limit lfh-off)) -7)")
    ("Z49_lfh_gpbf_mismatch_allow" "zip_lfh_cd_cross_validation_impossibility"
      "((or (not (= lgpbf cd-gpbf))\n               (not (= lmethod cd-method))" "((or nil\n               (not (= lmethod cd-method))")
    ("Z50_lfh_method_mismatch_allow" "zip_lfh_cd_cross_validation_impossibility"
      "(not (= lmethod cd-method))\n               (not (= lnlen cd-nlen))" "nil\n               (not (= lnlen cd-nlen))")
    ("Z51_lfh_nlen_mismatch_allow" "zip_lfh_cd_cross_validation_impossibility"
      "(not (= lnlen cd-nlen))\n               (not (slice-eq? buf (+ labs 30) cd-name-abs cd-nlen)))"
      "nil\n               (not (slice-eq? buf (+ labs 30) cd-name-abs cd-nlen)))")
    ("Z52_lfh_name_mismatch_allow" "zip_lfh_cd_cross_validation_impossibility"
      "(not (slice-eq? buf (+ labs 30) cd-name-abs cd-nlen)))" "nil)")
    ("Z53_lfh_crc_mismatch_allow" "zip_lfh_cd_cross_validation_impossibility"
      "((and (= lcrc cd-crc) (= lrcomp cd-comp) (= lruncomp cd-uncomp)) data-end)"
      "((and (= lrcomp cd-comp) (= lruncomp cd-uncomp)) data-end)")
    ("Z54_lfh_comp_mismatch_allow" "zip_lfh_cd_cross_validation_impossibility"
      "((and (= lcrc cd-crc) (= lrcomp cd-comp) (= lruncomp cd-uncomp)) data-end)"
      "((and (= lcrc cd-crc) (= lruncomp cd-uncomp)) data-end)")
    ("Z55_dd_mismatch_allow" "witness_err_neg7_and_data_desc_cross_validation"
      "((and (= dcrc cd-crc) (= dcomp cd-comp) (= duncomp cd-uncomp)) (+ body need))"
      "((and (= dcomp cd-comp) (= duncomp cd-uncomp)) (+ body need))")
    ("Z56_dd_feature_bit_drop" "witness_err_neg7_and_data_desc_cross_validation"
      "(f1 (if (flag-set? gpbf 8) (set-flag-bit f0 4) f0))" "(f1 f0)")
    ("Z57_gpbf_enc_mask_drop_bit0" "zip_gpbf_and_unix_mode_gates"
      "((not (= (fxand gpbf 8257) 0)) -8)" "((not (= (fxand gpbf 8256) 0)) -8)")
    ("Z58_gpbf_enc_err_neg9" "zip_gpbf_and_unix_mode_gates"
      "((not (= (fxand gpbf 8257) 0)) -8)" "((not (= (fxand gpbf 8257) 0)) -9)")
    ("Z59_gpbf_dd_noflag_allow" "zip_gpbf_and_unix_mode_gates"
      "((and (flag-set? gpbf 8) (not (flag-set? flags 4))) -8)" "((and (flag-set? gpbf 8) (not (flag-set? flags 4))) 0)")
    ("Z60_method_stored_comp_ne_uncomp" "zip_stored_comp_eq_uncomp_and_method_gate"
      "((= method 0) (if (= comp uncomp) 0 -9))" "((= method 0) 0)")
    ("Z61_method_stored_only_ignore" "zip_stored_comp_eq_uncomp_and_method_gate"
      "((and (= method 8) (not (flag-set? flags 8))) 0)" "((= method 8) 0)")
    ("Z62_method_allow_bzip2" "zip_stored_comp_eq_uncomp_and_method_gate"
      "((and (= method 8) (not (flag-set? flags 8))) 0)\n      (t -9)))"
      "((and (= method 8) (not (flag-set? flags 8))) 0)\n      ((= method 12) 0)\n      (t -9)))")
    ("Z63_deflate_feature_bit_drop" "witness_err_neg8_and_neg9_gpbf_encryption_method"
      "(f2 (if (= method 8) (set-flag-bit f1 8) f1)))" "(f2 f1))")
    ("Z64_path_allow_ctl_31" "zip_path_safe_rejects_zip_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 31) (= b 127) (= b 92) (= b 58))")
    ("Z65_path_allow_del_127" "zip_path_safe_rejects_zip_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 32) (= b 128) (= b 92) (= b 58))")
    ("Z66_path_allow_backslash" "zip_path_safe_rejects_zip_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 32) (= b 127) (= b 93) (= b 58))")
    ("Z67_path_allow_colon" "zip_path_safe_rejects_zip_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 32) (= b 127) (= b 92) (= b 59))")
    ("Z68_path_allow_leading_slash" "zip_path_safe_rejects_zip_slip"
      "((= b 47) (if (= st 3) 0 -1))" "((= b 47) (if (>= st 0) 0 -1))")
    ("Z69_path_allow_dotdot" "witness_err_neg10_zip_slip"
      "((= b 46) (cond ((= st 0) 1) ((= st 1) 2) (t 3)))" "((= b 46) (cond ((= st 0) 1) ((= st 1) 3) (t 3)))")
    ("Z70_path_max_len_4097" "zip_path_safe_rejects_zip_slip"
      "((or (<= plen 0) (> plen 4096) (not (check-span (u8-vec-len buf) pos plen))) nil)"
      "((or (<= plen 0) (> plen 4097) (not (check-span (u8-vec-len buf) pos plen))) nil)")
    ("Z71_dir_allow_nonzero_size" "zip_path_safe_rejects_zip_slip"
      "((and (= (get-u8 buf (+ pos (- nlen 1))) 47) (or (> comp 0) (> uncomp 0))) nil)"
      "((and (= (get-u8 buf (+ pos (- nlen 1))) 47) (and (> comp 0) (> uncomp 0))) nil)")
    ("Z72_path_err_neg11" "witness_err_neg10_zip_slip"
      "((not (entry-name-safe? buf (+ cabs 46) nlen comp uncomp)) (meta-fail meta -10))"
      "((not (entry-name-safe? buf (+ cabs 46) nlen comp uncomp)) (meta-fail meta -11))")
    ("Z73_unix_symlink_always_ok" "zip_gpbf_and_unix_mode_gates" "((= ftype 40960) (flag-set? flags 16))" "((= ftype 40960) t)")
    ("Z74_unix_special_mode_allow" "zip_gpbf_and_unix_mode_gates"
      "((= ftype 40960) (flag-set? flags 16))\n        (t nil))))" "((= ftype 40960) (flag-set? flags 16))\n        (t (not nil)))))")
    ("Z75_unix_mode_err_neg10" "witness_err_neg11_unix_symlink_and_special"
      "((not (unix-mode-ok? ext-attr flags)) (meta-fail meta -11))" "((not (unix-mode-ok? ext-attr flags)) (meta-fail meta -10))")
    ("Z76_symlink_feature_bit_drop" "witness_err_neg11_unix_symlink_and_special"
      "(if (unix-symlink? ext-attr) (set-flag-bit f2 16) f2)" "f2")
    ("Z77_overlap_lfh_err_neg13" "zip_overlapping_lfh_impossibility"
      "((and (> min-lfh-off 0) (< lfh-off min-lfh-off)) (meta-fail meta -12))"
      "((and (> min-lfh-off 0) (< lfh-off min-lfh-off)) (meta-fail meta -13))")
    ("Z78_overlap_min_lfh_0" "zip_overlapping_lfh_impossibility"
      "(if (= idx 0) (if (flag-set? flags 2) 0 -1) prev-end)" "(if (= idx 0) (if (flag-set? flags 2) 0 -1) 0)")
    ("Z79_ratio_comp0_uncomp_pos_allow" "zip_ratio_exceeded_overflow_free_exact"
      "((and (= comp 0) (> uncomp 0)) t)" "((and (= comp 0) (> uncomp 0)) nil)")
    ("Z80_ratio_drop_remainder" "zip_ratio_exceeded_overflow_free_exact" "(or (> q comp) (and (= q comp) (> r 0)))" "(> q comp)")
    ("Z81_max_entries_off_by_one" "witness_err_neg12_and_neg13_zip_bombs"
      "((> t-ent max-entries) (meta-fail meta -13))" "((> t-ent (+ max-entries 1)) (meta-fail meta -13))")
    ("Z82_ratio_err_neg12" "witness_err_neg12_and_neg13_zip_bombs"
      "((ratio-exceeded? comp uncomp max-ratio) (meta-fail meta -13))" "((ratio-exceeded? comp uncomp max-ratio) (meta-fail meta -12))")
    ("Z83_caps_mono_entries_eq" "zip_caps_monotonicity"
      "((> t-ent max-entries) (meta-fail meta -13))" "((not (= t-ent max-entries)) (meta-fail meta -13))")
    ("Z84_write_u16_hi_byte_0" "zip_le_int_and_crc32_bounds"
      "(def- write-u16 ((dst !u8-vec) (wp i64) (v i64)) -> !u8-vec\n    (put-u8 (put-u8 dst wp (fxand v 255)) (+ wp 1) (fxand (fxshr v 8) 255)))"
      "(def- write-u16 ((dst !u8-vec) (wp i64) (v i64)) -> !u8-vec\n    (put-u8 (put-u8 dst wp (fxand v 255)) (+ wp 1) 0))")
    ("Z85_crc32_oob_return_0" "zip_le_int_and_crc32_bounds"
      "(if (not (check-span (u8-vec-len buf) pos slen))\n      -1" "(if (not (check-span (u8-vec-len buf) pos slen))\n      0")
    ("Z86_crc32_poly_corrupt" "witness_err_neg14_entry_inspect_and_stored_roundtrip"
      "(if (= (fxand c 1) 1) (fxxor (fxshr c 1) 3988292384) (fxshr c 1))"
      "(if (= (fxand c 1) 1) (fxxor (fxshr c 1) 3988292385) (fxshr c 1))")
    ("Z87_enc_stored_lfh_size_29" "zip_encoders_error_leave_dst_untouched"
      "(add-bounded (+ 30 name-len) data-len)" "(add-bounded (+ 29 name-len) data-len)")
    ("Z88_enc_single_arch_size_21" "zip_encoders_error_leave_dst_untouched"
      "(add-bounded lfh-sz (+ (+ 46 name-len) 22))" "(add-bounded lfh-sz (+ (+ 46 name-len) 21))")
    ("Z89_enc_stored_check_err_neg1" "zip_encoders_error_leave_dst_untouched"
      "(not (entry-name-safe? name name-pos name-len data-len data-len)))\n         -14)\n        (t need))))\n\n  ;; Zero-alloc STORED Local"
      "(not (entry-name-safe? name name-pos name-len data-len data-len)))\n         -1)\n        (t need))))\n\n  ;; Zero-alloc STORED Local")
    ("Z90_enc_stored_touch_dst_on_err" "zip_encoders_error_leave_dst_untouched"
      "crc32 (u8-vec-len dst) dst-off)\n           0)\n      dst\n      (let* ((eff-crc (if (= crc32 -1) (zip-crc32 data data-pos data-len) crc32))\n             ((d0"
      "crc32 (u8-vec-len dst) dst-off)\n           0)\n      (put-u8 dst dst-off 0)\n      (let* ((eff-crc (if (= crc32 -1) (zip-crc32 data data-pos data-len) crc32))\n             ((d0")
    ("Z91_enc_single_check_err_neg1" "zip_encoders_error_leave_dst_untouched"
      "(not (entry-name-safe? name name-pos name-len data-len data-len)))\n         -14)\n        (t need))))\n\n  ;; Zero-alloc minimal"
      "(not (entry-name-safe? name name-pos name-len data-len data-len)))\n         -1)\n        (t need))))\n\n  ;; Zero-alloc minimal")
    ("Z92_enc_single_touch_dst_on_err" "zip_encoders_error_leave_dst_untouched"
      "crc32 (u8-vec-len dst) dst-off)\n           0)\n      dst\n      (let* ((eff-crc (if (= crc32 -1) (zip-crc32 data data-pos data-len) crc32))\n             (lfh-sz"
      "crc32 (u8-vec-len dst) dst-off)\n           0)\n      (put-u8 dst dst-off 0)\n      (let* ((eff-crc (if (= crc32 -1) (zip-crc32 data data-pos data-len) crc32))\n             (lfh-sz")
    ("Z93_janus_inter_lfh_gap_allow" "zip_eocd_bounds_and_janus_preamble_gate"
      "((and (> min-lfh-off 0) (> lfh-off min-lfh-off)) (meta-fail meta -4))" "(nil (meta-fail meta -4))")
    ("Z94_janus_lfh_to_cd_gap_allow" "zip_eocd_bounds_and_janus_preamble_gate"
      "((not (= prev-end cd-off)) (meta-fail meta -4))" "(nil (meta-fail meta -4))")
    ("Z95_eocd_comment_sig_allow" "zip_eocd_bounds_and_janus_preamble_gate"
      "(if (or (< eocd-off 0) (comment-has-eocd-sig? buf start eocd-off span))" "(if (< eocd-off 0)")
    ("Z96_extra_7075_allow" "zip_extra_tlv_and_eocd_comment_hardening"
      "((or (= hid 28789) (= hid 25461)) -10)" "((= hid 25461) -10)")
    ("Z97_extra_6375_allow" "zip_extra_tlv_and_eocd_comment_hardening"
      "((or (= hid 28789) (= hid 25461)) -10)" "((= hid 28789) -10)")
    ("Z98_extra_dup_z64_allow" "zip_extra_tlv_and_eocd_comment_hardening"
      "(if (>= zpos 0)\n              -3" "(if nil\n              -3")
    ("Z99_extra_trunc_tail_allow" "zip_extra_tlv_and_eocd_comment_hardening"
      "((< (- ex-end pos) 4) -3)" "((< (- ex-end pos) 4) zpos)")
    ("Z100_symlink_deflate_allow" "zip_gpbf_and_unix_mode_gates" "((not (= method 0)) -11)" "(nil -11)")
    ("Z101_symlink_target_zipslip_allow" "zip_gpbf_and_unix_mode_gates"
      "((not (zip-path-safe? buf (+ start data-off) comp)) -10)" "(nil -10)")
    ("Z102_enc_lfh_cap_sentinel" "zip_encoders_error_leave_dst_untouched"
      "(if (or (< name-len 1) (> name-len 4096) (< data-len 0) (> data-len 4294967294))"
      "(if (or (< name-len 1) (> name-len 4096) (< data-len 0) (> data-len 4294967295))")
    ("Z103_z64_loc_noflag_cd_sum_bypass" "zip_eocd_bounds_and_janus_preamble_gate"
      "((and (not (flag-set? flags 1)) has-loc) (meta-fail meta -3))"
      "((and (not (flag-set? flags 1)) has-loc (not (= (add-bounded cd-off cd-sz) eocd-off))) (meta-fail meta -3))")
    ("Z104_eocd_sig_skip_straddle_22" "zip_extra_tlv_and_eocd_comment_hardening"
      "(let ((tail (- span (+ eocd-off 1))))\n      (if (< tail 4)\n        nil\n        (comment-has-eocd-sig-loop buf (+ start (+ eocd-off 1)) (- tail 3))))"
      "(let ((tail (- span (+ eocd-off 22))))\n      (if (< tail 4)\n        nil\n        (comment-has-eocd-sig-loop buf (+ start (+ eocd-off 22)) (- tail 3))))"))))
