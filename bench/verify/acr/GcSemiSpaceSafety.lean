/- Wave 10A ACR byte-capped power-of-2 old-gen slab pool, per-worker magazines,
   split-VMA tracking and `--acr --lib` 0-byte teardown: formal verification models
   for the Alien Concurrent Runtime (ACR). Dependency-free Lean 4 (core Init only,
   no Lake, no Mathlib).

   Source (Wave 10A, `c505b2b01` on `main`; six buckets up to 2 MiB since the 1 MiB / 2 MiB
   extension):
   - `rt_acr_old_bucket`, `rt_acr_old_pool_reserve`, `rt_acr_old_alloc` and
     `rt_acr_old_free` in `src/xa_acr_runtime_core.aln`, `rt_acr_old_pool_trim_idle` and
     `rt_acr_old_pool_drain` in `src/xa_acr_runtime.aln` (per-worker magazines at scheduler
     `TC+127792 + b*16`, `(head, count)`, capacity `8 >> b`, 1 for the 1 MiB and 2 MiB
     buckets; global buckets `acr_old_pool_free` / `acr_old_pool_cnt` under
     `acr_old_pool_lock`; byte counter `acr_old_pool_bytes`; cap `acr_old_pool_cap` stored as
     `ocap + 1`).
   - The `TC+184` VMA-split flag (inside the live snapshot range) set after
     `MREMAP_DONTUNMAP` / `MREMAP_FIXED`
     in `src/xa_acr_runtime.aln`, checked on every old-space release
     (`rt_gc_run` path C in `src/xa_air_rt_w1_sys_gc_b.aln`, reap and kill paths in
     `src/xa_acr_runtime_sched.aln`, and `rt_acr_stk_drop` through snapshot bit 36):
     a split slab is unmapped, an unsplit one goes to `rt_acr_old_free`.
   - `rt_acr_lib_drain_old_mags` and the `rt_acr_old_pool_drain` call in the
     `--acr --lib` scheduler release (`src/xa_acr_compile.aln`).

   What is proved (0 sorry, 0 axiom, 0 admit, 0 native_decide):
   1. `Bucket`: exact `{64K, 128K, 256K, 512K, 1M, 2M}` bucket map, per-worker magazine
      capacity `8 >> b`, 1 for the two large buckets (exactly 512 KiB per small bucket,
      5 MiB per worker), path C to-space rounding, cap encoding (`ocap + 1`, `0` = default
      64 MiB, `ocap = 0` disables pooling) and the CAS reserve bound.
   2. `Pool`: every region is in exactly one location (`actor`, in-flight
      `reserved`/`popped`/`trimming`, `mag w b`, `glob b`, `unmapped`). Across every
      mmap/OOM/pop/debit/free/reserve/push/trim/teardown transition: `acr_old_pool_bytes <= cap`,
      and while the pool runs `acr_old_pool_bytes = sum(magazine bytes) +
      sum(global bucket bytes) + in-flight bytes` (exact, including an effective cap of `0`
      and failed reserve; during teardown the unmapped-but-undebited magazine bytes are a
      ghost term until the final drain resets the counter),
      exact magazine and bucket counts, magazine capacity, bucket-sized pooled slabs,
      split VMAs never pooled and always unmapped on release, unmapped regions never
      reused, allocation only from the pool or a fresh mapping, no double free.
   3. `--acr --lib` teardown: once the release has started (all actors reaped, nothing in
      flight), draining every worker magazine and then every global bucket leaves
      `acr_old_pool_bytes = 0` and zero live regions; skipping the magazine drain leaks
      mapped slabs (negative control); recycling a split slab breaks the invariant
      (negative control for the caller-side `TC+184` check).

   Model assumptions (documented in full in `bench/verify/acr/README.md`): atomic steps;
   magazines touched only by their own worker; a fixed effective cap (the cap word is not
   state, the `effCap` lemmas only describe its encoding); trim and `markSplit` steps
   over-approximate the source's trim gating (including the per-bucket idle hysteresis
   `rt_acr_old_bkt_idle` and the warm budget `rt_acr_old_warm_cap`) and split detection; the
   split flag is modeled per region; slab contents (and so the zeroing `rt_acr_old_zero` does)
   are not modeled. -/

namespace GcSemiSpaceSafety

/-- Point update on `Nat`-indexed state. -/
def upd {α : Type} (f : Nat → α) (k : Nat) (v : α) : Nat → α :=
  fun x => if x = k then v else f x

theorem upd_same {α : Type} (f : Nat → α) (k : Nat) (v : α) : upd f k v k = v := by
  simp [upd]

theorem upd_other {α : Type} (f : Nat → α) (k x : Nat) (v : α) (h : x ≠ k) :
    upd f k v x = f x := by
  simp [upd, h]

/-! ============================================================================
    1. Buckets, magazine capacity, cap encoding and reserve (`Bucket`)
    ============================================================================ -/

namespace Bucket

/-- `rt_acr_old_bucket`: exact power-of-2 slab sizes map to buckets `0..5`, else `-1`. -/
def bucket (sz : Nat) : Option Nat :=
  if sz = 65536 then some 0
  else if sz = 131072 then some 1
  else if sz = 262144 then some 2
  else if sz = 524288 then some 3
  else if sz = 1048576 then some 4
  else if sz = 2097152 then some 5
  else none

/-- Bucket slab size `(shl 65536 b)`. -/
def bsize (b : Nat) : Nat := 65536 * 2 ^ b

/-- Per-worker magazine capacity `(if (> b 3) 1 (shr 8 b))`: 8, 4, 2, 1, 1, 1 slabs. -/
def wcap (b : Nat) : Nat := if b < 4 then 8 / 2 ^ b else 1

theorem bucket_some_iff (sz b : Nat) : bucket sz = some b ↔ b < 6 ∧ sz = bsize b := by
  constructor
  · intro h
    unfold bucket at h
    split at h
    · rename_i h0; cases h; subst h0; decide
    · split at h
      · rename_i h1; cases h; subst h1; decide
      · split at h
        · rename_i h2; cases h; subst h2; decide
        · split at h
          · rename_i h3; cases h; subst h3; decide
          · split at h
            · rename_i h4; cases h; subst h4; decide
            · split at h
              · rename_i h5; cases h; subst h5; decide
              · cases h
  · rintro ⟨hb, rfl⟩
    match b, hb with
    | 0, _ => rfl
    | 1, _ => rfl
    | 2, _ => rfl
    | 3, _ => rfl
    | 4, _ => rfl
    | 5, _ => rfl

/-- Pooled slabs are between 64 KiB and 2 MiB. -/
theorem bucket_range {sz b : Nat} (h : bucket sz = some b) :
    b < 6 ∧ 65536 ≤ sz ∧ sz ≤ 2097152 := by
  obtain ⟨hb, rfl⟩ := (bucket_some_iff sz b).1 h
  match b, hb with
  | 0, _ => decide
  | 1, _ => decide
  | 2, _ => decide
  | 3, _ => decide
  | 4, _ => decide
  | 5, _ => decide

