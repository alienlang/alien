-- @alien-proof: proof-of-extracted
-- @alien-extraction-check: bench/verify/ml/check-shape-extraction.aln
/- Tier A proofs for the shipped tensor shape math in `lib/ml/shape.aln` and `lib/ml/shape_fast.aln`,
   mechanically extracted by `alien-lean --typed --import-prelude` from the roots in `shape_roots.txt`.

   Scope: the claims are about the extracted `ml.shape` and `ml.shape_fast` helpers, not about every tensor view.
   `ml.tensor`, `ml.ops`, `ml.graph` and the plan lowerings call these helpers for many shapes, strides and element
   counts. Some views in `ml.tensor` compute their layout inline instead, and no theorem here covers that code:
   - `t-slice` has an inline fast path and calls `shape-slice` only when that path declines.
   - `t-unsqueeze` and `t-squeeze` insert or remove an extent and its stride directly.
   - `t-permute` calls `shape-permute`, which is not extracted.

   Reading the statements:
   - `enc` is the runtime encoding of an integer list. `Ints` admits every 61-bit list, negative entries included.
     `Valid` is the library's own acceptance condition: no negative dimension, positive product at most 2^50 - 1.
   - `f` is the recursion fuel of the extracted definitions. Each theorem holds for every fuel above a small
     multiple of the rank, so fuel never limits the claim.
   - Some fast paths compare a rank as a fixnum. Those claims assume fewer than 10^9 dimensions in total.
   - `AValModel` leaves operations on wrongly typed values uninterpreted. No claim here depends on it.

   Preconditions:
   - `checked_prod_*` and `dim_rule_*` hold for every 61-bit integer unless they state a sign. The shipped functions
     declare nonnegative arguments, which `--check-contracts` enforces, so that public contract is narrower.
   - `contiguous_iff_layout` needs every dimension to be at least 1. With a zero dimension the shipped check accepts
     any strides of the same rank, since the view has no elements.

   Fast-path agreement with the reference, on machine-integer lists:
   - `fast_numel_agrees`, `fast_valid_agrees` and `fast_contiguous_agrees` need no other shape condition.
   - `fast_strides_agrees` needs a `Valid` shape. On `(2^40 2^30)` the fast version returns strides where the
     reference raises an integer overflow.
   - `fast_broadcast_agrees`, `fast_expand_agrees` and `fast_matmul_agrees` need fewer than 10^9 entries in total.
   - `fast_reshape_agrees` needs a `Valid` source whose element count equals the fast product. It then shows that
     the reference accepts the target unchanged. It says nothing when the fast product differs or declines.
   - `fast_swap_agrees` needs shape and strides of equal rank 2 to 4 and both axes in `[0, rank)`.

   Not covered:
   - Other `ml.shape` exports: `shape-permute`, `shape-has-zero-stride-p`, `shape-rank`, `dim-nonneg`,
     `flat-offset-1d-safe`, and the scalar `matmul-*`, `flash-*`, `kv-cache-*` and `shard-*` helpers.
   - Emitted machine code, the tensor kernels that consume the results, and reads through a view whose own strides
     were already out of range.

   `check_shape_mutants.aln` refutes each public theorem on a mutated extraction of the shipped source. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import ShapeExtracted

namespace ShapeProofs
open AlienPrelude AlienTypedPrelude AlienSimp ShapeExtracted

/-- Runtime encoding of an integer list. -/
def enc : List Int → AVal
  | [] => AVal.nil
  | d :: ds => AVal.pair (AVal.int d) (enc ds)

/-- The 61-bit range that every typed `i64` value must fit. -/
def Fix (n : Int) : Prop := -1152921504606846976 ≤ n ∧ n ≤ 1152921504606846975

/-- Every entry is a machine integer; negative and huge entries are included. -/
def Ints (ds : List Int) : Prop := ∀ d ∈ ds, -1152921504606846976 ≤ d ∧ d ≤ 1152921504606846975

/-- Mathematical element count. -/
def prod : List Int → Int
  | [] => 1
  | d :: ds => d * prod ds

/-- Element count with zero dimensions left out; this is what the 2^50 limit bounds. -/
def posProd : List Int → Int
  | [] => 1
  | d :: ds => (if d = 0 then 1 else d) * posProd ds

/-- A shape the library accepts: no negative dimension, bounded positive product. -/
def Valid (ds : List Int) : Prop := (∀ d ∈ ds, 0 ≤ d) ∧ posProd ds ≤ 1125899906842623

/-- Row-major strides: each stride is the product of the dimensions to its right. -/
def suffixes : List Int → List Int
  | [] => []
  | _ :: ds => prod ds :: suffixes ds

/-- Flat offset of a multi-index. -/
def dot : List Int → List Int → Int
  | i :: is, s :: ss => i * s + dot is ss
  | _, _ => 0

/-- `is` is a legal multi-index for shape `ds`. -/
def InBounds : List Int → List Int → Prop
  | [], [] => True
  | i :: is, d :: ds => (0 ≤ i ∧ i < d) ∧ InBounds is ds
  | _, _ => False

/-- Strides match a dense row-major layout; extents of size at most one put no limit on theirs. -/
def Layout : List Int → List Int → Prop
  | [], [] => True
  | d :: ds, s :: ss => (d ≤ 1 ∨ s = prod ds) ∧ Layout ds ss
  | _, _ => False

instance (n : Int) : Decidable (Fix n) := inferInstanceAs (Decidable (_ ∧ _))
instance (ds : List Int) : Decidable (Ints ds) := inferInstanceAs (Decidable (∀ d ∈ ds, _))
instance (ds : List Int) : Decidable (Valid ds) := inferInstanceAs (Decidable (_ ∧ _))
instance decInBounds (is ds : List Int) : Decidable (InBounds is ds) :=
  match is, ds with
  | [], [] => isTrue trivial
  | _ :: is, _ :: ds => @instDecidableAnd _ _ _ (decInBounds is ds)
  | [], _ :: _ => isFalse id
  | _ :: _, [] => isFalse id
instance decLayout (ds ss : List Int) : Decidable (Layout ds ss) :=
  match ds, ss with
  | [], [] => isTrue trivial
  | _ :: ds, _ :: ss => @instDecidableAnd _ _ _ (decLayout ds ss)
  | [], _ :: _ => isFalse id
  | _ :: _, [] => isFalse id

/-! ## Support -/

@[simp] private theorem isList_nil : aIsList AVal.nil = true := rfl
@[simp] private theorem isList_pair (a b : AVal) : aIsList (AVal.pair a b) = true := rfl

@[simp] private theorem isList_enc (xs : List Int) : aIsList (enc xs) = true := by cases xs <;> rfl

@[simp] private theorem ints_enc (xs : List Int) : aPairListToInts (enc xs) = xs := by
  induction xs with
  | nil => rfl
  | cons d ds ih => simp [enc, ih]

private theorem lenAcc_enc (xs : List Int) (n : Int) : aLenAcc (enc xs) n = xs.length + n := by
  induction xs generalizing n with
  | nil => simp [enc]
  | cons d ds ih => simp only [enc, aLenAcc, ih, List.length_cons]; omega

@[simp] private theorem length_enc (xs : List Int) : aLength (enc xs) = AVal.int xs.length := by
  have h := lenAcc_enc xs 0
  cases xs with
  | nil => rfl
  | cons d ds => simp only [enc] at h; simp only [enc, aLength, h]; simp

private theorem ints_cons {d : Int} {ds : List Int} : Ints (d :: ds) ↔ Fix d ∧ Ints ds := by
  simp [Ints, Fix]

private theorem posProd_pos {ds : List Int} (h : ∀ d ∈ ds, 0 ≤ d) : 1 ≤ posProd ds := by
  induction ds with
  | nil => simp [posProd]
  | cons d ds ih =>
    have h1 := ih (fun x hx => h x (by simp [hx]))
    have h2 := h d (by simp)
    have h3 : 1 ≤ (if d = 0 then 1 else d) := by split <;> omega
    have h4 := Int.mul_le_mul h3 h1 (by omega) (by omega)
    simpa [posProd] using h4

private theorem valid_cons {d : Int} {ds : List Int} (h : Valid (d :: ds)) :
    0 ≤ d ∧ d ≤ 1125899906842623 ∧ Valid ds := by
  have h1 := posProd_pos (ds := ds) (fun x hx => h.1 x (by simp [hx]))
  have h2 := h.1 d (by simp)
  have h3 : 1 ≤ (if d = 0 then 1 else d) := by split <;> omega
  have h4 := h.2
  simp only [posProd] at h4
  have h5 : (if d = 0 then 1 else d) * 1 ≤ (if d = 0 then 1 else d) * posProd ds :=
    Int.mul_le_mul_of_nonneg_left h1 (by omega)
  have h6 : 1 * posProd ds ≤ (if d = 0 then 1 else d) * posProd ds :=
    Int.mul_le_mul_of_nonneg_right h3 (by omega)
  refine ⟨h2, ?_, fun x hx => h.1 x (by simp [hx]), by omega⟩
  by_cases hd : d = 0
  · omega
  · simp only [hd, ite_false] at h4 h5; omega

private theorem valid_ints {ds : List Int} (h : Valid ds) : Ints ds := by
  induction ds with
  | nil => simp [Ints]
  | cons d ds ih => have := valid_cons h; exact ints_cons.2 ⟨⟨by omega, by omega⟩, ih this.2.2⟩

private theorem prod_bounds {ds : List Int} (h : ∀ d ∈ ds, 0 ≤ d) : 0 ≤ prod ds ∧ prod ds ≤ posProd ds := by
  induction ds with
  | nil => simp [prod, posProd]
  | cons d ds ih =>
    have h1 := ih (fun x hx => h x (by simp [hx]))
    have h2 := h d (by simp)
    have h3 := posProd_pos (ds := ds) (fun x hx => h x (by simp [hx]))
    refine ⟨Int.mul_nonneg h2 h1.1, ?_⟩
    simp only [prod, posProd]
    split
    · next hd => subst hd; omega
    · exact Int.mul_le_mul_of_nonneg_left h1.2 h2

private theorem prod_append (xs ys : List Int) : prod (xs ++ ys) = prod xs * prod ys := by
  induction xs with
  | nil => simp [prod]
  | cons d ds ih => simp [prod, ih, Int.mul_assoc]

private theorem posProd_append (xs ys : List Int) : posProd (xs ++ ys) = posProd xs * posProd ys := by
  induction xs with
  | nil => simp [posProd]
  | cons d ds ih => simp [posProd, ih, Int.mul_assoc]

/-! ## Overflow-safe products -/

/-- The checked product, characterized on the whole machine-integer domain. -/
private theorem bounded_eq {a b : Int} (ha : Fix a) (hb : Fix b) :
    ml_shape_bounded_dim_prod (AVal.int a) (AVal.int b) =
      AVal.int (if 0 < a ∧ 0 < b ∧ a * b ≤ 1125899906842623 then a * b else 0) := by
  obtain ⟨a1, a2⟩ := ha
  obtain ⟨b1, b2⟩ := hb
  by_cases h1 : a ≤ 0
  · have : ¬ 0 < a := by omega
    simp [ml_shape_bounded_dim_prod, a1, a2, b1, b2, h1, this]
  by_cases h2 : b ≤ 0
  · have : ¬ 0 < b := by omega
    simp [ml_shape_bounded_dim_prod, a1, a2, b1, b2, h1, h2, this]
  have pa : 0 < a := by omega
  have pb : 0 < b := by omega
  have ha' : a * 1 ≤ a * b := Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
  have hb' : 1 * b ≤ a * b := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
  have hdiv : a ≤ Int.fdiv 1125899906842623 b ↔ a * b ≤ 1125899906842623 := by
    rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega)]; exact Int.le_ediv_iff_mul_le pb
  have hb0 : b ≠ 0 := by omega
  by_cases h3 : a * b ≤ 1125899906842623
  · have e1 : ¬ 1125899906842623 < a := by omega
    have e2 : ¬ 1125899906842623 < b := by omega
    have e3 : ¬ Int.fdiv 1125899906842623 b < a := by have := hdiv.2 h3; omega
    have e4 : ¬ a * b < 0 := by omega
    have e5 : ¬ 1125899906842623 < a * b := by omega
    have e6 : -1152921504606846976 ≤ a * b := by omega
    have e7 : a * b ≤ 1152921504606846975 := by omega
    simp [ml_shape_bounded_dim_prod, a1, a2, b1, b2, h1, h2, h3, pa, pb, hb0, e1, e2, e3, e4, e5, e6, e7]
  · have e3 : Int.fdiv 1125899906842623 b < a := by
      have : ¬ a ≤ Int.fdiv 1125899906842623 b := fun h => h3 (hdiv.1 h)
      omega
    by_cases e1 : 1125899906842623 < a <;> by_cases e2 : 1125899906842623 < b <;>
      simp [ml_shape_bounded_dim_prod, a1, a2, b1, b2, h1, h2, h3, hb0, e1, e2, e3]

variable [AValModel]

private theorem rev_enc (xs acc : List Int) (f : Nat) (hf : xs.length < f) :
    ml_shape_rev_ints f (enc xs) (enc acc) = enc (xs.reverse ++ acc) := by
  induction xs generalizing acc f with
  | nil => obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
           simp [-aIsList, ml_shape_rev_ints, enc]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have := ih (d :: acc) f (by simpa using hf)
    simp only [enc] at this
    simp [-aIsList, ml_shape_rev_ints, enc, this]

private theorem rev_enc_nil (xs : List Int) (f : Nat) (hf : xs.length < f) :
    ml_shape_rev_ints f (enc xs) AVal.nil = enc xs.reverse := by
  simpa [enc] using rev_enc xs [] f hf

private theorem valid_loop_eq (ds : List Int) (p : Int) (f : Nat) (hd : Ints ds) (hp : 1 ≤ p)
    (hp' : p ≤ 1125899906842623) (hf : ds.length < f) :
    ml_shape_shape_valid_loop f (enc ds) (AVal.int p) =
      if (∀ d ∈ ds, 0 ≤ d) ∧ p * posProd ds ≤ 1125899906842623 then aTrue else AVal.nil := by
  induction ds generalizing p f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have e1 : -1152921504606846976 ≤ p := by omega
    have e2 : p ≤ 1152921504606846975 := by omega
    simp [-aIsList, ml_shape_shape_valid_loop, enc, posProd, e1, e2, hp']
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨hd1, hds⟩ := ints_cons.1 hd
    have hf' : ds.length < f := by simpa using hf
    have e1 : -1152921504606846976 ≤ p := by omega
    have e2 : p ≤ 1152921504606846975 := by omega
    have hb := bounded_eq (a := p) (b := d) ⟨e1, e2⟩ hd1
    by_cases h1 : d < 0
    · have : ¬ 0 ≤ d := by omega
      simp [-aIsList, ml_shape_shape_valid_loop, enc, e1, e2, h1, this]
    by_cases h2 : 1125899906842623 < d
    · have hno : ¬ ((∀ x ∈ d :: ds, 0 ≤ x) ∧ p * posProd (d :: ds) ≤ 1125899906842623) := by
        intro ⟨h3, h4⟩
        have h5 := posProd_pos (ds := ds) (fun x hx => h3 x (by simp [hx]))
        have h6 : d ≠ 0 := by omega
        have h7 : d * 1 ≤ d * posProd ds := Int.mul_le_mul_of_nonneg_left h5 (by omega)
        have h8 : 1 * (d * posProd ds) ≤ p * (d * posProd ds) :=
          Int.mul_le_mul_of_nonneg_right hp (by omega)
        simp only [posProd, h6, ite_false] at h4
        omega
      rw [ite_eq_right hno]
      simp [-aIsList, ml_shape_shape_valid_loop, enc, e1, e2, h1, h2]
    by_cases h3 : d = 0
    · subst h3
      simp [-aIsList, ml_shape_shape_valid_loop, enc, e1, e2, ih p f hds hp hp' hf', posProd]
    have h4 : 0 < d := by omega
    have h4' : 0 ≤ d := by omega
    have h5 : 0 < p := by omega
    by_cases h6 : p * d ≤ 1125899906842623
    · have h7 : 1 * 1 ≤ p * d := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
      have h8 : p * d ≠ 0 := by omega
      simp only [h4, h5, h6, true_and, ite_true] at hb
      have := ih (p * d) f hds (by omega) h6 hf'
      simp only [ml_shape_shape_valid_loop, enc, isList_pair, aGuardTy, ite_true]
      simp [-aIsList, e1, e2, h1, h2, h3, hb, h8, this, posProd, Int.mul_assoc, h4']
    · have hno : ¬ ((∀ x ∈ d :: ds, 0 ≤ x) ∧ p * posProd (d :: ds) ≤ 1125899906842623) := by
        intro ⟨h9, h10⟩
        have h11 := posProd_pos (ds := ds) (fun x hx => h9 x (by simp [hx]))
        have h7 : 0 ≤ p * d := Int.mul_nonneg (by omega) (by omega)
        have h12 : p * d * 1 ≤ p * d * posProd ds := Int.mul_le_mul_of_nonneg_left h11 h7
        simp only [posProd, h3, ite_false, ← Int.mul_assoc] at h10
        omega
      rw [ite_eq_right hno]
      simp only [h6, and_false, ite_false] at hb
      simp [-aIsList, ml_shape_shape_valid_loop, enc, e1, e2, h1, h2, h3, hb]

private theorem valid_eq (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_valid_p f (enc ds) = if Valid ds then aTrue else AVal.nil := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have := valid_loop_eq ds 1 f hd (by omega) (by omega) (by omega)
  simp only [Int.one_mul] at this
  by_cases hv : Valid ds
  · have hv' : (∀ d ∈ ds, 0 ≤ d) ∧ posProd ds ≤ 1125899906842623 := hv
    rw [ite_eq_left hv'] at this
    simp [-aIsList, ml_shape_shape_valid_p, this, hv]
  · have hv' : ¬ ((∀ d ∈ ds, 0 ≤ d) ∧ posProd ds ≤ 1125899906842623) := hv
    rw [ite_eq_right hv'] at this
    simp [-aIsList, ml_shape_shape_valid_p, this, hv]

private theorem numel_loop_cases (ds : List Int) (a : Int) (f : Nat) (hd : Ints ds) (hf : ds.length < f) :
    ml_shape_shape_numel_loop f (enc ds) (AVal.int a) = AVal.int (a * prod ds) ∨
      ml_shape_shape_numel_loop f (enc ds) (AVal.int a) = AVal.err "i64-range" := by
  induction ds generalizing a f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    by_cases h : -1152921504606846976 ≤ a ∧ a ≤ 1152921504606846975
    · left; simp [-aIsList, ml_shape_shape_numel_loop, enc, prod, h]
    · right; simp only [ml_shape_shape_numel_loop, enc]; simp [h]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨-, hds⟩ := ints_cons.1 hd
    by_cases h : -1152921504606846976 ≤ a ∧ a ≤ 1152921504606846975
    · rcases ih (a * d) f hds (by simpa using hf) with h1 | h1
      · by_cases h2 : -1152921504606846976 ≤ a * d * prod ds ∧ a * d * prod ds ≤ 1152921504606846975
        · left
          simp [-aIsList, ml_shape_shape_numel_loop, enc, h, h1, h2, prod, ← Int.mul_assoc]
        · right
          simp only [ml_shape_shape_numel_loop, enc]
          simp [-aIsList, h, h1, h2]
      · right
        simp [-aIsList, ml_shape_shape_numel_loop, enc, h, h1]
    · right
      simp only [ml_shape_shape_numel_loop, enc]; simp [-aIsList, h]

private theorem numel_cases (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_numel f (enc ds) = AVal.int (prod ds) ∨
      ml_shape_shape_numel f (enc ds) = AVal.err "i64-range" := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  rcases numel_loop_cases ds 1 f hd (by omega) with h | h
  · by_cases h2 : -1152921504606846976 ≤ prod ds ∧ prod ds ≤ 1152921504606846975
    · left; simp [-aIsList, ml_shape_shape_numel, h, h2]
    · right; simp only [ml_shape_shape_numel]; simp [-aIsList, h, h2]
  · right; simp [-aIsList, ml_shape_shape_numel, h]

private theorem numel_loop_eq (ds : List Int) (a : Int) (f : Nat) (hd : ∀ d ∈ ds, 0 ≤ d) (ha : 0 ≤ a)
    (hb : a * posProd ds ≤ 1152921504606846975) (hf : ds.length < f) :
    ml_shape_shape_numel_loop f (enc ds) (AVal.int a) = AVal.int (a * prod ds) := by
  induction ds generalizing a f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    simp only [posProd, Int.mul_one] at hb
    have : -1152921504606846976 ≤ a := by omega
    simp [-aIsList, ml_shape_shape_numel_loop, enc, prod, this, hb]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h0 := hd d (by simp)
    have h1 := posProd_pos hd
    have h2 : a * 1 ≤ a * posProd (d :: ds) := Int.mul_le_mul_of_nonneg_left h1 ha
    have hds : ∀ x ∈ ds, 0 ≤ x := fun x hx => hd x (by simp [hx])
    have h3 : 0 ≤ a * d := Int.mul_nonneg ha h0
    have h4 := prod_bounds hd
    have h5 : a * prod (d :: ds) ≤ a * posProd (d :: ds) := Int.mul_le_mul_of_nonneg_left h4.2 ha
    have h6 : 0 ≤ a * prod (d :: ds) := Int.mul_nonneg ha h4.1
    have h7 : a * d * posProd ds ≤ 1152921504606846975 := by
      by_cases hz : d = 0
      · simp [hz]
      · simpa [posProd, hz, Int.mul_assoc] using hb
    have h8 := ih (a * d) f hds h3 h7 (by simpa using hf)
    have e1 : -1152921504606846976 ≤ a := by omega
    have e2 : a ≤ 1152921504606846975 := by omega
    have e3 : -1152921504606846976 ≤ a * prod (d :: ds) := by omega
    have e4 : a * prod (d :: ds) ≤ 1152921504606846975 := by omega
    simp only [prod, ← Int.mul_assoc] at e3 e4
    simp [-aIsList, ml_shape_shape_numel_loop, enc, h8, e1, e2, e3, e4, prod, ← Int.mul_assoc]

private theorem numel_eq (ds : List Int) (f : Nat) (hd : Valid ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_numel f (enc ds) = AVal.int (prod ds) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have h0 := hd.2
  have h1 := numel_loop_eq ds 1 f hd.1 (by omega) (by omega) (by omega)
  have h2 := prod_bounds hd.1
  have e1 : -1152921504606846976 ≤ prod ds := by omega
  have e2 : prod ds ≤ 1152921504606846975 := by omega
  simp [-aIsList, ml_shape_shape_numel, h1, e1, e2]

omit [AValModel] in
private theorem suffixes_snoc (xs : List Int) (r : Int) :
    suffixes (xs ++ [r]) = (suffixes xs).map (· * r) ++ [1] := by
  induction xs with
  | nil => simp [suffixes, prod]
  | cons d ds ih => simp [suffixes, ih, prod_append, prod]

private theorem strides_rev_eq (rs out : List Int) (a : Int) (f : Nat) (hd : ∀ d ∈ rs, 0 ≤ d) (ha : 0 ≤ a)
    (hb : a * posProd rs ≤ 1152921504606846975) (hf : rs.length < f) :
    ml_shape_contiguous_strides_rev f (enc rs) (AVal.int a) (enc out) =
      enc ((suffixes rs.reverse).map (a * ·) ++ out) := by
  induction rs generalizing a out f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    simp only [posProd, Int.mul_one] at hb
    have : -1152921504606846976 ≤ a := by omega
    simp [-aIsList, ml_shape_contiguous_strides_rev, enc, suffixes, this, hb]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h0 := hd d (by simp)
    have h1 := posProd_pos hd
    have h2 : a * 1 ≤ a * posProd (d :: ds) := Int.mul_le_mul_of_nonneg_left h1 ha
    have hds : ∀ x ∈ ds, 0 ≤ x := fun x hx => hd x (by simp [hx])
    have h7 : a * d * posProd ds ≤ 1152921504606846975 := by
      by_cases hz : d = 0
      · simp [hz]
      · simpa [posProd, hz, Int.mul_assoc] using hb
    have h8 := ih (a :: out) (a * d) f hds (Int.mul_nonneg ha h0) h7 (by simpa using hf)
    simp only [enc] at h8
    have e1 : -1152921504606846976 ≤ a := by omega
    have e2 : a ≤ 1152921504606846975 := by omega
    have h9 : (suffixes (d :: ds).reverse).map (a * ·) ++ out =
        (suffixes ds.reverse).map (a * d * ·) ++ a :: out := by
      simp only [List.reverse_cons, suffixes_snoc, List.map_append, List.map_map, List.append_assoc,
        List.map_cons, List.map_nil, Int.mul_one, List.singleton_append]
      congr 1
      apply List.map_congr_left
      intro x _
      simp [Int.mul_comm, Int.mul_left_comm]
    rw [h9]
    simp [-aIsList, ml_shape_contiguous_strides_rev, enc, h8, e1, e2]

omit [AValModel] in
private theorem posProd_reverse (xs : List Int) : posProd xs.reverse = posProd xs := by
  induction xs with
  | nil => rfl
  | cons d ds ih =>
    simp only [List.reverse_cons, posProd_append, ih]
    simp [posProd, Int.mul_comm]

private theorem strides_eq (ds : List Int) (f : Nat) (hd : Valid ds) (hf : ds.length < f) :
    ml_shape_shape_contiguous_strides f (enc ds) = enc (suffixes ds) := by
  have h0 := hd.2
  have h1 := strides_rev_eq ds.reverse [] 1 f (fun x hx => hd.1 x (by simpa using hx)) (by omega)
    (by rw [posProd_reverse]; omega) (by simpa using hf)
  simp only [enc] at h1
  simp [-aIsList, ml_shape_shape_contiguous_strides, rev_enc_nil ds f hf, h1]

omit [AValModel] in
private theorem suffixes_length (ds : List Int) : (suffixes ds).length = ds.length := by
  induction ds with
  | nil => rfl
  | cons d ds ih => simp [suffixes, ih]

omit [AValModel] in
/-- Row-major offsets of legal indices stay inside the buffer. -/
private theorem dot_bounds (is ds : List Int) (h : InBounds is ds) :
    0 ≤ dot is (suffixes ds) ∧ dot is (suffixes ds) < prod ds := by
  induction ds generalizing is with
  | nil => cases is <;> simp_all [InBounds, dot, prod]
  | cons d ds ih =>
    cases is with
    | nil => simp [InBounds] at h
    | cons i is =>
      obtain ⟨⟨h1, h2⟩, h3⟩ := h
      have h4 := ih is h3
      simp only [suffixes, dot, prod]
      have h5 : 0 ≤ i * prod ds := Int.mul_nonneg h1 (by omega)
      have h6 : (i + 1) * prod ds ≤ d * prod ds := Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
      rw [Int.add_mul] at h6
      omega

private theorem zero_dim_eq (ds : List Int) (f : Nat) (hf : ds.length < f) :
    ml_shape_shape_has_zero_dim_p f (enc ds) = if 0 ∈ ds then aTrue else AVal.nil := by
  induction ds generalizing f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    simp [-aIsList, ml_shape_shape_has_zero_dim_p, enc]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    by_cases h : d = 0
    · simp [-aIsList, ml_shape_shape_has_zero_dim_p, enc, h]
    · have h' : ¬ (0 : Int) = d := fun e => h e.symm
      simp [-aIsList, ml_shape_shape_has_zero_dim_p, enc, h, h', ih f (by simpa using hf)]

/-- Scan condition for reversed shape and stride lists. -/
private def Scan : List Int → List Int → Int → Prop
  | r :: rs, s :: ss, e => (r ≤ 1 ∧ Scan rs ss e) ∨ (1 < r ∧ s = e ∧ Scan rs ss (e * r))
  | _, _, _ => True

private theorem contig_rev_iff (rs ss : List Int) (e : Int) (f : Nat) (hl : rs.length = ss.length)
    (hf : rs.length < f) :
    (Scan rs ss e ∧ ml_shape_is_contiguous_rev f (enc rs) (enc ss) (AVal.int e) = aTrue) ∨
      (¬ Scan rs ss e ∧ ml_shape_is_contiguous_rev f (enc rs) (enc ss) (AVal.int e) = AVal.nil) := by
  induction rs generalizing ss e f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    left; refine ⟨by simp [Scan], ?_⟩
    simp [-aIsList, ml_shape_is_contiguous_rev, enc]
  | cons r rs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    cases ss with
    | nil => simp at hl
    | cons s ss =>
      have hl' : rs.length = ss.length := by simpa using hl
      have hf' : rs.length < f := by simpa using hf
      by_cases h1 : r ≤ 1
      · have h2 : ¬ 1 < r := by omega
        rcases ih ss e f hl' hf' with ⟨a, b⟩ | ⟨a, b⟩
        · left; exact ⟨by simp [Scan, h1, a], by simp [-aIsList, ml_shape_is_contiguous_rev, enc, h1, b]⟩
        · right; exact ⟨by simp [Scan, h2, a], by simp [-aIsList, ml_shape_is_contiguous_rev, enc, h1, b]⟩
      · have h2 : 1 < r := by omega
        by_cases h3 : s = e
        · rcases ih ss (e * r) f hl' hf' with ⟨a, b⟩ | ⟨a, b⟩
          · left; exact ⟨by simp [Scan, h2, h3, a], by simp [-aIsList, ml_shape_is_contiguous_rev, enc, h1, h3, b]⟩
          · right; exact ⟨by simp [Scan, h1, h3, a], by simp [-aIsList, ml_shape_is_contiguous_rev, enc, h1, h3, b]⟩
        · right; exact ⟨by simp [Scan, h1, h3], by simp [-aIsList, ml_shape_is_contiguous_rev, enc, h1, h3]⟩

omit [AValModel] in
/-- Scaled layout, the forward reading of `Scan`. -/
private def LayoutE : List Int → List Int → Int → Prop
  | d :: ds, s :: ss, e => (d ≤ 1 ∨ s = e * prod ds) ∧ LayoutE ds ss e
  | _, _, _ => True

omit [AValModel] in
private theorem layoutE_snoc (xs ys : List Int) (r s e : Int) (hl : xs.length = ys.length) :
    LayoutE (xs ++ [r]) (ys ++ [s]) e ↔ (r ≤ 1 ∨ s = e) ∧ LayoutE xs ys (e * r) := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all [LayoutE, prod]
  | cons x xs ih =>
    cases ys with
    | nil => simp at hl
    | cons y ys =>
      have h1 : e * (prod xs * r) = e * r * prod xs := by rw [Int.mul_comm (prod xs) r, Int.mul_assoc]
      simp only [List.cons_append, LayoutE, prod_append, prod, Int.mul_one, h1,
        ih ys (by simpa using hl)]
      constructor <;> (intro ⟨a, b, c⟩; exact ⟨b, a, c⟩)

omit [AValModel] in
private theorem scan_iff (rs ss : List Int) (e : Int) (hd : ∀ d ∈ rs, 1 ≤ d) (hl : rs.length = ss.length) :
    Scan rs ss e ↔ LayoutE rs.reverse ss.reverse e := by
  induction rs generalizing ss e with
  | nil => cases ss <;> simp_all [Scan, LayoutE]
  | cons r rs ih =>
    cases ss with
    | nil => simp at hl
    | cons s ss =>
      have hl' : rs.length = ss.length := by simpa using hl
      have h1 := hd r (by simp)
      have hds : ∀ x ∈ rs, 1 ≤ x := fun x hx => hd x (by simp [hx])
      rw [List.reverse_cons, List.reverse_cons, layoutE_snoc _ _ _ _ _ (by simpa using hl')]
      simp only [Scan]
      rw [ih ss e hds hl', ih ss (e * r) hds hl']
      by_cases h2 : r = 1
      · subst h2; simp
      · have h3 : ¬ r ≤ 1 := by omega
        have h4 : 1 < r := by omega
        simp [h3, h4]

omit [AValModel] in
private theorem layout_iff (ds ss : List Int) (hl : ds.length = ss.length) : LayoutE ds ss 1 ↔ Layout ds ss := by
  induction ds generalizing ss with
  | nil => cases ss <;> simp_all [LayoutE, Layout]
  | cons d ds ih =>
    cases ss with
    | nil => simp at hl
    | cons s ss => simp [LayoutE, Layout, ih ss (by simpa using hl)]

private theorem contig_eq (ds ss : List Int) (f : Nat) (hd : ∀ d ∈ ds, 1 ≤ d) (hf : ds.length < f)
    (hl : ds.length = ss.length) :
    ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = if Layout ds ss then aTrue else AVal.nil := by
  have hz : ¬ (0 : Int) ∈ ds := fun h => by have := hd 0 h; omega
  have h1 := contig_rev_iff ds.reverse ss.reverse 1 f (by simpa using hl) (by simpa using hf)
  rw [scan_iff _ _ _ (fun x hx => hd x (by simpa using hx)) (by simpa using hl), List.reverse_reverse,
    List.reverse_reverse, layout_iff ds ss hl] at h1
  have hs := rev_enc_nil ss f (by omega)
  rcases h1 with ⟨a, b⟩ | ⟨a, b⟩ <;>
    simp [-aIsList, -aLength, ml_shape_shape_is_contiguous_p, zero_dim_eq ds f hf, hz, rev_enc_nil ds f hf, hs, hl,
      a, b]

omit [AValModel] in
/-- A dense layout addresses every legal index exactly like the row-major strides do. -/
private theorem layout_dot (ds ss is : List Int) (hl : Layout ds ss) (hi : InBounds is ds) :
    dot is ss = dot is (suffixes ds) := by
  induction ds generalizing ss is with
  | nil => cases ss <;> cases is <;> simp_all [Layout, InBounds, suffixes]
  | cons d ds ih =>
    cases ss with
    | nil => simp [Layout] at hl
    | cons s ss =>
      cases is with
      | nil => simp [InBounds] at hi
      | cons i is =>
        obtain ⟨h1, h2⟩ := hl
        obtain ⟨h3, h4⟩ := hi
        simp only [dot, suffixes, ih ss is h2 h4]
        rcases h1 with h1 | h1
        · have : i = 0 := by omega
          simp [this]
        · rw [h1]

omit [AValModel] in
private theorem layout_suffixes (ds : List Int) : Layout ds (suffixes ds) := by
  induction ds with
  | nil => trivial
  | cons d ds ih => exact ⟨Or.inr rfl, ih⟩

/-- Successful result carrying one integer list. -/
def okList (xs : List Int) : AVal := AVal.pair (AVal.sym "ok") (enc xs)

/-- Error result carrying a message. -/
def errMsg (m : List UInt8) : AVal := AVal.pair (AVal.sym "err") (AVal.str m)

omit [AValModel] in
private theorem tag_done : aTruth (aFxLt (aLen (AVal.str [])) (AVal.int 0)) = false := rfl

private theorem ok_ints_eq (xs : List Int) (f : Nat) (hf : 1 < f) :
    ml_shape_ok_ints f (enc xs) = okList xs := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  simp only [ml_shape_ok_ints, ml_shape_int_res_id, tag_done, isList_enc]; rfl

private theorem err_ints_eq (m : List UInt8) (f : Nat) (hf : 1 < f) :
    ml_shape_err_ints f (AVal.str m) = errMsg m := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  simp only [ml_shape_err_ints, ml_shape_int_res_id, tag_done]; rfl

/-- Broadcast of one dimension pair, `none` when incompatible. -/
private def hop (x y : Int) : Option Int :=
  if x = y then some x else if x = 1 then some y else if y = 1 then some x else none

/-- Broadcast of two shapes read from the last dimension. -/
private def zipR : List Int → List Int → Option (List Int)
  | [], ys => some ys
  | x :: xs, [] => some (x :: xs)
  | x :: xs, y :: ys => (hop x y).bind fun h => (zipR xs ys).map (h :: ·)

/-- UTF-8 bytes of "broadcast: incompatible dimensions". -/
def msgIncompatible : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 105, 110, 99, 111, 109, 112, 97, 116, 105, 98, 108, 101,
    32, 100, 105, 109, 101, 110, 115, 105, 111, 110, 115]

/-- UTF-8 bytes of "broadcast: invalid input shape". -/
def msgInvalid : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 105, 110, 112, 117,
    116, 32, 115, 104, 97, 112, 101]

/-- UTF-8 bytes of "broadcast: output shape overflow". -/
def msgOverflow : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 58, 32, 111, 117, 116, 112, 117, 116, 32, 115, 104, 97, 112, 101,
    32, 111, 118, 101, 114, 102, 108, 111, 119]

private theorem broadcast_rev_eq (ra rb acc : List Int) (f : Nat) (ha : ∀ d ∈ ra, 0 ≤ d) (hb : ∀ d ∈ rb, 0 ≤ d)
    (hf : ra.length + rb.length + 2 < f) :
    ml_shape_broadcast_rev f (enc ra) (enc rb) (enc acc) =
      match zipR ra rb with
      | some r => okList (r.reverse ++ acc)
      | none => errMsg msgIncompatible := by
  induction f generalizing ra rb acc with
  | zero => omega
  | succ f ih =>
    cases ra with
    | nil =>
      cases rb with
      | nil =>
        simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, ok_ints_eq acc f (by simp at hf; omega)]; simp [okList]
      | cons y ys =>
        have h1 := ih [] ys (y :: acc) ha (fun x hx => hb x (by simp [hx])) (by simp at hf ⊢; omega)
        simp only [enc, zipR] at h1
        simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, h1]; simp [okList]
    | cons x xs =>
      have hx := ha x (by simp)
      have hxs : ∀ d ∈ xs, 0 ≤ d := fun d hd => ha d (by simp [hd])
      cases rb with
      | nil =>
        have h1 := ih xs [] (x :: acc) hxs hb (by simp at hf ⊢; omega)
        have h2 : zipR xs [] = some xs := by cases xs <;> rfl
        simp only [enc, h2] at h1
        simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, h1]; simp [okList]
      | cons y ys =>
        have hy := hb y (by simp)
        have hys : ∀ d ∈ ys, 0 ≤ d := fun d hd => hb d (by simp [hd])
        have e1 : ¬ x < 0 := by omega
        have e2 : ¬ y < 0 := by omega
        have hf' : xs.length + ys.length + 2 < f := by simp at hf; omega
        have h1 := ih xs ys (x :: acc) hxs hys hf'
        have h2 := ih xs ys (y :: acc) hxs hys hf'
        simp only [enc] at h1 h2
        have h3 := err_ints_eq msgIncompatible f (by omega)
        simp only [msgIncompatible] at h3
        cases hz : zipR xs ys with
        | none =>
          simp only [hz] at h1 h2
          by_cases c1 : x = y
          · subst c1
            simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hz, hop, e1, h1]; simp [errMsg]
          by_cases c2 : x = 1
          · subst c2
            simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hz, hop, e2, c1, h2]; simp [errMsg]
          by_cases c3 : y = 1
          · subst c3
            simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hz, hop, e1, c1, h1]; simp [errMsg]
          simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hop, e1, e2, c1, c2, c3, h3]
          simp [errMsg, msgIncompatible]
        | some r =>
          simp only [hz] at h1 h2
          by_cases c1 : x = y
          · subst c1
            simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hz, hop, e1, h1]; simp [okList]
          by_cases c2 : x = 1
          · subst c2
            simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hz, hop, e2, c1, h2]; simp [okList]
          by_cases c3 : y = 1
          · subst c3
            simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hz, hop, e1, c1, h1]; simp [okList]
          simp [-aIsList, ml_shape_broadcast_rev, enc, zipR, hop, e1, e2, c1, c2, c3, h3]
          simp [errMsg, msgIncompatible]

