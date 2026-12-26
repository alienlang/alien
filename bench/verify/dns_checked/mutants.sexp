(suite
  (name "dns_checked")
  (source "lib/checked_net_mods/dns_checked.aln")
  (roots-file "bench/verify/dns_checked/dns_roots.txt")
  (roots-module "DnsCheckedExtracted")
  (extracted-mod "DnsCheckedExtracted")
  (proof-file "bench/verify/dns_checked/DnsCheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("D01_dns_tag_64" "dns_label_tag_partition"
      "(if (or (< b 0) (> b 255)) -1 (/ b 64))" "(if (or (< b 0) (> b 255)) -1 (/ b 128))")
    ("D02_dns_hdr_u16_cap" "dns_header_roundtrip"
      "(not (ce/check-lit-span (u8-vec-len out) wp 12))" "(not (ce/check-lit-span (u8-vec-len out) wp 14))")
    ("D03_dns_hdr_read_12" "dns_header_truncation_fail_closed"
      "(if (or (< end 0) (> end n) (not (ce/check-lit-span end pos 12)))"
      "(if (or (< end 0) (> end n) (not (ce/check-lit-span end pos 10)))")
    ("D04_dns_hdr_max_bytes" "dns_header_truncation_fail_closed" "((> (- end pos) max-bytes)" "((> (- end pos) (+ max-bytes 1))")
    ("D05_dns_hdr_strict_z" "dns_header_checked_guards"
      "((and strict-z (= (mod (/ fl 64) 2) 1))\n              (DnsHdrRes id fl qd an ns ar -3))"
      "((and strict-z (= (mod (/ fl 128) 2) 1))\n              (DnsHdrRes id fl qd an ns ar -3))")
    ("D06_dns_hdr_min_len" "dns_header_checked_guards"
      "(> (+ 12 (+ (* 5 qd) (* 11 tot-rr))) mlen)" "(> (+ 12 (+ (* 4 qd) (* 11 tot-rr))) mlen)")
    ("D07_dns_name_res_tag" "dns_name_reserved_tag_rejected"
      "(dns-read-name-table-loop buf ptr limit msg-len t nret wlen (+ hops 1)\n                                                   max-hops allow-ptr allow-fwd v3 (- rem 1)))))))))\n             (t (DnsNameRes 0 -1 hops -2))))))))"
      "(dns-read-name-table-loop buf ptr limit msg-len t nret wlen (+ hops 1)\n                                                   max-hops allow-ptr allow-fwd v3 (- rem 1)))))))))\n             (t (DnsNameRes 0 -1 hops 0))))))))")
    ("D08_dns_ptr_forbid" "dns_name_ptr_guards"
      "(p0 i64) (p1 i64)) -> i64\n    (cond\n      ((not allow-ptr) -3)"
      "(p0 i64) (p1 i64)) -> i64\n    (cond\n      ((not allow-ptr) -1)")
    ("D09_dns_ptr_hdr_12" "dns_name_ptr_guards"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 8) -4)")
    ("D10_dns_ptr_oob_msg" "dns_name_ptr_guards"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)\n           ((>= ptr msg-len) -4)"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)\n           ((> ptr msg-len) -4)")
    ("D11_dns_ptr_fwd" "dns_name_ptr_guards"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)\n           ((>= ptr msg-len) -4)\n           ((and (not allow-fwd) (>= ptr cur)) -5)"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)\n           ((>= ptr msg-len) -4)\n           ((and (not t) (>= ptr cur)) -5)")
    ("D12_dns_ptr_hops" "dns_name_ptr_guards"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)\n           ((>= ptr msg-len) -4)\n           ((and (not allow-fwd) (>= ptr cur)) -5)\n           ((> nhops max-hops) -6)"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)\n           ((< ptr 12) -4)\n           ((>= ptr msg-len) -4)\n           ((and (not allow-fwd) (>= ptr cur)) -5)\n           ((> nhops (+ max-hops 1)) -6)")
    ("D13_dns_name_max_255" "dns_name_bounds_and_monotonicity"
      "((> nw 254) (DnsNameRes 0 -1 hops -7))\n                  (t (dns-read-name-fast-loop"
      "((> nw 255) (DnsNameRes 0 -1 hops -7))\n                  (t (dns-read-name-fast-loop")
    ("D14_dns_ptr_self_loop" "dns_name_ptr_guards"
      "((or (= ptr cur) (= ptr p0) (= ptr p1)) -5)" "((or (not t) (= ptr p0) (= ptr p1)) -5)")
    ("D15_dns_q_span_4" "dns_question_bounds_and_truncation"
      "((not (ce/check-lit-span end p1 4)) (DnsQuestionRes 0 0 0 -1 -1))"
      "((not (ce/check-lit-span end p1 2)) (DnsQuestionRes 0 0 0 -1 -1))")
    ("D16_dns_rr_rdlen_overread" "dns_rr_hdr_rdlen_non_overread"
      "(if (not (ce/check-lit-span end rpos rdlen))" "(if (not (ce/check-lit-span end rpos 0))")
    ("D17_dns_opt_section" "dns_opt_rr_rfc6891_sound"
      "((not allow-opt) (DnsOptRes 0 0 0 nil 0 0 -1 -10))" "((not allow-opt) (DnsOptRes 0 0 0 nil 0 0 -1 0))")
    ("D18_dns_opt_dup" "dns_opt_rr_rfc6891_sound"
      "(opt-seen (DnsOptRes 0 0 0 nil 0 0 -1 -11))" "(opt-seen (DnsOptRes 0 0 0 nil 0 0 -1 0))")
    ("D19_dns_opt_root" "dns_opt_rr_rfc6891_sound"
      "((not (= name-len 1)) (DnsOptRes 0 0 0 nil 0 0 -1 -12))" "((not (= name-len 2)) (DnsOptRes 0 0 0 nil 0 0 -1 -12))")
    ("D20_dns_rdata_a_len" "dns_rdata_exact_lengths" "((= rtype 1) (if (= rdlen 4) 0 -15))" "((= rtype 1) (if (= rdlen 6) 0 -15))")
    ("D21_dns_msg_trailing" "dns_message_scan_sound"
      "((and (not allow-trailing) (not (= p4 n)))" "((and (not allow-trailing) (> p4 n))")
    ("D22_dns_opt_tlv_olen_off" "dns_opt_tlvs_tiling_exact" "(olen (get-u16be buf (+ pos 2)))" "(olen (get-u16be buf pos))")
    ("D23_dns_opt_tlv_adv_zero" "dns_opt_tlvs_tiling_exact"
      "(dns-opt-tlvs-loop buf (+ dstart olen) rend (+ cnt 1) (- rem 1))" "(dns-opt-tlvs-loop buf (+ dstart 0) rend (+ cnt 1) (- rem 1))")
    ("D24_dns_rdata_exact_trail" "dns_rdata_rules_sound" "((not (= nx rend)) -15)" "((> nx rend) -15)")
    ("D25_dns_mx_pref_off" "dns_rdata_rules_sound"
      "(validate-exact-rdata-name buf (+ rstart 2) rend msg-len max-hops t allow-fwd)"
      "(validate-exact-rdata-name buf (+ rstart 1) rend msg-len max-hops t allow-fwd)")
    ("D26_dns_txt_tiling" "dns_rdata_rules_sound"
      "(if (not (ce/check-lit-span rend dstart slen))\n           nil\n           (dns-txt-loop"
      "(if (not (ce/check-lit-span rend dstart 0))\n           nil\n           (dns-txt-loop")
    ("D27_dns_soa_20_tail" "dns_rdata_rules_sound" "((not (= (- rend p2) tail-bytes)) -15)" "((< (- rend p2) tail-bytes) -15)")
    ("D28_dns_srv_allow_ptr" "dns_rdata_rules_sound"
      "(validate-exact-rdata-name buf (+ rstart 6) rend msg-len max-hops nil nil)"
      "(validate-exact-rdata-name buf (+ rstart 6) rend msg-len max-hops t nil)")
    ("D29_dns_rrsig_allow_ptr" "dns_rdata_rules_sound"
      "(match (dns-read-name buf (+ rstart 18) rend msg-len max-hops nil nil)"
      "(match (dns-read-name buf (+ rstart 18) rend msg-len max-hops t nil)")
    ("D30_dns_opt_rdlen_u16" "dns_opt_rr_rfc6891_sound"
      "((or (< rdlen 0) (> rdlen 65535) (not (ce/check-lit-span (u8-vec-len buf) rdata-pos rdlen)))"
      "((or (< rdlen 0) (not (ce/check-lit-span (u8-vec-len buf) rdata-pos rdlen)))")
    ("D31_dns_opt_literal_zero" "dns_rfc_wire_rejections"
      "((not (and (= nl 1) (= (get-u8 buf pos) 0) (= p1 (+ pos 1)))) (st-ret-rdata st 0 -12))"
      "((not (= nl 1)) (st-ret-rdata st 0 -12))")
    ("D32_dns_ptr_non_boundary" "dns_rfc_wire_rejections"
      "((and (not allow-fwd) (or (>= ptr cur) (>= pcell 0))) -5)" "((and (not allow-fwd) (>= ptr cur)) -5)")
    ("D33_dns_msg_srv_ptr" "dns_rfc_wire_rejections"
      "(scan-exact-rdata-name-msg buf (+ rstart 6) rend msg-len max-hops nil nil t st)"
      "(scan-exact-rdata-name-msg buf (+ rstart 6) rend msg-len max-hops t nil t st)")
    ("D34_dns_emit_hdr_u16" "dns_emit_header_checked_sound"
      "(if (or (< id 0) (> id 65535) (< flags 0) (> flags 65535)\n            (< qd 0) (> qd 65535) (< an 0) (> an 65535)\n            (< ns 0) (> ns 65535) (< ar 0) (> ar 65535))\n      (res/Err"
      "(if (or (< id 0) (> id 65536) (< flags 0) (> flags 65535)\n            (< qd 0) (> qd 65535) (< an 0) (> an 65535)\n            (< ns 0) (> ns 65535) (< ar 0) (> ar 65535))\n      (res/Err")
    ("D35_dns_3cycle_vis" "dns_name_three_cycle_rejected"
      "((or (= ptr cur) (vis-u8-has? vis cur) (vis-u8-has? vis ptr)) -5)" "((or (= ptr cur) (vis-u8-has? vis cur)) -5)")
    ("D36_dns_msg_reject_all_txt" "dns_scan_rdata_msg_txt_opt_a_aaaa_iff"
      "((= rtype 16) (st-ret-rdata st 0 (if (dns-validate-txt-rdata buf rstart rend) 0 -15)))" "((= rtype 16) (st-ret-rdata st 0 -15))")
    ("D37_dns_msg_srv_unmark_lbl" "dns_scan_rdata_msg_names_and_labels"
      "(scan-exact-rdata-name-msg buf (+ rstart 6) rend msg-len max-hops nil nil t st)"
      "(scan-exact-rdata-name-msg buf (+ rstart 6) rend msg-len max-hops nil nil nil st)")
    ("D38_dns_msg_dname_unmark_lbl" "dns_scan_rdata_msg_names_and_labels"
      "((= rtype 39)\n             (scan-exact-rdata-name-msg buf rstart rend msg-len max-hops nil nil t st))"
      "((= rtype 39)\n             (scan-exact-rdata-name-msg buf rstart rend msg-len max-hops nil nil nil st))")
    ("D39_dns_ptr_msg_hdr_12" "dns_rfc_wire_rejections"
      "((or (< ptr 12) (>= ptr msg-len)) -4)" "((or (< ptr 8) (>= ptr msg-len)) -4)")
    ("D40_dns_nsec_allow_empty_bitmap" "dns_nsec_bitmaps_iff_rfc4034"
      "((= cur rdend) (if (> count 0) 0 -15))" "((= cur rdend) (if (>= count 0) 0 -15))")
    ("D41_dns_https_no_mark_lbl" "dns_scan_rdata_msg_names_and_labels"
      "(scan-prefix-rdata-name-msg buf (+ rstart 2) rend msg-len max-hops t st)"
      "(scan-prefix-rdata-name-msg buf (+ rstart 2) rend msg-len max-hops nil st)")
    ("D42_dns_nsec_allow_trailing_zero" "dns_nsec_bitmaps_iff_rfc4034"
      "((= (u8-vec-ref buf last-i) 0) -15)" "((= (u8-vec-ref buf last-i) 0) 0)")
    ("D43_dns_https_min_rdlen" "dns_scan_rdata_msg_names_and_labels"
      "((or (= rtype 64) (= rtype 65))\n             (if (< rdlen 3)\n               (st-ret-rdata st 0 -15)"
      "((or (= rtype 64) (= rtype 65))\n             (if (< rdlen 2)\n               (st-ret-rdata st 0 -15)")
    ("D44_dns_hdr_read_next" "dns_header_read_bounds"
      "(get-u16be buf (+ pos 10))\n                   (+ pos 12)"
      "(get-u16be buf (+ pos 10))\n                   (+ pos 14)")
    ("D45_dns_self_loop_hops" "dns_name_self_loop_rejected"
      "(DnsNameRes 0 -1 hops ptr)\n                  (let ((nret"
      "(DnsNameRes 0 -1 (+ hops 1) ptr)\n                  (let ((nret")
    ("D46_dns_ptr_err_next" "dns_name_two_cycle_rejected"
      "(DnsNameRes 0 -1 hops ptr)\n                  (let ((nret"
      "(DnsNameRes 0 0 hops ptr)\n                  (let ((nret")
    ("D47_dns_uncomp_fail_open" "dns_name_uncomp_valid_bounds"
      "(> (- end pos) 255))\n        nil" "(> (- end pos) 255))\n        t")
    ("D48_dns_q_write_qtype_cap" "dns_question_roundtrip"
      "(< qtype 0) (> qtype 65535) (< qclass 0) (> qclass 65535)\n            (not (ce/check-lit-span (u8-vec-len out) wp (+ nlen 4))))"
      "(< qtype 0) (>= qtype 65535) (< qclass 0) (> qclass 65535)\n            (not (ce/check-lit-span (u8-vec-len out) wp (+ nlen 4))))")
    ("D49_dns_rr_write_rdlen_cap" "dns_rr_hdr_roundtrip"
      "(< rdlen 0) (> rdlen 65535)\n            (not (ce/check-lit-span (u8-vec-len out) wp (+ nlen 10))))"
      "(< rdlen 0) (>= rdlen 65535)\n            (not (ce/check-lit-span (u8-vec-len out) wp (+ nlen 10))))")
    ("D50_dns_msg_oversize_code" "dns_validate_message_rejects_trunc_and_oversize"
      "((> n max-bytes)\n         (DnsMsgScanRes 0 0 0 0 0 0 -1 -2))"
      "((> n max-bytes)\n         (DnsMsgScanRes 0 0 0 0 0 0 -1 -4))")
    ("D51_dns_msg_truncated_code" "dns_validate_message_rejects_trunc_and_oversize"
      "((< n 12)\n         (DnsMsgScanRes 0 0 0 0 0 0 -1 -1))" "((< n 12)\n         (DnsMsgScanRes 0 0 0 0 0 0 -1 -2))"))))
