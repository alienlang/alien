-- @alien-proof: extracted
-- Apache Kafka binary wire protocol and RecordBatch v2 (KIP-98 / KIP-482).
-- Imports only the mechanical --typed extraction (zero AValModel, zero overrides).
-- Clean-room methodology inspired by https://github.com/anthropics/rattle.
import KafkaCheckedExtracted

namespace KafkaCheckedProof
open AlienPrelude KafkaCheckedExtracted
set_option linter.unusedSimpArgs false

-- Mathematical signed two's-complement 64-bit big-endian integer decoded from 8 octets at p.
def i64beMath (b : List Int) (p : Int) : Int :=
  let b0 := kafka_checked_oct_typed b p
  let b1 := kafka_checked_oct_typed b (p + 1)
  let b2 := kafka_checked_oct_typed b (p + 2)
  let b3 := kafka_checked_oct_typed b (p + 3)
  let b4 := kafka_checked_oct_typed b (p + 4)
  let b5 := kafka_checked_oct_typed b (p + 5)
  let b6 := kafka_checked_oct_typed b (p + 6)
  let b7 := kafka_checked_oct_typed b (p + 7)
  let u := ((((((b0 * 256 + b1) * 256 + b2) * 256 + b3) * 256 + b4) * 256 + b5) * 256 + b6) * 256 + b7
  if u ≥ 9223372036854775808 then u - 18446744073709551616 else u

-- Decidable byte-range precondition for 8 consecutive octets starting at p.
abbrev octsValid8 (b : List Int) (p : Int) : Prop :=
  (0 ≤ kafka_checked_oct_typed b p ∧ kafka_checked_oct_typed b p < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 1) ∧ kafka_checked_oct_typed b (p + 1) < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 2) ∧ kafka_checked_oct_typed b (p + 2) < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 3) ∧ kafka_checked_oct_typed b (p + 3) < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 4) ∧ kafka_checked_oct_typed b (p + 4) < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 5) ∧ kafka_checked_oct_typed b (p + 5) < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 6) ∧ kafka_checked_oct_typed b (p + 6) < 256) ∧
  (0 ≤ kafka_checked_oct_typed b (p + 7) ∧ kafka_checked_oct_typed b (p + 7) < 256)

-- Policy bitmask constants are pairwise disjoint powers of two.
theorem flag_constants :
    kafka_checked_flag_response_typed = 1 ∧
    kafka_checked_flag_strict_typed = 2 ∧
    kafka_checked_flag_header_v1_typed = 4 ∧
    kafka_checked_flag_header_v2_typed = 8 ∧
    kafka_checked_flag_check_crc_typed = 16 ∧
    kafka_checked_flag_record_batch_typed = 32 ∧
    kafka_checked_flag_allow_body_typed = 64 := by decide +kernel

-- Undersized metadata buffers always fail closed with -1 and are never mutated.
theorem meta_undersized (b m : List Int) (p e f mf mfs mb : Int)
    (h : aI64VecLenTyped m < 8) :
    kafka_checked_kafka_meta_rc_typed m = -1 ∧
    kafka_checked_kafka_validate_into_typed b p e f mf mfs mb m = m ∧
    kafka_checked_kafka_validate_batch_into_typed b p e f m = m := by
  simp only [kafka_checked_kafka_meta_rc_typed, kafka_checked_kafka_validate_into_typed,
    kafka_checked_kafka_validate_batch_into_typed, h, ↓reduceDIte, and_self]

-- Result writer populates all 8 metadata slots 0..7 and preserves any tail slot j >= 8.
theorem result_slots_and_canary (m : List Int) (rc frames used k c tags attrs crc j : Int)
    (hm : aI64VecLenTyped m ≥ 8) (hj : j ≥ 8) :
    let r := kafka_checked_result_typed m rc frames used k c tags attrs crc
    aI64VecLenTyped r = aI64VecLenTyped m ∧
    kafka_checked_slot_typed r 0 = rc ∧ kafka_checked_slot_typed r 1 = frames ∧
    kafka_checked_slot_typed r 2 = used ∧ kafka_checked_slot_typed r 3 = k ∧
    kafka_checked_slot_typed r 4 = c ∧ kafka_checked_slot_typed r 5 = tags ∧
    kafka_checked_slot_typed r 6 = attrs ∧ kafka_checked_slot_typed r 7 = crc ∧
    kafka_checked_slot_typed r j = kafka_checked_slot_typed m j := by
  have hlen_set : ∀ (xs : List Int) (i v : Int), aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
    intro xs i v
    simp only [aI64VecLenTyped, aI64VecSetTyped]
    repeat' split
    all_goals simp [List.length_set]
  have hstore_len : ∀ (xs : List Int) (i v : Int),
      aI64VecLenTyped (kafka_checked_store_typed xs i v) = aI64VecLenTyped xs := by
    intro xs i v
    unfold kafka_checked_store_typed
    split
    · exact hlen_set xs i v
    · rfl
  have href_set_eq : ∀ (xs : List Int) (i v : Int),
      0 ≤ i → i < aI64VecLenTyped xs → aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
    intro xs i v h1 h2
    cases i with
    | ofNat n =>
      have hlt : n < xs.length := Int.ofNat_lt.mp h2
      have hnn : ¬(Int.ofNat n < 0) := by omega
      simp only [aI64VecRefTyped, aI64VecSetTyped, hnn, ↓reduceIte]
      change (xs.set n v)[n]?.getD 0 = v
      rw [List.getElem?_eq_getElem (by simpa using hlt), List.getElem_set_self]
      rfl
    | negSucc _ => omega
  have href_set_ne : ∀ (xs : List Int) (i j v : Int),
      0 ≤ i → 0 ≤ j → i ≠ j → aI64VecRefTyped (aI64VecSetTyped xs i v) j = aI64VecRefTyped xs j := by
    intro xs i j v h1 h2 hne
    simp only [aI64VecRefTyped, aI64VecSetTyped, show ¬i < 0 by omega, show ¬j < 0 by omega, ↓reduceIte]
    have hneNat : i.toNat ≠ j.toNat := by omega
    by_cases hlt : j.toNat < xs.length
    · rw [List.getElem?_eq_getElem (by simpa using hlt), List.getElem?_eq_getElem hlt,
        List.getElem_set_ne hneNat]
    · rw [List.getElem?_eq_none (by simpa using Nat.le_of_not_lt hlt),
        List.getElem?_eq_none (Nat.le_of_not_lt hlt)]
  have hslot_eq : ∀ (xs : List Int) (i v : Int),
      0 ≤ i → i < aI64VecLenTyped xs → kafka_checked_slot_typed (kafka_checked_store_typed xs i v) i = v := by
    intro xs i v h1 h2
    have hst : kafka_checked_store_typed xs i v = aI64VecSetTyped xs i v := by
      unfold kafka_checked_store_typed
      rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    rw [hst]
    unfold kafka_checked_slot_typed
    rw [hlen_set, dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    exact href_set_eq xs i v h1 h2
  have hslot_ne : ∀ (xs : List Int) (i q v : Int),
      0 ≤ i → i ≠ q → kafka_checked_slot_typed (kafka_checked_store_typed xs i v) q = kafka_checked_slot_typed xs q := by
    intro xs i q v h1 hne
    by_cases hlt : i < aI64VecLenTyped xs
    · have hst : kafka_checked_store_typed xs i v = aI64VecSetTyped xs i v := by
        unfold kafka_checked_store_typed
        rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
      rw [hst]
      unfold kafka_checked_slot_typed
      rw [hlen_set]
      by_cases hq : 0 ≤ q ∧ q < aI64VecLenTyped xs
      · rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega),
          dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
        exact href_set_ne xs i q v h1 hq.1 hne
      · rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega),
          dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    · have hst : kafka_checked_store_typed xs i v = xs := by
        unfold kafka_checked_store_typed
        rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
      rw [hst]
  unfold kafka_checked_result_typed
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp only [hstore_len]
  · repeat rw [hslot_ne _ _ 0 _ (by omega) (by omega)]
    rw [hslot_eq _ 0 _ (by omega) (by omega)]
  · repeat rw [hslot_ne _ _ 1 _ (by omega) (by omega)]
    rw [hslot_eq _ 1 _ (by omega) (by simp only [hstore_len]; omega)]
  · repeat rw [hslot_ne _ _ 2 _ (by omega) (by omega)]
    rw [hslot_eq _ 2 _ (by omega) (by simp only [hstore_len]; omega)]
  · repeat rw [hslot_ne _ _ 3 _ (by omega) (by omega)]
    rw [hslot_eq _ 3 _ (by omega) (by simp only [hstore_len]; omega)]
  · repeat rw [hslot_ne _ _ 4 _ (by omega) (by omega)]
    rw [hslot_eq _ 4 _ (by omega) (by simp only [hstore_len]; omega)]
  · repeat rw [hslot_ne _ _ 5 _ (by omega) (by omega)]
    rw [hslot_eq _ 5 _ (by omega) (by simp only [hstore_len]; omega)]
  · repeat rw [hslot_ne _ _ 6 _ (by omega) (by omega)]
    rw [hslot_eq _ 6 _ (by omega) (by simp only [hstore_len]; omega)]
  · rw [hslot_eq _ 7 _ (by omega) (by simp only [hstore_len]; omega)]
  · repeat rw [hslot_ne _ _ j _ (by omega) (by omega)]

