-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-app-bind-extraction.aln
/- Playground query guards, proved over the shipped code.

   `wh_guard/guard-aql-sexp` counts the nodes of every AlienQL query with `checked-node-count` before it looks at
   joins, and `wh_guard/guard-dw-plan` tests every sort, group, window, distinct, set-operation, join-build and CTE
   byte budget with `wh-budget-ok-p`. The block below is both guards with the whole counting traversal and the two caps,
   extracted from examples/alienpic/playground/wh_guard.aln.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.
   No copy of either decision remains in that module.

   Limits: these are the two decisions, not the walk over the physical plan. The theorems do not show that
   `guard-dw-plan` passes the right row and byte estimates to the budget test, that those estimates bound real memory
   use, or that its row, join, CTE-count and column caps hold. tests/web/pure/wh_guard_boundary_test.aln drives both real
   callers at 512 and 513 nodes, and nine of the eleven budget tests at 16 MiB and at the next larger estimate. The
   other two make no difference that a test could see: the one across join inputs cannot be reached above the cap, and
   the one for a single CTE is repeated for the CTE and its body.
   The budget claims assume nonnegative estimates: they are row counts, string lengths and sums of both.
-/

-- BEGIN EXTRACTED APP_BIND
-- Mechanically extracted from pure Alien by alien-lean --typed (Lean 4 Init only)
import AlienPrelude
import AlienTypedPrelude

namespace WhGuardBudgetProofs

set_option linter.unusedVariables false
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false

open AlienPrelude
variable [AValModel]

inductive ResultResult (ok : Type) (err : Type) where
  | result_ok (val : ok) : ResultResult ok err
  | result_err (__xal_f_err : err) : ResultResult ok err
  deriving Repr, DecidableEq

inductive DwAqlAqlsexp where
  | dw_aql_satom (txt : List UInt8) : DwAqlAqlsexp
  | dw_aql_sstr (txt : List UInt8) : DwAqlAqlsexp
  | dw_aql_sint (v : Int) : DwAqlAqlsexp
  | dw_aql_sflt (v : Float) : DwAqlAqlsexp
  | dw_aql_slist (items : List DwAqlAqlsexp) : DwAqlAqlsexp
  deriving Repr

/-- Alien type: Int -/
def wh_guard_wh_max_aql_nodes : AVal :=
  (aRet61 (AVal.int 512))

def wh_guard_wh_max_aql_nodes_int : Int :=
  512

@[simp] def wh_guard_wh_max_aql_nodes_typed : Int :=
  512

/-- Alien type: Int -/
def wh_guard_wh_max_mem_budget : AVal :=
  (aRet61 (AVal.int 16777216))

def wh_guard_wh_max_mem_budget_int : Int :=
  16777216

@[simp] def wh_guard_wh_max_mem_budget_typed : Int :=
  16777216

/-- Alien type: (used : Int) -> (rows : Int) -> (unit : Int) -> Bool -/
def wh_guard_wh_budget_ok_p (__xal_var_used : AVal) (__xal_var_rows : AVal) (__xal_var_unit : AVal) : AVal :=
  (aGuard (aIn61 __xal_var_used) (aGuard (aIn61 __xal_var_rows) (aGuard (aIn61 __xal_var_unit) (if aTruth (aFxLe __xal_var_used wh_guard_wh_max_mem_budget) then (let __xal_or := (aFxLe __xal_var_rows (AVal.int 0)); if aTruth __xal_or then __xal_or else (aFxLe __xal_var_unit (aFxDiv (aFxSub wh_guard_wh_max_mem_budget __xal_var_used) __xal_var_rows))) else AVal.nil))))

@[simp] def wh_guard_wh_budget_ok_p_typed (__xal_var_used : Int) (__xal_var_rows : Int) (__xal_var_unit : Int) : Bool :=
  (if _h : (aFxWrap __xal_var_used) <= (aFxWrap wh_guard_wh_max_mem_budget_typed) then (if _h : (aFxWrap __xal_var_rows) <= (aFxWrap 0) then true else (decide ((aFxWrap __xal_var_unit) <= (aFxWrap (aFxDivInt (aFxSubInt wh_guard_wh_max_mem_budget_typed __xal_var_used) __xal_var_rows))))) else false)

mutual
/-- Alien type: (xs : List DwAqlAqlsexp) -> (acc : List DwAqlAqlsexp) -> List DwAqlAqlsexp -/
def wh_guard_append_list_rev (fuel : Nat) (__xal_var_xs : AVal) (__xal_var_acc : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_xs) __xal_var_xs (aGuardTy (aIsList __xal_var_acc) __xal_var_acc (let __xal_ret := (if aTruth (aNull __xal_var_xs) then __xal_var_acc else (wh_guard_append_list_rev fuel (aCdr __xal_var_xs) (aCons (aCar __xal_var_xs) __xal_var_acc))); (aGuardTy (aIsList __xal_ret) __xal_ret __xal_ret))))

