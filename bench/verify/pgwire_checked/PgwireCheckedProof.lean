-- @alien-proof: extracted
-- PostgreSQL v3.0. All statements use the mechanically extracted typed roots.
-- Clean-room proof and mutation methodology inspired by https://github.com/anthropics/rattle.
import PgwireCheckedExtracted

namespace PgwireCheckedProof
open AlienPrelude AlienTypedPrelude PgwireCheckedExtracted
set_option maxRecDepth 4096
set_option linter.unusedSimpArgs false

private theorem negated (x : Bool) : (!x) = true ↔ ¬ x = true := by cases x <;> decide

private theorem both (c : Prop) [Decidable c] (x : Bool) :
    (if c then x else false) = true ↔ c ∧ x = true := by by_cases h : c <;> simp [h]

private theorem either (c : Prop) [Decidable c] (x : Bool) :
    (if c then true else x) = true ↔ c ∨ x = true := by by_cases h : c <;> simp [h]

-- All capacities are inclusive. The subtraction form avoids unchecked addition.
theorem bounds (n off size f bytes msgs cap : Int) :
    pgwire_checked_preflight_typed n off size f bytes msgs cap =
    if off < 0 ∨ size < 0 ∨ f < 0 ∨ f > 31 ∨ bytes < 0 ∨ msgs < 0 ∨ cap < 0 then -1
    else if off > n ∨ size > n - off ∨ size < 4 ∨ size > bytes then -2 else 0 := by
  simp only [pgwire_checked_preflight_typed, Bool.or_eq_true, decide_eq_true_eq, or_assoc, dite_eq_ite]

-- The public entry point propagates every preflight rejection for arbitrary bytes.
theorem reject_early (b : List Int) (o n f lim msgs fields : Int)
    (h : pgwire_checked_preflight_typed (aU8VecLenTyped b) o n f lim msgs fields < 0) :
    pgwire_checked_pgwire_validate_typed b o n f lim msgs fields =
    pgwire_checked_preflight_typed (aU8VecLenTyped b) o n f lim msgs fields := by
  unfold pgwire_checked_pgwire_validate_typed pgwire_checked_pgwire_validate_into_typed
  by_cases hn : n < 0
  · have he : pgwire_checked_preflight_typed (aU8VecLenTyped b) o n f lim msgs fields = -1 := by
      simp only [pgwire_checked_preflight_typed, hn, decide_true, Bool.or_true, Bool.true_or, ↓reduceDIte]
    simp only [hn, he, ↓reduceDIte]; decide +kernel
  · have hm : pgwire_checked_reset_typed pgwire_checked_pgwire_meta_new_typed 8 =
        [-1,0,0,-1,0,-1,-1,-1] := by decide +kernel
    have hk : ¬aI64VecLenTyped pgwire_checked_pgwire_meta_new_typed < 8 := by decide
    simp only [hn, h, hk, ↓reduceDIte, hm]
    rfl

-- Every accepted frame advances by at least the header length and fits its room.
theorem framing (size room : Int) (initial : Bool) :
    pgwire_checked_frame_size_typed size room initial =
      if size > room ∨ size > 2147483647 then -2
      else if initial then (if size < 8 then -3 else 0) else if size < 4 then -5 else 0 := by
  simp only [pgwire_checked_frame_size_typed, Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite]

theorem startup_lengths (code size : Int) :
    pgwire_checked_startup_size_typed code size =
      if code = 196608 then (if size ≥ 8 then 0 else -3)
      else if code = 80877103 ∨ code = 80877104 then (if size = 8 then 0 else -3)
      else if code = 80877102 then (if size = 16 then 0 else -3) else -3 := by
  simp only [pgwire_checked_startup_size_typed, Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite]

-- The single NULL sentinel consumes no data. All other signed negatives fail.
theorem signed_lengths (size room err : Int) :
    pgwire_checked_value_size_typed size room err =
      if size = 4294967295 then 0 else if size > 2147483647 ∨ size > room then err else size := by
  simp only [pgwire_checked_value_size_typed, Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite]

theorem exact_end (cursor stop count : Int) :
    pgwire_checked_finish_typed cursor stop count =
      if cursor < 0 then cursor else if cursor = stop then count else -5 := by rfl

theorem oid_array (b : List Int) (p stop cap err : Int) :
    pgwire_checked_oids_typed b p stop cap err =
      let n := pgwire_checked_short_at_typed b p
      if p < 0 then -6 else if stop - p < 2 then err else if n > 32767 then err
      else if n > cap then -10
      else if stop - p = 2 + n * 4 then n else err := by
  simp only [pgwire_checked_oids_typed, negated, decide_eq_true_eq,
    dite_eq_ite, ite_not]

theorem row_limit (b : List Int) (p stop : Int) :
    pgwire_checked_execute_body_typed b p stop =
      if p < 0 then -6 else if stop - p = 4 then
        (if pgwire_checked_word_at_typed b p > 2147483647 then -7 else 0) else -7 := by
  simp only [pgwire_checked_execute_body_typed, negated, decide_eq_true_eq,
    dite_eq_ite, ite_not]

-- This layer receives non-ASCII lead octets. Invalid continuation, overlong,
-- surrogate, C1 and out-of-range cases are excluded independently of buffer end.
theorem scalar_width (x y z w : Int) :
    pgwire_checked_width_typed x y z w =
      if x < 194 ∨ x > 244 ∨ ¬(y ≥ 128 ∧ y ≤ 191) then 0
      else if x < 224 then (if x = 194 ∧ y < 160 then 0 else 2)
      else if ¬(z ≥ 128 ∧ z ≤ 191) then 0
      else if x < 240 then (if (x = 224 ∧ y < 160) ∨ (x = 237 ∧ y > 159) then 0 else 3)
      else if ¬(w ≥ 128 ∧ w ≤ 191) ∨ (x = 240 ∧ y < 144) ∨ (x = 244 ∧ y > 143) then 0 else 4 := by
  simp only [pgwire_checked_width_typed, dite_eq_ite]
  simp only [pgwire_checked_cont_typed, Bool.or_eq_true, negated, Bool.and_eq_true,
    decide_eq_true_eq, or_assoc, either]


-- The CopyOutResponse/Flush overlap is resolved by direction before policy.
theorem policies (tag f : Int) (back : Bool) :
    pgwire_checked_flag_backend_typed = 1 ∧ pgwire_checked_flag_expect_startup_typed = 2 ∧
    pgwire_checked_flag_forbid_cleartext_auth_typed = 4 ∧
    (pgwire_checked_blocked_typed tag back f = true ↔
      (back = false ∧ tag = 81 ∧ pgwire_checked_enabled_typed f 8 = true) ∨
      (pgwire_checked_enabled_typed f 16 = true ∧
       (tag = 100 ∨ tag = 99 ∨ (if back then tag = 71 ∨ tag = 72 ∨ tag = 87 else tag = 102)))) := by
  refine ⟨rfl, rfl, rfl, ?_⟩
  cases back <;> simp only [pgwire_checked_blocked_typed, pgwire_checked_copy_response_typed,
    pgwire_checked_flag_forbid_simple_query_typed, pgwire_checked_flag_forbid_copy_typed,
    Bool.not_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte,
    dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq, or_assoc, both, either,
    true_and, Bool.true_eq_false, false_and, false_or]

theorem challenges (code size : Int) (deny : Bool) :
    pgwire_checked_auth_size_typed code size deny =
      if deny = true ∧ (code = 3 ∨ code = 5) then -9
      else if code = 0 ∨ code = 2 ∨ code = 3 ∨ code = 6 ∨ code = 7 ∨ code = 9 then
        (if size = 4 then 0 else -8)
      else if code = 5 then (if size = 8 then 0 else -8)
      else if code = 8 ∨ code = 11 ∨ code = 12 then (if size > 4 then 0 else -8) else -8 := by
  simp only [pgwire_checked_auth_size_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    dite_eq_ite, or_assoc]

theorem fixed_responses (tag size status : Int) :
    pgwire_checked_fixed_back_typed tag size status =
      if tag = 90 then (if size = 1 ∧ (status = 73 ∨ status = 84 ∨ status = 69) then 0 else -5)
      else if tag = 75 then (if size = 8 then 0 else -5)
      else if tag = 49 ∨ tag = 50 ∨ tag = 51 ∨ tag = 73 ∨ tag = 110 ∨ tag = 115 then
        (if size = 0 then 0 else -5) else -3 := by
  simp only [pgwire_checked_fixed_back_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    dite_eq_ite, or_assoc]

theorem diagnostic_fields (b : List Int) (i : Int) :
    pgwire_checked_diagnostic_tag_typed b i = true ↔
      pgwire_checked_octet_typed b i ∈ [83,86,67,77,68,72,80,112,113,87,115,116,99,100,110,70,76,82] := by
  simp only [pgwire_checked_diagnostic_tag_typed, Bool.or_eq_true, decide_eq_true_eq,
    List.mem_cons, List.not_mem_nil, or_false, or_assoc]

