-- @alien-proof: extracted
-- Typed pilot: 43 ZstdFseHuffProof theorems over ZstdFseTypedExtracted (AlienNative, 10 bridges, WF 2-hop fuel bridge).
import Init
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import ZstdFseTypedExtracted
namespace ZstdFseTypedPilot
open AlienPrelude AlienTypedPrelude AlienSimp ZstdFseTypedExtracted
theorem aFxWrap_eq_self (x : Int) (hlo : -(2 ^ 60 : Int) <= x) (hhi : x < 2 ^ 60) :
    aFxWrap x = x := alien_fxWrap_of_bounds (And.intro hlo hhi)
theorem aFxWrap_bounds (x : Int) :
    -(2 ^ 60 : Int) <= aFxWrap x /\ aFxWrap x < 2 ^ 60 := alien_fxWrap_bounds x
theorem aIsFix_of_bounds (x : Int) (hlo : -(2 ^ 60 : Int) <= x) (hhi : x < 2 ^ 60) :
    aIsFix x = true := alien_isFix_of_bounds (And.intro hlo hhi)
theorem aIsFix_aFxWrap (x : Int) : aIsFix (aFxWrap x) = true := alien_isFix_fxWrap x
theorem aIn61_of_bounds (x : Int) (hlo : -(2 ^ 60 : Int) <= x) (hhi : x < 2 ^ 60) :
    aIn61 (AVal.int x) = true := alien_in61_of_bounds (And.intro hlo hhi)
theorem aRet61_of_bounds (x : Int) (hlo : -(2 ^ 60 : Int) <= x) (hhi : x < 2 ^ 60) :
    aRet61 (AVal.int x) = AVal.int x := alien_ret61_of_bounds (And.intro hlo hhi)
private theorem nat_emod_fx (a : Nat) (ha : a < 2 ^ 60) : Int.emod (a : Int) aFxModVal = (a : Int) :=
  Int.emod_eq_of_lt (by omega) (by unfold aFxModVal; omega)
private theorem fxw (n : Nat) (h : n < 2 ^ 60 := by omega) : aFxWrap (n : Int) = (n : Int) :=
  aFxWrap_eq_self _ (by omega) (by omega)
theorem aFxAndInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  rw [aFxAndInt, nat_emod_fx _ ha, nat_emod_fx _ hb, Int.toNat_natCast, Int.toNat_natCast, Int.ofNat_eq_natCast]
  exact fxw _ (Nat.lt_of_le_of_lt Nat.and_le_left ha)
theorem aFxOrInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxOrInt (a : Int) (b : Int) = ((a ||| b : Nat) : Int) := by
  rw [aFxOrInt, nat_emod_fx _ ha, nat_emod_fx _ hb, Int.toNat_natCast, Int.toNat_natCast, Int.ofNat_eq_natCast]
  exact fxw _ (Nat.or_lt_two_pow ha hb)
theorem aFxShlInt_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) (hres : a * 2 ^ k < 2 ^ 60) :
    aFxShlInt (a : Int) (k : Int) = ((a <<< k : Nat) : Int) := by
  rw [aFxShlInt, nat_emod_fx _ ha, fxw k, show Int.emod (k : Int) 64 = k from Int.emod_eq_of_lt (by omega) (by omega),
      Int.toNat_natCast, Int.toNat_natCast, Int.ofNat_eq_natCast]; exact fxw _ (by rw [Nat.shiftLeft_eq]; omega)
theorem aFxShrInt_nat (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) :
    aFxShrInt (a : Int) (k : Int) = ((a >>> k : Nat) : Int) := by
  rw [aFxShrInt, fxw a, fxw k, show Int.emod (k : Int) 64 = k from Int.emod_eq_of_lt (by omega) (by omega),
      Int.toNat_natCast, show (2 : Int) ^ k = ((2 ^ k : Nat) : Int) from (Int.natCast_pow 2 k).symm,
      Int.fdiv_eq_ediv_of_nonneg _ (Int.natCast_nonneg _), <- Int.natCast_ediv, Nat.shiftRight_eq_div_pow]
  exact fxw _ (Nat.lt_of_le_of_lt (Nat.div_le_self a (2 ^ k)) ha)
theorem aFxSubInt_nat (a b : Nat) (ha : a < 2 ^ 60) (hb : b <= a) :
    aFxSubInt (a : Int) (b : Int) = ((a - b : Nat) : Int) := by
  rw [aFxSubInt, fxw a, fxw b, show (a : Int) - (b : Int) = ((a - b : Nat) : Int) by omega]; exact fxw _
private theorem aFxAddInt_nat (a b : Nat) (ha : a < 2 ^ 60 := by omega) (hb : b < 2 ^ 60 := by omega)
    (hab : a + b < 2 ^ 60 := by omega) : aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  rw [aFxAddInt, fxw a, fxw b, show (a : Int) + (b : Int) = ((a + b : Nat) : Int) by omega]; exact fxw _
private theorem or_add (a b k : Nat) (ha : a < 2 ^ k := by omega) (hb : b % 2 ^ k = 0 := by omega) :
    a ||| b = a + b := by
  rw [(Nat.div_add_mod b (2 ^ k)).symm.trans (by rw [hb, Nat.add_zero]), Nat.add_comm]; apply Nat.eq_of_testBit_eq
  intro j; rw [Nat.testBit_or, Nat.testBit_two_pow_mul_add _ ha, Nat.mul_comm, <- Nat.shiftLeft_eq]
  rw [Nat.testBit_shiftLeft]; if hj : j < k then simp [hj, show Not (k <= j) by omega] else
  simp [hj, Nat.testBit_lt_two_pow (Nat.lt_of_lt_of_le ha (Nat.pow_le_pow_right (by decide) (by omega)) : a < 2 ^ j),
        show k <= j by omega]
private theorem fx_msk (x m k : Nat) (hm : m = 2 ^ k - 1 := by rfl) (hx : x < 2 ^ 60 := by omega)
    (hk : k < 60 := by omega) : aFxAndInt (x : Int) (OfNat.ofNat m) = ((x % 2 ^ k : Nat) : Int) := by
  have _ : 2 ^ k <= 2 ^ 60 := Nat.pow_le_pow_right (by decide) (by omega); change aFxAndInt (x : Int) (m : Int) = _
  rw [hm, aFxAndInt_nat x _ hx (by omega), Nat.and_two_pow_sub_one_eq_mod]
private theorem fx_shr (x k : Nat) (hx : x < 2 ^ 60 := by omega) (hk : k < 64 := by omega) :
    aFxShrInt (x : Int) (OfNat.ofNat k) = ((x / 2 ^ k : Nat) : Int) := by
  change aFxShrInt (x : Int) (k : Int) = _; rw [aFxShrInt_nat x k hx hk, Nat.shiftRight_eq_div_pow]
private theorem fx_shl (x k : Nat) (hx : x < 2 ^ 60 := by omega) (hk : k < 64 := by omega)
    (hr : x * 2 ^ k < 2 ^ 60 := by omega) : aFxShlInt (x : Int) (OfNat.ofNat k) = ((x * 2 ^ k : Nat) : Int) := by
  change aFxShlInt (x : Int) (k : Int) = _; rw [aFxShlInt_nat x k hx hk hr, Nat.shiftLeft_eq]
