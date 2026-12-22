-- Lean 4.36.0 (Init-only) proofs for RFC 8878 Zstandard sequence execution, repeat-offset
-- machine, match-copy periodicity, DoS budgets, and frame/block header validation over
-- `ZstdFrameExtracted`.
import AlienPrelude
import AlienTypedPrelude
import AlienSimp
import ZstdFrameExtracted

namespace ZstdSeqFrameProof

open AlienPrelude AlienTypedPrelude AlienSimp ZstdFrameExtracted
set_option linter.unusedSectionVars false
variable [AValModel]
private theorem fxW (x : Int) (h1 : -(2 ^ 60 : Int) <= x) (h2 : x < 2 ^ 60) : aFxWrap x = x :=
  alien_fxWrap_of_bounds (And.intro (by unfold aFxHalf; omega) (by unfold aFxHalf; omega))
private theorem fxW_n (n : Nat) (h : n < 2 ^ 60) : aFxWrap (n : Int) = (n : Int) := alien_fxWrap_ofNat (by omega)
private theorem fxIs_n (n : Nat) (h : n < 2 ^ 60) : aIsFix (n : Int) = true :=
  alien_isFix_of_bounds (And.intro (by unfold aFxHalf; omega) (by unfold aFxHalf; omega))
private theorem fxIn_n (n : Nat) (h : n < 2 ^ 60) : aIn61 (AVal.int (n : Int)) = true :=
  alien_in61_of_bounds (And.intro (by unfold aFxHalf; omega) (by unfold aFxHalf; omega))
private theorem fxRet_i (x : Int) (h1 : -(2 ^ 60 : Int) <= x) (h2 : x < 2 ^ 60) : aRet61 (AVal.int x) = AVal.int x :=
  alien_ret61_of_bounds (And.intro (by unfold aFxHalf; omega) (by unfold aFxHalf; omega))
private theorem fxAdd_n (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a + b < 2 ^ 60) :
    aFxAddInt (a : Int) (b : Int) = ((a + b : Nat) : Int) := by
  simp only [aFxAddInt, fxW_n a ha, fxW_n b hb, <- Int.natCast_add, fxW_n (a + b) hab]
private theorem fxSub_n (a b : Nat) (ha : a < 2 ^ 60) (hb : b <= a) :
    aFxSubInt (a : Int) (b : Int) = ((a - b : Nat) : Int) := by
  simp only [aFxSubInt, fxW_n a ha, fxW_n b (by omega),
    show (a : Int) - (b : Int) = ((a - b : Nat) : Int) by omega, fxW_n (a - b) (by omega)]
private theorem fxMul_n (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a * b < 2 ^ 60) :
    aFxMulInt (a : Int) (b : Int) = ((a * b : Nat) : Int) := by
  simp only [aFxMulInt, fxW_n a ha, fxW_n b hb, <- Int.natCast_mul, fxW_n (a * b) hab]
