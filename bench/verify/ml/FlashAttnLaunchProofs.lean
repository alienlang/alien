-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/run_verify.aln
/- FlashAttention launch geometry for the fused Session Ranker plans. The
   callers are the exports of ml.plan_pattern_fuse: session-flash-kernels
   admits a configuration and emits its ml.cuda_flash_attn_plan kernels,
   session-flash-plan-compile! admits it again and sizes every launch, and
   plan-fuse-sdpa-lines shares the admission, padding and thread roots.
   Each attention block owns one (batch, head) pair.
   flash_attn_launch_roots.txt lists the ten roots.

   Theorems restate the index formulas in the PTX emitters. They do not
   extract PTX text, plan lines or caller wiring, and they do not prove GPU
   behavior. The plan gate checks concrete wiring. The three roots that take
   a dtype symbol have no native companion, so their theorems are stated over
   the boxed definitions. Bridges cover signed fixnums, not just valid plans. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import FlashAttnLaunchExtracted

namespace FlashAttnLaunchProofs
open AlienPrelude AlienTypedPrelude AlienSimp FlashAttnLaunchExtracted

-- Representation adapters, with no launch decisions or indexing arithmetic.
abbrev Fix (x : Int) := alienInFix61 x
abbrev Size (x : Int) := 0 <= x /\ x <= 4294967295
abbrev Rows (x : Int) := 1 <= x /\ x <= 64
abbrev Batch (x : Int) := 1 <= x /\ x <= 2147483647
abbrev Width (x : Int) := 32 <= x /\ x <= 256
abbrev Half (dt : String) := dt = "bf16" \/ dt = "f16"
abbrev box := Int64.ofInt
abbrev padded (s : Int) := (AlienNative.ml_cuda_flash_attn_plan_fa_sp (box s)).toInt
abbrev fits (r w c : Int) := AlienNative.ml_cuda_flash_attn_plan_fa_index_ok_p (box r) (box w) (box c)
abbrev block (d : Int) := (AlienNative.ml_cuda_flash_attn_plan_dc16 (box d) false).toInt
abbrev cap16 (s d : Int) (p : Bool) := (AlienNative.ml_cuda_flash_attn_plan_fa16_bwd_maxreg (box s) (box d) p).toInt
abbrev cap32 (s m : Int) (p b : Bool) := (AlienNative.ml_cuda_flash_attn_plan_fa32_bwd_maxreg (box s) (box m) p b).toInt
abbrev grid (n : Int) := (AlienNative.ml_plan_pattern_fuse_grid_of (box n)).toInt
abbrev splits := AlienNative.ml_cuda_flash_attn_plan_ln_bwd_nb.toInt
abbrev count (v : AVal) : Int := match v with | AVal.int n => n | _ => -1
abbrev dtype [AValModel] (dt : String) := aTruth (ml_cuda_flash_attn_plan_fa_dt_ok_p (AVal.sym dt))
abbrev shape [AValModel] (dt : String) (s d : Int) := aTruth (ml_cuda_flash_attn_plan_fa_shape_ok_p (AVal.sym dt) (AVal.int s) (AVal.int d))
abbrev threads [AValModel] (dt : String) (s : Int) := count (ml_cuda_flash_attn_plan_fa_threads (AVal.sym dt) (AVal.int s))

private theorem unbox {n : Int} (h : Fix n) : (box n).toInt = n := by
  apply alien_i64_ofInt_toInt <;> unfold Fix alienInFix61 aFxHalf at h <;> omega

private theorem lit {n : Int} (h : -4294967296 <= n /\ n <= 4294967296) : Fix n := by alien_bounds

private theorem quotient {a b : Int64} (hb : 0 < b.toInt) (hl : -aFxHalf <= a.toInt / b.toInt)
    (hh : a.toInt / b.toInt < aFxHalf) : (aFx61Div a b).toInt = a.toInt / b.toInt := by
  have eq : Int.fdiv a.toInt b.toInt = a.toInt / b.toInt := by
    rw [Int.fdiv_eq_ediv]; simp [Int.le_of_lt hb]
  rw [aFx61Div, aFx61OfInt_toInt, eq, alien_fxWrap_of_bounds (by unfold alienInFix61; omega)]

private theorem total {a b : Int64} (ha : -4294967296 <= a.toInt /\ a.toInt <= 4294967296)
    (hb : -4294967296 <= b.toInt /\ b.toInt <= 4294967296) : (aFx61Add a b).toInt = a.toInt + b.toInt := by
  simp only [aFx61Add, aFx61OfInt_toInt, aFxAddInt,
    alien_fxWrap_of_bounds (n := a.toInt) (by alien_bounds), alien_fxWrap_of_bounds (n := b.toInt) (by alien_bounds),
    alien_fxWrap_of_bounds (n := a.toInt + b.toInt) (by alien_bounds)]

private theorem less {a b : Int64} (ha : -4294967296 <= a.toInt /\ a.toInt <= 4294967296)
    (hb : -4294967296 <= b.toInt /\ b.toInt <= 4294967296) : (aFx61Sub a b).toInt = a.toInt - b.toInt := by
  simp only [aFx61Sub, aFx61OfInt_toInt, aFxSubInt,
    alien_fxWrap_of_bounds (n := a.toInt) (by alien_bounds), alien_fxWrap_of_bounds (n := b.toInt) (by alien_bounds),
    alien_fxWrap_of_bounds (n := a.toInt - b.toInt) (by alien_bounds)]

private theorem remainder {a b : Int64} (hb : 0 < b.toInt /\ b.toInt <= 4294967296) :
    (aFx61Mod a b).toInt = a.toInt % b.toInt := by
  have eq : Int.fmod a.toInt b.toInt = a.toInt % b.toInt := Int.fmod_eq_emod_of_nonneg _ (by omega)
  have := Int.emod_nonneg a.toInt (show Ne b.toInt 0 by omega)
  have := Int.emod_lt_of_pos a.toInt hb.1
  rw [aFx61Mod, aFx61OfInt_toInt, eq, alien_fxWrap_of_bounds (by alien_bounds)]

private theorem rounded (n k m : Int) (hn : -4294967296 <= n /\ n <= 4294967295) (hk : 0 <= k /\ k <= 255) (hm : 1 <= m /\ m <= 256) :
    (aFx61Div (aFx61Add (box n) (box k)) (box m)).toInt = (n + k) / m := by
  have t : (aFx61Add (box n) (box k)).toInt = n + k := by
    rw [total (by rw [unbox (lit (by omega))]; omega) (by rw [unbox (lit (by omega))]; omega), unbox (lit (by omega)), unbox (lit (by omega))]
  have g : (box m).toInt = m := unbox (lit (by omega))
  have lo : -4294967296 <= (n + k) / m := (Int.le_ediv_iff_mul_le (by omega)).mpr (by omega)
  have hi : (n + k) / m < 4294967552 := Int.ediv_lt_of_lt_mul (by omega) (by omega)
  rw [quotient (by omega) (by rw [t, g]; unfold aFxHalf; omega) (by rw [t, g]; unfold aFxHalf; omega), t, g]