private theorem fx_pow_mask (k : Nat) (hk : k < 60 := by omega) :
    aFxSubInt (aFxShlInt 1 (k : Int)) 1 = ((2 ^ k - 1 : Nat) : Int) := by
  have hp : 2 ^ k < 2 ^ 60 := Nat.pow_lt_pow_right (by decide) hk
  change aFxSubInt (aFxShlInt ((1 : Nat) : Int) (k : Int)) ((1 : Nat) : Int) = _
  rw [aFxShlInt_nat 1 k (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul]
  exact aFxSubInt_nat (2 ^ k) 1 hp Nat.one_le_two_pow
private theorem fx_or_add (a b k : Nat) (ha : a < 2 ^ k := by omega) (hb : b % 2 ^ k = 0 := by omega)
    (hs : a + b < 2 ^ 60 := by omega) : aFxOrInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  rw [aFxOrInt_nat a b (by omega) (by omega), or_add a b k ha hb]
private theorem fx_pk (a b s k : Nat) (hs : s < 64 := by omega) (hka : a * 2 ^ s < 2 ^ k := by omega)
    (hb : b % 2 ^ k = 0 := by omega) (hsum : a * 2 ^ s + b < 2 ^ 60 := by omega) :
    aFxOrInt (aFxShlInt (a : Int) (OfNat.ofNat s)) (b : Int) = ((a * 2 ^ s + b : Nat) : Int) := by
  have _ : a <= a * 2 ^ s := Nat.le_mul_of_pos_right a (Nat.two_pow_pos s); rw [fx_shl a s, fx_or_add _ b k hka hb hsum]
private theorem i64_eq (x : Int) (hlo : -aFxHalf <= x := by alien_bounds) (hhi : x < aFxHalf := by alien_bounds) :
    AVal.int x = aOfI64 (Int64.ofInt x) /\ (Int64.ofInt x).toInt = x /\ alienInFix61I64 (Int64.ofInt x) := by
  have h1 : (Int64.ofInt x).toInt = x := alien_i64_ofInt_toInt (by alien_bounds) (by alien_bounds)
  exact And.intro (by rw [aOfI64, h1]) (And.intro h1 (alien_inFix61I64_ofInt x hlo hhi))
private theorem lit_i64 (k : Int) (h : decide (-aFxHalf <= k /\ k < aFxHalf) = true := by rfl) :
    alienInFix61I64 (Int64.ofInt k) := let p := of_decide_eq_true h; alien_inFix61I64_ofInt k p.1 p.2
theorem fse_entry_roundtrip (sym width base : Nat) (hsym : sym < 256) (hwidth : width < 16)
    (hbase : base < 512) : let entry : Int := ((sym ||| (width <<< 8) ||| (base <<< 12) : Nat) : Int)
    zstd_fse_fse_symbol_typed entry = (sym : Int) /\ zstd_fse_fse_width_typed entry = (width : Int) /\
    zstd_fse_fse_base_typed entry = (base : Int) := by
  intro entry; have he : entry = ((sym + 256 * width + 4096 * base : Nat) : Int) := by
    apply congrArg Nat.cast; rw [Nat.shiftLeft_eq, Nat.shiftLeft_eq, or_add sym _ 8, or_add _ _ 12]; omega
  simp only [zstd_fse_fse_symbol_typed, zstd_fse_fse_width_typed, zstd_fse_fse_base_typed, he]
  rw [fx_msk _ 255 8, fx_shr _ 8, fx_shr _ 12, fx_msk _ 15 4]; repeat' apply And.intro <;> omega
theorem fse_unpack_aval_bridge (e : Int) (hlo : -(2 ^ 60 : Int) <= e) (hhi : e < 2 ^ 60) :
    zstd_fse_fse_symbol (AVal.int e) = AVal.int (zstd_fse_fse_symbol_typed e) /\
    zstd_fse_fse_width (AVal.int e) = AVal.int (zstd_fse_fse_width_typed e) /\
    zstd_fse_fse_base (AVal.int e) = AVal.int (zstd_fse_fse_base_typed e) := by
  have hi := aIn61_of_bounds e hlo hhi; have hf := aIsFix_of_bounds e hlo hhi
  have hr : forall x, aRet61 (AVal.int (aFxWrap x)) = AVal.int (aFxWrap x) := fun x =>
    aRet61_of_bounds _ (aFxWrap_bounds x).1 (aFxWrap_bounds x).2
  have hc : aIsFix 255 = true /\ aIsFix 8 = true /\ aIsFix 15 = true /\ aIsFix 12 = true := by decide
  simp only [zstd_fse_fse_symbol, zstd_fse_fse_width, zstd_fse_fse_base, zstd_fse_fse_symbol_typed,
             zstd_fse_fse_width_typed, zstd_fse_fse_base_typed, aGuard, aFxAnd, aFxShr, aFxAndInt, aFxShrInt,
             hi, hf, hc.1, hc.2.1, hc.2.2.1, hc.2.2.2, aIsFix_aFxWrap, hr, Bool.and_self, ite_true, and_self]
theorem valid_fse_kind_iff (kind symbols : Int) (hk : -(2 ^ 60 : Int) <= kind /\ kind < 2 ^ 60)
    (hs : -(2 ^ 60 : Int) <= symbols /\ symbols < 2 ^ 60) : zstd_fse_valid_fse_kind_p_typed kind symbols = true <->
      (kind = -1 /\ 1 <= symbols /\ symbols <= 256) \/ (kind = 0 /\ 1 <= symbols /\ symbols <= 36) \/
      (kind = 1 /\ 1 <= symbols /\ symbols <= 32) \/ (kind = 2 /\ 1 <= symbols /\ symbols <= 53) := by
  unfold zstd_fse_valid_fse_kind_p_typed; rw [alien_fxWrap_of_bounds hk, alien_fxWrap_of_bounds hs]
  have hw : aFxWrap (-1) = -1 /\ aFxWrap 0 = 0 /\ aFxWrap 1 = 1 /\ aFxWrap 2 = 2 /\
            aFxWrap 32 = 32 /\ aFxWrap 36 = 36 /\ aFxWrap 53 = 53 /\ aFxWrap 256 = 256 := by decide
  rw [hw.1, hw.2.1, hw.2.2.1, hw.2.2.2.1, hw.2.2.2.2.1, hw.2.2.2.2.2.1, hw.2.2.2.2.2.2.1, hw.2.2.2.2.2.2.2]; grind
theorem valid_fse_kind_rejects_oversized (kind symbols : Int)
    (hk : -(2 ^ 60 : Int) <= kind /\ kind < 2 ^ 60) (hs : -(2 ^ 60 : Int) <= symbols /\ symbols < 2 ^ 60)
    (hbad : symbols <= 0 \/ symbols > 256 \/ (kind = 0 /\ symbols > 36) \/ (kind = 1 /\ symbols > 32) \/
            (kind = 2 /\ symbols > 53) \/ (Ne kind (-1) /\ Ne kind 0 /\ Ne kind 1 /\ Ne kind 2)) :
    zstd_fse_valid_fse_kind_p_typed kind symbols = false := by
  cases h : zstd_fse_valid_fse_kind_p_typed kind symbols with
  | false => rfl | true => have := (valid_fse_kind_iff kind symbols hk hs).mp h; omega
def rfcLitExtra (c : Nat) : Nat := if c < 16 then 0 else match c - 16 with
  | 0 | 1 | 2 | 3 => 1 | 4 | 5 => 2 | 6 | 7 => 3 | 8 => 4 | 9 => 6 | 10 => 7 | 11 => 8 | 12 => 9
  | 13 => 10 | 14 => 11 | 15 => 12 | 16 => 13 | 17 => 14 | 18 => 15 | 19 => 16 | _ => 0
def rfcLitBase : Nat -> Nat | 0 => 0 | c + 1 => rfcLitBase c + 2 ^ rfcLitExtra c
def rfcMatchExtra (c : Nat) : Nat := if c < 32 then 0 else match c - 32 with
  | 0 | 1 | 2 | 3 => 1 | 4 | 5 => 2 | 6 | 7 => 3 | 8 | 9 => 4 | 10 => 5 | 11 => 7 | 12 => 8 | 13 => 9
  | 14 => 10 | 15 => 11 | 16 => 12 | 17 => 13 | 18 => 14 | 19 => 15 | 20 => 16 | _ => 0
def rfcMatchBase : Nat -> Nat | 0 => 3 | c + 1 => rfcMatchBase c + 2 ^ rfcMatchExtra c
private def chk (p : Nat -> Bool) (n : Nat) : Nat -> Nat -> Bool
  | lo, 0 => if lo < n then p lo else true | lo, d + 1 => chk p n lo d && chk p n (lo + 2 ^ d) d
private theorem chk_ok (p : Nat -> Bool) (n d lo : Nat) (h : chk p n lo d = true) :
    forall k, lo <= k -> k < lo + 2 ^ d -> k < n -> p k = true := by
  induction d generalizing lo with
  | zero => intro k h1 h2 h3; cases (show k = lo by omega); simp only [chk, h3, ite_true] at h; exact h
  | succ d ih => intro k h1 h2 h3; simp only [chk, Bool.and_eq_true] at h
                 have _ : 2 ^ (d + 1) = 2 ^ d + 2 ^ d := by rw [Nat.pow_succ]; omega
                 if hm : k < lo + 2 ^ d then exact ih lo h.1 k h1 hm h3 else exact ih _ h.2 k (by omega) (by omega) h3
private theorem fin_all {n : Nat} {P : Fin n -> Prop} [DecidablePred P] (hn : n <= 64 := by omega)
    (h : chk (fun k => if hk : k < n then decide (P (Fin.mk k hk)) else true) n 0 6 = true := by rfl) :
    forall i : Fin n, P i := fun i => by
  have hi := chk_ok _ n 6 0 h i.val (Nat.zero_le _) (by omega) i.isLt
  simp only [i.isLt, dite_true, decide_eq_true_eq] at hi; exact hi
theorem literal_code_matches_rfc8878 [AValModel] (c : Nat) (hc : c < 36) :
    zstd_fse_literal_code (AVal.int (c : Int)) = AVal.int ((rfcLitBase c * 32 + rfcLitExtra c : Nat) : Int) :=
  (fin_all (n := 36) (P := fun i => zstd_fse_literal_code (AVal.int (i.val : Int)) =
    AVal.int ((rfcLitBase i.val * 32 + rfcLitExtra i.val : Nat) : Int))) (Fin.mk c hc)
theorem literal_code_partitions_0_to_131071 : rfcLitBase 0 = 0 /\
    (forall c : Nat, rfcLitBase (c + 1) = rfcLitBase c + 2 ^ rfcLitExtra c) /\
    rfcLitBase 35 + 2 ^ rfcLitExtra 35 - 1 = 131071 := And.intro rfl (And.intro (fun _ => rfl) rfl)
theorem literal_code_field_bounds :
    forall c : Fin 36, rfcLitExtra c.val <= 16 /\ rfcLitBase c.val <= 65536 := by decide
theorem match_code_matches_rfc8878 [AValModel] (c : Nat) (hc : c < 53) :
    zstd_fse_match_code (AVal.int (c : Int)) = AVal.int ((rfcMatchBase c * 32 + rfcMatchExtra c : Nat) : Int) :=
  (fin_all (n := 53) (P := fun i => zstd_fse_match_code (AVal.int (i.val : Int)) =
    AVal.int ((rfcMatchBase i.val * 32 + rfcMatchExtra i.val : Nat) : Int))) (Fin.mk c hc)
theorem match_code_partitions_3_to_131074 : rfcMatchBase 0 = 3 /\
    (forall c : Nat, rfcMatchBase (c + 1) = rfcMatchBase c + 2 ^ rfcMatchExtra c) /\
    rfcMatchBase 52 + 2 ^ rfcMatchExtra 52 - 1 = 131074 := And.intro rfl (And.intro (fun _ => rfl) rfl)
theorem match_code_field_bounds :
    forall c : Fin 53, rfcMatchExtra c.val <= 16 /\ 3 <= rfcMatchBase c.val /\ rfcMatchBase c.val <= 65539 := by decide
theorem pack_len_entry_exact (width base bl ew : Nat) (hw : width <= 9) (hb : base < 512)
    (hbl : bl < 131072) (hew : ew <= 16) : let code : Int := ((bl * 32 + ew : Nat) : Int)
    let packed := zstd_fse_pack_len_entry_typed (width : Int) (base : Int) code
    0 <= packed /\ packed < 2 ^ 60 /\ packed.toNat % 16 = width /\ (packed.toNat / 2 ^ 4) % 512 = base /\
    (packed.toNat / 2 ^ 13) % 32 = ew /\ (packed.toNat / 2 ^ 18) % 131072 = bl /\
    (packed.toNat / 2 ^ 35) % 65536 = 2 ^ ew - 1 /\ (packed.toNat / 2 ^ 51) = 2 ^ width - 1 := by
  intro code packed
  have _ : 2 ^ ew <= 2 ^ 16 /\ 1 <= 2 ^ ew := And.intro (Nat.pow_le_pow_right (by decide) hew) Nat.one_le_two_pow
  have _ : 2 ^ width <= 2 ^ 9 /\ 1 <= 2 ^ width := And.intro (Nat.pow_le_pow_right (by decide) hw) Nat.one_le_two_pow
  have hp : packed = ((width + (base * 2 ^ 4 + (ew * 2 ^ 13 + (bl * 2 ^ 18 +
      ((2 ^ ew - 1) * 2 ^ 35 + (2 ^ width - 1) * 2 ^ 51)))) : Nat) : Int) := by
    unfold packed code zstd_fse_pack_len_entry_typed; dsimp only
    rw [fx_msk _ 31 5, show (bl * 32 + ew) % 2 ^ 5 = ew by omega, fx_shr _ 5, show (bl * 32 + ew) / 2 ^ 5 = bl by omega,
        fx_pow_mask ew, fx_pow_mask width, fx_shl _ 51, fx_pk _ _ 35 51, fx_pk _ _ 18 35, fx_pk _ _ 13 18,
        fx_pk _ _ 4 13, fx_or_add _ _ 4]
  rw [hp, Int.toNat_natCast]; repeat' apply And.intro <;> omega
theorem pack_off_entry_exact (ow width base ew : Nat) (how : ow <= 31) (hw : width <= 8) (hb : base < 256) :
    let packed := zstd_fse_pack_off_entry_typed (ow : Int) (width : Int) (base : Int)
    0 <= packed /\ packed < 2 ^ 60 /\ packed.toNat % 32 = ow /\ (packed.toNat / 2 ^ 5) % 16 = width /\
    (packed.toNat / 2 ^ 9) % 512 = base /\ (packed.toNat / 2 ^ 18) % 2 ^ 32 = 2 ^ ow /\
    (packed.toNat / 2 ^ 50) = 2 ^ width - 1 /\ (2 ^ ow + (ew &&& (2 ^ ow - 1))) = 2 ^ ow + ew % 2 ^ ow /\
    1 <= 2 ^ ow + (ew &&& (2 ^ ow - 1)) := by
  intro packed
  have _ : 2 ^ ow <= 2 ^ 31 /\ 1 <= 2 ^ ow := And.intro (Nat.pow_le_pow_right (by decide) how) Nat.one_le_two_pow
  have _ : 2 ^ width <= 2 ^ 8 /\ 1 <= 2 ^ width := And.intro (Nat.pow_le_pow_right (by decide) hw) Nat.one_le_two_pow
  have hp : packed = ((ow + (width * 2 ^ 5 + (base * 2 ^ 9 +
      (2 ^ ow * 2 ^ 18 + (2 ^ width - 1) * 2 ^ 50))) : Nat) : Int) := by
    unfold packed zstd_fse_pack_off_entry_typed; dsimp only
    rw [show aFxShlInt 1 (ow : Int) = ((2 ^ ow : Nat) : Int) by
          change aFxShlInt ((1 : Nat) : Int) (ow : Int) = _
          rw [aFxShlInt_nat 1 ow (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul],
        fx_pow_mask width, fx_shl _ 50, fx_pk _ _ 18 50, fx_pk _ _ 9 18, fx_pk _ _ 5 9, fx_or_add _ _ 5]
  rw [hp, Int.toNat_natCast, Nat.and_two_pow_sub_one_eq_mod]; repeat' apply And.intro <;> omega
theorem decorate_entry_rejects_oob_symbol [AValModel] (entry sym kind : Int)
    (he : -(2 ^ 60 : Int) <= entry /\ entry < 2 ^ 60) (hs : -(2 ^ 60 : Int) <= sym /\ sym < 2 ^ 60)
    (hbad : (kind = 0 /\ (sym < 0 \/ sym >= 36)) \/ (kind = 1 /\ (sym < 0 \/ sym >= 32)) \/
            (kind = 2 /\ (sym < 0 \/ sym >= 53))) :
    zstd_fse_decorate_entry (AVal.int entry) (AVal.int sym) (AVal.int kind) = AVal.int 0 := by
  have hb : (-1152921504606846976 <= entry /\ entry <= 1152921504606846975) /\ (-1152921504606846976 <= sym /\
      sym <= 1152921504606846975) /\ (-1152921504606846976 <= sym /\ sym < 1152921504606846976) := by omega
  rcases hbad with h | h | h <;> (rw [h.1]; rcases h.2 with h | h)
  all_goals first
    | (simp [zstd_fse_decorate_entry, aGuard, aFxEq, aFxLt, aBool, aTruth, aRet61, aIn61, aIsFix, aFxHalf,
             hb.1, hb.2.1, hb.2.2, h]; done)
    | simp [zstd_fse_decorate_entry, aGuard, aFxEq, aFxLt, aFxGe, aBool, aTruth, aRet61, aIn61, aIsFix, aFxHalf,
            hb.1, hb.2.1, hb.2.2, h, show Not (sym < 0) by omega]
theorem extracted_max_log_for_kind_sound (kind : Int) (hk : -(2 ^ 60 : Int) <= kind /\ kind < 2 ^ 60) :
    (kind = -1 -> zstd_fse_max_log_for_kind_typed kind = 15) /\ (kind = 0 -> zstd_fse_max_log_for_kind_typed kind = 9)
    /\ (kind = 1 -> zstd_fse_max_log_for_kind_typed kind = 8) /\ (kind = 2 -> zstd_fse_max_log_for_kind_typed kind = 9)
    /\ (Ne kind (-1) /\ Ne kind 0 /\ Ne kind 1 /\ Ne kind 2 -> zstd_fse_max_log_for_kind_typed kind = -1) := by
  unfold zstd_fse_max_log_for_kind_typed; rw [alien_fxWrap_of_bounds hk]
  have hw : aFxWrap (-1) = -1 /\ aFxWrap 0 = 0 /\ aFxWrap 1 = 1 /\ aFxWrap 2 = 2 := by decide
  rw [hw.1, hw.2.1, hw.2.2.1, hw.2.2.2]; grind
def fseSpreadStep (lg : Nat) : Nat := (2 ^ lg >>> 1) + (2 ^ lg >>> 3) + 3
theorem fse_spread_step_odd (lg : Nat) (h4 : 4 <= lg) : fseSpreadStep lg % 2 = 1 := by
  unfold fseSpreadStep; rw [Nat.shiftRight_eq_div_pow, Nat.shiftRight_eq_div_pow,
    show 2 ^ lg = 16 * 2 ^ (lg - 4) by rw [show (16 : Nat) = 2 ^ 4 from rfl, <- Nat.pow_add]; congr 1; omega]; omega
theorem fse_spread_step_coprime (lg : Nat) (h4 : 4 <= lg) : Nat.gcd (fseSpreadStep lg) (2 ^ lg) = 1 :=
  Nat.Coprime.pow_right lg (by unfold Nat.Coprime; rw [Nat.gcd_comm, Nat.gcd_rec, fse_spread_step_odd lg h4]; rfl)
theorem extracted_fse_spread_step_coprime (lg : Nat) (h4 : 4 <= lg) (h15 : lg <= 15) :
    zstd_fse_fse_spread_step_typed ((2 ^ lg : Nat) : Int) = ((fseSpreadStep lg : Nat) : Int) /\
    Nat.gcd (zstd_fse_fse_spread_step_typed ((2 ^ lg : Nat) : Int)).toNat (2 ^ lg) = 1 := by
  have heq : zstd_fse_fse_spread_step_typed ((2 ^ lg : Nat) : Int) = ((fseSpreadStep lg : Nat) : Int) := by
    have _ : 2 ^ lg <= 2 ^ 15 := Nat.pow_le_pow_right (by decide) h15
    unfold zstd_fse_fse_spread_step_typed fseSpreadStep
    rw [fx_shr _ 1, fx_shr _ 3, aFxAddInt_nat _ _, show (3 : Int) = ((3 : Nat) : Int) from rfl,
        aFxAddInt_nat _ 3, Nat.shiftRight_eq_div_pow, Nat.shiftRight_eq_div_pow]
  exact And.intro heq (by rw [heq, Int.toNat_natCast]; exact fse_spread_step_coprime lg h4)
private theorem ret61_eq_int {v : AVal} {n : Int} (h : aRet61 v = AVal.int n) : v = AVal.int n := by
  unfold aRet61 at h; split at h; exact h; cases h
theorem step_to_returns_in_bounds [AValModel] (fuel : Nat) (pos step mask top res : Nat) (hpos : pos < 2 ^ 10)
    (hstep : step < 2 ^ 10) (hmask : mask < 2 ^ 10) (htop : top <= mask)
    (hres : zstd_fse_step_to fuel (AVal.int pos) (AVal.int step) (AVal.int mask) (AVal.int top) = AVal.int res) :
    res <= top := by
  induction fuel generalizing pos with | zero => simp [zstd_fse_step_to] at hres | succ f ih =>
    have hp := i64_eq pos; have hs := i64_eq step; have hm := i64_eq mask; have ht := i64_eq top
    unfold zstd_fse_step_to at hres; rw [hp.1, hs.1, hm.1, ht.1] at hres
    simp only [aIn61_aOfI64, hp.2.2, hs.2.2, hm.2.2, ht.2.2, aGuard, ite_true, aFxAdd_aOfI64, aFxAnd_aOfI64,
               aFx61Add_inFix61, aFxLe_aOfI64, aFx61And_inFix61, aTruth_aOfBool] at hres
    have hret := ret61_eq_int hres
    have hi : (aFx61And (aFx61Add (Int64.ofInt pos) (Int64.ofInt step)) (Int64.ofInt mask)).toInt =
        (((pos + step) &&& mask : Nat) : Int) := by
      rw [aFx61And, aFx61OfInt_toInt, aFx61Add_no_wrap _ _ hp.2.2 hs.2.2 (by rw [hp.2.1, hs.2.1]; alien_bounds),
          hp.2.1, hs.2.1, hm.2.1, show (pos : Int) + (step : Int) = ((pos + step : Nat) : Int) by omega,
          aFxAndInt_nat _ _ (by omega) (by omega), fxw _ (Nat.lt_of_le_of_lt Nat.and_le_right (by omega))]
    simp only [aFx61Le, hi, ht.2.1, aOfI64, hs.2.1, hm.2.1] at hret; split at hret
    case isTrue h => simp only [decide_eq_true_eq, AVal.int.injEq] at h hret; omega
    case isFalse _ => exact ih _ (Nat.lt_of_le_of_lt Nat.and_le_right hmask) hret
def fseNbBits (lg cur : Nat) : Nat := lg - Nat.log2 cur
def fseBaseline (lg cur : Nat) : Nat := (cur <<< fseNbBits lg cur) - 2 ^ lg
theorem fse_transition_state_in_bounds (lg cur bits : Nat) (hcur1 : 1 <= cur) (hcur_lt : cur < 2 ^ lg)
    (hbits : bits < 2 ^ fseNbBits lg cur) :
    fseNbBits lg cur <= lg /\ 2 ^ lg <= cur * 2 ^ fseNbBits lg cur /\ fseBaseline lg cur + bits < 2 ^ lg := by
  have hlt : Nat.log2 cur < lg := (Nat.log2_lt (by omega)).mpr hcur_lt
  have h1 : 2 ^ lg <= cur * 2 ^ fseNbBits lg cur := by
    rw [show 2 ^ lg = 2 ^ Nat.log2 cur * 2 ^ fseNbBits lg cur by rw [<- Nat.pow_add]; congr 1; unfold fseNbBits; omega]
    exact Nat.mul_le_mul_right _ (Nat.log2_self_le (by omega))
  have h2 : (cur + 1) * 2 ^ fseNbBits lg cur <= 2 ^ (lg + 1) := by
    rw [show 2 ^ (lg + 1) = 2 ^ (Nat.log2 cur + 1) * 2 ^ fseNbBits lg cur by
          rw [<- Nat.pow_add]; congr 1; unfold fseNbBits; omega]
    exact Nat.mul_le_mul_right _ ((Nat.log2_lt (by omega)).mp (Nat.lt_succ_self _))
  have _ : 2 ^ (lg + 1) = 2 ^ lg + 2 ^ lg := (by rw [Nat.pow_succ]; omega); rw [Nat.succ_mul] at h2
  exact And.intro (by unfold fseNbBits; omega) (And.intro h1 (by unfold fseBaseline; rw [Nat.shiftLeft_eq]; omega))
def huffSlotWidth (w : Nat) : Nat := if w = 0 then 0 else 2 ^ (w - 1)
def huffCodeBits (depth w : Nat) : Nat := depth + 1 - w
def huffWeightSum : List Nat -> Nat | [] => 0 | w :: ws => huffSlotWidth w + huffWeightSum ws
private theorem pow2_of_and_pred_zero (g : Nat) (hpos : 0 < g) (hand : g &&& (g - 1) = 0) :
    exists k : Nat, g = 2 ^ k := by
  if hg1 : g = 1 then exact Exists.intro 0 hg1 else
  have hd : (g / 2 ^ 1) &&& ((g - 1) / 2 ^ 1) = 0 := by rw [<- Nat.and_div_two_pow, hand]
  if he : g % 2 = 0 then
    rw [show g / 2 ^ 1 = g / 2 from rfl, show (g - 1) / 2 ^ 1 = g / 2 - 1 by omega] at hd
    cases pow2_of_and_pred_zero (g / 2) (by omega) hd with
    | intro k hk => exact Exists.intro (k + 1) (by rw [Nat.pow_succ]; omega)
  else rw [show g / 2 ^ 1 = g / 2 from rfl, show (g - 1) / 2 ^ 1 = g / 2 by omega, Nat.and_self] at hd; omega
theorem extracted_huff_gap_valid_kraft_complete (ws : List Nat) (depth rank1 : Nat) (_hd1 : 1 <= depth)
    (hd11 : depth <= 11) (hrank : rank1 < 2 ^ 30) (hsum_pos : 0 < huffWeightSum ws)
    (hsum_lt : huffWeightSum ws < 2 ^ depth)
    (hvalid : zstd_huff_huff_gap_valid_p_typed (rank1 : Int) ((2 ^ depth - huffWeightSum ws : Nat) : Int) = true) :
    2 <= rank1 /\ rank1 % 2 = 0 /\ exists lastW : Nat, 1 <= lastW /\ lastW <= depth /\
      2 ^ (lastW - 1) = 2 ^ depth - huffWeightSum ws /\ huffWeightSum (ws ++ [lastW]) = 2 ^ depth := by
  let gap := 2 ^ depth - huffWeightSum ws; have _ : gap &&& (gap - 1) <= gap := Nat.and_le_left
  have _ : 2 ^ depth <= 2048 := Nat.pow_le_pow_right (by decide) hd11
  change zstd_huff_huff_gap_valid_p_typed (rank1 : Int) (gap : Int) = true at hvalid
  unfold zstd_huff_huff_gap_valid_p_typed at hvalid; rw [fx_msk rank1 1 1] at hvalid
  simp only [show (1 : Int) = ((1 : Nat) : Int) from rfl, show aFxWrap 2 = 2 from rfl, show aFxWrap 0 = 0 from rfl,
             aFxSubInt_nat gap 1 (by omega) (by omega), aFxAndInt_nat gap (gap - 1) (by omega) (by omega), fxw rank1,
             fxw gap, fxw (rank1 % 2 ^ 1), fxw (gap &&& (gap - 1)), Bool.and_eq_true, decide_eq_true_eq] at hvalid
  cases pow2_of_and_pred_zero gap (by omega) (by omega) with | intro k hgp =>
  have _ : k < depth := (Nat.pow_lt_pow_iff_right (by decide : 1 < 2)).mp (by omega)
  have happ : forall xs ys, huffWeightSum (xs ++ ys) = huffWeightSum xs + huffWeightSum ys := fun xs ys => by
    induction xs with | nil => simp [huffWeightSum] | cons _ _ ih => simp [huffWeightSum, ih, Nat.add_assoc]
  refine And.intro (by omega) (And.intro (by omega)
    (Exists.intro (k + 1) (And.intro (by omega) (And.intro (by omega) (And.intro hgp.symm ?_)))))
  rw [happ, huffWeightSum, huffWeightSum, huffSlotWidth]; simp; omega
def canonicalSlotsOfRank (ws : List Nat) (w : Nat) : Nat :=
  ws.foldl (fun acc x => if x = w then acc + huffSlotWidth w else acc) 0
def rankStart (ws : List Nat) : Nat -> Nat | 0 => 0 | w + 1 => rankStart ws w + canonicalSlotsOfRank ws w
theorem canonical_ranks_disjoint (ws : List Nat) (w1 w2 idx : Nat) (hlt : w1 < w2)
    (h1 : rankStart ws w1 <= idx /\ idx < rankStart ws (w1 + 1))
    (h2 : rankStart ws w2 <= idx /\ idx < rankStart ws (w2 + 1)) : False := by
  have hm : forall k, rankStart ws (w1 + 1) <= rankStart ws (w1 + 1 + k) := fun k => by
    induction k with | zero => exact Nat.le_refl _ | succ k ih => exact Nat.le_trans ih (Nat.le_add_right _ _)
  have := hm (w2 - (w1 + 1)); rw [show w1 + 1 + (w2 - (w1 + 1)) = w2 by omega] at this; omega
theorem disjoint_slots_implies_prefix_free (depth p1 len1 p2 len2 : Nat) (hl1 : len1 <= depth)
    (hl2 : len2 <= depth) (hle : len1 <= len2)
    (hdisj : (p1 + 1) * 2 ^ (depth - len1) <= p2 * 2 ^ (depth - len2) \/
             (p2 + 1) * 2 ^ (depth - len2) <= p1 * 2 ^ (depth - len1)) : Ne (p2 / 2 ^ (len2 - len1)) p1 := by
  intro heq; have _ := Nat.two_pow_pos (depth - len2)
  have hp : 2 ^ (depth - len1) = 2 ^ (len2 - len1) * 2 ^ (depth - len2) := by rw [<- Nat.pow_add]; congr 1; omega
  have h1 : p1 * 2 ^ (depth - len1) <= p2 * 2 ^ (depth - len2) := by
    rw [hp, <- Nat.mul_assoc]; exact Nat.mul_le_mul_right _ (by rw [<- heq]; exact Nat.div_mul_le_self _ _)
  have h2 : (p2 + 1) * 2 ^ (depth - len2) <= (p1 + 1) * 2 ^ (depth - len1) := by
    have hlt := Nat.lt_div_mul_add (a := p2) (Nat.two_pow_pos (len2 - len1))
    rw [heq, <- Nat.add_one_mul] at hlt; rw [hp, <- Nat.mul_assoc]; exact Nat.mul_le_mul_right _ hlt
  rcases hdisj with h | h
  all_goals (first | have hc := Nat.le_trans h2 h | have hc := Nat.le_trans h h1); rw [Nat.succ_mul] at hc; omega
theorem extracted_pack_tab2_meta_sound (w1 w2 : Nat) (hw1_lo : 1 <= w1) (hw1_hi : w1 <= 11)
    (hw2_lo : 1 <= w2) (hw2_hi : w2 <= 11) :
    let raw := zstd_huff_pack_tab2_meta_typed (w1 : Int) (w2 : Int); let m := raw.toNat
    0 <= raw /\ m < 256 /\ (w1 + w2 <= 11 -> (m &&& 63) = w1 + w2 /\ (m >>> 6) = 2) /\
    (w1 + w2 > 11 -> (m &&& 63) = w1 /\ (m >>> 6) = 1) := by
  dsimp only; unfold zstd_huff_pack_tab2_meta_typed; dsimp only
  rw [aFxAddInt_nat w1 w2, fxw (w1 + w2), show aFxWrap 11 = 11 from rfl]; split
  all_goals
    (first | rw [show (128 : Int) = ((128 : Nat) : Int) from rfl, fx_or_add (w1 + w2) 128 6]
           | rw [show (64 : Int) = ((64 : Nat) : Int) from rfl, fx_or_add w1 64 6])
    simp only [Int.toNat_natCast, Nat.and_two_pow_sub_one_eq_mod _ 6, Nat.shiftRight_eq_div_pow]
    repeat' (first | apply And.intro | intro _); all_goals omega
def packTab2Slot (tab : Nat -> Nat) (sh k : Nat) : Prod Nat Nat :=
  let e1 := tab (k >>> sh); let w1 := e1 &&& 15; let s1 := e1 >>> 4
  let e2 := tab (((k <<< w1) &&& 2047) >>> sh); let w2 := e2 &&& 15; let s2 := e2 >>> 4
  (s1 ||| (s2 <<< 8), (zstd_huff_pack_tab2_meta_typed (w1 : Int) (w2 : Int)).toNat)
theorem pack_tab2_slot_exact (tab : Nat -> Nat) (depth k : Nat) (hd1 : 1 <= depth) (hd11 : depth <= 11)
    (hk : k < 2048) (hvalid : forall idx, idx < 2 ^ depth ->
      let e := tab idx; (e >>> 4) < 256 /\ 1 <= (e &&& 15) /\ (e &&& 15) <= depth) :
    let sh := 11 - depth; let e1 := tab (k >>> sh); let w1 := e1 &&& 15; let s1 := e1 >>> 4
    let e2 := tab (((k <<< w1) &&& 2047) >>> sh); let w2 := e2 &&& 15; let s2 := e2 >>> 4
    let slot := packTab2Slot tab sh k
    slot.1 < 65536 /\ slot.1 % 256 = s1 /\ (slot.1 / 256) % 256 = s2 /\ slot.2 < 256 /\
    (w1 + w2 <= 11 -> (slot.2 &&& 63) = w1 + w2 /\ (slot.2 >>> 6) = 2) /\
    (w1 + w2 > 11 -> (slot.2 &&& 63) = w1 /\ (slot.2 >>> 6) = 1) := by
  intro sh e1 w1 s1 e2 w2 s2 slot
  have hsh : 2 ^ sh * 2 ^ depth = 2048 := by rw [<- Nat.pow_add, show sh + depth = 11 by omega]
  have h1 := hvalid (k >>> sh) (by rw [Nat.shiftRight_eq_div_pow]; exact Nat.div_lt_of_lt_mul (by rw [hsh]; exact hk))
  have h2 := hvalid (((k <<< w1) &&& 2047) >>> sh) (by
    rw [Nat.shiftRight_eq_div_pow]; apply Nat.div_lt_of_lt_mul
    rw [hsh, Nat.and_two_pow_sub_one_eq_mod _ 11]; exact Nat.mod_lt _ (by decide))
  have hm := extracted_pack_tab2_meta_sound w1 w2 h1.2.1 (Nat.le_trans h1.2.2 hd11) h2.2.1 (Nat.le_trans h2.2.2 hd11)
  have hv : s1 ||| (s2 <<< 8) = s1 + s2 * 256 := by rw [Nat.shiftLeft_eq]; exact or_add s1 _ 8 h1.1
  change (s1 ||| (s2 <<< 8)) < 65536 /\ (s1 ||| (s2 <<< 8)) % 256 = s1 /\ ((s1 ||| (s2 <<< 8)) / 256) % 256 = s2 /\ _
  rw [hv]; exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro hm.2.1 hm.2.2)))
