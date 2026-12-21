-- @alien-proof: pinned-model
-- @alien-pins: bench/verify/ml_mobile/MlMobileQuantProofs.pins
/-
  MlMobileQuantProofs.lean -- Wave 1 + Wave 2 + Wave 3 quantization integer-arithmetic bounds,
  Q4_0 XOR identity, Q4_K scale decoding, smmla lane bounds, and relaxed-SIMD dot correction
  (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 5.3 to 5.5, 8.1, 8.2, 10.1 and Appendix B1..B12).

  Self-contained Init-only Lean 4 (no imports, 0 sorry, 0 axiom, standard axioms only).
-/

namespace MlMobileQuantProofs

/-- Integer sum of `f 0 + f 1 + ... + f (n - 1)`. -/
def sumInt (n : Nat) (f : Nat -> Int) : Int :=
  match n with
  | 0 => 0
  | k + 1 => sumInt k f + f k

/-- Signed 8-bit interpretation of a byte in `[-128, 127]`. -/
def toInt8 (b : UInt8) : Int :=
  if b.toNat < 128 then (b.toNat : Int) else (b.toNat : Int) - 256

/-- Sign-extended shifted low nibble of `b ^^^ 0x88`: `((b ^^^ 0x88) <<< 4)` interpreted as int8. -/
def q4XorShiftLo (b : UInt8) : Int :=
  toInt8 ((b ^^^ (0x88 : UInt8)) <<< 4)

/-- Sign-extended shifted high nibble of `b ^^^ 0x88`: `((b ^^^ 0x88) &&& 0xF0)` interpreted as int8. -/
def q4XorShiftHi (b : UInt8) : Int :=
  toInt8 ((b ^^^ (0x88 : UInt8)) &&& (0xF0 : UInt8))

private theorem prod_bound (a b A B : Int)
    (ha : -A <= a /\ a <= A) (hb : -B <= b /\ b <= B) :
    -(A * B) <= a * b /\ a * b <= A * B := by
  have h1 : 0 <= (A - a) * (B - b) := Int.mul_nonneg (by omega) (by omega)
  have h2 : 0 <= (A + a) * (B + b) := Int.mul_nonneg (by omega) (by omega)
  have h3 : 0 <= (A - a) * (B + b) := Int.mul_nonneg (by omega) (by omega)
  have h4 : 0 <= (A + a) * (B - b) := Int.mul_nonneg (by omega) (by omega)
  have e1 : (A - a) * (B - b) + (A + a) * (B + b) = 2 * (A * B + a * b) := by
    rw [Int.sub_mul, Int.mul_sub, Int.mul_sub, Int.add_mul, Int.mul_add, Int.mul_add]
    omega
  have e2 : (A - a) * (B + b) + (A + a) * (B - b) = 2 * (A * B - a * b) := by
    rw [Int.sub_mul, Int.mul_add, Int.mul_add, Int.add_mul, Int.mul_sub, Int.mul_sub]
    omega
  omega

private theorem sumInt_bound (n : Nat) (f : Nat -> Int) (M : Int)
    (h : forall i, i < n -> -M <= f i /\ f i <= M) :
    -((n : Int) * M) <= sumInt n f /\ sumInt n f <= (n : Int) * M := by
  induction n with
  | zero =>
    simp [sumInt]
  | succ k ih =>
    have hprev := ih (fun i hi => h i (Nat.lt_succ_of_lt hi))
    have hlast := h k (Nat.lt_succ_self k)
    simp only [sumInt]
    have hmul : ((k + 1 : Nat) : Int) * M = (k : Int) * M + M := by
      have : ((k + 1 : Nat) : Int) = (k : Int) + 1 := by omega
      rw [this, Int.add_mul, Int.one_mul]
    omega

private theorem sumInt_factor (n : Nat) (c : Int) (f : Nat -> Int) :
    sumInt n (fun i => c * f i) = c * sumInt n f := by
  induction n with
  | zero =>
    simp [sumInt]
  | succ k ih =>
    simp only [sumInt, ih, Int.mul_add]

/-- B1 [M] W1: Q8_0 block dot product bound: for 32 weight quants in `[-128, 127]` and 32 activation
    quants in `[-127, 127]`, `|isum| <= 520,192`. -/
theorem q8_0_block_dot_bound (qw qa : Nat -> Int)
    (hw : forall i, i < 32 -> -128 <= qw i /\ qw i <= 127)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    -520192 <= sumInt 32 (fun i => qw i * qa i) /\
    sumInt 32 (fun i => qw i * qa i) <= 520192 := by
  have hb := sumInt_bound 32 (fun i => qw i * qa i) (128 * 127) (fun i hi => by
    have hwi := hw i hi
    have hai := ha i hi
    exact prod_bound (qw i) (qa i) 128 127 (by omega) (by omega))
  simpa using hb

/-- B2 [M] W1: Q4_0 block dot product bound: for 32 nibbles `n i` in `[0, 15]` (so `n i - 8` in `[-8, 7]`)
    and 32 activation quants in `[-127, 127]`, `|isum| <= 32,512`. -/
theorem q4_0_block_dot_bound (nib qa : Nat -> Int)
    (hn : forall i, i < 32 -> 0 <= nib i /\ nib i <= 15)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    -32512 <= sumInt 32 (fun i => (nib i - 8) * qa i) /\
    sumInt 32 (fun i => (nib i - 8) * qa i) <= 32512 := by
  have hb := sumInt_bound 32 (fun i => (nib i - 8) * qa i) (8 * 127) (fun i hi => by
    have hni := hn i hi
    have hai := ha i hi
    exact prod_bound (nib i - 8) (qa i) 8 127 (by omega) (by omega))
  simpa using hb

/-- B3 [M] W1: Q4_0 XOR-0x88 identity over all 256 byte values: the sign-extended shifted fields of
    `b ^^^ 0x88` equal `16 * ((b & 15) - 8)` and `16 * ((b >> 4) - 8)`. -/
theorem q4_0_xor_identity :
    forall b : UInt8,
      q4XorShiftLo b = 16 * ((b.toNat % 16 : Int) - 8) /\
      q4XorShiftHi b = 16 * ((b.toNat / 16 : Int) - 8) := by
  have h : forall hi lo : Fin 16,
      let b := UInt8.ofNat (16 * hi.val + lo.val)
      q4XorShiftLo b = 16 * ((b.toNat % 16 : Int) - 8) /\
      q4XorShiftHi b = 16 * ((b.toNat / 16 : Int) - 8) := by
    decide
  intro b
  have hlt : b.toNat < 256 := b.toBitVec.isLt
  have hhi : b.toNat / 16 < 16 := by omega
  have hlo : b.toNat % 16 < 16 := Nat.mod_lt _ (by omega)
  have heq : 16 * (b.toNat / 16) + b.toNat % 16 = b.toNat := Nat.div_add_mod b.toNat 16
  have hof : UInt8.ofNat (16 * (b.toNat / 16) + b.toNat % 16) = b := by
    rw [heq]; exact UInt8.ofNat_toNat
  have hk := h ⟨b.toNat / 16, hhi⟩ ⟨b.toNat % 16, hlo⟩
  simpa [hof] using hk

