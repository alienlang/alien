-- @alien-proof: design-spec
import Init

/-! Reference-model formal proofs for FIPS 205 SLH-DSA (`lib/crypto_slhdsa*.aln`),
    Init-only Lean 4 (zero sorry, zero axioms, zero native_decide).
    Covers:
      1. Parameter Table Completeness across all 12 FIPS 205 Table 2 sets.
      2. 32-byte ADRS and 22-byte ADRS^c injectivity, domain separation (types 0..6),
         and setTypeAndClear zeroing.
      3. MSB-first big-endian base_2b bit-stream semantics, digit bounds, fixnum safety
         (total < 2^22 < 2^60), and WOTS+ checksum exactness.
      4. Split-64 TreeIdx pre-masked shift fixnum refinement (< 2^32 < 2^60) and
         exact 64-bit unsigned div/mod equivalence.
      5. Iterative TreeHash strictly-decreasing stack invariant, height bound (<= z + 1),
         and 2^z-leaf root termination.
      6. Pure (0x00) vs Pre-Hash (0x01) domain disjointness and >= 8n-bit pre-hash strength. -/

namespace SlhDsa

-- ============================================================================
-- 1. FIPS 205 Table 2 Parameter Set Completeness (all 12 standardized sets)
-- ============================================================================

inductive ParamSet where
  | sha2_128s | sha2_128f | sha2_192s | sha2_192f | sha2_256s | sha2_256f
  | shake_128s | shake_128f | shake_192s | shake_192f | shake_256s | shake_256f
  deriving DecidableEq, Repr

structure Params where
  n : Nat
  h : Nat
  d : Nat
  hp : Nat
  a : Nat
  k : Nat
  len1 : Nat
  len2 : Nat
  wotsLen : Nat
  m : Nat
  pkBytes : Nat
  skBytes : Nat
  sigBytes : Nat
  deriving DecidableEq, Repr

def getParams : ParamSet → Params
  | .sha2_128s  | .shake_128s => ⟨16, 63,  7, 9, 12, 14, 32, 3, 35, 30, 32,  64,  7856⟩
  | .sha2_128f  | .shake_128f => ⟨16, 66, 22, 3,  6, 33, 32, 3, 35, 34, 32,  64, 17088⟩
  | .sha2_192s  | .shake_192s => ⟨24, 63,  7, 9, 14, 17, 48, 3, 51, 39, 48,  96, 16224⟩
  | .sha2_192f  | .shake_192f => ⟨24, 66, 22, 3,  8, 33, 48, 3, 51, 42, 48,  96, 35664⟩
  | .sha2_256s  | .shake_256s => ⟨32, 64,  8, 8, 14, 22, 64, 3, 67, 47, 64, 128, 29792⟩
  | .sha2_256f  | .shake_256f => ⟨32, 68, 17, 4,  9, 35, 64, 3, 67, 49, 64, 128, 49856⟩

def ceilDiv8 (x : Nat) : Nat := (x + 7) / 8

def paramsValid (pr : Params) : Bool :=
  pr.h == pr.d * pr.hp &&
  pr.len1 == 2 * pr.n &&
  pr.len2 == 3 &&
  pr.wotsLen == pr.len1 + pr.len2 &&
  pr.m == ceilDiv8 (pr.k * pr.a) + ceilDiv8 (pr.h - pr.hp) + ceilDiv8 pr.hp &&
  pr.pkBytes == 2 * pr.n &&
  pr.skBytes == 4 * pr.n &&
  pr.sigBytes == (1 + pr.k * (1 + pr.a) + pr.h + pr.d * pr.wotsLen) * pr.n &&
  pr.d < 256 &&
  pr.h - pr.hp ≤ 64 &&
  1 ≤ pr.hp && pr.hp ≤ 9 &&
  6 ≤ pr.a && pr.a ≤ 14

theorem all_12_params_valid (p : ParamSet) : paramsValid (getParams p) = true := by
  cases p <;> decide

theorem all_12_params_bounds (p : ParamSet) :
    let pr := getParams p
    pr.h = pr.d * pr.hp ∧ pr.d < 256 ∧ pr.h - pr.hp ≤ 64 ∧ pr.hp ≤ 9 ∧ pr.a ≤ 14 := by
  cases p <;> decide

-- ============================================================================
-- 2. 32-byte ADRS and 22-byte ADRS^c Injectivity & Domain Separation
-- ============================================================================

def be32Bytes (x : Nat) : List Nat :=
  [(x / 16777216) % 256, (x / 65536) % 256, (x / 256) % 256, x % 256]

theorem be32Bytes_inj (a b : Nat) (ha : a < 4294967296) (hb : b < 4294967296)
    (heq : be32Bytes a = be32Bytes b) : a = b := by
  unfold be32Bytes at heq
  simp only [List.cons.injEq, and_true] at heq
  omega