theorem huff_shifted_cursor_and_sentinel_exact (ap sLen w c op oend n0 n1 n2 n3 n4 : Nat)
    (hsLen : 8 <= sLen) (hap : 57 <= ap) (hap_ub : ap - 57 <= (sLen - 8) * 8) (hc : c <= 55) (hc_ap : c <= ap - 57)
    (hop : op + 10 <= oend) (hn0 : 1 <= n0 /\ n0 <= 2) (hn1 : 1 <= n1 /\ n1 <= 2) (hn2 : 1 <= n2 /\ n2 <= 2)
    (hn3 : 1 <= n3 /\ n3 <= 2) (hn4 : 1 <= n4 /\ n4 <= 2) :
    let ap57 := ap - 57; let pA := ap57 / 8; let r := ap57 % 8; let sh := (ap57 ^^^ 7) &&& 7
    let b0 := ((w ||| 1) <<< sh) &&& (2 ^ 64 - 1); let b5 := (b0 <<< c) &&& (2 ^ 64 - 1)
    let p1 := op + n0; let p2 := p1 + n1; let p3 := p2 + n2; let p4 := p3 + n3; let p5 := p4 + n4
    pA + 8 <= sLen /\ sh = 7 - r /\ 8 * pA + 56 + r = ap - 1 /\ (56 + r) + sh = 63 /\ sh + c < 64 /\
    (forall k, k < 56 -> b0.testBit (63 - k) = w.testBit (56 + r - k)) /\ b5.testBit (sh + c) = true /\
    (forall j, j < sh + c -> b5.testBit j = false) /\ (ap57 ||| 7) - (sh + c) = ap57 - c /\
    op + 2 <= oend /\ p1 + 2 <= oend /\ p2 + 2 <= oend /\ p3 + 2 <= oend /\ p4 + 2 <= oend /\ p5 <= oend := by
  dsimp only; generalize hm : ap - 57 = m at *; have _ := Nat.mod_lt m (by decide : 0 < 8)
  have hsh : (m ^^^ 7) &&& 7 = 7 - m % 8 := by
    rw [Nat.and_two_pow_sub_one_eq_mod _ 3, Nat.xor_mod_two_pow]
    exact (by decide : forall r : Fin 8, r.val ^^^ 7 = 7 - r.val) (Fin.mk _ (Nat.mod_lt _ (by decide)))
  have hor7 : (m ||| 7) = m + (7 - m % 8) := by
    have hsp : m = m % 8 ||| ((m / 8) * 8) := by rw [or_add _ _ 3 (Nat.mod_lt _ (by decide))]; omega
    rw [hsp, Nat.or_comm _ 7, <- Nat.or_assoc, Nat.or_comm 7 _,
        (by decide : forall r : Fin 8, r.val ||| 7 = 7) (Fin.mk _ (Nat.mod_lt _ (by decide))),
        or_add 7 _ 3 (by decide)]; omega
  simp only [hsh, hor7, Nat.and_two_pow_sub_one_eq_mod _ 64, Nat.testBit_mod_two_pow,
             Nat.testBit_shiftLeft, Nat.testBit_or, Nat.add_sub_cancel, Nat.sub_self, Nat.testBit_one_zero]
  repeat' apply And.intro
  all_goals first
    | omega
    | (simp [show 7 - m % 8 + c < 64 by omega, show c <= 7 - m % 8 + c by omega, show 7 - m % 8 < 64 by omega]; done)
    | (intro k hk; have h1 : (1 : Nat).testBit (56 + m % 8 - k) = false := by
         cases h : 56 + m % 8 - k with | zero => omega | succ n => simp [Nat.testBit_succ]
       rw [show 63 - k - (7 - m % 8) = 56 + m % 8 - k by omega]
       simp [show 63 - k < 64 by omega, show 7 - m % 8 <= 63 - k by omega, h1]; done)
    | (intro j hj; if h : c <= j then
         simp [h, show j < 64 by omega, show j - c < 64 by omega, show Not (7 - m % 8 <= j - c) by omega]
       else simp [h]; done)