/-! ## Rows padded to the 16-row MMA granule -/

theorem padded_exact (s : Int) (hs : Size s) :
    padded s = 16 * ((s + 15) / 16) := by
  unfold Size at hs
  have g : (box 16).toInt = 16 := by decide
  have q := rounded s 15 16 (by omega) (by decide) (by decide)
  simp only [padded, AlienNative.ml_cuda_flash_attn_plan_fa_sp, aFx61Mul, aFx61OfInt_toInt, aFxMulInt]
  unfold box at q g |-
  rw [q, g, alien_fxWrap_of_bounds (n := 16) (lit (by decide)), alien_fxWrap_of_bounds (n := (s + 15) / 16) (by alien_bounds)]
  rw [alien_fxWrap_idemp]; exact alien_fxWrap_of_bounds (by alien_bounds)

theorem padded_cover (s : Int) (hs : Size s) :
    s <= padded s /\ padded s < s + 16 := by
  rw [padded_exact s hs]; omega

theorem padded_least (s m : Int) (hs : Size s) (hm : s <= m /\ m % 16 = 0) :
    padded s <= m := by
  rw [padded_exact s hs]; omega

theorem padded_idempotent (s : Int) (hs : 0 <= s /\ s <= 4294967280) :
    padded (padded s) = padded s := by
  have e := padded_exact s (by unfold Size; omega)
  rw [padded_exact (padded s) (by unfold Size; omega)]; omega

theorem padded_growth (a b : Int) (ha : Size a) (hb : Size b) (h : a <= b) :
    padded a <= padded b := by
  rw [padded_exact a ha, padded_exact b hb]; omega

theorem padded_unchanged (s : Int) (hs : Size s) :
    padded s = s <-> s % 16 = 0 := by
  rw [padded_exact s hs]; omega

theorem padded_cases (s : Int) (hs : Rows s) :
    padded s = 16 \/ padded s = 32 \/ padded s = 48 \/ padded s = 64 := by
  unfold Rows at hs; rw [padded_exact s (by unfold Size; omega)]; omega

-- The 16-bit kernels give each warp 16 rows, and a block has at most four warps.
theorem padded_warp_rows (s i : Int) (hs : Rows s) (hi : 0 <= i /\ i < s) :
    i / 16 < padded s / 16 /\ padded s / 16 <= 4 := by
  unfold Rows at hs; rw [padded_exact s (by unfold Size; omega)]; omega

-- The f32 kernels split the rows over 16 thread rows of padded / 16 micro-tile rows each.
theorem padded_micro_rows (s i : Int) (hs : Rows s) (hi : 0 <= i /\ i < s) :
    0 < padded s / 16 /\ i / (padded s / 16) < 16 /\ i % (padded s / 16) < padded s / 16 := by
  have c := padded_cover s (by unfold Rows at hs; unfold Size; omega)
  rcases padded_cases s hs with h | h | h | h <;> rw [h] at c |- <;> omega

theorem padded_tile_slot (s w i j : Int) (hs : Rows s) (hw : 1 <= w /\ w <= 72) (hi : 0 <= i /\ i < s) (hj : 0 <= j /\ j < w) :
    i * w + j < padded s * w /\ padded s * w <= 64 * w := by
  have c := padded_cover s (by unfold Rows at hs; unfold Size; omega)
  have u : padded s <= 64 := by rcases padded_cases s hs with h | h | h | h <;> omega
  have x := Int.mul_le_mul_of_nonneg_right (show i + 1 <= padded s by omega) (show 0 <= w by omega)
  have y := Int.mul_le_mul_of_nonneg_right u (show 0 <= w by omega)
  rw [Int.add_mul, Int.one_mul] at x; omega

/-! ## The u32 row, stride and offset predicate -/

theorem index_iff (r w c : Int) (hr : Fix r) (hw : Fix w) (hc : Fix c) :
    fits r w c = true <-> Size r /\ Size w /\ Size c /\ r * w + c <= 4294967295 := by
  have z : (box 0).toInt = 0 := by decide
  have l : (box 4294967296).toInt = 4294967296 := by decide
  have m : (box 4294967295).toInt = 4294967295 := by decide
  simp only [fits, AlienNative.ml_cuda_flash_attn_plan_fa_index_ok_p, aFx61Ge, aFx61Eq, aFx61Lt, aFx61Le, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, unbox hr, unbox hw, z, l]
  have ec := unbox hc; unfold box at ec m |-
  rw [ec]
  unfold Size
  by_cases pc : 0 <= c /\ c <= 4294967295
  case neg => constructor <;> intro h <;> omega
  by_cases zw : w = 0
  next => subst zw; simp only [Int.mul_zero, true_or, and_true]; omega
  by_cases pw : 0 < w
  case neg => constructor <;> intro h <;> omega
  have s := less (a := Int64.ofInt 4294967295) (b := Int64.ofInt c) (by omega) (by omega)
  rw [m, ec] at s
  have ew := unbox hw; unfold box at ew
  have p := Int.ediv_nonneg (show 0 <= 4294967295 - c by omega) (show 0 <= w by omega)
  have u := Int.ediv_le_self w (show 0 <= 4294967295 - c by omega)
  have q := quotient (a := aFx61Sub (Int64.ofInt 4294967295) (Int64.ofInt c)) (b := Int64.ofInt w) (by omega)
    (by rw [s, ew]; unfold aFxHalf; omega) (by rw [s, ew]; unfold aFxHalf; omega)
  rw [s, ew] at q
  have k := Int.le_ediv_iff_mul_le (a := r) (b := 4294967295 - c) (c := w) pw
  rw [q, k]
  by_cases pr : 0 <= r
  case neg => constructor <;> intro h <;> omega
  have := Int.mul_le_mul_of_nonneg_left (show 1 <= w by omega) pr
  by_cases one : 1 <= r
  next =>
    have := Int.mul_le_mul_of_nonneg_right one (show 0 <= w by omega); omega
  next =>
    have e : r = 0 := by omega
    subst e; omega

theorem index_address (r w c i j : Int) (hr : Fix r) (hw : Fix w) (hc : Fix c) (h : fits r w c = true)
    (hi : 0 <= i /\ i < r) (hj : 0 <= j /\ j < w) :
    0 <= i * w + j /\ i * w + j < r * w /\ i * w + j + c < 4294967295 := by
  rw [index_iff r w c hr hw hc] at h; unfold Size at h
  have := Int.mul_nonneg hi.1 h.2.1.1
  have e := Int.mul_le_mul_of_nonneg_right (show i + 1 <= r by omega) h.2.1.1
  rw [Int.add_mul, Int.one_mul] at e; omega

-- Row blocks: the guard of every kernel checks (rows - 1) * stride + offset + width.
theorem index_row_block (r w c o k : Int) (hr : Fix r) (hw : Fix w) (hc : Fix c) (h : fits r w c = true)
    (h1 : 1 <= r) (ho : 0 <= o /\ 0 <= k /\ o + k <= w) :
    0 <= (r - 1) * w + o + k /\ (r - 1) * w + o + k <= r * w /\ r * w <= 4294967295 := by
  rw [index_iff r w c hr hw hc] at h; unfold Size at h
  have := Int.mul_nonneg (show 0 <= r - 1 by omega) h.2.1.1
  rw [Int.sub_mul, Int.one_mul] at *; omega