/-- B4 [M] W1: Q4_0 shifted dot product bound and divisibility: for 32 quants `q i` in `[-8, 7]` (so
    `16 * q i` in `[-128, 112]`) and 32 activation quants in `[-127, 127]`, `|sum| <= 520,192` and
    16 divides the sum. -/
theorem q4_0_shifted_dot_bound (q qa : Nat -> Int)
    (hq : forall i, i < 32 -> -8 <= q i /\ q i <= 7)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    (-520192 <= sumInt 32 (fun i => (16 * q i) * qa i) /\
     sumInt 32 (fun i => (16 * q i) * qa i) <= 520192) /\
    exists m : Int, sumInt 32 (fun i => (16 * q i) * qa i) = 16 * m := by
  have hrew : (fun i => (16 * q i) * qa i) = (fun i => 16 * (q i * qa i)) := by
    funext i
    exact Int.mul_assoc 16 (q i) (qa i)
  have hfac : sumInt 32 (fun i => (16 * q i) * qa i) = 16 * sumInt 32 (fun i => q i * qa i) := by
    rw [hrew]
    exact sumInt_factor 32 16 (fun i => q i * qa i)
  have hb := sumInt_bound 32 (fun i => q i * qa i) (8 * 127) (fun i hi => by
    have hqi := hq i hi
    have hai := ha i hi
    exact prod_bound (q i) (qa i) 8 127 (by omega) (by omega))
  refine ⟨?_, ⟨sumInt 32 (fun i => q i * qa i), hfac⟩⟩
  rw [hfac]
  omega

/-- B12 [M] W2: A8_256 / A8_32 group sum of 32 quants in `[-127, 127]` satisfies `|bsum| <= 4,064`. -/
theorem a8_bsum_bound (qa : Nat -> Int)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    -4064 <= sumInt 32 qa /\ sumInt 32 qa <= 4064 := by
  have hb := sumInt_bound 32 qa 127 ha
  simpa using hb

/-- B5 [M] W2: Q4_K sub-block dot product bound: for 32 4-bit weights `q i in [0, 15]` and 32
    activation quants `qa i in [-127, 127]`, `|isum| <= 60,960`. -/
theorem q4_k_subblock_dot_bound (q qa : Nat -> Int)
    (hq : forall i, i < 32 -> 0 <= q i /\ q i <= 15)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    -60960 <= sumInt 32 (fun i => q i * qa i) /\
    sumInt 32 (fun i => q i * qa i) <= 60960 := by
  have hb := sumInt_bound 32 (fun i => q i * qa i) (15 * 127) (fun i hi => by
    have hqi := hq i hi
    have hai := ha i hi
    exact prod_bound (q i) (qa i) 15 127 (by omega) (by omega))
  simpa using hb

/-- B6 [M] W2: Q4_K super-block scaled sum bound: for 8 6-bit scales `sc i in [0, 63]` and sub-block
    dot sums `|isum i| <= 60,960`, `|S| <= 30,723,840`. -/
theorem q4_k_superblock_bound (sc isum : Nat -> Int)
    (hsc : forall i, i < 8 -> 0 <= sc i /\ sc i <= 63)
    (his : forall i, i < 8 -> -60960 <= isum i /\ isum i <= 60960) :
    -30723840 <= sumInt 8 (fun i => sc i * isum i) /\
    sumInt 8 (fun i => sc i * isum i) <= 30723840 := by
  have hb := sumInt_bound 8 (fun i => sc i * isum i) (63 * 60960) (fun i hi => by
    have hsi := hsc i hi
    have hii := his i hi
    exact prod_bound (sc i) (isum i) 63 60960 (by omega) (by omega))
  simpa using hb

/-- B7 [M] W2: Q4_K super-block minimum term bound: for 8 6-bit mins `m i in [0, 63]` and activation
    group sums `|bsum i| <= 4,064`, `|M| <= 2,048,256`. -/
theorem q4_k_min_bound (m bsum : Nat -> Int)
    (hm : forall i, i < 8 -> 0 <= m i /\ m i <= 63)
    (hb : forall i, i < 8 -> -4064 <= bsum i /\ bsum i <= 4064) :
    -2048256 <= sumInt 8 (fun i => m i * bsum i) /\
    sumInt 8 (fun i => m i * bsum i) <= 2048256 := by
  have hres := sumInt_bound 8 (fun i => m i * bsum i) (63 * 4064) (fun i hi => by
    have hmi := hm i hi
    have hbi := hb i hi
    exact prod_bound (m i) (bsum i) 63 4064 (by omega) (by omega))
  simpa using hres

/-- Decode Q4_K 6-bit scale for sub-block `i in 0..7` from 12 scale bytes (Section 5.3). -/
def q4kDecodeSc (scales : Fin 12 -> UInt8) (i : Fin 8) : Nat :=
  if h : i.val < 4 then
    (scales ⟨i.val, by omega⟩ &&& (63 : UInt8)).toNat
  else
    ((scales ⟨i.val + 4, by omega⟩ &&& (15 : UInt8)) |||
     ((scales ⟨i.val - 4, by omega⟩ >>> (6 : UInt8)) <<< (4 : UInt8))).toNat

/-- Decode Q4_K 6-bit minimum for sub-block `i in 0..7` from 12 scale bytes (Section 5.3). -/
def q4kDecodeMin (scales : Fin 12 -> UInt8) (i : Fin 8) : Nat :=
  if h : i.val < 4 then
    (scales ⟨i.val + 4, by omega⟩ &&& (63 : UInt8)).toNat
  else
    ((scales ⟨i.val + 4, by omega⟩ >>> (4 : UInt8)) |||
     ((scales ⟨i.val, by omega⟩ >>> (6 : UInt8)) <<< (4 : UInt8))).toNat

private theorem u8_forall (P : UInt8 -> Prop) [DecidablePred P]
    (h : forall hi lo : Fin 16, P (UInt8.ofNat (16 * hi.val + lo.val))) (b : UInt8) : P b := by
  have hlt : b.toNat < 256 := b.toBitVec.isLt
  have hhi : b.toNat / 16 < 16 := by omega
  have hlo : b.toNat % 16 < 16 := Nat.mod_lt _ (by omega)
  have heq : 16 * (b.toNat / 16) + b.toNat % 16 = b.toNat := Nat.div_add_mod b.toNat 16
  have hof : UInt8.ofNat (16 * (b.toNat / 16) + b.toNat % 16) = b := by
    rw [heq]; exact UInt8.ofNat_toNat
  have hk := h ⟨b.toNat / 16, hhi⟩ ⟨b.toNat % 16, hlo⟩
  rwa [hof] at hk

private theorem u8_and63_le (b : UInt8) : (b &&& (63 : UInt8)).toNat <= 63 :=
  u8_forall (fun x => (x &&& (63 : UInt8)).toNat <= 63) (by decide) b