theorem huff_split_tab2_meta2_pack_exact (s1 s2 w1 w2 : Nat)
    (hs1 : s1 < 256) (hs2 : s2 < 256) (hw1_lo : 1 <= w1) (hw1_hi : w1 <= 11) (hw2_lo : 1 <= w2) (hw2_hi : w2 <= 11) :
    let val := if w1 = 11 then s1 else s1 ||| (s2 <<< 8)
    let md := if w1 < 11 /\ w1 + w2 <= 11 then (w1 + w2) ||| 128 else w1 ||| 64
    val < 65536 /\ val % 256 = s1 /\ md < 256 /\
    (w1 < 11 /\ w1 + w2 <= 11 -> (val / 256) % 256 = s2 /\ (md &&& 63) = w1 + w2 /\ (md >>> 6) = 2) /\
    (w1 < 11 /\ w1 + w2 > 11 -> (md &&& 63) = w1 /\ (md >>> 6) = 1) /\
    (w1 = 11 -> val = s1 /\ (md &&& 63) = 11 /\ (md >>> 6) = 1) := by
  dsimp only; rw [show s1 ||| (s2 <<< 8) = s1 + s2 * 256 by rw [Nat.shiftLeft_eq]; exact or_add s1 _ 8, or_add w1 64 6]
  split <;> split; all_goals try omega
  all_goals try rw [or_add (w1 + w2) 128 6]
  all_goals simp only [Nat.and_two_pow_sub_one_eq_mod _ 6, Nat.shiftRight_eq_div_pow]
  all_goals repeat' (first | apply And.intro | intro h)
  all_goals first | trivial | omega