/-- One bucket holds exactly one slab size. -/
theorem bucket_inj {sz sz' b : Nat} (h : bucket sz = some b) (h' : bucket sz' = some b) :
    sz = sz' := by
  rw [((bucket_some_iff sz b).1 h).2, ((bucket_some_iff sz' b).1 h').2]

/-- Each per-worker magazine of the four small buckets holds at most 512 KiB (the 1 MiB and
    2 MiB magazines hold one slab each). -/
theorem wcap_bytes (b : Nat) (hb : b < 4) : wcap b * bsize b = 524288 := by
  match b, hb with
  | 0, _ => decide
  | 1, _ => decide
  | 2, _ => decide
  | 3, _ => decide

/-- The six magazines of one worker hold at most 5 MiB. -/
theorem worker_mag_capacity :
    wcap 0 * bsize 0 + wcap 1 * bsize 1 + wcap 2 * bsize 2 + wcap 3 * bsize 3 +
      wcap 4 * bsize 4 + wcap 5 * bsize 5 = 5242880 := by
  decide

/-- Path C to-space rounding of `rt_gc_run` for ACR (`<= 2 MiB` rounds up to a bucket). -/
def roundBucket (n : Nat) : Nat :=
  if n ≤ 65536 then 65536
  else if n ≤ 131072 then 131072
  else if n ≤ 262144 then 262144
  else if n ≤ 524288 then 524288
  else if n ≤ 1048576 then 1048576
  else if n ≤ 2097152 then 2097152
  else n

theorem round_bucket_poolable (n : Nat) (h : n ≤ 2097152) :
    n ≤ roundBucket n ∧ (bucket (roundBucket n)).isSome = true := by
  unfold roundBucket
  by_cases h0 : n ≤ 65536
  · simp [h0, bucket]
  · by_cases h1 : n ≤ 131072
    · simp [h0, h1, bucket]
    · by_cases h2 : n ≤ 262144
      · simp [h0, h1, h2, bucket] <;> omega
      · by_cases h3 : n ≤ 524288
        · simp [h0, h1, h2, h3, bucket] <;> omega
        · by_cases h4 : n ≤ 1048576
          · simp [h0, h1, h2, h3, h4, bucket] <;> omega
          · simp [h0, h1, h2, h3, h4, h, bucket] <;> omega

/-- Effective cap from `acr_old_pool_cap` (`raw = ocap + 1`; `0` = never initialized;
    `-1` = disabled after `rt_acr_old_pool_drain`). -/
def effCap (raw : Int) : Nat := if raw > 0 then (raw - 1).toNat else if raw < 0 then 0 else 67108864

theorem effCap_env (ocap : Nat) : effCap ((ocap : Int) + 1) = ocap := by
  unfold effCap
  split
  · omega
  · rename_i h; exact absurd (by omega) h

/-- Encoding lemma: after `--acr --lib` shutdown the cap word is `-1`, which reads as effective
    cap `0`, so a late `rt_acr_old_free` takes the bypass `munmap` path. The cap word itself is
    not transition-system state (`Step` takes a fixed effective cap). -/
theorem effCap_after_drain : effCap (-1) = 0 := by decide

/-- `ALIEN_ACR_OLD_POOL_CAP=0` stores `raw = 1`: effective cap `0` (pool disabled). -/
theorem effCap_disabled : effCap 1 = 0 := by decide

/-- An uninitialized cap word (`raw = 0`) reads as the 64 MiB default. -/
theorem effCap_default : effCap 0 = 67108864 ∧ 67108864 = 64 * 1048576 := by decide

/-- `rt_acr_old_pool_reserve` (one successful CAS): reserve `sz` only if it fits under `cap`. -/
def reserve (cur sz cap : Nat) : Option Nat := if cur + sz ≤ cap then some (cur + sz) else none

theorem reserve_le_cap {cur sz cap v : Nat} (h : reserve cur sz cap = some v) :
    v = cur + sz ∧ v ≤ cap := by
  unfold reserve at h
  split at h
  · cases h; exact ⟨rfl, by assumption⟩
  · cases h

theorem reserve_fail_iff (cur sz cap : Nat) : reserve cur sz cap = none ↔ cap < cur + sz := by
  unfold reserve
  constructor
  · intro h
    split at h
    · cases h
    · omega
  · intro h
    simp [show ¬ (cur + sz ≤ cap) by omega]

end Bucket

/-! ============================================================================
    2. Finite sums over region identifiers
    ============================================================================ -/

/-- `sumTo f n = f 0 + ... + f (n - 1)`. -/
def sumTo (f : Nat → Nat) : Nat → Nat
  | 0 => 0
  | k + 1 => sumTo f k + f k

theorem sumTo_congr {f g : Nat → Nat} {n : Nat} (h : ∀ i, i < n → f i = g i) :
    sumTo f n = sumTo g n := by
  induction n with
  | zero => rfl
  | succ m ih =>
    simp only [sumTo]
    rw [ih (fun i hi => h i (by omega)), h m (by omega)]

theorem sumTo_upd {f g : Nat → Nat} {k n : Nat} (hk : k < n) (hfg : ∀ i, i ≠ k → g i = f i) :
    sumTo g n + f k = sumTo f n + g k := by
  induction n with
  | zero => omega
  | succ m ih =>
    simp only [sumTo]
    by_cases hkm : k = m
    · subst hkm
      have : sumTo g k = sumTo f k := sumTo_congr (fun i hi => hfg i (by omega))
      omega
    · have h1 := ih (by omega)
      have h2 := hfg m (fun h => hkm h.symm)
      omega

theorem sumTo_split {f g h : Nat → Nat} {n : Nat} (hp : ∀ i, i < n → f i = g i + h i) :
    sumTo f n = sumTo g n + sumTo h n := by
  induction n with
  | zero => rfl
  | succ m ih =>
    simp only [sumTo]
    rw [ih (fun i hi => hp i (by omega)), hp m (by omega)]
    omega

theorem sumTo_le_of_lt {f : Nat → Nat} {k n : Nat} (hk : k < n) : f k ≤ sumTo f n := by
  induction n with
  | zero => omega
  | succ m ih =>
    simp only [sumTo]
    by_cases hkm : k = m
    · subst hkm; omega
    · have := ih (by omega); omega

theorem sumTo_eq_zero {f : Nat → Nat} {n : Nat} (h : ∀ i, i < n → f i = 0) : sumTo f n = 0 := by
  induction n with
  | zero => rfl
  | succ m ih =>
    simp only [sumTo]
    rw [ih (fun i hi => h i (by omega)), h m (by omega)]

theorem sumTo_zero_imp {f : Nat → Nat} {n : Nat} (h : sumTo f n = 0) : ∀ i, i < n → f i = 0 := by
  intro i hi
  have := sumTo_le_of_lt (f := f) hi
  omega

theorem sumTo_mono {f g : Nat → Nat} {n : Nat} (h : ∀ i, i < n → f i ≤ g i) :
    sumTo f n ≤ sumTo g n := by
  induction n with
  | zero => exact Nat.le_refl 0
  | succ m ih =>
    simp only [sumTo]
    have := ih (fun i hi => h i (by omega))
    have := h m (by omega)
    omega

/-- A sum of a constant `c` over the indices satisfying `P` is `c` times their count. -/
theorem sumTo_ind_const (P : Nat → Prop) [DecidablePred P] (f : Nat → Nat) (c n : Nat)
    (h : ∀ i, i < n → P i → f i = c) :
    sumTo (fun i => if P i then f i else 0) n = c * sumTo (fun i => if P i then 1 else 0) n := by
  induction n with
  | zero => simp [sumTo]
  | succ m ih =>
    simp only [sumTo]
    rw [ih (fun i hi hp => h i (by omega) hp), Nat.mul_add]
    by_cases hp : P m
    · simp [hp, h m (by omega) hp]
    · simp [hp]

/-! ============================================================================
    3. Old-gen slab pool state machine (`Pool`)
    ============================================================================ -/

namespace Pool

open Bucket

/-- Where one old-gen region (one `mmap`) currently is. -/
inductive Loc where
  /-- Not mapped (never mapped yet, or `munmap`ed). -/
  | unmapped
  /-- An actor's current old generation (`TC+40..+48`). -/
  | actor (a : Nat)
  /-- `rt_acr_old_free` after a successful reserve, before the push (bytes counted). -/
  | reserved (a : Nat)
  /-- In worker `w`'s bucket-`b` magazine (`TC+127792 + b*16`). -/
  | mag (w b : Nat)
  /-- In global bucket `b` (`acr_old_pool_free[b]`). -/
  | glob (b : Nat)
  /-- `rt_acr_old_alloc` after the pop, before the byte debit (bytes counted). -/
  | popped (a : Nat)
  /-- `rt_acr_old_pool_trim_idle` batch popped under the lock, before the debit. -/
  | trimming
  deriving DecidableEq

/-- Bytes of this location are included in `acr_old_pool_bytes`. -/
def Loc.counted : Loc → Bool
  | .reserved _ => true
  | .mag _ _ => true
  | .glob _ => true
  | .popped _ => true
  | .trimming => true
  | _ => false

def Loc.isMagOf (w : Nat) : Loc → Bool
  | .mag w' _ => w' == w
  | _ => false

def Loc.isMag : Loc → Bool
  | .mag _ _ => true
  | _ => false

def Loc.isGlob : Loc → Bool
  | .glob _ => true
  | _ => false

def Loc.inflight : Loc → Bool
  | .reserved _ => true
  | .popped _ => true
  | .trimming => true
  | _ => false

def Loc.live : Loc → Bool
  | .unmapped => false
  | _ => true

structure S where
  /-- Regions ever mapped; identifiers `< n` (an address reused by the kernel is a fresh id). -/
  n : Nat
  loc : Nat → Loc
  size : Nat → Nat
  /-- `TC+184` VMA-split flag of the owning actor's old generation. -/
  split : Nat → Bool
  /-- `acr_old_pool_bytes`. -/
  bytes : Nat
  /-- Magazine count word `TC+127792 + b*16 + 8` of worker `w`. -/
  magCnt : Nat → Nat → Nat
  /-- `acr_old_pool_cnt[b]`. -/
  globCnt : Nat → Nat
  /-- Ghost: magazine bytes unmapped by `rt_acr_lib_drain_old_mags` (not debited). -/
  torn : Nat
  /-- `--acr --lib` scheduler release in progress (workers joined, actors reaped). -/
  teardown : Bool
  /-- `rt_acr_old_pool_drain` has run. -/
  drained : Bool

def cw (size : Nat → Nat) (l : Loc) (i : Nat) : Nat := if l.counted then size i else 0

def pooledBytes (s : S) : Nat := sumTo (fun i => cw s.size (s.loc i) i) s.n
def magCount (s : S) (w b : Nat) : Nat := sumTo (fun i => if s.loc i = .mag w b then 1 else 0) s.n
def globCount (s : S) (b : Nat) : Nat := sumTo (fun i => if s.loc i = .glob b then 1 else 0) s.n
def magBytesW (s : S) (w : Nat) : Nat := sumTo (fun i => if (s.loc i).isMagOf w then s.size i else 0) s.n
def magBytes (s : S) : Nat := sumTo (fun i => if (s.loc i).isMag then s.size i else 0) s.n
def globBytes (s : S) : Nat := sumTo (fun i => if (s.loc i).isGlob then s.size i else 0) s.n
def inflightBytes (s : S) : Nat := sumTo (fun i => if (s.loc i).inflight then s.size i else 0) s.n
def liveCount (s : S) : Nat := sumTo (fun i => if (s.loc i).live then 1 else 0) s.n

def upd2 (f : Nat → Nat → Nat) (w b v : Nat) : Nat → Nat → Nat :=
  fun w' b' => if w' = w ∧ b' = b then v else f w' b'

/-- `rt_acr_lib_drain_old_mags tc`: unmap every slab of worker `w`'s six magazines and zero
    their `(head, count)` words, without touching `acr_old_pool_bytes`. -/
def drainMagsF (s : S) (w : Nat) : S :=
  { s with loc := fun i => if (s.loc i).isMagOf w then .unmapped else s.loc i,
           magCnt := fun w' b => if w' = w then 0 else s.magCnt w' b,
           torn := s.torn + magBytesW s w }

/-- `rt_acr_old_pool_drain`: unmap every global bucket and reset bytes, counts and cap. -/
def poolDrainF (s : S) : S :=
  { s with loc := fun i => if (s.loc i).isGlob then .unmapped else s.loc i,
           globCnt := fun _ => 0, bytes := 0, torn := 0, drained := true }

def Quiet (l : Loc) : Prop := l = .unmapped ∨ (∃ w b, l = .mag w b) ∨ (∃ b, l = .glob b)

/-- Pool transitions for effective cap `cap` and `W` workers. -/
inductive Step (cap W : Nat) : S → S → Prop where
  /-- `rt_acr_old_alloc` miss / bypass / non-bucket size: a fresh `mmap` owned by actor `a`. -/
  | mmapFresh (s : S) (a sz : Nat) : s.teardown = false → 0 < sz →
      Step cap W s { s with n := s.n + 1, loc := upd s.loc s.n (.actor a),
                            size := upd s.size s.n sz, split := upd s.split s.n false }
  /-- OOM: the `mmap` of a miss returns `MAP_FAILED` (`rt_gc_run` then retries a smaller to-space
      or raises `rt_gc_oom`); no pool word or region changes. -/
  | mmapFail (s : S) : s.teardown = false → Step cap W s s
  /-- `rt_acr_old_alloc` magazine hit: pop head, decrement the count word. -/
  | popMag (s : S) (w b a i : Nat) : s.teardown = false → s.loc i = .mag w b →
      Step cap W s { s with loc := upd s.loc i (.popped a),
                            magCnt := upd2 s.magCnt w b (s.magCnt w b - 1) }
  /-- `rt_acr_old_alloc` global hit under `acr_old_pool_lock`. -/
  | popGlob (s : S) (b a i : Nat) : s.teardown = false → s.loc i = .glob b →
      Step cap W s { s with loc := upd s.loc i (.popped a),
                            globCnt := upd s.globCnt b (s.globCnt b - 1) }
  /-- `xadd acr_old_pool_bytes, -sz` after a hit: the actor now owns the slab. -/
  | debitAlloc (s : S) (a i : Nat) : s.loc i = .popped a →
      Step cap W s { s with loc := upd s.loc i (.actor a), bytes := s.bytes - s.size i }
  /-- A `MREMAP_DONTUNMAP` / `MREMAP_FIXED` move set `TC+184` for this old generation. -/
  | markSplit (s : S) (a i : Nat) : s.loc i = .actor a →
      Step cap W s { s with split := upd s.split i true }
  /-- Release with `TC+184 != 0`: clear the flag and `munmap` directly. -/
  | releaseSplit (s : S) (a i : Nat) : s.loc i = .actor a → s.split i = true →
      Step cap W s { s with loc := upd s.loc i .unmapped }
  /-- `rt_acr_old_free` of a non-bucket size, or with pooling disabled (`cap = 0`): `munmap`. -/
  | freeBypass (s : S) (a i : Nat) : s.loc i = .actor a → s.split i = false →
      (bucket (s.size i) = none ∨ cap = 0) →
      Step cap W s { s with loc := upd s.loc i .unmapped }
  /-- `rt_acr_old_pool_reserve` succeeds (`cur + sz <= cap`). -/
  | freeReserve (s : S) (a i b : Nat) : s.loc i = .actor a → s.split i = false →
      bucket (s.size i) = some b → 0 < cap → s.bytes + s.size i ≤ cap →
      Step cap W s { s with loc := upd s.loc i (.reserved a), bytes := s.bytes + s.size i }
  /-- Reserve fails (pool full): `munmap`, nothing reserved. -/
  | freeReserveFail (s : S) (a i b : Nat) : s.loc i = .actor a → s.split i = false →
      bucket (s.size i) = some b → 0 < cap → cap < s.bytes + s.size i →
      Step cap W s { s with loc := upd s.loc i .unmapped }
  /-- Push onto the calling worker's magazine when `count < 8 >> b`. -/
  | pushMag (s : S) (a i w b : Nat) : s.loc i = .reserved a → w < W →
      bucket (s.size i) = some b → s.magCnt w b < wcap b →
      Step cap W s { s with loc := upd s.loc i (.mag w b),
                            magCnt := upd2 s.magCnt w b (s.magCnt w b + 1) }
  /-- Push onto global bucket `b` under the lock (no worker or magazine full). -/
  | pushGlob (s : S) (a i b : Nat) : s.loc i = .reserved a → bucket (s.size i) = some b →
      Step cap W s { s with loc := upd s.loc i (.glob b),
                            globCnt := upd s.globCnt b (s.globCnt b + 1) }
  /-- Idle trim of the worker's own magazine: pop, count - 1, debit, `munmap` (over-approximation:
      the source trims magazines only under a low cap, gated by idleness). -/
  | trimMag (s : S) (w b i : Nat) : s.teardown = false → s.loc i = .mag w b →
      Step cap W s { s with loc := upd s.loc i .unmapped,
                            magCnt := upd2 s.magCnt w b (s.magCnt w b - 1),
                            bytes := s.bytes - s.size i }
  /-- Idle trim of a global bucket: unlink under the lock, count - 1 (over-approximation: the
      source trims at most 4 slabs per bucket per pass and only above its warm floor). -/
  | trimGlobPop (s : S) (b i : Nat) : s.teardown = false → s.loc i = .glob b →
      Step cap W s { s with loc := upd s.loc i .trimming,
                            globCnt := upd s.globCnt b (s.globCnt b - 1) }
  /-- Trim batch debit (`xadd -n*sz`) and `munmap`. -/
  | trimDebit (s : S) (i : Nat) : s.loc i = .trimming →
      Step cap W s { s with loc := upd s.loc i .unmapped, bytes := s.bytes - s.size i }
  /-- `--acr --lib` release starts once workers are joined and every actor is reaped. -/
  | beginTeardown (s : S) : s.teardown = false → (∀ i, Quiet (s.loc i)) →
      Step cap W s { s with teardown := true }
  | drainMags (s : S) (w : Nat) : s.teardown = true → s.drained = false →
      Step cap W s (drainMagsF s w)
  | poolDrain (s : S) : s.teardown = true → s.drained = false →
      Step cap W s (poolDrainF s)

def init : S :=
  { n := 0, loc := fun _ => .unmapped, size := fun _ => 0, split := fun _ => false, bytes := 0,
    magCnt := fun _ _ => 0, globCnt := fun _ => 0, torn := 0, teardown := false, drained := false }

inductive Reachable (cap W : Nat) : S → Prop where
  | init : Reachable cap W init
  | step {s t : S} : Reachable cap W s → Step cap W s t → Reachable cap W t

structure Inv (cap W : Nat) (s : S) : Prop where
  fresh : ∀ i, s.n ≤ i → s.loc i = .unmapped
  sizePos : ∀ i, i < s.n → 0 < s.size i
  acct : s.drained = false → s.bytes = pooledBytes s + s.torn
  capB : s.bytes ≤ cap
  noSplit : ∀ i, (s.loc i).counted = true → s.split i = false
  pooledBucket : ∀ i, (s.loc i).counted = true → (bucket (s.size i)).isSome = true
  magOk : ∀ i w b, s.loc i = .mag w b → bucket (s.size i) = some b ∧ w < W
  globOk : ∀ i b, s.loc i = .glob b → bucket (s.size i) = some b
  magCntEq : ∀ w b, s.magCnt w b = magCount s w b
  globCntEq : ∀ b, s.globCnt b = globCount s b
  magCntLe : ∀ w b, s.magCnt w b ≤ wcap b
  capZero : cap = 0 → ∀ i, (s.loc i).counted = false
  quiet : s.teardown = true → ∀ i, Quiet (s.loc i)
  tornZero : s.teardown = false → s.torn = 0
  drainedTd : s.drained = true → s.teardown = true
  drainedZero : s.drained = true → s.bytes = 0 ∧ ∀ i b, s.loc i ≠ .glob b

theorem init_inv (cap W : Nat) : Inv cap W init := by
  refine ⟨?_, ?_, ?_, Nat.zero_le _, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩ <;>
    intros <;> simp_all [init, pooledBytes, magCount, globCount, sumTo, Loc.counted]

theorem Inv.lt_of_live {cap W : Nat} {s : S} (hi : Inv cap W s) {i : Nat}
    (h : s.loc i ≠ .unmapped) : i < s.n := by
  cases Nat.lt_or_ge i s.n with
  | inl h' => exact h'
  | inr h' => exact absurd (hi.fresh i h') h

