-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/run_verify.aln
/- DCN-V2 host launch safety. Only the scalar functions in dcn_launch_roots.txt
   are extracted: shared ml.cuda_attn_util arithmetic and live helpers called by
   ml.cuda_dcn_tc_gemm/dcn-tc-plan-compile! (static) and the RecSys auto-lowering
   path through ml.cuda_dcn_tc_dyn/dcn-tc-dyn-plan-compile-ex! (dynamic).
   The latter can also delegate to separate wide and eight-warp kernels; their
   geometry is outside this slice. The registry preserves expanded import bindings.

   Dimensions are positive 30-bit counts except where a guard tests rejection.
   We do not extract PTX literals, emitter literals or call-site argument wiring.
   The fault gate separately checks concrete emitted plans and refutes these
   statements on mutated extractions. Neither check proves GPU execution. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import DcnLaunchExtracted

namespace DcnLaunchProofs
open AlienPrelude AlienTypedPrelude AlienSimp DcnLaunchExtracted

-- Representation adapters only. All decisions are the extracted definitions.
abbrev Dim (x : Int) := 1 <= x /\ x <= 1073741823
abbrev box := Int64.ofInt
abbrev tiles (a b : Int) := (AlienNative.ml_cuda_attn_util_ceil_div (box a) (box b)).toInt
abbrev fits (a b : Int) := AlienNative.ml_cuda_attn_util_dcn_index_ok_p (box a) (box b)
abbrev fast (m n k : Int) := AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_fast_p (box m) (box n) (box k)
abbrev grid (m n : Int) := (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_grid_x (box m) (box n)).toInt
abbrev cols (n : Int) := (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x (box n)).toInt
abbrev rows (m : Int) := (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y (box m)).toInt
abbrev prepX (n : Int) := (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x (box n)).toInt
abbrev prepY (m : Int) := (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y (box m)).toInt
abbrev dynFast (m n k : Int) := AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_fast_p (box m) (box n) (box k)
abbrev dynGrid (m n : Int) := (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_grid_x (box m) (box n)).toInt
abbrev dynCols (n : Int) := (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_x (box n)).toInt
abbrev dynRows (m : Int) := (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_y (box m)).toInt
abbrev dynWidth (n : Int) := (AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width (box n)).toInt
abbrev dynX (n : Int) := (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x (box n)).toInt
abbrev dynY (m : Int) := (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y (box m)).toInt
abbrev dynBlock := AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_block.toInt
abbrev dynBytes := AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_smem_bytes.toInt
abbrev dynFallback := AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_block.toInt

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

theorem tiles_exact (a b : Int) (ha : Dim a) (hb : Dim b) :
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

theorem columns_exact (n : Int) (hn : Dim n) :
    cols n = (n + 15) / 16 := by
  change tiles n 16 = _
  rw [tiles_exact n 16 hn (by decide)]; omega

theorem rows_exact (m : Int) (hm : Dim m) :
    rows m = if 1048560 < m then 65535 else (m + 15) / 16 := by
  have h := tiles_exact m 16 hm (by decide)
  unfold Dim at hm
  simp only [rows, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y, aFx61Gt, aFx61Lt,
    decide_eq_true_eq, show (box 65535).toInt = 65535 by decide, show (box 1).toInt = 1 by decide]
  unfold tiles at h
  rw [h]; split
  next => rw [unbox (by alien_bounds)]; split <;> omega
  next => split <;> rw [unbox (by alien_bounds)] <;> split <;> omega

theorem prep_y_exact (m : Int) (hm : Dim m) :
    prepY m = if 8192 < m then 64 else (m + 127) / 128 := by
  have h := tiles_exact m 128 hm (by decide)
  unfold Dim at hm
  simp only [prepY, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y, aFx61Gt,
    decide_eq_true_eq, show (box 64).toInt = 64 by decide]
  unfold tiles at h
  rw [h]; split <;> rw [unbox (by alien_bounds)] <;> split <;> omega

private theorem remainder {a b : Int} (ha : alienInFix61 a) (hb : Dim b) :
    (aFx61Mod (box a) (box b)).toInt = a % b := by
  have eb := dim_box hb
  unfold Dim at hb
  have hp := Int.emod_lt_of_pos a (show 0 < b by omega)
  have hl := Int.emod_nonneg a (show Ne b 0 by omega)
  have eq : Int.fmod a b = a % b := by rw [Int.fmod_eq_emod]; simp [show 0 <= b by omega]
  rw [aFx61Mod, aFx61OfInt_toInt, unbox ha, eb, eq, alien_fxWrap_of_bounds (by alien_bounds)]

theorem prep_x_exact (n : Int) (hn : Dim n) :
    prepX n = if n % 2 = 0 then (n + 511) / 512 else (n + 255) / 256 := by
  have en := dim_box hn
  unfold Dim at hn
  simp only [prepX, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x, aFx61Eq,
    remainder (a := n) (b := 2) (by alien_bounds) (by decide), show (box 0).toInt = 0 by decide,
    decide_eq_true_eq]
  split
  next he =>
    have et : (box 2).toInt = 2 := by decide
    have eq : aFx61Div (box n) (box 2) = box (n / 2) := by
      apply Int64.toInt_inj.mp
      rw [quotient (by omega) (by omega) (by unfold aFxHalf; omega), en, et, unbox (by alien_bounds)]
    rw [eq]; change tiles (n / 2) 256 = _
    rw [tiles_exact _ _ (by unfold Dim; omega) (by decide)]; omega
  next =>
    change tiles n 256 = _
    rw [tiles_exact _ _ hn (by decide)]; omega

