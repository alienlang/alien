;; Production faults for bench/verify/mvc/MvcGuardProofs.lean.
;; (kind id file needle replacement mode ((claim tactics) ...)); see bench/verify/bound/check-bound-extraction.aln.
(fault "accept-double-slash" "lib/mvc/controller.aln"
  "(or (fx= n 1) (not (fx= (byte s 1) 47)))"
  "(or (fx= n 1) (not (fx= (byte s 1) 0)))" ""
  (("redirect_accepted_stays_on_site"
    "have k : Not (aTruth (mvc_controller_mvc_safe_local_redirect_p 20 (.str [47, 47, 101])) = true) :=\n    fun q => (show Not (slashLike 47 = true /\\ slashLike 47 = true) from (claim [47, 47, 101] (by decide) 20 q).2) (by decide)\n  exact k (by decide +kernel)")))
(fault "accept-backslash" "lib/mvc/controller.aln"
  "(and (fx> b 31) (not (fx= b 92)) (not (fx= b 127)) (location-bytes-p s (fx+ i 1)))"
  "(and (fx> b 31) (not (fx= b 127)) (location-bytes-p s (fx+ i 1)))" ""
  (("redirect_accepted_stays_on_site"
    "have h := claim [47, 92, 101] (by decide) 20 (by rfl)\n  exact (show Not (slashLike 47 = true /\\ slashLike 92 = true) from h.2) (by decide)")
   ("redirect_accepted_bytes"
    "exact absurd ((claim [47, 92, 101] (by decide) 20 (by rfl)).2.2.2 92 (by decide)) (by decide)")))
(fault "accept-tab" "lib/mvc/controller.aln"
  "(and (fx> b 31) (not (fx= b 92))"
  "(and (fx> b 8) (not (fx= b 92))" ""
  (("redirect_accepted_stays_on_site"
    "have h := claim [47, 9, 47, 101] (by decide) 20 (by rfl)\n  exact (show Not (slashLike 47 = true /\\ slashLike 47 = true) from h.2) (by decide)")
   ("redirect_accepted_bytes"
    "exact absurd ((claim [47, 9, 47, 101] (by decide) 20 (by rfl)).2.2.2 9 (by decide)) (by decide)")))
(fault "accept-del" "lib/mvc/controller.aln"
  "(not (fx= b 127)) (location-bytes-p s (fx+ i 1))"
  "(not (fx= b 0)) (location-bytes-p s (fx+ i 1))" ""
  (("redirect_accepted_bytes"
    "exact absurd ((claim [47, 127] (by decide) 20 (by rfl)).2.2.2 127 (by decide)) (by decide)")))
(fault "accept-any-first-byte" "lib/mvc/controller.aln"
  "(fx= (byte s 0) 47)"
  "(fx> (byte s 0) 31)" ""
  (("redirect_accepted_stays_on_site"
    "have h := claim [97, 58, 98] (by decide) 20 (by rfl)\n  exact absurd h.1 (by decide)")))
(fault "skip-second-byte" "lib/mvc/controller.aln"
  "(location-bytes-p s 1))))"
  "(location-bytes-p s 2))))" ""
  (("redirect_accepted_stays_on_site"
    "have h := claim [47, 92, 101] (by decide) 20 (by rfl)\n  exact (show Not (slashLike 47 = true /\\ slashLike 92 = true) from h.2) (by decide)")
   ("redirect_accepted_bytes"
    "exact absurd ((claim [47, 92, 101] (by decide) 20 (by rfl)).2.2.2 92 (by decide)) (by decide)")))
(fault "check-every-other-byte" "lib/mvc/controller.aln"
  "(location-bytes-p s (fx+ i 1))"
  "(location-bytes-p s (fx+ i 2))" ""
  (("redirect_accepted_bytes"
    "exact absurd ((claim [47, 97, 10] (by decide) 20 (by rfl)).2.2.2 10 (by decide)) (by decide)")))
