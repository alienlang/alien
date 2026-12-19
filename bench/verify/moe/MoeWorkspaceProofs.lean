/- Formal verification of AlienMoE fixed-width UInt32/UInt64 workspace arena
   layout, 256B alignment, zero-overflow bounds, strict main-vs-shared stream
   buffer disjointness, unpadded Split-K scratch bounds, and Hopper sm_90a
   2D/3D TMA descriptor legality
   (`ext/ml/moe/amoe_plan.cuh`, `ext/ml/moe/amoe_sm90_tma.cuh`,
    `ext/ml/moe/amoe_engine.cu`).

   Pure Lean 4.36.0 `Init` only (zero external imports, complete kernel-checked proofs).

   What is proved:
   1. 256B alignment (`alignUp256Nat`, `alignUp256U64`, bitwise mask equivalence):
      - `alignUp256_props` and `alignUp256_u64_no_wrap`.
   2. Signed `int32_t` padded row bound:
      - `paddedMax_lt_2pow31` (exact `UInt32` and `Nat` proof that
        `Bmax * K + E * (TM - 1) < 2^31` under Section 2 bounds).
   3. Overflow-free `UInt64` sequential workspace ledger:
      - `workspace_no_wrap` (every buffer size and sequential `alignUp256`
        accumulation across all main-stream tensor, metadata/scale, and
        shared-stream buffers never wraps `UInt64`).
   4. Sub-buffer alignment, pairwise disjointness, and stream isolation:
      - `subbuffer_aligned_and_disjoint` (all slices `>= 256B`-aligned, inside
        `[base, totalEnd)`, strictly pairwise disjoint, and
        `main_stream_region intersect shared_stream_region = empty`).
   5. Unpadded decode Split-K scratch bounds:
      - `splitK_unpadded_in_bounds` (both Gate+Up `2*I` and Down `D` FP32
        partials indexed by unpadded `offsets[e] + r < B * K` stay strictly
        in-bounds of `split_k_scratch`).
   6. Hopper `sm_90a` TMA descriptor legality:
      - `tma_desc_legal_sound` (all 6 3D weight descriptors and all 4 paired
        2D activation descriptors satisfy Hopper alignment, stride, box, and
        `SWIZZLE_128B` legality rules).
-/

namespace AlienMoE.Workspace

/-! ## 1. 256-byte alignment (`Nat` and fixed-width `UInt64`) -/

/-- Mathematical 256-byte round-up `(x + 255) / 256 * 256`. -/
def alignUp256Nat (x : Nat) : Nat := ((x + 255) / 256) * 256

/-- Fixed-width `UInt64` 256-byte round-up matching C `(x + 255ULL) & ~255ULL`. -/
def alignUp256U64 (x : UInt64) : UInt64 := (x + 255) &&& ~~~(255 : UInt64)

theorem alignUp256_props (x : Nat) :
    x ≤ alignUp256Nat x ∧
    alignUp256Nat x % 256 = 0 ∧
    alignUp256Nat x < x + 256 ∧
    alignUp256Nat (alignUp256Nat x) = alignUp256Nat x := by
  unfold alignUp256Nat
  have hmod : ((x + 255) / 256 * 256) % 256 = 0 := Nat.mul_mod_left _ _
  have hdiv : ((x + 255) / 256) * 256 + (x + 255) % 256 = x + 255 := by
    rw [Nat.mul_comm]; exact Nat.div_add_mod (x + 255) 256
  have hrem : (x + 255) % 256 < 256 := Nat.mod_lt (x + 255) (by omega)
  refine ⟨by omega, hmod, by omega, ?_⟩
  rw [Nat.mul_comm ((x + 255) / 256) 256, Nat.mul_add_div (by omega : 0 < 256),
      Nat.div_eq_of_lt (by omega : 255 < 256), Nat.add_zero, Nat.mul_comm]