theorem quad4_u32_pair_exact (b0 b1 b2 b3 : Nat) (n1 n2 : Bool)
    (h0 : b0 < 256) (h1 : b1 < 256) (h2 : b2 < 256) (h3 : b3 < 256) :
    let lo1 := if n1 then b0 + 256 * b1 else b0; let sh1 := if n1 then 16 else 8
    let lo2 := if n2 then b2 + 256 * b3 else b2; let word := lo1 ||| (lo2 <<< sh1)
    word % 256 = b0 /\ (n1 = true -> (word / 256) % 256 = b1 /\ (word / 65536) % 256 = b2 /\
      (n2 = true -> (word / 16777216) % 256 = b3)) /\
    (n1 = false -> (word / 256) % 256 = b2 /\ (n2 = true -> (word / 65536) % 256 = b3)) := by
  cases n1 <;> cases n2 <;> simp only [Bool.false_eq_true, ite_true, ite_false, Nat.shiftLeft_eq]
  all_goals (first | rw [or_add _ _ 8] | rw [or_add _ _ 16]); repeat' (first | apply And.intro | intro h)
  all_goals (first | (simp at *; done) | omega)
private theorem compress_bytes_le_tail_fuel_bridge [AValModel] (fuel : Nat) (s : Array UInt8) (p n sh acc : Int64)
    (hp : alienInFix61I64 p) (hn : alienInFix61I64 n) (hsh : alienInFix61I64 sh) (hacc : alienInFix61I64 acc)
    (hp0 : 0 <= p.toInt) (hspan : p.toInt + n.toInt <= Int.ofNat s.size) (hbd : p.toInt + n.toInt < aFxHalf)
    (hfuel : n.toInt.toNat < fuel) :
    compress_bytes_le_tail fuel (aOfStr s) (aOfI64 p) (aOfI64 n) (aOfI64 sh) (aOfI64 acc) =
      aOfI64 (AlienNative.compress_bytes_le_tail s p n sh acc) /\
    alienInFix61I64 (AlienNative.compress_bytes_le_tail s p n sh acc) := by
  induction fuel generalizing p n sh acc with | zero => omega | succ f ih =>
    unfold compress_bytes_le_tail AlienNative.compress_bytes_le_tail
    simp only [show aIsStr (aOfStr s) = true from rfl, show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl,
               show AVal.int 1 = aOfI64 (Int64.ofInt 1) from rfl, show AVal.int 8 = aOfI64 (Int64.ofInt 8) from rfl,
               aGuardTy, aIn61_aOfI64, hp, hn, hsh, hacc, aGuard, ite_true, aFxLe_aOfI64, lit_i64 0, aTruth_aOfBool,
               aFx61Le, show (Int64.ofInt 0).toInt = 0 from rfl, alien_fxWrap_of_bounds hn, show aFxWrap 0 = 0 from rfl]
    if h : n.toInt <= 0 then simp only [h, decide_true, ite_true, dite_true, aRet61_aOfI64 hacc, true_and]; exact hacc
    else simp only [h, decide_false, Bool.false_eq_true, ite_false, dite_false]
         let b := aStrByteAt s p.toInt.toNat; have _ := alien_u8_toNat_lt b; have q := i64_eq (Int.ofNat b.toNat)
         have _ : (aFx61Add p (Int64.ofInt 1)).toInt = p.toInt + 1 :=
           aFx61Add_no_wrap p _ hp (lit_i64 1) (by change alienInFix61 (p.toInt + 1); alien_bounds)
         have _ : (aFx61Sub n (Int64.ofInt 1)).toInt = n.toInt - 1 :=
           aFx61Sub_no_wrap n _ hn (lit_i64 1) (by change alienInFix61 (n.toInt - 1); alien_bounds)
         have r := ih (aFx61Add p (Int64.ofInt 1)) (aFx61Sub n (Int64.ofInt 1)) (aFx61Add sh (Int64.ofInt 8))
           (aFx61Or acc (aFx61Shl (Int64.ofInt (Int.ofNat b.toNat)) sh)) (aFx61Add_inFix61 _ _) (aFx61Sub_inFix61 _ _)
           (aFx61Add_inFix61 _ _) (aFx61Or_inFix61 _ _) (by omega) (by alien_bounds) (by alien_bounds) (by omega)
         have hp' : aOfI64 p = AVal.int (Int.ofNat p.toInt.toNat) := by
           simp only [aOfI64, Int.ofNat_eq_natCast]; congr 1; omega
         rw [aStrByteAtI_eq s p.toInt hp0 (by omega), aFxAdd_aOfI64 _ _ hp (lit_i64 1), aFxSub_aOfI64 _ _ hn (lit_i64 1),
             aFxAdd_aOfI64 _ _ hsh (lit_i64 8), hp', aCharCodeAt_aOfStr s _ (by alien_bounds) (by alien_bounds), aOfU8,
             q.1, aFxShl_aOfI64 _ _ q.2.2 hsh, aFxOr_aOfI64 _ _ hacc (aFx61Shl_inFix61 _ _), r.1, aRet61_aOfI64 r.2]
         exact And.intro rfl r.2
