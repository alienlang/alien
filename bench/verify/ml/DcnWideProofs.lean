-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/run_verify.aln
/- DCN-V2 launch geometry, after dispatch. The live caller is
   ml.cuda_dcn_tc_dyn/dcn-tc-dyn-plan-compile-params-only! (including the
   four-layer group and remainder); compile! and compile-ex! share the wide
   forward and compile-ex! also consumes eight-warp prep. dcn_wide_roots.txt
   selects helpers from cuda_dcn_tc_wide, cuda_dcn_tc_bwd, cuda_dcn_tc_dw
   and cuda_attn_util. We do not prove dispatch, PTX, the static GEMM path,
   LT fallback or GPU behavior. The plan gate checks concrete caller wiring.

   Dim is the positive 30-bit index domain. Split-K resource theorems use
   the caller's <= 64 output tiles and K >= 256. No claim about the emitted
   instruction sequence follows from the arithmetic bounds on coordinates.
   Bridges cover signed fixnums, not just well-shaped plans. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import DcnWideExtracted

namespace DcnWideProofs
open AlienPrelude AlienTypedPrelude AlienSimp DcnWideExtracted

-- Representation adapters, with no launch decisions or indexing arithmetic.
abbrev Dim (x : Int) := 1 <= x /\ x <= 1073741823
abbrev box := Int64.ofInt
abbrev tiles (a b : Int) := (AlienNative.ml_cuda_attn_util_ceil_div (box a) (box b)).toInt
abbrev wide (b d : Int) := (AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x (box b) (box d)).toInt
abbrev threads := AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_block.toInt
abbrev zeroX (d : Int) := (AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x (box d)).toInt
abbrev zeroBlock := AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_block.toInt
abbrev prepX (d : Int) := (AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x (box d)).toInt
abbrev prepY (b d : Int) := (AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y (box b) (box d)).toInt
abbrev dwX (m n : Int) := (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x (box m) (box n)).toInt
abbrev splits (m n k : Int) := (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits (box m) (box n) (box k)).toInt
abbrev dwY (m n k : Int) := (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y (box m) (box n) (box k)).toInt
abbrev dwBlock := AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_block.toInt
abbrev dwBytes := AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_smem_bytes.toInt
abbrev space (m n k : Int) := (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems (box m) (box n) (box k)).toInt
abbrev red (m n : Int) := (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x (box m) (box n)).toInt

private theorem unbox {n : Int} (h : alienInFix61 n) : (box n).toInt = n := by
  apply alien_i64_ofInt_toInt <;> unfold alienInFix61 aFxHalf at h <;> omega

private theorem quotient {a b : Int64} (ha : 0 <= a.toInt) (hb : 0 < b.toInt)
    (hh : a.toInt < aFxHalf) : (aFx61Div a b).toInt = a.toInt / b.toInt := by
  have hl := Int.ediv_nonneg ha (Int.le_of_lt hb)
  have hu := Int.ediv_le_self b.toInt ha
  have eq : Int.fdiv a.toInt b.toInt = a.toInt / b.toInt := by
    rw [Int.fdiv_eq_ediv]; simp [Int.le_of_lt hb]
  rw [aFx61Div, aFx61OfInt_toInt, eq, alien_fxWrap_of_bounds (by unfold alienInFix61; omega)]

private theorem dim_box {n : Int} (h : Dim n) : (box n).toInt = n := by
  apply unbox; unfold Dim at h; alien_bounds

private theorem tiles_exact (a b : Int) (ha : Dim a) (hb : Dim b) :
    tiles a b = (a + b - 1) / b := by
  have e : (aFx61Add (box a) (aFx61Sub (box b) (box 1))).toInt = a + b - 1 := by
    unfold Dim at ha hb
    simp only [aFx61Add, aFx61Sub, aFx61OfInt_toInt, aFxAddInt, aFxSubInt, dim_box ha, dim_box hb,
      show (box 1).toInt = 1 by decide, alien_fxWrap_idemp]
    simp only [alien_fxWrap_of_bounds (n := a) (by alien_bounds), alien_fxWrap_of_bounds (n := b) (by alien_bounds),
      alien_fxWrap_of_bounds (n := 1) (by alien_bounds), alien_fxWrap_of_bounds (n := b - 1) (by alien_bounds),
      alien_fxWrap_of_bounds (n := a + (b - 1)) (by alien_bounds)]; omega
  unfold tiles AlienNative.ml_cuda_attn_util_ceil_div
  have eb := dim_box hb
  unfold Dim at ha hb
  unfold box at e eb |-
  rw [quotient (by omega) (by omega) (by unfold aFxHalf; omega), e, eb]

/-! ## Wide forward and fused gradient tiles -/

private theorem product {a b : Int64} (ha : Dim a.toInt) (hb : Dim b.toInt) :
    (aFx61Mul a b).toInt = a.toInt * b.toInt := by
  have lo := Int.mul_nonneg (show 0 <= a.toInt by omega) (show 0 <= b.toInt by omega)
  have hi := Int.mul_le_mul ha.2 hb.2 (by omega) (by omega)
  simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt,
    alien_fxWrap_of_bounds (n := a.toInt) (by alien_bounds), alien_fxWrap_of_bounds (n := b.toInt) (by alien_bounds),
    alien_fxWrap_of_bounds (n := a.toInt * b.toInt) (by alien_bounds)]

theorem wide_exact (b d : Int) (hb : Dim b) (hd : Dim d) :
    wide b d = (b + 63) / 64 * ((d + 127) / 128) := by
  have x := tiles_exact b 64 hb (by decide); have y := tiles_exact d 128 hd (by decide)
  unfold tiles box at x y
  unfold wide box AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x
  rw [product (by unfold Dim; omega) (by unfold Dim; omega), x, y]; congr 1 <;> omega

