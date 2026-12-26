-- @alien-proof: proof-of-extracted
/-
  WsCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/ws_checked.aln` (RFC 6455 WebSocket checked frame header,
  close-code allowlist, and XOR payload-masking codec), extracted directly into
  `WsCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import AlienTypedPrelude
import WsCheckedExtracted

namespace WsCheckedProof
open AlienPrelude AlienTypedPrelude WsCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer, Big-Endian & Bytewise XOR Helpers -/

private theorem dite_of {c : Prop} [Decidable c] {A : Sort _} {P : A -> Prop} {t : c -> A} {e : Not c -> A}
    (ht : forall h, P (t h)) (he : forall h, P (e h)) : P (dite c t e) := by
  by_cases h : c
  . simp only [h, dite_true]; exact ht h
  . simp only [h, dite_false]; exact he h

private theorem dpos {c : Prop} [Decidable c] {A : Sort _} {t : c -> A} {e : Not c -> A} (h : c) :
    dite c t e = t h := by simp only [h, dite_true]

private theorem dneg {c : Prop} [Decidable c] {A : Sort _} {t : c -> A} {e : Not c -> A} (h : Not c) :
    dite c t e = e h := by simp only [h, dite_false]

private theorem ite_true_or (a : Prop) [Decidable a] (b : Bool) : ((if a then true else b) = true) <-> (a \/ b =
    true) := by
  by_cases h : a <;> simp only [h, reduceIte, true_or, false_or]

private theorem ite_and (a : Prop) [Decidable a] (b : Bool) : ((if a then b else false) = true) <-> (a /\ b =
    true) := by
  by_cases h : a <;> simp only [h, reduceIte, true_and, false_and, Bool.false_eq_true]

private theorem span_iff (n pos len : Int) :
    codec_emit_check_lit_span_typed n pos len = true <->
      0 <= n /\ 0 <= pos /\ pos <= n /\ 0 <= len /\ len <= n - pos := by
  simp only [codec_emit_check_lit_span_typed, Bool.and_eq_true, decide_eq_true_eq]; omega

private theorem get_eq (xs : List Int) (i : Int) (h0 : 0 <= i) (h1 : i < aU8VecLenTyped xs) :
    ws_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  simp only [ws_checked_get_u8_typed, show (decide (i >= 0) && decide (i < aU8VecLenTyped xs)) = true by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, dite_true]

private theorem get_bounds (xs : List Int) (i : Int) :
    0 <= ws_checked_get_u8_typed xs i /\ ws_checked_get_u8_typed xs i <= 255 := by
  unfold ws_checked_get_u8_typed; split
  . exact alien_u8Ref_bounds xs i
  . omega

private theorem put_eq (xs : List Int) (wp b : Int) (h0 : 0 <= wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) :
    ws_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  simp only [ws_checked_put_u8_typed, Bool.and_eq_true, decide_eq_true_eq, show wp >= 0 by omega, h1,
    show b >= 0 by omega, hb1, and_self, dite_true]

private theorem len_put (xs : List Int) (wp b : Int) :
    aU8VecLenTyped (ws_checked_put_u8_typed xs wp b) = aU8VecLenTyped xs := by
  unfold ws_checked_put_u8_typed; split <;> simp only [alien_u8Len_set]

private theorem get_put_ne (xs : List Int) (i j b : Int) (h : Not (j = i)) :
    ws_checked_get_u8_typed (ws_checked_put_u8_typed xs i b) j = ws_checked_get_u8_typed xs j := by
  unfold ws_checked_put_u8_typed; split
  . unfold ws_checked_get_u8_typed; simp only [alien_u8Len_set]; split
    . rw [alien_u8Ref_set_ne _ _ _ _ (by simp_all) (by simp_all) h]
    . rfl
  . rfl

private theorem get_put_eq (xs : List Int) (i j b : Int) (h : j = i) (h0 : 0 <= i)
    (h1 : i < aU8VecLenTyped xs) (hb0 : 0 <= b) (hb1 : b <= 255) :
    ws_checked_get_u8_typed (ws_checked_put_u8_typed xs i b) j = b := by
  subst h; rw [put_eq xs j b h0 h1 hb0 hb1, get_eq _ j h0 (by rw [alien_u8Len_set]; exact h1)]
  exact alien_u8Ref_set_same xs j b h0 h1 hb0 hb1

private theorem ref_put_ne (xs : List Int) (i j b : Int) (hi : 0 <= i) (hj : 0 <= j) (h : Not (j = i)) :
    aU8VecRefTyped (ws_checked_put_u8_typed xs i b) j = aU8VecRefTyped xs j := by
  unfold ws_checked_put_u8_typed; split
  . exact alien_u8Ref_set_ne _ _ _ _ hi hj h
  . rfl

private theorem u16_bounds (xs : List Int) (pos : Int) :
    0 <= ws_checked_get_u16be_typed xs pos /\ ws_checked_get_u16be_typed xs pos <= 65535 := by
  have := get_bounds xs pos; have := get_bounds xs (pos + 1)
  unfold ws_checked_get_u16be_typed; split <;> omega

private theorem u32_bounds (xs : List Int) (pos : Int) :
    0 <= ws_checked_get_u32be_typed xs pos /\ ws_checked_get_u32be_typed xs pos <= 4294967295 := by
  have := get_bounds xs pos; have := get_bounds xs (pos + 1)
  have := get_bounds xs (pos + 2); have := get_bounds xs (pos + 3)
  unfold ws_checked_get_u32be_typed; split <;> omega