(fault "limit-4097" "lib/mvc/controller.aln"
  "(fx<= n 4096) (fx= (byte s 0) 47)"
  "(fx<= n 4097) (fx= (byte s 0) 47)" "lemmas"
  (("redirect_accepted_bytes"
    "suffices k : forall F : Nat, F = 5000 -> False from k _ rfl\n  intro F hF\n  have hl : (47 :: List.replicate 4096 97 : List UInt8).length = 4097 := by rw [List.length_cons, List.length_replicate]\n  have hs : (47 :: List.replicate 4096 97 : List UInt8).length < 1152921504606846976 := by rw [hl]; omega\n  have l := loop_spec (47 :: List.replicate 4096 97 : List UInt8) hs F 1 (by rw [hl]; omega)\n  have c0 := charAt (47 :: List.replicate 4096 97 : List UInt8) 0 (by rw [hl]; omega) hs\n  have c1 := charAt (47 :: List.replicate 4096 97 : List UInt8) 1 (by rw [hl]; omega) hs\n  simp only [Int.natCast_zero, Int.natCast_one, List.getElem_cons_zero, List.getElem_cons_succ, List.getElem_replicate] at c0 c1\n  have a : ((47 :: List.replicate 4096 97 : List UInt8).drop 1).all okByte = true := by\n    rw [List.drop_succ_cons, List.drop_zero, List.all_replicate]; decide\n  have d : decide ((47 :: List.replicate 4096 97 : List UInt8).length - 1 < F) = true := by rw [hl, hF]; decide\n  rw [a, d, Int.natCast_one] at l\n  have la : aLen (.str (47 :: List.replicate 4096 97 : List UInt8)) = .int 4097 := by simp only [aLen, Int.ofNat_eq_natCast, hl]; rfl\n  have t : aTruth (mvc_controller_mvc_safe_local_redirect_p F (.str (47 :: List.replicate 4096 97 : List UInt8))) = true := by\n    unfold mvc_controller_mvc_safe_local_redirect_p\n    dsimp only\n    rw [guard_str, la, c0, c1, l]\n    decide\n  have g := (claim (47 :: List.replicate 4096 97 : List UInt8) hs F t).2.1\n  rw [hl] at g; omega")))
(fault "limit-4095" "lib/mvc/controller.aln"
  "(fx<= n 4096) (fx= (byte s 0) 47)"
  "(fx<= n 4095) (fx= (byte s 0) 47)" "lemmas"
  (("redirect_accept_exact"
    "suffices k : forall F : Nat, F = 5000 -> False from k _ rfl\n  intro F hF\n  have hl : (47 :: List.replicate 4095 97 : List UInt8).length = 4096 := by rw [List.length_cons, List.length_replicate]\n  have hs : (47 :: List.replicate 4095 97 : List UInt8).length < 1152921504606846976 := by rw [hl]; omega\n  have l := loop_spec (47 :: List.replicate 4095 97 : List UInt8) hs F 1 (by rw [hl]; omega)\n  have c0 := charAt (47 :: List.replicate 4095 97 : List UInt8) 0 (by rw [hl]; omega) hs\n  have c1 := charAt (47 :: List.replicate 4095 97 : List UInt8) 1 (by rw [hl]; omega) hs\n  simp only [Int.natCast_zero, Int.natCast_one, List.getElem_cons_zero, List.getElem_cons_succ, List.getElem_replicate] at c0 c1\n  have a : ((47 :: List.replicate 4095 97 : List UInt8).drop 1).all okByte = true := by\n    rw [List.drop_succ_cons, List.drop_zero, List.all_replicate]; decide\n  have d : decide ((47 :: List.replicate 4095 97 : List UInt8).length - 1 < F) = true := by rw [hl, hF]; decide\n  rw [a, d, Int.natCast_one] at l\n  have la : aLen (.str (47 :: List.replicate 4095 97 : List UInt8)) = .int 4096 := by simp only [aLen, Int.ofNat_eq_natCast, hl]; rfl\n  have t : aTruth (mvc_controller_mvc_safe_local_redirect_p F (.str (47 :: List.replicate 4095 97 : List UInt8))) = false := by\n    unfold mvc_controller_mvc_safe_local_redirect_p\n    dsimp only\n    rw [guard_str, la, c0, c1, l]\n    decide\n  have g := (claim (47 :: List.replicate 4095 97 : List UInt8) hs F (by rw [hl]; omega)).mpr (.intro (by rw [hl]; omega) (.intro rfl (.intro (by\n    rw [List.getElem?_cons_succ, List.getElem?_replicate]; decide) (fun b h => by\n    rcases List.mem_cons.mp h with e | e\n    . subst e; decide\n    . rw [(List.mem_replicate.mp e).2]; decide))))\n  rw [t] at g; cases g")))