/-- A non-quiescent location (actor or in-flight) only exists while the pool is running. -/
theorem Inv.running {cap W : Nat} {s : S} (hi : Inv cap W s) {i : Nat}
    (h : ¬ Quiet (s.loc i)) : s.teardown = false ∧ s.drained = false ∧ s.torn = 0 := by
  have htd : s.teardown = false := by
    cases htd : s.teardown with
    | false => rfl
    | true => exact absurd (hi.quiet htd i) h
  refine ⟨htd, ?_, hi.tornZero htd⟩
  cases hd : s.drained with
  | false => rfl
  | true => have := hi.drainedTd hd; rw [htd] at this; cases this

theorem not_quiet_actor (a : Nat) : ¬ Quiet (.actor a) := by
  intro h; rcases h with h | ⟨_, _, h⟩ | ⟨_, h⟩ <;> cases h
theorem not_quiet_reserved (a : Nat) : ¬ Quiet (.reserved a) := by
  intro h; rcases h with h | ⟨_, _, h⟩ | ⟨_, h⟩ <;> cases h
theorem not_quiet_popped (a : Nat) : ¬ Quiet (.popped a) := by
  intro h; rcases h with h | ⟨_, _, h⟩ | ⟨_, h⟩ <;> cases h
theorem not_quiet_trimming : ¬ Quiet .trimming := by
  intro h; rcases h with h | ⟨_, _, h⟩ | ⟨_, h⟩ <;> cases h

/-- Generic single-region move in the running phase: if the byte counter and both count
    tables change exactly by the moved region's contribution and the destination is legal,
    the invariant is preserved. -/