private theorem fxAnd_n (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxAndInt (a : Int) (b : Int) = ((a &&& b : Nat) : Int) := by
  have hle : a &&& b <= a := Nat.and_le_left
  simp only [aFxAndInt, show (a : Int) = Int.ofNat a from rfl, show (b : Int) = Int.ofNat b from rfl,
    alien_emod_aFxModVal_ofNat (by omega : a < 1152921504606846976),
    alien_emod_aFxModVal_ofNat (by omega : b < 1152921504606846976),
    alien_fxWrap_ofNat (by omega : a &&& b < 1152921504606846976)]; rfl
private theorem fxShl_n (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) (hr : a * 2 ^ k < 2 ^ 60) :
    aFxShlInt (a : Int) (k : Int) = ((a <<< k : Nat) : Int) := by
  have hsh : a <<< k = a * 2 ^ k := Nat.shiftLeft_eq a k
  have hkM : Int.emod (k : Int) 64 = (k : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  unfold aFxShlInt; rw [show (a : Int) = Int.ofNat a from rfl, alien_emod_aFxModVal_ofNat (by omega),
    fxW_n k (by omega), hkM, Int.toNat_natCast, alien_fxWrap_ofNat (by omega : a <<< k < 1152921504606846976)]; rfl
private theorem fxShr_n (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) :
    aFxShrInt (a : Int) (k : Int) = ((a >>> k : Nat) : Int) := by
  have hle : a / 2 ^ k <= a := Nat.div_le_self a (2 ^ k)
  have hkM : Int.emod (k : Int) 64 = (k : Int) := Int.emod_eq_of_lt (by omega) (by omega)
  have hdiv : Int.fdiv (a : Int) ((2 : Int) ^ k) = ((a / 2 ^ k : Nat) : Int) := by
    rw [show (2 : Int) ^ k = ((2 ^ k : Nat) : Int) from (Int.natCast_pow 2 k).symm,
      alien_fdiv_pos_eq _ _ (Int.natCast_nonneg _)]; rfl
  unfold aFxShrInt; rw [fxW_n a ha, fxW_n k (by omega), hkM, Int.toNat_natCast]; dsimp only
  rw [hdiv, <- Nat.shiftRight_eq_div_pow, fxW_n (a >>> k) (by rw [Nat.shiftRight_eq_div_pow]; omega)]
private theorem fxAdd_av (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a + b < 2 ^ 60) :
    aFxAdd (AVal.int a) (AVal.int b) = AVal.int ((a + b : Nat) : Int) := by
  simp only [aFxAdd, fxIs_n a ha, fxIs_n b hb, Bool.and_self, ite_true, fxAdd_n a b ha hb hab]
private theorem fxSub_av (a b : Nat) (ha : a < 2 ^ 60) (hb : b <= a) :
    aFxSub (AVal.int a) (AVal.int b) = AVal.int ((a - b : Nat) : Int) := by
  simp only [aFxSub, fxIs_n a ha, fxIs_n b (by omega), Bool.and_self, ite_true, fxSub_n a b ha hb]
private theorem fxMul_av (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) (hab : a * b < 2 ^ 60) :
    aFxMul (AVal.int a) (AVal.int b) = AVal.int ((a * b : Nat) : Int) := by
  simp only [aFxMul, fxIs_n a ha, fxIs_n b hb, Bool.and_self, ite_true, fxMul_n a b ha hb hab]
private theorem fxAnd_av (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxAnd (AVal.int a) (AVal.int b) = AVal.int ((a &&& b : Nat) : Int) := by
  simp only [aFxAnd, fxIs_n a ha, fxIs_n b hb, Bool.and_self, ite_true, fxAnd_n a b ha hb]
private theorem fxShl_av (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) (hr : a * 2 ^ k < 2 ^ 60) :
    aFxShl (AVal.int a) (AVal.int k) = AVal.int ((a <<< k : Nat) : Int) := by
  simp only [aFxShl, fxIs_n a ha, fxIs_n k (by omega), Bool.and_self, ite_true, fxShl_n a k ha hk hr]
private theorem fxShr_av (a k : Nat) (ha : a < 2 ^ 60) (hk : k < 64) :
    aFxShr (AVal.int a) (AVal.int k) = AVal.int ((a >>> k : Nat) : Int) := by
  simp only [aFxShr, fxIs_n a ha, fxIs_n k (by omega), Bool.and_self, ite_true, fxShr_n a k ha hk]
private theorem fxGt_av (a b : Nat) (ha : a < 2 ^ 60) (hb : b < 2 ^ 60) :
    aFxGt (AVal.int a) (AVal.int b) = aBool (decide ((a : Int) > (b : Int))) := by
  simp only [aFxGt, fxIs_n a ha, fxIs_n b hb, Bool.and_self, ite_true]
private theorem pack_or_add (lo hi k : Nat) (hlo : lo < 2 ^ k) : (lo ||| (hi <<< k)) = lo + hi * 2 ^ k := by
  apply Nat.eq_of_testBit_eq; intro i
  rw [Nat.testBit_or, Nat.testBit_shiftLeft,
    show lo + hi * 2 ^ k = 2 ^ k * hi + lo by rw [Nat.add_comm, Nat.mul_comm], Nat.testBit_two_pow_mul_add hi hlo]
  by_cases h : i < k
  . simp [h, show Not (k <= i) by omega]
  . have hlt : lo < 2 ^ i := Nat.lt_of_lt_of_le hlo (Nat.pow_le_pow_right (by decide) (by omega))
    simp [h, show k <= i by omega, Nat.testBit_lt_two_pow hlt]
private theorem unpack_pair (a b : Nat) (ha : a < 2 ^ 28) :
    ((a ||| (b <<< 28)) &&& 268435455) = a /\ ((a ||| (b <<< 28)) >>> 28) = b := by
  have hp := pack_or_add a b 28 ha
  have hm : (a ||| (b <<< 28)) &&& 268435455 = (a ||| (b <<< 28)) % 2 ^ 28 := by
    simpa using Nat.and_two_pow_sub_one_eq_mod (a ||| (b <<< 28)) 28
  rw [hm, Nat.shiftRight_eq_div_pow, hp]; omega
private theorem u32_lanes (a b c d : Nat) (ha : a < 256) (hb : b < 256) (hc : c < 256) (hd : d < 256) :
    let w := a + 256 * b + 65536 * c + 16777216 * d
    w % 256 = a /\ (w / 256) % 256 = b /\ (w / 65536) % 256 = c /\ (w / 16777216) % 256 = d := by
  dsimp only
  rw [show (a + 256 * b + 65536 * c + 16777216 * d) / 256 = b + 256 * c + 65536 * d by omega,
    show (a + 256 * b + 65536 * c + 16777216 * d) / 65536 = c + 256 * d by omega,
    show (a + 256 * b + 65536 * c + 16777216 * d) / 16777216 = d by omega]
  exact And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (by omega)))
def rfcWindowSize (wd : Nat) : Nat :=
  let exp := wd / 8; let mant := wd % 8; let base := 2 ^ (10 + exp); base + (base / 8) * mant
theorem window_size_exact_and_bounds (wd : Nat) (hwd : wd < 256) :
    zstd_window_size_typed (wd : Int) = (rfcWindowSize wd : Int) ∧
    1024 ≤ rfcWindowSize wd ∧
    rfcWindowSize wd ≤ 4123168604160 := by
  have hp_le : 2 ^ (10 + wd / 8) <= 2 ^ 41 := Nat.pow_le_pow_right (by decide) (by omega)
  have hp_ge : 2 ^ 10 <= 2 ^ (10 + wd / 8) := Nat.pow_le_pow_right (by decide) (by omega)
  have hprod : (2 ^ (10 + wd / 8) / 8) * (wd % 8) <= (2 ^ 41 / 8) * 7 :=
    Nat.mul_le_mul (Nat.div_le_div_right hp_le) (by omega)
  refine And.intro ?_ (And.intro (by unfold rfcWindowSize; dsimp only; omega)
    (by unfold rfcWindowSize; dsimp only; omega))
  unfold zstd_window_size_typed rfcWindowSize; dsimp only
  rw [show (3 : Int) = ((3 : Nat) : Int) from rfl, show (10 : Int) = ((10 : Nat) : Int) from rfl,
    show (1 : Int) = ((1 : Nat) : Int) from rfl, show (7 : Int) = ((7 : Nat) : Int) from rfl,
    fxShr_n wd 3 (by omega) (by omega), Nat.shiftRight_eq_div_pow wd 3,
    fxAdd_n 10 (wd / 8) (by omega) (by omega) (by omega),
    fxShl_n 1 (10 + wd / 8) (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul,
    fxShr_n _ 3 (by omega) (by omega),
    show (2 ^ (10 + wd / 8)) >>> 3 = 2 ^ (10 + wd / 8) / 8 from Nat.shiftRight_eq_div_pow _ 3,
    fxAnd_n wd 7 (by omega) (by omega), show wd &&& 7 = wd % 8 by simpa using Nat.and_two_pow_sub_one_eq_mod wd 3,
    fxMul_n _ _ (by omega) (by omega) (by omega), fxAdd_n _ _ (by omega) (by omega) (by omega)]
theorem window_size_monotone (w1 w2 : Nat) (h1 : w1 ≤ w2) :
    rfcWindowSize w1 ≤ rfcWindowSize w2 := by
  unfold rfcWindowSize; dsimp only
  by_cases hq : w1 / 8 = w2 / 8
  . rw [hq]; exact Nat.add_le_add_left (Nat.mul_le_mul_left _ (by omega)) _
  . have hp1 : 2 ^ (10 + w1 / 8) * 2 = 2 ^ (10 + (w1 / 8 + 1)) := by
      rw [show 10 + (w1 / 8 + 1) = (10 + w1 / 8) + 1 by omega, Nat.pow_succ]
    have hp2 : 2 ^ (10 + (w1 / 8 + 1)) <= 2 ^ (10 + w2 / 8) := Nat.pow_le_pow_right (by decide) (by omega)
    have h8 : 8 * (2 ^ (10 + w1 / 8) / 8) <= 2 ^ (10 + w1 / 8) := Nat.mul_div_le _ 8
    have h7 : (2 ^ (10 + w1 / 8) / 8) * (w1 % 8) <= (2 ^ (10 + w1 / 8) / 8) * 7 := Nat.mul_le_mul_left _ (by omega)
    have hpos : 0 < 2 ^ (10 + w1 / 8) := Nat.two_pow_pos _; omega
theorem window_size_aval_bridge (wd : Nat) (hwd : wd < 256) :
    zstd_window_size (AVal.int (wd : Int)) = AVal.int (rfcWindowSize wd : Int) := by
  have hp_le : 2 ^ (10 + wd / 8) <= 2 ^ 41 := Nat.pow_le_pow_right (by decide) (by omega)
  have hprod : (2 ^ (10 + wd / 8) / 8) * (wd % 8) <= (2 ^ 41 / 8) * 7 :=
    Nat.mul_le_mul (Nat.div_le_div_right hp_le) (by omega)
  unfold zstd_window_size
  rw [fxIn_n wd (by omega), alien_aGuard_true,
    show (3 : Int) = ((3 : Nat) : Int) from rfl, show (10 : Int) = ((10 : Nat) : Int) from rfl,
    show (1 : Int) = ((1 : Nat) : Int) from rfl, show (7 : Int) = ((7 : Nat) : Int) from rfl,
    fxShr_av wd 3 (by omega) (by omega), Nat.shiftRight_eq_div_pow wd 3,
    fxAdd_av 10 (wd / 8) (by omega) (by omega) (by omega),
    fxShl_av 1 (10 + wd / 8) (by omega) (by omega) (by omega), Nat.shiftLeft_eq, Nat.one_mul]
  dsimp only
  rw [fxShr_av _ 3 (by omega) (by omega),
    show (2 ^ (10 + wd / 8)) >>> 3 = 2 ^ (10 + wd / 8) / 8 from Nat.shiftRight_eq_div_pow _ 3,
    fxAnd_av wd 7 (by omega) (by omega), show wd &&& 7 = wd % 8 by simpa using Nat.and_two_pow_sub_one_eq_mod wd 3,
    fxMul_av _ _ (by omega) (by omega) (by omega), fxAdd_av _ _ (by omega) (by omega) (by omega)]
  exact fxRet_i (rfcWindowSize wd : Int) (by omega) (by unfold rfcWindowSize; dsimp only; omega)
theorem clamp_hint_bounds (hint : Int) (hlo : -(2 ^ 60 : Int) ≤ hint) (hhi : hint < 2 ^ 60) :
    0 ≤ zstd_seq_clamp_hint_typed hint ∧ zstd_seq_clamp_hint_typed hint ≤ 67108864 := by
  unfold zstd_seq_clamp_hint_typed
  rw [fxW hint hlo hhi, fxW 0 (by omega) (by omega), fxW 67108864 (by omega) (by omega)]
  split <;> (try split) <;> omega
private theorem aLeNat_lt_pow (bs : List UInt8) : aLeNat bs < 256 ^ bs.length := by
  induction bs with
  | nil => simp [aLeNat]
  | cons b tl ih => simp only [aLeNat, List.length_cons, Nat.pow_succ]; have := b.toNat_lt; omega
theorem skip_frame_in_safety (bs : List UInt8) (p send : Nat)
    (hsend_le : send ≤ bs.length) (hsend_lt : send + 8 < 2 ^ 60) (hp_lt : p + 8 < 2 ^ 60) :
    (p + 8 > send → zstd_skip_frame_in (AVal.str bs) (AVal.int p) (AVal.int send) = AVal.int (-1)) ∧
    (p + 8 ≤ send →
      let sz := aLeNat ((bs.drop (p + 4)).take 4)
      (sz > send - (p + 8) →
        zstd_skip_frame_in (AVal.str bs) (AVal.int p) (AVal.int send) = AVal.int (-1)) ∧
      (sz ≤ send - (p + 8) →
        zstd_skip_frame_in (AVal.str bs) (AVal.int p) (AVal.int send) = AVal.int ((p + 8 + sz : Nat) : Int) ∧
        p + 8 ≤ p + 8 + sz ∧ p + 8 + sz ≤ send)) := by
  have hm1 : aRet61 (AVal.int (-1)) = AVal.int (-1) := fxRet_i (-1) (by omega) (by omega)
  have h1 : zstd_skip_frame_in (AVal.str bs) (AVal.int p) (AVal.int send) =
      aRet61 (if decide (((p + 8 : Nat) : Int) > (send : Int)) = true then AVal.int (-1)
        else let sz := aBytesU32At (AVal.str bs) (AVal.int ((p + 4 : Nat) : Int))
             if aTruth (aFxGt sz (aFxSub (AVal.int send) (AVal.int ((p + 8 : Nat) : Int)))) = true
             then AVal.int (-1) else aFxAdd (AVal.int ((p + 8 : Nat) : Int)) sz) := by
    unfold zstd_skip_frame_in
    rw [show aIsStr (AVal.str bs) = true from rfl, alien_aGuardTy_true, fxIn_n p (by omega), fxIn_n send (by omega),
      alien_aGuard_true, alien_aGuard_true, show (8 : Int) = ((8 : Nat) : Int) from rfl,
      show (4 : Int) = ((4 : Nat) : Int) from rfl, fxAdd_av p 8 (by omega) (by omega) (by omega),
      fxAdd_av p 4 (by omega) (by omega) (by omega), fxGt_av (p + 8) send (by omega) (by omega),
      show aTruth (aBool _) = _ from aTruth_aOfBool _]
  refine And.intro (fun h => by
    rw [h1]; simp only [decide_eq_true (by omega : ((p + 8 : Nat) : Int) > (send : Int)), ite_true, hm1])
    (fun hok => ?_)
  let sz := aLeNat ((bs.drop (p + 4)).take 4)
  have hsz_lt : sz < 2 ^ 32 := by
    have := aLeNat_lt_pow ((bs.drop (p + 4)).take 4)
    have : 256 ^ ((bs.drop (p + 4)).take 4).length <= 256 ^ 4 :=
      Nat.pow_le_pow_right (by decide) (List.length_take_le _ _)
    have : 256 ^ 4 = 2 ^ 32 := by decide
    omega
  have hload : aBytesU32At (AVal.str bs) (AVal.int ((p + 4 : Nat) : Int)) = AVal.int (sz : Int) := by
    simp only [aBytesU32At, aBytesLoad, fxIs_n (p + 4) (by omega), Bool.not_true, Bool.false_eq_true, ite_false,
      Int.toNat_natCast, show Not (((p + 4 : Nat) : Int) < 0 \/ bs.length < p + 4 + 4) by omega]; rfl
  have h2 : zstd_skip_frame_in (AVal.str bs) (AVal.int p) (AVal.int send) =
      aRet61 (if decide ((sz : Int) > ((send - (p + 8) : Nat) : Int)) = true then AVal.int (-1)
              else aFxAdd (AVal.int ((p + 8 : Nat) : Int)) (AVal.int (sz : Int))) := by
    rw [h1]; simp only [decide_eq_false (by omega : Not (((p + 8 : Nat) : Int) > (send : Int))),
      Bool.false_eq_true, ite_false, hload]
    rw [fxSub_av send (p + 8) (by omega) hok, fxGt_av sz (send - (p + 8)) (by omega) (by omega),
      show aTruth (aBool _) = _ from aTruth_aOfBool _]
  refine And.intro (fun hb => by
    rw [h2]; simp only [decide_eq_true (by omega : (sz : Int) > ((send - (p + 8) : Nat) : Int)), ite_true, hm1])
    (fun hf => And.intro ?_ (And.intro (by omega) (by omega)))
  rw [h2]; simp only [decide_eq_false (by omega : Not ((sz : Int) > ((send - (p + 8) : Nat) : Int))),
    Bool.false_eq_true, ite_false, fxAdd_av (p + 8) sz (by omega) (by omega) (by omega)]
  exact fxRet_i ((p + 8 + sz : Nat) : Int) (by omega) (by omega)
theorem block_limit_never_decodes (sb : ZstdSeqSeqblock) (o : List UInt8) (q r e : Int) :
    zstd_seq_block_limit_typed sb ≠ ZstdSeqStreamemit.zstd_seq_sdecoded o q r e := by
  unfold zstd_seq_block_limit_typed; cases sb.output_limit <;> simp
theorem after_block_iff_finish (last : Bool) (endPos : Int) (ent : ZstdSeqEntropy) (budget : Int) :
    (last = true → zstd_after_block_typed last endPos ent budget =
      ZstdSeqCursor.zstd_seq_finish endPos budget) ∧
    (last = false → zstd_after_block_typed last endPos ent budget =
      ZstdSeqCursor.zstd_seq_atblock endPos ent budget) := by
  cases last <;> simp [zstd_after_block_typed]
theorem extracted_block_max_for_frame_exact (one : Bool) (win : Int)
    (hwin : -(2 ^ 60 : Int) ≤ win ∧ win < 2 ^ 60) :
    (one = true → zstd_block_max_for_frame_typed one win = 131072) ∧
    (one = false → zstd_block_max_for_frame_typed one win = if win < 131072 then win else 131072) := by
  cases one with
  | true => exact And.intro (fun _ => rfl) (fun h => Bool.noConfusion h)
  | false =>
    refine And.intro (fun h => Bool.noConfusion h) (fun _ => ?_)
    unfold zstd_block_max_for_frame_typed compress_bytes_min_size_typed
    rw [fxW win hwin.1 hwin.2, fxW 131072 (by omega) (by omega)]; by_cases h : win < 131072 <;> simp [h]
theorem extracted_validate_block_header_sound (kind n max cmax endPos send : Int)
    (hk : -(2 ^ 60 : Int) ≤ kind ∧ kind < 2 ^ 60)
    (hn : -(2 ^ 60 : Int) ≤ n ∧ n < 2 ^ 60)
    (hmax : -(2 ^ 60 : Int) ≤ max ∧ max < 2 ^ 60)
    (hcmax : -(2 ^ 60 : Int) ≤ cmax ∧ cmax < 2 ^ 60)
    (hend : -(2 ^ 60 : Int) ≤ endPos ∧ endPos < 2 ^ 60)
    (hsend : -(2 ^ 60 : Int) ≤ send ∧ send < 2 ^ 60) :
    let st := zstd_validate_block_header_typed kind n max cmax endPos send
    let lim := if kind = 2 then cmax else max
    (kind = 3 → st = 1) ∧
    (kind ≠ 3 ∧ (n > lim ∨ endPos > send) → st = 2) ∧
    (kind ≠ 3 ∧ n ≤ lim ∧ endPos ≤ send → st = 0) := by
  dsimp only; unfold zstd_validate_block_header_typed zstd_seq_validate_block_header_typed
  rw [fxW kind hk.1 hk.2, fxW n hn.1 hn.2, fxW endPos hend.1 hend.2, fxW send hsend.1 hsend.2,
    fxW 2 (by omega) (by omega), fxW 3 (by omega) (by omega),
    show aFxWrap (if _h : kind = 2 then cmax else max) = if kind = 2 then cmax else max by
      by_cases h2 : kind = 2 <;> simp only [h2, dite_true, dite_false, ite_true, ite_false]
      . exact fxW cmax hcmax.1 hcmax.2
      . exact fxW max hmax.1 hmax.2]
  refine And.intro (fun h3 => by simp [h3])
    (And.intro (fun h => by cases h.2 with | inl h1 => simp [h.1, h1] | inr h2 => simp [h.1, h2])
      (fun h => by simp [h.1, show Not (n > if kind = 2 then cmax else max) by omega,
        show Not (endPos > send) by omega]))
theorem extracted_validate_frame_params_sound (typed one : Bool) (n win cap winCap id dictId : Int)
    (hn : -(2 ^ 60 : Int) ≤ n ∧ n < 2 ^ 60)
    (hwin : -(2 ^ 60 : Int) ≤ win ∧ win < 2 ^ 60)
    (hcap : -(2 ^ 60 : Int) ≤ cap ∧ cap < 2 ^ 60)
    (hwcap : -(2 ^ 60 : Int) ≤ winCap ∧ winCap < 2 ^ 60)
    (hid : -(2 ^ 60 : Int) ≤ id ∧ id < 2 ^ 60)
    (hdid : -(2 ^ 60 : Int) ≤ dictId ∧ dictId < 2 ^ 60) :
    let st := zstd_validate_frame_params_typed typed one n win cap winCap id dictId
    (typed = true ∧ id ≠ 0 → st = 1) ∧
    (st = 0 → n ≤ cap ∧ win ≤ winCap ∧ (id = 0 ∨ (typed = false ∧ id = dictId))) ∧
    ((typed = false ∨ id = 0) ∧ n ≤ cap ∧ win ≤ winCap ∧ (id = 0 ∨ id = dictId) → st = 0) := by
  dsimp only; unfold zstd_validate_frame_params_typed
  rw [fxW n hn.1 hn.2, fxW win hwin.1 hwin.2, fxW cap hcap.1 hcap.2, fxW winCap hwcap.1 hwcap.2,
    fxW id hid.1 hid.2, fxW dictId hdid.1 hdid.2, fxW 0 (by omega) (by omega)]
  refine And.intro (fun h => by simp [h.1, decide_eq_false h.2]) (And.intro (fun h0 => ?_) (fun h => ?_))
  . repeat (split at h0; first | omega | skip)
    refine And.intro (by omega) (And.intro (by omega) ?_)
    by_cases hi : id = 0
    . exact Or.inl hi
    . right; cases typed <;> by_cases hd : id = dictId <;> simp_all
  . have hc1 : Not ((typed && !decide (id = 0)) = true) := by rcases h.1 with rfl | rfl <;> simp
    have hc6 : Not ((!decide (id = 0) && !decide (id = dictId)) = true) := by rcases h.2.2.2 with rfl | rfl <;> simp
    simp [hc1, hc6, show Not (n > cap) by omega, show Not (win > winCap) by omega]
theorem extracted_next_u8_cap_amortized (usable req : Nat)
    (hu : usable < 2 ^ 30) (hr : req < 2 ^ 30) :
    let nc := zstd_seq_next_u8_cap_typed (usable : Int) (req : Int)
    (req : Int) ≤ nc ∧
    (Nat.min (2 * Nat.max usable 64) 67239936 : Int) ≤ nc ∧
    nc ≤ (Nat.max req 67239936 : Int) := by
  let base := Nat.max usable 64; let capN := Nat.min (2 * base) 67239936
  have hbase_lt : base < 2 ^ 30 := by simp only [base, Nat.max_def]; split <;> omega
  have hif_base : (if _h : (usable : Int) < 64 then (64 : Int) else (usable : Int)) = (base : Int) := by
    simp only [base, Nat.max_def]; by_cases h : usable < 64
    . simp [show (usable : Int) < 64 by omega, show usable <= 64 by omega]
    . simp only [show Not ((usable : Int) < 64) by omega, dite_false]; split <;> omega
  have hdbl : aFxShlInt (base : Int) 1 = ((2 * base : Nat) : Int) := by
    rw [show (1 : Int) = ((1 : Nat) : Int) from rfl, fxShl_n base 1 (by omega) (by omega) (by omega),
      Nat.shiftLeft_eq, Nat.pow_one, Nat.mul_comm]
  have hcap_eq : (if _h : ((2 * base : Nat) : Int) > 67239936 then (67239936 : Int)
                  else ((2 * base : Nat) : Int)) = (capN : Int) := by
    simp only [capN, Nat.min_def]; by_cases h : 2 * base > 67239936
    . simp only [show ((2 * base : Nat) : Int) > 67239936 by omega, show Not (2 * base <= 67239936) by omega,
        dite_true, ite_false]; rfl
    . simp only [show Not (((2 * base : Nat) : Int) > 67239936) by omega, show 2 * base <= 67239936 by omega,
        dite_false, ite_true]
  dsimp only; unfold zstd_seq_next_u8_cap_typed; dsimp only
  rw [fxW_n usable (by omega), fxW 64 (by omega) (by omega), hif_base, hdbl, fxW_n (2 * base) (by omega),
    fxW 67239936 (by omega) (by omega), fxW_n req (by omega), hcap_eq,
    fxW_n capN (by simp only [capN, Nat.min_def]; split <;> omega)]
  have hm1 : req <= Nat.max req 67239936 := Nat.le_max_left _ _
  have hm2 : 67239936 <= Nat.max req 67239936 := Nat.le_max_right _ _
  have hcl : capN <= 67239936 := Nat.min_le_right _ _
  rw [show (Nat.min (2 * Nat.max usable 64) 67239936 : Int) = (capN : Int) from rfl]; split <;> omega
theorem extracted_charge_work_ok_sound (chargeD empty : Bool) (d0 e0 : Nat)
    (hd : d0 < 2 ^ 30) (he : e0 < 2 ^ 30) :
    let ok := zstd_seq_charge_work_ok_p_typed chargeD empty (d0 : Int) (e0 : Int)
    (ok = true ↔ (chargeD = false ∨ 1 ≤ d0) ∧ (empty = false ∨ 1 ≤ e0)) ∧
    (ok = true → (chargeD = true ∨ empty = true) →
      (if chargeD then d0 - 1 else d0) + (if empty then e0 - 1 else e0) < d0 + e0) := by
  have hsubd : aFxSubInt (d0 : Int) 1 = (d0 : Int) - 1 := by
    unfold aFxSubInt; rw [fxW_n d0 (by omega), fxW 1 (by omega) (by omega)]; exact fxW _ (by omega) (by omega)
  have hsube1 : aFxSubInt (e0 : Int) 1 = (e0 : Int) - 1 := by
    unfold aFxSubInt; rw [fxW_n e0 (by omega), fxW 1 (by omega) (by omega)]; exact fxW _ (by omega) (by omega)
  have hsube0 : aFxSubInt (e0 : Int) 0 = (e0 : Int) := by
    unfold aFxSubInt; rw [fxW_n e0 (by omega), fxW 0 (by omega) (by omega), Int.sub_zero]; exact fxW_n e0 (by omega)
  dsimp only; unfold zstd_seq_charge_work_ok_p_typed; dsimp only
  cases chargeD <;> cases empty <;>
    simp only [Bool.false_eq_true, dite_true, dite_false, ite_true, ite_false, hsubd, hsube1, hsube0,
      fxW_n d0 (by omega), fxW_n e0 (by omega), fxW ((d0 : Int) - 1) (by omega) (by omega),
      fxW ((e0 : Int) - 1) (by omega) (by omega), fxW 0 (by omega) (by omega), Bool.not_true, Bool.not_false,
      Bool.true_or, Bool.false_or, Bool.true_and, Bool.and_eq_true, decide_eq_true_eq]
  . exact And.intro (Iff.intro (fun _ => And.intro (Or.inl trivial) (Or.inl trivial)) (fun _ => by omega))
      (fun _ h => by rcases h with h | h <;> cases h)
  . exact And.intro (Iff.intro (fun _ => And.intro (Or.inl trivial) (Or.inr (by omega)))
      (fun h => by rcases h.2 with h2 | h2; cases h2; omega)) (fun _ _ => by omega)
  . exact And.intro (Iff.intro (fun _ => And.intro (Or.inr (by omega)) (Or.inl trivial))
      (fun h => by rcases h.1 with h1 | h1; cases h1; omega)) (fun _ _ => by omega)
  . exact And.intro (Iff.intro (fun h => And.intro (Or.inr (by omega)) (Or.inr (by omega)))
      (fun h => And.intro (by rcases h.1 with h1 | h1; cases h1; omega)
        (by rcases h.2 with h2 | h2; cases h2; omega))) (fun h _ => by omega)
def rfcRepeatStep (v l r1 r2 r3 : Nat) : Prod Int (Prod Nat (Prod Nat Nat)) :=
  if v > 3 then ((v - 3 : Nat), (v - 3), r1, r2)
  else let rep := v + (if l = 0 then 1 else 0)
       if rep = 1 then (r1, r1, r2, r3) else if rep = 2 then (r2, r2, r1, r3)
       else if rep = 3 then (r3, r3, r1, r2) else ((r1 : Int) - 1, r1 - 1, r1, r2)
theorem extracted_repeat_step_matches_rfc8878 (v l r1 r2 r3 : Nat)
    (hv : 1 ≤ v) (hv_lt : v < 2 ^ 32) (hl : l < 2 ^ 30)
    (hr1 : r1 < 2 ^ 30) (hr2 : r2 < 2 ^ 30) (hr3 : r3 < 2 ^ 30) :
    let rep := zstd_seq_resolve_offset_rep_typed (v : Int) (l : Int)
    let dist := zstd_seq_resolve_offset_dist_typed (v : Int) rep (r1 : Int) (r2 : Int) (r3 : Int)
    let r2' := zstd_seq_next_repeat_c_typed rep (r1 : Int) (r2 : Int)
    let r3' := zstd_seq_next_repeat_d_typed rep (r2 : Int) (r3 : Int)
    let (edist, _, er2', er3') := rfcRepeatStep v l r1 r2 r3
    dist = edist ∧ r2' = (er2' : Int) ∧ r3' = (er3' : Int) := by
  have _ := hr2; have _ := hr3
  dsimp only; unfold zstd_seq_resolve_offset_rep_typed zstd_seq_resolve_offset_dist_typed
    zstd_seq_next_repeat_c_typed zstd_seq_next_repeat_d_typed rfcRepeatStep
  rw [fxW_n v (by omega), fxW_n l (by omega), fxW 0 (by omega) (by omega), fxW 3 (by omega) (by omega)]
  by_cases hgt : v > 3
  . have hsub : aFxSubInt (v : Int) 3 = ((v - 3 : Nat) : Int) := fxSub_n v 3 (by omega) (by omega)
    simp only [hgt, show (v : Int) > 3 by omega, ite_true, dite_true, hsub,
      fxW 4 (by omega) (by omega), fxW 1 (by omega) (by omega), fxW 2 (by omega) (by omega),
      show Not ((4 : Int) = 1) by decide, show Not ((4 : Int) <= 2) by decide, dite_false]
    exact And.intro trivial (And.intro trivial trivial)
  . have hinc : (if _h : (l : Int) = 0 then (1 : Int) else 0) = ((if l = 0 then 1 else 0 : Nat) : Int) := by
      by_cases hl0 : l = 0 <;> simp [hl0]
    simp only [hgt, show Not ((v : Int) > 3) by omega, ite_false, dite_false, hinc]
    let incN := if l = 0 then 1 else 0
    have hinc_le : incN <= 1 := by dsimp only [incN]; by_cases hl0 : l = 0 <;> simp [hl0]
    have hadd : aFxAddInt (v : Int) (incN : Int) = ((v + incN : Nat) : Int) :=
      fxAdd_n v incN (by omega) (by omega) (by omega)
    have hsub1 : aFxSubInt (r1 : Int) 1 = (r1 : Int) - 1 := by
      unfold aFxSubInt; rw [fxW_n r1 (by omega), fxW 1 (by omega) (by omega)]; exact fxW _ (by omega) (by omega)
    have hrp : v + incN = 1 \/ v + incN = 2 \/ v + incN = 3 \/ v + incN = 4 := by omega
    have h1 := fxW 1 (by omega) (by omega); have h2 := fxW 2 (by omega) (by omega)
    have h3 := fxW 3 (by omega) (by omega); have h4 := fxW 4 (by omega) (by omega)
    rcases hrp with h | h | h | h
    . simp only [incN, hadd, h, show ((1 : Nat) : Int) = 1 from rfl, h1, h2, hsub1]; simp
    . simp only [incN, hadd, h, show ((2 : Nat) : Int) = 2 from rfl, h1, h2, hsub1]; simp
    . simp only [incN, hadd, h, show ((3 : Nat) : Int) = 3 from rfl, h1, h2, h3, hsub1]; simp
    . simp only [incN, hadd, h, show ((4 : Nat) : Int) = 4 from rfl, h1, h2, h4, hsub1]; simp