(fault "refuse-space" "lib/mvc/controller.aln"
  "(and (fx> b 31) (not (fx= b 92))"
  "(and (fx> b 32) (not (fx= b 92))" ""
  (("redirect_accept_exact"
    "have z : aTruth (mvc_controller_mvc_safe_local_redirect_p 20 (.str [47, 32])) = false := by rfl\n  exact absurd (z.symm.trans ((claim [47, 32] (by decide) 20 (by decide)).mpr (by decide))) (by decide)")))
(fault "target-unchecked" "lib/mvc/controller.aln"
  "(if (mvc-safe-local-redirect-p s) s \"/\"))"
  "(if (mvc-safe-local-redirect-p \"/\") s \"/\"))" ""
  (("redirect_target_stays_on_site"
    "refine (claim [47, 47, 101] (by decide) 20).elim (fun t h => ?_)\n  have e := AVal.str.inj ((show mvc_controller_mvc_local_redirect_target 20 (.str [47, 47, 101]) = .str [47, 47, 101] by rfl).symm.trans h.1)\n  subst e\n  exact (show Not (slashLike 47 = true /\\ slashLike 47 = true) from h.2.1.2) (by decide)")))
(fault "nonce-drops-epoch-byte" "lib/mvc/session.aln"
  "(fxand (fxshr boot-epoch 24) 255)"
  "(fxand (fxshr boot-epoch 16) 255)" ""
  (("nonce_unique"
    "exact absurd (claim (0) (0) (0) (16777216) (0) (0) (by unfold nonceInRange; omega) (by unfold nonceInRange; omega) (by rfl)) (by decide)")))
(fault "nonce-drops-seq-byte" "lib/mvc/session.aln"
  "(fxshl (fxand (fxshr seal-seq 32) 255) 24)"
  "(fxshl (fxand (fxshr seal-seq 24) 255) 24)" ""
  (("nonce_unique"
    "exact absurd (claim (0) (0) (0) (0) (0) (4294967296) (by unfold nonceInRange; omega) (by unfold nonceInRange; omega) (by rfl)) (by decide)")))
(fault "nonce-swaps-slot-bytes" "lib/mvc/session.aln"
  "(fxand (fxshr worker-slot 8) 255)"
  "(fxand worker-slot 255)" ""
  (("nonce_unique"
    "exact absurd (claim (0) (0) (0) (0) (256) (0) (by unfold nonceInRange; omega) (by unfold nonceInRange; omega) (by rfl)) (by decide)")))
(fault "nonce-slot-wraps" "lib/mvc/session.aln"
  "(fx>= worker-slot 65536)"
  "(fx> worker-slot 65536)" ""
  (("nonce_out_of_range_refused"
    "refine (claim (0) (65536) (0) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold nonceInRange; omega)).elim (fun x h => ?_)\n  have k := congrArg (aIsDataTag \"__data_13:result/result:result/err\") h\n  exact absurd (k.symm.trans (show _ = false by rfl)) (by simp only [aIsDataTag, show aIsDataTagStr \"__data_13:result/result:result/err\" = true by decide]; decide)")))