theorem wide_capacity (b d : Int) (hb : Dim b) (hd : Dim d) :
    b * d <= wide b d * 8192 /\ wide b d * 8192 <= (b + 63) * (d + 127) := by
  rw [wide_exact b d hb hd]
  have := Int.mul_le_mul (show b <= (b+63)/64 * 64 by omega) (show d <= (d+127)/128 * 128 by omega) (by omega) (by omega)
  have := Int.mul_le_mul (show (b+63)/64 * 64 <= b+63 by omega) (show (d+127)/128 * 128 <= d+127 by omega) (by omega) (by omega)
  grind

theorem wide_launch (b d : Int) (hb : Dim b) (hd : Dim d) (h : b*d <= 1073741823) :
    1 <= wide b d /\ wide b d <= b*d /\ wide b d <= 1073741823 := by
  rw [wide_exact b d hb hd]
  have := Int.mul_pos (show 0 < (b+63)/64 by omega) (show 0 < (d+127)/128 by omega)
  have := Int.mul_le_mul (show (b+63)/64 <= b by omega) (show (d+127)/128 <= d by omega) (by omega) (by omega); omega

-- Flattening is a cardinality witness, not a claim about the PTX swizzle.
theorem wide_owner (b d i j : Int) (hb : Dim b) (hd : Dim d) (hi : 0 <= i /\ i < b) (hj : 0 <= j /\ j < d) :
    0 <= i/64 * ((d+127)/128) + j/128 /\ i/64 * ((d+127)/128) + j/128 < wide b d := by
  rw [wide_exact b d hb hd]
  have := Int.mul_nonneg (show 0 <= i/64 by omega) (show 0 <= (d+127)/128 by omega)
  have t := Int.mul_le_mul_of_nonneg_right (show i/64+1 <= (b+63)/64 by omega) (show 0 <= (d+127)/128 by omega)
  rw [Int.add_mul, Int.one_mul] at t; omega

theorem wide_batch_growth (b d k : Int) (hb : Dim b) (hd : Dim d) (hs : Dim (b+64*k)) :
    wide (b+64*k) d - wide b d = k * ((d+127)/128) := by
  rw [wide_exact _ _ hs hd, wide_exact _ _ hb hd, <- Int.sub_mul]; congr 1; omega

theorem wide_merge (a b d : Int) (ha : Dim a) (hb : Dim b) (hd : Dim d) (hs : Dim (a+b)) :
    wide a d + wide b d - wide (a+b) d =
      if 0 < a%64 /\ 0 < b%64 /\ a%64 + b%64 <= 64 then (d+127)/128 else 0 := by
  rw [wide_exact _ _ ha hd, wide_exact _ _ hb hd, wide_exact _ _ hs hd, <- Int.add_mul, <- Int.sub_mul]
  split
  next => rw [show (a+63)/64+(b+63)/64-(a+b+63)/64 = 1 by omega, Int.one_mul]
  next => rw [show (a+63)/64+(b+63)/64-(a+b+63)/64 = 0 by omega, Int.zero_mul]

theorem wide_balance (b d : Int) (hb : Dim b) (hd : Dim d) :
    2 * (((b+127)/128) * ((d+127)/128)) - wide b d =
      if 0 < b%128 /\ b%128 <= 64 then (d+127)/128 else 0 := by
  rw [wide_exact b d hb hd, <- Int.mul_assoc, <- Int.sub_mul]; split
  next => rw [show 2*((b+127)/128)-(b+63)/64 = 1 by omega, Int.one_mul]
  next => rw [show 2*((b+127)/128)-(b+63)/64 = 0 by omega, Int.zero_mul]

theorem wide_warps (r c lane : Int) (hr : 0 <= r) (hc : 0 <= c /\ c < 2) (hl : 0 <= lane /\ lane < 32) :
    (32 * (2*r+c) + lane < threads <-> r < 2) /\
    (32 * (2*r+c) + lane) / 64 = r /\ (32 * (2*r+c) + lane) / 32 % 2 = c := by
  rw [show threads = 128 by decide]; omega

/-! ## Zeroing: four f32 values per thread or scalar passes. -/

theorem zero_exact (d : Int) (hd : Dim d) :
    zeroX d = (d + 511) / 512 := by
  change tiles d 512 = _; rw [tiles_exact _ _ hd (by decide)]; omega

theorem zero_tail (d : Int) (hd : Dim d) :
    1 <= d - 512*(zeroX d-1) /\ d - 512*(zeroX d-1) <= 512 /\
    (512*zeroX d = d <-> d%512 = 0) := by
  rw [zero_exact d hd]; omega

theorem zero_vector (d j : Int) (hd : Dim d) (ha : d%4 = 0) (hj : 0 <= j /\ j < d) :
    j/512 < zeroX d /\ j%512/4 < zeroBlock /\ 4*(j/4)+3 < d /\
    512*(j/512) + 4*(j%512/4) + j%4 = j := by
  rw [zero_exact d hd, show zeroBlock = 128 by decide]; omega

theorem zero_scalar (d j : Int) (hd : Dim d) (hj : 0 <= j /\ j < d) :
    j/512 < zeroX d /\ j%512/zeroBlock < 4 /\
    512*(j/512) + zeroBlock*(j%512/zeroBlock) + j%zeroBlock = j := by
  rw [zero_exact d hd, show zeroBlock = 128 by decide]; omega