/-- Alien type: (wl : List DwAqlAqlsexp) -> (cnt : Int) -> (cap : Int) -> ResultResult Int (List UInt8) -/
def wh_guard_count_sexp_nodes_wl (fuel : Nat) (__xal_var_wl : AVal) (__xal_var_cnt : AVal) (__xal_var_cap : AVal) : AVal :=
  match fuel with
  | 0 => AVal.nil
  | fuel + 1 =>
    (aGuardTy (aIsList __xal_var_wl) __xal_var_wl (aGuard (aIn61 __xal_var_cnt) (aGuard (aIn61 __xal_var_cap) (let __xal_ret := (if aTruth (aFxGt __xal_var_cnt __xal_var_cap) then (let __xg1 := (AVal.str ([119, 104, 95, 103, 117, 97, 114, 100, 58, 32, 65, 108, 105, 101, 110, 81, 76, 32, 65, 83, 84, 32, 99, 111, 109, 112, 108, 101, 120, 105, 116, 121, 32, 101, 120, 99, 101, 101, 100, 115, 32, 99, 97, 112, 32, 111, 102, 32, 53, 49, 50, 32, 110, 111, 100, 101, 115] : List UInt8)); (AVal.vec [AVal.err "__data_13:result/result:result/err", __xg1])) else (if aTruth (aNull __xal_var_wl) then (let __xg1 := __xal_var_cnt; (AVal.vec [AVal.err "__data_13:result/result:result/ok", __xg1])) else ((fun __xal_var_cur __xal_var_rest => (let __xal_m := __xal_var_cur; if aIsErr __xal_m then __xal_m else (if aTruth (aPatTake (aPatAnd (aPatAnd (some (aTruth (aVecP __xal_m))) (some (decide (aVecLen __xal_m = AVal.int 2)))) (aPatDataTag __xal_m "__data_14:dw.aql/aqlsexp:dw.aql/slist")) (aUnmodelled "match:160-199-100-1655924068-3627662530-2192292352-1382506884" __xal_m)) then (let __xal_var_xs := (aVecRef __xal_m (AVal.int 1)); (wh_guard_count_sexp_nodes_wl fuel (wh_guard_append_list_rev fuel __xal_var_xs __xal_var_rest) (aFxAdd __xal_var_cnt (AVal.int 1)) __xal_var_cap)) else (wh_guard_count_sexp_nodes_wl fuel __xal_var_rest (aFxAdd __xal_var_cnt (AVal.int 1)) __xal_var_cap)))) (aCar __xal_var_wl) (aCdr __xal_var_wl)))); (aGuardTy ((fun __xal_v => aIsDataTag "__data_13:result/result:result/ok" __xal_v || aIsDataTag "__data_13:result/result:result/err" __xal_v) __xal_ret) __xal_ret __xal_ret)))))

end

/-- Alien type: (sx : DwAqlAqlsexp) -> ResultResult Int (List UInt8) -/
def wh_guard_checked_node_count (fuel : Nat) (__xal_var_sx : AVal) : AVal :=
  (aGuardTy ((fun __xal_v => aIsDataTag "__data_14:dw.aql/aqlsexp:dw.aql/satom" __xal_v || aIsDataTag "__data_14:dw.aql/aqlsexp:dw.aql/sstr" __xal_v || aIsDataTag "__data_14:dw.aql/aqlsexp:dw.aql/sint" __xal_v || aIsDataTag "__data_14:dw.aql/aqlsexp:dw.aql/sflt" __xal_v || aIsDataTag "__data_14:dw.aql/aqlsexp:dw.aql/slist" __xal_v) __xal_var_sx) __xal_var_sx (let __xal_ret := (wh_guard_count_sexp_nodes_wl fuel (aList [__xal_var_sx]) (AVal.int 0) wh_guard_wh_max_aql_nodes); (aGuardTy ((fun __xal_v => aIsDataTag "__data_13:result/result:result/ok" __xal_v || aIsDataTag "__data_13:result/result:result/err" __xal_v) __xal_ret) __xal_ret __xal_ret)))

namespace AlienNative

def wh_guard_wh_max_aql_nodes : _root_.Int64 :=
  (_root_.Int64.ofInt ((512 : _root_.Int)))

theorem wh_guard_wh_max_aql_nodes_aval_bridge :
    _root_.WhGuardBudgetProofs.wh_guard_wh_max_aql_nodes = _root_.AlienTypedPrelude.aOfI64 (wh_guard_wh_max_aql_nodes) := by
  have __xal_he0 : (_root_.Int64.ofInt 512).toInt = 512 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 512 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 512) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 512) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.WhGuardBudgetProofs.wh_guard_wh_max_aql_nodes, wh_guard_wh_max_aql_nodes, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.WhGuardBudgetProofs.wh_guard_wh_max_aql_nodes, wh_guard_wh_max_aql_nodes, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def wh_guard_wh_max_mem_budget : _root_.Int64 :=
  (_root_.Int64.ofInt ((16777216 : _root_.Int)))