omit [AValModel] in
private theorem hop_comm (x y : Int) : hop x y = hop y x := by
  unfold hop; repeat' split
  all_goals simp_all

omit [AValModel] in
private theorem hop_assoc (x y z : Int) : (hop x y).bind (hop · z) = (hop y z).bind (hop x ·) := by
  unfold hop
  by_cases h1 : x = y <;> by_cases h2 : x = 1 <;> by_cases h3 : y = 1 <;> by_cases h4 : y = z <;>
    by_cases h5 : z = 1 <;> by_cases h6 : x = z <;> simp_all <;> omega

omit [AValModel] in
@[simp] private theorem zipR_nil_right (xs : List Int) : zipR xs [] = some xs := by cases xs <;> rfl

omit [AValModel] in
private theorem zipR_comm (xs ys : List Int) : zipR xs ys = zipR ys xs := by
  induction xs generalizing ys with
  | nil => simp [zipR]
  | cons x xs ih => cases ys with
    | nil => simp [zipR]
    | cons y ys => simp [zipR, hop_comm x y, ih ys]

omit [AValModel] in
private theorem zipR_self (xs : List Int) : zipR xs xs = some xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih => simp [zipR, hop, ih]

omit [AValModel] in
private theorem zipR_assoc (xs ys zs : List Int) :
    (zipR xs ys).bind (zipR · zs) = (zipR ys zs).bind (zipR xs ·) := by
  induction xs generalizing ys zs with
  | nil => simp [zipR]
  | cons x xs ih =>
    cases ys with
    | nil => simp [zipR]
    | cons y ys =>
      cases zs with
      | nil => simp
      | cons z zs =>
        have h1 := hop_assoc x y z
        have h2 := ih ys zs
        clear ih
        cases a1 : hop x y <;> cases a2 : hop y z <;> cases a3 : zipR xs ys <;> cases a4 : zipR ys zs <;>
          simp only [a1, a2, a3, a4, Option.bind_some, Option.bind_none] at h1 h2 <;>
          simp only [zipR, a1, a2, a3, a4, Option.bind_some, Option.bind_none, Option.map_some, Option.map_none] <;>
          first
          | done
          | simp [h1, h2]; done
          | simp [← h1, ← h2]; done
          | simp [zipR, h1, ← h2]; done
          | simp [zipR, ← h1, h2]; done
          | simp [zipR, h1]; done
          | simp [zipR, ← h1]; done
          | simp [zipR, h2]; done
          | simp [zipR, ← h2]; done

omit [AValModel] in
private theorem hop_cases {x y h : Int} (e : hop x y = some h) :
    (h = y ∨ (y = 1 ∧ h = x)) ∧ (h = x ∨ (x = 1 ∧ h = y)) := by
  unfold hop at e
  split at e
  · simp_all
  · split at e
    · simp_all
    · split at e <;> simp_all

omit [AValModel] in
private theorem zipR_props (xs ys r : List Int) (h : zipR xs ys = some r) :
    r.length = max xs.length ys.length ∧ (∀ d ∈ r, d ∈ xs ∨ d ∈ ys) ∧
      ((∀ d ∈ xs, 0 ≤ d) → (∀ d ∈ ys, 0 ≤ d) → posProd ys ≤ posProd r) := by
  induction xs generalizing ys r with
  | nil => simp [zipR] at h; subst h; simp
  | cons x xs ih =>
    cases ys with
    | nil =>
      simp [zipR] at h; subst h
      refine ⟨by simp, by simp, fun h1 _ => ?_⟩
      simpa [posProd] using posProd_pos h1
    | cons y ys =>
      cases a1 : hop x y with
      | none => simp [zipR, a1] at h
      | some k =>
        cases a2 : zipR xs ys with
        | none => simp [zipR, a1, a2] at h
        | some t =>
          simp [zipR, a1, a2] at h
          subst h
          obtain ⟨b1, b2, b3⟩ := ih ys t a2
          have b4 := (hop_cases a1).1
          refine ⟨by simp [b1], ?_, ?_⟩
          · intro d hd
            rcases List.mem_cons.1 hd with hd | hd
            · subst hd; rcases b4 with h | h
              · right; simp [h]
              · left; simp [h.2]
            · rcases b2 d hd with h | h <;> simp [h]
          · intro h1 h2
            have hx := h1 x (by simp)
            have hy := h2 y (by simp)
            have b5 := b3 (fun d hd => h1 d (by simp [hd])) (fun d hd => h2 d (by simp [hd]))
            have b6 := posProd_pos (ds := ys) (fun d hd => h2 d (by simp [hd]))
            have b7 : (if y = 0 then 1 else y) ≤ (if k = 0 then 1 else k) ∧ 0 ≤ (if k = 0 then 1 else k) := by
              rcases b4 with h | h
              · subst h; split <;> omega
              · obtain ⟨h, h'⟩ := h; subst h; subst h'; split <;> split <;> omega
            exact Int.mul_le_mul b7.1 b5 (by omega) b7.2

omit [AValModel] in
private theorem valid_reverse {xs : List Int} : Valid xs.reverse ↔ Valid xs := by
  simp [Valid, posProd_reverse]

omit [AValModel] in
private theorem strP_enc (xs : List Int) : aStrP (enc xs) = AVal.nil := by cases xs <;> rfl

private theorem broadcast_eq (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b)
    (hf : a.length + b.length + 3 < f) :
    ml_shape_shape_broadcast f (enc a) (enc b) =
      if Valid a ∧ Valid b then
        match zipR a.reverse b.reverse with
        | some r => if Valid r.reverse then okList r.reverse else errMsg msgOverflow
        | none => errMsg msgIncompatible
      else errMsg msgInvalid := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have v1 := valid_eq a f ha (by omega)
  have v2 := valid_eq b f hb (by omega)
  have m1 := err_ints_eq msgInvalid f (by omega)
  have m2 := err_ints_eq msgOverflow f (by omega)
  simp only [msgInvalid] at m1
  simp only [msgOverflow] at m2
  by_cases h1 : Valid a
  · by_cases h2 : Valid b
    · have r1 := rev_enc_nil a f (by omega)
      have r2 := rev_enc_nil b f (by omega)
      have h3 := broadcast_rev_eq a.reverse b.reverse [] f (fun d hd => h1.1 d (by simpa using hd))
        (fun d hd => h2.1 d (by simpa using hd)) (by simp; omega)
      simp only [enc, List.append_nil] at h3
      cases hz : zipR a.reverse b.reverse with
      | none =>
        simp only [hz] at h3
        simp [-aIsList, ml_shape_shape_broadcast, v1, v2, h1, h2, r1, r2, h3]; simp [errMsg]
      | some r =>
        simp only [hz] at h3
        obtain ⟨p1, p2, -⟩ := zipR_props _ _ _ hz
        have p3 : Ints r.reverse := fun d hd => by
          rcases p2 d (by simpa using hd) with h | h
          · exact ha d (by simpa using h)
          · exact hb d (by simpa using h)
        have v3 := valid_eq r.reverse f p3 (by simp at p1 ⊢; omega)
        by_cases h4 : Valid r.reverse
        · simp [-aIsList, -aStrP, ml_shape_shape_broadcast, v1, v2, h1, h2, r1, r2, h3, okList, strP_enc, v3, h4]
        · simp [-aIsList, -aStrP, ml_shape_shape_broadcast, v1, v2, h1, h2, r1, r2, h3, okList, strP_enc, v3, h4, m2]
          simp [errMsg, msgOverflow]
    · simp [-aIsList, ml_shape_shape_broadcast, v1, v2, h1, h2, m1]; simp [errMsg, msgInvalid]
  · simp [-aIsList, ml_shape_shape_broadcast, v1, h1, m1]; simp [errMsg, msgInvalid]

omit [AValModel] in
private theorem fix_fx {a : Int} (h : Fix a) : aIsFix a = true := by
  obtain ⟨h1, h2⟩ := h
  simp [aIsFix, aFxHalf]; omega

