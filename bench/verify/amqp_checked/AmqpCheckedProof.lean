-- @alien-proof: extracted
-- AMQP 0-9-1 binary wire protocol proofs over the mechanical --typed extraction.
-- Clean-room methodology inspired by https://github.com/anthropics/rattle.
import AmqpCheckedExtracted

namespace AmqpCheckedProof
open AlienPrelude AmqpCheckedExtracted
set_option linter.unusedSimpArgs false

-- Universal front-door argument, budget and strict frame-max preflight contract.
theorem preflight_exact (size p e f mfs mb mf md me mpw : Int) :
    amqp_checked_preflight_typed size p e f mfs mb mf md me mpw =
      if p < 0 ∨ e < p ∨ f < 0 ∨ f > 15 ∨ mfs < 8 ∨ (aFxAndInt f 2 ≠ 0 ∧ mfs < 4096) ∨
         mb < 0 ∨ mf < 0 ∨ md < 0 ∨ me < 0 ∨ mpw < 1 then -1
      else if e > size ∨ p = e ∨ e - p > mb then -2
      else if aFxAndInt f 1 = 0 ∧ mf = 0 then -10 else 0 := by
  simp only [amqp_checked_preflight_typed, amqp_checked_bit_p_typed,
    amqp_checked_flag_strict_typed, amqp_checked_flag_expect_header_typed,
    Bool.not_not, Bool.not_eq_true', decide_eq_false_iff_not,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, or_assoc]
  grind (splits := 32)

-- Any reserved or negative policy mask is rejected before touching input bytes.
theorem invalid_policy (b : List Int) (p e f mfs mb mf md me mpw : Int)
    (bad : f < 0 ∨ f > 15) :
    amqp_checked_amqp_validate_typed b p e f mfs mb mf md me mpw = -1 := by
  have hp : amqp_checked_preflight_typed (aU8VecLenTyped b) p e f mfs mb mf md me mpw = -1 := by
    unfold amqp_checked_preflight_typed
    rw [dite_eq_left (by grind)]
  unfold amqp_checked_amqp_validate_typed amqp_checked_amqp_validate_into_typed
  rw [dite_eq_right (by decide)]
  dsimp only
  rw [dite_eq_left (by rw [hp]; decide), hp]
  rfl

-- Under FLAG-STRICT, max-frame-size below the AMQP 0-9-1 4096 minimum yields -1.
theorem strict_min_frame_size (b : List Int) (p e f mfs mb mf md me mpw : Int)
    (hs : aFxAndInt f 2 ≠ 0) (hl : mfs < 4096) :
    amqp_checked_amqp_validate_typed b p e f mfs mb mf md me mpw = -1 := by
  have hp : amqp_checked_preflight_typed (aU8VecLenTyped b) p e f mfs mb mf md me mpw = -1 := by
    unfold amqp_checked_preflight_typed amqp_checked_bit_p_typed amqp_checked_flag_strict_typed
    rw [dite_eq_left (by grind)]
  unfold amqp_checked_amqp_validate_typed amqp_checked_amqp_validate_into_typed
  rw [dite_eq_right (by decide)]
  dsimp only
  rw [dite_eq_left (by rw [hp]; decide), hp]
  rfl

-- An undersized metadata vector (< 8 slots) can never report success.
theorem undersized_meta (m : List Int) (h : aI64VecLenTyped m < 8) :
    amqp_checked_amqp_meta_rc_typed m = -1 := by
  unfold amqp_checked_amqp_meta_rc_typed
  rw [dite_eq_left h]

-- Exact 8-byte AMQP 0-9-1 protocol header ("AMQP\x00\x00\x09\x01") contract.
theorem protocol_header_exact (b : List Int) (p e : Int) :
    amqp_checked_amqp_validate_protocol_header_typed b p e =
      if p < 0 ∨ e > aU8VecLenTyped b ∨ e - p < 8 then -3
      else if amqp_checked_be32_typed b p = 1095586128 ∧
              amqp_checked_be32_typed b (p + 4) = 2305 then p + 8 else -3 := by
  simp only [amqp_checked_amqp_validate_protocol_header_typed,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, or_assoc]
  grind (splits := 16)

-- Protocol header encoder roundtrips and rejects AMQP 1.0 and truncated headers.
theorem protocol_header_roundtrip :
    amqp_checked_amqp_encode_protocol_header_typed = [65, 77, 81, 80, 0, 0, 9, 1] ∧
    amqp_checked_amqp_validate_protocol_header_typed amqp_checked_amqp_encode_protocol_header_typed 0 8 = 8 ∧
    amqp_checked_amqp_validate_typed amqp_checked_amqp_encode_protocol_header_typed 0 8 1 4096 8 0 0 0 1 = 0 ∧
    amqp_checked_amqp_validate_typed amqp_checked_amqp_encode_protocol_header_typed 0 8 3 4096 8 0 0 0 1 = 0 ∧
    amqp_checked_amqp_validate_protocol_header_typed [65, 77, 81, 80, 3, 1, 0, 0] 0 8 = -3 ∧
    amqp_checked_amqp_validate_protocol_header_typed [65, 77, 81, 80, 0, 1, 0, 0] 0 8 = -3 ∧
    amqp_checked_amqp_validate_protocol_header_typed [65, 77, 81, 80, 0, 0, 9] 0 7 = -3 := by
  decide +kernel

-- Universal AMQP 0-9-1 section 4.2.7 frame type, channel-0, heartbeat and policy contract.
theorem frame_check_exact (ftype ch sz f : Int) :
    amqp_checked_frame_check_typed ftype ch sz f =
      if ftype = 1 then 0
      else if ftype = 2 ∨ ftype = 3 then (if ch = 0 then -4 else 0)
      else if ftype = 8 then
        if ch ≠ 0 ∨ sz ≠ 0 then -4
        else if aFxAndInt f 4 ≠ 0 then -9 else 0
      else -4 := by
  simp only [amqp_checked_frame_check_typed, amqp_checked_bit_p_typed,
    amqp_checked_flag_forbid_heartbeat_typed, Bool.not_eq_true',
    decide_eq_false_iff_not, Bool.or_eq_true, decide_eq_true_eq, ne_eq]
  grind (splits := 24)

-- Canonical HEARTBEAT wire image, strict roundtrip and policy rejection.
theorem heartbeat_roundtrip :
    amqp_checked_amqp_encode_heartbeat_typed = [8, 0, 0, 0, 0, 0, 0, 206] ∧
    amqp_checked_amqp_validate_typed amqp_checked_amqp_encode_heartbeat_typed 0 8 0 8 8 1 0 0 1 = 0 ∧
    amqp_checked_amqp_validate_typed amqp_checked_amqp_encode_heartbeat_typed 0 8 2 4096 8 1 0 0 1 = 0 ∧
    amqp_checked_amqp_validate_typed amqp_checked_amqp_encode_heartbeat_typed 0 8 6 4096 8 1 0 0 1 = -9 ∧
    amqp_checked_amqp_validate_typed [8, 0, 1, 0, 0, 0, 0, 206] 0 8 6 4096 8 1 0 0 1 = -4 ∧
    amqp_checked_amqp_validate_typed [8, 0, 0, 0, 0, 0, 1, 0, 206] 0 9 2 4096 9 1 0 0 1 = -4 := by
  decide +kernel

-- Universal fixed-size AMQP 0-9-1 / RabbitMQ errata field-table scalar tag width contract.
theorem fixed_tag_widths (tag : Int) :
    amqp_checked_fixed_tag_width_typed tag =
      if tag = 86 then 0
      else if tag ∈ [116, 98, 66] then 1
      else if tag ∈ [115, 117] then 2
      else if tag ∈ [73, 105, 102] then 4
      else if tag = 68 then 5
      else if tag ∈ [108, 76, 100, 84] then 8
      else -8 := by
  simp only [amqp_checked_fixed_tag_width_typed, List.mem_cons, List.not_mem_nil,
    or_false, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  rfl

-- Universal scalar field value contract, including strict 't' boolean (0 or 1).
theorem scalar_val_bool_strict (b : List Int) (p stop : Int) (strict : Bool) :
    amqp_checked_scalar_val_end_typed b p stop 116 strict =
      if stop - p < 1 then -8
      else if strict = true ∧ amqp_checked_oct_typed b p > 1 then -8
      else p + 1 := by
  simp only [amqp_checked_scalar_val_end_typed,
    show amqp_checked_fixed_tag_width_typed 116 = 1 by decide,
    show ¬(1 : Int) < 0 by decide, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, false_or, true_and]
  grind (splits := 16)

-- Universal RFC 3629 UTF-8 lead-pair width excluding overlongs, surrogates and > U+10FFFF.
theorem utf8_pairs_exact (x y : Int) :
    amqp_checked_pair_width_typed x y =
      if y < 128 ∨ y > 191 then -7
      else if 194 ≤ x ∧ x ≤ 223 then 2
      else if (224 ≤ x ∧ x ≤ 239) ∧ (x ≠ 224 ∨ y ≥ 160) ∧ (x ≠ 237 ∨ y < 160) then 3
      else if (240 ≤ x ∧ x ≤ 244) ∧ (x ≠ 240 ∨ y ≥ 144) ∧ (x ≠ 244 ∨ y < 144) then 4
      else -7 := by
  simp only [amqp_checked_pair_width_typed, amqp_checked_tail_p_typed,
    Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
    decide_eq_true_eq, Bool.and_eq_false_iff, decide_eq_false_iff_not]
  grind (splits := 24)

-- Universal ASCII and NUL rejection for strict shortstr UTF-8 validation.
theorem ascii_nul_reject (b : List Int) (p e : Int) (h : amqp_checked_oct_typed b p < 128) :
    amqp_checked_scalar_width_typed b p e =
      if amqp_checked_oct_typed b p = 0 then -7 else 1 := by
  simp only [amqp_checked_scalar_width_typed, h, ↓reduceDIte]
  rfl

-- Wire-level shortstr (strict UTF-8 vs raw) and overflow-safe longstr contracts.
theorem shortstr_and_longstr_wire :
    amqp_checked_amqp_validate_shortstr_typed [0] 0 1 true = 1 ∧
    amqp_checked_amqp_validate_shortstr_typed [1, 97] 0 2 true = 2 ∧
    amqp_checked_amqp_validate_shortstr_typed [1, 0] 0 2 true = -7 ∧
    amqp_checked_amqp_validate_shortstr_typed [1, 0] 0 2 false = 2 ∧
    amqp_checked_amqp_validate_shortstr_typed [3, 224, 160, 128] 0 4 true = 4 ∧
    amqp_checked_amqp_validate_shortstr_typed [3, 224, 160, 32] 0 4 true = -7 ∧
    amqp_checked_amqp_validate_shortstr_typed [4, 240, 144, 128, 128] 0 5 true = 5 ∧
    amqp_checked_amqp_validate_shortstr_typed [4, 240, 144, 128, 127] 0 5 true = -7 ∧
    amqp_checked_amqp_validate_shortstr_typed [4, 244, 143, 191, 191] 0 5 true = 5 ∧
    amqp_checked_amqp_validate_shortstr_typed [4, 244, 144, 128, 128] 0 5 true = -7 ∧
    amqp_checked_amqp_validate_shortstr_typed [2, 97] 0 2 true = -7 ∧
    amqp_checked_amqp_validate_longstr_typed [0, 0, 0, 0] 0 4 = 4 ∧
    amqp_checked_amqp_validate_longstr_typed [0, 0, 0, 2, 0, 255] 0 6 = 6 ∧
    amqp_checked_amqp_validate_longstr_typed [255, 255, 255, 255] 0 4 = -7 ∧
    amqp_checked_amqp_validate_longstr_typed [0, 0, 0, 1] 0 4 = -7 ∧
    amqp_checked_amqp_validate_longstr_typed [0, 0, 1] 0 3 = -7 := by
  decide +kernel

-- Error-preserving fixed skip and exact-consumption helpers.
theorem skip_and_exact_end (p stop n err : Int) :
    amqp_checked_skip_fixed_typed p stop n =
      (if p < 0 then p else if stop - p < n then -5 else p + n) ∧
    amqp_checked_exact_end_typed p stop err =
      (if p < 0 then p else if p = stop then 0 else err) := by
  simp only [amqp_checked_skip_fixed_typed, amqp_checked_exact_end_typed]
  exact ⟨rfl, rfl⟩

-- Universal packed-bit octet advance and trailing-byte bounds under FLAG-STRICT.
theorem skip_and_end_bits_exact (b : List Int) (p stop maxBits : Int) (strict : Bool) :
    amqp_checked_skip_bits_typed b p stop strict maxBits =
      (if p < 0 then p
       else if p ≥ stop then -5
       else if strict = true ∧ amqp_checked_oct_typed b p > maxBits then -5
       else p + 1) ∧
    amqp_checked_end_bits_typed b p stop strict maxBits =
      (if p < 0 then p
       else if stop - p ≠ 1 then -5
       else if strict = true ∧ amqp_checked_oct_typed b p > maxBits then -5
       else 0) := by
  refine ⟨?_, ?_⟩
  · simp only [amqp_checked_skip_bits_typed, Bool.and_eq_true, decide_eq_true_eq]
    grind (splits := 16)
  · simp only [amqp_checked_end_bits_typed, amqp_checked_exact_end_typed,
      amqp_checked_skip_bits_typed, Bool.and_eq_true, decide_eq_true_eq]
    grind (splits := 16)

-- Universal property-flags continuation chain base, extension-bit rejection and cap contracts.
theorem prop_words_bounds (b : List Int) (p stop rem : Int) (cont : Bool) (hrem : rem ≥ 0) :
    (stop - p < 2 → amqp_checked_prop_words_typed b p stop rem cont hrem = -6) ∧
    (stop - p ≥ 2 → cont = true → amqp_checked_be16_typed b p ≠ 0 → amqp_checked_be16_typed b p ≠ 1 →
      amqp_checked_prop_words_typed b p stop rem cont hrem = -6) ∧
    (stop - p ≥ 2 → cont = false → aFxAndInt (amqp_checked_be16_typed b p) 1 = 0 →
      amqp_checked_prop_words_typed b p stop rem cont hrem = p + 2) ∧
    (stop - p ≥ 2 → cont = false → aFxAndInt (amqp_checked_be16_typed b p) 1 ≠ 0 → stop - (p + 2) < 2 →
      amqp_checked_prop_words_typed b p stop rem cont hrem = -6) ∧
    (stop - p ≥ 2 → cont = false → aFxAndInt (amqp_checked_be16_typed b p) 1 ≠ 0 → stop - (p + 2) ≥ 2 → rem ≤ 1 →
      amqp_checked_prop_words_typed b p stop rem cont hrem = -10) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro h
    rw [amqp_checked_prop_words_typed, dite_eq_left h]
  · intro h1 hc h0 hne1
    rw [amqp_checked_prop_words_typed]
    simp only [show ¬stop - p < 2 by omega, hc, h0, hne1, ↓reduceDIte,
      Bool.true_and, Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not, ne_eq, not_false_eq_true, and_self]
  · intro h1 hc h2
    rw [amqp_checked_prop_words_typed]
    simp only [amqp_checked_bit_p_typed, show ¬stop - p < 2 by omega, hc, h2,
      ↓reduceDIte, Bool.false_and, Bool.false_eq_true, decide_true, Bool.not_true, Bool.not_false]
  · intro h1 hc h2 h3
    rw [amqp_checked_prop_words_typed]
    simp only [amqp_checked_bit_p_typed, show ¬stop - p < 2 by omega, hc, h2, h3,
      ↓reduceDIte, Bool.false_and, Bool.false_eq_true, decide_false, Bool.not_false, Bool.not_true]
  · intro h1 hc h2 h3 h4
    rw [amqp_checked_prop_words_typed]
    simp only [amqp_checked_bit_p_typed, show ¬stop - p < 2 by omega, hc, h2,
      show ¬stop - (p + 2) < 2 by omega, h4, ↓reduceDIte, Bool.false_and,
      Bool.false_eq_true, decide_false, Bool.not_false, Bool.not_true]

private theorem status_rc (m : List Int) (rc : Int) (hm : aI64VecLenTyped m ≥ 8) :
    amqp_checked_amqp_meta_rc_typed (amqp_checked_status_typed m rc) = rc := by
  cases m with
  | nil => simp [aI64VecLenTyped] at hm
  | cons hd tl =>
    unfold amqp_checked_amqp_meta_rc_typed amqp_checked_status_typed amqp_checked_store_typed amqp_checked_slot_typed
    have hlen : aI64VecLenTyped (hd :: tl) ≥ 8 := hm
    have h0 : (decide ((0 : Int) ≥ 0) && decide ((0 : Int) < aI64VecLenTyped (hd :: tl))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left h0]
    have hset : aI64VecSetTyped (hd :: tl) 0 rc = rc :: tl := rfl
    rw [hset]
    have hlen2 : aI64VecLenTyped (rc :: tl) = aI64VecLenTyped (hd :: tl) := rfl
    rw [dite_eq_right (by omega)]
    rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
    rfl

-- Universal CONTENT HEADER invariants: mpw>=1, size>=14, Basic class==60 only, weight==0, body_hi<2^28.
theorem header_frame_invariants (b : List Int) (s stop f md me mpw : Int) (m : List Int)
    (hm : aI64VecLenTyped m ≥ 8) :
    (mpw < 1 → amqp_checked_amqp_meta_rc_typed (amqp_checked_header_frame_typed b s stop f md me mpw m) = -1) ∧
    (mpw ≥ 1 → stop - s < 14 →
      amqp_checked_amqp_meta_rc_typed (amqp_checked_header_frame_typed b s stop f md me mpw m) = -6) ∧
    (mpw ≥ 1 → stop - s ≥ 14 →
      (amqp_checked_be16_typed b s ≠ 60 ∨ amqp_checked_be16_typed b (s + 2) ≠ 0 ∨
       amqp_checked_be32_typed b (s + 4) ≥ 268435456) →
      amqp_checked_amqp_meta_rc_typed (amqp_checked_header_frame_typed b s stop f md me mpw m) = -6) := by
  refine ⟨?_, ?_, ?_⟩
  · intro h
    unfold amqp_checked_header_frame_typed
    rw [dite_eq_left h, status_rc m (-1) hm]
  · intro h1 h2
    unfold amqp_checked_header_frame_typed
    rw [dite_eq_right (by omega), dite_eq_left h2, status_rc m (-6) hm]
  · intro h1 h2 hbad
    unfold amqp_checked_header_frame_typed
    rw [dite_eq_right (by omega), dite_eq_right (by omega)]
    dsimp only
    rw [dite_eq_left (by simp only [Bool.or_eq_true, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]; omega), status_rc m (-6) hm]

-- Universal METHOD frame channel-0 invariants (class 10 == 0, strict non-10 != 0) and Tx policy.
theorem method_channel_zero_rules (b : List Int) (s stop ch f md me : Int) (m : List Int)
    (hm : aI64VecLenTyped m ≥ 8) :
    (stop - s < 4 → amqp_checked_amqp_meta_rc_typed (amqp_checked_method_frame_typed b s stop ch f md me m) = -5) ∧
    (stop - s ≥ 4 → amqp_checked_be16_typed b s = 10 → ch ≠ 0 →
      amqp_checked_amqp_meta_rc_typed (amqp_checked_method_frame_typed b s stop ch f md me m) = -5) ∧
    (stop - s ≥ 4 → amqp_checked_be16_typed b s ≠ 10 → aFxAndInt f 2 ≠ 0 → ch = 0 →
      amqp_checked_amqp_meta_rc_typed (amqp_checked_method_frame_typed b s stop ch f md me m) = -5) ∧
    (stop - s ≥ 4 → amqp_checked_be16_typed b s = 90 → (aFxAndInt f 2 = 0 ∨ ch ≠ 0) → aFxAndInt f 8 ≠ 0 →
      amqp_checked_amqp_meta_rc_typed (amqp_checked_method_frame_typed b s stop ch f md me m) = -9) := by
  refine ⟨?_, ?_, ?_, ?_⟩
  · intro h
    unfold amqp_checked_method_frame_typed
    rw [dite_eq_left h, status_rc m (-5) hm]
  · intro h1 hcls hch
    unfold amqp_checked_method_frame_typed
    rw [dite_eq_right (by omega)]
    dsimp only
    rw [dite_eq_left (by simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]; exact ⟨hcls, hch⟩), status_rc m (-5) hm]
  · intro h1 hcls hst hch
    unfold amqp_checked_method_frame_typed amqp_checked_bit_p_typed amqp_checked_flag_strict_typed
    rw [dite_eq_right (by omega)]
    dsimp only
    rw [dite_eq_right (by simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]; intro ⟨hc, _⟩; exact hcls hc)]
    rw [dite_eq_left (by simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq,
      decide_eq_false_iff_not]; exact ⟨⟨hcls, hst⟩, hch⟩), status_rc m (-5) hm]
  · intro h1 hcls hch htx
    unfold amqp_checked_method_frame_typed amqp_checked_bit_p_typed amqp_checked_flag_strict_typed
      amqp_checked_flag_forbid_tx_typed
    rw [dite_eq_right (by omega)]
    dsimp only
    rw [dite_eq_right (by grind)]
    rw [dite_eq_right (by grind)]
    rw [dite_eq_left (by grind), status_rc m (-9) hm]