theorem zero_address (d c i : Int) (hd : Dim d) (hc : 0 <= c) (hi : 0 <= i /\ i < zeroBlock) :
    c < zeroX d <-> c*512 < d /\ 0 <= c*512 + 4*i /\ 4*(c*512 + 4*i) + 15 < 4294967296 := by
  rw [zero_exact d hd]; rw [show zeroBlock = 128 by decide] at hi; omega

theorem zero_growth (d n : Int) (hd : Dim d) (hs : Dim (d+n)) :
    n/512 <= zeroX (d+n) - zeroX d /\ zeroX (d+n) - zeroX d <= (n+511)/512 := by
  rw [zero_exact d hd, zero_exact _ hs]; omega

/-! ## Eight-warp backward preparation -/

theorem prep_columns (d : Int) (hd : Dim d) :
    prepX d = (d+255)/256 := by
  have h := tiles_exact d 256 hd (by decide); unfold tiles box at h
  simp only [prepX, box, AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x, aFx61Lt,
    decide_eq_true_eq, h, show (Int64.ofInt 1).toInt = 1 by decide]
  split <;> rw [unbox (by alien_bounds)] <;> omega

theorem prep_vector (d j : Int) (hd : Dim d) (ha : d%8 = 0) (hj : 0 <= j /\ j < d) :
    j/256 < prepX d /\ j%256/8 < 32 /\ 8*(j/8)+7 < d /\
    256*(j/256)+8*(j%256/8)+j%8 = j := by
  rw [prep_columns d hd]; omega

theorem prep_padding (d c : Int) (hd : Dim d) (hc : 0 <= c /\ c < prepX d) :
    256*c < d /\ 256*c + 255 < 1073741824 /\ (256*c + 256 < d <-> c+1 < prepX d) := by
  rw [prep_columns d hd] at hc |-; omega

theorem prep_zero_packing (d : Int) (hd : Dim d) :
    2*zeroX d - prepX d = if 0 < d%512 /\ d%512 <= 256 then 1 else 0 := by
  rw [prep_columns d hd, zero_exact d hd]; split <;> omega

theorem prep_wide_packing (b d : Int) (hb : Dim b) (hd : Dim d) :
    wide b d = ((b+63)/64) * (2*prepX d - (if 0 < d%256 /\ d%256 <= 128 then 1 else 0)) := by
  rw [wide_exact b d hb hd, prep_columns d hd]; congr 1; split <;> omega

private theorem clip {b s c : Int} (hb : Dim b) (hs : Dim s) (hc : Dim c) :
    (box (if aFx61Gt (AlienNative.ml_cuda_attn_util_ceil_div (box b) (box s)) (box c) then c else
      if aFx61Lt (AlienNative.ml_cuda_attn_util_ceil_div (box b) (box s)) (box 1) then 1 else tiles b s)).toInt =
    min c ((b+(s-1))/s) := by
  rw [show b+(s-1) = b+s-1 by omega]
  have h := tiles_exact b s hb hs
  have lo := (Int.le_ediv_iff_mul_le (show 0 < s by omega)).mpr (show 1*s <= b+s-1 by omega)
  have hi := Int.ediv_le_self s (show 0 <= b+s-1 by omega)
  unfold tiles at h |-
  simp only [aFx61Gt, aFx61Lt, h, dim_box hc, show (box 1).toInt = 1 by decide, decide_eq_true_eq, Int.min_def]
  split
  next => rw [dim_box hc]; split <;> omega
  next => split
          next => omega
          next => rw [unbox (by alien_bounds)]; split <;> omega

theorem prep_rows (b d : Int) (hb : Dim b) (hd : Dim d) :
    prepY b d = if d >= 2048 then min 16 ((b+63)/64) else
      if d >= 1024 then min (if b >= 4096 then 28 else 14) ((b+127)/128) else
      min (if d >= 512 /\ b >= 4096 then 54 else 16) ((b+31)/32) := by
  simp only [prepY, AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y, aFx61Ge, Bool.and_eq_true,
    decide_eq_true_eq, dim_box hb, dim_box hd, show (box 2048).toInt = 2048 by decide,
    show (box 1024).toInt = 1024 by decide, show (box 512).toInt = 512 by decide, show (box 4096).toInt = 4096 by decide]
  by_cases hx : d >= 2048
  next => simp only [hx, ite_true]; exact clip hb (s := 64) (by decide) (c := 16) (by decide)
  simp only [hx, ite_false]
  by_cases hy : d >= 1024
  next =>
    simp only [hy, true_and, ite_true]; split
    next => exact clip hb (s := 128) (by decide) (c := 28) (by decide)
    next => exact clip hb (s := 128) (by decide) (c := 14) (by decide)
  simp only [hy, false_and, ite_false]; split
  next => exact clip hb (s := 32) (by decide) (c := 54) (by decide)
  next => exact clip hb (s := 32) (by decide) (c := 16) (by decide)

theorem prep_limits (b d : Int) (hb : Dim b) (hd : Dim d) :
    1 <= prepY b d /\ prepY b d <= 54 /\ prepY b d <= b /\
    (prepY b d = 54 <-> 4096 <= b /\ 512 <= d /\ d < 1024) := by
  rw [prep_rows b d hb hd]; simp only [Int.min_def]; repeat' split <;> omega