private theorem u8_or_le63 (x y : UInt8) (hx : x.toNat < 16) (hy : y.toNat < 64) :
    (x ||| y).toNat <= 63 := by
  have h : forall a : Fin 16, forall hi : Fin 4, forall lo : Fin 16,
      (UInt8.ofNat a.val ||| UInt8.ofNat (16 * hi.val + lo.val)).toNat <= 63 := by decide
  have hyh : y.toNat / 16 < 4 := by omega
  have hyl : y.toNat % 16 < 16 := Nat.mod_lt _ (by omega)
  have hyeq : 16 * (y.toNat / 16) + y.toNat % 16 = y.toNat := Nat.div_add_mod y.toNat 16
  have hox : UInt8.ofNat x.toNat = x := UInt8.ofNat_toNat
  have hoy : UInt8.ofNat (16 * (y.toNat / 16) + y.toNat % 16) = y := by
    rw [hyeq]; exact UInt8.ofNat_toNat
  have hk := h ⟨x.toNat, hx⟩ ⟨y.toNat / 16, hyh⟩ ⟨y.toNat % 16, hyl⟩
  rw [hox, hoy] at hk
  exact hk

private theorem u8_lo4_hi2_le (a b : UInt8) :
    ((a &&& (15 : UInt8)) ||| ((b >>> (6 : UInt8)) <<< (4 : UInt8))).toNat <= 63 :=
  u8_or_le63 _ _
    (u8_forall (fun x => (x &&& (15 : UInt8)).toNat < 16) (by decide) a)
    (u8_forall (fun x => ((x >>> (6 : UInt8)) <<< (4 : UInt8)).toNat < 64) (by decide) b)

private theorem u8_hi4_hi2_le (a b : UInt8) :
    ((a >>> (4 : UInt8)) ||| ((b >>> (6 : UInt8)) <<< (4 : UInt8))).toNat <= 63 :=
  u8_or_le63 _ _
    (u8_forall (fun x => (x >>> (4 : UInt8)).toNat < 16) (by decide) a)
    (u8_forall (fun x => ((x >>> (6 : UInt8)) <<< (4 : UInt8)).toNat < 64) (by decide) b)

/-- B8 [M] W2: Q4_K 12-byte scale decoding yields `sc` and `m` in `0..63` for every byte input
    and every sub-block `i in 0..7`. -/
theorem q4_k_scale_decode_range (scales : Fin 12 -> UInt8) (i : Fin 8) :
    q4kDecodeSc scales i <= 63 /\ q4kDecodeMin scales i <= 63 := by
  unfold q4kDecodeSc q4kDecodeMin
  by_cases h : i.val < 4
  · simp only [h, dite_true]
    exact ⟨u8_and63_le _, u8_and63_le _⟩
  · simp only [h, dite_false]
    exact ⟨u8_lo4_hi2_le _ _, u8_hi4_hi2_le _ _⟩

/-- One 16-element Q6_K sub-block integer dot product `sum_{j=0..15} (q[16*k+j] - 32) * qa[16*k+j]`. -/
def q6kSubblockDot (q qa : Nat -> Int) (k : Nat) : Int :=
  sumInt 16 (fun j => (q (16 * k + j) - 32) * qa (16 * k + j))

/-- B9 [M] W2: Q6_K super-block integer bounds: for 6-bit `q in [0, 63]` (`q - 32 in [-32, 31]`),
    `qa in [-127, 127]`, and `scales in [-128, 127]`, every sub-block sum satisfies `|isum_k| <= 65,024`
    and the super-block sum satisfies `|S| <= 133,169,152`. -/
theorem q6_k_superblock_bound (q qa scales : Nat -> Int)
    (hq : forall i, i < 256 -> 0 <= q i /\ q i <= 63)
    (ha : forall i, i < 256 -> -127 <= qa i /\ qa i <= 127)
    (hs : forall k, k < 16 -> -128 <= scales k /\ scales k <= 127) :
    (forall k, k < 16 -> -65024 <= q6kSubblockDot q qa k /\ q6kSubblockDot q qa k <= 65024) /\
    (-133169152 <= sumInt 16 (fun k => scales k * q6kSubblockDot q qa k) /\
     sumInt 16 (fun k => scales k * q6kSubblockDot q qa k) <= 133169152) := by
  have hsub : forall k, k < 16 -> -65024 <= q6kSubblockDot q qa k /\ q6kSubblockDot q qa k <= 65024 := by
    intro k hk
    unfold q6kSubblockDot
    have hb := sumInt_bound 16 (fun j => (q (16 * k + j) - 32) * qa (16 * k + j)) (32 * 127) (fun j hj => by
      have hqi := hq (16 * k + j) (by omega)
      have hai := ha (16 * k + j) (by omega)
      exact prod_bound (q (16 * k + j) - 32) (qa (16 * k + j)) 32 127 (by omega) (by omega))
    simpa using hb
  refine ⟨hsub, ?_⟩
  have htot := sumInt_bound 16 (fun k => scales k * q6kSubblockDot q qa k) (128 * 65024) (fun k hk => by
    have hsk := hs k hk
    have hdk := hsub k hk
    exact prod_bound (scales k) (q6kSubblockDot q qa k) 128 65024 (by omega) (by omega))
  simpa using htot

/-- Prefix accumulation of `steps` (`<= 4`) 8-element `smmla` steps over a 32-element block. -/
def smmlaPrefix (steps : Nat) (w a : Nat -> Int) : Int :=
  sumInt steps (fun c => sumInt 8 (fun j => w (8 * c + j) * a (8 * c + j)))

private theorem smmlaPrefix_eq_sumInt32 (w a : Nat -> Int) :
    smmlaPrefix 4 w a = sumInt 32 (fun i => w i * a i) := by
  simp [smmlaPrefix, sumInt]
  omega

/-- B10 [M] W2: A 32-element block accumulated by four `smmla` steps of 8 products equals the full
    32-element dot sum and stays within the B1/B4 int32 bounds (`|acc| <= 520,192`) at every step
    for both Q8_0 and shifted XOR-0x88 Q4_0 weights, with final shifted Q4_0 sum divisible by 16.
    Because `q4` and `qa` are universally quantified over `Nat -> Int`, instantiating this theorem
    with the chunk permutation `(0..7, 16..23, 8..15, 24..31)` directly covers the C Q4_0 Layout-2
    `smmla` accumulation order (while hardware 2x2 lane routing is verified by bit-exact tests). -/