def packedCdStep (v l a cd : Nat) : Prod Int Nat :=
  let c := cd &&& 268435455; let d := cd >>> 28
  if v > 3 then ((v - 3 : Nat), a ||| (c <<< 28))
  else let rep := v + (if l = 0 then 1 else 0)
       if rep = 1 then (a, cd) else if rep = 2 then (c, a ||| (d <<< 28))
       else ((if rep = 3 then (d : Int) else (a : Int) - 1), a ||| (c <<< 28))
theorem extracted_can_enter_leaf_guarantees_packed_cd_sound
    (count bit end8 r1 r2 r3 base cap v l : Nat)
    (hcnt : count < 2 ^ 30) (hbit : bit < 2 ^ 40) (hend : end8 < 2 ^ 40)
    (hr1b : r1 < 2 ^ 30) (hr2b : r2 < 2 ^ 30) (hr3b : r3 < 2 ^ 30)
    (hbaseb : base < 2 ^ 30) (hcapb : cap < 2 ^ 30)
    (hv : 1 ≤ v) (hv_lt : v < 2 ^ 32) (hl : l < 2 ^ 30) :
    let enter := zstd_seq_can_enter_leaf_p_typed (count : Int) (bit : Int) (end8 : Int)
                   (r1 : Int) (r2 : Int) (r3 : Int) (base : Int) (cap : Int)
    (r1 ≥ 2 ^ 28 ∨ r2 ≥ 2 ^ 28 ∨ r3 ≥ 2 ^ 28 ∨ base + cap ≥ 2 ^ 28 → enter = false) ∧
    (enter = true →
      let cd := r2 ||| (r3 <<< 28)
      let rep := zstd_seq_resolve_offset_rep_typed (v : Int) (l : Int)
      let edist := zstd_seq_resolve_offset_dist_typed (v : Int) rep (r1 : Int) (r2 : Int) (r3 : Int)
      let er2' := zstd_seq_next_repeat_c_typed rep (r1 : Int) (r2 : Int)
      let er3' := zstd_seq_next_repeat_d_typed rep (r2 : Int) (r3 : Int)
      let (pdist, cd') := packedCdStep v l r1 cd
      count > 1 ∧ bit ≤ end8 ∧ r1 < 2 ^ 28 ∧ r2 < 2 ^ 28 ∧ r3 < 2 ^ 28 ∧ base + cap < 2 ^ 28 ∧
      pdist = edist ∧
      ((cd' &&& 268435455 : Nat) : Int) = er2' ∧
      ((cd' >>> 28 : Nat) : Int) = er3' ∧
      (pdist ≤ (base + cap : Int) → pdist < (2 ^ 28 : Int)) ∧
      (cd' &&& 268435455) < 2 ^ 28 ∧
      (cd' >>> 28) < 2 ^ 28) := by
  have henter_iff :
      zstd_seq_can_enter_leaf_p_typed (count : Int) (bit : Int) (end8 : Int)
        (r1 : Int) (r2 : Int) (r3 : Int) (base : Int) (cap : Int) = true <->
      (count > 1 /\ bit <= end8 /\ r1 < 2 ^ 28 /\ r2 < 2 ^ 28 /\ r3 < 2 ^ 28 /\ base + cap < 2 ^ 28) := by
    unfold zstd_seq_can_enter_leaf_p_typed
    rw [fxAdd_n base cap (by omega) (by omega) (by omega), fxW_n count (by omega), fxW_n bit (by omega),
      fxW_n end8 (by omega), fxW_n r1 (by omega), fxW_n r2 (by omega), fxW_n r3 (by omega),
      fxW_n (base + cap) (by omega), fxW 0 (by omega) (by omega), fxW 1 (by omega) (by omega),
      fxW 268435456 (by omega) (by omega)]
    simp only [Bool.and_eq_true, decide_eq_true_eq]; constructor <;> intro h <;> omega
  dsimp only
  refine And.intro (fun hbig => by
    cases hval : zstd_seq_can_enter_leaf_p_typed (count : Int) (bit : Int) (end8 : Int)
        (r1 : Int) (r2 : Int) (r3 : Int) (base : Int) (cap : Int) with
    | false => rfl | true => have := henter_iff.mp hval; omega) (fun he => ?_)
  have hok := henter_iff.mp he
  have hgt1 := hok.1; have hble := hok.2.1; have hr1 := hok.2.2.1
  have hr2 := hok.2.2.2.1; have hr3 := hok.2.2.2.2.1; have hbc := hok.2.2.2.2.2
  have hbr := extracted_repeat_step_matches_rfc8878 v l r1 r2 r3 hv hv_lt hl hr1b hr2b hr3b; dsimp only at hbr
  have hu23 := unpack_pair r2 r3 hr2; have hu12 := unpack_pair r1 r2 hr1; have hu13 := unpack_pair r1 r3 hr1
  have hp : let (edist, _, er2', er3') := rfcRepeatStep v l r1 r2 r3
            let (pdist, cd') := packedCdStep v l r1 (r2 ||| (r3 <<< 28))
            pdist = edist /\ (cd' &&& 268435455) = er2' /\ (cd' >>> 28) = er3' /\ er2' < 2 ^ 28 /\ er3' < 2 ^ 28 := by
    unfold rfcRepeatStep packedCdStep; simp only [hu23.1, hu23.2]
    by_cases hv3 : v > 3
    . simp only [hv3, ite_true]; exact And.intro trivial (And.intro hu12.1 (And.intro hu12.2 (And.intro hr1 hr2)))
    . simp only [hv3, ite_false]
      by_cases h1 : v + (if l = 0 then 1 else 0) = 1
      . simp only [h1, ite_true]; exact And.intro trivial (And.intro hu23.1 (And.intro hu23.2 (And.intro hr2 hr3)))
      . simp only [h1, ite_false]
        by_cases h2 : v + (if l = 0 then 1 else 0) = 2
        . simp only [h2, ite_true]; exact And.intro trivial (And.intro hu13.1 (And.intro hu13.2 (And.intro hr1 hr3)))
        . simp only [h2, ite_false]
          by_cases h3 : v + (if l = 0 then 1 else 0) = 3
          . simp only [h3, ite_true]; exact And.intro trivial (And.intro hu12.1 (And.intro hu12.2 (And.intro hr1 hr2)))
          . simp only [h3, ite_false]; exact And.intro trivial (And.intro hu12.1 (And.intro hu12.2 (And.intro hr1 hr2)))
  dsimp only at hp
  exact And.intro hgt1 (And.intro hble (And.intro hr1 (And.intro hr2 (And.intro hr3 (And.intro hbc
    (And.intro (by rw [hp.1, hbr.1]) (And.intro (by rw [hp.2.1, hbr.2.1]) (And.intro (by rw [hp.2.2.1, hbr.2.2])
      (And.intro (fun _ => by omega)
        (And.intro (by rw [hp.2.1]; exact hp.2.2.2.1) (by rw [hp.2.2.1]; exact hp.2.2.2.2)))))))))))
theorem extracted_repeat_offset_zero_case_caught (r2 r3 : Nat) (hr2 : r2 < 2 ^ 30) (hr3 : r3 < 2 ^ 30) :
    let rep := zstd_seq_resolve_offset_rep_typed 3 0
    zstd_seq_resolve_offset_dist_typed 3 rep 1 (r2 : Int) (r3 : Int) = 0 :=
  (extracted_repeat_step_matches_rfc8878 3 0 1 r2 r3 (by omega) (by omega) (by omega) (by omega) hr2 hr3).1
def copyMatchBytewise (buf : Nat -> UInt8) (dst dist : Nat) : Nat -> (Nat -> UInt8)
  | 0 => buf
  | k + 1 => let b := copyMatchBytewise buf dst dist k; fun j => if j = dst + k then b (dst + k - dist) else b j
def copyChunk (buf : Nat -> UInt8) (dpos spos len : Nat) : Nat -> UInt8 :=
  fun j => if dpos <= j /\ j < dpos + len then buf (spos + (j - dpos)) else buf j
theorem copy_match_preserves_outside (buf : Nat → UInt8) (dst dist m j : Nat)
    (hout : j < dst ∨ dst + m ≤ j) :
    copyMatchBytewise buf dst dist m j = buf j := by
  induction m with
  | zero => rfl
  | succ k ih =>
    unfold copyMatchBytewise; dsimp only; simp only [show Ne j (dst + k) by omega, ite_false]; exact ih (by omega)
theorem copy_match_periodic_exact (buf : Nat → UInt8) (dst dist m i : Nat)
    (hd1 : 1 ≤ dist) (hdle : dist ≤ dst) (hi : i < m) :
    copyMatchBytewise buf dst dist m (dst + i) = buf (dst - dist + i % dist) := by
  induction m generalizing i with
  | zero => omega
  | succ k ih =>
    unfold copyMatchBytewise; dsimp only
    by_cases heq : i = k
    . subst heq; simp only [ite_true]
      by_cases hlt : i < dist
      . rw [copy_match_preserves_outside buf dst dist i _ (Or.inl (by omega)), Nat.mod_eq_of_lt hlt]; congr 1; omega
      . rw [show dst + i - dist = dst + (i - dist) by omega, ih (i - dist) (by omega)]
        congr 2; have := Nat.add_mod_right (i - dist) dist
        rw [show (i - dist) + dist = i by omega] at this; exact this.symm
    . simp only [show Ne (dst + i) (dst + k) by omega, ite_false]; exact ih i (by omega)
theorem copy_chunk_doubling_equiv (buf : Nat → UInt8) (dst dist made take j : Nat)
    (hd1 : 1 ≤ dist) (hdle : dist ≤ dst) (hdiv : dist ∣ made) (htake : take ≤ made) :
    copyChunk (copyMatchBytewise buf dst dist made) (dst + made) dst take j =
    copyMatchBytewise buf dst dist (made + take) j := by
  unfold copyChunk
  by_cases hnew : dst + made <= j /\ j < dst + made + take
  . simp only [hnew, and_self, ite_true]; let d := j - (dst + made)
    have h1 := copy_match_periodic_exact buf dst dist made d hd1 hdle (by omega)
    have h2 := copy_match_periodic_exact buf dst dist (made + take) (made + d) hd1 hdle (by omega)
    change copyMatchBytewise buf dst dist made (dst + d) = copyMatchBytewise buf dst dist (made + take) j
    rw [h1, show j = dst + (made + d) by omega, h2]
    cases hdiv with | intro q hq => congr 2; rw [hq, Nat.add_comm, Nat.add_mul_mod_self_left]
  . simp only [hnew, ite_false]
    by_cases hold : dst <= j /\ j < dst + made
    . rw [show j = dst + (j - dst) by omega, copy_match_periodic_exact buf dst dist made (j - dst) hd1 hdle (by omega),
        copy_match_periodic_exact buf dst dist (made + take) (j - dst) hd1 hdle (by omega)]
    . rw [copy_match_preserves_outside buf dst dist made j (by omega),
        copy_match_preserves_outside buf dst dist (made + take) j (by omega)]
theorem wild_rle_u32_broadcast_matches_bytewise (b0 b1 : Nat) (hb0 : b0 < 256) (hb1 : b1 < 256) :
    let w1 := b0 * 16843009
    let p2 := b0 + 256 * b1
    let w2 := p2 ||| (p2 <<< 16)
    (w1 % 256 = b0 ∧ (w1 / 256) % 256 = b0 ∧ (w1 / 65536) % 256 = b0 ∧ (w1 / 16777216) % 256 = b0) ∧
    (w2 % 256 = b0 ∧ (w2 / 256) % 256 = b1 ∧ (w2 / 65536) % 256 = b0 ∧ (w2 / 16777216) % 256 = b1) := by
  dsimp only
  have hw2 : (b0 + 256 * b1) ||| ((b0 + 256 * b1) <<< 16) = b0 + 256 * b1 + 65536 * b0 + 16777216 * b1 := by
    have := pack_or_add (b0 + 256 * b1) (b0 + 256 * b1) 16 (by omega); omega
  rw [show b0 * 16843009 = b0 + 256 * b0 + 65536 * b0 + 16777216 * b0 by omega, hw2]
  exact And.intro (u32_lanes b0 b0 b0 b0 hb0 hb0 hb0 hb0) (u32_lanes b0 b1 b0 b1 hb0 hb1 hb0 hb1)
theorem seq_leaf_bounds_and_40b_trailer_disjoint
    (base cap outLen win lend o lp l m dist : Nat)
    (hout_min : 128 ≤ outLen)
    (ho_ge : lp ≤ o)
    (hlend_le : lend ≤ Nat.min (base + cap) (outLen - 128))
    (g_lit : lp + l ≤ lend)
    (g_cap : (o - lp) + m ≤ Nat.min (base + cap) (outLen - 128) - lend)
    (g_dist_pos : 1 ≤ dist)
    (g_dist_hist : dist ≤ o + l)
    (g_dist_win : dist ≤ win) :
    let dst := o + l
    let total := dst + m
    total + (lend - (lp + l)) ≤ base + cap ∧
    total + (lend - (lp + l)) ≤ outLen - 128 ∧
    o + 32 < outLen - 40 ∧
    dst + 16 < outLen - 40 ∧
    total + 32 < outLen - 40 ∧
    dst - dist + m ≤ total ∧
    dist ≤ win := by
  have h1 : Nat.min (base + cap) (outLen - 128) <= base + cap := Nat.min_le_left _ _
  have h2 : Nat.min (base + cap) (outLen - 128) <= outLen - 128 := Nat.min_le_right _ _
  dsimp only; refine And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (by omega) g_dist_win)))))
theorem seq_leaf_w15_256b_slack_and_wide_copy_disjoint
    (base cap outLen litLen win dn lend o lp l m dist : Nat)
    (hout_min : 256 ≤ outLen)
    (hlit_slack : lend + 128 ≤ litLen)
    (hlend_le : lend - lp ≤ base + cap)
    (g_lit : lp + l ≤ lend)
    (g_cap : o + l + m ≤ Nat.min ((base + cap) - (lend - lp)) (outLen - 256))
    (g_dist_pos : 1 ≤ dist)
    (g_dist_win : dist ≤ o + l → dist ≤ win)
    (g_dict : dist > o + l → dist - (o + l) ≤ dn ∧ m ≤ dist - (o + l) ∧ m ≤ 64) :
    let dst := o + l
    let total := dst + m
    total + (lend - (lp + l)) ≤ base + cap ∧
    total ≤ outLen - 256 ∧
    lp + 128 ≤ litLen ∧
    o + 128 < outLen - 40 ∧
    dst + 64 < outLen - 40 ∧
    total + 64 < outLen - 40 ∧
    (dist ≤ dst → dst - dist + m ≤ total ∧ dist ≤ win) ∧
    (dist > dst →
      let past := dist - dst
      let soff := dn - past
      soff + m ≤ dn ∧ soff + 64 < dn + 64) := by
  have h1 : Nat.min ((base + cap) - (lend - lp)) (outLen - 256) <= (base + cap) - (lend - lp) := Nat.min_le_left _ _
  have h2 : Nat.min ((base + cap) - (lend - lp)) (outLen - 256) <= outLen - 256 := Nat.min_le_right _ _
  dsimp only; refine And.intro (by omega) (And.intro (by omega) (And.intro (by omega) (And.intro (by omega)
    (And.intro (by omega) (And.intro (by omega) (And.intro (fun hle => And.intro (by omega) (g_dist_win hle))
      (fun hgt => by have := g_dict hgt; omega)))))))
theorem seq_err5_pack_roundtrip (l m : Nat)
    (hl : l < 256) (hm : m < 2 ^ 20) :
    let errWord := 5 ||| ((l <<< 4) ||| (m <<< 12))
    errWord < 2 ^ 32 ∧
    (errWord &&& 7) = 5 ∧
    ((errWord >>> 4) &&& 255) = l ∧
    (errWord >>> 12) = m := by
  have hlm : (l <<< 4) ||| (m <<< 12) = (l + m * 256) <<< 4 := by
    rw [<- pack_or_add l m 8 hl]; apply Nat.eq_of_testBit_eq; intro i
    simp only [Nat.testBit_or, Nat.testBit_shiftLeft]
    by_cases h4 : 4 <= i
    . by_cases h12 : 12 <= i
      . simp [h4, h12, show 8 <= i - 4 by omega, show i - 4 - 8 = i - 12 by omega]
      . simp [h4, h12, show Not (8 <= i - 4) by omega]
    . simp [h4, show Not (12 <= i) by omega]
  have hew : 5 ||| ((l <<< 4) ||| (m <<< 12)) = 5 + l * 16 + m * 4096 := by
    rw [hlm, pack_or_add 5 (l + m * 256) 4 (by decide)]; omega
  dsimp only; rw [hew, show (5 + l * 16 + m * 4096) &&& 7 = (5 + l * 16 + m * 4096) % 8 by
      simpa using Nat.and_two_pow_sub_one_eq_mod (5 + l * 16 + m * 4096) 3,
    Nat.shiftRight_eq_div_pow _ 4, Nat.shiftRight_eq_div_pow _ 12,
    show ((5 + l * 16 + m * 4096) / 2 ^ 4) &&& 255 = ((5 + l * 16 + m * 4096) / 2 ^ 4) % 256 by
      simpa using Nat.and_two_pow_sub_one_eq_mod ((5 + l * 16 + m * 4096) / 2 ^ 4) 8]; omega
theorem wild_rle_dist3_matches_bytewise (b0 b1 b2 : Nat)
    (hb0 : b0 < 256) (hb1 : b1 < 256) (hb2 : b2 < 256) :
    let t3 := b0 + 256 * b1 + 65536 * b2
    let r0 := t3 ||| ((t3 &&& 255) <<< 24)
    let r1 := (t3 >>> 8) ||| ((t3 &&& 65535) <<< 16)
    let r2 := (t3 >>> 16) ||| (t3 <<< 8)
    (r0 % 256 = b0 ∧ (r0 / 256) % 256 = b1 ∧ (r0 / 65536) % 256 = b2 ∧ (r0 / 16777216) % 256 = b0) ∧
    (r1 % 256 = b1 ∧ (r1 / 256) % 256 = b2 ∧ (r1 / 65536) % 256 = b0 ∧ (r1 / 16777216) % 256 = b1) ∧
    (r2 % 256 = b2 ∧ (r2 / 256) % 256 = b0 ∧ (r2 / 65536) % 256 = b1 ∧ (r2 / 16777216) % 256 = b2) := by
  dsimp only; let t3 := b0 + 256 * b1 + 65536 * b2
  have h255 : t3 &&& 255 = b0 := by
    have := Nat.and_two_pow_sub_one_eq_mod t3 8; change t3 &&& 255 = t3 % 256 at this; omega
  have h65535 : t3 &&& 65535 = b0 + 256 * b1 := by
    have := Nat.and_two_pow_sub_one_eq_mod t3 16; change t3 &&& 65535 = t3 % 65536 at this; omega
  have hsr8 : t3 >>> 8 = b1 + 256 * b2 := by rw [Nat.shiftRight_eq_div_pow]; change t3 / 256 = _; omega
  have hsr16 : t3 >>> 16 = b2 := by rw [Nat.shiftRight_eq_div_pow]; change t3 / 65536 = _; omega
  have hr0 : t3 ||| ((t3 &&& 255) <<< 24) = b0 + 256 * b1 + 65536 * b2 + 16777216 * b0 := by
    rw [h255, pack_or_add t3 b0 24 (by omega)]; simp only [t3]; omega
  have hr1 : (t3 >>> 8) ||| ((t3 &&& 65535) <<< 16) = b1 + 256 * b2 + 65536 * b0 + 16777216 * b1 := by
    rw [hsr8, h65535, pack_or_add (b1 + 256 * b2) (b0 + 256 * b1) 16 (by omega)]; omega
  have hr2 : (t3 >>> 16) ||| (t3 <<< 8) = b2 + 256 * b0 + 65536 * b1 + 16777216 * b2 := by
    rw [hsr16, pack_or_add b2 t3 8 hb2]; simp only [t3]; omega
  rw [show (b0 + 256 * b1 + 65536 * b2) ||| (((b0 + 256 * b1 + 65536 * b2) &&& 255) <<< 24) = _ from hr0,
    show ((b0 + 256 * b1 + 65536 * b2) >>> 8) ||| (((b0 + 256 * b1 + 65536 * b2) &&& 65535) <<< 16) = _ from hr1,
    show ((b0 + 256 * b1 + 65536 * b2) >>> 16) ||| ((b0 + 256 * b1 + 65536 * b2) <<< 8) = _ from hr2]
  exact And.intro (u32_lanes b0 b1 b2 b0 hb0 hb1 hb2 hb0)
    (And.intro (u32_lanes b1 b2 b0 b1 hb1 hb2 hb0 hb1) (u32_lanes b2 b0 b1 b2 hb2 hb0 hb1 hb2))
theorem seq_bit57_refill_bounds_exact (bit sLen w : Nat)
    (hsLen : 8 ≤ sLen) (hbit : 57 ≤ bit) (hub : bit - 57 ≤ (sLen - 8) * 8) :
    let bit57 := bit - 57
    let p := bit57 / 8
    let r := bit57 % 8
    p + 8 ≤ sLen ∧
    8 * p + 56 + r = bit - 1 ∧
    (∀ need, 1 ≤ need → need ≤ 57 →
      let sh1 := 57 + r - need
      sh1 < 64 ∧
      (∀ j, j < need → ((w >>> sh1) &&& (2 ^ need - 1)).testBit j = w.testBit (sh1 + j))) ∧
    ((w >>> ((57 + r) % 64)) &&& (2 ^ 0 - 1) = 0) := by
  dsimp only; have hr_lt : (bit - 57) % 8 < 8 := Nat.mod_lt _ (by decide)
  refine And.intro (by omega) (And.intro (by omega) (And.intro (fun need h1 h57 =>
    And.intro (by omega) (fun j hj => by
      rw [Nat.and_two_pow_sub_one_eq_mod, Nat.testBit_mod_two_pow, Nat.testBit_shiftRight]; simp [hj])) (by simp)))
theorem extracted_seq_err_never_succeeds (code : Int) (sb : AVal)
    (hc : code = 1 ∨ code = 2 ∨ code = 3 ∨ code = 4 ∨ code = 5)
    (hsb : sb = AVal.nil ∨
      (aIsBoxedStruct "__struct_zstd_seq/seqblock" 15 sb = true ∧
       aIsStr (zstd_seq_seqblock_message sb) = true)) :
    (aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid"
      (zstd_seq_seq_err (AVal.int code) sb) = true ∨
     aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sstopped"
      (zstd_seq_seq_err (AVal.int code) sb) = true) ∧
    aIsDataTag "__data_19:zstd_seq/streamemit:zstd_seq/sdecoded"
      (zstd_seq_seq_err (AVal.int code) sb) = false := by
  cases hsb with
  | inl hnil =>
    subst hnil; rcases hc with rfl | rfl | rfl | rfl | rfl <;>
      simp [zstd_seq_seq_err, aIn61, aIsOpt, aNull, aGuard, aGuardTy, aCaseHit, aTruth, aIsDataTag, aIsStr, aTrue]
  | inr hp =>
    have hstruct := hp.1; have hmsg := hp.2
    have hopt : aIsOpt (aIsBoxedStruct "__struct_zstd_seq/seqblock" 15) sb = true := by
      cases sb with | nil => rfl | vec _ => exact hstruct | _ => simp [aIsBoxedStruct] at hstruct
    have hnotnil : aNull sb = AVal.nil := by
      cases sb with | vec _ => rfl | _ => simp [aIsBoxedStruct] at hstruct
    rcases hc with rfl | rfl | rfl | rfl | rfl <;> unfold zstd_seq_seq_err <;> rw [hopt] <;>
      try (simp [aIn61, aGuard, aGuardTy, aCaseHit, aTruth, aIsDataTag, aIsStr, aTrue]; done)
    have hbl : zstd_seq_block_limit sb =
        if aTruth (zstd_seq_seqblock_output_limit sb) then
          AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sstopped",
                    AVal.vec [AVal.err "__data_27:compress_output/decodefault:compress_output/outputlimit"]]
        else AVal.vec [AVal.err "__data_19:zstd_seq/streamemit:zstd_seq/sinvalid", zstd_seq_seqblock_message sb] := by
      unfold zstd_seq_block_limit; rw [hstruct]
      by_cases hlim : aTruth (zstd_seq_seqblock_output_limit sb) = true
      . simp only [hlim, ite_true, aGuardTy, aIsDataTag, aIsDataTagStr, decide_true]; rfl
      . simp only [hlim, hmsg, aGuardTy, aIsDataTag, aIsDataTagStr, decide_true]; rfl
    rw [hbl, hnotnil]
    by_cases hlim : aTruth (zstd_seq_seqblock_output_limit sb) = true
    . simp only [hlim, ite_true]; simp [aIn61, aGuard, aGuardTy, aCaseHit, aTruth, aIsDataTag, aTrue]
    . simp only [hlim]; simp [aIn61, aGuard, aGuardTy, aCaseHit, aTruth, aIsDataTag, aTrue]

end ZstdSeqFrameProof
