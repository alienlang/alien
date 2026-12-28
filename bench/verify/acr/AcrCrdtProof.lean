-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Merge laws of the replicated last-writer-wins register, and of the step of the counter and dot-set merges, proved
   over code extracted from `lib/acr_crdt.aln`.

   Shipped callers of the extracted functions:
   - `lww-merge`: `lww-set` and `crdt-merge`, which `lib/acr_swim.aln` runs on every gossiped state.
     The proof covers the whole of it: the timestamp order, the replica and value tie-breaks, and the
     string comparison with its 8-byte and 4-byte word steps. Equal values are kept without this
     comparison: a string that both states share is not read at all, and equal copies are compared once.
   - `merge-i64-step`: `merge-i64-maps` folds it over the entries of one map, for the counters and the OR-Set clocks.
     `fx-max` is the join inside it. A write that would not change the count is skipped.
   - `union-bool-step`: `union-bool-maps` folds it over the tombstones and over the dots of one element.
   - `gcounter-inc`: `pncounter-inc` and `pncounter-dec`.
   - `sat-add`: `gcounter-inc`, `gcounter-value` and the vector-clock sum in `prep-vc-loop`.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   One copy remains: `str-lt-at` in `lib/acr_swim.aln` compares member names byte by byte. It orders probes, not merges.

   Not covered:
   - Gossip: scheduling, delivery, loss and membership. Convergence needs every state to arrive in the end.
   - The merges `merge-i64-maps`, `union-bool-maps`, `gcounter-merge`, `pncounter-merge` and `orset-merge` themselves.
     They fold over maps with `map-fold` and compare maps with `eq`, and `alien-lean` extracts neither. Proved is the
     extracted step, once and over any list of entries: the counts end as the pointwise maximum and the dots as the
     union, in any order and with repetitions. Two things are left unproved: that `map-fold` visits each entry of the
     map once, and which map the tests for equal, empty and smaller maps around it pick. `merge-i64-maps` starts from
     the larger map. For the folds of `counter_fold_pointwise_max` that choice would not matter.
   - Which replicas a counter map holds. The counter theorems speak about counts, as `get-or` reads them with 0 for a
     missing replica. One more key with count 0 would not contradict them.
   - The rest of the OR-Set (fresh dots, `orset-contains`, add-wins) and the MV-Register.
   - The wire encoding. `tests/acr/t40_acr_crdt_swim.aln` checks merges of decoded states. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AcrCrdtExtracted

namespace AcrCrdtProof

open AlienPrelude AlienTypedPrelude AcrCrdtExtracted

set_option linter.unusedSimpArgs false
set_option linter.unusedSectionVars false

/-! ## Byte order specification -/

/-- Bytewise lexicographic order, shorter prefix first. -/
def lexLt : List UInt8 -> List UInt8 -> Bool
  | _, [] => false
  | [], _ :: _ => true
  | x :: xs, y :: ys => if x.toNat < y.toNat then true else if y.toNat < x.toNat then false else lexLt xs ys

private theorem lex_irrefl (a : List UInt8) : lexLt a a = false := by
  induction a with
  | nil => rfl
  | cons x xs ih => simp [lexLt, ih]

private theorem lex_total (a b : List UInt8) (h1 : lexLt a b = false) (h2 : lexLt b a = false) : a = b := by
  induction a generalizing b with
  | nil => cases b with | nil => rfl | cons y ys => simp [lexLt] at h1
  | cons x xs ih =>
    cases b with
    | nil => simp [lexLt] at h2
    | cons y ys =>
      unfold lexLt at h1 h2
      split at h1; cases h1
      split at h1
      next g => rw [ite_eq_left g] at h2; cases h2
      next g1 g2 =>
        rw [ite_eq_right g2, ite_eq_right g1] at h2
        rw [ih ys h1 h2, UInt8.toNat_inj.mp (by omega : x.toNat = y.toNat)]

private theorem lex_trans (a b c : List UInt8) (h1 : lexLt a b = true) (h2 : lexLt b c = true) :
    lexLt a c = true := by
  induction a generalizing b c with
  | nil =>
    cases c with
    | nil => cases b <;> simp [lexLt] at h2
    | cons z zs => rfl
  | cons x xs ih =>
    cases b with
    | nil => simp [lexLt] at h1
    | cons y ys =>
      cases c with
      | nil => simp [lexLt] at h2
      | cons z zs =>
        unfold lexLt at h1 h2
        unfold lexLt
        by_cases p : x.toNat < z.toNat
        case pos => rw [ite_eq_left p]
        case neg =>
          rw [ite_eq_right p]
          split at h1
          next g => split at h2; omega; split at h2; cases h2; omega
          next g =>
            split at h1; cases h1
            split at h2; omega
            split at h2; cases h2
            rw [ite_eq_right (by omega)]
            exact ih ys zs h1 h2

/-! ## The word comparison -/

/-- Big-endian value of a byte list. -/
private def beNat : List UInt8 -> Nat
  | [] => 0
  | x :: xs => x.toNat * 256 ^ xs.length + beNat xs

private theorem be_lt (xs : List UInt8) : beNat xs < 256 ^ xs.length := by
  induction xs with
  | nil => simp [beNat]
  | cons x xs ih =>
    have hx := alien_u8_toNat_lt x
    have : x.toNat * 256 ^ xs.length <= 255 * 256 ^ xs.length := Nat.mul_le_mul_right _ (by omega)
    simp only [beNat, List.length_cons, Nat.pow_succ]; omega

private theorem lex_block (xs ys ra rb : List UInt8) (h : xs.length = ys.length) :
    lexLt (xs ++ ra) (ys ++ rb) = if xs = ys then lexLt ra rb else decide (beNat xs < beNat ys) := by
  induction xs generalizing ys with
  | nil => cases ys with | nil => simp | cons y ys => simp at h
  | cons x xs ih =>
    cases ys with
    | nil => simp at h
    | cons y ys =>
      have hl : xs.length = ys.length := by simpa using h
      have hx := be_lt xs
      have hy := be_lt ys
      rw [hl] at hx
      simp only [List.cons_append, lexLt, beNat, hl]
      by_cases p : x.toNat < y.toNat
      case pos =>
        have : (x.toNat + 1) * 256 ^ ys.length <= y.toNat * 256 ^ ys.length := Nat.mul_le_mul_right _ p
        rw [Nat.add_mul] at this
        have ne : (x :: xs = y :: ys) -> False := by intro e; cases e; omega
        rw [ite_eq_left p, ite_eq_right ne]; symm; exact decide_eq_true (by omega)
      case neg =>
        rw [ite_eq_right p]
        by_cases q : y.toNat < x.toNat
        case pos =>
          have : (y.toNat + 1) * 256 ^ ys.length <= x.toNat * 256 ^ ys.length := Nat.mul_le_mul_right _ q
          rw [Nat.add_mul] at this
          have ne : (x :: xs = y :: ys) -> False := by intro e; cases e; omega
          rw [ite_eq_left q, ite_eq_right ne]; symm; exact decide_eq_false (by omega)
        case neg =>
          have e : x = y := UInt8.toNat_inj.mp (by omega)
          subst e
          rw [ite_eq_right q, ih ys hl]
          by_cases g : xs = ys
          case pos => rw [ite_eq_left g, ite_eq_left (by rw [g])]
          case neg =>
            rw [ite_eq_right g, ite_eq_right (by intro e; cases e; exact g rfl)]
            exact decide_eq_decide.mpr (by omega)

private theorem or_add (c k r : Nat) (h : r < 2 ^ k) : (c * 2 ^ k) ||| r = c * 2 ^ k + r := by
  rw [<- Nat.shiftLeft_eq, <- Nat.shiftLeft_add_eq_or_of_lt h]

private theorem byte_term (u k s : UInt64) (hk : k.toNat < 64) (hs : s.toNat <= 56) :
    (((u >>> k) &&& 0xFF) <<< s).toNat = u.toNat / 2 ^ k.toNat % 256 * 2 ^ s.toNat := by
  have m : u.toNat / 2 ^ k.toNat % 256 < 256 := Nat.mod_lt _ (by omega)
  have p : 2 ^ s.toNat <= 2 ^ 56 := Nat.pow_le_pow_right (by omega) hs
  have q : u.toNat / 2 ^ k.toNat % 256 * 2 ^ s.toNat <= 255 * 2 ^ 56 := Nat.mul_le_mul (by omega) p
  have c : (0xFF : UInt64).toNat = 2 ^ 8 - 1 := by decide
  rw [UInt64.toNat_shiftLeft, UInt64.toNat_and, UInt64.toNat_shiftRight, c, Nat.and_two_pow_sub_one_eq_mod,
    Nat.shiftRight_eq_div_pow, Nat.shiftLeft_eq, Nat.mod_eq_of_lt hk, Nat.mod_eq_of_lt (by omega : s.toNat < 64)]
  show u.toNat / 2 ^ k.toNat % 256 * 2 ^ s.toNat % 2 ^ 64 = _
  exact Nat.mod_eq_of_lt (by omega)

/-- Appending one byte below an aligned value. -/
private theorem or_step (c b k m : Nat) (hm : m = k + 8) (hb : b < 256) :
    (c * 2 ^ m) ||| (b * 2 ^ k) = (c * 256 + b) * 2 ^ k := by
  have e : 2 ^ m = 256 * 2 ^ k := by rw [hm, Nat.pow_add, Nat.mul_comm]
  have h : b * 2 ^ k < 2 ^ m := by
    rw [e]; exact Nat.mul_lt_mul_of_pos_right hb (Nat.two_pow_pos k)
  rw [or_add c m _ h, e, Nat.add_mul, Nat.mul_assoc]