private theorem compress_bytes_le_fuel_bridge [AValModel] (fuel : Nat) (s : Array UInt8) (p n : Int64)
    (hp : alienInFix61I64 p) (hn : alienInFix61I64 n) (hp0 : 0 <= p.toInt) (hn6 : 6 <= n.toInt)
    (hspan : p.toInt + n.toInt <= Int.ofNat s.size) (hbd : p.toInt + n.toInt < aFxHalf) (hfuel : n.toInt.toNat < fuel) :
    compress_bytes_le fuel (aOfStr s) (aOfI64 p) (aOfI64 n) = aOfI64 (AlienNative.compress_bytes_le s p n) := by
  have h1 (k : Int) (hk : k <= 5 := by omega) : aTruth (aCaseHit (aOfI64 n) [AVal.int k]) = false := by
    simp only [aCaseHit, aOfI64, aValEq]; simp [show Ne n.toInt k by omega]
  have h2 (k : Int) (hk : k <= 5 := by omega) : (n.toInt == k) = false := by simp [show Ne n.toInt k by omega]
  have t := compress_bytes_le_tail_fuel_bridge fuel s p n (Int64.ofInt 0) (Int64.ofInt 0) hp hn (lit_i64 0)
    (lit_i64 0) hp0 hspan hbd hfuel
  simp only [compress_bytes_le, AlienNative.compress_bytes_le, show aIsStr (aOfStr s) = true from rfl, aGuardTy,
             aIn61_aOfI64, hp, hn, aGuard, ite_true, h1 0, h2 0, h1 1, h2 1, h1 2, h2 2, h1 3, h2 3, h1 4, h2 4,
             h1 5, h2 5, Bool.false_eq_true, ite_false]
  rw [show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl, t.1, aRet61_aOfI64 t.2, Int64.ofInt_toInt]
