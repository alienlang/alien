(suite
  (name "pe_checked")
  (source "lib/checked_mods/pe_checked.aln")
  (roots-file "bench/verify/pe_checked/pe_roots.txt")
  (roots-module "PeCheckedExtracted")
  (extracted-mod "PeCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/pe_checked/PeCheckedProof.lean")
  (mutants (
    ("P01_flags_min_neg1" "pe_flags_valid_iff_and_bits" "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("P02_flags_max_16" "pe_flags_valid_iff_and_bits" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("P03_flag_bit1_invert" "pe_flags_valid_iff_and_bits" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("P04_flag_bit2_invert" "pe_flags_valid_iff_and_bits" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("P05_magic_lf_avail_20" "pe_has_magic_iff"
      "(<= lf (- avail 24))\n             (= (mod lf 4) 0)" "(<= lf (- avail 20))\n             (= (mod lf 4) 0)")
    ("P06_magic_mz_m_78" "pe_has_magic_iff"
      "(not (= (get-u8 buf pos) 77))\n            (not (= (get-u8 buf (+ pos 1)) 90)))"
      "(not (= (get-u8 buf pos) 78))\n            (not (= (get-u8 buf (+ pos 1)) 90)))")
    ("P07_magic_mz_z_89" "pe_has_magic_iff"
      "(not (= (get-u8 buf pos) 77))\n            (not (= (get-u8 buf (+ pos 1)) 90)))"
      "(not (= (get-u8 buf pos) 77))\n            (not (= (get-u8 buf (+ pos 1)) 89)))")
    ("P08_magic_lf_min_56" "pe_has_magic_iff"
      "(and (>= lf 64)\n             (< lf 2147483648)" "(and (>= lf 56)\n             (< lf 2147483648)")
    ("P09_magic_lf_align_mod2" "pe_has_magic_iff"
      "(= (mod lf 4) 0)\n             (pe-sig-ok? buf (+ pos lf))))))" "(= (mod lf 2) 0)\n             (pe-sig-ok? buf (+ pos lf))))))")
    ("P10_meta_new_len_9" "pe_meta_new_and_rc_spec" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("P11_meta_new_init_0" "pe_meta_new_and_rc_spec" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("P12_meta_rc_short_len_9" "pe_meta_new_and_rc_spec"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 9) -1 (get-i64 meta 0))")
    ("P13_short_meta_len9" "pe_clear_short_meta_clears_all_slots"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 9) (clear-short-meta meta))")
    ("P14_short_meta_skip_first" "pe_clear_short_meta_clears_all_slots"
      "(if (<= n 0) meta (clear-short-meta-loop meta 0 n))" "(if (<= n 0) meta (clear-short-meta-loop meta 1 n))")
    ("P15_short_meta_skip_last" "pe_clear_short_meta_clears_all_slots"
      "(if (<= n 0) meta (clear-short-meta-loop meta 0 n))" "(if (<= n 0) meta (clear-short-meta-loop meta 0 (- n 1)))")
    ("P16_meta_fail_slot1_0" "pe_meta_fail_clears_slots_1_to_9"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta err 0 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("P17_meta_fail_slot0_0" "pe_meta_fail_clears_slots_1_to_9"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta 0 -1 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("P18_meta_fail_err_sub1" "pe_meta_fail_clears_slots_1_to_9"
      "(meta-write meta err -1 -1 -1 -1 -1 -1 -1 -1 -1)" "(meta-write meta (- err 1) -1 -1 -1 -1 -1 -1 -1 -1 -1)")
    ("P19_bad_args_max_sec_0" "pe_validate_bad_args_neg1"
      "(< max-sections 1) (> max-sections 96)" "(< max-sections 0) (> max-sections 96)")
    ("P20_bad_args_max_sec_97" "pe_validate_bad_args_neg1"
      "(< max-sections 1) (> max-sections 96)" "(< max-sections 1) (> max-sections 97)")
    ("P21_bad_args_max_img_4095" "pe_validate_bad_args_neg1" "(< max-image-bytes 4096))" "(< max-image-bytes 4095))")
    ("P22_bad_args_err_neg2" "pe_validate_bad_args_neg1"
      "(< max-image-bytes 4096))\n       (meta-fail meta -1))" "(< max-image-bytes 4096))\n       (meta-fail meta -2))")
    ("P23_check_bounds_neg_pos" "pe_validate_bad_args_neg1"
      "(and (>= n 0) (>= pos 0) (<= pos end) (<= end n))" "(and (>= n 0) (>= pos -1) (<= pos end) (<= end n))")
    ("P24_dos_lf_avail_20" "pe_validate_dos_sig_coff_errors"
      "((or (< lf 64) (>= lf 2147483648) (> lf (- avail 24)) (not (= (mod lf 4) 0))) -2)"
      "((or (< lf 64) (>= lf 2147483648) (> lf (- avail 20)) (not (= (mod lf 4) 0))) -2)")
    ("P25_dos_avail_err_neg3" "pe_validate_dos_sig_coff_errors" "((< avail 64) -2)" "((< avail 64) -3)")
    ("P26_dos_mz_err_neg3" "pe_validate_dos_sig_coff_errors"
      "((or (not (= (get-u8 buf pos) 77)) (not (= (get-u8 buf (+ pos 1)) 90))) -2)"
      "((or (not (= (get-u8 buf pos) 77)) (not (= (get-u8 buf (+ pos 1)) 90))) -3)")
    ("P27_dos_lf_min_60" "pe_validate_dos_sig_coff_errors"
      "((or (< lf 64) (>= lf 2147483648) (> lf (- avail 24)) (not (= (mod lf 4) 0))) -2)"
      "((or (< lf 60) (>= lf 2147483648) (> lf (- avail 24)) (not (= (mod lf 4) 0))) -2)")
    ("P28_dos_lf_align_mod2" "pe_validate_dos_sig_coff_errors"
      "((or (< lf 64) (>= lf 2147483648) (> lf (- avail 24)) (not (= (mod lf 4) 0))) -2)"
      "((or (< lf 64) (>= lf 2147483648) (> lf (- avail 24)) (not (= (mod lf 2) 0))) -2)")
    ("P29_dos_sig_err_neg2" "pe_validate_dos_sig_coff_errors"
      "((not (pe-sig-ok? buf (+ pos lf))) -3)" "((not (pe-sig-ok? buf (+ pos lf))) -2)")
    ("P30_coff_nsects_err_neg5" "pe_validate_dos_sig_coff_errors"
      "((or (= nsects 0) (> nsects max-sections)) -4)" "((or (= nsects 0) (> nsects max-sections)) -5)")
    ("P31_coff_opt_sz_lt_95" "pe_validate_dos_sig_coff_errors" "((< opt-sz 96) -4)" "((< opt-sz 95) -4)")
    ("P32_wincert_pad_ignore" "pe_scan_win_certs_spec"
      "(if (and (<= next-al cert-end)\n                     (all-zero? buf rec-end (- next-al rec-end)))\n              next-al\n              -1)"
      "(if (and (<= next-al cert-end) (all-zero? buf rec-end 0)) next-al -1)")
    ("P33_pow2_drop_512" "pe_pow2_u32_and_aligned_spec" "128 256 512 1024 2048" "128 256 1024 2048")
    ("P34_pow2_drop_4096" "pe_pow2_u32_and_aligned_spec" "2048 4096 8192 16384" "2048 8192 16384")
    ("P35_aligned_rem_1" "pe_pow2_u32_and_aligned_spec"
      "(if (<= align 0) nil (= (mod x align) 0))" "(if (<= align 0) nil (<= (mod x align) 1))")
    ("P36_opt_magic_err_neg4" "pe_validate_opt_hdr_spec"
      "((and (not (= magic 267)) (not (= magic 523))) -5)" "((and (not (= magic 267)) (not (= magic 523))) -4)")
    ("P37_opt_p64_sz_111" "pe_validate_opt_hdr_spec"
      "((and (= magic 523) (< opt-sz 112)) -4)" "((and (= magic 523) (< opt-sz 111)) -4)")
    ("P38_opt_p64_sz_err_neg5" "pe_validate_opt_hdr_spec"
      "((and (= magic 523) (< opt-sz 112)) -4)" "((and (= magic 523) (< opt-sz 112)) -5)")
    ("P39_opt_req_p64_ignore" "pe_validate_opt_hdr_spec"
      "((and (= magic 267) (flag-set? flags 1)) -5)" "((and (= magic 267) nil) -5)")
    ("P40_opt_req_p64_err_neg4" "pe_validate_opt_hdr_spec"
      "((and (= magic 267) (flag-set? flags 1)) -5)" "((and (= magic 267) (flag-set? flags 1)) -4)")
    ("P41_opt_fa_min_256" "pe_validate_opt_hdr_spec"
      "((or (< file-align 512) (> file-align 65536) (not (pow2-u32? file-align))) -5)"
      "((or (< file-align 256) (> file-align 65536) (not (pow2-u32? file-align))) -5)")
    ("P42_opt_fa_max_131072" "pe_validate_opt_hdr_spec"
      "((or (< file-align 512) (> file-align 65536) (not (pow2-u32? file-align))) -5)"
      "((or (< file-align 512) (> file-align 131072) (not (pow2-u32? file-align))) -5)")
    ("P43_opt_sa_lt4096_ignore" "pe_validate_opt_hdr_spec"
      "((if (< sec-align 4096) (not (= sec-align file-align)) (< sec-align file-align)) -5)"
      "((if (< sec-align 4096) nil (< sec-align file-align)) -5)")
    ("P44_opt_sz_img_cap_plus1" "pe_validate_opt_hdr_spec"
      "((or (= sz-image 0) (> sz-image max-image-bytes) (not (aligned? sz-image sec-align))) -5)"
      "((or (= sz-image 0) (> sz-image (+ max-image-bytes 1)) (not (aligned? sz-image sec-align))) -5)")
    ("P45_opt_sz_img_err_neg6" "pe_validate_opt_hdr_spec"
      "((or (= sz-image 0) (> sz-image max-image-bytes) (not (aligned? sz-image sec-align))) -5)"
      "((or (= sz-image 0) (> sz-image max-image-bytes) (not (aligned? sz-image sec-align))) -6)")
    ("P46_opt_sz_hdrs_avail_drop" "pe_validate_opt_hdr_spec"
      "((or (< sz-hdrs hdrs-end) (> sz-hdrs sz-image) (> sz-hdrs avail)\n                  (not (aligned? sz-hdrs file-align)))"
      "((or (< sz-hdrs hdrs-end) (> sz-hdrs sz-image) nil\n                  (not (aligned? sz-hdrs file-align)))")
    ("P47_opt_sz_hdrs_align_drop" "pe_validate_opt_hdr_spec"
      "((or (< sz-hdrs hdrs-end) (> sz-hdrs sz-image) (> sz-hdrs avail)\n                  (not (aligned? sz-hdrs file-align)))"
      "((or (< sz-hdrs hdrs-end) (> sz-hdrs sz-image) (> sz-hdrs avail)\n                  nil)")
    ("P48_opt_entry_rva_gt" "pe_validate_opt_hdr_spec"
      "((and (> entry-rva 0) (>= entry-rva sz-image)) -5)" "((and (> entry-rva 0) (> entry-rva sz-image)) -5)")
    ("P49_opt_ndirs_max_17" "pe_validate_opt_hdr_spec"
      "((or (> ndirs 16) (not (= opt-sz (+ base-sz (* ndirs 8))))) -5)"
      "((or (> ndirs 17) (not (= opt-sz (+ base-sz (* ndirs 8))))) -5)")
    ("P50_opt_ndirs_err_neg4" "pe_validate_opt_hdr_spec"
      "((or (> ndirs 16) (not (= opt-sz (+ base-sz (* ndirs 8))))) -5)"
      "((or (> ndirs 16) (not (= opt-sz (+ base-sz (* ndirs 8))))) -4)")
    ("P51_sec_va_lt_hdrs_drop" "pe_validate_one_sec_and_wx_spec"
      "((or (< va sz-hdrs) (not (aligned? va sec-align)) (>= va sz-image)) -6)"
      "((or nil (not (aligned? va sec-align)) (>= va sz-image)) -6)")
    ("P52_sec_va_align_drop" "pe_validate_one_sec_and_wx_spec"
      "((or (< va sz-hdrs) (not (aligned? va sec-align)) (>= va sz-image)) -6)" "((or (< va sz-hdrs) nil (>= va sz-image)) -6)")
    ("P53_sec_rsz_align_drop" "pe_validate_one_sec_and_wx_spec" "(not (aligned? rsz file-align))" "nil")
    ("P54_sec_rptr_align_drop" "pe_validate_one_sec_and_wx_spec"
      "(or (< rptr sz-hdrs) (not (aligned? rptr file-align))" "(or (< rptr sz-hdrs) nil")
    ("P55_sec_low_align_va_ne_rp" "pe_validate_one_sec_and_wx_spec" "(and (< sec-align 4096) (not (= rptr va)))" "nil")
    ("P56_sec_wx_ignore" "pe_validate_one_sec_and_wx_spec" "(= (mod (/ chars 2147483648) 2) 1)" "nil")
    ("P57_sec_low_align_wx_drop" "pe_validate_one_sec_and_wx_spec"
      "(or (< sec-align 4096)\n                  (and (= (mod (/ chars 2147483648) 2) 1)"
      "(or nil\n                  (and (= (mod (/ chars 2147483648) 2) 1)")
    ("P58_scan_secs_skip_last" "pe_scan_secs_loop_sound"
      "(scan-secs-loop buf sec-off 0 nsects avail flags\n                      sec-align file-align sz-image sz-hdrs sz-hdrs nsects)"
      "(scan-secs-loop buf sec-off 0 nsects avail flags\n                      sec-align file-align sz-image sz-hdrs sz-hdrs (- nsects 1))")
    ("P59_scan_secs_skip_first" "pe_scan_secs_loop_sound"
      "(scan-secs-loop buf sec-off 0 nsects avail flags\n                      sec-align file-align sz-image sz-hdrs sz-hdrs nsects)"
      "(scan-secs-loop buf sec-off 1 nsects avail flags\n                      sec-align file-align sz-image sz-hdrs sz-hdrs nsects)")
    ("P60_wincert_type_4" "pe_scan_win_certs_spec"
      "(or (= ct 1) (= ct 2) (= ct 3) (= ct 9))" "(or (= ct 1) (= ct 2) (= ct 3) (= ct 4))")
    ("P61_ov_virt_drop" "pe_secs_overlap_and_check_overlaps_sound" "(or v-ov r-ov)" "r-ov")
    ("P62_ov_raw_drop" "pe_secs_overlap_and_check_overlaps_sound" "(or v-ov r-ov)" "v-ov")
    ("P63_ov_skip_2secs" "pe_secs_overlap_and_check_overlaps_sound"
      "(if (<= nsects 1) 0 (overlap-outer-loop buf sec-off 0 nsects nsects))"
      "(if (<= nsects 2) 0 (overlap-outer-loop buf sec-off 0 nsects nsects))")
    ("P64_ov_v_le_adjacent" "pe_secs_overlap_and_check_overlaps_sound"
      "(< va-i (+ va-j vspan-j))\n                      (< va-j (+ va-i vspan-i))))"
      "(<= va-i (+ va-j vspan-j))\n                      (<= va-j (+ va-i vspan-i))))")
    ("P65_ov_r_le_adjacent" "pe_secs_overlap_and_check_overlaps_sound"
      "(< rptr-i (+ rptr-j rsz-j))\n                      (< rptr-j (+ rptr-i rsz-i)))))"
      "(<= rptr-i (+ rptr-j rsz-j))\n                      (<= rptr-j (+ rptr-i rsz-i)))))")
    ("P66_ddir_cert_gap_allow" "pe_validate_one_ddir_spec" "(not (= rva al-end))" "(< rva max-raw)")
    ("P67_ddir_noncert_rva0_allow" "pe_validate_one_ddir_spec"
      "(if (or (= rva 0) (> rva sz-image) (> sz (- sz-image rva)))" "(if (or nil (> rva sz-image) (> sz (- sz-image rva)))")
    ("P68_ddir_skip_le16" "pe_scan_ddirs_sound" "(if (<= ndirs 0)\n      max-raw" "(if (<= ndirs 16)\n      max-raw")
    ("P69_wincert_rev_drop_512" "pe_scan_win_certs_spec" "(or (= rev 256) (= rev 512))" "(or (= rev 256) (= rev 768))")
    ("P70_wincert_rev_768" "pe_scan_win_certs_spec" "(or (= rev 256) (= rev 512))" "(or (= rev 768) (= rev 512))")
    ("P71_nx_aslr_drop_aslr" "pe_nx_aslr_and_overlay_policy_spec" "(not (= (mod (/ dll-chars 64) 2) 1))" "nil")
    ("P72_nx_aslr_drop_nx" "pe_nx_aslr_and_overlay_policy_spec" "(not (= (mod (/ dll-chars 256) 2) 1))" "nil")
    ("P73_nx_aslr_drop_relocs_stripped" "pe_nx_aslr_and_overlay_policy_spec" "(= (mod coff-chars 2) 1)" "nil")
    ("P74_overlay_ignore" "pe_nx_aslr_and_overlay_policy_spec"
      "((and (flag-set? flags 8) (< dd-rc avail))\n                 (meta-fail meta -11))"
      "((and nil (< dd-rc avail))\n                 (meta-fail meta -11))")
    ("P75_overlay_err_neg6" "pe_nx_aslr_and_overlay_policy_spec"
      "((and (flag-set? flags 8) (< dd-rc avail))\n                 (meta-fail meta -11))"
      "((and (flag-set? flags 8) (< dd-rc avail))\n                 (meta-fail meta -6))")
    ("P76_valid_p_allow_neg1" "pe_validate_wrapper_equiv"
      "(> (pe-validate buf pos end flags max-sections max-image-bytes) 0)"
      "(> (pe-validate buf pos end flags max-sections max-image-bytes) -2)")
    ("P77_valid_p_gt_1024" "pe_validate_wrapper_equiv"
      "(> (pe-validate buf pos end flags max-sections max-image-bytes) 0)"
      "(> (pe-validate buf pos end flags max-sections max-image-bytes) 1024)")
    ("P78_enc_size_allow_0" "pe_encode_min64_size_and_check_spec"
      "(if (and (>= code-len 1) (<= code-len 512)) 1024 -1)" "(if (and (>= code-len 0) (<= code-len 512)) 1024 -1)")
    ("P79_enc_size_allow_513" "pe_encode_min64_size_and_check_spec"
      "(if (and (>= code-len 1) (<= code-len 512)) 1024 -1)" "(if (and (>= code-len 1) (<= code-len 513)) 1024 -1)")
    ("P80_enc_check_allow_x86" "pe_encode_min64_size_and_check_spec"
      "(or (= machine 34404) (= machine 43620))" "(or (= machine 34404) (or (= machine 43620) (= machine 332)))")
    ("P81_enc_check_short_1023" "pe_encode_min64_size_and_check_spec"
      "((< (- dst-len wp) 1024) -12)" "((< (- dst-len wp) 1023) -12)")
    ("P82_enc_check_short_err_neg1" "pe_encode_min64_size_and_check_spec"
      "((< (- dst-len wp) 1024) -12)" "((< (- dst-len wp) 1024) -1)")
    ("P83_enc_into_touch_dst_err" "pe_encode_min64_into_error_leaves_dst_untouched"
      "(if (or (not (check-span (u8-vec-len code) code-pos code-len))\n            (< (pe-encode-min64-check machine code-len (u8-vec-len dst) wp) 0))\n      dst"
      "(if (or (not (check-span (u8-vec-len code) code-pos code-len))\n            (< (pe-encode-min64-check machine code-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst 0 0)")
    ("P84_enc_into_drop_span" "pe_encode_min64_into_error_leaves_dst_untouched"
      "(if (or (not (check-span (u8-vec-len code) code-pos code-len))\n            (< (pe-encode-min64-check machine code-len (u8-vec-len dst) wp) 0))"
      "(if (or (< code-len 0)\n            (< (pe-encode-min64-check machine code-len (u8-vec-len dst) wp) 0))")
    ("P85_enc_opt_magic_267" "pe_encode_min64_into_roundtrip_universal"
      "(put-u8 (put-le16 dst (+ wp 88) 523) (+ wp 90) 14)" "(put-u8 (put-le16 dst (+ wp 88) 267) (+ wp 90) 14)")
    ("P86_enc_opt_dll_no_nx" "pe_encode_min64_into_roundtrip_universal"
      "(put-le32 (put-le16 d6 (+ wp 158) 33120) (+ wp 196) 16)" "(put-le32 (put-le16 d6 (+ wp 158) 64) (+ wp 196) 16)")
    ("P87_enc_sec_wx_chars" "pe_encode_min64_into_roundtrip_universal"
      "(put-le32 d2 (+ wp 364) 1610612768)" "(put-le32 d2 (+ wp 364) 3758096416)")
    ("P88_enc_dos_lfanew_68" "pe_encode_min64_into_roundtrip_universal" "(put-le32 d0 (+ wp 60) 64)" "(put-le32 d0 (+ wp 60) 68)")
    ("P89_err_msg_neg1_typo" "pe_err_msg_complete_spec"
      "(-1 \"pe: bad args, bounds, flags, caps, or meta\")" "(-1 \"pe: bad args\")")
    ("P90_err_msg_neg8_typo" "pe_err_msg_complete_spec"
      "(-8 \"pe: W+X section forbidden under FLAG-FORBID-WX\")" "(-8 \"pe: W+X forbidden\")")
    ("P91_err_msg_neg12_typo" "pe_err_msg_complete_spec"
      "(-12 \"pe: encoder destination buffer too small\")" "(-12 \"pe: buffer too small\")")
    ("P92_ok_meta_write_len11" "pe_validate_into_complete_success_spec"
      "(if (< (i64-vec-len meta) 10)\n      meta" "(if (< (i64-vec-len meta) 11)\n      meta")
    ("P93_ok_val_into_dc_le0" "pe_validate_into_complete_success_spec"
      "(if (< dc-rc 0)\n           (meta-fail meta dc-rc)" "(if (<= dc-rc 0)\n           (meta-fail meta dc-rc)")
    ("P94_ok_val_into_opt_le0" "pe_validate_into_complete_success_spec"
      "(if (< opt-rc 0)\n               (meta-fail meta opt-rc)" "(if (<= opt-rc 0)\n               (meta-fail meta opt-rc)")
    ("P95_wit_sig_p_81" "witness_err_neg1_to_neg4_args_dos_sig_coff"
      "(and (= (get-u8 buf pe-off) 80)\n         (= (get-u8 buf (+ pe-off 1)) 69)"
      "(and (= (get-u8 buf pe-off) 81)\n         (= (get-u8 buf (+ pe-off 1)) 69)")
    ("P96_wit_opt_fa_pow2_drop" "witness_err_neg5_opt_hdr_pe32_and_pe32plus"
      "((or (< file-align 512) (> file-align 65536) (not (pow2-u32? file-align))) -5)"
      "((or (< file-align 512) (> file-align 65536) nil) -5)")
    ("P97_wit_sec_va_err_neg5" "witness_err_neg6_and_neg7_sec_and_ddirs"
      "((or (< va sz-hdrs) (not (aligned? va sec-align)) (>= va sz-image)) -6)"
      "((or (< va sz-hdrs) (not (aligned? va sec-align)) (>= va sz-image)) -5)")
    ("P98_wit_flag_bit8_invert" "witness_err_neg8_to_neg11_security_policies"
      "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("P99_wit_enc_no_arm64" "witness_encode_roundtrip_amd64_arm64_and_neg12"
      "(or (= machine 34404) (= machine 43620))" "(= machine 34404)")
    ("P100_wit_err_msg_ok_typo" "witness_all_flags_0_to_15_and_err_msgs" "(else \"pe: ok\")))" "(else \"pe: ok!\")))"))))
