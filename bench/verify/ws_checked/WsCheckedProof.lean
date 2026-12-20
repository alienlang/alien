/-
  WsCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/ws_checked.aln` (RFC 6455 WebSocket checked frame header,
  close-code allowlist, and XOR payload-masking codec), extracted directly into
  `WsCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import WsCheckedExtracted

namespace WsCheckedProof
open AlienPrelude WsCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer, Big-Endian & Bytewise XOR Helpers -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem u8Len_make (n v : Int) (hn : 0 ≤ n) :
    aU8VecLenTyped (aU8VecMakeTyped n v) = n := by
  unfold aU8VecLenTyped aU8VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem u8Ref_bounds (xs : List Int) (i : Int) :
    0 ≤ aU8VecRefTyped xs i ∧ aU8VecRefTyped xs i ≤ 255 := by
  unfold aU8VecRefTyped aU8Wrap; dsimp only; split <;> (try split) <;> omega

private theorem u8Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aU8VecLenTyped xs) (hv0 : 0 ≤ v) (hv1 : v ≤ 255) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) i = v := by
  rw [show aU8VecLenTyped xs = (xs.length : Int) from Int.ofNat_eq_natCast _] at hi1
  unfold aU8VecRefTyped aU8VecSetTyped; have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  rw [u8Wrap_of_range hv0 hv1, u8Wrap_of_range hv0 hv1]

private theorem u8Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aU8VecRefTyped (aU8VecSetTyped xs i v) j = aU8VecRefTyped xs j := by
  unfold aU8VecRefTyped aU8VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem fdiv_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fdiv v m = v / m := by
  rw [Int.fdiv_eq_ediv]; simp [hm]

private theorem fmod_pos_eq (v m : Int) (hm : 0 ≤ m) : Int.fmod v m = v % m := by
  rw [Int.fmod_eq_emod]; simp [hm]

private theorem check_lit_span_iff (n pos len : Int) :
    codec_emit_check_lit_span_typed n pos len = true ↔
      0 ≤ n ∧ 0 ≤ pos ∧ pos ≤ n ∧ 0 ≤ len ∧ len ≤ n - pos := by
  unfold codec_emit_check_lit_span_typed
  simp only [Bool.and_eq_true, decide_eq_true_eq]
  constructor <;> intro h <;> omega

private theorem not_bang_eq_true {b : Bool} (h : ¬ (!b) = true) : b = true := by
  cases b with | true => rfl | false => exact False.elim (h rfl)

private theorem ws_get_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    ws_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold ws_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem ws_get_bounds (xs : List Int) (i : Int) :
    0 ≤ ws_checked_get_u8_typed xs i ∧ ws_checked_get_u8_typed xs i ≤ 255 := by
  unfold ws_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem ws_put_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    ws_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold ws_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem ws_get_u16be_bounds (xs : List Int) (pos : Int) :
    0 ≤ ws_checked_get_u16be_typed xs pos ∧ ws_checked_get_u16be_typed xs pos ≤ 65535 := by
  unfold ws_checked_get_u16be_typed; split
  · have h0 := ws_get_bounds xs pos; have h1 := ws_get_bounds xs (pos + 1); omega
  · omega

private theorem ws_get_u32be_bounds (xs : List Int) (pos : Int) :
    0 ≤ ws_checked_get_u32be_typed xs pos ∧ ws_checked_get_u32be_typed xs pos ≤ 4294967295 := by
  unfold ws_checked_get_u32be_typed; split
  · have h0 := ws_get_bounds xs pos; have h1 := ws_get_bounds xs (pos + 1)
    have h2 := ws_get_bounds xs (pos + 2); have h3 := ws_get_bounds xs (pos + 3); omega
  · omega

private theorem ws_put_u16be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) (hwp0 : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped xs) :
    let w := ws_checked_put_u16be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    ws_checked_get_u16be_typed w wp = v := by
  dsimp only
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped xs) wp 2 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg xs, hwp0, by omega, by omega, by omega⟩
  have hw : ws_checked_put_u16be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256) := by
    unfold ws_checked_put_u16be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte, fdiv_pos_eq v 256 (by omega), fmod_pos_eq v 256 (by omega)]
    rw [ws_put_eq xs wp (v / 256) hwp0 (by omega) (by omega) (by omega),
        ws_put_eq _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256)) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold ws_checked_get_u16be_typed
    simp only [hlen, hsp, ↓reduceDIte]
    rw [ws_get_eq _ wp hwp0 (by omega), ws_get_eq _ (wp + 1) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp (v / 256) hwp0 (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    omega

private theorem ws_put_u32be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) (hwp0 : 0 ≤ wp) (hfit : wp + 4 ≤ aU8VecLenTyped xs) :
    let w := ws_checked_put_u32be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 4 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    ws_checked_get_u32be_typed w wp = v := by
  dsimp only
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped xs) wp 4 = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg xs, hwp0, by omega, by omega, by omega⟩
  let b0 := v / 16777216
  let b1 := (v / 65536) % 256
  let b2 := (v / 256) % 256
  let b3 := v % 256
  have hw : ws_checked_put_u32be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3 := by
    unfold ws_checked_put_u32be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte,
               fdiv_pos_eq v 16777216 (by omega), fdiv_pos_eq v 65536 (by omega),
               fdiv_pos_eq v 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    change ws_checked_put_u8_typed (ws_checked_put_u8_typed (ws_checked_put_u8_typed (ws_checked_put_u8_typed xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3 = _
    rw [ws_put_eq xs wp b0 hwp0 (by omega) (by omega) (by omega),
        ws_put_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        ws_put_eq _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        ws_put_eq _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold ws_checked_get_u32be_typed
    simp only [hlen, hsp, ↓reduceDIte]
    rw [ws_get_eq _ wp hwp0 (by omega), ws_get_eq _ (wp + 1) (by omega) (by omega),
        ws_get_eq _ (wp + 2) (by omega) (by omega), ws_get_eq _ (wp + 3) (by omega) (by omega)]
    rw [u8Ref_set_ne _ (wp + 3) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 2) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp b0 hwp0 (by omega) (by omega) (by omega)]
    rw [u8Ref_set_ne _ (wp + 3) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_ne _ (wp + 2) (wp + 1) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    rw [u8Ref_set_ne _ (wp + 3) (wp + 2) _ (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    rw [u8Ref_set_same _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
    dsimp only [b0, b1, b2, b3]; omega

private theorem fxXor_byte_eq {a b : Int} (ha0 : 0 ≤ a) (ha1 : a ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    aFxXorInt a b = Int.ofNat (a.toNat ^^^ b.toNat) ∧ 0 ≤ aFxXorInt a b ∧ aFxXorInt a b ≤ 255 := by
  have ha_mod : Int.emod a aFxModVal = a := Int.emod_eq_of_lt ha0 (by simp [aFxModVal]; omega)
  have hb_mod : Int.emod b aFxModVal = b := Int.emod_eq_of_lt hb0 (by simp [aFxModVal]; omega)
  have hlt : a.toNat ^^^ b.toNat < 2 ^ 8 := Nat.xor_lt_two_pow (by omega) (by omega)
  have hwr : aFxWrap (Int.ofNat (a.toNat ^^^ b.toNat)) = Int.ofNat (a.toNat ^^^ b.toNat) := by
    unfold aFxWrap aFxHalf aFxModVal
    have hcast : Int.ofNat (a.toNat ^^^ b.toNat) = ((a.toNat ^^^ b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
    rw [hcast]
    have hm : Int.emod ((a.toNat ^^^ b.toNat : Nat) : Int) 2305843009213693952 = ((a.toNat ^^^ b.toNat : Nat) : Int) :=
      Int.emod_eq_of_lt (by omega) (by omega)
    dsimp only; rw [hm]
    simp only [show ¬ (((a.toNat ^^^ b.toNat : Nat) : Int) ≥ 1152921504606846976) by omega, ↓reduceIte]
  have heq : aFxXorInt a b = Int.ofNat (a.toNat ^^^ b.toNat) := by
    unfold aFxXorInt; rw [ha_mod, hb_mod, hwr]
  have hcast : Int.ofNat (a.toNat ^^^ b.toNat) = ((a.toNat ^^^ b.toNat : Nat) : Int) := Int.ofNat_eq_natCast _
  exact ⟨heq, by rw [heq, hcast]; omega, by rw [heq, hcast]; omega⟩

private theorem fxXor_byte_involution {a b : Int} (ha0 : 0 ≤ a) (ha1 : a ≤ 255) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    aFxXorInt (aFxXorInt a b) b = a := by
  have h1 := fxXor_byte_eq ha0 ha1 hb0 hb1
  have h2 := fxXor_byte_eq h1.2.1 h1.2.2 hb0 hb1
  rw [h2.1, h1.1, show (Int.ofNat (a.toNat ^^^ b.toNat)).toNat = a.toNat ^^^ b.toNat from rfl,
      Nat.xor_assoc, Nat.xor_self, Nat.xor_zero, Int.ofNat_eq_natCast]
  omega

/-! ## Section 1: RFC 6455 Opcode, RSV, Close-Code & Header Wire-Size Predicates -/

theorem ws_opcode_allowlist_exact (op : Int) :
    (ws_checked_ws_opcode_valid_p_typed op = true ↔
      op = 0 ∨ op = 1 ∨ op = 2 ∨ op = 8 ∨ op = 9 ∨ op = 10) ∧
    ((3 ≤ op ∧ op ≤ 7) ∨ (11 ≤ op ∧ op ≤ 15) ∨ op < 0 ∨ op > 15 →
      ws_checked_ws_opcode_valid_p_typed op = false) := by
  unfold ws_checked_ws_opcode_valid_p_typed
  simp only [Bool.or_eq_true, Bool.or_eq_false_iff, decide_eq_true_eq, decide_eq_false_iff_not]
  exact ⟨⟨fun h => by omega, fun h => by omega⟩, fun h => by omega⟩

theorem ws_control_opcode_exact (op : Int) :
    ws_checked_ws_control_opcode_p_typed op = true ↔ (op = 8 ∨ op = 9 ∨ op = 10) := by
  unfold ws_checked_ws_control_opcode_p_typed
  simp only [Bool.or_eq_true, decide_eq_true_eq]
  exact ⟨fun h => by omega, fun h => by omega⟩

theorem ws_rsv_rejection_exact (rsv allowed : Int) :
    (ws_checked_ws_rsv_valid_p_typed rsv 0 = true ↔ rsv = 0) ∧
    (ws_checked_ws_rsv_valid_p_typed rsv allowed = true ↔
      0 ≤ rsv ∧ rsv ≤ 7 ∧ 0 ≤ allowed ∧ allowed ≤ 7 ∧
      ((rsv / 4) % 2 = 0 ∨ (allowed / 4) % 2 = 1) ∧
      ((rsv / 2) % 2 = 0 ∨ (allowed / 2) % 2 = 1) ∧
      (rsv % 2 = 0 ∨ allowed % 2 = 1)) := by
  refine ⟨?_, ?_⟩
  · unfold ws_checked_ws_rsv_valid_p_typed
    simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
               fdiv_pos_eq _ 4 (by omega), fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega)]
    exact ⟨fun h => by omega, fun h => by omega⟩
  · unfold ws_checked_ws_rsv_valid_p_typed
    simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
               fdiv_pos_eq _ 4 (by omega), fdiv_pos_eq _ 2 (by omega), fmod_pos_eq _ 2 (by omega)]
    exact ⟨fun ⟨⟨⟨⟨⟨⟨h0, h1⟩, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩ => ⟨h0, h1, h2, h3, h4, h5, h6⟩,
           fun ⟨h0, h1, h2, h3, h4, h5, h6⟩ => ⟨⟨⟨⟨⟨⟨h0, h1⟩, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩⟩

theorem ws_close_code_allowlist_complete (code : Int) :
    (ws_checked_ws_close_code_valid_p_typed code = true ↔
      (1000 ≤ code ∧ code ≤ 1003) ∨ (1007 ≤ code ∧ code ≤ 1014) ∨ (3000 ≤ code ∧ code ≤ 4999)) ∧
    ((code < 1000 ∨ (1004 ≤ code ∧ code ≤ 1006) ∨ (1015 ≤ code ∧ code ≤ 2999) ∨ code ≥ 5000) →
      ws_checked_ws_close_code_valid_p_typed code = false) := by
  unfold ws_checked_ws_close_code_valid_p_typed
  simp only [Bool.or_eq_true, Bool.and_eq_true, Bool.or_eq_false_iff, Bool.and_eq_false_iff,
             decide_eq_true_eq, decide_eq_false_iff_not]
  exact ⟨⟨fun h => by omega, fun h => by omega⟩, fun h => by omega⟩

theorem ws_hdr_wire_size_exact (plen : Int) (masked : Bool) :
    ((plen < 0 ∨ plen > 4294967295) → ws_checked_ws_hdr_wire_size_typed plen masked = 0) ∧
    ((0 ≤ plen ∧ plen < 126) → ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 6 else 2) ∧
    ((126 ≤ plen ∧ plen < 65536) → ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 8 else 4) ∧
    ((65536 ≤ plen ∧ plen ≤ 4294967295) → ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 14 else 10) := by
  unfold ws_checked_ws_hdr_wire_size_typed
  cases masked <;> (refine ⟨fun h => ?_, fun h => ?_, fun h => ?_, fun h => ?_⟩ <;>
    (simp only [Bool.or_eq_true, decide_eq_true_eq, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte] <;>
     split <;> (try split) <;> (try split) <;> omega))

/-! ## Section 2: RFC 6455 Frame Header Decode Invariants & Fail-Closed Rejections -/

theorem ws_hdr_decode_bounds_and_monotonicity (buf : List Int) (pos endv arsv maxp : Int)
    (reqm rejm : Bool) :
    match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
    | .ws_checked_wshdrres fin rsv op masked plen moff hlen nx err =>
      err = 0 →
        0 ≤ pos ∧ pos + 2 ≤ nx ∧ nx = pos + hlen ∧ nx ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
        2 ≤ hlen ∧ hlen ≤ 14 ∧ hlen = ws_checked_ws_hdr_wire_size_typed plen masked ∧
        ws_checked_ws_rsv_valid_p_typed rsv arsv = true ∧
        ws_checked_ws_opcode_valid_p_typed op = true ∧
        (op ≥ 8 → fin = true ∧ plen ≤ 125) ∧
        (reqm = true → masked = true) ∧ (rejm = true → masked = false) ∧
        0 ≤ plen ∧ plen ≤ maxp ∧ maxp ≤ 4294967295 ∧
        (masked = true → moff = pos + hlen - 4 ∧ moff + 4 ≤ endv) ∧
        (masked = false → moff = -1) := by
  unfold ws_checked_ws_read_frame_hdr_typed
  by_cases hmp : (decide (maxp < 0) || decide (maxp > 4294967295)) = true
  · simp only [hmp, ↓reduceDIte]; intro h; omega
  · simp only [hmp, Bool.false_eq_true, ↓reduceDIte]
    by_cases hpe : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = true
    · simp only [hpe, ↓reduceDIte]; intro h; omega
    · simp only [hpe, Bool.false_eq_true, ↓reduceDIte]
      by_cases h2 : endv - pos < 2
      · simp only [h2, ↓reduceDIte]; intro h; omega
      · simp only [h2, ↓reduceDIte]
        have hb0 := ws_get_bounds buf pos; have hb1 := ws_get_bounds buf (pos + 1)
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hmp hpe
        generalize ws_checked_get_u8_typed buf pos = b0 at hb0 ⊢
        generalize ws_checked_get_u8_typed buf (pos + 1) = b1 at hb1 ⊢
        generalize (decide (b0 ≥ 128)) = fin
        generalize (Int.fmod (Int.fdiv b0 16) 8) = rsv
        generalize (Int.fmod b0 16) = op
        generalize (decide (b1 ≥ 128)) = masked
        have hlen7_b : 0 ≤ Int.fmod b1 128 ∧ Int.fmod b1 128 ≤ 127 := by
          rw [fmod_pos_eq _ 128 (by omega)]; omega
        generalize (Int.fmod b1 128) = len7 at hlen7_b ⊢
        generalize hext_def : (if _ : len7 = 126 then (2 : Int) else if _ : len7 = 127 then 8 else 0) = ext
        generalize hlen_def : (2 + ext + if _ : masked = true then (4 : Int) else 0) = hlen
        by_cases hrsv : (!ws_checked_ws_rsv_valid_p_typed rsv arsv) = true
        · simp only [hrsv, ↓reduceDIte]; intro h; omega
        · simp only [hrsv, Bool.false_eq_true, ↓reduceDIte]
          by_cases hop : (!ws_checked_ws_opcode_valid_p_typed op) = true
          · simp only [hop, ↓reduceDIte]; intro h; omega
          · simp only [hop, Bool.false_eq_true, ↓reduceDIte]
            by_cases hcf : (decide (op ≥ 8) && !fin) = true
            · simp only [hcf, ↓reduceDIte]; intro h; omega
            · simp only [hcf, Bool.false_eq_true, ↓reduceDIte]
              by_cases hcl : (decide (op ≥ 8) && decide (len7 > 125)) = true
              · simp only [hcl, ↓reduceDIte]; intro h; omega
              · simp only [hcl, Bool.false_eq_true, ↓reduceDIte]
                by_cases hmk : ((reqm && !masked) || (rejm && masked)) = true
                · simp only [hmk, ↓reduceDIte]; intro h; omega
                · simp only [hmk, Bool.false_eq_true, ↓reduceDIte]
                  by_cases hhl : endv - pos < hlen
                  · simp only [hhl, ↓reduceDIte]; intro h; omega
                  · simp only [hhl, ↓reduceDIte]
                    have hrsv' := not_bang_eq_true hrsv
                    have hop' := not_bang_eq_true hop
                    have hreq' : reqm = true → masked = true := by
                      intro hr; cases hm : masked with
                      | true => rfl
                      | false => exfalso; exact hmk (by simp [hr, hm])
                    have hrej' : rejm = true → masked = false := by
                      intro hr; cases hm : masked with
                      | false => rfl
                      | true => exfalso; exact hmk (by simp [hr, hm])
                    have hfin_ctrl : op ≥ 8 → fin = true := by
                      intro ho; cases hf : fin with
                      | true => rfl
                      | false => exfalso; exact hcf (by simp [ho, hf])
                    have hlen_ctrl : op ≥ 8 → len7 ≤ 125 := by
                      intro ho; exact Classical.byContradiction (fun hgt => hcl (by simp [ho]; omega))
                    by_cases hl126 : len7 < 126
                    · simp only [hl126, ↓reduceDIte]
                      have hext0 : ext = 0 := by
                        rw [← hext_def]; simp only [show ¬ (len7 = 126) by omega, show ¬ (len7 = 127) by omega, ↓reduceDIte]
                      by_cases hgt : len7 > maxp
                      · simp only [hgt, ↓reduceDIte]; intro h; omega
                      · simp only [hgt, ↓reduceDIte]; intro _
                        have hws := (ws_hdr_wire_size_exact len7 masked).2.1 ⟨hlen7_b.1, hl126⟩
                        refine ⟨by omega, by rw [← hlen_def, hext0]; cases masked <;> simp <;> omega,
                                trivial, by omega, by omega,
                                by rw [← hlen_def, hext0]; cases masked <;> simp <;> omega,
                                by rw [← hlen_def, hext0]; cases masked <;> simp <;> omega,
                                by rw [hws, ← hlen_def, hext0]; cases masked <;> simp,
                                hrsv', hop', fun ho => ⟨hfin_ctrl ho, by omega⟩, hreq', hrej',
                                hlen7_b.1, by omega, by omega,
                                fun hm => by rw [← hlen_def, hext0] at hhl ⊢; simp [hm] at hhl ⊢; omega,
                                fun hm => by simp [hm]⟩
                    · simp only [hl126, ↓reduceDIte]
                      by_cases heq126 : len7 = 126
                      · simp only [heq126, ↓reduceDIte]
                        have hext2 : ext = 2 := by rw [← hext_def]; simp only [heq126, ↓reduceDIte]
                        have hv := ws_get_u16be_bounds buf (pos + 2)
                        by_cases hmin : ws_checked_get_u16be_typed buf (pos + 2) < 126
                        · simp only [hmin, ↓reduceDIte]; intro h; omega
                        · simp only [hmin, ↓reduceDIte]
                          by_cases hgt : ws_checked_get_u16be_typed buf (pos + 2) > maxp
                          · simp only [hgt, ↓reduceDIte]; intro h; omega
                          · simp only [hgt, ↓reduceDIte]; intro _
                            have hws := (ws_hdr_wire_size_exact (ws_checked_get_u16be_typed buf (pos + 2)) masked).2.2.1 ⟨by omega, by omega⟩
                            refine ⟨by omega, by rw [← hlen_def, hext2]; cases masked <;> simp <;> omega,
                                    trivial, by omega, by omega,
                                    by rw [← hlen_def, hext2]; cases masked <;> simp <;> omega,
                                    by rw [← hlen_def, hext2]; cases masked <;> simp <;> omega,
                                    by rw [hws, ← hlen_def, hext2]; cases masked <;> simp,
                                    hrsv', hop', fun ho => by have := hlen_ctrl ho; omega, hreq', hrej',
                                    by omega, by omega, by omega,
                                    fun hm => by rw [← hlen_def, hext2] at hhl ⊢; simp [hm] at hhl ⊢; omega,
                                    fun hm => by simp [hm]⟩
                      · simp only [heq126, ↓reduceDIte]
                        have heq127 : len7 = 127 := by omega
                        have hext8 : ext = 8 := by
                          rw [← hext_def]; simp only [heq127, show ¬ ((127 : Int) = 126) by decide, ↓reduceDIte]
                        have hhi := ws_get_u32be_bounds buf (pos + 2)
                        have hlo := ws_get_u32be_bounds buf (pos + 6)
                        by_cases hmsb : ws_checked_get_u32be_typed buf (pos + 2) ≥ 2147483648
                        · simp only [hmsb, ↓reduceDIte]; intro h; omega
                        · simp only [hmsb, ↓reduceDIte]
                          by_cases hmin : (decide (ws_checked_get_u32be_typed buf (pos + 2) = 0) &&
                                           decide (ws_checked_get_u32be_typed buf (pos + 6) < 65536)) = true
                          · simp only [hmin, ↓reduceDIte]; intro h; omega
                          · simp only [hmin, Bool.false_eq_true, ↓reduceDIte]
                            by_cases hbig : (decide (ws_checked_get_u32be_typed buf (pos + 2) > 0) ||
                                             decide (ws_checked_get_u32be_typed buf (pos + 6) > maxp)) = true
                            · simp only [hbig, ↓reduceDIte]; intro h; omega
                            · simp only [hbig, Bool.false_eq_true, ↓reduceDIte]; intro _
                              simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, not_or, not_and] at hmin hbig
                              have hlo64 : 65536 ≤ ws_checked_get_u32be_typed buf (pos + 6) := by
                                have hhz : ws_checked_get_u32be_typed buf (pos + 2) = 0 := by omega
                                have := hmin hhz; omega
                              have hws := (ws_hdr_wire_size_exact (ws_checked_get_u32be_typed buf (pos + 6)) masked).2.2.2 ⟨hlo64, hlo.2⟩
                              refine ⟨by omega, by rw [← hlen_def, hext8]; cases masked <;> simp <;> omega,
                                      trivial, by omega, by omega,
                                      by rw [← hlen_def, hext8]; cases masked <;> simp <;> omega,
                                      by rw [← hlen_def, hext8]; cases masked <;> simp <;> omega,
                                      by rw [hws, ← hlen_def, hext8]; cases masked <;> simp,
                                      hrsv', hop', fun ho => by have := hlen_ctrl ho; omega, hreq', hrej',
                                      by omega, by omega, by omega,
                                      fun hm => by rw [← hlen_def, hext8] at hhl ⊢; simp [hm] at hhl ⊢; omega,
                                      fun hm => by simp [hm]⟩

theorem ws_hdr_rejects_reserved_opcode_and_rsv (buf : List Int) (pos endv arsv maxp : Int) (reqm rejm : Bool)
    (h0 : 0 ≤ pos) (h2 : pos + 2 ≤ endv) (he : endv ≤ aU8VecLenTyped buf) (hmp : 0 ≤ maxp ∧ maxp ≤ 4294967295) :
    (ws_checked_ws_rsv_valid_p_typed ((aU8VecRefTyped buf pos / 16) % 8) arsv = false →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -2) ∧
    (ws_checked_ws_rsv_valid_p_typed ((aU8VecRefTyped buf pos / 16) % 8) arsv = true ∧
     ws_checked_ws_opcode_valid_p_typed (aU8VecRefTyped buf pos % 16) = false →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -3) := by
  have hg0 : ws_checked_get_u8_typed buf pos = aU8VecRefTyped buf pos := ws_get_eq buf pos h0 (by omega)
  have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hc2 : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨fun hrsv => ?_, fun ⟨hrsv, hop⟩ => ?_⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0,
               fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 8 (by omega), hrsv, Bool.not_false, ↓reduceDIte]
    exact ⟨trivial, trivial⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0,
               fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 8 (by omega), fmod_pos_eq _ 16 (by omega),
               hrsv, hop, Bool.not_true, Bool.not_false, ↓reduceDIte]
    exact ⟨trivial, trivial⟩

theorem ws_hdr_rejects_control_violations (buf : List Int) (pos endv maxp : Int) (reqm rejm : Bool)
    (h0 : 0 ≤ pos) (h2 : pos + 2 ≤ endv) (he : endv ≤ aU8VecLenTyped buf) (hmp : 0 ≤ maxp ∧ maxp ≤ 4294967295)
    (hrsv : (aU8VecRefTyped buf pos / 16) % 8 = 0)
    (hop : aU8VecRefTyped buf pos % 16 = 8 ∨ aU8VecRefTyped buf pos % 16 = 9 ∨ aU8VecRefTyped buf pos % 16 = 10) :
    (aU8VecRefTyped buf pos < 128 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -4) ∧
    (aU8VecRefTyped buf pos ≥ 128 ∧ aU8VecRefTyped buf (pos + 1) % 128 > 125 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -5) := by
  have hg0 : ws_checked_get_u8_typed buf pos = aU8VecRefTyped buf pos := ws_get_eq buf pos h0 (by omega)
  have hg1 : ws_checked_get_u8_typed buf (pos + 1) = aU8VecRefTyped buf (pos + 1) := ws_get_eq buf (pos + 1) (by omega) (by omega)
  have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hc2 : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hrsv_ok : ws_checked_ws_rsv_valid_p_typed ((aU8VecRefTyped buf pos / 16) % 8) 0 = true :=
    (ws_rsv_rejection_exact _ 0).1.2 hrsv
  have hop_ok : ws_checked_ws_opcode_valid_p_typed (aU8VecRefTyped buf pos % 16) = true :=
    (ws_opcode_allowlist_exact _).1.2 (by omega)
  refine ⟨fun hnf => ?_, fun ⟨hf, hlen⟩ => ?_⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0,
               fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 8 (by omega), fmod_pos_eq _ 16 (by omega),
               hrsv_ok, hop_ok, Bool.not_true,
               show (decide (aU8VecRefTyped buf pos % 16 ≥ 8) && !decide (aU8VecRefTyped buf pos ≥ 128)) = true by
                 simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not]; omega,
               ↓reduceDIte]
    exact ⟨trivial, trivial⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0, hg1,
               fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 8 (by omega), fmod_pos_eq _ 16 (by omega),
               fmod_pos_eq _ 128 (by omega), hrsv_ok, hop_ok, Bool.not_true,
               show (decide (aU8VecRefTyped buf pos % 16 ≥ 8) && !decide (aU8VecRefTyped buf pos ≥ 128)) = false by
                 simp only [Bool.and_eq_false_iff, Bool.not_eq_false', decide_eq_true_eq]; exact Or.inr hf,
               show (decide (aU8VecRefTyped buf pos % 16 ≥ 8) && decide (aU8VecRefTyped buf (pos + 1) % 128 > 125)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
               ↓reduceDIte]
    exact ⟨trivial, trivial⟩

theorem ws_hdr_rejects_mask_policy (buf : List Int) (pos endv maxp : Int)
    (h0 : 0 ≤ pos) (h2 : pos + 2 ≤ endv) (he : endv ≤ aU8VecLenTyped buf) (hmp : 0 ≤ maxp ∧ maxp ≤ 4294967295)
    (hb0 : aU8VecRefTyped buf pos = 130) :
    (aU8VecRefTyped buf (pos + 1) < 128 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv true false 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -6) ∧
    (aU8VecRefTyped buf (pos + 1) ≥ 128 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -6) := by
  have hg0 : ws_checked_get_u8_typed buf pos = 130 := by rw [ws_get_eq buf pos h0 (by omega), hb0]
  have hg1 : ws_checked_get_u8_typed buf (pos + 1) = aU8VecRefTyped buf (pos + 1) := ws_get_eq buf (pos + 1) (by omega) (by omega)
  have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hc2 : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hnorm : ws_checked_ws_rsv_valid_p_typed (Int.fmod (Int.fdiv 130 16) 8) 0 = true := by decide
  have hop2 : ws_checked_ws_opcode_valid_p_typed 2 = true := by decide
  refine ⟨fun hunm => ?_, fun hmsk => ?_⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0, hg1, hnorm,
               show Int.fmod (130 : Int) 16 = 2 by decide, hop2, show ¬ ((2 : Int) ≥ 8) by decide,
               show ¬ (aU8VecRefTyped buf (pos + 1) ≥ 128) by omega, decide_false, Bool.not_true,
               Bool.not_false, Bool.false_and, Bool.true_and, Bool.true_or, ↓reduceDIte]
    exact ⟨trivial, trivial⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0, hg1, hnorm,
               show Int.fmod (130 : Int) 16 = 2 by decide, hop2, show ¬ ((2 : Int) ≥ 8) by decide,
               hmsk, decide_true, decide_false, Bool.not_true, Bool.false_and, Bool.true_and, Bool.false_or, ↓reduceDIte]
    exact ⟨trivial, trivial⟩

theorem ws_hdr_rejects_nonminimal_16_and_64 (buf : List Int) (pos endv maxp : Int)
    (h0 : 0 ≤ pos) (he : endv ≤ aU8VecLenTyped buf) (hmp : 0 ≤ maxp ∧ maxp ≤ 4294967295)
    (hb0 : aU8VecRefTyped buf pos = 130) :
    (pos + 4 ≤ endv ∧ aU8VecRefTyped buf (pos + 1) = 126 ∧ ws_checked_get_u16be_typed buf (pos + 2) < 126 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -7) ∧
    (pos + 10 ≤ endv ∧ aU8VecRefTyped buf (pos + 1) = 127 ∧
     ws_checked_get_u32be_typed buf (pos + 2) = 0 ∧ ws_checked_get_u32be_typed buf (pos + 6) < 65536 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -7) := by
  have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hnorm : ws_checked_ws_rsv_valid_p_typed (Int.fmod (Int.fdiv 130 16) 8) 0 = true := by decide
  have hop2 : ws_checked_ws_opcode_valid_p_typed 2 = true := by decide
  refine ⟨fun ⟨h4, hb1, hv⟩ => ?_, fun ⟨h10, hb1, hhi, hlo⟩ => ?_⟩
  · have hc2 : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hg0 : ws_checked_get_u8_typed buf pos = 130 := by rw [ws_get_eq buf pos h0 (by omega), hb0]
    have hg1 : ws_checked_get_u8_typed buf (pos + 1) = 126 := by rw [ws_get_eq buf (pos + 1) (by omega) (by omega), hb1]
    unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0, hg1, hnorm,
               show Int.fmod (130 : Int) 16 = 2 by decide, hop2, show Int.fmod (126 : Int) 128 = 126 by decide,
               show ¬ ((126 : Int) ≥ 128) by decide, show ¬ ((2 : Int) ≥ 8) by decide,
               show ¬ ((126 : Int) < 126) by decide, decide_false, Bool.not_true,
               Bool.false_and, Bool.and_false, Bool.false_or, ↓reduceDIte,
               show ¬ (endv - pos < 2 + 2 + 0) by omega, hv]
    exact ⟨trivial, trivial⟩
  · have hc2 : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hg0 : ws_checked_get_u8_typed buf pos = 130 := by rw [ws_get_eq buf pos h0 (by omega), hb0]
    have hg1 : ws_checked_get_u8_typed buf (pos + 1) = 127 := by rw [ws_get_eq buf (pos + 1) (by omega) (by omega), hb1]
    unfold ws_checked_ws_read_frame_hdr_typed
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0, hg1, hnorm,
               show Int.fmod (130 : Int) 16 = 2 by decide, hop2, show Int.fmod (127 : Int) 128 = 127 by decide,
               show ¬ ((127 : Int) ≥ 128) by decide, show ¬ ((2 : Int) ≥ 8) by decide,
               show ¬ ((127 : Int) < 126) by decide, show ¬ ((127 : Int) = 126) by decide,
               decide_false, Bool.not_true, Bool.false_and, Bool.and_false, Bool.false_or, ↓reduceDIte,
               show ¬ (endv - pos < 2 + 8 + 0) by omega, hhi, show ¬ ((0 : Int) ≥ 2147483648) by decide,
               hlo, decide_true, Bool.true_and]
    exact ⟨trivial, trivial⟩

