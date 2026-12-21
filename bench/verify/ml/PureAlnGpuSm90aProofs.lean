-- @alien-proof: pinned-model
-- @alien-pins: bench/verify/ml/PureAlnGpuSm90aProofs.pins
/- Formal soundness proofs for Pure-Alien GPU Phase 2 Wave P2-W2:
   Hopper sm_90a WGMMA ISA, 64-bit SMEM descriptor bit-packing, and PTX ISA
   version matrix (H1); producer-side proxy-fence handoff, WGMMA read+write
   register-fence, and commit-group ownership (H2); Hopper 4-subpartition
   occupancy, setmaxnreg operation/pool-ledger conservation, non-aligned CTA
   barriers, and uniform warp collectives (H3); TMA 1D-5D mbarrier conservation,
   bulk store visibility, and destination-completed Cluster DSM (H4); Hopper
   32B/64B/128B SMEM swizzle bijections and 227 KiB opt-in capacity (H5);
   and PAG-5..PAG-7 5-tier V1 route precedence, pre-staging cross-stream
   ordering, owned DLPack retirement, and provenance-gated physical aliasing
   with static :in-place-safe exact-alias equality (H6).

   Pure Lean 4 Init only (zero imports, zero sorry, zero axiom, zero admit,
   zero native_decide, zero macro, zero unsafe, pure ASCII).
-/

namespace AlienML.PureAlnGpuSm90a

/-! ## Pinned Model Constants -/

def sm90aTargetCode : Nat := 4
def hopperSubpRegs : Nat := 16384
def hopperMaxCtasPerSm : Nat := 32
def hopperMaxWarpsPerSm : Nat := 64
def hopperSmemOptinMax : Nat := 232448
def wgmmaDescAddrLimit : Nat := 262144
def wgmmaMaxWaitGroup : Nat := 7
def maxBarrierId : Nat := 16
def fullWarpMask : Nat := 4294967295
def maxI64Extent : Nat := 9223372036854775807

/-! ## Bucket H1: T2_sm90a WGMMA ISA, Descriptor Bit-Packing, & Version Matrix -/

/-- WGMMA m64nNkK shape validity: N in [8, 256] multiple of 8, K in {8, 16, 32}. -/
def wgmmaShapeValid (n k : Nat) : Bool :=
  decide (8 <= n) && decide (n <= 256) && (n % 8 == 0) &&
  (k == 8 || k == 16 || k == 32)

/-- Per-thread 32-bit accumulator register count for WGMMA:
    dTy 5=f32 uses N/2 regs; dTy 0=f16 uses N/4 regs; all other dTy are invalid (0). -/
def wgmmaAccRegCount (n dTy : Nat) : Nat :=
  if dTy == 5 then n / 2
  else if dTy == 0 then n / 4
  else 0

/-- Exact Hopper sm_90a WGMMA form validity matrix.
    mode: 0=ss, 1=rs.
    dtype: 0=f16, 1=bf16, 2=tf32, 3=e4m3, 4=e5m2, 5=f32.
    target: 4=sm_90a. -/
def wgmmaFormValid (mode n k dTy aTy bTy target ntid : Nat) : Bool :=
  decide (mode <= 1) &&
  (target == 4) &&
  decide (0 < ntid) && decide (ntid <= 1024) && (ntid % 128 == 0) &&
  wgmmaShapeValid n k &&
  if k == 8 then
    (aTy == 2) && (bTy == 2) && (dTy == 5)
  else if k == 16 then
    ((aTy == 0) && (bTy == 0) && (dTy == 5 || dTy == 0)) ||
    ((aTy == 1) && (bTy == 1) && (dTy == 5))
  else if k == 32 then
    (aTy == 3 || aTy == 4) && (bTy == 3 || bTy == 4) && (dTy == 5)
  else
    false

/-- Hopper sm_90a WGMMA transpose flag legality:
    mode in {0 (SS), 1 (RS)}, transA, transB in {0, 1}; non-16-bit formats (FP8 k=32, TF32 k=8)
    forbid both transA and transB; RS mode (mode=1) forbids transA (operand A lives in registers). -/
def wgmmaTransValid (mode k transA transB : Nat) : Bool :=
  decide (mode <= 1) && decide (transA <= 1) && decide (transB <= 1) &&
  (if k == 16 then
     (if mode == 1 then transA == 0 else true)
   else
     (transA == 0) && (transB == 0))

/-- WGMMA 64-bit SMEM matrix descriptor field validity.
    swizzle: 0=none, 1=sw128, 2=sw64, 3=sw32. -/
def wgmmaDescValid (startAddr lbo sbo baseOff swizzle : Nat) : Bool :=
  decide (swizzle <= 3) &&
  (startAddr % 16 == 0) && decide (startAddr < 262144) &&
  (lbo % 16 == 0) && decide (lbo < 262144) &&
  decide (0 < sbo) && (sbo % 16 == 0) && decide (sbo < 262144) &&
  decide (baseOff <= 7) &&
  ((swizzle == 0) ||
   ((swizzle == 1) && decide (128 <= sbo)) ||
   ((swizzle == 2) && decide (64 <= sbo)) ||
   ((swizzle == 3) && decide (32 <= sbo)))

/-- Low 32-bit word of WGMMA SMEM matrix descriptor:
    bits [0..13] = startAddr/16, bits [16..29] = lbo/16. -/
def wgmmaDescEncodeLo (startAddr lbo : Nat) : Nat :=
  (startAddr / 16) % 16384 + ((lbo / 16) % 16384) * 65536

/-- High 32-bit word of WGMMA SMEM matrix descriptor:
    bits [0..13] = sbo/16, bits [17..19] = baseOff, bits [30..31] = swizzle. -/
def wgmmaDescEncodeHi (sbo baseOff swizzle : Nat) : Nat :=
  (sbo / 16) % 16384 + (baseOff % 8) * 131072 + (swizzle % 4) * 1073741824

/-- Minimum PTX ISA version (x10) for sm_90a modules:
    85 for FP8 WGMMA or TMA, 81 for st.async / FP8 cvt, 80 baseline. -/
def sm90aMinPtxIsa (hasFp8OrTma hasStAsyncOrFp8Cvt : Bool) : Nat :=
  if hasFp8OrTma then 85
  else if hasStAsyncOrFp8Cvt then 81
  else 80

theorem wgmmaFormValid_requires_sm90a
    (mode n k dTy aTy bTy target ntid : Nat)
    (h : wgmmaFormValid mode n k dTy aTy bTy target ntid = true) :
    target = 4 := by
  unfold wgmmaFormValid at h
  simp at h
  exact h.1.1.1.1.1.2

theorem wgmmaFormValid_rejects_unsuffixed_sm90
    (mode n k dTy aTy bTy ntid : Nat) :
    wgmmaFormValid mode n k dTy aTy bTy 3 ntid = false := by
  unfold wgmmaFormValid
  simp

theorem wgmmaFormValid_requires_warpgroup_aligned_ntid
    (mode n k dTy aTy bTy target ntid : Nat)
    (h : wgmmaFormValid mode n k dTy aTy bTy target ntid = true) :
    0 < ntid /\ ntid <= 1024 /\ ntid % 128 = 0 /\ mode <= 1 := by
  unfold wgmmaFormValid at h
  simp at h
  exact And.intro h.1.1.1.1.2 (And.intro h.1.1.1.2 (And.intro h.1.1.2 h.1.1.1.1.1.1))

theorem wgmmaFormValid_bf16_requires_f32_acc
    (mode n k dTy bTy target ntid : Nat)
    (h : wgmmaFormValid mode n k dTy 1 bTy target ntid = true) :
    k = 16 /\ bTy = 1 /\ dTy = 5 := by
  unfold wgmmaFormValid at h
  by_cases hk8 : k = 8
  . subst hk8; simp at h
  . by_cases hk16 : k = 16
    . subst hk16
      simp at h
      exact And.intro rfl h.2
    . by_cases hk32 : k = 32
      . subst hk32; simp at h
      . simp [hk8, hk16, hk32] at h

theorem wgmmaFormValid_bf16_rejects_f16_acc
    (mode n k bTy target ntid : Nat) :
    wgmmaFormValid mode n k 0 1 bTy target ntid = false := by
  cases h : wgmmaFormValid mode n k 0 1 bTy target ntid
  . rfl
  . have hbf := wgmmaFormValid_bf16_requires_f32_acc mode n k 0 bTy target ntid h
    omega

theorem wgmmaFormValid_fp8_requires_k32_f32_acc
    (mode n k dTy aTy bTy target ntid : Nat)
    (hfp8 : aTy = 3 \/ aTy = 4 \/ bTy = 3 \/ bTy = 4)
    (h : wgmmaFormValid mode n k dTy aTy bTy target ntid = true) :
    k = 32 /\ dTy = 5 /\ (aTy = 3 \/ aTy = 4) /\ (bTy = 3 \/ bTy = 4) := by
  unfold wgmmaFormValid at h
  rcases hfp8 with rfl | rfl | rfl | rfl
  . by_cases hk8 : k = 8
    . subst hk8; simp at h
    . by_cases hk16 : k = 16
      . subst hk16; simp at h
      . by_cases hk32 : k = 32
        . subst hk32
          simp at h
          exact And.intro rfl (And.intro h.2.2 (And.intro (Or.inl rfl) h.2.1))
        . simp [hk8, hk16, hk32] at h
  . by_cases hk8 : k = 8
    . subst hk8; simp at h
    . by_cases hk16 : k = 16
      . subst hk16; simp at h
      . by_cases hk32 : k = 32
        . subst hk32
          simp at h
          exact And.intro rfl (And.intro h.2.2 (And.intro (Or.inr rfl) h.2.1))
        . simp [hk8, hk16, hk32] at h
  . by_cases hk8 : k = 8
    . subst hk8; simp at h
    . by_cases hk16 : k = 16
      . subst hk16; simp at h
      . by_cases hk32 : k = 32
        . subst hk32
          simp at h
          exact And.intro rfl (And.intro h.2.2 (And.intro h.2.1 (Or.inl rfl)))
        . simp [hk8, hk16, hk32] at h
  . by_cases hk8 : k = 8
    . subst hk8; simp at h
    . by_cases hk16 : k = 16
      . subst hk16; simp at h
      . by_cases hk32 : k = 32
        . subst hk32
          simp at h
          exact And.intro rfl (And.intro h.2.2 (And.intro h.2.1 (Or.inr rfl)))
        . simp [hk8, hk16, hk32] at h