private theorem fxXor_byte_eq {a b : Int} (ha0 : 0 <= a) (ha1 : a <= 255) (hb0 : 0 <= b) (hb1 : b <= 255) :
    aFxXorInt a b = Int.ofNat (a.toNat ^^^ b.toNat) /\ 0 <= aFxXorInt a b /\ aFxXorInt a b <= 255 := by
  have ha : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by simp [aFxModVal]; omega)
  have hb : Int.emod b aFxModVal = b := Int.emod_eq_of_lt hb0 (by simp [aFxModVal]; omega)
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 8 := Nat.xor_lt_two_pow (by omega) (by omega)
  have hc : Int.ofNat (a.toNat ^^^ b.toNat) = ((a.toNat ^^^ b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  have heq : aFxXorInt a b = Int.ofNat (a.toNat ^^^ b.toNat) := by
    unfold aFxXorInt; rw [ha, hb]; unfold aFxWrap aFxHalf aFxModVal; rw [hc]
    have hm : Int.emod ((a.toNat ^^^ b.toNat : Nat) : Int) 2305843009213693952 = ((a.toNat ^^^ b.toNat : Nat) : Int) :=
      Int.emod_eq_of_lt (by omega) (by omega)
    dsimp only; rw [hm]
    simp only [show Not (((a.toNat ^^^ b.toNat : Nat) : Int) >= 1152921504606846976) by omega, reduceIte]
  exact And.intro heq (by rw [heq, hc]; omega)

private theorem fxXor_byte_involution {a b : Int} (ha0 : 0 <= a) (ha1 : a <= 255) (hb0 : 0 <= b) (hb1 : b <= 255) :
    aFxXorInt (aFxXorInt a b) b = a := by
  have h1 := fxXor_byte_eq ha0 ha1 hb0 hb1
  rw [(fxXor_byte_eq h1.2.1 h1.2.2 hb0 hb1).1, h1.1, show (Int.ofNat (a.toNat ^^^ b.toNat)).toNat =
    a.toNat ^^^ b.toNat from rfl, Nat.xor_assoc, Nat.xor_self, Nat.xor_zero, Int.ofNat_eq_natCast]; omega

/-! ## Section 1: RFC 6455 Opcode, RSV, Close-Code & Header Wire-Size Predicates -/

theorem ws_opcode_allowlist_exact (op : Int) :
    (ws_checked_ws_opcode_valid_p_typed op = true <->
      op = 0 \/ op = 1 \/ op = 2 \/ op = 8 \/ op = 9 \/ op = 10) /\
    ((3 <= op /\ op <= 7) \/ (11 <= op /\ op <= 15) \/ op < 0 \/ op > 15 ->
      ws_checked_ws_opcode_valid_p_typed op = false) := by
  simp only [ws_checked_ws_opcode_valid_p_typed, Bool.or_eq_true, Bool.or_eq_false_iff, decide_eq_true_eq,
    decide_eq_false_iff_not]; omega

theorem ws_control_opcode_exact (op : Int) :
    ws_checked_ws_control_opcode_p_typed op = true <-> (op = 8 \/ op = 9 \/ op = 10) := by
  simp only [ws_checked_ws_control_opcode_p_typed, Bool.or_eq_true, decide_eq_true_eq]; omega

theorem ws_rsv_rejection_exact (rsv allowed : Int) :
    (ws_checked_ws_rsv_valid_p_typed rsv 0 = true <-> rsv = 0) /\
    (ws_checked_ws_rsv_valid_p_typed rsv allowed = true <->
      0 <= rsv /\ rsv <= 7 /\ 0 <= allowed /\ allowed <= 7 /\
      ((rsv / 4) % 2 = 0 \/ (allowed / 4) % 2 = 1) /\
      ((rsv / 2) % 2 = 0 \/ (allowed / 2) % 2 = 1) /\
      (rsv % 2 = 0 \/ allowed % 2 = 1)) := by
  simp only [ws_checked_ws_rsv_valid_p_typed, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
    alien_fdiv_pos_eq _ 4 (by omega), alien_fdiv_pos_eq _ 2 (by omega), alien_fmod_pos_eq _ 2 (by omega)]
  omega

theorem ws_close_code_allowlist_complete (code : Int) :
    (ws_checked_ws_close_code_valid_p_typed code = true <->
      (1000 <= code /\ code <= 1003) \/ (1007 <= code /\ code <= 1014) \/ (3000 <= code /\ code <= 4999)) /\
    ((code < 1000 \/ (1004 <= code /\ code <= 1006) \/ (1015 <= code /\ code <= 2999) \/ code >= 5000) ->
      ws_checked_ws_close_code_valid_p_typed code = false) := by
  simp only [ws_checked_ws_close_code_valid_p_typed, Bool.or_eq_true, Bool.and_eq_true, Bool.or_eq_false_iff,
    Bool.and_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not]; omega

theorem ws_hdr_wire_size_exact (plen : Int) (masked : Bool) :
    ((plen < 0 \/ plen > 4294967295) -> ws_checked_ws_hdr_wire_size_typed plen masked = 0) /\
    ((0 <= plen /\ plen < 126) -> ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 6 else 2) /\
    ((126 <= plen /\ plen < 65536) -> ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 8 else 4) /\
    ((65536 <= plen /\ plen <= 4294967295) ->
      ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 14 else 10) := by
  unfold ws_checked_ws_hdr_wire_size_typed
  cases masked <;> simp only [Bool.or_eq_true,
      decide_eq_true_eq] <;> refine And.intro ?_ (And.intro ?_ (And.intro ?_ ?_))
    <;> intro h <;> repeat' (first | split | omega)

/-! ## Section 2: RFC 6455 Frame Header Decode Invariants & Fail-Closed Rejections -/

private def HdrOk (buf : List Int) (pos endv arsv maxp : Int) (reqm rejm : Bool) : WsCheckedWshdrres -> Prop
  | .ws_checked_wshdrres fin rsv op masked plen moff hlen nx err =>
      err = 0 ->
        0 <= pos /\ pos + 2 <= nx /\ nx = pos + hlen /\ nx <= endv /\ endv <= aU8VecLenTyped buf /\
        2 <= hlen /\ hlen <= 14 /\ hlen = ws_checked_ws_hdr_wire_size_typed plen masked /\
        ws_checked_ws_rsv_valid_p_typed rsv arsv = true /\
        ws_checked_ws_opcode_valid_p_typed op = true /\
        (op >= 8 -> fin = true /\ plen <= 125) /\
        (reqm = true -> masked = true) /\ (rejm = true -> masked = false) /\
        0 <= plen /\ plen <= maxp /\ maxp <= 4294967295 /\
        (masked = true -> moff = pos + hlen - 4 /\ moff + 4 <= endv) /\
        (masked = false -> moff = -1)

/-- Error-slot predicate: the error slot equals `k` and the next-offset slot equals `-1` (these two
    slot equalities only; it does not itself assert `k != 0`). -/
private def HdrErr (k : Int) : WsCheckedWshdrres -> Prop
  | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = k

theorem ws_hdr_decode_bounds_and_monotonicity (buf : List Int) (pos endv arsv maxp : Int)
    (reqm rejm : Bool) :
    match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
    | .ws_checked_wshdrres fin rsv op masked plen moff hlen nx err =>
      err = 0 ->
        0 <= pos /\ pos + 2 <= nx /\ nx = pos + hlen /\ nx <= endv /\ endv <= aU8VecLenTyped buf /\
        2 <= hlen /\ hlen <= 14 /\ hlen = ws_checked_ws_hdr_wire_size_typed plen masked /\
        ws_checked_ws_rsv_valid_p_typed rsv arsv = true /\
        ws_checked_ws_opcode_valid_p_typed op = true /\
        (op >= 8 -> fin = true /\ plen <= 125) /\
        (reqm = true -> masked = true) /\ (rejm = true -> masked = false) /\
        0 <= plen /\ plen <= maxp /\ maxp <= 4294967295 /\
        (masked = true -> moff = pos + hlen - 4 /\ moff + 4 <= endv) /\
        (masked = false -> moff = -1) := by
  show HdrOk buf pos endv arsv maxp reqm rejm (ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp)
  have hb0 := get_bounds buf pos; have hb1 := get_bounds buf (pos + 1)
  have hv := u16_bounds buf (pos + 2)
  have hhi := u32_bounds buf (pos + 2); have hlo := u32_bounds buf (pos + 6)
  unfold ws_checked_ws_read_frame_hdr_typed
  generalize ws_checked_get_u8_typed buf pos = b0 at *
  generalize ws_checked_get_u8_typed buf (pos + 1) = b1 at *
  generalize ws_checked_get_u16be_typed buf (pos + 2) = v at *
  generalize ws_checked_get_u32be_typed buf (pos + 2) = hi at *
  generalize ws_checked_get_u32be_typed buf (pos + 6) = lo at *
  dsimp only
  repeat' (apply dite_of <;> intro _)
  all_goals (simp only [HdrOk]; intro he; try omega)
  all_goals (simp only [alien_fmod_pos_eq _ 128 (by decide)] at *; generalize decide (b1 >= 128) = masked at *)
  all_goals (cases masked <;> by_cases h6 : b1 % 128 = 126 <;> by_cases h7 : b1 % 128 = 127 <;> simp_all <;> omega)

/-- Shared prefix facts for the fail-closed rejection theorems below. -/
private theorem hdr_pre (buf : List Int) (pos endv maxp : Int) (h0 : 0 <= pos) (h2 : pos + 2 <= endv)
    (he : endv <= aU8VecLenTyped buf) (hmp : 0 <= maxp /\ maxp <= 4294967295) :
    (decide (maxp < 0) || decide (maxp > 4294967295)) = false /\
    (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false /\
    Not (endv - pos < 2) /\ ws_checked_get_u8_typed buf pos = aU8VecRefTyped buf pos /\
    ws_checked_get_u8_typed buf (pos + 1) = aU8VecRefTyped buf (pos + 1) := by
  simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not, get_eq buf pos h0 (by omega),
    get_eq buf (pos + 1) (by omega) (by omega), and_true]; omega

theorem ws_hdr_rejects_reserved_opcode_and_rsv (buf : List Int) (pos endv arsv maxp : Int) (reqm rejm : Bool)
    (h0 : 0 <= pos) (h2 : pos + 2 <= endv) (he : endv <= aU8VecLenTyped buf)
    (hmp : 0 <= maxp /\ maxp <= 4294967295) :
    (ws_checked_ws_rsv_valid_p_typed ((aU8VecRefTyped buf pos / 16) % 8) arsv = false ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -2) /\
    (ws_checked_ws_rsv_valid_p_typed ((aU8VecRefTyped buf pos / 16) % 8) arsv = true /\
     ws_checked_ws_opcode_valid_p_typed (aU8VecRefTyped buf pos % 16) = false ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -3) := by
  have hp := hdr_pre buf pos endv maxp h0 h2 he hmp
  have hb := alien_u8Ref_bounds buf pos
  refine And.intro (fun hr => ?_) (fun hr => ?_) <;>
  simp only [ws_checked_ws_read_frame_hdr_typed, hp, alien_fdiv_pos_eq _ 16 (by omega),
      alien_fmod_pos_eq _ 8 (by omega),
    alien_fmod_pos_eq _ 16 (by omega), hr, Bool.not_false, Bool.not_true, Bool.false_eq_true, dite_true, dite_false]
    <;> trivial

theorem ws_hdr_rejects_control_violations (buf : List Int) (pos endv maxp : Int) (reqm rejm : Bool)
    (h0 : 0 <= pos) (h2 : pos + 2 <= endv) (he : endv <= aU8VecLenTyped buf)
    (hmp : 0 <= maxp /\ maxp <= 4294967295)
    (hrsv : (aU8VecRefTyped buf pos / 16) % 8 = 0)
    (hop : aU8VecRefTyped buf pos % 16 = 8 \/ aU8VecRefTyped buf pos % 16 = 9 \/ aU8VecRefTyped buf pos % 16 = 10) :
    (aU8VecRefTyped buf pos < 128 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -4) /\
    (aU8VecRefTyped buf pos >= 128 /\ aU8VecRefTyped buf (pos + 1) % 128 > 125 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -5) := by
  have hp := hdr_pre buf pos endv maxp h0 h2 he hmp
  have hb := alien_u8Ref_bounds buf pos
  have hr : ws_checked_ws_rsv_valid_p_typed ((aU8VecRefTyped buf pos / 16) % 8) 0 = true := by rw [hrsv]; decide
  have ho : ws_checked_ws_opcode_valid_p_typed (aU8VecRefTyped buf pos % 16) = true :=
    (ws_opcode_allowlist_exact _).1.2 (by omega)
  refine And.intro (fun hc => ?_) (fun hc => ?_) <;>
  simp only [ws_checked_ws_read_frame_hdr_typed, hp, alien_fdiv_pos_eq _ 16 (by omega),
      alien_fmod_pos_eq _ 8 (by omega),
    alien_fmod_pos_eq _ 16 (by omega), alien_fmod_pos_eq _ 128 (by omega), hr, ho, Bool.not_true, Bool.false_eq_true,
    dite_false, show aU8VecRefTyped buf pos % 16 >= 8 by omega, decide_true, Bool.true_and]
  . simp only [show Not (aU8VecRefTyped buf pos >= 128) by omega, decide_false, Bool.not_false, dite_true]
    trivial
  . simp only [show aU8VecRefTyped buf pos >= 128 by omega, show aU8VecRefTyped buf (pos + 1) % 128 > 125 by omega,
      decide_true, Bool.not_true, Bool.false_eq_true, dite_true, dite_false]; trivial

theorem ws_hdr_rejects_mask_policy (buf : List Int) (pos endv maxp : Int)
    (h0 : 0 <= pos) (h2 : pos + 2 <= endv) (he : endv <= aU8VecLenTyped buf)
    (hmp : 0 <= maxp /\ maxp <= 4294967295)
    (hb0 : aU8VecRefTyped buf pos = 130) :
    (aU8VecRefTyped buf (pos + 1) < 128 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv true false 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -6) /\
    (aU8VecRefTyped buf (pos + 1) >= 128 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -6) := by
  have hp := hdr_pre buf pos endv maxp h0 h2 he hmp
  refine And.intro (fun hc => ?_) (fun hc => ?_) <;>
  simp only [ws_checked_ws_read_frame_hdr_typed, hp, hb0, show Int.fmod (Int.fdiv 130 16) 8 = 0 by decide,
    show Int.fmod (130 : Int) 16 = 2 by decide, show ws_checked_ws_rsv_valid_p_typed 0 0 = true by decide,
    show ws_checked_ws_opcode_valid_p_typed 2 = true by decide, show Not ((2 : Int) >= 8) by decide,
    decide_false, Bool.not_true, Bool.false_and, Bool.false_eq_true, dite_false]
  . simp only [show Not (aU8VecRefTyped buf (pos + 1) >= 128) by omega, decide_false, Bool.not_false,
      Bool.true_and, Bool.true_or, dite_true]; trivial
  . simp only [hc, decide_true, Bool.not_true, Bool.false_and, Bool.true_and, Bool.false_or, dite_true]; trivial

theorem ws_hdr_rejects_nonminimal_16_and_64 (buf : List Int) (pos endv maxp : Int)
    (h0 : 0 <= pos) (he : endv <= aU8VecLenTyped buf) (hmp : 0 <= maxp /\ maxp <= 4294967295)
    (hb0 : aU8VecRefTyped buf pos = 130) :
    (pos + 4 <= endv /\ aU8VecRefTyped buf (pos + 1) = 126 /\ ws_checked_get_u16be_typed buf (pos + 2) < 126 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -7) /\
    (pos + 10 <= endv /\ aU8VecRefTyped buf (pos + 1) = 127 /\
     ws_checked_get_u32be_typed buf (pos + 2) = 0 /\ ws_checked_get_u32be_typed buf (pos + 6) < 65536 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -7) := by
  refine And.intro (fun h => ?_) (fun h =>
      ?_) <;> have hp := hdr_pre buf pos endv maxp h0 (by omega) he hmp
          <;> simp only [ws_checked_ws_read_frame_hdr_typed, hp, hb0, h,
              show Int.fmod (Int.fdiv 130 16) 8 = 0 by decide,
    show Int.fmod (130 : Int) 16 = 2 by decide, show ws_checked_ws_rsv_valid_p_typed 0 0 = true by decide,
    show ws_checked_ws_opcode_valid_p_typed 2 = true by decide, show Not ((2 : Int) >= 8) by decide,
    show Int.fmod (126 : Int) 128 = 126 by decide, show Int.fmod (127 : Int) 128 = 127 by decide,
    show Not ((126 : Int) >= 128) by decide, show Not ((127 : Int) >= 128) by decide,
    show Not ((127 : Int) < 126) by decide, show Not ((127 : Int) = 126) by decide,
    show Not ((0 : Int) >= 2147483648) by decide, decide_true, decide_false, Bool.not_true, Bool.not_false,
    Bool.false_and, Bool.and_false, Bool.true_and, Bool.false_or, Bool.false_eq_true, dite_true, dite_false]
  . simp only [show Not (endv - pos < 2 + 2 + 0) by omega, dite_false]; trivial
  . simp only [show Not (endv - pos < 2 + 8 + 0) by omega, dite_false]; trivial

theorem ws_hdr_rejects_64bit_msb_set (buf : List Int) (pos endv maxp : Int)
    (h0 : 0 <= pos) (h10 : pos + 10 <= endv) (he : endv <= aU8VecLenTyped buf)
    (hmp : 0 <= maxp /\ maxp <= 4294967295)
    (hb0 : aU8VecRefTyped buf pos = 130) (hb1 : aU8VecRefTyped buf (pos + 1) = 127)
    (hmsb : aU8VecRefTyped buf (pos + 2) >= 128) :
    match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
    | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -8 := by
  have hp := hdr_pre buf pos endv maxp h0 (by omega) he hmp
  have hhi : ws_checked_get_u32be_typed buf (pos + 2) >= 2147483648 := by
    have := get_bounds buf (pos + 2 + 1); have := get_bounds buf (pos + 2 + 2); have := get_bounds buf (pos + 2 + 3)
    simp only [ws_checked_get_u32be_typed,
        (span_iff (aU8VecLenTyped buf) (pos + 2) 4).2 (by have := alien_u8Len_nonneg buf; omega),
      get_eq buf (pos + 2) (by omega) (by omega), dite_true]; omega
  simp only [ws_checked_ws_read_frame_hdr_typed, hp, hb0, hb1, hhi, show Int.fmod (Int.fdiv 130 16) 8 = 0 by decide,
    show Int.fmod (130 : Int) 16 = 2 by decide, show ws_checked_ws_rsv_valid_p_typed 0 0 = true by decide,
    show ws_checked_ws_opcode_valid_p_typed 2 = true by decide, show Not ((2 : Int) >= 8) by decide,
    show Int.fmod (127 : Int) 128 = 127 by decide, show Not ((127 : Int) >= 128) by decide,
    show Not ((127 : Int) < 126) by decide, show Not ((127 : Int) = 126) by decide,
    show Not (endv - pos < 2 + 8 + 0) by omega, decide_false, Bool.not_true, Bool.false_and, Bool.and_false,
    Bool.false_or, Bool.false_eq_true, dite_true, dite_false]; trivial

theorem ws_hdr_rejects_oversize_and_trunc (buf : List Int) (pos endv maxp : Int) (reqm rejm : Bool) :
    ((pos < 0 \/ endv < 0 \/ pos > endv \/ endv > aU8VecLenTyped buf \/ endv - pos < 2) /\ 0 <= maxp /\
        maxp <= 4294967295 ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -1) /\
    ((maxp < 0 \/ maxp > 4294967295) ->
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 /\ err = -9) := by
  refine And.intro (fun h => ?_) (fun h => ?_) <;> unfold ws_checked_ws_read_frame_hdr_typed <;>
    refine dite_of (P := HdrErr _) (fun hm => ?_) (fun hm => ?_) <;> simp only [Bool.or_eq_true,
        decide_eq_true_eq] at hm
  . omega
  . refine dite_of (P := HdrErr _) (fun _ => ?_) (fun hp => dite_of (P := HdrErr _) (fun _ => ?_) (fun h2 => ?_))
    . exact And.intro rfl rfl
    . exact And.intro rfl rfl
    . simp only [Bool.or_eq_true, decide_eq_true_eq] at hp; omega
  . exact And.intro rfl rfl
  . omega

private theorem wmk_t (xs : List Int) (wp k0 k1 k2 k3 : Int) : ws_checked_write_mask_key_typed xs wp true k0 k1 k2 k3 =
    ws_checked_put_u8_typed (ws_checked_put_u8_typed (ws_checked_put_u8_typed (ws_checked_put_u8_typed xs wp k0)
      (wp + 1) k1) (wp + 2) k2) (wp + 3) k3 := rfl

private theorem wmk_f (xs : List Int) (wp k0 k1 k2 k3 : Int) :
    ws_checked_write_mask_key_typed xs wp false k0 k1 k2 k3 = xs := rfl

private theorem put16_eq (xs : List Int) (wp v : Int) (h0 : 0 <= v) (h1 : v <= 65535) (hw : 0 <= wp)
    (hl : wp + 2 <= aU8VecLenTyped xs) :
    ws_checked_put_u16be_typed xs wp v = ws_checked_put_u8_typed (ws_checked_put_u8_typed xs wp (v / 256)) (wp + 1)
      (v % 256) := by
  have := alien_u8Len_nonneg xs
  simp only [ws_checked_put_u16be_typed, h0, h1, (span_iff (aU8VecLenTyped xs) wp 2).2 (by omega), dite_true, ge_iff_le,
    alien_fdiv_pos_eq _ 256 (by decide), alien_fmod_pos_eq _ 256 (by decide)]

private theorem put32_eq (xs : List Int) (wp v : Int) (h0 : 0 <= v) (h1 : v <= 4294967295) (hw : 0 <= wp)
    (hl : wp + 4 <= aU8VecLenTyped xs) :
    ws_checked_put_u32be_typed xs wp v = ws_checked_put_u8_typed (ws_checked_put_u8_typed (ws_checked_put_u8_typed
      (ws_checked_put_u8_typed xs wp (v / 16777216)) (wp + 1) (v / 65536 % 256)) (wp + 2) (v / 256 % 256)) (wp + 3)
      (v % 256) := by
  have := alien_u8Len_nonneg xs
  simp only [ws_checked_put_u32be_typed, h0, h1, (span_iff (aU8VecLenTyped xs) wp 4).2 (by omega), dite_true, ge_iff_le,
    alien_fdiv_pos_eq _ 16777216 (by decide), alien_fdiv_pos_eq _ 65536 (by decide),
    alien_fdiv_pos_eq _ 256 (by decide),
    alien_fmod_pos_eq _ 256 (by decide)]

private theorem read_spec (buf : List Int) (wp endv arsv maxp rsv op plen ext len7 hlen : Int) (fin masked : Bool)
    (hwp : 0 <= wp) (hend : endv <= aU8VecLenTyped buf) (hhl : hlen = 2 + ext + (if masked then 4 else 0))
    (hfit : wp + hlen <= endv)
    (hrsv : ws_checked_ws_rsv_valid_p_typed rsv arsv = true) (hop : ws_checked_ws_opcode_valid_p_typed op = true)
    (hctrl : op >= 8 -> fin = true /\ plen <= 125) (hpm : 0 <= plen /\ plen <= maxp /\ maxp <= 4294967295)
    (g0 : decide (ws_checked_get_u8_typed buf wp >= 128) = fin /\
      (ws_checked_get_u8_typed buf wp / 16) % 8 = rsv /\ ws_checked_get_u8_typed buf wp % 16 = op)
    (g1 : decide (ws_checked_get_u8_typed buf (wp + 1) >= 128) = masked /\ ws_checked_get_u8_typed buf (wp + 1) % 128
        = len7)
    (hx : (ext = 0 /\ len7 = plen /\ plen < 126) \/
      (ext = 2 /\ len7 = 126 /\ ws_checked_get_u16be_typed buf (wp + 2) = plen /\ 126 <= plen /\ plen < 65536) \/
      (ext = 8 /\ len7 = 127 /\ ws_checked_get_u32be_typed buf (wp + 2) = 0 /\
        ws_checked_get_u32be_typed buf (wp + 6) = plen /\ 65536 <= plen)) :
    ws_checked_ws_read_frame_hdr_typed buf wp endv masked (!masked) arsv maxp =
      WsCheckedWshdrres.ws_checked_wshdrres fin rsv op masked plen (if masked then wp + hlen - 4 else -1) hlen
        (wp + hlen) 0 := by
  subst hlen
  have hop_v := (ws_opcode_allowlist_exact op).1.1 hop
  have hm : 0 <= (if masked then (4 : Int) else 0) := by cases masked <;> decide
  have c1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have c2 : (((decide (wp < 0) || decide (endv < 0)) || decide (wp > endv)) ||
      decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; rcases hx with h | h | h <;> omega
  have c4 : (decide (op >= 8) && !fin) = false := by
    by_cases h : op >= 8
    . simp only [h, (hctrl h).1, decide_true, Bool.not_true, Bool.and_false]
    . simp only [h, decide_false, Bool.false_and]
  have c5 : (decide (op >= 8) && decide (len7 > 125)) = false := by
    by_cases h : op >= 8 <;> simp only [h, decide_false, Bool.false_and, decide_true, Bool.true_and,
      decide_eq_false_iff_not] <;> rcases hx with h' | h' | h' <;> have := (hctrl h).2 <;> omega
  have c6 : ((masked && !masked) || (!masked && masked)) = false := by cases masked <;> rfl
  unfold ws_checked_ws_read_frame_hdr_typed
  simp only [alien_fdiv_pos_eq _ 16 (by decide), alien_fmod_pos_eq _ 8 (by decide), alien_fmod_pos_eq _ 16 (by decide),
    alien_fmod_pos_eq _ 128 (by decide), g0, g1, c1, c2, c4, c5, c6, hrsv, hop, Bool.not_true, Bool.false_eq_true,
    dite_false, show Not (endv - wp < 2) by rcases hx with h | h | h <;> omega]
  rcases hx with h | h | h <;> (have h1 := h.1; have h2 := h.2.1; subst ext len7) <;> cases masked <;>
    simp only [reduceIte, Bool.false_eq_true, dite_true, dite_false, Int.reduceEq, Int.reduceLT] at hfit |- <;>
    (try simp only [h.2.2.1]) <;> (try simp only [h.2.2.1, h.2.2.2.1]) <;>
    simp (disch := omega) only [decide_true, Bool.true_and, decide_eq_true_eq, Bool.or_eq_true, Int.reduceGT,
      decide_false, Bool.false_or, dpos, dneg, WsCheckedWshdrres.ws_checked_wshdrres.injEq, reduceIte,
      Bool.false_eq_true, true_and, and_true] <;> omega

private theorem write_guard (out : List Int) (wp rsv op plen k0 k1 k2 k3 : Int) (fin masked : Bool)
    (hop : ws_checked_ws_opcode_valid_p_typed op = true) (hr : 0 <= rsv /\ rsv <= 7)
    (hctrl : op >= 8 -> fin = true /\ plen <= 125)
    (hk : masked = true -> 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255)
    (hsz : 2 <= ws_checked_ws_hdr_wire_size_typed plen masked)
    (hsp : wp + ws_checked_ws_hdr_wire_size_typed plen masked <= aU8VecLenTyped out) (hwp : 0 <= wp) :
    (decide (op >= 8) && ((!fin) || decide (plen > 125))) = false /\
    (masked && ((((((((decide (k0 < 0)) || (decide (k0 > 255))) || (decide (k1 < 0))) || (decide (k1 > 255))) ||
      (decide (k2 < 0))) || (decide (k2 > 255))) || (decide (k3 < 0))) || (decide (k3 > 255)))) = false /\
    codec_emit_check_lit_span_typed (aU8VecLenTyped out) wp (ws_checked_ws_hdr_wire_size_typed plen masked) = true := by
  have := alien_u8Len_nonneg out
  refine And.intro ?_ (And.intro ?_ ((span_iff _ _ _).2 (by omega)))
  . cases fin <;> by_cases ho : op >= 8 <;> simp_all <;> omega
  . cases masked <;> simp_all <;> omega

/-- The first header byte holds the FIN bit, the reserved bits and the opcode. -/
private theorem first_byte (fin : Bool) (rsv op : Int) (hr : 0 <= rsv /\ rsv <= 7) (ho : 0 <= op /\ op <= 15) :
    let b0 := (if _h : fin = true then (128 : Int) else 0) + rsv * 16 + op
    (0 <= b0 /\ b0 <= 255) /\ decide (b0 >= 128) = fin /\ (b0 / 16) % 8 = rsv /\ b0 % 16 = op := by
  cases fin <;> simp only [dite_true, dite_false, Bool.false_eq_true, decide_eq_true_eq,
    decide_eq_false_iff_not] <;> omega

theorem ws_hdr_roundtrip (out : List Int) (wp endv rsv op plen k0 k1 k2 k3 arsv maxp : Int)
    (fin masked : Bool)
    (hop : ws_checked_ws_opcode_valid_p_typed op = true)
    (hrsv : ws_checked_ws_rsv_valid_p_typed rsv arsv = true)
    (hctrl : op >= 8 -> fin = true /\ plen <= 125)
    (hplen : 0 <= plen /\ plen <= maxp /\ maxp <= 4294967295)
    (hk : masked = true -> 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255)
    (hwp0 : 0 <= wp) (hfit : wp + ws_checked_ws_hdr_wire_size_typed plen masked <= endv)
    (hend : endv <= aU8VecLenTyped out) :
    let hlen := ws_checked_ws_hdr_wire_size_typed plen masked
    let w := ws_checked_ws_write_frame_hdr_typed out wp fin rsv op masked plen k0 k1 k2 k3
    aU8VecLenTyped w = aU8VecLenTyped out /\
    (forall j, 0 <= j -> (j < wp \/ wp + hlen <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
    ws_checked_ws_read_frame_hdr_typed w wp endv masked (!masked) arsv maxp =
      WsCheckedWshdrres.ws_checked_wshdrres fin rsv op masked plen
        (if masked then wp + hlen - 4 else -1) hlen (wp + hlen) 0 := by
  dsimp only
  have hrb := (ws_rsv_rejection_exact rsv arsv).2.1 hrsv
  have hov := (ws_opcode_allowlist_exact op).1.1 hop
  have hws := ws_hdr_wire_size_exact plen masked
  have hsz2 : 2 <= ws_checked_ws_hdr_wire_size_typed plen masked := by
    cases masked <;> simp only [reduceIte, Bool.false_eq_true] at hws <;> by_cases h1 : plen < 126 <;>
      by_cases h2 : plen < 65536 <;> omega
  have hg := write_guard out wp rsv op plen k0 k1 k2 k3 fin masked hop (by omega) hctrl hk hsz2 (by omega) hwp0
  generalize hw : ws_checked_ws_write_frame_hdr_typed out wp fin rsv op masked plen k0 k1 k2 k3 = w
  unfold ws_checked_ws_write_frame_hdr_typed at hw
  simp only [show Not (ws_checked_ws_hdr_wire_size_typed plen masked = 0) by omega, hop, hg,
    show Not (rsv < 0) by omega, show Not (rsv > 7) by omega, Bool.not_true, Bool.false_eq_true, dite_false] at hw
  have hlo := alien_u8Len_nonneg out
  have hb := first_byte fin rsv op (by omega) (by omega)
  dsimp only at hb
  generalize (if _h : fin = true then (128 : Int) else 0) + rsv * 16 + op = b0 at hw hb
  by_cases h1 : plen < 126 <;> by_cases h2 : plen < 65536 <;> (try omega) <;>
    simp only [h1, h2, dite_true, dite_false] at hw <;> subst hw <;> cases masked <;>
    simp only [reduceIte, Bool.false_eq_true, Bool.true_eq_false, imp_false, forall_const, wmk_t,
        wmk_f] at hk hws hfit |- <;>
    (try simp (disch := first | omega | (simp only [len_put]; omega)) only [put16_eq, put32_eq]) <;>
    (try simp only [dite_true, dite_false, Bool.false_eq_true, len_put, true_and]) <;>
    first
    | rw [(hws.2.1 (And.intro hplen.1 h1))] at hfit |-
    | rw [(hws.2.2.1 (And.intro (by omega) h2))] at hfit |-
    | rw [(hws.2.2.2 (And.intro (by omega) (by omega)))] at hfit |-
  all_goals
  refine And.intro (fun j hj ho => by simp (disch := omega) only [ref_put_ne]) ?_
  refine read_spec _ _ _ _ _ _ _ plen (if plen < 126 then 0 else if plen < 65536 then 2 else 8)
    (if plen < 126 then plen else if plen < 65536 then 126 else 127) _ _ _ hwp0 (by simp only [len_put]; omega)
    ?_ hfit hrsv hop hctrl hplen ?_ ?_ ?_ <;>
  simp (disch := first | omega | (simp only [len_put]; omega)) only [get_put_ne, get_put_eq, ws_checked_get_u16be_typed,
    ws_checked_get_u32be_typed, len_put, codec_emit_check_lit_span_typed, decide_eq_true, decide_eq_false, h1, h2,
    reduceIte, dite_true, Bool.and_self, true_and, and_true, true_or, Bool.false_eq_true, Bool.true_and,
    hb.2.1, hb.2.2.1, hb.2.2.2] <;> omega

/-! ## Section 3b: Result-Returning Checked Frame Header Emitter -/

theorem ws_emit_frame_hdr_checked_sound (fin masked : Bool) (rsv op plen k0 k1 k2 k3 arsv maxp : Int) :
    ((ws_checked_ws_opcode_valid_p_typed op = true /\
      0 <= rsv /\ rsv <= 7 /\ ws_checked_ws_rsv_valid_p_typed rsv arsv = true /\
      0 <= plen /\ plen <= maxp /\ maxp <= 4294967295 /\
      (op >= 8 -> fin = true /\ plen <= 125) /\
      (masked = true -> 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <=
          255)) ->
      exists out,
        ws_checked_ws_emit_frame_hdr_checked_typed fin rsv op masked plen k0 k1 k2 k3 = ResultResult.result_ok out /\
        aU8VecLenTyped out = ws_checked_ws_hdr_wire_size_typed plen masked /\
        ws_checked_ws_read_frame_hdr_typed out 0 (aU8VecLenTyped out) masked (!masked) arsv maxp =
          WsCheckedWshdrres.ws_checked_wshdrres fin rsv op masked plen
            (if masked then ws_checked_ws_hdr_wire_size_typed plen masked - 4 else -1)
            (ws_checked_ws_hdr_wire_size_typed plen masked)
            (ws_checked_ws_hdr_wire_size_typed plen masked) 0) /\
    ((ws_checked_ws_opcode_valid_p_typed op = false \/ rsv < 0 \/ rsv > 7 \/ plen < 0 \/ plen > 4294967295 \/
      (op >= 8 /\ (fin = false \/ plen > 125))) ->
      exists msg, ws_checked_ws_emit_frame_hdr_checked_typed fin rsv op masked plen k0 k1 k2 k3 =
        ResultResult.result_err msg) := by
  have hws := ws_hdr_wire_size_exact plen masked
  refine And.intro (fun h => ?_) (fun hbad => ?_)
  . have hop := h.1; have hr0 := h.2.1; have hr7 := h.2.2.1; have hrsv := h.2.2.2.1; have hp0 := h.2.2.2.2.1
    have hpm := h.2.2.2.2.2.1; have hmp := h.2.2.2.2.2.2.1; have hctrl := h.2.2.2.2.2.2.2.1
    have hmask := h.2.2.2.2.2.2.2.2
    have hsz : 2 <= ws_checked_ws_hdr_wire_size_typed plen masked /\
        ws_checked_ws_hdr_wire_size_typed plen masked <= 14 := by
      cases masked <;> simp only [reduceIte, Bool.false_eq_true] at hws <;> by_cases h1 : plen < 126 <;>
        by_cases h2 : plen < 65536 <;> omega
    have hlz := alien_u8Len_make (ws_checked_ws_hdr_wire_size_typed plen masked) 0 (by omega)
    have hrt := ws_hdr_roundtrip (aU8VecMakeTyped (ws_checked_ws_hdr_wire_size_typed plen masked) 0) 0
      (ws_checked_ws_hdr_wire_size_typed plen masked) rsv op plen k0 k1 k2 k3 arsv maxp fin masked hop hrsv hctrl
      (And.intro hp0 (And.intro hpm hmp)) hmask (by omega) (by omega) (by rw [hlz]; omega)
    have hg := write_guard (aU8VecMakeTyped (ws_checked_ws_hdr_wire_size_typed plen masked) 0) 0 rsv op plen k0 k1 k2 k3
      fin masked hop (And.intro hr0 hr7) hctrl hmask hsz.1 (by omega) (by omega)
    refine Exists.intro _ (And.intro ?_ (And.intro (hrt.1.trans hlz)
        (by rw [hrt.1, hlz]; simpa only [Int.zero_add] using hrt.2.2)))
    simp only [ws_checked_ws_emit_frame_hdr_checked_typed,
        show Not (ws_checked_ws_hdr_wire_size_typed plen masked < 2) by
      omega, show Not (ws_checked_ws_hdr_wire_size_typed plen masked > 14) by omega, hop, Bool.not_true,
      show Not (rsv < 0) by omega, show Not (rsv > 7) by omega, hg.1, hg.2.1, Bool.false_eq_true, dite_false]
  . unfold ws_checked_ws_emit_frame_hdr_checked_typed
    refine dite_of (P := fun r => exists msg, r = ResultResult.result_err msg) (fun _ => Exists.intro _ rfl)
      (fun h => absurd ?_ h)
    simp only [dite_eq_ite, ite_true_or, Bool.not_eq_true', Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
    rcases hbad with h | h | h | h | h | h
    . exact Or.inr (Or.inr (Or.inl h))
    . exact Or.inr (Or.inr (Or.inr (Or.inl h)))
    . exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inl h))))
    . exact Or.inl (by rw [hws.1 (Or.inl h)]; decide)
    . exact Or.inl (by rw [hws.1 (Or.inr h)]; decide)
    . exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl (And.intro h.1 (h.2.imp (fun hf => by simp [hf]) id)))))))

