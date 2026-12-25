(suite
  (name "wire_checked")
  (source "bench/verify/wire_checked/WireCheckedExtracted.entry.aln")
  (copy-libs ("result.aln" "wasm_checked.aln" "hpack_checked.aln"))
  (roots-file "bench/verify/wire_checked/wire_roots.txt")
  (roots-module "WireCheckedExtracted")
  (extracted-mod "WireCheckedExtracted")
  (proof-file "bench/verify/wire_checked/WireCheckedProof.lean")
  (extract-args ("--typed" "--import-prelude"))
  (mutants (
    ("M01_wasm_leb_sz_128" "wasm_checked.aln" "wasm_leb_u32_size_bounds" "((< v 128) 1)" "((<= v 128) 1)")
    ("M02_wasm_leb_sz_u32cap" "wasm_checked.aln" "wasm_leb_u32_size_bounds" "((<= v 4294967295) 5)" "((<= v 4294967296) 5)")
    ("M03_wasm_leb_write_sz_guard" "wasm_checked.aln" "wasm_leb_u32_roundtrip"
      "(if (and (>= sz 1) (>= wp 0) (<= sz (- (u8-vec-len out) wp)))\n        (write-leb-digits out wp v sz)"
      "(if (and (>= sz 2) (>= wp 0) (<= sz (- (u8-vec-len out) wp)))\n        (write-leb-digits out wp v sz)")
    ("M04_wasm_leb_5th_hi_bits" "wasm_checked.aln" "wasm_leb_u32_rejects_overlong"
      "((> b 15) (WasmLebRes 0 -3))" "((> b 31) (WasmLebRes 0 -3))")
    ("M05_wasm_leb_6byte_accept" "wasm_checked.aln" "wasm_leb_u32_rejects_overlong"
      "((>= b 128) (WasmLebRes 0 -2))\n             ((> b 15)"
      "((>= b 128) (WasmLebRes (+ acc (* b 268435456)) (+ pos 1)))\n             ((> b 15)")
    ("M06_wasm_s32_5th_guard" "wasm_checked.aln" "wasm_leb_s32_rejects_bad_5th"
      "((and (>= b 8) (< b 120)) (WasmLebRes 0 -3))" "((and (>= b 16) (< b 120)) (WasmLebRes 0 -3))")
    ("M07_wasm_s32_neg_sign_ext" "wasm_checked.aln" "wasm_leb_s32_roundtrip"
      "(WasmLebRes (if (< b 64) acc2 (- acc2 (* mult 128))) (+ pos 1))"
      "(WasmLebRes (if (< b 65) acc2 (- acc2 (* mult 128))) (+ pos 1))")
    ("M08_wasm_hdr_emit_magic" "wasm_checked.aln" "wasm_header_valid_iff"
      "((o1 !u8-vec) (put-u8 o0 (+ wp 1) 97))" "((o1 !u8-vec) (put-u8 o0 (+ wp 1) 98))")
    ("M09_wasm_hdr_valid_ver" "wasm_checked.aln" "wasm_header_valid_iff" "(= (get-u8 buf 4) 1)" "(= (get-u8 buf 4) 2)")
    ("M10_wasm_sec_mvp_datacount" "wasm_checked.aln" "wasm_section_order_monotone" "(12 (if mvp -1 11))" "(12 11)")
    ("M11_wasm_sec_dup_noncustom" "wasm_checked.aln" "wasm_section_order_monotone"
      "((and (> rk 0) (<= rk prev-rank)) -2)" "((and (> rk 0) (< rk prev-rank)) -2)")
    ("M12_wasm_sec_rank_swap_10_11" "wasm_checked.aln" "wasm_section_order_monotone" "(10 12) (11 13)" "(10 13) (11 12)")
    ("M13_wasm_sec_next_pos_end" "wasm_checked.aln" "wasm_section_order_monotone" "(let ((nxt (+ q sz)))" "(let ((nxt end))")
    ("M14_wasm_sec_next_pos_q" "wasm_checked.aln" "wasm_section_order_monotone" "(let ((nxt (+ q sz)))" "(let ((nxt q))")
    ("M15_wasm_sec_custom_name_skip" "wasm_checked.aln" "wasm_section_order_monotone"
      "(if (and (= id 0) (not (wasm-custom-name-valid? buf q nxt))) -3 nxt)" "(if nil -3 nxt)")
    ("M16_wasm_emit_copy_offset" "wasm_checked.aln" "wasm_emit_module_valid"
      "(copy-u8-span o2 (+ (+ wp 1) lsz) src sp plen)" "(copy-u8-span o2 (+ wp lsz) src sp plen)")
    ("M17_hpack_int_sz_inline" "hpack_checked.aln" "hpack_int_size_bounds" "((< v mask) 1)" "((<= v mask) 1)")
    ("M18_hpack_int_sz_u32cap" "hpack_checked.aln" "hpack_int_size_bounds"
      "((or (= mask 0) (< v 0) (> v 4294967295)) 0)" "((or (= mask 0) (< v 0) (> v 4294967296)) 0)")
    ("M19_hpack_write_cont_rem" "hpack_checked.aln" "hpack_int_roundtrip"
      "(write-int-cont (put-u8 out wp (+ hi mask)) (+ wp 1) (- v mask) (- sz 1))"
      "(write-int-cont (put-u8 out wp (+ hi mask)) (+ wp 1) (- v (+ mask 1)) (- sz 1))")
    ("M20_hpack_write_prefix_clobber" "hpack_checked.aln" "hpack_int_roundtrip" "(hi (* (/ pb hi-mod) hi-mod))" "(hi 0)")
    ("M21_hpack_read_step_limit" "hpack_checked.aln" "hpack_int_overflow_rejected"
      "((>= step 4)\n           (if (or (>= b 128) (> b 15))" "((>= step 5)\n           (if (or (>= b 128) (> b 15))")
    ("M22_hpack_read_u32_ovf" "hpack_checked.aln" "hpack_int_overflow_rejected" "(if (> val 4294967295)" "(if (> val 4294967296)")
    ("M23_h2_hdr_write_plen_hi" "hpack_checked.aln" "h2_frame_hdr_roundtrip"
      "(put-u8 out wp (/ plen 65536))" "(put-u8 out wp (/ plen 32768))")
    ("M24_h2_hdr_sid_u31_cap" "hpack_checked.aln" "h2_frame_hdr_rejects_invalid"
      "(< stream-id 0) (> stream-id 2147483647)\n            (< wp 0)" "(< stream-id 0) (> stream-id 4294967295)\n            (< wp 0)")
    ("M25_h2_hdr_read_rbit_leak" "hpack_checked.aln" "h2_frame_hdr_rejects_invalid"
      "(sid (+ (+ (+ (* (mod b5 128) 16777216)" "(sid (+ (+ (+ (* b5 16777216)")
    ("M26_h2_hdr_min_mfs" "hpack_checked.aln" "h2_frame_hdr_rejects_invalid"
      "(and (>= mfs 16384) (<= mfs 16777215))" "(and (>= mfs 8192) (<= mfs 16777215))")
    ("M27_h2_pad_underflow" "hpack_checked.aln" "h2_pad_bounds_safe"
      "(if (> (+ hdr pad-len) plen)" "(if (> (+ hdr pad-len) (+ plen 1))")
    ("M28_h2_window_update_zero" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "((= (read-be31 buf pos) 0) (H2SpanRes -1 0 1))" "((= (read-be31 buf pos) -1) (H2SpanRes -1 0 1))")
    ("M29_h2_push_promise_zero" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "(if (or (= prom 0) (= (mod prom 2) 1))" "(if (or (= prom -1) (= (mod prom 2) 1))")
    ("M30_h2_data_skip_unpad" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "(if (= stream-id 0) (H2SpanRes -1 0 1) (h2-unpad-span buf pos plen flags 0))"
      "(if (= stream-id 0) (H2SpanRes -1 0 1) (H2SpanRes pos plen 0))")
    ("M31_hpack_dyn_post_hdr" "hpack_checked.aln" "hpack_dyn_update_invariant"
      "(if (or seen-hdr (< max-allowed 0)" "(if (or (not t) (< max-allowed 0)")
    ("M32_hpack_dyn_max_two" "hpack_checked.aln" "hpack_dyn_update_invariant"
      "(if (and (>= n-updates 0) (< n-updates 2)" "(if (and (>= n-updates 0) (< n-updates 3)")
    ("M33_hpack_dyn_shrink_bug" "hpack_checked.aln" "hpack_dyn_update_invariant"
      "(>= cur-size 0) (<= cur-size 4294967295)" "(>= cur-size 0) (<= cur-size max-allowed)")
    ("M34_hpack_dyn_ascending_bug" "hpack_checked.aln" "hpack_dyn_update_invariant"
      "(or (= n-updates 0) (>= new-size cur-size))" "(or (= n-updates 0) t)")
    ("M35_hpack_dyn_pending_shrink" "hpack_checked.aln" "hpack_dyn_update_invariant"
      "(and (>= cur-size 0) (>= max-allowed 0) (<= max-allowed 4294967295) (<= cur-size max-allowed))"
      "(and (>= cur-size 0) (>= max-allowed 0) (<= max-allowed 4294967295) t)")
    ("M36_wasm_custom_utf8_skip" "wasm_checked.aln" "wasm_utf8_valid_sound" "(wasm-utf8-valid? buf q (+ q nlen))" "t")
    ("M37_wasm_utf8_overlong_c0" "wasm_checked.aln" "wasm_utf8_valid_sound" "((< b 194) 0)" "((< b 192) 0)")
    ("M38_wasm_utf8_e0_overlong" "wasm_checked.aln" "wasm_utf8_valid_sound" "(if (= b 224) 160 128)" "(if (= b 224) 128 128)")
    ("M39_wasm_utf8_surrogate" "wasm_checked.aln" "wasm_utf8_valid_sound" "(if (= b 237) 159 191)" "(if (= b 237) 191 191)")
    ("M40_wasm_utf8_f4_ovf" "wasm_checked.aln" "wasm_utf8_valid_sound" "(if (= b 244) 143 191)" "(if (= b 244) 191 191)")
    ("M41_h2_prio_self_dep" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "((= (read-be31 buf pos) stream-id) (H2SpanRes -1 0 1))" "((= (read-be31 buf pos) -1) (H2SpanRes -1 0 1))")
    ("M42_h2_hdrs_prio_hdr_skip" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "(h2-unpad-span buf pos plen flags (if (= (mod (/ flags 32) 2) 1) 5 0))" "(h2-unpad-span buf pos plen flags 0)")
    ("M43_h2_push_promise_odd" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "(if (or (= prom 0) (= (mod prom 2) 1))" "(if (or (= prom 0) nil)")
    ("M44_h2_settings_win_ovf" "hpack_checked.aln" "h2_settings_valid_sound"
      "((and (= id 4) (or (< v 0) (> v 2147483647))) 3)" "((and (= id 4) (or (< v 0) (> v 2147483647))) 0)")
    ("M45_h2_settings_loop_skip" "hpack_checked.aln" "h2_validate_frame_payload_sound"
      "(let ((serr (h2-validate-settings-loop buf pos (+ pos plen))))" "(let ((serr 0))")
    ("M46_h2_settings_err_collapse" "hpack_checked.aln" "h2_settings_valid_sound"
      "(if (> err 0) err (h2-validate-settings-loop buf (+ p 6) end))" "(if (> err 0) 1 (h2-validate-settings-loop buf (+ p 6) end))")
    ("M47_h2_settings_last_err_wins" "hpack_checked.aln" "h2_settings_valid_sound"
      "(if (> err 0) err (h2-validate-settings-loop buf (+ p 6) end))"
      "(let ((rest (h2-validate-settings-loop buf (+ p 6) end))) (if (> rest 0) rest err))")
    ("M48_wasm_leb_read_bounds_code" "wasm_checked.aln" "wasm_leb_u32_decode_sound"
      "(WasmLebRes 0 -1)\n      (read-u32-leb-loop" "(WasmLebRes 0 -2)\n      (read-u32-leb-loop")
    ("M49_hpack_read_bounds_code" "hpack_checked.aln" "hpack_int_decode_sound"
      "(HpackIntRes 0 -1)\n        (let ((v" "(HpackIntRes 0 -2)\n        (let ((v"))))