theorem prep_grid_budget (b d : Int) (hb : Dim b) (hd : Dim d) (hs : d <= 32767) :
    1 <= prepX d * prepY b d /\ prepX d * prepY b d <= 2048 := by
  have h := prep_limits b d hb hd
  rw [prep_columns d hd]
  have := Int.mul_pos (show 0 < (d+255)/256 by omega) (show 0 < prepY b d by omega)
  by_cases hw : d >= 2048
  next =>
    have he := prep_rows b d hb hd; rw [ite_eq_left hw, Int.min_def] at he
    have := Int.mul_le_mul (show (d+255)/256 <= 128 by omega) (show prepY b d <= 16 by split at he <;> omega) (by omega) (by omega)
    omega
  next => have := Int.mul_le_mul (show (d+255)/256 <= 8 by omega) h.2.1 (by omega) (by omega); omega

theorem prep_threshold (d : Int) (hd : Dim d) :
    prepY 4096 d - prepY 4095 d = if 512 <= d /\ d < 1024 then 38 else if 1024 <= d /\ d < 2048 then 14 else 0 := by
  rw [prep_rows _ _ (by decide) hd, prep_rows _ _ (by decide) hd]
  simp only [show (4096 : Int) >= 4096 by decide, show Not ((4095 : Int) >= 4096) by decide, and_true, and_false, ite_true, ite_false]
  repeat' split <;> first | decide | omega

theorem prep_wide_stride (b d : Int) (hb : Dim b) (hd : Dim d) (hw : 2048 <= d) :
    64*(prepY b d-1) < b /\ (b <= 64*prepY b d <-> b <= 1024) := by
  rw [prep_rows b d hb hd, ite_eq_left hw, Int.min_def]; split <;> omega

theorem prep_mid_saturation (b d : Int) (hb : Dim b) (hd : Dim d) (hw : 1024 <= d /\ d < 2048) :
    (prepY b d = 14 <-> 1664 < b /\ b < 4096) /\ (prepY b d > 14 <-> 4096 <= b) := by
  rw [prep_rows b d hb hd, ite_eq_right (by omega), ite_eq_left hw.1, Int.min_def]; repeat' split <;> omega

theorem prep_monotone (b c d : Int) (hb : Dim b) (hc : Dim c) (hd : Dim d) (h : b <= c) :
    prepY b d <= prepY c d := by
  rw [prep_rows b d hb hd, prep_rows c d hc hd]; simp only [Int.min_def]; repeat' split <;> omega

theorem prep_chunk (b d : Int) (hb : Dim b) (hd : Dim d) :
    1 <= tiles b (prepY b d) /\ tiles b (prepY b d) <= b /\
    b <= tiles b (prepY b d) * prepY b d /\ tiles b (prepY b d) * prepY b d <= b+53 := by
  have h := prep_limits b d hb hd
  rw [tiles_exact _ _ hb (by unfold Dim; omega)]
  generalize prepY b d = y at *
  have e := Int.ediv_mul_add_emod (b+y-1) y
  have := Int.emod_nonneg (b+y-1) (show Ne y 0 by omega)
  have := Int.emod_lt_of_pos (b+y-1) (show 0 < y by omega)
  have := (Int.le_ediv_iff_mul_le (show 0 < y by omega)).mpr (show 1*y <= b+y-1 by omega)
  have hl := Int.mul_le_mul_of_nonneg_left (show 1 <= y by omega) (show 0 <= b by omega)
  have hu := Int.mul_le_mul_of_nonneg_left (show 1 <= y by omega) (show 0 <= b-1 by omega)
  rw [Int.sub_mul, Int.one_mul] at hu
  have ht := Int.ediv_lt_of_lt_mul (show 0 < y by omega) (show b+y-1 < (b+1)*y by rw [Int.add_mul, Int.one_mul]; omega)
  omega

theorem prep_partition (b d i : Int) (hb : Dim b) (hd : Dim d) (hi : 0 <= i /\ i < b) :
    0 <= i / tiles b (prepY b d) /\ i / tiles b (prepY b d) < prepY b d /\ i / tiles b (prepY b d) < 54 /\
    i / tiles b (prepY b d) * tiles b (prepY b d) + i % tiles b (prepY b d) = i := by
  have h := prep_chunk b d hb hd; have := prep_limits b d hb hd
  generalize tiles b (prepY b d) = t at *
  rw [Int.mul_comm t] at h
  have := Int.ediv_nonneg hi.1 (show 0 <= t by omega)
  have := Int.ediv_lt_of_lt_mul (show 0 < t by omega) (show i < prepY b d * t by omega)
  rw [Int.ediv_mul_add_emod]; omega

/-! ## Weight gradients. Only the grid size is shared with wide forward.
    Split-K balances a target of 96 CTAs against four K tiles per slice. -/

theorem dw_layout (m n : Int) (hm : Dim m) (hn : Dim n) :
    dwX m n = wide m n /\ dwX m n = ((m+63)/64) * ((n+127)/128) := by
  exact .intro rfl (wide_exact m n hm hn)

theorem dw_square_limit (d : Int) (hd : Dim d) :
    dwX d d <= 64 <-> d <= 640 := by
  rw [(dw_layout d d hd hd).2]
  by_cases h : d <= 640
  next => have := Int.mul_le_mul (show (d+63)/64 <= 10 by omega) (show (d+127)/128 <= 5 by omega) (by omega) (by omega); omega
  next => have := Int.mul_le_mul (show 11 <= (d+63)/64 by omega) (show 6 <= (d+127)/128 by omega) (by omega) (by omega); omega

theorem dw_rows (m n i : Int) (hm : Dim m) (hn : Dim n) :
    i < dwX m n <-> 64 * (i / ((n+127)/128)) < m /\ 128 * (i % ((n+127)/128)) < n := by
  rw [(dw_layout _ _ hm hn).2]
  have h : 0 < (n+127)/128 := by omega
  have := Int.emod_lt_of_pos i h
  rw [<- Int.ediv_lt_iff_lt_mul h]; omega

