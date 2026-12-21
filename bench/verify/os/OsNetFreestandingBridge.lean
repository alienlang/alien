-- @alien-proof: extracted
/-
  OsNetFreestandingBridge.lean -- Init-only Lean 4.36.0 equivalence bridge (F1..F6)
  connecting the six freestanding Typed Alien-S scalar leaves in
  `ExtractedOsNetFreestanding.lean` (`BitVec 64` + `(slice u8)` `Option` bounds-trap
  semantics) to the AlienNet decision kernel `OsNetAccessExtracted.*_typed` (`inFix61`
  signed 61-bit fixnum semantics) with explicit `Bool`-to-`0/1` conversion and short-slice
  fail-closed (`some 0`) theorems.

  Init-only Lean 4.36.0, 0 sorry, zero custom axioms, zero native_decide/bv_decide,
  100% #print axioms audited.
  Specification: docs/ALIEN-OS-NETWORKING-V2-DESIGN.md Section 7.3, Appendix A.4.
-/

import AlienPrelude
import OsNetAccessExtracted
import ExtractedOsNetFreestanding

namespace OsNetFreestandingBridge

open AlienPrelude
open OsNetAccessExtracted
open OsNetFreestandingExtract

/-- Signed 61-bit Alien fixnum domain predicate (`-2^60 <= w.toInt < 2^60`). -/
def inFix61 (w : W) : Prop := -aFxHalf ≤ w.toInt ∧ w.toInt < aFxHalf

/-- Canonical `Bool` to `0/1` `BitVec 64` conversion matching the freestanding leaf ABI. -/
def boolToW (b : Bool) : W := if b then (1 : W) else (0 : W)

/-- Little-endian 64-bit word read from slot `i` (`8 * i`) of a `(slice u8)` argument buffer. -/
def argWord (args : Slice) (i : Nat) : W :=
  BitVec.ofNat 64 (rdLE args.mem (8 * i) 8)

private theorem aFxWrap_of_inFix61 {w : W} (h : inFix61 w) : aFxWrap w.toInt = w.toInt := by
  dsimp only [aFxWrap, aFxHalf, aFxModVal, inFix61] at h ⊢
  by_cases hneg : w.toInt < 0
  · have hmod : Int.emod w.toInt 2305843009213693952 = w.toInt + 2305843009213693952 := by
      have h1 : 0 ≤ w.toInt + 2305843009213693952 := by omega
      have h2 : w.toInt + 2305843009213693952 < 2305843009213693952 := by omega
      have h3 : Int.emod (w.toInt + 2305843009213693952) 2305843009213693952 =
                Int.emod w.toInt 2305843009213693952 := Int.add_emod_right w.toInt 2305843009213693952
      rw [← h3]
      exact Int.emod_eq_of_lt h1 h2
    rw [hmod]
    split <;> omega
  · have hmod : Int.emod w.toInt 2305843009213693952 = w.toInt :=
      Int.emod_eq_of_lt (by omega) (by omega)
    rw [hmod]
    split <;> omega

private theorem aFxWrap_nonneg_small {x : Int} (h0 : 0 ≤ x) (h1 : x < aFxHalf) : aFxWrap x = x := by
  dsimp only [aFxWrap, aFxHalf, aFxModVal] at h1 ⊢
  have hmod : Int.emod x 2305843009213693952 = x := Int.emod_eq_of_lt h0 (by omega)
  rw [hmod]
  split <;> omega

private theorem w_eq_decide (a b : W) : (a == b) = decide (a.toInt = b.toInt) := by
  by_cases h : a = b
  · subst h; simp
  · have hne : a.toInt ≠ b.toInt := fun hi => h (BitVec.eq_of_toInt_eq hi)
    simp [h, hne]

private theorem w_ne_decide (a b : W) : (a != b) = decide (a.toInt ≠ b.toInt) := by
  simp only [bne, w_eq_decide, decide_not]

private theorem slt_decide (a b : W) : BitVec.slt a b = decide (a.toInt < b.toInt) :=
  BitVec.slt_eq_decide

private theorem sle_decide (a b : W) : BitVec.sle a b = decide (a.toInt ≤ b.toInt) :=
  BitVec.sle_eq_decide

private theorem w_and_toInt_small {x y : W}
    (hx0 : 0 ≤ x.toInt) (hx1 : x.toInt ≤ 63)
    (hy0 : 0 ≤ y.toInt) (hy1 : y.toInt ≤ 63) :
    (x &&& y).toInt = aFxAndInt x.toInt y.toInt := by
  have hxnat : x.toInt = (x.toNat : Int) := by
    have := BitVec.toInt_eq_toNat_cond x
    split at this <;> omega
  have hynat : y.toInt = (y.toNat : Int) := by
    have := BitVec.toInt_eq_toNat_cond y
    split at this <;> omega
  have hxle : x.toNat ≤ 63 := by omega
  have hand_le : x.toNat &&& y.toNat ≤ 63 := by
    have hle : x.toNat &&& y.toNat ≤ x.toNat := Nat.and_le_left
    omega
  have hand_int : (x &&& y).toInt = ((x.toNat &&& y.toNat : Nat) : Int) := by
    have := BitVec.toInt_eq_toNat_cond (x &&& y)
    rw [BitVec.toNat_and] at this
    split at this <;> omega
  rw [hand_int]
  dsimp only [aFxAndInt]
  rw [hxnat, hynat]
  have hmx : Int.emod (x.toNat : Int) aFxModVal = (x.toNat : Int) :=
    Int.emod_eq_of_lt (by omega) (by dsimp only [aFxModVal]; omega)
  have hmy : Int.emod (y.toNat : Int) aFxModVal = (y.toNat : Int) :=
    Int.emod_eq_of_lt (by omega) (by dsimp only [aFxModVal]; omega)
  rw [hmx, hmy]
  have ht1 : ((x.toNat : Int)).toNat = x.toNat := Int.toNat_natCast x.toNat
  have ht2 : ((y.toNat : Int)).toNat = y.toNat := Int.toNat_natCast y.toNat
  rw [ht1, ht2]
  exact (aFxWrap_nonneg_small (by omega) (by dsimp only [aFxHalf]; omega)).symm

private theorem aFxAndInt_nonneg_le {x y : Int} (hx0 : 0 ≤ x) (hx1 : x ≤ 63)
    (hy0 : 0 ≤ y) (hy1 : y ≤ 63) :
    0 ≤ aFxAndInt x y ∧ aFxAndInt x y ≤ 63 := by
  dsimp only [aFxAndInt]
  have hmx : Int.emod x aFxModVal = x := Int.emod_eq_of_lt hx0 (by dsimp only [aFxModVal]; omega)
  have hmy : Int.emod y aFxModVal = y := Int.emod_eq_of_lt hy0 (by dsimp only [aFxModVal]; omega)
  rw [hmx, hmy]
  have hle : x.toNat &&& y.toNat ≤ x.toNat := Nat.and_le_left
  have hxnat : x.toNat ≤ 63 := by omega
  have hle63 : x.toNat &&& y.toNat ≤ 63 := Nat.le_trans hle hxnat
  have hw : aFxWrap ((x.toNat &&& y.toNat : Nat) : Int) = ((x.toNat &&& y.toNat : Nat) : Int) :=
    aFxWrap_nonneg_small (by omega) (by dsimp only [aFxHalf]; omega)
  change 0 ≤ aFxWrap ((x.toNat &&& y.toNat : Nat) : Int) ∧
         aFxWrap ((x.toNat &&& y.toNat : Nat) : Int) ≤ 63
  rw [hw]
  omega

private theorem w_sub_toInt_small {a b : W}
    (ha0 : 0 ≤ a.toInt) (ha1 : a.toInt ≤ 4503599627370495)
    (hb0 : 0 ≤ b.toInt) (hb1 : b.toInt ≤ a.toInt) :
    (a - b).toInt = a.toInt - b.toInt := by
  have hanat : a.toInt = (a.toNat : Int) := by
    have := BitVec.toInt_eq_toNat_cond a
    split at this <;> omega
  have hbnat : b.toInt = (b.toNat : Int) := by
    have := BitVec.toInt_eq_toNat_cond b
    split at this <;> omega
  have hble : b.toNat ≤ a.toNat := by omega
  have hale : a.toNat ≤ 4503599627370495 := by omega
  have hsub_nat : (a - b).toNat = a.toNat - b.toNat := by
    rw [BitVec.toNat_sub]
    omega
  have hsub_int : (a - b).toInt = ((a.toNat - b.toNat : Nat) : Int) := by
    have := BitVec.toInt_eq_toNat_cond (a - b)
    rw [hsub_nat] at this
    split at this <;> omega
  omega

private theorem load_u64_lit (args : Slice) (k : Nat) (hk : k + 8 ≤ args.len.toInt) :
    args.load (OfNat.ofNat k : W) 0 8 = some (BitVec.ofNat 64 (rdLE args.mem k 8)) := by
  have hlen_lt : args.len.toInt < 2 ^ 63 := BitVec.toInt_lt (x := args.len)
  have hk_small : k < 2 ^ 63 := by omega
  have hoff_nat : (OfNat.ofNat k : W).toNat = k := by
    change (BitVec.ofNat 64 k).toNat = k
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt (by omega)
  have hoff_int : (OfNat.ofNat k : W).toInt = (k : Int) := by
    have := BitVec.toInt_eq_toNat_cond (OfNat.ofNat k : W)
    rw [hoff_nat] at this
    split at this <;> omega
  unfold Slice.load inRange
  rw [hoff_int, hoff_nat]
  simp only [Nat.add_zero, Nat.zero_add]
  rw [ite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]

private theorem some_bool_of_iff {o : Option W} {b : Bool}
    (hbin : o = some (0 : W) ∨ o = some (1 : W))
    (hiff : o = some (1 : W) ↔ b = true) :
    o = some (boolToW b) := by
  cases b
  · rcases hbin with h0 | h1
    · exact h0
    · exfalso; exact Bool.false_ne_true (hiff.mp h1)
  · exact hiff.mpr rfl