theorem index_smaller (r w c x y z : Int) (hr : Fix r) (hw : Fix w) (hc : Fix c) (h : fits r w c = true)
    (hx : 0 <= x /\ x <= r) (hy : 0 <= y /\ y <= w) (hz : 0 <= z /\ z <= c) :
    fits x y z = true := by
  rw [index_iff r w c hr hw hc] at h; unfold Size at h
  have := Int.mul_le_mul hx.2 hy.2 hy.1 h.1.1
  rw [index_iff x y z (by alien_bounds) (by alien_bounds) (by alien_bounds)]; unfold Size; omega

theorem index_symmetric (r w c : Int) (hr : Fix r) (hw : Fix w) (hc : Fix c) :
    fits r w c = fits w r c := by
  rw [Bool.eq_iff_iff, index_iff r w c hr hw hc, index_iff w r c hw hr hc, Int.mul_comm]; omega

theorem index_most_rows (w c : Int) (hw : 1 <= w /\ w <= 4294967295) (hc : Size c) :
    fits ((4294967295 - c) / w) w c = true /\ fits ((4294967295 - c) / w + 1) w c = false := by
  unfold Size at hc
  have := Int.ediv_nonneg (show 0 <= 4294967295 - c by omega) (show 0 <= w by omega)
  have := Int.ediv_le_self w (show 0 <= 4294967295 - c by omega)
  have := Int.ediv_mul_add_emod (4294967295 - c) w
  have := Int.emod_nonneg (4294967295 - c) (show Ne w 0 by omega)
  have := Int.emod_lt_of_pos (4294967295 - c) (show 0 < w by omega)
  rw [<- Bool.not_eq_true, index_iff _ _ _ (by alien_bounds) (by alien_bounds) (by alien_bounds),
    index_iff _ _ _ (by alien_bounds) (by alien_bounds) (by alien_bounds), Int.add_mul]
  unfold Size; omega

theorem index_extra_row (r w c : Int) (hr : 0 <= r /\ r < 4294967295) (hw : Size w) (hc : 0 <= c /\ c + w <= 4294967295) :
    fits r w (c + w) = fits (r + 1) w c := by
  unfold Size at hw
  rw [Bool.eq_iff_iff, index_iff _ _ _ (by alien_bounds) (by alien_bounds) (by alien_bounds),
    index_iff _ _ _ (by alien_bounds) (by alien_bounds) (by alien_bounds), Int.add_mul]
  unfold Size; omega

theorem index_no_stride (r c : Int) (hr : Fix r) (hc : Fix c) :
    fits r 0 c = true <-> Size r /\ Size c := by
  rw [index_iff r 0 c hr (lit (by decide)) hc, Int.mul_zero]; unfold Size; omega

theorem index_negative (r w c : Int) (hr : Fix r) (hw : Fix w) (hc : Fix c) (h : r < 0 \/ w < 0 \/ c < 0) :
    fits r w c = false := by
  rw [<- Bool.not_eq_true, index_iff r w c hr hw hc]; unfold Size; omega

/-! ## Blocks of an elementwise launch: at most 4096, 256 elements each per pass -/

theorem grid_exact (n : Int) (hn : Size n) :
    grid n = max 1 (min 4096 ((n + 255) / 256)) := by
  unfold Size at hn
  have one : (box 1).toInt = 1 := by decide
  have cap : (box 4096).toInt = 4096 := by decide
  have q := rounded n 255 256 (by omega) (by decide) (by decide)
  simp only [grid, AlienNative.ml_plan_pattern_fuse_grid_of, aFx61Lt, aFx61Gt, decide_eq_true_eq]
  unfold box at q one cap |-
  rw [q, one, cap, Int.max_def, Int.min_def]
  repeat' split
  all_goals first | omega | (rw [show ((Int64.ofInt _).toInt = _) from unbox (lit (by omega))]; done) | (rw [show ((Int64.ofInt _).toInt = _) from unbox (lit (by omega))]; omega)

theorem grid_range (n : Int) :
    1 <= grid n /\ grid n <= 4096 := by
  have one : (box 1).toInt = 1 := by decide
  have cap : (box 4096).toInt = 4096 := by decide
  simp only [grid, AlienNative.ml_plan_pattern_fuse_grid_of, aFx61Lt, aFx61Gt, decide_eq_true_eq]
  generalize aFx61Div _ _ = g
  unfold box at one cap
  rw [one, cap]
  split
  next => rw [one]; omega
  next => split
          next => rw [cap]; omega
          next => rw [Int64.ofInt_toInt]; omega

theorem grid_cover (n : Int) (hn : 1 <= n /\ n <= 1048576) :
    n <= 256 * grid n /\ 256 * grid n < n + 256 := by
  rw [grid_exact n (by unfold Size; omega)]; omega

theorem grid_growth (a b : Int) (ha : Size a) (hb : Size b) (h : a <= b) :
    grid a <= grid b := by
  rw [grid_exact a ha, grid_exact b hb]; omega

theorem grid_single (n : Int) (hn : Size n) :
    grid n = 1 <-> n <= 256 := by
  rw [grid_exact n hn]; omega

theorem grid_saturated (n : Int) (hn : Size n) :
    grid n = 4096 <-> 1048321 <= n := by
  rw [grid_exact n hn]; omega

theorem grid_busy_blocks (n c : Int) (hn : 1 <= n /\ n <= 4294967295) (hc : 0 <= c /\ c < grid n) :
    256 * c < n := by
  rw [grid_exact n (by unfold Size; omega)] at hc; omega

-- Thread e % 256 of one block reaches element e on pass e / 256 / grid of its grid-stride loop.
theorem grid_owner (n e : Int) :
    0 <= e / 256 % grid n /\ e / 256 % grid n < grid n /\
    256 * (e / 256 % grid n) + e % 256 + e / 256 / grid n * (256 * grid n) = e := by
  have g := grid_range n
  have := Int.emod_nonneg (e / 256) (show Ne (grid n) 0 by omega)
  have := Int.emod_lt_of_pos (e / 256) (show 0 < grid n by omega)
  have := Int.ediv_mul_add_emod (e / 256) (grid n)
  have : e / 256 / grid n * (256 * grid n) = 256 * (e / 256 / grid n * grid n) := by grind
  omega

theorem grid_one_pass (n e : Int) (hn : 1 <= n /\ n <= 1048576) (he : 0 <= e /\ e < n) :
    e / 256 < grid n := by
  have := grid_cover n hn; omega

theorem grid_passes (n e : Int) (hn : Size n) (he : 0 <= e /\ e < n) :
    e / 256 / grid n <= 4095 := by
  have x := grid_exact n hn; have g := grid_range n
  unfold Size at hn
  by_cases s : n <= 1048576
  next =>
    have := grid_one_pass n e (by omega) he
    rw [Int.ediv_eq_zero_of_lt (by omega) this]; omega
  next => rw [show grid n = 4096 by omega]; omega