-- Startup and challenge policy bits must survive unrelated restrictions.
theorem combined_policy (b : List Int) (p stop f cap : Int)
    (room : stop - p ≥ 4) (deny : pgwire_checked_enabled_typed f 4 = true)
    (code : pgwire_checked_word_at_typed b p = 3) :
    pgwire_checked_backend_typed b p stop 82 cap f = -9 ∧
    pgwire_checked_pgwire_validate_typed [82,0,0,0,8,0,0,0,3] 0 9 21 9 1 0 = -9 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,47] 0 8 10 8 1 0 = 0 := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_backend_typed, show ¬ stop - p < 0 by omega,
    show ¬ stop - p < 4 by omega, code, pgwire_checked_flag_forbid_cleartext_auth_typed,
    deny, ↓reduceDIte]
  rfl

-- For every initial frontend policy, a negotiation consumes the untagged
-- length, never a tag, even when unrelated policy bits are also set.
theorem startup_policy (b m : List Int) (p stop f cap : Int)
    (front : pgwire_checked_enabled_typed f 1 = false) (initial : pgwire_checked_enabled_typed f 2 = true)
    (room : stop - p ≥ 8) (len : pgwire_checked_word_at_typed b p = 8)
    (code : pgwire_checked_word_at_typed b (p+4) = 80877103) :
    pgwire_checked_step_typed b p p stop f cap m = pgwire_checked_record_at_typed
      (pgwire_checked_commit_frame_typed m b p (p+8-p) 0 0 false true) 0 (p+8) := by
  have hf : pgwire_checked_frame_size_typed 8 (stop-p) true = 0 := by
    simp only [pgwire_checked_frame_size_typed, show ¬ (8 : Int) > stop-p by omega, decide_false]; rfl
  have hs : pgwire_checked_startup_typed b p (p+8) 80877103 cap = 0 := by
    simp only [pgwire_checked_startup_typed, show p+8-p = 8 by omega]; rfl
  simp only [pgwire_checked_step_typed, front, initial, pgwire_checked_flag_expect_startup_typed,
    Bool.not_false, show ¬ p > p by omega, Bool.false_eq_true, show ¬ stop-p < 4 by omega,
    len, code, ↓reduceDIte, hf, hs, show ¬ (0 : Int) < 0 by omega]

-- No later tag, payload or policy combination may undo a frontend terminal.
theorem terminal_step (b m : List Int) (off p stop f cap : Int)
    (front : pgwire_checked_enabled_typed f 1 = false) (later : p > off)
    (last : pgwire_checked_slot_typed m 3 = 88 ∨ pgwire_checked_slot_typed m 7 ≥ 80877102) :
    pgwire_checked_step_typed b off p stop f cap m = pgwire_checked_record_at_typed m 0 (-11) := by
  have ht : pgwire_checked_terminal_typed m = true := by
    simpa only [pgwire_checked_terminal_typed, dite_eq_ite, either, decide_eq_true_eq] using last
  simp only [pgwire_checked_step_typed, front, Bool.not_false, later, ht, Bool.true_or, ↓reduceDIte]

-- Reaching the message cap cannot mask any frontend terminal with -10.
theorem terminal_budget (b m : List Int) (off p stop f msgs cap rem : Int)
    (more : p < stop) (fuel : rem > 0) (full : pgwire_checked_slot_typed m 1 ≥ msgs)
    (front : pgwire_checked_enabled_typed f 1 = false) (last : pgwire_checked_terminal_typed m = true) :
    pgwire_checked_stream_typed b off p stop f msgs cap m rem = pgwire_checked_record_at_typed m 0 (-11) ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,48,83,0,0,0,4] 0 13 2 13 1 0 = -11 ∧
    pgwire_checked_pgwire_validate_typed [88,0,0,0,4,83,0,0,0,4] 0 10 0 10 1 0 = -11 := by
  refine ⟨?_, by decide +kernel⟩
  rw [pgwire_checked_stream_typed]
  simp only [show p ≠ stop by omega, show ¬ rem ≤ 0 by omega, full, front, Bool.not_false, last, ↓reduceDIte]

theorem transport_boundaries :
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,47,81,0,0,0,6,97,0] 0 15 2 15 2 0 = -11 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,48,81,0,0,0,6,97,0] 0 15 2 15 2 0 = -11 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,47,83,0,0,0,4] 0 13 2 13 2 0 = -11 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,48,112,0,0,0,6,97,0] 0 15 2 15 2 0 = -11 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,16,4,210,22,46,0,0,0,1,0,0,0,2,83,0,0,0,4] 0 21 2 21 2 0 = -11 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,8,4,210,22,47,83,0,0,0,4] 0 13 2 13 1 0 = -11 := by decide +kernel

theorem ascii_text (b : List Int) (p stop : Int) (raw : Bool) (h : pgwire_checked_octet_typed b p < 128) :
    pgwire_checked_text_step_typed b p stop raw =
      let x := pgwire_checked_octet_typed b p
      if x = 0 then (if raw then -6 else 0)
      else if (x ≥ 32 ∧ x ≤ 126) ∨ x = 9 ∨ x = 10 ∨ x = 13 then 1 else -6 := by
  simp only [pgwire_checked_text_step_typed, h, ↓reduceDIte, dite_eq_ite, Bool.or_eq_true,
    Bool.and_eq_true, decide_eq_true_eq, or_assoc]

theorem slice_end (b : List Int) (p stop : Int) (outside : p ≥ stop) :
    pgwire_checked_look_typed b p stop = 0 ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,7,110,61,194,160] 0 8 0 9 1 0 = -7 := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_look_typed, show ¬ p < stop by omega, ↓reduceDIte]

theorem startup_keys (b : List Int) (p q : Int) :
    (pgwire_checked_key_bit_typed b p q =
      if q - p = 5 ∧ pgwire_checked_octet_typed b p = 117 ∧ pgwire_checked_octet_typed b (p+1) = 115 ∧
        pgwire_checked_octet_typed b (p+2) = 101 ∧ pgwire_checked_octet_typed b (p+3) = 114 then 1
      else if q - p = 9 ∧ pgwire_checked_word_at_typed b p = 1684108385 ∧
        pgwire_checked_word_at_typed b (p+4) = 1650553701 then 2 else 0) ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,16,0,3,0,0,117,115,88,114,0,97,0,0] 0 16 2 16 1 1 = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,23,0,3,0,0,117,115,101,114,0,97,0,117,115,101,88,0,98,0,0]
      0 23 2 23 1 2 = 0 := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_key_bit_typed, dite_eq_ite, both, decide_eq_true_eq]

theorem startup_budget (b : List Int) (p stop cap seen n rem : Int)
    (hr : rem ≥ 0) (more : p < stop) (full : n ≥ cap) :
    pgwire_checked_pairs_typed b p stop cap seen n rem hr = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,16,0,3,0,0,117,115,101,114,0,97,0,0] 0 16 2 16 1 0 = -4 := by
  refine ⟨?_, by decide +kernel⟩
  rw [pgwire_checked_pairs_typed]
  simp only [show p ≠ stop by omega, show ¬ p > stop by omega, full, ↓reduceDIte, dite_eq_ite, ite_self]

-- After user, an unprotected key with an empty value consumes exactly one pair.
theorem optional_pair (b : List Int) (p q stop cap n rem : Int) (hr : rem > 0)
    (more : p < stop) (room : n < cap) (key : pgwire_checked_octet_typed b p ≠ 0)
    (name : pgwire_checked_cstr_typed b p stop = q) (other : pgwire_checked_key_bit_typed b p q = 0)
    (value : pgwire_checked_cstr_typed b q stop = stop) (empty : stop = q+1) (pos : q ≥ 0) :
    pgwire_checked_pairs_typed b p stop cap 1 n rem = n+1 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,19,0,3,0,0,117,115,101,114,0,97,0,98,0,0,0] 0 19 2 19 1 2 = 0 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,25,0,3,0,0,117,115,101,114,0,97,0,111,112,116,105,111,110,115,0,0,0]
      0 25 2 25 1 2 = 0 := by
  refine ⟨?_, by decide +kernel⟩
  rw [pgwire_checked_pairs_typed]
  simp only [show p ≠ stop by omega, show ¬ rem ≤ 0 by omega, show ¬ p > stop by omega,
    show ¬ n ≥ cap by omega, key, name, other, value, show ¬ stop < 0 by omega,
    show pgwire_checked_enabled_typed 1 0 = false by decide, show (0 : Int) ≠ 1 by decide,
    decide_false, Bool.false_and, Bool.false_eq_true, ↓reduceDIte]
  rw [pgwire_checked_pairs_typed]; simp only [↓reduceDIte]; rfl

