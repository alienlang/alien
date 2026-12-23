-- @alien-proof: extracted
/-
  OsNetIpv6Safety: universal Lean 4 safety theorems V6_1..V6_6 for the zero-import
  AlienNet v3 scalar IPv6 & NDP decision kernel
  (lib/os/net_ipv6_access.aln -> bench/verify/os/OsNetIpv6Extracted.lean).
  Specification: docs/ALIEN-OS-NETWORKING-V3-DESIGN.md Section 7.1.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetIpv6Extracted

open AlienPrelude
open OsNetIpv6Extracted

namespace OsNetIpv6Safety

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

private theorem aFxWrap_of_inFix61 {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold inFix61 at h
  unfold aFxWrap aFxModVal aFxHalf
  dsimp only
  by_cases hge : 0 <= n
  . have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hge (by omega)
    rw [hmod]
    split <;> omega
  . have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 =
          n + 2305843009213693952 :=
        Int.emod_eq_of_lt (by omega) (by omega)
      rw [<- h1]
      exact (Int.add_emod_right n 2305843009213693952).symm
    rw [hmod]
    split <;> omega

private theorem aFxSubInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem wl (n : Nat) (h : n < 1152921504606846976) :
    aFxWrap (no_index (OfNat.ofNat n : Int)) = OfNat.ofNat n := by
  show aFxWrap (n : Int) = (n : Int)
  have h1 : Int.emod (n : Int) aFxModVal = n :=
    Int.emod_eq_of_lt (Int.natCast_nonneg n) (Int.ofNat_lt.mpr (Nat.lt_trans h (by decide)))
  unfold aFxWrap
  rw [h1]
  exact ite_eq_right_iff.mpr (fun hc => absurd (Int.ofNat_le.mp hc) (Nat.not_le.mpr h))

private theorem w0 : aFxWrap 0 = 0 := rfl
private theorem w100 : aFxWrap 100 = 100 := rfl
private theorem w65280 : aFxWrap 65280 = 65280 := rfl
private theorem w65435 : aFxWrap 65435 = 65435 := rfl
private theorem w65535 : aFxWrap 65535 = 65535 := rfl

private theorem hextet_iff {x : Int} (hx : inFix61 x) :
    os_net_ipv6_access_os_net_v6_hextet_p_typed x = true <-> (0 <= x /\ x <= 65535) := by
  simp +decide only [os_net_ipv6_access_os_net_v6_hextet_p_typed, aFxWrap_of_inFix61 hx,
             Bool.and_eq_true, decide_eq_true_eq, wl]

private theorem addrs_valid_iff {h0 h1 h2 h3 h4 h5 h6 h7 : Int}
    (f0 : inFix61 h0) (f1 : inFix61 h1) (f2 : inFix61 h2) (f3 : inFix61 h3)
    (f4 : inFix61 h4) (f5 : inFix61 h5) (f6 : inFix61 h6) (f7 : inFix61 h7) :
    os_net_ipv6_access_os_net_v6_addrs_valid_p_typed h0 h1 h2 h3 h4 h5 h6 h7 = true <->
    ((0 <= h0 /\ h0 <= 65535) /\ (0 <= h1 /\ h1 <= 65535) /\
     (0 <= h2 /\ h2 <= 65535) /\ (0 <= h3 /\ h3 <= 65535) /\
     (0 <= h4 /\ h4 <= 65535) /\ (0 <= h5 /\ h5 <= 65535) /\
     (0 <= h6 /\ h6 <= 65535) /\ (0 <= h7 /\ h7 <= 65535)) := by
  unfold os_net_ipv6_access_os_net_v6_addrs_valid_p_typed
  simp only [hextet_iff f0, hextet_iff f1, hextet_iff f2, hextet_iff f3,
             hextet_iff f4, hextet_iff f5, hextet_iff f6, hextet_iff f7]
  by_cases c0 : 0 <= h0 /\ h0 <= 65535
  . simp only [c0, ↓reduceDIte, true_and]
    by_cases c1 : 0 <= h1 /\ h1 <= 65535
    . simp only [c1, ↓reduceDIte, true_and]
      by_cases c2 : 0 <= h2 /\ h2 <= 65535
      . simp only [c2, ↓reduceDIte, true_and]
        by_cases c3 : 0 <= h3 /\ h3 <= 65535
        . simp only [c3, ↓reduceDIte, true_and]
          by_cases c4 : 0 <= h4 /\ h4 <= 65535
          . simp only [c4, ↓reduceDIte, true_and]
            by_cases c5 : 0 <= h5 /\ h5 <= 65535
            . simp only [c5, ↓reduceDIte, true_and]
              by_cases c6 : 0 <= h6 /\ h6 <= 65535
              . simp only [c6, ↓reduceDIte, true_and, hextet_iff f7]
              . simp only [c6, ↓reduceDIte, Bool.false_eq_true, false_and]
            . simp only [c5, ↓reduceDIte, Bool.false_eq_true, false_and]
          . simp only [c4, ↓reduceDIte, Bool.false_eq_true, false_and]
        . simp only [c3, ↓reduceDIte, Bool.false_eq_true, false_and]
      . simp only [c2, ↓reduceDIte, Bool.false_eq_true, false_and]
    . simp only [c1, ↓reduceDIte, Bool.false_eq_true, false_and]
  . simp only [c0, ↓reduceDIte, Bool.false_eq_true, false_and]

-- ---------------------------------------------------------------------------
-- V6_1: Header, Extension-Header & UDP Zero-Checksum Rejection
-- ---------------------------------------------------------------------------

theorem V6_1_hdr_rejects_ext_hdrs_and_zero_udp_csum (ver next_hdr hop_lim udp_csum : Int)
    (hv : inFix61 ver) (hn : inFix61 next_hdr) (hh : inFix61 hop_lim) (hu : inFix61 udp_csum) :
    (os_net_ipv6_access_os_net_v6_hdr_ok_typed ver next_hdr hop_lim udp_csum = true <->
      (ver = 6 /\ (next_hdr = 6 \/ next_hdr = 17 \/ next_hdr = 58) /\
       1 <= hop_lim /\ hop_lim <= 255 /\ 0 <= udp_csum /\ udp_csum <= 65535 /\
       (next_hdr = 17 -> udp_csum >= 1))) /\
    (next_hdr = 17 -> udp_csum = 0 ->
      os_net_ipv6_access_os_net_v6_hdr_ok_typed ver next_hdr hop_lim udp_csum = false) /\
    ((next_hdr = 0 \/ next_hdr = 43 \/ next_hdr = 44 \/ next_hdr = 50 \/ next_hdr = 51 \/ next_hdr = 60) ->
      os_net_ipv6_access_os_net_v6_hdr_ok_typed ver next_hdr hop_lim udp_csum = false) := by
  simp +decide only [os_net_ipv6_access_os_net_v6_hdr_ok_typed, wl, aFxWrap_of_inFix61 hv, aFxWrap_of_inFix61 hn,
    aFxWrap_of_inFix61 hh, aFxWrap_of_inFix61 hu, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

-- ---------------------------------------------------------------------------
-- V6_2a: Native IPv6 Wire Parser Unconditionally Rejects ::ffff:0:0/96 & 64:ff9b::/96
-- ---------------------------------------------------------------------------

theorem V6_2a_wire_rejects_mapped_and_nat64 (h0 h1 h2 h3 h4 h5 h6 h7 : Int)
    (f0 : inFix61 h0) (f1 : inFix61 h1) (f2 : inFix61 h2) (f3 : inFix61 h3)
    (f4 : inFix61 h4) (f5 : inFix61 h5) (f6 : inFix61 h6) (f7 : inFix61 h7) :
    (os_net_ipv6_access_os_net_v6_wire_admit_ok_typed h0 h1 h2 h3 h4 h5 h6 h7 =
     os_net_ipv6_access_os_net_v6_wire_addr_ok_typed h0 h1 h2 h3 h4 h5 h6 h7) /\
    (h0 = 0 /\ h1 = 0 /\ h2 = 0 /\ h3 = 0 /\ h4 = 0 /\ h5 = 65535 ->
      os_net_ipv6_access_os_net_v6_wire_addr_ok_typed h0 h1 h2 h3 h4 h5 h6 h7 = false) /\
    (h0 = 100 /\ h1 = 65435 /\ h2 = 0 /\ h3 = 0 /\ h4 = 0 /\ h5 = 0 ->
      os_net_ipv6_access_os_net_v6_wire_addr_ok_typed h0 h1 h2 h3 h4 h5 h6 h7 = false) /\
    ((h0 = 0 /\ h1 = 0 /\ h2 = 0 /\ h3 = 0 /\ h4 = 0 /\ h5 = 0 /\ h6 = 0 /\ (h7 = 0 \/ h7 = 1)) \/
     (65280 <= h0 /\ h0 <= 65535) ->
      os_net_ipv6_access_os_net_v6_wire_src_ok_typed h0 h1 h2 h3 h4 h5 h6 h7 = false) := by
  refine ⟨rfl, ?_, ?_, ?_⟩
  . rintro ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩
    unfold os_net_ipv6_access_os_net_v6_wire_addr_ok_typed
    by_cases hv : os_net_ipv6_access_os_net_v6_addrs_valid_p_typed 0 0 0 0 0 65535 h6 h7 = true
    . have hmap : os_net_ipv6_access_os_net_v6_mapped_v4_p_typed 0 0 0 0 0 65535 h6 h7 = true := by
        simp only [os_net_ipv6_access_os_net_v6_mapped_v4_p_typed, hv,
                   os_net_ipv6_access_os_net_v6_zero80_p_typed, w0, w65535]
        rfl
      simp only [hv, hmap, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    . simp only [hv, ↓reduceDIte, Bool.false_eq_true]
  . rintro ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩
    unfold os_net_ipv6_access_os_net_v6_wire_addr_ok_typed
    by_cases hv : os_net_ipv6_access_os_net_v6_addrs_valid_p_typed 100 65435 0 0 0 0 h6 h7 = true
    . have hnat : os_net_ipv6_access_os_net_v6_nat64_p_typed 100 65435 0 0 0 0 h6 h7 = true := by
        simp only [os_net_ipv6_access_os_net_v6_nat64_p_typed, hv, w0, w100, w65435]
        rfl
      simp only [hv, hnat, Bool.not_true, ↓reduceDIte]
      split <;> rfl
    . simp only [hv, ↓reduceDIte, Bool.false_eq_true]
  . intro hbad
    unfold os_net_ipv6_access_os_net_v6_wire_src_ok_typed
    by_cases hw : os_net_ipv6_access_os_net_v6_wire_addr_ok_typed h0 h1 h2 h3 h4 h5 h6 h7 = true
    . rcases hbad with ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, h7c⟩ | hmc
      . rcases h7c with rfl | rfl
        . have hu : os_net_ipv6_access_os_net_v6_unspecified_p_typed 0 0 0 0 0 0 0 0 = true := rfl
          simp only [hw, hu, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
        . have hl : os_net_ipv6_access_os_net_v6_loopback_p_typed 0 0 0 0 0 0 0 1 = true := rfl
          have hu : os_net_ipv6_access_os_net_v6_unspecified_p_typed 0 0 0 0 0 0 0 1 = false := rfl
          simp only [hw, hu, hl, Bool.not_false, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
      . have hm : os_net_ipv6_access_os_net_v6_multicast_p_typed h0 = true := by
          simp only [os_net_ipv6_access_os_net_v6_multicast_p_typed, aFxWrap_of_inFix61 f0,
                     w65280, w65535, Bool.and_eq_true, decide_eq_true_eq]
          omega
        simp only [hw, hm, Bool.not_true, ↓reduceDIte]
        split
        . split <;> rfl
        . rfl
    . simp only [hw, ↓reduceDIte, Bool.false_eq_true]

-- ---------------------------------------------------------------------------
-- V6_2b: S0 First-Materialization Normalization (Mapped -> 4, NAT64 -> -1, Native -> 6)
-- ---------------------------------------------------------------------------

theorem V6_2b_norm_family_maps_v4_and_denies_nat64 (h0 h1 h2 h3 h4 h5 h6 h7 : Int)
    (f0 : inFix61 h0) (f1 : inFix61 h1) (f2 : inFix61 h2) (f3 : inFix61 h3)
    (f4 : inFix61 h4) (f5 : inFix61 h5) (f6 : inFix61 h6) (f7 : inFix61 h7) :
    let fam := os_net_ipv6_access_os_net_v6_norm_family_typed h0 h1 h2 h3 h4 h5 h6 h7
    (fam = -1 \/ fam = 4 \/ fam = 6) /\
    (h0 = 100 /\ h1 = 65435 /\ h2 = 0 /\ h3 = 0 /\ h4 = 0 /\ h5 = 0 -> fam = -1) /\
    ((0 <= h6 /\ h6 <= 65535 /\ 0 <= h7 /\ h7 <= 65535 /\
      h0 = 0 /\ h1 = 0 /\ h2 = 0 /\ h3 = 0 /\ h4 = 0 /\ h5 = 65535) -> fam = 4) /\
    (fam = 6 ->
      os_net_ipv6_access_os_net_v6_wire_addr_ok_typed h0 h1 h2 h3 h4 h5 h6 h7 = true) := by
  dsimp only
  unfold os_net_ipv6_access_os_net_v6_norm_family_typed
  refine ⟨?_, ?_, ?_, ?_⟩
  . split
    . left; rfl
    . split
      . left; rfl
      . split
        . right; left; rfl
        . right; right; rfl
  . rintro ⟨rfl, rfl, rfl, rfl, rfl, rfl⟩
    by_cases hv : os_net_ipv6_access_os_net_v6_addrs_valid_p_typed 100 65435 0 0 0 0 h6 h7 = true
    . have hnat : os_net_ipv6_access_os_net_v6_nat64_p_typed 100 65435 0 0 0 0 h6 h7 = true := by
        simp only [os_net_ipv6_access_os_net_v6_nat64_p_typed, hv, w0, w100, w65435]
        rfl
      simp only [hv, hnat, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
    . have hvf : os_net_ipv6_access_os_net_v6_addrs_valid_p_typed 100 65435 0 0 0 0 h6 h7 = false :=
        Bool.eq_false_iff.mpr hv
      simp only [hvf, Bool.not_false, ↓reduceDIte]
  . rintro ⟨h6lo, h6hi, h7lo, h7hi, rfl, rfl, rfl, rfl, rfl, rfl⟩
    have hv : os_net_ipv6_access_os_net_v6_addrs_valid_p_typed 0 0 0 0 0 65535 h6 h7 = true := by
      rw [addrs_valid_iff f0 f1 f2 f3 f4 f5 f6 f7]; omega
    have hnat : os_net_ipv6_access_os_net_v6_nat64_p_typed 0 0 0 0 0 65535 h6 h7 = false := by
      simp only [os_net_ipv6_access_os_net_v6_nat64_p_typed, hv, w0, w100]
      rfl
    have hmap : os_net_ipv6_access_os_net_v6_mapped_v4_p_typed 0 0 0 0 0 65535 h6 h7 = true := by
      simp only [os_net_ipv6_access_os_net_v6_mapped_v4_p_typed, hv,
                 os_net_ipv6_access_os_net_v6_zero80_p_typed, w0, w65535]
      rfl
    simp only [hv, hnat, hmap, Bool.not_true, Bool.false_eq_true, ↓reduceDIte]
  . intro hfam6
    unfold os_net_ipv6_access_os_net_v6_wire_addr_ok_typed
    cases hv : os_net_ipv6_access_os_net_v6_addrs_valid_p_typed h0 h1 h2 h3 h4 h5 h6 h7
    . simp only [hv, Bool.not_false, ↓reduceDIte] at hfam6
      omega
    . cases hnat : os_net_ipv6_access_os_net_v6_nat64_p_typed h0 h1 h2 h3 h4 h5 h6 h7
      . cases hmap : os_net_ipv6_access_os_net_v6_mapped_v4_p_typed h0 h1 h2 h3 h4 h5 h6 h7
        . rfl
        . simp only [hv, hnat, hmap, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hfam6
          omega
      . simp only [hv, hnat, Bool.not_true, Bool.false_eq_true, ↓reduceDIte] at hfam6
        omega

-- ---------------------------------------------------------------------------
-- V6_3: Per-Row Native Interface Step & Fold Effective-Zone Soundness
-- ---------------------------------------------------------------------------

def v6IfcFold (rows : List (Int × Int × Int)) (acc : Int) : Int :=
  match rows with
  | [] => acc
  | (u, pm, gw) :: rest =>
      v6IfcFold rest (os_net_ipv6_access_os_net_v6_ifc_step_typed u pm gw acc)

theorem V6_3a_ifc_step_soundness (ifc_up prefix_match gw_present cur_zone : Int)
    (hu : inFix61 ifc_up) (hp : inFix61 prefix_match)
    (hg : inFix61 gw_present) (hc : inFix61 cur_zone) :
    let nxt := os_net_ipv6_access_os_net_v6_ifc_step_typed ifc_up prefix_match gw_present cur_zone
    (0 <= nxt /\ nxt <= 4) /\
    (cur_zone = 0 -> nxt = 0) /\
    (prefix_match = 2 -> nxt = 0) /\
    ((0 <= ifc_up /\ ifc_up <= 1) /\ (0 <= prefix_match /\ prefix_match <= 1) /\
     (0 <= gw_present /\ gw_present <= 1) ->
      (cur_zone = 1 -> nxt = 1) /\
      (cur_zone = 2 -> nxt = 2) /\
      (cur_zone = 3 /\ ifc_up = 1 /\ prefix_match = 0 /\ gw_present = 1 -> nxt = 3) /\
      (cur_zone = 3 /\ prefix_match = 0 /\ (ifc_up = 0 \/ gw_present = 0) -> nxt = 0) /\
      (cur_zone = 4 /\ ifc_up = 1 /\ prefix_match = 1 -> nxt = 2) /\
      (cur_zone = 4 /\ (ifc_up = 0 \/ prefix_match = 0) -> nxt = 4)) := by
  simp +decide only [os_net_ipv6_access_os_net_v6_ifc_step_typed, os_net_ipv6_access_os_net_v6_flag_p_typed, wl,
    aFxWrap_of_inFix61 hu, aFxWrap_of_inFix61 hp, aFxWrap_of_inFix61 hg, aFxWrap_of_inFix61 hc, aFxAddInt, aFxSubInt,
    dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

private theorem v6IfcFold_zero (rows : List (Int × Int × Int)) :
    v6IfcFold rows 0 = 0 := by
  induction rows with
  | nil => rfl
  | cons r rest ih =>
    rcases r with ⟨u, pm, gw⟩
    unfold v6IfcFold
    have hstep : os_net_ipv6_access_os_net_v6_ifc_step_typed u pm gw 0 = 0 := by
      unfold os_net_ipv6_access_os_net_v6_ifc_step_typed
      by_cases hbad : (if _h : (!(os_net_ipv6_access_os_net_v6_flag_p_typed u)) = true then true
        else if _h : aFxWrap pm < aFxWrap 0 then true
        else if _h : aFxWrap pm > aFxWrap 2 then true
        else if _h : (!(os_net_ipv6_access_os_net_v6_flag_p_typed gw)) = true then true
        else if _h : aFxWrap 0 < aFxWrap 0 then true
        else decide (aFxWrap 0 > aFxWrap 4)) = true
      . simp only [hbad, ↓reduceDIte]
      . simp only [hbad, ↓reduceDIte, Bool.false_eq_true]
    rw [hstep]
    exact ih

private theorem v6IfcFold_ula_no_onlink (rows : List (Int × Int × Int))
    (hvalid : ∀ r ∈ rows,
      inFix61 r.1 /\ inFix61 r.2.1 /\ inFix61 r.2.2 /\
      (r.1 = 0 \/ r.1 = 1) /\ (r.2.1 = 0 \/ r.2.1 = 1) /\ (r.2.2 = 0 \/ r.2.2 = 1) /\
      ¬(r.1 = 1 /\ r.2.1 = 1)) :
    v6IfcFold rows 4 = 4 := by
  induction rows with
  | nil => rfl
  | cons r rest ih =>
    rcases r with ⟨u, pm, gw⟩
    have hr := hvalid (u, pm, gw) (List.Mem.head _)
    have hrest : ∀ x ∈ rest,
      inFix61 x.1 /\ inFix61 x.2.1 /\ inFix61 x.2.2 /\
      (x.1 = 0 \/ x.1 = 1) /\ (x.2.1 = 0 \/ x.2.1 = 1) /\ (x.2.2 = 0 \/ x.2.2 = 1) /\
      ¬(x.1 = 1 /\ x.2.1 = 1) :=
      fun x hx => hvalid x (List.Mem.tail _ hx)
    rcases hr with ⟨fu, fp, fg, hu, hp, hg, hno⟩
    have hstep : os_net_ipv6_access_os_net_v6_ifc_step_typed u pm gw 4 = 4 := by
      have hs := (V6_3a_ifc_step_soundness u pm gw 4 fu fp fg (by unfold inFix61; omega)).2.2.2
      have hdom : (0 <= u /\ u <= 1) /\ (0 <= pm /\ pm <= 1) /\ (0 <= gw /\ gw <= 1) := by
        rcases hu with rfl | rfl <;> rcases hp with rfl | rfl <;> rcases hg with rfl | rfl <;> omega
      have hno2 : u = 0 \/ pm = 0 := by
        rcases hu with rfl | rfl <;> rcases hp with rfl | rfl
        · left; rfl
        · left; rfl
        · right; rfl
        · exact absurd ⟨rfl, rfl⟩ hno
      exact (hs hdom).2.2.2.2.2 ⟨rfl, hno2⟩
    unfold v6IfcFold
    rw [hstep]
    exact ih hrest

private theorem v6IfcFold_finalize_range (acc : Int) :
    0 <= os_net_ipv6_access_os_net_v6_ifc_finalize_typed acc /\
    os_net_ipv6_access_os_net_v6_ifc_finalize_typed acc <= 3 := by
  unfold os_net_ipv6_access_os_net_v6_ifc_finalize_typed
  repeat (first | split | omega)

theorem V6_3b_ifc_fold_effective_zone (raw_zone : Int) (rows : List (Int × Int × Int)) :
    let init := os_net_ipv6_access_os_net_v6_ifc_init_typed raw_zone
    let fin := os_net_ipv6_access_os_net_v6_ifc_finalize_typed (v6IfcFold rows init)
    (0 <= fin /\ fin <= 3) /\
    (raw_zone = 0 -> fin = 0) /\
    (raw_zone = 2 ->
      (∀ r ∈ rows,
        inFix61 r.1 /\ inFix61 r.2.1 /\ inFix61 r.2.2 /\
        (r.1 = 0 \/ r.1 = 1) /\ (r.2.1 = 0 \/ r.2.1 = 1) /\ (r.2.2 = 0 \/ r.2.2 = 1) /\
        ¬(r.1 = 1 /\ r.2.1 = 1)) ->
      fin = 0) := by
  dsimp only
  refine ⟨v6IfcFold_finalize_range _, ?_, ?_⟩
  . intro h0
    subst h0
    have hi : os_net_ipv6_access_os_net_v6_ifc_init_typed 0 = 0 := rfl
    rw [hi, v6IfcFold_zero]
    rfl
  . intro h2 hno
    subst h2
    have hi : os_net_ipv6_access_os_net_v6_ifc_init_typed 2 = 4 := rfl
    rw [hi, v6IfcFold_ula_no_onlink rows hno]
    rfl

-- ---------------------------------------------------------------------------
-- V6_4: RFC 8200 1,280 B PMTU Floor, 1,220 B MSS Floor & PTB Refusal
-- ---------------------------------------------------------------------------

theorem V6_4_pmtu_and_mss_floor_and_ptb_refusal (on_link ifc_mtu ptb_mtu peer_mss : Int)
    (ho : inFix61 on_link) (hi : inFix61 ifc_mtu) (hp : inFix61 ptb_mtu) (hm : inFix61 peer_mss) :
    os_net_ipv6_access_os_net_v6_ptb_admit_p_typed ptb_mtu = false /\
    (1280 <= os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu ptb_mtu /\
     os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu ptb_mtu <= 1500) /\
    (on_link ≠ 1 -> os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu ptb_mtu = 1280 /\
                    os_net_ipv6_access_os_net_v6_pmtu_mss_typed on_link ifc_mtu = 1220) /\
    (1220 <= os_net_ipv6_access_os_net_v6_mss_clamp_typed on_link ifc_mtu peer_mss /\
     os_net_ipv6_access_os_net_v6_mss_clamp_typed on_link ifc_mtu peer_mss <=
       os_net_ipv6_access_os_net_v6_pmtu_mss_typed on_link ifc_mtu) := by
  have hptb : os_net_ipv6_access_os_net_v6_ptb_admit_p_typed ptb_mtu = false := by
    simp +decide only [os_net_ipv6_access_os_net_v6_ptb_admit_p_typed, aFxWrap_of_inFix61 hp, wl]
    by_cases hlt : ptb_mtu < 0 <;> by_cases hgt : ptb_mtu > 0 <;> simp [hlt, hgt] <;> omega
  have hclamp : ∀ x : Int, inFix61 x ->
      1280 <= os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu x /\
      os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu x <= 1500 := by
    intro x hx
    unfold os_net_ipv6_access_os_net_v6_pmtu_clamp_typed
    simp +decide only [aFxWrap_of_inFix61 ho, aFxWrap_of_inFix61 hi, aFxWrap_of_inFix61 hx, wl]
    by_cases hne : (!(decide (on_link = 1))) = true
    . simp only [hne, ↓reduceDIte]; omega
    . simp only [hne, Bool.false_eq_true, ↓reduceDIte]
      by_cases hlo : ifc_mtu < 1280
      . simp only [hlo, ↓reduceDIte]; omega
      . simp only [hlo, ↓reduceDIte]
        by_cases hhi : ifc_mtu > 1500
        . simp +decide only [hhi, reduceDIte, wl]
          split <;> rename_i hc
          · simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; omega
          · omega
        . simp only [hhi, ↓reduceDIte, aFxWrap_of_inFix61 hi]
          split <;> rename_i hc
          · simp only [Bool.and_eq_true, decide_eq_true_eq] at hc; omega
          · omega
  have hpmtu_in : inFix61 (os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu 0) := by
    have hr := hclamp 0 (by unfold inFix61; omega)
    unfold inFix61; omega
  have hpmtu_sub : inFix61 (os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu 0 - 60) := by
    have hr := hclamp 0 (by unfold inFix61; omega)
    unfold inFix61; omega
  have hmss_eq : os_net_ipv6_access_os_net_v6_pmtu_mss_typed on_link ifc_mtu =
      os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu 0 - 60 := by
    unfold os_net_ipv6_access_os_net_v6_pmtu_mss_typed
    exact aFxSubInt_of_inFix61 hpmtu_in (by unfold inFix61; omega) hpmtu_sub
  have hmss_rng : 1220 <= os_net_ipv6_access_os_net_v6_pmtu_mss_typed on_link ifc_mtu /\
                  os_net_ipv6_access_os_net_v6_pmtu_mss_typed on_link ifc_mtu <= 1440 := by
    have hr := hclamp 0 (by unfold inFix61; omega)
    rw [hmss_eq]; omega
  have hmss_in : inFix61 (os_net_ipv6_access_os_net_v6_pmtu_mss_typed on_link ifc_mtu) := by
    unfold inFix61; omega
  refine ⟨hptb, hclamp ptb_mtu hp, ?_, ?_⟩
  . intro hne
    have hc1 : os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu ptb_mtu = 1280 := by
      unfold os_net_ipv6_access_os_net_v6_pmtu_clamp_typed
      simp +decide only [aFxWrap_of_inFix61 ho, wl]
      simp [hne]
    have hc0 : os_net_ipv6_access_os_net_v6_pmtu_clamp_typed on_link ifc_mtu 0 = 1280 := by
      unfold os_net_ipv6_access_os_net_v6_pmtu_clamp_typed
      simp +decide only [aFxWrap_of_inFix61 ho, wl]
      simp [hne]
    exact ⟨hc1, by rw [hmss_eq, hc0]; rfl⟩
  . unfold os_net_ipv6_access_os_net_v6_mss_clamp_typed
    dsimp only
    simp +decide only [aFxWrap_of_inFix61 hm, aFxWrap_of_inFix61 hmss_in, wl]
    repeat (first | split | omega)

-- ---------------------------------------------------------------------------
-- V6_5: Pending-Only Current-Epoch NA Completion & ICMPv6 Closed Allowlist
-- ---------------------------------------------------------------------------

theorem V6_5_ndp_pending_na_and_icmp_allowlist (hop_lim solicited tlla_eq_eth entry_pending ifc_ep_match icmp_type : Int)
    (hh : inFix61 hop_lim) (hs : inFix61 solicited) (ht : inFix61 tlla_eq_eth)
    (he : inFix61 entry_pending) (hi : inFix61 ifc_ep_match) (hic : inFix61 icmp_type) :
    (os_net_ipv6_access_os_net_v6_ndp_pending_ok_typed hop_lim solicited tlla_eq_eth entry_pending ifc_ep_match =
     os_net_ipv6_access_os_net_v6_ndp_na_ok_typed hop_lim solicited tlla_eq_eth entry_pending ifc_ep_match) /\
    (os_net_ipv6_access_os_net_v6_ndp_na_ok_typed hop_lim solicited tlla_eq_eth entry_pending ifc_ep_match = true <->
      (hop_lim = 255 /\ solicited = 1 /\ tlla_eq_eth = 1 /\ entry_pending = 1 /\ ifc_ep_match = 1)) /\
    ((icmp_type = 2 \/ icmp_type = 133 \/ icmp_type = 134 \/ icmp_type = 137) ->
      os_net_ipv6_access_os_net_v6_icmp_type_ok_typed icmp_type = false) := by
  simp +decide only [os_net_ipv6_access_os_net_v6_ndp_pending_ok_typed, os_net_ipv6_access_os_net_v6_ndp_na_ok_typed,
    os_net_ipv6_access_os_net_v6_icmp_type_ok_typed, wl, aFxWrap_of_inFix61 hh, aFxWrap_of_inFix61 hs,
    aFxWrap_of_inFix61 ht, aFxWrap_of_inFix61 he, aFxWrap_of_inFix61 hi, aFxWrap_of_inFix61 hic, aFxAddInt,
    aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true',
    decide_eq_false_iff_not] at *
  grind (splits := 40)

-- ---------------------------------------------------------------------------
-- V6_6: NDP Cache Caps (<= 256 / <= 32) & Zero TX When Quarantined or Fenced
-- ---------------------------------------------------------------------------

theorem V6_6_ndp_cache_caps_and_tx_gate (cache_cnt max_entries pending_cnt max_pending quarantined ifc_fenced : Int)
    (hc : inFix61 cache_cnt) (hme : inFix61 max_entries) (hp : inFix61 pending_cnt)
    (hmp : inFix61 max_pending) (hq : inFix61 quarantined) (hf : inFix61 ifc_fenced) :
    (os_net_ipv6_access_os_net_v6_ndp_cache_ok_typed cache_cnt max_entries pending_cnt max_pending = true ->
      0 <= pending_cnt /\ pending_cnt <= cache_cnt /\ cache_cnt <= max_entries /\
      max_entries <= 256 /\ pending_cnt <= max_pending /\ max_pending <= 32) /\
    (os_net_ipv6_access_os_net_v6_ndp_tx_ok_typed cache_cnt quarantined ifc_fenced = true <->
      (0 <= cache_cnt /\ cache_cnt <= 256 /\ quarantined = 0 /\ ifc_fenced = 0)) := by
  simp +decide only [os_net_ipv6_access_os_net_v6_ndp_cache_ok_typed, os_net_ipv6_access_os_net_v6_ndp_tx_ok_typed,
    wl, aFxWrap_of_inFix61 hc, aFxWrap_of_inFix61 hme, aFxWrap_of_inFix61 hp, aFxWrap_of_inFix61 hmp,
    aFxWrap_of_inFix61 hq, aFxWrap_of_inFix61 hf, aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true,
    Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not] at *
  grind (splits := 40)

end OsNetIpv6Safety