theorem wgmmaFormValid_tf32_requires_k8_f32_acc
    (mode n k dTy aTy bTy target ntid : Nat)
    (htf : aTy = 2 \/ bTy = 2)
    (h : wgmmaFormValid mode n k dTy aTy bTy target ntid = true) :
    k = 8 /\ aTy = 2 /\ bTy = 2 /\ dTy = 5 := by
  unfold wgmmaFormValid at h
  rcases htf with rfl | rfl
  . by_cases hk8 : k = 8
    . subst hk8
      simp at h
      exact And.intro rfl (And.intro rfl h.2)
    . by_cases hk16 : k = 16
      . subst hk16; simp at h
      . by_cases hk32 : k = 32
        . subst hk32; simp at h
        . simp [hk8, hk16, hk32] at h
  . by_cases hk8 : k = 8
    . subst hk8
      simp at h
      exact And.intro rfl (And.intro h.2.1 (And.intro rfl h.2.2))
    . by_cases hk16 : k = 16
      . subst hk16; simp at h
      . by_cases hk32 : k = 32
        . subst hk32; simp at h
        . simp [hk8, hk16, hk32] at h

theorem wgmmaFormValid_positive_witnesses :
    wgmmaFormValid 0 64 16 5 0 0 4 128 = true /\
    wgmmaFormValid 1 128 16 0 0 0 4 256 = true /\
    wgmmaFormValid 0 64 16 5 1 1 4 128 = true /\
    wgmmaFormValid 0 64 8 5 2 2 4 128 = true /\
    wgmmaFormValid 0 256 32 5 3 4 4 384 = true := by
  exact And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl rfl)))

theorem wgmmaAccRegCount_valid_bounds (n k dTy : Nat)
    (hs : wgmmaShapeValid n k = true) :
    (dTy = 5 -> 4 <= wgmmaAccRegCount n dTy /\ wgmmaAccRegCount n dTy <= 128) /\
    (dTy = 0 -> 2 <= wgmmaAccRegCount n dTy /\ wgmmaAccRegCount n dTy <= 64) := by
  unfold wgmmaShapeValid at hs
  simp at hs
  have hlo := hs.1.1.1
  have hhi := hs.1.1.2
  constructor
  . intro h5
    subst h5
    unfold wgmmaAccRegCount
    simp
    omega
  . intro h0
    subst h0
    unfold wgmmaAccRegCount
    simp
    omega

theorem wgmmaDescEncodeLo_roundtrip
    (startAddr lbo sbo baseOff swizzle : Nat)
    (h : wgmmaDescValid startAddr lbo sbo baseOff swizzle = true) :
    (wgmmaDescEncodeLo startAddr lbo % 65536) * 16 = startAddr /\
    (wgmmaDescEncodeLo startAddr lbo / 65536) * 16 = lbo := by
  unfold wgmmaDescValid at h
  simp at h
  have hsMod : startAddr % 16 = 0 := h.1.1.1.1.1.1.1.1.2
  have hsLt : startAddr < 262144 := h.1.1.1.1.1.1.1.2
  have hlMod : lbo % 16 = 0 := h.1.1.1.1.1.1.2
  have hlLt : lbo < 262144 := h.1.1.1.1.1.2
  unfold wgmmaDescEncodeLo
  omega

theorem wgmmaDescEncodeHi_roundtrip
    (startAddr lbo sbo baseOff swizzle : Nat)
    (h : wgmmaDescValid startAddr lbo sbo baseOff swizzle = true) :
    (wgmmaDescEncodeHi sbo baseOff swizzle % 131072) * 16 = sbo /\
    (wgmmaDescEncodeHi sbo baseOff swizzle / 131072) % 8 = baseOff /\
    wgmmaDescEncodeHi sbo baseOff swizzle / 1073741824 = swizzle := by
  unfold wgmmaDescValid at h
  simp at h
  have hsw : swizzle <= 3 := h.1.1.1.1.1.1.1.1.1
  have hsbMod : sbo % 16 = 0 := h.1.1.1.2
  have hsbLt : sbo < 262144 := h.1.1.2
  have hbo : baseOff <= 7 := h.1.2
  unfold wgmmaDescEncodeHi
  omega

theorem wgmmaDescEncode_u32_bounds (startAddr lbo sbo baseOff swizzle : Nat) :
    wgmmaDescEncodeLo startAddr lbo < 4294967296 /\
    wgmmaDescEncodeHi sbo baseOff swizzle < 4294967296 := by
  unfold wgmmaDescEncodeLo wgmmaDescEncodeHi
  omega

theorem wgmmaDescValid_swizzle_sbo_floor
    (startAddr lbo sbo baseOff swizzle : Nat)
    (h : wgmmaDescValid startAddr lbo sbo baseOff swizzle = true) :
    (swizzle = 1 -> 128 <= sbo) /\
    (swizzle = 2 -> 64 <= sbo) /\
    (swizzle = 3 -> 32 <= sbo) := by
  unfold wgmmaDescValid at h
  simp at h
  have hsw := h.2
  constructor
  . intro h1; subst h1; omega
  . constructor
    . intro h2; subst h2; omega
    . intro h3; subst h3; omega

theorem wgmmaTransValid_fp8_rejects_transpose (mode transA transB : Nat) :
    wgmmaTransValid mode 32 1 transB = false /\
    wgmmaTransValid mode 32 transA 1 = false := by
  unfold wgmmaTransValid
  exact And.intro (by simp) (by simp)

theorem wgmmaTransValid_tf32_rejects_transpose (mode transA transB : Nat) :
    wgmmaTransValid mode 8 1 transB = false /\
    wgmmaTransValid mode 8 transA 1 = false := by
  unfold wgmmaTransValid
  exact And.intro (by simp) (by simp)

theorem wgmmaTransValid_rs_rejects_transA (k transB : Nat) :
    wgmmaTransValid 1 k 1 transB = false := by
  unfold wgmmaTransValid
  by_cases hk : k = 16
  . subst hk; simp
  . simp [hk]

theorem wgmmaTransValid_positive_witnesses :
    wgmmaTransValid 0 16 1 1 = true /\
    wgmmaTransValid 1 16 0 1 = true /\
    wgmmaTransValid 0 32 0 0 = true /\
    wgmmaTransValid 0 8 0 0 = true := by
  exact And.intro rfl (And.intro rfl (And.intro rfl rfl))

theorem sm90aMinPtxIsa_bounds_and_mono (hasFp8OrTma hasStAsyncOrFp8Cvt : Bool) :
    80 <= sm90aMinPtxIsa hasFp8OrTma hasStAsyncOrFp8Cvt /\
    sm90aMinPtxIsa hasFp8OrTma hasStAsyncOrFp8Cvt <= 85 /\
    (hasFp8OrTma = true -> sm90aMinPtxIsa hasFp8OrTma hasStAsyncOrFp8Cvt = 85) /\
    (hasFp8OrTma = false -> hasStAsyncOrFp8Cvt = false ->
      sm90aMinPtxIsa hasFp8OrTma hasStAsyncOrFp8Cvt = 80) := by
  cases hasFp8OrTma <;> cases hasStAsyncOrFp8Cvt <;> simp [sm90aMinPtxIsa]

theorem sm90aMinPtxIsa_st_async_requires_81 (hasFp8OrTma : Bool) :
    81 <= sm90aMinPtxIsa hasFp8OrTma true /\
    sm90aMinPtxIsa false true = 81 := by
  cases hasFp8OrTma <;> simp [sm90aMinPtxIsa]

/-! ## Bucket H2: T2_sm90a Producer-Side Proxy-Fence Handoff + WGMMA Reg-Fence & Ownership -/

/-- Operational states of the 3-step generic-to-async SMEM proxy handoff machine (PAG-3).
    0=clean, 1=dirty, 2=fenced, 3=released, 4=dirtyReleased. -/
inductive SmemProxyState where
  | clean
  | dirty
  | fenced
  | released
  | dirtyReleased

/-- Canonical Nat encoding of SmemProxyState (0..4). -/
def smemProxyStateCode : SmemProxyState -> Nat
  | SmemProxyState.clean => 0
  | SmemProxyState.dirty => 1
  | SmemProxyState.fenced => 2
  | SmemProxyState.released => 3
  | SmemProxyState.dirtyReleased => 4

/-- Concrete single-step operational transition of the SMEM proxy state machine.
    st: 0=clean, 1=dirty, 2=fenced, 3=released, 4=dirtyReleased.
    op: 0=storeShared, 1=proxyFence, 2=releaseSync, 3=asyncRead.
    Releasing dirty SMEM without a prior producer proxy fence enters 4=dirtyReleased,
    which a subsequent consumer-side proxyFence (op=1) cannot recover. -/
def smemProxyStep (st op : Nat) : Nat :=
  if op == 0 then 1
  else if op == 1 then
    if st == 1 then 2 else st
  else if op == 2 then
    if st == 2 then 3
    else if st == 1 then 4
    else st
  else if op == 3 then
    if st == 0 || st == 3 then st else 4
  else st