-- A pair list may finish only after user. Empty keys, duplicate protected
-- keys and empty user values fail before another pair can be consumed.
theorem startup_pairs (b : List Int) (p stop cap seen n rem : Int) (hr : rem ≥ 0) :
    pgwire_checked_pairs_typed b stop stop cap seen n rem hr =
      (if pgwire_checked_enabled_typed seen 1 then n else -4) ∧
    (p ≠ stop →
      let q := pgwire_checked_cstr_typed b p stop
      let bit := pgwire_checked_key_bit_typed b p q
      pgwire_checked_octet_typed b p = 0 ∨ pgwire_checked_enabled_typed seen bit = true ∨
        (bit = 1 ∧ pgwire_checked_cstr_typed b q stop ≤ q + 1) →
      pgwire_checked_pairs_typed b p stop cap seen n rem hr = -4) := by
  constructor
  · rw [pgwire_checked_pairs_typed]; simp only [↓reduceDIte, dite_eq_ite]
  · intro h
    dsimp only
    intro bad
    rw [pgwire_checked_pairs_typed]
    simp only [h, ↓reduceDIte, dite_eq_ite, either, Bool.and_eq_true, decide_eq_true_eq]
    split
    · rfl
    · rcases bad with hbad | hbad | hbad <;> simp only [hbad, or_true, true_or, true_and, ite_true, ite_self]

theorem field_limits (b : List Int) (p stop cap n rem : Int) (tagged : Bool)
    (hr : rem > 0) (hp : p < stop) :
    (pgwire_checked_octet_typed b p = 0 → pgwire_checked_fields_typed b p stop cap tagged 0 rem = -8) ∧
    (pgwire_checked_octet_typed b p ≠ 0 → n ≥ cap → pgwire_checked_fields_typed b p stop cap tagged n rem = -10) := by
  constructor
  · intro h; rw [pgwire_checked_fields_typed]; simp only [h, show ¬ rem ≤ 0 by omega,
      show ¬ p ≥ stop by omega, ↓reduceDIte]
  · intro h full; rw [pgwire_checked_fields_typed]; simp only [h, full, show ¬ rem ≤ 0 by omega,
      show ¬ p ≥ stop by omega, ↓reduceDIte]

-- The only unterminated branch is validated attribute text. Initial responses
-- require a nonempty mechanism and an exact signed payload length.
theorem password_shape (b : List Int) (p stop : Int) :
    pgwire_checked_password_typed b p stop =
      let q := pgwire_checked_cstr_typed b p stop
      if q = stop then 0 else if q < 0 then
        (if h : stop - p ≥ 3 then
          (if pgwire_checked_octet_typed b (p+1) = 61 ∧ pgwire_checked_text_loop_typed b p stop true (stop-p) = stop
           then 0 else -7) else -7)
      else if q = p+1 ∨ stop-q < 4 then -7 else
        let room := stop-q-4
        if pgwire_checked_value_size_typed (pgwire_checked_word_at_typed b q) room (-7) = room then 0 else -7 := by
  by_cases h : stop - p ≥ 3 <;>
    simp only [pgwire_checked_password_typed, h, ↓reduceDIte, dite_eq_ite, both, Bool.or_eq_true,
      Bool.false_eq_true, decide_eq_true_eq, ↓reduceIte]

theorem argument_counts (b : List Int) (p q stop cap : Int) (hp : p ≥ 0) (hq : q ≥ 0)
    (room : stop - q ≥ 2) (arr : pgwire_checked_formats_end_typed b p stop cap (-7) 1 = q)
    (bad : pgwire_checked_short_at_typed b q > 32767 ∨
      (pgwire_checked_short_at_typed b q ≤ cap ∧ pgwire_checked_short_at_typed b p > 1 ∧
       pgwire_checked_short_at_typed b p ≠ pgwire_checked_short_at_typed b q)) :
    pgwire_checked_bind_body_typed b p stop cap = -7 ∧
    pgwire_checked_function_call_typed b (p-4) stop cap = -7 := by
  simp only [pgwire_checked_bind_body_typed, pgwire_checked_function_call_typed, Int.sub_add_cancel,
    arr, show ¬ p < 0 by omega, show ¬ q < 0 by omega, show ¬ stop - q < 2 by omega, ↓reduceDIte,
    Bool.and_eq_true, negated, decide_eq_true_eq]
  rcases bad with h | ⟨h, h1, h2⟩
  · simp only [h, ↓reduceDIte, and_self]
  · simp only [show ¬ pgwire_checked_short_at_typed b q > cap by omega, h1, h2, not_false_eq_true,
      and_self, ↓reduceDIte, dite_eq_ite, ite_self]

theorem call_budget (b : List Int) (p q stop cap : Int) (hq : q ≥ 0) (room : stop-q ≥ 2)
    (arr : pgwire_checked_formats_end_typed b (p+4) stop cap (-7) 1 = q)
    (valid : pgwire_checked_short_at_typed b q ≤ 32767) (full : pgwire_checked_short_at_typed b q > cap) :
    pgwire_checked_frontend_typed b p stop 70 cap = -10 ∧
    pgwire_checked_pgwire_validate_typed [70,0,0,0,12,0,0,0,1,0,0,0,33] 0 13 0 13 1 32 = -10 := by
  refine ⟨?_, by decide +kernel⟩
  change pgwire_checked_function_call_typed b p stop cap = -10
  simp only [pgwire_checked_function_call_typed, arr, show ¬ q < 0 by omega, show ¬ stop-q < 2 by omega,
    show ¬ pgwire_checked_short_at_typed b q > 32767 by omega, full, ↓reduceDIte]

-- Exactly one argument ends two bytes before the frame boundary, not at the count.
theorem call_value (b : List Int) (p q r stop cap : Int) (hq : q ≥ 0) (room : stop-q ≥ 2) (hc : cap ≥ 1)
    (arr : pgwire_checked_formats_end_typed b (p+4) stop cap (-7) 1 = q)
    (nf : pgwire_checked_short_at_typed b (p+4) ≤ 1) (count : pgwire_checked_short_at_typed b q = 1)
    (walk : pgwire_checked_values_end_typed b (q+2) stop (-7) 1 = r) (hr : r ≥ 0)
    (tail : stop-r = 2) (fmt : pgwire_checked_short_at_typed b r ≤ 1) :
    pgwire_checked_function_call_typed b p stop cap = 1 ∧
    pgwire_checked_pgwire_validate_into_typed [70,0,0,0,21,0,0,0,1,0,1,0,1,0,1,0,0,0,1,90,0,1]
      0 22 0 22 1 1 pgwire_checked_pgwire_meta_new_typed = [0,1,22,70,1,-1,-1,-1] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_function_call_typed, arr, count, show ¬ q < 0 by omega, show ¬ stop-q < 2 by omega,
    show ¬ (1 : Int) > 32767 by decide, show ¬ 1 > cap by omega, show (1 : Int) > 0 by decide,
    show ¬ pgwire_checked_short_at_typed b (p+4) > 1 by omega, walk, show ¬ r < 0 by omega, tail,
    show ¬ pgwire_checked_short_at_typed b r > 1 by omega, decide_false, decide_true, Bool.not_true,
    Bool.false_and, Bool.false_eq_true, ↓reduceDIte]

theorem result_format (b : List Int) (p stop cap : Int)
    (arr : pgwire_checked_formats_end_typed b (p+4) stop cap (-7) 1 = stop-4)
    (room : stop ≥ 4) (hc : cap ≥ 0) (nf : pgwire_checked_short_at_typed b (p+4) ≤ 1)
    (empty : pgwire_checked_short_at_typed b (stop-4) = 0) (bad : pgwire_checked_short_at_typed b (stop-2) > 1) :
    pgwire_checked_function_call_typed b p stop cap = -7 := by
  simp only [pgwire_checked_function_call_typed, arr, empty, show ¬ stop-4 < 0 by omega,
    show ¬ stop-(stop-4) < 2 by omega, show ¬ 0 > cap by omega,
    show ¬ pgwire_checked_short_at_typed b (p+4) > 1 by omega, show stop-4+2 = stop-2 by omega,
    bad, show ¬ (0 : Int) > 32767 by decide, show ¬ (0 : Int) > 0 by decide,
    decide_false, decide_true, Bool.false_and, Bool.false_eq_true, ↓reduceDIte, dite_eq_ite, ite_self]

theorem format_codes (b : List Int) (p limit rem : Int) (hr : rem > 0)
    (bad : pgwire_checked_short_at_typed b p > limit) :
    pgwire_checked_formats_typed b p limit rem = false := by
  rw [pgwire_checked_formats_typed]; simp only [show ¬ rem ≤ 0 by omega, bad, ↓reduceDIte]

theorem format_array (b : List Int) (p stop cap err limit : Int) :
    pgwire_checked_formats_end_typed b p stop cap err limit =
      let n := pgwire_checked_short_at_typed b p
      if stop-p < 2 then err else if n > 32767 then err else if n > cap then -10
      else if n*2 > stop-(p+2) then err else if h : n > 0 then
        (if pgwire_checked_formats_typed b (p+2) limit n then p+2+n*2 else err) else p+2 := by rfl

theorem column_stride (b : List Int) (p stop : Int) :
    pgwire_checked_column_end_typed b p stop =
      let q := pgwire_checked_cstr_typed b p stop
      let code := pgwire_checked_short_at_typed b (q+16)
      if q < 0 then -6 else if stop-q < 18 then -8 else if code = 0 ∨ code = 1 then q+18 else -8 := by
  simp only [pgwire_checked_column_end_typed, Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite, Int.add_assoc]
  rfl