theorem dw_threads (i j : Int) (hi : 0 <= i /\ i < 64) (hj : 0 <= j /\ j < 128) :
    (128*i+j)/64 < dwBlock /\ ((128*i+j)/64)/32 = i/16 /\ (128*i+j)%64 = j%64 := by
  rw [show dwBlock = 128 by decide]; omega

theorem dw_stage (stage off : Int) (hs : 0 <= stage) (ho : 0 <= off /\ off < 24576) :
    (stage*24576+off < dwBytes <-> stage < 3) /\
    (stage*24576+off)/24576 = stage /\ (stage*24576+off)%24576 = off := by
  rw [show dwBytes = 73728 by decide]; omega

private theorem want_eq (x : Int64) (hx : 1 <= x.toInt /\ x.toInt <= 64) :
    (AlienNative.ml_cuda_attn_util_ceil_div (box 96) x).toInt = (95+x.toInt)/x.toInt := by
  have h := tiles_exact 96 x.toInt (by decide) (by unfold Dim; omega)
  unfold tiles box at h
  rw [Int64.ofInt_toInt, show 96+x.toInt-1 = 95+x.toInt by omega] at h; exact h

private theorem budget_eq (k : Int) (hk : Dim k) :
    (aFx61Div (AlienNative.ml_cuda_attn_util_ceil_div (box k) (box 64)) (box 4)).toInt = (k+63)/256 := by
  have h := tiles_exact k 64 hk (by decide); unfold tiles at h
  have f : (box 4).toInt = 4 := by decide
  rw [quotient (by omega) (by omega) (by unfold aFxHalf; omega), h, f]; omega