omit [AValModel] in
private theorem fxlt_int {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxLt (AVal.int a) (AVal.int b) = aBool (decide (a < b)) := by simp [-aIsFix, fix_fx ha, fix_fx hb]

omit [AValModel] in
private theorem fxgt_int {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide (b < a)) := by simp [-aIsFix, fix_fx ha, fix_fx hb]

omit [AValModel] in
private theorem fxle_int {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxLe (AVal.int a) (AVal.int b) = aBool (decide (a ≤ b)) := by simp [-aIsFix, fix_fx ha, fix_fx hb]

omit [AValModel] in
private theorem fxge_int {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxGe (AVal.int a) (AVal.int b) = aBool (decide (b ≤ a)) := by simp [-aIsFix, fix_fx ha, fix_fx hb]

omit [AValModel] in
private theorem fxeq_int {a b : Int} (ha : Fix a) (hb : Fix b) :
    aFxEq (AVal.int a) (AVal.int b) = aBool (decide (a = b)) := by simp [-aIsFix, fix_fx ha, fix_fx hb]

private theorem fxmul_int {a b : Int} (ha : Fix a) (hb : Fix b) (hc : Fix (a * b)) :
    aFxMul (AVal.int a) (AVal.int b) = AVal.int (a * b) := by
  have w1 : aFxWrap a = a :=
    aFxWrap_of_bounds (by simpa [aFxHalf] using ha.1) (by have := ha.2; simp only [aFxHalf]; omega)
  have w2 : aFxWrap b = b :=
    aFxWrap_of_bounds (by simpa [aFxHalf] using hb.1) (by have := hb.2; simp only [aFxHalf]; omega)
  have w3 : aFxWrap (a * b) = a * b :=
    aFxWrap_of_bounds (by simpa [aFxHalf] using hc.1) (by have := hc.2; simp only [aFxHalf]; omega)
  simp only [aFxMul, fix_fx ha, fix_fx hb, Bool.and_self, ite_true, aFxMulInt, w1, w2, w3]

private theorem fxsub_int {a b : Int} (ha : Fix a) (hb : Fix b) (hc : Fix (a - b)) :
    aFxSub (AVal.int a) (AVal.int b) = AVal.int (a - b) := by
  have w1 : aFxWrap a = a :=
    aFxWrap_of_bounds (by simpa [aFxHalf] using ha.1) (by have := ha.2; simp only [aFxHalf]; omega)
  have w2 : aFxWrap b = b :=
    aFxWrap_of_bounds (by simpa [aFxHalf] using hb.1) (by have := hb.2; simp only [aFxHalf]; omega)
  have w3 : aFxWrap (a - b) = a - b :=
    aFxWrap_of_bounds (by simpa [aFxHalf] using hc.1) (by have := hc.2; simp only [aFxHalf]; omega)
  simp only [aFxSub, fix_fx ha, fix_fx hb, Bool.and_self, ite_true, aFxSubInt, w1, w2, w3]

omit [AValModel] in
private theorem truth_small {d : Int} (hd : Fix d) (k : AVal) :
    aTruth (if aTruth (aIsFix61 (AVal.int d)) then (if aTruth (aFxGe (AVal.int d) (AVal.int 0)) then
      (if aTruth (aFxLt (AVal.int d) (AVal.int 1073741824)) then k else AVal.nil) else AVal.nil) else AVal.nil) =
      (decide (0 ≤ d ∧ d < 1073741824) && aTruth k) := by
  rw [fxge_int hd (by decide), fxlt_int hd (by decide)]
  have h : aIsFix61 (AVal.int d) = aTrue := by simp only [aIsFix61, decide_eq_true (show _ ∧ _ from hd), ite_true]
  by_cases h1 : 0 ≤ d <;> by_cases h2 : d < 1073741824 <;> simp [-aIsFix61, h, h1, h2]

omit [AValModel] in
private theorem truth_small_last {d : Int} (hd : Fix d) :
    aTruth (if aTruth (aIsFix61 (AVal.int d)) then (if aTruth (aFxGe (AVal.int d) (AVal.int 0)) then
      (aFxLt (AVal.int d) (AVal.int 1073741824)) else AVal.nil) else AVal.nil) = decide (0 ≤ d ∧ d < 1073741824) := by
  rw [fxge_int hd (by decide), fxlt_int hd (by decide)]
  have h : aIsFix61 (AVal.int d) = aTrue := by simp only [aIsFix61, decide_eq_true (show _ ∧ _ from hd), ite_true]
  by_cases h1 : 0 ≤ d <;> by_cases h2 : d < 1073741824 <;> simp [-aIsFix61, h, h1, h2]

omit [AValModel] in
private theorem small_mul {a b : Int} (ha : 0 ≤ a ∧ a < 1073741824) (hb : 0 ≤ b ∧ b < 1073741824) :
    0 ≤ a * b ∧ a * b ≤ 1152921504606846975 := by
  have h1 : a * b ≤ 1073741823 * 1073741823 := Int.mul_le_mul (by omega) (by omega) hb.1 (by omega)
  exact ⟨Int.mul_nonneg ha.1 hb.1, by omega⟩

/-- Every running product of the scan is a machine integer. -/
private def Runs : Int → List Int → Prop
  | a, [] => Fix a
  | a, d :: ds => Fix a ∧ Runs (a * d) ds

private theorem numel_runs (ds : List Int) (a : Int) (f : Nat) (h : Runs a ds) (hf : ds.length < f) :
    ml_shape_shape_numel_loop f (enc ds) (AVal.int a) = AVal.int (a * prod ds) ∧ Fix (a * prod ds) := by
  induction ds generalizing a f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h' : -1152921504606846976 ≤ a ∧ a ≤ 1152921504606846975 := h
    exact ⟨by simp [-aIsList, ml_shape_shape_numel_loop, enc, prod, h'], by simpa [prod, Runs] using h⟩
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨h1, h2⟩ := h
    obtain ⟨h3, h4⟩ := ih (a * d) f h2 (by simpa using hf)
    have h1' : -1152921504606846976 ≤ a ∧ a ≤ 1152921504606846975 := h1
    have h4' : -1152921504606846976 ≤ a * d * prod ds ∧ a * d * prod ds ≤ 1152921504606846975 := h4
    refine ⟨?_, by simpa [prod, Int.mul_assoc] using h4⟩
    simp [-aIsList, ml_shape_shape_numel_loop, enc, h3, h1', h4', prod, ← Int.mul_assoc]

private theorem numel_of_runs (ds : List Int) (f : Nat) (h : Runs 1 ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_numel f (enc ds) = AVal.int (prod ds) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  obtain ⟨h1, h2⟩ := numel_runs ds 1 f h (by omega)
  rw [Int.one_mul] at h1 h2
  have h2' : -1152921504606846976 ≤ prod ds ∧ prod ds ≤ 1152921504606846975 := h2
  simp [-aIsList, ml_shape_shape_numel, h1, h2']

omit [AValModel] in
private theorem ret_int {a : Int} (h : Fix a) : aRet61 (AVal.int a) = AVal.int a := by
  have h' : -1152921504606846976 ≤ a ∧ a ≤ 1152921504606846975 := h
  simp [h']

private theorem numel_ret (ds : List Int) (f : Nat) :
    aRet61 (ml_shape_shape_numel (f + 1) (enc ds)) = ml_shape_shape_numel (f + 1) (enc ds) := by
  simp only [ml_shape_shape_numel, isList_enc, aGuardTy, ite_true]
  generalize ml_shape_shape_numel_loop f (enc ds) (AVal.int 1) = v
  unfold aRet61; split <;> simp_all

omit [AValModel] in
private theorem null_nil : aTruth (aNull AVal.nil) = true := rfl
omit [AValModel] in
private theorem null_pair (a b : AVal) : aTruth (aNull (AVal.pair a b)) = false := rfl
omit [AValModel] in
private theorem is_fix {a : Int} (h : Fix a) : aIsFix61 (AVal.int a) = aTrue := by
  simp only [aIsFix61, decide_eq_true (show _ ∧ _ from h), ite_true]
omit [AValModel] in
private theorem truth_true : aTruth aTrue = true := rfl
private theorem fast_numel_eq (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 1 < f) :
    ml_shape_fast_fast_shape_numel f (enc ds) = ml_shape_shape_numel f (enc ds) := by
  obtain ⟨g, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have hr := numel_ret ds g
  have c0 : Fix 1073741824 := by decide
  have c1 : Fix 1 := by decide
  match ds with
  | [] => rw [numel_of_runs [] _ c1 hf]; rfl
  | [a] =>
    have ha := (ints_cons.1 hd).1
    rw [numel_of_runs [a] _ ⟨c1, by simpa [Runs] using ha⟩ hf]
    dsimp only [ml_shape_fast_fast_shape_numel, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [is_fix ha, truth_true, ite_true, Bool.false_eq_true, ite_false, ret_int ha, prod, Int.mul_one]
  | [a, b] =>
    obtain ⟨ha, hd⟩ := ints_cons.1 hd
    have hb := (ints_cons.1 hd).1
    simp only [enc] at hr
    dsimp only [ml_shape_fast_fast_shape_numel, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, truth_small ha, truth_small_last hb, Bool.and_eq_true,
      decide_eq_true_eq]
    split
    · next h =>
      have m := small_mul h.1 h.2
      have m' : Fix (a * b) := ⟨by omega, by omega⟩
      have hn := numel_of_runs [a, b] _ ⟨c1, by simpa using ha, by simpa [Runs] using m'⟩ hf
      simp only [enc, prod, Int.mul_one] at hn
      rw [hn, fxmul_int ha hb m', ret_int m']
    · exact hr
  | [a, b, c] =>
    obtain ⟨ha, hd⟩ := ints_cons.1 hd
    obtain ⟨hb, hd⟩ := ints_cons.1 hd
    have hc := (ints_cons.1 hd).1
    simp only [enc] at hr
    dsimp only [ml_shape_fast_fast_shape_numel, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, truth_small ha, truth_small hb, truth_small_last hc,
      Bool.and_eq_true,
      decide_eq_true_eq]
    split
    · next h =>
      obtain ⟨h1, h2, h3⟩ := h
      have m := small_mul h1 h2
      have m' : Fix (a * b) := ⟨by omega, by omega⟩
      rw [fxmul_int ha hb m', fxlt_int m' c0, aTruth_aBool]
      simp only [decide_eq_true_eq]
      split
      · next h4 =>
        have n := small_mul ⟨m.1, h4⟩ h3
        have n' : Fix (a * b * c) := ⟨by omega, by omega⟩
        have hn := numel_of_runs [a, b, c] _ ⟨c1, by simpa using ha, by simpa using m', by simpa [Runs] using n'⟩ hf
        simp only [enc, prod, Int.mul_one, ← Int.mul_assoc] at hn
        rw [hn, fxmul_int m' hc n', ret_int n']
      · exact hr
    · exact hr
  | [a, b, c, d] =>
    obtain ⟨ha, hd⟩ := ints_cons.1 hd
    obtain ⟨hb, hd⟩ := ints_cons.1 hd
    obtain ⟨hc, hd⟩ := ints_cons.1 hd
    have hd := (ints_cons.1 hd).1
    simp only [enc] at hr
    dsimp only [ml_shape_fast_fast_shape_numel, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, truth_small ha, truth_small hb, truth_small hc,
      truth_small_last hd,
      Bool.and_eq_true, decide_eq_true_eq]
    split
    · next h =>
      obtain ⟨h1, h2, h3, h4⟩ := h
      have m := small_mul h1 h2
      have m' : Fix (a * b) := ⟨by omega, by omega⟩
      have k := small_mul h3 h4
      have k' : Fix (c * d) := ⟨by omega, by omega⟩
      rw [fxmul_int ha hb m', fxmul_int hc hd k', fxlt_int m' c0, fxlt_int k' c0, aTruth_aBool]
      by_cases h5 : a * b < 1073741824
      · by_cases h6 : c * d < 1073741824
        · have n := small_mul ⟨m.1, h5⟩ ⟨k.1, h6⟩
          have n' : Fix (a * b * (c * d)) := ⟨by omega, by omega⟩
          have q := small_mul ⟨m.1, h5⟩ h3
          have q' : Fix (a * b * c) := ⟨by omega, by omega⟩
          have hn := numel_of_runs [a, b, c, d] _
            ⟨c1, by simpa using ha, by simpa using m', by simpa using q', by simpa [Runs, Int.mul_assoc] using n'⟩ hf
          simp only [enc, prod, Int.mul_one] at hn
          rw [Int.mul_assoc] at n'
          rw [hn, fxmul_int m' k' (by rwa [Int.mul_assoc]), Int.mul_assoc]
          simp only [h5, h6, decide_true, ite_true, aBool, truth_true, ret_int n']
        · simp only [h5, h6, decide_true, decide_false, ite_true, aBool, aTruth, Bool.false_eq_true, ite_false]
          exact hr
      · simp only [h5, decide_false, aTruth, Bool.false_eq_true, ite_false]
        exact hr
    · exact hr
  | a :: b :: c :: d :: e :: t =>
    simp only [enc] at hr
    dsimp only [ml_shape_fast_fast_shape_numel, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, aTruth]
    exact hr

private theorem strides_ret (ds : List Int) (f : Nat) (hd : Valid ds) (hf : ds.length < f) :
    aGuardTy (aIsList (ml_shape_shape_contiguous_strides f (enc ds))) (ml_shape_shape_contiguous_strides f (enc ds))
      (ml_shape_shape_contiguous_strides f (enc ds)) = ml_shape_shape_contiguous_strides f (enc ds) := by
  rw [strides_eq ds f hd hf]; simp [-aIsList]

private theorem fast_strides_eq (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length < f) :
    ml_shape_fast_fast_contiguous_strides f (enc ds) = ml_shape_shape_contiguous_strides f (enc ds) := by
  have hd := valid_ints hv
  have hr := strides_ret ds f hv hf
  have hs := strides_eq ds f hv hf
  have c0 : Fix 1073741824 := by decide
  match ds with
  | [] => rw [hs]; rfl
  | [a] => rw [hs]; rfl
  | [a, b] =>
    have hb := (ints_cons.1 (ints_cons.1 hd).2).1
    rw [hs]
    dsimp only [ml_shape_fast_fast_contiguous_strides, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [is_fix hb, truth_true, ite_true, Bool.false_eq_true, ite_false, suffixes, prod, Int.mul_one,
      aList, isList_pair, enc]
  | [a, b, c] =>
    obtain ⟨-, hd⟩ := ints_cons.1 hd
    obtain ⟨hb, hd⟩ := ints_cons.1 hd
    have hc := (ints_cons.1 hd).1
    simp only [enc, aGuardTy] at hr
    dsimp only [ml_shape_fast_fast_contiguous_strides, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, truth_small hb, truth_small_last hc, Bool.and_eq_true,
      decide_eq_true_eq]
    by_cases h : (0 ≤ b ∧ b < 1073741824) ∧ 0 ≤ c ∧ c < 1073741824
    · have m := small_mul h.1 h.2
      have m' : Fix (b * c) := ⟨by omega, by omega⟩
      simp only [enc, suffixes, prod, Int.mul_one] at hs
      simp only [h, and_self, ite_true, fxmul_int hb hc m', aList, isList_pair, hs]
    · simp only [h, ite_false]
      exact hr
  | [a, b, c, d] =>
    obtain ⟨-, hd⟩ := ints_cons.1 hd
    obtain ⟨hb, hd⟩ := ints_cons.1 hd
    obtain ⟨hc, hd⟩ := ints_cons.1 hd
    have hd := (ints_cons.1 hd).1
    simp only [enc, aGuardTy] at hr
    dsimp only [ml_shape_fast_fast_contiguous_strides, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, truth_small hb, truth_small hc, truth_small_last hd,
      Bool.and_eq_true, decide_eq_true_eq]
    by_cases h : (0 ≤ b ∧ b < 1073741824) ∧ (0 ≤ c ∧ c < 1073741824) ∧ 0 ≤ d ∧ d < 1073741824
    · have m := small_mul h.2.1 h.2.2
      have m' : Fix (c * d) := ⟨by omega, by omega⟩
      simp only [h, and_self, ite_true, fxmul_int hc hd m', fxlt_int m' c0, aTruth_aBool, decide_eq_true_eq]
      by_cases h4 : c * d < 1073741824
      · have n := small_mul h.1 ⟨m.1, h4⟩
        have n' : Fix (b * (c * d)) := ⟨by omega, by omega⟩
        simp only [enc, suffixes, prod, Int.mul_one] at hs
        simp only [h4, ite_true, fxmul_int hb m' n', aList, isList_pair, hs]
      · simp only [h4, ite_false]
        exact hr
    · simp only [h, ite_false]
      exact hr
  | a :: b :: c :: d :: e :: t =>
    simp only [enc, aGuardTy] at hr
    dsimp only [ml_shape_fast_fast_contiguous_strides, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, aTruth]
    exact hr

private theorem valid_scan_cases (ds : List Int) (p : Int) (f : Nat) (hd : Ints ds) (hp : 1 ≤ p)
    (hp' : p ≤ 1125899906842623) (hf : ds.length < f) :
    (ml_shape_fast_shape_valid_scan f (enc ds) (AVal.int p) = AVal.int 1 ∧
        (∀ d ∈ ds, 0 ≤ d) ∧ p * posProd ds ≤ 1125899906842623) ∨
      (ml_shape_fast_shape_valid_scan f (enc ds) (AVal.int p) = AVal.int 0 ∧
        ¬ ((∀ d ∈ ds, 0 ≤ d) ∧ p * posProd ds ≤ 1125899906842623)) ∨
      ml_shape_fast_shape_valid_scan f (enc ds) (AVal.int p) = AVal.int (-1) := by
  have c0 : Fix 1073741824 := by decide
  have c1 : Fix 1125899906842623 := by decide
  have c2 : Fix 0 := by decide
  induction ds generalizing p f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have e1 : -1152921504606846976 ≤ p := by omega
    have e2 : p ≤ 1152921504606846975 := by omega
    left; exact ⟨by simp [-aIsList, ml_shape_fast_shape_valid_scan, enc, e1, e2], by simp, by simpa [posProd]⟩
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨hd1, hds⟩ := ints_cons.1 hd
    have hf' : ds.length < f := by simpa using hf
    have hP : Fix p := ⟨by omega, by omega⟩
    have g1 : aIn61 (AVal.int p) = true := by simp only [aIn61, decide_eq_true (show _ ∧ _ from hP)]
    have key : ml_shape_fast_shape_valid_scan (f + 1) (enc (d :: ds)) (AVal.int p) =
        aRet61 (if d < 0 ∨ 1125899906842623 < d then AVal.int 0
          else if d = 0 then ml_shape_fast_shape_valid_scan f (enc ds) (AVal.int p)
          else if p < 1073741824 ∧ d < 1073741824 then
            (if aTruth (aFxGt (aFxMul (AVal.int p) (AVal.int d)) (AVal.int 1125899906842623)) then AVal.int 0
              else ml_shape_fast_shape_valid_scan f (enc ds) (aFxMul (AVal.int p) (AVal.int d)))
          else AVal.int (-1)) := by
      dsimp only [ml_shape_fast_shape_valid_scan, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
      simp only [g1, aGuard, ite_true, fxeq_int hd1 c2, fxlt_int hP c0, fxlt_int hd1 c0, Bool.false_eq_true, ite_false]
      by_cases h1 : d < 0
      · simp [-aFxGt, -aFxMul, h1]
      by_cases h2 : 1125899906842623 < d
      · simp [-aFxGt, -aFxMul, -aRet61, h1, h2]
      by_cases h3 : d = 0
      · simp [-aFxGt, -aFxMul, -aRet61, h3]
      by_cases h4 : p < 1073741824 <;> by_cases h5 : d < 1073741824 <;>
        simp [-aFxGt, -aFxMul, -aRet61, h1, h2, h3, h4, h5]
    rw [key]
    by_cases h1 : d < 0 ∨ 1125899906842623 < d
    · right; left
      refine ⟨by simp [h1], ?_⟩
      intro ⟨h3, h4⟩
      have h5 := posProd_pos (ds := ds) (fun x hx => h3 x (by simp [hx]))
      have h6 := h3 d (by simp)
      have h6' : d ≠ 0 := by omega
      have h7 : d * 1 ≤ d * posProd ds := Int.mul_le_mul_of_nonneg_left h5 (by omega)
      have h8 : 1 * (d * posProd ds) ≤ p * (d * posProd ds) := Int.mul_le_mul_of_nonneg_right hp (by omega)
      simp only [posProd, h6', ite_false] at h4
      omega
    by_cases h3 : d = 0
    · subst h3
      rw [ite_eq_right h1, ite_eq_left rfl]
      rcases ih p f hds hp hp' hf' with ⟨a, b, c⟩ | ⟨a, b⟩ | a
      · left; exact ⟨by rw [a]; simp, by simpa using b, by simpa [posProd] using c⟩
      · right; left; exact ⟨by rw [a]; simp, by simpa [posProd] using b⟩
      · right; right; rw [a]; simp
    by_cases h4 : p < 1073741824 ∧ d < 1073741824
    · have m := small_mul (a := p) (b := d) ⟨by omega, h4.1⟩ ⟨by omega, h4.2⟩
      have m' : Fix (p * d) := ⟨by omega, by omega⟩
      simp only [h1, h3, h4, and_self, ite_true, ite_false, fxmul_int hP hd1 m', fxgt_int m' c1, aTruth_aBool,
        decide_eq_true_eq]
      have h7 : 1 * 1 ≤ p * d := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
      by_cases h5 : 1125899906842623 < p * d
      · right; left
        refine ⟨by simp [h5], ?_⟩
        intro ⟨h8, h9⟩
        have h10 := posProd_pos (ds := ds) (fun x hx => h8 x (by simp [hx]))
        have h12 : p * d * 1 ≤ p * d * posProd ds := Int.mul_le_mul_of_nonneg_left h10 (by omega)
        simp only [posProd, h3, ite_false, ← Int.mul_assoc] at h9
        omega
      · simp only [h5, ite_false]
        rcases ih (p * d) f hds (by omega) (by omega) hf' with ⟨a, b, c⟩ | ⟨a, b⟩ | a
        · left
          refine ⟨by rw [a]; simp, ?_, by simpa [posProd, h3, Int.mul_assoc] using c⟩
          intro x hx
          rcases List.mem_cons.1 hx with hx | hx
          · omega
          · exact b x hx
        · right; left
          refine ⟨by rw [a]; simp, fun ⟨h8, h9⟩ => b ⟨fun x hx => h8 x (by simp [hx]), ?_⟩⟩
          simpa [posProd, h3, Int.mul_assoc] using h9
        · right; right; rw [a]; simp
    · right; right
      simp [h1, h3, h4]

private theorem fast_valid_eq (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 2 < f) :
    ml_shape_fast_fast_shape_valid_p f (enc ds) = if Valid ds then aTrue else AVal.nil := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have hv := valid_eq ds f hd (by omega)
  rcases valid_scan_cases ds 1 f hd (by omega) (by omega) (by omega) with ⟨a, b, c⟩ | ⟨a, b⟩ | a
  · have h : Valid ds := ⟨b, by omega⟩
    simp [-aIsList, ml_shape_fast_fast_shape_valid_p, a, h, aFxHalf]
  · have h : ¬ Valid ds := fun h => b ⟨h.1, by have := h.2; omega⟩
    simp [-aIsList, ml_shape_fast_fast_shape_valid_p, a, h, aFxHalf]
  · by_cases h : Valid ds <;>
      simp [-aIsList, ml_shape_fast_fast_shape_valid_p, a, h, hv, aFxHalf]

/-- One contiguity step: the next expected stride, -1 for a mismatch, -2 to defer. -/
private def stepOut (d s e : Int) : Int :=
  if e < 0 then e else if d ≤ 1 then e else if s = e then
    (if e < 1073741824 ∧ d < 1073741824 then e * d else -2) else -1

omit [AValModel] in
private theorem stepOut_fix {d s e : Int} (he : Fix e) : Fix (stepOut d s e) := by
  have h := he
  obtain ⟨h1, h2⟩ := h
  unfold stepOut
  split
  · exact he
  · split
    · exact he
    · split
      · split
        · next h => have := small_mul (a := e) (b := d) (by omega) (by omega); exact ⟨by omega, by omega⟩
        · decide
      · decide

private theorem step_eq {d s e : Int} (hd : Fix d) (hs : Fix s) (he : Fix e) :
    ml_shape_fast_contig_step (AVal.int d) (AVal.int s) (AVal.int e) = AVal.int (stepOut d s e) := by
  have c0 : Fix 1073741824 := by decide
  have c1 : Fix 1 := by decide
  have c2 : Fix 0 := by decide
  have g : ∀ {x : Int}, Fix x → aIn61 (AVal.int x) = true := fun {x} h => by
    simp only [aIn61, decide_eq_true (show _ ∧ _ from h)]
  have hr := ret_int (stepOut_fix (d := d) (s := s) he)
  unfold ml_shape_fast_contig_step
  simp only [g hd, g hs, g he, aGuard, ite_true, fxlt_int he c2, fxle_int hd c1, fxeq_int hs he, fxlt_int he c0,
    fxlt_int hd c0, aTruth_aBool, decide_eq_true_eq]
  rw [← hr]
  unfold stepOut
  by_cases h1 : e < 0
  · simp [-aRet61, h1]
  by_cases h2 : d ≤ 1
  · simp [-aRet61, h1, h2]
  by_cases h3 : s = e
  · by_cases h4 : e < 1073741824
    · by_cases h5 : d < 1073741824
      · have := small_mul (a := e) (b := d) (by omega) (by omega)
        have m : Fix (e * d) := ⟨by omega, by omega⟩
        simp only [h1, h2, h3, h4, h5, fxmul_int he hd m, ite_false, ite_true, decide_true, aTruth_aBool, and_self]
      · simp only [h1, h2, h3, h4, h5, ite_false, ite_true, decide_false, aTruth_aBool, and_false,
          Bool.false_eq_true]
    · simp only [h1, h2, h3, h4, ite_false, ite_true, aTruth, false_and, Bool.false_eq_true]
  · simp only [h1, h2, h3, ite_false]

omit [AValModel] in
private theorem step_scan (d s e : Int) (rs ss : List Int) (he : 0 ≤ e) :
    (stepOut d s e = -2) ∨ (stepOut d s e = -1 ∧ ¬ Scan (d :: rs) (s :: ss) e) ∨
      (0 ≤ stepOut d s e ∧ (Scan (d :: rs) (s :: ss) e ↔ Scan rs ss (stepOut d s e))) := by
  have h1 : ¬ e < 0 := by omega
  unfold stepOut
  by_cases h2 : d ≤ 1
  · have h3 : ¬ 1 < d := by omega
    right; right; simp [h1, h2, h3, he, Scan]
  · have h3 : 1 < d := by omega
    by_cases h4 : s = e
    · by_cases h5 : e < 1073741824 ∧ d < 1073741824
      · have := small_mul (a := e) (b := d) (by omega) (by omega)
        right; right; simp [h1, h2, h3, h4, h5, Scan, this.1]
      · left; simp [h1, h2, h4, h5]
    · right; left; simp [h1, h2, h4, Scan]

omit [AValModel] in
private theorem scan_last (d s e : Int) : Scan [d] [s] e ↔ d ≤ 1 ∨ s = e := by
  simp only [Scan, and_true]
  constructor
  · rintro (h | ⟨-, h⟩) <;> simp [h]
  · intro h
    by_cases h1 : d ≤ 1
    · exact Or.inl h1
    · exact Or.inr ⟨by omega, h.resolve_left h1⟩

omit [AValModel] in
/-- Threads the expected stride and the remaining scan condition through one step. -/
private theorem step_chain {P : Prop} (d s e : Int) (rs ss : List Int)
    (h : e = -2 ∨ (e = -1 ∧ ¬ P) ∨ (0 ≤ e ∧ (P ↔ Scan (d :: rs) (s :: ss) e))) :
    stepOut d s e = -2 ∨ (stepOut d s e = -1 ∧ ¬ P) ∨ (0 ≤ stepOut d s e ∧ (P ↔ Scan rs ss (stepOut d s e))) := by
  rcases h with h | ⟨h, h2⟩ | ⟨h, h2⟩
  · left; simp [stepOut, h]
  · right; left; exact ⟨by simp [stepOut, h], h2⟩
  · rcases step_scan d s e rs ss h with h3 | ⟨h3, h4⟩ | ⟨h3, h4⟩
    · exact Or.inl h3
    · exact Or.inr (Or.inl ⟨h3, fun p => h4 (h2.1 p)⟩)
    · exact Or.inr (Or.inr ⟨h3, h2.trans h4⟩)

private theorem contig_scan (ds ss : List Int) (f : Nat) (hf : ds.length < f) (hl : ds.length = ss.length) :
    (0 ∈ ds ∧ ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = aTrue) ∨
    (0 ∉ ds ∧ Scan ds.reverse ss.reverse 1 ∧ ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = aTrue) ∨
    (0 ∉ ds ∧ ¬ Scan ds.reverse ss.reverse 1 ∧
      ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = AVal.nil) := by
  by_cases hz : (0 : Int) ∈ ds
  · left
    exact ⟨hz, by simp [-aIsList, -aLength, ml_shape_shape_is_contiguous_p, zero_dim_eq ds f hf, hz, hl]⟩
  · right
    have h1 := contig_rev_iff ds.reverse ss.reverse 1 f (by simpa using hl) (by simpa using hf)
    have hs := rev_enc_nil ss f (by omega)
    rcases h1 with ⟨a, b⟩ | ⟨a, b⟩
    · left; exact ⟨hz, a, by simp [-aIsList, -aLength, ml_shape_shape_is_contiguous_p, zero_dim_eq ds f hf, hz,
        rev_enc_nil ds f hf, hs, hl, b]⟩
    · right; exact ⟨hz, a, by simp [-aIsList, -aLength, ml_shape_shape_is_contiguous_p, zero_dim_eq ds f hf, hz,
        rev_enc_nil ds f hf, hs, hl, b]⟩

private theorem contig_rank (ds ss : List Int) (f : Nat) (hl : ds.length ≠ ss.length) :
    ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = AVal.nil := by
  have h : ¬ (ds.length : Int) = ss.length := by omega
  simp [-aIsList, -aLength, ml_shape_shape_is_contiguous_p, h]

omit [AValModel] in
private theorem or_truth (a b : AVal) : aTruth (if aTruth a then a else b) = (aTruth a || aTruth b) := by
  cases h : aTruth a
  · rfl
  · simp only [ite_true, h, Bool.true_or]

omit [AValModel] in
private theorem or_bool (p q : Bool) : (if aTruth (aBool p) then aBool p else aBool q) = aBool (p || q) := by
  cases p <;> cases q <;> rfl

/-- Outermost dimension of the fast check: defer, reject, or compare the last stride. -/
private theorem finish {P : Prop} {V : AVal} {d s e : Int} (hd : Fix d) (hs : Fix s) (he : Fix e)
    (hV : (P ∧ V = aTrue) ∨ (¬ P ∧ V = AVal.nil))
    (h : e = -2 ∨ (e = -1 ∧ ¬ P) ∨ (0 ≤ e ∧ (P ↔ Scan [d] [s] e))) :
    (if aTruth (aFxEq (AVal.int e) (AVal.int (-2))) then V
      else if aTruth (aFxLt (AVal.int e) (AVal.int 0)) then AVal.nil
      else if aTruth (aFxLe (AVal.int d) (AVal.int 1)) then aFxLe (AVal.int d) (AVal.int 1)
        else aFxEq (AVal.int s) (AVal.int e)) = V := by
  rw [fxeq_int he (by decide), fxlt_int he (by decide), fxle_int hd (by decide), fxeq_int hs he, or_bool, aTruth_aBool,
    aTruth_aBool]
  rcases h with h | ⟨h, h2⟩ | ⟨h, h2⟩
  · simp [h]
  · subst h
    rcases hV with ⟨h3, -⟩ | ⟨-, h3⟩
    · exact absurd h3 h2
    · simp [h3]
  · have h3 : ¬ e = -2 := by omega
    have h4 : ¬ e < 0 := by omega
    rw [scan_last] at h2
    rcases hV with ⟨h5, h6⟩ | ⟨h5, h6⟩
    · have := h2.1 h5
      simp only [h3, h4, h6, decide_false, Bool.false_eq_true, ite_false]
      rcases this with h | h <;> simp [h]
    · rw [h2] at h5
      simp only [not_or] at h5
      simp [h3, h4, h6, h5]

private theorem fast_contig_eq (ds ss : List Int) (f : Nat) (hd : Ints ds) (hs : Ints ss)
    (hf : ds.length < f) :
    ml_shape_fast_fast_is_contiguous_p f (enc ds) (enc ss) = ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) := by
  have c1 : Fix 1 := by decide
  have c0 : Fix 0 := by decide
  match ds, ss with
  | [], [] =>
    rcases contig_scan [] [] f hf rfl with ⟨h, -⟩ | ⟨-, -, h⟩ | ⟨-, h, -⟩
    · simp at h
    · rw [h]; rfl
    · simp [Scan] at h
  | [], s :: ss => rw [contig_rank _ _ _ (by simp)]; rfl
  | d :: ds, [] => rw [contig_rank _ _ _ (by simp)]; rfl
  | [a], [s] =>
    have ha := (ints_cons.1 hd).1
    have hs := (ints_cons.1 hs).1
    dsimp only [ml_shape_fast_fast_is_contiguous_p, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, fxle_int ha c1, fxeq_int hs c1, or_bool]
    rcases contig_scan [a] [s] f hf rfl with ⟨h, h2⟩ | ⟨-, h, h2⟩ | ⟨-, h, h2⟩ <;> simp only [enc] at h2 <;> rw [h2]
    · have : 0 = a := by simpa using h
      simp [← this]
    · simp only [List.reverse_cons, List.reverse_nil, List.nil_append, scan_last] at h
      rcases h with h | h <;> simp [h]
    · simp only [List.reverse_cons, List.reverse_nil, List.nil_append, scan_last, not_or] at h
      simp [h]
  | [a], s :: s1 :: ss => rw [contig_rank _ _ _ (by simp)]; rfl
  | a :: b :: ds, [s] => rw [contig_rank _ _ _ (by simp)]; rfl
  | [a, b], [s, u] =>
    have hq := contig_scan [a, b] [s, u] f hf rfl
    obtain ⟨ha', hd⟩ := ints_cons.1 hd
    have hb' := (ints_cons.1 hd).1
    obtain ⟨hs', hs⟩ := ints_cons.1 hs
    have hu' := (ints_cons.1 hs).1
    have p0 : (1 : Int) = -2 ∨ ((1 : Int) = -1 ∧ ¬ Scan [b, a] [u, s] 1) ∨
        (0 ≤ (1 : Int) ∧ (Scan [b, a] [u, s] 1 ↔ Scan [b, a] [u, s] 1)) :=
      Or.inr (Or.inr ⟨by decide, Iff.rfl⟩)
    have x1 := step_eq hb' hu' c1
    have p1 := step_chain _ _ _ _ _ p0
    have f1 := stepOut_fix (d := b) (s := u) c1
    dsimp only [ml_shape_fast_fast_is_contiguous_p, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [or_truth]
    simp only [ite_true, Bool.false_eq_true, ite_false, fxeq_int ha' c0, fxeq_int hb' c0,
      aTruth_aBool, x1]
    simp only [enc, List.reverse_cons, List.reverse_nil, List.nil_append, List.cons_append] at hq
    rcases hq with ⟨h, h2⟩ | ⟨h, h2⟩ | ⟨h, h2⟩
    · rw [h2]; simp at h; rcases h with h | h <;> simp [← h]
    all_goals
      have hz : ¬ a = 0 ∧ ¬ b = 0 := by
        simp only [List.mem_cons, List.not_mem_nil, or_false, not_or] at h; omega
      simp only [hz, decide_false, Bool.or_self, Bool.false_eq_true, ite_false]
    · exact finish ha' hs' f1 (Or.inl h2) p1
    · exact finish ha' hs' f1 (Or.inr h2) p1
  | [a, b], s :: u :: v :: ss => rw [contig_rank _ _ _ (by simp)]; rfl
  | a :: b :: c :: ds, [s, u] => rw [contig_rank _ _ _ (by simp)]; rfl
  | [a, b, c], [s, u, v] =>
    have hq := contig_scan [a, b, c] [s, u, v] f hf rfl
    obtain ⟨ha', hd⟩ := ints_cons.1 hd
    obtain ⟨hb', hd⟩ := ints_cons.1 hd
    have hc' := (ints_cons.1 hd).1
    obtain ⟨hs', hs⟩ := ints_cons.1 hs
    obtain ⟨hu', hs⟩ := ints_cons.1 hs
    have hv' := (ints_cons.1 hs).1
    have p0 : (1 : Int) = -2 ∨ ((1 : Int) = -1 ∧ ¬ Scan [c, b, a] [v, u, s] 1) ∨
        (0 ≤ (1 : Int) ∧ (Scan [c, b, a] [v, u, s] 1 ↔ Scan [c, b, a] [v, u, s] 1)) :=
      Or.inr (Or.inr ⟨by decide, Iff.rfl⟩)
    have x1 := step_eq hc' hv' c1
    have p1 := step_chain _ _ _ _ _ p0
    have f1 := stepOut_fix (d := c) (s := v) c1
    have x2 := step_eq hb' hu' f1
    have p2 := step_chain _ _ _ _ _ p1
    have f2 := stepOut_fix (d := b) (s := u) f1
    dsimp only [ml_shape_fast_fast_is_contiguous_p, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [or_truth]
    simp only [ite_true, Bool.false_eq_true, ite_false, fxeq_int ha' c0, fxeq_int hb' c0, fxeq_int hc' c0,
      aTruth_aBool, x1, x2]
    simp only [enc, List.reverse_cons, List.reverse_nil, List.nil_append, List.cons_append] at hq
    rcases hq with ⟨h, h2⟩ | ⟨h, h2⟩ | ⟨h, h2⟩
    · rw [h2]; simp at h; rcases h with h | h | h <;> simp [← h]
    all_goals
      have hz : ¬ a = 0 ∧ ¬ b = 0 ∧ ¬ c = 0 := by
        simp only [List.mem_cons, List.not_mem_nil, or_false, not_or] at h; omega
      simp only [hz, decide_false, Bool.or_self, Bool.false_eq_true, ite_false]
    · exact finish ha' hs' f2 (Or.inl h2) p2
    · exact finish ha' hs' f2 (Or.inr h2) p2
  | [a, b, c], s :: u :: v :: w :: ss => rw [contig_rank _ _ _ (by simp)]; rfl
  | a :: b :: c :: d :: ds, [s, u, v] => rw [contig_rank _ _ _ (by simp)]; rfl
  | [a, b, c, d], [s, u, v, w] =>
    have hq := contig_scan [a, b, c, d] [s, u, v, w] f hf rfl
    obtain ⟨ha', hd⟩ := ints_cons.1 hd
    obtain ⟨hb', hd⟩ := ints_cons.1 hd
    obtain ⟨hc', hd⟩ := ints_cons.1 hd
    have hd' := (ints_cons.1 hd).1
    obtain ⟨hs', hs⟩ := ints_cons.1 hs
    obtain ⟨hu', hs⟩ := ints_cons.1 hs
    obtain ⟨hv', hs⟩ := ints_cons.1 hs
    have hw' := (ints_cons.1 hs).1
    have p0 : (1 : Int) = -2 ∨ ((1 : Int) = -1 ∧ ¬ Scan [d, c, b, a] [w, v, u, s] 1) ∨
        (0 ≤ (1 : Int) ∧ (Scan [d, c, b, a] [w, v, u, s] 1 ↔ Scan [d, c, b, a] [w, v, u, s] 1)) :=
      Or.inr (Or.inr ⟨by decide, Iff.rfl⟩)
    have x1 := step_eq hd' hw' c1
    have p1 := step_chain _ _ _ _ _ p0
    have f1 := stepOut_fix (d := d) (s := w) c1
    have x2 := step_eq hc' hv' f1
    have p2 := step_chain _ _ _ _ _ p1
    have f2 := stepOut_fix (d := c) (s := v) f1
    have x3 := step_eq hb' hu' f2
    have p3 := step_chain _ _ _ _ _ p2
    have f3 := stepOut_fix (d := b) (s := u) f2
    dsimp only [ml_shape_fast_fast_is_contiguous_p, enc, isList_pair, aGuardTy, null_nil, null_pair, aCar, aCdr]
    simp only [or_truth]
    simp only [ite_true, Bool.false_eq_true, ite_false, fxeq_int ha' c0, fxeq_int hb' c0, fxeq_int hc' c0,
      fxeq_int hd' c0,
      aTruth_aBool, x1, x2, x3]
    simp only [enc, List.reverse_cons, List.reverse_nil, List.nil_append, List.cons_append] at hq
    rcases hq with ⟨h, h2⟩ | ⟨h, h2⟩ | ⟨h, h2⟩
    · rw [h2]; simp at h; rcases h with h | h | h | h <;> simp [← h]
    all_goals
      have hz : ¬ a = 0 ∧ ¬ b = 0 ∧ ¬ c = 0 ∧ ¬ d = 0 := by
        simp only [List.mem_cons, List.not_mem_nil, or_false, not_or] at h; omega
      simp only [hz, decide_false, Bool.or_self, Bool.false_eq_true, ite_false]
    · exact finish ha' hs' f3 (Or.inl h2) p3
    · exact finish ha' hs' f3 (Or.inr h2) p3
  | [a, b, c, d], s :: u :: v :: w :: x :: ss => rfl
  | a :: b :: c :: d :: e :: ds, s :: u :: v :: w :: ss => rfl

/-- Encoding of a partial broadcast: a list, or the `fail` marker. -/
private def encOpt : Option (List Int) → AVal
  | some r => enc r
  | none => AVal.sym "fail"

omit [AValModel] in
private theorem eq_fail (r : List Int) : aEq (enc r) (AVal.sym "fail") = AVal.nil := by cases r <;> rfl

private theorem zip_eq (xs ys : List Int) (f : Nat) (hx : Valid xs) (hy : Valid ys)
    (hl : xs.length = ys.length) (hf : xs.length < f) :
    ml_shape_fast_bcast_zip f (enc xs) (enc ys) = encOpt (zipR xs ys) := by
  have c1 : Fix 1 := by decide
  have c0 : Fix 0 := by decide
  induction xs generalizing ys f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    cases ys with
    | nil => rfl
    | cons y ys => simp at hl
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    cases ys with
    | nil => simp at hl
    | cons y ys =>
      obtain ⟨a1, a2, a3⟩ := valid_cons hx
      obtain ⟨b1, b2, b3⟩ := valid_cons hy
      have hX : Fix x := ⟨by omega, by omega⟩
      have hY : Fix y := ⟨by omega, by omega⟩
      have h := ih ys f a3 b3 (by simpa using hl) (by simpa using hf)
      dsimp only [ml_shape_fast_bcast_zip, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
      simp only [ite_true, Bool.false_eq_true, ite_false, fxeq_int hX hY, fxeq_int hX c1, fxeq_int hY c1,
        aTruth_aBool, decide_eq_true_eq, h]
      have done : ∀ k : Int, 0 ≤ k → Fix k →
          (if aTruth (aFxLt (AVal.int k) (AVal.int 0)) then AVal.sym "fail" else
            if aTruth (aEq (encOpt (zipR xs ys)) (AVal.sym "fail")) then AVal.sym "fail"
            else aCons (AVal.int k) (encOpt (zipR xs ys))) = encOpt ((zipR xs ys).map (k :: ·)) := by
        intro k h1 h2
        have h3 : ¬ k < 0 := by omega
        simp only [fxlt_int h2 c0, aTruth_aBool, h3, decide_false, Bool.false_eq_true, ite_false]
        cases zipR xs ys with
        | none => rfl
        | some r => simp only [encOpt, eq_fail, Option.map_some]; rfl
      by_cases h1 : x = y
      · simp only [h1, ite_true, zipR, hop, Option.bind_some]; exact done y b1 hY
      · by_cases h2 : x = 1
        · subst h2
          simp only [h1, ite_true, ite_false, zipR, hop, Option.bind_some]; exact done y b1 hY
        · by_cases h3 : y = 1
          · subst h3
            simp only [h2, ite_true, ite_false, zipR, hop, Option.bind_some]; exact done x a1 hX
          · simp only [h1, h2, h3, ite_false, zipR, hop, Option.bind_none]; rfl

private theorem lead_eq (ls xs ys : List Int) (f : Nat) (hx : Valid (ls ++ xs)) (hy : Valid ys)
    (hl : xs.length = ys.length) (hf : ls.length + xs.length + 1 < f) (hb : ls.length < 1000000000) :
    ml_shape_fast_bcast_lead f (enc (ls ++ xs)) (AVal.int ls.length) (enc ys) =
      encOpt ((zipR xs ys).map (ls ++ ·)) := by
  have c1 : Fix 1 := by decide
  have c0 : Fix 0 := by decide
  induction ls generalizing f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h := zip_eq xs ys f hx hy hl (by simp at hf; omega)
    simp only [ml_shape_fast_bcast_lead, isList_enc, aGuardTy, ite_true, List.nil_append]
    simp [-aIsList, h, aFxHalf]
  | cons k ls ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h := ih f (valid_cons hx).2.2 (by simp at hf ⊢; omega) (by simp at hb; omega)
    simp only [List.length_cons] at hf hb
    have hN : Fix ((k :: ls).length : Int) := ⟨by omega, by simp only [List.length_cons]; omega⟩
    have hM : Fix (((k :: ls).length : Int) - 1) := ⟨by omega, by simp only [List.length_cons]; omega⟩
    have hg : aIn61 (AVal.int ((k :: ls).length : Int)) = true := by
      simp only [aIn61, decide_eq_true (show _ ∧ _ from hN)]
    have h2 : ((k :: ls).length : Int) - 1 = ls.length := by simp
    have h3 : ¬ ((k :: ls).length : Int) ≤ 0 := by simp only [List.length_cons]; omega
    simp only [ml_shape_fast_bcast_lead, isList_enc, aGuardTy, ite_true, hg, aGuard, fxle_int hN c0,
      fxsub_int hN c1 hM, aTruth_aBool, decide_eq_true_eq, h3, ite_false, h2, List.cons_append, enc, aCar, aCdr,
      isList_pair, h]
    cases zipR xs ys with
    | none => rfl
    | some r => simp only [Option.map_some, encOpt, eq_fail]; rfl

omit [AValModel] in
private theorem zipR_snoc (xs ys : List Int) (x y : Int) (hl : xs.length = ys.length) :
    zipR (xs ++ [x]) (ys ++ [y]) = (zipR xs ys).bind fun t => (hop x y).map fun h => t ++ [h] := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all [zipR]; cases hop x y <;> rfl
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys =>
      simp only [List.cons_append, zipR, ih ys (by simpa using hl)]
      cases hop a b <;> cases zipR xs ys <;> cases hop x y <;> simp

omit [AValModel] in
private theorem zipR_reverse (xs ys : List Int) (hl : xs.length = ys.length) :
    zipR xs.reverse ys.reverse = (zipR xs ys).map List.reverse := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all [zipR]
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys =>
      have hl' : xs.length = ys.length := by simpa using hl
      rw [List.reverse_cons, List.reverse_cons, zipR_snoc _ _ _ _ (by simpa using hl'), ih ys hl']
      simp only [zipR]
      cases hop a b <;> cases zipR xs ys <;> simp

omit [AValModel] in
private theorem zipR_longer (xs ys ws : List Int) (hl : xs.length = ys.length) :
    zipR (xs ++ ws) ys = (zipR xs ys).map (· ++ ws) := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all [zipR]
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys =>
      simp only [List.cons_append, zipR, ih ys (by simpa using hl)]
      cases hop a b <;> cases zipR xs ys <;> simp

omit [AValModel] in
/-- Forward zip with copied leading dimensions, seen from the last dimension. -/
private theorem zipR_lead (ls xs ys : List Int) (hl : xs.length = ys.length) :
    zipR (ls ++ xs).reverse ys.reverse = ((zipR xs ys).map (ls ++ ·)).map List.reverse := by
  rw [List.reverse_append, zipR_longer _ _ _ (by simpa using hl), zipR_reverse _ _ hl]
  cases zipR xs ys <;> simp

/-- Longer shape first: the fast scan computes the reversed broadcast. -/
private theorem lead_scan (a b : List Int) (f : Nat) (ha : Valid a) (hb : Valid b) (hl : b.length ≤ a.length)
    (hf : a.length + 1 < f) (hg : a.length < 1000000000) :
    ∃ o, ml_shape_fast_bcast_lead f (enc a) (AVal.int ((a.length : Int) - b.length)) (enc b) = encOpt o ∧
      zipR a.reverse b.reverse = o.map List.reverse := by
  have h1 : a = a.take (a.length - b.length) ++ a.drop (a.length - b.length) := (List.take_append_drop _ _).symm
  have h2 : (a.drop (a.length - b.length)).length = b.length := by simp; omega
  have h3 : ((a.take (a.length - b.length)).length : Int) = (a.length : Int) - b.length := by simp; omega
  refine ⟨(zipR (a.drop (a.length - b.length)) b).map (a.take (a.length - b.length) ++ ·), ?_, ?_⟩
  · have h4 := lead_eq (a.take (a.length - b.length)) (a.drop (a.length - b.length)) b f (h1 ▸ ha) hb h2
      (by have := congrArg List.length h1; simp only [List.length_append] at this; omega) (by omega)
    rw [← h1, h3] at h4
    exact h4
  · have h4 := zipR_lead (a.take (a.length - b.length)) (a.drop (a.length - b.length)) b h2
    rwa [← h1] at h4

private theorem res_id (v : AVal) (f : Nat) (hf : 0 < f) :
    ml_shape_fast_shape_res_id f (AVal.pair (AVal.sym "ok") v) (AVal.str []) = AVal.pair (AVal.sym "ok") v := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  simp only [ml_shape_fast_shape_res_id, tag_done]; rfl

private theorem fast_broadcast_eq (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b)
    (hf : a.length + b.length + 5 < f) (hg : a.length + b.length < 1000000000) :
    ml_shape_fast_fast_shape_broadcast f (enc a) (enc b) = ml_shape_shape_broadcast f (enc a) (enc b) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have e1 := broadcast_eq a b (f + 1) ha hb (by omega)
  have e2 := broadcast_eq a b f ha hb (by omega)
  have e3 : ml_shape_shape_broadcast (f + 1) (enc a) (enc b) = ml_shape_shape_broadcast f (enc a) (enc b) :=
    e1.trans e2.symm
  have hp : aIsPair (ml_shape_shape_broadcast f (enc a) (enc b)) = true := by
    rw [e2]; repeat' split
    all_goals rfl
  have v1 := fast_valid_eq a f ha (by omega)
  have v2 := fast_valid_eq b f hb (by omega)
  have c0 : Fix 0 := by decide
  have hA : Fix (a.length : Int) := ⟨by omega, by omega⟩
  have hB : Fix (b.length : Int) := ⟨by omega, by omega⟩
  have hD : Fix ((a.length : Int) - b.length) := ⟨by omega, by omega⟩
  have hE : Fix ((b.length : Int) - a.length) := ⟨by omega, by omega⟩
  have hn : ¬ (a.length : Int) < 0 := by omega
  rw [e3]
  simp only [ml_shape_fast_fast_shape_broadcast, isList_enc, aGuardTy, ite_true, v1, v2, length_enc,
    fxlt_int hA c0, fxge_int hA hB, aTruth_aBool, decide_eq_true_eq, hn, ite_false, fxsub_int hA hB hD,
    fxsub_int hB hA hE]
  by_cases h1 : Valid a
  case neg => simp [-aIsList, -aIsPair, h1, hp]
  by_cases h2 : Valid b
  case neg => simp [-aIsList, -aIsPair, h1, h2, hp]
  have ⟨o, ho, hz⟩ : ∃ o, (if (b.length : Int) ≤ a.length then
      ml_shape_fast_bcast_lead f (enc a) (AVal.int ((a.length : Int) - b.length)) (enc b)
      else ml_shape_fast_bcast_lead f (enc b) (AVal.int ((b.length : Int) - a.length)) (enc a)) = encOpt o ∧
      zipR a.reverse b.reverse = o.map List.reverse := by
    by_cases h : (b.length : Int) ≤ a.length
    · simp only [h, ite_true]; exact lead_scan a b f h1 h2 (by omega) (by omega) (by omega)
    · simp only [h, ite_false]; rw [zipR_comm]; exact lead_scan b a f h2 h1 (by omega) (by omega) (by omega)
  simp only [h1, h2, ite_true, truth_true, ho]
  cases o with
  | none =>
    have h3 : aTruth (aNot (aEq (encOpt none) (AVal.sym "fail"))) = false := rfl
    simp only [h3, Bool.false_eq_true, ite_false]
    simp [-aIsPair, hp]
  | some r =>
    have hp1 := zipR_props _ _ _ hz
    have hr : Ints r := fun d hd => by
      rcases hp1.2.1 d (by simpa using hd) with h | h
      · exact ha d (by simpa using h)
      · exact hb d (by simpa using h)
    have v3 := fast_valid_eq r f hr (by have := hp1.1; simp at this; omega)
    have he : ml_shape_shape_broadcast f (enc a) (enc b) = if Valid r then okList r else errMsg msgOverflow := by
      rw [e2]; simp [h1, h2, hz]
    simp only [encOpt, eq_fail]
    by_cases h3 : Valid r
    · simp only [v3, h3, ite_true, aCons, res_id _ f (by omega), he]; rfl
    · simp [-aIsPair, v3, h3, hp]

omit [AValModel] in
private theorem g61 {x : Int} (h : Fix x) : aIn61 (AVal.int x) = true := by
  simp only [aIn61, decide_eq_true (show _ ∧ _ from h)]

omit [AValModel] in
private theorem ints_getD {xs : List Int} (h : Ints xs) (k : Nat) : Fix (xs.getD k 0) := by
  induction xs generalizing k with
  | nil => exact ⟨by simp, by simp⟩
  | cons x xs ih => cases k with
    | zero => exact (ints_cons.1 h).1
    | succ k => simpa using ih (ints_cons.1 h).2 k

private theorem nth_enc (xs : List Int) (k f : Nat) (hx : Ints xs) (hk : k < 1000000000) (hf : xs.length < f) :
    ml_shape_nth_int f (enc xs) (AVal.int k) = AVal.int (xs.getD k 0) := by
  induction xs generalizing k f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    simp [-aIsList, -aIn61, ml_shape_nth_int, enc, g]; simp
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨h1, h2⟩ := ints_cons.1 hx
    have g := g61 (x := k) ⟨by omega, by omega⟩
    cases k with
    | zero =>
      have h3 : aRet61 (AVal.int x) = AVal.int x := ret_int h1
      simp only [Int.ofNat_zero] at g
      simp [-aIsList, -aIn61, -aRet61, ml_shape_nth_int, enc, g, h3]
    | succ k =>
      have h3 := ih k f h2 (by omega) (by simpa using hf)
      have h4 := ret_int (ints_getD h2 k)
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) = 0 := by omega
      dsimp only [ml_shape_nth_int, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
      simp only [ite_true, Bool.false_eq_true, ite_false, g, aGuard, aNumEq, h6, decide_false, aTruth_aBool, aSub, h5,
        h3, h4, List.getD_cons_succ]

private theorem set_enc (xs : List Int) (k f : Nat) (v : Int) (hv : Fix v) (hk : k < 1000000000)
    (hf : xs.length < f) :
    ml_shape_set_nth_int f (enc xs) (AVal.int k) (AVal.int v) = enc (xs.set k v) := by
  have gv := g61 hv
  induction xs generalizing k f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    simp [-aIsList, -aIn61, ml_shape_set_nth_int, enc, g, gv]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    cases k with
    | zero =>
      simp only [Int.ofNat_zero] at g
      simp [-aIsList, -aIn61, ml_shape_set_nth_int, enc, g, gv]
    | succ k =>
      have h3 := ih k f (by omega) (by simpa using hf)
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) = 0 := by omega
      dsimp only [ml_shape_set_nth_int, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
      simp only [ite_true, Bool.false_eq_true, ite_false, g, gv, aGuard, aNumEq, h6, decide_false, aTruth_aBool,
        aSub, h5,
        h3, List.set_cons_succ, aCons, isList_pair, enc]

private theorem remove_enc (xs : List Int) (k f : Nat) (hk : k < 1000000000) (hf : xs.length < f) :
    ml_shape_remove_nth_int f (enc xs) (AVal.int k) = enc (xs.eraseIdx k) := by
  induction xs generalizing k f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    simp [-aIsList, -aIn61, ml_shape_remove_nth_int, enc, g]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    cases k with
    | zero =>
      simp only [Int.ofNat_zero] at g
      simp [-aIsList, -aIn61, ml_shape_remove_nth_int, enc, g]
    | succ k =>
      have h3 := ih k f (by omega) (by simpa using hf)
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) = 0 := by omega
      dsimp only [ml_shape_remove_nth_int, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
      simp only [ite_true, Bool.false_eq_true, ite_false, g, aGuard, aNumEq, h6, decide_false, aTruth_aBool, aSub, h5,
        h3, List.eraseIdx_cons_succ, aCons, isList_pair, enc]

private theorem take_enc (xs : List Int) (k f : Nat) (hk : k < 1000000000) (hf : xs.length < f) :
    ml_shape_take_ints f (enc xs) (AVal.int k) = enc (xs.take k) := by
  induction xs generalizing k f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    by_cases h : k = 0
    · subst h; simp [-aIsList, ml_shape_take_ints, enc]
    · simp [-aIsList, -aIn61, ml_shape_take_ints, enc, g, h]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    cases k with
    | zero =>
      simp only [Int.ofNat_zero] at g
      simp [-aIsList, -aIn61, ml_shape_take_ints, enc, g]
    | succ k =>
      have h3 := ih k f (by omega) (by simpa using hf)
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) ≤ 0 := by omega
      dsimp only [ml_shape_take_ints, enc, isList_pair, aGuardTy, aCar, aCdr]
      simp only [or_truth]
      simp only [ite_true, Bool.false_eq_true, ite_false, g, aGuard, aLe, h6, decide_false, aTruth_aBool, aSub, h5,
        null_pair, Bool.or_self, h3, List.take_succ_cons, aCons, isList_pair, enc]

private theorem drop_enc (xs : List Int) (k f : Nat) (hk : k < 1000000000) (hf : xs.length < f) :
    ml_shape_drop_ints f (enc xs) (AVal.int k) = enc (xs.drop k) := by
  induction xs generalizing k f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    by_cases h : k = 0
    · subst h; simp [-aIsList, ml_shape_drop_ints, enc]
    · simp [-aIsList, -aIn61, ml_shape_drop_ints, enc, g, h]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have g := g61 (x := k) ⟨by omega, by omega⟩
    cases k with
    | zero =>
      simp only [Int.ofNat_zero] at g
      simp [-aIsList, -aIn61, ml_shape_drop_ints, enc, g]
    | succ k =>
      have h3 := ih k f (by omega) (by simpa using hf)
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) ≤ 0 := by omega
      dsimp only [ml_shape_drop_ints, enc, isList_pair, aGuardTy, aCar, aCdr]
      simp only [or_truth]
      simp only [ite_true, Bool.false_eq_true, ite_false, g, aGuard, aLe, h6, decide_false, aTruth_aBool, aSub, h5,
        null_pair, Bool.or_self, h3, List.drop_succ_cons, isList_enc]

/-- Runtime list of result fields. -/
def fields : List AVal → AVal
  | [] => AVal.nil
  | v :: vs => AVal.pair v (fields vs)

/-- Successful view result, `(ok field ...)`. -/
def okInfo (vs : List AVal) : AVal := AVal.pair (AVal.sym "ok") (fields vs)

private theorem ok_info_eq (v : AVal) (vs : List AVal) (f : Nat) (hf : 1 < f) :
    ml_shape_ok_shape_info f (AVal.pair v (fields vs)) = okInfo (v :: vs) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  simp only [ml_shape_ok_shape_info, ml_shape_info_res_id, tag_done, isList_pair]; rfl

private theorem err_info_eq (m : List UInt8) (f : Nat) (hf : 1 < f) :
    ml_shape_err_shape_info f (AVal.str m) = errMsg m := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  simp only [ml_shape_err_shape_info, ml_shape_info_res_id, tag_done]; rfl

omit [AValModel] in
private theorem isList_fields (vs : List AVal) : aIsList (fields vs) = true := by cases vs <;> rfl

private theorem push_list (xs : List Int) (vs : List AVal) :
    ml_shape_push_se (ml_shape_se_ints (enc xs)) (fields vs) = fields (enc xs :: vs) := by
  have h : aIsUnion [aIsList, aIn61] (enc xs) = true := by simp only [aIsUnion, isList_enc, Bool.true_or]
  simp only [ml_shape_push_se, ml_shape_se_ints, isList_enc, isList_fields, aGuardTy, aGuardUnion, ite_true, h, aCons,
    isList_pair, fields]

private theorem push_int {x : Int} (vs : List AVal) (hx : Fix x) :
    ml_shape_push_se (ml_shape_se_i64 (AVal.int x)) (fields vs) = fields (AVal.int x :: vs) := by
  have h : aIsUnion [aIsList, aIn61] (AVal.int x) = true := by simp only [aIsUnion, g61 hx, Bool.true_or, Bool.or_true]
  simp only [ml_shape_push_se, ml_shape_se_i64, g61 hx, isList_fields, aGuardTy, aGuard, aGuardUnion, ite_true, h,
    aCons,
    isList_pair, fields]

omit [AValModel] in
private theorem axis_eq (k n : Nat) (ax : Int) (hn : n < 1000000000) (hk : k < n)
    (ha : ax = k ∨ ax = (k : Int) - n) :
    ml_shape_normalize_shape_axis (AVal.int ax) (AVal.int n) = AVal.int k := by
  have g1 := g61 (x := ax) ⟨by omega, by omega⟩
  have g2 := g61 (x := n) ⟨by omega, by omega⟩
  have g3 := ret_int (a := k) ⟨by omega, by omega⟩
  by_cases h : ax < 0
  · have h2 : ax + n = k := by omega
    simp [-aIn61, -aRet61, ml_shape_normalize_shape_axis, g1, g2, h, h2, g3]
  · have h2 : ax = k := by omega
    subst h2
    simp [-aIn61, -aRet61, ml_shape_normalize_shape_axis, g1, g2, h, g3]

/-- UTF-8 bytes of "slice: bounds out of range". -/
def msgSliceBounds : List UInt8 :=
  [115, 108, 105, 99, 101, 58, 32, 98, 111, 117, 110, 100, 115, 32, 111, 117, 116, 32, 111, 102, 32, 114, 97,
    110, 103, 101]

/-- UTF-8 bytes of "slice: negative offset or stride". -/
def msgSliceNegative : List UInt8 :=
  [115, 108, 105, 99, 101, 58, 32, 110, 101, 103, 97, 116, 105, 118, 101, 32, 111, 102, 102, 115, 101, 116,
    32, 111, 114, 32, 115, 116, 114, 105, 100, 101]

/-- UTF-8 bytes of "slice: offset overflow". -/
def msgSliceOverflow : List UInt8 :=
  [115, 108, 105, 99, 101, 58, 32, 111, 102, 102, 115, 101, 116, 32, 111, 118, 101, 114, 102, 108, 111, 119]

omit [AValModel] in
private theorem set_ints {xs : List Int} (h : Ints xs) {v : Int} (hv : Fix v) (k : Nat) : Ints (xs.set k v) := by
  intro d hd
  rcases List.mem_or_eq_of_mem_set hd with h1 | h1
  · exact h d h1
  · exact h1 ▸ hv

private theorem slice_eq (sh st : List Int) (off ax s e : Int) (k f : Nat) (h1 : Ints sh) (h2 : Ints st)
    (h3 : Fix off) (h4 : Fix s) (h5 : Fix e) (hl : sh.length = st.length) (hk : k < sh.length)
    (ha : ax = k ∨ ax = (k : Int) - sh.length) (hn : sh.length < 1000000000) (hf : sh.length + 2 < f) :
    ml_shape_shape_slice f (enc sh) (enc st) (AVal.int off) (AVal.int ax) (AVal.int s) (AVal.int e) =
      if sh.getD k 0 < 0 ∨ s < 0 ∨ e < s ∨ sh.getD k 0 < e then errMsg msgSliceBounds
      else if off < 0 ∨ st.getD k 0 < 0 then errMsg msgSliceNegative
      else if 1152921504606846975 < off + s * st.getD k 0 then errMsg msgSliceOverflow
      else okInfo [enc (sh.set k (e - s)), enc st, AVal.int (off + s * st.getD k 0)] := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have hax : Fix ax := ⟨by omega, by omega⟩
  have n1 := nth_enc sh k f h1 (by omega) (by omega)
  have n2 := nth_enc st k f h2 (by omega) (by omega)
  have x1 := axis_eq k sh.length ax hn hk ha
  have e1 := err_info_eq msgSliceBounds f (by omega)
  have e2 := err_info_eq msgSliceNegative f (by omega)
  have e3 := err_info_eq msgSliceOverflow f (by omega)
  simp only [msgSliceBounds] at e1
  simp only [msgSliceNegative] at e2
  simp only [msgSliceOverflow] at e3
  have c1 : ¬ (k : Int) < 0 := by omega
  have c2 : ¬ (sh.length : Int) ≤ k := by omega
  have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
  simp only [ml_shape_shape_slice, ml_shape_shape_slice_impl, isList_enc, aGuardTy, ite_true, g61 h3, g61 hax, g61 h4,
    g61 h5, aGuard, tag_done, Bool.false_eq_true, ite_false, length_enc, hl, aNumEq, decide_true, aIsStr]
  rw [hl] at x1 c2
  simp only [x1, n1, n2]
  have q1 := ok_info_eq (enc (sh.set k (e - s))) [enc st, AVal.int (off + s * st.getD k 0)] f (by omega)
  generalize hD : sh.getD k 0 = D at *
  generalize hS : st.getD k 0 = S at *
  by_cases b1 : D < 0
  · simp [-aIsPair, c1, c2, b1, e1, pe, msgSliceBounds]
  by_cases b2 : s < 0
  · simp [-aIsPair, c1, c2, b1, b2, e1, pe, msgSliceBounds]
  by_cases b3 : e < s
  · simp [-aIsPair, c1, c2, b1, b2, b3, e1, pe, msgSliceBounds]
  by_cases b4 : D < e
  · simp [-aIsPair, c1, c2, b1, b2, b3, b4, e1, pe, msgSliceBounds]
  by_cases b5 : off < 0
  · simp [-aIsPair, c1, c2, b1, b2, b3, b4, b5, e2, pe, msgSliceNegative]
  by_cases b6 : S < 0
  · simp [-aIsPair, c1, c2, b1, b2, b3, b4, b5, b6, e2, pe, msgSliceNegative]
  by_cases b7 : 1152921504606846975 < off + s * S
  · simp [-aIsPair, c1, c2, b1, b2, b3, b4, b5, b6, b7, e3, pe, msgSliceOverflow]
  have m := Int.mul_nonneg (a := s) (b := S) (by omega) (by omega)
  have m1 : Fix (e - s) := ⟨by have := h5.2; omega, by have := h5.2; omega⟩
  have m2 : Fix (off + s * S) := ⟨by omega, by omega⟩
  have q2 := set_enc sh k f (e - s) m1 (by omega) (by omega)
  have q3 := push_int [] m2
  have q4 := push_list st [AVal.int (off + s * S)]
  have q5 := push_list (sh.set k (e - s)) [enc st, AVal.int (off + s * S)]
  have q6 : aIsPair (okInfo [enc (sh.set k (e - s)), enc st, AVal.int (off + s * S)]) = true := rfl
  simp only [fields] at q1 q3 q4 q5
  simp [-aIsPair, c1, c2, b1, b2, b3, b4, b5, b6, b7, q1, q2, q3, q4, q5, q6]

omit [AValModel] in
private theorem dot_set (is st : List Int) (k : Nat) (s : Int) (hk : k < is.length) (hl : is.length = st.length) :
    dot (is.set k (is.getD k 0 + s)) st = dot is st + s * st.getD k 0 := by
  induction is generalizing st k with
  | nil => simp at hk
  | cons i is ih =>
    cases st with
    | nil => simp at hl
    | cons t st =>
      cases k with
      | zero => simp [dot, Int.add_mul]; omega
      | succ k =>
        have := ih st k (by simpa using hk) (by simpa using hl)
        simp only [List.getD_cons_succ, List.set_cons_succ, dot, this]; omega

omit [AValModel] in
private theorem inb_length {is ds : List Int} (h : InBounds is ds) : is.length = ds.length := by
  induction is generalizing ds with
  | nil => cases ds <;> simp_all [InBounds]
  | cons i is ih => cases ds with
    | nil => simp [InBounds] at h
    | cons d ds => simp [ih h.2]

omit [AValModel] in
/-- Shifting one coordinate of a slice index gives a legal parent index. -/
private theorem inb_shift (is ds : List Int) (k : Nat) (s e : Int) (hk : k < ds.length) (hs : 0 ≤ s)
    (he : e ≤ ds.getD k 0) (h : InBounds is (ds.set k (e - s))) :
    InBounds (is.set k (is.getD k 0 + s)) ds := by
  induction is generalizing ds k with
  | nil => cases ds with
    | nil => simp at hk
    | cons d ds => cases k <;> simp [InBounds] at h
  | cons i is ih =>
    cases ds with
    | nil => simp at hk
    | cons d ds =>
      cases k with
      | zero =>
        simp only [List.set_cons_zero, InBounds, List.getD_cons_zero] at h he ⊢
        exact ⟨by omega, h.2⟩
      | succ k =>
        simp only [List.set_cons_succ, InBounds, List.getD_cons_succ] at h he ⊢
        exact ⟨h.1, ih ds k (by simpa using hk) he h.2⟩

omit [AValModel] in
private theorem prod_perm {xs ys : List Int} (h : xs.Perm ys) : prod xs = prod ys := by
  induction h with
  | nil => rfl
  | cons x _ ih => simp [prod, ih]
  | swap x y l => simp [prod, Int.mul_left_comm]
  | trans _ _ h1 h2 => exact h1.trans h2

/-- Exchange two entries. -/
def swapAt (xs : List Int) (i j : Nat) : List Int := (xs.set i (xs.getD j 0)).set j (xs.getD i 0)

omit [AValModel] in
private theorem swapAt_perm (xs : List Int) (i j : Nat) (hi : i < xs.length) (hj : j < xs.length) :
    (swapAt xs i j).Perm xs := by
  have := List.set_set_perm (as := xs) hi hj
  simpa [swapAt, List.getD_eq_getElem?_getD, hi, hj] using this

omit [AValModel] in
private theorem swapAt_swapAt (xs : List Int) (i j : Nat) (hi : i < xs.length) (hj : j < xs.length) :
    swapAt (swapAt xs i j) i j = xs := by
  apply List.ext_getElem (by simp [swapAt])
  intro n h1 h2
  simp only [swapAt, List.getD_eq_getElem?_getD, List.getElem_set, List.getElem?_set]
  by_cases a : j = n <;> by_cases b : i = n <;> by_cases c : i = j <;> simp_all <;>
    (split <;> first | omega | simp_all)

private theorem transpose_eq (sh st : List Int) (x y : Int) (i j f : Nat) (h1 : Ints sh) (h2 : Ints st)
    (hl : sh.length = st.length) (hi : i < sh.length) (hj : j < sh.length)
    (hx : x = i ∨ x = (i : Int) - sh.length) (hy : y = j ∨ y = (j : Int) - sh.length)
    (hn : sh.length < 1000000000) (hf : sh.length + 3 < f) :
    ml_shape_shape_transpose f (enc sh) (enc st) (AVal.int x) (AVal.int y) =
      okInfo [enc (swapAt sh i j), enc (swapAt st i j)] := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have gx := g61 (x := x) ⟨by omega, by omega⟩
  have gy := g61 (x := y) ⟨by omega, by omega⟩
  have n1 := nth_enc sh i f h1 (by omega) (by omega)
  have n2 := nth_enc sh j f h1 (by omega) (by omega)
  have n3 := nth_enc st i f h2 (by omega) (by omega)
  have n4 := nth_enc st j f h2 (by omega) (by omega)
  have x1 := axis_eq i sh.length x hn hi hx
  have x2 := axis_eq j sh.length y hn hj hy
  have s1 := set_enc sh i f _ (ints_getD h1 j) (by omega) (by omega)
  have s2 : ml_shape_set_nth_int f (enc (sh.set i (sh.getD j 0))) (AVal.int j) (AVal.int (sh.getD i 0)) =
      enc (swapAt sh i j) := set_enc _ j f _ (ints_getD h1 i) (by omega) (by simp; omega)
  have s3 := set_enc st i f _ (ints_getD h2 j) (by omega) (by omega)
  have s4 : ml_shape_set_nth_int f (enc (st.set i (st.getD j 0))) (AVal.int j) (AVal.int (st.getD i 0)) =
      enc (swapAt st i j) := set_enc _ j f _ (ints_getD h2 i) (by omega) (by simp; omega)
  have c1 : ¬ (i : Int) < 0 := by omega
  have c2 : ¬ (sh.length : Int) ≤ i := by omega
  have c3 : ¬ (j : Int) < 0 := by omega
  have c4 : ¬ (sh.length : Int) ≤ j := by omega
  have v : ml_shape_ok_view_info f (enc (swapAt sh i j)) (enc (swapAt st i j)) =
      okInfo [enc (swapAt sh i j), enc (swapAt st i j)] := by
    obtain ⟨g, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have p1 := push_list (swapAt st i j) []
    have p2 := push_list (swapAt sh i j) [enc (swapAt st i j)]
    have p3 := ok_info_eq (enc (swapAt sh i j)) [enc (swapAt st i j)] g (by omega)
    simp only [fields] at p1 p2 p3
    simp only [ml_shape_ok_view_info, isList_enc, aGuardTy, ite_true, p1, p2, p3]; rfl
  rw [hl] at x1 x2 c2 c4
  simp only [ml_shape_shape_transpose, ml_shape_shape_transpose_impl, isList_enc, aGuardTy, ite_true, gx, gy, aGuard,
    tag_done, Bool.false_eq_true, ite_false, length_enc, hl, aNumEq, decide_true, aIsStr, x1, x2, n1, n2, n3, n4, s1,
      s2,
    s3, s4]
  have pe : aIsPair (okInfo [enc (swapAt sh i j), enc (swapAt st i j)]) = true := rfl
  simp [-aIsPair, c1, c2, c3, c4, v, pe]

omit [AValModel] in
private theorem valid_append {xs ys : List Int} (h : Valid (xs ++ ys)) : Valid xs ∧ Valid ys := by
  obtain ⟨h1, h2⟩ := h
  have a1 : ∀ d ∈ xs, 0 ≤ d := fun d hd => h1 d (by simp [hd])
  have a2 : ∀ d ∈ ys, 0 ≤ d := fun d hd => h1 d (by simp [hd])
  have b1 := posProd_pos a1
  have b2 := posProd_pos a2
  rw [posProd_append] at h2
  have c1 := Int.mul_le_mul_of_nonneg_left b2 (show 0 ≤ posProd xs by omega)
  have c2 := Int.mul_le_mul_of_nonneg_right b1 (show 0 ≤ posProd ys by omega)
  exact ⟨⟨a1, by omega⟩, ⟨a2, by omega⟩⟩

omit [AValModel] in
private theorem prod_split (xs : List Int) (k : Nat) (hk : k < xs.length) :
    prod (xs.take k) * xs.getD k 0 * prod (xs.drop (k + 1)) = prod xs := by
  induction xs generalizing k with
  | nil => simp at hk
  | cons x xs ih =>
    cases k with
    | zero => simp [prod]
    | succ k => simp [prod, ← ih k (by simpa using hk), Int.mul_assoc]

omit [AValModel] in
private theorem prod_set (xs : List Int) (k : Nat) (v : Int) (hk : k < xs.length) :
    prod (xs.set k v) = prod (xs.take k) * v * prod (xs.drop (k + 1)) := by
  induction xs generalizing k with
  | nil => simp at hk
  | cons x xs ih =>
    cases k with
    | zero => simp [prod]
    | succ k => simp [prod, ih k (by simpa using hk), Int.mul_assoc]

omit [AValModel] in
private theorem prod_erase (xs : List Int) (k : Nat) :
    prod (xs.eraseIdx k) = prod (xs.take k) * prod (xs.drop (k + 1)) := by
  rw [List.eraseIdx_eq_take_drop_succ, prod_append]

private theorem reduce_eq (sh : List Int) (ax : Int) (keep : Bool) (k f : Nat) (hv : Valid sh)
    (hk : k < sh.length) (ha : ax = k ∨ ax = (k : Int) - sh.length) (hn : sh.length < 1000000000)
    (hf : sh.length + 3 < f) :
    ml_shape_shape_reduce f (enc sh) (AVal.int ax) (aBool keep) =
      okInfo [enc (if keep then sh.set k 1 else sh.eraseIdx k), AVal.int k, AVal.int (prod (sh.take k)),
        AVal.int (sh.getD k 0), AVal.int (prod (sh.drop (k + 1)))] := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have h1 := valid_ints hv
  have gx := g61 (x := ax) ⟨by omega, by omega⟩
  have hK : Fix (k : Int) := ⟨by omega, by omega⟩
  have x1 := axis_eq k sh.length ax hn hk ha
  have t1 := (valid_append ((List.take_append_drop k sh).symm ▸ hv : Valid (sh.take k ++ sh.drop k))).1
  have t2 := (valid_append ((List.take_append_drop (k + 1) sh).symm ▸ hv :
    Valid (sh.take (k + 1) ++ sh.drop (k + 1)))).2
  have n1 := numel_eq _ f t1 (by simp; omega)
  have n2 := numel_eq _ f t2 (by simp; omega)
  have r1 : Fix (prod (sh.take k)) := by
    have := prod_bounds t1.1; have := t1.2; exact ⟨by omega, by omega⟩
  have r2 : Fix (prod (sh.drop (k + 1))) := by
    have := prod_bounds t2.1; have := t2.2; exact ⟨by omega, by omega⟩
  have r3 := ints_getD h1 k
  have e1 := take_enc sh k f (by omega) (by omega)
  have e2 := drop_enc sh (k + 1) f (by omega) (by omega)
  have e3 := nth_enc sh k f h1 (by omega) (by omega)
  have e4 := set_enc sh k f 1 (by decide) (by omega) (by omega)
  have e5 := remove_enc sh k f (by omega) (by omega)
  have p1 := push_int [] r2
  have p2 := push_int [AVal.int (prod (sh.drop (k + 1)))] r3
  have p3 := push_int [AVal.int (sh.getD k 0), AVal.int (prod (sh.drop (k + 1)))] r1
  have p4 := push_int [AVal.int (prod (sh.take k)), AVal.int (sh.getD k 0), AVal.int (prod (sh.drop (k + 1)))] hK
  have p5 := fun xs => push_list xs
    [AVal.int k, AVal.int (prod (sh.take k)), AVal.int (sh.getD k 0), AVal.int (prod (sh.drop (k + 1)))]
  have p6 := fun xs => ok_info_eq (enc xs)
    [AVal.int k, AVal.int (prod (sh.take k)), AVal.int (sh.getD k 0), AVal.int (prod (sh.drop (k + 1)))] f (by omega)
  simp only [fields] at p1 p2 p3 p4 p5 p6
  have c3 : ¬ sh = [] := by intro h; subst h; simp at hk
  have c1 : ¬ (k : Int) < 0 := by omega
  have c2 : ¬ (sh.length : Int) ≤ k := by omega
  have vv := valid_eq sh f h1 (by omega)
  have hk1 : (k : Int) + 1 = ((k + 1 : Nat) : Int) := by omega
  simp only [ml_shape_shape_reduce, ml_shape_shape_reduce_impl, isList_enc, aGuardTy, ite_true, gx, aGuard,
    tag_done, Bool.false_eq_true, ite_false, length_enc, aIsStr, x1, vv, hv, aAdd, hk1, e1, e2, e3, e4, e5, n1, n2]
  generalize prod (sh.take k) = A at *
  generalize prod (sh.drop (k + 1)) = B at *
  generalize sh.getD k 0 = C at *
  cases keep
  · have pe : aIsPair (okInfo [enc (sh.eraseIdx k), AVal.int k, AVal.int A, AVal.int C, AVal.int B]) = true := rfl
    simp [-aIsPair, c3, c1, c2, p1, p2, p3, p4, p5, p6, pe]
  · have pe : aIsPair (okInfo [enc (sh.set k 1), AVal.int k, AVal.int A, AVal.int C, AVal.int B]) = true := rfl
    simp [-aIsPair, c3, c1, c2, p1, p2, p3, p4, p5, p6, pe]

/-- Dimensions with the inferred slot counted as one. -/
private def known (ds : List Int) : List Int := ds.map fun d => if d = -1 then 1 else d

/-- Dimensions with the inferred slot filled in. -/
private def filled (q : Int) (ds : List Int) : List Int := ds.map fun d => if d = -1 then q else d

/-- Conditions under which the reshape scan accepts a target. -/
private def Fine (ds : List Int) (i : Bool) (p : Int) : Prop :=
  (∀ d ∈ ds, -1 ≤ d) ∧ ds.count (-1) + i.toNat ≤ 1 ∧ p * posProd (known ds) ≤ 1125899906842623

private def okPair (i : Bool) (k : Int) : AVal :=
  AVal.pair (AVal.sym "ok") (AVal.pair (aBool i) (AVal.int k))

private theorem ok_scan_eq (a b : AVal) (f : Nat) (hf : 1 < f) :
    ml_shape_ok_scan f (AVal.pair a b) = AVal.pair (AVal.sym "ok") (AVal.pair a b) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  simp only [ml_shape_ok_scan, ml_shape_scan_res_id, tag_done]; rfl

private theorem err_scan_eq (m : List UInt8) (f : Nat) (hf : 1 < f) :
    ml_shape_err_scan f (AVal.str m) = errMsg m := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  simp only [ml_shape_err_scan, ml_shape_scan_res_id, tag_done]; rfl

private theorem scan_cases (ds : List Int) (i z : Bool) (p : Int) (f : Nat) (hd : Ints ds) (hp : 1 ≤ p)
    (hp' : p ≤ 1125899906842623) (hf : ds.length + 2 < f) :
    (Fine ds i p ∧ ml_shape_reshape_scan f (enc ds) (aBool i) (aBool z) (AVal.int p) =
        okPair (i || decide (-1 ∈ ds)) (if z then 0 else p * prod (known ds))) ∨
      (¬ Fine ds i p ∧ ∃ m, ml_shape_reshape_scan f (enc ds) (aBool i) (aBool z) (AVal.int p) = errMsg m) := by
  induction ds generalizing i z p f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    left
    refine ⟨⟨by simp, by cases i <;> simp, by simpa [known, posProd] using hp'⟩, ?_⟩
    have g := g61 (x := p) ⟨by omega, by omega⟩
    have h := ok_scan_eq (aBool i) (if aTruth (aBool z) then AVal.int 0 else AVal.int p) f (by simp at hf; omega)
    simp only [ml_shape_reshape_scan, enc, g, aGuard, aGuardTy, isList_nil, ite_true, null_nil, aCons, h]
    cases z <;> simp [okPair, known, prod]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨hd1, hds⟩ := ints_cons.1 hd
    have hf' : ds.length + 2 < f := by simp only [List.length_cons] at hf; omega
    have hP : Fix p := ⟨by omega, by omega⟩
    have g := g61 hP
    have er := fun m => err_scan_eq m f (by omega)
    have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
    have po : ∀ i k, aIsPair (okPair i k) = true := fun _ _ => rfl
    have hb := bounded_eq hP hd1
    by_cases h1 : d < -1
    · right
      refine ⟨fun h => by have := h.1 d (by simp); omega, ?_⟩
      simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, h1, er, pe]
      exact ⟨_, rfl⟩
    by_cases h2 : 1125899906842623 < d
    · right
      refine ⟨fun h => ?_, ?_⟩
      · have h3 : d ≠ -1 := by omega
        have h4 : d ≠ 0 := by omega
        have h5 := h.2.2
        have h6 : 1 ≤ posProd (known ds) := posProd_pos fun x hx => by
          simp only [known, List.mem_map] at hx
          obtain ⟨y, hy, hx⟩ := hx
          have := h.1 y (by simp [hy])
          split at hx <;> omega
        have h7 : d * 1 ≤ d * posProd (known ds) := Int.mul_le_mul_of_nonneg_left h6 (by omega)
        have h8 : 1 * (d * posProd (known ds)) ≤ p * (d * posProd (known ds)) :=
          Int.mul_le_mul_of_nonneg_right hp (by omega)
        simp only [known, List.map_cons, h3, ite_false, posProd, h4] at h5 h7 h8
        omega
      · simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, h1, h2, er, pe]
        exact ⟨_, rfl⟩
    by_cases h3 : d = -1
    · subst h3
      cases i with
      | true =>
        right
        refine ⟨fun h => by have := h.2.1; simp at this, ?_⟩
        simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, er, pe]
        exact ⟨_, rfl⟩
      | false =>
        have fi : Fine (-1 :: ds) false p ↔ Fine ds true p := by
          simp [Fine, known, posProd]
        rcases ih true z p f hds hp hp' hf' with ⟨a, b⟩ | ⟨a, m, b⟩
        · left
          refine ⟨fi.2 a, ?_⟩
          have e : ml_shape_reshape_scan (f + 1) (enc (-1 :: ds)) (aBool false) (aBool z) (AVal.int p) =
              ml_shape_reshape_scan f (enc ds) (aBool true) (aBool z) (AVal.int p) := by
            simp only [aBool, ite_true] at b
            simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, b, po]
          rw [e, b]; simp [known, prod]
        · right
          refine ⟨fun h => a (fi.1 h), m, ?_⟩
          simp only [aBool, ite_true] at b
          simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, b, pe]
    by_cases h4 : d = 0
    · subst h4
      have fi : Fine (0 :: ds) i p ↔ Fine ds i p := by simp [Fine, known, posProd]
      rcases ih i true p f hds hp hp' hf' with ⟨a, b⟩ | ⟨a, m, b⟩
      · left
        refine ⟨fi.2 a, ?_⟩
        have e : ml_shape_reshape_scan (f + 1) (enc (0 :: ds)) (aBool i) (aBool z) (AVal.int p) =
            ml_shape_reshape_scan f (enc ds) (aBool i) (aBool true) (AVal.int p) := by
          simp only [aBool, ite_true] at b
          simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, b, po]
        rw [e, b]; simp [known, prod]
      · right
        refine ⟨fun h => a (fi.1 h), m, ?_⟩
        simp only [aBool, ite_true] at b
        simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, b, pe]
    have h5 : 0 < d := by omega
    have h6 : 0 < p := by omega
    have h3' : ¬ -1 = d := fun h => h3 h.symm
    have fi : Fine (d :: ds) i p ↔ Fine ds i (p * d) := by
      have : -1 ≤ d := by omega
      simp [Fine, known, posProd, h3, h4, this, Int.mul_assoc]
    by_cases h7 : p * d ≤ 1125899906842623
    · have h8 : 1 * 1 ≤ p * d := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
      have h9 : ¬ p * d = 0 := by omega
      simp only [h5, h6, h7, and_self, ite_true] at hb
      rcases ih i z (p * d) f hds (by omega) h7 hf' with ⟨a, b⟩ | ⟨a, m, b⟩
      · left
        refine ⟨fi.2 a, ?_⟩
        have e : ml_shape_reshape_scan (f + 1) (enc (d :: ds)) (aBool i) (aBool z) (AVal.int p) =
            ml_shape_reshape_scan f (enc ds) (aBool i) (aBool z) (AVal.int (p * d)) := by
          simp only [aBool] at b
          simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, b, po, h1, h2, h3, h4, hb, h9]
        rw [e, b]; simp [known, prod, h3, h3', Int.mul_assoc]
      · right
        refine ⟨fun h => a (fi.1 h), m, ?_⟩
        simp only [aBool] at b
        simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, b, pe, h1, h2, h3, h4, hb, h9]
    · right
      simp only [h7, and_false, ite_false] at hb
      refine ⟨fun h => ?_, ?_⟩
      · have h8 := (fi.1 h).2.2
        have h9 : 1 ≤ posProd (known ds) := posProd_pos fun x hx => by
          simp only [known, List.mem_map] at hx
          obtain ⟨y, hy, hx⟩ := hx
          have := h.1 y (by simp [hy])
          split at hx <;> omega
        have h10 : p * d * 1 ≤ p * d * posProd (known ds) := Int.mul_le_mul_of_nonneg_left h9 (by omega)
        omega
      · simp [-aIsPair, -aIsList, -aIn61, ml_shape_reshape_scan, enc, g, h1, h2, h3, h4, hb, er, pe]
        exact ⟨_, rfl⟩

/-- UTF-8 bytes of "reshape: element count mismatch". -/
def msgReshapeCount : List UInt8 :=
  [114, 101, 115, 104, 97, 112, 101, 58, 32, 101, 108, 101, 109, 101, 110, 116, 32, 99, 111, 117, 110, 116,
    32, 109, 105, 115, 109, 97, 116, 99, 104]

private theorem fill_enc (ds : List Int) (q : Int) (f : Nat) (hd : Ints ds) (hq : Fix q) (hf : ds.length < f) :
    ml_shape_reshape_fill_inferred f (enc ds) (AVal.int q) = enc (filled q ds) := by
  have g := g61 hq
  induction ds generalizing f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    simp [-aIsList, -aIn61, ml_shape_reshape_fill_inferred, enc, g, filled]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h := ih f (ints_cons.1 hd).2 (by simpa using hf)
    by_cases h1 : d = -1
    · subst h1
      simp [-aIsList, -aIn61, ml_shape_reshape_fill_inferred, enc, g, filled, h]
    · simp [-aIsList, -aIn61, ml_shape_reshape_fill_inferred, enc, g, filled, h, h1]

omit [AValModel] in
private theorem known_of_none {ds : List Int} (h : -1 ∉ ds) (q : Int) : filled q ds = ds ∧ known ds = ds := by
  induction ds with
  | nil => simp [filled, known]
  | cons d ds ih =>
    have h1 : ¬ d = -1 := fun e => h (by simp [e])
    have h2 := ih fun e => h (by simp [e])
    simp only [filled, known] at h2
    simp [filled, known, h1, h2]

omit [AValModel] in
private theorem prod_filled {ds : List Int} (q : Int) (h : -1 ∈ ds) (hc : ds.count (-1) ≤ 1) :
    prod (filled q ds) = q * prod (known ds) := by
  induction ds with
  | nil => simp at h
  | cons d ds ih =>
    by_cases h1 : d = -1
    · subst h1
      have h2 : -1 ∉ ds := by
        intro h3
        have := List.count_pos_iff.2 h3
        simp at hc; omega
      have h3 := known_of_none h2 q
      have e1 : filled q (-1 :: ds) = q :: filled q ds := by simp [filled]
      have e2 : known (-1 :: ds) = 1 :: known ds := by simp [known]
      simp [e1, e2, h3, prod]
    · have h2 : -1 ∈ ds := by
        rcases List.mem_cons.1 h with h | h
        · exact absurd h.symm h1
        · exact h
      have h3 := ih h2 (by simpa [h1] using hc)
      have e1 : filled q (d :: ds) = d :: filled q ds := by simp [filled, h1]
      have e2 : known (d :: ds) = d :: known ds := by simp [known, h1]
      simp [e1, e2, prod, h3, Int.mul_left_comm]

omit [AValModel] in
private theorem filled_ints {ds : List Int} {q : Int} (hd : Ints ds) (hq : Fix q) : Ints (filled q ds) := by
  intro x hx
  simp only [filled, List.mem_map] at hx
  obtain ⟨y, hy, hx⟩ := hx
  split at hx
  · exact hx ▸ hq
  · exact hx ▸ hd y hy

omit [AValModel] in
private theorem ok_ne_err {xs : List Int} {m : List UInt8} : errMsg m ≠ okList xs := by
  intro h; simp [errMsg, okList] at h

/-- Every way a reshape can end: rejected, kept as given, or filled with the inferred extent. -/
private theorem reshape_cases (sh ds : List Int) (f : Nat) (h1 : Ints sh) (h2 : Ints ds)
    (hf : sh.length + ds.length + 3 < f) :
    (Valid sh ∧ Valid ds ∧ prod ds = prod sh ∧ ml_shape_shape_reshape f (enc sh) (enc ds) = okList ds) ∨
    (Valid sh ∧ Valid ds ∧ prod ds ≠ prod sh ∧
      ml_shape_shape_reshape f (enc sh) (enc ds) = errMsg msgReshapeCount) ∨
    (∃ q, Valid sh ∧ -1 ∈ ds ∧ Valid (filled q ds) ∧ prod (filled q ds) = prod sh ∧
      ml_shape_shape_reshape f (enc sh) (enc ds) = okList (filled q ds)) ∨
    (¬ (Valid sh ∧ Valid ds) ∧ ∃ m, ml_shape_shape_reshape f (enc sh) (enc ds) = errMsg m) := by
  have v1 := valid_eq sh f h1 (by omega)
  have er := fun m => err_ints_eq m f (by omega)
  have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
  have pk : ∀ m, aIsPair (okList m) = true := fun _ => rfl
  by_cases hv : Valid sh
  case neg =>
    right; right; right
    refine ⟨fun h => hv h.1, ?_⟩
    simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, er, pe]
    exact ⟨_, rfl⟩
  have n1 := numel_eq sh f hv (by omega)
  have hB := prod_bounds hv.1
  have hL := hv.2
  have s1 := scan_cases ds false false 1 f h2 (by omega) (by omega) (by omega)
  simp only [aBool, Bool.false_eq_true, ite_false, Bool.false_or, Int.one_mul] at s1
  rcases s1 with ⟨a, b⟩ | ⟨a, m, b⟩
  case inr =>
    right; right; right
    have nv : ¬ Valid ds := fun h => a <| by
      have h3 : -1 ∉ ds := fun h4 => by have := h.1 _ h4; omega
      refine ⟨fun d hd => by have := h.1 d hd; omega, ?_, ?_⟩
      · simp [List.count_eq_zero_of_not_mem h3]
      · rw [(known_of_none h3 0).2]; have := h.2; omega
    refine ⟨fun h => nv h.2, m, ?_⟩
    simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, b, errMsg]
    simp [-aIsPair, er, pe]; simp [errMsg]
  obtain ⟨a1, a2, a3⟩ := a
  by_cases hm : -1 ∈ ds
  case neg =>
    obtain ⟨-, hk⟩ := known_of_none hm 0
    rw [hk] at a3
    have hvd : Valid ds := ⟨fun d hd => by
      have := a1 d hd
      have : d ≠ -1 := fun e => hm (e ▸ hd)
      omega, by omega⟩
    have o1 := ok_ints_eq ds f (by omega)
    simp only [hm, decide_false, hk] at b
    by_cases he : prod ds = prod sh
    · left
      refine ⟨hv, hvd, he, ?_⟩
      simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, n1, b, okPair, he, o1, pk]
    · right; left
      refine ⟨hv, hvd, he, ?_⟩
      have er' := er msgReshapeCount
      simp only [msgReshapeCount] at er'
      simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, n1, b, okPair, he, er', pe, msgReshapeCount]
  have hc : ds.count (-1) ≤ 1 := by simpa using a2
  have nv : ¬ Valid ds := fun h => by have := h.1 _ hm; omega
  simp only [hm, decide_true] at b
  generalize hK : prod (known ds) = K at *
  right; right
  by_cases k0 : K = 0
  · right
    refine ⟨fun h => nv h.2, ?_⟩
    simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, b, okPair, k0, er, pe]
    exact ⟨_, rfl⟩
  by_cases k1 : Int.fmod (prod sh) K = 0
  case neg =>
    right
    refine ⟨fun h => nv h.2, ?_⟩
    simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, n1, b, okPair, k0, k1, er, pe]
    exact ⟨_, rfl⟩
  have hq1 : Int.fdiv (prod sh) K * K = prod sh := by
    have := Int.mul_fdiv_add_fmod (prod sh) K
    rw [k1, Int.add_zero, Int.mul_comm] at this; exact this
  have hkn : ∀ x ∈ known ds, 0 ≤ x := fun x hx => by
    simp only [known, List.mem_map] at hx
    obtain ⟨y, hy, hx⟩ := hx
    have := a1 y hy
    split at hx <;> omega
  have hK0 : 0 ≤ K := hK ▸ (prod_bounds hkn).1
  have hq0 : 0 ≤ Int.fdiv (prod sh) K := Int.fdiv_nonneg hB.1 hK0
  have hq2 : Int.fdiv (prod sh) K * 1 ≤ Int.fdiv (prod sh) K * K := Int.mul_le_mul_of_nonneg_left (by omega) hq0
  have hq : Fix (Int.fdiv (prod sh) K) := ⟨by omega, by omega⟩
  have hp := prod_filled (Int.fdiv (prod sh) K) hm hc
  rw [hK, hq1] at hp
  have hfi := filled_ints h2 hq
  have f1 := fill_enc ds _ f h2 hq (by omega)
  have hlen : (filled (Int.fdiv (prod sh) K) ds).length = ds.length := by simp [filled]
  have v2 := valid_eq (filled (Int.fdiv (prod sh) K) ds) f hfi (by omega)
  have o1 := ok_ints_eq (filled (Int.fdiv (prod sh) K) ds) f (by omega)
  by_cases hvf : Valid (filled (Int.fdiv (prod sh) K) ds)
  · left
    refine ⟨_, hv, hm, hvf, hp, ?_⟩
    simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, n1, b, okPair, k0, k1, f1, v2, hvf, o1, pk]
  · right
    refine ⟨fun h => nv h.2, ?_⟩
    simp [-aIsPair, -aIsList, ml_shape_shape_reshape, v1, hv, n1, b, okPair, k0, k1, f1, v2, hvf, er, pe]
    exact ⟨_, rfl⟩

/-- Output stride of one aligned dimension; `none` marks a rejection. -/
private def sop (s u t : Int) : Option Int :=
  if u < 0 ∨ 1152921504606846975 < u then none else if s = t then some u else if s = 1 then some 0 else none

/-- Source strides stretched over a reversed target; `none` marks a rejection. -/
private def zipS : List Int → List Int → List Int → Option (List Int)
  | [], _, ts => some (ts.map fun _ => 0)
  | _ :: _, _, [] => none
  | s :: ss, u :: us, t :: ts => (sop s u t).bind fun v => (zipS ss us ts).map (v :: ·)
  | _ :: _, [], _ :: _ => none

/-- UTF-8 bytes of "broadcast-strides: source rank exceeds target rank". -/
def msgStrideRank : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 115, 111, 117, 114,
    99, 101, 32, 114, 97, 110, 107, 32, 101, 120, 99, 101, 101, 100, 115, 32, 116, 97, 114, 103, 101, 116, 32,
    114, 97, 110, 107]

/-- UTF-8 bytes of "broadcast-strides: invalid stride". -/
def msgStrideValue : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 105, 110, 118, 97,
    108, 105, 100, 32, 115, 116, 114, 105, 100, 101]

/-- UTF-8 bytes of "broadcast-strides: incompatible dimension". -/
def msgStrideDim : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 105, 110, 99, 111,
    109, 112, 97, 116, 105, 98, 108, 101, 32, 100, 105, 109, 101, 110, 115, 105, 111, 110]

