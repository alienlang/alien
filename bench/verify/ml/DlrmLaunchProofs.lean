-- @alien-proof: extracted
-- @alien-extraction-check: bench/verify/run_verify.aln
/- Fused DLRM launch geometry. The training caller is
   ml.cuda_dlrm_train_fused/dlrm-fused-train-plan-build, reached from
   ml.recsys_trainer through dlrm-fused-train-plan-compile!. The inference
   caller is the exported ml.cuda_dlrm_fused/dlrm-fused-plan-compile!. Only
   that module uses the padded stride root, in dlrm-cfg-ok-p,
   dlrm-fused-pack-params and the planner. dlrm_launch_roots.txt lists the
   18 roots from cuda_ptx_util, cuda_dlrm_fused, cuda_dlrm_train_fused and
   cuda_dlrm_train_kernels.

   Dim is the positive u32 index domain enforced by the plan admission
   checks. Launch theorems restate the index formulas in the PTX comments;
   they do not extract PTX text, list-valued grid wrappers or caller wiring,
   and they do not prove GPU behavior. The plan gate checks concrete wiring.
   Bridges cover signed fixnums, not just well-shaped plans. -/
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import DlrmLaunchExtracted

namespace DlrmLaunchProofs
open AlienPrelude AlienTypedPrelude AlienSimp DlrmLaunchExtracted

-- Representation adapters, with no launch decisions or indexing arithmetic.
abbrev Fix (x : Int) := alienInFix61 x
abbrev Dim (x : Int) := 1 <= x /\ x <= 4294967295
abbrev Cap (x : Int) := 1 <= x /\ x <= 4096
abbrev box := Int64.ofInt
abbrev tiles (a b : Int) := (AlienNative.ml_cuda_ptx_util_ceil_div (box a) (box b)).toInt
abbrev fits (a b : Int) := AlienNative.ml_cuda_ptx_util_index_ok_p (box a) (box b)
abbrev shape (a b : Int) := AlienNative.ml_cuda_dlrm_fused_dlrm_index_ok_p (box a) (box b)
abbrev pairs (t : Int) := (AlienNative.ml_cuda_dlrm_fused_dlrm_num_pairs (box t)).toInt
abbrev inter (t d : Int) := (AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim (box t) (box d)).toInt
abbrev stride (t d : Int) (p : Bool) := (AlienNative.ml_cuda_dlrm_fused_dlrm_inter_stride (box t) (box d) p).toInt
abbrev admits (b t d s : Int) := AlienNative.ml_cuda_dlrm_fused_dlrm_dot_interact_concat_args_ok_p (box b) (box t) (box d) (box s)
abbrev rows (n : Int) := (AlienNative.ml_cuda_dlrm_fused_br_rows_per_cta (box n)).toInt
abbrev splits (m n : Int) := (AlienNative.ml_cuda_dlrm_train_fused_dlrm_train_splits_for (box m) (box n)).toInt
abbrev concatT := AlienNative.ml_cuda_dlrm_fused_dlrm_dot_interact_concat_threads.toInt
abbrev biasT := AlienNative.ml_cuda_dlrm_fused_dlrm_bias_relu_inplace_threads.toInt
abbrev lossT := AlienNative.ml_cuda_dlrm_train_fused_dlrm_skinny_out_loss_bwd_threads.toInt
abbrev reluT := AlienNative.ml_cuda_dlrm_train_fused_dlrm_relu_bwd_colsum_threads.toInt
abbrev finalT := AlienNative.ml_cuda_dlrm_train_fused_dlrm_colsum_final_threads.toInt
abbrev dotT := AlienNative.ml_cuda_dlrm_train_fused_dlrm_dot_interact_bwd_threads.toInt
abbrev headT := AlienNative.ml_cuda_dlrm_train_kernels_dlrm_out_bwd_relu_colsum_threads.toInt
abbrev smallT := AlienNative.ml_cuda_dlrm_train_kernels_dlrm_smallk_bias_relu_threads.toInt
abbrev copyT := AlienNative.ml_cuda_dlrm_train_kernels_dlrm_copy_cols_threads.toInt

private theorem unbox {n : Int} (h : Fix n) : (box n).toInt = n := by
  apply alien_i64_ofInt_toInt <;> unfold Fix alienInFix61 aFxHalf at h <;> omega

private theorem dim_box {n : Int} (h : Dim n) : (box n).toInt = n := by
  apply unbox; unfold Dim at h; alien_bounds

private theorem quotient {a b : Int64} (ha : 0 <= a.toInt) (hb : 0 < b.toInt)
    (hh : a.toInt < aFxHalf) : (aFx61Div a b).toInt = a.toInt / b.toInt := by
  have hl := Int.ediv_nonneg ha (Int.le_of_lt hb)
  have hu := Int.ediv_le_self b.toInt ha
  have eq : Int.fdiv a.toInt b.toInt = a.toInt / b.toInt := by
    rw [Int.fdiv_eq_ediv]; simp [Int.le_of_lt hb]
  rw [aFx61Div, aFx61OfInt_toInt, eq, alien_fxWrap_of_bounds (by unfold alienInFix61; omega)]

private theorem product {a b : Int64} (ha : 0 <= a.toInt /\ a.toInt <= 1073741823)
    (hb : 0 <= b.toInt /\ b.toInt <= 1073741823) : (aFx61Mul a b).toInt = a.toInt * b.toInt := by
  have lo := Int.mul_nonneg ha.1 hb.1
  have hi := Int.mul_le_mul ha.2 hb.2 hb.1 (by omega)
  simp only [aFx61Mul, aFx61OfInt_toInt, aFxMulInt,
    alien_fxWrap_of_bounds (n := a.toInt) (by alien_bounds), alien_fxWrap_of_bounds (n := b.toInt) (by alien_bounds),
    alien_fxWrap_of_bounds (n := a.toInt * b.toInt) (by alien_bounds)]

private theorem total {a b : Int64} (ha : 0 <= a.toInt /\ a.toInt <= 4294967295)
    (hb : 0 <= b.toInt /\ b.toInt <= 4294967295) : (aFx61Add a b).toInt = a.toInt + b.toInt := by
  simp only [aFx61Add, aFx61OfInt_toInt, aFxAddInt,
    alien_fxWrap_of_bounds (n := a.toInt) (by alien_bounds), alien_fxWrap_of_bounds (n := b.toInt) (by alien_bounds),
    alien_fxWrap_of_bounds (n := a.toInt + b.toInt) (by alien_bounds)]

private theorem less {a b : Int64} (ha : -4294967296 <= a.toInt /\ a.toInt <= 4294967296)
    (hb : -4294967296 <= b.toInt /\ b.toInt <= 4294967296) : (aFx61Sub a b).toInt = a.toInt - b.toInt := by
  simp only [aFx61Sub, aFx61OfInt_toInt, aFxSubInt,
    alien_fxWrap_of_bounds (n := a.toInt) (by alien_bounds), alien_fxWrap_of_bounds (n := b.toInt) (by alien_bounds),
    alien_fxWrap_of_bounds (n := a.toInt - b.toInt) (by alien_bounds)]

/-! ## Ceiling tiles shared by every launch grid -/

theorem tile_empty (a b : Int) (ha : Fix a) (h : a <= 0) :
    tiles a b = 0 := by
  simp only [tiles, AlienNative.ml_cuda_ptx_util_ceil_div, aFx61Le, unbox ha, show (box 0).toInt = 0 by decide,
    h, decide_true, ite_true]

theorem tile_exact (a b : Int) (ha : Dim a) (hb : Dim b) :
    tiles a b = (a + b - 1) / b := by
  have ea := dim_box ha; have eb := dim_box hb
  unfold Dim at ha hb
  have one : (box 1).toInt = 1 := by decide
  have s : (aFx61Sub (box b) (box 1)).toInt = b - 1 := by rw [less (by omega) (by omega), eb, one]
  have e : (aFx61Add (box a) (aFx61Sub (box b) (box 1))).toInt = a + (b - 1) := by
    rw [total (by omega) (by omega), ea, s]
  have q := quotient (a := aFx61Add (box a) (aFx61Sub (box b) (box 1))) (b := box b) (by omega) (by omega)
    (by unfold aFxHalf; omega)
  rw [e, eb, show a + (b - 1) = a + b - 1 by omega] at q
  have l := Int.ediv_nonneg (show 0 <= a + b - 1 by omega) (show 0 <= b by omega)
  have u := Int.ediv_le_self b (show 0 <= a + b - 1 by omega)
  simp only [tiles, AlienNative.ml_cuda_ptx_util_ceil_div, aFx61Le, ea, show (box 0).toInt = 0 by decide,
    show Not (a <= 0) by omega, decide_false, Bool.false_eq_true, ite_false]
  unfold box at q |-
  rw [q]; exact unbox (by alien_bounds)