/-! ## Section 4: RFC 3629 UTF-8 Validator, Close Payload & Complete Frame Validator -/

/-- Independent textbook RFC 3629 Section 4 continuation byte (`0x80..0xBF`). -/
def rfc3629Tail (b : Int) : Prop := 128 <= b /\ b <= 191

/-- Independent textbook RFC 3629 Section 4 UTF-8 grammar (zero reference to extracted Alien code). -/
inductive Rfc3629Valid : List Int -> Prop where
  | nil : Rfc3629Valid []
  | one {b0 : Int} {rest : List Int} :
      0 <= b0 -> b0 <= 127 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: rest)
  | two {b0 b1 : Int} {rest : List Int} :
      194 <= b0 -> b0 <= 223 -> rfc3629Tail b1 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: rest)
  | three_e0 {b1 b2 : Int} {rest : List Int} :
      160 <= b1 -> b1 <= 191 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (224 :: b1 :: b2 :: rest)
  | three_mid {b0 b1 b2 : Int} {rest : List Int} :
      ((225 <= b0 /\ b0 <= 236) \/ (238 <= b0 /\ b0 <= 239)) ->
      rfc3629Tail b1 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: b2 :: rest)
  | three_ed {b1 b2 : Int} {rest : List Int} :
      128 <= b1 -> b1 <= 159 -> rfc3629Tail b2 ->
      Rfc3629Valid rest -> Rfc3629Valid (237 :: b1 :: b2 :: rest)
  | four_f0 {b1 b2 b3 : Int} {rest : List Int} :
      144 <= b1 -> b1 <= 191 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (240 :: b1 :: b2 :: b3 :: rest)
  | four_mid {b0 b1 b2 b3 : Int} {rest : List Int} :
      241 <= b0 -> b0 <= 243 ->
      rfc3629Tail b1 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (b0 :: b1 :: b2 :: b3 :: rest)
  | four_f4 {b1 b2 b3 : Int} {rest : List Int} :
      128 <= b1 -> b1 <= 143 -> rfc3629Tail b2 -> rfc3629Tail b3 ->
      Rfc3629Valid rest -> Rfc3629Valid (244 :: b1 :: b2 :: b3 :: rest)

