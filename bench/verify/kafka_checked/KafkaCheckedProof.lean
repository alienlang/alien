-- @alien-proof: extracted
-- Apache Kafka binary wire protocol and RecordBatch v2 (KIP-98 / KIP-482).
-- Imports only the mechanical --typed extraction (zero AValModel, zero overrides).
-- Clean-room methodology inspired by https://github.com/anthropics/rattle.
import KafkaCheckedExtracted

namespace KafkaCheckedProof
open AlienPrelude KafkaCheckedExtracted
set_option linter.unusedSimpArgs false

-- Policy bitmask constants are pairwise disjoint powers of two.
theorem flag_constants :
    kafka_checked_flag_response_typed = 1 ∧
    kafka_checked_flag_strict_typed = 2 ∧
    kafka_checked_flag_header_v1_typed = 4 ∧
    kafka_checked_flag_header_v2_typed = 8 ∧
    kafka_checked_flag_check_crc_typed = 16 ∧
    kafka_checked_flag_record_batch_typed = 32 := by decide +kernel

-- Undersized metadata buffers always fail closed with -1 and are never mutated.
theorem meta_undersized (b m : List Int) (p e f mf mfs mb : Int)
    (h : aI64VecLenTyped m < 8) :
    kafka_checked_kafka_meta_rc_typed m = -1 ∧
    kafka_checked_kafka_validate_into_typed b p e f mf mfs mb m = m ∧
    kafka_checked_kafka_validate_batch_into_typed b p e f m = m := by
  simp only [kafka_checked_kafka_meta_rc_typed, kafka_checked_kafka_validate_into_typed,
    kafka_checked_kafka_validate_batch_into_typed, h, ↓reduceDIte, and_self]