theorem ws_hdr_rejects_64bit_msb_set (buf : List Int) (pos endv maxp : Int)
    (h0 : 0 ≤ pos) (h10 : pos + 10 ≤ endv) (he : endv ≤ aU8VecLenTyped buf) (hmp : 0 ≤ maxp ∧ maxp ≤ 4294967295)
    (hb0 : aU8VecRefTyped buf pos = 130) (hb1 : aU8VecRefTyped buf (pos + 1) = 127)
    (hmsb : aU8VecRefTyped buf (pos + 2) ≥ 128) :
    match ws_checked_ws_read_frame_hdr_typed buf pos endv false true 0 maxp with
    | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -8 := by
  have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hc2 : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hg0 : ws_checked_get_u8_typed buf pos = 130 := by rw [ws_get_eq buf pos h0 (by omega), hb0]
  have hg1 : ws_checked_get_u8_typed buf (pos + 1) = 127 := by rw [ws_get_eq buf (pos + 1) (by omega) (by omega), hb1]
  have hhi_ge : ws_checked_get_u32be_typed buf (pos + 2) ≥ 2147483648 := by
    unfold ws_checked_get_u32be_typed
    have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) (pos + 2) 4 = true :=
      (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, by omega, by omega, by omega, by omega⟩
    simp only [hsp, ↓reduceDIte]
    have g2 : ws_checked_get_u8_typed buf (pos + 2) = aU8VecRefTyped buf (pos + 2) := ws_get_eq buf (pos + 2) (by omega) (by omega)
    have b3 := ws_get_bounds buf (pos + 2 + 1); have b4 := ws_get_bounds buf (pos + 2 + 2)
    have b5 := ws_get_bounds buf (pos + 2 + 3); rw [g2]; omega
  unfold ws_checked_ws_read_frame_hdr_typed
  have hnorm : ws_checked_ws_rsv_valid_p_typed (Int.fmod (Int.fdiv 130 16) 8) 0 = true := by decide
  have hop2 : ws_checked_ws_opcode_valid_p_typed 2 = true := by decide
  simp only [hc1, hc2, Bool.false_eq_true, show ¬ (endv - pos < 2) by omega, hg0, hg1, hnorm,
             show Int.fmod (130 : Int) 16 = 2 by decide, hop2, show Int.fmod (127 : Int) 128 = 127 by decide,
             show ¬ ((127 : Int) ≥ 128) by decide, show ¬ ((2 : Int) ≥ 8) by decide,
             show ¬ ((127 : Int) < 126) by decide, show ¬ ((127 : Int) = 126) by decide,
             decide_false, Bool.not_true, Bool.false_and, Bool.and_false, Bool.false_or, ↓reduceDIte,
             show ¬ (endv - pos < 2 + 8 + 0) by omega, hhi_ge]
  exact ⟨trivial, trivial⟩

theorem ws_hdr_rejects_oversize_and_trunc (buf : List Int) (pos endv maxp : Int) (reqm rejm : Bool) :
    ((pos < 0 ∨ endv < 0 ∨ pos > endv ∨ endv > aU8VecLenTyped buf ∨ endv - pos < 2) ∧ 0 ≤ maxp ∧ maxp ≤ 4294967295 →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -1) ∧
    ((maxp < 0 ∨ maxp > 4294967295) →
      match ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm 0 maxp with
      | .ws_checked_wshdrres _ _ _ _ _ _ _ nx err => nx = -1 ∧ err = -9) := by
  refine ⟨fun ⟨hbad, hmp0, hmp1⟩ => ?_, fun hbad => ?_⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc1, Bool.false_eq_true, ↓reduceDIte]
    by_cases hpe : (((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) || decide (endv > aU8VecLenTyped buf)) = true
    · simp only [hpe, ↓reduceDIte]; exact ⟨trivial, trivial⟩
    · simp only [hpe, Bool.false_eq_true, ↓reduceDIte]
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hpe
      simp only [show endv - pos < 2 by omega, ↓reduceDIte]; exact ⟨trivial, trivial⟩
  · unfold ws_checked_ws_read_frame_hdr_typed
    have hc1 : (decide (maxp < 0) || decide (maxp > 4294967295)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact hbad
    simp only [hc1, ↓reduceDIte]; exact ⟨trivial, trivial⟩

/-! ## Section 3: Canonical Frame Header Encode-Decode Roundtrip -/

private theorem write_mask_key_props (xs : List Int) (wp : Int) (masked : Bool) (k0 k1 k2 k3 : Int)
    (hwp0 : 0 ≤ wp) (hfit : masked = true → wp + 4 ≤ aU8VecLenTyped xs)
    (hk : masked = true → 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255) :
    let w := ws_checked_write_mask_key_typed xs wp masked k0 k1 k2 k3
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + (if masked then 4 else 0) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    (masked = true →
      aU8VecRefTyped w wp = k0 ∧ aU8VecRefTyped w (wp + 1) = k1 ∧
      aU8VecRefTyped w (wp + 2) = k2 ∧ aU8VecRefTyped w (wp + 3) = k3) := by
  dsimp only
  cases masked with
  | false =>
    unfold ws_checked_write_mask_key_typed; simp
  | true =>
    have hf := hfit rfl; have hkb := hk rfl
    have hw : ws_checked_write_mask_key_typed xs wp true k0 k1 k2 k3 =
        aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp k0) (wp + 1) k1) (wp + 2) k2) (wp + 3) k3 := by
      unfold ws_checked_write_mask_key_typed; simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      rw [ws_put_eq xs wp k0 hwp0 (by omega) hkb.1 hkb.2.1,
          ws_put_eq _ (wp + 1) k1 (by omega) (by rw [u8Len_set]; omega) hkb.2.2.1 hkb.2.2.2.1,
          ws_put_eq _ (wp + 2) k2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) hkb.2.2.2.2.1 hkb.2.2.2.2.2.1,
          ws_put_eq _ (wp + 3) k3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) hkb.2.2.2.2.2.2.1 hkb.2.2.2.2.2.2.2]
    rw [hw]
    refine ⟨by rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set], fun j hj ho => ?_, fun _ => ?_⟩
    · simp only [↓reduceIte] at ho
      rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
          u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
    · refine ⟨?_, ?_, ?_, ?_⟩
      · rw [u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega), u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
            u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega), u8Ref_set_same xs wp k0 hwp0 (by omega) hkb.1 hkb.2.1]
      · rw [u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega), u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
            u8Ref_set_same _ (wp + 1) k1 (by omega) (by rw [u8Len_set]; omega) hkb.2.2.1 hkb.2.2.2.1]
      · rw [u8Ref_set_ne _ _ _ _ (by omega) (by omega) (by omega),
            u8Ref_set_same _ (wp + 2) k2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) hkb.2.2.2.2.1 hkb.2.2.2.2.2.1]
      · rw [u8Ref_set_same _ (wp + 3) k3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) hkb.2.2.2.2.2.2.1 hkb.2.2.2.2.2.2.2]