-- Exact universal front-door contract across all arguments, flags 0..127, spans, and caps.
theorem preflight_exact (size p e f mf mfs mb : Int) :
    kafka_checked_preflight_typed size p e f mf mfs mb =
      if p < 0 ∨ e < p ∨ f < 0 ∨ f > 127 ∨ mf ≤ 0 ∨ mf > 2147483647 ∨ mfs < 0 ∨ mb < 0 ∨
         (aFxAndInt f 4 ≠ 0 ∧ aFxAndInt f 8 ≠ 0) ∨
         (aFxAndInt f 1 ≠ 0 ∧ aFxAndInt f 8 ≠ 0) ∨
         (aFxAndInt f 32 ≠ 0 ∧ (aFxAndInt f 1 ≠ 0 ∨ aFxAndInt f 4 ≠ 0 ∨ aFxAndInt f 8 ≠ 0 ∨ aFxAndInt f 64 ≠ 0))
      then -1
      else if e > size ∨ p = e ∨ e - p > mb then -2
      else if mfs = 0 then -11 else 0 := by
  simp only [kafka_checked_preflight_typed, kafka_checked_bit_p_typed,
    kafka_checked_flag_record_batch_typed, kafka_checked_flag_response_typed,
    kafka_checked_flag_header_v1_typed, kafka_checked_flag_header_v2_typed,
    kafka_checked_flag_allow_body_typed,
    Bool.not_eq_true', Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    decide_eq_false_iff_not, or_assoc]
  rfl

-- Any out-of-range policy flag is rejected with -1 regardless of wire bytes.
theorem invalid_policy_rejected (b : List Int) (p e f mf mfs mb : Int)
    (bad : f < 0 ∨ f > 127) :
    kafka_checked_kafka_validate_typed b p e f mf mfs mb = -1 := by
  have h : kafka_checked_preflight_typed (aU8VecLenTyped b) p e f mf mfs mb = -1 := by
    unfold kafka_checked_preflight_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  unfold kafka_checked_kafka_validate_typed kafka_checked_kafka_validate_into_typed
  rw [dite_eq_right (by decide)]
  dsimp only
  rw [h]
  rw [dite_eq_left (by decide)]
  rfl

-- Length-prefixed frame header rejects truncated, negative/high-bit, zero, and over-budget sizes.
theorem frame_size_contract (b : List Int) (p e mf : Int) :
    kafka_checked_frame_size_check_typed b p e mf =
      if e - p < 4 ∨ kafka_checked_oct_typed b p ≥ 128 then -3
      else let sz := kafka_checked_u32be_typed b p
           if sz ≤ 0 ∨ sz > mf ∨ sz > e - (p + 4) then -3 else sz := by
  simp only [kafka_checked_frame_size_check_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  grind

-- Exact header version extraction from policy flags.
theorem header_ver_exact (f : Int) :
    kafka_checked_header_ver_typed f =
      if aFxAndInt f 8 ≠ 0 then 2 else if aFxAndInt f 4 ≠ 0 then 1 else 0 := by
  simp only [kafka_checked_header_ver_typed, kafka_checked_bit_p_typed,
    kafka_checked_flag_header_v2_typed, kafka_checked_flag_header_v1_typed,
    Bool.not_eq_true', decide_eq_false_iff_not]
  grind

-- KIP-482 first flexible version for all 19 standard Kafka 3.9 API keys, or -1 if unknown.
theorem api_flexible_min_exact (key : Int) :
    kafka_checked_kafka_api_flexible_min_typed key =
      if key = 0 ∨ key = 3 then 9
      else if key = 1 then 12
      else if key = 2 ∨ key = 9 ∨ key = 11 then 6
      else if key = 8 then 8
      else if key = 7 ∨ key = 10 ∨ key = 18 then 3
      else if key = 15 ∨ key = 19 then 5
      else if key = 22 ∨ key = 36 then 2
      else if key = 60 then 0
      else if key = 12 ∨ key = 13 ∨ key = 14 ∨ key = 20 then 4
      else -1 := by
  simp only [kafka_checked_kafka_api_flexible_min_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  rfl

-- RequestHeader and ResponseHeader version selection failing closed (-1) on unknown keys or neg ver.
theorem api_header_versions (key ver : Int) :
    let m := kafka_checked_kafka_api_flexible_min_typed key
    kafka_checked_kafka_request_header_version_typed key ver =
      (if m < 0 ∨ ver < 0 then -1
       else if key = 7 ∧ ver = 0 then 0
       else if ver ≥ m then 2 else 1) ∧
    kafka_checked_kafka_response_header_version_typed key ver =
      (if m < 0 ∨ ver < 0 then -1
       else if key = 18 then 0
       else if ver ≥ m then 1 else 0) := by
  constructor
  · simp only [kafka_checked_kafka_request_header_version_typed, Bool.or_eq_true, Bool.and_eq_true,
      decide_eq_true_eq]
    rfl
  · simp only [kafka_checked_kafka_response_header_version_typed, Bool.or_eq_true, decide_eq_true_eq]
    rfl

-- Exact canonical 1..5 byte width intervals for 32-bit UNSIGNED_VARINT.
theorem uvarint32_width (v : Int) :
    let w := kafka_checked_kafka_uvarint32_size_typed v
    (w = -4 ↔ v < 0 ∨ v ≥ 2^32) ∧
    (w = 1 ↔ 0 ≤ v ∧ v < 2^7) ∧ (w = 2 ↔ 2^7 ≤ v ∧ v < 2^14) ∧
    (w = 3 ↔ 2^14 ≤ v ∧ v < 2^21) ∧ (w = 4 ↔ 2^21 ≤ v ∧ v < 2^28) ∧
    (w = 5 ↔ 2^28 ≤ v ∧ v < 2^32) := by
  simp only [kafka_checked_kafka_uvarint32_size_typed]
  repeat' split
  all_goals omega

-- Exact canonical 1..8 byte width intervals for 56-bit safe UNSIGNED_VARINT.
theorem uvarint56_width (v : Int) :
    let w := kafka_checked_kafka_uvarint56_size_typed v
    (w = -4 ↔ v < 0 ∨ v ≥ 2^56) ∧
    (w = 1 ↔ 0 ≤ v ∧ v < 2^7) ∧ (w = 2 ↔ 2^7 ≤ v ∧ v < 2^14) ∧
    (w = 3 ↔ 2^14 ≤ v ∧ v < 2^21) ∧ (w = 4 ↔ 2^21 ≤ v ∧ v < 2^28) ∧
    (w = 5 ↔ 2^28 ≤ v ∧ v < 2^35) ∧ (w = 6 ↔ 2^35 ≤ v ∧ v < 2^42) ∧
    (w = 7 ↔ 2^42 ≤ v ∧ v < 2^49) ∧ (w = 8 ↔ 2^49 ≤ v ∧ v < 2^56) := by
  simp only [kafka_checked_kafka_uvarint56_size_typed]
  repeat' split
  all_goals omega

-- Canonicality and final-byte cap in uvar-loop at any terminal byte.
theorem uvar_terminal_canonical (b : List Int) (p e acc scale top fuel : Int)
    (hp : p < e) (hf : 0 < fuel) (low : kafka_checked_oct_typed b p < 128) :
    kafka_checked_uvar_loop_typed b p e acc scale top fuel (by omega) =
      if fuel = 1 then
        if kafka_checked_oct_typed b p = 0 ∨ kafka_checked_oct_typed b p > top then -4
        else acc + scale * kafka_checked_oct_typed b p
      else if scale > 1 ∧ kafka_checked_oct_typed b p = 0 then -4
      else acc + scale * kafka_checked_oct_typed b p := by
  rw [kafka_checked_uvar_loop_typed]
  simp only [show ¬fuel ≤ 0 by omega, show ¬p ≥ e by omega,
    show ¬kafka_checked_oct_typed b p ≥ 128 by omega, ↓reduceDIte,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  split <;> rfl

-- Canonical 1..10-byte 64-bit VARLONG terminator contract (10th byte == 1, no trailing 0x00).
theorem skip_varlong64_canonical (b : List Int) (p e fuel : Int)
    (hp : p < e) (hf : 0 < fuel) (low : kafka_checked_oct_typed b p < 128) :
    kafka_checked_skip_varlong64_loop_typed b p e fuel (by omega) =
      if fuel = 1 then
        if kafka_checked_oct_typed b p = 1 then p + 1 else -4
      else if fuel < 10 ∧ kafka_checked_oct_typed b p = 0 then -4
      else p + 1 := by
  rw [kafka_checked_skip_varlong64_loop_typed]
  simp only [show ¬fuel ≤ 0 by omega, show ¬p ≥ e by omega,
    show ¬kafka_checked_oct_typed b p ≥ 128 by omega, ↓reduceDIte,
    Bool.and_eq_true, decide_eq_true_eq]
  split <;> rfl

-- Zero-trap zigzag domain guard ([-2^59, 2^59 - 1] -> >=0, outside -> -1) and exact 60-bit bijection.
theorem zigzag_domain_and_roundtrip (v u oob : Int)
    (hv : -576460752303423488 ≤ v ∧ v ≤ 576460752303423487)
    (hu : 0 ≤ u ∧ u ≤ 1152921504606846975)
    (hoob : oob < -576460752303423488 ∨ oob > 576460752303423487) :
    kafka_checked_kafka_zigzag_encode_typed oob = -1 ∧
    kafka_checked_kafka_zigzag_decode_typed (kafka_checked_kafka_zigzag_encode_typed v) = v ∧
    kafka_checked_kafka_zigzag_encode_typed (kafka_checked_kafka_zigzag_decode_typed u) = u := by
  have hmod : aFxModVal = 2305843009213693952 := by decide
  have hhalf : aFxHalf = 1152921504606846976 := by decide
  have hwrap : ∀ n : Int, 0 ≤ n → n < aFxHalf → aFxWrap n = n := by
    intro n h1 h2
    simp only [aFxWrap, hhalf, hmod] at *
    have heq : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt (by omega) (by omega)
    rw [heq]
    split <;> omega
  have hand1 : ∀ x : Int, 0 ≤ x → x < aFxHalf → aFxAndInt x 1 = x % 2 := by
    intro x hx1 hx2
    cases x with
    | ofNat n =>
      have hxm : Int.emod (Int.ofNat n) aFxModVal = Int.ofNat n :=
        Int.emod_eq_of_lt (by omega) (by omega)
      have h1m : Int.emod 1 aFxModVal = 1 := by rw [hmod]; decide
      have hnat : n &&& 1 = n % 2 := Nat.and_one_is_mod n
      simp only [aFxAndInt, hxm, h1m]
      change aFxWrap (Int.ofNat (n &&& 1)) = Int.ofNat n % 2
      rw [hnat]
      have hmod_eq : Int.ofNat (n % 2) = Int.ofNat n % 2 := rfl
      rw [hmod_eq]
      exact hwrap (Int.ofNat n % 2) (by omega) (by omega)
    | negSucc _ => omega
  have hshr1 : ∀ x : Int, 0 ≤ x → x < aFxHalf → aFxShrInt x 1 = x / 2 := by
    intro x hx1 hx2
    cases x with
    | ofNat n =>
      have hs : (Int.emod (aFxWrap 1) 64).toNat = 1 := by
        rw [hwrap 1 (by omega) (by omega)]; decide
      simp only [aFxShrInt, hs, hwrap (Int.ofNat n) (by omega) hx2]
      have hf : Int.fdiv (Int.ofNat n) ((2 : Int) ^ 1) = Int.ofNat n / 2 := by
        cases n <;> rfl
      rw [hf]
      exact hwrap (Int.ofNat n / 2) (by omega) (by omega)
    | negSucc _ => omega
  refine ⟨?_, ?_, ?_⟩
  · unfold kafka_checked_kafka_zigzag_encode_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  · have henc : kafka_checked_kafka_zigzag_encode_typed v =
        if v ≥ 0 then 2 * v else -2 * (v + 1) + 1 := by
      unfold kafka_checked_kafka_zigzag_encode_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      split <;> rfl
    rw [henc]
    simp only [kafka_checked_kafka_zigzag_decode_typed]
    split
    · rename_i hge
      rw [hand1 (2 * v) (by omega) (by omega), hshr1 (2 * v) (by omega) (by omega)]
      simp only [show (2 * v) % 2 = 0 by omega, ↓reduceDIte]
      omega
    · rename_i hlt
      rw [hand1 (-2 * (v + 1) + 1) (by omega) (by omega), hshr1 (-2 * (v + 1) + 1) (by omega) (by omega)]
      simp only [show ¬(-2 * (v + 1) + 1) % 2 = 0 by omega, ↓reduceDIte]
      omega
  · simp only [kafka_checked_kafka_zigzag_decode_typed, kafka_checked_kafka_zigzag_encode_typed,
      hand1 u (by omega) (by omega), hshr1 u (by omega) (by omega)]
    split
    · rename_i hev
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_left (by omega)]
      omega
    · rename_i hodd
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_right (by omega)]
      omega

-- Exact RFC 3629 non-ASCII UTF-8 lead-pair width table rejecting overlongs and surrogates.
theorem utf8_pairs_exact (x y : Int) :
    kafka_checked_utf8_pair_width_typed x y =
      if y < 128 ∨ y > 191 then -5
      else if 194 ≤ x ∧ x ≤ 223 then 2
      else if (224 ≤ x ∧ x ≤ 239) ∧ (x ≠ 224 ∨ y ≥ 160) ∧ (x ≠ 237 ∨ y < 160) then 3
      else if (240 ≤ x ∧ x ≤ 244) ∧ (x ≠ 240 ∨ y ≥ 144) ∧ (x ≠ 244 ∨ y < 144) then 4
      else -5 := by
  simp only [kafka_checked_utf8_pair_width_typed, kafka_checked_tail_p_typed,
    Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq,
    Bool.and_eq_false_iff, decide_eq_false_iff_not]
  grind (splits := 24)

-- Universal UTF-8 scalar validator: strict ASCII controls + 2/3/4-byte continuations & bounds.
theorem utf8_continuations_universal (b : List Int) (p e : Int) (strict : Bool) :
    let x := kafka_checked_oct_typed b p
    let w := kafka_checked_utf8_pair_width_typed x (kafka_checked_oct_typed b (p + 1))
    let t2 := 128 ≤ kafka_checked_oct_typed b (p + 2) ∧ kafka_checked_oct_typed b (p + 2) ≤ 191
    let t3 := 128 ≤ kafka_checked_oct_typed b (p + 3) ∧ kafka_checked_oct_typed b (p + 3) ≤ 191
    kafka_checked_utf8_scalar_width_typed b p e strict =
      if strict = true ∧ (x < 32 ∨ x = 127) then -5
      else if x < 128 then 1
      else if p + 1 ≥ e then -5
      else if w < 0 ∨ w > e - p ∨ (w ≥ 3 ∧ ¬t2) ∨ (w = 4 ∧ ¬t3) then -5
      else w := by
  simp only [kafka_checked_utf8_scalar_width_typed, kafka_checked_tail_p_typed,
    Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true', Bool.and_eq_false_iff,
    decide_eq_true_eq, decide_eq_false_iff_not, or_assoc]
  grind (splits := 24)

-- Universal COMPACT_ARRAY length contract: canonical uvarint32 in [0, 2^31], returning -1/count or -4/-5.
theorem compact_array_len_contract (b : List Int) (p e : Int) (nullable : Bool) :
    let u := kafka_checked_kafka_read_uvarint32_typed b p e
    kafka_checked_kafka_validate_compact_array_len_typed b p e nullable =
      if u < 0 then -4
      else if u = 0 then (if nullable = true then -1 else -5)
      else if u > 2147483648 then -5
      else u - 1 := by
  simp only [kafka_checked_kafka_validate_compact_array_len_typed]
  rfl

-- Universal RecordBatch v2 entry-guard contract: invalid flags (<0, >63, mask 13) -> -1; bad span -> -2.
theorem validate_batch_guards_universal (b m : List Int) (p e f : Int)
    (hm : aI64VecLenTyped m ≥ 8) :
    (f < 0 ∨ f > 63 ∨ aFxAndInt f 13 ≠ 0 →
      kafka_checked_kafka_validate_batch_into_typed b p e f m =
        kafka_checked_result_typed m (-1) 0 0 0 0 0 0 0) ∧
    (0 ≤ f ∧ f ≤ 63 ∧ aFxAndInt f 13 = 0 ∧ (p < 0 ∨ e < p ∨ e > aU8VecLenTyped b ∨ p = e) →
      kafka_checked_kafka_validate_batch_into_typed b p e f m =
        kafka_checked_result_typed m (-2) 0 0 0 0 0 0 0) := by
  constructor
  · intro hbad
    unfold kafka_checked_kafka_validate_batch_into_typed
    rw [dite_eq_right (by omega)]
    rw [dite_eq_left (by
      by_cases h1 : f < 0
      · simp [h1]
      · by_cases h2 : f > 63
        · simp [h1, h2]
        · simp only [h1, h2, ↓reduceDIte, kafka_checked_bit_p_typed, Bool.not_eq_true',
            decide_eq_false_iff_not]
          rcases hbad with h | h | h
          · exact absurd h h1
          · exact absurd h h2
          · exact h)]
  · intro ⟨hf0, hf1, hfm, hspan⟩
    unfold kafka_checked_kafka_validate_batch_into_typed
    rw [dite_eq_right (by omega)]
    rw [dite_eq_right (by
      simp only [show ¬f < 0 by omega, show ¬f > 63 by omega, ↓reduceDIte,
        kafka_checked_bit_p_typed, hfm, decide_true, Bool.not_true, Bool.false_eq_true,
        not_false_eq_true])]
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]

-- Universal TAG_BUFFER ID guard: rejects negative varints (-4), non-monotonic, and tid > 2^31-1 (-6).
theorem tag_id_bounds_universal (b : List Int) (p e prev rem : Int) (hrem : rem > 0) :
    let tid := kafka_checked_kafka_read_uvarint32_typed b p e
    (tid < 0 → kafka_checked_tag_loop_typed b p e prev rem (by omega) = -4) ∧
    (0 ≤ tid → (tid ≤ prev ∨ tid > 2147483647) →
      kafka_checked_tag_loop_typed b p e prev rem (by omega) = -6) := by
  constructor
  · intro hlt
    rw [kafka_checked_tag_loop_typed]
    simp only [show ¬rem ≤ 0 by omega, hlt, ↓reduceDIte]
  · intro hge hbad
    rw [kafka_checked_tag_loop_typed]
    simp only [show ¬rem ≤ 0 by omega, show ¬kafka_checked_kafka_read_uvarint32_typed b p e < 0 by omega,
      ↓reduceDIte]
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]

-- Exact reflected Castagnoli polynomial (0x82F63B78 = 2197175160) bit-step contract.
theorem crc32c_bit_step (c : Int) :
    kafka_checked_crc_bit_typed c =
      if aFxAndInt c 1 = 1 then aFxXorInt (aFxShrInt c 1) 2197175160 else aFxShrInt c 1 := by
  simp only [kafka_checked_crc_bit_typed]
  rfl

-- Exact RecordBatch v2 attributes u16 policy: codec 0..4, strict reserved 0xFF80 (bits 7..15).
theorem batch_attrs_policy (attrs : Int) (strict : Bool) :
    kafka_checked_batch_attrs_check_typed attrs strict =
      if attrs < 0 ∨ attrs > 65535 ∨ aFxAndInt attrs 7 > 4 then -8
      else if strict = true ∧ aFxAndInt attrs 65408 ≠ 0 then -8
      else 0 := by
  simp only [kafka_checked_batch_attrs_check_typed, kafka_checked_bit_p_typed,
    Bool.not_eq_true', Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    decide_eq_false_iff_not, or_assoc]
  grind (splits := 16)

-- Genuine signed 64-bit semantic theorem: i64be-ge? matches exact mathematical signed Int comparison.
theorem i64be_ge_signed_math (b : List Int) (p1 p2 : Int)
    (h1 : octsValid8 b p1) (h2 : octsValid8 b p2) :
    kafka_checked_i64be_ge_p_typed b p1 p2 = true ↔ i64beMath b p1 ≥ i64beMath b p2 := by
  have hsplit : ∀ (p : Int), octsValid8 b p →
      i64beMath b p = kafka_checked_i32be_typed b p * 4294967296 + kafka_checked_u32be_typed b (p + 4) ∧
      0 ≤ kafka_checked_u32be_typed b (p + 4) ∧ kafka_checked_u32be_typed b (p + 4) < 4294967296 := by
    intro p hp
    rcases hp with ⟨⟨a0, a0'⟩, ⟨a1, a1'⟩, ⟨a2, a2'⟩, ⟨a3, a3'⟩, ⟨a4, a4'⟩, ⟨a5, a5'⟩, ⟨a6, a6'⟩, ⟨a7, a7'⟩⟩
    have hn1 : p + 2 + 1 = p + 3 := by omega
    have hn2 : p + 4 + 1 = p + 5 := by omega
    have hn3 : p + 4 + 2 = p + 6 := by omega
    have hn4 : p + 6 + 1 = p + 7 := by omega
    simp only [i64beMath, kafka_checked_i32be_typed, kafka_checked_u32be_typed,
      kafka_checked_u16be_typed, hn1, hn2, hn3, hn4]
    repeat' split
    all_goals omega
  rcases hsplit p1 h1 with ⟨heq1, hlo1a, hlo1b⟩
  rcases hsplit p2 h2 with ⟨heq2, hlo2a, hlo2b⟩
  rw [heq1, heq2]
  unfold kafka_checked_i64be_ge_p_typed
  dsimp only
  split
  · constructor
    · intro _; omega
    · intro _; rfl
  · split
    · simp only [decide_eq_true_eq]
      constructor <;> intro h <;> omega
    · constructor
      · intro h; cases h
      · intro h; omega

-- Universal header-prefix parser bounds, version checks, truncation, and negative API key/ver checks.
theorem parse_header_contract (b : List Int) (p e ver : Int) (strict : Bool) :
    (p < 0 ∨ e < p ∨ e > aU8VecLenTyped b →
      kafka_checked_kafka_parse_request_header_typed b p e ver strict = -2 ∧
      kafka_checked_kafka_parse_response_header_typed b p e ver = -2) ∧
    (0 ≤ p ∧ p ≤ e ∧ e ≤ aU8VecLenTyped b →
      ((ver < 0 ∨ ver > 2) → kafka_checked_kafka_parse_request_header_typed b p e ver strict = -1) ∧
      ((ver < 0 ∨ ver > 1) → kafka_checked_kafka_parse_response_header_typed b p e ver = -1) ∧
      (0 ≤ ver ∧ ver ≤ 2 ∧ e - p < 8 → kafka_checked_kafka_parse_request_header_typed b p e ver strict = -7) ∧
      (0 ≤ ver ∧ ver ≤ 1 ∧ e - p < 4 → kafka_checked_kafka_parse_response_header_typed b p e ver = -7) ∧
      (0 ≤ ver ∧ ver ≤ 2 ∧ e - p ≥ 8 ∧
        (kafka_checked_i16be_typed b p < 0 ∨ kafka_checked_i16be_typed b (p + 2) < 0) →
        kafka_checked_kafka_parse_request_header_typed b p e ver strict = -7)) := by
  constructor
  · intro hoob
    constructor
    · unfold kafka_checked_kafka_parse_request_header_typed
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    · unfold kafka_checked_kafka_parse_response_header_typed
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  · intro hin
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · intro hv
      unfold kafka_checked_kafka_parse_request_header_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    · intro hv
      unfold kafka_checked_kafka_parse_response_header_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    · intro ht
      unfold kafka_checked_kafka_parse_request_header_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_left (by omega)]
    · intro ht
      unfold kafka_checked_kafka_parse_response_header_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_left (by omega)]
    · intro hneg
      unfold kafka_checked_kafka_parse_request_header_typed
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
      rw [dite_eq_right (by omega)]
      dsimp only
      rw [dite_eq_left (by try simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]

-- Universal bare-header vs header+body mode contract for RequestHeader and ResponseHeader.
theorem header_body_mode_contract (b : List Int) (p e ver : Int) (strict allow : Bool) :
    let rr := kafka_checked_kafka_parse_request_header_typed b p e ver strict
    let rp := kafka_checked_kafka_parse_response_header_typed b p e ver
    (rr ≥ 0 ∧ allow = false ∧ rr ≠ e → kafka_checked_req_header_typed b p e ver strict allow = -7) ∧
    (rp ≥ 0 ∧ allow = false ∧ rp ≠ e → kafka_checked_resp_header_typed b p e ver allow = -7) ∧
    (rp ≥ 0 ∧ allow = true ∧ ver = 0 → kafka_checked_resp_header_typed b p e ver allow = 0) ∧
    (rr ≥ 0 ∧ allow = true ∧ ver = 0 → kafka_checked_req_header_typed b p e ver strict allow = 0) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro ⟨h1, h2, h3⟩
    unfold kafka_checked_req_header_typed
    dsimp only
    rw [dite_eq_right (by omega)]
    rw [dite_eq_left (by simp only [h2, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact ⟨trivial, h3⟩)]
  · intro ⟨h1, h2, h3⟩
    unfold kafka_checked_resp_header_typed
    dsimp only
    rw [dite_eq_right (by omega)]
    rw [dite_eq_left (by simp only [h2, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not]; exact ⟨trivial, h3⟩)]
  · intro ⟨h1, h2, h3⟩
    unfold kafka_checked_resp_header_typed
    dsimp only
    rw [dite_eq_right (by omega)]
    rw [dite_eq_right (by simp only [h2, Bool.not_true, Bool.false_and, Bool.false_eq_true, not_false_eq_true])]
    rw [dite_eq_right (by omega)]
  · intro ⟨h1, h2, h3⟩
    unfold kafka_checked_req_header_typed
    dsimp only
    rw [dite_eq_right (by omega)]
    rw [dite_eq_right (by simp only [h2, Bool.not_true, Bool.false_and, Bool.false_eq_true, not_false_eq_true])]
    rw [dite_eq_right (by omega)]

-- Full inductive multi-frame stream rollback & canary preservation over arbitrary fuel rem >= 0:
-- across any number of frames, stream-loop either commits (slot 0 = 0, and on p = e records used = e - start)
-- or fails atomically (slot 0 < 0 with slots 1..7 all zeroed), always preserving length and tail canary j >= 8,
-- and immediately zeros slots 1..7 on frame-cap (-11) or frame-step error (nxt < 0).
theorem stream_rollback_universal (b m : List Int) (start p e f mf mfs frames rem j : Int)
    (hm : aI64VecLenTyped m ≥ 8) (hrem : rem ≥ 0) (hj : j ≥ 8) :
    let r := kafka_checked_stream_loop_typed b start p e f mf mfs frames m rem (by omega)
    aI64VecLenTyped r = aI64VecLenTyped m ∧
    kafka_checked_slot_typed r j = kafka_checked_slot_typed m j ∧
    (kafka_checked_slot_typed r 0 = 0 ∨
      (kafka_checked_slot_typed r 0 < 0 ∧
       kafka_checked_slot_typed r 1 = 0 ∧ kafka_checked_slot_typed r 2 = 0 ∧
       kafka_checked_slot_typed r 3 = 0 ∧ kafka_checked_slot_typed r 4 = 0 ∧
       kafka_checked_slot_typed r 5 = 0 ∧ kafka_checked_slot_typed r 6 = 0 ∧
       kafka_checked_slot_typed r 7 = 0)) ∧
    (p = e → kafka_checked_slot_typed r 2 = e - start) ∧
    (p ≠ e ∧ rem > 0 ∧ frames ≥ mfs →
      r = kafka_checked_result_typed m (-11) 0 0 0 0 0 0 0) ∧
    (p ≠ e ∧ rem > 0 ∧ frames < mfs →
      let a := kafka_checked_frame_step_typed b p e f mf (kafka_checked_slot_typed m 5) m
      let nxt := kafka_checked_slot_typed a 0
      nxt < 0 → r = kafka_checked_result_typed a nxt 0 0 0 0 0 0 0) := by
  have hlen_set : ∀ (xs : List Int) (i v : Int), aI64VecLenTyped (aI64VecSetTyped xs i v) = aI64VecLenTyped xs := by
    intro xs i v
    simp only [aI64VecLenTyped, aI64VecSetTyped]
    repeat' split
    all_goals simp [List.length_set]
  have hstore_len : ∀ (xs : List Int) (i v : Int),
      aI64VecLenTyped (kafka_checked_store_typed xs i v) = aI64VecLenTyped xs := by
    intro xs i v
    unfold kafka_checked_store_typed
    split
    · exact hlen_set xs i v
    · rfl
  have href_set_eq : ∀ (xs : List Int) (i v : Int),
      0 ≤ i → i < aI64VecLenTyped xs → aI64VecRefTyped (aI64VecSetTyped xs i v) i = v := by
    intro xs i v h1 h2
    cases i with
    | ofNat n =>
      have hlt : n < xs.length := Int.ofNat_lt.mp h2
      have hnn : ¬(Int.ofNat n < 0) := by omega
      simp only [aI64VecRefTyped, aI64VecSetTyped, hnn, ↓reduceIte]
      change (xs.set n v)[n]?.getD 0 = v
      rw [List.getElem?_eq_getElem (by simpa using hlt), List.getElem_set_self]
      rfl
    | negSucc _ => omega
  have href_set_ne : ∀ (xs : List Int) (i q v : Int),
      0 ≤ i → 0 ≤ q → i ≠ q → aI64VecRefTyped (aI64VecSetTyped xs i v) q = aI64VecRefTyped xs q := by
    intro xs i q v h1 h2 hne
    simp only [aI64VecRefTyped, aI64VecSetTyped, show ¬i < 0 by omega, show ¬q < 0 by omega, ↓reduceIte]
    have hneNat : i.toNat ≠ q.toNat := by omega
    by_cases hlt : q.toNat < xs.length
    · rw [List.getElem?_eq_getElem (by simpa using hlt), List.getElem?_eq_getElem hlt,
        List.getElem_set_ne hneNat]
    · rw [List.getElem?_eq_none (by simpa using Nat.le_of_not_lt hlt),
        List.getElem?_eq_none (Nat.le_of_not_lt hlt)]
  have hslot_eq : ∀ (xs : List Int) (i v : Int),
      0 ≤ i → i < aI64VecLenTyped xs → kafka_checked_slot_typed (kafka_checked_store_typed xs i v) i = v := by
    intro xs i v h1 h2
    have hst : kafka_checked_store_typed xs i v = aI64VecSetTyped xs i v := by
      unfold kafka_checked_store_typed
      rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    rw [hst]
    unfold kafka_checked_slot_typed
    rw [hlen_set, dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    exact href_set_eq xs i v h1 h2
  have hslot_ne : ∀ (xs : List Int) (i q v : Int),
      0 ≤ i → i ≠ q → kafka_checked_slot_typed (kafka_checked_store_typed xs i v) q = kafka_checked_slot_typed xs q := by
    intro xs i q v h1 hne
    by_cases hlt : i < aI64VecLenTyped xs
    · have hst : kafka_checked_store_typed xs i v = aI64VecSetTyped xs i v := by
        unfold kafka_checked_store_typed
        rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
      rw [hst]
      unfold kafka_checked_slot_typed
      rw [hlen_set]
      by_cases hq : 0 ≤ q ∧ q < aI64VecLenTyped xs
      · rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega),
          dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
        exact href_set_ne xs i q v h1 hq.1 hne
      · rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega),
          dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    · have hst : kafka_checked_store_typed xs i v = xs := by
        unfold kafka_checked_store_typed
        rw [dite_eq_right (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
      rw [hst]
  have hres_all : ∀ (xs : List Int) (rc s1 s2 s3 s4 s5 s6 s7 : Int), aI64VecLenTyped xs ≥ 8 →
      let z := kafka_checked_result_typed xs rc s1 s2 s3 s4 s5 s6 s7
      aI64VecLenTyped z = aI64VecLenTyped xs ∧
      kafka_checked_slot_typed z j = kafka_checked_slot_typed xs j ∧
      kafka_checked_slot_typed z 0 = rc ∧ kafka_checked_slot_typed z 1 = s1 ∧
      kafka_checked_slot_typed z 2 = s2 ∧ kafka_checked_slot_typed z 3 = s3 ∧
      kafka_checked_slot_typed z 4 = s4 ∧ kafka_checked_slot_typed z 5 = s5 ∧
      kafka_checked_slot_typed z 6 = s6 ∧ kafka_checked_slot_typed z 7 = s7 := by
    intro xs rc s1 s2 s3 s4 s5 s6 s7 hxs
    unfold kafka_checked_result_typed
    dsimp only
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
    · simp only [hstore_len]
    · repeat rw [hslot_ne _ _ j _ (by omega) (by omega)]
    · repeat rw [hslot_ne _ _ 0 _ (by omega) (by omega)]
      rw [hslot_eq _ 0 _ (by omega) (by omega)]
    · repeat rw [hslot_ne _ _ 1 _ (by omega) (by omega)]
      rw [hslot_eq _ 1 _ (by omega) (by simp only [hstore_len]; omega)]
    · repeat rw [hslot_ne _ _ 2 _ (by omega) (by omega)]
      rw [hslot_eq _ 2 _ (by omega) (by simp only [hstore_len]; omega)]
    · repeat rw [hslot_ne _ _ 3 _ (by omega) (by omega)]
      rw [hslot_eq _ 3 _ (by omega) (by simp only [hstore_len]; omega)]
    · repeat rw [hslot_ne _ _ 4 _ (by omega) (by omega)]
      rw [hslot_eq _ 4 _ (by omega) (by simp only [hstore_len]; omega)]
    · repeat rw [hslot_ne _ _ 5 _ (by omega) (by omega)]
      rw [hslot_eq _ 5 _ (by omega) (by simp only [hstore_len]; omega)]
    · repeat rw [hslot_ne _ _ 6 _ (by omega) (by omega)]
      rw [hslot_eq _ 6 _ (by omega) (by simp only [hstore_len]; omega)]
    · rw [hslot_eq _ 7 _ (by omega) (by simp only [hstore_len]; omega)]
  have hstep : ∀ (xs : List Int) (p0 tags0 : Int), aI64VecLenTyped xs ≥ 8 →
      let a := kafka_checked_frame_step_typed b p0 e f mf tags0 xs
      aI64VecLenTyped a = aI64VecLenTyped xs ∧
      kafka_checked_slot_typed a j = kafka_checked_slot_typed xs j := by
    intro xs p0 tags0 hxs
    dsimp only
    generalize ha : kafka_checked_frame_step_typed b p0 e f mf tags0 xs = a
    unfold kafka_checked_frame_step_typed at ha
    dsimp only at ha
    split at ha
    · subst ha; exact ⟨hstore_len _ _ _, hslot_ne _ 0 j _ (by omega) (by omega)⟩
    · split at ha
      · split at ha
        · subst ha; exact ⟨hstore_len _ _ _, hslot_ne _ 0 j _ (by omega) (by omega)⟩
        · subst ha; exact ⟨(hres_all _ _ _ _ _ _ _ _ _ hxs).1, (hres_all _ _ _ _ _ _ _ _ _ hxs).2.1⟩
      · split at ha
        · split at ha
          · subst ha; exact ⟨hstore_len _ _ _, hslot_ne _ 0 j _ (by omega) (by omega)⟩
          · subst ha; exact ⟨(hres_all _ _ _ _ _ _ _ _ _ hxs).1, (hres_all _ _ _ _ _ _ _ _ _ hxs).2.1⟩
        · split at ha
          · subst ha; exact ⟨hstore_len _ _ _, hslot_ne _ 0 j _ (by omega) (by omega)⟩
          · subst ha; exact ⟨(hres_all _ _ _ _ _ _ _ _ _ hxs).1, (hres_all _ _ _ _ _ _ _ _ _ hxs).2.1⟩
  have hcommit : ∀ (xs : List Int) (fr : Int), aI64VecLenTyped xs ≥ 8 →
      let z := kafka_checked_store_typed (kafka_checked_store_typed (kafka_checked_store_typed xs 0 0) 1 fr) 2 (e - start)
      aI64VecLenTyped z = aI64VecLenTyped xs ∧
      kafka_checked_slot_typed z j = kafka_checked_slot_typed xs j ∧
      kafka_checked_slot_typed z 0 = 0 ∧
      kafka_checked_slot_typed z 2 = e - start := by
    intro xs fr hxs
    refine ⟨?_, ?_, ?_, ?_⟩
    · simp only [hstore_len]
    · repeat rw [hslot_ne _ _ j _ (by omega) (by omega)]
    · rw [hslot_ne _ 2 0 _ (by omega) (by omega), hslot_ne _ 1 0 _ (by omega) (by omega),
        hslot_eq _ 0 0 (by omega) (by omega)]
    · rw [hslot_eq _ 2 _ (by omega) (by simp only [hstore_len]; omega)]
  have hind : ∀ (n : Nat) (p0 fr0 : Int) (m0 : List Int), aI64VecLenTyped m0 ≥ 8 →
      let r := kafka_checked_stream_loop_typed b start p0 e f mf mfs fr0 m0 (n : Int) (by omega)
      aI64VecLenTyped r = aI64VecLenTyped m0 ∧
      kafka_checked_slot_typed r j = kafka_checked_slot_typed m0 j ∧
      (kafka_checked_slot_typed r 0 = 0 ∨
        (kafka_checked_slot_typed r 0 < 0 ∧
         kafka_checked_slot_typed r 1 = 0 ∧ kafka_checked_slot_typed r 2 = 0 ∧
         kafka_checked_slot_typed r 3 = 0 ∧ kafka_checked_slot_typed r 4 = 0 ∧
         kafka_checked_slot_typed r 5 = 0 ∧ kafka_checked_slot_typed r 6 = 0 ∧
         kafka_checked_slot_typed r 7 = 0)) ∧
      (p0 = e → kafka_checked_slot_typed r 2 = e - start) := by
    intro n
    induction n with
    | zero =>
      intro p0 fr0 m0 hm0
      dsimp only
      generalize hreq : kafka_checked_stream_loop_typed b start p0 e f mf mfs fr0 m0 ((0 : Nat) : Int) (by omega) = r
      rw [kafka_checked_stream_loop_typed] at hreq
      by_cases heq : p0 = e
      · simp only [heq, ↓reduceDIte] at hreq
        have hm1 : r = kafka_checked_store_typed (kafka_checked_store_typed (kafka_checked_store_typed m0 0 0) 1 fr0) 2 (e - start) := by
          with_reducible exact hreq.symm
        rw [hm1]
        have hc := hcommit m0 fr0 hm0
        exact ⟨hc.1, hc.2.1, Or.inl hc.2.2.1, fun _ => hc.2.2.2⟩
      · simp only [heq, show ((0 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hreq
        have hm1 : r = kafka_checked_result_typed m0 (-3) 0 0 0 0 0 0 0 := by
          with_reducible exact hreq.symm
        rw [hm1]
        have hr := hres_all m0 (-3) 0 0 0 0 0 0 0 hm0
        exact ⟨hr.1, hr.2.1, Or.inr ⟨by rw [hr.2.2.1]; omega, hr.2.2.2.1, hr.2.2.2.2.1,
          hr.2.2.2.2.2.1, hr.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.2.1,
          hr.2.2.2.2.2.2.2.2.2⟩, fun h => absurd h heq⟩
    | succ n ih =>
      intro p0 fr0 m0 hm0
      dsimp only
      generalize hreq : kafka_checked_stream_loop_typed b start p0 e f mf mfs fr0 m0 ((n + 1 : Nat) : Int) (by omega) = r
      rw [kafka_checked_stream_loop_typed] at hreq
      by_cases heq : p0 = e
      · simp only [heq, ↓reduceDIte] at hreq
        have hm1 : r = kafka_checked_store_typed (kafka_checked_store_typed (kafka_checked_store_typed m0 0 0) 1 fr0) 2 (e - start) := by
          with_reducible exact hreq.symm
        rw [hm1]
        have hc := hcommit m0 fr0 hm0
        exact ⟨hc.1, hc.2.1, Or.inl hc.2.2.1, fun _ => hc.2.2.2⟩
      · simp only [heq, show ¬((n + 1 : Nat) : Int) ≤ 0 by omega, ↓reduceDIte] at hreq
        by_cases hcap : fr0 ≥ mfs
        · simp only [hcap, ↓reduceDIte] at hreq
          have hm1 : r = kafka_checked_result_typed m0 (-11) 0 0 0 0 0 0 0 := by
            with_reducible exact hreq.symm
          rw [hm1]
          have hr := hres_all m0 (-11) 0 0 0 0 0 0 0 hm0
          exact ⟨hr.1, hr.2.1, Or.inr ⟨by rw [hr.2.2.1]; omega, hr.2.2.2.1, hr.2.2.2.2.1,
            hr.2.2.2.2.2.1, hr.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.2.1,
            hr.2.2.2.2.2.2.2.2.2⟩, fun h => absurd h heq⟩
        · simp only [hcap, ↓reduceDIte] at hreq
          generalize ha_eq : kafka_checked_frame_step_typed b p0 e f mf (kafka_checked_slot_typed m0 5) m0 = a at hreq
          have hs0 := hstep m0 p0 (kafka_checked_slot_typed m0 5) hm0
          rw [ha_eq] at hs0
          have ha_len : aI64VecLenTyped a ≥ 8 := by rw [hs0.1]; exact hm0
          by_cases hneg : kafka_checked_slot_typed a 0 < 0
          · rw [dite_eq_left hneg] at hreq
            have hm1 : r = kafka_checked_result_typed a (kafka_checked_slot_typed a 0) 0 0 0 0 0 0 0 := by
              with_reducible exact hreq.symm
            rw [hm1]
            have hr := hres_all a (kafka_checked_slot_typed a 0) 0 0 0 0 0 0 0 ha_len
            exact ⟨by rw [hr.1, hs0.1], by rw [hr.2.1, hs0.2],
              Or.inr ⟨by rw [hr.2.2.1]; exact hneg, hr.2.2.2.1, hr.2.2.2.2.1, hr.2.2.2.2.2.1,
                hr.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.2.1, hr.2.2.2.2.2.2.2.2.2⟩,
              fun h => absurd h heq⟩
          · rw [dite_eq_right hneg] at hreq
            have hsub : ((n + 1 : Nat) : Int) - 1 = (n : Int) := by omega
            simp only [hsub] at hreq
            subst hreq
            have hrec := ih (kafka_checked_slot_typed a 0) (fr0 + 1) a ha_len
            exact ⟨by rw [hrec.1, hs0.1], by rw [hrec.2.1, hs0.2], hrec.2.2.1, fun h => absurd h heq⟩
  have hmain := hind rem.toNat p frames m hm
  have hrem_eq : rem = (rem.toNat : Int) := by omega
  have hrew : kafka_checked_stream_loop_typed b start p e f mf mfs frames m rem (by omega) =
      kafka_checked_stream_loop_typed b start p e f mf mfs frames m (rem.toNat : Int) (by omega) := by
    simp only [← hrem_eq]
  refine ⟨by rw [hrew]; exact hmain.1, by rw [hrew]; exact hmain.2.1,
    by rw [hrew]; exact hmain.2.2.1, by rw [hrew]; exact hmain.2.2.2, ?_, ?_⟩
  · intro ⟨hne, hpos, hcap⟩
    rw [kafka_checked_stream_loop_typed]
    simp only [hne, show ¬rem ≤ 0 by omega, hcap, ↓reduceDIte]
  · intro ⟨hne, hpos, hlt⟩ a nxt hneg
    rw [kafka_checked_stream_loop_typed]
    simp only [hne, show ¬rem ≤ 0 by omega, show ¬frames ≥ mfs by omega, ↓reduceDIte]
    rw [dite_eq_left hneg]

-- Universal RecordBatch v2 rejection contract covering truncation, offsets, flags, timestamps, CRC, and compression.
theorem batch_header_reject_universal (b : List Int) (p e : Int) (strict chk : Bool) :
    let avail := e - p
    let blen := kafka_checked_i32be_typed b (p + 8)
    let magic := kafka_checked_oct_typed b (p + 16)
    let crc := kafka_checked_u32be_typed b (p + 17)
    let attrs := kafka_checked_u16be_typed b (p + 21)
    let lod := kafka_checked_i32be_typed b (p + 23)
    let rcnt := kafka_checked_i32be_typed b (p + 57)
    let badHdr := rcnt < 0 ∨ blen < 49 ∨ 12 + blen ≠ avail ∨ magic ≠ 2 ∨
      kafka_checked_batch_attrs_check_typed attrs strict ≠ 0 ∨ lod < 0 ∨
      (strict = true ∧ aFxAndInt attrs 72 = 0 ∧ kafka_checked_i64be_ge_p_typed b (p + 35) (p + 27) = false)
    (avail < 61 → kafka_checked_batch_check_typed b p e strict chk = -8) ∧
    (avail ≥ 61 ∧ badHdr → kafka_checked_batch_check_typed b p e strict chk = -8) ∧
    (avail ≥ 61 ∧ ¬badHdr ∧ chk = true ∧ kafka_checked_kafka_crc32c_typed b (p + 21) e ≠ crc →
      kafka_checked_batch_check_typed b p e strict chk = -9) ∧
    (avail ≥ 61 ∧ ¬badHdr ∧ (chk = false ∨ kafka_checked_kafka_crc32c_typed b (p + 21) e = crc) ∧
      aFxAndInt attrs 7 ≠ 0 ∧ ((rcnt > 0 ∧ blen = 49) ∨ (rcnt = 0 ∧ blen > 49)) →
      kafka_checked_batch_check_typed b p e strict chk = -8) := by
  have hif : ∀ {P1 P2 P3 P4 P5 P6 P7 : Prop} [Decidable P1] [Decidable P2] [Decidable P3]
      [Decidable P4] [Decidable P5] [Decidable P6] [Decidable P7] (b8 : Bool),
      ((if _h : P1 then true else if _h : P2 then true else if _h : P3 then true
        else if _h : P4 then true else if _h : P5 then true
        else if _h : P6 then (if _h : P7 then b8 else false) else false) = true) ↔
      (P1 ∨ P2 ∨ P3 ∨ P4 ∨ P5 ∨ (P6 ∧ P7 ∧ b8 = true)) := by
    intro P1 P2 P3 P4 P5 P6 P7 _ _ _ _ _ _ _ b8
    by_cases h1 : P1 <;> simp [h1]
  have hhdr_iff :
      ((if _h : kafka_checked_i32be_typed b (p + 8) < 49 then true
        else if _h : (!decide (12 + kafka_checked_i32be_typed b (p + 8) = e - p)) = true then true
        else if _h : (!decide (kafka_checked_oct_typed b (p + 16) = 2)) = true then true
        else if _h : (!decide (kafka_checked_batch_attrs_check_typed (kafka_checked_u16be_typed b (p + 21)) strict = 0)) = true then true
        else if _h : kafka_checked_i32be_typed b (p + 23) < 0 then true
        else if _h : strict = true then
          if _h : (!kafka_checked_bit_p_typed (kafka_checked_u16be_typed b (p + 21)) 72) = true then
            !kafka_checked_i64be_ge_p_typed b (p + 35) (p + 27)
          else false
        else false) = true) ↔
      (kafka_checked_i32be_typed b (p + 8) < 49 ∨
       12 + kafka_checked_i32be_typed b (p + 8) ≠ e - p ∨
       kafka_checked_oct_typed b (p + 16) ≠ 2 ∨
       kafka_checked_batch_attrs_check_typed (kafka_checked_u16be_typed b (p + 21)) strict ≠ 0 ∨
       kafka_checked_i32be_typed b (p + 23) < 0 ∨
       (strict = true ∧ aFxAndInt (kafka_checked_u16be_typed b (p + 21)) 72 = 0 ∧
        kafka_checked_i64be_ge_p_typed b (p + 35) (p + 27) = false)) := by
    rw [hif]
    simp only [kafka_checked_bit_p_typed, Bool.not_not, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro hlt
    unfold kafka_checked_batch_check_typed
    dsimp only
    rw [dite_eq_left hlt]
  · intro ⟨hge, hbad⟩
    unfold kafka_checked_batch_check_typed
    rw [dite_eq_right (by omega)]
    dsimp only
    by_cases hrc : kafka_checked_i32be_typed b (p + 57) < 0
    · rw [dite_eq_left hrc]
    · rw [dite_eq_right hrc]
      have hb2 : kafka_checked_i32be_typed b (p + 8) < 49 ∨
          12 + kafka_checked_i32be_typed b (p + 8) ≠ e - p ∨
          kafka_checked_oct_typed b (p + 16) ≠ 2 ∨
          kafka_checked_batch_attrs_check_typed (kafka_checked_u16be_typed b (p + 21)) strict ≠ 0 ∨
          kafka_checked_i32be_typed b (p + 23) < 0 ∨
          (strict = true ∧ aFxAndInt (kafka_checked_u16be_typed b (p + 21)) 72 = 0 ∧
           kafka_checked_i64be_ge_p_typed b (p + 35) (p + 27) = false) := by
        rcases hbad with h | h
        · exact absurd h hrc
        · exact h
      rw [dite_eq_left (hhdr_iff.mpr hb2)]
  · intro ⟨hge, hgood, hchk, hcrc⟩
    unfold kafka_checked_batch_check_typed
    rw [dite_eq_right (by omega)]
    dsimp only
    have hrc : ¬kafka_checked_i32be_typed b (p + 57) < 0 := fun h => hgood (Or.inl h)
    have hhdr : ¬((if _h : kafka_checked_i32be_typed b (p + 8) < 49 then true
        else if _h : (!decide (12 + kafka_checked_i32be_typed b (p + 8) = e - p)) = true then true
        else if _h : (!decide (kafka_checked_oct_typed b (p + 16) = 2)) = true then true
        else if _h : (!decide (kafka_checked_batch_attrs_check_typed (kafka_checked_u16be_typed b (p + 21)) strict = 0)) = true then true
        else if _h : kafka_checked_i32be_typed b (p + 23) < 0 then true
        else if _h : strict = true then
          if _h : (!kafka_checked_bit_p_typed (kafka_checked_u16be_typed b (p + 21)) 72) = true then
            !kafka_checked_i64be_ge_p_typed b (p + 35) (p + 27)
          else false
        else false) = true) := fun h => hgood (Or.inr (hhdr_iff.mp h))
    rw [dite_eq_right hrc, dite_eq_right hhdr]
    rw [dite_eq_left (by simp only [hchk, ↓reduceDIte, Bool.not_eq_true', decide_eq_false_iff_not]; exact hcrc)]
  · intro ⟨hge, hgood, hcrcOk, hcomp, hmis⟩
    unfold kafka_checked_batch_check_typed
    rw [dite_eq_right (by omega)]
    dsimp only
    have hrc : ¬kafka_checked_i32be_typed b (p + 57) < 0 := fun h => hgood (Or.inl h)
    have hhdr : ¬((if _h : kafka_checked_i32be_typed b (p + 8) < 49 then true
        else if _h : (!decide (12 + kafka_checked_i32be_typed b (p + 8) = e - p)) = true then true
        else if _h : (!decide (kafka_checked_oct_typed b (p + 16) = 2)) = true then true
        else if _h : (!decide (kafka_checked_batch_attrs_check_typed (kafka_checked_u16be_typed b (p + 21)) strict = 0)) = true then true
        else if _h : kafka_checked_i32be_typed b (p + 23) < 0 then true
        else if _h : strict = true then
          if _h : (!kafka_checked_bit_p_typed (kafka_checked_u16be_typed b (p + 21)) 72) = true then
            !kafka_checked_i64be_ge_p_typed b (p + 35) (p + 27)
          else false
        else false) = true) := fun h => hgood (Or.inr (hhdr_iff.mp h))
    rw [dite_eq_right hrc, dite_eq_right hhdr]
    rw [dite_eq_right (by
      rcases hcrcOk with hf | heq
      · simp only [hf, Bool.false_eq_true, ↓reduceDIte, not_false_eq_true]
      · split
        · simp only [heq, decide_true, Bool.not_true, Bool.false_eq_true, not_false_eq_true]
        · simp only [Bool.false_eq_true, not_false_eq_true])]
    rw [dite_eq_right hcomp]
    rw [dite_eq_left (by simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; exact hmis)]

-- Wire-level canonical varint32, varint56, and 1..10-byte varlong64 boundary vectors.
theorem uvarint_and_varlong64_vectors :
    kafka_checked_kafka_read_uvarint32_typed [5] (-1) 1 = -4 ∧
    kafka_checked_kafka_read_uvarint56_typed [5] (-1) 1 = -4 ∧
    kafka_checked_kafka_read_uvarint32_typed [] 0 1 = -4 ∧
    kafka_checked_kafka_read_uvarint32_typed [0] 0 1 = 0 ∧
    kafka_checked_kafka_read_uvarint32_typed [127] 0 1 = 127 ∧
    kafka_checked_kafka_read_uvarint32_typed [128, 1] 0 2 = 128 ∧
    kafka_checked_kafka_read_uvarint32_typed [255, 255, 255, 255, 15] 0 5 = 4294967295 ∧
    kafka_checked_kafka_read_uvarint32_typed [128, 0] 0 2 = -4 ∧
    kafka_checked_kafka_read_uvarint32_typed [128] 0 1 = -4 ∧
    kafka_checked_kafka_read_uvarint32_typed [128, 128, 128, 128, 16] 0 5 = -4 ∧
    kafka_checked_kafka_read_uvarint32_typed [128, 128, 128, 128, 0] 0 5 = -4 ∧
    kafka_checked_kafka_read_uvarint32_typed [255, 255, 255, 255, 255, 1] 0 6 = -4 ∧
    kafka_checked_kafka_read_uvarint56_typed [255, 255, 255, 255, 255, 255, 255, 127] 0 8 = 72057594037927935 ∧
    kafka_checked_kafka_read_uvarint56_typed [255, 255, 255, 255, 255, 255, 255, 255, 1] 0 9 = -4 ∧
    kafka_checked_skip_varlong64_typed [0] 0 1 = 1 ∧
    kafka_checked_skip_varlong64_typed [128, 0] 0 2 = -4 ∧
    kafka_checked_skip_varlong64_typed [128, 128, 128, 128, 128, 128, 128, 128, 1] 0 9 = 9 ∧
    kafka_checked_skip_varlong64_typed [128, 128, 128, 128, 128, 128, 128, 128, 0] 0 9 = -4 ∧
    kafka_checked_skip_varlong64_typed [128, 128, 128, 128, 128, 128, 128, 128, 128, 1] 0 10 = 10 ∧
    kafka_checked_skip_varlong64_typed [255, 255, 255, 255, 255, 255, 255, 255, 255, 1] 0 10 = 10 ∧
    kafka_checked_skip_varlong64_typed [128, 128, 128, 128, 128, 128, 128, 128, 128, 0] 0 10 = -4 ∧
    kafka_checked_skip_varlong64_typed [128, 128, 128, 128, 128, 128, 128, 128, 128, 2] 0 10 = -4 ∧
    kafka_checked_skip_varlong64_typed [255, 255, 255, 255, 255, 255, 255, 255, 255, 255, 1] 0 11 = -4 := by
  decide +kernel

-- NULLABLE_STRING, COMPACT_STRING, COMPACT_ARRAY (31-bit int32 bound), UTF-8 continuations, and bounds.
theorem nullable_and_compact_strings :
    kafka_checked_kafka_validate_nullable_string_typed [0, 0] (-1) 2 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 0] (-1152921504606846976) 1 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 0] 1 (-1152921504606846976) true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 0] 0 3 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0] 0 1 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [255, 255] 0 1 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [255, 255] 0 2 true = 2 ∧
    kafka_checked_kafka_validate_nullable_string_typed [255, 254] 0 2 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 5, 97, 98] 0 4 false = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 97, 0, 99] 0 5 false = 5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 97, 0, 99] 0 5 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 237, 160, 128] 0 5 false = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 226, 130, 40] 0 5 false = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 4, 240, 159, 152, 40] 0 6 false = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 4, 240, 159, 40, 128] 0 6 false = -5 ∧
    kafka_checked_kafka_validate_compact_string_typed [0] 0 1 true true = 1 ∧
    kafka_checked_kafka_validate_compact_string_typed [0] 0 1 false true = -5 ∧
    kafka_checked_kafka_validate_compact_string_typed [1] 0 1 false true = 1 ∧
    kafka_checked_kafka_validate_compact_string_typed [4, 97, 98, 99] 0 4 false true = 4 ∧
    kafka_checked_kafka_validate_compact_string_typed [6, 97, 98] 0 3 false false = -5 ∧
    kafka_checked_kafka_validate_compact_string_typed [128, 0] 0 2 true true = -4 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [0] 0 1 true = -1 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [0] 0 1 false = -5 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [5] 0 1 false = 4 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [128, 128, 128, 128, 8] 0 5 false = 2147483647 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [129, 128, 128, 128, 8] 0 5 false = -5 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [255, 255, 255, 255, 15] 0 5 false = -5 := by
  decide +kernel

