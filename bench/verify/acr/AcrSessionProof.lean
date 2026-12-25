-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Protocol duality and credit batching of local sessions, proved over code extracted from
   `lib/acr_session.aln`.

   Shipped callers: `protocol-dual` is the public constructor of the peer's protocol graph, used by programs
   that build both endpoints from one description, among them `lib/web/proto.aln`. `credit-batch` sets the batch size
   in `bounded-chan-new`.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   Not covered:
   - Everything the actors do: message order, mailbox bounds, peer crashes, close and drain, and that a sent
     frame spends one credit. `tests/acr/lifecycle/t42_acr_sessions.aln` tests those.
   - `protocol-compatible-p` and `protocol-deadlock-free-p`. Their visited set is a map with integer keys,
     which `alien-lean` cannot extract.
   - The abstract progress theorems of the older model `SessionSafety.lean`. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrSessionExtracted

namespace AcrSessionProof

open AlienPrelude AlienTypedPrelude AcrSessionExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

/-- One node of a protocol graph: end, send, receive, offer or select, with edges as node indices. -/
inductive Step where
  | done
  | send (label : String) (next : Int64)
  | recv (label : String) (next : Int64)
  | offer (left right : Int64)
  | select (left right : Int64)

/-- The runtime value of a node. -/
def stepVal : Step -> AVal
  | .done => AVal.vec [AVal.err "__data_12:protocolstep:protocolend"]
  | .send l n => AVal.vec [AVal.err "__data_12:protocolstep:protocolsend", AVal.sym l, aOfI64 n]
  | .recv l n => AVal.vec [AVal.err "__data_12:protocolstep:protocolrecv", AVal.sym l, aOfI64 n]
  | .offer a b => AVal.vec [AVal.err "__data_12:protocolstep:protocoloffer", aOfI64 a, aOfI64 b]
  | .select a b => AVal.vec [AVal.err "__data_12:protocolstep:protocolselect", aOfI64 a, aOfI64 b]

/-- Every edge index of a node is a fixnum. -/
def stepFix : Step -> Prop
  | .done => True
  | .send _ n => alienInFix61I64 n
  | .recv _ n => alienInFix61I64 n
  | .offer a b => alienInFix61I64 a /\ alienInFix61I64 b
  | .select a b => alienInFix61I64 a /\ alienInFix61I64 b

/-- The peer's view of a node: send and receive swap, offer and select swap, labels and edges stay. -/
def peer : Step -> Step
  | .done => .done
  | .send l n => .recv l n
  | .recv l n => .send l n
  | .offer a b => .select a b
  | .select a b => .offer a b

variable [AValModel]

private theorem step_value (s : Step) (h : stepFix s) : dual_step (stepVal s) = stepVal (peer s) := by
  cases s with
  | done => rfl
  | send l n =>
    have e : aIn61 (AVal.int n.toInt) = true := aIn61_aOfI64 h
    simp [-aIn61, dual_step, stepVal, peer, aIsDataTagStr, aOfI64, e]
  | recv l n =>
    have e : aIn61 (AVal.int n.toInt) = true := aIn61_aOfI64 h
    simp [-aIn61, dual_step, stepVal, peer, aIsDataTagStr, aOfI64, e]
  | offer a b =>
    have e : aIn61 (AVal.int a.toInt) = true := aIn61_aOfI64 h.1
    have f : aIn61 (AVal.int b.toInt) = true := aIn61_aOfI64 h.2
    simp [-aIn61, dual_step, stepVal, peer, aIsDataTagStr, aOfI64, e, f]
  | select a b =>
    have e : aIn61 (AVal.int a.toInt) = true := aIn61_aOfI64 h.1
    have f : aIn61 (AVal.int b.toInt) = true := aIn61_aOfI64 h.2
    simp [-aIn61, dual_step, stepVal, peer, aIsDataTagStr, aOfI64, e, f]

