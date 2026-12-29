(suite
  (name "tls13_checked")
  (source "lib/checked_mods/tls13_checked.aln")
  (roots-file "bench/verify/tls13_checked/tls13_roots.txt")
  (roots-module "Tls13CheckedExtracted")
  (extracted-mod "Tls13CheckedExtracted")
  (proof-file "bench/verify/tls13_checked/Tls13CheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("T01_rec_type_allow_24" "tls13_record_type_valid_exact"
      "(or (= ctype 20) (= ctype 21) (= ctype 22) (= ctype 23))" "(or (= ctype 20) (= ctype 21) (= ctype 22) (= ctype 23) (= ctype 24))")
    ("T02_hs_type_allow_99" "tls13_hs_type_valid_exact"
      "(= mtype 11) (= mtype 15) (= mtype 20) (= mtype 24))" "(= mtype 11) (= mtype 15) (= mtype 20) (= mtype 24) (= mtype 99))")
    ("T03_hostname_allow_space" "tls13_hostname_byte_exact" "(and (>= b 33) (<= b 126))" "(and (>= b 32) (<= b 126))")
    ("T04_hostname_allow_del" "tls13_hostname_byte_exact" "(and (>= b 33) (<= b 126))" "(and (>= b 33) (<= b 127))")
    ("T05_hrr_random_word0_corrupt" "tls13_hrr_random_iff"
      "(= (get-u32be buf rpos) 3475090804)" "(= (get-u32be buf rpos) 3475090805)")
    ("T06_seen_has_allow_neg" "tls13_seen_set_has_exact" "((< key 0) t)" "((< key 0) (not t))")
    ("T07_seen_has_allow_65536" "tls13_seen_set_has_exact" "((> key 65535) t)" "((> key 65535) (not t))")
    ("T08_seen_has_small_vec" "tls13_seen_set_has_exact" "((< slen 2187) t)" "((< slen 2187) (not t))")
    ("T09_seen_clear_short" "tls13_seen_clear_empty" "(seen-clear-loop st 0 2187)" "(seen-clear-loop st 0 2186)")
    ("T10_rec_bad_ctype_err_code" "tls13_validate_record_bad_ctype_err"
      "((not (tls13-record-type-valid? ctype)) -2)" "((not (tls13-record-type-valid? ctype)) -3)")
    ("T11_ccs_allow_byte2" "tls13_validate_record_iff_rfc8446"
      "((not (= (get-u8 buf pstart) 1)) -5)" "((not (= (get-u8 buf pstart) 2)) -5)")
    ("T12_ccs_allow_len2" "tls13_validate_record_iff_rfc8446" "((not (= rlen 1)) -4)" "((not (= rlen 2)) -4)")
    ("T13_alert_allow_lvl3" "tls13_validate_record_iff_rfc8446"
      "(if (or (= lvl 1) (= lvl 2)) (+ pstart 2) -5)" "(if (or (= lvl 1) (= lvl 2) (= lvl 3)) (+ pstart 2) -5)")
    ("T14_alert_allow_len3" "tls13_validate_record_iff_rfc8446" "((not (= rlen 2)) -4)" "((not (= rlen 3)) -4)")
    ("T15_hs_rec_allow_16385" "tls13_validate_record_iff_rfc8446"
      "((or (< rlen 1) (> rlen 16384)) -4)" "((or (< rlen 1) (> rlen 16385)) -4)")
    ("T16_hs_rec_allow_v30" "tls13_validate_record_iff_rfc8446"
      "((and (>= ver 769) (<= ver 771)) (+ pstart rlen))" "((and (>= ver 768) (<= ver 771)) (+ pstart rlen))")
    ("T17_hs_rec_allow_v34" "tls13_validate_record_iff_rfc8446"
      "((and (>= ver 769) (<= ver 771)) (+ pstart rlen))" "((and (>= ver 769) (<= ver 772)) (+ pstart rlen))")
    ("T18_appdata_allow_16641" "tls13_validate_record_iff_rfc8446"
      "((or (< rlen 1) (> rlen 16640)) -4)" "((or (< rlen 1) (> rlen 16641)) -4)")
    ("T19_appdata_allow_zero_len" "tls13_validate_record_iff_rfc8446"
      "((or (< rlen 1) (> rlen 16640)) -4)\n                (t (+ pstart rlen))"
      "((or (< rlen 0) (> rlen 16640)) -4)\n                (t (+ pstart rlen))")
    ("T20_appdata_allow_v31" "tls13_validate_record_iff_rfc8446"
      "(t\n              (cond\n                ((not (= ver 771)) -3)"
      "(t\n              (cond\n                ((and (not (= ver 771)) (not (= ver 769))) -3)")
    ("T21_valid_records_allow_neg2_off" "tls13_valid_records_fail_closed_and_sound"
      "(def tls13-valid-records? ((buf u8-vec) (off i64) (n i64)) -> bool\n    (let ((blen (u8-vec-len buf)))\n      (if (and (>= off 0) (> n 0)"
      "(def tls13-valid-records? ((buf u8-vec) (off i64) (n i64)) -> bool\n    (let ((blen (u8-vec-len buf)))\n      (if (and (>= off -2) (> n 0)")
    ("T22_sni_allow_nt1" "tls13_validate_sni_sound" "((not (= ntype 0)) nil)" "((not (= ntype 1)) nil)")
    ("T23_sni_allow_len256" "tls13_validate_sni_sound" "((or (< hlen 1) (> hlen 255)) nil)" "((or (< hlen 1) (> hlen 256)) nil)")
    ("T24_sni_allow_two_entries" "tls13_validate_sni_sound" "((not (= (+ 3 hlen) llen)) nil)" "((not (<= (+ 3 hlen) llen)) nil)")
    ("T25_sni_allow_trailing_dot" "tls13_validate_sni_sound"
      "((= (get-u8 buf (- dend 1)) 46) nil)" "((= (get-u8 buf (- dend 1)) 0) nil)")
    ("T26_sig_algs_allow_odd" "tls13_validate_sig_algs_iff"
      "(and (>= llen 2) (<= llen 65534) (= (mod llen 2) 0)" "(and (>= llen 2) (<= llen 65534) t")
    ("T27_alpn_allow_empty_proto" "tls13_alpn_entries_loop_sound"
      "(if (or (< plen 1) (> nxt end))" "(if (or (< plen 0) (> nxt end))")
    ("T28_alpn_ee_allow_two_protos" "tls13_validate_alpn_single_iff" "(= (+ 1 plen) llen)" "(<= (+ 1 plen) llen)")
    ("T29_sv_sh_allow_tls12" "tls13_validate_supported_versions_iff"
      "(= (get-u16be buf dstart) 772)" "(= (get-u16be buf dstart) 771)")
    ("T30_sv_ch_allow_odd" "tls13_validate_supported_versions_iff"
      "(and (>= llen 2) (<= llen 254) (= (mod llen 2) 0)" "(and (>= llen 2) (<= llen 254) t")
    ("T31_sv_ch_allow_no_tls13" "tls13_validate_supported_versions_iff" "(sv-has-tls13-loop buf (+ dstart 1) dend llen)" "t")
    ("T32_sv_ee_allow" "tls13_validate_supported_versions_iff" "((or (= ctx 2) (= ctx 3))" "((or (= ctx 2) (= ctx 3) (= ctx 4))")
    ("T33_ks_ch_allow_zero_kx" "key_share_ch_loop_sound"
      "(if (or (< kxlen 1) (> nxt end) (bitset-has? st 1094 grp))" "(if (or (< kxlen 0) (> nxt end) (bitset-has? st 1094 grp))")
    ("T34_ks_ch_allow_dup_group" "key_share_ch_loop_sound"
      "(if (or (< kxlen 1) (> nxt end) (bitset-has? st 1094 grp))" "(if (or (< kxlen 1) (> nxt end))")
    ("T35_ks_sh_allow_hrr_2b" "tls13_validate_key_share_sound"
      "((= ctx 2)\n         (if (< (- dend dstart) 5)\n           nil"
      "((= ctx 2)\n         (if (< (- dend dstart) 5)\n           (= (- dend dstart) 2)")
    ("T36_ks_hrr_allow_sh_form" "tls13_validate_key_share_sound"
      "((= ctx 3)\n         (= (- dend dstart) 2))" "((= ctx 3)\n         (>= (- dend dstart) 2))")
    ("T37_ext_body_oob_dend" "tls13_validate_ext_body_sound"
      "((or (< dstart 0) (< dend 0) (> dstart dend) (> dend n)) nil)\n        ((not (tls13-ext-allowed-in-ctx? ext-type ctx)) nil)"
      "((or (< dstart 0) (< dend 0) (> dstart dend) nil) nil)\n        ((not (tls13-ext-allowed-in-ctx? ext-type ctx)) nil)")
    ("T38_ext_body_oob_ctx" "tls13_ext_allowed_in_ctx_iff"
      "((or (< ext-type 0) (> ext-type 65535) (< ctx 1) (> ctx 6)) nil)"
      "((or (< ext-type 0) (> ext-type 65535) (< ctx 1) (> ctx 7)) nil)")
    ("T39_ext_dup_bypass" "tls13_extensions_duplicate_rejected"
      "((bitset-has? st 1 etype) (st-set-rc st -6))" "((and nil (bitset-has? st 1 etype)) (st-set-rc st -6))")
    ("T40_ext_psk_non_last_bypass" "tls13_extensions_psk_non_last_rejected"
      "((and (= ctx 1) (= etype 41) (not (= dend end))) (st-set-rc st -7))"
      "((and nil (= ctx 1) (= etype 41) (not (= dend end))) (st-set-rc st -7))")
    ("T41_ext_missing_sv_ch_bypass" "extensions_loop_sound"
      "(if (and (<= ctx 3) (not has-sv))" "(if (and nil (<= ctx 3) (not has-sv))")
    ("T42_ext_sparse_reset_skip" "extensions_loop_sound"
      "(let (((st1 !i64-vec) (ext-reset buf pstart p st)))" "(let (((st1 !i64-vec) st))")
    ("T43_ch_allow_ver31" "tls13_validate_client_hello_into_sound"
      "(def- validate-client-hello-into ((buf u8-vec) (bpos i64) (bend i64) (st !i64-vec)) -> !i64-vec\n    (cond\n      ((> (+ bpos 35) bend) (st-set-rc st -1))\n      ((not (= (get-u16be buf bpos) 771)) (st-set-rc st -3))"
      "(def- validate-client-hello-into ((buf u8-vec) (bpos i64) (bend i64) (st !i64-vec)) -> !i64-vec\n    (cond\n      ((> (+ bpos 35) bend) (st-set-rc st -1))\n      ((not (= (get-u16be buf bpos) 769)) (st-set-rc st -3))")
    ("T44_ch_allow_odd_cs" "tls13_validate_client_hello_into_sound"
      "((or (< cs-len 2) (> cs-len 65534) (not (= (mod cs-len 2) 0))) (st-set-rc st -4))"
      "((or (< cs-len 2) (> cs-len 65534)) (st-set-rc st -4))")
    ("T45_ch_allow_comp_nonzero" "tls13_validate_client_hello_into_sound"
      "(not (= (get-u8 buf (+ cm-pos 1)) 0))) (st-set-rc st -5))" "nil) (st-set-rc st -5))")
    ("T46_ch_allow_elen_lt8" "tls13_validate_client_hello_into_sound"
      "(validate-ext-vec-into buf (+ cm-pos 2) bend 1 8 65535 st)" "(validate-ext-vec-into buf (+ cm-pos 2) bend 1 6 65535 st)")
    ("T47_sh_allow_comp_nonzero" "tls13_validate_server_hello_into_sound"
      "((not (= (get-u8 buf (+ cs-pos 2)) 0)) (st-set-rc st -5))" "((not (= (get-u8 buf (+ cs-pos 2)) 1)) (st-set-rc st -5))")
    ("T48_sh_hrr_ctx_confusion" "tls13_validate_server_hello_into_sound"
      "(let ((ctx (if (tls13-hrr-random? buf (+ bpos 2)) 3 2)))" "(let ((ctx 2))")
    ("T49_nst_allow_gt7d" "tls13_validate_new_session_ticket_into_sound"
      "((> (get-u32be buf bpos) 604800) (st-set-rc st -4))" "((> (get-u32be buf bpos) 604801) (st-set-rc st -4))")
    ("T50_nst_allow_empty_ticket" "tls13_validate_new_session_ticket_into_sound"
      "((or (< tlen 1) (> epos bend)) (st-set-rc st -4))" "((or (< tlen 0) (> epos bend)) (st-set-rc st -4))")
    ("T51_nst_allow_elen_65535" "tls13_validate_new_session_ticket_into_sound"
      "(validate-ext-vec-into buf epos bend 5 0 65534 st)" "(validate-ext-vec-into buf epos bend 5 0 65535 st)")
    ("T52_cert_allow_empty_entry" "cert_entry_next_into_props" "((< clen 1) (st-set-rc st -4))" "((< clen 0) (st-set-rc st -4))")
    ("T53_cert_entry_ctx_wrong" "cert_entry_next_into_props"
      "(tls13-validate-extensions-into buf estart nxt 6 st)" "(tls13-validate-extensions-into buf estart nxt 1 st)")
    ("T54_cv_allow_empty_sig" "tls13_validate_cert_verify_iff"
      "(if (and (>= slen 1) (= (+ (+ bpos 4) slen) bend)) bend -4)" "(if (and (>= slen 0) (= (+ (+ bpos 4) slen) bend)) bend -4)")
    ("T55_fin_allow_len64" "tls13_validate_finished_iff"
      "(if (or (= dlen 32) (= dlen 48)) bend -4)" "(if (or (= dlen 32) (= dlen 48) (= dlen 64)) bend -4)")
    ("T56_ku_allow_val2" "tls13_validate_key_update_iff"
      "(if (or (= ru 0) (= ru 1)) bend -5)" "(if (or (= ru 0) (= ru 1) (= ru 2)) bend -5)")
    ("T57_hs_into_ch_bypass" "tls13_validate_handshake_into_sound"
      "((= mtype 1) (validate-client-hello-into buf bpos bend st))" "((= mtype 1) (st-set-rc st bend))")
    ("T58_hs_into_unk_return_0" "tls13_validate_handshake_into_sound"
      "((= mtype 24) (st-set-rc st (validate-key-update buf bpos bend)))\n             (t (st-set-rc st -2))))))))"
      "((= mtype 24) (st-set-rc st (validate-key-update buf bpos bend)))\n             (t (st-set-rc st 0))))))))")
    ("T59_valid_hs_allow_neg2_off" "tls13_valid_handshake_fail_closed_and_sound"
      "(def tls13-valid-handshake? ((buf u8-vec) (off i64) (n i64)) -> bool\n    (let ((blen (u8-vec-len buf)))\n      (if (and (>= off 0) (> n 0)"
      "(def tls13-valid-handshake? ((buf u8-vec) (off i64) (n i64)) -> bool\n    (let ((blen (u8-vec-len buf)))\n      (if (and (>= off -2) (> n 0)")
    ("T60_enc_rec_allow_v31" "tls13_encode_record_hdr_checked_sound"
      "((= ctype 22) (and (= legacy-ver 771) (>= length 1) (<= length 16384)))"
      "((= ctype 22) (and (or (= legacy-ver 771) (= legacy-ver 769)) (>= length 1) (<= length 16384)))")
    ("T61_enc_ku_allow_val2" "tls13_encode_key_update_checked_roundtrip"
      "(if (or (= req-update 0) (= req-update 1))" "(if (or (= req-update 0) (= req-update 1) (= req-update 2))")
    ("T62_enc_ku_corrupt_req_field" "tls13_encode_key_update_checked_roundtrip"
      "(res/Ok (put-u8 o1 4 req-update)))" "(res/Ok (put-u8 o1 4 0)))")
    ("T63_enc_alpn_allow_empty" "tls13_encode_alpn_ext_checked_roundtrip"
      "(if (or (< plen 1) (> plen 255))" "(if (or (< plen 0) (> plen 255))")
    ("T64_ext_ctx_ee_allow_45" "tls13_ext_allowed_in_ctx_iff"
      "((or (= ext-type 13) (= ext-type 21) (= ext-type 45) (= ext-type 47)" "((or (= ext-type 13) (= ext-type 21) (= ext-type 47)")
    ("T65_ext_ctx_ee_allow_44" "tls13_ext_allowed_in_ctx_iff"
      "((= ext-type 44) (or (= ctx 1) (= ctx 3)))" "((= ext-type 44) (or (= ctx 1) (= ctx 3) (= ctx 4)))")
    ("T66_ext_ctx_nst_allow_10" "tls13_ext_allowed_in_ctx_iff"
      "(= ext-type 15) (= ext-type 16) (= ext-type 19) (= ext-type 20))\n       (or (= ctx 1) (= ctx 4)))"
      "(= ext-type 15) (= ext-type 16) (= ext-type 19) (= ext-type 20))\n       (or (= ctx 1) (= ctx 4) (= ctx 5)))")
    ("T67_ext_ctx_ct_allow_42" "tls13_ext_allowed_in_ctx_iff"
      "((= ext-type 42) (or (= ctx 1) (= ctx 4) (= ctx 5)))" "((= ext-type 42) (or (= ctx 1) (= ctx 4) (= ctx 5) (= ctx 6)))")
    ("T68_ext_ctx_sh_allow_42" "tls13_ext_allowed_in_ctx_iff"
      "((= ext-type 42) (or (= ctx 1) (= ctx 4) (= ctx 5)))" "((= ext-type 42) (or (= ctx 1) (= ctx 2) (= ctx 4) (= ctx 5)))")
    ("T69_ext_ctx_allow_48_oid_filters" "tls13_ext_allowed_in_ctx_iff" "((= ext-type 48) nil)" "((= ext-type 48) (= ctx 1))")
    ("T70_ext_body_bypass_ctx_policy" "tls13_validate_ext_body_sound"
      "((not (tls13-ext-allowed-in-ctx? ext-type ctx)) nil)" "((and nil (not (tls13-ext-allowed-in-ctx? ext-type ctx))) nil)")
    ("T71_psk_sh_allow_len0" "tls13_validate_psk_iff"
      "((= ctx 2) (= (- dend dstart) 2))" "((= ctx 2) (or (= (- dend dstart) 0) (= (- dend dstart) 2)))")
    ("T72_psk_ch_allow_wrong_blen" "tls13_validate_psk_iff"
      "((not (= (+ (+ bstart 2) blen) dend)) nil)" "((> (+ (+ bstart 2) blen) dend) nil)")
    ("T73_psk_allow_hrr_ctx3" "tls13_validate_psk_iff"
      "((= ctx 2) (= (- dend dstart) 2))" "((or (= ctx 2) (= ctx 3)) (= (- dend dstart) 2))")
    ("T74_psk_ch_allow_empty_id" "psk_identities_loop_iff" "(if (or (< idlen 1) (> nxt end))" "(if (or (< idlen 0) (> nxt end))")
    ("T75_psk_ch_allow_short_binder" "psk_binders_loop_iff" "(if (or (< klen 32) (> nxt end))" "(if (or (< klen 31) (> nxt end))")
    ("T76_psk_ch_allow_binder_mismatch" "tls13_validate_psk_iff"
      "(= (psk-binders-loop buf (+ bstart 2) dend 0 blen) ic)" "(>= (psk-binders-loop buf (+ bstart 2) dend 0 blen) 1)")
    ("T77_err_ccs_ver_code" "tls13_validate_record_err_exact"
      "((= ctype 20)\n              (cond\n                ((not (= ver 771)) -3)"
      "((= ctype 20)\n              (cond\n                ((not (= ver 771)) -4)")
    ("T78_err_ccs_len_code" "tls13_validate_record_err_exact" "((not (= rlen 1)) -4)" "((not (= rlen 1)) -3)")
    ("T79_err_ccs_payload_code" "tls13_validate_record_err_exact"
      "((not (= (get-u8 buf pstart) 1)) -5)" "((not (= (get-u8 buf pstart) 1)) -4)")
    ("T80_err_alert_lvl_code" "tls13_validate_record_err_exact"
      "(if (or (= lvl 1) (= lvl 2)) (+ pstart 2) -5)" "(if (or (= lvl 1) (= lvl 2)) (+ pstart 2) -4)")
    ("T81_err_hs_len_code" "tls13_validate_record_err_exact"
      "((or (< rlen 1) (> rlen 16384)) -4)" "((or (< rlen 1) (> rlen 16384)) -3)")
    ("T82_err_hs_ver_code" "tls13_validate_record_err_exact"
      "((and (>= ver 769) (<= ver 771)) (+ pstart rlen))\n                (t -3)))"
      "((and (>= ver 769) (<= ver 771)) (+ pstart rlen))\n                (t -4)))")
    ("T83_err_appdata_len_code" "tls13_validate_record_err_exact"
      "((or (< rlen 1) (> rlen 16640)) -4)" "((or (< rlen 1) (> rlen 16640)) -3)")
    ("T84_err_ku_len_code" "tls13_validate_key_update_err_exact"
      "(def- validate-key-update ((buf u8-vec) (bpos i64) (bend i64)) -> i64\n    (if (not (= (- bend bpos) 1))\n      -4"
      "(def- validate-key-update ((buf u8-vec) (bpos i64) (bend i64)) -> i64\n    (if (not (= (- bend bpos) 1))\n      -5")
    ("T85_seen_make_one_extra_word" "tls13_seen_make_empty" "(i64-vec-make 2187 0))" "(i64-vec-make 2188 0))")
    ("T86_bitset_set_skips_65535" "tls13_bitset_groups_exact"
      "(if (and (>= key 0) (<= key 65535) (>= base 1) (>= (i64-vec-len st) 2187))\n      (let* ((w"
      "(if (and (>= key 0) (< key 65535) (>= base 1) (>= (i64-vec-len st) 2187))\n      (let* ((w")
    ("T87_ccs_accepts_higher_version" "tls13_validate_record_ccs_exact"
      "((= ctype 20)\n              (cond\n                ((not (= ver 771)) -3)\n                ((not (= rlen 1)) -4)"
      "((= ctype 20)\n              (cond\n                ((< ver 771) -3)\n                ((not (= rlen 1)) -4)")
    ("T88_alert_accepts_higher_version" "tls13_validate_record_alert_exact"
      "((not (= ver 771)) -3)\n                ((not (= rlen 2)) -4)"
      "((< ver 771) -3)\n                ((not (= rlen 2)) -4)")
    ("T89_appdata_accepts_higher_version" "tls13_validate_record_limits_exact"
      "((not (= ver 771)) -3)\n                ((or (< rlen 1) (> rlen 16640)) -4)"
      "((< ver 771) -3)\n                ((or (< rlen 1) (> rlen 16640)) -4)")
    ("T90_stream_accepts_empty_span" "tls13_validate_record_stream_sound"
      "(>= pos end) (> end n))\n        -1\n        (record-stream-loop"
      "(> pos end) (> end n))\n        -1\n        (record-stream-loop")
    ("T91_alpn_accepts_empty_list" "tls13_validate_alpn_sound"
      "(if (or (< llen 1) (not (= (+ (+ dstart 2) llen) dend)))\n            nil\n            (alpn-entries-loop"
      "(if (or (< llen 0) (not (= (+ (+ dstart 2) llen) dend)))\n            nil\n            (alpn-entries-loop")
    ("T92_ks_ch_accepts_trailing_bytes" "tls13_validate_key_share_ch_into_sound"
      "((not (= (+ (+ dstart 2) llen) dend)) (st-set-rc st 0))" "((> (+ (+ dstart 2) llen) dend) (st-set-rc st 0))")
    ("T93_ext_small_scratch_code" "tls13_validate_extensions_into_sound"
      "((< (i64-vec-len st) 2187)\n         (st-set-rc st -1))\n        ((= pos end)"
      "((< (i64-vec-len st) 2187)\n         (st-set-rc st -2))\n        ((= pos end)")
    ("T94_ext_empty_hrr_accepted" "tls13_validate_extensions_sound"
      "((= pos end) (if (<= ctx 3) -7 end))\n        (t (tls13-seen-rc"
      "((= pos end) (if (<= ctx 2) -7 end))\n        (t (tls13-seen-rc")
    ("T95_ee_vector_skips_length_check" "tls13_validate_encrypted_extensions_into_sound"
      "((not (= (+ estart elen) bend)) (st-set-rc st -1))" "((> (+ estart elen) bend) (st-set-rc st -1))")
    ("T96_cert_loop_end_off_by_one" "tls13_cert_entries_loop_into_sound"
      "((= p end) (st-set-rc st end))" "((= p end) (st-set-rc st (+ end 1)))")
    ("T97_cert_list_trailing_bytes" "tls13_validate_certificate_into_sound"
      "(if (not (= (+ lstart llen) bend))" "(if (> (+ lstart llen) bend)")
    ("T98_hs_wrapper_ignores_end" "tls13_validate_handshake_sound"
      "(tls13-seen-rc (tls13-validate-handshake-into buf pos end (tls13-seen-make))))"
      "(tls13-seen-rc (tls13-validate-handshake-into buf pos (u8-vec-len buf) (tls13-seen-make))))")
    ("T99_enc_hs_len_off_by_one" "tls13_encode_hs_hdr_checked_sound"
      "(< body-len 0) (> body-len 16777215))\n      (res/Err -1)"
      "(< body-len 0) (> body-len 16777216))\n      (res/Err -1)")
    ("T100_enc_sv_sh_tls12" "tls13_encode_supported_versions_sh_checked_roundtrip"
      "(res/Ok (put-u16be o1 4 772))))" "(res/Ok (put-u16be o1 4 771))))")
    ("T101_bit60_has_compares_one" "aval_tls13_predicates_and_bit60_bridge"
      "(not (= (fxand word (fxshl 1 b)) 0)))" "(not (= (fxand word (fxshl 1 b)) 1)))")
    ("T102_key_update_bad_value_code" "aval_tls13_bounds_and_key_update_bridge" "bend -5))))" "bend -6))))")
    ("T103_hs_overrun_code_m2" "tls13_validate_handshake_into_compose"
      "((> bend end) (st-set-rc st -1))" "((> bend end) (st-set-rc st -2))")
    ("T104_early_data_nst_3byte" "tls13_validate_ext_body_sound"
      "(if (= ctx 5) (= (- dend dstart) 4) (= (- dend dstart) 0))" "(if (= ctx 5) (= (- dend dstart) 3) (= (- dend dstart) 0))")
    ("T105_early_data_nst_5byte" "tls13_validate_ext_body_sound"
      "(if (= ctx 5) (= (- dend dstart) 4) (= (- dend dstart) 0))" "(if (= ctx 5) (= (- dend dstart) 5) (= (- dend dstart) 0))")
    ("T106_early_data_ch_ee_1byte" "tls13_validate_ext_body_sound"
      "(if (= ctx 5) (= (- dend dstart) 4) (= (- dend dstart) 0))" "(if (= ctx 5) (= (- dend dstart) 4) (= (- dend dstart) 1))")
    ("T107_early_data_ch_ee_any_len" "tls13_validate_ext_body_sound"
      "(if (= ctx 5) (= (- dend dstart) 4) (= (- dend dstart) 0))" "(if (= ctx 5) (= (- dend dstart) 4) t)")
    ("T108_seen_clear_keeps_old_bits" "tls13_seen_clear_empty" "(seen-clear-loop st 0 2187)" "st")
    ("T109_cookie_allow_empty" "tls13_validate_ext_body_sound"
      "(and (>= llen 1) (= (+ (+ dstart 2) llen) dend))" "(and (>= llen 0) (= (+ (+ dstart 2) llen) dend))")
    ("T110_cookie_off_by_one" "tls13_validate_ext_body_sound"
      "(and (>= llen 1) (= (+ (+ dstart 2) llen) dend))" "(and (>= llen 1) (= (+ (+ dstart 3) llen) dend))")
    ("T111_psk_modes_allow_empty" "tls13_validate_ext_body_sound"
      "(and (>= llen 1) (= (+ (+ dstart 1) llen) dend))" "(and (>= llen 0) (= (+ (+ dstart 1) llen) dend))")
    ("T112_psk_modes_off_by_one" "tls13_validate_ext_body_sound"
      "(and (>= llen 1) (= (+ (+ dstart 1) llen) dend))" "(and (>= llen 1) (= (+ (+ dstart 2) llen) dend))")
    ("T113_post_handshake_auth_any_len" "tls13_validate_ext_body_sound"
      "((= ext-type 49)\n         (= dstart dend))" "((= ext-type 49)\n         t)")
    ("T114_post_handshake_auth_one_byte" "tls13_validate_ext_body_sound"
      "((= ext-type 49)\n         (= dstart dend))" "((= ext-type 49)\n         (= (- dend dstart) 1))")
    ("T115_supported_groups_any_len" "tls13_validate_ext_body_sound"
      "((= ext-type 10)\n         (tls13-validate-sig-algs buf dstart dend))" "((= ext-type 10)\n         t)")
    ("T116_supported_groups_off_by_one" "tls13_validate_ext_body_sound"
      "((= ext-type 10)\n         (tls13-validate-sig-algs buf dstart dend))" "((= ext-type 10)\n         (tls13-validate-sig-algs buf (+ dstart 1) dend))")
    ("T117_cert_auth_any_len" "tls13_validate_ext_body_sound"
      "((= ext-type 47)\n         (tls13-validate-certificate-authorities buf dstart dend))" "((= ext-type 47)\n         t)")
    ("T118_cert_auth_off_by_one" "tls13_validate_ext_body_sound"
      "((= ext-type 47)\n         (tls13-validate-certificate-authorities buf dstart dend))" "((= ext-type 47)\n         (tls13-validate-certificate-authorities buf (+ dstart 1) dend))")
    ("T119_sig_algs_cert_any_len" "tls13_validate_ext_body_sound"
      "((= ext-type 50)\n         (tls13-validate-sig-algs buf dstart dend))" "((= ext-type 50)\n         t)")
    ("T120_sig_algs_cert_off_by_one" "tls13_validate_ext_body_sound"
      "((= ext-type 50)\n         (tls13-validate-sig-algs buf dstart dend))" "((= ext-type 50)\n         (tls13-validate-sig-algs buf (+ dstart 1) dend))")
    ("T121_cert_auth_entry_allow_zero_len" "tls13_cert_auth_entries_loop_sound"
      "(if (or (< dlen 1) (> nxt end))" "(if (or (< dlen 0) (> nxt end))")
    ("T122_cert_auth_entry_allow_truncated_hdr" "tls13_cert_auth_entries_loop_sound"
      "((or (< p 0) (> p end) (>= p (u8-vec-len buf))) nil)\n      ((> (+ p 2) end) nil)"
      "((or (< p 0) (> p end) (>= p (u8-vec-len buf))) nil)\n      ((> (+ p 2) end) t)")
    ("T123_cert_auth_allow_empty_list" "tls13_validate_certificate_authorities_sound"
      "(if (or (< llen 3) (not (= (+ (+ dstart 2) llen) dend)))" "(if (or (< llen 0) (not (= (+ (+ dstart 2) llen) dend)))"))))