theorem wh_guard_wh_max_mem_budget_aval_bridge :
    _root_.WhGuardBudgetProofs.wh_guard_wh_max_mem_budget = _root_.AlienTypedPrelude.aOfI64 (wh_guard_wh_max_mem_budget) := by
  have __xal_he0 : (_root_.Int64.ofInt 16777216).toInt = 16777216 := _root_.AlienTypedPrelude.alien_i64_ofInt_toInt (by omega) (by omega)
  have __xal_hl0 : _root_.AlienPrelude.AVal.int 16777216 = _root_.AlienTypedPrelude.aOfI64 (_root_.Int64.ofInt 16777216) := by rw [_root_.AlienTypedPrelude.aOfI64, __xal_he0]
  have __xal_hb0 : _root_.AlienTypedPrelude.alienInFix61I64 (_root_.Int64.ofInt 16777216) := _root_.AlienTypedPrelude.alien_inFix61I64_ofInt _ (by unfold _root_.AlienPrelude.aFxHalf; omega) (by unfold _root_.AlienPrelude.aFxHalf; omega)
  all_goals try simp only [_root_.WhGuardBudgetProofs.wh_guard_wh_max_mem_budget, wh_guard_wh_max_mem_budget, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.alien_aBool_or_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_false, _root_.AlienTypedPrelude.aBool_true, _root_.AlienTypedPrelude.aOfBool_false, _root_.AlienTypedPrelude.aOfBool_true, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r]
  all_goals try simp only [_root_.AlienTypedPrelude.alien_i64_ofInt_ite]
  all_goals try simp only [_root_.WhGuardBudgetProofs.wh_guard_wh_max_mem_budget, wh_guard_wh_max_mem_budget, __xal_hl0, __xal_he0, __xal_hb0, _root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aOfBool_or_let, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aNot_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aGuard, _root_.AlienPrelude.aNot, _root_.AlienPrelude.aTruth_aBool, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.AlienTypedPrelude.aOfBool, _root_.AlienTypedPrelude.alien_aBool_or_ite, _root_.AlienTypedPrelude.aBool_ite]
  all_goals try simp only [_root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.alien_i64_ofInt_self]
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)
  all_goals repeat (first | (split <;> try simp_all only [_root_.Bool.or_self, _root_.Bool.and_self, _root_.AlienTypedPrelude.aFxAdd_aOfI64, _root_.AlienTypedPrelude.aFxSub_aOfI64, _root_.AlienTypedPrelude.aFxMul_aOfI64, _root_.AlienTypedPrelude.aFxAnd_aOfI64, _root_.AlienTypedPrelude.aFxOr_aOfI64, _root_.AlienTypedPrelude.aFxXor_aOfI64, _root_.AlienTypedPrelude.aFxShl_aOfI64, _root_.AlienTypedPrelude.aFxShr_aOfI64, _root_.AlienTypedPrelude.aFxShlLit_aOfI64, _root_.AlienTypedPrelude.aFxShrLit_aOfI64, _root_.AlienTypedPrelude.aFx61Shl_eq_lit, _root_.AlienTypedPrelude.aFx61Shr_eq_lit, __xal_hl0, __xal_he0, __xal_hb0, _root_.AlienTypedPrelude.aIn61_aOfI64, _root_.AlienTypedPrelude.aRet61_aOfI64, _root_.AlienTypedPrelude.aRet61_ite, _root_.AlienTypedPrelude.aU64OfInt_aOfU64, _root_.AlienTypedPrelude.aOfI64_ite_push, _root_.AlienTypedPrelude.aOfInt_ite, _root_.AlienTypedPrelude.aOfBool_ite, _root_.AlienTypedPrelude.aBool_ite, _root_.AlienTypedPrelude.aBool_and_ite_r, _root_.AlienTypedPrelude.aBool_or_ite_r, _root_.AlienTypedPrelude.alien_i64_ofInt_self, _root_.AlienTypedPrelude.alien_i64_ofInt_ite, _root_.AlienTypedPrelude.aTruth_aOfBool, _root_.AlienTypedPrelude.aBool_and_aval, _root_.AlienTypedPrelude.aBool_or_aval, _root_.AlienTypedPrelude.aOfBool_and_ite, _root_.AlienTypedPrelude.aOfBool_or_ite, _root_.AlienTypedPrelude.aFxEq_aOfI64, _root_.AlienTypedPrelude.aFxLt_aOfI64, _root_.AlienTypedPrelude.aFxLe_aOfI64, _root_.AlienTypedPrelude.aFxGt_aOfI64, _root_.AlienTypedPrelude.aFxGe_aOfI64, _root_.AlienTypedPrelude.aFx61OfInt_inFix61, _root_.AlienTypedPrelude.aFx61Add_inFix61, _root_.AlienTypedPrelude.aFx61Sub_inFix61, _root_.AlienTypedPrelude.aFx61Mul_inFix61, _root_.AlienTypedPrelude.aFx61And_inFix61, _root_.AlienTypedPrelude.aFx61Or_inFix61, _root_.AlienTypedPrelude.aFx61Xor_inFix61, _root_.AlienTypedPrelude.aFx61Shl_inFix61, _root_.AlienTypedPrelude.aFx61Shr_inFix61, _root_.AlienTypedPrelude.aFx61ShlLit_inFix61, _root_.AlienTypedPrelude.aFx61ShrLit_inFix61, _root_.AlienTypedPrelude.aFx61_ite_inFix61, _root_.AlienTypedPrelude.alienInFix61I64_ite, _root_.AlienPrelude.aTruth_aBool, _root_.AlienPrelude.aIsInt, _root_.ite_true, _root_.ite_false, _root_.ite_self, _root_.Bool.false_eq_true, _root_.Bool.true_eq_false, _root_.Bool.true_and, _root_.Bool.false_and, _root_.Bool.and_true, _root_.Bool.and_false, _root_.Bool.true_or, _root_.Bool.false_or, _root_.Bool.or_true, _root_.Bool.or_false]) | rfl | omega)