def encodeAdrs (layer thi tlo typ w0 w1 w2 : Nat) : List Nat :=
  be32Bytes layer ++ be32Bytes 0 ++ be32Bytes thi ++ be32Bytes tlo ++
  be32Bytes typ ++ be32Bytes w0 ++ be32Bytes w1 ++ be32Bytes w2

def encodeAdrsC (layer thi tlo typ w0 w1 w2 : Nat) : List Nat :=
  [layer % 256] ++ be32Bytes thi ++ be32Bytes tlo ++ [typ % 256] ++
  be32Bytes w0 ++ be32Bytes w1 ++ be32Bytes w2

theorem encodeAdrs_len (layer thi tlo typ w0 w1 w2 : Nat) :
    (encodeAdrs layer thi tlo typ w0 w1 w2).length = 32 := by
  simp [encodeAdrs, be32Bytes]

theorem encodeAdrsC_len (layer thi tlo typ w0 w1 w2 : Nat) :
    (encodeAdrsC layer thi tlo typ w0 w1 w2).length = 22 := by
  simp [encodeAdrsC, be32Bytes]

theorem encodeAdrs_injective
    (l1 hi1 lo1 t1 a1 b1 c1 l2 hi2 lo2 t2 a2 b2 c2 : Nat)
    (hl1 : l1 < 256) (hhi1 : hi1 < 4294967296) (hlo1 : lo1 < 4294967296) (ht1 : t1 < 7)
    (ha1 : a1 < 4294967296) (hb1 : b1 < 4294967296) (hc1 : c1 < 4294967296)
    (hl2 : l2 < 256) (hhi2 : hi2 < 4294967296) (hlo2 : lo2 < 4294967296) (ht2 : t2 < 7)
    (ha2 : a2 < 4294967296) (hb2 : b2 < 4294967296) (hc2 : c2 < 4294967296)
    (heq : encodeAdrs l1 hi1 lo1 t1 a1 b1 c1 = encodeAdrs l2 hi2 lo2 t2 a2 b2 c2) :
    l1 = l2 ∧ hi1 = hi2 ∧ lo1 = lo2 ∧ t1 = t2 ∧ a1 = a2 ∧ b1 = b2 ∧ c1 = c2 := by
  unfold encodeAdrs be32Bytes at heq
  simp only [List.cons_append, List.nil_append, List.cons.injEq, and_true] at heq
  omega

theorem encodeAdrsC_injective
    (l1 hi1 lo1 t1 a1 b1 c1 l2 hi2 lo2 t2 a2 b2 c2 : Nat)
    (hl1 : l1 < 256) (hhi1 : hi1 < 4294967296) (hlo1 : lo1 < 4294967296) (ht1 : t1 < 7)
    (ha1 : a1 < 4294967296) (hb1 : b1 < 4294967296) (hc1 : c1 < 4294967296)
    (hl2 : l2 < 256) (hhi2 : hi2 < 4294967296) (hlo2 : lo2 < 4294967296) (ht2 : t2 < 7)
    (ha2 : a2 < 4294967296) (hb2 : b2 < 4294967296) (hc2 : c2 < 4294967296)
    (heq : encodeAdrsC l1 hi1 lo1 t1 a1 b1 c1 = encodeAdrsC l2 hi2 lo2 t2 a2 b2 c2) :
    l1 = l2 ∧ hi1 = hi2 ∧ lo1 = lo2 ∧ t1 = t2 ∧ a1 = a2 ∧ b1 = b2 ∧ c1 = c2 := by
  unfold encodeAdrsC be32Bytes at heq
  simp only [List.cons_append, List.nil_append, List.cons.injEq, and_true] at heq
  omega

theorem adrs_type_domain_disjoint
    (l1 hi1 lo1 t1 a1 b1 c1 l2 hi2 lo2 t2 a2 b2 c2 : Nat)
    (ht1 : t1 < 7) (ht2 : t2 < 7) (hne : t1 ≠ t2) :
    encodeAdrs l1 hi1 lo1 t1 a1 b1 c1 ≠ encodeAdrs l2 hi2 lo2 t2 a2 b2 c2 ∧
    encodeAdrsC l1 hi1 lo1 t1 a1 b1 c1 ≠ encodeAdrsC l2 hi2 lo2 t2 a2 b2 c2 := by
  constructor <;> intro heq
  · unfold encodeAdrs be32Bytes at heq
    simp only [List.cons_append, List.nil_append, List.cons.injEq, and_true] at heq
    omega
  · unfold encodeAdrsC be32Bytes at heq
    simp only [List.cons_append, List.nil_append, List.cons.injEq, and_true] at heq
    omega

def setTypeAndClear (layer thi tlo newTyp : Nat) : List Nat :=
  encodeAdrs layer thi tlo newTyp 0 0 0

theorem setTypeAndClear_trailing_zeros (layer thi tlo newTyp : Nat) :
    (setTypeAndClear layer thi tlo newTyp).drop 20 = List.replicate 12 0 := by
  simp [setTypeAndClear, encodeAdrs, be32Bytes, List.replicate]