-- Exact universal front-door contract across all arguments, flags, spans, and caps.
theorem preflight_exact (size p e f mf mfs mb : Int) :
    kafka_checked_preflight_typed size p e f mf mfs mb =
      if p < 0 ∨ e < p ∨ f < 0 ∨ f > 63 ∨ mf ≤ 0 ∨ mf > 2147483647 ∨ mfs < 0 ∨ mb < 0 ∨
         (aFxAndInt f 4 ≠ 0 ∧ aFxAndInt f 8 ≠ 0) ∨
         (aFxAndInt f 1 ≠ 0 ∧ aFxAndInt f 8 ≠ 0) ∨
         (aFxAndInt f 32 ≠ 0 ∧ (aFxAndInt f 1 ≠ 0 ∨ aFxAndInt f 4 ≠ 0 ∨ aFxAndInt f 8 ≠ 0))
      then -1
      else if e > size ∨ p = e ∨ e - p > mb then -2
      else if mfs = 0 then -11 else 0 := by
  simp only [kafka_checked_preflight_typed, kafka_checked_bit_p_typed,
    kafka_checked_flag_record_batch_typed, kafka_checked_flag_response_typed,
    kafka_checked_flag_header_v1_typed, kafka_checked_flag_header_v2_typed,
    Bool.not_eq_true', Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    decide_eq_false_iff_not, or_assoc]
  rfl

-- Any out-of-range policy flag is rejected with -1 regardless of wire bytes.
theorem invalid_policy_rejected (b : List Int) (p e f mf mfs mb : Int)
    (bad : f < 0 ∨ f > 63) :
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

-- KIP-482 first flexible version for all 15 standard Kafka API keys.
theorem api_flexible_min_exact (key : Int) :
    kafka_checked_kafka_api_flexible_min_typed key =
      if key = 0 ∨ key = 3 then 9
      else if key = 1 then 12
      else if key = 2 ∨ key = 9 ∨ key = 11 then 6
      else if key = 8 then 8
      else if key = 10 ∨ key = 18 then 3
      else if key = 19 then 5
      else if key = 22 then 2
      else if key = 12 ∨ key = 13 ∨ key = 14 ∨ key = 20 then 4
      else -1 := by
  simp only [kafka_checked_kafka_api_flexible_min_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  rfl

-- RequestHeader and ResponseHeader version selection, including KIP-482 ApiVersions (18) v0 rule.
theorem api_header_versions (key ver : Int) :
    kafka_checked_kafka_request_header_version_typed key ver =
      (if key < 0 ∨ ver < 0 then -1
       else if key = 7 ∧ ver = 0 then 0
       else if kafka_checked_kafka_api_flexible_p_typed key ver = true then 2 else 1) ∧
    kafka_checked_kafka_response_header_version_typed key ver =
      (if key < 0 ∨ ver < 0 then -1
       else if key = 18 then 0
       else if kafka_checked_kafka_api_flexible_p_typed key ver = true then 1 else 0) := by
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

-- Wire-level canonical varint checks: boundaries, non-minimal rejection, b4 <= 0x0F, no overflow.
theorem uvarint_wire_vectors :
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
    kafka_checked_kafka_read_uvarint56_typed [255, 255, 255, 255, 255, 255, 255, 255, 1] 0 9 = -4 := by
  decide +kernel

-- Exact universal bijection of signed zigzag encoding and decoding across the safe 56-bit domain.
theorem zigzag_roundtrip_exact (v u : Int)
    (hv : -36028797018963968 ≤ v ∧ v ≤ 36028797018963967)
    (hu : 0 ≤ u ∧ u ≤ 72057594037927935) :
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
  constructor
  · simp only [kafka_checked_kafka_zigzag_decode_typed, kafka_checked_kafka_zigzag_encode_typed]
    split
    · rename_i hge
      rw [hand1 (2 * v) (by omega) (by omega), hshr1 (2 * v) (by omega) (by omega)]
      simp only [show (2 * v) % 2 = 0 by omega, ↓reduceDIte]
      omega
    · rename_i hlt
      rw [hand1 (-2 * v - 1) (by omega) (by omega), hshr1 (-2 * v - 1) (by omega) (by omega)]
      simp only [show ¬(-2 * v - 1) % 2 = 0 by omega, ↓reduceDIte]
      omega
  · simp only [kafka_checked_kafka_zigzag_decode_typed, kafka_checked_kafka_zigzag_encode_typed,
      hand1 u (by omega) (by omega), hshr1 u (by omega) (by omega)]
    split <;> split <;> omega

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

-- ASCII scalars reject NUL/C0/DEL iff strict is enabled.
theorem utf8_ascii_strict (b : List Int) (p e : Int) (strict : Bool)
    (h : kafka_checked_oct_typed b p < 128) :
    kafka_checked_utf8_scalar_width_typed b p e strict =
      if strict = true ∧ (kafka_checked_oct_typed b p < 32 ∨ kafka_checked_oct_typed b p = 127)
      then -5 else 1 := by
  simp only [kafka_checked_utf8_scalar_width_typed, Bool.and_eq_true, Bool.or_eq_true,
    decide_eq_true_eq, h, ↓reduceDIte]
  rfl

-- NULLABLE_STRING, COMPACT_STRING, COMPACT_NULLABLE_STRING, and COMPACT_ARRAY wire checks.
theorem nullable_and_compact_strings :
    kafka_checked_kafka_validate_nullable_string_typed [255, 255] 0 2 true = 2 ∧
    kafka_checked_kafka_validate_nullable_string_typed [255, 254] 0 2 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 97, 0, 99] 0 5 false = 5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 97, 0, 99] 0 5 true = -5 ∧
    kafka_checked_kafka_validate_nullable_string_typed [0, 3, 237, 160, 128] 0 5 false = -5 ∧
    kafka_checked_kafka_validate_compact_string_typed [0] 0 1 true true = 1 ∧
    kafka_checked_kafka_validate_compact_string_typed [0] 0 1 false true = -5 ∧
    kafka_checked_kafka_validate_compact_string_typed [1] 0 1 false true = 1 ∧
    kafka_checked_kafka_validate_compact_string_typed [4, 97, 98, 99] 0 4 false true = 4 ∧
    kafka_checked_kafka_validate_compact_string_typed [128, 0] 0 2 true true = -4 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [0] 0 1 true = -1 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [0] 0 1 false = -5 ∧
    kafka_checked_kafka_validate_compact_array_len_typed [5] 0 1 false = 4 := by
  decide +kernel

