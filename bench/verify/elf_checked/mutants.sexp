(suite
  (name "elf_checked")
  (source "lib/checked_mods/elf_checked.aln")
  (copy-libs ("result.aln"))
  (roots-file "bench/verify/elf_checked/elf_roots.txt")
  (roots-module "ElfCheckedExtracted")
  (extracted-mod "ElfCheckedExtracted")
  (extract-args ("--import-prelude" "--typed"))
  (proof-file "bench/verify/elf_checked/ElfCheckedProof.lean")
  (mutants (
    ("E01_flags_const_8" "elf64_flags_bounds_exact"
      "(def FLAG-REQUIRE-GNU-STACK () -> i64 16)" "(def FLAG-REQUIRE-GNU-STACK () -> i64 8)")
    ("E02_flags_valid_hi_32" "elf64_flags_bounds_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("E03_flags_valid_lo_m1" "elf64_flags_bounds_exact" "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("E04_meta_fail_s1_0" "elf64_meta_fail_clears_all_slots"
      "(meta-write-lo meta err -1 -1 -1 -1 -1 -1)" "(meta-write-lo meta err 0 -1 -1 -1 -1 -1)")
    ("E05_meta_fail_s6_0" "elf64_meta_fail_clears_all_slots"
      "(meta-write-lo meta err -1 -1 -1 -1 -1 -1)" "(meta-write-lo meta err -1 -1 -1 -1 -1 0)")
    ("E06_meta_fail_s2_0" "elf64_meta_fail_clears_all_slots"
      "(meta-write-lo meta err -1 -1 -1 -1 -1 -1)" "(meta-write-lo meta err -1 0 -1 -1 -1 -1)")
    ("E07_meta_rc_slot_1" "elf64_meta_fail_clears_all_slots"
      "(if (< (i64-vec-len meta) 14) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 14) -1 (get-i64 meta 1))")
    ("E08_meta_fail_err_0" "elf64_meta_fail_clears_all_slots"
      "(meta-write-lo meta err -1 -1 -1 -1 -1 -1)" "(meta-write-lo meta 0 -1 -1 -1 -1 -1 -1)")
    ("E09_pow2_accept_zero" "elf64_pow2_iff_exact_pow2"
      "(and (> x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 1)) 0))" "(and (>= x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 1)) 0))")
    ("E10_pow2_cap_below_2p59" "elf64_pow2_iff_exact_pow2"
      "(and (> x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 1)) 0))" "(and (> x 0) (<= x 576460752303423487) (= (fxand x (fx- x 1)) 0))")
    ("E11_pow2_sub_2" "elf64_pow2_iff_exact_pow2"
      "(and (> x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 1)) 0))" "(and (> x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 2)) 0))")
    ("E12_pow2_eq_1" "elf64_pow2_iff_exact_pow2"
      "(and (> x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 1)) 0))" "(and (> x 0) (<= x (max-fixnum)) (= (fxand x (fx- x 1)) 1))")
    ("E13_read_u64_top_17" "elf64_read_u64_safe_61bit_bounds" "((>= top 16) -1)" "((>= top 17) -1)")
    ("E14_read_u64_top_15" "elf64_read_u64_safe_61bit_bounds" "((>= top 16) -1)" "((>= top 15) -1)")
    ("E15_read_u64_top_ret_0" "elf64_read_u64_safe_61bit_bounds" "((>= top 16) -1)" "((>= top 16) 0)")
    ("E16_read_u64_span_7" "elf64_read_u64_safe_61bit_bounds" "(< (- end pos) 8))" "(< (- end pos) 7))")
    ("E17_ident_magic0_126" "witness_encoders_and_minimal_exec_roundtrip" "(= (get-u8 buf pos) 127)" "(= (get-u8 buf pos) 126)")
    ("E18_ident_magic1_68" "witness_encoders_and_minimal_exec_roundtrip"
      "(= (get-u8 buf (+ pos 1)) 69)" "(= (get-u8 buf (+ pos 1)) 68)")
    ("E19_ident_magic2_75" "witness_encoders_and_minimal_exec_roundtrip"
      "(= (get-u8 buf (+ pos 2)) 76)" "(= (get-u8 buf (+ pos 2)) 75)")
    ("E20_ident_magic3_71" "witness_encoders_and_minimal_exec_roundtrip"
      "(= (get-u8 buf (+ pos 3)) 70)" "(= (get-u8 buf (+ pos 3)) 71)")
    ("E21_ident_class_1" "witness_err_neg2_truncated_and_bad_ident" "(= (get-u8 buf (+ pos 4)) 2)" "(= (get-u8 buf (+ pos 4)) 1)")
    ("E22_ident_data_swap" "witness_err_neg2_truncated_and_bad_ident"
      "(= (get-u8 buf (+ pos 5)) (if be 2 1))" "(= (get-u8 buf (+ pos 5)) (if be 1 2))")
    ("E23_ident_version_2" "witness_encoders_and_minimal_exec_roundtrip"
      "(= (get-u8 buf (+ pos 6)) 1)" "(= (get-u8 buf (+ pos 6)) 2)")
    ("E24_ident_pad15_1" "witness_err_neg2_truncated_and_bad_ident" "(= (get-u8 buf (+ pos 15)) 0)" "(= (get-u8 buf (+ pos 15)) 1)")
    ("E25_e_type_allow_et_rel_always" "witness_err_neg3_bad_type_machine_version"
      "(or (= e-type 2) (= e-type 3) (and (= e-type 1) (bit-set? flags 2)))" "(or (= e-type 2) (= e-type 3) (and (= e-type 1) (or (bit-set? flags 2) t)))")
    ("E26_e_machine_allow_x86" "witness_err_neg3_bad_type_machine_version"
      "(or (= e-machine 62) (= e-machine 183) (= e-machine 243))"
      "(or (= e-machine 3) (= e-machine 62) (= e-machine 183) (= e-machine 243))")
    ("E27_e_machine_drop_arm64" "witness_valid_rich_le_and_be_elfs"
      "(or (= e-machine 62) (= e-machine 183) (= e-machine 243))" "(or (= e-machine 62) (= e-machine 243))")
    ("E28_e_version_2" "witness_err_neg3_bad_type_machine_version" "(not (= e-version 1)))" "(not (= e-version 2)))")
    ("E29_e_ehsize_60" "witness_err_neg4_ehdr_sizes_and_shn_loreserve" "((or (not (= e-ehsize 64))" "((or (not (= e-ehsize 60))")
    ("E30_pn_xnum_skip" "witness_err_neg4_ehdr_sizes_and_shn_loreserve" "(= e-phnum 65535)" "(= e-phnum 65536)")
    ("E31_shn_loreserve_shnum_skip" "witness_err_neg4_ehdr_sizes_and_shn_loreserve"
      "(>= e-shnum 65280)\n                (>= e-shstrndx 65280)" "(>= e-shnum 65535)\n                (>= e-shstrndx 65280)")
    ("E32_shn_loreserve_shstrndx_skip" "witness_err_neg4_ehdr_sizes_and_shn_loreserve"
      "(>= e-shnum 65280)\n                (>= e-shstrndx 65280)" "(>= e-shnum 65280)\n                (>= e-shstrndx 65535)")
    ("E33_zero_phnum_nonzero_phoff_ok" "witness_err_neg4_ehdr_sizes_and_shn_loreserve"
      "((or (and (= e-phnum 0) (not (= e-phoff 0)))\n                     (and (= e-shnum 0) (not (= e-shoff 0))))"
      "((or (and (= e-phnum 0) (< e-phoff 0))\n                     (and (= e-shnum 0) (not (= e-shoff 0))))")
    ("E34_ehdr_phoff_lt_65" "witness_encoders_and_minimal_exec_roundtrip"
      "(or (< e-phoff 64) (> e-phoff n) (> (* e-phnum 56) (- n e-phoff)))"
      "(or (< e-phoff 65) (> e-phoff n) (> (* e-phnum 56) (- n e-phoff)))")
    ("E35_pt_load_filesz_gt_memsz_ok" "elf64_scan_phdrs_pt_load_ascending_sound"
      "((or (> p-filesz p-memsz) (= p-memsz 0) (> p-offset n) (> p-filesz (- n p-offset))"
      "((or (= p-memsz 0) (> p-offset n) (> p-filesz (- n p-offset))")
    ("E36_pt_load_memsz_0_ok" "elf64_scan_phdrs_pt_load_ascending_sound"
      "((or (> p-filesz p-memsz) (= p-memsz 0) (> p-offset n) (> p-filesz (- n p-offset))"
      "((or (> p-filesz p-memsz) (> p-offset n) (> p-filesz (- n p-offset))")
    ("E37_pt_load_filesz_oob_ok" "elf64_scan_phdrs_pt_load_ascending_sound"
      "((or (> p-filesz p-memsz) (= p-memsz 0) (> p-offset n) (> p-filesz (- n p-offset))"
      "((or (> p-filesz p-memsz) (= p-memsz 0) (> p-offset n)")
    ("E38_user_va_limit_bump" "witness_err_neg6_segment_bounds_overflow_user_va"
      "(def- user-va-limit () -> i64 140737488355328)" "(def- user-va-limit () -> i64 140737488355500)")
    ("E39_pt_load_bounds_err_m5" "witness_err_neg6_segment_bounds_overflow_user_va"
      "(and (bit-set? flags 4) (> vaddr-end (user-va-limit))))\n       -6)"
      "(and (bit-set? flags 4) (> vaddr-end (user-va-limit))))\n       -5)")
    ("E40_wx_forbidden_drop_w" "elf64_wx_forbidden_and_gnu_relro_spec"
      "(and (not (bit-set? flags 1)) (bit-set? p-flags 2) (bit-set? p-flags 1)))" "(and (not (bit-set? flags 1)) (bit-set? p-flags 1)))")
    ("E41_wx_forbidden_allow_wx" "elf64_wx_forbidden_and_gnu_relro_spec"
      "(and (not (bit-set? flags 1)) (bit-set? p-flags 2) (bit-set? p-flags 1)))" "nil)")
    ("E42_pt_load_pflags_8" "elf64_wx_forbidden_and_gnu_relro_spec"
      "      ((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -7)\n      ((not (load-align-ok? p-vaddr p-offset p-align)) -8)"
      "      ((or (< p-flags 0) (> p-flags 8) (wx-forbidden? p-flags flags)) -7)\n      ((not (load-align-ok? p-vaddr p-offset p-align)) -8)")
    ("E43_pt_load_wx_err_m6" "witness_err_neg7_wx_and_page_wx_conflict"
      "      ((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -7)\n      ((not (load-align-ok? p-vaddr p-offset p-align)) -8)"
      "      ((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -6)\n      ((not (load-align-ok? p-vaddr p-offset p-align)) -8)")
    ("E44_page_wx_disable" "elf64_page_wx_conflict_impossible" "(= (/ p-vaddr 4096) prev-end-page)" "(= (/ p-vaddr 4096) -2)")
    ("E45_page_wx_err_m6" "elf64_page_wx_conflict_impossible"
      "(wx-forbidden? (or-flags prev-p-flags p-flags) flags))\n       -7)"
      "(wx-forbidden? (or-flags prev-p-flags p-flags) flags))\n       -6)")
    ("E46_align_skip_uncond_4k" "elf64_load_align_ok_spec"
      "((not (= (mod p-vaddr 4096) (mod p-offset 4096))) nil)" "((not (= (mod p-vaddr 4096) (mod p-offset 4096))) t)")
    ("E47_align_min_2048" "elf64_load_align_ok_spec"
      "((or (< p-align 4096) (> p-align 1073741824) (not (elf64-pow2? p-align))) nil)"
      "((or (< p-align 2048) (> p-align 1073741824) (not (elf64-pow2? p-align))) nil)")
    ("E48_align_max_2g" "elf64_load_align_ok_spec"
      "((or (< p-align 4096) (> p-align 1073741824) (not (elf64-pow2? p-align))) nil)"
      "((or (< p-align 4096) (> p-align 2147483648) (not (elf64-pow2? p-align))) nil)")
    ("E49_align_skip_pow2" "elf64_load_align_ok_spec"
      "((or (< p-align 4096) (> p-align 1073741824) (not (elf64-pow2? p-align))) nil)"
      "((or (< p-align 4096) (> p-align 1073741824)) nil)")
    ("E50_align_congruence_t" "elf64_load_align_ok_spec" "(t (= (mod p-vaddr p-align) (mod p-offset p-align)))))" "(t t)))")
    ("E51_overlap_disable" "elf64_scan_phdrs_pt_load_ascending_sound"
      "((and (> load-cnt 0) (< p-vaddr max-va)) -9)" "((and (> load-cnt 0) (< p-vaddr -1)) -9)")
    ("E52_overlap_err_m8" "witness_err_neg9_overlapping_pt_load"
      "((and (> load-cnt 0) (< p-vaddr max-va)) -9)" "((and (> load-cnt 0) (< p-vaddr max-va)) -8)")
    ("E53_entry_check_err_m9" "witness_err_neg10_missing_load_and_bad_entry"
      "((and (> e-entry 0) (not entry-ok)) (meta-fail meta -10))" "((and (> e-entry 0) (not entry-ok)) (meta-fail meta -9))")
    ("E54_gnu_stack_req_drop_et_dyn" "elf64_et_dyn_and_flag_require_gnu_stack"
      "(or (= e-type 3) (bit-set? flags 16))" "(bit-set? flags 16)")
    ("E55_gnu_stack_req_drop_flag" "elf64_et_dyn_and_flag_require_gnu_stack" "(or (= e-type 3) (bit-set? flags 16))" "(= e-type 3)")
    ("E56_gnu_stack_dup_allow" "elf64_validate_other_phdr_security" "((bit-set? seg-flags 2) -12)" "((bit-set? seg-flags 2) 0)")
    ("E57_gnu_stack_allow_exec" "elf64_wx_forbidden_and_gnu_relro_spec"
      "((or (< p-flags 0) (> p-flags 7) (and (not (bit-set? flags 1)) (bit-set? p-flags 1))) -7)"
      "((or (< p-flags 0) (> p-flags 7)) -7)")
    ("E58_gnu_stack_err_m6" "elf64_wx_forbidden_and_gnu_relro_spec"
      "((or (< p-flags 0) (> p-flags 7) (and (not (bit-set? flags 1)) (bit-set? p-flags 1))) -7)"
      "((or (< p-flags 0) (> p-flags 7) (and (not (bit-set? flags 1)) (bit-set? p-flags 1))) -6)")
    ("E59_gnu_relro_pflags_8" "elf64_wx_forbidden_and_gnu_relro_spec"
      "((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -7)\n         ((or (> p-filesz p-memsz)"
      "((or (< p-flags 0) (> p-flags 8) (wx-forbidden? p-flags flags)) -7)\n         ((or (> p-filesz p-memsz)")
    ("E60_gnu_relro_allow_wx" "elf64_wx_forbidden_and_gnu_relro_spec"
      "((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -7)\n         ((or (> p-filesz p-memsz)"
      "((or (< p-flags 0) (> p-flags 7)) -7)\n         ((or (> p-filesz p-memsz)")
    ("E61_interp_dup_allow" "elf64_validate_other_phdr_security"
      "((or (bit-set? seg-flags 64) (> load-cnt 0) (< p-filesz 2) (> p-filesz 4096)) -11)"
      "((or (> load-cnt 0) (< p-filesz 2) (> p-filesz 4096)) -11)")
    ("E62_interp_after_load_allow" "elf64_validate_other_phdr_security"
      "((or (bit-set? seg-flags 64) (> load-cnt 0) (< p-filesz 2) (> p-filesz 4096)) -11)"
      "((or (bit-set? seg-flags 64) (< p-filesz 2) (> p-filesz 4096)) -11)")
    ("E63_interp_leading_slash_skip" "elf64_validate_other_phdr_security"
      "((not (= (get-u8 buf start) 47)) nil)" "((not (= (get-u8 buf start) 47)) t)")
    ("E64_interp_min_1" "elf64_validate_other_phdr_security" "((< filesz 2) nil)" "((< filesz 1) nil)")
    ("E65_interp_max_4097" "elf64_validate_other_phdr_security" "((> filesz 4096) nil)" "((> filesz 4097) nil)")
    ("E66_interp_nul_skip" "elf64_validate_other_phdr_security"
      "((not (= (get-u8 buf (+ start (- filesz 1))) 0)) nil)" "((not (= (get-u8 buf (+ start (- filesz 1))) 0)) t)")
    ("E67_interp_dotdot_slash" "elf64_validate_other_phdr_security" "((= b 47) (if (= seg-st 2) -1 0))" "((= b 47) 0)")
    ("E68_interp_dot_state" "elf64_validate_other_phdr_security"
      "((= b 46) (cond ((= seg-st 0) 1) ((= seg-st 1) 2) (t 3)))" "((= b 46) 3)")
    ("E69_tls_dup_allow" "elf64_validate_other_phdr_security"
      "((or (bit-set? seg-flags 16) (> p-filesz p-memsz)" "((or (> p-filesz p-memsz)")
    ("E70_phdr_after_load_allow" "elf64_validate_other_phdr_security"
      "((or (bit-set? seg-flags 32) (> load-cnt 0)" "((or (bit-set? seg-flags 32)")
    ("E71_phdr_dup_allow" "elf64_validate_other_phdr_security" "((or (bit-set? seg-flags 32) (> load-cnt 0)" "((or (> load-cnt 0)")
    ("E72_phdr_unmapped_err_m11" "witness_err_neg12_tls_phdr_dynamic_stack_dup"
      "((and (bit-set? seg-flags 32) (not phdr-mapped)) (meta-fail meta -12))"
      "((and (bit-set? seg-flags 32) (not phdr-mapped)) (meta-fail meta -11))")
    ("E73_dynamic_dup_allow" "elf64_validate_other_phdr_security" "((bit-set? seg-flags 8) -12)" "((bit-set? seg-flags 8) 0)")
    ("E74_shdr_null_flags_skip" "elf64_shdr_security" "(or (not (= sh-type 0)) (not (= sh-flags 0))" "(or (not (= sh-type 0))")
    ("E75_shdr_oob_skip" "elf64_shdr_security"
      "((and (not (= sh-type 8)) (or (> sh-offset n) (> sh-size (- n sh-offset)))) -13)"
      "((and (not (= sh-type 8)) (> sh-offset n)) -13)")
    ("E76_shdr_align_pow2_skip" "elf64_shdr_security"
      "((and (> sh-align 1) (or (not (elf64-pow2? sh-align)) (not (= (mod sh-addr sh-align) 0)))) -13)"
      "((and (> sh-align 1) (or (not (elf64-pow2? 4)) (not (= (mod sh-addr sh-align) 0)))) -13)")
    ("E77_shdr_addr_align_skip" "elf64_shdr_security"
      "((and (> sh-align 1) (or (not (elf64-pow2? sh-align)) (not (= (mod sh-addr sh-align) 0)))) -13)"
      "((and (> sh-align 1) (not (elf64-pow2? sh-align))) -13)")
    ("E78_enc_ehdr_shnum_loreserve_skip" "elf64_encoders_error_leave_dst_untouched"
      "(< e-phnum 0) (>= e-phnum 65535) (< e-shnum 0) (>= e-shnum 65280)"
      "(< e-phnum 0) (>= e-phnum 65535) (< e-shnum 0) (>= e-shnum 65535)")
    ("E79_enc_ehdr_shstrndx_loreserve_skip" "elf64_encoders_error_leave_dst_untouched"
      "(>= e-shstrndx 65280)\n           (and (= e-phnum 0)" "(>= e-shstrndx 65535)\n           (and (= e-phnum 0)")
    ("E80_enc_ehdr_dirty_err" "elf64_encoders_error_leave_dst_untouched"
      "(if (< (elf64-encode-ehdr-check e-type e-machine e-entry e-phoff e-phnum e-shoff\n                                    e-shnum e-shstrndx flags (u8-vec-len dst) dst-off)\n           0)\n      dst"
      "(if (< (elf64-encode-ehdr-check e-type e-machine e-entry e-phoff e-phnum e-shoff\n                                    e-shnum e-shstrndx flags (u8-vec-len dst) dst-off)\n           0)\n      (put-u8 dst 0 127)")
    ("E81_enc_ehdr_magic_126" "witness_encoders_and_minimal_exec_roundtrip"
      "((d0 !u8-vec) (put-u8 (put-u8 (put-u8 (put-u8 dst dst-off 127)" "((d0 !u8-vec) (put-u8 (put-u8 (put-u8 (put-u8 dst dst-off 126)")
    ("E82_enc_ehdr_be_swap" "witness_encoders_and_minimal_exec_roundtrip" "(+ dst-off 5) (if be 2 1))" "(+ dst-off 5) (if be 1 2))")
    ("E83_enc_phdr_dirty_err" "elf64_encoders_error_leave_dst_untouched"
      "(if (< (elf64-encode-phdr-check p-type p-flags p-offset p-vaddr p-paddr p-filesz p-memsz\n                                    p-align flags (u8-vec-len dst) dst-off)\n           0)\n      dst"
      "(if (< (elf64-encode-phdr-check p-type p-flags p-offset p-vaddr p-paddr p-filesz p-memsz\n                                    p-align flags (u8-vec-len dst) dst-off)\n           0)\n      (put-u8 dst 0 1)")
    ("E84_enc_phdr_gnu_stack_wx" "elf64_encoders_error_leave_dst_untouched"
      "((or (> p-flags 7) (and (not (bit-set? flags 1)) (bit-set? p-flags 1))) -7)\n         ((> p-filesz p-memsz) -6)"
      "((> p-flags 7) -7)\n         ((> p-filesz p-memsz) -6)")
    ("E85_enc_phdr_gnu_relro_pflags_8" "elf64_encoders_error_leave_dst_untouched"
      "((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -7)\n         ((> p-filesz p-memsz) -6)"
      "((or (< p-flags 0) (> p-flags 8) (wx-forbidden? p-flags flags)) -7)\n         ((> p-filesz p-memsz) -6)")
    ("E86_enc_phdr_gnu_relro_allow_wx" "elf64_encoders_error_leave_dst_untouched"
      "((or (< p-flags 0) (> p-flags 7) (wx-forbidden? p-flags flags)) -7)\n         ((> p-filesz p-memsz) -6)"
      "((or (< p-flags 0) (> p-flags 7)) -7)\n         ((> p-filesz p-memsz) -6)")
    ("E87_enc_min_size_177" "witness_encoders_and_minimal_exec_roundtrip"
      "(if (or (< code-len 1) (> code-len (- (max-fixnum) 176))) -1 (+ 176 code-len)))"
      "(if (or (< code-len 1) (> code-len (- (max-fixnum) 176))) -1 (+ 177 code-len)))")
    ("E88_enc_min_dirty_err" "elf64_encoders_error_leave_dst_untouched"
      "(if (< total 0)\n        dst" "(if (< total 0)\n        (put-u8 dst 0 127)")
    ("E89_enc_min_phnum_1" "witness_encoders_and_minimal_exec_roundtrip"
      "(elf64-encode-ehdr-into 2 e-machine (+ base-vaddr 176)\n                                                     64 2 0 0 0 flags dst dst-off))"
      "(elf64-encode-ehdr-into 2 e-machine (+ base-vaddr 176)\n                                                     64 1 0 0 0 flags dst dst-off))")
    ("E90_enc_min_gnu_stack_rwx" "witness_encoders_and_minimal_exec_roundtrip"
      "(elf64-encode-phdr-into 1685382481 6 0 0 0" "(elf64-encode-phdr-into 1685382481 7 0 0 0")
    ("E91_phdr_vaddr_tiein_skip" "elf64_phdr_vaddr_memsz_tiein_spec" "(= (+ load-va (- phdr-off load-off)) phdr-va)" "t")
    ("E92_phdr_memsz_span_skip" "elf64_phdr_vaddr_memsz_tiein_spec" "(<= (+ phdr-va phdr-memsz) (+ load-va load-memsz))" "t")
    ("E93_phdr_memsz_eq_filesz_relax_ge" "elf64_phdr_vaddr_memsz_tiein_spec"
      "(= phdr-memsz phdr-filesz)" "(>= phdr-memsz phdr-filesz)")
    ("E94_other_phdr_filesz_ge_memsz" "witness_et_exec_other_phdrs_and_eof"
      "(if (or (> p-filesz p-memsz) (> p-offset n) (> p-filesz (- n p-offset))) -6 0)"
      "(if (or (>= p-filesz p-memsz) (> p-offset n) (> p-filesz (- n p-offset))) -6 0)")
    ("E95_other_phdr_filesz_gt_memsz_skip" "witness_et_exec_other_phdrs_and_eof"
      "(if (or (> p-filesz p-memsz) (> p-offset n) (> p-filesz (- n p-offset))) -6 0)"
      "(if (or (> p-offset n) (> p-filesz (- n p-offset))) -6 0)")
    ("E96_other_phdr_eof_ge" "witness_et_exec_other_phdrs_and_eof"
      "(if (or (> p-filesz p-memsz) (> p-offset n) (> p-filesz (- n p-offset))) -6 0)"
      "(if (or (> p-filesz p-memsz) (> p-offset n) (>= p-filesz (- n p-offset))) -6 0)")
    ("E97_page_wx_drop_or_flags_accum" "elf64_scan_phdrs_three_load_page_wx_accum"
      "(= npep prev-end-page))\n                                (or-flags prev-p-flags p-flags)"
      "(= npep prev-end-page))\n                                p-flags")
    ("E98_or_flags_and" "elf64_scan_phdrs_three_load_page_wx_accum" "(fxor a b)" "(fxand a b)")
    ("E99_enc_ehdr_shstrndx_gt_shnum" "witness_encoders_aa_buf_and_shdr_bounds"
      "(or (< e-shstrndx 0) (>= e-shstrndx e-shnum))" "(or (< e-shstrndx 0) (> e-shstrndx e-shnum))")
    ("E100_enc_ehdr_shoff_le_64" "witness_encoders_aa_buf_and_shdr_bounds"
      "(and (> e-shnum 0) (< e-shoff 64))" "(and (> e-shnum 0) (<= e-shoff 64))")
    ("E101_put_u8_drop_zero_byte" "witness_encoders_aa_buf_and_shdr_bounds" "(>= b 0) (<= b 255)" "(> b 0) (<= b 255)")
    ("E102_put_u8_drop_255_byte" "witness_encoders_aa_buf_and_shdr_bounds" "(>= b 0) (<= b 255)" "(>= b 0) (< b 255)")
    ("E103_phdr_memsz_oversize_allowed" "elf64_validate_other_phdr_security"
      "((not (= p-memsz (* e-phnum 56))) -12)" "((not (= p-memsz (* e-phnum 56))) 0)")
    ("K01_page_shift_1048575" "kimg_page_spec" "(+ (* hi 1048576) (/ lo 4096))" "(+ (* hi 1048575) (/ lo 4096))")
    ("K02_last_page_round_4096" "kimg_last_page_spec" "(/ (+ (+ alo mlo) 4095) 4096)" "(/ (+ (+ alo mlo) 4096) 4096)")
    ("K03_le_strict_lo" "kimg_le_spec"
      "(or (< ahi bhi) (and (= ahi bhi) (<= alo blo)))" "(or (< ahi bhi) (and (= ahi bhi) (< alo blo)))")
    ("K04_file_in_drop_flo" "kimg_file_in_spec" "(slo (+ olo flo))" "(slo olo)")
    ("K05_in_span_le_filesz" "kimg_in_span_spec" "(and (= dhi fhi) (< nlo flo))" "(and (= dhi fhi) (<= nlo flo))")
    ("K06_in_span_no_borrow" "kimg_in_span_spec"
      "(if (< dlo 0) (- (- ehi vhi) 1) (- ehi vhi))" "(if (< dlo 0) (- ehi vhi) (- ehi vhi))")
    ("K07_memsz_zero_ok" "kimg_load_file_rc_sound"
      "((or (and (= mhi 0) (= mlo 0)) (not (kimg-le? fhi flo mhi mlo))) -6)" "((not (kimg-le? fhi flo mhi mlo)) -6)")
    ("K08_filesz_gt_memsz_ok" "kimg_load_file_rc_sound"
      "((or (and (= mhi 0) (= mlo 0)) (not (kimg-le? fhi flo mhi mlo))) -6)" "((and (= mhi 0) (= mlo 0)) -6)")
    ("K09_file_range_skip" "kimg_load_file_rc_sound"
      "((not (kimg-file-in? n ohi olo fhi flo)) -7)" "((not (kimg-file-in? n ohi olo 0 0)) -7)")
    ("K10_align_hi_skip" "kimg_load_file_rc_sound"
      "((or (not (= ahi 0)) (< alo 4096) (not (elf64-pow2? alo))" "((or (< alo 4096) (not (elf64-pow2? alo))")
    ("K11_align_min_2048" "kimg_load_file_rc_sound" "(< alo 4096) (not (elf64-pow2? alo))" "(< alo 2048) (not (elf64-pow2? alo))")
    ("K12_align_pow2_skip" "kimg_load_file_rc_sound" "(< alo 4096) (not (elf64-pow2? alo))" "(< alo 4096) (not (elf64-pow2? 4096))")
    ("K13_offset_congruence_4096_only" "kimg_load_file_rc_sound"
      "(not (= (mod olo alo) (mod vlo alo)))" "(not (= (mod olo 4096) (mod vlo 4096)))")
    ("K14_wx_allow" "kimg_load_file_rc_sound"
      "((or (> pf 7) (and (bit-set? pf 2) (bit-set? pf 1))) -9)" "((or (> pf 7) (and (bit-set? pf 2) (bit-set? pf 4))) -9)")
    ("K15_pflags_8" "kimg_load_file_rc_sound"
      "((or (> pf 7) (and (bit-set? pf 2) (bit-set? pf 1))) -9)" "((or (> pf 8) (and (bit-set? pf 2) (bit-set? pf 1))) -9)")
    ("K16_va_wrap_skip" "kimg_load_span_rc_sound" "((> vl (kimg-max-page)) -10)" "((> vl (+ (kimg-max-page) 1)) -10)")
    ("K17_va_null_page" "kimg_load_span_rc_sound"
      "(and (>= vs 1) (<= vl (kimg-low-max-page mach)))" "(and (>= vs 0) (<= vl (kimg-low-max-page mach)))")
    ("K18_x86_low_max_2p47" "elf64_kernel_load_canonical_va"
      "(if (= mach 62) 34359738367 68719476735)" "(if (= mach 62) 34359738368 68719476735)")
    ("K19_a64_low_max_2p48" "elf64_kernel_load_canonical_va"
      "(if (= mach 62) 34359738367 68719476735)" "(if (= mach 62) 34359738367 68719476736)")
    ("K20_x86_high_min_hole" "elf64_kernel_load_canonical_va"
      "(if (= mach 62) 4503565267632128 4503530907893760)" "(if (= mach 62) 4503565267632127 4503530907893760)")
    ("K21_a64_high_min_hole" "elf64_kernel_load_canonical_va"
      "(if (= mach 62) 4503565267632128 4503530907893760)" "(if (= mach 62) 4503565267632128 4503530907893759)")
    ("K22_pa_null_page" "kimg_load_span_rc_sound"
      "((or (< ps 1) (> pl (kimg-low-max-page mach))) -13)" "((or (< ps 0) (> pl (kimg-low-max-page mach))) -13)")
    ("K23_pa_low_bound_skip" "kimg_load_span_rc_sound" "((or (< ps 1) (> pl (kimg-low-max-page mach))) -13)" "((< ps 1) -13)")
    ("K24_va_overlap_strict" "kimg_pair_rc_sound" "((and (<= vs1 vl2) (<= vs2 vl1)) -14)" "((and (<= vs1 vl2) (< vs2 vl1)) -14)")
    ("K25_pa_overlap_strict" "kimg_pair_rc_sound" "((and (<= ps1 pl2) (<= ps2 pl1)) -15)" "((and (< ps1 pl2) (<= ps2 pl1)) -15)")
    ("K26_pair_scan_ignore_rc" "kimg_pair_scan_sound"
      "(if (< rc 0) rc (kimg-pair-scan buf base (+ j 1) vs vl ps pl (- rem 1)))"
      "(if (< rc -14) rc (kimg-pair-scan buf base (+ j 1) vs vl ps pl (- rem 1)))")
    ("K27_pair_scan_from_1" "kimg_phdr_rc_sound"
      "(kimg-pair-scan buf base 0 (kimg-seg-vs buf base i)" "(kimg-pair-scan buf base 1 (kimg-seg-vs buf base i)")
    ("K28_pair_scan_skip_second" "kimg_phdr_rc_sound"
      "((> i 0)\n               (kimg-pair-scan" "((> i 1)\n               (kimg-pair-scan")
    ("K29_scan_ignore_phdr_rc" "kimg_scan_sound"
      "(if (< rc 0)\n           rc\n           (kimg-scan" "(if (< rc -9)\n           rc\n           (kimg-scan")
    ("K30_seg_vl_uses_filesz" "kimg_seg_pages"
      "(kimg-last-page (kimg-u32 buf base i 20) (kimg-u32 buf base i 16)\n                    (kimg-u32 buf base i 44) (kimg-u32 buf base i 40))"
      "(kimg-last-page (kimg-u32 buf base i 20) (kimg-u32 buf base i 16)\n                    (kimg-u32 buf base i 36) (kimg-u32 buf base i 32))")
    ("K31_seg_ps_uses_vaddr" "kimg_seg_pages"
      "(kimg-page (kimg-u32 buf base i 28) (kimg-u32 buf base i 24))" "(kimg-page (kimg-u32 buf base i 20) (kimg-u32 buf base i 16))")
    ("K32_entry_init_ok" "kimg_accept_core" "nil phnum)))" "t phnum)))")
    ("K33_entry_any_flags" "elf64_kernel_entry_file_backed_exec"
      "(bit-set? (kimg-u32 buf base i 4) 1)" "(bit-set? (kimg-u32 buf base i 4) 4)")
    ("K34_entry_uses_memsz" "elf64_kernel_entry_file_backed_exec"
      "(kimg-u32 buf base i 36) (kimg-u32 buf base i 32))))" "(kimg-u32 buf base i 44) (kimg-u32 buf base i 40))))")
    ("K35_ehdr_riscv" "kimg_ehdr_rc_sound" "(or (= mach 62) (= mach 183)))" "(or (= mach 62) (= mach 183) (= mach 243)))")
    ("K36_ehdr_phnum_65" "kimg_ehdr_rc_sound" "(< phnum 1) (> phnum 64))" "(< phnum 1) (> phnum 65))")
    ("K37_ehdr_phoff_hi_skip" "kimg_ehdr_rc_sound"
      "((or (not (= (read-u32 buf (+ pos 36) nil) 0)) (< phoff 64)" "((or (< phoff 64)")
    ("K38_ehdr_table_48" "kimg_ehdr_rc_sound" "(> (* phnum 56) (- n phoff)))" "(> (* phnum 48) (- n phoff)))")
    ("K39_ehdr_big_endian" "kimg_ehdr_rc_sound" "(not (ident-ok? buf pos nil))" "(not (ident-ok? buf pos t))")
    ("K40_top_ignore_scan" "kimg_accept_core" "(if (< rc 0) rc n)" "(if (< rc -16) rc n)")
    ("K41_file_in_cap_zero" "witness_kernel_positive_x86_64" "(and (< shi 268435456)" "(and (< shi 0)")
    ("K42_drop_aarch64" "witness_kernel_positive_aarch64" "(or (= mach 62) (= mach 183)))" "(or (= mach 62) (= mach 62)))")
    ("K43_a64_low_max_x86" "witness_kernel_neg_canonical_hole"
      "(if (= mach 62) 34359738367 68719476735)" "(if (= mach 62) 34359738367 34359738367)")
    ("K44_wx_code_m8" "witness_kernel_neg_wx_flags" "(bit-set? pf 1))) -9)" "(bit-set? pf 1))) -8)")
    ("K45_va_overlap_code_m15" "witness_kernel_neg_shared_va_page" "(<= vs2 vl1)) -14)" "(<= vs2 vl1)) -15)")
    ("K46_pa_overlap_code_m14" "witness_kernel_neg_shared_pa_page" "(<= ps2 pl1)) -15)" "(<= ps2 pl1)) -14)")
    ("K47_va_wrap_code_m12" "witness_kernel_neg_va_pa_wraparound" "((> vl (kimg-max-page)) -10)" "((> vl (kimg-max-page)) -12)")
    ("K48_pa_wrap_code_m13" "witness_kernel_neg_va_pa_wraparound" "((> pl (kimg-max-page)) -12)" "((> pl (kimg-max-page)) -13)")
    ("K49_canon_code_m10" "witness_kernel_neg_canonical_hole"
      "(>= vs (kimg-high-min-page mach)))) -11)" "(>= vs (kimg-high-min-page mach)))) -10)")
    ("K50_align_code_m7" "witness_kernel_neg_alignment"
      "(not (= (mod plo 4096) (mod vlo 4096))))\n       -8)" "(not (= (mod plo 4096) (mod vlo 4096))))\n       -7)")
    ("K51_entry_code_m15" "witness_kernel_neg_entry" "((>= i phnum) (if eok 0 -16))" "((>= i phnum) (if eok 0 -15))")
    ("K52_phoff_code_m4" "witness_kernel_neg_ehdr"
      "(> (* phnum 56) (- n phoff)))\n           -5)" "(> (* phnum 56) (- n phoff)))\n           -4)")
    ("K53_align_congruence_drop" "kimg_load_file_rc_sound"
      "(not (= (mod olo alo) (mod vlo alo)))" "(not (= (mod olo alo) (mod olo alo)))")
    ("K54_align_congruence_vlo_4k" "witness_kernel_neg_alignment"
      "(not (= (mod olo alo) (mod vlo alo)))" "(not (= (mod olo alo) (mod vlo 4096)))")
    ("K55_paddr_congruence_drop" "kimg_load_file_rc_sound"
      "(not (= (mod plo 4096) (mod vlo 4096))))" "(not (= (mod vlo 4096) (mod vlo 4096))))")
    ("K56_paddr_congruence_2048" "witness_kernel_neg_alignment"
      "(not (= (mod plo 4096) (mod vlo 4096))))" "(not (= (mod plo 2048) (mod vlo 2048))))")
    ("K57_entry_drop_pf_r" "elf64_kernel_entry_file_backed_exec" "(bit-set? (kimg-u32 buf base i 4) 4)" "t")
    ("K58_entry_exec_only" "witness_kernel_neg_entry" "(bit-set? (kimg-u32 buf base i 4) 4)" "(bit-set? (kimg-u32 buf base i 4) 1)")
    ("K59_file_in_carry_drop" "kimg_file_in_spec" "(shi (+ (+ ohi fhi) (/ slo 4294967296))))" "(shi (+ ohi fhi)))")
    ("K60_file_in_carry_2p33" "witness_kernel_neg_file_range_carry" "(/ slo 4294967296)" "(/ slo 8589934592)")
    ("K61_file_in_unfolded_sum" "kimg_limb_arith_61bit"
      "(let* ((slo (+ olo flo))\n           (shi (+ (+ ohi fhi) (/ slo 4294967296))))\n      (and (< shi 268435456) (<= (+ (* shi 4294967296) (mod slo 4294967296)) n))))"
      "(and (< (+ ohi fhi) 268435456) (<= (+ (* (+ ohi fhi) 4294967296) (+ olo flo)) n)))")
    ("K62_file_in_double_carry" "kimg_file_in_spec" "(mod slo 4294967296)) n)" "slo) n)")
    ("K63_non_load_validated" "witness_kernel_positive_flanked_and_pos"
      "(if (not (= (kimg-u32 buf base i 0) 1))\n      0" "(if nil\n      0")
    ("K64_base_drops_pos" "witness_kernel_positive_flanked_and_pos"
      "(kimg-scan buf (+ pos (read-u32 buf (+ pos 32) nil))" "(kimg-scan buf (read-u32 buf (+ pos 32) nil)")
    ("E111_entry_read_from_phoff" "elf64_validate_after_ehdr"
      "(e-machine (read-u16 buf (+ pos 18) be))\n                  (e-entry (read-u64-at buf (+ pos 24) be))"
      "(e-machine (read-u16 buf (+ pos 18) be))\n                  (e-entry (read-u64-at buf (+ pos 32) be))")
    ("E112_meta_rc_reads_slot_2" "elf64_validate_of_phdr_fail"
      "(if (< (i64-vec-len meta) 14) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 14) -1 (get-i64 meta 2))")
    ("E113_meta_rc_rejects_14_slots" "elf64_validate_of_shdr_fail"
      "(if (< (i64-vec-len meta) 14) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 15) -1 (get-i64 meta 0))")
    ("E104_meta_rc_slot_gets_type" "elf64_validate_of_all_ok" "(put-i64 meta 0 s0)" "(put-i64 meta 0 s1)")
    ("E105_bad_args_code_m2" "witness_err_neg1_args_flags_caps"
      "(< max-shdrs 0) (> max-shdrs 65535))\n      -1" "(< max-shdrs 0) (> max-shdrs 65535))\n      -2")
    ("E106_shstrndx_code_m4" "witness_err_neg5_table_oob_shstrndx_and_u64_overflow"
      "((if (= e-shnum 0) (not (= e-shstrndx 0)) (>= e-shstrndx e-shnum)) -5)"
      "((if (= e-shnum 0) (not (= e-shstrndx 0)) (>= e-shstrndx e-shnum)) -4)")
    ("E107_exec_stack_code_m8" "witness_err_neg7_gnu_stack_and_gnu_relro"
      "((or (< p-flags 0) (> p-flags 7) (and (not (bit-set? flags 1)) (bit-set? p-flags 1))) -7)"
      "((or (< p-flags 0) (> p-flags 7) (and (not (bit-set? flags 1)) (bit-set? p-flags 1))) -8)")
    ("E108_load_align_code_m9" "witness_err_neg8_p_align_and_congruence"
      "(wx-forbidden? p-flags flags)) -7)\n      ((not (load-align-ok? p-vaddr p-offset p-align)) -8)"
      "(wx-forbidden? p-flags flags)) -7)\n      ((not (load-align-ok? p-vaddr p-offset p-align)) -9)")
    ("E109_interp_relative_ok" "witness_err_neg11_pt_interp_security"
      "((not (= (get-u8 buf start) 47)) nil)" "((not (= (get-u8 buf start) 47)) (> filesz 2))")
    ("E110_shdr_oob_code_m12" "witness_err_neg13_shdr_security"
      "((and (not (= sh-type 8)) (or (> sh-offset n) (> sh-size (- n sh-offset)))) -13)"
      "((and (not (= sh-type 8)) (or (> sh-offset n) (> sh-size (- n sh-offset)))) -12)")
    ("K65_read_u32_le_top_byte_2x" "kimg_read_u32_limb"
      "(+ (+ (+ b0 (* b1 256)) (* b2 65536)) (* b3 16777216))"
      "(+ (+ (+ b0 (* b1 256)) (* b2 65536)) (* b3 33554432))")
    ("K66_kimg_u32_doubled" "kimg_u32_limb"
      "(read-u32 buf (+ (+ base (* i 56)) fo) nil))" "(* 2 (read-u32 buf (+ (+ base (* i 56)) fo) nil)))")
    ("K67_bit1_inverted" "kimg_bit1_spec" "(1 (= (mod mask 2) 1))" "(1 (= (mod mask 2) 0))")
    ("K68_bit2_inverted" "kimg_bit2_spec" "(2 (= (mod (/ mask 2) 2) 1))" "(2 (= (mod (/ mask 2) 2) 0))")
    ("K69_bit4_inverted" "kimg_bit4_spec" "(4 (= (mod (/ mask 4) 2) 1))" "(4 (= (mod (/ mask 4) 2) 0))")
    ("K70_read_u16_le_negative" "kimg_read_u16_nonneg" "(+ b0 (* b1 256)))))" "(+ b0 (* b1 -256)))))")
    ("K71_phoff_inside_ehdr_ok" "elf64_kernel_valid_ehdr" "(< phoff 64) (> phoff n)" "(< phoff 0) (> phoff n)")
    ("K72_filesz_le_memsz_dropped" "elf64_kernel_load_filesz_le_memsz"
      "((or (and (= mhi 0) (= mlo 0)) (not (kimg-le? fhi flo mhi mlo))) -6)" "((and (= mhi 0) (= mlo 1)) -6)")
    ("K73_file_range_4k_slack" "elf64_kernel_load_file_range"
      "((not (kimg-file-in? n ohi olo fhi flo)) -7)" "((not (kimg-file-in? (+ n 4096) ohi olo fhi flo)) -7)")
    ("K74_align_min_1024" "elf64_kernel_load_granule_alignment"
      "((or (not (= ahi 0)) (< alo 4096)" "((or (not (= ahi 0)) (< alo 1024)")
    ("K75_wx_without_read_allowed" "elf64_kernel_load_wx"
      "((or (> pf 7) (and (bit-set? pf 2) (bit-set? pf 1))) -9)"
      "((or (> pf 7) (and (bit-set? pf 4) (bit-set? pf 2) (bit-set? pf 1))) -9)")
    ("K76_va_last_page_cap_2x" "elf64_kernel_load_rounded_spans_no_wrap"
      "((> vl (kimg-max-page)) -10)" "((> vl (* 2 (kimg-max-page))) -10)")
    ("K77_pa_low_cap_2x" "elf64_kernel_load_low_pa"
      "((or (< ps 1) (> pl (kimg-low-max-page mach))) -13)"
      "((or (< ps 1) (> pl (* 2 (kimg-low-max-page mach)))) -13)")
    ("K78_va_pairs_share_edge_page" "elf64_kernel_va_page_disjoint"
      "((and (<= vs1 vl2) (<= vs2 vl1)) -14)" "((and (< vs1 vl2) (<= vs2 vl1)) -14)")
    ("K79_pa_pairs_share_edge_page" "elf64_kernel_pa_page_disjoint"
      "((and (<= ps1 pl2) (<= ps2 pl1)) -15)" "((and (<= ps1 pl2) (< ps2 pl1)) -15)")
    ("K80_va_pairs_share_other_edge" "elf64_kernel_wx_no_shared_page"
      "((and (<= vs1 vl2) (<= vs2 vl1)) -14)" "((and (<= vs1 vl2) (< (+ vs2 1) vl1)) -14)")
    ("K81_low_pa_code_m12" "witness_kernel_neg_low_pa"
      "((or (< ps 1) (> pl (kimg-low-max-page mach))) -13)" "((or (< ps 1) (> pl (kimg-low-max-page mach))) -12)")
    ("K82_file_range_code_m6" "witness_kernel_neg_filesz_memsz_file_range"
      "((not (kimg-file-in? n ohi olo fhi flo)) -7)" "((not (kimg-file-in? n ohi olo fhi flo)) -6)")
    ("K83_accept_length_overflows_i61" "elf64_kernel_boxed_root_eq_typed"
      "(if (< rc 0) rc n)" "(if (< rc 0) rc (+ n 1152921504606846975))"))))