/-! ## Fallback: one 16-column strip per CTA, grid-stride rows past the Y limit. -/

theorem columns_span (n : Int) (hn : Dim n) :
    (cols n - 1) * 16 < n /\ n <= cols n * 16 /\ cols n * 16 - n < 16 := by
  rw [columns_exact n hn]; omega

theorem column_owner (n j : Int) (hn : Dim n) (hj : 0 <= j /\ j < n) :
    0 <= j / 16 /\ j / 16 < cols n /\ 16 * (j / 16) + j % 16 = j := by
  have := columns_span n hn; omega

theorem column_guard (n i : Int) (hn : Dim n) (hi : 0 <= i /\ i < cols n) :
    i <= 67108863 /\ 16 * i < n /\ 16 * i + 15 < 1073741824 := by
  have := columns_span n hn; unfold Dim at hn; omega

theorem columns_append (n d : Int) (hn : Dim n) (hd : Dim d) (hs : Dim (n + d)) :
    cols n + cols d - cols (n + d) = if n % 16 = 0 \/ d % 16 = 0 \/ 16 < n % 16 + d % 16 then 0 else 1 := by
  rw [columns_exact n hn, columns_exact d hd, columns_exact _ hs]; split <;> omega

theorem columns_growth (n d : Int) (hn : Dim n) (hs : Dim (n + d)) :
    d / 16 <= cols (n + d) - cols n /\ cols (n + d) - cols n <= (d + 15) / 16 := by
  rw [columns_exact n hn, columns_exact _ hs]; omega

theorem row_cap (m : Int) (hm : Dim m) :
    1 <= rows m /\ rows m <= 65535 /\ (rows m = 65535 <-> 1048544 < m) := by
  rw [rows_exact m hm]; unfold Dim at hm; split <;> omega

theorem row_passes (m : Int) (hm : Dim m) :
    (rows m - 1) * 16 < m /\ (m <= rows m * 16 <-> m <= 1048560) := by
  rw [rows_exact m hm]; unfold Dim at hm; split <;> omega

theorem row_saturation (m d : Int) (hm : Dim m) (hd : 0 <= d) (hs : Dim (m + d)) :
    rows m <= rows (m + d) /\ (rows m = 65535 -> rows (m + d) = rows m) := by
  rw [rows_exact m hm, rows_exact _ hs]; split <;> split <;> omega

theorem row_stride_safe (m i : Int) (hm : Dim m) (hi : 0 <= i /\ i * 16 < m) :
    i < i + rows m /\ 16 * (i + rows m) + 15 < 2147483648 := by
  have := row_cap m hm; unfold Dim at hm; omega

theorem row_assignment (m r : Int) (hm : Dim m) (hr : 0 <= r /\ r < m) :
    0 <= r / 16 % rows m /\ r / 16 % rows m < rows m /\
    0 <= r / 16 / rows m /\ r / 16 / rows m <= (m - 1) / 16 /\
    16 * (r / 16 % rows m + rows m * (r / 16 / rows m)) + r % 16 = r := by
  have hp := (row_cap m hm).1
  have ht : 0 <= r / 16 := by omega
  have := Int.ediv_nonneg ht (show 0 <= rows m by omega)
  have := Int.ediv_le_self (rows m) ht
  rw [Int.emod_add_mul_ediv]
  exact .intro (Int.emod_nonneg _ (by omega)) (.intro (Int.emod_lt_of_pos _ (by omega)) (by omega))

/-! ## Backward preparation: vec2 for even widths, scalar for odd widths. -/

theorem prep_span (n : Int) (hn : Dim n) :
    (prepX n - 1) * (if n % 2 = 0 then 512 else 256) < n /\
    n <= prepX n * (if n % 2 = 0 then 512 else 256) := by
  rw [prep_x_exact n hn]; split <;> omega

theorem prep_range (n : Int) (hn : Dim n) :
    1 <= prepX n /\ prepX n <= 4194304 /\ (n % 2 = 0 -> prepX n <= 2097152) := by
  rw [prep_x_exact n hn]; unfold Dim at hn; split <;> omega

theorem prep_pair_owner (n j : Int) (hn : Dim n) (he : n % 2 = 0) (hj : 0 <= j /\ j < n) :
    j / 2 / 256 < prepX n /\ 2 * (j / 2) + 1 < n /\ 2 * (j / 2) + j % 2 = j := by
  rw [prep_x_exact n hn]; split <;> omega

theorem prep_scalar_tail (n : Int) (hn : Dim n) (ho : n % 2 = 1) :
    0 < n - (prepX n - 1) * 256 /\ n - (prepX n - 1) * 256 <= 255 /\
    (n - (prepX n - 1) * 256) % 2 = 1 := by
  rw [prep_x_exact n hn]; split <;> omega