-- ============================================================================
-- 3. MSB-First base_2b Bit-Stream Semantics, Fixnum Safety & WOTS+ Checksum
-- ============================================================================

/-- Big-endian bit list of a single byte (8 bits, MSB first). -/
def byteBitsBE (x : Nat) : List Nat :=
  [(x / 128) % 2, (x / 64) % 2, (x / 32) % 2, (x / 16) % 2,
   (x / 8) % 2, (x / 4) % 2, (x / 2) % 2, x % 2]

/-- Big-endian bit stream of a byte list. -/
def bytesToBitsBE : List Nat → List Nat
  | [] => []
  | x :: xs => byteBitsBE x ++ bytesToBitsBE xs

/-- Value of a big-endian bit list. -/
def bitsValBE : List Nat → Nat
  | [] => 0
  | b :: bs => b * 2 ^ bs.length + bitsValBE bs

/-- Slice `outLen` contiguous `b`-bit MSB-first digits directly from a bit stream. -/
def sliceDigitsBE (bits : List Nat) (b : Nat) : Nat → List Nat
  | 0 => []
  | n + 1 => bitsValBE (bits.take b) :: sliceDigitsBE (bits.drop b) b n

/-- Masked iterative FIPS 205 Algorithm 4 `base_2b` matching `lib/crypto_slhdsa_hash.aln`. -/
def base2bAux (xs : List Nat) (b : Nat) (total bits : Nat) : Nat → List Nat
  | 0 => []
  | n + 1 =>
    if bits < b then
      match xs with
      | [] => []
      | byteVal :: rest =>
        base2bAux rest b (total * 256 + byteVal % 256) (bits + 8) (n + 1)
    else
      let bits2 := bits - b
      let digit := (total / 2 ^ bits2) % 2 ^ b
      let remTot := total % 2 ^ bits2
      digit :: base2bAux xs b remTot bits2 n
termination_by n => (n, xs.length)

def base2b (xs : List Nat) (b outLen : Nat) : List Nat :=
  base2bAux xs b 0 0 outLen

/-- Concrete MSB-first check from Design §2.5: `base_2b([0x80, 0x00], 14, 1) = [8192]`. -/
theorem base2b_msb_first_example :
    base2b [128, 0] 14 1 = [8192] ∧
    sliceDigitsBE (bytesToBitsBE [128, 0]) 14 1 = [8192] := by
  constructor
  · unfold base2b
    rw [base2bAux]; simp only [show (0 : Nat) < 14 by decide, ↓reduceIte]
    rw [base2bAux]; simp only [show (8 : Nat) < 14 by decide, ↓reduceIte]
    rw [base2bAux]; simp only [show ¬((16 : Nat) < 14) by decide, ↓reduceIte]
    rw [base2bAux]
  · decide

private theorem bitsValBE_append (u v : List Nat) :
    bitsValBE (u ++ v) = bitsValBE u * 2 ^ v.length + bitsValBE v := by
  induction u with
  | nil => simp [bitsValBE]
  | cons b bs ih =>
    simp only [List.cons_append, bitsValBE, List.length_append, ih, Nat.pow_add]
    have hmul : b * (2 ^ bs.length * 2 ^ v.length) = (b * 2 ^ bs.length) * 2 ^ v.length :=
      (Nat.mul_assoc b (2 ^ bs.length) (2 ^ v.length)).symm
    rw [hmul, ← Nat.add_assoc, ← Nat.add_mul]

private theorem bitsValBE_lt (u : List Nat) (hu : ∀ x ∈ u, x < 2) :
    bitsValBE u < 2 ^ u.length := by
  induction u with
  | nil => simp [bitsValBE]
  | cons b bs ih =>
    have hb : b < 2 := hu b (List.mem_cons_self ..)
    have hbs : bitsValBE bs < 2 ^ bs.length :=
      ih (fun x hx => hu x (List.mem_cons_of_mem b hx))
    have hmul : b * 2 ^ bs.length ≤ 2 ^ bs.length := by
      have := Nat.mul_le_mul_right (2 ^ bs.length) (show b ≤ 1 by omega)
      simpa using this
    simp only [bitsValBE, List.length_cons, Nat.pow_succ]
    omega

private theorem byteBitsBE_val (x : Nat) : bitsValBE (byteBitsBE x) = x % 256 := by
  simp only [byteBitsBE, bitsValBE, List.length_cons, List.length_nil]
  omega

private theorem byteBitsBE_lt2 (x : Nat) : ∀ bit ∈ byteBitsBE x, bit < 2 := by
  intro bit hmem
  unfold byteBitsBE at hmem
  simp only [List.mem_cons, List.not_mem_nil, or_false] at hmem
  rcases hmem with rfl | rfl | rfl | rfl | rfl | rfl | rfl | rfl <;> omega