theorem move_inv {cap W : Nat} {s : S} (hi : Inv cap W s) (i : Nat) (v : Loc) (nb : Nat)
    (nm : Nat → Nat → Nat) (ng : Nat → Nat)
    (hn : i < s.n) (htd : s.teardown = false)
    (hb : nb + cw s.size (s.loc i) i = s.bytes + cw s.size v i) (hcap : nb ≤ cap)
    (hv1 : v.counted = true → s.split i = false ∧ (bucket (s.size i)).isSome = true)
    (hv2 : ∀ w b, v = .mag w b → bucket (s.size i) = some b ∧ w < W)
    (hv3 : ∀ b, v = .glob b → bucket (s.size i) = some b)
    (hm : ∀ w b, nm w b + (if s.loc i = .mag w b then 1 else 0) =
      s.magCnt w b + (if v = .mag w b then 1 else 0))
    (hmle : ∀ w b, nm w b ≤ wcap b)
    (hg : ∀ b, ng b + (if s.loc i = .glob b then 1 else 0) =
      s.globCnt b + (if v = .glob b then 1 else 0))
    (hcz : cap = 0 → v.counted = false) :
    Inv cap W { s with loc := upd s.loc i v, bytes := nb, magCnt := nm, globCnt := ng } := by
  have hdr : s.drained = false := by
    cases hd : s.drained with
    | false => rfl
    | true => have := hi.drainedTd hd; rw [htd] at this; cases this
  have htorn := hi.tornZero htd
  refine ⟨?_, hi.sizePos, ?_, hcap, ?_, ?_, ?_, ?_, ?_, ?_, hmle, ?_, ?_, hi.tornZero, ?_, ?_⟩
  · intro j (hj : s.n ≤ j)
    simp only
    rw [upd_other _ _ _ _ (by omega)]
    exact hi.fresh j hj
  · intro _
    have hp := hi.acct hdr
    unfold pooledBytes at hp
    have hu : sumTo (fun j => cw s.size (upd s.loc i v j) j) s.n + cw s.size (s.loc i) i =
        sumTo (fun j => cw s.size (s.loc j) j) s.n + cw s.size (upd s.loc i v i) i :=
      sumTo_upd (f := fun j => cw s.size (s.loc j) j)
        (g := fun j => cw s.size (upd s.loc i v j) j) hn (fun j hj => by simp [upd, hj])
    have hv : cw s.size (upd s.loc i v i) i = cw s.size v i := by rw [upd_same]
    show nb = sumTo (fun j => cw s.size (upd s.loc i v j) j) s.n + s.torn
    omega
  · intro j hj
    simp only at hj ⊢
    by_cases hji : j = i
    · subst hji; rw [upd_same] at hj; exact (hv1 hj).1
    · rw [upd_other _ _ _ _ hji] at hj; exact hi.noSplit j hj
  · intro j hj
    simp only at hj ⊢
    by_cases hji : j = i
    · subst hji; rw [upd_same] at hj; exact (hv1 hj).2
    · rw [upd_other _ _ _ _ hji] at hj; exact hi.pooledBucket j hj
  · intro j w b hj
    simp only at hj ⊢
    by_cases hji : j = i
    · subst hji; rw [upd_same] at hj; exact hv2 w b hj
    · rw [upd_other _ _ _ _ hji] at hj; exact hi.magOk j w b hj
  · intro j b hj
    simp only at hj ⊢
    by_cases hji : j = i
    · subst hji; rw [upd_same] at hj; exact hv3 b hj
    · rw [upd_other _ _ _ _ hji] at hj; exact hi.globOk j b hj
  · intro w b
    have h1 := hi.magCntEq w b
    have := sumTo_upd (f := fun j => if s.loc j = .mag w b then 1 else 0)
      (g := fun j => if upd s.loc i v j = .mag w b then 1 else 0) hn (fun j hj => by simp [upd, hj])
    simp only [upd_same] at this
    have := hm w b
    simp only [magCount] at h1 ⊢
    omega
  · intro b
    have h1 := hi.globCntEq b
    have := sumTo_upd (f := fun j => if s.loc j = .glob b then 1 else 0)
      (g := fun j => if upd s.loc i v j = .glob b then 1 else 0) hn (fun j hj => by simp [upd, hj])
    simp only [upd_same] at this
    have := hg b
    simp only [globCount] at h1 ⊢
    omega
  · intro h0 j
    simp only
    by_cases hji : j = i
    · subst hji; rw [upd_same]; exact hcz h0
    · rw [upd_other _ _ _ _ hji]; exact hi.capZero h0 j
  · intro h; simp only at h; rw [htd] at h; cases h
  · intro h; simp only at h; rw [hdr] at h; cases h
  · intro h; simp only at h; rw [hdr] at h; cases h

theorem magCount_pos {s : S} {i w b : Nat} (hn : i < s.n) (h : s.loc i = .mag w b) :
    1 ≤ magCount s w b := by
  have := sumTo_le_of_lt (f := fun j => if s.loc j = .mag w b then 1 else 0) hn
  simp only [h] at this
  exact this

theorem globCount_pos {s : S} {i b : Nat} (hn : i < s.n) (h : s.loc i = .glob b) :
    1 ≤ globCount s b := by
  have := sumTo_le_of_lt (f := fun j => if s.loc j = .glob b then 1 else 0) hn
  simp only [h] at this
  exact this

theorem counted_size_le_bytes {cap W : Nat} {s : S} (hi : Inv cap W s) (hd : s.drained = false)
    {i : Nat} (hn : i < s.n) (hc : (s.loc i).counted = true) : s.size i ≤ s.bytes := by
  have h1 : cw s.size (s.loc i) i ≤ sumTo (fun j => cw s.size (s.loc j) j) s.n :=
    sumTo_le_of_lt (f := fun j => cw s.size (s.loc j) j) hn
  have h2 := hi.acct hd
  have h3 : cw s.size (s.loc i) i = s.size i := by simp [cw, hc]
  unfold pooledBytes at h2
  omega