theorem prep_vec_savings (n : Int) (hn : Dim n) (he : n % 2 = 0) (hs : Dim (n - 1)) :
    2 * prepX n - 1 <= prepX (n - 1) /\ prepX (n - 1) <= 2 * prepX n := by
  rw [prep_x_exact n hn, prep_x_exact _ hs]; split <;> split <;> omega

theorem prep_growth (n k : Int) (hn : Dim n) (hs : Dim (n + 512*k)) :
    prepX (n + 512*k) = prepX n + (if n % 2 = 0 then k else 2*k) := by
  rw [prep_x_exact n hn, prep_x_exact _ hs]; split <;> split <;> omega

theorem prep_strip_packing (n : Int) (hn : Dim n) :
    prepX n = if n % 2 = 0 then (cols n + 31) / 32 else (cols n + 15) / 16 := by
  rw [columns_exact n hn, prep_x_exact n hn]; split <;> omega

theorem prep_row_cap (m : Int) (hm : Dim m) :
    1 <= prepY m /\ prepY m <= 64 /\ (prepY m = 64 <-> 8064 < m) := by
  rw [prep_y_exact m hm]; unfold Dim at hm; split <;> omega

theorem prep_row_passes (m : Int) (hm : Dim m) :
    (prepY m - 1) * 128 < m /\ (m <= prepY m * 128 <-> m <= 8192) := by
  rw [prep_y_exact m hm]; split <;> omega

theorem prep_row_growth (m d : Int) (hm : Dim m) (hd : 0 <= d) (hs : Dim (m + d)) :
    0 <= prepY (m + d) - prepY m /\ prepY (m + d) - prepY m <= (d + 127) / 128 := by
  rw [prep_y_exact m hm, prep_y_exact _ hs]; split <;> split <;> omega

theorem prep_grid_bound (m n : Int) (hm : Dim m) (hn : Dim n) :
    1 <= prepX n * prepY m /\ prepX n * prepY m <= 268435456 := by
  have x := prep_range n hn; have y := prep_row_cap m hm
  exact .intro (Int.mul_pos (by omega) (by omega)) (Int.mul_le_mul x.2.1 y.2.1 (by omega) (by omega))

theorem prep_row_packing (m : Int) (hm : Dim m) :
    prepY m = min 64 ((rows m + 7) / 8) := by
  rw [prep_y_exact m hm, rows_exact m hm, Int.min_def]; repeat' split <;> omega

/-! ## Dispatch and the flattened 128 by 128 fast grid. -/

theorem tiles_cover (a b : Int) (ha : Dim a) (hb : Dim b) :
    (tiles a b - 1) * b < a /\ a <= tiles a b * b := by
  rw [tiles_exact a b ha hb]
  unfold Dim at hb
  have h := Int.ediv_mul_add_emod (a + b - 1) b
  have := Int.emod_nonneg (a + b - 1) (show Ne b 0 by omega)
  have := Int.emod_lt_of_pos (a + b - 1) (show 0 < b by omega)
  rw [Int.sub_mul, Int.one_mul]; omega

theorem tiles_minimal (a b i : Int) (ha : Dim a) (hb : Dim b) :
    i < tiles a b <-> i * b < a := by
  have h := tiles_cover a b ha hb
  unfold Dim at hb
  constructor
  next => intro hi; exact Int.lt_of_le_of_lt (Int.mul_le_mul_of_nonneg_right (by omega) (by omega)) h.1
  next =>
    intro hi
    by_cases hbad : tiles a b <= i
    next => have := Int.mul_le_mul_of_nonneg_right hbad (show 0 <= b by omega); omega
    next => omega

-- Unlike the fallback grid-stride loop, preparation assigns contiguous
-- chunks of ceil(m / gridY) rows and clips the last endpoint to m.
theorem prep_row_load (m : Int) (hm : Dim m) :
    1 <= tiles m (prepY m) /\ tiles m (prepY m) <= 16777216 /\
    m <= tiles m (prepY m) * prepY m /\ tiles m (prepY m) * prepY m < m + 64 := by
  have h := prep_row_cap m hm
  have d : Dim (prepY m) := by unfold Dim; omega
  have c := tiles_cover m (prepY m) hm d
  rw [Int.sub_mul, Int.one_mul] at c
  have lo := tiles_minimal m (prepY m) 0 hm d
  have hi := tiles_minimal m (prepY m) 16777216 hm d
  have := prep_row_passes m hm; unfold Dim at hm; omega

theorem prep_row_owner (m r : Int) (hm : Dim m) (hr : 0 <= r /\ r < m) :
    0 <= r / tiles m (prepY m) /\ r / tiles m (prepY m) < prepY m /\ r / tiles m (prepY m) < 64 /\
    r / tiles m (prepY m) * tiles m (prepY m) <= r /\
    r < (r / tiles m (prepY m) + 1) * tiles m (prepY m) := by
  have h := prep_row_load m hm
  generalize tiles m (prepY m) = t at *
  have ht : 0 < t := by omega
  have e := Int.ediv_mul_add_emod r t
  have := Int.emod_nonneg r (show Ne t 0 by omega)
  have := Int.emod_lt_of_pos r ht
  rw [Int.mul_comm t] at h
  rw [Int.add_mul, Int.one_mul]
  have := Int.ediv_nonneg hr.1 (Int.le_of_lt ht)
  have := Int.ediv_lt_of_lt_mul ht (show r < prepY m * t by omega)
  have := prep_row_cap m hm; omega