theorem notification_size (b : List Int) (p stop cap f : Int) (h : stop-p ≥ 0) :
    pgwire_checked_backend_typed b p stop 65 cap f =
      if stop-p < 4 then -8 else pgwire_checked_last_string_typed b (pgwire_checked_cstr_typed b (p+4) stop) stop := by
  simp only [pgwire_checked_backend_typed, show ¬ stop-p < 0 by omega, ↓reduceDIte]; rfl

theorem row_sign (b : List Int) (p stop cap f tag : Int) (h : tag = 84 ∨ tag = 68)
    (room : stop-p ≥ 2) (bad : pgwire_checked_short_at_typed b p > 32767) :
    pgwire_checked_backend_typed b p stop tag cap f = -8 := by
  rcases h with rfl | rfl <;> simp only [pgwire_checked_backend_typed, show ¬ stop-p < 0 by omega,
    show ¬ stop-p < 2 by omega, bad, ↓reduceDIte] <;> rfl

-- CopyData is opaque; CopyDone must have no payload, in either direction.
theorem copy_payload (b : List Int) (p stop cap f : Int) (hp : p ≥ 0)
    (allow : pgwire_checked_enabled_typed f 16 = false) :
    pgwire_checked_payload_typed b p stop 100 cap f = 0 ∧
    pgwire_checked_payload_typed b p stop 99 cap f = (if p = stop then 0 else -5) ∧
    pgwire_checked_pgwire_validate_typed [100,0,0,0,6,255,0] 0 7 1 7 1 0 = 0 ∧
    pgwire_checked_pgwire_validate_typed [99,0,0,0,4] 0 5 1 5 1 0 = 0 ∧
    pgwire_checked_pgwire_validate_typed [99,0,0,0,5,0] 0 6 1 6 1 0 = -5 := by
  refine ⟨?_, ?_, by decide +kernel⟩ <;>
    simp only [pgwire_checked_payload_typed, pgwire_checked_blocked_typed, pgwire_checked_flag_forbid_copy_typed,
      allow, pgwire_checked_finish_typed, show ¬ p < 0 by omega, dite_eq_ite] <;>
    cases pgwire_checked_enabled_typed f pgwire_checked_flag_backend_typed <;> rfl

theorem response_count (b : List Int) (p stop cap f : Int) (room : stop-p ≥ 0) :
    (pgwire_checked_backend_typed b p stop 86 cap f = if cap < 1 then -10 else
      pgwire_checked_finish_typed (pgwire_checked_values_end_typed b p stop (-8) 1) stop 1) ∧
    pgwire_checked_pgwire_validate_typed [86,0,0,0,8,0,0,0,0] 0 9 1 9 1 0 = -10 ∧
    pgwire_checked_pgwire_validate_typed [86,0,0,0,8,255,255,255,255] 0 9 1 9 1 0 = -10 ∧
    pgwire_checked_pgwire_validate_typed [86,0,0,0,9,0,0,0,1,90] 0 10 1 10 1 0 = -10 ∧
    pgwire_checked_pgwire_validate_into_typed [86,0,0,0,8,0,0,0,0] 0 9 1 9 1 1
      pgwire_checked_pgwire_meta_new_typed = [0,1,9,86,1,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [86,0,0,0,8,255,255,255,255] 0 9 1 9 1 1
      pgwire_checked_pgwire_meta_new_typed = [0,1,9,86,1,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [86,0,0,0,9,0,0,0,1,90] 0 10 1 10 1 1
      pgwire_checked_pgwire_meta_new_typed = [0,1,10,86,1,-1,-1,-1] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_backend_typed, show ¬ stop-p < 0 by omega, ↓reduceDIte]; rfl

theorem description_budget (b : List Int) (p stop cap f : Int) (hp : p ≥ 0) (room : stop-p ≥ 2)
    (valid : pgwire_checked_short_at_typed b p ≤ 32767) (full : pgwire_checked_short_at_typed b p > cap) :
    pgwire_checked_backend_typed b p stop 116 cap f = -10 ∧
    pgwire_checked_pgwire_validate_typed [116,0,0,0,6,0,33] 0 7 1 7 1 32 = -10 := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_backend_typed, show ¬ stop-p < 0 by omega, pgwire_checked_oids_typed,
    show ¬ p < 0 by omega, show ¬ stop-p < 2 by omega, show ¬ pgwire_checked_short_at_typed b p > 32767 by omega,
    full, ↓reduceDIte]; rfl

theorem sasl_budget (b : List Int) (p stop cap f : Int) (room : stop-p ≥ 4)
    (sasl : pgwire_checked_word_at_typed b p = 10) :
    pgwire_checked_backend_typed b p stop 82 cap f = pgwire_checked_fields_typed b (p+4) stop cap false 0 (stop-p) ∧
    pgwire_checked_pgwire_validate_typed [82,0,0,0,13,0,0,0,10,65,0,66,0,0] 0 14 1 14 1 1 = -10 := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_backend_typed, show ¬ stop-p < 0 by omega, show ¬ stop-p < 4 by omega,
    sasl, ↓reduceDIte]

theorem copy_modes (b : List Int) (p stop cap f tag : Int) (h : tag = 71 ∨ tag = 72 ∨ tag = 87)
    (room : stop-p ≥ 3) (mode : pgwire_checked_octet_typed b p ≤ 1) :
    pgwire_checked_backend_typed b p stop tag cap f = pgwire_checked_finish_typed
      (pgwire_checked_formats_end_typed b (p+1) stop cap (-8) (pgwire_checked_octet_typed b p))
      stop (pgwire_checked_short_at_typed b (p+1)) := by
  rcases h with rfl | rfl | rfl <;> simp only [pgwire_checked_backend_typed,
    show ¬ stop-p < 0 by omega, show ¬ stop-p < 3 by omega,
    show ¬ pgwire_checked_octet_typed b p > 1 by omega, decide_false, ↓reduceDIte] <;> rfl

theorem negotiate_version (b : List Int) (p stop cap f : Int) (h : stop-p ≥ 0) :
    pgwire_checked_backend_typed b p stop 118 cap f =
      let n := pgwire_checked_word_at_typed b (p+4)
      if stop-p < 8 then -8 else if pgwire_checked_word_at_typed b p > 2147483647 ∨ n > 2147483647 then -8
      else if n > cap then -10 else pgwire_checked_finish_typed
        (if h : n > 0 then pgwire_checked_options_end_typed b (p+8) stop n else p+8) stop n := by
  have dispatch : pgwire_checked_backend_typed b p stop 118 cap f = pgwire_checked_negotiate_typed b p stop cap := by
    simp only [pgwire_checked_backend_typed, show ¬ stop-p < 0 by omega, ↓reduceDIte]; rfl
  rw [dispatch]; simp only [pgwire_checked_negotiate_typed, Bool.or_eq_true, decide_eq_true_eq, dite_eq_ite]

-- These frames include an otherwise valid user, so neither an empty key nor a
-- second database can be rejected just because the required parameter is absent.
theorem profile_frames :
    pgwire_checked_pgwire_validate_typed [0,0,0,9,0,3,0,0,0] 0 9 2 9 1 1 = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,12,0,3,0,0,0,97,0,0] 0 12 2 12 1 1 = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,15,0,3,0,0,117,115,101,114,0,0,0] 0 15 2 15 1 1 = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,16,0,3,0,0,117,115,88,114,0,97,0,0] 0 16 2 16 1 1 = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,19,0,3,0,0,117,115,101,114,0,97,0,0,97,0,0] 0 19 2 19 1 2 = -4 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,38,0,3,0,0,117,115,101,114,0,97,0,
      100,97,116,97,98,97,115,101,0,97,0,100,97,116,97,98,97,115,101,0,98,0,0] 0 38 2 38 1 3 = -4 ∧
    pgwire_checked_pgwire_encode_startup_typed [] [97] = [] ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,9,0,0,0,0,0] 0 10 0 10 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [118,0,0,0,16,0,0,0,1,0,0,0,2,97,0,98,0] 0 17 1 17 1 2 = 0 ∧
    pgwire_checked_pgwire_validate_typed [118,0,0,0,14,0,0,0,1,0,0,0,2,97,0] 0 15 1 15 1 2 = -6 ∧
    pgwire_checked_pgwire_validate_typed [71,0,0,0,11,0,0,2,0,0,0,1] 0 12 1 12 1 2 = -8 ∧
    pgwire_checked_pgwire_validate_typed [87,0,0,0,11,1,0,2,0,0,0,1] 0 12 1 12 1 2 = 0 := by decide +kernel

-- Kernel-checked integration witnesses exercise the recursive stream itself.
theorem committed_prefix :
    pgwire_checked_pgwire_validate_into_typed
      [0,0,0,16,0,3,0,0,117,115,101,114,0,97,0,0,88,0,0,0,4,83,0,0,0,4] 0 26 2 26 3 1
      pgwire_checked_pgwire_meta_new_typed = [-11,2,21,88,1,-1,-1,196608] ∧
    pgwire_checked_pgwire_validate_into_typed
      [255,82,0,0,0,8,0,0,0,3,90,0,0,0,5,73,255] 1 15 1 15 2 0
      pgwire_checked_pgwire_meta_new_typed = [0,2,15,90,0,3,73,-1] := by decide +kernel