-- The kernels add 256 * grid to a u32 index before they test it against n.
theorem grid_loop_index (n e : Int) (hn : 0 <= n /\ n <= 4293918720) (he : 0 <= e /\ e < n) :
    e + 256 * grid n < 4294967296 := by
  have := grid_range n; omega

theorem grid_empty (n : Int) (hn : -4294967296 <= n /\ n <= 0) :
    grid n = 1 := by
  have one : (box 1).toInt = 1 := by decide
  have q := rounded n 255 256 (by omega) (by decide) (by decide)
  simp only [grid, AlienNative.ml_plan_pattern_fuse_grid_of, aFx61Lt, decide_eq_true_eq]
  unfold box at q one |-
  rw [q, one, ite_eq_left (by omega), one]

/-! ## Buffers of an admitted session plan -/

private theorem rows_fix {b s : Int} (hb : Batch b) (hs : Rows s) : 1 <= b * s /\ b * s <= 137438953408 := by
  unfold Batch Rows at *
  have := Int.mul_le_mul hb.1 hs.1 (by omega) (by omega)
  have := Int.mul_le_mul hb.2 hs.2 (by omega) (by omega); omega

-- Column c of projection p in row r of head h, inside the packed Q | K | V rows.
theorem packed_slot (b s d h r p c : Int) (hb : Batch b) (hs : Rows s) (hd : Width d) (hf : fits (b * s) (3 * d) 0 = true)
    (hh : 0 <= h /\ h < b) (hr : 0 <= r /\ r < s) (hp : 0 <= p /\ p < 3) (hc : 0 <= c /\ c < d) :
    0 <= (h * s + r) * (3 * d) + p * d + c /\ (h * s + r) * (3 * d) + p * d + c < b * s * (3 * d) /\
    b * s * (3 * d) < 4294967296 := by
  have x := rows_fix hb hs
  unfold Width at hd; unfold Rows at hs
  rw [index_iff _ _ _ (by alien_bounds) (by alien_bounds) (lit (by decide))] at hf; unfold Size at hf
  have a := Int.mul_le_mul_of_nonneg_right (show h + 1 <= b by omega) (show 0 <= s by omega)
  have n := Int.mul_nonneg hh.1 (show 0 <= s by omega)
  rw [Int.add_mul, Int.one_mul] at a
  have m := Int.mul_nonneg (show 0 <= h * s + r by omega) (show 0 <= 3 * d by omega)
  have e := Int.mul_le_mul_of_nonneg_right (show h * s + r + 1 <= b * s by omega) (show 0 <= 3 * d by omega)
  rw [Int.add_mul (h * s + r), Int.one_mul] at e
  have o : p = 0 \/ p = 1 \/ p = 2 := by omega
  rcases o with o | o | o <;> subst o <;> omega

theorem packed_narrower (b s d : Int) (hb : Batch b) (hs : Rows s) (hd : Width d) (hf : fits (b * s) (3 * d) 0 = true) :
    fits (b * s) (2 * d) 0 = true /\ fits (b * s) d 0 = true := by
  have x := rows_fix hb hs; unfold Width at hd
  have f : forall y, 0 <= y /\ y <= 3 * d -> fits (b * s) y 0 = true := fun y hy =>
    index_smaller (b * s) (3 * d) 0 (b * s) y 0 (by alien_bounds) (by alien_bounds) (lit (by decide)) hf (by omega) hy (by decide)
  exact And.intro (f _ (by omega)) (f _ (by omega))

-- Launch guard of the head backward kernel: elements plus one full stride fit u32.
theorem head_loop_guard (b w : Int) (hb : Batch b) (hw : 1 <= w /\ w <= 4294967295) (hf : fits b w 1048576 = true) :
    b * w + 256 * grid (b * w) <= 4294967295 := by
  unfold Batch at hb
  rw [index_iff b w _ (by alien_bounds) (by alien_bounds) (lit (by decide))] at hf
  have := Int.mul_nonneg (show 0 <= b by omega) (show 0 <= w by omega)
  have := grid_range (b * w); omega

-- The pooled gradient has a third of a packed row for every head, so its launch needs no admission check of its own.
theorem pooled_loop_guard (b s d : Int) (hb : Batch b) (hs : Rows s) (hd : Width d) (hf : fits (b * s) (3 * d) 0 = true) :
    b * d + 256 * grid (b * d) <= 4294967295 := by
  have x := rows_fix hb hs
  unfold Batch at hb; unfold Width at hd; unfold Rows at hs
  rw [index_iff _ _ _ (by alien_bounds) (by alien_bounds) (lit (by decide))] at hf
  have := Int.mul_nonneg (show 0 <= b by omega) (show 0 <= d by omega)
  have y := Int.mul_le_mul_of_nonneg_left hs.1 (show 0 <= b by omega)
  have z := Int.mul_le_mul_of_nonneg_right y (show 0 <= 3 * d by omega)
  have w : b * 1 * (3 * d) = 3 * (b * d) := by grind
  have := grid_range (b * d); omega

-- The concat kernel walks each feature row in steps of 256.
theorem feature_loop_index (b w r j : Int) (hb : Batch b) (hw : 1 <= w /\ w <= 4294967295) (hf : fits b w 256 = true)
    (hr : 0 <= r /\ r < b) (hj : 0 <= j /\ j < w) :
    r * w + j < 4294967296 /\ j + 256 < 4294967295 := by
  unfold Batch at hb
  have a := index_address b w 256 r j (by alien_bounds) (by alien_bounds) (lit (by decide)) hf hr hj
  have := Int.mul_nonneg hr.1 (show 0 <= w by omega); omega

/-! ## Column blocks of the 16-bit forward kernels, the only callers of the block root -/

theorem block_exact (d : Int) (hd : Fix d) :
    block d = if d % 64 = 0 then 64 else 32 := by
  have w : (box 64).toInt = 64 := by decide
  have z : (box 0).toInt = 0 := by decide
  have m := remainder (a := box d) (b := box 64) (by omega)
  rw [unbox hd, w] at m
  simp only [block, AlienNative.ml_cuda_flash_attn_plan_dc16, aFx61Eq, z]
  unfold box at m |-
  rw [m]
  by_cases h : d % 64 = 0
  next => simp only [h, decide_true, Bool.not_true, Bool.or_false, Bool.false_eq_true, ite_false, ite_true]; decide
  next =>
    have k : Not (0 = d % 64) := by omega
    simp only [k, h, decide_false, Bool.not_false, Bool.or_true, ite_false, ite_true]; decide

theorem block_divides (d : Int) (hd : Fix d) (h : d % 32 = 0) :
    d % block d = 0 := by
  rw [block_exact d hd]; split <;> omega

theorem block_stages (d : Int) (hd : Width d) (h : d % 32 = 0) :
    1 <= d / block d /\ d / block d <= 7 := by
  unfold Width at hd; rw [block_exact d (by alien_bounds)]; split <;> omega