theorem index_iff (a b : Int) (ha : alienInFix61 a) (hb : alienInFix61 b) :
    fits a b = true <-> Dim a /\ Dim b /\ a * b <= 1073741823 := by
  simp only [fits, AlienNative.ml_cuda_attn_util_dcn_index_ok_p, aFx61Gt, aFx61Le, Bool.and_eq_true,
    decide_eq_true_eq, unbox ha, unbox hb, show (box 0).toInt = 0 by decide,
    show (box 1073741823).toInt = 1073741823 by decide, Dim]
  by_cases h : 0 < b
  next =>
    have eb := unbox hb
    have e : (box 1073741823).toInt = 1073741823 := by decide
    change _ /\ _ /\ _ /\ _ /\ a <= (aFx61Div (box 1073741823) (box b)).toInt <-> _
    rw [quotient (by omega) (by omega) (by unfold aFxHalf; omega), e, eb, Int.le_ediv_iff_mul_le h]; omega
  next => omega

theorem index_symmetric (a b : Int) (ha : alienInFix61 a) (hb : alienInFix61 b) :
    fits a b = fits b a := by
  apply Bool.eq_iff_iff.mpr
  rw [index_iff a b ha hb, index_iff b a hb ha, Int.mul_comm]; omega

theorem index_downward (a b x y : Int) (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : fits a b = true) (hx : 1 <= x /\ x <= a) (hy : 1 <= y /\ y <= b) :
    fits x y = true := by
  rw [index_iff a b ha hb] at h; unfold Dim at h
  rw [index_iff x y (by alien_bounds) (by alien_bounds)]
  exact .intro (by unfold Dim; omega) (.intro (by unfold Dim; omega)
    (Int.le_trans (Int.mul_le_mul hx.2 hy.2 (by omega) (by omega)) h.2.2))

theorem index_address (a b i j : Int) (ha : alienInFix61 a) (hb : alienInFix61 b)
    (h : fits a b = true) (hi : 0 <= i /\ i < a) (hj : 0 <= j /\ j < b) :
    0 <= i * b + j /\ i * b + j < a * b /\ 4 * (i * b + j) + 3 < 4294967296 := by
  rw [index_iff a b ha hb] at h
  have := Int.mul_nonneg hi.1 (show 0 <= b by omega)
  have e := Int.mul_le_mul_of_nonneg_right (show i + 1 <= a by omega) (show 0 <= b by omega)
  rw [Int.add_mul, Int.one_mul] at e; omega

theorem fast_iff (m n k : Int) (hm : alienInFix61 m) (hn : alienInFix61 n) (hk : alienInFix61 k) :
    fast m n k = true <-> Dim m /\ Dim n /\ Dim k /\ n % 8 = 0 /\ k % 8 = 0 /\
    m * k <= 1073741823 /\ m * n <= 1073741823 /\ n * k <= 1073741823 := by
  simp only [fast, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_fast_p, aFx61Gt, aFx61Eq,
    Bool.and_eq_true, decide_eq_true_eq, remainder hn (b := 8) (by decide), remainder hk (b := 8) (by decide),
    unbox hm, unbox hn, unbox hk, show (box 0).toInt = 0 by decide]
  rw [index_iff m k hm hk, index_iff m n hm hn, index_iff n k hn hk]; unfold Dim; omega

theorem fast_cross_layer (b d : Int) (hb : alienInFix61 b) (hd : alienInFix61 d) :
    fast b d d = true <-> fits b d = true /\ fits d d = true /\ d % 8 = 0 := by
  rw [fast_iff b d d hb hd hd, index_iff b d hb hd, index_iff d d hd hd]; omega

theorem fast_shape_limit (b d : Int) (hb : alienInFix61 b) (hd : alienInFix61 d) (h : fast b d d = true) :
    8 <= d /\ d <= 32760 /\ b <= 134217727 := by
  rw [fast_iff b d d hb hd hd] at h; unfold Dim at h
  have hp : 8 <= d := by omega
  have := Int.mul_le_mul_of_nonneg_left hp (show 0 <= b by omega)
  by_cases he : 32768 <= d
  next => have := Int.mul_le_mul he he (by omega) (by omega); omega
  next => omega

theorem fast_transpose (m n k : Int) (hm : alienInFix61 m) (hn : alienInFix61 n) (hk : alienInFix61 k) :
    fast m n k = fast m k n := by
  apply Bool.eq_iff_iff.mpr
  rw [fast_iff m n k hm hn hk, fast_iff m k n hm hk hn, Int.mul_comm n k]; omega