-- KIP-482 TAG_BUFFER monotonicity, duplicate rejection, out-of-order rejection, and size bounds.
theorem tag_buffer_monotonic :
    kafka_checked_kafka_validate_tag_buffer_typed [0] 0 1 = 1 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [2, 0, 1, 170, 3, 2, 187, 204] 0 8 = 8 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [2, 1, 0, 1, 0] 0 5 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [2, 2, 0, 1, 0] 0 5 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [1, 0, 5, 170] 0 4 = -6 ∧
    kafka_checked_kafka_validate_tag_buffer_typed [128, 0] 0 2 = -4 := by
  decide +kernel

-- Exact reflected Castagnoli polynomial (0x82F63B78 = 2197175160) bit-step contract.
theorem crc32c_bit_step (c : Int) :
    kafka_checked_crc_bit_typed c =
      if aFxAndInt c 1 = 1 then aFxXorInt (aFxShrInt c 1) 2197175160 else aFxShrInt c 1 := by
  simp only [kafka_checked_crc_bit_typed]
  rfl

-- Standard iSCSI CRC-32C vector ("123456789" -> 0xE3069283 = 3808858755) and span checks.
theorem crc32c_iscsi_vector :
    kafka_checked_kafka_crc32c_typed [49, 50, 51, 52, 53, 54, 55, 56, 57] 0 9 = 3808858755 ∧
    kafka_checked_kafka_crc32c_typed [49, 50] 0 0 = 0 ∧
    kafka_checked_kafka_crc32c_typed [49] (-1) 1 = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] 1 0 = -2 ∧
    kafka_checked_kafka_crc32c_typed [49] 0 2 = -2 := by
  decide +kernel

-- Exact RecordBatch v2 attributes u16 policy (codec 0..4, strict reserved bits 10..15, control bit).
theorem batch_attrs_policy (attrs : Int) (strict : Bool) :
    kafka_checked_batch_attrs_check_typed attrs strict =
      if attrs < 0 ∨ attrs > 65535 ∨ aFxAndInt attrs 7 > 4 then -8
      else if strict = true ∧ (aFxAndInt attrs 64512 ≠ 0 ∨
                (aFxAndInt attrs 32 ≠ 0 ∧ aFxAndInt attrs 16 = 0)) then -8
      else 0 := by
  simp only [kafka_checked_batch_attrs_check_typed, kafka_checked_bit_p_typed,
    Bool.not_eq_true', Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq,
    decide_eq_false_iff_not, Bool.not_not, or_assoc]
  grind (splits := 24)

-- Exact overflow-free 64-bit signed big-endian comparison contract.
theorem i64be_ge_exact (b : List Int) (p1 p2 : Int) :
    kafka_checked_i64be_ge_p_typed b p1 p2 = true ↔
      kafka_checked_i32be_typed b p1 > kafka_checked_i32be_typed b p2 ∨
      (kafka_checked_i32be_typed b p1 = kafka_checked_i32be_typed b p2 ∧
       kafka_checked_u32be_typed b (p1 + 4) ≥ kafka_checked_u32be_typed b (p2 + 4)) := by
  simp only [kafka_checked_i64be_ge_p_typed, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
  grind

-- RequestHeader v0/v1/v2 and ResponseHeader v0/v1 validation and trailing-garbage rejection.
theorem request_response_headers_exact :
    kafka_checked_kafka_validate_typed [0, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 7] 0 12 2 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 9, 0, 3, 0, 1, 0, 0, 0, 7, 0] 0 13 2 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 8, 255, 255, 0, 1, 0, 0, 0, 7] 0 12 2 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 10, 0, 3, 0, 8, 0, 0, 0, 7, 255, 255] 0 14 6 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 11, 0, 18, 0, 3, 0, 0, 0, 7, 255, 255, 0] 0 15 10 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 12, 0, 18, 0, 3, 0, 0, 0, 7, 255, 255, 0, 99] 0 16 10 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 4, 0, 0, 0, 42] 0 8 3 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 5, 0, 0, 0, 42, 0] 0 9 3 64 4 64 = -7 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 5, 0, 0, 0, 42, 0] 0 9 7 64 4 64 = 0 ∧
    kafka_checked_kafka_validate_typed [0, 0, 0, 6, 0, 0, 0, 42, 0, 99] 0 10 7 64 4 64 = -7 := by
  decide +kernel