private theorem bytesToBitsBE_lt2 (xs : List Nat) : ∀ bit ∈ bytesToBitsBE xs, bit < 2 := by
  induction xs with
  | nil => intro _ h; simp [bytesToBitsBE] at h
  | cons x rest ih =>
    intro bit h
    simp only [bytesToBitsBE, List.mem_append] at h
    rcases h with h1 | h2
    · exact byteBitsBE_lt2 x bit h1
    · exact ih bit h2

private theorem bitsValBE_take_drop (u : List Nat) (b : Nat) (hb : b ≤ u.length)
    (hu : ∀ x ∈ u, x < 2) :
    bitsValBE (u.take b) = (bitsValBE u / 2 ^ (u.length - b)) % 2 ^ b ∧
    bitsValBE (u.drop b) = bitsValBE u % 2 ^ (u.length - b) := by
  have hsplit : u.take b ++ u.drop b = u := List.take_append_drop b u
  have hval : bitsValBE u = bitsValBE (u.take b) * 2 ^ (u.drop b).length + bitsValBE (u.drop b) := by
    rw [← bitsValBE_append, hsplit]
  have hlen_d : (u.drop b).length = u.length - b := List.length_drop ..
  have hlen_t : (u.take b).length = b := by simp [List.length_take, Nat.min_eq_left hb]
  have hlt_d : bitsValBE (u.drop b) < 2 ^ (u.length - b) := by
    rw [← hlen_d]
    exact bitsValBE_lt _ (fun x hx => hu x (List.mem_of_mem_drop hx))
  have hlt_t : bitsValBE (u.take b) < 2 ^ b := by
    simpa [hlen_t] using bitsValBE_lt (u.take b) (fun x hx => hu x (List.mem_of_mem_take hx))
  have hpos : 0 < 2 ^ (u.length - b) := Nat.pow_pos (by omega)
  rw [hlen_d] at hval
  have hdiv : bitsValBE u / 2 ^ (u.length - b) = bitsValBE (u.take b) := by
    rw [hval, Nat.add_comm, Nat.add_mul_div_right _ _ hpos, Nat.div_eq_of_lt hlt_d, Nat.zero_add]
  have hmod : bitsValBE u % 2 ^ (u.length - b) = bitsValBE (u.drop b) := by
    rw [hval, Nat.add_comm, Nat.add_mul_mod_self_right, Nat.mod_eq_of_lt hlt_d]
  exact ⟨by rw [hdiv, Nat.mod_eq_of_lt hlt_t], hmod.symm⟩

private theorem base2bAux_eq_slice (xs : List Nat) (b : Nat) (acc : List Nat) (outLen : Nat)
    (hacc : ∀ bit ∈ acc, bit < 2)
    (hsuff : outLen * b ≤ acc.length + 8 * xs.length) :
    base2bAux xs b (bitsValBE acc) acc.length outLen =
      sliceDigitsBE (acc ++ bytesToBitsBE xs) b outLen := by
  induction outLen generalizing xs acc with
  | zero => simp [base2bAux, sliceDigitsBE]
  | succ n ih_n =>
    induction xs generalizing acc with
    | nil =>
      have hge : b ≤ acc.length := by
        simp only [List.length_nil, Nat.mul_zero, Nat.add_zero, Nat.succ_mul] at hsuff
        omega
      have hnotlt : ¬ (acc.length < b) := Nat.not_lt.mpr hge
      rw [base2bAux]
      simp only [hnotlt, ↓reduceIte, bytesToBitsBE, List.append_nil, sliceDigitsBE]
      have htd := bitsValBE_take_drop acc b hge hacc
      rw [← htd.1, ← htd.2]
      congr 1
      have hlen_d : (acc.drop b).length = acc.length - b := List.length_drop ..
      rw [← hlen_d]
      simpa [bytesToBitsBE] using ih_n [] (acc.drop b) (fun x hx => hacc x (List.mem_of_mem_drop hx)) (by
        rw [hlen_d]
        simp only [List.length_nil, Nat.mul_zero, Nat.add_zero, Nat.succ_mul] at hsuff ⊢
        omega)
    | cons byteVal rest ih_xs =>
      by_cases hlt : acc.length < b
      · rw [base2bAux]
        simp only [hlt, ↓reduceIte]
        have hcat_val : bitsValBE (acc ++ byteBitsBE byteVal) =
            bitsValBE acc * 256 + byteVal % 256 := by
          rw [bitsValBE_append, byteBitsBE_val]
          have hlen8 : (byteBitsBE byteVal).length = 8 := by simp [byteBitsBE]
          rw [hlen8]
        have hcat_len : (acc ++ byteBitsBE byteVal).length = acc.length + 8 := by
          simp [byteBitsBE]
        have hcat_lt2 : ∀ bit ∈ acc ++ byteBitsBE byteVal, bit < 2 := by
          intro bit hmem
          rcases List.mem_append.mp hmem with h1 | h2
          · exact hacc bit h1
          · exact byteBitsBE_lt2 byteVal bit h2
        rw [← hcat_val, ← hcat_len]
        have heq := ih_xs (acc ++ byteBitsBE byteVal) hcat_lt2 (by
          rw [hcat_len]
          simp only [List.length_cons] at hsuff
          omega)
        simpa [bytesToBitsBE, List.append_assoc] using heq
      · have hge : b ≤ acc.length := Nat.le_of_not_lt hlt
        rw [base2bAux]
        simp only [hlt, ↓reduceIte, sliceDigitsBE]
        have htd := bitsValBE_take_drop acc b hge hacc
        have htake : (acc ++ bytesToBitsBE (byteVal :: rest)).take b = acc.take b := by
          rw [List.take_append_of_le_length hge]
        have hdrop : (acc ++ bytesToBitsBE (byteVal :: rest)).drop b =
            acc.drop b ++ bytesToBitsBE (byteVal :: rest) := by
          rw [List.drop_append_of_le_length hge]
        rw [htake, hdrop, ← htd.1, ← htd.2]
        congr 1
        have hlen_d : (acc.drop b).length = acc.length - b := List.length_drop ..
        rw [← hlen_d]
        apply ih_n (byteVal :: rest) (acc.drop b) (fun x hx => hacc x (List.mem_of_mem_drop hx))
        rw [hlen_d]
        simp only [Nat.succ_mul] at hsuff
        omega