theorem block_column (d c : Int) (hd : Width d) (h : d % 32 = 0) (hc : 0 <= c /\ c < d) :
    c / block d < d / block d /\ c / block d * block d + block d <= d := by
  unfold Width at hd; rw [block_exact d (by alien_bounds)]; split <;> omega

-- 16-byte vectors per tile row. The loader masks and shifts the thread index by this count.
theorem block_vectors (d : Int) (hd : Fix d) :
    (2 * block d / 16 = 4 \/ 2 * block d / 16 = 8) /\ 2 * block d % 16 = 0 := by
  rw [block_exact d hd]; split <;> omega

-- Two stages of Q and K tiles with eight padding columns, the per-warp column sums and the pooled weights.
theorem forward_shared_memory (s d : Int) (hs : Rows s) (hd : Fix d) :
    4 * (padded s * ((block d + 8) * 2)) + 4 * (padded s / 16 * padded s) + 4 * padded s <= 38144 := by
  rw [block_exact d hd]
  rcases padded_cases s hs with h | h | h | h <;> rw [h] <;> split <;> omega

/-! ## Register ceilings of the backward kernels -/

theorem cap_half_exact (s d : Int) (p : Bool) (hs : Fix s) (hd : Fix d) :
    cap16 s d p = if p then (if 48 <= s then 136 else 0) else if s = 32 /\ d = 128 then 112 else 0 := by
  simp only [cap16, AlienNative.ml_cuda_flash_attn_plan_fa16_bwd_maxreg, aFx61Ge, aFx61Eq, unbox hs, unbox hd,
    show (box 48).toInt = 48 by decide, show (box 32).toInt = 32 by decide, show (box 128).toInt = 128 by decide]
  cases p <;> simp only [Bool.true_and, Bool.false_and, Bool.not_true, Bool.not_false, Bool.and_eq_true, decide_eq_true_eq,
    Bool.false_eq_true, ite_true, ite_false, ge_iff_le] <;> split <;> decide

theorem cap_half_valid (s d : Int) (p : Bool) (hs : Fix s) (hd : Fix d) :
    0 <= cap16 s d p /\ cap16 s d p <= 136 /\ cap16 s d p % 8 = 0 := by
  rw [cap_half_exact s d p hs hd]; repeat' split
  all_goals omega

theorem cap_half_pooled (s d : Int) (hs : Rows s) (hd : Fix d) :
    0 < cap16 (padded s) d true <-> 33 <= s := by
  have e := padded_exact s (by unfold Rows at hs; unfold Size; omega)
  unfold Rows at hs
  rw [cap_half_exact _ d true (by alien_bounds) hd]; simp only [ite_true]; split <;> omega

theorem cap_half_tensor (s d : Int) (hs : Rows s) (hd : Fix d) :
    0 < cap16 (padded s) d false <-> (17 <= s /\ s <= 32) /\ d = 128 := by
  have e := padded_exact s (by unfold Rows at hs; unfold Size; omega)
  unfold Rows at hs
  rw [cap_half_exact _ d false (by alien_bounds) hd]; simp only [Bool.false_eq_true, ite_false]; split <;> omega

theorem cap_strict_exact (s m : Int) (p b : Bool) (hs : Fix s) (hm : Fix m) :
    cap32 s m p b = if s = 64 then (if p then 128 else 168) else if b = false then 0 else
      if p then (if m = 1 then 64 else if m = 3 then 96 else 0) else if m = 2 then 80 else 0 := by
  simp only [cap32, AlienNative.ml_cuda_flash_attn_plan_fa32_bwd_maxreg, aFx61Eq, unbox hs, unbox hm,
    show (box 64).toInt = 64 by decide, show (box 1).toInt = 1 by decide, show (box 2).toInt = 2 by decide,
    show (box 3).toInt = 3 by decide]
  cases p <;> cases b <;> simp only [Bool.true_and, Bool.false_and, Bool.not_true, Bool.not_false, decide_eq_true_eq,
    Bool.false_eq_true, Bool.true_eq_false, ite_true, ite_false] <;> repeat' split
  all_goals first | decide | omega

theorem cap_strict_valid (s m : Int) (p b : Bool) (hs : Fix s) (hm : Fix m) :
    0 <= cap32 s m p b /\ cap32 s m p b <= 168 /\ cap32 s m p b % 8 = 0 := by
  rw [cap_strict_exact s m p b hs hm]; repeat' split
  all_goals omega

theorem cap_strict_full (m : Int) (p b : Bool) (hm : Fix m) :
    cap32 64 m p b = if p then 128 else 168 := by
  rw [cap_strict_exact 64 m p b (lit (by decide)) hm]; simp only [ite_true]

theorem cap_strict_unbiased (s m : Int) (p : Bool) (hs : Fix s) (hm : Fix m) (h : Not (s = 64)) :
    cap32 s m p false = 0 := by
  rw [cap_strict_exact s m p false hs hm]; simp only [h, ite_true, ite_false]

-- The pooled strict kernel caps every padded row count except 32.
theorem cap_strict_pooled (s : Int) (hs : 1 <= s /\ s <= 63) :
    cap32 s (padded s / 16) true true = if s <= 16 then 64 else if 33 <= s /\ s <= 48 then 96 else 0 := by
  have e := padded_exact s (by unfold Size; omega)
  rw [cap_strict_exact s _ true true (by alien_bounds) (by alien_bounds)]
  simp only [show Not (s = 64) by omega, ite_true, ite_false, Bool.true_eq_false]; repeat' split
  all_goals omega

/-! ## Batch splits of the LayerNorm backward and embedding scatter -/

theorem split_rows (b r : Int) (hr : 0 <= r /\ r < b) :
    0 <= r / ((b + splits - 1) / splits) /\ r / ((b + splits - 1) / splits) < splits := by
  rw [show splits = 8 by decide]
  refine And.intro (Int.ediv_nonneg hr.1 (by omega)) (Int.ediv_lt_of_lt_mul (by omega) (by omega))

theorem split_balance (b : Int) :
    b <= (b + splits - 1) / splits * splits /\ (b + splits - 1) / splits * splits < b + 8 := by
  rw [show splits = 8 by decide]; omega

-- Partial sums hold one row per split and position. At most 512 rows, so one column sum launch folds them.
theorem split_partials (b s r p : Int) (hs : Rows s) (hr : 0 <= r /\ r < b) (hp : 0 <= p /\ p < s) :
    r / ((b + splits - 1) / splits) * s + p < splits * s /\ splits * s <= 512 := by
  have o := split_rows b r hr
  have e : splits = 8 := by decide
  unfold Rows at hs
  have x := Int.mul_le_mul_of_nonneg_right (show r / ((b + splits - 1) / splits) + 1 <= splits by omega) (show 0 <= s by omega)
  rw [Int.add_mul, Int.one_mul] at x
  have : splits * s = 8 * s := by rw [e]
  omega

/-! ## AVal bridges for the roots outside the generated fragment -/