theorem step_inv {cap W : Nat} {s t : S} (hi : Inv cap W s) (hs : Step cap W s t) :
    Inv cap W t := by
  cases hs with
  | mmapFail _ => exact hi
  | mmapFresh a sz htd hsz =>
    have hdr : s.drained = false := by
      cases hd : s.drained with
      | false => rfl
      | true => have := hi.drainedTd hd; rw [htd] at this; cases this
    have hfr := hi.fresh s.n (Nat.le_refl _)
    have hpt : ∀ j, j < s.n → upd s.loc s.n (Loc.actor a) j = s.loc j :=
      fun j hj => upd_other _ _ _ _ (by omega)
    have hst : ∀ j, j < s.n → upd s.size s.n sz j = s.size j :=
      fun j hj => upd_other _ _ _ _ (by omega)
    refine ⟨?_, ?_, ?_, hi.capB, ?_, ?_, ?_, ?_, ?_, ?_, hi.magCntLe, ?_, ?_, hi.tornZero, ?_, ?_⟩
    · intro j hj
      simp only at hj ⊢
      rw [upd_other _ _ _ _ (by omega)]
      exact hi.fresh j (by omega)
    · intro j hj
      simp only at hj ⊢
      by_cases hjn : j = s.n
      · subst hjn; rw [upd_same]; exact hsz
      · rw [upd_other _ _ _ _ hjn]; exact hi.sizePos j (by omega)
    · intro _
      have h1 := hi.acct hdr
      have e : sumTo (fun j => cw (upd s.size s.n sz) (upd s.loc s.n (Loc.actor a) j) j) s.n =
          sumTo (fun j => cw s.size (s.loc j) j) s.n :=
        sumTo_congr (fun j hj => by simp only [cw]; rw [hpt j hj, hst j hj])
      have e2 : cw (upd s.size s.n sz) (upd s.loc s.n (Loc.actor a) s.n) s.n = 0 := by
        simp [cw, upd_same, Loc.counted]
      simp only [pooledBytes] at h1
      show s.bytes = sumTo (fun j => cw (upd s.size s.n sz) (upd s.loc s.n (Loc.actor a) j) j) (s.n + 1) + s.torn
      simp only [sumTo, e, e2]
      omega
    · intro j hj
      simp only at hj ⊢
      by_cases hjn : j = s.n
      · subst hjn; rw [upd_same] at hj; cases hj
      · rw [upd_other _ _ _ _ hjn] at hj ⊢; exact hi.noSplit j hj
    · intro j hj
      simp only at hj ⊢
      by_cases hjn : j = s.n
      · subst hjn; rw [upd_same] at hj; cases hj
      · rw [upd_other _ _ _ _ hjn] at hj ⊢; exact hi.pooledBucket j hj
    · intro j w b hj
      simp only at hj ⊢
      by_cases hjn : j = s.n
      · subst hjn; rw [upd_same] at hj; cases hj
      · rw [upd_other _ _ _ _ hjn] at hj ⊢; exact hi.magOk j w b hj
    · intro j b hj
      simp only at hj ⊢
      by_cases hjn : j = s.n
      · subst hjn; rw [upd_same] at hj; cases hj
      · rw [upd_other _ _ _ _ hjn] at hj ⊢; exact hi.globOk j b hj
    · intro w b
      have e : sumTo (fun j => if upd s.loc s.n (Loc.actor a) j = Loc.mag w b then 1 else 0) s.n =
          magCount s w b := sumTo_congr (fun j hj => by rw [hpt j hj])
      show s.magCnt w b = sumTo (fun j => if upd s.loc s.n (Loc.actor a) j = Loc.mag w b then 1 else 0) (s.n + 1)
      simp only [sumTo, e, upd_same]
      simp [hi.magCntEq w b]
    · intro b
      have e : sumTo (fun j => if upd s.loc s.n (Loc.actor a) j = Loc.glob b then 1 else 0) s.n =
          globCount s b := sumTo_congr (fun j hj => by rw [hpt j hj])
      show s.globCnt b = sumTo (fun j => if upd s.loc s.n (Loc.actor a) j = Loc.glob b then 1 else 0) (s.n + 1)
      simp only [sumTo, e, upd_same]
      simp [hi.globCntEq b]
    · intro h0 j
      simp only
      by_cases hjn : j = s.n
      · subst hjn; rw [upd_same]; rfl
      · rw [upd_other _ _ _ _ hjn]; exact hi.capZero h0 j
    · intro h; simp only at h; rw [htd] at h; cases h
    · intro h; simp only at h; rw [hdr] at h; cases h
    · intro h; simp only at h; rw [hdr] at h; cases h
  | popMag w b a i htd hl =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    have hpos := magCount_pos hn hl
    have hc := hi.magCntEq w b
    have hns := hi.noSplit i (by simp [hl, Loc.counted])
    have hbk := hi.pooledBucket i (by simp [hl, Loc.counted])
    exact move_inv hi i (.popped a) s.bytes _ s.globCnt hn htd (by simp [cw, hl, Loc.counted])
      hi.capB (fun _ => ⟨hns, hbk⟩) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by
        intro w' b'
        by_cases hwb : w' = w ∧ b' = b
        · obtain ⟨rfl, rfl⟩ := hwb
          simp [upd2, hl]; omega
        · have : ¬ (w = w' ∧ b = b') := fun h => hwb ⟨h.1.symm, h.2.symm⟩
          simp [upd2, hl, hwb, this])
      (by
        intro w' b'
        simp only [upd2]
        split
        · rename_i h; rw [h.2]; have := hi.magCntLe w b; omega
        · exact hi.magCntLe w' b')
      (by intro b'; simp [hl])
      (fun h0 => absurd (hi.capZero h0 i) (by rw [hl]; simp [Loc.counted]))
  | popGlob b a i htd hl =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    have hpos := globCount_pos hn hl
    have hc := hi.globCntEq b
    have hns := hi.noSplit i (by simp [hl, Loc.counted])
    have hbk := hi.pooledBucket i (by simp [hl, Loc.counted])
    exact move_inv hi i (.popped a) s.bytes s.magCnt _ hn htd (by simp [cw, hl, Loc.counted])
      hi.capB (fun _ => ⟨hns, hbk⟩) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl])
      hi.magCntLe
      (by
        intro b'
        by_cases hb : b' = b
        · subst hb; simp [upd, hl]; omega
        · have : ¬ b = b' := fun h => hb h.symm
          simp [upd, hl, hb, this])
      (fun h0 => absurd (hi.capZero h0 i) (by rw [hl]; simp [Loc.counted]))
  | debitAlloc a i hl =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, hdr, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_popped a)
    have hle := counted_size_le_bytes hi hdr hn (by simp [hl, Loc.counted])
    exact move_inv hi i (.actor a) (s.bytes - s.size i) s.magCnt s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]; omega) (by have := hi.capB; omega)
      (fun h => by cases h) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl]) hi.magCntLe (by intro b'; simp [hl]) (fun _ => rfl)
  | markSplit a i hl =>
    obtain ⟨htd, hdr, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_actor a)
    refine ⟨hi.fresh, hi.sizePos, hi.acct, hi.capB, ?_, hi.pooledBucket, hi.magOk, hi.globOk,
      hi.magCntEq, hi.globCntEq, hi.magCntLe, hi.capZero, hi.quiet, hi.tornZero, hi.drainedTd,
      hi.drainedZero⟩
    intro j hj
    simp only at hj ⊢
    by_cases hji : j = i
    · subst hji; rw [hl] at hj; cases hj
    · rw [upd_other _ _ _ _ hji]; exact hi.noSplit j hj
  | releaseSplit a i hl _ =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, _, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_actor a)
    exact move_inv hi i .unmapped s.bytes s.magCnt s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]) hi.capB
      (fun h => by cases h) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl]) hi.magCntLe (by intro b'; simp [hl]) (fun _ => rfl)
  | freeBypass a i hl _ _ =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, _, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_actor a)
    exact move_inv hi i .unmapped s.bytes s.magCnt s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]) hi.capB
      (fun h => by cases h) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl]) hi.magCntLe (by intro b'; simp [hl]) (fun _ => rfl)
  | freeReserve a i b hl hsp hbk hcap hfit =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, _, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_actor a)
    exact move_inv hi i (.reserved a) (s.bytes + s.size i) s.magCnt s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]) hfit
      (fun _ => ⟨hsp, by rw [hbk]; rfl⟩) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl]) hi.magCntLe (by intro b'; simp [hl]) (fun h0 => by omega)
  | freeReserveFail a i b hl _ _ _ _ =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, _, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_actor a)
    exact move_inv hi i .unmapped s.bytes s.magCnt s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]) hi.capB
      (fun h => by cases h) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl]) hi.magCntLe (by intro b'; simp [hl]) (fun _ => rfl)
  | pushMag a i w b hl hw hbk hlt =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, _, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_reserved a)
    have hns := hi.noSplit i (by simp [hl, Loc.counted])
    exact move_inv hi i (.mag w b) s.bytes _ s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]) hi.capB
      (fun _ => ⟨hns, by rw [hbk]; rfl⟩)
      (fun w' b' h => by cases h; exact ⟨hbk, hw⟩) (fun _ h => by cases h)
      (by
        intro w' b'
        by_cases hwb : w' = w ∧ b' = b
        · obtain ⟨rfl, rfl⟩ := hwb
          simp [upd2, hl]
        · have : ¬ (w = w' ∧ b = b') := fun h => hwb ⟨h.1.symm, h.2.symm⟩
          simp [upd2, hl, hwb, this])
      (by
        intro w' b'
        simp only [upd2]
        split
        · rename_i h; obtain ⟨rfl, rfl⟩ := h; omega
        · exact hi.magCntLe w' b')
      (by intro b'; simp [hl])
      (fun h0 => absurd (hi.capZero h0 i) (by rw [hl]; simp [Loc.counted]))
  | pushGlob a i b hl hbk =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, _, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_reserved a)
    have hns := hi.noSplit i (by simp [hl, Loc.counted])
    exact move_inv hi i (.glob b) s.bytes s.magCnt _ hn htd
      (by simp [cw, hl, Loc.counted]) hi.capB
      (fun _ => ⟨hns, by rw [hbk]; rfl⟩) (fun _ _ h => by cases h)
      (fun b' h => by cases h; exact hbk)
      (by intro w' b'; simp [hl]) hi.magCntLe
      (by
        intro b'
        by_cases hb : b' = b
        · subst hb; simp [upd, hl]
        · have : ¬ b = b' := fun h => hb h.symm
          simp [upd, hl, hb, this])
      (fun h0 => absurd (hi.capZero h0 i) (by rw [hl]; simp [Loc.counted]))
  | trimMag w b i htd hl =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    have hpos := magCount_pos hn hl
    have hc := hi.magCntEq w b
    have hdr : s.drained = false := by
      cases hd : s.drained with
      | false => rfl
      | true => have := hi.drainedTd hd; rw [htd] at this; cases this
    have hle := counted_size_le_bytes hi hdr hn (by simp [hl, Loc.counted])
    exact move_inv hi i .unmapped (s.bytes - s.size i) _ s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]; omega) (by have := hi.capB; omega)
      (fun h => by cases h) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by
        intro w' b'
        by_cases hwb : w' = w ∧ b' = b
        · obtain ⟨rfl, rfl⟩ := hwb
          simp [upd2, hl]; omega
        · have : ¬ (w = w' ∧ b = b') := fun h => hwb ⟨h.1.symm, h.2.symm⟩
          simp [upd2, hl, hwb, this])
      (by
        intro w' b'
        simp only [upd2]
        split
        · rename_i h; rw [h.2]; have := hi.magCntLe w b; omega
        · exact hi.magCntLe w' b')
      (by intro b'; simp [hl]) (fun _ => rfl)
  | trimGlobPop b i htd hl =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    have hpos := globCount_pos hn hl
    have hc := hi.globCntEq b
    have hns := hi.noSplit i (by simp [hl, Loc.counted])
    have hbk := hi.pooledBucket i (by simp [hl, Loc.counted])
    exact move_inv hi i .trimming s.bytes s.magCnt _ hn htd (by simp [cw, hl, Loc.counted])
      hi.capB (fun _ => ⟨hns, hbk⟩) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl])
      hi.magCntLe
      (by
        intro b'
        by_cases hb : b' = b
        · subst hb; simp [upd, hl]; omega
        · have : ¬ b = b' := fun h => hb h.symm
          simp [upd, hl, hb, this])
      (fun h0 => absurd (hi.capZero h0 i) (by rw [hl]; simp [Loc.counted]))
  | trimDebit i hl =>
    have hn := hi.lt_of_live (i := i) (by simp [hl])
    obtain ⟨htd, hdr, _⟩ := hi.running (i := i) (by rw [hl]; exact not_quiet_trimming)
    have hle := counted_size_le_bytes hi hdr hn (by simp [hl, Loc.counted])
    exact move_inv hi i .unmapped (s.bytes - s.size i) s.magCnt s.globCnt hn htd
      (by simp [cw, hl, Loc.counted]; omega) (by have := hi.capB; omega)
      (fun h => by cases h) (fun _ _ h => by cases h) (fun _ h => by cases h)
      (by intro w' b'; simp [hl]) hi.magCntLe (by intro b'; simp [hl]) (fun _ => rfl)
  | beginTeardown htd hq =>
    refine ⟨hi.fresh, hi.sizePos, hi.acct, hi.capB, hi.noSplit, hi.pooledBucket, hi.magOk,
      hi.globOk, hi.magCntEq, hi.globCntEq, hi.magCntLe, hi.capZero, fun _ => hq, ?_, ?_, ?_⟩
    · intro h; cases h
    · intro h; exact rfl
    · intro h
      have := hi.drainedTd h; rw [htd] at this; cases this
  | drainMags w htd hdr =>
    have hp : ∀ j, j < s.n →
        cw s.size (s.loc j) j = cw s.size (if (s.loc j).isMagOf w then Loc.unmapped else s.loc j) j +
          (if (s.loc j).isMagOf w then s.size j else 0) := by
      intro j _
      unfold cw
      cases h : s.loc j with
      | mag w' b => by_cases hw : w' = w <;> simp [hw, Loc.isMagOf, Loc.counted]
      | _ => simp [Loc.isMagOf, Loc.counted]
    refine ⟨?_, hi.sizePos, ?_, hi.capB, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · intro j hj
      simp only [drainMagsF]
      rw [hi.fresh j hj]; rfl
    · intro _
      have h1 := hi.acct hdr
      have hs : sumTo (fun j => cw s.size (s.loc j) j) s.n =
          sumTo (fun j => cw s.size (if (s.loc j).isMagOf w then Loc.unmapped else s.loc j) j) s.n +
            magBytesW s w := sumTo_split hp
      show s.bytes = sumTo (fun j => cw s.size (if (s.loc j).isMagOf w then Loc.unmapped else s.loc j) j) s.n +
        (s.torn + magBytesW s w)
      unfold pooledBytes at h1
      omega
    · intro j hj
      simp only [drainMagsF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.noSplit j hj
    · intro j hj
      simp only [drainMagsF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.pooledBucket j hj
    · intro j w' b hj
      simp only [drainMagsF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.magOk j w' b hj
    · intro j b hj
      simp only [drainMagsF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.globOk j b hj
    · intro w' b
      simp only [drainMagsF, magCount]
      split
      · rename_i hw
        subst hw
        symm
        apply sumTo_eq_zero
        intro j _
        by_cases hm : (s.loc j).isMagOf w' = true
        · simp [hm]
        · have hne : s.loc j ≠ .mag w' b := by intro h; rw [h] at hm; simp [Loc.isMagOf] at hm
          simp [hm, hne]
      · rename_i hw
        rw [hi.magCntEq w' b]
        apply sumTo_congr
        intro j _
        by_cases hm : (s.loc j).isMagOf w = true
        · have hne : s.loc j ≠ .mag w' b := by
            intro h; rw [h] at hm; simp [Loc.isMagOf] at hm; exact hw hm
          simp [hm, hne]
        · simp [hm]
    · intro b
      simp only [drainMagsF, globCount]
      rw [hi.globCntEq b]
      apply sumTo_congr
      intro j _
      by_cases hm : (s.loc j).isMagOf w = true
      · have hne : s.loc j ≠ .glob b := by intro h; rw [h] at hm; simp [Loc.isMagOf] at hm
        simp [hm, hne]
      · simp [hm]
    · intro w' b
      simp only [drainMagsF]
      split
      · exact Nat.zero_le _
      · exact hi.magCntLe w' b
    · intro h0 j
      simp only [drainMagsF]
      split
      · rfl
      · exact hi.capZero h0 j
    · intro _ j
      simp only [drainMagsF]
      split
      · exact Or.inl rfl
      · exact hi.quiet htd j
    · intro h; simp only [drainMagsF] at h; rw [htd] at h; cases h
    · intro h; simp only [drainMagsF] at h ⊢; exact hi.drainedTd h
    · intro h; simp only [drainMagsF] at h; rw [hdr] at h; cases h
  | poolDrain htd hdr =>
    refine ⟨?_, hi.sizePos, ?_, Nat.zero_le _, ?_, ?_, ?_, ?_, ?_, ?_, hi.magCntLe, ?_, ?_, ?_, ?_, ?_⟩
    · intro j hj
      simp only [poolDrainF]
      rw [hi.fresh j hj]; rfl
    · intro h; simp [poolDrainF] at h
    · intro j hj
      simp only [poolDrainF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.noSplit j hj
    · intro j hj
      simp only [poolDrainF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.pooledBucket j hj
    · intro j w b hj
      simp only [poolDrainF] at hj ⊢
      split at hj
      · cases hj
      · exact hi.magOk j w b hj
    · intro j b hj
      simp only [poolDrainF] at hj
      split at hj
      · cases hj
      · rename_i h; rw [hj] at h; simp [Loc.isGlob] at h
    · intro w b
      simp only [poolDrainF, magCount]
      rw [hi.magCntEq w b]
      apply sumTo_congr
      intro j _
      by_cases hg : (s.loc j).isGlob = true
      · have hne : s.loc j ≠ .mag w b := by intro h; rw [h] at hg; simp [Loc.isGlob] at hg
        simp [hg, hne]
      · simp [hg]
    · intro b
      simp only [poolDrainF, globCount]
      symm
      apply sumTo_eq_zero
      intro j _
      by_cases hm : (s.loc j).isGlob = true
      · simp [hm]
      · have hne : s.loc j ≠ .glob b := by intro h; rw [h] at hm; simp [Loc.isGlob] at hm
        simp [hm, hne]
    · intro h0 j
      simp only [poolDrainF]
      split
      · rfl
      · exact hi.capZero h0 j
    · intro _ j
      simp only [poolDrainF]
      split
      · exact Or.inl rfl
      · exact hi.quiet htd j
    · intro h; simp only [poolDrainF] at h; rw [htd] at h; cases h
    · intro _; exact htd
    · intro _
      refine ⟨rfl, ?_⟩
      intro j b hj
      simp only [poolDrainF] at hj
      split at hj
      · cases hj
      · rename_i h; rw [hj] at h; simp [Loc.isGlob] at h

theorem reachable_inv {cap W : Nat} {s : S} (h : Reachable cap W s) : Inv cap W s := by
  induction h with
  | init => exact init_inv cap W
  | step _ hs ih => exact step_inv ih hs

/-! Accounting, capacity and ownership corollaries. -/

/-- While the pool runs, `acr_old_pool_bytes` equals the exact bytes of every pooled and
    in-flight slab. -/
theorem pooled_bytes_exact {cap W : Nat} {s : S} (h : Reachable cap W s)
    (htd : s.teardown = false) : s.bytes = pooledBytes s := by
  have hi := reachable_inv h
  have hdr : s.drained = false := by
    cases hd : s.drained with
    | false => rfl
    | true => have := hi.drainedTd hd; rw [htd] at this; cases this
  have := hi.acct hdr
  rw [hi.tornZero htd] at this
  omega

/-- The byte cap is never exceeded, in any phase. -/
theorem bytes_le_cap {cap W : Nat} {s : S} (h : Reachable cap W s) : s.bytes ≤ cap :=
  (reachable_inv h).capB

/-- Pooled bytes split exactly into magazine, global-bucket and in-flight bytes. -/
theorem bytes_decomposition (s : S) :
    pooledBytes s = magBytes s + globBytes s + inflightBytes s := by
  unfold pooledBytes magBytes globBytes inflightBytes
  rw [← sumTo_split (g := fun i => if (s.loc i).isMag then s.size i else 0)
      (h := fun i => if (s.loc i).isGlob then s.size i else 0)
      (f := fun i => (if (s.loc i).isMag then s.size i else 0) + (if (s.loc i).isGlob then s.size i else 0))
      (fun _ _ => rfl)]
  apply sumTo_split
  intro i _
  cases s.loc i <;> simp [cw, Loc.counted, Loc.isMag, Loc.isGlob, Loc.inflight]

/-- `pooled_bytes == sum(mag_bytes) + sum(global_bucket_bytes) <= cap` whenever no
    reserve/pop/trim is in flight. -/
theorem quiescent_bytes_exact {cap W : Nat} {s : S} (h : Reachable cap W s)
    (htd : s.teardown = false) (hq : ∀ i, (s.loc i).inflight = false) :
    s.bytes = magBytes s + globBytes s ∧ magBytes s + globBytes s ≤ cap := by
  have h1 := pooled_bytes_exact h htd
  have h2 := bytes_decomposition s
  have h3 : inflightBytes s = 0 := sumTo_eq_zero (fun i _ => by simp [hq i])
  have h4 := bytes_le_cap h
  omega

/-- `ALIEN_ACR_OLD_POOL_CAP=0`: nothing is ever pooled and the counter stays `0`. -/
theorem cap_zero_bypass {W : Nat} {s : S} (h : Reachable 0 W s) :
    s.bytes = 0 ∧ ∀ i, (s.loc i).counted = false := by
  have hi := reachable_inv h
  exact ⟨by have := hi.capB; omega, hi.capZero rfl⟩

/-- A VMA-split slab is never in any magazine, bucket or in-flight pool state. -/
theorem split_never_pooled {cap W : Nat} {s : S} (h : Reachable cap W s) (i : Nat)
    (hs : s.split i = true) : (s.loc i).counted = false := by
  cases hc : (s.loc i).counted with
  | false => rfl
  | true => have := (reachable_inv h).noSplit i hc; rw [hs] at this; cases this

/-- Every pooled slab is an exact bucket size between 64 KiB and 2 MiB. -/
theorem pooled_bucket_sized {cap W : Nat} {s : S} (h : Reachable cap W s) (i : Nat)
    (hc : (s.loc i).counted = true) : 65536 ≤ s.size i ∧ s.size i ≤ 2097152 := by
  have := (reachable_inv h).pooledBucket i hc
  cases hb : bucket (s.size i) with
  | none => rw [hb] at this; cases this
  | some b => exact ⟨(bucket_range hb).2.1, (bucket_range hb).2.2⟩

theorem mag_count_exact {cap W : Nat} {s : S} (h : Reachable cap W s) (w b : Nat) :
    s.magCnt w b = magCount s w b ∧ magCount s w b ≤ wcap b := by
  have hi := reachable_inv h
  exact ⟨hi.magCntEq w b, by rw [← hi.magCntEq w b]; exact hi.magCntLe w b⟩

theorem glob_count_exact {cap W : Nat} {s : S} (h : Reachable cap W s) (b : Nat) :
    s.globCnt b = globCount s b :=
  (reachable_inv h).globCntEq b

/-- Magazines exist only for real workers (`w < W`) and real buckets (`b < 6`). -/
theorem mag_slot_valid {cap W : Nat} {s : S} (h : Reachable cap W s) {i w b : Nat}
    (hl : s.loc i = .mag w b) : w < W ∧ b < 6 ∧ s.size i = bsize b := by
  have := (reachable_inv h).magOk i w b hl
  exact ⟨this.2, ((bucket_some_iff _ _).1 this.1).1, ((bucket_some_iff _ _).1 this.1).2⟩

/-- One worker's six magazines retain at most 5 MiB. -/
theorem worker_mag_bytes_le {cap W : Nat} {s : S} (h : Reachable cap W s) (w : Nat) :
    magBytesW s w ≤ 5242880 := by
  have hi := reachable_inv h
  let F : Nat → Nat → Nat := fun b i => if s.loc i = .mag w b then s.size i else 0
  have hpt : ∀ i, i < s.n →
      (if (s.loc i).isMagOf w then s.size i else 0) =
        F 0 i + F 1 i + F 2 i + F 3 i + F 4 i + F 5 i := by
    intro i _
    cases hl : s.loc i with
    | mag w' b =>
      by_cases hw : w' = w
      · subst hw
        have hb := (bucket_some_iff _ _).1 ((hi.magOk i w' b hl).1)
        have hb6 := hb.1
        simp only [F, hl, Loc.isMagOf, beq_self_eq_true, ite_true, Loc.mag.injEq, true_and]
        match b, hb6 with
        | 0, _ => simp
        | 1, _ => simp
        | 2, _ => simp
        | 3, _ => simp
        | 4, _ => simp
        | 5, _ => simp
      · simp [F, hl, Loc.isMagOf, hw]
    | _ => simp [F, hl, Loc.isMagOf]
  have hb : ∀ b, sumTo (F b) s.n = bsize b * s.magCnt w b := by
    intro b
    rw [hi.magCntEq w b]
    exact sumTo_ind_const (fun i => s.loc i = .mag w b) s.size (bsize b) s.n
      (fun i _ hp => ((bucket_some_iff _ _).1 (hi.magOk i w b hp).1).2)
  have e1 := sumTo_split (f := fun i => F 0 i + F 1 i + F 2 i + F 3 i + F 4 i + F 5 i)
    (g := fun i => F 0 i + F 1 i + F 2 i + F 3 i + F 4 i) (h := F 5) (n := s.n) (fun _ _ => rfl)
  have e2 := sumTo_split (f := fun i => F 0 i + F 1 i + F 2 i + F 3 i + F 4 i)
    (g := fun i => F 0 i + F 1 i + F 2 i + F 3 i) (h := F 4) (n := s.n) (fun _ _ => rfl)
  have e3 := sumTo_split (f := fun i => F 0 i + F 1 i + F 2 i + F 3 i)
    (g := fun i => F 0 i + F 1 i + F 2 i) (h := F 3) (n := s.n) (fun _ _ => rfl)
  have e4 := sumTo_split (f := fun i => F 0 i + F 1 i + F 2 i)
    (g := fun i => F 0 i + F 1 i) (h := F 2) (n := s.n) (fun _ _ => rfl)
  have e5 := sumTo_split (f := fun i => F 0 i + F 1 i) (g := F 0) (h := F 1) (n := s.n)
    (fun _ _ => rfl)
  have e0 : magBytesW s w = sumTo (fun i => F 0 i + F 1 i + F 2 i + F 3 i + F 4 i + F 5 i) s.n :=
    sumTo_congr hpt
  have c0 : s.magCnt w 0 ≤ 8 := (show wcap 0 = 8 by decide) ▸ hi.magCntLe w 0
  have c1 : s.magCnt w 1 ≤ 4 := (show wcap 1 = 4 by decide) ▸ hi.magCntLe w 1
  have c2 : s.magCnt w 2 ≤ 2 := (show wcap 2 = 2 by decide) ▸ hi.magCntLe w 2
  have c3 : s.magCnt w 3 ≤ 1 := (show wcap 3 = 1 by decide) ▸ hi.magCntLe w 3
  have c4 : s.magCnt w 4 ≤ 1 := (show wcap 4 = 1 by decide) ▸ hi.magCntLe w 4
  have c5 : s.magCnt w 5 ≤ 1 := (show wcap 5 = 1 by decide) ▸ hi.magCntLe w 5
  rw [hb 0] at e5
  rw [hb 1] at e5
  rw [hb 2] at e4
  rw [hb 3] at e3
  rw [hb 4] at e2
  rw [hb 5] at e1
  simp only [bsize] at e1 e2 e3 e4 e5
  omega

/-- Unmapped regions never come back: a new mapping is always a fresh region id. -/
theorem unmapped_never_reused {cap W : Nat} {s t : S}
    (hs : Step cap W s t) {i : Nat} (hn : i < s.n) (hu : s.loc i = .unmapped) :
    t.loc i = .unmapped := by
  have hne : ∀ {x : Loc}, s.loc i = x → x = .unmapped := fun hx => by rw [← hx, hu]
  cases hs with
  | mmapFail _ => exact hu
  | mmapFresh a sz _ _ => simp only; rw [upd_other _ _ _ _ (by omega)]; exact hu
  | popMag w b a j _ hl => simp only; by_cases hj : i = j
                           · subst hj; cases hne hl
                           · rw [upd_other _ _ _ _ hj]; exact hu
  | popGlob b a j _ hl => simp only; by_cases hj : i = j
                          · subst hj; cases hne hl
                          · rw [upd_other _ _ _ _ hj]; exact hu
  | debitAlloc a j hl => simp only; by_cases hj : i = j
                         · subst hj; cases hne hl
                         · rw [upd_other _ _ _ _ hj]; exact hu
  | markSplit a j _ => exact hu
  | releaseSplit a j _ _ => simp only; by_cases hj : i = j
                            · subst hj; rw [upd_same]
                            · rw [upd_other _ _ _ _ hj]; exact hu
  | freeBypass a j _ _ _ => simp only; by_cases hj : i = j
                            · subst hj; rw [upd_same]
                            · rw [upd_other _ _ _ _ hj]; exact hu
  | freeReserve a j b hl _ _ _ _ => simp only; by_cases hj : i = j
                                    · subst hj; cases hne hl
                                    · rw [upd_other _ _ _ _ hj]; exact hu
  | freeReserveFail a j b _ _ _ _ _ => simp only; by_cases hj : i = j
                                       · subst hj; rw [upd_same]
                                       · rw [upd_other _ _ _ _ hj]; exact hu
  | pushMag a j w b hl _ _ _ => simp only; by_cases hj : i = j
                                · subst hj; cases hne hl
                                · rw [upd_other _ _ _ _ hj]; exact hu
  | pushGlob a j b hl _ => simp only; by_cases hj : i = j
                           · subst hj; cases hne hl
                           · rw [upd_other _ _ _ _ hj]; exact hu
  | trimMag w b j _ _ => simp only; by_cases hj : i = j
                         · subst hj; rw [upd_same]
                         · rw [upd_other _ _ _ _ hj]; exact hu
  | trimGlobPop b j _ hl => simp only; by_cases hj : i = j
                            · subst hj; cases hne hl
                            · rw [upd_other _ _ _ _ hj]; exact hu
  | trimDebit j _ => simp only; by_cases hj : i = j
                     · subst hj; rw [upd_same]
                     · rw [upd_other _ _ _ _ hj]; exact hu
  | beginTeardown _ _ => exact hu
  | drainMags w _ _ => simp only [drainMagsF]; rw [hu]; rfl
  | poolDrain _ _ => simp only [poolDrainF]; rw [hu]; rfl

/-- A point-updated location that differs from the old one was the updated index. -/
theorem upd_src {α : Type} {f : Nat → α} {j i : Nat} {v x : α} (h : upd f j v i = x)
    (hne : f i ≠ x) : i = j ∧ v = x := by
  unfold upd at h
  split at h
  · exact ⟨by assumption, h⟩
  · exact absurd h hne

/-- Allocation sources: an actor gains a region only from its own popped pool slab (after the
    debit) or a fresh mapping, never from another actor, a magazine or a bucket directly. -/
theorem alloc_source {cap W : Nat} {s t : S} (hs : Step cap W s t) {i a : Nat}
    (ht : t.loc i = .actor a) (hne : s.loc i ≠ .actor a) :
    s.loc i = .popped a ∨ i = s.n := by
  cases hs with
  | mmapFail _ => exact absurd ht hne
  | mmapFresh a' sz _ _ =>
    simp only at ht
    by_cases hj : i = s.n
    · exact Or.inr hj
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | debitAlloc a' j hl =>
    simp only at ht
    by_cases hj : i = j
    · subst hj; rw [upd_same] at ht; cases ht; exact Or.inl hl
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | markSplit _ _ _ => exact absurd ht hne
  | beginTeardown _ _ => exact absurd ht hne
  | drainMags w _ _ =>
    simp only [drainMagsF] at ht; split at ht
    · cases ht
    · exact absurd ht hne
  | poolDrain _ _ =>
    simp only [poolDrainF] at ht; split at ht
    · cases ht
    · exact absurd ht hne
  | _ => exact absurd (upd_src (f := s.loc) ht hne).2 (by intro h; cases h)

/-- A popped slab came out of a magazine or a global bucket (never from an actor). -/
theorem popped_source {cap W : Nat} {s t : S} (hs : Step cap W s t) {i a : Nat}
    (ht : t.loc i = .popped a) (hne : s.loc i ≠ .popped a) :
    (∃ w b, s.loc i = .mag w b) ∨ (∃ b, s.loc i = .glob b) := by
  cases hs with
  | mmapFail _ => exact absurd ht hne
  | mmapFresh a' sz _ _ =>
    simp only at ht
    by_cases hj : i = s.n
    · subst hj; rw [upd_same] at ht; cases ht
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | popMag w b a' j _ hl =>
    simp only at ht
    by_cases hj : i = j
    · subst hj; exact Or.inl ⟨w, b, hl⟩
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | popGlob b a' j _ hl =>
    simp only at ht
    by_cases hj : i = j
    · subst hj; exact Or.inr ⟨b, hl⟩
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | markSplit _ _ _ => exact absurd ht hne
  | beginTeardown _ _ => exact absurd ht hne
  | drainMags w _ _ =>
    simp only [drainMagsF] at ht; split at ht
    · cases ht
    · exact absurd ht hne
  | poolDrain _ _ =>
    simp only [poolDrainF] at ht; split at ht
    · cases ht
    · exact absurd ht hne
  | _ => exact absurd (upd_src (f := s.loc) ht hne).2 (by intro h; cases h)

/-- The free path starts only from the owning actor: a region enters `reserved a` only from
    `actor a`, so a region already pooled, in flight or unmapped can never be freed again. -/
theorem no_double_free {cap W : Nat} {s t : S} (hs : Step cap W s t) {i a : Nat}
    (ht : t.loc i = .reserved a) (hne : s.loc i ≠ .reserved a) : s.loc i = .actor a := by
  cases hs with
  | mmapFail _ => exact absurd ht hne
  | mmapFresh a' sz _ _ =>
    simp only at ht
    by_cases hj : i = s.n
    · subst hj; rw [upd_same] at ht; cases ht
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | freeReserve a' j b hl _ _ _ _ =>
    simp only at ht
    by_cases hj : i = j
    · subst hj; rw [upd_same] at ht; cases ht; exact hl
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd ht hne
  | markSplit _ _ _ => exact absurd ht hne
  | beginTeardown _ _ => exact absurd ht hne
  | drainMags w _ _ =>
    simp only [drainMagsF] at ht; split at ht
    · cases ht
    · exact absurd ht hne
  | poolDrain _ _ =>
    simp only [poolDrainF] at ht; split at ht
    · cases ht
    · exact absurd ht hne
  | _ => exact absurd (upd_src (f := s.loc) ht hne).2 (by intro h; cases h)

/-- Split-VMA release: when an actor's split old generation leaves the actor it is unmapped
    directly, never recycled into a magazine or bucket. -/
theorem split_release_unmaps {cap W : Nat} {s t : S} (h : Reachable cap W s) (hs : Step cap W s t) {i a : Nat}
    (hl : s.loc i = .actor a) (hsp : s.split i = true) (ht : t.loc i ≠ .actor a) :
    t.loc i = .unmapped := by
  cases hs with
  | mmapFail _ => exact absurd hl ht
  | mmapFresh a' sz htd _ =>
    exfalso; apply ht; simp only
    by_cases hj : i = s.n
    · subst hj; rw [(reachable_inv h).fresh _ (Nat.le_refl _)] at hl; cases hl
    · rw [upd_other _ _ _ _ hj]; exact hl
  | debitAlloc a' j hl' =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | popMag w b a' j _ hl' =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | popGlob b a' j _ hl' =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | markSplit _ _ _ => exact absurd hl ht
  | releaseSplit a' j _ _ =>
    simp only at ht ⊢
    by_cases hj : i = j
    · subst hj; rw [upd_same]
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd hl ht
  | freeBypass a' j hl' hsp' _ =>
    simp only at ht ⊢
    by_cases hj : i = j
    · subst hj; rw [upd_same]
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd hl ht
  | freeReserve a' j b hl' hsp' _ _ _ =>
    simp only at ht ⊢
    by_cases hj : i = j
    · subst hj; rw [hsp] at hsp'; cases hsp'
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd hl ht
  | freeReserveFail a' j b _ _ _ _ _ =>
    simp only at ht ⊢
    by_cases hj : i = j
    · subst hj; rw [upd_same]
    · rw [upd_other _ _ _ _ hj] at ht; exact absurd hl ht
  | pushMag a' j w b hl' _ _ _ =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | pushGlob a' j b hl' _ =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | trimMag w b j _ hl' =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | trimGlobPop b j _ hl' =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | trimDebit j hl' =>
    exfalso; apply ht; simp only
    by_cases hj : i = j
    · subst hj; rw [hl] at hl'; cases hl'
    · rw [upd_other _ _ _ _ hj]; exact hl
  | beginTeardown _ _ => exact absurd hl ht
  | drainMags w _ _ =>
    exfalso; apply ht; simp only [drainMagsF]; rw [hl]; rfl
  | poolDrain _ _ =>
    exfalso; apply ht; simp only [poolDrainF]; rw [hl]; rfl

/-! `--acr --lib` 0-byte teardown. -/

/-- Drain magazines of workers `0..k-1` (the per-worker TC loop of the scheduler release). -/
def drainAll (s : S) : Nat → S
  | 0 => s
  | k + 1 => drainMagsF (drainAll s k) k

theorem drainAll_flags (s : S) (k : Nat) :
    (drainAll s k).teardown = s.teardown ∧ (drainAll s k).drained = s.drained ∧
    (drainAll s k).n = s.n := by
  induction k with
  | zero => exact ⟨rfl, rfl, rfl⟩
  | succ m ih => exact ih

theorem drainAll_reachable {cap W : Nat} {s : S} (h : Reachable cap W s) (htd : s.teardown = true)
    (hdr : s.drained = false) (k : Nat) :
    Reachable cap W (drainAll s k) ∧ ∀ i w b, (drainAll s k).loc i = .mag w b → k ≤ w := by
  induction k with
  | zero => exact ⟨h, fun _ _ _ _ => Nat.zero_le _⟩
  | succ m ih =>
    obtain ⟨hr, hm⟩ := ih
    have hf := drainAll_flags s m
    refine ⟨Reachable.step hr (Step.drainMags _ m (by rw [hf.1]; exact htd) (by rw [hf.2.1]; exact hdr)), ?_⟩
    intro i w b hl
    simp only [drainAll, drainMagsF] at hl
    split at hl
    · cases hl
    · rename_i hnm
      have := hm i w b hl
      have hwm : w ≠ m := by
        intro hw; subst hw; rw [hl] at hnm; simp [Loc.isMagOf] at hnm
      omega

/-- After `rt_acr_old_pool_drain` with every magazine already drained, the pool holds zero bytes
    and every region is unmapped (zero live regions). -/
theorem teardown_zero_bytes {cap W : Nat} {s : S} (h : Reachable cap W s) (hd : s.drained = true)
    (hm : ∀ i w b, s.loc i ≠ .mag w b) :
    s.bytes = 0 ∧ liveCount s = 0 ∧ ∀ i, s.loc i = .unmapped := by
  have hi := reachable_inv h
  have hq := hi.quiet (hi.drainedTd hd)
  have hz := hi.drainedZero hd
  have hall : ∀ i, s.loc i = .unmapped := by
    intro i
    rcases hq i with h1 | ⟨w, b, h1⟩ | ⟨b, h1⟩
    · exact h1
    · exact absurd h1 (hm i w b)
    · exact absurd h1 (hz.2 i b)
  refine ⟨hz.1, sumTo_eq_zero (fun i _ => by simp [hall i, Loc.live]), hall⟩

/-- `--acr --lib` teardown theorem: from any reachable state whose release has started,
    `rt_acr_lib_drain_old_mags` on every worker TC followed by `rt_acr_old_pool_drain` is
    reachable and leaves `acr_old_pool_bytes = 0` with zero live old-gen regions before
    `dlclose()`. -/
theorem lib_teardown_zero {cap W : Nat} {s : S} (h : Reachable cap W s) (htd : s.teardown = true)
    (hdr : s.drained = false) :
    Reachable cap W (poolDrainF (drainAll s W)) ∧ (poolDrainF (drainAll s W)).bytes = 0 ∧
    liveCount (poolDrainF (drainAll s W)) = 0 := by
  obtain ⟨hr, hm⟩ := drainAll_reachable h htd hdr W
  have hf := drainAll_flags s W
  have hr2 : Reachable cap W (poolDrainF (drainAll s W)) :=
    Reachable.step hr (Step.poolDrain _ (by rw [hf.1]; exact htd) (by rw [hf.2.1]; exact hdr))
  have hmag : ∀ i w b, (poolDrainF (drainAll s W)).loc i ≠ .mag w b := by
    intro i w b hl
    simp only [poolDrainF] at hl
    split at hl
    · cases hl
    · have := hm i w b hl
      have := ((reachable_inv hr).magOk i w b hl).2
      omega
  have := teardown_zero_bytes hr2 rfl hmag
  exact ⟨hr2, this.1, this.2.1⟩

/-! Non-vacuity witness and negative controls (cap 64 MiB, one worker). -/

def CAP : Nat := 67108864

/-- A 64 KiB slab is mapped by actor 0, freed into worker 0's magazine, recycled by actor 1
    (magazine hit, no new `mmap`), split by an `mremap`, and then unmapped directly. -/
theorem recycle_split_cycle_reachable :
    ∃ s, Reachable CAP 1 s ∧ s.n = 1 ∧ s.loc 0 = .unmapped ∧ s.bytes = 0 ∧ s.magCnt 0 0 = 0 ∧
      ∃ m, Reachable CAP 1 m ∧ m.n = 1 ∧ m.loc 0 = .actor 1 := by
  have r1 := Reachable.step (Reachable.init (cap := CAP) (W := 1))
    (Step.mmapFresh init 0 65536 rfl (by decide))
  have r2 := Reachable.step r1 (Step.freeReserve _ 0 0 0 rfl rfl rfl (by decide) (by decide))
  have r3 := Reachable.step r2 (Step.pushMag _ 0 0 0 0 rfl (by decide) rfl (by decide))
  have r4 := Reachable.step r3 (Step.popMag _ 0 0 1 0 rfl rfl)
  have r5 := Reachable.step r4 (Step.debitAlloc _ 1 0 rfl)
  have r6 := Reachable.step r5 (Step.markSplit _ 1 0 rfl)
  have r7 := Reachable.step r6 (Step.releaseSplit _ 1 0 rfl rfl)
  exact ⟨_, r7, rfl, rfl, rfl, rfl, _, r5, rfl, rfl⟩

/-- Negative control: running only `rt_acr_old_pool_drain` (no per-worker
    `rt_acr_lib_drain_old_mags`) resets the counter to `0` while a 64 KiB magazine slab stays
    mapped, i.e. the pool leaks at `dlclose()`. -/
theorem broken_drain_without_mags_leaks :
    ∃ s, Reachable CAP 1 s ∧ s.drained = true ∧ s.bytes = 0 ∧ s.loc 0 = .mag 0 0 ∧
      liveCount s = 1 := by
  have r1 := Reachable.step (Reachable.init (cap := CAP) (W := 1))
    (Step.mmapFresh init 0 65536 rfl (by decide))
  have r2 := Reachable.step r1 (Step.freeReserve _ 0 0 0 rfl rfl rfl (by decide) (by decide))
  have r3 := Reachable.step r2 (Step.pushMag _ 0 0 0 0 rfl (by decide) rfl (by decide))
  have r4 := Reachable.step r3 (Step.beginTeardown _ rfl (by
    intro i
    simp only [upd]
    by_cases h : i = 0
    · subst h; exact Or.inr (Or.inl ⟨0, 0, rfl⟩)
    · simp [h, init]; exact Or.inl rfl))
  have r5 := Reachable.step r4 (Step.poolDrain _ rfl rfl)
  exact ⟨_, r5, rfl, rfl, rfl, rfl⟩

/-- What `rt_acr_old_free` alone would do if a caller skipped the `TC+184` check: reserve
    and push a split slab to a global bucket. -/
def freeIgnoringSplit (s : S) (i b : Nat) : S :=
  { s with loc := upd s.loc i (.glob b), bytes := s.bytes + s.size i,
           globCnt := upd s.globCnt b (s.globCnt b + 1) }

/-- Negative control for the caller protocol: `rt_acr_old_free` itself performs no split
    check, so every caller (`rt_gc_run` path C, the reap and kill paths in
    `src/xa_acr_runtime_sched.aln`, and `rt_acr_stk_drop` via snapshot bit 36) must test `TC+184`
    first. Skipping that test pools a split region, which the invariant forbids (a later pop
    would hand the split VMA to another actor). -/
theorem split_check_necessary :
    ∃ s, Reachable CAP 1 s ∧ s.split 0 = true ∧ ¬ Inv CAP 1 (freeIgnoringSplit s 0 0) := by
  have r1 := Reachable.step (Reachable.init (cap := CAP) (W := 1))
    (Step.mmapFresh init 0 65536 rfl (by decide))
  have r2 := Reachable.step r1 (Step.markSplit _ 0 0 rfl)
  refine ⟨_, r2, rfl, ?_⟩
  intro hi
  have := hi.noSplit 0 rfl
  cases this

end Pool

end GcSemiSpaceSafety