/-- Multi-step operational trace executor for the SMEM proxy state machine. -/
def smemProxyRun (st : Nat) : List Nat -> Nat
  | [] => st
  | op :: rest => smemProxyRun (smemProxyStep st op) rest

/-- Async proxy reads (WGMMA/TMA) are legal only in state 0=clean or 3=released. -/
def smemProxyCanAsyncRead (st : Nat) : Bool :=
  (st == 0) || (st == 3)

/-- Two-sided producer generic-to-async SMEM proxy handoff (PAG-3).
    A consumer-side fence.proxy.async (consProxyFence) alone never discharges
    a producer warpgroup's generic SMEM writes. -/
def proxyHandoffValid
    (prodStSmem prodProxyFence prodReleased consAcquired _consProxyFence consAsyncRead : Bool) : Bool :=
  (!consAsyncRead) || (!prodStSmem) || (prodProxyFence && prodReleased && consAcquired)

/-- Mandatory WGMMA register-fence ordering for ordinary reads AND writes (PAG-3). -/
def wgmmaRegFenceValid
    (fencedBeforeFirst accOrdReadUnfenced accOrdWriteUnfenced rsOrdAccessUnfenced chainedSameShape : Bool) : Bool :=
  fencedBeforeFirst && (!accOrdReadUnfenced) && (!accOrdWriteUnfenced) &&
  (!rsOrdAccessUnfenced) && chainedSameShape

/-- WGMMA commit-group drain and input/accumulator ownership predicate (PAG-3).
    Hopper PTX ISA 8.5 wgmma.wait_group.sync.aligned immediate waitN is strictly in 0..7. -/
def wgmmaOwnershipValid
    (seq committed waitN uncommitted : Nat)
    (smemOverwriteBeforeWait rsReadBeforeWait accAccessBeforeWait : Bool) : Bool :=
  decide (waitN <= 7) &&
  (uncommitted == 0) &&
  decide (waitN <= committed) &&
  decide (seq <= committed - waitN) &&
  (!smemOverwriteBeforeWait) &&
  (!rsReadBeforeWait) &&
  (!accAccessBeforeWait)

theorem smemProxyStateCode_injective (s1 s2 : SmemProxyState)
    (h : smemProxyStateCode s1 = smemProxyStateCode s2) :
    s1 = s2 := by
  cases s1 <;> cases s2 <;> simp [smemProxyStateCode] at h <;> rfl

theorem smemProxyStep_consumer_only_fence_rejected (st : Nat) :
    smemProxyRun st [0, 2, 1] = 4 /\
    smemProxyCanAsyncRead (smemProxyRun st [0, 2, 1]) = false := by
  exact And.intro rfl rfl

theorem smemProxyStep_producer_handoff_accepted (st : Nat) :
    smemProxyRun st [0, 1, 2] = 3 /\
    smemProxyCanAsyncRead (smemProxyRun st [0, 1, 2]) = true := by
  exact And.intro rfl rfl

theorem smemProxyStep_fenced_without_release_rejected (st : Nat) :
    smemProxyRun st [0, 1] = 2 /\
    smemProxyCanAsyncRead (smemProxyRun st [0, 1]) = false := by
  exact And.intro rfl rfl

theorem smemProxyStep_second_store_reinvalidates (st : Nat) :
    smemProxyRun st [0, 1, 2, 0] = 1 /\
    smemProxyCanAsyncRead (smemProxyRun st [0, 1, 2, 0]) = false := by
  exact And.intro rfl rfl

theorem smemProxyStep_preserves_state_range (st op : Nat) (hle : st <= 4) :
    smemProxyStep st op <= 4 := by
  unfold smemProxyStep
  split
  . omega
  . split
    . split <;> omega
    . split
      . split
        . omega
        . split <;> omega
      . split
        . split <;> omega
        . omega

theorem proxyHandoffValid_rejects_consumer_only_fence
    (prodReleased consAcquired : Bool) :
    proxyHandoffValid true false prodReleased consAcquired true true = false := by
  cases prodReleased <;> cases consAcquired <;> rfl

theorem proxyHandoffValid_rejects_missing_prod_proxy_fence
    (prodReleased consAcquired consProxyFence : Bool) :
    proxyHandoffValid true false prodReleased consAcquired consProxyFence true = false := by
  cases prodReleased <;> cases consAcquired <;> cases consProxyFence <;> rfl

theorem proxyHandoffValid_rejects_missing_release
    (prodProxyFence consAcquired consProxyFence : Bool) :
    proxyHandoffValid true prodProxyFence false consAcquired consProxyFence true = false := by
  cases prodProxyFence <;> cases consAcquired <;> cases consProxyFence <;> rfl

theorem proxyHandoffValid_rejects_missing_acquire
    (prodProxyFence prodReleased consProxyFence : Bool) :
    proxyHandoffValid true prodProxyFence prodReleased false consProxyFence true = false := by
  cases prodProxyFence <;> cases prodReleased <;> cases consProxyFence <;> rfl

theorem proxyHandoffValid_accepts_two_sided_regardless_of_cons_fence
    (consProxyFence : Bool) :
    proxyHandoffValid true true true true consProxyFence true = true := by
  cases consProxyFence <;> rfl

theorem proxyHandoffValid_vacuous_without_st_or_async_read
    (st pf rel acq cpf ar : Bool) :
    proxyHandoffValid false pf rel acq cpf ar = true /\
    proxyHandoffValid st pf rel acq cpf false = true := by
  constructor
  . cases ar <;> rfl
  . rfl

theorem wgmmaRegFenceValid_rejects_missing_initial_fence
    (r w rs cs : Bool) :
    wgmmaRegFenceValid false r w rs cs = false := rfl

theorem wgmmaRegFenceValid_rejects_unfenced_acc_read
    (f w rs cs : Bool) :
    wgmmaRegFenceValid f true w rs cs = false := by
  cases f <;> rfl

theorem wgmmaRegFenceValid_rejects_unfenced_acc_write
    (f r rs cs : Bool) :
    wgmmaRegFenceValid f r true rs cs = false := by
  cases f <;> cases r <;> rfl

theorem wgmmaRegFenceValid_rejects_unfenced_rs_access
    (f r w cs : Bool) :
    wgmmaRegFenceValid f r w true cs = false := by
  cases f <;> cases r <;> cases w <;> rfl

theorem wgmmaRegFenceValid_rejects_mixed_shape_chaining
    (f r w rs : Bool) :
    wgmmaRegFenceValid f r w rs false = false := by
  cases f <;> cases r <;> cases w <;> cases rs <;> rfl

theorem wgmmaOwnershipValid_wait0_drains_all (seq committed : Nat)
    (hle : seq <= committed) :
    wgmmaOwnershipValid seq committed 0 0 false false false = true := by
  unfold wgmmaOwnershipValid
  simp
  omega

theorem wgmmaOwnershipValid_rejects_uncommitted
    (seq committed waitN uncommitted : Nat)
    (sm rs acc : Bool)
    (hpos : 0 < uncommitted) :
    wgmmaOwnershipValid seq committed waitN uncommitted sm rs acc = false := by
  unfold wgmmaOwnershipValid
  have hne : (uncommitted == 0) = false := by
    simp
    omega
  simp [hne]

theorem wgmmaOwnershipValid_rejects_hazards_before_wait
    (seq committed waitN uncommitted : Nat)
    (sm rs acc : Bool) :
    wgmmaOwnershipValid seq committed waitN uncommitted true rs acc = false /\
    wgmmaOwnershipValid seq committed waitN uncommitted sm true acc = false /\
    wgmmaOwnershipValid seq committed waitN uncommitted sm rs true = false := by
  unfold wgmmaOwnershipValid
  exact And.intro (by simp) (And.intro (by simp) (by simp))

theorem wgmmaOwnershipValid_rejects_waitN_gt_7
    (seq committed waitN uncommitted : Nat)
    (sm rs acc : Bool)
    (hgt : 7 < waitN) :
    wgmmaOwnershipValid seq committed waitN uncommitted sm rs acc = false := by
  unfold wgmmaOwnershipValid
  have hle : decide (waitN <= 7) = false := by simp; omega
  simp [hle]

theorem wgmmaOwnershipValid_accepts_waitN_7_boundary :
    wgmmaOwnershipValid 0 7 7 0 false false false = true /\
    wgmmaOwnershipValid 0 8 8 0 false false false = false := by
  exact And.intro rfl rfl

theorem wgmmaOwnershipValid_implies_drained_and_bounded
    (seq committed waitN uncommitted : Nat)
    (sm rs acc : Bool)
    (h : wgmmaOwnershipValid seq committed waitN uncommitted sm rs acc = true) :
    waitN <= 7 /\ uncommitted = 0 /\ seq + waitN <= committed /\
    sm = false /\ rs = false /\ acc = false := by
  unfold wgmmaOwnershipValid at h
  simp at h
  have h1 : waitN <= 7 := h.1.1.1.1.1.1
  have h2 : uncommitted = 0 := h.1.1.1.1.1.2
  have h3 : waitN <= committed := h.1.1.1.1.2
  have h4 : seq <= committed - waitN := h.1.1.1.2
  have h5 : sm = false := h.1.1.2
  have h6 : rs = false := h.1.2
  have h7 : acc = false := h.2
  exact And.intro h1 (And.intro h2 (And.intro (by omega) (And.intro h5 (And.intro h6 h7))))

/-! ## Bucket H3: T3_sm90a Hopper 4-Subpartition Occupancy, setmaxnreg, & Non-Aligned Barriers -/

