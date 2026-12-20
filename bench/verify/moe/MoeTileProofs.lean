/- Formal verification of AlienMoE parametric tile scheduling, padded offsets,
   binary-search tile-to-expert lookup, persistent grid coverage, W4A16
   group-128 & nibble layouts, whole-group-128 Split-K partitioning,
   FP8 scale-floor & NaN-propagating amax reduction, prefill/decode storage
   separation, and Hopper monotonic-step mbarrier ring parity
   (`ext/ml/moe/amoe_dispatch.cuh`, `ext/ml/moe/amoe_plan.cuh`,
    `ext/ml/moe/amoe_launch.cuh`, `ext/ml/moe/amoe_sm90_tma.cuh`,
    `ext/ml/moe/amoe_gemm_sm*.cuh`).

   Pure Lean 4.36.0 `Init` only (zero external imports, complete kernel-checked proofs).

   What is proved (parametric in `TM > 0`):
   1. Padded counts, offsets, and total tiles:
      - `paddedCount_aligned_and_bounded`
      - `paddedOffsets_aligned` and `paddedOffsets_monotone`
      - `paddedOffsets_upper_bound` (`<= M + E * (TM - 1)`)
      - `totalTiles_upper_bound` (`<= M / TM + E`)
      - `totalTiles_tight_grid_bound` (`<= min M ((M + E * (TM - 1)) / TM)`)
   2. Padded slot map and tile accesses:
      - `paddedSlotMap_injective_disjoint_cover`
      - `tile_expert_search_exact` (binary search over `tileOffsets[0..E]`)
      - `tile_access_in_bounds`
      - `persistent_grid_covers_all_tiles`
   3. W4A16 group-128 indexing, nibble bijectivity, and Split-K partitioning:
      - `w4_nibble_bijective` and `w4_signed_range`
      - `w4_group128_in_bounds` (group-major scale bounds + injectivity + W4T byte bounds)
      - `splitK_group128_partition_cover` (non-empty, disjoint, exact cover, 128-aligned)
   4. FP8 E4M3 scale floor and NaN-propagating amax reduction:
      - `fp8_scale_floor_safe` and `amax_reduce_nan_propagating`
   5. Prefill vs decode storage separation:
      - `prefill_never_touches_x_fp8_tok` (load-bearing `selectActSource`-derived
        guard proving `B >= 33` never writes `X_fp8_tok`/`s_x_tok` for any dtype)
      - `prefill_decode_storage_separation` (`B >= 33` never touches decode-only
        storage `X_fp8_tok`, `s_x_tok`, or `split_k_scratch`, including sparse
        BF16 `TM = 16` `bf16_direct` prefill)
   6. Hopper `sm_90a` monotonic-step paired mbarrier ring protocol:
      - `ring_step_parity_sound`
-/

namespace AlienMoE.Tile

/-! ## 1. Parametric padded counts, offsets, and total tiles (`TM > 0`) -/

/-- Round `c` up to the nearest multiple of `TM` (`alignUp(c, TM)`). -/
def paddedCount (TM c : Nat) : Nat :=
  ((c + TM - 1) / TM) * TM

/-- Sum of raw expert counts over `[0, E)`. -/
def sumCounts (counts : Nat → Nat) : Nat → Nat
  | 0 => 0
  | e + 1 => sumCounts counts e + counts e

/-- Exclusive prefix sum of raw counts `offsets[e] = sum_{j < e} counts[j]`. -/
def rawOffsets (counts : Nat → Nat) : Nat → Nat
  | 0 => 0
  | e + 1 => rawOffsets counts e + counts e

/-- Exclusive prefix sum of padded counts `padded_offsets[e] = sum_{j < e} alignUp(counts[j], TM)`. -/
def paddedOffsets (TM : Nat) (counts : Nat → Nat) : Nat → Nat
  | 0 => 0
  | e + 1 => paddedOffsets TM counts e + paddedCount TM (counts e)

/-- Exclusive tile prefix `tile_offsets[e] = padded_offsets[e] / TM`. -/
def tileOffsets (TM : Nat) (counts : Nat → Nat) (e : Nat) : Nat :=
  paddedOffsets TM counts e / TM

/-- Total M-tiles across `E` experts. -/
def totalTiles (TM : Nat) (counts : Nat → Nat) (E : Nat) : Nat :=
  tileOffsets TM counts E

/-- `paddedCount TM c` is a multiple of `TM`, at least `c`, strictly below `c + TM`,
    and equals `0` at `c = 0`. -/
theorem paddedCount_aligned_and_bounded (TM c : Nat) (hTM : 0 < TM) :
    paddedCount TM c % TM = 0 ∧
    c ≤ paddedCount TM c ∧
    paddedCount TM c ≤ c + (TM - 1) ∧
    paddedCount TM c < c + TM ∧
    paddedCount TM 0 = 0 := by
  unfold paddedCount
  have hmod0 : ((c + TM - 1) / TM * TM) % TM = 0 := Nat.mul_mod_left _ _
  have hdiv : ((c + TM - 1) / TM) * TM + (c + TM - 1) % TM = c + TM - 1 := by
    rw [Nat.mul_comm]; exact Nat.div_add_mod (c + TM - 1) TM
  have hrem : (c + TM - 1) % TM < TM := Nat.mod_lt (c + TM - 1) hTM
  have hz : (0 + TM - 1) / TM = 0 := Nat.div_eq_of_lt (by omega)
  refine ⟨hmod0, by omega, by omega, by omega, ?_⟩
  rw [hz, Nat.zero_mul]

/-- Every `paddedOffsets[e]` is a multiple of `TM`. -/
theorem paddedOffsets_aligned (TM : Nat) (hTM : 0 < TM) (counts : Nat → Nat) (e : Nat) :
    paddedOffsets TM counts e % TM = 0 := by
  induction e with
  | zero => simp [paddedOffsets]
  | succ e ih =>
    simp only [paddedOffsets]
    have hc := (paddedCount_aligned_and_bounded TM (counts e) hTM).1
    rw [Nat.add_mod, ih, hc]
    simp

/-- `paddedOffsets` is monotonically non-decreasing in `e`. -/
theorem paddedOffsets_monotone (TM : Nat) (counts : Nat → Nat) :
    ∀ e1 e2, e1 ≤ e2 → paddedOffsets TM counts e1 ≤ paddedOffsets TM counts e2 := by
  intro e1 e2 hle
  induction e2 with
  | zero =>
    have he0 : e1 = 0 := by omega
    rw [he0]; exact Nat.le_refl _
  | succ e2 ih =>
    by_cases h : e1 = e2 + 1
    · rw [h]; exact Nat.le_refl _
    · have := ih (by omega)
      simp only [paddedOffsets]; omega

/-- Upper bound `paddedOffsets[E] <= M + E * (TM - 1)` where `M = sumCounts counts E`. -/
theorem paddedOffsets_upper_bound (TM : Nat) (hTM : 0 < TM)
    (counts : Nat → Nat) (E : Nat) :
    paddedOffsets TM counts E ≤ sumCounts counts E + E * (TM - 1) := by
  induction E with
  | zero => simp [paddedOffsets, sumCounts]
  | succ E ih =>
    simp only [paddedOffsets, sumCounts]
    have hc := (paddedCount_aligned_and_bounded TM (counts E) hTM).2.2.1
    have hmul : (E + 1) * (TM - 1) = E * (TM - 1) + (TM - 1) := by
      rw [Nat.add_mul, Nat.one_mul]
    omega

theorem tileOffsets_mul_TM (TM : Nat) (hTM : 0 < TM) (counts : Nat → Nat) (e : Nat) :
    tileOffsets TM counts e * TM = paddedOffsets TM counts e := by
  unfold tileOffsets
  have hmod := paddedOffsets_aligned TM hTM counts e
  have hdiv : (paddedOffsets TM counts e / TM) * TM + paddedOffsets TM counts e % TM =
      paddedOffsets TM counts e := by
    rw [Nat.mul_comm]; exact Nat.div_add_mod (paddedOffsets TM counts e) TM
  omega

theorem tileOffsets_monotone (TM : Nat) (counts : Nat → Nat) (e1 e2 : Nat) (hle : e1 ≤ e2) :
    tileOffsets TM counts e1 ≤ tileOffsets TM counts e2 := by
  unfold tileOffsets
  exact Nat.div_le_div_right (paddedOffsets_monotone TM counts e1 e2 hle)

/-- `totalTiles TM counts E <= M / TM + E` (justifying the `tile_map[M/16 + E]`
    allocation size in Section 2). -/
theorem totalTiles_upper_bound (TM : Nat) (hTM : 0 < TM)
    (counts : Nat → Nat) (E M : Nat) (hsum : sumCounts counts E = M) :
    totalTiles TM counts E * TM ≤ M + E * (TM - 1) ∧
    totalTiles TM counts E ≤ M / TM + E := by
  unfold totalTiles
  have hmul := tileOffsets_mul_TM TM hTM counts E
  have hub := paddedOffsets_upper_bound TM hTM counts E
  rw [hsum] at hub
  have h1 : tileOffsets TM counts E * TM ≤ M + E * (TM - 1) := by omega
  have h2 : tileOffsets TM counts E ≤ M / TM + E := by
    have hM : (M / TM) * TM + M % TM = M := by
      rw [Nat.mul_comm]; exact Nat.div_add_mod M TM
    have hrem : M % TM < TM := Nat.mod_lt M hTM
    have hETM : E * (TM - 1) + E = E * TM := by
      have : TM = (TM - 1) + 1 := by omega
      conv => rhs; rw [this]
      rw [Nat.mul_add, Nat.mul_one]
    have hlt : tileOffsets TM counts E * TM < (M / TM + E + 1) * TM := by
      rw [Nat.add_mul, Nat.add_mul, Nat.one_mul]
      omega
    have hle : tileOffsets TM counts E < M / TM + E + 1 :=
      Nat.lt_of_mul_lt_mul_right hlt
    omega
  exact ⟨h1, h2⟩

