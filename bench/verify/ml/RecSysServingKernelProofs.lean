-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/ml/check-recsys-serving-extraction.aln
/- Tier A proofs for the live host-side contracts in
   `lib/ml/recsys_serving_contracts.aln`, mechanically extracted with
   `alien-lean --typed --import-prelude` into `RecSysServingKernelExtracted`.

   The extracted decisions are called by shipped code, not copied from it:
   the serving pool packs offsets and slices outputs with the safe-product,
   offset-step, and row-index functions; the jagged HSTU grid and replay
   validator use the tile count and sequence-step verdict;
   the reload coordinator and worker pool use the drain and commit fences;
   request validation uses the schema, sparse-ID, and bag checks; the MXFP4
   wrappers use the per-verb shape check; tensor
   alignment uses `rsk-pad128`; and the double-buffered dataloader uses the
   slot and event-wait decisions.

   Limits: these are host decisions. The proofs don't cover GPU kernel
   execution, PTX tile masks, MX element decoding on device, stream event
   delivery, or the coordinator's actor scheduling beyond the extracted
   fences its callers consult. Claims that had no live counterpart in an
   earlier design specification aren't carried over as production theorems.
-/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import RecSysServingKernelExtracted

namespace RecSysServingKernelProofs

open AlienPrelude AlienTypedPrelude AlienSimp RecSysServingKernelExtracted

abbrev safeMulP := AlienNative.ml_recsys_serving_contracts_rsk_safe_mul_p
abbrev offsetStepP := AlienNative.ml_recsys_serving_contracts_rsk_offset_step_ok_p
abbrev rowIndex := AlienNative.ml_recsys_serving_contracts_rsk_row_index
abbrev tileCount := AlienNative.ml_recsys_serving_contracts_rsk_tile_count
abbrev seqStepCode := AlienNative.ml_recsys_serving_contracts_rsk_seq_step_code
abbrev serveCfgP := AlienNative.ml_recsys_serving_contracts_rsk_serve_cfg_ok_p
abbrev reloadStartP := AlienNative.ml_recsys_serving_contracts_rsk_reload_start_ok_p
abbrev reloadCommitP := AlienNative.ml_recsys_serving_contracts_rsk_reload_commit_ok_p
abbrev sparseIdCode := AlienNative.ml_recsys_serving_contracts_rsk_sparse_id_code
abbrev bagLenP := AlienNative.ml_recsys_serving_contracts_rsk_bag_len_ok_p
abbrev mxShapeP := AlienNative.ml_recsys_serving_contracts_rsk_mx_shape_ok_p
abbrev pad128 := AlienNative.ml_recsys_serving_contracts_rsk_pad128
abbrev ringSlotP := AlienNative.ml_recsys_serving_contracts_rsk_ring_slot_ok_p
abbrev ringNext := AlienNative.ml_recsys_serving_contracts_rsk_ring_next_slot
abbrev ringWaitP := AlienNative.ml_recsys_serving_contracts_rsk_ring_wait_p

/-! ## Fixnum support -/

/-- Realistic serving sizes sit far inside the 61-bit fixnum range. -/
private theorem fix_of_bounds {n : Int} (h0 : -1000000000000 <= n) (h1 : n <= 1000000000000) :
    alienInFix61 n := by unfold alienInFix61 aFxHalf; omega

/-- Embedding a fixnum integer doesn't change it. -/
private theorem i64_toInt {n : Int} (h : alienInFix61 n) : (Int64.ofInt n).toInt = n :=
  alien_i64_ofInt_toInt (by unfold alienInFix61 aFxHalf at h; omega)
    (by unfold alienInFix61 aFxHalf at h; omega)

/-- The embedded value is still a fixnum. -/
private theorem i64_fix {n : Int} (h : alienInFix61 n) : alienInFix61I64 (Int64.ofInt n) := by
  simp only [alienInFix61I64, i64_toInt h]; exact h

/-- Fixnum multiplication is exact when the product doesn't wrap. -/
private theorem fx_mul {a b : Int64} (ha : alienInFix61I64 a) (hb : alienInFix61I64 b)
    (h : alienInFix61 (a.toInt * b.toInt)) : (aFx61Mul a b).toInt = a.toInt * b.toInt := by
  simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt, alien_fxWrap_of_bounds ha,
    alien_fxWrap_of_bounds hb, alien_fxWrap_of_bounds h]

/-- Fixnum division is exact floor division when the quotient doesn't wrap. -/
private theorem fx_div {a b : Int64} (h : alienInFix61 (Int.fdiv a.toInt b.toInt)) :
    (aFx61Div a b).toInt = Int.fdiv a.toInt b.toInt := by
  simp only [aFx61Div, aFx61OfInt_toInt, alien_fxWrap_of_bounds h]

/-- Fixnum remainder is exact when it doesn't wrap. -/
private theorem fx_mod {a b : Int64} (h : alienInFix61 (Int.fmod a.toInt b.toInt)) :
    (aFx61Mod a b).toInt = Int.fmod a.toInt b.toInt := by
  simp only [aFx61Mod, aFx61OfInt_toInt, alien_fxWrap_of_bounds h]

/-- Floor and Euclidean division agree for a positive divisor. -/
private theorem fdiv_pos {a b : Int} (h : 0 < b) : Int.fdiv a b = a / b := by
  rw [Int.fdiv_eq_ediv]; simp [show 0 <= b by omega]

/-- Embedded fixnum addition, as an embedded integer. -/
private theorem fx_add_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : alienInFix61 (a + b)) :
    aFx61Add (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a + b) := by
  apply Int64.toInt_inj.mp
  have := aFx61Add_no_wrap (Int64.ofInt a) (Int64.ofInt b) (i64_fix ha) (i64_fix hb)
    (by simpa [i64_toInt ha, i64_toInt hb] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb] using this

/-- Embedded fixnum subtraction. -/
private theorem fx_sub_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : alienInFix61 (a - b)) :
    aFx61Sub (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a - b) := by
  apply Int64.toInt_inj.mp
  have := aFx61Sub_no_wrap (Int64.ofInt a) (Int64.ofInt b) (i64_fix ha) (i64_fix hb)
    (by simpa [i64_toInt ha, i64_toInt hb] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb] using this

/-- Embedded fixnum multiplication. -/
private theorem fx_mul_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : alienInFix61 (a * b)) :
    aFx61Mul (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a * b) := by
  apply Int64.toInt_inj.mp
  have := fx_mul (i64_fix ha) (i64_fix hb) (by simpa [i64_toInt ha, i64_toInt hb] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb] using this

/-- Embedded fixnum division by a positive divisor. -/
private theorem fx_div_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h0 : 0 < b) (h : alienInFix61 (a / b)) :
    aFx61Div (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a / b) := by
  apply Int64.toInt_inj.mp
  have := fx_div (a := Int64.ofInt a) (b := Int64.ofInt b)
    (by simpa [i64_toInt ha, i64_toInt hb, fdiv_pos h0] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb, fdiv_pos h0] using this

