-- @alien-proof: extracted
-- OASIS MQTT 3.1.1 / 5.0. The only implementation imported here is the
-- mechanical extraction. Clean-room approach inspired by https://github.com/anthropics/rattle.
import MqttCheckedExtracted

namespace MqttCheckedProof
open AlienPrelude MqttCheckedExtracted
set_option linter.unusedSimpArgs false

-- Universal front-door contracts, independent of the bytes after the header.
theorem preflight_exact (size p e f bytes packets topics props : Int) :
    mqtt_checked_preflight_typed size p e f bytes packets topics props =
      if p < 0 ∨ e < p ∨ f < 0 ∨ f > 31 ∨ bytes < 0 ∨ packets < 0 ∨ topics < 0 ∨ props < 0 then -1
      else if e > size ∨ p = e ∨ e - p > bytes then -2 else if packets = 0 then -10 else 0 := by
  simp only [mqtt_checked_preflight_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  rfl

theorem invalid_policy (b : List Int) (p e f bytes packets topics props : Int)
    (bad : f < 0 ∨ f > 31) :
    mqtt_checked_mqtt_validate_typed b p e f bytes packets topics props = -1 := by
  have h : mqtt_checked_preflight_typed (aU8VecLenTyped b) p e f bytes packets topics props = -1 := by
    unfold mqtt_checked_preflight_typed
    rw [dite_eq_left (by simp only [Bool.or_eq_true, decide_eq_true_eq]; omega)]
  unfold mqtt_checked_mqtt_validate_typed mqtt_checked_mqtt_validate_into_typed
  rw [dite_eq_right (by decide)]
  dsimp only
  rw [h]
  split <;> rfl

theorem vbi_width (v : Int) :
    let w := mqtt_checked_mqtt_vbi_size_typed v
    (w = -4 ↔ v < 0 ∨ v ≥ 2^28) ∧ (w = 1 ↔ 0 ≤ v ∧ v < 2^7) ∧
    (w = 2 ↔ 2^7 ≤ v ∧ v < 2^14) ∧ (w = 3 ↔ 2^14 ≤ v ∧ v < 2^21) ∧
    (w = 4 ↔ 2^21 ≤ v ∧ v < 2^28) := by
  simp only [mqtt_checked_mqtt_vbi_size_typed]
  repeat' split
  all_goals omega

-- Canonicality is enforced on the terminal group, not just at the fourth byte.
theorem vbi_terminal (b : List Int) (p e a scale fuel : Int) (hp : p < e) (hf : 0 < fuel)
    (low : mqtt_checked_oct_typed b p < 128) :
    mqtt_checked_digits_typed b p e a scale fuel (by omega) =
      if scale > 1 ∧ mqtt_checked_oct_typed b p = 0 then -4 else a + scale * mqtt_checked_oct_typed b p := by
  rw [mqtt_checked_digits_typed]
  simp only [show ¬fuel ≤ 0 by omega, show ¬p ≥ e by omega, show ¬mqtt_checked_oct_typed b p ≥ 128 by omega,
    ↓reduceDIte, Bool.and_eq_true, decide_eq_true_eq]
  rfl

theorem vbi_wire :
    mqtt_checked_mqtt_read_vbi_typed [] 0 1 = -4 ∧
    mqtt_checked_mqtt_read_vbi_typed [127] 0 1 = 127 ∧
    mqtt_checked_mqtt_read_vbi_typed [128,1] 0 2 = 128 ∧
    mqtt_checked_mqtt_read_vbi_typed [255,127] 0 2 = 16383 ∧
    mqtt_checked_mqtt_read_vbi_typed [128,128,1] 0 3 = 16384 ∧
    mqtt_checked_mqtt_read_vbi_typed [255,255,127] 0 3 = 2097151 ∧
    mqtt_checked_mqtt_read_vbi_typed [128,128,128,1] 0 4 = 2097152 ∧
    mqtt_checked_mqtt_read_vbi_typed [255,255,255,127] 0 4 = 268435455 ∧
    mqtt_checked_mqtt_read_vbi_typed [128,0] 0 2 = -4 ∧
    mqtt_checked_mqtt_read_vbi_typed [255,255,255,255,1] 0 5 = -4 ∧
    mqtt_checked_mqtt_read_vbi_typed [128] 0 1 = -4 := by decide +kernel

theorem ascii_controls (b : List Int) (p e : Int) (h : mqtt_checked_oct_typed b p < 128) :
    mqtt_checked_scalar_width_typed b p e =
      if mqtt_checked_oct_typed b p < 32 ∨ mqtt_checked_oct_typed b p = 127 then -5 else 1 := by
  simp only [mqtt_checked_scalar_width_typed, Bool.or_eq_true, decide_eq_true_eq, h, ↓reduceDIte]
  rfl

-- Split by legal widths; the forbidden gaps are C1, overlongs, surrogates and out-of-range scalars.
theorem utf8_pairs (x y : Int) :
    mqtt_checked_pair_width_typed x y =
      if y < 128 ∨ y > 191 then -5
      else if (x = 194 ∧ y ≥ 160) ∨ (195 ≤ x ∧ x ≤ 223) then 2
      else if (224 ≤ x ∧ x ≤ 239) ∧ (x ≠ 224 ∨ y ≥ 160) ∧ (x ≠ 237 ∨ y < 160) then 3
      else if (240 ≤ x ∧ x ≤ 244) ∧ (x ≠ 240 ∨ y ≥ 144) ∧ (x ≠ 244 ∨ y < 144) then 4 else -5 := by
  simp only [mqtt_checked_pair_width_typed, mqtt_checked_tail_p_typed, Bool.and_eq_true,
    Bool.not_eq_true', decide_eq_true_eq, Bool.and_eq_false_iff, decide_eq_false_iff_not]
  grind (splits := 24)

theorem multibyte_tails :
    mqtt_checked_scalar_width_typed [224,160,128] 0 3 = 3 ∧
    mqtt_checked_scalar_width_typed [224,160,32] 0 3 = -5 ∧
    mqtt_checked_scalar_width_typed [240,144,128,128] 0 4 = 4 ∧
    mqtt_checked_scalar_width_typed [240,144,32,128] 0 4 = -5 ∧
    mqtt_checked_scalar_width_typed [240,144,128,127] 0 4 = -5 ∧
    mqtt_checked_scalar_width_typed [240,144,128,128] 0 3 = -5 := by decide +kernel

theorem wildcard_levels (x f : Int) (l r last filter : Bool) :
    mqtt_checked_wildcard_typed x l r last filter f =
      if x ≠ 35 ∧ x ≠ 43 then 0
      else if filter = false ∨ l = false ∨ r = false ∨ (x = 35 ∧ last = false) then -7
      else if x = 35 ∧ aFxAndInt f 8 ≠ 0 then -9 else 0 := by
  simp only [mqtt_checked_wildcard_typed, mqtt_checked_bit_p_typed, mqtt_checked_flag_forbid_wildcard_multi_typed,
    Bool.not_eq_true', decide_eq_false_iff_not, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, or_assoc]
  grind (splits := 24)

-- The low nibble consists of DUP, QoS and RETAIN. Non-PUBLISH flags use Table 2.2.
theorem fixed_header (k x f : Int) :
    mqtt_checked_fixed_typed k x f =
      if k = 0 ∨ (k = 15 ∧ aFxAndInt f 1 = 0) then -3
      else if k = 3 then
        if aFxAndInt x 6 = 6 ∨ aFxAndInt x 14 = 8 then -3
        else if aFxAndInt x 1 ≠ 0 ∧ aFxAndInt f 4 ≠ 0 then -9 else 0
      else if k ∈ [6,8,10] then (if x = 2 then 0 else -3)
      else if x ≠ 0 then -3 else if k = 15 ∧ aFxAndInt f 16 ≠ 0 then -9 else 0 := by
  simp only [mqtt_checked_fixed_typed, mqtt_checked_bit_p_typed, mqtt_checked_flag_v5_typed,
    mqtt_checked_flag_forbid_retain_typed, mqtt_checked_flag_forbid_auth_packet_typed,
    Bool.not_not, Bool.not_eq_true', decide_eq_false_iff_not, Bool.or_eq_true, decide_eq_true_eq,
    List.mem_cons, List.not_mem_nil, or_false, or_assoc]
  grind (splits := 24)

theorem connect_policy (x f : Int) :
    mqtt_checked_connect_flags_typed x f =
      if aFxAndInt x 1 ≠ 0 ∨ (aFxAndInt x 4 = 0 ∧ aFxAndInt x 56 ≠ 0) ∨ aFxAndInt x 24 = 24 ∨
         (aFxAndInt f 1 = 0 ∧ aFxAndInt x 64 ≠ 0 ∧ aFxAndInt x 128 = 0) then -6
      else if (aFxAndInt x 4 ≠ 0 ∧ aFxAndInt f 2 ≠ 0) ∨
              (aFxAndInt x 32 ≠ 0 ∧ aFxAndInt f 4 ≠ 0) then -9 else 0 := by
  simp only [mqtt_checked_connect_flags_typed, mqtt_checked_bit_p_typed, mqtt_checked_flag_v5_typed,
    mqtt_checked_flag_forbid_will_typed, mqtt_checked_flag_forbid_retain_typed,
    Bool.not_not, Bool.not_eq_true', decide_eq_false_iff_not, decide_eq_true_eq]
  grind (splits := 24)

theorem subscription_options (x : Int) (v shared : Bool) :
    mqtt_checked_options_p_typed x v shared = true ↔
      aFxAndInt x 3 < 3 ∧ (if v then x < 64 ∧ aFxAndInt x 48 < 48 ∧
        (shared = false ∨ aFxAndInt x 4 = 0) else x < 3) := by
  unfold mqtt_checked_options_p_typed mqtt_checked_bit_p_typed
  grind (splits := 24)

-- A positive allowlist, including the synthetic Will context (16).
theorem property_kinds (k i : Int) :
    mqtt_checked_allowed_p_typed k i =
      if i = 38 then decide (1 ≤ k ∧ k ≤ 16 ∧ k ≠ 12 ∧ k ≠ 13)
      else if i ∈ [1,2,3,8,9] then decide (k ∈ [3,16])
      else if i = 11 then decide (k ∈ [3,8])
      else if i = 17 then decide (k ∈ [1,2,14])
      else if i ∈ [21,22] then decide (k ∈ [1,2,15])
      else if i ∈ [23,25] then decide (k = 1)
      else if i = 24 then decide (k = 16)
      else if i = 28 then decide (k ∈ [2,14])
      else if i = 31 then decide (k = 2 ∨ (4 ≤ k ∧ k ≤ 7) ∨ k ∈ [9,11,14,15])
      else if i ∈ [33,34,39] then decide (k ∈ [1,2])
      else if i = 35 then decide (k = 3)
      else if i ∈ [18,19,26,36,37,40,41,42] then decide (k = 2) else false := by
  simp only [mqtt_checked_allowed_p_typed, List.mem_cons, List.not_mem_nil, or_false,
    decide_not, ne_eq, Bool.or_eq_true, decide_eq_true_eq,
    or_assoc, Bool.or_assoc, Bool.and_assoc, ge_iff_le]
  rfl

-- The repeated bit is scoped to a single property block.
theorem repeatable (k id : Int) :
    mqtt_checked_repeatable_p_typed k id = true ↔ id = 38 ∨ id = 11 ∧ k = 3 := by
  simp only [mqtt_checked_repeatable_p_typed, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]

theorem property_rejection (b : List Int) (p e k id seen : Int)
    (bad : mqtt_checked_allowed_p_typed k id = false ∨
      (mqtt_checked_bit_p_typed seen (aFxShlInt 1 id) = true ∧ mqtt_checked_repeatable_p_typed k id = false)) :
    mqtt_checked_property_end_typed b p e k id seen = -8 := by
  unfold mqtt_checked_property_end_typed
  rcases bad with h | ⟨hs, hr⟩
  · rw [dite_eq_left (by rw [h]; decide)]
  · simp only [hs, hr, ↓reduceDIte, Bool.not_false]
    split <;> rfl

theorem property_values :
    mqtt_checked_value_end_typed [2] 0 1 1 = -8 ∧
    mqtt_checked_value_end_typed [0,0] 0 2 33 = -8 ∧
    mqtt_checked_value_end_typed [0,0] 0 2 34 = 2 ∧
    mqtt_checked_value_end_typed [0,0] 0 2 35 = -8 ∧
    mqtt_checked_value_end_typed [0,1,0,0] 0 4 39 = 4 ∧
    mqtt_checked_value_end_typed [0,0,0,0] 0 4 39 = -8 ∧
    mqtt_checked_value_end_typed [0,0,0,1] 0 4 39 = 4 ∧
    mqtt_checked_value_end_typed [0] 0 1 11 = -8 ∧
    mqtt_checked_value_end_typed [128,1] 0 2 11 = 2 ∧
    mqtt_checked_value_end_typed [0,1,0] 0 3 9 = 3 ∧
    mqtt_checked_value_end_typed [0,1,0] 0 3 3 = -5 ∧
    mqtt_checked_value_end_typed [0,1,35] 0 3 8 = -7 ∧
    mqtt_checked_value_end_typed [0,0] 0 2 18 = -8 ∧
    mqtt_checked_value_end_typed [0,1,97] 0 3 18 = 3 ∧
    mqtt_checked_value_end_typed [0,0,0,1,255] 0 5 38 = -5 ∧
    mqtt_checked_value_end_typed [0,0,0,0] 0 4 38 = 4 := by decide +kernel

theorem reason_tables (r : Int) :
    (mqtt_checked_conn_reason_p_typed r = true ↔ r ∈ [0,128,129,130,131,132,133,134,135,136,137,138,140,144,149,151,153,154,155,156,157,159]) ∧
    (mqtt_checked_publish_reason_p_typed 4 r = true ↔ r ∈ [0,16,128,131,135,144,145,151,153]) ∧
    (mqtt_checked_publish_reason_p_typed 7 r = true ↔ r ∈ [0,146]) ∧
    (mqtt_checked_sub_reason_p_typed 9 r = true ↔ r ∈ [0,1,2,128,131,135,143,145,151,158,161,162]) ∧
    (mqtt_checked_sub_reason_p_typed 11 r = true ↔ r ∈ [0,17,128,131,135,143,145]) ∧
    (mqtt_checked_disconnect_reason_p_typed r = true ↔ r ∈ [0,4,128,129,130,131,135,137,139,141,142,143,144] ∨ (147 ≤ r ∧ r ≤ 162)) := by
  simp only [mqtt_checked_conn_reason_p_typed, mqtt_checked_publish_reason_p_typed,
    mqtt_checked_disconnect_reason_p_typed, mqtt_checked_sub_reason_p_typed,
    show (4 : Int) ≤ 5 by decide, show ¬(7 : Int) ≤ 5 by decide, show (9 : Int) ≤ 9 by decide,
    show ¬(11 : Int) ≤ 9 by decide, ↓reduceDIte, List.mem_cons, List.not_mem_nil, or_false,
    Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, or_assoc]
  repeat' first | constructor | omega

-- Encoder contracts quantify over arbitrary input vectors and integer arguments.
-- Rejected inputs have the empty encoding. For every nonempty result, validation
-- under the corresponding protocol with a one-packet budget must succeed.
private def validate (b : List Int) (f : Int) : Int :=
  mqtt_checked_mqtt_validate_typed b 0 (aU8VecLenTyped b) f 268435460 1 65535 268435455

private def Round (v : Bool) (b : List Int) : Prop := b ≠ [] → validate b (if v then 1 else 0) = 0

private theorem checked_round (v : Bool) (b : List Int) :
    Round v (mqtt_checked_checked_typed b (if v then 1 else 0)) := by
  unfold Round validate mqtt_checked_checked_typed
  generalize (if v then (1 : Int) else 0) = f
  split
  · exact fun _ => by assumption
  · exact fun h => False.elim (h rfl)

private theorem empty_round (v : Bool) : Round v (aU8VecMakeTyped 0 0) := fun h => False.elim (h rfl)

private theorem filter_round (v sub : Bool) (id : Int) (name : List Int) (opt : Int) :
    Round v (mqtt_checked_filter_frame_typed v sub id name opt) := by
  unfold mqtt_checked_filter_frame_typed
  dsimp only
  split
  · exact empty_round v
  · exact checked_round v _

theorem encoder_sound (v present retain : Bool) (id q opt reason keep : Int) (name props payload : List Int) :
    Round v (mqtt_checked_mqtt_encode_connect_typed v name keep) ∧
    Round v (mqtt_checked_mqtt_encode_connack_typed v present reason) ∧
    Round v (mqtt_checked_mqtt_encode_publish_typed v name q retain id props payload) ∧
    Round v (mqtt_checked_mqtt_encode_subscribe_typed v id name opt) ∧
    Round v (mqtt_checked_mqtt_encode_unsubscribe_typed v id name) ∧
    Round v (mqtt_checked_mqtt_encode_suback_typed v id reason) := by
  refine ⟨?_, ?_, ?_, filter_round v true id name opt, filter_round v false id name 0, ?_⟩
  all_goals
    simp only [mqtt_checked_mqtt_encode_connect_typed, mqtt_checked_mqtt_encode_connack_typed,
      mqtt_checked_mqtt_encode_publish_typed, mqtt_checked_mqtt_encode_suback_typed,
      dite_eq_ite, apply_ite (Round v), empty_round, checked_round, ite_self]

-- Even when truncation would leave a legal packet, reject the original argument.
theorem encoder_ranges :
    mqtt_checked_mqtt_encode_connect_typed true [97] 65536 = [] ∧
    mqtt_checked_mqtt_encode_connect_typed true [97] (-1) = [] ∧
    mqtt_checked_mqtt_encode_connack_typed true false 256 = [] ∧
    mqtt_checked_mqtt_encode_connack_typed true false (-1) = [] ∧
    mqtt_checked_mqtt_encode_publish_typed true [97] 1 false (-1) [] [] = [] ∧
    mqtt_checked_mqtt_encode_publish_typed true [97] 1 false 65536 [] [] = [] ∧
    mqtt_checked_mqtt_encode_publish_typed true [97] 1 false 65537 [] [] = [] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 65537 [97] 0 = [] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 0 [97] 0 = [] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true (-1) [97] 0 = [] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 1 [97] 256 = [] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 1 [97] (-1) = [] ∧
    mqtt_checked_mqtt_encode_suback_typed true 65537 0 = [] ∧
    mqtt_checked_mqtt_encode_suback_typed true 0 0 = [] ∧
    mqtt_checked_mqtt_encode_suback_typed true (-1) 0 = [] ∧
    mqtt_checked_mqtt_encode_suback_typed true 1 256 = [] ∧
    mqtt_checked_mqtt_encode_suback_typed true 1 (-1) = [] := by decide +kernel

-- Pin the v3 pre-validation frames symbolically. No giant list reduction or
-- assumption that an arbitrary string is well-formed: checked still decides that.
theorem large_frames (name payload : List Int) (hn : aU8VecLenTyped name = 65535)
    (hp : aU8VecLenTyped payload = 2097152) :
    let connect := mqtt_checked_put16_typed (mqtt_checked_put16_typed (mqtt_checked_put16_typed
      (mqtt_checked_frame_typed 16 65547) 4 4) 6 19793) 8 21588
    let flags := mqtt_checked_emit_typed (mqtt_checked_emit_typed connect 10 4) 11 2
    let client := mqtt_checked_put16_typed (mqtt_checked_put16_typed flags 12 0) 14 65535
    let publish := mqtt_checked_put16_typed (mqtt_checked_frame_typed 48 65537) 4 65535
    let sub := mqtt_checked_put16_typed (mqtt_checked_put16_typed (mqtt_checked_frame_typed 130 65540) 4 1) 6 65535
    let large := mqtt_checked_put16_typed (mqtt_checked_frame_typed 48 2097155) 5 1
    mqtt_checked_mqtt_encode_connect_typed false name 0 =
      mqtt_checked_checked_typed (mqtt_checked_copy_typed client 16 name) 0 ∧
    mqtt_checked_mqtt_encode_publish_typed false name 0 false 0 [] [] =
      mqtt_checked_checked_typed (mqtt_checked_copy_typed (mqtt_checked_copy_typed publish 6 name) 65541 []) 0 ∧
    mqtt_checked_mqtt_encode_subscribe_typed false 1 name 0 =
      mqtt_checked_checked_typed (mqtt_checked_emit_typed (mqtt_checked_copy_typed sub 8 name) 65543 0) 0 ∧
    mqtt_checked_mqtt_encode_publish_typed false [97] 0 false 0 [] payload =
      mqtt_checked_checked_typed (mqtt_checked_copy_typed (mqtt_checked_copy_typed large 7 [97]) 8 payload) 0 := by
  dsimp only
  refine ⟨?_, ?_, ?_, ?_⟩
  all_goals
    simp only [mqtt_checked_mqtt_encode_connect_typed, mqtt_checked_mqtt_encode_publish_typed,
      mqtt_checked_mqtt_encode_subscribe_typed, mqtt_checked_filter_frame_typed, hn, hp]
    rw [dite_eq_right (by decide)]
    simp only [Bool.false_eq_true, ↓reduceDIte, show aU8VecLenTyped [] = 0 from rfl,
      show aU8VecLenTyped [97] = 1 from rfl, Int.reduceAdd, Int.reduceMul,
      show mqtt_checked_mqtt_vbi_size_typed 65547 = 3 by decide,
      show mqtt_checked_mqtt_vbi_size_typed 65537 = 3 by decide,
      show mqtt_checked_mqtt_vbi_size_typed 65540 = 3 by decide,
      show mqtt_checked_mqtt_vbi_size_typed 2097155 = 4 by decide]

-- Byte images rule out an empty encoder satisfying the conditional postcondition.
theorem encoder_images :
    mqtt_checked_mqtt_encode_connect_typed false [97] 60 = [16,13,0,4,77,81,84,84,4,2,0,60,0,1,97] ∧
    mqtt_checked_mqtt_encode_connect_typed false [97] 31 = [16,13,0,4,77,81,84,84,4,2,0,31,0,1,97] ∧
    mqtt_checked_mqtt_encode_connect_typed true [97] 257 = [16,14,0,4,77,81,84,84,5,2,1,1,0,0,1,97] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 1 [97] 16 = [130,7,0,1,0,0,1,97,16] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 257 [97] 1 = [130,7,1,1,0,0,1,97,1] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 1 [97] 2 = [130,7,0,1,0,0,1,97,2] ∧
    mqtt_checked_mqtt_encode_connect_typed true [97] 0 = [16,14,0,4,77,81,84,84,5,2,0,0,0,0,1,97] ∧
    mqtt_checked_mqtt_encode_connack_typed false true 0 = [32,2,1,0] ∧
    mqtt_checked_mqtt_encode_connack_typed true false 135 = [32,3,0,135,0] ∧
    mqtt_checked_mqtt_encode_publish_typed false [97] 0 false 1 [] [] = [] ∧
    mqtt_checked_mqtt_encode_publish_typed false [97] 0 false 0 [1,1] [] = [] ∧
    mqtt_checked_mqtt_encode_publish_typed false [97] 0 false 0 [] [0,255] = [48,5,0,1,97,0,255] ∧
    mqtt_checked_mqtt_encode_publish_typed true [97] 1 true 258 [1,1] [0,255] = [51,10,0,1,97,1,2,2,1,1,0,255] ∧
    mqtt_checked_mqtt_encode_publish_typed true [97] 2 false 65535 [] [] = [52,6,0,1,97,255,255,0] ∧
    mqtt_checked_mqtt_encode_subscribe_typed true 1 [97] 42 = [130,7,0,1,0,0,1,97,42] ∧
    mqtt_checked_mqtt_encode_unsubscribe_typed false 1 [97] = [162,5,0,1,0,1,97] ∧
    mqtt_checked_mqtt_encode_suback_typed true 2 2 = [144,4,0,2,0,2] := by decide +kernel

theorem control_roundtrip (v : Bool) :
    let f := if v then 1 else 0
    mqtt_checked_mqtt_encode_pingreq_typed = [192,0] ∧ validate mqtt_checked_mqtt_encode_pingreq_typed f = 0 ∧
    mqtt_checked_mqtt_encode_pingresp_typed = [208,0] ∧ validate mqtt_checked_mqtt_encode_pingresp_typed f = 0 ∧
    mqtt_checked_mqtt_encode_disconnect_typed = [224,0] ∧ validate mqtt_checked_mqtt_encode_disconnect_typed f = 0 := by
  cases v <;> decide +kernel

-- Both success handshake packets are accepted for every nonzero 16-bit ID.
private theorem ack_bytes (id : Int) (lo : 1 ≤ id) (hi : id ≤ 65535) :
    mqtt_checked_mqtt_encode_puback_typed id = [64,2,id / 256,id % 256] ∧
    mqtt_checked_mqtt_encode_pubrel_typed id = [98,2,id / 256,id % 256] := by
  have wrap (x : Int) (h : 0 ≤ x) (u : x < 65536) : aFxWrap x = x := by
    unfold aFxWrap aFxHalf aFxModVal
    rw [show Int.emod x 2305843009213693952 = x from Int.emod_eq_of_lt h (by omega)]
    dsimp only
    rw [ite_eq_right (by omega)]
  have hs : aFxShrInt id 8 = id / 256 := by
    unfold aFxShrInt
    rw [wrap id (by omega) (by omega)]
    change aFxWrap (Int.fdiv id 256) = _
    rw [Int.fdiv_eq_ediv, ite_eq_left (Or.inl (by decide)), Int.sub_zero]
    exact wrap _ (by omega) (by omega)
  have hl : aFxAndInt id 255 = id % 256 := by
    unfold aFxAndInt
    rw [show Int.emod id aFxModVal = id from Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega),
        show (Int.emod 255 aFxModVal).toNat = 2^8 - 1 by decide, Nat.and_two_pow_sub_one_eq_mod,
        Int.ofNat_eq_natCast, wrap _ (by omega) (by omega)]
    omega
  simp only [mqtt_checked_mqtt_encode_puback_typed, mqtt_checked_mqtt_encode_pubrel_typed,
    mqtt_checked_ack_frame_typed, Bool.or_eq_true, decide_eq_true_eq,
    show ¬(id < 1 ∨ id > 65535) by omega, ↓reduceDIte, mqtt_checked_put16_typed, hs, hl,
    show mqtt_checked_frame_typed 64 2 = [64,2,0,0] by decide +kernel,
    show mqtt_checked_frame_typed 98 2 = [98,2,0,0] by decide +kernel]
  have write (h x y : Int) (a : 0 ≤ x) (b : x ≤ 255) (c : 0 ≤ y) (d : y ≤ 255) :
      mqtt_checked_emit_typed (mqtt_checked_emit_typed [h,2,0,0] 2 x) 3 y = [h,2,x,y] := by
    unfold mqtt_checked_emit_typed
    have w : aU8VecSetTyped [h,2,0,0] 2 x = [h,2,x,0] := by
      change [h,2,x % 256,0] = _
      rw [Int.emod_eq_of_lt a (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]
    simp only [show 2 < aU8VecLenTyped [h,2,0,0] from (by change (2 : Int) < 4; decide),
      show (2 : Int) ≥ 0 by decide, show x ≥ 0 from a, b, and_self, ↓reduceDIte, w]
    rw [dite_eq_left (by exact ⟨⟨⟨by decide, by change (3 : Int) < 4; decide⟩,c⟩,d⟩)]
    change [h,2,x,y % 256] = _
    rw [Int.emod_eq_of_lt c (by omega)]
  exact ⟨write _ _ _ (by omega) (by omega) (by omega) (by omega), write _ _ _ (by omega) (by omega) (by omega) (by omega)⟩

theorem ack_roundtrip (id : Int) (lo : 1 ≤ id) (hi : id ≤ 65535) (v : Bool) :
    validate (mqtt_checked_mqtt_encode_puback_typed id) (if v then 1 else 0) = 0 ∧
    validate (mqtt_checked_mqtt_encode_pubrel_typed id) (if v then 1 else 0) = 0 := by
  rw [(ack_bytes id lo hi).1, (ack_bytes id lo hi).2]
  have read (x : Int) : mqtt_checked_be16_typed [x,2,id / 256,id % 256] 2 = id := by
    change 256 * (id / 256 % 256) + id % 256 % 256 = id
    omega
  have body (h k : Int) (m : List Int) (f : Int) (a : 4 ≤ k) (b : k ≤ 7) :
      mqtt_checked_identified_typed [h,2,id / 256,id % 256] 2 4 k 0 f false 65535 268435455 m =
        mqtt_checked_status_typed (mqtt_checked_store_typed m 5 id) 0 := by
    simp only [mqtt_checked_identified_typed, show ¬k = 3 by omega, show ¬id = 0 by omega,
      read, show k ≥ 4 by omega, b, mqtt_checked_optional_reason_typed, Bool.and_eq_true,
      Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not, ↓reduceDIte,
      not_false_eq_true, true_or, true_and, show (4 : Int) - 2 ≥ 2 by decide, show ¬(4 : Int) < 0 by decide,
      show (2 : Int) + 2 = 4 by decide, and_self]
  have tick (b : List Int) (f k : Int)
      (step : mqtt_checked_advance_typed b 0 4 f 65535 268435455 [0,0,0,0,0,0,0,0] = [4,0,0,k,0,id,0,0]) :
      mqtt_checked_mqtt_meta_rc_typed (mqtt_checked_stream_typed b 0 0 4 f 1 65535 268435455 0 [0,0,0,0,0,0,0,0] 4) = 0 := by
    rw [mqtt_checked_stream_typed]
    have st : mqtt_checked_store_typed (mqtt_checked_store_typed [0,0,0,0,0,0,0,0] 1 0) 2 (0 - 0) = [0,0,0,0,0,0,0,0] := rfl
    dsimp only
    have last : mqtt_checked_stream_typed b 0 4 4 f 1 65535 268435455 1 [4,0,0,k,0,id,0,0] 3 = [0,1,4,k,0,id,0,0] := by
      rw [mqtt_checked_stream_typed]
      rfl
    rw [st, step]
    simp only [show mqtt_checked_mqtt_meta_rc_typed [4,0,0,k,0,id,0,0] = 4 from rfl,
      show (0 : Int) + 1 = 1 by decide, show (4 : Int) - 1 = 3 by decide, last]
    rfl
  have length2 (h : Int) : mqtt_checked_mqtt_read_vbi_typed [h,2,id / 256,id % 256] 1 4 = 2 := by
    unfold mqtt_checked_mqtt_read_vbi_typed
    rw [mqtt_checked_digits_typed]
    rfl
  have advance (h k f : Int) (header : h = 64 ∧ k = 4 ∨ h = 98 ∧ k = 6) :
      mqtt_checked_advance_typed [h,2,id / 256,id % 256] 0 4 f 65535 268435455 [0,0,0,0,0,0,0,0] =
        [4,0,0,k,0,id,0,0] := by
    have hd : mqtt_checked_oct_typed [h,2,id / 256,id % 256] 0 = h := by
      change h % 256 = h
      omega
    have kind : aFxShrInt h 4 = k := by rcases header with ⟨rfl,rfl⟩ | ⟨rfl,rfl⟩ <;> decide
    have packet (m : List Int) : mqtt_checked_packet_typed [h,2,id / 256,id % 256] 2 4 k 0 f 65535 268435455 m =
        mqtt_checked_status_typed (mqtt_checked_store_typed m 5 id) 0 := by
      rw [← body h k m f (by omega) (by omega)]
      rcases header with ⟨rfl,rfl⟩ | ⟨rfl,rfl⟩ <;> rfl
    have fix : mqtt_checked_fixed_typed k (aFxAndInt h 15) f = 0 := by
      rcases header with ⟨rfl,rfl⟩ | ⟨rfl,rfl⟩ <;> rfl
    simp only [mqtt_checked_advance_typed, hd, kind, fix, show (0 : Int) + 1 = 1 by decide,
      length2, show ¬k = 3 by omega, ↓reduceDIte, show mqtt_checked_mqtt_vbi_size_typed 2 = 1 by decide,
      show (1 : Int) + 1 = 2 by decide, show (2 : Int) + 2 = 4 by decide, mqtt_checked_step_typed, packet]
    rfl
  have front (h k f : Int) (header : h = 64 ∧ k = 4 ∨ h = 98 ∧ k = 6) (hf : f = 0 ∨ f = 1) :
      validate [h,2,id / 256,id % 256] f = 0 := by
    have pre : mqtt_checked_preflight_typed 4 0 4 f 268435460 1 65535 268435455 = 0 := by
      rcases hf with rfl | rfl <;> decide
    have size : aU8VecLenTyped [h,2,id / 256,id % 256] = 4 := rfl
    have go := tick [h,2,id / 256,id % 256] f k (advance h k f header)
    simp only [validate, mqtt_checked_mqtt_validate_typed, mqtt_checked_mqtt_validate_into_typed, size, pre,
      show ¬aI64VecLenTyped mqtt_checked_mqtt_meta_new_typed < 8 by decide,
      show ¬(4 : Int) < 0 by decide, show ¬(0 : Int) < 0 by decide, ↓reduceDIte,
      show mqtt_checked_result_typed mqtt_checked_mqtt_meta_new_typed 0 0 0 0 0 0 0 0 = [0,0,0,0,0,0,0,0] from rfl]
    exact go
  exact ⟨front 64 4 _ (by decide) (by cases v <;> decide), front 98 6 _ (by decide) (by cases v <;> decide)⟩

theorem ack_images :
    mqtt_checked_mqtt_encode_puback_typed 258 = [64,2,1,2] ∧
    mqtt_checked_mqtt_encode_pubrel_typed 258 = [98,2,1,2] ∧
    validate (mqtt_checked_mqtt_encode_puback_typed 258) 0 = 0 ∧
    validate (mqtt_checked_mqtt_encode_pubrel_typed 258) 1 = 0 := by decide +kernel

-- Empty client identifiers depend on the protocol level, not v5 session expiry.
theorem client_fields :
    validate [16,12,0,4,77,81,84,84,4,2,0,0,0,0] 0 = 0 ∧
    validate [16,13,0,4,77,81,84,84,4,0,0,0,0,1,97] 0 = 0 ∧
    validate [16,17,0,4,77,81,84,84,4,4,0,0,0,0,0,1,98,0,0] 0 = -6 ∧
    validate [16,19,0,4,77,81,84,84,5,4,0,0,0,0,0,0,0,1,97,0,0] 1 = 0 ∧
    validate [16,18,0,4,77,81,84,84,4,194,0,0,0,1,97,0,1,98,0,1] 0 = -6 ∧
    validate [16,14,0,4,77,81,84,84,4,2,0,0,0,1,97,0] 0 = -6 ∧
    validate [16,15,0,4,77,81,84,84,5,2,0,0,2,23,1,0,0] 1 = 0 ∧
    validate [16,12,0,4,77,81,84,84,4,0,0,0,0,0] 0 = -6 ∧
    validate [16,13,0,4,77,81,84,84,5,0,0,0,0,0,0] 1 = 0 ∧
    validate [16,18,0,4,77,81,84,84,5,0,0,60,5,17,0,0,14,16,0,0] 1 = 0 ∧
    validate [16,16,0,4,77,81,84,84,4,130,0,0,0,1,97,0,1,255] 0 = -5 ∧
    validate [16,19,0,4,77,81,84,84,4,6,0,0,0,1,97,0,1,43,0,1,255] 0 = -6 ∧
    validate [16,26,0,4,77,81,84,84,5,6,0,0,0,0,1,97,5,24,0,0,0,0,0,1,98,0,1,255] 1 = 0 := by decide +kernel

-- Check the dependency outside AUTH too, where data alone must still fail.
theorem authentication :
    validate [16,16,0,4,77,81,84,84,5,2,0,0,3,22,0,0,0,0] 1 = -8 ∧
    validate [240,7,24,5,38,0,0,0,0] 1 = -8 ∧ validate [240,6,24,4,21,0,1,255] 1 = -8 ∧
    validate [240,6,21,4,21,0,1,97] 1 = -11 ∧
    validate [240,0] 1 = 0 ∧ validate [240,1,0] 1 = -8 ∧ validate [240,2,0,0] 1 = -8 ∧
    validate [240,1,24] 1 = -8 ∧ validate [240,2,24,0] 1 = -8 ∧
    validate [240,1,25] 1 = -8 ∧ validate [240,2,25,0] 1 = -8 ∧
    validate [240,5,24,3,31,0,0] 1 = -8 ∧ validate [240,5,24,3,22,0,0] 1 = -8 ∧
    validate [240,6,24,4,21,0,1,97] 1 = 0 ∧ validate [240,6,25,4,21,0,1,97] 1 = 0 ∧
    validate [32,6,0,0,3,22,0,0] 1 = -8 ∧ validate [32,10,0,0,7,22,0,0,21,0,1,97] 1 = 0 := by decide +kernel

-- A zero low octet does not make a 256-byte Topic Name empty.
theorem wide_topic :
    validate (mqtt_checked_mqtt_encode_publish_typed true (List.replicate 256 97) 0 false 0 [] []) 1 = 0 := by decide +kernel

theorem publish_alias :
    validate [50,5,0,0,0,1,0] 1 = -7 ∧ validate [48,5,0,0,2,1,1] 1 = -7 ∧
    validate [48,1,0] 1 = -5 ∧ validate [48,7,0,1,97,3,3,0,0] 1 = 0 ∧
    mqtt_checked_mqtt_validate_typed [48,7,0,1,97,3,35,0,1,48,6,0,0,3,35,0,1] 0 17 1 17 2 0 2 = 0 ∧
    validate [48,6,0,0,3,35,0,5] 1 = 0 ∧ validate [50,8,0,0,0,1,3,35,0,5] 1 = 0 ∧
    validate [48,6,0,0,3,35,0,5] 0 = -7 ∧ validate [48,3,0,0,0] 1 = -7 ∧
    validate [48,6,0,0,0,35,0,1] 1 = -7 ∧ validate [48,6,0,0,3,35,0,0] 1 = -8 ∧
    mqtt_checked_mqtt_encode_publish_typed true [] 0 false 0 [35,0,5] [] = [48,6,0,0,3,35,0,5] := by decide +kernel

theorem connack_properties :
    validate [32,2,0,6] 0 = -6 ∧ validate [32,6,0,0,3,33,0,0] 1 = -8 ∧
    validate [32,6,0,0,3,19,0,0] 1 = 0 ∧ validate [32,6,0,0,3,34,0,0] 1 = 0 ∧
    validate [32,8,0,0,5,39,0,1,0,0] 1 = 0 ∧ validate [32,10,0,0,7,39,0,0,0,0,42,1] 1 = -8 ∧
    validate [32,2,1,1] 0 = -6 ∧ validate [32,3,1,128,0] 1 = -6 ∧
    validate [32,6,0,0,3,18,0,0] 1 = -8 ∧ validate [32,7,0,0,4,18,0,1,97] 1 = 0 ∧
    validate [32,6,0,0,3,19,0,60] 1 = 0 ∧ validate [32,5,0,0,2,19,0] 1 = -8 ∧
    validate [32,7,0,0,4,26,0,1,97] 1 = 0 ∧ validate [32,7,0,0,4,26,0,1,255] 1 = -8 ∧
    validate [32,8,0,0,5,39,0,0,0,1] 1 = 0 := by decide +kernel

-- After the UTF-8 check, a plain Topic Name needs exactly one step per byte.
-- Prove both sides of the fuel boundary without evaluating a 65535-byte list.
theorem max_topic (b : List Int) (p e : Int) (pos : 0 ≤ p) (size : e = p + 65537)
    (field : mqtt_checked_field_typed b p e false = e)
    (plain : ∀ i, p + 2 ≤ i → i < e → mqtt_checked_oct_typed b i ≠ 35 ∧ mqtt_checked_oct_typed b i ≠ 43) :
    mqtt_checked_topic_typed b p e false 0 = e := by
  have walk (n : Nat) (i : Int) (lo : p + 2 ≤ i) (hi : i ≤ e) :
      mqtt_checked_levels_typed b (p + 2) i e false 0 n = if e - i ≤ (n : Int) then e else -7 := by
    induction n generalizing i with
    | zero =>
      rw [mqtt_checked_levels_typed]
      split <;> split <;> omega
    | succ n ih =>
      rw [mqtt_checked_levels_typed]
      by_cases last : i = e
      · rw [dite_eq_left last, ite_eq_left (by omega)]
      have safe := plain i lo (by omega)
      have ok (l r z : Bool) : mqtt_checked_wildcard_typed (mqtt_checked_oct_typed b i) l r z false 0 = 0 := by
        simp only [mqtt_checked_wildcard_typed, safe.1, safe.2, decide_false, Bool.not_false,
          Bool.and_self, ↓reduceDIte]
      simp only [last, show ¬(n.succ : Int) ≤ 0 by omega, ↓reduceDIte, ok, show ¬(0 : Int) < 0 by decide]
      simp only [show (n.succ : Int) - 1 = n by omega, ih (i + 1) (by omega) (by omega)]
      split <;> split <;> omega
  simp only [mqtt_checked_topic_typed, field, Bool.false_eq_true, ↓reduceDIte,
    show ¬e < 0 by omega, Bool.or_eq_true, decide_eq_true_eq]
  have full := walk 65535 (p + 2) (by omega) (by omega)
  simp only [show ((65535 : Nat) : Int) = 65535 from rfl, show e - (p + 2) ≤ 65535 by omega, ↓reduceIte] at full
  rw [dite_eq_right (by omega), full]

-- Only the complete "$share/" prefix introduces a ShareName.
theorem shared_filters :
    validate [162,13,0,1,0,0,8,47,115,104,97,114,101,47,97] 1 = 0 ∧
    validate [162,13,0,1,0,0,8,33,115,104,97,114,101,47,97] 1 = 0 ∧
    validate [162,13,0,1,0,0,8,36,120,104,97,114,101,47,97] 1 = 0 ∧
    validate [162,13,0,1,0,0,8,36,115,104,97,114,98,47,97] 1 = 0 ∧
    validate [162,13,0,1,0,9,36,115,104,97,114,101,47,47,97] 0 = 0 ∧
    validate [162,6,0,1,0,2,33,43] 0 = -7 ∧
    validate [162,12,0,1,0,0,7,36,115,104,97,114,101,47] 1 = -7 ∧
    validate [162,15,0,1,0,0,10,36,115,104,97,114,101,47,35,47,97] 1 = -7 ∧
    validate [162,13,0,1,0,0,8,36,97,104,97,114,101,47,97] 1 = 0 ∧
    validate [162,13,0,1,0,0,8,36,115,104,97,97,101,47,97] 1 = 0 ∧
    validate [162,16,0,1,0,0,11,36,115,104,97,114,101,47,103,35,47,97] 1 = -7 ∧
    validate [162,14,0,1,0,0,9,36,115,104,97,114,101,47,47,97] 1 = -7 ∧
    validate [162,15,0,1,0,0,10,36,115,104,97,114,101,47,43,47,35] 1 = -7 ∧
    validate [162,14,0,1,0,0,9,36,115,104,97,114,101,97,47,43] 1 = 0 ∧
    validate [130,16,0,1,0,0,10,36,115,104,97,114,101,47,97,47,43,4] 1 = -7 := by decide +kernel

-- Keep budgets independent and commit only complete packets, even after parsing properties.
theorem stream_prefix :
    mqtt_checked_mqtt_validate_typed [130,9,0,1,2,11,1,0,1,97,0] 0 11 1 11 1 1 1 = 0 ∧
    mqtt_checked_mqtt_validate_typed [192,0,208] 0 3 0 3 2 0 0 = -11 ∧
    mqtt_checked_mqtt_validate_typed [50,4,0,1,97,0,192,0] 0 8 0 8 2 0 0 = -7 ∧
    mqtt_checked_mqtt_validate_into_typed [64,2,42,177,130,5,0,1,2,11,1] 0 11 1 100 9 9 9
      mqtt_checked_mqtt_meta_new_typed = [-7,1,4,4,0,10929,0,0] ∧
    mqtt_checked_mqtt_validate_into_typed [192,0,48,8,0,1,97,4,1,0,1,2] 0 12 1 100 9 9 9
      mqtt_checked_mqtt_meta_new_typed = [-8,1,2,12,0,0,0,0] ∧
    mqtt_checked_mqtt_validate_into_typed [192,0,130,9,0,1,2,11,1,0,1,97,3] 0 13 1 100 9 9 9
      mqtt_checked_mqtt_meta_new_typed = [-7,1,2,12,0,0,0,0] := by decide +kernel

-- Starting with dirty storage distinguishes clearing a field from leaving it alone.
theorem dirty_metadata :
    let dirty := List.replicate 8 (77 : Int)
    mqtt_checked_mqtt_validate_into_typed [64,2,18,52,192,0] 0 6 0 100 9 9 9 dirty = [0,2,6,12,0,0,0,0] ∧
    mqtt_checked_mqtt_validate_into_typed [48,6,0,1,97,2,1,1,48,1,0] 0 11 1 100 9 9 9 dirty = [-5,1,8,3,0,0,1,0] ∧
    mqtt_checked_mqtt_validate_into_typed [192,1,0] 0 3 0 100 9 9 9 dirty = [-7,0,0,0,0,0,0,0] ∧
    mqtt_checked_mqtt_validate_into_typed [] 0 0 0 100 9 9 9 dirty = [-2,0,0,0,0,0,0,0] := by decide +kernel

theorem error_precedence :
    validate [16,21,0,4,77,81,84,84,5,6,0,0,0,0,1,97,1,127,0,1,98,0,0] 1 = -8 ∧
    validate [16,9,0,4,77,81,84,84,5,2,0] 1 = -6 ∧ validate [32,1,0] 1 = -6 ∧
    validate [48,2,0,0] 1 = -8 ∧
    validate [16,19,0,4,77,81,84,84,4,194,0,0,0,1,97,0,1,255,0,1,98] 0 = -5 ∧
    validate [16,19,0,4,77,81,84,84,4,134,0,0,0,1,97,0,1,98,0,5,120] 0 = -6 ∧
    mqtt_checked_mqtt_validate_typed [48,5,0,1,97,1,38,0] 0 7 1 7 1 0 0 = -10 := by decide +kernel

theorem exact_errors :
    validate [16,13,0,5,77,81,84,84,4,2,0,0,0,1,97] 0 = -6 ∧
    validate [16,13,0,4,77,80,84,84,4,2,0,0,0,1,97] 0 = -6 ∧
    validate [16,13,0,4,77,255,84,84,4,2,0,0,0,1,97] 0 = -6 ∧
    validate [16,13,0,4,77,81,84,255,4,2,0,0,0,1,97] 0 = -6 ∧
    validate [144,3,0,1,237] 0 = -7 ∧ validate [176,3,0,1,0] 0 = -7 ∧
    validate [224,1,4] 1 = 0 ∧ validate [64,3,0,1,16] 1 = 0 ∧
    validate [64,8,0,1,0,4,31,0,1,97] 1 = 0 ∧ validate [224,6,156,4,28,0,1,97] 1 = 0 ∧
    validate [48,10,0,1,97,6,38,0,0,0,1,255] 1 = -8 ∧ validate [144,3,0,1,3] 0 = -7 ∧
    validate [192,1,0] 0 = -7 ∧ validate [208,1,0] 1 = -7 ∧
    validate [224,1,136] 1 = -11 ∧ validate [224,1,140] 1 = -11 ∧ validate [32,3,0,140,0] 1 = 0 ∧
    validate [192,0] 32 = -1 ∧ validate [] 0 = -2 ∧ validate [56,0] 0 = -3 ∧
    validate [192,128,0] 0 = -4 ∧ validate [48,3,0,1,0] 0 = -5 ∧ validate [32,2,2,0] 0 = -6 ∧
    validate [64,2,0,0] 0 = -7 ∧ validate [48,6,0,1,97,2,1,2] 1 = -8 ∧
    validate [240,0] 17 = -9 ∧ validate [192,0,208,0] 0 = -10 ∧ validate [240,1,26] 1 = -11 := by decide +kernel

end MqttCheckedProof

#print axioms MqttCheckedProof.preflight_exact
#print axioms MqttCheckedProof.invalid_policy
#print axioms MqttCheckedProof.vbi_width
#print axioms MqttCheckedProof.vbi_terminal
#print axioms MqttCheckedProof.vbi_wire
#print axioms MqttCheckedProof.ascii_controls
#print axioms MqttCheckedProof.utf8_pairs
#print axioms MqttCheckedProof.wildcard_levels
#print axioms MqttCheckedProof.fixed_header
#print axioms MqttCheckedProof.connect_policy
#print axioms MqttCheckedProof.subscription_options
#print axioms MqttCheckedProof.property_kinds
#print axioms MqttCheckedProof.repeatable
#print axioms MqttCheckedProof.property_rejection
#print axioms MqttCheckedProof.property_values
#print axioms MqttCheckedProof.reason_tables
#print axioms MqttCheckedProof.encoder_sound
#print axioms MqttCheckedProof.encoder_images
#print axioms MqttCheckedProof.control_roundtrip
#print axioms MqttCheckedProof.ack_roundtrip
#print axioms MqttCheckedProof.ack_images
#print axioms MqttCheckedProof.multibyte_tails
#print axioms MqttCheckedProof.client_fields
#print axioms MqttCheckedProof.authentication
#print axioms MqttCheckedProof.wide_topic
#print axioms MqttCheckedProof.stream_prefix
#print axioms MqttCheckedProof.publish_alias
#print axioms MqttCheckedProof.connack_properties
#print axioms MqttCheckedProof.shared_filters
#print axioms MqttCheckedProof.exact_errors
#print axioms MqttCheckedProof.encoder_ranges
#print axioms MqttCheckedProof.large_frames
#print axioms MqttCheckedProof.max_topic
#print axioms MqttCheckedProof.dirty_metadata
#print axioms MqttCheckedProof.error_precedence