private theorem literal {n : Int} (h : 0 <= n /\ n <= 4294967296) : alienInFix61I64 (box n) := by
  unfold alienInFix61I64; rw [unbox (by alien_bounds)]; alien_bounds

theorem padded_bridge [AValModel] (s : Int64) (hs : alienInFix61I64 s) :
    ml_cuda_flash_attn_plan_fa_sp (aOfI64 s) = aOfI64 (AlienNative.ml_cuda_flash_attn_plan_fa_sp s) := by
  simp only [ml_cuda_flash_attn_plan_fa_sp, AlienNative.ml_cuda_flash_attn_plan_fa_sp, aIn61_aOfI64 hs, aGuard, ite_true,
    show AVal.int 15 = aOfI64 (box 15) from rfl, show AVal.int 16 = aOfI64 (box 16) from rfl,
    aFxAdd_aOfI64 s _ hs (literal (n := 15) (by decide)),
    aFxDiv_aOfI64 _ _ (aFx61Add_inFix61 _ _) (literal (n := 16) (by decide)) (by decide),
    aFxMul_aOfI64 _ _ (literal (n := 16) (by decide)) (aFx61Div_inFix61 _ _), aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]

theorem index_bridge [AValModel] (r w c : Int64) (hr : alienInFix61I64 r) (hw : alienInFix61I64 w) (hc : alienInFix61I64 c) :
    ml_cuda_flash_attn_plan_fa_index_ok_p (aOfI64 r) (aOfI64 w) (aOfI64 c) =
    aOfBool (AlienNative.ml_cuda_flash_attn_plan_fa_index_ok_p r w c) := by
  have zero := literal (n := 0) (by decide)
  have lim := literal (n := 4294967296) (by decide)
  have top := literal (n := 4294967295) (by decide)
  simp only [ml_cuda_flash_attn_plan_fa_index_ok_p, AlienNative.ml_cuda_flash_attn_plan_fa_index_ok_p, aIn61_aOfI64 hr, aIn61_aOfI64 hw,
    aIn61_aOfI64 hc, aGuard, ite_true, show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 4294967296 = aOfI64 (box 4294967296) from rfl,
    show AVal.int 4294967295 = aOfI64 (box 4294967295) from rfl, aFxGe_aOfI64 r _ hr zero, aFxGe_aOfI64 w _ hw zero, aFxGe_aOfI64 c _ hc zero,
    aFxLt_aOfI64 r _ hr lim, aFxLt_aOfI64 w _ hw lim, aFxLt_aOfI64 c _ hc lim, aFxEq_aOfI64 w _ hw zero, aFxSub_aOfI64 _ c top hc]
  by_cases hz : w.toInt = 0
  next =>
    have e : aFx61Eq w (box 0) = true := by simp [aFx61Eq, hz, show (box 0).toInt = 0 by decide]
    simp only [e, aTruth_aOfBool, ite_true, aOfBool_and_ite, Bool.true_or]
  next =>
    simp only [aFxDiv_aOfI64 _ w (aFx61Sub_inFix61 _ _) hw hz, aFxLe_aOfI64 r _ hr (aFx61Div_inFix61 _ _), aTruth_aOfBool, aOfBool_and_ite, aOfBool_or_ite]

theorem block_bridge [AValModel] (d : Int64) (b : Bool) (hd : alienInFix61I64 d) :
    ml_cuda_flash_attn_plan_dc16 (aOfI64 d) (aOfBool b) = aOfI64 (AlienNative.ml_cuda_flash_attn_plan_dc16 d b) := by
  have w := literal (n := 64) (by decide)
  simp only [ml_cuda_flash_attn_plan_dc16, AlienNative.ml_cuda_flash_attn_plan_dc16, aIn61_aOfI64 hd, aGuard, ite_true,
    show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 64 = aOfI64 (box 64) from rfl, show AVal.int 32 = aOfI64 (box 32) from rfl,
    aFxMod_aOfI64 d _ hd w (by decide), aFxEq_aOfI64 _ _ (literal (n := 0) (by decide)) (aFx61Mod_inFix61 _ _), aNot_aOfBool, aOfBool_or_ite, aTruth_aOfBool,
    aRet61_ite, aRet61_aOfI64 w, aRet61_aOfI64 (literal (n := 32) (by decide)), aOfI64_ofInt_ite]

theorem cap_half_bridge [AValModel] (s d : Int64) (p : Bool) (hs : alienInFix61I64 s) (hd : alienInFix61I64 d) :
    ml_cuda_flash_attn_plan_fa16_bwd_maxreg (aOfI64 s) (aOfI64 d) (aOfBool p) =
    aOfI64 (AlienNative.ml_cuda_flash_attn_plan_fa16_bwd_maxreg s d p) := by
  have at0 := literal (n := 0) (by decide)
  simp only [ml_cuda_flash_attn_plan_fa16_bwd_maxreg, AlienNative.ml_cuda_flash_attn_plan_fa16_bwd_maxreg, aIn61_aOfI64 hs, aIn61_aOfI64 hd,
    aGuard, ite_true, show AVal.int 48 = aOfI64 (box 48) from rfl, show AVal.int 32 = aOfI64 (box 32) from rfl,
    show AVal.int 128 = aOfI64 (box 128) from rfl, show AVal.int 136 = aOfI64 (box 136) from rfl, show AVal.int 112 = aOfI64 (box 112) from rfl,
    show AVal.int 0 = aOfI64 (box 0) from rfl, aFxGe_aOfI64 s _ hs (literal (n := 48) (by decide)), aFxEq_aOfI64 s _ hs (literal (n := 32) (by decide)),
    aFxEq_aOfI64 d _ hd (literal (n := 128) (by decide)), aNot_aOfBool, aTruth_aOfBool, aOfBool_and_ite, aRet61_ite,
    aRet61_aOfI64 (literal (n := 136) (by decide)), aRet61_aOfI64 (literal (n := 112) (by decide)), aRet61_aOfI64 at0, aOfI64_ofInt_ite]

theorem cap_strict_bridge [AValModel] (s m : Int64) (p b : Bool) (hs : alienInFix61I64 s) (hm : alienInFix61I64 m) :
    ml_cuda_flash_attn_plan_fa32_bwd_maxreg (aOfI64 s) (aOfI64 m) (aOfBool p) (aOfBool b) =
    aOfI64 (AlienNative.ml_cuda_flash_attn_plan_fa32_bwd_maxreg s m p b) := by
  simp only [ml_cuda_flash_attn_plan_fa32_bwd_maxreg, AlienNative.ml_cuda_flash_attn_plan_fa32_bwd_maxreg, aIn61_aOfI64 hs, aIn61_aOfI64 hm,
    aGuard, ite_true, show AVal.int 64 = aOfI64 (box 64) from rfl, show AVal.int 1 = aOfI64 (box 1) from rfl, show AVal.int 2 = aOfI64 (box 2) from rfl,
    show AVal.int 3 = aOfI64 (box 3) from rfl, show AVal.int 128 = aOfI64 (box 128) from rfl, show AVal.int 168 = aOfI64 (box 168) from rfl,
    show AVal.int 80 = aOfI64 (box 80) from rfl, show AVal.int 96 = aOfI64 (box 96) from rfl, show AVal.int 0 = aOfI64 (box 0) from rfl,
    aFxEq_aOfI64 s _ hs (literal (n := 64) (by decide)), aFxEq_aOfI64 m _ hm (literal (n := 1) (by decide)),
    aFxEq_aOfI64 m _ hm (literal (n := 2) (by decide)), aFxEq_aOfI64 m _ hm (literal (n := 3) (by decide)), aNot_aOfBool, aTruth_aOfBool,
    aOfBool_and_ite, aRet61_ite, aRet61_aOfI64 (literal (n := 128) (by decide)), aRet61_aOfI64 (literal (n := 168) (by decide)),
    aRet61_aOfI64 (literal (n := 64) (by decide)), aRet61_aOfI64 (literal (n := 80) (by decide)), aRet61_aOfI64 (literal (n := 96) (by decide)),
    aRet61_aOfI64 (literal (n := 0) (by decide)), aOfI64_ofInt_ite]