(fault "nonce-seq-wraps" "lib/mvc/session.aln"
  "(fx>= seal-seq 1099511627776)"
  "(fx> seal-seq 1099511627776)" ""
  (("nonce_out_of_range_refused"
    "refine (claim (0) (0) (1099511627776) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold alienInFix61 aFxHalf; omega) (by unfold nonceInRange; omega)).elim (fun x h => ?_)\n  have k := congrArg (aIsDataTag \"__data_13:result/result:result/err\") h\n  exact absurd (k.symm.trans (show _ = false by rfl)) (by simp only [aIsDataTag, show aIsDataTagStr \"__data_13:result/result:result/err\" = true by decide]; decide)")))
(fault "nonce-refuses-last-epoch" "lib/mvc/session.aln"
  "(fx>= boot-epoch 2147483648)"
  "(fx>= boot-epoch 2147483647)" ""
  (("nonce_layout"
    "have h := claim (2147483647) (0) (0) (by unfold nonceInRange; omega)\n  exact absurd (show \"__data_13:result/result:result/err\" = \"__data_13:result/result:result/ok\" from congrArg (fun v => match v with | AVal.vec (.err t :: _) => t | _ => \"\") h) (by decide)")))
(fault "gate-ignores-errors" "lib/mvc/changeset.aln"
  "((not (cs-valid-p cs)) \"invalid changeset\")"
  "((not (equal tag tag)) \"invalid changeset\")" ""
  (("write_gate_sound"
    "exact absurd (claim \"p\" \"create\" \"p\" \"create\" 1 .nil [] false (by simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, csVal])) (by unfold writeAllowed; simp)")
   ("recorded_error_blocks_write"
    "refine (claim \"p\" \"create\" \"p\" \"create\" 1 .nil [] true [97] [98] [99] (by unfold alienInFix61 aFxHalf; omega)).elim (fun x h => ?_)\n  have z : mvc_changeset_cs_write_refusal (mvc_changeset_cs_add_error (csVal \"p\" \"create\" 1 .nil [] true)\n      (.str [97]) (.str [98]) (.str [99])) (.sym \"p\") (.sym \"create\") = .nil := by\n    simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, mvc_changeset_cs_add_error,\n      mvc_core_changeset_with_error, csVal]\n  rw [z] at h; cases h")))
(fault "gate-ignores-model" "lib/mvc/changeset.aln"
  "((not (equal (core/changeset-model-tag cs) tag)) \"changeset model mismatch\")"
  "((not (equal tag tag)) \"changeset model mismatch\")" ""
  (("write_gate_sound"
    "exact absurd (claim \"q\" \"create\" \"p\" \"create\" 1 .nil [] true (by simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, csVal])) (by unfold writeAllowed; simp)")))
(fault "gate-create-takes-update" "lib/mvc/changeset.aln"
  "(if (eq k 'create) nil \"expected create changeset\")"
  "(if (or (eq k 'create) (eq k 'update)) nil \"expected create changeset\")" ""
  (("write_gate_sound"
    "exact absurd (claim \"p\" \"update\" \"p\" \"create\" 1 .nil [] true (by simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, csVal])) (by unfold writeAllowed; simp)")))
(fault "gate-update-takes-any" "lib/mvc/changeset.aln"
  "(if (eq k 'update) nil \"expected update changeset\")"
  "(if (or (eq k 'update) (eq k 'delete)) nil \"expected update changeset\")" ""
  (("write_gate_sound"
    "exact absurd (claim \"p\" \"delete\" \"p\" \"update\" 1 .nil [] true (by simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, csVal])) (by unfold writeAllowed; simp)")))