-- Universal frame size bound (overflow-free against max-frame and stream room) and 0xCE end marker.
theorem step_frame_size_and_marker (b : List Int) (start p e f mfs md me mpw : Int) (m : List Int)
    (hm : aI64VecLenTyped m ≥ 8) :
    ((amqp_checked_be32_typed b (p + 3) > mfs - 8 ∨ amqp_checked_be32_typed b (p + 3) > e - p - 8) →
       amqp_checked_amqp_meta_rc_typed (amqp_checked_step_frame_typed b start p e f mfs md me mpw m) = -2) ∧
    (amqp_checked_be32_typed b (p + 3) ≤ mfs - 8 → amqp_checked_be32_typed b (p + 3) ≤ e - p - 8 →
     amqp_checked_oct_typed b (p + 7 + amqp_checked_be32_typed b (p + 3)) ≠ 206 →
       amqp_checked_amqp_meta_rc_typed (amqp_checked_step_frame_typed b start p e f mfs md me mpw m) = -4) := by
  refine ⟨?_, ?_⟩
  · intro hsz
    unfold amqp_checked_step_frame_typed
    dsimp only
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hsz), status_rc m (-2) hm]
  · intro h1 h2 hce
    unfold amqp_checked_step_frame_typed
    dsimp only
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    rw [dite_eq_left (by simp only [Bool.not_eq_true', decide_eq_false_iff_not]; exact hce), status_rc m (-4) hm]

-- Universal fail-closed strict roundtrip contract for all frame encoders.
private def validateStrict (b : List Int) : Int :=
  amqp_checked_amqp_validate_typed b 0 (aU8VecLenTyped b) 2 268435456 268435456 1 64 65535 16

private def FrameRound (b : List Int) : Prop := b ≠ [] → validateStrict b = 0

theorem encoder_frame_sound (ftype ch cls mid bsz pf dtag : Int) (mand imm mult : Bool)
    (payload args props body ex rk : List Int) :
    FrameRound (amqp_checked_amqp_encode_frame_typed ftype ch payload) ∧
    FrameRound (amqp_checked_amqp_encode_method_typed ch cls mid args) ∧
    FrameRound (amqp_checked_amqp_encode_content_header_typed ch cls bsz pf props) ∧
    FrameRound (amqp_checked_amqp_encode_content_body_typed ch body) ∧
    FrameRound (amqp_checked_amqp_encode_basic_publish_typed ch ex rk mand imm) ∧
    FrameRound (amqp_checked_amqp_encode_basic_ack_typed ch dtag mult) := by
  have hchk : ∀ b, FrameRound (amqp_checked_checked_frame_typed b) := by
    intro b
    unfold FrameRound validateStrict amqp_checked_checked_frame_typed
    split
    · exact fun _ => by assumption
    · exact fun h => False.elim (h rfl)
  have hemp : FrameRound (aU8VecMakeTyped 0 0) := fun h => False.elim (h rfl)
  have hfrm : ∀ t c p, FrameRound (amqp_checked_amqp_encode_frame_typed t c p) := by
    intro t c p
    simp only [amqp_checked_amqp_encode_frame_typed, dite_eq_ite, apply_ite FrameRound,
      hemp, hchk, ite_self]
  have hmth : ∀ c cl m a, FrameRound (amqp_checked_amqp_encode_method_typed c cl m a) := by
    intro c cl m a
    simp only [amqp_checked_amqp_encode_method_typed, dite_eq_ite, apply_ite FrameRound,
      hemp, hchk, ite_self]
  refine ⟨hfrm ftype ch payload, hmth ch cls mid args, ?_, ?_, ?_, ?_⟩
  · simp only [amqp_checked_amqp_encode_content_header_typed, dite_eq_ite, apply_ite FrameRound,
      hemp, hchk, ite_self]
  · simp only [amqp_checked_amqp_encode_content_body_typed, dite_eq_ite, apply_ite FrameRound,
      hemp, hfrm, ite_self]
  · simp only [amqp_checked_amqp_encode_basic_publish_typed, dite_eq_ite, apply_ite FrameRound,
      hemp, hmth, ite_self]
  · simp only [amqp_checked_amqp_encode_basic_ack_typed, dite_eq_ite, apply_ite FrameRound,
      hemp, hmth, ite_self]

-- Universal fail-closed roundtrip and single-entry non-smuggling contracts for primitive encoders.
theorem encoder_primitive_sound (s key rval : List Int) (tag : Int) :
    (let out := amqp_checked_amqp_encode_shortstr_typed s
     out ≠ [] → amqp_checked_amqp_validate_shortstr_typed out 0 (aU8VecLenTyped out) true = aU8VecLenTyped out) ∧
    (let out := amqp_checked_amqp_encode_table_kv_typed key tag rval
     out ≠ [] →
       amqp_checked_single_entry_end_typed out 4 (aU8VecLenTyped out) true 64 = aU8VecLenTyped out ∧
       amqp_checked_amqp_validate_field_table_typed out 0 (aU8VecLenTyped out) true 64 65535 = aU8VecLenTyped out) ∧
    amqp_checked_amqp_validate_field_table_typed amqp_checked_amqp_encode_table_empty_typed 0 4 true 0 0 = 4 := by
  have hemit_len : ∀ (d : List Int) (i x : Int),
      aU8VecLenTyped (amqp_checked_emit_typed d i x) = aU8VecLenTyped d := by
    intro d i x
    unfold amqp_checked_emit_typed
    split
    · simp only [aU8VecLenTyped, aU8VecSetTyped]
      split <;> (try split) <;> simp
    · rfl
  have hcopy_len : ∀ (d : List Int) (p : Int) (src : List Int) (n : Int) (hn : n ≥ 0),
      aU8VecLenTyped (amqp_checked_copy_loop_typed d p src n hn) = aU8VecLenTyped d := by
    intro d p src n hn
    fun_induction amqp_checked_copy_loop_typed d p src n hn with
    | case1 => rfl
    | case2 d p src n hgt ih =>
      rw [ih, hemit_len]
  have hcopy : ∀ (d : List Int) (p : Int) (src : List Int),
      aU8VecLenTyped (amqp_checked_copy_typed d p src) = aU8VecLenTyped d := by
    intro d p src
    unfold amqp_checked_copy_typed
    dsimp only
    split
    · rfl
    · exact hcopy_len d p src (aU8VecLenTyped src) (by omega)
  have hput16_len : ∀ (d : List Int) (i x : Int),
      aU8VecLenTyped (amqp_checked_put16_typed d i x) = aU8VecLenTyped d := by
    intro d i x
    unfold amqp_checked_put16_typed
    rw [hemit_len, hemit_len]
  have hput32_len : ∀ (d : List Int) (i x : Int),
      aU8VecLenTyped (amqp_checked_put32_typed d i x) = aU8VecLenTyped d := by
    intro d i x
    unfold amqp_checked_put32_typed
    rw [hput16_len, hput16_len]
  have hmake_len : ∀ (n : Int), n ≥ 0 → aU8VecLenTyped (aU8VecMakeTyped n 0) = n := by
    intro n hn
    unfold aU8VecLenTyped aU8VecMakeTyped
    rw [ite_eq_right (by omega)]
    simp only [List.length_replicate]
    exact Int.toNat_of_nonneg hn
  refine ⟨?_, ?_, by decide +kernel⟩
  · unfold amqp_checked_amqp_encode_shortstr_typed
    dsimp only
    split
    · exact fun h => False.elim (h rfl)
    · rename_i hok
      have hnn : aU8VecLenTyped s ≥ 0 := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hok; omega
      split
      · rename_i hv
        intro _
        have hl : aU8VecLenTyped (amqp_checked_copy_typed (amqp_checked_emit_typed (aU8VecMakeTyped (aU8VecLenTyped s + 1) 0) 0 (aU8VecLenTyped s)) 1 s) = aU8VecLenTyped s + 1 := by
          rw [hcopy, hemit_len, hmake_len _ (by omega)]
        rw [hl]
        exact hv
      · exact fun h => False.elim (h rfl)
  · unfold amqp_checked_amqp_encode_table_kv_typed
    dsimp only
    split
    · exact fun h => False.elim (h rfl)
    · rename_i hok
      have hnn : aU8VecLenTyped key ≥ 0 ∧ aU8VecLenTyped rval ≥ 0 := by
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hok; omega
      split
      · rename_i hv1
        split
        · rename_i hv2
          intro _
          have hl : aU8VecLenTyped (amqp_checked_copy_typed (amqp_checked_emit_typed (amqp_checked_copy_typed (amqp_checked_emit_typed (amqp_checked_put32_typed (aU8VecMakeTyped (aU8VecLenTyped key + aU8VecLenTyped rval + 2 + 4) 0) 0 (aU8VecLenTyped key + aU8VecLenTyped rval + 2)) 4 (aU8VecLenTyped key)) 5 key) (aU8VecLenTyped key + 5) tag) (aU8VecLenTyped key + 6) rval) = aU8VecLenTyped key + aU8VecLenTyped rval + 2 + 4 := by
            rw [hcopy, hemit_len, hcopy, hemit_len, hput32_len, hmake_len _ (by omega)]
          rw [hl]
          exact ⟨hv1, decide_eq_true_eq.mp hv2⟩
        · exact fun h => False.elim (h rfl)
      · exact fun h => False.elim (h rfl)

-- Concrete anti-smuggling wire proofs for amqp-encode-table-kv across scalar, longstr and nested F/A.
theorem table_kv_no_smuggling :
    amqp_checked_amqp_encode_table_kv_typed [97] 116 [1, 1, 98, 116, 0] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 86 [1, 98, 86] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 83 [0, 0, 0, 0, 1, 98, 86] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 70 [0, 0, 0, 0, 1, 98, 86] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 65 [0, 0, 0, 0, 1, 98, 86] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 70 [0, 0, 0, 3, 1, 120, 90] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 70 [0, 0, 0, 3, 1, 120, 86] =
      [0, 0, 0, 10, 1, 97, 70, 0, 0, 0, 3, 1, 120, 86] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 65 [0, 0, 0, 2, 116, 1] =
      [0, 0, 0, 9, 1, 97, 65, 0, 0, 0, 2, 116, 1] ∧
    amqp_checked_single_entry_end_typed [0, 0, 0, 8, 1, 97, 116, 1, 1, 98, 116, 0] 4 12 true 64 = 8 ∧
    amqp_checked_single_entry_end_typed [0, 0, 0, 10, 1, 97, 70, 0, 0, 0, 3, 1, 120, 86] 4 14 true 64 = 14 := by
  decide +kernel

-- Out-of-range encoder inputs must always fail closed to the empty vector.
theorem encoder_ranges :
    amqp_checked_amqp_encode_frame_typed 0 1 [] = [] ∧
    amqp_checked_amqp_encode_frame_typed 9 1 [] = [] ∧
    amqp_checked_amqp_encode_frame_typed 4 1 [] = [] ∧
    amqp_checked_amqp_encode_frame_typed 8 1 [] = [] ∧
    amqp_checked_amqp_encode_frame_typed 3 0 [] = [] ∧
    amqp_checked_amqp_encode_frame_typed 3 (-1) [] = [] ∧
    amqp_checked_amqp_encode_frame_typed 3 65536 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 10 51 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 0 20 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed (-1) 20 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 65536 20 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 65537 20 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 (-1) 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 65536 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 65556 41 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 20 (-1) [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 20 65536 [] = [] ∧
    amqp_checked_amqp_encode_method_typed 1 20 65577 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 0 60 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 65536 60 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 65537 60 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 0 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 40 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 65535 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 65536 0 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 (-1) 0 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 0 (-1) [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 0 1 [0, 0] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 0 2 [] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 0 4 [1, 97] = [] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 0 65536 [] = [] ∧
    amqp_checked_amqp_encode_content_body_typed 0 [97] = [] ∧
    amqp_checked_amqp_encode_content_body_typed 65536 [97] = [] ∧
    amqp_checked_amqp_encode_shortstr_typed [0] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] (-1) [] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 256 [] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 116 [2] = [] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 90 [] = [] ∧
    amqp_checked_amqp_encode_basic_publish_typed 0 [97] [98] false false = [] ∧
    amqp_checked_amqp_encode_basic_publish_typed 65536 [97] [98] false false = [] ∧
    amqp_checked_amqp_encode_basic_ack_typed 0 1 false = [] ∧
    amqp_checked_amqp_encode_basic_ack_typed 65536 1 false = [] ∧
    amqp_checked_amqp_encode_basic_ack_typed 1 (-1) false = [] := by
  decide +kernel

-- Byte-exact canonical wire images rule out vacuous empty encoders and pin 64-bit upper words.
theorem encoder_wire_images :
    amqp_checked_amqp_encode_frame_typed 8 0 [] = [8, 0, 0, 0, 0, 0, 0, 206] ∧
    amqp_checked_amqp_encode_content_body_typed 1 [104, 105] = [3, 0, 1, 0, 0, 0, 2, 104, 105, 206] ∧
    amqp_checked_amqp_encode_method_typed 0 10 51 [] = [1, 0, 0, 0, 0, 0, 4, 0, 10, 0, 51, 206] ∧
    amqp_checked_amqp_encode_method_typed 1 20 41 [] = [1, 0, 1, 0, 0, 0, 4, 0, 20, 0, 41, 206] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 5 32768 [1, 97] =
      [2, 0, 1, 0, 0, 0, 16, 0, 60, 0, 0, 0, 0, 0, 0, 0, 0, 0, 5, 128, 0, 1, 97, 206] ∧
    amqp_checked_amqp_encode_content_header_typed 1 60 4294967298 0 [] =
      [2, 0, 1, 0, 0, 0, 14, 0, 60, 0, 0, 0, 0, 0, 1, 0, 0, 0, 2, 0, 0, 206] ∧
    amqp_checked_amqp_encode_basic_publish_typed 1 [97] [98] true false =
      [1, 0, 1, 0, 0, 0, 11, 0, 60, 0, 40, 0, 0, 1, 97, 1, 98, 1, 206] ∧
    amqp_checked_amqp_encode_basic_publish_typed 1 [97] [98] false true =
      [1, 0, 1, 0, 0, 0, 11, 0, 60, 0, 40, 0, 0, 1, 97, 1, 98, 2, 206] ∧
    amqp_checked_amqp_encode_basic_ack_typed 1 42 true =
      [1, 0, 1, 0, 0, 0, 13, 0, 60, 0, 80, 0, 0, 0, 0, 0, 0, 0, 42, 1, 206] ∧
    amqp_checked_amqp_encode_basic_ack_typed 1 42 false =
      [1, 0, 1, 0, 0, 0, 13, 0, 60, 0, 80, 0, 0, 0, 0, 0, 0, 0, 42, 0, 206] ∧
    amqp_checked_amqp_encode_basic_ack_typed 1 4294967297 false =
      [1, 0, 1, 0, 0, 0, 13, 0, 60, 0, 80, 0, 0, 0, 1, 0, 0, 0, 1, 0, 206] ∧
    amqp_checked_amqp_encode_shortstr_typed [97] = [1, 97] ∧
    amqp_checked_amqp_encode_longstr_typed [0, 255] = [0, 0, 0, 2, 0, 255] ∧
    amqp_checked_amqp_encode_table_empty_typed = [0, 0, 0, 0] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 116 [1] = [0, 0, 0, 4, 1, 97, 116, 1] ∧
    amqp_checked_amqp_encode_table_kv_typed [97] 86 [] = [0, 0, 0, 3, 1, 97, 86] := by
  decide +kernel

-- Basic CONTENT HEADER rules: class 60 only, all 13 active + legacy bit 2, bit 1, continuation 0x0001.
theorem content_header_basic_props :
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,15, 0,60, 0,0, 0,0,0,0,0,0,0,0, 16,0, 2, 206] 0 23 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,15, 0,60, 0,0, 0,0,0,0,0,0,0,0, 16,0, 0, 206] 0 23 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,15, 0,60, 0,0, 0,0,0,0,0,0,0,0, 16,0, 3, 206] 0 23 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,15, 0,60, 0,0, 0,0,0,0,0,0,0,0, 8,0, 9, 206] 0 23 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,15, 0,60, 0,0, 0,0,0,0,0,0,0,0, 8,0, 10, 206] 0 23 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,22, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,64, 0,0,0,0,1,2,3,4, 206] 0 30 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,21, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,64, 0,0,0,0,1,2,3, 206] 0 29 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,14, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,2, 206] 0 22 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,14, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,2, 206] 0 22 0 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,16, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,4, 1,97, 206] 0 24 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,16, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,4, 1,97, 206] 0 24 0 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,15, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,0, 99, 206] 0 23 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,16, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,1, 0,0, 206] 0 24 2 4096 64 1 4 8 2 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,16, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,1, 0,0, 206] 0 24 0 4096 64 1 4 8 2 = 0 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,16, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,1, 128,0, 206] 0 24 0 4096 64 1 4 8 2 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,16, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,1, 0,0, 206] 0 24 2 4096 64 1 4 8 1 = -10 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,14, 0,60, 0,0, 0,0,0,0,0,0,0,0, 0,1, 206] 0 22 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,14, 0,40, 0,0, 0,0,0,0,0,0,0,0, 0,0, 206] 0 22 2 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,14, 255,255, 0,0, 0,0,0,0,0,0,0,0, 0,0, 206] 0 22 0 4096 64 1 4 8 4 = -6 ∧
    amqp_checked_amqp_validate_typed [2,0,1,0,0,0,49, 0,60, 0,0, 0,0,0,0,0,0,0,0, 255,248,
      1,97, 1,98, 0,0,0,3,1,104,86, 2, 5, 1,99, 1,100, 1,49, 1,101, 1,2,3,4,5,6,7,8, 1,102, 1,103, 1,104, 206] 0 57 2 4096 128 1 4 8 4 = 0 := by
  decide +kernel