theorem grid_bridge [AValModel] (n : Int64) (hn : alienInFix61I64 n) :
    ml_plan_pattern_fuse_grid_of (aOfI64 n) = aOfI64 (AlienNative.ml_plan_pattern_fuse_grid_of n) := by
  have one := literal (n := 1) (by decide); have cap := literal (n := 4096) (by decide)
  have g := aFx61Div_inFix61 (aFx61Add n (box 255)) (box 256)
  simp only [ml_plan_pattern_fuse_grid_of, AlienNative.ml_plan_pattern_fuse_grid_of, aIn61_aOfI64 hn, aGuard, ite_true,
    show AVal.int 255 = aOfI64 (box 255) from rfl, show AVal.int 256 = aOfI64 (box 256) from rfl, show AVal.int 1 = aOfI64 (box 1) from rfl,
    show AVal.int 4096 = aOfI64 (box 4096) from rfl, aFxAdd_aOfI64 n _ hn (literal (n := 255) (by decide)),
    aFxDiv_aOfI64 _ _ (aFx61Add_inFix61 _ _) (literal (n := 256) (by decide)) (by decide), aFxLt_aOfI64 _ _ g one, aFxGt_aOfI64 _ _ g cap,
    aTruth_aOfBool, aRet61_ite, aRet61_aOfI64 one, aRet61_aOfI64 cap, aRet61_aOfI64 g, aOfI64_ofInt_ite, Int64.ofInt_toInt]

/-! ## Dtype, shape and thread roots over boxed values -/

private theorem in61 {n : Int} (h : Fix n) : aIn61 (AVal.int n) = true := alien_in61_of_bounds h

theorem dtype_iff [AValModel] (dt : String) :
    dtype dt = true <-> dt = "f32" \/ Half dt := by
  unfold dtype Half ml_cuda_flash_attn_plan_fa_dt_ok_p
  simp only [aIsSym, aGuardTy, ite_true, aEq, aTruth_aBool, decide_eq_true_eq]
  by_cases a : dt = "f32"
  next => simp [a]
  by_cases b : dt = "bf16"
  next => simp [b]
  by_cases c : dt = "f16" <;> simp [a, b, c]

private theorem shape_eq [AValModel] (dt : String) (s d : Int) (hs : Fix s) (hd : Fix d) :
    shape dt s d = true <-> dtype dt = true /\ Rows s /\ Width d /\ d % (if dt = "f32" then 64 else 32) = 0 := by
  have es : aOfI64 (box s) = AVal.int s := by rw [aOfI64, unbox hs]
  have ed : aOfI64 (box d) = AVal.int d := by rw [aOfI64, unbox hd]
  have fs : alienInFix61I64 (box s) := by unfold alienInFix61I64; rw [unbox hs]; exact hs
  have fd : alienInFix61I64 (box d) := by unfold alienInFix61I64; rw [unbox hd]; exact hd
  have pick : (if aTruth (aEq (AVal.sym dt) (AVal.sym "f32")) then AVal.int 64 else AVal.int 32) =
      aOfI64 (box (if dt = "f32" then 64 else 32)) := by
    simp only [aEq, aTruth_aBool, decide_eq_true_eq]; split <;> rfl
  have m : (box (if dt = "f32" then 64 else 32)).toInt = if dt = "f32" then 64 else 32 := by split <;> decide
  have pos : 0 < (if dt = "f32" then (64 : Int) else 32) /\ (if dt = "f32" then (64 : Int) else 32) <= 256 := by split <;> omega
  have q := remainder (a := box d) (b := box (if dt = "f32" then 64 else 32)) (by rw [m]; omega)
  unfold shape ml_cuda_flash_attn_plan_fa_shape_ok_p dtype
  rw [pick]
  simp only [aIsSym, aGuardTy, ite_true, in61 hs, in61 hd, aGuard]
  rw [<- es, <- ed]
  simp only [show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 1 = aOfI64 (box 1) from rfl,
    show AVal.int 64 = aOfI64 (box 64) from rfl, show AVal.int 32 = aOfI64 (box 32) from rfl,
    show AVal.int 256 = aOfI64 (box 256) from rfl, aFxGe_aOfI64 _ _ fs (literal (n := 1) (by decide)), aFxLe_aOfI64 _ _ fs (literal (n := 64) (by decide)),
    aFxGe_aOfI64 _ _ fd (literal (n := 32) (by decide)), aFxLe_aOfI64 _ _ fd (literal (n := 256) (by decide)),
    aFxMod_aOfI64 (box d) (box (if dt = "f32" then 64 else 32)) fd (literal (by omega)) (by rw [m]; omega), aFxEq_aOfI64 _ _ (literal (n := 0) (by decide)) (aFx61Mod_inFix61 _ _), aTruth_aOfBool]
  unfold Rows Width
  simp only [aOfBool_and_ite, aTruth_aOfBool, Bool.and_eq_true]
  simp only [aFx61Ge, aFx61Le, aFx61Eq, decide_eq_true_eq, q, m, unbox hs, unbox hd,
    show (box 0).toInt = 0 by decide, show (box 1).toInt = 1 by decide, show (box 64).toInt = 64 by decide,
    show (box 32).toInt = 32 by decide, show (box 256).toInt = 256 by decide]
  generalize d % _ = v
  constructor <;> intro h
  next => exact And.intro h.1 (by have := h.2; omega)
  next => exact And.intro h.1 (by have := h.2; omega)

theorem shape_half_iff [AValModel] (dt : String) (s d : Int) (h : Half dt) (hs : Fix s) (hd : Fix d) :
    shape dt s d = true <-> Rows s /\ Width d /\ d % 32 = 0 := by
  have t := (dtype_iff dt).mpr (Or.inr h)
  rw [shape_eq dt s d hs hd, ite_eq_right (by unfold Half at h; rcases h with e | e <;> subst e <;> decide)]
  simp only [t, true_and]

