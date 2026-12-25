-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/app_bind/check-acr-extraction.aln
/- Merge laws of the replicated last-writer-wins register and of the counter component join, proved over code
   extracted from `lib/acr_crdt.aln`.

   Shipped callers of the extracted functions:
   - `lww-merge`: `lww-set` and `crdt-merge`, which `lib/acr_swim.aln` runs on every gossiped state.
     The proof covers the whole of it: the timestamp order, the replica and value tie-breaks, and the
     string comparison with its 8-byte and 4-byte word steps. Equal values are kept without this
     comparison: a string that both states share is not read at all, and equal copies are compared once.
   - `fx-max`: `merge-i64-maps` stores it for every replica that both maps hold, for the counters and the OR-Set clocks.
     A write that would not change the count is skipped.
   - `sat-add`: `gcounter-inc`, `gcounter-value` and the vector-clock sum in `prep-vc-loop`.
   `bench/verify/app_bind/live_callers.sexp` pins the expression each caller uses. The gate finds the callers in `lib/`
   and `examples/` itself, and fails when one is not listed or its text changes. That is an alarm for edits. It is no
   proof that a caller acts on the answer.

   One copy remains: `str-lt-at` in `lib/acr_swim.aln` compares member names byte by byte. It orders probes, not merges.

   Not covered:
   - Gossip: scheduling, delivery, loss and membership. Convergence needs every state to arrive in the end.
   - `merge-i64-maps` itself, the OR-Set and the MV-Register. They fold over maps with `map-fold`, which
     `alien-lean` does not extract. For the counters only the join of one component is proved here, not that the fold
     visits every replica.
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

end AcrCrdtProof
