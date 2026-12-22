/-
  DnsCheckedProof: Mechanically checked Lean 4.36.0 (Init-only, 0 sorry, 0 sorryAx)
  formal proofs for `lib/dns_checked.aln` (RFC 1035 / RFC 6891 EDNS0 checked wire codec),
  extracted directly into `DnsCheckedExtracted.lean`.
  Attribution: Clean-room checked-wire pattern inspired by `anthropics/rattle`
  (`https://github.com/anthropics/rattle`, Anthropic PBC, Apache-2.0).
-/
import AlienPrelude
import DnsCheckedExtracted

namespace DnsCheckedProof
open AlienPrelude DnsCheckedExtracted
set_option linter.unusedSectionVars false
set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

/-! ## Shared Byte-Buffer, Slice & Big-Endian Helpers -/

private theorem u8Wrap_of_range {b : Int} (h0 : 0 ≤ b) (h1 : b ≤ 255) : aU8Wrap b = b := by
  unfold aU8Wrap; have : b % 256 = b := Int.emod_eq_of_lt h0 (by omega); omega

private theorem u8Len_nonneg (xs : List Int) : 0 ≤ aU8VecLenTyped xs := by
  unfold aU8VecLenTyped; exact Int.natCast_nonneg _

private theorem u8Len_set (xs : List Int) (i v : Int) :
    aU8VecLenTyped (aU8VecSetTyped xs i v) = aU8VecLenTyped xs := by
  unfold aU8VecLenTyped aU8VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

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

private theorem dns_get_eq (xs : List Int) (i : Int) (h0 : 0 ≤ i) (h1 : i < aU8VecLenTyped xs) :
    dns_checked_get_u8_typed xs i = aU8VecRefTyped xs i := by
  unfold dns_checked_get_u8_typed
  simp only [show ((decide (i ≥ 0)) && (decide (i < aU8VecLenTyped xs))) = true by
               simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]

private theorem dns_get_bounds (xs : List Int) (i : Int) :
    0 ≤ dns_checked_get_u8_typed xs i ∧ dns_checked_get_u8_typed xs i ≤ 255 := by
  unfold dns_checked_get_u8_typed; split
  · exact u8Ref_bounds xs i
  · omega

private theorem dns_put_eq (xs : List Int) (wp b : Int) (h0 : 0 ≤ wp)
    (h1 : wp < aU8VecLenTyped xs) (hb0 : 0 ≤ b) (hb1 : b ≤ 255) :
    dns_checked_put_u8_typed xs wp b = aU8VecSetTyped xs wp b := by
  unfold dns_checked_put_u8_typed
  simp only [show ((((decide (wp ≥ 0)) && (decide (wp < aU8VecLenTyped xs))) && (decide (b ≥ 0))) &&
                   (decide (b ≤ 255))) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega,
             ↓reduceDIte]

private theorem dns_get_u16be_bounds (xs : List Int) (pos : Int) :
    0 ≤ dns_checked_get_u16be_typed xs pos ∧ dns_checked_get_u16be_typed xs pos ≤ 65535 := by
  unfold dns_checked_get_u16be_typed; dsimp only; split
  · have h0 := u8Ref_bounds xs pos; have h1 := u8Ref_bounds xs (pos + 1); omega
  · omega

private theorem dns_get_u32be_bounds (xs : List Int) (pos : Int) :
    0 ≤ dns_checked_get_u32be_typed xs pos ∧ dns_checked_get_u32be_typed xs pos ≤ 4294967295 := by
  unfold dns_checked_get_u32be_typed; dsimp only; split
  · have h0 := u8Ref_bounds xs pos; have h1 := u8Ref_bounds xs (pos + 1)
    have h2 := u8Ref_bounds xs (pos + 2); have h3 := u8Ref_bounds xs (pos + 3); omega
  · omega

private theorem dns_put_u16be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 65535) (hwp0 : 0 ≤ wp) (hfit : wp + 2 ≤ aU8VecLenTyped xs) :
    let w := dns_checked_put_u16be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 2 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    dns_checked_get_u16be_typed w wp = v := by
  dsimp only
  have hln := u8Len_nonneg xs
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped xs) wp 2 = true :=
    (check_lit_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  have hw : dns_checked_put_u16be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256) := by
    unfold dns_checked_put_u16be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte, fdiv_pos_eq v 256 (by omega), fmod_pos_eq v 256 (by omega)]
    rw [dns_put_eq xs wp (v / 256) hwp0 (by omega) (by omega) (by omega),
        dns_put_eq _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256)) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold dns_checked_get_u16be_typed
    have hgd : ((((decide (wp ≥ 0) && decide (wp < aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256)))) &&
                  decide (wp + 1 ≥ 0)) && decide (wp + 1 < aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped xs wp (v / 256)) (wp + 1) (v % 256))))) = true := by
      rw [hlen]; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hgd, ↓reduceDIte]
    rw [u8Ref_set_ne _ (wp + 1) wp _ (by omega) hwp0 (by omega),
        u8Ref_set_same xs wp (v / 256) hwp0 (by omega) (by omega) (by omega),
        u8Ref_set_same _ (wp + 1) (v % 256) (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)]
    omega

private theorem dns_put_u32be_props (xs : List Int) (wp v : Int)
    (hv0 : 0 ≤ v) (hv1 : v ≤ 4294967295) (hwp0 : 0 ≤ wp) (hfit : wp + 4 ≤ aU8VecLenTyped xs) :
    let w := dns_checked_put_u32be_typed xs wp v
    aU8VecLenTyped w = aU8VecLenTyped xs ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 4 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped xs j) ∧
    dns_checked_get_u32be_typed w wp = v := by
  dsimp only
  have hln := u8Len_nonneg xs
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped xs) wp 4 = true :=
    (check_lit_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  let b0 := v / 16777216
  let b1 := (v / 65536) % 256
  let b2 := (v / 256) % 256
  let b3 := v % 256
  have hw : dns_checked_put_u32be_typed xs wp v =
      aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3 := by
    unfold dns_checked_put_u32be_typed
    simp only [hv0, hv1, hsp, ↓reduceDIte,
               fdiv_pos_eq v 16777216 (by omega), fdiv_pos_eq v 65536 (by omega),
               fdiv_pos_eq v 256 (by omega), fmod_pos_eq _ 256 (by omega)]
    change dns_checked_put_u8_typed (dns_checked_put_u8_typed (dns_checked_put_u8_typed (dns_checked_put_u8_typed xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3 = _
    rw [dns_put_eq xs wp b0 hwp0 (by omega) (by omega) (by omega),
        dns_put_eq _ (wp + 1) b1 (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega),
        dns_put_eq _ (wp + 2) b2 (by omega) (by rw [u8Len_set, u8Len_set]; omega) (by omega) (by omega),
        dns_put_eq _ (wp + 3) b3 (by omega) (by rw [u8Len_set, u8Len_set, u8Len_set]; omega) (by omega) (by omega)]
  rw [hw]
  have hlen : aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3) = aU8VecLenTyped xs := by
    rw [u8Len_set, u8Len_set, u8Len_set, u8Len_set]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · rw [u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ (by omega) hj (by omega),
        u8Ref_set_ne _ _ _ _ (by omega) hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
  · unfold dns_checked_get_u32be_typed
    have hgd : ((((((((decide (wp ≥ 0) && decide (wp < aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3))) &&
                    decide (wp + 1 ≥ 0)) && decide (wp + 1 < aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3))) &&
                  decide (wp + 2 ≥ 0)) && decide (wp + 2 < aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3))) &&
                decide (wp + 3 ≥ 0)) && decide (wp + 3 < aU8VecLenTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped (aU8VecSetTyped xs wp b0) (wp + 1) b1) (wp + 2) b2) (wp + 3) b3)))) = true := by
      rw [hlen]; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [hgd, ↓reduceDIte]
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

private theorem copy_u8_span_props (k : Nat) :
    ∀ (out : List Int) (wp : Int) (src : List Int) (sp : Int),
      0 ≤ wp → wp + (k : Int) ≤ aU8VecLenTyped out →
      0 ≤ sp → sp + (k : Int) ≤ aU8VecLenTyped src →
      let w := dns_checked_copy_u8_span_typed out wp src sp (k : Int) (by omega)
      aU8VecLenTyped w = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + (k : Int) ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
      (∀ j, 0 ≤ j → j < (k : Int) → aU8VecRefTyped w (wp + j) = aU8VecRefTyped src (sp + j)) := by
  induction k with
  | zero =>
    intro out wp src sp _ _ _ _
    rw [dns_checked_copy_u8_span_typed]; simp; omega
  | succ k ih =>
    intro out wp src sp hwp0 hwpf hsp0 hspf
    rw [dns_checked_copy_u8_span_typed]
    have hc : ((((decide (sp ≥ 0)) && (decide (sp < aU8VecLenTyped src))) &&
                (decide (wp ≥ 0))) && (decide (wp < aU8VecLenTyped out))) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, hc, ↓reduceDIte,
               show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
    have hb := u8Ref_bounds src sp
    rw [dns_put_eq out wp (aU8VecRefTyped src sp) hwp0 (by omega) hb.1 hb.2]
    have hrec := ih (aU8VecSetTyped out wp (aU8VecRefTyped src sp)) (wp + 1) src (sp + 1)
      (by omega) (by rw [u8Len_set]; omega) (by omega) (by omega)
    refine ⟨by rw [hrec.1, u8Len_set], fun j hj ho => ?_, fun j hj0 hj1 => ?_⟩
    · rw [hrec.2.1 j hj (by omega), u8Ref_set_ne _ _ _ _ hwp0 hj (by omega)]
    · by_cases h0 : j = 0
      · subst h0; simp only [Int.add_zero]
        rw [hrec.2.1 wp hwp0 (Or.inl (by omega)), u8Ref_set_same out wp _ hwp0 (by omega) hb.1 hb.2]
      · have := hrec.2.2 (j - 1) (by omega) (by omega)
        rw [show wp + 1 + (j - 1) = wp + j by omega, show sp + 1 + (j - 1) = sp + j by omega] at this
        exact this

/-! ## Section 1: Label Tag Classification & 12-Byte Header Soundness -/

theorem dns_label_tag_partition (b : Int) :
    ((0 ≤ b ∧ b ≤ 63) → dns_checked_dns_label_tag_typed b = 0) ∧
    ((64 ≤ b ∧ b ≤ 127) → dns_checked_dns_label_tag_typed b = 1) ∧
    ((128 ≤ b ∧ b ≤ 191) → dns_checked_dns_label_tag_typed b = 2) ∧
    ((192 ≤ b ∧ b ≤ 255) → dns_checked_dns_label_tag_typed b = 3) ∧
    ((b < 0 ∨ b > 255) → dns_checked_dns_label_tag_typed b = -1) := by
  unfold dns_checked_dns_label_tag_typed
  simp only [fdiv_pos_eq b 64 (by omega)]
  refine ⟨fun h => ?_, fun h => ?_, fun h => ?_, fun h => ?_, fun h => ?_⟩ <;>
    (split <;> simp_all [Bool.or_eq_true, decide_eq_true_eq] <;> omega)

theorem dns_header_roundtrip (out : List Int) (wp endv id flags qd an ns ar : Int)
    (hid : 0 ≤ id ∧ id ≤ 65535) (hfl : 0 ≤ flags ∧ flags ≤ 65535)
    (hqd : 0 ≤ qd ∧ qd ≤ 65535) (han : 0 ≤ an ∧ an ≤ 65535)
    (hns : 0 ≤ ns ∧ ns ≤ 65535) (har : 0 ≤ ar ∧ ar ≤ 65535)
    (hwp0 : 0 ≤ wp) (hfit : wp + 12 ≤ endv) (hend : endv ≤ aU8VecLenTyped out) :
    let w := dns_checked_dns_write_header_typed out wp id flags qd an ns ar
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + 12 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    dns_checked_dns_read_header_typed w wp endv =
      DnsCheckedDnshdrres.dns_checked_dnshdrres id flags qd an ns ar (wp + 12) := by
  dsimp only
  have hln := u8Len_nonneg out
  have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped out) wp 12 = true :=
    (check_lit_span_iff _ _ _).2 ⟨hln, hwp0, by omega, by omega, by omega⟩
  let w0 := dns_checked_put_u16be_typed out wp id
  let w1 := dns_checked_put_u16be_typed w0 (wp + 2) flags
  let w2 := dns_checked_put_u16be_typed w1 (wp + 4) qd
  let w3 := dns_checked_put_u16be_typed w2 (wp + 6) an
  let w4 := dns_checked_put_u16be_typed w3 (wp + 8) ns
  let w5 := dns_checked_put_u16be_typed w4 (wp + 10) ar
  have hwr : dns_checked_dns_write_header_typed out wp id flags qd an ns ar = w5 := by
    unfold dns_checked_dns_write_header_typed
    simp only [show ¬ (id < 0) by omega, show ¬ (id > 65535) by omega,
               show ¬ (flags < 0) by omega, show ¬ (flags > 65535) by omega,
               show ¬ (qd < 0) by omega, show ¬ (qd > 65535) by omega,
               show ¬ (an < 0) by omega, show ¬ (an > 65535) by omega,
               show ¬ (ns < 0) by omega, show ¬ (ns > 65535) by omega,
               show ¬ (ar < 0) by omega, show ¬ (ar > 65535) by omega,
               hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rfl
  rw [hwr]
  have p0 := dns_put_u16be_props out wp id hid.1 hid.2 hwp0 (by omega)
  have p1 := dns_put_u16be_props w0 (wp + 2) flags hfl.1 hfl.2 (by omega) (by rw [show aU8VecLenTyped w0 = aU8VecLenTyped out from p0.1]; omega)
  have p2 := dns_put_u16be_props w1 (wp + 4) qd hqd.1 hqd.2 (by omega) (by rw [show aU8VecLenTyped w1 = aU8VecLenTyped w0 from p1.1, show aU8VecLenTyped w0 = aU8VecLenTyped out from p0.1]; omega)
  have p3 := dns_put_u16be_props w2 (wp + 6) an han.1 han.2 (by omega) (by rw [show aU8VecLenTyped w2 = aU8VecLenTyped w1 from p2.1, show aU8VecLenTyped w1 = aU8VecLenTyped w0 from p1.1, show aU8VecLenTyped w0 = aU8VecLenTyped out from p0.1]; omega)
  have p4 := dns_put_u16be_props w3 (wp + 8) ns hns.1 hns.2 (by omega) (by rw [show aU8VecLenTyped w3 = aU8VecLenTyped w2 from p3.1, show aU8VecLenTyped w2 = aU8VecLenTyped w1 from p2.1, show aU8VecLenTyped w1 = aU8VecLenTyped w0 from p1.1, show aU8VecLenTyped w0 = aU8VecLenTyped out from p0.1]; omega)
  have p5 := dns_put_u16be_props w4 (wp + 10) ar har.1 har.2 (by omega) (by rw [show aU8VecLenTyped w4 = aU8VecLenTyped w3 from p4.1, show aU8VecLenTyped w3 = aU8VecLenTyped w2 from p3.1, show aU8VecLenTyped w2 = aU8VecLenTyped w1 from p2.1, show aU8VecLenTyped w1 = aU8VecLenTyped w0 from p1.1, show aU8VecLenTyped w0 = aU8VecLenTyped out from p0.1]; omega)
  have hlen : aU8VecLenTyped w5 = aU8VecLenTyped out := by
    change aU8VecLenTyped (dns_checked_put_u16be_typed w4 (wp + 10) ar) = _; rw [p5.1, p4.1, p3.1, p2.1, p1.1, p0.1]
  have hget_eq : ∀ (a b : List Int) (p : Int), aU8VecLenTyped a = aU8VecLenTyped b →
      0 ≤ p → p + 2 ≤ aU8VecLenTyped a →
      aU8VecRefTyped a p = aU8VecRefTyped b p → aU8VecRefTyped a (p + 1) = aU8VecRefTyped b (p + 1) →
      dns_checked_get_u16be_typed a p = dns_checked_get_u16be_typed b p := by
    intro a b p hlb hp0 hpf hr0 hr1
    unfold dns_checked_get_u16be_typed
    simp only [hlb, hr0, hr1]
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · exact (p5.2.1 j hj (by omega)).trans <| (p4.2.1 j hj (by omega)).trans <|
      (p3.2.1 j hj (by omega)).trans <| (p2.2.1 j hj (by omega)).trans <|
      (p1.2.1 j hj (by omega)).trans (p0.2.1 j hj (by omega))
  · unfold dns_checked_dns_read_header_typed
    have hsp2 : codec_emit_check_lit_span_typed endv wp 12 = true :=
      (check_lit_span_iff _ _ _).2 ⟨by omega, hwp0, by omega, by omega, by omega⟩
    simp only [hlen, show ¬ (endv < 0) by omega, show ¬ (endv > aU8VecLenTyped out) by omega,
               hsp2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    have gid : dns_checked_get_u16be_typed w5 wp = id := by
      rw [← p0.2.2]; apply hget_eq w5 w0 wp (by rw [hlen, p0.1]) hwp0 (by rw [hlen]; omega)
      · exact (p5.2.1 wp hwp0 (Or.inl (by omega))).trans <| (p4.2.1 wp hwp0 (Or.inl (by omega))).trans <|
          (p3.2.1 wp hwp0 (Or.inl (by omega))).trans <| (p2.2.1 wp hwp0 (Or.inl (by omega))).trans
          (p1.2.1 wp hwp0 (Or.inl (by omega)))
      · exact (p5.2.1 (wp + 1) (by omega) (Or.inl (by omega))).trans <| (p4.2.1 (wp + 1) (by omega) (Or.inl (by omega))).trans <|
          (p3.2.1 (wp + 1) (by omega) (Or.inl (by omega))).trans <| (p2.2.1 (wp + 1) (by omega) (Or.inl (by omega))).trans
          (p1.2.1 (wp + 1) (by omega) (Or.inl (by omega)))
    have gfl : dns_checked_get_u16be_typed w5 (wp + 2) = flags := by
      rw [← p1.2.2]; apply hget_eq w5 w1 (wp + 2) (by rw [hlen, p1.1, p0.1]) (by omega) (by rw [hlen]; omega)
      · exact (p5.2.1 (wp + 2) (by omega) (Or.inl (by omega))).trans <| (p4.2.1 (wp + 2) (by omega) (Or.inl (by omega))).trans <|
          (p3.2.1 (wp + 2) (by omega) (Or.inl (by omega))).trans (p2.2.1 (wp + 2) (by omega) (Or.inl (by omega)))
      · exact (p5.2.1 (wp + 2 + 1) (by omega) (Or.inl (by omega))).trans <| (p4.2.1 (wp + 2 + 1) (by omega) (Or.inl (by omega))).trans <|
          (p3.2.1 (wp + 2 + 1) (by omega) (Or.inl (by omega))).trans (p2.2.1 (wp + 2 + 1) (by omega) (Or.inl (by omega)))
    have gqd : dns_checked_get_u16be_typed w5 (wp + 4) = qd := by
      rw [← p2.2.2]; apply hget_eq w5 w2 (wp + 4) (by rw [hlen, p2.1, p1.1, p0.1]) (by omega) (by rw [hlen]; omega)
      · exact (p5.2.1 (wp + 4) (by omega) (Or.inl (by omega))).trans <| (p4.2.1 (wp + 4) (by omega) (Or.inl (by omega))).trans
          (p3.2.1 (wp + 4) (by omega) (Or.inl (by omega)))
      · exact (p5.2.1 (wp + 4 + 1) (by omega) (Or.inl (by omega))).trans <| (p4.2.1 (wp + 4 + 1) (by omega) (Or.inl (by omega))).trans
          (p3.2.1 (wp + 4 + 1) (by omega) (Or.inl (by omega)))
    have gan : dns_checked_get_u16be_typed w5 (wp + 6) = an := by
      rw [← p3.2.2]; apply hget_eq w5 w3 (wp + 6) (by rw [hlen, p3.1, p2.1, p1.1, p0.1]) (by omega) (by rw [hlen]; omega)
      · exact (p5.2.1 (wp + 6) (by omega) (Or.inl (by omega))).trans (p4.2.1 (wp + 6) (by omega) (Or.inl (by omega)))
      · exact (p5.2.1 (wp + 6 + 1) (by omega) (Or.inl (by omega))).trans (p4.2.1 (wp + 6 + 1) (by omega) (Or.inl (by omega)))
    have gns : dns_checked_get_u16be_typed w5 (wp + 8) = ns := by
      rw [← p4.2.2]; apply hget_eq w5 w4 (wp + 8) p5.1 (by omega) (by rw [hlen]; omega)
      · exact p5.2.1 (wp + 8) (by omega) (Or.inl (by omega))
      · exact p5.2.1 (wp + 8 + 1) (by omega) (Or.inl (by omega))
    rw [gid, gfl, gqd, gan, gns, p5.2.2]

theorem dns_header_truncation_fail_closed (buf : List Int) (pos endv maxb maxq maxrr : Int) (sz : Bool) :
    ((pos < 0 ∨ endv < 0 ∨ endv > aU8VecLenTyped buf ∨ endv - pos < 12) →
      dns_checked_dns_read_header_typed buf pos endv =
        DnsCheckedDnshdrres.dns_checked_dnshdrres 0 0 0 0 0 0 (-1)) ∧
    ((0 ≤ pos ∧ pos ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧ 12 ≤ maxb ∧ 0 ≤ maxq ∧ 0 ≤ maxrr ∧
      endv - pos > maxb) →
      dns_checked_dns_read_header_checked_typed buf pos endv maxb maxq maxrr sz =
        DnsCheckedDnshdrres.dns_checked_dnshdrres 0 0 0 0 0 0 (-2)) ∧
    ((0 ≤ pos ∧ pos ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧ 12 ≤ maxb ∧ 0 ≤ maxq ∧ 0 ≤ maxrr ∧
      endv - pos ≤ maxb ∧ endv - pos < 12) →
      dns_checked_dns_read_header_checked_typed buf pos endv maxb maxq maxrr sz =
        DnsCheckedDnshdrres.dns_checked_dnshdrres 0 0 0 0 0 0 (-1)) := by
  refine ⟨fun h => ?_, fun h => ?_, fun h => ?_⟩
  · unfold dns_checked_dns_read_header_typed
    by_cases h1 : endv < 0
    · simp only [h1, ↓reduceDIte]
    · by_cases h2 : endv > aU8VecLenTyped buf
      · simp only [h1, h2, ↓reduceDIte]
      · have hsp : codec_emit_check_lit_span_typed endv pos 12 = false := by
          cases h0 : codec_emit_check_lit_span_typed endv pos 12 with
          | false => rfl
          | true => have := (check_lit_span_iff _ _ _).1 h0; omega
        simp only [h1, h2, hsp, Bool.not_false, ↓reduceDIte]
  · unfold dns_checked_dns_read_header_checked_typed
    have h1 : ((((((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
                 decide (endv > aU8VecLenTyped buf)) || decide (maxb < 12)) ||
               decide (maxq < 0)) || decide (maxrr < 0)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [h1, Bool.false_eq_true, show endv - pos > maxb by omega, ↓reduceDIte]
  · unfold dns_checked_dns_read_header_checked_typed
    have h1 : ((((((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
                 decide (endv > aU8VecLenTyped buf)) || decide (maxb < 12)) ||
               decide (maxq < 0)) || decide (maxrr < 0)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [h1, Bool.false_eq_true, show ¬ (endv - pos > maxb) by omega,
               show endv - pos < 12 by omega, ↓reduceDIte]

theorem dns_header_read_bounds (buf : List Int) (pos endv : Int) :
    match dns_checked_dns_read_header_typed buf pos endv with
    | .dns_checked_dnshdrres id fl qd an ns ar nx =>
      nx ≥ 0 →
        0 ≤ pos ∧ nx = pos + 12 ∧ nx ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
        0 ≤ id ∧ id ≤ 65535 ∧ 0 ≤ fl ∧ fl ≤ 65535 ∧ 0 ≤ qd ∧ qd ≤ 65535 ∧
        0 ≤ an ∧ an ≤ 65535 ∧ 0 ≤ ns ∧ ns ≤ 65535 ∧ 0 ≤ ar ∧ ar ≤ 65535 := by
  unfold dns_checked_dns_read_header_typed
  by_cases h1 : endv < 0
  · simp only [h1, ↓reduceDIte]; intro h; omega
  · by_cases h2 : endv > aU8VecLenTyped buf
    · simp only [h1, h2, ↓reduceDIte]; intro h; omega
    · cases h3 : codec_emit_check_lit_span_typed endv pos 12 with
      | false => simp only [h1, h2, h3, Bool.not_false, ↓reduceDIte]; intro h; omega
      | true =>
        simp only [h1, h2, h3, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        intro _
        have hsp := (check_lit_span_iff endv pos 12).1 h3
        have h0 := dns_get_u16be_bounds buf pos; have hb1 := dns_get_u16be_bounds buf (pos + 2)
        have hb2 := dns_get_u16be_bounds buf (pos + 4); have hb3 := dns_get_u16be_bounds buf (pos + 6)
        have hb4 := dns_get_u16be_bounds buf (pos + 8); have hb5 := dns_get_u16be_bounds buf (pos + 10)
        refine ⟨by omega, trivial, by omega, by omega, h0.1, h0.2, hb1.1, hb1.2, hb2.1, hb2.2, hb3.1, hb3.2, hb4.1, hb4.2, hb5.1, hb5.2⟩

theorem dns_header_checked_guards (buf : List Int) (pos endv maxb maxq maxrr : Int) (sz : Bool) :
    match dns_checked_dns_read_header_checked_typed buf pos endv maxb maxq maxrr sz with
    | .dns_checked_dnshdrres id fl qd an ns ar nx =>
      nx ≥ 0 →
        0 ≤ pos ∧ nx = pos + 12 ∧ nx ≤ endv ∧ endv ≤ aU8VecLenTyped buf ∧
        endv - pos ≤ maxb ∧ 0 ≤ qd ∧ qd ≤ maxq ∧ 0 ≤ an ∧ 0 ≤ ns ∧ 0 ≤ ar ∧
        an + ns + ar ≤ maxrr ∧ 12 + 5 * qd + 11 * (an + ns + ar) ≤ endv - pos ∧
        (sz = true → (fl / 64) % 2 ≠ 1) := by
  unfold dns_checked_dns_read_header_checked_typed
  by_cases hc1 : ((((((decide (pos < 0) || decide (endv < 0)) || decide (pos > endv)) ||
                     decide (endv > aU8VecLenTyped buf)) || decide (maxb < 12)) ||
                   decide (maxq < 0)) || decide (maxrr < 0)) = true
  · simp only [hc1, ↓reduceDIte]; intro h; omega
  · simp only [hc1, Bool.false_eq_true, ↓reduceDIte]
    by_cases hc2 : endv - pos > maxb
    · simp only [hc2, ↓reduceDIte]; intro h; omega
    · simp only [hc2, ↓reduceDIte]
      by_cases hc3 : endv - pos < 12
      · simp only [hc3, ↓reduceDIte]; intro h; omega
      · simp only [hc3, ↓reduceDIte]
        have hfl := dns_get_u16be_bounds buf (pos + 2)
        have hqd := dns_get_u16be_bounds buf (pos + 4)
        have han := dns_get_u16be_bounds buf (pos + 6)
        have hns := dns_get_u16be_bounds buf (pos + 8)
        have har := dns_get_u16be_bounds buf (pos + 10)
        by_cases hsz : (sz && decide (Int.fmod (Int.fdiv (dns_checked_get_u16be_typed buf (pos + 2)) 64) 2 = 1)) = true
        · simp only [hsz, ↓reduceDIte]; intro h; omega
        · simp only [hsz, Bool.false_eq_true, ↓reduceDIte]
          by_cases hcnt : ((decide (dns_checked_get_u16be_typed buf (pos + 4) > maxq) ||
                            decide (dns_checked_get_u16be_typed buf (pos + 6) + (dns_checked_get_u16be_typed buf (pos + 8) + dns_checked_get_u16be_typed buf (pos + 10)) > maxrr)) ||
                           decide (12 + (5 * dns_checked_get_u16be_typed buf (pos + 4) + 11 * (dns_checked_get_u16be_typed buf (pos + 6) + (dns_checked_get_u16be_typed buf (pos + 8) + dns_checked_get_u16be_typed buf (pos + 10)))) > endv - pos)) = true
          · simp only [hcnt, ↓reduceDIte]; intro h; omega
          · simp only [hcnt, Bool.false_eq_true, ↓reduceDIte]; intro _
            simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hc1 hcnt
            simp only [Bool.and_eq_true, decide_eq_true_eq, fdiv_pos_eq _ 64 (by omega),
                       fmod_pos_eq _ 2 (by omega)] at hsz
            refine ⟨by omega, trivial, by omega, by omega, by omega, hqd.1, by omega,
                    han.1, hns.1, har.1, by omega, by omega, fun hst => by intro heq; exact hsz ⟨hst, by omega⟩⟩

theorem dns_emit_header_checked_sound (id flags qd an ns ar : Int) :
    ((0 ≤ id ∧ id ≤ 65535 ∧ 0 ≤ flags ∧ flags ≤ 65535 ∧ 0 ≤ qd ∧ qd ≤ 65535 ∧
      0 ≤ an ∧ an ≤ 65535 ∧ 0 ≤ ns ∧ ns ≤ 65535 ∧ 0 ≤ ar ∧ ar ≤ 65535) →
      ∃ out,
        dns_checked_dns_emit_header_checked_typed id flags qd an ns ar = ResultResult.result_ok out ∧
        aU8VecLenTyped out = 12 ∧
        dns_checked_dns_read_header_typed out 0 12 =
          DnsCheckedDnshdrres.dns_checked_dnshdrres id flags qd an ns ar 12) ∧
    ((id < 0 ∨ id > 65535 ∨ flags < 0 ∨ flags > 65535 ∨ qd < 0 ∨ qd > 65535 ∨
      an < 0 ∨ an > 65535 ∨ ns < 0 ∨ ns > 65535 ∨ ar < 0 ∨ ar > 65535) →
      ∃ msg, dns_checked_dns_emit_header_checked_typed id flags qd an ns ar = ResultResult.result_err msg) := by
  refine ⟨fun ⟨hi0, hi1, hf0, hf1, hq0, hq1, ha0, ha1, hn0, hn1, hr0, hr1⟩ => ?_, fun hbad => ?_⟩
  · let z := aU8VecMakeTyped 12 0
    have hlz : aU8VecLenTyped z = 12 := by decide
    have hrt := dns_header_roundtrip z 0 12 id flags qd an ns ar
      ⟨hi0, hi1⟩ ⟨hf0, hf1⟩ ⟨hq0, hq1⟩ ⟨ha0, ha1⟩ ⟨hn0, hn1⟩ ⟨hr0, hr1⟩
      (by omega) (by omega) (by rw [hlz]; omega)
    have hok : (((((((((((decide (id < 0) || decide (id > 65535)) || decide (flags < 0)) || decide (flags > 65535)) ||
                   decide (qd < 0)) || decide (qd > 65535)) || decide (an < 0)) || decide (an > 65535)) ||
                 decide (ns < 0)) || decide (ns > 65535)) || decide (ar < 0)) || decide (ar > 65535)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    refine ⟨dns_checked_dns_write_header_typed z 0 id flags qd an ns ar, ?_, hrt.1.trans hlz, by simpa using hrt.2.2⟩
    unfold dns_checked_dns_emit_header_checked_typed
    simp only [hok, Bool.false_eq_true, ↓reduceDIte]; rfl
  · unfold dns_checked_dns_emit_header_checked_typed
    have hb : (((((((((((decide (id < 0) || decide (id > 65535)) || decide (flags < 0)) || decide (flags > 65535)) ||
                  decide (qd < 0)) || decide (qd > 65535)) || decide (an < 0)) || decide (an > 65535)) ||
                decide (ns < 0)) || decide (ns > 65535)) || decide (ar < 0)) || decide (ar > 65535)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    simp only [hb, ↓reduceDIte]; exact ⟨_, rfl⟩

/-! ## Section 2: Compression-Pointer-Safe Domain Name Soundness & Cycle Rejection -/

theorem dns_name_reserved_tag_rejected (buf : List Int) (pos limit mlen mhops : Int)
    (aptr afwd : Bool) (h0 : 0 ≤ pos) (h1 : pos < limit) (h2 : limit ≤ mlen)
    (h3 : mlen ≤ aU8VecLenTyped buf) (hmh0 : 0 ≤ mhops) (hmh1 : mhops ≤ 255)
    (hres : 64 ≤ aU8VecRefTyped buf pos ∧ aU8VecRefTyped buf pos ≤ 191) :
    dns_checked_dns_read_name_typed buf pos limit mlen mhops aptr afwd =
      DnsCheckedDnsnameres.dns_checked_dnsnameres 0 (-1) 0 (-2) := by
  unfold dns_checked_dns_read_name_typed
  have hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
               decide (limit < 0)) || decide (pos > limit)) || decide (limit > mlen)) ||
             decide (mhops < 0)) || decide (mhops > 255)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  rw [dns_checked_dns_read_name_fast_loop_typed]
  have hoob : ((decide (pos < 0) || decide (pos ≥ limit)) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hgt : dns_checked_get_u8_typed buf pos = aU8VecRefTyped buf pos := dns_get_eq buf pos h0 (by omega)
  have htag : dns_checked_dns_label_tag_typed (aU8VecRefTyped buf pos) = 1 ∨
              dns_checked_dns_label_tag_typed (aU8VecRefTyped buf pos) = 2 := by
    have hp := dns_label_tag_partition (aU8VecRefTyped buf pos)
    by_cases h127 : aU8VecRefTyped buf pos ≤ 127
    · exact Or.inl (hp.2.1 ⟨hres.1, h127⟩)
    · exact Or.inr (hp.2.2.1 ⟨by omega, hres.2⟩)
  simp only [Bool.false_eq_true, ↓reduceDIte, show ¬ (129 + mhops ≤ 0) by omega, hoob, hgt,
             show ¬ (aU8VecRefTyped buf pos = 0) by omega]
  rcases htag with h1t | h2t
  · simp only [h1t, show ¬ ((1 : Int) = 0) by decide, show ¬ ((1 : Int) = 3) by decide, ↓reduceDIte]
  · simp only [h2t, show ¬ ((2 : Int) = 0) by decide, show ¬ ((2 : Int) = 3) by decide, ↓reduceDIte]

theorem dns_name_ptr_guards (buf : List Int) (cur bound mlen b hops mhops p0 p1 : Int)
    (aptr afwd : Bool) (hcur0 : 0 ≤ cur) (hb : 192 ≤ b ∧ b ≤ 255) (hh0 : 0 ≤ hops) :
    (aptr = false → dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = -3) ∧
    (aptr = true ∧ (cur + 2 > bound ∨ cur + 1 ≥ aU8VecLenTyped buf) →
      dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = -1) ∧
    (let ptr := (b - 192) * 256 + dns_checked_get_u8_typed buf (cur + 1)
     aptr = true ∧ cur + 2 ≤ bound ∧ cur + 1 < aU8VecLenTyped buf →
       ((ptr = cur ∨ ptr = p0 ∨ ptr = p1) →
          dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = -5) ∧
       (¬ (ptr = cur ∨ ptr = p0 ∨ ptr = p1) ∧ (ptr < 12 ∨ ptr ≥ mlen) →
          dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = -4) ∧
       (¬ (ptr = cur ∨ ptr = p0 ∨ ptr = p1) ∧ 12 ≤ ptr ∧ ptr < mlen ∧ afwd = false ∧ ptr ≥ cur →
          dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = -5) ∧
       (¬ (ptr = cur ∨ ptr = p0 ∨ ptr = p1) ∧ 12 ≤ ptr ∧ ptr < mlen ∧ (afwd = true ∨ ptr < cur) ∧ hops + 1 > mhops →
          dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = -6) ∧
       (dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 ≥ 0 →
          dns_checked_dns_ptr_check_fast_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 = ptr ∧
          12 ≤ ptr ∧ ptr < mlen ∧ ptr ≠ cur ∧ ptr ≠ p0 ∧ ptr ≠ p1 ∧ hops + 1 ≤ mhops ∧
          (afwd = false → ptr < cur))) := by
  refine ⟨fun ha => by unfold dns_checked_dns_ptr_check_fast_typed; simp only [ha, Bool.not_false, ↓reduceDIte],
          fun ⟨ha, ho⟩ => ?_, fun ⟨ha, h2b, h1l⟩ => ?_⟩
  · unfold dns_checked_dns_ptr_check_fast_typed
    have hco : (decide (cur + 2 > bound) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact ho
    simp only [ha, Bool.not_true, Bool.false_eq_true, hco, ↓reduceDIte]
  · unfold dns_checked_dns_ptr_check_fast_typed
    have hco : (decide (cur + 2 > bound) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [ha, Bool.not_true, Bool.false_eq_true, hco, ↓reduceDIte]
    generalize ((b - 192) * 256 + dns_checked_get_u8_typed buf (cur + 1)) = ptr
    have hcyc_iff : ((decide (ptr = cur) || decide (ptr = p0)) || decide (ptr = p1)) = true ↔
        (ptr = cur ∨ ptr = p0 ∨ ptr = p1) := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]
      constructor
      · intro h; rcases h with (h | h) | h
        · exact Or.inl h
        · exact Or.inr (Or.inl h)
        · exact Or.inr (Or.inr h)
      · intro h; rcases h with h | h | h
        · exact Or.inl (Or.inl h)
        · exact Or.inl (Or.inr h)
        · exact Or.inr h
    refine ⟨fun h => by simp only [hcyc_iff.2 h, ↓reduceDIte],
            fun ⟨hnc, ho⟩ => ?_, fun ⟨hnc, hp12, hpm, haf, hge⟩ => ?_,
            fun ⟨hnc, hp12, hpm, hok, hhm⟩ => ?_, fun hge0 => ?_⟩
    · have hcf : ((decide (ptr = cur) || decide (ptr = p0)) || decide (ptr = p1)) = false :=
        Bool.eq_false_iff.2 (fun h => hnc (hcyc_iff.1 h))
      simp only [hcf, Bool.false_eq_true, ↓reduceDIte]
      rcases ho with h12 | hml
      · simp only [h12, ↓reduceDIte]
      · by_cases h12 : ptr < 12
        · simp only [h12, ↓reduceDIte]
        · simp only [h12, hml, ↓reduceDIte]
    · have hcf : ((decide (ptr = cur) || decide (ptr = p0)) || decide (ptr = p1)) = false :=
        Bool.eq_false_iff.2 (fun h => hnc (hcyc_iff.1 h))
      simp only [hcf, Bool.false_eq_true, show ¬ (ptr < 12) by omega, show ¬ (ptr ≥ mlen) by omega,
                 haf, Bool.not_false, Bool.true_and, decide_eq_true_eq, hge, ↓reduceDIte]
    · have hcf : ((decide (ptr = cur) || decide (ptr = p0)) || decide (ptr = p1)) = false :=
        Bool.eq_false_iff.2 (fun h => hnc (hcyc_iff.1 h))
      have hff : (!afwd && decide (ptr ≥ cur)) = false := by
        rcases hok with rfl | hlt; · simp
        · simp [show ¬ (ptr ≥ cur) by omega]
      simp only [hcf, Bool.false_eq_true, show ¬ (ptr < 12) by omega, show ¬ (ptr ≥ mlen) by omega,
                 hff, hhm, ↓reduceDIte]
    · by_cases hcy : ((decide (ptr = cur) || decide (ptr = p0)) || decide (ptr = p1)) = true
      · simp only [hcy, ↓reduceDIte] at hge0; omega
      · simp only [hcy, Bool.false_eq_true, ↓reduceDIte] at hge0 ⊢
        by_cases h12 : ptr < 12
        · simp only [h12, ↓reduceDIte] at hge0; omega
        · simp only [h12, ↓reduceDIte] at hge0 ⊢
          by_cases hml : ptr ≥ mlen
          · simp only [hml, ↓reduceDIte] at hge0; omega
          · simp only [hml, ↓reduceDIte] at hge0 ⊢
            by_cases hff : (!afwd && decide (ptr ≥ cur)) = true
            · simp only [hff, ↓reduceDIte] at hge0; omega
            · simp only [hff, Bool.false_eq_true, ↓reduceDIte] at hge0 ⊢
              by_cases hhm : hops + 1 > mhops
              · simp only [hhm, ↓reduceDIte] at hge0; omega
              · simp only [hhm, ↓reduceDIte] at hge0 ⊢
                have hnc' : ¬ (ptr = cur ∨ ptr = p0 ∨ ptr = p1) := fun h => hcy (hcyc_iff.2 h)
                refine ⟨trivial, by omega, by omega, fun heq => hnc' (Or.inl heq),
                        fun heq => hnc' (Or.inr (Or.inl heq)), fun heq => hnc' (Or.inr (Or.inr heq)),
                        by omega, fun haf => ?_⟩
                simp only [haf, Bool.not_false, Bool.true_and, decide_eq_true_eq] at hff; omega

private theorem dns_ptr_vis_guards (buf vis : List Int) (cur bound mlen b hops mhops : Int)
    (aptr afwd : Bool) :
    dns_checked_dns_ptr_check_vis_typed buf cur bound mlen b hops mhops aptr afwd vis ≥ 0 →
      aptr = true ∧ cur + 2 ≤ bound ∧ cur + 1 < aU8VecLenTyped buf ∧
      let ptr := (b - 192) * 256 + dns_checked_get_u8_typed buf (cur + 1)
      dns_checked_dns_ptr_check_vis_typed buf cur bound mlen b hops mhops aptr afwd vis = ptr ∧
      12 ≤ ptr ∧ ptr < mlen ∧ ptr ≠ cur ∧ hops + 1 ≤ mhops ∧ (afwd = false → ptr < cur) := by
  unfold dns_checked_dns_ptr_check_vis_typed
  by_cases ha : (!aptr) = true
  · simp only [ha, ↓reduceDIte]; intro h; omega
  · simp only [ha, Bool.false_eq_true, ↓reduceDIte]
    have ha' : aptr = true := not_bang_eq_true ha
    by_cases ho : (decide (cur + 2 > bound) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = true
    · simp only [ho, ↓reduceDIte]; intro h; omega
    · simp only [ho, Bool.false_eq_true, ↓reduceDIte]
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at ho
      generalize ((b - 192) * 256 + dns_checked_get_u8_typed buf (cur + 1)) = ptr
      by_cases hcy : (if _ : ptr = cur then true else if _ : dns_checked_vis_u8_has_p_typed vis cur = true then true else dns_checked_vis_u8_has_p_typed vis ptr) = true
      · simp only [hcy, ↓reduceDIte]; intro h; omega
      · simp only [hcy, Bool.false_eq_true, ↓reduceDIte]
        by_cases h12 : ptr < 12
        · simp only [h12, ↓reduceDIte]; intro h; omega
        · simp only [h12, ↓reduceDIte]
          by_cases hml : ptr ≥ mlen
          · simp only [hml, ↓reduceDIte]; intro h; omega
          · simp only [hml, ↓reduceDIte]
            by_cases hff : (!afwd && decide (ptr ≥ cur)) = true
            · simp only [hff, ↓reduceDIte]; intro h; omega
            · simp only [hff, Bool.false_eq_true, ↓reduceDIte]
              by_cases hhm : hops + 1 > mhops
              · simp only [hhm, ↓reduceDIte]; intro h; omega
              · simp only [hhm, ↓reduceDIte]; intro _
                refine ⟨ha', by omega, by omega, trivial, by omega, by omega, fun heq => by simp [heq] at hcy, by omega, fun haf => ?_⟩
                simp only [haf, Bool.not_false, Bool.true_and, decide_eq_true_eq] at hff; omega

theorem dns_name_self_loop_rejected (buf : List Int) (pos limit mlen mhops : Int) (afwd : Bool)
    (h12 : 12 ≤ pos) (h1 : pos + 2 ≤ limit) (h2 : limit ≤ mlen) (h3 : mlen ≤ aU8VecLenTyped buf)
    (hmh0 : 0 ≤ mhops) (hmh1 : mhops ≤ 255)
    (hb0 : aU8VecRefTyped buf pos = 192 + pos / 256)
    (hb1 : aU8VecRefTyped buf (pos + 1) = pos % 256) (hpos14 : pos < 16384) :
    dns_checked_dns_read_name_typed buf pos limit mlen mhops true afwd =
      DnsCheckedDnsnameres.dns_checked_dnsnameres 0 (-1) 0 (-5) := by
  unfold dns_checked_dns_read_name_typed
  have hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
               decide (limit < 0)) || decide (pos > limit)) || decide (limit > mlen)) ||
             decide (mhops < 0)) || decide (mhops > 255)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  rw [dns_checked_dns_read_name_fast_loop_typed]
  have hoob : ((decide (pos < 0) || decide (pos ≥ limit)) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hg0 : dns_checked_get_u8_typed buf pos = 192 + pos / 256 := by rw [dns_get_eq buf pos (by omega) (by omega), hb0]
  have hg1 : dns_checked_get_u8_typed buf (pos + 1) = pos % 256 := by rw [dns_get_eq buf (pos + 1) (by omega) (by omega), hb1]
  have ht3 : dns_checked_dns_label_tag_typed (192 + pos / 256) = 3 :=
    (dns_label_tag_partition _).2.2.2.1 (by omega)
  have hpc := (dns_name_ptr_guards buf pos limit mlen (192 + pos / 256) 0 mhops (-1) (-1) true afwd (by omega) (by omega) (by omega)).2.2 ⟨rfl, h1, by omega⟩
  have hpeq : (192 + pos / 256 - 192) * 256 + dns_checked_get_u8_typed buf (pos + 1) = pos := by rw [hg1]; omega
  have hp5 := hpc.1 (Or.inl hpeq)
  simp only [Bool.false_eq_true, show ¬ (129 + mhops ≤ 0) by omega, hoob, hg0,
             show ¬ (192 + pos / 256 = 0) by omega, ht3, show ¬ ((3 : Int) = 0) by decide,
             ↓reduceDIte, hp5, show (-5 : Int) < 0 by decide]

theorem dns_name_two_cycle_rejected (buf : List Int) (mlen mhops : Int) (afwd : Bool)
    (hml : 16 ≤ mlen) (hbl : mlen ≤ aU8VecLenTyped buf) (hmh : 2 ≤ mhops ∧ mhops ≤ 255)
    (h12 : aU8VecRefTyped buf 12 = 192) (h13 : aU8VecRefTyped buf 13 = 14)
    (h14 : aU8VecRefTyped buf 14 = 192) (h15 : aU8VecRefTyped buf 15 = 12) :
    match dns_checked_dns_read_name_typed buf 12 mlen mlen mhops true afwd with
    | .dns_checked_dnsnameres _ nx _ err => nx = -1 ∧ err = -5 := by
  unfold dns_checked_dns_read_name_typed
  have hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide ((12 : Int) < 0)) ||
               decide (mlen < 0)) || decide (12 > mlen)) || decide (mlen > mlen)) ||
             decide (mhops < 0)) || decide (mhops > 255)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hc, Bool.false_eq_true, ↓reduceDIte]
  rw [dns_checked_dns_read_name_fast_loop_typed]
  have ho12 : ((decide ((12 : Int) < 0) || decide (12 ≥ mlen)) || decide (12 ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hg12 : dns_checked_get_u8_typed buf 12 = 192 := by rw [dns_get_eq buf 12 (by omega) (by omega), h12]
  have hg13 : dns_checked_get_u8_typed buf (12 + 1) = 14 := by
    rw [show (12 : Int) + 1 = 13 by rfl, dns_get_eq buf 13 (by omega) (by omega), h13]
  have ht192 : dns_checked_dns_label_tag_typed 192 = 3 := (dns_label_tag_partition 192).2.2.2.1 (by omega)
  simp only [Bool.false_eq_true, show ¬ (129 + mhops ≤ 0) by omega, ho12, hg12,
             show ¬ ((192 : Int) = 0) by decide, ht192, show ¬ ((3 : Int) = 0) by decide, ↓reduceDIte]
  cases afwd with
  | false =>
    have hpc := (dns_name_ptr_guards buf 12 mlen mlen 192 0 mhops (-1) (-1) true false
      (by omega) (by omega) (by omega)).2.2 ⟨rfl, by omega, by omega⟩
    have hpeq : (192 - 192) * 256 + dns_checked_get_u8_typed buf (12 + 1) = 14 := by rw [hg13]; decide
    have hp5 : dns_checked_dns_ptr_check_fast_typed buf 12 mlen mlen 192 0 mhops true false (-1) (-1) = -5 := by
      apply hpc.2.2.1; rw [hpeq]; exact ⟨by omega, by omega, by omega, rfl, by omega⟩
    simp only [hp5, show (-5 : Int) < 0 by decide, ↓reduceDIte]; exact ⟨trivial, trivial⟩
  | true =>
    have hp1 : dns_checked_dns_ptr_check_fast_typed buf 12 mlen mlen 192 0 mhops true true (-1) (-1) = 14 := by
      unfold dns_checked_dns_ptr_check_fast_typed
      have hco : (decide ((12 : Int) + 2 > mlen) || decide ((12 : Int) + 1 ≥ aU8VecLenTyped buf)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [Bool.not_true, Bool.false_eq_true, hco, hg13, ↓reduceDIte,
                 show (192 - 192) * 256 + (14 : Int) = 14 by decide,
                 show ((decide ((14 : Int) = 12) || decide ((14 : Int) = -1)) || decide ((14 : Int) = -1)) = false by decide,
                 show ¬ ((14 : Int) < 12) by decide, show ¬ ((14 : Int) ≥ mlen) by omega,
                 show ¬ ((0 : Int) + 1 > mhops) by omega, Bool.false_and]
    simp only [hp1, show ¬ ((14 : Int) < 0) by decide, ↓reduceDIte]
    rw [dns_checked_dns_read_name_fast_loop_typed]
    have ho14 : ((decide ((14 : Int) < 0) || decide (14 ≥ mlen)) || decide (14 ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hg14 : dns_checked_get_u8_typed buf 14 = 192 := by rw [dns_get_eq buf 14 (by omega) (by omega), h14]
    have hg15 : dns_checked_get_u8_typed buf (14 + 1) = 12 := by
      rw [show (14 : Int) + 1 = 15 by rfl, dns_get_eq buf 15 (by omega) (by omega), h15]
    have hpc2 := (dns_name_ptr_guards buf 14 mlen mlen 192 1 mhops 12 (-1) true true
      (by omega) (by omega) (by omega)).2.2 ⟨rfl, by omega, by omega⟩
    have hp2 : dns_checked_dns_ptr_check_fast_typed buf 14 mlen mlen 192 1 mhops true true 12 (-1) = -5 := by
      apply hpc2.1; rw [hg15]; right; left; decide
    simp only [show ¬ (129 + mhops - 1 ≤ 0) by omega, ho14, hg14, show ¬ ((192 : Int) = 0) by decide,
               ht192, show ¬ ((3 : Int) = 0) by decide, hp2, show (-5 : Int) < 0 by decide, ↓reduceDIte]
    exact ⟨rfl, rfl⟩

theorem dns_name_three_cycle_rejected :
    let pkt : List Int := [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12]
    dns_checked_dns_read_name_typed pkt 12 20 20 16 true true =
      DnsCheckedDnsnameres.dns_checked_dnsnameres 0 (-1) 3 (-5) := by
  dsimp only
  unfold dns_checked_dns_read_name_typed
  have hc0 : (((((((decide ((20 : Int) < 0) || decide (20 > aU8VecLenTyped [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12])) ||
                decide ((12 : Int) < 0)) || decide ((20 : Int) < 0)) || decide ((12 : Int) > 20)) ||
              decide ((20 : Int) > 20)) || decide ((16 : Int) < 0)) || decide ((16 : Int) > 255)) = false := by decide
  simp only [hc0, Bool.false_eq_true, ↓reduceDIte]
  rw [dns_checked_dns_read_name_fast_loop_typed]
  have hp0 : dns_checked_dns_ptr_check_fast_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12]
      12 20 20 192 0 16 true true (-1) (-1) = 14 := by decide
  simp only [show ¬ ((129 : Int) + 16 ≤ 0) by decide,
             show ((decide ((12 : Int) < 0) || decide (12 ≥ 20)) || decide (12 ≥ aU8VecLenTyped [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12])) = false by decide,
             show dns_checked_get_u8_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12] 12 = 192 by decide,
             show ¬ ((192 : Int) = 0) by decide, show dns_checked_dns_label_tag_typed 192 = 3 by decide,
             show ¬ ((3 : Int) = 0) by decide, hp0, show ¬ ((14 : Int) < 0) by decide, ↓reduceDIte]
  rw [dns_checked_dns_read_name_fast_loop_typed]
  have hp1 : dns_checked_dns_ptr_check_fast_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12]
      14 20 20 192 1 16 true true 12 (-1) = 16 := by decide
  simp only [show ¬ ((129 : Int) + 16 - 1 ≤ 0) by decide,
             show ((decide ((14 : Int) < 0) || decide (14 ≥ 20)) || decide (14 ≥ aU8VecLenTyped [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12])) = false by decide,
             show dns_checked_get_u8_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12] 14 = 192 by decide,
             show ¬ ((192 : Int) = 0) by decide, show dns_checked_dns_label_tag_typed 192 = 3 by decide,
             show ¬ ((3 : Int) = 0) by decide, hp1, show ¬ ((16 : Int) < 0) by decide, show ¬ ((1 : Int) = 0) by decide, ↓reduceDIte]
  rw [dns_checked_dns_read_name_fast_loop_typed]
  have hp2 : dns_checked_dns_ptr_check_fast_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12]
      16 20 20 192 2 16 true true 12 14 = 18 := by decide
  simp only [show ¬ ((129 : Int) + 16 - 1 - 1 ≤ 0) by decide,
             show ((decide ((16 : Int) < 0) || decide (16 ≥ 20)) || decide (16 ≥ aU8VecLenTyped [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12])) = false by decide,
             show dns_checked_get_u8_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12] 16 = 192 by decide,
             show ¬ ((192 : Int) = 0) by decide, show dns_checked_dns_label_tag_typed 192 = 3 by decide,
             show ¬ ((3 : Int) = 0) by decide, hp2, show ¬ ((18 : Int) < 0) by decide,
             show ¬ ((2 : Int) = 0) by decide, show ¬ ((2 : Int) = 1) by decide,
             Bool.false_eq_true, hp0, hp1,
             show dns_checked_get_u8_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12] 14 = 192 by decide,
             show ¬ ((20 : Int) < 0) by decide, show (20 : Int) < 16384 by decide,
             show (decide ((20 : Int) ≥ 0) && decide ((20 : Int) ≤ 16384)) = true by decide, ↓reduceDIte]
  rw [dns_checked_dns_read_name_table_loop_typed]
  have hp3 : dns_checked_dns_ptr_check_vis_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12]
      18 20 20 192 (2 + 1) 16 true true
      (dns_checked_put_u8_typed (dns_checked_put_u8_typed (dns_checked_put_u8_typed (aU8VecMakeTyped 20 0) 12 1) 14 1) 16 1) = -5 := by decide
  simp only [show ¬ ((129 : Int) + 16 - 1 - 1 - 1 ≤ 0) by decide,
             show ((decide ((18 : Int) < 0) || decide (18 ≥ 20)) || decide (18 ≥ aU8VecLenTyped [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12])) = false by decide,
             show dns_checked_get_u8_typed [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 192, 14, 192, 16, 192, 18, 192, 12] 18 = 192 by decide,
             show ¬ ((192 : Int) = 0) by decide, show dns_checked_dns_label_tag_typed 192 = 3 by decide,
             show ¬ ((3 : Int) = 0) by decide,
             hp3, show (-5 : Int) < 0 by decide, ↓reduceDIte]
  rfl

private theorem read_name_table_bounds (buf : List Int) (pos limit mlen mhops : Int) (aptr afwd : Bool) :
    ∀ (k : Nat) (cur : Int) (jumped : Bool) (rnext wlen hops : Int) (vis : List Int),
      0 ≤ pos → pos ≤ limit → limit ≤ mlen → mlen ≤ aU8VecLenTyped buf →
      0 ≤ wlen → wlen ≤ 254 → 0 ≤ hops → hops ≤ mhops →
      (jumped = false → pos ≤ cur ∧ rnext = pos) →
      (jumped = true → pos < rnext ∧ rnext ≤ limit) →
      match dns_checked_dns_read_name_table_loop_typed buf cur limit mlen jumped rnext wlen hops mhops aptr afwd vis (k : Int) (by omega) with
      | .dns_checked_dnsnameres wl nx hp err =>
        err = 0 → 1 ≤ wl ∧ wl ≤ 255 ∧ pos < nx ∧ nx ≤ limit ∧ 0 ≤ hp ∧ hp ≤ mhops := by
  intro k; induction k with
  | zero =>
    intro cur jumped rnext wlen hops vis _ _ _ _ _ _ _ _ _ _
    rw [dns_checked_dns_read_name_table_loop_typed]; simp
  | succ k ih =>
    intro cur jumped rnext wlen hops vis hpos0 hpl hlm hmn hw0 hw254 hh0 hhm hjf hjt
    rw [dns_checked_dns_read_name_table_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    generalize hbe : (if _ : jumped = true then mlen else limit) = bound
    by_cases hoob : ((decide (cur < 0) || decide (cur ≥ bound)) || decide (cur ≥ aU8VecLenTyped buf)) = true
    · simp only [hoob, ↓reduceDIte]; intro h; omega
    · simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
      have hcb : 0 ≤ cur ∧ cur < bound ∧ cur < aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hoob; omega
      have hgb := dns_get_bounds buf cur
      by_cases hb0 : dns_checked_get_u8_typed buf cur = 0
      · simp only [hb0, ↓reduceDIte]; intro _
        cases jumped with
        | false => have hf := hjf rfl; simp only [Bool.false_eq_true, ↓reduceDIte] at hbe ⊢; omega
        | true => have ht := hjt rfl; simp only [↓reduceDIte]; omega
      · simp only [hb0, ↓reduceDIte]
        by_cases htag0 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed buf cur) = 0
        · simp only [htag0, ↓reduceDIte]
          by_cases hcn : cur + 1 + dns_checked_get_u8_typed buf cur > bound
          · simp only [hcn, ↓reduceDIte]; intro h; omega
          · simp only [hcn, ↓reduceDIte]
            by_cases hnw : wlen + (1 + dns_checked_get_u8_typed buf cur) > 254
            · simp only [hnw, ↓reduceDIte]; intro h; omega
            · simp only [hnw, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              exact ih (cur + 1 + dns_checked_get_u8_typed buf cur) jumped rnext
                (wlen + (1 + dns_checked_get_u8_typed buf cur)) hops vis
                hpos0 hpl hlm hmn (by omega) (by omega) hh0 hhm
                (fun hj => by have hf := hjf hj; omega) hjt
        · simp only [htag0, ↓reduceDIte]
          by_cases htag3 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed buf cur) = 3
          · simp only [htag3, ↓reduceDIte]
            by_cases hptr_neg : dns_checked_dns_ptr_check_vis_typed buf cur bound mlen
                (dns_checked_get_u8_typed buf cur) hops mhops aptr afwd vis < 0
            · simp only [hptr_neg, ↓reduceDIte]; intro h; omega
            · simp only [hptr_neg, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              have hps := dns_ptr_vis_guards buf vis cur bound mlen (dns_checked_get_u8_typed buf cur) hops mhops aptr afwd (by omega)
              apply ih (dns_checked_dns_ptr_check_vis_typed buf cur bound mlen
                (dns_checked_get_u8_typed buf cur) hops mhops aptr afwd vis) true
                (if _ : jumped = true then rnext else cur + 2) wlen (hops + 1) _
                hpos0 hpl hlm hmn hw0 hw254 (by omega) hps.2.2.2.2.2.2.2.1 (fun h => by cases h)
              · intro _
                cases jumped with
                | false => have hf := hjf rfl; simp only [Bool.false_eq_true, ↓reduceDIte] at hbe ⊢; omega
                | true => have ht := hjt rfl; simp only [↓reduceDIte]; exact ht
          · simp only [htag3, ↓reduceDIte]; intro h; omega

theorem dns_name_bounds_and_monotonicity (buf : List Int) (pos limit mlen mhops : Int) (aptr afwd : Bool) :
    match dns_checked_dns_read_name_typed buf pos limit mlen mhops aptr afwd with
    | .dns_checked_dnsnameres wl nx hp err =>
      err = 0 →
        1 ≤ wl ∧ wl ≤ 255 ∧ 0 ≤ pos ∧ pos < nx ∧ nx ≤ limit ∧ limit ≤ mlen ∧
        mlen ≤ aU8VecLenTyped buf ∧ 0 ≤ hp ∧ hp ≤ mhops := by
  have hloop : ∀ (k : Nat) (cur : Int) (jumped : Bool) (rnext wlen hops p0 p1 : Int),
      0 ≤ pos → pos ≤ limit → limit ≤ mlen → mlen ≤ aU8VecLenTyped buf →
      0 ≤ wlen → wlen ≤ 254 → 0 ≤ hops → hops ≤ mhops →
      (jumped = false → pos ≤ cur ∧ rnext = pos) →
      (jumped = true → pos < rnext ∧ rnext ≤ limit) →
      match dns_checked_dns_read_name_fast_loop_typed buf cur limit mlen jumped rnext wlen hops mhops aptr afwd p0 p1 (k : Int) (by omega) with
      | .dns_checked_dnsnameres wl nx hp err =>
        err = 0 → 1 ≤ wl ∧ wl ≤ 255 ∧ pos < nx ∧ nx ≤ limit ∧ 0 ≤ hp ∧ hp ≤ mhops := by
    intro k
    induction k with
    | zero =>
      intro cur jumped rnext wlen hops p0 p1 _ _ _ _ _ _ _ _ _ _
      rw [dns_checked_dns_read_name_fast_loop_typed]; simp
    | succ k ih =>
      intro cur jumped rnext wlen hops p0 p1 hpos0 hpl hlm hmn hw0 hw254 hh0 hhm hjf hjt
      rw [dns_checked_dns_read_name_fast_loop_typed]
      simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
      generalize hbe : (if _ : jumped = true then mlen else limit) = bound
      by_cases hoob : ((decide (cur < 0) || decide (cur ≥ bound)) || decide (cur ≥ aU8VecLenTyped buf)) = true
      · simp only [hoob, ↓reduceDIte]; intro h; omega
      · simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
        have hcb : 0 ≤ cur ∧ cur < bound ∧ cur < aU8VecLenTyped buf := by
          simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hoob; omega
        have hgb := dns_get_bounds buf cur
        by_cases hb0 : dns_checked_get_u8_typed buf cur = 0
        · simp only [hb0, ↓reduceDIte]; intro _
          cases jumped with
          | false => have hf := hjf rfl; simp only [Bool.false_eq_true, ↓reduceDIte] at hbe ⊢; omega
          | true => have ht := hjt rfl; simp only [↓reduceDIte]; omega
        · simp only [hb0, ↓reduceDIte]
          by_cases htag0 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed buf cur) = 0
          · simp only [htag0, ↓reduceDIte]
            by_cases hcn : cur + 1 + dns_checked_get_u8_typed buf cur > bound
            · simp only [hcn, ↓reduceDIte]; intro h; omega
            · simp only [hcn, ↓reduceDIte]
              by_cases hnw : wlen + (1 + dns_checked_get_u8_typed buf cur) > 254
              · simp only [hnw, ↓reduceDIte]; intro h; omega
              · simp only [hnw, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
                exact ih (cur + 1 + dns_checked_get_u8_typed buf cur) jumped rnext
                  (wlen + (1 + dns_checked_get_u8_typed buf cur)) hops p0 p1
                  hpos0 hpl hlm hmn (by omega) (by omega) hh0 hhm
                  (fun hj => by have hf := hjf hj; omega) hjt
          · simp only [htag0, ↓reduceDIte]
            by_cases htag3 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed buf cur) = 3
            · simp only [htag3, ↓reduceDIte]
              have hb192 : 192 ≤ dns_checked_get_u8_typed buf cur ∧ dns_checked_get_u8_typed buf cur ≤ 255 := by
                have hp := dns_label_tag_partition (dns_checked_get_u8_typed buf cur)
                by_cases h192 : 192 ≤ dns_checked_get_u8_typed buf cur
                · exact ⟨h192, hgb.2⟩
                · by_cases h63 : dns_checked_get_u8_typed buf cur ≤ 63
                  · have := hp.1 ⟨hgb.1, h63⟩; omega
                  · by_cases h127 : dns_checked_get_u8_typed buf cur ≤ 127
                    · have := hp.2.1 ⟨by omega, h127⟩; omega
                    · have := hp.2.2.1 ⟨by omega, by omega⟩; omega
              by_cases hptr_neg : dns_checked_dns_ptr_check_fast_typed buf cur bound mlen
                  (dns_checked_get_u8_typed buf cur) hops mhops aptr afwd p0 p1 < 0
              · simp only [hptr_neg, ↓reduceDIte]; intro h; omega
              · simp only [hptr_neg, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
                have hpg := dns_name_ptr_guards buf cur bound mlen
                  (dns_checked_get_u8_typed buf cur) hops mhops p0 p1 aptr afwd hcb.1 hb192 hh0
                have hap : aptr = true := by
                  cases aptr with | true => rfl | false => have := hpg.1 rfl; omega
                have hc2 : cur + 2 ≤ bound ∧ cur + 1 < aU8VecLenTyped buf := by
                  by_cases ho : cur + 2 > bound ∨ cur + 1 ≥ aU8VecLenTyped buf
                  · have := hpg.2.1 ⟨hap, ho⟩; omega
                  · omega
                have hps := (hpg.2.2 ⟨hap, hc2.1, hc2.2⟩).2.2.2.2 (by omega)
                have hjt' : true = true → pos < (if _ : jumped = true then rnext else cur + 2) ∧
                    (if _ : jumped = true then rnext else cur + 2) ≤ limit := by
                  intro _
                  cases jumped with
                  | false => have hf := hjf rfl; simp only [Bool.false_eq_true, ↓reduceDIte] at hbe ⊢; omega
                  | true => have ht := hjt rfl; simp only [↓reduceDIte]; exact ht
                by_cases hh0' : hops = 0
                · simp only [hh0', ↓reduceDIte]
                  exact ih _ true _ wlen 1 cur (-1) hpos0 hpl hlm hmn hw0 hw254 (by omega) (by omega) (fun h => by cases h) hjt'
                · simp only [hh0', ↓reduceDIte]
                  by_cases hh1' : hops = 1
                  · simp only [hh1', ↓reduceDIte]
                    exact ih _ true _ wlen 2 p0 cur hpos0 hpl hlm hmn hw0 hw254 (by omega) (by omega) (fun h => by cases h) hjt'
                  · simp only [hh1', ↓reduceDIte]
                    exact read_name_table_bounds buf pos limit mlen mhops aptr afwd k _ true _ wlen (hops + 1) _
                      hpos0 hpl hlm hmn hw0 hw254 (by omega) hps.2.2.2.2.2.2.1 (fun h => by cases h) hjt'
            · simp only [htag3, ↓reduceDIte]; intro h; omega
  unfold dns_checked_dns_read_name_typed
  by_cases hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
                   decide (limit < 0)) || decide (pos > limit)) || decide (limit > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = true
  · simp only [hc, ↓reduceDIte]; intro h; omega
  · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hc
    have hk : ((129 + mhops).toNat : Int) = 129 + mhops := by omega
    have hinv := hloop (129 + mhops).toNat pos false pos 0 0 (-1) (-1)
      (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) (by omega)
      (fun _ => ⟨by omega, rfl⟩) (fun h => by cases h)
    simp only [hk] at hinv
    cases hr : dns_checked_dns_read_name_fast_loop_typed buf pos limit mlen false pos 0 0 mhops aptr afwd (-1) (-1) (129 + mhops) (by omega) with
    | dns_checked_dnsnameres wl nx hp err =>
      rw [hr] at hinv; dsimp only at hinv ⊢
      intro he; have h := hinv he; omega

theorem dns_name_uncomp_valid_bounds (buf : List Int) (pos endv : Int)
    (h : dns_checked_dns_uncomp_name_valid_p_typed buf pos endv = true) :
    0 ≤ pos ∧ pos < endv ∧ endv ≤ aU8VecLenTyped buf ∧ endv - pos ≤ 255 := by
  unfold dns_checked_dns_uncomp_name_valid_p_typed at h
  by_cases hc : ((((decide (pos < 0) || decide (endv < 0)) || decide (pos ≥ endv)) ||
                  decide (endv > aU8VecLenTyped buf)) || decide (endv - pos > 255)) = true
  · simp only [hc, ↓reduceDIte] at h; cases h
  · simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hc; omega

/-! ## Section 3: Uncompressed Name Copy Stability & Question / RR Header Roundtrips -/

private theorem read_name_rnext_unused (m : Nat) :
    ∀ (xs : List Int) (c l ml wl mh p0 p1 : Int) (ap af : Bool) (rn1 rn2 : Int),
      dns_checked_dns_read_name_fast_loop_typed xs c l ml false rn1 wl 0 mh ap af p0 p1 (m : Int) (by omega) =
      dns_checked_dns_read_name_fast_loop_typed xs c l ml false rn2 wl 0 mh ap af p0 p1 (m : Int) (by omega) := by
  induction m with
  | zero => intros; rw [dns_checked_dns_read_name_fast_loop_typed, dns_checked_dns_read_name_fast_loop_typed]; simp
  | succ m ihm =>
    intro xs c l ml wl mh p0 p1 ap af rn1 rn2
    rw [dns_checked_dns_read_name_fast_loop_typed, dns_checked_dns_read_name_fast_loop_typed]
    simp only [Bool.false_eq_true, show ¬ (((m + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    split; · rfl
    split; · rfl
    split; · split; · rfl
             split; · rfl
             simp only [show ((m + 1 : Nat) : Int) - 1 = (m : Int) by omega]
             exact ihm xs _ l ml _ mh p0 p1 ap af rn1 rn2
    split; · split <;> rfl
    rfl

private theorem read_name_loop_congr (k : Nat) :
    ∀ (a b : List Int) (curA curB limitA limitB : Int) (wlen : Int),
      0 ≤ curA → curA ≤ limitA → limitA ≤ aU8VecLenTyped a →
      0 ≤ curB → curB ≤ limitB → limitB ≤ aU8VecLenTyped b →
      limitA - curA = limitB - curB →
      (∀ j, 0 ≤ j → j < limitA - curA → aU8VecRefTyped a (curA + j) = aU8VecRefTyped b (curB + j)) →
      match dns_checked_dns_read_name_fast_loop_typed a curA limitA limitA false curA wlen 0 0 false false (-1) (-1) (k : Int) (by omega),
            dns_checked_dns_read_name_fast_loop_typed b curB limitB limitB false curB wlen 0 0 false false (-1) (-1) (k : Int) (by omega) with
      | .dns_checked_dnsnameres wlA nxA hpA eA, .dns_checked_dnsnameres wlB nxB hpB eB =>
        wlA = wlB ∧ hpA = hpB ∧ eA = eB ∧ (eA = 0 → nxA - curA = nxB - curB) := by
  induction k with
  | zero =>
    intro a b curA curB limitA limitB wlen _ _ _ _ _ _ _ _
    rw [dns_checked_dns_read_name_fast_loop_typed, dns_checked_dns_read_name_fast_loop_typed]; simp
  | succ k ih =>
    intro a b curA curB limitA limitB wlen ha0 hal ham hb0 hbl hbm hdiff hbytes
    rw [dns_checked_dns_read_name_fast_loop_typed, dns_checked_dns_read_name_fast_loop_typed]
    simp only [Bool.false_eq_true, show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    by_cases heq : curA = limitA
    · have ha : ((decide (curA < 0) || decide (curA ≥ limitA)) || decide (curA ≥ aU8VecLenTyped a)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      have hb : ((decide (curB < 0) || decide (curB ≥ limitB)) || decide (curB ≥ aU8VecLenTyped b)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [ha, hb, ↓reduceDIte]; exact ⟨trivial, trivial, trivial, fun h => by omega⟩
    · have ha : ((decide (curA < 0) || decide (curA ≥ limitA)) || decide (curA ≥ aU8VecLenTyped a)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hb : ((decide (curB < 0) || decide (curB ≥ limitB)) || decide (curB ≥ aU8VecLenTyped b)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have hbyte0 : dns_checked_get_u8_typed a curA = dns_checked_get_u8_typed b curB := by
        rw [dns_get_eq a curA ha0 (by omega), dns_get_eq b curB hb0 (by omega)]
        simpa using hbytes 0 (by omega) (by omega)
      simp only [ha, hb, Bool.false_eq_true, ↓reduceDIte, hbyte0]
      have hbv := dns_get_bounds b curB
      by_cases h0 : dns_checked_get_u8_typed b curB = 0
      · simp only [h0, ↓reduceDIte]; exact ⟨trivial, trivial, trivial, fun _ => by omega⟩
      · simp only [h0, ↓reduceDIte]
        by_cases ht0 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed b curB) = 0
        · simp only [ht0, ↓reduceDIte]
          by_cases hcn : curA + 1 + dns_checked_get_u8_typed b curB > limitA
          · simp only [hcn, show curB + 1 + dns_checked_get_u8_typed b curB > limitB by omega, ↓reduceDIte]; exact ⟨trivial, trivial, trivial, fun h => by omega⟩
          · simp only [hcn, show ¬ (curB + 1 + dns_checked_get_u8_typed b curB > limitB) by omega, ↓reduceDIte]
            by_cases hnw : wlen + (1 + dns_checked_get_u8_typed b curB) > 254
            · simp only [hnw, ↓reduceDIte]; exact ⟨trivial, trivial, trivial, fun h => by omega⟩
            · simp only [hnw, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              have hrec := ih a b (curA + 1 + dns_checked_get_u8_typed b curB) (curB + 1 + dns_checked_get_u8_typed b curB) limitA limitB (wlen + (1 + dns_checked_get_u8_typed b curB))
                (by omega) (by omega) ham (by omega) (by omega) hbm (by omega)
                (fun j hj0 hj1 => by
                  have h := hbytes (1 + dns_checked_get_u8_typed b curB + j) (by omega) (by omega)
                  rw [show curA + (1 + dns_checked_get_u8_typed b curB + j) = curA + 1 + dns_checked_get_u8_typed b curB + j by omega,
                      show curB + (1 + dns_checked_get_u8_typed b curB + j) = curB + 1 + dns_checked_get_u8_typed b curB + j by omega] at h
                  exact h)
              rw [read_name_rnext_unused k a (curA + 1 + dns_checked_get_u8_typed b curB) limitA limitA (wlen + (1 + dns_checked_get_u8_typed b curB)) 0 (-1) (-1) false false curA (curA + 1 + dns_checked_get_u8_typed b curB),
                  read_name_rnext_unused k b (curB + 1 + dns_checked_get_u8_typed b curB) limitB limitB (wlen + (1 + dns_checked_get_u8_typed b curB)) 0 (-1) (-1) false false curB (curB + 1 + dns_checked_get_u8_typed b curB)]
              cases hA : dns_checked_dns_read_name_fast_loop_typed a (curA + 1 + dns_checked_get_u8_typed b curB) limitA limitA false (curA + 1 + dns_checked_get_u8_typed b curB) (wlen + (1 + dns_checked_get_u8_typed b curB)) 0 0 false false (-1) (-1) (k : Int) (by omega)
              cases hB : dns_checked_dns_read_name_fast_loop_typed b (curB + 1 + dns_checked_get_u8_typed b curB) limitB limitB false (curB + 1 + dns_checked_get_u8_typed b curB) (wlen + (1 + dns_checked_get_u8_typed b curB)) 0 0 false false (-1) (-1) (k : Int) (by omega)
              rw [hA, hB] at hrec; dsimp only at hrec ⊢
              exact ⟨hrec.1, hrec.2.1, hrec.2.2.1, fun he => by have := hrec.2.2.2 he; omega⟩
        · simp only [ht0, ↓reduceDIte]
          by_cases ht3 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed b curB) = 3
          · have hpA : dns_checked_dns_ptr_check_fast_typed a curA limitA limitA (dns_checked_get_u8_typed b curB) 0 0 false false (-1) (-1) = -3 := by
              unfold dns_checked_dns_ptr_check_fast_typed; simp
            have hpB : dns_checked_dns_ptr_check_fast_typed b curB limitB limitB (dns_checked_get_u8_typed b curB) 0 0 false false (-1) (-1) = -3 := by
              unfold dns_checked_dns_ptr_check_fast_typed; simp
            simp only [ht3, hpA, hpB, show (-3 : Int) < 0 by decide, ↓reduceDIte]; exact ⟨trivial, trivial, trivial, fun h => by omega⟩
          · simp only [ht3, ↓reduceDIte]; exact ⟨trivial, trivial, trivial, fun h => by omega⟩

private theorem read_name_uncomp_ext (k : Nat) :
    ∀ (buf : List Int) (cur end1 end2 mlen2 wlen mhops : Int) (aptr afwd : Bool)
      (hmh0 : 0 ≤ mhops),
      0 ≤ cur → cur ≤ end1 → end1 ≤ end2 → end2 ≤ mlen2 → mlen2 ≤ aU8VecLenTyped buf →
      match dns_checked_dns_read_name_fast_loop_typed buf cur end1 end1 false cur wlen 0 0 false false (-1) (-1) (k : Int) (by omega) with
      | .dns_checked_dnsnameres wl nx _ err =>
        err = 0 →
        dns_checked_dns_read_name_fast_loop_typed buf cur end2 mlen2 false cur wlen 0 mhops aptr afwd (-1) (-1) ((k : Int) + mhops) (by omega) =
          DnsCheckedDnsnameres.dns_checked_dnsnameres wl nx 0 0 := by
  induction k with
  | zero =>
    intro buf cur end1 end2 mlen2 wlen mhops aptr afwd _ _ _ _ _ _
    rw [dns_checked_dns_read_name_fast_loop_typed]; simp
  | succ k ih =>
    intro buf cur end1 end2 mlen2 wlen mhops aptr afwd hmh0 hc0 hce1 he12 he2m hmn
    rw [dns_checked_dns_read_name_fast_loop_typed]
    simp only [Bool.false_eq_true, show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    by_cases ho1 : ((decide (cur < 0) || decide (cur ≥ end1)) || decide (cur ≥ aU8VecLenTyped buf)) = true
    · simp only [ho1, ↓reduceDIte]; intro h; omega
    · simp only [ho1, Bool.false_eq_true, ↓reduceDIte]
      have hcb1 : 0 ≤ cur ∧ cur < end1 ∧ cur < aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at ho1; omega
      have ho2 : ((decide (cur < 0) || decide (cur ≥ end2)) || decide (cur ≥ aU8VecLenTyped buf)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      by_cases hb0 : dns_checked_get_u8_typed buf cur = 0
      · simp only [hb0, ↓reduceDIte]; intro _
        rw [dns_checked_dns_read_name_fast_loop_typed]
        simp only [Bool.false_eq_true, show ¬ ((((k + 1 : Nat) : Int) + mhops) ≤ 0) by omega, ho2, hb0, ↓reduceDIte]
      · simp only [hb0, ↓reduceDIte]
        by_cases htag0 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed buf cur) = 0
        · simp only [htag0, ↓reduceDIte]
          by_cases hcn1 : cur + 1 + dns_checked_get_u8_typed buf cur > end1
          · simp only [hcn1, ↓reduceDIte]; intro h; omega
          · simp only [hcn1, ↓reduceDIte]
            by_cases hnw : wlen + (1 + dns_checked_get_u8_typed buf cur) > 254
            · simp only [hnw, ↓reduceDIte]; intro h; omega
            · simp only [hnw, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              have hb := dns_get_bounds buf cur
              have hrec := ih buf (cur + 1 + dns_checked_get_u8_typed buf cur) end1 end2 mlen2
                (wlen + (1 + dns_checked_get_u8_typed buf cur)) mhops aptr afwd
                hmh0 (by omega) (by omega) he12 he2m hmn
              rw [read_name_rnext_unused k buf (cur + 1 + dns_checked_get_u8_typed buf cur) end1 end1
                    (wlen + (1 + dns_checked_get_u8_typed buf cur)) 0 (-1) (-1) false false cur _]
              cases hr : dns_checked_dns_read_name_fast_loop_typed buf (cur + 1 + dns_checked_get_u8_typed buf cur) end1 end1 false
                  (cur + 1 + dns_checked_get_u8_typed buf cur) (wlen + (1 + dns_checked_get_u8_typed buf cur)) 0 0 false false (-1) (-1) (k : Int) (by omega) with
              | dns_checked_dnsnameres wl nx hp err =>
                rw [hr] at hrec; dsimp only at hrec ⊢
                intro he
                rw [dns_checked_dns_read_name_fast_loop_typed]
                simp only [Bool.false_eq_true, show ¬ ((((k + 1 : Nat) : Int) + mhops) ≤ 0) by omega, ho2, hb0, htag0,
                           show ¬ (cur + 1 + dns_checked_get_u8_typed buf cur > end2) by omega, hnw,
                           show (((k + 1 : Nat) : Int) + mhops) - 1 = (k : Int) + mhops by omega, ↓reduceDIte]
                have hkt : (((k : Int) + mhops).toNat : Int) = (k : Int) + mhops := by omega
                have hrn := read_name_rnext_unused ((k : Int) + mhops).toNat buf
                  (cur + 1 + dns_checked_get_u8_typed buf cur) end2 mlen2
                  (wlen + (1 + dns_checked_get_u8_typed buf cur)) mhops (-1) (-1) aptr afwd cur
                  (cur + 1 + dns_checked_get_u8_typed buf cur)
                simp only [hkt] at hrn
                rw [hrn]
                exact hrec he
        · simp only [htag0, ↓reduceDIte]
          by_cases htag3 : dns_checked_dns_label_tag_typed (dns_checked_get_u8_typed buf cur) = 3
          · have hpA : dns_checked_dns_ptr_check_fast_typed buf cur end1 end1 (dns_checked_get_u8_typed buf cur) 0 0 false false (-1) (-1) = -3 := by
              unfold dns_checked_dns_ptr_check_fast_typed; simp
            simp only [htag3, hpA, show (-3 : Int) < 0 by decide, ↓reduceDIte]; intro h; omega
          · simp only [htag3, ↓reduceDIte]; intro h; omega

private theorem read_copied_uncomp_name (out name : List Int) (wp np nlen endv mlen mhops : Int) (afwd : Bool)
    (hval : dns_checked_dns_uncomp_name_valid_p_typed name np (np + nlen) = true)
    (hwp0 : 0 ≤ wp) (hfit : wp + nlen ≤ endv) (heml : endv ≤ mlen) (hml : mlen ≤ aU8VecLenTyped out)
    (hmh0 : 0 ≤ mhops) (hmh1 : mhops ≤ 255)
    (hmatch : ∀ j, 0 ≤ j → j < nlen → aU8VecRefTyped out (wp + j) = aU8VecRefTyped name (np + j)) :
    dns_checked_dns_read_name_typed out wp endv mlen mhops true afwd =
      DnsCheckedDnsnameres.dns_checked_dnsnameres nlen (wp + nlen) 0 0 := by
  have hnb := dns_name_uncomp_valid_bounds name np (np + nlen) hval
  unfold dns_checked_dns_uncomp_name_valid_p_typed at hval
  have hnc : (((((decide (np < 0) || decide (np + nlen < 0)) || decide (np ≥ np + nlen)) ||
               decide (np + nlen > aU8VecLenTyped name)) || decide (np + nlen - np > 255))) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hnc, Bool.false_eq_true, ↓reduceDIte] at hval
  unfold dns_checked_dns_read_name_typed at hval
  have hnc2 : (((((((decide (np + nlen < 0) || decide (np + nlen > aU8VecLenTyped name)) || decide (np < 0)) ||
                decide (np + nlen < 0)) || decide (np > np + nlen)) || decide (np + nlen > np + nlen)) ||
              decide ((0 : Int) < 0)) || decide ((0 : Int) > 255)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [hnc2, Bool.false_eq_true, ↓reduceDIte, show (129 : Int) + 0 = 129 by rfl] at hval
  have hcongr := read_name_loop_congr 129 name out np wp (np + nlen) (wp + nlen) 0
    hnb.1 (by omega) hnb.2.2.1 hwp0 (by omega) (by omega) (by omega)
    (fun j hj0 hj1 => (hmatch j hj0 (by omega)).symm)
  simp only [show ((129 : Nat) : Int) = 129 by rfl] at hcongr
  cases hrN : dns_checked_dns_read_name_fast_loop_typed name np (np + nlen) (np + nlen) false np 0 0 0 false false (-1) (-1) 129 (by omega) with
  | dns_checked_dnsnameres wlN nxN hpN eN =>
    rw [hrN] at hval hcongr; dsimp only at hval
    have heqN : eN = 0 ∧ nxN = np + nlen ∧ wlN = nlen := by
      simp only [Bool.and_eq_true, decide_eq_true_eq] at hval; omega
    cases hrO : dns_checked_dns_read_name_fast_loop_typed out wp (wp + nlen) (wp + nlen) false wp 0 0 0 false false (-1) (-1) 129 (by omega) with
    | dns_checked_dnsnameres wlO nxO hpO eO =>
      rw [hrO] at hcongr; dsimp only at hcongr
      have heqO : eO = 0 ∧ wlO = nlen ∧ nxO = wp + nlen := by
        have := hcongr.2.2.2 heqN.1; omega
      unfold dns_checked_dns_read_name_typed
      have hoc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped out)) || decide (wp < 0)) ||
                   decide (endv < 0)) || decide (wp > endv)) || decide (endv > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [hoc, Bool.false_eq_true, ↓reduceDIte]
      have hext := read_name_uncomp_ext 129 out wp (wp + nlen) endv mlen 0 mhops true afwd
        hmh0 hwp0 (by omega) hfit heml hml
      simp only [show ((129 : Nat) : Int) = 129 by rfl] at hext
      rw [hrO] at hext; dsimp only at hext
      rw [hext heqO.1, heqO.2.1, heqO.2.2]

theorem dns_question_bounds_and_truncation (buf : List Int) (pos endv mlen mhops : Int) (afwd : Bool) :
    (match dns_checked_dns_read_question_typed buf pos endv mlen mhops afwd with
     | .dns_checked_dnsquestionres nl qt qc nx err =>
       err = 0 →
         1 ≤ nl ∧ nl ≤ 255 ∧ 0 ≤ pos ∧ pos + 5 ≤ nx ∧ nx ≤ endv ∧ endv ≤ mlen ∧
         mlen ≤ aU8VecLenTyped buf ∧ 0 ≤ qt ∧ qt ≤ 65535 ∧ 0 ≤ qc ∧ qc ≤ 65535) ∧
    (endv - pos < 5 →
      match dns_checked_dns_read_question_typed buf pos endv mlen mhops afwd with
      | .dns_checked_dnsquestionres _ _ _ _ err => err ≠ 0) := by
  have hnb := dns_name_bounds_and_monotonicity buf pos endv mlen mhops true afwd
  unfold dns_checked_dns_read_question_typed
  cases hr : dns_checked_dns_read_name_typed buf pos endv mlen mhops true afwd with
  | dns_checked_dnsnameres wl p1 hp e =>
    rw [hr] at hnb; dsimp only at hnb ⊢
    refine ⟨?_, fun hlt => ?_⟩
    · by_cases he0 : (!decide (e + 0 = 0)) = true
      · simp only [he0, ↓reduceDIte]; intro h
        simp only [Bool.not_eq_true', decide_eq_false_iff_not] at he0; omega
      · simp only [he0, Bool.false_eq_true, ↓reduceDIte]
        by_cases hsp : (!codec_emit_check_lit_span_typed endv (p1 + 0) 4) = true
        · simp only [hsp, ↓reduceDIte]; intro h; omega
        · simp only [hsp, Bool.false_eq_true, ↓reduceDIte]; intro _
          have hez : e = 0 := by have := not_bang_eq_true he0; simp only [decide_eq_true_eq] at this; omega
          have hb := hnb hez
          have hs := (check_lit_span_iff endv (p1 + 0) 4).1 (not_bang_eq_true hsp)
          have hqt := dns_get_u16be_bounds buf (p1 + 0); have hqc := dns_get_u16be_bounds buf (p1 + 0 + 2)
          omega
    · by_cases he0 : (!decide (e + 0 = 0)) = true
      · simp only [he0, ↓reduceDIte]; simp only [Bool.not_eq_true', decide_eq_false_iff_not] at he0; omega
      · simp only [he0, Bool.false_eq_true, ↓reduceDIte]
        by_cases hsp : (!codec_emit_check_lit_span_typed endv (p1 + 0) 4) = true
        · simp only [hsp, ↓reduceDIte]; decide
        · simp only [hsp, Bool.false_eq_true, ↓reduceDIte]
          have hez : e = 0 := by have := not_bang_eq_true he0; simp only [decide_eq_true_eq] at this; omega
          have hb := hnb hez
          have hs := (check_lit_span_iff endv (p1 + 0) 4).1 (not_bang_eq_true hsp)
          omega

theorem dns_question_roundtrip (out name : List Int) (wp np nlen endv mlen qtype qclass mhops : Int) (afwd : Bool)
    (hval : dns_checked_dns_uncomp_name_valid_p_typed name np (np + nlen) = true)
    (hqt : 0 ≤ qtype ∧ qtype ≤ 65535) (hqc : 0 ≤ qclass ∧ qclass ≤ 65535)
    (hwp0 : 0 ≤ wp) (hfit : wp + nlen + 4 ≤ endv) (heml : endv ≤ mlen) (hml : mlen ≤ aU8VecLenTyped out)
    (hmh0 : 0 ≤ mhops) (hmh1 : mhops ≤ 255) :
    let w := dns_checked_dns_write_question_typed out wp name np nlen qtype qclass
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + nlen + 4 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    dns_checked_dns_read_question_typed w wp endv mlen mhops afwd =
      DnsCheckedDnsquestionres.dns_checked_dnsquestionres nlen qtype qclass (wp + nlen + 4) 0 := by
  dsimp only
  have hnb := dns_name_uncomp_valid_bounds name np (np + nlen) hval
  have hsn : codec_emit_check_lit_span_typed (aU8VecLenTyped name) np nlen = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg name, hnb.1, by omega, by omega, by omega⟩
  have hso : codec_emit_check_lit_span_typed (aU8VecLenTyped out) wp (nlen + 4) = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg out, hwp0, by omega, by omega, by omega⟩
  have hn_eq : (nlen.toNat : Int) = nlen := by omega
  let wc := dns_checked_copy_u8_span_typed out wp name np nlen (by omega)
  let w1 := dns_checked_put_u16be_typed wc (wp + nlen) qtype
  let w2 := dns_checked_put_u16be_typed w1 (wp + nlen + 2) qclass
  have hwr : dns_checked_dns_write_question_typed out wp name np nlen qtype qclass = w2 := by
    unfold dns_checked_dns_write_question_typed
    simp only [show ¬ (nlen < 1) by omega, show ¬ (nlen > 255) by omega, hsn, hval, hso,
               show ¬ (qtype < 0) by omega, show ¬ (qtype > 65535) by omega,
               show ¬ (qclass < 0) by omega, show ¬ (qclass > 65535) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rfl
  rw [hwr]
  have pc0 := copy_u8_span_props nlen.toNat out wp name np hwp0 (by omega) hnb.1 (by omega)
  simp only [hn_eq] at pc0
  have pc : aU8VecLenTyped wc = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + nlen ≤ j) → aU8VecRefTyped wc j = aU8VecRefTyped out j) ∧
      (∀ j, 0 ≤ j → j < nlen → aU8VecRefTyped wc (wp + j) = aU8VecRefTyped name (np + j)) := pc0
  have p1 := dns_put_u16be_props wc (wp + nlen) qtype hqt.1 hqt.2 (by omega) (by rw [pc.1]; omega)
  have hl1 : aU8VecLenTyped w1 = aU8VecLenTyped out := (p1.1).trans pc.1
  have p2 := dns_put_u16be_props w1 (wp + nlen + 2) qclass hqc.1 hqc.2 (by omega) (by rw [hl1]; omega)
  have hlen : aU8VecLenTyped w2 = aU8VecLenTyped out := (p2.1).trans hl1
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · exact (p2.2.1 j hj (by omega)).trans <| (p1.2.1 j hj (by omega)).trans (pc.2.1 j hj (by omega))
  · unfold dns_checked_dns_read_question_typed
    have hrn := read_copied_uncomp_name w2 name wp np nlen endv mlen mhops afwd hval
      hwp0 (by omega) heml (by rw [hlen]; exact hml) hmh0 hmh1
      (fun j hj0 hj1 =>
        (p2.2.1 (wp + j) (by omega) (Or.inl (by omega))).trans <|
        (p1.2.1 (wp + j) (by omega) (Or.inl (by omega))).trans (pc.2.2 j hj0 (by omega)))
    rw [hrn]; dsimp only
    have hs4 : codec_emit_check_lit_span_typed endv (wp + nlen) 4 = true :=
      (check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, by omega, by omega⟩
    simp only [show (0 : Int) + 0 = 0 by rfl, decide_true, Bool.not_true, Bool.false_eq_true,
               show wp + nlen + 0 = wp + nlen by omega, hs4, ↓reduceDIte]
    have g1 : dns_checked_get_u16be_typed w1 (wp + nlen) = qtype := p1.2.2
    have g2 : dns_checked_get_u16be_typed w2 (wp + nlen + 2) = qclass := p2.2.2
    have gqt : dns_checked_get_u16be_typed w2 (wp + nlen) = qtype := by
      rw [← g1]; unfold dns_checked_get_u16be_typed
      have hr0 : aU8VecRefTyped w2 (wp + nlen) = aU8VecRefTyped w1 (wp + nlen) :=
        p2.2.1 (wp + nlen) (by omega) (Or.inl (by omega))
      have hr1 : aU8VecRefTyped w2 (wp + nlen + 1) = aU8VecRefTyped w1 (wp + nlen + 1) :=
        p2.2.1 (wp + nlen + 1) (by omega) (Or.inl (by omega))
      simp only [hlen, hl1, dns_get_eq w2 (wp + nlen) (by omega) (by rw [hlen]; omega),
                 dns_get_eq w2 (wp + nlen + 1) (by omega) (by rw [hlen]; omega),
                 dns_get_eq w1 (wp + nlen) (by omega) (by rw [hl1]; omega),
                 dns_get_eq w1 (wp + nlen + 1) (by omega) (by rw [hl1]; omega), hr0, hr1]
    rw [gqt, g2, show nlen + 0 = nlen by omega]

theorem dns_rr_hdr_rdlen_non_overread (buf : List Int) (pos endv mlen mhops : Int) (afwd : Bool) :
    (match dns_checked_dns_read_rr_hdr_typed buf pos endv mlen mhops afwd with
     | .dns_checked_dnsrrhdrres nl rt rc ttl rdl rpos nx err =>
       err = 0 →
         1 ≤ nl ∧ nl ≤ 255 ∧ 0 ≤ pos ∧ pos + 11 ≤ rpos ∧ rpos ≤ nx ∧
         nx = rpos + rdl ∧ nx ≤ endv ∧ endv ≤ mlen ∧ mlen ≤ aU8VecLenTyped buf ∧
         0 ≤ rt ∧ rt ≤ 65535 ∧ 0 ≤ rc ∧ rc ≤ 65535 ∧ 0 ≤ ttl ∧ ttl ≤ 4294967295 ∧
         0 ≤ rdl ∧ rdl ≤ 65535) ∧
    (endv - pos < 11 →
      match dns_checked_dns_read_rr_hdr_typed buf pos endv mlen mhops afwd with
      | .dns_checked_dnsrrhdrres _ _ _ _ _ _ _ err => err ≠ 0) := by
  have hnb := dns_name_bounds_and_monotonicity buf pos endv mlen mhops true afwd
  unfold dns_checked_dns_read_rr_hdr_typed
  cases hr : dns_checked_dns_read_name_typed buf pos endv mlen mhops true afwd with
  | dns_checked_dnsnameres wl p1 hp e =>
    rw [hr] at hnb; dsimp only at hnb ⊢
    refine ⟨?_, fun hlt => ?_⟩
    · by_cases he0 : (!decide (e + 0 = 0)) = true
      · simp only [he0, ↓reduceDIte]; intro h
        simp only [Bool.not_eq_true', decide_eq_false_iff_not] at he0; omega
      · simp only [he0, Bool.false_eq_true, ↓reduceDIte]
        by_cases hs10 : (!codec_emit_check_lit_span_typed endv (p1 + 0) 10) = true
        · simp only [hs10, ↓reduceDIte]; intro h; omega
        · simp only [hs10, Bool.false_eq_true, ↓reduceDIte]
          by_cases hsrd : (!codec_emit_check_lit_span_typed endv (p1 + 0 + 10) (dns_checked_get_u16be_typed buf (p1 + 0 + 8))) = true
          · simp only [hsrd, ↓reduceDIte]; intro h; omega
          · simp only [hsrd, Bool.false_eq_true, ↓reduceDIte]; intro _
            have hez : e = 0 := by have := not_bang_eq_true he0; simp only [decide_eq_true_eq] at this; omega
            have hb := hnb hez
            have hs10' := (check_lit_span_iff endv (p1 + 0) 10).1 (not_bang_eq_true hs10)
            have hsrd' := (check_lit_span_iff endv (p1 + 0 + 10) (dns_checked_get_u16be_typed buf (p1 + 0 + 8))).1 (not_bang_eq_true hsrd)
            have hrt := dns_get_u16be_bounds buf (p1 + 0); have hrc := dns_get_u16be_bounds buf (p1 + 0 + 2)
            have httl := dns_get_u32be_bounds buf (p1 + 0 + 4); have hrdl := dns_get_u16be_bounds buf (p1 + 0 + 8)
            refine ⟨by omega, by omega, by omega, by omega, by omega, trivial, by omega, by omega, by omega,
                    hrt.1, hrt.2, hrc.1, hrc.2, httl.1, httl.2, hrdl.1, hrdl.2⟩
    · by_cases he0 : (!decide (e + 0 = 0)) = true
      · simp only [he0, ↓reduceDIte]; simp only [Bool.not_eq_true', decide_eq_false_iff_not] at he0; omega
      · simp only [he0, Bool.false_eq_true, ↓reduceDIte]
        by_cases hs10 : (!codec_emit_check_lit_span_typed endv (p1 + 0) 10) = true
        · simp only [hs10, ↓reduceDIte]; decide
        · simp only [hs10, Bool.false_eq_true, ↓reduceDIte]
          have hez : e = 0 := by have := not_bang_eq_true he0; simp only [decide_eq_true_eq] at this; omega
          have hb := hnb hez
          have hs10' := (check_lit_span_iff endv (p1 + 0) 10).1 (not_bang_eq_true hs10)
          omega

theorem dns_rr_hdr_roundtrip (out name : List Int) (wp np nlen endv mlen rt rc ttl rdl mhops : Int) (afwd : Bool)
    (hval : dns_checked_dns_uncomp_name_valid_p_typed name np (np + nlen) = true)
    (hrt : 0 ≤ rt ∧ rt ≤ 65535) (hrc : 0 ≤ rc ∧ rc ≤ 65535)
    (httl : 0 ≤ ttl ∧ ttl ≤ 4294967295) (hrdl : 0 ≤ rdl ∧ rdl ≤ 65535)
    (hwp0 : 0 ≤ wp) (hfit : wp + nlen + 10 + rdl ≤ endv) (heml : endv ≤ mlen) (hml : mlen ≤ aU8VecLenTyped out)
    (hmh0 : 0 ≤ mhops) (hmh1 : mhops ≤ 255) :
    let w := dns_checked_dns_write_rr_hdr_typed out wp name np nlen rt rc ttl rdl
    aU8VecLenTyped w = aU8VecLenTyped out ∧
    (∀ j, 0 ≤ j → (j < wp ∨ wp + nlen + 10 ≤ j) → aU8VecRefTyped w j = aU8VecRefTyped out j) ∧
    dns_checked_dns_read_rr_hdr_typed w wp endv mlen mhops afwd =
      DnsCheckedDnsrrhdrres.dns_checked_dnsrrhdrres nlen rt rc ttl rdl (wp + nlen + 10) (wp + nlen + 10 + rdl) 0 := by
  dsimp only
  have hnb := dns_name_uncomp_valid_bounds name np (np + nlen) hval
  have hsn : codec_emit_check_lit_span_typed (aU8VecLenTyped name) np nlen = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg name, hnb.1, by omega, by omega, by omega⟩
  have hso : codec_emit_check_lit_span_typed (aU8VecLenTyped out) wp (nlen + 10) = true :=
    (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg out, hwp0, by omega, by omega, by omega⟩
  have hn_eq : (nlen.toNat : Int) = nlen := by omega
  let wc := dns_checked_copy_u8_span_typed out wp name np nlen (by omega)
  let w1 := dns_checked_put_u16be_typed wc (wp + nlen) rt
  let w2 := dns_checked_put_u16be_typed w1 (wp + nlen + 2) rc
  let w3 := dns_checked_put_u32be_typed w2 (wp + nlen + 4) ttl
  let w4 := dns_checked_put_u16be_typed w3 (wp + nlen + 8) rdl
  have hwr : dns_checked_dns_write_rr_hdr_typed out wp name np nlen rt rc ttl rdl = w4 := by
    unfold dns_checked_dns_write_rr_hdr_typed
    simp only [show ¬ (nlen < 1) by omega, show ¬ (nlen > 255) by omega, hsn, hval, hso,
               show ¬ (rt < 0) by omega, show ¬ (rt > 65535) by omega,
               show ¬ (rc < 0) by omega, show ¬ (rc > 65535) by omega,
               show ¬ (ttl < 0) by omega, show ¬ (ttl > 4294967295) by omega,
               show ¬ (rdl < 0) by omega, show ¬ (rdl > 65535) by omega,
               Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rfl
  rw [hwr]
  have pc0 := copy_u8_span_props nlen.toNat out wp name np hwp0 (by omega) hnb.1 (by omega)
  simp only [hn_eq] at pc0
  have pc : aU8VecLenTyped wc = aU8VecLenTyped out ∧
      (∀ j, 0 ≤ j → (j < wp ∨ wp + nlen ≤ j) → aU8VecRefTyped wc j = aU8VecRefTyped out j) ∧
      (∀ j, 0 ≤ j → j < nlen → aU8VecRefTyped wc (wp + j) = aU8VecRefTyped name (np + j)) := pc0
  have p1 := dns_put_u16be_props wc (wp + nlen) rt hrt.1 hrt.2 (by omega) (by rw [pc.1]; omega)
  have hl1 : aU8VecLenTyped w1 = aU8VecLenTyped out := (p1.1).trans pc.1
  have p2 := dns_put_u16be_props w1 (wp + nlen + 2) rc hrc.1 hrc.2 (by omega) (by rw [hl1]; omega)
  have hl2 : aU8VecLenTyped w2 = aU8VecLenTyped out := (p2.1).trans hl1
  have p3 := dns_put_u32be_props w2 (wp + nlen + 4) ttl httl.1 httl.2 (by omega) (by rw [hl2]; omega)
  have hl3 : aU8VecLenTyped w3 = aU8VecLenTyped out := (p3.1).trans hl2
  have p4 := dns_put_u16be_props w3 (wp + nlen + 8) rdl hrdl.1 hrdl.2 (by omega) (by rw [hl3]; omega)
  have hlen : aU8VecLenTyped w4 = aU8VecLenTyped out := (p4.1).trans hl3
  refine ⟨hlen, fun j hj ho => ?_, ?_⟩
  · exact (p4.2.1 j hj (by omega)).trans <| (p3.2.1 j hj (by omega)).trans <|
      (p2.2.1 j hj (by omega)).trans <| (p1.2.1 j hj (by omega)).trans (pc.2.1 j hj (by omega))
  · unfold dns_checked_dns_read_rr_hdr_typed
    have hrn := read_copied_uncomp_name w4 name wp np nlen endv mlen mhops afwd hval
      hwp0 (by omega) heml (by rw [hlen]; exact hml) hmh0 hmh1
      (fun j hj0 hj1 =>
        (p4.2.1 (wp + j) (by omega) (Or.inl (by omega))).trans <|
        (p3.2.1 (wp + j) (by omega) (Or.inl (by omega))).trans <|
        (p2.2.1 (wp + j) (by omega) (Or.inl (by omega))).trans <|
        (p1.2.1 (wp + j) (by omega) (Or.inl (by omega))).trans (pc.2.2 j hj0 (by omega)))
    rw [hrn]; dsimp only
    have hs10 : codec_emit_check_lit_span_typed endv (wp + nlen) 10 = true :=
      (check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, by omega, by omega⟩
    simp only [show (0 : Int) + 0 = 0 by rfl, decide_true, Bool.not_true, Bool.false_eq_true,
               show wp + nlen + 0 = wp + nlen by omega, hs10, ↓reduceDIte]
    have g1 : dns_checked_get_u16be_typed w1 (wp + nlen) = rt := p1.2.2
    have g2 : dns_checked_get_u16be_typed w2 (wp + nlen + 2) = rc := p2.2.2
    have g3 : dns_checked_get_u32be_typed w3 (wp + nlen + 4) = ttl := p3.2.2
    have g4 : dns_checked_get_u16be_typed w4 (wp + nlen + 8) = rdl := p4.2.2
    have grt : dns_checked_get_u16be_typed w4 (wp + nlen) = rt := by
      rw [← g1]; unfold dns_checked_get_u16be_typed
      have hr0 : aU8VecRefTyped w4 (wp + nlen) = aU8VecRefTyped w1 (wp + nlen) :=
        (p4.2.1 (wp + nlen) (by omega) (Or.inl (by omega))).trans <|
          (p3.2.1 (wp + nlen) (by omega) (Or.inl (by omega))).trans (p2.2.1 (wp + nlen) (by omega) (Or.inl (by omega)))
      have hr1 : aU8VecRefTyped w4 (wp + nlen + 1) = aU8VecRefTyped w1 (wp + nlen + 1) :=
        (p4.2.1 (wp + nlen + 1) (by omega) (Or.inl (by omega))).trans <|
          (p3.2.1 (wp + nlen + 1) (by omega) (Or.inl (by omega))).trans (p2.2.1 (wp + nlen + 1) (by omega) (Or.inl (by omega)))
      simp only [hlen, hl1, hr0, hr1]
    have grc : dns_checked_get_u16be_typed w4 (wp + nlen + 2) = rc := by
      rw [← g2]; unfold dns_checked_get_u16be_typed
      have hr0 : aU8VecRefTyped w4 (wp + nlen + 2) = aU8VecRefTyped w2 (wp + nlen + 2) :=
        (p4.2.1 (wp + nlen + 2) (by omega) (Or.inl (by omega))).trans (p3.2.1 (wp + nlen + 2) (by omega) (Or.inl (by omega)))
      have hr1 : aU8VecRefTyped w4 (wp + nlen + 2 + 1) = aU8VecRefTyped w2 (wp + nlen + 2 + 1) :=
        (p4.2.1 (wp + nlen + 2 + 1) (by omega) (Or.inl (by omega))).trans (p3.2.1 (wp + nlen + 2 + 1) (by omega) (Or.inl (by omega)))
      simp only [hlen, hl2, hr0, hr1]
    have gttl : dns_checked_get_u32be_typed w4 (wp + nlen + 4) = ttl := by
      rw [← g3]; unfold dns_checked_get_u32be_typed
      have hr0 : aU8VecRefTyped w4 (wp + nlen + 4) = aU8VecRefTyped w3 (wp + nlen + 4) :=
        p4.2.1 (wp + nlen + 4) (by omega) (Or.inl (by omega))
      have hr1 : aU8VecRefTyped w4 (wp + nlen + 4 + 1) = aU8VecRefTyped w3 (wp + nlen + 4 + 1) :=
        p4.2.1 (wp + nlen + 4 + 1) (by omega) (Or.inl (by omega))
      have hr2 : aU8VecRefTyped w4 (wp + nlen + 4 + 2) = aU8VecRefTyped w3 (wp + nlen + 4 + 2) :=
        p4.2.1 (wp + nlen + 4 + 2) (by omega) (Or.inl (by omega))
      have hr3 : aU8VecRefTyped w4 (wp + nlen + 4 + 3) = aU8VecRefTyped w3 (wp + nlen + 4 + 3) :=
        p4.2.1 (wp + nlen + 4 + 3) (by omega) (Or.inl (by omega))
      simp only [hlen, hl3, hr0, hr1, hr2, hr3]
    have hsrd : codec_emit_check_lit_span_typed endv (wp + nlen + 10) rdl = true :=
      (check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, by omega, by omega⟩
    rw [grt, grc, gttl, g4]
    simp only [hsrd, Bool.not_true, Bool.false_eq_true, ↓reduceDIte, show nlen + 0 = nlen by omega]

/-! ## Section 4: RFC 6891 EDNS0 OPT, Exact TLV Tiling, RDATA Rules & End-to-End Message Scan -/

theorem dns_opt_rr_rfc6891_sound (buf : List Int) (nlen rc ttl rpos rdl : Int) (aopt oseen : Bool) :
    (aopt = false → dns_checked_dns_validate_opt_rr_typed buf nlen rc ttl rpos rdl aopt oseen =
       DnsCheckedDnsoptres.dns_checked_dnsoptres 0 0 0 false 0 0 (-1) (-10)) ∧
    (aopt = true ∧ oseen = true → dns_checked_dns_validate_opt_rr_typed buf nlen rc ttl rpos rdl aopt oseen =
       DnsCheckedDnsoptres.dns_checked_dnsoptres 0 0 0 false 0 0 (-1) (-11)) ∧
    (aopt = true ∧ oseen = false ∧ nlen ≠ 1 → dns_checked_dns_validate_opt_rr_typed buf nlen rc ttl rpos rdl aopt oseen =
       DnsCheckedDnsoptres.dns_checked_dnsoptres 0 0 0 false 0 0 (-1) (-12)) ∧
    (aopt = true ∧ oseen = false ∧ nlen = 1 ∧ 0 ≤ rc ∧ rc ≤ 65535 ∧ 0 ≤ ttl ∧ ttl ≤ 4294967295 ∧
     (rdl < 0 ∨ rdl > 65535) →
       dns_checked_dns_validate_opt_rr_typed buf nlen rc ttl rpos rdl aopt oseen =
         DnsCheckedDnsoptres.dns_checked_dnsoptres 0 0 0 false 0 0 (-1) (-8)) ∧
    (aopt = true ∧ oseen = false ∧ nlen = 1 ∧ 0 ≤ rc ∧ rc ≤ 65535 ∧ 0 ≤ ttl ∧ ttl ≤ 4294967295 ∧
     0 ≤ rpos ∧ 1 ≤ rdl ∧ rdl < 4 ∧ rpos + rdl ≤ aU8VecLenTyped buf →
       dns_checked_dns_validate_opt_rr_typed buf nlen rc ttl rpos rdl aopt oseen =
         DnsCheckedDnsoptres.dns_checked_dnsoptres 0 0 0 false 0 0 (-1) (-9)) ∧
    (match dns_checked_dns_validate_opt_rr_typed buf nlen rc ttl rpos rdl aopt oseen with
     | .dns_checked_dnsoptres udp er ver _ zf nopts nx err =>
       err = 0 →
         aopt = true ∧ oseen = false ∧ nlen = 1 ∧ 0 ≤ rdl ∧ rdl ≤ 65535 ∧ nx = rpos + rdl ∧ nx ≤ aU8VecLenTyped buf ∧
         0 ≤ udp ∧ udp ≤ 65535 ∧ 0 ≤ er ∧ er ≤ 255 ∧ 0 ≤ ver ∧ ver ≤ 255 ∧
         0 ≤ zf ∧ zf ≤ 32767 ∧ 0 ≤ nopts) := by
  refine ⟨fun ha => by unfold dns_checked_dns_validate_opt_rr_typed; simp [ha],
          fun ⟨ha, ho⟩ => by unfold dns_checked_dns_validate_opt_rr_typed; simp [ha, ho],
          fun ⟨ha, ho, hn⟩ => by unfold dns_checked_dns_validate_opt_rr_typed; simp [ha, ho, hn],
          fun ⟨ha, ho, hn, hrc0, hrc1, ht0, ht1, hrb⟩ => ?_,
          fun ⟨ha, ho, hn, hrc0, hrc1, ht0, ht1, hrp0, hrd1, hrd4, hfit⟩ => ?_, ?_⟩
  · unfold dns_checked_dns_validate_opt_rr_typed
    have hrc_ok : (((decide (rc < 0) || decide (rc > 65535)) || decide (ttl < 0)) || decide (ttl > 4294967295)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [ha, ho, hn, hrc_ok, Bool.not_true, Bool.false_eq_true, decide_true, ↓reduceDIte]
    rcases hrb with hneg | hgt
    · simp only [hneg, ↓reduceDIte]
    · by_cases hneg : rdl < 0 <;> simp only [hneg, hgt, ↓reduceDIte]
  · unfold dns_checked_dns_validate_opt_rr_typed
    have hsp : codec_emit_check_lit_span_typed (aU8VecLenTyped buf) rpos rdl = true :=
      (check_lit_span_iff _ _ _).2 ⟨u8Len_nonneg buf, hrp0, by omega, by omega, by omega⟩
    have hrc_ok : (((decide (rc < 0) || decide (rc > 65535)) || decide (ttl < 0)) || decide (ttl > 4294967295)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [ha, ho, hn, hrc_ok, show ¬ (rdl < 0) by omega, show ¬ (rdl > 65535) by omega,
               hsp, Bool.not_true, Bool.false_eq_true, decide_true, ↓reduceDIte]
    rw [dns_checked_dns_opt_tlvs_loop_typed]
    have hsp4 : codec_emit_check_lit_span_typed (rpos + rdl) rpos 4 = false := by
      cases h0 : codec_emit_check_lit_span_typed (rpos + rdl) rpos 4 with
      | false => rfl
      | true => have := (check_lit_span_iff _ _ _).1 h0; omega
    simp only [show ¬ (rpos = rpos + rdl) by omega, show ¬ (rdl ≤ 0) by omega,
               show ¬ (rpos > rpos + rdl) by omega, hsp4, Bool.not_false, ↓reduceDIte, show (-9 : Int) < 0 by decide]
  · unfold dns_checked_dns_validate_opt_rr_typed
    by_cases ha : (!aopt) = true
    · simp only [ha, ↓reduceDIte]; intro h; omega
    · simp only [ha, Bool.false_eq_true, ↓reduceDIte]
      by_cases ho : oseen = true
      · simp only [ho, ↓reduceDIte]; intro h; omega
      · simp only [ho, Bool.false_eq_true, ↓reduceDIte]
        by_cases hn : (!decide (nlen = 1)) = true
        · simp only [hn, ↓reduceDIte]; intro h; omega
        · simp only [hn, Bool.false_eq_true, ↓reduceDIte]
          by_cases hrc : (((decide (rc < 0) || decide (rc > 65535)) || decide (ttl < 0)) || decide (ttl > 4294967295)) = true
          · simp only [hrc, ↓reduceDIte]; intro h; omega
          · simp only [hrc, Bool.false_eq_true, ↓reduceDIte]
            by_cases hrneg : rdl < 0
            · simp only [hrneg, ↓reduceDIte]; intro h; omega
            · by_cases hrgt : rdl > 65535
              · simp only [hrneg, hrgt, ↓reduceDIte]; intro h; omega
              · by_cases hsp : (!codec_emit_check_lit_span_typed (aU8VecLenTyped buf) rpos rdl) = true
                · simp only [hrneg, hrgt, hsp, ↓reduceDIte]; intro h; omega
                · simp only [hrneg, hrgt, hsp, Bool.false_eq_true, ↓reduceDIte]
                  have hsp' := (check_lit_span_iff (aU8VecLenTyped buf) rpos rdl).1 (not_bang_eq_true hsp)
                  by_cases hno : dns_checked_dns_opt_tlvs_loop_typed buf rpos (rpos + rdl) 0 rdl (by omega) < 0
                  · simp only [hno, ↓reduceDIte]; intro h; omega
                  · simp only [hno, ↓reduceDIte]; intro _
                    have ha' : aopt = true := not_bang_eq_true ha
                    have ho' : oseen = false := by cases oseen with | false => rfl | true => exact False.elim (ho rfl)
                    have hn' : nlen = 1 := by have := not_bang_eq_true hn; simpa using this
                    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hrc
                    simp only [fdiv_pos_eq ttl 16777216 (by omega), fdiv_pos_eq ttl 65536 (by omega),
                               fmod_pos_eq _ 256 (by omega), fmod_pos_eq ttl 32768 (by omega)]
                    refine ⟨ha', trivial, hn', by omega, by omega, trivial, by omega, by omega, by omega,
                            by omega, by omega, by omega, by omega, by omega, by omega, by omega⟩

private inductive ValidOptTlvs (buf : List Int) (rend : Int) : Int → Int → Prop where
  | nil : ValidOptTlvs buf rend rend 0
  | cons (pos cnt : Int)
      (h4 : codec_emit_check_lit_span_typed rend pos 4 = true)
      (holen : codec_emit_check_lit_span_typed rend (pos + 4) (dns_checked_get_u16be_typed buf (pos + 2)) = true)
      (hrest : ValidOptTlvs buf rend (pos + 4 + dns_checked_get_u16be_typed buf (pos + 2)) cnt) :
      ValidOptTlvs buf rend pos (cnt + 1)

theorem dns_opt_tlvs_tiling_exact :
    (∀ (k : Nat) (buf : List Int) (pos rend cnt : Int),
      0 ≤ cnt →
      dns_checked_dns_opt_tlvs_loop_typed buf pos rend cnt (k : Int) (by omega) ≥ 0 →
      ValidOptTlvs buf rend pos (dns_checked_dns_opt_tlvs_loop_typed buf pos rend cnt (k : Int) (by omega) - cnt)) ∧
    dns_checked_dns_opt_tlvs_loop_typed [0, 1, 0, 0] 0 4 0 4 (by decide) = 1 ∧
    dns_checked_dns_opt_tlvs_loop_typed [0, 0, 0, 1] 0 4 0 4 (by decide) = -9 ∧
    dns_checked_dns_opt_tlvs_loop_typed [0, 1, 0, 2, 0] 0 5 0 5 (by decide) = -9 ∧
    dns_checked_dns_opt_tlvs_loop_typed [0, 1, 0, 1, 42, 0, 2, 0, 0] 0 9 0 9 (by decide) = 2 := by
  have hind : ∀ (k : Nat) (buf : List Int) (pos rend cnt : Int),
      0 ≤ cnt →
      dns_checked_dns_opt_tlvs_loop_typed buf pos rend cnt (k : Int) (by omega) ≥ 0 →
      ValidOptTlvs buf rend pos (dns_checked_dns_opt_tlvs_loop_typed buf pos rend cnt (k : Int) (by omega) - cnt) := by
    intro k; induction k with
    | zero =>
      intro buf pos rend cnt _ hge
      rw [dns_checked_dns_opt_tlvs_loop_typed] at hge ⊢
      by_cases he : pos = rend
      · subst he; simp only [↓reduceDIte, Int.sub_self]; exact ValidOptTlvs.nil
      · simp only [he, show ((0 : Nat) : Int) ≤ 0 by decide, ↓reduceDIte] at hge; omega
    | succ k ih =>
      intro buf pos rend cnt hc0 hge
      rw [dns_checked_dns_opt_tlvs_loop_typed] at hge ⊢
      by_cases he : pos = rend
      · subst he; simp only [↓reduceDIte, Int.sub_self]; exact ValidOptTlvs.nil
      · simp only [he, show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte] at hge ⊢
        by_cases hbad : (if _ : pos > rend then true else !codec_emit_check_lit_span_typed rend pos 4) = true
        · simp only [hbad, ↓reduceDIte] at hge; omega
        · simp only [hbad, Bool.false_eq_true, ↓reduceDIte] at hge ⊢
          have h4 : codec_emit_check_lit_span_typed rend pos 4 = true := by
            by_cases hgt : pos > rend
            · simp [hgt] at hbad
            · simp only [hgt, ↓reduceDIte] at hbad; exact not_bang_eq_true hbad
          by_cases ho : (!codec_emit_check_lit_span_typed rend (pos + 4) (dns_checked_get_u16be_typed buf (pos + 2))) = true
          · simp only [ho, ↓reduceDIte] at hge; omega
          · simp only [ho, Bool.false_eq_true, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega] at hge ⊢
            have holen : codec_emit_check_lit_span_typed rend (pos + 4) (dns_checked_get_u16be_typed buf (pos + 2)) = true :=
              not_bang_eq_true ho
            have hrec := ih buf (pos + 4 + dns_checked_get_u16be_typed buf (pos + 2)) rend (cnt + 1) (by omega) hge
            have heq : dns_checked_dns_opt_tlvs_loop_typed buf (pos + 4 + dns_checked_get_u16be_typed buf (pos + 2)) rend (cnt + 1) (k : Int) (by omega) - cnt =
                (dns_checked_dns_opt_tlvs_loop_typed buf (pos + 4 + dns_checked_get_u16be_typed buf (pos + 2)) rend (cnt + 1) (k : Int) (by omega) - (cnt + 1)) + 1 := by omega
            rw [heq]; exact ValidOptTlvs.cons pos _ h4 holen hrec
  refine ⟨hind, ?_, ?_, ?_, ?_⟩
  · rw [dns_checked_dns_opt_tlvs_loop_typed]
    have h4 : codec_emit_check_lit_span_typed 4 0 4 = true := by decide
    have ho : dns_checked_get_u16be_typed [0, 1, 0, 0] (0 + 2) = 0 := by decide
    have hs : codec_emit_check_lit_span_typed 4 (0 + 4) 0 = true := by decide
    simp only [show ¬ ((0 : Int) = 4) by decide, show ¬ ((4 : Int) ≤ 0) by decide,
               show ¬ ((0 : Int) > 4) by decide, h4, ho, hs, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_opt_tlvs_loop_typed]; simp
  · rw [dns_checked_dns_opt_tlvs_loop_typed]
    have h4 : codec_emit_check_lit_span_typed 4 0 4 = true := by decide
    have ho : dns_checked_get_u16be_typed [0, 0, 0, 1] (0 + 2) = 1 := by decide
    have hs : codec_emit_check_lit_span_typed 4 (0 + 4) 1 = false := by decide
    simp only [show ¬ ((0 : Int) = 4) by decide, show ¬ ((4 : Int) ≤ 0) by decide,
               show ¬ ((0 : Int) > 4) by decide, h4, ho, hs, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · rw [dns_checked_dns_opt_tlvs_loop_typed]
    have h4 : codec_emit_check_lit_span_typed 5 0 4 = true := by decide
    have ho : dns_checked_get_u16be_typed [0, 1, 0, 2, 0] (0 + 2) = 2 := by decide
    have hs : codec_emit_check_lit_span_typed 5 (0 + 4) 2 = false := by decide
    simp only [show ¬ ((0 : Int) = 5) by decide, show ¬ ((5 : Int) ≤ 0) by decide,
               show ¬ ((0 : Int) > 5) by decide, h4, ho, hs, Bool.not_true, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · rw [dns_checked_dns_opt_tlvs_loop_typed]
    have h4a : codec_emit_check_lit_span_typed 9 0 4 = true := by decide
    have hoa : dns_checked_get_u16be_typed [0, 1, 0, 1, 42, 0, 2, 0, 0] (0 + 2) = 1 := by decide
    have hsa : codec_emit_check_lit_span_typed 9 (0 + 4) 1 = true := by decide
    simp only [show ¬ ((0 : Int) = 9) by decide, show ¬ ((9 : Int) ≤ 0) by decide,
               show ¬ ((0 : Int) > 9) by decide, h4a, hoa, hsa, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_opt_tlvs_loop_typed]
    have h4b : codec_emit_check_lit_span_typed 9 (0 + 4 + 1) 4 = true := by decide
    have hob : dns_checked_get_u16be_typed [0, 1, 0, 1, 42, 0, 2, 0, 0] (0 + 4 + 1 + 2) = 0 := by decide
    have hsb : codec_emit_check_lit_span_typed 9 (0 + 4 + 1 + 4) 0 = true := by decide
    simp only [show ¬ ((0 : Int) + 4 + 1 = 9) by decide, show ¬ ((9 : Int) - 1 ≤ 0) by decide,
               show ¬ ((0 : Int) + 4 + 1 > 9) by decide, h4b, hob, hsb, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_opt_tlvs_loop_typed]; simp

theorem dns_rdata_exact_lengths (buf : List Int) (rstart rend mlen mhops : Int) (afwd : Bool)
    (h0 : 0 ≤ rstart) (h1 : rstart ≤ rend) (h2 : rend ≤ mlen) (h3 : mlen ≤ aU8VecLenTyped buf) :
    ((dns_checked_dns_validate_rdata_typed buf 1 rstart rend mlen mhops afwd = 0) ↔ rend - rstart = 4) ∧
    ((dns_checked_dns_validate_rdata_typed buf 28 rstart rend mlen mhops afwd = 0) ↔ rend - rstart = 16) ∧
    (rend = rstart → dns_checked_dns_validate_rdata_typed buf 16 rstart rend mlen mhops afwd = -15) ∧
    (rend - rstart < 5 → dns_checked_dns_validate_rdata_typed buf 43 rstart rend mlen mhops afwd = -15) ∧
    (rend - rstart < 4 → dns_checked_dns_validate_rdata_typed buf 48 rstart rend mlen mhops afwd = -15) ∧
    (rend - rstart < 19 → dns_checked_dns_validate_rdata_typed buf 46 rstart rend mlen mhops afwd = -15) ∧
    (rend - rstart < 3 → dns_checked_dns_validate_rdata_typed buf 15 rstart rend mlen mhops afwd = -15) ∧
    (rend - rstart < 7 → dns_checked_dns_validate_rdata_typed buf 33 rstart rend mlen mhops afwd = -15) := by
  have hc : ((((decide (rstart < 0) || decide (rend < 0)) || decide (rstart > rend)) ||
              decide (rend > mlen)) || decide (mlen > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold dns_checked_dns_validate_rdata_typed; simp only [hc, Bool.false_eq_true, ↓reduceDIte]; split <;> omega
  · unfold dns_checked_dns_validate_rdata_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((28 : Int) = 1) by decide, ↓reduceDIte]; split <;> omega
  · intro he; unfold dns_checked_dns_validate_rdata_typed
    have htxt : dns_checked_dns_validate_txt_rdata_typed buf rstart rend = false := by
      unfold dns_checked_dns_validate_txt_rdata_typed
      have hbad : (((decide (rstart < 0) || decide (rend < 0)) || decide (rstart ≥ rend)) || decide (rend > aU8VecLenTyped buf)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [hbad, ↓reduceDIte]
    simp only [hc, Bool.false_eq_true, htxt, show ¬ ((16 : Int) = 1) by decide,
               show ¬ ((16 : Int) = 28) by decide, ↓reduceDIte]
  · intro hlt; unfold dns_checked_dns_validate_rdata_typed
    simp only [hc, Bool.false_eq_true, show ¬ (rend - rstart ≥ 5) by omega,
               show ¬ ((43 : Int) = 1) by decide, show ¬ ((43 : Int) = 28) by decide,
               show ¬ ((43 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 43 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 43 = false by decide,
               show ¬ ((43 : Int) = 33) by decide, show ¬ ((43 : Int) = 39) by decide,
               show ¬ ((43 : Int) = 36) by decide, show ¬ ((43 : Int) = 6) by decide,
               show ¬ ((43 : Int) = 14) by decide, show ¬ ((43 : Int) = 17) by decide,
               show ¬ ((43 : Int) = 26) by decide, show ¬ ((43 : Int) = 35) by decide, ↓reduceDIte]
  · intro hlt; unfold dns_checked_dns_validate_rdata_typed
    simp only [hc, Bool.false_eq_true, show ¬ (rend - rstart ≥ 4) by omega,
               show ¬ ((48 : Int) = 1) by decide, show ¬ ((48 : Int) = 28) by decide,
               show ¬ ((48 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 48 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 48 = false by decide,
               show ¬ ((48 : Int) = 33) by decide, show ¬ ((48 : Int) = 39) by decide,
               show ¬ ((48 : Int) = 36) by decide, show ¬ ((48 : Int) = 6) by decide,
               show ¬ ((48 : Int) = 14) by decide, show ¬ ((48 : Int) = 17) by decide,
               show ¬ ((48 : Int) = 26) by decide, show ¬ ((48 : Int) = 35) by decide,
               show ¬ ((48 : Int) = 43) by decide, ↓reduceDIte]
  · intro hlt; unfold dns_checked_dns_validate_rdata_typed
    simp only [hc, Bool.false_eq_true, hlt,
               show ¬ ((46 : Int) = 1) by decide, show ¬ ((46 : Int) = 28) by decide,
               show ¬ ((46 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 46 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 46 = false by decide,
               show ¬ ((46 : Int) = 33) by decide, show ¬ ((46 : Int) = 39) by decide,
               show ¬ ((46 : Int) = 36) by decide, show ¬ ((46 : Int) = 6) by decide,
               show ¬ ((46 : Int) = 14) by decide, show ¬ ((46 : Int) = 17) by decide,
               show ¬ ((46 : Int) = 26) by decide, show ¬ ((46 : Int) = 35) by decide,
               show ¬ ((46 : Int) = 43) by decide, show ¬ ((46 : Int) = 48) by decide, ↓reduceDIte]
  · intro hlt; unfold dns_checked_dns_validate_rdata_typed
    simp only [hc, Bool.false_eq_true, hlt,
               show ¬ ((15 : Int) = 1) by decide, show ¬ ((15 : Int) = 28) by decide,
               show ¬ ((15 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 15 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 15 = true by decide, ↓reduceDIte]
  · intro hlt; unfold dns_checked_dns_validate_rdata_typed
    simp only [hc, Bool.false_eq_true, hlt,
               show ¬ ((33 : Int) = 1) by decide, show ¬ ((33 : Int) = 28) by decide,
               show ¬ ((33 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 33 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 33 = false by decide, ↓reduceDIte]

private theorem i32Wrap_of_range {v : Int} (h0 : -2147483648 ≤ v) (h1 : v ≤ 2147483647) :
    aI32Wrap v = v := by
  unfold aI32Wrap; dsimp only; split <;> omega

private theorem i32Ref_bounds (xs : List Int) (i : Int) :
    -2147483648 ≤ aI32VecRefTyped xs i ∧ aI32VecRefTyped xs i ≤ 2147483647 := by
  unfold aI32VecRefTyped aI32Wrap; dsimp only
  split
  · omega
  · split <;> omega

private theorem i32Len_set (xs : List Int) (i v : Int) :
    aI32VecLenTyped (aI32VecSetTyped xs i v) = aI32VecLenTyped xs := by
  unfold aI32VecLenTyped aI32VecSetTyped; dsimp only; repeat (first | rfl | split | simp)

private theorem i32Ref_set_same (xs : List Int) (i v : Int) (hi0 : 0 ≤ i)
    (hi1 : i < aI32VecLenTyped xs) (hv0 : -2147483648 ≤ v) (hv1 : v ≤ 2147483647) :
    aI32VecRefTyped (aI32VecSetTyped xs i v) i = v := by
  unfold aI32VecLenTyped at hi1; rw [Int.ofNat_eq_natCast] at hi1
  unfold aI32VecRefTyped aI32VecSetTyped
  have hlt : i.toNat < xs.length := by omega
  simp only [show ¬ (i < 0) by omega, ↓reduceIte, List.getElem?_set_self hlt, Option.getD_some]
  rw [i32Wrap_of_range hv0 hv1, i32Wrap_of_range hv0 hv1]

private theorem i32Ref_set_ne (xs : List Int) (i j v : Int) (hi0 : 0 ≤ i) (hj0 : 0 ≤ j) (hne : j ≠ i) :
    aI32VecRefTyped (aI32VecSetTyped xs i v) j = aI32VecRefTyped xs j := by
  unfold aI32VecRefTyped aI32VecSetTyped
  simp only [show ¬ (i < 0) by omega, show ¬ (j < 0) by omega, ↓reduceIte,
             List.getElem?_set_ne (show i.toNat ≠ j.toNat by omega)]

private theorem st_ret_name_props (st : List Int) (wl nx err : Int)
    (hl : 8 ≤ aI32VecLenTyped st)
    (hwl : -2147483648 ≤ wl ∧ wl ≤ 2147483647)
    (hnx : -2147483648 ≤ nx ∧ nx ≤ 2147483647)
    (herr : -2147483648 ≤ err ∧ err ≤ 2147483647) :
    let s := dns_checked_st_ret_name_typed st wl nx err
    aI32VecLenTyped s = aI32VecLenTyped st ∧
    aI32VecRefTyped s 0 = wl ∧ aI32VecRefTyped s 1 = nx ∧ aI32VecRefTyped s 3 = err := by
  dsimp only; unfold dns_checked_st_ret_name_typed
  have hc : ((((((decide (3 < aI32VecLenTyped st) && decide (wl ≥ -2147483648)) && decide (wl ≤ 2147483647)) &&
                decide (nx ≥ -2147483648)) && decide (nx ≤ 2147483647)) &&
              decide (err ≥ -2147483648)) && decide (err ≤ 2147483647)) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, ↓reduceDIte]
  refine ⟨by rw [i32Len_set, i32Len_set, i32Len_set], ?_, ?_, ?_⟩
  · rw [i32Ref_set_ne _ 3 0 _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 1 0 _ (by omega) (by omega) (by omega),
        i32Ref_set_same st 0 wl (by omega) (by omega) hwl.1 hwl.2]
  · rw [i32Ref_set_ne _ 3 1 _ (by omega) (by omega) (by omega),
        i32Ref_set_same _ 1 nx (by omega) (by rw [i32Len_set]; omega) hnx.1 hnx.2]
  · rw [i32Ref_set_same _ 3 err (by omega) (by rw [i32Len_set, i32Len_set]; omega) herr.1 herr.2]

private theorem st_ret_sec_props (st : List Int) (nx err unb oc : Int)
    (hl : 8 ≤ aI32VecLenTyped st)
    (hnx : -2147483648 ≤ nx ∧ nx ≤ 2147483647)
    (herr : -2147483648 ≤ err ∧ err ≤ 2147483647)
    (hunb : -2147483648 ≤ unb ∧ unb ≤ 2147483647)
    (hoc : -2147483648 ≤ oc ∧ oc ≤ 2147483647) :
    let s := dns_checked_st_ret_sec_typed st nx err unb oc
    aI32VecLenTyped s = aI32VecLenTyped st ∧
    aI32VecRefTyped s 1 = nx ∧ aI32VecRefTyped s 3 = err ∧
    aI32VecRefTyped s 5 = unb ∧ aI32VecRefTyped s 6 = oc := by
  dsimp only; unfold dns_checked_st_ret_sec_typed
  have hc : ((((((((decide (6 < aI32VecLenTyped st) && decide (nx ≥ -2147483648)) && decide (nx ≤ 2147483647)) &&
                  decide (err ≥ -2147483648)) && decide (err ≤ 2147483647)) &&
                decide (unb ≥ -2147483648)) && decide (unb ≤ 2147483647)) &&
              decide (oc ≥ -2147483648)) && decide (oc ≤ 2147483647)) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, ↓reduceDIte]
  refine ⟨by rw [i32Len_set, i32Len_set, i32Len_set, i32Len_set], ?_, ?_, ?_, ?_⟩
  · rw [i32Ref_set_ne _ 6 1 _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 5 1 _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 3 1 _ (by omega) (by omega) (by omega),
        i32Ref_set_same st 1 nx (by omega) (by omega) hnx.1 hnx.2]
  · rw [i32Ref_set_ne _ 6 3 _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 5 3 _ (by omega) (by omega) (by omega),
        i32Ref_set_same _ 3 err (by omega) (by rw [i32Len_set]; omega) herr.1 herr.2]
  · rw [i32Ref_set_ne _ 6 5 _ (by omega) (by omega) (by omega),
        i32Ref_set_same _ 5 unb (by omega) (by rw [i32Len_set, i32Len_set]; omega) hunb.1 hunb.2]
  · rw [i32Ref_set_same _ 6 oc (by omega) (by rw [i32Len_set, i32Len_set, i32Len_set]; omega) hoc.1 hoc.2]

private theorem st_ret_rdata_props (st : List Int) (rnb err : Int)
    (hl : 8 ≤ aI32VecLenTyped st)
    (hrnb : -2147483648 ≤ rnb ∧ rnb ≤ 2147483647)
    (herr : -2147483648 ≤ err ∧ err ≤ 2147483647) :
    let s := dns_checked_st_ret_rdata_typed st rnb err
    aI32VecLenTyped s = aI32VecLenTyped st ∧
    aI32VecRefTyped s 7 = rnb ∧ aI32VecRefTyped s 3 = err := by
  dsimp only; unfold dns_checked_st_ret_rdata_typed
  have hc : ((((decide (7 < aI32VecLenTyped st) && decide (rnb ≥ -2147483648)) && decide (rnb ≤ 2147483647)) &&
              decide (err ≥ -2147483648)) && decide (err ≤ 2147483647)) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hc, ↓reduceDIte]
  refine ⟨by rw [i32Len_set, i32Len_set], ?_, ?_⟩
  · rw [i32Ref_set_ne _ 3 7 _ (by omega) (by omega) (by omega),
        i32Ref_set_same st 7 rnb (by omega) (by omega) hrnb.1 hrnb.2]
  · rw [i32Ref_set_same _ 3 err (by omega) (by rw [i32Len_set]; omega) herr.1 herr.2]

private theorem st_step_hop_len (st : List Int) (hops ep p0 p1 cur : Int) :
    aI32VecLenTyped (dns_checked_st_step_hop_typed st hops ep p0 p1 cur) = aI32VecLenTyped st := by
  have hmv : ∀ (s : List Int) (o e : Int), aI32VecLenTyped (dns_checked_st_mark_vis_typed s o e) = aI32VecLenTyped s := by
    intro s o e; unfold dns_checked_st_mark_vis_typed; dsimp only; split
    · exact i32Len_set _ _ _
    · rfl
  have hss : ∀ (s : List Int) (i v : Int), aI32VecLenTyped (dns_checked_st_set_typed s i v) = aI32VecLenTyped s := by
    intro s i v; unfold dns_checked_st_set_typed; split
    · exact i32Len_set _ _ _
    · rfl
  unfold dns_checked_st_step_hop_typed
  split; · rfl
  split; · rw [hmv, hmv, hmv, hss]
  exact hmv _ _ _

private theorem dns_ptr_msg_bounds (buf st : List Int) (cur bound mlen b hops mhops p0 p1 ep : Int)
    (aptr afwd : Bool) (hb : 192 ≤ b ∧ b ≤ 255) :
    -2147483648 ≤ dns_checked_dns_ptr_check_msg_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 ep st ∧
    (dns_checked_dns_ptr_check_msg_typed buf cur bound mlen b hops mhops aptr afwd p0 p1 ep st ≥ 0 →
      hops + 1 ≤ mhops ∧ cur + 2 ≤ bound) := by
  unfold dns_checked_dns_ptr_check_msg_typed
  by_cases h1 : (!aptr) = true
  · simp only [h1, ↓reduceDIte]; omega
  · simp only [h1, Bool.false_eq_true, ↓reduceDIte]
    by_cases h2 : ((decide (cur < 0) || decide (cur + 2 > bound)) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = true
    · simp only [h2, ↓reduceDIte]; omega
    · simp only [h2, Bool.false_eq_true, ↓reduceDIte]
      simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at h2
      have hb1 : 0 ≤ (if _ : (decide (cur + 1 ≥ 0) && decide (cur + 1 < aU8VecLenTyped buf)) = true
                      then aU8VecRefTyped buf (cur + 1) else 0) := by
        split; · exact (u8Ref_bounds buf (cur + 1)).1
        · omega
      generalize (b - 192) * 256 + (if _ : (decide (cur + 1 ≥ 0) && decide (cur + 1 < aU8VecLenTyped buf)) = true then aU8VecRefTyped buf (cur + 1) else 0) = ptr at hb1 ⊢
      let pcell := if _ : ((((decide (ptr ≥ 0) && decide (ptr < 16384)) && decide (8 + ptr ≥ 0)) && decide (8 + ptr < aI32VecLenTyped st)) = true)
        then aI32VecRefTyped st (8 + ptr) else 0
      let ccell := if _ : ((((decide (ep > 0) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped st)) = true)
        then aI32VecRefTyped st (8 + cur) else 0
      by_cases hcy : (decide (ptr = cur) || if _ : ep > 0 then (((decide (ccell = ep) || decide (ccell = -1 - ep)) || decide (pcell = ep)) || decide (pcell = -1 - ep)) else (decide (ptr = p0) || decide (ptr = p1))) = true
      · simp only [pcell, ccell] at hcy; simp only [hcy, ↓reduceDIte]; omega
      · have hcy' := hcy; simp only [pcell, ccell] at hcy'; simp only [hcy', Bool.false_eq_true, ↓reduceDIte]
        by_cases ho : (decide (ptr < 12) || decide (ptr ≥ mlen)) = true
        · simp only [ho, ↓reduceDIte]; omega
        · simp only [ho, Bool.false_eq_true, ↓reduceDIte]
          by_cases hf : (!afwd && (decide (ptr ≥ cur) || decide (pcell ≥ 0))) = true
          · simp only [pcell] at hf; simp only [hf, ↓reduceDIte]; omega
          · have hf' := hf; simp only [pcell] at hf'; simp only [hf', Bool.false_eq_true, ↓reduceDIte]
            by_cases hm : hops + 1 > mhops
            · simp only [hm, ↓reduceDIte]; omega
            · simp only [hm, ↓reduceDIte]
              simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at ho; omega

private theorem read_name_msg_loop_sound (buf : List Int) (pos limit mlen mhops : Int)
    (aptr afwd mlbl : Bool) :
    ∀ (k : Nat) (cur : Int) (jumped : Bool) (rnext wlen hops p0 p1 ep : Int) (st : List Int),
      0 ≤ pos → pos ≤ limit → limit ≤ mlen → mlen ≤ aU8VecLenTyped buf → mlen ≤ 2147483647 →
      0 ≤ wlen → wlen ≤ 254 → 0 ≤ hops → hops ≤ mhops → 8 ≤ aI32VecLenTyped st →
      (jumped = false → pos ≤ cur ∧ rnext = pos) →
      (jumped = true → pos < rnext ∧ rnext ≤ limit) →
      let s := dns_checked_dns_read_name_msg_loop_typed buf cur limit mlen jumped rnext wlen hops mhops aptr afwd mlbl p0 p1 ep st (k : Int) (by omega)
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 → 1 ≤ aI32VecRefTyped s 0 ∧ aI32VecRefTyped s 0 ≤ 255 ∧
                                 pos < aI32VecRefTyped s 1 ∧ aI32VecRefTyped s 1 ≤ limit) := by
  intro k; induction k with
  | zero =>
    intro cur jumped rnext wlen hops p0 p1 ep st _ _ _ _ _ _ _ _ _ hst _ _
    dsimp only; rw [dns_checked_dns_read_name_msg_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by decide, ↓reduceDIte]
    have hp := st_ret_name_props st 0 (-1) (-6) hst (by omega) (by omega) (by omega)
    exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩
  | succ k ih =>
    intro cur jumped rnext wlen hops p0 p1 ep st hp0 hpl hlm hmn hml32 hw0 hw254 hh0 hhm hst hjf hjt
    dsimp only; rw [dns_checked_dns_read_name_msg_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    generalize hbe : (if _ : jumped = true then mlen else limit) = bound
    by_cases hoob : ((decide (cur < 0) || decide (cur ≥ bound)) || decide (cur ≥ aU8VecLenTyped buf)) = true
    · simp only [hoob, ↓reduceDIte]
      have hp := st_ret_name_props st 0 (-1) (-1) hst (by omega) (by omega) (by omega)
      exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩
    · simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
      have hcb : 0 ≤ cur ∧ cur < bound ∧ cur < aU8VecLenTyped buf := by
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hoob; omega
      have hmk_len : ∀ (s : List Int),
          aI32VecLenTyped (if _ : ((((((!jumped) && mlbl) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped s)) = true)
            then (let cell := aI32VecRefTyped s (8 + cur)
                  if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped s (8 + cur) (-1 - cell) else s)
            else s) = aI32VecLenTyped s := by
        intro s; split
        · dsimp only; split; · exact i32Len_set _ _ _
          · rfl
        · rfl
      by_cases hb0 : aU8VecRefTyped buf cur = 0
      · simp only [hb0, ↓reduceDIte]
        have hnx_b : pos < (if _ : jumped = true then rnext else cur + 1) ∧
                     (if _ : jumped = true then rnext else cur + 1) ≤ limit := by
          cases jumped with
          | false => have hf := hjf rfl; simp only [Bool.false_eq_true, ↓reduceDIte] at hbe ⊢; omega
          | true => have ht := hjt rfl; simp only [↓reduceDIte]; exact ht
        have hp := st_ret_name_props _ (wlen + 1) (if _ : jumped = true then rnext else cur + 1) 0
          (by rw [hmk_len]; exact hst) (by omega) (by omega) (by omega)
        exact ⟨hp.1.trans (hmk_len st), fun _ => ⟨by rw [hp.2.1]; omega, by rw [hp.2.1]; omega, by rw [hp.2.2.1]; omega, by rw [hp.2.2.1]; omega⟩⟩
      · simp only [hb0, ↓reduceDIte]
        by_cases hb64 : aU8VecRefTyped buf cur < 64
        · simp only [hb64, ↓reduceDIte]
          have hgb := u8Ref_bounds buf cur
          by_cases hcn : cur + 1 + aU8VecRefTyped buf cur > bound
          · simp only [hcn, ↓reduceDIte]
            have hp := st_ret_name_props st 0 (-1) (-1) hst (by omega) (by omega) (by omega)
            exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩
          · simp only [hcn, ↓reduceDIte]
            by_cases hnw : wlen + (1 + aU8VecRefTyped buf cur) > 254
            · simp only [hnw, ↓reduceDIte]
              have hp := st_ret_name_props st 0 (-1) (-7) hst (by omega) (by omega) (by omega)
              exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩
            · simp only [hnw, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              have hrec := ih (cur + 1 + aU8VecRefTyped buf cur) jumped rnext (wlen + (1 + aU8VecRefTyped buf cur))
                hops p0 p1 ep _ hp0 hpl hlm hmn hml32 (by omega) (by omega) hh0 hhm
                (by rw [hmk_len]; exact hst) (fun hj => by have hf := hjf hj; omega) hjt
              exact ⟨hrec.1.trans (hmk_len st), hrec.2⟩
        · simp only [hb64, ↓reduceDIte]
          by_cases hb192 : aU8VecRefTyped buf cur ≥ 192
          · simp only [hb192, ↓reduceDIte]
            have hpb := dns_ptr_msg_bounds buf st cur bound mlen (aU8VecRefTyped buf cur) hops mhops p0 p1 ep aptr afwd ⟨hb192, (u8Ref_bounds buf cur).2⟩
            by_cases hptr : dns_checked_dns_ptr_check_msg_typed buf cur bound mlen (aU8VecRefTyped buf cur) hops mhops aptr afwd p0 p1 ep st < 0
            · simp only [hptr, ↓reduceDIte]
              have hp := st_ret_name_props st 0 (-1) _ hst (by omega) (by omega) ⟨hpb.1, by omega⟩
              exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩
            · simp only [hptr, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              have hpc_hh := hpb.2 (by omega)
              have hjt' : true = true → pos < (if _ : jumped = true then rnext else cur + 2) ∧
                  (if _ : jumped = true then rnext else cur + 2) ≤ limit := by
                intro _
                cases jumped with
                | false => have hf := hjf rfl; simp only [Bool.false_eq_true, ↓reduceDIte] at hbe ⊢; omega
                | true => have ht := hjt rfl; simp only [↓reduceDIte]; exact ht
              let st0 := if _ : ((((((!jumped) && mlbl) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped st)) = true)
                then (let cell := aI32VecRefTyped st (8 + cur)
                      if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped st (8 + cur) (-1 - cell) else st)
                else st
              let st1 := if _ : hops < 2 then st0 else dns_checked_st_step_hop_typed st0 hops ep p0 p1 cur
              have hst0_len : aI32VecLenTyped st0 = aI32VecLenTyped st := hmk_len st
              have hst1_len : aI32VecLenTyped st1 = aI32VecLenTyped st := by
                dsimp only [st1]; split; · exact hst0_len
                · rw [st_step_hop_len]; exact hst0_len
              have hrec := ih (dns_checked_dns_ptr_check_msg_typed buf cur bound mlen (aU8VecRefTyped buf cur) hops mhops aptr afwd p0 p1 ep st)
                true (if _ : jumped = true then rnext else cur + 2) wlen (hops + 1)
                (if _ : hops = 0 then cur else p0) (if _ : hops = 1 then cur else p1)
                (if _ : hops < 2 then 0 else if _ : ep = 0 then if _ : 4 < aI32VecLenTyped st1 then aI32VecRefTyped st1 4 else 0 else ep)
                st1 hp0 hpl hlm hmn hml32 hw0 hw254 (by omega) hpc_hh.1 (by rw [hst1_len]; exact hst) (fun h => by cases h) hjt'
              exact ⟨hrec.1.trans hst1_len, hrec.2⟩
          · simp only [hb192, ↓reduceDIte]
            have hp := st_ret_name_props st 0 (-1) (-2) hst (by omega) (by omega) (by omega)
            exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩

private theorem read_name_msg_sound (buf : List Int) (pos limit mlen mhops : Int)
    (aptr afwd mlbl : Bool) (st : List Int) (hst : 8 ≤ aI32VecLenTyped st) (hml32 : mlen ≤ 2147483647) :
    let s := dns_checked_dns_read_name_msg_typed buf pos limit mlen mhops aptr afwd mlbl st
    aI32VecLenTyped s = aI32VecLenTyped st ∧
    (aI32VecRefTyped s 3 = 0 →
      0 ≤ pos ∧ pos < aI32VecRefTyped s 1 ∧ aI32VecRefTyped s 1 ≤ limit ∧ limit ≤ mlen ∧
      mlen ≤ aU8VecLenTyped buf ∧ 1 ≤ aI32VecRefTyped s 0 ∧ aI32VecRefTyped s 0 ≤ 255) := by
  dsimp only; unfold dns_checked_dns_read_name_msg_typed
  by_cases hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
                   decide (limit < 0)) || decide (pos > limit)) || decide (limit > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = true
  · simp only [hc, ↓reduceDIte]
    have hp := st_ret_name_props st 0 (-1) (-1) hst (by omega) (by omega) (by omega)
    exact ⟨hp.1, fun h => by rw [hp.2.2.2] at h; omega⟩
  · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hc
    have hinv := read_name_msg_loop_sound buf pos limit mlen mhops aptr afwd mlbl
      (129 + mhops).toNat pos false pos 0 0 (-1) (-1) 0 st
      (by omega) (by omega) (by omega) (by omega) hml32 (by omega) (by omega) (by omega) (by omega) hst
      (fun _ => ⟨by omega, rfl⟩) (fun h => by cases h)
    simp only [show ((129 + mhops).toNat : Int) = 129 + mhops by omega] at hinv
    exact ⟨hinv.1, fun he => by have h := hinv.2 he; omega⟩

private theorem scan_rdata_msg_sound (buf : List Int) (rt rstart rend mlen mhops : Int) (afwd : Bool)
    (st : List Int) (hst : 8 ≤ aI32VecLenTyped st) (hml32 : mlen ≤ 2147483647) :
    let s := dns_checked_scan_rdata_msg_typed buf rt rstart rend mlen mhops afwd st
    aI32VecLenTyped s = aI32VecLenTyped st ∧
    (aI32VecRefTyped s 3 = 0 → 0 ≤ aI32VecRefTyped s 7 ∧ aI32VecRefTyped s 7 ≤ 510) := by
  have hret0 : ∀ (s0 : List Int) (e : Int), 8 ≤ aI32VecLenTyped s0 → -2147483648 ≤ e → e ≤ 2147483647 →
      let s := dns_checked_st_ret_rdata_typed s0 0 e
      aI32VecLenTyped s = aI32VecLenTyped s0 ∧
      (aI32VecRefTyped s 3 = 0 → 0 ≤ aI32VecRefTyped s 7 ∧ aI32VecRefTyped s 7 ≤ 510) := by
    intro s0 e hl he0 he1
    have hp := st_ret_rdata_props s0 0 e hl (by omega) ⟨he0, he1⟩
    exact ⟨hp.1, fun _ => by rw [hp.2.1]; omega⟩
  have hexact : ∀ (rs : Int) (ap af ml : Bool),
      let s := dns_checked_scan_exact_rdata_name_msg_typed buf rs rend mlen mhops ap af ml st
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 → 0 ≤ aI32VecRefTyped s 7 ∧ aI32VecRefTyped s 7 ≤ 510) := by
    intro rs ap af ml; dsimp only; unfold dns_checked_scan_exact_rdata_name_msg_typed
    have hrn := read_name_msg_sound buf rs rend mlen mhops ap af ml st hst hml32
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf rs rend mlen mhops ap af ml st = s1 at hrn ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hrn.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he, ↓reduceDIte]
      have hrb := i32Ref_bounds s1 3
      have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1 (by omega) hrb
      exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2] at h; rw [h] at he; cases he⟩
    · simp only [he, Bool.false_eq_true, ↓reduceDIte]
      have he0 : aI32VecRefTyped s1 3 = 0 := by
        have h := not_bang_eq_true he; simp only [decide_eq_true_eq] at h; exact h
      have hb := hrn.2 he0
      by_cases hnx : (!decide (aI32VecRefTyped s1 1 = rend)) = true
      · simp only [hnx, ↓reduceDIte]
        have hp := st_ret_rdata_props s1 0 (-15) hl1 (by omega) (by omega)
        exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2] at h; omega⟩
      · simp only [hnx, Bool.false_eq_true, ↓reduceDIte]
        have hp := st_ret_rdata_props s1 (aI32VecRefTyped s1 0) 0 hl1 (by omega) (by omega)
        exact ⟨hp.1.trans hrn.1, fun _ => by rw [hp.2.1]; omega⟩
  have htwo : ∀ (rs : Int) (ap af ml : Bool) (tb : Int),
      let s := dns_checked_scan_two_rdata_names_msg_typed buf rs rend mlen mhops ap af ml tb st
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 → 0 ≤ aI32VecRefTyped s 7 ∧ aI32VecRefTyped s 7 ≤ 510) := by
    intro rs ap af ml tb; dsimp only; unfold dns_checked_scan_two_rdata_names_msg_typed
    have hr1 := read_name_msg_sound buf rs rend mlen mhops ap af ml st hst hml32
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf rs rend mlen mhops ap af ml st = s1 at hr1 ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hr1.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he1 : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he1, ↓reduceDIte]
      have hrb := i32Ref_bounds s1 3
      have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1 (by omega) hrb
      exact ⟨hp.1.trans hr1.1, fun h => by rw [hp.2.2] at h; rw [h] at he1; cases he1⟩
    · simp only [he1, Bool.false_eq_true, ↓reduceDIte]
      have he10 : aI32VecRefTyped s1 3 = 0 := by have h := not_bang_eq_true he1; simp only [decide_eq_true_eq] at h; exact h
      have hb1 := hr1.2 he10
      have hr2 := read_name_msg_sound buf (aI32VecRefTyped s1 1) rend mlen mhops ap af ml s1 hl1 hml32
      generalize hs2 : dns_checked_dns_read_name_msg_typed buf (aI32VecRefTyped s1 1) rend mlen mhops ap af ml s1 = s2 at hr2 ⊢
      have hl2 : 8 ≤ aI32VecLenTyped s2 := by rw [hr2.1]; exact hl1
      simp only [show 7 < aI32VecLenTyped s2 by omega, ↓reduceDIte]
      by_cases he2 : (!decide (aI32VecRefTyped s2 3 = 0)) = true
      · simp only [he2, ↓reduceDIte]
        have hrb := i32Ref_bounds s2 3
        have hp := st_ret_rdata_props s2 0 (aI32VecRefTyped s2 3) hl2 (by omega) hrb
        exact ⟨(hp.1.trans hr2.1).trans hr1.1, fun h => by rw [hp.2.2] at h; rw [h] at he2; cases he2⟩
      · simp only [he2, Bool.false_eq_true, ↓reduceDIte]
        have he20 : aI32VecRefTyped s2 3 = 0 := by have h := not_bang_eq_true he2; simp only [decide_eq_true_eq] at h; exact h
        have hb2 := hr2.2 he20
        by_cases htb : (!decide (rend - aI32VecRefTyped s2 1 = tb)) = true
        · simp only [htb, ↓reduceDIte]
          have hp := st_ret_rdata_props s2 0 (-15) hl2 (by omega) (by omega)
          exact ⟨(hp.1.trans hr2.1).trans hr1.1, fun h => by rw [hp.2.2] at h; omega⟩
        · simp only [htb, Bool.false_eq_true, ↓reduceDIte]
          have hp := st_ret_rdata_props s2 (aI32VecRefTyped s1 0 + aI32VecRefTyped s2 0) 0 hl2 (by omega) (by omega)
          exact ⟨(hp.1.trans hr2.1).trans hr1.1, fun _ => by rw [hp.2.1]; omega⟩
  have hpref : ∀ (rs : Int) (ml : Bool),
      let s := dns_checked_scan_prefix_rdata_name_msg_typed buf rs rend mlen mhops ml st
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 → 0 ≤ aI32VecRefTyped s 7 ∧ aI32VecRefTyped s 7 ≤ 510) := by
    intro rs ml; dsimp only; unfold dns_checked_scan_prefix_rdata_name_msg_typed
    have hr1 := read_name_msg_sound buf rs rend mlen mhops false false ml st hst hml32
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf rs rend mlen mhops false false ml st = s1 at hr1 ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hr1.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he1 : aI32VecRefTyped s1 3 = 0
    · simp only [he1, ↓reduceDIte]
      have hb1 := hr1.2 he1
      have hp := st_ret_rdata_props s1 (aI32VecRefTyped s1 0) 0 hl1 (by omega) (by omega)
      exact ⟨hp.1.trans hr1.1, fun _ => by rw [hp.2.1]; omega⟩
    · simp only [he1, ↓reduceDIte]
      have hrb := i32Ref_bounds s1 3
      have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1 (by omega) hrb
      exact ⟨hp.1.trans hr1.1, fun h => by rw [hp.2.2] at h; exact False.elim (he1 h)⟩
  dsimp only; unfold dns_checked_scan_rdata_msg_typed
  by_cases hc : ((((decide (rstart < 0) || decide (rend < 0)) || decide (rstart > rend)) ||
                  decide (rend > mlen)) || decide (mlen > aU8VecLenTyped buf)) = true
  · simp only [hc, ↓reduceDIte]; exact hret0 st (-8) hst (by omega) (by omega)
  · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases h1 : rt = 1
    · simp only [h1, ↓reduceDIte]; exact hret0 st _ hst (by split <;> omega) (by split <;> omega)
    · simp only [h1, ↓reduceDIte]
      by_cases h28 : rt = 28
      · simp only [h28, ↓reduceDIte]; exact hret0 st _ hst (by split <;> omega) (by split <;> omega)
      · simp only [h28, ↓reduceDIte]
        by_cases h16 : rt = 16
        · simp only [h16, ↓reduceDIte]; exact hret0 st _ hst (by split <;> omega) (by split <;> omega)
        · simp only [h16, ↓reduceDIte]
          by_cases hsc : dns_checked_rtype_single_comp_name_p_typed rt = true
          · simp only [hsc, ↓reduceDIte]; exact hexact rstart true afwd true
          · simp only [hsc, Bool.false_eq_true, ↓reduceDIte]
            by_cases hpc : dns_checked_rtype_pref_comp_name_p_typed rt = true
            · simp only [hpc, ↓reduceDIte]
              by_cases hl3 : rend - rstart < 3
              · simp only [hl3, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
              · simp only [hl3, ↓reduceDIte]; exact hexact (rstart + 2) true afwd true
            · simp only [hpc, Bool.false_eq_true, ↓reduceDIte]
              by_cases h33 : rt = 33
              · simp only [h33, ↓reduceDIte]
                by_cases hl7 : rend - rstart < 7
                · simp only [hl7, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                next => simp only [hl7, dite_false]; exact hexact (rstart + 6) _ false _
              · simp only [h33, ↓reduceDIte]
                by_cases h39 : rt = 39
                · simp only [h39, ↓reduceDIte]; exact hexact rstart false false true
                · simp only [h39, ↓reduceDIte]
                  by_cases h36 : rt = 36
                  · simp only [h36, ↓reduceDIte]
                    by_cases hl3 : rend - rstart < 3
                    · simp only [hl3, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                    · simp only [hl3, ↓reduceDIte]; exact hexact (rstart + 2) false false true
                  · simp only [h36, ↓reduceDIte]
                    by_cases h6 : rt = 6
                    · simp only [h6, ↓reduceDIte]; exact htwo rstart true afwd true 20
                    · simp only [h6, ↓reduceDIte]
                      by_cases h14 : rt = 14
                      · simp only [h14, ↓reduceDIte]; exact htwo rstart true afwd true 0
                      · simp only [h14, ↓reduceDIte]
                        by_cases h17 : rt = 17
                        · simp only [h17, ↓reduceDIte]; exact htwo rstart false false true 0
                        · simp only [h17, ↓reduceDIte]
                          by_cases h26 : rt = 26
                          · simp only [h26, ↓reduceDIte]
                            by_cases hl4 : rend - rstart < 4
                            · simp only [hl4, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                            · simp only [hl4, ↓reduceDIte]; exact htwo (rstart + 2) false false true 0
                          · simp only [h26, ↓reduceDIte]
                            by_cases h35 : rt = 35
                            · simp only [h35, ↓reduceDIte]
                              by_cases hl8 : rend - rstart < 8
                              · simp only [hl8, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                              · simp only [hl8, ↓reduceDIte]
                                by_cases hnp : (decide (dns_checked_skip_char_strings_typed buf (rstart + 4) rend 3 (by decide) < 0) ||
                                                decide (dns_checked_skip_char_strings_typed buf (rstart + 4) rend 3 (by decide) ≥ rend)) = true
                                · simp only [hnp, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                                · simp only [hnp, Bool.false_eq_true, ↓reduceDIte]; exact hexact _ false false true
                            · simp only [h35, ↓reduceDIte]
                              by_cases h43 : rt = 43
                              · simp only [h43, ↓reduceDIte]; exact hret0 st _ hst (by split <;> omega) (by split <;> omega)
                              · simp only [h43, ↓reduceDIte]
                                by_cases h48 : rt = 48
                                · simp only [h48, ↓reduceDIte]; exact hret0 st _ hst (by split <;> omega) (by split <;> omega)
                                · simp only [h48, ↓reduceDIte]
                                  by_cases h46 : rt = 46
                                  · simp only [h46, ↓reduceDIte]
                                    by_cases hl19 : rend - rstart < 19
                                    · simp only [hl19, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                                    · simp only [hl19, ↓reduceDIte]; exact hpref (rstart + 18) true
                                  · simp only [h46, ↓reduceDIte]
                                    by_cases h47 : rt = 47
                                    · simp only [h47, ↓reduceDIte]
                                      by_cases hl1 : rend - rstart < 1
                                      · simp only [hl1, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                                      · simp only [hl1, ↓reduceDIte]
                                        have hnsec_step : ∀ (s1 : List Int),
                                            aI32VecLenTyped s1 = aI32VecLenTyped st →
                                            (aI32VecRefTyped s1 3 = 0 → 1 ≤ aI32VecRefTyped s1 0 ∧ aI32VecRefTyped s1 0 ≤ 255) →
                                            let wl := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 0 else 0
                                            let nx := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 1 else -1
                                            let e := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 3 else -1
                                            let res := if _ : (!decide (e = 0)) = true then dns_checked_st_ret_rdata_typed s1 0 e
                                              else if hnx : (decide (nx < rstart) || decide (nx > rend)) = true then dns_checked_st_ret_rdata_typed s1 0 (-15)
                                              else let be := dns_checked_dns_scan_nsec_bitmaps_loop_typed buf nx rend (-1) 0 (rend - nx)
                                                     (by simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hnx; omega)
                                                   if _ : be = 0 then dns_checked_st_ret_rdata_typed s1 wl 0 else dns_checked_st_ret_rdata_typed s1 0 be
                                            aI32VecLenTyped res = aI32VecLenTyped st ∧
                                            (aI32VecRefTyped res 3 = 0 → 0 ≤ aI32VecRefTyped res 7 ∧ aI32VecRefTyped res 7 ≤ 510) := by
                                          intro s1 hsl hwb
                                          have hl1' : 8 ≤ aI32VecLenTyped s1 := by rw [hsl]; exact hst
                                          dsimp only
                                          simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
                                          by_cases he : (!decide (aI32VecRefTyped s1 3 = 0)) = true
                                          · simp only [he, ↓reduceDIte]
                                            have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1' (by omega) (i32Ref_bounds s1 3)
                                            exact ⟨hp.1.trans hsl, fun h => by rw [hp.2.2] at h; rw [h] at he; cases he⟩
                                          · simp only [he, Bool.false_eq_true, ↓reduceDIte]
                                            have he0 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he; simpa using this
                                            by_cases hnx : (decide (aI32VecRefTyped s1 1 < rstart) || decide (aI32VecRefTyped s1 1 > rend)) = true
                                            · simp only [hnx, ↓reduceDIte]
                                              have hp := st_ret_rdata_props s1 0 (-15) hl1' (by omega) (by omega)
                                              exact ⟨hp.1.trans hsl, fun h => by rw [hp.2.2] at h; omega⟩
                                            · simp only [hnx, Bool.false_eq_true, ↓reduceDIte]
                                              split
                                              · have hwl := hwb he0
                                                have hp := st_ret_rdata_props s1 (aI32VecRefTyped s1 0) 0 hl1' (by omega) (by omega)
                                                exact ⟨hp.1.trans hsl, fun _ => by rw [hp.2.1]; omega⟩
                                              · rename_i hne0
                                                have hbe_b : ∀ (k : Nat) (cur pw cnt : Int),
                                                    -15 ≤ dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur rend pw cnt (k : Int) (by omega) ∧
                                                    dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur rend pw cnt (k : Int) (by omega) ≤ 0 := by
                                                  intro k; induction k with
                                                  | zero =>
                                                    intro cur pw cnt; rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]
                                                    split; · split <;> omega
                                                    · simp
                                                  | succ k ih =>
                                                    intro cur pw cnt; rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]
                                                    split; · split <;> omega
                                                    · simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
                                                      split; · omega
                                                      · split; · omega
                                                        · split; · omega
                                                          · split; · omega
                                                            · split; · omega
                                                              · simp only [show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]; exact ih _ _ _
                                                have hnx' : aI32VecRefTyped s1 1 ≤ rend := by
                                                  simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hnx; omega
                                                have hb := hbe_b (rend - aI32VecRefTyped s1 1).toNat (aI32VecRefTyped s1 1) (-1) 0
                                                simp only [show ((rend - aI32VecRefTyped s1 1).toNat : Int) = rend - aI32VecRefTyped s1 1 by omega] at hb
                                                have hp := st_ret_rdata_props s1 0
                                                  (dns_checked_dns_scan_nsec_bitmaps_loop_typed buf (aI32VecRefTyped s1 1) rend (-1) 0 (rend - aI32VecRefTyped s1 1) (by omega))
                                                  hl1' (by omega) ⟨by omega, by omega⟩
                                                exact ⟨hp.1.trans hsl, fun h => by rw [hp.2.2] at h; exact False.elim (hne0 h)⟩
                                        have hrn := read_name_msg_sound buf rstart rend mlen mhops false false true st hst hml32
                                        exact hnsec_step _ hrn.1 (fun h => let x := hrn.2 h; ⟨x.2.2.2.2.2.1, x.2.2.2.2.2.2⟩)
                                    · simp only [h47, ↓reduceDIte]
                                      by_cases h6465 : (decide (rt = 64) || decide (rt = 65)) = true
                                      · simp only [h6465, ↓reduceDIte]
                                        by_cases hl3 : rend - rstart < 3
                                        · simp only [hl3, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                                        · simp only [hl3, ↓reduceDIte]; exact hpref (rstart + 2) _
                                      · simp only [h6465, Bool.false_eq_true, ↓reduceDIte]
                                        by_cases h257 : rt = 257
                                        · simp only [h257, ↓reduceDIte]
                                          by_cases hl3 : rend - rstart < 3
                                          · simp only [hl3, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                                          · simp only [hl3, ↓reduceDIte]
                                            by_cases hcaa : (if _ : dns_checked_get_u8_typed buf (rstart + 1) < 1 then true
                                                             else if _ : 2 + dns_checked_get_u8_typed buf (rstart + 1) > rend - rstart then true
                                                             else !dns_checked_caa_tag_ok_loop_typed buf (rstart + 2) (rstart + 2 + dns_checked_get_u8_typed buf (rstart + 1)) (dns_checked_get_u8_typed buf (rstart + 1)) (by have := dns_get_bounds buf (rstart + 1); omega)) = true
                                            · simp only [hcaa, ↓reduceDIte]; exact hret0 st (-15) hst (by omega) (by omega)
                                            · simp only [hcaa, Bool.false_eq_true, ↓reduceDIte]; exact hret0 st 0 hst (by omega) (by omega)
                                        · simp only [h257, ↓reduceDIte]; exact hret0 st 0 hst (by omega) (by omega)

private theorem scan_questions_loop_sound (k : Nat) :
    ∀ (buf : List Int) (pos endv used maxnb mhops : Int) (afwd : Bool) (st : List Int),
      0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf → endv ≤ 2147483647 →
      0 ≤ used → used ≤ maxnb → maxnb ≤ 2147483647 → 8 ≤ aI32VecLenTyped st →
      let s := dns_checked_scan_questions_loop_typed buf pos endv (k : Int) used maxnb mhops afwd st (by omega)
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 →
        pos ≤ aI32VecRefTyped s 1 ∧ aI32VecRefTyped s 1 ≤ endv ∧
        used ≤ aI32VecRefTyped s 5 ∧ aI32VecRefTyped s 5 ≤ maxnb ∧ aI32VecRefTyped s 6 = 0) := by
  induction k with
  | zero =>
    intro buf pos endv used maxnb mhops afwd st hp0 hpe _ he32 hu0 hum hm32 hst
    dsimp only; rw [dns_checked_scan_questions_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by decide, ↓reduceDIte]
    have hp := st_ret_sec_props st pos 0 used 0 hst (by omega) (by omega) (by omega) (by omega)
    exact ⟨hp.1, fun _ => by rw [hp.2.1, hp.2.2.2.1, hp.2.2.2.2]; omega⟩
  | succ k ih =>
    intro buf pos endv used maxnb mhops afwd st hp0 hpe hen he32 hu0 hum hm32 hst
    dsimp only; rw [dns_checked_scan_questions_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    have hrn := read_name_msg_sound buf pos endv endv mhops true afwd true st hst he32
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf pos endv endv mhops true afwd true st = s1 at hrn ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hrn.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he, ↓reduceDIte]
      have hrb := i32Ref_bounds s1 3
      have hp := st_ret_sec_props s1 (-1) (aI32VecRefTyped s1 3) used 0 hl1 (by omega) hrb (by omega) (by omega)
      exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; rw [h] at he; cases he⟩
    · simp only [he, Bool.false_eq_true, ↓reduceDIte]
      have he0 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he; simpa using this
      have hb := hrn.2 he0
      by_cases h4 : ((decide (aI32VecRefTyped s1 1 < 0) || decide (aI32VecRefTyped s1 1 > endv)) ||
                     decide (4 > endv - aI32VecRefTyped s1 1)) = true
      · simp only [h4, ↓reduceDIte]
        have hp := st_ret_sec_props s1 (-1) (-1) used 0 hl1 (by omega) (by omega) (by omega) (by omega)
        exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; omega⟩
      · simp only [h4, Bool.false_eq_true, ↓reduceDIte]
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at h4
        by_cases hnb : used + aI32VecRefTyped s1 0 > maxnb
        · simp only [hnb, ↓reduceDIte]
          have hp := st_ret_sec_props s1 (-1) (-13) used 0 hl1 (by omega) (by omega) (by omega) (by omega)
          exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; omega⟩
        · simp only [hnb, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
          have hrec := ih buf (aI32VecRefTyped s1 1 + 4) endv (used + aI32VecRefTyped s1 0) maxnb mhops afwd s1
            (by omega) (by omega) hen he32 (by omega) (by omega) hm32 hl1
          exact ⟨hrec.1.trans hrn.1, fun h => by have r := hrec.2 h; omega⟩

private theorem scan_rrs_loop_sound (k : Nat) :
    ∀ (buf : List Int) (pos endv used maxnb mhops : Int) (afwd aopt : Bool) (ocnt : Int) (st : List Int),
      0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf → endv ≤ 2147483647 →
      0 ≤ used → used ≤ maxnb → maxnb ≤ 2147483647 →
      0 ≤ ocnt → ocnt ≤ (if aopt = true then 1 else 0) → 8 ≤ aI32VecLenTyped st →
      let s := dns_checked_scan_rrs_loop_typed buf pos endv (k : Int) used maxnb mhops afwd aopt ocnt st (by omega)
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 →
        pos ≤ aI32VecRefTyped s 1 ∧ aI32VecRefTyped s 1 ≤ endv ∧
        used ≤ aI32VecRefTyped s 5 ∧ aI32VecRefTyped s 5 ≤ maxnb ∧
        0 ≤ aI32VecRefTyped s 6 ∧ aI32VecRefTyped s 6 ≤ (if aopt = true then 1 else 0)) := by
  have hone : ∀ (buf : List Int) (pos endv used maxnb mhops : Int) (afwd aopt : Bool) (ocnt : Int) (st : List Int),
      0 ≤ pos → pos ≤ endv → endv ≤ aU8VecLenTyped buf → endv ≤ 2147483647 →
      0 ≤ used → used ≤ maxnb → maxnb ≤ 2147483647 →
      0 ≤ ocnt → ocnt ≤ (if aopt = true then 1 else 0) → 8 ≤ aI32VecLenTyped st →
      let s := dns_checked_scan_one_rr_typed buf pos endv used maxnb mhops afwd aopt ocnt st
      aI32VecLenTyped s = aI32VecLenTyped st ∧
      (aI32VecRefTyped s 3 = 0 →
        pos ≤ aI32VecRefTyped s 1 ∧ aI32VecRefTyped s 1 ≤ endv ∧
        used ≤ aI32VecRefTyped s 5 ∧ aI32VecRefTyped s 5 ≤ maxnb ∧
        0 ≤ aI32VecRefTyped s 6 ∧ aI32VecRefTyped s 6 ≤ (if aopt = true then 1 else 0)) := by
    intro buf pos endv used maxnb mhops afwd aopt ocnt st hp0 hpe hen he32 hu0 hum hm32 ho0 ho1 hst
    have ho_ub : ocnt ≤ 1 := by cases aopt <;> simp at ho1 <;> omega
    dsimp only; unfold dns_checked_scan_one_rr_typed
    have hrn := read_name_msg_sound buf pos endv endv mhops true afwd true st hst he32
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf pos endv endv mhops true afwd true st = s1 at hrn ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hrn.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he, ↓reduceDIte]
      have hrb := i32Ref_bounds s1 3
      have hp := st_ret_sec_props s1 (-1) (aI32VecRefTyped s1 3) used ocnt hl1 (by omega) hrb (by omega) (by omega)
      exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; rw [h] at he; cases he⟩
    · simp only [he, Bool.false_eq_true, ↓reduceDIte]
      have he0 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he; simpa using this
      have hb := hrn.2 he0
      by_cases h10 : ((((decide (endv < 0) || decide (endv > aU8VecLenTyped buf)) || decide (aI32VecRefTyped s1 1 < 0)) ||
                       decide (aI32VecRefTyped s1 1 > endv)) || decide (10 > endv - aI32VecRefTyped s1 1)) = true
      · simp only [h10, ↓reduceDIte]
        have hp := st_ret_sec_props s1 (-1) (-1) used ocnt hl1 (by omega) (by omega) (by omega) (by omega)
        exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; omega⟩
      · simp only [h10, Bool.false_eq_true, ↓reduceDIte]
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at h10
        have hrdl_b := dns_get_u16be_bounds buf (aI32VecRefTyped s1 1 + 8)
        generalize hrt : dns_checked_get_u16be_typed buf (aI32VecRefTyped s1 1) = rt
        generalize hrdl : dns_checked_get_u16be_typed buf (aI32VecRefTyped s1 1 + 8) = rdl at hrdl_b ⊢
        by_cases hov : rdl > endv - (aI32VecRefTyped s1 1 + 10)
        · simp only [hov, ↓reduceDIte]
          have hp := st_ret_sec_props s1 (-1) (-8) used ocnt hl1 (by omega) (by omega) (by omega) (by omega)
          exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; omega⟩
        · simp only [hov, ↓reduceDIte]
          by_cases hnb : used + aI32VecRefTyped s1 0 > maxnb
          · simp only [hnb, ↓reduceDIte]
            have hp := st_ret_sec_props s1 (-1) (-13) used ocnt hl1 (by omega) (by omega) (by omega) (by omega)
            exact ⟨hp.1.trans hrn.1, fun h => by rw [hp.2.2.1] at h; omega⟩
          · simp only [hnb, ↓reduceDIte]
            have hbody :
                let s2 := dns_checked_scan_one_rr_body_typed buf pos (aI32VecRefTyped s1 1) (aI32VecRefTyped s1 0) rt (aI32VecRefTyped s1 1 + 10) rdl endv mhops afwd aopt ocnt s1
                aI32VecLenTyped s2 = aI32VecLenTyped s1 ∧
                (aI32VecRefTyped s2 3 = 0 →
                  0 ≤ aI32VecRefTyped s2 7 ∧ aI32VecRefTyped s2 7 ≤ 510 ∧
                  (rt = 41 → aopt = true ∧ ocnt = 0)) := by
              dsimp only; unfold dns_checked_scan_one_rr_body_typed
              by_cases h1 : rt = 1
              · simp only [h1, ↓reduceDIte]
                have hp := st_ret_rdata_props s1 0 (if _ : rdl = 4 then 0 else -15) hl1 (by omega) (by split <;> omega)
                exact ⟨hp.1, fun _ => ⟨by rw [hp.2.1]; omega, by rw [hp.2.1]; omega, fun h41 => by omega⟩⟩
              · simp only [h1, ↓reduceDIte]
                by_cases h28 : rt = 28
                · simp only [h28, ↓reduceDIte]
                  have hp := st_ret_rdata_props s1 0 (if _ : rdl = 16 then 0 else -15) hl1 (by omega) (by split <;> omega)
                  exact ⟨hp.1, fun _ => ⟨by rw [hp.2.1]; omega, by rw [hp.2.1]; omega, fun h41 => by omega⟩⟩
                · simp only [h28, ↓reduceDIte]
                  by_cases h41 : rt = 41
                  · simp only [h41, ↓reduceDIte]
                    by_cases ha : (!aopt) = true
                    · simp only [ha, ↓reduceDIte]
                      have hp := st_ret_rdata_props s1 0 (-10) hl1 (by omega) (by omega)
                      exact ⟨hp.1, fun h => by rw [hp.2.2] at h; omega⟩
                    · simp only [ha, Bool.false_eq_true, ↓reduceDIte]
                      by_cases hoc : ocnt > 0
                      · simp only [hoc, ↓reduceDIte]
                        have hp := st_ret_rdata_props s1 0 (-11) hl1 (by omega) (by omega)
                        exact ⟨hp.1, fun h => by rw [hp.2.2] at h; omega⟩
                      · simp only [hoc, ↓reduceDIte]
                        by_cases hown : (!(if _ : aI32VecRefTyped s1 0 = 1 then if _ : dns_checked_get_u8_typed buf pos = 0 then decide (aI32VecRefTyped s1 1 = pos + 1) else false else false)) = true
                        · simp only [hown, ↓reduceDIte]
                          have hp := st_ret_rdata_props s1 0 (-12) hl1 (by omega) (by omega)
                          exact ⟨hp.1, fun h => by rw [hp.2.2] at h; omega⟩
                        · simp only [hown, Bool.false_eq_true, ↓reduceDIte]
                          by_cases hrb : (decide (rdl < 0) || decide (rdl > 65535)) = true
                          · simp only [hrb, ↓reduceDIte]
                            have hp := st_ret_rdata_props s1 0 (-8) hl1 (by omega) (by omega)
                            exact ⟨hp.1, fun h => by rw [hp.2.2] at h; omega⟩
                          · simp only [hrb, Bool.false_eq_true, ↓reduceDIte]
                            by_cases htlv : dns_checked_dns_opt_tlvs_loop_typed buf (aI32VecRefTyped s1 1 + 10) (aI32VecRefTyped s1 1 + 10 + rdl) 0 rdl (by omega) < 0
                            · simp only [htlv, ↓reduceDIte]
                              have hp := st_ret_rdata_props s1 0 (-9) hl1 (by omega) (by omega)
                              exact ⟨hp.1, fun h => by rw [hp.2.2] at h; omega⟩
                            · simp only [htlv, ↓reduceDIte]
                              have hp := st_ret_rdata_props s1 0 0 hl1 (by omega) (by omega)
                              exact ⟨hp.1, fun _ => ⟨by rw [hp.2.1]; omega, by rw [hp.2.1]; omega, fun _ => ⟨not_bang_eq_true ha, by omega⟩⟩⟩
                  · simp only [h41, ↓reduceDIte]
                    have hr := scan_rdata_msg_sound buf rt (aI32VecRefTyped s1 1 + 10) (aI32VecRefTyped s1 1 + 10 + rdl) endv mhops afwd s1 hl1 he32
                    exact ⟨hr.1, fun h => let r := hr.2 h; ⟨r.1, r.2, fun h41' => False.elim h41'⟩⟩
            generalize hs2 : dns_checked_scan_one_rr_body_typed buf pos (aI32VecRefTyped s1 1) (aI32VecRefTyped s1 0) rt
              (aI32VecRefTyped s1 1 + 10) rdl endv mhops afwd aopt ocnt s1 = s2 at hbody ⊢
            have hl2 : 8 ≤ aI32VecLenTyped s2 := by rw [hbody.1]; exact hl1
            simp only [show 7 < aI32VecLenTyped s2 by omega, ↓reduceDIte]
            by_cases hre : (!decide (aI32VecRefTyped s2 3 = 0)) = true
            · simp only [hre, ↓reduceDIte]
              have hrb := i32Ref_bounds s2 3
              have hp := st_ret_sec_props s2 (-1) (aI32VecRefTyped s2 3) used ocnt hl2 (by omega) hrb (by omega) (by omega)
              exact ⟨(hp.1.trans hbody.1).trans hrn.1, fun h => by rw [hp.2.2.1] at h; rw [h] at hre; cases hre⟩
            · simp only [hre, Bool.false_eq_true, ↓reduceDIte]
              have hre0 : aI32VecRefTyped s2 3 = 0 := by have := not_bang_eq_true hre; simpa using this
              have hb2 := hbody.2 hre0
              by_cases hnb2 : used + aI32VecRefTyped s1 0 + aI32VecRefTyped s2 7 > maxnb
              · simp only [hnb2, ↓reduceDIte]
                have hp := st_ret_sec_props s2 (-1) (-13) used ocnt hl2 (by omega) (by omega) (by omega) (by omega)
                exact ⟨(hp.1.trans hbody.1).trans hrn.1, fun h => by rw [hp.2.2.1] at h; omega⟩
              · simp only [hnb2, ↓reduceDIte]
                have hnoc_b : 0 ≤ (if _ : rt = 41 then ocnt + 1 else ocnt) ∧
                    (if _ : rt = 41 then ocnt + 1 else ocnt) ≤ (if aopt = true then 1 else 0) := by
                  by_cases h41 : rt = 41
                  · simp only [h41, ↓reduceDIte]; have ⟨ha, h0⟩ := hb2.2.2 h41; rw [ha]; simp; omega
                  · simp only [h41, ↓reduceDIte]; exact ⟨ho0, ho1⟩
                have hnoc_u : (if _ : rt = 41 then ocnt + 1 else ocnt) ≤ 1 := by
                  have hle := hnoc_b.2
                  cases aopt
                  · simp only [Bool.false_eq_true, ↓reduceIte] at hle; omega
                  · simp only [↓reduceIte] at hle; exact hle
                have hnoc_lb : -2147483648 ≤ (if _ : rt = 41 then ocnt + 1 else ocnt) := by
                  have hge := hnoc_b.1; omega
                have hnoc_ub : (if _ : rt = 41 then ocnt + 1 else ocnt) ≤ 2147483647 := by omega
                have hp := st_ret_sec_props s2 (aI32VecRefTyped s1 1 + 10 + rdl) 0
                  (used + aI32VecRefTyped s1 0 + aI32VecRefTyped s2 7) (if _ : rt = 41 then ocnt + 1 else ocnt)
                  hl2 (by omega) (by omega) (by omega) ⟨hnoc_lb, hnoc_ub⟩
                exact ⟨(hp.1.trans hbody.1).trans hrn.1, fun _ => ⟨by rw [hp.2.1]; omega, by rw [hp.2.1]; omega, by rw [hp.2.2.2.1]; omega, by rw [hp.2.2.2.1]; omega, by rw [hp.2.2.2.2]; exact hnoc_b.1, by rw [hp.2.2.2.2]; exact hnoc_b.2⟩⟩
  induction k with
  | zero =>
    intro buf pos endv used maxnb mhops afwd aopt ocnt st hp0 hpe _ he32 hu0 hum hm32 ho0 ho1 hst
    have ho_ub : ocnt ≤ 1 := by cases aopt <;> simp at ho1 <;> omega
    dsimp only; rw [dns_checked_scan_rrs_loop_typed]
    simp only [show ((0 : Nat) : Int) ≤ 0 by decide, ↓reduceDIte]
    have hp := st_ret_sec_props st pos 0 used ocnt hst (by omega) (by omega) (by omega) (by omega)
    exact ⟨hp.1, fun _ => by rw [hp.2.1, hp.2.2.2.1, hp.2.2.2.2]; omega⟩
  | succ k ih =>
    intro buf pos endv used maxnb mhops afwd aopt ocnt st hp0 hpe hen he32 hu0 hum hm32 ho0 ho1 hst
    dsimp only; rw [dns_checked_scan_rrs_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    have h1 := hone buf pos endv used maxnb mhops afwd aopt ocnt st hp0 hpe hen he32 hu0 hum hm32 ho0 ho1 hst
    generalize hs1 : dns_checked_scan_one_rr_typed buf pos endv used maxnb mhops afwd aopt ocnt st = s1 at h1 ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [h1.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he, ↓reduceDIte]
      exact ⟨h1.1, fun h => by rw [h] at he; cases he⟩
    · simp only [he, Bool.false_eq_true, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
      have he0 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he; simpa using this
      have hb1 := h1.2 he0
      have hrec := ih buf (aI32VecRefTyped s1 1) endv (aI32VecRefTyped s1 5) maxnb mhops afwd aopt
        (aI32VecRefTyped s1 6) s1 (by omega) hb1.2.1 hen he32 (by omega) hb1.2.2.2.1 hm32 hb1.2.2.2.2.1 hb1.2.2.2.2.2 hl1
      exact ⟨hrec.1.trans h1.1, fun h => by have r := hrec.2 h; omega⟩

theorem dns_rdata_rules_sound :
    dns_checked_validate_exact_rdata_name_typed [0, 99] 0 2 2 16 true false = -15 ∧
    dns_checked_validate_exact_rdata_name_typed [0] 0 1 1 16 true false = 1 ∧
    dns_checked_dns_validate_rdata_typed [0, 10, 0] 15 0 3 3 16 false = 1 ∧
    dns_checked_dns_validate_rdata_typed [0, 10, 0, 99] 15 0 4 4 16 false = -15 ∧
    dns_checked_dns_validate_rdata_typed [0, 0, 64] 15 0 3 3 16 false = -2 ∧
    dns_checked_dns_validate_txt_rdata_typed [3, 97, 98, 99, 1, 100] 0 6 = true ∧
    dns_checked_dns_validate_txt_rdata_typed [3, 97, 98] 0 3 = false ∧
    dns_checked_dns_validate_txt_rdata_typed [0, 2, 97] 0 3 = false ∧
    dns_checked_dns_validate_rdata_typed [0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20] 6 0 22 22 16 false = 2 ∧
    dns_checked_dns_validate_rdata_typed [0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19] 6 0 21 21 16 false = -15 ∧
    dns_checked_dns_validate_rdata_typed [0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21] 6 0 23 23 16 false = -15 ∧
    dns_checked_dns_validate_rdata_typed [0, 10, 0, 20, 1, 187, 0] 33 0 7 7 16 false = 1 ∧
    dns_checked_dns_validate_rdata_typed [0, 10, 0, 20, 1, 187, 192, 12] 33 0 8 8 16 false = -3 ∧
    dns_checked_dns_validate_rdata_typed [0, 1, 13, 1, 0, 0, 0, 60, 0, 0, 3, 232, 0, 0, 1, 244, 4, 210, 192, 12] 46 0 20 20 16 false = -3 ∧
    dns_checked_dns_validate_rdata_typed [0, 5, 105, 115, 115, 117, 101, 97] 257 0 8 8 16 false = 0 ∧
    dns_checked_dns_validate_rdata_typed [0, 1, 45, 97] 257 0 4 4 16 false = -15 ∧
    (∀ c : Int, dns_checked_ascii_alnum_p_typed c = true ↔
      ((48 ≤ c ∧ c ≤ 57) ∨ (65 ≤ c ∧ c ≤ 90) ∨ (97 ≤ c ∧ c ≤ 122))) := by
  have eval_root : ∀ (buf : List Int) (pos lim mlen mh : Int) (ap af : Bool),
      0 ≤ mlen → mlen ≤ aU8VecLenTyped buf → 0 ≤ pos → pos < lim → lim ≤ mlen → 0 ≤ mh → mh ≤ 255 →
      dns_checked_get_u8_typed buf pos = 0 →
      dns_checked_dns_read_name_typed buf pos lim mlen mh ap af =
        DnsCheckedDnsnameres.dns_checked_dnsnameres 1 (pos + 1) 0 0 := by
    intro buf pos lim mlen mh ap af hm0 hmn hp0 hpl hlm hmh0 hmh1 hb0
    unfold dns_checked_dns_read_name_typed
    have hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
                 decide (lim < 0)) || decide (pos > lim)) || decide (lim > mlen)) ||
               decide (mh < 0)) || decide (mh > 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_read_name_fast_loop_typed]
    have ho : ((decide (pos < 0) || decide (pos ≥ lim)) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [Bool.false_eq_true, show ¬ (129 + mh ≤ 0) by omega, ho, hb0, Int.zero_add, ↓reduceDIte]
  have eval_ptr_forbid : ∀ (buf : List Int) (pos lim mlen mh : Int),
      0 ≤ mlen → mlen ≤ aU8VecLenTyped buf → 0 ≤ pos → pos < lim → lim ≤ mlen → 0 ≤ mh → mh ≤ 255 →
      dns_checked_get_u8_typed buf pos = 192 →
      dns_checked_dns_read_name_typed buf pos lim mlen mh false false =
        DnsCheckedDnsnameres.dns_checked_dnsnameres 0 (-1) 0 (-3) := by
    intro buf pos lim mlen mh hm0 hmn hp0 hpl hlm hmh0 hmh1 hb192
    unfold dns_checked_dns_read_name_typed
    have hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
                 decide (lim < 0)) || decide (pos > lim)) || decide (lim > mlen)) ||
               decide (mh < 0)) || decide (mh > 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_read_name_fast_loop_typed]
    have ho : ((decide (pos < 0) || decide (pos ≥ lim)) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hpc : dns_checked_dns_ptr_check_fast_typed buf pos lim mlen 192 0 mh false false (-1) (-1) = -3 := by
      unfold dns_checked_dns_ptr_check_fast_typed; simp
    simp only [Bool.false_eq_true, show ¬ (129 + mh ≤ 0) by omega, ho, hb192,
               show ¬ ((192 : Int) = 0) by decide, show dns_checked_dns_label_tag_typed 192 = 3 by decide,
               show ¬ ((3 : Int) = 0) by decide, hpc, show (-3 : Int) < 0 by decide, ↓reduceDIte]
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold dns_checked_validate_exact_rdata_name_typed
    rw [eval_root [0, 99] 0 2 2 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_validate_exact_rdata_name_typed
    rw [eval_root [0] 0 1 1 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_exact_rdata_name_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((3 : Int) < 0)) || decide ((0 : Int) > 3)) || decide ((3 : Int) > 3)) || decide ((3 : Int) > aU8VecLenTyped [0, 10, 0])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((15 : Int) = 1) by decide, show ¬ ((15 : Int) = 28) by decide,
               show ¬ ((15 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 15 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 15 = true by decide,
               show ¬ ((3 : Int) - 0 < 3) by decide, ↓reduceDIte]
    rw [eval_root [0, 10, 0] (0 + 2) 3 3 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_exact_rdata_name_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((4 : Int) < 0)) || decide ((0 : Int) > 4)) || decide ((4 : Int) > 4)) || decide ((4 : Int) > aU8VecLenTyped [0, 10, 0, 99])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((15 : Int) = 1) by decide, show ¬ ((15 : Int) = 28) by decide,
               show ¬ ((15 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 15 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 15 = true by decide,
               show ¬ ((4 : Int) - 0 < 3) by decide, ↓reduceDIte]
    rw [eval_root [0, 10, 0, 99] (0 + 2) 4 4 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_exact_rdata_name_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((3 : Int) < 0)) || decide ((0 : Int) > 3)) || decide ((3 : Int) > 3)) || decide ((3 : Int) > aU8VecLenTyped [0, 0, 64])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((15 : Int) = 1) by decide, show ¬ ((15 : Int) = 28) by decide,
               show ¬ ((15 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 15 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 15 = true by decide,
               show ¬ ((3 : Int) - 0 < 3) by decide, ↓reduceDIte]
    rw [dns_name_reserved_tag_rejected [0, 0, 64] (0 + 2) 3 3 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_txt_rdata_typed
    have hc : (((decide ((0 : Int) < 0) || decide ((6 : Int) < 0)) || decide ((0 : Int) ≥ 6)) || decide ((6 : Int) > aU8VecLenTyped [3, 97, 98, 99, 1, 100])) = false := by decide
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_txt_loop_typed]
    have h1 : dns_checked_get_u8_typed [3, 97, 98, 99, 1, 100] 0 = 3 := by decide
    have hs1 : codec_emit_check_lit_span_typed 6 (0 + 1) 3 = true := by decide
    simp only [show ¬ ((0 : Int) = 6) by decide, show ¬ ((6 : Int) - 0 ≤ 0) by decide,
               show ((decide ((0 : Int) < 0) || decide ((0 : Int) > 6)) || decide ((0 : Int) ≥ aU8VecLenTyped [3, 97, 98, 99, 1, 100])) = false by decide,
               h1, hs1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_txt_loop_typed]
    have h2 : dns_checked_get_u8_typed [3, 97, 98, 99, 1, 100] (0 + 1 + 3) = 1 := by decide
    have hs2 : codec_emit_check_lit_span_typed 6 (0 + 1 + 3 + 1) 1 = true := by decide
    simp only [show ¬ ((0 : Int) + 1 + 3 = 6) by decide, show ¬ ((6 : Int) - 0 - 1 ≤ 0) by decide,
               show ((decide ((0 : Int) + 1 + 3 < 0) || decide ((0 : Int) + 1 + 3 > 6)) || decide ((0 : Int) + 1 + 3 ≥ aU8VecLenTyped [3, 97, 98, 99, 1, 100])) = false by decide,
               h2, hs2, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_txt_loop_typed]; simp
  · unfold dns_checked_dns_validate_txt_rdata_typed
    have hc : (((decide ((0 : Int) < 0) || decide ((3 : Int) < 0)) || decide ((0 : Int) ≥ 3)) || decide ((3 : Int) > aU8VecLenTyped [3, 97, 98])) = false := by decide
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_txt_loop_typed]
    have h1 : dns_checked_get_u8_typed [3, 97, 98] 0 = 3 := by decide
    have hs1 : codec_emit_check_lit_span_typed 3 (0 + 1) 3 = false := by decide
    simp only [show ¬ ((0 : Int) = 3) by decide, show ¬ ((3 : Int) - 0 ≤ 0) by decide,
               show ((decide ((0 : Int) < 0) || decide ((0 : Int) > 3)) || decide ((0 : Int) ≥ aU8VecLenTyped [3, 97, 98])) = false by decide,
               h1, hs1, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · unfold dns_checked_dns_validate_txt_rdata_typed
    have hc : (((decide ((0 : Int) < 0) || decide ((3 : Int) < 0)) || decide ((0 : Int) ≥ 3)) || decide ((3 : Int) > aU8VecLenTyped [0, 2, 97])) = false := by decide
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_txt_loop_typed]
    have h1 : dns_checked_get_u8_typed [0, 2, 97] 0 = 0 := by decide
    have hs1 : codec_emit_check_lit_span_typed 3 (0 + 1) 0 = true := by decide
    simp only [show ¬ ((0 : Int) = 3) by decide, show ¬ ((3 : Int) - 0 ≤ 0) by decide,
               show ((decide ((0 : Int) < 0) || decide ((0 : Int) > 3)) || decide ((0 : Int) ≥ aU8VecLenTyped [0, 2, 97])) = false by decide,
               h1, hs1, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_txt_loop_typed]
    have h2 : dns_checked_get_u8_typed [0, 2, 97] (0 + 1 + 0) = 2 := by decide
    have hs2 : codec_emit_check_lit_span_typed 3 (0 + 1 + 0 + 1) 2 = false := by decide
    simp only [show ¬ ((0 : Int) + 1 + 0 = 3) by decide, show ¬ ((3 : Int) - 0 - 1 ≤ 0) by decide,
               show ((decide ((0 : Int) + 1 + 0 < 0) || decide ((0 : Int) + 1 + 0 > 3)) || decide ((0 : Int) + 1 + 0 ≥ aU8VecLenTyped [0, 2, 97])) = false by decide,
               h2, hs2, Bool.not_false, Bool.false_eq_true, ↓reduceDIte]
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_two_rdata_names_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((22 : Int) < 0)) || decide ((0 : Int) > 22)) || decide ((22 : Int) > 22)) || decide ((22 : Int) > aU8VecLenTyped [0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((6 : Int) = 1) by decide, show ¬ ((6 : Int) = 28) by decide,
               show ¬ ((6 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 6 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 6 = false by decide,
               show ¬ ((6 : Int) = 33) by decide, show ¬ ((6 : Int) = 39) by decide,
               show ¬ ((6 : Int) = 36) by decide, ↓reduceDIte]
    rw [eval_root _ 0 22 22 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    dsimp only
    rw [eval_root _ (0 + 1 + 0) 22 22 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_two_rdata_names_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((21 : Int) < 0)) || decide ((0 : Int) > 21)) || decide ((21 : Int) > 21)) || decide ((21 : Int) > aU8VecLenTyped [0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((6 : Int) = 1) by decide, show ¬ ((6 : Int) = 28) by decide,
               show ¬ ((6 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 6 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 6 = false by decide,
               show ¬ ((6 : Int) = 33) by decide, show ¬ ((6 : Int) = 39) by decide,
               show ¬ ((6 : Int) = 36) by decide, ↓reduceDIte]
    rw [eval_root _ 0 21 21 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    dsimp only
    rw [eval_root _ (0 + 1 + 0) 21 21 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_two_rdata_names_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((23 : Int) < 0)) || decide ((0 : Int) > 23)) || decide ((23 : Int) > 23)) || decide ((23 : Int) > aU8VecLenTyped [0, 0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16, 17, 18, 19, 20, 21])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((6 : Int) = 1) by decide, show ¬ ((6 : Int) = 28) by decide,
               show ¬ ((6 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 6 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 6 = false by decide,
               show ¬ ((6 : Int) = 33) by decide, show ¬ ((6 : Int) = 39) by decide,
               show ¬ ((6 : Int) = 36) by decide, ↓reduceDIte]
    rw [eval_root _ 0 23 23 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    dsimp only
    rw [eval_root _ (0 + 1 + 0) 23 23 16 true false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_exact_rdata_name_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((7 : Int) < 0)) || decide ((0 : Int) > 7)) || decide ((7 : Int) > 7)) || decide ((7 : Int) > aU8VecLenTyped [0, 10, 0, 20, 1, 187, 0])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((33 : Int) = 1) by decide, show ¬ ((33 : Int) = 28) by decide,
               show ¬ ((33 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 33 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 33 = false by decide,
               show ¬ ((7 : Int) - 0 < 7) by decide, ↓reduceDIte]
    rw [eval_root _ (0 + 6) 7 7 16 false false (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed dns_checked_validate_exact_rdata_name_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((8 : Int) < 0)) || decide ((0 : Int) > 8)) || decide ((8 : Int) > 8)) || decide ((8 : Int) > aU8VecLenTyped [0, 10, 0, 20, 1, 187, 192, 12])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((33 : Int) = 1) by decide, show ¬ ((33 : Int) = 28) by decide,
               show ¬ ((33 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 33 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 33 = false by decide,
               show ¬ ((8 : Int) - 0 < 7) by decide, ↓reduceDIte]
    rw [eval_ptr_forbid _ (0 + 6) 8 8 16 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((20 : Int) < 0)) || decide ((0 : Int) > 20)) || decide ((20 : Int) > 20)) || decide ((20 : Int) > aU8VecLenTyped [0, 1, 13, 1, 0, 0, 0, 60, 0, 0, 3, 232, 0, 0, 1, 244, 4, 210, 192, 12])) = false := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((46 : Int) = 1) by decide, show ¬ ((46 : Int) = 28) by decide,
               show ¬ ((46 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 46 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 46 = false by decide,
               show ¬ ((46 : Int) = 33) by decide, show ¬ ((46 : Int) = 39) by decide,
               show ¬ ((46 : Int) = 36) by decide, show ¬ ((46 : Int) = 6) by decide,
               show ¬ ((46 : Int) = 14) by decide, show ¬ ((46 : Int) = 17) by decide,
               show ¬ ((46 : Int) = 26) by decide, show ¬ ((46 : Int) = 35) by decide,
               show ¬ ((46 : Int) = 43) by decide, show ¬ ((46 : Int) = 48) by decide,
               show ¬ ((20 : Int) - 0 < 19) by decide, ↓reduceDIte]
    rw [eval_ptr_forbid _ (0 + 18) 20 20 16 (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_dns_validate_rdata_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((8 : Int) < 0)) || decide ((0 : Int) > 8)) || decide ((8 : Int) > 8)) || decide ((8 : Int) > aU8VecLenTyped [0, 5, 105, 115, 115, 117, 101, 97])) = false := by decide
    have htl : dns_checked_get_u8_typed [0, 5, 105, 115, 115, 117, 101, 97] (0 + 1) = 5 := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((257 : Int) = 1) by decide, show ¬ ((257 : Int) = 28) by decide,
               show ¬ ((257 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 257 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 257 = false by decide,
               show ¬ ((257 : Int) = 33) by decide, show ¬ ((257 : Int) = 39) by decide,
               show ¬ ((257 : Int) = 36) by decide, show ¬ ((257 : Int) = 6) by decide,
               show ¬ ((257 : Int) = 14) by decide, show ¬ ((257 : Int) = 17) by decide,
               show ¬ ((257 : Int) = 26) by decide, show ¬ ((257 : Int) = 35) by decide,
               show ¬ ((257 : Int) = 43) by decide, show ¬ ((257 : Int) = 48) by decide,
               show ¬ ((257 : Int) = 46) by decide, show ¬ ((257 : Int) = 47) by decide,
               show (decide ((257 : Int) = 64) || decide ((257 : Int) = 65)) = false by decide,
               show ¬ ((8 : Int) - 0 < 3) by decide, htl, show ¬ ((5 : Int) < 1) by decide, show ¬ ((2 : Int) + 5 > 8 - 0) by decide, ↓reduceDIte]
    have hok : dns_checked_caa_tag_ok_loop_typed [0, 5, 105, 115, 115, 117, 101, 97] (0 + 2) (0 + 2 + 5) 5 (by decide) = true := by
      repeat (rw [dns_checked_caa_tag_ok_loop_typed]; simp [dns_checked_ascii_alnum_p_typed, dns_checked_get_u8_typed, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap])
    simp only [hok, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  · unfold dns_checked_dns_validate_rdata_typed
    have hc : ((((decide ((0 : Int) < 0) || decide ((4 : Int) < 0)) || decide ((0 : Int) > 4)) || decide ((4 : Int) > 4)) || decide ((4 : Int) > aU8VecLenTyped [0, 1, 45, 97])) = false := by decide
    have htl : dns_checked_get_u8_typed [0, 1, 45, 97] (0 + 1) = 1 := by decide
    simp only [hc, Bool.false_eq_true, show ¬ ((257 : Int) = 1) by decide, show ¬ ((257 : Int) = 28) by decide,
               show ¬ ((257 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 257 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 257 = false by decide,
               show ¬ ((257 : Int) = 33) by decide, show ¬ ((257 : Int) = 39) by decide,
               show ¬ ((257 : Int) = 36) by decide, show ¬ ((257 : Int) = 6) by decide,
               show ¬ ((257 : Int) = 14) by decide, show ¬ ((257 : Int) = 17) by decide,
               show ¬ ((257 : Int) = 26) by decide, show ¬ ((257 : Int) = 35) by decide,
               show ¬ ((257 : Int) = 43) by decide, show ¬ ((257 : Int) = 48) by decide,
               show ¬ ((257 : Int) = 46) by decide, show ¬ ((257 : Int) = 47) by decide,
               show (decide ((257 : Int) = 64) || decide ((257 : Int) = 65)) = false by decide,
               show ¬ ((4 : Int) - 0 < 3) by decide, htl, show ¬ ((1 : Int) < 1) by decide, show ¬ ((2 : Int) + 1 > 4 - 0) by decide, ↓reduceDIte]
    have hbad : dns_checked_caa_tag_ok_loop_typed [0, 1, 45, 97] (0 + 2) (0 + 2 + 1) 1 (by decide) = false := by
      rw [dns_checked_caa_tag_ok_loop_typed]; simp [dns_checked_ascii_alnum_p_typed, dns_checked_get_u8_typed, aU8VecLenTyped, aU8VecRefTyped, aU8Wrap]
    simp only [hbad, Bool.not_false, ↓reduceDIte]
  · intro c; unfold dns_checked_ascii_alnum_p_typed
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
    exact ⟨fun h => by omega, fun h => by omega⟩

private theorem i32Len_make (n : Int) (hn : 0 ≤ n) : aI32VecLenTyped (aI32VecMakeTyped n 0) = n := by
  unfold aI32VecLenTyped aI32VecMakeTyped
  simp only [show ¬ (n < 0) by omega, ↓reduceIte, List.length_replicate, Int.ofNat_eq_natCast]; omega

private theorem st0_arena_len (n : Int) :
    let cap := if _ : n < 0 then 0 else if _ : n < 16384 then n else 16384
    8 ≤ aI32VecLenTyped (if _ : ((decide (cap ≥ 0) && decide (cap ≤ 16384)) = true)
                         then aI32VecMakeTyped (8 + cap) 0 else aI32VecMakeTyped 8 0) := by
  dsimp only
  have hcap : 0 ≤ (if _ : n < 0 then 0 else if _ : n < 16384 then n else 16384) ∧
              (if _ : n < 0 then 0 else if _ : n < 16384 then n else 16384) ≤ 16384 := by
    by_cases h1 : n < 0
    · simp only [h1, ↓reduceDIte]; omega
    · simp only [h1, ↓reduceDIte]
      by_cases h2 : n < 16384
      · simp only [h2, ↓reduceDIte]; omega
      · simp only [h2, ↓reduceDIte]; omega
  have hc : (decide ((if _ : n < 0 then 0 else if _ : n < 16384 then n else 16384) ≥ 0) &&
             decide ((if _ : n < 0 then 0 else if _ : n < 16384 then n else 16384) ≤ 16384)) = true := by
    simp only [Bool.and_eq_true, decide_eq_true_eq]; exact hcap
  simp only [hc, ↓reduceDIte]
  rw [i32Len_make _ (by omega)]; omega

theorem dns_message_scan_sound (buf : List Int) (maxb maxq maxrr mhops maxnb : Int)
    (afwd atrail sz : Bool) :
    match dns_checked_dns_validate_message_typed buf maxb maxq maxrr mhops maxnb afwd atrail sz with
    | .dns_checked_dnsmsgscanres qd an ns ar unb oc nx err =>
      err = 0 →
        12 ≤ nx ∧ nx ≤ aU8VecLenTyped buf ∧ 0 ≤ unb ∧ unb ≤ maxnb ∧
        0 ≤ oc ∧ oc ≤ 1 ∧ (atrail = false → nx = aU8VecLenTyped buf) := by
  unfold dns_checked_dns_validate_message_typed
  by_cases hbad : (((((((decide (maxb < 12) || decide (maxb > 2147483647)) || decide (maxq < 0)) || decide (maxrr < 0)) ||
                       decide (mhops < 0)) || decide (mhops > 255)) || decide (maxnb < 0)) || decide (maxnb > 2147483647)) = true
  · simp only [hbad, ↓reduceDIte]; intro h; omega
  · simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hbad
    have hmb32 : maxb ≤ 2147483647 := by omega
    have hnb32 : maxnb ≤ 2147483647 := by omega
    by_cases hov : aU8VecLenTyped buf > maxb
    · simp only [hov, ↓reduceDIte]; intro h; omega
    · simp only [hov, ↓reduceDIte]
      by_cases h12 : aU8VecLenTyped buf < 12
      · simp only [h12, ↓reduceDIte]; intro h; omega
      · simp only [h12, ↓reduceDIte]
        have hqd_b := dns_get_u16be_bounds buf 4
        have han_b := dns_get_u16be_bounds buf 6
        have hns_b := dns_get_u16be_bounds buf 8
        have har_b := dns_get_u16be_bounds buf 10
        let fl := dns_checked_get_u16be_typed buf 2
        let qd := dns_checked_get_u16be_typed buf 4
        let an := dns_checked_get_u16be_typed buf 6
        let ns := dns_checked_get_u16be_typed buf 8
        let ar := dns_checked_get_u16be_typed buf 10
        have hnn : (((decide (qd < 0) || decide (an < 0)) || decide (ns < 0)) || decide (ar < 0)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [show (((decide (dns_checked_get_u16be_typed buf 4 < 0) || decide (dns_checked_get_u16be_typed buf 6 < 0)) ||
                          decide (dns_checked_get_u16be_typed buf 8 < 0)) || decide (dns_checked_get_u16be_typed buf 10 < 0)) = false from hnn,
                   Bool.false_eq_true, ↓reduceDIte]
        by_cases hsz : (sz && decide (Int.fmod (Int.fdiv fl 64) 2 = 1)) = true
        · simp only [show (sz && decide (Int.fmod (Int.fdiv (dns_checked_get_u16be_typed buf 2) 64) 2 = 1)) = true from hsz, ↓reduceDIte]; intro h; omega
        · simp only [show ¬ (sz && decide (Int.fmod (Int.fdiv (dns_checked_get_u16be_typed buf 2) 64) 2 = 1)) = true from hsz, Bool.false_eq_true, ↓reduceDIte]
          by_cases hcnt : ((decide (qd > maxq) || decide (an + (ns + ar) > maxrr)) ||
                           decide (12 + (5 * qd + 11 * (an + (ns + ar))) > aU8VecLenTyped buf)) = true
          · simp only [show ((decide (dns_checked_get_u16be_typed buf 4 > maxq) || decide (dns_checked_get_u16be_typed buf 6 + (dns_checked_get_u16be_typed buf 8 + dns_checked_get_u16be_typed buf 10) > maxrr)) ||
                             decide (12 + (5 * dns_checked_get_u16be_typed buf 4 + 11 * (dns_checked_get_u16be_typed buf 6 + (dns_checked_get_u16be_typed buf 8 + dns_checked_get_u16be_typed buf 10))) > aU8VecLenTyped buf)) = true from hcnt, ↓reduceDIte]; intro h; omega
          · simp only [show ¬ ((decide (dns_checked_get_u16be_typed buf 4 > maxq) || decide (dns_checked_get_u16be_typed buf 6 + (dns_checked_get_u16be_typed buf 8 + dns_checked_get_u16be_typed buf 10) > maxrr)) ||
                               decide (12 + (5 * dns_checked_get_u16be_typed buf 4 + 11 * (dns_checked_get_u16be_typed buf 6 + (dns_checked_get_u16be_typed buf 8 + dns_checked_get_u16be_typed buf 10))) > aU8VecLenTyped buf)) = true from hcnt, Bool.false_eq_true, ↓reduceDIte]
            by_cases hzero : qd + (an + (ns + ar)) = 0
            · simp only [show dns_checked_get_u16be_typed buf 4 + (dns_checked_get_u16be_typed buf 6 + (dns_checked_get_u16be_typed buf 8 + dns_checked_get_u16be_typed buf 10)) = 0 from hzero, ↓reduceDIte]
              by_cases htr : ((!atrail) && (!decide ((12 : Int) = aU8VecLenTyped buf))) = true
              · simp only [htr, ↓reduceDIte]; intro h; omega
              · simp only [htr, Bool.false_eq_true, ↓reduceDIte]; intro _
                simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not] at htr
                exact ⟨by omega, by omega, by omega, by omega, by omega, by omega,
                       fun hat => Classical.byContradiction (fun hne => htr ⟨hat, hne⟩)⟩
            · simp only [show ¬ (dns_checked_get_u16be_typed buf 4 + (dns_checked_get_u16be_typed buf 6 + (dns_checked_get_u16be_typed buf 8 + dns_checked_get_u16be_typed buf 10)) = 0) from hzero, ↓reduceDIte]
              have hlen0 := st0_arena_len (aU8VecLenTyped buf)
              dsimp only at hlen0
              let st0 := if _ : ((decide ((if _ : aU8VecLenTyped buf < 0 then 0 else if _ : aU8VecLenTyped buf < 16384 then aU8VecLenTyped buf else 16384) ≥ 0) &&
                  decide ((if _ : aU8VecLenTyped buf < 0 then 0 else if _ : aU8VecLenTyped buf < 16384 then aU8VecLenTyped buf else 16384) ≤ 16384)) = true)
                  then aI32VecMakeTyped (8 + (if _ : aU8VecLenTyped buf < 0 then 0 else if _ : aU8VecLenTyped buf < 16384 then aU8VecLenTyped buf else 16384)) 0
                  else aI32VecMakeTyped 8 0
              let st1 := if _ : qd ≤ 0 then dns_checked_st_ret_sec_typed st0 12 0 0 0
                  else dns_checked_scan_questions_loop_typed buf 12 (aU8VecLenTyped buf) qd 0 maxnb mhops afwd st0 (by omega)
              have hst1_p : 8 ≤ aI32VecLenTyped st1 ∧
                  (aI32VecRefTyped st1 3 = 0 →
                    12 ≤ aI32VecRefTyped st1 1 ∧ aI32VecRefTyped st1 1 ≤ aU8VecLenTyped buf ∧
                    0 ≤ aI32VecRefTyped st1 5 ∧ aI32VecRefTyped st1 5 ≤ maxnb ∧ aI32VecRefTyped st1 6 = 0) := by
                dsimp only [st1]; by_cases hq0 : qd ≤ 0
                · simp only [hq0, ↓reduceDIte]
                  have hp := st_ret_sec_props st0 12 0 0 0 hlen0 (by omega) (by omega) (by omega) (by omega)
                  exact ⟨by rw [hp.1]; exact hlen0, fun _ => by rw [hp.2.1, hp.2.2.2.1, hp.2.2.2.2]; omega⟩
                · simp only [hq0, ↓reduceDIte]
                  have hq := scan_questions_loop_sound qd.toNat buf 12 (aU8VecLenTyped buf) 0 maxnb mhops afwd st0
                    (by omega) (by omega) (by omega) (by omega) (by omega) (by omega) hnb32 hlen0
                  simp only [show (qd.toNat : Int) = qd by omega] at hq
                  exact ⟨by rw [hq.1]; exact hlen0, hq.2⟩
              have hg1 : ∀ i, 0 ≤ i → i < 8 → dns_checked_st_get_typed st1 i = aI32VecRefTyped st1 i := by
                intro i hi0 hi8; unfold dns_checked_st_get_typed
                have hl := hst1_p.1
                simp only [show (decide (i ≥ 0) && decide (i < aI32VecLenTyped st1)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
              change match (if _ : (!decide (dns_checked_st_get_typed st1 3 = 0)) = true then _ else _) with
                | DnsCheckedDnsmsgscanres.dns_checked_dnsmsgscanres _ _ _ _ unb oc nx err =>
                  err = 0 → 12 ≤ nx ∧ nx ≤ aU8VecLenTyped buf ∧ 0 ≤ unb ∧ unb ≤ maxnb ∧ 0 ≤ oc ∧ oc ≤ 1 ∧ (atrail = false → nx = aU8VecLenTyped buf)
              rw [hg1 3 (by omega) (by omega), hg1 1 (by omega) (by omega), hg1 5 (by omega) (by omega)]
              by_cases he1 : (!decide (aI32VecRefTyped st1 3 = 0)) = true
              · simp only [he1, ↓reduceDIte]; intro h; rw [h] at he1; cases he1
              · simp only [he1, Bool.false_eq_true, ↓reduceDIte]
                have hb1 := hst1_p.2 (by have h := not_bang_eq_true he1; simp only [decide_eq_true_eq] at h; exact h)
                let st2 := if _ : an ≤ 0 then st1
                    else dns_checked_scan_rrs_loop_typed buf (aI32VecRefTyped st1 1) (aU8VecLenTyped buf) an (aI32VecRefTyped st1 5) maxnb mhops afwd false 0 st1 (by omega)
                have hst2_p : 8 ≤ aI32VecLenTyped st2 ∧
                    (aI32VecRefTyped st2 3 = 0 →
                      12 ≤ aI32VecRefTyped st2 1 ∧ aI32VecRefTyped st2 1 ≤ aU8VecLenTyped buf ∧
                      0 ≤ aI32VecRefTyped st2 5 ∧ aI32VecRefTyped st2 5 ≤ maxnb ∧ aI32VecRefTyped st2 6 = 0) := by
                  dsimp only [st2]; by_cases ha0 : an ≤ 0
                  · simp only [ha0, ↓reduceDIte]; exact ⟨hst1_p.1, fun _ => hb1⟩
                  · simp only [ha0, ↓reduceDIte]
                    have ha := scan_rrs_loop_sound an.toNat buf (aI32VecRefTyped st1 1) (aU8VecLenTyped buf)
                      (aI32VecRefTyped st1 5) maxnb mhops afwd false 0 st1
                      (by omega) hb1.2.1 (by omega) (by omega) hb1.2.2.1 hb1.2.2.2.1 hnb32 (by omega) (by simp) hst1_p.1
                    simp only [show (an.toNat : Int) = an by omega] at ha
                    exact ⟨by rw [ha.1]; exact hst1_p.1, fun h => by have r := ha.2 h; simp only [Bool.false_eq_true, ↓reduceIte] at r; omega⟩
                have hg2 : ∀ i, 0 ≤ i → i < 8 → dns_checked_st_get_typed st2 i = aI32VecRefTyped st2 i := by
                  intro i hi0 hi8; unfold dns_checked_st_get_typed
                  have hl := hst2_p.1
                  simp only [show (decide (i ≥ 0) && decide (i < aI32VecLenTyped st2)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                change match (if _ : (!decide (dns_checked_st_get_typed st2 3 = 0)) = true then _ else _) with
                  | DnsCheckedDnsmsgscanres.dns_checked_dnsmsgscanres _ _ _ _ unb oc nx err =>
                    err = 0 → 12 ≤ nx ∧ nx ≤ aU8VecLenTyped buf ∧ 0 ≤ unb ∧ unb ≤ maxnb ∧ 0 ≤ oc ∧ oc ≤ 1 ∧ (atrail = false → nx = aU8VecLenTyped buf)
                rw [hg2 3 (by omega) (by omega), hg2 1 (by omega) (by omega), hg2 5 (by omega) (by omega)]
                by_cases he2 : (!decide (aI32VecRefTyped st2 3 = 0)) = true
                · simp only [he2, ↓reduceDIte]; intro h; rw [h] at he2; cases he2
                · simp only [he2, Bool.false_eq_true, ↓reduceDIte]
                  have hb2 := hst2_p.2 (by have h := not_bang_eq_true he2; simp only [decide_eq_true_eq] at h; exact h)
                  let st3 := if _ : ns ≤ 0 then st2
                      else dns_checked_scan_rrs_loop_typed buf (aI32VecRefTyped st2 1) (aU8VecLenTyped buf) ns (aI32VecRefTyped st2 5) maxnb mhops afwd false 0 st2 (by omega)
                  have hst3_p : 8 ≤ aI32VecLenTyped st3 ∧
                      (aI32VecRefTyped st3 3 = 0 →
                        12 ≤ aI32VecRefTyped st3 1 ∧ aI32VecRefTyped st3 1 ≤ aU8VecLenTyped buf ∧
                        0 ≤ aI32VecRefTyped st3 5 ∧ aI32VecRefTyped st3 5 ≤ maxnb ∧ aI32VecRefTyped st3 6 = 0) := by
                    dsimp only [st3]; by_cases hn0 : ns ≤ 0
                    · simp only [hn0, ↓reduceDIte]; exact ⟨hst2_p.1, fun _ => hb2⟩
                    · simp only [hn0, ↓reduceDIte]
                      have hn := scan_rrs_loop_sound ns.toNat buf (aI32VecRefTyped st2 1) (aU8VecLenTyped buf)
                        (aI32VecRefTyped st2 5) maxnb mhops afwd false 0 st2
                        (by omega) hb2.2.1 (by omega) (by omega) hb2.2.2.1 hb2.2.2.2.1 hnb32 (by omega) (by simp) hst2_p.1
                      simp only [show (ns.toNat : Int) = ns by omega] at hn
                      exact ⟨by rw [hn.1]; exact hst2_p.1, fun h => by have r := hn.2 h; simp only [Bool.false_eq_true, ↓reduceIte] at r; omega⟩
                  have hg3 : ∀ i, 0 ≤ i → i < 8 → dns_checked_st_get_typed st3 i = aI32VecRefTyped st3 i := by
                    intro i hi0 hi8; unfold dns_checked_st_get_typed
                    have hl := hst3_p.1
                    simp only [show (decide (i ≥ 0) && decide (i < aI32VecLenTyped st3)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                  change match (if _ : (!decide (dns_checked_st_get_typed st3 3 = 0)) = true then _ else _) with
                    | DnsCheckedDnsmsgscanres.dns_checked_dnsmsgscanres _ _ _ _ unb oc nx err =>
                      err = 0 → 12 ≤ nx ∧ nx ≤ aU8VecLenTyped buf ∧ 0 ≤ unb ∧ unb ≤ maxnb ∧ 0 ≤ oc ∧ oc ≤ 1 ∧ (atrail = false → nx = aU8VecLenTyped buf)
                  rw [hg3 3 (by omega) (by omega), hg3 1 (by omega) (by omega), hg3 5 (by omega) (by omega)]
                  by_cases he3 : (!decide (aI32VecRefTyped st3 3 = 0)) = true
                  · simp only [he3, ↓reduceDIte]; intro h; rw [h] at he3; cases he3
                  · simp only [he3, Bool.false_eq_true, ↓reduceDIte]
                    have hb3 := hst3_p.2 (by have h := not_bang_eq_true he3; simp only [decide_eq_true_eq] at h; exact h)
                    let st4 := if _ : ar ≤ 0 then st3
                        else dns_checked_scan_rrs_loop_typed buf (aI32VecRefTyped st3 1) (aU8VecLenTyped buf) ar (aI32VecRefTyped st3 5) maxnb mhops afwd true 0 st3 (by omega)
                    have hst4_p : 8 ≤ aI32VecLenTyped st4 ∧
                        (aI32VecRefTyped st4 3 = 0 →
                          12 ≤ aI32VecRefTyped st4 1 ∧ aI32VecRefTyped st4 1 ≤ aU8VecLenTyped buf ∧
                          0 ≤ aI32VecRefTyped st4 5 ∧ aI32VecRefTyped st4 5 ≤ maxnb ∧
                          0 ≤ aI32VecRefTyped st4 6 ∧ aI32VecRefTyped st4 6 ≤ 1) := by
                      dsimp only [st4]; by_cases hr0 : ar ≤ 0
                      · simp only [hr0, ↓reduceDIte]; exact ⟨hst3_p.1, fun _ => ⟨hb3.1, hb3.2.1, hb3.2.2.1, hb3.2.2.2.1, by omega, by omega⟩⟩
                      · simp only [hr0, ↓reduceDIte]
                        have hr := scan_rrs_loop_sound ar.toNat buf (aI32VecRefTyped st3 1) (aU8VecLenTyped buf)
                          (aI32VecRefTyped st3 5) maxnb mhops afwd true 0 st3
                          (by omega) hb3.2.1 (by omega) (by omega) hb3.2.2.1 hb3.2.2.2.1 hnb32 (by omega) (by simp) hst3_p.1
                        simp only [show (ar.toNat : Int) = ar by omega] at hr
                        exact ⟨by rw [hr.1]; exact hst3_p.1, fun h => by have r := hr.2 h; simp only [↓reduceIte] at r; omega⟩
                    have hg4 : ∀ i, 0 ≤ i → i < 8 → dns_checked_st_get_typed st4 i = aI32VecRefTyped st4 i := by
                      intro i hi0 hi8; unfold dns_checked_st_get_typed
                      have hl := hst4_p.1
                      simp only [show (decide (i ≥ 0) && decide (i < aI32VecLenTyped st4)) = true by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
                    change match (if _ : (!decide (dns_checked_st_get_typed st4 3 = 0)) = true then _ else _) with
                      | DnsCheckedDnsmsgscanres.dns_checked_dnsmsgscanres _ _ _ _ unb oc nx err =>
                        err = 0 → 12 ≤ nx ∧ nx ≤ aU8VecLenTyped buf ∧ 0 ≤ unb ∧ unb ≤ maxnb ∧ 0 ≤ oc ∧ oc ≤ 1 ∧ (atrail = false → nx = aU8VecLenTyped buf)
                    rw [hg4 3 (by omega) (by omega), hg4 1 (by omega) (by omega), hg4 5 (by omega) (by omega), hg4 6 (by omega) (by omega)]
                    by_cases he4 : (!decide (aI32VecRefTyped st4 3 = 0)) = true
                    · simp only [he4, ↓reduceDIte]; intro h; rw [h] at he4; cases he4
                    · simp only [he4, Bool.false_eq_true, ↓reduceDIte]
                      have hb4 := hst4_p.2 (by have h := not_bang_eq_true he4; simp only [decide_eq_true_eq] at h; exact h)
                      by_cases htr : ((!atrail) && (!decide (aI32VecRefTyped st4 1 = aU8VecLenTyped buf))) = true
                      · simp only [htr, ↓reduceDIte]; intro h; omega
                      · simp only [htr, Bool.false_eq_true, ↓reduceDIte]; intro _
                        simp only [Bool.and_eq_true, Bool.not_eq_true', decide_eq_false_iff_not] at htr
                        exact ⟨hb4.1, hb4.2.1, hb4.2.2.1, hb4.2.2.2.1, hb4.2.2.2.2.1, hb4.2.2.2.2.2,
                               fun hat => Classical.byContradiction (fun hne => htr ⟨hat, hne⟩)⟩

theorem dns_validate_message_rejects_trunc_and_oversize (buf : List Int) :
    (aU8VecLenTyped buf < 12 →
      match dns_checked_dns_validate_message_default_typed buf with
      | .dns_checked_dnsmsgscanres _ _ _ _ _ _ _ err => err = -1) ∧
    (aU8VecLenTyped buf > 65535 →
      match dns_checked_dns_validate_message_default_typed buf with
      | .dns_checked_dnsmsgscanres _ _ _ _ _ _ _ err => err = -2) := by
  refine ⟨fun hlt => ?_, fun hgt => ?_⟩
  · unfold dns_checked_dns_validate_message_default_typed dns_checked_dns_validate_message_typed
    simp only [show (((((((decide ((65535 : Int) < 12) || decide ((65535 : Int) > 2147483647)) || decide ((64 : Int) < 0)) || decide ((512 : Int) < 0)) ||
                         decide ((16 : Int) < 0)) || decide ((16 : Int) > 255)) || decide ((32768 : Int) < 0)) || decide ((32768 : Int) > 2147483647)) = false by decide,
               Bool.false_eq_true, show ¬ (aU8VecLenTyped buf > 65535) by omega, hlt, ↓reduceDIte]
  · unfold dns_checked_dns_validate_message_default_typed dns_checked_dns_validate_message_typed
    simp only [show (((((((decide ((65535 : Int) < 12) || decide ((65535 : Int) > 2147483647)) || decide ((64 : Int) < 0)) || decide ((512 : Int) < 0)) ||
                         decide ((16 : Int) < 0)) || decide ((16 : Int) > 255)) || decide ((32768 : Int) < 0)) || decide ((32768 : Int) > 2147483647)) = false by decide,
               Bool.false_eq_true, hgt, ↓reduceDIte]

private theorem msg_loop_root (buf st : List Int) (cur lim mlen rnext wlen hops mhops p0 p1 ep rem : Int)
    (jumped aptr afwd mlbl : Bool) (hrem : rem ≥ 0) (hr : rem > 0)
    (hcb : 0 ≤ cur ∧ cur < (if _ : jumped = true then mlen else lim) ∧ cur < aU8VecLenTyped buf)
    (hb0 : aU8VecRefTyped buf cur = 0) :
    dns_checked_dns_read_name_msg_loop_typed buf cur lim mlen jumped rnext wlen hops mhops aptr afwd mlbl p0 p1 ep st rem hrem =
      let idx := 8 + cur
      let st1 := if _ : ((((((!jumped) && mlbl) && decide (cur < 16384)) && decide (idx ≥ 0)) && decide (idx < aI32VecLenTyped st)) = true)
        then (let cell := aI32VecRefTyped st idx
              if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped st idx (-1 - cell) else st)
        else st
      dns_checked_st_ret_name_typed st1 (wlen + 1) (if _ : jumped = true then rnext else cur + 1) 0 := by
  rw [dns_checked_dns_read_name_msg_loop_typed]
  have ho : ((decide (cur < 0) || decide (cur ≥ (if _ : jumped = true then mlen else lim))) || decide (cur ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [show ¬ (rem ≤ 0) by omega, ho, Bool.false_eq_true, hb0, ↓reduceDIte]

private theorem msg_loop_ptr_err (buf st : List Int) (cur lim mlen rnext wlen hops mhops p0 p1 ep rem : Int)
    (jumped aptr afwd mlbl : Bool) (hrem : rem ≥ 0) (hr : rem > 0)
    (hcb : 0 ≤ cur ∧ cur < (if _ : jumped = true then mlen else lim) ∧ cur < aU8VecLenTyped buf)
    (hb192 : aU8VecRefTyped buf cur ≥ 192)
    (hpe : dns_checked_dns_ptr_check_msg_typed buf cur (if _ : jumped = true then mlen else lim) mlen (aU8VecRefTyped buf cur) hops mhops aptr afwd p0 p1 ep st < 0) :
    dns_checked_dns_read_name_msg_loop_typed buf cur lim mlen jumped rnext wlen hops mhops aptr afwd mlbl p0 p1 ep st rem hrem =
      dns_checked_st_ret_name_typed st 0 (-1)
        (dns_checked_dns_ptr_check_msg_typed buf cur (if _ : jumped = true then mlen else lim) mlen (aU8VecRefTyped buf cur) hops mhops aptr afwd p0 p1 ep st) := by
  rw [dns_checked_dns_read_name_msg_loop_typed]
  have ho : ((decide (cur < 0) || decide (cur ≥ (if _ : jumped = true then mlen else lim))) || decide (cur ≥ aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  simp only [show ¬ (rem ≤ 0) by omega, ho, Bool.false_eq_true,
             show ¬ (aU8VecRefTyped buf cur = 0) by omega, show ¬ (aU8VecRefTyped buf cur < 64) by omega,
             hb192, hpe, ↓reduceDIte]

theorem dns_rfc_wire_rejections :
    (∀ (buf : List Int) (rc ttl rpos rdl : Int),
      0 ≤ rc → rc ≤ 65535 → 0 ≤ ttl → ttl ≤ 4294967295 → (rdl < 0 ∨ rdl > 65535) →
      match dns_checked_dns_validate_opt_rr_typed buf 1 rc ttl rpos rdl true false with
      | .dns_checked_dnsoptres _ _ _ _ _ _ _ err => err = -8) ∧
    (∀ (buf st : List Int) (pos p1 nl rpos rdl endv mhops : Int) (afwd : Bool),
      8 ≤ aI32VecLenTyped st →
      (nl ≠ 1 ∨ dns_checked_get_u8_typed buf pos ≠ 0 ∨ p1 ≠ pos + 1) →
      aI32VecRefTyped (dns_checked_scan_one_rr_body_typed buf pos p1 nl 41 rpos rdl endv mhops afwd true 0 st) 3 = -12) ∧
    (∀ (buf st : List Int) (cur bound mlen b hops mhops p0 p1 : Int),
      0 ≤ cur → cur + 2 ≤ bound → cur + 1 < aU8VecLenTyped buf → 192 ≤ b → b ≤ 255 →
      let ptr := (b - 192) * 256 + aU8VecRefTyped buf (cur + 1)
      12 ≤ ptr → ptr < cur → ptr < mlen → ptr ≠ p0 → ptr ≠ p1 →
      (ptr < 16384 → 8 + ptr < aI32VecLenTyped st → aI32VecRefTyped st (8 + ptr) ≥ 0) →
      dns_checked_dns_ptr_check_msg_typed buf cur bound mlen b hops mhops true false p0 p1 0 st = -5) ∧
    (∀ (buf st : List Int) (cur bound mlen b hops mhops p0 p1 : Int) (afwd : Bool),
      0 ≤ cur → cur + 2 ≤ bound → cur + 1 < aU8VecLenTyped buf → 192 ≤ b → b ≤ 255 →
      let ptr := (b - 192) * 256 + aU8VecRefTyped buf (cur + 1)
      ptr ≠ cur → ptr ≠ p0 → ptr ≠ p1 → ptr < 12 →
      dns_checked_dns_ptr_check_msg_typed buf cur bound mlen b hops mhops true afwd p0 p1 0 st = -4) ∧
    (∀ (buf st : List Int) (rstart rend mlen mhops : Int) (afwd : Bool),
      0 ≤ rstart → rstart + 7 ≤ rend → rend ≤ mlen → mlen ≤ aU8VecLenTyped buf →
      0 ≤ mhops → mhops ≤ 255 → 8 ≤ aI32VecLenTyped st →
      192 ≤ aU8VecRefTyped buf (rstart + 6) →
      aI32VecRefTyped (dns_checked_scan_rdata_msg_typed buf 33 rstart rend mlen mhops afwd st) 3 = -3) := by
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · intro buf rc ttl rpos rdl hrc0 hrc1 ht0 ht1 hrb
    have h := (dns_opt_rr_rfc6891_sound buf 1 rc ttl rpos rdl true false).2.2.2.1
      ⟨rfl, rfl, rfl, hrc0, hrc1, ht0, ht1, hrb⟩
    rw [h]
  · intro buf st pos p1 nl rpos rdl endv mhops afwd hst hbad
    unfold dns_checked_scan_one_rr_body_typed
    have hcond : (if _ : nl = 1 then if _ : dns_checked_get_u8_typed buf pos = 0 then decide (p1 = pos + 1) else false else false) = false := by
      rcases hbad with h1 | h2 | h3
      · simp only [h1, ↓reduceDIte]
      · by_cases hn : nl = 1 <;> simp only [hn, h2, ↓reduceDIte]
      · by_cases hn : nl = 1
        · by_cases hz : dns_checked_get_u8_typed buf pos = 0
          · simp only [hn, hz, ↓reduceDIte, decide_eq_false_iff_not]; exact h3
          · simp only [hn, hz, ↓reduceDIte]
        · simp only [hn, ↓reduceDIte]
    simp only [show ¬ ((41 : Int) = 1) by decide, show ¬ ((41 : Int) = 28) by decide,
               Bool.not_true, Bool.false_eq_true, show ¬ ((0 : Int) > 0) by decide,
               hcond, Bool.not_false, ↓reduceDIte]
    exact (st_ret_rdata_props st 0 (-12) hst (by omega) (by omega)).2.2
  · intro buf st cur bound mlen b hops mhops p0 p1 hcur0 hc2 hc1 hb0 hb1 ptr hp12 hpc hpm hp0 hp1 hnonlbl
    unfold dns_checked_dns_ptr_check_msg_typed
    have hco : ((decide (cur < 0) || decide (cur + 2 > bound)) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hb1_eq : (if _ : (decide (cur + 1 ≥ 0) && decide (cur + 1 < aU8VecLenTyped buf)) = true
                   then aU8VecRefTyped buf (cur + 1) else 0) = aU8VecRefTyped buf (cur + 1) := by
      simp only [show (decide (cur + 1 ≥ 0) && decide (cur + 1 < aU8VecLenTyped buf)) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    have hpcell : (if _ : ((((decide (ptr ≥ 0) && decide (ptr < 16384)) && decide (8 + ptr ≥ 0)) && decide (8 + ptr < aI32VecLenTyped st)) = true)
                   then aI32VecRefTyped st (8 + ptr) else 0) ≥ 0 := by
      split
      · rename_i h; simp only [Bool.and_eq_true, decide_eq_true_eq] at h
        exact hnonlbl h.1.1.2 h.2
      · omega
    simp only [Bool.not_true, Bool.false_eq_true, hco, ↓reduceDIte]
    rw [hb1_eq]
    have hcyc : (decide (ptr = cur) || (decide (ptr = p0) || decide (ptr = p1))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨by omega, hp0, hp1⟩
    have hoob : (decide (ptr < 12) || decide (ptr ≥ mlen)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hnb : (!false && (decide (ptr ≥ cur) || decide ((if _ : ((((decide (ptr ≥ 0) && decide (ptr < 16384)) && decide (8 + ptr ≥ 0)) && decide (8 + ptr < aI32VecLenTyped st)) = true) then aI32VecRefTyped st (8 + ptr) else 0) ≥ 0))) = true := by
      simp only [Bool.not_false, Bool.true_and, Bool.or_eq_true, decide_eq_true_eq]; exact Or.inr hpcell
    simp only [show ¬ ((0 : Int) > 0) by decide, ↓reduceDIte]
    change (if _ : (decide (ptr = cur) || (decide (ptr = p0) || decide (ptr = p1))) = true then -5
            else if _ : (decide (ptr < 12) || decide (ptr ≥ mlen)) = true then -4
            else if _ : (!false && (decide (ptr ≥ cur) || decide ((if _ : ((((decide (ptr ≥ 0) && decide (ptr < 16384)) && decide (8 + ptr ≥ 0)) && decide (8 + ptr < aI32VecLenTyped st)) = true) then aI32VecRefTyped st (8 + ptr) else 0) ≥ 0))) = true then -5
            else if _ : hops + 1 > mhops then -6 else ptr) = -5
    simp only [hcyc, hoob, hnb, Bool.false_eq_true, ↓reduceDIte]
  · intro buf st cur bound mlen b hops mhops p0 p1 afwd hcur0 hc2 hc1 hb0 hb1 ptr hpc hp0 hp1 hlt12
    unfold dns_checked_dns_ptr_check_msg_typed
    have hco : ((decide (cur < 0) || decide (cur + 2 > bound)) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hb1_eq : (if _ : (decide (cur + 1 ≥ 0) && decide (cur + 1 < aU8VecLenTyped buf)) = true
                   then aU8VecRefTyped buf (cur + 1) else 0) = aU8VecRefTyped buf (cur + 1) := by
      simp only [show (decide (cur + 1 ≥ 0) && decide (cur + 1 < aU8VecLenTyped buf)) = true by
                   simp only [Bool.and_eq_true, decide_eq_true_eq]; omega, ↓reduceDIte]
    simp only [Bool.not_true, Bool.false_eq_true, hco, ↓reduceDIte]
    rw [hb1_eq]
    have hcyc : (decide (ptr = cur) || (decide (ptr = p0) || decide (ptr = p1))) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; exact ⟨hpc, hp0, hp1⟩
    have hoob : (decide (ptr < 12) || decide (ptr ≥ mlen)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; exact Or.inl hlt12
    simp only [show ¬ ((0 : Int) > 0) by decide, ↓reduceDIte]
    change (if _ : (decide (ptr = cur) || (decide (ptr = p0) || decide (ptr = p1))) = true then -5
            else if _ : (decide (ptr < 12) || decide (ptr ≥ mlen)) = true then -4
            else if _ : (!afwd && (decide (ptr ≥ cur) || decide ((if _ : ((((decide (ptr ≥ 0) && decide (ptr < 16384)) && decide (8 + ptr ≥ 0)) && decide (8 + ptr < aI32VecLenTyped st)) = true) then aI32VecRefTyped st (8 + ptr) else 0) ≥ 0))) = true then -5
            else if _ : hops + 1 > mhops then -6 else ptr) = -4
    simp only [hcyc, hoob, Bool.false_eq_true, ↓reduceDIte]
  · intro buf st rstart rend mlen mhops afwd hr0 hr7 hrm hmn hmh0 hmh1 hst hb192
    unfold dns_checked_scan_rdata_msg_typed dns_checked_scan_exact_rdata_name_msg_typed dns_checked_dns_read_name_msg_typed
    have hc1 : ((((decide (rstart < 0) || decide (rend < 0)) || decide (rstart > rend)) ||
                 decide (rend > mlen)) || decide (mlen > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have hc2 : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (rstart + 6 < 0)) ||
                   decide (rend < 0)) || decide (rstart + 6 > rend)) || decide (rend > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ ((33 : Int) = 1) by decide, show ¬ ((33 : Int) = 28) by decide,
               show ¬ ((33 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 33 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 33 = false by decide,
               show ¬ (rend - rstart < 7) by omega, ↓reduceDIte]
    have hp3 : dns_checked_dns_ptr_check_msg_typed buf (rstart + 6) rend mlen (aU8VecRefTyped buf (rstart + 6)) 0 mhops false false (-1) (-1) 0 st = -3 := by
      unfold dns_checked_dns_ptr_check_msg_typed; simp
    rw [msg_loop_ptr_err buf st (rstart + 6) rend mlen (rstart + 6) 0 0 mhops (-1) (-1) 0 (129 + mhops) false false false true
        (by omega) (by omega) (by simp only [Bool.false_eq_true, ↓reduceDIte]; omega) hb192 (by simp only [Bool.false_eq_true, ↓reduceDIte]; rw [hp3]; decide)]
    simp only [Bool.false_eq_true, ↓reduceDIte, hp3]
    have hsn := st_ret_name_props st 0 (-1) (-3) hst (by omega) (by omega) (by omega)
    have hsr := st_ret_rdata_props (dns_checked_st_ret_name_typed st 0 (-1) (-3)) 0 (-3) (by rw [hsn.1]; exact hst) (by omega) (by omega)
    simp only [show 7 < aI32VecLenTyped (dns_checked_st_ret_name_typed st 0 (-1) (-3)) by rw [hsn.1]; omega,
               hsn.2.2.2, show (!decide ((-3 : Int) = 0)) = true by decide, ↓reduceDIte]
    exact hsr.2.2

/-! ## Section 7: Universal Packet-Level RDATA, TXT/OPT Grammar Equivalence & Label-Boundary Marking -/

/-- Pure slice of `n` unsigned bytes from `buf` starting at `pos`. -/
def dnsU8Slice (buf : List Int) (pos : Int) : Nat → List Int
  | 0 => []
  | n + 1 => (if 0 ≤ pos ∧ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0) ::
             dnsU8Slice buf (pos + 1) n

/-- Independent textbook RFC 1035 Section 3.3.14 TXT `<character-string>` stream grammar. -/
inductive ValidTxtStream : List Int → Prop where
  | nil : ValidTxtStream []
  | cons {slen : Int} {chunk rest : List Int} :
      0 ≤ slen → slen ≤ 255 → chunk.length = slen.toNat →
      ValidTxtStream rest → ValidTxtStream (slen :: (chunk ++ rest))

/-- Independent textbook RFC 6891 Section 6.1.2 EDNS0 OPT TLV byte-stream grammar `(code:u16, len:u16, data[len])`. -/
inductive ValidOptTlvBytes : List Int → Prop where
  | nil : ValidOptTlvBytes []
  | cons {c0 c1 l0 l1 : Int} {payload rest : List Int} :
      0 ≤ c0 → c0 ≤ 255 → 0 ≤ c1 → c1 ≤ 255 →
      0 ≤ l0 → l0 ≤ 255 → 0 ≤ l1 → l1 ≤ 255 →
      payload.length = (l0 * 256 + l1).toNat →
      ValidOptTlvBytes rest → ValidOptTlvBytes (c0 :: c1 :: l0 :: l1 :: (payload ++ rest))

/-- Independent textbook RFC 4034 Section 4.1.2 NSEC Type Bit Maps window-block grammar:
    a sequence of `(win:u8, blen:u8, bitmap[blen])` blocks with strictly ascending window numbers
    (`prevWin < win`), `1 ≤ blen ≤ 32`, and non-zero final bitmap octet (`bitmap[blen-1] ≠ 0`). -/
inductive ValidNsecBitmapBlocks : Int → List Int → Prop where
  | nil (prevWin : Int) : ValidNsecBitmapBlocks prevWin []
  | cons {prevWin win blen : Int} {bm rest : List Int} :
      0 ≤ win → win ≤ 255 → prevWin < win →
      1 ≤ blen → blen ≤ 32 →
      bm.length = blen.toNat →
      bm.getD (blen.toNat - 1) 0 ≠ 0 →
      ValidNsecBitmapBlocks win rest →
      ValidNsecBitmapBlocks prevWin (win :: blen :: (bm ++ rest))

/-- Non-empty RFC 4034 Section 4.1.2 NSEC Type Bit Maps field (at least one valid window block). -/
def ValidNsecBitmaps (bytes : List Int) : Prop :=
  bytes ≠ [] ∧ ValidNsecBitmapBlocks (-1) bytes

private theorem dnsU8Slice_length (buf : List Int) (pos : Int) (n : Nat) :
    (dnsU8Slice buf pos n).length = n := by
  induction n generalizing pos with
  | zero => rfl
  | succ k ih => simp only [dnsU8Slice, List.length_cons, ih]

private theorem dnsU8Slice_split (buf : List Int) (pos : Int) (a b : Nat) :
    dnsU8Slice buf pos (a + b) = dnsU8Slice buf pos a ++ dnsU8Slice buf (pos + (a : Int)) b := by
  induction a generalizing pos with
  | zero => simp only [Nat.zero_add, dnsU8Slice, List.nil_append, show pos + ((0 : Nat) : Int) = pos by omega]
  | succ k ih =>
    rw [show k + 1 + b = (k + b) + 1 by omega]
    simp only [dnsU8Slice, List.cons_append]
    rw [ih (pos + 1), show pos + 1 + (k : Int) = pos + ((k + 1 : Nat) : Int) by omega]

private theorem dns_get_eq_slice_head (buf : List Int) (pos : Int) (h0 : 0 ≤ pos) (h1 : pos < aU8VecLenTyped buf) :
    dns_checked_get_u8_typed buf pos =
      (if 0 ≤ pos ∧ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0) := by
  rw [dns_get_eq buf pos h0 h1]
  unfold aU8VecLenTyped at h1
  unfold aU8VecRefTyped
  have hb : 0 ≤ pos ∧ pos < (buf.length : Int) := ⟨h0, by omega⟩
  simp only [hb, and_self, show ¬ (pos < 0) by omega, ↓reduceIte, List.getD_eq_getElem?_getD]

private theorem u8ref_eq_slice_head (buf : List Int) (pos : Int) (h0 : 0 ≤ pos) (h1 : pos < aU8VecLenTyped buf) :
    aU8VecRefTyped buf pos =
      (if 0 ≤ pos ∧ pos < (buf.length : Int) then aU8Wrap (buf.getD pos.toNat 0) else 0) := by
  rw [← dns_get_eq buf pos h0 h1]
  exact dns_get_eq_slice_head buf pos h0 h1

private theorem dnsU8Slice_getD (buf : List Int) (pos : Int) (n i : Nat)
    (hi : i < n) (hp : 0 ≤ pos) (hl : pos + (n : Int) ≤ aU8VecLenTyped buf) :
    (dnsU8Slice buf pos n).getD i 0 = aU8VecRefTyped buf (pos + (i : Int)) := by
  induction n generalizing pos i with
  | zero => omega
  | succ k ih =>
    cases i with
    | zero =>
      simp only [dnsU8Slice, List.getD_cons_zero, show pos + ((0 : Nat) : Int) = pos by omega]
      exact (u8ref_eq_slice_head buf pos hp (by omega)).symm
    | succ j =>
      simp only [dnsU8Slice, List.getD_cons_succ]
      rw [ih (pos + 1) j (by omega) (by omega) (by omega), show pos + 1 + (j : Int) = pos + ((j + 1 : Nat) : Int) by omega]

private theorem valid_nsec_inv {pw w bl : Int} {xs : List Int} (h : ValidNsecBitmapBlocks pw (w :: bl :: xs)) :
    0 ≤ w ∧ w ≤ 255 ∧ pw < w ∧ 1 ≤ bl ∧ bl ≤ 32 ∧ bl.toNat ≤ xs.length ∧
    (xs.take bl.toNat).getD (bl.toNat - 1) 0 ≠ 0 ∧ ValidNsecBitmapBlocks w (xs.drop bl.toNat) := by
  cases h with
  | cons hw0 hw1 hgt hb0 hb1 hlen hlast hrest =>
    refine ⟨hw0, hw1, hgt, hb0, hb1, ?_, ?_, ?_⟩
    · simp only [List.length_append, hlen]; omega
    · rw [← hlen, List.take_left, hlen]; exact hlast
    · rw [← hlen, List.drop_left]; exact hrest

private theorem dns_nsec_bitmaps_loop_iff_valid :
    ∀ (m : Nat) (buf : List Int) (cur prevWin cnt rem : Int) (hrem : rem ≥ 0),
      0 ≤ cur → 0 ≤ cnt → cur + (m : Int) ≤ aU8VecLenTyped buf → (m : Int) ≤ rem →
      (dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur (cur + (m : Int)) prevWin cnt rem hrem = 0 ↔
        ((m > 0 ∨ cnt > 0) ∧ ValidNsecBitmapBlocks prevWin (dnsU8Slice buf cur m))) := by
  intro m
  induction m using Nat.strongRecOn with
  | ind m ih =>
    intro buf cur prevWin cnt rem hrem hcur hcnt hfit hmr
    rcases m with _ | _ | k
    · simp only [show cur + ((0 : Nat) : Int) = cur by omega, dnsU8Slice]
      rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]; simp only [↓reduceDIte]
      by_cases hc : cnt > 0
      · simp only [hc, ↓reduceDIte]; exact ⟨fun _ => ⟨Or.inr trivial, ValidNsecBitmapBlocks.nil prevWin⟩, fun _ => trivial⟩
      · simp only [hc, ↓reduceDIte]; exact ⟨fun h => by omega, fun ⟨ho, _⟩ => by cases ho with | inl h1 => omega | inr h2 => exact False.elim h2⟩
    · rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]
      have ho0 : ((decide (cur < 0) || decide (cur ≥ cur + ((1 : Nat) : Int))) || decide (cur ≥ aU8VecLenTyped buf)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have ho1 : ((decide (cur + 1 < 0) || decide (cur + 1 ≥ cur + ((1 : Nat) : Int))) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = true := by
        simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
      simp only [show ¬ (cur = cur + ((1 : Nat) : Int)) by omega, show ¬ (rem ≤ 0) by omega,
                 ho0, ho1, Bool.false_eq_true, ↓reduceDIte]
      refine ⟨fun h => by omega, fun ⟨_, hv⟩ => ?_⟩
      simp only [dnsU8Slice] at hv; cases hv
    · have hm : ((k + 2 : Nat) : Int) = (k : Int) + 2 := by omega
      rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]
      have ho0 : ((decide (cur < 0) || decide (cur ≥ cur + ((k + 2 : Nat) : Int))) || decide (cur ≥ aU8VecLenTyped buf)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      have ho1 : ((decide (cur + 1 < 0) || decide (cur + 1 ≥ cur + ((k + 2 : Nat) : Int))) || decide (cur + 1 ≥ aU8VecLenTyped buf)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ (cur = cur + ((k + 2 : Nat) : Int)) by omega, show ¬ (rem ≤ 0) by omega,
                 ho0, ho1, Bool.false_eq_true, ↓reduceDIte]
      have hw := u8Ref_bounds buf cur
      have hb := u8Ref_bounds buf (cur + 1)
      have hsl : dnsU8Slice buf cur (k + 2) =
          aU8VecRefTyped buf cur :: aU8VecRefTyped buf (cur + 1) :: dnsU8Slice buf (cur + 2) k := by
        simp only [dnsU8Slice, show cur + 1 + 1 = cur + 2 by omega,
                   u8ref_eq_slice_head buf cur hcur (by omega),
                   u8ref_eq_slice_head buf (cur + 1) (by omega) (by omega)]
      generalize hwin : aU8VecRefTyped buf cur = win at hw hsl ⊢
      generalize hblen : aU8VecRefTyped buf (cur + 1) = blen at hb hsl ⊢
      by_cases hbad : ((((decide (win ≤ prevWin) || decide (blen < 1)) || decide (blen > 32)) ||
                        decide (cur + 2 + blen > cur + ((k + 2 : Nat) : Int))) ||
                       decide (cur + 2 + blen > aU8VecLenTyped buf)) = true
      · simp only [hbad, ↓reduceDIte]
        refine ⟨fun h => by omega, fun ⟨_, hv⟩ => ?_⟩
        rw [hsl] at hv
        have hi := valid_nsec_inv hv
        rw [dnsU8Slice_length] at hi
        simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
        omega
      · simp only [hbad, Bool.false_eq_true, ↓reduceDIte]
        simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hbad
        have hli_ok : (decide (cur + 1 + blen < 0) || decide (cur + 1 + blen ≥ aU8VecLenTyped buf)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hli_ok, Bool.false_eq_true, ↓reduceDIte]
        have hsp_sl : dnsU8Slice buf (cur + 2) k =
            dnsU8Slice buf (cur + 2) blen.toNat ++ dnsU8Slice buf (cur + 2 + blen) (k - blen.toNat) := by
          have hadd : blen.toNat + (k - blen.toNat) = k := by omega
          conv => lhs; rw [← hadd]
          rw [dnsU8Slice_split buf (cur + 2) blen.toNat (k - blen.toNat),
              show cur + 2 + (blen.toNat : Int) = cur + 2 + blen by omega]
        have hlast_eq : (dnsU8Slice buf (cur + 2) blen.toNat).getD (blen.toNat - 1) 0 =
            aU8VecRefTyped buf (cur + 1 + blen) := by
          rw [dnsU8Slice_getD buf (cur + 2) blen.toNat (blen.toNat - 1) (by omega) (by omega) (by omega),
              show cur + 2 + ((blen.toNat - 1 : Nat) : Int) = cur + 1 + blen by omega]
        by_cases hz : aU8VecRefTyped buf (cur + 1 + blen) = 0
        · simp only [hz, ↓reduceDIte]
          refine ⟨fun h => by omega, fun ⟨_, hv⟩ => ?_⟩
          rw [hsl, hsp_sl] at hv
          have hi := valid_nsec_inv hv
          have htl := List.take_left (l₁ := dnsU8Slice buf (cur + 2) blen.toNat) (l₂ := dnsU8Slice buf (cur + 2 + blen) (k - blen.toNat))
          rw [dnsU8Slice_length] at htl
          rw [htl, hlast_eq, hz] at hi
          exact False.elim (hi.2.2.2.2.2.2.1 rfl)
        · simp only [hz, ↓reduceDIte]
          have hrem_lt : k - blen.toNat < k + 2 := by omega
          have hend : cur + ((k + 2 : Nat) : Int) = (cur + 2 + blen) + ((k - blen.toNat : Nat) : Int) := by omega
          have hih := ih (k - blen.toNat) hrem_lt buf (cur + 2 + blen) win (cnt + 1) (rem - 1)
            (by omega) (by omega) (by omega) (by omega) (by omega)
          rw [← hend] at hih
          refine hih.trans ⟨fun ⟨_, hr⟩ => ?_, fun ⟨_, hv⟩ => ?_⟩
          · rw [hsl, hsp_sl]
            refine ⟨Or.inl (by omega), ValidNsecBitmapBlocks.cons hw.1 hw.2 (by omega) (by omega) (by omega)
              (dnsU8Slice_length _ _ _) (by rw [hlast_eq]; exact hz) hr⟩
          · rw [hsl, hsp_sl] at hv
            have hi := valid_nsec_inv hv
            have hdl := List.drop_left (l₁ := dnsU8Slice buf (cur + 2) blen.toNat) (l₂ := dnsU8Slice buf (cur + 2 + blen) (k - blen.toNat))
            rw [dnsU8Slice_length] at hdl
            rw [hdl] at hi
            exact ⟨Or.inr (by omega), hi.2.2.2.2.2.2.2⟩

private theorem valid_txt_inv {s : Int} {xs : List Int} (h : ValidTxtStream (s :: xs)) :
    0 ≤ s ∧ s ≤ 255 ∧ s.toNat ≤ xs.length ∧ ValidTxtStream (xs.drop s.toNat) := by
  cases h with
  | cons hs0 hs1 hlen hr =>
    refine ⟨hs0, hs1, ?_, ?_⟩
    · simp only [List.length_append, hlen]; omega
    · rw [← hlen, List.drop_left]; exact hr

private theorem valid_opt_inv {x : Int} {xs : List Int} (h : ValidOptTlvBytes (x :: xs)) :
    ∃ c1 l0 l1 payload rest,
      xs = c1 :: l0 :: l1 :: (payload ++ rest) ∧
      0 ≤ x ∧ x ≤ 255 ∧ 0 ≤ c1 ∧ c1 ≤ 255 ∧ 0 ≤ l0 ∧ l0 ≤ 255 ∧ 0 ≤ l1 ∧ l1 ≤ 255 ∧
      payload.length = (l0 * 256 + l1).toNat ∧ ValidOptTlvBytes rest := by
  cases h with
  | cons hc0a hc0b hc1a hc1b hl0a hl0b hl1a hl1b hlen hr =>
    exact ⟨_, _, _, _, _, rfl, hc0a, hc0b, hc1a, hc1b, hl0a, hl0b, hl1a, hl1b, hlen, hr⟩

private theorem dns_txt_loop_iff_valid_txt :
    ∀ (m : Nat) (buf : List Int) (pos rem : Int) (hrem : rem ≥ 0),
      0 ≤ pos → pos + (m : Int) ≤ aU8VecLenTyped buf → (m : Int) ≤ rem →
      (dns_checked_dns_txt_loop_typed buf pos (pos + (m : Int)) rem hrem = true ↔
        ValidTxtStream (dnsU8Slice buf pos m)) := by
  intro m
  induction m using Nat.strongRecOn with
  | ind m ih =>
    intro buf pos rem hrem hpos hfit hmr
    by_cases hm0 : m = 0
    · subst hm0
      simp only [show pos + ((0 : Nat) : Int) = pos by omega, dnsU8Slice]
      rw [dns_checked_dns_txt_loop_typed]; simp only [↓reduceDIte]
      exact ⟨fun _ => ValidTxtStream.nil, fun _ => trivial⟩
    · have hmpos : 0 < m := Nat.pos_of_ne_zero hm0
      rw [dns_checked_dns_txt_loop_typed]
      have hoob : ((decide (pos < 0) || decide (pos > pos + (m : Int))) || decide (pos ≥ aU8VecLenTyped buf)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show ¬ (pos = pos + (m : Int)) by omega, show ¬ (rem ≤ 0) by omega, hoob, Bool.false_eq_true, ↓reduceDIte]
      have hgb := dns_get_bounds buf pos
      have hhead := dns_get_eq_slice_head buf pos hpos (by omega)
      have hsl : dnsU8Slice buf pos m = dns_checked_get_u8_typed buf pos :: dnsU8Slice buf (pos + 1) (m - 1) := by
        cases m with
        | zero => omega
        | succ k => simp only [dnsU8Slice, Nat.add_sub_cancel, hhead]
      by_cases hsp : codec_emit_check_lit_span_typed (pos + (m : Int)) (pos + 1) (dns_checked_get_u8_typed buf pos) = true
      · simp only [hsp, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hs := (check_lit_span_iff _ _ _).1 hsp
        generalize hslen : dns_checked_get_u8_typed buf pos = slen at hgb hsl hs ⊢
        have hrem_n : m - 1 - slen.toNat < m := by omega
        have hend : pos + (m : Int) = (pos + 1 + slen) + ((m - 1 - slen.toNat : Nat) : Int) := by omega
        have hih := ih (m - 1 - slen.toNat) hrem_n buf (pos + 1 + slen) (rem - 1) (by omega) (by omega) (by omega) (by omega)
        rw [← hend] at hih
        have hsp_sl : dnsU8Slice buf (pos + 1) (m - 1) =
            dnsU8Slice buf (pos + 1) slen.toNat ++ dnsU8Slice buf (pos + 1 + slen) (m - 1 - slen.toNat) := by
          have hadd : slen.toNat + (m - 1 - slen.toNat) = m - 1 := by omega
          conv => lhs; rw [← hadd]
          rw [dnsU8Slice_split buf (pos + 1) slen.toNat (m - 1 - slen.toNat)]
          rw [show pos + 1 + (slen.toNat : Int) = pos + 1 + slen by omega]
        refine hih.trans ⟨fun hr => ?_, fun hv => ?_⟩
        · rw [hsl, hsp_sl]
          exact ValidTxtStream.cons hgb.1 hgb.2 (dnsU8Slice_length _ _ _) hr
        · rw [hsl, hsp_sl] at hv
          have ⟨_, _, _, hdr⟩ := valid_txt_inv hv
          have hdl := List.drop_left (l₁ := dnsU8Slice buf (pos + 1) slen.toNat) (l₂ := dnsU8Slice buf (pos + 1 + slen) (m - 1 - slen.toNat))
          rw [dnsU8Slice_length] at hdl
          rw [hdl] at hdr
          exact hdr
      · have hsf : codec_emit_check_lit_span_typed (pos + (m : Int)) (pos + 1) (dns_checked_get_u8_typed buf pos) = false :=
          Bool.eq_false_iff.2 hsp
        simp only [hsf, Bool.not_false, ↓reduceDIte]
        refine ⟨fun hf => Bool.noConfusion hf, fun hv => ?_⟩
        rw [hsl] at hv
        have ⟨_, _, hle, _⟩ := valid_txt_inv hv
        rw [dnsU8Slice_length] at hle
        exact False.elim (hsp ((check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, hgb.1, by omega⟩))

private theorem dns_opt_tlvs_loop_iff_valid :
    ∀ (m : Nat) (buf : List Int) (pos cnt rem : Int) (hrem : rem ≥ 0),
      0 ≤ pos → 0 ≤ cnt → pos + (m : Int) ≤ aU8VecLenTyped buf → (m : Int) ≤ rem →
      (dns_checked_dns_opt_tlvs_loop_typed buf pos (pos + (m : Int)) cnt rem hrem ≥ 0 ↔
        ValidOptTlvBytes (dnsU8Slice buf pos m)) := by
  intro m
  induction m using Nat.strongRecOn with
  | ind m ih =>
    intro buf pos cnt rem hrem hpos hcnt hfit hmr
    by_cases hm0 : m = 0
    · subst hm0
      simp only [show pos + ((0 : Nat) : Int) = pos by omega, dnsU8Slice]
      rw [dns_checked_dns_opt_tlvs_loop_typed]; simp only [↓reduceDIte]
      exact ⟨fun _ => ValidOptTlvBytes.nil, fun _ => hcnt⟩
    · have hmpos : 0 < m := Nat.pos_of_ne_zero hm0
      rw [dns_checked_dns_opt_tlvs_loop_typed]
      simp only [show ¬ (pos = pos + (m : Int)) by omega, show ¬ (rem ≤ 0) by omega, ↓reduceDIte]
      by_cases hsp4 : codec_emit_check_lit_span_typed (pos + (m : Int)) pos 4 = true
      · have hs4 := (check_lit_span_iff _ _ _).1 hsp4
        simp only [show ¬ (pos > pos + (m : Int)) by omega, hsp4, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        have hc0b := dns_get_bounds buf pos
        have hc1b := dns_get_bounds buf (pos + 1)
        have hl0b := dns_get_bounds buf (pos + 2)
        have hl1b := dns_get_bounds buf (pos + 3)
        have hu16 : dns_checked_get_u16be_typed buf (pos + 2) =
            dns_checked_get_u8_typed buf (pos + 2) * 256 + dns_checked_get_u8_typed buf (pos + 3) := by
          unfold dns_checked_get_u16be_typed
          have hok : (((decide (pos + 2 ≥ 0) && decide (pos + 2 < aU8VecLenTyped buf)) &&
                       decide (pos + 3 ≥ 0)) && decide (pos + 3 < aU8VecLenTyped buf)) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
          simp only [show pos + 2 + 1 = pos + 3 by omega, hok, ↓reduceDIte,
                     dns_get_eq buf (pos + 2) (by omega) (by omega), dns_get_eq buf (pos + 3) (by omega) (by omega)]
        have hsl4 : dnsU8Slice buf pos m =
            dns_checked_get_u8_typed buf pos ::
            dns_checked_get_u8_typed buf (pos + 1) ::
            dns_checked_get_u8_typed buf (pos + 2) ::
            dns_checked_get_u8_typed buf (pos + 3) ::
            dnsU8Slice buf (pos + 4) (m - 4) := by
          rcases m with _ | _ | _ | _ | k <;> try omega
          simp only [dnsU8Slice, show k + 1 + 1 + 1 + 1 - 4 = k by omega,
                     show pos + 1 + 1 = pos + 2 by omega, show pos + 2 + 1 = pos + 3 by omega, show pos + 3 + 1 = pos + 4 by omega,
                     dns_get_eq_slice_head buf pos (by omega) (by omega),
                     dns_get_eq_slice_head buf (pos + 1) (by omega) (by omega),
                     dns_get_eq_slice_head buf (pos + 2) (by omega) (by omega),
                     dns_get_eq_slice_head buf (pos + 3) (by omega) (by omega)]
        by_cases hspd : codec_emit_check_lit_span_typed (pos + (m : Int)) (pos + 4) (dns_checked_get_u16be_typed buf (pos + 2)) = true
        · simp only [hspd, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          have hsd := (check_lit_span_iff _ _ _).1 hspd
          generalize holen : dns_checked_get_u16be_typed buf (pos + 2) = olen at hu16 hsd ⊢
          have hrem_n : m - 4 - olen.toNat < m := by omega
          have hend : pos + (m : Int) = (pos + 4 + olen) + ((m - 4 - olen.toNat : Nat) : Int) := by omega
          have hih := ih (m - 4 - olen.toNat) hrem_n buf (pos + 4 + olen) (cnt + 1) (rem - 1) (by omega) (by omega) (by omega) (by omega) (by omega)
          rw [← hend] at hih
          have hsp_sl : dnsU8Slice buf (pos + 4) (m - 4) =
              dnsU8Slice buf (pos + 4) olen.toNat ++ dnsU8Slice buf (pos + 4 + olen) (m - 4 - olen.toNat) := by
            have hadd : olen.toNat + (m - 4 - olen.toNat) = m - 4 := by omega
            conv => lhs; rw [← hadd]
            rw [dnsU8Slice_split buf (pos + 4) olen.toNat (m - 4 - olen.toNat)]
            rw [show pos + 4 + (olen.toNat : Int) = pos + 4 + olen by omega]
          refine hih.trans ⟨fun hr => ?_, fun hv => ?_⟩
          · rw [hsl4, hsp_sl]
            exact ValidOptTlvBytes.cons hc0b.1 hc0b.2 hc1b.1 hc1b.2 hl0b.1 hl0b.2 hl1b.1 hl1b.2
              (by rw [dnsU8Slice_length, hu16]) hr
          · rw [hsl4, hsp_sl] at hv
            have ⟨c1, l0, l1, pay, rest, heq, _, _, _, _, _, _, _, _, hplen, hr⟩ := valid_opt_inv hv
            injection heq with hc1 heq1; injection heq1 with hl0 heq2; injection heq2 with hl1 heq3
            subst hc1 hl0 hl1
            have hlen_eq : (dnsU8Slice buf (pos + 4) olen.toNat).length = pay.length := by
              rw [dnsU8Slice_length, hplen, hu16]
            have hrest_eq : dnsU8Slice buf (pos + 4 + olen) (m - 4 - olen.toNat) = rest := by
              have hd := congrArg (List.drop pay.length) heq3
              rw [← hlen_eq, List.drop_left, hlen_eq, List.drop_left] at hd
              exact hd
            rw [hrest_eq]; exact hr
        · have hsdf : codec_emit_check_lit_span_typed (pos + (m : Int)) (pos + 4) (dns_checked_get_u16be_typed buf (pos + 2)) = false :=
            Bool.eq_false_iff.2 hspd
          simp only [hsdf, Bool.not_false, ↓reduceDIte]
          refine ⟨fun h => by omega, fun hv => ?_⟩
          rw [hsl4] at hv
          have ⟨c1, l0, l1, pay, rest, heq, _, _, _, _, _, _, _, _, hplen, _⟩ := valid_opt_inv hv
          injection heq with hc1 heq1; injection heq1 with hl0 heq2; injection heq2 with hl1 heq3
          subst hc1 hl0 hl1
          have hlen_le : pay.length ≤ (dnsU8Slice buf (pos + 4) (m - 4)).length := by
            rw [heq3, List.length_append]; omega
          rw [dnsU8Slice_length, hplen, ← hu16] at hlen_le
          exact False.elim (hspd ((check_lit_span_iff _ _ _).2 ⟨by omega, by omega, by omega, by omega, by omega⟩))
      · have hsf4 : codec_emit_check_lit_span_typed (pos + (m : Int)) pos 4 = false := Bool.eq_false_iff.2 hsp4
        simp only [show ¬ (pos > pos + (m : Int)) by omega, hsf4, Bool.not_false, ↓reduceDIte]
        refine ⟨fun h => by omega, fun hv => ?_⟩
        have hm4 : m < 4 := Classical.byContradiction fun hge =>
          hsp4 ((check_lit_span_iff _ _ _).2 ⟨by omega, hpos, by omega, by omega, by omega⟩)
        rcases m with _ | _ | _ | _ | k
        · omega
        · simp only [dnsU8Slice] at hv; have ⟨_, _, _, _, _, heq, _⟩ := valid_opt_inv hv; cases heq
        · simp only [dnsU8Slice] at hv; have ⟨_, _, _, _, _, heq, _⟩ := valid_opt_inv hv; injection heq with _ h2; cases h2
        · simp only [dnsU8Slice] at hv; have ⟨_, _, _, _, _, heq, _⟩ := valid_opt_inv hv; injection heq with _ h2; injection h2 with _ h3; cases h3
        · omega

private theorem st_mark_vis_preserves_neg (st : List Int) (off ep idx : Int)
    (hidx : 8 ≤ idx ∧ idx < aI32VecLenTyped st) (hneg : aI32VecRefTyped st idx < 0) :
    aI32VecRefTyped (dns_checked_st_mark_vis_typed st off ep) idx < 0 := by
  unfold dns_checked_st_mark_vis_typed
  dsimp only; split
  · rename_i hc; simp only [Bool.and_eq_true, decide_eq_true_eq] at hc
    by_cases heq : idx = 8 + off
    · subst heq
      have hr : -2147483648 ≤ -1 - ep ∧ -1 - ep ≤ 2147483647 := by omega
      simp only [hneg, ↓reduceDIte]
      rw [i32Ref_set_same st (8 + off) (-1 - ep) (by omega) hidx.2 hr.1 hr.2]; omega
    · rw [i32Ref_set_ne st (8 + off) idx _ (by omega) (by omega) heq]; exact hneg
  · exact hneg

private theorem st_step_hop_preserves_neg (st : List Int) (hops ep p0 p1 cur idx : Int)
    (hidx : 8 ≤ idx ∧ idx < aI32VecLenTyped st) (hneg : aI32VecRefTyped st idx < 0) :
    aI32VecRefTyped (dns_checked_st_step_hop_typed st hops ep p0 p1 cur) idx < 0 := by
  have hmv_len : ∀ (s : List Int) (o e : Int), aI32VecLenTyped (dns_checked_st_mark_vis_typed s o e) = aI32VecLenTyped s := by
    intro s o e; unfold dns_checked_st_mark_vis_typed; dsimp only; split; · exact i32Len_set _ _ _
    · rfl
  have hss_len : ∀ (s : List Int) (i v : Int), aI32VecLenTyped (dns_checked_st_set_typed s i v) = aI32VecLenTyped s := by
    intro s i v; unfold dns_checked_st_set_typed; split; · exact i32Len_set _ _ _
    · rfl
  have hss_neg : ∀ (s : List Int) (v : Int), 8 ≤ idx → idx < aI32VecLenTyped s → aI32VecRefTyped s idx < 0 →
      aI32VecRefTyped (dns_checked_st_set_typed s 4 v) idx < 0 := by
    intro s v h8 hlt hn; unfold dns_checked_st_set_typed; split
    · rw [i32Ref_set_ne s 4 idx v (by omega) (by omega) (by omega)]; exact hn
    · exact hn
  unfold dns_checked_st_step_hop_typed
  split; · exact hneg
  split
  · apply st_mark_vis_preserves_neg _ _ _ _ ⟨hidx.1, by rw [hmv_len, hmv_len, hss_len]; exact hidx.2⟩
    apply st_mark_vis_preserves_neg _ _ _ _ ⟨hidx.1, by rw [hmv_len, hss_len]; exact hidx.2⟩
    apply st_mark_vis_preserves_neg _ _ _ _ ⟨hidx.1, by rw [hss_len]; exact hidx.2⟩
    exact hss_neg st _ hidx.1 hidx.2 hneg
  · exact st_mark_vis_preserves_neg st cur ep idx hidx hneg

private theorem st_ret_name_preserves_ge8 (st : List Int) (wl nx err idx : Int) (hidx : 8 ≤ idx) :
    aI32VecRefTyped (dns_checked_st_ret_name_typed st wl nx err) idx = aI32VecRefTyped st idx := by
  unfold dns_checked_st_ret_name_typed; split
  · rw [i32Ref_set_ne _ 3 idx _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 1 idx _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 0 idx _ (by omega) (by omega) (by omega)]
  · rfl

private theorem st_ret_rdata_preserves_ge8 (st : List Int) (rnb err idx : Int) (hidx : 8 ≤ idx) :
    aI32VecRefTyped (dns_checked_st_ret_rdata_typed st rnb err) idx = aI32VecRefTyped st idx := by
  unfold dns_checked_st_ret_rdata_typed; split
  · rw [i32Ref_set_ne _ 3 idx _ (by omega) (by omega) (by omega),
        i32Ref_set_ne _ 7 idx _ (by omega) (by omega) (by omega)]
  · rfl

private theorem mark_lbl_cell_preserves_neg (st : List Int) (cur idx : Int) (jumped mlbl : Bool)
    (hidx : 8 ≤ idx ∧ idx < aI32VecLenTyped st) (hneg : aI32VecRefTyped st idx < 0) :
    aI32VecRefTyped
      (if _ : ((((((!jumped) && mlbl) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped st)) = true)
       then (let cell := aI32VecRefTyped st (8 + cur)
             if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped st (8 + cur) (-1 - cell) else st)
       else st) idx < 0 := by
  split
  · rename_i hc; simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; dsimp only; split
    · rename_i hcell; simp only [Bool.and_eq_true, decide_eq_true_eq] at hcell
      by_cases heq : idx = 8 + cur
      · subst heq; omega
      · rw [i32Ref_set_ne st (8 + cur) idx _ (by omega) (by omega) heq]; exact hneg
    · exact hneg
  · exact hneg

private theorem mark_lbl_cell_sets_neg (st : List Int) (cur : Int)
    (hc0 : 0 ≤ cur) (hc1 : cur < 16384) (hlt : 8 + cur < aI32VecLenTyped st) :
    aI32VecRefTyped
      (if _ : ((((((!false) && true) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped st)) = true)
       then (let cell := aI32VecRefTyped st (8 + cur)
             if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped st (8 + cur) (-1 - cell) else st)
       else st) (8 + cur) < 0 := by
  have hcond : ((((((!false) && true) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped st)) = true) := by
    simp only [Bool.not_false, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]; omega
  simp only [hcond, ↓reduceDIte]
  have hcb := i32Ref_bounds st (8 + cur)
  by_cases hge : aI32VecRefTyped st (8 + cur) ≥ 0
  · have hc2 : (decide (aI32VecRefTyped st (8 + cur) ≥ 0) && decide (aI32VecRefTyped st (8 + cur) ≤ 2147483647)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; exact ⟨hge, hcb.2⟩
    simp only [hc2, ↓reduceDIte]
    rw [i32Ref_set_same st (8 + cur) (-1 - aI32VecRefTyped st (8 + cur)) (by omega) hlt (by omega) (by omega)]; omega
  · have hc2 : (decide (aI32VecRefTyped st (8 + cur) ≥ 0) && decide (aI32VecRefTyped st (8 + cur) ≤ 2147483647)) = false := by
      simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; exact Or.inl hge
    simp only [hc2, Bool.false_eq_true, ↓reduceDIte]; omega

private theorem read_name_msg_loop_preserves_neg (buf : List Int) (limit mlen mhops : Int) (aptr afwd mlbl : Bool) :
    ∀ (k : Nat) (cur : Int) (jumped : Bool) (rnext wlen hops p0 p1 ep idx : Int) (st : List Int),
      8 ≤ idx → idx < aI32VecLenTyped st → aI32VecRefTyped st idx < 0 →
      aI32VecRefTyped (dns_checked_dns_read_name_msg_loop_typed buf cur limit mlen jumped rnext wlen hops mhops aptr afwd mlbl p0 p1 ep st (k : Int) (by omega)) idx < 0 := by
  intro k; induction k with
  | zero =>
    intro cur jumped rnext wlen hops p0 p1 ep idx st h8 _ hn
    rw [dns_checked_dns_read_name_msg_loop_typed]; simp only [show ((0 : Nat) : Int) ≤ 0 by decide, ↓reduceDIte]
    rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]; exact hn
  | succ k ih =>
    intro cur jumped rnext wlen hops p0 p1 ep idx st h8 hlt hn
    have hmk_len : ∀ (s : List Int),
        aI32VecLenTyped (if _ : ((((((!jumped) && mlbl) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped s)) = true)
          then (let cell := aI32VecRefTyped s (8 + cur)
                if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped s (8 + cur) (-1 - cell) else s)
          else s) = aI32VecLenTyped s := by
      intro s; split
      · dsimp only; split
        · exact i32Len_set _ _ _
        · rfl
      · rfl
    rw [dns_checked_dns_read_name_msg_loop_typed]
    simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
    generalize hbe : (if _ : jumped = true then mlen else limit) = bound
    by_cases hoob : ((decide (cur < 0) || decide (cur ≥ bound)) || decide (cur ≥ aU8VecLenTyped buf)) = true
    · simp only [hoob, ↓reduceDIte]; rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]; exact hn
    · simp only [hoob, Bool.false_eq_true, ↓reduceDIte]
      by_cases hb0 : aU8VecRefTyped buf cur = 0
      · simp only [hb0, ↓reduceDIte]; rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]
        exact mark_lbl_cell_preserves_neg st cur idx jumped mlbl ⟨h8, hlt⟩ hn
      · simp only [hb0, ↓reduceDIte]
        by_cases hb64 : aU8VecRefTyped buf cur < 64
        · simp only [hb64, ↓reduceDIte]
          by_cases hcn : cur + 1 + aU8VecRefTyped buf cur > bound
          · simp only [hcn, ↓reduceDIte]; rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]; exact hn
          · simp only [hcn, ↓reduceDIte]
            by_cases hnw : wlen + (1 + aU8VecRefTyped buf cur) > 254
            · simp only [hnw, ↓reduceDIte]; rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]; exact hn
            · simp only [hnw, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              exact ih _ jumped rnext _ hops p0 p1 ep idx _ h8 (by rw [hmk_len]; exact hlt)
                (mark_lbl_cell_preserves_neg st cur idx jumped mlbl ⟨h8, hlt⟩ hn)
        · simp only [hb64, ↓reduceDIte]
          by_cases hb192 : aU8VecRefTyped buf cur ≥ 192
          · simp only [hb192, ↓reduceDIte]
            by_cases hptr : dns_checked_dns_ptr_check_msg_typed buf cur bound mlen (aU8VecRefTyped buf cur) hops mhops aptr afwd p0 p1 ep st < 0
            · simp only [hptr, ↓reduceDIte]; rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]; exact hn
            · simp only [hptr, ↓reduceDIte, show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
              let st0 := if _ : ((((((!jumped) && mlbl) && decide (cur < 16384)) && decide (8 + cur ≥ 0)) && decide (8 + cur < aI32VecLenTyped st)) = true)
                then (let cell := aI32VecRefTyped st (8 + cur)
                      if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped st (8 + cur) (-1 - cell) else st)
                else st
              have hneg0 : aI32VecRefTyped st0 idx < 0 := mark_lbl_cell_preserves_neg st cur idx jumped mlbl ⟨h8, hlt⟩ hn
              have hlt0 : idx < aI32VecLenTyped st0 := by dsimp only [st0]; rw [hmk_len]; exact hlt
              apply ih _ true _ wlen (hops + 1) _ _ _ idx _ h8
              · split; · exact hlt0
                · rw [st_step_hop_len]; exact hlt0
              · split; · exact hneg0
                · exact st_step_hop_preserves_neg st0 hops ep p0 p1 cur idx ⟨h8, hlt0⟩ hneg0
          · simp only [hb192, ↓reduceDIte]; rw [st_ret_name_preserves_ge8 _ _ _ _ _ h8]; exact hn

private theorem read_name_msg_marks_start (buf st : List Int) (pos limit mlen mhops : Int) (aptr afwd : Bool)
    (hst : 8 ≤ aI32VecLenTyped st) (hp0 : 0 ≤ pos) (hp16 : pos < 16384) (hlt : 8 + pos < aI32VecLenTyped st) :
    let s := dns_checked_dns_read_name_msg_typed buf pos limit mlen mhops aptr afwd true st
    aI32VecRefTyped s 3 = 0 → aI32VecRefTyped s (8 + pos) < 0 := by
  dsimp only; unfold dns_checked_dns_read_name_msg_typed
  by_cases hc : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (pos < 0)) ||
                   decide (limit < 0)) || decide (pos > limit)) || decide (limit > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = true
  · simp only [hc, ↓reduceDIte]
    have hp := st_ret_name_props st 0 (-1) (-1) hst (by omega) (by omega) (by omega)
    intro h; rw [hp.2.2.2] at h; omega
  · simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hc
    rw [dns_checked_dns_read_name_msg_loop_typed]
    simp only [show ¬ (129 + mhops ≤ 0) by omega, ↓reduceDIte]
    by_cases hoob : ((decide (pos < 0) || decide (pos ≥ limit)) || decide (pos ≥ aU8VecLenTyped buf)) = true
    · simp only [Bool.false_eq_true, ↓reduceDIte, hoob]
      have hp := st_ret_name_props st 0 (-1) (-1) hst (by omega) (by omega) (by omega)
      intro h; rw [hp.2.2.2] at h; omega
    · simp only [Bool.false_eq_true, ↓reduceDIte, hoob]
      have hmk_len : aI32VecLenTyped
          (if _ : ((((((!false) && true) && decide (pos < 16384)) && decide (8 + pos ≥ 0)) && decide (8 + pos < aI32VecLenTyped st)) = true)
           then (let cell := aI32VecRefTyped st (8 + pos)
                 if _ : ((decide (cell ≥ 0) && decide (cell ≤ 2147483647)) = true) then aI32VecSetTyped st (8 + pos) (-1 - cell) else st)
           else st) = aI32VecLenTyped st := by
        split
        · dsimp only; split
          · exact i32Len_set _ _ _
          · rfl
        · rfl
      have hmk_neg := mark_lbl_cell_sets_neg st pos hp0 hp16 hlt
      by_cases hb0 : aU8VecRefTyped buf pos = 0
      · simp only [hb0, ↓reduceDIte]; intro _
        rw [st_ret_name_preserves_ge8 _ _ _ _ _ (by omega)]; exact hmk_neg
      · simp only [hb0, ↓reduceDIte]
        by_cases hb64 : aU8VecRefTyped buf pos < 64
        · simp only [hb64, ↓reduceDIte]
          by_cases hcn : pos + 1 + aU8VecRefTyped buf pos > limit
          · simp only [hcn, ↓reduceDIte]
            have hp := st_ret_name_props st 0 (-1) (-1) hst (by omega) (by omega) (by omega)
            intro h; rw [hp.2.2.2] at h; omega
          · simp only [hcn, ↓reduceDIte]
            by_cases hnw : 0 + (1 + aU8VecRefTyped buf pos) > 254
            · simp only [hnw, ↓reduceDIte]
              have hp := st_ret_name_props st 0 (-1) (-7) hst (by omega) (by omega) (by omega)
              intro h; rw [hp.2.2.2] at h; omega
            · simp only [hnw, ↓reduceDIte]; intro _
              have hpr := read_name_msg_loop_preserves_neg buf limit mlen mhops aptr afwd true
                (129 + mhops - 1).toNat (pos + 1 + aU8VecRefTyped buf pos) false pos (0 + (1 + aU8VecRefTyped buf pos)) 0 (-1) (-1) 0 (8 + pos) _
                (by omega) (by rw [hmk_len]; exact hlt) hmk_neg
              simp only [show ((129 + mhops - 1).toNat : Int) = 129 + mhops - 1 by omega] at hpr
              exact hpr
        · simp only [hb64, ↓reduceDIte]
          by_cases hb192 : aU8VecRefTyped buf pos ≥ 192
          · simp only [hb192, ↓reduceDIte]
            have hpb := dns_ptr_msg_bounds buf st pos limit mlen (aU8VecRefTyped buf pos) 0 mhops (-1) (-1) 0 aptr afwd ⟨hb192, (u8Ref_bounds buf pos).2⟩
            by_cases hptr : dns_checked_dns_ptr_check_msg_typed buf pos limit mlen (aU8VecRefTyped buf pos) 0 mhops aptr afwd (-1) (-1) 0 st < 0
            · simp only [hptr, ↓reduceDIte]
              have hp := st_ret_name_props st 0 (-1) _ hst (by omega) (by omega) ⟨hpb.1, by omega⟩
              intro h; rw [hp.2.2.2] at h; omega
            · simp only [hptr, ↓reduceDIte, show (0 : Int) < 2 by decide, show ¬ ((0 : Int) = 1) by decide]; intro _
              have hpr := read_name_msg_loop_preserves_neg buf limit mlen mhops aptr afwd true
                (129 + mhops - 1).toNat (dns_checked_dns_ptr_check_msg_typed buf pos limit mlen (aU8VecRefTyped buf pos) 0 mhops aptr afwd (-1) (-1) 0 st)
                true (pos + 2) 0 (0 + 1) pos (-1) 0 (8 + pos) _
                (by omega) (by rw [hmk_len]; exact hlt) hmk_neg
              simp only [show ((129 + mhops - 1).toNat : Int) = 129 + mhops - 1 by omega] at hpr
              exact hpr
          · simp only [hb192, ↓reduceDIte]
            have hp := st_ret_name_props st 0 (-1) (-2) hst (by omega) (by omega) (by omega)
            intro h; rw [hp.2.2.2] at h; omega

/-- Universal packet-level specification on the actual extracted `scan_rdata_msg` and `scan_one_rr_body`
    for `A` (1), `AAAA` (28), `TXT` (16), and `OPT` (41): exact iff equivalences against independent
    RFC 1035 TXT and RFC 6891 OPT TLV grammars (rejecting all TXT records or accepting invalid records
    both fail Lean proof checking). -/
theorem dns_scan_rdata_msg_txt_opt_a_aaaa_iff (buf st : List Int) (pos p1 nl rstart rend rpos rdl endv mlen mhops oc : Int)
    (afwd aopt : Bool) (hst : 8 ≤ aI32VecLenTyped st)
    (hr : 0 ≤ rstart ∧ rstart ≤ rend ∧ rend ≤ mlen ∧ mlen ≤ aU8VecLenTyped buf)
    (hopt_b : 0 ≤ rpos ∧ 0 ≤ rdl ∧ rpos + rdl ≤ aU8VecLenTyped buf) :
    (aI32VecRefTyped (dns_checked_scan_rdata_msg_typed buf 1 rstart rend mlen mhops afwd st) 3 = 0 ↔ rend - rstart = 4) ∧
    (aI32VecRefTyped (dns_checked_scan_one_rr_body_typed buf pos p1 nl 1 rpos rdl endv mhops afwd aopt oc st) 3 = 0 ↔ rdl = 4) ∧
    (aI32VecRefTyped (dns_checked_scan_rdata_msg_typed buf 28 rstart rend mlen mhops afwd st) 3 = 0 ↔ rend - rstart = 16) ∧
    (aI32VecRefTyped (dns_checked_scan_one_rr_body_typed buf pos p1 nl 28 rpos rdl endv mhops afwd aopt oc st) 3 = 0 ↔ rdl = 16) ∧
    (aI32VecRefTyped (dns_checked_scan_rdata_msg_typed buf 16 rstart rend mlen mhops afwd st) 3 = 0 ↔
      rstart < rend ∧ ValidTxtStream (dnsU8Slice buf rstart (rend - rstart).toNat)) ∧
    (aI32VecRefTyped (dns_checked_scan_one_rr_body_typed buf pos p1 nl 41 rpos rdl endv mhops afwd aopt oc st) 3 = 0 ↔
      aopt = true ∧ oc ≤ 0 ∧ nl = 1 ∧ dns_checked_get_u8_typed buf pos = 0 ∧ p1 = pos + 1 ∧
      rdl ≤ 65535 ∧ ValidOptTlvBytes (dnsU8Slice buf rpos rdl.toNat)) := by
  have hc : ((((decide (rstart < 0) || decide (rend < 0)) || decide (rstart > rend)) ||
              decide (rend > mlen)) || decide (mlen > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
  · unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    by_cases h4 : rend - rstart = 4
    · simp only [h4, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 0 hst (by omega) (by omega)).2.2]; exact ⟨fun _ => trivial, fun _ => rfl⟩
    · simp only [h4, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2]; exact ⟨fun h => by omega, fun h => False.elim h⟩
  · unfold dns_checked_scan_one_rr_body_typed
    simp only [↓reduceDIte]
    by_cases h4 : rdl = 4
    · simp only [h4, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 0 hst (by omega) (by omega)).2.2]; exact ⟨fun _ => trivial, fun _ => rfl⟩
    · simp only [h4, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2]; exact ⟨fun h => by omega, fun h => False.elim h⟩
  · unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((28 : Int) = 1) by decide, ↓reduceDIte]
    by_cases h16 : rend - rstart = 16
    · simp only [h16, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 0 hst (by omega) (by omega)).2.2]; exact ⟨fun _ => trivial, fun _ => rfl⟩
    · simp only [h16, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2]; exact ⟨fun h => by omega, fun h => False.elim h⟩
  · unfold dns_checked_scan_one_rr_body_typed
    simp only [show ¬ ((28 : Int) = 1) by decide, ↓reduceDIte]
    by_cases h16 : rdl = 16
    · simp only [h16, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 0 hst (by omega) (by omega)).2.2]; exact ⟨fun _ => trivial, fun _ => rfl⟩
    · simp only [h16, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2]; exact ⟨fun h => by omega, fun h => False.elim h⟩
  · unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((16 : Int) = 1) by decide, show ¬ ((16 : Int) = 28) by decide, ↓reduceDIte]
    have htxt : dns_checked_dns_validate_txt_rdata_typed buf rstart rend = true ↔
        rstart < rend ∧ ValidTxtStream (dnsU8Slice buf rstart (rend - rstart).toNat) := by
      unfold dns_checked_dns_validate_txt_rdata_typed
      by_cases hlt : rstart < rend
      · have hb : (((decide (rstart < 0) || decide (rend < 0)) || decide (rstart ≥ rend)) || decide (rend > aU8VecLenTyped buf)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hb, Bool.false_eq_true, ↓reduceDIte]
        have heq : rstart + ((rend - rstart).toNat : Int) = rend := by omega
        have hiff := dns_txt_loop_iff_valid_txt (rend - rstart).toNat buf rstart (rend - rstart) (by omega) hr.1 (by omega) (by omega)
        rw [heq] at hiff
        exact hiff.trans ⟨fun hv => ⟨hlt, hv⟩, fun ⟨_, hv⟩ => hv⟩
      · have hb : (((decide (rstart < 0) || decide (rend < 0)) || decide (rstart ≥ rend)) || decide (rend > aU8VecLenTyped buf)) = true := by
          simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
        simp only [hb, ↓reduceDIte]; exact ⟨fun hf => Bool.noConfusion hf, fun ⟨h, _⟩ => False.elim (hlt h)⟩
    by_cases hv : dns_checked_dns_validate_txt_rdata_typed buf rstart rend = true
    · simp only [hv, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 0 hst (by omega) (by omega)).2.2]
      exact ⟨fun _ => htxt.1 hv, fun _ => rfl⟩
    · simp only [hv, Bool.false_eq_true, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2]
      exact ⟨fun h => by omega, fun h => False.elim (hv (htxt.2 h))⟩
  · unfold dns_checked_scan_one_rr_body_typed
    simp only [show ¬ ((41 : Int) = 1) by decide, show ¬ ((41 : Int) = 28) by decide, ↓reduceDIte]
    by_cases ha : aopt = true
    · subst ha; simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      by_cases hoc : oc > 0
      · simp only [hoc, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-11) hst (by omega) (by omega)).2.2]; omega
      · simp only [hoc, ↓reduceDIte]
        by_cases hown : nl = 1 ∧ dns_checked_get_u8_typed buf pos = 0 ∧ p1 = pos + 1
        · have hc_own : (if _ : nl = 1 then if _ : dns_checked_get_u8_typed buf pos = 0 then decide (p1 = pos + 1) else false else false) = true := by
            simp only [hown.1, hown.2.1, hown.2.2, decide_true, ↓reduceDIte]
          simp only [hc_own, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
          by_cases h65 : rdl ≤ 65535
          · have hrb : (decide (rdl < 0) || decide (rdl > 65535)) = false := by
              simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
            simp only [hrb, Bool.false_eq_true, ↓reduceDIte]
            have heq : rpos + (rdl.toNat : Int) = rpos + rdl := by omega
            have hiff := dns_opt_tlvs_loop_iff_valid rdl.toNat buf rpos 0 rdl (by omega) hopt_b.1 (by omega) (by omega) (by omega)
            rw [heq] at hiff
            by_cases htlv : dns_checked_dns_opt_tlvs_loop_typed buf rpos (rpos + rdl) 0 rdl (by omega) < 0
            · simp only [htlv, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-9) hst (by omega) (by omega)).2.2]
              exact ⟨fun h => by omega, fun ⟨_, _, _, _, _, _, hv⟩ => by have := hiff.2 hv; omega⟩
            · simp only [htlv, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 0 hst (by omega) (by omega)).2.2]
              exact ⟨fun _ => ⟨trivial, by omega, hown.1, hown.2.1, hown.2.2, h65, hiff.1 (by omega)⟩, fun _ => rfl⟩
          · have hrb : (decide (rdl < 0) || decide (rdl > 65535)) = true := by
              simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
            simp only [hrb, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-8) hst (by omega) (by omega)).2.2]; omega
        · have hc_own : (if _ : nl = 1 then if _ : dns_checked_get_u8_typed buf pos = 0 then decide (p1 = pos + 1) else false else false) = false := by
            by_cases h1 : nl = 1
            · by_cases h2 : dns_checked_get_u8_typed buf pos = 0
              · simp only [h1, h2, ↓reduceDIte, decide_eq_false_iff_not]; intro h3; exact hown ⟨h1, h2, h3⟩
              · simp only [h1, h2, ↓reduceDIte]
            · simp only [h1, ↓reduceDIte]
          simp only [hc_own, Bool.not_false, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-12) hst (by omega) (by omega)).2.2]
          exact ⟨fun h => by omega, fun ⟨_, _, h1, h2, h3, _, _⟩ => False.elim (hown ⟨h1, h2, h3⟩)⟩
    · have haf : aopt = false := Bool.eq_false_iff.2 ha
      subst haf; simp only [Bool.not_false, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-10) hst (by omega) (by omega)).2.2]
      exact ⟨fun h => by omega, fun ⟨ht, _⟩ => Bool.noConfusion ht⟩

/-- Universal RFC 4034 Section 4.1.2 NSEC Type Bit Maps framing equivalence:
    (1) `dns_scan_nsec_bitmaps_loop` returns `0` iff the slice satisfies the independent `ValidNsecBitmaps`
        grammar (non-empty, strictly increasing window numbers, `1 <= blen <= 32`, exact bounds, non-zero tail octet);
    (2) packet-level `scan_rdata_msg` on `NSEC(47)` succeeds iff the bytes after the Next Domain Name satisfy
        `ValidNsecBitmaps`;
    (3) both `dns_validate_rdata` and `scan_rdata_msg` reject empty NSEC Type Bit Maps with `-15`. -/
theorem dns_nsec_bitmaps_iff_rfc4034 :
    (∀ (buf : List Int) (cur rdend : Int) (_ : 0 ≤ cur) (hcr : cur ≤ rdend) (_ : rdend ≤ aU8VecLenTyped buf),
      (dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur rdend (-1) 0 (rdend - cur) (by omega) = 0 ↔
        ValidNsecBitmaps (dnsU8Slice buf cur (rdend - cur).toNat))) ∧
    (∀ (buf st : List Int) (rstart rend mlen mhops : Int) (afwd : Bool),
      8 ≤ aI32VecLenTyped st →
      0 ≤ rstart → rstart < rend → rend ≤ mlen → mlen ≤ aU8VecLenTyped buf → mlen ≤ 2147483647 →
      let s1 := dns_checked_dns_read_name_msg_typed buf rstart rend mlen mhops false false true st
      aI32VecRefTyped s1 3 = 0 → rstart ≤ aI32VecRefTyped s1 1 → aI32VecRefTyped s1 1 ≤ rend →
      (aI32VecRefTyped (dns_checked_scan_rdata_msg_typed buf 47 rstart rend mlen mhops afwd st) 3 = 0 ↔
        ValidNsecBitmaps (dnsU8Slice buf (aI32VecRefTyped s1 1) (rend - aI32VecRefTyped s1 1).toNat))) ∧
    dns_checked_dns_validate_rdata_typed [0] 47 0 1 1 16 false = -15 ∧
    dns_checked_dns_validate_rdata_typed [0, 0, 1, 64] 47 0 4 4 16 false = 1 ∧
    dns_checked_dns_validate_rdata_typed [0, 0, 2, 64, 0] 47 0 5 5 16 false = -15 := by
  have hiff_all : ∀ (buf : List Int) (cur rdend : Int) (_ : 0 ≤ cur) (hcr : cur ≤ rdend) (_ : rdend ≤ aU8VecLenTyped buf),
      (dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur rdend (-1) 0 (rdend - cur) (by omega) = 0 ↔
        ValidNsecBitmaps (dnsU8Slice buf cur (rdend - cur).toNat)) := by
    intro buf cur rdend hc0 hcr hrn
    have heq : cur + ((rdend - cur).toNat : Int) = rdend := by omega
    have h := dns_nsec_bitmaps_loop_iff_valid (rdend - cur).toNat buf cur (-1) 0 (rdend - cur)
      (by omega) hc0 (by omega) (by omega) (by omega)
    rw [heq] at h
    refine h.trans ⟨fun ⟨hpos, hvb⟩ => ?_, fun ⟨hne, hvb⟩ => ?_⟩
    · refine ⟨?_, hvb⟩
      intro hnil
      have hln := dnsU8Slice_length buf cur (rdend - cur).toNat
      rw [hnil] at hln; simp at hln; omega
    · refine ⟨Or.inl ?_, hvb⟩
      by_cases hz : (rdend - cur).toNat = 0
      · rw [hz] at hne; exact False.elim (hne rfl)
      · omega
  have hloop_bounds : ∀ (k : Nat) (buf : List Int) (cur rdend pw cnt : Int),
      -15 ≤ dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur rdend pw cnt (k : Int) (by omega) ∧
      dns_checked_dns_scan_nsec_bitmaps_loop_typed buf cur rdend pw cnt (k : Int) (by omega) ≤ 0 := by
    intro k; induction k with
    | zero =>
      intro buf cur rdend pw cnt; rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]
      split; · split <;> omega
      · simp
    | succ k ih =>
      intro buf cur rdend pw cnt; rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]
      split; · split <;> omega
      · simp only [show ¬ (((k + 1 : Nat) : Int) ≤ 0) by omega, ↓reduceDIte]
        split; · omega
        · split; · omega
          · split; · omega
            · split; · omega
              · split; · omega
                · simp only [show ((k + 1 : Nat) : Int) - 1 = (k : Int) by omega]
                  exact ih buf _ rdend _ _
  have eval_root_rd : ∀ (buf : List Int) (n : Int),
      0 < n → n = aU8VecLenTyped buf → dns_checked_get_u8_typed buf 0 = 0 →
      dns_checked_dns_read_name_typed buf 0 n n 16 false false =
        DnsCheckedDnsnameres.dns_checked_dnsnameres 1 1 0 0 := by
    intro buf n hn0 hne hb0
    unfold dns_checked_dns_read_name_typed
    have hc : (((((((decide (n < 0) || decide (n > aU8VecLenTyped buf)) || decide ((0 : Int) < 0)) ||
                   decide (n < 0)) || decide ((0 : Int) > n)) || decide (n > n)) ||
                 decide ((16 : Int) < 0)) || decide ((16 : Int) > 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc, Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_read_name_fast_loop_typed]
    have ho : ((decide ((0 : Int) < 0) || decide ((0 : Int) ≥ n)) || decide ((0 : Int) ≥ aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [Bool.false_eq_true, show ¬ ((129 : Int) + 16 ≤ 0) by decide, ho, hb0, Int.zero_add, ↓reduceDIte]
  refine ⟨hiff_all, ?_, ?_, ?_, ?_⟩
  · intro buf st rstart rend mlen mhops afwd hst hr0 hrlt hrm hmn hm32 s1 he0 hnx0 hnx1
    have hc : ((((decide (rstart < 0) || decide (rend < 0)) || decide (rstart > rend)) ||
                decide (rend > mlen)) || decide (mlen > aU8VecLenTyped buf)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((47 : Int) = 1) by decide, show ¬ ((47 : Int) = 28) by decide,
               show ¬ ((47 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 47 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 47 = false by decide,
               show ¬ ((47 : Int) = 33) by decide, show ¬ ((47 : Int) = 39) by decide,
               show ¬ ((47 : Int) = 36) by decide, show ¬ ((47 : Int) = 6) by decide,
               show ¬ ((47 : Int) = 14) by decide, show ¬ ((47 : Int) = 17) by decide,
               show ¬ ((47 : Int) = 26) by decide, show ¬ ((47 : Int) = 35) by decide,
               show ¬ ((47 : Int) = 43) by decide, show ¬ ((47 : Int) = 48) by decide,
               show ¬ ((47 : Int) = 46) by decide, show ¬ (rend - rstart < 1) by omega, ↓reduceDIte]
    have hstep : ∀ (st1 : List Int),
        8 ≤ aI32VecLenTyped st1 → aI32VecRefTyped st1 3 = 0 →
        rstart ≤ aI32VecRefTyped st1 1 → aI32VecRefTyped st1 1 ≤ rend →
        let wl := if _ : 7 < aI32VecLenTyped st1 then aI32VecRefTyped st1 0 else 0
        let nx := if _ : 7 < aI32VecLenTyped st1 then aI32VecRefTyped st1 1 else -1
        let e := if _ : 7 < aI32VecLenTyped st1 then aI32VecRefTyped st1 3 else -1
        aI32VecRefTyped
          (if _ : (!decide (e = 0)) = true then dns_checked_st_ret_rdata_typed st1 0 e
           else if hnx : (decide (nx < rstart) || decide (nx > rend)) = true then dns_checked_st_ret_rdata_typed st1 0 (-15)
           else let be := dns_checked_dns_scan_nsec_bitmaps_loop_typed buf nx rend (-1) 0 (rend - nx)
                  (by simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hnx; omega)
                if _ : be = 0 then dns_checked_st_ret_rdata_typed st1 wl 0 else dns_checked_st_ret_rdata_typed st1 0 be) 3 = 0 ↔
        ValidNsecBitmaps (dnsU8Slice buf (aI32VecRefTyped st1 1) (rend - aI32VecRefTyped st1 1).toNat) := by
      intro st1 hl1 h3 h1a h1b
      dsimp only
      have hnx_ok : (decide (aI32VecRefTyped st1 1 < rstart) || decide (aI32VecRefTyped st1 1 > rend)) = false := by
        simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
      simp only [show 7 < aI32VecLenTyped st1 by omega, h3, decide_true, Bool.not_true, hnx_ok, Bool.false_eq_true, ↓reduceDIte]
      have hbe_b := hloop_bounds (rend - aI32VecRefTyped st1 1).toNat buf (aI32VecRefTyped st1 1) rend (-1) 0
      simp only [show ((rend - aI32VecRefTyped st1 1).toNat : Int) = rend - aI32VecRefTyped st1 1 by omega] at hbe_b
      have hw_b := i32Ref_bounds st1 0
      by_cases hbe : dns_checked_dns_scan_nsec_bitmaps_loop_typed buf (aI32VecRefTyped st1 1) rend (-1) 0 (rend - aI32VecRefTyped st1 1) (by omega) = 0
      · simp only [hbe, ↓reduceDIte]
        rw [(st_ret_rdata_props st1 (aI32VecRefTyped st1 0) 0 hl1 hw_b (by omega)).2.2]
        exact ⟨fun _ => (hiff_all buf (aI32VecRefTyped st1 1) rend (by omega) h1b (by omega)).1 hbe, fun _ => rfl⟩
      · simp only [hbe, ↓reduceDIte]
        rw [(st_ret_rdata_props st1 0 _ hl1 (by omega) ⟨by omega, by omega⟩).2.2]
        exact ⟨fun h => False.elim (hbe h), fun hv => False.elim (hbe ((hiff_all buf (aI32VecRefTyped st1 1) rend (by omega) h1b (by omega)).2 hv))⟩
    have hrn := read_name_msg_sound buf rstart rend mlen mhops false false true st hst hm32
    exact hstep s1 (by rw [hrn.1]; exact hst) he0 hnx0 hnx1
  · unfold dns_checked_dns_validate_rdata_typed
    have hc1 : ((((decide ((0 : Int) < 0) || decide ((1 : Int) < 0)) || decide ((0 : Int) > 1)) || decide ((1 : Int) > 1)) || decide ((1 : Int) > aU8VecLenTyped [0])) = false := by decide
    simp only [hc1, Bool.false_eq_true, show ¬ ((47 : Int) = 1) by decide, show ¬ ((47 : Int) = 28) by decide,
               show ¬ ((47 : Int) = 16) by decide, show dns_checked_rtype_single_comp_name_p_typed 47 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 47 = false by decide,
               show ¬ ((47 : Int) = 33) by decide, show ¬ ((47 : Int) = 39) by decide,
               show ¬ ((47 : Int) = 36) by decide, show ¬ ((47 : Int) = 6) by decide,
               show ¬ ((47 : Int) = 14) by decide, show ¬ ((47 : Int) = 17) by decide,
               show ¬ ((47 : Int) = 26) by decide, show ¬ ((47 : Int) = 35) by decide,
               show ¬ ((47 : Int) = 43) by decide, show ¬ ((47 : Int) = 48) by decide,
               show ¬ ((47 : Int) = 46) by decide, show ¬ ((1 : Int) - 0 < 1) by decide, ↓reduceDIte]
    rw [eval_root_rd [0] 1 (by decide) (by decide) (by decide)]
    dsimp only
    simp only [show (!decide ((0 : Int) + 0 = 0)) = false by decide,
               show (decide ((1 : Int) + 0 < 0) || decide ((1 : Int) + 0 > 1)) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]; decide
  · unfold dns_checked_dns_validate_rdata_typed
    have hc1 : ((((decide ((0 : Int) < 0) || decide ((4 : Int) < 0)) || decide ((0 : Int) > 4)) || decide ((4 : Int) > 4)) || decide ((4 : Int) > aU8VecLenTyped [0, 0, 1, 64])) = false := by decide
    simp only [hc1, Bool.false_eq_true, show ¬ ((47 : Int) = 1) by decide, show ¬ ((47 : Int) = 28) by decide,
               show ¬ ((47 : Int) = 16) by decide, show dns_checked_rtype_single_comp_name_p_typed 47 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 47 = false by decide,
               show ¬ ((47 : Int) = 33) by decide, show ¬ ((47 : Int) = 39) by decide,
               show ¬ ((47 : Int) = 36) by decide, show ¬ ((47 : Int) = 6) by decide,
               show ¬ ((47 : Int) = 14) by decide, show ¬ ((47 : Int) = 17) by decide,
               show ¬ ((47 : Int) = 26) by decide, show ¬ ((47 : Int) = 35) by decide,
               show ¬ ((47 : Int) = 43) by decide, show ¬ ((47 : Int) = 48) by decide,
               show ¬ ((47 : Int) = 46) by decide, show ¬ ((4 : Int) - 0 < 1) by decide, ↓reduceDIte]
    rw [eval_root_rd [0, 0, 1, 64] 4 (by decide) (by decide) (by decide)]
    dsimp only
    have hok : dns_checked_dns_scan_nsec_bitmaps_loop_typed [0, 0, 1, 64] 1 4 (-1) 0 (4 - 1) (by decide) = 0 := by
      rw [hiff_all [0, 0, 1, 64] 1 4 (by decide) (by decide) (by decide)]
      refine ⟨by decide, ?_⟩
      change ValidNsecBitmapBlocks (-1) (0 :: 1 :: ([64] ++ []))
      exact ValidNsecBitmapBlocks.cons (by decide) (by decide) (by decide) (by decide) (by decide) rfl (by decide) (ValidNsecBitmapBlocks.nil 0)
    simp only [show (!decide ((0 : Int) + 0 = 0)) = false by decide,
               show (1 : Int) + 0 = 1 by decide,
               show (decide ((1 : Int) < 0) || decide ((1 : Int) > 4)) = false by decide,
               hok, Bool.false_eq_true, ↓reduceDIte]
  · unfold dns_checked_dns_validate_rdata_typed
    have hc1 : ((((decide ((0 : Int) < 0) || decide ((5 : Int) < 0)) || decide ((0 : Int) > 5)) || decide ((5 : Int) > 5)) || decide ((5 : Int) > aU8VecLenTyped [0, 0, 2, 64, 0])) = false := by decide
    simp only [hc1, Bool.false_eq_true, show ¬ ((47 : Int) = 1) by decide, show ¬ ((47 : Int) = 28) by decide,
               show ¬ ((47 : Int) = 16) by decide, show dns_checked_rtype_single_comp_name_p_typed 47 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 47 = false by decide,
               show ¬ ((47 : Int) = 33) by decide, show ¬ ((47 : Int) = 39) by decide,
               show ¬ ((47 : Int) = 36) by decide, show ¬ ((47 : Int) = 6) by decide,
               show ¬ ((47 : Int) = 14) by decide, show ¬ ((47 : Int) = 17) by decide,
               show ¬ ((47 : Int) = 26) by decide, show ¬ ((47 : Int) = 35) by decide,
               show ¬ ((47 : Int) = 43) by decide, show ¬ ((47 : Int) = 48) by decide,
               show ¬ ((47 : Int) = 46) by decide, show ¬ ((5 : Int) - 0 < 1) by decide, ↓reduceDIte]
    rw [eval_root_rd [0, 0, 2, 64, 0] 5 (by decide) (by decide) (by decide)]
    dsimp only
    simp only [show (!decide ((0 : Int) + 0 = 0)) = false by decide,
               show (decide ((1 : Int) + 0 < 0) || decide ((1 : Int) + 0 > 5)) = false by decide,
               Bool.false_eq_true, ↓reduceDIte]
    rw [dns_checked_dns_scan_nsec_bitmaps_loop_typed]; decide

/-- Universal packet-level wire rules and prior-label-boundary marking (`st[8+off] < 0`) on the actual
    extracted `scan_rdata_msg` across `NS`(2), `CNAME`(5), `MB`(7), `MX`(15), `SOA`(6), `SRV`(33),
    `DNAME`(39), `RRSIG`(46), `NSEC`(47), `NAPTR`(35), `SVCB`(64), and `HTTPS`(65). -/
theorem dns_scan_rdata_msg_names_and_labels (buf st : List Int) (rstart rend mlen mhops : Int) (afwd : Bool)
    (hst : 8 ≤ aI32VecLenTyped st)
    (hr : 0 ≤ rstart ∧ rstart ≤ rend ∧ rend ≤ mlen ∧ mlen ≤ aU8VecLenTyped buf ∧ mlen ≤ 2147483647)
    (hmh : 0 ≤ mhops ∧ mhops ≤ 255) :
    (∀ rt, (rt = 2 ∨ rt = 5 ∨ rt = 7) →
      let s := dns_checked_scan_rdata_msg_typed buf rt rstart rend mlen mhops afwd st
      aI32VecRefTyped s 3 = 0 → rstart < 16384 → 8 + rstart < aI32VecLenTyped st →
      aI32VecRefTyped s (8 + rstart) < 0) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 15 rstart rend mlen mhops afwd st
     aI32VecRefTyped s 3 = 0 → rend - rstart ≥ 3 ∧ (rstart + 2 < 16384 → 8 + (rstart + 2) < aI32VecLenTyped st →
       aI32VecRefTyped s (8 + (rstart + 2)) < 0)) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 6 rstart rend mlen mhops afwd st
     aI32VecRefTyped s 3 = 0 → rstart < 16384 → 8 + rstart < aI32VecLenTyped st →
     aI32VecRefTyped s (8 + rstart) < 0) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 33 rstart rend mlen mhops afwd st
     (rend - rstart < 7 → aI32VecRefTyped s 3 = -15) ∧
     (rstart + 7 ≤ rend → aU8VecRefTyped buf (rstart + 6) ≥ 192 → aI32VecRefTyped s 3 = -3) ∧
     (aI32VecRefTyped s 3 = 0 → rend - rstart ≥ 7 ∧ (rstart + 6 < 16384 → 8 + (rstart + 6) < aI32VecLenTyped st →
       aI32VecRefTyped s (8 + (rstart + 6)) < 0))) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 39 rstart rend mlen mhops afwd st
     (rstart < rend → aU8VecRefTyped buf rstart ≥ 192 → aI32VecRefTyped s 3 = -3) ∧
     (aI32VecRefTyped s 3 = 0 → rstart < 16384 → 8 + rstart < aI32VecLenTyped st →
       aI32VecRefTyped s (8 + rstart) < 0)) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 46 rstart rend mlen mhops afwd st
     (rend - rstart < 19 → aI32VecRefTyped s 3 = -15) ∧
     (rstart + 19 ≤ rend → aU8VecRefTyped buf (rstart + 18) ≥ 192 → aI32VecRefTyped s 3 = -3) ∧
     (aI32VecRefTyped s 3 = 0 → rend - rstart ≥ 19 ∧ (rstart + 18 < 16384 → 8 + (rstart + 18) < aI32VecLenTyped st →
       aI32VecRefTyped s (8 + (rstart + 18)) < 0))) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 47 rstart rend mlen mhops afwd st
     (rend - rstart < 1 → aI32VecRefTyped s 3 = -15) ∧
     (rstart < rend → aU8VecRefTyped buf rstart ≥ 192 → aI32VecRefTyped s 3 = -3) ∧
     (aI32VecRefTyped s 3 = 0 → rend - rstart ≥ 1 ∧ (rstart < 16384 → 8 + rstart < aI32VecLenTyped st →
       aI32VecRefTyped s (8 + rstart) < 0))) ∧
    (let s := dns_checked_scan_rdata_msg_typed buf 35 rstart rend mlen mhops afwd st
     (rend - rstart < 8 → aI32VecRefTyped s 3 = -15) ∧
     (aI32VecRefTyped s 3 = 0 → rend - rstart ≥ 8 ∧
       let npos := dns_checked_skip_char_strings_typed buf (rstart + 4) rend 3 (by decide)
       0 ≤ npos ∧ npos < rend ∧ (npos < 16384 → 8 + npos < aI32VecLenTyped st →
         aI32VecRefTyped s (8 + npos) < 0))) ∧
    (∀ rt, (rt = 64 ∨ rt = 65) →
      let s := dns_checked_scan_rdata_msg_typed buf rt rstart rend mlen mhops afwd st
      (rend - rstart < 3 → aI32VecRefTyped s 3 = -15) ∧
      (rstart + 3 ≤ rend → aU8VecRefTyped buf (rstart + 2) ≥ 192 → aI32VecRefTyped s 3 = -3) ∧
      (aI32VecRefTyped s 3 = 0 → rend - rstart ≥ 3 ∧ (rstart + 2 < 16384 → 8 + (rstart + 2) < aI32VecLenTyped st →
        aI32VecRefTyped s (8 + (rstart + 2)) < 0))) ∧
    aI32VecRefTyped (dns_checked_scan_rdata_msg_typed [0, 10, 0, 20, 1, 187, 0] 33 0 7 7 16 false (aI32VecMakeTyped 16 0)) 14 < 0 ∧
    aI32VecRefTyped (dns_checked_scan_rdata_msg_typed [0, 1, 0] 65 0 3 3 16 false (aI32VecMakeTyped 16 0)) 10 < 0 := by
  have hc : ((((decide (rstart < 0) || decide (rend < 0)) || decide (rstart > rend)) ||
              decide (rend > mlen)) || decide (mlen > aU8VecLenTyped buf)) = false := by
    simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
  have hexact_mark : ∀ (rs : Int) (ap af ml : Bool), ml = true → 0 ≤ rs → rs < 16384 → 8 + rs < aI32VecLenTyped st →
      let s := dns_checked_scan_exact_rdata_name_msg_typed buf rs rend mlen mhops ap af ml st
      aI32VecRefTyped s 3 = 0 → aI32VecRefTyped s (8 + rs) < 0 := by
    intro rs ap af ml hml hrs0 hrs16 hlt; subst hml; dsimp only; unfold dns_checked_scan_exact_rdata_name_msg_typed
    have hrn := read_name_msg_sound buf rs rend mlen mhops ap af true st hst hr.2.2.2.2
    have hmk := read_name_msg_marks_start buf st rs rend mlen mhops ap af hst hrs0 hrs16 hlt
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf rs rend mlen mhops ap af true st = s1 at hrn hmk ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hrn.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he, ↓reduceDIte]
      have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1 (by omega) (i32Ref_bounds s1 3)
      intro h; rw [hp.2.2] at h; rw [h] at he; cases he
    · simp only [he, Bool.false_eq_true, ↓reduceDIte]
      have he0 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he; simpa using this
      by_cases hnx : (!decide (aI32VecRefTyped s1 1 = rend)) = true
      · simp only [hnx, ↓reduceDIte]
        have hp := st_ret_rdata_props s1 0 (-15) hl1 (by omega) (by omega)
        intro h; rw [hp.2.2] at h; omega
      · simp only [hnx, Bool.false_eq_true, ↓reduceDIte]; intro _
        rw [st_ret_rdata_preserves_ge8 _ _ _ _ (by omega)]; exact hmk he0
  have hexact_ptr3 : ∀ (rs : Int) (ml : Bool), 0 ≤ rs → rs < rend → aU8VecRefTyped buf rs ≥ 192 →
      aI32VecRefTyped (dns_checked_scan_exact_rdata_name_msg_typed buf rs rend mlen mhops false false ml st) 3 = -3 := by
    intro rs ml hrs0 hrlt hb192
    unfold dns_checked_scan_exact_rdata_name_msg_typed dns_checked_dns_read_name_msg_typed
    have hc2 : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (rs < 0)) ||
                   decide (rend < 0)) || decide (rs > rend)) || decide (rend > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
    have hp3 : dns_checked_dns_ptr_check_msg_typed buf rs rend mlen (aU8VecRefTyped buf rs) 0 mhops false false (-1) (-1) 0 st = -3 := by
      unfold dns_checked_dns_ptr_check_msg_typed; simp
    rw [msg_loop_ptr_err buf st rs rend mlen rs 0 0 mhops (-1) (-1) 0 (129 + mhops) false false false ml
        (by omega) (by omega) (by simp only [Bool.false_eq_true, ↓reduceDIte]; omega) hb192
        (by simp only [Bool.false_eq_true, ↓reduceDIte]; rw [hp3]; decide)]
    simp only [Bool.false_eq_true, ↓reduceDIte, hp3]
    have hsn := st_ret_name_props st 0 (-1) (-3) hst (by omega) (by omega) (by omega)
    have hsr := st_ret_rdata_props (dns_checked_st_ret_name_typed st 0 (-1) (-3)) 0 (-3) (by rw [hsn.1]; exact hst) (by omega) (by omega)
    simp only [show 7 < aI32VecLenTyped (dns_checked_st_ret_name_typed st 0 (-1) (-3)) by rw [hsn.1]; omega,
               hsn.2.2.2, show (!decide ((-3 : Int) = 0)) = true by decide, ↓reduceDIte]
    exact hsr.2.2
  have hpref_mark : ∀ (rs : Int) (ml : Bool), ml = true → 0 ≤ rs → rs < 16384 → 8 + rs < aI32VecLenTyped st →
      let s := dns_checked_scan_prefix_rdata_name_msg_typed buf rs rend mlen mhops ml st
      aI32VecRefTyped s 3 = 0 → aI32VecRefTyped s (8 + rs) < 0 := by
    intro rs ml hml hrs0 hrs16 hlt; subst hml; dsimp only; unfold dns_checked_scan_prefix_rdata_name_msg_typed
    have hrn := read_name_msg_sound buf rs rend mlen mhops false false true st hst hr.2.2.2.2
    have hmk := read_name_msg_marks_start buf st rs rend mlen mhops false false hst hrs0 hrs16 hlt
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf rs rend mlen mhops false false true st = s1 at hrn hmk ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hrn.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte]
    by_cases he : aI32VecRefTyped s1 3 = 0
    · simp only [he, ↓reduceDIte]; intro _; rw [st_ret_rdata_preserves_ge8 _ _ _ _ (by omega)]; exact hmk he
    · simp only [he, ↓reduceDIte]
      have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1 (by omega) (i32Ref_bounds s1 3)
      intro h; rw [hp.2.2] at h; exact False.elim (he h)
  have hpref_ptr3 : ∀ (rs : Int) (ml : Bool), 0 ≤ rs → rs < rend → aU8VecRefTyped buf rs ≥ 192 →
      aI32VecRefTyped (dns_checked_scan_prefix_rdata_name_msg_typed buf rs rend mlen mhops ml st) 3 = -3 := by
    intro rs ml hrs0 hrlt hb192
    unfold dns_checked_scan_prefix_rdata_name_msg_typed dns_checked_dns_read_name_msg_typed
    have hc2 : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (rs < 0)) ||
                   decide (rend < 0)) || decide (rs > rend)) || decide (rend > mlen)) ||
                 decide (mhops < 0)) || decide (mhops > 255)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
    have hp3 : dns_checked_dns_ptr_check_msg_typed buf rs rend mlen (aU8VecRefTyped buf rs) 0 mhops false false (-1) (-1) 0 st = -3 := by
      unfold dns_checked_dns_ptr_check_msg_typed; simp
    rw [msg_loop_ptr_err buf st rs rend mlen rs 0 0 mhops (-1) (-1) 0 (129 + mhops) false false false ml
        (by omega) (by omega) (by simp only [Bool.false_eq_true, ↓reduceDIte]; omega) hb192
        (by simp only [Bool.false_eq_true, ↓reduceDIte]; rw [hp3]; decide)]
    simp only [Bool.false_eq_true, ↓reduceDIte, hp3]
    have hsn := st_ret_name_props st 0 (-1) (-3) hst (by omega) (by omega) (by omega)
    have hsr := st_ret_rdata_props (dns_checked_st_ret_name_typed st 0 (-1) (-3)) 0 (-3) (by rw [hsn.1]; exact hst) (by omega) (by omega)
    simp only [show 7 < aI32VecLenTyped (dns_checked_st_ret_name_typed st 0 (-1) (-3)) by rw [hsn.1]; omega,
               hsn.2.2.2, show ¬ ((-3 : Int) = 0) by decide, ↓reduceDIte]
    exact hsr.2.2
  refine ⟨?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · intro rt hrt
    have hne1 : rt ≠ 1 := by rcases hrt with rfl | rfl | rfl <;> decide
    have hne28 : rt ≠ 28 := by rcases hrt with rfl | rfl | rfl <;> decide
    have hne16 : rt ≠ 16 := by rcases hrt with rfl | rfl | rfl <;> decide
    have hsc : dns_checked_rtype_single_comp_name_p_typed rt = true := by rcases hrt with rfl | rfl | rfl <;> decide
    dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, hne1, hne28, hne16, hsc, ↓reduceDIte]
    intro he h16 hlt; exact hexact_mark rstart true afwd _ rfl hr.1 h16 hlt he
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((15 : Int) = 1) by decide, show ¬ ((15 : Int) = 28) by decide,
               show ¬ ((15 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 15 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 15 = true by decide, ↓reduceDIte]
    by_cases hl3 : rend - rstart < 3
    · simp only [hl3, ↓reduceDIte]; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2]; intro h; omega
    · simp only [hl3, ↓reduceDIte]; intro he
      exact ⟨by omega, fun h16 hlt => hexact_mark (rstart + 2) true afwd _ rfl (by omega) h16 hlt he⟩
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed dns_checked_scan_two_rdata_names_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((6 : Int) = 1) by decide, show ¬ ((6 : Int) = 28) by decide,
               show ¬ ((6 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 6 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 6 = false by decide,
               show ¬ ((6 : Int) = 33) by decide, show ¬ ((6 : Int) = 39) by decide,
               show ¬ ((6 : Int) = 36) by decide, ↓reduceDIte]
    intro he h16 hlt
    have hr1 := read_name_msg_sound buf rstart rend mlen mhops true afwd true st hst hr.2.2.2.2
    have hmk1 := read_name_msg_marks_start buf st rstart rend mlen mhops true afwd hst hr.1 h16 hlt
    generalize hs1 : dns_checked_dns_read_name_msg_typed buf rstart rend mlen mhops true afwd true st = s1 at hr1 hmk1 he ⊢
    have hl1 : 8 ≤ aI32VecLenTyped s1 := by rw [hr1.1]; exact hst
    simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte] at he ⊢
    by_cases he1 : (!decide (aI32VecRefTyped s1 3 = 0)) = true
    · simp only [he1, ↓reduceDIte] at he
      have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1 (by omega) (i32Ref_bounds s1 3)
      rw [hp.2.2] at he; rw [he] at he1; cases he1
    · simp only [he1, Bool.false_eq_true, ↓reduceDIte] at he ⊢
      have he10 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he1; simpa using this
      have hneg1 : aI32VecRefTyped s1 (8 + rstart) < 0 := hmk1 he10
      have hr2 := read_name_msg_sound buf (aI32VecRefTyped s1 1) rend mlen mhops true afwd true s1 hl1 hr.2.2.2.2
      have hpres2 : aI32VecRefTyped (dns_checked_dns_read_name_msg_typed buf (aI32VecRefTyped s1 1) rend mlen mhops true afwd true s1) (8 + rstart) < 0 := by
        unfold dns_checked_dns_read_name_msg_typed; dsimp only; split
        · rw [st_ret_name_preserves_ge8 _ _ _ _ _ (by omega)]; exact hneg1
        · have hrem : ((129 + mhops).toNat : Int) = 129 + mhops := by omega
          have hpr := read_name_msg_loop_preserves_neg buf rend mlen mhops true afwd true
            (129 + mhops).toNat (aI32VecRefTyped s1 1) false (aI32VecRefTyped s1 1) 0 0 (-1) (-1) 0 (8 + rstart) s1
            (by omega) (by rw [hr1.1]; exact hlt) hneg1
          simpa [hrem] using hpr
      generalize hs2 : dns_checked_dns_read_name_msg_typed buf (aI32VecRefTyped s1 1) rend mlen mhops true afwd true s1 = s2 at hr2 hpres2 he ⊢
      have hl2 : 8 ≤ aI32VecLenTyped s2 := by rw [hr2.1]; exact hl1
      simp only [show 7 < aI32VecLenTyped s2 by omega, ↓reduceDIte] at he ⊢
      by_cases he2 : (!decide (aI32VecRefTyped s2 3 = 0)) = true
      · simp only [he2, ↓reduceDIte] at he
        have hp := st_ret_rdata_props s2 0 (aI32VecRefTyped s2 3) hl2 (by omega) (i32Ref_bounds s2 3)
        rw [hp.2.2] at he; rw [he] at he2; cases he2
      · simp only [he2, Bool.false_eq_true, ↓reduceDIte] at he ⊢
        by_cases h20 : (!decide (rend - aI32VecRefTyped s2 1 = 20)) = true
        · simp only [h20, ↓reduceDIte] at he
          have hp := st_ret_rdata_props s2 0 (-15) hl2 (by omega) (by omega); rw [hp.2.2] at he; omega
        · simp only [h20, Bool.false_eq_true, ↓reduceDIte]
          rw [st_ret_rdata_preserves_ge8 _ _ _ _ (by omega)]; exact hpres2
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((33 : Int) = 1) by decide, show ¬ ((33 : Int) = 28) by decide,
               show ¬ ((33 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 33 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 33 = false by decide, ↓reduceDIte]
    refine ⟨fun hl7 => ?_, fun hge hb192 => ?_, fun he => ?_⟩
    · simp only [hl7, ↓reduceDIte]; exact (st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2
    · simp only [show ¬ (rend - rstart < 7) by omega, ↓reduceDIte]
      exact hexact_ptr3 (rstart + 6) _ (by omega) (by omega) hb192
    · by_cases hl7 : rend - rstart < 7
      · simp only [hl7, ↓reduceDIte] at he; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2] at he; omega
      · simp only [hl7, ↓reduceDIte] at he ⊢
        exact ⟨by omega, fun h16 hlt => hexact_mark (rstart + 6) false false _ rfl (by omega) h16 hlt he⟩
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((39 : Int) = 1) by decide, show ¬ ((39 : Int) = 28) by decide,
               show ¬ ((39 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 39 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 39 = false by decide,
               show ¬ ((39 : Int) = 33) by decide, ↓reduceDIte]
    refine ⟨fun hlt hb192 => hexact_ptr3 rstart _ hr.1 hlt hb192,
            fun he h16 hlt => hexact_mark rstart false false _ rfl hr.1 h16 hlt he⟩
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((46 : Int) = 1) by decide, show ¬ ((46 : Int) = 28) by decide,
               show ¬ ((46 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 46 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 46 = false by decide,
               show ¬ ((46 : Int) = 33) by decide, show ¬ ((46 : Int) = 39) by decide,
               show ¬ ((46 : Int) = 36) by decide, show ¬ ((46 : Int) = 6) by decide,
               show ¬ ((46 : Int) = 14) by decide, show ¬ ((46 : Int) = 17) by decide,
               show ¬ ((46 : Int) = 26) by decide, show ¬ ((46 : Int) = 35) by decide,
               show ¬ ((46 : Int) = 43) by decide, show ¬ ((46 : Int) = 48) by decide, ↓reduceDIte]
    refine ⟨fun hl19 => ?_, fun hge hb192 => ?_, fun he => ?_⟩
    · simp only [hl19, ↓reduceDIte]; exact (st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2
    · simp only [show ¬ (rend - rstart < 19) by omega, ↓reduceDIte]
      exact hpref_ptr3 (rstart + 18) _ (by omega) (by omega) hb192
    · by_cases hl19 : rend - rstart < 19
      · simp only [hl19, ↓reduceDIte] at he; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2] at he; omega
      · simp only [hl19, ↓reduceDIte] at he ⊢
        exact ⟨by omega, fun h16 hlt => hpref_mark (rstart + 18) _ rfl (by omega) h16 hlt he⟩
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((47 : Int) = 1) by decide, show ¬ ((47 : Int) = 28) by decide,
               show ¬ ((47 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 47 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 47 = false by decide,
               show ¬ ((47 : Int) = 33) by decide, show ¬ ((47 : Int) = 39) by decide,
               show ¬ ((47 : Int) = 36) by decide, show ¬ ((47 : Int) = 6) by decide,
               show ¬ ((47 : Int) = 14) by decide, show ¬ ((47 : Int) = 17) by decide,
               show ¬ ((47 : Int) = 26) by decide, show ¬ ((47 : Int) = 35) by decide,
               show ¬ ((47 : Int) = 43) by decide, show ¬ ((47 : Int) = 48) by decide,
               show ¬ ((47 : Int) = 46) by decide, ↓reduceDIte]
    refine ⟨fun hl1 => ?_, fun hlt hb192 => ?_, fun he => ?_⟩
    · simp only [hl1, ↓reduceDIte]; exact (st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2
    · simp only [show ¬ (rend - rstart < 1) by omega, ↓reduceDIte]
      have hread : dns_checked_dns_read_name_msg_typed buf rstart rend mlen mhops false false true st =
          dns_checked_st_ret_name_typed st 0 (-1) (-3) := by
        unfold dns_checked_dns_read_name_msg_typed
        have hc2 : (((((((decide (mlen < 0) || decide (mlen > aU8VecLenTyped buf)) || decide (rstart < 0)) ||
                       decide (rend < 0)) || decide (rstart > rend)) || decide (rend > mlen)) ||
                     decide (mhops < 0)) || decide (mhops > 255)) = false := by
          simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
        simp only [hc2, Bool.false_eq_true, ↓reduceDIte]
        have hp3 : dns_checked_dns_ptr_check_msg_typed buf rstart rend mlen (aU8VecRefTyped buf rstart) 0 mhops false false (-1) (-1) 0 st = -3 := by
          unfold dns_checked_dns_ptr_check_msg_typed; simp
        rw [msg_loop_ptr_err buf st rstart rend mlen rstart 0 0 mhops (-1) (-1) 0 (129 + mhops) false false false true
            (by omega) (by omega) (by simp only [Bool.false_eq_true, ↓reduceDIte]; omega) hb192
            (by simp only [Bool.false_eq_true, ↓reduceDIte]; rw [hp3]; decide)]
        simp only [Bool.false_eq_true, ↓reduceDIte, hp3]
      have hstep : ∀ (s1 : List Int), s1 = dns_checked_st_ret_name_typed st 0 (-1) (-3) →
          let wl := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 0 else 0
          let nx := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 1 else -1
          let e := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 3 else -1
          aI32VecRefTyped
            (if _ : (!decide (e = 0)) = true then dns_checked_st_ret_rdata_typed s1 0 e
             else if hnx : (decide (nx < rstart) || decide (nx > rend)) = true then dns_checked_st_ret_rdata_typed s1 0 (-15)
             else let be := dns_checked_dns_scan_nsec_bitmaps_loop_typed buf nx rend (-1) 0 (rend - nx)
                    (by simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hnx; omega)
                  if _ : be = 0 then dns_checked_st_ret_rdata_typed s1 wl 0 else dns_checked_st_ret_rdata_typed s1 0 be) 3 = -3 := by
        intro s1 hs1; subst hs1; dsimp only
        have hsn := st_ret_name_props st 0 (-1) (-3) hst (by omega) (by omega) (by omega)
        have hsr := st_ret_rdata_props (dns_checked_st_ret_name_typed st 0 (-1) (-3)) 0 (-3) (by rw [hsn.1]; exact hst) (by omega) (by omega)
        simp only [show 7 < aI32VecLenTyped (dns_checked_st_ret_name_typed st 0 (-1) (-3)) by rw [hsn.1]; omega,
                   hsn.2.2.2, show (!decide ((-3 : Int) = 0)) = true by decide, ↓reduceDIte]
        exact hsr.2.2
      exact hstep _ hread
    · by_cases hl1 : rend - rstart < 1
      · simp only [hl1, ↓reduceDIte] at he; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2] at he; omega
      · simp only [hl1, ↓reduceDIte] at he ⊢
        refine ⟨by omega, fun h16 hlt => ?_⟩
        have hstep : ∀ (s1 : List Int),
            8 ≤ aI32VecLenTyped s1 →
            (aI32VecRefTyped s1 3 = 0 → aI32VecRefTyped s1 (8 + rstart) < 0) →
            let wl := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 0 else 0
            let nx := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 1 else -1
            let e := if _ : 7 < aI32VecLenTyped s1 then aI32VecRefTyped s1 3 else -1
            let res := if _ : (!decide (e = 0)) = true then dns_checked_st_ret_rdata_typed s1 0 e
              else if hnx : (decide (nx < rstart) || decide (nx > rend)) = true then dns_checked_st_ret_rdata_typed s1 0 (-15)
              else let be := dns_checked_dns_scan_nsec_bitmaps_loop_typed buf nx rend (-1) 0 (rend - nx)
                     (by simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hnx; omega)
                   if _ : be = 0 then dns_checked_st_ret_rdata_typed s1 wl 0 else dns_checked_st_ret_rdata_typed s1 0 be
            aI32VecRefTyped res 3 = 0 → aI32VecRefTyped res (8 + rstart) < 0 := by
          intro s1 hl1' hmk; dsimp only; intro hres0
          simp only [show 7 < aI32VecLenTyped s1 by omega, ↓reduceDIte] at hres0 ⊢
          by_cases he1 : (!decide (aI32VecRefTyped s1 3 = 0)) = true
          · simp only [he1, ↓reduceDIte] at hres0
            have hp := st_ret_rdata_props s1 0 (aI32VecRefTyped s1 3) hl1' (by omega) (i32Ref_bounds s1 3)
            rw [hp.2.2] at hres0; rw [hres0] at he1; cases he1
          · simp only [he1, Bool.false_eq_true, ↓reduceDIte] at hres0 ⊢
            have he10 : aI32VecRefTyped s1 3 = 0 := by have := not_bang_eq_true he1; simpa using this
            by_cases hnx : (decide (aI32VecRefTyped s1 1 < rstart) || decide (aI32VecRefTyped s1 1 > rend)) = true
            · simp only [hnx, ↓reduceDIte] at hres0
              have hp := st_ret_rdata_props s1 0 (-15) hl1' (by omega) (by omega); rw [hp.2.2] at hres0; omega
            · simp only [hnx, Bool.false_eq_true, ↓reduceDIte] at hres0 ⊢
              split at hres0
              · rename_i hbe0; simp only [hbe0, ↓reduceDIte]
                rw [st_ret_rdata_preserves_ge8 _ _ _ _ (by omega)]; exact hmk he10
              · rename_i hbe0; simp only [hbe0, ↓reduceDIte]
                rw [st_ret_rdata_preserves_ge8 _ _ _ _ (by omega)]; exact hmk he10
        have hrn := read_name_msg_sound buf rstart rend mlen mhops false false true st hst hr.2.2.2.2
        have hmk := read_name_msg_marks_start buf st rstart rend mlen mhops false false hst hr.1 h16 hlt
        exact hstep _ (by rw [hrn.1]; exact hst) hmk he
  · dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, show ¬ ((35 : Int) = 1) by decide, show ¬ ((35 : Int) = 28) by decide,
               show ¬ ((35 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 35 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 35 = false by decide,
               show ¬ ((35 : Int) = 33) by decide, show ¬ ((35 : Int) = 39) by decide,
               show ¬ ((35 : Int) = 36) by decide, show ¬ ((35 : Int) = 6) by decide,
               show ¬ ((35 : Int) = 14) by decide, show ¬ ((35 : Int) = 17) by decide,
               show ¬ ((35 : Int) = 26) by decide, ↓reduceDIte]
    refine ⟨fun hl8 => ?_, fun he => ?_⟩
    · simp only [hl8, ↓reduceDIte]; exact (st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2
    · by_cases hl8 : rend - rstart < 8
      · simp only [hl8, ↓reduceDIte] at he; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2] at he; omega
      · simp only [hl8, ↓reduceDIte] at he ⊢
        generalize hnp : dns_checked_skip_char_strings_typed buf (rstart + 4) rend 3 (by decide) = npos at he ⊢
        by_cases hbad : (decide (npos < 0) || decide (npos ≥ rend)) = true
        · simp only [hbad, ↓reduceDIte] at he; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2] at he; omega
        · simp only [hbad, Bool.false_eq_true, ↓reduceDIte] at he ⊢
          simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hbad
          exact ⟨by omega, by omega, by omega, fun h16 hlt => hexact_mark npos false false _ rfl (by omega) h16 hlt he⟩
  · intro rt hrt
    have hne1 : rt ≠ 1 := by rcases hrt with rfl | rfl <;> decide
    have hne28 : rt ≠ 28 := by rcases hrt with rfl | rfl <;> decide
    have hne16 : rt ≠ 16 := by rcases hrt with rfl | rfl <;> decide
    have hsc : dns_checked_rtype_single_comp_name_p_typed rt = false := by rcases hrt with rfl | rfl <;> decide
    have hpc : dns_checked_rtype_pref_comp_name_p_typed rt = false := by rcases hrt with rfl | rfl <;> decide
    have hne33 : rt ≠ 33 := by rcases hrt with rfl | rfl <;> decide
    have hne39 : rt ≠ 39 := by rcases hrt with rfl | rfl <;> decide
    have hne36 : rt ≠ 36 := by rcases hrt with rfl | rfl <;> decide
    have hne6 : rt ≠ 6 := by rcases hrt with rfl | rfl <;> decide
    have hne14 : rt ≠ 14 := by rcases hrt with rfl | rfl <;> decide
    have hne17 : rt ≠ 17 := by rcases hrt with rfl | rfl <;> decide
    have hne26 : rt ≠ 26 := by rcases hrt with rfl | rfl <;> decide
    have hne35 : rt ≠ 35 := by rcases hrt with rfl | rfl <;> decide
    have hne43 : rt ≠ 43 := by rcases hrt with rfl | rfl <;> decide
    have hne48 : rt ≠ 48 := by rcases hrt with rfl | rfl <;> decide
    have hne46 : rt ≠ 46 := by rcases hrt with rfl | rfl <;> decide
    have hne47 : rt ≠ 47 := by rcases hrt with rfl | rfl <;> decide
    have h6465 : (decide (rt = 64) || decide (rt = 65)) = true := by rcases hrt with rfl | rfl <;> decide
    dsimp only; unfold dns_checked_scan_rdata_msg_typed
    simp only [hc, Bool.false_eq_true, hne1, hne28, hne16, hsc, hpc, hne33, hne39, hne36,
               hne6, hne14, hne17, hne26, hne35, hne43, hne48, hne46, hne47, h6465, ↓reduceDIte]
    refine ⟨fun hl3 => ?_, fun hge hb192 => ?_, fun he => ?_⟩
    · simp only [hl3, ↓reduceDIte]; exact (st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2
    · simp only [show ¬ (rend - rstart < 3) by omega, ↓reduceDIte]
      exact hpref_ptr3 (rstart + 2) _ (by omega) (by omega) hb192
    · by_cases hl3 : rend - rstart < 3
      · simp only [hl3, ↓reduceDIte] at he; rw [(st_ret_rdata_props st 0 (-15) hst (by omega) (by omega)).2.2] at he; omega
      · simp only [hl3, ↓reduceDIte] at he ⊢
        exact ⟨by omega, fun h16 hlt => hpref_mark (rstart + 2) _ rfl (by omega) h16 hlt he⟩
  · unfold dns_checked_scan_rdata_msg_typed dns_checked_scan_exact_rdata_name_msg_typed dns_checked_dns_read_name_msg_typed
    have hc1 : ((((decide ((0 : Int) < 0) || decide ((7 : Int) < 0)) || decide ((0 : Int) > 7)) ||
                 decide ((7 : Int) > 7)) || decide ((7 : Int) > aU8VecLenTyped [0, 10, 0, 20, 1, 187, 0])) = false := by decide
    have hc2 : (((((((decide ((7 : Int) < 0) || decide ((7 : Int) > aU8VecLenTyped [0, 10, 0, 20, 1, 187, 0])) || decide ((0 : Int) + 6 < 0)) ||
                   decide ((7 : Int) < 0)) || decide ((0 : Int) + 6 > 7)) || decide ((7 : Int) > 7)) ||
                 decide ((16 : Int) < 0)) || decide ((16 : Int) > 255)) = false := by decide
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ ((33 : Int) = 1) by decide, show ¬ ((33 : Int) = 28) by decide,
               show ¬ ((33 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 33 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 33 = false by decide,
               show ¬ ((7 : Int) - 0 < 7) by decide, ↓reduceDIte]
    rw [msg_loop_root [0, 10, 0, 20, 1, 187, 0] (aI32VecMakeTyped 16 0) (0 + 6) 7 7 (0 + 6) 0 0 16 (-1) (-1) 0 (129 + 16) false false false true
        (by decide) (by decide) (by decide) (by decide)]
    decide
  · unfold dns_checked_scan_rdata_msg_typed dns_checked_scan_prefix_rdata_name_msg_typed dns_checked_dns_read_name_msg_typed
    have hc1 : ((((decide ((0 : Int) < 0) || decide ((3 : Int) < 0)) || decide ((0 : Int) > 3)) ||
                 decide ((3 : Int) > 3)) || decide ((3 : Int) > aU8VecLenTyped [0, 1, 0])) = false := by decide
    have hc2 : (((((((decide ((3 : Int) < 0) || decide ((3 : Int) > aU8VecLenTyped [0, 1, 0])) || decide ((0 : Int) + 2 < 0)) ||
                   decide ((3 : Int) < 0)) || decide ((0 : Int) + 2 > 3)) || decide ((3 : Int) > 3)) ||
                 decide ((16 : Int) < 0)) || decide ((16 : Int) > 255)) = false := by decide
    simp only [hc1, hc2, Bool.false_eq_true, show ¬ ((65 : Int) = 1) by decide, show ¬ ((65 : Int) = 28) by decide,
               show ¬ ((65 : Int) = 16) by decide,
               show dns_checked_rtype_single_comp_name_p_typed 65 = false by decide,
               show dns_checked_rtype_pref_comp_name_p_typed 65 = false by decide,
               show ¬ ((65 : Int) = 33) by decide, show ¬ ((65 : Int) = 39) by decide,
               show ¬ ((65 : Int) = 36) by decide, show ¬ ((65 : Int) = 6) by decide,
               show ¬ ((65 : Int) = 14) by decide, show ¬ ((65 : Int) = 17) by decide,
               show ¬ ((65 : Int) = 26) by decide, show ¬ ((65 : Int) = 35) by decide,
               show ¬ ((65 : Int) = 43) by decide, show ¬ ((65 : Int) = 48) by decide,
               show ¬ ((65 : Int) = 46) by decide, show ¬ ((65 : Int) = 47) by decide,
               show (decide ((65 : Int) = 64) || decide ((65 : Int) = 65)) = true by decide,
               show ¬ ((3 : Int) - 0 < 3) by decide, ↓reduceDIte]
    rw [msg_loop_root [0, 1, 0] (aI32VecMakeTyped 16 0) (0 + 2) 3 3 (0 + 2) 0 0 16 (-1) (-1) 0 (129 + 16) false false false true
        (by decide) (by decide) (by decide) (by decide)]
    decide

end DnsCheckedProof

#print axioms DnsCheckedProof.dns_label_tag_partition
#print axioms DnsCheckedProof.dns_header_roundtrip
#print axioms DnsCheckedProof.dns_header_truncation_fail_closed
#print axioms DnsCheckedProof.dns_header_read_bounds
#print axioms DnsCheckedProof.dns_header_checked_guards
#print axioms DnsCheckedProof.dns_emit_header_checked_sound
#print axioms DnsCheckedProof.dns_name_reserved_tag_rejected
#print axioms DnsCheckedProof.dns_name_ptr_guards
#print axioms DnsCheckedProof.dns_name_self_loop_rejected
#print axioms DnsCheckedProof.dns_name_two_cycle_rejected
#print axioms DnsCheckedProof.dns_name_three_cycle_rejected
#print axioms DnsCheckedProof.dns_name_bounds_and_monotonicity
#print axioms DnsCheckedProof.dns_name_uncomp_valid_bounds
#print axioms DnsCheckedProof.dns_question_bounds_and_truncation
#print axioms DnsCheckedProof.dns_question_roundtrip
#print axioms DnsCheckedProof.dns_rr_hdr_rdlen_non_overread
#print axioms DnsCheckedProof.dns_rr_hdr_roundtrip
#print axioms DnsCheckedProof.dns_opt_rr_rfc6891_sound
#print axioms DnsCheckedProof.dns_opt_tlvs_tiling_exact
#print axioms DnsCheckedProof.dns_rdata_exact_lengths
#print axioms DnsCheckedProof.dns_rdata_rules_sound
#print axioms DnsCheckedProof.dns_message_scan_sound
#print axioms DnsCheckedProof.dns_validate_message_rejects_trunc_and_oversize
#print axioms DnsCheckedProof.dns_rfc_wire_rejections
#print axioms DnsCheckedProof.dns_scan_rdata_msg_txt_opt_a_aaaa_iff
#print axioms DnsCheckedProof.dns_nsec_bitmaps_iff_rfc4034
#print axioms DnsCheckedProof.dns_scan_rdata_msg_names_and_labels
