-- @alien-proof: pinned-model
-- @alien-pins: bench/verify/ml_mobile/MlMobileLayoutProofs.pins
/-
  MlMobileLayoutProofs.lean -- Wave 1 + Wave 2 + Wave 4 weight layout bijections, size formulas,
  static row-group thread partition proofs and 16 KiB-aligned no-copy span cover proof
  (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 4.3, 7.6, 10.1 and Appendix B14..B16, B18..B20).

  Self-contained Init-only Lean 4 (no imports, 0 sorry, 0 axiom, standard axioms only).
-/

namespace MlMobileLayoutProofs

/-- Layout 1/2 interleaved byte offset for logical coordinates `(r, b, i)` with row-pack factor `R`,
    chunk width `C` dividing block quant bytes `Bq`, and `nb` blocks per row (Section 4.3). -/
def interleaveIdx (R C Bq nb r b i : Nat) : Nat :=
  ((r / R) * nb + b) * (R * Bq) + (i / C) * (R * C) + (r % R) * C + (i % C)

/-- Closed-form inverse of `interleaveIdx` returning `(r, b, i)`. -/
def interleaveInv (R C Bq nb idx : Nat) : Nat × Nat × Nat :=
  let blockSlot := idx / (R * Bq)
  let inBlock := idx % (R * Bq)
  let rg := blockSlot / nb
  let b := blockSlot % nb
  let chunk := inBlock / (R * C)
  let inChunk := inBlock % (R * C)
  let lane := inChunk / C
  let j := inChunk % C
  (rg * R + lane, b, chunk * C + j)

/-- Padded row count `ceil(rows / R) * R`. -/
def paddedRows (rows R : Nat) : Nat :=
  ((rows + R - 1) / R) * R

private theorem in_block_lt (R C Bq r i : Nat)
    (hR : 0 < R) (hC : 0 < C) (hdiv : Bq % C = 0) (hi : i < Bq) :
    (i / C) * (R * C) + (r % R) * C + (i % C) < R * Bq := by
  have hq : i / C < Bq / C := by
    have hb : Bq = (Bq / C) * C := by
      have := Nat.div_add_mod Bq C
      rw [hdiv, Nat.add_zero, Nat.mul_comm] at this
      exact this.symm
    have hi2 : i < (Bq / C) * C := by rw [<- hb]; exact hi
    exact Nat.div_lt_of_lt_mul (by rw [Nat.mul_comm]; exact hi2)
  have hrl : r % R < R := Nat.mod_lt r hR
  have him : i % C < C := Nat.mod_lt i hC
  have h1 : (r % R) * C + (i % C) < R * C := by
    have : (r % R + 1) * C <= R * C := Nat.mul_le_mul_right C (Nat.succ_le_of_lt hrl)
    rw [Nat.add_mul, Nat.one_mul] at this
    omega
  have h2 : (i / C + 1) * (R * C) <= (Bq / C) * (R * C) :=
    Nat.mul_le_mul_right (R * C) (Nat.succ_le_of_lt hq)
  have h3 : (Bq / C) * (R * C) = R * Bq := by
    have hb : C * (Bq / C) = Bq := by
      have := Nat.div_add_mod Bq C
      rw [hdiv, Nat.add_zero] at this
      exact this
    calc
      (Bq / C) * (R * C) = R * (C * (Bq / C)) := by
        rw [Nat.mul_comm (Bq / C), Nat.mul_assoc, Nat.mul_comm C (Bq / C)]
      _ = R * Bq := by rw [hb]
  rw [Nat.add_mul, Nat.one_mul] at h2
  omega

/-- B16 [M] W1: The stated inverse recovers `(r, b, i)` on every valid coordinate `(r < rows, b < nb, i < Bq)`
    for `R in {4, 8}` and `C > 0` dividing `Bq`. -/