theorem fast_shrink_batch (m n k b : Int) (hm : alienInFix61 m) (hn : alienInFix61 n) (hk : alienInFix61 k)
    (h : fast m n k = true) (hb : 0 < b /\ b <= m) :
    fast b n k = true := by
  rw [fast_iff m n k hm hn hk] at h; unfold Dim at h
  rw [fast_iff b n k (by alien_bounds) hn hk]; unfold Dim
  have := Int.mul_le_mul_of_nonneg_right hb.2 (show 0 <= n by omega)
  have := Int.mul_le_mul_of_nonneg_right hb.2 (show 0 <= k by omega); omega

theorem grid_exact (m n : Int) (hm : Dim m) (hn : Dim n) :
    grid m n = ((m + 127) / 128) * ((n + 127) / 128) := by
  have x := tiles_exact m 128 hm (by decide); have y := tiles_exact n 128 hn (by decide)
  unfold tiles at x y; unfold Dim at hm hn
  simp only [grid, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_grid_x, aFx61Mul, aFx61OfInt_toInt,
    aFxMulInt, alien_fxWrap_idemp, x, y]
  have a : (m + 128 - 1) / 128 = (m + 127) / 128 := by omega
  have b : (n + 128 - 1) / 128 = (n + 127) / 128 := by omega
  rw [a, b, alien_fxWrap_of_bounds (n := (m+127)/128) (by alien_bounds),
    alien_fxWrap_of_bounds (n := (n+127)/128) (by alien_bounds)]
  apply alien_fxWrap_of_bounds
  have := Int.mul_nonneg (show 0 <= (m+127)/128 by omega) (show 0 <= (n+127)/128 by omega)
  have := Int.mul_le_mul (show (m+127)/128 <= 8388608 by omega) (show (n+127)/128 <= 8388608 by omega)
    (by omega) (by omega)
  alien_bounds

theorem grid_launchable (m n : Int) (hm : Dim m) (hn : Dim n) (h : m * n <= 1073741823) :
    1 <= grid m n /\ grid m n <= m * n /\ grid m n <= 1073741823 := by
  rw [grid_exact m n hm hn]; unfold Dim at hm hn
  have := Int.mul_le_mul (show (m+127)/128 <= m by omega) (show (n+127)/128 <= n by omega) (by omega) (by omega)
  have := Int.mul_pos (show 0 < (m+127)/128 by omega) (show 0 < (n+127)/128 by omega); omega

theorem grid_capacity (m n : Int) (hm : Dim m) (hn : Dim n) :
    m * n <= grid m n * 16384 /\ grid m n * 16384 <= (m + 127) * (n + 127) := by
  rw [grid_exact m n hm hn]; unfold Dim at hm hn
  have := Int.mul_le_mul (show m <= (m+127)/128 * 128 by omega) (show n <= (n+127)/128 * 128 by omega) (by omega) (by omega)
  have := Int.mul_le_mul (show (m+127)/128 * 128 <= m+127 by omega) (show (n+127)/128 * 128 <= n+127 by omega) (by omega) (by omega)
  grind

theorem grid_batch_step (m n : Int) (hm : Dim m) (hn : Dim n) (hs : Dim (m + 128)) :
    grid (m + 128) n - grid m n = (n + 127) / 128 := by
  rw [grid_exact m n hm hn, grid_exact _ _ hs hn,
    show (m + 128 + 127) / 128 = (m + 127) / 128 + 1 by omega, Int.add_mul, Int.one_mul]; omega

theorem grid_fallback_relation (m n : Int) (hm : Dim m) (hn : Dim n) (hs : m <= 1048560) :
    grid m n = ((rows m + 7) / 8) * ((cols n + 7) / 8) := by
  rw [grid_exact m n hm hn, columns_exact n hn, rows_exact m hm]; split
  next => omega
  next => congr 1 <;> omega

theorem grid_prep_relation (m n : Int) (hm : Dim m) (hn : Dim n) (hs : m <= 8192) :
    grid m n = prepY m * ((n + 127) / 128) := by
  rw [grid_exact m n hm hn, prep_y_exact m hm]; split <;> omega

theorem fallback_lane (n j r : Int) (hn : Dim n) (hj : 0 <= j /\ j < n) (hr : 0 <= r /\ r < 16) :
    j / 16 < cols n /\ (16 * r + j % 16) / 16 = r /\ (16 * r + j % 16) % 16 = j % 16 /\
    0 <= 16 * r + j % 16 /\ 16 * r + j % 16 < 16 * 16 := by
  have := column_owner n j hn hj; omega

/-! ## Dynamic-SMEM planner. Reuse static proofs only where Lean checks that
    the two independently extracted bodies coincide. -/

theorem dyn_dispatch (b d : Int) (hb : alienInFix61 b) (hd : alienInFix61 d) :
    dynFast b d d = true <-> fits b d = true /\ fits d d = true /\ d % 8 = 0 := by
  exact fast_cross_layer b d hb hd

theorem dyn_grid_capacity (b d : Int) (hb : Dim b) (hd : Dim d) (h : b * d <= 1073741823) :
    b * d <= dynGrid b d * 16384 /\ dynGrid b d <= 1073741823 := by
  exact .intro (grid_capacity b d hb hd).1 (grid_launchable b d hb hd h).2.2

theorem dyn_warps (i : Int) (hi : 0 <= i) :
    i < dynBlock <-> 0 <= i / 32 /\ i / 32 < 4 := by
  rw [show dynBlock = 128 by decide]; omega