/-- Full big-endian bit-stream equivalence of `base2b`. -/
theorem base2b_eq_sliceDigitsBE (xs : List Nat) (b outLen : Nat)
    (hsuff : outLen * b ≤ 8 * xs.length) :
    base2b xs b outLen = sliceDigitsBE (bytesToBitsBE xs) b outLen := by
  have h := base2bAux_eq_slice xs b [] outLen (by intro _ h; simp at h) (by simpa using hsuff)
  simpa [base2b, bitsValBE] using h

/-- Fixnum safety of masked `base_2b`: for `1 <= b <= 14`, every masked accumulator stays `< 2^22 < 2^60`. -/
theorem base2b_fixnum_safe (b bits total byteVal : Nat)
    (hb1 : 1 ≤ b) (hb14 : b ≤ 14) (hbits : bits < b)
    (htot : total < 2 ^ bits) (hbyte : byteVal < 256) :
    total * 256 + byteVal < 2 ^ (bits + 8) ∧
    2 ^ (bits + 8) ≤ 2 ^ 22 ∧
    (2 ^ 22 : Nat) < 2 ^ 60 := by
  have h1 : total * 256 + byteVal < 2 ^ (bits + 8) := by
    rw [Nat.pow_add]
    have h256 : (2 ^ 8 : Nat) = 256 := by decide
    rw [h256]
    omega
  have h2 : 2 ^ (bits + 8) ≤ 2 ^ 22 := Nat.pow_le_pow_right (by omega) (by omega)
  exact ⟨h1, h2, by decide⟩

/-- WOTS+ checksum bound and 3-nibble big-endian exactness for `len1 in {32, 48, 64}`. -/
theorem wots_checksum_exact (len1 csum : Nat)
    (hlen : len1 = 32 ∨ len1 = 48 ∨ len1 = 64) (hcsum : csum ≤ 15 * len1) :
    csum ≤ 960 ∧ csum * 16 < 65536 ∧
    base2b [(csum * 16) / 256, (csum * 16) % 256] 4 3 =
      [(csum / 256) % 16, (csum / 16) % 16, csum % 16] := by
  have h960 : csum ≤ 960 := by omega
  refine ⟨h960, by omega, ?_⟩
  unfold base2b
  rw [base2bAux]; simp only [show (0 : Nat) < 4 by decide, ↓reduceIte]
  rw [base2bAux]; simp only [show ¬((8 : Nat) < 4) by decide, ↓reduceIte]
  rw [base2bAux]; simp only [show ¬((4 : Nat) < 4) by decide, ↓reduceIte]
  rw [base2bAux]; simp only [show (0 : Nat) < 4 by decide, ↓reduceIte]
  rw [base2bAux]; simp only [show ¬((8 : Nat) < 4) by decide, ↓reduceIte]
  rw [base2bAux]
  simp only [List.cons.injEq, and_true]
  omega

-- ============================================================================
-- 4. Split-64 TreeIdx Pre-Masked Shift Fixnum Refinement (< 2^32 < 2^60)
-- ============================================================================

def treeIdxStepLeaf (lo hp : Nat) : Nat := lo % (2 ^ hp)

def treeIdxStepNextLo (hi lo hp : Nat) : Nat :=
  (lo / (2 ^ hp)) + (hi % (2 ^ hp)) * (2 ^ (32 - hp))

def treeIdxStepNextHi (hi hp : Nat) : Nat := hi / (2 ^ hp)

