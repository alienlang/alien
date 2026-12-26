-- @alien-proof: proof-of-unshipped
-- This file does not detect regressions in shipped .aln code.
-- The extracted source is bench/verify/verif_targets.aln, a benchmark workload.
-- Universal Lean 4 kernel proofs directly over mechanically extracted pure Alien defs
-- Verified with Lean 4 Init only: zero Mathlib, zero custom axioms, zero sorryAx.
import alien_extracted

open AlienPrelude AlienExtracted

namespace AlienProofs

variable [AValModel]

-- AST constructors matching bench/verify/verif_targets.aln
abbrev eConst (n : Int) : AVal := aList [.sym "const", .int n]
abbrev eVar   (s : String) : AVal := aList [.sym "var", .sym s]
abbrev eAdd   (a b : AVal) : AVal := aList [.sym "add", a, b]
abbrev eSub   (a b : AVal) : AVal := aList [.sym "sub", a, b]
abbrev eMul   (a b : AVal) : AVal := aList [.sym "mul", a, b]

-- Theorem 1: opt-factor soundness for ALL exact integers a, b, c, ALL envs, ALL fuel
-- Zero overflow preconditions required because Alien integer arithmetic is exact.
theorem opt_factor_sound (a b c : Int) (env : AVal) (fuel : Nat) :
    eval_arith (fuel + 3)
      (opt_factor (eAdd (eMul (eConst a) (eConst b)) (eMul (eConst a) (eConst c)))) env
    = eval_arith (fuel + 3)
      (eAdd (eMul (eConst a) (eConst b)) (eMul (eConst a) (eConst c))) env := by
  simp [opt_factor, eval_arith, Int.mul_add]

-- Theorem 2: opt-cancel soundness for ALL exact integers x, y, ALL envs, ALL fuel
theorem opt_cancel_sound (x y : Int) (env : AVal) (fuel : Nat) :
    eval_arith (fuel + 3)
      (opt_cancel (eSub (eAdd (eConst x) (eConst y)) (eConst y))) env
    = eval_arith (fuel + 3)
      (eSub (eAdd (eConst x) (eConst y)) (eConst y)) env := by
  simp [opt_cancel, eval_arith]

-- The environment accepts every symbol name.
theorem env_get_put_same (env v : AVal) (s : String) :
    env_get (env_put env (.sym s) v) (.sym s) = v := by
  cases env <;> simp [env_get, env_put]

theorem env_get_put_other (env v : AVal) (s t : String) (h : s ≠ t) :
    env_get (env_put env (.sym s) v) (.sym t) = env_get env (.sym t) := by
  have ht : t ≠ s := Ne.symm h
  have hd : aKeysDisjoint (.sym s) (.sym t) := by
    constructor
    · simp [ht]
    · intro key
      cases key <;> simp_all [aKeyEq] <;> grind
  cases env <;> simp [env_get, env_put, hd, ht]

-- Theorem 5: static purity auditor rejects any (defvar name expr) AST
theorem pure_audit_rejects_defvar (fuel : Nat) (name expr : AVal) :
    aTruth (pure_audit_expr (fuel + 1) (aList [.sym "defvar", name, expr])) = false := by
  simp [pure_audit_expr]

-- Theorem 6: static purity auditor rejects any (setq name expr) AST
theorem pure_audit_rejects_setq (fuel : Nat) (name expr : AVal) :
    aTruth (pure_audit_expr (fuel + 1) (aList [.sym "setq", name, expr])) = false := by
  simp [pure_audit_expr]

-- Theorem 7: tail-recursive list reversal accumulator matches mathematical List.reverse ++ acc
theorem list_rev_acc_spec (xs acc : List AVal) (extra : Nat) :
    list_rev_acc (xs.length + 1 + extra) (aList xs) (aList acc)
    = aList (xs.reverse ++ acc) := by
  induction xs generalizing acc with
  | nil =>
    have h0 : (([] : List AVal).length + 1 + extra) = extra + 1 := by simp; omega
    rw [h0]
    simp [list_rev_acc]
  | cons h t ih =>
    have hstep : (h :: t).length + 1 + extra = (t.length + 1 + extra) + 1 := by
      simp; omega
    rw [hstep]
    simp only [aList, list_rev_acc, aNull, aTruth, aCdr, aCar, aCons, Bool.false_eq_true, ↓reduceIte]
    have hih := ih (h :: acc)
    simp only [aList] at hih
    rw [hih]
    simp [List.reverse_cons, List.append_assoc]

-- Bonus corollary: list reversal is involutive for all finite lists
theorem list_rev_involutive (xs : List AVal) (extra : Nat) :
    list_rev (xs.length + 1 + extra) (list_rev (xs.length + 1 + extra) (aList xs))
    = aList xs := by
  simp only [list_rev]
  have h1 := list_rev_acc_spec xs [] extra
  simp only [aList, List.append_nil] at h1
  rw [h1]
  have hlen : xs.reverse.length = xs.length := List.length_reverse
  rw [← hlen]
  have h2 := list_rev_acc_spec xs.reverse [] extra
  simp only [aList, List.append_nil, List.reverse_reverse] at h2
  exact h2

-- Certify axiom footprint for every theorem (must contain zero sorryAx and zero custom axioms)
#print axioms opt_factor_sound
#print axioms opt_cancel_sound
#print axioms env_get_put_same
#print axioms env_get_put_other
#print axioms pure_audit_rejects_defvar
#print axioms pure_audit_rejects_setq
#print axioms list_rev_acc_spec
#print axioms list_rev_involutive

end AlienProofs
