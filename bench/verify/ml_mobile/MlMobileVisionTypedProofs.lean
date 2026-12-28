-- @alien-proof: extracted
-- @alien-pins: bench/verify/ml_mobile/MlMobileVisionTypedProofs.pins
import MlMobileVisionTypedExtracted

/- Integer obligations for the ampk_vis_e10_* leaves of ampk_ops_vision_s.als.
   These are properties of the extracted contracts. Native replay covers selected
   inputs, not arbitrary machine code, floating-point accuracy or pointer aliasing.
   Every target resamples rows with ampk_vis_e10_vrow, which ring_scan covers. The
   admission, resize driver and op dispatch in the same file have no contract here. -/
namespace MlMobileVisionTypedProofs
open MlMobileVisionTypedExtracted AlienTypedPrelude

private theorem span {i n w x size : Int} (hi : 0 <= i) (hin : i < n) (hx : 0 <= x)
    (hs : 0 < size) (he : x + size <= w) :
    0 <= i * w + x /\ i * w + x + size <= n * w := by
  have := Int.mul_le_mul_of_nonneg_right (show i + 1 <= n by omega) (show 0 <= w by omega)
  rw [Int.add_mul, Int.one_mul] at this
  have := Int.mul_nonneg hi (show 0 <= w by omega)
  omega

/-- Compose the actual clamped lower edge with the upper edge and rejection
    test. A successful tap is simultaneously a pixel and a coefficient index. -/
theorem axis_taps (n bn o km : Int) (hn : 0 < n /\ n <= 4096) (hb : 0 < bn /\ bn <= 16777216)
    (ho : 0 <= o /\ o < bn) (hm : 0 < km /\ km <= 16385) :
    let lo := ml_mobile_verify_vision_axis_start_typed n bn o
    exists h, let cnt := ml_mobile_verify_vision_axis_count_typed n bn o km lo
                        hn.1 (by omega) hb.1 (by omega) (by omega) ho.2 hm.1 (by omega) h
              0 <= lo /\ 0 <= cnt /\ cnt <= km /\ forall k : Int, 0 <= k -> k < cnt -> lo + k < n /\ k < km := by
  intro lo
  have hl : 0 <= lo := by
    unfold lo ml_mobile_verify_vision_axis_start_typed
    dsimp only
    rw [dite_eq_left (by omega)]
    split <;> split <;> try omega
    all_goals
      rw [Int.fdiv_eq_ediv_of_nonneg _ (by omega)]
      exact Int.ediv_nonneg (by omega) (by omega)
  refine .intro (by omega) (.intro hl ?_)
  unfold ml_mobile_verify_vision_axis_count_typed
  grind

/-- Both paired hrow loads and its scalar remainder fit the source and xk.
    For axis_coefs take j = 0 and s = 1. -/
theorem horizontal_loads (s j n km lo cnt k width : Int) (hj : 0 <= j /\ j < s)
    (hl : 0 <= lo /\ lo + cnt <= n) (hc : cnt <= km) (hk : 0 <= k /\ k + width <= cnt)
    (hw : width = 1 \/ width = 2) :
    let p := ml_mobile_verify_vision_tap_byte_int n lo cnt k 0
    let ko := ml_mobile_verify_vision_kernel_byte_typed j km k
    0 <= p /\ p + 3 * width <= 3 * n /\ 0 <= ko /\ ko + 4 * width <= 4 * (s * km) := by
  have := span hj.1 hj.2 hk.1 (show 0 < width by omega) (show k + width <= km by omega)
  unfold ml_mobile_verify_vision_tap_byte_int ml_mobile_verify_vision_kernel_byte_typed
  omega

/-- The cubic's signed shift adds half a unit to the magnitude, not to the signed number. -/
theorem weight_rounding (num : Int) :
    let err := ml_mobile_verify_vision_weight_typed num * 8589934592 - num;
    -4294967296 <= err /\ err <= 4294967296 /\
      (err = -4294967296 -> num < 0) /\ (err = 4294967296 -> 0 < num) := by
  simp only [ml_mobile_verify_vision_weight_typed, Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0 : Int) <= 8589934592)]
  split <;> omega