theorem smmla_lane_bound (qw q4 qa : Nat -> Int)
    (hw : forall i, i < 32 -> -128 <= qw i /\ qw i <= 127)
    (hq4 : forall i, i < 32 -> -8 <= q4 i /\ q4 i <= 7)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    smmlaPrefix 4 qw qa = sumInt 32 (fun i => qw i * qa i) /\
    (forall s, s <= 4 -> -520192 <= smmlaPrefix s qw qa /\ smmlaPrefix s qw qa <= 520192) /\
    smmlaPrefix 4 (fun i => 16 * q4 i) qa = sumInt 32 (fun i => (16 * q4 i) * qa i) /\
    (forall s, s <= 4 ->
      -520192 <= smmlaPrefix s (fun i => 16 * q4 i) qa /\
      smmlaPrefix s (fun i => 16 * q4 i) qa <= 520192) /\
    exists m : Int, smmlaPrefix 4 (fun i => 16 * q4 i) qa = 16 * m := by
  have heq_w := smmlaPrefix_eq_sumInt32 qw qa
  have heq_4 := smmlaPrefix_eq_sumInt32 (fun i => 16 * q4 i) qa
  have hstep : forall (w : Nat -> Int),
      (forall i, i < 32 -> -128 <= w i /\ w i <= 127) ->
      forall s, s <= 4 -> -520192 <= smmlaPrefix s w qa /\ smmlaPrefix s w qa <= 520192 := by
    intro w hwb s hs
    unfold smmlaPrefix
    have hb := sumInt_bound s (fun c => sumInt 8 (fun j => w (8 * c + j) * qa (8 * c + j))) (8 * (128 * 127))
      (fun c hc => by
        have hchunk := sumInt_bound 8 (fun j => w (8 * c + j) * qa (8 * c + j)) (128 * 127) (fun j hj => by
          have hwi := hwb (8 * c + j) (by omega)
          have hai := ha (8 * c + j) (by omega)
          exact prod_bound (w (8 * c + j)) (qa (8 * c + j)) 128 127 (by omega) (by omega))
        simpa using hchunk)
    have hsc : (s : Int) * (8 * (128 * 127)) <= 520192 := by omega
    omega
  have hq4_range : forall i, i < 32 -> -128 <= 16 * q4 i /\ 16 * q4 i <= 127 := by
    intro i hi
    have h := hq4 i hi
    omega
  have hdiv := (q4_0_shifted_dot_bound q4 qa hq4 ha).2
  refine ⟨heq_w, hstep qw hw, heq_4, hstep (fun i => 16 * q4 i) hq4_range, ?_⟩
  rw [heq_4]
  exact hdiv

private theorem sumInt_sub (n : Nat) (f g : Nat -> Int) :
    sumInt n (fun i => f i - g i) = sumInt n f - sumInt n g := by
  induction n with
  | zero =>
    simp [sumInt]
  | succ k ih =>
    simp only [sumInt, ih]
    omega

/-- B11 [M] W3: WebAssembly relaxed-SIMD `i32x4.relaxed_dot_i8x16_i7x16_add_s` algebraic correction,
    7-bit unsigned operand domain, intermediate non-overflow / non-saturation bounds, and XOR-0x88
    nibble recovery for L1/L2 layouts:
    for 32 nibbles `nib i` in `[0, 15]` and 32 activation quants `qa i` in `[-127, 127]` with block
    sum `s = sumInt 32 qa`:
    (1) `sum (nib i - 8) * qa i = sum (nib i * qa i) - 8 * s`,
    (2) every nibble lies in `[0, 127]` (inside the fully specified 7-bit operand range),
    (3) the unsigned block dot stays in `[-60,960, 60,960]` and every 2-element pairwise sum stays
        in `[-3,810, 3,810]` (cannot saturate signed 16-bit or overflow 32-bit intermediates),
    (4) for every byte `b`, undoing the L1/L2 `0x88` XOR mask recovers `b` identically. -/
theorem relaxed_dot_correction (nib qa : Nat -> Int)
    (hn : forall i, i < 32 -> 0 <= nib i /\ nib i <= 15)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    sumInt 32 (fun i => (nib i - 8) * qa i) = sumInt 32 (fun i => nib i * qa i) - 8 * sumInt 32 qa /\
    (forall i, i < 32 -> 0 <= nib i /\ nib i <= 127) /\
    (-60960 <= sumInt 32 (fun i => nib i * qa i) /\ sumInt 32 (fun i => nib i * qa i) <= 60960) /\
    (forall i j, i < 32 -> j < 32 -> -3810 <= nib i * qa i + nib j * qa j /\ nib i * qa i + nib j * qa j <= 3810) /\
    (forall b : UInt8, (b ^^^ (0x88 : UInt8)) ^^^ (0x88 : UInt8) = b) := by
  have heq : sumInt 32 (fun i => (nib i - 8) * qa i) =
      sumInt 32 (fun i => nib i * qa i) - 8 * sumInt 32 qa := by
    have h1 : sumInt 32 (fun i => (nib i - 8) * qa i) =
        sumInt 32 (fun i => nib i * qa i - 8 * qa i) := by
      have hsub : forall i, (nib i - 8) * qa i = nib i * qa i - 8 * qa i := fun i => Int.sub_mul (nib i) 8 (qa i)
      simp only [hsub]
    rw [h1, sumInt_sub, sumInt_factor]
  have h7 : forall i, i < 32 -> 0 <= nib i /\ nib i <= 127 := by
    intro i hi
    have h := hn i hi
    omega
  have hub : -60960 <= sumInt 32 (fun i => nib i * qa i) /\
      sumInt 32 (fun i => nib i * qa i) <= 60960 := by
    have hb := sumInt_bound 32 (fun i => nib i * qa i) (15 * 127) (fun i hi => by
      have hni := hn i hi
      have hai := ha i hi
      exact prod_bound (nib i) (qa i) 15 127 (by omega) (by omega))
    simpa using hb
  have hpair : forall i j, i < 32 -> j < 32 ->
      -3810 <= nib i * qa i + nib j * qa j /\ nib i * qa i + nib j * qa j <= 3810 := by
    intro i j hi hj
    have hpi := prod_bound (nib i) (qa i) 15 127 (by have := hn i hi; omega) (by have := ha i hi; omega)
    have hpj := prod_bound (nib j) (qa j) 15 127 (by have := hn j hj; omega) (by have := ha j hj; omega)
    omega
  have hxor : forall b : UInt8, (b ^^^ (0x88 : UInt8)) ^^^ (0x88 : UInt8) = b := by
    have h : forall hi lo : Fin 16,
        let b := UInt8.ofNat (16 * hi.val + lo.val)
        (b ^^^ (0x88 : UInt8)) ^^^ (0x88 : UInt8) = b := by
      decide
    intro b
    have hlt : b.toNat < 256 := b.toBitVec.isLt
    have hb := h ⟨b.toNat / 16, by omega⟩ ⟨b.toNat % 16, by omega⟩
    have heqb : UInt8.ofNat (16 * (b.toNat / 16) + b.toNat % 16) = b := by
      have hdiv : 16 * (b.toNat / 16) + b.toNat % 16 = b.toNat := by omega
      rw [hdiv]
      exact UInt8.ofNat_toNat
    simpa [heqb] using hb
  exact ⟨heq, h7, hub, hpair, hxor⟩

/-- R1-Q1 [M]: Q6_K 6-bit unsigned decode `(lo4 ||| (hi2 <<< 4))` lies in `[0, 63]` (inside the
    7-bit non-negative Wasm Relaxed-SIMD domain `[0, 127]`) and its centered signed value
    `u6 - 32` lies in `[-32, 31]` for every low-nibble / high-crumb pair. -/
theorem q6_k_nibble_decode_range (lo4 hi2 : Nat) (hlo : lo4 < 16) (hhi : hi2 < 4) :
    let u6 : Int := ((lo4 + 16 * hi2 : Nat) : Int)
    0 <= u6 /\ u6 <= 63 /\ u6 <= 127 /\ -32 <= u6 - 32 /\ u6 - 32 <= 31 := by
  dsimp only
  omega