private theorem step_shape (s : Step) : Exists fun t => Exists fun xs => stepVal s = AVal.vec (AVal.err t :: xs) := by
  cases s <;> exact Exists.intro _ (Exists.intro _ rfl)

/-- A graph of fewer than 2^59 nodes as the runtime vector. -/
abbrev graph (p : List Step) : AVal := AVal.vec (p.map stepVal)

private theorem at_node (p : List Step) (i : Nat) (h : i < p.length) :
    aAt (graph p) (AVal.int i) = stepVal p[i] := by
  have h0 : ((i : Int) < 0) = False := by simp
  have g : (p.map stepVal)[i]? = some (stepVal p[i]) := by
    rw [List.getElem?_map, List.getElem?_eq_getElem h]; rfl
  simp only [aAt, aVecRef, h0, reduceIte, Int.toNat_natCast, g]
  cases step_shape p[i] with
  | intro t h => cases h with | intro xs h => rw [h]

private theorem put_node (ys : List AVal) (i : Nat) (v : AVal) (h : i < ys.length) :
    aPut (AVal.vec ys) (AVal.int i) v = AVal.vec (ys.set i v) := by
  have h0 : ((i : Int) < 0) = False := by simp
  have h1 : decide ((i : Int) >= Int.ofNat ys.length) = false := by
    simp only [Int.ofNat_eq_natCast, decide_eq_false_iff_not]; omega
  simp only [aPut, aVecSet, h0, reduceIte, h1, decide_false, Bool.or_self, Bool.false_eq_true, Int.toNat_natCast]

private theorem isFix {n : Nat} (h : n < 1152921504606846976) : alienInFix61 (n : Int) := by
  unfold alienInFix61 aFxHalf; omega

private theorem set_prefix (p : List Step) (i : Nat) (h : i < p.length) :
    ((p.take i).map (fun s => stepVal (peer s)) ++ (p.drop i).map stepVal).set i (stepVal (peer p[i])) =
      (p.take (i + 1)).map (fun s => stepVal (peer s)) ++ (p.drop (i + 1)).map stepVal := by
  have l : ((p.take i).map (fun s => stepVal (peer s))).length = i := by
    rw [List.length_map, List.length_take]; omega
  rw [List.set_append_right _ _ (by omega), l, Nat.sub_self, List.drop_eq_getElem_cons h, List.map_cons,
    List.set_cons_zero,
    List.take_succ_eq_append_getElem h, List.map_append, List.append_assoc]
  rfl