/-- Embedded fixnum remainder by a positive divisor. -/
private theorem fx_mod_i64 {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h0 : 0 < b) (h : alienInFix61 (a % b)) :
    aFx61Mod (Int64.ofInt a) (Int64.ofInt b) = Int64.ofInt (a % b) := by
  apply Int64.toInt_inj.mp
  have hmod : Int.fmod a b = a % b := by
    rw [Int.fmod_eq_emod]; simp [show 0 <= b by omega]
  have := fx_mod (a := Int64.ofInt a) (b := Int64.ofInt b)
    (by simpa [i64_toInt ha, i64_toInt hb, hmod] using h)
  rw [i64_toInt h]
  simpa [i64_toInt ha, i64_toInt hb, hmod] using this


/-- Wrapped fixnum arithmetic, read back exactly. -/
private theorem fx_add_wrap {a b : Int64} (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    (aFx61Add a b).toInt = aFxWrap (a.toInt + b.toInt) := by
  simp only [aFx61Add, aFx61OfInt_toInt, aFxAddInt, alien_fxWrap_of_bounds ha,
    alien_fxWrap_of_bounds hb, alien_fxWrap_idemp]

private theorem fx_mul_wrap {a b : Int64} (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    (aFx61Mul a b).toInt = aFxWrap (a.toInt * b.toInt) := by
  simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt, alien_fxWrap_of_bounds ha,
    alien_fxWrap_of_bounds hb, alien_fxWrap_idemp]

private theorem fx_div_pos {a : Int64} {b : Int} (ha : alienInFix61I64 a) (hb : 0 < b)
    (hbf : alienInFix61 b) :
    (aFx61Div a (Int64.ofInt b)).toInt = a.toInt / b := by
  have hq : alienInFix61 (Int.fdiv a.toInt b) := by
    rw [fdiv_pos hb]
    unfold alienInFix61I64 alienInFix61 aFxHalf at ha
    unfold alienInFix61 aFxHalf
    constructor
    { apply (Int.le_ediv_iff_mul_le hb).mpr
      have := Int.mul_le_mul_of_nonpos_left (show (-1152921504606846976:Int) <= 0 by omega) (show 1 <= b by omega)
      omega }
    { apply (Int.ediv_lt_iff_lt_mul hb).mpr
      have := Int.mul_le_mul_of_nonneg_left (show 1 <= b by omega)
        (show 0 <= (1152921504606846976:Int) by omega)
      omega }
  have h := fx_div (a := a) (b := Int64.ofInt b) (by simpa [i64_toInt hbf] using hq)
  simpa [i64_toInt hbf, fdiv_pos hb] using h

/-- A packed serving size or offset. -/
def Size (n : Int) : Prop := 0 <= n /\ n <= 2147483647

/-- Packed sizes are fixnums. -/
private theorem fix_of_size {n : Int} (h : Size n) : alienInFix61 n :=
  fix_of_bounds (by unfold Size at h; omega) (by unfold Size at h; omega)

/-! ## 1. Packed sizes, CSR offset steps, and row-major slices -/

/-- The extracted safe-product check accepts exactly nonnegative sizes whose
    quotient bound keeps the product below 2^31. -/
theorem safe_mul_iff {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    safeMulP (Int64.ofInt a) (Int64.ofInt b) = true <->
      0 <= a /\ 0 <= b /\ (b = 0 \/ a <= 2147483647 / b) := by
  if hneg : b < 0 then
    simp only [safeMulP, AlienNative.ml_recsys_serving_contracts_rsk_safe_mul_p, aFx61Ge,
      i64_toInt ha, i64_toInt hb, show (Int64.ofInt (0:Int)).toInt = 0 from rfl,
      Bool.and_eq_true, decide_eq_true_eq]
    omega
  else
    have hb0 : 0 <= b := by omega
    have hdiv : (aFx61Div (Int64.ofInt 2147483647) (Int64.ofInt b)).toInt = 2147483647 / b := by
      if h0 : 0 < b then
        have hq : alienInFix61 (Int.fdiv 2147483647 b) := by
          rw [fdiv_pos h0]
          exact fix_of_bounds (by have := Int.ediv_nonneg (a := 2147483647) (b := b) (by omega) (by omega); omega)
            (by have := Int.ediv_le_self b (a := 2147483647) (by omega); omega)
        have h := fx_div (a := Int64.ofInt 2147483647) (b := Int64.ofInt b)
          (by simpa [i64_toInt hb] using hq)
        simpa [i64_toInt hb, fdiv_pos h0] using h
      else
        have hz : b = 0 := by omega
        subst hz; rfl
    simp only [safeMulP, AlienNative.ml_recsys_serving_contracts_rsk_safe_mul_p, aFx61Ge, aFx61Eq,
      aFx61Le, i64_toInt ha, i64_toInt hb, hdiv, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    simp only [show (Int64.ofInt (0:Int)).toInt = 0 from rfl]

/-- An accepted size product really fits the packed-vector limit. -/
theorem safe_mul_product {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : safeMulP (Int64.ofInt a) (Int64.ofInt b) = true) :
    0 <= a /\ a * b <= 2147483647 := by
  have hh := (safe_mul_iff ha hb).mp h
  refine And.intro hh.1 ?_
  have hb0 : 0 <= b := hh.2.1
  if hz : b = 0 then subst hz; omega
  else
    cases hh.2.2 with
    | inl h => omega
    | inr hq => exact (Int.le_ediv_iff_mul_le (by omega)).mp hq

/-- The offset step check is exactly non-decreasing order. -/
theorem offset_step_iff {a b : Int} (ha : alienInFix61 a) (hb : alienInFix61 b) :
    offsetStepP (Int64.ofInt a) (Int64.ofInt b) = true <-> a <= b := by
  simp [offsetStepP, AlienNative.ml_recsys_serving_contracts_rsk_offset_step_ok_p,
    aFx61Le, i64_toInt ha, i64_toInt hb]

/-- Accepted offset steps compose, which is how the pool loops validate a table. -/
theorem offset_step_trans {a b c : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (hc : alienInFix61 c) (h1 : offsetStepP (Int64.ofInt a) (Int64.ofInt b) = true)
    (h2 : offsetStepP (Int64.ofInt b) (Int64.ofInt c) = true) :
    offsetStepP (Int64.ofInt a) (Int64.ofInt c) = true := by
  rw [offset_step_iff ha hc]
  have := (offset_step_iff ha hb).mp h1; have := (offset_step_iff hb hc).mp h2; omega

/-- Row indexing is exact whenever the product and sum don't wrap. -/
theorem row_index_eq {r d o : Int} (hr : alienInFix61 r) (hd : alienInFix61 d)
    (ho : alienInFix61 o) (hp : alienInFix61 (r * d)) (hs : alienInFix61 (r * d + o)) :
    (rowIndex (Int64.ofInt r) (Int64.ofInt d) (Int64.ofInt o)).toInt = r * d + o := by
  have hm := fx_mul (i64_fix hr) (i64_fix hd) (by simpa [i64_toInt hr, i64_toInt hd] using hp)
  simp only [rowIndex, AlienNative.ml_recsys_serving_contracts_rsk_row_index]
  have h := aFx61Add_no_wrap (aFx61Mul (Int64.ofInt r) (Int64.ofInt d)) (Int64.ofInt o)
    (aFx61Mul_inFix61 _ _) (i64_fix ho) (by simpa [hm, i64_toInt hr, i64_toInt hd, i64_toInt ho] using hs)
  simpa [hm, i64_toInt hr, i64_toInt hd, i64_toInt ho] using h

/-! ## 2. Jagged attention tiles and sequence replay -/

/-- The launch grid's tile count is exact ceiling division. -/
theorem tile_count_eq {len bm : Int} (hl : Size len) (hm : Size bm) (hm0 : 0 < bm) :
    (tileCount (Int64.ofInt len) (Int64.ofInt bm)).toInt = (len + (bm - 1)) / bm := by
  have hq : alienInFix61 ((len + (bm - 1)) / bm) := by
    unfold Size at *
    exact fix_of_bounds (by have := Int.ediv_nonneg (a := len + (bm - 1)) (b := bm) (by omega) (by omega); omega)
      (by have := Int.ediv_le_self bm (a := len + (bm - 1)) (by omega); omega)
  simp only [tileCount, AlienNative.ml_recsys_serving_contracts_rsk_tile_count,
    fx_sub_i64 (fix_of_size hm) (fix_of_bounds (n := 1) (by omega) (by omega))
      (fix_of_bounds (by unfold Size at hm; omega) (by unfold Size at hm; omega)),
    fx_add_i64 (fix_of_size hl) (fix_of_bounds (n := bm - 1) (by unfold Size at hm; omega) (by unfold Size at hm; omega))
      (fix_of_bounds (by unfold Size at *; omega) (by unfold Size at *; omega)),
    fx_div_i64 (fix_of_bounds (n := len + (bm - 1)) (by unfold Size at *; omega) (by unfold Size at *; omega))
      (fix_of_size hm) hm0 hq, i64_toInt hq]

/-- Enough tiles cover the sequence, and one fewer wouldn't. -/
theorem tile_count_covers {len bm : Int} (hl : Size len) (hm : Size bm) (hm0 : 0 < bm)
    (_hl0 : 0 < len) :
    len <= (tileCount (Int64.ofInt len) (Int64.ofInt bm)).toInt * bm /\
      ((tileCount (Int64.ofInt len) (Int64.ofInt bm)).toInt - 1) * bm < len := by
  rw [tile_count_eq hl hm hm0]
  have h1 := Int.ediv_mul_add_emod (len + (bm - 1)) bm
  have h3 : 0 <= (len + (bm - 1)) % bm := Int.emod_nonneg _ (by omega)
  have h4 : (len + (bm - 1)) % bm < bm := Int.emod_lt_of_pos _ hm0
  have e1 : ((len + (bm - 1)) / bm - 1) * bm = (len + (bm - 1)) / bm * bm - bm := by
    rw [Int.sub_mul, Int.one_mul]
  omega

/-- The replay verdict over every fixnum input. The remaining-total term
    keeps its fixnum wrap, exactly as the shipped subtraction computes it. -/
theorem seq_step_code_eq {acc len total ms : Int} (ha : alienInFix61 acc)
    (hl : alienInFix61 len) (ht : alienInFix61 total) (hm : alienInFix61 ms) :
    (seqStepCode (Int64.ofInt acc) (Int64.ofInt len) (Int64.ofInt total)
      (Int64.ofInt ms)).toInt =
      if len < 0 then 1 else if len > ms then 2
      else if len > aFxWrap (total - acc) then 3 else 0 := by
  have hsub : (aFx61Sub (Int64.ofInt total) (Int64.ofInt acc)).toInt = aFxWrap (total - acc) := by
    simp only [aFx61Sub, aFx61OfInt_toInt, aFxSubInt, i64_toInt ht, i64_toInt ha,
      alien_fxWrap_of_bounds ht, alien_fxWrap_of_bounds ha, alien_fxWrap_idemp]
  simp only [seqStepCode, AlienNative.ml_recsys_serving_contracts_rsk_seq_step_code,
    aFx61Lt, aFx61Gt, show (Int64.ofInt (0:Int)).toInt = 0 from rfl,
    i64_toInt hl, i64_toInt hm, hsub]
  by_cases h1 : len < 0 <;> by_cases h2 : len > ms <;>
    by_cases h3 : len > aFxWrap (total - acc) <;> simp only [h1, h2, h3, decide_true, decide_false, ite_true, ite_false] <;> rfl

/-- A negative sequence length is always rejected with verdict 1. -/
theorem seq_step_negative {acc len total ms : Int} (ha : alienInFix61 acc)
    (hl : alienInFix61 len) (ht : alienInFix61 total) (hm : alienInFix61 ms) (h : len < 0) :
    (seqStepCode (Int64.ofInt acc) (Int64.ofInt len) (Int64.ofInt total)
      (Int64.ofInt ms)).toInt = 1 := by
  rw [seq_step_code_eq ha hl ht hm]; simp [h]

/-- A sequence inside the compiled bounds is accepted. -/
theorem seq_step_accepts {acc len total ms : Int} (ha : Size acc) (hl : Size len)
    (ht : Size total) (hm : Size ms) (h1 : len <= ms) (h2 : acc + len <= total) :
    (seqStepCode (Int64.ofInt acc) (Int64.ofInt len) (Int64.ofInt total)
      (Int64.ofInt ms)).toInt = 0 := by
  rw [seq_step_code_eq (fix_of_size ha) (fix_of_size hl) (fix_of_size ht) (fix_of_size hm),
    alien_fxWrap_of_bounds (fix_of_bounds (by unfold Size at *; omega) (by unfold Size at *; omega))]
  unfold Size at ha hl; simp; omega

/-- Accepted steps respect the maximum and the remaining total, over all fixnums. -/
theorem seq_step_accepted_bounds {acc len total ms : Int} (ha : alienInFix61 acc)
    (hl : alienInFix61 len) (ht : alienInFix61 total) (hm : alienInFix61 ms)
    (h : (seqStepCode (Int64.ofInt acc) (Int64.ofInt len) (Int64.ofInt total)
      (Int64.ofInt ms)).toInt = 0) :
    0 <= len /\ len <= ms /\ len <= aFxWrap (total - acc) := by
  rw [seq_step_code_eq ha hl ht hm] at h
  by_cases h1 : len < 0 <;> by_cases h2 : len > ms <;>
    by_cases h3 : len > aFxWrap (total - acc) <;> simp only [h1, h2, h3, ite_true, ite_false] at h <;> omega

/-- Running past the compiled total is rejected, including at the fixnum ceiling
    where the subtraction form doesn't overflow. -/
theorem seq_step_past_total {acc len total ms : Int} (ha : Size acc) (hl : Size len)
    (ht : Size total) (hm : Size ms) (h1 : len <= ms) (h2 : total < acc + len) :
    (seqStepCode (Int64.ofInt acc) (Int64.ofInt len) (Int64.ofInt total)
      (Int64.ofInt ms)).toInt = 3 := by
  rw [seq_step_code_eq (fix_of_size ha) (fix_of_size hl) (fix_of_size ht) (fix_of_size hm),
    alien_fxWrap_of_bounds (fix_of_bounds (by unfold Size at *; omega) (by unfold Size at *; omega))]
  unfold Size at ha hl; simp; omega

/-- A sequence longer than the compiled maximum gets verdict 2. -/
theorem seq_step_too_long {acc len total ms : Int} (ha : alienInFix61 acc)
    (hl : alienInFix61 len) (ht : alienInFix61 total) (hm : alienInFix61 ms)
    (h0 : 0 <= len) (h : ms < len) :
    (seqStepCode (Int64.ofInt acc) (Int64.ofInt len) (Int64.ofInt total)
      (Int64.ofInt ms)).toInt = 2 := by
  rw [seq_step_code_eq ha hl ht hm]; simp [h]; omega

/-- The launch grid always has a tile for a nonempty sequence. -/
theorem tile_count_positive {len bm : Int} (hl : Size len) (hm : Size bm) (hm0 : 0 < bm)
    (hl0 : 0 < len) : 0 < (tileCount (Int64.ofInt len) (Int64.ofInt bm)).toInt := by
  have h := (tile_count_covers hl hm hm0 hl0).1
  by_cases hc : 0 < (tileCount (Int64.ofInt len) (Int64.ofInt bm)).toInt
  { exact hc }
  { have : (tileCount (Int64.ofInt len) (Int64.ofInt bm)).toInt * bm <= 0 :=
      Int.mul_nonpos_of_nonpos_of_nonneg (by omega) (by omega)
    omega }

/-! ## 3. Serving schema and the two-phase reload fences -/

/-- The schema count check the request validators consult. -/
theorem serve_cfg_iff {d s m : Int} (hd : alienInFix61 d) (hs : alienInFix61 s)
    (hm : alienInFix61 m) :
    serveCfgP (Int64.ofInt d) (Int64.ofInt s) (Int64.ofInt m) = true <->
      0 < d /\ 0 <= s /\ 0 < m := by
  simp [serveCfgP, AlienNative.ml_recsys_serving_contracts_rsk_serve_cfg_ok_p, aFx61Gt,
    aFx61Ge, i64_toInt hd, i64_toInt hs, i64_toInt hm]

/-- A reload starts only on a fully drained coordinator. -/
theorem reload_start_iff {q t p r i c : Int} (hq : alienInFix61 q) (ht : alienInFix61 t)
    (hp : alienInFix61 p) (hr : alienInFix61 r) (hi : alienInFix61 i) (hc : alienInFix61 c) :
    reloadStartP (Int64.ofInt q) (Int64.ofInt t) (Int64.ofInt p) (Int64.ofInt r)
        (Int64.ofInt i) (Int64.ofInt c) = true <->
      0 < q /\ t = 0 /\ p = 0 /\ r = 0 /\ i = 0 /\ c = 0 := by
  simp [reloadStartP, AlienNative.ml_recsys_serving_contracts_rsk_reload_start_ok_p, aFx61Gt,
    aFx61Eq, i64_toInt hq, i64_toInt ht, i64_toInt hp, i64_toInt hr, i64_toInt hi, i64_toInt hc]

/-- In-flight inference on the old schema blocks a reload start on its own. -/
theorem reload_start_inflight_blocks {q t p r i c : Int} (hq : alienInFix61 q)
    (ht : alienInFix61 t) (hp : alienInFix61 p) (hr : alienInFix61 r) (hi : alienInFix61 i)
    (hc : alienInFix61 c) (h : 0 < i) :
    reloadStartP (Int64.ofInt q) (Int64.ofInt t) (Int64.ofInt p) (Int64.ofInt r)
      (Int64.ofInt i) (Int64.ofInt c) = false := by
  cases hg : reloadStartP (Int64.ofInt q) (Int64.ofInt t) (Int64.ofInt p) (Int64.ofInt r)
      (Int64.ofInt i) (Int64.ofInt c) with
  | false => rfl
  | true => have := (reload_start_iff hq ht hp hr hi hc).mp hg; omega

/-- Commit needs draining, no failure, and an expected worker. -/
theorem reload_commit_iff {d : Bool} {f e : Int} (hf : alienInFix61 f) (he : alienInFix61 e) :
    reloadCommitP d (Int64.ofInt f) (Int64.ofInt e) = true <->
      d = true /\ f = 0 /\ 0 < e := by
  simp [reloadCommitP, AlienNative.ml_recsys_serving_contracts_rsk_reload_commit_ok_p, aFx61Eq,
    aFx61Gt, i64_toInt hf, i64_toInt he]

/-- A recorded staging failure can never reach commit. -/
theorem reload_commit_failure_blocks {d : Bool} {f e : Int} (hf : alienInFix61 f)
    (he : alienInFix61 e) (h : 0 < f) :
    reloadCommitP d (Int64.ofInt f) (Int64.ofInt e) = false := by
  cases hg : reloadCommitP d (Int64.ofInt f) (Int64.ofInt e) with
  | false => rfl
  | true => have := (reload_commit_iff hf he).mp hg; omega

/-- The fences compose in order: a drained start and a later clean commit
    leave no old-schema work admitted at either decision. -/
theorem reload_fences_compose {q i f e : Int} (hq : alienInFix61 q) (hi : alienInFix61 i)
    (hf : alienInFix61 f) (he : alienInFix61 e)
    (h1 : reloadStartP (Int64.ofInt q) (Int64.ofInt 0) (Int64.ofInt 0) (Int64.ofInt 0)
      (Int64.ofInt i) (Int64.ofInt 0) = true)
    (h2 : reloadCommitP true (Int64.ofInt f) (Int64.ofInt e) = true) :
    i = 0 /\ f = 0 /\ 0 < e := by
  have hz : alienInFix61 (0 : Int) := fix_of_bounds (by omega) (by omega)
  have a := (reload_start_iff hq hz hz hz hi hz).mp h1
  have b := (reload_commit_iff hf he).mp h2
  omega

/-! ## 4. CSR sparse IDs, bags, and gathers -/

/-- The sparse-ID verdict the request validator maps to its error messages. -/
theorem sparse_id_code_eq {el vocab : Int} (he : alienInFix61 el) (hv : alienInFix61 vocab) :
    (sparseIdCode (Int64.ofInt el) (Int64.ofInt vocab)).toInt =
      if el < 0 then 1 else if 0 < vocab /\ vocab <= el then 2 else 0 := by
  simp only [sparseIdCode, AlienNative.ml_recsys_serving_contracts_rsk_sparse_id_code,
    aFx61Lt, aFx61Gt, aFx61Ge, i64_toInt he, i64_toInt hv,
    show (Int64.ofInt (0:Int)).toInt = 0 from rfl]
  by_cases h1 : el < 0 <;> by_cases h2 : 0 < vocab <;> by_cases h3 : vocab <= el <;>
    simp [h1, h2, h3]

/-- An accepted sparse ID is a safe gather row whenever the vocab is known. -/
theorem sparse_gather_safe {el vocab : Int} (he : alienInFix61 el) (hv : alienInFix61 vocab)
    (hv0 : 0 < vocab)
    (h : (sparseIdCode (Int64.ofInt el) (Int64.ofInt vocab)).toInt = 0) :
    0 <= el /\ el < vocab := by
  rw [sparse_id_code_eq he hv] at h
  by_cases h1 : el < 0 <;> by_cases h2 : vocab <= el <;> simp [h1, h2, hv0] at h <;> omega

/-- Negative and out-of-vocabulary IDs get distinct rejections. -/
theorem sparse_id_rejections {el vocab : Int} (he : alienInFix61 el) (hv : alienInFix61 vocab) :
    (el < 0 -> (sparseIdCode (Int64.ofInt el) (Int64.ofInt vocab)).toInt = 1) /\
      (0 <= el -> 0 < vocab -> vocab <= el ->
        (sparseIdCode (Int64.ofInt el) (Int64.ofInt vocab)).toInt = 2) := by
  rw [sparse_id_code_eq he hv]
  refine And.intro (fun h1 => by simp [h1]) ?_
  intro h1 h2 h3; simp [show Not (el < 0) by omega, h2, h3]

/-- The bag limit is exactly the documented 4096 IDs. -/
theorem bag_len_iff {n : Int} (hn : alienInFix61 n) :
    bagLenP (Int64.ofInt n) = true <-> n <= 4096 := by
  simp [bagLenP, AlienNative.ml_recsys_serving_contracts_rsk_bag_len_ok_p, aFx61Le, i64_toInt hn]

/-- Bags between accepted offset steps are disjoint and stay inside the
    stored elements, for any two bags of a validated table. -/
theorem csr_bags_disjoint {a b c d nnz x : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (hc : alienInFix61 c) (hd : alienInFix61 d)
    (h1 : offsetStepP (Int64.ofInt a) (Int64.ofInt b) = true)
    (h2 : offsetStepP (Int64.ofInt b) (Int64.ofInt c) = true)
    (h3 : offsetStepP (Int64.ofInt c) (Int64.ofInt d) = true) (_hdn : d <= nnz)
    (hx : x < b) (hx2 : c <= x) : False := by
  have e1 := (offset_step_iff ha hb).mp h1
  have e2 := (offset_step_iff hb hc).mp h2
  have e3 := (offset_step_iff hc hd).mp h3
  omega

/-- Offset conservation for one validated step: live elements plus the tail
    past the bag account for the whole table. -/
theorem csr_step_conservation {a b nnz : Int} (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : offsetStepP (Int64.ofInt a) (Int64.ofInt b) = true) (ha0 : 0 <= a) (hbn : b <= nnz) :
    0 <= b - a /\ b - a <= nnz /\ a <= b := by
  have := (offset_step_iff ha hb).mp h; omega

/-! ## 5. MXFP4 host shape and 128 alignment -/

/-- The MXFP4 wrapper shape over every fixnum, in the daemon planners' terms:
    positive rows, whole scale blocks, a division-checked element count, and
    both grids inside the block limit. -/
theorem mx_shape_iff {n k : Int} {quant : Bool} (hn : alienInFix61 n) (hk : alienInFix61 k) :
    mxShapeP (Int64.ofInt n) (Int64.ofInt k) quant = true <->
      1 <= n /\ n <= 2147483647 /\ 32 <= k /\ k <= 2147483647 /\ k % 32 = 0 /\
        n <= 1152921504606846975 / k /\
        (if quant then aFxWrap (aFxWrap (n * (k / 32)) + 7) / 8 <= 2147483647
         else aFxWrap (aFxWrap (n * (k / 2)) + 255) / 256 <= 2147483647) := by
  have hmod : (aFx61Mod (Int64.ofInt k) (Int64.ofInt 32)) = Int64.ofInt (k % 32) :=
    fx_mod_i64 hk (fix_of_bounds (by omega) (by omega)) (by omega)
      (fix_of_bounds (by have := Int.emod_nonneg k (show Ne (32:Int) 0 by omega); omega)
        (by have := Int.emod_lt_of_pos k (show (0:Int) < 32 by omega); omega))
  if hneg : Not (1 <= n /\ 32 <= k) then
    simp [mxShapeP, AlienNative.ml_recsys_serving_contracts_rsk_mx_shape_ok_p, aFx61Ge,
      i64_toInt hn, i64_toInt hk]
    omega
  else
    have h1 : 1 <= n := by omega
    have h2 : 32 <= k := by omega
    have e1 : (aFx61Div (Int64.ofInt 1152921504606846975) (Int64.ofInt k)).toInt =
        1152921504606846975 / k := by
      have := fx_div_pos (a := Int64.ofInt 1152921504606846975) (b := k)
        (i64_fix (by unfold alienInFix61 aFxHalf; omega)) (by omega) hk
      simpa using this
    have e2 : (aFx61Div (Int64.ofInt k) (Int64.ofInt 32)).toInt = k / 32 := by
      have := fx_div_pos (a := Int64.ofInt k) (b := 32) (i64_fix hk) (by omega)
        (fix_of_bounds (by omega) (by omega))
      simpa [i64_toInt hk] using this
    have e3 : (aFx61Div (Int64.ofInt k) (Int64.ofInt 2)).toInt = k / 2 := by
      have := fx_div_pos (a := Int64.ofInt k) (b := 2) (i64_fix hk) (by omega)
        (fix_of_bounds (by omega) (by omega))
      simpa [i64_toInt hk] using this
    have m1 : (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 32))).toInt =
        aFxWrap (n * (k / 32)) := by
      have := fx_mul_wrap (a := Int64.ofInt n) (b := aFx61Div (Int64.ofInt k) (Int64.ofInt 32)) (i64_fix hn) (aFx61Div_inFix61 _ _)
      rw [i64_toInt hn, e2] at this; exact this
    have m2 : (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 2))).toInt =
        aFxWrap (n * (k / 2)) := by
      have := fx_mul_wrap (a := Int64.ofInt n) (b := aFx61Div (Int64.ofInt k) (Int64.ofInt 2)) (i64_fix hn) (aFx61Div_inFix61 _ _)
      rw [i64_toInt hn, e3] at this; exact this
    have a1 : (aFx61Add (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 32)))
        (Int64.ofInt 7)).toInt = aFxWrap (aFxWrap (n * (k / 32)) + 7) := by
      have := fx_add_wrap (a := aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 32))) (aFx61Mul_inFix61 _ _) (i64_fix (fix_of_bounds (n := 7) (by omega) (by omega)))
      rw [m1] at this; simpa using this
    have a2 : (aFx61Add (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 2)))
        (Int64.ofInt 255)).toInt = aFxWrap (aFxWrap (n * (k / 2)) + 255) := by
      have := fx_add_wrap (a := aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 2))) (aFx61Mul_inFix61 _ _) (i64_fix (fix_of_bounds (n := 255) (by omega) (by omega)))
      rw [m2] at this; simpa using this
    have d1 : (aFx61Div (aFx61Add (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 32)))
        (Int64.ofInt 7)) (Int64.ofInt 8)).toInt = aFxWrap (aFxWrap (n * (k / 32)) + 7) / 8 := by
      have := fx_div_pos (a := aFx61Add (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 32))) (Int64.ofInt 7)) (aFx61Add_inFix61 _ _) (b := 8) (by omega) (fix_of_bounds (by omega) (by omega))
      rw [a1] at this; exact this
    have d2 : (aFx61Div (aFx61Add (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 2)))
        (Int64.ofInt 255)) (Int64.ofInt 256)).toInt = aFxWrap (aFxWrap (n * (k / 2)) + 255) / 256 := by
      have := fx_div_pos (a := aFx61Add (aFx61Mul (Int64.ofInt n) (aFx61Div (Int64.ofInt k) (Int64.ofInt 2))) (Int64.ofInt 255)) (aFx61Add_inFix61 _ _) (b := 256) (by omega) (fix_of_bounds (by omega) (by omega))
      rw [a2] at this; exact this
    simp only [mxShapeP, AlienNative.ml_recsys_serving_contracts_rsk_mx_shape_ok_p, hmod,
      aFx61Ge, aFx61Eq, aFx61Le, i64_toInt hn, i64_toInt hk, e1, d1, d2,
      i64_toInt (fix_of_bounds (n := k % 32)
        (by have := Int.emod_nonneg k (show Ne (32:Int) 0 by omega); omega)
        (by have := Int.emod_lt_of_pos k (show (0:Int) < 32 by omega); omega)),
      Bool.and_eq_true, decide_eq_true_eq]
    simp