theorem wire_errors :
    pgwire_checked_pgwire_validate_typed [83,0,0,0,4] 0 5 32 5 1 0 = -1 ∧
    pgwire_checked_pgwire_validate_typed [83,0,0,0,5] 0 5 0 5 1 0 = -2 ∧
    pgwire_checked_pgwire_validate_typed [63,0,0,0,4] 0 5 0 5 1 0 = -3 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,16,0,3,0,0,117,115,101,114,0,97,0,0] 0 16 10 16 1 1 = 0 ∧
    pgwire_checked_pgwire_validate_typed [0,0,0,23,0,3,0,0,117,115,101,114,0,97,0,117,115,101,114,0,98,0,0] 0 23 2 23 1 2 = -4 ∧
    pgwire_checked_pgwire_validate_typed [83,0,0,0,5,0] 0 6 0 6 1 0 = -5 ∧
    pgwire_checked_pgwire_validate_typed [81,0,0,0,6,31,0] 0 7 0 7 1 0 = -6 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,6,65,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,10,0,1,255,255,255,254] 0 11 1 11 1 1 = -8 ∧
    pgwire_checked_pgwire_validate_typed [81,0,0,0,5,0] 0 6 8 6 1 0 = -9 ∧
    pgwire_checked_pgwire_validate_typed [83,0,0,0,4] 0 5 0 5 0 0 = -10 ∧
    pgwire_checked_pgwire_validate_typed [83,0,0,0,4,81] 0 6 0 6 2 0 = -11 := by decide +kernel

-- A successful constructor returns a nonempty vector. Invalid arguments may
-- yield the empty failure sentinel. Every family also has an exact, nonempty
-- output proof below, so a constructor that always fails cannot pass the gate.
private def RoundTrip (mode : Int) (out : List Int) : Prop :=
  out ≠ [] → pgwire_checked_pgwire_validate_typed out 0 (aU8VecLenTyped out) mode 268435456 1 65535 = 0

private theorem published (b : List Int) (mode : Int) :
    RoundTrip mode (pgwire_checked_publish_typed b mode) := by
  unfold pgwire_checked_publish_typed
  split
  · exact fun _ => by assumption
  · exact fun h => False.elim (h rfl)

private theorem empty (mode : Int) : RoundTrip mode (aU8VecMakeTyped 0 0) :=
  fun h => False.elim (h rfl)

private theorem branch (mode : Int) (c : Prop) [Decidable c] (a b : List Int)
    (ha : RoundTrip mode a) (hb : RoundTrip mode b) : RoundTrip mode (if c then a else b) := by
  split <;> assumption

theorem startup_roundtrip (a b : List Int) (pid key : Int) :
    RoundTrip 2 (pgwire_checked_pgwire_encode_startup_typed a b) ∧
    RoundTrip 2 pgwire_checked_pgwire_encode_ssl_request_typed ∧
    RoundTrip 2 (pgwire_checked_pgwire_encode_cancel_request_typed pid key) ∧
    pgwire_checked_pgwire_encode_startup_typed [97] [98] =
      [0,0,0,27,0,3,0,0,117,115,101,114,0,97,0,100,97,116,97,98,97,115,101,0,98,0,0] ∧
    pgwire_checked_pgwire_encode_ssl_request_typed = [0,0,0,8,4,210,22,47] ∧
    pgwire_checked_pgwire_encode_cancel_request_typed 16909060 4294967295 =
      [0,0,0,16,4,210,22,46,1,2,3,4,255,255,255,255] := by
  refine ⟨?_, published _ _, ?_, ?_⟩
  · simp only [pgwire_checked_pgwire_encode_startup_typed, dite_eq_ite]
    exact branch _ _ _ _ (published _ _) (empty _)
  · unfold pgwire_checked_pgwire_encode_cancel_request_typed; split <;> first | apply published | apply empty
  · decide +kernel

theorem frontend_roundtrip (a b v : List Int) (nullVal : Bool) (n : Int) :
    RoundTrip 0 (pgwire_checked_pgwire_encode_query_typed a) ∧
    RoundTrip 0 (pgwire_checked_pgwire_encode_parse_typed a b) ∧
    RoundTrip 0 (pgwire_checked_pgwire_encode_bind_typed a b v nullVal) ∧
    RoundTrip 0 (pgwire_checked_pgwire_encode_execute_typed a n) ∧
    RoundTrip 0 pgwire_checked_pgwire_encode_sync_typed ∧
    RoundTrip 0 pgwire_checked_pgwire_encode_terminate_typed ∧
    pgwire_checked_pgwire_encode_query_typed [97] = [81,0,0,0,6,97,0] ∧
    pgwire_checked_pgwire_encode_parse_typed [97] [98] = [80,0,0,0,10,97,0,98,0,0,0] ∧
    pgwire_checked_pgwire_encode_bind_typed [97] [98] [97,0] false =
      [66,0,0,0,22,97,0,98,0,0,1,0,1,0,1,0,0,0,2,97,0,0,0] ∧
    pgwire_checked_pgwire_encode_execute_typed [97] 2147483647 = [69,0,0,0,10,97,0,127,255,255,255] ∧
    pgwire_checked_pgwire_encode_sync_typed = [83,0,0,0,4] ∧
    pgwire_checked_pgwire_encode_terminate_typed = [88,0,0,0,4] := by
  refine ⟨published _ _, ?_, ?_, ?_, published _ _, published _ _, ?_⟩
  · simp only [pgwire_checked_pgwire_encode_parse_typed, dite_eq_ite]
    exact branch _ _ _ _ (published _ _) (empty _)
  · simp only [pgwire_checked_pgwire_encode_bind_typed, dite_eq_ite]
    exact branch _ _ _ _ (branch _ _ _ _ (empty _) (published _ _)) (empty _)
  · simp only [pgwire_checked_pgwire_encode_execute_typed, dite_eq_ite]
    exact branch _ _ _ _ (published _ _) (empty _)
  · decide +kernel

theorem backend_roundtrip (a : List Int) (nullVal : Bool) (n : Int) :
    RoundTrip 1 pgwire_checked_pgwire_encode_auth_ok_typed ∧
    RoundTrip 1 (pgwire_checked_pgwire_encode_auth_md5_typed n) ∧
    RoundTrip 1 (pgwire_checked_pgwire_encode_row_description_typed a) ∧
    RoundTrip 1 (pgwire_checked_pgwire_encode_data_row_typed a nullVal) ∧
    RoundTrip 1 (pgwire_checked_pgwire_encode_command_complete_typed a) ∧
    RoundTrip 1 (pgwire_checked_pgwire_encode_ready_for_query_typed n) ∧
    RoundTrip 1 (pgwire_checked_pgwire_encode_error_response_typed a) ∧
    pgwire_checked_pgwire_encode_auth_ok_typed = [82,0,0,0,8,0,0,0,0] ∧
    pgwire_checked_pgwire_encode_auth_md5_typed 16909060 = [82,0,0,0,12,0,0,0,5,1,2,3,4] ∧
    pgwire_checked_pgwire_encode_row_description_typed [97] =
      [84,0,0,0,26,0,1,97,0,0,0,0,0,0,0,0,0,0,25,255,255,255,255,255,255,0,0] ∧
    pgwire_checked_pgwire_encode_data_row_typed [97] true = [68,0,0,0,10,0,1,255,255,255,255] ∧
    pgwire_checked_pgwire_encode_command_complete_typed [97] = [67,0,0,0,6,97,0] ∧
    pgwire_checked_pgwire_encode_ready_for_query_typed 73 = [90,0,0,0,5,73] ∧
    pgwire_checked_pgwire_encode_error_response_typed [97] =
      [69,0,0,0,22,83,69,82,82,79,82,0,67,88,88,48,48,48,0,77,97,0,0] := by
  refine ⟨published _ _, ?_, published _ _, published _ _, published _ _, published _ _, ?_, ?_⟩
  · unfold pgwire_checked_pgwire_encode_auth_md5_typed; split <;> first | apply published | apply empty
  · unfold pgwire_checked_pgwire_encode_error_response_typed; split <;> first | apply published | apply empty
  · decide +kernel

-- Exact bytes, not just re-admission: a transaction-state remap also passes validation.
theorem ready_byte (status : Int) (ok : status = 73 ∨ status = 84 ∨ status = 69) :
    (pgwire_checked_pgwire_encode_ready_for_query_typed status = [90,0,0,0,5,status]) ∧
    pgwire_checked_pgwire_encode_ready_for_query_typed 84 = [90,0,0,0,5,84] := by
  rcases ok with rfl | rfl | rfl <;> decide +kernel

theorem bind_empty (nullVal : Bool) :
    (pgwire_checked_pgwire_encode_bind_typed [] [] [] nullVal =
      [66,0,0,0,18,0,0,0,1,0,1,0,1] ++ (if nullVal then [255,255,255,255] else [0,0,0,0]) ++ [0,0]) ∧
    pgwire_checked_pgwire_encode_bind_typed [] [] [97] true =
      [66,0,0,0,18,0,0,0,1,0,1,0,1,255,255,255,255,0,0] := by
  cases nullVal <;> decide +kernel