/-- **F1 (`os_net_zone_v4` equivalence on `inFix61`)**:
for all four `inFix61` words `a, b, c, d`, the freestanding Typed Alien-S leaf
`os_net_zone_v4` returns `some (BitVec.ofInt 64 z)` where `z` is the exact output
of `OsNetAccessExtracted.os_net_access_os_net_zone_v4_typed`. -/
theorem F1_os_net_zone_v4_equiv (a b c d : W)
    (ha : inFix61 a) (hb : inFix61 b) (hc : inFix61 c) (hd : inFix61 d) :
    os_net_zone_v4 a b c d =
      some (BitVec.ofInt 64
        (os_net_access_os_net_zone_v4_typed a.toInt b.toInt c.toInt d.toInt)) := by
  have wa := aFxWrap_of_inFix61 ha
  have wb := aFxWrap_of_inFix61 hb
  have wc := aFxWrap_of_inFix61 hc
  have wd := aFxWrap_of_inFix61 hd
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 255 → aFxWrap n = n :=
    fun n h0 h1 => aFxWrap_nonneg_small h0 (by dsimp only [aFxHalf]; omega)
  unfold os_net_zone_v4 os_net_access_os_net_zone_v4_typed
  unfold os_net_access_os_net_octet_p_typed os_net_access_os_net_v4_deny_p_typed
  unfold os_net_access_os_net_v4_lan_p_typed
  simp only [wa, wb, wc, wd, slt_decide, sle_decide, w_eq_decide,
             show (0 : W).toInt = 0 from rfl, show (2 : W).toInt = 2 from rfl,
             show (10 : W).toInt = 10 from rfl, show (16 : W).toInt = 16 from rfl,
             show (18 : W).toInt = 18 from rfl, show (19 : W).toInt = 19 from rfl,
             show (31 : W).toInt = 31 from rfl, show (48 : W).toInt = 48 from rfl,
             show (51 : W).toInt = 51 from rfl, show (52 : W).toInt = 52 from rfl,
             show (63 : W).toInt = 63 from rfl, show (64 : W).toInt = 64 from rfl,
             show (88 : W).toInt = 88 from rfl, show (99 : W).toInt = 99 from rfl,
             show (100 : W).toInt = 100 from rfl, show (113 : W).toInt = 113 from rfl,
             show (127 : W).toInt = 127 from rfl, show (129 : W).toInt = 129 from rfl,
             show (168 : W).toInt = 168 from rfl, show (169 : W).toInt = 169 from rfl,
             show (172 : W).toInt = 172 from rfl, show (175 : W).toInt = 175 from rfl,
             show (192 : W).toInt = 192 from rfl, show (193 : W).toInt = 193 from rfl,
             show (196 : W).toInt = 196 from rfl, show (198 : W).toInt = 198 from rfl,
             show (200 : W).toInt = 200 from rfl, show (203 : W).toInt = 203 from rfl,
             show (224 : W).toInt = 224 from rfl, show (254 : W).toInt = 254 from rfl,
             show (255 : W).toInt = 255 from rfl,
             hwrap 0 (by omega) (by omega), hwrap 2 (by omega) (by omega),
             hwrap 10 (by omega) (by omega), hwrap 16 (by omega) (by omega),
             hwrap 18 (by omega) (by omega), hwrap 19 (by omega) (by omega),
             hwrap 31 (by omega) (by omega), hwrap 48 (by omega) (by omega),
             hwrap 51 (by omega) (by omega), hwrap 52 (by omega) (by omega),
             hwrap 63 (by omega) (by omega), hwrap 64 (by omega) (by omega),
             hwrap 88 (by omega) (by omega), hwrap 99 (by omega) (by omega),
             hwrap 100 (by omega) (by omega), hwrap 113 (by omega) (by omega),
             hwrap 127 (by omega) (by omega), hwrap 129 (by omega) (by omega),
             hwrap 168 (by omega) (by omega), hwrap 169 (by omega) (by omega),
             hwrap 172 (by omega) (by omega), hwrap 175 (by omega) (by omega),
             hwrap 192 (by omega) (by omega), hwrap 193 (by omega) (by omega),
             hwrap 196 (by omega) (by omega), hwrap 198 (by omega) (by omega),
             hwrap 200 (by omega) (by omega), hwrap 203 (by omega) (by omega),
             hwrap 224 (by omega) (by omega), hwrap 254 (by omega) (by omega),
             hwrap 255 (by omega) (by omega)]
  split
  · rename_i hbad
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    have hnot : (if h : (decide (a.toInt ≥ 0) && decide (a.toInt ≤ 255)) = true then
                   if h : (decide (b.toInt ≥ 0) && decide (b.toInt ≤ 255)) = true then
                     if h : (decide (c.toInt ≥ 0) && decide (c.toInt ≤ 255)) = true then
                       decide (d.toInt ≥ 0) && decide (d.toInt ≤ 255)
                     else false
                   else false
                 else false) = false := by
      split <;> try rfl
      · split <;> try rfl
        · split <;> try rfl
          · simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]
            simp only [Bool.and_eq_true, decide_eq_true_eq] at *
            omega
    rw [hnot]; rfl
  · rename_i hok
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hok
    have hoct : (if h : (decide (a.toInt ≥ 0) && decide (a.toInt ≤ 255)) = true then
                   if h : (decide (b.toInt ≥ 0) && decide (b.toInt ≤ 255)) = true then
                     if h : (decide (c.toInt ≥ 0) && decide (c.toInt ≤ 255)) = true then
                       decide (d.toInt ≥ 0) && decide (d.toInt ≤ 255)
                     else false
                   else false
                 else false) = true := by
      have ha' : (decide (a.toInt ≥ 0) && decide (a.toInt ≤ 255)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      have hb' : (decide (b.toInt ≥ 0) && decide (b.toInt ≤ 255)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      have hc' : (decide (c.toInt ≥ 0) && decide (c.toInt ≤ 255)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      have hd' : (decide (d.toInt ≥ 0) && decide (d.toInt ≤ 255)) = true := by
        simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
      simp [ha', hb', hc', hd']
    rw [hoct]
    simp only [Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    -- Both deny and lan boolean expressions are identical up to || / && associativity!
    simp only [show decide (224 ≤ a.toInt) = decide (a.toInt ≥ 224) from rfl,
               show decide (18 ≤ b.toInt) = decide (b.toInt ≥ 18) from rfl,
               show decide (64 ≤ b.toInt) = decide (b.toInt ≥ 64) from rfl,
               show decide (16 ≤ b.toInt) = decide (b.toInt ≥ 16) from rfl,
               Bool.or_assoc, Bool.and_assoc]
    split
    · rfl
    · split
      · rename_i h127; rw [decide_eq_true_eq] at h127; rw [dite_eq_left h127]; rfl
      · rename_i hn127; rw [decide_eq_true_eq] at hn127; rw [dite_eq_right hn127]
        split <;> rfl

/-- **F2 (`os_net_prov_ok` equivalence on `inFix61`)**:
for all four `inFix61` words `dom_hwm, dom_fhwm, dom_sinks, req_sink`, the freestanding
leaf `os_net_prov_ok` returns `some (boolToW b)` where `b` is the exact output of
`OsNetAccessExtracted.os_net_access_os_net_prov_ok_typed`. -/
theorem F2_os_net_prov_ok_equiv (dom_hwm dom_fhwm dom_sinks req_sink : W)
    (hh : inFix61 dom_hwm) (hf : inFix61 dom_fhwm)
    (hs : inFix61 dom_sinks) (hr : inFix61 req_sink) :
    os_net_prov_ok dom_hwm dom_fhwm dom_sinks req_sink =
      some (boolToW
        (os_net_access_os_net_prov_ok_typed
          dom_hwm.toInt dom_fhwm.toInt dom_sinks.toInt req_sink.toInt)) := by
  have wh := aFxWrap_of_inFix61 hh
  have wf := aFxWrap_of_inFix61 hf
  have ws := aFxWrap_of_inFix61 hs
  have wr := aFxWrap_of_inFix61 hr
  unfold os_net_prov_ok os_net_access_os_net_prov_ok_typed os_net_access_os_net_mask_p_typed
  simp only [wh, wf, ws, wr, slt_decide, sle_decide, w_eq_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (2 : W).toInt = 2 from rfl,
             show (3 : W).toInt = 3 from rfl, show (4 : W).toInt = 4 from rfl,
             show (8 : W).toInt = 8 from rfl, show (16 : W).toInt = 16 from rfl,
             show (63 : W).toInt = 63 from rfl]
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 63 → aFxWrap n = n :=
    fun n h0 h1 => aFxWrap_nonneg_small h0 (by dsimp only [aFxHalf]; omega)
  simp only [hwrap 0 (by omega) (by omega), hwrap 2 (by omega) (by omega),
             hwrap 3 (by omega) (by omega), hwrap 4 (by omega) (by omega),
             hwrap 8 (by omega) (by omega), hwrap 16 (by omega) (by omega),
             hwrap 63 (by omega) (by omega)]
  split
  · rename_i hbad
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at hbad
    have hfalse : (if h : (decide (dom_hwm.toInt ≥ 0) && decide (dom_hwm.toInt ≤ 4)) = true then
                     if h : (decide (dom_fhwm.toInt ≥ 0) && decide (dom_fhwm.toInt ≤ 4)) = true then
                       if h : (decide (dom_sinks.toInt ≥ 0) && decide (dom_sinks.toInt ≤ 63)) = true then
                         if h : (decide (req_sink.toInt = 8) || decide (req_sink.toInt = 16)) = true then
                           if h : dom_hwm.toInt < 3 then
                             if h : dom_fhwm.toInt < 2 then
                               if h : (!(decide (dom_hwm.toInt = 2) && decide (req_sink.toInt = 16))) = true then
                                 decide (aFxWrap (aFxAndInt dom_sinks.toInt req_sink.toInt) = req_sink.toInt)
                               else false
                             else false
                           else false
                         else false
                       else false
                     else false
                   else false) = false := by
      split <;> try rfl
      split <;> try rfl
      split <;> try rfl
      split <;> try rfl
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at *
      omega
    rw [hfalse]; rfl
  · rename_i hok
    simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, not_or, not_and] at hok
    have hband := w_and_toInt_small (by omega : 0 ≤ dom_sinks.toInt) (by omega : dom_sinks.toInt ≤ 63)
                    (by omega : 0 ≤ req_sink.toInt) (by omega : req_sink.toInt ≤ 63)
    have hband_rng := aFxAndInt_nonneg_le (by omega : 0 ≤ dom_sinks.toInt) (by omega : dom_sinks.toInt ≤ 63)
                        (by omega : 0 ≤ req_sink.toInt) (by omega : req_sink.toInt ≤ 63)
    have hband_w := hwrap (aFxAndInt dom_sinks.toInt req_sink.toInt) hband_rng.1 hband_rng.2
    rw [hband, hband_w]
    have h1 : (decide (dom_hwm.toInt ≥ 0) && decide (dom_hwm.toInt ≤ 4)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h2 : (decide (dom_fhwm.toInt ≥ 0) && decide (dom_fhwm.toInt ≤ 4)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h3 : (decide (dom_sinks.toInt ≥ 0) && decide (dom_sinks.toInt ≤ 63)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h4 : (decide (req_sink.toInt = 8) || decide (req_sink.toInt = 16)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left h1, dite_eq_left h2, dite_eq_left h3, dite_eq_left h4]
    split
    · rename_i hf2
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq] at hf2
      have hres : (if h : dom_hwm.toInt < 3 then
                     if h : dom_fhwm.toInt < 2 then
                       if h : (!(decide (dom_hwm.toInt = 2) && decide (req_sink.toInt = 16))) = true then
                         decide (aFxAndInt dom_sinks.toInt req_sink.toInt = req_sink.toInt)
                       else false
                     else false
                   else false) = false := by
        split <;> try rfl
        split <;> try rfl
        split <;> try rfl
        simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not] at *
        omega
      rw [hres]; rfl
    · rename_i ht2
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, not_or, not_and] at ht2
      rw [dite_eq_left (by omega), dite_eq_left (by omega)]
      have hn216 : (!(decide (dom_hwm.toInt = 2) && decide (req_sink.toInt = 16))) = true := by
        simp only [Bool.not_eq_true', Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
      rw [dite_eq_left hn216, decide_eq_true (by omega)]; rfl

/-- **F3 (`os_net_zone_ok` equivalence on `inFix61`)**:
for all four `inFix61` words `zone, cap_zones, untrusted, lo_dev`, the freestanding
leaf `os_net_zone_ok` returns `some (boolToW b)` where `b` is the exact output of
`OsNetAccessExtracted.os_net_access_os_net_zone_ok_typed`. -/
theorem F3_os_net_zone_ok_equiv (zone cap_zones untrusted lo_dev : W)
    (hz : inFix61 zone) (hc : inFix61 cap_zones)
    (hu : inFix61 untrusted) (hl : inFix61 lo_dev) :
    os_net_zone_ok zone cap_zones untrusted lo_dev =
      some (boolToW
        (os_net_access_os_net_zone_ok_typed
          zone.toInt cap_zones.toInt untrusted.toInt lo_dev.toInt)) := by
  have wz := aFxWrap_of_inFix61 hz
  have wc := aFxWrap_of_inFix61 hc
  have wu := aFxWrap_of_inFix61 hu
  have wl := aFxWrap_of_inFix61 hl
  unfold os_net_zone_ok os_net_access_os_net_zone_ok_typed
  unfold os_net_access_os_net_mask_p_typed os_net_access_os_net_flag_p_typed
  unfold os_net_access_os_net_zone_bit_typed
  simp only [wz, wc, wu, wl, slt_decide, w_eq_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (2 : W).toInt = 2 from rfl, show (3 : W).toInt = 3 from rfl,
             show (7 : W).toInt = 7 from rfl]
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 63 → aFxWrap n = n :=
    fun n h0 h1 => aFxWrap_nonneg_small h0 (by dsimp only [aFxHalf]; omega)
  simp only [hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 2 (by omega) (by omega), hwrap 3 (by omega) (by omega),
             hwrap 7 (by omega) (by omega)]
  split
  · rename_i hbad
    simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad
    have hfalse : (if h : zone.toInt ≥ 1 then
                     if h : zone.toInt ≤ 3 then
                       if h : (decide (cap_zones.toInt ≥ 0) && decide (cap_zones.toInt ≤ 7)) = true then
                         if h : (decide (untrusted.toInt = 0) || decide (untrusted.toInt = 1)) = true then
                           if h : (decide (lo_dev.toInt = 0) || decide (lo_dev.toInt = 1)) = true then
                             if h : aFxWrap (aFxAndInt cap_zones.toInt
                               (if h : zone.toInt = 1 then 1 else if h : zone.toInt = 2 then 2
                                else if h : zone.toInt = 3 then 4 else 0)) =
                               aFxWrap (if h : zone.toInt = 1 then 1 else if h : zone.toInt = 2 then 2
                                else if h : zone.toInt = 3 then 4 else 0) then
                               if h : (!decide (zone.toInt = 1) ||
                                       decide (lo_dev.toInt = 1) && decide (untrusted.toInt = 0)) = true then
                                 !decide (zone.toInt = 2) || decide (untrusted.toInt = 0)
                               else false
                             else false
                           else false
                         else false
                       else false
                     else false
                   else false) = false := by
      split <;> try rfl
      split <;> try rfl
      split <;> try rfl
      split <;> try rfl
      split <;> try rfl
      simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at *
      omega
    rw [hfalse]; rfl
  · rename_i hok
    simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hok
    have h1 : zone.toInt ≥ 1 := by omega
    have h2 : zone.toInt ≤ 3 := by omega
    have h3 : (decide (cap_zones.toInt ≥ 0) && decide (cap_zones.toInt ≤ 7)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    have h4 : (decide (untrusted.toInt = 0) || decide (untrusted.toInt = 1)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    have h5 : (decide (lo_dev.toInt = 0) || decide (lo_dev.toInt = 1)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [dite_eq_left h1, dite_eq_left h2, dite_eq_left h3, dite_eq_left h4, dite_eq_left h5]
    have hzcases : zone.toInt = 1 ∨ zone.toInt = 2 ∨ zone.toInt = 3 := by omega
    rcases hzcases with hzeq | hzeq | hzeq
    · have hband := w_and_toInt_small (by omega : 0 ≤ cap_zones.toInt) (by omega : cap_zones.toInt ≤ 63)
                      (by decide : 0 ≤ (1 : W).toInt) (by decide : (1 : W).toInt ≤ 63)
      have hbr := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_zones.toInt) (by omega : cap_zones.toInt ≤ 63)
                    (by omega : 0 ≤ (1 : Int)) (by omega : (1 : Int) ≤ 63)
      have hbw := hwrap (aFxAndInt cap_zones.toInt 1) hbr.1 hbr.2
      simp only [hzeq, Int.reduceEq, decide_true, decide_false, ↓reduceIte, ↓reduceDIte,
                 show (1 : W).toInt = 1 from rfl, hband, hbw,
                 hwrap 1 (by omega) (by omega), Bool.not_true, Bool.not_false,
                 Bool.true_and, Bool.false_or, Bool.true_or, Bool.false_and]
      split
      · rename_i hne; rw [decide_eq_true_eq] at hne; rw [dite_eq_right hne]; rfl
      · rename_i heq; rw [decide_eq_true_eq] at heq; rw [dite_eq_left (by omega)]
        split
        · rename_i hbad1
          simp only [Bool.or_eq_true, decide_eq_true_eq] at hbad1
          have hf1 : (decide (lo_dev.toInt = 1) && decide (untrusted.toInt = 0)) = false := by
            simp only [Bool.and_eq_false_iff, decide_eq_false_iff_not]; omega
          rw [dite_eq_right (by rw [hf1]; decide)]; rfl
        · rename_i hok1
          simp only [Bool.or_eq_true, decide_eq_true_eq, not_or] at hok1
          have ht1 : (decide (lo_dev.toInt = 1) && decide (untrusted.toInt = 0)) = true := by
            simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
          rw [dite_eq_left ht1]; rfl
    · have hband := w_and_toInt_small (by omega : 0 ≤ cap_zones.toInt) (by omega : cap_zones.toInt ≤ 63)
                      (by decide : 0 ≤ (2 : W).toInt) (by decide : (2 : W).toInt ≤ 63)
      have hbr := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_zones.toInt) (by omega : cap_zones.toInt ≤ 63)
                    (by omega : 0 ≤ (2 : Int)) (by omega : (2 : Int) ≤ 63)
      have hbw := hwrap (aFxAndInt cap_zones.toInt 2) hbr.1 hbr.2
      simp only [hzeq, Int.reduceEq, decide_true, decide_false, Bool.false_eq_true,
                 ↓reduceIte, ↓reduceDIte, Bool.not_true, Bool.not_false,
                 Bool.true_and, Bool.false_or, Bool.true_or, Bool.false_and]
      rw [hband, hbw, hwrap 2 (by omega) (by omega)]
      simp only [show (2 : W).toInt = 2 from rfl]
      split
      · rename_i hne; rw [decide_eq_true_eq] at hne; rw [dite_eq_right hne]; rfl
      · rename_i heq; rw [decide_eq_true_eq] at heq; rw [dite_eq_left (by omega)]
        split
        · rename_i hu0; rw [decide_eq_true_eq] at hu0; rw [decide_eq_false hu0]; rfl
        · rename_i hu0; rw [decide_eq_true_eq] at hu0; rw [decide_eq_true (by omega)]; rfl
    · have hband := w_and_toInt_small (by omega : 0 ≤ cap_zones.toInt) (by omega : cap_zones.toInt ≤ 63)
                      (by decide : 0 ≤ (4 : W).toInt) (by decide : (4 : W).toInt ≤ 63)
      have hbr := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_zones.toInt) (by omega : cap_zones.toInt ≤ 63)
                    (by omega : 0 ≤ (4 : Int)) (by omega : (4 : Int) ≤ 63)
      have hbw := hwrap (aFxAndInt cap_zones.toInt 4) hbr.1 hbr.2
      simp only [hzeq, Int.reduceEq, decide_false, Bool.false_eq_true,
                 ↓reduceIte, ↓reduceDIte, Bool.not_false, Bool.true_or, Bool.false_and]
      rw [hband, hbw, hwrap 4 (by omega) (by omega)]
      simp only [show (4 : W).toInt = 4 from rfl]
      split
      · rename_i hne; rw [decide_eq_true_eq] at hne; rw [dite_eq_right hne]; rfl
      · rename_i heq; rw [decide_eq_true_eq] at heq; rw [dite_eq_left (by omega)]; rfl

/-- **F4 short-slice fail-closed**: `os_net_dial_allowed_core` returns `some 0` whenever `args.len < 288`. -/
theorem F4_short_slice_denied (args : Slice) (hshort : args.len.toInt < 288) :
    os_net_dial_allowed_core args = some (0 : W) := by
  unfold os_net_dial_allowed_core
  rw [slt_decide]
  have h288 : (288 : W).toInt = 288 := rfl
  rw [h288, decide_eq_true hshort]
  rfl

/-- **F5 short-slice fail-closed**: `os_net_tx_chunk_ok` returns `some 0` whenever `args.len < 216`. -/
theorem F5_short_slice_denied (args : Slice) (hshort : args.len.toInt < 216) :
    os_net_tx_chunk_ok args = some (0 : W) := by
  unfold os_net_tx_chunk_ok
  rw [slt_decide]
  have h216 : (216 : W).toInt = 216 := rfl
  rw [h216, decide_eq_true hshort]
  rfl

/-- **F6 short-slice fail-closed**: `os_net_rx_chunk_ok` returns `some 0` whenever `args.len < 200`. -/
theorem F6_short_slice_denied (args : Slice) (hshort : args.len.toInt < 200) :
    os_net_rx_chunk_ok args = some (0 : W) := by
  unfold os_net_rx_chunk_ok
  rw [slt_decide]
  have h200 : (200 : W).toInt = 200 := rfl
  rw [h200, decide_eq_true hshort]
  rfl

private theorem load_u64_slot (args : Slice) (i : Nat) (hi : 8 * i + 8 ≤ args.len.toInt) :
    args.load (OfNat.ofNat (8 * i) : W) 0 8 = some (argWord args i) :=
  load_u64_lit args (8 * i) hi

private theorem some_zero_of_not_true {b : Bool} (h : b ≠ true) :
    some (0 : W) = some (boolToW b) := by
  cases b
  · rfl
  · exact absurd rfl h

private theorem dite_true_iff {p : Prop} [Decidable p] {b : Bool} :
    (if _ : p then b else false) = true ↔ p ∧ b = true := by
  by_cases hp : p <;> simp [hp]

private theorem dial_tail_eq (c1 : Bool) (c_sink prov_ok : Bool) (cr : Int) :
    (if c1 = true then some (0 : W)
     else
       Option.bind
         (if (!c_sink) = true then some true
          else some (decide ((boolToW prov_ok).toInt ≠ 1) ||
                     (decide (cr < 1) || decide (4503599627370495 < cr))))
         (fun sc : Bool => if sc = true then some (0 : W) else some (1 : W))) =
    some (if (if _ : (!c1) = true then
                if _ : c_sink = true then
                  if _ : prov_ok = true then
                    if _ : cr ≥ 1 then
                      decide (cr ≥ 0) && decide (cr ≤ 4503599627370495)
                    else false
                  else false
                else false
              else false) = true then (1 : W) else (0 : W)) := by
  cases c1 <;> cases c_sink <;> cases prov_ok
  all_goals
    try rfl
  all_goals
    simp only [boolToW, show (1 : W).toInt = 1 from rfl, Bool.not_true, Bool.not_false,
               Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    try rfl
  by_cases hcr : 1 ≤ cr ∧ cr ≤ 4503599627370495
  · have h1 : (decide (cr < 1) || decide (4503599627370495 < cr)) = false := by
      simp only [Bool.or_eq_false_iff, decide_eq_false_iff_not]; omega
    have h2 : cr ≥ 1 := by omega
    have h3 : (decide (cr ≥ 0) && decide (cr ≤ 4503599627370495)) = true := by
      simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    rw [h1, dite_eq_left h2, h3]; rfl
  · have h1 : (decide (cr < 1) || decide (4503599627370495 < cr)) = true := by
      simp only [Bool.or_eq_true, decide_eq_true_eq]; omega
    rw [h1]
    apply some_zero_of_not_true
    intro ht
    simp only [dite_true_iff, Bool.and_eq_true, decide_eq_true_eq] at ht
    omega

private theorem bool_not_eq {a b : Bool} (h : (!a) = b) : a = !b := by
  cases a <;> cases b <;> simp_all

/-- Helper: exact equivalence of the 15-word cap-liveness guard (F4). -/
private theorem cap_live_guard_equiv
    (cap_active anc_alive cap_boot live_boot cap_owner caller_dom
     cap_gen caller_gen cap_net_ep live_net_ep cap_slot_ep live_slot_ep
     now_ms lease_exp quarantined : W)
    (h0 : inFix61 cap_active) (h1 : inFix61 anc_alive) (h2 : inFix61 cap_boot)
    (h3 : inFix61 live_boot) (h4 : inFix61 cap_owner) (h5 : inFix61 caller_dom)
    (h6 : inFix61 cap_gen) (h7 : inFix61 caller_gen) (h8 : inFix61 cap_net_ep)
    (h9 : inFix61 live_net_ep) (h10 : inFix61 cap_slot_ep) (h11 : inFix61 live_slot_ep)
    (h12 : inFix61 now_ms) (h13 : inFix61 lease_exp) (h14 : inFix61 quarantined) :
    (!(cap_active != (1 : W) || (anc_alive != (1 : W) || (quarantined != (0 : W) ||
       (BitVec.slt cap_boot (1 : W) || (BitVec.slt (4503599627370495 : W) cap_boot ||
       (cap_boot != live_boot || (BitVec.slt cap_owner (1 : W) ||
       (BitVec.slt (4503599627370495 : W) cap_owner || (cap_owner != caller_dom ||
       (BitVec.slt cap_gen (1 : W) || (BitVec.slt (4503599627370495 : W) cap_gen ||
       (cap_gen != caller_gen || (BitVec.slt cap_net_ep (1 : W) ||
       (BitVec.slt (4503599627370495 : W) cap_net_ep || (cap_net_ep != live_net_ep ||
       (BitVec.slt cap_slot_ep (1 : W) || (BitVec.slt (4503599627370495 : W) cap_slot_ep ||
       (cap_slot_ep != live_slot_ep || (BitVec.slt now_ms (0 : W) ||
       (BitVec.slt (4503599627370495 : W) now_ms || (BitVec.slt lease_exp (0 : W) ||
       (BitVec.slt (4503599627370495 : W) lease_exp ||
       (lease_exp != (0 : W) && (BitVec.slt now_ms (1 : W) || BitVec.slt lease_exp now_ms))))))))))))))))))))))))) =
      os_net_access_os_net_cap_live_p_typed
        cap_active.toInt anc_alive.toInt cap_boot.toInt live_boot.toInt
        cap_owner.toInt caller_dom.toInt cap_gen.toInt caller_gen.toInt
        cap_net_ep.toInt live_net_ep.toInt cap_slot_ep.toInt live_slot_ep.toInt
        now_ms.toInt lease_exp.toInt quarantined.toInt := by
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 4503599627370495 → aFxWrap n = n :=
    fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
  unfold os_net_access_os_net_cap_live_p_typed os_net_access_os_net_cap_live_nq_p_typed
  unfold os_net_access_os_net_valid_id_p_typed os_net_access_os_net_lease_ok_typed
  unfold os_net_access_os_net_valid_ts_p_typed
  simp only [aFxWrap_of_inFix61 h0, aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2,
             aFxWrap_of_inFix61 h3, aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5,
             aFxWrap_of_inFix61 h6, aFxWrap_of_inFix61 h7, aFxWrap_of_inFix61 h8,
             aFxWrap_of_inFix61 h9, aFxWrap_of_inFix61 h10, aFxWrap_of_inFix61 h11,
             aFxWrap_of_inFix61 h12, aFxWrap_of_inFix61 h13, aFxWrap_of_inFix61 h14,
             hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 4503599627370495 (by omega) (by omega),
             slt_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (4503599627370495 : W).toInt = 4503599627370495 from rfl]
  apply Bool.eq_iff_iff.mpr
  simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_false_iff,
             Bool.and_eq_true, Bool.or_eq_true, dite_true_iff,
             decide_eq_false_iff_not, decide_eq_true_eq]
  constructor
  · intro hl
    rcases hl with ⟨ha, han, hq, hb1, hb2, hbeq, ho1, ho2, hoeq, hg1, hg2, hgeq,
                    hn1, hn2, hneq, hs1, hs2, hseq, hnm0, hnm1, hle0, hle1, hlease⟩
    refine ⟨⟨by omega, by omega, ⟨by omega, by omega⟩, by omega, ⟨by omega, by omega⟩, by omega,
             ⟨by omega, by omega⟩, by omega, ⟨by omega, by omega⟩, by omega, ⟨by omega, by omega⟩,
             by omega, ⟨by omega, by omega⟩, ⟨by omega, by omega⟩, by omega⟩, by omega⟩
  · intro hr
    rcases hr with ⟨⟨ha, han, ⟨hb1, hb2⟩, hbeq, ⟨ho1, ho2⟩, hoeq,
                     ⟨hg1, hg2⟩, hgeq, ⟨hn1, hn2⟩, hneq, ⟨hs1, hs2⟩, hseq,
                     ⟨hnm0, hnm1⟩, ⟨hle0, hle1⟩, hlease⟩, hq⟩
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega⟩

/-- Helper: exact equivalence of the second guard block in F4 (dom_untrusted, kind, ops, flags, sinks). -/
private theorem dial_block2_equiv
    (dom_untrusted cap_kind cap_ops cap_flags cap_sinks req_op : W)
    (hu : inFix61 dom_untrusted) (hk : inFix61 cap_kind) (ho : inFix61 cap_ops)
    (hf : inFix61 cap_flags) (hs : inFix61 cap_sinks) (hr : inFix61 req_op) :
    (!(BitVec.slt dom_untrusted (0 : W) || (BitVec.slt (1 : W) dom_untrusted ||
       (cap_kind != (0 : W) || (BitVec.slt cap_ops (1 : W) || (BitVec.slt (3 : W) cap_ops ||
       (((req_op != (1 : W) && req_op != (2 : W)) || ((cap_ops &&& req_op) != req_op ||
       (BitVec.slt cap_flags (0 : W) || (BitVec.slt (7 : W) cap_flags ||
       ((cap_flags &&& (2 : W)) != (0 : W) ||
       ((dom_untrusted != (0 : W) && ((cap_flags &&& (4 : W)) != (4 : W) || req_op != (1 : W))) ||
       (BitVec.slt cap_sinks (1 : W) || (BitVec.slt (63 : W) cap_sinks ||
       (cap_sinks &&& (39 : W)) != (0 : W)))))))))))))))) =
      (os_net_access_os_net_flag_p_typed dom_untrusted.toInt &&
       decide (aFxWrap cap_kind.toInt = aFxWrap 0) &&
       os_net_access_os_net_ops_shape_p_typed 0 cap_ops.toInt &&
       (decide (aFxWrap req_op.toInt = aFxWrap 1) || decide (aFxWrap req_op.toInt = aFxWrap 2)) &&
       decide (aFxWrap (aFxAndInt cap_ops.toInt req_op.toInt) = aFxWrap req_op.toInt) &&
       os_net_access_os_net_mask_p_typed cap_flags.toInt 7 &&
       decide (aFxWrap (aFxAndInt cap_flags.toInt 2) = aFxWrap 0) &&
       (decide (aFxWrap dom_untrusted.toInt = aFxWrap 0) ||
        (decide (aFxWrap (aFxAndInt cap_flags.toInt 4) = aFxWrap 4) &&
         decide (aFxWrap req_op.toInt = aFxWrap 1))) &&
       os_net_access_os_net_sinks_shape_p_typed cap_sinks.toInt) := by
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 63 → aFxWrap n = n :=
    fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
  unfold os_net_access_os_net_flag_p_typed os_net_access_os_net_ops_shape_p_typed
  unfold os_net_access_os_net_mask_p_typed os_net_access_os_net_sinks_shape_p_typed
  simp only [aFxWrap_of_inFix61 hu, aFxWrap_of_inFix61 hk, aFxWrap_of_inFix61 ho,
             aFxWrap_of_inFix61 hf, aFxWrap_of_inFix61 hs, aFxWrap_of_inFix61 hr,
             hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 2 (by omega) (by omega), hwrap 3 (by omega) (by omega),
             hwrap 4 (by omega) (by omega), hwrap 7 (by omega) (by omega),
             hwrap 63 (by omega) (by omega),
             slt_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (2 : W).toInt = 2 from rfl, show (3 : W).toInt = 3 from rfl,
             show (4 : W).toInt = 4 from rfl, show (7 : W).toInt = 7 from rfl,
             show (63 : W).toInt = 63 from rfl]
  apply Bool.eq_iff_iff.mpr
  simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_false_iff,
             Bool.and_eq_true, Bool.or_eq_true, decide_eq_false_iff_not, decide_eq_true_eq]
  constructor
  · intro hl
    rcases hl with ⟨hu0, hu1, hk0, ho1, ho3, hreq, hopa, hf0, hf7, hf2, huntr, hs1, hs63, hs39⟩
    have ha1 := w_and_toInt_small (by omega : 0 ≤ cap_ops.toInt) (by omega : cap_ops.toInt ≤ 63)
                  (by omega : 0 ≤ req_op.toInt) (by omega : req_op.toInt ≤ 63)
    have ha2 := w_and_toInt_small (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by decide : 0 ≤ (2 : W).toInt) (by decide : (2 : W).toInt ≤ 63)
    have ha3 := w_and_toInt_small (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by decide : 0 ≤ (4 : W).toInt) (by decide : (4 : W).toInt ≤ 63)
    have ha4 := w_and_toInt_small (by omega : 0 ≤ cap_sinks.toInt) (by omega : cap_sinks.toInt ≤ 63)
                  (by decide : 0 ≤ (39 : W).toInt) (by decide : (39 : W).toInt ≤ 63)
    have hr1 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_ops.toInt) (by omega : cap_ops.toInt ≤ 63)
                  (by omega : 0 ≤ req_op.toInt) (by omega : req_op.toInt ≤ 63)
    have hr2 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by omega : 0 ≤ (2 : Int)) (by omega : (2 : Int) ≤ 63)
    have hr3 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by omega : 0 ≤ (4 : Int)) (by omega : (4 : Int) ≤ 63)
    have hr4 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_sinks.toInt) (by omega : cap_sinks.toInt ≤ 63)
                  (by omega : 0 ≤ (39 : Int)) (by omega : (39 : Int) ≤ 63)
    have h39w : (39 : W).toInt = 39 := rfl
    have h2w : (2 : W).toInt = 2 := rfl
    have h4w : (4 : W).toInt = 4 := rfl
    rw [ha1] at hopa; rw [ha2, h2w] at hf2; rw [ha3, h4w] at huntr; rw [ha4, h39w] at hs39
    rw [hwrap _ hr1.1 hr1.2, hwrap _ hr2.1 hr2.2, hwrap _ hr3.1 hr3.2, hwrap _ hr4.1 hr4.2]
    have hops_ok : (if h : True then decide (cap_ops.toInt ≥ 1) && decide (cap_ops.toInt ≤ 3)
                    else if h : (0 : Int) = 1 then decide (cap_ops.toInt = 4) || decide (cap_ops.toInt = aFxWrap 12)
                    else if h : (0 : Int) = 2 then decide (cap_ops.toInt = aFxWrap 16) else false) = true := by
      rw [dite_eq_left trivial]; simp only [Bool.and_eq_true, decide_eq_true_eq]; omega
    refine ⟨⟨⟨⟨⟨⟨⟨⟨by omega, by omega⟩, hops_ok⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩, by omega⟩,
            ⟨⟨by omega, by omega⟩, by omega⟩⟩
  · intro hr
    rcases hr with ⟨⟨⟨⟨⟨⟨⟨⟨hu', hk0⟩, hops⟩, hreq⟩, hopa⟩, hf'⟩, hf2⟩, huntr⟩, ⟨⟨hs1, hs63⟩, hs39⟩⟩
    rw [dite_eq_left trivial] at hops
    simp only [Bool.and_eq_true, decide_eq_true_eq] at hops
    have ha1 := w_and_toInt_small (by omega : 0 ≤ cap_ops.toInt) (by omega : cap_ops.toInt ≤ 63)
                  (by omega : 0 ≤ req_op.toInt) (by omega : req_op.toInt ≤ 63)
    have ha2 := w_and_toInt_small (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by decide : 0 ≤ (2 : W).toInt) (by decide : (2 : W).toInt ≤ 63)
    have ha3 := w_and_toInt_small (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by decide : 0 ≤ (4 : W).toInt) (by decide : (4 : W).toInt ≤ 63)
    have ha4 := w_and_toInt_small (by omega : 0 ≤ cap_sinks.toInt) (by omega : cap_sinks.toInt ≤ 63)
                  (by decide : 0 ≤ (39 : W).toInt) (by decide : (39 : W).toInt ≤ 63)
    have hr1 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_ops.toInt) (by omega : cap_ops.toInt ≤ 63)
                  (by omega : 0 ≤ req_op.toInt) (by omega : req_op.toInt ≤ 63)
    have hr2 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by omega : 0 ≤ (2 : Int)) (by omega : (2 : Int) ≤ 63)
    have hr3 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_flags.toInt) (by omega : cap_flags.toInt ≤ 63)
                  (by omega : 0 ≤ (4 : Int)) (by omega : (4 : Int) ≤ 63)
    have hr4 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_sinks.toInt) (by omega : cap_sinks.toInt ≤ 63)
                  (by omega : 0 ≤ (39 : Int)) (by omega : (39 : Int) ≤ 63)
    rw [hwrap _ hr1.1 hr1.2] at hopa
    rw [hwrap _ hr2.1 hr2.2] at hf2
    rw [hwrap _ hr3.1 hr3.2] at huntr
    rw [hwrap _ hr4.1 hr4.2] at hs39
    have h39w : (39 : W).toInt = 39 := rfl
    have h2w : (2 : W).toInt = 2 := rfl
    have h4w : (4 : W).toInt = 4 := rfl
    rw [ha1, ha2, ha3, ha4, h2w, h4w, h39w]
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega, by omega⟩