/-- Accepted shapes split into exact scale blocks with daemon-safe grids. -/
theorem mx_shape_blocks {n k : Int} {quant : Bool} (hn : alienInFix61 n) (hk : alienInFix61 k)
    (h : mxShapeP (Int64.ofInt n) (Int64.ofInt k) quant = true) :
    k = 32 * (k / 32) /\ n * k <= 1152921504606846975 /\ 0 < k / 32 := by
  have hh := (mx_shape_iff hn hk).mp h
  have h1 := Int.ediv_mul_add_emod k 32
  have h2 : n * k <= 1152921504606846975 :=
    (Int.le_ediv_iff_mul_le (by omega)).mp hh.2.2.2.2.2.1
  omega

/-- Large matrices the daemon accepts stay accepted on the host. -/
private theorem mx_shape_large_accepted :
    mxShapeP (Int64.ofInt 131072) (Int64.ofInt 16384) true = true /\
      mxShapeP (Int64.ofInt 65536) (Int64.ofInt 32768) true = true /\
      mxShapeP (Int64.ofInt 8388608) (Int64.ofInt 65536) false = true /\
      mxShapeP (Int64.ofInt 8388608) (Int64.ofInt 65536) true = false /\
      mxShapeP (Int64.ofInt 1) (Int64.ofInt 2147483648) false = false := by
  decide