-- Field-table & field-array wire contracts: nested F/A, depth/entry caps, 'S'/'x', tags and errata.
theorem field_table_and_array_wire :
    amqp_checked_amqp_validate_field_table_typed [0,0,0,22, 1,102,70, 0,0,0,15, 1,97,65, 0,0,0,8, 116,1, 86, 73,0,0,0,42] 0 26 true 2 5 = 26 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,22, 1,102,70, 0,0,0,15, 1,97,65, 0,0,0,8, 116,1, 86, 73,0,0,0,42] 0 26 true 1 5 = -10 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,22, 1,102,70, 0,0,0,15, 1,97,65, 0,0,0,8, 116,1, 86, 73,0,0,0,42] 0 26 true 2 4 = -10 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,9, 1,97,83, 0,0,0,2, 104,105] 0 13 true 0 1 = 13 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,8, 1,97,120, 0,0,0,1, 255] 0 12 true 0 1 = 12 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,7, 1,97,83, 0,0,0,2] 0 11 true 0 1 = -8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,4, 1,97,116,2] 0 8 true 0 2 = -8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,4, 1,97,116,2] 0 8 false 0 2 = 8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,3, 1,97,90] 0 7 true 0 2 = -8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,5, 1,97,85,0,1] 0 9 true 0 2 = -8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,3, 1,0,86] 0 7 true 0 2 = -7 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,7, 1,97,70, 0,0,0,5] 0 11 true 4 4 = -8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,1] 0 4 true 4 4 = -8 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,0] 0 4 true (-1) 4 = -1 ∧
    amqp_checked_amqp_validate_field_table_typed [0,0,0,0] 0 4 true 4 (-1) = -1 := by
  decide +kernel