/-- Helper: exact equivalence of the third guard block in F4 (scheme, tls, ports, host_match, host_ip). -/
private theorem dial_block3_equiv
    (cap_schemes cap_tls cap_pmin cap_pmax req_scheme req_port host_match host_ip : W)
    (hcs : inFix61 cap_schemes) (hct : inFix61 cap_tls) (hp1 : inFix61 cap_pmin)
    (hp2 : inFix61 cap_pmax) (hrs : inFix61 req_scheme) (hrp : inFix61 req_port)
    (hhm : inFix61 host_match) (hhi : inFix61 host_ip) :
    (!(BitVec.slt req_scheme (1 : W) || (BitVec.slt (32 : W) req_scheme ||
       ((req_scheme &&& (req_scheme - (1 : W))) != (0 : W) ||
       (BitVec.slt cap_schemes (1 : W) || (BitVec.slt (63 : W) cap_schemes ||
       (BitVec.slt cap_tls (0 : W) || (BitVec.slt (3 : W) cap_tls ||
       (((cap_tls == (0 : W) && (cap_schemes &&& (7 : W)) != (0 : W)) ||
       ((cap_tls != (0 : W) && (cap_schemes &&& (56 : W)) != (0 : W)) ||
       ((cap_schemes &&& req_scheme) != req_scheme ||
       (BitVec.slt cap_pmin (1 : W) || (BitVec.slt req_port cap_pmin ||
       (BitVec.slt cap_pmax req_port || (BitVec.slt (65535 : W) cap_pmax ||
       (host_match != (1 : W) || (BitVec.slt host_ip (0 : W) ||
       (BitVec.slt (1 : W) host_ip ||
       (host_ip != (0 : W) && (cap_tls != (0 : W) && cap_tls != (3 : W)))))))))))))))))))))) =
      (os_net_access_os_net_scheme_tls_ok_typed req_scheme.toInt cap_schemes.toInt cap_tls.toInt &&
       os_net_access_os_net_port_ok_typed cap_pmin.toInt cap_pmax.toInt req_port.toInt &&
       decide (aFxWrap host_match.toInt = aFxWrap 1) &&
       os_net_access_os_net_flag_p_typed host_ip.toInt &&
       (decide (aFxWrap host_ip.toInt = aFxWrap 0) ||
        decide (aFxWrap cap_tls.toInt = aFxWrap 0) ||
        decide (aFxWrap cap_tls.toInt = aFxWrap 3))) := by
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 65535 → aFxWrap n = n :=
    fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
  unfold os_net_access_os_net_scheme_tls_ok_typed os_net_access_os_net_bit_p_typed
  unfold os_net_access_os_net_cap_scheme_tls_p_typed os_net_access_os_net_mask_p_typed
  unfold os_net_access_os_net_port_ok_typed os_net_access_os_net_flag_p_typed
  simp only [aFxWrap_of_inFix61 hcs, aFxWrap_of_inFix61 hct, aFxWrap_of_inFix61 hp1,
             aFxWrap_of_inFix61 hp2, aFxWrap_of_inFix61 hrs, aFxWrap_of_inFix61 hrp,
             aFxWrap_of_inFix61 hhm, aFxWrap_of_inFix61 hhi,
             hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 3 (by omega) (by omega), hwrap 32 (by omega) (by omega),
             hwrap 63 (by omega) (by omega), hwrap 65535 (by omega) (by omega),
             slt_decide, w_eq_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (3 : W).toInt = 3 from rfl, show (32 : W).toInt = 32 from rfl,
             show (63 : W).toInt = 63 from rfl, show (65535 : W).toInt = 65535 from rfl]
  apply Bool.eq_iff_iff.mpr
  simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_false_iff,
             Bool.and_eq_true, Bool.or_eq_true, dite_true_iff,
             decide_eq_false_iff_not, decide_eq_true_eq]
  constructor
  · intro hl
    rcases hl with ⟨hrs1, hrs32, hrpow, hcs1, hcs63, hct0, hct3, ht0, htn0, hband,
                    hp1ge, hple, hprle, hp2le, hhm1, hhi0, hhi1, hhip⟩
    have h1w : (1 : W).toInt = 1 := rfl
    have h7w : (7 : W).toInt = 7 := rfl
    have h56w : (56 : W).toInt = 56 := rfl
    have hsub1 := w_sub_toInt_small (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 4503599627370495)
                    (by omega : 0 ≤ (1 : W).toInt) (by omega : (1 : W).toInt ≤ req_scheme.toInt)
    have ha_pow := w_and_toInt_small (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
                     (by omega : 0 ≤ (req_scheme - (1 : W)).toInt) (by omega : (req_scheme - (1 : W)).toInt ≤ 63)
    have ha_7 := w_and_toInt_small (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ (7 : W).toInt) (by omega : (7 : W).toInt ≤ 63)
    have ha_56 := w_and_toInt_small (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                    (by omega : 0 ≤ (56 : W).toInt) (by omega : (56 : W).toInt ≤ 63)
    have ha_s := w_and_toInt_small (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
    rw [hsub1, h1w] at ha_pow
    have hr_pow := aFxAndInt_nonneg_le (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
                     (by omega : 0 ≤ req_scheme.toInt - 1) (by omega : req_scheme.toInt - 1 ≤ 63)
    have hr_7 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ (7 : Int)) (by omega : (7 : Int) ≤ 63)
    have hr_56 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                    (by omega : 0 ≤ (56 : Int)) (by omega : (56 : Int) ≤ 63)
    have hr_s := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
    rw [ha_pow] at hrpow; rw [ha_7, h7w] at ht0; rw [ha_56, h56w] at htn0; rw [ha_s] at hband
    have hsw : aFxWrap (req_scheme.toInt - 1) = req_scheme.toInt - 1 := hwrap _ (by omega) (by omega)
    simp only [aFxSubInt, aFxWrap_of_inFix61 hrs, hwrap 1 (by omega) (by omega), hsw,
               hwrap _ hr_pow.1 (by omega), hwrap _ hr_7.1 (by omega),
               hwrap _ hr_56.1 (by omega), hwrap _ hr_s.1 (by omega)]
    refine ⟨⟨⟨⟨⟨⟨⟨by omega, by omega⟩, by omega⟩, ⟨by omega, by omega, ⟨by omega, by omega⟩, ?_⟩, by omega⟩,
               ⟨⟨⟨by omega, by omega⟩, by omega⟩, by omega⟩⟩, by omega⟩, by omega⟩, by omega⟩
    by_cases hz : cap_tls.toInt = 0
    · rw [dite_eq_left hz]; exact decide_eq_true (by omega)
    · rw [dite_eq_right hz]; exact decide_eq_true (by omega)
  · intro hr
    rcases hr with ⟨⟨⟨⟨⟨⟨⟨hrs1, hrs32⟩, hrpow⟩, ⟨hcs1, hcs63, ⟨hct0, hct3⟩, hct_chk⟩, hband⟩,
                       ⟨⟨⟨hp1ge, hple⟩, hprle⟩, hp2le⟩⟩, hhm1⟩, hhi'⟩, hhip⟩
    have h1w : (1 : W).toInt = 1 := rfl
    have h7w : (7 : W).toInt = 7 := rfl
    have h56w : (56 : W).toInt = 56 := rfl
    have hsub1 := w_sub_toInt_small (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 4503599627370495)
                    (by omega : 0 ≤ (1 : W).toInt) (by omega : (1 : W).toInt ≤ req_scheme.toInt)
    have ha_pow := w_and_toInt_small (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
                     (by omega : 0 ≤ (req_scheme - (1 : W)).toInt) (by omega : (req_scheme - (1 : W)).toInt ≤ 63)
    have ha_7 := w_and_toInt_small (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ (7 : W).toInt) (by omega : (7 : W).toInt ≤ 63)
    have ha_56 := w_and_toInt_small (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                    (by omega : 0 ≤ (56 : W).toInt) (by omega : (56 : W).toInt ≤ 63)
    have ha_s := w_and_toInt_small (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
    rw [hsub1, h1w] at ha_pow
    have hr_pow := aFxAndInt_nonneg_le (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
                     (by omega : 0 ≤ req_scheme.toInt - 1) (by omega : req_scheme.toInt - 1 ≤ 63)
    have hr_7 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ (7 : Int)) (by omega : (7 : Int) ≤ 63)
    have hr_56 := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                    (by omega : 0 ≤ (56 : Int)) (by omega : (56 : Int) ≤ 63)
    have hr_s := aFxAndInt_nonneg_le (by omega : 0 ≤ cap_schemes.toInt) (by omega : cap_schemes.toInt ≤ 63)
                   (by omega : 0 ≤ req_scheme.toInt) (by omega : req_scheme.toInt ≤ 63)
    have hsw : aFxWrap (req_scheme.toInt - 1) = req_scheme.toInt - 1 := hwrap _ (by omega) (by omega)
    simp only [aFxSubInt, aFxWrap_of_inFix61 hrs, hwrap 1 (by omega) (by omega), hsw,
               hwrap _ hr_pow.1 (by omega), hwrap _ hr_7.1 (by omega),
               hwrap _ hr_56.1 (by omega), hwrap _ hr_s.1 (by omega)] at hrpow hct_chk hband
    rw [ha_pow, ha_7, ha_56, ha_s, h7w, h56w]
    by_cases hz : cap_tls.toInt = 0
    · rw [dite_eq_left hz, decide_eq_true_eq] at hct_chk
      refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
              by omega, by omega, by omega, by omega, by omega, by omega, by omega,
              by omega, by omega, by omega, by omega⟩
    · rw [dite_eq_right hz, decide_eq_true_eq] at hct_chk
      refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega,
              by omega, by omega, by omega, by omega, by omega, by omega, by omega,
              by omega, by omega, by omega, by omega⟩

/-- Helper: exact equivalence of the post-zone_ok tail of F4 (zone 1, 2, or 3). -/
private theorem dial_tail_zones (w15 w16 w17 w18 w22 w25 w29 w31 w35 : W)
    (h15 : inFix61 w15) (h16 : inFix61 w16) (h17 : inFix61 w17) (h18 : inFix61 w18)
    (h25 : inFix61 w25) (h29 : inFix61 w29) (h31 : inFix61 w31)
    (h35 : inFix61 w35)
    (hzs : w31.toInt = 1 ∨ w31.toInt = 2 ∨ w31.toInt = 3)
    (hsinks_rng : 1 ≤ w22.toInt ∧ w22.toInt ≤ 63) :
    (if (BitVec.sle (8 : W) w29 && (w31 != (1 : W) && w31 != (2 : W)) ||
         w15 != (0 : W) && (w31 != (3 : W) || BitVec.slt w25 (1 : W))) = true then
       some (0 : W)
     else
       Option.bind
         (if ((w22 &&& (if (w31 == (1 : W)) = true then (8 : W) else (16 : W))) !=
              (if (w31 == (1 : W)) = true then (8 : W) else (16 : W))) = true then
            some true
          else
            Option.bind (os_net_prov_ok w16 w17 w18 (if (w31 == (1 : W)) = true then (8 : W) else (16 : W)))
              (fun cl : W => some (cl != (1 : W) || (BitVec.slt w35 (1 : W) || BitVec.slt (4503599627370495 : W) w35))))
         (fun sc : Bool => if sc = true then some (0 : W) else some (1 : W))) =
    some (if (if _ : (decide (aFxWrap w29.toInt < aFxWrap 8) || decide (aFxWrap w31.toInt = aFxWrap 1) ||
                      decide (aFxWrap w31.toInt = aFxWrap 2)) = true then
                if _ : (decide (aFxWrap w15.toInt = aFxWrap 0) ||
                        decide (aFxWrap w31.toInt = aFxWrap 3) && decide (aFxWrap w25.toInt ≥ aFxWrap 1)) = true then
                  if _ : aFxWrap (aFxAndInt w22.toInt (os_net_access_os_net_zone_sink_typed w31.toInt)) =
                         aFxWrap (os_net_access_os_net_zone_sink_typed w31.toInt) then
                    if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt
                             (os_net_access_os_net_zone_sink_typed w31.toInt) = true then
                      if _ : aFxWrap w35.toInt ≥ aFxWrap 1 then
                        os_net_access_os_net_valid_ts_p_typed w35.toInt
                      else false
                    else false
                  else false
                else false
              else false) = true then (1 : W) else (0 : W)) := by
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 4503599627370495 → aFxWrap n = n :=
    fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
  have hzsink_in : inFix61 (if (w31 == (1 : W)) = true then (8 : W) else (16 : W)) := by
    split <;> (dsimp only [inFix61, aFxHalf]; decide)
  have hpr := F2_os_net_prov_ok_equiv w16 w17 w18
    (if (w31 == (1 : W)) = true then (8 : W) else (16 : W)) h16 h17 h18 hzsink_in
  rw [hpr, Option.bind_some]
  unfold os_net_access_os_net_zone_sink_typed os_net_access_os_net_valid_ts_p_typed
  simp only [aFxWrap_of_inFix61 h15, aFxWrap_of_inFix61 h25, aFxWrap_of_inFix61 h29,
             aFxWrap_of_inFix61 h31, aFxWrap_of_inFix61 h35,
             hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 2 (by omega) (by omega), hwrap 3 (by omega) (by omega),
             hwrap 8 (by omega) (by omega), hwrap 4503599627370495 (by omega) (by omega),
             slt_decide, sle_decide, w_eq_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (2 : W).toInt = 2 from rfl, show (3 : W).toInt = 3 from rfl,
             show (8 : W).toInt = 8 from rfl,
             show (4503599627370495 : W).toInt = 4503599627370495 from rfl]
  have hband8 := w_and_toInt_small (by omega : 0 ≤ w22.toInt) hsinks_rng.2
                   (by decide : 0 ≤ (8 : W).toInt) (by decide : (8 : W).toInt ≤ 63)
  have hband16 := w_and_toInt_small (by omega : 0 ≤ w22.toInt) hsinks_rng.2
                    (by decide : 0 ≤ (16 : W).toInt) (by decide : (16 : W).toInt ≤ 63)
  have hbr8 := aFxAndInt_nonneg_le (by omega : 0 ≤ w22.toInt) hsinks_rng.2
                 (by omega : 0 ≤ (8 : Int)) (by omega : (8 : Int) ≤ 63)
  have hbr16 := aFxAndInt_nonneg_le (by omega : 0 ≤ w22.toInt) hsinks_rng.2
                  (by omega : 0 ≤ (16 : Int)) (by omega : (16 : Int) ≤ 63)
  have hwrap8 : aFxWrap (aFxAndInt w22.toInt 8) = aFxAndInt w22.toInt 8 := hwrap _ hbr8.1 (by omega)
  have hwrap16 : aFxWrap (aFxAndInt w22.toInt 16) = aFxAndInt w22.toInt 16 := hwrap _ hbr16.1 (by omega)
  have h16w : (16 : W).toInt = 16 := rfl
  have h8fw : aFxWrap 8 = 8 := hwrap 8 (by omega) (by omega)
  have h16fw : aFxWrap 16 = 16 := hwrap 16 (by omega) (by omega)
  have h8w : (8 : W).toInt = 8 := rfl
  rw [h8w] at hband8; rw [h16w] at hband16
  rcases hzs with hz1 | hz2 | hz3
  · simp only [hz1, Int.reduceEq, Int.reduceNe, decide_true, decide_false, ↓reduceIte, ↓reduceDIte,
               h8w, hband8, hwrap8, h8fw, Bool.false_and, Bool.and_false, Bool.or_true,
               Bool.true_or, Bool.false_or, Bool.or_false, Bool.and_true]
    have hc1 : decide (w15.toInt ≠ 0) = !decide (w15.toInt = 0) := by
      by_cases h : w15.toInt = 0 <;> simp [h]
    have hcs : decide (aFxAndInt w22.toInt 8 ≠ 8) = !decide (aFxAndInt w22.toInt 8 = 8) := by
      by_cases h : aFxAndInt w22.toInt 8 = 8 <;> simp
    have hrhs : (if _ : aFxAndInt w22.toInt 8 = 8 then
                   if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 8 = true then
                     if _ : w35.toInt ≥ 1 then decide (w35.toInt ≥ 0) && decide (w35.toInt ≤ 4503599627370495)
                     else false else false else false) =
                (if _ : decide (aFxAndInt w22.toInt 8 = 8) = true then
                   if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 8 = true then
                     if _ : w35.toInt ≥ 1 then decide (w35.toInt ≥ 0) && decide (w35.toInt ≤ 4503599627370495)
                     else false else false else false) := by
      by_cases h : aFxAndInt w22.toInt 8 = 8 <;> simp
    rw [hc1, hcs, hrhs]
    have hd := dial_tail_eq (!decide (w15.toInt = 0)) (decide (aFxAndInt w22.toInt 8 = 8))
                 (os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 8) w35.toInt
    rw [Bool.not_not] at hd; exact hd
  · simp only [hz2, Int.reduceEq, Int.reduceNe, decide_true, decide_false, Bool.false_eq_true,
               ↓reduceIte, ↓reduceDIte, h16w, hband16, hwrap16, h16fw,
               Bool.false_and, Bool.and_false, Bool.or_true, Bool.true_or,
               Bool.false_or, Bool.or_false, Bool.and_true]
    have hc1 : decide (w15.toInt ≠ 0) = !decide (w15.toInt = 0) := by
      by_cases h : w15.toInt = 0 <;> simp [h]
    have hcs : decide (aFxAndInt w22.toInt 16 ≠ 16) = !decide (aFxAndInt w22.toInt 16 = 16) := by
      by_cases h : aFxAndInt w22.toInt 16 = 16 <;> simp
    have hrhs : (if _ : aFxAndInt w22.toInt 16 = 16 then
                   if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 16 = true then
                     if _ : w35.toInt ≥ 1 then decide (w35.toInt ≥ 0) && decide (w35.toInt ≤ 4503599627370495)
                     else false else false else false) =
                (if _ : decide (aFxAndInt w22.toInt 16 = 16) = true then
                   if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 16 = true then
                     if _ : w35.toInt ≥ 1 then decide (w35.toInt ≥ 0) && decide (w35.toInt ≤ 4503599627370495)
                     else false else false else false) := by
      by_cases h : aFxAndInt w22.toInt 16 = 16 <;> simp
    rw [hc1, hcs, hrhs]
    have hd := dial_tail_eq (!decide (w15.toInt = 0)) (decide (aFxAndInt w22.toInt 16 = 16))
                 (os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 16) w35.toInt
    rw [Bool.not_not] at hd; exact hd
  · simp only [hz3, Int.reduceEq, Int.reduceNe, decide_true, decide_false, Bool.false_eq_true,
               ↓reduceIte, ↓reduceDIte, h16w, hband16, hwrap16, h16fw,
               Bool.false_or, Bool.or_false, Bool.true_and, Bool.and_true]
    have hc1 : (decide (8 ≤ w29.toInt) || decide (w15.toInt ≠ 0) && decide (w25.toInt < 1)) =
               !(decide (w29.toInt < 8) && (decide (w15.toInt = 0) || decide (w25.toInt ≥ 1))) := by
      apply Bool.eq_iff_iff.mpr
      simp only [Bool.not_eq_true', Bool.and_eq_false_iff, Bool.or_eq_false_iff,
                 Bool.or_eq_true, Bool.and_eq_true, decide_eq_false_iff_not, decide_eq_true_eq]
      omega
    have hcs : decide (aFxAndInt w22.toInt 16 ≠ 16) = !decide (aFxAndInt w22.toInt 16 = 16) := by
      by_cases h : aFxAndInt w22.toInt 16 = 16 <;> simp
    have hrhs : (if _ : decide (w29.toInt < 8) = true then
                   if _ : (decide (w15.toInt = 0) || decide (w25.toInt ≥ 1)) = true then
                     if _ : aFxAndInt w22.toInt 16 = 16 then
                       if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 16 = true then
                         if _ : w35.toInt ≥ 1 then decide (w35.toInt ≥ 0) && decide (w35.toInt ≤ 4503599627370495)
                         else false else false else false else false else false) =
                (if _ : (decide (w29.toInt < 8) && (decide (w15.toInt = 0) || decide (w25.toInt ≥ 1))) = true then
                   if _ : decide (aFxAndInt w22.toInt 16 = 16) = true then
                     if _ : os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 16 = true then
                       if _ : w35.toInt ≥ 1 then decide (w35.toInt ≥ 0) && decide (w35.toInt ≤ 4503599627370495)
                       else false else false else false else false) := by
      cases decide (w29.toInt < 8) <;> cases (decide (w15.toInt = 0) || decide (w25.toInt ≥ 1)) <;>
      (by_cases h : aFxAndInt w22.toInt 16 = 16 <;> simp)
    rw [hc1, hcs, hrhs]
    have hd := dial_tail_eq
                 (!(decide (w29.toInt < 8) && (decide (w15.toInt = 0) || decide (w25.toInt ≥ 1))))
                 (decide (aFxAndInt w22.toInt 16 = 16))
                 (os_net_access_os_net_prov_ok_typed w16.toInt w17.toInt w18.toInt 16) w35.toInt
    rw [Bool.not_not] at hd; exact hd

/-- **F4 (`os_net_dial_allowed_core` equivalence on `inFix61`)**:
for any `(slice u8)` of length `>= 288` whose 36 little-endian `i64` slots `0..35` all lie
in `inFix61`, `os_net_dial_allowed_core args` returns `some (boolToW b)` where `b` is the exact
output of `OsNetAccessExtracted.os_net_access_os_net_dial_allowed_core_typed`. -/
theorem F4_os_net_dial_allowed_core_equiv (args : Slice)
    (hlen : 288 ≤ args.len.toInt)
    (hfix : ∀ i : Nat, i < 36 → inFix61 (argWord args i)) :
    os_net_dial_allowed_core args =
      some (boolToW
        (os_net_access_os_net_dial_allowed_core_typed
          (argWord args 0).toInt (argWord args 1).toInt (argWord args 2).toInt
          (argWord args 3).toInt (argWord args 4).toInt (argWord args 5).toInt
          (argWord args 6).toInt (argWord args 7).toInt (argWord args 8).toInt
          (argWord args 9).toInt (argWord args 10).toInt (argWord args 11).toInt
          (argWord args 12).toInt (argWord args 13).toInt (argWord args 14).toInt
          (argWord args 15).toInt (argWord args 16).toInt (argWord args 17).toInt
          (argWord args 18).toInt (argWord args 19).toInt (argWord args 20).toInt
          (argWord args 21).toInt (argWord args 22).toInt (argWord args 23).toInt
          (argWord args 24).toInt (argWord args 25).toInt (argWord args 26).toInt
          (argWord args 27).toInt (argWord args 28).toInt (argWord args 29).toInt
          (argWord args 30).toInt (argWord args 31).toInt (argWord args 32).toInt
          (argWord args 33).toInt (argWord args 34).toInt (argWord args 35).toInt)) := by
  have hge : BitVec.slt args.len (288 : W) = false := by
    rw [slt_decide]; exact decide_eq_false (by have : (288 : W).toInt = 288 := rfl; omega)
  unfold os_net_dial_allowed_core
  rw [hge]; simp only [Bool.false_eq_true, ↓reduceIte]
  rw [load_u64_slot args 0 (by omega), load_u64_slot args 1 (by omega),
      load_u64_slot args 2 (by omega), load_u64_slot args 3 (by omega),
      load_u64_slot args 4 (by omega), load_u64_slot args 5 (by omega),
      load_u64_slot args 6 (by omega), load_u64_slot args 7 (by omega),
      load_u64_slot args 8 (by omega), load_u64_slot args 9 (by omega),
      load_u64_slot args 10 (by omega), load_u64_slot args 11 (by omega),
      load_u64_slot args 12 (by omega), load_u64_slot args 13 (by omega),
      load_u64_slot args 14 (by omega), load_u64_slot args 15 (by omega),
      load_u64_slot args 16 (by omega), load_u64_slot args 17 (by omega),
      load_u64_slot args 18 (by omega), load_u64_slot args 19 (by omega),
      load_u64_slot args 20 (by omega), load_u64_slot args 21 (by omega),
      load_u64_slot args 22 (by omega), load_u64_slot args 23 (by omega),
      load_u64_slot args 24 (by omega), load_u64_slot args 25 (by omega),
      load_u64_slot args 26 (by omega), load_u64_slot args 27 (by omega),
      load_u64_slot args 28 (by omega), load_u64_slot args 29 (by omega),
      load_u64_slot args 30 (by omega), load_u64_slot args 31 (by omega),
      load_u64_slot args 32 (by omega), load_u64_slot args 33 (by omega),
      load_u64_slot args 34 (by omega), load_u64_slot args 35 (by omega)]
  simp only [Option.bind_some]
  have hb1 := bool_not_eq (cap_live_guard_equiv
    (argWord args 0) (argWord args 1) (argWord args 2) (argWord args 3) (argWord args 4)
    (argWord args 5) (argWord args 6) (argWord args 7) (argWord args 8) (argWord args 9)
    (argWord args 10) (argWord args 11) (argWord args 12) (argWord args 13) (argWord args 14)
    (hfix 0 (by omega)) (hfix 1 (by omega)) (hfix 2 (by omega)) (hfix 3 (by omega))
    (hfix 4 (by omega)) (hfix 5 (by omega)) (hfix 6 (by omega)) (hfix 7 (by omega))
    (hfix 8 (by omega)) (hfix 9 (by omega)) (hfix 10 (by omega)) (hfix 11 (by omega))
    (hfix 12 (by omega)) (hfix 13 (by omega)) (hfix 14 (by omega)))
  have hb2 := bool_not_eq (dial_block2_equiv
    (argWord args 15) (argWord args 19) (argWord args 20)
    (argWord args 21) (argWord args 22) (argWord args 28)
    (hfix 15 (by omega)) (hfix 19 (by omega)) (hfix 20 (by omega))
    (hfix 21 (by omega)) (hfix 22 (by omega)) (hfix 28 (by omega)))
  have hb3 := bool_not_eq (dial_block3_equiv
    (argWord args 24) (argWord args 25) (argWord args 26) (argWord args 27)
    (argWord args 29) (argWord args 30) (argWord args 32) (argWord args 33)
    (hfix 24 (by omega)) (hfix 25 (by omega)) (hfix 26 (by omega)) (hfix 27 (by omega))
    (hfix 29 (by omega)) (hfix 30 (by omega)) (hfix 32 (by omega)) (hfix 33 (by omega)))
  have hzk := F3_os_net_zone_ok_equiv
    (argWord args 31) (argWord args 23) (argWord args 15) (argWord args 34)
    (hfix 31 (by omega)) (hfix 23 (by omega)) (hfix 15 (by omega)) (hfix 34 (by omega))
  rw [hb1, hb2, hb3, hzk, Option.bind_some]
  unfold os_net_access_os_net_dial_allowed_core_typed
  -- Case split on the four boolean guard blocks; only the all-true branch reaches zsink/prov/conn_room.
  cases hc1 : os_net_access_os_net_cap_live_p_typed
      (argWord args 0).toInt (argWord args 1).toInt (argWord args 2).toInt
      (argWord args 3).toInt (argWord args 4).toInt (argWord args 5).toInt
      (argWord args 6).toInt (argWord args 7).toInt (argWord args 8).toInt
      (argWord args 9).toInt (argWord args 10).toInt (argWord args 11).toInt
      (argWord args 12).toInt (argWord args 13).toInt (argWord args 14).toInt
  · rfl
  · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, ↓reduceDIte]
    cases hc2 : (os_net_access_os_net_flag_p_typed (argWord args 15).toInt &&
      decide (aFxWrap (argWord args 19).toInt = aFxWrap 0) &&
      os_net_access_os_net_ops_shape_p_typed 0 (argWord args 20).toInt &&
      (decide (aFxWrap (argWord args 28).toInt = aFxWrap 1) ||
       decide (aFxWrap (argWord args 28).toInt = aFxWrap 2)) &&
      decide (aFxWrap (aFxAndInt (argWord args 20).toInt (argWord args 28).toInt) =
              aFxWrap (argWord args 28).toInt) &&
      os_net_access_os_net_mask_p_typed (argWord args 21).toInt 7 &&
      decide (aFxWrap (aFxAndInt (argWord args 21).toInt 2) = aFxWrap 0) &&
      (decide (aFxWrap (argWord args 15).toInt = aFxWrap 0) ||
       decide (aFxWrap (aFxAndInt (argWord args 21).toInt 4) = aFxWrap 4) &&
       decide (aFxWrap (argWord args 28).toInt = aFxWrap 1)) &&
      os_net_access_os_net_sinks_shape_p_typed (argWord args 22).toInt)
    · simp only [Bool.not_false, ↓reduceIte]
      apply some_zero_of_not_true
      intro h
      simp only [dite_true_iff] at h
      rcases h with ⟨h15, h19, h20, h28, h20a, h21, h21a, h15u, h22, _⟩
      simp only [h15, h20, h28, h21, h15u, h22, decide_eq_true h19, decide_eq_true h20a,
                 decide_eq_true h21a, Bool.true_and] at hc2
      exact Bool.false_ne_true hc2.symm
    · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, Bool.and_eq_true] at hc2 ⊢
      rcases hc2 with ⟨⟨⟨⟨⟨⟨⟨⟨h15, h19⟩, h20⟩, h28⟩, h20a⟩, h21⟩, h21a⟩, h15u⟩, h22⟩
      simp only [decide_eq_true_eq] at h19 h20a h21a
      rw [dite_eq_left h15, dite_eq_left h19, dite_eq_left h20, dite_eq_left h28,
          dite_eq_left h20a, dite_eq_left h21, dite_eq_left h21a, dite_eq_left h15u,
          dite_eq_left h22]
      cases hc3 : (os_net_access_os_net_scheme_tls_ok_typed
        (argWord args 29).toInt (argWord args 24).toInt (argWord args 25).toInt &&
        os_net_access_os_net_port_ok_typed
          (argWord args 26).toInt (argWord args 27).toInt (argWord args 30).toInt &&
        decide (aFxWrap (argWord args 32).toInt = aFxWrap 1) &&
        os_net_access_os_net_flag_p_typed (argWord args 33).toInt &&
        (decide (aFxWrap (argWord args 33).toInt = aFxWrap 0) ||
         decide (aFxWrap (argWord args 25).toInt = aFxWrap 0) ||
         decide (aFxWrap (argWord args 25).toInt = aFxWrap 3)))
      · simp only [Bool.not_false, ↓reduceIte]
        apply some_zero_of_not_true
        intro h
        simp only [dite_true_iff] at h
        rcases h with ⟨hst, hpt, h32, h33, h33t, _⟩
        simp only [hst, hpt, h33, h33t, decide_eq_true h32, Bool.true_and] at hc3
        exact Bool.false_ne_true hc3.symm
      · simp only [Bool.not_true, Bool.false_eq_true, ↓reduceIte, Bool.and_eq_true] at hc3 ⊢
        rcases hc3 with ⟨⟨⟨⟨hst, hpt⟩, h32⟩, h33⟩, h33t⟩
        simp only [decide_eq_true_eq] at h32
        rw [dite_eq_left hst, dite_eq_left hpt, dite_eq_left h32, dite_eq_left h33,
            dite_eq_left h33t]
        cases hzc : os_net_access_os_net_zone_ok_typed
          (argWord args 31).toInt (argWord args 23).toInt
          (argWord args 15).toInt (argWord args 34).toInt
        · rfl
        · simp only [boolToW, ↓reduceIte, ↓reduceDIte, bne_self_eq_false, Bool.false_eq_true]
          have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 4503599627370495 → aFxWrap n = n :=
            fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
          have hzs : (argWord args 31).toInt = 1 ∨ (argWord args 31).toInt = 2 ∨ (argWord args 31).toInt = 3 := by
            unfold os_net_access_os_net_zone_ok_typed at hzc
            rw [aFxWrap_of_inFix61 (hfix 31 (by omega)), hwrap 1 (by omega) (by omega),
                hwrap 3 (by omega) (by omega)] at hzc
            split at hzc
            · split at hzc
              · omega
              · exact absurd hzc (by decide)
            · exact absurd hzc (by decide)
          have hsinks_rng : 1 ≤ (argWord args 22).toInt ∧ (argWord args 22).toInt ≤ 63 := by
            unfold os_net_access_os_net_sinks_shape_p_typed at h22
            rw [aFxWrap_of_inFix61 (hfix 22 (by omega)), hwrap 1 (by omega) (by omega),
                hwrap 63 (by omega) (by omega)] at h22
            simp only [Bool.and_eq_true, decide_eq_true_eq] at h22
            omega
          exact dial_tail_zones
            (argWord args 15) (argWord args 16) (argWord args 17) (argWord args 18)
            (argWord args 22) (argWord args 25) (argWord args 29) (argWord args 31)
            (argWord args 35)
            (hfix 15 (by omega)) (hfix 16 (by omega)) (hfix 17 (by omega)) (hfix 18 (by omega))
            (hfix 25 (by omega)) (hfix 29 (by omega)) (hfix 31 (by omega))
            (hfix 35 (by omega)) hzs hsinks_rng

/-- Helper: exact equivalence of the 20-word stream-liveness guard (shared by F5 and F6). -/
private theorem stream_live_guard_equiv
    (anc_alive s_oneshot slot_active s_slot_ep live_slot_ep s_boot live_boot
     s_owner caller_dom s_gen caller_gen s_net_ep live_net_ep s_ifc_ep live_ifc_ep
     ifc_up conn_open now_ms s_lease quarantined : W)
    (h0 : inFix61 anc_alive) (h1 : inFix61 s_oneshot) (h2 : inFix61 slot_active)
    (h3 : inFix61 s_slot_ep) (h4 : inFix61 live_slot_ep) (h5 : inFix61 s_boot)
    (h6 : inFix61 live_boot) (h7 : inFix61 s_owner) (h8 : inFix61 caller_dom)
    (h9 : inFix61 s_gen) (h10 : inFix61 caller_gen) (h11 : inFix61 s_net_ep)
    (h12 : inFix61 live_net_ep) (h13 : inFix61 s_ifc_ep) (h14 : inFix61 live_ifc_ep)
    (h15 : inFix61 ifc_up) (h16 : inFix61 conn_open) (h17 : inFix61 now_ms)
    (h18 : inFix61 s_lease) (h19 : inFix61 quarantined) :
    (!(anc_alive != (1 : W) || (BitVec.slt s_oneshot (0 : W) || (BitVec.slt (1 : W) s_oneshot ||
       (BitVec.slt slot_active (0 : W) || (BitVec.slt (1 : W) slot_active ||
       ((s_oneshot != (1 : W) && slot_active != (1 : W)) ||
       (BitVec.slt s_slot_ep (1 : W) || (BitVec.slt (4503599627370495 : W) s_slot_ep ||
       (s_slot_ep != live_slot_ep || (BitVec.slt s_boot (1 : W) ||
       (BitVec.slt (4503599627370495 : W) s_boot || (s_boot != live_boot ||
       (BitVec.slt s_owner (1 : W) || (BitVec.slt (4503599627370495 : W) s_owner ||
       (s_owner != caller_dom || (BitVec.slt s_gen (1 : W) ||
       (BitVec.slt (4503599627370495 : W) s_gen || (s_gen != caller_gen ||
       (BitVec.slt s_net_ep (1 : W) || (BitVec.slt (4503599627370495 : W) s_net_ep ||
       (s_net_ep != live_net_ep || (BitVec.slt s_ifc_ep (1 : W) ||
       (BitVec.slt (4503599627370495 : W) s_ifc_ep || (s_ifc_ep != live_ifc_ep ||
       (ifc_up != (1 : W) || (conn_open != (1 : W) || (quarantined != (0 : W) ||
       (BitVec.slt now_ms (0 : W) || (BitVec.slt (4503599627370495 : W) now_ms ||
       (BitVec.slt s_lease (0 : W) || (BitVec.slt (4503599627370495 : W) s_lease ||
       (s_lease != (0 : W) && (BitVec.slt now_ms (1 : W) || BitVec.slt s_lease now_ms)))))))))))))))))))))))))))))))))) =
      os_net_access_os_net_stream_live_p_typed
        anc_alive.toInt s_oneshot.toInt slot_active.toInt s_slot_ep.toInt live_slot_ep.toInt
        s_boot.toInt live_boot.toInt s_owner.toInt caller_dom.toInt s_gen.toInt caller_gen.toInt
        s_net_ep.toInt live_net_ep.toInt s_ifc_ep.toInt live_ifc_ep.toInt
        ifc_up.toInt conn_open.toInt now_ms.toInt s_lease.toInt quarantined.toInt := by
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 4503599627370495 → aFxWrap n = n :=
    fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
  unfold os_net_access_os_net_stream_live_p_typed os_net_access_os_net_flag_p_typed
  unfold os_net_access_os_net_valid_id_p_typed os_net_access_os_net_lease_ok_typed
  unfold os_net_access_os_net_valid_ts_p_typed
  simp only [aFxWrap_of_inFix61 h0, aFxWrap_of_inFix61 h1, aFxWrap_of_inFix61 h2,
             aFxWrap_of_inFix61 h3, aFxWrap_of_inFix61 h4, aFxWrap_of_inFix61 h5,
             aFxWrap_of_inFix61 h6, aFxWrap_of_inFix61 h7, aFxWrap_of_inFix61 h8,
             aFxWrap_of_inFix61 h9, aFxWrap_of_inFix61 h10, aFxWrap_of_inFix61 h11,
             aFxWrap_of_inFix61 h12, aFxWrap_of_inFix61 h13, aFxWrap_of_inFix61 h14,
             aFxWrap_of_inFix61 h15, aFxWrap_of_inFix61 h16, aFxWrap_of_inFix61 h17,
             aFxWrap_of_inFix61 h18, aFxWrap_of_inFix61 h19,
             hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 4503599627370495 (by omega) (by omega),
             slt_decide, w_ne_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (4503599627370495 : W).toInt = 4503599627370495 from rfl]
  apply Bool.eq_iff_iff.mpr
  simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_false_iff,
             decide_eq_false_iff_not]
  constructor
  · intro hl
    rcases hl with ⟨ha, hso0, hso1, hsa0, hsa1, hboth, hse1, hse2, hseeq,
                    hb1, hb2, hbeq, ho1, ho2, hoeq, hg1, hg2, hgeq,
                    hn1, hn2, hneq, hi1, hi2, hieq, hiu, hco, hq,
                    hnm0, hnm1, hsl0, hsl1, hlease⟩
    have hlo : (if h : (decide (now_ms.toInt ≥ 0) && decide (now_ms.toInt ≤ 4503599627370495)) = true then
                  if h : (decide (s_lease.toInt ≥ 0) && decide (s_lease.toInt ≤ 4503599627370495)) = true then
                    decide (s_lease.toInt = 0) || decide (now_ms.toInt ≥ 1) && decide (now_ms.toInt ≤ s_lease.toInt)
                  else false
                else false) = true := by
      rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega),
          dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)]
      simp only [Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]; omega
    repeat (first
      | rw [dite_eq_left hlo]
      | rw [dite_eq_left (by omega)]
      | rw [dite_eq_left (by simp only [Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq]; omega)])
    exact decide_eq_true (by omega)
  · intro hr
    simp only [dite_true_iff, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq] at hr
    rcases hr with ⟨ha, hso, hsa, hboth, ⟨hse1, hse2⟩, hseeq, ⟨hb1, hb2⟩, hbeq,
                    ⟨ho1, ho2⟩, hoeq, ⟨hg1, hg2⟩, hgeq, ⟨hn1, hn2⟩, hneq,
                    ⟨hi1, hi2⟩, hieq, hiu, hco, ⟨⟨hnm0, hnm1⟩, ⟨hsl0, hsl1⟩, hlease⟩, hq⟩
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega, by omega, by omega, by omega, by omega,
            by omega, by omega⟩

