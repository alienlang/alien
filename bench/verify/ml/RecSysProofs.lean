/- Formal safety proofs for Alien-ML RecSys serving, PTX kernels, and sharded collectives:
   1. TBE & Jagged-HSTU CSR offset table invariants and `lib/ml/recsys_serve_pool.aln`
      bucket routing safety (monotone offsets, zero-OOB segment bounds, pairwise disjoint
      segments, exact telescoping sum of segment lengths, minimal bucket selection,
      exact prefix unpadding, fail-closed overflow rejection).
   2. PTX 64-bit byte-span overflow & pointer-disjointness guards modeling
      `lib/ml/cuda_dcn_tc_dw.aln` (`dw-disjoint-vs4-or`),
      `lib/ml/cuda_mmoe_tower_fused.aln` (`dx-overlap-chk`), and
      `lib/ml/cuda_recsys_cross.aln` (2-bit `accum_dx0` bit decomposition and
      4 KB SMEM `colsum_s2` 16B-aligned store and bank-conflict-free reduction indices).
   3. Abstract multi-GPU (including 4-GPU) sharded AllToAllV exclusive-prefix partition
      conservation model (monotone offsets, zero-OOB rank slices, pairwise disjointness,
      exact conservation, and unique rank ownership of every element in `[0, total)`).
   4. Pure state-machine models for two-phase hot-reload (`ReloadTxn` / `PoolState` in
      `lib/ml/serve_pool.aln` and `lib/ml/recsys_serve_http.aln`), a step-by-step multi-worker
      commit-barrier model (`CommitBarrierState`, modeling the non-atomic commit window where
      `worker-commit!` in `lib/ml/recsys_serve_cli.aln` frees old models while other worker acks
      remain pending), worker inflight accounting, version-sync convergence, and an abstract
      LRU bucket-pool model with explicit retired-handle tracking (`lib/ml/recsys_serve_pool.aln`;
      distinct from the grow-only per-model plan cache in `lib/ml/serve_quant.aln`).
   5. Ideal exact-arithmetic bounds for round-to-even (`rt_rne_i32`) symmetric `q8_0`/`q4_g32`
      (`ext/ml/rt_ops.h`) and affine unsigned TBE (`lib/ml/cuda_tbe_quant.aln`), zero-scale
      fail-closed safety, INT4 nibble pack/unpack bijectivity, plus rounded-arithmetic affine TBE
      bounds with explicit `O(ulp)` reciprocal and reconstruction slack (`eps_q`, `eps_r`) and a
      concrete IEEE-754 f32 INT4 slack witness.
   6. Fisher-Yates epoch shuffle permutation soundness, raw-permutation and `floor(N/B)`
      dropped-tail (`emittedEpoch` / `droppedTail`) checkpoint resume conservation matching
      `lib/ml/recsys_dataloader.aln` (`num_batches = N / B`), and an abstract multi-shard
      stride-partition specification.

   Pure Lean 4 `Init` only (no Mathlib, 0 sorry, 0 axiom, 0 custom macro).
-/

namespace AlienML.RecSys

/-! ## 1. TBE & Jagged-HSTU CSR Offsets and Serving Pool Bucket Routing -/

/-- A valid CSR offset table of `B` segments covering `nnz` elements. -/
def CsrValid (offs : List Nat) (nnz : Nat) : Prop :=
  offs.length ≥ 1 ∧
  offs[0]! = 0 ∧
  offs[offs.length - 1]! = nnz ∧
  ∀ i : Nat, i + 1 < offs.length → offs[i]! ≤ offs[i + 1]!

/-- Sum of segment lengths `(offs[i+1] - offs[i])` over `i ∈ [0, k)`. -/
def csrSegLenSum (offs : List Nat) : Nat → Nat
  | 0 => 0
  | k + 1 => csrSegLenSum offs k + (offs[k + 1]! - offs[k]!)

/-- CSR offsets are globally monotone: `i ≤ j` implies `offs[i]! ≤ offs[j]!`. -/
theorem csr_monotone (offs : List Nat) (nnz : Nat) (hv : CsrValid offs nnz)
    (i j : Nat) (hij : i ≤ j) (hj : j < offs.length) :
    offs[i]! ≤ offs[j]! := by
  obtain ⟨_, _, _, hstep⟩ := hv
  induction j with
  | zero =>
    have hi : i = 0 := by omega
    rw [hi]; exact Nat.le_refl _
  | succ j ih =>
    by_cases hEq : i = j + 1
    · rw [hEq]; exact Nat.le_refl _
    · have hle : i ≤ j := by omega
      have h1 := ih hle (by omega)
      have h2 := hstep j hj
      omega

/-- Every CSR offset is bounded above by `nnz`. -/
theorem csr_offset_le_nnz (offs : List Nat) (nnz : Nat) (hv : CsrValid offs nnz)
    (i : Nat) (hi : i < offs.length) :
    offs[i]! ≤ nnz := by
  have hlen := hv.1
  have hlast := hv.2.2.1
  have hm := csr_monotone offs nnz hv i (offs.length - 1) (by omega) (by omega)
  omega

/-- Zero-OOB CSR segment bounds: every element `x ∈ [offs[b], offs[b+1])` satisfies `x < nnz`. -/
theorem csr_segment_in_bounds (offs : List Nat) (nnz : Nat) (hv : CsrValid offs nnz)
    (b x : Nat) (hb : b + 1 < offs.length)
    (hxlo : offs[b]! ≤ x) (hxhi : x < offs[b + 1]!) :
    offs[b]! ≤ x ∧ x < nnz := by
  have hhi := csr_offset_le_nnz offs nnz hv (b + 1) hb
  omega

/-- Distinct CSR segments are pairwise disjoint: `b1 < b2` implies `offs[b1+1] ≤ offs[b2]`. -/
theorem csr_segments_disjoint (offs : List Nat) (nnz : Nat) (hv : CsrValid offs nnz)
    (b1 b2 : Nat) (hlt : b1 < b2) (hb2 : b2 + 1 < offs.length) :
    offs[b1 + 1]! ≤ offs[b2]! :=
  csr_monotone offs nnz hv (b1 + 1) b2 (by omega) (by omega)

/-- Telescoping partial sum: the first `k` CSR segment lengths sum to `offs[k]!`. -/
theorem csr_seg_sum_prefix (offs : List Nat) (nnz : Nat) (hv : CsrValid offs nnz)
    (k : Nat) (hk : k < offs.length) :
    csrSegLenSum offs k = offs[k]! := by
  induction k with
  | zero =>
    simp [csrSegLenSum, hv.2.1]
  | succ k ih =>
    have hprev := ih (by omega)
    have hstep := hv.2.2.2 k hk
    simp only [csrSegLenSum]
    omega

/-- Exact CSR conservation: summing all `B = offs.length - 1` segment lengths equals `nnz`. -/
theorem csr_seg_sum_eq_nnz (offs : List Nat) (nnz : Nat) (hv : CsrValid offs nnz) :
    csrSegLenSum offs (offs.length - 1) = nnz := by
  have hlen := hv.1
  have hpre := csr_seg_sum_prefix offs nnz hv (offs.length - 1) (by omega)
  rw [hpre, hv.2.2.1]

/-- Strictly ascending positive bucket list invariant matching `serve-pool-validate-buckets`. -/
def BucketsValid : List Nat → Nat → Prop
  | [], _ => True
  | b :: bs, prev => 0 < b ∧ prev < b ∧ BucketsValid bs b

/-- Models `find-bucket-loop` in `lib/ml/recsys_serve_pool.aln`. -/
def selectBucket : List Nat → Nat → Option Nat
  | [], _ => none
  | b :: bs, req => if req ≤ b then some b else selectBucket bs req

/-- Every element in a valid bucket list is strictly greater than its lower bound `prev`. -/
theorem buckets_gt_prev (bs : List Nat) (prev x : Nat) (hv : BucketsValid bs prev)
    (hmem : x ∈ bs) : prev < x := by
  induction bs generalizing prev with
  | nil => cases hmem
  | cons b tl ih =>
    obtain ⟨_, hpb, htl⟩ := hv
    cases hmem with
    | head => exact hpb
    | tail _ hmem' =>
      have hgt := ih b htl hmem'
      omega

/-- Any selected bucket is at least the requested batch size `req` and belongs to `bs`. -/
theorem selectBucket_ge_and_mem (bs : List Nat) (req cap : Nat)
    (hs : selectBucket bs req = some cap) :
    req ≤ cap ∧ cap ∈ bs := by
  induction bs with
  | nil => simp [selectBucket] at hs
  | cons b tl ih =>
    simp only [selectBucket] at hs
    split at hs
    · rename_i hle
      injection hs with hEq
      subst hEq
      exact ⟨hle, List.Mem.head tl⟩
    · have ⟨hle, hmem⟩ := ih hs
      exact ⟨hle, List.Mem.tail b hmem⟩

/-- Minimality: `selectBucket` chooses the smallest bucket `cap ≥ req` in a valid list. -/
theorem selectBucket_minimal (bs : List Nat) (prev req cap x : Nat)
    (hv : BucketsValid bs prev) (hs : selectBucket bs req = some cap)
    (hmem : x ∈ bs) (hx : req ≤ x) :
    cap ≤ x := by
  induction bs generalizing prev with
  | nil => cases hmem
  | cons b tl ih =>
    obtain ⟨_, _, htl⟩ := hv
    simp only [selectBucket] at hs
    split at hs
    · injection hs with hEq
      subst hEq
      cases hmem with
      | head => exact Nat.le_refl _
      | tail _ hmem' =>
        have hgt := buckets_gt_prev tl _ x htl hmem'
        omega
    · rename_i hnot
      cases hmem with
      | head => omega
      | tail _ hmem' => exact ih b htl hs hmem'

/-- Completeness: for any `req` bounded by some bucket `m ∈ bs`, `selectBucket` succeeds. -/
theorem selectBucket_some_of_le (bs : List Nat) (req m : Nat)
    (hmem : m ∈ bs) (hle : req ≤ m) :
    ∃ cap, selectBucket bs req = some cap ∧ req ≤ cap := by
  induction bs with
  | nil => cases hmem
  | cons b tl ih =>
    simp only [selectBucket]
    split
    · rename_i hrb
      exact ⟨b, rfl, hrb⟩
    · rename_i hnot
      cases hmem with
      | head => omega
      | tail _ hmem' => exact ih hmem'

/-- Completeness on a valid ascending bucket list: `1 ≤ req ≤ m ∈ bs` yields `cap ∈ [req, m]`. -/
theorem selectBucket_valid_bounds (bs : List Nat) (prev req m : Nat)
    (hv : BucketsValid bs prev) (hmem : m ∈ bs) (hpos : 1 ≤ req) (hle : req ≤ m) :
    ∃ cap, selectBucket bs req = some cap ∧ req ≤ cap ∧ cap ≤ m ∧
      (cap - req) + req = cap ∧ cap - req < cap := by
  induction bs generalizing prev with
  | nil => cases hmem
  | cons b tl ih =>
    obtain ⟨_, _, htl⟩ := hv
    simp only [selectBucket]
    split
    · rename_i hrb
      have hbm : b ≤ m := by
        cases hmem with
        | head => exact Nat.le_refl _
        | tail _ hmem' =>
          have hgt := buckets_gt_prev tl b m htl hmem'
          omega
      exact ⟨b, rfl, hrb, hbm, by omega, by omega⟩
    · rename_i hnot
      cases hmem with
      | head => omega
      | tail _ hmem' => exact ih b htl hmem'

/-- Fail-closed overflow rejection: if `req` exceeds every bucket in `bs`, `selectBucket` returns `none`. -/
theorem selectBucket_none_of_gt_all (bs : List Nat) (req : Nat)
    (hgt : ∀ b ∈ bs, b < req) :
    selectBucket bs req = none := by
  induction bs with
  | nil => rfl
  | cons b tl ih =>
    have hb : b < req := hgt b (List.Mem.head tl)
    simp only [selectBucket, show ¬(req ≤ b) by omega, ite_false]
    exact ih (fun x hx => hgt x (List.Mem.tail b hx))

/-- Prefix slice unpadding: taking the first `req.length` elements of `req ++ pad` restores `req` exactly. -/
theorem serve_pool_unpad_exact {α : Type} (req pad : List α) :
    (req ++ pad).take req.length = req := by
  simp

/-- Padded batch length equals bucket capacity when `pad.length = cap - req.length` and `req.length ≤ cap`. -/
theorem serve_pool_padded_length {α : Type} (req pad : List α) (cap : Nat)
    (hle : req.length ≤ cap) (hpad : pad.length = cap - req.length) :
    (req ++ pad).length = cap ∧ req.length ≤ (req ++ pad).length := by
  simp only [List.length_append]
  omega

/-! ## 2. PTX 64-Bit Byte-Span Overflow & Pointer-Disjointness Guards -/

/-- `2^64`, the 64-bit unsigned address-space modulus. -/
def U64_MOD : Nat := 2 ^ 64

/-- Unsigned 64-bit wrapping addition modeling PTX `add.u64`. -/
def u64Add (a b : Nat) : Nat := (a + b) % U64_MOD

/-- Exact wraparound equivalence: for 64-bit operands, `add.u64 a n < a` iff `a + n ≥ 2^64`. -/
theorem u64Add_wrap_iff (a n : Nat) (ha : a < U64_MOD) (hn : n < U64_MOD) :
    u64Add a n < a ↔ U64_MOD ≤ a + n := by
  unfold u64Add U64_MOD at *
  by_cases h : a + n < 2 ^ 64
  · rw [Nat.mod_eq_of_lt h]
    omega
  · have hge : 2 ^ 64 ≤ a + n := by omega
    have hlt2 : a + n - 2 ^ 64 < 2 ^ 64 := by omega
    have hmod : (a + n) % 2 ^ 64 = a + n - 2 ^ 64 := by
      have hdiv : a + n = (a + n - 2 ^ 64) + 2 ^ 64 := by omega
      conv => lhs; rw [hdiv]
      rw [Nat.add_mod_right, Nat.mod_eq_of_lt hlt2]
    rw [hmod]
    omega

/-- Non-wrapping `u64Add` equals exact integer addition and stays below `2^64`. -/
theorem u64Add_no_wrap_exact (a n : Nat) (ha : a < U64_MOD) (hn : n < U64_MOD)
    (hnowrap : ¬(u64Add a n < a)) :
    u64Add a n = a + n ∧ a + n < U64_MOD := by
  have hlt : a + n < U64_MOD := by
    have hiff := u64Add_wrap_iff a n ha hn
    omega
  unfold u64Add
  exact ⟨Nat.mod_eq_of_lt hlt, hlt⟩

/-- Models the per-partner guard in `dw-disjoint-vs4-or` (`lib/ml/cuda_dcn_tc_dw.aln`). -/
def dwGuardFail (p1 n1 p2 n2 : Nat) : Bool :=
  let e1 := u64Add p1 n1
  let e2 := u64Add p2 n2
  decide (p1 = 0) || decide (p2 = 0) ||
  decide (e1 < p1) || decide (e2 < p2) ||
  (decide (p1 < e2) && decide (p2 < e1))

/-- When `dwGuardFail` passes (`false`), both pointers are non-NULL, neither wraps 64-bit space,
    and `[p1, p1 + n1)` and `[p2, p2 + n2)` are strictly disjoint. -/
theorem dwGuard_sound (p1 n1 p2 n2 : Nat)
    (hp1 : p1 < U64_MOD) (hn1 : n1 < U64_MOD) (hp2 : p2 < U64_MOD) (hn2 : n2 < U64_MOD)
    (hok : dwGuardFail p1 n1 p2 n2 = false) :
    p1 ≠ 0 ∧ p2 ≠ 0 ∧ p1 + n1 < U64_MOD ∧ p2 + n2 < U64_MOD ∧
    (p1 + n1 ≤ p2 ∨ p2 + n2 ≤ p1) := by
  unfold dwGuardFail at hok
  simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not] at hok
  obtain ⟨⟨⟨⟨hp1nz, hp2nz⟩, hnw1⟩, hnw2⟩, hdisj⟩ := hok
  have ⟨he1, hlt1⟩ := u64Add_no_wrap_exact p1 n1 hp1 hn1 hnw1
  have ⟨he2, hlt2⟩ := u64Add_no_wrap_exact p2 n2 hp2 hn2 hnw2
  rw [he1, he2] at hdisj
  refine ⟨hp1nz, hp2nz, hlt1, hlt2, ?_⟩
  cases hdisj with
  | inl h => right; omega
  | inr h => left; omega

/-- Byte-level non-aliasing corollary: no address `x` lies in both `[p1, p1 + n1)` and `[p2, p2 + n2)`. -/
theorem dwGuard_no_common_byte (p1 n1 p2 n2 x : Nat)
    (hp1 : p1 < U64_MOD) (hn1 : n1 < U64_MOD) (hp2 : p2 < U64_MOD) (hn2 : n2 < U64_MOD)
    (hok : dwGuardFail p1 n1 p2 n2 = false)
    (hx1 : p1 ≤ x ∧ x < p1 + n1) (hx2 : p2 ≤ x ∧ x < p2 + n2) :
    False := by
  have ⟨_, _, _, _, hdisj⟩ := dwGuard_sound p1 n1 p2 n2 hp1 hn1 hp2 hn2 hok
  omega

/-- `dwGuardFail` is symmetric in its two intervals. -/
theorem dwGuard_symm (p1 n1 p2 n2 : Nat) :
    dwGuardFail p1 n1 p2 n2 = dwGuardFail p2 n2 p1 n1 := by
  unfold dwGuardFail
  dsimp only
  cases decide (p1 = 0) <;> cases decide (p2 = 0) <;>
  cases decide (u64Add p1 n1 < p1) <;> cases decide (u64Add p2 n2 < p2) <;>
  cases decide (p1 < u64Add p2 n2) <;> cases decide (p2 < u64Add p1 n1) <;> rfl

/-- 4-way OR accumulator matching `dw-disjoint-vs4-or` with optional self-index exclusion. -/
def dwGuardVs4 (p1 n1 n2 : Nat) (ps : Fin 4 → Nat) (selfIdx : Option (Fin 4)) : Bool :=
  let chk (j : Fin 4) : Bool :=
    let pj := ps j
    let e1 := u64Add p1 n1
    let e2 := u64Add pj n2
    let ov := decide (p1 < e2) && decide (pj < e1) && decide (selfIdx ≠ some j)
    decide (p1 = 0) || decide (pj = 0) || decide (e1 < p1) || decide (e2 < pj) || ov
  chk ⟨0, by omega⟩ || chk ⟨1, by omega⟩ || chk ⟨2, by omega⟩ || chk ⟨3, by omega⟩

/-- When the 4-way OR guard passes, every non-self partner `j : Fin 4` is non-NULL, non-wrapping, and disjoint. -/
theorem dwGuardVs4_sound (p1 n1 n2 : Nat) (ps : Fin 4 → Nat) (selfIdx : Option (Fin 4))
    (hp1 : p1 < U64_MOD) (hn1 : n1 < U64_MOD) (hn2 : n2 < U64_MOD)
    (hps : ∀ j : Fin 4, ps j < U64_MOD)
    (hok : dwGuardVs4 p1 n1 n2 ps selfIdx = false)
    (j : Fin 4) (hns : selfIdx ≠ some j) :
    p1 ≠ 0 ∧ ps j ≠ 0 ∧ p1 + n1 < U64_MOD ∧ ps j + n2 < U64_MOD ∧
    (p1 + n1 ≤ ps j ∨ ps j + n2 ≤ p1) := by
  unfold dwGuardVs4 at hok
  dsimp only at hok
  have hj : (decide (p1 = 0) || decide (ps j = 0) ||
      decide (u64Add p1 n1 < p1) || decide (u64Add (ps j) n2 < ps j) ||
      (decide (p1 < u64Add (ps j) n2) && decide (ps j < u64Add p1 n1) &&
       decide (selfIdx ≠ some j))) = false := by
    rcases Bool.or_eq_false_iff.mp hok with ⟨h012, h3⟩
    rcases Bool.or_eq_false_iff.mp h012 with ⟨h01, h2⟩
    rcases Bool.or_eq_false_iff.mp h01 with ⟨h0, h1⟩
    match j with
    | ⟨0, _⟩ => exact h0
    | ⟨1, _⟩ => exact h1
    | ⟨2, _⟩ => exact h2
    | ⟨3, _⟩ => exact h3
  have hdw : dwGuardFail p1 n1 (ps j) n2 = false := by
    unfold dwGuardFail
    simp only [Bool.or_eq_false_iff, Bool.and_eq_false_iff, decide_eq_false_iff_not] at hj ⊢
    obtain ⟨⟨⟨⟨a, b⟩, c⟩, d⟩, e⟩ := hj
    refine ⟨⟨⟨⟨a, b⟩, c⟩, d⟩, ?_⟩
    cases e with
    | inl h => exact h
    | inr h => exact absurd hns h
  exact dwGuard_sound p1 n1 (ps j) n2 hp1 hn1 (hps j) hn2 hdw

/-- Models `dx-overlap-chk` in `lib/ml/cuda_mmoe_tower_fused.aln`. -/
def dxOverlapFail (pa spanA pb spanB : Nat) (allowEq : Bool) : Bool :=
  let ea := u64Add pa spanA
  let eb := u64Add pb spanB
  let ov := decide (pa < eb) && decide (pb < ea)
  let ov' := if allowEq then ov && decide (pa ≠ pb) else ov
  ov' || decide (ea < pa) || decide (eb < pb)

/-- `dx-overlap-chk` soundness: passing guarantees no 64-bit wraparound, and either strict disjointness
    or exact pointer equality when `allowEq = true`. -/
theorem dxOverlap_sound (pa spanA pb spanB : Nat) (allowEq : Bool)
    (hpa : pa < U64_MOD) (hsa : spanA < U64_MOD) (hpb : pb < U64_MOD) (hsb : spanB < U64_MOD)
    (hok : dxOverlapFail pa spanA pb spanB allowEq = false) :
    pa + spanA < U64_MOD ∧ pb + spanB < U64_MOD ∧
    ((pa + spanA ≤ pb ∨ pb + spanB ≤ pa) ∨ (allowEq = true ∧ pa = pb)) := by
  unfold dxOverlapFail at hok
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not] at hok
  obtain ⟨⟨hov, hnwa⟩, hnwb⟩ := hok
  have ⟨hea, hlta⟩ := u64Add_no_wrap_exact pa spanA hpa hsa hnwa
  have ⟨heb, hltb⟩ := u64Add_no_wrap_exact pb spanB hpb hsb hnwb
  refine ⟨hlta, hltb, ?_⟩
  cases allowEq
  · simp only [Bool.false_eq_true, ite_false] at hov
    simp only [Bool.false_eq_true, false_and, or_false]
    simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not] at hov
    rw [hea, heb] at hov
    cases hov with
    | inl h => right; omega
    | inr h => left; omega
  · simp only [ite_true, Bool.and_eq_false_iff, decide_eq_false_iff_not, true_and] at hov ⊢
    rw [hea, heb] at hov
    cases hov with
    | inl h =>
      cases h with
      | inl h1 => left; right; omega
      | inr h2 => left; left; omega
    | inr hne =>
      right
      exact Classical.byContradiction hne

/-- In strict mode (`allowEq = false`), `dx-overlap-chk` guarantees strict interval disjointness. -/
theorem dxOverlap_strict_disjoint (pa spanA pb spanB : Nat)
    (hpa : pa < U64_MOD) (hsa : spanA < U64_MOD) (hpb : pb < U64_MOD) (hsb : spanB < U64_MOD)
    (hok : dxOverlapFail pa spanA pb spanB false = false) :
    pa + spanA ≤ pb ∨ pb + spanB ≤ pa := by
  have ⟨_, _, h⟩ := dxOverlap_sound pa spanA pb spanB false hpa hsa hpb hsb hok
  cases h with
  | inl hd => exact hd
  | inr he => cases he.1