-- Fetch-all preserves the zero limit for every valid portal, including the unnamed portal.
theorem fetch_all (portal : List Int) (ok : pgwire_checked_text_ok_typed portal = true) :
    (let p := 6 + aU8VecLenTyped portal
     pgwire_checked_pgwire_encode_execute_typed portal 0 = pgwire_checked_publish_typed
       (pgwire_checked_word_typed (pgwire_checked_emit_typed (pgwire_checked_frame_typed 69 (p+4)) 5 portal) p 0) 0) ∧
    pgwire_checked_pgwire_encode_execute_typed [] 0 = [69,0,0,0,9,0,0,0,0,0] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_pgwire_encode_execute_typed, ok, show (0 : Int) ≥ 0 by decide,
    show (0 : Int) ≤ 2147483647 by decide, ↓reduceDIte]

theorem empty_row (nullVal : Bool) :
    (pgwire_checked_pgwire_encode_data_row_typed [] nullVal =
      [68,0,0,0,10,0,1] ++ (if nullVal then [255,255,255,255] else [0,0,0,0])) ∧
    pgwire_checked_pgwire_encode_data_row_typed [] false = [68,0,0,0,10,0,1,0,0,0,0] := by
  cases nullVal <;> decide +kernel

private theorem put_length (d : List Int) (i v : Int) :
    aU8VecLenTyped (pgwire_checked_put_byte_typed d i v) = aU8VecLenTyped d := by
  unfold pgwire_checked_put_byte_typed; split <;> first | apply alien_u8Len_set | rfl

-- The backwards copy establishes each position and leaves higher positions alone.
private theorem copied (b d : List Int) (p n i : Int) (hn : n ≥ 0) (hp : p ≥ 0) (hi : i ≥ 0)
    (src : n ≤ aU8VecLenTyped b) (dst : p+n ≤ aU8VecLenTyped d) :
    aU8VecRefTyped (pgwire_checked_copy_loop_typed d p b n hn) (p+i) =
      if i < n then aU8VecRefTyped b i else aU8VecRefTyped d (p+i) := by
  induction d, n, hn using pgwire_checked_copy_loop_typed.induct p b with
  | case1 d n hn done =>
    rw [pgwire_checked_copy_loop_typed]; simp only [done, show ¬ i < n by omega, ↓reduceDIte, ↓reduceIte]
  | case2 d n hn more j ih =>
    dsimp only [j] at ih
    rw [pgwire_checked_copy_loop_typed, dite_eq_right more, ih (by omega) (by rw [put_length]; omega)]
    by_cases lo : i < n-1
    · simp only [lo, show i < n by omega, ↓reduceIte]
    rw [ite_eq_right lo]
    have hj : n-1 ≥ 0 := by omega
    have hsrc : n-1 < aU8VecLenTyped b := by omega
    have hd : p+(n-1) < aU8VecLenTyped d := by omega
    have hpos : p+(n-1) ≥ 0 := by omega
    obtain ⟨hl, hu⟩ := alien_u8Ref_bounds b (n-1)
    simp only [pgwire_checked_octet_typed, hj, hsrc, pgwire_checked_put_byte_typed, hpos, hd,
      hl, hu, decide_true, Bool.true_and, ↓reduceDIte]
    split
    · have he : i = n-1 := by omega
      subst i; exact alien_u8Ref_set_same _ _ _ hpos hd hl hu
    · exact alien_u8Ref_set_ne _ _ _ _ hpos (by omega) (by omega)

-- For every representable non-NULL row and every payload index, recover the
-- original octet. The concrete frame also rules out vacuous empty output.
theorem data_payload (b : List Int) (i : Int) (lo : i ≥ 0) (hi : i < aU8VecLenTyped b)
    (fits : 11 + aU8VecLenTyped b ≤ 268435456) :
    (pgwire_checked_pgwire_encode_data_row_typed b false ≠ [] →
      aU8VecRefTyped (pgwire_checked_pgwire_encode_data_row_typed b false) (11+i) = aU8VecRefTyped b i) ∧
    pgwire_checked_pgwire_encode_data_row_typed [255,0,42] false = [68,0,0,0,13,0,1,0,0,0,3,255,0,42] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_pgwire_encode_data_row_typed, Bool.false_eq_true, ↓reduceDIte,
    pgwire_checked_publish_typed, pgwire_checked_emit_typed, show aU8VecLenTyped b > 0 by omega]
  split
  · intro _
    rw [copied b _ 11 _ i _ (by decide) lo (by omega) _, ite_eq_left hi]
    simp only [pgwire_checked_frame_typed, show 11 + aU8VecLenTyped b ≥ 5 by omega, fits,
      decide_true, Bool.true_and, ↓reduceDIte, pgwire_checked_word_typed, put_length]
    rw [alien_u8Len_make _ _ (by omega)]; exact Int.le_refl _
  · exact fun h => False.elim (h rfl)

-- The 32-bit cancellation words are unsigned, including the entire high half.
private theorem put_mask (d : List Int) (i v : Int) (hi : i ≥ 0) (hd : i < aU8VecLenTyped d) :
    pgwire_checked_put_byte_typed d i (aFxAndInt v 255) = aU8VecSetTyped d i (aFxAndInt v 255) := by
  have hv : 0 ≤ aFxAndInt v 255 ∧ aFxAndInt v 255 ≤ 255 := alien_fxAndInt_mask_bounds v 255 (by decide)
  simp only [pgwire_checked_put_byte_typed, hi, hd, hv.1, hv.2, decide_true, Bool.true_and, ↓reduceDIte]

private def octets (v : Int) : List Int :=
  [aU8Wrap (aFxAndInt (aFxShrInt v 24) 255), aU8Wrap (aFxAndInt (aFxShrInt v 16) 255),
   aU8Wrap (aFxAndInt (aFxShrInt v 8) 255), aU8Wrap (aFxAndInt v 255)]

theorem salt_word (salt : Int) (lo : salt ≥ 0) (hi : salt ≤ 4294967295) :
    (pgwire_checked_pgwire_encode_auth_md5_typed salt =
      pgwire_checked_publish_typed ([82,0,0,0,12,0,0,0,5] ++ octets salt) 1) ∧
    pgwire_checked_pgwire_encode_auth_md5_typed 2147483648 = [82,0,0,0,12,0,0,0,5,128,0,0,0] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_pgwire_encode_auth_md5_typed, lo, hi, decide_true, Bool.true_and, ↓reduceDIte]
  congr 1
  simp (disch := first | decide | (simp only [alien_u8Len_set, put_length]; decide)) only
    [pgwire_checked_word_typed, put_mask]
  rfl

theorem cancel_words (pid key : Int) (hp : pid ≥ 0) (hP : pid ≤ 4294967295)
    (hk : key ≥ 0) (hK : key ≤ 4294967295) :
    (pgwire_checked_pgwire_encode_cancel_request_typed pid key =
      [0,0,0,16,4,210,22,46] ++ octets pid ++ octets key) ∧
    pgwire_checked_pgwire_encode_cancel_request_typed 2147483648 4294967295 =
      [0,0,0,16,4,210,22,46,128,0,0,0,255,255,255,255] ∧
    pgwire_checked_pgwire_encode_cancel_request_typed 4294967295 0 =
      [0,0,0,16,4,210,22,46,255,255,255,255,0,0,0,0] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_pgwire_encode_cancel_request_typed, hp, hP, hk, hK, decide_true,
    Bool.true_and, ↓reduceDIte]
  have bytes : pgwire_checked_word_typed (pgwire_checked_word_typed
        (pgwire_checked_word_typed (pgwire_checked_word_typed (aU8VecMakeTyped 16 0) 0 16) 4 80877102) 8 pid) 12 key =
      [0,0,0,16,4,210,22,46] ++ octets pid ++ octets key := by
    simp (disch := first | decide | (simp only [alien_u8Len_set, put_length]; decide)) only
      [pgwire_checked_word_typed, put_mask]
    rfl
  rw [bytes]
  let b := [0,0,0,16,4,210,22,46] ++ octets pid ++ octets key
  have ok : pgwire_checked_pgwire_validate_typed b 0 (aU8VecLenTyped b) 2 268435456 1 65535 = 0 := by
    have hm : pgwire_checked_reset_typed pgwire_checked_pgwire_meta_new_typed 8 =
        [-1,0,0,-1,0,-1,-1,-1] := by decide +kernel
    have hk : ¬aI64VecLenTyped pgwire_checked_pgwire_meta_new_typed < 8 := by decide
    have hlen : aU8VecLenTyped b = 16 := rfl
    simp only [pgwire_checked_pgwire_validate_typed, pgwire_checked_pgwire_validate_into_typed,
      hlen, hm, hk, ↓reduceDIte]
    change pgwire_checked_pgwire_meta_rc_typed
      (pgwire_checked_stream_typed b 0 0 16 2 1 65535 [-1,0,0,-1,0,-1,-1,-1] 16) = 0
    have hs : pgwire_checked_step_typed b 0 0 16 2 65535 [-1,0,0,-1,0,-1,-1,-1] =
        [16,1,16,0,0,-1,-1,80877102] := by
      have sz : pgwire_checked_word_at_typed b 0 = 16 := rfl
      have cd : pgwire_checked_word_at_typed b (0+4) = 80877102 := rfl
      simp only [pgwire_checked_step_typed, show pgwire_checked_enabled_typed 2 1 = false by decide,
        show pgwire_checked_enabled_typed 2 pgwire_checked_flag_expect_startup_typed = true by decide,
        Bool.not_false, ↓reduceDIte, sz, cd, pgwire_checked_commit_frame_typed]
      rfl
    have allowance : 65535 - pgwire_checked_slot_typed [-1,0,0,-1,0,-1,-1,-1] 4 = 65535 := by decide
    rw [pgwire_checked_stream_typed]; simp only [allowance, hs]
    change pgwire_checked_pgwire_meta_rc_typed
      (pgwire_checked_stream_typed b 0 16 16 2 1 65535 [16,1,16,0,0,-1,-1,80877102] 15) = 0
    rw [pgwire_checked_stream_typed]; rfl
  unfold pgwire_checked_publish_typed
  rw [dite_eq_left ok]