/-- Helper: exact equivalence of the 3-word chunk-admit guard (shared by F5 and F6). -/
private theorem chunk_admit_guard_equiv (cur len_w limit : W)
    (hc : inFix61 cur) (hl : inFix61 len_w) (hm : inFix61 limit) :
    (!(BitVec.slt cur (0 : W) || (BitVec.slt (4503599627370495 : W) cur ||
       (BitVec.slt limit (0 : W) || (BitVec.slt (4503599627370495 : W) limit ||
       (BitVec.slt limit cur || (BitVec.slt len_w (1 : W) ||
       (BitVec.slt (65536 : W) len_w || BitVec.slt (limit - cur) len_w)))))))) =
      os_net_access_os_net_chunk_admit_typed cur.toInt len_w.toInt limit.toInt := by
  have hwrap : ∀ n : Int, 0 ≤ n → n ≤ 4503599627370495 → aFxWrap n = n :=
    fun n ha hb => aFxWrap_nonneg_small ha (by dsimp only [aFxHalf]; omega)
  unfold os_net_access_os_net_chunk_admit_typed os_net_access_os_net_valid_ts_p_typed
  simp only [aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hl, aFxWrap_of_inFix61 hm,
             hwrap 0 (by omega) (by omega), hwrap 1 (by omega) (by omega),
             hwrap 65536 (by omega) (by omega), hwrap 4503599627370495 (by omega) (by omega),
             slt_decide,
             show (0 : W).toInt = 0 from rfl, show (1 : W).toInt = 1 from rfl,
             show (65536 : W).toInt = 65536 from rfl,
             show (4503599627370495 : W).toInt = 4503599627370495 from rfl]
  apply Bool.eq_iff_iff.mpr
  simp only [Bool.not_eq_true', Bool.or_eq_false_iff, decide_eq_false_iff_not]
  constructor
  · intro h
    rcases h with ⟨hc0, hc1, hm0, hm1, hcm, hl1, hl2, hsub⟩
    have hsw : aFxWrap (limit.toInt - cur.toInt) = limit.toInt - cur.toInt :=
      hwrap _ (by omega) (by omega)
    rw [w_sub_toInt_small (by omega) (by omega) (by omega) (by omega)] at hsub
    simp only [aFxSubInt, aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hm, hsw]
    repeat (first
      | rw [dite_eq_left (by omega)]
      | rw [dite_eq_left (by simp only [Bool.and_eq_true, decide_eq_true_eq]; omega)])
    exact decide_eq_true (by omega)
  · intro hr
    repeat (split at hr <;> try exact absurd hr (by decide))
    simp only [Bool.and_eq_true, decide_eq_true_eq] at *
    have hsub := w_sub_toInt_small (by omega : 0 ≤ limit.toInt) (by omega : limit.toInt ≤ 4503599627370495)
                   (by omega : 0 ≤ cur.toInt) (by omega : cur.toInt ≤ limit.toInt)
    have hsw : aFxWrap (limit.toInt - cur.toInt) = limit.toInt - cur.toInt :=
      hwrap _ (by omega) (by omega)
    simp only [aFxSubInt, aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hm, hsw] at hr
    rw [hsub]
    refine ⟨by omega, by omega, by omega, by omega, by omega, by omega, by omega, by omega⟩

/-- **F5 (`os_net_tx_chunk_ok` equivalence on `inFix61`)**:
for any `(slice u8)` of length `>= 216` whose 27 little-endian `i64` slots `0..26` all lie
in `inFix61`, `os_net_tx_chunk_ok args` returns `some (boolToW b)` where `b` is the exact
output of `OsNetAccessExtracted.os_net_access_os_net_tx_chunk_ok_typed`. -/
theorem F5_os_net_tx_chunk_ok_equiv (args : Slice)
    (hlen : 216 ≤ args.len.toInt)
    (hfix : ∀ i : Nat, i < 27 → inFix61 (argWord args i)) :
    os_net_tx_chunk_ok args =
      some (boolToW
        (os_net_access_os_net_tx_chunk_ok_typed
          (argWord args 0).toInt (argWord args 1).toInt (argWord args 2).toInt
          (argWord args 3).toInt (argWord args 4).toInt (argWord args 5).toInt
          (argWord args 6).toInt (argWord args 7).toInt (argWord args 8).toInt
          (argWord args 9).toInt (argWord args 10).toInt (argWord args 11).toInt
          (argWord args 12).toInt (argWord args 13).toInt (argWord args 14).toInt
          (argWord args 15).toInt (argWord args 16).toInt (argWord args 17).toInt
          (argWord args 18).toInt (argWord args 19).toInt (argWord args 20).toInt
          (argWord args 21).toInt (argWord args 22).toInt (argWord args 23).toInt
          (argWord args 24).toInt (argWord args 25).toInt (argWord args 26).toInt)) := by
  have hge : BitVec.slt args.len (216 : W) = false := by
    rw [slt_decide]; exact decide_eq_false (by have : (216 : W).toInt = 216 := rfl; omega)
  unfold os_net_tx_chunk_ok
  rw [hge]; simp only [Bool.false_eq_true, ↓reduceIte]
  rw [load_u64_slot args 0 (by omega), load_u64_slot args 1 (by omega),
      load_u64_slot args 2 (by omega), load_u64_slot args 3 (by omega),
      load_u64_slot args 4 (by omega), load_u64_slot args 5 (by omega),
      load_u64_slot args 6 (by omega), load_u64_slot args 7 (by omega),
      load_u64_slot args 8 (by omega), load_u64_slot args 9 (by omega),
      load_u64_slot args 10 (by omega), load_u64_slot args 11 (by omega),
      load_u64_slot args 12 (by omega), load_u64_slot args 13 (by omega),
      load_u64_slot args 14 (by omega), load_u64_slot args 15 (by omega),
      load_u64_slot args 16 (by omega), load_u64_slot args 17 (by omega),
      load_u64_slot args 18 (by omega), load_u64_slot args 19 (by omega),
      load_u64_slot args 20 (by omega), load_u64_slot args 21 (by omega),
      load_u64_slot args 22 (by omega), load_u64_slot args 23 (by omega),
      load_u64_slot args 24 (by omega), load_u64_slot args 25 (by omega),
      load_u64_slot args 26 (by omega)]
  dsimp only [Option.bind]
  have hsl := bool_not_eq (stream_live_guard_equiv
    (argWord args 0) (argWord args 1) (argWord args 2) (argWord args 3) (argWord args 4)
    (argWord args 5) (argWord args 6) (argWord args 7) (argWord args 8) (argWord args 9)
    (argWord args 10) (argWord args 11) (argWord args 12) (argWord args 13) (argWord args 14)
    (argWord args 15) (argWord args 16) (argWord args 17) (argWord args 18) (argWord args 19)
    (hfix 0 (by omega)) (hfix 1 (by omega)) (hfix 2 (by omega)) (hfix 3 (by omega))
    (hfix 4 (by omega)) (hfix 5 (by omega)) (hfix 6 (by omega)) (hfix 7 (by omega))
    (hfix 8 (by omega)) (hfix 9 (by omega)) (hfix 10 (by omega)) (hfix 11 (by omega))
    (hfix 12 (by omega)) (hfix 13 (by omega)) (hfix 14 (by omega)) (hfix 15 (by omega))
    (hfix 16 (by omega)) (hfix 17 (by omega)) (hfix 18 (by omega)) (hfix 19 (by omega)))
  have hpr := F2_os_net_prov_ok_equiv
    (argWord args 20) (argWord args 21) (argWord args 22) (argWord args 23)
    (hfix 20 (by omega)) (hfix 21 (by omega)) (hfix 22 (by omega)) (hfix 23 (by omega))
  have hch := bool_not_eq (chunk_admit_guard_equiv
    (argWord args 24) (argWord args 25) (argWord args 26)
    (hfix 24 (by omega)) (hfix 25 (by omega)) (hfix 26 (by omega)))
  unfold os_net_access_os_net_tx_chunk_ok_typed
  rw [hsl, hpr]
  dsimp only [Option.bind]
  rw [hch]
  cases os_net_access_os_net_stream_live_p_typed
          (argWord args 0).toInt (argWord args 1).toInt (argWord args 2).toInt
          (argWord args 3).toInt (argWord args 4).toInt (argWord args 5).toInt
          (argWord args 6).toInt (argWord args 7).toInt (argWord args 8).toInt
          (argWord args 9).toInt (argWord args 10).toInt (argWord args 11).toInt
          (argWord args 12).toInt (argWord args 13).toInt (argWord args 14).toInt
          (argWord args 15).toInt (argWord args 16).toInt (argWord args 17).toInt
          (argWord args 18).toInt (argWord args 19).toInt <;>
  cases os_net_access_os_net_prov_ok_typed
          (argWord args 20).toInt (argWord args 21).toInt
          (argWord args 22).toInt (argWord args 23).toInt <;>
  cases os_net_access_os_net_chunk_admit_typed
          (argWord args 24).toInt (argWord args 25).toInt (argWord args 26).toInt <;>
  rfl

/-- **F6 (`os_net_rx_chunk_ok` equivalence on `inFix61`)**:
for any `(slice u8)` of length `>= 200` whose 25 little-endian `i64` slots `0..24` all lie
in `inFix61`, `os_net_rx_chunk_ok args` returns `some (boolToW b)` where `b` is the exact
output of `OsNetAccessExtracted.os_net_access_os_net_rx_chunk_ok_typed`. -/
theorem F6_os_net_rx_chunk_ok_equiv (args : Slice)
    (hlen : 200 ≤ args.len.toInt)
    (hfix : ∀ i : Nat, i < 25 → inFix61 (argWord args i)) :
    os_net_rx_chunk_ok args =
      some (boolToW
        (os_net_access_os_net_rx_chunk_ok_typed
          (argWord args 0).toInt (argWord args 1).toInt (argWord args 2).toInt
          (argWord args 3).toInt (argWord args 4).toInt (argWord args 5).toInt
          (argWord args 6).toInt (argWord args 7).toInt (argWord args 8).toInt
          (argWord args 9).toInt (argWord args 10).toInt (argWord args 11).toInt
          (argWord args 12).toInt (argWord args 13).toInt (argWord args 14).toInt
          (argWord args 15).toInt (argWord args 16).toInt (argWord args 17).toInt
          (argWord args 18).toInt (argWord args 19).toInt (argWord args 20).toInt
          (argWord args 21).toInt (argWord args 22).toInt (argWord args 23).toInt
          (argWord args 24).toInt)) := by
  have hge : BitVec.slt args.len (200 : W) = false := by
    rw [slt_decide]; exact decide_eq_false (by have : (200 : W).toInt = 200 := rfl; omega)
  unfold os_net_rx_chunk_ok
  rw [hge]; simp only [Bool.false_eq_true, ↓reduceIte]
  rw [load_u64_slot args 0 (by omega), load_u64_slot args 1 (by omega),
      load_u64_slot args 2 (by omega), load_u64_slot args 3 (by omega),
      load_u64_slot args 4 (by omega), load_u64_slot args 5 (by omega),
      load_u64_slot args 6 (by omega), load_u64_slot args 7 (by omega),
      load_u64_slot args 8 (by omega), load_u64_slot args 9 (by omega),
      load_u64_slot args 10 (by omega), load_u64_slot args 11 (by omega),
      load_u64_slot args 12 (by omega), load_u64_slot args 13 (by omega),
      load_u64_slot args 14 (by omega), load_u64_slot args 15 (by omega),
      load_u64_slot args 16 (by omega), load_u64_slot args 17 (by omega),
      load_u64_slot args 18 (by omega), load_u64_slot args 19 (by omega),
      load_u64_slot args 20 (by omega), load_u64_slot args 21 (by omega),
      load_u64_slot args 22 (by omega), load_u64_slot args 23 (by omega),
      load_u64_slot args 24 (by omega)]
  dsimp only [Option.bind]
  have hsl := bool_not_eq (stream_live_guard_equiv
    (argWord args 0) (argWord args 1) (argWord args 2) (argWord args 3) (argWord args 4)
    (argWord args 5) (argWord args 6) (argWord args 7) (argWord args 8) (argWord args 9)
    (argWord args 10) (argWord args 11) (argWord args 12) (argWord args 13) (argWord args 14)
    (argWord args 15) (argWord args 16) (argWord args 17) (argWord args 18) (argWord args 19)
    (hfix 0 (by omega)) (hfix 1 (by omega)) (hfix 2 (by omega)) (hfix 3 (by omega))
    (hfix 4 (by omega)) (hfix 5 (by omega)) (hfix 6 (by omega)) (hfix 7 (by omega))
    (hfix 8 (by omega)) (hfix 9 (by omega)) (hfix 10 (by omega)) (hfix 11 (by omega))
    (hfix 12 (by omega)) (hfix 13 (by omega)) (hfix 14 (by omega)) (hfix 15 (by omega))
    (hfix 16 (by omega)) (hfix 17 (by omega)) (hfix 18 (by omega)) (hfix 19 (by omega)))
  have hch := bool_not_eq (chunk_admit_guard_equiv
    (argWord args 22) (argWord args 23) (argWord args 24)
    (hfix 22 (by omega)) (hfix 23 (by omega)) (hfix 24 (by omega)))
  have hcls : (!(BitVec.slt (argWord args 20) (0 : W) || BitVec.slt (3 : W) (argWord args 20))) =
              os_net_access_os_net_mask_p_typed (argWord args 20).toInt 3 := by
    unfold os_net_access_os_net_mask_p_typed
    rw [aFxWrap_of_inFix61 (hfix 20 (by omega)),
        aFxWrap_nonneg_small (by omega : 0 ≤ (0 : Int)) (by dsimp only [aFxHalf]; omega),
        aFxWrap_nonneg_small (by omega : 0 ≤ (3 : Int)) (by dsimp only [aFxHalf]; omega),
        slt_decide, slt_decide]
    apply Bool.eq_iff_iff.mpr
    simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_true,
               decide_eq_false_iff_not, decide_eq_true_eq,
               show (0 : W).toInt = 0 from rfl, show (3 : W).toInt = 3 from rfl]
    omega
  have hsnk : (!(BitVec.slt (argWord args 21) (0 : W) || BitVec.slt (63 : W) (argWord args 21))) =
              os_net_access_os_net_mask_p_typed (argWord args 21).toInt 63 := by
    unfold os_net_access_os_net_mask_p_typed
    rw [aFxWrap_of_inFix61 (hfix 21 (by omega)),
        aFxWrap_nonneg_small (by omega : 0 ≤ (0 : Int)) (by dsimp only [aFxHalf]; omega),
        aFxWrap_nonneg_small (by omega : 0 ≤ (63 : Int)) (by dsimp only [aFxHalf]; omega),
        slt_decide, slt_decide]
    apply Bool.eq_iff_iff.mpr
    simp only [Bool.not_eq_true', Bool.or_eq_false_iff, Bool.and_eq_true,
               decide_eq_false_iff_not, decide_eq_true_eq,
               show (0 : W).toInt = 0 from rfl, show (63 : W).toInt = 63 from rfl]
    omega
  unfold os_net_access_os_net_rx_chunk_ok_typed
  rw [hsl, hch]
  have h2 : (BitVec.slt (argWord args 20) (0 : W) ||
             (BitVec.slt (3 : W) (argWord args 20) ||
             (BitVec.slt (argWord args 21) (0 : W) ||
             (BitVec.slt (63 : W) (argWord args 21) ||
              !os_net_access_os_net_chunk_admit_typed
                (argWord args 22).toInt (argWord args 23).toInt (argWord args 24).toInt)))) =
            !(os_net_access_os_net_mask_p_typed (argWord args 20).toInt 3 &&
              os_net_access_os_net_mask_p_typed (argWord args 21).toInt 63 &&
              os_net_access_os_net_chunk_admit_typed
                (argWord args 22).toInt (argWord args 23).toInt (argWord args 24).toInt) := by
    rw [← hcls, ← hsnk]
    cases BitVec.slt (argWord args 20) (0 : W) <;>
    cases BitVec.slt (3 : W) (argWord args 20) <;>
    cases BitVec.slt (argWord args 21) (0 : W) <;>
    cases BitVec.slt (63 : W) (argWord args 21) <;>
    cases os_net_access_os_net_chunk_admit_typed
            (argWord args 22).toInt (argWord args 23).toInt (argWord args 24).toInt <;> rfl
  rw [h2]
  cases os_net_access_os_net_stream_live_p_typed
          (argWord args 0).toInt (argWord args 1).toInt (argWord args 2).toInt
          (argWord args 3).toInt (argWord args 4).toInt (argWord args 5).toInt
          (argWord args 6).toInt (argWord args 7).toInt (argWord args 8).toInt
          (argWord args 9).toInt (argWord args 10).toInt (argWord args 11).toInt
          (argWord args 12).toInt (argWord args 13).toInt (argWord args 14).toInt
          (argWord args 15).toInt (argWord args 16).toInt (argWord args 17).toInt
          (argWord args 18).toInt (argWord args 19).toInt <;>
  cases os_net_access_os_net_mask_p_typed (argWord args 20).toInt 3 <;>
  cases os_net_access_os_net_mask_p_typed (argWord args 21).toInt 63 <;>
  cases os_net_access_os_net_chunk_admit_typed
          (argWord args 22).toInt (argWord args 23).toInt (argWord args 24).toInt <;>
  rfl

end OsNetFreestandingBridge

#print axioms OsNetFreestandingBridge.F1_os_net_zone_v4_equiv
#print axioms OsNetFreestandingBridge.F2_os_net_prov_ok_equiv
#print axioms OsNetFreestandingBridge.F3_os_net_zone_ok_equiv
#print axioms OsNetFreestandingBridge.F4_os_net_dial_allowed_core_equiv
#print axioms OsNetFreestandingBridge.F4_short_slice_denied
#print axioms OsNetFreestandingBridge.F5_os_net_tx_chunk_ok_equiv
#print axioms OsNetFreestandingBridge.F5_short_slice_denied
#print axioms OsNetFreestandingBridge.F6_os_net_rx_chunk_ok_equiv
#print axioms OsNetFreestandingBridge.F6_short_slice_denied