theorem dyn_stage (offset : Int) (ho : 0 <= offset) :
    offset < dynBytes <-> 0 <= offset / 16384 /\ offset / 16384 < 4 := by
  rw [show dynBytes = 65536 by decide]; omega

theorem dyn_fallback_lane (n j i : Int) (hn : Dim n) (hj : 0 <= j /\ j < n) (hi : 0 <= i) :
    j / 16 < dynCols n /\ (0 <= 16 * i + j % 16 /\ 16 * i + j % 16 < dynFallback <-> i < 16) := by
  refine .intro (column_owner n j hn hj).2.1 ?_
  rw [show dynFallback = 256 by decide]; omega

theorem dyn_row_passes (m : Int) (hm : Dim m) :
    1 <= dynRows m /\ dynRows m <= 65535 /\ (m <= dynRows m * 16 <-> m <= 1048560) := by
  exact .intro (row_cap m hm).1 (.intro (row_cap m hm).2.1 (row_passes m hm).2)

theorem dyn_width_exact (n : Int) (hn : Dim n) :
    dynWidth n = if n % 8 = 0 then 8 else if n % 2 = 0 then 2 else 1 := by
  unfold Dim at hn
  simp only [dynWidth, AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width, aFx61Eq,
    remainder (a := n) (b := 8) (by alien_bounds) (by decide),
    remainder (a := n) (b := 2) (by alien_bounds) (by decide), show (box 0).toInt = 0 by decide,
    decide_eq_true_eq]
  split
  next => decide
  next => split <;> decide

theorem dyn_prep_x (n : Int) (hn : Dim n) :
    dynX n = if n % 8 = 0 then (n + 2047) / 2048 else if n % 2 = 0 then (n + 511) / 512 else (n + 255) / 256 := by
  have en := dim_box hn
  have w := dyn_width_exact n hn
  have hw : 0 < dynWidth n := by rw [w]; split <;> omega
  have e : aFx61Div (box n) (AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width (box n)) = box (n / dynWidth n) := by
    apply Int64.toInt_inj.mp
    have := Int.ediv_nonneg (show 0 <= n from Int.le_trans (by decide) hn.1) (Int.le_of_lt hw)
    have := Int.ediv_le_self (dynWidth n) (show 0 <= n by omega)
    unfold Dim at hn
    rw [quotient (by omega) hw (by unfold aFxHalf; omega), en, unbox (by alien_bounds)]
  unfold dynX AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x
  rw [e]; change tiles (n / dynWidth n) 256 = _
  rw [w]; unfold Dim at hn
  split
  next => rw [tiles_exact _ _ (by unfold Dim; omega) (by decide)]; omega
  next => split <;> rw [tiles_exact _ _ (by unfold Dim; omega) (by decide)] <;> omega

theorem dyn_vector_owner (n j : Int) (hn : Dim n) (hj : 0 <= j /\ j < n) :
    j / dynWidth n / 256 < dynX n /\ (j / dynWidth n + 1) * dynWidth n <= n := by
  rw [dyn_width_exact n hn, dyn_prep_x n hn]; split
  next => omega
  next => split <;> omega

theorem dyn_strip_packing (n : Int) (hn : Dim n) :
    (dynX n - 1) * (16 * dynWidth n) < dynCols n /\ dynCols n <= dynX n * (16 * dynWidth n) := by
  have hc : dynCols n = (n + 15) / 16 := columns_exact n hn
  rw [hc, dyn_width_exact n hn, dyn_prep_x n hn]; split
  next => omega
  next => split <;> omega

theorem dyn_prep_y (m : Int) (hm : Dim m) :
    dynY m = if 2048 < m then 64 else (m + 31) / 32 := by
  have h := tiles_exact m 32 hm (by decide)
  unfold Dim at hm
  simp only [dynY, AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y, aFx61Gt,
    decide_eq_true_eq, show (box 64).toInt = 64 by decide]
  unfold tiles at h
  rw [h]; split <;> rw [unbox (by alien_bounds)] <;> split <;> omega

theorem dyn_row_partition (m : Int) (hm : Dim m) :
    prepY m <= dynY m /\ dynY m <= 4 * prepY m /\ dynY m <= 64 /\
    (m <= dynY m * 32 <-> m <= 2048) := by
  rw [dyn_prep_y m hm, prep_y_exact m hm]; unfold Dim at hm; split <;> split <;> omega

/-! ## Conditional representation bridges. The extractor supplies the three
    constant bridges for the dynamic planner. -/

private theorem literal {n : Int} (h : 0 <= n /\ n <= 1073741823) : alienInFix61I64 (box n) := by
  unfold alienInFix61I64; rw [unbox (by alien_bounds)]; alien_bounds

private theorem tile_fix (a b : Int64) : alienInFix61I64 (AlienNative.ml_cuda_attn_util_ceil_div a b) :=
  aFx61Div_inFix61 _ _