/-- Exact tight launch-grid bound (`mt16 = min(M, (M + E * 15) / 16)` in
    `ext/ml/moe/amoe_launch.cuh:84-85,174-175` and `max_tiles = (M + E * 63) / 64`
    in `ext/ml/moe/amoe_launch.cuh:95,103,184,203`):
    every active tile holds at least one token (`totalTiles <= M`) AND
    `totalTiles * TM <= M + E * (TM - 1)` implies `totalTiles <= (M + E * (TM - 1)) / TM`. -/
theorem totalTiles_tight_grid_bound (TM : Nat) (hTM : 0 < TM)
    (counts : Nat → Nat) (E M : Nat) (hsum : sumCounts counts E = M) :
    totalTiles TM counts E ≤ M ∧
    totalTiles TM counts E ≤ (M + E * (TM - 1)) / TM ∧
    totalTiles TM counts E ≤ min M ((M + E * (TM - 1)) / TM) := by
  have hmul := tileOffsets_mul_TM TM hTM counts E
  have hub := (totalTiles_upper_bound TM hTM counts E M hsum).1
  have hleDiv : totalTiles TM counts E ≤ (M + E * (TM - 1)) / TM :=
    (Nat.le_div_iff_mul_le hTM).mpr hub
  have hleM : totalTiles TM counts E ≤ M := by
    have haux : ∀ n, paddedOffsets TM counts n ≤ sumCounts counts n * TM := by
      intro n
      induction n with
      | zero => simp [paddedOffsets, sumCounts]
      | succ n ih =>
        simp only [paddedOffsets, sumCounts, Nat.add_mul]
        have hstep : paddedCount TM (counts n) ≤ counts n * TM := by
          cases hc : counts n with
          | zero =>
            rw [(paddedCount_aligned_and_bounded TM 0 hTM).2.2.2.2]
            simp
          | succ c' =>
            have hb := (paddedCount_aligned_and_bounded TM (c' + 1) hTM).2.2.1
            have hmul1 : (c' + 1) * TM = c' * TM + TM := by rw [Nat.add_mul, Nat.one_mul]
            have hge : c' ≤ c' * TM := Nat.le_mul_of_pos_right c' hTM
            omega
        omega
    have hpad := haux E
    rw [hsum] at hpad
    unfold totalTiles
    rw [← hmul] at hpad
    exact Nat.le_of_mul_le_mul_right hpad hTM
  exact ⟨hleM, hleDiv, Nat.le_min.mpr ⟨hleM, hleDiv⟩⟩

/-! ## 2. Padded slot map, binary-search tile lookup, and persistent grid -/

/-- Padded row index for expert `e` and local row `r`. -/
def paddedSlotMap (TM : Nat) (counts : Nat → Nat) (e r : Nat) : Nat :=
  paddedOffsets TM counts e + r

/-- Every padded row `p < paddedOffsets[E]` belongs to a unique expert `e < E`. -/
theorem exists_expert_for_padded_row (TM : Nat) (counts : Nat → Nat) :
    ∀ E p, p < paddedOffsets TM counts E →
      ∃ e < E, paddedOffsets TM counts e ≤ p ∧
        p < paddedOffsets TM counts (e + 1) := by
  intro E
  induction E with
  | zero => intro p hp; simp [paddedOffsets] at hp
  | succ E ih =>
    intro p hp
    by_cases hprev : p < paddedOffsets TM counts E
    · obtain ⟨e, he, hlo, hhi⟩ := ih p hprev
      exact ⟨e, by omega, hlo, hhi⟩
    · exact ⟨E, by omega, by omega, hp⟩

/-- Injectivity, pairwise disjointness, real-row bounds, and exact cover of
    `paddedSlotMap` over `[0, paddedOffsets[E])` partitioned cleanly into real
    rows (`r < counts e`) and padding rows (`counts e <= r < paddedCount TM (counts e)`). -/
theorem paddedSlotMap_injective_disjoint_cover (TM : Nat) (hTM : 0 < TM)
    (counts : Nat → Nat) (E M : Nat) (hsum : sumCounts counts E = M) :
    (∀ e1 e2, e1 ≠ e2 →
      paddedOffsets TM counts (e1 + 1) ≤ paddedOffsets TM counts e2 ∨
      paddedOffsets TM counts (e2 + 1) ≤ paddedOffsets TM counts e1) ∧
    (∀ e < E, ∀ r < counts e,
      paddedOffsets TM counts e ≤ paddedSlotMap TM counts e r ∧
      paddedSlotMap TM counts e r < paddedOffsets TM counts (e + 1) ∧
      paddedSlotMap TM counts e r < M + E * (TM - 1)) ∧
    (∀ e1 e2 r1 r2,
      r1 < paddedCount TM (counts e1) →
      r2 < paddedCount TM (counts e2) →
      paddedSlotMap TM counts e1 r1 = paddedSlotMap TM counts e2 r2 →
      e1 = e2 ∧ r1 = r2) ∧
    (∀ p < paddedOffsets TM counts E,
      ∃ e < E, ∃ r < paddedCount TM (counts e),
        paddedSlotMap TM counts e r = p ∧
        (r < counts e ∨ counts e ≤ r)) := by
  have hdisj : ∀ e1 e2, e1 ≠ e2 →
      paddedOffsets TM counts (e1 + 1) ≤ paddedOffsets TM counts e2 ∨
      paddedOffsets TM counts (e2 + 1) ≤ paddedOffsets TM counts e1 := by
    intro e1 e2 hne
    by_cases hlt : e1 < e2
    · left; exact paddedOffsets_monotone TM counts (e1 + 1) e2 (by omega)
    · right; exact paddedOffsets_monotone TM counts (e2 + 1) e1 (by omega)
  refine ⟨hdisj, ?_, ?_, ?_⟩
  · intro e he r hr
    have hc := (paddedCount_aligned_and_bounded TM (counts e) hTM).2.1
    have hmono := paddedOffsets_monotone TM counts (e + 1) E (by omega)
    have hub := paddedOffsets_upper_bound TM hTM counts E
    rw [hsum] at hub
    unfold paddedSlotMap
    simp only [paddedOffsets] at hmono ⊢
    omega
  · intro e1 e2 r1 r2 hr1 hr2 heq
    unfold paddedSlotMap at heq
    have hsame : e1 = e2 := by
      by_cases h : e1 = e2
      · exact h
      · rcases hdisj e1 e2 h with h1 | h2
        · simp only [paddedOffsets] at h1; omega
        · simp only [paddedOffsets] at h2; omega
    subst hsame
    exact ⟨rfl, by omega⟩
  · intro p hp
    obtain ⟨e, he, hlo, hhi⟩ := exists_expert_for_padded_row TM counts E p hp
    simp only [paddedOffsets] at hhi
    refine ⟨e, he, p - paddedOffsets TM counts e, by omega, ?_, ?_⟩
    · unfold paddedSlotMap; omega
    · omega

/-- Binary search on non-decreasing `arr[lo..hi]` (`arr lo <= tid < arr hi`)
    finding the unique `e in [lo, hi)` with `arr e <= tid < arr (e + 1)`. -/
def bsearchStep (arr : Nat → Nat) (tid : Nat) : Nat → Nat → Nat → Nat
  | 0, lo, _ => lo
  | fuel + 1, lo, hi =>
    if lo + 1 ≥ hi then lo
    else
      let mid := (lo + hi) / 2
      if arr mid ≤ tid then bsearchStep arr tid fuel mid hi
      else bsearchStep arr tid fuel lo mid

theorem bsearchStep_spec (arr : Nat → Nat) (tid : Nat) :
    ∀ fuel lo hi,
      lo < hi →
      hi - lo ≤ fuel + 1 →
      arr lo ≤ tid →
      tid < arr hi →
      let e := bsearchStep arr tid fuel lo hi
      lo ≤ e ∧ e < hi ∧ arr e ≤ tid ∧ tid < arr (e + 1) := by
  intro fuel
  induction fuel with
  | zero =>
    intro lo hi hlt hspan hlo hhi
    have heq : hi = lo + 1 := by omega
    subst heq
    simp [bsearchStep, hlo, hhi]
  | succ fuel ih =>
    intro lo hi hlt hspan hlo hhi
    simp only [bsearchStep]
    by_cases hbase : lo + 1 ≥ hi
    · have heq : hi = lo + 1 := by omega
      subst heq
      simp only [hbase, ite_true]
      exact ⟨Nat.le_refl _, by omega, hlo, hhi⟩
    · simp only [hbase, ite_false]
      have hmidLo : lo < (lo + hi) / 2 := by omega
      have hmidHi : (lo + hi) / 2 < hi := by omega
      by_cases hle : arr ((lo + hi) / 2) ≤ tid
      · simp only [hle, ite_true]
        have r := ih ((lo + hi) / 2) hi hmidHi (by omega) hle hhi
        exact ⟨by omega, r.2.1, r.2.2.1, r.2.2.2⟩
      · simp only [hle, ite_false]
        have r := ih lo ((lo + hi) / 2) hmidLo (by omega) hlo (by omega)
        exact ⟨r.1, by omega, r.2.2.1, r.2.2.2⟩

/-- Binary search over `tileOffsets[0..E]` for `tid < totalTiles`. -/
def tileExpertSearch (TM : Nat) (counts : Nat → Nat) (E tid : Nat) : Nat :=
  bsearchStep (tileOffsets TM counts) tid E 0 E

/-- Exact binary-search tile-to-expert lookup: for every `tid < totalTiles`,
    `tileExpertSearch` returns the UNIQUE expert `e < E` with
    `tileOffsets[e] <= tid < tileOffsets[e + 1]`. -/
theorem tile_expert_search_exact (TM : Nat) (counts : Nat → Nat) (E tid : Nat)
    (htid : tid < totalTiles TM counts E) :
    let e := tileExpertSearch TM counts E tid
    e < E ∧
    tileOffsets TM counts e ≤ tid ∧
    tid < tileOffsets TM counts (e + 1) ∧
    (∀ e' < E, tileOffsets TM counts e' ≤ tid → tid < tileOffsets TM counts (e' + 1) → e' = e) := by
  intro e
  have hEpos : 0 < E := by
    cases E with
    | zero => simp [totalTiles, tileOffsets, paddedOffsets] at htid
    | succ _ => omega
  have h0 : tileOffsets TM counts 0 = 0 := by simp [tileOffsets, paddedOffsets]
  have hr := bsearchStep_spec (tileOffsets TM counts) tid E 0 E hEpos (by omega) (by omega) htid
  have hlo : tileOffsets TM counts e ≤ tid := hr.2.2.1
  have hhi : tid < tileOffsets TM counts (e + 1) := hr.2.2.2
  refine ⟨hr.2.1, hlo, hhi, ?_⟩
  intro e' _ hlo' hhi'
  by_cases hlt : e' < e
  · have hm := tileOffsets_monotone TM counts (e' + 1) e (by omega)
    omega
  · by_cases hgt : e < e'
    · have hm := tileOffsets_monotone TM counts (e + 1) e' (by omega)
      omega
    · omega

/-- Every row access `(tid, rowOffset)` (`tid < totalTiles`, `rowOffset < TM`)
    maps to an in-bounds padded row `< paddedOffsets[e+1] <= paddedOffsets[E] <= M + E * (TM - 1)`,
    and every real row `localRow < counts[e]` maps to an in-bounds unpadded slot `< M`. -/
theorem tile_access_in_bounds (TM : Nat) (hTM : 0 < TM)
    (counts : Nat → Nat) (E M tid rowOffset : Nat)
    (hsum : sumCounts counts E = M)
    (htid : tid < totalTiles TM counts E) (hrow : rowOffset < TM) :
    let e := tileExpertSearch TM counts E tid
    let localRow := (tid - tileOffsets TM counts e) * TM + rowOffset
    let paddedRow := paddedOffsets TM counts e + localRow
    paddedRow = tid * TM + rowOffset ∧
    paddedRow < paddedOffsets TM counts (e + 1) ∧
    paddedRow < paddedOffsets TM counts E ∧
    paddedRow < M + E * (TM - 1) ∧
    (localRow < counts e → rawOffsets counts e + localRow < M) := by
  intro e localRow paddedRow
  have hsearch := tile_expert_search_exact TM counts E tid htid
  have heE : e < E := hsearch.1
  have hlo : tileOffsets TM counts e ≤ tid := hsearch.2.1
  have hhi : tid < tileOffsets TM counts (e + 1) := hsearch.2.2.1
  have hmE := tileOffsets_mul_TM TM hTM counts e
  have hmE1 := tileOffsets_mul_TM TM hTM counts (e + 1)
  have hmono := paddedOffsets_monotone TM counts (e + 1) E (by omega)
  have hub := paddedOffsets_upper_bound TM hTM counts E
  rw [hsum] at hub
  have hEq : paddedRow = tid * TM + rowOffset := by
    unfold paddedRow localRow
    rw [← hmE, Nat.sub_mul]
    have : tileOffsets TM counts e * TM ≤ tid * TM := Nat.mul_le_mul_right TM hlo
    omega
  have hlt1 : paddedRow < paddedOffsets TM counts (e + 1) := by
    rw [hEq, ← hmE1]
    have : (tid + 1) * TM ≤ tileOffsets TM counts (e + 1) * TM :=
      Nat.mul_le_mul_right TM (by omega)
    rw [Nat.add_mul, Nat.one_mul] at this
    omega
  have hraw : ∀ n, rawOffsets counts n = sumCounts counts n := by
    intro n; induction n with
    | zero => rfl
    | succ n ihn => simp [rawOffsets, sumCounts, ihn]
  have hrawMono : ∀ a b, a ≤ b → rawOffsets counts a ≤ rawOffsets counts b := by
    intro a b hab
    induction b with
    | zero => have ha0 : a = 0 := by omega
              rw [ha0]; exact Nat.le_refl _
    | succ b ihb =>
      by_cases h : a = b + 1
      · rw [h]; exact Nat.le_refl _
      · have := ihb (by omega); simp only [rawOffsets]; omega
  refine ⟨hEq, hlt1, by omega, by omega, ?_⟩
  intro hreal
  have hnext : rawOffsets counts (e + 1) = rawOffsets counts e + counts e := rfl
  have hm2 := hrawMono (e + 1) E (by omega)
  rw [hraw E, hsum] at hm2
  omega

/-- Persistent grid-stride schedule `tid = cta + iter * gridSize` visits every
    tile `tid < numTiles` via a unique `(cta < gridSize, iter)` pair. -/
theorem persistent_grid_covers_all_tiles (gridSize numTiles : Nat) (hG : 0 < gridSize) :
    (∀ tid < numTiles,
      let cta := tid % gridSize
      let iter := tid / gridSize
      cta < gridSize ∧ cta + iter * gridSize = tid) ∧
    (∀ cta1 iter1 cta2 iter2,
      cta1 < gridSize → cta2 < gridSize →
      cta1 + iter1 * gridSize = cta2 + iter2 * gridSize →
      cta1 = cta2 ∧ iter1 = iter2) := by
  constructor
  · intro tid _
    have hdiv : (tid / gridSize) * gridSize + tid % gridSize = tid := by
      rw [Nat.mul_comm]; exact Nat.div_add_mod tid gridSize
    exact ⟨Nat.mod_lt tid hG, by omega⟩
  · intro cta1 iter1 cta2 iter2 h1 h2 heq
    have hmod : cta1 = cta2 := by
      have hm1 : (cta1 + iter1 * gridSize) % gridSize = cta1 := by
        rw [Nat.add_comm, Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt h1]
      have hm2 : (cta2 + iter2 * gridSize) % gridSize = cta2 := by
        rw [Nat.add_comm, Nat.mul_comm, Nat.mul_add_mod, Nat.mod_eq_of_lt h2]
      rw [← hm1, heq, hm2]
    subst hmod
    have hmul : iter1 * gridSize = iter2 * gridSize := by omega
    exact ⟨rfl, Nat.eq_of_mul_eq_mul_right hG hmul⟩

/-! ## 3. W4A16 nibble bijectivity, group-128 indexing, and Split-K partitioning -/

/-- Pack two 4-bit unsigned nibbles `q0, q1 in [0, 15]` into one byte. -/
def packNibbles (q0 q1 : Nat) : Nat := q0 ||| (q1 <<< 4)

/-- Unpack low nibble `byte & 0xF`. -/
def unpackLo (b : Nat) : Nat := b &&& 15

/-- Unpack high nibble `(byte >> 4) & 0xF`. -/
def unpackHi (b : Nat) : Nat := (b >>> 4) &&& 15

/-- Exact W4A16 nibble pack/unpack bijectivity on `[0, 15] x [0, 15]`. -/
theorem w4_nibble_bijective (q0 q1 : Nat) (h0 : q0 < 16) (h1 : q1 < 16) :
    packNibbles q0 q1 < 256 ∧
    unpackLo (packNibbles q0 q1) = q0 ∧
    unpackHi (packNibbles q0 q1) = q1 := by
  have hdec : ∀ a : Fin 16, ∀ b : Fin 16,
      packNibbles a.val b.val < 256 ∧
      unpackLo (packNibbles a.val b.val) = a.val ∧
      unpackHi (packNibbles a.val b.val) = b.val := by
    decide
  exact hdec ⟨q0, h0⟩ ⟨q1, h1⟩

/-- Symmetric signed W4 value `q - 8` lies strictly in `[-8, 7]`. -/
theorem w4_signed_range (q : Nat) (hq : q < 16) :
    (-8 : Int) ≤ (q : Int) - 8 ∧ (q : Int) - 8 ≤ 7 := by
  omega

/-- Group-major W4A16 scale index `(e * K_groups + g) * N_dim + n`. -/
def w4ScaleIdx (KGroups NDim e g n : Nat) : Nat :=
  (e * KGroups + g) * NDim + n

/-- Packed W4T byte offset `((e * N_dim + n) * (K_dim / 2)) + g * 64 + byteInGroup`. -/
def w4tByteOffset (KDim NDim e n g byteInGroup : Nat) : Nat :=
  (e * NDim + n) * (KDim / 2) + g * 64 + byteInGroup

/-- W4A16 group-128 scale indexing and W4T byte offset bounds and injectivity. -/
theorem w4_group128_in_bounds (E KGroups NDim : Nat)
    (e k n byteInGroup : Nat)
    (he : e < E) (hk : k < 128 * KGroups) (hn : n < NDim) (hb : byteInGroup < 64) :
    let KDim := 128 * KGroups
    let g := k / 128
    g < KGroups ∧
    w4ScaleIdx KGroups NDim e g n < E * KGroups * NDim ∧
    w4tByteOffset KDim NDim e n g byteInGroup < E * NDim * (KDim / 2) := by
  intro KDim g
  have hg : g < KGroups := (Nat.div_lt_iff_lt_mul (by omega : 0 < 128)).mpr (by rw [Nat.mul_comm]; exact hk)
  have h1 : e * KGroups + g < E * KGroups := by
    have : (e + 1) * KGroups ≤ E * KGroups := Nat.mul_le_mul_right KGroups (by omega)
    rw [Nat.add_mul, Nat.one_mul] at this; omega
  have h2 : w4ScaleIdx KGroups NDim e g n < E * KGroups * NDim := by
    unfold w4ScaleIdx
    have : (e * KGroups + g + 1) * NDim ≤ (E * KGroups) * NDim :=
      Nat.mul_le_mul_right NDim (by omega)
    rw [Nat.add_mul, Nat.one_mul] at this; omega
  have hhalf : KDim / 2 = 64 * KGroups := by
    unfold KDim
    have : 128 * KGroups = 2 * (64 * KGroups) := by omega
    rw [this, Nat.mul_div_right _ (by omega)]
  have h3 : g * 64 + byteInGroup < KDim / 2 := by
    rw [hhalf]
    have : (g + 1) * 64 ≤ KGroups * 64 := Nat.mul_le_mul_right 64 (by omega)
    rw [Nat.add_mul, Nat.one_mul] at this
    have hcomm : KGroups * 64 = 64 * KGroups := Nat.mul_comm _ _
    omega
  have h4 : e * NDim + n < E * NDim := by
    have : (e + 1) * NDim ≤ E * NDim := Nat.mul_le_mul_right NDim (by omega)
    rw [Nat.add_mul, Nat.one_mul] at this; omega
  have h5 : w4tByteOffset KDim NDim e n g byteInGroup < E * NDim * (KDim / 2) := by
    unfold w4tByteOffset
    have : (e * NDim + n + 1) * (KDim / 2) ≤ (E * NDim) * (KDim / 2) :=
      Nat.mul_le_mul_right (KDim / 2) (by omega)
    rw [Nat.add_mul, Nat.one_mul] at this; omega
  exact ⟨hg, h2, h5⟩

/-- Group-major W4A16 scale index is injective on `(e, g, n)`. -/
theorem w4_scale_index_injective (KGroups NDim : Nat) (hKG : 0 < KGroups) (hN : 0 < NDim)
    (e1 g1 n1 e2 g2 n2 : Nat)
    (hg1 : g1 < KGroups) (hg2 : g2 < KGroups)
    (hn1 : n1 < NDim) (hn2 : n2 < NDim)
    (heq : w4ScaleIdx KGroups NDim e1 g1 n1 = w4ScaleIdx KGroups NDim e2 g2 n2) :
    e1 = e2 ∧ g1 = g2 ∧ n1 = n2 := by
  unfold w4ScaleIdx at heq
  have hn : n1 = n2 := by
    have hm1 : ((e1 * KGroups + g1) * NDim + n1) % NDim = n1 := by
      rw [Nat.mul_comm _ NDim, Nat.mul_add_mod, Nat.mod_eq_of_lt hn1]
    have hm2 : ((e2 * KGroups + g2) * NDim + n2) % NDim = n2 := by
      rw [Nat.mul_comm _ NDim, Nat.mul_add_mod, Nat.mod_eq_of_lt hn2]
    rw [← hm1, heq, hm2]
  subst hn
  have houter : e1 * KGroups + g1 = e2 * KGroups + g2 :=
    Nat.eq_of_mul_eq_mul_right hN (by omega)
  have hg : g1 = g2 := by
    have hm1 : (e1 * KGroups + g1) % KGroups = g1 := by
      rw [Nat.mul_comm _ KGroups, Nat.mul_add_mod, Nat.mod_eq_of_lt hg1]
    have hm2 : (e2 * KGroups + g2) % KGroups = g2 := by
      rw [Nat.mul_comm _ KGroups, Nat.mul_add_mod, Nat.mod_eq_of_lt hg2]
    rw [← hm1, houter, hm2]
  subst hg
  have he : e1 = e2 := Nat.eq_of_mul_eq_mul_right hKG (by omega)
  exact ⟨he, rfl, rfl⟩

/-- Whole-group-128 Split-K start group `g_start(s) = (s * K_groups) / split_k`. -/
def splitKGroupStart (KGroups splitK s : Nat) : Nat :=
  (s * KGroups) / splitK

/-- Split-K start element `k_start(s) = 128 * g_start(s)`. -/
def splitKKStart (KGroups splitK s : Nat) : Nat :=
  128 * splitKGroupStart KGroups splitK s

/-- Whole-group-128 Split-K partition soundness:
    endpoints `0` and `K_groups`, strict monotonicity (non-empty slices),
    pairwise disjointness, exact cover of `[0, K_groups)`, and 128-alignment. -/
theorem splitK_group128_partition_cover (KGroups splitK : Nat)
    (hSplitLo : 1 ≤ splitK) (hSplitHi : splitK ≤ KGroups) :
    splitKGroupStart KGroups splitK 0 = 0 ∧
    splitKGroupStart KGroups splitK splitK = KGroups ∧
    (∀ s < splitK, splitKGroupStart KGroups splitK s < splitKGroupStart KGroups splitK (s + 1)) ∧
    (∀ s1 s2, s1 < s2 →
      splitKGroupStart KGroups splitK (s1 + 1) ≤ splitKGroupStart KGroups splitK s2) ∧
    (∀ g < KGroups, ∃ s < splitK,
      splitKGroupStart KGroups splitK s ≤ g ∧
      g < splitKGroupStart KGroups splitK (s + 1)) ∧
    (∀ s, splitKKStart KGroups splitK s % 128 = 0) := by
  have hSpos : 0 < splitK := by omega
  have h0 : splitKGroupStart KGroups splitK 0 = 0 := by
    simp [splitKGroupStart]
  have hEnd : splitKGroupStart KGroups splitK splitK = KGroups := by
    unfold splitKGroupStart
    exact Nat.mul_div_right KGroups hSpos
  have hStrict : ∀ s, splitKGroupStart KGroups splitK s < splitKGroupStart KGroups splitK (s + 1) := by
    intro s
    unfold splitKGroupStart
    have hmul : (s + 1) * KGroups = s * KGroups + KGroups := by rw [Nat.add_mul, Nat.one_mul]
    rw [hmul]
    have h1 : s * KGroups + splitK ≤ s * KGroups + KGroups := by omega
    have h2 : (s * KGroups + splitK) / splitK = s * KGroups / splitK + 1 :=
      Nat.add_div_right (s * KGroups) hSpos
    have h3 : (s * KGroups + splitK) / splitK ≤ (s * KGroups + KGroups) / splitK :=
      Nat.div_le_div_right h1
    omega
  have hMono : ∀ a b, a ≤ b → splitKGroupStart KGroups splitK a ≤ splitKGroupStart KGroups splitK b := by
    intro a b hab
    unfold splitKGroupStart
    exact Nat.div_le_div_right (Nat.mul_le_mul_right KGroups hab)
  have hCover : ∀ n g, g < splitKGroupStart KGroups splitK n →
      ∃ s < n, splitKGroupStart KGroups splitK s ≤ g ∧
        g < splitKGroupStart KGroups splitK (s + 1) := by
    intro n
    induction n with
    | zero => intro g hg; rw [h0] at hg; omega
    | succ n ih =>
      intro g hg
      by_cases hprev : g < splitKGroupStart KGroups splitK n
      · obtain ⟨s, hs, hlo, hhi⟩ := ih g hprev
        exact ⟨s, by omega, hlo, hhi⟩
      · exact ⟨n, by omega, by omega, hg⟩
  refine ⟨h0, hEnd, fun s _ => hStrict s, fun s1 s2 hlt => hMono (s1 + 1) s2 (by omega), ?_, ?_⟩
  · intro g hg
    rw [← hEnd] at hg
    exact hCover splitK g hg
  · intro s
    unfold splitKKStart
    exact Nat.mul_mod_right 128 _

/-! ## 4. FP8 E4M3 scale-floor safety and NaN-propagating amax reduction -/

/-- Rational/scaled-integer FP8 dynamic quantization model:
    `amax >= 0`, `sMin > 0`, `scale = if amax = 0 then 1 else max(amax, 448 * sMin) / 448`. -/
def fp8ScaleNum (sMin amax : Nat) : Nat :=
  if amax = 0 then 448 else max amax (448 * sMin)

/-- FP8 scale-floor safety:
    1. `fp8ScaleNum > 0` unconditionally (no division by zero when `sMin > 0`).
    2. `amax = 0` yields zero quantized magnitude `(0 * 448) / scale = 0`.
    3. For any `absX <= amax`, scaled magnitude `(absX * 448) / fp8ScaleNum <= 448`. -/
theorem fp8_scale_floor_safe (sMin amax absX : Nat) (hMin : 0 < sMin) (hle : absX ≤ amax) :
    0 < fp8ScaleNum sMin amax ∧
    (amax = 0 → absX * 448 / fp8ScaleNum sMin amax = 0) ∧
    absX * 448 / fp8ScaleNum sMin amax ≤ 448 := by
  unfold fp8ScaleNum
  by_cases hz : amax = 0
  · subst hz
    have hx0 : absX = 0 := by omega
    subst hx0
    simp
  · simp only [hz, ite_false]
    have hpos : 0 < max amax (448 * sMin) := by
      have : 448 * sMin ≤ max amax (448 * sMin) := Nat.le_max_right _ _
      omega
    have hamax : amax ≤ max amax (448 * sMin) := Nat.le_max_left _ _
    have hmul : absX * 448 ≤ 448 * max amax (448 * sMin) := by
      rw [Nat.mul_comm absX 448]
      exact Nat.mul_le_mul_left 448 (by omega)
    have hdiv : absX * 448 / max amax (448 * sMin) ≤ 448 :=
      (Nat.div_le_iff_le_mul_add_pred hpos).mpr (by
        have h1 : 448 * max amax (448 * sMin) = max amax (448 * sMin) * 448 := Nat.mul_comm _ _
        omega)
    exact ⟨hpos, fun h => False.elim h, hdiv⟩

/-- Option-tagged NaN-propagating `amoe_amax_reduce`: `none` = NaN, `some v` = finite magnitude. -/
def amaxReduceOp (a b : Option Nat) : Option Nat :=
  match a, b with
  | none, _ => none
  | _, none => none
  | some x, some y => some (max x y)

/-- Fold `amaxReduceOp` across a group list. -/
def amaxReduceList : List (Option Nat) → Option Nat
  | [] => some 0
  | x :: xs => amaxReduceOp x (amaxReduceList xs)

/-- NaN-propagating `amax` reduction: `amaxReduceList xs = none` iff `none ∈ xs`. -/
theorem amax_reduce_nan_propagating (xs : List (Option Nat)) :
    amaxReduceList xs = none ↔ none ∈ xs := by
  induction xs with
  | nil => simp [amaxReduceList]
  | cons x xs ih =>
    simp only [amaxReduceList, List.mem_cons]
    cases x with
    | none => simp [amaxReduceOp]
    | some v =>
      cases hxs : amaxReduceList xs with
      | none =>
        simp only [amaxReduceOp, true_iff]
        exact Or.inr (ih.mp hxs)
      | some m =>
        simp only [amaxReduceOp, reduceCtorEq, false_iff, not_or]
        refine ⟨by simp, fun hmem => ?_⟩
        rw [ih.mpr hmem] at hxs
        cases hxs

/-! ## 5. Prefill vs decode storage separation (`B >= 33` vs `1 <= B <= 32`) -/

/-- Activation source selected on the host from `(B, cfg)`. -/
inductive ActSource where
  | directGatherX
  | xPerm
  deriving DecidableEq

/-- Host-side tile height `TM in {16, 64}` selector (`amoe_select_tm` in
    `ext/ml/moe/amoe_plan.cuh:260-266`). -/
def selectTM (B K E cutoff : Nat) : Nat :=
  if B ≤ 32 then 16
  else if B * K < cutoff * E then 16 else 64

/-- Sparse-prefill BF16 direct-gather predicate (`dtype == AMOE_DTYPE_BF16 && TM == 16`,
    matching `bf16_direct` in `ext/ml/moe/amoe_launch.cuh:43`). -/
def isBf16Direct (B K E cutoff dtype : Nat) : Bool :=
  decide (dtype = 0) && decide (selectTM B K E cutoff = 16)

/-- Host-side activation source selector matching `ext/ml/moe/amoe_launch.cuh:43-64`:
    decode (`B <= 32`) OR sparse BF16 `TM == 16` prefill (`bf16_direct`) reads `X`
    directly via `inv_padded_tok`; all other prefill paths materialize `X_perm`. -/
def selectActSource (B K E cutoff dtype : Nat) : ActSource :=
  if B ≤ 32 ∨ isBf16Direct B K E cutoff dtype = true then ActSource.directGatherX else ActSource.xPerm

/-- Host-side whole-group-128 `split_k` selector (Section 4.2). -/
def selectSplitK (B numSMs estTiles nTiles numKGroups : Nat) : Nat :=
  if B ≤ 32 then
    let denom := max 1 (estTiles * nTiles)
    let raw := numSMs / denom
    let hi := min 16 numKGroups
    max 1 (min raw hi)
  else
    1

/-- Whether the routed launch path writes decode-only FP8 token buffers
    `X_fp8_tok` and `s_x_tok` (sized for `Bdec = min(Bmax, 32)` tokens in
    `ext/ml/moe/amoe_plan.cuh:195,230`; written strictly in the `is_w8a8` branch of
    `if (is_decode || bf16_direct)` at `ext/ml/moe/amoe_launch.cuh:44-52`, where
    `AMOE_DTYPE_FP8_E4M3 = 1`). -/
def touchesXFp8Tok (B K E cutoff dtype : Nat) : Bool :=
  decide (selectActSource B K E cutoff dtype = ActSource.directGatherX) && decide (dtype = 1)

/-- Whether the routed launch path addresses any decode-only workspace buffer
    (`X_fp8_tok`, `s_x_tok`, or `split_k_scratch`, all sized for `Bdec = min(Bmax, 32)`
    in `ext/ml/moe/amoe_plan.cuh:195,200,230`), derived from `selectActSource` and
    `selectSplitK`. -/
def usesDecodeOnlyStorage (B K E cutoff dtype numSMs estTiles nTiles numKGroups : Nat) : Bool :=
  touchesXFp8Tok B K E cutoff dtype ||
    decide (1 < selectSplitK B numSMs estTiles nTiles numKGroups)

/-- In prefill (`B >= 33`), `X_fp8_tok` and `s_x_tok` are never touched for any
    `dtype`, even when `bf16_direct` takes the `directGatherX` path (`dtype = 0`,
    `TM = 16`). Widening `bf16_direct` to allow `dtype = 1` (`AMOE_DTYPE_FP8_E4M3`)
    refutes this theorem. -/
theorem prefill_never_touches_x_fp8_tok (B K E cutoff dtype : Nat) (hPre : 33 ≤ B) :
    touchesXFp8Tok B K E cutoff dtype = false := by
  unfold touchesXFp8Tok selectActSource isBf16Direct
  have hnot : ¬(B ≤ 32) := by omega
  by_cases hdt : dtype = 1
  · subst hdt; simp [hnot]
  · simp [hdt]

/-- Prefill vs decode storage separation (aligned with `bf16_direct` in
    `ext/ml/moe/amoe_launch.cuh:43-64`):
    1. Whenever `B >= 33` (prefill): `selectSplitK = 1`, `touchesXFp8Tok = false`,
       and `usesDecodeOnlyStorage = false` (derived from `selectActSource` and
       `selectSplitK`, so decode-only buffers `X_fp8_tok`, `s_x_tok`, and
       `split_k_scratch` remain unreachable even when `bf16_direct` gathers `X`
       directly), `TM in {16, 64}`, non-BF16 or `TM = 64` prefill uses `xPerm`,
       and sparse BF16 `TM = 16` prefill uses `directGatherX` without touching
       decode-only storage.
    2. Whenever `1 <= B <= 32` (decode): activation source is `directGatherX`,
       `TM = 16`, and when `numKGroups >= 1`, `1 <= selectSplitK <= min 16 numKGroups`. -/
theorem prefill_decode_storage_separation
    (B K E cutoff dtype numSMs estTiles nTiles numKGroups : Nat) :
    (33 ≤ B →
      selectSplitK B numSMs estTiles nTiles numKGroups = 1 ∧
      touchesXFp8Tok B K E cutoff dtype = false ∧
      usesDecodeOnlyStorage B K E cutoff dtype numSMs estTiles nTiles numKGroups = false ∧
      (selectTM B K E cutoff = 16 ∨ selectTM B K E cutoff = 64) ∧
      ((dtype ≠ 0 ∨ selectTM B K E cutoff = 64) → selectActSource B K E cutoff dtype = ActSource.xPerm) ∧
      ((dtype = 0 ∧ selectTM B K E cutoff = 16) → selectActSource B K E cutoff dtype = ActSource.directGatherX)) ∧
    (1 ≤ B → B ≤ 32 → 1 ≤ numKGroups →
      selectActSource B K E cutoff dtype = ActSource.directGatherX ∧
      selectTM B K E cutoff = 16 ∧
      1 ≤ selectSplitK B numSMs estTiles nTiles numKGroups ∧
      selectSplitK B numSMs estTiles nTiles numKGroups ≤ min 16 numKGroups) := by
  constructor
  · intro hPre
    have hnot : ¬(B ≤ 32) := by omega
    have hsk : selectSplitK B numSMs estTiles nTiles numKGroups = 1 := by
      simp [selectSplitK, hnot]
    have hxf : touchesXFp8Tok B K E cutoff dtype = false :=
      prefill_never_touches_x_fp8_tok B K E cutoff dtype hPre
    have hdec : usesDecodeOnlyStorage B K E cutoff dtype numSMs estTiles nTiles numKGroups = false := by
      unfold usesDecodeOnlyStorage
      rw [hxf, hsk]
      rfl
    refine ⟨hsk, hxf, hdec, ?_, ?_, ?_⟩
    · unfold selectTM
      simp only [hnot, ite_false]
      split <;> simp
    · intro hNonDirect
      unfold selectActSource isBf16Direct
      have hbf : (decide (dtype = 0) && decide (selectTM B K E cutoff = 16)) ≠ true := by
        intro hEq
        simp only [Bool.and_eq_true, decide_eq_true_eq] at hEq
        rcases hNonDirect with hdt | htm
        · exact hdt hEq.1
        · omega
      simp [hnot, hbf]
    · intro hDirect
      unfold selectActSource isBf16Direct
      simp [hDirect.1, hDirect.2]
  · intro _ hDec hKG
    refine ⟨by simp [selectActSource, hDec], by simp [selectTM, hDec], ?_, ?_⟩
    · unfold selectSplitK
      simp only [hDec, ite_true]
      exact Nat.le_max_left 1 _
    · unfold selectSplitK
      simp only [hDec, ite_true]
      have h1 : 1 ≤ min 16 numKGroups := by omega
      have h2 : min (numSMs / max 1 (estTiles * nTiles)) (min 16 numKGroups) ≤ min 16 numKGroups :=
        Nat.min_le_right _ _
      exact Nat.max_le.mpr ⟨h1, h2⟩

/-! ## 6. Hopper `sm_90a` monotonic-step paired `mbarrier` ring protocol -/

/-- Ring stage index `s = step % STAGES`. -/
def ringStage (stages step : Nat) : Nat := step % stages

/-- Ring phase parity `p = (step / STAGES) % 2`. -/
def ringParity (stages step : Nat) : Nat := (step / stages) % 2

/-- Bitwise XOR by 1 on `{0, 1}`: `p ^ 1`. -/
def flipParity (p : Nat) : Nat := 1 - p % 2

/-- Ring state tracking total producer steps issued and consumer steps retired. -/
structure RingState (stages : Nat) where
  prodStep : Nat
  consStep : Nat

/-- Legal ring invariant: consumer never overtakes producer, and producer stays
    strictly at most `STAGES` steps ahead of consumer (`0 <= prod - cons <= STAGES`). -/
def RingInv (stages : Nat) (st : RingState stages) : Prop :=
  st.consStep ≤ st.prodStep ∧ st.prodStep - st.consStep ≤ stages

/-- Producer wait condition: skip `empty_mbar` for `step < stages`; otherwise
    require `consStep` to have retired previous wrap `step - stages`. -/
def canProduce (stages : Nat) (st : RingState stages) : Prop :=
  st.prodStep < stages ∨ st.prodStep - stages < st.consStep

/-- Consumer wait condition: require `full_mbar` for `consStep` to be filled. -/
def canConsume (stages : Nat) (st : RingState stages) : Prop :=
  st.consStep < st.prodStep

/-- Monotonic-step ring parity and liveness/safety soundness:
    1. Advancing by `STAGES` preserves the stage slot and flips parity cleanly:
       `ringParity stages (step + stages) = flipParity (ringParity stages step)`.
    2. For `step >= stages`, the previous wrap `step - stages` occupies the exact
       same stage with opposite parity `ringParity stages (step - stages) = flipParity (ringParity stages step)`.
    3. Both producer step (when `canProduce`) and consumer step (when `canConsume`)
       preserve `RingInv`: `0 <= prodStep - consStep <= stages`, so no live stage
       is ever overwritten before consumer retirement, and whenever `prodStep` and
       `consStep` are finite, at least one of `canProduce` or `canConsume` holds
       (zero deadlock). -/
theorem ring_step_parity_sound (stages : Nat) (hS : 0 < stages) :
    (∀ step,
      ringStage stages (step + stages) = ringStage stages step ∧
      ringParity stages (step + stages) = flipParity (ringParity stages step)) ∧
    (∀ step, stages ≤ step →
      ringStage stages (step - stages) = ringStage stages step ∧
      ringParity stages (step - stages) = flipParity (ringParity stages step)) ∧
    (∀ st : RingState stages, RingInv stages st → canProduce stages st →
      RingInv stages ⟨st.prodStep + 1, st.consStep⟩) ∧
    (∀ st : RingState stages, RingInv stages st → canConsume stages st →
      RingInv stages ⟨st.prodStep, st.consStep + 1⟩) ∧
    (∀ st : RingState stages, RingInv stages st →
      canProduce stages st ∨ canConsume stages st) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro step
    constructor
    · unfold ringStage; exact Nat.add_mod_right step stages
    · unfold ringParity flipParity
      rw [Nat.add_div_right step hS]
      omega
  · intro step hge
    have hstep : step = (step - stages) + stages := by omega
    constructor
    · unfold ringStage
      conv => rhs; rw [hstep]
      exact (Nat.add_mod_right (step - stages) stages).symm
    · unfold ringParity flipParity
      have hd : step / stages = (step - stages) / stages + 1 := by
        conv => lhs; rw [hstep]
        exact Nat.add_div_right (step - stages) hS
      rw [hd]
      omega
  · intro st hinv hprod
    unfold RingInv canProduce at *
    dsimp only
    omega
  · intro st hinv hcons
    unfold RingInv canConsume at *
    dsimp only
    omega
  · intro st hinv
    unfold RingInv canProduce canConsume at *
    by_cases h : st.consStep < st.prodStep
    · exact Or.inr h
    · left; omega

/-- Per-stage physical ring slot tracking active occupancy, monotonic generation
    (`gen = prodStep` at issue, avoiding 1-bit parity wrap), outstanding TMA bytes,
    WGMMA consumer wait completion (`wg0WgmmaDone`, `wg1WgmmaDone`), and independent
    `empty_bar` arrivals (`wg0Done`, `wg1Done`). -/
structure StageSlot where
  active       : Bool
  gen          : Nat
  txPending    : Nat
  wg0WgmmaDone : Bool
  wg1WgmmaDone : Bool
  wg0Done      : Bool
  wg1Done      : Bool
  deriving DecidableEq

/-- Per-stage 2-consumer-WG Hopper ring state matching the 4-stage paired
    mbarrier ring in `amoe_sm90_bf16_*` and `amoe_sm90_fp8_*`. -/
structure HopperRing2WG (stages : Nat) where
  prodStep : Nat
  consStep : Nat
  slots    : Nat → StageSlot

/-- Update one physical ring slot without modifying any other slot. -/
def updateSlot (f : Nat → StageSlot) (idx : Nat) (v : StageSlot) : Nat → StageSlot :=
  fun s => if s = idx then v else f s

/-- Per-stage invariant: `consStep <= prodStep`, occupancy bounded by `stages`,
    every active step `k in [consStep, prodStep)` owns physical slot `k % stages`
    with `active = true` and `gen = k`, and every inactive physical slot has
    `active = false`, zero pending bytes, and cleared WGMMA/WG flags. -/
def HopperRing2WGInv (stages : Nat) (st : HopperRing2WG stages) : Prop :=
  0 < stages ∧
  st.consStep ≤ st.prodStep ∧
  st.prodStep - st.consStep ≤ stages ∧
  (∀ k : Nat, st.consStep ≤ k → k < st.prodStep →
    (st.slots (k % stages)).active = true ∧ (st.slots (k % stages)).gen = k) ∧
  (∀ s : Nat, (∀ k : Nat, st.consStep ≤ k → k < st.prodStep → k % stages ≠ s) →
    (st.slots s).active = false ∧
    (st.slots s).txPending = 0 ∧
    (st.slots s).wg0WgmmaDone = false ∧
    (st.slots s).wg1WgmmaDone = false ∧
    (st.slots s).wg0Done = false ∧
    (st.slots s).wg1Done = false)

/-- Producer issues one stage load with `txBytes` expected TMA bytes onto physical
    slot `prodStep % stages` with monotonic generation `prodStep`, setting
    `active = true` and clearing WGMMA/WG flags. -/
def ring2wgIssue (st : HopperRing2WG stages) (txBytes : Nat) : HopperRing2WG stages :=
  let slot := st.prodStep % stages
  ⟨st.prodStep + 1, st.consStep,
   updateSlot st.slots slot ⟨true, st.prodStep, txBytes, false, false, false, false⟩⟩

/-- Generation-validated TMA hardware completion for physical slot `slot`:
    requires `active = true`, exact generation match (`evGen = cur.gen`),
    and `bytes <= txPending`; inactive, stale-generation, or excess completions
    are strictly rejected as no-ops. -/
def ring2wgTmaComplete (st : HopperRing2WG stages) (slot : Nat) (evGen : Nat)
    (bytes : Nat) : HopperRing2WG stages :=
  let cur := st.slots slot
  if cur.active = true ∧ evGen = cur.gen ∧ bytes ≤ cur.txPending then
    ⟨st.prodStep, st.consStep,
     updateSlot st.slots slot
       ⟨true, cur.gen, cur.txPending - bytes, cur.wg0WgmmaDone, cur.wg1WgmmaDone,
        cur.wg0Done, cur.wg1Done⟩⟩
  else st

/-- Consumer warpgroup 0 completes `wgmma.wait_group` for active slot `slot`
    only after TMA completion (`txPending = 0`) and matching generation. -/
def ring2wgWgmmaWaitWG0 (st : HopperRing2WG stages) (slot : Nat) (evGen : Nat) :
    HopperRing2WG stages :=
  let cur := st.slots slot
  if cur.active = true ∧ evGen = cur.gen ∧ cur.txPending = 0 then
    ⟨st.prodStep, st.consStep,
     updateSlot st.slots slot
       ⟨true, cur.gen, 0, true, cur.wg1WgmmaDone, cur.wg0Done, cur.wg1Done⟩⟩
  else st

/-- Consumer warpgroup 1 completes `wgmma.wait_group` for active slot `slot`
    only after TMA completion (`txPending = 0`) and matching generation. -/
def ring2wgWgmmaWaitWG1 (st : HopperRing2WG stages) (slot : Nat) (evGen : Nat) :
    HopperRing2WG stages :=
  let cur := st.slots slot
  if cur.active = true ∧ evGen = cur.gen ∧ cur.txPending = 0 then
    ⟨st.prodStep, st.consStep,
     updateSlot st.slots slot
       ⟨true, cur.gen, 0, cur.wg0WgmmaDone, true, cur.wg0Done, cur.wg1Done⟩⟩
  else st

/-- Consumer warpgroup 0 arrives on `empty_bar[slot]` only when `slot` is active,
    generation matches, TMA is complete (`txPending = 0`), AND WG0's WGMMA wait
    has completed (`wg0WgmmaDone = true`). -/
def ring2wgArriveWG0 (st : HopperRing2WG stages) (slot : Nat) (evGen : Nat) :
    HopperRing2WG stages :=
  let cur := st.slots slot
  if cur.active = true ∧ evGen = cur.gen ∧ cur.txPending = 0 ∧ cur.wg0WgmmaDone = true then
    ⟨st.prodStep, st.consStep,
     updateSlot st.slots slot
       ⟨true, cur.gen, 0, true, cur.wg1WgmmaDone, true, cur.wg1Done⟩⟩
  else st

/-- Consumer warpgroup 1 arrives on `empty_bar[slot]` only when `slot` is active,
    generation matches, TMA is complete (`txPending = 0`), AND WG1's WGMMA wait
    has completed (`wg1WgmmaDone = true`). -/
def ring2wgArriveWG1 (st : HopperRing2WG stages) (slot : Nat) (evGen : Nat) :
    HopperRing2WG stages :=
  let cur := st.slots slot
  if cur.active = true ∧ evGen = cur.gen ∧ cur.txPending = 0 ∧ cur.wg1WgmmaDone = true then
    ⟨st.prodStep, st.consStep,
     updateSlot st.slots slot
       ⟨true, cur.gen, 0, cur.wg0WgmmaDone, true, cur.wg0Done, true⟩⟩
  else st

/-- Head stage retirement requires active head slot `consStep % stages` with
    exact generation `consStep`, settled TMA (`txPending = 0`), completed
    WG0/WG1 WGMMA waits, and dual WG0/WG1 arrivals. -/
def canRelease2WG (st : HopperRing2WG stages) : Prop :=
  let head := st.consStep % stages
  st.consStep < st.prodStep ∧
  (st.slots head).active = true ∧
  (st.slots head).gen = st.consStep ∧
  (st.slots head).txPending = 0 ∧
  (st.slots head).wg0WgmmaDone = true ∧
  (st.slots head).wg1WgmmaDone = true ∧
  (st.slots head).wg0Done = true ∧
  (st.slots head).wg1Done = true

def ring2wgRelease (st : HopperRing2WG stages) : HopperRing2WG stages :=
  let head := st.consStep % stages
  let cur  := st.slots head
  ⟨st.prodStep, st.consStep + 1,
   updateSlot st.slots head ⟨false, cur.gen, 0, false, false, false, false⟩⟩

/-- Distinct active steps within `[consStep, prodStep)` never alias on the same
    physical slot modulo `stages`. -/
theorem active_steps_distinct_slots (stages a b : Nat) (_hS : 0 < stages)
    (hdiff : a < b) (hspan : b - a < stages) :
    a % stages ≠ b % stages := by
  intro heq
  have h1 := Nat.div_add_mod a stages
  have h2 := Nat.div_add_mod b stages
  have hq : a / stages < b / stages := by
    cases Nat.lt_or_ge (a / stages) (b / stages) with
    | inl hlt => exact hlt
    | inr hge =>
      have hmul : stages * (b / stages) ≤ stages * (a / stages) := Nat.mul_le_mul_left stages hge
      omega
  have hmul : stages * (a / stages + 1) ≤ stages * (b / stages) := Nat.mul_le_mul_left stages hq
  rw [Nat.mul_add, Nat.mul_one] at hmul
  omega

/-- Per-stage soundness of the generation-tagged 2-WG Hopper TMA + WGMMA + paired
    mbarrier ring protocol across issue, TMA completion, WGMMA waits, dual arrivals,
    and head retirement. -/
theorem hopper_ring_2wg_tx_and_dual_arrival_sound (stages : Nat) :
    (∀ st : HopperRing2WG stages, ∀ txBytes : Nat,
      HopperRing2WGInv stages st →
      st.prodStep - st.consStep < stages →
      HopperRing2WGInv stages (ring2wgIssue st txBytes) ∧
      (∀ k : Nat, st.consStep ≤ k → k < st.prodStep →
        (ring2wgIssue st txBytes).slots (k % stages) = st.slots (k % stages))) ∧
    (∀ st : HopperRing2WG stages, ∀ slot : Nat, ∀ evGen : Nat, ∀ bytes : Nat,
      HopperRing2WGInv stages st →
      (st.slots slot).active = true →
      evGen = (st.slots slot).gen →
      bytes ≤ (st.slots slot).txPending →
      HopperRing2WGInv stages (ring2wgTmaComplete st slot evGen bytes) ∧
      ((ring2wgTmaComplete st slot evGen bytes).slots slot).txPending + bytes =
        (st.slots slot).txPending) ∧
    (∀ st : HopperRing2WG stages, ∀ slot : Nat, ∀ evGen : Nat,
      HopperRing2WGInv stages st →
      HopperRing2WGInv stages (ring2wgWgmmaWaitWG0 st slot evGen) ∧
      HopperRing2WGInv stages (ring2wgWgmmaWaitWG1 st slot evGen) ∧
      HopperRing2WGInv stages (ring2wgArriveWG0 st slot evGen) ∧
      HopperRing2WGInv stages (ring2wgArriveWG1 st slot evGen)) ∧
    (∀ st : HopperRing2WG stages,
      HopperRing2WGInv stages st →
      canRelease2WG st →
      HopperRing2WGInv stages (ring2wgRelease st) ∧
      (∀ k : Nat, st.consStep + 1 ≤ k → k < st.prodStep →
        (ring2wgRelease st).slots (k % stages) = st.slots (k % stages))) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro st txBytes hinv hfree
    rcases hinv with ⟨hS, hle, hspan, hact, hinact⟩
    constructor
    · unfold HopperRing2WGInv ring2wgIssue
      dsimp only
      refine ⟨hS, by omega, by omega, ?_, ?_⟩
      · intro k hk1 hk2
        by_cases hlast : k = st.prodStep
        · subst hlast
          simp only [updateSlot, ↓reduceIte]
          exact ⟨trivial, trivial⟩
        · have hne : k % stages ≠ st.prodStep % stages :=
            active_steps_distinct_slots stages k st.prodStep hS (by omega) (by omega)
          simp only [updateSlot, hne, ↓reduceIte]
          exact hact k hk1 (by omega)
      · intro s hnotact
        have hne : s ≠ st.prodStep % stages :=
          fun heq => hnotact st.prodStep (by omega) (by omega) heq.symm
        have hprev : ∀ k, st.consStep ≤ k → k < st.prodStep → k % stages ≠ s :=
          fun k hk1 hk2 => hnotact k hk1 (by omega)
        simp only [updateSlot, hne, ↓reduceIte]
        exact hinact s hprev
    · intro k hk1 hk2
      have hne : k % stages ≠ st.prodStep % stages :=
        active_steps_distinct_slots stages k st.prodStep hS hk2 (by omega)
      simp only [ring2wgIssue, updateSlot, hne, ↓reduceIte]
  · intro st slot evGen bytes hinv ha hg hle_tx
    rcases hinv with ⟨hS, hle, hspan, hact, hinact⟩
    have hcond : (st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧
        bytes ≤ (st.slots slot).txPending := ⟨ha, hg, hle_tx⟩
    constructor
    · unfold HopperRing2WGInv ring2wgTmaComplete
      simp only [hcond, and_self, ↓reduceIte]
      refine ⟨hS, hle, hspan, ?_, ?_⟩
      · intro k hk1 hk2
        have hak := hact k hk1 hk2
        by_cases hEq : k % stages = slot
        · rw [hEq]; simp only [updateSlot, ↓reduceIte]; exact ⟨trivial, by rw [← hEq]; exact hak.2⟩
        · simp only [updateSlot, hEq, ↓reduceIte]; exact hak
      · intro s hnotact
        have hs := hinact s hnotact
        have hne : s ≠ slot := by
          intro hEq; rw [hEq, ha] at hs; exact Bool.noConfusion hs.1
        simp only [updateSlot, hne, ↓reduceIte]
        exact hs
    · unfold ring2wgTmaComplete
      simp only [hcond, and_self, ↓reduceIte, updateSlot]
      omega
  · intro st slot evGen hinv
    rcases hinv with ⟨hS, hle, hspan, hact, hinact⟩
    refine ⟨?_, ?_, ?_, ?_⟩
    · unfold ring2wgWgmmaWaitWG0
      dsimp only
      split
      · rename_i hc
        refine ⟨hS, hle, hspan, ?_, ?_⟩
        · intro k hk1 hk2
          have hak := hact k hk1 hk2
          by_cases hEq : k % stages = slot
          · rw [hEq]; simp only [updateSlot, ↓reduceIte]; exact ⟨trivial, by rw [← hEq]; exact hak.2⟩
          · simp only [updateSlot, hEq, ↓reduceIte]; exact hak
        · intro s hnotact
          have hs := hinact s hnotact
          have hne : s ≠ slot := by intro hEq; rw [hEq, hc.1] at hs; exact Bool.noConfusion hs.1
          simp only [updateSlot, hne, ↓reduceIte]; exact hs
      · exact ⟨hS, hle, hspan, hact, hinact⟩
    · unfold ring2wgWgmmaWaitWG1
      dsimp only
      split
      · rename_i hc
        refine ⟨hS, hle, hspan, ?_, ?_⟩
        · intro k hk1 hk2
          have hak := hact k hk1 hk2
          by_cases hEq : k % stages = slot
          · rw [hEq]; simp only [updateSlot, ↓reduceIte]; exact ⟨trivial, by rw [← hEq]; exact hak.2⟩
          · simp only [updateSlot, hEq, ↓reduceIte]; exact hak
        · intro s hnotact
          have hs := hinact s hnotact
          have hne : s ≠ slot := by intro hEq; rw [hEq, hc.1] at hs; exact Bool.noConfusion hs.1
          simp only [updateSlot, hne, ↓reduceIte]; exact hs
      · exact ⟨hS, hle, hspan, hact, hinact⟩
    · unfold ring2wgArriveWG0
      dsimp only
      split
      · rename_i hc
        refine ⟨hS, hle, hspan, ?_, ?_⟩
        · intro k hk1 hk2
          have hak := hact k hk1 hk2
          by_cases hEq : k % stages = slot
          · rw [hEq]; simp only [updateSlot, ↓reduceIte]; exact ⟨trivial, by rw [← hEq]; exact hak.2⟩
          · simp only [updateSlot, hEq, ↓reduceIte]; exact hak
        · intro s hnotact
          have hs := hinact s hnotact
          have hne : s ≠ slot := by intro hEq; rw [hEq, hc.1] at hs; exact Bool.noConfusion hs.1
          simp only [updateSlot, hne, ↓reduceIte]; exact hs
      · exact ⟨hS, hle, hspan, hact, hinact⟩
    · unfold ring2wgArriveWG1
      dsimp only
      split
      · rename_i hc
        refine ⟨hS, hle, hspan, ?_, ?_⟩
        · intro k hk1 hk2
          have hak := hact k hk1 hk2
          by_cases hEq : k % stages = slot
          · rw [hEq]; simp only [updateSlot, ↓reduceIte]; exact ⟨trivial, by rw [← hEq]; exact hak.2⟩
          · simp only [updateSlot, hEq, ↓reduceIte]; exact hak
        · intro s hnotact
          have hs := hinact s hnotact
          have hne : s ≠ slot := by intro hEq; rw [hEq, hc.1] at hs; exact Bool.noConfusion hs.1
          simp only [updateSlot, hne, ↓reduceIte]; exact hs
      · exact ⟨hS, hle, hspan, hact, hinact⟩
  · intro st hinv hrel
    rcases hinv with ⟨hS, hle, hspan, hact, hinact⟩
    rcases hrel with ⟨hlt, _, _, _, _, _, _, _⟩
    constructor
    · unfold HopperRing2WGInv ring2wgRelease
      dsimp only
      refine ⟨hS, by omega, by omega, ?_, ?_⟩
      · intro k hk1 hk2
        have hne : k % stages ≠ st.consStep % stages :=
          Ne.symm (active_steps_distinct_slots stages st.consStep k hS (by omega) (by omega))
        simp only [updateSlot, hne, ↓reduceIte]
        exact hact k (by omega) hk2
      · intro s hnotact
        by_cases hhead : s = st.consStep % stages
        · subst hhead
          simp only [updateSlot, ↓reduceIte]
          exact ⟨trivial, trivial, trivial, trivial, trivial, trivial⟩
        · simp only [updateSlot, hhead, ↓reduceIte]
          apply hinact s
          intro k hk1 hk2
          by_cases hk0 : k = st.consStep
          · subst hk0; exact Ne.symm hhead
          · exact hnotact k (by omega) hk2
    · intro k hk1 hk2
      have hne : k % stages ≠ st.consStep % stages :=
        Ne.symm (active_steps_distinct_slots stages st.consStep k hS (by omega) (by omega))
      simp only [ring2wgRelease, updateSlot, hne, ↓reduceIte]

/-- Inactive-slot rejection: any TMA completion, WGMMA wait, or WG0/WG1 arrival
    targeting an inactive (empty/retired) slot is strictly a no-op. -/
theorem hopper_ring_inactive_slot_rejected (stages : Nat) (st : HopperRing2WG stages)
    (slot evGen bytes : Nat) (hinact : (st.slots slot).active = false) :
    ring2wgTmaComplete st slot evGen bytes = st ∧
    ring2wgWgmmaWaitWG0 st slot evGen = st ∧
    ring2wgWgmmaWaitWG1 st slot evGen = st ∧
    ring2wgArriveWG0 st slot evGen = st ∧
    ring2wgArriveWG1 st slot evGen = st := by
  have hna : (st.slots slot).active ≠ true := by rw [hinact]; decide
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold ring2wgTmaComplete; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ bytes ≤ (st.slots slot).txPending) from fun h => hna h.1, ↓reduceIte]
  · unfold ring2wgWgmmaWaitWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0) from fun h => hna h.1, ↓reduceIte]
  · unfold ring2wgWgmmaWaitWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0) from fun h => hna h.1, ↓reduceIte]
  · unfold ring2wgArriveWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg0WgmmaDone = true) from fun h => hna h.1, ↓reduceIte]
  · unfold ring2wgArriveWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg1WgmmaDone = true) from fun h => hna h.1, ↓reduceIte]