theorem split_exact (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    splits m n k = min 16 (min ((k+63)/256) ((95+dwX m n)/dwX m n)) := by
  have hw := want_eq (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x (box m) (box n)) ht
  have hb := budget_eq k (by unfold Dim; omega)
  unfold dwX AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x at ht hw |-
  simp only [splits, AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits, aFx61Le, aFx61Ge,
    Bool.or_eq_true, decide_eq_true_eq, hb, show (box 0).toInt = 0 by decide,
    show (box 96).toInt = 96 by decide, show (box 1).toInt = 1 by decide]
  generalize (aFx61Mul _ _) = t at ht hw |-
  have hl := (Int.le_ediv_iff_mul_le (show 0 < t.toInt by omega)).mpr (show 1*t.toInt <= 95+t.toInt by omega)
  have hu := Int.ediv_le_self t.toInt (show 0 <= 95+t.toInt by omega)
  split
  next => rw [show (box 1).toInt = 1 by decide]; simp only [Int.min_def]; repeat' split <;> omega
  next =>
    simp only [aFx61Lt, aFx61Gt, hw, hb, decide_eq_true_eq, show (box 16).toInt = 16 by decide,
      show (box 1).toInt = 1 by decide]
    unfold box at hw hb |-
    split <;> split
    all_goals first | rw [show (box 16).toInt = 16 by decide] | split <;> rw [unbox (by alien_bounds)]
    all_goals simp only [Int.min_def]
    all_goals (repeat' split) <;> omega

theorem split_threshold (m n k s : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    s <= splits m n k <-> s <= 16 /\ 256*s <= k+63 /\ (s-1)*dwX m n < 96 := by
  rw [split_exact m n k ht hk, Int.le_min, Int.le_min, Int.le_ediv_iff_mul_le (show 0 < dwX m n by omega),
    Int.sub_mul, Int.one_mul]; omega

theorem split_bounds (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    1 <= splits m n k /\ splits m n k <= 16 /\ 4*splits m n k <= (k+63)/64 := by
  have := (split_threshold m n k (splits m n k) ht hk).mp (Int.le_refl _)
  exact .intro ((split_threshold m n k 1 ht hk).mpr (by simp; omega)) (by omega)

theorem split_direct (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    splits m n k = 1 <-> k <= 448 := by
  have := split_bounds m n k ht hk; have h := split_threshold m n k 2 ht hk
  rw [show (2 : Int)-1 = 1 by decide, Int.one_mul] at h; omega

theorem split_saturation (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    splits m n k = 16 <-> 4033 <= k /\ dwX m n <= 6 := by
  have := split_bounds m n k ht hk; have := split_threshold m n k 16 ht hk; omega

theorem split_growth (m n a b : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64)
    (ha : 256 <= a /\ a <= 1073741823) (hb : a <= b /\ b <= 1073741823) :
    0 <= splits m n b - splits m n a /\ splits m n b - splits m n a <= (b+63)/256 - (a+63)/256 := by
  rw [split_exact m n a ht ha, split_exact m n b ht (by omega)]; simp only [Int.min_def]; repeat' split <;> omega

theorem split_occupancy (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    splits m n k * dwX m n < 96 + dwX m n /\
    (splits m n k * dwX m n < 96 -> splits m n k = 16 \/ 4*(splits m n k+1) > (k+63)/64) := by
  have h := (split_threshold m n k (splits m n k) ht hk).mp (Int.le_refl _)
  rw [Int.sub_mul, Int.one_mul] at h
  have h' := split_threshold m n k (splits m n k+1) ht hk
  rw [Int.add_sub_cancel] at h'; omega

theorem dw_reduction_gate (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    dwY m n k = splits m n k /\ (dwY m n k > 1 <-> 449 <= k) := by
  refine .intro rfl ?_; change splits m n k > 1 <-> _
  have := split_bounds m n k ht hk; have := split_direct m n k ht hk; omega

theorem dw_four_budget (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    4 <= 4 * dwX m n * dwY m n k /\ 4 * dwX m n * dwY m n k <= 636 /\
    4 * dwY m n k <= (k+63)/64 := by
  rw [(dw_reduction_gate _ _ _ ht hk).1]
  have := split_bounds m n k ht hk; have := split_occupancy m n k ht hk
  have := Int.mul_pos (show 0 < splits m n k by omega) (show 0 < dwX m n by omega)
  rw [Int.mul_assoc, Int.mul_comm (dwX m n)]; omega

/-! ## Split scratch and deterministic reduction -/

theorem space_exact (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    space m n k = if k <= 448 then 1 else dwX m n * splits m n k * 8192 := by
  have h := split_bounds m n k ht hk; have he := split_direct m n k ht hk
  have lo := Int.mul_pos (show 0 < dwX m n by omega) (show 0 < splits m n k by omega)
  have hi := Int.mul_le_mul ht.2 h.2.1 (by omega) (by omega)
  have p : (aFx61Mul (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x (box m) (box n))
    (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits (box m) (box n) (box k))).toInt = dwX m n * splits m n k :=
    product (show Dim (dwX m n) by unfold Dim; omega) (show Dim (splits m n k) by unfold Dim; omega)
  simp only [space, AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems, aFx61Le, decide_eq_true_eq,
    show (box 1).toInt = 1 by decide]
  unfold splits at *
  split
  next => rw [ite_eq_left (by omega)]; decide
  next => rw [ite_eq_right (by omega), Int64.ofInt_toInt, product (by unfold Dim; omega) (by decide),
            p, show (box 8192).toInt = 8192 by decide]

theorem space_budget (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 256 <= k /\ k <= 1073741823) :
    1 <= space m n k /\ 4 * space m n k <= 5210112 /\ (space m n k % 8192 = 0 <-> 449 <= k) := by
  have := split_occupancy m n k ht hk; have := split_bounds m n k ht hk
  have := Int.mul_pos (show 0 < splits m n k by omega) (show 0 < dwX m n by omega)
  rw [space_exact _ _ _ ht hk, Int.mul_comm (dwX m n)]; split <;> omega

theorem space_slot (m n k t s j : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 449 <= k /\ k <= 1073741823)
    (hi : 0 <= t /\ t < dwX m n) (hs : 0 <= s /\ s < dwY m n k) (hj : 0 <= j /\ j < 8192) :
    0 <= (t*dwY m n k+s)*8192+j /\ (t*dwY m n k+s)*8192+j < space m n k := by
  have h : 256 <= k /\ k <= 1073741823 := by omega
  rw [space_exact _ _ _ ht h, ite_eq_right (by omega), <- (dw_reduction_gate m n k ht h).1]
  have := Int.mul_nonneg hi.1 (show 0 <= dwY m n k by omega)
  have e := Int.mul_le_mul_of_nonneg_right (show t+1 <= dwX m n by omega) (show 0 <= dwY m n k by omega)
  rw [Int.add_mul, Int.one_mul] at e; omega

theorem space_inverse (m n k i : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 449 <= k /\ k <= 1073741823) :
    i < space m n k <-> i/8192/dwY m n k < dwX m n /\
    (i/8192/dwY m n k * dwY m n k + i/8192%dwY m n k)*8192+i%8192 = i := by
  have h : 256 <= k /\ k <= 1073741823 := by omega
  have := (dw_reduction_gate m n k ht h).2.mpr (by omega)
  rw [space_exact _ _ _ ht h, ite_eq_right (by omega), <- (dw_reduction_gate m n k ht h).1,
    Int.ediv_mul_add_emod, Int.ediv_mul_add_emod, Int.ediv_lt_iff_lt_mul (by omega)]; omega

theorem red_layout (m n : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) :
    red m n = 8 * dwX m n /\ 8 <= red m n /\ red m n <= 512 := by
  unfold red AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x
  rw [product (show Dim (dwX m n) by unfold Dim; omega) (by decide), show (box 8).toInt = 8 by decide]
  unfold dwX; unfold dwX at ht; omega

theorem red_partition (m n i : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) :
    i < red m n <-> i/8 < dwX m n /\ (i/8)*8+i%8 = i /\ i%8*1024+1023 < 8192 := by
  have := red_layout m n ht; omega

theorem red_work (m n k : Int) (ht : 1 <= dwX m n /\ dwX m n <= 64) (hk : 449 <= k /\ k <= 1073741823) :
    red m n * dwBlock * 8 * dwY m n k = space m n k := by
  have h : 256 <= k /\ k <= 1073741823 := by omega
  rw [space_exact _ _ _ ht h, ite_eq_right (by omega), (dw_reduction_gate _ _ _ ht h).1,
    (red_layout m n ht).1, show dwBlock = 128 by decide]; grind

private theorem literal {n : Int} (h : 0 <= n /\ n <= 1073741823) : alienInFix61I64 (box n) := by
  unfold alienInFix61I64; rw [unbox (by alien_bounds)]; alien_bounds

private theorem tile_fix (a b : Int64) : alienInFix61I64 (AlienNative.ml_cuda_attn_util_ceil_div a b) :=
  aFx61Div_inFix61 _ _

private theorem tiles_bridge [AValModel] (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) (hz : Ne b.toInt 0) :
    ml_cuda_attn_util_ceil_div (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.ml_cuda_attn_util_ceil_div a b) := by
  simp only [ml_cuda_attn_util_ceil_div, AlienNative.ml_cuda_attn_util_ceil_div,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true, show AVal.int 1 = aOfI64 (box 1) from rfl,
    aFxSub_aOfI64 b _ hb (literal (n := 1) (by decide)), aFxAdd_aOfI64 a _ ha (aFx61Sub_inFix61 _ _),
    aFxDiv_aOfI64 _ b (aFx61Add_inFix61 _ _) hb hz, aRet61_aOfI64 (aFx61Div_inFix61 _ _)]

theorem wide_bridge [AValModel] (m n : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x (aOfI64 m) (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x m n) := by
  simp only [ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x, AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_grid_x,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 64 = aOfI64 (box 64) from rfl,
    show AVal.int 128 = aOfI64 (box 128) from rfl, tiles_bridge m _ hm (literal (n := 64) (by decide)) (by decide),
    tiles_bridge n _ hn (literal (n := 128) (by decide)) (by decide), aFxMul_aOfI64 _ _ (tile_fix _ _) (tile_fix _ _),
    aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]

theorem zero_bridge [AValModel] (d : Int64) (hd : alienInFix61I64 d) :
    ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x (aOfI64 d) = aOfI64 (AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x d) := by
  simp only [ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x, AlienNative.ml_cuda_dcn_tc_wide_dcn_tc_wide_zero_db_grid_x,
    aIn61_aOfI64 hd, aGuard, ite_true, show AVal.int 512 = aOfI64 (box 512) from rfl,
    tiles_bridge d _ hd (literal (n := 512) (by decide)) (by decide), aRet61_aOfI64 (tile_fix _ _)]

theorem prep_x_bridge [AValModel] (d : Int64) (hd : alienInFix61I64 d) :
    ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x (aOfI64 d) = aOfI64 (AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x d) := by
  have one := literal (n := 1) (by decide)
  simp only [ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x, AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_x,
    aIn61_aOfI64 hd, aGuard, ite_true, show AVal.int 256 = aOfI64 (box 256) from rfl, show AVal.int 1 = aOfI64 (box 1) from rfl,
    tiles_bridge d _ hd (literal (n := 256) (by decide)) (by decide), aFxLt_aOfI64 _ _ (tile_fix _ _) one,
    aTruth_aOfBool, aRet61_ite, aOfI64_ofInt_ite, Int64.ofInt_toInt, aRet61_aOfI64 one, aRet61_aOfI64 (tile_fix _ _)]

theorem dw_x_bridge [AValModel] (m n : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x (aOfI64 m) (aOfI64 n) =
    aOfI64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x m n) := by
  exact wide_bridge m n hm hn

private theorem x_fix (m n : Int64) : alienInFix61I64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x m n) :=
  aFx61Mul_inFix61 _ _

theorem red_bridge [AValModel] (m n : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x (aOfI64 m) (aOfI64 n) =
    aOfI64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x m n) := by
  simp only [ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x, AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_red_grid_x,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 8 = aOfI64 (box 8) from rfl,
    dw_x_bridge m n hm hn, aFxMul_aOfI64 _ _ (x_fix m n) (literal (n := 8) (by decide)), aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]

-- Factor out the final clamp without assuming a nonnegative input.
private theorem clamp_bridge [AValModel] (g cap : Int64) (hg : alienInFix61I64 g) (hc : alienInFix61I64 cap) :
    aRet61 (if aTruth (aFxGt (aOfI64 g) (aOfI64 cap)) then aOfI64 cap else
      if aTruth (aFxLt (aOfI64 g) (AVal.int 1)) then AVal.int 1 else aOfI64 g) =
    aOfI64 (box (if aFx61Gt g cap then cap.toInt else if aFx61Lt g (box 1) then 1 else g.toInt)) := by
  have one := literal (n := 1) (by decide)
  simp only [box, show AVal.int 1 = aOfI64 (box 1) from rfl, aFxGt_aOfI64 _ _ hg hc, aFxLt_aOfI64 _ _ hg one,
    aTruth_aOfBool, aRet61_ite, aOfI64_ofInt_ite, Int64.ofInt_toInt, aRet61_aOfI64 hc, aRet61_aOfI64 hg, aRet61_aOfI64 one]

theorem prep_y_bridge [AValModel] (b d : Int64) (hb : alienInFix61I64 b) (hd : alienInFix61I64 d) :
    ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y (aOfI64 b) (aOfI64 d) =
    aOfI64 (AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y b d) := by
  simp only [ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y, AlienNative.ml_cuda_dcn_tc_bwd_dcn_tc_bwd_prep8w_grid_y,
    aIn61_aOfI64 hb, aIn61_aOfI64 hd, aGuard, ite_true, show AVal.int 2048 = aOfI64 (box 2048) from rfl,
    show AVal.int 1024 = aOfI64 (box 1024) from rfl, show AVal.int 4096 = aOfI64 (box 4096) from rfl,
    show AVal.int 512 = aOfI64 (box 512) from rfl, aFxGe_aOfI64 _ _ hd (literal (n := 2048) (by decide)),
    aFxGe_aOfI64 _ _ hd (literal (n := 1024) (by decide)), aFxGe_aOfI64 _ _ hd (literal (n := 512) (by decide)),
    aFxGe_aOfI64 _ _ hb (literal (n := 4096) (by decide)), aTruth_aOfBool, aOfBool_and_ite]
  simp only [Bool.and_eq_true]
  by_cases hx : aFx61Ge d (box 2048) = true
  next =>
    simp only [hx, ite_true, show AVal.int 64 = aOfI64 (box 64) from rfl,
      tiles_bridge b _ hb (literal (n := 64) (by decide)) (by decide)]
    exact clamp_bridge _ (box 16) (tile_fix _ _) (literal (by decide))
  simp only [hx, Bool.false_eq_true, ite_false]
  by_cases hy : aFx61Ge d (box 1024) = true
  next =>
    simp only [hy, true_and, ite_true, show AVal.int 128 = aOfI64 (box 128) from rfl,
      tiles_bridge b _ hb (literal (n := 128) (by decide)) (by decide)]
    split
    next => exact clamp_bridge _ (box 28) (tile_fix _ _) (literal (by decide))
    next => exact clamp_bridge _ (box 14) (tile_fix _ _) (literal (by decide))
  simp only [hy, Bool.false_eq_true, false_and, ite_false, show AVal.int 32 = aOfI64 (box 32) from rfl,
    tiles_bridge b _ hb (literal (n := 32) (by decide)) (by decide)]
  split
  next => exact clamp_bridge _ (box 54) (tile_fix _ _) (literal (by decide))
  next => exact clamp_bridge _ (box 16) (tile_fix _ _) (literal (by decide))

theorem split_bridge [AValModel] (m n k : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) (hk : alienInFix61I64 k) :
    ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits (aOfI64 m) (aOfI64 n) (aOfI64 k) =
    aOfI64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits m n k) := by
  have w := literal (n := 64) (by decide)
  have h96 := literal (n := 96) (by decide)
  have one := literal (n := 1) (by decide)
  simp only [ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits, AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aIn61_aOfI64 hk, aGuard, ite_true,
    show AVal.int 64 = aOfI64 (box 64) from rfl, show AVal.int 128 = aOfI64 (box 128) from rfl,
    show AVal.int 4 = aOfI64 (box 4) from rfl, tiles_bridge m _ hm w (by decide), tiles_bridge k _ hk w (by decide),
    tiles_bridge n _ hn (literal (n := 128) (by decide)) (by decide), aFxMul_aOfI64 _ _ (tile_fix _ _) (tile_fix _ _),
    aFxDiv_aOfI64 _ _ (tile_fix _ _) (literal (n := 4) (by decide)) (by decide)]
  unfold box at *
  have ht := x_fix m n
  unfold AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_x at ht
  have hb := aFx61Div_inFix61 (AlienNative.ml_cuda_attn_util_ceil_div k (Int64.ofInt 64)) (Int64.ofInt 4)
  generalize aFx61Mul _ _ = t at ht |-
  generalize aFx61Div _ _ = b at hb |-
  simp only [show AVal.int 96 = aOfI64 (box 96) from rfl, show AVal.int 0 = aOfI64 (box 0) from rfl,
    show AVal.int 1 = aOfI64 (box 1) from rfl, aFxLe_aOfI64 _ _ ht (literal (n := 0) (by decide)),
    aFxGe_aOfI64 _ _ ht h96, aFxLe_aOfI64 _ _ hb one, aTruth_aOfBool, aOfBool_or_ite]
  split
  next => exact aRet61_aOfI64 one
  next h =>
    have hz : Ne t.toInt 0 := by
      simp only [Bool.or_eq_true, aFx61Le, decide_eq_true_eq, show (box 0).toInt = 0 by decide] at h; omega
    simp only [tiles_bridge _ _ h96 ht hz, aFxLt_aOfI64 _ _ (tile_fix _ _) hb, aTruth_aOfBool]
    split
    next => exact clamp_bridge _ (box 16) (tile_fix _ _) (literal (by decide))
    next => exact clamp_bridge _ (box 16) hb (literal (by decide))

private theorem split_fix (m n k : Int64) :
    alienInFix61I64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits m n k) := by
  simp only [AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_splits]
  generalize aFx61Mul _ _ = t
  have hb := aFx61Div_inFix61 (AlienNative.ml_cuda_attn_util_ceil_div k (Int64.ofInt 64)) (Int64.ofInt 4)
  generalize aFx61Div _ _ = b at hb |-
  have hw := tile_fix (Int64.ofInt 96) t
  generalize AlienNative.ml_cuda_attn_util_ceil_div _ t = w at hw |-
  repeat' split
  all_goals first | exact literal (n := 1) (by decide) | exact literal (n := 16) (by decide) | rw [Int64.ofInt_toInt]; assumption

theorem dw_y_bridge [AValModel] (m n k : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) (hk : alienInFix61I64 k) :
    ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y (aOfI64 m) (aOfI64 n) (aOfI64 k) =
    aOfI64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y m n k) := by
  simp only [ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y, AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_grid_y,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aIn61_aOfI64 hk, aGuard, ite_true,
    split_bridge m n k hm hn hk, aRet61_aOfI64 (split_fix m n k)]

theorem space_bridge [AValModel] (m n k : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) (hk : alienInFix61I64 k) :
    ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems (aOfI64 m) (aOfI64 n) (aOfI64 k) =
    aOfI64 (AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems m n k) := by
  have one := literal (n := 1) (by decide); have hs := split_fix m n k
  simp only [ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems, AlienNative.ml_cuda_dcn_tc_dw_dcn_tc_wide_bwd_dw_ws_elems,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aIn61_aOfI64 hk, aGuard, ite_true, show AVal.int 1 = aOfI64 (box 1) from rfl,
    show AVal.int 8192 = aOfI64 (box 8192) from rfl, split_bridge m n k hm hn hk, dw_x_bridge m n hm hn,
    aFxLe_aOfI64 _ _ hs one, aTruth_aOfBool, aFxMul_aOfI64 _ _ (x_fix m n) hs,
    aFxMul_aOfI64 _ _ (aFx61Mul_inFix61 _ _) (literal (n := 8192) (by decide)), aRet61_ite, aOfI64_ofInt_ite,
    Int64.ofInt_toInt, aRet61_aOfI64 one, aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]

end DcnWideProofs