private theorem nearest (a t : Int) (ht : 0 < t) :
    let q := (a * 8388608 + t) / (t * 2);
    -t < 2 * (q * t - a * 4194304) /\ 2 * (q * t - a * 4194304) <= t := by
  have h := Int.emod_add_ediv_mul (a * 8388608 + t) (t * 2)
  rw [<- Int.mul_assoc] at h
  have := Int.emod_nonneg (a * 8388608 + t) (show Not (t * 2 = 0) by omega)
  have := Int.emod_lt_of_pos (a * 8388608 + t) (show 0 < t * 2 by omega)
  omega

/-- Exact pre-store Q22 error in units of the positive weight sum; half ties
    round away from zero. No assumption that a bicubic weight is positive. -/
theorem q22_rounding (w ww : Int) :
    let q := ml_mobile_verify_vision_normalize_typed w ww
    let e := 2 * (q * ww - w * 4194304)
    (ww <= 0 -> q = 0) /\ (0 < ww -> -ww <= e /\ e <= ww /\
      (e = -ww -> w < 0) /\ (e = ww -> 0 < w)) := by
  by_cases ht : 0 < ww
  . simp only [ml_mobile_verify_vision_normalize_typed, dite_eq_left (show ww * 2 > 0 by omega),
      Int.fdiv_eq_ediv_of_nonneg _ (by omega : 0 <= ww * 2)]
    by_cases hw : w < 0
    . simp only [dite_eq_left hw, Int.zero_sub, Int.neg_mul]
      have h := nearest (-w) ww ht
      simp only [Int.neg_mul] at h
      omega
    . simp only [dite_eq_right hw]
      by_cases hz : w = 0
      . subst w
        have h : ww / (ww * 2) = 0 := Int.ediv_eq_zero_of_lt (by omega) (by omega)
        simp [h]
        omega
      have := nearest w ww ht
      omega
  . simp only [ml_mobile_verify_vision_normalize_typed, dite_eq_right (show Not (ww * 2 > 0) by omega)]
    split <;> omega

/-- The hrow/vrow accumulator starts at 2^21. Include both saturation thresholds. -/
theorem clip8_saturation (sum : Int) :
    let b := ml_mobile_verify_vision_clip8_typed (sum + 2097152)
    0 <= b /\ b <= 255 /\ (b = 0 <-> sum < 2097152) /\ (b = 255 <-> sum >= 1067450368) /\
      (0 < b -> b < 255 -> -2097152 < b * 4194304 - sum /\ b * 4194304 - sum <= 2097152) := by
  simp only [ml_mobile_verify_vision_clip8_typed, Int.fdiv_eq_ediv_of_nonneg _ (by decide : (0 : Int) <= 4194304)]
  split
  . omega
  . split <;> omega

/-- The native coefficient cursor is continuous, but the row pointer resets
    after n1. Includes the empty partition (vrow itself rejects empty input). -/
theorem ring_scan (km sl yl : Int) (hs : 0 <= sl /\ sl < km) (hy : 0 <= yl /\ yl <= km) :
    let n1 := ml_mobile_verify_vision_segment_one_int km sl yl
    0 <= n1 /\ sl + n1 <= km /\ 0 <= yl - n1 /\ yl - n1 <= sl /\
    forall k : Int, 0 <= k -> k < yl -> ml_mobile_verify_vision_ring_slot_typed sl n1 k = (sl + k) % km := by
  unfold ml_mobile_verify_vision_segment_one_int ml_mobile_verify_vision_ring_slot_typed
  dsimp only
  split <;> refine .intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) ?_))) <;>
    intro k hk he
  . rw [dite_eq_left (by omega), Int.emod_eq_of_lt (by omega) (by omega)]
  . split
    . rw [Int.emod_eq_of_lt (by omega) (by omega)]
    . rw [<- Int.sub_emod_right, Int.emod_eq_of_lt (by omega) (by omega)]
      omega