private theorem nodes_value (p : List Step) (hp : forall s, List.Mem s p -> stepFix s)
    (hl : p.length < 1152921504606846975) (i fuel : Nat) (hi : i <= p.length) (hf : p.length - i < fuel) :
    dual_nodes fuel (graph p) (AVal.int i) (AVal.int p.length)
      (AVal.vec ((p.take i).map (fun s => stepVal (peer s)) ++ (p.drop i).map stepVal)) =
      graph (p.map peer) := by
  induction fuel generalizing i with
  | zero => omega
  | succ f ih =>
    have fi := isFix (by omega : i < 1152921504606846976)
    have fl := isFix (by omega : p.length < 1152921504606846976)
    have ge : aTruth (aFxGe (AVal.int i) (AVal.int p.length)) = decide (p.length <= i) := by
      simp only [aFxGe, alien_isFix_of_bounds fi, alien_isFix_of_bounds fl, Bool.and_self, reduceIte]
      rw [show decide ((i : Int) >= (p.length : Int)) = decide (p.length <= i) from decide_eq_decide.mpr (by omega)]
      cases decide (p.length <= i) <;> rfl
    have vt : forall xs, aIsVec (AVal.vec xs) = true := fun _ => rfl
    simp only [dual_nodes, vt, aGuardTy, aGuard, alien_in61_of_bounds fi, alien_in61_of_bounds fl, reduceIte, ge,
      decide_eq_true_eq]
    by_cases h : p.length <= i
    case pos =>
      have e : i = p.length := by omega
      subst e
      simp only [h, reduceIte, vt, List.take_length, List.drop_length, List.map_nil, List.append_nil, graph,
        List.map_map]
      rfl
    case neg =>
      have hi2 : i < p.length := by omega
      have ad : aFxAdd (AVal.int i) (AVal.int 1) = AVal.int ((i + 1 : Nat) : Int) := by
        have w : forall n : Nat, n < 1152921504606846976 -> aFxWrap (n : Int) = n := fun n hn =>
          alien_fxWrap_of_bounds (isFix hn)
        have w1 : aFxWrap 1 = 1 := w 1 (by omega)
        have f1 : aIsFix 1 = true := alien_isFix_of_bounds (isFix (by omega : 1 < 1152921504606846976))
        simp only [aFxAdd, alien_isFix_of_bounds fi, f1, Bool.and_self, reduceIte, aFxAddInt, w i (by omega), w1]
        exact congrArg AVal.int (w (i + 1) (by omega))
      have ln : ((p.take i).map (fun s => stepVal (peer s)) ++ (p.drop i).map stepVal).length = p.length := by
        rw [List.length_append, List.length_map, List.length_map, List.length_take, List.length_drop]; omega
      rw [at_node p i hi2, step_value _ (hp _ (List.getElem_mem hi2)), put_node _ i _ (by omega),
        set_prefix p i hi2, ad, ih (i + 1) (by omega) (by omega)]
      simp only [h, reduceIte, vt]

/-- The shipped dual swaps the direction of every node and keeps labels, edges and node order. -/
theorem dual_exact (p : List Step) (hp : forall s, List.Mem s p -> stepFix s)
    (hl : p.length < 1152921504606846975) (fuel : Nat) (hf : p.length < fuel) :
    protocol_dual fuel (graph p) = graph (p.map peer) := by
  have vt : forall xs, aIsVec (AVal.vec xs) = true := fun _ => rfl
  have n : aLen (graph p) = AVal.int p.length := by simp [aLen]
  have v := nodes_value p hp hl 0 fuel (by omega) (by omega)
  simp only [List.take_zero, List.map_nil, List.nil_append, List.drop_zero] at v
  simp only [protocol_dual, vt, aGuardTy, reduceIte, n]
  have v0 : dual_nodes fuel (graph p) (AVal.int 0) (AVal.int p.length) (graph p) = graph (p.map peer) := v
  rw [v0]; simp only [vt, reduceIte]

/-- The dual of the dual is the original protocol, so either side can derive the other's description. -/
theorem dual_involutive (p : List Step) (hp : forall s, List.Mem s p -> stepFix s)
    (hl : p.length < 1152921504606846975) (fuel : Nat) (hf : p.length < fuel) :
    protocol_dual fuel (protocol_dual fuel (graph p)) = graph p := by
  have q : forall s, List.Mem s (p.map peer) -> stepFix s := by
    intro s m
    cases List.mem_map.mp m with
    | intro t h =>
      have ht := hp t h.1
      rw [<- h.2]
      cases t <;> exact ht
  have pp : forall s, peer (peer s) = s := by intro s; cases s <;> rfl
  rw [dual_exact p hp hl fuel hf,
    dual_exact _ q (by rw [List.length_map]; exact hl) fuel (by rw [List.length_map]; exact hf),
    List.map_map]
  congr 1
  have f : Function.comp peer peer = id := funext pp
  rw [f, List.map_id]

/-! ## Credit batching -/

/-- A consumer returns credit after half the capacity, rounded up. The batch is at least one item and never
    more than the capacity, so a producer that has used every credit always gets some back. -/
