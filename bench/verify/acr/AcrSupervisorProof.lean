-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Restart-intensity rules of the static supervisor, proved over code extracted from `lib/acr_supervisor.aln`.

   Shipped callers: `sup-prune-ts` and `sup-give-up-p` decide in `sup-loop` whether an abnormal child exit is
   followed by a restart or ends the supervisor. `sup-window-ns` sets the window in `sup-entry`.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Not covered:
   - Actor scheduling, exit-signal delivery, links, monitors and the order in which children stop and start.
   - The effectful loop: that every abnormal exit is recorded once, and that a give-up verdict kills every
     child. `tests/acr/lifecycle/t12_links_supervisor.aln` tests that.
   - The clock. The theorems assume timestamps that do not run backwards and fit in 60 bits.
   - The dynamic supervisor in `lib/acr_otp.aln`. `dsup-prune-ts` and `dsup-loop` prune, count and scale the window with
     code of their own. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrSupervisorExtracted

namespace AcrSupervisorProof

open AlienPrelude AlienTypedPrelude AcrSupervisorExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

/-- Restart times as the runtime list the extracted function takes. -/
abbrev times (ts : List Int64) : AVal := aOfList aOfI64 ts

/-- A clock reading in nanoseconds: non-negative and a fixnum. -/
abbrev Clock (t : Int64) : Prop := 0 <= t.toInt /\ t.toInt < 1152921504606846976

/-- True for a restart whose age at `now` is within the window. -/
def recentP (now w t : Int64) : Bool := decide (now.toInt - t.toInt <= w.toInt)

private theorem fixC {t : Int64} (h : Clock t) : alienInFix61I64 t := by
  unfold alienInFix61I64 alienInFix61 aFxHalf; omega

variable [AValModel]

private theorem isList (ts : List Int64) : aIsList (times ts) = true := by cases ts <;> rfl

private theorem rev_acc (pre tail : List Int64) :
    aRevAcc (times pre) (times tail) = times (pre.reverse ++ tail) := by
  induction pre generalizing tail with
  | nil => rfl
  | cons x xs ih =>
    have e : aRevAcc (times (x :: xs)) (times tail) = aRevAcc (times xs) (times (x :: tail)) := rfl
    rw [e, ih]; simp only [List.reverse_cons, List.append_assoc, List.singleton_append]

