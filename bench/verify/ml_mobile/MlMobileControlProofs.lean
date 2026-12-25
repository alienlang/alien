-- @alien-proof: extracted
-- @alien-pins: bench/verify/ml_mobile/MlMobileControlProofs.pins
import MlMobileControlTypedExtracted

/- Control projections, not a proof of FP arithmetic or the native compiler. Inputs are
   classified under validated metadata. The vector gate replays the native boundaries. -/
namespace MlMobileControlProofs
open MlMobileControlTypedExtracted AlienTypedPrelude
private abbrev step := verify_control_step_typed
private abbrev better := verify_control_better_typed
private abbrev limit := verify_control_limit_typed

-- Only 0..5 are live. EOT terminates the prompt; even one further token rejects it.
theorem grammar_trace (xs : List Int) (m : Int) :
    let run := fun s => xs.foldl (fun q k => step q k m) s
    (forall s, 0 <= s -> s <= 5 -> (0 <= run s /\ run s <= 5) \/ run s = 6 \/ run s = 4294967295) /\
    run 4294967295 = 4294967295 /\ (Not (xs = []) -> run 6 = 4294967295) := by
  induction xs with
  | nil => simp; omega
  | cons k xs ih =>
    dsimp only [List.foldl]
    refine And.intro ?_ (And.intro ih.2.1 (fun _ => ih.2.1))
    intro s _ _
    have h : (step s k m >= 0 /\ step s k m <= 6) \/ step s k m = 4294967295 := by
      unfold step verify_control_step_typed; grind
    cases h with
    | inr h => rw [h]; exact .inr (.inr ih.2.1)
    | inl h =>
      by_cases e : step s k m = 6
      case neg => exact ih.1 _ h.1 (by omega)
      rw [e]
      by_cases z : xs = []
      case pos => simp [z]
      exact .inr (.inr (ih.2.2 z))

-- Arbitrarily long previous-text prompts still enter the body after a complete header.
theorem prompt_header (s m : Int) (hs : s = 0 \/ s = 1) :
    step s 2 m = (if m = 0 then 4 else 2) /\
    step 2 3 m = (if m = 0 then 4294967295 else 3) /\
    step 3 4 m = (if m = 0 then 4294967295 else 4) /\
    (forall n : Nat, (1 :: List.replicate n 0 ++ (if m = 0 then [2] else [2,3,4]) : List Int).foldl
      (fun (q : Int) k => step q k m) (0 : Int) = 4) := by
  have prev (n : Nat) : (List.replicate n 0).foldl (fun q k => step q k m) 1 = 1 := by
    induction n with
    | zero => rfl
    | succ n ih => rw [List.replicate_succ, List.foldl_cons]; exact ih
  have start : step 0 1 m = 1 := rfl
  simp only [List.cons_append, List.foldl_cons, List.foldl_append, start, prev]
  rcases hs with rfl | rfl <;> by_cases h : m = 0 <;> simp [step, verify_control_step_typed, h]

-- A no-timestamps body of any length accepts EOT only at the very end.
theorem body_rules (m k : Int) :
    step 4 5 m = 5 /\ step 5 5 m = 4294967295 /\
    step 4 k m = (if k = 5 then 5 else step 5 k m) /\
    step 5 k m = (if k = 6 then 6 else if k = 0 then 5 else 4294967295) /\
    (forall (n : Nat) (xs : List Int),
      (5 :: List.replicate n 0 ++ 6 :: xs).foldl (fun q t => step q t m) (4 : Int) =
        if xs = [] then 6 else 4294967295) := by
  have body (n : Nat) : (List.replicate n 0).foldl (fun q t => step q t m) 5 = 5 := by
    induction n with
    | zero => rfl
    | succ n ih => rw [List.replicate_succ, List.foldl_cons]; exact ih
  refine And.intro rfl (And.intro rfl (And.intro ?_ (And.intro ?_ ?_)))
  next => simp [step, verify_control_step_typed]
  next => simp [step, verify_control_step_typed]
  intro n xs
  have enter : step 4 5 m = 5 := rfl
  have stop : step 5 6 m = 6 := rfl
  simp only [List.cons_append, List.foldl_cons, List.foldl_append, enter, body, stop]
  by_cases h : xs = []
  case pos => simp [h]
  case neg => rw [ite_eq_right h]; exact (grammar_trace xs m).2.2 h

theorem timestamp_pair (flag n last prev f : Int) (hn : n >= 1) (ht : last >= f) :
    verify_control_pairing_typed flag n last prev f = 2 <->
      flag = 0 /\ n >= 2 /\ prev < f := by
  simp [hn, ht]; grind

theorem timestamp_suppressed (flag n last prev f : Int)
    (h : Not (flag = 0) \/ (n >= 1 /\ last >= f /\ (n = 1 \/ prev >= f))) :
    verify_control_pairing_typed flag n last prev f = 0 := by
  simp; grind

theorem timestamp_interval (f last v n cap tok : Int)
    (h : 0 <= f /\ 0 <= cap /\ f + cap < v /\ v <= 262144)
    (lo : verify_control_lower_typed f last v <= tok)
    (hi : tok < verify_control_upper_typed f cap n v) :
    f <= tok /\ last <= tok /\ tok < v /\ (n = 0 -> cap > 0 -> tok - f <= cap) := by
  simp at lo hi; grind

theorem mask_address (id v : Int) (h : 0 <= id /\ id < v /\ v <= 262144) :
    let b := verify_control_mask_byte_typed id v
    0 <= id - 8*b /\ id - 8*b < 8 /\ b < (v+7)/8 /\ (v+7)/8 <= 65536 := by
  simp [Int.fdiv_eq_ediv]; omega