/-- Arbitrary in-row access width (1 or 4 in vrow), including the last byte. -/
theorem ring_bytes (km rb sl yl k b width : Int) (hs : 0 <= sl /\ sl < km) (hy : 0 <= yl /\ yl <= km)
    (hk : 0 <= k /\ k < yl) (hb : 0 <= b /\ b + width <= rb) (hw : 0 < width) :
    let n1 := ml_mobile_verify_vision_segment_one_int km sl yl
    let off := ml_mobile_verify_vision_ring_byte_typed (ml_mobile_verify_vision_ring_slot_typed sl n1 k) rb b
    0 <= off /\ off + width <= rb * km /\ 0 <= k * 4 /\ k * 4 + 4 <= yl * 4 := by
  dsimp only [ml_mobile_verify_vision_ring_byte_typed]
  rw [(ring_scan km sl yl hs hy).2.2.2.2 k hk.1 hk.2, Int.mul_comm rb km]
  have h := span (Int.emod_nonneg (sl + k) (show Not (km = 0) by omega))
    (Int.emod_lt_of_pos _ (show 0 < km by omega)) hb.1 hw hb.2
  omega

private theorem planeSpan (s c y x w : Int) (hc : 0 <= c /\ c < 3) (hy : 0 <= y /\ y < s)
    (hx : 0 <= x /\ x + w <= s) (hw : 0 < w) :
    0 <= c * (s * s) + (y * s + x) /\ c * (s * s) + (y * s + x) + w <= 3 * (s * s) := by
  have h := span hy.1 hy.2 hx.1 hw hx.2
  exact span hc.1 hc.2 h.1 hw h.2

/-- A complete patch need not divide the image side. No access uses its fringe. -/
theorem patch_gather (s ps p c y x w : Int) (hs : 0 < ps /\ ps <= s /\ s <= 4096)
    (hp : 0 <= p /\ p < (s / ps) * (s / ps)) (hc : 0 <= c /\ c < 3)
    (hy : 0 <= y /\ y < ps) (hx : 0 <= x /\ x + w <= ps) (hw : w = 1 \/ w = 4) :
    let src := ml_mobile_verify_vision_patch_src_typed s ps p c y x hs.1 (by omega) (by omega) (by omega)
    let dst := ml_mobile_verify_vision_patch_dst_typed ps c y x
    0 <= src /\ src + w <= 3 * (s * s) /\ 0 <= dst /\ dst + w <= 3 * (ps * ps) /\
      3 * (ps * ps) <= 3 * (s * s) /\ 3 * (s * s) <= 268435456 := by
  have hside : 0 < s / ps := (Int.le_ediv_iff_mul_le hs.1).mpr (by omega : 1 * ps <= s)
  have hpy := (Int.ediv_lt_iff_lt_mul hside).mpr hp.2
  have lim := Int.ediv_mul_le s (show Not (ps = 0) by omega)
  have row := span (Int.ediv_nonneg hp.1 (Int.le_of_lt hside)) hpy hy.1 (show (0 : Int) < 1 by decide)
    (show y + 1 <= ps by omega)
  have col := span (Int.emod_nonneg p (show Not (s / ps = 0) by omega)) (Int.emod_lt_of_pos p hside)
    hx.1 (show 0 < w by omega) hx.2
  have src := planeSpan s c (p / (s / ps) * ps + y) (p % (s / ps) * ps + x) w hc
    (.intro row.1 (by omega)) (.intro col.1 (by omega)) (by omega)
  have dst := planeSpan ps c y x w hc hy hx (by omega)
  have := Int.mul_le_mul hs.2.1 hs.2.1 (by omega) (by omega)
  have := Int.mul_le_mul hs.2.2 hs.2.2 (by omega) (by omega)
  simp only [ml_mobile_verify_vision_patch_src_typed, ml_mobile_verify_vision_patch_dst_typed,
    Int.fdiv_eq_ediv_of_nonneg _ (Int.le_of_lt hs.1), dite_eq_left hside,
    Int.fdiv_eq_ediv_of_nonneg _ (Int.le_of_lt hside),
    show p - p / (s / ps) * (s / ps) = p % (s / ps) by have := Int.emod_add_ediv_mul p (s / ps); omega]
  omega

/-- The vector guard stops exactly at the start of the disjoint scalar tail. -/
theorem simd_partition (emb : Int) (he : 0 <= emb) :
    let e := ml_mobile_verify_vision_simd_end_int emb
    e = emb / 4 * 4 /\ e + emb % 4 = emb /\ 0 <= e /\ e <= emb /\ emb - e < 4 /\
    forall d : Int, d % 4 = 0 -> (d + 4 <= emb <-> d < e) := by
  unfold ml_mobile_verify_vision_simd_end_int
  rw [Int.fdiv_eq_ediv_of_nonneg _ (by decide)]
  refine .intro rfl (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) ?_))))
  intro d hd
  omega