/-- Stale-generation rejection: ANY earlier generation tag `evGen != cur.gen`
    (including tags from 2+ prior reuses where 1-bit parity would have wrapped)
    is strictly rejected as a no-op across TMA completion, WGMMA wait, and WG arrivals. -/
theorem hopper_ring_stale_generation_rejected (stages : Nat) (st : HopperRing2WG stages)
    (slot evGen bytes : Nat) (hstale : evGen ≠ (st.slots slot).gen) :
    ring2wgTmaComplete st slot evGen bytes = st ∧
    ring2wgWgmmaWaitWG0 st slot evGen = st ∧
    ring2wgWgmmaWaitWG1 st slot evGen = st ∧
    ring2wgArriveWG0 st slot evGen = st ∧
    ring2wgArriveWG1 st slot evGen = st := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold ring2wgTmaComplete; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ bytes ≤ (st.slots slot).txPending) from fun h => hstale h.2.1, ↓reduceIte]
  · unfold ring2wgWgmmaWaitWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0) from fun h => hstale h.2.1, ↓reduceIte]
  · unfold ring2wgWgmmaWaitWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0) from fun h => hstale h.2.1, ↓reduceIte]
  · unfold ring2wgArriveWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg0WgmmaDone = true) from fun h => hstale h.2.1, ↓reduceIte]
  · unfold ring2wgArriveWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg1WgmmaDone = true) from fun h => hstale h.2.1, ↓reduceIte]