/-- Bitwise `& (2^64 - 256)` on a 64-bit value rounds down to a multiple of 256. -/
theorem mask256_eq_round_down (n : Nat) (hn : n < 2 ^ 64) :
    n &&& (2 ^ 64 - 256) = (n / 256) * 256 := by
  apply Nat.eq_of_testBit_eq
  intro i
  rw [Nat.testBit_and]
  have hmSplit : 2 ^ 64 - 256 = 2 ^ 8 * (2 ^ 56 - 1) := by
    rw [Nat.mul_sub_left_distrib, ← Nat.pow_add, Nat.mul_one]
  by_cases hi : i < 8
  · have hm : (2 ^ 64 - 256).testBit i = false := by
      rw [hmSplit, Nat.testBit_two_pow_mul]; simp; omega
    have hr : (n / 256 * 256).testBit i = false := by
      rw [show n / 256 * 256 = 2 ^ 8 * (n / 2 ^ 8) by rw [Nat.mul_comm], Nat.testBit_two_pow_mul]
      simp; omega
    rw [hm, hr]; simp
  · by_cases hi2 : i < 64
    · have hm : (2 ^ 64 - 256).testBit i = true := by
        rw [hmSplit, Nat.testBit_two_pow_mul]
        simp only [Bool.and_eq_true, decide_eq_true_eq]
        refine ⟨by omega, ?_⟩
        rw [Nat.testBit_two_pow_sub_one]; simp; omega
      have hr : (n / 256 * 256).testBit i = n.testBit i := by
        rw [show n / 256 * 256 = 2 ^ 8 * (n / 2 ^ 8) by rw [Nat.mul_comm],
            Nat.testBit_two_pow_mul, Nat.testBit_div_two_pow]
        simp only [show 8 ≤ i by omega, decide_true, Bool.true_and]
        congr 1; omega
      rw [hm, hr]; simp
    · have hle : 2 ^ 64 ≤ 2 ^ i := Nat.pow_le_pow_right (by omega) (by omega)
      have hn' : n.testBit i = false := Nat.testBit_lt_two_pow (by omega)
      have hr : (n / 256 * 256).testBit i = false := by
        apply Nat.testBit_lt_two_pow
        have : n / 256 * 256 ≤ n := Nat.div_mul_le_self n 256
        omega
      rw [hn', hr]; simp

/-- Fixed-width `UInt64` `alignUp256U64` never wraps when `x + 255 < 2^64` and
    equals `alignUp256Nat x.toNat` identically. -/
theorem alignUp256_u64_no_wrap (x : UInt64) (hx : x.toNat + 255 < 2 ^ 64) :
    (alignUp256U64 x).toNat = alignUp256Nat x.toNat ∧
    x.toNat ≤ (alignUp256U64 x).toNat ∧
    (alignUp256U64 x).toNat % 256 = 0 ∧
    (alignUp256U64 x).toNat < x.toNat + 256 := by
  have heq : (alignUp256U64 x).toNat = alignUp256Nat x.toNat := by
    unfold alignUp256U64 alignUp256Nat
    rw [UInt64.toNat_and, UInt64.toNat_add]
    have h255 : (255 : UInt64).toNat = 255 := rfl
    have hnot : (~~~(255 : UInt64)).toNat = 2 ^ 64 - 256 := by
      have hbv : (~~~(255 : UInt64)).toNat = 2 ^ 64 - 1 - (255 : UInt64).toNat :=
        BitVec.toNat_not
      rw [hbv, h255]
    rw [h255, hnot, Nat.mod_eq_of_lt hx]
    exact mask256_eq_round_down (x.toNat + 255) hx
  have hp := alignUp256_props x.toNat
  rw [heq]
  exact ⟨rfl, hp.1, hp.2.1, hp.2.2.1⟩

/-! ## 2. Signed `int32_t` padded row bound (`paddedMax_lt_2pow31`) -/

/-- Exact `Nat` padded maximum row count `Bmax * K + E * (TM - 1)`. -/
def paddedMaxNat (Bmax K E TM : Nat) : Nat :=
  Bmax * K + E * (TM - 1)

/-- Fixed-width `UInt32` padded maximum row count. -/
def paddedMaxU32 (Bmax K E TM : UInt32) : UInt32 :=
  Bmax * K + E * (TM - 1)

/-- Under Section 2 hard bounds (`Bmax * K <= 1048576`, `E <= 512`, `1 <= TM <= 64`),
    `padded_max <= 1,080,832 < 2^31`, fitting strictly inside signed `int32_t`
    with zero `UInt32` wrap. -/
theorem paddedMax_lt_2pow31 (Bmax K E TM : Nat)
    (hMK : Bmax * K ≤ 1048576) (hE : E ≤ 512) (hTMLo : 1 ≤ TM) (hTMHi : TM ≤ 64)
    (hBmax : Bmax < 2 ^ 32) (hK : K < 2 ^ 32) :
    paddedMaxNat Bmax K E TM ≤ 1080832 ∧
    paddedMaxNat Bmax K E TM < 2 ^ 31 ∧
    (paddedMaxU32 (UInt32.ofNat Bmax) (UInt32.ofNat K) (UInt32.ofNat E) (UInt32.ofNat TM)).toNat =
      paddedMaxNat Bmax K E TM := by
  have hETM : E * (TM - 1) ≤ 512 * 63 := Nat.mul_le_mul hE (by omega)
  have hle : paddedMaxNat Bmax K E TM ≤ 1080832 := by
    unfold paddedMaxNat; omega
  have hlt : paddedMaxNat Bmax K E TM < 2 ^ 31 := by omega
  refine ⟨hle, hlt, ?_⟩
  unfold paddedMaxU32 paddedMaxNat
  rw [UInt32.toNat_add, UInt32.toNat_mul, UInt32.toNat_mul, UInt32.toNat_sub_of_le]
  · rw [UInt32.toNat_ofNat', UInt32.toNat_ofNat', UInt32.toNat_ofNat', UInt32.toNat_ofNat']
    have h1 : (1 : UInt32).toNat = 1 := rfl
    rw [h1, Nat.mod_eq_of_lt hBmax, Nat.mod_eq_of_lt hK,
        Nat.mod_eq_of_lt (by omega : E < 2 ^ 32),
        Nat.mod_eq_of_lt (by omega : TM < 2 ^ 32),
        Nat.mod_eq_of_lt (by omega : Bmax * K < 2 ^ 32),
        Nat.mod_eq_of_lt (by omega : E * (TM - 1) < 2 ^ 32),
        Nat.mod_eq_of_lt (by omega : Bmax * K + E * (TM - 1) < 2 ^ 32)]
  · change (1 : UInt32).toNat ≤ (UInt32.ofNat TM).toNat
    rw [UInt32.toNat_ofNat', Nat.mod_eq_of_lt (by omega : TM < 2 ^ 32)]
    exact hTMLo

/-- Corollary for `Bmax <= 16384, K <= 16, E <= 512, 1 <= TM <= 64`. -/
theorem paddedMax_lt_2pow31_16k (Bmax K E TM : Nat)
    (hB : Bmax ≤ 16384) (hK : K ≤ 16) (hE : E ≤ 512) (hTMLo : 1 ≤ TM) (hTMHi : TM ≤ 64) :
    paddedMaxNat Bmax K E TM < 2 ^ 31 := by
  have hMK : Bmax * K ≤ 1048576 := by
    have : Bmax * K ≤ 16384 * 16 := Nat.mul_le_mul hB hK
    omega
  exact (paddedMax_lt_2pow31 Bmax K E TM hMK hE hTMLo hTMHi (by omega) (by omega)).2.1

/-! ## 3. Sequential `alignUp256` bump allocator: alignment, disjointness & stream isolation -/

/-- One placed sub-buffer slice inside the arena. -/
structure Slice where
  off : Nat
  rawSz : Nat
  alignedSz : Nat
  deriving DecidableEq

/-- Two byte ranges `[o1, o1 + s1)` and `[o2, o2 + s2)` are disjoint. -/
def slicesDisjoint (a b : Slice) : Prop :=
  a.off + a.alignedSz ≤ b.off ∨ b.off + b.alignedSz ≤ a.off

/-- Sequential `alignUp256` bump planner over a list of raw buffer sizes. -/
def bumpPlan : Nat → List Nat → List Slice × Nat
  | cur, [] => ([], cur)
  | cur, sz :: rest =>
    let asz := alignUp256Nat sz
    let (tail, endOff) := bumpPlan (cur + asz) rest
    (⟨cur, sz, asz⟩ :: tail, endOff)

/-- Pairwise disjointness and bounds invariant for `bumpPlan`. -/
theorem bumpPlan_spec :
    ∀ (sizes : List Nat) (base : Nat),
      base % 256 = 0 →
      let (slices, endOff) := bumpPlan base sizes
      base ≤ endOff ∧
      endOff % 256 = 0 ∧
      slices.length = sizes.length ∧
      (∀ s ∈ slices,
        s.off % 256 = 0 ∧
        s.alignedSz % 256 = 0 ∧
        s.rawSz ≤ s.alignedSz ∧
        base ≤ s.off ∧
        s.off + s.alignedSz ≤ endOff) ∧
      slices.Pairwise (fun a b => a.off + a.alignedSz ≤ b.off) := by
  intro sizes
  induction sizes with
  | nil =>
    intro base hbase
    simp [bumpPlan, hbase]
  | cons sz rest ih =>
    intro base hbase
    have hp := alignUp256_props sz
    have hnextMod : (base + alignUp256Nat sz) % 256 = 0 := by omega
    have hr := ih (base + alignUp256Nat sz) hnextMod
    simp only [bumpPlan]
    obtain ⟨hEndGe, hEndMod, hLen, hMem, hPw⟩ := hr
    refine ⟨by omega, hEndMod, by simp [hLen], ?_, ?_⟩
    · intro s hs
      rcases List.mem_cons.mp hs with rfl | htail
      · exact ⟨hbase, hp.2.1, hp.1, Nat.le_refl _, by omega⟩
      · obtain ⟨ho, ha, hraw, hge, hle⟩ := hMem s htail
        exact ⟨ho, ha, hraw, by omega, hle⟩
    · refine List.Pairwise.cons ?_ hPw
      intro b hb
      exact (hMem b hb).2.2.2.1

/-- `bumpPlan` over `mainSizes ++ sharedSizes` equals sequential planning of
    `mainSizes` followed by `sharedSizes` starting at `mainEnd`. -/
theorem bumpPlan_append (mainSizes sharedSizes : List Nat) :
    ∀ (base : Nat),
      let (mainSlices, mainEnd) := bumpPlan base mainSizes
      let (sharedSlices, totalEnd) := bumpPlan mainEnd sharedSizes
      bumpPlan base (mainSizes ++ sharedSizes) = (mainSlices ++ sharedSlices, totalEnd) := by
  induction mainSizes with
  | nil =>
    intro base
    simp [bumpPlan]
  | cons sz rest ih =>
    intro base
    simp only [List.cons_append, bumpPlan]
    rw [ih (base + alignUp256Nat sz)]

theorem pairwise_distinct_disjoint :
    ∀ (l : List Slice),
      l.Pairwise (fun a b => a.off + a.alignedSz ≤ b.off) →
      ∀ (i j : Nat) (hi : i < l.length) (hj : j < l.length),
        i ≠ j → slicesDisjoint l[i] l[j] := by
  intro l
  induction l with
  | nil => intro _ i _ hi; simp at hi
  | cons x xs ih =>
    intro hpw i j hi hj hne
    obtain ⟨hx, hxs⟩ := List.pairwise_cons.mp hpw
    cases i with
    | zero =>
      cases j with
      | zero => exact absurd rfl hne
      | succ j' =>
        have hj' : j' < xs.length := by simp at hj; omega
        left
        exact hx xs[j'] (List.getElem_mem hj')
    | succ i' =>
      cases j with
      | zero =>
        have hi' : i' < xs.length := by simp at hi; omega
        right
        exact hx xs[i'] (List.getElem_mem hi')
      | succ j' =>
        exact ih hxs i' j' (by simp at hi; omega) (by simp at hj; omega) (by omega)

/-- Sub-buffer alignment, containment, pairwise disjointness, and strict
    main-stream vs shared-stream region disjointness given any `>= 256B`-aligned base. -/
theorem subbuffer_aligned_and_disjoint (base : Nat) (hbase : base % 256 = 0)
    (mainSizes sharedSizes : List Nat) :
    let (mainSlices, mainEnd) := bumpPlan base mainSizes
    let (sharedSlices, totalEnd) := bumpPlan mainEnd sharedSizes
    let (allSlices, allEnd) := bumpPlan base (mainSizes ++ sharedSizes)
    allEnd = totalEnd ∧
    base ≤ mainEnd ∧ mainEnd ≤ totalEnd ∧
    (∀ s ∈ allSlices,
      s.off % 256 = 0 ∧ s.alignedSz % 256 = 0 ∧ s.rawSz ≤ s.alignedSz ∧
      base ≤ s.off ∧ s.off + s.alignedSz ≤ totalEnd) ∧
    (∀ (i j : Nat) (hi : i < allSlices.length) (hj : j < allSlices.length),
      i ≠ j → slicesDisjoint allSlices[i] allSlices[j]) ∧
    (∀ sm ∈ mainSlices, ∀ ss ∈ sharedSlices,
      sm.off + sm.alignedSz ≤ mainEnd ∧ mainEnd ≤ ss.off ∧ slicesDisjoint sm ss) := by
  have hm := bumpPlan_spec mainSizes base hbase
  have hmainMod : (bumpPlan base mainSizes).2 % 256 = 0 := hm.2.1
  have hs := bumpPlan_spec sharedSizes (bumpPlan base mainSizes).2 hmainMod
  have happ := bumpPlan_append mainSizes sharedSizes base
  have hall := bumpPlan_spec (mainSizes ++ sharedSizes) base hbase
  have hEndEq : (bumpPlan base (mainSizes ++ sharedSizes)).2 =
      (bumpPlan (bumpPlan base mainSizes).2 sharedSizes).2 := by
    rw [happ]
  refine ⟨hEndEq, hm.1, hs.1, ?_, ?_, ?_⟩
  · intro s hmem
    have h := hall.2.2.2.1 s hmem
    rw [hEndEq] at h
    exact h
  · intro i j hi hj hne
    exact pairwise_distinct_disjoint _ hall.2.2.2.2 i j hi hj hne
  · intro sm hsm ss hss
    have hm' := hm.2.2.2.1 sm hsm
    have hs' := hs.2.2.2.1 ss hss
    exact ⟨hm'.2.2.2.2, hs'.2.2.2.1, Or.inl (by omega)⟩

/-! ## 4. Complete Section 2 workspace ledger & `UInt64` zero-wrap proof -/

/-- Engine geometry parameters subject to Section 2 hard bounds. -/
structure MoeGeom where
  Bmax : Nat
  E : Nat
  K : Nat
  D : Nat
  I : Nat
  IShared : Nat

/-- Section 2 hard bounds on engine geometry (strictly subsuming
    `Bmax <= 16384, E <= 512, D <= 16384, I <= 16384`). -/
def MoeGeom.Valid (g : MoeGeom) : Prop :=
  1 ≤ g.Bmax ∧ g.Bmax ≤ 65536 ∧
  1 ≤ g.K ∧ g.K ≤ 16 ∧
  g.K ≤ g.E ∧ g.E ≤ 512 ∧
  g.Bmax * g.K ≤ 1048576 ∧
  128 ≤ g.D ∧ g.D ≤ 65536 ∧ g.D % 128 = 0 ∧
  g.I ≤ 65536 ∧ g.I % 128 = 0 ∧
  g.IShared ≤ 65536 ∧ g.IShared % 128 = 0

/-- Ceiling division `ceil(a / b)` for `b > 0`. -/
def ceilDiv (a b : Nat) : Nat := (a + b - 1) / b

/-- Upper-envelope list of all main-stream buffer sizes in Section 2
    (conservatively including BF16 + FP8 + W8A8 block-128 scale buffers
     simultaneously so any concrete dtype mode is `<=` this total). -/
def mainStreamBufferSizes (g : MoeGeom) : List Nat :=
  let M := g.Bmax * g.K
  let Mdec := min g.Bmax 32 * g.K
  let P := M + g.E * 63
  let CT := 512 / g.K
  let C := ceilDiv g.Bmax CT
  let Cblk := ceilDiv C 64
  [ P * g.D * 2,                               -- X_perm (BF16 max width)
    min g.Bmax 32 * g.D,                       -- X_fp8_tok
    P * g.I * 2,                               -- inter (BF16)
    P * g.I,                                   -- inter_fp8
    M * g.D * 2,                               -- Y_perm
    16 * Mdec * max (2 * g.I) g.D * 4,         -- split_k_scratch
    M * 4,                                     -- topk_idx
    M * 4,                                     -- topk_w
    C * g.E * 2,                               -- chunk_hist
    C * g.E * 4,                               -- chunk_base
    Cblk * g.E * 4,                            -- scan_block_sums
    C * 4,                                     -- chunk_fault_arr
    g.E * 4,                                   -- counts
    (g.E + 1) * 4,                             -- offsets
    (g.E + 1) * 4,                             -- padded_offsets
    (g.E + 1) * 4,                             -- tile_offsets
    (M / 16 + g.E) * 8,                        -- tile_map
    M * 4,                                     -- slot_map
    M * 4,                                     -- padded_slot_map
    P * 4,                                     -- inv_padded_tok
    M * 4,                                     -- slot_exp
    ceilDiv g.Bmax 32 * g.E * 8,               -- aux_part_p
    4,                                         -- fault_flag
    P * (g.D / 128) * 4,                       -- s_x (block-128 max)
    min g.Bmax 32 * (g.D / 128) * 4,           -- s_x_tok
    P * (g.I / 128) * 4 ]                      -- s_inter (block-128 max)

/-- Upper-envelope list of all shared-stream buffer sizes in Section 2. -/
def sharedStreamBufferSizes (g : MoeGeom) : List Nat :=
  [ g.Bmax * g.D * 2,                                         -- shared_out
    g.Bmax * g.IShared * 2,                                   -- shared_inter
    g.Bmax * g.IShared,                                       -- shared_inter_fp8
    g.Bmax * g.D,                                             -- shared_x_fp8
    g.Bmax * (g.D / 128) * 4,                                 -- shared_s_x
    g.Bmax * (g.IShared / 128) * 4 ]                          -- shared_s_inter

/-- Sequential `UInt64` workspace accumulator matching `amoe_plan_workspace`. -/
def planTotalU64 : UInt64 → List Nat → UInt64
  | acc, [] => acc
  | acc, sz :: rest => planTotalU64 (acc + alignUp256U64 (UInt64.ofNat sz)) rest

/-- Sequential `Nat` workspace accumulator. -/
def planTotalNat : Nat → List Nat → Nat
  | acc, [] => acc
  | acc, sz :: rest => planTotalNat (acc + alignUp256Nat sz) rest

theorem planTotalNat_eq_bumpPlan :
    ∀ (sizes : List Nat) (cur : Nat),
      planTotalNat cur sizes = (bumpPlan cur sizes).2 := by
  intro sizes
  induction sizes with
  | nil => intro cur; rfl
  | cons sz rest ih =>
    intro cur
    simp only [planTotalNat, bumpPlan]
    exact ih (cur + alignUp256Nat sz)

/-- If every raw size fits with room for `alignUp256` and the `Nat` total stays
    strictly below `2^64`, the fixed-width `UInt64` planner never wraps and
    matches `planTotalNat` bit-for-bit. -/
theorem planTotalU64_no_wrap :
    ∀ (sizes : List Nat) (acc : UInt64),
      planTotalNat acc.toNat sizes < 2 ^ 64 →
      (∀ sz ∈ sizes, sz + 255 < 2 ^ 64) →
      (planTotalU64 acc sizes).toNat = planTotalNat acc.toNat sizes := by
  intro sizes
  induction sizes with
  | nil => intro acc _ _; rfl
  | cons sz rest ih =>
    intro acc htot hmem
    have hsz : sz + 255 < 2 ^ 64 := hmem sz List.mem_cons_self
    have hszLt : sz < 2 ^ 64 := by omega
    have huSz : (UInt64.ofNat sz).toNat = sz := by
      rw [UInt64.toNat_ofNat', Nat.mod_eq_of_lt hszLt]
    have hAl := alignUp256_u64_no_wrap (UInt64.ofNat sz) (by rw [huSz]; exact hsz)
    rw [huSz] at hAl
    have hmono : ∀ (l : List Nat) (a : Nat), a ≤ planTotalNat a l := by
      intro l
      induction l with
      | nil => intro a; exact Nat.le_refl _
      | cons x xs ihx =>
        intro a
        simp only [planTotalNat]
        have := ihx (a + alignUp256Nat x)
        omega
    have hstepLt : acc.toNat + alignUp256Nat sz < 2 ^ 64 := by
      simp only [planTotalNat] at htot
      have := hmono rest (acc.toNat + alignUp256Nat sz)
      omega
    have hadd : (acc + alignUp256U64 (UInt64.ofNat sz)).toNat = acc.toNat + alignUp256Nat sz := by
      rw [UInt64.toNat_add, hAl.1, Nat.mod_eq_of_lt hstepLt]
    simp only [planTotalU64, planTotalNat] at htot ⊢
    rw [ih (acc + alignUp256U64 (UInt64.ofNat sz)) (by rw [hadd]; exact htot)
        (fun x hx => hmem x (List.mem_cons_of_mem _ hx)), hadd]

theorem sum_align256_bound :
    ∀ (sizes : List Nat) (acc B : Nat),
      (∀ sz ∈ sizes, sz ≤ B) →
      planTotalNat acc sizes ≤ acc + sizes.length * (B + 256) := by
  intro sizes
  induction sizes with
  | nil => intro acc B _; simp [planTotalNat]
  | cons sz rest ih =>
    intro acc B hB
    have hsz : sz ≤ B := hB sz List.mem_cons_self
    have hal := (alignUp256_props sz).2.2.1
    have hr := ih (acc + alignUp256Nat sz) B (fun x hx => hB x (List.mem_cons_of_mem _ hx))
    simp only [planTotalNat, List.length_cons]
    have hmul : (rest.length + 1) * (B + 256) = rest.length * (B + 256) + (B + 256) := by
      rw [Nat.add_mul, Nat.one_mul]
    omega

/-- Fixed-width `UInt64` workspace zero-wrap theorem across all legal Section 2
    geometries (`Bmax <= 65536, Bmax*K <= 1048576, E <= 512, D,I,I_shared <= 65536`):
    every sub-buffer is `<= 2^40` bytes, the complete workspace total (main +
    shared stream regions) is `< 2^46 < 2^64`, and the `UInt64` sequential
    planner agrees identically with `Nat` arithmetic with zero wrap. -/
theorem workspace_no_wrap (g : MoeGeom) (hg : g.Valid) :
    let allSizes := mainStreamBufferSizes g ++ sharedStreamBufferSizes g
    planTotalNat 0 allSizes < 2 ^ 46 ∧
    planTotalNat 0 allSizes < 2 ^ 64 ∧
    (planTotalU64 0 allSizes).toNat = planTotalNat 0 allSizes := by
  obtain ⟨hB1, hBHi, hK1, hKHi, _, hEHi, hMK, _, hDHi, _, hIHi, _, hISHi, _⟩ := hg
  have hP : g.Bmax * g.K + g.E * 63 ≤ 1080832 := by omega
  have hMdec : min g.Bmax 32 * g.K ≤ 512 := by
    have : min g.Bmax 32 ≤ 32 := Nat.min_le_right _ _
    have := Nat.mul_le_mul this hKHi
    omega
  have hCT : 32 ≤ 512 / g.K := by
    have : 32 * g.K ≤ 512 := by omega
    exact (Nat.le_div_iff_mul_le (by omega : 0 < g.K)).mpr this
  have hC : ceilDiv g.Bmax (512 / g.K) ≤ 65536 := by
    unfold ceilDiv
    have hpos : 0 < 512 / g.K := by omega
    have h1 : g.Bmax + 512 / g.K - 1 ≤ 65536 * (512 / g.K) + (512 / g.K - 1) := by
      have : g.Bmax ≤ 65536 * (512 / g.K) := by
        have : 65536 * 1 ≤ 65536 * (512 / g.K) := Nat.mul_le_mul_left 65536 (by omega)
        omega
      omega
    exact (Nat.div_le_iff_le_mul_add_pred hpos).mpr (by rw [Nat.mul_comm]; omega)
  have hCblk : ceilDiv (ceilDiv g.Bmax (512 / g.K)) 64 ≤ 65536 := by
    change (ceilDiv g.Bmax (512 / g.K) + 64 - 1) / 64 ≤ 65536
    omega
  have hMax2ID : max (2 * g.I) g.D ≤ 131072 := by omega
  have hBufBound : ∀ sz ∈ (mainStreamBufferSizes g ++ sharedStreamBufferSizes g),
      sz ≤ 2 ^ 40 := by
    intro sz hmem
    simp only [mainStreamBufferSizes, sharedStreamBufferSizes, List.mem_append,
               List.mem_cons, List.not_mem_nil, or_false] at hmem
    rcases hmem with
      (rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl |
       rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl) |
      (rfl | rfl | rfl | rfl | rfl | rfl)
    · have : (g.Bmax * g.K + g.E * 63) * g.D ≤ 1080832 * 65536 := Nat.mul_le_mul hP hDHi
      omega
    · have : min g.Bmax 32 * g.D ≤ 32 * 65536 := Nat.mul_le_mul (Nat.min_le_right _ _) hDHi
      omega
    · have : (g.Bmax * g.K + g.E * 63) * g.I ≤ 1080832 * 65536 := Nat.mul_le_mul hP hIHi
      omega
    · have : (g.Bmax * g.K + g.E * 63) * g.I ≤ 1080832 * 65536 := Nat.mul_le_mul hP hIHi
      omega
    · have : (g.Bmax * g.K) * g.D ≤ 1048576 * 65536 := Nat.mul_le_mul hMK hDHi
      omega
    · have : (16 * (min g.Bmax 32 * g.K)) * max (2 * g.I) g.D ≤ (16 * 512) * 131072 :=
        Nat.mul_le_mul (by omega) hMax2ID
      omega
    · omega
    · omega
    · have : ceilDiv g.Bmax (512 / g.K) * g.E ≤ 65536 * 512 := Nat.mul_le_mul hC hEHi
      omega
    · have : ceilDiv g.Bmax (512 / g.K) * g.E ≤ 65536 * 512 := Nat.mul_le_mul hC hEHi
      omega
    · have : ceilDiv (ceilDiv g.Bmax (512 / g.K)) 64 * g.E ≤ 65536 * 512 :=
        Nat.mul_le_mul hCblk hEHi
      omega
    · omega
    · omega
    · omega
    · omega
    · omega
    · omega
    · omega
    · omega
    · omega
    · omega
    · have hB32 : ceilDiv g.Bmax 32 ≤ 2048 := by unfold ceilDiv; omega
      have : ceilDiv g.Bmax 32 * g.E ≤ 2048 * 512 := Nat.mul_le_mul hB32 hEHi
      omega
    · omega
    · have : (g.Bmax * g.K + g.E * 63) * (g.D / 128) ≤ 1080832 * 512 :=
        Nat.mul_le_mul hP (by omega)
      omega
    · have : min g.Bmax 32 * (g.D / 128) ≤ 32 * 512 :=
        Nat.mul_le_mul (Nat.min_le_right _ _) (by omega)
      omega
    · have : (g.Bmax * g.K + g.E * 63) * (g.I / 128) ≤ 1080832 * 512 :=
        Nat.mul_le_mul hP (by omega)
      omega
    · have : g.Bmax * g.D ≤ 65536 * 65536 := Nat.mul_le_mul hBHi hDHi
      omega
    · have : g.Bmax * g.IShared ≤ 65536 * 65536 := Nat.mul_le_mul hBHi hISHi
      omega
    · have : g.Bmax * g.IShared ≤ 65536 * 65536 := Nat.mul_le_mul hBHi hISHi
      omega
    · have : g.Bmax * g.D ≤ 65536 * 65536 := Nat.mul_le_mul hBHi hDHi
      omega
    · have : g.Bmax * (g.D / 128) ≤ 65536 * 512 := Nat.mul_le_mul hBHi (by omega)
      omega
    · have : g.Bmax * (g.IShared / 128) ≤ 65536 * 512 := Nat.mul_le_mul hBHi (by omega)
      omega
  have hlen : (mainStreamBufferSizes g ++ sharedStreamBufferSizes g).length = 32 := by
    simp [mainStreamBufferSizes, sharedStreamBufferSizes]
  have hTotLe := sum_align256_bound (mainStreamBufferSizes g ++ sharedStreamBufferSizes g) 0 (2 ^ 40) hBufBound
  rw [hlen] at hTotLe
  have hLt46 : planTotalNat 0 (mainStreamBufferSizes g ++ sharedStreamBufferSizes g) < 2 ^ 46 := by
    omega
  have hLt64 : planTotalNat 0 (mainStreamBufferSizes g ++ sharedStreamBufferSizes g) < 2 ^ 64 := by
    omega
  refine ⟨hLt46, hLt64, ?_⟩
  have hU := planTotalU64_no_wrap (mainStreamBufferSizes g ++ sharedStreamBufferSizes g) 0 hLt64
    (fun sz hsz => by have := hBufBound sz hsz; omega)
  exact hU

/-! ## 5. Unpadded decode Split-K scratch bounds (`splitK_unpadded_in_bounds`) -/

/-- Exact planned byte capacity of `split_k_scratch` from Section 2. -/
def splitKScratchBytes (Bmax K D I : Nat) : Nat :=
  alignUp256Nat (16 * (min Bmax 32 * K) * max (2 * I) D * 4)

/-- For decode `1 <= B <= 32` (`B <= Bmax`), `1 <= split_k <= 16`, both Gate+Up
    (`width = 2 * I`) and Down (`width = D`) unpadded FP32 split-K tensors indexed
    by `offsets[e] + r < B * K` fit strictly inside `split_k_scratch`. -/
theorem splitK_unpadded_in_bounds (B Bmax K D I splitK : Nat)
    (hB32 : B ≤ 32) (hBBmax : B ≤ Bmax) (hSK : splitK ≤ 16) :
    let M := B * K
    let cap := splitKScratchBytes Bmax K D I
    splitK * M * (2 * I) * 4 ≤ cap ∧
    splitK * M * D * 4 ≤ cap ∧
    (∀ s < splitK, ∀ slot < M, ∀ c < 2 * I,
      ((s * M + slot) * (2 * I) + c) * 4 + 4 ≤ cap) ∧
    (∀ s < splitK, ∀ slot < M, ∀ c < D,
      ((s * M + slot) * D + c) * 4 + 4 ≤ cap) := by
  intro M cap
  have hBmin : B ≤ min Bmax 32 := Nat.le_min.mpr ⟨hBBmax, hB32⟩
  have hMMdec : M ≤ min Bmax 32 * K := Nat.mul_le_mul_right K hBmin
  have hAl : 16 * (min Bmax 32 * K) * max (2 * I) D * 4 ≤ cap :=
    (alignUp256_props _).1
  have hGU : splitK * M * (2 * I) * 4 ≤ cap := by
    have h1 : splitK * M ≤ 16 * (min Bmax 32 * K) := Nat.mul_le_mul hSK hMMdec
    have h2 : splitK * M * (2 * I) ≤ 16 * (min Bmax 32 * K) * max (2 * I) D :=
      Nat.mul_le_mul h1 (Nat.le_max_left _ _)
    have h3 : splitK * M * (2 * I) * 4 ≤ 16 * (min Bmax 32 * K) * max (2 * I) D * 4 :=
      Nat.mul_le_mul_right 4 h2
    omega
  have hDn : splitK * M * D * 4 ≤ cap := by
    have h1 : splitK * M ≤ 16 * (min Bmax 32 * K) := Nat.mul_le_mul hSK hMMdec
    have h2 : splitK * M * D ≤ 16 * (min Bmax 32 * K) * max (2 * I) D :=
      Nat.mul_le_mul h1 (Nat.le_max_right _ _)
    have h3 : splitK * M * D * 4 ≤ 16 * (min Bmax 32 * K) * max (2 * I) D * 4 :=
      Nat.mul_le_mul_right 4 h2
    omega
  have hElem : ∀ W s slot c, s < splitK → slot < M → c < W →
      (s * M + slot) * W + c + 1 ≤ splitK * M * W := by
    intro W s slot c hs hslot hc
    have h1 : s * M + slot + 1 ≤ splitK * M := by
      have : (s + 1) * M ≤ splitK * M := Nat.mul_le_mul_right M (by omega)
      rw [Nat.add_mul, Nat.one_mul] at this; omega
    have h2 : (s * M + slot + 1) * W ≤ (splitK * M) * W := Nat.mul_le_mul_right W h1
    rw [Nat.add_mul, Nat.one_mul] at h2
    omega
  refine ⟨hGU, hDn, ?_, ?_⟩
  · intro s hs slot hslot c hc
    have := hElem (2 * I) s slot c hs hslot hc
    omega
  · intro s hs slot hslot c hc
    have := hElem D s slot c hs hslot hc
    omega

/-! ## 6. Hopper `sm_90a` 3D Weight and 2D Activation TMA Descriptor Legality -/

/-- Hopper TMA swizzle mode. -/
inductive TmaSwizzle where
  | none
  | swizzle128B
  deriving DecidableEq

/-- 3D weight TMA descriptor parameters. -/
structure TmaDesc3D where
  baseAddr : Nat
  elemBytes : Nat
  swizzle : TmaSwizzle
  gDim0 : Nat
  gDim1 : Nat
  gDim2 : Nat
  stride1 : Nat
  stride2 : Nat
  box0 : Nat
  box1 : Nat
  box2 : Nat
  elemStride0 : Nat
  elemStride1 : Nat
  elemStride2 : Nat

/-- 2D activation TMA descriptor parameters. -/
structure TmaDesc2D where
  baseAddr : Nat
  elemBytes : Nat
  swizzle : TmaSwizzle
  gDim0 : Nat
  gDim1 : Nat
  stride1 : Nat
  box0 : Nat
  box1 : Nat
  elemStride0 : Nat
  elemStride1 : Nat

/-- Exact Hopper `amoe_tma_desc_legal` predicate for 3D weight descriptors (Section 2). -/
def TmaDesc3D.Legal (d : TmaDesc3D) : Prop :=
  d.baseAddr % 16 = 0 ∧
  1 ≤ d.gDim0 ∧ d.gDim0 < 2 ^ 32 ∧
  1 ≤ d.gDim1 ∧ d.gDim1 < 2 ^ 32 ∧
  1 ≤ d.gDim2 ∧ d.gDim2 < 2 ^ 32 ∧
  0 < d.stride1 ∧ d.stride1 % 16 = 0 ∧ d.stride1 < 2 ^ 40 ∧
  0 < d.stride2 ∧ d.stride2 % 16 = 0 ∧ d.stride2 < 2 ^ 40 ∧
  1 ≤ d.box0 ∧ d.box0 ≤ 256 ∧ d.box0 ≤ d.gDim0 ∧
  1 ≤ d.box1 ∧ d.box1 ≤ 256 ∧ d.box1 ≤ d.gDim1 ∧
  1 ≤ d.box2 ∧ d.box2 ≤ 256 ∧ d.box2 ≤ d.gDim2 ∧
  d.elemStride0 = 1 ∧ d.elemStride1 = 1 ∧ d.elemStride2 = 1 ∧
  (d.swizzle = TmaSwizzle.swizzle128B → d.box0 * d.elemBytes = 128)

/-- Exact Hopper `amoe_tma_desc_legal` predicate for 2D activation descriptors (Section 2). -/
def TmaDesc2D.Legal (d : TmaDesc2D) : Prop :=
  d.baseAddr % 16 = 0 ∧
  1 ≤ d.gDim0 ∧ d.gDim0 < 2 ^ 32 ∧
  1 ≤ d.gDim1 ∧ d.gDim1 < 2 ^ 32 ∧
  0 < d.stride1 ∧ d.stride1 % 16 = 0 ∧ d.stride1 < 2 ^ 40 ∧
  1 ≤ d.box0 ∧ d.box0 ≤ 256 ∧ d.box0 ≤ d.gDim0 ∧
  1 ≤ d.box1 ∧ d.box1 ≤ 256 ∧ d.box1 ≤ d.gDim1 ∧
  d.elemStride0 = 1 ∧ d.elemStride1 = 1 ∧
  (d.swizzle = TmaSwizzle.swizzle128B → d.box0 * d.elemBytes = 128)

/-- All 6 Hopper 3D weight TMA descriptor builders from Section 4.4. -/
def tmaWeightBf16Down (addr E D I : Nat) : TmaDesc3D :=
  ⟨addr, 2, TmaSwizzle.swizzle128B, I, D, E, 2 * I, 2 * D * I, 64, 128, 1, 1, 1, 1⟩

def tmaWeightBf16GateUp (addr E D I : Nat) : TmaDesc3D :=
  ⟨addr, 2, TmaSwizzle.swizzle128B, D, 2 * I, E, 2 * D, 4 * I * D, 64, 128, 1, 1, 1, 1⟩

def tmaWeightFp8Down (addr E D I : Nat) : TmaDesc3D :=
  ⟨addr, 1, TmaSwizzle.swizzle128B, I, D, E, I, D * I, 128, 128, 1, 1, 1, 1⟩

def tmaWeightFp8GateUp (addr E D I : Nat) : TmaDesc3D :=
  ⟨addr, 1, TmaSwizzle.swizzle128B, D, 2 * I, E, D, 2 * I * D, 128, 64, 1, 1, 1, 1⟩

def tmaWeightW8A16 (addr E N K : Nat) : TmaDesc3D :=
  ⟨addr, 1, TmaSwizzle.none, K, N, E, K, N * K, 128, 64, 1, 1, 1, 1⟩

def tmaWeightW4T (addr E N K : Nat) : TmaDesc3D :=
  ⟨addr, 1, TmaSwizzle.none, K / 2, N, E, K / 2, N * (K / 2), 64, 64, 1, 1, 1, 1⟩

/-- Hopper paired 2D activation TMA descriptor builders (`TM in {16, 64}`) from Section 4.4. -/
def tmaActBf16 (addr paddedRows K TM : Nat) : TmaDesc2D :=
  ⟨addr, 2, TmaSwizzle.swizzle128B, K, paddedRows, 2 * K, 64, TM, 1, 1⟩

def tmaActFp8 (addr paddedRows K TM : Nat) : TmaDesc2D :=
  ⟨addr, 1, TmaSwizzle.swizzle128B, K, paddedRows, K, 128, TM, 1, 1⟩

/-- Hopper TMA descriptor legality soundness across ALL 6 3D weight descriptors
    and paired 2D activation descriptors for any legal Section 2 geometry
    (`128 <= D, I <= 65536`, `128 | D`, `128 | I`, `1 <= E <= 512`,
     `TM in {16, 64}`, `TM <= paddedRows <= 1080832`,
     `128B`-aligned weights and `256B`-aligned arena). -/
theorem tma_desc_legal_sound (wAddr aAddr E D I paddedRows TM : Nat)
    (hwAddr : wAddr % 128 = 0) (haAddr : aAddr % 256 = 0)
    (hELo : 1 ≤ E) (hEHi : E ≤ 512)
    (hDLo : 128 ≤ D) (hDHi : D ≤ 65536) (hD128 : D % 128 = 0)
    (hILo : 128 ≤ I) (hIHi : I ≤ 65536) (hI128 : I % 128 = 0)
    (hTM : TM = 16 ∨ TM = 64)
    (hPRLo : TM ≤ paddedRows) (hPRHi : paddedRows ≤ 1080832) :
    (tmaWeightBf16Down wAddr E D I).Legal ∧
    (tmaWeightBf16GateUp wAddr E D I).Legal ∧
    (tmaWeightFp8Down wAddr E D I).Legal ∧
    (tmaWeightFp8GateUp wAddr E D I).Legal ∧
    (tmaWeightW8A16 wAddr E D I).Legal ∧
    (tmaWeightW8A16 wAddr E (2 * I) D).Legal ∧
    (tmaWeightW4T wAddr E D I).Legal ∧
    (tmaWeightW4T wAddr E (2 * I) D).Legal ∧
    (tmaActBf16 aAddr paddedRows D TM).Legal ∧
    (tmaActBf16 aAddr paddedRows I TM).Legal ∧
    (tmaActFp8 aAddr paddedRows D TM).Legal ∧
    (tmaActFp8 aAddr paddedRows I TM).Legal := by
  have hDI : D * I ≤ 65536 * 65536 := Nat.mul_le_mul hDHi hIHi
  have hDIpos : 0 < D * I := Nat.mul_pos (by omega) (by omega)
  have hIDpos : 0 < I * D := Nat.mul_pos (by omega) (by omega)
  have hID : I * D ≤ 65536 * 65536 := Nat.mul_le_mul hIHi hDHi
  have hD16 : D % 16 = 0 := by omega
  have hI16 : I % 16 = 0 := by omega
  have hI2_16 : (I / 2) % 16 = 0 := by omega
  have hD2_16 : (D / 2) % 16 = 0 := by omega
  have hDI16 : (D * I) % 16 = 0 := by rw [Nat.mul_mod, hD16]; simp
  have hID16 : (I * D) % 16 = 0 := by rw [Nat.mul_mod, hI16]; simp
  have hDI2_16 : (D * (I / 2)) % 16 = 0 := by rw [Nat.mul_mod, hD16]; simp
  have hID2_16 : (2 * I * (D / 2)) % 16 = 0 := by rw [Nat.mul_mod, hD2_16]; simp
  have hDI2 : D * (I / 2) ≤ 65536 * 32768 := Nat.mul_le_mul hDHi (by omega)
  have hDI2pos : 0 < D * (I / 2) := Nat.mul_pos (by omega) (by omega)
  have h2ID2 : 2 * I * (D / 2) ≤ 131072 * 32768 := Nat.mul_le_mul (by omega) (by omega)
  have h2ID2pos : 0 < 2 * I * (D / 2) := Nat.mul_pos (by omega) (by omega)
  have hTMbounds : 1 ≤ TM ∧ TM ≤ 256 := by rcases hTM with rfl | rfl <;> omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · -- BF16 Down
    unfold tmaWeightBf16Down TmaDesc3D.Legal; dsimp only
    have h2DI16 : (2 * D * I) % 16 = 0 := by
      rw [Nat.mul_assoc, Nat.mul_mod, hDI16]
    have h2DI : 2 * D * I = 2 * (D * I) := Nat.mul_assoc 2 D I
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, h2DI16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun _ => rfl⟩
  · -- BF16 Gate+Up
    unfold tmaWeightBf16GateUp TmaDesc3D.Legal; dsimp only
    have h4ID16 : (4 * I * D) % 16 = 0 := by
      rw [Nat.mul_assoc, Nat.mul_mod, hID16]
    have h4ID : 4 * I * D = 4 * (I * D) := Nat.mul_assoc 4 I D
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, h4ID16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun _ => rfl⟩
  · -- FP8 W8A8 Down
    unfold tmaWeightFp8Down TmaDesc3D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, hI16, by omega, hDIpos, hDI16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun _ => rfl⟩
  · -- FP8 W8A8 Gate+Up
    unfold tmaWeightFp8GateUp TmaDesc3D.Legal; dsimp only
    have h2ID16 : (2 * I * D) % 16 = 0 := by
      rw [Nat.mul_assoc, Nat.mul_mod, hID16]
    have h2ID : 2 * I * D = 2 * (I * D) := Nat.mul_assoc 2 I D
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, hD16, by omega, by omega, h2ID16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun _ => rfl⟩
  · -- W8A16 Down
    unfold tmaWeightW8A16 TmaDesc3D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, hI16, by omega, hDIpos, hDI16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun h => by cases h⟩
  · -- W8A16 Gate+Up
    unfold tmaWeightW8A16 TmaDesc3D.Legal; dsimp only
    have h2ID16 : (2 * I * D) % 16 = 0 := by
      rw [Nat.mul_assoc, Nat.mul_mod, hID16]
    have h2ID : 2 * I * D = 2 * (I * D) := Nat.mul_assoc 2 I D
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, hD16, by omega, by omega, h2ID16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun h => by cases h⟩
  · -- W4T Down
    unfold tmaWeightW4T TmaDesc3D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, hI2_16, by omega, hDI2pos, hDI2_16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun h => by cases h⟩
  · -- W4T Gate+Up
    unfold tmaWeightW4T TmaDesc3D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, hD2_16, by omega, h2ID2pos, hID2_16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, rfl, rfl, rfl, fun h => by cases h⟩
  · -- BF16 2D activation X_perm
    unfold tmaActBf16 TmaDesc2D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            rfl, rfl, fun _ => rfl⟩
  · -- BF16 2D activation inter
    unfold tmaActBf16 TmaDesc2D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            rfl, rfl, fun _ => rfl⟩
  · -- FP8 2D activation X_perm
    unfold tmaActFp8 TmaDesc2D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega,
            by omega, hD16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            rfl, rfl, fun _ => rfl⟩
  · -- FP8 2D activation inter_fp8
    unfold tmaActFp8 TmaDesc2D.Legal; dsimp only
    refine ⟨by omega, by omega, by omega, by omega, by omega,
            by omega, hI16, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            rfl, rfl, fun _ => rfl⟩

end AlienMoE.Workspace