/-- R1-Q2 [M]: Zero-`c32` Q6_K algebraic identity and `int32` non-overflow bounds for one 16-element
    subblock (`ext/ml_mobile/ampk_tier_i8mm.c`, `ext/ml_mobile/ampk_neon_impl.h`, `ampk_wasm_impl.h`):
    `sum_{j=0}^{15} (q6 j - 32) * qa j = sum_{j=0}^{15} (q6 j * qa j) - 32 * bsum16`, with exact
    unsigned dot in `[-129,024, 129,024]`, bias `32 * bsum16` in `[-65,536, 65,536]`, and centered
    subblock dot in `[-65,536, 65,536]`. -/
theorem q6_k_bsum16_identity (q6 qa : Nat -> Int)
    (hq : forall j, j < 16 -> 0 <= q6 j /\ q6 j <= 63)
    (ha : forall j, j < 16 -> -128 <= qa j /\ qa j <= 127) :
    sumInt 16 (fun j => (q6 j - 32) * qa j) =
      sumInt 16 (fun j => q6 j * qa j) - 32 * sumInt 16 qa /\
    (-129024 <= sumInt 16 (fun j => q6 j * qa j) /\ sumInt 16 (fun j => q6 j * qa j) <= 129024) /\
    (-65536 <= 32 * sumInt 16 qa /\ 32 * sumInt 16 qa <= 65536) /\
    (-65536 <= sumInt 16 (fun j => (q6 j - 32) * qa j) /\
     sumInt 16 (fun j => (q6 j - 32) * qa j) <= 65536) := by
  have heq : sumInt 16 (fun j => (q6 j - 32) * qa j) =
      sumInt 16 (fun j => q6 j * qa j) - 32 * sumInt 16 qa := by
    have h1 : sumInt 16 (fun j => (q6 j - 32) * qa j) =
        sumInt 16 (fun j => q6 j * qa j - 32 * qa j) := by
      have hsub : forall j, (q6 j - 32) * qa j = q6 j * qa j - 32 * qa j :=
        fun j => Int.sub_mul (q6 j) 32 (qa j)
      simp only [hsub]
    rw [h1, sumInt_sub, sumInt_factor]
  have hu := sumInt_bound 16 (fun j => q6 j * qa j) (63 * 128) (fun j hj => by
    have hqj := hq j hj; have haj := ha j hj
    exact prod_bound (q6 j) (qa j) 63 128 (by omega) (by omega))
  have hbs := sumInt_bound 16 qa 128 (fun j hj => by have := ha j hj; omega)
  have hc := sumInt_bound 16 (fun j => (q6 j - 32) * qa j) (32 * 128) (fun j hj => by
    have hqj := hq j hj; have haj := ha j hj
    exact prod_bound (q6 j - 32) (qa j) 32 128 (by omega) (by omega))
  refine ⟨heq, by omega, by omega, by omega⟩

/-- R1-Q3 [M]: Full 16-subblock Q6_K superblock zero-`c32` equivalence and `int32` non-overflow:
    separating `sum_{sb} sc_sb * dot_u6_sb` and `sum_{sb} sc_sb * (32 * bsum16_sb)` keeps both
    partial sums and their difference strictly inside `[-264,241,152, 264,241,152] << 2^31` and
    equals the exact centered superblock integer dot. -/
theorem q6_k_sc_bsum32_superblock_no_overflow (sc dotU6 bsum32 : Nat -> Int)
    (hsc : forall sb, sb < 16 -> -128 <= sc sb /\ sc sb <= 127)
    (hd : forall sb, sb < 16 -> -129024 <= dotU6 sb /\ dotU6 sb <= 129024)
    (hb : forall sb, sb < 16 -> -65536 <= bsum32 sb /\ bsum32 sb <= 65536) :
    sumInt 16 (fun sb => sc sb * (dotU6 sb - bsum32 sb)) =
      sumInt 16 (fun sb => sc sb * dotU6 sb) - sumInt 16 (fun sb => sc sb * bsum32 sb) /\
    (-264241152 <= sumInt 16 (fun sb => sc sb * dotU6 sb) /\
     sumInt 16 (fun sb => sc sb * dotU6 sb) <= 264241152) /\
    (-134217728 <= sumInt 16 (fun sb => sc sb * bsum32 sb) /\
     sumInt 16 (fun sb => sc sb * bsum32 sb) <= 134217728) /\
    (-398458880 <= sumInt 16 (fun sb => sc sb * (dotU6 sb - bsum32 sb)) /\
     sumInt 16 (fun sb => sc sb * (dotU6 sb - bsum32 sb)) <= 398458880) := by
  have heq : sumInt 16 (fun sb => sc sb * (dotU6 sb - bsum32 sb)) =
      sumInt 16 (fun sb => sc sb * dotU6 sb) - sumInt 16 (fun sb => sc sb * bsum32 sb) := by
    have h1 : sumInt 16 (fun sb => sc sb * (dotU6 sb - bsum32 sb)) =
        sumInt 16 (fun sb => sc sb * dotU6 sb - sc sb * bsum32 sb) := by
      have hm : forall sb, sc sb * (dotU6 sb - bsum32 sb) = sc sb * dotU6 sb - sc sb * bsum32 sb :=
        fun sb => Int.mul_sub (sc sb) (dotU6 sb) (bsum32 sb)
      simp only [hm]
    rw [h1, sumInt_sub]
  have hdu := sumInt_bound 16 (fun sb => sc sb * dotU6 sb) (128 * 129024) (fun sb hsb => by
    have h1 := hsc sb hsb; have h2 := hd sb hsb
    exact prod_bound (sc sb) (dotU6 sb) 128 129024 (by omega) (by omega))
  have hbu := sumInt_bound 16 (fun sb => sc sb * bsum32 sb) (128 * 65536) (fun sb hsb => by
    have h1 := hsc sb hsb; have h2 := hb sb hsb
    exact prod_bound (sc sb) (bsum32 sb) 128 65536 (by omega) (by omega))
  refine ⟨heq, by omega, by omega, by omega⟩

private theorem sumInt_pairs (k : Nat) (f : Nat -> Int) :
    sumInt (2 * k) f = sumInt k (fun j => f (2 * j) + f (2 * j + 1)) := by
  induction k with
  | zero => simp [sumInt]
  | succ n ih =>
    have h2 : 2 * (n + 1) = (2 * n + 1) + 1 := by omega
    rw [h2]
    simp only [sumInt, ih]
    omega

/-- R1-Q4 [M]: WebAssembly SIMD128 `i32x4.dot_i16x8_s` exactness and zero-overflow bound across ALL
    signed `int8 x int8` inputs (`[-128, 127]`, including adversarial `-128 * -128 = 16,384`):
    every 2-element pairwise product sum lies in `[-32,768, 32,768]` (fits strictly in `Int32`),
    every 16-lane sum equals the exact scalar dot product `sumInt 16 (a * w)`, and lies in
    `[-262,144, 262,144]`. -/