/-- `mul.wide.u32` followed by `shl 1` (bf16/f16, 2 bytes) or `shl 2` (f32, 4 bytes) in
    `lib/ml/cuda_mmoe_tower_fused.aln` (`dx-overlap-chk`) never overflows `u64`:
    the kernel's `%nctaid.y` grid check (`gridDim.y ≤ 65535`, tile `BM ≤ 128`) bounds
    `r0 ≤ 65535 * 128`, while `r1 < 2^32` (`u32`) and `esz ≤ 4`, giving `r0 * r1 * esz < 2^64`. -/
theorem ptx_span_no_u64_overflow (r0 r1 esz : Nat)
    (hr0 : r0 ≤ 65535 * 128) (hr1 : r1 < 2 ^ 32) (hesz : esz ≤ 4) :
    r0 * r1 * esz < U64_MOD := by
  unfold U64_MOD
  have h1 : r0 * r1 ≤ (65535 * 128) * r1 := Nat.mul_le_mul_right r1 hr0
  have h2 : (65535 * 128) * r1 < (65535 * 128) * 2 ^ 32 := Nat.mul_lt_mul_of_pos_left hr1 (by decide)
  have h3 : r0 * r1 * esz ≤ r0 * r1 * 4 := Nat.mul_le_mul_left (r0 * r1) hesz
  omega

/-- 2-bit `accum_dx0` mode decomposition (`lib/ml/cuda_recsys_cross.aln`):
    `cuda_recsys_cross.aln:541` (`setp.gt.u32 %p29, %r83, 3`) traps `> 3` before the vector and
    scalar prologues so `m ≤ 3` is enforced at runtime; for `m ≤ 3`, `bit0 = m &&& 1` and
    `bit1 = (m &&& 2) ≠ 0` uniquely reconstruct `m`. -/
theorem accum_dx0_bit_decomp (m : Nat) (hm : m ≤ 3) :
    let bit0 := m &&& 1
    let bit1 := if (m &&& 2) ≠ 0 then 1 else 0
    m = bit0 + 2 * bit1 ∧ (bit0 = 0 ∨ bit0 = 1) := by
  match m with
  | 0 | 1 | 2 | 3 => decide
  | n + 4 => omega

/-- Two `accum_dx0` modes in `[0, 3]` with identical `(bit0, bit1)` flags are equal. -/
theorem accum_dx0_bits_injective (m1 m2 : Nat) (hm1 : m1 ≤ 3) (hm2 : m2 ≤ 3)
    (h0 : (m1 &&& 1) = (m2 &&& 1))
    (h1 : ((m1 &&& 2) ≠ 0) ↔ ((m2 &&& 2) ≠ 0)) :
    m1 = m2 := by
  have hd1 := accum_dx0_bit_decomp m1 hm1
  have hd2 := accum_dx0_bit_decomp m2 hm2
  simp only at hd1 hd2
  by_cases hb : (m1 &&& 2) ≠ 0
  · have hb2 : (m2 &&& 2) ≠ 0 := h1.mp hb
    simp [hb, hb2, h0] at hd1 hd2
    omega
  · have hb2 : ¬((m2 &&& 2) ≠ 0) := fun h => hb (h1.mpr h)
    simp [hb, hb2, h0] at hd1 hd2
    omega

/-- 4 KB SMEM `colsum_s2` store safety (`lib/ml/cuda_recsys_cross.aln`):
    for every thread `tid < 256`, the 16-byte `st.shared.v4.f32` at `tid * 16` is 16B-aligned
    and fits strictly inside the 4096-byte shared memory tile. -/
theorem colsum_s2_smem_store_safe (tid : Nat) (htid : tid < 256) :
    tid * 16 + 16 ≤ 4096 ∧ (tid * 16) % 16 = 0 := by
  omega

/-- Distinct threads `tid1 ≠ tid2` in `colsum_s2` write strictly disjoint 16-byte SMEM slots. -/
theorem colsum_s2_smem_store_disjoint (tid1 tid2 : Nat) (hne : tid1 ≠ tid2) :
    tid1 * 16 + 16 ≤ tid2 * 16 ∨ tid2 * 16 + 16 ≤ tid1 * 16 := by
  omega

/-- 4 KB SMEM `colsum_s2` reduction load safety: for `c < 32` and `r < 32`, the `ld.shared.f32`
    byte offset `c * 4 + r * 128` is 4B-aligned and fits strictly inside 4096 bytes. -/
theorem colsum_s2_smem_red_safe (c r : Nat) (hc : c < 32) (hr : r < 32) :
    c * 4 + r * 128 + 4 ≤ 4096 ∧ (c * 4 + r * 128) % 4 = 0 := by
  omega

/-- The `colsum_s2` reduction addressing `(c, r) ↦ c * 4 + r * 128` is injective on `c < 32, r < 32`,
    so each of the 1024 float slots in the 4 KB SMEM tile is read exactly once across `(c, r)`. -/
theorem colsum_s2_smem_red_injective (c1 r1 c2 r2 : Nat)
    (hc1 : c1 < 32) (hc2 : c2 < 32)
    (heq : c1 * 4 + r1 * 128 = c2 * 4 + r2 * 128) :
    c1 = c2 ∧ r1 = r2 := by
  omega

/-- Bank-conflict-free `colsum_s2` SMEM reduction: for distinct warp lanes `c1 ≠ c2` with
    `c1, c2 < 32` reading row `r`, their 4-byte shared-memory banks
    `((c * 4 + r * 128) / 4) % 32` are strictly distinct. -/
theorem colsum_s2_smem_red_bank_distinct (c1 c2 r : Nat)
    (hc1 : c1 < 32) (hc2 : c2 < 32) (hne : c1 ≠ c2) :
    ((c1 * 4 + r * 128) / 4) % 32 ≠ ((c2 * 4 + r * 128) / 4) % 32 := by
  omega

/-! ## 3. Abstract Multi-GPU (4-GPU) Sharded AllToAllV Partition Conservation Model -/

/-- Exact sum of a list of per-rank counts. -/
def listSum : List Nat → Nat
  | [] => 0
  | x :: xs => x + listSum xs

/-- Exclusive prefix offsets starting from `acc` (produces `cnts.length + 1` offsets). -/
def prefixOffsetsAux (acc : Nat) : List Nat → List Nat
  | [] => [acc]
  | c :: cs => acc :: prefixOffsetsAux (acc + c) cs

/-- Exclusive prefix offset table for AllToAllV rank counts `cnts`: `off[0] = 0`, `off[R] = listSum cnts`. -/
def prefixOffsets (cnts : List Nat) : List Nat :=
  prefixOffsetsAux 0 cnts

/-- `prefixOffsetsAux` has length `cnts.length + 1`. -/
theorem prefixOffsetsAux_length (acc : Nat) (cnts : List Nat) :
    (prefixOffsetsAux acc cnts).length = cnts.length + 1 := by
  induction cnts generalizing acc with
  | nil => rfl
  | cons c cs ih => simp [prefixOffsetsAux, ih]

/-- `prefixOffsets` has length `cnts.length + 1`. -/
theorem prefixOffsets_length (cnts : List Nat) :
    (prefixOffsets cnts).length = cnts.length + 1 :=
  prefixOffsetsAux_length 0 cnts

/-- Starting offset is always `0`. -/
theorem prefixOffsets_zero (cnts : List Nat) :
    (prefixOffsets cnts)[0]! = 0 := by
  cases cnts <;> rfl

/-- Auxiliary shift lemma: shifting the accumulator shifts every prefix offset by `d`. -/
theorem prefixOffsetsAux_shift (acc d : Nat) (cnts : List Nat) (i : Nat) (hi : i ≤ cnts.length) :
    (prefixOffsetsAux (acc + d) cnts)[i]! = (prefixOffsetsAux acc cnts)[i]! + d := by
  induction cnts generalizing acc i with
  | nil =>
    simp at hi
    subst hi
    rfl
  | cons c cs ih =>
    cases i with
    | zero => rfl
    | succ i =>
      simp only [prefixOffsetsAux, List.getElem!_cons_succ]
      have hassoc : acc + d + c = (acc + c) + d := by omega
      rw [hassoc]
      exact ih (acc + c) i (by simp at hi; omega)

/-- Step invariant: `off[r + 1] = off[r] + cnts[r]` for every valid rank `r < cnts.length`. -/
theorem prefixOffsets_step (cnts : List Nat) (r : Nat) (hr : r < cnts.length) :
    (prefixOffsets cnts)[r + 1]! = (prefixOffsets cnts)[r]! + cnts[r]! := by
  unfold prefixOffsets
  have aux : ∀ (acc : Nat) (cs : List Nat) (k : Nat), k < cs.length →
      (prefixOffsetsAux acc cs)[k + 1]! = (prefixOffsetsAux acc cs)[k]! + cs[k]! := by
    intro acc cs
    induction cs generalizing acc with
    | nil => intro k hk; simp at hk
    | cons c tl ih =>
      intro k hk
      cases k with
      | zero =>
        cases tl <;> simp [prefixOffsetsAux]
      | succ k =>
        simp only [prefixOffsetsAux, List.getElem!_cons_succ]
        exact ih (acc + c) k (by simp at hk; omega)
  exact aux 0 cnts r hr

/-- Exact conservation: the final exclusive prefix offset equals `listSum cnts`. -/
theorem prefixOffsets_last_eq_sum (cnts : List Nat) :
    (prefixOffsets cnts)[cnts.length]! = listSum cnts := by
  unfold prefixOffsets
  have aux : ∀ (acc : Nat) (cs : List Nat),
      (prefixOffsetsAux acc cs)[cs.length]! = acc + listSum cs := by
    intro acc cs
    induction cs generalizing acc with
    | nil => simp [prefixOffsetsAux, listSum]
    | cons c tl ih =>
      simp only [prefixOffsetsAux, listSum, List.length_cons, List.getElem!_cons_succ]
      rw [ih (acc + c)]
      omega
  have h := aux 0 cnts
  omega

/-- AllToAllV prefix offsets satisfy `CsrValid`, so every CSR theorem applies directly. -/
theorem allToAllV_is_csrValid (cnts : List Nat) :
    CsrValid (prefixOffsets cnts) (listSum cnts) := by
  refine ⟨?_, prefixOffsets_zero cnts, ?_, ?_⟩
  · rw [prefixOffsets_length]; omega
  · rw [prefixOffsets_length]
    simp only [Nat.add_sub_cancel]
    exact prefixOffsets_last_eq_sum cnts
  · intro i hi
    rw [prefixOffsets_length] at hi
    rw [prefixOffsets_step cnts i (by omega)]
    omega

/-- AllToAllV offsets are monotone: `r1 ≤ r2` implies `off[r1] ≤ off[r2]`. -/
theorem allToAllV_offsets_monotone (cnts : List Nat) (r1 r2 : Nat)
    (hle : r1 ≤ r2) (hr2 : r2 ≤ cnts.length) :
    (prefixOffsets cnts)[r1]! ≤ (prefixOffsets cnts)[r2]! := by
  have hlen : r2 < (prefixOffsets cnts).length := by rw [prefixOffsets_length]; omega
  exact csr_monotone (prefixOffsets cnts) (listSum cnts) (allToAllV_is_csrValid cnts) r1 r2 hle hlen

/-- Zero-OOB rank slice bounds: every rank's slice `[off[r], off[r] + cnt[r])` stays inside `[0, listSum cnts)`. -/
theorem allToAllV_slice_in_bounds (cnts : List Nat) (r : Nat) (hr : r < cnts.length) :
    (prefixOffsets cnts)[r]! + cnts[r]! ≤ listSum cnts := by
  rw [← prefixOffsets_step cnts r hr]
  have hlen : r + 1 < (prefixOffsets cnts).length := by rw [prefixOffsets_length]; omega
  exact csr_offset_le_nnz (prefixOffsets cnts) (listSum cnts) (allToAllV_is_csrValid cnts) (r + 1) hlen

/-- Pairwise disjointness: for distinct ranks `r1 < r2`, rank `r1`'s slice ends at or before rank `r2`'s start. -/
theorem allToAllV_slices_disjoint (cnts : List Nat) (r1 r2 : Nat)
    (hlt : r1 < r2) (hr2 : r2 < cnts.length) :
    (prefixOffsets cnts)[r1]! + cnts[r1]! ≤ (prefixOffsets cnts)[r2]! := by
  rw [← prefixOffsets_step cnts r1 (by omega)]
  exact allToAllV_offsets_monotone cnts (r1 + 1) r2 (by omega) (by omega)