theorem tile_nonempty (a b c : Int) (ha : Dim a) (hb : Dim b) :
    c < tiles a b <-> c * b < a := by
  rw [tile_exact a b ha hb]; unfold Dim at hb
  rw [Int.lt_iff_add_one_le, Int.le_ediv_iff_mul_le (by omega), Int.add_mul]; omega

theorem tile_cover (a b : Int) (ha : Dim a) (hb : Dim b) :
    a <= tiles a b * b /\ tiles a b * b < a + b := by
  have e := tile_exact a b ha hb; unfold Dim at ha hb
  have := Int.ediv_mul_add_emod (a + b - 1) b
  have := Int.emod_nonneg (a + b - 1) (show Ne b 0 by omega)
  have := Int.emod_lt_of_pos (a + b - 1) (show 0 < b by omega)
  rw [e]; omega

theorem tile_range (a b : Int) (ha : Dim a) (hb : Dim b) :
    1 <= tiles a b /\ tiles a b <= a := by
  have := (tile_nonempty a b 0 ha hb).mpr (by unfold Dim at ha; omega)
  have := tile_nonempty a b a ha hb
  unfold Dim at ha hb
  have := Int.mul_le_mul_of_nonneg_left hb.1 (show 0 <= a by omega); omega

theorem tile_growth (a c b : Int) (ha : Dim a) (hc : Dim c) (hb : Dim b) (h : a <= c) :
    tiles a b <= tiles c b := by
  rw [tile_exact a b ha hb, tile_exact c b hc hb]; unfold Dim at hb
  exact Int.ediv_le_ediv (by omega) (by omega)

private theorem tile_owner {a b i : Int} (ha : Dim a) (hb : Dim b) (hi : 0 <= i /\ i < a) :
    0 <= i / b /\ i / b < tiles a b := by
  have h : 0 < b := by unfold Dim at hb; omega
  have := Int.ediv_mul_le i (show Ne b 0 by omega)
  exact And.intro (Int.ediv_nonneg hi.1 (by omega)) ((tile_nonempty a b _ ha hb).mpr (by omega))

/-! ## The u32 element index predicate -/

theorem index_iff (a b : Int) (ha : Fix a) (hb : Fix b) :
    fits a b = true <-> 0 <= a /\ 0 <= b /\ a * b < 4294967296 := by
  simp only [fits, AlienNative.ml_cuda_ptx_util_index_ok_p, aFx61Ge, aFx61Eq, aFx61Lt, aFx61Le, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, unbox ha, unbox hb, show (box 0).toInt = 0 by decide,
    show (box 4294967296).toInt = 4294967296 by decide]
  by_cases za : a = 0
  next => subst za; simp
  by_cases zb : b = 0
  next => subst zb; simp
  by_cases pa : 0 <= a
  case neg => simp [pa]
  by_cases pb : 0 <= b
  case neg => simp [pb]
  have m : (box 4294967295).toInt = 4294967295 := by decide
  have q := quotient (a := box 4294967295) (b := box b) (by omega) (by rw [unbox hb]; omega) (by rw [m]; decide)
  rw [m, unbox hb] at q
  have l := Int.le_ediv_iff_mul_le (a := a) (b := 4294967295) (c := b) (by omega)
  have x := Int.mul_le_mul_of_nonneg_left (show 1 <= b by omega) pa
  have y := Int.mul_le_mul_of_nonneg_right (show 1 <= a by omega) pb
  rw [q, l]; omega

theorem index_symmetric (a b : Int) (ha : Fix a) (hb : Fix b) :
    fits a b = fits b a := by
  rw [Bool.eq_iff_iff, index_iff a b ha hb, index_iff b a hb ha, Int.mul_comm]; omega

theorem shape_iff (a b : Int) (ha : Fix a) (hb : Fix b) :
    shape a b = true <-> 0 <= a /\ 0 <= b /\ a * b < 4294967296 := by
  exact index_iff a b ha hb

theorem shape_downward (a b x y : Int) (ha : Fix a) (hb : Fix b) (h : shape a b = true)
    (hx : 0 <= x /\ x <= a) (hy : 0 <= y /\ y <= b) :
    shape x y = true := by
  rw [shape_iff a b ha hb] at h
  have := Int.mul_le_mul hx.2 hy.2 hy.1 h.1
  rw [shape_iff x y (by alien_bounds) (by alien_bounds)]; omega

theorem shape_address (a b i j : Int) (ha : Fix a) (hb : Fix b) (h : shape a b = true)
    (hi : 0 <= i /\ i < a) (hj : 0 <= j /\ j < b) :
    0 <= i * b + j /\ i * b + j < a * b /\ a * b < 4294967296 := by
  rw [shape_iff a b ha hb] at h
  have := Int.mul_nonneg hi.1 h.2.1
  have e := Int.mul_le_mul_of_nonneg_right (show i + 1 <= a by omega) h.2.1
  rw [Int.add_mul, Int.one_mul] at e; omega

theorem shape_split (a b c : Int) (ha : Fix a) (hb : 0 <= b /\ b <= 4294967295) (hc : 0 <= c /\ c <= 4294967295)
    (h : shape a (b + c) = true) :
    shape a b = true /\ shape a c = true := by
  have w : Fix (b + c) := by alien_bounds
  exact .intro (shape_downward a (b + c) a b ha w h (by rw [shape_iff a _ ha w] at h; omega) (by omega))
    (shape_downward a (b + c) a c ha w h (by rw [shape_iff a _ ha w] at h; omega) (by omega))

theorem shape_exact_limit (b : Int) (hb : Dim b) :
    shape (4294967295 / b) b = true /\ shape (4294967295 / b + 1) b = false := by
  unfold Dim at hb
  have := Int.ediv_nonneg (show (0 : Int) <= 4294967295 by omega) (show 0 <= b by omega)
  have := Int.ediv_le_self b (show (0 : Int) <= 4294967295 by omega)
  have := Int.ediv_mul_add_emod 4294967295 b
  have := Int.emod_nonneg 4294967295 (show Ne b 0 by omega)
  have := Int.emod_lt_of_pos 4294967295 (show 0 < b by omega)
  rw [<- Bool.not_eq_true, shape_iff _ _ (by alien_bounds) (by alien_bounds), shape_iff _ _ (by alien_bounds) (by alien_bounds),
    Int.add_mul]; omega

/-! ## Upper triangular pair packing over the dense row and t table rows -/

private theorem even (t : Int) : 2 * (t * (t + 1) / 2) = t * (t + 1) := by
  have h := Int.mul_emod t (t + 1) 2
  have : t % 2 = 0 \/ t % 2 = 1 := by omega
  have : t * (t + 1) % 2 = 0 := by
    rcases this with e | e
    next => rw [h, e]; simp
    next => rw [h, show (t + 1) % 2 = 0 by omega]; simp
  omega

private theorem pairs_eq (t : Int) (ht : 0 <= t /\ t <= 1073741822) : pairs t = t * (t + 1) / 2 := by
  have e : (box t).toInt = t := unbox (by alien_bounds)
  have one : (box 1).toInt = 1 := by decide
  have two : (box 2).toInt = 2 := by decide
  have s : (aFx61Add (box t) (box 1)).toInt = t + 1 := by rw [total (by omega) (by omega), e, one]
  have p : (aFx61Mul (box t) (aFx61Add (box t) (box 1))).toInt = t * (t + 1) := by
    rw [product (by omega) (by omega), e, s]
  have lo := Int.mul_nonneg ht.1 (show 0 <= t + 1 by omega)
  have hi := Int.mul_le_mul ht.2 (show t + 1 <= 1073741823 by omega) (by omega) (by omega)
  unfold pairs AlienNative.ml_cuda_dlrm_fused_dlrm_num_pairs
  unfold box at *
  rw [quotient (by omega) (by omega) (by unfold aFxHalf; omega), p, two]