theorem ws_hdr_roundtrip (out : List Int) (wp endv rsv op plen k0 k1 k2 k3 arsv maxp : Int)
    (fin masked : Bool)
    (hop : ws_checked_ws_opcode_valid_p_typed op = true)
    (hrsv : ws_checked_ws_rsv_valid_p_typed rsv arsv = true)
    (hctrl : op ≥ 8 → fin = true ∧ plen ≤ 125)
    (hplen : 0 ≤ plen ∧ plen ≤ maxp ∧ maxp ≤ 4294967295)
    (hk : masked = true → 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255)
    (hwp0 : 0 ≤ wp) (hfit : wp + ws_checked_ws_hdr_wire_size_typed plen masked ≤ endv)
    (hend : endv ≤ aU8VecLenTyped out) :
    let hlen := ws_checked_ws_hdr_wire_size_typed plen masked
    let w := ws_checked_ws_write_frame_hdr_typed out wp fin rsv op masked plen k0 k1 k2 k3
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + hlen ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    ws_checked_ws_read_frame_hdr_typed w wp endv masked (!masked) arsv maxp =
      WsCheckedWshdrres.ws_checked_wshdrres fin rsv op masked plen
        (if masked then wp + hlen - 4 else -1) hlen (wp + hlen) 0 := by
  dsimp only
  have hrsv_b := (ws_rsv_rejection_exact rsv arsv).2.1 hrsv
  have hop_v := (ws_opcode_allowlist_exact op).1.1 hop
  have hhlen_pos : 2 ≤ ws_checked_ws_hdr_wire_size_typed plen masked ∧ ws_checked_ws_hdr_wire_size_typed plen masked ≤ 14 := by
    have hs := ws_hdr_wire_size_exact plen masked
    by_cases h1 : plen < 126
    · rw [hs.2.1 ⟨hplen.1, h1⟩]; cases masked <;> simp
    · by_cases h2 : plen < 65536
      · rw [hs.2.2.1 ⟨by omega, h2⟩]; cases masked <;> simp
      · rw [hs.2.2.2 ⟨by omega, by omega⟩]; cases masked <;> simp
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped out) wp (ws_checked_ws_hdr_wire_size_typed plen masked) = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg out, hwp0, by omega, by omega, by omega⟩
  have hctrl_f : (decide (op ≥ 8) && (!fin || decide (plen > 125))) = false := by
    by_cases ho : op ≥ 8
    · have ⟨hf, hl⟩ := hctrl ho; simp [ho, hf, show ¬ (plen > 125) by omega]
    · simp [ho]
  have hk_f : (masked && (((((((decide (k0 < 0) || decide (k0 > 255)) || decide (k1 < 0)) || decide (k1 > 255)) ||
                             decide (k2 < 0)) || decide (k2 > 255)) || decide (k3 < 0)) || decide (k3 > 255))) = false := by
    cases masked with
    | false => rfl
    | true =>
      have hkb := hk rfl
      simp only [Bool.true_and, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  let b0 := (if _ : fin = true then 128 else 0) + rsv * 16 + op
  have hb0_b : 0 ≤ b0 ∧ b0 ≤ 255 := by dsimp only [b0]; cases fin <;> simp <;> omega
  have hb0_fin : decide (b0 ≥ 128) = fin := by dsimp only [b0]; cases fin <;> simp <;> omega
  have hb0_rsv : Int.fmod (Int.fdiv b0 16) 8 = rsv := by
    dsimp only [b0]; rw [fdiv_pos_eq _ 16 (by omega), fmod_pos_eq _ 8 (by omega)]; cases fin <;> simp <;> omega
  have hb0_op : Int.fmod b0 16 = op := by
    dsimp only [b0]; rw [fmod_pos_eq _ 16 (by omega)]; cases fin <;> simp <;> omega
  have hmp_f : (decide (maxp < 0) || decide (maxp > 4294967295)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hpe_f : (((decide (wp < 0) || decide (endv < 0)) || decide (wp > endv)) || decide (endv > aU8VecLenTyped out)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hmk_f : ((masked && !masked) || ((!masked) && masked)) = false := by cases masked <;> decide
  by_cases h126 : plen < 126
  · have hsz : ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 6 else 2 :=
      (ws_hdr_wire_size_exact plen masked).2.1 ⟨hplen.1, h126⟩
    have hfit' : wp + (if masked then 6 else 2) ≤ endv := by rwa [hsz] at hfit
    let b1 := (if _ : masked = true then 128 else 0) + plen
    have hb1_b : 0 ≤ b1 ∧ b1 ≤ 255 := by dsimp only [b1]; cases masked <;> simp <;> omega
    let o0 := aU8VecSetTyped out wp b0
    let o1 := aU8VecSetTyped o0 (wp + 1) b1
    let w := ws_checked_write_mask_key_typed o1 (wp + 2) masked k0 k1 k2 k3
    have hwr : ws_checked_ws_write_frame_hdr_typed out wp fin rsv op masked plen k0 k1 k2 k3 = w := by
      unfold ws_checked_ws_write_frame_hdr_typed
      simp only [show ¬ (ws_checked_ws_hdr_wire_size_typed plen masked = 0) by omega,
                 hop, show ¬ (rsv < 0) by omega, show ¬ (rsv > 7) by omega,
                 hctrl_f, hk_f, hsp, Bool.not_true, Bool.false_eq_true, h126, ↓reduceDIte]
      rw [ws_put_eq out wp b0 hwp0 (by omega) hb0_b.1 hb0_b.2,
          ws_put_eq o0 (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) hb1_b.1 hb1_b.2]
    rw [hwr]
    have pm := write_mask_key_props o1 (wp + 2) masked k0 k1 k2 k3 (by omega)
      (fun hm => by rw [u8Len_set, u8Len_set]; simp [hm] at hfit'; omega) hk
    have hlen : aU8VecLenTyped w = aU8VecLenTyped out := by rw [pm.1, u8Len_set, u8Len_set]
    refine ⟨hlen, fun j hj ho => ?_, ?_⟩
    · have ho' : j < wp + 2 ∨ wp + 2 + (if masked then 4 else 0) ≤ j := by
        rw [hsz] at ho; cases masked <;> simp at ho ⊢ <;> omega
      rw [pm.2.1 j hj ho', u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
    · unfold ws_checked_ws_read_frame_hdr_typed
      have g0 : ws_checked_get_u8_typed w wp = b0 := by
        rw [ws_get_eq w wp hwp0 (by rw [hlen]; omega), pm.2.1 wp hwp0 (Or.inl (by omega)),
            u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega), u8Ref_set_same out wp b0 hwp0 (by omega) hb0_b.1 hb0_b.2]
      have g1 : ws_checked_get_u8_typed w (wp + 1) = b1 := by
        rw [ws_get_eq w (wp + 1) (by omega) (by rw [hlen]; omega), pm.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
            u8Ref_set_same o0 (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) hb1_b.1 hb1_b.2]
      have hb1_m : decide (b1 ≥ 128) = masked := by dsimp only [b1]; cases masked <;> simp <;> omega
      have hb1_l : Int.fmod b1 128 = plen := by dsimp only [b1]; rw [fmod_pos_eq _ 128 (by omega)]; cases masked <;> simp <;> omega
      have hcf0 : (decide (op ≥ 8) && !fin) = false := by
        by_cases ho : op ≥ 8
        · simp [ho, (hctrl ho).1]
        · simp [ho]
      have hcl0 : (decide (op ≥ 8) && decide (plen > 125)) = false := by
        by_cases ho : op ≥ 8
        · simp [ho]; omega
        · simp [ho]
      simp only [hlen, hmp_f, hpe_f, Bool.false_eq_true, show ¬ (endv - wp < 2) by omega,
                 g0, g1, hb0_fin, hb0_rsv, hb0_op, hb1_m, hb1_l, hrsv, hop, hmk_f, hcf0, hcl0,
                 show ¬ (plen = 126) by omega, show ¬ (plen = 127) by omega, h126,
                 show ¬ (plen > maxp) by omega, Bool.not_true, ↓reduceDIte]
      have heq_sz : 2 + (0 : Int) + (if _ : masked = true then 4 else 0) = ws_checked_ws_hdr_wire_size_typed plen masked := by
        rw [hsz]; cases masked <;> simp
      simp only [heq_sz, show ¬ (endv - wp < ws_checked_ws_hdr_wire_size_typed plen masked) by omega, ↓reduceDIte]
      cases masked <;> simp only [hsz, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
      congr 1; omega
  · by_cases h65 : plen < 65536
    · have hsz : ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 8 else 4 :=
        (ws_hdr_wire_size_exact plen masked).2.2.1 ⟨by omega, h65⟩
      have hfit' : wp + (if masked then 8 else 4) ≤ endv := by rwa [hsz] at hfit
      let b1 : Int := (if _ : masked = true then 128 else 0) + 126
      have hb1_b : 0 ≤ b1 ∧ b1 ≤ 255 := by dsimp only [b1]; cases masked <;> simp
      let o0 := aU8VecSetTyped out wp b0
      let o1 := aU8VecSetTyped o0 (wp + 1) b1
      let o2 := ws_checked_put_u16be_typed o1 (wp + 2) plen
      let w := ws_checked_write_mask_key_typed o2 (wp + 4) masked k0 k1 k2 k3
      have hwr : ws_checked_ws_write_frame_hdr_typed out wp fin rsv op masked plen k0 k1 k2 k3 = w := by
        unfold ws_checked_ws_write_frame_hdr_typed
        simp only [show ¬ (ws_checked_ws_hdr_wire_size_typed plen masked = 0) by omega,
                   hop, show ¬ (rsv < 0) by omega, show ¬ (rsv > 7) by omega,
                   hctrl_f, hk_f, hsp, Bool.not_true, Bool.false_eq_true, h126, h65, ↓reduceDIte]
        rw [ws_put_eq out wp b0 hwp0 (by omega) hb0_b.1 hb0_b.2,
            ws_put_eq o0 (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) hb1_b.1 hb1_b.2]
      rw [hwr]
      have p2 := ws_put_u16be_props o1 (wp + 2) plen hplen.1 (by omega) (by omega)
        (by rw [u8Len_set, u8Len_set]; cases masked <;> simp at hfit' <;> omega)
      have hl2 : aU8VecLenTyped o2 = aU8VecLenTyped out := by rw [show aU8VecLenTyped o2 = aU8VecLenTyped o1 from p2.1, u8Len_set, u8Len_set]
      have pm := write_mask_key_props o2 (wp + 4) masked k0 k1 k2 k3 (by omega)
        (fun hm => by rw [hl2]; simp [hm] at hfit'; omega) hk
      have hlen : aU8VecLenTyped w = aU8VecLenTyped out := (pm.1).trans hl2
      refine ⟨hlen, fun j hj ho => ?_, ?_⟩
      · have ho' : j < wp + 4 ∨ wp + 4 + (if masked then 4 else 0) ≤ j := by
          rw [hsz] at ho; cases masked <;> simp at ho ⊢ <;> omega
        exact (pm.2.1 j hj ho').trans <| (p2.2.1 j hj (by rw [hsz] at ho; cases masked <;> simp at ho <;> omega)).trans <|
          (u8Ref_set_ne _ _ _ _ (by omega) hj (by omega)).trans (u8Ref_set_ne _ _ _ _ hwp0 hj (by omega))
      · unfold ws_checked_ws_read_frame_hdr_typed
        have g0 : ws_checked_get_u8_typed w wp = b0 := by
          rw [ws_get_eq w wp hwp0 (by rw [hlen]; omega), pm.2.1 wp hwp0 (Or.inl (by omega)),
              p2.2.1 wp hwp0 (Or.inl (by omega)), u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega),
              u8Ref_set_same out wp b0 hwp0 (by omega) hb0_b.1 hb0_b.2]
        have g1 : ws_checked_get_u8_typed w (wp + 1) = b1 := by
          rw [ws_get_eq w (wp + 1) (by omega) (by rw [hlen]; omega), pm.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
              p2.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
              u8Ref_set_same o0 (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) hb1_b.1 hb1_b.2]
        have gv : ws_checked_get_u16be_typed w (wp + 2) = plen := by
          have g2 : ws_checked_get_u16be_typed o2 (wp + 2) = plen := p2.2.2
          rw [← g2]; unfold ws_checked_get_u16be_typed
          have hr0 : aU8VecRefTyped w (wp + 2) = aU8VecRefTyped o2 (wp + 2) := pm.2.1 (wp + 2) (by omega) (Or.inl (by omega))
          have hr1 : aU8VecRefTyped w (wp + 2 + 1) = aU8VecRefTyped o2 (wp + 2 + 1) := pm.2.1 (wp + 2 + 1) (by omega) (Or.inl (by omega))
          simp only [hlen, hl2, ws_get_eq w (wp + 2) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 2 + 1) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o2 (wp + 2) (by omega) (by rw [hl2]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o2 (wp + 2 + 1) (by omega) (by rw [hl2]; cases masked <;> simp at hfit' <;> omega), hr0, hr1]
        have hb1_m : decide (b1 ≥ 128) = masked := by dsimp only [b1]; cases masked <;> simp
        have hb1_l : Int.fmod b1 128 = 126 := by dsimp only [b1]; rw [fmod_pos_eq _ 128 (by omega)]; cases masked <;> decide
        have hop_lt8 : ¬ (op ≥ 8) := by intro ho; have := (hctrl ho).2; omega
        simp only [hlen, hmp_f, hpe_f, Bool.false_eq_true, show ¬ (endv - wp < 2) by omega,
                   g0, g1, hb0_fin, hb0_rsv, hb0_op, hb1_m, hb1_l, hrsv, hop, hmk_f,
                   hop_lt8, decide_false, Bool.false_and, show ¬ ((126 : Int) < 126) by decide,
                   gv, show ¬ (plen < 126) by omega, show ¬ (plen > maxp) by omega, Bool.not_true, ↓reduceDIte]
        have heq_sz : 2 + (2 : Int) + (if _ : masked = true then 4 else 0) = ws_checked_ws_hdr_wire_size_typed plen masked := by
          rw [hsz]; cases masked <;> simp
        simp only [heq_sz, show ¬ (endv - wp < ws_checked_ws_hdr_wire_size_typed plen masked) by omega, ↓reduceDIte]
        cases masked <;> simp only [hsz, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        congr 1; omega
    · have hsz : ws_checked_ws_hdr_wire_size_typed plen masked = if masked then 14 else 10 :=
        (ws_hdr_wire_size_exact plen masked).2.2.2 ⟨by omega, by omega⟩
      have hfit' : wp + (if masked then 14 else 10) ≤ endv := by rwa [hsz] at hfit
      let b1 : Int := (if _ : masked = true then 128 else 0) + 127
      have hb1_b : 0 ≤ b1 ∧ b1 ≤ 255 := by dsimp only [b1]; cases masked <;> simp
      let o0 := aU8VecSetTyped out wp b0
      let o1 := aU8VecSetTyped o0 (wp + 1) b1
      let o2 := ws_checked_put_u32be_typed o1 (wp + 2) 0
      let o3 := ws_checked_put_u32be_typed o2 (wp + 6) plen
      let w := ws_checked_write_mask_key_typed o3 (wp + 10) masked k0 k1 k2 k3
      have hwr : ws_checked_ws_write_frame_hdr_typed out wp fin rsv op masked plen k0 k1 k2 k3 = w := by
        unfold ws_checked_ws_write_frame_hdr_typed
        simp only [show ¬ (ws_checked_ws_hdr_wire_size_typed plen masked = 0) by omega,
                   hop, show ¬ (rsv < 0) by omega, show ¬ (rsv > 7) by omega,
                   hctrl_f, hk_f, hsp, Bool.not_true, Bool.false_eq_true, h126, h65, ↓reduceDIte]
        rw [ws_put_eq out wp b0 hwp0 (by omega) hb0_b.1 hb0_b.2,
            ws_put_eq o0 (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) hb1_b.1 hb1_b.2]
      rw [hwr]
      have p2 := ws_put_u32be_props o1 (wp + 2) 0 (by omega) (by omega) (by omega)
        (by rw [u8Len_set, u8Len_set]; cases masked <;> simp at hfit' <;> omega)
      have hl2 : aU8VecLenTyped o2 = aU8VecLenTyped out := by rw [show aU8VecLenTyped o2 = aU8VecLenTyped o1 from p2.1, u8Len_set, u8Len_set]
      have p3 := ws_put_u32be_props o2 (wp + 6) plen hplen.1 (by omega) (by omega)
        (by rw [hl2]; cases masked <;> simp at hfit' <;> omega)
      have hl3 : aU8VecLenTyped o3 = aU8VecLenTyped out := (p3.1).trans hl2
      have pm := write_mask_key_props o3 (wp + 10) masked k0 k1 k2 k3 (by omega)
        (fun hm => by rw [hl3]; simp [hm] at hfit'; omega) hk
      have hlen : aU8VecLenTyped w = aU8VecLenTyped out := (pm.1).trans hl3
      refine ⟨hlen, fun j hj ho => ?_, ?_⟩
      · have ho' : j < wp + 10 ∨ wp + 10 + (if masked then 4 else 0) ≤ j := by
          rw [hsz] at ho; cases masked <;> simp at ho ⊢ <;> omega
        exact (pm.2.1 j hj ho').trans <| (p3.2.1 j hj (by rw [hsz] at ho; cases masked <;> simp at ho <;> omega)).trans <|
          (p2.2.1 j hj (by rw [hsz] at ho; cases masked <;> simp at ho <;> omega)).trans <|
          (u8Ref_set_ne _ _ _ _ (by omega) hj (by omega)).trans (u8Ref_set_ne _ _ _ _ hwp0 hj (by omega))
      · unfold ws_checked_ws_read_frame_hdr_typed
        have g0 : ws_checked_get_u8_typed w wp = b0 := by
          rw [ws_get_eq w wp hwp0 (by rw [hlen]; omega), pm.2.1 wp hwp0 (Or.inl (by omega)),
              p3.2.1 wp hwp0 (Or.inl (by omega)), p2.2.1 wp hwp0 (Or.inl (by omega)),
              u8Ref_set_ne _ _ _ _ (by omega) hwp0 (by omega), u8Ref_set_same out wp b0 hwp0 (by omega) hb0_b.1 hb0_b.2]
        have g1 : ws_checked_get_u8_typed w (wp + 1) = b1 := by
          rw [ws_get_eq w (wp + 1) (by omega) (by rw [hlen]; omega), pm.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
              p3.2.1 (wp + 1) (by omega) (Or.inl (by omega)), p2.2.1 (wp + 1) (by omega) (Or.inl (by omega)),
              u8Ref_set_same o0 (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) hb1_b.1 hb1_b.2]
        have ghi : ws_checked_get_u32be_typed w (wp + 2) = 0 := by
          have g2 : ws_checked_get_u32be_typed o2 (wp + 2) = 0 := p2.2.2
          rw [← g2]; unfold ws_checked_get_u32be_typed
          have hr : ∀ d, 0 ≤ d → d < 4 → aU8VecRefTyped w (wp + 2 + d) = aU8VecRefTyped o2 (wp + 2 + d) := fun d hd0 hd4 =>
            (pm.2.1 (wp + 2 + d) (by omega) (Or.inl (by omega))).trans (p3.2.1 (wp + 2 + d) (by omega) (Or.inl (by omega)))
          simp only [hlen, hl2,
                     ws_get_eq w (wp + 2) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 2 + 1) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 2 + 2) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 2 + 3) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o2 (wp + 2) (by omega) (by rw [hl2]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o2 (wp + 2 + 1) (by omega) (by rw [hl2]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o2 (wp + 2 + 2) (by omega) (by rw [hl2]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o2 (wp + 2 + 3) (by omega) (by rw [hl2]; cases masked <;> simp at hfit' <;> omega),
                     show aU8VecRefTyped w (wp + 2) = aU8VecRefTyped o2 (wp + 2) by simpa using hr 0 (by omega) (by omega),
                     hr 1 (by omega) (by omega), hr 2 (by omega) (by omega), hr 3 (by omega) (by omega)]
        have glo : ws_checked_get_u32be_typed w (wp + 6) = plen := by
          have g3 : ws_checked_get_u32be_typed o3 (wp + 6) = plen := p3.2.2
          rw [← g3]; unfold ws_checked_get_u32be_typed
          have hr : ∀ d, 0 ≤ d → d < 4 → aU8VecRefTyped w (wp + 6 + d) = aU8VecRefTyped o3 (wp + 6 + d) := fun d hd0 hd4 =>
            pm.2.1 (wp + 6 + d) (by omega) (Or.inl (by omega))
          simp only [hlen, hl3,
                     ws_get_eq w (wp + 6) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 6 + 1) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 6 + 2) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq w (wp + 6 + 3) (by omega) (by rw [hlen]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o3 (wp + 6) (by omega) (by rw [hl3]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o3 (wp + 6 + 1) (by omega) (by rw [hl3]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o3 (wp + 6 + 2) (by omega) (by rw [hl3]; cases masked <;> simp at hfit' <;> omega),
                     ws_get_eq o3 (wp + 6 + 3) (by omega) (by rw [hl3]; cases masked <;> simp at hfit' <;> omega),
                     show aU8VecRefTyped w (wp + 6) = aU8VecRefTyped o3 (wp + 6) by simpa using hr 0 (by omega) (by omega),
                     hr 1 (by omega) (by omega), hr 2 (by omega) (by omega), hr 3 (by omega) (by omega)]
        have hb1_m : decide (b1 ≥ 128) = masked := by dsimp only [b1]; cases masked <;> simp
        have hb1_l : Int.fmod b1 128 = 127 := by dsimp only [b1]; rw [fmod_pos_eq _ 128 (by omega)]; cases masked <;> decide
        have hop_lt8 : ¬ (op ≥ 8) := by intro ho; have := (hctrl ho).2; omega
        simp only [hlen, hmp_f, hpe_f, Bool.false_eq_true, show ¬ (endv - wp < 2) by omega,
                   g0, g1, hb0_fin, hb0_rsv, hb0_op, hb1_m, hb1_l, hrsv, hop, hmk_f,
                   hop_lt8, decide_false, Bool.false_and, show ¬ ((127 : Int) < 126) by decide,
                   show ¬ ((127 : Int) = 126) by decide, ghi, glo,
                   show ¬ ((0 : Int) ≥ 2147483648) by decide,
                   h65, decide_true, decide_false, Bool.true_and,
                   show (decide ((0 : Int) > 0) || decide (plen > maxp)) = false by
                     simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega,
                   Bool.not_true, ↓reduceDIte]
        have heq_sz : 2 + (8 : Int) + (if _ : masked = true then 4 else 0) = ws_checked_ws_hdr_wire_size_typed plen masked := by
          rw [hsz]; cases masked <;> simp
        simp only [heq_sz, show ¬ (endv - wp < ws_checked_ws_hdr_wire_size_typed plen masked) by omega, ↓reduceDIte]
        cases masked <;> simp only [hsz, Bool.false_eq_true, ↓reduceDIte, ↓reduceIte]
        congr 1; omega

/-! ## Section 3b: Result-Returning Checked Frame Header Emitter -/

theorem ws_emit_frame_hdr_checked_sound (fin masked : Bool) (rsv op plen k0 k1 k2 k3 arsv maxp : Int) :
    ((ws_checked_ws_opcode_valid_p_typed op = true ∧
      0 ≤ rsv ∧ rsv ≤ 7 ∧ ws_checked_ws_rsv_valid_p_typed rsv arsv = true ∧
      0 ≤ plen ∧ plen ≤ maxp ∧ maxp ≤ 4294967295 ∧
      (op ≥ 8 → fin = true ∧ plen ≤ 125) ∧
      (masked = true → 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255)) →
      ∃ out,
        ws_checked_ws_emit_frame_hdr_checked_typed fin rsv op masked plen k0 k1 k2 k3 = ResultResult.result_ok out ∧
        aU8VecLenTyped out = ws_checked_ws_hdr_wire_size_typed plen masked ∧
        ws_checked_ws_read_frame_hdr_typed out 0 (aU8VecLenTyped out) masked (!masked) arsv maxp =
          WsCheckedWshdrres.ws_checked_wshdrres fin rsv op masked plen
            (if masked then ws_checked_ws_hdr_wire_size_typed plen masked - 4 else -1)
            (ws_checked_ws_hdr_wire_size_typed plen masked)
            (ws_checked_ws_hdr_wire_size_typed plen masked) 0) ∧
    ((ws_checked_ws_opcode_valid_p_typed op = false ∨ rsv < 0 ∨ rsv > 7 ∨ plen < 0 ∨ plen > 4294967295 ∨
      (op ≥ 8 ∧ (fin = false ∨ plen > 125))) →
      ∃ msg, ws_checked_ws_emit_frame_hdr_checked_typed fin rsv op masked plen k0 k1 k2 k3 = ResultResult.result_err msg) := by
  refine ⟨fun ⟨hop, hr0, hr7, hrsv, hp0, hpm, hmp, hctrl, hmask⟩ => ?_, fun hbad => ?_⟩
  · have hws := ws_hdr_wire_size_exact plen masked
    have hhl_rng : 2 ≤ ws_checked_ws_hdr_wire_size_typed plen masked ∧
        ws_checked_ws_hdr_wire_size_typed plen masked ≤ 14 := by
      cases masked
      · by_cases h1 : plen < 126
        · have := hws.2.1 ⟨hp0, h1⟩; simp at this; omega
        · by_cases h2 : plen < 65536
          · have := hws.2.2.1 ⟨by omega, h2⟩; simp at this; omega
          · have := hws.2.2.2 ⟨by omega, by omega⟩; simp at this; omega
      · by_cases h1 : plen < 126
        · have := hws.2.1 ⟨hp0, h1⟩; simp at this; omega
        · by_cases h2 : plen < 65536
          · have := hws.2.2.1 ⟨by omega, h2⟩; simp at this; omega
          · have := hws.2.2.2 ⟨by omega, by omega⟩; simp at this; omega
    let hlen := ws_checked_ws_hdr_wire_size_typed plen masked
    let zbuf := aU8VecMakeTyped hlen 0
    have hlz : aU8VecLenTyped zbuf = hlen := u8Len_make hlen 0 (by omega)
    have hrt := ws_hdr_roundtrip zbuf 0 hlen rsv op plen k0 k1 k2 k3 arsv maxp fin masked
      hop hrsv hctrl ⟨hp0, hpm, hmp⟩ hmask (by omega) (by omega) (by rw [hlz]; omega)
    have hfail_ctrl : (decide (op ≥ 8) && ((!fin) || decide (plen > 125))) = false := by
      cases hge : decide (op ≥ 8) with
      | false => rfl
      | true =>
        have hge' : op ≥ 8 := of_decide_eq_true hge
        have ⟨hf, hpl⟩ := hctrl hge'
        rw [hf]; simp only [Bool.true_and, Bool.not_true, Bool.false_or, decide_eq_false_iff_not]; omega
    have hfail_mask : (masked && (((((((decide (k0 < 0) || decide (k0 > 255)) || decide (k1 < 0)) || decide (k1 > 255)) || decide (k2 < 0)) || decide (k2 > 255)) || decide (k3 < 0)) || decide (k3 > 255))) = false := by
      cases masked with
      | false => rfl
      | true =>
        have hk := hmask rfl
        simp only [Bool.true_and, Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    refine ⟨ws_checked_ws_write_frame_hdr_typed zbuf 0 fin rsv op masked plen k0 k1 k2 k3, ?_, ?_, ?_⟩
    · unfold ws_checked_ws_emit_frame_hdr_checked_typed
      dsimp only [hlen, zbuf] at hhl_rng ⊢
      simp only [show ¬ (ws_checked_ws_hdr_wire_size_typed plen masked < 2) by omega,
                 show ¬ (ws_checked_ws_hdr_wire_size_typed plen masked > 14) by omega,
                 hop, Bool.not_true, Bool.false_eq_true, show ¬ (rsv < 0) by omega, show ¬ (rsv > 7) by omega,
                 hfail_ctrl, hfail_mask, ↓reduceDIte]
    · exact hrt.1.trans hlz
    · rw [hrt.1, hlz]
      simpa only [Int.zero_add] using hrt.2.2
  · unfold ws_checked_ws_emit_frame_hdr_checked_typed
    have hws := ws_hdr_wire_size_exact plen masked
    have hbad_cond : (let hlen := ws_checked_ws_hdr_wire_size_typed plen masked
        if _h : hlen < 2 then true
        else if _h : hlen > 14 then true
        else if _h : (!ws_checked_ws_opcode_valid_p_typed op) = true then true
        else if _h : rsv < 0 then true
        else if _h : rsv > 7 then true
        else if _h : (decide (op ≥ 8) && ((!fin) || decide (plen > 125))) = true then true
        else masked && (((((((decide (k0 < 0) || decide (k0 > 255)) || decide (k1 < 0)) || decide (k1 > 255)) || decide (k2 < 0)) || decide (k2 > 255)) || decide (k3 < 0)) || decide (k3 > 255))) = true := by
      dsimp only
      by_cases h1 : ws_checked_ws_hdr_wire_size_typed plen masked < 2
      · simp only [h1, ↓reduceDIte]
      · simp only [h1, ↓reduceDIte]
        by_cases h2 : ws_checked_ws_hdr_wire_size_typed plen masked > 14
        · simp only [h2, ↓reduceDIte]
        · simp only [h2, ↓reduceDIte]
          by_cases h3 : (!ws_checked_ws_opcode_valid_p_typed op) = true
          · simp only [h3, ↓reduceDIte]
          · simp only [h3, Bool.false_eq_true, ↓reduceDIte]
            by_cases h4 : rsv < 0
            · simp only [h4, ↓reduceDIte]
            · simp only [h4, ↓reduceDIte]
              by_cases h5 : rsv > 7
              · simp only [h5, ↓reduceDIte]
              · simp only [h5, ↓reduceDIte]
                rcases hbad with hop | hr0 | hr7 | hp0 | hp1 | ⟨hop8, hcf⟩
                · have := not_bang_eq_true h3; rw [this] at hop; cases hop
                · omega
                · omega
                · have := hws.1 (Or.inl hp0); omega
                · have := hws.1 (Or.inr hp1); omega
                · have hc : (decide (op ≥ 8) && ((!fin) || decide (plen > 125))) = true := by
                    simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]
                    exact ⟨hop8, match hcf with | Or.inl hf => Or.inl (by simp [hf]) | Or.inr hp => Or.inr hp⟩
                  simp only [hc, ↓reduceDIte]
    dsimp only at hbad_cond ⊢
    simp only [hbad_cond, ↓reduceDIte]
    exact ⟨_, rfl⟩

/-! ## Section 4: RFC 3629 UTF-8 Validator, Close Payload & Complete Frame Validator -/

/-- Independent textbook RFC 3629 Section 4 continuation byte (`0x80..0xBF`). -/
def rfc3629Tail (b : Int) : Prop := 128 ≤ b ∧ b ≤ 191

/-- Independent textbook RFC 3629 Section 4 UTF-8 grammar (zero reference to extracted Alien code). -/
inductive Rfc3629Valid : List Int → Prop where
  | nil : Rfc3629Valid []
  | one {b0 : Int} {rest : List Int} :
      0 ≤ b0 → b0 ≤ 127 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: rest)
  | two {b0 b1 : Int} {rest : List Int} :
      194 ≤ b0 → b0 ≤ 223 → rfc3629Tail b1 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: b1 :: rest)
  | three_e0 {b1 b2 : Int} {rest : List Int} :
      160 ≤ b1 → b1 ≤ 191 → rfc3629Tail b2 →
      Rfc3629Valid rest → Rfc3629Valid (224 :: b1 :: b2 :: rest)
  | three_mid {b0 b1 b2 : Int} {rest : List Int} :
      ((225 ≤ b0 ∧ b0 ≤ 236) ∨ (238 ≤ b0 ∧ b0 ≤ 239)) →
      rfc3629Tail b1 → rfc3629Tail b2 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: b1 :: b2 :: rest)
  | three_ed {b1 b2 : Int} {rest : List Int} :
      128 ≤ b1 → b1 ≤ 159 → rfc3629Tail b2 →
      Rfc3629Valid rest → Rfc3629Valid (237 :: b1 :: b2 :: rest)
  | four_f0 {b1 b2 b3 : Int} {rest : List Int} :
      144 ≤ b1 → b1 ≤ 191 → rfc3629Tail b2 → rfc3629Tail b3 →
      Rfc3629Valid rest → Rfc3629Valid (240 :: b1 :: b2 :: b3 :: rest)
  | four_mid {b0 b1 b2 b3 : Int} {rest : List Int} :
      241 ≤ b0 → b0 ≤ 243 →
      rfc3629Tail b1 → rfc3629Tail b2 → rfc3629Tail b3 →
      Rfc3629Valid rest → Rfc3629Valid (b0 :: b1 :: b2 :: b3 :: rest)
  | four_f4 {b1 b2 b3 : Int} {rest : List Int} :
      128 ≤ b1 → b1 ≤ 143 → rfc3629Tail b2 → rfc3629Tail b3 →
      Rfc3629Valid rest → Rfc3629Valid (244 :: b1 :: b2 :: b3 :: rest)

/-- Pure unmasked RFC 6455 payload byte at `(buf, pos)` with masking phase `idx mod 4`. -/
def wsUnmaskedByte (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) : Int :=
  let raw := if 0 ≤ pos ∧ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0
  if masked then
    let ph := idx.fmod 4
    let kb := if ph = 0 then k0 else if ph = 1 then k1 else if ph = 2 then k2 else k3
    aFxXorInt raw kb
  else raw

/-- Pure unmasked RFC 6455 payload slice of length `n` starting at `(pos, idx)`. -/
def wsUnmaskedSlice (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) : Nat → List Int
  | 0 => []
  | n + 1 => wsUnmaskedByte buf pos idx masked k0 k1 k2 k3 ::
             wsUnmaskedSlice buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 n

private theorem ws_payload_byte_eq_unmasked (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int) :
    ws_checked_ws_payload_byte_typed buf pos idx masked k0 k1 k2 k3 =
      wsUnmaskedByte buf pos idx masked k0 k1 k2 k3 := by
  have hraw : ws_checked_get_u8_typed buf pos =
      (if 0 ≤ pos ∧ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0) := by
    unfold ws_checked_get_u8_typed aU8VecLenTyped aU8VecRefTyped
    by_cases h : 0 ≤ pos ∧ pos < (buf.length : Int)
    · have hc : (decide (pos ≥ 0) && decide (pos < Int.ofNat buf.length)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq, Int.ofNat_eq_natCast]; omega
      simp only [hc, show ¬ (pos < 0) by omega, ↓reduceDIte, ↓reduceIte]
      simp only [h, and_self, ↓reduceIte, List.getD_eq_getElem?_getD]
    · have hc : (decide (pos ≥ 0) && decide (pos < Int.ofNat buf.length)) = false := by
        simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not, Int.ofNat_eq_natCast]; omega
      simp only [hc, Bool.false_eq_true, ↓reduceDIte, h, ↓reduceIte]
  have hkey : ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 =
      (let ph := idx.fmod 4; if ph = 0 then k0 else if ph = 1 then k1 else if ph = 2 then k2 else k3) := by
    unfold ws_checked_ws_mask_key_byte_typed
    dsimp only
    by_cases h0 : idx.fmod 4 = 0
    · simp only [h0, ↓reduceDIte, ↓reduceIte]
    · by_cases h1 : idx.fmod 4 = 1
      · simp only [h0, h1, show ¬ ((1 : Int) = 0) by decide, ↓reduceDIte, ↓reduceIte]
      · by_cases h2 : idx.fmod 4 = 2
        · simp only [h0, h1, h2, show ¬ ((2 : Int) = 0) by decide, show ¬ ((2 : Int) = 1) by decide, ↓reduceDIte, ↓reduceIte]
        · simp only [h0, h1, h2, ↓reduceDIte, ↓reduceIte]
  unfold ws_checked_ws_payload_byte_typed wsUnmaskedByte
  dsimp only; rw [hraw, hkey]
  cases masked <;> simp

private theorem ws_utf8_cont_iff (b : Int) :
    ws_checked_ws_utf8_cont_p_typed b = true ↔ rfc3629Tail b := by
  unfold ws_checked_ws_utf8_cont_p_typed rfc3629Tail
  simp only [Bool.and_eq_true, decide_eq_true_eq]

private theorem rfc3629_inv {x : Int} {xs : List Int} (h : Rfc3629Valid (x :: xs)) :
    (0 ≤ x ∧ x ≤ 127 ∧ Rfc3629Valid xs) ∨
    (∃ b1 rest, xs = b1 :: rest ∧ 194 ≤ x ∧ x ≤ 223 ∧ rfc3629Tail b1 ∧ Rfc3629Valid rest) ∨
    (∃ b1 b2 rest, xs = b1 :: b2 :: rest ∧ x = 224 ∧ 160 ≤ b1 ∧ b1 ≤ 191 ∧ rfc3629Tail b2 ∧ Rfc3629Valid rest) ∨
    (∃ b1 b2 rest, xs = b1 :: b2 :: rest ∧ ((225 ≤ x ∧ x ≤ 236) ∨ (238 ≤ x ∧ x ≤ 239)) ∧ rfc3629Tail b1 ∧ rfc3629Tail b2 ∧ Rfc3629Valid rest) ∨
    (∃ b1 b2 rest, xs = b1 :: b2 :: rest ∧ x = 237 ∧ 128 ≤ b1 ∧ b1 ≤ 159 ∧ rfc3629Tail b2 ∧ Rfc3629Valid rest) ∨
    (∃ b1 b2 b3 rest, xs = b1 :: b2 :: b3 :: rest ∧ x = 240 ∧ 144 ≤ b1 ∧ b1 ≤ 191 ∧ rfc3629Tail b2 ∧ rfc3629Tail b3 ∧ Rfc3629Valid rest) ∨
    (∃ b1 b2 b3 rest, xs = b1 :: b2 :: b3 :: rest ∧ 241 ≤ x ∧ x ≤ 243 ∧ rfc3629Tail b1 ∧ rfc3629Tail b2 ∧ rfc3629Tail b3 ∧ Rfc3629Valid rest) ∨
    (∃ b1 b2 b3 rest, xs = b1 :: b2 :: b3 :: rest ∧ x = 244 ∧ 128 ≤ b1 ∧ b1 ≤ 143 ∧ rfc3629Tail b2 ∧ rfc3629Tail b3 ∧ Rfc3629Valid rest) := by
  cases h with
  | one h0 h1 hr => exact Or.inl ⟨h0, h1, hr⟩
  | two h0 h1 ht hr => exact Or.inr (Or.inl ⟨_, _, rfl, h0, h1, ht, hr⟩)
  | three_e0 h0 h1 ht hr => exact Or.inr (Or.inr (Or.inl ⟨_, _, _, rfl, rfl, h0, h1, ht, hr⟩))
  | three_mid hm ht1 ht2 hr => exact Or.inr (Or.inr (Or.inr (Or.inl ⟨_, _, _, rfl, hm, ht1, ht2, hr⟩)))
  | three_ed h0 h1 ht hr => exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨_, _, _, rfl, rfl, h0, h1, ht, hr⟩))))
  | four_f0 h0 h1 ht2 ht3 hr => exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨_, _, _, _, rfl, rfl, h0, h1, ht2, ht3, hr⟩)))))
  | four_mid h0 h1 ht1 ht2 ht3 hr => exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inl ⟨_, _, _, _, rfl, h0, h1, ht1, ht2, ht3, hr⟩))))))
  | four_f4 h0 h1 ht2 ht3 hr => exact Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr (Or.inr ⟨_, _, _, _, rfl, rfl, h0, h1, ht2, ht3, hr⟩))))))