/-- The first rejection the scan reports. -/
private def zipM : List Int → List Int → List Int → List UInt8
  | _ :: _, _, [] => msgStrideRank
  | s :: ss, u :: us, t :: ts =>
    if u < 0 ∨ 1152921504606846975 < u then msgStrideValue else if s = t ∨ s = 1 then zipM ss us ts else msgStrideDim
  | _, _, _ => []

private theorem strides_rev_cases (ss us ts acc : List Int) (f : Nat) (hl : ss.length = us.length)
    (hf : ts.length + 2 < f) :
    match zipS ss us ts with
    | some r => ml_shape_broadcast_strides_rev f (enc ss) (enc us) (enc ts) (enc acc) = okList (r.reverse ++ acc)
    | none => ml_shape_broadcast_strides_rev f (enc ss) (enc us) (enc ts) (enc acc) = errMsg (zipM ss us ts) := by
  have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
  have pk : ∀ m, aIsPair (okList m) = true := fun _ => rfl
  induction ts generalizing ss us acc f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have o1 := ok_ints_eq acc f (by simp at hf; omega)
    have er := fun m => err_ints_eq m f (by simp at hf; omega)
    cases ss with
    | nil => simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, o1, pk]
    | cons s ss => simp [-aIsPair, -aIsList, zipS, zipM, ml_shape_broadcast_strides_rev, enc, er, pe, msgStrideRank]
  | cons t ts ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have hf' : ts.length + 2 < f := by simp only [List.length_cons] at hf; omega
    have er := fun m => err_ints_eq m f (by omega)
    cases ss with
    | nil =>
      have h := ih [] us (0 :: acc) f hl hf'
      simp only [zipS, enc] at h
      simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, h, pk]
    | cons s ss =>
      cases us with
      | nil => simp at hl
      | cons u us =>
        have hl' : ss.length = us.length := by simpa using hl
        have g := fun a => ih ss us a f hl' hf'
        by_cases h1 : u < 0
        · simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, zipM, h1, er, pe, msgStrideValue]
        by_cases h2 : 1152921504606846975 < u
        · simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, zipM, h1, h2, er, pe,
            msgStrideValue]
        by_cases h3 : s = t
        · have g1 := g (u :: acc)
          simp only [enc] at g1
          cases hz : zipS ss us ts with
          | none =>
            simp only [hz] at g1
            simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, zipM, h1, h2, h3, hz, g1, pe]
          | some r =>
            simp only [hz] at g1
            simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, h1, h2, h3, hz, g1, pk]
        by_cases h4 : s = 1
        · have g1 := g (0 :: acc)
          simp only [enc] at g1
          have h3' : ¬ 1 = t := h4 ▸ h3
          cases hz : zipS ss us ts with
          | none =>
            simp only [hz] at g1
            simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, zipM, h1, h2, h3', h4, hz, g1, pe]
          | some r =>
            simp only [hz] at g1
            simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, h1, h2, h3', h4, hz, g1, pk]
        · simp [-aIsPair, -aIsList, zipS, ml_shape_broadcast_strides_rev, enc, sop, zipM, h1, h2, h3, h4, er, pe,
            msgStrideDim]

