;; Production faults for bench/verify/db/DbPitrTargetProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "lsn-target-excluded" "lib/db/pitr.aln"
  "((PitrTargetLsn tlsn) (fx> end-lsn tlsn))"
  "((PitrTargetLsn tlsn) (fx>= end-lsn tlsn))" ""
  (("lsn_target_stops_after_target"
    "have g := claim 5 5 0 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  revert g; decide")))
(fault "time-target-reads-lsn" "lib/db/pitr.aln"
  "((PitrTargetTs tts) (fx> commit-ts tts))"
  "((PitrTargetTs tts) (fx> end-lsn tts))" ""
  (("ts_target_stops_after_target"
    "have g := claim 5 1 6 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [db_pitr_record_past_target_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "latest-stops-at-once" "lib/db/pitr.aln"
  "(PitrTargetLatest nil)))"
  "(PitrTargetLatest t)))" ""
  (("latest_target_never_stops"
    "have g := claim 1 1 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [db_pitr_record_past_target_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(control "same-test-other-order" "lib/db/pitr.aln"
  "((PitrTargetLsn tlsn) (fx> end-lsn tlsn))"
  "((PitrTargetLsn tlsn) (fx< tlsn end-lsn))" ""
  (("lsn_target_stops_after_target"
    "have g := claim 5 5 0 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  revert g; decide")))