private theorem utf8_loop_done (buf : List Int) (pos idx : Int) (m : Bool) (k0 k1 k2 k3 rem : Int)
    (h : rem ≥ 0) :
    ws_checked_ws_utf8_valid_loop_typed buf pos pos idx m k0 k1 k2 k3 rem h = true := by
  rw [ws_checked_ws_utf8_valid_loop_typed]; simp

private theorem utf8_loop_step_zero (buf : List Int) (pos endv idx : Int) (m : Bool) (k0 k1 k2 k3 rem : Int)
    (h : rem ≥ 0) (hne : pos ≠ endv) (hr : rem > 0) (h0 : 0 ≤ pos) (h1 : pos ≤ endv)
    (h2 : pos < aU8VecLenTyped buf) (hs : ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3 ≤ 0) :
    ws_checked_ws_utf8_valid_loop_typed buf pos endv idx m k0 k1 k2 k3 rem h = false := by
  rw [ws_checked_ws_utf8_valid_loop_typed]
  have hc : ((decide (pos < 0) || decide (pos > endv)) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hne, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true, hs, ↓reduceDIte]

private theorem utf8_loop_step_pos (buf : List Int) (pos endv idx : Int) (m : Bool) (k0 k1 k2 k3 rem : Int)
    (h : rem ≥ 0) (hne : pos ≠ endv) (hr : rem > 0) (h0 : 0 ≤ pos) (h1 : pos ≤ endv)
    (h2 : pos < aU8VecLenTyped buf) (hs : ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3 > 0) :
    ws_checked_ws_utf8_valid_loop_typed buf pos endv idx m k0 k1 k2 k3 rem h =
      ws_checked_ws_utf8_valid_loop_typed buf (pos + ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3)
        endv (idx + ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3) m k0 k1 k2 k3 (rem - 1) (by omega) := by
  rw [ws_checked_ws_utf8_valid_loop_typed]
  have hc : ((decide (pos < 0) || decide (pos > endv)) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hne, show ¬ (rem ≤ 0) by omega, hc, Bool.false_eq_true, show ¬ (ws_checked_ws_utf8_step_typed buf pos endv idx m k0 k1 k2 k3 ≤ 0) by omega, ↓reduceDIte]