/-- Tensor alignment is exact rounding up to 128. -/
theorem pad128_eq {n : Int} (hn : Size n) :
    (pad128 (Int64.ofInt n)).toInt = (n + 127) / 128 * 128 := by
  have hq : alienInFix61 ((n + 127) / 128) := by
    unfold Size at hn
    exact fix_of_bounds (by have := Int.ediv_nonneg (a := n + 127) (b := 128) (by omega) (by omega); omega)
      (by have := Int.ediv_le_self 128 (a := n + 127) (by omega); omega)
  have hp : alienInFix61 ((n + 127) / 128 * 128) := by
    have h1 := Int.ediv_mul_add_emod (n + 127) 128
    have h3 : 0 <= (n + 127) % 128 := Int.emod_nonneg _ (by omega)
    have h4 : (n + 127) % 128 < 128 := Int.emod_lt_of_pos _ (by omega)
    unfold Size at hn; exact fix_of_bounds (by omega) (by omega)
  simp only [pad128, AlienNative.ml_recsys_serving_contracts_rsk_pad128,
    fx_add_i64 (fix_of_size hn) (fix_of_bounds (n := 127) (by omega) (by omega))
      (fix_of_bounds (by unfold Size at hn; omega) (by unfold Size at hn; omega)),
    fx_div_i64 (fix_of_bounds (n := n + 127) (by unfold Size at hn; omega) (by unfold Size at hn; omega))
      (fix_of_bounds (n := 128) (by omega) (by omega)) (by omega) hq,
    fx_mul_i64 hq (fix_of_bounds (n := 128) (by omega) (by omega)) hp, i64_toInt hp]

