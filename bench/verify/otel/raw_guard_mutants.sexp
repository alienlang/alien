;; Production faults for bench/verify/otel/OtelRawGuardProofs.lean, planted in lib/otel/raw_guard.aln.
;; (KIND id anchor replacement mode ((theorem refutation) ...)); see check-app-bind-extraction.aln for the kinds.
;; A control reuses the refutation of a fault, which must fail in its last `decide` step.
(fault "ignore-bit-15" "(fxand (fxshr fl 10) 63)" "(fxand (fxshr fl 10) 31)" "support"
  (("header_rejects_reserved_low" "exact absurd (claim 32768 0 0 0 0 80 (by unfold u32; decide) (by decide)) (by decide)")))
(fault "ignore-bit-23" "(fxand (fxshr fl 21) 7)" "(fxand (fxshr fl 21) 3)" "support"
  (("header_rejects_reserved_mid" "exact absurd (claim 8388608 0 0 0 0 80 (by unfold u32; decide) (by decide)) (by decide)")))
(fault "ignore-bit-31" "(fxand (fxshr fl 27) 31)" "(fxand (fxshr fl 27) 15)" "support"
  (("header_rejects_reserved_high" "exact absurd (claim 2147483648 0 0 0 0 80 (by unfold u32; decide) (by decide)) (by decide)")))
(fault "remote-without-presence"
  "(or (fx= (fxand (fxshr fl 9) 1) 0) (fx= (fxand (fxshr fl 8) 1) 1))"
  "(or (fx= (fxand (fxshr fl 9) 1) 0) (fx= (fxand (fxshr fl 9) 1) 1))" "support"
  (("header_rejects_remote_without_presence"
    "exact absurd (claim 512 0 0 0 0 80 (by unfold u32; decide) (by decide) (by decide)) (by decide)")))
(fault "span-kind-6" "(fx<= (fxand (fxshr fl 16) 7) 5)" "(fx<= (fxand (fxshr fl 16) 7) 6)" "support"
  (("header_rejects_span_kind_above_5" "exact absurd (claim 393216 0 0 0 0 80 (by unfold u32; decide) (by decide)) (by decide)")))
(fault "status-3" "(fx<= (fxand (fxshr fl 19) 3) 2)" "(fx<= (fxand (fxshr fl 19) 3) 3)" "support"
  (("header_rejects_status_above_2" "exact absurd (claim 1572864 0 0 0 0 80 (by unfold u32; decide) (by decide)) (by decide)")))
;; dec-inline-tlvs repeats this cap, so production still rejects the record and only the guard's own test sees the fault.
(direct "inline-count-5" "(fx<= (fxand (fxshr fl 24) 7) 4)" "(fx<= (fxand (fxshr fl 24) 7) 5)" "support"
  (("header_rejects_inline_count_above_4" "exact absurd (claim 83886080 0 0 0 0 80 (by unfold u32; decide) (by decide)) (by decide)")))
(fault "reserved-word-ignored" "(fx= rsv 0)" "(fx>= rsv 0)" "support"
  (("header_rejects_reserved_word" "exact absurd (claim 0 1 0 0 0 80 (by decide)) (by decide)")))
(fault "trailing-bytes"
  "(fx= (fx+ 80 (fx+ nlen (fx+ ilen dlen))) n)" "(fx<= (fx+ 80 (fx+ nlen (fx+ ilen dlen))) n)" "support"
  (("header_extent_exact"
    "exact absurd (claim 0 0 0 0 0 81 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by decide)) (by decide)")))
(fault "missing-length-check"
  "(fx= (fx+ 80 (fx+ nlen (fx+ ilen dlen))) n)" "(fx= n n)" "support"
  (("header_size_bound"
    "exact absurd (claim 0 0 0 0 0 19537 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by decide)) (by decide)")
   ("header_extent_exact"
    "exact absurd (claim 0 0 0 0 0 19537 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by decide)) (by decide)")))
(fault "name-1025" "(fx<= nlen 1024)" "(fx<= nlen 1025)" "support"
  (("header_size_bound"
    "exact absurd (claim 0 0 1025 0 0 1105 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by decide)) (by decide)")))
(fault "inline-2049" "(fx<= ilen 2048)" "(fx<= ilen 2049)" "support"
  (("header_size_bound"
    "exact absurd (claim 0 0 0 2049 0 2129 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by decide)) (by decide)")))
(fault "dynamic-16385" "(fx<= dlen 16384)" "(fx<= dlen 16385)" "support"
  (("header_size_bound"
    "exact absurd (claim 0 0 0 0 16385 16465 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by decide)) (by decide)")))
(fault "consumer-kind-rejected" "(fx<= (fxand (fxshr fl 16) 7) 5)" "(fx<= (fxand (fxshr fl 16) 7) 4)" "support"
  (("header_accept_exact"
    "exact absurd (claim 327680 0 0 0 0 80 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide)) (by decide)")))
(control "same-rule-reordered"
  "(and (raw-flags-ok-p fl) (fx= rsv 0) (raw-extent-ok-p nlen ilen dlen n))"
  "(and (fx= rsv 0) (raw-extent-ok-p nlen ilen dlen n) (raw-flags-ok-p fl))" "support"
  (("header_accept_exact"
    "exact absurd (claim 327680 0 0 0 0 80 (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide) (by unfold u32; decide)) (by decide)"))
  (("AlienNative.otel_raw_guard_raw_hdr_ok_p"
    "funext a b c d e f\n  have e1 : GateEdited.AlienNative.otel_raw_guard_raw_flags_ok_p = OtelRawGuardProofs.AlienNative.otel_raw_guard_raw_flags_ok_p := rfl\n  have e2 : GateEdited.AlienNative.otel_raw_guard_raw_extent_ok_p = OtelRawGuardProofs.AlienNative.otel_raw_guard_raw_extent_ok_p := rfl\n  simp only [OtelRawGuardProofs.AlienNative.otel_raw_guard_raw_hdr_ok_p, GateEdited.AlienNative.otel_raw_guard_raw_hdr_ok_p, e1, e2]\n  cases OtelRawGuardProofs.AlienNative.otel_raw_guard_raw_flags_ok_p a <;> simp [Bool.and_comm]")))
