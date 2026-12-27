(suite
  (name "macho_checked")
  (source "lib/checked_mods/macho_checked.aln")
  (roots-file "bench/verify/macho_checked/macho_roots.txt")
  (roots-module "MachoCheckedExtracted")
  (extracted-mod "MachoCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/macho_checked/MachoCheckedProof.lean")
  (mutants (
    ("M01_flags_allow_neg1" "macho_flags_valid_iff_and_bits" "(and (>= flags 0) (<= flags 15))" "(and (>= flags -1) (<= flags 15))")
    ("M02_flags_allow_16" "macho_flags_valid_iff_and_bits" "(and (>= flags 0) (<= flags 15))" "(and (>= flags 0) (<= flags 16))")
    ("M03_flag_bit1_invert" "macho_flags_valid_iff_and_bits" "(1 (= (mod flags 2) 1))" "(1 (= (mod flags 2) 0))")
    ("M04_flag_bit2_invert" "macho_flags_valid_iff_and_bits" "(2 (= (mod (/ flags 2) 2) 1))" "(2 (= (mod (/ flags 2) 2) 0))")
    ("M05_flag_bit4_invert" "macho_flags_valid_iff_and_bits" "(4 (= (mod (/ flags 4) 2) 1))" "(4 (= (mod (/ flags 4) 2) 0))")
    ("M06_flag_bit8_invert" "macho_flags_valid_iff_and_bits" "(8 (= (mod (/ flags 8) 2) 1))" "(8 (= (mod (/ flags 8) 2) 0))")
    ("M07_cputype_drop_arm64" "macho_flags_valid_iff_and_bits"
      "(or (not (flag-set? flags 8)) (= cpu 16777223) (= cpu 16777228))"
      "(or (not (flag-set? flags 8)) (= cpu 16777223) (= cpu 16777229))")
    ("M08_has_magic_min_5" "macho_has_magic_iff" "(>= (- end pos) 4)" "(>= (- end pos) 5)")
    ("M09_has_magic_min_3" "macho_has_magic_iff" "(>= (- end pos) 4)" "(>= (- end pos) 3)")
    ("M10_has_magic_drop_be" "macho_has_magic_iff"
      "(or (is-macho64-le? buf pos)\n             (is-macho64-be? buf pos)\n             (is-fat-magic? buf pos))"
      "(or (is-macho64-le? buf pos)\n             (is-fat-magic? buf pos))")
    ("M11_has_magic_drop_fat" "macho_has_magic_iff"
      "(or (is-macho64-le? buf pos)\n             (is-macho64-be? buf pos)\n             (is-fat-magic? buf pos))"
      "(or (is-macho64-le? buf pos)\n             (is-macho64-be? buf pos))")
    ("M12_meta_rc_short_0" "clear_short_meta_clears_all_slots"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) 0 (get-i64 meta 0))")
    ("M13_short_meta_skip_slot0" "clear_short_meta_clears_all_slots"
      "(if (<= n 0) meta (clear-short-meta-loop meta 0 n))" "(if (<= n 0) meta (clear-short-meta-loop meta 1 (- n 1)))")
    ("M14_short_meta_thresh_9" "clear_short_meta_clears_all_slots"
      "((< (i64-vec-len meta) 10) (clear-short-meta meta))" "((< (i64-vec-len meta) 9) (clear-short-meta meta))")
    ("M15_meta_new_len_9" "meta_fail_clears_slots_1_to_9" "(i64-vec-make 10 -1)" "(i64-vec-make 9 -1)")
    ("M16_meta_new_init_0" "meta_fail_clears_slots_1_to_9" "(i64-vec-make 10 -1)" "(i64-vec-make 10 0)")
    ("M17_meta_new_len_11" "meta_fail_clears_slots_1_to_9" "(i64-vec-make 10 -1)" "(i64-vec-make 11 -1)")
    ("M18_meta_rc_reads_slot1" "meta_fail_clears_slots_1_to_9"
      "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 10) -1 (get-i64 meta 1))")
    ("M19_bad_args_ncmds_0" "macho_validate_bad_args_rc_neg1"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))"
      "(< max-ncmds 0) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))")
    ("M20_bad_args_ncmds_4097" "macho_validate_bad_args_rc_neg1"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))"
      "(< max-ncmds 1) (> max-ncmds 4097)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))")
    ("M21_bad_args_nsects_0" "macho_validate_bad_args_rc_neg1"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 0) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))")
    ("M22_bad_args_nsects_4097" "macho_validate_bad_args_rc_neg1"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4097)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))")
    ("M23_bad_args_fat_0" "macho_validate_bad_args_rc_neg1"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 0) (> max-fat-arches 16))\n       (meta-fail meta -1))")
    ("M24_bad_args_fat_17" "macho_validate_bad_args_rc_neg1"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 16))\n       (meta-fail meta -1))"
      "(< max-ncmds 1) (> max-ncmds 4096)\n           (< max-nsects 1) (> max-nsects 4096)\n           (< max-fat-arches 1) (> max-fat-arches 17))\n       (meta-fail meta -1))")
    ("M25_avail_lt_7" "macho_validate_magic_and_truncation_rc_neg2"
      "((< avail 8) (meta-fail meta -2))" "((< avail 7) (meta-fail meta -2))")
    ("M26_avail_lt_8_err_neg3" "macho_validate_magic_and_truncation_rc_neg2"
      "((< avail 8) (meta-fail meta -2))" "((< avail 8) (meta-fail meta -3))")
    ("M27_fat_no_flag_err_neg3" "macho_validate_magic_and_truncation_rc_neg2"
      "(validate-fat buf pos avail flags max-ncmds max-nsects max-fat-arches meta)\n              (meta-fail meta -2)))"
      "(validate-fat buf pos avail flags max-ncmds max-nsects max-fat-arches meta)\n              (meta-fail meta -3)))")
    ("M28_slice_lt_32_err_neg4" "macho_validate_magic_and_truncation_rc_neg2"
      "((< slice-len 32) (meta-fail meta -2))" "((< slice-len 32) (meta-fail meta -4))")
    ("M29_fat_allow_nfat_0" "macho_fat_header_bounds_rc_neg3"
      "((or (<= nfat 0) (> nfat max-fat-arches)) (meta-fail meta -3))" "((or (< nfat 0) (> nfat max-fat-arches)) (meta-fail meta -3))")
    ("M30_fat_allow_nfat_over" "macho_fat_header_bounds_rc_neg3"
      "((or (<= nfat 0) (> nfat max-fat-arches)) (meta-fail meta -3))"
      "((or (<= nfat 0) (> nfat (+ max-fat-arches 1))) (meta-fail meta -3))")
    ("M31_fat_hdr_trunc_err_neg2" "macho_fat_header_bounds_rc_neg3"
      "(if (> hdr-end avail)\n             (meta-fail meta -3)" "(if (> hdr-end avail)\n             (meta-fail meta -2)")
    ("M32_fat_allow_aln_31" "macho_fat_header_bounds_rc_neg3" "((or (< aln 0) (> aln 30)" "((or (< aln 0) (> aln 31)")
    ("M33_fat_allow_off_in_hdr" "macho_fat_header_bounds_rc_neg3" "(< off hdr-end)" "(< off (- hdr-end 1))")
    ("M34_fat_allow_sz_31" "macho_fat_header_bounds_rc_neg3" "(< sz 32)" "(< sz 31)")
    ("M35_fat_drop_span_check" "macho_fat_header_bounds_rc_neg3" "(not (span-in-slice? off sz avail)))" "nil)")
    ("M36_fat_allow_unaligned" "macho_fat_header_bounds_rc_neg3" "((not (= (mod off p2) 0)) -3)" "((not (= (mod off p2) 0)) 0)")
    ("M38_fat_overlap_err_neg10" "macho_fat_overlap_soundness_rc_neg3"
      "((ranges-overlap? off-i sz-i off-j sz-j) -3)" "((ranges-overlap? off-i sz-i off-j sz-j) -10)")
    ("M39_fat_dup_arch_allow" "macho_fat_overlap_soundness_rc_neg3"
      "((and (= cpu-i cpu-j) (= sub-i sub-j)) -4)" "((and (= cpu-i cpu-j) (= sub-i sub-j)) 0)")
    ("M40_fat_mismatch_allow" "macho_fat_overlap_soundness_rc_neg3"
      "(if (or (not (= fcpu scpu)) (not (= fsub ssub)))\n              (meta-fail m1 -4)" "(if nil\n              (meta-fail m1 -4)")
    ("M41_hdr_allow_ft_0" "macho_header_validation_rc_neg4"
      "((or (< filetype 1) (> filetype 12)" "((or (< filetype 0) (> filetype 12)")
    ("M42_hdr_allow_ft_13" "macho_header_validation_rc_neg4"
      "((or (< filetype 1) (> filetype 12)" "((or (< filetype 1) (> filetype 13)")
    ("M43_hdr_allow_reserved" "macho_header_validation_rc_neg4" "(not (= reserved 0))" "nil")
    ("M44_hdr_allow_ncmds_over" "macho_header_validation_rc_neg4" "(> ncmds max-ncmds)" "(> ncmds (+ max-ncmds 1))")
    ("M45_hdr_allow_szcmds_over" "macho_header_validation_rc_neg4"
      "(> sizeofcmds (- slice-len 32))" "(> sizeofcmds (- slice-len 31))")
    ("M46_hdr_allow_szcmds_unalign" "macho_header_validation_rc_neg4" "(not (= (mod sizeofcmds 8) 0))" "nil")
    ("M47_hdr_drop_cputype_check" "macho_header_validation_rc_neg4" "(not (cputype-allowed? cputype flags)))" "nil)")
    ("M48_pie_err_neg8" "macho_pie_policy_rc_neg9"
      "((and (flag-set? flags 4) (= filetype 2) (not (pie-set? mh-flags)))\n            (meta-fail meta -9))"
      "((and (flag-set? flags 4) (= filetype 2) (not (pie-set? mh-flags)))\n            (meta-fail meta -8))")
    ("M49_pie_wrong_filetype_3" "macho_pie_policy_rc_neg9"
      "((and (flag-set? flags 4) (= filetype 2) (not (pie-set? mh-flags)))\n            (meta-fail meta -9))"
      "((and (flag-set? flags 4) (= filetype 3) (not (pie-set? mh-flags)))\n            (meta-fail meta -9))")
    ("M50_pie_disable_policy" "macho_pie_policy_rc_neg9"
      "((and (flag-set? flags 4) (= filetype 2) (not (pie-set? mh-flags)))\n            (meta-fail meta -9))"
      "((and nil (= filetype 2) (not (pie-set? mh-flags)))\n            (meta-fail meta -9))")
    ("M51_cmd_trailing_err_neg4" "macho_load_cmd_framing_rc_neg5"
      "(if (not (= rem-bytes 0))\n         (meta-fail meta -5)" "(if (not (= rem-bytes 0))\n         (meta-fail meta -4)")
    ("M52_cmd_rem_lt_8_err_neg4" "macho_load_cmd_framing_rc_neg5"
      "((< rem-bytes 8) (meta-fail meta -5))" "((< rem-bytes 8) (meta-fail meta -4))")
    ("M53_cmd_allow_sz_0" "macho_load_cmd_framing_rc_neg5"
      "((or (< cmdsize 8) (not (= (mod cmdsize 8) 0)) (> cmdsize rem-bytes))"
      "((or (< cmdsize 0) (not (= (mod cmdsize 8) 0)) (> cmdsize rem-bytes))")
    ("M54_cmd_allow_unaligned" "macho_load_cmd_framing_rc_neg5"
      "((or (< cmdsize 8) (not (= (mod cmdsize 8) 0)) (> cmdsize rem-bytes))" "((or (< cmdsize 8) nil (> cmdsize rem-bytes))")
    ("M55_cmd_allow_over_rem" "macho_load_cmd_framing_rc_neg5"
      "((or (< cmdsize 8) (not (= (mod cmdsize 8) 0)) (> cmdsize rem-bytes))"
      "((or (< cmdsize 8) (not (= (mod cmdsize 8) 0)) (> cmdsize (+ rem-bytes 8)))")
    ("M56_seg_short_err_neg5" "macho_segment64_bounds_prot_rc_neg6" "(if (< cmdsize 72)\n      -6" "(if (< cmdsize 72)\n      -5")
    ("M57_seg_bounds_err_neg7" "macho_segment64_bounds_prot_rc_neg6"
      "(not (= (fxand initprot maxprot) initprot)))\n           -6)" "(not (= (fxand initprot maxprot) initprot)))\n           -7)")
    ("M58_seg_drop_total_nsects" "macho_segment64_bounds_prot_rc_neg6" "(> nsects (- max-nsects total-sects))" "nil")
    ("M59_seg_drop_cmdsize_eq" "macho_segment64_bounds_prot_rc_neg6" "(not (= cmdsize (+ 72 (* 80 nsects))))" "nil")
    ("M60_seg_drop_vmaddr_neg" "macho_segment64_bounds_prot_rc_neg6"
      "(< vmaddr 0) (< vmsize 0) (< fileoff 0) (< filesize 0)" "nil (< vmsize 0) (< fileoff 0) (< filesize 0)")
    ("M61_seg_drop_fs_le_vm" "macho_segment64_bounds_prot_rc_neg6" "(> filesize vmsize)" "nil")
    ("M62_seg_drop_vm_ovf" "macho_segment64_bounds_prot_rc_neg6" "(> vmsize (- (max-fixnum) vmaddr))" "nil")
    ("M63_seg_drop_file_span" "macho_segment64_bounds_prot_rc_neg6" "(not (span-in-slice? fileoff filesize slice-len))" "nil")
    ("M64_seg_allow_maxprot_8" "macho_segment64_bounds_prot_rc_neg6" "(> maxprot 7) (> initprot 7)" "(> maxprot 8) (> initprot 7)")
    ("M65_seg_drop_init_sub_max" "macho_segment64_bounds_prot_rc_neg6" "(not (= (fxand initprot maxprot) initprot)))" "nil)")
    ("M66_sect_drop_vm_lo" "macho_section64_bounds_rc_neg6" "(< addr seg-vmaddr)" "nil")
    ("M67_sect_drop_tls_zfill" "macho_section64_bounds_rc_neg6"
      "(or (= stype 1) (= stype 12) (= stype 18))" "(or (= stype 1) (= stype 12))")
    ("M68_sect_bounds_err_neg7" "macho_section64_bounds_rc_neg6"
      "(> sz (- (+ fileoff filesize) off))))\n           -6)" "(> sz (- (+ fileoff filesize) off))))\n           -7)")
    ("M69_sect_drop_off_lt_fo" "macho_section64_bounds_rc_neg6" "(< off fileoff)" "nil")
    ("M70_sect_drop_end_gt_seg" "macho_section64_bounds_rc_neg6" "(> sz (- (+ fileoff filesize) off))))" "nil))")
    ("M71_wx_mask_7_needs_r" "macho_wx_policy_rc_neg8" "(= (fxand prot 6) 6)" "(= (fxand prot 7) 7)")
    ("M72_wx_drop_maxprot_check" "macho_wx_policy_rc_neg8"
      "((and (flag-set? flags 2) (or (wx-prot? initprot) (wx-prot? maxprot))) -8)" "((and (flag-set? flags 2) (wx-prot? initprot)) -8)")
    ("M73_wx_err_neg6" "macho_wx_policy_rc_neg8"
      "((and (flag-set? flags 2) (or (wx-prot? initprot) (wx-prot? maxprot))) -8)"
      "((and (flag-set? flags 2) (or (wx-prot? initprot) (wx-prot? maxprot))) -6)")
    ("M74_segov_err_neg6" "macho_segment_overlap_soundness_rc_neg10"
      "((or (and (> vmsize 0) (< vmaddr prev-vm-end))\n                    (and (> filesize 0) (< fileoff prev-file-end)))\n                -10)"
      "((or (and (> vmsize 0) (< vmaddr prev-vm-end))\n                    (and (> filesize 0) (< fileoff prev-file-end)))\n                -6)")
    ("M75_segov_drop_vm_mono" "macho_segment_overlap_soundness_rc_neg10" "(and (> vmsize 0) (< vmaddr prev-vm-end))" "nil")
    ("M76_segov_drop_file_mono" "macho_segment_overlap_soundness_rc_neg10" "(and (> filesize 0) (< fileoff prev-file-end))" "nil")
    ("M37_scan_clobber_vm_wm" "macho_scan_cmds_loop_watermark_non_overlap"
      "(nve (if (> vmsize 0) (+ vmaddr vmsize) prev-vm-end))" "(nve (+ vmaddr vmsize))")
    ("M77_lc_seg32_allow" "macho_aux_cmds_rc_neg7" "((= cmd 1) -6)" "((= cmd 1) 0)")
    ("M78_symtab_drop_sym_span" "macho_aux_cmds_rc_neg7"
      "(if (and (span-in-slice? symoff (* nsyms 16) slice-len)\n                     (span-in-slice? stroff strsize slice-len))"
      "(if (and t\n                     (span-in-slice? stroff strsize slice-len))")
    ("M79_symtab_drop_str_span" "macho_aux_cmds_rc_neg7"
      "(if (and (span-in-slice? symoff (* nsyms 16) slice-len)\n                     (span-in-slice? stroff strsize slice-len))"
      "(if (and (span-in-slice? symoff (* nsyms 16) slice-len)\n                     t)")
    ("M80_linkedit_drop_drs_43" "macho_aux_cmds_rc_neg7"
      "(or (= cmd 29) (= cmd 38) (= cmd 41) (= cmd 43) (= cmd 2147483699) (= cmd 2147483700))"
      "(or (= cmd 29) (= cmd 38) (= cmd 41) (= cmd 2147483699) (= cmd 2147483700))")
    ("M81_linkedit_drop_span" "macho_aux_cmds_rc_neg7"
      "((span-in-slice? (read-u32 buf (+ p 8) be) (read-u32 buf (+ p 12) be) slice-len)\n          0)\n         (t -7)))"
      "((span-in-slice? (read-u32 buf (+ p 8) be) (read-u32 buf (+ p 12) be) slice-len)\n          0)\n         (t 0)))")
    ("M82_main_allow_eoff_in_hdr" "macho_aux_cmds_rc_neg7"
      "(if (or (< eoff hdr-end) (>= eoff slice-len)) -7 0)" "(if (or (< eoff 0) (>= eoff slice-len)) -7 0)")
    ("M83_dyld_sz_err_neg5" "macho_aux_cmds_rc_neg7" "((not (= cmdsize 48)) -7)" "((not (= cmdsize 48)) -5)")
    ("M84_dyld_drop_export_span" "macho_aux_cmds_rc_neg7"
      "(span-in-slice? (read-u32 buf (+ p 40) be) (read-u32 buf (+ p 44) be) slice-len))" "t)")
    ("M85_dup_main_err_neg7" "macho_dup_main_and_uuid_rc_neg11"
      "((or (seen-bit? seen 2) (seen-bit? seen 4)) -11)" "((or (seen-bit? seen 2) (seen-bit? seen 4)) -7)")
    ("M86_dup_symtab_allow" "macho_dup_main_and_uuid_rc_neg11" "((seen-bit? seen 1) -11)" "((seen-bit? seen 1) 0)")
    ("M87_unixthread_main_allow" "macho_dup_main_and_uuid_rc_neg11" "(if (seen-bit? seen 2) -11 0)" "(if (seen-bit? seen 2) 0 0)")
    ("M88_enc_size_allow_over" "macho_encode_min64_size_and_check"
      "(if (or (< code-len 0) (> code-len 1048576)) -1 (+ 208 code-len))"
      "(if (or (< code-len 0) (> code-len 1048577)) -1 (+ 208 code-len))")
    ("M89_enc_check_drop_arm64" "macho_encode_min64_size_and_check"
      "(not (or (= cputype 16777223) (= cputype 16777228)))" "(not (= cputype 16777223))")
    ("M90_enc_check_allow_ft3" "macho_encode_min64_size_and_check"
      "(not (or (= filetype 1) (= filetype 2)))" "(not (or (= filetype 1) (= filetype 2) (= filetype 3)))")
    ("M91_enc_check_err_neg1" "macho_encode_min64_size_and_check"
      "((> (+ 208 code-len) (- dst-len wp)) -12)" "((> (+ 208 code-len) (- dst-len wp)) -1)")
    ("M92_enc_into_touch_dst" "macho_encode_min64_into_error_untouched"
      "(< (macho-encode-min64-check cputype filetype code-len (u8-vec-len dst) wp) 0))\n      dst"
      "(< (macho-encode-min64-check cputype filetype code-len (u8-vec-len dst) wp) 0))\n      (put-u8 dst wp 0)")
    ("M93_err_msg_collide_11_12" "macho_err_msg_complete"
      "(-11 \"macho: duplicate/conflicting load command or malformed LC_UUID\")" "(-11 \"macho: encoder destination buffer too small\")")
    ("M94_err_msg_corrupt_default" "macho_err_msg_complete" "(else \"macho: malformed\")" "(else \"macho: error\")")
    ("M95_valid_p_allow_neg1" "macho_validate_valid_wrapper_equiv"
      "(>= (macho-validate buf pos end flags max-ncmds max-nsects max-fat-arches) 0)"
      "(>= (macho-validate buf pos end flags max-ncmds max-nsects max-fat-arches) -1)")
    ("M96_enc_size_off_by_1" "witness_encode_roundtrip_arm64_flags15"
      "(if (or (< code-len 0) (> code-len 1048576)) -1 (+ 208 code-len))"
      "(if (or (< code-len 0) (> code-len 1048576)) -1 (+ 209 code-len))")
    ("M97_enc_size_reject_zero" "witness_encode_roundtrip_x64_flags15"
      "(if (or (< code-len 0) (> code-len 1048576)) -1 (+ 208 code-len))"
      "(if (or (<= code-len 0) (> code-len 1048576)) -1 (+ 208 code-len))")
    ("M98_fat_meta_is_fat_0" "witness_universal_fat_valid_and_overlap_reject"
      "(meta-write meta avail 1 nfat cpu0 ft0 tot-cmds tot-segs tot-sects mhf0 tot-feats)"
      "(meta-write meta avail 0 nfat cpu0 ft0 tot-cmds tot-segs tot-sects mhf0 tot-feats)")
    ("M99_wx_always_enforced" "witness_wx_and_pie_policy_reject"
      "((and (flag-set? flags 2) (or (wx-prot? initprot) (wx-prot? maxprot))) -8)" "((or (wx-prot? initprot) (wx-prot? maxprot)) -8)")
    ("M100_scan_drop_seen_update" "witness_seg_overlap_and_dup_main_reject" "(feat-or seen (cmd-seen-bit cmd))" "seen"))))