-- KIP-482 TAG_BUFFER monotonicity, 31-bit signed int32 tag_id boundary, count/size bounds.
theorem tag_buffer_monotonic :
    kafka_checked_kafka_validate_tag_buffer_typed [0] 0 1 = 1 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [2, 0, 1, 170, 3, 2, 187, 204] 0 8 = 8 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [2, 1, 0, 1, 0] 0 5 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [2, 2, 0, 1, 0] 0 5 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [1, 0, 5, 170] 0 4 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [5, 0, 0] 0 3 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [1, 255, 255, 255, 255, 7, 0] 0 7 = 7 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [1, 128, 128, 128, 128, 8, 0] 0 7 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [1, 255, 255, 255, 255, 15, 0] 0 7 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [1, 0, 128, 0] 0 4 = -4 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [128, 0] 0 2 = -4 := by
  decide +kernel

-- Standard iSCSI CRC-32C vector ("123456789" -> 0xE3069283 = 3808858755) and extreme span checks.
theorem crc32c_iscsi_vector :
    kafka_checked_kafka_crc32c_typed [49, 50, 51, 52, 53, 54, 55, 56, 57] 0 9 = 3808858755 ∧
    kafka_checked_kafka_crc32c_typed [49, 50] 0 0 = 0 ∧
    kafka_checked_kafka_crc32c_typed [49] (-1) 1 = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] (-1152921504606846976) 1 = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] 1 (-1152921504606846976) = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] 0 1152921504606846975 = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] 1 0 = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] 0 2 = -2 := by
  decide +kernel

