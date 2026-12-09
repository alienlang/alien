/-
  MlMobileQuantProofs.lean -- Wave 1 quantization integer-arithmetic bounds and Q4_0 XOR identity
  (docs/ALIEN-ML-MOBILE-DESIGN.md, Section 5.4, Section 5.5, Section 10.1 and Appendix B1 to B4).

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

end MlMobileQuantProofs