theorem treeIdx_step_exact_and_fixnum_safe (hi lo hp : Nat)
    (hhi : hi < 4294967296) (hlo : lo < 4294967296) (hhp1 : 1 ≤ hp) (hhp31 : hp ≤ 31) :
    treeIdxStepLeaf lo hp < 4294967296 ∧
    treeIdxStepNextLo hi lo hp < 4294967296 ∧
    treeIdxStepNextHi hi hp < 4294967296 ∧
    (4294967296 : Nat) < 1152921504606846976 ∧
    (treeIdxStepNextHi hi hp * 4294967296 + treeIdxStepNextLo hi lo hp) * (2 ^ hp) +
      treeIdxStepLeaf lo hp = hi * 4294967296 + lo := by
  have hp_pos : 0 < 2 ^ hp := Nat.pow_pos (by omega)
  have h32 : (2 ^ (32 - hp)) * (2 ^ hp) = 4294967296 := by
    rw [← Nat.pow_add, Nat.sub_add_cancel (by omega)]
  have hleaf_lt : lo % 2 ^ hp < 2 ^ hp := Nat.mod_lt lo hp_pos
  have hhi_mod_lt : hi % 2 ^ hp < 2 ^ hp := Nat.mod_lt hi hp_pos
  have hpow_le : 2 ^ hp ≤ 4294967296 := by
    have : 2 ^ hp ≤ 2 ^ 32 := Nat.pow_le_pow_right (by omega) (by omega)
    simpa using this
  have hlo_div_lt : lo / 2 ^ hp < 2 ^ (32 - hp) := by
    rw [Nat.div_lt_iff_lt_mul hp_pos, h32]
    exact hlo
  have hnextlo_lt : treeIdxStepNextLo hi lo hp < 4294967296 := by
    unfold treeIdxStepNextLo
    have hmul_le : (hi % 2 ^ hp) * 2 ^ (32 - hp) ≤ (2 ^ hp - 1) * 2 ^ (32 - hp) :=
      Nat.mul_le_mul_right _ (by omega)
    have hsum : (2 ^ hp - 1) * 2 ^ (32 - hp) + 2 ^ (32 - hp) = 4294967296 := by
      have : (2 ^ hp - 1) * 2 ^ (32 - hp) + 1 * 2 ^ (32 - hp) = (2 ^ hp) * 2 ^ (32 - hp) := by
        rw [← Nat.add_mul, Nat.sub_add_cancel (by omega)]
      rw [Nat.one_mul] at this
      rw [this, Nat.mul_comm, h32]
    omega
  have hnexthi_lt : treeIdxStepNextHi hi hp < 4294967296 := by
    unfold treeIdxStepNextHi
    exact Nat.lt_of_le_of_lt (Nat.div_le_self hi (2 ^ hp)) hhi
  refine ⟨Nat.lt_of_lt_of_le hleaf_lt hpow_le, hnextlo_lt, hnexthi_lt, by decide, ?_⟩
  unfold treeIdxStepNextHi treeIdxStepNextLo treeIdxStepLeaf
  have hlo_eq : (lo / 2 ^ hp) * 2 ^ hp + lo % 2 ^ hp = lo := by
    rw [Nat.mul_comm]; exact Nat.div_add_mod lo (2 ^ hp)
  have hhi_eq : (hi / 2 ^ hp) * 2 ^ hp + hi % 2 ^ hp = hi := by
    rw [Nat.mul_comm]; exact Nat.div_add_mod hi (2 ^ hp)
  have h1 : (hi / 2 ^ hp * 4294967296 + (lo / 2 ^ hp + hi % 2 ^ hp * 2 ^ (32 - hp))) * 2 ^ hp +
      lo % 2 ^ hp =
      (hi / 2 ^ hp * 2 ^ hp) * 4294967296 + (hi % 2 ^ hp) * (2 ^ (32 - hp) * 2 ^ hp) +
      ((lo / 2 ^ hp) * 2 ^ hp + lo % 2 ^ hp) := by
    simp only [Nat.add_mul, Nat.mul_assoc]
    have hc : 4294967296 * 2 ^ hp = 2 ^ hp * 4294967296 := Nat.mul_comm _ _
    rw [hc]
    omega
  rw [h1, h32, hlo_eq, ← Nat.add_mul, hhi_eq]

-- ============================================================================
-- 5. Iterative TreeHash Stack-Height Bound and 2^z-Leaf Termination
-- ============================================================================

/-- Push height `h` onto a TreeHash stack, merging equal adjacent heights. -/
def thPush : Nat → List Nat → List Nat
  | h, [] => [h]
  | h, top :: rest =>
    if h == top then thPush (h + 1) rest
    else h :: top :: rest

/-- Feed `count` leaves of height `0` into TreeHash stack `stk`. -/
def thFeed (stk : List Nat) : Nat → List Nat
  | 0 => stk
  | n + 1 => thFeed (thPush 0 stk) n

/-- Strictly ascending from top of stack (`head < next < ...`), bounded above by `z`. -/
def strictlyAscBelow (bound : Nat) : List Nat → Prop
  | [] => True
  | [x] => x ≤ bound
  | x :: y :: rest => x < y ∧ strictlyAscBelow bound (y :: rest)