/-- Byte-swapping the little-endian word gives the big-endian value. -/
private theorem bswap_value (b0 b1 b2 b3 b4 b5 b6 b7 : UInt8) :
    (aU64BswapU (UInt64.ofNat (aLeNat [b0, b1, b2, b3, b4, b5, b6, b7]))).toNat =
      beNat [b0, b1, b2, b3, b4, b5, b6, b7] := by
  have h0 := alien_u8_toNat_lt b0
  have h1 := alien_u8_toNat_lt b1
  have h2 := alien_u8_toNat_lt b2
  have h3 := alien_u8_toNat_lt b3
  have h4 := alien_u8_toNat_lt b4
  have h5 := alien_u8_toNat_lt b5
  have h6 := alien_u8_toNat_lt b6
  have h7 := alien_u8_toNat_lt b7
  have hn : (UInt64.ofNat (aLeNat [b0, b1, b2, b3, b4, b5, b6, b7])).toNat =
      b0.toNat + 256 * (b1.toNat + 256 * (b2.toNat + 256 * (b3.toNat + 256 * (b4.toNat + 256 * (b5.toNat +
        256 * (b6.toNat + 256 * b7.toNat)))))) := by
    rw [UInt64.toNat_ofNat']; simp only [aLeNat]; omega
  generalize UInt64.ofNat (aLeNat [b0, b1, b2, b3, b4, b5, b6, b7]) = u at *
  have t0 : ((u &&& 0xFF) <<< 56).toNat = b0.toNat * 2 ^ 56 := by
    have e : (u &&& (0xFF : UInt64)) = ((u >>> (0 : UInt64)) &&& (0xFF : UInt64)) := by simp
    have z : (0 : UInt64).toNat = 0 := rfl
    have y : (56 : UInt64).toNat = 56 := rfl
    rw [e, byte_term u 0 56 (by decide) (by decide), z, y]; omega
  have t1 : (((u >>> 8) &&& 0xFF) <<< 48).toNat = b1.toNat * 2 ^ 48 := by
    rw [byte_term u 8 48 (by decide) (by decide)]; show u.toNat / 2 ^ 8 % 256 * 2 ^ 48 = _; omega
  have t2 : (((u >>> 16) &&& 0xFF) <<< 40).toNat = b2.toNat * 2 ^ 40 := by
    rw [byte_term u 16 40 (by decide) (by decide)]; show u.toNat / 2 ^ 16 % 256 * 2 ^ 40 = _; omega
  have t3 : (((u >>> 24) &&& 0xFF) <<< 32).toNat = b3.toNat * 2 ^ 32 := by
    rw [byte_term u 24 32 (by decide) (by decide)]; show u.toNat / 2 ^ 24 % 256 * 2 ^ 32 = _; omega
  have t4 : (((u >>> 32) &&& 0xFF) <<< 24).toNat = b4.toNat * 2 ^ 24 := by
    rw [byte_term u 32 24 (by decide) (by decide)]; show u.toNat / 2 ^ 32 % 256 * 2 ^ 24 = _; omega
  have t5 : (((u >>> 40) &&& 0xFF) <<< 16).toNat = b5.toNat * 2 ^ 16 := by
    rw [byte_term u 40 16 (by decide) (by decide)]; show u.toNat / 2 ^ 40 % 256 * 2 ^ 16 = _; omega
  have t6 : (((u >>> 48) &&& 0xFF) <<< 8).toNat = b6.toNat * 2 ^ 8 := by
    rw [byte_term u 48 8 (by decide) (by decide)]; show u.toNat / 2 ^ 48 % 256 * 2 ^ 8 = _; omega
  have t7 : ((u >>> 56) &&& 0xFF).toNat = b7.toNat := by
    have c : (0xFF : UInt64).toNat = 2 ^ 8 - 1 := by decide
    rw [UInt64.toNat_and, UInt64.toNat_shiftRight, c, Nat.and_two_pow_sub_one_eq_mod, Nat.shiftRight_eq_div_pow]
    show u.toNat / 2 ^ 56 % 2 ^ 8 = _; omega
  simp only [aU64BswapU, UInt64.toNat_or, t0, t1, t2, t3, t4, t5, t6, t7]
  have z : b7.toNat = b7.toNat * 2 ^ 0 := by omega
  rw [z, or_step _ b1.toNat 48 56 rfl h1, or_step _ b2.toNat 40 48 rfl h2, or_step _ b3.toNat 32 40 rfl h3,
    or_step _ b4.toNat 24 32 rfl h4, or_step _ b5.toNat 16 24 rfl h5, or_step _ b6.toNat 8 16 rfl h6,
    or_step _ b7.toNat 0 8 rfl h7]
  simp only [beNat, List.length_cons, List.length_nil, Nat.zero_add, Nat.reduceAdd, Nat.reducePow, Nat.add_zero,
    Nat.mul_one]
  omega

variable [AValModel]

/-- Lengths and offsets of real strings are fixnums. -/
private theorem isFix {n : Nat} (h : n < 1152921504606846976) : aIsFix (n : Int) = true :=
  alien_isFix_of_bounds (by unfold alienInFix61 aFxHalf; omega)

private theorem in61 {n : Nat} (h : n < 1152921504606846976) : aIn61 (AVal.int (n : Int)) = true :=
  alien_in61_of_bounds (by unfold alienInFix61 aFxHalf; omega)

private theorem eq_n {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by
  simp only [aFxEq, isFix ha, isFix hb, Bool.and_self, reduceIte]
  congr 1; exact decide_eq_decide.mpr (by omega)

private theorem lt_n {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by
  simp only [aFxLt, isFix ha, isFix hb, Bool.and_self, reduceIte]
  congr 1; exact decide_eq_decide.mpr (by omega)

private theorem gt_n {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (b < a)) := by
  simp only [aFxGt, isFix ha, isFix hb, Bool.and_self, reduceIte]
  congr 1; exact decide_eq_decide.mpr (by omega)

private theorem add_n {a b : Nat} (h : a + b < 1152921504606846976) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int ((a + b : Nat) : Int) := by
  have w : forall n : Nat, n < 1152921504606846976 -> aFxWrap (n : Int) = n := fun n hn =>
    alien_fxWrap_of_bounds (by unfold alienInFix61 aFxHalf; omega)
  simp only [aFxAdd, isFix (by omega : a < 1152921504606846976), isFix (by omega : b < 1152921504606846976),
    Bool.and_self, reduceIte, aFxAddInt, w a (by omega), w b (by omega)]
  have e : ((a : Int) + b) = ((a + b : Nat) : Int) := by omega
  rw [e, w _ h]

private theorem truth_b (b : Bool) : aTruth (aBool b) = b := by cases b <;> rfl

private theorem and_b (a b : Bool) : (if a = true then aBool b else AVal.nil) = aBool (a && b) := by
  cases a <;> rfl

private theorem byte_at (s : List UInt8) (i : Nat) (h : i < s.length) (hs : s.length < 1152921504606846976) :
    aCharCodeAt (AVal.str s) (AVal.int i) = AVal.int ((s[i]).toNat : Nat) := by
  simp only [aCharCodeAt, isFix (by omega : i < 1152921504606846976), Bool.not_true, Bool.false_eq_true, reduceIte]
  have h0 : ((i : Int) < 0) = False := by simp
  simp only [h0, reduceIte, Int.toNat_natCast, List.getElem?_eq_getElem h]
  rfl

private theorem drop_split (s : List UInt8) (i : Nat) (h : i < s.length) : s.drop i = s[i] :: s.drop (i + 1) :=
  List.drop_eq_getElem_cons h

private theorem eight (xs : List UInt8) (h : xs.length = 8) : Exists fun b0 => Exists fun b1 => Exists fun b2 =>
    Exists fun b3 => Exists fun b4 => Exists fun b5 => Exists fun b6 => Exists fun b7 =>
      xs = [b0, b1, b2, b3, b4, b5, b6, b7] := by
  match xs, h with
  | [b0, b1, b2, b3, b4, b5, b6, b7], _ =>
    exact .intro b0 (.intro b1 (.intro b2 (.intro b3 (.intro b4 (.intro b5 (.intro b6 (.intro b7 rfl)))))))

/-- The unsigned word loaded from an 8-byte block. -/
private def word (xs : List UInt8) : UInt64 := UInt64.ofNat (aLeNat xs)

private theorem word_swap (xs : List UInt8) (h : xs.length = 8) : (aU64BswapU (word xs)).toNat = beNat xs := by
  cases eight xs h with | intro b0 h => cases h with | intro b1 h => cases h with | intro b2 h =>
  cases h with | intro b3 h => cases h with | intro b4 h => cases h with | intro b5 h =>
  cases h with | intro b6 h => cases h with | intro b7 h => subst h; exact bswap_value b0 b1 b2 b3 b4 b5 b6 b7

private theorem le_lt (xs : List UInt8) (h : xs.length = 8) : aLeNat xs < 18446744073709551616 := by
  cases eight xs h with | intro b0 h => cases h with | intro b1 h => cases h with | intro b2 h =>
  cases h with | intro b3 h => cases h with | intro b4 h => cases h with | intro b5 h =>
  cases h with | intro b6 h => cases h with | intro b7 h =>
    subst h
    have h0 := alien_u8_toNat_lt b0
    have h1 := alien_u8_toNat_lt b1
    have h2 := alien_u8_toNat_lt b2
    have h3 := alien_u8_toNat_lt b3
    have h4 := alien_u8_toNat_lt b4
    have h5 := alien_u8_toNat_lt b5
    have h6 := alien_u8_toNat_lt b6
    have h7 := alien_u8_toNat_lt b7
    simp only [aLeNat]; omega

private theorem be_inj (xs ys : List UInt8) (h : xs.length = ys.length) (e : beNat xs = beNat ys) : xs = ys := by
  by_cases g : xs = ys
  case pos => exact g
  case neg =>
    have a := lex_block xs ys [] [] h
    have b := lex_block ys xs [] [] h.symm
    rw [ite_eq_right g, List.append_nil, List.append_nil] at a
    rw [ite_eq_right (fun k => g k.symm), List.append_nil, List.append_nil] at b
    exact lex_total xs ys (by rw [a]; exact decide_eq_false (by omega)) (by rw [b]; exact decide_eq_false (by omega))

private theorem word_eq (xs ys : List UInt8) (hx : xs.length = 8) (hy : ys.length = 8) :
    (word xs == word ys) = decide (xs = ys) := by
  by_cases g : xs = ys
  case pos => subst g; simp
  case neg =>
    have : (word xs = word ys) -> False := by
      intro e
      exact g (be_inj xs ys (by omega) (by rw [<- word_swap xs hx, <- word_swap ys hy, e]))
    simp only [g, decide_false]; exact beq_false_of_ne this

private theorem ofInt_nat (n : Nat) (h : n < 18446744073709551616) : aU64OfInt (Int.ofNat n) = UInt64.ofNat n := by
  have e : Int.emod (Int.ofNat n) aU64Mod = Int.ofNat n :=
    Int.emod_eq_of_lt (Int.natCast_nonneg n) (by unfold aU64Mod; simp only [Int.ofNat_eq_natCast]; omega)
  simp only [aU64OfInt, e]; rfl

private theorem load (s : List UInt8) (i : Nat) (h : i + 8 <= s.length) (hs : s.length < 1152921504606846975) :
    aBytesU64At (AVal.str s) (AVal.int i) = AVal.int (Int.ofNat (aLeNat ((s.drop i).take 8))) := by
  have g : ((i : Int) < 0 \/ s.length < i + 8) = False := by simp; omega
  simp only [aBytesU64At, aBytesLoad, isFix (by omega : i < 1152921504606846976), Bool.not_true, Bool.false_eq_true,
    reduceIte, Int.toNat_natCast, g]

private theorem four (xs : List UInt8) (h : xs.length = 4) :
    Exists fun b0 => Exists fun b1 => Exists fun b2 => Exists fun b3 => xs = [b0, b1, b2, b3] := by
  match xs, h with
  | [b0, b1, b2, b3], _ => exact .intro b0 (.intro b1 (.intro b2 (.intro b3 rfl)))

/-- Four bytes followed by the zeros that a 32-bit load leaves in the upper half of the word. -/
private def pad (xs : List UInt8) : List UInt8 := xs ++ [0, 0, 0, 0]

private theorem pad_len (xs : List UInt8) (h : xs.length = 4) : (pad xs).length = 8 := by
  rw [pad, List.length_append, h]; rfl

private theorem pad_le (xs : List UInt8) (h : xs.length = 4) : aLeNat (pad xs) = aLeNat xs := by
  cases four xs h with | intro b0 h => cases h with | intro b1 h => cases h with | intro b2 h =>
  cases h with | intro b3 h =>
    subst h
    have z : (0 : UInt8).toNat = 0 := rfl
    simp only [pad, List.cons_append, List.nil_append, aLeNat, z]

private theorem pad_be (xs : List UInt8) (h : xs.length = 4) : beNat (pad xs) = beNat xs * 4294967296 := by
  cases four xs h with | intro b0 h => cases h with | intro b1 h => cases h with | intro b2 h =>
  cases h with | intro b3 h =>
    subst h
    have z : (0 : UInt8).toNat = 0 := rfl
    simp only [pad, List.cons_append, List.nil_append, beNat, List.length_cons, List.length_nil, Nat.zero_add,
      Nat.reduceAdd, Nat.reducePow, z]
    omega

private theorem quad_lt (xs : List UInt8) (h : xs.length = 4) : aLeNat xs < 4294967296 := by
  cases four xs h with | intro b0 h => cases h with | intro b1 h => cases h with | intro b2 h =>
  cases h with | intro b3 h =>
    subst h
    have h0 := alien_u8_toNat_lt b0
    have h1 := alien_u8_toNat_lt b1
    have h2 := alien_u8_toNat_lt b2
    have h3 := alien_u8_toNat_lt b3
    simp only [aLeNat]; omega

/-- Four loaded bytes, swapped and moved down, give their big-endian value. -/
private theorem quad_swap (xs : List UInt8) (h : xs.length = 4) :
    aU64Shr (aU64Bswap (AVal.int (Int.ofNat (aLeNat xs)))) (AVal.int 32) = AVal.int (Int.ofNat (beNat xs)) := by
  have w := word_swap (pad xs) (pad_len xs h)
  have n : aU64OfInt (Int.ofNat (aLeNat xs)) = word (pad xs) := by
    rw [<- pad_le xs h]; exact ofInt_nat _ (le_lt (pad xs) (pad_len xs h))
  have k : (aU64OfInt 32 &&& 63).toNat % 64 = 32 := by decide
  simp only [aU64Bswap, aU64Shr, aU64Val, n]
  rw [ofInt_nat _ (alien_u64_toNat_lt _), UInt64.ofNat_toNat, UInt64.toNat_shiftRight, w, k, pad_be xs h,
    Nat.shiftRight_eq_div_pow]
  congr 2; omega

private theorem quad_eq (xs ys : List UInt8) (hx : xs.length = 4) (hy : ys.length = 4) :
    decide (aLeNat xs = aLeNat ys) = decide (xs = ys) := by
  refine decide_eq_decide.mpr (Iff.intro (fun e => ?_) (fun e => by rw [e]))
  have w : word (pad xs) = word (pad ys) := by simp only [word, pad_le xs hx, pad_le ys hy, e]
  have b : beNat (pad xs) = beNat (pad ys) := by
    rw [<- word_swap _ (pad_len xs hx), <- word_swap _ (pad_len ys hy), w]
  exact be_inj xs ys (by omega) (by rw [pad_be xs hx, pad_be ys hy] at b; omega)

private theorem load4 (s : List UInt8) (i : Nat) (h : i + 4 <= s.length) (hs : s.length < 1152921504606846975) :
    aBytesU32At (AVal.str s) (AVal.int i) = AVal.int (Int.ofNat (aLeNat ((s.drop i).take 4))) := by
  have g : ((i : Int) < 0 \/ s.length < i + 4) = False := by simp; omega
  simp only [aBytesU32At, aBytesLoad, isFix (by omega : i < 1152921504606846976), Bool.not_true, Bool.false_eq_true,
    reduceIte, Int.toNat_natCast, g]

private theorem split4 (s : List UInt8) (i : Nat) : s.drop i = (s.drop i).take 4 ++ s.drop (i + 4) := by
  rw [<- List.drop_drop, List.take_append_drop]

private theorem le_n {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a <= b)) := by
  simp only [aFxLe, isFix ha, isFix hb, Bool.and_self, reduceIte]
  congr 1; exact decide_eq_decide.mpr (by omega)

private theorem ge_n {a b : Nat} (ha : a < 1152921504606846976) (hb : b < 1152921504606846976) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (b <= a)) := by
  simp only [aFxGe, isFix ha, isFix hb, Bool.and_self, reduceIte]
  congr 1; exact decide_eq_decide.mpr (by omega)

/-- The tail loop compares the remaining suffixes, four bytes at a time and then one by one. -/
private theorem tail_value (a b : List UInt8) (i lim fuel : Nat) (ha : a.length < 1152921504606846900)
    (hb : b.length < 1152921504606846900) (hl : lim = min a.length b.length) (h1 : i <= lim)
    (hf : a.length - i < fuel) :
    acr_crdt_str_lt_tail fuel (AVal.str a) (AVal.str b) (AVal.int i) (AVal.int lim) (AVal.int a.length)
      (AVal.int b.length) = aBool (lexLt (a.drop i) (b.drop i)) := by
  induction fuel generalizing i with
  | zero => omega
  | succ f ih =>
    have e1 : (AVal.int 1) = AVal.int ((1 : Nat) : Int) := rfl
    have e4 : (AVal.int 4) = AVal.int ((4 : Nat) : Int) := rfl
    simp only [acr_crdt_str_lt_tail, aIsStr, aGuardTy, aGuard, reduceIte, in61 (by omega : i < 1152921504606846976),
      in61 (by omega : lim < 1152921504606846976), in61 (by omega : a.length < 1152921504606846976),
      in61 (by omega : b.length < 1152921504606846976), e4, add_n (by omega : i + 4 < 1152921504606846976),
      le_n (by omega : i + 4 < 1152921504606846976) (by omega : lim < 1152921504606846976),
      ge_n (by omega : i < 1152921504606846976) (by omega : lim < 1152921504606846976),
      lt_n (by omega : a.length < 1152921504606846976) (by omega : b.length < 1152921504606846976), truth_b,
      decide_eq_true_eq]
    by_cases p : i + 4 <= lim
    case pos =>
      have lx : ((a.drop i).take 4).length = 4 := by rw [List.length_take, List.length_drop]; omega
      have ly : ((b.drop i).take 4).length = 4 := by rw [List.length_take, List.length_drop]; omega
      have bl := lex_block ((a.drop i).take 4) ((b.drop i).take 4) (a.drop (i + 4)) (b.drop (i + 4)) (by omega)
      rw [<- split4, <- split4] at bl
      simp only [p, reduceIte, load4 a i (by omega) (by omega), load4 b i (by omega) (by omega),
        ih (i + 4) (by omega) (by omega)]
      rw [bl]
      generalize (a.drop i).take 4 = xs at *
      generalize (b.drop i).take 4 = ys at *
      have qx := quad_lt xs lx
      have qy := quad_lt ys ly
      have be4 : forall zs : List UInt8, zs.length = 4 -> beNat zs < 4294967296 := fun zs hz => by
        have w := pad_be zs hz
        have u := word_swap (pad zs) (pad_len zs hz)
        have v := alien_u64_toNat_lt (aU64BswapU (word (pad zs)))
        omega
      have cx : aU64OfInt (Int.ofNat (beNat xs)) = UInt64.ofNat (beNat xs) := ofInt_nat _ (by have := be4 xs lx; omega)
      have cy : aU64OfInt (Int.ofNat (beNat ys)) = UInt64.ofNat (beNat ys) := ofInt_nat _ (by have := be4 ys ly; omega)
      have nx : (UInt64.ofNat (beNat xs)).toNat = beNat xs := by
        rw [UInt64.toNat_ofNat']; exact Nat.mod_eq_of_lt (by have := be4 xs lx; omega)
      have ny : (UInt64.ofNat (beNat ys)).toNat = beNat ys := by
        rw [UInt64.toNat_ofNat']; exact Nat.mod_eq_of_lt (by have := be4 ys ly; omega)
      have q := eq_n (a := aLeNat xs) (b := aLeNat ys) (by omega) (by omega)
      rw [quad_eq xs ys lx ly] at q
      simp only [Int.ofNat_eq_natCast] at *
      rw [q, truth_b]
      by_cases g : xs = ys
      case pos => simp only [g, decide_true, reduceIte]
      case neg =>
        have sx := quad_swap xs lx
        have sy := quad_swap ys ly
        simp only [Int.ofNat_eq_natCast] at sx sy
        simp only [g, decide_false, Bool.false_eq_true, reduceIte]
        rw [sx, sy]; simp only [aU64Lt, cx, cy, nx, ny]
    case neg =>
      simp only [p, reduceIte]
      by_cases q : lim <= i
      case pos =>
        simp only [q, reduceIte]
        by_cases r : a.length <= i
        case pos =>
          rw [List.drop_eq_nil_of_le r]
          by_cases u : b.length <= i
          case pos => rw [List.drop_eq_nil_of_le u, decide_eq_false (by omega : a.length < b.length -> False)]; rfl
          case neg => rw [drop_split b i (by omega), decide_eq_true (by omega : a.length < b.length)]; rfl
        case neg =>
          rw [List.drop_eq_nil_of_le (by omega : b.length <= i),
            decide_eq_false (by omega : a.length < b.length -> False)]
          cases a.drop i <;> rfl
      case neg =>
        have ia : i < a.length := by omega
        have ib : i < b.length := by omega
        have ua := alien_u8_toNat_lt a[i]
        have ub := alien_u8_toNat_lt b[i]
        simp only [q, reduceIte]
        rw [byte_at a i ia (by omega), byte_at b i ib (by omega), drop_split a i ia, drop_split b i ib]
        simp only [lt_n (by omega : (a[i]).toNat < 1152921504606846976) (by omega : (b[i]).toNat < 1152921504606846976),
          gt_n (by omega : (a[i]).toNat < 1152921504606846976) (by omega : (b[i]).toNat < 1152921504606846976),
          truth_b, decide_eq_true_eq, lexLt, e1, add_n (by omega : i + 1 < 1152921504606846976),
          ih (i + 1) (by omega) (by omega)]
        split; rfl
        split <;> rfl

private theorem split8 (s : List UInt8) (i : Nat) : s.drop i = (s.drop i).take 8 ++ s.drop (i + 8) := by
  rw [<- List.drop_drop, List.take_append_drop]

/-- The word loop compares the remaining suffixes, eight bytes at a time. -/
private theorem swar_value (a b : List UInt8) (i lim fuel : Nat) (ha : a.length < 1152921504606846900)
    (hb : b.length < 1152921504606846900) (hl : lim = min a.length b.length) (h3 : i <= lim)
    (hf : a.length - i + 1 < fuel) :
    acr_crdt_str_lt_swar fuel (AVal.str a) (AVal.str b) (AVal.int i) (AVal.int lim) (AVal.int a.length)
      (AVal.int b.length) = aBool (lexLt (a.drop i) (b.drop i)) := by
  induction fuel generalizing i with
  | zero => omega
  | succ f ih =>
    have e8 : (AVal.int 8) = AVal.int ((8 : Nat) : Int) := rfl
    simp only [acr_crdt_str_lt_swar, aIsStr, aGuardTy, aGuard, reduceIte, in61 (by omega : i < 1152921504606846976),
      in61 (by omega : lim < 1152921504606846976), in61 (by omega : a.length < 1152921504606846976),
      in61 (by omega : b.length < 1152921504606846976), e8, add_n (by omega : i + 8 < 1152921504606846976),
      gt_n (by omega : i + 8 < 1152921504606846976) (by omega : lim < 1152921504606846976), truth_b]
    by_cases p : lim < i + 8
    case pos =>
      simp only [p, decide_true, reduceIte]
      exact tail_value a b i lim f ha hb hl h3 (by omega)
    case neg =>
      have lx : ((a.drop i).take 8).length = 8 := by rw [List.length_take, List.length_drop]; omega
      have ly : ((b.drop i).take 8).length = 8 := by rw [List.length_take, List.length_drop]; omega
      have bl := lex_block ((a.drop i).take 8) ((b.drop i).take 8) (a.drop (i + 8)) (b.drop (i + 8)) (by omega)
      rw [<- split8, <- split8] at bl
      simp only [p, decide_false, Bool.false_eq_true, reduceIte, load a i (by omega) (by omega),
        load b i (by omega) (by omega), ih (i + 8) (by omega) (by omega)]
      rw [bl]
      generalize (a.drop i).take 8 = xs at *
      generalize (b.drop i).take 8 = ys at *
      have we := word_eq xs ys lx ly
      have sx := word_swap xs lx
      have sy := word_swap ys ly
      have nx : aU64OfInt (Int.ofNat (aLeNat xs)) = word xs := ofInt_nat _ (le_lt xs lx)
      have ny : aU64OfInt (Int.ofNat (aLeNat ys)) = word ys := ofInt_nat _ (le_lt ys ly)
      simp only [aU64Eq, aU64Lt, aU64Bswap, aU64Val, nx, ny, truth_b, we]
      rw [ofInt_nat _ (alien_u64_toNat_lt _), ofInt_nat _ (alien_u64_toNat_lt _), UInt64.ofNat_toNat,
        UInt64.ofNat_toNat, sx, sy]
      by_cases g : xs = ys
      case pos => simp only [g, decide_true, reduceIte]
      case neg => simp only [g, decide_false, Bool.false_eq_true, reduceIte]

private theorem len_n (s : List UInt8) : aLen (AVal.str s) = AVal.int ((s.length : Nat) : Int) := by
  simp [aLen]

/-- The shipped string comparison, words and tail together, is exactly the bytewise lexicographic order. -/
theorem string_order_exact (a b : List UInt8) (fuel : Nat) (ha : a.length < 1152921504606846900)
    (hb : b.length < 1152921504606846900) (hf : a.length + 1 < fuel) :
    acr_crdt_str_lt_bytes fuel (AVal.str a) (AVal.str b) = aBool (lexLt a b) := by
  have e0 : (AVal.int 0) = AVal.int ((0 : Nat) : Int) := rfl
  have e8 : (AVal.int 8) = AVal.int ((8 : Nat) : Int) := rfl
  have m : (if a.length < b.length then AVal.int (a.length : Int) else AVal.int (b.length : Int)) =
      AVal.int ((min a.length b.length : Nat) : Int) := by split <;> congr 1 <;> omega
  have ge : aFxGe (AVal.int ((min a.length b.length : Nat) : Int)) (AVal.int ((8 : Nat) : Int)) =
      aBool (decide (8 <= min a.length b.length)) := by
    simp only [aFxGe, isFix (by omega : min a.length b.length < 1152921504606846976),
      isFix (by omega : 8 < 1152921504606846976), Bool.and_self, reduceIte]
    congr 1; exact decide_eq_decide.mpr (by omega)
  simp only [acr_crdt_str_lt_bytes, aIsStr, aGuardTy, reduceIte, len_n,
    lt_n (by omega : a.length < 1152921504606846976) (by omega : b.length < 1152921504606846976), truth_b,
    decide_eq_true_eq, m, e8, ge, e0]
  split
  next => exact swar_value a b 0 _ fuel ha hb rfl (by omega) (by omega)
  next => exact tail_value a b 0 _ fuel ha hb rfl (by omega) (by omega)

/-! ## Last-writer-wins register -/

/-- A register state: value, timestamp and the replica that wrote it. -/
abbrev Reg := AlienNative.AcrCrdtLwwregister

/-- The runtime value of a register state. -/
abbrev regVal : Reg -> AVal := AlienNative.aOf_AcrCrdtLwwregister

/-- The shipped merge of two register states. -/
abbrev merge (fuel : Nat) (a b : AVal) : AVal := acr_crdt_lww_merge fuel a b

/-- A state the runtime can hold: a fixnum timestamp and strings below 2^60 - 1 bytes, with fuel to compare. -/
def Ok (fuel : Nat) (r : Reg) : Prop :=
  alienInFix61I64 r.ts /\ r.val.toList.length < 1152921504606846900 /\ r.replica.toList.length < 1152921504606846900 /\
  r.val.toList.length + 1 < fuel /\ r.replica.toList.length + 1 < fuel

/-- The order behind the merge: timestamp, then replica, then value. -/
private def regLt (a b : Reg) : Bool :=
  if a.ts.toInt < b.ts.toInt then true else if b.ts.toInt < a.ts.toInt then false
  else if a.replica.toList = b.replica.toList then lexLt a.val.toList b.val.toList
  else lexLt a.replica.toList b.replica.toList

private theorem reg_irrefl (a : Reg) : regLt a a = false := by
  unfold regLt; rw [ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_left rfl]; exact lex_irrefl _

private theorem reg_total (a b : Reg) (h1 : regLt a b = false) (h2 : regLt b a = false) : a = b := by
  unfold regLt at h1 h2
  split at h1; cases h1
  split at h1
  next g => rw [ite_eq_left g] at h2; cases h2
  next g1 g2 =>
    rw [ite_eq_right g2, ite_eq_right g1] at h2
    have t : a.ts = b.ts := Int64.toInt_inj.mp (by omega)
    by_cases r : a.replica.toList = b.replica.toList
    case pos =>
      rw [ite_eq_left r] at h1
      rw [ite_eq_left r.symm] at h2
      have v := lex_total _ _ h1 h2
      cases a; cases b
      simp only at t r v
      rw [t, Array.toList_inj.mp r, Array.toList_inj.mp v]
    case neg =>
      rw [ite_eq_right r] at h1
      rw [ite_eq_right (fun e => r e.symm)] at h2
      exact absurd (lex_total _ _ h1 h2) r

private theorem reg_trans (a b c : Reg) (h1 : regLt a b = true) (h2 : regLt b c = true) : regLt a c = true := by
  unfold regLt at h1 h2
  unfold regLt
  by_cases p : a.ts.toInt < c.ts.toInt
  case pos => rw [ite_eq_left p]
  case neg =>
    rw [ite_eq_right p]
    split at h1
    next => split at h2; omega; split at h2; cases h2; omega
    next =>
      split at h1; cases h1
      split at h2; omega
      split at h2; cases h2
      rw [ite_eq_right (by omega)]
      by_cases x : a.replica.toList = b.replica.toList
      case pos =>
        rw [ite_eq_left x] at h1
        rw [x]
        split at h2
        next y => rw [ite_eq_left y]; exact lex_trans _ _ _ h1 h2
        next y => rw [ite_eq_right y]; exact h2
      case neg =>
        rw [ite_eq_right x] at h1
        split at h2
        next y => rw [<- y, ite_eq_right x]; exact h1
        next y =>
          have t := lex_trans _ _ _ h1 h2
          have ne : a.replica.toList = c.replica.toList -> False := by
            intro e; rw [e, lex_irrefl] at t; cases t
          rw [ite_eq_right ne]; exact t

private theorem reg_shape (r : Reg) : aIsBoxedStruct "__struct_acr_crdt/lwwregister" 3 (regVal r) = true := by
  simp [regVal, AlienNative.aOf_AcrCrdtLwwregister]

private theorem reg_fields (r : Reg) (h : alienInFix61I64 r.ts) :
    acr_crdt_lwwregister_val (regVal r) = AVal.str r.val.toList /\
    acr_crdt_lwwregister_ts (regVal r) = aOfI64 r.ts /\
    acr_crdt_lwwregister_replica (regVal r) = AVal.str r.replica.toList := by
  have t : aRet61 (aOfI64 r.ts) = aOfI64 r.ts := aRet61_aOfI64 h
  refine And.intro ?_ (And.intro ?_ ?_)
  case refine_1 => simp [regVal, AlienNative.aOf_AcrCrdtLwwregister, aOfStr]
  case refine_2 =>
    rw [<- t]
    simp [-aRet61, regVal, AlienNative.aOf_AcrCrdtLwwregister, aOfStr, aOfI64]
  case refine_3 => simp [regVal, AlienNative.aOf_AcrCrdtLwwregister, aOfStr]

private theorem lt_value (fuel : Nat) (a b : Reg) (ha : Ok fuel a) (hb : Ok fuel b) :
    acr_crdt_lww_lt fuel (regVal a) (regVal b) = aBool (regLt a b) := by
  have fa := reg_fields a ha.1
  have fb := reg_fields b hb.1
  have e : aEqual (AVal.str a.replica.toList) (AVal.str b.replica.toList) =
      aBool (decide (a.replica.toList = b.replica.toList)) := by simp [aEqual]
  have e2 : aEqual (AVal.str a.val.toList) (AVal.str b.val.toList) =
      aBool (decide (a.val.toList = b.val.toList)) := by simp [aEqual]
  unfold acr_crdt_lww_lt
  simp only [reg_shape, aGuardTy, reduceIte, fa.1, fa.2.1, fa.2.2, fb.1, fb.2.1, fb.2.2, aFxLt_aOfI64 _ _ ha.1 hb.1,
    aFxGt_aOfI64 _ _ ha.1 hb.1, aTruth_aOfBool, e, e2, truth_b,
    string_order_exact _ _ fuel ha.2.1 hb.2.1 ha.2.2.2.1, string_order_exact _ _ fuel ha.2.2.1 hb.2.2.1 ha.2.2.2.2,
    aFx61Lt, aFx61Gt, decide_eq_true_eq, regLt, gt_iff_lt]
  split; rfl
  split; rfl
  split
  next =>
    split
    next g => rw [g, lex_irrefl]; rfl
    next => with_reducible rfl
  next => with_reducible rfl

private theorem merge_value (fuel : Nat) (a b : Reg) (ha : Ok fuel a) (hb : Ok fuel b) :
    merge fuel (regVal a) (regVal b) = regVal (if regLt a b = true then b else a) := by
  unfold merge acr_crdt_lww_merge
  simp only [reg_shape, aGuardTy, reduceIte, lt_value fuel a b ha hb, truth_b]
  cases regLt a b <;> simp only [Bool.false_eq_true, reduceIte, reg_shape]

/-- The merge, exactly. The state `b` wins for a later timestamp, on equal timestamps for the higher replica, and when
    the replica is the same too for the higher value. In every other case `a` stays. -/
theorem lww_merge_exact (fuel : Nat) (a b : Reg) (ha : Ok fuel a) (hb : Ok fuel b) :
    merge fuel (regVal a) (regVal b) = regVal (if a.ts.toInt < b.ts.toInt \/ (a.ts.toInt = b.ts.toInt /\
      (lexLt a.replica.toList b.replica.toList = true \/ (a.replica.toList = b.replica.toList /\
        lexLt a.val.toList b.val.toList = true))) then b else a) := by
  rw [merge_value fuel a b ha hb]
  congr 1
  unfold regLt
  by_cases h1 : a.ts.toInt < b.ts.toInt
  case pos => simp [h1]
  case neg =>
    by_cases h2 : b.ts.toInt < a.ts.toInt
    case pos =>
      have h3 : Not (a.ts.toInt = b.ts.toInt) := by omega
      simp [h1, h2, h3]
    case neg =>
      have h3 : a.ts.toInt = b.ts.toInt := by omega
      by_cases h4 : a.replica.toList = b.replica.toList
      case pos => rw [h4, lex_irrefl]; simp [h1, h2, h3]
      case neg => simp [h3, h4]

/-- Merging is commutative: two replicas that exchange states agree, whoever merges first. -/
theorem lww_merge_comm (fuel : Nat) (a b : Reg) (ha : Ok fuel a) (hb : Ok fuel b) :
    merge fuel (regVal a) (regVal b) = merge fuel (regVal b) (regVal a) := by
  rw [merge_value fuel a b ha hb, merge_value fuel b a hb ha]
  cases h1 : regLt a b <;> cases h2 : regLt b a
  case false.false => rw [reg_total a b h1 h2]
  case false.true => rfl
  case true.false => rfl
  case true.true => have := reg_trans a b a h1 h2; rw [reg_irrefl] at this; cases this

/-- Merging is associative, so the grouping of gossip rounds does not matter. -/
theorem lww_merge_assoc (fuel : Nat) (a b c : Reg) (ha : Ok fuel a) (hb : Ok fuel b) (hc : Ok fuel c) :
    merge fuel (merge fuel (regVal a) (regVal b)) (regVal c) =
      merge fuel (regVal a) (merge fuel (regVal b) (regVal c)) := by
  have hab : Ok fuel (if regLt a b = true then b else a) := by split; exact hb; exact ha
  have hbc : Ok fuel (if regLt b c = true then c else b) := by split; exact hc; exact hb
  rw [merge_value fuel a b ha hb, merge_value fuel b c hb hc, merge_value fuel _ c hab hc, merge_value fuel a _ ha hbc]
  cases h1 : regLt a b <;> cases h2 : regLt b c <;> simp only [Bool.false_eq_true, reduceIte, h1, h2]
  case false.false =>
    cases h3 : regLt a c
    case false => simp only [Bool.false_eq_true, reduceIte]
    case true =>
      exfalso
      cases h4 : regLt b a
      case false => rw [reg_total a b h1 h4, h2] at h3; cases h3
      case true => have := reg_trans b a c h4 h3; rw [h2] at this; cases this
  case true.true => rw [reg_trans a b c h1 h2]; simp only [reduceIte]

/-- Merging a state with itself changes nothing, so duplicated gossip is harmless. -/
theorem lww_merge_idem (fuel : Nat) (a : Reg) (ha : Ok fuel a) :
    merge fuel (regVal a) (regVal a) = regVal a := by
  rw [merge_value fuel a a ha ha]; split <;> rfl

/-- The merge keeps one of the two written states whole, and never the one with the older timestamp. -/
theorem lww_merge_latest (fuel : Nat) (a b : Reg) (ha : Ok fuel a) (hb : Ok fuel b) :
    Exists fun c : Reg => merge fuel (regVal a) (regVal b) = regVal c /\ (c = a \/ c = b) /\
      a.ts.toInt <= c.ts.toInt /\ b.ts.toInt <= c.ts.toInt := by
  refine Exists.intro _ (And.intro (merge_value fuel a b ha hb) ?_)
  cases h : regLt a b <;> simp only [Bool.false_eq_true, reduceIte] <;> unfold regLt at h
  case false => split at h; cases h; exact And.intro (Or.inl trivial) (by omega)
  case true =>
    split at h
    next => exact And.intro (Or.inr trivial) (by omega)
    next => split at h; cases h; exact And.intro (Or.inr trivial) (by omega)

/-! ## Counters -/

/-- The join of one counter component is the larger value, so it is commutative, associative, idempotent and
    never loses an increment. -/
theorem counter_join_exact (a b : Int64) :
    (AlienNative.acr_crdt_fx_max a b).toInt = max a.toInt b.toInt := by
  simp only [AlienNative.acr_crdt_fx_max, aFx61Gt, decide_eq_true_eq]; split <;> omega

/-- An increment adds exactly, or stops at 2^60 - 1. It never wraps to a smaller count. -/
theorem counter_add_exact (a b : Int64) (ha : 0 <= a.toInt /\ a.toInt <= 1152921504606846975)
    (hb : 0 <= b.toInt /\ b.toInt <= 1152921504606846975) :
    (AlienNative.acr_crdt_sat_add a b).toInt = min 1152921504606846975 (a.toInt + b.toInt) := by
  have fx : forall x : Int64, 0 <= x.toInt -> x.toInt <= 1152921504606846975 -> alienInFix61I64 x := by
    intro x h1 h2; unfold alienInFix61I64 alienInFix61 aFxHalf; omega
  have lc : AlienNative.acr_crdt_crdt_fx_cap.toInt = 1152921504606846975 :=
    alien_i64_ofInt_toInt (by omega) (by omega)
  have s := aFx61Sub_no_wrap AlienNative.acr_crdt_crdt_fx_cap a (fx _ (by omega) (by omega)) (fx a ha.1 ha.2)
    (by unfold alienInFix61 aFxHalf; omega)
  simp only [AlienNative.acr_crdt_sat_add, aFx61Gt, s, lc, decide_eq_true_eq]
  split
  next => rw [lc]; omega
  next => rw [aFx61Add_no_wrap a b (fx a ha.1 ha.2) (fx b hb.1 hb.2) (by unfold alienInFix61 aFxHalf; omega)]; omega

/-! ## Representation bridge

The one link to the runtime value model that the extractor leaves open. It holds for whatever the source says,
so no production fault can break it. It is private and not counted as a claim. -/

private theorem sat_add_bridge (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    acr_crdt_sat_add (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.acr_crdt_sat_add a b) := by
  have fc : alienInFix61I64 AlienNative.acr_crdt_crdt_fx_cap :=
    alien_inFix61I64_ofInt _ (by unfold aFxHalf; omega) (by unfold aFxHalf; omega)
  simp only [acr_crdt_sat_add, AlienNative.acr_crdt_sat_add, AlienNative.acr_crdt_crdt_fx_cap_aval_bridge,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, reduceIte, aFxSub_aOfI64 _ _ fc ha,
    aFxGt_aOfI64 _ _ hb (aFx61Sub_inFix61 _ _), aFxAdd_aOfI64 _ _ ha hb, aTruth_aOfBool]
  split; exact aRet61_aOfI64 fc; exact aRet61_aOfI64 (aFx61Add_inFix61 _ _)

/-! ## Counter maps

`merge-i64-maps` hands every entry of one map to `merge-i64-step`, one after the other. What follows holds for that step
and for maps of any size. The loop around it is `map-fold`, which `alien-lean` does not extract. -/

/-- The entries of a counter map: a replica id and its count. -/
abbrev Cells := List (Prod (List UInt8) Int64)

/-- The runtime map with these entries. -/
abbrev cells (l : Cells) : AVal := AVal.map (l.map fun e => (AVal.str e.1, aOfI64 e.2))

/-- What `gcounter-inc`, the merge and the decoder store: counts from 0 to 2^60 - 1, for any number of replicas. -/
def Counts (l : Cells) : Prop := forall e, List.Mem e l -> 0 <= e.2.toInt /\ e.2.toInt <= 1152921504606846975

/-- No replica has two entries, as in every runtime map. -/
def Distinct (l : Cells) : Prop := List.Nodup (l.map Prod.fst)

/-- The count of a replica as the shipped code reads it, with `get-or` and 0 for an unknown replica. -/
def count (m : AVal) (r : List UInt8) : Int :=
  match aMapGetOr m (AVal.str r) (AVal.int 0) with | AVal.int n => n | _ => -1

/-- One step of the shipped merge: entry `(k, v)` of one map goes into the other map. -/
abbrev mergeStep (m : AVal) (k : List UInt8) (v : Int64) : AVal := acr_crdt_merge_i64_step m (AVal.str k) (aOfI64 v)

private theorem fix_of {x : Int64} (h : 0 <= x.toInt /\ x.toInt <= 1152921504606846975) : alienInFix61I64 x := by
  unfold alienInFix61I64 alienInFix61 aFxHalf; omega

private theorem key_eq (a b : List UInt8) : aKeyEq (AVal.str a) (AVal.str b) = decide (a = b) := by simp

private theorem guard_map (l : List (Prod AVal AVal)) (x v : AVal) :
    aGuardTy (aIsMap (AVal.map l)) x v = v := by
  simp only [aIsMap, aGuardTy, reduceIte]

private theorem guard_str (k : List UInt8) (x v : AVal) : aGuardTy (aIsStr (AVal.str k)) x v = v := by
  simp only [aIsStr, aGuardTy, reduceIte]

private theorem no_tag (k : List UInt8) (l : List (Prod AVal AVal)) :
    aMapAnyDataTagCmp (AVal.str k) l = false := aMapAnyDataTagCmp_str k l

private theorem get_cells (l : Cells) (h : Counts l) (r : List UInt8) :
    Exists fun x : Int64 => aMapGetOr (cells l) (AVal.str r) (AVal.int 0) = aOfI64 x /\
      count (cells l) r = x.toInt /\ 0 <= x.toInt /\ x.toInt <= 1152921504606846975 := by
  have e : Exists fun x : Int64 => aMapGetOr (cells l) (AVal.str r) (AVal.int 0) = aOfI64 x /\
      0 <= x.toInt /\ x.toInt <= 1152921504606846975 := by
    simp only [cells, aMapGetOr, aHasNaN, no_tag, Bool.false_eq_true, reduceIte]
    induction l with
    | nil => exact Exists.intro 0 (And.intro rfl (by decide))
    | cons a t ih =>
      simp only [List.map_cons, aMapGetOrList, key_eq, decide_eq_true_eq]
      split
      next => exact Exists.intro a.2 (And.intro rfl (h a (List.Mem.head _)))
      next => exact ih fun e m => h e (List.Mem.tail _ m)
  exact e.elim fun x hx => Exists.intro x (And.intro hx.1 (And.intro (by unfold count; rw [hx.1]; rfl) hx.2))

private theorem remove_cells (k : List UInt8) (l : Cells) :
    aMapRemoveList (AVal.str k) (l.map fun e => (AVal.str e.1, aOfI64 e.2)) =
      (l.filter fun e => !decide (k = e.1)).map fun e => (AVal.str e.1, aOfI64 e.2) := by
  induction l with
  | nil => rfl
  | cons a t ih =>
    simp only [List.map_cons, aMapRemoveList, key_eq, decide_eq_true_eq, List.filter_cons, Bool.not_eq_true',
      decide_eq_false_iff_not, ih]
    split <;> rfl

private theorem disjoint_keys {k r : List UInt8} (h : r = k -> False) : aKeysDisjoint (AVal.str k) (AVal.str r) := by
  refine And.intro (by rw [key_eq]; exact decide_eq_false h) ?_
  intro key hk
  cases key <;> simp only [aKeyEq, aValEq, Bool.false_eq_true, decide_eq_true_eq] at hk
  rw [key_eq]; exact decide_eq_false fun e => h (e.trans hk.symm)

/-- Writing a count for `k` keeps the map a counter map and changes no other replica. -/
private theorem put_cells (l : Cells) (h : Counts l) (k : List UInt8) (x : Int64)
    (hx : 0 <= x.toInt /\ x.toInt <= 1152921504606846975) :
    Exists fun l2 : Cells => aPut (cells l) (AVal.str k) (aOfI64 x) = cells l2 /\ (Counts l2 /\
      forall r, count (cells l2) r = if r = k then x.toInt else count (cells l) r) /\ (Distinct l -> Distinct l2) := by
  refine Exists.intro ((k, x) :: l.filter fun e => !decide (k = e.1)) (And.intro ?_ (And.intro (And.intro ?_ ?_) ?_))
  case refine_1 =>
    simp only [cells, aPut, aMapPut, aHasNaN, no_tag, Bool.false_eq_true, reduceIte, remove_cells, List.map_cons]
  case refine_2 =>
    intro e m
    cases m with
    | head => exact hx
    | tail _ m => exact h e (List.mem_filter.mp m).1
  case refine_3 =>
    intro r
    simp only [count, cells, aMapGetOr, aHasNaN, no_tag, Bool.false_eq_true, reduceIte, List.map_cons, aMapGetOrList,
      key_eq, decide_eq_true_eq]
    by_cases g : r = k
    case pos => simp only [g, reduceIte]; rfl
    case neg => simp only [g, reduceIte]; rw [<- remove_cells, aMapGetOrList_remove_ne _ _ _ _ (disjoint_keys g)]
  case refine_4 =>
    intro d
    refine List.nodup_cons.mpr (And.intro ?_ (List.Sublist.nodup (List.Sublist.map _ List.filter_sublist) d))
    intro m
    refine (List.mem_map.mp m).elim fun e he => ?_
    have g := (List.mem_filter.mp he.1).2
    simp only [he.2, decide_true, Bool.not_true, Bool.false_eq_true] at g

private theorem step_value (l : Cells) (k : List UInt8) (v : Int64) (hl : Counts l)
    (hv : 0 <= v.toInt /\ v.toInt <= 1152921504606846975) :
    Exists fun l2 : Cells => mergeStep (cells l) k v = cells l2 /\ (Counts l2 /\
      forall r, count (cells l2) r = if r = k then max (count (cells l) k) v.toInt else count (cells l) r) /\
      (Distinct l -> Distinct l2) := by
  refine (get_cells l hl k).elim fun x hx => ?_
  have j := counter_join_exact v x
  have hm : 0 <= (AlienNative.acr_crdt_fx_max v x).toInt /\
      (AlienNative.acr_crdt_fx_max v x).toInt <= 1152921504606846975 := by omega
  have e : mergeStep (cells l) k v = aGuardTy (aIsMap (if (AlienNative.acr_crdt_fx_max v x).toInt = x.toInt then cells l
      else aPut (cells l) (AVal.str k) (aOfI64 (AlienNative.acr_crdt_fx_max v x))))
      (if (AlienNative.acr_crdt_fx_max v x).toInt = x.toInt then cells l
        else aPut (cells l) (AVal.str k) (aOfI64 (AlienNative.acr_crdt_fx_max v x)))
      (if (AlienNative.acr_crdt_fx_max v x).toInt = x.toInt then cells l
        else aPut (cells l) (AVal.str k) (aOfI64 (AlienNative.acr_crdt_fx_max v x))) := by
    simp only [mergeStep, acr_crdt_merge_i64_step, guard_map, guard_str, aGuard, reduceIte, aIn61_aOfI64 (fix_of hv),
      hx.1, AlienNative.acr_crdt_fx_max_aval_bridge v x (fix_of hv) (fix_of hx.2.2),
      aFxEq_aOfI64 _ _ (fix_of hm) (fix_of hx.2.2), aTruth_aOfBool, aFx61Eq, decide_eq_true_eq]
  rw [e]
  by_cases g : (AlienNative.acr_crdt_fx_max v x).toInt = x.toInt
  case pos =>
    rw [ite_eq_left g, guard_map]
    refine Exists.intro l (And.intro rfl (And.intro (And.intro hl fun r => ?_) id))
    split
    next q => rw [q]; omega
    next => rfl
  case neg =>
    rw [ite_eq_right g]
    refine (put_cells l hl k _ hm).elim fun l2 h2 =>
      Exists.intro l2 (And.intro ?_ (And.intro (And.intro h2.2.1.1 fun r => ?_) h2.2.2))
    case refine_1 => rw [h2.1, guard_map]
    case refine_2 => rw [h2.2.1.2 r, j]; split <;> omega

/-- One step of the merge, exactly: replica `k` gets the larger of the two counts and no other replica changes. -/
theorem counter_step_exact (l : Cells) (k : List UInt8) (v : Int64) (hl : Counts l)
    (hv : 0 <= v.toInt /\ v.toInt <= 1152921504606846975) :
    Exists fun l2 : Cells => mergeStep (cells l) k v = cells l2 /\ Counts l2 /\
      forall r, count (cells l2) r = if r = k then max (count (cells l) k) v.toInt else count (cells l) r :=
  (step_value l k v hl hv).elim fun l2 h => Exists.intro l2 (And.intro h.1 h.2.1)

/-- No step lowers the count of any replica, and the merged count is never below the one that arrived. -/
theorem counter_step_never_falls (l : Cells) (k r : List UInt8) (v : Int64) (hl : Counts l)
    (hv : 0 <= v.toInt /\ v.toInt <= 1152921504606846975) :
    count (cells l) r <= count (mergeStep (cells l) k v) r /\ v.toInt <= count (mergeStep (cells l) k v) k := by
  refine (counter_step_exact l k v hl hv).elim fun l2 h => ?_
  rw [h.1, h.2.2 r, h.2.2 k]
  refine And.intro ?_ ?_
  case refine_1 => split; next q => rw [q]; omega
                   next => omega
  case refine_2 => simp only [reduceIte]; omega

/-- Two neighbouring steps can be swapped: every replica ends with the same count. -/
theorem counter_step_order (l : Cells) (j k : List UInt8) (v w : Int64) (hl : Counts l)
    (hv : 0 <= v.toInt /\ v.toInt <= 1152921504606846975) (hw : 0 <= w.toInt /\ w.toInt <= 1152921504606846975)
    (r : List UInt8) :
    count (mergeStep (mergeStep (cells l) j v) k w) r = count (mergeStep (mergeStep (cells l) k w) j v) r := by
  refine (counter_step_exact l j v hl hv).elim fun a ha => ?_
  refine (counter_step_exact l k w hl hw).elim fun b hb => ?_
  refine (counter_step_exact a k w ha.2.1 hw).elim fun c hc => ?_
  refine (counter_step_exact b j v hb.2.1 hv).elim fun d hd => ?_
  rw [ha.1, hb.1, hc.1, hd.1, hc.2.2, hd.2.2, ha.2.2, ha.2.2, hb.2.2, hb.2.2]
  by_cases p : r = j
  case pos =>
    subst p
    by_cases q : r = k
    case pos => subst q; simp only [reduceIte]; omega
    case neg => simp only [q, reduceIte]
  case neg =>
    by_cases q : r = k
    case pos => subst q; simp only [p, reduceIte]
    case neg => simp only [p, q, reduceIte]

/-- An entry that is not newer than the stored count leaves the map as it is, so a repeated or late step is harmless. -/
theorem counter_step_stale (l : Cells) (k : List UInt8) (v : Int64) (hl : Counts l)
    (hv : 0 <= v.toInt /\ v.toInt <= count (cells l) k) : mergeStep (cells l) k v = cells l := by
  refine (get_cells l hl k).elim fun x hx => ?_
  have j := counter_join_exact v x
  have hv2 : 0 <= v.toInt /\ v.toInt <= 1152921504606846975 := by omega
  have e : AlienNative.acr_crdt_fx_max v x = x := Int64.toInt_inj.mp (by omega)
  simp only [mergeStep, acr_crdt_merge_i64_step, aIsStr, aIsMap, aGuardTy, aGuard, reduceIte,
    aIn61_aOfI64 (fix_of hv2), hx.1, AlienNative.acr_crdt_fx_max_aval_bridge v x (fix_of hv2) (fix_of hx.2.2), e,
    aFxEq_aOfI64 _ _ (fix_of hx.2.2) (fix_of hx.2.2), aTruth_aOfBool, aFx61Eq, decide_true]

/-! ## Folding the counter step

`mergeFold` runs the extracted step over a list, one entry after the other. The list is any list of valid entries, so
its order is whatever the runtime chooses. That `map-fold` visits each entry of the map once, which is what would make
`mergeFold` the shipped loop, is not proved. -/

/-- The extracted step, run over a list of entries. -/
abbrev mergeFold (m : AVal) (es : Cells) : AVal := es.foldl (fun m e => mergeStep m e.1 e.2) m

private theorem fold_value (es : Cells) (l : Cells) (hl : Counts l) (he : Counts es) :
    Exists fun l2 : Cells => mergeFold (cells l) es = cells l2 /\ (Counts l2 /\ forall r,
      count (cells l) r <= count (cells l2) r /\
      (forall v, List.Mem (r, v) es -> v.toInt <= count (cells l2) r) /\
      (count (cells l2) r = count (cells l) r \/
        Exists fun v => List.Mem (r, v) es /\ count (cells l2) r = v.toInt)) /\ (Distinct l -> Distinct l2) := by
  induction es generalizing l with
  | nil =>
    refine Exists.intro l (And.intro rfl (And.intro (And.intro hl fun r => ?_) id))
    exact And.intro (Int.le_refl _) (And.intro (fun v m => by cases m) (Or.inl rfl))
  | cons e t ih =>
    refine (step_value l e.1 e.2 hl (he e (List.Mem.head _))).elim fun a ha => ?_
    refine (ih a ha.2.1.1 fun x m => he x (List.Mem.tail _ m)).elim fun b hb => ?_
    refine Exists.intro b (And.intro ?_ (And.intro (And.intro hb.2.1.1 fun r => ?_) fun d => hb.2.2 (ha.2.2 d)))
    case refine_1 => simp only [mergeFold, List.foldl_cons]; rw [ha.1]; exact hb.1
    case refine_2 =>
      have s := ha.2.1.2 r
      have q := hb.2.1.2 r
      refine And.intro ?_ (And.intro ?_ ?_)
      case refine_1 =>
        refine Int.le_trans ?_ q.1
        clear q hb
        split at s
        next g => rw [<- g] at s; omega
        next => omega
      case refine_2 =>
        intro v m
        cases m with
        | head =>
          refine Int.le_trans ?_ q.1
          clear q hb
          simp only [reduceIte] at s; omega
        | tail _ m => exact q.2.1 v m
      case refine_3 =>
        cases q.2.2 with
        | inr w => exact Or.inr (w.elim fun v h => Exists.intro v (And.intro (List.Mem.tail _ h.1) h.2))
        | inl w =>
          by_cases g : r = e.1
          case neg => rw [ite_eq_right g] at s; exact Or.inl (w.trans s)
          case pos =>
            rw [ite_eq_left g, <- g] at s
            clear q hb
            by_cases n : e.2.toInt <= count (cells l) r
            case pos => exact Or.inl (by omega)
            case neg => exact Or.inr (Exists.intro e.2 (And.intro (by rw [g]; exact List.Mem.head _) (by omega)))

/-- Any number of steps, exactly: the count of a replica ends as the maximum of its start value and all its entries. It
    is at least each of them, and it is one of them. -/
theorem counter_fold_exact (l es : Cells) (hl : Counts l) (he : Counts es) :
    Exists fun l2 : Cells => mergeFold (cells l) es = cells l2 /\ Counts l2 /\ forall r,
      count (cells l) r <= count (cells l2) r /\
      (forall v, List.Mem (r, v) es -> v.toInt <= count (cells l2) r) /\
      (count (cells l2) r = count (cells l) r \/
        Exists fun v => List.Mem (r, v) es /\ count (cells l2) r = v.toInt) :=
  (fold_value es l hl he).elim fun l2 h => Exists.intro l2 (And.intro h.1 h.2.1)

/-- Two lists with the same entries give the same counts. Neither the order of the entries nor a repetition matters. -/
theorem counter_fold_same_entries (l es fs : Cells) (hl : Counts l) (he : Counts es)
    (same : forall e, List.Mem e es <-> List.Mem e fs) (r : List UInt8) :
    count (mergeFold (cells l) es) r = count (mergeFold (cells l) fs) r := by
  refine (fold_value es l hl he).elim fun a ha => ?_
  refine (fold_value fs l hl fun e m => he e ((same e).2 m)).elim fun b hb => ?_
  rw [ha.1, hb.1]
  have p := ha.2.1.2 r
  have q := hb.2.1.2 r
  refine Int.le_antisymm ?_ ?_
  case refine_1 =>
    cases p.2.2 with
    | inl w => omega
    | inr w => exact w.elim fun v h => by have := q.2.1 v ((same _).1 h.1); omega
  case refine_2 =>
    cases q.2.2 with
    | inl w => omega
    | inr w => exact w.elim fun v h => by have := p.2.1 v ((same _).2 h.1); omega

private theorem count_entry (l : Cells) (d : Distinct l) (r : List UInt8) :
    (forall v, List.Mem (r, v) l -> count (cells l) r = v.toInt) /\
    (count (cells l) r = 0 \/ Exists fun v => List.Mem (r, v) l /\ count (cells l) r = v.toInt) := by
  induction l with
  | nil => exact And.intro (fun v m => by cases m) (Or.inl (by simp [count, cells]))
  | cons a t ih =>
    have d2 := List.nodup_cons.mp d
    have i := ih d2.2
    have e : count (cells (a :: t)) r = if r = a.1 then a.2.toInt else count (cells t) r := by
      simp only [count, cells, aMapGetOr, aHasNaN, no_tag, Bool.false_eq_true, reduceIte, List.map_cons,
        aMapGetOrList, key_eq, decide_eq_true_eq]
      by_cases g : r = a.1 <;> simp only [g, reduceIte] <;> rfl
    rw [e]
    by_cases g : r = a.1
    case pos =>
      rw [ite_eq_left g]
      refine And.intro ?_ (Or.inr (Exists.intro a.2 (And.intro (by rw [g]; exact List.Mem.head _) rfl)))
      intro v m
      cases m with
      | head => rfl
      | tail _ m => exact absurd (List.mem_map.mpr (Exists.intro (r, v) (And.intro m g))) d2.1
    case neg =>
      rw [ite_eq_right g]
      refine And.intro ?_ (i.2.imp id fun w => w.elim fun v h => Exists.intro v (And.intro (List.Mem.tail _ h.1) h.2))
      intro v m
      cases m with
      | head => exact absurd rfl g
      | tail _ m => exact i.1 v m

private theorem fold_max (a b : Cells) (ha : Counts a) (hb : Counts b) (db : Distinct b) (r : List UInt8) :
    count (mergeFold (cells a) b) r = max (count (cells a) r) (count (cells b) r) := by
  refine (fold_value b a ha hb).elim fun l2 h => ?_
  rw [h.1]
  have p := h.2.1.2 r
  have c := count_entry b db r
  have z := get_cells a ha r
  have hz : 0 <= count (cells a) r := z.elim fun x hx => by omega
  have low : count (cells b) r <= count (cells l2) r := by
    cases c.2 with
    | inl w => omega
    | inr w => exact w.elim fun v m => by have := p.2.1 v m.1; omega
  cases p.2.2 with
  | inl w => omega
  | inr w => exact w.elim fun v m => by have := c.1 v m.1; omega

/-- Running the step over the entries of one map gives the pointwise maximum of the two maps, whichever of them is the
    start, and again a map without repeated replicas. So these results can be merged further, in any grouping. -/
theorem counter_fold_pointwise_max (a b : Cells) (ha : Counts a) (hb : Counts b) (da : Distinct a) (db : Distinct b) :
    (Exists fun l2 : Cells => mergeFold (cells a) b = cells l2 /\ Counts l2 /\ Distinct l2) /\ forall r,
      count (mergeFold (cells a) b) r = max (count (cells a) r) (count (cells b) r) /\
      count (mergeFold (cells b) a) r = max (count (cells a) r) (count (cells b) r) := by
  refine And.intro ?_ fun r => And.intro (fold_max a b ha hb db r) ?_
  case refine_1 =>
    exact (fold_value b a ha hb).elim fun l2 h => Exists.intro l2 (And.intro h.1 (And.intro h.2.1.1 (h.2.2 da)))
  case refine_2 => rw [fold_max b a hb ha da r, Int.max_comm]

/-! ## Increments -/

/-- A grow-only counter state. -/
abbrev counter (l : Cells) : AVal := acr_crdt_make_gcounter (cells l)

private theorem guard_counter (l : Cells) (x v : AVal) :
    aGuardTy (aIsBoxedStruct "__struct_acr_crdt/gcounter" 1 (counter l)) x v = v := by
  simp only [counter, acr_crdt_make_gcounter, guard_map]; simp

private theorem counter_field (l : Cells) : acr_crdt_gcounter_counts (counter l) = cells l := by
  simp only [counter, acr_crdt_make_gcounter, guard_map]; simp

/-- An increment, exactly: replica `r` gains `d`, or stops at 2^60 - 1, and no other replica changes. An increment
    that is not positive changes nothing. -/
theorem increment_exact (l : Cells) (r : List UInt8) (d : Int64) (hl : Counts l) (hd : alienInFix61I64 d) :
    Exists fun l2 : Cells => acr_crdt_gcounter_inc (counter l) (AVal.str r) (aOfI64 d) = counter l2 /\ Counts l2 /\
      forall q, count (cells l2) q = if q = r /\ 0 < d.toInt then min 1152921504606846975 (count (cells l) r + d.toInt)
        else count (cells l) q := by
  have f0 : alienInFix61I64 0 := by unfold alienInFix61I64 alienInFix61; decide
  have z : AVal.int 0 = aOfI64 0 := rfl
  have z2 : (0 : Int64).toInt = 0 := by decide
  by_cases g : d.toInt <= 0
  case pos =>
    refine Exists.intro l (And.intro ?_ (And.intro hl fun q => by rw [ite_eq_right (by omega)]))
    simp only [acr_crdt_gcounter_inc, guard_counter, guard_str, aGuard, reduceIte, aIn61_aOfI64 hd, z,
      aFxLe_aOfI64 _ _ hd f0, aTruth_aOfBool, aFx61Le, z2, g, decide_true]
  case neg =>
    refine (get_cells l hl r).elim fun x hx => ?_
    have j := counter_add_exact x d hx.2.2 (by unfold alienInFix61I64 alienInFix61 aFxHalf at hd; omega)
    refine (put_cells l hl r (AlienNative.acr_crdt_sat_add x d) (by omega)).elim fun l2 h2 => ?_
    refine Exists.intro l2 (And.intro ?_ (And.intro h2.2.1.1 fun q => ?_))
    case refine_1 =>
      simp only [acr_crdt_gcounter_inc, guard_counter, guard_str, counter_field, aGuard, reduceIte, aIn61_aOfI64 hd,
        z, aFxLe_aOfI64 _ _ hd f0, aTruth_aOfBool, aFx61Le, z2, g, decide_false, Bool.false_eq_true]
      rw [<- z, hx.1, sat_add_bridge x d (fix_of hx.2.2) hd, h2.1, guard_counter]
    case refine_2 =>
      rw [h2.2.1.2 q, j, hx.2.1]
      by_cases p : q = r
      case pos => subst p; rw [ite_eq_left rfl, ite_eq_left (And.intro rfl (by omega))]
      case neg => rw [ite_eq_right p, ite_eq_right (fun e => p e.1)]

/-! ## Dot sets and tombstones

The same for `union-bool-step`, with which `union-bool-maps` joins the tombstones and the dots of one element. -/

/-- The runtime set of these dots. Every shipped set maps its members to `t`. -/
abbrev dots (l : List (List UInt8)) : AVal := AVal.map (l.map fun d => (AVal.str d, aTrue))

/-- One step of the shipped set union, with the value that the shipped sets hold. -/
abbrev unionStep (m : AVal) (d : List UInt8) : AVal := acr_crdt_union_bool_step m (AVal.str d) aTrue

private theorem has_dots (l : List (List UInt8)) (d : List UInt8) :
    aMapHas (dots l) (AVal.str d) = aBool (decide (Membership.mem l d)) := by
  simp only [dots, aMapHas, aHasNaN, no_tag, Bool.false_eq_true, reduceIte]
  congr 1
  induction l with
  | nil => rfl
  | cons a t ih =>
    have e : Membership.mem (a :: t) d <-> d = a \/ Membership.mem t d := List.mem_cons
    simp only [List.map_cons, aMapHasList, key_eq, decide_eq_true_eq, ih, decide_eq_decide.mpr e]
    by_cases g : d = a <;> simp [g]

/-- Whether the shipped `has` finds a dot. -/
abbrev holds (m : AVal) (d : List UInt8) : Prop := aTruth (aMapHas m (AVal.str d)) = true

private theorem union_value (l : List (List UInt8)) (d : List UInt8) :
    unionStep (dots l) d = if Membership.mem l d then dots l else dots (d :: l) := by
  have r : forall t : List (List UInt8), (Membership.mem t d -> False) ->
      aMapRemoveList (AVal.str d) (t.map fun d => (AVal.str d, aTrue)) = t.map fun d => (AVal.str d, aTrue) := by
    intro t
    induction t with
    | nil => intro _; rfl
    | cons a t ih =>
      intro n
      have na : Not (d = a) := fun e => n (by rw [e]; exact List.Mem.head _)
      simp only [List.map_cons, aMapRemoveList, key_eq, decide_eq_true_eq, na, reduceIte,
        ih (fun m => n (List.Mem.tail _ m))]
  simp only [unionStep, acr_crdt_union_bool_step, guard_map, guard_str, has_dots, aTruth_aBool, decide_eq_true_eq]
  by_cases g : Membership.mem l d
  case pos => rw [ite_eq_left g, ite_eq_left g, guard_map]
  case neg =>
    rw [ite_eq_right g, ite_eq_right g]
    simp only [aPut, aMapPut, aHasNaN, no_tag, Bool.false_eq_true, reduceIte, r l g]
    rw [guard_map, dots, List.map_cons]

/-- One step of the union, exactly: the set holds the new dot and every dot it held before, and nothing else. A
    tombstone is therefore never lost. -/
theorem union_step_exact (l : List (List UInt8)) (d : List UInt8) :
    Exists fun l2 : List (List UInt8) => unionStep (dots l) d = dots l2 /\
      forall e, holds (dots l2) e <-> e = d \/ holds (dots l) e := by
  have mem : forall (t : List (List UInt8)) e, holds (dots t) e <-> Membership.mem t e := by
    intro t e; simp only [holds, has_dots, aTruth_aBool, decide_eq_true_eq]
  rw [union_value]
  by_cases g : Membership.mem l d
  case pos =>
    rw [ite_eq_left g]
    refine Exists.intro l (And.intro rfl fun e => Iff.intro Or.inr fun h => h.elim (fun q => ?_) id)
    rw [q, mem]; exact g
  case neg =>
    rw [ite_eq_right g]
    refine Exists.intro (d :: l) (And.intro rfl fun e => ?_)
    rw [mem, mem]; exact List.mem_cons

/-- Two dots can arrive in either order: the sets hold the same dots. -/
theorem union_step_order (l : List (List UInt8)) (c d e : List UInt8) :
    holds (unionStep (unionStep (dots l) c) d) e <-> holds (unionStep (unionStep (dots l) d) c) e := by
  refine (union_step_exact l c).elim fun a ha => (union_step_exact l d).elim fun b hb => ?_
  refine (union_step_exact a d).elim fun p hp => (union_step_exact b c).elim fun q hq => ?_
  rw [ha.1, hb.1, hp.1, hq.1, hp.2, hq.2, ha.2, hb.2]
  exact or_left_comm

/-- A dot that is already there leaves the set as it is, so a repeated step is harmless. -/
theorem union_step_present (l : List (List UInt8)) (d : List UInt8) (h : holds (dots l) d) :
    unionStep (dots l) d = dots l := by
  rw [union_value]
  simp only [holds, has_dots, aTruth_aBool, decide_eq_true_eq] at h
  exact ite_eq_left h

/-- The union step, run over any list of dots, gives the union of the two sets. Neither the order of the dots, nor a
    repetition, nor which of the two sets is the start matters. As for the counters, it is not proved that `map-fold`
    visits each dot of a set once. -/
theorem union_fold_exact (l ds : List (List UInt8)) :
    Exists fun l2 : List (List UInt8) => ds.foldl unionStep (dots l) = dots l2 /\
      forall e, holds (dots l2) e <-> holds (dots l) e \/ holds (dots ds) e := by
  have mem : forall (t : List (List UInt8)) e, holds (dots t) e <-> Membership.mem t e := by
    intro t e; simp only [holds, has_dots, aTruth_aBool, decide_eq_true_eq]
  induction ds generalizing l with
  | nil =>
    refine Exists.intro l (And.intro rfl fun e => Iff.intro Or.inl fun h => h.elim id fun h => ?_)
    rw [mem] at h; cases h
  | cons d t ih =>
    refine (union_step_exact l d).elim fun a ha => (ih a).elim fun b hb => Exists.intro b (And.intro ?_ fun e => ?_)
    case refine_1 => rw [List.foldl_cons, ha.1]; exact hb.1
    case refine_2 =>
      rw [hb.2, ha.2, mem (d :: t), List.mem_cons, <- mem t]
      exact Iff.intro (fun h => h.elim (fun h => h.elim (fun h => Or.inr (Or.inl h)) Or.inl) fun h => Or.inr (Or.inr h))
        fun h => h.elim (fun h => Or.inl (Or.inr h)) fun h => h.elim (fun h => Or.inl (Or.inl h)) Or.inr

end AcrCrdtProof
