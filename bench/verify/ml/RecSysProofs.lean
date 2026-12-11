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

end AlienML.RecSys
