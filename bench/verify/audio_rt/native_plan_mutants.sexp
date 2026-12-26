;; Production faults for bench/verify/audio_rt/NativePlanProofs.lean, planted in ext/audio_rt/native.
;; (KIND id source anchor replacement ((theorem refutation) ...)); see check-native-plan-extraction.aln.
;; A control reuses the refutation of a fault, which must fail in its last `decide` step.
(fault "start-not-held" "adsp_plugin_leaf_s.aln"
  "(let* ((cs i64 (if (> base_ts (- imax uoff)) imax (+ base_ts uoff)))\n           (ch1" "(let* ((cs i64 (+ base_ts uoff))\n           (ch1"
  (("event_time_exact" "exact absurd (SRes.ok.inj (claim 9223372036854775807#64 1#64 2#64 0#64)).1 (by decide)")))
(fault "end-not-held" "adsp_plugin_leaf_s.aln"
  "(ce i64 (if (> cs (- imax ch1)) imax (+ cs ch1))))\n      (if (<= ev_t" "(ce i64 (+ cs ch1)))\n      (if (<= ev_t"
  (("event_time_exact" "exact absurd (SRes.ok.inj (claim 9223372036854775802#64 0#64 8#64 9223372036854775804#64)).1 (by decide)")))
(fault "last-frame-late" "adsp_plugin_leaf_s.aln" "(if (>= ev_t ce) (return ch1))" "(if (>= ev_t ce) (return ch))"
  (("event_time_exact" "exact absurd (SRes.ok.inj (claim 0#64 0#64 8#64 9#64)).1 (by decide)")
   ("event_time_in_block" "exact absurd (claim 0#64 0#64 8#64 9#64 8#64 (by decide) rfl) (by decide)")))
(fault "end-test-strict" "adsp_plugin_leaf_s.aln" "(if (>= ev_t ce) (return ch1))" "(if (> ev_t ce) (return ch1))"
  (("event_time_exact" "exact absurd (SRes.ok.inj (claim 9223372036854775806#64 0#64 8#64 9223372036854775807#64)).1 (by decide)")))
(fault "early-event-passes" "adsp_plugin_leaf_s.aln" "(if (<= ev_t cs) (return 0))" "(if (= ev_t cs) (return 0))"
  (("event_time_in_block" "exact absurd (claim 5#64 0#64 8#64 0#64 4294967291#64 (by decide) rfl) (by decide)")))
(fault "block-end-not-held" "adsp_plugin_leaf_s.aln" "(return (if (> cs (- imax ch1)) imax (+ cs ch1))))))" "(return (+ cs ch1)))))"
  (("block_end_exact" "exact absurd (SRes.ok.inj (claim 9223372036854775806#64 0#64 8#64)).1 (by decide)")))
(fault "drop-at-the-limit" "adsp_shim_leaf_s.aln" "(> fill hi) (> fill frames)" "(>= fill hi) (> fill frames)"
  (("drift_plan_exact" "exact absurd (SRes.ok.inj (claim 21474836480#64 5#64 2#64 1#64 (by decide) (by decide))).1 (by decide)")))
(fault "drop-starves-the-block" "adsp_shim_leaf_s.aln" "(> fill hi) (> fill frames)" "(> fill hi)"
  (("drift_plan_exact" "exact absurd (SRes.ok.inj (claim 4294967296#64 5#64 8#64 1#64 (by decide) (by decide))).1 (by decide)")
   ("drift_plan_fills_block" "exact absurd (claim 4294967296#64 5#64 8#64 1#64 34359738369#64 (by decide) (by decide) rfl) (by decide)")))
(fault "repeat-from-an-empty-queue" "adsp_shim_leaf_s.aln" "(< f1 lo) (> f1 0) (!= has_last 0)" "(< f1 lo) (!= has_last 0)"
  (("drift_plan_fills_block" "exact absurd (claim 4#64 0#64 8#64 1#64 30064771074#64 (by decide) (by decide) rfl) (by decide)")))
(fault "repeat-not-counted" "adsp_shim_leaf_s.aln" "(want i64 (- frames rep1))" "(want i64 frames)"
  (("drift_plan_fills_block" "exact absurd (claim 4#64 2#64 8#64 1#64 34359738370#64 (by decide) (by decide) rfl) (by decide)")))
(control "adds-zero" "adsp_shim_leaf_s.aln" "(f1 i64 (- fill drop1))" "(f1 i64 (- (+ fill 0) drop1))"
  (("drift_plan_exact" "exact absurd (SRes.ok.inj (claim 21474836480#64 5#64 2#64 1#64 (by decide) (by decide))).1 (by decide)"))
  (("adsp_s_sh_aa_dup_plan"
    "funext a b c d\n  have e : b + AlienSModel.sWord 0 = b := BitVec.add_zero b\n  simp only [NativePlanProofs.adsp_s_sh_aa_dup_plan, GateEdited.adsp_s_sh_aa_dup_plan, e]")))
