;; Counterexamples: a fault of mutants.sexp, and an input for which the committed statement `h` of its theorem is false
;; over the faulty source. Every public theorem has one. `!` is a premise that the kernel evaluates.
;; bench/verify/refute/lean_claims.aln checks them.
(claims
  (cases
    ("D01_dns_tag_64" "(h 64).2.1")
    ("D02_dns_hdr_u16_cap" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 12 0 0 0 0 0 1!!!!!!!!!).2.2")
    ("D03_dns_hdr_read_12" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 10 0 0 0 false).1")
    ("D04_dns_hdr_max_bytes" "(h (List.replicate 21 0) 1 21 19 0 0 false).2.1")
    ("D05_dns_hdr_strict_z" "h [0, 0, 0, 98, 0, 0, 0, 0, 0, 0, 0, 0] 0 12 12 0 0 true")
    ("D06_dns_hdr_min_len" "h [0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 16 16 1 0 false")
    ("D07_dns_name_res_tag" "h [129] 0 1 1 0 false false")
    ("D08_dns_ptr_forbid" "(h [] 0 0 0 192 0 0 0 0 _ false!!!).1 rfl")
    ("D09_dns_ptr_hdr_12" "((h [0, 0, 10] 1 3 11 192 0 0 0 0 true false!!!).2.2!).2.1")
    ("D10_dns_ptr_oob_msg" "((h [0, 0, 13] 1 3 13 192 0 0 0 0 true false!!!).2.2!).2.1")
    ("D11_dns_ptr_fwd" "((h [0, 0] 0 2 257 193 0 0 0 0 true false!!!).2.2!).2.2.1")
    ("D12_dns_ptr_hops" "((h [0, 0] 0 2 257 193 0 0 0 0 true true!!!).2.2!).2.2.2.1")
    ("D13_dns_name_max_255"
      "h ([63] ++ (List.replicate 63 97) ++ [63] ++ (List.replicate 63 97) ++ [63] ++ (List.replicate 63 97) ++ [62]
      ++ (List.replicate 62 97) ++ [0]) 0 256 256 10 false false!")
    ("D14_dns_ptr_self_loop" "((h [0, 0] 0 2 0 192 0 0 1 1 true false!!!).2.2!).1")
    ("D15_dns_q_span_4" "(h [0, 0, 0] 0 3 3 0 false).2")
    ("D16_dns_rr_rdlen_overread" "(h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 1] 0 11 11 0 false).1")
    ("D17_dns_opt_section" "(h [] 0 0 0 0 0 _ false).1 rfl")
    ("D18_dns_opt_dup" "(h [] 0 0 0 0 0 true true).2.1")
    ("D19_dns_opt_root" "(h [] 2 0 0 0 0 true false).2.2.1")
    ("D20_dns_rdata_a_len" "(h [0, 0, 0, 0] 0 4 4 0 false!!!!).1")
    ("D21_dns_msg_trailing"
      "(h [0,0,0,0,0,1,0,0,0,0,0,0,0,0,1,0,1,9] 65535 100 100 10 100 false false false!).2.2.2.2.2.2")
    ("D22_dns_opt_tlv_olen_off" "h.2.1")
    ("D23_dns_opt_tlv_adv_zero" "h.2.2.2.2")
    ("D24_dns_rdata_exact_trail" "h.1")
    ("D25_dns_mx_pref_off" "h.2.2.1")
    ("D27_dns_soa_20_tail" "h.2.2.2.2.2.2.2.2.2.2.1")
    ("D28_dns_srv_allow_ptr" "h.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("D29_dns_rrsig_allow_ptr" "h.2.2.2.2.2.2.2.2.2.2.2.2.2.1")
    ("D31_dns_opt_literal_zero" "h.2.1 [] [0, 0, 0, 0, 0, 0, 0, 0] 0 0 1 0 0 0 0 false")
    ("D32_dns_ptr_non_boundary"
      "h.2.2.1 [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 18] [] 25 27 19 192 0 0
      0 0")
    ("D33_dns_msg_srv_ptr" "h.2.2.2.2 [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 241] [0, 0, 0, 0, 0, 0, 0, 0] 5 12 12 0 false")
    ("D34_dns_emit_hdr_u16" "(h 65536 0 0 0 0 0).2!")
    ("D35_dns_3cycle_vis" "h")
    ("D36_dns_msg_reject_all_txt"
      "(h [0] (List.replicate 8 0) 0 0 0 0 1 0 0 0 1 10 0 false false!!!).2.2.2.2.1.2 (And.intro! (.cons (slen := 0)
      (chunk := []) (rest := [])!! rfl .nil))")
    ("D37_dns_msg_srv_unmark_lbl"
      "((h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] (List.replicate 18 0) 3 10 10 0 false!!!).2.2.2.1.2.2!).2")
    ("D38_dns_msg_dname_unmark_lbl" "(h [0] [0, 0, 0, 0, 0, 0, 0, 0, 0] 0 1 1 0 false!!!).2.2.2.2.1.2")
    ("D39_dns_ptr_msg_hdr_12" "h.2.2.2.1 [0, 10] [] 0 2 11 192 0 0 0 0 false")
    ("D40_dns_nsec_allow_empty_bitmap" "h.2.2.1")
    ("D41_dns_https_no_mark_lbl" "(h [] [0, 0, 0, 0, 0, 0, 0, 0] 0 0 0 0 false!!!).2.2.2.2.2.2.2.2.2.2")
    ("D42_dns_nsec_allow_trailing_zero" "h.2.2.2.2")
    ("D43_dns_https_min_rdlen" "((h [0, 0] [0, 0, 0, 0, 0, 0, 0, 0] 0 2 2 0 false!!!).2.2.2.2.2.2.2.2.1 64!).1")
    ("D44_dns_hdr_read_next" "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0] 0 12")
    ("D45_dns_self_loop_hops" "(h ((List.replicate 12 (0 : Int)) ++ [192,12]) 12 14 14 1 false!!!!!!!!!)")
    ("D46_dns_ptr_err_next" "h [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 12] 16 2 false")
    ("D47_dns_uncomp_fail_open" "(h [] 0 0!).2.1")
    ("D48_dns_q_write_qtype_cap" "(h (List.replicate 5 (0 : Int)) [0] 0 0 1 5 5 65535 1 5 false!!!!!!!!!).2.2")
    ("D49_dns_rr_write_rdlen_cap"
      "(h (List.replicate 65546 0) [0] 0 0 1 65546 65546 1 1 5 65535 1 false!!!!!!!!!!!).2.2")
    ("D51_dns_msg_truncated_code" "(h []).1")))