/-- Universal equivalence between the extracted Alien UTF-8 validator (unmasked or masked at any
    phase `0..3`, including `U+0000`) and the independent textbook RFC 3629 Section 4 grammar `Rfc3629Valid`. -/
theorem ws_utf8_valid_iff_rfc3629 :
    (∀ (buf : List Int) (pos endv idx rem : Int) (masked : Bool) (k0 k1 k2 k3 : Int) (hrem : rem ≥ 0),
      0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf → endv - pos ≤ rem →
      (ws_checked_ws_utf8_valid_loop_typed buf pos endv idx masked k0 k1 k2 k3 rem hrem = true ↔
        Rfc3629Valid (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 (endv - pos).toNat))) ∧
    (∀ (buf : List Int) (pos n : Int),
      ws_checked_ws_utf8_valid_p_typed buf pos n = true ↔
        0 ≤ pos ∧ 0 ≤ n ∧ pos + n ≤ aU8VecLenTyped buf ∧
        Rfc3629Valid (wsUnmaskedSlice buf pos 0 false 0 0 0 0 n.toNat)) := by
  have utf8_step_spec : ∀ (buf : List Int) (pos idx : Int) (masked : Bool) (k0 k1 k2 k3 : Int)
      (n : Nat) (_hn : 0 < n),
      let endv := pos + (n : Int)
      let sl := wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n
      let s := ws_checked_ws_utf8_step_typed buf pos endv idx masked k0 k1 k2 k3
      (s > 0 → (s = 1 ∨ s = 2 ∨ s = 3 ∨ s = 4) ∧ s ≤ (n : Int) ∧
        (Rfc3629Valid sl ↔ Rfc3629Valid (wsUnmaskedSlice buf (pos + s) (idx + s) masked k0 k1 k2 k3 (n - s.toNat)))) ∧
      (s ≤ 0 → ¬ Rfc3629Valid sl) := by
    intro buf pos idx masked k0 k1 k2 k3 n hn
    dsimp only
    unfold ws_checked_ws_utf8_step_typed
    dsimp only
    rw [ws_payload_byte_eq_unmasked]
    generalize hb0 : wsUnmaskedByte buf pos idx masked k0 k1 k2 k3 = b0
    have hsl1 : wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n =
        b0 :: wsUnmaskedSlice buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 (n - 1) := by
      cases n with
      | zero => omega
      | succ m => simp only [wsUnmaskedSlice, Nat.add_sub_cancel, hb0]
    by_cases h1 : (decide (b0 ≥ 0) && decide (b0 ≤ 127)) = true
    · simp only [h1, ↓reduceDIte]
      simp only [Bool.and_eq_true, decide_eq_true_eq] at h1
      refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
      rw [hsl1, show (1 : Int).toNat = 1 by rfl]
      refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.one h1.1 h1.2 hr⟩
      rcases rfc3629_inv hv with ⟨_, _, hr⟩ | ⟨_, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
        ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
        ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
      · exact hr
      all_goals omega
    · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
      simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at h1
      by_cases h2 : (decide (b0 ≥ 194) && decide (b0 ≤ 223)) = true
      · simp only [h2, ↓reduceDIte]
        simp only [Bool.and_eq_true, decide_eq_true_eq] at h2
        by_cases hlen2 : pos + 2 ≤ pos + (n : Int)
        · simp only [hlen2, ↓reduceDIte, ws_payload_byte_eq_unmasked]
          generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1
          have hsl2 : wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n =
              b0 :: b1 :: wsUnmaskedSlice buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 (n - 2) := by
            rcases n with _ | _ | m
            · omega
            · omega
            · simp only [wsUnmaskedSlice, hb0, hb1,
                         show m + 1 + 1 - 2 = m by omega,
                         show pos + 1 + 1 = pos + 2 by omega, show idx + 1 + 1 = idx + 2 by omega]
          by_cases hc1 : ws_checked_ws_utf8_cont_p_typed b1 = true
          · simp only [hc1, ↓reduceDIte]
            have ht1 := (ws_utf8_cont_iff b1).1 hc1
            refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
            rw [hsl2, show (2 : Int).toNat = 2 by rfl]
            refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.two h2.1 h2.2 ht1 hr⟩
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, heq, _, _, _, hr⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
              ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
              ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
            · omega
            · cases heq; exact hr
            all_goals omega
          · simp only [hc1, Bool.false_eq_true, ↓reduceDIte]
            refine ⟨fun h => by omega, fun _ hv => ?_⟩
            rw [hsl2] at hv
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, heq, _, _, ht1, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
              ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
              ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
            · omega
            · cases heq; exact hc1 ((ws_utf8_cont_iff b1).2 ht1)
            all_goals omega
        · simp only [hlen2, Bool.false_eq_true, ↓reduceDIte]
          refine ⟨fun h => by omega, fun _ hv => ?_⟩
          have hn1 : n = 1 := by omega
          subst hn1
          simp only [wsUnmaskedSlice, hb0] at hv
          rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ |
            ⟨_, _, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ |
            ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩
          · omega
          all_goals cases heq
      · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
        simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at h2
        have hsl3_fn : ∀ (hl3 : pos + 3 ≤ pos + (n : Int)),
            wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n =
              b0 :: wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 ::
                    wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 ::
                    wsUnmaskedSlice buf (pos + 3) (idx + 3) masked k0 k1 k2 k3 (n - 3) := by
          intro hl3; rcases n with _ | _ | _ | m <;> try omega
          simp only [wsUnmaskedSlice, hb0,
                     show m + 1 + 1 + 1 - 3 = m by omega,
                     show pos + 1 + 1 = pos + 2 by omega, show idx + 1 + 1 = idx + 2 by omega,
                     show pos + 2 + 1 = pos + 3 by omega, show idx + 2 + 1 = idx + 3 by omega]
        have hsl4_fn : ∀ (hl4 : pos + 4 ≤ pos + (n : Int)),
            wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n =
              b0 :: wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 ::
                    wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 ::
                    wsUnmaskedByte buf (pos + 3) (idx + 3) masked k0 k1 k2 k3 ::
                    wsUnmaskedSlice buf (pos + 4) (idx + 4) masked k0 k1 k2 k3 (n - 4) := by
          intro hl4; rcases n with _ | _ | _ | _ | m <;> try omega
          simp only [wsUnmaskedSlice, hb0,
                     show m + 1 + 1 + 1 + 1 - 4 = m by omega,
                     show pos + 1 + 1 = pos + 2 by omega, show idx + 1 + 1 = idx + 2 by omega,
                     show pos + 2 + 1 = pos + 3 by omega, show idx + 2 + 1 = idx + 3 by omega,
                     show pos + 3 + 1 = pos + 4 by omega, show idx + 3 + 1 = idx + 4 by omega]
        have hlen_lt3 : ∀ (hl3 : ¬ pos + 3 ≤ pos + (n : Int)), b0 ≥ 224 →
            ¬ Rfc3629Valid (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n) := by
          intro hl3 hge hv
          rcases n with _ | _ | m
          · omega
          · simp only [wsUnmaskedSlice, hb0] at hv
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ |
              ⟨_, _, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ |
              ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩
            · omega
            all_goals cases heq
          · have hm : m = 0 := by omega
            subst hm; simp only [wsUnmaskedSlice, hb0] at hv
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ |
              ⟨_, _, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ |
              ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩
            · omega
            · omega
            all_goals cases heq
        have hlen_lt4 : ∀ (hl4 : ¬ pos + 4 ≤ pos + (n : Int)), b0 ≥ 240 →
            ¬ Rfc3629Valid (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 n) := by
          intro hl4 hge hv
          rcases n with _ | _ | _ | m
          · omega
          · simp only [wsUnmaskedSlice, hb0] at hv
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ |
              ⟨_, _, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ |
              ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩
            · omega
            all_goals cases heq
          · simp only [wsUnmaskedSlice, hb0] at hv
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ |
              ⟨_, _, _, heq, _, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ |
              ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩
            · omega
            · omega
            all_goals cases heq
          · have hm : m = 0 := by omega
            subst hm; simp only [wsUnmaskedSlice, hb0] at hv
            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
              ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ |
              ⟨_, _, _, _, heq, _, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, _⟩
            · omega
            · omega
            · omega
            · omega
            · omega
            all_goals cases heq
        by_cases he0 : b0 = 224
        · simp only [he0, ↓reduceDIte]
          by_cases hl3 : pos + 3 ≤ pos + (n : Int)
          · simp only [hl3, ↓reduceDIte, ws_payload_byte_eq_unmasked]
            have hsl3 := hsl3_fn hl3
            generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1 at hsl3 ⊢
            generalize hb2 : wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2 at hsl3 ⊢
            by_cases hbr1 : (decide (b1 ≥ 160) && decide (b1 ≤ 191)) = true
            · simp only [hbr1, ↓reduceDIte]
              simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr1
              by_cases hc2 : ws_checked_ws_utf8_cont_p_typed b2 = true
              · simp only [hc2, ↓reduceDIte]
                have ht2 := (ws_utf8_cont_iff b2).1 hc2
                refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
                rw [hsl3, he0, show (3 : Int).toNat = 3 by rfl]
                refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.three_e0 hbr1.1 hbr1.2 ht2 hr⟩
                rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, hr⟩ |
                  ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                  ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                · omega
                · omega
                · cases heq; exact hr
                all_goals omega
              · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
                refine ⟨fun h => by omega, fun _ hv => ?_⟩
                rw [hsl3, he0] at hv
                rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, heq, _, _, _, ht2, _⟩ |
                  ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                  ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                · omega
                · omega
                · cases heq; exact hc2 ((ws_utf8_cont_iff b2).2 ht2)
                all_goals omega
            · simp only [hbr1, Bool.false_eq_true, ↓reduceDIte]
              simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at hbr1
              refine ⟨fun h => by omega, fun _ hv => ?_⟩
              rw [hsl3, he0] at hv
              rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, heq, _, ha, hb, _, _⟩ |
                ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
              · omega
              · omega
              · cases heq; exact hbr1 ha hb
              all_goals omega
          · simp only [hl3, Bool.false_eq_true, ↓reduceDIte]
            exact ⟨fun h => by omega, fun _ => hlen_lt3 hl3 (by omega)⟩
        · simp only [he0, ↓reduceDIte]
          by_cases h3m : (((decide (b0 ≥ 225) && decide (b0 ≤ 236)) || (decide (b0 ≥ 238) && decide (b0 ≤ 239)))) = true
          · simp only [h3m, ↓reduceDIte]
            have h3mp : (225 ≤ b0 ∧ b0 ≤ 236) ∨ (238 ≤ b0 ∧ b0 ≤ 239) := by
              simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at h3m; omega
            by_cases hl3 : pos + 3 ≤ pos + (n : Int)
            · simp only [hl3, ↓reduceDIte, ws_payload_byte_eq_unmasked]
              have hsl3 := hsl3_fn hl3
              generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1 at hsl3 ⊢
              generalize hb2 : wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2 at hsl3 ⊢
              by_cases hc1 : ws_checked_ws_utf8_cont_p_typed b1 = true
              · simp only [hc1, ↓reduceDIte]
                have ht1 := (ws_utf8_cont_iff b1).1 hc1
                by_cases hc2 : ws_checked_ws_utf8_cont_p_typed b2 = true
                · simp only [hc2, ↓reduceDIte]
                  have ht2 := (ws_utf8_cont_iff b2).1 hc2
                  refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
                  rw [hsl3, show (3 : Int).toNat = 3 by rfl]
                  refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.three_mid h3mp ht1 ht2 hr⟩
                  rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                    ⟨_, _, _, heq, _, _, _, hr⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                    ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                  · omega
                  · omega
                  · omega
                  · cases heq; exact hr
                  all_goals omega
                · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
                  refine ⟨fun h => by omega, fun _ hv => ?_⟩
                  rw [hsl3] at hv
                  rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                    ⟨_, _, _, heq, _, _, ht2, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                    ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                  · omega
                  · omega
                  · omega
                  · cases heq; exact hc2 ((ws_utf8_cont_iff b2).2 ht2)
                  all_goals omega
              · simp only [hc1, Bool.false_eq_true, ↓reduceDIte]
                refine ⟨fun h => by omega, fun _ hv => ?_⟩
                rw [hsl3] at hv
                rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                  ⟨_, _, _, heq, _, ht1, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                  ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                · omega
                · omega
                · omega
                · cases heq; exact hc1 ((ws_utf8_cont_iff b1).2 ht1)
                all_goals omega
            · simp only [hl3, Bool.false_eq_true, ↓reduceDIte]
              exact ⟨fun h => by omega, fun _ => hlen_lt3 hl3 (by omega)⟩
          · simp only [h3m, Bool.false_eq_true, ↓reduceDIte]
            simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, not_or, not_and] at h3m
            by_cases hed : b0 = 237
            · simp only [hed, ↓reduceDIte]
              by_cases hl3 : pos + 3 ≤ pos + (n : Int)
              · simp only [hl3, ↓reduceDIte, ws_payload_byte_eq_unmasked]
                have hsl3 := hsl3_fn hl3
                generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1 at hsl3 ⊢
                generalize hb2 : wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2 at hsl3 ⊢
                by_cases hbr1 : (decide (b1 ≥ 128) && decide (b1 ≤ 159)) = true
                · simp only [hbr1, ↓reduceDIte]
                  simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr1
                  by_cases hc2 : ws_checked_ws_utf8_cont_p_typed b2 = true
                  · simp only [hc2, ↓reduceDIte]
                    have ht2 := (ws_utf8_cont_iff b2).1 hc2
                    refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
                    rw [hsl3, hed, show (3 : Int).toNat = 3 by rfl]
                    refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.three_ed hbr1.1 hbr1.2 ht2 hr⟩
                    rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                      ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, _, hr⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                      ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                    · omega
                    · omega
                    · omega
                    · omega
                    · cases heq; exact hr
                    all_goals omega
                  · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
                    refine ⟨fun h => by omega, fun _ hv => ?_⟩
                    rw [hsl3, hed] at hv
                    rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                      ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, heq, _, _, _, ht2, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                      ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                    · omega
                    · omega
                    · omega
                    · omega
                    · cases heq; exact hc2 ((ws_utf8_cont_iff b2).2 ht2)
                    all_goals omega
                · simp only [hbr1, Bool.false_eq_true, ↓reduceDIte]
                  simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at hbr1
                  refine ⟨fun h => by omega, fun _ hv => ?_⟩
                  rw [hsl3, hed] at hv
                  rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                    ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, heq, _, ha, hb, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                    ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                  · omega
                  · omega
                  · omega
                  · omega
                  · cases heq; exact hbr1 ha hb
                  all_goals omega
              · simp only [hl3, Bool.false_eq_true, ↓reduceDIte]
                exact ⟨fun h => by omega, fun _ => hlen_lt3 hl3 (by omega)⟩
            · simp only [hed, ↓reduceDIte]
              by_cases hf0 : b0 = 240
              · simp only [hf0, ↓reduceDIte]
                by_cases hl4 : pos + 4 ≤ pos + (n : Int)
                · simp only [hl4, ↓reduceDIte, ws_payload_byte_eq_unmasked]
                  have hsl4 := hsl4_fn hl4
                  generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1 at hsl4 ⊢
                  generalize hb2 : wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2 at hsl4 ⊢
                  generalize hb3 : wsUnmaskedByte buf (pos + 3) (idx + 3) masked k0 k1 k2 k3 = b3 at hsl4 ⊢
                  by_cases hbr1 : (decide (b1 ≥ 144) && decide (b1 ≤ 191)) = true
                  · simp only [hbr1, ↓reduceDIte]
                    simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr1
                    by_cases hc2 : ws_checked_ws_utf8_cont_p_typed b2 = true
                    · simp only [hc2, ↓reduceDIte]
                      have ht2 := (ws_utf8_cont_iff b2).1 hc2
                      by_cases hc3 : ws_checked_ws_utf8_cont_p_typed b3 = true
                      · simp only [hc3, ↓reduceDIte]
                        have ht3 := (ws_utf8_cont_iff b3).1 hc3
                        refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
                        rw [hsl4, hf0, show (4 : Int).toNat = 4 by rfl]
                        refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.four_f0 hbr1.1 hbr1.2 ht2 ht3 hr⟩
                        rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                          ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, hr⟩ |
                          ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · cases heq; exact hr
                        all_goals omega
                      · simp only [hc3, Bool.false_eq_true, ↓reduceDIte]
                        refine ⟨fun h => by omega, fun _ hv => ?_⟩
                        rw [hsl4, hf0] at hv
                        rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                          ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, ht3, _⟩ |
                          ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · cases heq; exact hc3 ((ws_utf8_cont_iff b3).2 ht3)
                        all_goals omega
                    · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
                      refine ⟨fun h => by omega, fun _ hv => ?_⟩
                      rw [hsl4, hf0] at hv
                      rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                        ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, ht2, _, _⟩ |
                        ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                      · omega
                      · omega
                      · omega
                      · omega
                      · omega
                      · cases heq; exact hc2 ((ws_utf8_cont_iff b2).2 ht2)
                      all_goals omega
                  · simp only [hbr1, Bool.false_eq_true, ↓reduceDIte]
                    simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at hbr1
                    refine ⟨fun h => by omega, fun _ hv => ?_⟩
                    rw [hsl4, hf0] at hv
                    rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                      ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, ha, hb, _, _, _⟩ |
                      ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                    · omega
                    · omega
                    · omega
                    · omega
                    · omega
                    · cases heq; exact hbr1 ha hb
                    all_goals omega
                · simp only [hl4, Bool.false_eq_true, ↓reduceDIte]
                  exact ⟨fun h => by omega, fun _ => hlen_lt4 hl4 (by omega)⟩
              · simp only [hf0, ↓reduceDIte]
                by_cases h4m : (decide (b0 ≥ 241) && decide (b0 ≤ 243)) = true
                · simp only [h4m, ↓reduceDIte]
                  simp only [Bool.and_eq_true, decide_eq_true_eq] at h4m
                  by_cases hl4 : pos + 4 ≤ pos + (n : Int)
                  · simp only [hl4, ↓reduceDIte, ws_payload_byte_eq_unmasked]
                    have hsl4 := hsl4_fn hl4
                    generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1 at hsl4 ⊢
                    generalize hb2 : wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2 at hsl4 ⊢
                    generalize hb3 : wsUnmaskedByte buf (pos + 3) (idx + 3) masked k0 k1 k2 k3 = b3 at hsl4 ⊢
                    by_cases hc1 : ws_checked_ws_utf8_cont_p_typed b1 = true
                    · simp only [hc1, ↓reduceDIte]
                      have ht1 := (ws_utf8_cont_iff b1).1 hc1
                      by_cases hc2 : ws_checked_ws_utf8_cont_p_typed b2 = true
                      · simp only [hc2, ↓reduceDIte]
                        have ht2 := (ws_utf8_cont_iff b2).1 hc2
                        by_cases hc3 : ws_checked_ws_utf8_cont_p_typed b3 = true
                        · simp only [hc3, ↓reduceDIte]
                          have ht3 := (ws_utf8_cont_iff b3).1 hc3
                          refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
                          rw [hsl4, show (4 : Int).toNat = 4 by rfl]
                          refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.four_mid h4m.1 h4m.2 ht1 ht2 ht3 hr⟩
                          rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                            ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                            ⟨_, _, _, _, heq, _, _, _, _, _, hr⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · cases heq; exact hr
                          · omega
                        · simp only [hc3, Bool.false_eq_true, ↓reduceDIte]
                          refine ⟨fun h => by omega, fun _ hv => ?_⟩
                          rw [hsl4] at hv
                          rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                            ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                            ⟨_, _, _, _, heq, _, _, _, _, ht3, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · cases heq; exact hc3 ((ws_utf8_cont_iff b3).2 ht3)
                          · omega
                      · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
                        refine ⟨fun h => by omega, fun _ hv => ?_⟩
                        rw [hsl4] at hv
                        rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                          ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                          ⟨_, _, _, _, heq, _, _, _, ht2, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · cases heq; exact hc2 ((ws_utf8_cont_iff b2).2 ht2)
                        · omega
                    · simp only [hc1, Bool.false_eq_true, ↓reduceDIte]
                      refine ⟨fun h => by omega, fun _ hv => ?_⟩
                      rw [hsl4] at hv
                      rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                        ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                        ⟨_, _, _, _, heq, _, _, ht1, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                      · omega
                      · omega
                      · omega
                      · omega
                      · omega
                      · omega
                      · cases heq; exact hc1 ((ws_utf8_cont_iff b1).2 ht1)
                      · omega
                  · simp only [hl4, Bool.false_eq_true, ↓reduceDIte]
                    exact ⟨fun h => by omega, fun _ => hlen_lt4 hl4 (by omega)⟩
                · simp only [h4m, Bool.false_eq_true, ↓reduceDIte]
                  simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at h4m
                  by_cases hf4 : b0 = 244
                  · simp only [hf4, ↓reduceDIte]
                    by_cases hl4 : pos + 4 ≤ pos + (n : Int)
                    · simp only [hl4, ↓reduceDIte, ws_payload_byte_eq_unmasked]
                      have hsl4 := hsl4_fn hl4
                      generalize hb1 : wsUnmaskedByte buf (pos + 1) (idx + 1) masked k0 k1 k2 k3 = b1 at hsl4 ⊢
                      generalize hb2 : wsUnmaskedByte buf (pos + 2) (idx + 2) masked k0 k1 k2 k3 = b2 at hsl4 ⊢
                      generalize hb3 : wsUnmaskedByte buf (pos + 3) (idx + 3) masked k0 k1 k2 k3 = b3 at hsl4 ⊢
                      by_cases hbr1 : (decide (b1 ≥ 128) && decide (b1 ≤ 143)) = true
                      · simp only [hbr1, ↓reduceDIte]
                        simp only [Bool.and_eq_true, decide_eq_true_eq] at hbr1
                        by_cases hc2 : ws_checked_ws_utf8_cont_p_typed b2 = true
                        · simp only [hc2, ↓reduceDIte]
                          have ht2 := (ws_utf8_cont_iff b2).1 hc2
                          by_cases hc3 : ws_checked_ws_utf8_cont_p_typed b3 = true
                          · simp only [hc3, ↓reduceDIte]
                            have ht3 := (ws_utf8_cont_iff b3).1 hc3
                            refine ⟨fun _ => ⟨by decide, by omega, ?_⟩, fun h => by omega⟩
                            rw [hsl4, hf4, show (4 : Int).toNat = 4 by rfl]
                            refine ⟨fun hv => ?_, fun hr => Rfc3629Valid.four_f4 hbr1.1 hbr1.2 ht2 ht3 hr⟩
                            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                              ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                              ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, _, hr⟩
                            · omega
                            · omega
                            · omega
                            · omega
                            · omega
                            · omega
                            · omega
                            · cases heq; exact hr
                          · simp only [hc3, Bool.false_eq_true, ↓reduceDIte]
                            refine ⟨fun h => by omega, fun _ hv => ?_⟩
                            rw [hsl4, hf4] at hv
                            rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                              ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                              ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, _, ht3, _⟩
                            · omega
                            · omega
                            · omega
                            · omega
                            · omega
                            · omega
                            · omega
                            · cases heq; exact hc3 ((ws_utf8_cont_iff b3).2 ht3)
                        · simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
                          refine ⟨fun h => by omega, fun _ hv => ?_⟩
                          rw [hsl4, hf4] at hv
                          rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                            ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                            ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, _, _, ht2, _, _⟩
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · omega
                          · cases heq; exact hc2 ((ws_utf8_cont_iff b2).2 ht2)
                      · simp only [hbr1, Bool.false_eq_true, ↓reduceDIte]
                        simp only [Bool.and_eq_true, decide_eq_true_eq, not_and] at hbr1
                        refine ⟨fun h => by omega, fun _ hv => ?_⟩
                        rw [hsl4, hf4] at hv
                        rcases rfc3629_inv hv with ⟨_, ha, _⟩ | ⟨_, _, _, _, ha, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                          ⟨_, _, _, _, ha, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                          ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ | ⟨_, _, _, _, heq, _, ha, hb, _, _, _⟩
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · omega
                        · cases heq; exact hbr1 ha hb
                    · simp only [hl4, Bool.false_eq_true, ↓reduceDIte]
                      exact ⟨fun h => by omega, fun _ => hlen_lt4 hl4 (by omega)⟩
                  · simp only [hf4, ↓reduceDIte]
                    refine ⟨fun h => by omega, fun _ hv => ?_⟩
                    rw [hsl1] at hv
                    rcases rfc3629_inv hv with ⟨ha, hb, _⟩ | ⟨_, _, _, ha, hb, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ |
                      ⟨_, _, _, _, hm, _, _, _⟩ | ⟨_, _, _, _, ha, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩ |
                      ⟨_, _, _, _, _, ha, hb, _, _, _, _⟩ | ⟨_, _, _, _, _, ha, _, _, _, _, _⟩
                    · exact h1 ha hb
                    · exact h2 ha hb
                    · exact he0 ha
                    · rcases hm with ⟨ha, hb⟩ | ⟨ha, hb⟩; exact h3m.1 ha hb; exact h3m.2 ha hb
                    · exact hed ha
                    · exact hf0 ha
                    · exact h4m ha hb
                    · exact hf4 ha
  have hmain : ∀ (m : Nat) (buf : List Int) (pos idx rem : Int) (masked : Bool) (k0 k1 k2 k3 : Int) (hrem : rem ≥ 0),
      0 ≤ pos → pos + (m : Int) ≤ aU8VecLenTyped buf → (m : Int) ≤ rem →
      (ws_checked_ws_utf8_valid_loop_typed buf pos (pos + (m : Int)) idx masked k0 k1 k2 k3 rem hrem = true ↔
        Rfc3629Valid (wsUnmaskedSlice buf pos idx masked k0 k1 k2 k3 m)) := by
    intro m
    induction m using Nat.strongRecOn with
    | ind m ih =>
      intro buf pos idx rem masked k0 k1 k2 k3 hrem hpos hfit hmr
      by_cases hm0 : m = 0
      · subst hm0
        simp only [show pos + ((0 : Nat) : Int) = pos by omega, wsUnmaskedSlice]
        rw [utf8_loop_done]; exact ⟨fun _ => Rfc3629Valid.nil, fun _ => rfl⟩
      · have hmpos : 0 < m := Nat.pos_of_ne_zero hm0
        have hstep := utf8_step_spec buf pos idx masked k0 k1 k2 k3 m hmpos
        dsimp only at hstep
        let s := ws_checked_ws_utf8_step_typed buf pos (pos + (m : Int)) idx masked k0 k1 k2 k3
        by_cases hs : s > 0
        · have ⟨hsr, hsle, hsiff⟩ := hstep.1 hs
          rw [utf8_loop_step_pos buf pos (pos + (m : Int)) idx masked k0 k1 k2 k3 rem hrem
              (by omega) (by omega) hpos (by omega) (by omega) hs]
          have hs_pos : 1 ≤ s := by omega
          have hm'lt : m - s.toNat < m := by omega
          have hend : pos + (m : Int) = (pos + s) + ((m - s.toNat : Nat) : Int) := by omega
          have hih := ih (m - s.toNat) hm'lt buf (pos + s) (idx + s) (rem - 1) masked k0 k1 k2 k3
            (by omega) (by omega) (by omega) (by omega)
          rw [← hend] at hih
          exact hih.trans hsiff.symm
        · rw [utf8_loop_step_zero buf pos (pos + (m : Int)) idx masked k0 k1 k2 k3 rem hrem
              (by omega) (by omega) hpos (by omega) (by omega) (by omega)]
          exact ⟨fun hf => Bool.noConfusion hf, fun hv => False.elim (hstep.2 (by omega) hv)⟩
  refine ⟨?_, ?_⟩
  · intro buf pos endv idx rem masked k0 k1 k2 k3 hrem hpos hpe hfit hmr
    have heq : pos + ((endv - pos).toNat : Int) = endv := by omega
    have h := hmain (endv - pos).toNat buf pos idx rem masked k0 k1 k2 k3 hrem hpos (by omega) (by omega)
    rw [heq] at h; exact h
  · intro buf pos n
    unfold ws_checked_ws_utf8_valid_p_typed
    by_cases hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos n = true
    · have hs := (check_lit_span_iff _ _ _).1 hsp
      simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      have h := hmain n.toNat buf pos 0 n false 0 0 0 0 (by omega) hs.2.1 (by omega) (by omega)
      have hn : pos + (n.toNat : Int) = pos + n := by omega
      rw [hn] at h
      exact ⟨fun ht => ⟨hs.2.1, hs.2.2.2.1, by omega, h.1 ht⟩, fun ⟨_, _, _, hv⟩ => h.2 hv⟩
    · have hsf : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos n = false :=
        Bool.eq_false_iff.2 hsp
      simp only [hsf, Bool.not_false, ↓reduceDIte]
      refine ⟨fun hf => Bool.noConfusion hf, fun ⟨h0, h1, h2, _⟩ => ?_⟩
      exact False.elim (hsp ((check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, h1, by omega⟩))

theorem ws_utf8_rfc3629_sound :
    ws_checked_ws_utf8_valid_p_typed [65, 66, 67] 0 3 = true ∧
    ws_checked_ws_utf8_valid_p_typed [195, 169] 0 2 = true ∧
    ws_checked_ws_utf8_valid_p_typed [226, 130, 172] 0 3 = true ∧
    ws_checked_ws_utf8_valid_p_typed [240, 159, 152, 128] 0 4 = true ∧
    ws_checked_ws_utf8_valid_p_typed [255] 0 1 = false ∧
    ws_checked_ws_utf8_valid_p_typed [192, 175] 0 2 = false ∧
    ws_checked_ws_utf8_valid_p_typed [224, 128, 175] 0 3 = false ∧
    ws_checked_ws_utf8_valid_p_typed [240, 128, 128, 175] 0 4 = false ∧
    ws_checked_ws_utf8_valid_p_typed [237, 160, 128] 0 3 = false ∧
    ws_checked_ws_utf8_valid_p_typed [244, 144, 128, 128] 0 4 = false ∧
    ws_checked_ws_utf8_valid_p_typed [194] 0 1 = false ∧
    ws_checked_ws_utf8_valid_p_typed [226, 130] 0 2 = false ∧
    ws_checked_ws_utf8_valid_p_typed [240, 159, 152] 0 3 = false ∧
    ws_checked_ws_validate_close_payload_typed [3, 232, 255] 0 3 =
      WsCheckedWscloseres.ws_checked_wscloseres 1000 (-1) 0 1007 ∧
    ws_checked_ws_validate_frame_typed [136, 3, 3, 232, 255] 0 5 false true 0 125 =
      WsCheckedWshdrres.ws_checked_wshdrres true 0 8 false 3 (-1) 2 (-1) 1007 ∧
    ws_checked_ws_validate_frame_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] 0 9 true false 0 125 =
      WsCheckedWshdrres.ws_checked_wshdrres true 0 8 true 3 2 6 (-1) 1007 := by
  have eval_reject1 : ∀ (buf : List Int) (n : Int),
      codec_emit_check_lit_span_typed (aU8VecLenTyped buf) 0 n = true →
      0 ≠ 0 + n → n > 0 → 0 < aU8VecLenTyped buf →
      ws_checked_ws_utf8_step_typed buf 0 (0 + n) 0 false 0 0 0 0 ≤ 0 →
      ws_checked_ws_utf8_valid_p_typed buf 0 n = false := by
    intro buf n hsp hne hn hlen hs
    unfold ws_checked_ws_utf8_valid_p_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    exact utf8_loop_step_zero buf 0 (0 + n) 0 false 0 0 0 0 n (by omega) hne hn (by omega) (by omega) hlen hs
  have eval_accept1 : ∀ (buf : List Int) (n : Int),
      codec_emit_check_lit_span_typed (aU8VecLenTyped buf) 0 n = true →
      0 ≠ 0 + n → n > 0 → 0 < aU8VecLenTyped buf →
      ws_checked_ws_utf8_step_typed buf 0 (0 + n) 0 false 0 0 0 0 = n →
      ws_checked_ws_utf8_valid_p_typed buf 0 n = true := by
    intro buf n hsp hne hn hlen hs
    unfold ws_checked_ws_utf8_valid_p_typed
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [utf8_loop_step_pos buf 0 (0 + n) 0 false 0 0 0 0 n (by omega) hne hn (by omega) (by omega) hlen (by omega)]
    simp only [hs]
    exact utf8_loop_done buf (0 + n) (0 + n) false 0 0 0 0 (n - 1) (by omega)
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold ws_checked_ws_utf8_valid_p_typed
    have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped [65, 66, 67]) 0 3 = true := by decide
    simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have hs1 : ws_checked_ws_utf8_step_typed [65, 66, 67] 0 (0 + 3) 0 false 0 0 0 0 = 1 := by decide
    rw [utf8_loop_step_pos [65, 66, 67] 0 (0 + 3) 0 false 0 0 0 0 3 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by rw [hs1]; decide)]
    simp only [hs1]
    have hs2 : ws_checked_ws_utf8_step_typed [65, 66, 67] (0 + 1) (0 + 3) (0 + 1) false 0 0 0 0 = 1 := by decide
    rw [utf8_loop_step_pos [65, 66, 67] (0 + 1) (0 + 3) (0 + 1) false 0 0 0 0 (3 - 1) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by rw [hs2]; decide)]
    simp only [hs2]
    have hs3 : ws_checked_ws_utf8_step_typed [65, 66, 67] (0 + 1 + 1) (0 + 3) (0 + 1 + 1) false 0 0 0 0 = 1 := by decide
    rw [utf8_loop_step_pos [65, 66, 67] (0 + 1 + 1) (0 + 3) (0 + 1 + 1) false 0 0 0 0 (3 - 1 - 1) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by rw [hs3]; decide)]
    simp only [hs3]
    exact utf8_loop_done [65, 66, 67] 3 3 false 0 0 0 0 0 (by decide)
  · exact eval_accept1 [195, 169] 2 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_accept1 [226, 130, 172] 3 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_accept1 [240, 159, 152, 128] 4 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [255] 1 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [192, 175] 2 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [224, 128, 175] 3 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [240, 128, 128, 175] 4 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [237, 160, 128] 3 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [244, 144, 128, 128] 4 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [194] 1 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [226, 130] 2 (by decide) (by decide) (by decide) (by decide) (by decide)
  · exact eval_reject1 [240, 159, 152] 3 (by decide) (by decide) (by decide) (by decide) (by decide)
  · have hbad : ws_checked_ws_utf8_valid_loop_typed [3, 232, 255] (0 + 2) (0 + 3) 2 false 0 0 0 0 (3 - 2) (by decide) = false :=
      utf8_loop_step_zero [3, 232, 255] (0 + 2) (0 + 3) 2 false 0 0 0 0 (3 - 2) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    unfold ws_checked_ws_validate_close_payload_typed
    have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped [3, 232, 255]) 0 3 = true := by decide
    have hc : ws_checked_get_u16be_typed [3, 232, 255] 0 = 1000 := by decide
    have hcv : ws_checked_ws_close_code_valid_p_typed 1000 = true := by decide
    simp only [show ¬ ((3 : Int) < 0) by decide, show ¬ ((3 : Int) > 125) by decide, hsp,
               show ¬ ((3 : Int) = 0) by decide, show ¬ ((3 : Int) = 1) by decide,
               hc, hcv, hbad, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · have hbad : ws_checked_ws_utf8_valid_loop_typed [136, 3, 3, 232, 255] (2 + 0 + 2) (2 + 0 + (3 + 0)) 2 false 0 0 0 0 (3 + 0 - 2) (by decide) = false :=
      utf8_loop_step_zero [136, 3, 3, 232, 255] (2 + 0 + 2) (2 + 0 + (3 + 0)) 2 false 0 0 0 0 (3 + 0 - 2) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    have hhdr : ws_checked_ws_read_frame_hdr_typed [136, 3, 3, 232, 255] 0 5 false true 0 125 =
        WsCheckedWshdrres.ws_checked_wshdrres true 0 8 false 3 (-1) 2 2 0 := by decide
    unfold ws_checked_ws_validate_frame_typed
    rw [hhdr]; dsimp only
    have hsp : codec_emit_check_lit_span_typed 5 (2 + 0) (3 + 0) = true := by decide
    have hcv : ws_checked_ws_close_code_valid_p_typed
        (ws_checked_get_u8_typed [136, 3, 3, 232, 255] (2 + 0) * 256 +
         ws_checked_get_u8_typed [136, 3, 3, 232, 255] (2 + 0 + 1)) = true := by decide
    simp only [hsp, hcv, hbad, Bool.not_true, Bool.not_false, Bool.false_eq_true,
               show ¬ ((3 : Int) + 0 = 0) by decide, show ¬ ((3 : Int) + 0 < 2) by decide, ↓reduceDIte]
    decide
  · have hbad : ws_checked_ws_utf8_valid_loop_typed [136, 131, 97, 98, 99, 100, 98, 138, 156]
        (6 + 0 + 2) (6 + 0 + (3 + 0)) 2 true
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0))
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 1))
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 2))
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 3)) (3 + 0 - 2) (by decide) = false :=
      utf8_loop_step_zero [136, 131, 97, 98, 99, 100, 98, 138, 156]
        (6 + 0 + 2) (6 + 0 + (3 + 0)) 2 true
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0))
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 1))
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 2))
        (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 3)) (3 + 0 - 2)
        (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)
    have hhdr : ws_checked_ws_read_frame_hdr_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] 0 9 true false 0 125 =
        WsCheckedWshdrres.ws_checked_wshdrres true 0 8 true 3 2 6 6 0 := by decide
    unfold ws_checked_ws_validate_frame_typed
    rw [hhdr]; dsimp only
    have hsp : codec_emit_check_lit_span_typed 9 (6 + 0) (3 + 0) = true := by decide
    have hcv : ws_checked_ws_close_code_valid_p_typed
        (aFxXorInt (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (6 + 0))
                   (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0)) * 256 +
         aFxXorInt (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (6 + 0 + 1))
                   (ws_checked_get_u8_typed [136, 131, 97, 98, 99, 100, 98, 138, 156] (2 + 0 + 1))) = true := by decide
    simp only [hsp, hcv, hbad, Bool.not_true, Bool.not_false, Bool.false_eq_true,
               show ¬ ((3 : Int) + 0 = 0) by decide, show ¬ ((3 : Int) + 0 < 2) by decide, ↓reduceDIte]
    decide