theorem tiles_bridge [AValModel] (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) (hz : Ne b.toInt 0) :
    ml_cuda_attn_util_ceil_div (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.ml_cuda_attn_util_ceil_div a b) := by
  simp only [ml_cuda_attn_util_ceil_div, AlienNative.ml_cuda_attn_util_ceil_div,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true, show AVal.int 1 = aOfI64 (box 1) from rfl,
    aFxSub_aOfI64 b _ hb (literal (n := 1) (by decide)), aFxAdd_aOfI64 a _ ha (aFx61Sub_inFix61 _ _),
    aFxDiv_aOfI64 _ b (aFx61Add_inFix61 _ _) hb hz, aRet61_aOfI64 (aFx61Div_inFix61 _ _)]

theorem index_bridge [AValModel] (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    ml_cuda_attn_util_dcn_index_ok_p (aOfI64 a) (aOfI64 b) = aOfBool (AlienNative.ml_cuda_attn_util_dcn_index_ok_p a b) := by
  have z := literal (n := 0) (by decide)
  have lim := literal (n := 1073741823) (by decide)
  simp only [ml_cuda_attn_util_dcn_index_ok_p, AlienNative.ml_cuda_attn_util_dcn_index_ok_p,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true, show AVal.int 0 = aOfI64 (box 0) from rfl,
    show AVal.int 1073741823 = aOfI64 (box 1073741823) from rfl,
    aFxGt_aOfI64 a _ ha z, aFxGt_aOfI64 b _ hb z, aFxLe_aOfI64 a _ ha lim, aFxLe_aOfI64 b _ hb lim, aTruth_aOfBool]
  by_cases hz : b.toInt = 0
  next =>
    have e : aFx61Gt b (box 0) = false := by rw [aFx61Gt, hz]; decide
    simp only [e, Bool.false_eq_true, ite_false, Bool.false_and, Bool.and_false, ite_self]; rfl
  next =>
    simp only [aFxDiv_aOfI64 _ b lim hb hz, aFxLe_aOfI64 a _ ha (aFx61Div_inFix61 _ _), aOfBool_and_ite]

theorem fast_bridge [AValModel] (m n k : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) (hk : alienInFix61I64 k) :
    ml_cuda_dcn_tc_gemm_dcn_tc_fast_p (aOfI64 m) (aOfI64 n) (aOfI64 k) =
    aOfBool (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_fast_p m n k) := by
  have z := literal (n := 0) (by decide)
  have w := literal (n := 8) (by decide)
  simp only [ml_cuda_dcn_tc_gemm_dcn_tc_fast_p, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_fast_p,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aIn61_aOfI64 hk, aGuard, ite_true,
    show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 8 = aOfI64 (box 8) from rfl,
    aFxGt_aOfI64 m _ hm z, aFxGt_aOfI64 n _ hn z, aFxGt_aOfI64 k _ hk z,
    aFxMod_aOfI64 n _ hn w (by decide), aFxMod_aOfI64 k _ hk w (by decide),
    aFxEq_aOfI64 _ _ (aFx61Mod_inFix61 _ _) z, index_bridge m k hm hk, index_bridge m n hm hn,
    index_bridge n k hn hk, aTruth_aOfBool, aOfBool_and_ite]

theorem grid_bridge [AValModel] (m n : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_gemm_dcn_tc_grid_x (aOfI64 m) (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_grid_x m n) := by
  have w := literal (n := 128) (by decide)
  simp only [ml_cuda_dcn_tc_gemm_dcn_tc_grid_x, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_grid_x,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 128 = aOfI64 (box 128) from rfl,
    tiles_bridge m _ hm w (by decide), tiles_bridge n _ hn w (by decide),
    aFxMul_aOfI64 _ _ (tile_fix _ _) (tile_fix _ _), aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]

theorem columns_bridge [AValModel] (n : Int64) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x n) := by
  simp only [ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_x,
    aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 16 = aOfI64 (box 16) from rfl,
    tiles_bridge n _ hn (literal (n := 16) (by decide)) (by decide), aRet61_aOfI64 (tile_fix _ _)]

theorem rows_bridge [AValModel] (m : Int64) (hm : alienInFix61I64 m) :
    ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y (aOfI64 m) = aOfI64 (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y m) := by
  have cap := literal (n := 65535) (by decide)
  have one := literal (n := 1) (by decide)
  simp only [ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_general_grid_y,
    aIn61_aOfI64 hm, aGuard, ite_true, show AVal.int 16 = aOfI64 (box 16) from rfl,
    show AVal.int 65535 = aOfI64 (box 65535) from rfl, show AVal.int 1 = aOfI64 (box 1) from rfl,
    tiles_bridge m _ hm (literal (n := 16) (by decide)) (by decide), aFxGt_aOfI64 _ _ (tile_fix _ _) cap,
    aFxLt_aOfI64 _ _ (tile_fix _ _) one, aTruth_aOfBool]
  split
  next => exact aRet61_aOfI64 cap
  next => split
          next => exact aRet61_aOfI64 one
          next => rw [Int64.ofInt_toInt]; exact aRet61_aOfI64 (tile_fix _ _)

theorem prep_x_bridge [AValModel] (n : Int64) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x n) := by
  have two := literal (n := 2) (by decide)
  have w := literal (n := 256) (by decide)
  simp only [ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_x,
    aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 256 = aOfI64 (box 256) from rfl,
    show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 2 = aOfI64 (box 2) from rfl,
    aFxMod_aOfI64 n _ hn two (by decide), aFxDiv_aOfI64 n _ hn two (by decide),
    aFxEq_aOfI64 _ _ (aFx61Mod_inFix61 _ _) (literal (n := 0) (by decide)), aTruth_aOfBool,
    tiles_bridge n _ hn w (by decide), tiles_bridge _ _ (aFx61Div_inFix61 _ _) w (by decide)]
  split <;> exact aRet61_aOfI64 (tile_fix _ _)