/-- Pure unmasked RFC 6455 payload byte at `(buf, pos)` with masking phase `idx mod 4`. -/
def wsUnmaskedByte (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) : Int :=
  let raw := if 0 <= pos /\ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0
  if masked then
    let ph := idx.fmod 4
    let kb := if ph = 0 then k0 else if ph = 1 then k1 else if ph = 2 then k2 else k3
    aFxXorInt raw kb
  else raw

/-- Pure unmasked RFC 6455 payload slice of length `n` starting at `(pos, idx)`. -/
def wsUnmaskedSlice (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) : Nat -> List Int
  | 0 => []
  | n + 1 => wsUnmaskedByte buf pos idx masked k0 k1 k2 k3 ::
             wsUnmaskedSlice buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 n

private theorem payload_eq (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) :
    ws_checked_ws_payload_byte_typed buf pos idx masked k0 k1 k2 k3 =
      wsUnmaskedByte buf pos idx masked k0 k1 k2 k3 := by
  have hraw : ws_checked_get_u8_typed buf pos =
      (if 0 <= pos /\ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0) := by
    unfold ws_checked_get_u8_typed aU8VecLenTyped aU8VecRefTyped
    by_cases h : 0 <= pos /\ pos < (buf.length : Int)
    . simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast, ge_iff_le, h.1, h.2, and_self, dite_true,
        show Not (pos < 0) by omega, reduceIte, List.getD_eq_getElem?_getD]
    . simp only [show (decide (pos >= 0) && decide (pos < Int.ofNat buf.length)) = false by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not, Int.ofNat_eq_natCast]; omega,
        Bool.false_eq_true, dite_false, h, reduceIte]
  unfold ws_checked_ws_payload_byte_typed wsUnmaskedByte ws_checked_ws_mask_key_byte_typed
  simp only [hraw, dite_eq_ite]