def wh_guard_wh_budget_ok_p (__xal_var_used : _root_.Int64) (__xal_var_rows : _root_.Int64) (__xal_var_unit : _root_.Int64) : _root_.Bool :=
  (((_root_.AlienTypedPrelude.aFx61Le (__xal_var_used) (_root_.WhGuardBudgetProofs.AlienNative.wh_guard_wh_max_mem_budget))) && ((((_root_.AlienTypedPrelude.aFx61Le (__xal_var_rows) ((_root_.Int64.ofInt ((0 : _root_.Int)))))) || ((_root_.AlienTypedPrelude.aFx61Le (__xal_var_unit) ((_root_.AlienTypedPrelude.aFx61Div ((_root_.AlienTypedPrelude.aFx61Sub (_root_.WhGuardBudgetProofs.AlienNative.wh_guard_wh_max_mem_budget) (__xal_var_used))) (__xal_var_rows))))))))

-- [unbridged: manual conditional AVal bridge required; reason: wh_guard_wh_budget_ok_p outside total auto-bridge fragment]

-- [alien-lean --typed] omitted WhGuardBudgetProofs.AlienNative.wh_guard_append_list_rev: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted WhGuardBudgetProofs.AlienNative.wh_guard_count_sexp_nodes_wl: unclassified or unsupported recursive def
-- [alien-lean --typed] omitted WhGuardBudgetProofs.AlienNative.wh_guard_checked_node_count: unsupported parameter or return type
end AlienNative

end WhGuardBudgetProofs
-- END EXTRACTED APP_BIND

namespace WhGuardBudgetProofs

open AlienPrelude AlienTypedPrelude

/-! ## The query tree the traversal walks, and its size -/

mutual
/-- Number of nodes in a query: every atom, literal and list counts once. -/
def nodes : DwAqlAqlsexp -> Nat
  | .dw_aql_slist items => 1 + nodesAll items
  | .dw_aql_satom _ => 1
  | .dw_aql_sstr _ => 1
  | .dw_aql_sint _ => 1
  | .dw_aql_sflt _ => 1
/-- Total number of nodes in a list of queries. -/
def nodesAll : List DwAqlAqlsexp -> Nat
  | [] => 0
  | x :: xs => nodes x + nodesAll xs
end

mutual
/-- Runtime representation of a query: a tagged pair per node. -/
def enc : DwAqlAqlsexp -> AVal
  | .dw_aql_slist items => AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", aList (encAll items)]
  | .dw_aql_satom s => AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/satom", AVal.str s]
  | .dw_aql_sstr s => AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/sstr", AVal.str s]
  | .dw_aql_sint v => AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/sint", AVal.int v]
  | .dw_aql_sflt v => AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/sflt", AVal.float v.toBits]
/-- Runtime representation of the elements of a query list. -/
def encAll : List DwAqlAqlsexp -> List AVal
  | [] => []
  | x :: xs => enc x :: encAll xs
end

/-- The accepting result: `(Ok n)`. -/
def okCount (n : Nat) : AVal := AVal.vec [AVal.err "__data_13:result/result:result/ok", AVal.int (Int.ofNat n)]

/-- True for an `(Err message)` result, whatever its message. -/
def isErrResult : AVal -> Bool
  | AVal.vec [AVal.err t, AVal.str _] => t == "__data_13:result/result:result/err"
  | _ => false

-- BEGIN SUPPORT
/-! ## Support: the traversal, for any cap -/

private theorem encAll_append (xs ys : List DwAqlAqlsexp) : encAll (xs ++ ys) = encAll xs ++ encAll ys := by
  induction xs with
  | nil => simp [encAll]
  | cons x xs ih => simp [encAll, ih]