/-- Alignment never shrinks a tensor and adds less than one block. -/
theorem pad128_spec {n : Int} (hn : Size n) :
    n <= (pad128 (Int64.ofInt n)).toInt /\
      (pad128 (Int64.ofInt n)).toInt % 128 = 0 /\
      (pad128 (Int64.ofInt n)).toInt - n < 128 := by
  rw [pad128_eq hn]
  have h1 := Int.ediv_mul_add_emod (n + 127) 128
  have h3 : 0 <= (n + 127) % 128 := Int.emod_nonneg _ (by omega)
  have h4 : (n + 127) % 128 < 128 := Int.emod_lt_of_pos _ (by omega)
  unfold Size at hn; omega

/-- Exact integer inner product, used only to state padding invariance. -/
def dot (a b : Nat -> Int) : Nat -> Int
  | 0 => 0
  | n + 1 => dot a b n + a n * b n

/-- Zero extension past a live length. -/
def zeroPad (a : Nat -> Int) (k i : Nat) : Int := if i < k then a i else 0

/-- Zero-padding both operands to any length at or past the live length
    changes nothing, however the vectors continue. -/
private theorem dot_zeroPad_of_le {a b : Nat -> Int} {k n : Nat} (h : k <= n) :
    dot (zeroPad a k) (zeroPad b k) n = dot a b k := by
  induction n with
  | zero =>
    have hk : k = 0 := by omega
    subst hk; rfl
  | succ n ih =>
    if hk : k = n + 1 then
      subst hk
      have hcongr : forall m, m <= n + 1 ->
          dot (zeroPad a (n + 1)) (zeroPad b (n + 1)) m = dot a b m := by
        intro m hm
        induction m with
        | zero => rfl
        | succ m ihm =>
          have hh := ihm (by omega)
          simp only [dot, hh, zeroPad, show m < n + 1 by omega, ite_true]
      exact hcongr (n + 1) (Nat.le_refl _)
    else
      have hh := ih (by omega)
      simp only [dot, hh, zeroPad, show Not (n < k) by omega, ite_false]
      omega