/-- UTF-8 bytes of "broadcast-strides: shape and strides rank mismatch". -/
def msgStrideRanks : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 115, 104, 97, 112,
    101, 32, 97, 110, 100, 32, 115, 116, 114, 105, 100, 101, 115, 32, 114, 97, 110, 107, 32, 109, 105, 115,
    109, 97, 116, 99, 104]

/-- UTF-8 bytes of "broadcast-strides: invalid shape". -/
def msgStrideShape : List UInt8 :=
  [98, 114, 111, 97, 100, 99, 97, 115, 116, 45, 115, 116, 114, 105, 100, 101, 115, 58, 32, 105, 110, 118, 97,
    108, 105, 100, 32, 115, 104, 97, 112, 101]

/-- UTF-8 bytes of "expand: invalid target shape". -/
def msgExpandTarget : List UInt8 :=
  [101, 120, 112, 97, 110, 100, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 116, 97, 114, 103, 101, 116, 32,
    115, 104, 97, 112, 101]

/-- Result list or message of the stride broadcast. -/
private def strideRes (ss us ts : List Int) : List Int ⊕ List UInt8 :=
  if ss.length ≠ us.length then .inr msgStrideRanks
  else if ¬ (Valid ss ∧ Valid ts) then .inr msgStrideShape
  else match zipS ss.reverse us.reverse ts.reverse with
    | some r => .inl r.reverse
    | none => .inr (zipM ss.reverse us.reverse ts.reverse)