/-- Premature TMA-in-flight rejection: while `txPending > 0`, neither WG0 nor WG1
    can complete WGMMA wait or arrive on `empty_bar`, and head retirement is blocked. -/
theorem hopper_ring_premature_wg_arrival_rejected (stages : Nat) (st : HopperRing2WG stages)
    (slot evGen : Nat) (hpos : 0 < (st.slots slot).txPending) :
    ring2wgWgmmaWaitWG0 st slot evGen = st ∧
    ring2wgWgmmaWaitWG1 st slot evGen = st ∧
    ring2wgArriveWG0 st slot evGen = st ∧
    ring2wgArriveWG1 st slot evGen = st ∧
    (slot = st.consStep % stages → ¬ canRelease2WG st) := by
  have hnz : (st.slots slot).txPending ≠ 0 := by omega
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · unfold ring2wgWgmmaWaitWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0) from fun h => hnz h.2.2, ↓reduceIte]
  · unfold ring2wgWgmmaWaitWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0) from fun h => hnz h.2.2, ↓reduceIte]
  · unfold ring2wgArriveWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg0WgmmaDone = true) from fun h => hnz h.2.2.1, ↓reduceIte]
  · unfold ring2wgArriveWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg1WgmmaDone = true) from fun h => hnz h.2.2.1, ↓reduceIte]
  · intro hslot hrel
    rcases hrel with ⟨_, _, _, htx0, _, _, _, _⟩
    rw [← hslot] at htx0
    exact hnz htx0