-- Canonical METHOD frame argument checks across all 7 AMQP 0-9-1 classes + RabbitMQ 0-9-1 extensions.
theorem method_classes_wire :
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,18, 0,10,0,10, 0,9, 0,0,0,0, 0,0,0,0, 0,0,0,0, 206] 0 26 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,5, 0,10,0,10, 0, 206] 0 13 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,16, 0,10,0,11, 0,0,0,0, 1,97, 0,0,0,0, 1,98, 206] 0 24 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,12, 0,10,0,30, 0,0, 0,2,0,0, 0,60, 206] 0 20 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,8, 0,10,0,40, 1,47, 0, 1, 206] 0 16 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,11, 0,10,0,50, 0,200, 0, 0,0, 0,0, 206] 0 19 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,6, 0,10,0,60, 1,97, 206] 0 14 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,4, 0,10,0,61, 206] 0 12 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,10, 0,10,0,70, 0,0,0,0, 1,97, 206] 0 18 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,4, 0,10,0,71, 206] 0 12 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,5, 0,20,0,10, 0, 206] 0 13 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,5, 0,20,0,20, 2, 206] 0 13 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,40,0,10, 0,0, 0, 0, 31, 0,0,0,0, 206] 0 21 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,14, 0,40,0,30, 0,0, 0, 0, 0, 1, 0,0,0,0, 206] 0 22 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,4, 0,40,0,31, 206] 0 12 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,14, 0,40,0,40, 0,0, 0, 0, 0, 1, 0,0,0,0, 206] 0 22 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,4, 0,40,0,41, 206] 0 12 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,12, 0,50,0,10, 0,0, 0, 31, 0,0,0,0, 206] 0 20 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,50,0,11, 0, 0,0,0,0, 0,0,0,0, 206] 0 21 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,14, 0,50,0,20, 0,0, 0, 0, 0, 1, 0,0,0,0, 206] 0 22 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,8, 0,50,0,31, 0,0,0,5, 206] 0 16 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,11, 0,60,0,10, 0,0,0,0, 0,10, 1, 206] 0 19 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,16, 0,60,0,60, 0, 0,0,0,0,0,0,0,1, 1, 0, 0, 206] 0 24 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,6, 0,60,0,72, 0, 255, 206] 0 14 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,60,0,80, 0,0,0,0,0,0,0,1, 2, 206] 0 21 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,60,0,120, 0,0,0,0,0,0,0,1, 3, 206] 0 21 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,5, 0,85,0,10, 1, 206] 0 13 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,4, 0,90,0,20, 206] 0 12 2 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,4, 0,99,0,10, 206] 0 12 2 4096 64 1 4 8 4 = -5 := by
  decide +kernel