private theorem zstd_fse_bits_at_zero_bridge [AValModel] (fuel : Nat) (s : Array UInt8) (endv bit n : Int64)
    (he : alienInFix61I64 endv) (hb : alienInFix61I64 bit) (hn : alienInFix61I64 n)
    (hg : n.toInt <= 0 \/ n.toInt > 32 \/ bit.toInt < 0) :
    zstd_fse_bits_at fuel (aOfStr s) (aOfI64 endv) (aOfI64 bit) (aOfI64 n) =
      aOfI64 (AlienNative.zstd_fse_bits_at s endv bit n) := by
  have ho : (aFx61Le n (Int64.ofInt 0) || (aFx61Gt n (Int64.ofInt 32) || aFx61Lt bit (Int64.ofInt 0))) = true := by
    simp only [Bool.or_eq_true, aFx61Le, aFx61Gt, aFx61Lt, show (Int64.ofInt 0).toInt = 0 from rfl,
               show (Int64.ofInt 32).toInt = 32 from rfl, decide_eq_true_eq]; exact hg
  simp only [zstd_fse_bits_at, AlienNative.zstd_fse_bits_at, show aIsStr (aOfStr s) = true from rfl,
             show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl, show AVal.int 32 = aOfI64 (Int64.ofInt 32) from rfl,
             aGuardTy, aIn61_aOfI64, he, hb, hn, aGuard, ite_true, aFxLe_aOfI64, aFxGt_aOfI64, aFxLt_aOfI64,
             lit_i64 0, lit_i64 32, aTruth_aOfBool, aOfBool_or_ite, ho, ite_true, aRet61_aOfI64 (lit_i64 0)]
private theorem native_bridges_check [AValModel] : True := open AlienNative in by
  have _ := @zstd_fse_pack_len_entry_aval_bridge; have _ := @zstd_fse_pack_off_entry_aval_bridge
  have _ := @zstd_fse_fse_spread_step_aval_bridge; have _ := @zstd_fse_max_log_for_kind_aval_bridge
  have _ := @zstd_huff_huff_gap_valid_p_aval_bridge; have _ := @zstd_huff_pack_tab2_meta_aval_bridge; trivial
theorem extracted_bits_at_zero_returns_zero [AValModel] (fuel : Nat) (bs : List UInt8) (endv bit : Int)
    (he : -aFxHalf <= endv /\ endv < aFxHalf) (hb : -aFxHalf <= bit /\ bit < aFxHalf) :
    zstd_fse_bits_at fuel (AVal.str bs) (AVal.int endv) (AVal.int bit) (AVal.int 0) = AVal.int 0 := by
  have heq := i64_eq endv he.1 he.2; have hbq := i64_eq bit hb.1 hb.2
  rw [show AVal.str bs = aOfStr bs.toArray by simp [aOfStr], heq.1, hbq.1]
  exact (zstd_fse_bits_at_zero_bridge fuel bs.toArray _ _ (Int64.ofInt 0) heq.2.2 hbq.2.2 (lit_i64 0)
    (Or.inl (by decide))).trans (by simp [AlienNative.zstd_fse_bits_at, aFx61Le, aOfI64])
private theorem pack_len_1280_val (width base bl ew : Nat)
    (hw : width <= 9) (hb : base < 512) (hbl : bl < 131072) (hew : ew <= 16) :
    zstd_fse_pack_len_1280_typed (width : Int) (base : Int) ((bl * 32 + ew : Nat) : Int) =
      (((width + ew) + (width * 2 ^ 5 + (ew * 2 ^ 9 + (base * 2 ^ 14 + bl * 2 ^ 23))) : Nat) : Int) := by
  unfold zstd_fse_pack_len_1280_typed; dsimp only
  rw [fx_msk _ 31 5, show (bl * 32 + ew) % 2 ^ 5 = ew by omega, fx_shr _ 5, show (bl * 32 + ew) / 2 ^ 5 = bl by omega,
      aFxAddInt_nat width ew, fx_shl bl 23, fx_pk _ _ 14 23, fx_pk _ _ 9 14, fx_pk _ _ 5 9, fx_or_add _ _ 5]
theorem pack_len_1280_exact (width base bl ew : Nat) (hw : width <= 9) (hb : base < 512)
    (hbl : bl < 131072) (hew : ew <= 16) : let code : Int := ((bl * 32 + ew : Nat) : Int)
    let packed := zstd_fse_pack_len_1280_typed (width : Int) (base : Int) code
    0 <= packed /\ packed < 2 ^ 40 /\ packed.toNat % 32 = width + ew /\ (packed.toNat / 2 ^ 5) % 16 = width /\
    (packed.toNat / 2 ^ 9) % 32 = ew /\ (packed.toNat / 2 ^ 14) % 512 = base /\ (packed.toNat / 2 ^ 23) = bl := by
  dsimp only; rw [pack_len_1280_val width base bl ew hw hb hbl hew, Int.toNat_natCast]
  generalize hm : width + ew + (width * 2 ^ 5 + (ew * 2 ^ 9 + (base * 2 ^ 14 + bl * 2 ^ 23))) = m
  have h5 : m / 2 ^ 5 = width + ew * 16 + base * 512 + bl * 262144 := by omega
  have h9 : m / 2 ^ 9 = ew + base * 32 + bl * 16384 := (by omega); have h14 : m / 2 ^ 14 = base + bl * 512 := by omega
  refine And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by rw [h5]; omega) (And.intro (by rw [h9]; omega) (And.intro (by rw [h14]; omega) (by omega))))))