/-- Padding to the extracted 128 alignment preserves the exact inner product. -/
theorem dot_pad128 {a b : Nat -> Int} {k : Nat} (hk : Size ((k : Int))) :
    dot (zeroPad a k) (zeroPad b k) (pad128 (Int64.ofInt ((k : Int)))).toInt.toNat =
      dot a b k := by
  apply dot_zeroPad_of_le
  have h := (pad128_spec hk).1
  omega

/-! ## 6. The double-buffered dataloader slots -/

/-- Slot indices are exactly the two ping-pong buffers. -/
theorem ring_slot_iff {s : Int} (hs : alienInFix61 s) :
    ringSlotP (Int64.ofInt s) = true <-> s = 0 \/ s = 1 := by
  simp [ringSlotP, AlienNative.ml_recsys_serving_contracts_rsk_ring_slot_ok_p, aFx61Eq,
    i64_toInt hs]

/-- The next slot is exact, different, and still a real slot. -/
theorem ring_next_slot {s : Int} (hs : alienInFix61 s) (h : s = 0 \/ s = 1) :
    (ringNext (Int64.ofInt s)).toInt = 1 - s /\
      (ringNext (Int64.ofInt s)).toInt != s /\
      ringSlotP (ringNext (Int64.ofInt s)) = true := by
  have e : ringNext (Int64.ofInt s) = Int64.ofInt (1 - s) := by
    simp only [ringNext, AlienNative.ml_recsys_serving_contracts_rsk_ring_next_slot,
      fx_sub_i64 (fix_of_bounds (n := 1) (by omega) (by omega)) hs
        (fix_of_bounds (by omega) (by omega))]
  rw [e]
  have hf : alienInFix61 (1 - s) := fix_of_bounds (by omega) (by omega)
  simp only [i64_toInt hf, ring_slot_iff hf]
  cases h with
  | inl h => subst h; decide
  | inr h => subst h; decide