theorem pairs_exact (t : Int) (ht : 0 <= t /\ t <= 1073741822) :
    2 * pairs t = t * (t + 1) := by
  rw [pairs_eq t ht, even]

theorem pairs_step (t : Int) (ht : 0 <= t /\ t < 1073741822) :
    pairs (t + 1) = pairs t + (t + 1) := by
  have := pairs_exact t (by omega); have := pairs_exact (t + 1) (by omega); grind

theorem pairs_merge (a b : Int) (ha : 0 <= a /\ a <= 4096) (hb : 0 <= b /\ b <= 4096) :
    pairs (a + b) = pairs a + pairs b + a * b := by
  have := pairs_exact a (by omega); have := pairs_exact b (by omega); have := pairs_exact (a + b) (by omega); grind

theorem pairs_range (t : Int) (ht : Cap t) :
    t <= pairs t /\ pairs t <= 8390656 := by
  unfold Cap at ht
  have := pairs_exact t (by omega)
  have := Int.mul_le_mul_of_nonneg_left (show 2 <= t + 1 by omega) (show 0 <= t by omega)
  have := Int.mul_le_mul ht.2 (show t + 1 <= 4097 by omega) (by omega) (by omega); omega

-- slot is the flattened position the kernel computes for the pair (r, c) with r < c <= t.
theorem pairs_suffix (t r c : Int) (ht : Cap t) (hr : 0 <= r) (hc : r < c /\ c <= t) :
    r * (t + 1) - r * (r + 1) / 2 - r - 1 + c = pairs t - pairs (t - r) + (c - r - 1) := by
  unfold Cap at ht
  have := pairs_exact t (by omega); have := pairs_exact (t - r) (by omega); have := even r; grind

theorem pairs_slot (t r c : Int) (ht : Cap t) (hr : 0 <= r) (hc : r < c /\ c <= t) :
    0 <= r * (t + 1) - r * (r + 1) / 2 - r - 1 + c /\ r * (t + 1) - r * (r + 1) / 2 - r - 1 + c < pairs t := by
  rw [pairs_suffix t r c ht hr hc]
  have := pairs_range (t - r) (by unfold Cap at ht |-; omega)
  have m := pairs_merge r (t - r) (by unfold Cap at ht; omega) (by unfold Cap at ht; omega)
  rw [show r + (t - r) = t by omega] at m
  have := pairs_exact r (by unfold Cap at ht; omega)
  have := Int.mul_nonneg hr (show 0 <= r + 1 by omega)
  have := Int.mul_nonneg hr (show 0 <= t - r by omega); omega

theorem pairs_last (t : Int) (ht : Cap t) :
    (t - 1) * (t + 1) - (t - 1) * t / 2 - (t - 1) - 1 + t + 1 = pairs t := by
  have h := pairs_suffix t (t - 1) t ht (by unfold Cap at ht; omega) (by omega)
  rw [show t - 1 + 1 = t by omega, show t - (t - 1) = 1 by omega, show pairs 1 = 1 by decide +kernel] at h; omega

-- The kernel walks 2x2 tiles over the t + 1 feature rows.
theorem pairs_tiles (t r c : Int) (ht : Cap t) (hr : 0 <= r) (hc : r < c /\ c <= t) :
    r / 2 <= c / 2 /\ c / 2 < (t + 2) / 2 /\ pairs t < 4 * pairs ((t + 2) / 2) := by
  unfold Cap at ht
  have e := pairs_exact t (by omega); have f := pairs_exact ((t + 2) / 2) (by omega)
  have := Int.mul_le_mul (show t <= 2 * ((t + 2) / 2) - 1 by omega) (show t + 1 <= 2 * ((t + 2) / 2) by omega) (by omega) (by omega)
  have : (2 * ((t + 2) / 2) - 1) * (2 * ((t + 2) / 2)) = 4 * ((t + 2) / 2 * ((t + 2) / 2 + 1)) - 6 * ((t + 2) / 2) := by grind
  omega

/-! ## Feature width and padded row stride -/

private theorem inter_eq (t d : Int) (ht : 0 <= t /\ t <= 4096) (hd : 0 <= d /\ d <= 4096) :
    inter t d = d + pairs t := by
  have h := pairs_exact t (by omega)
  have := Int.mul_nonneg ht.1 (show 0 <= t + 1 by omega)
  have := Int.mul_le_mul ht.2 (show t + 1 <= 4097 by omega) (by omega) (by omega)
  have e : (box d).toInt = d := unbox (by alien_bounds)
  unfold pairs at *
  unfold inter AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim
  rw [total (by omega) (by omega), e]

theorem width_exact (t d : Int) (ht : Cap t) (hd : Cap d) :
    2 * (inter t d - d) = t * (t + 1) := by
  unfold Cap at ht hd
  rw [inter_eq t d (by omega) (by omega)]; have := pairs_exact t (by omega); omega

theorem width_range (t d : Int) (ht : Cap t) (hd : Cap d) :
    t + d <= inter t d /\ inter t d <= 8394752 := by
  have := pairs_range t ht; unfold Cap at ht hd; rw [inter_eq t d (by omega) (by omega)]; omega

theorem width_step (t d : Int) (ht : Cap (t + 1)) (hd : Cap d) :
    inter (t + 1) d - inter t d = t + 1 := by
  unfold Cap at ht hd
  rw [inter_eq _ d (by omega) (by omega), inter_eq t d (by omega) (by omega), pairs_step t (by omega)]; omega

theorem width_dense_region (t d j : Int) (ht : Cap t) (hd : Cap d) (hj : j < d) :
    j + pairs t < inter t d := by
  unfold Cap at ht hd; rw [inter_eq t d (by omega) (by omega)]; omega

theorem width_pair_region (t d r c : Int) (ht : Cap t) (hd : Cap d) (hr : 0 <= r) (hc : r < c /\ c <= t) :
    d <= d + (r * (t + 1) - r * (r + 1) / 2 - r - 1 + c) /\
    d + (r * (t + 1) - r * (r + 1) / 2 - r - 1 + c) < inter t d := by
  have := pairs_slot t r c ht hr hc; unfold Cap at ht hd; rw [inter_eq t d (by omega) (by omega)]; omega

private theorem inter_box (t d : Int) :
    AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim (box t) (box d) = box (inter t d) := by
  simp only [box, inter, Int64.ofInt_toInt]

theorem stride_exact (t d : Int) (p : Bool) (ht : Cap t) (hd : Cap d) :
    stride t d p = if p then 8 * ((inter t d + 7) / 8) else inter t d := by
  have w := width_range t d ht hd
  have e := tile_exact (inter t d) 8 (by unfold Dim; unfold Cap at ht hd; omega) (by decide)
  have eight : (box 8).toInt = 8 := by decide
  unfold Cap at ht hd
  cases p
  next => simp [stride, AlienNative.ml_cuda_dlrm_fused_dlrm_inter_stride, inter]
  next =>
    simp only [stride, AlienNative.ml_cuda_dlrm_fused_dlrm_inter_stride, inter_box t d, ite_true]
    unfold tiles at e
    unfold box at e eight |-
    rw [product (by omega) (by omega), eight, e]; omega

theorem stride_padding (t d : Int) (p : Bool) (ht : Cap t) (hd : Cap d) :
    inter t d <= stride t d p /\ stride t d p < inter t d + 8 := by
  rw [stride_exact t d p ht hd]; split <;> omega

theorem stride_vector_rows (t d r : Int) (ht : Cap t) (hd : Cap d) :
    r * stride t d true % 8 = 0 := by
  rw [stride_exact t d true ht hd]; simp only [ite_true]
  rw [show r * (8 * ((inter t d + 7) / 8)) = 8 * (r * ((inter t d + 7) / 8)) by grind]; omega

theorem stride_already_aligned (t d : Int) (ht : Cap t) (hd : Cap d) :
    stride t d true = stride t d false <-> inter t d % 8 = 0 := by
  rw [stride_exact t d true ht hd, stride_exact t d false ht hd]; simp only [ite_true, Bool.false_eq_true, ite_false]; omega