private theorem slice_drop (buf : List Int) (masked : Bool) (k0 k1 k2 k3 : Int) (s : Nat) :
    forall (n : Nat) (pos idx : Int), s <= n ->
      (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n).drop s =
        wsUnmaskedSlice buf (pos + s) (idx + s) masked k0 k1 k2 k3 (n - s) := by
  induction s with
  | zero => intro n pos idx _; simp only [List.drop_zero, Int.natCast_zero, Int.add_zero, Nat.sub_zero]
  | succ s ih =>
    intro n pos idx h; cases n with
    | zero => omega
    | succ m =>
      simp only [wsUnmaskedSlice, List.drop_succ_cons, ih m (pos + 1) (idx + 1) (by omega), Nat.add_sub_add_right]
      congr 1 <;> omega

private def StepOk (l : List Int) (n : Nat) (s : Int) : Prop :=
  (s > 0 -> (s = 1 \/ s = 2 \/ s = 3 \/ s = 4) /\ s <= (n : Int) /\ (Rfc3629Valid l <-> Rfc3629Valid (l.drop
      s.toNat))) /\
  (s <= 0 -> Not (Rfc3629Valid l))

private theorem loop_unfold (buf : List Int) (pos endv idx : Int) (m : Bool) (k0 k1 k2 k3 rem : Int) (h : rem >= 0)
    (hne : Not (pos = endv)) (hr : rem > 0) (h0 : 0 <= pos) (h1 : pos <= endv) (h2 : pos < aU8VecLenTyped buf) :
    ws_checked_ws_utf8_valid_loop_typed buf pos endv idx m k0 k1 k2 k3 rem h =
      if hs : ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3 <= 0 then false else
      ws_checked_ws_utf8_valid_loop_typed buf (pos + ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3)
        endv (idx + ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3) m k0 k1 k2 k3 (rem -
            1) (by omega) := by
  rw [ws_checked_ws_utf8_valid_loop_typed]
  simp only [hne, show Not (rem <= 0) by omega, show ((decide (pos < 0) || decide (pos > endv)) ||
    decide (pos >= aU8VecLenTyped buf)) = false by simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
    Bool.false_eq_true, dite_false]

/-- Universal equivalence between the extracted Alien UTF-8 validator (unmasked or masked at any
    phase `0..3`, including `U+0000`) and the independent textbook RFC 3629 Section 4 grammar `Rfc3629Valid`. -/
theorem ws_utf8_valid_iff_rfc3629 :
    (forall (buf : List Int) (pos endv idx rem : Int) (masked : Bool) (k0 k1 k2 k3 : Int) (hrem : rem >= 0),
      0 <= pos -> pos <= endv -> endv <= aU8VecLenTyped buf -> endv - pos <= rem ->
      (ws_checked_ws_utf8_valid_loop_typed buf pos endv idx masked k0 k1 k2 k3 rem hrem = true <->
        Rfc3629Valid (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 (endv - pos).toNat))) /\
    (forall (buf : List Int) (pos n : Int),
      ws_checked_ws_utf8_valid_p_typed buf pos n = true <->
        0 <= pos /\ 0 <= n /\ pos + n <= aU8VecLenTyped buf /\
        Rfc3629Valid (wsUnmaskedSlice buf pos 0 false 0 0 0 0 n.toNat)) := by
  have utf8_step_spec : forall (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) (n : Nat),
      0 < n -> StepOk (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n) n
        (ws_checked_ws_utf8_step_typed buf pos (pos + (n : Int)) idx masked k0 k1 k2 k3) := by
    intro buf pos idx masked k0 k1 k2 k3 n hn
    unfold ws_checked_ws_utf8_step_typed
    simp only [payload_eq, ws_checked_ws_utf8_cont_p_typed]
    rcases n with _ | _ | _ | _ | j
    . omega
    all_goals (simp only [wsUnmaskedSlice]; push_cast; try simp only [Int.add_assoc, Int.reduceAdd])
    all_goals generalize wsUnmaskedByte buf pos idx masked k0 k1 k2 k3 = b0
    all_goals try generalize wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1
    all_goals try generalize wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2
    all_goals try generalize wsUnmaskedByte buf (pos + 3) (idx + 3) masked k0 k1 k2 k3 = b3
    all_goals (try generalize wsUnmaskedSlice buf (pos + 4) (idx + 4) masked k0 k1 k2 k3 j = r)
    all_goals simp only [Int.add_le_add_iff_left, Int.reduceLE, dite_true, dite_false, Bool.false_eq_true]
    all_goals try simp only [show (2 : Int) <= j + 4 by omega, show (3 : Int) <= j + 4 by omega,
      show (4 : Int) <= j + 4 by omega, dite_true]
    all_goals repeat' (apply dite_of <;> intro _)
    all_goals simp only [StepOk, dite_eq_ite, ite_and, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
        Bool.not_eq_true',
      decide_eq_false_iff_not, rfc3629Tail, Int.reduceLT, Int.reduceLE, gt_iff_lt, Int.reduceToNat, List.drop_succ_cons,
      List.drop_zero, false_implies, true_implies, and_true, Int.reduceEq, false_or, or_false, true_or, or_true] at *
    all_goals (subst_vars; first
    | (refine And.intro trivial (fun hv => ?_); cases hv <;> (try simp only [rfc3629Tail,
        not_true_eq_false] at *) <;> omega)
    | (refine And.intro trivial (And.intro ?_ (Iff.intro (fun hv => ?_) (fun hv => ?_))); omega
       (cases hv <;> (try simp only [rfc3629Tail, not_true_eq_false] at *) <;> first | assumption | omega)
       first
        | (refine Rfc3629Valid.one ?_ ?_ hv <;> omega)
        | (refine Rfc3629Valid.two ?_ ?_ (And.intro ?_ ?_) hv <;> omega)
        | (refine Rfc3629Valid.three_e0 ?_ ?_ (And.intro ?_ ?_) hv <;> omega)
        | (refine Rfc3629Valid.three_mid ?_ (And.intro ?_ ?_) (And.intro ?_ ?_) hv <;> omega)
        | (refine Rfc3629Valid.three_ed ?_ ?_ (And.intro ?_ ?_) hv <;> omega)
        | (refine Rfc3629Valid.four_f0 ?_ ?_ (And.intro ?_ ?_) (And.intro ?_ ?_) hv <;> omega)
        | (refine Rfc3629Valid.four_mid ?_ ?_ (And.intro ?_ ?_) (And.intro ?_ ?_) (And.intro ?_ ?_) hv <;> omega)
        | (refine Rfc3629Valid.four_f4 ?_ ?_ (And.intro ?_ ?_) (And.intro ?_ ?_) hv <;> omega)))
  have hmain : forall (m : Nat) (buf : List Int) (pos idx rem : Int) (masked : Bool) (k0 k1 k2 k3 : Int)
      (hrem : rem >= 0), 0 <= pos -> pos + (m : Int) <= aU8VecLenTyped buf -> (m : Int) <= rem ->
      (ws_checked_ws_utf8_valid_loop_typed buf pos (pos + (m : Int)) idx masked k0 k1 k2 k3 rem hrem = true <->
        Rfc3629Valid (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 m)) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro buf pos idx rem masked k0 k1 k2 k3 hrem hpos hfit hmr
      rcases Nat.eq_zero_or_pos m with rfl | hm
      . rw [ws_checked_ws_utf8_valid_loop_typed]
        simp only [Int.natCast_zero, Int.add_zero, dite_true, wsUnmaskedSlice, true_iff]; exact Rfc3629Valid.nil
      . have hs := utf8_step_spec buf pos idx masked k0 k1 k2 k3 m hm
        unfold StepOk at hs
        rw [loop_unfold buf pos _ idx masked k0 k1 k2 k3 rem hrem (by omega) (by omega) hpos (by omega) (by omega)]
        split
        . exact Iff.intro (fun hf => Bool.noConfusion hf) (fun hv => (hs.2 (by omega) hv).elim)
        . have hs1 := hs.1 (by omega)
          generalize ws_checked_ws_utf8_step_typed buf pos (pos + m) idx masked k0 k1 k2 k3 = s at *
          rw [hs1.2.2, slice_drop _ _ _ _ _ _ _ _ _ _ (by omega), Int.toNat_of_nonneg (by omega)]
          have hih := ih (m - s.toNat) (by omega) buf (pos + s) (idx + s) (rem - 1) masked k0 k1 k2 k3 (by omega)
            (by omega) (by omega) (by omega)
          rwa [show pos + s + ((m - s.toNat : Nat) : Int) = pos + m by omega] at hih
  refine And.intro (fun buf pos endv idx rem masked k0 k1 k2 k3 hrem hpos hpe hfit hmr => ?_) (fun buf pos n => ?_)
  . have h := hmain (endv - pos).toNat buf pos idx rem masked k0 k1 k2 k3 hrem hpos (by omega) (by omega)
    rwa [show pos + ((endv - pos).toNat : Int) = endv by omega] at h
  . unfold ws_checked_ws_utf8_valid_p_typed
    by_cases hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos n = true
    . have hs := (span_iff _ _ _).1 hsp
      have h := hmain n.toNat buf pos 0 n false 0 0 0 0 (by omega) hs.2.1 (by omega) (by omega)
      rw [show pos + (n.toNat : Int) = pos + n by omega] at h
      simp only [hsp, Bool.not_true, Bool.false_eq_true, dite_false, h]
      exact Iff.intro (fun hv => And.intro hs.2.1 (And.intro hs.2.2.2.1 (And.intro (by omega) hv))) (fun h => h.2.2.2)
    . simp only [hsp, Bool.not_false, dite_true, Bool.false_eq_true, false_iff]
      exact fun h => hsp ((span_iff _ _ _).2 (by have := alien_u8Len_nonneg buf; omega))

theorem ws_utf8_rfc3629_sound :
    ws_checked_ws_utf8_valid_p_typed [65, 66, 67] 0 3 = true /\
    ws_checked_ws_utf8_valid_p_typed [195, 169] 0 2 = true /\
    ws_checked_ws_utf8_valid_p_typed [226, 130, 172] 0 3 = true /\
    ws_checked_ws_utf8_valid_p_typed [240, 159, 152, 128] 0 4 = true /\
    ws_checked_ws_utf8_valid_p_typed [255] 0 1 = false /\
    ws_checked_ws_utf8_valid_p_typed [192, 175] 0 2 = false /\
    ws_checked_ws_utf8_valid_p_typed [224, 128, 175] 0 3 = false /\
    ws_checked_ws_utf8_valid_p_typed [240, 128, 128, 175] 0 4 = false /\
    ws_checked_ws_utf8_valid_p_typed [237, 160, 128] 0 3 = false /\
    ws_checked_ws_utf8_valid_p_typed [244, 144, 128, 128] 0 4 = false /\
    ws_checked_ws_utf8_valid_p_typed [194] 0 1 = false /\
    ws_checked_ws_utf8_valid_p_typed [226, 130] 0 2 = false /\
    ws_checked_ws_utf8_valid_p_typed [240, 159, 152] 0 3 = false /\
    ws_checked_ws_validate_close_payload_typed [3, 232, 255] 0 3 =
      WsCheckedWscloseres.ws_checked_wscloseres 1000 (-1) 0 1007 /\
    ws_checked_ws_validate_frame_typed [136, 3, 3, 232, 255] 0 5 false true 0 125 =
      WsCheckedWshdrres.ws_checked_wshdrres true 0 8 false 3 (-1) 2 (-1) 1007 /\
    ws_checked_ws_validate_frame_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] 0 9 true false 0 125 =
      WsCheckedWshdrres.ws_checked_wshdrres true 0 8 true 3 2 6 (-1) 1007 := by
  decide +kernel