/-- Unwaited-WGMMA rejection: while `wg0WgmmaDone = false` (or `wg1WgmmaDone = false`),
    the corresponding consumer arrival is strictly a no-op and head retirement is blocked. -/
theorem hopper_ring_unwaited_wgmma_arrival_rejected (stages : Nat) (st : HopperRing2WG stages)
    (slot evGen : Nat) :
    ((st.slots slot).wg0WgmmaDone = false →
      ring2wgArriveWG0 st slot evGen = st ∧
      (slot = st.consStep % stages → ¬ canRelease2WG st)) ∧
    ((st.slots slot).wg1WgmmaDone = false →
      ring2wgArriveWG1 st slot evGen = st ∧
      (slot = st.consStep % stages → ¬ canRelease2WG st)) := by
  constructor
  · intro h0
    have hne : (st.slots slot).wg0WgmmaDone ≠ true := by rw [h0]; decide
    refine ⟨?_, ?_⟩
    · unfold ring2wgArriveWG0; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg0WgmmaDone = true) from fun h => hne h.2.2.2, ↓reduceIte]
    · intro hslot hrel; rcases hrel with ⟨_, _, _, _, hw0, _, _, _⟩; rw [← hslot] at hw0; exact hne hw0
  · intro h1
    have hne : (st.slots slot).wg1WgmmaDone ≠ true := by rw [h1]; decide
    refine ⟨?_, ?_⟩
    · unfold ring2wgArriveWG1; simp only [show ¬((st.slots slot).active = true ∧ evGen = (st.slots slot).gen ∧ (st.slots slot).txPending = 0 ∧ (st.slots slot).wg1WgmmaDone = true) from fun h => hne h.2.2.2, ↓reduceIte]
    · intro hslot hrel; rcases hrel with ⟨_, _, _, _, _, hw1, _, _⟩; rw [← hslot] at hw1; exact hne hw1