/-- Two advances return to the original slot, which is why reuse is two
    batches away and the compute-done wait below is the load-bearing guard. -/
theorem ring_next_twice {s : Int} (hs : alienInFix61 s) (h : s = 0 \/ s = 1) :
    (ringNext (ringNext (Int64.ofInt s))).toInt = s := by
  have e1 : ringNext (Int64.ofInt s) = Int64.ofInt (1 - s) := by
    simp only [ringNext, AlienNative.ml_recsys_serving_contracts_rsk_ring_next_slot,
      fx_sub_i64 (fix_of_bounds (n := 1) (by omega) (by omega)) hs
        (fix_of_bounds (by omega) (by omega))]
  have hf : alienInFix61 (1 - s) := fix_of_bounds (by omega) (by omega)
  rw [e1, (ring_next_slot hf (by omega)).1]
  omega

/-- The upload wait fires exactly when both streams exist and the slot is armed. -/
theorem ring_wait_iff {h2d cev : Int} {used : Bool} (hh : alienInFix61 h2d)
    (hc : alienInFix61 cev) :
    ringWaitP (Int64.ofInt h2d) (Int64.ofInt cev) used = true <->
      0 < h2d /\ 0 < cev /\ used = true := by
  simp [ringWaitP, AlienNative.ml_recsys_serving_contracts_rsk_ring_wait_p, aFx61Gt,
    i64_toInt hh, i64_toInt hc]

/-- An armed slot on live streams always waits before reuse, and an unarmed
    slot never pays for a wait it doesn't need. -/
theorem ring_wait_armed {h2d cev : Int} (hh : alienInFix61 h2d) (hc : alienInFix61 cev)
    (h1 : 0 < h2d) (h2 : 0 < cev) :
    ringWaitP (Int64.ofInt h2d) (Int64.ofInt cev) true = true /\
      ringWaitP (Int64.ofInt h2d) (Int64.ofInt cev) false = false := by
  have a := (ring_wait_iff hh hc (used := true))
  have b := (ring_wait_iff hh hc (used := false))
  constructor
  { exact a.mpr (And.intro h1 (And.intro h2 rfl)) }
  { cases hg : ringWaitP (Int64.ofInt h2d) (Int64.ofInt cev) false with
    | false => rfl
    | true => have hh2 := b.mp hg; simp at hh2 }

/-! ## Manual conditional AVal bridges

The extractor bridges most functions itself. Division and Boolean arguments
need a condition, so these six close the representation gap by hand. -/

/-- Literal fixnums used by the contracts. -/
private theorem fix_lit {n : Int} (h0 : -1000000000000 <= n) (h1 : n <= 1000000000000) :
    alienInFix61I64 (Int64.ofInt n) := i64_fix (fix_of_bounds h0 h1)

/-- Safe-product bridge; division only runs after the zero check in the source,
    and the conditional form here keeps that guard explicit. -/
theorem safe_mul_bridge [AValModel] {a b : Int64} (ha : alienInFix61I64 a)
    (hb : alienInFix61I64 b) :
    ml_recsys_serving_contracts_rsk_safe_mul_p (aOfI64 a) (aOfI64 b) =
      aOfBool (safeMulP a b) := by
  by_cases hz : b.toInt = 0
  { simp only [ml_recsys_serving_contracts_rsk_safe_mul_p, safeMulP,
      AlienNative.ml_recsys_serving_contracts_rsk_safe_mul_p,
      show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
      show AVal.int 2147483647 = aOfI64 (Int64.ofInt 2147483647) from rfl,
      aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true,
      aFxGe_aOfI64 a (Int64.ofInt 0) ha (fix_lit (by omega) (by omega)),
      aFxGe_aOfI64 b (Int64.ofInt 0) hb (fix_lit (by omega) (by omega)),
      aFxEq_aOfI64 b (Int64.ofInt 0) hb (fix_lit (by omega) (by omega)), aTruth_aOfBool]
    simp [aFx61Ge, aFx61Eq, hz, aOfBool] }
  { simp only [ml_recsys_serving_contracts_rsk_safe_mul_p, safeMulP,
      AlienNative.ml_recsys_serving_contracts_rsk_safe_mul_p,
      show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
      show AVal.int 2147483647 = aOfI64 (Int64.ofInt 2147483647) from rfl,
      aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true,
      aFxGe_aOfI64 a (Int64.ofInt 0) ha (fix_lit (by omega) (by omega)),
      aFxGe_aOfI64 b (Int64.ofInt 0) hb (fix_lit (by omega) (by omega)),
      aFxEq_aOfI64 b (Int64.ofInt 0) hb (fix_lit (by omega) (by omega)),
      aFxDiv_aOfI64 (Int64.ofInt 2147483647) b (fix_lit (by omega) (by omega)) hb hz,
      aFxLe_aOfI64 a (aFx61Div (Int64.ofInt 2147483647) b) ha (aFx61Div_inFix61 _ _), aTruth_aOfBool, aOfBool_and_ite,
      aOfBool_or_ite] }

/-- Tile-count bridge for a positive tile width. -/
theorem tile_count_bridge [AValModel] {a b : Int64} (ha : alienInFix61I64 a)
    (hb : alienInFix61I64 b) (h0 : Ne b.toInt 0) :
    ml_recsys_serving_contracts_rsk_tile_count (aOfI64 a) (aOfI64 b) =
      aOfI64 (tileCount a b) := by
  simp only [ml_recsys_serving_contracts_rsk_tile_count, tileCount,
    AlienNative.ml_recsys_serving_contracts_rsk_tile_count,
    show AVal.int 1 = aOfI64 (Int64.ofInt 1) from rfl,
    aFxSub_aOfI64 b (Int64.ofInt 1) hb (fix_lit (by omega) (by omega)),
    aFxAdd_aOfI64 a _ ha (aFx61Sub_inFix61 _ _),
    aFxDiv_aOfI64 _ b (aFx61Add_inFix61 _ _) hb h0,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true,
    aRet61_aOfI64 (aFx61Div_inFix61 _ _)]

/-- Alignment bridge. -/
theorem pad128_bridge [AValModel] {a : Int64} (ha : alienInFix61I64 a) :
    ml_recsys_serving_contracts_rsk_pad128 (aOfI64 a) = aOfI64 (pad128 a) := by
  simp only [ml_recsys_serving_contracts_rsk_pad128, pad128,
    AlienNative.ml_recsys_serving_contracts_rsk_pad128,
    show AVal.int 127 = aOfI64 (Int64.ofInt 127) from rfl,
    show AVal.int 128 = aOfI64 (Int64.ofInt 128) from rfl,
    aFxAdd_aOfI64 a (Int64.ofInt 127) ha (fix_lit (by omega) (by omega)),
    aFxDiv_aOfI64 _ (Int64.ofInt 128) (aFx61Add_inFix61 _ _)
      (fix_lit (by omega) (by omega)) (by decide),
    aFxMul_aOfI64 _ (Int64.ofInt 128) (aFx61Div_inFix61 _ _) (fix_lit (by omega) (by omega)),
    aIn61_aOfI64 ha, aGuard, ite_true, aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]