-- Sift-down only dereferences a child when it exists. Both children recover the original parent.
theorem heap_edge (p side n : Int) (hp : 0 <= p /\ p < 32768) (hs : 0 <= side /\ side <= 1)
    (hn : n <= 65536) (hit : verify_control_child_typed p side < n) :
    let c := verify_control_child_typed p side
    0 <= p /\ p < c /\ c < n /\ verify_control_parent_int c n = p /\
    1048576 + 8*c + 8 <= verify_control_heap_end_int n /\
    verify_control_heap_end_int n <= 1572864 := by
  simp [verify_control_parent_int, verify_control_heap_end_int, Int.fdiv_eq_ediv] at *
  omega

theorem heap_slot (i n sym : Int) (h : 0 <= i /\ i < n /\ n <= 65536) (s : 0 <= sym /\ sym < 65536) :
    let off := verify_control_heap_end_typed i
    16*sym + 16 <= off /\ off + 8 <= verify_control_heap_end_typed n /\
    alienInFix61 (off + 8) := by
  simp [alienInFix61, AlienPrelude.aFxHalf]; omega

-- The signed sentinel -1 cannot collide with a hit, including ranks beyond fixnum packing.
theorem merge_unpack (rank merges dst : Int)
    (h : 0 <= rank /\ rank < merges /\ merges < 2147483648 /\ 0 <= dst /\ dst < 4294967296) :
    let word := verify_control_pack_typed rank merges dst
    0 <= word /\ word < 9223372036854775808 /\ word / 4294967296 = rank /\ word % 4294967296 = dst := by
  simp; omega

theorem emit_capacity (n cap write bytes : Int)
    (h : 0 <= n /\ n <= 4294967295 /\ 0 <= cap /\ cap <= 4294967295 /\ 0 <= bytes) :
    let out := verify_control_emit_typed n cap write bytes
    (out = -1 <-> n >= cap \/ (Not (write = 0) /\ bytes < 4*n+4)) /\
    (Not (out = -1) -> out = n+1 /\ out <= cap /\ (Not (write = 0) -> 4*out <= bytes)) := by
  simp; grind

theorem sampler_capacity (v k cold i : Int) (hi : 0 <= i /\ i < limit v k cold) :
    0 < v /\ v <= 134217728 /\ 8*i+8 <= 8*v /\ 8*v <= 1073741824 /\
    8*v + 4*i + 4 <= 12*v /\ 12*v + i/8 < 12*v + (v+7)/8 /\
    12*v + (v+7)/8 < 2147483648 := by
  simp [limit] at hi; split at hi <;> omega

-- For positive temperature, zero means no cap and every valid positive k is honored exactly.
theorem top_k_limit (v k : Int) (h : 0 < v /\ v <= 134217728 /\ 0 <= k /\ k <= v) :
    verify_control_limit_typed v k 0 = (if k = 0 then v else k) := by
  simp; grind

theorem nucleus_capacity (v k cold count j cross nm : Int)
    (h : 0 <= j /\ j < count /\ count <= limit v k cold)
    (hm : 0 <= nm /\ nm <= verify_control_kept_int count j cross) :
    let kept := verify_control_kept_int count j cross
    let finalCount := if nm > 0 then nm else kept
    0 <= finalCount - 1 /\ finalCount <= count /\ 8*finalCount <= 1073741824 := by
  have bound := sampler_capacity v k cold (count - 1) (by omega)
  simp [verify_control_kept_int] at hm
  simp [verify_control_kept_int]; grind

-- A crossing retains the item at j and drops a suffix only when there is one.
theorem crossing_count (count j cross : Int) (h : 0 <= j /\ j < count /\ count <= 134217728) :
    let kept := verify_control_kept_typed count j cross
    (cross = 0 -> kept = count) /\ (Not (cross = 0) -> kept = j + 1) /\
    (kept < count <-> Not (cross = 0) /\ j + 1 < count) := by
  simp; grind

-- Token IDs break ties only; a higher score wins in either comparison direction.
theorem higher_score_order (a i b j : Int) (h : a > b) :
    verify_control_better_typed a i b j = 1 /\ verify_control_better_typed b j a i = 0 := by
  simp; grind

theorem equal_score_order (a i j : Int) :
    (better a i a j = 1 <-> i < j) /\ (better a i a j = 1 -> better a j a i = 0) := by
  simp [better]; grind

theorem strict_order (a i b j c k : Int) (ab : better a i b j = 1) (bc : better b j c k = 1) :
    better a i c k = 1 /\ better c k a i = 0 := by
  simp [better] at *; grind

theorem fail_closed (v k cold chosen : Int) (h : 0 <= chosen) :
    verify_control_finish_typed (limit v k cold) 0 chosen =
      (if v <= 0 \/ v > 134217728 \/ k < 0 \/ k > v then -1 else -9) := by
  simp [limit]; grind

#print axioms grammar_trace
#print axioms prompt_header
#print axioms body_rules
#print axioms timestamp_pair
#print axioms timestamp_suppressed
#print axioms timestamp_interval
#print axioms mask_address
#print axioms heap_edge
#print axioms heap_slot
#print axioms merge_unpack
#print axioms emit_capacity
#print axioms sampler_capacity
#print axioms top_k_limit
#print axioms nucleus_capacity
#print axioms crossing_count
#print axioms higher_score_order
#print axioms equal_score_order
#print axioms strict_order
#print axioms fail_closed

end MlMobileControlProofs