private theorem pack_len_1280_z [AValModel] (bl ew : Nat) (hbl : bl < 131072) (hew : ew <= 16) :
    zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (AVal.int ((bl * 32 + ew : Nat) : Int)) =
      AVal.int ((ew + ew * 512 + bl * 8388608 : Nat) : Int) := open AlienNative in by
  have q := i64_eq ((bl * 32 + ew : Nat) : Int); rw [show AVal.int 0 = aOfI64 (Int64.ofInt 0) from rfl, q.1,
      zstd_fse_pack_len_1280_aval_bridge _ _ _ (lit_i64 0) (lit_i64 0) q.2.2, aOfI64]; congr 1
  rw [show ((ew + ew * 512 + bl * 8388608 : Nat) : Int) =
    (((0 + ew) + (0 * 2 ^ 5 + (ew * 2 ^ 9 + (0 * 2 ^ 14 + bl * 2 ^ 23))) : Nat) : Int) by congr 1; omega,
    <- pack_len_1280_val 0 0 bl ew (by omega) (by omega) hbl hew]
  simp only [AlienNative.zstd_fse_pack_len_1280, zstd_fse_pack_len_1280_typed, aFx61And, aFx61ShrLit, aFx61Add,
             aFx61ShlLit, aFx61Or, aFx61OfInt_toInt, q.2.1, show (Int64.ofInt 0).toInt = 0 from rfl,
             show (Int64.ofInt 31).toInt = 31 from rfl, aFxOrInt, aFxAddInt, aFxShlInt, aFxShrInt, aFxAndInt,
             alien_fxWrap_idemp]; rfl
theorem extracted_len_code_1280_lut_exact [AValModel] :
    (forall c : Fin 36, aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (c.val : Int))) /\
      aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
        AVal.int ((rfcLitExtra c.val + rfcLitExtra c.val * 512 + rfcLitBase c.val * 8388608 : Nat) : Int)) /\
    (forall c : Fin 53, aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (c.val : Int))) /\
      aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
        AVal.int ((rfcMatchExtra c.val + rfcMatchExtra c.val * 512 + rfcMatchBase c.val * 8388608 : Nat) : Int)) := by
  have hll : forall c : Fin 36, aVecRef zstd_fse_len_code_1280_vec (AVal.int (c.val : Int)) =
      zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (c.val : Int))) := fin_all
  have hml : forall c : Fin 53, aVecRef zstd_fse_len_code_1280_vec (AVal.int ((c.val + 64 : Nat) : Int)) =
      zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (c.val : Int))) := fin_all
  refine And.intro (fun c => And.intro (hll c) ?_) (fun c => And.intro (hml c) ?_)
  case refine_1 =>
    have b := literal_code_field_bounds c; rw [hll c, literal_code_matches_rfc8878 c.val c.isLt]
    exact pack_len_1280_z _ _ (by omega) b.1
  case refine_2 =>
    have b := match_code_field_bounds c; rw [hml c, match_code_matches_rfc8878 c.val c.isLt]
    exact pack_len_1280_z _ _ (by omega) b.1
theorem extracted_default_lut_1280_exact [AValModel] :
    (forall i : Fin 64, let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 0)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int (i.val : Int)) = zstd_fse_pack_len_1280
        (zstd_fse_fse_width raw) (zstd_fse_fse_base raw) (zstd_fse_literal_code (zstd_fse_fse_symbol raw))) /\
    (forall i : Fin 32, let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 1)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((i.val + 64 : Nat) : Int)) =
        zstd_fse_pack_off_1280 (zstd_fse_fse_symbol raw) (zstd_fse_fse_width raw) (zstd_fse_fse_base raw)) /\
    (forall i : Fin 64, let raw := aVecRef (zstd_fse_default_raw_vec (AVal.int 2)) (AVal.int (i.val : Int))
      aVecRef zstd_fse_default_lut_1280_vec (AVal.int ((i.val + 128 : Nat) : Int)) = zstd_fse_pack_len_1280
        (zstd_fse_fse_width raw) (zstd_fse_fse_base raw) (zstd_fse_match_code (zstd_fse_fse_symbol raw))) :=
  And.intro fin_all (And.intro fin_all fin_all)
theorem extracted_decorate_entry_1280_exact [AValModel] :
    (forall s : Fin 36, zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 0) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_literal_code (AVal.int (s.val : Int)))) /\
    (forall s : Fin 32, zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 1) =
        zstd_fse_pack_off_1280 (AVal.int (s.val : Int)) (AVal.int 0) (AVal.int 0) /\
      zstd_fse_pack_off_1280 (AVal.int (s.val : Int)) (AVal.int 0) (AVal.int 0) =
        AVal.int ((s.val + 2 ^ (s.val + 18) : Nat) : Int)) /\
    (forall s : Fin 53, zstd_fse_decorate_entry_1280 (AVal.int (s.val : Int)) (AVal.int 2) =
        zstd_fse_pack_len_1280 (AVal.int 0) (AVal.int 0) (zstd_fse_match_code (AVal.int (s.val : Int)))) /\
    zstd_fse_decorate_entry_1280 (AVal.int 36) (AVal.int 0) = AVal.int 0 /\
    zstd_fse_decorate_entry_1280 (AVal.int 32) (AVal.int 1) = AVal.int 0 /\
    zstd_fse_decorate_entry_1280 (AVal.int 53) (AVal.int 2) = AVal.int 0 :=
  And.intro fin_all (And.intro fin_all (And.intro fin_all (And.intro rfl (And.intro rfl rfl))))
end ZstdFseTypedPilot
#print axioms ZstdFseTypedPilot.aFxWrap_eq_self
#print axioms ZstdFseTypedPilot.aFxWrap_bounds
#print axioms ZstdFseTypedPilot.aIsFix_of_bounds
#print axioms ZstdFseTypedPilot.aIsFix_aFxWrap
#print axioms ZstdFseTypedPilot.aIn61_of_bounds
#print axioms ZstdFseTypedPilot.aRet61_of_bounds
#print axioms ZstdFseTypedPilot.aFxAndInt_nat
#print axioms ZstdFseTypedPilot.aFxOrInt_nat
#print axioms ZstdFseTypedPilot.aFxShlInt_nat
#print axioms ZstdFseTypedPilot.aFxShrInt_nat
#print axioms ZstdFseTypedPilot.aFxSubInt_nat
#print axioms ZstdFseTypedPilot.fse_entry_roundtrip
#print axioms ZstdFseTypedPilot.fse_unpack_aval_bridge
#print axioms ZstdFseTypedPilot.valid_fse_kind_iff
#print axioms ZstdFseTypedPilot.valid_fse_kind_rejects_oversized
#print axioms ZstdFseTypedPilot.literal_code_matches_rfc8878
#print axioms ZstdFseTypedPilot.literal_code_partitions_0_to_131071
#print axioms ZstdFseTypedPilot.literal_code_field_bounds
#print axioms ZstdFseTypedPilot.match_code_matches_rfc8878
#print axioms ZstdFseTypedPilot.match_code_partitions_3_to_131074
#print axioms ZstdFseTypedPilot.match_code_field_bounds
#print axioms ZstdFseTypedPilot.pack_len_entry_exact
#print axioms ZstdFseTypedPilot.pack_off_entry_exact
#print axioms ZstdFseTypedPilot.decorate_entry_rejects_oob_symbol
#print axioms ZstdFseTypedPilot.extracted_max_log_for_kind_sound
#print axioms ZstdFseTypedPilot.fse_spread_step_odd
#print axioms ZstdFseTypedPilot.fse_spread_step_coprime
#print axioms ZstdFseTypedPilot.extracted_fse_spread_step_coprime
#print axioms ZstdFseTypedPilot.step_to_returns_in_bounds
#print axioms ZstdFseTypedPilot.fse_transition_state_in_bounds
#print axioms ZstdFseTypedPilot.extracted_huff_gap_valid_kraft_complete
#print axioms ZstdFseTypedPilot.canonical_ranks_disjoint
#print axioms ZstdFseTypedPilot.disjoint_slots_implies_prefix_free
#print axioms ZstdFseTypedPilot.extracted_pack_tab2_meta_sound
#print axioms ZstdFseTypedPilot.pack_tab2_slot_exact
#print axioms ZstdFseTypedPilot.huff_shifted_cursor_and_sentinel_exact
#print axioms ZstdFseTypedPilot.huff_split_tab2_meta2_pack_exact
#print axioms ZstdFseTypedPilot.quad4_u32_pair_exact
#print axioms ZstdFseTypedPilot.extracted_bits_at_zero_returns_zero
#print axioms ZstdFseTypedPilot.pack_len_1280_exact
#print axioms ZstdFseTypedPilot.extracted_len_code_1280_lut_exact
#print axioms ZstdFseTypedPilot.extracted_default_lut_1280_exact
#print axioms ZstdFseTypedPilot.extracted_decorate_entry_1280_exact