private def CloseOk (buf : List Int) (pos plen : Int) : WsCheckedWscloseres -> Prop
  | .ws_checked_wscloseres code rpos rlen err =>
    err = 0 ->
      0 <= pos /\ 0 <= plen /\ plen <= 125 /\ Not (plen = 1) /\ pos + plen <= aU8VecLenTyped buf /\
      (plen = 0 -> code = 1005 /\ rpos = pos /\ rlen = 0) /\
      (plen >= 2 ->
        code = ws_checked_get_u8_typed buf pos * 256 + ws_checked_get_u8_typed buf (pos + 1) /\
        ws_checked_ws_close_code_valid_p_typed code = true /\
        Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat) /\
        rpos = pos + 2 /\ rlen = plen - 2)

private def CloseErr (k : Int) : WsCheckedWscloseres -> Prop
  | .ws_checked_wscloseres _ _ _ err => err = k

private theorem close_utf8 (buf : List Int) (pos plen : Int) (h0 : 0 <= pos) (h2 : 2 <= plen)
    (hfit : pos + plen <= aU8VecLenTyped buf) :
    (ws_checked_ws_utf8_valid_loop_typed buf (pos + 2) (pos + plen) 2 false 0 0 0 0 (plen - 2) (by omega) = true <->
      Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat)) := by
  have h := ws_utf8_valid_iff_rfc3629.1 buf (pos + 2) (pos + plen) 2 (plen - 2) false 0 0 0 0 (by omega)
    (by omega) (by omega) hfit (by omega)
  rwa [show pos + plen - (pos + 2) = plen - 2 by omega] at h

theorem ws_close_payload_sound (buf : List Int) (pos plen : Int) :
    ((0 <= pos /\ pos <= aU8VecLenTyped buf /\ plen = 0) ->
      ws_checked_ws_validate_close_payload_typed buf pos plen =
        WsCheckedWscloseres.ws_checked_wscloseres 1005 pos 0 0) /\
    ((plen = 1 \/ plen < 0 \/ plen > 125) ->
      match ws_checked_ws_validate_close_payload_typed buf pos plen with
      | .ws_checked_wscloseres _ _ _ err => err = 1002) /\
    ((0 <= pos /\ 2 <= plen /\ plen <= 125 /\ pos + plen <= aU8VecLenTyped buf /\
      ws_checked_ws_close_code_valid_p_typed (ws_checked_get_u16be_typed buf pos) = true) ->
      Not (Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat)) ->
      ws_checked_ws_validate_close_payload_typed buf pos plen =
        WsCheckedWscloseres.ws_checked_wscloseres (ws_checked_get_u16be_typed buf pos) (-1) 0 1007) /\
    (match ws_checked_ws_validate_close_payload_typed buf pos plen with
     | .ws_checked_wscloseres code rpos rlen err =>
       err = 0 ->
         0 <= pos /\ 0 <= plen /\ plen <= 125 /\ Not (plen = 1) /\ pos + plen <= aU8VecLenTyped buf /\
         (plen = 0 -> code = 1005 /\ rpos = pos /\ rlen = 0) /\
         (plen >= 2 ->
           code = ws_checked_get_u8_typed buf pos * 256 + ws_checked_get_u8_typed buf (pos + 1) /\
           ws_checked_ws_close_code_valid_p_typed code = true /\
           Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat) /\
           rpos = pos + 2 /\ rlen = plen - 2)) := by
  have hl := alien_u8Len_nonneg buf
  refine And.intro (fun h => ?_) (And.intro (fun hbad => ?_) (And.intro (fun h hbadu => ?_) ?_))
  . simp only [ws_checked_ws_validate_close_payload_typed, h.2.2, (span_iff (aU8VecLenTyped buf) pos 0).2 (by omega),
      Int.reduceLT,
      Int.reduceGT, Bool.not_true, Bool.false_eq_true, dite_false, dite_true]
  . show CloseErr 1002 (ws_checked_ws_validate_close_payload_typed buf pos plen)
    unfold ws_checked_ws_validate_close_payload_typed
    refine dite_of (fun _ => rfl) (fun hc => dite_of (fun h0 => ?_) (fun _ => dite_of (fun _ => rfl) (fun h1 => ?_)))
      <;> simp only [dite_eq_ite, ite_true_or, Bool.not_eq_true'] at hc <;> omega
  . have hu := (not_congr (close_utf8 buf pos plen h.1 h.2.1 h.2.2.2.1)).2 hbadu
    simp only [ws_checked_ws_validate_close_payload_typed, show Not (plen < 0) by omega, show Not (plen > 125) by omega,
      (span_iff (aU8VecLenTyped buf) pos plen).2 (by omega), Bool.not_true, Bool.false_eq_true, show Not (plen =
          0) by omega,
      show Not (plen = 1) by omega, h.2.2.2.2, Bool.eq_false_iff.2 hu, Bool.not_false, dite_true, dite_false]
  . show CloseOk buf pos plen (ws_checked_ws_validate_close_payload_typed buf pos plen)
    unfold ws_checked_ws_validate_close_payload_typed
    refine dite_of (fun _ => by simp only [CloseOk]; omega) (fun hc => ?_)
    simp only [dite_eq_ite, ite_true_or, Bool.not_eq_true', not_or] at hc
    have hs := (span_iff _ _ _).1 (Bool.not_eq_false _ |>.mp hc.2.2)
    refine dite_of (fun h0 => ?_) (fun hn0 => dite_of (fun _ => by simp only [CloseOk]; omega) (fun h1 => ?_))
    . simp only [CloseOk]; intro; refine And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_ (And.intro ?_
        (And.intro (fun _ => by trivial) (fun _ => ?_)))))) <;> omega
    have hz : forall c r l, CloseOk buf pos plen (WsCheckedWscloseres.ws_checked_wscloseres c r l 1007) := by
      intro c r l h; omega
    refine dite_of (fun _ => by simp only [CloseOk]; omega) (fun hcc => dite_of (fun _ => hz _ _ _) (fun hu => ?_))
    simp only [CloseOk]; intro
    simp only [Bool.not_eq_true', Bool.not_eq_false] at hcc hu
    have hcode : ws_checked_get_u16be_typed buf pos =
        ws_checked_get_u8_typed buf pos * 256 + ws_checked_get_u8_typed buf (pos + 1) := by
      simp only [ws_checked_get_u16be_typed, (span_iff (aU8VecLenTyped buf) pos 2).2 (by omega), dite_true]
    exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro h1 (And.intro (by omega)
      (And.intro (fun h => absurd h hn0) (fun _ => And.intro hcode (And.intro hcc (And.intro
      ((close_utf8 buf pos plen (by omega) (by omega) (by omega)).1 hu) (by trivial)))))))))

private def FrameOk (buf : List Int) (pos endv arsv : Int) : WsCheckedWshdrres -> Prop
  | .ws_checked_wshdrres fin rsv op masked plen moff hlen nx err =>
      err = 0 ->
        0 <= pos /\ pos + 2 <= nx /\ nx = pos + hlen + plen /\ nx <= endv /\ endv <= aU8VecLenTyped buf /\
        ws_checked_ws_opcode_valid_p_typed op = true /\
        ws_checked_ws_rsv_valid_p_typed rsv arsv = true /\
        (op >= 8 -> fin = true /\ plen <= 125) /\
        (op = 8 -> Not (plen = 1) /\
          (plen >= 2 ->
            let k0 := if masked then ws_checked_get_u8_typed buf moff else 0
            let k1 := if masked then ws_checked_get_u8_typed buf (moff + 1) else 0
            let k2 := if masked then ws_checked_get_u8_typed buf (moff + 2) else 0
            let k3 := if masked then ws_checked_get_u8_typed buf (moff + 3) else 0
            let b0 := ws_checked_get_u8_typed buf (pos + hlen)
            let b1 := ws_checked_get_u8_typed buf (pos + hlen + 1)
            let c0 := if masked then aFxXorInt b0 k0 else b0
            let c1 := if masked then aFxXorInt b1 k1 else b1
            ws_checked_ws_close_code_valid_p_typed (c0 * 256 + c1) = true /\
            Rfc3629Valid (wsUnmaskedSlice buf (pos + hlen + 2) 2 masked k0 k1 k2 k3 (plen - 2).toNat)))