private theorem bstrides_eq (ss us ts : List Int) (f : Nat) (h1 : Ints ss) (h3 : Ints ts)
    (hf : ss.length + us.length + ts.length + 3 < f) :
    ml_shape_shape_broadcast_strides f (enc ss) (enc us) (enc ts) =
      match strideRes ss us ts with
      | .inl r => okList r
      | .inr m => errMsg m := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have er := fun m => err_ints_eq m f (by omega)
  have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
  have pk : ∀ m, aIsPair (okList m) = true := fun _ => rfl
  have v1 := valid_eq ss f h1 (by omega)
  have v2 := valid_eq ts f h3 (by omega)
  have r1 := rev_enc_nil ss f (by omega)
  have r2 := rev_enc_nil us f (by omega)
  have r3 := rev_enc_nil ts f (by omega)
  unfold strideRes
  by_cases hl : ss.length = us.length
  case neg =>
    have hl' : ¬ (ss.length : Int) = us.length := by omega
    simp [-aIsPair, -aIsList, -aLength, ml_shape_shape_broadcast_strides, hl, hl', er, pe, msgStrideRanks]
  by_cases hs : Valid ss
  case neg =>
    simp [-aIsPair, -aIsList, -aLength, ml_shape_shape_broadcast_strides, hl, v1, hs, er, pe, msgStrideShape]
  by_cases ht : Valid ts
  case neg =>
    simp [-aIsPair, -aIsList, -aLength, ml_shape_shape_broadcast_strides, hl, v1, v2, hs, ht, er, pe, msgStrideShape]
  have h := strides_rev_cases ss.reverse us.reverse ts.reverse [] f (by simpa using hl) (by simp; omega)
  simp only [enc, List.append_nil] at h
  cases hz : zipS ss.reverse us.reverse ts.reverse <;> simp only [hz] at h <;>
    simp [-aIsPair, -aIsList, -aLength, ml_shape_shape_broadcast_strides, hl, v1, v2, hs, ht, r1, r2, r3, h, pe, pk]

private theorem view_info_eq (xs ys : List Int) (f : Nat) (hf : 2 < f) :
    ml_shape_ok_view_info f (enc xs) (enc ys) = okInfo [enc xs, enc ys] := by
  obtain ⟨g, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have p1 := push_list ys []
  have p2 := push_list xs [enc ys]
  have p3 := ok_info_eq (enc xs) [enc ys] g (by omega)
  simp only [fields] at p1 p2 p3
  simp only [ml_shape_ok_view_info, isList_enc, aGuardTy, ite_true, p1, p2, p3]; rfl

private theorem expand_eq (ss us ts : List Int) (f : Nat) (h1 : Ints ss) (h3 : Ints ts)
    (hf : ss.length + us.length + ts.length + 4 < f) :
    ml_shape_shape_expand f (enc ss) (enc us) (enc ts) =
      if Valid ts then
        match strideRes ss us ts with
        | .inl r => okInfo [enc ts, enc r]
        | .inr m => errMsg m
      else errMsg msgExpandTarget := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have er := fun m => err_info_eq m f (by omega)
  have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
  have v2 := valid_eq ts f h3 (by omega)
  by_cases ht : Valid ts
  case neg => simp [-aIsPair, -aIsList, ml_shape_shape_expand, v2, ht, er, pe, msgExpandTarget]
  have b := bstrides_eq ss us ts f h1 h3 (by omega)
  cases hr : strideRes ss us ts with
  | inl r =>
    have w := view_info_eq ts r f (by omega)
    have po : aIsPair (okInfo [enc ts, enc r]) = true := rfl
    simp only [hr] at b
    simp [-aIsPair, -aIsList, -aStrP, ml_shape_shape_expand, v2, ht, b, okList, strP_enc, w, po]
  | inr m =>
    simp only [hr] at b
    simp [-aIsPair, -aIsList, ml_shape_shape_expand, v2, ht, b, errMsg]
    simp [-aIsPair, er, pe]; simp [errMsg]

private theorem expand_zip_eq (ss us ts : List Int) (f : Nat) (h1 : Valid ss) (h2 : Ints us) (h3 : Valid ts)
    (hl : ss.length = us.length) (hl2 : ss.length = ts.length) (hf : ss.length < f) :
    ml_shape_fast_expand_zip f (enc ss) (enc us) (enc ts) = encOpt (zipS ss us ts) := by
  have c1 : Fix 1 := by decide
  have c0 : Fix 0 := by decide
  induction ss generalizing us ts f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    cases us with
    | nil => cases ts with
      | nil => rfl
      | cons t ts => simp at hl2
    | cons u us => simp at hl
  | cons s ss ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    cases us with
    | nil => simp at hl
    | cons u us =>
      cases ts with
      | nil => simp at hl2
      | cons t ts =>
        obtain ⟨a1, a2, a3⟩ := valid_cons h1
        obtain ⟨b1, b2⟩ := ints_cons.1 h2
        obtain ⟨d1, d2, d3⟩ := valid_cons h3
        have hS : Fix s := ⟨by omega, by omega⟩
        have hT : Fix t := ⟨by omega, by omega⟩
        have h := ih us ts f a3 b2 d3 (by simpa using hl) (by simpa using hl2) (by simpa using hf)
        dsimp only [ml_shape_fast_expand_zip, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
        simp only [or_truth]
        have nn : aTruth (aNot (aNumP (AVal.int u))) = false := rfl
        simp only [ite_true, Bool.false_eq_true, ite_false, fxeq_int hS hT, fxeq_int hS c1, aTruth_aBool,
          decide_eq_true_eq, h, nn, Bool.false_or, aLt, aGt, Bool.or_eq_true, gt_iff_lt]
        have done : ∀ k : Int, 0 ≤ k → Fix k →
            (if aTruth (aFxLt (AVal.int k) (AVal.int 0)) then AVal.sym "fail" else
              if aTruth (aEq (encOpt (zipS ss us ts)) (AVal.sym "fail")) then AVal.sym "fail"
              else aCons (AVal.int k) (encOpt (zipS ss us ts))) = encOpt ((zipS ss us ts).map (k :: ·)) := by
          intro k h1 h2
          have h3 : ¬ k < 0 := by omega
          simp only [fxlt_int h2 c0, aTruth_aBool, h3, decide_false, Bool.false_eq_true, ite_false]
          cases zipS ss us ts with
          | none => rfl
          | some r => simp only [encOpt, eq_fail, Option.map_some]; rfl
        by_cases e1 : u < 0 ∨ 1152921504606846975 < u
        · simp only [e1, ite_true, zipS, sop, Option.bind_none]; rfl
        · by_cases e2 : s = t
          · simp only [e1, e2, ite_true, ite_false, zipS, sop, Option.bind_some]; exact done u (by omega) b1
          · by_cases e3 : s = 1
            · subst e3
              simp only [e1, e2, ite_true, ite_false, zipS, sop, Option.bind_some]; exact done 0 (by omega) c0
            · simp only [e1, e2, e3, ite_false, zipS, sop, Option.bind_none]; rfl

private theorem expand_lead_eq (ls ss us ts : List Int) (f : Nat) (h1 : Valid ss) (h2 : Ints us) (h3 : Valid (ls ++ ts))
    (hl : ss.length = us.length) (hl2 : ss.length = ts.length) (hf : ls.length + ss.length + 1 < f)
    (hb : ls.length < 1000000000) :
    ml_shape_fast_expand_lead f (AVal.int ls.length) (enc ss) (enc us) (enc (ls ++ ts)) =
      encOpt ((zipS ss us ts).map (ls.map (fun _ => 0) ++ ·)) := by
  have c1 : Fix 1 := by decide
  have c0 : Fix 0 := by decide
  induction ls generalizing f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h := expand_zip_eq ss us ts f h1 h2 h3 hl hl2 (by simp at hf; omega)
    simp only [ml_shape_fast_expand_lead, isList_enc, aGuardTy, ite_true, List.nil_append]
    simp [-aIsList, h, aFxHalf]
  | cons k ls ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have h := ih f (valid_cons h3).2.2 (by simp at hf ⊢; omega) (by simp at hb; omega)
    simp only [List.length_cons] at hf hb
    have hN : Fix ((k :: ls).length : Int) := ⟨by omega, by simp only [List.length_cons]; omega⟩
    have hM : Fix (((k :: ls).length : Int) - 1) := ⟨by omega, by simp only [List.length_cons]; omega⟩
    have h4 : ((k :: ls).length : Int) - 1 = ls.length := by simp
    have h5 : ¬ ((k :: ls).length : Int) ≤ 0 := by simp only [List.length_cons]; omega
    simp only [ml_shape_fast_expand_lead, isList_enc, aGuardTy, ite_true, g61 hN, aGuard, fxle_int hN c0,
      fxsub_int hN c1 hM, aTruth_aBool, decide_eq_true_eq, h5, ite_false, h4, List.cons_append, enc, aCdr,
      isList_pair, h]
    cases zipS ss us ts with
    | none => rfl
    | some r => simp only [Option.map_some, encOpt, eq_fail]; rfl

omit [AValModel] in
private theorem zipS_snoc (ss us ts : List Int) (s u t : Int) (hl : ss.length = us.length)
    (hl2 : ss.length = ts.length) :
    zipS (ss ++ [s]) (us ++ [u]) (ts ++ [t]) = (zipS ss us ts).bind fun r => (sop s u t).map fun v => r ++ [v] := by
  induction ss generalizing us ts with
  | nil => cases us <;> cases ts <;> simp_all [zipS]; cases sop s u t <;> rfl
  | cons a ss ih =>
    cases us with
    | nil => simp at hl
    | cons b us =>
      cases ts with
      | nil => simp at hl2
      | cons c ts =>
        simp only [List.cons_append, zipS, ih us ts (by simpa using hl) (by simpa using hl2)]
        cases sop a b c <;> cases zipS ss us ts <;> cases sop s u t <;> simp

omit [AValModel] in
private theorem zipS_reverse (ss us ts : List Int) (hl : ss.length = us.length) (hl2 : ss.length = ts.length) :
    zipS ss.reverse us.reverse ts.reverse = (zipS ss us ts).map List.reverse := by
  induction ss generalizing us ts with
  | nil => cases us <;> cases ts <;> simp_all [zipS]
  | cons a ss ih =>
    cases us with
    | nil => simp at hl
    | cons b us =>
      cases ts with
      | nil => simp at hl2
      | cons c ts =>
        have hl' : ss.length = us.length := by simpa using hl
        have hl2' : ss.length = ts.length := by simpa using hl2
        rw [List.reverse_cons, List.reverse_cons, List.reverse_cons,
          zipS_snoc _ _ _ _ _ _ (by simpa using hl') (by simpa using hl2'), ih us ts hl' hl2']
        simp only [zipS]
        cases sop a b c <;> cases zipS ss us ts <;> simp

omit [AValModel] in
private theorem zipS_longer (ss us ts ws : List Int) (hl : ss.length = us.length) (hl2 : ss.length = ts.length) :
    zipS ss us (ts ++ ws) = (zipS ss us ts).map (· ++ ws.map fun _ => 0) := by
  induction ss generalizing us ts with
  | nil => cases ts <;> simp_all [zipS]
  | cons a ss ih =>
    cases us with
    | nil => simp at hl
    | cons b us =>
      cases ts with
      | nil => simp at hl2
      | cons c ts =>
        simp only [List.cons_append, zipS, ih us ts (by simpa using hl) (by simpa using hl2)]
        cases sop a b c <;> cases zipS ss us ts <;> simp

private theorem fast_expand_eq (ss us ts : List Int) (f : Nat) (h1 : Ints ss) (h2 : Ints us) (h3 : Ints ts)
    (hf : ss.length + us.length + ts.length + 6 < f) (hg : ss.length + us.length + ts.length < 1000000000) :
    ml_shape_fast_fast_shape_expand f (enc ss) (enc us) (enc ts) =
      ml_shape_shape_expand f (enc ss) (enc us) (enc ts) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have e1 := expand_eq ss us ts (f + 1) h1 h3 (by omega)
  have e2 := expand_eq ss us ts f h1 h3 (by omega)
  have e3 := e1.trans e2.symm
  have hp : aIsPair (ml_shape_shape_expand f (enc ss) (enc us) (enc ts)) = true := by
    rw [e2]; repeat' split
    all_goals rfl
  have v1 := fast_valid_eq ss f h1 (by omega)
  have v3 := fast_valid_eq ts f h3 (by omega)
  have c0 : Fix 0 := by decide
  have hA : Fix (ss.length : Int) := ⟨by omega, by omega⟩
  have hB : Fix (us.length : Int) := ⟨by omega, by omega⟩
  have hC : Fix (ts.length : Int) := ⟨by omega, by omega⟩
  have hD : Fix ((ts.length : Int) - ss.length) := ⟨by omega, by omega⟩
  have hn : ¬ (ss.length : Int) < 0 := by omega
  rw [e3]
  simp only [ml_shape_fast_fast_shape_expand, isList_enc, aGuardTy, ite_true, v1, v3, length_enc,
    fxlt_int hA c0, fxeq_int hA hB, fxle_int hA hC, aTruth_aBool, decide_eq_true_eq, hn, ite_false,
    fxsub_int hC hA hD]
  by_cases g1 : ss.length = us.length
  case neg => simp only [show ¬ (ss.length : Int) = us.length by omega, Bool.false_eq_true, ite_false, aTruth, hp,
      ite_true]
  by_cases g2 : ss.length ≤ ts.length
  case neg => simp only [show ¬ (ss.length : Int) ≤ ts.length by omega, Bool.false_eq_true, ite_false, ite_self,
      aTruth, hp, ite_true]
  by_cases g3 : Valid ts
  case neg => simp only [g3, ite_false, Bool.false_eq_true, ite_self, aTruth, hp, ite_true]
  by_cases g4 : Valid ss
  case neg => simp only [g4, ite_false, Bool.false_eq_true, ite_self, aTruth, hp, ite_true]
  have t1 : ts = ts.take (ts.length - ss.length) ++ ts.drop (ts.length - ss.length) := (List.take_append_drop _ _).symm
  have t2 : ss.length = (ts.drop (ts.length - ss.length)).length := by simp; omega
  have t3 : ((ts.take (ts.length - ss.length)).length : Int) = (ts.length : Int) - ss.length := by simp; omega
  have t4 := expand_lead_eq (ts.take (ts.length - ss.length)) ss us (ts.drop (ts.length - ss.length)) f g4 h2
    (t1 ▸ g3) g1 t2 (by omega) (by omega)
  have t5 : zipS ss.reverse us.reverse ts.reverse = ((zipS ss us (ts.drop (ts.length - ss.length))).map
      ((ts.take (ts.length - ss.length)).map (fun _ => 0) ++ ·)).map List.reverse := by
    conv => lhs; rw [t1]
    rw [List.reverse_append, zipS_longer _ _ _ _ (by simpa using g1) (by simp; omega), zipS_reverse _ _ _ g1 t2]
    cases zipS ss us (ts.drop (ts.length - ss.length)) <;> simp
  rw [← t1, t3] at t4
  generalize (zipS ss us (ts.drop (ts.length - ss.length))).map
      ((ts.take (ts.length - ss.length)).map (fun _ => 0) ++ ·) = o at t4 t5
  have hc1 : (ss.length : Int) = us.length := by omega
  have hc2 : (ss.length : Int) ≤ ts.length := by omega
  rw [t4]
  cases o with
  | none =>
    have : aTruth (aEq (encOpt none) (AVal.sym "fail")) = true := rfl
    simp only [this, ite_true, hc1, hc1 ▸ hc2, g3, g4, truth_true, hp]
  | some r =>
    have he : ml_shape_shape_expand f (enc ss) (enc us) (enc ts) = okInfo [enc ts, enc r] := by
      rw [e2]; simp [strideRes, g1, g3, g4, t5]
    have hr := res_id (aList [enc ts, enc r]) f (by omega)
    simp only [encOpt, eq_fail, hc1, hc1 ▸ hc2, g3, g4, truth_true, ite_true, aCons, hr, he]
    rfl

/-- UTF-8 bytes of "matmul: inputs must have rank >= 2". -/
def msgMatmulRank : List UInt8 :=
  [109, 97, 116, 109, 117, 108, 58, 32, 105, 110, 112, 117, 116, 115, 32, 109, 117, 115, 116, 32, 104, 97,
    118, 101, 32, 114, 97, 110, 107, 32, 62, 61, 32, 50]

/-- UTF-8 bytes of "matmul: invalid input shape". -/
def msgMatmulShape : List UInt8 :=
  [109, 97, 116, 109, 117, 108, 58, 32, 105, 110, 118, 97, 108, 105, 100, 32, 105, 110, 112, 117, 116, 32,
    115, 104, 97, 112, 101]

/-- UTF-8 bytes of "matmul: inner dimension mismatch". -/
def msgMatmulInner : List UInt8 :=
  [109, 97, 116, 109, 117, 108, 58, 32, 105, 110, 110, 101, 114, 32, 100, 105, 109, 101, 110, 115, 105, 111,
    110, 32, 109, 105, 115, 109, 97, 116, 99, 104]

/-- UTF-8 bytes of "matmul: output shape overflow". -/
def msgMatmulOverflow : List UInt8 :=
  [109, 97, 116, 109, 117, 108, 58, 32, 111, 117, 116, 112, 117, 116, 32, 115, 104, 97, 112, 101, 32, 111,
    118, 101, 114, 102, 108, 111, 119]

private theorem append_enc (xs ys : List Int) (f : Nat) (hf : xs.length < f) :
    ml_shape_append_ints f (enc xs) (enc ys) = enc (xs ++ ys) := by
  induction xs generalizing f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    simp [-aIsList, ml_shape_append_ints, enc]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    simp [-aIsList, ml_shape_append_ints, enc, ih f (by simpa using hf)]

/-- Outcome of the batch broadcast, independent of fuel. -/
private def bcast (a b : List Int) : List Int ⊕ List UInt8 :=
  if Valid a ∧ Valid b then
    match zipR a.reverse b.reverse with
    | some r => if Valid r.reverse then .inl r.reverse else .inr msgOverflow
    | none => .inr msgIncompatible
  else .inr msgInvalid

private theorem bcast_eq (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b) (hf : a.length + b.length + 3 < f) :
    ml_shape_shape_broadcast f (enc a) (enc b) =
      match bcast a b with
      | .inl r => okList r
      | .inr m => errMsg m := by
  rw [broadcast_eq a b f ha hb hf]
  unfold bcast
  split
  · cases zipR a.reverse b.reverse with
    | none => rfl
    | some r => dsimp only; split <;> rfl
  · rfl

omit [AValModel] in
private theorem bcast_ints {a b r : List Int} (ha : Ints a) (hb : Ints b) (h : bcast a b = .inl r) :
    Ints r ∧ r.length ≤ a.length + b.length := by
  unfold bcast at h
  split at h
  · cases hz : zipR a.reverse b.reverse with
    | none => simp [hz] at h
    | some t =>
      simp only [hz] at h
      split at h
      · obtain ⟨p1, p2, -⟩ := zipR_props _ _ _ hz
        have h' : t.reverse = r := by simpa using h
        subst h'
        refine ⟨fun d hd => ?_, by simp at p1 ⊢; omega⟩
        rcases p2 d (by simpa using hd) with g | g
        · exact ha d (by simpa using g)
        · exact hb d (by simpa using g)
      · simp at h
  · simp at h

omit [AValModel] in
private theorem take_ints_ok {xs : List Int} (h : Ints xs) (k : Nat) : Ints (xs.take k) :=
  fun d hd => h d (List.mem_of_mem_take hd)

private theorem matmul_eq (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b)
    (hf : a.length + b.length + 6 < f) (hg : a.length + b.length < 1000000000) :
    ml_shape_shape_matmul f (enc a) (enc b) =
      if a.length < 2 ∨ b.length < 2 then errMsg msgMatmulRank
      else if ¬ (Valid a ∧ Valid b) then errMsg msgMatmulShape
      else if a.getD (a.length - 1) 0 ≠ b.getD (b.length - 2) 0 then errMsg msgMatmulInner
      else match bcast (a.take (a.length - 2)) (b.take (b.length - 2)) with
        | .inr m => errMsg m
        | .inl r =>
          if Valid (r ++ [a.getD (a.length - 2) 0, b.getD (b.length - 1) 0]) then
            okInfo [enc (r ++ [a.getD (a.length - 2) 0, b.getD (b.length - 1) 0]), enc r,
              AVal.int (a.getD (a.length - 2) 0), AVal.int (a.getD (a.length - 1) 0),
                AVal.int (b.getD (b.length - 1) 0)]
          else errMsg msgMatmulOverflow := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 2 := ⟨f - 2, by omega⟩
  have er := fun m => err_info_eq m f (by omega)
  have pe : ∀ m, aIsPair (errMsg m) = true := fun _ => rfl
  have po : ∀ m, aIsPair (okInfo m) = true := fun _ => rfl
  have v1 := valid_eq a f ha (by omega)
  have v2 := valid_eq b f hb (by omega)
  simp only [ml_shape_shape_matmul, ml_shape_shape_matmul_impl, isList_enc, aGuardTy, ite_true, tag_done,
    Bool.false_eq_true, ite_false, length_enc, aIsStr, or_truth, aLt, aTruth_aBool, v1, v2]
  by_cases h1 : a.length < 2
  · simp [-aIsPair, h1, show (a.length : Int) < 2 by omega, er, pe, msgMatmulRank]
  have h1' : ¬ (a.length : Int) < 2 := by omega
  by_cases h2 : b.length < 2
  · simp [-aIsPair, h2, h1', show (b.length : Int) < 2 by omega, er, pe, msgMatmulRank]
  have h2' : ¬ (b.length : Int) < 2 := by omega
  by_cases h3 : Valid a
  case neg => simp [-aIsPair, h1, h2, h1', h2', h3, er, pe, msgMatmulShape]
  by_cases h4 : Valid b
  case neg => simp [-aIsPair, h1, h2, h1', h2', h3, h4, er, pe, msgMatmulShape]
  have i1 : (a.length : Int) - 2 = ((a.length - 2 : Nat) : Int) := by omega
  have i2 : (b.length : Int) - 2 = ((b.length - 2 : Nat) : Int) := by omega
  have i3 : (a.length : Int) - 1 = ((a.length - 1 : Nat) : Int) := by omega
  have i4 : (b.length : Int) - 1 = ((b.length - 1 : Nat) : Int) := by omega
  have t1 := take_enc a (a.length - 2) f (by omega) (by omega)
  have t2 := take_enc b (b.length - 2) f (by omega) (by omega)
  have n1 := nth_enc a (a.length - 2) f ha (by omega) (by omega)
  have n2 := nth_enc a (a.length - 1) f ha (by omega) (by omega)
  have n3 := nth_enc b (b.length - 2) f hb (by omega) (by omega)
  have n4 := nth_enc b (b.length - 1) f hb (by omega) (by omega)
  have m1 := ints_getD ha (a.length - 2)
  have m2 := ints_getD ha (a.length - 1)
  have m4 := ints_getD hb (b.length - 1)
  have ia := take_ints_ok ha (a.length - 2)
  have ib := take_ints_ok hb (b.length - 2)
  have bq := bcast_eq (a.take (a.length - 2)) (b.take (b.length - 2)) f ia ib (by simp; omega)
  have br := @bcast_ints (a.take (a.length - 2)) (b.take (b.length - 2))
  simp only [aSub, i1, i2, i3, i4, t1, t2, n1, n2, n3, n4, bq]
  generalize a.getD (a.length - 2) 0 = M at *
  generalize a.getD (a.length - 1) 0 = K at *
  generalize b.getD (b.length - 2) 0 = L at *
  generalize b.getD (b.length - 1) 0 = N at *
  by_cases h5 : K = L
  case neg => simp [-aIsPair, h1, h2, h1', h2', h3, h4, h5, er, pe, msgMatmulInner]
  cases hc : bcast (a.take (a.length - 2)) (b.take (b.length - 2)) with
  | inr m =>
    simp [-aIsPair, h1, h2, h1', h2', h3, h4, h5, errMsg]
    simp [-aIsPair, er, pe]; simp [errMsg]
  | inl r =>
    obtain ⟨r1, r2⟩ := br ia ib hc
    have q1 := List.length_take_le (a.length - 2) a
    have q2 := List.length_take_le (b.length - 2) b
    have r3 : r.length + 2 < f := by omega
    have io : Ints (r ++ [M, N]) := fun d hd => by
      simp only [List.mem_append, List.mem_cons, List.not_mem_nil, or_false] at hd
      rcases hd with h | h | h
      · exact r1 d h
      · exact h ▸ m1
      · exact h ▸ m4
    have ap := append_enc r [M, N] f (by omega)
    have vo := valid_eq (r ++ [M, N]) f io (by simp; omega)
    have p1 := push_int [] m4
    have p2 := push_int [AVal.int N] m2
    have p3 := push_int [AVal.int K, AVal.int N] m1
    have p4 := push_list r [AVal.int M, AVal.int K, AVal.int N]
    have p5 := push_list (r ++ [M, N]) [enc r, AVal.int M, AVal.int K, AVal.int N]
    have p6 := ok_info_eq (enc (r ++ [M, N])) [enc r, AVal.int M, AVal.int K, AVal.int N] f (by omega)
    simp only [fields] at p1 p2 p3 p4 p5 p6
    simp only [enc] at ap
    by_cases h6 : Valid (r ++ [M, N])
    · subst h5
      simp [-aIsPair, -aStrP, h1, h2, h1', h2', h3, h4, okList, strP_enc, ap, vo, h6, p1, p2, p3, p4, p5, p6, po]
    · subst h5
      simp [-aIsPair, -aStrP, h1, h2, h1', h2', h3, h4, okList, strP_enc, ap, vo, h6, er, pe, msgMatmulOverflow]

private theorem fnth_enc (xs : List Int) (k f : Nat) (hx : Ints xs) (hk : k < xs.length) (hn : k < 1000000000)
    (hf : xs.length < f) :
    ml_shape_fast_nth_i64 f (enc xs) (AVal.int k) = AVal.int (xs.getD k 0) := by
  have c0 : Fix 0 := by decide
  have c1 : Fix 1 := by decide
  induction xs generalizing k f with
  | nil => simp at hk
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨h1, h2⟩ := ints_cons.1 hx
    have hK : Fix (k : Int) := ⟨by omega, by omega⟩
    dsimp only [ml_shape_fast_nth_i64, enc, isList_pair, aGuardTy, aCar, aCdr]
    simp only [g61 hK, aGuard, ite_true, fxeq_int hK c0, aTruth_aBool, decide_eq_true_eq]
    cases k with
    | zero => simp only [Int.ofNat_zero, ite_true, ret_int h1, List.getD_cons_zero]
    | succ k =>
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) = 0 := by omega
      have h3 := ih k f h2 (by simpa using hk) (by omega) (by simpa using hf)
      simp only [h6, ite_false, fxsub_int hK c1 (show Fix _ from ⟨by omega, by omega⟩), h5, h3,
        ret_int (ints_getD h2 k),
        List.getD_cons_succ]

private theorem ftake_enc (xs : List Int) (k f : Nat) (hn : k < 1000000000) (hf : xs.length < f) :
    ml_shape_fast_take_i64 f (enc xs) (AVal.int k) = enc (xs.take k) := by
  have c0 : Fix 0 := by decide
  have c1 : Fix 1 := by decide
  induction xs generalizing k f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have hK : Fix (k : Int) := ⟨by omega, by omega⟩
    dsimp only [ml_shape_fast_take_i64, enc, isList_nil, aGuardTy, aCar, aCdr]
    simp only [or_truth, null_nil, Bool.or_true, g61 hK, aGuard, ite_true, isList_nil, List.take_nil, enc]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have hK : Fix (k : Int) := ⟨by omega, by omega⟩
    dsimp only [ml_shape_fast_take_i64, enc, isList_pair, aGuardTy, aCar, aCdr]
    simp only [or_truth]
    simp only [null_pair, Bool.or_false, g61 hK, aGuard, ite_true, fxle_int hK c0, aTruth_aBool, decide_eq_true_eq]
    cases k with
    | zero => simp only [Int.ofNat_zero, Int.le_refl, ite_true, isList_nil, List.take_zero, enc]
    | succ k =>
      have h5 : ((k + 1 : Nat) : Int) - 1 = k := by omega
      have h6 : ¬ ((k + 1 : Nat) : Int) ≤ 0 := by omega
      have h3 := ih k f (by omega) (by simpa using hf)
      simp only [h6, ite_false, fxsub_int hK c1 (show Fix _ from ⟨by omega, by omega⟩), h5, h3, aCons, isList_pair,
        ite_true, List.take_succ_cons, enc]

omit [AValModel] in
private theorem aAppend_enc (xs ys : List Int) : aAppend (enc xs) (enc ys) = enc (xs ++ ys) := by
  induction xs with
  | nil => cases ys <;> rfl
  | cons x xs ih => simp only [enc, aAppend, ih, List.cons_append]

private theorem fast_matmul_eq (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b)
    (hf : a.length + b.length + 8 < f) (hg : a.length + b.length < 1000000000) :
    ml_shape_fast_fast_shape_matmul f (enc a) (enc b) = ml_shape_shape_matmul f (enc a) (enc b) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have e1 := matmul_eq a b (f + 1) ha hb (by omega) hg
  have e2 := matmul_eq a b f ha hb (by omega) hg
  have e3 := e1.trans e2.symm
  have hp : aIsPair (ml_shape_shape_matmul f (enc a) (enc b)) = true := by
    rw [e2]; repeat' split
    all_goals rfl
  have v1 := fast_valid_eq a f ha (by omega)
  have v2 := fast_valid_eq b f hb (by omega)
  have c0 : Fix 0 := by decide
  have c1 : Fix 1 := by decide
  have c2 : Fix 2 := by decide
  have hA : Fix (a.length : Int) := ⟨by omega, by omega⟩
  have hB : Fix (b.length : Int) := ⟨by omega, by omega⟩
  have hn : ¬ (a.length : Int) < 0 := by omega
  rw [e3]
  dsimp only [ml_shape_fast_fast_shape_matmul]
  simp only [or_truth]
  simp only [isList_enc, aGuardTy, ite_true, v1, v2, length_enc, fxlt_int hA c0, fxlt_int hA c2, fxlt_int hB c2,
    aTruth_aBool, decide_eq_true_eq, hn, ite_false]
  by_cases h1 : a.length < 2
  · simp only [show (a.length : Int) < 2 by omega, decide_true, Bool.true_or, ite_true, hp]
  by_cases h2 : b.length < 2
  · simp only [show (b.length : Int) < 2 by omega, decide_true, Bool.true_or, Bool.or_true, ite_true, hp]
  have h1' : ¬ (a.length : Int) < 2 := by omega
  have h2' : ¬ (b.length : Int) < 2 := by omega
  by_cases h3 : Valid a
  case neg => simp [-aIsPair, h1', h2', h3, hp]
  by_cases h4 : Valid b
  case neg => simp [-aIsPair, h1', h2', h3, h4, hp]
  have i1 : (a.length : Int) - 2 = ((a.length - 2 : Nat) : Int) := by omega
  have i2 : (b.length : Int) - 2 = ((b.length - 2 : Nat) : Int) := by omega
  have i3 : (a.length : Int) - 1 = ((a.length - 1 : Nat) : Int) := by omega
  have i4 : (b.length : Int) - 1 = ((b.length - 1 : Nat) : Int) := by omega
  have ia := take_ints_ok ha (a.length - 2)
  have ib := take_ints_ok hb (b.length - 2)
  have fb := fast_broadcast_eq (a.take (a.length - 2)) (b.take (b.length - 2)) f ia ib (by simp; omega) (by simp; omega)
  have bq := bcast_eq (a.take (a.length - 2)) (b.take (b.length - 2)) f ia ib (by simp; omega)
  have br := @bcast_ints (a.take (a.length - 2)) (b.take (b.length - 2))
  have nt : aTruth (aNot aTrue) = false := rfl
  simp only [h1', h2', h3, h4, decide_false, ite_true, nt, Bool.or_self, Bool.false_eq_true, ite_false,
    fxsub_int hA c2 ⟨by omega, by omega⟩, fxsub_int hB c2 ⟨by omega, by omega⟩, fxsub_int hA c1 ⟨by omega, by omega⟩,
    fxsub_int hB c1 ⟨by omega, by omega⟩, i1, i2, i3, i4,
    fnth_enc a (a.length - 2) f ha (by omega) (by omega) (by omega),
    fnth_enc a (a.length - 1) f ha (by omega) (by omega) (by omega),
    fnth_enc b (b.length - 2) f hb (by omega) (by omega) (by omega),
    fnth_enc b (b.length - 1) f hb (by omega) (by omega) (by omega),
    ftake_enc a (a.length - 2) f (by omega) (by omega), ftake_enc b (b.length - 2) f (by omega) (by omega),
    fxeq_int (ints_getD ha (a.length - 1)) (ints_getD hb (b.length - 2)), fb, bq]
  have m1 := ints_getD ha (a.length - 2)
  have m4 := ints_getD hb (b.length - 1)
  simp only [h1, h2, h3, h4, or_self, and_self, not_true_eq_false, ite_false] at e2
  generalize a.getD (a.length - 2) 0 = M at *
  generalize a.getD (a.length - 1) 0 = K at *
  generalize b.getD (b.length - 2) 0 = L at *
  generalize b.getD (b.length - 1) 0 = N at *
  by_cases h5 : K = L
  case neg => simp [-aIsPair, h5, hp]
  cases hc : bcast (a.take (a.length - 2)) (b.take (b.length - 2)) with
  | inr m => simp [-aIsPair, h5, errMsg, hp]
  | inl r =>
    obtain ⟨r1, r2⟩ := br ia ib hc
    have io : Ints (r ++ [M, N]) := fun d hd => by
      simp only [List.mem_append, List.mem_cons, List.not_mem_nil, or_false] at hd
      rcases hd with h | h | h
      · exact r1 d h
      · exact h ▸ m1
      · exact h ▸ m4
    have vo := fast_valid_eq (r ++ [M, N]) f io (by simp at r2 ⊢; omega)
    have ap := aAppend_enc r [M, N]
    simp only [enc] at ap
    simp only [hc, h5, ne_eq, not_true_eq_false, ite_false] at e2
    by_cases h6 : Valid (r ++ [M, N])
    · have ri := res_id (aList [enc (r ++ [M, N]), enc r, AVal.int M, AVal.int L, AVal.int N]) f (by omega)
      simp only [h6, ite_true] at e2
      simp only [aList] at ri
      simp [-aIsPair, h5, okList, ap, vo, h6, ri, e2]
      simp [okInfo, fields]
    · simp [-aIsPair, h5, okList, ap, vo, h6, hp]

/-- The explicit-target fast check returns the exact product, or -1. -/
private theorem rprod_cases (ds : List Int) (p : Int) (f : Nat) (hd : Ints ds) (hp : 1 ≤ p)
    (hp' : p ≤ 1125899906842623) (hf : ds.length < f) :
    ((∀ d ∈ ds, 0 < d) ∧ p * prod ds ≤ 1125899906842623 ∧ 1 ≤ p * prod ds ∧
        ml_shape_fast_fast_reshape_prod f (enc ds) (AVal.int p) = AVal.int (p * prod ds)) ∨
      ml_shape_fast_fast_reshape_prod f (enc ds) (AVal.int p) = AVal.int (-1) := by
  have c0 : Fix 1073741824 := by decide
  have c1 : Fix 1125899906842623 := by decide
  have rm : aRet61 (AVal.int (-1)) = AVal.int (-1) := by decide
  induction ds generalizing p f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have hP : Fix p := ⟨by omega, by omega⟩
    left
    refine ⟨by simp, by simpa [prod] using hp', by simpa [prod] using hp, ?_⟩
    dsimp only [ml_shape_fast_fast_reshape_prod, enc, isList_nil, aGuardTy]
    simp only [ite_true, null_nil, g61 hP, aGuard, ret_int hP, prod, Int.mul_one]
  | cons d ds ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    obtain ⟨hd1, hds⟩ := ints_cons.1 hd
    have hP : Fix p := ⟨by omega, by omega⟩
    have nn : aTruth (aNot (aNumP (AVal.int d))) = false := rfl
    dsimp only [ml_shape_fast_fast_reshape_prod, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
    simp only [or_truth]
    simp only [ite_true, Bool.false_eq_true, ite_false, g61 hP, aGuard, nn, aLe, aGe, aTruth_aBool, Bool.false_or,
      Bool.or_eq_true, decide_eq_true_eq, fxlt_int hP c0]
    by_cases h1 : d ≤ 0 ∨ d ≥ 1073741824
    · right; simp only [h1, ite_true, rm]
    by_cases h2 : p < 1073741824
    case neg => right; simp only [h1, h2, ite_false, rm]
    have m := small_mul (a := p) (b := d) ⟨by omega, h2⟩ ⟨by omega, by omega⟩
    have hM : Fix (p * d) := ⟨by omega, by omega⟩
    have h3 : 1 * 1 ≤ p * d := Int.mul_le_mul (by omega) (by omega) (by omega) (by omega)
    simp only [h1, h2, ite_true, ite_false, fxmul_int hP hd1 hM, fxgt_int hM c1, aTruth_aBool, decide_eq_true_eq]
    by_cases h4 : 1125899906842623 < p * d
    · right; simp only [h4, ite_true, rm]
    simp only [h4, ite_false]
    rcases ih (p * d) f hds (by omega) (by omega) (by simpa using hf) with ⟨a, b, c, e⟩ | e
    · left
      refine ⟨fun x hx => ?_, by simpa [prod, Int.mul_assoc] using b, by simpa [prod, Int.mul_assoc] using c, ?_⟩
      · rcases List.mem_cons.1 hx with hx | hx
        · omega
        · exact a x hx
      · rw [e, ret_int ⟨by omega, by omega⟩, prod, Int.mul_assoc]
    · right; rw [e, rm]

omit [AValModel] in
private theorem pos_valid {ds : List Int} (h : ∀ d ∈ ds, 0 < d) : posProd ds = prod ds := by
  induction ds with
  | nil => rfl
  | cons d ds ih =>
    have h1 := h d (by simp)
    have h2 : d ≠ 0 := by omega
    simp [posProd, prod, h2, ih fun x hx => h x (by simp [hx])]

/-- Source index addressed through a broadcast view: extra leading axes are dropped and unit axes read slot 0. -/
def project (src idx : List Int) : List Int :=
  List.zipWith (fun s i => if s = 1 then 0 else i) src (idx.drop (idx.length - src.length))

omit [AValModel] in
private theorem dot_snoc (xs ys : List Int) (x y : Int) (hl : xs.length = ys.length) :
    dot (xs ++ [x]) (ys ++ [y]) = dot xs ys + x * y := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all [dot]
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys => simp [dot, ih ys (by simpa using hl), Int.add_assoc]

omit [AValModel] in
private theorem dot_reverse (xs ys : List Int) (hl : xs.length = ys.length) :
    dot xs.reverse ys.reverse = dot xs ys := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys =>
      have hl' : xs.length = ys.length := by simpa using hl
      rw [List.reverse_cons, List.reverse_cons, dot_snoc _ _ _ _ (by simpa using hl'), ih ys hl', dot, Int.add_comm]

omit [AValModel] in
private theorem inb_snoc (xs ys : List Int) (x y : Int) (hl : xs.length = ys.length) :
    InBounds (xs ++ [x]) (ys ++ [y]) ↔ InBounds xs ys ∧ 0 ≤ x ∧ x < y := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all [InBounds]
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys => simp [InBounds, ih ys (by simpa using hl), and_assoc]

omit [AValModel] in
private theorem inb_reverse (xs ys : List Int) (hl : xs.length = ys.length) :
    InBounds xs.reverse ys.reverse ↔ InBounds xs ys := by
  induction xs generalizing ys with
  | nil => cases ys <;> simp_all
  | cons a xs ih =>
    cases ys with
    | nil => simp at hl
    | cons b ys =>
      have hl' : xs.length = ys.length := by simpa using hl
      rw [List.reverse_cons, List.reverse_cons, inb_snoc _ _ _ _ (by simpa using hl'), ih ys hl', InBounds, and_comm]

omit [AValModel] in
private theorem dot_zeros (is : List Int) (ts : List Int) : dot is (ts.map fun _ => 0) = 0 := by
  induction is generalizing ts with
  | nil => cases ts <;> rfl
  | cons i is ih => cases ts <;> simp [dot, ih]

omit [AValModel] in
/-- Reading a stretched view from the last axis: each address is a source address. -/
private theorem zipS_dot (ss us ts r is : List Int) (h : zipS ss us ts = some r) (hi : InBounds is ts) :
    ss.length ≤ ts.length ∧ r.length = ts.length ∧
      InBounds (List.zipWith (fun s i => if s = 1 then 0 else i) ss is) ss ∧
      dot is r = dot (List.zipWith (fun s i => if s = 1 then 0 else i) ss is) us := by
  induction ss generalizing us ts r is with
  | nil =>
    simp only [zipS, Option.some.injEq] at h
    subst h
    simp [InBounds, dot_zeros, dot]
  | cons s ss ih =>
    cases ts with
    | nil => cases us <;> simp [zipS] at h
    | cons t ts =>
      cases us with
      | nil => simp [zipS] at h
      | cons u us =>
        cases is with
        | nil => simp [InBounds] at hi
        | cons i is =>
          obtain ⟨⟨i1, i2⟩, i3⟩ := hi
          cases hz : zipS ss us ts with
          | none => cases hs : sop s u t <;> simp [zipS, hz, hs] at h
          | some q =>
            cases hs : sop s u t with
            | none => simp [zipS, hs] at h
            | some v =>
              simp only [zipS, hz, hs, Option.bind_some, Option.map_some, Option.some.injEq] at h
              subst h
              obtain ⟨a1, a2, a3, a4⟩ := ih us ts q is hz i3
              unfold sop at hs
              split at hs
              · simp at hs
              by_cases e1 : s = 1
              · subst e1
                refine ⟨by simpa using a1, by simpa using a2, by simp [InBounds, a3], ?_⟩
                have : i * v = 0 := by
                  split at hs
                  · have : i = 0 := by omega
                    simp [this]
                  · simp only [ite_true, Option.some.injEq] at hs; simp [← hs]
                simp [dot, a4, this]
              · split at hs
                · next e2 =>
                  simp only [Option.some.injEq] at hs
                  subst hs; subst e2
                  exact ⟨by simpa using a1, by simpa using a2, by simp [InBounds, a3, e1, i1, i2], by simp [dot, a4,
                    e1]⟩
                · simp at hs

omit [AValModel] in
private theorem zipWith_take (g : Int → Int → Int) (xs ys : List Int) :
    List.zipWith g xs (ys.take xs.length) = List.zipWith g xs ys := by
  induction xs generalizing ys with
  | nil => rfl
  | cons x xs ih => cases ys <;> simp [ih]

omit [AValModel] in
private theorem strideRes_dot (ss us ts r is : List Int) (h : strideRes ss us ts = .inl r) (hi : InBounds is ts) :
    r.length = ts.length ∧ InBounds (project ss is) ss ∧ dot is r = dot (project ss is) us := by
  unfold strideRes at h
  split at h
  · simp at h
  next hl =>
  split at h
  · simp at h
  have hl : ss.length = us.length := by omega
  have hil := inb_length hi
  cases hz : zipS ss.reverse us.reverse ts.reverse with
  | none => simp [hz] at h
  | some q =>
    simp only [hz, Sum.inl.injEq] at h
    subst h
    obtain ⟨a1, a2, a3, a4⟩ := zipS_dot _ _ _ _ is.reverse hz ((inb_reverse _ _ hil).2 hi)
    simp only [List.length_reverse] at a1 a2
    have hd : (is.drop (is.length - ss.length)).length = ss.length := by simp; omega
    have hp : (project ss is).reverse =
        List.zipWith (fun s i => if s = 1 then 0 else i) ss.reverse is.reverse := by
      have h1 : (is.drop (is.length - ss.length)).reverse = is.reverse.take ss.reverse.length := by
        rw [List.reverse_drop]; congr 1; simp; omega
      unfold project
      rw [List.reverse_zipWith (by omega), h1, zipWith_take]
    have hpl : (project ss is).length = ss.length := by simp [project]; omega
    rw [← hp] at a3 a4
    refine ⟨by simpa using a2, (inb_reverse _ _ hpl).1 a3, ?_⟩
    rw [dot_reverse _ _ (by omega)] at a4
    rw [← a4, ← dot_reverse is q.reverse (by simp; omega), List.reverse_reverse]

private theorem fxadd_nat {i : Nat} (h : i < 1000000000) :
    aFxAdd (AVal.int i) (AVal.int 1) = AVal.int ((i + 1 : Nat) : Int) := by
  have w1 : aFxWrap (i : Int) = i := aFxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
  have w2 : aFxWrap 1 = 1 := by decide
  have w3 : aFxWrap ((i : Int) + 1) = (i : Int) + 1 :=
    aFxWrap_of_bounds (by simp only [aFxHalf]; omega) (by simp only [aFxHalf]; omega)
  have h5 : aIsFix (i : Int) = true := fix_fx ⟨by omega, by omega⟩
  have h6 : aIsFix 1 = true := by decide
  simp only [aFxAdd, h5, h6, Bool.and_self, ite_true, aFxAddInt, w1, w2, w3, Int.natCast_add, Int.cast_ofNat_Int]

private theorem swap_loop (xs : List Int) (n i j f : Nat) (u v : Int) (hx : Ints xs) (hu : Fix u) (hv : Fix v)
    (hn : n + xs.length < 1000000000) (hi : i < 1000000000) (hj : j < 1000000000) (hf : xs.length < f) :
    ml_shape_fast_swap_axes_loop f (enc xs) (AVal.int n) (AVal.int i) (AVal.int j) (AVal.int u) (AVal.int v) =
      enc (xs.mapIdx fun k x => if n + k = i then v else if n + k = j then u else x) := by
  have hI : Fix (i : Int) := ⟨by omega, by omega⟩
  have hJ : Fix (j : Int) := ⟨by omega, by omega⟩
  induction xs generalizing n f with
  | nil =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have hN : Fix (n : Int) := ⟨by omega, by omega⟩
    dsimp only [ml_shape_fast_swap_axes_loop, enc, isList_nil, aGuardTy]
    simp only [ite_true, null_nil, g61 hN, g61 hI, g61 hJ, g61 hu, g61 hv, aGuard, isList_nil, List.mapIdx_nil, enc]
  | cons x xs ih =>
    obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have hN : Fix (n : Int) := ⟨by omega, by omega⟩
    simp only [List.length_cons] at hn hf
    have h := ih (n + 1) f (ints_cons.1 hx).2 (by omega) (by omega)
    have q : (fun k x => if n + (k + 1) = i then v else if n + (k + 1) = j then u else x) =
        fun k (x : Int) => if n + 1 + k = i then v else if n + 1 + k = j then u else x := by
      funext k x; simp only [show n + (k + 1) = n + 1 + k by omega]
    dsimp only [ml_shape_fast_swap_axes_loop, enc, isList_pair, aGuardTy, null_pair, aCar, aCdr]
    simp only [ite_true, Bool.false_eq_true, ite_false, g61 hN, g61 hI, g61 hJ, g61 hu, g61 hv, aGuard,
      fxeq_int hN hI, fxeq_int hN hJ, aTruth_aBool, decide_eq_true_eq, fxadd_nat (show n < 1000000000 by omega), h,
        aCons,
      isList_pair, List.mapIdx_cons, enc, Nat.add_zero, Int.natCast_inj, q]
    split
    · rfl
    · split <;> rfl

omit [AValModel] in
private theorem swapAt_comm (xs : List Int) (i j : Nat) (hi : i < xs.length) (hj : j < xs.length) :
    swapAt xs i j = swapAt xs j i := by
  apply List.ext_getElem (by simp [swapAt])
  intro n h1 h2
  simp only [swapAt, List.getD_eq_getElem?_getD, List.getElem_set, List.getElem?_eq_getElem hi,
    List.getElem?_eq_getElem hj, Option.getD_some]
  by_cases a : j = n <;> by_cases b : i = n <;> simp_all

omit [AValModel] in
private theorem mapIdx_swap (xs : List Int) (i j : Nat) (hi : i < xs.length) (hj : j < xs.length) :
    (xs.mapIdx fun k x => if 0 + k = i then xs.getD j 0 else if 0 + k = j then xs.getD i 0 else x) = swapAt xs i j := by
  apply List.ext_getElem (by simp [swapAt])
  intro n h1 h2
  simp only [swapAt, List.getElem_mapIdx, List.getElem_set, Nat.zero_add]
  by_cases a : n = i <;> by_cases b : n = j
  · subst a; subst b; simp
  · simp [a]; intro h; omega
  · subst b; simp [a]
  · have a' : ¬ i = n := fun h => a h.symm
    have b' : ¬ j = n := fun h => b h.symm
    simp [a, b, a', b']

private theorem fast_swap_le (xs : List Int) (i j f : Nat) (hx : Ints xs) (h2 : 2 ≤ xs.length) (h4 : xs.length ≤ 4)
    (hij : i ≤ j) (hj : j < xs.length) (hf : xs.length + 1 < f) :
    ml_shape_fast_fast_swap_axes f (enc xs) (AVal.int xs.length) (AVal.int i) (AVal.int j) = enc (swapAt xs i j) := by
  obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
  have hI : Fix (i : Int) := ⟨by omega, by omega⟩
  have hJ : Fix (j : Int) := ⟨by omega, by omega⟩
  have hN : Fix (xs.length : Int) := ⟨by omega, by omega⟩
  have c0 : Fix 0 := by decide
  have c2 : Fix 2 := by decide
  have c4 : Fix 4 := by decide
  have n1 := fnth_enc xs i f hx (by omega) (by omega) (by omega)
  have n2 := fnth_enc xs j f hx hj (by omega) (by omega)
  have hl := swap_loop xs 0 i j f _ _ hx (ints_getD hx i) (ints_getD hx j) (by omega) (by omega) (by omega) (by omega)
  rw [mapIdx_swap xs i j (by omega) hj, Int.ofNat_zero] at hl
  have ol : ∀ ys, aIsOpt aIsList (enc ys) = true := fun ys => by cases ys <;> rfl
  dsimp only [ml_shape_fast_fast_swap_axes]
  simp only [or_truth]
  simp only [isList_enc, aGuardTy, g61 hN, g61 hI, g61 hJ, aGuard, ite_true, fxgt_int hI hJ, fxlt_int hI c0,
    fxge_int hJ hN, fxlt_int hN c2, fxgt_int hN c4, fxeq_int hI hJ, fxeq_int hN c2, aTruth_aBool, n1, n2, hl,
    show ¬ (j : Int) < i by omega, show ¬ (i : Int) < 0 by omega, show ¬ (xs.length : Int) ≤ j by omega,
    show ¬ (xs.length : Int) < 2 by omega, show ¬ (4 : Int) < xs.length by omega, decide_false, Bool.or_self,
    Bool.false_eq_true, ite_false, decide_eq_true_eq]
  by_cases e : (i : Int) = j
  · have e' : i = j := by omega
    subst e'
    have : swapAt xs i i = xs := by
      apply List.ext_getElem (by simp [swapAt])
      intro n h1 h2
      simp only [swapAt, List.getD_eq_getElem?_getD, List.getElem_set, List.getElem?_eq_getElem hj, Option.getD_some]
      by_cases a : i = n <;> simp_all
    simp only [ite_true, ol, this]
  · simp only [e, ite_false]
    by_cases e2 : (xs.length : Int) = 2
    · match xs, h2 with
      | [a, b], _ =>
        have e3 : i = 0 ∧ j = 1 := by simp at hj; omega
        obtain ⟨rfl, rfl⟩ := e3
        rfl
      | _ :: _ :: _ :: _, _ => simp at e2; omega
    · simp only [e2, ite_false, ol, ite_true]

private theorem fast_swap_eq (xs : List Int) (i j f : Nat) (hx : Ints xs) (h2 : 2 ≤ xs.length) (h4 : xs.length ≤ 4)
    (hi : i < xs.length) (hj : j < xs.length) (hf : xs.length + 2 < f) :
    ml_shape_fast_fast_swap_axes f (enc xs) (AVal.int xs.length) (AVal.int i) (AVal.int j) = enc (swapAt xs i j) := by
  by_cases h : i ≤ j
  · exact fast_swap_le xs i j f hx h2 h4 h hj (by omega)
  · obtain ⟨f, rfl⟩ : ∃ k, f = k + 1 := ⟨f - 1, by omega⟩
    have e := fast_swap_le xs j i f hx h2 h4 (by omega) hi (by omega)
    have hI : Fix (i : Int) := ⟨by omega, by omega⟩
    have hJ : Fix (j : Int) := ⟨by omega, by omega⟩
    have hN : Fix (xs.length : Int) := ⟨by omega, by omega⟩
    have ol : ∀ ys, aIsOpt aIsList (enc ys) = true := fun ys => by cases ys <;> rfl
    simp only [ml_shape_fast_fast_swap_axes, isList_enc, aGuardTy, g61 hN, g61 hI, g61 hJ, aGuard, ite_true,
      fxgt_int hI hJ, aTruth_aBool, decide_eq_true_eq, show (j : Int) < i by omega, e, ol]
    rw [swapAt_comm xs i j hi hj]

/-! ## Overflow-safe products and dimension rules -/

omit [AValModel] in
/-- The checked product is exact when it fits in 50 bits and 0 on every other machine-integer pair. -/
theorem checked_prod_exact (a b : Int) (ha : Fix a) (hb : Fix b) :
    ml_shape_checked_dim_prod (AVal.int a) (AVal.int b) =
      AVal.int (if 0 < a ∧ 0 < b ∧ a * b ≤ 1125899906842623 then a * b else 0) := by
  have h : Fix (if 0 < a ∧ 0 < b ∧ a * b ≤ 1125899906842623 then a * b else 0) := by
    split
    · next h => have := Int.mul_pos h.1 h.2.1; exact ⟨by omega, by omega⟩
    · decide
  simp only [ml_shape_checked_dim_prod, g61 ha, g61 hb, aGuard, ite_true, bounded_eq ha hb, ret_int h]

omit [AValModel] in
/-- A nonzero checked product never wrapped. -/
theorem checked_prod_nonzero (a b : Int) (ha : Fix a) (hb : Fix b)
    (h : ml_shape_checked_dim_prod (AVal.int a) (AVal.int b) ≠ AVal.int 0) :
    ml_shape_checked_dim_prod (AVal.int a) (AVal.int b) = AVal.int (a * b) ∧ a * b ≤ 1125899906842623 := by
  rw [checked_prod_exact a b ha hb] at h ⊢
  split at h
  · next h1 => simp [h1]
  · simp at h

omit [AValModel] in
/-- The checked product ignores argument order, including on rejected inputs. -/
theorem checked_prod_comm (a b : Int) (ha : Fix a) (hb : Fix b) :
    ml_shape_checked_dim_prod (AVal.int a) (AVal.int b) = ml_shape_checked_dim_prod (AVal.int b) (AVal.int a) := by
  rw [checked_prod_exact a b ha hb, checked_prod_exact b a hb ha, Int.mul_comm b a]
  congr 2; simp only [and_left_comm]

private theorem dim_rule_eq {a b : Int} (ha : Fix a) (hb : Fix b) :
    ml_shape_broadcast_dim_rule (AVal.int a) (AVal.int b) =
      AVal.int (if a = b then a else if a = 1 then b else if b = 1 then a else 0) := by
  have h : Fix (if a = b then a else if a = 1 then b else if b = 1 then a else 0) := by
    split
    · exact ha
    · split
      · exact hb
      · split
        · exact ha
        · decide
  rw [← ret_int h]
  simp only [ml_shape_broadcast_dim_rule, g61 ha, g61 hb, aGuard, ite_true, aNumEq, aTruth_aBool, decide_eq_true_eq]
  congr 1
  split
  · rfl
  · split
    · rfl
    · split <;> rfl

/-- Broadcasting two dimensions is symmetric. -/
theorem dim_rule_comm (a b : Int) (ha : Fix a) (hb : Fix b) :
    ml_shape_broadcast_dim_rule (AVal.int a) (AVal.int b) = ml_shape_broadcast_dim_rule (AVal.int b) (AVal.int a) := by
  rw [dim_rule_eq ha hb, dim_rule_eq hb ha]
  congr 1; repeat' split
  all_goals omega

/-- Broadcasting three dimensions gives the same result in either grouping. -/
theorem dim_rule_assoc (a b c : Int) (ha : Fix a) (hb : Fix b) (hc : Fix c) :
    ml_shape_broadcast_dim_rule (ml_shape_broadcast_dim_rule (AVal.int a) (AVal.int b)) (AVal.int c) =
      ml_shape_broadcast_dim_rule (AVal.int a) (ml_shape_broadcast_dim_rule (AVal.int b) (AVal.int c)) := by
  have h : ∀ {x y : Int}, Fix x → Fix y → Fix (if x = y then x else if x = 1 then y else if y = 1 then x else 0) := by
    intro x y hx hy
    split
    · exact hx
    · split
      · exact hy
      · split
        · exact hx
        · decide
  rw [dim_rule_eq ha hb, dim_rule_eq hb hc, dim_rule_eq (h ha hb) hc, dim_rule_eq ha (h hb hc)]
  congr 1
  by_cases h1 : a = b <;> by_cases h2 : a = 1 <;> by_cases h3 : b = 1 <;> by_cases h4 : b = c <;>
    by_cases h5 : c = 1 <;> by_cases h6 : a = c <;> simp_all <;> omega

/-- Compatible positive dimensions broadcast to the larger one. -/
theorem dim_rule_max (a b : Int) (ha : Fix a) (hb : Fix b) (h1 : 1 ≤ a) (h2 : 1 ≤ b) (h : a = b ∨ a = 1 ∨ b = 1) :
    ml_shape_broadcast_dim_rule (AVal.int a) (AVal.int b) = AVal.int (max a b) := by
  rw [dim_rule_eq ha hb]
  congr 1; repeat' split
  all_goals omega

/-- Incompatible dimensions give the 0 marker. -/
theorem dim_rule_incompatible (a b : Int) (ha : Fix a) (hb : Fix b) (h1 : a ≠ b) (h2 : a ≠ 1) (h3 : b ≠ 1) :
    ml_shape_broadcast_dim_rule (AVal.int a) (AVal.int b) = AVal.int 0 := by
  rw [dim_rule_eq ha hb]; simp [h1, h2, h3]

/-! ## Scalar offsets -/

omit [AValModel] in
/-- The reported extent of a strided dimension bounds the offset of each legal index. -/
theorem stride_extent_bound (d s i : Int) (hd : Fix d) (hs : Fix s) (h1 : 1 ≤ d) (h2 : 0 ≤ s)
    (h3 : (d - 1) * s ≤ 1125899906842623) (h4 : i < d) :
    ml_shape_stride_max_offset (AVal.int d) (AVal.int s) = AVal.int ((d - 1) * s) ∧
      i * s ≤ aUnboxInt (ml_shape_stride_max_offset (AVal.int d) (AVal.int s)) := by
  have m := Int.mul_nonneg (a := d - 1) (b := s) (by omega) h2
  have n := Int.mul_le_mul_of_nonneg_right (a := i) (b := d - 1) (by omega) h2
  have e : ml_shape_stride_max_offset (AVal.int d) (AVal.int s) = AVal.int ((d - 1) * s) := by
    have r := ret_int (a := (d - 1) * s) ⟨by omega, by omega⟩
    simp [-aIn61, -aRet61, ml_shape_stride_max_offset, g61 hd, g61 hs, show ¬ (d - 1) * s < 0 by omega,
      show ¬ 1125899906842623 < (d - 1) * s by omega, r]
  exact ⟨e, by rw [e]; exact n⟩

omit [AValModel] in
/-- A validated slice length is the exact extent and fits its dimension. -/
theorem slice_len_exact (d s e : Int) (hd : Fix d) (hs : Fix s) (he : Fix e) (h1 : 0 ≤ s) (h2 : s ≤ e) (h3 : e ≤ d) :
    ml_shape_slice_len_valid (AVal.int d) (AVal.int s) (AVal.int e) = AVal.int (e - s) ∧
      0 ≤ aUnboxInt (ml_shape_slice_len_valid (AVal.int d) (AVal.int s) (AVal.int e)) ∧
      aUnboxInt (ml_shape_slice_len_valid (AVal.int d) (AVal.int s) (AVal.int e)) ≤ d := by
  have r := ret_int (a := e - s) ⟨by have := he.2; omega, by have := he.2; omega⟩
  have q : ml_shape_slice_len_valid (AVal.int d) (AVal.int s) (AVal.int e) = AVal.int (e - s) := by
    simp only [ml_shape_slice_len_valid, g61 hd, g61 hs, g61 he, aGuard, ite_true, aSub, r]
  rw [q]; exact ⟨rfl, by simp only [aUnboxInt]; omega, by simp only [aUnboxInt]; omega⟩

omit [AValModel] in
private theorem row_col {m n i j : Int} (h1 : 0 ≤ i) (h2 : i < m) (h3 : 0 ≤ j) (h4 : j < n) :
    0 ≤ i * n ∧ i * n + j < m * n := by
  have a := Int.mul_nonneg h1 (show 0 ≤ n by omega)
  have b := Int.mul_le_mul_of_nonneg_right (a := i + 1) (b := m) (c := n) (by omega) (by omega)
  rw [Int.add_mul] at b
  exact ⟨a, by omega⟩

omit [AValModel] in
private theorem flat2_eq {i j m n : Int} (hm : Fix m) (hn : Fix n) (hb : Fix (m * n)) (h1 : 0 ≤ i) (h2 : i < m)
    (h3 : 0 ≤ j) (h4 : j < n) :
    ml_shape_flat_offset_2d_safe (AVal.int i) (AVal.int j) (AVal.int m) (AVal.int n) (AVal.int n) (AVal.int 1)
      (AVal.int (m * n)) = AVal.int (i * n + j) := by
  obtain ⟨a, b⟩ := row_col h1 h2 h3 h4
  have gi := g61 (x := i) ⟨by omega, by have := hm.2; omega⟩
  have gj := g61 (x := j) ⟨by omega, by have := hn.2; omega⟩
  have r := ret_int (a := i * n + j) ⟨by omega, by have := hb.2; omega⟩
  simp only [ml_shape_flat_offset_2d_safe, gi, gj, g61 hm, g61 hn, g61 hb, g61 (show Fix 1 by decide), aGuard, ite_true,
    aMul, aAdd, Int.mul_one, r]

omit [AValModel] in
/-- A row-major matrix offset stays inside a buffer of rows times columns elements. -/
theorem offset_2d_in_buffer (i j m n : Int) (hm : Fix m) (hn : Fix n) (hb : Fix (m * n)) (h1 : 0 ≤ i) (h2 : i < m)
    (h3 : 0 ≤ j) (h4 : j < n) :
    ml_shape_flat_offset_2d_safe (AVal.int i) (AVal.int j) (AVal.int m) (AVal.int n) (AVal.int n) (AVal.int 1)
        (AVal.int (m * n)) = AVal.int (i * n + j) ∧
      aUnboxInt (ml_shape_flat_offset_2d_safe (AVal.int i) (AVal.int j) (AVal.int m) (AVal.int n) (AVal.int n)
        (AVal.int 1) (AVal.int (m * n))) < m * n := by
  have e := flat2_eq hm hn hb h1 h2 h3 h4
  exact ⟨e, by rw [e]; exact (row_col h1 h2 h3 h4).2⟩

omit [AValModel] in
/-- Two matrix positions never share a row-major offset. -/
theorem offset_2d_injective (i j k l m n : Int) (hm : Fix m) (hn : Fix n) (hb : Fix (m * n)) (h1 : 0 ≤ i) (h2 : i < m)
    (h3 : 0 ≤ j) (h4 : j < n) (h5 : 0 ≤ k) (h6 : k < m) (h7 : 0 ≤ l) (h8 : l < n)
    (h : ml_shape_flat_offset_2d_safe (AVal.int i) (AVal.int j) (AVal.int m) (AVal.int n) (AVal.int n) (AVal.int 1)
        (AVal.int (m * n)) =
      ml_shape_flat_offset_2d_safe (AVal.int k) (AVal.int l) (AVal.int m) (AVal.int n) (AVal.int n) (AVal.int 1)
        (AVal.int (m * n))) :
    i = k ∧ j = l := by
  rw [flat2_eq hm hn hb h1 h2 h3 h4, flat2_eq hm hn hb h5 h6 h7 h8] at h
  have h9 : i * n + j = k * n + l := by simpa using h
  have hik : i = k := by
    rcases Int.lt_trichotomy i k with g | g | g
    · have := Int.mul_le_mul_of_nonneg_right (a := i + 1) (b := k) (c := n) (by omega) (by omega)
      rw [Int.add_mul] at this; omega
    · exact g
    · have := Int.mul_le_mul_of_nonneg_right (a := k + 1) (b := i) (c := n) (by omega) (by omega)
      rw [Int.add_mul] at this; omega
  subst hik
  exact ⟨rfl, by omega⟩

omit [AValModel] in
/-- A row-major volume offset stays inside a buffer of depth times rows times columns elements. -/
theorem offset_3d_in_buffer (i j k l m n : Int) (hl : Fix l) (hm : Fix m) (hn : Fix n) (hs : Fix (m * n))
    (hb : Fix (l * (m * n))) (h1 : 0 ≤ i) (h2 : i < l) (h3 : 0 ≤ j) (h4 : j < m) (h5 : 0 ≤ k) (h6 : k < n) :
    ml_shape_flat_offset_3d_safe (AVal.int i) (AVal.int j) (AVal.int k) (AVal.int l) (AVal.int m) (AVal.int n)
        (AVal.int (m * n)) (AVal.int n) (AVal.int 1) (AVal.int (l * (m * n))) = AVal.int (i * (m * n) + j * n + k) ∧
      aUnboxInt (ml_shape_flat_offset_3d_safe (AVal.int i) (AVal.int j) (AVal.int k) (AVal.int l) (AVal.int m)
        (AVal.int n) (AVal.int (m * n)) (AVal.int n) (AVal.int 1) (AVal.int (l * (m * n)))) < l * (m * n) := by
  obtain ⟨a, b⟩ := row_col h3 h4 h5 h6
  obtain ⟨c, d⟩ := row_col h1 h2 (show 0 ≤ j * n + k by omega) b
  have gi := g61 (x := i) ⟨by omega, by have := hl.2; omega⟩
  have gj := g61 (x := j) ⟨by omega, by have := hm.2; omega⟩
  have gk := g61 (x := k) ⟨by omega, by have := hn.2; omega⟩
  have r := ret_int (a := i * (m * n) + j * n + k) ⟨by omega, by have := hb.2; omega⟩
  have e : ml_shape_flat_offset_3d_safe (AVal.int i) (AVal.int j) (AVal.int k) (AVal.int l) (AVal.int m) (AVal.int n)
      (AVal.int (m * n)) (AVal.int n) (AVal.int 1) (AVal.int (l * (m * n))) = AVal.int (i * (m * n) + j * n + k) := by
    simp only [ml_shape_flat_offset_3d_safe, gi, gj, gk, g61 hl, g61 hm, g61 hn, g61 hs, g61 hb,
      g61 (show Fix 1 by decide), aGuard, ite_true, aMul, aAdd, Int.mul_one, r]
  exact ⟨e, by rw [e]; simp only [aUnboxInt]; omega⟩

/-! ## Element counts and validity -/

/-- The validity check accepts exactly the shapes with no negative dimension and a bounded positive product. -/
theorem shape_valid_iff (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_valid_p f (enc ds) = aTrue ↔ Valid ds := by
  rw [valid_eq ds f hd hf]; split <;> simp_all

/-- On valid shapes the element count is the exact product, nonnegative and below 2^50. -/
theorem numel_exact (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_numel f (enc ds) = AVal.int (prod ds) ∧ 0 ≤ aUnboxInt (ml_shape_shape_numel f (enc ds)) ∧
      aUnboxInt (ml_shape_shape_numel f (enc ds)) ≤ 1125899906842623 := by
  have e := numel_eq ds f hv hf
  have b := prod_bounds hv.1
  have l := hv.2
  exact ⟨e, by rw [e]; exact b.1, by rw [e]; simp only [aUnboxInt]; omega⟩

/-- On any machine-integer shape, valid or not, a returned count is never a wrapped product. -/
theorem numel_never_wraps (ds : List Int) (n : Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 1 < f)
    (h : ml_shape_shape_numel f (enc ds) = AVal.int n) :
    n = prod ds := by
  rcases numel_cases ds f hd hf with e | e <;> rw [e] at h
  · simpa using h.symm
  · simp at h

omit [AValModel] in
private theorem prod_zero {ds : List Int} : prod ds = 0 ↔ 0 ∈ ds := by
  induction ds with
  | nil => simp [prod]
  | cons d ds ih => simp [prod, Int.mul_eq_zero, ih, eq_comm (a := (0 : Int)) (b := d)]

/-- A valid shape is empty exactly when some dimension is zero. -/
theorem numel_zero_iff (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length + 1 < f) :
    ml_shape_shape_numel f (enc ds) = AVal.int 0 ↔ 0 ∈ ds := by
  rw [numel_eq ds f hv hf, ← prod_zero]; simp

/-- Element counts multiply when shapes are concatenated. -/
theorem numel_append (xs ys : List Int) (f : Nat) (hv : Valid (xs ++ ys)) (hf : (xs ++ ys).length + 1 < f) :
    ml_shape_shape_numel f (enc (xs ++ ys)) =
      aMul (ml_shape_shape_numel f (enc xs)) (ml_shape_shape_numel f (enc ys)) := by
  obtain ⟨h1, h2⟩ := valid_append hv
  simp only [List.length_append] at hf
  rw [numel_eq _ f hv (by simp; omega), numel_eq _ f h1 (by omega), numel_eq _ f h2 (by omega), prod_append]; rfl

/-! ## Row-major strides -/

/-- Each stride is the element count of the dimensions to its right. -/
theorem strides_exact (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length < f) :
    ml_shape_shape_contiguous_strides f (enc ds) = enc (suffixes ds) := strides_eq ds f hv hf

/-- There is one stride per dimension. -/
theorem strides_rank (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length < f) :
    aLength (ml_shape_shape_contiguous_strides f (enc ds)) = aLength (enc ds) := by
  rw [strides_eq ds f hv hf, length_enc, length_enc, suffixes_length]

/-- Strides never grow toward the inner dimensions of a nonempty shape. -/
theorem strides_descend (ds : List Int) (k f : Nat) (hv : Valid ds) (hp : ∀ d ∈ ds, 1 ≤ d) (hk : k + 1 < ds.length)
    (hf : ds.length < f) :
    (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds))).getD (k + 1) 0 ≤
      (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds))).getD k 0 := by
  rw [strides_eq ds f hv hf, ints_enc]
  clear hf hv
  induction ds generalizing k with
  | nil => simp at hk
  | cons d ds ih =>
    cases k with
    | zero =>
      cases ds with
      | nil => simp at hk
      | cons e es =>
        have h1 := hp e (by simp)
        have h2 := prod_bounds (ds := es) fun x hx => by have := hp x (by simp [hx]); omega
        have h3 := Int.mul_le_mul_of_nonneg_right (a := 1) (b := e) h1 h2.1
        simpa [suffixes, prod] using h3
    | succ k => simpa [suffixes] using ih k (fun x hx => hp x (by simp [hx])) (by simpa using hk)

/-- Every legal multi-index lands inside a buffer of exactly the shape's element count. -/
theorem strides_in_buffer (ds is : List Int) (f : Nat) (hv : Valid ds) (hi : InBounds is ds)
    (hf : ds.length + 1 < f) :
    0 ≤ dot is (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds))) ∧
      dot is (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds))) <
        aUnboxInt (ml_shape_shape_numel f (enc ds)) := by
  rw [strides_eq ds f hv (by omega), ints_enc, numel_eq ds f hv hf]
  exact dot_bounds is ds hi