/-- Hopper 256-register-per-warp allocation granularity (0 when rActual outside 1..256). -/
def hopperRegsPerWarp (rActual : Nat) : Nat :=
  if rActual == 0 || decide (256 < rActual) then 0
  else
    let raw := ((rActual * 32 + 255) / 256) * 256
    if raw < 256 then 256 else raw

/-- Exact Hopper 4-subpartition CTA residency per SM (16384 regs/subpartition),
    capped by hardware limits of 32 CTAs/SM and 64 warps/SM. -/
def hopperCtasPerSm (rActual nThreads : Nat) : Nat :=
  let rpw := hopperRegsPerWarp rActual
  if rpw == 0 || nThreads == 0 || decide (1024 < nThreads) then 0
  else
    let w := (nThreads + 31) / 32
    let regCtas := ((16384 / rpw) * 4) / w
    let warpCtas := 64 / w
    Nat.min regCtas (Nat.min 32 warpCtas)

/-- All four PAG-2 load-time occupancy and setmaxnreg bounds.
    maxInitDec = 0 means no setmaxnreg.dec role; minInitInc = 0 means no setmaxnreg.inc role.
    Non-zero dec/inc targets must lie in [24, 256] and be multiples of 8. -/
def hopper4SubpOccupancyValid
    (rActual rMinReq nThreads minCtas maxInitDec minInitInc : Nat) : Bool :=
  let reqCtas := if minCtas == 0 then 1 else minCtas
  decide (0 < rActual) && decide (rActual <= 256) &&
  decide (0 < rMinReq) &&
  decide (0 < nThreads) && decide (nThreads <= 1024) &&
  decide (rMinReq <= rActual) &&
  decide (reqCtas <= hopperCtasPerSm rActual nThreads) &&
  ((maxInitDec == 0) ||
    (decide (24 <= maxInitDec) && decide (maxInitDec <= 256) &&
     (maxInitDec % 8 == 0) && decide (maxInitDec <= rActual))) &&
  ((minInitInc == 0) ||
    (decide (24 <= minInitInc) && decide (minInitInc <= 256) &&
     (minInitInc % 8 == 0) && decide (rActual <= minInitInc)))

/-- Single setmaxnreg.{dec,inc}.sync.aligned.u32 operation validity (PAG-2).
    dir: 0=dec, 1=inc. -/
def setmaxnregOpValid
    (dir regcount roleThreads : Nat)
    (hasMaxnregDir doubleClaim syncedBetween : Bool) : Bool :=
  decide (dir <= 1) &&
  decide (24 <= regcount) && decide (regcount <= 256) && (regcount % 8 == 0) &&
  decide (0 < roleThreads) && decide (roleThreads <= 1024) && (roleThreads % 128 == 0) &&
  (!hasMaxnregDir) &&
  ((!doubleClaim) || syncedBetween)

/-- Stepwise debit/credit register pool ledger tied to (rActual, nThreads, minCtas) (PAG-2).
    Matches Alien 1-to-1 including 0-thread no-op roles and pool credit conservation. -/
def setmaxnregLedgerValid
    (rActual nThreads minCtas decThreads decRegs incThreads incRegs : Nat) : Bool :=
  hopper4SubpOccupancyValid rActual 24 nThreads minCtas
    (if 0 < decThreads then decRegs else 0)
    (if 0 < incThreads then incRegs else 0) &&
  (decThreads % 128 == 0) && (incThreads % 128 == 0) &&
  decide (decThreads + incThreads <= nThreads) &&
  ((decThreads == 0) || (decide (24 <= decRegs) && decide (decRegs <= rActual))) &&
  ((incThreads == 0) || (decide (24 <= incRegs) && decide (rActual <= incRegs))) &&
  ((incThreads == 0) ||
    decide ((incRegs - rActual) * incThreads <= (rActual - decRegs) * decThreads))

/-- Non-aligned barrier.cta.{sync,arrive} cohort validity (PAG-2). -/
def barCtaValid (barId threads ctaThreads : Nat) (cohortConserved : Bool) : Bool :=
  decide (barId < 16) &&
  decide (0 < threads) && decide (threads <= ctaThreads) &&
  decide (ctaThreads <= 1024) &&
  (threads % 32 == 0) &&
  cohortConserved

/-- Uniform warp collective participation check (PAG-2). -/
def warpCollectiveUniformValid (mask activeThreads : Nat) (divergentCtrl : Bool) : Bool :=
  (mask == 4294967295) && (activeThreads == 32) && (!divergentCtrl)

theorem hopperCtasPerSm_exact_witnesses :
    hopperCtasPerSm 129 416 = 0 /\
    hopperCtasPerSm 176 320 = 0 /\
    hopperCtasPerSm 112 192 = 2 /\
    hopperCtasPerSm 128 256 = 2 := by
  exact And.intro rfl (And.intro rfl (And.intro rfl rfl))

theorem hopperCtasPerSm_le_32 (rActual nThreads : Nat) :
    hopperCtasPerSm rActual nThreads <= 32 := by
  unfold hopperCtasPerSm
  dsimp only
  by_cases hz : (hopperRegsPerWarp rActual == 0 || nThreads == 0 || decide (1024 < nThreads)) = true
  . simp [hz]
  . simp [hz]
    have h1 := Nat.min_le_right
      (((16384 / hopperRegsPerWarp rActual) * 4) / ((nThreads + 31) / 32))
      (Nat.min 32 (64 / ((nThreads + 31) / 32)))
    have h2 := Nat.min_le_left 32 (64 / ((nThreads + 31) / 32))
    exact Nat.le_trans h1 h2

theorem hopperRegsPerWarp_mod256_and_ge_mul32 (r : Nat)
    (hpos : 0 < r) (hle : r <= 256) :
    hopperRegsPerWarp r % 256 = 0 /\
    256 <= hopperRegsPerWarp r /\
    r * 32 <= hopperRegsPerWarp r := by
  unfold hopperRegsPerWarp
  have hguard : (r == 0 || decide (256 < r)) = false := by
    simp
    omega
  simp only [hguard, Bool.false_eq_true, ite_false]
  have hdm := Nat.div_add_mod (r * 32 + 255) 256
  have hml := Nat.mod_lt (r * 32 + 255) (show 0 < 256 by omega)
  split
  . omega
  . constructor
    . exact Nat.mul_mod_left _ 256
    . omega

theorem hopper4SubpOccupancyValid_rejects_bad_residency
    (rMin maxDec minInc : Nat) :
    hopper4SubpOccupancyValid 129 rMin 416 1 maxDec minInc = false /\
    hopper4SubpOccupancyValid 176 rMin 320 1 maxDec minInc = false /\
    hopper4SubpOccupancyValid 112 rMin 192 3 maxDec minInc = false := by
  constructor
  . unfold hopper4SubpOccupancyValid
    have h0 : hopperCtasPerSm 129 416 = 0 := rfl
    simp [h0]
  . constructor
    . unfold hopper4SubpOccupancyValid
      have h0 : hopperCtasPerSm 176 320 = 0 := rfl
      simp [h0]
    . unfold hopper4SubpOccupancyValid
      have h2 : hopperCtasPerSm 112 192 = 2 := rfl
      simp [h2]

theorem hopper4SubpOccupancyValid_rejects_individual_violations
    (rActual rMinReq nThreads minCtas maxInitDec minInitInc : Nat) :
    (0 < minInitInc -> minInitInc < rActual ->
      hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = false) /\
    (rActual < maxInitDec ->
      hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = false) /\
    (rActual < rMinReq ->
      hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = false) /\
    (hopperCtasPerSm rActual nThreads < (if minCtas == 0 then 1 else minCtas) ->
      hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = false) := by
  constructor
  . intro hpos hlt
    unfold hopper4SubpOccupancyValid
    have hz : (minInitInc == 0) = false := by simp; omega
    have hf : decide (rActual <= minInitInc) = false := by simp; omega
    simp [hz, hf]
  . constructor
    . intro hlt
      unfold hopper4SubpOccupancyValid
      have hz : (maxInitDec == 0) = false := by simp; omega
      have hf : decide (maxInitDec <= rActual) = false := by simp; omega
      simp [hz, hf]
    . constructor
      . intro hlt
        unfold hopper4SubpOccupancyValid
        have hf : decide (rMinReq <= rActual) = false := by simp; omega
        simp [hf]
      . intro hlt
        unfold hopper4SubpOccupancyValid
        dsimp only
        have hf : decide ((if minCtas == 0 then 1 else minCtas) <= hopperCtasPerSm rActual nThreads) = false := by
          by_cases h0 : minCtas = 0
          . subst h0; simp at hlt |-; omega
          . have hne : (minCtas == 0) = false := by simp [h0]
            simp [hne] at hlt |-
            omega
        simp only [hf, Bool.and_false, Bool.false_and]

theorem hopper4SubpOccupancyValid_accepts_zero_dec_inc_when_occupancy_holds
    (rActual rMinReq nThreads minCtas : Nat)
    (hrPos : 0 < rActual) (hrLe : rActual <= 256)
    (hmPos : 0 < rMinReq) (hmLe : rMinReq <= rActual)
    (hnPos : 0 < nThreads) (hnLe : nThreads <= 1024)
    (hocc : (if minCtas == 0 then 1 else minCtas) <= hopperCtasPerSm rActual nThreads) :
    hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas 0 0 = true := by
  unfold hopper4SubpOccupancyValid
  dsimp only
  simp [hrPos, hrLe, hmPos, hmLe, hnPos, hnLe]
  simpa using hocc