/-- stride is in bytes and may be zero for one row. The caller supplies the
    exact last-row extent, and headroom for the unused final bo increment. -/
theorem pool_stride (rows stride emb bytes j d lanes : Int) (hr : 0 <= j /\ j < rows)
    (hs : 0 <= stride) (hd : 0 <= d /\ d + lanes <= emb) (hl : lanes = 1 \/ lanes = 4)
    (hb : (rows - 1) * stride + 4 * emb <= bytes) (hsize : bytes < 9223372036854775808)
    (hinc : rows * stride + 4 * emb < 9223372036854775808) (hj : rows <= 4294967295) :
    let off := ml_mobile_verify_vision_pool_offset_typed j stride d
    0 <= off /\ off + 4 * lanes <= bytes /\ off + 4 * lanes < 9223372036854775808 /\
      off + stride = ml_mobile_verify_vision_pool_offset_typed (j + 1) stride d /\
      off + stride < 9223372036854775808 /\ j + 8 < 9223372036854775808 := by
  have := Int.mul_nonneg hr.1 hs
  have := Int.mul_le_mul_of_nonneg_right (show j <= rows - 1 by omega) hs
  have := Int.mul_le_mul_of_nonneg_right (show j + 1 <= rows by omega) hs
  rw [Int.add_mul, Int.one_mul] at this
  unfold ml_mobile_verify_vision_pool_offset_typed
  rw [Int.add_mul, Int.one_mul]
  omega

/-- Interleaved bytes and planar floats; different channels cannot collide
    even at different pixel positions. The LUT index is a byte. -/
theorem image_norm (s c i : Int) (hs : 0 < s /\ s <= 4096) (hc : 0 <= c /\ c < 3)
    (hi : 0 <= i /\ i < s * s) :
    let plane := s * s
    let si := ml_mobile_verify_vision_rgb_index_int plane c i
    let di := ml_mobile_verify_vision_chw_index_typed plane c i
    0 <= si /\ si < 3 * plane /\ 0 <= di /\ di < 3 * plane /\ 3 * plane <= 268435456 /\
      forall d j : Int, 0 <= j -> j < plane -> di = ml_mobile_verify_vision_chw_index_typed plane d j -> c = d /\ i = j := by
  have := Int.mul_le_mul hs.2 hs.2 (by omega) (by omega)
  have := span hc.1 hc.2 hi.1 (show (0 : Int) < 1 by decide) (show i + 1 <= s * s by omega)
  unfold ml_mobile_verify_vision_rgb_index_int ml_mobile_verify_vision_chw_index_typed
  refine .intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) (.intro (by omega) ?_))))
  intro d j hj hj' heq
  have h : c = d := by
    rcases Int.lt_trichotomy c d with lt | eq | gt
    . have := span (by omega : 0 <= c) lt hi.1 (show (0 : Int) < 1 by decide) (show i + 1 <= s * s by omega)
      omega
    . exact eq
    . have := Int.mul_le_mul_of_nonneg_right (show d + 1 <= c by omega) (show 0 <= s * s by omega)
      rw [Int.add_mul, Int.one_mul] at this
      omega
  subst d
  omega

/-- Both pool output lanes and L2 prescaling use the low 28 bits. This also
    bounds the unmasked zero-fill and final normalization passes. -/
theorem norm_buffers (dim out k : Int) (hd : dim <= out /\ out <= 268435456) (hk : 0 <= k /\ k < dim) :
    let kk := ml_mobile_verify_vision_norm_index_int k
    kk = k /\ kk = Int.ofNat (k.toNat &&& 268435455) /\ 0 <= kk /\ kk < dim /\ kk < out /\
      4 * kk + 4 <= 4 * out /\ alienInFix61 (4 * kk + 4) := by
  have h := Nat.and_two_pow_sub_one_of_lt_two_pow (n := 28) (x := k.toNat) (by omega)
  change k.toNat &&& 268435455 = k.toNat at h
  simp only [ml_mobile_verify_vision_norm_index_int, Int.fmod_eq_emod_of_nonneg _ (by decide : (0 : Int) <= 268435456),
    h, Int.ofNat_eq_natCast, Int.toNat_of_nonneg hk.1, alienInFix61, AlienPrelude.aFxHalf]
  omega

end MlMobileVisionTypedProofs