-- The field budget belongs to the entire stream. Exact fits commit both
-- frames; failures preserve the first frame, including its protocol word.
theorem cumulative_fields :
    pgwire_checked_pgwire_validate_into_typed [86,0,0,0,8,0,0,0,0,86,0,0,0,8,0,0,0,0]
      0 18 1 18 2 1 pgwire_checked_pgwire_meta_new_typed = [-10,1,9,86,1,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [86,0,0,0,8,0,0,0,0,86,0,0,0,8,0,0,0,0]
      0 18 1 18 2 2 pgwire_checked_pgwire_meta_new_typed = [0,2,18,86,2,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [68,0,0,0,10,0,1,0,0,0,0,68,0,0,0,10,0,1,255,255,255,255]
      0 22 1 22 2 1 pgwire_checked_pgwire_meta_new_typed = [-10,1,11,68,1,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [68,0,0,0,10,0,1,0,0,0,0,68,0,0,0,10,0,1,255,255,255,255]
      0 22 1 22 2 2 pgwire_checked_pgwire_meta_new_typed = [0,2,22,68,2,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed
      [0,0,0,16,0,3,0,0,117,115,101,114,0,97,0,0,80,0,0,0,12,0,0,0,1,0,0,0,23]
      0 29 2 29 2 1 pgwire_checked_pgwire_meta_new_typed = [-10,1,16,0,1,-1,-1,196608] ∧
    pgwire_checked_pgwire_validate_into_typed
      [0,0,0,16,0,3,0,0,117,115,101,114,0,97,0,0,80,0,0,0,12,0,0,0,1,0,0,0,23]
      0 29 2 29 2 2 pgwire_checked_pgwire_meta_new_typed = [0,2,29,80,2,-1,-1,196608] ∧
    pgwire_checked_pgwire_validate_into_typed [86,0,0,0,8,0,0,0,0,86,0,0,0,8,0,0,0,0,99,0,0,0,4]
      0 23 1 23 3 2 pgwire_checked_pgwire_meta_new_typed = [0,3,23,99,2,-1,-1,-1] := by decide +kernel

-- Count zero still requires both count octets. Neither column can be skipped.
theorem row_shapes :
    pgwire_checked_pgwire_validate_into_typed
      [84,0,0,0,46,0,2,97,0,0,0,0,0,0,0,0,0,0,25,255,255,255,255,255,255,0,0,
       98,0,0,0,0,0,0,0,0,0,0,23,0,4,255,255,255,255,0,1]
      0 47 1 47 1 2 pgwire_checked_pgwire_meta_new_typed = [0,1,47,84,2,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_typed
      [84,0,0,0,45,0,2,97,0,0,0,0,0,0,0,0,0,0,25,255,255,255,255,255,255,0,0,
       98,0,0,0,0,0,0,0,0,0,0,23,0,4,255,255,255,255,0] 0 46 1 46 1 2 = -8 ∧
    pgwire_checked_pgwire_validate_typed [84,0,0,0,7,0,2,0] 0 8 1 8 1 2 = -8 ∧
    pgwire_checked_pgwire_validate_into_typed [84,0,0,0,6,0,0] 0 7 1 7 1 0
      pgwire_checked_pgwire_meta_new_typed = [0,1,7,84,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [68,0,0,0,6,0,0] 0 7 1 7 1 0
      pgwire_checked_pgwire_meta_new_typed = [0,1,7,68,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_typed [84,0,0,0,4] 0 5 1 5 1 0 = -8 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,4] 0 5 1 5 1 0 = -8 ∧
    pgwire_checked_pgwire_validate_typed [84,0,0,0,5,0] 0 6 1 6 1 0 = -8 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,5,0] 0 6 1 6 1 0 = -8 ∧
    pgwire_checked_pgwire_validate_typed [84,0,0,0,7,0,0,0] 0 8 1 8 1 0 = -5 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,7,0,0,0] 0 8 1 8 1 0 = -5 := by decide +kernel

theorem diagnostic_ends :
    pgwire_checked_pgwire_validate_typed [69,0,0,0,4] 0 5 1 5 1 1 = -8 ∧
    pgwire_checked_pgwire_validate_typed [78,0,0,0,4] 0 5 1 5 1 1 = -8 ∧
    pgwire_checked_pgwire_validate_typed [69,0,0,0,5,77] 0 6 1 6 1 1 = -6 ∧
    pgwire_checked_pgwire_validate_typed [69,0,0,0,6,77,97] 0 7 1 7 1 1 = -6 ∧
    pgwire_checked_pgwire_validate_typed [69,0,0,0,6,77,0] 0 7 1 7 1 1 = -8 ∧
    pgwire_checked_pgwire_validate_typed [69,0,0,0,7,77,97,0] 0 8 1 8 1 1 = -8 ∧
    pgwire_checked_pgwire_validate_typed [69,0,0,0,7,77,0,0] 0 8 1 8 1 1 = 0 ∧
    pgwire_checked_pgwire_validate_typed [82,0,0,0,8,0,0,0,10] 0 9 1 9 1 1 = -8 ∧
    pgwire_checked_pgwire_validate_typed [82,0,0,0,10,0,0,0,10,65,0] 0 11 1 11 1 1 = -8 := by decide +kernel

-- One format broadcasts. Two distinct formats can accompany two arguments.
theorem argument_formats :
    pgwire_checked_pgwire_validate_into_typed
      [66,0,0,0,26,0,0,0,2,0,0,0,1,0,2,0,0,0,0,255,255,255,255,0,1,0,1]
      0 27 0 27 1 2 pgwire_checked_pgwire_meta_new_typed = [0,1,27,66,2,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_typed [66,0,0,0,14,0,0,0,0,0,0,0,1,0,1] 0 15 0 15 1 1 = 0 ∧
    pgwire_checked_pgwire_validate_typed
      [66,0,0,0,22,0,0,0,1,0,1,0,2,0,0,0,0,255,255,255,255,0,0] 0 23 0 23 1 2 = 0 ∧
    pgwire_checked_pgwire_validate_into_typed
      [70,0,0,0,26,0,0,0,1,0,2,0,0,0,1,0,2,0,0,0,0,255,255,255,255,0,1]
      0 27 0 27 1 2 pgwire_checked_pgwire_meta_new_typed = [0,1,27,70,2,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_typed
      [70,0,0,0,24,0,0,0,1,0,1,0,1,0,2,0,0,0,0,255,255,255,255,0,0] 0 25 0 25 1 2 = 0 ∧
    pgwire_checked_pgwire_validate_typed [70,0,0,0,15,0,0,0,1,0,0,0,0,0,1,9] 0 16 0 16 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [70,0,0,0,13,0,0,0,1,0,0,0,0,0] 0 14 0 14 1 0 = -7 := by decide +kernel

-- Bytes in the backing vector beyond the frame cannot supply missing header bytes.
theorem bind_count_span :
    pgwire_checked_pgwire_validate_typed [66,0,0,0,8,0,0,0,0,0,1] 0 9 0 9 1 1 = -7 := by decide +kernel

theorem call_count_span :
    pgwire_checked_pgwire_validate_typed [70,0,0,0,10,0,0,0,1,0,0,0,1] 0 11 0 11 1 1 = -7 := by decide +kernel

theorem row_length_span :
    pgwire_checked_pgwire_validate_typed [68,0,0,0,9,0,1,255,255,255,255] 0 10 1 10 1 1 = -8 := by decide +kernel

-- Both a missing length and a forbidden negative length retain the backend error.
theorem second_value_error :
    pgwire_checked_pgwire_validate_typed [68,0,0,0,10,0,2,0,0,0,0] 0 11 1 1024 16 32 = -8 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,14,0,2,0,0,0,0,255,255,255,254] 0 15 1 1024 16 32 = -8 := by decide +kernel

-- The third frame spends only its own field, not the previously committed prefix.
theorem three_results :
    pgwire_checked_pgwire_validate_into_typed
      [86,0,0,0,8,0,0,0,0,86,0,0,0,8,0,0,0,0,86,0,0,0,8,0,0,0,0]
      0 27 1 27 3 3 (List.replicate 8 42) = [0,3,27,86,3,-1,-1,-1] := by decide +kernel

theorem startup_pair_cap :
    pgwire_checked_pgwire_validate_typed
      [0,0,0,27,0,3,0,0,117,115,101,114,0,97,0,100,97,116,97,98,97,115,101,0,98,0,0]
      0 27 2 27 1 1 = -4 := by decide +kernel

theorem startup_offset :
    pgwire_checked_pgwire_validate_into_typed
      [9,8,7,0,0,0,27,0,3,0,0,117,115,101,114,0,97,0,100,97,116,97,98,97,115,101,0,98,0,0]
      3 27 2 27 1 2 (List.replicate 8 42) = [0,1,27,0,2,-1,-1,196608] := by decide +kernel

theorem object_kinds :
    pgwire_checked_pgwire_validate_typed [68,0,0,0,4,83,0] 0 5 0 5 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [67,0,0,0,4,83,0] 0 5 0 5 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,4] 0 5 0 5 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [67,0,0,0,4] 0 5 0 5 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,6,84,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [67,0,0,0,6,84,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,6,90,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [67,0,0,0,6,90,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,6,81,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [67,0,0,0,6,81,0] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [68,0,0,0,6,80,0] 0 7 0 7 1 0 = 0 ∧
    pgwire_checked_pgwire_validate_typed [67,0,0,0,6,83,0] 0 7 0 7 1 0 = 0 := by decide +kernel

theorem password_attributes :
    pgwire_checked_pgwire_validate_typed [112,0,0,0,6,99,61] 0 7 0 7 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,7,99,61,97] 0 8 0 8 1 0 = 0 ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,8,99,61,97,98] 0 9 0 9 1 0 = 0 ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,7,99,60,97] 0 8 0 8 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,7,99,62,97] 0 8 0 8 1 0 = -7 ∧
    pgwire_checked_pgwire_validate_typed [112,0,0,0,7,99,61,255] 0 8 0 8 1 0 = -7 := by decide +kernel

theorem dispatch_edges :
    pgwire_checked_pgwire_validate_typed [117,0,0,0,4] 0 5 1 5 1 0 = -3 ∧
    pgwire_checked_pgwire_validate_typed [119,0,0,0,4] 0 5 1 5 1 0 = -3 ∧
    pgwire_checked_pgwire_validate_typed [49,0,0,0,4] 0 5 0 5 1 0 = -3 ∧
    pgwire_checked_pgwire_validate_typed [49,0,0,0,4] 0 5 1 5 1 0 = 0 ∧
    pgwire_checked_pgwire_validate_typed [118,0,0,0,4] 0 5 1 5 1 0 = -8 ∧
    pgwire_checked_pgwire_validate_typed [116,0,0,0,4] 0 5 1 5 1 0 = -8 ∧
    pgwire_checked_pgwire_validate_into_typed [118,0,0,0,14,0,0,0,1,0,0,0,1,97,0]
      0 15 1 15 1 1 pgwire_checked_pgwire_meta_new_typed = [0,1,15,118,1,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [116,0,0,0,10,0,1,0,0,0,23]
      0 11 1 11 1 1 pgwire_checked_pgwire_meta_new_typed = [0,1,11,116,1,-1,-1,-1] := by decide +kernel

theorem tag_registers :
    pgwire_checked_pgwire_validate_into_typed [67,0,0,0,7,79,75,0] 0 8 1 8 1 0
      pgwire_checked_pgwire_meta_new_typed = [0,1,8,67,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [99,0,0,0,4] 0 5 1 5 1 0
      pgwire_checked_pgwire_meta_new_typed = [0,1,5,99,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [99,0,0,0,4] 0 5 0 5 1 0
      pgwire_checked_pgwire_meta_new_typed = [0,1,5,99,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed
      [82,0,0,0,8,0,0,0,3,90,0,0,0,5,84,67,0,0,0,7,79,75,0,99,0,0,0,4]
      0 28 1 28 4 0 pgwire_checked_pgwire_meta_new_typed = [0,4,28,99,0,3,84,-1] := by decide +kernel

theorem sequence_zero :
    pgwire_checked_pgwire_validate_into_typed [99,0,0,0,4,0,0,0,0,4] 0 10 1 10 2 0
      pgwire_checked_pgwire_meta_new_typed = [-3,1,5,99,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [99,0,0,0,4,0,0,0,0,4] 0 10 0 10 2 0
      pgwire_checked_pgwire_meta_new_typed = [-11,1,5,99,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [0,0,0,0,4] 0 5 0 5 1 0
      pgwire_checked_pgwire_meta_new_typed = [-3,0,0,-1,0,-1,-1,-1] := by decide +kernel

theorem scratch_reset :
    pgwire_checked_pgwire_validate_into_typed [83,0,0,0,4] 0 5 0 5 1 0 [] = [] ∧
    pgwire_checked_pgwire_validate_into_typed [83,0,0,0,4] 0 5 0 5 1 0 [42] = [-1] ∧
    pgwire_checked_pgwire_validate_into_typed [83,0,0,0,4] 0 5 0 5 1 0 (List.replicate 7 42) =
      [-1,0,0,-1,0,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [83,0,0,0,4] 0 5 0 5 1 0 (List.replicate 8 42) =
      [0,1,5,83,0,-1,-1,-1] ∧
    pgwire_checked_pgwire_validate_into_typed [83,0,0,0,4] 0 5 0 5 1 0 (List.replicate 9 42) =
      [0,1,5,83,0,-1,-1,-1,42] := by decide +kernel

theorem execute_bounds :
    pgwire_checked_pgwire_encode_execute_typed [] 4294967296 = [] ∧
    pgwire_checked_pgwire_encode_execute_typed [] (-4294967296) = [] ∧
    pgwire_checked_pgwire_encode_execute_typed [] 2147483648 = [] ∧
    pgwire_checked_pgwire_encode_execute_typed [0] 0 = [] := by decide +kernel

-- The cap includes the endpoint. The entire raw span starts at index zero,
-- including when the first scalar needs a continuation octet.
theorem portal_text (b : List Int) (h : aU8VecLenTyped b ≥ 0) :
    (pgwire_checked_text_ok_typed b = if aU8VecLenTyped b ≤ 134217700 then
      decide (pgwire_checked_text_loop_typed b 0 (aU8VecLenTyped b) true (aU8VecLenTyped b) h = aU8VecLenTyped b)
      else false) ∧
    pgwire_checked_pgwire_encode_execute_typed [194,160,9,10,13] 0 =
      [69,0,0,0,14,194,160,9,10,13,0,0,0,0,0] := by
  refine ⟨?_, by decide +kernel⟩
  simp only [pgwire_checked_text_ok_typed, show ¬ aU8VecLenTyped b < 0 by omega, ↓reduceDIte]
  split <;> rfl

#print axioms cumulative_fields
#print axioms row_shapes
#print axioms diagnostic_ends
#print axioms argument_formats
#print axioms bind_count_span
#print axioms call_count_span
#print axioms row_length_span
#print axioms second_value_error
#print axioms three_results
#print axioms startup_pair_cap
#print axioms startup_offset
#print axioms object_kinds
#print axioms password_attributes
#print axioms dispatch_edges
#print axioms tag_registers
#print axioms sequence_zero
#print axioms scratch_reset
#print axioms execute_bounds
#print axioms portal_text
#print axioms terminal_budget
#print axioms slice_end
#print axioms startup_budget
#print axioms optional_pair
#print axioms call_budget
#print axioms call_value
#print axioms copy_payload
#print axioms response_count
#print axioms description_budget
#print axioms sasl_budget
#print axioms fetch_all
#print axioms empty_row
#print axioms salt_word
#print axioms profile_frames
#print axioms cancel_words
#print axioms combined_policy
#print axioms startup_policy
#print axioms terminal_step
#print axioms transport_boundaries
#print axioms ascii_text
#print axioms startup_keys
#print axioms startup_pairs
#print axioms field_limits
#print axioms password_shape
#print axioms argument_counts
#print axioms result_format
#print axioms format_codes
#print axioms format_array
#print axioms column_stride
#print axioms notification_size
#print axioms row_sign
#print axioms copy_modes
#print axioms negotiate_version
#print axioms ready_byte
#print axioms bind_empty
#print axioms data_payload
#print axioms bounds
#print axioms reject_early
#print axioms framing
#print axioms startup_lengths
#print axioms signed_lengths
#print axioms exact_end
#print axioms oid_array
#print axioms row_limit
#print axioms scalar_width
#print axioms policies
#print axioms challenges
#print axioms fixed_responses
#print axioms diagnostic_fields
#print axioms committed_prefix
#print axioms wire_errors
#print axioms startup_roundtrip
#print axioms frontend_roundtrip
#print axioms backend_roundtrip

end PgwireCheckedProof