-- One block of the concat kernel zeroes the whole tail in its first pass.
theorem stride_zero_tail (t d j : Int) (p : Bool) (ht : Cap t) (hd : Cap d) (hj : inter t d <= j /\ j < stride t d p) :
    0 <= j - inter t d /\ j - inter t d < 8 /\ (j - inter t d) / concatT = 0 := by
  have := stride_padding t d p ht hd; rw [show concatT = 256 by decide]; omega

theorem stride_range (t d : Int) (p : Bool) (ht : Cap t) (hd : Cap d) :
    2 <= stride t d p /\ stride t d p <= 8394752 := by
  have := width_range t d ht hd; unfold Cap at ht hd; rw [stride_exact t d p (by unfold Cap; omega) (by unfold Cap; omega)]; split <;> omega

/-! ## Dot-interaction admission -/

theorem admit_iff (b t d s : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) :
    admits b t d s = true <-> (1 <= b /\ b <= 2147483647) /\ Cap t /\ Cap d /\
      (inter t d <= s /\ s <= 2147483647) /\ b * d < 4294967296 /\ b * (t * d) < 4294967296 /\ b * s < 4294967296 := by
  have one : (box 1).toInt = 1 := by decide
  have cap : (box 4096).toInt = 4096 := by decide
  have big : (box 2147483647).toInt = 2147483647 := by decide
  have et := unbox ht; have ed := unbox hd
  simp only [admits, AlienNative.ml_cuda_dlrm_fused_dlrm_dot_interact_concat_args_ok_p, aFx61Ge, aFx61Le,
    Bool.and_eq_true, decide_eq_true_eq, unbox hb, et, ed, unbox hs, one, cap, big]
  unfold Cap
  by_cases h : (1 <= t /\ t <= 4096) /\ (1 <= d /\ d <= 4096)
  case neg => constructor <;> intro x <;> omega
  have m : (aFx61Mul (box t) (box d)).toInt = t * d := by rw [product (by omega) (by omega), et, ed]
  have lo := Int.mul_nonneg (show 0 <= t by omega) (show 0 <= d by omega)
  have hi := Int.mul_le_mul h.1.2 h.2.2 (by omega) (by omega)
  have k : aFx61Mul (box t) (box d) = box (t * d) := by rw [<- m]; simp only [box, Int64.ofInt_toInt]
  have x := shape_iff b d hb hd
  have y := shape_iff b (t * d) hb (by alien_bounds)
  have z := shape_iff b s hb hs
  unfold shape at x y z
  have w := width_range t d h.1 h.2
  rw [k, x, y, z]; unfold inter at w |-
  constructor <;> intro q <;> omega

theorem admit_tight_stride (b t d s : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) (h : admits b t d s = true) :
    admits b t d (inter t d) = true := by
  rw [admit_iff b t d s hb ht hd hs] at h
  have w := width_range t d h.2.1 h.2.2.1
  have := h.2.1; have := h.2.2.1; unfold Cap at *
  have := Int.mul_le_mul_of_nonneg_left h.2.2.2.1.1 (show 0 <= b by omega)
  rw [admit_iff b t d _ hb ht hd (by alien_bounds)]; unfold Cap; omega

theorem admit_smaller_batch (a b t d s : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) (h : admits b t d s = true)
    (ha : 1 <= a /\ a <= b) :
    admits a t d s = true := by
  rw [admit_iff b t d s hb ht hd hs] at h
  have w := width_range t d h.2.1 h.2.2.1
  have := h.2.1; have := h.2.2.1; unfold Cap at *
  have := Int.mul_nonneg (show 0 <= t by omega) (show 0 <= d by omega)
  have := Int.mul_le_mul_of_nonneg_right ha.2 (show 0 <= d by omega)
  have := Int.mul_le_mul_of_nonneg_right ha.2 (show 0 <= t * d by omega)
  have := Int.mul_le_mul_of_nonneg_right ha.2 (show 0 <= s by omega)
  rw [admit_iff a t d s (by alien_bounds) ht hd hs]; unfold Cap; omega

theorem admit_padded (b t d : Int) (p : Bool) (hb : 1 <= b /\ b <= 2147483647) (ht : Cap t) (hd : Cap d)
    (hs : b * (t * d) < 4294967296) (hw : b * (inter t d + 7) < 4294967296) :
    admits b t d (stride t d p) = true := by
  have w := width_range t d ht hd; have r := stride_range t d p ht hd; have q := stride_padding t d p ht hd
  have ct := ht; have cd := hd; unfold Cap at ht hd
  have := Int.mul_le_mul_of_nonneg_left (show d <= inter t d + 7 by omega) (show 0 <= b by omega)
  have := Int.mul_le_mul_of_nonneg_left (show stride t d p <= inter t d + 7 by omega) (show 0 <= b by omega)
  rw [admit_iff b t d _ (by alien_bounds) (by alien_bounds) (by alien_bounds) (by alien_bounds)]; omega

theorem admit_table_limit (b d s : Int) (hb : Fix b) (hd : Fix d) (hs : Fix s) :
    admits b 4097 d s = false /\ admits b 0 d s = false := by
  rw [<- Bool.not_eq_true, <- Bool.not_eq_true, admit_iff b 4097 d s hb (by alien_bounds) hd hs, admit_iff b 0 d s hb (by alien_bounds) hd hs]
  unfold Cap; omega

theorem admit_dim_limit (b t s : Int) (hb : Fix b) (ht : Fix t) (hs : Fix s) :
    admits b t 4097 s = false /\ admits b t 0 s = false := by
  rw [<- Bool.not_eq_true, <- Bool.not_eq_true, admit_iff b t 4097 s hb ht (by alien_bounds) hs, admit_iff b t 0 s hb ht (by alien_bounds) hs]
  unfold Cap; omega

theorem admit_empty_batch (b t d s : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) (h : b <= 0) :
    admits b t d s = false := by
  rw [<- Bool.not_eq_true, admit_iff b t d s hb ht hd hs]; omega

theorem dot_dense_load (b t d s r j : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) (h : admits b t d s = true)
    (hr : 0 <= r /\ r < b) (hj : 0 <= j /\ j < d) :
    0 <= r * d + j /\ r * d + j < b * d /\ b * d < 4294967296 := by
  rw [admit_iff b t d s hb ht hd hs] at h
  exact shape_address b d r j hb hd ((shape_iff b d hb hd).mpr (by omega)) hr hj

theorem dot_sparse_load (b t d s r i j : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) (h : admits b t d s = true)
    (hr : 0 <= r /\ r < b) (hi : 0 <= i /\ i < t) (hj : 0 <= j /\ j < d) :
    0 <= (r * t + i) * d + j /\ (r * t + i) * d + j < b * (t * d) /\ b * (t * d) < 4294967296 := by
  rw [admit_iff b t d s hb ht hd hs] at h
  have := h.2.1; have := h.2.2.1; unfold Cap at *
  have w := Int.mul_nonneg (show 0 <= t by omega) (show 0 <= d by omega)
  have u := Int.mul_nonneg hi.1 (show 0 <= d by omega)
  have v := Int.mul_le_mul_of_nonneg_right (show i + 1 <= t by omega) (show 0 <= d by omega)
  have x := Int.mul_nonneg hr.1 w
  have y := Int.mul_le_mul_of_nonneg_right (show r + 1 <= b by omega) w
  rw [Int.add_mul, Int.one_mul] at v y
  rw [Int.add_mul, Int.mul_assoc]; omega

theorem dot_pair_store (b t d s r i c : Int) (hb : Fix b) (ht : Fix t) (hd : Fix d) (hs : Fix s) (h : admits b t d s = true)
    (hr : 0 <= r /\ r < b) (hi : 0 <= i) (hc : i < c /\ c <= t) :
    r * s + d <= r * s + d + (i * (t + 1) - i * (i + 1) / 2 - i - 1 + c) /\
    r * s + d + (i * (t + 1) - i * (i + 1) / 2 - i - 1 + c) < b * s /\ b * s < 4294967296 := by
  rw [admit_iff b t d s hb ht hd hs] at h
  have p := width_pair_region t d i c h.2.1 h.2.2.1 hi hc
  have e := Int.mul_le_mul_of_nonneg_right (show r + 1 <= b by omega) (show 0 <= s by have := h.2.2.1; unfold Cap at this; omega)
  rw [Int.add_mul, Int.one_mul] at e; omega

