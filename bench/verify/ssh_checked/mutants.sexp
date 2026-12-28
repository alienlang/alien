(suite
  (name "ssh_checked")
  (source "lib/checked_mods/ssh_checked.aln")
  (copy-libs ("result.aln"))
  (roots-file "bench/verify/ssh_checked/ssh_roots.txt")
  (roots-module "SshCheckedExtracted")
  (extracted-mod "SshCheckedExtracted")
  (proof-file "bench/verify/ssh_checked/SshCheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("S01_flags_allow_neg1" "ssh_flags_valid_iff" "(and (>= flags 0) (<= flags 31))" "(and (>= flags -1) (<= flags 31))")
    ("S02_flags_allow_32" "ssh_flags_valid_iff" "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (<= flags 32))")
    ("S03_flags_forbid_31" "ssh_flags_valid_iff" "(and (>= flags 0) (<= flags 31))" "(and (>= flags 0) (< flags 31))")
    ("S04_block_size_allow_32" "ssh_block_size_valid_iff" "(or (= bs 8) (= bs 16))" "(or (= bs 8) (= bs 32))")
    ("S05_block_size_drop_16" "ssh_block_size_valid_iff" "(or (= bs 8) (= bs 16))" "(= bs 8)")
    ("S06_mac_len_drop_0" "ssh_mac_len_valid_iff"
      "(0 t) (16 t) (20 t) (32 t) (48 t) (64 t) (else nil)" "(16 t) (20 t) (32 t) (48 t) (64 t) (else nil)")
    ("S07_mac_len_drop_20" "ssh_mac_len_valid_iff"
      "(0 t) (16 t) (20 t) (32 t) (48 t) (64 t) (else nil)" "(0 t) (16 t) (32 t) (48 t) (64 t) (else nil)")
    ("S08_mac_len_drop_64" "ssh_mac_len_valid_iff"
      "(0 t) (16 t) (20 t) (32 t) (48 t) (64 t) (else nil)" "(0 t) (16 t) (20 t) (32 t) (48 t) (else nil)")
    ("S09_mac_len_allow_12" "ssh_mac_len_valid_iff"
      "(0 t) (16 t) (20 t) (32 t) (48 t) (64 t) (else nil)" "(0 t) (12 t) (16 t) (20 t) (32 t) (48 t) (64 t) (else nil)")
    ("S10_add_bounded_no_neg_a" "ssh_add_bounded_no_overflow"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))" "(if (or (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))")
    ("S11_add_bounded_no_neg_b" "ssh_add_bounded_no_overflow"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))" "(if (or (< a 0) (> a (- (max-fixnum) b))) -1 (+ a b))")
    ("S12_add_bounded_strict_ge" "ssh_add_bounded_no_overflow"
      "(if (or (< a 0) (< b 0) (> a (- (max-fixnum) b))) -1 (+ a b))" "(if (or (< a 0) (< b 0) (>= a (- (max-fixnum) b))) -1 (+ a b))")
    ("S13_meta_new_slots_11" "ssh_meta_new_hygiene" "(i64-vec-make 12 -1)" "(i64-vec-make 11 -1)")
    ("S14_meta_new_init_0" "ssh_meta_new_hygiene" "(i64-vec-make 12 -1)" "(i64-vec-make 12 0)")
    ("S15_meta_rc_small_13" "ssh_meta_fail_clears_stale_slots"
      "(if (< (i64-vec-len meta) 12) -1 (get-i64 meta 0))" "(if (< (i64-vec-len meta) 13) -1 (get-i64 meta 0))")
    ("S16_meta_write_lo_clobber_s1" "ssh_meta_fail_clears_stale_slots"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 s0) 1 s1) 2 s2) 3 s3)"
      "(put-i64 (put-i64 (put-i64 (put-i64 meta 0 s0) 1 0) 2 s2) 3 s3)")
    ("S17_meta_write_hi_clobber_s11" "ssh_meta_fail_clears_stale_slots" "10 s10)\n        11 s11)))" "10 s10)\n        11 0)))")
    ("S18_banner_prefix_S_wrong" "witness_banner_valid_and_smuggling_rejected"
      "((not (= (get-u8 buf pos) 83)) -5)" "((not (= (get-u8 buf pos) 84)) -5)")
    ("S19_banner_prefix_ver2_wrong" "witness_banner_valid_and_smuggling_rejected"
      "((not (= (get-u8 buf (+ pos 4)) 50)) -5)" "((not (= (get-u8 buf (+ pos 4)) 49)) -5)")
    ("S20_banner_prefix_dash_wrong" "witness_banner_valid_and_smuggling_rejected"
      "((not (= (get-u8 buf (+ pos 7)) 45)) -5)" "((not (= (get-u8 buf (+ pos 7)) 95)) -5)")
    ("S21_banner_allow_bare_lf" "witness_banner_valid_and_smuggling_rejected" "((= b 10) -5)" "((= b 10) (+ i 1))")
    ("S22_banner_allow_nul_swchar" "witness_banner_valid_and_smuggling_rejected"
      "(and (>= b 33) (<= b 126) (not (= b 45)))" "(and (>= b 0) (<= b 126) (not (= b 45)))")
    ("S23_banner_over255_allow_256" "witness_banner_valid_and_smuggling_rejected"
      "((> (- (+ i 2) pos) 255) -3)" "((> (- (+ i 2) pos) 256) -3)")
    ("S24_banner_over255_err_m5" "witness_banner_valid_and_smuggling_rejected"
      "((> (- (+ i 2) pos) 255) -3)" "((> (- (+ i 2) pos) 255) -5)")
    ("S25_banner_crlf_wrong_lf" "witness_banner_valid_and_smuggling_rejected"
      "((not (= (get-u8 buf (+ i 1)) 10)) -5)" "((not (= (get-u8 buf (+ i 1)) 13)) -5)")
    ("S26_banner_comment_reject_space" "witness_encode_banner_and_packet_roundtrip"
      "((= b 32) (if (<= sw-len 0) -5 1))" "((= b 32) -5)")
    ("S27_banner_comment_reject_print" "witness_encode_banner_and_packet_roundtrip"
      "((> c-state 0) (if (ascii-print? b) 2 -5))" "((> c-state 0) -5)")
    ("S28_banner_consumed_off_by_1" "witness_banner_valid_and_smuggling_rejected"
      "(let ((consumed (- nxt pos)))\n                  (meta-write meta consumed 0 0 0 (+ pos 8)"
      "(let ((consumed (- nxt (+ pos 1))))\n                  (meta-write meta consumed 0 0 0 (+ pos 8)")
    ("S29_banner_valid_pred_invert" "witness_banner_valid_and_smuggling_rejected"
      "(> (ssh-validate-banner buf pos end flags) 0)" "(< (ssh-validate-banner buf pos end flags) 0)")
    ("S30_terrapin_allow_ignore_2" "ssh_strict_kex_msg_allowed_iff"
      "(or (= mt 1) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))"
      "(or (= mt 1) (= mt 2) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))")
    ("S31_terrapin_allow_unimpl_3" "ssh_strict_kex_msg_allowed_iff"
      "(or (= mt 1) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))"
      "(or (= mt 1) (= mt 3) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))")
    ("S32_terrapin_allow_debug_4" "ssh_strict_kex_msg_allowed_iff"
      "(or (= mt 1) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))"
      "(or (= mt 1) (= mt 4) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))")
    ("S33_terrapin_allow_50_userauth" "ssh_strict_kex_msg_allowed_iff" "(and (>= mt 30) (<= mt 49))" "(and (>= mt 30) (<= mt 50))")
    ("S34_terrapin_drop_newkeys_21" "ssh_strict_kex_msg_allowed_iff"
      "(or (= mt 1) (= mt 20) (= mt 21) (and (>= mt 30) (<= mt 49)))" "(or (= mt 1) (= mt 20) (and (>= mt 30) (<= mt 49)))")
    ("S35_terrapin_err_m6" "witness_packet_valid_and_terrapin_strict_kex"
      "((and (bit-set? flags 1) (not (strict-kex-msg-allowed? mt)))\n                               (meta-fail meta -7))"
      "((and (bit-set? flags 1) (not (strict-kex-msg-allowed? mt)))\n                               (meta-fail meta -6))")
    ("S36_terrapin_wrong_flag_bit" "witness_packet_valid_and_terrapin_strict_kex"
      "((and (bit-set? flags 1) (not (strict-kex-msg-allowed? mt)))" "((and (bit-set? flags 2) (not (strict-kex-msg-allowed? mt)))")
    ("S37_pkt_max_cap_1024" "witness_packet_valid_and_terrapin_strict_kex"
      "(def- max-cap () -> i64 1073741824)" "(def- max-cap () -> i64 1024)")
    ("S38_pkt_align8_wrong_mod" "ssh_encode_packet_size_aligned" "(= (mod (+ 4 pkt-len) 8) 0)" "(= (mod (+ 2 pkt-len) 8) 0)")
    ("S39_pkt_align16_wrong_mod" "ssh_encode_packet_size_aligned" "(= (mod (+ 4 pkt-len) 16) 0)" "(= (mod (+ 2 pkt-len) 16) 0)")
    ("S40_pkt_min_len_13" "witness_packet_valid_and_terrapin_strict_kex"
      "((or (< pkt-len 12) (not (pkt-aligned? pkt-len block-size (bit-set? flags 16))))\n            (meta-fail meta -6))"
      "((or (< pkt-len 13) (not (pkt-aligned? pkt-len block-size (bit-set? flags 16))))\n            (meta-fail meta -6))")
    ("S41_pkt_pad_min_3" "ssh_packet_framing_rejects_bad_padding"
      "((or (< pad-len 4) (>= pad-len pkt-len)) (meta-fail meta -6))" "((or (< pad-len 3) (>= pad-len pkt-len)) (meta-fail meta -6))")
    ("S42_pkt_allow_zero_payload" "ssh_packet_framing_rejects_bad_padding"
      "(if (< payload-len 1)\n                          (meta-fail meta -6)"
      "(if (< payload-len 0)\n                          (meta-fail meta -6)")
    ("S43_pkt_payload_min_6" "witness_packet_valid_and_terrapin_strict_kex"
      "(if (< payload-len 1)\n                          (meta-fail meta -6)"
      "(if (< payload-len 6)\n                          (meta-fail meta -6)")
    ("S44_pkt_valid_pred_invert" "witness_packet_valid_and_terrapin_strict_kex"
      "(> (ssh-validate-packet buf pos end block-size mac-len max-pkt flags) 0)"
      "(< (ssh-validate-packet buf pos end block-size mac-len max-pkt flags) 0)")
    ("S45_none_alg_err_m9" "ssh_none_alg_downgrade_impossible"
      "((and (> nb 0) (bit-set? nnm nb) (not (bit-set? flags 2))) -10)" "((and (> nb 0) (bit-set? nnm nb) (not (bit-set? flags 2))) -9)")
    ("S46_none_alg_wrong_flag_bit" "ssh_none_alg_downgrade_impossible"
      "((and (> nb 0) (bit-set? nnm nb) (not (bit-set? flags 2))) -10)"
      "((and (> nb 0) (bit-set? nnm nb) (not (bit-set? flags 1))) -10)")
    ("S47_none_bit_drop_list2" "ssh_none_alg_downgrade_impossible"
      "(case idx (2 1) (3 2) (4 4) (5 8) (else 0))" "(case idx (3 2) (4 4) (5 8) (else 0))")
    ("S48_none_bit_drop_list5" "ssh_none_alg_downgrade_impossible"
      "(case idx (2 1) (3 2) (4 4) (5 8) (else 0))" "(case idx (2 1) (3 2) (4 4) (else 0))")
    ("S49_finish_tok_skip_list5_none" "ssh_finish_namelist_tok_marks_none"
      "((and (>= idx 2) (<= idx 5) (match-none? buf ts tl))" "((and (>= idx 2) (<= idx 4) (match-none? buf ts tl))")
    ("S50_finish_tok_skip_list2_none" "ssh_finish_namelist_tok_marks_none"
      "((and (>= idx 2) (<= idx 5) (match-none? buf ts tl))" "((and (>= idx 3) (<= idx 5) (match-none? buf ts tl))")
    ("S51_match_none_wrong_len" "witness_kexinit_none_cipher_downgrade_rejected"
      "(and (= n 4)\n         (= (get-u8 buf p) 110)" "(and (= n 5)\n         (= (get-u8 buf p) 110)")
    ("S52_kexinit_msg_type_21" "witness_kexinit_valid_openssh_strict_kex"
      "((not (= (get-u8 buf pos) 20)) (meta-fail meta -8))" "((not (= (get-u8 buf pos) 21)) (meta-fail meta -8))")
    ("S53_kexinit_kex_strict_role_wrong" "witness_kexinit_valid_openssh_strict_kex"
      "(cond ((= role 99) 1) ((= role 115) 2) (t 0))" "(cond ((= role 99) 0) ((= role 115) 2) (t 0))")
    ("S54_kexinit_kex_strict_len_27" "witness_kexinit_valid_openssh_strict_kex"
      "((and (= n 28) (match-kex-strict-head? buf p)" "((and (= n 27) (match-kex-strict-head? buf p)")
    ("S55_kexinit_meta_msgtype_21" "witness_kexinit_valid_openssh_strict_kex"
      "(meta-write meta consumed 20 0 0 pos consumed 0 fkf nm 0 0 nxt)"
      "(meta-write meta consumed 21 0 0 pos consumed 0 fkf nm 0 0 nxt)")
    ("S56_kexinit_reserved_nonzero_req" "witness_kexinit_valid_openssh_strict_kex"
      "((not (= rsv 0)) (meta-fail meta -8))" "((= rsv 0) (meta-fail meta -8))")
    ("S57_kexinit_fkpf_reject_0" "witness_kexinit_valid_openssh_strict_kex"
      "((and (not (= fkpf 0)) (not (= fkpf 1))) (meta-fail meta -8))" "((not (= fkpf 1)) (meta-fail meta -8))")
    ("S58_mpint_allow_zero_mode2" "ssh_mpint_canonical_rejects_non_minimal" "((= mlen 0) (if (= mode 2) -11 4))" "((= mlen 0) 4)")
    ("S59_mpint_allow_nonmin_00_len1" "ssh_mpint_canonical_rejects_non_minimal"
      "((and (= b0 0) (= mlen 1)) -11)" "((and (= b0 0) (= mlen 1)) 5)")
    ("S60_mpint_allow_leading_00_lt128" "ssh_mpint_canonical_rejects_non_minimal"
      "((and (= b0 0) (< (get-u8 buf (+ dpos 1)) 128)) -11)" "((and (= b0 0) (< (get-u8 buf (+ dpos 1)) 64)) -11)")
    ("S61_mpint_allow_leading_ff_ge128" "ssh_mpint_canonical_rejects_non_minimal"
      "((and (= b0 255) (>= mlen 2) (>= (get-u8 buf (+ dpos 1)) 128)) -11)"
      "((and (= b0 255) (>= mlen 2) (>= (get-u8 buf (+ dpos 1)) 200)) -11)")
    ("S62_mpint_allow_neg_mode1" "ssh_mpint_canonical_rejects_non_minimal"
      "((and (>= mode 1) (>= b0 128)) -11)" "((and (>= mode 2) (>= b0 128)) -11)")
    ("S63_mpint_cap_err_m2" "ssh_mpint_canonical_rejects_non_minimal" "((> mlen (max-cap)) -11)" "((> mlen (max-cap)) -2)")
    ("S64_ed25519_pk_len_33" "witness_ed25519_pubkey_and_sig_valid"
      "((not (= klen 32)) (meta-fail meta -13))" "((not (= klen 33)) (meta-fail meta -13))")
    ("S65_ed25519_sig_len_65" "witness_ed25519_pubkey_and_sig_valid"
      "((not (= slen 64)) (meta-fail meta -13))" "((not (= slen 65)) (meta-fail meta -13))")
    ("S66_ecdsa_point_len_64" "witness_ecdsa_p256_pubkey_and_sig_valid"
      "((not (= qlen 65)) (meta-fail meta -13))" "((not (= qlen 64)) (meta-fail meta -13))")
    ("S67_ecdsa_point_prefix_02" "witness_ecdsa_p256_pubkey_and_sig_valid"
      "((not (= (get-u8 buf (+ qp 4)) 4)) (meta-fail meta -13))" "((not (= (get-u8 buf (+ qp 4)) 2)) (meta-fail meta -13))")
    ("S68_ecdsa_sig_rmag_cap_3" "witness_ecdsa_p256_pubkey_and_sig_valid"
      "((or (< sr 0) (> rmag 32)) (meta-fail meta -13))" "((or (< sr 0) (> rmag 3)) (meta-fail meta -13))")
    ("S69_rsa_allow_1024bit" "witness_weak_rsa1024_and_legacy_ssh_rsa_rejected"
      "((< mag 256) (meta-fail meta -12))" "((< mag 128) (meta-fail meta -12))")
    ("S70_pubkey_unknown_alg_err_m13" "witness_weak_rsa1024_and_legacy_ssh_rsa_rejected"
      "(3 (validate-rsa-pubkey-into buf pos after end flags meta))\n               (else (meta-fail meta -12))"
      "(3 (validate-rsa-pubkey-into buf pos after end flags meta))\n               (else (meta-fail meta -13))")
    ("S71_enc_banner_err_corrupt_dst" "ssh_encoders_error_leaves_dst_untouched"
      "(let ((sz (ssh-encode-banner-check sw sw-pos sw-len comment c-pos c-len\n                                       (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        dst"
      "(let ((sz (ssh-encode-banner-check sw sw-pos sw-len comment c-pos c-len\n                                       (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        (write-ssh2-prefix dst dst-off)")
    ("S72_enc_pkt_err_corrupt_dst" "ssh_encoders_error_leaves_dst_untouched"
      "(let ((sz (ssh-encode-packet-check payload pos plen block-size pad-byte\n                                       (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        dst"
      "(let ((sz (ssh-encode-packet-check payload pos plen block-size pad-byte\n                                       (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        (put-u8 dst dst-off 1)")
    ("S73_enc_ed25519_err_corrupt_dst" "ssh_encoders_error_leaves_dst_untouched"
      "(let ((sz (ssh-encode-ed25519-pubkey-check pk pos pk-len (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        dst"
      "(let ((sz (ssh-encode-ed25519-pubkey-check pk pos pk-len (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        (write-ed25519-hdr dst dst-off)")
    ("S74_enc_string_err_corrupt_dst" "ssh_encoders_error_leaves_dst_untouched"
      "(let ((sz (ssh-encode-string-check src pos n (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        dst"
      "(let ((sz (ssh-encode-string-check src pos n (u8-vec-len dst) dst-off)))\n      (if (< sz 0)\n        (write-u32-be dst dst-off n)")
    ("S75_enc_pkt_pad8_min_3" "ssh_encode_packet_size_aligned" "(if (< pad0 4) (+ pad0 8) pad0)" "(if (< pad0 3) (+ pad0 8) pad0)")
    ("S76_enc_pkt_pad16_min_3" "ssh_encode_packet_size_aligned"
      "(if (< pad0 4) (+ pad0 16) pad0)" "(if (< pad0 3) (+ pad0 16) pad0)")
    ("S77_enc_pkt_size_off_by_1" "ssh_encode_packet_size_aligned"
      "(total (add-bounded (add-bounded 5 payload-len) pad))" "(total (add-bounded (add-bounded 4 payload-len) pad))")
    ("S78_enc_banner_omit_cr" "witness_encode_banner_and_packet_roundtrip"
      "(put-u8 (put-u8 d2 p2 13) (+ p2 1) 10)" "(put-u8 (put-u8 d2 p2 10) (+ p2 1) 10)")
    ("S79_enc_ed25519_hdr_len_10" "witness_encode_ed25519_pubkey_and_string_roundtrip"
      "(write-u32-be dst wp 11)" "(write-u32-be dst wp 10)")
    ("S80_enc_string_hdr_off_by_1" "witness_encode_ed25519_pubkey_and_string_roundtrip"
      "((d0 !u8-vec) (write-u32-be dst dst-off n))" "((d0 !u8-vec) (write-u32-be dst dst-off (+ n 1)))")
    ("S81_pubkey_accept_rsa_sha2" "ssh_pubkey_accepts_ssh_rsa_rejects_rsa_sha2"
      "((match-ssh-rsa? buf p n) 3)" "((or (match-ssh-rsa? buf p n) (match-rsa-sha2? buf p n)) 3)")
    ("S82_pubkey_reject_ssh_rsa" "ssh_pubkey_accepts_ssh_rsa_rejects_rsa_sha2"
      "((match-ssh-rsa? buf p n) 3)" "((match-ssh-rsa? buf p n) -12)")
    ("S83_sig_allow_legacy_ssh_rsa_no_flag" "ssh_sig_rejects_legacy_ssh_rsa_without_flag"
      "((match-ssh-rsa? buf p n) (if (bit-set? flags 8) 3 -12))" "((match-ssh-rsa? buf p n) (if (bit-set? flags 8) 3 3))")
    ("S84_sig_reject_rsa_sha2" "ssh_sig_rejects_legacy_ssh_rsa_without_flag"
      "((match-rsa-sha2? buf p n) 3)" "((match-rsa-sha2? buf p n) -12)")
    ("S85_etm_aead_const_wrong" "ssh_packet_etm_aead_alignment"
      "(def FLAG-ETM-AEAD () -> i64 16)" "(def FLAG-ETM-AEAD () -> i64 32)")
    ("S86_etm_aead_align16_adds_4" "ssh_packet_etm_aead_alignment" "(= (mod pkt-len 16) 0)" "(= (mod (+ 4 pkt-len) 16) 0)")
    ("S87_etm_aead_align8_adds_4" "ssh_packet_etm_aead_alignment" "(= (mod pkt-len 8) 0)" "(= (mod (+ 4 pkt-len) 8) 0)")
    ("S88_etm_aead_wrong_flag_bit" "witness_packet_valid_and_terrapin_strict_kex"
      "(pkt-aligned? pkt-len block-size (bit-set? flags 16))" "(pkt-aligned? pkt-len block-size (bit-set? flags 8))")
    ("S89_banner_sw_allow_hyphen" "ssh_banner_softwareversion_forbids_hyphen"
      "(and (>= b 33) (<= b 126) (not (= b 45)))" "(and (>= b 33) (<= b 126))")
    ("S90_banner_empty_comment_allowed" "ssh_banner_softwareversion_forbids_hyphen" "((= c-state 1) -5)" "((= c-state 1) (+ i 2))")
    ("S91_banner_enc_allow_hyphen_sw" "ssh_banner_softwareversion_forbids_hyphen"
      "(all-ascii-loop buf pos (+ pos n) 33 t n)" "(all-ascii-loop buf pos (+ pos n) 33 nil n)")
    ("S92_enc_pkt_size_no_maxcap_check" "ssh_encode_packet_size_aligned"
      "(if (or (< total 16) (> (- total 4) (max-cap))) -14 total)" "(if (< total 16) -14 total)")
    ("S93_scan_nl_drop_comma_none_mask" "ssh_scan_nl_detects_none"
      "(scan-namelist-loop buf (+ i 1) end (+ i 1) 0 idx\n                                    (mod st 64) (/ st 64) (- rem 1))"
      "(scan-namelist-loop buf (+ i 1) end (+ i 1) 0 idx\n                                    (mod st 64) 0 (- rem 1))")
    ("S94_banner_trunc_sw_returns_m5" "ssh_banner_truncated_returns_m2" "((>= i end) -2)" "((>= i end) -5)")
    ("S95_banner_trailing_cr_returns_m5" "ssh_banner_truncated_returns_m2"
      "(if (and (< (- (+ i 1) pos) 255) (> sw-len 0) (not (= c-state 1))) -2 -5)" "-5")
    ("S96_banner_cr_255_allows_m2" "ssh_banner_truncated_returns_m2"
      "(if (and (< (- (+ i 1) pos) 255) (> sw-len 0) (not (= c-state 1))) -2 -5)"
      "(if (and (<= (- (+ i 1) pos) 255) (> sw-len 0) (not (= c-state 1))) -2 -5)")
    ("S97_ecdsa_clen0_returns_0" "ssh_ecdsa_pubkey_empty_curve_rejects_m13"
      "((< clen 0) (meta-fail meta clen))" "((<= clen 0) (meta-fail meta clen))")
    ("S98_put_u8_drops_zero_byte" "witness_encode_banner_and_packet_roundtrip"
      "(if (and (>= wp 0) (< wp (u8-vec-len out)) (>= b 0) (<= b 255))" "(if (and (>= wp 0) (< wp (u8-vec-len out)) (> b 0) (<= b 255))")
    ("S99_put_u8_drops_ff_byte" "witness_encode_banner_and_packet_roundtrip"
      "(if (and (>= wp 0) (< wp (u8-vec-len out)) (>= b 0) (<= b 255))" "(if (and (>= wp 0) (< wp (u8-vec-len out)) (>= b 0) (< b 255))")
    ("S100_enc_string_size_uncapped_u32" "ssh_encode_string_size_bounded"
      "(if (or (< data-len 0) (> data-len (max-cap)))" "(if (or (< data-len 0) (> data-len 4294967295))")
    ("S101_rsa_reject_e3" "witness_weak_rsa1024_and_legacy_ssh_rsa_rejected"
      "((and (= elen 1) (< (get-u8 buf e-off) 3)) (meta-fail meta -12))"
      "((and (= elen 1) (<= (get-u8 buf e-off) 3)) (meta-fail meta -12))")
    ("S102_banner_sw_reject_bang_33" "witness_banner_valid_and_smuggling_rejected"
      "(and (>= b 33) (<= b 126) (not (= b 45)))" "(and (> b 33) (<= b 126) (not (= b 45)))")
    ("S103_banner_sw_reject_tilde_126" "witness_banner_valid_and_smuggling_rejected"
      "(and (>= b 33) (<= b 126) (not (= b 45)))" "(and (>= b 33) (< b 126) (not (= b 45)))")
    ("S104_pkt_reject_pad_255" "witness_packet_valid_and_terrapin_strict_kex"
      "((or (< pad-len 4) (>= pad-len pkt-len)) (meta-fail meta -6))"
      "((or (< pad-len 4) (>= pad-len 255) (>= pad-len pkt-len)) (meta-fail meta -6))")
    ("S105_banner_trailing_cr_empty_sw_allows_m2" "ssh_banner_truncated_returns_m2"
      "(if (and (< (- (+ i 1) pos) 255) (> sw-len 0) (not (= c-state 1))) -2 -5)"
      "(if (and (< (- (+ i 1) pos) 255) (>= sw-len 0) (not (= c-state 1))) -2 -5)")
    ("S106_banner_trailing_cr_empty_comment_allows_m2" "ssh_banner_truncated_returns_m2"
      "(if (and (< (- (+ i 1) pos) 255) (> sw-len 0) (not (= c-state 1))) -2 -5)"
      "(if (and (< (- (+ i 1) pos) 255) (> sw-len 0) t) -2 -5)")
    ("S107_strict_kex_allows_ignore" "ssh_terrapin_strict_kex_rejects_disallowed"
      "((and (bit-set? flags 1) (not (strict-kex-msg-allowed? mt)))"
      "((and (bit-set? flags 1) (not (= mt 2)) (not (strict-kex-msg-allowed? mt)))")
    ("S108_oversize_off_by_one" "ssh_packet_framing_rejects_oversize"
      "((> pkt-len max-pkt) (meta-fail meta -3))" "((> pkt-len (+ max-pkt 1)) (meta-fail meta -3))")
    ("S109_alignment_check_dropped" "ssh_packet_framing_rejects_bad_len_or_align"
      "((or (< pkt-len 12) (not (pkt-aligned? pkt-len block-size (bit-set? flags 16))))\n            (meta-fail meta -6))"
      "((< pkt-len 12)\n            (meta-fail meta -6))"))))