-- Exact packed-bit upper bounds (1/3/7/15/31) under FLAG-STRICT across all 13 core + 2 RabbitMQ methods.
theorem method_packed_bits_strict :
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,8, 0,10,0,40, 1,47, 0, 2, 206] 0 16 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,0,0,0,0,8, 0,10,0,40, 1,47, 0, 2, 206] 0 16 0 4096 64 1 4 8 4 = 0 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,40,0,10, 0,0, 0, 0, 32, 0,0,0,0, 206] 0 21 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,8, 0,40,0,20, 0,0, 0, 4, 206] 0 16 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,14, 0,40,0,30, 0,0, 0, 0, 0, 2, 0,0,0,0, 206] 0 22 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,14, 0,40,0,40, 0,0, 0, 0, 0, 2, 0,0,0,0, 206] 0 22 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,12, 0,50,0,10, 0,0, 0, 32, 0,0,0,0, 206] 0 20 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,14, 0,50,0,20, 0,0, 0, 0, 0, 2, 0,0,0,0, 206] 0 22 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,8, 0,50,0,30, 0,0, 0, 2, 206] 0 16 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,8, 0,50,0,40, 0,0, 0, 8, 206] 0 16 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,11, 0,60,0,10, 0,0,0,0, 0,10, 2, 206] 0 19 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,60,0,20, 0,0, 0, 0, 16, 0,0,0,0, 206] 0 21 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,11, 0,60,0,40, 0,0, 1,97, 1,98, 4, 206] 0 19 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,16, 0,60,0,60, 0, 0,0,0,0,0,0,0,1, 2, 0, 0, 206] 0 24 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,19, 0,60,0,71, 0,0,0,0,0,0,0,1, 2, 0, 0, 0,0,0,0, 206] 0 27 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,60,0,120, 0,0,0,0,0,0,0,1, 4, 206] 0 21 2 4096 64 1 4 8 4 = -5 ∧
    amqp_checked_amqp_validate_typed [1,0,1,0,0,0,13, 0,60,0,120, 0,0,0,0,0,0,0,1, 4, 206] 0 21 0 4096 64 1 4 8 4 = 0 := by
  decide +kernel