/-- Commit-fence bridge for its Boolean argument. -/
theorem reload_commit_bridge [AValModel] {d : Bool} {f e : Int64}
    (hf : alienInFix61I64 f) (he : alienInFix61I64 e) :
    ml_recsys_serving_contracts_rsk_reload_commit_ok_p (aOfBool d) (aOfI64 f) (aOfI64 e) =
      aOfBool (reloadCommitP d f e) := by
  cases d <;>
    simp only [ml_recsys_serving_contracts_rsk_reload_commit_ok_p, reloadCommitP,
      AlienNative.ml_recsys_serving_contracts_rsk_reload_commit_ok_p,
      show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
      aIn61_aOfI64 hf, aIn61_aOfI64 he, aGuard, ite_true,
      aFxEq_aOfI64 f (Int64.ofInt 0) hf (fix_lit (by omega) (by omega)),
      aFxGt_aOfI64 e (Int64.ofInt 0) he (fix_lit (by omega) (by omega)),
      aTruth_aOfBool, aOfBool_and_ite]
  simp

/-- Upload-wait bridge for its Boolean argument. -/
theorem ring_wait_bridge [AValModel] {h2d cev : Int64} {used : Bool}
    (hh : alienInFix61I64 h2d) (hc : alienInFix61I64 cev) :
    ml_recsys_serving_contracts_rsk_ring_wait_p (aOfI64 h2d) (aOfI64 cev) (aOfBool used) =
      aOfBool (ringWaitP h2d cev used) := by
  cases used <;>
    simp only [ml_recsys_serving_contracts_rsk_ring_wait_p, ringWaitP,
      AlienNative.ml_recsys_serving_contracts_rsk_ring_wait_p,
      show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
      aIn61_aOfI64 hh, aIn61_aOfI64 hc, aGuard, ite_true,
      aFxGt_aOfI64 h2d (Int64.ofInt 0) hh (fix_lit (by omega) (by omega)),
      aFxGt_aOfI64 cev (Int64.ofInt 0) hc (fix_lit (by omega) (by omega)),
      aTruth_aOfBool, aOfBool_and_ite]

/-- MXFP4 shape bridge; the element-count division runs only past the
    positive-block checks, so the bridge splits on a zero divisor. -/
theorem mx_shape_bridge [AValModel] {n k : Int64} {quant : Bool} (hn : alienInFix61I64 n)
    (hk : alienInFix61I64 k) :
    ml_recsys_serving_contracts_rsk_mx_shape_ok_p (aOfI64 n) (aOfI64 k) (aOfBool quant) =
      aOfBool (mxShapeP n k quant) := by
  by_cases hz : k.toInt = 0
  { simp only [ml_recsys_serving_contracts_rsk_mx_shape_ok_p, mxShapeP,
      AlienNative.ml_recsys_serving_contracts_rsk_mx_shape_ok_p,
      show AVal.int 1 = aOfI64 (Int64.ofInt 1) from rfl,
      show AVal.int 32 = aOfI64 (Int64.ofInt 32) from rfl,
      aIn61_aOfI64 hn, aIn61_aOfI64 hk, aGuard, ite_true,
      aFxGe_aOfI64 n (Int64.ofInt 1) hn (fix_lit (by omega) (by omega)),
      aFxGe_aOfI64 k (Int64.ofInt 32) hk (fix_lit (by omega) (by omega)),
      aTruth_aOfBool]
    simp [aFx61Ge, hz, aOfBool] }
  { simp only [ml_recsys_serving_contracts_rsk_mx_shape_ok_p, mxShapeP,
      AlienNative.ml_recsys_serving_contracts_rsk_mx_shape_ok_p,
      show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
      show AVal.int 1 = aOfI64 (Int64.ofInt 1) from rfl,
      show AVal.int 2 = aOfI64 (Int64.ofInt 2) from rfl,
      show AVal.int 7 = aOfI64 (Int64.ofInt 7) from rfl,
      show AVal.int 8 = aOfI64 (Int64.ofInt 8) from rfl,
      show AVal.int 32 = aOfI64 (Int64.ofInt 32) from rfl,
      show AVal.int 255 = aOfI64 (Int64.ofInt 255) from rfl,
      show AVal.int 256 = aOfI64 (Int64.ofInt 256) from rfl,
      show AVal.int 2147483647 = aOfI64 (Int64.ofInt 2147483647) from rfl,
      show AVal.int 1152921504606846975 = aOfI64 (Int64.ofInt 1152921504606846975) from rfl,
      aIn61_aOfI64 hn, aIn61_aOfI64 hk, aGuard, ite_true,
      aFxGe_aOfI64 n (Int64.ofInt 1) hn (fix_lit (by omega) (by omega)),
      aFxGe_aOfI64 k (Int64.ofInt 32) hk (fix_lit (by omega) (by omega)),
      aFxLe_aOfI64 n (Int64.ofInt 2147483647) hn (fix_lit (by omega) (by omega)),
      aFxLe_aOfI64 k (Int64.ofInt 2147483647) hk (fix_lit (by omega) (by omega)),
      aFxMod_aOfI64 k (Int64.ofInt 32) hk (fix_lit (by omega) (by omega)) (by decide),
      aFxEq_aOfI64 _ (Int64.ofInt 0) (aFx61Mod_inFix61 _ _) (fix_lit (by omega) (by omega)),
      aFxDiv_aOfI64 (Int64.ofInt 1152921504606846975) k
        (i64_fix (by unfold alienInFix61 aFxHalf; omega)) hk hz,
      aFxLe_aOfI64 n _ hn (aFx61Div_inFix61 _ _),
      aFxDiv_aOfI64 k (Int64.ofInt 32) hk (fix_lit (by omega) (by omega)) (by decide),
      aFxDiv_aOfI64 k (Int64.ofInt 2) hk (fix_lit (by omega) (by omega)) (by decide),
      aFxMul_aOfI64 n _ hn (aFx61Div_inFix61 _ _),
      aFxAdd_aOfI64 _ (Int64.ofInt 7) (aFx61Mul_inFix61 _ _) (fix_lit (by omega) (by omega)),
      aFxAdd_aOfI64 _ (Int64.ofInt 255) (aFx61Mul_inFix61 _ _) (fix_lit (by omega) (by omega)),
      aFxDiv_aOfI64 _ (Int64.ofInt 8) (aFx61Add_inFix61 _ _) (fix_lit (by omega) (by omega)) (by decide),
      aFxDiv_aOfI64 _ (Int64.ofInt 256) (aFx61Add_inFix61 _ _) (fix_lit (by omega) (by omega)) (by decide),
      aFxLe_aOfI64 _ (Int64.ofInt 2147483647) (aFx61Div_inFix61 _ _) (fix_lit (by omega) (by omega)),
      aTruth_aOfBool]
    cases quant <;> simp [aOfBool_and_ite] }

end RecSysServingKernelProofs
