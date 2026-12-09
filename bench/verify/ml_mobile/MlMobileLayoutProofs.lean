/-
  MlMobileLayoutProofs.lean -- Wave 1 interleaved weight layout bijection proofs
  (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 4.3, Section 10.1 and Appendix B14 to B16).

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

end MlMobileLayoutProofs