/-! ## In-place bias and ReLU: packed rows for the three vector widths -/

theorem rows_exact (n : Int) (hn : Fix n) :
    rows n = if n = 512 then 2 else if n = 256 then 4 else if n = 128 then 8 else 1 := by
  simp only [rows, AlienNative.ml_cuda_dlrm_fused_br_rows_per_cta, aFx61Eq, decide_eq_true_eq, unbox hn,
    show (box 512).toInt = 512 by decide, show (box 256).toInt = 256 by decide, show (box 128).toInt = 128 by decide]
  repeat' split
  all_goals decide

theorem rows_fill_block (n : Int) (hn : Fix n) :
    rows n = 1 \/ rows n * (n / 4) = biasT := by
  rw [rows_exact n hn, show biasT = 256 by decide]; repeat' split
  all_goals omega

theorem rows_whole_warps (n : Int) (hn : Fix n) :
    8 % rows n = 0 /\ (rows n = 1 \/ n / 4 % 32 = 0) := by
  rw [rows_exact n hn]; repeat' split
  all_goals omega

theorem rows_lane (n i : Int) (hn : n = 128 \/ n = 256 \/ n = 512) (hi : 0 <= i /\ i < biasT) :
    i / (n / 4) < rows n /\ 4 * (i % (n / 4)) + 3 < n := by
  rw [show biasT = 256 by decide] at hi
  rcases hn with h | h | h <;> subst h
  next => rw [show rows 128 = 8 by decide +kernel]; omega
  next => rw [show rows 256 = 4 by decide +kernel]; omega
  next => rw [show rows 512 = 2 by decide +kernel]; omega

private theorem rows_range (n : Int) (hn : Fix n) : 1 <= rows n /\ rows n <= 8 := by
  rw [rows_exact n hn]; repeat' split
  all_goals omega

theorem bias_row_owner (m n i : Int) (hm : Dim m) (hn : Dim n) (hi : 0 <= i /\ i < m) :
    i / rows n < tiles m (rows n) /\ i / rows n * rows n + i % rows n = i /\ i % rows n < rows n := by
  have r := rows_range n (by unfold Dim at hn; alien_bounds)
  have := tile_owner hm (b := rows n) (by unfold Dim; omega) hi
  have := Int.ediv_mul_add_emod i (rows n)
  have := Int.emod_lt_of_pos i (show 0 < rows n by omega); omega

theorem bias_wide_columns (n j : Int) (hn : Dim n) (ha : n % 4 = 0) (hj : 0 <= j /\ j < n) :
    j / 4 / biasT < tiles (n / 4) biasT /\ tiles (n / 4) biasT <= 4194304 := by
  rw [show biasT = 256 by decide]; unfold Dim at hn
  have o := tile_owner (a := n / 4) (b := 256) (i := j / 4) (by unfold Dim; omega) (by decide) (by omega)
  have := (tile_nonempty (n / 4) 256 4194304 (by unfold Dim; omega) (by decide)); omega

/-! ## Adaptive Split-row count: aim for 128 blocks with at most 64 splits; rows per split adapt to the batch -/

private theorem split_eq (m n : Int) (hm : Dim m) (hn : Dim n) :
    splits m n = min 64 (min (tiles m 64) (tiles 128 (tiles n 256))) := by
  have g := tile_range n 256 hn (by decide)
  have c := tile_range m 64 hm (by decide)
  have hg : Dim (tiles n 256) := by unfold Dim at hn |-; omega
  have w := tile_range 128 (tiles n 256) (by decide) hg
  have one : (box 1).toInt = 1 := by decide
  have cap : (box 64).toInt = 64 := by decide
  unfold Dim at hm hn hg
  simp only [splits, AlienNative.ml_cuda_dlrm_train_fused_dlrm_train_splits_for, aFx61Lt, aFx61Gt, decide_eq_true_eq]
  unfold tiles at g c w |-
  unfold box at g c w one cap |-
  have k : Not ((AlienNative.ml_cuda_ptx_util_ceil_div (Int64.ofInt n) (Int64.ofInt 256)).toInt < 1) := by omega
  simp only [one, cap, k, ite_false]
  generalize AlienNative.ml_cuda_ptx_util_ceil_div (Int64.ofInt m) _ = x at c |-
  generalize AlienNative.ml_cuda_ptx_util_ceil_div (Int64.ofInt 128) _ = y at w |-
  by_cases h : x.toInt < y.toInt
  all_goals
    simp only [h, ite_true, ite_false, Int.min_def]
    rw [ite_eq_right (by omega)]; split
    next => rw [cap]; repeat' split
            all_goals omega
    next => rw [Int64.ofInt_toInt]; repeat' split
            all_goals omega

theorem split_exact (m n : Int) (hm : Dim m) (hn : Dim n) :
    splits m n = min 64 (min ((m + 63) / 64) ((127 + (n + 255) / 256) / ((n + 255) / 256))) := by
  have g := tile_exact n 256 hn (by decide)
  rw [show n + 256 - 1 = n + 255 by omega] at g
  rw [split_eq m n hm hn, tile_exact m 64 hm (by decide), g,
    tile_exact 128 _ (by decide) (by unfold Dim at hn |-; omega), show m + 64 - 1 = m + 63 by omega,
    show 128 + (n + 255) / 256 - 1 = 127 + (n + 255) / 256 by omega]

theorem split_threshold (m n s : Int) (hm : Dim m) (hn : Dim n) :
    s <= splits m n <-> s <= 64 /\ 64 * (s - 1) < m /\ (s - 1) * tiles n 256 < 128 := by
  have g := tile_range n 256 hn (by decide)
  have x := tile_nonempty m 64 (s - 1) hm (by decide)
  have y := tile_nonempty 128 (tiles n 256) (s - 1) (by decide) (by unfold Dim at hn |-; omega)
  rw [split_eq m n hm hn, Int.le_min, Int.le_min]; omega

theorem split_bounds (m n : Int) (hm : Dim m) (hn : Dim n) :
    1 <= splits m n /\ splits m n <= 64 /\ splits m n <= m := by
  have := split_threshold m n 1 hm hn; have := (split_threshold m n (splits m n) hm hn).mp (Int.le_refl _)
  unfold Dim at hm; omega

theorem split_more_rows (m k n : Int) (hm : Dim m) (hk : Dim k) (hn : Dim n) (h : m <= k) :
    splits m n <= splits k n := by
  have := (split_threshold m n (splits m n) hm hn).mp (Int.le_refl _)
  exact (split_threshold k n _ hk hn).mpr (by omega)

theorem split_more_columns (m n k : Int) (hm : Dim m) (hn : Dim n) (hk : Dim k) (h : n <= k) :
    splits m k <= splits m n := by
  have b := split_bounds m k hm hk
  have q := (split_threshold m k (splits m k) hm hk).mp (Int.le_refl _)
  have := Int.mul_le_mul_of_nonneg_left (tile_growth n k 256 hn hk (by decide) h) (show 0 <= splits m k - 1 by omega)
  exact (split_threshold m n _ hm hn).mpr (by omega)

theorem split_single (m n : Int) (hm : Dim m) (hn : Dim n) :
    splits m n = 1 <-> m <= 64 \/ 32513 <= n := by
  have := split_bounds m n hm hn; have := split_threshold m n 2 hm hn
  have := tile_nonempty n 256 127 hn (by decide); omega

theorem split_saturated (m n : Int) (hm : Dim m) (hn : Dim n) :
    splits m n = 64 <-> 4033 <= m /\ n <= 512 := by
  have := split_bounds m n hm hn; have := split_threshold m n 64 hm hn
  have := tile_nonempty n 256 2 hn (by decide); omega

theorem split_block_budget (m n : Int) (hm : Dim m) (hn : Dim n) :
    splits m n * tiles n 256 < 128 + tiles n 256 := by
  have q := (split_threshold m n (splits m n) hm hn).mp (Int.le_refl _)
  rw [Int.sub_mul, Int.one_mul] at q; omega

theorem split_fills_gpu (m n : Int) (hm : 4033 <= m /\ m <= 4294967295) (hn : Dim n) (h : splits m n < 64) :
    128 <= splits m n * tiles n 256 := by
  have b := split_bounds m n (by unfold Dim; omega) hn
  have q := split_threshold m n (splits m n + 1) (by unfold Dim; omega) hn
  rw [Int.add_sub_cancel] at q; omega