/-- Covering & uniqueness: every element `idx < listSum cnts` belongs to a unique rank `r < cnts.length`. -/
theorem allToAllV_unique_owner (cnts : List Nat) (idx : Nat) (hidx : idx < listSum cnts) :
    ∃ r, r < cnts.length ∧
      (prefixOffsets cnts)[r]! ≤ idx ∧ idx < (prefixOffsets cnts)[r]! + cnts[r]! ∧
      ∀ r', r' < cnts.length →
        (prefixOffsets cnts)[r']! ≤ idx → idx < (prefixOffsets cnts)[r']! + cnts[r']! → r' = r := by
  have hex : ∀ (k : Nat), k ≤ cnts.length → idx < (prefixOffsets cnts)[k]! →
      ∃ r, r < k ∧ (prefixOffsets cnts)[r]! ≤ idx ∧ idx < (prefixOffsets cnts)[r]! + cnts[r]! := by
    intro k
    induction k with
    | zero =>
      intro _ hlt
      rw [prefixOffsets_zero] at hlt
      omega
    | succ k ih =>
      intro hk hlt
      rw [prefixOffsets_step cnts k (by omega)] at hlt
      by_cases hlo : (prefixOffsets cnts)[k]! ≤ idx
      · exact ⟨k, by omega, hlo, hlt⟩
      · have ⟨r, hrk, h1, h2⟩ := ih (by omega) (by omega)
        exact ⟨r, by omega, h1, h2⟩
  have hltLast : idx < (prefixOffsets cnts)[cnts.length]! := by
    rw [prefixOffsets_last_eq_sum]; exact hidx
  obtain ⟨r, hr, hlo, hhi⟩ := hex cnts.length (Nat.le_refl _) hltLast
  refine ⟨r, hr, hlo, hhi, ?_⟩
  intro r' hr' hlo' hhi'
  by_cases hEq : r' = r
  · exact hEq
  · by_cases hlt : r' < r
    · have hd := allToAllV_slices_disjoint cnts r' r hlt hr
      omega
    · have hgt : r < r' := by omega
      have hd := allToAllV_slices_disjoint cnts r r' hgt hr'
      omega

/-- 4-GPU AllToAllV specialization: explicit 4-rank offsets `[0, c0, c0+c1, c0+c1+c2, total]`
    satisfy exact conservation and pairwise disjointness. -/
theorem allToAllV_4gpu_conservation (c0 c1 c2 c3 : Nat) :
    prefixOffsets [c0, c1, c2, c3] =
      [0, c0, c0 + c1, c0 + c1 + c2, c0 + c1 + c2 + c3] ∧
    listSum [c0, c1, c2, c3] = c0 + c1 + c2 + c3 := by
  constructor
  · simp [prefixOffsets, prefixOffsetsAux]
  · simp [listSum]; omega

/-! ## 4. Two-Phase Hot-Reload FSM, Step-by-Step Commit Barrier & Abstract LRU Pool Safety

This section models the pure reload state machine (`lib/ml/serve_pool.aln`,
`lib/ml/recsys_serve_http.aln`), the non-atomic multi-worker commit window where individual
workers free old models (`worker-commit!` in `lib/ml/recsys_serve_cli.aln`) before all acks
arrive, and the abstract LRU bucket pool (`lib/ml/recsys_serve_pool.aln`) with explicit
retired-handle tracking. Runtime C/Alien IPC and daemon dispatch are outside this pure model;
the live per-model plan cache in `lib/ml/serve_quant.aln` (`get-or-compile-plan-key!`) is
grow-only and frees plans on model unload or rollback rather than LRU eviction. -/

/-- Two-phase atomic reload phases matching `ReloadTxn` in `lib/ml/serve_pool.aln`. -/
inductive ReloadPhase where
  | staging
  | draining
  | committing
  deriving DecidableEq, Repr

/-- Monotonic phase ordinal for forward reload progression (`staging < draining < committing`). -/
def reloadPhaseOrd : ReloadPhase → Nat
  | .staging => 0
  | .draining => 1
  | .committing => 2

/-- Pure model of `ReloadTxn` in `lib/ml/serve_pool.aln` (`failedMsg = ""` means no error). -/
structure ReloadTxn where
  phase : ReloadPhase
  targetVersion : Nat
  expectedIds : List Nat
  stagedOk : List Nat
  failedMsg : String
  committedOk : List Nat

/-- Checks whether every worker id in `need` is present in `got`. -/
def allPresent (need got : List Nat) : Bool :=
  need.all (fun x => got.contains x)

/-- Models `reload-begin` in `lib/ml/serve_pool.aln`. -/
def reloadBegin (targetVer : Nat) (expected : List Nat) : ReloadTxn :=
  { phase := .staging, targetVersion := targetVer, expectedIds := expected,
    stagedOk := [], failedMsg := "", committedOk := [] }

/-- Models `reload-record-stage-ok` in `lib/ml/serve_pool.aln`. -/
def reloadRecordStageOk (tx : ReloadTxn) (wid : Nat) : ReloadTxn :=
  if tx.phase != .staging || decide (tx.failedMsg.length > 0) ||
     !(tx.expectedIds.contains wid) || tx.stagedOk.contains wid then
    tx
  else
    { tx with stagedOk := wid :: tx.stagedOk }

/-- Models `reload-record-stage-err` in `lib/ml/serve_pool.aln`:
    first error wins, and empty `msg` fails closed to `"stage error"`. -/
def reloadRecordStageErr (tx : ReloadTxn) (msg : String) : ReloadTxn :=
  let eff := if msg.length > 0 then msg else "stage error"
  { tx with failedMsg := if tx.failedMsg.length > 0 then tx.failedMsg else eff }

/-- Models `reload-stage-complete-p` in `lib/ml/serve_pool.aln`. -/
def reloadStageComplete (tx : ReloadTxn) : Bool :=
  tx.phase == .staging && decide (tx.failedMsg.length == 0) &&
  !tx.expectedIds.isEmpty && allPresent tx.expectedIds tx.stagedOk

/-- Models `reload-enter-draining` in `lib/ml/serve_pool.aln`. -/
def reloadEnterDraining (tx : ReloadTxn) : ReloadTxn :=
  if reloadStageComplete tx then { tx with phase := .draining } else tx

/-- Models `reload-enter-committing` in `lib/ml/serve_pool.aln`. -/
def reloadEnterCommitting (tx : ReloadTxn) : ReloadTxn :=
  if tx.phase != .draining || decide (tx.failedMsg.length > 0) || tx.expectedIds.isEmpty then
    tx
  else
    { tx with phase := .committing, committedOk := [] }

/-- Models `reload-record-commit-ok` in `lib/ml/serve_pool.aln`. -/
def reloadRecordCommitOk (tx : ReloadTxn) (wid : Nat) : ReloadTxn :=
  if tx.phase != .committing || decide (tx.failedMsg.length > 0) ||
     !(tx.expectedIds.contains wid) || tx.committedOk.contains wid then
    tx
  else
    { tx with committedOk := wid :: tx.committedOk }

/-- Models `reload-commit-complete-p` in `lib/ml/serve_pool.aln`. -/
def reloadCommitComplete (tx : ReloadTxn) : Bool :=
  tx.phase == .committing && decide (tx.failedMsg.length == 0) &&
  !tx.expectedIds.isEmpty && allPresent tx.expectedIds tx.committedOk

/-- Models `reload-remove-expected` in `lib/ml/serve_pool.aln`, removing a crashed/failed worker
    from `expectedIds`, `stagedOk`, and `committedOk`. -/
def reloadRemoveExpected (tx : ReloadTxn) (wid : Nat) : ReloadTxn :=
  { tx with
    expectedIds := tx.expectedIds.filter (fun x => x != wid),
    stagedOk := tx.stagedOk.filter (fun x => x != wid),
    committedOk := tx.committedOk.filter (fun x => x != wid) }

/-- Worker status matching `WorkerSlot.status` in `lib/ml/serve_pool.aln`. -/
inductive WorkerStatus where
  | healthy
  | restarting
  | unhealthy
  deriving DecidableEq, Repr

/-- Worker slot model matching `WorkerSlot` in `lib/ml/serve_pool.aln`. -/
structure PoolWorker where
  wid : Nat
  status : WorkerStatus
  inflight : Nat
  maxInflight : Nat
  version : Nat

/-- Version uniformity predicate matching `pool-all-versions-match-p`:
    every dispatchable (`healthy`) worker serves version `v`. -/
def allVersionsEqual (ws : List PoolWorker) (v : Nat) : Prop :=
  ∀ w ∈ ws, w.status = .healthy → w.version = v

/-- Models `pool-update-worker-versions` in `lib/ml/serve_pool.aln`:
    updates `version` only for worker IDs in `committed`. -/
def poolUpdateWorkerVersions (ws : List PoolWorker) (committed : List Nat) (newVer : Nat) :
    List PoolWorker :=
  ws.map (fun w => if committed.contains w.wid then { w with version := newVer } else w)

/-- Models `sync-other-workers!` in `lib/ml/recsys_serve_http.aln` (`pool-mark-syncing`):
    marks every worker not in `committed` as `.restarting` (non-dispatchable) until synced. -/
def syncOtherWorkers (ws : List PoolWorker) (committed : List Nat) : List PoolWorker :=
  ws.map (fun w => if committed.contains w.wid then w else { w with status := .restarting, inflight := 0 })

/-- Models the post-barrier version publication step (`complete-reload-commit!` in
    `lib/ml/recsys_serve_http.aln`): publishes `targetVersion` only when `reloadCommitComplete tx`
    holds, updating committed workers and gating all non-committed workers into `.restarting` so
    zero mixed-version responses can be served. For the non-atomic per-worker commit window while
    acks are still in flight, see `CommitBarrierState` below. -/
def completeReloadCommit (ws : List PoolWorker) (tx : ReloadTxn) : List PoolWorker :=
  if reloadCommitComplete tx then
    syncOtherWorkers (poolUpdateWorkerVersions ws tx.committedOk tx.targetVersion) tx.committedOk
  else
    ws

/-- `reload-record-stage-err` always fails closed to a non-empty `failedMsg` (even on `""`). -/
theorem reload_stage_err_always_nonempty (tx : ReloadTxn) (msg : String) :
    (reloadRecordStageErr tx msg).failedMsg.length > 0 := by
  unfold reloadRecordStageErr
  dsimp only
  split
  · assumption
  · split
    · assumption
    · decide

/-- Stage errors immediately disable `reloadStageComplete` and block transition to `draining`. -/
theorem reload_stage_err_blocks_draining (tx : ReloadTxn) (herr : tx.failedMsg.length > 0) :
    reloadStageComplete tx = false ∧ (reloadEnterDraining tx).phase = tx.phase := by
  have hne : tx.failedMsg ≠ "" := by intro h; rw [h] at herr; exact absurd herr (by decide)
  simp [reloadStageComplete, reloadEnterDraining, hne]

/-- Any recorded error blocks transition to `committing` and disables `reloadCommitComplete`. -/
theorem reload_err_blocks_committing (tx : ReloadTxn) (herr : tx.failedMsg.length > 0) :
    (reloadEnterCommitting tx).phase = tx.phase ∧ reloadCommitComplete tx = false := by
  have hpos : decide (tx.failedMsg.length > 0) = true := decide_eq_true herr
  have hne : tx.failedMsg ≠ "" := by intro h; rw [h] at herr; exact absurd herr (by decide)
  simp [reloadEnterCommitting, reloadCommitComplete, hpos, hne]

/-- Forward reload transitions (`enterDraining`, `enterCommitting`) are phase-monotone. -/
theorem reload_phase_monotone_forward (tx : ReloadTxn) :
    reloadPhaseOrd tx.phase ≤ reloadPhaseOrd (reloadEnterDraining tx).phase ∧
    reloadPhaseOrd tx.phase ≤ reloadPhaseOrd (reloadEnterCommitting tx).phase := by
  refine ⟨?_, ?_⟩
  · unfold reloadEnterDraining
    split
    · rename_i h
      simp only [reloadStageComplete, Bool.and_eq_true, beq_iff_eq] at h
      simp [h.1.1.1, reloadPhaseOrd]
    · exact Nat.le_refl _
  · unfold reloadEnterCommitting
    split
    · exact Nat.le_refl _
    · rename_i h
      simp only [Bool.or_eq_true, bne_iff_ne, ne_eq, not_or, Decidable.not_not] at h
      simp [h.1.1, reloadPhaseOrd]

/-- `reload-remove-expected` strips a crashed/failed worker from `expectedIds`, `stagedOk`, and `committedOk`. -/
theorem reload_remove_expected_excludes_worker (tx : ReloadTxn) (wid : Nat) :
    wid ∉ (reloadRemoveExpected tx wid).expectedIds ∧
    wid ∉ (reloadRemoveExpected tx wid).stagedOk ∧
    wid ∉ (reloadRemoveExpected tx wid).committedOk := by
  unfold reloadRemoveExpected
  simp [List.mem_filter]

/-- `completeReloadCommit` guarantees zero mixed-version serving: every worker that remains
    `.healthy` after commit has `version = tx.targetVersion`, and every worker not in `tx.committedOk`
    is gated into `.restarting`. -/
theorem complete_reload_commit_zero_mixed_versions (ws : List PoolWorker) (tx : ReloadTxn)
    (hdone : reloadCommitComplete tx = true) :
    allVersionsEqual (completeReloadCommit ws tx) tx.targetVersion ∧
    ∀ w ∈ completeReloadCommit ws tx, tx.committedOk.contains w.wid = false → w.status = .restarting := by
  unfold allVersionsEqual completeReloadCommit syncOtherWorkers poolUpdateWorkerVersions
  simp only [hdone, ite_true]
  constructor
  · intro w hw hhealthy
    rw [List.mem_map] at hw
    obtain ⟨w1, hw1, rfl⟩ := hw
    rw [List.mem_map] at hw1
    obtain ⟨w0, _, rfl⟩ := hw1
    cases hc : tx.committedOk.contains w0.wid
    · simp only [hc, Bool.false_eq_true, ite_false] at hhealthy
      cases hhealthy
    · simp only [hc, ite_true]
  · intro w hw hnotc
    rw [List.mem_map] at hw
    obtain ⟨w1, hw1, rfl⟩ := hw
    rw [List.mem_map] at hw1
    obtain ⟨w0, _, rfl⟩ := hw1
    cases hc : tx.committedOk.contains w0.wid
    · simp only [hc, Bool.false_eq_true, ite_false]
    · simp only [hc, ite_true] at hnotc
      cases hnotc

/-- Incomplete or errored reloads never mutate pool worker versions or statuses. -/
theorem reload_incomplete_preserves_versions (ws : List PoolWorker) (tx : ReloadTxn)
    (hinc : reloadCommitComplete tx = false) :
    completeReloadCommit ws tx = ws := by
  unfold completeReloadCommit
  simp [hinc]

/-- `reloadRecordStageOk` is a strict no-op once an error is recorded or outside `staging`. -/
theorem reload_stage_ok_noop_on_fault (tx : ReloadTxn) (wid : Nat)
    (hfault : tx.phase ≠ .staging ∨ tx.failedMsg.length > 0) :
    reloadRecordStageOk tx wid = tx := by
  unfold reloadRecordStageOk
  cases hfault with
  | inl hph => simp [hph]
  | inr herr =>
    have hpos : decide (tx.failedMsg.length > 0) = true := decide_eq_true herr
    simp [hpos]

/-- `reloadRecordCommitOk` is a strict no-op once an error is recorded or outside `committing`. -/
theorem reload_commit_ok_noop_on_fault (tx : ReloadTxn) (wid : Nat)
    (hfault : tx.phase ≠ .committing ∨ tx.failedMsg.length > 0) :
    reloadRecordCommitOk tx wid = tx := by
  unfold reloadRecordCommitOk
  cases hfault with
  | inl hph => simp [hph]
  | inr herr =>
    have hpos : decide (tx.failedMsg.length > 0) = true := decide_eq_true herr
    simp [hpos]

/-- Abstract LRU bucket-pool entry modeling `ServePoolEntry` in `lib/ml/recsys_serve_pool.aln`
    (not the grow-only per-model plan cache in `lib/ml/serve_quant.aln`). -/
structure PoolEntry where
  bucket : Nat
  handle : Nat
  deriving DecidableEq

/-- Abstract `ServePool` LRU state model matching `lib/ml/recsys_serve_pool.aln`. -/
structure ServePoolState where
  entries : List PoolEntry
  maxEntries : Nat
  clock : Nat
  compileFailures : Nat

/-- Finds the owning bucket for `handle` in `es`, matching `find-handle-bucket`. -/
def findHandleBucket : List PoolEntry → Nat → Option Nat
  | [], _ => none
  | e :: es, h => if e.handle = h then some e.bucket else findHandleBucket es h

/-- Removes all entries for `bucket` from `es`. -/
def poolRemoveBucket : List PoolEntry → Nat → List PoolEntry
  | [], _ => []
  | e :: es, b => if e.bucket = b then poolRemoveBucket es b else e :: poolRemoveBucket es b

/-- Drops the last (LRU) entry from `es`, matching `drop-lru-tail`. -/
def poolDropLru : List PoolEntry → List PoolEntry
  | [] => []
  | [_] => []
  | e :: e2 :: rest => e :: poolDropLru (e2 :: rest)

/-- Bucket uniqueness invariant on `ServePool.entries`. -/
def uniqueBuckets : List PoolEntry → Prop
  | [] => True
  | e :: es => (∀ x ∈ es, x.bucket ≠ e.bucket) ∧ uniqueBuckets es

/-- Handle uniqueness invariant on `ServePool.entries` (double-free safety: no two distinct
    entries ever share a plan handle). -/
def uniqueHandles : List PoolEntry → Prop
  | [] => True
  | e :: es => (∀ x ∈ es, x.handle ≠ e.handle) ∧ uniqueHandles es

/-- Models `serve-pool-plan-admit` in `lib/ml/recsys_serve_pool.aln`, including the fail-closed
    rejection when `handle` is already cached under a different bucket. -/
def poolAdmitChecked (es : List PoolEntry) (maxEntries b h : Nat) : Option (List PoolEntry) :=
  if maxEntries = 0 || h = 0 then none
  else
    match findHandleBucket es h with
    | some ownerB =>
      if ownerB ≠ b then none
      else
        let entry : PoolEntry := ⟨b, h⟩
        if es.any (fun e => e.bucket == b) then some (entry :: poolRemoveBucket es b)
        else if es.length < maxEntries then some (entry :: es)
        else some (entry :: poolDropLru es)
    | none =>
      let entry : PoolEntry := ⟨b, h⟩
      if es.any (fun e => e.bucket == b) then some (entry :: poolRemoveBucket es b)
      else if es.length < maxEntries then some (entry :: es)
      else some (entry :: poolDropLru es)

/-- Models `serve-pool-record-compile-failure` in `lib/ml/recsys_serve_pool.aln`. -/
def servePoolRecordCompileFailure (st : ServePoolState) : ServePoolState :=
  { st with clock := st.clock + 1, compileFailures := st.compileFailures + 1 }

/-- Auxiliary lemma: `findHandleBucket` returning `none` implies no entry has handle `h`. -/
theorem findHandleBucket_none_iff (es : List PoolEntry) (h : Nat) :
    findHandleBucket es h = none ↔ ∀ x ∈ es, x.handle ≠ h := by
  induction es with
  | nil => simp [findHandleBucket]
  | cons e tl ih =>
    unfold findHandleBucket
    split
    · rename_i heq
      constructor
      · intro hcontr; cases hcontr
      · intro hall; exact absurd heq (hall e (List.Mem.head _))
    · rename_i hne
      rw [ih]
      constructor
      · intro hall x hx
        cases hx with
        | head => exact hne
        | tail _ htl => exact hall x htl
      · intro hall x hx
        exact hall x (List.Mem.tail _ hx)

/-- Auxiliary lemma: `findHandleBucket` returning `some ob` implies some entry in `es` has `(ob, h)`. -/
theorem findHandleBucket_some_mem (es : List PoolEntry) (h ob : Nat)
    (hf : findHandleBucket es h = some ob) :
    ∃ x ∈ es, x.handle = h ∧ x.bucket = ob := by
  induction es with
  | nil => simp [findHandleBucket] at hf
  | cons e tl ih =>
    unfold findHandleBucket at hf
    split at hf
    · rename_i heq
      injection hf with hEq
      subst hEq
      exact ⟨e, List.Mem.head _, heq, rfl⟩
    · obtain ⟨x, hx, hh, hb⟩ := ih hf
      exact ⟨x, List.Mem.tail _ hx, hh, hb⟩

/-- Auxiliary lemma: `poolRemoveBucket` never increases length. -/
theorem poolRemoveBucket_length_le (es : List PoolEntry) (b : Nat) :
    (poolRemoveBucket es b).length ≤ es.length := by
  induction es with
  | nil => simp [poolRemoveBucket]
  | cons e tl ih =>
    unfold poolRemoveBucket
    split
    · simp; omega
    · simp; omega

/-- Auxiliary lemma: if some entry in `es` has bucket `b`, `poolRemoveBucket` strictly decreases length. -/
theorem poolRemoveBucket_length_lt (es : List PoolEntry) (b : Nat)
    (hmem : es.any (fun e => e.bucket == b) = true) :
    (poolRemoveBucket es b).length < es.length := by
  induction es with
  | nil => simp at hmem
  | cons e tl ih =>
    simp only [List.any_cons, Bool.or_eq_true, beq_iff_eq] at hmem
    unfold poolRemoveBucket
    split
    · have hle := poolRemoveBucket_length_le tl b
      simp; omega
    · rename_i hne
      cases hmem with
      | inl heq => exact absurd heq hne
      | inr htl =>
        have hlt := ih htl
        simp; omega

/-- `poolDropLru` removes strictly 1 entry from any non-empty cache and preserves membership. -/
theorem serve_pool_drop_lru_removes_one (es : List PoolEntry) (hne : es ≠ []) :
    (poolDropLru es).length + 1 = es.length ∧ ∀ x ∈ poolDropLru es, x ∈ es := by
  match es with
  | [] => exact absurd rfl hne
  | [e] =>
    constructor
    · rfl
    · intro x hx; cases hx
  | e :: e2 :: rest =>
    have ih := serve_pool_drop_lru_removes_one (e2 :: rest) (by simp)
    constructor
    · simp only [poolDropLru, List.length_cons]
      have h1 := ih.1
      simp only [List.length_cons] at h1
      omega
    · intro x hx
      simp only [poolDropLru, List.mem_cons] at hx
      cases hx with
      | inl heq => subst heq; exact List.Mem.head _
      | inr htl => exact List.Mem.tail _ (ih.2 x htl)

/-- Auxiliary: `poolRemoveBucket` membership and bucket exclusion. -/
theorem poolRemoveBucket_mem (xs : List PoolEntry) (b : Nat) (x : PoolEntry)
    (hx : x ∈ poolRemoveBucket xs b) :
    x ∈ xs ∧ x.bucket ≠ b := by
  induction xs with
  | nil => cases hx
  | cons e tl ih =>
    unfold poolRemoveBucket at hx
    split at hx
    · have ⟨hm, hne⟩ := ih hx
      exact ⟨List.Mem.tail _ hm, hne⟩
    · rename_i hne_e
      cases hx with
      | head => exact ⟨List.Mem.head _, hne_e⟩
      | tail _ htl =>
        have ⟨hm, hne⟩ := ih htl
        exact ⟨List.Mem.tail _ hm, hne⟩

/-- Auxiliary: `poolRemoveBucket` preserves `uniqueBuckets` and `uniqueHandles`. -/
theorem poolRemoveBucket_preserves_uniques (xs : List PoolEntry) (b : Nat) :
    (uniqueBuckets xs → uniqueBuckets (poolRemoveBucket xs b)) ∧
    (uniqueHandles xs → uniqueHandles (poolRemoveBucket xs b)) := by
  induction xs with
  | nil => exact ⟨fun _ => trivial, fun _ => trivial⟩
  | cons e tl ih =>
    constructor
    · intro ⟨hno, hutl⟩
      unfold poolRemoveBucket
      split
      · exact ih.1 hutl
      · refine ⟨?_, ih.1 hutl⟩
        intro x hx
        exact hno x (poolRemoveBucket_mem tl b x hx).1
    · intro ⟨hno, hutl⟩
      unfold poolRemoveBucket
      split
      · exact ih.2 hutl
      · refine ⟨?_, ih.2 hutl⟩
        intro x hx
        exact hno x (poolRemoveBucket_mem tl b x hx).1

/-- Auxiliary: `poolDropLru` preserves `uniqueBuckets` and `uniqueHandles`. -/
theorem poolDropLru_preserves_uniques (xs : List PoolEntry) :
    (uniqueBuckets xs → uniqueBuckets (poolDropLru xs)) ∧
    (uniqueHandles xs → uniqueHandles (poolDropLru xs)) := by
  match xs with
  | [] => exact ⟨fun _ => trivial, fun _ => trivial⟩
  | [_] => exact ⟨fun _ => trivial, fun _ => trivial⟩
  | e :: e2 :: rest =>
    have ih := poolDropLru_preserves_uniques (e2 :: rest)
    constructor
    · intro ⟨hno, hutl⟩
      refine ⟨?_, ih.1 hutl⟩
      intro x hx
      exact hno x ((serve_pool_drop_lru_removes_one (e2 :: rest) (by simp)).2 x hx)
    · intro ⟨hno, hutl⟩
      refine ⟨?_, ih.2 hutl⟩
      intro x hx
      exact hno x ((serve_pool_drop_lru_removes_one (e2 :: rest) (by simp)).2 x hx)

/-- Auxiliary: under `uniqueHandles`, any two entries in `es` with the same handle are equal. -/
theorem uniqueHandles_eq_of_handle (es : List PoolEntry) (hunqH : uniqueHandles es)
    (x y : PoolEntry) (hx : x ∈ es) (hy : y ∈ es) (heq : x.handle = y.handle) :
    x = y := by
  induction es with
  | nil => cases hx
  | cons a tl ih =>
    obtain ⟨hno, hutl⟩ := hunqH
    cases hx with
    | head =>
      cases hy with
      | head => rfl
      | tail _ hytl => exact absurd heq.symm (hno y hytl)
    | tail _ hxtl =>
      cases hy with
      | head => exact absurd heq (hno x hxtl)
      | tail _ hytl => exact ih hutl hxtl hytl

/-- `serve-pool-plan-admit` rejects any attempt to cache a live handle under a different bucket
    (assuming `uniqueHandles`), preventing double-free aliasing across buckets. -/
theorem serve_pool_admit_rejects_dup_handle_other_bucket (es : List PoolEntry) (maxEntries b h : Nat)
    (hunqH : uniqueHandles es) (e : PoolEntry) (he : e ∈ es) (hh : e.handle = h) (hb : e.bucket ≠ b) :
    poolAdmitChecked es maxEntries b h = none := by
  unfold poolAdmitChecked
  split
  · rfl
  · cases hf : findHandleBucket es h with
    | none =>
      exact absurd hh ((findHandleBucket_none_iff es h).mp hf e he)
    | some ob =>
      obtain ⟨x, hx, xh, xb⟩ := findHandleBucket_some_mem es h ob hf
      have hsame : x = e := uniqueHandles_eq_of_handle es hunqH x e hx he (xh.trans hh.symm)
      subst hsame
      have hne : ob ≠ b := by rw [← xb]; exact hb
      simp [hne]

/-- `serve-pool-plan-admit` preserves the LRU capacity invariant `entries.length ≤ maxEntries`. -/
theorem serve_pool_admit_length_bound (es es' : List PoolEntry) (maxEntries b h : Nat)
    (hle : es.length ≤ maxEntries)
    (hadmit : poolAdmitChecked es maxEntries b h = some es') :
    es'.length ≤ maxEntries := by
  have hstep : ∀ (r : List PoolEntry),
      (if es.any (fun e => e.bucket == b) then (⟨b, h⟩ : PoolEntry) :: poolRemoveBucket es b
       else if es.length < maxEntries then ⟨b, h⟩ :: es
       else ⟨b, h⟩ :: poolDropLru es) = r →
      1 ≤ maxEntries → r.length ≤ maxEntries := by
    intro r hr hcap
    subst hr
    split
    · rename_i hany
      have hlt := poolRemoveBucket_length_lt es b hany
      simp; omega
    · split
      · rename_i hlt; simp; omega
      · rename_i hge
        have hne : es ≠ [] := by intro hnil; subst hnil; simp at hge; omega
        have hdrop := (serve_pool_drop_lru_removes_one es hne).1
        simp; omega
  unfold poolAdmitChecked at hadmit
  split at hadmit
  · cases hadmit
  · rename_i hok
    have hcap : 1 ≤ maxEntries := by
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hok
      omega
    cases hf : findHandleBucket es h with
    | none =>
      simp only [hf] at hadmit
      split at hadmit
      · injection hadmit with hEq; subst hEq; exact hstep _ (by simp [*]) hcap
      · split at hadmit
        · injection hadmit with hEq; subst hEq; exact hstep _ (by simp [*]) hcap
        · injection hadmit with hEq; subst hEq; exact hstep _ (by simp [*]) hcap
    | some ob =>
      simp only [hf] at hadmit
      split at hadmit
      · cases hadmit
      · split at hadmit
        · injection hadmit with hEq; subst hEq; exact hstep _ (by simp [*]) hcap
        · split at hadmit
          · injection hadmit with hEq; subst hEq; exact hstep _ (by simp [*]) hcap
          · injection hadmit with hEq; subst hEq; exact hstep _ (by simp [*]) hcap

/-- `serve-pool-plan-admit` preserves both bucket uniqueness AND handle uniqueness (double-free safety:
    no two distinct cached buckets ever share a plan handle). -/
theorem serve_pool_admit_preserves_unique_buckets_and_handles (es es' : List PoolEntry)
    (maxEntries b h : Nat) (huniqB : uniqueBuckets es) (huniqH : uniqueHandles es)
    (hadmit : poolAdmitChecked es maxEntries b h = some es') :
    uniqueBuckets es' ∧ uniqueHandles es' := by
  have huniq_step : ∀ (hno_other_h : ∀ x ∈ es, x.handle = h → x.bucket = b),
      let r := if es.any (fun e => e.bucket == b) then (⟨b, h⟩ : PoolEntry) :: poolRemoveBucket es b
               else if es.length < maxEntries then ⟨b, h⟩ :: es
               else ⟨b, h⟩ :: poolDropLru es
      uniqueBuckets r ∧ uniqueHandles r := by
    intro hno_other_h
    dsimp only
    split
    · constructor
      · refine ⟨fun x hx => (poolRemoveBucket_mem es b x hx).2, (poolRemoveBucket_preserves_uniques es b).1 huniqB⟩
      · refine ⟨?_, (poolRemoveBucket_preserves_uniques es b).2 huniqH⟩
        intro x hx heq
        have ⟨hm, hnb⟩ := poolRemoveBucket_mem es b x hx
        exact hnb (hno_other_h x hm heq)
    · rename_i hnoany
      have hnotb : ∀ x ∈ es, x.bucket ≠ b := by
        intro x hx heq
        have h1 : es.any (fun e => e.bucket == b) = true :=
          List.any_eq_true.mpr ⟨x, hx, beq_iff_eq.mpr heq⟩
        exact hnoany h1
      have hnoth : ∀ x ∈ es, x.handle ≠ h := by
        intro x hx heq
        exact hnotb x hx (hno_other_h x hx heq)
      split
      · exact ⟨⟨hnotb, huniqB⟩, ⟨hnoth, huniqH⟩⟩
      · constructor
        · refine ⟨?_, (poolDropLru_preserves_uniques es).1 huniqB⟩
          intro x hx
          cases es with
          | nil => cases hx
          | cons e tl => exact hnotb x ((serve_pool_drop_lru_removes_one (e :: tl) (by simp)).2 x hx)
        · refine ⟨?_, (poolDropLru_preserves_uniques es).2 huniqH⟩
          intro x hx
          cases es with
          | nil => cases hx
          | cons e tl => exact hnoth x ((serve_pool_drop_lru_removes_one (e :: tl) (by simp)).2 x hx)
  unfold poolAdmitChecked at hadmit
  split at hadmit
  · cases hadmit
  · cases hf : findHandleBucket es h with
    | none =>
      have hnone := (findHandleBucket_none_iff es h).mp hf
      have hno_other : ∀ x ∈ es, x.handle = h → x.bucket = b := fun x hx heq => absurd heq (hnone x hx)
      have hres := huniq_step hno_other
      simp only [hf] at hadmit
      split at hadmit
      · injection hadmit with hEq; subst hEq; simpa [*] using hres
      · split at hadmit
        · injection hadmit with hEq; subst hEq; simpa [*] using hres
        · injection hadmit with hEq; subst hEq; simpa [*] using hres
    | some ob =>
      simp only [hf] at hadmit
      split at hadmit
      · cases hadmit
      · rename_i hne_ob
        have hob : ob = b := Classical.byContradiction hne_ob
        subst hob
        obtain ⟨x0, hx0, hxh, hxb⟩ := findHandleBucket_some_mem es h ob hf
        have hno_other : ∀ x ∈ es, x.handle = h → x.bucket = ob := by
          intro x hx heq
          have hsame : x = x0 := uniqueHandles_eq_of_handle es huniqH x x0 hx hx0 (heq.trans hxh.symm)
          subst hsame
          exact hxb
        have hres := huniq_step hno_other
        split at hadmit
        · injection hadmit with hEq; subst hEq; simpa [*] using hres
        · split at hadmit
          · injection hadmit with hEq; subst hEq; simpa [*] using hres
          · injection hadmit with hEq; subst hEq; simpa [*] using hres

/-- `serve-pool-record-compile-failure` increments `compileFailures` and `clock` while preserving
    `entries`, `maxEntries`, `uniqueBuckets`, and `uniqueHandles` for rollback safety. -/
theorem serve_pool_compile_failure_state_safety (st : ServePoolState)
    (huniqB : uniqueBuckets st.entries) (huniqH : uniqueHandles st.entries) :
    let st' := servePoolRecordCompileFailure st
    st'.entries = st.entries ∧
    st'.maxEntries = st.maxEntries ∧
    st'.compileFailures = st.compileFailures + 1 ∧
    st'.clock = st.clock + 1 ∧
    uniqueBuckets st'.entries ∧
    uniqueHandles st'.entries :=
  ⟨rfl, rfl, rfl, rfl, huniqB, huniqH⟩

/-- Exact sum of per-worker inflights matching `pool-total-inflight` in `lib/ml/serve_pool.aln`. -/
def poolTotalInflight : List PoolWorker → Nat
  | [] => 0
  | w :: ws => w.inflight + poolTotalInflight ws

/-- Models `pool-select-worker` increment at index `idx` when `.healthy` and below `maxInflight`. -/
def poolSelectAt : List PoolWorker → Nat → Option (List PoolWorker)
  | [], _ => none
  | w :: ws, 0 =>
    if (w.status == .healthy) && decide (w.inflight < w.maxInflight) then
      some ({ w with inflight := w.inflight + 1 } :: ws)
    else
      none
  | w :: ws, idx + 1 =>
    match poolSelectAt ws idx with
    | none => none
    | some ws' => some (w :: ws')

/-- Models `pool-release-worker` decrement at index `idx`, bounded below by 0. -/
def poolReleaseAt : List PoolWorker → Nat → List PoolWorker
  | [], _ => []
  | w :: ws, 0 => { w with inflight := w.inflight - 1 } :: ws
  | w :: ws, idx + 1 => w :: poolReleaseAt ws idx

/-- Any worker that is not `.healthy` (such as `.restarting` after `syncOtherWorkers`)
    can never be selected to serve requests until recovered. -/
theorem non_healthy_worker_cannot_be_selected (ws : List PoolWorker) (idx : Nat)
    (hidx : idx < ws.length) (hnot : (ws[idx]'hidx).status ≠ .healthy) :
    poolSelectAt ws idx = none := by
  induction ws generalizing idx with
  | nil => simp at hidx
  | cons w tl ih =>
    cases idx with
    | zero =>
      simp only [List.getElem_cons_zero] at hnot
      simp [poolSelectAt, hnot]
    | succ idx =>
      simp only [List.getElem_cons_succ] at hnot
      have hrec := ih idx (by simp at hidx; omega) hnot
      simp [poolSelectAt, hrec]

/-- Selecting a worker increments total inflight by strictly 1 and preserves every worker's capacity bound. -/
theorem worker_select_inflight_accounting (ws ws' : List PoolWorker) (idx : Nat)
    (hsel : poolSelectAt ws idx = some ws') :
    poolTotalInflight ws' = poolTotalInflight ws + 1 ∧
    ws'.length = ws.length ∧
    ((∀ w ∈ ws, w.inflight ≤ w.maxInflight) → (∀ w ∈ ws', w.inflight ≤ w.maxInflight)) := by
  induction ws generalizing ws' idx with
  | nil => simp [poolSelectAt] at hsel
  | cons w tl ih =>
    cases idx with
    | zero =>
      simp only [poolSelectAt] at hsel
      split at hsel
      · rename_i hok
        injection hsel with hEq
        subst hEq
        simp only [Bool.and_eq_true, beq_iff_eq, decide_eq_true_eq] at hok
        refine ⟨?_, ?_, ?_⟩
        · simp [poolTotalInflight]; omega
        · rfl
        · intro hall x hx
          cases hx with
          | head => simp; omega
          | tail _ htl => exact hall x (List.Mem.tail _ htl)
      · cases hsel
    | succ idx =>
      simp only [poolSelectAt] at hsel
      cases hrec : poolSelectAt tl idx with
      | none => simp [hrec] at hsel
      | some tl' =>
        simp [hrec] at hsel
        subst hsel
        have ⟨htot, hlen, hcap⟩ := ih tl' idx hrec
        refine ⟨?_, ?_, ?_⟩
        · simp [poolTotalInflight, htot]; omega
        · simp [hlen]
        · intro hall x hx
          cases hx with
          | head => exact hall w (List.Mem.head _)
          | tail _ htl =>
            exact hcap (fun y hy => hall y (List.Mem.tail _ hy)) x htl

/-- Selecting then releasing the same worker restores exact `poolTotalInflight` conservation. -/
theorem worker_select_then_release_conserves_inflight (ws ws' : List PoolWorker) (idx : Nat)
    (hsel : poolSelectAt ws idx = some ws') :
    poolTotalInflight (poolReleaseAt ws' idx) = poolTotalInflight ws := by
  induction ws generalizing ws' idx with
  | nil => simp [poolSelectAt] at hsel
  | cons w tl ih =>
    cases idx with
    | zero =>
      simp only [poolSelectAt] at hsel
      split at hsel
      · injection hsel with hEq
        subst hEq
        simp [poolReleaseAt, poolTotalInflight]
      · cases hsel
    | succ idx =>
      simp only [poolSelectAt] at hsel
      cases hrec : poolSelectAt tl idx with
      | none => simp [hrec] at hsel
      | some tl' =>
        simp [hrec] at hsel
        subst hsel
        simp only [poolReleaseAt, poolTotalInflight]
        rw [ih tl' idx hrec]

/-! ### Step-by-Step Multi-Worker Commit Barrier & Retired-Handle Tracking -/

/-- Step-by-step coordinator/worker commit-barrier state modeling the non-atomic commit window
    where `worker-commit!` (`lib/ml/recsys_serve_cli.aln`) frees a worker's old model handle
    while other workers' commit acknowledgments are still outstanding. -/
structure CommitBarrierState where
  tx : ReloadTxn
  dispatchOpen : Bool
  activeGen : Nat
  oldHandles : List (Nat × Nat)
  retiredOldHandles : List Nat
  retiredWorkers : List Nat

/-- Looks up the pre-commit old model handle owned by worker `wid`. -/
def lookupWorkerHandle : List (Nat × Nat) → Nat → Option Nat
  | [], _ => none
  | (w, h) :: rest, wid => if w = wid then some h else lookupWorkerHandle rest wid

/-- Initializes a commit barrier after draining completes: coordinator dispatch is fenced
    (`dispatchOpen = false`) and zero old handles have been retired yet. -/
def commitBarrierInit (oldGen newGen : Nat) (workerHandles : List (Nat × Nat)) :
    CommitBarrierState :=
  { tx := { phase := .committing,
            targetVersion := newGen,
            expectedIds := workerHandles.map Prod.fst,
            stagedOk := workerHandles.map Prod.fst,
            failedMsg := "",
            committedOk := [] },
    dispatchOpen := false,
    activeGen := oldGen,
    oldHandles := workerHandles,
    retiredOldHandles := [],
    retiredWorkers := [] }

/-- Models one worker executing `worker-commit!`: frees its old model handle once and records
    `commit-ok` (and permanent retirement history in `retiredWorkers`) while coordinator dispatch
    stays strictly fenced (`dispatchOpen = false`). -/
def commitBarrierWorkerAck (st : CommitBarrierState) (wid : Nat) : CommitBarrierState :=
  if st.tx.phase != .committing || decide (st.tx.failedMsg.length > 0) ||
     !(st.tx.expectedIds.contains wid) || st.tx.committedOk.contains wid ||
     st.retiredWorkers.contains wid then
    st
  else
    let tx' := reloadRecordCommitOk st.tx wid
    let retired' :=
      match lookupWorkerHandle st.oldHandles wid with
      | some h => h :: st.retiredOldHandles
      | none => st.retiredOldHandles
    { st with tx := tx', dispatchOpen := false, retiredOldHandles := retired',
              retiredWorkers := wid :: st.retiredWorkers }

/-- Models excluding a faulted worker during commit (`reload-remove-expected`): removes `wid`
    from `tx.{expectedIds, stagedOk, committedOk}` while preserving `retiredWorkers` and
    `retiredOldHandles` history and keeping dispatch fenced. -/
def commitBarrierExcludeWorker (st : CommitBarrierState) (wid : Nat) : CommitBarrierState :=
  { st with tx := reloadRemoveExpected st.tx wid, dispatchOpen := false }

/-- Reopens coordinator dispatch on `tx.targetVersion` if and only if every non-excluded
    expected worker has acknowledged commit (`reloadCommitComplete st.tx = true`). -/
def commitBarrierFinalize (st : CommitBarrierState) : CommitBarrierState :=
  if reloadCommitComplete st.tx then
    { st with dispatchOpen := true, activeGen := st.tx.targetVersion }
  else
    { st with dispatchOpen := false }

/-- Coordinator dispatch gate: a worker can be selected only when `st.dispatchOpen = true`. -/
def barrierDispatchAttempt (st : CommitBarrierState) (ws : List PoolWorker) (idx : Nat) :
    Option (List PoolWorker) :=
  if st.dispatchOpen then poolSelectAt ws idx else none

/-- Safety invariant for `CommitBarrierState`:
    1. Pre-commit `(wid, oldHandle)` assignments have unique worker IDs and unique handles.
    2. `retiredOldHandles` has no duplicates (zero double-free).
    3. Every worker currently recorded in `tx.committedOk` is recorded in `retiredWorkers`.
    4. Every retired handle came from a worker recorded in `retiredWorkers` (preserved even if
       that worker is later excluded from `tx.committedOk` via `commitBarrierExcludeWorker`).
    5. Every worker in `retiredWorkers` with an entry in `oldHandles` has retired its handle.
    6. `dispatchOpen = true` implies `reloadCommitComplete st.tx = true` and `activeGen = targetVersion`. -/
def CommitBarrierInv (st : CommitBarrierState) : Prop :=
  (st.oldHandles.map Prod.fst).Nodup ∧
  (st.oldHandles.map Prod.snd).Nodup ∧
  st.retiredOldHandles.Nodup ∧
  (∀ w ∈ st.tx.committedOk, w ∈ st.retiredWorkers) ∧
  (∀ h ∈ st.retiredOldHandles, ∃ wid, (wid, h) ∈ st.oldHandles ∧ wid ∈ st.retiredWorkers) ∧
  (∀ wid h, (wid, h) ∈ st.oldHandles → wid ∈ st.retiredWorkers → h ∈ st.retiredOldHandles) ∧
  (st.dispatchOpen = true → reloadCommitComplete st.tx = true ∧ st.activeGen = st.tx.targetVersion)

/-- Auxiliary: if `lookupWorkerHandle` returns `some h`, then `(wid, h)` is in the association list. -/
theorem lookupWorkerHandle_some_mem (hs : List (Nat × Nat)) (wid h : Nat)
    (hl : lookupWorkerHandle hs wid = some h) :
    (wid, h) ∈ hs := by
  induction hs with
  | nil => simp [lookupWorkerHandle] at hl
  | cons p tl ih =>
    rcases p with ⟨w, h0⟩
    unfold lookupWorkerHandle at hl
    split at hl
    · rename_i heq
      injection hl with hh
      subst heq; subst hh
      exact List.Mem.head _
    · exact List.Mem.tail _ (ih hl)

/-- Auxiliary: when `(hs.map Prod.snd).Nodup` holds, distinct entries cannot share a handle. -/
theorem pair_handle_unique_of_nodup (hs : List (Nat × Nat)) (hnd : (hs.map Prod.snd).Nodup)
    (w1 w2 h : Nat) (h1 : (w1, h) ∈ hs) (h2 : (w2, h) ∈ hs) :
    w1 = w2 := by
  induction hs with
  | nil => cases h1
  | cons p tl ih =>
    rcases p with ⟨w0, h0⟩
    simp only [List.map_cons, List.nodup_cons] at hnd
    obtain ⟨hno, hndtl⟩ := hnd
    cases h1 with
    | head =>
      cases h2 with
      | head => rfl
      | tail _ h2tl =>
        have hmem : h ∈ tl.map Prod.snd := List.mem_map.mpr ⟨(w2, h), h2tl, rfl⟩
        exact absurd hmem hno
    | tail _ h1tl =>
      cases h2 with
      | head =>
        have hmem : h ∈ tl.map Prod.snd := List.mem_map.mpr ⟨(w1, h), h1tl, rfl⟩
        exact absurd hmem hno
      | tail _ h2tl => exact ih hndtl h1tl h2tl

/-- Auxiliary: when `(hs.map Prod.fst).Nodup` holds, `lookupWorkerHandle` returns the unique handle
    for any `(wid, h) ∈ hs`. -/
theorem lookupWorkerHandle_of_mem_nodup (hs : List (Nat × Nat)) (hnd : (hs.map Prod.fst).Nodup)
    (wid h : Nat) (hmem : (wid, h) ∈ hs) :
    lookupWorkerHandle hs wid = some h := by
  induction hs with
  | nil => cases hmem
  | cons p tl ih =>
    rcases p with ⟨w0, h0⟩
    simp only [List.map_cons, List.nodup_cons] at hnd
    obtain ⟨hno, hndtl⟩ := hnd
    unfold lookupWorkerHandle
    cases hmem with
    | head => simp
    | tail _ htl =>
      have hne : w0 ≠ wid := by
        intro heq
        subst heq
        exact hno (List.mem_map.mpr ⟨(w0, h), htl, rfl⟩)
      simp [hne, ih hndtl htl]

/-- `commitBarrierInit` establishes `CommitBarrierInv` with dispatch fenced and zero retired handles. -/
theorem commit_barrier_init_valid (oldGen newGen : Nat) (workerHandles : List (Nat × Nat))
    (hndW : (workerHandles.map Prod.fst).Nodup) (hndH : (workerHandles.map Prod.snd).Nodup) :
    let st := commitBarrierInit oldGen newGen workerHandles
    CommitBarrierInv st ∧ st.dispatchOpen = false ∧ st.retiredOldHandles = [] := by
  refine ⟨⟨hndW, hndH, List.nodup_nil, ?_, ?_, ?_, ?_⟩, rfl, rfl⟩
  · intro w hw; cases hw
  · intro h hh; cases hh
  · intro wid h _ hmem; cases hmem
  · intro hopen; cases hopen

/-- Whenever ANY expected worker commit ack is still outstanding, `reloadCommitComplete` is `false`,
    coordinator dispatch is strictly fenced (`dispatchOpen = false`, `barrierDispatchAttempt = none`),
    and `commitBarrierFinalize` keeps dispatch closed. -/
theorem commit_barrier_fenced_while_ack_outstanding (st : CommitBarrierState)
    (ws : List PoolWorker) (idx wid : Nat)
    (hinv : CommitBarrierInv st)
    (hexp : wid ∈ st.tx.expectedIds) (hpending : wid ∉ st.tx.committedOk) :
    reloadCommitComplete st.tx = false ∧
    st.dispatchOpen = false ∧
    barrierDispatchAttempt st ws idx = none ∧
    (commitBarrierFinalize st).dispatchOpen = false := by
  have hall_false : allPresent st.tx.expectedIds st.tx.committedOk = false := by
    unfold allPresent
    cases h : st.tx.expectedIds.all (fun x => st.tx.committedOk.contains x) with
    | false => rfl
    | true =>
      have hc := List.all_eq_true.mp h wid hexp
      exact absurd (List.contains_iff_mem.mp hc) hpending
  have hcomp : reloadCommitComplete st.tx = false := by
    unfold reloadCommitComplete
    simp [hall_false]
  have hclosed : st.dispatchOpen = false := by
    cases hd : st.dispatchOpen with
    | false => rfl
    | true =>
      have hc := (hinv.2.2.2.2.2.2 hd).1
      rw [hcomp] at hc
      cases hc
  refine ⟨hcomp, hclosed, ?_, ?_⟩
  · simp [barrierDispatchAttempt, hclosed]
  · simp [commitBarrierFinalize, hcomp]

/-- Duplicate commit acks from an already-committed worker are strict no-ops (zero double-free). -/
theorem commit_barrier_duplicate_ack_noop (st : CommitBarrierState) (wid : Nat)
    (hdup : wid ∈ st.tx.committedOk) :
    commitBarrierWorkerAck st wid = st := by
  unfold commitBarrierWorkerAck
  simp [hdup]

/-- Every `commitBarrierWorkerAck` step during a fenced commit (`st.dispatchOpen = false`)
    preserves `CommitBarrierInv`, keeps `retiredOldHandles` strictly duplicate-free
    (at-most-once retirement, zero double-free), and keeps coordinator dispatch fenced. -/
theorem commit_barrier_worker_ack_preserves_inv (st : CommitBarrierState) (wid : Nat)
    (hinv : CommitBarrierInv st) (hfenced : st.dispatchOpen = false) :
    let st' := commitBarrierWorkerAck st wid
    CommitBarrierInv st' ∧ st'.retiredOldHandles.Nodup ∧ st'.dispatchOpen = false := by
  obtain ⟨hndW, hndH, hndR, hcom_sub, hret_imp, hret_all, hdisp⟩ := hinv
  unfold commitBarrierWorkerAck
  split
  · exact ⟨⟨hndW, hndH, hndR, hcom_sub, hret_imp, hret_all, hdisp⟩, hndR, hfenced⟩
  · rename_i hok
    have hnot_cond :
        st.tx.phase = .committing ∧
        ¬(st.tx.failedMsg.length > 0) ∧
        st.tx.expectedIds.contains wid = true ∧
        st.tx.committedOk.contains wid = false ∧
        st.retiredWorkers.contains wid = false := by
      simp only [Bool.or_eq_true, bne_iff_ne, ne_eq, decide_eq_true_eq, Bool.not_eq_true',
                 not_or, Decidable.not_not] at hok
      refine ⟨hok.1.1.1.1, hok.1.1.1.2, ?_, ?_, ?_⟩
      · cases hc : st.tx.expectedIds.contains wid <;> simp_all
      · cases hc : st.tx.committedOk.contains wid <;> simp_all
      · cases hc : st.retiredWorkers.contains wid <;> simp_all
    have hwid_exp : wid ∈ st.tx.expectedIds := List.contains_iff_mem.mp hnot_cond.2.2.1
    have hwid_not_com : wid ∉ st.tx.committedOk := by
      intro hm
      have hc := List.contains_iff_mem.mpr hm
      rw [hnot_cond.2.2.2.1] at hc
      cases hc
    have hwid_not_ret : wid ∉ st.retiredWorkers := by
      intro hm
      have hc := List.contains_iff_mem.mpr hm
      rw [hnot_cond.2.2.2.2] at hc
      cases hc
    have htx_eq : reloadRecordCommitOk st.tx wid = { st.tx with committedOk := wid :: st.tx.committedOk } := by
      unfold reloadRecordCommitOk
      have hph : (st.tx.phase != .committing) = false := by simp [hnot_cond.1]
      have hfm : decide (st.tx.failedMsg.length > 0) = false := decide_eq_false hnot_cond.2.1
      simp [hph, hfm, hwid_exp, hwid_not_com]
    cases hl : lookupWorkerHandle st.oldHandles wid with
    | none =>
      refine ⟨⟨hndW, hndH, hndR, ?_, ?_, ?_, ?_⟩, hndR, rfl⟩
      · intro w hw
        rw [htx_eq] at hw
        cases hw with
        | head => exact List.Mem.head _
        | tail _ htl => exact List.Mem.tail _ (hcom_sub w htl)
      · intro h hh
        obtain ⟨w0, hw0, hr0⟩ := hret_imp h hh
        exact ⟨w0, hw0, List.Mem.tail _ hr0⟩
      · intro w0 h0 hw0 hr0
        cases hr0 with
        | head =>
          have hsome := lookupWorkerHandle_of_mem_nodup st.oldHandles hndW wid h0 hw0
          rw [hl] at hsome
          cases hsome
        | tail _ htl => exact hret_all w0 h0 hw0 htl
      · intro hopen; cases hopen
    | some hnew =>
      have hmem_pair : (wid, hnew) ∈ st.oldHandles := lookupWorkerHandle_some_mem st.oldHandles wid hnew hl
      have hnew_not_ret : hnew ∉ st.retiredOldHandles := by
        intro hmem
        obtain ⟨w0, hw0, hr0⟩ := hret_imp hnew hmem
        have hweq : w0 = wid := pair_handle_unique_of_nodup st.oldHandles hndH w0 wid hnew hw0 hmem_pair
        subst hweq
        exact hwid_not_ret hr0
      have hndR' : (hnew :: st.retiredOldHandles).Nodup := List.nodup_cons.mpr ⟨hnew_not_ret, hndR⟩
      refine ⟨⟨hndW, hndH, hndR', ?_, ?_, ?_, ?_⟩, hndR', rfl⟩
      · intro w hw
        rw [htx_eq] at hw
        cases hw with
        | head => exact List.Mem.head _
        | tail _ htl => exact List.Mem.tail _ (hcom_sub w htl)
      · intro h hh
        cases hh with
        | head => exact ⟨wid, hmem_pair, List.Mem.head _⟩
        | tail _ htl =>
          obtain ⟨w0, hw0, hr0⟩ := hret_imp h htl
          exact ⟨w0, hw0, List.Mem.tail _ hr0⟩
      · intro w0 h0 hw0 hr0
        cases hr0 with
        | head =>
          have hsome := lookupWorkerHandle_of_mem_nodup st.oldHandles hndW wid h0 hw0
          rw [hl] at hsome
          injection hsome with hh
          subst hh
          exact List.Mem.head _
        | tail _ htl => exact List.Mem.tail _ (hret_all w0 h0 hw0 htl)
      · intro hopen; cases hopen

/-- Excluding a faulted worker (`commitBarrierExcludeWorker`), even one that already committed
    and retired its old handle, preserves `CommitBarrierInv`, keeps `retiredOldHandles` strictly
    duplicate-free, and keeps coordinator dispatch fenced (`dispatchOpen = false`). -/
theorem commit_barrier_exclude_worker_preserves_inv (st : CommitBarrierState) (wid : Nat)
    (hinv : CommitBarrierInv st) :
    let st' := commitBarrierExcludeWorker st wid
    CommitBarrierInv st' ∧ st'.retiredOldHandles.Nodup ∧ st'.dispatchOpen = false := by
  obtain ⟨hndW, hndH, hndR, hcom_sub, hret_imp, hret_all, _⟩ := hinv
  refine ⟨⟨hndW, hndH, hndR, ?_, hret_imp, hret_all, ?_⟩, hndR, rfl⟩
  · intro w hw
    exact hcom_sub w (List.mem_filter.mp hw).1
  · intro hopen; cases hopen

/-- Concrete crash-during-commit trace: `init [(0,10), (1,11)] -> ack 0 -> exclude 0` preserves
    `CommitBarrierInv` and `retiredOldHandles.Nodup`, retains handle `10` in retirement history
    while clearing worker `0` from `tx.committedOk`, and keeps coordinator dispatch strictly fenced
    while worker `1` remains pending. -/
theorem commit_barrier_ack_then_exclude_preserves_inv_and_fenced
    (oldGen newGen : Nat) (ws : List PoolWorker) (idx : Nat) :
    let st0 := commitBarrierInit oldGen newGen [(0, 10), (1, 11)]
    let st1 := commitBarrierWorkerAck st0 0
    let st2 := commitBarrierExcludeWorker st1 0
    CommitBarrierInv st2 ∧
    st2.retiredOldHandles = [10] ∧
    st2.retiredOldHandles.Nodup ∧
    st2.tx.committedOk = [] ∧
    st2.tx.expectedIds = [1] ∧
    st2.dispatchOpen = false ∧
    barrierDispatchAttempt st2 ws idx = none ∧
    (commitBarrierFinalize st2).dispatchOpen = false := by
  have hndW : (([(0, 10), (1, 11)] : List (Nat × Nat)).map Prod.fst).Nodup := by decide
  have hndH : (([(0, 10), (1, 11)] : List (Nat × Nat)).map Prod.snd).Nodup := by decide
  have h0 := commit_barrier_init_valid oldGen newGen [(0, 10), (1, 11)] hndW hndH
  have h1 := commit_barrier_worker_ack_preserves_inv
    (commitBarrierInit oldGen newGen [(0, 10), (1, 11)]) 0 h0.1 h0.2.1
  have h2 := commit_barrier_exclude_worker_preserves_inv
    (commitBarrierWorkerAck (commitBarrierInit oldGen newGen [(0, 10), (1, 11)]) 0) 0 h1.1
  exact ⟨h2.1, rfl, h2.2.1, rfl, rfl, rfl, rfl, rfl⟩

/-- Concrete two-worker commit-barrier trace matching `lib/ml/recsys_serve_cli.aln` (`worker-commit!`):
    after worker 0 commits and frees `h0` while worker 1's ack is still pending, dispatch remains
    strictly fenced (`canDispatch = false`, zero requests dispatched); once worker 1 also acks and
    the coordinator finalizes, each old handle (`h0`, `h1`) has been retired exactly once and
    dispatch reopens on `newGen`. -/
theorem commit_barrier_two_worker_partial_ack_fenced (oldGen newGen h0 h1 : Nat)
    (hne : h0 ≠ h1) (ws : List PoolWorker) (idx : Nat) :
    let st0 := commitBarrierInit oldGen newGen [(0, h0), (1, h1)]
    let st1 := commitBarrierWorkerAck st0 0
    let st2 := commitBarrierWorkerAck st1 1
    let st3 := commitBarrierFinalize st2
    st1.retiredOldHandles = [h0] ∧
    st1.dispatchOpen = false ∧
    barrierDispatchAttempt st1 ws idx = none ∧
    (commitBarrierFinalize st1).dispatchOpen = false ∧
    st2.retiredOldHandles = [h1, h0] ∧
    st2.retiredOldHandles.Nodup ∧
    st3.dispatchOpen = true ∧
    st3.activeGen = newGen := by
  refine ⟨rfl, rfl, rfl, rfl, rfl, ?_, rfl, rfl⟩
  show ([h1, h0] : List Nat).Nodup
  exact List.nodup_cons.mpr ⟨by simp [hne.symm], List.nodup_cons.mpr ⟨by simp, List.nodup_nil⟩⟩

/-- `commitBarrierFinalize` reopens coordinator dispatch if and only if every non-excluded
    expected worker has acknowledged commit; when it reopens, every expected worker's old handle
    has been retired (and `retiredOldHandles` remains `Nodup`), and `activeGen = targetVersion`. -/
theorem commit_barrier_finalize_reopens_iff_all_acked (st : CommitBarrierState)
    (hinv : CommitBarrierInv st) :
    let st' := commitBarrierFinalize st
    (st'.dispatchOpen = true ↔ reloadCommitComplete st.tx = true) ∧
    (reloadCommitComplete st.tx = true →
      st'.activeGen = st.tx.targetVersion ∧
      st'.retiredOldHandles.Nodup ∧
      ∀ wid h, (wid, h) ∈ st.oldHandles → wid ∈ st.tx.expectedIds → h ∈ st'.retiredOldHandles) := by
  refine ⟨?_, ?_⟩
  · unfold commitBarrierFinalize
    cases hc : reloadCommitComplete st.tx <;> simp
  · intro hcomp
    have hall : allPresent st.tx.expectedIds st.tx.committedOk = true := by
      unfold reloadCommitComplete at hcomp
      simp only [Bool.and_eq_true] at hcomp
      exact hcomp.2
    unfold commitBarrierFinalize
    simp only [hcomp, ite_true]
    refine ⟨trivial, hinv.2.2.1, ?_⟩
    intro wid h hmem hexp
    have hcom : wid ∈ st.tx.committedOk :=
      List.contains_iff_mem.mp (List.all_eq_true.mp hall wid hexp)
    have hret : wid ∈ st.retiredWorkers := hinv.2.2.2.1 wid hcom
    exact hinv.2.2.2.2.2.1 wid h hmem hret

/-! ### Abstract ServePool LRU Eviction with Explicit Victim-Handle Retirement Tracking -/

/-- Returns the LRU victim entry (the tail entry dropped by `poolDropLru`). -/
def poolLruVictim : List PoolEntry → Option PoolEntry
  | [] => none
  | [e] => some e
  | _ :: e2 :: rest => poolLruVictim (e2 :: rest)

/-- Looks up the cached handle for `bucket` in `es`, if any. -/
def findBucketHandle : List PoolEntry → Nat → Option Nat
  | [], _ => none
  | e :: es, b => if e.bucket = b then some e.handle else findBucketHandle es b

/-- Extended abstract LRU pool state explicitly tracking every retired victim handle for
    double-free safety (`lib/ml/recsys_serve_pool.aln`; distinct from the grow-only per-model
    plan cache in `lib/ml/serve_quant.aln`). -/
structure TrackedPoolState where
  entries : List PoolEntry
  maxEntries : Nat
  retiredHandles : List Nat

/-- Invariant for `TrackedPoolState`: bounded capacity, unique buckets, unique live handles,
    duplicate-free retired handles (zero double-free), and strict disjointness between live
    cached handles and retired handles. -/
def TrackedPoolValid (st : TrackedPoolState) : Prop :=
  st.entries.length ≤ st.maxEntries ∧
  uniqueBuckets st.entries ∧
  uniqueHandles st.entries ∧
  st.retiredHandles.Nodup ∧
  ∀ e ∈ st.entries, e.handle ∉ st.retiredHandles

/-- Models LRU plan admission with explicit victim-handle retirement tracking.
    Fails closed (`none`) on zero capacity, handle `0`, already-retired handle reuse, or
    cross-bucket handle aliasing. -/
def poolAdmitTracked (st : TrackedPoolState) (b h : Nat) : Option TrackedPoolState :=
  if st.maxEntries = 0 || h = 0 || st.retiredHandles.contains h then none
  else
    match findHandleBucket st.entries h with
    | some ownerB =>
      if ownerB ≠ b then none
      else
        match findBucketHandle st.entries b with
        | some oldH =>
          let retired' := if oldH = h then st.retiredHandles else oldH :: st.retiredHandles
          some { st with entries := ⟨b, h⟩ :: poolRemoveBucket st.entries b, retiredHandles := retired' }
        | none =>
          if st.entries.length < st.maxEntries then
            some { st with entries := ⟨b, h⟩ :: st.entries }
          else
            match poolLruVictim st.entries with
            | some v =>
              some { st with entries := ⟨b, h⟩ :: poolDropLru st.entries,
                             retiredHandles := v.handle :: st.retiredHandles }
            | none => none
    | none =>
      match findBucketHandle st.entries b with
      | some oldH =>
        let retired' := if oldH = h then st.retiredHandles else oldH :: st.retiredHandles
        some { st with entries := ⟨b, h⟩ :: poolRemoveBucket st.entries b, retiredHandles := retired' }
      | none =>
        if st.entries.length < st.maxEntries then
          some { st with entries := ⟨b, h⟩ :: st.entries }
        else
          match poolLruVictim st.entries with
          | some v =>
            some { st with entries := ⟨b, h⟩ :: poolDropLru st.entries,
                           retiredHandles := v.handle :: st.retiredHandles }
          | none => none

/-- `poolLruVictim` on any non-empty cache returns a live member whose handle is absent from
    `poolDropLru es` under `uniqueHandles`. -/
theorem poolLruVictim_drop_spec (es : List PoolEntry) (hne : es ≠ []) :
    ∃ v, poolLruVictim es = some v ∧ v ∈ es ∧
      (uniqueHandles es → ∀ e ∈ poolDropLru es, e.handle ≠ v.handle) := by
  match es with
  | [] => exact absurd rfl hne
  | [e] =>
    refine ⟨e, rfl, List.Mem.head _, fun _ x hx => by cases hx⟩
  | e :: e2 :: rest =>
    obtain ⟨v, hv, hmem, hdisj⟩ := poolLruVictim_drop_spec (e2 :: rest) (by simp)
    refine ⟨v, hv, List.Mem.tail _ hmem, ?_⟩
    intro ⟨hno, hutl⟩ x hx
    simp only [poolDropLru, List.mem_cons] at hx
    cases hx with
    | inl heq =>
      subst heq
      exact (hno v hmem).symm
    | inr htl => exact hdisj hutl x htl

/-- Auxiliary: `findBucketHandle` returning `some oldH` implies `(b, oldH) ∈ es`, and `none`
    implies no entry in `es` has bucket `b`. -/
theorem findBucketHandle_spec (es : List PoolEntry) (b : Nat) :
    (∀ oldH, findBucketHandle es b = some oldH → ⟨b, oldH⟩ ∈ es) ∧
    (findBucketHandle es b = none → ∀ e ∈ es, e.bucket ≠ b) := by
  induction es with
  | nil =>
    exact ⟨fun _ h => by simp [findBucketHandle] at h, fun _ _ he => by cases he⟩
  | cons e tl ih =>
    constructor
    · intro oldH hf
      unfold findBucketHandle at hf
      split at hf
      · rename_i heq
        injection hf with hh
        cases e
        simp only at heq hh
        subst heq; subst hh
        exact List.Mem.head _
      · exact List.Mem.tail _ (ih.1 oldH hf)
    · intro hf x hx
      unfold findBucketHandle at hf
      split at hf
      · cases hf
      · rename_i hne
        cases hx with
        | head => exact hne
        | tail _ htl => exact ih.2 hf x htl

/-- `poolAdmitTracked` rejects any attempt to admit or re-retire an already-retired handle. -/
theorem poolAdmitTracked_rejects_retired_handle (st : TrackedPoolState) (b h : Nat)
    (hret : h ∈ st.retiredHandles) :
    poolAdmitTracked st b h = none := by
  unfold poolAdmitTracked
  simp [hret]

/-- `poolAdmitTracked` preserves the full `TrackedPoolValid` invariant (capacity bound, bucket
    uniqueness, live-handle uniqueness, duplicate-free `retiredHandles`, and live-vs-retired
    disjointness). -/
theorem poolAdmitTracked_preserves_valid (st st' : TrackedPoolState) (b h : Nat)
    (hval : TrackedPoolValid st)
    (hadmit : poolAdmitTracked st b h = some st') :
    TrackedPoolValid st' := by
  obtain ⟨hlen, huniqB, huniqH, hndR, hdisj⟩ := hval
  have hstep : ∀ (hcap : 1 ≤ st.maxEntries) (hnotret : h ∉ st.retiredHandles)
      (hno_other_h : ∀ x ∈ st.entries, x.handle = h → x.bucket = b),
      (match findBucketHandle st.entries b with
       | some oldH =>
         let retired' := if oldH = h then st.retiredHandles else oldH :: st.retiredHandles
         some { st with entries := ⟨b, h⟩ :: poolRemoveBucket st.entries b, retiredHandles := retired' }
       | none =>
         if st.entries.length < st.maxEntries then
           some { st with entries := ⟨b, h⟩ :: st.entries }
         else
           match poolLruVictim st.entries with
           | some v =>
             some { st with entries := ⟨b, h⟩ :: poolDropLru st.entries,
                            retiredHandles := v.handle :: st.retiredHandles }
           | none => none) = some st' →
      TrackedPoolValid st' := by
    intro hcap hnotret hno_other_h hbody
    cases hfb : findBucketHandle st.entries b with
    | some oldH =>
      simp only [hfb] at hbody
      injection hbody with hEq
      subst hEq
      have holdMem : (⟨b, oldH⟩ : PoolEntry) ∈ st.entries := (findBucketHandle_spec st.entries b).1 oldH hfb
      have hany : st.entries.any (fun e => e.bucket == b) = true :=
        List.any_eq_true.mpr ⟨⟨b, oldH⟩, holdMem, beq_iff_eq.mpr rfl⟩
      have hrem_lt := poolRemoveBucket_length_lt st.entries b hany
      have hrem_uniq := poolRemoveBucket_preserves_uniques st.entries b
      refine ⟨?_, ?_, ?_, ?_, ?_⟩
      · simp; omega
      · exact ⟨fun x hx => (poolRemoveBucket_mem st.entries b x hx).2, hrem_uniq.1 huniqB⟩
      · refine ⟨?_, hrem_uniq.2 huniqH⟩
        intro x hx heq
        have ⟨hm, hnb⟩ := poolRemoveBucket_mem st.entries b x hx
        exact hnb (hno_other_h x hm heq)
      · split
        · exact hndR
        · exact List.nodup_cons.mpr ⟨hdisj ⟨b, oldH⟩ holdMem, hndR⟩
      · intro e he
        cases he with
        | head =>
          split
          · exact hnotret
          · rename_i hne_oh
            simp only [List.mem_cons, not_or]
            exact ⟨fun heq => hne_oh heq.symm, hnotret⟩
        | tail _ htl =>
          have ⟨hm, hnb⟩ := poolRemoveBucket_mem st.entries b e htl
          split
          · exact hdisj e hm
          · simp only [List.mem_cons, not_or]
            refine ⟨?_, hdisj e hm⟩
            intro heq
            have hsame : e = ⟨b, oldH⟩ := uniqueHandles_eq_of_handle st.entries huniqH e ⟨b, oldH⟩ hm holdMem heq
            subst hsame
            exact hnb rfl
    | none =>
      have hnotb : ∀ e ∈ st.entries, e.bucket ≠ b := (findBucketHandle_spec st.entries b).2 hfb
      have hnoth : ∀ e ∈ st.entries, e.handle ≠ h := fun e he heq => hnotb e he (hno_other_h e he heq)
      simp only [hfb] at hbody
      split at hbody
      · rename_i hlt
        injection hbody with hEq
        subst hEq
        refine ⟨by simp; omega, ⟨hnotb, huniqB⟩, ⟨hnoth, huniqH⟩, hndR, ?_⟩
        intro e he
        cases he with
        | head => exact hnotret
        | tail _ htl => exact hdisj e htl
      · rename_i hge
        have hne : st.entries ≠ [] := by intro hnil; rw [hnil] at hge; simp at hge; omega
        obtain ⟨v, hv, hvMem, hvDisj⟩ := poolLruVictim_drop_spec st.entries hne
        simp only [hv] at hbody
        injection hbody with hEq
        subst hEq
        have hdrop := serve_pool_drop_lru_removes_one st.entries hne
        have hdrop_uniq := poolDropLru_preserves_uniques st.entries
        refine ⟨by simp; omega, ?_, ?_, ?_, ?_⟩
        · exact ⟨fun x hx => hnotb x (hdrop.2 x hx), hdrop_uniq.1 huniqB⟩
        · exact ⟨fun x hx => hnoth x (hdrop.2 x hx), hdrop_uniq.2 huniqH⟩
        · exact List.nodup_cons.mpr ⟨hdisj v hvMem, hndR⟩
        · intro e he
          cases he with
          | head =>
            simp only [List.mem_cons, not_or]
            exact ⟨(hnoth v hvMem).symm, hnotret⟩
          | tail _ htl =>
            simp only [List.mem_cons, not_or]
            exact ⟨hvDisj huniqH e htl, hdisj e (hdrop.2 e htl)⟩
  unfold poolAdmitTracked at hadmit
  split at hadmit
  · cases hadmit
  · rename_i hok
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hok
    have hcap : 1 ≤ st.maxEntries := by omega
    have hnotret : h ∉ st.retiredHandles := fun hm => hok.2 (List.contains_iff_mem.mpr hm)
    cases hf : findHandleBucket st.entries h with
    | none =>
      simp only [hf] at hadmit
      have hnone := (findHandleBucket_none_iff st.entries h).mp hf
      exact hstep hcap hnotret (fun x hx heq => absurd heq (hnone x hx)) hadmit
    | some ob =>
      simp only [hf] at hadmit
      split at hadmit
      · cases hadmit
      · rename_i hne_ob
        have hob : ob = b := Classical.byContradiction hne_ob
        subst hob
        obtain ⟨x0, hx0, hxh, hxb⟩ := findHandleBucket_some_mem st.entries h ob hf
        have hno_other : ∀ x ∈ st.entries, x.handle = h → x.bucket = ob := by
          intro x hx heq
          have hsame := uniqueHandles_eq_of_handle st.entries huniqH x x0 hx hx0 (heq.trans hxh.symm)
          subst hsame
          exact hxb
        exact hstep hcap hnotret hno_other hadmit

/-- When a full `TrackedPoolState` evicts an LRU victim to admit a new bucket `b`, the victim
    handle was live, was not previously retired, is retired once (`retiredHandles.Nodup`), and
    is strictly absent from the post-eviction live cache. -/
theorem poolAdmitTracked_eviction_retires_live_victim_once (st st' : TrackedPoolState) (b h : Nat)
    (hval : TrackedPoolValid st)
    (hfull : st.entries.length = st.maxEntries) (hpos : 0 < st.maxEntries)
    (hfreshB : findBucketHandle st.entries b = none)
    (hadmit : poolAdmitTracked st b h = some st') :
    ∃ v, poolLruVictim st.entries = some v ∧
      v ∈ st.entries ∧
      v.handle ∉ st.retiredHandles ∧
      v.handle ∈ st'.retiredHandles ∧
      (∀ e ∈ st'.entries, e.handle ≠ v.handle) ∧
      st'.retiredHandles.Nodup := by
  have hval' := poolAdmitTracked_preserves_valid st st' b h hval hadmit
  have hne : st.entries ≠ [] := by intro hnil; rw [hnil] at hfull; simp at hfull; omega
  obtain ⟨v, hv, hvMem, _⟩ := poolLruVictim_drop_spec st.entries hne
  have hret_mem : v.handle ∈ st'.retiredHandles := by
    unfold poolAdmitTracked at hadmit
    split at hadmit
    · cases hadmit
    · cases hf : findHandleBucket st.entries h with
      | none =>
        simp only [hf, hfreshB, hfull, Nat.lt_irrefl, ite_false, hv] at hadmit
        injection hadmit with hEq
        subst hEq
        exact List.Mem.head _
      | some ob =>
        simp only [hf] at hadmit
        split at hadmit
        · cases hadmit
        · simp only [hfreshB, hfull, Nat.lt_irrefl, ite_false, hv] at hadmit
          injection hadmit with hEq
          subst hEq
          exact List.Mem.head _
  refine ⟨v, hv, hvMem, hval.2.2.2.2 v hvMem, hret_mem, ?_, hval'.2.2.2.1⟩
  intro e he heq
  rw [← heq] at hret_mem
  exact hval'.2.2.2.2 e he hret_mem

/-! ## 5. Symmetric (`ext/ml/rt_ops.h`) & Affine TBE (`lib/ml/cuda_tbe_quant.aln`) Quantization Bounds

The first set of theorems establishes ideal exact-arithmetic (exact integer/rational) bounds.
The rounded-arithmetic theorems at the end of this section model IEEE-754 f32 scale, reciprocal,
and reconstruction rounding slack (`eps_q`, `eps_r`), showing how ideal `scale / 2` gains a bounded
`O(ulp)` slack in live `lib/ml/cuda_tbe_quant.aln` execution. -/

/-- Integer clamp to inclusive interval `[lo, hi]`. -/
def clampInt (v lo hi : Int) : Int :=
  if v < lo then lo else if v > hi then hi else v

/-- Exact integer round-to-nearest-even division `rne(x / s)`, matching `rt_rne_i32(x / sc)`
    in `ext/ml/rt_ops.h` (lines 10123, 10320, 10355). Fails closed to `0` when `s ≤ 0`. -/
def roundRneDiv (x s : Int) : Int :=
  if s ≤ 0 then 0
  else
    let q := x / s
    let r := x % s
    if 2 * r < s then q
    else if 2 * r > s then q + 1
    else if q % 2 == 0 then q else q + 1

/-- Symmetric rowwise INT8 quantizer clamped to `[-127, 127]`, matching `q8_0` in
    `ext/ml/rt_ops.h` (`rt_quant_pack_worker`, line 10320). -/
def quantInt8Sym (x s : Int) : Int := clampInt (roundRneDiv x s) (-127) 127

/-- Symmetric groupwise INT4 quantizer clamped to `[-7, 7]`, matching `q4_g32` in
    `ext/ml/rt_ops.h` (`rt_quant_pack_worker`, line 10355). -/
def quantInt4Sym (x s : Int) : Int := clampInt (roundRneDiv x s) (-7) 7

/-- Symmetric dequantizer `q * s`, failing closed to `0` when `s ≤ 0`. -/
def dequantSym (q s : Int) : Int :=
  if s ≤ 0 then 0 else q * s

/-- Ideal exact-arithmetic affine unsigned quantizer modeling `quant-elem` in
    `lib/ml/cuda_tbe_quant.aln` (lines 196-204) without floating-point rounding slack:
    computes `clamp(floor((x - bias) / s + 0.5), 0, qmax)`, failing closed to `0` when `s ≤ 0`
    or `x ≤ bias`. For IEEE-754 f32 reciprocal and reconstruction slack, see
    `quantAffineRounded_error_bound` below. -/
def quantAffineUnsigned (x bias s qmax : Int) : Int :=
  if s ≤ 0 || x ≤ bias then 0
  else clampInt ((2 * (x - bias) + s) / (2 * s)) 0 qmax

/-- Rowwise affine INT8 TBE quantizer (`u8 ∈ [0, 255]`, `lib/ml/cuda_tbe_quant.aln:223`). -/
def quantTbeU8 (x bias s : Int) : Int := quantAffineUnsigned x bias s 255

/-- Rowwise affine INT4 TBE quantizer (`u4 ∈ [0, 15]`, `lib/ml/cuda_tbe_quant.aln:254`). -/
def quantTbeU4 (x bias s : Int) : Int := quantAffineUnsigned x bias s 15

/-- Rowwise affine TBE dequantizer `bias + q * s` (`lib/ml/cuda_tbe_quant.aln`). -/
def dequantAffine (q bias s : Int) : Int :=
  if s ≤ 0 then bias else bias + q * s

/-- Unsigned 4-bit nibble pack matching `pack-int4-row!` in `lib/ml/cuda_tbe_quant.aln`. -/
def packU4 (lo hi : Nat) : Nat := (lo % 16) + 16 * (hi % 16)

/-- Low nibble unpack matching `unpack-row!` in `lib/ml/cuda_tbe_quant.aln`. -/
def unpackU4Lo (b : Nat) : Nat := b % 16

/-- High nibble unpack matching `unpack-row!` in `lib/ml/cuda_tbe_quant.aln`. -/
def unpackU4Hi (b : Nat) : Nat := (b / 16) % 16

/-- Bias-8 encoding of symmetric INT4 `q ∈ [-7, 7]` into unsigned nibble `[1, 15]`,
    matching `uint8_t lo = (uint8_t)(q0 + 8)` in `ext/ml/rt_ops.h:10361`. -/
def encodeS4 (q : Int) : Nat := (q + 8).toNat % 16

/-- Bias-8 decoding of unsigned nibble back into symmetric INT4. -/
def decodeS4 (u : Nat) : Int := Int.ofNat (u % 16) - 8

/-- Symmetric INT4 nibble pair pack into one byte `[0, 255]` (`ext/ml/rt_ops.h:10363`). -/
def packS4 (lo hi : Int) : Nat := packU4 (encodeS4 lo) (encodeS4 hi)

/-- Symmetric INT4 low nibble unpack. -/
def unpackS4Lo (b : Nat) : Int := decodeS4 (unpackU4Lo b)

/-- Symmetric INT4 high nibble unpack. -/
def unpackS4Hi (b : Nat) : Int := decodeS4 (unpackU4Hi b)

/-- Strict symmetric INT8 output range containment: `-127 ≤ q8 ≤ 127`. -/
theorem quantInt8Sym_range (x s : Int) :
    -127 ≤ quantInt8Sym x s ∧ quantInt8Sym x s ≤ 127 := by
  unfold quantInt8Sym clampInt
  split
  · omega
  · split <;> omega

/-- Strict symmetric INT4 output range containment: `-7 ≤ q4 ≤ 7`. -/
theorem quantInt4Sym_range (x s : Int) :
    -7 ≤ quantInt4Sym x s ∧ quantInt4Sym x s ≤ 7 := by
  unfold quantInt4Sym clampInt
  split
  · omega
  · split <;> omega

/-- Strict affine TBE INT8 output range containment: `0 ≤ q_u8 ≤ 255`. -/
theorem quantTbeU8_range (x bias s : Int) :
    0 ≤ quantTbeU8 x bias s ∧ quantTbeU8 x bias s ≤ 255 := by
  unfold quantTbeU8 quantAffineUnsigned clampInt
  split
  · omega
  · split
    · omega
    · split <;> omega

/-- Strict affine TBE INT4 output range containment: `0 ≤ q_u4 ≤ 15`. -/
theorem quantTbeU4_range (x bias s : Int) :
    0 ≤ quantTbeU4 x bias s ∧ quantTbeU4 x bias s ≤ 15 := by
  unfold quantTbeU4 quantAffineUnsigned clampInt
  split
  · omega
  · split
    · omega
    · split <;> omega

/-- Zero-scale fail-closed safety for symmetric INT8 (`ext/ml/rt_ops.h`): `s ≤ 0` yields `0`. -/
theorem quantInt8Sym_zero_scale_safe (x s : Int) (hs : s ≤ 0) :
    quantInt8Sym x s = 0 ∧ dequantSym (quantInt8Sym x s) s = 0 := by
  unfold quantInt8Sym dequantSym roundRneDiv clampInt
  simp [hs]

/-- Zero-scale fail-closed safety for symmetric INT4 (`ext/ml/rt_ops.h`): `s ≤ 0` yields `0`. -/
theorem quantInt4Sym_zero_scale_safe (x s : Int) (hs : s ≤ 0) :
    quantInt4Sym x s = 0 ∧ dequantSym (quantInt4Sym x s) s = 0 := by
  unfold quantInt4Sym dequantSym roundRneDiv clampInt
  simp [hs]

/-- Zero-scale fail-closed safety for affine TBE INT8/INT4 (`lib/ml/cuda_tbe_quant.aln`):
    `s ≤ 0` yields `q = 0` and `dequantAffine = bias` (constant row). -/
theorem quantTbe_zero_scale_safe (x bias s : Int) (hs : s ≤ 0) :
    quantTbeU8 x bias s = 0 ∧
    quantTbeU4 x bias s = 0 ∧
    dequantAffine (quantTbeU8 x bias s) bias s = bias := by
  unfold quantTbeU8 quantTbeU4 quantAffineUnsigned dequantAffine
  simp [hs]

/-- Ties-to-even property of `roundRneDiv`: whenever `x / s` is an exact half-integer (`2 * (x % s) = s`),
    the rounded result is strictly even (`res % 2 = 0`). -/
theorem roundRneDiv_ties_to_even (x s : Int) (hs : 0 < s) (htie : 2 * (x % s) = s) :
    roundRneDiv x s % 2 = 0 := by
  unfold roundRneDiv
  have hns : ¬(s ≤ 0) := by omega
  have hlt : ¬(2 * (x % s) < s) := by omega
  have hgt : ¬(2 * (x % s) > s) := by omega
  simp only [hns, ite_false, hlt, hgt]
  split
  · rename_i hev
    exact beq_iff_eq.mp hev
  · rename_i hodd
    have hne : x / s % 2 ≠ 0 := by simpa [beq_iff_eq] using hodd
    omega

/-- Exact antisymmetry of round-to-nearest-even division: `roundRneDiv (-x) s = -(roundRneDiv x s)`. -/
theorem roundRneDiv_antisymm (x s : Int) :
    roundRneDiv (-x) s = -(roundRneDiv x s) := by
  unfold roundRneDiv
  by_cases hs : s ≤ 0
  · simp [hs]
  · simp only [hs, ite_false]
    have hspos : 0 < s := by omega
    have hdiv1 := Int.emod_add_mul_ediv x s
    have hr1_lo : 0 ≤ x % s := Int.emod_nonneg x (by omega)
    have hr1_hi : x % s < s := Int.emod_lt_of_pos x hspos
    have hdiv2 := Int.emod_add_mul_ediv (-x) s
    have hr2_lo : 0 ≤ (-x) % s := Int.emod_nonneg (-x) (by omega)
    have hr2_hi : (-x) % s < s := Int.emod_lt_of_pos (-x) hspos
    by_cases hrem0 : x % s = 0
    · have hsum : (-x) % s + s * ((-x) / s + x / s) = 0 := by
        rw [Int.mul_add]; omega
      have hrem2 : (-x) % s = 0 := by
        by_cases hz : (-x) / s + x / s = 0
        · rw [hz] at hsum; omega
        · by_cases hpos : 1 ≤ (-x) / s + x / s
          · have hm : s * 1 ≤ s * ((-x) / s + x / s) := Int.mul_le_mul_of_nonneg_left hpos (by omega)
            omega
          · have hneg : (-x) / s + x / s ≤ -1 := by omega
            have hm : s * ((-x) / s + x / s) ≤ s * (-1) := Int.mul_le_mul_of_nonneg_left hneg (by omega)
            omega
      have hq : (-x) / s = -(x / s) := by
        have hm : s * ((-x) / s + x / s) = 0 := by omega
        rcases Int.mul_eq_zero.mp hm with h1 | h2
        · omega
        · omega
      simp [hrem0, hrem2, hq, hspos]
    · have hsum : (x % s + (-x) % s) + s * (x / s + (-x) / s) = 0 := by
        rw [Int.mul_add]; omega
      have hqsum : x / s + (-x) / s = -1 := by
        by_cases heq : x / s + (-x) / s = -1
        · exact heq
        · by_cases hge : 0 ≤ x / s + (-x) / s
          · have hm : s * 0 ≤ s * (x / s + (-x) / s) := Int.mul_le_mul_of_nonneg_left hge (by omega)
            omega
          · have hle : x / s + (-x) / s ≤ -2 := by omega
            have hm : s * (x / s + (-x) / s) ≤ s * (-2) := Int.mul_le_mul_of_nonneg_left hle (by omega)
            omega
      have hr2 : (-x) % s = s - x % s := by rw [hqsum] at hsum; omega
      have hq2 : (-x) / s = -(x / s) - 1 := by omega
      rw [hr2, hq2]
      by_cases hlt : 2 * (x % s) < s
      · have hgt2 : 2 * (s - x % s) > s := by omega
        have hnlt2 : ¬(2 * (s - x % s) < s) := by omega
        simp [hlt, hgt2, hnlt2]
      · by_cases hgt : 2 * (x % s) > s
        · have hlt2 : 2 * (s - x % s) < s := by omega
          simp [hlt, hgt, hlt2]
          omega
        · have htie : 2 * (x % s) = s := by omega
          have hnlt2 : ¬(2 * (s - x % s) < s) := by omega
          have hngt2 : ¬(2 * (s - x % s) > s) := by omega
          simp only [hlt, hgt, hnlt2, hngt2, ite_false]
          by_cases hev : x / s % 2 == 0
          · have hodd2 : ((-(x / s) - 1) % 2 == 0) = false := by
              have h0 := beq_iff_eq.mp hev
              simp only [beq_eq_false_iff_ne, ne_eq]
              omega
            simp [hev, hodd2]
          · have hne : x / s % 2 ≠ 0 := by simpa [beq_iff_eq] using hev
            have hev2 : ((-(x / s) - 1) % 2 == 0) = true := by
              simp only [beq_iff_eq]
              omega
            simp [hev, hev2]
            omega

/-- Exact antisymmetry of symmetric INT8 quantization: `q8(-x, s) = -q8(x, s)`. -/
theorem quantInt8Sym_antisymm (x s : Int) :
    quantInt8Sym (-x) s = -(quantInt8Sym x s) := by
  unfold quantInt8Sym clampInt
  rw [roundRneDiv_antisymm]
  split
  · split
    · omega
    · split <;> omega
  · split
    · split <;> omega
    · split
      · omega
      · split <;> omega

/-- Exact antisymmetry of symmetric INT4 quantization: `q4(-x, s) = -q4(x, s)`. -/
theorem quantInt4Sym_antisymm (x s : Int) :
    quantInt4Sym (-x) s = -(quantInt4Sym x s) := by
  unfold quantInt4Sym clampInt
  rw [roundRneDiv_antisymm]
  split
  · split
    · omega
    · split <;> omega
  · split
    · split <;> omega
    · split
      · omega
      · split <;> omega

/-- Sign preservation of symmetric INT8 quantization for positive scales. -/
theorem quantInt8Sym_sign_preserved (x s : Int) (hs : 0 < s) :
    (0 ≤ x → 0 ≤ quantInt8Sym x s) ∧ (x ≤ 0 → quantInt8Sym x s ≤ 0) := by
  have hnonneg : ∀ y : Int, 0 ≤ y → 0 ≤ roundRneDiv y s := by
    intro y hy
    unfold roundRneDiv
    have hns : ¬(s ≤ 0) := by omega
    have hq : 0 ≤ y / s := Int.ediv_nonneg hy (by omega)
    simp only [hns, ite_false]
    split
    · exact hq
    · split
      · omega
      · split <;> omega
  constructor
  · intro hx
    have hr := hnonneg x hx
    unfold quantInt8Sym clampInt
    split
    · omega
    · split <;> omega
  · intro hx
    have hr : roundRneDiv x s ≤ 0 := by
      have hpos := hnonneg (-x) (by omega)
      rw [roundRneDiv_antisymm] at hpos
      omega
    unfold quantInt8Sym clampInt
    split
    · omega
    · split <;> omega

/-- Packed INT4 byte always fits strictly in `[0, 255]`. -/
theorem packU4_byte_range (lo hi : Nat) :
    packU4 lo hi < 256 := by
  unfold packU4
  omega

/-- Exact unsigned INT4 nibble pack/unpack bijectivity for all `(lo, hi) ∈ [0, 15] × [0, 15]`. -/
theorem packU4_unpack_bijective (lo hi : Nat) (hlo : lo < 16) (hhi : hi < 16) :
    unpackU4Lo (packU4 lo hi) = lo ∧ unpackU4Hi (packU4 lo hi) = hi := by
  unfold packU4 unpackU4Lo unpackU4Hi
  omega

/-- Exact symmetric INT4 nibble pack/unpack bijectivity for all `(lo, hi) ∈ [-7, 7] × [-7, 7]`
    (`ext/ml/rt_ops.h:10357-10363`). -/
theorem packS4_unpack_bijective (lo hi : Int)
    (hlo1 : -7 ≤ lo) (hlo2 : lo ≤ 7) (hhi1 : -7 ≤ hi) (hhi2 : hi ≤ 7) :
    packS4 lo hi < 256 ∧ unpackS4Lo (packS4 lo hi) = lo ∧ unpackS4Hi (packS4 lo hi) = hi := by
  unfold packS4 unpackS4Lo unpackS4Hi encodeS4 decodeS4
  have h1 : (lo + 8).toNat < 16 := by omega
  have h2 : (hi + 8).toNat < 16 := by omega
  have ⟨hlo_eq, hhi_eq⟩ := packU4_unpack_bijective ((lo + 8).toNat % 16) ((hi + 8).toNat % 16) (by omega) (by omega)
  refine ⟨packU4_byte_range _ _, ?_, ?_⟩
  · rw [hlo_eq]
    have hm : (lo + 8).toNat % 16 = (lo + 8).toNat := Nat.mod_eq_of_lt h1
    have ht : Int.ofNat (lo + 8).toNat = lo + 8 := Int.toNat_of_nonneg (by omega)
    rw [hm, Nat.mod_eq_of_lt h1, ht]
    omega
  · rw [hhi_eq]
    have hm : (hi + 8).toNat % 16 = (hi + 8).toNat := Nat.mod_eq_of_lt h2
    have ht : Int.ofNat (hi + 8).toNat = hi + 8 := Int.toNat_of_nonneg (by omega)
    rw [hm, Nat.mod_eq_of_lt h2, ht]
    omega

/-- Exact worst-case midpoint rounding error bound for `roundRneDiv` (including ties-to-even):
    for any `x` and `s > 0`, `|2 * (roundRneDiv x s * s - x)| ≤ s`. -/
theorem roundRneDiv_error_bound (x s : Int) (hs : 0 < s) :
    -s ≤ 2 * (roundRneDiv x s * s - x) ∧ 2 * (roundRneDiv x s * s - x) ≤ s := by
  unfold roundRneDiv
  have hns : ¬(s ≤ 0) := by omega
  simp only [hns, ite_false]
  have hdiv := Int.emod_add_mul_ediv x s
  have hr_lo : 0 ≤ x % s := Int.emod_nonneg x (by omega)
  have hr_hi : x % s < s := Int.emod_lt_of_pos x hs
  have hmul : (x / s) * s = s * (x / s) := Int.mul_comm _ _
  have hmul1 : (x / s + 1) * s = s * (x / s) + s := by
    rw [Int.add_mul, Int.mul_comm, Int.one_mul]
  split
  · rename_i hlt
    rw [hmul]; omega
  · split
    · rename_i hgt
      rw [hmul1]; omega
    · split
      · rw [hmul]; omega
      · rw [hmul1]; omega

/-- Exact worst-case symmetric INT8 dequantization error bound (`q8_0`, `ext/ml/rt_ops.h`)
    for any in-range `x ∈ [-127*s, 127*s]`: `|2 * (dequantSym (quantInt8Sym x s) s - x)| ≤ s`. -/
theorem quantInt8Sym_error_bound (x s : Int) (hs : 0 < s)
    (hlo : -127 * s ≤ x) (hhi : x ≤ 127 * s) :
    -s ≤ 2 * (dequantSym (quantInt8Sym x s) s - x) ∧
    2 * (dequantSym (quantInt8Sym x s) s - x) ≤ s := by
  have hb := roundRneDiv_error_bound x s hs
  have hq_lo : -127 ≤ roundRneDiv x s := by
    by_cases hlt : -127 ≤ roundRneDiv x s
    · exact hlt
    · have hle : roundRneDiv x s ≤ -128 := by omega
      have hmul : roundRneDiv x s * s ≤ -128 * s := Int.mul_le_mul_of_nonneg_right hle (by omega)
      omega
  have hq_hi : roundRneDiv x s ≤ 127 := by
    by_cases hgt : roundRneDiv x s ≤ 127
    · exact hgt
    · have hge : 128 ≤ roundRneDiv x s := by omega
      have hmul : 128 * s ≤ roundRneDiv x s * s := Int.mul_le_mul_of_nonneg_right hge (by omega)
      omega
  have hclamp : quantInt8Sym x s = roundRneDiv x s := by
    unfold quantInt8Sym clampInt
    have h1 : ¬(roundRneDiv x s < -127) := by omega
    have h2 : ¬(roundRneDiv x s > 127) := by omega
    simp [h1, h2]
  have hns : ¬(s ≤ 0) := by omega
  unfold dequantSym
  simp only [hns, ite_false, hclamp]
  exact hb

/-- Exact worst-case symmetric INT4 dequantization error bound (`q4_g32`, `ext/ml/rt_ops.h`)
    for any in-range `x ∈ [-7*s, 7*s]`: `|2 * (dequantSym (quantInt4Sym x s) s - x)| ≤ s`. -/
theorem quantInt4Sym_error_bound (x s : Int) (hs : 0 < s)
    (hlo : -7 * s ≤ x) (hhi : x ≤ 7 * s) :
    -s ≤ 2 * (dequantSym (quantInt4Sym x s) s - x) ∧
    2 * (dequantSym (quantInt4Sym x s) s - x) ≤ s := by
  have hb := roundRneDiv_error_bound x s hs
  have hq_lo : -7 ≤ roundRneDiv x s := by
    by_cases hlt : -7 ≤ roundRneDiv x s
    · exact hlt
    · have hle : roundRneDiv x s ≤ -8 := by omega
      have hmul : roundRneDiv x s * s ≤ -8 * s := Int.mul_le_mul_of_nonneg_right hle (by omega)
      omega
  have hq_hi : roundRneDiv x s ≤ 7 := by
    by_cases hgt : roundRneDiv x s ≤ 7
    · exact hgt
    · have hge : 8 ≤ roundRneDiv x s := by omega
      have hmul : 8 * s ≤ roundRneDiv x s * s := Int.mul_le_mul_of_nonneg_right hge (by omega)
      omega
  have hclamp : quantInt4Sym x s = roundRneDiv x s := by
    unfold quantInt4Sym clampInt
    have h1 : ¬(roundRneDiv x s < -7) := by omega
    have h2 : ¬(roundRneDiv x s > 7) := by omega
    simp [h1, h2]
  have hns : ¬(s ≤ 0) := by omega
  unfold dequantSym
  simp only [hns, ite_false, hclamp]
  exact hb

/-- Ideal exact-arithmetic worst-case affine TBE dequantization error bound
    (`lib/ml/cuda_tbe_quant.aln` in exact rational arithmetic, zero rounding slack)
    for any `qmax ≥ 1`, `s > 0`, and `x ∈ [bias, bias + qmax * s]`:
    `|2 * (bias + q * s - x)| ≤ s` (i.e. `|deq - x| ≤ s / 2`).
    Under IEEE-754 f32 scale/reciprocal/reconstruction, see `quantAffineRounded_error_bound`. -/
theorem quantAffineUnsigned_error_bound (x bias s qmax : Int) (hs : 0 < s)
    (hlo : bias ≤ x) (hhi : x ≤ bias + qmax * s) :
    -s ≤ 2 * (dequantAffine (quantAffineUnsigned x bias s qmax) bias s - x) ∧
    2 * (dequantAffine (quantAffineUnsigned x bias s qmax) bias s - x) ≤ s := by
  have hns : ¬(s ≤ 0) := by omega
  unfold dequantAffine
  simp only [hns, ite_false]
  by_cases hxb : x ≤ bias
  · have hq0 : quantAffineUnsigned x bias s qmax = 0 := by
      unfold quantAffineUnsigned
      have hc : (decide (s ≤ 0) || decide (x ≤ bias)) = true := by simp [hxb]
      simp [hc]
    rw [hq0, Int.zero_mul]
    omega
  · have hqeq : quantAffineUnsigned x bias s qmax = clampInt ((2 * (x - bias) + s) / (2 * s)) 0 qmax := by
      unfold quantAffineUnsigned
      have hc : (decide (s ≤ 0) || decide (x ≤ bias)) = false := by simp [hns, hxb]
      simp [hc]
    rw [hqeq]
    have hdiv := Int.emod_add_mul_ediv (2 * (x - bias) + s) (2 * s)
    have hmod_lo : 0 ≤ (2 * (x - bias) + s) % (2 * s) := Int.emod_nonneg (2 * (x - bias) + s) (by omega)
    have hmod_hi : (2 * (x - bias) + s) % (2 * s) < 2 * s := Int.emod_lt_of_pos (2 * (x - bias) + s) (by omega)
    have hmul : 2 * s * ((2 * (x - bias) + s) / (2 * s)) = 2 * (((2 * (x - bias) + s) / (2 * s)) * s) := by
      rw [Int.mul_assoc, Int.mul_comm s]
    rw [hmul] at hdiv
    have hq_lo : 0 ≤ (2 * (x - bias) + s) / (2 * s) := Int.ediv_nonneg (by omega) (by omega)
    have hq_hi : (2 * (x - bias) + s) / (2 * s) ≤ qmax := by
      by_cases hle : (2 * (x - bias) + s) / (2 * s) ≤ qmax
      · exact hle
      · have hge : qmax + 1 ≤ (2 * (x - bias) + s) / (2 * s) := by omega
        have hm : (qmax + 1) * s ≤ ((2 * (x - bias) + s) / (2 * s)) * s :=
          Int.mul_le_mul_of_nonneg_right hge (by omega)
        have hexp : (qmax + 1) * s = qmax * s + s := by rw [Int.add_mul, Int.one_mul]
        omega
    have hclamp : clampInt ((2 * (x - bias) + s) / (2 * s)) 0 qmax = (2 * (x - bias) + s) / (2 * s) := by
      unfold clampInt
      have h1 : ¬((2 * (x - bias) + s) / (2 * s) < 0) := by omega
      have h2 : ¬((2 * (x - bias) + s) / (2 * s) > qmax) := by omega
      simp [h1, h2]
    rw [hclamp]
    omega

/-- Ideal exact-arithmetic worst-case affine TBE INT8 and INT4 dequantization error bounds
    (`lib/ml/cuda_tbe_quant.aln`, zero floating-point rounding slack). -/
theorem quantTbe_u8_u4_error_bounds (x bias s : Int) (hs : 0 < s) :
    (bias ≤ x ∧ x ≤ bias + 255 * s →
      -s ≤ 2 * (dequantAffine (quantTbeU8 x bias s) bias s - x) ∧
      2 * (dequantAffine (quantTbeU8 x bias s) bias s - x) ≤ s) ∧
    (bias ≤ x ∧ x ≤ bias + 15 * s →
      -s ≤ 2 * (dequantAffine (quantTbeU4 x bias s) bias s - x) ∧
      2 * (dequantAffine (quantTbeU4 x bias s) bias s - x) ≤ s) :=
  ⟨fun ⟨h1, h2⟩ => quantAffineUnsigned_error_bound x bias s 255 hs h1 h2,
   fun ⟨h1, h2⟩ => quantAffineUnsigned_error_bound x bias s 15 hs h1 h2⟩

/-- Exact zero quantization error on integer multiples of `scale` for both symmetric INT8 (`[-127, 127]`)
    and symmetric INT4 (`[-7, 7]`). -/
theorem quantSym_exact_on_multiples (k s : Int) (hs : 0 < s) :
    (-127 ≤ k ∧ k ≤ 127 →
      quantInt8Sym (k * s) s = k ∧ dequantSym (quantInt8Sym (k * s) s) s = k * s) ∧
    (-7 ≤ k ∧ k ≤ 7 →
      quantInt4Sym (k * s) s = k ∧ dequantSym (quantInt4Sym (k * s) s) s = k * s) := by
  have hexact : roundRneDiv (k * s) s = k := by
    have hb := roundRneDiv_error_bound (k * s) s hs
    have hdiff : 2 * (roundRneDiv (k * s) s * s - k * s) = 2 * (roundRneDiv (k * s) s - k) * s := by
      rw [← Int.sub_mul, Int.mul_assoc]
    rw [hdiff] at hb
    by_cases heq : roundRneDiv (k * s) s = k
    · exact heq
    · by_cases hgt : k < roundRneDiv (k * s) s
      · have hge : 1 ≤ roundRneDiv (k * s) s - k := by omega
        have hm : 2 * 1 * s ≤ 2 * (roundRneDiv (k * s) s - k) * s :=
          Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        omega
      · have hle : roundRneDiv (k * s) s - k ≤ -1 := by omega
        have hm : 2 * (roundRneDiv (k * s) s - k) * s ≤ 2 * (-1) * s :=
          Int.mul_le_mul_of_nonneg_right (by omega) (by omega)
        omega
  have hns : ¬(s ≤ 0) := by omega
  constructor
  · intro ⟨hlo, hhi⟩
    have hq : quantInt8Sym (k * s) s = k := by
      unfold quantInt8Sym clampInt
      rw [hexact]
      have h1 : ¬(k < -127) := by omega
      have h2 : ¬(k > 127) := by omega
      simp [h1, h2]
    exact ⟨hq, by unfold dequantSym; simp [hns, hq]⟩
  · intro ⟨hlo, hhi⟩
    have hq : quantInt4Sym (k * s) s = k := by
      unfold quantInt4Sym clampInt
      rw [hexact]
      have h1 : ¬(k < -7) := by omega
      have h2 : ¬(k > 7) := by omega
      simp [h1, h2]
    exact ⟨hq, by unfold dequantSym; simp [hns, hq]⟩

/-! ### Rounded-Arithmetic Affine TBE Error Bounds (Parameterized Rounding Budgets)

In `lib/ml/cuda_tbe_quant.aln`, `scale` is stored in IEEE-754 f32, quantization multiplies
`(x - bias)` in f64 by a rounded reciprocal `inv_s = 1.0 / scale`, and reconstruction computes
`f32(bias + q * scale)`. Using a common positive integer scaling denominator `D > 0`
(e.g. `D = 2^27` for exact dyadic representation of finite f32 values), we parameterize the
proof over assumed rounding budgets `eps_q` and `eps_r` (not mechanized IEEE-754 bit-level
rounding proofs):
- `scaled_num` representing `D * ((x - bias) * inv_s)` with assumed reciprocal-multiply budget
  `|scaled_num / D - (x - bias) / s| ≤ eps_q / D` (cleared: `|scaled_num * s - D * (x - bias)| ≤ eps_q * s`),
- `q = clamp(floor(scaled_num / D + 0.5), 0, qmax)`,
- `deq_num` representing `D * f32(bias + q * s)` with assumed reconstruction budget
  `|deq_num - D * (bias + q * s)| ≤ eps_r`.
The theorem below proves `|deq_rounded - x| ≤ s / 2 + s * (eps_q / D) + (eps_r / D)` conditionally
on those budgets. -/

/-- Rounded affine unsigned quantizer operating on a fixed-denominator scaled numerator
    `scaled_num` (representing `D * ((x - bias) * inv_s)` with `D > 0`), computing
    `clamp(floor(scaled_num / D + 0.5), 0, qmax)`. -/
def quantAffineRounded (scaled_num D qmax : Int) : Int :=
  if D ≤ 0 || scaled_num ≤ 0 then 0
  else clampInt ((2 * scaled_num + D) / (2 * D)) 0 qmax

/-- Conditional rounded-arithmetic affine TBE error bound under assumed parameterized rounding
    budgets `eps_q / D` (reciprocal-multiply) and `eps_r / D` (reconstruction), not a mechanized
    IEEE-754 bit-level proof:
    `|deq_rounded - x| ≤ s / 2 + s * (eps_q / D) + (eps_r / D)` (in cleared-denominator form:
    `|2 * (deq_num - D * x)| ≤ D * s + 2 * s * eps_q + 2 * eps_r`).
    Holds even when `q` clamps to `0` or `qmax` for any in-range `x ∈ [bias, bias + qmax * s]`. -/
theorem quantAffineRounded_error_bound
    (x bias s qmax D scaled_num deq_num eps_q eps_r : Int)
    (hs : 0 < s) (hD : 0 < D)
    (heq_nonneg : 0 ≤ eps_q)
    (hlo : bias ≤ x) (hhi : x ≤ bias + qmax * s)
    (hrecip_lo : -(eps_q * s) ≤ scaled_num * s - D * (x - bias))
    (hrecip_hi : scaled_num * s - D * (x - bias) ≤ eps_q * s)
    (hrecon_lo : -eps_r ≤ deq_num - D * (bias + quantAffineRounded scaled_num D qmax * s))
    (hrecon_hi : deq_num - D * (bias + quantAffineRounded scaled_num D qmax * s) ≤ eps_r) :
    -(D * s + 2 * s * eps_q + 2 * eps_r) ≤ 2 * (deq_num - D * x) ∧
    2 * (deq_num - D * x) ≤ D * s + 2 * s * eps_q + 2 * eps_r := by
  have hmul2 : 2 * s * eps_q = 2 * (s * eps_q) := Int.mul_assoc 2 s eps_q
  have hmid :
      -(D * s + 2 * (s * eps_q)) ≤ 2 * (D * (bias + quantAffineRounded scaled_num D qmax * s) - D * x) ∧
      2 * (D * (bias + quantAffineRounded scaled_num D qmax * s) - D * x) ≤ D * s + 2 * (s * eps_q) := by
    have hrewrite :
        D * (bias + quantAffineRounded scaled_num D qmax * s) - D * x =
        (quantAffineRounded scaled_num D qmax * D) * s - D * (x - bias) := by
      rw [Int.mul_add, Int.mul_sub]
      have h1 : D * (quantAffineRounded scaled_num D qmax * s) =
                (quantAffineRounded scaled_num D qmax * D) * s := by
        rw [← Int.mul_assoc, Int.mul_comm D (quantAffineRounded scaled_num D qmax)]
      omega
    rw [hrewrite]
    have hDs : 0 ≤ D * s := Int.mul_nonneg (by omega) (by omega)
    have hse : 0 ≤ s * eps_q := Int.mul_nonneg (by omega) heq_nonneg
    have hcomm : eps_q * s = s * eps_q := Int.mul_comm eps_q s
    by_cases hsn : scaled_num ≤ 0
    · have hq0 : quantAffineRounded scaled_num D qmax = 0 := by
        unfold quantAffineRounded
        have hc : (decide (D ≤ 0) || decide (scaled_num ≤ 0)) = true := by simp [hsn]
        simp [hc]
      rw [hq0, Int.zero_mul, Int.zero_mul]
      have hsn_s : scaled_num * s ≤ 0 := Int.mul_nonpos_of_nonpos_of_nonneg hsn (by omega)
      have hDx : 0 ≤ D * (x - bias) := Int.mul_nonneg (by omega) (by omega)
      omega
    · have hqeq : quantAffineRounded scaled_num D qmax = clampInt ((2 * scaled_num + D) / (2 * D)) 0 qmax := by
        unfold quantAffineRounded
        have hnotD : ¬(D ≤ 0) := by omega
        have hc : (decide (D ≤ 0) || decide (scaled_num ≤ 0)) = false := by simp [hnotD, hsn]
        simp [hc]
      have hdiv := Int.emod_add_mul_ediv (2 * scaled_num + D) (2 * D)
      have hmod_lo : 0 ≤ (2 * scaled_num + D) % (2 * D) :=
        Int.emod_nonneg (2 * scaled_num + D) (by omega)
      have hmod_hi : (2 * scaled_num + D) % (2 * D) < 2 * D :=
        Int.emod_lt_of_pos (2 * scaled_num + D) (by omega)
      have hmul : 2 * D * ((2 * scaled_num + D) / (2 * D)) = 2 * (((2 * scaled_num + D) / (2 * D)) * D) := by
        rw [Int.mul_assoc, Int.mul_comm D]
      rw [hmul] at hdiv
      have hqraw_lo : 0 ≤ (2 * scaled_num + D) / (2 * D) := Int.ediv_nonneg (by omega) (by omega)
      by_cases hqhi : (2 * scaled_num + D) / (2 * D) ≤ qmax
      · have hqcl : quantAffineRounded scaled_num D qmax = (2 * scaled_num + D) / (2 * D) := by
          rw [hqeq]; unfold clampInt
          have h1 : ¬((2 * scaled_num + D) / (2 * D) < 0) := by omega
          have h2 : ¬((2 * scaled_num + D) / (2 * D) > qmax) := by omega
          simp [h1, h2]
        rw [hqcl]
        have hstep_lo : -D ≤ 2 * (((2 * scaled_num + D) / (2 * D)) * D - scaled_num) := by omega
        have hstep_hi : 2 * (((2 * scaled_num + D) / (2 * D)) * D - scaled_num) ≤ D := by omega
        have hmul_lo := Int.mul_le_mul_of_nonneg_right hstep_lo (by omega : 0 ≤ s)
        have hmul_hi := Int.mul_le_mul_of_nonneg_right hstep_hi (by omega : 0 ≤ s)
        have hexp :
            2 * (((2 * scaled_num + D) / (2 * D)) * D - scaled_num) * s =
            2 * ((((2 * scaled_num + D) / (2 * D)) * D) * s - scaled_num * s) := by
          rw [Int.mul_assoc, Int.sub_mul]
        rw [hexp, Int.neg_mul] at hmul_lo
        rw [hexp] at hmul_hi
        omega
      · have hqcl : quantAffineRounded scaled_num D qmax = qmax := by
          rw [hqeq]; unfold clampInt
          have h1 : ¬((2 * scaled_num + D) / (2 * D) < 0) := by omega
          have h2 : (2 * scaled_num + D) / (2 * D) > qmax := by omega
          simp [h1, h2]
        rw [hqcl]
        have hge : qmax + 1 ≤ (2 * scaled_num + D) / (2 * D) := by omega
        have hm1 : (qmax + 1) * D ≤ ((2 * scaled_num + D) / (2 * D)) * D :=
          Int.mul_le_mul_of_nonneg_right hge (by omega)
        have hexp1 : (qmax + 1) * D = qmax * D + D := by rw [Int.add_mul, Int.one_mul]
        have hqD_le : qmax * D ≤ scaled_num := by omega
        have hqDs_le : (qmax * D) * s ≤ scaled_num * s :=
          Int.mul_le_mul_of_nonneg_right hqD_le (by omega)
        have hxD_le : D * (x - bias) ≤ (qmax * D) * s := by
          have hm2 : D * (x - bias) ≤ D * (qmax * s) :=
            Int.mul_le_mul_of_nonneg_left (by omega) (by omega)
          have hass : D * (qmax * s) = (qmax * D) * s := by
            rw [← Int.mul_assoc, Int.mul_comm D qmax]
          omega
        omega
  omega

/-- Setting `eps_q = 0` and `eps_r = 0` in `quantAffineRounded_error_bound` recovers the exact
    ideal-arithmetic `scale / 2` bound (`|2 * (deq - x)| ≤ s`). -/
theorem quantAffineRounded_reduces_to_ideal
    (x bias s qmax D scaled_num deq_num : Int)
    (hs : 0 < s) (hD : 0 < D)
    (hlo : bias ≤ x) (hhi : x ≤ bias + qmax * s)
    (hrecip : scaled_num * s = D * (x - bias))
    (hrecon : deq_num = D * (bias + quantAffineRounded scaled_num D qmax * s)) :
    -(D * s) ≤ 2 * (deq_num - D * x) ∧ 2 * (deq_num - D * x) ≤ D * s := by
  have hb := quantAffineRounded_error_bound x bias s qmax D scaled_num deq_num 0 0
    hs hD (Int.le_refl 0) hlo hhi
    (by omega) (by omega) (by omega) (by omega)
  simp only [Int.mul_zero, Int.add_zero] at hb
  exact hb

/-- Conditional rounded-arithmetic specialization to affine TBE INT8 (`qmax = 255`) and INT4
    (`qmax = 15`) under assumed parameterized rounding budgets `eps_q / D` and `eps_r / D`
    (not mechanized IEEE-754 bit-level rounding proofs). -/
theorem quantTbe_u8_u4_rounded_error_bounds
    (x bias s D scaled_num deq_num eps_q eps_r : Int)
    (hs : 0 < s) (hD : 0 < D) (heq_nonneg : 0 ≤ eps_q)
    (hrecip_lo : -(eps_q * s) ≤ scaled_num * s - D * (x - bias))
    (hrecip_hi : scaled_num * s - D * (x - bias) ≤ eps_q * s) :
    (bias ≤ x ∧ x ≤ bias + 255 * s ∧
      -eps_r ≤ deq_num - D * (bias + quantAffineRounded scaled_num D 255 * s) ∧
      deq_num - D * (bias + quantAffineRounded scaled_num D 255 * s) ≤ eps_r →
      -(D * s + 2 * s * eps_q + 2 * eps_r) ≤ 2 * (deq_num - D * x) ∧
      2 * (deq_num - D * x) ≤ D * s + 2 * s * eps_q + 2 * eps_r) ∧
    (bias ≤ x ∧ x ≤ bias + 15 * s ∧
      -eps_r ≤ deq_num - D * (bias + quantAffineRounded scaled_num D 15 * s) ∧
      deq_num - D * (bias + quantAffineRounded scaled_num D 15 * s) ≤ eps_r →
      -(D * s + 2 * s * eps_q + 2 * eps_r) ≤ 2 * (deq_num - D * x) ∧
      2 * (deq_num - D * x) ≤ D * s + 2 * s * eps_q + 2 * eps_r) :=
  ⟨fun ⟨h1, h2, h3, h4⟩ =>
      quantAffineRounded_error_bound x bias s 255 D scaled_num deq_num eps_q eps_r
        hs hD heq_nonneg h1 h2 hrecip_lo hrecip_hi h3 h4,
   fun ⟨h1, h2, h3, h4⟩ =>
      quantAffineRounded_error_bound x bias s 15 D scaled_num deq_num eps_q eps_r
        hs hD heq_nonneg h1 h2 hrecip_lo hrecip_hi h3 h4⟩

/-- Concrete IEEE-754 f32 INT4 slack witness matching the live `lib/ml/cuda_tbe_quant.aln` repro
    for row `[0, 0.7666667103767395, 1]` (exact dyadic integers scaled by `2^27`):
    - `s = 8947849` (`f32(1/15) = 8947849 * 2^-27 = 0.06666667014360428`),
    - `x = 102900264` (`0.7666667103767395 * 2^27`),
    - `q = 12` (`quantAffineRounded x s 15 = 12`, `12 * s = 107374188`),
    - `deq_f32 = 107374192` (`f32(12 * s) = 107374192 * 2^-27 = 0.8000000715255737`),
    - `eps_q = 0`, `eps_r = 4` (`deq_f32 - 12 * s = 4`).
    Derives the rounded bound directly by instantiating `quantTbe_u8_u4_rounded_error_bounds`
    (with `D = s`, `scaled_num = x`, `deq_num = s * deq_f32`, `eps_q = 0`, `eps_r = s * 4`),
    showing `2 * (deq_f32 - x) = 8947856 > 8947849 = s` (strictly exceeding ideal `scale / 2`
    by `7` units of `2^-28`) while satisfying `2 * (deq_f32 - x) < s + 2 * eps_r = 8947857`
    strictly with zero `+1` padding. -/
theorem quantTbe_u4_f32_slack_witness :
    let s : Int := 8947849
    let x : Int := 102900264
    let q : Int := quantAffineRounded x s 15
    let deq_exact : Int := q * s
    let deq_f32 : Int := 107374192
    let eps_r : Int := 4
    q = 12 ∧
    deq_exact = 107374188 ∧
    deq_f32 - deq_exact = eps_r ∧
    2 * (deq_f32 - x) > s ∧
    2 * (deq_f32 - x) ≤ s + 2 * eps_r ∧
    2 * (deq_f32 - x) < s + 2 * eps_r := by
  intro s x q deq_exact deq_f32 eps_r
  have hq : q = 12 := by decide
  have hb := (quantTbe_u8_u4_rounded_error_bounds x 0 s s x (s * deq_f32) 0 (s * eps_r)
    (by decide) (by decide) (by decide) (by decide) (by decide)).2
    ⟨by decide, by decide, by decide, by decide⟩
  have hbound : 2 * (deq_f32 - x) ≤ s + 2 * eps_r := by
    have hhi := hb.2
    have hlhs : 2 * (s * deq_f32 - s * x) = s * (2 * (deq_f32 - x)) := by omega
    have hrhs : s * s + 2 * s * 0 + 2 * (s * eps_r) = s * (s + 2 * eps_r) := by omega
    rw [hlhs, hrhs] at hhi
    exact Int.le_of_mul_le_mul_left hhi (by decide : (0 : Int) < s)
  exact ⟨hq, by decide, by decide, by decide, hbound, by decide⟩

/-! ## 6. Fisher-Yates Epoch Shuffle & Mid-Epoch Checkpoint Resume Conservation -/

/-- A valid epoch sample permutation over `[0, N)`, modeling `make-epoch-perm` in
    `lib/ml/recsys_dataloader.aln` (length `N`, pairwise distinct, covering every `idx < N`). -/
def EpochPerm (seq : List Nat) (N : Nat) : Prop :=
  seq.length = N ∧ seq.Nodup ∧ ∀ idx, idx < N → idx ∈ seq

/-- Identity range `[0, N)` is a valid `EpochPerm` (no-shuffle case `do-shuffle = nil`). -/
theorem epoch_perm_identity (N : Nat) :
    EpochPerm (List.range N) N := by
  refine ⟨List.length_range, List.nodup_range, ?_⟩
  intro idx hidx
  exact List.mem_range.mpr hidx

/-- In-bounds swap of positions `i` and `j` in `xs`, matching the swap step of `shuffle-loop`
    in `lib/ml/recsys_dataloader.aln` (lines 153-161). -/
def swapAt (xs : List Nat) (i j : Nat) : List Nat :=
  if hi : i < xs.length then
    if hj : j < xs.length then
      (xs.set i (xs[j]'hj)).set j (xs[i]'hi)
    else xs
  else xs

/-- Iterated Fisher-Yates shuffle loop matching `shuffle-loop` in `lib/ml/recsys_dataloader.aln`
    (lines 153-161), parameterized over any deterministic hash `h : Nat → Nat → Nat` and `seed`. -/
def fisherYatesLoop (h : Nat → Nat → Nat) (seed : Nat) : Nat → List Nat → List Nat
  | 0, xs => xs
  | i + 1, xs =>
    let j := h (i + 1) seed % (i + 2)
    fisherYatesLoop h seed i (swapAt xs (i + 1) j)

/-- Full epoch Fisher-Yates shuffle matching `make-epoch-perm` in `lib/ml/recsys_dataloader.aln`
    (lines 164-168) for any dataset size `N`, hash function `h`, and epoch-mixed `seed`. -/
def fisherYatesShuffle (h : Nat → Nat → Nat) (N seed : Nat) : List Nat :=
  fisherYatesLoop h seed (N - 1) (List.range N)

/-- `swapAt` preserves exact list length. -/
theorem swapAt_length (xs : List Nat) (i j : Nat) :
    (swapAt xs i j).length = xs.length := by
  unfold swapAt
  split
  · split
    · simp
    · rfl
  · rfl

/-- Element-level characterization of `swapAt` for in-bounds indices `i, j < xs.length`. -/
theorem swapAt_getElem (xs : List Nat) (i j k : Nat)
    (hi : i < xs.length) (hj : j < xs.length) (hk : k < (swapAt xs i j).length) :
    (swapAt xs i j)[k]'hk =
      if k = j then xs[i]'hi
      else if k = i then xs[j]'hj
      else xs[k]'(by rw [swapAt_length] at hk; exact hk) := by
  have hk' : k < xs.length := by rw [swapAt_length] at hk; exact hk
  have hdef : swapAt xs i j = (xs.set i (xs[j]'hj)).set j (xs[i]'hi) := by
    simp [swapAt, hi, hj]
  have h1 : (swapAt xs i j)[k]'hk = ((xs.set i (xs[j]'hj)).set j (xs[i]'hi))[k]'(by simp [hk']) := by
    simp [hdef]
  rw [h1, List.getElem_set]
  split
  · rename_i hkj
    have hkj' : k = j := hkj.symm
    simp [hkj']
  · rename_i hne
    have hkj' : k ≠ j := fun heq => hne heq.symm
    simp only [hkj', ite_false]
    rw [List.getElem_set]
    split
    · rename_i hki
      have hki' : k = i := hki.symm
      simp [hki']
    · rename_i hnei
      have hki' : k ≠ i := fun heq => hnei heq.symm
      simp [hki']

/-- Helper: indexing into a `Nodup` list is injective. -/
theorem nodup_getElem_inj {α : Type} (xs : List α) (hnd : xs.Nodup)
    (i j : Nat) (hi : i < xs.length) (hj : j < xs.length) (heq : xs[i]'hi = xs[j]'hj) :
    i = j := by
  induction xs generalizing i j with
  | nil => simp at hi
  | cons a tl ih =>
    rw [List.nodup_cons] at hnd
    cases i with
    | zero =>
      cases j with
      | zero => rfl
      | succ j =>
        simp only [List.getElem_cons_zero, List.getElem_cons_succ] at heq
        have hmem : a ∈ tl := heq ▸ List.getElem_mem (by simp at hj; omega)
        exact absurd hmem hnd.1
    | succ i =>
      cases j with
      | zero =>
        simp only [List.getElem_cons_zero, List.getElem_cons_succ] at heq
        have hmem : a ∈ tl := heq.symm ▸ List.getElem_mem (by simp at hi; omega)
        exact absurd hmem hnd.1
      | succ j =>
        simp only [List.getElem_cons_succ] at heq
        have h := ih hnd.2 i j (by simp at hi; omega) (by simp at hj; omega) heq
        omega

/-- Helper: a list with injective `getElem` is `Nodup`. -/
theorem nodup_of_getElem_inj {α : Type} (xs : List α)
    (hinj : ∀ i j (hi : i < xs.length) (hj : j < xs.length), xs[i]'hi = xs[j]'hj → i = j) :
    xs.Nodup := by
  induction xs with
  | nil => exact List.nodup_nil
  | cons a tl ih =>
    rw [List.nodup_cons]
    constructor
    · intro hmem
      obtain ⟨k, hk, hget⟩ := List.getElem_of_mem hmem
      have h0 := hinj 0 (k + 1) (by simp) (by simp; omega) (by simpa using hget.symm)
      omega
    · apply ih
      intro i j hi hj heq
      have h := hinj (i + 1) (j + 1) (by simp; omega) (by simp; omega) (by simpa using heq)
      omega

/-- Any single `swapAt` preserves the `EpochPerm` invariant (`length = N`, `Nodup`, full `[0, N)` coverage). -/
theorem swapAt_preserves_epoch_perm (xs : List Nat) (N i j : Nat) (hp : EpochPerm xs N) :
    EpochPerm (swapAt xs i j) N := by
  by_cases hi : i < xs.length
  · by_cases hj : j < xs.length
    · refine ⟨by rw [swapAt_length]; exact hp.1, ?_, ?_⟩
      · apply nodup_of_getElem_inj
        intro k1 k2 hk1 hk2 heq
        let p : Nat → Nat := fun k => if k = j then i else if k = i then j else k
        have hp_lt : ∀ k, k < xs.length → p k < xs.length := by
          intro k hk; dsimp only [p]; split
          · exact hi
          · split
            · exact hj
            · exact hk
        have hp_get : ∀ k (hk : k < (swapAt xs i j).length),
            (swapAt xs i j)[k]'hk = xs[p k]'(hp_lt k (by rw [swapAt_length] at hk; exact hk)) := by
          intro k hk
          rw [swapAt_getElem xs i j k hi hj hk]
          dsimp only [p]
          split
          · rfl
          · split <;> rfl
        have hp_inv : ∀ k, p (p k) = k := by
          intro k; dsimp only [p]
          split
          · rename_i hkj; split
            · rename_i hij; omega
            · simp [hkj]
          · split
            · rename_i hne hki; simp [hki]
            · rename_i hnej hnei; rfl
        rw [hp_get k1 hk1, hp_get k2 hk2] at heq
        have hpeq := nodup_getElem_inj xs hp.2.1 (p k1) (p k2) _ _ heq
        have hinv : p (p k1) = p (p k2) := congrArg p hpeq
        rw [hp_inv k1, hp_inv k2] at hinv
        exact hinv
      · intro idx hidx
        have hmem : idx ∈ xs := hp.2.2 idx hidx
        obtain ⟨k, hk, hget⟩ := List.getElem_of_mem hmem
        by_cases hki : k = i
        · subst hki
          have hj' : j < (swapAt xs k j).length := by rw [swapAt_length]; exact hj
          have hg := swapAt_getElem xs k j j hi hj hj'
          simp only [ite_true] at hg
          rw [← hget, ← hg]
          exact List.getElem_mem hj'
        · by_cases hkj : k = j
          · subst hkj
            have hi' : i < (swapAt xs i k).length := by rw [swapAt_length]; exact hi
            have hg := swapAt_getElem xs i k i hi hj hi'
            have hne : i ≠ k := fun heq => hki heq.symm
            simp only [hne, ite_false, ite_true] at hg
            rw [← hget, ← hg]
            exact List.getElem_mem hi'
          · have hk' : k < (swapAt xs i j).length := by rw [swapAt_length]; exact hk
            have hg := swapAt_getElem xs i j k hi hj hk'
            simp only [hkj, hki, ite_false] at hg
            rw [← hget, ← hg]
            exact List.getElem_mem hk'
    · simp [swapAt, hi, hj]; exact hp
  · simp [swapAt, hi]; exact hp

/-- Any number of Fisher-Yates loop iterations preserves `EpochPerm`. -/
theorem fisherYatesLoop_preserves_epoch_perm (h : Nat → Nat → Nat) (seed k N : Nat)
    (xs : List Nat) (hp : EpochPerm xs N) :
    EpochPerm (fisherYatesLoop h seed k xs) N := by
  induction k generalizing xs with
  | zero => exact hp
  | succ k ih =>
    unfold fisherYatesLoop
    exact ih (swapAt xs (k + 1) (h (k + 1) seed % (k + 2))) (swapAt_preserves_epoch_perm xs N _ _ hp)

/-- Main Fisher-Yates theorem: `fisherYatesShuffle h N seed` (modeling `make-epoch-perm` in
    `lib/ml/recsys_dataloader.aln`) ALWAYS yields a genuine `EpochPerm seq N` (every `idx < N`
    appears strictly once, `Nodup`, `length = N`) for EVERY hash function `h`, size `N`, and `seed`. -/
theorem fisherYatesShuffle_epoch_perm (h : Nat → Nat → Nat) (N seed : Nat) :
    EpochPerm (fisherYatesShuffle h N seed) N :=
  fisherYatesLoop_preserves_epoch_perm h seed (N - 1) N (List.range N) (epoch_perm_identity N)

/-- Split-at-checkpoint concatenation conservation: `take k seq ++ drop k seq = seq`. -/
theorem checkpoint_split_concat {α : Type} (seq : List α) (k : Nat) :
    seq.take k ++ seq.drop k = seq :=
  List.take_append_drop k seq

/-- Split-at-checkpoint length conservation for any cursor `k ≤ N`. -/
theorem checkpoint_split_lengths {α : Type} (seq : List α) (k : Nat) (hk : k ≤ seq.length) :
    (seq.take k).length + (seq.drop k).length = seq.length ∧
    (seq.take k).length = k ∧
    (seq.drop k).length = seq.length - k := by
  have htake : (seq.take k).length = k := by
    rw [List.length_take]
    exact Nat.min_eq_left hk
  have hdrop : (seq.drop k).length = seq.length - k := List.length_drop
  omega

/-- Zero duplicated samples on mid-epoch resume: for any `Nodup` permutation,
    `take k seq` and `drop k seq` are strictly disjoint. -/
theorem checkpoint_split_disjoint {α : Type} (seq : List α) (k : Nat) (hnd : seq.Nodup) :
    ∀ x, x ∈ seq.take k → x ∉ seq.drop k := by
  have h1 : (seq.take k ++ seq.drop k).Nodup := by
    rw [List.take_append_drop]
    exact hnd
  rw [List.nodup_append] at h1
  intro x hpre hpost
  exact h1.2.2 x hpre x hpost rfl

/-- Zero skipped samples on mid-epoch resume: every `idx < N` appears in `take k seq` or `drop k seq`. -/
theorem checkpoint_split_complete (seq : List Nat) (N k : Nat) (hp : EpochPerm seq N)
    (idx : Nat) (hidx : idx < N) :
    idx ∈ seq.take k ∨ idx ∈ seq.drop k := by
  have hmem : idx ∈ seq.take k ++ seq.drop k := by
    rw [List.take_append_drop]
    exact hp.2.2 idx hidx
  exact List.mem_append.mp hmem

/-- Exact single-visit guarantee across mid-epoch resume: every `idx < N` lies in strictly one of
    `pre = take k seq` or `post = drop k seq`. -/
theorem checkpoint_split_unique_visit (seq : List Nat) (N k : Nat) (hp : EpochPerm seq N)
    (idx : Nat) (hidx : idx < N) :
    (idx ∈ seq.take k ∧ idx ∉ seq.drop k) ∨ (idx ∉ seq.take k ∧ idx ∈ seq.drop k) := by
  have hdisj := checkpoint_split_disjoint seq k hp.2.1
  cases checkpoint_split_complete seq N k hp idx hidx with
  | inl hpre => exact Or.inl ⟨hpre, hdisj idx hpre⟩
  | inr hpost => exact Or.inr ⟨fun hpre => hdisj idx hpre hpost, hpost⟩

/-- Raw-permutation prefix before index `cursor * batchSize` (covering all `N` samples,
    i.e. `dropLast = false`). For the live `floor(N/B)` dropped-tail loader in
    `lib/ml/recsys_dataloader.aln`, see `emittedEpoch` / `emittedSeekPre` below. -/
def seekPre (seq : List Nat) (cursor batchSize : Nat) : List Nat :=
  seq.take (cursor * batchSize)

/-- Raw-permutation suffix from index `cursor * batchSize` onward (covering all `N` samples,
    i.e. `dropLast = false`). For the live `floor(N/B)` dropped-tail loader in
    `lib/ml/recsys_dataloader.aln`, see `emittedEpoch` / `emittedSeekPost` below. -/
def seekPost (seq : List Nat) (cursor batchSize : Nat) : List Nat :=
  seq.drop (cursor * batchSize)

/-- Raw-permutation (`dropLast = false`) seek-resume conservation on a Fisher-Yates shuffled epoch:
    concatenation restores the exact epoch permutation, zero samples are skipped or duplicated,
    and the remaining raw sample count is `N - min N (cursor * batchSize)`. For the live
    `num_batches = N / B` dropped-tail loader (`lib/ml/recsys_dataloader.aln`), see
    `fisherYates_dropped_tail_seek_conservation` below. -/
theorem fisherYates_seek_resume_conservation (h : Nat → Nat → Nat) (N seed cursor batchSize : Nat) :
    let seq := fisherYatesShuffle h N seed
    let pre := seekPre seq cursor batchSize
    let post := seekPost seq cursor batchSize
    pre ++ post = seq ∧
    post.length = N - min N (cursor * batchSize) ∧
    (∀ idx, idx < N → (idx ∈ pre ∧ idx ∉ post) ∨ (idx ∉ pre ∧ idx ∈ post)) := by
  have hp := fisherYatesShuffle_epoch_perm h N seed
  refine ⟨List.take_append_drop _ _, ?_, ?_⟩
  · simp only [seekPost, List.length_drop, hp.1]
    omega
  · intro idx hidx
    exact checkpoint_split_unique_visit (fisherYatesShuffle h N seed) N (cursor * batchSize) hp idx hidx

/-! ### Abstract Multi-Worker Stride-Shard Partition Specification

The theorems below specify stride partitioning (`pos % W = w`) over any `EpochPerm` (such as
`fisherYatesShuffle h N seed`), providing a reusable formal contract for multi-worker distributed
epoch sharding on top of `recsys_dataloader.aln`. -/

/-- Stride-partitioned shard slice for worker `w` out of `W` workers, starting at global position `pos`. -/
def shardSliceAux (pos w W : Nat) : List Nat → List Nat
  | [] => []
  | x :: xs =>
    if pos % W = w then x :: shardSliceAux (pos + 1) w W xs
    else shardSliceAux (pos + 1) w W xs

/-- Elements assigned to shard `w` out of `W` shards under stride partitioning. -/
def shardSlice (seq : List Nat) (w W : Nat) : List Nat :=
  shardSliceAux 0 w W seq

/-- Membership characterization for `shardSliceAux`: `x` is in shard `w` iff it sits at some position
    `i` with `(pos + i) % W = w`. -/
theorem shardSliceAux_mem_iff (pos w W : Nat) (seq : List Nat) (x : Nat) :
    x ∈ shardSliceAux pos w W seq ↔
      ∃ i, i < seq.length ∧ (pos + i) % W = w ∧ seq[i]! = x := by
  induction seq generalizing pos with
  | nil =>
    simp [shardSliceAux]
  | cons a tl ih =>
    unfold shardSliceAux
    split
    · rename_i hmod
      constructor
      · intro hm
        cases hm with
        | head => exact ⟨0, by simp, by simpa using hmod, rfl⟩
        | tail _ htl =>
          obtain ⟨i, hi, hm', heq⟩ := (ih (pos + 1)).mp htl
          refine ⟨i + 1, by simp; omega, ?_, by simpa using heq⟩
          have hassoc : pos + (i + 1) = pos + 1 + i := by omega
          rw [hassoc]; exact hm'
      · intro ⟨i, hi, hm', heq⟩
        cases i with
        | zero =>
          simp at heq
          subst heq
          exact List.Mem.head _
        | succ i =>
          apply List.Mem.tail
          apply (ih (pos + 1)).mpr
          refine ⟨i, by simp at hi; omega, ?_, by simpa using heq⟩
          have hassoc : pos + 1 + i = pos + (i + 1) := by omega
          rw [hassoc]; exact hm'
    · rename_i hne
      constructor
      · intro htl
        obtain ⟨i, hi, hm', heq⟩ := (ih (pos + 1)).mp htl
        refine ⟨i + 1, by simp; omega, ?_, by simpa using heq⟩
        have hassoc : pos + (i + 1) = pos + 1 + i := by omega
        rw [hassoc]; exact hm'
      · intro ⟨i, hi, hm', heq⟩
        cases i with
        | zero =>
          simp at hm'
          exact absurd hm' hne
        | succ i =>
          apply (ih (pos + 1)).mpr
          refine ⟨i, by simp at hi; omega, ?_, by simpa using heq⟩
          have hassoc : pos + 1 + i = pos + (i + 1) := by omega
          rw [hassoc]; exact hm'

/-- Multi-shard partition disjointness: for `Nodup` epoch permutation `seq` and distinct shards
    `w1 ≠ w2`, no sample appears in both `shardSlice seq w1 W` and `shardSlice seq w2 W`. -/
theorem shard_partition_disjoint (seq : List Nat) (w1 w2 W : Nat)
    (hnd : seq.Nodup) (hne : w1 ≠ w2) (x : Nat)
    (h1 : x ∈ shardSlice seq w1 W) (h2 : x ∈ shardSlice seq w2 W) :
    False := by
  obtain ⟨i1, hi1, hm1, heq1⟩ := (shardSliceAux_mem_iff 0 w1 W seq x).mp h1
  obtain ⟨i2, hi2, hm2, heq2⟩ := (shardSliceAux_mem_iff 0 w2 W seq x).mp h2
  have hget1 : seq[i1]'hi1 = x := by
    simpa [getElem!_pos seq i1 hi1] using heq1
  have hget2 : seq[i2]'hi2 = x := by
    simpa [getElem!_pos seq i2 hi2] using heq2
  have hiEq : i1 = i2 := nodup_getElem_inj seq hnd i1 i2 hi1 hi2 (hget1.trans hget2.symm)
  subst hiEq
  omega

/-- Multi-shard completeness & uniqueness: for `W > 0`, every sample `idx < N` in `EpochPerm seq N`
    belongs to a unique shard `w < W`. -/
theorem shard_partition_unique_owner (seq : List Nat) (N W : Nat)
    (hp : EpochPerm seq N) (hW : 0 < W) (idx : Nat) (hidx : idx < N) :
    ∃ w, w < W ∧ idx ∈ shardSlice seq w W ∧
      ∀ w', idx ∈ shardSlice seq w' W → w' = w := by
  have hmem : idx ∈ seq := hp.2.2 idx hidx
  obtain ⟨i, hi, hget⟩ := List.getElem_of_mem hmem
  refine ⟨i % W, Nat.mod_lt i hW, ?_, ?_⟩
  · apply (shardSliceAux_mem_iff 0 (i % W) W seq idx).mpr
    refine ⟨i, hi, by simp, ?_⟩
    rw [getElem!_pos seq i hi]
    exact hget
  · intro w' hw'
    by_cases hEq : w' = i % W
    · exact hEq
    · exact absurd (shard_partition_disjoint seq w' (i % W) W hp.2.1 hEq idx hw'
        ((shardSliceAux_mem_iff 0 (i % W) W seq idx).mpr ⟨i, hi, by simp, by rw [getElem!_pos seq i hi]; exact hget⟩))
        (by decide)

/-- Sum of shard lengths over shards `0..k-1` starting at position `pos`. -/
def sumShardLengthsAux (pos : Nat) (seq : List Nat) (W : Nat) : Nat → Nat
  | 0 => 0
  | k + 1 => sumShardLengthsAux pos seq W k + (shardSliceAux pos k W seq).length

/-- Sum of shard lengths over shards `0..k-1`. -/
def sumShardLengths (seq : List Nat) (W k : Nat) : Nat :=
  sumShardLengthsAux 0 seq W k

/-- Sum of `(pre.length + post.length)` across shards `0..k-1` with per-shard cursors `ks`. -/
def sumShardSplit (seq : List Nat) (W : Nat) (ks : Nat → Nat) : Nat → Nat
  | 0 => 0
  | m + 1 => sumShardSplit seq W ks m +
             ((shardSlice seq m W).take (ks m)).length +
             ((shardSlice seq m W).drop (ks m)).length

/-- Multi-shard length conservation: for `W > 0`, summing shard lengths across all `W` shards equals `seq.length`. -/
theorem shard_sum_lengths_eq_total (seq : List Nat) (W : Nat) (hW : 0 < W) :
    sumShardLengths seq W W = seq.length := by
  have haux : ∀ (pos : Nat) (xs : List Nat) (k : Nat),
      sumShardLengthsAux pos xs W k = (xs.zipIdx pos).countP (fun p => decide (p.2 % W < k)) := by
    intro pos xs
    induction xs generalizing pos with
    | nil =>
      intro k
      induction k with
      | zero => rfl
      | succ k ih =>
        simp only [sumShardLengthsAux, shardSliceAux, List.length_nil, Nat.add_zero]
        exact ih
    | cons a tl ih =>
      intro k
      induction k with
      | zero =>
        have hz : ∀ (ys : List (Nat × Nat)), ys.countP (fun _ => false) = 0 := by
          intro ys; induction ys with
          | nil => rfl
          | cons _ t iht => simp [iht]
        simp only [sumShardLengthsAux, List.zipIdx_cons, Nat.not_lt_zero, decide_false]
        exact (hz ((a, pos) :: tl.zipIdx (pos + 1))).symm
      | succ k ihk =>
        have hrec := ih (pos + 1) (k + 1)
        have hrec0 := ih (pos + 1) k
        simp only [sumShardLengthsAux] at hrec ⊢
        rw [ihk]
        simp only [List.zipIdx_cons, List.countP_cons, shardSliceAux]
        by_cases heq : pos % W = k
        · simp only [heq, Nat.lt_succ_self, Nat.lt_irrefl, decide_true, decide_false,
                     ite_true, ite_false, Bool.false_eq_true, List.length_cons]
          omega
        · by_cases hlt : pos % W < k
          · have h1 : decide (pos % W < k + 1) = true := by simp; omega
            have h2 : decide (pos % W < k) = true := by simp; omega
            simp only [heq, h1, h2, ite_true, ite_false]
            omega
          · have h1 : decide (pos % W < k + 1) = false := by simp; omega
            have h2 : decide (pos % W < k) = false := by simp; omega
            simp only [heq, h1, h2, ite_false, Bool.false_eq_true]
            omega
  unfold sumShardLengths
  rw [haux 0 seq W]
  have hall : ∀ p ∈ seq.zipIdx 0, decide (p.2 % W < W) = true := by
    intro p _
    simp [Nat.mod_lt p.2 hW]
  rw [List.countP_eq_length.mpr hall, List.length_zipIdx]

/-- Multi-shard mid-epoch checkpoint conservation: summing `pre + post` across all `W` shards
    with arbitrary per-shard resume cursors `ks : Nat → Nat` equals `N`. -/
theorem shard_checkpoint_resume_conservation (seq : List Nat) (N W : Nat)
    (hp : EpochPerm seq N) (hW : 0 < W) (ks : Nat → Nat) :
    sumShardSplit seq W ks W = N := by
  have heq : ∀ m, sumShardSplit seq W ks m = sumShardLengths seq W m := by
    intro m
    induction m with
    | zero => rfl
    | succ m ih =>
      simp only [sumShardSplit, sumShardLengths, sumShardLengthsAux, shardSlice] at ih ⊢
      have hlen : ((shardSliceAux 0 m W seq).take (ks m)).length +
                  ((shardSliceAux 0 m W seq).drop (ks m)).length =
                  (shardSliceAux 0 m W seq).length := by
        rw [← List.length_append, List.take_append_drop]
      omega
  rw [heq W, shard_sum_lengths_eq_total seq W hW, hp.1]

/-- Batch boundary conservation: for `B > 0`, `N = (N / B) * B + (N % B)` with `N % B < B`,
    and `dropLast = false` covers all `N` samples in `ceil(N / B)` batches. -/
theorem batch_boundary_conservation (N B : Nat) (hB : 0 < B) :
    N = (N / B) * B + N % B ∧ N % B < B ∧ N ≤ ((N + B - 1) / B) * B := by
  refine ⟨?_, Nat.mod_lt N hB, ?_⟩
  · have h := Nat.div_add_mod N B
    rw [Nat.mul_comm] at h
    omega
  · have h := Nat.div_add_mod (N + B - 1) B
    have hm := Nat.mod_lt (N + B - 1) hB
    rw [Nat.mul_comm] at h
    omega

/-- Raw-permutation (`dropLast = false`) batch-cursor resume conservation: resuming at batch `b`
    of size `B > 0` leaves `N - min N (b * B)` raw samples. -/
theorem batch_resume_remaining_samples {α : Type} (seq : List α) (b B : Nat) :
    (seq.drop (b * B)).length = seq.length - min seq.length (b * B) ∧
    (b * B ≤ seq.length → b * B + (seq.drop (b * B)).length = seq.length) := by
  simp only [List.length_drop]
  omega

/-! ### Live `floor(N/B)` Dropped-Tail Dataloader Conservation (`lib/ml/recsys_dataloader.aln`)

In `lib/ml/recsys_dataloader.aln`, `num_batches = N / B` emits `floor(N / B)` full batches of
size `B` (`emittedEpoch`) and stops at EOF (`cursor = num_batches`), dropping the trailing
`N % B` samples (`droppedTail`). -/

/-- Full-batch emitted prefix of an epoch permutation (`floor(N / B) * B` samples). -/
def emittedEpoch (perm : List Nat) (B : Nat) : List Nat :=
  perm.take ((perm.length / B) * B)

/-- Trailing incomplete-batch samples dropped at EOF (`N % B` samples). -/
def droppedTail (perm : List Nat) (B : Nat) : List Nat :=
  perm.drop ((perm.length / B) * B)

/-- Samples already emitted by `recsys_dataloader.aln` before batch index `cursor`. -/
def emittedSeekPre (perm : List Nat) (cursor B : Nat) : List Nat :=
  (emittedEpoch perm B).take (cursor * B)

/-- Samples remaining to be emitted by `recsys_dataloader.aln` from batch index `cursor` to EOF
    (`cursor = perm.length / B`). -/
def emittedSeekPost (perm : List Nat) (cursor B : Nat) : List Nat :=
  (emittedEpoch perm B).drop (cursor * B)

/-- Exact partition of any epoch permutation into `emittedEpoch` (`floor(N/B) * B` samples) and
    `droppedTail` (`N % B < B` samples) for any `B > 0`. -/
theorem emitted_epoch_dropped_tail_partition (perm : List Nat) (B : Nat) (hB : 0 < B) :
    emittedEpoch perm B ++ droppedTail perm B = perm ∧
    (emittedEpoch perm B).length = (perm.length / B) * B ∧
    (droppedTail perm B).length = perm.length % B ∧
    (droppedTail perm B).length < B := by
  have hdiv := Nat.div_add_mod perm.length B
  rw [Nat.mul_comm] at hdiv
  have hle : (perm.length / B) * B ≤ perm.length := by omega
  have hmod : perm.length % B < B := Nat.mod_lt perm.length hB
  refine ⟨List.take_append_drop _ _, ?_, ?_, ?_⟩
  · simp only [emittedEpoch, List.length_take]
    omega
  · simp only [droppedTail, List.length_drop]
    omega
  · simp only [droppedTail, List.length_drop]
    omega

/-- At or past EOF (`cursor ≥ num_batches = perm.length / B`), zero emitted samples remain and
    `emittedSeekPre` equals the entire `emittedEpoch`. -/
theorem emitted_epoch_eof_at_num_batches (perm : List Nat) (cursor B : Nat)
    (heof : perm.length / B ≤ cursor) :
    emittedSeekPost perm cursor B = [] ∧
    emittedSeekPre perm cursor B = emittedEpoch perm B := by
  have hlen_le : (emittedEpoch perm B).length ≤ cursor * B := by
    have hmul : (perm.length / B) * B ≤ cursor * B := Nat.mul_le_mul_right B heof
    simp only [emittedEpoch, List.length_take]
    omega
  exact ⟨List.drop_eq_nil_of_le hlen_le, List.take_of_length_le hlen_le⟩

/-- Cursor-level emitted conservation and full-epoch conservation:
    `alreadyEmitted ++ remainingEmitted = emittedEpoch`,
    `alreadyEmitted ++ remainingEmitted ++ droppedTail = perm`, and
    `remainingEmitted.length = (numBatches - min numBatches cursor) * B`. -/
theorem emitted_epoch_cursor_conservation (perm : List Nat) (cursor B : Nat) (hB : 0 < B) :
    emittedSeekPre perm cursor B ++ emittedSeekPost perm cursor B = emittedEpoch perm B ∧
    emittedSeekPre perm cursor B ++ emittedSeekPost perm cursor B ++ droppedTail perm B = perm ∧
    (emittedSeekPost perm cursor B).length =
      ((perm.length / B) - min (perm.length / B) cursor) * B := by
  have hpart := emitted_epoch_dropped_tail_partition perm B hB
  have hcat : emittedSeekPre perm cursor B ++ emittedSeekPost perm cursor B = emittedEpoch perm B :=
    List.take_append_drop _ _
  refine ⟨hcat, ?_, ?_⟩
  · rw [hcat, hpart.1]
  · simp only [emittedSeekPost, List.length_drop, hpart.2.1]
    by_cases hle : cursor ≤ perm.length / B
    · have hmin : min (perm.length / B) cursor = cursor := Nat.min_eq_right hle
      rw [hmin, Nat.sub_mul]
    · have hge : perm.length / B ≤ cursor := by omega
      have hmin : min (perm.length / B) cursor = perm.length / B := Nat.min_eq_left hge
      have hmul : (perm.length / B) * B ≤ cursor * B := Nat.mul_le_mul_right B hge
      rw [hmin, Nat.sub_self, Nat.zero_mul]
      omega

/-- End-to-end Fisher-Yates dropped-tail dataloader conservation (`lib/ml/recsys_dataloader.aln`):
    for `B > 0`, `alreadyEmitted ++ remainingEmitted ++ tail = seq`, `tail.length = N % B < B`,
    and every sample `idx < N` belongs to strictly one of `alreadyEmitted`, `remainingEmitted`,
    or `tail` (zero skipped or duplicated samples). -/
theorem fisherYates_dropped_tail_seek_conservation
    (h : Nat → Nat → Nat) (N seed cursor B : Nat) (hB : 0 < B) :
    let seq := fisherYatesShuffle h N seed
    let alreadyEmitted := emittedSeekPre seq cursor B
    let remainingEmitted := emittedSeekPost seq cursor B
    let tail := droppedTail seq B
    alreadyEmitted ++ remainingEmitted ++ tail = seq ∧
    tail.length = N % B ∧
    tail.length < B ∧
    ∀ idx, idx < N →
      (idx ∈ alreadyEmitted ∧ idx ∉ remainingEmitted ∧ idx ∉ tail) ∨
      (idx ∉ alreadyEmitted ∧ idx ∈ remainingEmitted ∧ idx ∉ tail) ∨
      (idx ∉ alreadyEmitted ∧ idx ∉ remainingEmitted ∧ idx ∈ tail) := by
  have hp := fisherYatesShuffle_epoch_perm h N seed
  let seq := fisherYatesShuffle h N seed
  have hpart := emitted_epoch_dropped_tail_partition seq B hB
  have hcur := emitted_epoch_cursor_conservation seq cursor B hB
  have hnd_em : (emittedEpoch seq B).Nodup := by
    have hsplit := hpart.1
    have hnd : seq.Nodup := hp.2.1
    rw [← hsplit] at hnd
    exact (List.nodup_append.mp hnd).1
  have hdisj_et : ∀ x, x ∈ emittedEpoch seq B → x ∉ droppedTail seq B :=
    checkpoint_split_disjoint seq ((seq.length / B) * B) hp.2.1
  have hdisj_pr : ∀ x, x ∈ emittedSeekPre seq cursor B → x ∉ emittedSeekPost seq cursor B :=
    checkpoint_split_disjoint (emittedEpoch seq B) (cursor * B) hnd_em
  refine ⟨hcur.2.1, by rw [hpart.2.2.1, hp.1], hpart.2.2.2, ?_⟩
  intro idx hidx
  have hmem : idx ∈ seq := hp.2.2 idx hidx
  rw [← hpart.1, List.mem_append] at hmem
  cases hmem with
  | inl hem =>
    have hntail : idx ∉ droppedTail seq B := hdisj_et idx hem
    rw [← hcur.1, List.mem_append] at hem
    cases hem with
    | inl hpre => exact Or.inl ⟨hpre, hdisj_pr idx hpre, hntail⟩
    | inr hpost => exact Or.inr (Or.inl ⟨fun hpre => hdisj_pr idx hpre hpost, hpost, hntail⟩)
  | inr htail =>
    have hnem : idx ∉ emittedEpoch seq B := fun hem => hdisj_et idx hem htail
    have hnpre : idx ∉ emittedSeekPre seq cursor B := fun hpre =>
      hnem (by rw [← hcur.1, List.mem_append]; exact Or.inl hpre)
    have hnpost : idx ∉ emittedSeekPost seq cursor B := fun hpost =>
      hnem (by rw [← hcur.1, List.mem_append]; exact Or.inr hpost)
    exact Or.inr (Or.inr ⟨hnpre, hnpost, htail⟩)

/-- Concrete EOF example (`N = 5, B = 2, cursor = 2`): `num_batches = 5 / 2 = 2`, so at
    `cursor = 2` zero emitted samples remain (`remaining = []`), `4` samples were emitted, and
    `1` tail sample was dropped. -/
theorem emitted_epoch_n5_b2_cursor2_eof_example (perm : List Nat) (hlen : perm.length = 5) :
    emittedSeekPost perm 2 2 = [] ∧
    (emittedSeekPre perm 2 2).length = 4 ∧
    (droppedTail perm 2).length = 1 := by
  have hpart := emitted_epoch_dropped_tail_partition perm 2 (by omega)
  have heof := emitted_epoch_eof_at_num_batches perm 2 2 (by omega)
  refine ⟨heof.1, ?_, ?_⟩
  · rw [heof.2, hpart.2.1, hlen]
  · rw [hpart.2.2.1, hlen]

end AlienML.RecSys