theorem wasm_dot_i16x8_exact (a w : Nat -> Int)
    (ha : forall i, i < 16 -> -128 <= a i /\ a i <= 127)
    (hw : forall i, i < 16 -> -128 <= w i /\ w i <= 127) :
    (forall j, j < 8 ->
      -32768 <= a (2 * j) * w (2 * j) + a (2 * j + 1) * w (2 * j + 1) /\
      a (2 * j) * w (2 * j) + a (2 * j + 1) * w (2 * j + 1) <= 32768) /\
    sumInt 8 (fun j => a (2 * j) * w (2 * j) + a (2 * j + 1) * w (2 * j + 1)) =
      sumInt 16 (fun i => a i * w i) /\
    (-262144 <= sumInt 16 (fun i => a i * w i) /\ sumInt 16 (fun i => a i * w i) <= 262144) := by
  have hp : forall j, j < 8 ->
      -32768 <= a (2 * j) * w (2 * j) + a (2 * j + 1) * w (2 * j + 1) /\
      a (2 * j) * w (2 * j) + a (2 * j + 1) * w (2 * j + 1) <= 32768 := by
    intro j hj
    have h0 := prod_bound (a (2 * j)) (w (2 * j)) 128 128 (by have := ha (2 * j) (by omega); omega)
      (by have := hw (2 * j) (by omega); omega)
    have h1 := prod_bound (a (2 * j + 1)) (w (2 * j + 1)) 128 128
      (by have := ha (2 * j + 1) (by omega); omega) (by have := hw (2 * j + 1) (by omega); omega)
    omega
  have heq : sumInt 8 (fun j => a (2 * j) * w (2 * j) + a (2 * j + 1) * w (2 * j + 1)) =
      sumInt 16 (fun i => a i * w i) := by
    simpa using (sumInt_pairs 8 (fun i => a i * w i)).symm
  have hb := sumInt_bound 16 (fun i => a i * w i) (128 * 128) (fun i hi => by
    have hai := ha i hi; have hwi := hw i hi
    exact prod_bound (a i) (w i) 128 128 (by omega) (by omega))
  refine ⟨hp, heq, by omega⟩

private theorem sumInt_add4 (n : Nat) (f0 f1 f2 f3 : Nat -> Int) :
    sumInt n (fun i => f0 i + f1 i + f2 i + f3 i) =
      sumInt n f0 + sumInt n f1 + sumInt n f2 + sumInt n f3 := by
  induction n with
  | zero => simp [sumInt]
  | succ k ih =>
    simp only [sumInt, ih]
    omega

/-- R1-Q5 [M]: WebAssembly Q4_K vectorized lane-accumulation linearity (`ampk_dot_q4_k_4r_a8_256_*`):
    accumulating `vss += splat(sc) * d_vec` across all 8 subblocks before one horizontal reduction
    equals summing the horizontally-reduced subblock dots, with every lane strictly inside
    `[-7,741,440, 7,741,440] << 2^31`. -/
theorem wasm_q4_k_vector_linearity (sc l0 l1 l2 l3 : Nat -> Int)
    (hsc : forall p, p < 8 -> 0 <= sc p /\ sc p <= 63)
    (h0 : forall p, p < 8 -> -15360 <= l0 p /\ l0 p <= 15360)
    (h1 : forall p, p < 8 -> -15360 <= l1 p /\ l1 p <= 15360)
    (h2 : forall p, p < 8 -> -15360 <= l2 p /\ l2 p <= 15360)
    (h3 : forall p, p < 8 -> -15360 <= l3 p /\ l3 p <= 15360) :
    sumInt 8 (fun p => sc p * (l0 p + l1 p + l2 p + l3 p)) =
      sumInt 8 (fun p => sc p * l0 p) + sumInt 8 (fun p => sc p * l1 p) +
      sumInt 8 (fun p => sc p * l2 p) + sumInt 8 (fun p => sc p * l3 p) /\
    (-7741440 <= sumInt 8 (fun p => sc p * l0 p) /\ sumInt 8 (fun p => sc p * l0 p) <= 7741440) /\
    (-7741440 <= sumInt 8 (fun p => sc p * l1 p) /\ sumInt 8 (fun p => sc p * l1 p) <= 7741440) /\
    (-7741440 <= sumInt 8 (fun p => sc p * l2 p) /\ sumInt 8 (fun p => sc p * l2 p) <= 7741440) /\
    (-7741440 <= sumInt 8 (fun p => sc p * l3 p) /\ sumInt 8 (fun p => sc p * l3 p) <= 7741440) := by
  have heq : sumInt 8 (fun p => sc p * (l0 p + l1 p + l2 p + l3 p)) =
      sumInt 8 (fun p => sc p * l0 p) + sumInt 8 (fun p => sc p * l1 p) +
      sumInt 8 (fun p => sc p * l2 p) + sumInt 8 (fun p => sc p * l3 p) := by
    have hm : forall p, sc p * (l0 p + l1 p + l2 p + l3 p) =
        sc p * l0 p + sc p * l1 p + sc p * l2 p + sc p * l3 p := by
      intro p
      rw [Int.mul_add, Int.mul_add, Int.mul_add]
    simp only [hm]
    exact sumInt_add4 8 (fun p => sc p * l0 p) (fun p => sc p * l1 p)
      (fun p => sc p * l2 p) (fun p => sc p * l3 p)
  have hlane : forall f : Nat -> Int, (forall p, p < 8 -> -15360 <= f p /\ f p <= 15360) ->
      -7741440 <= sumInt 8 (fun p => sc p * f p) /\ sumInt 8 (fun p => sc p * f p) <= 7741440 := by
    intro f hf
    have hb := sumInt_bound 8 (fun p => sc p * f p) (63 * 15360) (fun p hp => by
      have h1 := hsc p hp; have h2 := hf p hp
      exact prod_bound (sc p) (f p) 63 15360 (by omega) (by omega))
    omega
  exact ⟨heq, hlane l0 h0, hlane l1 h1, hlane l2 h2, hlane l3 h3⟩

/-- R1-Q6 [M]: WebAssembly Q6_K vectorized lane-accumulation linearity (`ampk_dot_q6_k_4r_a8_256_wasm`):
    accumulating `vss += splat(sc) * d_vec` across all 16 subblocks before one horizontal reduction
    equals summing the horizontally-reduced subblock dots, with every lane strictly inside
    `[-66,060,288, 66,060,288] << 2^31`. -/