-- Multi-frame TCP streams commit atomically and zero all slots 1..7 on any later-frame failure.
theorem atomic_stream_rollback :
    let f1 := [0, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 42]
    let fbad := [0, 0, 0, 8, 255, 255, 0, 1, 0, 0, 0, 42]
    let fneg := [128, 0, 0, 8, 0, 3, 0, 1, 0, 0, 0, 42]
    let m0 := [9, 9, 9, 9, 9, 9, 9, 9, 77]
    kafka_checked_kafka_validate_into_typed (f1 ++ f1) 0 24 0 16 2 24 m0 = [0, 2, 24, 3, 42, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (f1 ++ fbad) 0 24 0 16 4 64 m0 = [-7, 0, 0, 0, 0, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (f1 ++ fneg) 0 24 0 16 4 64 m0 = [-3, 0, 0, 0, 0, 0, 0, 0, 77] ∧
    kafka_checked_kafka_validate_into_typed (f1 ++ f1) 0 24 0 16 1 64 m0 = [-11, 0, 0, 0, 0, 0, 0, 0, 77] := by
  decide +kernel

-- RecordBatch v2 header, magic==2, CRC-32C policy toggle, strict timestamps, and compression checks.
theorem record_batch_v2_soundness :
    let rb := kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 100 100 (-1) (-1) (-1) 0 []
    let badCrc := aU8VecSetTyped rb 22 8
    let badMagic := aU8VecSetTyped rb 16 1
    let badCodec := aU8VecSetTyped rb 22 5
    let badRes := aU8VecSetTyped rb 21 4
    let badCtrl := aU8VecSetTyped rb 22 32
    let badTs := aU8VecSetTyped rb 34 101
    let compEmpty := aU8VecSetTyped (aU8VecSetTyped rb 22 1) 60 1
    kafka_checked_kafka_validate_batch_typed rb 0 61 18 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badCrc 0 61 18 = -9 ∧
    kafka_checked_kafka_validate_batch_typed badCrc 0 61 2 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badMagic 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badCodec 0 61 0 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badRes 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badRes 0 61 0 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badCtrl 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badCtrl 0 61 0 = 0 ∧
    kafka_checked_kafka_validate_batch_typed badTs 0 61 2 = -8 ∧
    kafka_checked_kafka_validate_batch_typed badTs 0 61 0 = 0 ∧
    kafka_checked_kafka_validate_batch_typed compEmpty 0 61 2 = -8 := by
  decide +kernel

-- Uncompressed Record v2 validation: valid key/val/headers, strict attrs, offsetDelta, and trailing bytes.
theorem record_v2_validation :
    let goodRec := [32, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let badAttr := [32, 1, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let badOff := [32, 0, 0, 2, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50]
    let badHdrKey := [32, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 1, 104, 49, 4, 118, 50]
    let trailing := [34, 0, 0, 0, 4, 107, 49, 4, 118, 49, 2, 4, 104, 49, 4, 118, 50, 0]
    kafka_checked_record_v2_end_typed goodRec 0 17 0 true = 17 ∧
    kafka_checked_record_v2_end_typed badAttr 0 17 0 true = -10 ∧
    kafka_checked_record_v2_end_typed badAttr 0 17 0 false = 17 ∧
    kafka_checked_record_v2_end_typed badOff 0 17 0 true = -10 ∧
    kafka_checked_record_v2_end_typed badHdrKey 0 17 0 true = -10 ∧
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
    let r0 := kafka_checked_kafka_encode_request_header_typed 0 3 1 7 false [] []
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
    kafka_checked_kafka_encode_request_header_typed 1 0 0 1 true [97, 0] [] = [] ∧
    kafka_checked_kafka_encode_request_header_typed 2 0 9 1 false [] [2, 1, 0, 1, 0] = [] ∧
    kafka_checked_kafka_encode_response_header_typed 2 42 [0] = [] := by
  decide +kernel

-- Checked Record v2 and RecordBatch v2 encoders (with live CRC-32C) roundtrip and fail closed.
theorem batch_encoder_roundtrip :
    let r0 := kafka_checked_kafka_encode_record_v2_typed 0 5 0 true [107] true [118]
    let rb := kafka_checked_kafka_encode_record_batch_v2_typed 10 1 0 0 1000 1005 (-1) (-1) (-1) 1 r0
    let fr := kafka_checked_kafka_encode_frame_typed rb 256
    kafka_checked_kafka_validate_batch_typed rb 0 (aU8VecLenTyped rb) 18 = 0 ∧
    kafka_checked_kafka_validate_typed fr 0 (aU8VecLenTyped fr) 50 256 1 256 = 0 ∧
    kafka_checked_kafka_encode_record_v2_typed 1 0 0 false [] false [] = [] ∧
    kafka_checked_kafka_encode_record_v2_typed 0 0 (-1) false [] false [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 5 0 100 100 (-1) (-1) (-1) 0 [] = [] ∧
    kafka_checked_kafka_encode_record_batch_v2_typed 0 0 0 0 200 100 (-1) (-1) (-1) 0 [] = [] := by
  decide +kernel

#print axioms KafkaCheckedProof.flag_constants
#print axioms KafkaCheckedProof.meta_undersized
#print axioms KafkaCheckedProof.preflight_exact
#print axioms KafkaCheckedProof.invalid_policy_rejected
#print axioms KafkaCheckedProof.frame_size_contract
#print axioms KafkaCheckedProof.header_ver_exact
#print axioms KafkaCheckedProof.api_flexible_min_exact
#print axioms KafkaCheckedProof.api_header_versions
#print axioms KafkaCheckedProof.uvarint32_width
#print axioms KafkaCheckedProof.uvarint56_width
#print axioms KafkaCheckedProof.uvar_terminal_canonical
#print axioms KafkaCheckedProof.uvarint_wire_vectors
#print axioms KafkaCheckedProof.zigzag_roundtrip_exact
#print axioms KafkaCheckedProof.utf8_pairs_exact
#print axioms KafkaCheckedProof.utf8_ascii_strict
#print axioms KafkaCheckedProof.nullable_and_compact_strings
#print axioms KafkaCheckedProof.tag_buffer_monotonic
#print axioms KafkaCheckedProof.crc32c_bit_step
#print axioms KafkaCheckedProof.crc32c_iscsi_vector
#print axioms KafkaCheckedProof.batch_attrs_policy
#print axioms KafkaCheckedProof.i64be_ge_exact
#print axioms KafkaCheckedProof.request_response_headers_exact
#print axioms KafkaCheckedProof.atomic_stream_rollback
#print axioms KafkaCheckedProof.record_batch_v2_soundness
#print axioms KafkaCheckedProof.record_v2_validation
#print axioms KafkaCheckedProof.varint_encoder_roundtrip
#print axioms KafkaCheckedProof.header_encoder_roundtrip
#print axioms KafkaCheckedProof.batch_encoder_roundtrip

end KafkaCheckedProof