theorem split_scratch (m n : Int) (hm : Dim m) (hn : Dim n) :
    n <= splits m n * n /\ splits m n * n <= n + 32512 := by
  have b := split_bounds m n hm hn
  have q := (split_threshold m n (splits m n) hm hn).mp (Int.le_refl _)
  have c := tile_cover n 256 hn (by decide); unfold Dim at hn
  have := Int.mul_le_mul_of_nonneg_left (show n <= 256 * tiles n 256 by omega) (show 0 <= splits m n - 1 by omega)
  have := Int.mul_nonneg (show 0 <= splits m n - 1 by omega) (show 0 <= n by omega)
  have e : (splits m n - 1) * (256 * tiles n 256) = 256 * ((splits m n - 1) * tiles n 256) := by grind
  have : (splits m n - 1) * n = splits m n * n - n := by rw [Int.sub_mul, Int.one_mul]
  omega

theorem split_scratch_slot (m n p j : Int) (hm : Dim m) (hn : 1 <= n /\ n <= 2147483647)
    (hp : 0 <= p /\ p < splits m n) (hj : 0 <= j /\ j < n) :
    0 <= p * n + j /\ p * n + j < splits m n * n /\ splits m n * n < 4294967296 := by
  have := split_scratch m n hm (by unfold Dim; omega)
  have := Int.mul_nonneg hp.1 (show 0 <= n by omega)
  have e := Int.mul_le_mul_of_nonneg_right (show p + 1 <= splits m n by omega) (show 0 <= n by omega)
  rw [Int.add_mul, Int.one_mul] at e; omega

-- The kernel gives each split ceil(m / splits) consecutive rows.
theorem split_row_owner (m n i : Int) (hm : Dim m) (hn : Dim n) (hi : 0 <= i /\ i < m) :
    0 <= i / tiles m (splits m n) /\ i / tiles m (splits m n) < splits m n := by
  have b := split_bounds m n hm hn
  have hs : Dim (splits m n) := by unfold Dim; omega
  have c := tile_cover m (splits m n) hm hs; have r := tile_range m (splits m n) hm hs
  refine And.intro (Int.ediv_nonneg hi.1 (by omega)) (Int.ediv_lt_of_lt_mul (by omega) ?_)
  rw [Int.mul_comm]; omega

theorem split_start (m n p : Int) (hm : Dim m) (hn : Dim n) (hp : 0 <= p /\ p < splits m n) :
    p * tiles m (splits m n) < m := by
  have b := split_bounds m n hm hn
  have q := (split_threshold m n (splits m n) hm hn).mp (Int.le_refl _)
  have hs : Dim (splits m n) := by unfold Dim; omega
  have c := tile_cover m (splits m n) hm hs; have r := tile_range m (splits m n) hm hs
  generalize splits m n = s at *
  generalize tiles m s = k at *
  have := Int.mul_le_mul_of_nonneg_right (show p <= s - 1 by omega) (show 0 <= k by omega)
  rw [Int.sub_mul, Int.one_mul, Int.mul_comm s k] at this
  by_cases h : k <= 64
  next =>
    have u := Int.mul_le_mul_of_nonneg_left h (show 0 <= s - 1 by omega)
    rw [Int.sub_mul, Int.one_mul, Int.mul_comm s k] at u; omega
  next => omega

/-! ## Block ownership and whole-launch address safety -/

-- One warp per row, eight rows per block, and two partial sums per block.
theorem loss_warp_rows (i w lane : Int) (hw : 0 <= w) (hl : 0 <= lane /\ lane < 32) (hi : i = 32 * w + lane) :
    (i < lossT <-> w < 8) /\ i / 32 = w := by
  rw [show lossT = 256 by decide]; omega

theorem loss_launch (b r : Int) (hb : 1 <= b /\ b <= 2147483647) (hr : 0 <= r /\ r < b) :
    r / 8 < tiles b 8 /\ 32 * (r % 8) + 31 < lossT /\ fits 2 (tiles b 8) = true /\ tiles b 8 <= 536870912 := by
  have o := tile_owner (a := b) (b := 8) (by unfold Dim; omega) (by decide) hr
  have x := tile_nonempty b 8 536870912 (by unfold Dim; omega) (by decide)
  rw [index_iff 2 _ (by alien_bounds) (by alien_bounds), show lossT = 256 by decide]; omega

theorem relu_columns (n j : Int) (hn : Dim n) (hj : 0 <= j /\ j < n) :
    j / 256 < tiles n reluT /\ j / 256 * reluT + j % reluT = j := by
  rw [show reluT = 256 by decide]
  have := tile_owner (b := 256) hn (by decide) hj; omega

-- Every masked element has one owner block, and that block's partial sum stays in the scratch buffer.
theorem relu_launch (m n i j : Int) (hm : Dim m) (hn : 1 <= n /\ n <= 2147483647) (hf : shape m n = true)
    (hi : 0 <= i /\ i < m) (hj : 0 <= j /\ j < n) :
    i / tiles m (splits m n) < splits m n /\ j / reluT < tiles n 256 /\ i * n + j < 4294967296 /\
    i / tiles m (splits m n) * n + j < splits m n * n /\ splits m n * n < 4294967296 := by
  have dn : Dim n := by unfold Dim; omega
  have a := shape_address m n i j (by unfold Dim at hm; alien_bounds) (by alien_bounds) hf hi hj
  have o := split_row_owner m n i hm dn hi
  have s := split_scratch_slot m n _ j hm hn o hj
  have c := tile_owner (b := 256) dn (by decide) hj
  rw [show reluT = 256 by decide]; omega

theorem final_columns (n c lane : Int) (hn : Dim n) (hl : 0 <= lane /\ lane < finalT) (hc : c * finalT + lane < n) :
    c < tiles n 256 := by
  rw [show finalT = 256 by decide] at hl hc
  exact (tile_nonempty n 256 c hn (by decide)).mpr (by omega)

theorem final_grid (n : Int) (hn : Dim n) :
    tiles n finalT <= 16777216 /\ n <= tiles n finalT * 256 := by
  rw [show finalT = 256 by decide]
  have := tile_nonempty n 256 16777216 hn (by decide); have := tile_cover n 256 hn (by decide); unfold Dim at hn; omega

theorem head_launch (m n i j : Int) (hm : Dim m) (hn : 1 <= n /\ n <= 2147483647)
    (hi : 0 <= i /\ i < m) (hj : 0 <= j /\ j < n) :
    j / headT < tiles n 256 /\ j / 256 * headT + j % headT = j /\ i / tiles m (splits m n) * n + j < splits m n * n := by
  have dn : Dim n := by unfold Dim; omega
  have o := split_row_owner m n i hm dn hi
  have s := split_scratch_slot m n _ j hm hn o hj
  have c := tile_owner (b := 256) dn (by decide) hj
  rw [show headT = 256 by decide]; omega

-- Thread i computes row i / 8 and the eight columns that start at 8 * (i % 8).
theorem small_threads (i : Int) (hi : 0 <= i) :
    i < smallT <-> i / 8 < 32 /\ 8 * (i % 8) + 7 < 64 := by
  rw [show smallT = 256 by decide]; omega

theorem small_launch (b n r j : Int) (hb : Dim b) (hn : Dim n) (hr : 0 <= r /\ r < b) (hj : 0 <= j /\ j < n) :
    r / 32 < tiles b 32 /\ j / 64 < tiles n 64 /\ 8 * (r % 32) + j % 64 / 8 < smallT := by
  have := tile_owner (b := 32) hb (by decide) hr; have := tile_owner (b := 64) hn (by decide) hj
  rw [show smallT = 256 by decide]; omega

theorem small_grid_limit (n : Int) (hn : Dim n) :
    tiles n 64 <= 65535 <-> n <= 4194240 := by
  have := tile_nonempty n 64 65535 hn (by decide); omega