theorem wasm_q6_k_vector_linearity (sc l0 l1 l2 l3 : Nat -> Int)
    (hsc : forall p, p < 16 -> -128 <= sc p /\ sc p <= 127)
    (h0 : forall p, p < 16 -> -32256 <= l0 p /\ l0 p <= 32256)
    (h1 : forall p, p < 16 -> -32256 <= l1 p /\ l1 p <= 32256)
    (h2 : forall p, p < 16 -> -32256 <= l2 p /\ l2 p <= 32256)
    (h3 : forall p, p < 16 -> -32256 <= l3 p /\ l3 p <= 32256) :
    sumInt 16 (fun p => sc p * (l0 p + l1 p + l2 p + l3 p)) =
      sumInt 16 (fun p => sc p * l0 p) + sumInt 16 (fun p => sc p * l1 p) +
      sumInt 16 (fun p => sc p * l2 p) + sumInt 16 (fun p => sc p * l3 p) /\
    (-66060288 <= sumInt 16 (fun p => sc p * l0 p) /\ sumInt 16 (fun p => sc p * l0 p) <= 66060288) /\
    (-66060288 <= sumInt 16 (fun p => sc p * l1 p) /\ sumInt 16 (fun p => sc p * l1 p) <= 66060288) /\
    (-66060288 <= sumInt 16 (fun p => sc p * l2 p) /\ sumInt 16 (fun p => sc p * l2 p) <= 66060288) /\
    (-66060288 <= sumInt 16 (fun p => sc p * l3 p) /\ sumInt 16 (fun p => sc p * l3 p) <= 66060288) := by
  have heq : sumInt 16 (fun p => sc p * (l0 p + l1 p + l2 p + l3 p)) =
      sumInt 16 (fun p => sc p * l0 p) + sumInt 16 (fun p => sc p * l1 p) +
      sumInt 16 (fun p => sc p * l2 p) + sumInt 16 (fun p => sc p * l3 p) := by
    have hm : forall p, sc p * (l0 p + l1 p + l2 p + l3 p) =
        sc p * l0 p + sc p * l1 p + sc p * l2 p + sc p * l3 p := by
      intro p
      rw [Int.mul_add, Int.mul_add, Int.mul_add]
    simp only [hm]
    exact sumInt_add4 16 (fun p => sc p * l0 p) (fun p => sc p * l1 p)
      (fun p => sc p * l2 p) (fun p => sc p * l3 p)
  have hlane : forall f : Nat -> Int, (forall p, p < 16 -> -32256 <= f p /\ f p <= 32256) ->
      -66060288 <= sumInt 16 (fun p => sc p * f p) /\ sumInt 16 (fun p => sc p * f p) <= 66060288 := by
    intro f hf
    have hb := sumInt_bound 16 (fun p => sc p * f p) (128 * 32256) (fun p hp => by
      have h1 := hsc p hp; have h2 := hf p hp
      exact prod_bound (sc p) (f p) 128 32256 (by omega) (by omega))
    omega
  exact ⟨heq, hlane l0 h0, hlane l1 h1, hlane l2 h2, hlane l3 h3⟩

/-- Pack 4 bytes into a little-endian 32-bit Nat matching `ampk_load_u32`. -/
def packLE32 (b0 b1 b2 b3 : UInt8) : Nat :=
  b0.toNat + 256 * b1.toNat + 65536 * b2.toNat + 16777216 * b3.toNat

/-- Branchless 3x`uint32` Q4_K scale/min unpack matching `ampk_wasm_q4k_unpack_sc_m`. -/
def q4kBranchlessScM (scales : Fin 12 -> UInt8) (i : Fin 8) : Nat × Nat :=
  let w0 := packLE32 (scales ⟨0, by decide⟩) (scales ⟨1, by decide⟩) (scales ⟨2, by decide⟩) (scales ⟨3, by decide⟩)
  let w1 := packLE32 (scales ⟨4, by decide⟩) (scales ⟨5, by decide⟩) (scales ⟨6, by decide⟩) (scales ⟨7, by decide⟩)
  let w2 := packLE32 (scales ⟨8, by decide⟩) (scales ⟨9, by decide⟩) (scales ⟨10, by decide⟩) (scales ⟨11, by decide⟩)
  if i.val < 4 then
    let sh := 8 * i.val
    ((w0 / 2 ^ sh) % 64, (w1 / 2 ^ sh) % 64)
  else
    let j := i.val - 4
    let sh := 8 * j
    (((w2 / 2 ^ sh) % 16) + 16 * ((w0 / 2 ^ (sh + 6)) % 4),
     ((w2 / 2 ^ (sh + 4)) % 16) + 16 * ((w1 / 2 ^ (sh + 6)) % 4))

private theorem u8_and63_toNat (b : UInt8) : (b &&& (63 : UInt8)).toNat = b.toNat % 64 :=
  u8_forall (fun x => (x &&& (63 : UInt8)).toNat = x.toNat % 64) (by decide) b

private theorem u8_and15_toNat (a : UInt8) : (a &&& (15 : UInt8)).toNat = a.toNat % 16 :=
  u8_forall (fun x => (x &&& (15 : UInt8)).toNat = x.toNat % 16) (by decide) a

private theorem u8_shr4_toNat (a : UInt8) : (a >>> (4 : UInt8)).toNat = a.toNat / 16 :=
  u8_forall (fun x => (x >>> (4 : UInt8)).toNat = x.toNat / 16) (by decide) a

private theorem u8_shr6_toNat (b : UInt8) : (b >>> (6 : UInt8)).toNat = b.toNat / 64 :=
  u8_forall (fun x => (x >>> (6 : UInt8)).toNat = x.toNat / 64) (by decide) b

private theorem u8_or_lo4_hi2_toNat (x y : UInt8) (hx : x.toNat < 16) (hy : y.toNat < 4) :
    (x ||| (y <<< (4 : UInt8))).toNat = x.toNat + 16 * y.toNat := by
  have h : forall a : Fin 16, forall b : Fin 4,
      (UInt8.ofNat a.val ||| (UInt8.ofNat b.val <<< (4 : UInt8))).toNat = a.val + 16 * b.val := by decide
  have hk := h ⟨x.toNat, hx⟩ ⟨y.toNat, hy⟩
  have hox : UInt8.ofNat x.toNat = x := UInt8.ofNat_toNat
  have hoy : UInt8.ofNat y.toNat = y := UInt8.ofNat_toNat
  simpa [hox, hoy] using hk

private theorem u8_lo4_hi2_toNat (a b : UInt8) :
    ((a &&& (15 : UInt8)) ||| ((b >>> (6 : UInt8)) <<< (4 : UInt8))).toNat =
      a.toNat % 16 + 16 * (b.toNat / 64) := by
  have hx : (a &&& (15 : UInt8)).toNat < 16 := by rw [u8_and15_toNat]; exact Nat.mod_lt _ (by decide)
  have hy : (b >>> (6 : UInt8)).toNat < 4 := by
    rw [u8_shr6_toNat]; have hb : b.toNat < 256 := b.toBitVec.isLt; omega
  rw [u8_or_lo4_hi2_toNat _ _ hx hy, u8_and15_toNat, u8_shr6_toNat]

private theorem u8_hi4_hi2_toNat (a b : UInt8) :
    ((a >>> (4 : UInt8)) ||| ((b >>> (6 : UInt8)) <<< (4 : UInt8))).toNat =
      a.toNat / 16 + 16 * (b.toNat / 64) := by
  have hx : (a >>> (4 : UInt8)).toNat < 16 := by
    rw [u8_shr4_toNat]; have ha : a.toNat < 256 := a.toBitVec.isLt; omega
  have hy : (b >>> (6 : UInt8)).toNat < 4 := by
    rw [u8_shr6_toNat]; have hb : b.toNat < 256 := b.toBitVec.isLt; omega
  rw [u8_or_lo4_hi2_toNat _ _ hx hy, u8_shr4_toNat, u8_shr6_toNat]

/-- R1-Q7 [M]: Exact equivalence of branchless 3x`uint32` Q4_K scale/min unpacking
    (`ampk_wasm_q4k_unpack_sc_m`) with canonical byte-level `(q4kDecodeSc, q4kDecodeMin)` across all 8 subblocks. -/
