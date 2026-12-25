;; Production faults for bench/verify/playground/WhGuardBudgetProofs.lean, planted in
;; examples/alienpic/playground/wh_guard.aln.
;; (KIND id anchor replacement mode ((theorem refutation) ...)); see check-app-bind-extraction.aln for the kinds.
;; A control reuses the refutation of a fault, which must fail in its last `decide` step.
(fault "node-cap-513" "(def WH-MAX-AQL-NODES () -> i64 512)" "(def WH-MAX-AQL-NODES () -> i64 513)" "support"
  (("query_above_512_nodes_rejected"
    "have hall : forall n, nodesAll (List.replicate n (.dw_aql_sint 0)) = n := by\n    intro n; induction n with\n    | zero => rfl\n    | succ n ih => simp only [List.replicate, nodesAll, nodes, ih]; omega\n  have hq : nodes (.dw_aql_slist (List.replicate 512 (.dw_aql_sint 0))) = 513 := by simp only [nodes, hall]\n  have g := claim (.dw_aql_slist (List.replicate 512 (.dw_aql_sint 0))) 514 (by omega) (by omega)\n  have k := (checked_spec (.dw_aql_slist (List.replicate 512 (.dw_aql_sint 0))) 514 513 (by omega) (by omega) rfl).1 (by omega)\n  rw [k] at g; exact absurd g (by rw [hq]; decide)")))
(fault "node-cap-511" "(def WH-MAX-AQL-NODES () -> i64 512)" "(def WH-MAX-AQL-NODES () -> i64 511)" "support"
  (("query_within_512_nodes_counted"
    "have hall : forall n, nodesAll (List.replicate n (.dw_aql_sint 0)) = n := by\n    intro n; induction n with\n    | zero => rfl\n    | succ n ih => simp only [List.replicate, nodesAll, nodes, ih]; omega\n  have hq : nodes (.dw_aql_slist (List.replicate 511 (.dw_aql_sint 0))) = 512 := by simp only [nodes, hall]\n  have g := claim (.dw_aql_slist (List.replicate 511 (.dw_aql_sint 0))) 513 (by omega) (by omega)\n  have k := (checked_spec (.dw_aql_slist (List.replicate 511 (.dw_aql_sint 0))) 513 511 (by omega) (by omega) rfl).2 (by omega)\n  rw [g] at k; exact absurd k (by rw [hq]; decide)")))
(fault "nested-nodes-skipped" "(count-sexp-nodes-wl (append-list-rev xs rest) (fx+ cnt 1) cap)" "(count-sexp-nodes-wl rest (fx+ cnt 1) cap)" "bare"
  (("query_within_512_nodes_counted"
    "have g := claim (.dw_aql_slist [.dw_aql_sint 0]) 3 (by decide) (by decide)\n  exact absurd (show okCount 1 = okCount 2 from g) (by unfold okCount; simp)")))
(fault "atoms-not-counted" "(_ (count-sexp-nodes-wl rest (fx+ cnt 1) cap))" "(_ (count-sexp-nodes-wl rest cnt cap))" "bare"
  (("query_within_512_nodes_counted"
    "have g := claim (.dw_aql_sint 0) 2 (by decide) (by decide)\n  exact absurd (show okCount 0 = okCount 1 from g) (by unfold okCount; simp)")))
(fault "budget-one-byte-over" "(def WH-MAX-MEM-BUDGET () -> i64 16777216)" "(def WH-MAX-MEM-BUDGET () -> i64 16777217)" "bare"
  (("budget_never_exceeds_cap" "exact absurd (claim 0 1 16777217 (by decide) (by decide) (by decide) (by decide)) (by decide)")))
(fault "budget-ignores-used" "(fx/ (fx- (WH-MAX-MEM-BUDGET) used) rows)" "(fx/ (WH-MAX-MEM-BUDGET) rows)" "bare"
  (("budget_never_exceeds_cap" "exact absurd (claim 8388608 1 8388609 (by decide) (by decide) (by decide) (by decide)) (by decide)")))
(fault "budget-refuses-exact-fit" "(fx<= unit (fx/" "(fx< unit (fx/" "bare"
  (("budget_accept_exact" "exact absurd (claim 0 4096 4096 (by decide) (by decide) (by decide)) (by decide)")))
(control "same-budget-other-order"
  "(or (fx<= rows 0) (fx<= unit (fx/ (fx- (WH-MAX-MEM-BUDGET) used) rows)))"
  "(or (fx<= unit (fx/ (fx- (WH-MAX-MEM-BUDGET) used) (if (fx<= rows 0) 1 rows))) (fx<= rows 0))" "bare"
  (("budget_accept_exact" "exact absurd (claim 0 4096 4096 (by decide) (by decide) (by decide)) (by decide)"))
  (("AlienNative.wh_guard_wh_budget_ok_p"
    "funext used rows unit\n  have e : GateEdited.AlienNative.wh_guard_wh_max_mem_budget = WhGuardBudgetProofs.AlienNative.wh_guard_wh_max_mem_budget := rfl\n  simp only [WhGuardBudgetProofs.AlienNative.wh_guard_wh_budget_ok_p, GateEdited.AlienNative.wh_guard_wh_budget_ok_p, e]\n  cases g : aFx61Le rows (Int64.ofInt 0) <;> simp [g]")))
;; The add-then-compare form the guard replaced. Rows and widths stay far too small to wrap through guard-dw-plan.
(masked "budget-wraps"
  "(or (fx<= rows 0) (fx<= unit (fx/ (fx- (WH-MAX-MEM-BUDGET) used) rows)))"
  "(fx<= (fx+ used (fx* rows unit)) (WH-MAX-MEM-BUDGET))" "bare"
  (("budget_never_exceeds_cap"
    "exact absurd (claim 0 2147483648 1073741824 (by decide) (by decide) (by decide) (by decide)) (by decide)")))