(fault "gate-unknown-write-passes" "lib/mvc/changeset.aln"
  "((and (eq op 'upsert) (or (eq k 'create) (eq k 'update))) nil)"
  "((or (eq k 'create) (eq k 'update)) nil)" ""
  (("write_gate_sound"
    "exact absurd (claim \"p\" \"create\" \"p\" \"delete\" 1 .nil [] true (by simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, csVal])) (by unfold writeAllowed; simp)")))
(fault "gate-upsert-refuses-update" "lib/mvc/changeset.aln"
  "((and (eq op 'upsert) (or (eq k 'create) (eq k 'update))) nil)"
  "((and (eq op 'upsert) (eq k 'create)) nil)" ""
  (("write_gate_exact"
    "have w : writeAllowed \"p\" \"update\" \"p\" \"upsert\" [] true := by unfold writeAllowed; simp\n  have z : Not (mvc_changeset_cs_write_refusal (csVal \"p\" \"update\" 1 .nil [] true) (.sym \"p\") (.sym \"upsert\") = .nil) := by\n    simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, csVal]\n  rcases claim \"p\" \"update\" \"p\" \"upsert\" 1 .nil [] true with h | h\n  . exact z h.2\n  . exact h.1 w")))
(fault "new-changeset-invalid" "lib/mvc/core.aln"
  "(make-changeset model-tag op-kind expected-ver data errors (null errors))"
  "(make-changeset model-tag op-kind expected-ver data errors (not (null errors)))" ""
  (("changeset_new_valid"
    "have h := claim \"p\" \"create\" 1 .nil (by unfold alienInFix61 aFxHalf; omega)\n  exact absurd (show false = true from congrArg (fun v => match v with | AVal.vec [_, _, _, _, _, _, w] => aTruth w | _ => false) h) (by decide)")))
(fault "error-keeps-valid-flag" "lib/mvc/core.aln"
  "(t (append es (list e)))) nil)))"
  "(t (append es (list e)))) (changeset-valid cs))))" ""
  (("recorded_error_exact"
    "refine (claim \"p\" \"create\" 1 .nil [] true [97] [98] [99] (by unfold alienInFix61 aFxHalf; omega)).elim (fun d h => ?_)\n  exact absurd (show true = false from congrArg (fun v => match v with | AVal.vec [_, _, _, _, _, e, w] => aTruth w | _ => true) h) (by decide)")))
(fault "error-replaces-earlier" "lib/mvc/core.aln"
  "((null (cdr es)) (cons (car es) (list e)))"
  "((null (cdr es)) (cons e es))" ""
  (("recorded_error_exact"
    "refine (claim \"p\" \"create\" 1 .nil [errVal [1] [2] [3]] false [97] [98] [99] (by unfold alienInFix61 aFxHalf; omega)).elim (fun d h => ?_)\n  exact absurd (show aList [errVal [97] [98] [99], errVal [1] [2] [3]] = aList [errVal [1] [2] [3], errVal [97] [98] [99]] from congrArg (fun v => match v with | AVal.vec [_, _, _, _, _, e, w] => e | _ => .nil) h) (by decide)")))
(fault "third-error-goes-first" "lib/mvc/core.aln"
  "((null (cdr (cdr es))) (cons (car es) (cons (cadr es) (list e))))"
  "((null (cdr (cdr es))) (cons e es))" ""
  (("recorded_error_exact"
    "refine (claim \"p\" \"create\" 1 .nil [errVal [1] [2] [3], errVal [4] [5] [6]] false [97] [98] [99] (by unfold alienInFix61 aFxHalf; omega)).elim (fun d h => ?_)\n  exact absurd (show aList [errVal [97] [98] [99], errVal [1] [2] [3], errVal [4] [5] [6]] = aList [errVal [1] [2] [3], errVal [4] [5] [6], errVal [97] [98] [99]] from congrArg (fun v => match v with | AVal.vec [_, _, _, _, _, e, w] => e | _ => .nil) h) (by decide)")))