private theorem prune_go (ts acc : List Int64) (now w : Int64) (fuel : Nat) (hn : Clock now) (hw : Clock w)
    (ht : forall t, List.Mem t ts -> Clock t) (hf : ts.length < fuel) :
    sup_prune_ts fuel (times ts) (aOfI64 now) (aOfI64 w) (times acc) =
      times (acc.reverse ++ ts.takeWhile (recentP now w)) := by
  have rv : aReverse (times acc) = times (acc.reverse ++ []) := rev_acc acc []
  induction ts generalizing acc fuel with
  | nil =>
    cases fuel with
    | zero => simp at hf
    | succ f =>
      simp only [sup_prune_ts, isList, aGuardTy, aGuard, aIn61_aOfI64 (fixC hn),
        aIn61_aOfI64 (fixC hw), aNull_aOfList_nil, aTruth_aOfBool, reduceIte, rv, List.takeWhile_nil]
  | cons x xs ih =>
    cases fuel with
    | zero => simp at hf
    | succ f =>
      have cx := ht x (List.Mem.head _)
      have e2 : aCons (aOfI64 x) (times acc) = times (x :: acc) := rfl
      have s := aFx61Sub_no_wrap now x (fixC hn) (fixC cx) (by unfold alienInFix61 aFxHalf; omega)
      have ih' := ih (x :: acc) f (fun t m => ht t (List.Mem.tail _ m)) (by simp only [List.length_cons] at hf; omega)
        (rev_acc (x :: acc) [])
      simp only [sup_prune_ts, isList, aGuardTy, aGuard, aIn61_aOfI64 (fixC hn),
        aIn61_aOfI64 (fixC hw), aNull_aOfList_cons, aTruth_aOfBool, reduceIte, Bool.false_eq_true, aCar_aOfList_cons,
        aCdr_aOfList_cons, aFxSub_aOfI64 _ _ (fixC hn) (fixC cx), aFxLe_aOfI64 _ _ (aFx61Sub_inFix61 _ _) (fixC hw),
        e2, ih', rv, aFx61Le, s, List.takeWhile_cons, recentP]
      split
      next h => simp only [isList, h, reduceIte, List.reverse_cons, List.append_assoc, List.singleton_append]
      next h => simp only [isList, h, Bool.false_eq_true, reduceIte]

/-- Pruning keeps the leading restarts that are inside the window and drops everything from the first
    expired one on. -/
theorem prune_exact (ts : List Int64) (now w : Int64) (fuel : Nat) (hn : Clock now) (hw : Clock w)
    (ht : forall t, List.Mem t ts -> Clock t) (hf : ts.length < fuel) :
    sup_prune_ts fuel (times ts) (aOfI64 now) (aOfI64 w) (times []) =
      times (ts.takeWhile (recentP now w)) := by
  rw [prune_go ts [] now w fuel hn hw ht hf]; rfl

private theorem take_eq_filter (ts : List Int64) (now w : Int64)
    (hs : ts.Pairwise fun a b => b.toInt <= a.toInt) :
    ts.takeWhile (recentP now w) = ts.filter (recentP now w) := by
  induction ts with
  | nil => rfl
  | cons x xs ih =>
    have h2 := List.pairwise_cons.mp hs
    rw [List.takeWhile_cons, List.filter_cons]
    cases h : recentP now w x
    case true => simp only [reduceIte, ih h2.2]
    case false =>
      simp only [Bool.false_eq_true, reduceIte]
      symm
      rw [List.filter_eq_nil_iff]
      intro t m
      have a := h2.1 t m
      simp only [recentP, decide_eq_false_iff_not, decide_eq_true_eq] at h |-
      omega

/-- With a history kept newest first, pruning loses no recent restart: it returns exactly those in the window. -/
theorem prune_keeps_every_recent (ts : List Int64) (now w : Int64) (fuel : Nat) (hn : Clock now) (hw : Clock w)
    (ht : forall t, List.Mem t ts -> Clock t) (hf : ts.length < fuel)
    (hs : ts.Pairwise fun a b => b.toInt <= a.toInt) :
    sup_prune_ts fuel (times ts) (aOfI64 now) (aOfI64 w) (times []) =
      times (ts.filter (recentP now w)) := by
  rw [prune_exact ts now w fuel hn hw ht hf, take_eq_filter ts now w hs]

/-- Restart intensity. Let `kept` be what pruning leaves, and count the crash at `now` as one more. The
    supervisor gives up exactly when the crashes inside the window outnumber the allowed restarts, so it
    never restarts more often than allowed and never gives up early. -/
theorem give_up_iff_too_many (ts kept : List Int64) (now w limit : Int64) (fuel : Nat) (hn : Clock now) (hw : Clock w)
    (ht : forall t, List.Mem t ts -> Clock t) (hf : ts.length < fuel) (hl : ts.length < 1152921504606846975)
    (hs : ts.Pairwise fun a b => b.toInt <= a.toInt)
    (hk : sup_prune_ts fuel (times ts) (aOfI64 now) (aOfI64 w) (times []) = times kept) :
    AlienNative.sup_give_up_p (Int64.ofInt (kept.length + 1)) limit = true <->
      limit.toInt < (ts.countP (recentP now w) : Int) + 1 := by
  rw [prune_keeps_every_recent ts now w fuel hn hw ht hf hs] at hk
  have e := aOfList_injective aOfI64_injective hk
  have c : kept.length = ts.countP (recentP now w) := by rw [<- e, List.countP_eq_length_filter]
  have b : ts.countP (recentP now w) <= ts.length := List.countP_le_length
  have v : (Int64.ofInt (kept.length + 1)).toInt = kept.length + 1 := alien_i64_ofInt_toInt (by omega) (by omega)
  simp only [AlienNative.sup_give_up_p, aFx61Gt, v, decide_eq_true_eq]
  omega

/-- The window is the configured number of seconds in nanoseconds, held to between one second and 10^9
    seconds, and never wraps. -/
theorem window_exact (s : Int64) :
    (AlienNative.sup_window_ns s).toInt = max 1 (min 1000000000 s.toInt) * 1000000000 := by
  have l18 : (Int64.ofInt 1000000000000000000).toInt = 1000000000000000000 :=
    alien_i64_ofInt_toInt (by omega) (by omega)
  have l1 : (Int64.ofInt 1).toInt = 1 := alien_i64_ofInt_toInt (by omega) (by omega)
  have lg : (Int64.ofInt 1000000000).toInt = 1000000000 := alien_i64_ofInt_toInt (by omega) (by omega)
  have w : forall n : Int, 0 <= n -> n < 1152921504606846976 -> aFxWrap n = n := fun n h1 h2 =>
    alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)
  have m : forall x : Int64, 1 <= x.toInt -> x.toInt <= 1000000000 ->
      (aFx61Mul x (Int64.ofInt 1000000000)).toInt = x.toInt * 1000000000 := by
    intro x h1 h2
    simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt, lg, w x.toInt (by omega) (by omega),
      w 1000000000 (by omega) (by omega), w (x.toInt * 1000000000) (by omega) (by omega)]
  simp only [AlienNative.sup_window_ns, aFx61Lt, aFx61Gt, l1, lg, decide_eq_true_eq]
  split
  next => rw [lg]; omega
  next =>
    split
    next => rw [l18]; omega
    next => rw [Int64.ofInt_toInt, m s (by omega) (by omega)]; omega

end AcrSupervisorProof