theorem hopper4SubpOccupancyValid_rejects_non_mult8_dec_or_inc
    (rActual rMinReq nThreads minCtas maxInitDec minInitInc : Nat) :
    (Not (maxInitDec % 8 = 0) ->
      hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = false) /\
    (Not (minInitInc % 8 = 0) ->
      hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = false) := by
  constructor
  . intro hnm
    unfold hopper4SubpOccupancyValid
    have hz : (maxInitDec == 0) = false := by
      simp
      intro h0
      subst h0
      exact hnm rfl
    have hm : (maxInitDec % 8 == 0) = false := by simp [hnm]
    simp [hz, hm]
  . intro hnm
    unfold hopper4SubpOccupancyValid
    have hz : (minInitInc == 0) = false := by
      simp
      intro h0
      subst h0
      exact hnm rfl
    have hm : (minInitInc % 8 == 0) = false := by simp [hnm]
    simp [hz, hm]

theorem hopper4SubpOccupancyValid_implies_all_four_bounds
    (rActual rMinReq nThreads minCtas maxInitDec minInitInc : Nat)
    (h : hopper4SubpOccupancyValid rActual rMinReq nThreads minCtas maxInitDec minInitInc = true) :
    0 < rActual /\ rActual <= 256 /\
    rMinReq <= rActual /\
    1 <= hopperCtasPerSm rActual nThreads /\
    maxInitDec <= rActual /\
    (maxInitDec = 0 \/ (24 <= maxInitDec /\ maxInitDec <= 256 /\ maxInitDec % 8 = 0)) /\
    (minInitInc = 0 \/ (24 <= minInitInc /\ minInitInc <= 256 /\ minInitInc % 8 = 0 /\
      rActual <= minInitInc /\ maxInitDec <= minInitInc)) := by
  unfold hopper4SubpOccupancyValid at h
  dsimp only at h
  simp at h
  have hrPos : 0 < rActual := h.1.1.1.1.1.1.1.1
  have hrLe : rActual <= 256 := h.1.1.1.1.1.1.1.2
  have hrMin : rMinReq <= rActual := h.1.1.1.2
  have hocc : (if minCtas = 0 then 1 else minCtas) <= hopperCtasPerSm rActual nThreads := h.1.1.2
  have hdec := h.1.2
  have hinc := h.2
  have hc : 1 <= hopperCtasPerSm rActual nThreads := by
    split at hocc <;> omega
  have hdecLe : maxInitDec <= rActual := by
    rcases hdec with rfl | hd
    . omega
    . exact hd.2
  have hdecDisj : maxInitDec = 0 \/ (24 <= maxInitDec /\ maxInitDec <= 256 /\ maxInitDec % 8 = 0) := by
    rcases hdec with rfl | hd
    . exact Or.inl rfl
    . exact Or.inr (And.intro hd.1.1.1 (And.intro hd.1.1.2 hd.1.2))
  have hincDisj : minInitInc = 0 \/ (24 <= minInitInc /\ minInitInc <= 256 /\ minInitInc % 8 = 0 /\
      rActual <= minInitInc /\ maxInitDec <= minInitInc) := by
    rcases hinc with rfl | hi
    . exact Or.inl rfl
    . exact Or.inr (And.intro hi.1.1.1 (And.intro hi.1.1.2 (And.intro hi.1.2
        (And.intro hi.2 (Nat.le_trans hdecLe hi.2)))))
  exact And.intro hrPos (And.intro hrLe (And.intro hrMin
    (And.intro hc (And.intro hdecLe (And.intro hdecDisj hincDisj)))))

theorem setmaxnregOpValid_rejects_96_thread_role
    (dir rc : Nat) (hasMax dbl sync : Bool) :
    setmaxnregOpValid dir rc 96 hasMax dbl sync = false := by
  unfold setmaxnregOpValid
  simp

theorem setmaxnregOpValid_rejects_regcount_228
    (dir rt : Nat) (hasMax dbl sync : Bool) :
    setmaxnregOpValid dir 228 rt hasMax dbl sync = false := by
  unfold setmaxnregOpValid
  simp

theorem setmaxnregOpValid_rejects_maxnreg_coexistence
    (dir rc rt : Nat) (dbl sync : Bool) :
    setmaxnregOpValid dir rc rt true dbl sync = false := by
  unfold setmaxnregOpValid
  simp

theorem setmaxnregOpValid_rejects_unsynced_double_claim
    (dir rc rt : Nat) (hasMax : Bool) :
    setmaxnregOpValid dir rc rt hasMax true false = false := by
  unfold setmaxnregOpValid
  simp