theorem ws_close_payload_sound (buf : List Int) (pos plen : Int) :
    ((0 ≤ pos ∧ pos ≤ aU8VecLenTyped buf ∧ plen = 0) →
      ws_checked_ws_validate_close_payload_typed buf pos plen =
        WsCheckedWscloseres.ws_checked_wscloseres 1005 pos 0 0) ∧
    ((plen = 1 ∨ plen < 0 ∨ plen > 125) →
      match ws_checked_ws_validate_close_payload_typed buf pos plen with
      | .ws_checked_wscloseres _ _ _ err => err = 1002) ∧
    ((0 ≤ pos ∧ 2 ≤ plen ∧ plen ≤ 125 ∧ pos + plen ≤ aU8VecLenTyped buf ∧
      ws_checked_ws_close_code_valid_p_typed (ws_checked_get_u16be_typed buf pos) = true) →
      ¬ Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat) →
      ws_checked_ws_validate_close_payload_typed buf pos plen =
        WsCheckedWscloseres.ws_checked_wscloseres (ws_checked_get_u16be_typed buf pos) (-1) 0 1007) ∧
    (match ws_checked_ws_validate_close_payload_typed buf pos plen with
     | .ws_checked_wscloseres code rpos rlen err =>
       err = 0 →
         0 ≤ pos ∧ 0 ≤ plen ∧ plen ≤ 125 ∧ plen ≠ 1 ∧ pos + plen ≤ aU8VecLenTyped buf ∧
         (plen = 0 → code = 1005 ∧ rpos = pos ∧ rlen = 0) ∧
         (plen ≥ 2 →
           code = ws_checked_get_u8_typed buf pos * 256 + ws_checked_get_u8_typed buf (pos + 1) ∧
           ws_checked_ws_close_code_valid_p_typed code = true ∧
           Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat) ∧
           rpos = pos + 2 ∧ rlen = plen - 2)) := by
  refine ⟨fun ⟨h0, h1, hp⟩ => ?_, fun hbad => ?_, fun ⟨h0, h2, h125, hfit, hcc⟩ hbadu => ?_, ?_⟩
  · subst hp; unfold ws_checked_ws_validate_close_payload_typed
    have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos 0 = true :=
      (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, h1, by omega, by omega⟩
    simp only [show ¬ ((0 : Int) < 0) by decide, show ¬ ((0 : Int) > 125) by decide,
               hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold ws_checked_ws_validate_close_payload_typed
    rcases hbad with rfl | hneg | hgt
    · by_cases hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos 1 = true
      · simp only [show ¬ ((1 : Int) < 0) by decide, show ¬ ((1 : Int) > 125) by decide,
                   hsp, Bool.not_true, Bool.false_eq_true, show ¬ ((1 : Int) = 0) by decide, ↓reduceDIte]
      · simp only [show ¬ ((1 : Int) < 0) by decide, show ¬ ((1 : Int) > 125) by decide,
                   hsp, Bool.not_false, ↓reduceDIte]
    · simp only [hneg, ↓reduceDIte]
    · by_cases hneg' : plen < 0
      · simp only [hneg', ↓reduceDIte]
      · simp only [hneg', hgt, ↓reduceDIte]
  · unfold ws_checked_ws_validate_close_payload_typed
    have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos plen = true :=
      (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, h0, by omega, by omega, by omega⟩
    have hiff := ws_utf8_valid_iff_rfc3629.1 buf (pos + 2) (pos + plen) 2 (plen - 2) false 0 0 0 0 (by omega)
      (by omega) (by omega) hfit (by omega)
    have hbadu' : ws_checked_ws_utf8_valid_loop_typed buf (pos + 2) (pos + plen) 2 false 0 0 0 0 (plen - 2) (by omega) = false := by
      cases hval : ws_checked_ws_utf8_valid_loop_typed buf (pos + 2) (pos + plen) 2 false 0 0 0 0 (plen - 2) (by omega)
      · rfl
      · exact False.elim (hbadu (by simpa [show pos + plen - (pos + 2) = plen - 2 by omega] using hiff.1 hval))
    simp only [show ¬ (plen < 0) by omega, show ¬ (plen > 125) by omega, hsp, Bool.not_true,
               Bool.false_eq_true, show ¬ (plen = 0) by omega, show ¬ (plen = 1) by omega,
               hcc, hbadu', Bool.not_false, ↓reduceDIte]
  · unfold ws_checked_ws_validate_close_payload_typed
    by_cases hneg : plen < 0
    · simp only [hneg, ↓reduceDIte]; intro h; omega
    · by_cases hgt : plen > 125
      · simp only [hneg, hgt, ↓reduceDIte]; intro h; omega
      · by_cases hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos plen = true
        · have hs := (check_lit_span_iff _ _ _).1 hsp
          simp only [hneg, hgt, hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          by_cases h0 : plen = 0
          · simp only [h0, ↓reduceDIte]; intro _; refine ⟨by omega, by omega, by omega, by omega, by omega,
              fun _ => ⟨trivial, trivial, trivial⟩, fun h => by omega⟩
          · simp only [h0, ↓reduceDIte]
            by_cases h1 : plen = 1
            · simp only [h1, ↓reduceDIte]; intro h; omega
            · simp only [h1, ↓reduceDIte]
              by_cases hcc : (!ws_checked_ws_close_code_valid_p_typed (ws_checked_get_u16be_typed buf pos)) = true
              · simp only [hcc, ↓reduceDIte]; intro h; omega
              · simp only [hcc, Bool.false_eq_true, ↓reduceDIte]
                have hcc_t := not_bang_eq_true hcc
                by_cases hu : (!ws_checked_ws_utf8_valid_loop_typed buf (pos + 2) (pos + plen) 2 false 0 0 0 0 (plen - 2) (by omega)) = true
                · simp only [hu, ↓reduceDIte]; intro h; omega
                · simp only [hu, Bool.false_eq_true, ↓reduceDIte]; intro _
                  have hu_t := not_bang_eq_true hu
                  have hsp2 : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos 2 = true :=
                    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, by omega, by omega, by omega, by omega⟩
                  have hcode : ws_checked_get_u16be_typed buf pos =
                      ws_checked_get_u8_typed buf pos * 256 + ws_checked_get_u8_typed buf (pos + 1) := by
                    unfold ws_checked_get_u16be_typed; simp only [hsp2, ↓reduceDIte]
                  have hrfc : Rfc3629Valid (wsUnmaskedSlice buf (pos + 2) 2 false 0 0 0 0 (plen - 2).toNat) := by
                    have hiff := ws_utf8_valid_iff_rfc3629.1 buf (pos + 2) (pos + plen) 2 (plen - 2) false 0 0 0 0 (by omega)
                      (by omega) (by omega) (by omega) (by omega)
                    simpa [show pos + plen - (pos + 2) = plen - 2 by omega] using hiff.1 hu_t
                  refine ⟨by omega, by omega, by omega, h1, by omega, fun hz => False.elim hz,
                          fun _ => ⟨hcode, by simpa [← hcode] using hcc_t, hrfc, trivial, trivial⟩⟩
        · have hsf : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) pos plen = false :=
            Bool.eq_false_iff.2 hsp
          simp only [hneg, hgt, hsf, Bool.not_false, ↓reduceDIte]; intro h; omega

theorem ws_validate_frame_sound (buf : List Int) (pos endv arsv maxp : Int) (reqm rejm : Bool) :
    match ws_checked_ws_validate_frame_typed buf pos endv reqm rejm arsv maxp with
    | .ws_checked_wshdrres fin rsv op masked plen moff hlen nx err =>
      err = 0 →
        0 ≤ pos ∧ pos + 2 ≤ nx ∧ nx = pos + hlen + plen ∧ nx ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
        ws_checked_ws_opcode_valid_p_typed op = true ∧
        ws_checked_ws_rsv_valid_p_typed rsv arsv = true ∧
        (op ≥ 8 → fin = true ∧ plen ≤ 125) ∧
        (op = 8 → plen ≠ 1 ∧
          (plen ≥ 2 →
            let k0 := if masked then ws_checked_get_u8_typed buf moff else 0
            let k1 := if masked then ws_checked_get_u8_typed buf (moff + 1) else 0
            let k2 := if masked then ws_checked_get_u8_typed buf (moff + 2) else 0
            let k3 := if masked then ws_checked_get_u8_typed buf (moff + 3) else 0
            let b0 := ws_checked_get_u8_typed buf (pos + hlen)
            let b1 := ws_checked_get_u8_typed buf (pos + hlen + 1)
            let c0 := if masked then aFxXorInt b0 k0 else b0
            let c1 := if masked then aFxXorInt b1 k1 else b1
            ws_checked_ws_close_code_valid_p_typed (c0 * 256 + c1) = true ∧
            Rfc3629Valid (wsUnmaskedSlice buf (pos + hlen + 2) 2 masked k0 k1 k2 k3 (plen - 2).toNat))) := by
  have hhb := ws_hdr_decode_bounds_and_monotonicity buf pos endv arsv maxp reqm rejm
  unfold ws_checked_ws_validate_frame_typed
  cases hr : ws_checked_ws_read_frame_hdr_typed buf pos endv reqm rejm arsv maxp with
  | ws_checked_wshdrres fin rsv op masked plen moff hlen hnext err =>
    rw [hr] at hhb; dsimp only at hhb ⊢
    by_cases he0 : (!decide (err + 0 = 0)) = true
    · simp only [he0, ↓reduceDIte]; intro h
      simp only [Bool.not_eq_true', decide_eq_false_iff_not] at he0; omega
    · simp only [he0, Bool.false_eq_true, ↓reduceDIte]
      have hez : err = 0 := by have := not_bang_eq_true he0; simp only [decide_eq_true_eq] at this; omega
      have hb := hhb hez
      by_cases hsp : (!codec_emit_check_lit_span_typed endv (hnext + 0) (plen + 0)) = true
      · simp only [hsp, ↓reduceDIte]; intro h; omega
      · simp only [hsp, Bool.false_eq_true, ↓reduceDIte]
        have hs := (check_lit_span_iff endv (hnext + 0) (plen + 0)).1 (not_bang_eq_true hsp)
        by_cases h8 : op + 0 = 8
        · simp only [h8, ↓reduceDIte]
          by_cases hp0 : plen + 0 = 0
          · simp only [hp0, ↓reduceDIte]; intro _
            refine ⟨hb.1, by omega, by omega, by omega, hb.2.2.2.2.1,
                    by simp [← h8, hb.2.2.2.2.2.2.2.2.2.1], by simp [hb.2.2.2.2.2.2.2.2.1],
                    fun ho => by have := hb.2.2.2.2.2.2.2.2.2.2.1 (by omega); exact ⟨this.1, by omega⟩,
                    fun _ => ⟨by omega, fun hge => by omega⟩⟩
          · simp only [hp0, ↓reduceDIte]
            by_cases hp1 : plen + 0 < 2
            · simp only [hp1, ↓reduceDIte]; intro h; omega
            · simp only [hp1, ↓reduceDIte]
              let k0 := if _ : masked = true then ws_checked_get_u8_typed buf (moff + 0) else 0
              let k1 := if _ : masked = true then ws_checked_get_u8_typed buf (moff + 0 + 1) else 0
              let k2 := if _ : masked = true then ws_checked_get_u8_typed buf (moff + 0 + 2) else 0
              let k3 := if _ : masked = true then ws_checked_get_u8_typed buf (moff + 0 + 3) else 0
              let c0 := if _ : masked = true then aFxXorInt (ws_checked_get_u8_typed buf (hnext + 0)) k0 else ws_checked_get_u8_typed buf (hnext + 0)
              let c1 := if _ : masked = true then aFxXorInt (ws_checked_get_u8_typed buf (hnext + 0 + 1)) k1 else ws_checked_get_u8_typed buf (hnext + 0 + 1)
              by_cases hcc : (!ws_checked_ws_close_code_valid_p_typed (c0 * 256 + c1)) = true
              · simp only [c0, c1, k0, k1] at hcc
                simp only [hcc, ↓reduceDIte]; intro h; omega
              · have hcc' := hcc
                simp only [c0, c1, k0, k1] at hcc'
                simp only [hcc', Bool.false_eq_true, ↓reduceDIte]
                have hcc_t := not_bang_eq_true hcc
                by_cases hu : (!ws_checked_ws_utf8_valid_loop_typed buf (hnext + 0 + 2) (hnext + 0 + (plen + 0)) 2 masked k0 k1 k2 k3 (plen + 0 - 2) (by omega)) = true
                · have hu' := hu
                  simp only [k0, k1, k2, k3] at hu'
                  simp only [hu', ↓reduceDIte]; intro h; omega
                · have hu' := hu
                  simp only [k0, k1, k2, k3] at hu'
                  simp only [hu', Bool.false_eq_true, ↓reduceDIte]; intro _
                  have hu_t := not_bang_eq_true hu
                  have hne : hnext + 0 = pos + (hlen + 0) := by omega
                  have hme : moff + 0 = moff := by omega
                  have hiff := ws_utf8_valid_iff_rfc3629.1 buf (hnext + 0 + 2) (hnext + 0 + (plen + 0)) 2 (plen + 0 - 2)
                    masked k0 k1 k2 k3 (by omega) (by omega) (by omega) (by omega) (by omega)
                  have hsub : hnext + 0 + (plen + 0) - (hnext + 0 + 2) = plen + 0 - 2 := by omega
                  have hrfc : Rfc3629Valid (wsUnmaskedSlice buf (hnext + 0 + 2) 2 masked k0 k1 k2 k3 (plen + 0 - 2).toNat) := by
                    rw [hsub] at hiff; exact hiff.1 hu_t
                  refine ⟨hb.1, by omega, by omega, by omega, hb.2.2.2.2.1,
                          by simp [← h8, hb.2.2.2.2.2.2.2.2.2.1], by simp [hb.2.2.2.2.2.2.2.2.1],
                          fun ho => by have := hb.2.2.2.2.2.2.2.2.2.2.1 (by omega); exact ⟨this.1, by omega⟩,
                          fun _ => ⟨by omega, fun _ => ⟨by simpa [c0, c1, k0, k1, hne, hme] using hcc_t,
                                                        by simpa [k0, k1, k2, k3, hne, hme] using hrfc⟩⟩⟩
        · simp only [h8, ↓reduceDIte]; intro _
          refine ⟨hb.1, by omega, by omega, by omega, hb.2.2.2.2.1,
                  by simpa using hb.2.2.2.2.2.2.2.2.2.1, by simpa using hb.2.2.2.2.2.2.2.2.1,
                  fun ho => by have := hb.2.2.2.2.2.2.2.2.2.2.1 (by omega); exact ⟨this.1, by omega⟩,
                  fun heq => False.elim heq⟩

/-! ## Section 5: RFC 6455 XOR Masking Exactness & Self-Inverse Involution -/

private theorem mask_key_byte_bounds (idx k0 k1 k2 k3 : Int)
    (hk : 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255) :
    0 ≤ ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 ∧
    ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 ≤ 255 := by
  unfold ws_checked_ws_mask_key_byte_typed; dsimp only
  by_cases h0 : idx.fmod 4 = 0
  · simp only [h0, ↓reduceDIte]; omega
  · by_cases h1 : idx.fmod 4 = 1
    · simp only [h0, h1, show ¬ ((1 : Int) = 0) by decide, ↓reduceDIte]; omega
    · by_cases h2 : idx.fmod 4 = 2
      · simp only [h0, h1, h2, show ¬ ((2 : Int) = 0) by decide, show ¬ ((2 : Int) = 1) by decide, ↓reduceDIte]; omega
      · simp only [h0, h1, h2, ↓reduceDIte]; omega

theorem ws_xor_mask_u8_involution (out1 out2 src : List Int) (wp1 wp2 sp n k0 k1 k2 k3 : Int)
    (hsrc : 0 ≤ sp ∧ 0 ≤ n ∧ sp + n ≤ aU8VecLenTyped src)
    (ho1 : 0 ≤ wp1 ∧ wp1 + n ≤ aU8VecLenTyped out1)
    (ho2 : 0 ≤ wp2 ∧ wp2 + n ≤ aU8VecLenTyped out2)
    (hk : 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255) :
    let m1 := ws_checked_ws_xor_mask_u8_typed out1 wp1 src sp n k0 k1 k2 k3
    let m2 := ws_checked_ws_xor_mask_u8_typed out2 wp2 m1 wp1 n k0 k1 k2 k3
    aU8VecLenTyped m1 = aU8VecLenTyped out1 ∧
    aU8VecLenTyped m2 = aU8VecLenTyped out2 ∧
    (∀ j, 0 ≤ j → j < n → aU8VecRefTyped m2 (wp2 + j) = aU8VecRefTyped src (sp + j)) := by
  have hloop : ∀ (m : Nat) (out : List Int) (wp : Int) (s : List Int) (sp0 idx : Int),
      0 ≤ wp → wp + (m : Int) ≤ aU8VecLenTyped out →
      0 ≤ sp0 → sp0 + (m : Int) ≤ aU8VecLenTyped s →
      let w := ws_checked_ws_xor_mask_loop_typed out wp s sp0 idx (m : Int) k0 k1 k2 k3 (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (m : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      (∀ j, 0 ≤ j → j < (m : Int) →
        aU8VecRefTyped w (wp + j) =
          aFxXorInt (aU8VecRefTyped s (sp0 + j)) (ws_checked_ws_mask_key_byte_typed (idx + j) k0 k1 k2 k3)) := by
    intro m
    induction m with
    | zero =>
      intro out wp s sp0 idx _ _ _ _
      rw [ws_checked_ws_xor_mask_loop_typed]; simp; omega
    | succ m ih =>
      intro out wp s sp0 idx hwp0 hwpf hsp0 hspf
      rw [ws_checked_ws_xor_mask_loop_typed]
      have hc : ((((decide (sp0 ≥ 0)) && (decide (sp0 < aU8VecLenTyped s))) &&
                  (decide (wp ≥ 0))) && (decide (wp < aU8VecLenTyped out))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, hc, ↓reduceDIte,
                 show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
      have hsb := u8Ref_bounds s sp0
      have hkb := mask_key_byte_bounds idx k0 k1 k2 k3 hk
      have hgs : ws_checked_get_u8_typed s sp0 = aU8VecRefTyped s sp0 := ws_get_eq s sp0 hsp0 (by omega)
      have hxb := fxXor_byte_eq hsb.1 hsb.2 hkb.1 hkb.2
      rw [hgs, ws_put_eq out wp _ hwp0 (by omega) hxb.2.1 hxb.2.2]
      have hrec := ih (aU8VecSetTyped out wp (aFxXorInt (aU8VecRefTyped s sp0) (ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3)))
        (wp + 1) s (sp0 + 1) (idx + 1) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
      refine ⟨by rw [hrec.1, u8Len_set], fun j hj ho => ?_, fun j hj0 hj1 => ?_⟩
      · rw [hrec.2.1 j hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
      · by_cases h0 : j = 0
        · subst h0; simp only [Int.add_zero]
          rw [hrec.2.1 wp hwp0 (Or.inl (by omega)), u8Ref_set_same out wp _ hwp0 (by omega) hxb.2.1 hxb.2.2]
        · have := hrec.2.2 (j - 1) (by omega) (by omega)
          rw [show wp + 1 + (j - 1) = wp + j by omega, show sp0 + 1 + (j - 1) = sp0 + j by omega,
              show idx + 1 + (j - 1) = idx + j by omega] at this
          exact this
  dsimp only
  have hn_eq : (n.toNat : Int) = n := by omega
  have hsp_s : codec_emit_check_lit_span_typed (aU8VecLenTyped src) sp n = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg src, hsrc.1, by omega, hsrc.2.1, by omega⟩
  have hsp_o1 : codec_emit_check_lit_span_typed (aU8VecLenTyped out1) wp1 n = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg out1, ho1.1, by omega, hsrc.2.1, by omega⟩
  have hm1 : ws_checked_ws_xor_mask_u8_typed out1 wp1 src sp n k0 k1 k2 k3 =
      ws_checked_ws_xor_mask_loop_typed out1 wp1 src sp 0 (n.toNat : Int) k0 k1 k2 k3 (by omega) := by
    unfold ws_checked_ws_xor_mask_u8_typed
    simp only [hsp_s, hsp_o1, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1, hk.2.2.2.2.1, hk.2.2.2.2.2.1,
               hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, hn_eq, ↓reduceDIte]
  have p1 := hloop n.toNat out1 wp1 src sp 0 ho1.1 (by omega) hsrc.1 (by omega)
  let m1 := ws_checked_ws_xor_mask_u8_typed out1 wp1 src sp n k0 k1 k2 k3
  have hl1 : aU8VecLenTyped m1 = aU8VecLenTyped out1 := by
    change aU8VecLenTyped (ws_checked_ws_xor_mask_u8_typed out1 wp1 src sp n k0 k1 k2 k3) = _
    rw [hm1]; exact p1.1
  have hsp_m1 : codec_emit_check_lit_span_typed (aU8VecLenTyped m1) wp1 n = true := by
    rw [hl1]; exact hsp_o1
  have hsp_o2 : codec_emit_check_lit_span_typed (aU8VecLenTyped out2) wp2 n = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg out2, ho2.1, by omega, hsrc.2.1, by omega⟩
  have hm2 : ws_checked_ws_xor_mask_u8_typed out2 wp2 m1 wp1 n k0 k1 k2 k3 =
      ws_checked_ws_xor_mask_loop_typed out2 wp2 m1 wp1 0 (n.toNat : Int) k0 k1 k2 k3 (by omega) := by
    rw [ws_checked_ws_xor_mask_u8_typed]
    simp only [hsp_m1, hsp_o2, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1, hk.2.2.2.2.1, hk.2.2.2.2.2.1,
               hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, hn_eq, ↓reduceDIte]
  have p2 := hloop n.toNat out2 wp2 m1 wp1 0 ho2.1 (by omega) ho1.1 (by rw [hl1]; omega)
  refine ⟨hl1, by change aU8VecLenTyped (ws_checked_ws_xor_mask_u8_typed out2 wp2 m1 wp1 n k0 k1 k2 k3) = _; rw [hm2]; exact p2.1, fun j hj0 hj1 => ?_⟩
  change aU8VecRefTyped (ws_checked_ws_xor_mask_u8_typed out2 wp2 m1 wp1 n k0 k1 k2 k3) (wp2 + j) = _
  rw [hm2, p2.2.2 j hj0 (by omega)]
  change aFxXorInt (aU8VecRefTyped (ws_checked_ws_xor_mask_u8_typed out1 wp1 src sp n k0 k1 k2 k3) (wp1 + j)) _ = _
  rw [hm1, p1.2.2 j hj0 (by omega)]
  have hsb := u8Ref_bounds src (sp + j)
  have hkb := mask_key_byte_bounds (0 + j) k0 k1 k2 k3 hk
  exact fxXor_byte_involution hsb.1 hsb.2 hkb.1 hkb.2

private theorem list_eq_of_u8Ref_eq (a b : List Int)
    (hlen : a.length = b.length)
    (ha : ∀ i (hi : i < a.length), 0 ≤ a[i] ∧ a[i] ≤ 255)
    (hb : ∀ i (hi : i < b.length), 0 ≤ b[i] ∧ b[i] ≤ 255)
    (href : ∀ j, 0 ≤ j → j < (a.length : Int) → aU8VecRefTyped a j = aU8VecRefTyped b j) :
    a = b := by
  apply List.ext_getElem hlen
  intro i hi1 hi2
  have hr := href (i : Int) (by omega) (by omega)
  unfold aU8VecRefTyped at hr
  simp only [show ¬ ((i : Int) < 0) by omega, show (i : Int).toNat = i from Int.toNat_natCast i,
             List.getElem?_eq_getElem hi1, List.getElem?_eq_getElem hi2, Option.getD_some, ↓reduceIte] at hr
  rw [u8Wrap_of_range (ha i hi1).1 (ha i hi1).2, u8Wrap_of_range (hb i hi2).1 (hb i hi2).2] at hr
  exact hr

private theorem u8Set_preserves_bytes (xs : List Int) (i v : Int)
    (hxs : ∀ k (hk : k < xs.length), 0 ≤ xs[k] ∧ xs[k] ≤ 255) :
    ∀ k (hk : k < (aU8VecSetTyped xs i v).length), 0 ≤ (aU8VecSetTyped xs i v)[k] ∧ (aU8VecSetTyped xs i v)[k] ≤ 255 := by
  unfold aU8VecSetTyped; dsimp only
  split
  · split
    · exact hxs
    · intro k hk
      by_cases he : k = (i + Int.ofNat xs.length).toNat
      · subst he; rw [List.getElem_set_self]; unfold aU8Wrap; omega
      · rw [List.getElem_set_ne (Ne.symm he)]; exact hxs k (by simpa using hk)
  · intro k hk
    by_cases he : k = i.toNat
    · subst he; rw [List.getElem_set_self]; unfold aU8Wrap; omega
    · rw [List.getElem_set_ne (Ne.symm he)]; exact hxs k (by simpa using hk)

private theorem xor_mask_loop_preserves_bytes (m : Nat) :
    ∀ (out : List Int) (wp : Int) (src : List Int) (sp idx k0 k1 k2 k3 : Int),
      (∀ k (hk : k < out.length), 0 ≤ out[k] ∧ out[k] ≤ 255) →
      let w := ws_checked_ws_xor_mask_loop_typed out wp src sp idx (m : Int) k0 k1 k2 k3 (by omega)
      ∀ k (hk : k < w.length), 0 ≤ w[k] ∧ w[k] ≤ 255 := by
  induction m with
  | zero => intro out _ _ _ _ _ _ _ _ ho; rw [ws_checked_ws_xor_mask_loop_typed]; simp; exact ho
  | succ m ih =>
    intro out wp src sp idx k0 k1 k2 k3 ho
    rw [ws_checked_ws_xor_mask_loop_typed]
    simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte,
               show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
    split
    · apply ih; unfold ws_checked_put_u8_typed; split
      · exact u8Set_preserves_bytes out wp _ ho
      · exact ho
    · exact ho

theorem ws_mask_bytes_involution (payload : List Int) (k0 k1 k2 k3 : Int)
    (hlen : aU8VecLenTyped payload ≤ 67108864)
    (hbytes : ∀ i (hi : i < payload.length), 0 ≤ payload[i] ∧ payload[i] ≤ 255)
    (hk : 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255) :
    ws_checked_ws_mask_bytes_typed (ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3) k0 k1 k2 k3 = payload := by
  have hln := u8Len_nonneg payload
  have hlen_nat : aU8VecLenTyped payload = (payload.length : Int) := Int.ofNat_eq_natCast _
  let zbuf := aU8VecMakeTyped (aU8VecLenTyped payload) 0
  let m1 := ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3
  have h1 : m1 = ws_checked_ws_xor_mask_u8_typed zbuf 0 payload 0 (aU8VecLenTyped payload) k0 k1 k2 k3 := by
    change ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3 = _
    rw [ws_checked_ws_mask_bytes_typed]
    simp only [show (((((((((decide (aU8VecLenTyped payload ≥ 0) && decide (aU8VecLenTyped payload ≤ 67108864)) &&
                 decide (k0 ≥ 0)) && decide (k0 ≤ 255)) && decide (k1 ≥ 0)) && decide (k1 ≤ 255)) &&
               decide (k2 ≥ 0)) && decide (k2 ≤ 255)) && decide (k3 ≥ 0)) && decide (k3 ≤ 255)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rfl
  have hinv := ws_xor_mask_u8_involution zbuf zbuf payload 0 0 0 (aU8VecLenTyped payload) k0 k1 k2 k3
    ⟨by omega, hln, by omega⟩
    ⟨by omega, by rw [u8Len_make _ _ hln]; omega⟩
    ⟨by omega, by rw [u8Len_make _ _ hln]; omega⟩ hk
  have hlen1 : aU8VecLenTyped m1 = aU8VecLenTyped payload := by
    rw [h1, hinv.1, u8Len_make _ _ hln]
  have h2 : ws_checked_ws_mask_bytes_typed m1 k0 k1 k2 k3 =
      ws_checked_ws_xor_mask_u8_typed zbuf 0 m1 0 (aU8VecLenTyped payload) k0 k1 k2 k3 := by
    rw [ws_checked_ws_mask_bytes_typed]; rw [hlen1]
    simp only [show (((((((((decide (aU8VecLenTyped payload ≥ 0) && decide (aU8VecLenTyped payload ≤ 67108864)) &&
                 decide (k0 ≥ 0)) && decide (k0 ≤ 255)) && decide (k1 ≥ 0)) && decide (k1 ≤ 255)) &&
               decide (k2 ≥ 0)) && decide (k2 ≤ 255)) && decide (k3 ≥ 0)) && decide (k3 ≤ 255)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rfl
  change ws_checked_ws_mask_bytes_typed m1 k0 k1 k2 k3 = payload
  rw [h2, h1]
  let m1' := ws_checked_ws_xor_mask_u8_typed zbuf 0 payload 0 (aU8VecLenTyped payload) k0 k1 k2 k3
  let res := ws_checked_ws_xor_mask_u8_typed zbuf 0 m1' 0 (aU8VecLenTyped payload) k0 k1 k2 k3
  have hlen2 : res.length = payload.length := by
    have h : aU8VecLenTyped res = aU8VecLenTyped zbuf := hinv.2.1
    rw [u8Len_make _ _ hln, hlen_nat, show aU8VecLenTyped res = (res.length : Int) from Int.ofNat_eq_natCast _] at h
    omega
  have hmake_bytes : ∀ k (hk0 : k < zbuf.length), 0 ≤ zbuf[k] ∧ zbuf[k] ≤ 255 := by
    intro k hk0; dsimp only [zbuf] at hk0 ⊢; unfold aU8VecMakeTyped at hk0 ⊢
    simp only [show ¬ (aU8VecLenTyped payload < 0) by omega, ↓reduceIte, List.getElem_replicate]
    unfold aU8Wrap; omega
  have hres_bytes : ∀ i (hi : i < res.length), 0 ≤ res[i] ∧ res[i] ≤ 255 := by
    have hne : ((aU8VecLenTyped payload).toNat : Int) = aU8VecLenTyped payload := by omega
    have hres_eq : res = ws_checked_ws_xor_mask_loop_typed zbuf 0 m1' 0 0 ((aU8VecLenTyped payload).toNat : Int) k0 k1 k2 k3 (by omega) := by
      change ws_checked_ws_xor_mask_u8_typed zbuf 0 m1' 0 (aU8VecLenTyped payload) k0 k1 k2 k3 = _
      rw [ws_checked_ws_xor_mask_u8_typed]
      have hlz : aU8VecLenTyped zbuf = aU8VecLenTyped payload := u8Len_make _ _ hln
      have hlm1 : aU8VecLenTyped m1' = aU8VecLenTyped payload := (hinv.1).trans hlz
      have hspz : codec_emit_check_lit_span_typed (aU8VecLenTyped zbuf) 0 (aU8VecLenTyped payload) = true :=
        (check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, hln, by omega⟩
      have hspm : codec_emit_check_lit_span_typed (aU8VecLenTyped m1') 0 (aU8VecLenTyped payload) = true :=
        (check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, hln, by omega⟩
      simp only [hspm, hspz, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1, hk.2.2.2.2.1, hk.2.2.2.2.2.1,
                 hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, hne, ↓reduceDIte]
    rw [hres_eq]
    exact xor_mask_loop_preserves_bytes (aU8VecLenTyped payload).toNat zbuf 0 m1' 0 0 k0 k1 k2 k3 hmake_bytes
  apply list_eq_of_u8Ref_eq res payload hlen2 hres_bytes hbytes
  intro j hj0 hj1
  have h := hinv.2.2 j hj0 (by rw [hlen_nat, ← hlen2]; exact hj1)
  simpa only [Int.zero_add] using h

theorem ws_xor_mask_u8_exact_key_schedule (out src : List Int) (wp sp n k0 k1 k2 k3 : Int)
    (hsrc : 0 ≤ sp ∧ 0 ≤ n ∧ sp + n ≤ aU8VecLenTyped src)
    (ho : 0 ≤ wp ∧ wp + n ≤ aU8VecLenTyped out)
    (hk : 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255) :
    let m := ws_checked_ws_xor_mask_u8_typed out wp src sp n k0 k1 k2 k3
    aU8VecLenTyped m = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + n ≤ j) → aU8VecRefTyped m j = aU8VecRefTyped out j) ∧
    (∀ j, 0 ≤ j → j < n →
      aU8VecRefTyped m (wp + j) =
        aFxXorInt (aU8VecRefTyped src (sp + j))
          (if j % 4 = 0 then k0 else if j % 4 = 1 then k1 else if j % 4 = 2 then k2 else k3)) := by
  have hkey : ∀ idx, 0 ≤ idx →
      ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3 =
        (if idx % 4 = 0 then k0 else if idx % 4 = 1 then k1 else if idx % 4 = 2 then k2 else k3) := by
    intro idx _
    unfold ws_checked_ws_mask_key_byte_typed
    rw [fmod_pos_eq idx 4 (by omega)]
    rfl
  have hloop : ∀ (m : Nat) (o : List Int) (wp0 : Int) (s : List Int) (sp0 idx : Int),
      0 ≤ wp0 → wp0 + (m : Int) ≤ aU8VecLenTyped o →
      0 ≤ sp0 → sp0 + (m : Int) ≤ aU8VecLenTyped s → 0 ≤ idx →
      let w := ws_checked_ws_xor_mask_loop_typed o wp0 s sp0 idx (m : Int) k0 k1 k2 k3 (by omega)
      aU8VecLenTyped w = aU8VecLenTyped o ∧
      (∀ j, 0 ≤ j → (j < wp0 ∨ wp0 + (m : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped o j) ∧
      (∀ j, 0 ≤ j → j < (m : Int) →
        aU8VecRefTyped w (wp0 + j) =
          aFxXorInt (aU8VecRefTyped s (sp0 + j))
            (if (idx + j) % 4 = 0 then k0 else if (idx + j) % 4 = 1 then k1 else if (idx + j) % 4 = 2 then k2 else k3)) := by
    intro m; induction m with
    | zero => intro o wp0 s sp0 idx _ _ _ _ _; rw [ws_checked_ws_xor_mask_loop_typed]; simp; omega
    | succ m ih =>
      intro o wp0 s sp0 idx hwp0 hwpf hsp0 hspf hidx
      rw [ws_checked_ws_xor_mask_loop_typed]
      have hc : ((((decide (sp0 ≥ 0)) && (decide (sp0 < aU8VecLenTyped s))) &&
                  (decide (wp0 ≥ 0))) && (decide (wp0 < aU8VecLenTyped o))) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp only [show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, hc, ↓reduceDIte,
                 show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
      have hsb := u8Ref_bounds s sp0
      have hkb := mask_key_byte_bounds idx k0 k1 k2 k3 hk
      have hgs : ws_checked_get_u8_typed s sp0 = aU8VecRefTyped s sp0 := ws_get_eq s sp0 hsp0 (by omega)
      have hxb := fxXor_byte_eq hsb.1 hsb.2 hkb.1 hkb.2
      rw [hgs, ws_put_eq o wp0 _ hwp0 (by omega) hxb.2.1 hxb.2.2]
      have hrec := ih (aU8VecSetTyped o wp0 (aFxXorInt (aU8VecRefTyped s sp0) (ws_checked_ws_mask_key_byte_typed idx k0 k1 k2 k3)))
        (wp0 + 1) s (sp0 + 1) (idx + 1) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega) (by omega)
      refine ⟨by rw [hrec.1, u8Len_set], fun j hj ho' => ?_, fun j hj0 hj1 => ?_⟩
      · rw [hrec.2.1 j hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
      · by_cases h0 : j = 0
        · subst h0; simp only [Int.add_zero]
          rw [hrec.2.1 wp0 hwp0 (Or.inl (by omega)), u8Ref_set_same o wp0 _ hwp0 (by omega) hxb.2.1 hxb.2.2, hkey idx hidx]
        · have := hrec.2.2 (j - 1) (by omega) (by omega)
          rw [show wp0 + 1 + (j - 1) = wp0 + j by omega, show sp0 + 1 + (j - 1) = sp0 + j by omega,
              show idx + 1 + (j - 1) = idx + j by omega] at this
          exact this
  dsimp only
  have hn_eq : (n.toNat : Int) = n := by omega
  have hsp_s : codec_emit_check_lit_span_typed (aU8VecLenTyped src) sp n = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg src, hsrc.1, by omega, hsrc.2.1, by omega⟩
  have hsp_o : codec_emit_check_lit_span_typed (aU8VecLenTyped out) wp n = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg out, ho.1, by omega, hsrc.2.1, by omega⟩
  have hm : ws_checked_ws_xor_mask_u8_typed out wp src sp n k0 k1 k2 k3 =
      ws_checked_ws_xor_mask_loop_typed out wp src sp 0 (n.toNat : Int) k0 k1 k2 k3 (by omega) := by
    unfold ws_checked_ws_xor_mask_u8_typed
    simp only [hsp_s, hsp_o, hk.1, hk.2.1, hk.2.2.1, hk.2.2.2.1, hk.2.2.2.2.1, hk.2.2.2.2.2.1,
               hk.2.2.2.2.2.2.1, hk.2.2.2.2.2.2.2, decide_true, hn_eq, ↓reduceDIte]
  rw [hm]
  have hp := hloop n.toNat out wp src sp 0 ho.1 (by omega) hsrc.1 (by omega) (by omega)
  refine ⟨hp.1, fun j hj ho' => hp.2.1 j hj (by omega), fun j hj0 hj1 => ?_⟩
  simpa only [Int.zero_add] using hp.2.2 j hj0 (by omega)

theorem ws_mask_bytes_exact_key_schedule (payload : List Int) (k0 k1 k2 k3 : Int)
    (hlen : aU8VecLenTyped payload ≤ 67108864)
    (hk : 0 ≤ k0 ∧ k0 ≤ 255 ∧ 0 ≤ k1 ∧ k1 ≤ 255 ∧ 0 ≤ k2 ∧ k2 ≤ 255 ∧ 0 ≤ k3 ∧ k3 ≤ 255) :
    let m := ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3
    aU8VecLenTyped m = aU8VecLenTyped payload ∧
    (∀ j, 0 ≤ j → j < aU8VecLenTyped payload →
      aU8VecRefTyped m j =
        aFxXorInt (aU8VecRefTyped payload j)
          (if j % 4 = 0 then k0 else if j % 4 = 1 then k1 else if j % 4 = 2 then k2 else k3)) := by
  have hln := u8Len_nonneg payload
  let zbuf := aU8VecMakeTyped (aU8VecLenTyped payload) 0
  have hlz : aU8VecLenTyped zbuf = aU8VecLenTyped payload := u8Len_make _ _ hln
  have hm : ws_checked_ws_mask_bytes_typed payload k0 k1 k2 k3 =
      ws_checked_ws_xor_mask_u8_typed zbuf 0 payload 0 (aU8VecLenTyped payload) k0 k1 k2 k3 := by
    rw [ws_checked_ws_mask_bytes_typed]
    simp only [show (((((((((decide (aU8VecLenTyped payload ≥ 0) && decide (aU8VecLenTyped payload ≤ 67108864)) &&
                 decide (k0 ≥ 0)) && decide (k0 ≤ 255)) && decide (k1 ≥ 0)) && decide (k1 ≤ 255)) &&
               decide (k2 ≥ 0)) && decide (k2 ≤ 255)) && decide (k3 ≥ 0)) && decide (k3 ≤ 255)) = true by
                 simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    rfl
  dsimp only; rw [hm]
  have hx := ws_xor_mask_u8_exact_key_schedule zbuf payload 0 0 (aU8VecLenTyped payload) k0 k1 k2 k3
    ⟨by omega, hln, by omega⟩ ⟨by omega, by rw [hlz]; omega⟩ hk
  exact ⟨hx.1.trans hlz, fun j hj0 hj1 => by simpa only [Int.zero_add] using hx.2.2 j hj0 hj1⟩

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