theorem ws_validate_frame_sound (buf : List Int) (pos endv arsv maxp : Int) (reqm rejm : Bool) :
    match ws_checked_ws_validate_frame_typed buf pos endv reqm rejm arsv maxp with
    | .ws_checked_wshdrres fin rsv op masked plen moff hlen nx err =>
      err = 0 ->
        0 <= pos /\ pos + 2 <= nx /\ nx = pos + hlen + plen /\ nx <= endv /\ endv <= aU8VecLenTyped buf /\
        ws_checked_ws_opcode_valid_p_typed op = true /\
        ws_checked_ws_rsv_valid_p_typed rsv arsv = true /\
        (op >= 8 -> fin = true /\ plen <= 125) /\
        (op = 8 -> Not (plen = 1) /\
          (plen >= 2 ->
            let k0 := if masked then ws_checked_get_u8_typed buf moff else 0
            let k1 := if masked then ws_checked_get_u8_typed buf (moff + 1) else 0
            let k2 := if masked then ws_checked_get_u8_typed buf (moff + 2) else 0
            let k3 := if masked then ws_checked_get_u8_typed buf (moff + 3) else 0
            let b0 := ws_checked_get_u8_typed buf (pos + hlen)
            let b1 := ws_checked_get_u8_typed buf (pos + hlen + 1)
            let c0 := if masked then aFxXorInt b0 k0 else b0
            let c1 := if masked then aFxXorInt b1 k1 else b1
            ws_checked_ws_close_code_valid_p_typed (c0 * 256 + c1) = true /\
            Rfc3629Valid (wsUnmaskedSlice buf (pos + hlen + 2) 2 masked k0 k1 k2 k3 (plen - 2).toNat))) := by
  show FrameOk buf pos endv arsv (ws_checked_ws_validate_frame_typed buf pos endv reqm rejm arsv maxp)
  have hhb := ws_hdr_decode_bounds_and_monotonicity buf pos endv arsv maxp reqm rejm
  unfold ws_checked_ws_validate_frame_typed
  generalize ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp = R at hhb |-
  cases R with
  | ws_checked_wshdrres fin rsv op masked plen moff hlen hnext err =>
  dsimp only at hhb |-
  simp only [Int.add_zero]
  refine dite_of (fun he => by simp only [FrameOk]; simp only [Bool.not_eq_true', decide_eq_false_iff_not] at he; omega)
    (fun he => ?_)
  have hb := hhb (by simp only [Bool.not_eq_true', Bool.not_eq_false, decide_eq_true_eq] at he; exact he)
  refine dite_of (fun _ => by simp only [FrameOk]; omega) (fun hsp => ?_)
  have hs := (span_iff _ _ _).1 (by simpa only [Bool.not_eq_true', Bool.not_eq_false] using hsp)
  have hfin : op >= 8 -> fin = true /\ plen <= 125 := hb.2.2.2.2.2.2.2.2.2.2.1
  refine dite_of (fun h8 => ?_) (fun h8 => by
    simp only [FrameOk]; intro; exact And.intro hb.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
      (And.intro hb.2.2.2.2.1 (And.intro hb.2.2.2.2.2.2.2.2.2.1 (And.intro hb.2.2.2.2.2.2.2.2.1
      (And.intro hfin (fun h => absurd h h8)))))))))
  have hcom := And.intro hb.1 (And.intro hb.2.2.2.2.1 (And.intro hb.2.2.2.2.2.2.2.2.2.1 hb.2.2.2.2.2.2.2.2.1))
  have herr : forall a b c d e f g h k, Not (k = 0) ->
      FrameOk buf pos endv arsv (WsCheckedWshdrres.ws_checked_wshdrres a b c d e f g h k) := by
    intro a b c d e f g h k hk he; exact absurd he hk
  refine dite_of (fun h0 => by simp only [FrameOk]; intro; exact And.intro hcom.1 (And.intro (by omega) (And.intro
    (by omega) (And.intro (by omega) (And.intro hcom.2.1 (And.intro hcom.2.2.1 (And.intro hcom.2.2.2 (And.intro
    (fun h => And.intro (hfin h).1 (by omega)) (fun _ => And.intro (by omega) (fun _ => by omega))))))))))
    (fun h0 => dite_of (fun _ => herr _ _ _ _ _ _ _ _ _ (by decide)) (fun h2 => ?_))
  try dsimp only
  refine dite_of (fun _ => herr _ _ _ _ _ _ _ _ _ (by decide)) (fun hcc => dite_of
    (fun _ => herr _ _ _ _ _ _ _ _ _ (by decide)) (fun hu => ?_))
  simp only [FrameOk, dite_eq_ite]; intro
  simp only [Bool.not_eq_true', Bool.not_eq_false, dite_eq_ite] at hcc hu
  have hiff := ws_utf8_valid_iff_rfc3629.1 buf (hnext + 2) (hnext + plen) 2 (plen - 2) masked
    (if masked then ws_checked_get_u8_typed buf moff else 0) (if masked then ws_checked_get_u8_typed buf (moff + 1)
        else 0)
    (if masked then ws_checked_get_u8_typed buf (moff + 2) else 0) (if masked then ws_checked_get_u8_typed buf (moff +
        3)
    else 0) (by omega) (by omega) (by omega) (by omega) (by omega)
  rw [show hnext + plen - (hnext + 2) = plen - 2 by omega] at hiff
  rw [hb.2.2.1] at hcc hiff hu
  exact And.intro hcom.1 (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro hcom.2.1
    (And.intro hcom.2.2.1 (And.intro hcom.2.2.2 (And.intro hfin (fun _ => And.intro (by omega) (fun _ =>
    And.intro hcc (hiff.1 hu))))))))))

/-! ## Section 5: RFC 6455 XOR Masking Exactness & Self-Inverse Involution -/

private theorem key_bounds (idx k0 k1 k2 k3 : Int)
    (hk : 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255) :
    0 <= ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 /\
      ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 <= 255 := by
  unfold ws_checked_ws_mask_key_byte_typed; dsimp only; repeat' (first | split | omega)

private theorem xor_u8_eq (out src : List Int) (wp sp n k0 k1 k2 k3 : Int)
    (hsrc : 0 <= sp /\ 0 <= n /\ sp + n <= aU8VecLenTyped src) (ho : 0 <= wp /\ wp + n <= aU8VecLenTyped out)
    (hk : 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255) :
    ws_checked_ws_xor_mask_u8_typed out wp src sp n k0 k1 k2 k3 =
      ws_checked_ws_xor_mask_loop_typed out wp src sp 0 (n.toNat : Int) k0 k1 k2 k3 (by omega) := by
  have := alien_u8Len_nonneg src; have := alien_u8Len_nonneg out
  simp only [ws_checked_ws_xor_mask_u8_typed, (span_iff (aU8VecLenTyped src) sp n).2 (by omega),
    (span_iff (aU8VecLenTyped out) wp n).2 (by omega), ge_iff_le, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1, hk.2.2.2.2.1,
    hk.2.2.2.2.2.1, hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, dite_true, Int.toNat_of_nonneg hsrc.2.1]

theorem ws_xor_mask_u8_involution (out1 out2 src : List Int) (wp1 wp2 sp n k0 k1 k2 k3 : Int)
    (hsrc : 0 <= sp /\ 0 <= n /\ sp + n <= aU8VecLenTyped src)
    (ho1 : 0 <= wp1 /\ wp1 + n <= aU8VecLenTyped out1)
    (ho2 : 0 <= wp2 /\ wp2 + n <= aU8VecLenTyped out2)
    (hk : 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255) :
    let m1 := ws_checked_ws_xor_mask_u8_typed out1 wp1 src sp n k0 k1 k2 k3
    let m2 := ws_checked_ws_xor_mask_u8_typed out2 wp2 m1 wp1 n k0 k1 k2 k3
    aU8VecLenTyped m1 = aU8VecLenTyped out1 /\
    aU8VecLenTyped m2 = aU8VecLenTyped out2 /\
    (forall j, 0 <= j -> j < n -> aU8VecRefTyped m2 (wp2 + j) = aU8VecRefTyped src (sp + j)) := by
  have xor_loop : forall (m : Nat) (out : List Int) (wp : Int) (s : List Int) (sp idx : Int),
      0 <= wp -> wp + (m : Int) <= aU8VecLenTyped out -> 0 <= sp -> sp + (m : Int) <= aU8VecLenTyped s ->
      let w := ws_checked_ws_xor_mask_loop_typed out wp s sp idx (m : Int) k0 k1 k2 k3 (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out /\
      (forall j, 0 <= j -> (j < wp \/ wp + (m : Int) <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
      (forall j, 0 <= j -> j < (m : Int) -> aU8VecRefTyped w (wp + j) =
        aFxXorInt (aU8VecRefTyped s (sp + j)) (ws_checked_ws_mask_key_byte_typed (idx + j) k0 k1 k2 k3)) := by
    intro m
    induction m with
    | zero =>
      intro out wp s sp idx _ _ _ _; rw [ws_checked_ws_xor_mask_loop_typed]; simp; omega
    | succ m ih =>
      intro out wp s sp idx hwp0 hwpf hsp0 hspf
      rw [ws_checked_ws_xor_mask_loop_typed]
      simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, show ((((decide (sp >= 0)) &&
        (decide (sp < aU8VecLenTyped s))) && (decide (wp >= 0))) && (decide (wp < aU8VecLenTyped out))) = true by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, dite_true, dite_false,
        show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
      have hsb := alien_u8Ref_bounds s sp
      have hxb := fxXor_byte_eq hsb.1 hsb.2 (key_bounds idx k0 k1 k2 k3 hk).1 (key_bounds idx k0 k1 k2 k3 hk).2
      rw [get_eq s sp hsp0 (by omega), put_eq out wp _ hwp0 (by omega) hxb.2.1 hxb.2.2]
      have hrec := ih (aU8VecSetTyped out wp (aFxXorInt (aU8VecRefTyped s sp) (ws_checked_ws_mask_key_byte_typed idx
        k0 k1 k2 k3))) (wp + 1) s (sp + 1) (idx + 1) (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)
      refine And.intro (by rw [hrec.1, alien_u8Len_set]) (And.intro (fun j hj ho => ?_) (fun j hj0 hj1 => ?_))
      . rw [hrec.2.1 j hj (by omega), alien_u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
      . by_cases hj : j = 0
        . subst hj; rw [Int.add_zero, Int.add_zero, Int.add_zero, hrec.2.1 wp hwp0 (Or.inl (by omega)),
            alien_u8Ref_set_same out wp _ hwp0 (by omega) hxb.2.1 hxb.2.2]
        . have := hrec.2.2 (j - 1) (by omega) (by omega)
          rwa [show wp + 1 + (j - 1) = wp + j by omega, show sp + 1 + (j - 1) = sp + j by omega,
            show idx + 1 + (j - 1) = idx + j by omega] at this
  dsimp only
  have p1 := xor_loop n.toNat out1 wp1 src sp 0 ho1.1 (by omega) hsrc.1 (by omega)
  rw [xor_u8_eq out1 src wp1 sp n k0 k1 k2 k3 hsrc ho1 hk]
  have p2 := xor_loop n.toNat out2 wp2 _ wp1 0 ho2.1 (by omega) ho1.1 (by rw [p1.1]; omega)
  rw [xor_u8_eq out2 _ wp2 wp1 n k0 k1 k2 k3 (And.intro ho1.1 (And.intro hsrc.2.1 (by rw [p1.1]; omega))) ho2 hk]
  refine And.intro p1.1 (And.intro p2.1 (fun j hj0 hj1 => ?_))
  rw [p2.2.2 j hj0 (by omega), p1.2.2 j hj0 (by omega)]
  have hsb := alien_u8Ref_bounds src (sp + j); have hkb := key_bounds (0 + j) k0 k1 k2 k3 hk
  exact fxXor_byte_involution hsb.1 hsb.2 hkb.1 hkb.2

private theorem set_bytes (l : List Int) (i v : Int) (h : forall x, List.Mem x l -> 0 <= x /\ x <= 255) :
    forall x, List.Mem x (aU8VecSetTyped l i v) -> 0 <= x /\ x <= 255 := by
  unfold aU8VecSetTyped; dsimp only; intro x hx
  repeat' split at hx
  all_goals first | exact h x hx | (rcases List.mem_or_eq_of_mem_set hx with hx | rfl <;>
    first | exact h x hx | exact alien_u8Wrap_bounds v)

private theorem loop_bytes (k0 k1 k2 k3 : Int) (m : Nat) : forall (out : List Int) (wp : Int) (s : List Int) (sp idx :
    Int),
    (forall x, List.Mem x out -> 0 <= x /\ x <= 255) -> forall x,
      List.Mem x (ws_checked_ws_xor_mask_loop_typed out wp s sp idx (m : Int) k0 k1 k2 k3
          (by omega)) -> 0 <= x /\ x <= 255 := by
  induction m with
  | zero => intro out _ _ _ _ ho; rw [ws_checked_ws_xor_mask_loop_typed]; simp only [Int.natCast_zero, Int.le_refl,
      dite_true]; exact ho
  | succ m ih =>
    intro out wp s sp idx ho; rw [ws_checked_ws_xor_mask_loop_typed]
    simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, dite_false, show ((m + 1 : Nat) : Int) - 1 = (m : Int) by
      omega]
    split
    . apply ih; unfold ws_checked_put_u8_typed; split
      . exact set_bytes out wp _ ho
      . exact ho
    . exact ho

theorem ws_mask_bytes_involution (payload : List Int) (k0 k1 k2 k3 : Int)
    (hlen : aU8VecLenTyped payload <= 67108864)
    (hbytes : forall i (hi : i < payload.length), 0 <= payload[i] /\ payload[i] <= 255)
    (hk : 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255) :
    ws_checked_ws_mask_bytes_typed (ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3) k0 k1 k2 k3 = payload := by
  have hln := alien_u8Len_nonneg payload
  have hlz := alien_u8Len_make (aU8VecLenTyped payload) 0 hln
  have hinv := ws_xor_mask_u8_involution (aU8VecMakeTyped (aU8VecLenTyped payload) 0)
    (aU8VecMakeTyped (aU8VecLenTyped payload) 0) payload 0 0 0 (aU8VecLenTyped payload) k0 k1 k2 k3
    (And.intro (Int.le_refl 0) (And.intro hln (by omega))) (And.intro (Int.le_refl 0) (by omega))
    (And.intro (Int.le_refl 0) (by omega)) hk
  dsimp only at hinv
  have hmb : forall p : List Int, aU8VecLenTyped p <= 67108864 ->
      ws_checked_ws_mask_bytes_typed p k0 k1 k2 k3 = ws_checked_ws_xor_mask_u8_typed
        (aU8VecMakeTyped (aU8VecLenTyped p) 0) 0 p 0 (aU8VecLenTyped p) k0 k1 k2 k3 := fun p hp => by
    -- Unfold the shipped root here, not in a lemma, so a changed body is rejected by this theorem itself.
    have := alien_u8Len_nonneg p
    simp only [ws_checked_ws_mask_bytes_typed, ge_iff_le, this, hp, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1,
      hk.2.2.2.2.1, hk.2.2.2.2.2.1, hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, Bool.and_self, dite_true]
  rw [hmb payload hlen, hmb _ (by rw [hinv.1, hlz]; exact hlen), hinv.1, hlz]
  have hz : forall x, List.Mem x (aU8VecMakeTyped (aU8VecLenTyped payload) 0) -> 0 <= x /\ x <= 255 := by
    simp only [aU8VecMakeTyped, show Not (aU8VecLenTyped payload < 0) by omega, reduceIte]
    intro x hx; rw [List.eq_of_mem_replicate hx]; exact alien_u8Wrap_bounds 0
  have hrb := loop_bytes k0 k1 k2 k3 (aU8VecLenTyped payload).toNat _ 0 (ws_checked_ws_xor_mask_u8_typed
    (aU8VecMakeTyped (aU8VecLenTyped payload) 0) 0 payload 0 (aU8VecLenTyped payload) k0 k1 k2 k3) 0 0 hz
  rw [<- xor_u8_eq _ _ 0 0 _ k0 k1 k2 k3 (And.intro (Int.le_refl 0) (And.intro hln (by rw [hinv.1, hlz]; omega)))
    (And.intro (Int.le_refl 0) (by omega)) hk] at hrb
  generalize ws_checked_ws_xor_mask_u8_typed (aU8VecMakeTyped (aU8VecLenTyped payload) 0) 0
    (ws_checked_ws_xor_mask_u8_typed (aU8VecMakeTyped (aU8VecLenTyped payload) 0) 0 payload 0 (aU8VecLenTyped payload)
        k0
    k1 k2 k3) 0 (aU8VecLenTyped payload) k0 k1 k2 k3 = res at hinv hrb |-
  have hl2 : res.length = payload.length := by
    have h := hinv.2.1; rw [hlz] at h; simp only [aU8VecLenTyped, Int.ofNat_eq_natCast] at h; omega
  apply List.ext_getElem hl2
  intro i hi1 hi2
  have hr := hinv.2.2 i (by omega) (by simp only [aU8VecLenTyped, Int.ofNat_eq_natCast]; omega)
  have hrb := hrb res[i] (List.getElem_mem hi1)
  simp only [aU8VecRefTyped, Int.zero_add, show Not ((i : Int) < 0) by omega, Int.toNat_natCast, reduceIte,
    List.getElem?_eq_getElem hi1, List.getElem?_eq_getElem hi2, Option.getD_some,
    alien_u8Wrap_of_range hrb.1 hrb.2, alien_u8Wrap_of_range (hbytes i hi2).1 (hbytes i hi2).2] at hr
  exact hr

theorem ws_xor_mask_u8_exact_key_schedule (out src : List Int) (wp sp n k0 k1 k2 k3 : Int)
    (hsrc : 0 <= sp /\ 0 <= n /\ sp + n <= aU8VecLenTyped src)
    (ho : 0 <= wp /\ wp + n <= aU8VecLenTyped out)
    (hk : 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255) :
    let m := ws_checked_ws_xor_mask_u8_typed out wp src sp n k0 k1 k2 k3
    aU8VecLenTyped m = aU8VecLenTyped out /\
    (forall j, 0 <= j -> (j < wp \/ wp + n <= j) -> aU8VecRefTyped m j = aU8VecRefTyped out j) /\
    (forall j, 0 <= j -> j < n ->
      aU8VecRefTyped m (wp + j) =
        aFxXorInt (aU8VecRefTyped src (sp + j))
          (if j % 4 = 0 then k0 else if j % 4 = 1 then k1 else if j % 4 = 2 then k2 else k3)) := by
  have xor_loop : forall (m : Nat) (out : List Int) (wp : Int) (s : List Int) (sp idx : Int),
      0 <= wp -> wp + (m : Int) <= aU8VecLenTyped out -> 0 <= sp -> sp + (m : Int) <= aU8VecLenTyped s ->
      let w := ws_checked_ws_xor_mask_loop_typed out wp s sp idx (m : Int) k0 k1 k2 k3 (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out /\
      (forall j, 0 <= j -> (j < wp \/ wp + (m : Int) <= j) -> aU8VecRefTyped w j = aU8VecRefTyped out j) /\
      (forall j, 0 <= j -> j < (m : Int) -> aU8VecRefTyped w (wp + j) =
        aFxXorInt (aU8VecRefTyped s (sp + j)) (ws_checked_ws_mask_key_byte_typed (idx + j) k0 k1 k2 k3)) := by
    intro m
    induction m with
    | zero =>
      intro out wp s sp idx _ _ _ _; rw [ws_checked_ws_xor_mask_loop_typed]; simp; omega
    | succ m ih =>
      intro out wp s sp idx hwp0 hwpf hsp0 hspf
      rw [ws_checked_ws_xor_mask_loop_typed]
      simp only [show Not (((m + 1 : Nat) : Int) <= 0) by omega, show ((((decide (sp >= 0)) &&
        (decide (sp < aU8VecLenTyped s))) && (decide (wp >= 0))) && (decide (wp < aU8VecLenTyped out))) = true by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, dite_true, dite_false,
        show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
      have hsb := alien_u8Ref_bounds s sp
      have hxb := fxXor_byte_eq hsb.1 hsb.2 (key_bounds idx k0 k1 k2 k3 hk).1 (key_bounds idx k0 k1 k2 k3 hk).2
      rw [get_eq s sp hsp0 (by omega), put_eq out wp _ hwp0 (by omega) hxb.2.1 hxb.2.2]
      have hrec := ih (aU8VecSetTyped out wp (aFxXorInt (aU8VecRefTyped s sp) (ws_checked_ws_mask_key_byte_typed idx
        k0 k1 k2 k3))) (wp + 1) s (sp + 1) (idx + 1) (by omega) (by rw [alien_u8Len_set]; omega) (by omega) (by omega)
      refine And.intro (by rw [hrec.1, alien_u8Len_set]) (And.intro (fun j hj ho => ?_) (fun j hj0 hj1 => ?_))
      . rw [hrec.2.1 j hj (by omega), alien_u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
      . by_cases hj : j = 0
        . subst hj; rw [Int.add_zero, Int.add_zero, Int.add_zero, hrec.2.1 wp hwp0 (Or.inl (by omega)),
            alien_u8Ref_set_same out wp _ hwp0 (by omega) hxb.2.1 hxb.2.2]
        . have := hrec.2.2 (j - 1) (by omega) (by omega)
          rwa [show wp + 1 + (j - 1) = wp + j by omega, show sp + 1 + (j - 1) = sp + j by omega,
            show idx + 1 + (j - 1) = idx + j by omega] at this
  have key_eq : forall idx : Int, 0 <= idx -> ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 =
      (if idx % 4 = 0 then k0 else if idx % 4 = 1 then k1 else if idx % 4 = 2 then k2 else k3) := fun idx h => by
    simp only [ws_checked_ws_mask_key_byte_typed, alien_fmod_pos_eq idx 4 (by decide), dite_eq_ite]
  dsimp only; rw [xor_u8_eq out src wp sp n k0 k1 k2 k3 hsrc ho hk]
  have hp := xor_loop n.toNat out wp src sp 0 ho.1 (by omega) hsrc.1 (by omega)
  exact And.intro hp.1 (And.intro (fun j hj ho' => hp.2.1 j hj (by omega)) (fun j hj0 hj1 => by
    rw [hp.2.2 j hj0 (by omega), key_eq _ (by omega), Int.zero_add]))

theorem ws_mask_bytes_exact_key_schedule (payload : List Int) (k0 k1 k2 k3 : Int)
    (hlen : aU8VecLenTyped payload <= 67108864)
    (hk : 0 <= k0 /\ k0 <= 255 /\ 0 <= k1 /\ k1 <= 255 /\ 0 <= k2 /\ k2 <= 255 /\ 0 <= k3 /\ k3 <= 255) :
    let m := ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3
    aU8VecLenTyped m = aU8VecLenTyped payload /\
    (forall j, 0 <= j -> j < aU8VecLenTyped payload ->
      aU8VecRefTyped m j =
        aFxXorInt (aU8VecRefTyped payload j)
          (if j % 4 = 0 then k0 else if j % 4 = 1 then k1 else if j % 4 = 2 then k2 else k3)) := by
  have hln := alien_u8Len_nonneg payload
  have hlz := alien_u8Len_make (aU8VecLenTyped payload) 0 hln
  have hx := ws_xor_mask_u8_exact_key_schedule (aU8VecMakeTyped (aU8VecLenTyped payload) 0) payload 0 0
    (aU8VecLenTyped payload) k0 k1 k2 k3 (And.intro (Int.le_refl 0) (And.intro hln (by omega)))
    (And.intro (Int.le_refl 0) (by omega)) hk
  have hmb : ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3 = ws_checked_ws_xor_mask_u8_typed
      (aU8VecMakeTyped (aU8VecLenTyped payload) 0) 0 payload 0 (aU8VecLenTyped payload) k0 k1 k2 k3 := by
    -- Unfold the shipped root here, not in a lemma, so a changed body is rejected by this theorem itself.
    simp only [ws_checked_ws_mask_bytes_typed, ge_iff_le, hln, hlen, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1,
      hk.2.2.2.2.1, hk.2.2.2.2.2.1, hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, Bool.and_self, dite_true]
  dsimp only at hx |-; rw [hmb]
  exact And.intro (hx.1.trans hlz) (fun j hj0 hj1 => by simpa only [Int.zero_add] using hx.2.2 j hj0 hj1)

end WsCheckedProof

#print axioms WsCheckedProof.ws_opcode_allowlist_exact
#print axioms WsCheckedProof.ws_control_opcode_exact
#print axioms WsCheckedProof.ws_rsv_rejection_exact
#print axioms WsCheckedProof.ws_close_code_allowlist_complete
#print axioms WsCheckedProof.ws_hdr_wire_size_exact
#print axioms WsCheckedProof.ws_hdr_decode_bounds_and_monotonicity
#print axioms WsCheckedProof.ws_hdr_rejects_reserved_opcode_and_rsv
#print axioms WsCheckedProof.ws_hdr_rejects_control_violations
#print axioms WsCheckedProof.ws_hdr_rejects_mask_policy
#print axioms WsCheckedProof.ws_hdr_rejects_nonminimal_16_and_64
#print axioms WsCheckedProof.ws_hdr_rejects_64bit_msb_set
#print axioms WsCheckedProof.ws_hdr_rejects_oversize_and_trunc
#print axioms WsCheckedProof.ws_hdr_roundtrip
#print axioms WsCheckedProof.ws_emit_frame_hdr_checked_sound
#print axioms WsCheckedProof.ws_utf8_valid_iff_rfc3629
#print axioms WsCheckedProof.ws_utf8_rfc3629_sound
#print axioms WsCheckedProof.ws_close_payload_sound
#print axioms WsCheckedProof.ws_validate_frame_sound
#print axioms WsCheckedProof.ws_xor_mask_u8_involution
#print axioms WsCheckedProof.ws_mask_bytes_involution
#print axioms WsCheckedProof.ws_xor_mask_u8_exact_key_schedule
#print axioms WsCheckedProof.ws_mask_bytes_exact_key_schedule