theorem batch_exact (c : Int64) (h1 : 0 < c.toInt) (h2 : c.toInt < 1152921504606846976) :
    (AlienNative.credit_batch c).toInt = (c.toInt + 1) / 2 /\ 1 <= (AlienNative.credit_batch c).toInt /\
    (AlienNative.credit_batch c).toInt <= c.toInt := by
  have l1 : (Int64.ofInt 1).toInt = 1 := alien_i64_ofInt_toInt (by omega) (by omega)
  have l2 : (Int64.ofInt 2).toInt = 2 := alien_i64_ofInt_toInt (by omega) (by omega)
  have w : forall n : Int, 0 <= n -> n < 1152921504606846976 -> aFxWrap n = n := fun n h1 h2 =>
    alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)
  have d : (aFx61Div c (Int64.ofInt 2)).toInt = c.toInt / 2 := by
    have e : Int.fdiv c.toInt 2 = c.toInt / 2 := by rw [Int.fdiv_eq_ediv]; simp
    simp only [aFx61Div, aFx61OfInt_toInt, l2, e]; exact w _ (by omega) (by omega)
  have a : (aFx61And c (Int64.ofInt 1)).toInt = c.toInt % 2 := by
    have e1 : (Int.emod c.toInt aFxModVal).toNat = c.toInt.toNat := by
      have : Int.emod c.toInt aFxModVal = c.toInt := Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
      rw [this]
    have e2 : (Int.emod 1 aFxModVal).toNat = 2 ^ 1 - 1 := by decide
    have e3 : Int.ofNat (c.toInt.toNat % 2 ^ 1) = c.toInt % 2 := by
      show ((c.toInt.toNat % 2 ^ 1 : Nat) : Int) = _; omega
    simp only [aFx61And, aFx61OfInt_toInt, aFxAndInt, l1, e1, e2, Nat.and_two_pow_sub_one_eq_mod, e3]
    rw [w (c.toInt % 2) (by omega) (by omega), w (c.toInt % 2) (by omega) (by omega)]
  have fx : forall x : Int64, 0 <= x.toInt -> x.toInt < 1152921504606846976 -> alienInFix61I64 x := by
    intro x h1 h2; unfold alienInFix61I64 alienInFix61 aFxHalf; omega
  have s := aFx61Add_no_wrap (aFx61Div c (Int64.ofInt 2)) (aFx61And c (Int64.ofInt 1)) (fx _ (by omega) (by omega))
    (fx _ (by omega) (by omega)) (by unfold alienInFix61 aFxHalf; omega)
  simp only [AlienNative.credit_batch, s, d, a]; omega

/-- Representation bridge for the function the extractor leaves open. No production fault can break it, so it
    is private and not counted as a claim. -/
private theorem batch_bridge (c : Int64) (h : alienInFix61I64 c) :
    credit_batch (aOfI64 c) = aOfI64 (AlienNative.credit_batch c) := by
  have l : forall n : Int, 0 <= n -> n < 100 -> (Int64.ofInt n).toInt = n := fun n h1 h2 =>
    alien_i64_ofInt_toInt (by omega) (by omega)
  have v : forall n : Int, 0 <= n -> n < 100 -> AVal.int n = aOfI64 (Int64.ofInt n) := fun n h1 h2 => by
    rw [aOfI64, l n h1 h2]
  have f : forall n : Int, 0 <= n -> n < 100 -> alienInFix61I64 (Int64.ofInt n) := fun n h1 h2 =>
    alien_inFix61I64_ofInt n (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  simp only [credit_batch, AlienNative.credit_batch, v 2 (by omega) (by omega), v 1 (by omega) (by omega),
    aIn61_aOfI64 h, aGuard, reduceIte,
    aFxDiv_aOfI64 _ _ h (f 2 (by omega) (by omega)) (by rw [l 2 (by omega) (by omega)]; omega),
    aFxAnd_aOfI64 _ _ h (f 1 (by omega) (by omega)), aFxAdd_aOfI64 _ _ (aFx61Div_inFix61 _ _) (aFx61And_inFix61 _ _),
    aRet61_aOfI64 (aFx61Add_inFix61 _ _)]

end AcrSessionProof