private theorem strictlyAscBelow_len (bound : Nat) (stk : List Nat)
    (h : strictlyAscBelow bound stk) : stk.length ≤ bound + 1 := by
  induction stk generalizing bound with
  | nil => simp
  | cons x rest ih =>
    cases rest with
    | nil => simp
    | cons y ys =>
      have h1 : x < y := h.1
      have h2 : strictlyAscBelow bound (y :: ys) := h.2
      have htop : ∀ u b, strictlyAscBelow b u → match u with | [] => True | a :: _ => a ≤ b := by
        intro u b hu
        induction u with
        | nil => trivial
        | cons a us ihu =>
          cases us with
          | nil => exact hu
          | cons c cs => exact Nat.le_of_lt (Nat.lt_of_lt_of_le hu.1 (ihu hu.2))
      have hlen_sub : ∀ u b a, strictlyAscBelow b (a :: u) → (a :: u).length + a ≤ b + 1 := by
        intro u
        induction u with
        | nil => intro b a ha; simp [strictlyAscBelow] at ha ⊢; omega
        | cons c cs ihc =>
          intro b a ha
          have hsub := ihc b c ha.2
          simp only [List.length_cons] at hsub ⊢
          have := ha.1
          omega
      have := hlen_sub (y :: ys) bound x h
      omega

-- Clean general lemma: feeding 2^z leaves of height 0 onto ANY stack with top >= z equals `thPush z stk`.
private theorem thFeed_pow2_eq_push (z : Nat) (stk : List Nat)
    (hge : match stk with | [] => True | top :: _ => z ≤ top) :
    thFeed stk (2 ^ z) = thPush z stk := by
  induction z generalizing stk with
  | zero => simp [thFeed]
  | succ k ih =>
    have hadd : ∀ s m n, thFeed s (m + n) = thFeed (thFeed s m) n := by
      intro s m n
      induction m generalizing s with
      | zero => simp [thFeed]
      | succ m' ihm => rw [Nat.succ_add]; exact ihm (thPush 0 s)
    have hsplit : 2 ^ (k + 1) = 2 ^ k + 2 ^ k := by rw [Nat.pow_succ]; omega
    rw [hsplit, hadd]
    have hstep1 : thFeed stk (2 ^ k) = k :: stk := by
      rw [ih stk (by cases stk <;> simp_all <;> omega)]
      cases stk with
      | nil => rfl
      | cons top rest =>
        have hne : (k == top) = false := by simp; omega
        simp [thPush, hne]
    rw [hstep1, ih (k :: stk) (by simp)]
    simp [thPush]

/-- Iterative TreeHash over `2^z` leaves terminates with the single root `[z]`. -/
theorem treehash_terminates_single_root (z : Nat) : thFeed [] (2 ^ z) = [z] := by
  rw [thFeed_pow2_eq_push z [] trivial]
  rfl

/-- Weight (total leaves represented) of a TreeHash stack. -/
private def thWeight : List Nat → Nat
  | [] => 0
  | h :: rest => 2 ^ h + thWeight rest

private theorem thPush_weight (h : Nat) (stk : List Nat) :
    thWeight (thPush h stk) = 2 ^ h + thWeight stk := by
  induction stk generalizing h with
  | nil => simp [thPush, thWeight]
  | cons top rest ih =>
    unfold thPush
    split
    · next heq =>
      have htop : h = top := beq_iff_eq.mp heq
      rw [ih (h + 1), htop, thWeight, Nat.pow_succ]
      omega
    · simp [thWeight]

private theorem thFeed_weight (stk : List Nat) (n : Nat) :
    thWeight (thFeed stk n) = thWeight stk + n := by
  induction n generalizing stk with
  | zero => simp [thFeed]
  | succ k ih =>
    simp only [thFeed]
    rw [ih (thPush 0 stk), thPush_weight]
    simp; omega

private def strictlyAsc : List Nat → Prop
  | [] => True
  | [_] => True
  | x :: y :: rest => x < y ∧ strictlyAsc (y :: rest)

private theorem thPush_strictlyAsc (h : Nat) (stk : List Nat)
    (hasc : strictlyAsc stk)
    (hle : match stk with | [] => True | top :: _ => h ≤ top) :
    strictlyAsc (thPush h stk) := by
  induction stk generalizing h with
  | nil => simp [thPush, strictlyAsc]
  | cons top rest ih =>
    unfold thPush
    split
    · next heq =>
      have htop : h = top := beq_iff_eq.mp heq
      cases rest with
      | nil => simp [thPush, strictlyAsc]
      | cons y ys =>
        have hlt : top < y := hasc.1
        exact ih (h + 1) hasc.2 (by dsimp; omega)
    · next hne =>
      have hneq : h ≠ top := by
        intro heq; exact hne (beq_iff_eq.mpr heq)
      have hlt : h < top := Nat.lt_of_le_of_ne hle hneq
      exact ⟨hlt, hasc⟩