theorem setmaxnregLedgerValid_conserves_cta_and_sm_pool
    (rActual nThreads minCtas decThreads decRegs incThreads incRegs : Nat)
    (h : setmaxnregLedgerValid rActual nThreads minCtas decThreads decRegs incThreads incRegs = true) :
    incThreads * (incRegs - rActual) <= decThreads * (rActual - decRegs) /\
    decThreads * decRegs + incThreads * incRegs +
      (nThreads - decThreads - incThreads) * rActual <= nThreads * rActual /\
    (if minCtas = 0 then 1 else minCtas) *
      (decThreads * decRegs + incThreads * incRegs +
        (nThreads - decThreads - incThreads) * rActual) <= 65536 := by
  unfold setmaxnregLedgerValid at h
  simp at h
  have hocc := h.1.1.1.1.1.1
  have hthrSum : decThreads + incThreads <= nThreads := h.1.1.1.2
  have hdecCond := h.1.1.2
  have hincCond := h.1.2
  have hbalCond := h.2
  unfold hopper4SubpOccupancyValid at hocc
  dsimp only at hocc
  simp at hocc
  have hrPos : 0 < rActual := hocc.1.1.1.1.1.1.1
  have hrLe : rActual <= 256 := hocc.1.1.1.1.1.1.2
  have hnPos : 0 < nThreads := hocc.1.1.1.1.1.2
  have hnLe : nThreads <= 1024 := hocc.1.1.1.1.2
  have hctas : (if minCtas = 0 then 1 else minCtas) <= hopperCtasPerSm rActual nThreads := hocc.1.1.2
  have hbal : incThreads * (incRegs - rActual) <= decThreads * (rActual - decRegs) := by
    rcases hbalCond with rfl | hb
    . simp
    . rw [Nat.mul_comm incThreads (incRegs - rActual), Nat.mul_comm decThreads (rActual - decRegs)]
      exact hb
  have hd1 : decThreads * decRegs + decThreads * (rActual - decRegs) = decThreads * rActual := by
    rcases hdecCond with rfl | hd
    . simp
    . rw [<- Nat.mul_add]
      have : decRegs + (rActual - decRegs) = rActual := by omega
      rw [this]
  have hi1 : incThreads * rActual + incThreads * (incRegs - rActual) = incThreads * incRegs := by
    rcases hincCond with rfl | hi
    . simp
    . rw [<- Nat.mul_add]
      have : rActual + (incRegs - rActual) = incRegs := by omega
      rw [this]
  have hctaPool :
      decThreads * decRegs + incThreads * incRegs +
        (nThreads - decThreads - incThreads) * rActual <= nThreads * rActual := by
    have hrem : (decThreads + incThreads) * rActual +
        (nThreads - decThreads - incThreads) * rActual = nThreads * rActual := by
      rw [<- Nat.add_mul]
      have : decThreads + incThreads + (nThreads - decThreads - incThreads) = nThreads := by omega
      rw [this]
    have hsum : (decThreads + incThreads) * rActual =
        decThreads * rActual + incThreads * rActual := Nat.add_mul decThreads incThreads rActual
    omega
  have hrpwProps := hopperRegsPerWarp_mod256_and_ge_mul32 rActual hrPos hrLe
  have hrpwPos : 0 < hopperRegsPerWarp rActual := by omega
  have hwPos : 0 < (nThreads + 31) / 32 := by omega
  have hnLeW32 : nThreads <= ((nThreads + 31) / 32) * 32 := by omega
  have hctaReg : hopperCtasPerSm rActual nThreads <=
      ((16384 / hopperRegsPerWarp rActual) * 4) / ((nThreads + 31) / 32) := by
    unfold hopperCtasPerSm
    dsimp only
    have hg : (hopperRegsPerWarp rActual == 0 || nThreads == 0 || decide (1024 < nThreads)) = false := by
      simp
      omega
    simp only [hg, Bool.false_eq_true, ite_false]
    exact Nat.min_le_left _ _
  have hreqLeReg : (if minCtas = 0 then 1 else minCtas) <=
      ((16384 / hopperRegsPerWarp rActual) * 4) / ((nThreads + 31) / 32) :=
    Nat.le_trans hctas hctaReg
  have hreqW : (if minCtas = 0 then 1 else minCtas) * ((nThreads + 31) / 32) <=
      (16384 / hopperRegsPerWarp rActual) * 4 := by
    have h1 := Nat.mul_le_mul_right ((nThreads + 31) / 32) hreqLeReg
    have h2 : (((16384 / hopperRegsPerWarp rActual) * 4) / ((nThreads + 31) / 32)) *
        ((nThreads + 31) / 32) <= (16384 / hopperRegsPerWarp rActual) * 4 := by
      rw [Nat.mul_comm]
      exact Nat.mul_div_le _ _
    exact Nat.le_trans h1 h2
  have hreqWRpw : (if minCtas = 0 then 1 else minCtas) * ((nThreads + 31) / 32) *
      hopperRegsPerWarp rActual <= 65536 := by
    have h1 := Nat.mul_le_mul_right (hopperRegsPerWarp rActual) hreqW
    have h2 : (16384 / hopperRegsPerWarp rActual) * 4 * hopperRegsPerWarp rActual =
        (hopperRegsPerWarp rActual * (16384 / hopperRegsPerWarp rActual)) * 4 := by
      rw [Nat.mul_right_comm, Nat.mul_comm (16384 / hopperRegsPerWarp rActual)]
    have h3 : hopperRegsPerWarp rActual * (16384 / hopperRegsPerWarp rActual) <= 16384 :=
      Nat.mul_div_le 16384 (hopperRegsPerWarp rActual)
    have h4 : (hopperRegsPerWarp rActual * (16384 / hopperRegsPerWarp rActual)) * 4 <= 65536 := by
      omega
    rw [h2] at h1
    exact Nat.le_trans h1 h4
  have hnrLe : nThreads * rActual <= ((nThreads + 31) / 32) * hopperRegsPerWarp rActual := by
    have h1 := Nat.mul_le_mul_right rActual hnLeW32
    have h2 : ((nThreads + 31) / 32) * 32 * rActual = ((nThreads + 31) / 32) * (rActual * 32) := by
      rw [Nat.mul_assoc, Nat.mul_comm 32 rActual]
    have h3 := Nat.mul_le_mul_left ((nThreads + 31) / 32) hrpwProps.2.2
    rw [h2] at h1
    exact Nat.le_trans h1 h3
  have hsmBound : (if minCtas = 0 then 1 else minCtas) *
      (decThreads * decRegs + incThreads * incRegs +
        (nThreads - decThreads - incThreads) * rActual) <= 65536 := by
    have h1 := Nat.mul_le_mul_left (if minCtas = 0 then 1 else minCtas) hctaPool
    have h2 := Nat.mul_le_mul_left (if minCtas = 0 then 1 else minCtas) hnrLe
    have h2' : (if minCtas = 0 then 1 else minCtas) * (nThreads * rActual) <=
        (if minCtas = 0 then 1 else minCtas) * ((nThreads + 31) / 32) * hopperRegsPerWarp rActual := by
      rw [Nat.mul_assoc]
      exact h2
    exact Nat.le_trans h1 (Nat.le_trans h2' hreqWRpw)
  exact And.intro hbal (And.intro hctaPool hsmBound)

theorem setmaxnregLedgerValid_fa3_witness_and_overclaim_reject :
    setmaxnregLedgerValid 168 384 1 128 40 256 232 = true /\
    setmaxnregLedgerValid 168 384 1 128 40 256 240 = false := by
  exact And.intro rfl rfl

theorem setmaxnregLedgerValid_accepts_zero_dec_and_inc :
    setmaxnregLedgerValid 168 384 1 0 0 0 0 = true := rfl

theorem setmaxnregLedgerValid_rejects_inc_only_without_dec_credits
    (rActual nThreads minCtas decRegs incThreads incRegs : Nat)
    (hinc : 0 < incThreads) (hgt : rActual < incRegs) :
    setmaxnregLedgerValid rActual nThreads minCtas 0 decRegs incThreads incRegs = false /\
    setmaxnregLedgerValid 168 384 1 0 0 128 256 = false := by
  constructor
  . unfold setmaxnregLedgerValid
    have hnz : (incThreads == 0) = false := by simp; omega
    have hpos : 0 < (incRegs - rActual) * incThreads := Nat.mul_pos (by omega) hinc
    simp [hnz]
    intro _ _ _ _ _
    omega
  . rfl

theorem barCtaValid_enforces_warp_multiple_and_id_bound
    (barId threads ctaThreads : Nat) (cohortConserved : Bool)
    (h : barCtaValid barId threads ctaThreads cohortConserved = true) :
    barId < 16 /\ 0 < threads /\ threads <= ctaThreads /\
    ctaThreads <= 1024 /\ threads % 32 = 0 /\ cohortConserved = true := by
  unfold barCtaValid at h
  simp at h
  exact And.intro h.1.1.1.1.1 (And.intro h.1.1.1.1.2
    (And.intro h.1.1.1.2 (And.intro h.1.1.2 (And.intro h.1.2 h.2))))

theorem warpCollectiveUniformValid_rejects_divergent_or_half_warp
    (mask active : Nat) (div : Bool) :
    (Not (mask = 4294967295) -> warpCollectiveUniformValid mask active div = false) /\
    warpCollectiveUniformValid mask active true = false /\
    warpCollectiveUniformValid 65535 16 false = false /\
    warpCollectiveUniformValid 4294967295 32 false = true := by
  constructor
  . intro hne
    unfold warpCollectiveUniformValid
    have hm : (mask == 4294967295) = false := by simp [hne]
    simp [hm]
  . constructor
    . unfold warpCollectiveUniformValid; simp
    . exact And.intro rfl rfl

/-! ## Bucket H4: T3_sm90a TMA 1D-5D, mbarrier, & Destination-Completed Cluster DSM -/

/-- TMA 1D-5D + mbarrier lifecycle and tx/arrival conservation predicate (PAG-3).
    Both expectTx and arrivedCnt must be strictly positive (0 == 0 is rejected). -/
def tmaMbarValid
    (rank : Nat) (mbarInited fenceMbarInit : Bool)
    (expectTx issuedTx arrivedCnt expectedCnt : Nat)
    (waited invaled : Bool) : Bool :=
  decide (1 <= rank) && decide (rank <= 5) &&
  mbarInited && fenceMbarInit &&
  decide (0 < expectTx) && (expectTx == issuedTx) &&
  decide (0 < arrivedCnt) && (arrivedCnt == expectedCnt) &&
  waited && invaled

/-- TMA bulk store visibility predicate (PAG-3):
    cp.async.bulk.wait_group.read drains SMEM source reads only;
    peer/cross-CTA global visibility requires full wait_group drain AND peer fence. -/
def tmaStoreVisValid
    (waitReadOnly waitBulkDrained hasPeerFence peerVisibleReq : Bool) : Bool :=
  if peerVisibleReq then
    waitBulkDrained && hasPeerFence
  else
    waitReadOnly || waitBulkDrained

/-- Destination-completed Cluster DSM protocol predicate (PAG-3).
    Valid cluster ranks on Hopper: 1, 2, 4, 8, 16. -/
def clusterDsmValid
    (fenceMbarInit entryClusterBar destMbarWaited exitClusterBar earlyReturnBypass : Bool)
    (clusterRank : Nat) : Bool :=
  fenceMbarInit && entryClusterBar && destMbarWaited && exitClusterBar &&
  (!earlyReturnBypass) &&
  (clusterRank == 1 || clusterRank == 2 || clusterRank == 4 ||
   clusterRank == 8 || clusterRank == 16)

theorem tmaMbarValid_rank_bounds
    (rank : Nat) (mi fm : Bool) (et it ac ec : Nat) (w inv : Bool)
    (h : tmaMbarValid rank mi fm et it ac ec w inv = true) :
    1 <= rank /\ rank <= 5 := by
  unfold tmaMbarValid at h
  simp at h
  exact h.1.1.1.1.1.1.1.1

theorem tmaMbarValid_rejects_rank_0_and_ge_6
    (rank : Nat) (mi fm : Bool) (et it ac ec : Nat) (w inv : Bool) :
    tmaMbarValid 0 mi fm et it ac ec w inv = false /\
    (6 <= rank -> tmaMbarValid rank mi fm et it ac ec w inv = false) := by
  constructor
  . unfold tmaMbarValid; simp
  . intro h6
    unfold tmaMbarValid
    have hle : decide (rank <= 5) = false := by simp; omega
    simp [hle]

theorem tmaMbarValid_rejects_zero_expectTx
    (rank : Nat) (mi fm : Bool) (it ac ec : Nat) (w inv : Bool) :
    tmaMbarValid rank mi fm 0 it ac ec w inv = false := by
  unfold tmaMbarValid
  simp

theorem tmaMbarValid_rejects_zero_arrivedCnt
    (rank : Nat) (mi fm : Bool) (et it ec : Nat) (w inv : Bool) :
    tmaMbarValid rank mi fm et it 0 ec w inv = false := by
  unfold tmaMbarValid
  simp

theorem tmaMbarValid_rejects_expectTx_mismatch
    (rank : Nat) (mi fm : Bool) (et it ac ec : Nat) (w inv : Bool)
    (hne : Not (et = it)) :
    tmaMbarValid rank mi fm et it ac ec w inv = false := by
  unfold tmaMbarValid
  have hm : (et == it) = false := by simp [hne]
  simp [hm]

theorem tmaMbarValid_rejects_missing_fenceMbarInit
    (rank : Nat) (mi : Bool) (et it ac ec : Nat) (w inv : Bool) :
    tmaMbarValid rank mi false et it ac ec w inv = false := by
  unfold tmaMbarValid
  simp

theorem tmaMbarValid_rejects_missing_inval_or_wait
    (rank : Nat) (mi fm : Bool) (et it ac ec : Nat) (w inv : Bool) :
    tmaMbarValid rank mi fm et it ac ec w false = false /\
    tmaMbarValid rank mi fm et it ac ec false inv = false := by
  unfold tmaMbarValid
  exact And.intro (by simp) (by simp)

theorem tmaMbarValid_implies_conservation
    (rank : Nat) (mi fm : Bool) (et it ac ec : Nat) (w inv : Bool)
    (h : tmaMbarValid rank mi fm et it ac ec w inv = true) :
    0 < et /\ et = it /\ 0 < ac /\ ac = ec /\ mi = true /\ fm = true /\ w = true /\ inv = true := by
  unfold tmaMbarValid at h
  simp at h
  exact And.intro h.1.1.1.1.1.2 (And.intro h.1.1.1.1.2 (And.intro h.1.1.1.2
    (And.intro h.1.1.2 (And.intro h.1.1.1.1.1.1.1.2
      (And.intro h.1.1.1.1.1.1.2 (And.intro h.1.2 h.2))))))

theorem tmaStoreVisValid_waitReadOnly_insufficient_for_peer
    (hasPeerFence : Bool) :
    tmaStoreVisValid true false hasPeerFence true = false := by
  cases hasPeerFence <;> rfl

theorem tmaStoreVisValid_requires_peer_fence_when_peer_req
    (waitReadOnly waitBulkDrained : Bool) :
    tmaStoreVisValid waitReadOnly waitBulkDrained false true = false := by
  cases waitReadOnly <;> cases waitBulkDrained <;> rfl

theorem tmaStoreVisValid_bulk_and_fence_sufficient
    (waitReadOnly peerVisibleReq : Bool) :
    tmaStoreVisValid waitReadOnly true true peerVisibleReq = true := by
  cases waitReadOnly <;> cases peerVisibleReq <;> rfl

theorem clusterDsmValid_rejects_missing_dest_mbar_wait
    (fm en ex bp : Bool) (r : Nat) :
    clusterDsmValid fm en false ex bp r = false := by
  unfold clusterDsmValid
  simp

theorem clusterDsmValid_rejects_early_return_and_missing_fence
    (fm en dm ex bp : Bool) (r : Nat) :
    clusterDsmValid fm en dm ex true r = false /\
    clusterDsmValid false en dm ex bp r = false := by
  unfold clusterDsmValid
  exact And.intro (by simp) (by simp)

theorem clusterDsmValid_rank_valid_and_rejects_invalid
    (fm en dm ex bp : Bool) (r : Nat) :
    (clusterDsmValid fm en dm ex bp r = true ->
      r = 1 \/ r = 2 \/ r = 4 \/ r = 8 \/ r = 16) /\
    clusterDsmValid fm en dm ex bp 0 = false /\
    clusterDsmValid fm en dm ex bp 3 = false /\
    clusterDsmValid fm en dm ex bp 32 = false := by
  constructor
  . intro h
    unfold clusterDsmValid at h
    simp at h
    rcases h.2 with (((rfl | rfl) | rfl) | rfl) | rfl
    . exact Or.inl rfl
    . exact Or.inr (Or.inl rfl)
    . exact Or.inr (Or.inr (Or.inl rfl))
    . exact Or.inr (Or.inr (Or.inr (Or.inl rfl)))
    . exact Or.inr (Or.inr (Or.inr (Or.inr rfl)))
  . unfold clusterDsmValid
    exact And.intro (by simp) (And.intro (by simp) (by simp))

/-! ## Bucket H5: T4_sm90a Hopper 32B/64B/128B SMEM Swizzle Bijections & Opt-In Capacity -/

/-- Hopper 16B-atom XOR swizzle permutation per row.
    swizzle: 0=none, 1=sw128 (mod 8), 2=sw64 (mod 4), 3=sw32 (mod 2). -/
def hopperSwizzleAtom (swizzle row atomCol : Nat) : Nat :=
  if swizzle == 0 then atomCol
  else if swizzle == 1 then Nat.xor atomCol (row % 8)
  else if swizzle == 2 then Nat.xor atomCol (row % 4)
  else if swizzle == 3 then Nat.xor atomCol (row % 2)
  else atomCol

/-- Hopper H100 opt-in SMEM capacity bound (227 KiB = 232448 bytes). -/
def hopperSmemOptinOk (bytes : Nat) : Bool :=
  decide (bytes <= 232448)

theorem hopperSwizzleAtom_involution (swizzle row atomCol : Nat) :
    hopperSwizzleAtom swizzle row (hopperSwizzleAtom swizzle row atomCol) = atomCol := by
  have hxor : forall (a b : Nat), (a ^^^ b) ^^^ b = a := by
    intro a b
    apply Nat.eq_of_testBit_eq
    intro i
    simp [Nat.testBit_xor]
  unfold hopperSwizzleAtom
  by_cases h0 : swizzle = 0
  . subst h0; simp
  . by_cases h1 : swizzle = 1
    . subst h1; simp [hxor]
    . by_cases h2 : swizzle = 2
      . subst h2; simp [hxor]
      . by_cases h3 : swizzle = 3
        . subst h3; simp [hxor]
        . simp [h0, h1, h2, h3]

theorem hopperSwizzleAtom_sw128_involution_and_range (row atomCol : Nat)
    (hlt : atomCol < 8) :
    hopperSwizzleAtom 1 row (hopperSwizzleAtom 1 row atomCol) = atomCol /\
    hopperSwizzleAtom 1 row atomCol < 8 := by
  constructor
  . exact hopperSwizzleAtom_involution 1 row atomCol
  . unfold hopperSwizzleAtom
    simp only [Nat.reduceBEq, Bool.false_eq_true, ite_false, ite_true]
    have hr : row % 8 < 8 := Nat.mod_lt row (by omega)
    exact Nat.xor_lt_two_pow (n := 3) hlt hr

theorem hopperSwizzleAtom_sw64_involution_and_range (row atomCol : Nat)
    (hlt : atomCol < 4) :
    hopperSwizzleAtom 2 row (hopperSwizzleAtom 2 row atomCol) = atomCol /\
    hopperSwizzleAtom 2 row atomCol < 4 := by
  constructor
  . exact hopperSwizzleAtom_involution 2 row atomCol
  . unfold hopperSwizzleAtom
    simp only [Nat.reduceBEq, Bool.false_eq_true, ite_false, ite_true]
    have hr : row % 4 < 4 := Nat.mod_lt row (by omega)
    exact Nat.xor_lt_two_pow (n := 2) hlt hr

theorem hopperSwizzleAtom_sw32_involution_and_range (row atomCol : Nat)
    (hlt : atomCol < 2) :
    hopperSwizzleAtom 3 row (hopperSwizzleAtom 3 row atomCol) = atomCol /\
    hopperSwizzleAtom 3 row atomCol < 2 := by
  constructor
  . exact hopperSwizzleAtom_involution 3 row atomCol
  . unfold hopperSwizzleAtom
    simp only [Nat.reduceBEq, Bool.false_eq_true, ite_false, ite_true]
    have hr : row % 2 < 2 := Nat.mod_lt row (by omega)
    exact Nat.xor_lt_two_pow (n := 1) hlt hr

theorem hopperSwizzleAtom_injective (swizzle row c1 c2 : Nat)
    (heq : hopperSwizzleAtom swizzle row c1 = hopperSwizzleAtom swizzle row c2) :
    c1 = c2 := by
  have h1 := hopperSwizzleAtom_involution swizzle row c1
  have h2 := hopperSwizzleAtom_involution swizzle row c2
  rw [<- h1, <- h2, heq]

theorem hopperSwizzleAtom_surjective (swizzle row target : Nat) :
    Exists (fun c => hopperSwizzleAtom swizzle row c = target) :=
  Exists.intro (hopperSwizzleAtom swizzle row target)
    (hopperSwizzleAtom_involution swizzle row target)

theorem hopperSmemOptinOk_exact_boundary :
    hopperSmemOptinOk 232448 = true /\ hopperSmemOptinOk 232449 = false := by
  exact And.intro rfl rfl

theorem hopperSmemOptinOk_mono (b1 b2 : Nat)
    (hle : b1 <= b2) (h : hopperSmemOptinOk b2 = true) :
    hopperSmemOptinOk b1 = true := by
  unfold hopperSmemOptinOk at *
  simp at *
  omega

/-! ## Bucket H6: PAG-5..PAG-7 5-Tier V1 Route Precedence, Pre-Staging, DLPack Retirement, & Physical Aliasing -/

/-- Unambiguous 5-tier V1 route precedence classifier (PAG-6).
    1=Runtime-Owned/Owned DLPack, 2=Eager, 3=ARG_STATIC, 4=CG_PATCH eligible, 5=Default Staged. -/
def v1RouteTier
    (isRuntimeOrOwned isEager isArgStatic isCgPatchEligible : Bool) : Nat :=
  if isRuntimeOrOwned then 1
  else if isEager then 2
  else if isArgStatic then 3
  else if isCgPatchEligible then 4
  else 5

/-- V1 route precedence validity including scoped retirement of RT_PLAN_BIND_STREAK
    on Tier 5 raw-pointer arguments (retained only on Tier 1 runtime-owned slots). -/
def v1RoutePrecedenceValid
    (tier : Nat)
    (isRuntimeOrOwned isEager isArgStatic isCgPatchEligible rawBindStreakUsed : Bool) : Bool :=
  (tier == v1RouteTier isRuntimeOrOwned isEager isArgStatic isCgPatchEligible) &&
  ((!rawBindStreakUsed) || (tier == 1))

/-- Cross-stream pre-staging ordering validity (PAG-6).
    ceState: 0=NONE/COMPLETED, 1=RECORDED, 2=PENDING, 3=SYNCING, 4=SYNC_UNKNOWN. -/
def prestagingOrderValid
    (effStreamId lastStreamId lastCeState : Nat) (hasWaitEvent : Bool) : Bool :=
  if lastCeState == 0 then true
  else if lastCeState == 1 then
    if effStreamId != 0 && effStreamId == lastStreamId then true
    else hasWaitEvent
  else false

/-- Owned DLPack import (BACKING_FOREIGN_DLPACK) unlocked exact-once retirement predicate (PAG-7). -/
def dlpackRetireValid
    (hostRefs : Nat)
    (allPendingDone allSnapDone inForkedChild processExiting outsideLock : Bool)
    (callbackCount : Nat) : Bool :=
  (hostRefs == 0) &&
  allPendingDone &&
  allSnapDone &&
  (!inForkedChild) &&
  (!processExiting) &&
  outsideLock &&
  (callbackCount == 1)

/-- Provenance-gated canonical physical-address aliasing predicate with static :in-place-safe (PAG-6).
    dom: 0=DOMAIN_NON_VMM, 1=DOMAIN_VMM_PHYS_HANDLE, >=2=UNKNOWN. -/
def inPlacePhysAliasValid
    (dom1 id1 off1 len1 s1 e1 dom2 id2 off2 len2 s2 e2 : Nat)
    (staticInPlaceSafe staged : Bool) : Bool :=
  let span1 := ((len1 - 1) * s1 + 1) * e1
  let span2 := ((len2 - 1) * s2 + 1) * e2
  let viewsOk :=
    decide (dom1 < 2) && decide (dom2 < 2) &&
    decide (0 < len1) && decide (0 < len2) &&
    decide (0 < s1) && decide (0 < s2) &&
    decide (0 < e1) && decide (0 < e2) &&
    decide (off1 + span1 <= 9223372036854775807) &&
    decide (off2 + span2 <= 9223372036854775807)
  if !viewsOk then false
  else if staged then true
  else
    ((dom1 != dom2) || (id1 != id2) ||
     decide (off1 + span1 <= off2) || decide (off2 + span2 <= off1)) ||
    (staticInPlaceSafe && (dom1 == dom2) && (id1 == id2) && (off1 == off2) &&
     (len1 == len2) && (s1 == s2) && (e1 == e2))

theorem v1RouteTier_bounds (r e s c : Bool) :
    1 <= v1RouteTier r e s c /\ v1RouteTier r e s c <= 5 := by
  cases r <;> cases e <;> cases s <;> cases c <;> simp [v1RouteTier]

theorem v1RouteTier_tier1_overrides_all (e s c : Bool) :
    v1RouteTier true e s c = 1 := rfl

theorem v1RouteTier_tier4_cg_patch_overrides_tier5 :
    v1RouteTier false false false true = 4 /\
    v1RouteTier false false false false = 5 := by
  exact And.intro rfl rfl

theorem v1RoutePrecedenceValid_tier2_rejects_raw_bind_streak (s c : Bool) :
    v1RoutePrecedenceValid 2 false true s c true = false := by
  cases s <;> cases c <;> rfl

theorem v1RoutePrecedenceValid_tiers_2_to_5_reject_raw_bind_streak
    (tier : Nat) (r e s c : Bool) (hge : 2 <= tier) :
    v1RoutePrecedenceValid tier r e s c true = false := by
  unfold v1RoutePrecedenceValid
  have hne : (tier == 1) = false := by simp; omega
  simp [hne]

theorem v1RoutePrecedenceValid_tier5_rejects_raw_bind_streak :
    v1RoutePrecedenceValid 5 false false false false true = false := rfl

theorem v1RoutePrecedenceValid_tier1_permits_raw_bind_streak (e s c : Bool) :
    v1RoutePrecedenceValid 1 true e s c true = true := rfl

theorem prestagingOrderValid_cross_stream_requires_wait_event
    (eff last : Nat) (hne : Not (eff = last)) :
    prestagingOrderValid eff last 1 false = false /\
    prestagingOrderValid eff last 1 true = true := by
  unfold prestagingOrderValid
  have hbeq : (eff == last) = false := by simp [hne]
  simp [hbeq]

theorem prestagingOrderValid_stream0_recorded_requires_wait_event (last : Nat) :
    prestagingOrderValid 0 last 1 false = false /\
    prestagingOrderValid 0 last 1 true = true := by
  unfold prestagingOrderValid
  simp

theorem prestagingOrderValid_rejects_pending_syncing_unknown
    (eff last state : Nat) (hasWait : Bool) (hge : 2 <= state) :
    prestagingOrderValid eff last state hasWait = false := by
  unfold prestagingOrderValid
  have h0 : (state == 0) = false := by simp; omega
  have h1 : (state == 1) = false := by simp; omega
  simp [h0, h1]

theorem prestagingOrderValid_same_nonzero_stream_fifo_and_completed
    (s eff last : Nat) (hasWait : Bool) :
    (0 < s -> prestagingOrderValid s s 1 false = true) /\
    prestagingOrderValid eff last 0 hasWait = true := by
  constructor
  . intro hpos
    unfold prestagingOrderValid
    have hnz : (s != 0) = true := by simp; omega
    simp [hnz]
  . rfl

theorem dlpackRetireValid_exact_conditions
    (refs : Nat) (pend snap forked exiting outLock : Bool) (cb : Nat) :
    dlpackRetireValid refs pend snap forked exiting outLock cb = true <->
    (refs = 0 /\ pend = true /\ snap = true /\ forked = false /\
     exiting = false /\ outLock = true /\ cb = 1) := by
  unfold dlpackRetireValid
  constructor
  . intro h
    simp at h
    exact And.intro h.1.1.1.1.1.1 (And.intro h.1.1.1.1.1.2
      (And.intro h.1.1.1.1.2 (And.intro h.1.1.1.2
        (And.intro h.1.1.2 (And.intro h.1.2 h.2)))))
  . intro h
    have h1 := h.1
    have h2 := h.2.1
    have h3 := h.2.2.1
    have h4 := h.2.2.2.1
    have h5 := h.2.2.2.2.1
    have h6 := h.2.2.2.2.2.1
    have h7 := h.2.2.2.2.2.2
    subst h1; subst h2; subst h3; subst h4; subst h5; subst h6; subst h7
    rfl

theorem dlpackRetireValid_rejects_fork_exit_lock_nonzero_refs_or_bad_cb
    (refs : Nat) (pend snap forked exiting outLock : Bool) (cb : Nat) :
    (0 < refs -> dlpackRetireValid refs pend snap forked exiting outLock cb = false) /\
    dlpackRetireValid 0 true true true false true 1 = false /\
    dlpackRetireValid 0 true true false true true 1 = false /\
    dlpackRetireValid 0 true true false false false 1 = false /\
    dlpackRetireValid 0 true true false false true 0 = false /\
    dlpackRetireValid 0 true true false false true 2 = false := by
  constructor
  . intro hpos
    unfold dlpackRetireValid
    have hnz : (refs == 0) = false := by simp; omega
    simp [hnz]
  . exact And.intro rfl (And.intro rfl (And.intro rfl (And.intro rfl rfl)))

theorem inPlacePhysAliasValid_accepts_exact_alias
    (dom id off len stride eb : Nat)
    (hdom : dom < 2) (hlen : 0 < len) (hstr : 0 < stride) (heb : 0 < eb)
    (hbnd : off + ((len - 1) * stride + 1) * eb <= 9223372036854775807) :
    inPlacePhysAliasValid dom id off len stride eb dom id off len stride eb true false = true := by
  unfold inPlacePhysAliasValid
  dsimp only
  simp [hdom, hlen, hstr, heb, hbnd]

theorem inPlacePhysAliasValid_rejects_shifted_overlap_and_unknown_prov
    (dom1 id1 off1 len1 s1 e1 dom2 id2 off2 len2 s2 e2 : Nat)
    (ip : Bool) :
    (dom1 < 2 -> dom1 = dom2 -> id1 = id2 ->
      off1 < off2 -> off2 < off1 + ((len1 - 1) * s1 + 1) * e1 ->
      inPlacePhysAliasValid dom1 id1 off1 len1 s1 e1 dom2 id2 off2 len2 s2 e2 ip false = false) /\
    ((2 <= dom1 \/ 2 <= dom2) ->
      inPlacePhysAliasValid dom1 id1 off1 len1 s1 e1 dom2 id2 off2 len2 s2 e2 ip false = false) := by
  constructor
  . intro hdom heqd heqi hlt1 hlt2
    subst heqd
    subst heqi
    unfold inPlacePhysAliasValid
    dsimp only
    by_cases hv :
        (decide (dom1 < 2) && decide (dom1 < 2) &&
         decide (0 < len1) && decide (0 < len2) &&
         decide (0 < s1) && decide (0 < s2) &&
         decide (0 < e1) && decide (0 < e2) &&
         decide (off1 + ((len1 - 1) * s1 + 1) * e1 <= 9223372036854775807) &&
         decide (off2 + ((len2 - 1) * s2 + 1) * e2 <= 9223372036854775807)) = true
    . simp only [hv, Bool.not_true, Bool.false_eq_true, ite_false]
      have h1 : decide (off1 + ((len1 - 1) * s1 + 1) * e1 <= off2) = false := by simp; omega
      have h2 : decide (off2 + ((len2 - 1) * s2 + 1) * e2 <= off1) = false := by simp; omega
      have h3 : (off1 == off2) = false := by simp; omega
      simp [h1, h2, h3]
    . have hvf :
          (decide (dom1 < 2) && decide (dom1 < 2) &&
           decide (0 < len1) && decide (0 < len2) &&
           decide (0 < s1) && decide (0 < s2) &&
           decide (0 < e1) && decide (0 < e2) &&
           decide (off1 + ((len1 - 1) * s1 + 1) * e1 <= 9223372036854775807) &&
           decide (off2 + ((len2 - 1) * s2 + 1) * e2 <= 9223372036854775807)) = false := by
        cases h0 :
            (decide (dom1 < 2) && decide (dom1 < 2) &&
             decide (0 < len1) && decide (0 < len2) &&
             decide (0 < s1) && decide (0 < s2) &&
             decide (0 < e1) && decide (0 < e2) &&
             decide (off1 + ((len1 - 1) * s1 + 1) * e1 <= 9223372036854775807) &&
             decide (off2 + ((len2 - 1) * s2 + 1) * e2 <= 9223372036854775807))
        . rfl
        . exact False.elim (hv h0)
      simp only [hvf, Bool.not_false, ite_true]
  . intro hunk
    unfold inPlacePhysAliasValid
    dsimp only
    rcases hunk with h1 | h2
    . have hd1 : decide (dom1 < 2) = false := by simp; omega
      simp [hd1]
    . have hd2 : decide (dom2 < 2) = false := by simp; omega
      simp [hd2]

end AlienML.PureAlnGpuSm90a