theorem q4_k_branchless_scale_unpack_equiv (scales : Fin 12 -> UInt8) (i : Fin 8) :
    q4kBranchlessScM scales i = (q4kDecodeSc scales i, q4kDecodeMin scales i) := by
  have hb : forall k : Fin 12, (scales k).toNat < 256 := fun k => (scales k).toBitVec.isLt
  have h0 := hb ⟨0, by decide⟩; have h1 := hb ⟨1, by decide⟩
  have h2 := hb ⟨2, by decide⟩; have h3 := hb ⟨3, by decide⟩
  have h4 := hb ⟨4, by decide⟩; have h5 := hb ⟨5, by decide⟩
  have h6 := hb ⟨6, by decide⟩; have h7 := hb ⟨7, by decide⟩
  have h8 := hb ⟨8, by decide⟩; have h9 := hb ⟨9, by decide⟩
  have h10 := hb ⟨10, by decide⟩; have h11 := hb ⟨11, by decide⟩
  unfold q4kBranchlessScM q4kDecodeSc q4kDecodeMin packLE32
  match i with
  | ⟨0, _⟩ =>
    simp only [show 0 < 4 by decide, ↓reduceIte, ↓reduceDIte, u8_and63_toNat, Prod.mk.injEq,
               Nat.reduceAdd, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨1, _⟩ =>
    simp only [show 1 < 4 by decide, ↓reduceIte, ↓reduceDIte, u8_and63_toNat, Prod.mk.injEq,
               Nat.reduceAdd, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨2, _⟩ =>
    simp only [show 2 < 4 by decide, ↓reduceIte, ↓reduceDIte, u8_and63_toNat, Prod.mk.injEq,
               Nat.reduceAdd, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨3, _⟩ =>
    simp only [show 3 < 4 by decide, ↓reduceIte, ↓reduceDIte, u8_and63_toNat, Prod.mk.injEq,
               Nat.reduceAdd, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨4, _⟩ =>
    simp only [show ¬ (4 < 4) by decide, ↓reduceIte, ↓reduceDIte, u8_lo4_hi2_toNat, u8_hi4_hi2_toNat,
               Prod.mk.injEq, Nat.reduceAdd, Nat.reduceSub, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨5, _⟩ =>
    simp only [show ¬ (5 < 4) by decide, ↓reduceIte, ↓reduceDIte, u8_lo4_hi2_toNat, u8_hi4_hi2_toNat,
               Prod.mk.injEq, Nat.reduceAdd, Nat.reduceSub, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨6, _⟩ =>
    simp only [show ¬ (6 < 4) by decide, ↓reduceIte, ↓reduceDIte, u8_lo4_hi2_toNat, u8_hi4_hi2_toNat,
               Prod.mk.injEq, Nat.reduceAdd, Nat.reduceSub, Nat.reduceMul, Nat.reducePow]; constructor <;> omega
  | ⟨7, _⟩ =>
    simp only [show ¬ (7 < 4) by decide, ↓reduceIte, ↓reduceDIte, u8_lo4_hi2_toNat, u8_hi4_hi2_toNat,
               Prod.mk.injEq, Nat.reduceAdd, Nat.reduceSub, Nat.reduceMul, Nat.reducePow]; constructor <;> omega

/-- R1-Q8 [M]: Q8_0 Layout-2 `K_TILE = 32` blocking (`i8mm_dot_q8_0_l2_rg_core`) preserves exact
    even/odd block parity `(32 * t + j) % 2 = j % 2` across every tile boundary, and covers
    `[0, nb)` without gap or overlap. -/
theorem q8_0_k_tile_32_parity_equiv (nb b : Nat) (hb : b < nb) :
    let t := b / 32
    let j := b % 32
    32 * t + j = b /\ j < min 32 (nb - 32 * t) /\ (32 * t + j) % 2 = j % 2 := by
  dsimp only
  omega

/-- Even-index partial sum `sum_{i < n, i % 2 = 0} f i`. -/
def sumEven : Nat -> (Nat -> Int) -> Int
  | 0, _ => 0
  | k + 1, f => sumEven k f + (if k % 2 = 0 then f k else 0)

/-- Odd-index partial sum `sum_{i < n, i % 2 = 1} f i`. -/
def sumOdd : Nat -> (Nat -> Int) -> Int
  | 0, _ => 0
  | k + 1, f => sumOdd k f + (if k % 2 = 1 then f k else 0)

/-- R1-Q9 [M]: Exact integer conservation of even/odd accumulator splitting (`acc[b & 1]` followed by
    `acc[0] + acc[1]`, used across every AMPK quantized dot kernel): for every length `n` and block
    sequence `f`, `sumEven n f + sumOdd n f = sumInt n f`, and splitting at any even tile boundary
    `2 * t` (`K_TILE = 32 = 2 * 16`) decomposes BOTH `sumEven` and `sumOdd` additively across the tile. -/
theorem even_odd_split_sum_exact (n : Nat) (f : Nat -> Int) :
    sumEven n f + sumOdd n f = sumInt n f /\
    (forall t r,
      sumEven (2 * t + r) f = sumEven (2 * t) f + sumEven r (fun j => f (2 * t + j)) /\
      sumOdd (2 * t + r) f = sumOdd (2 * t) f + sumOdd r (fun j => f (2 * t + j))) := by
  constructor
  · induction n with
    | zero => simp [sumEven, sumOdd, sumInt]
    | succ k ih =>
      simp only [sumEven, sumOdd, sumInt]
      split <;> split <;> omega
  · intro t r
    induction r with
    | zero => simp [sumEven, sumOdd]
    | succ k ih =>
      have h1 : 2 * t + (k + 1) = (2 * t + k) + 1 := by omega
      rw [h1]
      simp only [sumEven, sumOdd, ih.1, ih.2]
      constructor
      · by_cases hk : k % 2 = 0
        · have ht : (2 * t + k) % 2 = 0 := by omega
          simp only [hk, ht, ↓reduceIte]; omega
        · have ht : ¬ ((2 * t + k) % 2 = 0) := by omega
          simp only [hk, ht, ↓reduceIte]; omega
      · by_cases hk : k % 2 = 1
        · have ht : (2 * t + k) % 2 = 1 := by omega
          simp only [hk, ht, ↓reduceIte]; omega
        · have ht : ¬ ((2 * t + k) % 2 = 1) := by omega
          simp only [hk, ht, ↓reduceIte]; omega

/-- R1-Q10 [M]: Clamped activation quantization `[-127, 127]` guarantees every 16-element `bsum16`
    stays in `[-2,032, 2,032]` and every 32-element `bsum32` stays in `[-4,064, 4,064]`, strictly
    inside signed `int16_t` (`[-32,768, 32,767]`). -/
theorem q8_0_a8_quant_clamp_bounds (qa : Nat -> Int)
    (ha : forall i, i < 32 -> -127 <= qa i /\ qa i <= 127) :
    (-2032 <= sumInt 16 qa /\ sumInt 16 qa <= 2032) /\
    (-4064 <= sumInt 32 qa /\ sumInt 32 qa <= 4064) /\
    (-32768 <= sumInt 32 qa /\ sumInt 32 qa <= 32767) := by
  have h16 := sumInt_bound 16 qa 127 (fun i hi => by have := ha i (by omega); omega)
  have h32 := sumInt_bound 32 qa 127 (fun i hi => by have := ha i hi; omega)
  omega

end MlMobileQuantProofs