/-- Two legal multi-indices never alias. -/
theorem strides_injective (ds is js : List Int) (f : Nat) (hv : Valid ds) (hi : InBounds is ds) (hj : InBounds js ds)
    (hf : ds.length < f)
    (h : dot is (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds))) =
      dot js (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds)))) :
    is = js := by
  rw [strides_eq ds f hv hf, ints_enc] at h
  clear hf hv
  induction ds generalizing is js with
  | nil => cases is <;> cases js <;> simp_all [InBounds]
  | cons d ds ih =>
    cases is with
    | nil => simp [InBounds] at hi
    | cons i is =>
      cases js with
      | nil => simp [InBounds] at hj
      | cons j js =>
        have b1 := dot_bounds is ds hi.2
        have b2 := dot_bounds js ds hj.2
        simp only [suffixes, dot] at h
        generalize prod ds = P at *
        have hij : i = j := by
          rcases Int.lt_trichotomy i j with g | g | g
          · have := Int.mul_le_mul_of_nonneg_right (a := i + 1) (b := j) (c := P) (by omega) (by omega)
            rw [Int.add_mul] at this; omega
          · exact g
          · have := Int.mul_le_mul_of_nonneg_right (a := j + 1) (b := i) (c := P) (by omega) (by omega)
            rw [Int.add_mul] at this; omega
        subst hij
        rw [ih is js hi.2 hj.2 (by omega)]

/-! ## Contiguity -/

/-- The strides computed for a shape are always recognized as contiguous. -/
theorem contiguous_accepts_strides (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length < f) :
    ml_shape_shape_is_contiguous_p f (enc ds) (ml_shape_shape_contiguous_strides f (enc ds)) = aTrue := by
  rw [strides_eq ds f hv hf]
  by_cases hz : (0 : Int) ∈ ds
  · rcases contig_scan ds (suffixes ds) f hf (suffixes_length ds).symm with h | h | h
    · exact h.2
    · exact absurd hz h.1
    · exact absurd hz h.1
  · have hp : ∀ d ∈ ds, 1 ≤ d := fun d hd => by
      have := hv.1 d hd
      have : d ≠ 0 := fun e => hz (e ▸ hd)
      omega
    rw [contig_eq ds _ f hp hf (suffixes_length ds).symm, ite_eq_left (layout_suffixes ds)]

/-- Contiguity of a nonempty shape means: each stride of an extent above one is the row-major stride. -/
theorem contiguous_iff_layout (ds ss : List Int) (f : Nat) (hp : ∀ d ∈ ds, 1 ≤ d) (hl : ds.length = ss.length)
    (hf : ds.length < f) :
    ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = aTrue ↔ Layout ds ss := by
  rw [contig_eq ds ss f hp hf hl]; split <;> simp_all

/-- A view accepted as contiguous addresses every element exactly like the row-major strides. -/
theorem contiguous_addresses (ds ss is : List Int) (f : Nat) (hv : Valid ds) (hi : InBounds is ds)
    (hl : ds.length = ss.length) (hf : ds.length < f)
    (h : ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = aTrue) :
    dot is ss = dot is (aPairListToInts (ml_shape_shape_contiguous_strides f (enc ds))) := by
  have hp : ∀ d ∈ ds, 1 ≤ d := by
    clear h hl hf hv
    induction ds generalizing is with
    | nil => simp
    | cons d ds ih =>
      cases is with
      | nil => simp [InBounds] at hi
      | cons i is =>
        intro x hx
        rcases List.mem_cons.1 hx with e | e
        · have := hi.1; omega
        · exact ih is hi.2 x e
  rw [strides_eq ds f hv hf, ints_enc]
  exact layout_dot ds ss is ((contiguous_iff_layout ds ss f hp hl hf).1 h) hi