/-- Direct witness refuting the pooled-counter flaw: when the head stage (slot 0,
    gen 0) has `txPending = 0`, completed WGMMA waits, and both WGs arrived,
    `canRelease2WG` holds even while stage 1 (gen 1) still has `40960` bytes in flight. -/
theorem hopper_ring_head_retires_with_later_stage_inflight :
    let slots : Nat → StageSlot := fun s =>
      if s = 0 then ⟨true, 0, 0, true, true, true, true⟩
      else if s = 1 then ⟨true, 1, 40960, false, false, false, false⟩
      else ⟨false, 0, 0, false, false, false, false⟩
    let st : HopperRing2WG 4 := ⟨2, 0, slots⟩
    HopperRing2WGInv 4 st ∧ canRelease2WG st := by
  dsimp only [HopperRing2WGInv, canRelease2WG]
  refine ⟨⟨by omega, by omega, by omega, ?_, ?_⟩,
          ⟨by omega, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩⟩
  · intro k hk1 hk2
    have hcases : k = 0 ∨ k = 1 := by omega
    rcases hcases with rfl | rfl <;> simp
  · intro s hnotact
    have h0 : s ≠ 0 := Ne.symm (hnotact 0 (by omega) (by omega))
    have h1 : s ≠ 1 := Ne.symm (hnotact 1 (by omega) (by omega))
    simp only [h0, h1, ↓reduceIte]
    exact ⟨trivial, trivial, trivial, trivial, trivial, trivial⟩

end AlienMoE.Tile