theorem copy_grid (m n : Int) (hm : Dim m) (hn : Dim n) (hf : shape m n = true) :
    1 <= tiles (m * n) copyT /\ tiles (m * n) copyT <= 16777216 := by
  rw [shape_iff m n (by unfold Dim at hm; alien_bounds) (by unfold Dim at hn; alien_bounds)] at hf
  unfold Dim at hm hn
  have := Int.mul_pos (show 0 < m by omega) (show 0 < n by omega)
  rw [show copyT = 256 by decide]
  have := tile_range (m * n) 256 (by unfold Dim; omega) (by decide)
  have := tile_nonempty (m * n) 256 16777216 (by unfold Dim; omega) (by decide); omega

-- With g blocks, element e is visited once: by block e / 256 % g on pass e / 256 / g.
theorem copy_owner (g e : Int) (hg : 1 <= g /\ g <= 65535) :
    0 <= e / copyT % g /\ e / copyT % g < g /\ (e / copyT / g * g + e / copyT % g) * copyT + e % 256 = e := by
  rw [show copyT = 256 by decide]
  have := Int.emod_nonneg (e / 256) (show Ne g 0 by omega)
  have := Int.emod_lt_of_pos (e / 256) (show 0 < g by omega)
  have := Int.ediv_mul_add_emod (e / 256) g; omega

-- One block per batch row, eight warps per block, and a stride wide enough for the whole triangle.
theorem dot_warp_rows (i w lane : Int) (hw : 0 <= w) (hl : 0 <= lane /\ lane < 32) (hi : i = 32 * w + lane) :
    (i < dotT <-> w < 8) /\ i % 32 = lane := by
  rw [show dotT = 256 by decide]; omega

-- Small tiles use 32 groups of eight threads, so group i / 8 takes every 32nd 2x2 tile.
theorem dot_tile_groups (i q : Int) (hi : 0 <= i) :
    (i < concatT <-> i / 8 < 32) /\ 8 * (q % 32) + 7 < concatT := by
  rw [show concatT = 256 by decide]; omega

theorem dot_padded_launch (b t d r i c : Int) (hb : 1 <= b /\ b <= 2147483647) (ht : Cap t) (hd : Cap d)
    (hs : b * (t * d) < 4294967296) (hw : b * (inter t d + 7) < 4294967296)
    (hr : 0 <= r /\ r < b) (hi : 0 <= i) (hc : i < c /\ c <= t) :
    r * stride t d true + d + (i * (t + 1) - i * (i + 1) / 2 - i - 1 + c) < b * stride t d true /\
    b * stride t d true < 4294967296 := by
  have a := admit_padded b t d true hb ht hd hs hw
  have q := stride_range t d true ht hd; unfold Cap at ht hd
  have := dot_pair_store b t d (stride t d true) r i c (by alien_bounds) (by alien_bounds) (by alien_bounds)
    (by alien_bounds) a hr hi hc
  omega

/-! ## AVal bridges for the roots outside the generated fragment -/

private theorem literal {n : Int} (h : 0 <= n /\ n <= 4294967296) : alienInFix61I64 (box n) := by
  unfold alienInFix61I64; rw [unbox (by alien_bounds)]; alien_bounds

private theorem tile_fix (a b : Int64) : alienInFix61I64 (AlienNative.ml_cuda_ptx_util_ceil_div a b) := by
  unfold AlienNative.ml_cuda_ptx_util_ceil_div; split
  next => exact literal (by decide)
  next => rw [Int64.ofInt_toInt]; exact aFx61Div_inFix61 _ _

theorem tile_bridge [AValModel] (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) (hz : Ne b.toInt 0) :
    ml_cuda_ptx_util_ceil_div (aOfI64 a) (aOfI64 b) = aOfI64 (AlienNative.ml_cuda_ptx_util_ceil_div a b) := by
  have zero := literal (n := 0) (by decide)
  simp only [ml_cuda_ptx_util_ceil_div, AlienNative.ml_cuda_ptx_util_ceil_div, aIn61_aOfI64 ha, aIn61_aOfI64 hb,
    aGuard, ite_true, show AVal.int 1 = aOfI64 (box 1) from rfl, show AVal.int 0 = aOfI64 (box 0) from rfl,
    aFxLe_aOfI64 a _ ha zero, aTruth_aOfBool, aFxSub_aOfI64 b _ hb (literal (n := 1) (by decide)),
    aFxAdd_aOfI64 a _ ha (aFx61Sub_inFix61 _ _), aFxDiv_aOfI64 _ b (aFx61Add_inFix61 _ _) hb hz, aRet61_ite,
    aRet61_aOfI64 (aFx61Div_inFix61 _ _), aRet61_aOfI64 zero, aOfI64_ofInt_ite, Int64.ofInt_toInt]