-- Multi-frame commit, atomic entry rollback on frame-2 failure, dirty reset, canary & dangling tail.
theorem stream_atomic_rollback :
    let f1 := [2,0,1,0,0,0,21, 0,60, 0,0, 0,0,0,0,0,0,0,0, 32,0, 0,0,0,3, 1,104,86, 206]
    let f2bad := [2,0,1,0,0,0,24, 0,60, 0,0, 0,0,0,0,0,0,0,0, 32,0, 0,0,0,6, 1,97,86, 1,98,90, 206]
    let tail := [8,0,0,0,0,0,0,206, 1,2,3]
    amqp_checked_amqp_validate_into_typed (f1 ++ f2bad) 0 61 2 4096 128 4 4 10 4 [9,9,9,9,9,9,9,9,777] =
      [-8, 1, 29, 2, 1, 60, 0, 1, 777] ∧
    amqp_checked_amqp_validate_into_typed tail 0 11 2 4096 128 4 4 10 4 [9,9,9,9,9,9,9,9,555] =
      [-11, 1, 8, 8, 0, 0, 0, 0, 555] ∧
    amqp_checked_amqp_validate_into_typed [65,77,81,80,0,0,9,1, 8,0,0,0,0,0,0,206] 0 16 3 4096 128 1 4 10 4 [9,9,9,9,9,9,9,9,333] =
      [0, 1, 16, 8, 0, 0, 0, 0, 333] ∧
    amqp_checked_amqp_validate_into_typed [65,77,81,80,0,0,9,1, 8,0,0,0,0,0,0,206] 0 16 3 4096 128 0 4 10 4 [9,9,9,9,9,9,9,9,333] =
      [-10, 0, 8, 0, 0, 0, 0, 0, 333] := by
  decide +kernel