theorem prep_y_bridge [AValModel] (m : Int64) (hm : alienInFix61I64 m) :
    ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y (aOfI64 m) = aOfI64 (AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y m) := by
  have cap := literal (n := 64) (by decide)
  simp only [ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y, AlienNative.ml_cuda_dcn_tc_gemm_dcn_tc_bwd_prep_grid_y,
    aIn61_aOfI64 hm, aGuard, ite_true, show AVal.int 128 = aOfI64 (box 128) from rfl,
    show AVal.int 64 = aOfI64 (box 64) from rfl, tiles_bridge m _ hm (literal (n := 128) (by decide)) (by decide),
    aFxGt_aOfI64 _ _ (tile_fix _ _) cap, aTruth_aOfBool]
  split
  next => exact aRet61_aOfI64 cap
  next => rw [Int64.ofInt_toInt]; exact aRet61_aOfI64 (tile_fix _ _)

theorem dyn_fast_bridge [AValModel] (m n k : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) (hk : alienInFix61I64 k) :
    ml_cuda_dcn_tc_dyn_dcn_tc_dyn_fast_p (aOfI64 m) (aOfI64 n) (aOfI64 k) =
    aOfBool (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_fast_p m n k) := by
  exact fast_bridge m n k hm hn hk

theorem dyn_grid_bridge [AValModel] (m n : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_dyn_dcn_tc_dyn_grid_x (aOfI64 m) (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_grid_x m n) := by
  exact grid_bridge m n hm hn

theorem dyn_columns_bridge [AValModel] (n : Int64) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_x (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_x n) := by
  exact columns_bridge n hn

theorem dyn_rows_bridge [AValModel] (m : Int64) (hm : alienInFix61I64 m) :
    ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_y (aOfI64 m) = aOfI64 (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_general_grid_y m) := by
  exact rows_bridge m hm

theorem dyn_width_bridge [AValModel] (n : Int64) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_dyn_bwd_prep_vec_width (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width n) := by
  have two := literal (n := 2) (by decide)
  have eight := literal (n := 8) (by decide)
  simp only [ml_cuda_dcn_tc_dyn_bwd_prep_vec_width, AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width,
    aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 8 = aOfI64 (box 8) from rfl,
    show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 2 = aOfI64 (box 2) from rfl,
    show AVal.int 1 = aOfI64 (box 1) from rfl, aFxMod_aOfI64 n _ hn two (by decide),
    aFxMod_aOfI64 n _ hn eight (by decide), aFxEq_aOfI64 _ _ (aFx61Mod_inFix61 _ _) (literal (n := 0) (by decide)),
    aTruth_aOfBool]
  split
  next => exact aRet61_aOfI64 eight
  next => split
          next => exact aRet61_aOfI64 two
          next => exact aRet61_aOfI64 (literal (n := 1) (by decide))

theorem dyn_x_bridge [AValModel] (n : Int64) (hn : alienInFix61I64 n) :
    ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x (aOfI64 n) = aOfI64 (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x n) := by
  have hw : alienInFix61I64 (AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width n) /\
      Ne (AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width n).toInt 0 := by
    unfold AlienNative.ml_cuda_dcn_tc_dyn_bwd_prep_vec_width alienInFix61I64 alienInFix61
    split
    next => decide
    next => split <;> decide
  simp only [ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x, AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_x,
    aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 256 = aOfI64 (box 256) from rfl,
    dyn_width_bridge n hn, aFxDiv_aOfI64 n _ hn hw.1 hw.2,
    tiles_bridge _ _ (aFx61Div_inFix61 _ _) (literal (n := 256) (by decide)) (by decide), aRet61_aOfI64 (tile_fix _ _)]

theorem dyn_y_bridge [AValModel] (m : Int64) (hm : alienInFix61I64 m) :
    ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y (aOfI64 m) = aOfI64 (AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y m) := by
  have cap := literal (n := 64) (by decide)
  simp only [ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y, AlienNative.ml_cuda_dcn_tc_dyn_dcn_tc_dyn_bwd_prep_grid_y,
    aIn61_aOfI64 hm, aGuard, ite_true, show AVal.int 32 = aOfI64 (box 32) from rfl,
    show AVal.int 64 = aOfI64 (box 64) from rfl, tiles_bridge m _ hm (literal (n := 32) (by decide)) (by decide),
    aFxGt_aOfI64 _ _ (tile_fix _ _) cap, aTruth_aOfBool]
  split
  next => exact aRet61_aOfI64 cap
  next => rw [Int64.ofInt_toInt]; exact aRet61_aOfI64 (tile_fix _ _)

end DcnLaunchProofs
