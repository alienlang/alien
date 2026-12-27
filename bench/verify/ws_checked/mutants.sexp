(suite
  (name "ws_checked")
  (source "lib/checked_net_mods/ws_checked.aln")
  (roots-file "bench/verify/ws_checked/ws_roots.txt")
  (roots-module "WsCheckedExtracted")
  (extracted-mod "WsCheckedExtracted")
  (proof-file "bench/verify/ws_checked/WsCheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("W01_ws_op_allow_3" "ws_opcode_allowlist_exact"
      "(or (= op 0) (= op 1) (= op 2) (= op 8) (= op 9) (= op 10))"
      "(or (= op 0) (= op 1) (= op 2) (= op 3) (= op 8) (= op 9) (= op 10))")
    ("W02_ws_op_drop_pong" "ws_opcode_allowlist_exact"
      "(= op 2) (= op 8) (= op 9) (= op 10))" "(= op 2) (= op 8) (= op 9) (= op 11))")
    ("W03_ws_rsv_bit2" "ws_rsv_rejection_exact" "(or (= (mod (/ rsv 4) 2) 0) (= (mod (/ allowed-rsv 4) 2) 1))" "t")
    ("W04_ws_rsv_bit0" "ws_rsv_rejection_exact" "(or (= (mod rsv 2) 0) (= (mod allowed-rsv 2) 1))" "t")
    ("W05_ws_close_allow_1004" "ws_close_code_allowlist_complete"
      "(and (>= code 1000) (<= code 1003))" "(and (>= code 1000) (<= code 1004))")
    ("W06_ws_close_allow_1006" "ws_close_code_allowlist_complete"
      "(and (>= code 1007) (<= code 1014))" "(and (>= code 1006) (<= code 1014))")
    ("W07_ws_close_allow_1015" "ws_close_code_allowlist_complete"
      "(and (>= code 1007) (<= code 1014))" "(and (>= code 1007) (<= code 1015))")
    ("W08_ws_close_allow_5000" "ws_close_code_allowlist_complete"
      "(and (>= code 3000) (<= code 4999))" "(and (>= code 3000) (<= code 5000))")
    ("W09_ws_hdr_sz_126" "ws_hdr_wire_size_exact" "((< plen 126) (+ 2 m))" "((<= plen 126) (+ 2 m))")
    ("W10_ws_hdr_sz_65536" "ws_hdr_wire_size_exact" "((< plen 65536) (+ 4 m))" "((<= plen 65536) (+ 4 m))")
    ("W11_ws_read_rsv_skip" "ws_hdr_rejects_reserved_opcode_and_rsv"
      "((not (ws-rsv-valid? rsv allowed-rsv))" "((and nil (not (ws-rsv-valid? rsv allowed-rsv)))")
    ("W12_ws_read_op_skip" "ws_hdr_rejects_reserved_opcode_and_rsv"
      "((not (ws-opcode-valid? op))" "((and nil (not (ws-opcode-valid? op)))")
    ("W13_ws_ctrl_frag" "ws_hdr_rejects_control_violations" "((and (>= op 8) (not fin))" "((and (>= op 9) (not fin))")
    ("W14_ws_ctrl_len125" "ws_hdr_rejects_control_violations" "((and (>= op 8) (> len7 125))" "((and (>= op 8) (> len7 126))")
    ("W15_ws_mask_policy" "ws_hdr_rejects_mask_policy"
      "((or (and require-mask (not masked)) (and reject-mask masked))" "((or (and require-mask (not masked)) nil)")
    ("W16_ws_nonmin_16" "ws_hdr_rejects_nonminimal_16_and_64"
      "((< v 126) (WsHdrRes fin rsv op masked v moff hlen -1 -7))" "((< v 125) (WsHdrRes fin rsv op masked v moff hlen -1 -7))")
    ("W17_ws_nonmin_64" "ws_hdr_rejects_nonminimal_16_and_64" "((and (= hi 0) (< lo 65536))" "((and (= hi 0) (< lo 65535))")
    ("W18_ws_msb64_guard" "ws_hdr_rejects_64bit_msb_set"
      "((>= hi 2147483648) (WsHdrRes fin rsv op masked 0 moff hlen -1 -8))"
      "((>= hi 4294967295) (WsHdrRes fin rsv op masked 0 moff hlen -1 -8))")
    ("W19_ws_write_126_tag" "ws_hdr_roundtrip"
      "((o1 !u8-vec) (put-u8 o0 (+ wp 1) (+ mbit 126)))" "((o1 !u8-vec) (put-u8 o0 (+ wp 1) (+ mbit 127)))")
    ("W20_ws_close_len1" "ws_close_payload_sound"
      "((= plen 1)\n       (WsCloseRes 0 -1 0 1002))" "((= plen 1)\n       (WsCloseRes 1005 pos 0 0))")
    ("W21_ws_xor_broken_op" "ws_xor_mask_u8_involution" "(xb (fxxor (get-u8 src sp) kb))" "(xb (mod (+ (get-u8 src sp) kb) 256))")
    ("W22_ws_frame_close_len1" "ws_validate_frame_sound"
      "((< plen 2) (WsHdrRes fin0 rsv op masked0 plen moff hlen -1 -10))"
      "((< plen 2) (WsHdrRes fin0 rsv op masked0 plen moff hlen (+ hnext plen) 0))")
    ("W23_ws_rsv_nonzero_leak" "ws_rsv_rejection_exact"
      "(or (= (mod (/ rsv 2) 2) 0) (= (mod (/ allowed-rsv 2) 2) 1))" "(or (= (mod (/ rsv 2) 2) 0) (> allowed-rsv 0))")
    ("W24_ws_xor_identity" "ws_xor_mask_u8_exact_key_schedule" "(xb (fxxor (get-u8 src sp) kb))" "(xb (get-u8 src sp))")
    ("W25_ws_xor_wrong_phase2" "ws_xor_mask_u8_exact_key_schedule" "((= ph 2) k2)" "((= ph 2) k3)")
    ("W26_ws_close_code_off" "ws_close_payload_sound" "(code (get-u16be buf pos))" "(code (get-u16be buf (+ pos 1)))")
    ("W27_ws_utf8_overlong_c0" "ws_utf8_rfc3629_sound" "((and (>= b0 194) (<= b0 223))" "((and (>= b0 192) (<= b0 223))")
    ("W28_ws_utf8_surrogate_ed" "ws_utf8_rfc3629_sound" "(and (>= b1 128) (<= b1 159)))" "(and (>= b1 128) (<= b1 191)))")
    ("W29_ws_utf8_above_10ffff" "ws_utf8_rfc3629_sound" "(and (>= b1 128) (<= b1 143)))" "(and (>= b1 128) (<= b1 191)))")
    ("W30_ws_close_utf8_bypass" "ws_utf8_rfc3629_sound"
      "((not (ws-utf8-valid-loop buf (+ pos 2) (+ pos plen) 2 nil 0 0 0 0 (- plen 2)))"
      "((and nil (not (ws-utf8-valid-loop buf (+ pos 2) (+ pos plen) 2 nil 0 0 0 0 (- plen 2))))")
    ("W31_ws_frame_utf8_bypass" "ws_utf8_rfc3629_sound"
      "((not (ws-utf8-valid-loop buf (+ hnext 2) (+ hnext plen) 2 masked0 k0 k1 k2 k3 (- plen 2)))"
      "((and nil (not (ws-utf8-valid-loop buf (+ hnext 2) (+ hnext plen) 2 masked0 k0 k1 k2 k3 (- plen 2))))")
    ("W32_ws_ctrl_op_exact" "ws_control_opcode_exact"
      "(or (= op 8) (= op 9) (= op 10))" "(or (= op 8) (= op 9) (= op 10) (= op 11))")
    ("W33_ws_emit_hdr_op_guard" "ws_emit_frame_hdr_checked_sound"
      "(< hlen 2) (> hlen 14)\n              (not (ws-opcode-valid? opcode))" "(< hlen 2) (> hlen 14)\n              nil")
    ("W34_ws_utf8_reject_nul" "ws_utf8_valid_iff_rfc3629" "((and (>= b0 0) (<= b0 127)) 1)" "((and (>= b0 1) (<= b0 127)) 1)")
    ("W35_ws_utf8_overlong_f0" "ws_utf8_valid_iff_rfc3629" "(and (>= b1 144) (<= b1 191)))" "(and (>= b1 128) (<= b1 191)))")
    ("W36_ws_hdr_mask_offset" "ws_hdr_decode_bounds_and_monotonicity"
      "(let ((moff (if masked (+ pos (+ 2 ext)) -1)))" "(let ((moff (if masked (+ pos (+ 1 ext)) -1)))")
    ("W37_ws_hdr_trunc_code" "ws_hdr_rejects_oversize_and_trunc"
      "((< (- end pos) 2)\n         (WsHdrRes nil 0 0 nil 0 -1 0 -1 -1))"
      "((< (- end pos) 2)\n         (WsHdrRes nil 0 0 nil 0 -1 0 -1 -2))")
    ("W38_ws_mask_bytes_shift" "ws_mask_bytes_involution"
      "(ws-xor-mask-u8 (u8-vec-make n 0) 0 src 0 n k0 k1 k2 k3)"
      "(ws-xor-mask-u8 (u8-vec-make n 0) 0 src 1 (- n 1) k0 k1 k2 k3)")
    ("W39_ws_mask_bytes_key_swap" "ws_mask_bytes_exact_key_schedule"
      "(ws-xor-mask-u8 (u8-vec-make n 0) 0 src 0 n k0 k1 k2 k3)"
      "(ws-xor-mask-u8 (u8-vec-make n 0) 0 src 0 n k1 k0 k2 k3)"))))
