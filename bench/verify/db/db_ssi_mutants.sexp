;; Production faults for bench/verify/db/DbSsiGuardProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "commit-at-snapshot-overlaps" "lib/db/ssi.aln"
  "(and (or active2 (fx> commit2 snap1)) (or active1 (fx> commit1 snap2)))"
  "(and (or active2 (fx>= commit2 snap1)) (or active1 (fx> commit1 snap2)))" ""
  (("overlap_iff"
    "have g := claim true false 0 5 5 0 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  revert g; decide")))
(fault "only-one-side-checked" "lib/db/ssi.aln"
  "(and (or active2 (fx> commit2 snap1)) (or active1 (fx> commit1 snap2)))"
  "(or active2 (fx> commit2 snap1))" ""
  (("overlap_symmetric"
    "have g := claim true false 0 5 5 0 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [overlap_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "collects-one-commit-too-many" "lib/db/ssi.aln"
  "(fx<= commit min-snap))"
  "(fx<= commit (fx+ min-snap 1)))" ""
  (("pruned_overlaps_nothing_retained"
    "have g := claim true 6 0 0 5 5 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by simp [prunable_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl]) (by decide)\n  simp [overlap_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")
   ("later_commits_are_kept"
    "have g := claim 6 5 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by decide)\n  simp [prunable_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "key-lock-ignores-table" "lib/db/ssi.aln"
  "((PredKey t0 k0) (and (fx= t0 tid) (fx= k0 pk)))"
  "((PredKey t0 k0) (fx= k0 pk))" ""
  (("key_lock_matches_exactly"
    "have g := claim 1 7 2 7 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [pred_matches_key_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "range-end-open" "lib/db/ssi.aln"
  "(and (fx= t0 tid) (fx>= pk lo) (fx<= pk hi))"
  "(and (fx= t0 tid) (fx>= pk lo) (fx< pk hi))" ""
  (("key_range_covers_exactly"
    "have g := claim 1 5 15 1 15 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [in_range_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")
   ("range_lock_matches_exactly"
    "have g := claim 1 5 15 1 15 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [pred_matches_key_p, in_range_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "range-lock-stops-at-its-start" "lib/db/ssi.aln"
  "(in-range-p t0 lo hi tid pk)"
  "(in-range-p t0 lo lo tid pk)" ""
  (("range_lock_matches_exactly"
    "have g := claim 1 5 15 1 15 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [pred_matches_key_p, in_range_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "table-lock-never-matches" "lib/db/ssi.aln"
  "((PredTable t0) (fx= t0 tid))"
  "((PredTable t0) (fx< t0 tid))" ""
  (("table_lock_matches_exactly"
    "have g := claim 1 1 9 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  simp [pred_matches_key_p, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(control "same-overlap-other-order" "lib/db/ssi.aln"
  "(and (or active2 (fx> commit2 snap1)) (or active1 (fx> commit1 snap2)))"
  "(and (or active1 (fx> commit1 snap2)) (or active2 (fx> commit2 snap1)))" ""
  (("overlap_iff"
    "have g := claim true false 0 5 5 0 (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega) (by unfold fix aFxHalf; omega)\n  revert g; decide")))