-- Universal roundtrip for empty CONTENT BODY across every legal 16-bit nonzero channel.
theorem content_body_universal_roundtrip (ch : Int) (lo : 1 ≤ ch) (hi : ch ≤ 65535) :
    amqp_checked_amqp_encode_content_body_typed ch [] = [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] ∧
    validateStrict (amqp_checked_amqp_encode_content_body_typed ch []) = 0 := by
  have wrap (x : Int) (hx0 : 0 ≤ x) (hx1 : x < 65536) : aFxWrap x = x := by
    unfold aFxWrap aFxHalf aFxModVal
    rw [show Int.emod x 2305843009213693952 = x from Int.emod_eq_of_lt hx0 (by omega)]
    dsimp only
    rw [ite_eq_right (by omega)]
  have hsh : aFxShrInt ch 8 = ch / 256 := by
    unfold aFxShrInt
    rw [wrap ch (by omega) (by omega)]
    change aFxWrap (Int.fdiv ch 256) = _
    rw [Int.fdiv_eq_ediv, ite_eq_left (Or.inl (by decide)), Int.sub_zero]
    exact wrap _ (by omega) (by omega)
  have hand (x : Int) (hx0 : 0 ≤ x) (hx1 : x < 65536) : aFxAndInt x 255 = x % 256 := by
    unfold aFxAndInt
    rw [show Int.emod x aFxModVal = x from Int.emod_eq_of_lt hx0 (by unfold aFxModVal; omega),
        show (Int.emod 255 aFxModVal).toNat = 2^8 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod,
        Int.ofNat_eq_natCast, wrap _ (by omega) (by omega)]
    omega
  have hraw : amqp_checked_emit_typed (amqp_checked_copy_typed (amqp_checked_put32_typed
      (amqp_checked_put16_typed (amqp_checked_emit_typed (aU8VecMakeTyped 8 0) 0 3) 1 ch) 3 0) 7 []) 7 206 =
      [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] := by
    have hhi : 0 ≤ ch / 256 ∧ ch / 256 ≤ 255 := ⟨by omega, by omega⟩
    have hlo : 0 ≤ ch % 256 ∧ ch % 256 ≤ 255 := ⟨by omega, by omega⟩
    have hput : amqp_checked_put16_typed [3, 0, 0, 0, 0, 0, 0, 0] 1 ch = [3, ch / 256, ch % 256, 0, 0, 0, 0, 0] := by
      have we1 : amqp_checked_emit_typed [3, 0, 0, 0, 0, 0, 0, 0] 1 (ch / 256) = [3, ch / 256, 0, 0, 0, 0, 0, 0] := by
        unfold amqp_checked_emit_typed
        rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨⟨by decide, by change (1 : Int) < 8; decide⟩, hhi.1⟩, hhi.2⟩)]
        change [3, (ch / 256) % 256, 0, 0, 0, 0, 0, 0] = _
        rw [Int.emod_eq_of_lt hhi.1 (by omega)]
      have we2 : amqp_checked_emit_typed [3, ch / 256, 0, 0, 0, 0, 0, 0] 2 (ch % 256) = [3, ch / 256, ch % 256, 0, 0, 0, 0, 0] := by
        unfold amqp_checked_emit_typed
        rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨⟨⟨by decide, by change (2 : Int) < 8; decide⟩, hlo.1⟩, hlo.2⟩)]
        change [3, ch / 256, (ch % 256) % 256, 0, 0, 0, 0, 0] = _
        rw [Int.emod_eq_of_lt hlo.1 (by omega)]
      unfold amqp_checked_put16_typed
      rw [hsh, hand (ch / 256) (by omega) (by omega), hand ch (by omega) (by omega),
          show (ch / 256) % 256 = ch / 256 by omega, we1, show (1 : Int) + 1 = 2 by decide, we2]
    rw [show amqp_checked_emit_typed (aU8VecMakeTyped 8 0) 0 3 = [3, 0, 0, 0, 0, 0, 0, 0] by decide +kernel, hput]
    rfl
  have hval : validateStrict [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] = 0 := by
    have hch : amqp_checked_be16_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 1 = ch := by
      change 256 * ((ch / 256) % 256) + (ch % 256) % 256 = ch
      omega
    have hstep : amqp_checked_step_frame_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 0 0 8 2 268435456 64 65535 16 [0,0,0,0,0,0,0,0] =
        [8, 1, 8, 3, ch, 0, 0, 0] := by
      have hfc : amqp_checked_frame_check_typed 3 ch 0 2 = 0 := by
        unfold amqp_checked_frame_check_typed
        simp [show ¬ch = 0 by omega]
      unfold amqp_checked_step_frame_typed
      dsimp only
      rw [show (0 : Int) + 1 = 1 by decide, show (0 : Int) + 3 = 3 by decide,
          show (0 : Int) + 7 = 7 by decide,
          show amqp_checked_oct_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 0 = 3 from rfl,
          hch, show amqp_checked_be32_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 3 = 0 from rfl,
          show (7 : Int) + 0 = 7 by decide, show (7 : Int) + 1 = 8 by decide,
          show (268435456 : Int) - 8 = 268435448 by decide, show (8 : Int) - 0 - 8 = 0 by decide]
      rw [dite_eq_right (by decide)]
      rw [show amqp_checked_oct_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 7 = 206 from rfl]
      rw [dite_eq_right (by decide)]
      rw [hfc]
      rw [dite_eq_right (by decide)]
      simp only [show ¬(3 : Int) = 1 by decide, show ¬(3 : Int) = 2 by decide, ↓reduceDIte]
      rw [dite_eq_right (by decide)]
      rfl
    have hpf : amqp_checked_preflight_typed (aU8VecLenTyped [3, ch / 256, ch % 256, 0, 0, 0, 0, 206]) 0 8 2 268435456 268435456 1 64 65535 16 = 0 := by
      rw [show aU8VecLenTyped [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] = 8 from rfl]
      decide
    change amqp_checked_amqp_meta_rc_typed
      (amqp_checked_amqp_validate_into_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 0 8 2 268435456 268435456 1 64 65535 16 amqp_checked_amqp_meta_new_typed) = 0
    unfold amqp_checked_amqp_validate_into_typed
    rw [dite_eq_right (by decide)]
    dsimp only
    rw [dite_eq_right (by rw [hpf]; decide), dite_eq_right (by decide), dite_eq_left (by decide)]
    simp only [hpf]
    rw [show amqp_checked_reset_meta_typed amqp_checked_amqp_meta_new_typed 0 = [0, 0, 0, 0, 0, 0, 0, 0] from rfl]
    rw [amqp_checked_stream_typed]
    simp only [show ¬(0 : Int) = 8 by decide, show amqp_checked_slot_typed [0, 0, 0, 0, 0, 0, 0, 0] 1 = 0 from rfl,
      show ¬(0 : Int) ≥ 1 by decide, show (8 : Int) - 0 = 8 by decide, show ¬(8 : Int) ≤ 0 by decide,
      show ¬(8 : Int) < 8 by decide, ↓reduceDIte, hstep,
      show amqp_checked_amqp_meta_rc_typed [8, 1, 8, 3, ch, 0, 0, 0] = 8 from rfl,
      show ¬(8 : Int) < 0 by decide]
    rw [amqp_checked_stream_typed]
    rfl
  have henc : amqp_checked_amqp_encode_content_body_typed ch [] = [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] := by
    unfold amqp_checked_amqp_encode_content_body_typed amqp_checked_amqp_encode_frame_typed amqp_checked_checked_frame_typed
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    dsimp only
    rw [show aU8VecLenTyped [] = 0 from rfl]
    rw [dite_eq_right (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
    rw [show (0 : Int) + 8 = 8 by decide, show (0 : Int) + 7 = 7 by decide, hraw]
    rw [show amqp_checked_amqp_validate_typed [3, ch / 256, ch % 256, 0, 0, 0, 0, 206] 0
      (aU8VecLenTyped [3, ch / 256, ch % 256, 0, 0, 0, 0, 206]) 2 268435456 268435456 1 64 65535 16 = 0 from hval]
    rfl
  exact ⟨henc, henc ▸ hval⟩

#print axioms AmqpCheckedProof.preflight_exact
#print axioms AmqpCheckedProof.invalid_policy
#print axioms AmqpCheckedProof.strict_min_frame_size
#print axioms AmqpCheckedProof.undersized_meta
#print axioms AmqpCheckedProof.protocol_header_exact
#print axioms AmqpCheckedProof.protocol_header_roundtrip
#print axioms AmqpCheckedProof.frame_check_exact
#print axioms AmqpCheckedProof.heartbeat_roundtrip
#print axioms AmqpCheckedProof.fixed_tag_widths
#print axioms AmqpCheckedProof.scalar_val_bool_strict
#print axioms AmqpCheckedProof.utf8_pairs_exact
#print axioms AmqpCheckedProof.ascii_nul_reject
#print axioms AmqpCheckedProof.shortstr_and_longstr_wire
#print axioms AmqpCheckedProof.skip_and_exact_end
#print axioms AmqpCheckedProof.skip_and_end_bits_exact
#print axioms AmqpCheckedProof.prop_words_bounds
#print axioms AmqpCheckedProof.header_frame_invariants
#print axioms AmqpCheckedProof.method_channel_zero_rules
#print axioms AmqpCheckedProof.step_frame_size_and_marker
#print axioms AmqpCheckedProof.encoder_frame_sound
#print axioms AmqpCheckedProof.encoder_primitive_sound
#print axioms AmqpCheckedProof.table_kv_no_smuggling
#print axioms AmqpCheckedProof.encoder_ranges
#print axioms AmqpCheckedProof.encoder_wire_images
#print axioms AmqpCheckedProof.content_header_basic_props
#print axioms AmqpCheckedProof.field_table_and_array_wire
#print axioms AmqpCheckedProof.method_classes_wire
#print axioms AmqpCheckedProof.method_packed_bits_strict
#print axioms AmqpCheckedProof.stream_atomic_rollback
#print axioms AmqpCheckedProof.content_body_universal_roundtrip

end AmqpCheckedProof