(fault "fourth-error-goes-first" "lib/mvc/core.aln"
  "(t (append es (list e)))"
  "(t (append (list e) es))" ""
  (("recorded_error_exact"
    "refine (claim \"p\" \"create\" 1 .nil [errVal [1] [2] [3], errVal [4] [5] [6], errVal [7] [8] [9]] false [97] [98] [99] (by unfold alienInFix61 aFxHalf; omega)).elim (fun d h => ?_)\n  exact absurd (show aList [errVal [97] [98] [99], errVal [1] [2] [3], errVal [4] [5] [6], errVal [7] [8] [9]] = aList [errVal [1] [2] [3], errVal [4] [5] [6], errVal [7] [8] [9], errVal [97] [98] [99]] from congrArg (fun v => match v with | AVal.vec [_, _, _, _, _, e, w] => e | _ => .nil) h) (by decide)")))
(fault "built-always-valid" "lib/mvc/core.aln"
  "(make-changeset model-tag op-kind expected-ver data errors (null errors))"
  "(make-changeset model-tag op-kind expected-ver data errors t)" ""
  (("changeset_built_exact"
    "have h := claim \"p\" \"create\" 1 .nil [errVal [1] [2] [3]] (by unfold alienInFix61 aFxHalf; omega)\n  exact absurd (show true = false from congrArg (fun v => match v with | AVal.vec [_, _, _, _, _, e, w] => aTruth w | _ => false) h) (by decide)")))
(fault "built-single-error-dropped" "lib/mvc/core.aln"
  "(make-changeset model-tag op-kind expected-ver data errors (null errors))"
  "(let ((es (if (null (cdr errors)) nil errors))) (make-changeset model-tag op-kind expected-ver data es (null es)))" ""
  (("built_with_errors_blocks_write"
    "refine (claim \"p\" \"create\" \"p\" \"create\" 1 .nil [errVal [1] [2] [3]] (by unfold alienInFix61 aFxHalf; omega) (by simp)).elim (fun x h => ?_)\n  have z : mvc_changeset_cs_write_refusal (mvc_core_changeset_new (.sym \"p\") (.sym \"create\") (.int 1) .nil (aList [errVal [1] [2] [3]]))\n      (.sym \"p\") (.sym \"create\") = .nil := by\n    simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, mvc_core_changeset_new]\n  rw [z] at h; cases h")))
(fault "error-not-recorded" "lib/mvc/changeset.aln"
  "(core/changeset-with-error cs (core/make-fielderr field code msg))"
  "(if (equal code \"\") (core/changeset-with-error cs (core/make-fielderr field code msg)) cs)" ""
  (("recorded_error_blocks_write"
    "refine (claim \"p\" \"create\" \"p\" \"create\" 1 .nil [] true [97] [98] [99] (by unfold alienInFix61 aFxHalf; omega)).elim (fun x h => ?_)\n  have z : mvc_changeset_cs_write_refusal (mvc_changeset_cs_add_error (csVal \"p\" \"create\" 1 .nil [] true)\n      (.str [97]) (.str [98]) (.str [99])) (.sym \"p\") (.sym \"create\") = .nil := by\n    simp [mvc_changeset_cs_write_refusal, mvc_changeset_cs_valid_p, mvc_changeset_cs_add_error,\n      mvc_core_changeset_with_error, csVal]\n  rw [z] at h; cases h")))
(control "redirect-check-reordered" "lib/mvc/controller.aln"
  "(and (fx>= n 1) (fx<= n 4096) (fx= (byte s 0) 47)"
  "(and (fx<= n 4096) (fx>= n 1) (fx= (byte s 0) 47)" ""
  (("redirect_accepted_stays_on_site"
    "have k : Not (aTruth (mvc_controller_mvc_safe_local_redirect_p 20 (.str [47, 47, 101])) = true) :=\n    fun q => (show Not (slashLike 47 = true /\\ slashLike 47 = true) from (claim [47, 47, 101] (by decide) 20 q).2) (by decide)\n  exact k (by decide +kernel)")))