private theorem nodesAll_append (xs ys : List DwAqlAqlsexp) : nodesAll (xs ++ ys) = nodesAll xs + nodesAll ys := by
  induction xs with
  | nil => simp [nodesAll]
  | cons x xs ih => simp only [List.cons_append, nodesAll, ih]; omega

private theorem nodes_pos (x : DwAqlAqlsexp) : 1 <= nodes x := by
  cases x <;> simp only [nodes] <;> omega

private theorem length_le_nodesAll (xs : List DwAqlAqlsexp) : xs.length <= nodesAll xs := by
  induction xs with
  | nil => simp [nodesAll]
  | cons x xs ih => have := nodes_pos x; simp only [List.length_cons, nodesAll]; omega

private theorem encAll_length (xs : List DwAqlAqlsexp) : (encAll xs).length = xs.length := by
  induction xs with
  | nil => simp [encAll]
  | cons x xs ih => simp [encAll, ih]

private theorem encAll_reverse (xs : List DwAqlAqlsexp) : encAll xs.reverse = (encAll xs).reverse := by
  induction xs with
  | nil => simp [encAll]
  | cons x xs ih => simp [encAll, encAll_append, ih]

private theorem nodesAll_reverse (xs : List DwAqlAqlsexp) : nodesAll xs.reverse = nodesAll xs := by
  induction xs with
  | nil => simp [nodesAll]
  | cons x xs ih => simp only [List.reverse_cons, nodesAll_append, nodesAll, ih]; omega

private theorem isList_aList (xs : List AVal) : aIsList (aList xs) = true := by cases xs <;> rfl

variable [AValModel]

/-- The extracted push keeps every element: reversed new items in front of the rest of the worklist. -/
private theorem append_rev_spec (fuel : Nat) : forall xs ys : List AVal, xs.length < fuel ->
    wh_guard_append_list_rev fuel (aList xs) (aList ys) = aList (xs.reverse ++ ys) := by
  induction fuel with
  | zero => intro xs ys h; omega
  | succ fuel ih =>
    intro xs ys h
    unfold wh_guard_append_list_rev
    simp only [isList_aList, aGuardTy, ite_true]
    cases xs with
    | nil => simp only [aList, aNull, aTruth, aTrue, ite_true, List.reverse_nil, List.nil_append, isList_aList]
    | cons x xs =>
      have hl : xs.length < fuel := by simp only [List.length_cons] at h; omega
      have hc : aCons (aCar (aList (x :: xs))) (aList ys) = aList (x :: ys) := rfl
      have hd : aCdr (aList (x :: xs)) = aList xs := rfl
      have hn : aTruth (aNull (aList (x :: xs))) = false := rfl
      rw [hn, hc, hd, ih xs (x :: ys) hl]
      simp only [Bool.false_eq_true, ite_false, isList_aList, ite_true, List.reverse_cons, List.append_assoc,
        List.cons_append, List.nil_append]

/-- A result of either constructor passes the extracted return guard. -/
private theorem result_guard (r : AVal) (h : isErrResult r = true \/ Exists fun n => r = okCount n) :
    aGuardTy (aIsDataTag "__data_13:result/result:result/ok" r || aIsDataTag "__data_13:result/result:result/err" r)
      r r = r := by
  cases h with
  | inl h =>
    unfold isErrResult at h
    split at h
    . rename_i t m
      have ht := eq_of_beq h
      subst ht; rfl
    . cases h
  | inr h => cases h with | intro n hn => subst hn; rfl

/-- What the traversal returns for `total` nodes under `cap`. -/
private def Verdict (r : AVal) (total cap : Nat) : Prop :=
  (total <= cap -> r = okCount total) /\ (cap < total -> isErrResult r = true)

private theorem verdict_guard {r : AVal} {total cap : Nat} (h : Verdict r total cap) :
    aGuardTy (aIsDataTag "__data_13:result/result:result/ok" r || aIsDataTag "__data_13:result/result:result/err" r)
      r r = r := by
  apply result_guard
  by_cases hle : total <= cap
  . exact Or.inr (Exists.intro total (h.1 hle))
  . exact Or.inl (h.2 (by omega))

/-- The extracted return guard keeps a verdict. -/
private theorem guard_keeps {r : AVal} {total cap : Nat} (h : Verdict r total cap) :
    Verdict (aGuardTy (aIsDataTag "__data_13:result/result:result/ok" r ||
      aIsDataTag "__data_13:result/result:result/err" r) r r) total cap := by
  rw [verdict_guard h]; exact h

omit [AValModel] in
/-- An error result is the verdict above the cap. -/
private theorem err_verdict (m : List UInt8) {total cap : Nat} (h : cap < total) :
    Verdict (AVal.vec [AVal.err "__data_13:result/result:result/err", AVal.str m]) total cap :=
  And.intro (fun hle => absurd hle (by omega)) (fun _ => rfl)