-- RequestHeader v0/v1/v2, ResponseHeader v0/v1, truncation, neg api_ver, multi-frame tag sum, slice, ALLOW-BODY.
theorem request_response_headers_exact :
    let r2a := [0, 0, 0, 14, 0, 18, 0, 3, 0, 0, 0, 7, 255, 255, 1, 0, 1, 170]
    let r2b := [0, 0, 0, 17, 0, 18, 0, 3, 0, 0, 0, 8, 0, 1, 97, 2, 0, 1, 170, 1, 0]
    let p1a := [0, 0, 0, 8, 0, 0, 0, 42, 1, 0, 1, 170]
    let p1b := [0, 0, 0, 10, 0, 0, 0, 43, 2, 0, 1, 170, 5, 0]
    let pad := [222, 173, 190, 239, 0, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 7]
    kafka_checked_kafka_validate_typed [0, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 7] 0 12 2 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 7, 0, 3, 0, 1, 0, 0, 0] 0 11 2 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 9, 0, 3, 0, 1, 0, 0, 0, 7, 0] 0 13 2 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 9, 0, 3, 0, 1, 0, 0, 0, 7, 99] 0 13 66 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 8, 255, 255, 0, 1, 0, 0, 0, 7] 0 12 2 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 8, 0, 3, 255, 255, 0, 0, 0, 7] 0 12 2 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 10, 0, 3, 0, 8, 0, 0, 0, 7, 255, 255] 0 14 6 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 11, 0, 18, 0, 3, 0, 0, 0, 7, 255, 255, 0] 0 15 10 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 12, 0, 18, 0, 3, 0, 0, 0, 7, 255, 255, 0, 99] 0 16 10 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 12, 0, 18, 0, 3, 0, 0, 0, 7, 255, 255, 0, 99] 0 16 74 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 3, 0, 0, 42] 0 7 3 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 4, 0, 0, 0, 42] 0 8 3 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 5, 0, 0, 0, 42, 0] 0 9 3 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 6, 0, 0, 0, 42, 17, 18] 0 10 67 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 5, 0, 0, 0, 42, 0] 0 9 7 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 6, 0, 0, 0, 42, 0, 99] 0 10 7 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 6, 0, 0, 0, 42, 0, 99] 0 10 71 64 4 64 = 0 ∧
    kafka_checked_kafka_parse_request_header_typed [0, 18, 0, 3, 0, 0, 0, 7, 0, 1, 97, 0, 99] 0 13 2 true = 12 ∧
    kafka_checked_kafka_parse_response_header_typed [0, 0, 0, 42, 1, 0, 1, 170, 99] 0 9 1 = 8 ∧
    kafka_checked_kafka_validate_into_typed pad 4 16 2 64 4 64 [9, 9, 9, 9, 9, 9, 9, 9, 77] = [0, 1, 12, 3, 7, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (r2a ++ r2b) 0 39 10 64 4 64 [9, 9, 9, 9, 9, 9, 9, 9, 77] = [0, 2, 39, 18, 8, 3, 2, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (p1a ++ p1b) 0 26 7 64 4 64 [9, 9, 9, 9, 9, 9, 9, 9, 77] = [0, 2, 26, -1, 43, 3, 1, 0, 77] := by
  decide +kernel

-- Multi-frame TCP streams commit all 8 slots atomically, enforce FLAG-STRICT on framed batches, and rollback.
theorem atomic_stream_rollback :
    let f1 := [0, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 42]
    let fbad := [0, 0, 0, 8, 255, 255, 0, 1, 0, 0, 0, 42]
    let fneg := [128, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 42]
    let rb := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 100 100 (-1) (-1) (-1) 0 []
    let frRes := kafka_checked_kafka_encode_frame_typed (aU8VecSetTyped rb 22 128) 128
    let m0 := [9, 9, 9, 9, 9, 9, 9, 9, 77]
    kafka_checked_kafka_validate_into_typed (f1 ++ f1) 0 24 0 16 2 24 m0 = [0, 2, 24, 3, 42, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (f1 ++ fbad) 0 24 0 16 4 64 m0 = [-7, 0, 0, 0, 0, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (f1 ++ fneg) 0 24 0 16 4 64 m0 = [-3, 0, 0, 0, 0, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (f1 ++ f1) 0 24 0 16 1 64 m0 = [-11, 0, 0, 0, 0, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_typed frRes 0 65 34 128 1 128 = -8 ∧
    kafka_checked_kafka_validate_typed frRes 0 65 32 128 1 128 = 0 := by
  decide +kernel

-- RecordBatch v2 header, magic==2, CRC-32C toggle, reserved 0xFF80, broker flags, offsets, compression, metadata slots.
theorem record_batch_v2_soundness :
    let rb := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 100 100 (-1) (-1) (-1) 0 []
    let badCrc := aU8VecSetTyped rb 22 8
    let badMagic := aU8VecSetTyped rb 16 1
    let badCodec := aU8VecSetTyped rb 22 5
    let badRes7 := aU8VecSetTyped rb 22 128
    let badRes8 := aU8VecSetTyped rb 21 1
    let badRes9 := aU8VecSetTyped rb 21 2
    let kraftCtrl := aU8VecSetTyped rb 22 32
    let delHoriz := aU8VecSetTyped rb 22 64
    let badTs := aU8VecSetTyped rb 34 101
    let logAppendTs := aU8VecSetTyped (aU8VecSetTyped rb 22 8) 34 101
    let delHorizTs := aU8VecSetTyped (aU8VecSetTyped rb 22 64) 34 101
    let negLod := aU8VecSetTyped rb 23 255
    let negRcnt := aU8VecSetTyped rb 57 255
    let compEmpty := aU8VecSetTyped (aU8VecSetTyped rb 22 1) 60 1
    let compNonEmpty := aU8VecSetTyped (aU8VecSetTyped (rb ++ [42]) 11 50) 22 1
    let compOk := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 1 0 100 100 (-1) (-1) (-1) 1 [31, 139, 8, 0]
    let compCrc := kafka_checked_kafka_crc32c_typed compOk 21 65
    let comp2 := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 2 0 100 100 (-1) (-1) (-1) 2 [1, 2, 3, 4]
    let frMix := kafka_checked_kafka_encode_frame_typed comp2 256 ++ kafka_checked_kafka_encode_frame_typed compOk 256
    kafka_checked_kafka_validate_batch_typed rb 0 61 18 = 0 ∧
    kafka_checked_kafka_validate_batch_typed rb 0 60 18 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badCrc 0 61 18 = -9 ∧
    kafka_checked_kafka_validate_batch_typed badCrc 0 61 2 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badMagic 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badCodec 0 61 0 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badRes7 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badRes7 0 61 0 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badRes8 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badRes9 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed kraftCtrl 0 61 2 = 0 ∧
    kafka_checked_kafka_validate_batch_typed delHoriz 0 61 2 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badTs 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badTs 0 61 0 = 0 ∧
    kafka_checked_kafka_validate_batch_typed logAppendTs 0 61 2 = 0 ∧
    kafka_checked_kafka_validate_batch_typed delHorizTs 0 61 2 = 0 ∧
    kafka_checked_kafka_validate_batch_typed negLod 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed negRcnt 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed compEmpty 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed compNonEmpty 0 62 2 = -8 ∧
    kafka_checked_kafka_validate_batch_into_typed compOk 0 65 18 [9, 9, 9, 9, 9, 9, 9, 9, 91] = [0, 1, 65, 2, 1, 1, 1, compCrc, 91] ∧
    kafka_checked_kafka_validate_into_typed frMix 0 138 50 256 4 256 [9, 9, 9, 9, 9, 9, 9, 9, 88] = [0, 2, 138, 2, 1, 3, 1, compCrc, 88] := by
  decide +kernel

-- Uncompressed Record v2 validation: 9/10-byte timestampDelta, strict attrs, offsetDelta, neg key len, header UTF-8, trailing bytes.
theorem record_v2_validation :
    let goodRec := [32, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let rec9 := [28, 0, 128, 128, 128, 128, 128, 128, 128, 128, 1, 0, 1, 1, 0]
    let rec10 := [30, 0, 128, 128, 128, 128, 128, 128, 128, 128, 128, 1, 0, 1, 1, 0]
    let rec10Bad := [30, 0, 128, 128, 128, 128, 128, 128, 128, 128, 128, 2, 0, 1, 1, 0]
    let badAttr := [32, 1, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let negOff := [32, 0, 0, 1, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let badOff := [32, 0, 0, 2, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let negKey := [10, 0, 0, 2, 3, 0]
    let badHdrKey := [32, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 1, 104, 49, 4, 118, 50]
    let nulHdrKey := [32, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 0, 4, 118, 50]
    let utf8HdrKey := [32, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 192, 175, 4, 118, 50]
    let trailing := [34, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50, 0]
    kafka_checked_record_v2_end_typed goodRec 0 17 0 true = 17 ∧
    kafka_checked_record_v2_end_typed rec9 0 15 0 true = 15 ∧
    kafka_checked_record_v2_end_typed rec10 0 16 0 true = 16 ∧
    kafka_checked_record_v2_end_typed rec10Bad 0 16 0 true = -4 ∧
    kafka_checked_record_v2_end_typed badAttr 0 17 0 true = -10 ∧
    kafka_checked_record_v2_end_typed badAttr 0 17 0 false = 17 ∧
    kafka_checked_record_v2_end_typed negOff 0 17 0 true = -10 ∧
    kafka_checked_record_v2_end_typed badOff 0 17 0 true = -10 ∧
    kafka_checked_record_v2_end_typed negKey 0 6 1 true = -10 ∧
    kafka_checked_record_v2_end_typed badHdrKey 0 17 0 true = -10 ∧
    kafka_checked_record_v2_end_typed nulHdrKey 0 17 0 true = -5 ∧
    kafka_checked_record_v2_end_typed nulHdrKey 0 17 0 false = 17 ∧
    kafka_checked_record_v2_end_typed utf8HdrKey 0 17 0 false = -5 ∧
    kafka_checked_record_v2_end_typed trailing 0 18 0 true = -10 ∧
    kafka_checked_records_loop_typed (goodRec ++ [0]) 0 18 0 true 1 (by decide) = -10 := by
  decide +kernel

-- Checked varint encoders roundtrip canonically and reject out-of-range inputs with empty vectors.
theorem varint_encoder_roundtrip :
    let e0 := kafka_checked_kafka_encode_uvarint32_typed 0
    let eMax := kafka_checked_kafka_encode_uvarint32_typed 4294967295
    let sMin := kafka_checked_kafka_encode_varint32_typed (-2147483648)
    let lMin := kafka_checked_kafka_encode_varlong56_typed (-36028797018963968)
    kafka_checked_kafka_read_uvarint32_typed e0 0 (aU8VecLenTyped e0) = 0 ∧
    kafka_checked_kafka_read_uvarint32_typed eMax 0 (aU8VecLenTyped eMax) = 4294967295 ∧
    kafka_checked_kafka_zigzag_decode_typed (kafka_checked_kafka_read_uvarint32_typed sMin 0 (aU8VecLenTyped sMin)) = -2147483648 ∧
    kafka_checked_kafka_zigzag_decode_typed (kafka_checked_kafka_read_uvarint56_typed lMin 0 (aU8VecLenTyped lMin)) = -36028797018963968 ∧
    kafka_checked_kafka_encode_uvarint32_typed (-1) = [] ∧
    kafka_checked_kafka_encode_uvarint32_typed 4294967296 = [] ∧
    kafka_checked_kafka_encode_varint32_typed (-2147483649) = [] ∧
    kafka_checked_kafka_encode_varint32_typed 2147483648 = [] ∧
    kafka_checked_kafka_encode_varlong56_typed (-36028797018963969) = [] ∧
    kafka_checked_kafka_encode_varlong56_typed 36028797018963968 = [] := by
  decide +kernel

-- Checked frame, RequestHeader v0/v1/v2, and ResponseHeader v0/v1 encoders roundtrip and fail closed.
theorem header_encoder_roundtrip :
    let r0 := kafka_checked_kafka_encode_request_header_typed 0 7 0 7 false [] []
    let r1 := kafka_checked_kafka_encode_request_header_typed 1 3 8 7 true [97, 112, 112] []
    let r2 := kafka_checked_kafka_encode_request_header_typed 2 18 3 7 false [] [0]
    let p0 := kafka_checked_kafka_encode_response_header_typed 0 42 []
    let p1 := kafka_checked_kafka_encode_response_header_typed 1 42 [0]
    kafka_checked_kafka_validate_typed r0 0 (aU8VecLenTyped r0) 2 64 1 64 = 0 ∧
    kafka_checked_kafka_validate_typed r1 0 (aU8VecLenTyped r1) 6 64 1 64 = 0 ∧
    kafka_checked_kafka_validate_typed r2 0 (aU8VecLenTyped r2) 10 64 1 64 = 0 ∧
    kafka_checked_kafka_validate_typed p0 0 (aU8VecLenTyped p0) 3 64 1 64 = 0 ∧
    kafka_checked_kafka_validate_typed p1 0 (aU8VecLenTyped p1) 7 64 1 64 = 0 ∧
    kafka_checked_kafka_encode_frame_typed [] 64 = [] ∧
    kafka_checked_kafka_encode_frame_typed [1, 2, 3] 2 = [] ∧
    kafka_checked_kafka_encode_request_header_typed 1 (-1) 0 1 false [] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 1 65539 1 7 false [] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 1 3 65537 7 false [] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 1 3 1 4294967303 false [] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 1 3 1 (-2147483649) false [] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 1 0 0 1 true [97, 0] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 2 0 9 1 false [] [2, 1, 0, 1, 0] = [] ∧
    kafka_checked_kafka_encode_response_header_typed 2 42 [0] = [] ∧
    kafka_checked_kafka_encode_response_header_typed 0 4294967303 [] = [] ∧
    kafka_checked_kafka_encode_response_header_typed 0 (-2147483649) [] = [] := by
  decide +kernel

-- Checked Record v2 and RecordBatch v2 encoders: byte-exact fields, broker flags, live CRC-32C, fail-closed.
theorem batch_encoder_roundtrip :
    let r0 := kafka_checked_kafka_encode_record_v2_typed 0 5 0 true [107] true [118]
    let rb := kafka_checked_kafka_encode_record_batch_v2_typed 10 1 0 0 1000 1005 (-1) (-1) (-1) 1 r0
    let fr := kafka_checked_kafka_encode_frame_typed rb 256
    let fx := kafka_checked_kafka_encode_record_batch_v2_typed 1108152157446 287454020 64 5 2000 1000 20015998343867 4660 1432778632 0 []
    let la := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 8 0 200 100 (-1) (-1) (-1) 0 []
    let kc := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 32 0 100 100 (-1) (-1) (-1) 0 []
    kafka_checked_kafka_validate_batch_typed rb 0 (aU8VecLenTyped rb) 18 = 0 ∧
    kafka_checked_kafka_validate_typed fr 0 (aU8VecLenTyped fr) 50 256 1 256 = 0 ∧
    kafka_checked_kafka_validate_batch_typed fx 0 61 18 = 0 ∧
    kafka_checked_kafka_validate_batch_typed la 0 61 18 = 0 ∧
    kafka_checked_kafka_validate_batch_typed kc 0 61 18 = 0 ∧
    i64beMath fx 0 = 1108152157446 ∧
    kafka_checked_i32be_typed fx 12 = 287454020 ∧
    kafka_checked_u16be_typed fx 21 = 64 ∧
    kafka_checked_i32be_typed fx 23 = 5 ∧
    i64beMath fx 27 = 2000 ∧
    i64beMath fx 35 = 1000 ∧
    i64beMath fx 43 = 20015998343867 ∧
    kafka_checked_i16be_typed fx 51 = 4660 ∧
    kafka_checked_i32be_typed fx 53 = 1432778632 ∧
    kafka_checked_i32be_typed fx 57 = 0 ∧
    kafka_checked_kafka_encode_record_v2_typed 1 0 0 false [] false [] = [] ∧
    kafka_checked_kafka_encode_record_v2_typed 0 0 (-1) false [] false [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 4294967297 0 0 100 100 (-1) (-1) (-1) 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 4294967296 100 100 (-1) (-1) (-1) 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 100 100 (-1) 65541 (-1) 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 100 100 (-1) (-1) 4294967297 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 100 100 (-1) (-1) (-1) 4294967296 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 5 0 100 100 (-1) (-1) (-1) 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 128 0 100 100 (-1) (-1) (-1) 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 200 100 (-1) (-1) (-1) 0 [] = [] := by
  decide +kernel

#print axioms KafkaCheckedProof.flag_constants
#print axioms KafkaCheckedProof.meta_undersized
#print axioms KafkaCheckedProof.result_slots_and_canary
#print axioms KafkaCheckedProof.preflight_exact
#print axioms KafkaCheckedProof.invalid_policy_rejected
#print axioms KafkaCheckedProof.frame_size_contract
#print axioms KafkaCheckedProof.header_ver_exact
#print axioms KafkaCheckedProof.api_flexible_min_exact
#print axioms KafkaCheckedProof.api_header_versions
#print axioms KafkaCheckedProof.uvarint32_width
#print axioms KafkaCheckedProof.uvarint56_width
#print axioms KafkaCheckedProof.uvar_terminal_canonical
#print axioms KafkaCheckedProof.skip_varlong64_canonical
#print axioms KafkaCheckedProof.zigzag_domain_and_roundtrip
#print axioms KafkaCheckedProof.utf8_pairs_exact
#print axioms KafkaCheckedProof.utf8_continuations_universal
#print axioms KafkaCheckedProof.compact_array_len_contract
#print axioms KafkaCheckedProof.validate_batch_guards_universal
#print axioms KafkaCheckedProof.tag_id_bounds_universal
#print axioms KafkaCheckedProof.crc32c_bit_step
#print axioms KafkaCheckedProof.batch_attrs_policy
#print axioms KafkaCheckedProof.i64be_ge_signed_math
#print axioms KafkaCheckedProof.parse_header_contract
#print axioms KafkaCheckedProof.header_body_mode_contract
#print axioms KafkaCheckedProof.stream_rollback_universal
#print axioms KafkaCheckedProof.batch_header_reject_universal
#print axioms KafkaCheckedProof.uvarint_and_varlong64_vectors
#print axioms KafkaCheckedProof.nullable_and_compact_strings
#print axioms KafkaCheckedProof.tag_buffer_monotonic
#print axioms KafkaCheckedProof.crc32c_iscsi_vector
#print axioms KafkaCheckedProof.request_response_headers_exact
#print axioms KafkaCheckedProof.atomic_stream_rollback
#print axioms KafkaCheckedProof.record_batch_v2_soundness
#print axioms KafkaCheckedProof.record_v2_validation
#print axioms KafkaCheckedProof.varint_encoder_roundtrip
#print axioms KafkaCheckedProof.header_encoder_roundtrip
#print axioms KafkaCheckedProof.batch_encoder_roundtrip

end KafkaCheckedProof
