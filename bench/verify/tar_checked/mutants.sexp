(suite
  (name "tar_checked")
  (source "lib/checked_mods/tar_checked.aln")
  (roots-file "bench/verify/tar_checked/tar_roots.txt")
  (roots-module "TarCheckedExtracted")
  (extracted-mod "TarCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/tar_checked/TarCheckedProof.lean")
  (mutants (
    ("T01_flags_lo_m1" "tar_flags_bounds_exact" "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("T02_flags_hi_16" "tar_flags_bounds_exact" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("T03_flag_const_links" "tar_flags_bounds_exact" "(def FLAG-ALLOW-LINKS () -> i64 1)" "(def FLAG-ALLOW-LINKS () -> i64 2)")
    ("T04_flag_const_pax" "tar_flags_bounds_exact" "(def FLAG-ALLOW-PAX () -> i64 2)" "(def FLAG-ALLOW-PAX () -> i64 4)")
    ("T05_flag_const_gnu" "tar_flags_bounds_exact"
      "(def FLAG-ALLOW-GNU-MAGIC () -> i64 4)" "(def FLAG-ALLOW-GNU-MAGIC () -> i64 8)")
    ("T06_flag_const_trailing" "tar_flags_bounds_exact"
      "(def FLAG-ALLOW-TRAILING () -> i64 8)" "(def FLAG-ALLOW-TRAILING () -> i64 16)")
    ("T07_meta_fail_stale_slot1" "tar_meta_fail_clears_all_slots"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1)")
    ("T08_meta_fail_stale_slot7" "tar_meta_fail_clears_all_slots"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err -1 -1 -1 -1 -1 -1 0)")
    ("T09_meta_rc_len9" "tar_meta_fail_clears_all_slots"
      "(if (< (i64-vec-len meta) 8) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("T10_meta_write_len9" "tar_meta_fail_clears_all_slots"
      "(if (< (i64-vec-len meta) 8)\n      meta" "(if (< (i64-vec-len meta) 9)\n      meta")
    ("T11_put_i64_skip_slot0" "witness_valid_empty_and_multi_entry_index"
      "(if (and (>= i 0) (< i (i64-vec-len m))) (i64-vec-set m i v) m)"
      "(if (and (>= i 1) (< i (i64-vec-len m))) (i64-vec-set m i v) m)")
    ("T12_entries_new_stride5" "witness_valid_empty_and_multi_entry_index"
      "(let ((n (* max-entries 6)))" "(let ((n (* max-entries 5)))")
    ("T13_max_entries_allow_0" "tar_validate_bad_flags_and_bounds_rejected"
      "(not (tar-flags-valid? flags))\n             (< max-entries 1) (> max-entries 65536)"
      "(not (tar-flags-valid? flags))\n             (< max-entries 0) (> max-entries 65536)")
    ("T14_max_entries_allow_65537" "tar_validate_bad_flags_and_bounds_rejected"
      "(not (tar-flags-valid? flags))\n             (< max-entries 1) (> max-entries 65536)"
      "(not (tar-flags-valid? flags))\n             (< max-entries 1) (> max-entries 65537)")
    ("T15_max_entry_allow_neg" "tar_validate_bad_flags_and_bounds_rejected"
      "(< max-entry-bytes 0) (> max-entry-bytes (max-fixnum))" "(< max-entry-bytes -1) (> max-entry-bytes (max-fixnum))")
    ("T16_max_total_allow_neg" "tar_validate_bad_flags_and_bounds_rejected"
      "(< max-total-bytes 0) (> max-total-bytes (max-fixnum))" "(< max-total-bytes -1) (> max-total-bytes (max-fixnum))")
    ("T17_bounds_reject_empty" "tar_validate_bad_flags_and_bounds_rejected"
      "(and (>= n 0) (>= start 0) (<= start end) (<= end n))" "(and (>= n 0) (>= start 0) (< start end) (<= end n))")
    ("T18_bounds_allow_oob1" "tar_validate_bad_flags_and_bounds_rejected"
      "(and (>= n 0) (>= start 0) (<= start end) (<= end n))" "(and (>= n 0) (>= start 0) (<= start end) (<= end (+ n 1)))")
    ("T19_max_entry_allow_ovf1" "tar_validate_bad_flags_and_bounds_rejected"
      "(< max-entry-bytes 0) (> max-entry-bytes (max-fixnum))" "(< max-entry-bytes 0) (> max-entry-bytes (+ (max-fixnum) 1))")
    ("T20_valid_p_ge_neg1" "tar_validate_bad_flags_and_bounds_rejected"
      "(>= (tar-validate buf start end flags max-entries max-entry-bytes max-total-bytes) 0)"
      "(>= (tar-validate buf start end flags max-entries max-entry-bytes max-total-bytes) -1)")
    ("T21_meta_new_len7" "tar_validate_bad_flags_and_bounds_rejected" "(i64-vec-make 8 -1)" "(i64-vec-make 7 -1)")
    ("T22_ceil512_exact_add512" "tar_61bit_size_rounding_safe" "(pad (if (= r 0) 0 (- 512 r)))" "(pad (if (= r 0) 512 (- 512 r)))")
    ("T23_ceil512_pad_511" "tar_61bit_size_rounding_safe" "(pad (if (= r 0) 0 (- 512 r)))" "(pad (if (= r 0) 0 (- 511 r)))")
    ("T24_add_bounded_overflow" "tar_61bit_size_rounding_safe"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))" "(if (or (< a 0) (< b 0) (> a (max-fixnum))) -1 (+ a b))")
    ("T25_path_allow_ctl_31" "tar_path_safe_rejects_tar_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 31) (= b 127) (= b 92) (= b 58))")
    ("T26_path_allow_nul_ctl" "tar_path_safe_rejects_tar_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 0) (= b 127) (= b 92) (= b 58))")
    ("T27_path_allow_del_127" "tar_path_safe_rejects_tar_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 32) (= b 128) (= b 92) (= b 58))")
    ("T28_path_allow_backslash" "tar_path_safe_rejects_tar_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 32) (= b 127) (= b 93) (= b 58))")
    ("T29_path_allow_colon" "tar_path_safe_rejects_tar_slip"
      "(or (< b 32) (= b 127) (= b 92) (= b 58))" "(or (< b 32) (= b 127) (= b 92) (= b 59))")
    ("T30_path_allow_lead_dbl_slash" "tar_path_safe_rejects_tar_slip"
      "((= b 47) (if (= st 3) 0 -1))" "((= b 47) (if (>= st 0) 0 -1))")
    ("T31_path_allow_dot_seg" "tar_path_safe_rejects_tar_slip" "((= st 0) 1)" "((= st 0) 3)")
    ("T32_path_allow_dotdot_seg" "tar_path_safe_rejects_tar_slip" "((= st 1) 2)" "((= st 1) 3)")
    ("T33_path_allow_dot_end" "tar_path_safe_rejects_tar_slip"
      "(if (<= rem 0)\n      (= st 3)" "(if (<= rem 0)\n      (or (= st 3) (= st 1))")
    ("T34_path_allow_dotdot_end" "tar_path_safe_rejects_tar_slip"
      "(if (<= rem 0)\n      (= st 3)" "(if (<= rem 0)\n      (or (= st 3) (= st 2))")
    ("T35_link_allow_dotdot_slash" "tar_path_safe_rejects_tar_slip"
      "((= b 47) (if (= st 3) 0 -1))" "((= b 47) (if (or (= st 3) (= st 2)) 0 -1))")
    ("T36_dir_allow_nonzero_size" "witness_err_neg7_tar_slip_paths"
      "((and (= tflag 53) (not (= eff-sz 0))) -7)" "((and (= tflag 53) (< eff-sz 0)) -7)")
    ("T37_link_noflag_err_neg6" "tar_symlink_hardlink_blocked_without_flag"
      "((not (flag-set? flags 1)) -8)" "((not (flag-set? flags 1)) -6)")
    ("T38_link_allow_without_flag" "tar_symlink_hardlink_blocked_without_flag"
      "((not (flag-set? flags 1)) -8)" "((not (flag-set? flags 1)) 0)")
    ("T39_link_allow_nonzero_size" "tar_symlink_hardlink_blocked_without_flag" "((not (= eff-sz 0)) -8)" "((< eff-sz 0) -8)")
    ("T40_link_allow_abs_symlink" "tar_path_safe_rejects_tar_slip"
      "(link-safe-loop buf pos 0 llen)" "(link-safe-loop buf pos 3 llen)")
    ("T41_link_allow_dotdot_end_sym" "tar_path_safe_rejects_tar_slip"
      "(if (<= rem 0)\n      (= st 3)" "(if (<= rem 0)\n      (>= st 2)")
    ("T42_link_reject_valid_sub" "witness_safe_relative_symlink_with_flag" "((= b 47) (if (= st 3) 0 -1))" "((= b 47) -1)")
    ("T43_flag_links_inverted" "witness_err_neg8_symlink_escape" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("T44_typeflag_allow_chardev" "tar_forbidden_typeflag_devices_and_gnu_blocked"
      "(or (= tflag 48) (= tflag 0) (= tflag 53))" "(or (= tflag 48) (= tflag 0) (= tflag 53) (= tflag 51))")
    ("T45_typeflag_allow_blkdev" "tar_forbidden_typeflag_devices_and_gnu_blocked"
      "(or (= tflag 48) (= tflag 0) (= tflag 53))" "(or (= tflag 48) (= tflag 0) (= tflag 53) (= tflag 52))")
    ("T46_typeflag_allow_fifo" "tar_forbidden_typeflag_devices_and_gnu_blocked"
      "(or (= tflag 48) (= tflag 0) (= tflag 53))" "(or (= tflag 48) (= tflag 0) (= tflag 53) (= tflag 54))")
    ("T47_typeflag_allow_gpax" "witness_err_neg6_devices_fifo_gnu"
      "(or (= tflag 48) (= tflag 0) (= tflag 53))" "(or (= tflag 48) (= tflag 0) (= tflag 53) (= tflag 103))")
    ("T48_typeflag_allow_gnu_L" "witness_err_neg6_devices_fifo_gnu"
      "(or (= tflag 48) (= tflag 0) (= tflag 53))" "(or (= tflag 48) (= tflag 0) (= tflag 53) (= tflag 76))")
    ("T49_typeflag_err_neg7" "tar_forbidden_typeflag_devices_and_gnu_blocked"
      "((or (< mode 0) (> mode 511)) -13)\n         (t 0)))\n      (t -6)))"
      "((or (< mode 0) (> mode 511)) -13)\n         (t 0)))\n      (t -7)))")
    ("T50_mode_allow_sticky_reg" "tar_mode_suid_sgid_sticky_forbidden"
      "(if (or (< mode 0) (> mode 511)) -13 0))" "(if (or (< mode 0) (> mode 1023)) -13 0))")
    ("T51_mode_allow_sgid_link" "tar_mode_suid_sgid_sticky_forbidden"
      "((or (< mode 0) (> mode 511)) -13)\n         (t 0)))\n      ((= tflag 120)"
      "((or (< mode 0) (> mode 2047)) -13)\n         (t 0)))\n      ((= tflag 120)")
    ("T52_mode_allow_suid_pax" "tar_mode_suid_sgid_sticky_forbidden"
      "(has-pax -9)\n         ((or (< mode 0) (> mode 511)) -13)" "(has-pax -9)\n         ((or (< mode 0) (> mode 4095)) -13)")
    ("T53_mode_err_neg6" "witness_err_neg10_neg11_neg12_neg13_caps_pad_suid"
      "(if (or (< mode 0) (> mode 511)) -13 0))" "(if (or (< mode 0) (> mode 511)) -6 0))")
    ("T54_magic_allow_gnu_noflag" "witness_err_neg3_bad_magic"
      "((and (= b5 32) (= b6 32) (= b7 0) (flag-set? flags 4)) 2)" "((and (= b5 32) (= b6 32) (= b7 0) (or (flag-set? flags 4) t)) 2)")
    ("T55_magic_reject_gnu_flag" "witness_err_neg3_bad_magic" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("T56_magic_bad_err_neg4" "witness_err_neg3_bad_magic"
      "((and (= b5 32) (= b6 32) (= b7 0) (flag-set? flags 4)) 2)\n            (t -3)"
      "((and (= b5 32) (= b6 32) (= b7 0) (flag-set? flags 4)) 2)\n            (t -4)")
    ("T57_chksum_disable_check" "tar_checksum_mismatch_rejected_neg4"
      "((not (= chk (tar-hdr-checksum buf hdr))) -4)" "((= chk -999) -4)")
    ("T58_chksum_err_neg5" "tar_checksum_mismatch_rejected_neg4"
      "((not (= chk (tar-hdr-checksum buf hdr))) -4)" "((not (= chk (tar-hdr-checksum buf hdr))) -5)")
    ("T59_chksum_init_zero_no_blank" "witness_err_neg4_bad_checksum"
      "(let ((s1 (sum-u8-4-loop buf hdr-off 256 37)))" "(let ((s1 (sum-u8-4-loop buf hdr-off 0 37)))")
    ("T60_chksum_skip_tail_89" "witness_err_neg10_max_entries"
      "(sum-u8-4-loop buf (+ hdr-off 156) s1 89)" "(sum-u8-4-loop buf (+ hdr-off 156) s1 88)")
    ("T61_octal_reject_uid0" "witness_err_neg10_max_entries"
      "(< (parse-octal-field buf (+ hdr 108) 8 nil) 0)" "(<= (parse-octal-field buf (+ hdr 108) 8 nil) 0)")
    ("T62_get_u8_skip_idx0" "witness_err_neg5_bad_octal_and_base256"
      "(if (and (>= i 0) (< i (u8-vec-len buf))) (u8-vec-ref buf i) 0)" "(if (and (> i 0) (< i (u8-vec-len buf))) (u8-vec-ref buf i) 0)")
    ("T63_pax_noflag_err_neg9" "tar_pax_forbidden_without_flag" "((not (flag-set? flags 2)) -6)" "((not (flag-set? flags 2)) -9)")
    ("T64_pax_allow_without_flag" "tar_pax_forbidden_without_flag" "((not (flag-set? flags 2)) -6)" "((not (flag-set? flags 2)) 0)")
    ("T65_pax_allow_chained" "tar_pax_forbidden_without_flag" "(has-pax -9)" "(has-pax 0)")
    ("T66_pax_chained_err_neg6" "tar_pax_forbidden_without_flag" "(has-pax -9)" "(has-pax -6)")
    ("T67_pax_key_path_corrupt" "witness_safe_pax_with_flag" "(= (get-u8 buf (+ kpos 3)) 104))" "(= (get-u8 buf (+ kpos 3)) 105))")
    ("T68_pax_allow_unknown_key" "witness_err_neg9_pax_violations" "(if (or (= kid 0)" "(if (or (= kid -1)")
    ("T69_pax_skip_val_check" "witness_err_neg9_pax_violations" "(not (validate-pax-value buf kid vpos vlen)))" "nil)")
    ("T70_pax_vpos_off_by_one" "witness_safe_pax_with_flag" "(vpos (+ eq 1))" "(vpos eq)")
    ("T71_pax_vlen_include_lf" "witness_safe_pax_with_flag" "(vlen (- (- rend 1) vpos))" "(vlen (- rend vpos))")
    ("T72_max_entries_off_by_one" "witness_err_neg10_max_entries" "((>= ecount max-entries) -10)" "((> ecount max-entries) -10)")
    ("T73_data_max_entry_bypass" "witness_err_neg10_neg11_neg12_neg13_caps_pad_suid"
      "(if (or (< eff-sz 0) (> eff-sz max-entry) (> eff-sz rem-total))" "(if (or (< eff-sz 0) (> eff-sz rem-total))")
    ("T74_data_rem_total_bypass" "witness_err_neg10_neg11_neg12_neg13_caps_pad_suid"
      "(if (or (< eff-sz 0) (> eff-sz max-entry) (> eff-sz rem-total))" "(if (or (< eff-sz 0) (> eff-sz max-entry))")
    ("T75_data_trunc_err_neg11" "witness_err_neg2_truncated" "((> padded (- end data-off)) -2)" "((> padded (- end data-off)) -11)")
    ("T76_eof_missing_2nd_err_neg12" "witness_err_neg2_truncated"
      "((< (- end pos) 1024) (fail-out out ebase max-entries -2))" "((< (- end pos) 1024) (fail-out out ebase max-entries -12))")
    ("T77_data_pad_nonzero_allow" "witness_err_neg10_neg11_neg12_neg13_caps_pad_suid"
      "((not (all-zero-span? buf (+ data-off eff-sz) (- padded eff-sz))) -12)" "((not (all-zero-span? buf (+ data-off eff-sz) 0)) -12)")
    ("T78_eof_allow_trailing_default" "witness_err_neg10_neg11_neg12_neg13_caps_pad_suid"
      "(if (and (< eof-end end) (not (flag-set? flags 8)))" "(if (and (< eof-end end) (flag-set? flags 8))")
    ("T79_eof_consumed_wrong" "witness_valid_empty_and_multi_entry_index"
      "(let* ((consumed (- eof-end start))" "(let* ((consumed (- pos start))")
    ("T80_entry_row_corrupt_data_off" "witness_valid_empty_and_multi_entry_index"
      "(put-i64 (put-i64 (put-i64 out base hdr-off) (+ base 1) data-off) (+ base 2) data-len)"
      "(put-i64 (put-i64 (put-i64 out base hdr-off) (+ base 1) hdr-off) (+ base 2) data-len)")
    ("T81_enc_hdr_allow_suid" "tar_mode_suid_sgid_sticky_forbidden"
      "(< mode 0) (> mode 511)\n           (< uid 0)" "(< mode 0) (> mode 4095)\n           (< uid 0)")
    ("T82_enc_hdr_skip_path_check" "witness_err_neg14_encoder_and_roundtrip"
      "((not (entry-name-safe? name name-pos name-len typeflag)) -14)" "((not (entry-name-safe? name name-pos name-len typeflag)) 512)")
    ("T83_enc_hdr_short_dst_allow" "witness_err_neg14_encoder_and_roundtrip"
      "(not (check-span dst-len dst-off 512))" "(not (check-span dst-len dst-off 64))")
    ("T84_enc_hdr_into_corrupt_dst" "tar_encoders_error_leave_dst_untouched"
      "typeflag (u8-vec-len dst) dst-off)\n           0)\n      dst"
      "typeflag (u8-vec-len dst) dst-off)\n           0)\n      (put-u8 dst dst-off 0)")
    ("T85_enc_eof_check_err_neg1" "tar_encoders_error_leave_dst_untouched"
      "(if (check-span dst-len dst-off 1024) 1024 -14)" "(if (check-span dst-len dst-off 1024) 1024 -1)")
    ("T86_enc_eof_into_corrupt_dst" "tar_encoders_error_leave_dst_untouched"
      "(if (< (tar-encode-eof-check (u8-vec-len dst) dst-off) 0)\n      dst"
      "(if (< (tar-encode-eof-check (u8-vec-len dst) dst-off) 0)\n      (put-u8 dst dst-off 0)")
    ("T87_octal_reject_nul_devmajor" "witness_err_neg10_max_entries"
      "(< (parse-octal-field buf (+ hdr 329) 8 t) 0)" "(< (parse-octal-field buf (+ hdr 329) 8 nil) 0)")
    ("T88_dir_trailing_slash_wrong_tf" "witness_err_neg7_tar_slip_paths"
      "((and (= tflag 53) (> nlen 1) (= (get-u8 buf (+ pos (- nlen 1))) 47))"
      "((and (= tflag 48) (> nlen 1) (= (get-u8 buf (+ pos (- nlen 1))) 47))")
    ("T89_pax_size_allow_desync" "tar_pax_size_desync_and_oversize_rejected_neg9"
      "((or (> psz (max-octal-11)) (not (= psz usz))) -9)" "((> psz (max-octal-11)) -9)")
    ("T90_pax_size_desync_err_neg5" "tar_pax_size_desync_and_oversize_rejected_neg9"
      "((or (> psz (max-octal-11)) (not (= psz usz))) -9)" "((or (> psz (max-octal-11)) (not (= psz usz))) -5)")
    ("T91_invalid_cap_skip_clear" "tar_index_entries_reuse_no_stale_rows"
      "((or (< max-entries 1) (> max-entries 65536))\n       (let* ((avail (- (i64-vec-len out) ebase))\n              (cap (if (< avail 262144) avail 262144)))\n         (if (<= cap 0) out (clear-i64-loop out ebase cap))))"
      "((or (< max-entries 1) (> max-entries 65536)) out)")
    ("T92_pax_val_allow_oversize_size" "tar_pax_size_desync_and_oversize_rejected_neg9"
      "(and (>= sz 0) (<= sz (max-octal-11)))" "(>= sz 0)")
    ("T93_index_err_skip_clear" "tar_index_entries_reuse_no_stale_rows"
      "((= ebase 0) (clear-entry-slots out 0 0 max-entries))" "((= ebase 0) out)")
    ("T94_clear_slots_off_by_one" "tar_index_entries_reuse_no_stale_rows"
      "(want (* (- max-entries from-entry) 6))" "(want (* (- max-entries from-entry) 5))")
    ("T95_clear_slots_zero_instead_neg1" "tar_index_entries_reuse_no_stale_rows"
      "(clear-i64-loop (put-i64 out i -1) (+ i 1) (- rem 1))" "(clear-i64-loop (put-i64 out i 0) (+ i 1) (- rem 1))")
    ("T96_clear_slots_skip_first" "tar_index_entries_reuse_no_stale_rows"
      "(if (<= rem 0) out (clear-i64-loop out start-slot rem))" "(if (<= rem 0) out (clear-i64-loop out (+ start-slot 1) (- rem 1)))")
    ("T97_invalid_args_code_m3" "witness_err_neg1_invalid_args"
      "(< max-total-bytes 0) (> max-total-bytes (max-fixnum)))\n         (fail-out out ebase max-entries -1))"
      "(< max-total-bytes 0) (> max-total-bytes (max-fixnum)))\n         (fail-out out ebase max-entries -3))"))))