omit [AValModel] in
private theorem fix_nat {n : Nat} (h : n < 1152921504606846976) : alienInFix61 (Int.ofNat n) := by
  unfold alienInFix61 aFxHalf; simp only [Int.ofNat_eq_natCast]; omega

omit [AValModel] in
/-- One node more on the running count. -/
private theorem count_succ {n : Nat} (h : n + 1 < 1152921504606846976) :
    aFxAdd (AVal.int (Int.ofNat n)) (AVal.int 1) = AVal.int (Int.ofNat (n + 1)) := by
  have h0 := fix_nat (n := n) (by omega)
  have h1 : alienInFix61 (1 : Int) := fix_nat (n := 1) (by omega)
  have h2 : alienInFix61 (Int.ofNat n + 1) := fix_nat h
  simp only [aFxAdd, alien_isFix_of_bounds h0, alien_isFix_of_bounds h1, Bool.and_self, ite_true, aFxAddInt,
    alien_fxWrap_of_bounds h0, alien_fxWrap_of_bounds h1, alien_fxWrap_of_bounds h2]
  rfl

/-- With fuel above the remaining nodes, the traversal accepts exactly when the total stays within the cap. -/
private theorem count_spec (cap : Nat) (hcap : cap < 1152921504606846974) (fuel : Nat) :
    forall (wl : List DwAqlAqlsexp) (cnt : Nat), nodesAll wl < fuel -> cnt <= cap + 1 ->
      Verdict (wh_guard_count_sexp_nodes_wl fuel (aList (encAll wl)) (AVal.int (Int.ofNat cnt))
        (AVal.int (Int.ofNat cap))) (cnt + nodesAll wl) cap := by
  induction fuel with
  | zero => intro wl cnt h; omega
  | succ fuel ih =>
    intro wl cnt hf hc
    have f1 := fix_nat (n := cnt) (by omega)
    have f2 := fix_nat (n := cap) (by omega)
    have hgt : aTruth (aFxGt (AVal.int (Int.ofNat cnt)) (AVal.int (Int.ofNat cap))) = decide (cap < cnt) := by
      simp only [aFxGt, alien_isFix_of_bounds f1, alien_isFix_of_bounds f2, Bool.and_self, ite_true, aTruth_aBool]
      apply Bool.eq_iff_iff.mpr; simp only [decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
    unfold wh_guard_count_sexp_nodes_wl
    simp only [isList_aList, alien_in61_of_bounds f1, alien_in61_of_bounds f2, alien_aGuard_true, hgt,
      decide_eq_true_eq]
    rw [alien_aGuardTy_true]
    by_cases hover : cap < cnt
    case pos =>
      simp only [hover, ite_true]
      exact guard_keeps (err_verdict _ (by omega))
    case neg =>
      simp only [hover, ite_false]
      cases wl with
      | nil =>
        have v : Verdict (okCount cnt) (cnt + nodesAll []) cap :=
          And.intro (fun _ => by simp only [nodesAll, Nat.add_zero]) (fun h => by simp only [nodesAll] at h; omega)
        have hn : aTruth (aNull (aList (encAll []))) = true := rfl
        simp only [hn, ite_true]
        exact guard_keeps v
      | cons x rest =>
        have hn : aTruth (aNull (aList (encAll (x :: rest)))) = false := rfl
        have hcar : aCar (aList (encAll (x :: rest))) = enc x := rfl
        have hcdr : aCdr (aList (encAll (x :: rest))) = aList (encAll rest) := rfl
        simp only [hn, hcar, hcdr, Bool.false_eq_true, ite_false]
        rw [count_succ (by omega)]
        have hx := nodes_pos x
        simp only [nodesAll] at hf
        have leaf : nodes x = 1 -> Verdict (wh_guard_count_sexp_nodes_wl fuel (aList (encAll rest))
            (AVal.int (Int.ofNat (cnt + 1))) (AVal.int (Int.ofNat cap))) (cnt + nodesAll (x :: rest)) cap := by
          intro h1
          have := ih rest (cnt + 1) (by omega) (by omega)
          simp only [nodesAll, h1]
          rw [show cnt + (1 + nodesAll rest) = cnt + 1 + nodesAll rest by omega]; exact this
        cases x with
        | dw_aql_slist items =>
          have hl := length_le_nodesAll items
          simp only [nodes] at hf
          have hpush : wh_guard_append_list_rev fuel (aList (encAll items)) (aList (encAll rest)) =
              aList (encAll (items.reverse ++ rest)) := by
            rw [append_rev_spec fuel (encAll items) (encAll rest) (by rw [encAll_length]; omega), encAll_append,
              encAll_reverse]
          have hsum : nodesAll (items.reverse ++ rest) = nodesAll items + nodesAll rest := by
            rw [nodesAll_append, nodesAll_reverse]
          have hstep := ih (items.reverse ++ rest) (cnt + 1) (by omega) (by omega)
          rw [hsum, <- hpush] at hstep
          simp only [nodesAll, nodes]
          rw [show cnt + (1 + nodesAll items + nodesAll rest) = cnt + 1 + (nodesAll items + nodesAll rest) by omega]
          have hpat : forall (l u : AVal), aTruth (aPatTake (aPatAnd (aPatAnd
              (some (aTruth (aVecP (AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", l]))))
              (some (decide (aVecLen (AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", l]) = AVal.int 2))))
              (aPatDataTag (AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", l])
                "__data_14:dw.aql/aqlsexp:dw.aql/slist")) u) = true := by intro l u; rfl
          have henc : enc (.dw_aql_slist items) =
              AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", aList (encAll items)] := by simp only [enc]
          have href : aVecRef (AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", aList (encAll items)])
              (AVal.int 1) = aList (encAll items) := by cases encAll items <;> rfl
          have herr : aIsErr (AVal.vec [AVal.err "__data_14:dw.aql/aqlsexp:dw.aql/slist", aList (encAll items)]) =
              false := rfl
          rw [henc, hpat, href, herr]
          exact guard_keeps hstep
        | dw_aql_satom s => exact guard_keeps (leaf rfl)
        | dw_aql_sstr s => exact guard_keeps (leaf rfl)
        | dw_aql_sint v => exact guard_keeps (leaf rfl)
        | dw_aql_sflt v => exact guard_keeps (leaf rfl)

/-- One extracted node-count call, reduced to the traversal under the extracted cap. -/
private theorem checked_spec (q : DwAqlAqlsexp) (fuel cap : Nat) (hf : nodes q < fuel)
    (hcap : cap < 1152921504606846974) (hc : wh_guard_wh_max_aql_nodes = AVal.int (Int.ofNat cap)) :
    Verdict (wh_guard_checked_node_count fuel (enc q)) (nodes q) cap := by
  have h := count_spec cap hcap fuel [q] 0 (by simp only [nodesAll]; omega) (by omega)
  have hs : 0 + nodesAll [q] = nodes q := by simp only [nodesAll]; omega
  have hl : aList (encAll [q]) = aList [enc q] := by simp only [encAll]
  rw [hs, hl] at h
  unfold wh_guard_checked_node_count
  rw [hc]
  cases q with
  | dw_aql_slist items => simp only [enc] at h |-; exact guard_keeps h
  | dw_aql_satom s => simp only [enc] at h |-; exact guard_keeps h
  | dw_aql_sstr s => simp only [enc] at h |-; exact guard_keeps h
  | dw_aql_sint v => simp only [enc] at h |-; exact guard_keeps h
  | dw_aql_sflt v => simp only [enc] at h |-; exact guard_keeps h

omit [AValModel] in
/-- The subtract-and-divide test agrees with the unbounded total for any cap below 2^60. -/
private theorem budget_core (used rows unit cap : Int64) (hcap : 0 <= cap.toInt /\ cap.toInt < 1152921504606846976)
    (hu : 0 <= used.toInt) (hr : 0 <= rows.toInt) (hn : 0 <= unit.toInt) :
    (aFx61Le used cap && (aFx61Le rows (Int64.ofInt 0) || aFx61Le unit (aFx61Div (aFx61Sub cap used) rows))) =
      decide (used.toInt + rows.toInt * unit.toInt <= cap.toInt) := by
  have l0 : (Int64.ofInt 0).toInt = 0 := alien_i64_ofInt_toInt (by omega) (by omega)
  have hp : 0 <= rows.toInt * unit.toInt := Int.mul_nonneg hr hn
  apply Bool.eq_iff_iff.mpr
  simp only [aFx61Le, l0, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
  by_cases hle : used.toInt <= cap.toInt
  case neg => constructor <;> (intro h; omega)
  by_cases hz : rows.toInt = 0
  case pos => simp only [hz, Int.zero_mul]; omega
  have hsub : (aFx61Sub cap used).toInt = cap.toInt - used.toInt := by
    unfold aFx61Sub aFxSubInt
    have hw : forall n : Int, 0 <= n /\ n < 1152921504606846976 -> aFxWrap n = n :=
      fun n h => alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)
    rw [aFx61OfInt_toInt, hw cap.toInt hcap, hw used.toInt (by omega), hw (cap.toInt - used.toInt) (by omega),
      hw (cap.toInt - used.toInt) (by omega)]
  have hpos : 0 < rows.toInt := by omega
  have hdiv : (aFx61Div (aFx61Sub cap used) rows).toInt = (cap.toInt - used.toInt) / rows.toInt := by
    have hd := alien_fdiv_nonneg (a := cap.toInt - used.toInt) (b := rows.toInt) (by omega) hpos
    unfold aFx61Div
    rw [aFx61OfInt_toInt, hsub, hd.1]
    exact alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)
  rw [hdiv, Int.le_ediv_iff_mul_le hpos, Int.mul_comm unit.toInt]
  omega

-- BEGIN CLAIMS
/-! ## Claims over the shipped `checked-node-count` and `wh-budget-ok-p` -/

/-- A query with more than 512 nodes is refused with an error. -/
theorem query_above_512_nodes_rejected (q : DwAqlAqlsexp) (fuel : Nat) (hf : nodes q < fuel) (h : 512 < nodes q) :
    isErrResult (wh_guard_checked_node_count fuel (enc q)) = true := by
  have hc : wh_guard_wh_max_aql_nodes = AVal.int (Int.ofNat 512) := rfl
  exact (checked_spec q fuel 512 hf (by omega) hc).2 h

/-- A query with at most 512 nodes is accepted with its exact node count. -/
theorem query_within_512_nodes_counted (q : DwAqlAqlsexp) (fuel : Nat) (hf : nodes q < fuel) (h : nodes q <= 512) :
    wh_guard_checked_node_count fuel (enc q) = okCount (nodes q) := by
  have hc : wh_guard_wh_max_aql_nodes = AVal.int (Int.ofNat 512) := rfl
  exact (checked_spec q fuel 512 hf (by omega) hc).1 h

omit [AValModel] in
/-- The budget test never admits a total above 16 MiB. The total is the unbounded integer, so an estimate whose sum or
    product would wrap in 61 bits is refused too. -/
theorem budget_never_exceeds_cap (used rows unit : Int64) (hu : 0 <= used.toInt) (hr : 0 <= rows.toInt)
    (hn : 0 <= unit.toInt) (hok : AlienNative.wh_guard_wh_budget_ok_p used rows unit = true) :
    used.toInt + rows.toInt * unit.toInt <= 16777216 := by
  have hcap : AlienNative.wh_guard_wh_max_mem_budget.toInt = 16777216 := by decide
  unfold AlienNative.wh_guard_wh_budget_ok_p at hok
  rw [budget_core used rows unit _ (by omega) hu hr hn, hcap] at hok
  exact of_decide_eq_true hok

omit [AValModel] in
/-- The budget test is exact: it admits every estimate whose total is within 16 MiB. -/
theorem budget_accept_exact (used rows unit : Int64) (hu : 0 <= used.toInt) (hr : 0 <= rows.toInt)
    (hn : 0 <= unit.toInt) :
    AlienNative.wh_guard_wh_budget_ok_p used rows unit =
      decide (used.toInt + rows.toInt * unit.toInt <= 16777216) := by
  have hcap : AlienNative.wh_guard_wh_max_mem_budget.toInt = 16777216 := by decide
  unfold AlienNative.wh_guard_wh_budget_ok_p
  rw [budget_core used rows unit _ (by omega) hu hr hn, hcap]

/-! ## Representation bridge

The link to the runtime value model that the extractor leaves open for `wh-budget-ok-p`. It holds for whatever the
source says, so no production fault can break it. It is private and not counted as a claim. -/

private theorem budget_bridge (used rows unit : Int64) (h1 : alienInFix61I64 used) (h2 : alienInFix61I64 rows)
    (h3 : alienInFix61I64 unit) :
    wh_guard_wh_budget_ok_p (aOfI64 used) (aOfI64 rows) (aOfI64 unit) =
      aOfBool (AlienNative.wh_guard_wh_budget_ok_p used rows unit) := by
  have l0 : (Int64.ofInt 0).toInt = 0 := alien_i64_ofInt_toInt (by omega) (by omega)
  have z : AVal.int 0 = aOfI64 (Int64.ofInt 0) := by rw [aOfI64, l0]
  have f0 : alienInFix61I64 (Int64.ofInt 0) :=
    alien_inFix61I64_ofInt _ (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  have fc : alienInFix61I64 AlienNative.wh_guard_wh_max_mem_budget :=
    alien_inFix61I64_ofInt _ (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  simp only [wh_guard_wh_budget_ok_p, AlienNative.wh_guard_wh_budget_ok_p,
    AlienNative.wh_guard_wh_max_mem_budget_aval_bridge, z, aIn61_aOfI64 h1, aIn61_aOfI64 h2, aIn61_aOfI64 h3, aGuard,
    reduceIte, aFxLe_aOfI64 _ _ h1 fc, aFxLe_aOfI64 _ _ h2 f0, aTruth_aOfBool, aFxSub_aOfI64 _ _ fc h1]
  cases hu : aFx61Le used AlienNative.wh_guard_wh_max_mem_budget
  case false => rfl
  cases hr : aFx61Le rows (Int64.ofInt 0)
  case true => rfl
  case false =>
    have nz : rows.toInt = 0 -> False := by
      intro e; unfold aFx61Le at hr; rw [e, l0] at hr; exact absurd hr (by decide)
    simp only [Bool.false_eq_true, reduceIte, Bool.true_and, Bool.false_or,
      aFxDiv_aOfI64 _ _ (aFx61Sub_inFix61 _ _) h2 nz, aFxLe_aOfI64 _ _ h3 (aFx61Div_inFix61 _ _)]

end WhGuardBudgetProofs
