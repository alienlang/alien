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

end MlMobileQuantProofs
