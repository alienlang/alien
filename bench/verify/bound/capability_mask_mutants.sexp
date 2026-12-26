;; Production faults for bench/verify/bound/CapabilityMaskProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "any-shared-bit-allows" "src/air/xa_air.aln"
  "(equal (fxand req eff) req))))"
  "(not (equal (fxand req eff) 0)))))" ""
  (("allowed_iff_every_capability_granted"
    "have g := (claim 3 1 (by unfold mask; omega) (by unfold mask; omega)).1 (by simp [xa_air_cap_allowed_p, xa_air_v_cap_minus, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl]) 1 (by decide)\n  revert g; decide")))
(fault "write-does-not-grant-read" "src/air/xa_air.aln"
  "(if (not (equal (fxand allowed 4) 0)) (fxor allowed 2) allowed)"
  "(if (not (equal (fxand allowed 4) 0)) (fxor allowed 1) allowed)" ""
  (("allowed_iff_every_capability_granted"
    "have h : forall i, Nat.testBit 2 i = true -> i = 1 := by\n    intro i h; rw [show (2 : Nat) = 2 ^ 1 by rfl, Nat.testBit_two_pow] at h; exact (of_decide_eq_true h).symm\n  have g := (claim 2 4 (by unfold mask; omega) (by unfold mask; omega)).2 (fun i hi => Or.inr (And.intro (h i hi) (by decide)))\n  simp [xa_air_cap_allowed_p, xa_air_v_cap_minus, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "empty-grant-allows" "src/air/xa_air.aln"
  "(equal (fxand req eff) req))))"
  "(or (equal allowed 0) (equal (fxand req eff) req)))))" ""
  (("empty_grant_refuses_every_request"
    "have g := claim 16 (by unfold mask; omega) (by decide)\n  exact g (by simp [xa_air_cap_allowed_p, xa_air_v_cap_minus, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl])")))
(fault "undefined-bit-allowed" "src/air/xa_air.aln"
  "(> allowed 2047))\n    nil"
  "(> allowed 4095))\n    nil" ""
  (("undefined_bits_are_refused"
    "have g := claim 0 2048 (by decide)\n  revert g; decide +kernel")))
(fault "malformed-request-allowed" "src/air/xa_air.aln"
  "(> allowed 2047))\n    nil"
  "(> allowed 2047))\n    (not (numberp req))" ""
  (("unparsed_request_is_refused"
    "have g := claim [105, 111] (AVal.int 1)\n  simp [xa_air_cap_allowed_p, xa_air_v_cap_minus, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(fault "closure-check-forgets-write-implies-read" "src/air/xa_air.aln"
  "(fx- req (fxand req (if (fx= (fxand allowed 4) 0) allowed (fxor allowed 2))))"
  "(fx- req (fxand req (if (fx= (fxand allowed 4) 0) allowed (fxor allowed 1))))" ""
  (("nothing_missing_iff_allowed"
    "have g := (claim 2 4 (by unfold mask; omega) (by unfold mask; omega)).2 (by simp [xa_air_cap_allowed_p, xa_air_v_cap_minus, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl])\n  simp [xa_air_cap_allowed_p, xa_air_v_cap_minus, aFxHalf, aFxModVal, show forall a b : Int, Int.emod a b = a % b from fun _ _ => rfl] at g")))
(control "same-bounds-other-order" "src/air/xa_air.aln"
  "(< req 0) (> req 2047) (< allowed 0) (> allowed 2047))"
  "(> req 2047) (< req 0) (< allowed 0) (> allowed 2047))" ""
  (("undefined_bits_are_refused"
    "have g := claim 0 2048 (by decide)\n  revert g; decide +kernel")))