theorem shape_strict_iff [AValModel] (s d : Int) (hs : Fix s) (hd : Fix d) :
    shape "f32" s d = true <-> Rows s /\ Width d /\ d % 64 = 0 := by
  have t := (dtype_iff "f32").mpr (Or.inl rfl)
  rw [shape_eq "f32" s d hs hd]; simp only [t, true_and, ite_true]

theorem shape_other_types [AValModel] (dt : String) (s d : Int) (h : Not (dt = "f32" \/ Half dt)) (hs : Fix s) (hd : Fix d) :
    shape dt s d = false := by
  rw [<- Bool.not_eq_true, shape_eq dt s d hs hd, dtype_iff dt]; exact fun e => h e.1

theorem shape_strict_covers_half [AValModel] (dt : String) (s d : Int) (h : Half dt) (hs : Fix s) (hd : Fix d)
    (hf : shape "f32" s d = true) :
    shape dt s d = true := by
  rw [shape_strict_iff s d hs hd] at hf; rw [shape_half_iff dt s d h hs hd]; omega

theorem shape_fewer_rows [AValModel] (dt : String) (s r d : Int) (hs : Fix s) (hd : Fix d) (hf : shape dt s d = true)
    (hr : 1 <= r /\ r <= s) :
    shape dt r d = true := by
  rw [shape_eq dt s d hs hd] at hf
  rw [shape_eq dt r d (by have := hf.2.1; unfold Rows at this; alien_bounds) hd]
  exact And.intro hf.1 (And.intro (by have := hf.2.1; unfold Rows at *; omega) hf.2.2)

-- Row stride and column offsets of the packed rows, in units of one 16-byte vector.
theorem shape_vector_stride [AValModel] (dt : String) (s d p : Int) (hs : Fix s) (hd : Fix d) (hf : shape dt s d = true) :
    3 * d % 8 = 0 /\ p * d % 8 = 0 := by
  rw [shape_eq dt s d hs hd] at hf
  have m : d % 32 = 0 := by have := hf.2.2.2; split at this <;> omega
  have e : p * d = 32 * (p * (d / 32)) := by
    have : d = 32 * (d / 32) := by omega
    grind
  omega

theorem shape_column_blocks [AValModel] (dt : String) (s d : Int) (hs : Fix s) (hd : Fix d) (hf : shape dt s d = true) :
    d % block d = 0 /\ 1 <= d / block d /\ d / block d <= 7 := by
  rw [shape_eq dt s d hs hd] at hf
  have m : d % 32 = 0 := by have := hf.2.2.2; split at this <;> omega
  exact And.intro (block_divides d hd m) (block_stages d hf.2.2.1 m)

private theorem threads_eq [AValModel] (dt : String) (s : Int) (hs : Size s) :
    threads dt s = if dt = "f32" then 256 else 2 * padded s := by
  have f : Fix s := by unfold Size at hs; alien_bounds
  have e := padded_exact s hs
  unfold Size at hs
  have g : alienInFix61I64 (box s) := by unfold alienInFix61I64; rw [unbox f]; exact f
  have r : ml_cuda_flash_attn_plan_fa_sp (AVal.int s) = aOfI64 (AlienNative.ml_cuda_flash_attn_plan_fa_sp (box s)) := by
    rw [show AVal.int s = aOfI64 (box s) by rw [aOfI64, unbox f], padded_bridge (box s) g]
  have m : (aFx61Mul (box 2) (AlienNative.ml_cuda_flash_attn_plan_fa_sp (box s))).toInt = 2 * padded s := by
    simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt, show (box 2).toInt = 2 by decide, alien_fxWrap_of_bounds (n := 2) (lit (by decide)),
      alien_fxWrap_of_bounds (n := padded s) (by alien_bounds)]
    rw [alien_fxWrap_idemp]; exact alien_fxWrap_of_bounds (by alien_bounds)
  have v : alienInFix61I64 (AlienNative.ml_cuda_flash_attn_plan_fa_sp (box s)) := aFx61Mul_inFix61 _ _
  unfold threads ml_cuda_flash_attn_plan_fa_threads
  simp only [aIsSym, aGuardTy, ite_true, in61 f, aGuard, aEq, aTruth_aBool, decide_eq_true_eq, r, show AVal.int 2 = aOfI64 (box 2) from rfl,
    aFxMul_aOfI64 (box 2) _ (literal (by decide)) v]
  split
  next => rfl
  next => rw [aRet61_aOfI64 (aFx61Mul_inFix61 _ _)]; exact m

theorem threads_half [AValModel] (dt : String) (s : Int) (h : Not (dt = "f32")) (hs : Size s) :
    threads dt s = 2 * padded s := by
  rw [threads_eq dt s hs]; simp only [h, ite_false]

theorem threads_strict [AValModel] (s : Int) (hs : Size s) :
    threads "f32" s = 16 * 16 := by
  rw [threads_eq "f32" s hs]; simp only [ite_true]; rfl

theorem threads_whole_warps [AValModel] (dt : String) (s : Int) (hs : Rows s) :
    threads dt s % 32 = 0 /\ 32 <= threads dt s /\ threads dt s <= 256 := by
  have c := padded_cases s hs; unfold Rows at hs
  rw [threads_eq dt s (by unfold Size; omega)]; split <;> omega

-- Each warp owns two fragment rows per lane group, eight rows apart, and both stay in the padded tile.
theorem threads_fragment_rows [AValModel] (dt : String) (s t : Int) (h : Half dt) (hs : Rows s) (ht : 0 <= t /\ t < threads dt s) :
    16 * (t / 32) + t % 32 / 4 + 8 < padded s := by
  have c := padded_cases s hs; unfold Rows at hs
  rw [threads_half dt s (by unfold Half at h; rcases h with e | e <;> subst e <;> decide) (by unfold Size; omega)] at ht; omega

-- Column sums keep one thread for every padded key row.
theorem threads_cover_rows [AValModel] (dt : String) (s j : Int) (hs : Rows s) (hj : 0 <= j /\ j < padded s) :
    j < threads dt s := by
  have c := padded_cases s hs; unfold Rows at hs
  rw [threads_eq dt s (by unfold Size; omega)]; split <;> omega

-- Every thread copies the same number of 16-byte vectors of a staged tile.
theorem threads_copy_share [AValModel] (dt : String) (s d : Int) (h : Half dt) (hs : Rows s) (hd : Fix d) :
    padded s * (2 * block d / 16) = threads dt s * (block d / 16) := by
  have v := block_exact d hd; have c := padded_cases s hs; unfold Rows at hs
  rw [threads_half dt s (by unfold Half at h; rcases h with e | e <;> subst e <;> decide) (by unfold Size; omega), v]
  rcases c with c | c | c | c <;> rw [c] <;> repeat' split
  all_goals omega

theorem threads_warp_tiles [AValModel] (dt : String) (s : Int) (h : Half dt) (hs : Rows s) :
    16 * (threads dt s / 32) = padded s := by
  have c := padded_cases s hs; unfold Rows at hs
  rw [threads_half dt s (by unfold Half at h; rcases h with e | e <;> subst e <;> decide) (by unfold Size; omega)]; omega

end FlashAttnLaunchProofs