theorem index_bridge [AValModel] (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    ml_cuda_ptx_util_index_ok_p (aOfI64 a) (aOfI64 b) = aOfBool (AlienNative.ml_cuda_ptx_util_index_ok_p a b) := by
  have zero := literal (n := 0) (by decide)
  have lim := literal (n := 4294967296) (by decide)
  by_cases hz : b.toInt = 0
  next =>
    have e : aFx61Eq b (box 0) = true := by simp [aFx61Eq, hz, show (box 0).toInt = 0 by decide]
    simp only [ml_cuda_ptx_util_index_ok_p, AlienNative.ml_cuda_ptx_util_index_ok_p, aIn61_aOfI64 ha, aIn61_aOfI64 hb,
      aGuard, ite_true, show AVal.int 0 = aOfI64 (box 0) from rfl, aFxGe_aOfI64 a _ ha zero, aFxGe_aOfI64 b _ hb zero,
      aFxEq_aOfI64 a _ ha zero, aFxEq_aOfI64 b _ hb zero, aTruth_aOfBool, aOfBool_and_ite, aOfBool_or_ite, e, Bool.true_or]
  next =>
    simp only [ml_cuda_ptx_util_index_ok_p, AlienNative.ml_cuda_ptx_util_index_ok_p, aIn61_aOfI64 ha, aIn61_aOfI64 hb,
      aGuard, ite_true, show AVal.int 0 = aOfI64 (box 0) from rfl, show AVal.int 4294967296 = aOfI64 (box 4294967296) from rfl,
      show AVal.int 4294967295 = aOfI64 (box 4294967295) from rfl, aFxGe_aOfI64 a _ ha zero, aFxGe_aOfI64 b _ hb zero,
      aFxEq_aOfI64 a _ ha zero, aFxEq_aOfI64 b _ hb zero, aFxLt_aOfI64 a _ ha lim, aFxLt_aOfI64 b _ hb lim,
      aFxDiv_aOfI64 _ b (literal (n := 4294967295) (by decide)) hb hz, aFxLe_aOfI64 a _ ha (aFx61Div_inFix61 _ _),
      aTruth_aOfBool, aOfBool_and_ite, aOfBool_or_ite]

theorem shape_bridge [AValModel] (a b : Int64) (ha : alienInFix61I64 a) (hb : alienInFix61I64 b) :
    ml_cuda_dlrm_fused_dlrm_index_ok_p (aOfI64 a) (aOfI64 b) = aOfBool (AlienNative.ml_cuda_dlrm_fused_dlrm_index_ok_p a b) := by
  simp only [ml_cuda_dlrm_fused_dlrm_index_ok_p, AlienNative.ml_cuda_dlrm_fused_dlrm_index_ok_p,
    aIn61_aOfI64 ha, aIn61_aOfI64 hb, aGuard, ite_true, index_bridge a b ha hb]

theorem pairs_bridge [AValModel] (t : Int64) (ht : alienInFix61I64 t) :
    ml_cuda_dlrm_fused_dlrm_num_pairs (aOfI64 t) = aOfI64 (AlienNative.ml_cuda_dlrm_fused_dlrm_num_pairs t) := by
  simp only [ml_cuda_dlrm_fused_dlrm_num_pairs, AlienNative.ml_cuda_dlrm_fused_dlrm_num_pairs, aIn61_aOfI64 ht,
    aGuard, ite_true, show AVal.int 1 = aOfI64 (box 1) from rfl, show AVal.int 2 = aOfI64 (box 2) from rfl,
    aFxAdd_aOfI64 t _ ht (literal (n := 1) (by decide)), aFxMul_aOfI64 t _ ht (aFx61Add_inFix61 _ _),
    aFxDiv_aOfI64 _ _ (aFx61Mul_inFix61 _ _) (literal (n := 2) (by decide)) (by decide), aRet61_aOfI64 (aFx61Div_inFix61 _ _)]

theorem width_bridge [AValModel] (t d : Int64) (ht : alienInFix61I64 t) (hd : alienInFix61I64 d) :
    ml_cuda_dlrm_fused_dlrm_inter_dim (aOfI64 t) (aOfI64 d) = aOfI64 (AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim t d) := by
  have p : alienInFix61I64 (AlienNative.ml_cuda_dlrm_fused_dlrm_num_pairs t) := aFx61Div_inFix61 _ _
  simp only [ml_cuda_dlrm_fused_dlrm_inter_dim, AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim, aIn61_aOfI64 ht, aIn61_aOfI64 hd,
    aGuard, ite_true, pairs_bridge t ht, aFxAdd_aOfI64 d _ hd p, aRet61_aOfI64 (aFx61Add_inFix61 _ _)]

theorem stride_bridge [AValModel] (t d : Int64) (p : Bool) (ht : alienInFix61I64 t) (hd : alienInFix61I64 d) :
    ml_cuda_dlrm_fused_dlrm_inter_stride (aOfI64 t) (aOfI64 d) (aOfBool p) =
    aOfI64 (AlienNative.ml_cuda_dlrm_fused_dlrm_inter_stride t d p) := by
  have w : alienInFix61I64 (AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim t d) := aFx61Add_inFix61 _ _
  have e := literal (n := 8) (by decide)
  simp only [ml_cuda_dlrm_fused_dlrm_inter_stride, AlienNative.ml_cuda_dlrm_fused_dlrm_inter_stride, aIn61_aOfI64 ht, aIn61_aOfI64 hd,
    aGuard, ite_true, width_bridge t d ht hd, show AVal.int 8 = aOfI64 (box 8) from rfl, tile_bridge _ _ w e (by decide),
    aFxMul_aOfI64 _ _ e (tile_fix _ _), aTruth_aOfBool, aRet61_ite, aRet61_aOfI64 (aFx61Mul_inFix61 _ _), aRet61_aOfI64 w]
  cases p <;> rfl

theorem admit_bridge [AValModel] (b t d s : Int64) (hb : alienInFix61I64 b) (ht : alienInFix61I64 t)
    (hd : alienInFix61I64 d) (hs : alienInFix61I64 s) :
    ml_cuda_dlrm_fused_dlrm_dot_interact_concat_args_ok_p (aOfI64 b) (aOfI64 t) (aOfI64 d) (aOfI64 s) =
    aOfBool (AlienNative.ml_cuda_dlrm_fused_dlrm_dot_interact_concat_args_ok_p b t d s) := by
  have one := literal (n := 1) (by decide); have cap := literal (n := 4096) (by decide)
  have big := literal (n := 2147483647) (by decide)
  have w : alienInFix61I64 (AlienNative.ml_cuda_dlrm_fused_dlrm_inter_dim t d) := aFx61Add_inFix61 _ _
  simp only [ml_cuda_dlrm_fused_dlrm_dot_interact_concat_args_ok_p, AlienNative.ml_cuda_dlrm_fused_dlrm_dot_interact_concat_args_ok_p,
    aIn61_aOfI64 hb, aIn61_aOfI64 ht, aIn61_aOfI64 hd, aIn61_aOfI64 hs, aGuard, ite_true,
    show AVal.int 1 = aOfI64 (box 1) from rfl, show AVal.int 4096 = aOfI64 (box 4096) from rfl,
    show AVal.int 2147483647 = aOfI64 (box 2147483647) from rfl, width_bridge t d ht hd,
    aFxGe_aOfI64 b _ hb one, aFxLe_aOfI64 b _ hb big, aFxGe_aOfI64 t _ ht one, aFxLe_aOfI64 t _ ht cap,
    aFxGe_aOfI64 d _ hd one, aFxLe_aOfI64 d _ hd cap, aFxGe_aOfI64 s _ hs w, aFxLe_aOfI64 s _ hs big,
    aFxMul_aOfI64 t d ht hd, shape_bridge b d hb hd, shape_bridge b _ hb (aFx61Mul_inFix61 _ _), shape_bridge b s hb hs,
    aTruth_aOfBool, aOfBool_and_ite]

-- Factor out the final clamp without assuming a positive input.
private theorem clamp_bridge [AValModel] (g : Int64) (hg : alienInFix61I64 g) :
    aRet61 (if aTruth (aFxLt (aOfI64 g) (aOfI64 (box 1))) then aOfI64 (box 1) else
      if aTruth (aFxGt (aOfI64 g) (aOfI64 (box 64))) then aOfI64 (box 64) else aOfI64 g) =
    aOfI64 (box (if aFx61Lt g (box 1) then 1 else if aFx61Gt g (box 64) then 64 else g.toInt)) := by
  have one := literal (n := 1) (by decide); have cap := literal (n := 64) (by decide)
  simp only [aFxLt_aOfI64 _ _ hg one, aFxGt_aOfI64 _ _ hg cap, aTruth_aOfBool, aRet61_ite, aOfI64_ofInt_ite,
    Int64.ofInt_toInt, aRet61_aOfI64 hg, aRet61_aOfI64 one, aRet61_aOfI64 cap]

theorem split_bridge [AValModel] (m n : Int64) (hm : alienInFix61I64 m) (hn : alienInFix61I64 n) :
    ml_cuda_dlrm_train_fused_dlrm_train_splits_for (aOfI64 m) (aOfI64 n) =
    aOfI64 (AlienNative.ml_cuda_dlrm_train_fused_dlrm_train_splits_for m n) := by
  have one := literal (n := 1) (by decide); have cap := literal (n := 64) (by decide)
  have wide := literal (n := 256) (by decide); have goal := literal (n := 128) (by decide)
  simp only [ml_cuda_dlrm_train_fused_dlrm_train_splits_for, AlienNative.ml_cuda_dlrm_train_fused_dlrm_train_splits_for,
    aIn61_aOfI64 hm, aIn61_aOfI64 hn, aGuard, ite_true, show AVal.int 1 = aOfI64 (box 1) from rfl,
    show AVal.int 256 = aOfI64 (box 256) from rfl, show AVal.int 128 = aOfI64 (box 128) from rfl,
    show AVal.int 64 = aOfI64 (box 64) from rfl, tile_bridge n _ hn wide (by decide), tile_bridge m _ hm cap (by decide),
    aFxLt_aOfI64 _ _ (tile_fix _ _) one, aTruth_aOfBool]
  have hg := tile_fix n (Int64.ofInt 256); have hc := tile_fix m (Int64.ofInt 64)
  generalize AlienNative.ml_cuda_ptx_util_ceil_div n (Int64.ofInt 256) = g at hg |-
  generalize AlienNative.ml_cuda_ptx_util_ceil_div m (Int64.ofInt 64) = c at hc |-
  have pick : exists h : Int64, alienInFix61I64 h /\ Ne h.toInt 0 /\
      (if aFx61Lt g (box 1) = true then aOfI64 (box 1) else aOfI64 g) = aOfI64 h /\
      (if aFx61Lt g (box 1) = true then 1 else g.toInt) = h.toInt := by
    by_cases k : aFx61Lt g (box 1) = true
    next => exact Exists.intro (box 1) (And.intro one (And.intro (by decide) (by simp only [k, ite_true]; exact And.intro trivial (by decide))))
    next =>
      refine Exists.intro g (And.intro hg (And.intro ?_ (by simp only [k]; exact And.intro rfl rfl)))
      simp only [aFx61Lt, decide_eq_true_eq, show (box 1).toInt = 1 by decide] at k; omega
  refine Exists.elim pick (fun h q => ?_)
  have hf := q.1; have hz := q.2.1; have e := q.2.2.1; have i := q.2.2.2
  simp only [box] at e i goal |-
  rw [e, i, Int64.ofInt_toInt, tile_bridge _ h goal hf hz]
  have hy := tile_fix (Int64.ofInt 128) h
  generalize AlienNative.ml_cuda_ptx_util_ceil_div (Int64.ofInt 128) h = y at hy |-
  simp only [aFxLt_aOfI64 c y hc hy, aTruth_aOfBool]
  split
  next => exact clamp_bridge c hc
  next => exact clamp_bridge y hy

end DlrmLaunchProofs