theorem interleave_inverse (R C Bq nb r b i : Nat)
    (hR : R = 4 \/ R = 8) (hC : 0 < C) (hdiv : Bq % C = 0)
    (hb : b < nb) (hi : i < Bq) :
    interleaveInv R C Bq nb (interleaveIdx R C Bq nb r b i) = (r, b, i) := by
  have hRpos : 0 < R := by omega
  have hBqPos : 0 < Bq := Nat.lt_of_le_of_lt (Nat.zero_le i) hi
  have hRBq : 0 < R * Bq := Nat.mul_pos hRpos hBqPos
  have hRC : 0 < R * C := Nat.mul_pos hRpos hC
  have hin : (i / C) * (R * C) + (r % R) * C + (i % C) < R * Bq :=
    in_block_lt R C Bq r i hRpos hC hdiv hi
  have hidx : interleaveIdx R C Bq nb r b i =
      ((r / R) * nb + b) * (R * Bq) + ((i / C) * (R * C) + (r % R) * C + (i % C)) := by
    simp only [interleaveIdx]; omega
  have hslot : interleaveIdx R C Bq nb r b i / (R * Bq) = (r / R) * nb + b := by
    rw [hidx, Nat.mul_comm ((r / R) * nb + b), Nat.mul_add_div hRBq, Nat.div_eq_of_lt hin, Nat.add_zero]
  have hrem : interleaveIdx R C Bq nb r b i % (R * Bq) =
      (i / C) * (R * C) + ((r % R) * C + (i % C)) := by
    rw [hidx, Nat.mul_comm ((r / R) * nb + b), Nat.mul_add_mod, Nat.mod_eq_of_lt hin]
    omega
  have hnbPos : 0 < nb := Nat.lt_of_le_of_lt (Nat.zero_le b) hb
  have hrg : ((r / R) * nb + b) / nb = r / R := by
    rw [Nat.mul_comm (r / R), Nat.mul_add_div hnbPos, Nat.div_eq_of_lt hb, Nat.add_zero]
  have hb' : ((r / R) * nb + b) % nb = b := by
    rw [Nat.mul_comm (r / R), Nat.mul_add_mod, Nat.mod_eq_of_lt hb]
  have hrl : r % R < R := Nat.mod_lt r hRpos
  have him : i % C < C := Nat.mod_lt i hC
  have hsub : (r % R) * C + (i % C) < R * C := by
    have : (r % R + 1) * C <= R * C := Nat.mul_le_mul_right C (Nat.succ_le_of_lt hrl)
    rw [Nat.add_mul, Nat.one_mul] at this
    omega
  have hch : ((i / C) * (R * C) + ((r % R) * C + (i % C))) / (R * C) = i / C := by
    rw [Nat.mul_comm (i / C), Nat.mul_add_div hRC, Nat.div_eq_of_lt hsub, Nat.add_zero]
  have hic : ((i / C) * (R * C) + ((r % R) * C + (i % C))) % (R * C) = (r % R) * C + (i % C) := by
    rw [Nat.mul_comm (i / C), Nat.mul_add_mod, Nat.mod_eq_of_lt hsub]
  have hlane : ((r % R) * C + (i % C)) / C = r % R := by
    rw [Nat.mul_comm (r % R), Nat.mul_add_div hC, Nat.div_eq_of_lt him, Nat.add_zero]
  have hj : ((r % R) * C + (i % C)) % C = i % C := by
    rw [Nat.mul_comm (r % R), Nat.mul_add_mod, Nat.mod_eq_of_lt him]
  have hrRec : (r / R) * R + r % R = r := by
    have := Nat.div_add_mod r R
    rw [Nat.mul_comm] at this
    exact this
  have hiRec : (i / C) * C + i % C = i := by
    have := Nat.div_add_mod i C
    rw [Nat.mul_comm] at this
    exact this
  simp only [interleaveInv, hslot, hrem, hrg, hb', hch, hic, hlane, hj, hrRec, hiRec]

/-- B14 [M] W1: The interleave map is injective on `[0, rows) x [0, nb) x [0, Bq)`. -/
theorem interleave_injective (R C Bq nb rows r1 b1 i1 r2 b2 i2 : Nat)
    (hR : R = 4 \/ R = 8) (hC : 0 < C) (hdiv : Bq % C = 0)
    (_hr1 : r1 < rows) (hb1 : b1 < nb) (hi1 : i1 < Bq)
    (_hr2 : r2 < rows) (hb2 : b2 < nb) (hi2 : i2 < Bq)
    (heq : interleaveIdx R C Bq nb r1 b1 i1 = interleaveIdx R C Bq nb r2 b2 i2) :
    r1 = r2 /\ b1 = b2 /\ i1 = i2 := by
  have h1 := interleave_inverse R C Bq nb r1 b1 i1 hR hC hdiv hb1 hi1
  have h2 := interleave_inverse R C Bq nb r2 b2 i2 hR hC hdiv hb2 hi2
  rw [heq] at h1
  have hpair : (r1, b1, i1) = (r2, b2, i2) := h1.symm.trans h2
  injection hpair with hr hbi
  injection hbi with hb hi
  exact ⟨hr, hb, hi⟩

/-- B15 [M] W1: Every interleaved offset lies strictly inside `[0, ceil(rows / R) * R * nb * Bq)`. -/
theorem interleave_extent (R C Bq nb rows r b i : Nat)
    (hR : R = 4 \/ R = 8) (hC : 0 < C) (hdiv : Bq % C = 0)
    (hr : r < rows) (hb : b < nb) (hi : i < Bq) :
    interleaveIdx R C Bq nb r b i < paddedRows rows R * nb * Bq := by
  have hRpos : 0 < R := by omega
  have hrg : r / R < (rows + R - 1) / R := by
    have hlt : r < ((rows + R - 1) / R) * R := by
      have hdivmod := Nat.div_add_mod (rows + R - 1) R
      have hmod : (rows + R - 1) % R < R := Nat.mod_lt _ hRpos
      rw [Nat.mul_comm] at hdivmod
      omega
    exact Nat.div_lt_of_lt_mul (by rw [Nat.mul_comm]; exact hlt)
  have hslot_lt : (r / R) * nb + b < ((rows + R - 1) / R) * nb := by
    have h1 : (r / R + 1) * nb <= ((rows + R - 1) / R) * nb :=
      Nat.mul_le_mul_right nb (Nat.succ_le_of_lt hrg)
    rw [Nat.add_mul, Nat.one_mul] at h1
    omega
  have hin : (i / C) * (R * C) + (r % R) * C + (i % C) < R * Bq :=
    in_block_lt R C Bq r i hRpos hC hdiv hi
  have hbound : ((r / R) * nb + b + 1) * (R * Bq) <= ((rows + R - 1) / R) * nb * (R * Bq) :=
    Nat.mul_le_mul_right (R * Bq) (Nat.succ_le_of_lt hslot_lt)
  have hpad : ((rows + R - 1) / R) * nb * (R * Bq) = paddedRows rows R * nb * Bq := by
    simp only [paddedRows]
    let g := (rows + R - 1) / R
    show g * nb * (R * Bq) = g * R * nb * Bq
    calc
      g * nb * (R * Bq) = g * nb * R * Bq := by rw [<- Nat.mul_assoc]
      _ = g * (nb * R) * Bq := by rw [Nat.mul_assoc g nb R]
      _ = g * (R * nb) * Bq := by rw [Nat.mul_comm nb R]
      _ = g * R * nb * Bq := by rw [<- Nat.mul_assoc g R nb]
  rw [Nat.add_mul, Nat.one_mul, hpad] at hbound
  simp only [interleaveIdx]
  omega

/-- GGUF tensor data types supported by AMPK v1 (Appendix A.3). -/
inductive DType where
  | f32 | f16 | q4_0 | q8_0 | q4_k | q6_k
  deriving DecidableEq

/-- Elements per quantization block (or 1 for unquantized elements). -/
def dtBlockElems : DType -> Nat
  | .f32 => 1
  | .f16 => 1
  | .q4_0 => 32
  | .q8_0 => 32
  | .q4_k => 256
  | .q6_k => 256

/-- GGUF bytes per block (Appendix A.3, Section 5.3). -/
def dtBlockBytes : DType -> Nat
  | .f32 => 4
  | .f16 => 2
  | .q4_0 => 18
  | .q8_0 => 34
  | .q4_k => 144
  | .q6_k => 210

/-- Quant-array bytes per block in split/interleaved layouts (Appendix A.4). -/
def dtQuantBytes : DType -> Nat
  | .f32 => 4
  | .f16 => 2
  | .q4_0 => 16
  | .q8_0 => 32
  | .q4_k => 128
  | .q6_k => 192

/-- Scale/header-array bytes per block in split/interleaved layouts (Appendix A.4). -/
def dtScaleBytes : DType -> Nat
  | .f32 => 0
  | .f16 => 0
  | .q4_0 => 2
  | .q8_0 => 2
  | .q4_k => 16
  | .q6_k => 18

/-- GGUF row-major byte size for `rows` rows of `cols` elements. -/
def ggufSize (dt : DType) (rows cols : Nat) : Nat :=
  rows * (cols / dtBlockElems dt) * dtBlockBytes dt

/-- Quant-array byte size for layout `lay` in `{0, 1, 2, 3}` (Appendix A.4). -/
def layoutQuantSize (dt : DType) (lay rows cols : Nat) : Nat :=
  let nb := cols / dtBlockElems dt
  match lay with
  | 0 => rows * nb * dtBlockBytes dt
  | 1 => paddedRows rows 4 * nb * dtQuantBytes dt
  | 2 => paddedRows rows 8 * nb * dtQuantBytes dt
  | _ => rows * nb * dtQuantBytes dt

/-- Scale/header-array byte size for layout `lay` in `{0, 1, 2, 3}` (Appendix A.4). -/
def layoutScaleSize (dt : DType) (lay rows cols : Nat) : Nat :=
  let nb := cols / dtBlockElems dt
  match lay with
  | 0 => 0
  | 1 => paddedRows rows 4 * nb * dtScaleBytes dt
  | 2 => paddedRows rows 8 * nb * dtScaleBytes dt
  | _ => rows * nb * dtScaleBytes dt

/-- Valid `(dt, layout)` combinations permitted by the AMPK v1 validator (Appendix A.4). -/
def validLayout (dt : DType) (lay : Nat) : Prop :=
  lay = 0 \/
  ((lay = 1 \/ lay = 2) /\ (dt = .q4_0 \/ dt = .q8_0)) \/
  (lay = 3 /\ (dt = .q4_k \/ dt = .q6_k))

private theorem paddedRows_bounds (rows R : Nat) (hR : 0 < R) :
    rows <= paddedRows rows R /\ paddedRows rows R < rows + R := by
  unfold paddedRows
  have hdm := Nat.div_add_mod (rows + R - 1) R
  have hmod := Nat.mod_lt (rows + R - 1) hR
  rw [Nat.mul_comm] at hdm
  omega

private theorem dt_split_sum (dt : DType) :
    dtQuantBytes dt + dtScaleBytes dt = dtBlockBytes dt := by
  cases dt <;> rfl

/-- B18 [M] W2: Layout size formula over the complete validator-accepted domain:
    (1) Unconditionally for all `rows, cols : Nat` (no span hypothesis): layouts 0 and 3 occupy
    exactly the GGUF byte size, and layouts 1 and 2 add whole padding rows (`rows <= paddedRows < rows + R`).
    (2) As a scoped implication for any validated span (`ampk_validate.c`: `spanSize <= 1 GiB = 2^30`
    and both arrays fit in the span), both array sizes and their sum stay strictly below `2^48`. -/
theorem layout_size_formula (dt : DType) (lay rows cols : Nat)
    (_hlay : validLayout dt lay) :
    (lay = 0 -> layoutQuantSize dt lay rows cols = ggufSize dt rows cols /\
                layoutScaleSize dt lay rows cols = 0) /\
    (lay = 3 -> layoutQuantSize dt lay rows cols + layoutScaleSize dt lay rows cols =
                ggufSize dt rows cols) /\
    (lay = 1 -> layoutQuantSize dt lay rows cols + layoutScaleSize dt lay rows cols =
                paddedRows rows 4 * (cols / dtBlockElems dt) * dtBlockBytes dt /\
                rows <= paddedRows rows 4 /\ paddedRows rows 4 < rows + 4) /\
    (lay = 2 -> layoutQuantSize dt lay rows cols + layoutScaleSize dt lay rows cols =
                paddedRows rows 8 * (cols / dtBlockElems dt) * dtBlockBytes dt /\
                rows <= paddedRows rows 8 /\ paddedRows rows 8 < rows + 8) /\
    (forall spanSize,
      spanSize <= 1073741824 ->
      layoutQuantSize dt lay rows cols <= spanSize ->
      layoutScaleSize dt lay rows cols <= spanSize ->
      layoutQuantSize dt lay rows cols < 2^48 /\
      layoutScaleSize dt lay rows cols < 2^48 /\
      layoutQuantSize dt lay rows cols + layoutScaleSize dt lay rows cols < 2^48) := by
  have hsplit : forall a : Nat, a * dtQuantBytes dt + a * dtScaleBytes dt = a * dtBlockBytes dt := by
    intro a
    rw [<- Nat.mul_add, dt_split_sum dt]
  have hpad4 := paddedRows_bounds rows 4 (by omega)
  have hpad8 := paddedRows_bounds rows 8 (by omega)
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro hl; subst hl; simp [layoutQuantSize, layoutScaleSize, ggufSize]
  · intro hl; subst hl
    simp only [layoutQuantSize, layoutScaleSize, ggufSize]
    exact hsplit (rows * (cols / dtBlockElems dt))
  · intro hl; subst hl
    refine ⟨?_, hpad4.1, hpad4.2⟩
    simp only [layoutQuantSize, layoutScaleSize]
    exact hsplit (paddedRows rows 4 * (cols / dtBlockElems dt))
  · intro hl; subst hl
    refine ⟨?_, hpad8.1, hpad8.2⟩
    simp only [layoutQuantSize, layoutScaleSize]
    exact hsplit (paddedRows rows 8 * (cols / dtBlockElems dt))
  · intro spanSize hspan hqfit hsfit
    omega

/-- Number of row groups of size `R` covering `rows` rows: `ceil(rows / R)`. -/
def numGroups (rows R : Nat) : Nat :=
  (rows + R - 1) / R

/-- Static thread-pool slice start matching `slice_for` in `ext/ml_mobile/ampk_pool.c`. -/
def sliceBegin (tid nt total : Nat) : Nat :=
  tid * (total / nt) + (if tid < total % nt then tid else total % nt)

/-- Static thread-pool slice end matching `slice_for` in `ext/ml_mobile/ampk_pool.c`. -/
def sliceEnd (tid nt total : Nat) : Nat :=
  sliceBegin tid nt total + (total / nt) + (if tid < total % nt then 1 else 0)

/-- Row `r` belongs to thread `tid` when its row group `r / R` lies in `[sliceBegin, sliceEnd)`. -/
def rowInThread (rows R nt tid r : Nat) : Prop :=
  let g := r / R
  sliceBegin tid nt (numGroups rows R) <= g /\ g < sliceEnd tid nt (numGroups rows R)

private theorem slice_adjacent (tid nt total : Nat) (_ht : tid + 1 < nt) :
    sliceEnd tid nt total = sliceBegin (tid + 1) nt total := by
  unfold sliceEnd sliceBegin
  have h1 : (tid + 1) * (total / nt) = tid * (total / nt) + (total / nt) := by
    rw [Nat.add_mul, Nat.one_mul]
  rw [h1]
  by_cases hlt : tid < total % nt
  · by_cases hlt2 : tid + 1 < total % nt
    · simp only [hlt, hlt2, ite_true]; omega
    · simp only [hlt, hlt2, ite_true, ite_false]; omega
  · have hlt2 : ¬ (tid + 1 < total % nt) := by omega
    simp only [hlt, hlt2, ite_false]; omega

private theorem slice_end_last (nt total : Nat) (hnt : 0 < nt) :
    sliceEnd (nt - 1) nt total = total := by
  unfold sliceEnd sliceBegin
  have hmod : total % nt < nt := Nat.mod_lt total hnt
  have hdm : nt * (total / nt) + total % nt = total := by
    have := Nat.div_add_mod total nt
    omega
  have hmul : (nt - 1) * (total / nt) + (total / nt) = nt * (total / nt) := by
    have h1 : ((nt - 1) + 1) * (total / nt) = (nt - 1) * (total / nt) + (total / nt) := by
      rw [Nat.add_mul, Nat.one_mul]
    have h2 : (nt - 1) + 1 = nt := by omega
    rw [h2] at h1
    exact h1.symm
  by_cases hlt : nt - 1 < total % nt
  · simp only [hlt, ite_true]
    omega
  · simp only [hlt, ite_false]
    omega

private theorem slice_mono (t1 t2 nt total : Nat) (hle : t1 <= t2) :
    sliceBegin t1 nt total <= sliceBegin t2 nt total := by
  unfold sliceBegin
  have hm := Nat.mul_le_mul_right (total / nt) hle
  split <;> split <;> omega

private theorem slice_end_le_begin (t1 t2 nt total : Nat) (hlt : t1 < t2) (ht2 : t2 < nt) :
    sliceEnd t1 nt total <= sliceBegin t2 nt total := by
  have hadj := slice_adjacent t1 nt total (by omega)
  have hm := slice_mono (t1 + 1) t2 nt total (by omega)
  omega

private theorem exists_tid_for_item (nt total g : Nat) (hnt : 0 < nt) (hg : g < total) :
    exists tid, tid < nt /\ sliceBegin tid nt total <= g /\ g < sliceEnd tid nt total := by
  suffices h : forall k, k <= nt -> g < (if k = 0 then 0 else sliceEnd (k - 1) nt total) ->
      exists tid, tid < k /\ sliceBegin tid nt total <= g /\ g < sliceEnd tid nt total by
    have hlast := slice_end_last nt total hnt
    have hne : nt ≠ 0 := by omega
    have hlt : g < (if nt = 0 then 0 else sliceEnd (nt - 1) nt total) := by
      simp only [hne, ite_false, hlast]; exact hg
    exact h nt (Nat.le_refl nt) hlt
  intro k
  induction k with
  | zero =>
    intro _ hlt; simp at hlt
  | succ m ih =>
    intro hm hlt
    simp only [Nat.succ_ne_zero, ite_false, Nat.add_sub_cancel] at hlt
    by_cases hge : sliceBegin m nt total <= g
    · exact ⟨m, Nat.lt_succ_self m, hge, hlt⟩
    · have hmpos : 0 < m := by
        cases m with
        | zero =>
          exfalso; unfold sliceBegin at hge; simp only [Nat.zero_mul, Nat.zero_add] at hge
          split at hge <;> omega
        | succ p => exact Nat.succ_pos p
      have hadj : sliceEnd (m - 1) nt total = sliceBegin m nt total := by
        have := slice_adjacent (m - 1) nt total (by omega)
        have hsub : m - 1 + 1 = m := by omega
        rwa [hsub] at this
      have hne : m ≠ 0 := by omega
      have hprev : g < (if m = 0 then 0 else sliceEnd (m - 1) nt total) := by
        simp only [hne, ite_false, hadj]; omega
      rcases ih (by omega) hprev with ⟨tid, htid, hb, he⟩
      exact ⟨tid, Nat.lt_succ_of_lt htid, hb, he⟩

/-- B19 [M] W2: The static thread partition by row groups (`R in {1, 4, 8}`) covers `[0, rows)`
    exactly once across threads `0 .. nt - 1` for every thread count `nt in 1..64`. -/
theorem row_partition_cover (rows R nt : Nat)
    (hR : R = 1 \/ R = 4 \/ R = 8) (hnt1 : 1 <= nt) (_hnt64 : nt <= 64) :
    sliceBegin 0 nt (numGroups rows R) = 0 /\
    sliceEnd (nt - 1) nt (numGroups rows R) = numGroups rows R /\
    (forall tid, tid + 1 < nt ->
      sliceEnd tid nt (numGroups rows R) = sliceBegin (tid + 1) nt (numGroups rows R)) /\
    (forall r, r < rows ->
      exists tid, tid < nt /\ rowInThread rows R nt tid r /\
        forall tid', tid' < nt -> rowInThread rows R nt tid' r -> tid' = tid) := by
  have hRpos : 0 < R := by omega
  have hntpos : 0 < nt := by omega
  refine ⟨?_, slice_end_last nt (numGroups rows R) hntpos,
          fun tid ht => slice_adjacent tid nt (numGroups rows R) ht, ?_⟩
  · unfold sliceBegin; simp
  · intro r hr
    have hglt : r / R < numGroups rows R := by
      unfold numGroups
      have hdm := Nat.div_add_mod (rows + R - 1) R
      have hmod := Nat.mod_lt (rows + R - 1) hRpos
      rw [Nat.mul_comm] at hdm
      have hlt : r < ((rows + R - 1) / R) * R := by omega
      exact Nat.div_lt_of_lt_mul (by rw [Nat.mul_comm]; exact hlt)
    rcases exists_tid_for_item nt (numGroups rows R) (r / R) hntpos hglt with ⟨tid, htid, hb, he⟩
    refine ⟨tid, htid, ⟨hb, he⟩, ?_⟩
    intro tid' htid' ⟨hb', he'⟩
    by_cases hlt : tid' < tid
    · have hsep := slice_end_le_begin tid' tid nt (numGroups rows R) hlt htid
      omega
    · by_cases hgt : tid < tid'
      · have hsep := slice_end_le_begin tid tid' nt (numGroups rows R) hgt htid'
        omega
      · omega

/-- 16 KiB Metal no-copy buffer wrap alignment (Section 4.3, Appendix A.3). -/
def spanAlign : Nat := 16384

/-- Maximum span byte length: 1 GiB (Section 4.3, Appendix A.3). -/
def spanMaxSize : Nat := 1073741824

/-- One WEIGHTS span entry `(offset, size)` relative to the WEIGHTS section base. -/
structure WeightSpan where
  offset : Nat
  size : Nat
  deriving DecidableEq

/-- A byte offset `off` belongs to span `s` when `s.offset <= off < s.offset + s.size`. -/
def inSpan (s : WeightSpan) (off : Nat) : Prop :=
  s.offset <= off /\ off < s.offset + s.size

/-- Valid span table matching `check_spans` in `ext/ml_mobile/ampk_validate.c`:
    every span has 16 KiB-aligned offset and size, positive size at most 1 GiB, and
    spans are strictly ordered and pairwise disjoint (`i < j -> s_i.offset + s_i.size <= s_j.offset`). -/
def validSpans (spans : List WeightSpan) : Prop :=
  (forall i (hi : i < spans.length),
    let s := spans[i]
    s.offset % spanAlign = 0 /\ s.size % spanAlign = 0 /\ 0 < s.size /\ s.size <= spanMaxSize) /\
  (forall i j (hi : i < spans.length) (hj : j < spans.length),
    i < j -> spans[i].offset + spans[i].size <= spans[j].offset)

/-- A tensor array `[arrOff, arrOff + arrSize)` lies inside span `s` (matching `inside` in `ampk_validate.c`). -/
def arrayInSpan (arrOff arrSize : Nat) (s : WeightSpan) : Prop :=
  s.offset <= arrOff /\ arrOff + arrSize <= s.offset + s.size

/-- B20 [M] W4: When every tensor array lies inside its recorded span `sIdx < spans.length` and
    spans are 16 KiB-aligned, positive size `<= 1 GiB`, ordered and pairwise disjoint, every
    tensor byte `off` (`arrOff <= off < arrOff + arrSize`) lies inside wrapped buffer `sIdx` at
    exact relative offset `rel = off - spans[sIdx].offset < spans[sIdx].size` with
    `spans[sIdx].offset + rel = off`, `sIdx` is the unique span containing `off`, and the
    wrapped buffer's base and length are 16 KiB-aligned. -/
theorem span_cover (spans : List WeightSpan) (sIdx arrOff arrSize : Nat)
    (hvalid : validSpans spans) (hsIdx : sIdx < spans.length)
    (harr : arrayInSpan arrOff arrSize spans[sIdx]) :
    spans[sIdx].offset % spanAlign = 0 /\
    spans[sIdx].size % spanAlign = 0 /\
    0 < spans[sIdx].size /\
    spans[sIdx].size <= spanMaxSize /\
    (forall off, arrOff <= off -> off < arrOff + arrSize ->
      let rel := off - spans[sIdx].offset
      inSpan spans[sIdx] off /\
      rel < spans[sIdx].size /\
      spans[sIdx].offset + rel = off /\
      forall j (hj : j < spans.length), inSpan spans[j] off -> j = sIdx) := by
  have hsProps := hvalid.1 sIdx hsIdx
  refine ⟨hsProps.1, hsProps.2.1, hsProps.2.2.1, hsProps.2.2.2, ?_⟩
  intro off hlo hhi
  have hIn : inSpan spans[sIdx] off := by
    unfold inSpan
    unfold arrayInSpan at harr
    omega
  refine ⟨hIn, ?_, ?_, ?_⟩
  · unfold inSpan at hIn
    omega
  · unfold inSpan at hIn
    omega
  · intro j hj hInJ
    unfold inSpan at hIn hInJ
    by_cases hlt : j < sIdx
    · have hsep := hvalid.2 j sIdx hj hsIdx hlt
      omega
    · by_cases hgt : sIdx < j
      · have hsep := hvalid.2 sIdx j hsIdx hj hgt
        omega
      · omega

/-- R1-L1 [M]: A8_256 16-byte `bsum` slice bounds and field disjointness (`ab + 4u`, length 16, inside
    each 276-byte block): for every block `b < nb`, sub-block `j < 8`, and byte `k < 2`, the 2-byte
    `bsum[j]` field `[b*276 + 4 + 2*j, b*276 + 4 + 2*j + 2)` lies strictly inside the 16-byte slice
    `[b*276 + 4, b*276 + 20) ⊂ [0, nb * 276)`, is disjoint from both the 4-byte `f32` scale `[0, 4)`
    and the 256-byte quants `[20, 276)`, and distinct `j1 != j2` occupy disjoint bytes. -/
theorem a8_256_bsum_slice_disjoint_and_inbounds (nb b j1 j2 k1 k2 : Nat)
    (hb : b < nb) (hj1 : j1 < 8) (_hj2 : j2 < 8) (hk1 : k1 < 2) (hk2 : k2 < 2) :
    let off := b * 276 + 4 + 2 * j1 + k1
    b * 276 + 4 <= off /\ off < b * 276 + 20 /\ off < nb * 276 /\
    (b * 276 + 4 + 2 * j1 + k1 = b * 276 + 4 + 2 * j2 + k2 -> j1 = j2 /\ k1 = k2) := by
  dsimp only
  have hblk : (b + 1) * 276 <= nb * 276 := Nat.mul_le_mul_right 276 (by omega)
  rw [Nat.add_mul, Nat.one_mul] at hblk
  omega

/-- Little-endian signed 16-bit decode of two unsigned bytes `(lo, hi)` matching
    `vreinterpretq_s16_u8(vld1q_u8(p))` and `ampk_load_u16` cast to `int16_t`. -/
def le16Signed (lo hi : UInt8) : Int :=
  let u : Nat := lo.toNat + 256 * hi.toNat
  if u < 32768 then (u : Int) else (u : Int) - 65536

/-- R1-L2 [M]: Little-endian `vreinterpretq_s16_u8` byte-pair equivalence: for every unsigned byte
    pair `(lo, hi)`, `le16Signed lo hi` lies strictly in `[-32,768, 32,767]`, is uniquely determined
    by its 16-bit value modulo `65,536`, and round-trips every `int16` value `v ∈ [-32,768, 32,767]`. -/
theorem le16_u8_pair_reinterpret_exact (lo hi : UInt8) (v : Int)
    (hv : -32768 <= v /\ v <= 32767) :
    (-32768 <= le16Signed lo hi /\ le16Signed lo hi <= 32767) /\
    le16Signed (UInt8.ofNat (Int.toNat (if 0 <= v then v else v + 65536) % 256))
               (UInt8.ofNat (Int.toNat (if 0 <= v then v else v + 65536) / 256)) = v := by
  have hlo : lo.toNat < 256 := lo.toBitVec.isLt
  have hhi : hi.toNat < 256 := hi.toBitVec.isLt
  constructor
  · unfold le16Signed
    dsimp only
    by_cases h : lo.toNat + 256 * hi.toNat < 32768 <;> simp only [h, ↓reduceIte] <;> omega
  · let u : Nat := Int.toNat (if 0 <= v then v else v + 65536)
    have hu : u < 65536 := by
      show Int.toNat (if 0 <= v then v else v + 65536) < 65536
      by_cases hpos : 0 <= v <;> simp only [hpos, ↓reduceIte] <;> omega
    have h1 : (UInt8.ofNat (u % 256)).toNat = u % 256 := by
      rw [UInt8.toNat_ofNat']
      exact Nat.mod_eq_of_lt (Nat.mod_lt u (by decide))
    have h2 : (UInt8.ofNat (u / 256)).toNat = u / 256 := by
      rw [UInt8.toNat_ofNat']
      exact Nat.mod_eq_of_lt (by omega)
    unfold le16Signed
    change (if (UInt8.ofNat (u % 256)).toNat + 256 * (UInt8.ofNat (u / 256)).toNat < 32768
            then (((UInt8.ofNat (u % 256)).toNat + 256 * (UInt8.ofNat (u / 256)).toNat : Nat) : Int)
            else (((UInt8.ofNat (u % 256)).toNat + 256 * (UInt8.ofNat (u / 256)).toNat : Nat) : Int) - 65536) = v
    rw [h1, h2]
    have hrec : u % 256 + 256 * (u / 256) = u := by omega
    rw [hrec]
    by_cases hpos : 0 <= v
    · have hue : u = Int.toNat v := by show Int.toNat (if 0 <= v then v else v + 65536) = _; simp [hpos]
      have hlt : u < 32768 := by omega
      simp only [hlt, ↓reduceIte]
      omega
    · have hue : u = Int.toNat (v + 65536) := by show Int.toNat (if 0 <= v then v else v + 65536) = _; simp [hpos]
      have hge : ¬ (u < 32768) := by omega
      simp only [hge, ↓reduceIte]
      omega

/-- Batched row-group output flat index `(rg * m + tk) * R + r` (`R = 8` for Q8_0 L2, `R = 4` for Q4_K/Q6_K). -/
def rgBatchOutIdx (m R rg tk r : Nat) : Nat :=
  (rg * m + tk) * R + r

/-- R1-L3 [M]: Batched row-group output indexing (`dot_q8_0_l2_rg`, `dot_q4_k_4r`, `dot_q6_k_4r`) is
    strictly in-bounds `< nRg * m * R` and globally injective on `(rg, tk, r)` (zero write aliasing). -/
theorem rg_batch_output_bounds_and_injective (nRg m R rg1 tk1 r1 rg2 tk2 r2 : Nat)
    (hrg1 : rg1 < nRg) (htk1 : tk1 < m) (hr1 : r1 < R)
    (_hrg2 : rg2 < nRg) (htk2 : tk2 < m) (hr2 : r2 < R) :
    rgBatchOutIdx m R rg1 tk1 r1 < nRg * m * R /\
    (rgBatchOutIdx m R rg1 tk1 r1 = rgBatchOutIdx m R rg2 tk2 r2 ->
      rg1 = rg2 /\ tk1 = tk2 /\ r1 = r2) := by
  have h1 : rg1 * m + tk1 < nRg * m := by
    have hm : (rg1 + 1) * m <= nRg * m := Nat.mul_le_mul_right m (by omega)
    rw [Nat.add_mul, Nat.one_mul] at hm
    omega
  have hlt : rgBatchOutIdx m R rg1 tk1 r1 < nRg * m * R := by
    unfold rgBatchOutIdx
    have hR : (rg1 * m + tk1 + 1) * R <= (nRg * m) * R := Nat.mul_le_mul_right R (by omega)
    rw [Nat.add_mul, Nat.one_mul] at hR
    omega
  refine ⟨hlt, ?_⟩
  intro heq
  unfold rgBatchOutIdx at heq
  have hr : r1 = r2 := by
    have hmod := congrArg (· % R) heq
    rw [Nat.mul_add_mod_self_right, Nat.mul_add_mod_self_right,
        Nat.mod_eq_of_lt hr1, Nat.mod_eq_of_lt hr2] at hmod
    exact hmod
  have hq : rg1 * m + tk1 = rg2 * m + tk2 := by
    have hRpos : 0 < R := by omega
    have hmul : (rg1 * m + tk1) * R = (rg2 * m + tk2) * R := by omega
    exact Nat.eq_of_mul_eq_mul_right hRpos hmul
  have htk : tk1 = tk2 := by
    have hmod := congrArg (· % m) hq
    rw [Nat.mul_add_mod_self_right, Nat.mul_add_mod_self_right,
        Nat.mod_eq_of_lt htk1, Nat.mod_eq_of_lt htk2] at hmod
    exact hmod
  have hrg : rg1 = rg2 := by
    have hmpos : 0 < m := by omega
    have hmul : rg1 * m = rg2 * m := by omega
    exact Nat.eq_of_mul_eq_mul_right hmpos hmul
  exact ⟨hrg, htk, hr⟩

/-- R1-L4 [M]: Batched row-group chunking in tiles of `B > 0` (`B = 8` or `B = 16`): every row-group
    `rg < nRg` maps uniquely to `(chunk = rg / B, local = rg % B)` with `1 <= ng <= B` and
    `local < ng`. -/
theorem rg_chunk_cover (nRg B rg : Nat) (hB : 0 < B) (hrg : rg < nRg) :
    let rg0 := (rg / B) * B
    let ng := min B (nRg - rg0)
    rg0 + (rg % B) = rg /\ 1 <= ng /\ ng <= B /\ rg % B < ng := by
  dsimp only
  have hdm : (rg / B) * B + rg % B = rg := by
    have h := Nat.div_add_mod rg B
    simpa [Nat.mul_comm] using h
  have hlt : rg % B < B := Nat.mod_lt rg hB
  omega

/-- R1-L5 [M]: Batched Q8_0 Layout-2 weight and scale byte bounds: for every `rg < nRg`, `b < nb`,
    quant byte `off < 256`, and scale byte `soff < 16`, both offsets stay strictly inside their
    respective buffers (`< nRg * (nb * 256)` and `< nRg * (nb * 16)`). -/
theorem rg_batch_q8_l2_weight_bounds (nRg nb rg b off soff : Nat)
    (hrg : rg < nRg) (hb : b < nb) (hoff : off < 256) (hsoff : soff < 16) :
    rg * (nb * 256) + b * 256 + off < nRg * (nb * 256) /\
    rg * (nb * 16) + b * 16 + soff < nRg * (nb * 16) := by
  have hq1 : b * 256 + off < nb * 256 := by
    have h : (b + 1) * 256 <= nb * 256 := Nat.mul_le_mul_right 256 (by omega)
    rw [Nat.add_mul, Nat.one_mul] at h; omega
  have hq2 : rg * (nb * 256) + (b * 256 + off) < nRg * (nb * 256) := by
    have h : (rg + 1) * (nb * 256) <= nRg * (nb * 256) := Nat.mul_le_mul_right (nb * 256) (by omega)
    rw [Nat.add_mul, Nat.one_mul] at h; omega
  have hs1 : b * 16 + soff < nb * 16 := by
    have h : (b + 1) * 16 <= nb * 16 := Nat.mul_le_mul_right 16 (by omega)
    rw [Nat.add_mul, Nat.one_mul] at h; omega
  have hs2 : rg * (nb * 16) + (b * 16 + soff) < nRg * (nb * 16) := by
    have h : (rg + 1) * (nb * 16) <= nRg * (nb * 16) := Nat.mul_le_mul_right (nb * 16) (by omega)
    rw [Nat.add_mul, Nat.one_mul] at h; omega
  omega

/-- R1-L6 [M]: Batched Q4_K / Q6_K 4-row weight and header byte bounds covering BOTH Layout-3
    (`baseOff = 0, fieldBytes = stride`) and interleaved Layout-0 (`baseOff = 16, fieldBytes = 128,
    stride = 144` for Q4_K quants; `baseOff = 192, fieldBytes = 18, stride = 210` for Q6_K headers):
    whenever `baseOff + fieldBytes <= stride` and `off < fieldBytes`, the physical byte address
    `baseOff + (rg * 4 + r) * (nb * stride) + s * stride + off` stays strictly `< (4 * nRg) * (nb * stride)`. -/
theorem rg_batch_qk_4r_weight_bounds (nRg nb stride baseOff fieldBytes rg r s off : Nat)
    (hrg : rg < nRg) (hr : r < 4) (hs : s < nb) (hbf : baseOff + fieldBytes <= stride)
    (hoff : off < fieldBytes) :
    baseOff + (rg * 4 + r) * (nb * stride) + s * stride + off < (4 * nRg) * (nb * stride) := by
  have hrow : rg * 4 + r < 4 * nRg := by omega
  have h1 : s * stride + (baseOff + off) < nb * stride := by
    have h : (s + 1) * stride <= nb * stride := Nat.mul_le_mul_right stride (by omega)
    rw [Nat.add_mul, Nat.one_mul] at h; omega
  have h2 : (rg * 4 + r) * (nb * stride) + (s * stride + (baseOff + off)) < (4 * nRg) * (nb * stride) := by
    have h : (rg * 4 + r + 1) * (nb * stride) <= (4 * nRg) * (nb * stride) :=
      Nat.mul_le_mul_right (nb * stride) (by omega)
    rw [Nat.add_mul, Nat.one_mul] at h; omega
  omega

end MlMobileLayoutProofs