/-- A stride list of the wrong rank is never contiguous. -/
theorem contiguous_needs_rank (ds ss : List Int) (f : Nat) (hl : ds.length ≠ ss.length) :
    ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) = AVal.nil := contig_rank ds ss f hl

/-! ## Broadcasting -/

/-- Broadcasting is symmetric on all machine-integer shapes, error messages included. -/
theorem broadcast_comm (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b) (hf : a.length + b.length + 3 < f) :
    ml_shape_shape_broadcast f (enc a) (enc b) = ml_shape_shape_broadcast f (enc b) (enc a) := by
  rw [broadcast_eq a b f ha hb hf, broadcast_eq b a f hb ha (by omega), zipR_comm]
  by_cases h1 : Valid a <;> by_cases h2 : Valid b <;> simp [h1, h2]

/-- Broadcasting a valid shape with itself changes nothing. -/
theorem broadcast_self (a : List Int) (f : Nat) (hv : Valid a) (hf : a.length + a.length + 3 < f) :
    ml_shape_shape_broadcast f (enc a) (enc a) = okList a := by
  rw [broadcast_eq a a f (valid_ints hv) (valid_ints hv) hf]; simp [hv, zipR_self]

/-- A scalar broadcasts to any valid shape. -/
theorem broadcast_scalar (a : List Int) (f : Nat) (hv : Valid a) (hf : a.length + 3 < f) :
    ml_shape_shape_broadcast f (enc a) (enc []) = okList a := by
  have h : Valid [] := by decide
  rw [broadcast_eq a [] f (valid_ints hv) (by simp [Ints]) (by simpa using hf)]; simp [hv, h]

omit [AValModel] in
private theorem okList_inj {xs ys : List Int} (h : okList xs = okList ys) : xs = ys := by
  simp only [okList, AVal.pair.injEq] at h
  simpa using congrArg aPairListToInts h.2

private theorem broadcast_ok {a b r : List Int} {f : Nat} (ha : Ints a) (hb : Ints b)
    (hf : a.length + b.length + 3 < f) (h : ml_shape_shape_broadcast f (enc a) (enc b) = okList r) :
    Valid a ∧ Valid b ∧ zipR a.reverse b.reverse = some r.reverse ∧ Valid r := by
  rw [broadcast_eq a b f ha hb hf] at h
  split at h
  · next hv =>
    cases hz : zipR a.reverse b.reverse with
    | none => simp only [hz] at h; exact absurd h ok_ne_err
    | some t =>
      simp only [hz] at h
      split at h
      · next h2 =>
        have e := okList_inj h
        subst e
        exact ⟨hv.1, hv.2, by simp, h2⟩
      · exact absurd h ok_ne_err
  · exact absurd h ok_ne_err

/-- Broadcasting three shapes gives the same result in either grouping. -/
theorem broadcast_assoc (a b c ab r : List Int) (f : Nat) (ha : Ints a) (hb : Ints b) (hc : Ints c)
    (hf : a.length + b.length + c.length + 3 < f)
    (h1 : ml_shape_shape_broadcast f (enc a) (enc b) = okList ab)
    (h2 : ml_shape_shape_broadcast f (enc ab) (enc c) = okList r) :
    ml_shape_shape_broadcast f (enc a) (aCdr (ml_shape_shape_broadcast f (enc b) (enc c))) = okList r := by
  obtain ⟨va, vb, z1, vab⟩ := broadcast_ok ha hb (by omega) h1
  have l1 := (zipR_props _ _ _ z1).1
  simp only [List.length_reverse] at l1
  obtain ⟨-, vc, z2, vr⟩ := broadcast_ok (valid_ints vab) hc (by omega) h2
  have as := zipR_assoc a.reverse b.reverse c.reverse
  rw [z1] at as
  simp only [Option.bind_some, z2] at as
  cases z3 : zipR b.reverse c.reverse with
  | none => simp [z3] at as
  | some t =>
    simp only [z3, Option.bind_some] at as
    have p3 := zipR_props _ _ _ z3
    have p4 := zipR_props _ _ _ as.symm
    have nt : ∀ d ∈ t, 0 ≤ d := fun d hd => by
      rcases p3.2.1 d hd with h | h
      · exact vb.1 d (by simpa using h)
      · exact vc.1 d (by simpa using h)
    have vt : Valid t.reverse := by
      rw [valid_reverse]
      have g1 := p4.2.2 (fun d hd => va.1 d (by simpa using hd)) nt
      have g2 := vr.2
      rw [posProd_reverse] at g1
      exact ⟨nt, by omega⟩
    have e1 : ml_shape_shape_broadcast f (enc b) (enc c) = okList t.reverse := by
      rw [broadcast_eq b c f hb hc (by omega)]; simp [vb, vc, z3, vt]
    have l3 := p3.1
    simp only [List.length_reverse] at l3
    rw [e1]
    show ml_shape_shape_broadcast f (enc a) (enc t.reverse) = okList r
    rw [broadcast_eq a t.reverse f ha (valid_ints vt) (by simp; omega)]
    simp [va, vt, ← as, vr]

/-- A successful broadcast has the larger rank and is itself a valid shape. -/
theorem broadcast_rank_valid (a b r : List Int) (f : Nat) (ha : Ints a) (hb : Ints b)
    (hf : a.length + b.length + 3 < f) (h : ml_shape_shape_broadcast f (enc a) (enc b) = okList r) :
    r.length = max a.length b.length ∧ Valid r := by
  obtain ⟨-, -, z, v⟩ := broadcast_ok ha hb hf h
  have p := (zipR_props _ _ _ z).1
  exact ⟨by simpa using p, v⟩

omit [AValModel] in
private theorem zipR_get {xs ys r : List Int} (h : zipR xs ys = some r) (i : Nat) :
    hop (xs.getD i 1) (ys.getD i 1) = some (r.getD i 1) := by
  induction xs generalizing ys r i with
  | nil =>
    simp only [zipR, Option.some.injEq] at h; subst h
    simp only [List.getD_nil, hop]
    split
    · next e => exact congrArg some e
    · rfl
  | cons x xs ih =>
    cases ys with
    | nil =>
      simp only [zipR, Option.some.injEq] at h; subst h
      simp only [List.getD_nil, hop, ite_true]
      split <;> rfl
    | cons y ys =>
      cases h1 : hop x y with
      | none => simp [zipR, h1] at h
      | some k =>
        cases h2 : zipR xs ys with
        | none => simp [zipR, h1, h2] at h
        | some t =>
          simp only [zipR, h1, h2, Option.bind_some, Option.map_some, Option.some.injEq] at h
          subst h
          cases i with
          | zero => simpa using h1
          | succ i => simpa using ih h2 i

/-- Counting axes from the right and padding with ones, each output dimension follows the broadcast rule. -/
theorem broadcast_dims (a b r : List Int) (i f : Nat) (ha : Ints a) (hb : Ints b) (hf : a.length + b.length + 3 < f)
    (h : ml_shape_shape_broadcast f (enc a) (enc b) = okList r) :
    (a.reverse.getD i 1 = b.reverse.getD i 1 ∨ a.reverse.getD i 1 = 1 ∨ b.reverse.getD i 1 = 1) ∧
      r.reverse.getD i 1 = if a.reverse.getD i 1 = 1 then b.reverse.getD i 1 else a.reverse.getD i 1 := by
  obtain ⟨-, -, z, -⟩ := broadcast_ok ha hb hf h
  have g := zipR_get z i
  generalize a.reverse.getD i 1 = x at *
  generalize b.reverse.getD i 1 = y at *
  generalize r.reverse.getD i 1 = q at *
  unfold hop at g
  split at g
  · next e => simp only [Option.some.injEq] at g; subst e; subst g; simp
  · split at g
    · next e => simp only [Option.some.injEq] at g; simp [e, g]
    · split at g
      · next e1 e2 => simp only [Option.some.injEq] at g; simp [e2, g]
      · simp at g

/-- One incompatible aligned pair of dimensions rejects the broadcast. -/
theorem broadcast_incompatible (a b : List Int) (i f : Nat) (ha : Valid a) (hb : Valid b)
    (hf : a.length + b.length + 3 < f) (h1 : a.reverse.getD i 1 ≠ b.reverse.getD i 1) (h2 : a.reverse.getD i 1 ≠ 1)
    (h3 : b.reverse.getD i 1 ≠ 1) :
    ml_shape_shape_broadcast f (enc a) (enc b) = errMsg msgIncompatible := by
  rw [broadcast_eq a b f (valid_ints ha) (valid_ints hb) hf]
  cases hz : zipR a.reverse b.reverse with
  | none => simp [ha, hb]
  | some r =>
    have g := zipR_get hz i
    simp only [hop, h1, h2, h3, ite_false] at g
    simp at g

/-! ## Broadcast views -/

/-- Expanded strides send every legal target index to a legal source index at the same address. -/
theorem broadcast_strides_address (ss us ts r is : List Int) (f : Nat) (h1 : Ints ss) (h3 : Ints ts)
    (hf : ss.length + us.length + ts.length + 3 < f)
    (h : ml_shape_shape_broadcast_strides f (enc ss) (enc us) (enc ts) = okList r) (hi : InBounds is ts) :
    r.length = ts.length ∧ InBounds (project ss is) ss ∧ dot is r = dot (project ss is) us := by
  rw [bstrides_eq ss us ts f h1 h3 hf] at h
  cases hs : strideRes ss us ts with
  | inl q =>
    simp only [hs] at h
    exact strideRes_dot ss us ts r is (okList_inj h ▸ hs) hi
  | inr m => simp only [hs] at h; exact absurd h ok_ne_err

/-- Expanding a dense tensor never reads outside its original buffer. -/
theorem expand_stays_in_buffer (ss ts r is : List Int) (f : Nat) (hv : Valid ss) (h3 : Ints ts)
    (hf : ss.length + ss.length + ts.length + 4 < f)
    (h : ml_shape_shape_expand f (enc ss) (ml_shape_shape_contiguous_strides f (enc ss)) (enc ts) =
      okInfo [enc ts, enc r]) (hi : InBounds is ts) :
    0 ≤ dot is r ∧ dot is r < aUnboxInt (ml_shape_shape_numel f (enc ss)) := by
  have l := suffixes_length ss
  rw [strides_eq ss f hv (by omega), expand_eq ss (suffixes ss) ts f (valid_ints hv) h3 (by omega)] at h
  rw [numel_eq ss f hv (by omega)]
  split at h
  · cases hs : strideRes ss (suffixes ss) ts with
    | inl q =>
      simp only [hs, okInfo, fields, AVal.pair.injEq, and_true, true_and] at h
      have e : q = r := by simpa using congrArg aPairListToInts h
      obtain ⟨-, a, b⟩ := strideRes_dot ss (suffixes ss) ts r is (e ▸ hs) hi
      rw [b]; exact dot_bounds _ ss a
    | inr m => simp [hs, okInfo, errMsg] at h
  · simp [okInfo, errMsg] at h

/-! ## Matrix products and reductions -/

/-- A valid matrix pair with equal inner dimensions gives the outer dimensions and loop extents. -/
theorem matmul_matrix (m k n : Int) (f : Nat) (h1 : Valid [m, k]) (h2 : Valid [k, n]) (h3 : Valid [m, n])
    (hf : 10 < f) :
    ml_shape_shape_matmul f (enc [m, k]) (enc [k, n]) =
      okInfo [enc [m, n], enc [], AVal.int m, AVal.int k, AVal.int n] := by
  have h0 : Valid [] := by decide
  rw [matmul_eq _ _ f (valid_ints h1) (valid_ints h2) (by simpa using hf) (by simp)]
  simp [h1, h2, h3, h0, bcast]

/-- Mismatched inner dimensions are rejected at every rank. -/
theorem matmul_inner_mismatch (a b : List Int) (f : Nat) (ha : Valid a) (hb : Valid b) (h1 : 2 ≤ a.length)
    (h2 : 2 ≤ b.length) (hf : a.length + b.length + 6 < f) (hg : a.length + b.length < 1000000000)
    (h : a.getD (a.length - 1) 0 ≠ b.getD (b.length - 2) 0) :
    ml_shape_shape_matmul f (enc a) (enc b) = errMsg msgMatmulInner := by
  rw [matmul_eq a b f (valid_ints ha) (valid_ints hb) hf hg]
  simp only [ha, hb, h, show ¬ a.length < 2 by omega, show ¬ b.length < 2 by omega, or_self, and_self,
    not_true_eq_false,
    ne_eq, not_false_eq_true, ite_true, ite_false]

/-- An axis reduction reports loop extents that cover each input element exactly once. -/
theorem reduce_covers_input (sh : List Int) (ax : Int) (keep : Bool) (k f : Nat) (hv : Valid sh) (hk : k < sh.length)
    (ha : ax = k ∨ ax = (k : Int) - sh.length) (hn : sh.length < 1000000000) (hf : sh.length + 3 < f) :
    ml_shape_shape_reduce f (enc sh) (AVal.int ax) (aBool keep) =
        okInfo [enc (if keep then sh.set k 1 else sh.eraseIdx k), AVal.int k, AVal.int (prod (sh.take k)),
          AVal.int (sh.getD k 0), AVal.int (prod (sh.drop (k + 1)))] ∧
      prod (sh.take k) * sh.getD k 0 * prod (sh.drop (k + 1)) = aUnboxInt (ml_shape_shape_numel f (enc sh)) := by
  refine ⟨reduce_eq sh ax keep k f hv hk ha hn hf, ?_⟩
  rw [numel_eq sh f hv (by omega)]; exact prod_split sh k hk

/-- The reduced shape has the outer times inner element count, whether or not the axis is kept. -/
theorem reduce_output_numel (sh : List Int) (ax : Int) (keep : Bool) (k f : Nat) (hv : Valid sh) (hk : k < sh.length)
    (ha : ax = k ∨ ax = (k : Int) - sh.length) (hn : sh.length < 1000000000) (hf : sh.length + 3 < f) :
    prod (aPairListToInts (aCar (aCdr (ml_shape_shape_reduce f (enc sh) (AVal.int ax) (aBool keep))))) =
      prod (sh.take k) * prod (sh.drop (k + 1)) := by
  rw [reduce_eq sh ax keep k f hv hk ha hn hf]
  cases keep
  · simpa [okInfo, fields] using prod_erase sh k
  · simpa [okInfo, fields] using prod_set sh k 1 hk

/-! ## Transpose and slice views -/

/-- Transposing swaps the two axes in both the shape and the strides, for negative axes too. -/
theorem transpose_exact (sh st : List Int) (x y : Int) (i j f : Nat) (h1 : Ints sh) (h2 : Ints st)
    (hl : sh.length = st.length) (hi : i < sh.length) (hj : j < sh.length) (hx : x = i ∨ x = (i : Int) - sh.length)
    (hy : y = j ∨ y = (j : Int) - sh.length) (hn : sh.length < 1000000000) (hf : sh.length + 3 < f) :
    ml_shape_shape_transpose f (enc sh) (enc st) (AVal.int x) (AVal.int y) =
      okInfo [enc (swapAt sh i j), enc (swapAt st i j)] :=
  transpose_eq sh st x y i j f h1 h2 hl hi hj hx hy hn hf

/-- Transposing keeps the element count. -/
theorem transpose_numel (sh st ns nt : List Int) (i j f : Nat) (hv : Valid sh) (h2 : Ints st)
    (hl : sh.length = st.length) (hi : i < sh.length) (hj : j < sh.length) (hn : sh.length < 1000000000)
    (hf : sh.length + 3 < f)
    (h : ml_shape_shape_transpose f (enc sh) (enc st) (AVal.int i) (AVal.int j) = okInfo [enc ns, enc nt]) :
    prod ns = aUnboxInt (ml_shape_shape_numel f (enc sh)) := by
  rw [transpose_eq sh st i j i j f (valid_ints hv) h2 hl hi hj (Or.inl rfl) (Or.inl rfl) hn hf] at h
  simp only [okInfo, fields, AVal.pair.injEq, and_true, true_and] at h
  have e : swapAt sh i j = ns := by simpa using congrArg aPairListToInts h.1
  rw [numel_eq sh f hv (by omega), ← e]
  exact prod_perm (swapAt_perm sh i j hi hj)

/-- Transposing the same axes twice restores the original view. -/
theorem transpose_involutive (sh st ns nt : List Int) (i j f : Nat) (h1 : Ints sh) (h2 : Ints st)
    (hl : sh.length = st.length) (hi : i < sh.length) (hj : j < sh.length) (hn : sh.length < 1000000000)
    (hf : sh.length + 3 < f)
    (h : ml_shape_shape_transpose f (enc sh) (enc st) (AVal.int i) (AVal.int j) = okInfo [enc ns, enc nt]) :
    ml_shape_shape_transpose f (enc ns) (enc nt) (AVal.int i) (AVal.int j) = okInfo [enc sh, enc st] := by
  rw [transpose_eq sh st i j i j f h1 h2 hl hi hj (Or.inl rfl) (Or.inl rfl) hn hf] at h
  simp only [okInfo, fields, AVal.pair.injEq, and_true, true_and] at h
  have e1 : swapAt sh i j = ns := by simpa using congrArg aPairListToInts h.1
  have e2 : swapAt st i j = nt := by simpa using congrArg aPairListToInts h.2
  have p : ∀ {xs : List Int}, Ints xs → Ints (swapAt xs i j) := fun hx =>
    set_ints (set_ints hx (ints_getD hx j) i) (ints_getD hx i) j
  have l1 : ns.length = sh.length := by rw [← e1]; simp [swapAt]
  have l2 : nt.length = st.length := by rw [← e2]; simp [swapAt]
  rw [transpose_eq ns nt i j i j f (e1 ▸ p h1) (e2 ▸ p h2) (by omega) (by omega) (by omega) (Or.inl rfl) (Or.inl rfl)
    (by omega) (by omega), ← e1, ← e2, swapAt_swapAt sh i j hi hj, swapAt_swapAt st i j (by omega) (by omega)]

/-- A legal slice shortens one axis, keeps the strides, and advances the offset by whole strides. -/
theorem slice_exact (sh st : List Int) (off ax s e : Int) (k f : Nat) (h1 : Ints sh) (h2 : Ints st) (h3 : Fix off)
    (h4 : Fix s) (h5 : Fix e) (hl : sh.length = st.length) (hk : k < sh.length)
    (ha : ax = k ∨ ax = (k : Int) - sh.length) (hn : sh.length < 1000000000) (hf : sh.length + 2 < f) (b1 : 0 ≤ s)
    (b2 : s ≤ e) (b3 : e ≤ sh.getD k 0) (b4 : 0 ≤ off) (b5 : 0 ≤ st.getD k 0)
    (b6 : off + s * st.getD k 0 ≤ 1152921504606846975) :
    ml_shape_shape_slice f (enc sh) (enc st) (AVal.int off) (AVal.int ax) (AVal.int s) (AVal.int e) =
      okInfo [enc (sh.set k (e - s)), enc st, AVal.int (off + s * st.getD k 0)] := by
  rw [slice_eq sh st off ax s e k f h1 h2 h3 h4 h5 hl hk ha hn hf]
  rw [ite_eq_right (by omega), ite_eq_right (by omega), ite_eq_right (by omega)]

/-- A start or end outside the dimension, or in the wrong order, is rejected. -/
theorem slice_rejects_bounds (sh st : List Int) (off ax s e : Int) (k f : Nat) (h1 : Ints sh) (h2 : Ints st)
    (h3 : Fix off) (h4 : Fix s) (h5 : Fix e) (hl : sh.length = st.length) (hk : k < sh.length)
    (ha : ax = k ∨ ax = (k : Int) - sh.length) (hn : sh.length < 1000000000) (hf : sh.length + 2 < f)
    (hb : s < 0 ∨ e < s ∨ sh.getD k 0 < e) :
    ml_shape_shape_slice f (enc sh) (enc st) (AVal.int off) (AVal.int ax) (AVal.int s) (AVal.int e) =
      errMsg msgSliceBounds := by
  rw [slice_eq sh st off ax s e k f h1 h2 h3 h4 h5 hl hk ha hn hf, ite_eq_left (by omega)]

private theorem slice_ok {sh st ns nt : List Int} {off s e o : Int} {k f : Nat} (h1 : Ints sh) (h2 : Ints st)
    (h3 : Fix off) (h4 : Fix s) (h5 : Fix e) (hl : sh.length = st.length) (hk : k < sh.length)
    (hn : sh.length < 1000000000) (hf : sh.length + 2 < f)
    (h : ml_shape_shape_slice f (enc sh) (enc st) (AVal.int off) (AVal.int k) (AVal.int s) (AVal.int e) =
      okInfo [enc ns, enc nt, AVal.int o]) :
    0 ≤ s ∧ s ≤ e ∧ e ≤ sh.getD k 0 ∧ ns = sh.set k (e - s) ∧ nt = st ∧ o = off + s * st.getD k 0 := by
  rw [slice_eq sh st off k s e k f h1 h2 h3 h4 h5 hl hk (Or.inl rfl) hn hf] at h
  split at h
  · simp [errMsg, okInfo] at h
  · split at h
    · simp [errMsg, okInfo] at h
    · split at h
      · simp [errMsg, okInfo] at h
      · simp only [okInfo, fields, AVal.pair.injEq, and_true, true_and, AVal.int.injEq] at h
        have e1 : sh.set k (e - s) = ns := by simpa using congrArg aPairListToInts h.1
        have e2 : st = nt := by simpa using congrArg aPairListToInts h.2.1
        exact ⟨by omega, by omega, by omega, e1.symm, e2.symm, h.2.2.symm⟩

/-- Every legal index of an accepted slice reads a legal element of the parent view, at the same address. -/
theorem slice_address (sh st ns nt is : List Int) (off s e o : Int) (k f : Nat) (h1 : Ints sh) (h2 : Ints st)
    (h3 : Fix off) (h4 : Fix s) (h5 : Fix e) (hl : sh.length = st.length) (hk : k < sh.length)
    (hn : sh.length < 1000000000) (hf : sh.length + 2 < f)
    (h : ml_shape_shape_slice f (enc sh) (enc st) (AVal.int off) (AVal.int k) (AVal.int s) (AVal.int e) =
      okInfo [enc ns, enc nt, AVal.int o]) (hi : InBounds is ns) :
    InBounds (is.set k (is.getD k 0 + s)) sh ∧ o + dot is nt = off + dot (is.set k (is.getD k 0 + s)) st := by
  obtain ⟨a1, a2, a3, a4, a5, a6⟩ := slice_ok h1 h2 h3 h4 h5 hl hk hn hf h
  subst a4; subst a5; subst a6
  have l := inb_length hi
  simp only [List.length_set] at l
  refine ⟨inb_shift is sh k s e hk a1 a3 hi, ?_⟩
  rw [dot_set is nt k s (by omega) (by omega)]; omega

/-- Slicing scales the element count by the new extent of the axis. -/
theorem slice_numel (sh st ns nt : List Int) (off s e o : Int) (k f : Nat) (hv : Valid sh) (h2 : Ints st)
    (h3 : Fix off) (h4 : Fix s) (h5 : Fix e) (hl : sh.length = st.length) (hk : k < sh.length)
    (hn : sh.length < 1000000000) (hf : sh.length + 2 < f)
    (h : ml_shape_shape_slice f (enc sh) (enc st) (AVal.int off) (AVal.int k) (AVal.int s) (AVal.int e) =
      okInfo [enc ns, enc nt, AVal.int o]) :
    prod ns * sh.getD k 0 = aUnboxInt (ml_shape_shape_numel f (enc sh)) * (e - s) := by
  obtain ⟨-, -, -, a4, -, -⟩ := slice_ok (valid_ints hv) h2 h3 h4 h5 hl hk hn hf h
  rw [numel_eq sh f hv (by omega), a4, prod_set sh k _ hk]
  simp only [aUnboxInt]
  rw [← prod_split sh k hk]
  simp only [Int.mul_comm, Int.mul_left_comm, Int.mul_assoc]

/-! ## Reshape -/

/-- An accepted reshape, inferred dimension included, keeps the element count and returns a valid shape. -/
theorem reshape_preserves_numel (sh ds r : List Int) (f : Nat) (h1 : Ints sh) (h2 : Ints ds)
    (hf : sh.length + ds.length + 3 < f) (h : ml_shape_shape_reshape f (enc sh) (enc ds) = okList r) :
    Valid r ∧ prod r = aUnboxInt (ml_shape_shape_numel f (enc sh)) := by
  rcases reshape_cases sh ds f h1 h2 hf with ⟨a, b, c, d⟩ | ⟨a, b, c, d⟩ | ⟨q, a, b, c, d, e⟩ | ⟨a, m, d⟩
  · rw [d] at h
    rw [← okList_inj h, numel_eq sh f a (by omega)]; exact ⟨b, c⟩
  · rw [d] at h; exact absurd h ok_ne_err
  · rw [e] at h
    rw [← okList_inj h, numel_eq sh f a (by omega)]; exact ⟨c, d⟩
  · rw [d] at h; exact absurd h ok_ne_err

/-- Every valid explicit target with the right element count is accepted unchanged. -/
theorem reshape_accepts_equal_numel (sh ds : List Int) (f : Nat) (h1 : Valid sh) (h2 : Valid ds)
    (hf : sh.length + ds.length + 3 < f) (h : prod ds = prod sh) :
    ml_shape_shape_reshape f (enc sh) (enc ds) = okList ds := by
  rcases reshape_cases sh ds f (valid_ints h1) (valid_ints h2) hf with
    ⟨-, -, -, d⟩ | ⟨-, -, c, -⟩ | ⟨q, -, b, -, -, -⟩ | ⟨a, -⟩
  · exact d
  · exact absurd h c
  · have := h2.1 _ b; omega
  · exact absurd ⟨h1, h2⟩ a

/-- Every valid explicit target with a different element count is rejected as a mismatch. -/
theorem reshape_rejects_mismatch (sh ds : List Int) (f : Nat) (h1 : Valid sh) (h2 : Valid ds)
    (hf : sh.length + ds.length + 3 < f) (h : prod ds ≠ prod sh) :
    ml_shape_shape_reshape f (enc sh) (enc ds) = errMsg msgReshapeCount := by
  rcases reshape_cases sh ds f (valid_ints h1) (valid_ints h2) hf with
    ⟨-, -, c, -⟩ | ⟨-, -, -, d⟩ | ⟨q, -, b, -, -, -⟩ | ⟨a, -⟩
  · exact absurd c h
  · exact d
  · have := h2.1 _ b; omega
  · exact absurd ⟨h1, h2⟩ a

/-- Reshaping back to the original shape always succeeds. -/
theorem reshape_round_trip (sh ds r : List Int) (f : Nat) (h1 : Valid sh) (h2 : Ints ds)
    (hf : sh.length + ds.length + r.length + 3 < f) (h : ml_shape_shape_reshape f (enc sh) (enc ds) = okList r) :
    ml_shape_shape_reshape f (enc r) (enc sh) = okList sh := by
  obtain ⟨a, b⟩ := reshape_preserves_numel sh ds r f (valid_ints h1) h2 (by omega) h
  rw [numel_eq sh f h1 (by omega)] at b
  exact reshape_accepts_equal_numel r sh f a h1 (by omega) b.symm

/-! ## Fast paths agree with the reference -/

/-- The fast element count equals the reference on every machine-integer shape, errors included. -/
theorem fast_numel_agrees (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 1 < f) :
    ml_shape_fast_fast_shape_numel f (enc ds) = ml_shape_shape_numel f (enc ds) := fast_numel_eq ds f hd hf

/-- The fast validity check equals the reference on every machine-integer shape. -/
theorem fast_valid_agrees (ds : List Int) (f : Nat) (hd : Ints ds) (hf : ds.length + 2 < f) :
    ml_shape_fast_fast_shape_valid_p f (enc ds) = ml_shape_shape_valid_p f (enc ds) := by
  rw [fast_valid_eq ds f hd hf, valid_eq ds f hd (by omega)]

/-- The fast strides equal the reference on every valid shape. Outside valid shapes the reference can raise an
    overflow on the outermost product, which the fast path never computes. -/
theorem fast_strides_agrees (ds : List Int) (f : Nat) (hv : Valid ds) (hf : ds.length < f) :
    ml_shape_fast_fast_contiguous_strides f (enc ds) = ml_shape_shape_contiguous_strides f (enc ds) :=
  fast_strides_eq ds f hv hf

/-- The fast contiguity check equals the reference on every machine-integer shape and stride list. -/
theorem fast_contiguous_agrees (ds ss : List Int) (f : Nat) (hd : Ints ds) (hs : Ints ss) (hf : ds.length < f) :
    ml_shape_fast_fast_is_contiguous_p f (enc ds) (enc ss) = ml_shape_shape_is_contiguous_p f (enc ds) (enc ss) :=
  fast_contig_eq ds ss f hd hs hf

/-- The fast broadcast equals the reference on all machine-integer shapes, error messages included. -/
theorem fast_broadcast_agrees (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b) (hf : a.length + b.length + 5 < f)
    (hg : a.length + b.length < 1000000000) :
    ml_shape_fast_fast_shape_broadcast f (enc a) (enc b) = ml_shape_shape_broadcast f (enc a) (enc b) :=
  fast_broadcast_eq a b f ha hb hf hg

/-- The fast expand equals the reference on all machine-integer views, error messages included. -/
theorem fast_expand_agrees (ss us ts : List Int) (f : Nat) (h1 : Ints ss) (h2 : Ints us) (h3 : Ints ts)
    (hf : ss.length + us.length + ts.length + 6 < f) (hg : ss.length + us.length + ts.length < 1000000000) :
    ml_shape_fast_fast_shape_expand f (enc ss) (enc us) (enc ts) = ml_shape_shape_expand f (enc ss) (enc us) (enc ts) :=
  fast_expand_eq ss us ts f h1 h2 h3 hf hg

/-- The fast matmul check equals the reference on all machine-integer shapes, error messages included. -/
theorem fast_matmul_agrees (a b : List Int) (f : Nat) (ha : Ints a) (hb : Ints b) (hf : a.length + b.length + 8 < f)
    (hg : a.length + b.length < 1000000000) :
    ml_shape_fast_fast_shape_matmul f (enc a) (enc b) = ml_shape_shape_matmul f (enc a) (enc b) :=
  fast_matmul_eq a b f ha hb hf hg

/-- When the fast product of an explicit target matches the element count, the reference reshape accepts it
    unchanged. -/
theorem fast_reshape_agrees (sh ds : List Int) (f : Nat) (hv : Valid sh) (hd : Ints ds)
    (hf : sh.length + ds.length + 3 < f)
    (h : ml_shape_fast_fast_reshape_prod f (enc ds) (AVal.int 1) = ml_shape_shape_numel f (enc sh)) :
    ml_shape_shape_reshape f (enc sh) (enc ds) = okList ds := by
  rw [numel_eq sh f hv (by omega)] at h
  rcases rprod_cases ds 1 f hd (by omega) (by omega) (by omega) with ⟨a, b, -, e⟩ | e
  · rw [e, Int.one_mul] at h
    rw [Int.one_mul] at b
    refine reshape_accepts_equal_numel sh ds f hv ⟨fun d hd => by have := a d hd; omega, ?_⟩ hf (by simpa using h)
    rw [pos_valid a]; exact b
  · rw [e] at h
    have := (prod_bounds hv.1).1
    have h' : -1 = prod sh := by simpa using h
    omega

/-- For ranks 2 to 4 the fast axis swap gives the shape and strides of the reference transpose. -/
theorem fast_swap_agrees (sh st : List Int) (i j f : Nat) (h1 : Ints sh) (h2 : Ints st) (hl : sh.length = st.length)
    (r2 : 2 ≤ sh.length) (r4 : sh.length ≤ 4) (hi : i < sh.length) (hj : j < sh.length) (hf : sh.length + 3 < f) :
    ml_shape_shape_transpose f (enc sh) (enc st) (AVal.int i) (AVal.int j) =
      okInfo [ml_shape_fast_fast_swap_axes f (enc sh) (AVal.int sh.length) (AVal.int i) (AVal.int j),
        ml_shape_fast_fast_swap_axes f (enc st) (AVal.int st.length) (AVal.int i) (AVal.int j)] := by
  rw [transpose_eq sh st i j i j f h1 h2 hl hi hj (Or.inl rfl) (Or.inl rfl) (by omega) hf,
    fast_swap_eq sh i j f h1 r2 r4 hi hj (by omega),
      fast_swap_eq st i j f h2 (by omega) (by omega) (by omega) (by omega)
    (by omega)]

end ShapeProofs