private theorem thFeed_strictlyAsc (n : Nat) (stk : List Nat) (hasc : strictlyAsc stk) :
    strictlyAsc (thFeed stk n) := by
  induction n generalizing stk with
  | zero => exact hasc
  | succ k ih =>
    simp only [thFeed]
    exact ih (thPush 0 stk) (thPush_strictlyAsc 0 stk hasc (by cases stk <;> simp))

private theorem pow2_le_imp_le (x z : Nat) (h : 2 ^ x ≤ 2 ^ z) : x ≤ z := by
  by_cases hle : x ≤ z
  · exact hle
  · have hgt : z < x := by omega
    have hpow : 2 ^ z < 2 ^ x := Nat.pow_lt_pow_right (by omega) hgt
    omega

private theorem strictlyAsc_weight_to_below (z : Nat) (stk : List Nat)
    (hasc : strictlyAsc stk) (hw : thWeight stk ≤ 2 ^ z) :
    strictlyAscBelow z stk := by
  induction stk with
  | nil => trivial
  | cons x rest ih =>
    cases rest with
    | nil =>
      simp only [thWeight, Nat.add_zero] at hw
      exact pow2_le_imp_le x z hw
    | cons y ys =>
      have hw' : 2 ^ x + thWeight (y :: ys) ≤ 2 ^ z := hw
      exact ⟨hasc.1, ih hasc.2 (Nat.le_of_add_left_le hw')⟩

/-- End-to-end TreeHash invariant: feeding any `n <= 2^z` leaves preserves `strictlyAscBelow z`. -/
theorem treehash_invariant_preserved (z n : Nat) (hn : n ≤ 2 ^ z) :
    strictlyAscBelow z (thFeed [] n) := by
  have hasc : strictlyAsc (thFeed [] n) := thFeed_strictlyAsc n [] trivial
  have hw : thWeight (thFeed [] n) ≤ 2 ^ z := by
    rw [thFeed_weight]; simp [thWeight]; exact hn
  exact strictlyAsc_weight_to_below z (thFeed [] n) hasc hw

/-- Stack-height invariant: `strictlyAscBelow z` implies `stk.length <= z + 1` (XMSS <= 10, FORS <= 15). -/
theorem treehash_stack_bound (z : Nat) (stk : List Nat) (h : strictlyAscBelow z stk) :
    stk.length ≤ z + 1 :=
  strictlyAscBelow_len z stk h

/-- End-to-end stack-depth bound: feeding any `n <= 2^z` leaves keeps stack length `<= z + 1`. -/
theorem treehash_feed_stack_bound (z n : Nat) (hn : n ≤ 2 ^ z) :
    (thFeed [] n).length ≤ z + 1 :=
  treehash_stack_bound z (thFeed [] n) (treehash_invariant_preserved z n hn)

-- ============================================================================
-- 6. Pure vs Pre-Hash Domain Disjointness & >= 8n-bit Strength Predicate
-- ============================================================================

inductive PreHash where
  | sha256 | sha384 | sha512 | sha3_256 | sha3_384 | sha3_512 | shake128_256 | shake256_512
  deriving DecidableEq, Repr

def preHashBits : PreHash → Nat
  | .sha256 | .sha3_256 | .shake128_256 => 128
  | .sha384 | .sha3_384 => 192
  | .sha512 | .sha3_512 | .shake256_512 => 256

def preHashOk (p : ParamSet) (ph : PreHash) : Bool :=
  preHashBits ph ≥ 8 * (getParams p).n

def framePure (ctx msg : List Nat) : Option (List Nat) :=
  if ctx.length ≤ 255 then some (0 :: ctx.length :: (ctx ++ msg)) else none

def framePreHash (ctx oidDer digest : List Nat) : Option (List Nat) :=
  if ctx.length ≤ 255 then some (1 :: ctx.length :: (ctx ++ oidDer ++ digest)) else none

/-- Pure SLH-DSA (0x00) and HashSLH-DSA (0x01) M' domains are unconditionally disjoint. -/
theorem pure_prehash_domain_disjoint (ctx1 msg1 ctx2 oidDer digest : List Nat)
    (s1 s2 : List Nat)
    (h1 : framePure ctx1 msg1 = some s1)
    (h2 : framePreHash ctx2 oidDer digest = some s2) :
    s1 ≠ s2 := by
  unfold framePure at h1
  unfold framePreHash at h2
  split at h1 <;> simp_all
  rw [← h1, ← h2.2]
  simp

/-- Every accepted `(ParamSet, PreHash)` pair meets FIPS 205 Section 10.2.2 `>= 8*n`-bit strength. -/
theorem preHashOk_sound (p : ParamSet) (ph : PreHash) (h : preHashOk p ph = true) :
    preHashBits ph ≥ 8 * (getParams p).n := by
  unfold preHashOk at h
  exact of_decide_eq_true h

end SlhDsa
