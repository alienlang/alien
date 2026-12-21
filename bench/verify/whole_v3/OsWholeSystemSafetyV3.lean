-- @alien-proof: extracted
/-
  OsWholeSystemSafetyV3: universal Lean 4.36.0 theorems W5-V3 bridges, independent 2^k mask algebra,
  and W10..W12 cross-subsystem safety proofs of Whole-OS Composed Proven Access V3 (AOSW3), proved
  directly over the mechanically extracted 11-subsystem composition OsWholeSystemExtracted
  (generated from lib/os_whole_access.aln by build/alien-lean;
  docs/ALIEN-OS-WHOLE-ACCESS-V3-DESIGN.md Sections 3..5).
  Init-only Lean 4.36.0, zero sorry, zero user-declared axioms, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsWholeSystemExtracted
import OsAccessExtracted
import OsNetIpv6Extracted
import OsNetTcpSrvExtracted
import OsVaultV2Extracted
import OsUiV2SmExtracted
import OsAccessSafety
open AlienPrelude

namespace OsWholeSystemSafetyV3

open OsWholeSystemExtracted
open OsAccessSafety (inFix61)

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 4000000

private theorem wrap {n : Int} (h : inFix61 n) : aFxWrap n = n := OsAccessSafety.aFxWrap_of_inFix61 h
private theorem fix_of {n : Int} (h1 : -1152921504606846976 <= n) (h2 : n <= 1152921504606846975) : inFix61 n :=
  And.intro h1 h2
private theorem wrap_and (a b : Int) : aFxWrap (aFxAndInt a b) = aFxAndInt a b := OsAccessSafety.aFxWrap_aFxAndInt a b

private theorem dite_f {P : Prop} [Decidable P] {t : Bool} :
    ((if _h : P then t else false) = true) <-> (P /\ t = true) := by
  by_cases h : P <;> simp [h]

private theorem dite_t {P : Prop} [Decidable P] {t : Bool} :
    ((if _h : P then true else t) = true) <-> (P \/ t = true) := by
  by_cases h : P <;> simp [h]

-- Literal wrap table (proved by decide, zero axioms).
private theorem w_0 : aFxWrap 0 = 0 := by decide
private theorem w_1 : aFxWrap 1 = 1 := by decide
private theorem w_2 : aFxWrap 2 = 2 := by decide
private theorem w_3 : aFxWrap 3 = 3 := by decide
private theorem w_4 : aFxWrap 4 = 4 := by decide
private theorem w_5 : aFxWrap 5 = 5 := by decide
private theorem w_6 : aFxWrap 6 = 6 := by decide
private theorem w_7 : aFxWrap 7 = 7 := by decide
private theorem w_8 : aFxWrap 8 = 8 := by decide
private theorem w_9 : aFxWrap 9 = 9 := by decide
private theorem w_15 : aFxWrap 15 = 15 := by decide
private theorem w_16 : aFxWrap 16 = 16 := by decide
private theorem w_17 : aFxWrap 17 = 17 := by decide
private theorem w_18 : aFxWrap 18 = 18 := by decide
private theorem w_19 : aFxWrap 19 = 19 := by decide
private theorem w_32 : aFxWrap 32 = 32 := by decide
private theorem w_33 : aFxWrap 33 = 33 := by decide
private theorem w_48 : aFxWrap 48 = 48 := by decide
private theorem w_58 : aFxWrap 58 = 58 := by decide
private theorem w_60 : aFxWrap 60 = 60 := by decide
private theorem w_63 : aFxWrap 63 = 63 := by decide
private theorem w_64 : aFxWrap 64 = 64 := by decide
private theorem w_99 : aFxWrap 99 = 99 := by decide
private theorem w_128 : aFxWrap 128 = 128 := by decide
private theorem w_135 : aFxWrap 135 = 135 := by decide
private theorem w_136 : aFxWrap 136 = 136 := by decide
private theorem w_192 : aFxWrap 192 = 192 := by decide
private theorem w_255 : aFxWrap 255 = 255 := by decide
private theorem w_256 : aFxWrap 256 = 256 := by decide
private theorem w_512 : aFxWrap 512 = 512 := by decide
private theorem w_1024 : aFxWrap 1024 = 1024 := by decide
private theorem w_1220 : aFxWrap 1220 = 1220 := by decide
private theorem w_1280 : aFxWrap 1280 = 1280 := by decide
private theorem w_1500 : aFxWrap 1500 = 1500 := by decide
private theorem w_2048 : aFxWrap 2048 = 2048 := by decide
private theorem w_4096 : aFxWrap 4096 = 4096 := by decide
private theorem w_8192 : aFxWrap 8192 = 8192 := by decide
private theorem w_15000 : aFxWrap 15000 = 15000 := by decide
private theorem w_16383 : aFxWrap 16383 = 16383 := by decide
private theorem w_30000 : aFxWrap 30000 = 30000 := by decide
private theorem w_65535 : aFxWrap 65535 = 65535 := by decide
private theorem w_262152 : aFxWrap 262152 = 262152 := by decide
private theorem w_300000 : aFxWrap 300000 = 300000 := by decide
private theorem w_4096000 : aFxWrap 4096000 = 4096000 := by decide
private theorem w_4194304 : aFxWrap 4194304 = 4194304 := by decide
private theorem w_16777232 : aFxWrap 16777232 = 16777232 := by decide
private theorem w_16777272 : aFxWrap 16777272 = 16777272 := by decide
private theorem w_35651584 : aFxWrap 35651584 = 35651584 := by decide
private theorem w_37748736 : aFxWrap 37748736 = 37748736 := by decide
private theorem w_67108864 : aFxWrap 67108864 = 67108864 := by decide
private theorem w_134217279 : aFxWrap 134217279 = 134217279 := by decide
private theorem w_134217728 : aFxWrap 134217728 = 134217728 := by decide
private theorem w_174063616 : aFxWrap 174063616 = 174063616 := by decide
private theorem w_182452224 : aFxWrap 182452224 = 182452224 := by decide
private theorem w_201256992 : aFxWrap 201256992 = 201256992 := by decide
private theorem w_228388920 : aFxWrap 228388920 = 228388920 := by decide
private theorem w_230686271 : aFxWrap 230686271 = 230686271 := by decide
private theorem w_251592224 : aFxWrap 251592224 = 251592224 := by decide
private theorem w_268435455 : aFxWrap 268435455 = 268435455 := by decide
private theorem w_u32max : aFxWrap 4294967295 = 4294967295 := by decide
private theorem w_max_id : aFxWrap 4503599627370495 = 4503599627370495 := by decide

-- Shared scalar helper eliminators.
private theorem ba_valid_id_elim {x : Int} (hx : inFix61 x)
    (h : os_boot_access_os_ba_valid_id_p_typed x = true) :
    1 <= x /\ x <= 4503599627370495 := by
  unfold os_boot_access_os_ba_valid_id_p_typed at h
  simp only [Bool.and_eq_true, decide_eq_true_eq, wrap hx, w_1, w_max_id] at h
  omega

private theorem vlt2_valid_id_elim {x : Int} (hx : inFix61 x)
    (h : os_vault_v2_access_valid_id_p_typed x = true) :
    1 <= x /\ x <= 4503599627370495 := by
  unfold os_vault_v2_access_valid_id_p_typed at h
  simp only [Bool.and_eq_true, decide_eq_true_eq, wrap hx, w_1, w_max_id] at h
  omega

private theorem held_v3_valid_elim {h : Int} (hh : inFix61 h)
    (hok : os_whole_access_os_wc_held_v3_valid_p_typed h = true) :
    0 <= h /\ h <= 268435455 := by
  unfold os_whole_access_os_wc_held_v3_valid_p_typed at hok
  simp only [Bool.and_eq_true, decide_eq_true_eq, wrap hh, w_0, w_268435455] at hok
  omega

private theorem nonpriv_dom_elim {d : Int} (hd : inFix61 d)
    (h : os_whole_access_os_wc_v3_nonpriv_app_dom_p_typed d = true) :
    1 <= d /\ d <= 4503599627370495 /\ d != 18 /\ d != 19 /\ (d < 33 \/ d > 48) /\ (d < 64 \/ d > 99) := by
  unfold os_whole_access_os_wc_v3_nonpriv_app_dom_p_typed at h
  simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
             decide_eq_true_eq, decide_eq_false_iff_not, and_assoc,
             wrap hd, w_18, w_19, w_33, w_48, w_64, w_99] at h
  rcases h with ⟨h1, h2, h3, h4, h5⟩
  have hid := ba_valid_id_elim hd h1
  have h18 : (d != 18) = true := by simp [bne, h2]
  have h19 : (d != 19) = true := by simp [bne, h3]
  exact ⟨hid.1, hid.2, h18, h19, h4, h5⟩

private theorem add_in {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [wrap ha, wrap hb, wrap hab]

private theorem sub_in {a b : Int} (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [wrap ha, wrap hb, wrap hab]

private theorem and_submask_zero {h mask sub : Int}
    (hh : 0 <= h) (hhm : h <= 268435455)
    (hm : 0 <= mask) (hmm : mask <= 268435455)
    (hs : 0 <= sub) (hsm : sub <= 268435455)
    (hsub : (sub.toNat &&& mask.toNat) = sub.toNat)
    (hz : aFxAndInt h mask = 0) :
    aFxAndInt h sub = 0 := by
  have hmv : aFxModVal = 2305843009213693952 := rfl
  have hhv : aFxHalf = 1152921504606846976 := rfl
  have heq : (h.toNat &&& mask.toNat) = 0 := by
    unfold aFxAndInt at hz
    have hmod_h : (Int.emod h aFxModVal).toNat = h.toNat := by
      have : Int.emod h aFxModVal = h := Int.emod_eq_of_lt hh (by omega)
      rw [this]
    have hmod_m : (Int.emod mask aFxModVal).toNat = mask.toNat := by
      have : Int.emod mask aFxModVal = mask := Int.emod_eq_of_lt hm (by omega)
      rw [this]
    rw [hmod_h, hmod_m] at hz
    have hle : (h.toNat &&& mask.toNat) <= mask.toNat := Nat.and_le_right
    have hle_i : Int.ofNat (h.toNat &&& mask.toNat) <= Int.ofNat mask.toNat := Int.ofNat_le.mpr hle
    have hm_nat : Int.ofNat mask.toNat = mask := Int.toNat_of_nonneg hm
    have h0_i : (0 : Int) <= Int.ofNat (h.toNat &&& mask.toNat) := Int.natCast_nonneg _
    have hin : inFix61 (Int.ofNat (h.toNat &&& mask.toNat)) := fix_of (by omega) (by omega)
    rw [wrap hin] at hz
    exact Int.ofNat.inj hz
  have hsub_z : (h.toNat &&& sub.toNat) = 0 := by
    rw [← hsub, ← Nat.and_assoc, Nat.and_comm h.toNat sub.toNat, Nat.and_assoc,
        Nat.and_comm h.toNat mask.toNat, Nat.and_comm mask.toNat h.toNat, heq, Nat.and_zero]
  unfold aFxAndInt
  have hmod_h : (Int.emod h aFxModVal).toNat = h.toNat := by
    have : Int.emod h aFxModVal = h := Int.emod_eq_of_lt hh (by omega)
    rw [this]
  have hmod_s : (Int.emod sub aFxModVal).toNat = sub.toNat := by
    have : Int.emod sub aFxModVal = sub := Int.emod_eq_of_lt hs (by omega)
    rw [this]
  rw [hmod_h, hmod_s, hsub_z]
  decide

/- ===========================================================================
   Section 1: W5-V3 Independent 2^k Bitmask Algebra & Canonical Role Disjointness
   =========================================================================== -/

private def bitN (k : Nat) : Nat := 1 <<< k

private def natMaskFs : Nat := bitN 0 ||| bitN 1 ||| bitN 2
private def natMaskNet : Nat := bitN 3 ||| bitN 4 ||| bitN 5
private def natMaskUiBasic : Nat := bitN 6 ||| bitN 7 ||| bitN 8
private def natMaskUiMedia : Nat := bitN 9 ||| bitN 10 ||| bitN 11
private def natMaskDev : Nat := bitN 12 ||| bitN 13 ||| bitN 14 ||| bitN 15
private def natMaskWl : Nat := bitN 18 ||| bitN 19 ||| bitN 20
private def natMaskV3AllVlt : Nat := bitN 21 ||| bitN 22 ||| bitN 23 ||| bitN 25
private def natMaskV3VltPriv : Nat := bitN 21 ||| bitN 22 ||| bitN 25
private def natHeldV3Max : Nat := (1 <<< 28) - 1
private def natHeldV2Priv : Nat := bitN 5 ||| natMaskDev ||| bitN 17 ||| bitN 18 ||| bitN 21 ||| bitN 22
private def natHeldV3Priv : Nat := natHeldV2Priv ||| bitN 25
private def natTcpSrvForbid : Nat :=
  bitN 5 ||| natMaskUiMedia ||| natMaskDev ||| bitN 17 ||| natMaskWl ||| natMaskV3AllVlt ||| bitN 26 ||| bitN 27
private def natVltSyncForbid : Nat :=
  natMaskNet ||| natMaskDev ||| natMaskWl ||| bitN 23 ||| bitN 24 ||| bitN 26 ||| bitN 27
private def natClipForbid : Nat :=
  bitN 5 ||| natMaskDev ||| bitN 17 ||| natMaskWl ||| natMaskV3AllVlt ||| bitN 24 ||| bitN 27
private def natStoreForbid : Nat := natHeldV3Max ^^^ (natMaskUiBasic ||| bitN 27)
private def natVltUiForbid : Nat := natHeldV3Max ^^^ (natMaskUiBasic ||| bitN 22 ||| bitN 25)
private def natV6RouteForbid : Nat := natMaskV3AllVlt ||| bitN 27
private def natMediaSlotForbid : Nat := natMaskV3VltPriv ||| bitN 27

/-- Non-tautological 2^k mask algebra: every V3 constant equals its independent bitwise-OR of 1 <<< k bits,
    ALL 28 bits (0..27) are pairwise disjoint, and PRIV <= MAX. -/
theorem W5v3_mask_algebra_exact :
    bitN 24 = 16777216 /\ bitN 25 = 33554432 /\ bitN 26 = 67108864 /\ bitN 27 = 134217728 /\
    natHeldV3Max = 268435455 /\ natHeldV3Priv = 40300576 /\ natHeldV3Priv <= natHeldV3Max /\
    natMaskUiMedia = 3584 /\ natMaskV3AllVlt = 48234496 /\ natMaskV3VltPriv = 39845888 /\
    natTcpSrvForbid = 251592224 /\ natVltSyncForbid = 228388920 /\ natClipForbid = 201256992 /\
    natStoreForbid = 134217279 /\ natVltUiForbid = 230686271 /\
    natV6RouteForbid = 182452224 /\ natMediaSlotForbid = 174063616 /\
    ((List.range 28).all fun i => (List.range 28).all fun j =>
      if i == j then bitN i > 0 else (bitN i &&& bitN j) == 0) = true := by
  decide

/-- All 6 canonical V3 domain role bitmasks are strictly disjoint from their forbid masks. -/
theorem W5v3_canonical_roles_disjoint :
    (((bitN 0 ||| bitN 21 ||| bitN 25) &&& natVltSyncForbid) = 0) /\
    (((natMaskUiBasic ||| bitN 22 ||| bitN 25) &&& natVltUiForbid) = 0) /\
    (((bitN 0 ||| natMaskUiBasic ||| bitN 26) &&& natClipForbid) = 0) /\
    (((bitN 3 ||| bitN 4 ||| bitN 24) &&& natTcpSrvForbid) = 0) /\
    (((bitN 3 ||| bitN 18) &&& (natMaskV3AllVlt ||| bitN 27)) = 0) /\
    (((natMaskUiBasic ||| bitN 27) &&& natStoreForbid) = 0) := by
  decide

/- ===========================================================================
   Section 2: W5-V3 Exact rfl Bridges (all 61 copied peer kernel _typed defs)
   =========================================================================== -/

theorem bridge_os_access_os_acc_hwm_recv : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_access_os_acc_hwm_recv_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsAccessExtracted.os_acc_hwm_recv_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_hextet_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_hextet_p_typed a0 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_hextet_p_typed a0 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_addrs_valid_p : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_addrs_valid_p_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_addrs_valid_p_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_zero80_p : forall (a0 a1 a2 a3 a4 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_zero80_p_typed a0 a1 a2 a3 a4 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_zero80_p_typed a0 a1 a2 a3 a4 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_unspecified_p : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_unspecified_p_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_unspecified_p_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_loopback_p : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_loopback_p_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_loopback_p_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_multicast_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_multicast_p_typed a0 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_multicast_p_typed a0 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_link_local_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_link_local_p_typed a0 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_link_local_p_typed a0 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_mapped_v4_p : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_mapped_v4_p_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_mapped_v4_p_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_nat64_p : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_nat64_p_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_nat64_p_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_hdr_ok : forall (a0 a1 a2 a3 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_hdr_ok_typed a0 a1 a2 a3 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_hdr_ok_typed a0 a1 a2 a3 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_icmp_type_ok : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_icmp_type_ok_typed a0 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_icmp_type_ok_typed a0 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_wire_addr_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_wire_addr_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_wire_addr_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_wire_src_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_wire_src_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_wire_src_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_norm_family : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_norm_family_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_norm_family_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_ifc_finalize : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_ifc_finalize_typed a0 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_ifc_finalize_typed a0 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_pmtu_clamp : forall (a0 a1 a2 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_pmtu_clamp_typed a0 a1 a2 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_pmtu_clamp_typed a0 a1 a2 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_pmtu_mss : forall (a0 a1 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_pmtu_mss_typed a0 a1 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_pmtu_mss_typed a0 a1 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_mss_clamp : forall (a0 a1 a2 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_mss_clamp_typed a0 a1 a2 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_mss_clamp_typed a0 a1 a2 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_ndp_cache_ok : forall (a0 a1 a2 a3 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_ndp_cache_ok_typed a0 a1 a2 a3 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_ndp_cache_ok_typed a0 a1 a2 a3 := by intros; rfl
theorem bridge_os_net_ipv6_access_os_net_v6_ndp_tx_ok : forall (a0 a1 a2 : Int),
    OsWholeSystemExtracted.os_net_ipv6_access_os_net_v6_ndp_tx_ok_typed a0 a1 a2 =
    OsNetIpv6Extracted.os_net_ipv6_access_os_net_v6_ndp_tx_ok_typed a0 a1 a2 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_valid_id_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_valid_id_p_typed a0 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_valid_id_p_typed a0 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_valid_ts_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_valid_ts_p_typed a0 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_valid_ts_p_typed a0 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_flag_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_flag_p_typed a0 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_flag_p_typed a0 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room : forall (a0 a1 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room_typed a0 a1 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_eff_conn_room_typed a0 a1 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_listen_ok : forall (a0 a1 a2 a3 a4 a5 a6 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_listen_ok_typed a0 a1 a2 a3 a4 a5 a6 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_listen_ok_typed a0 a1 a2 a3 a4 a5 a6 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_syn_admit_ok : forall (a0 a1 a2 a3 a4 a5 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_syn_admit_ok_typed a0 a1 a2 a3 a4 a5 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_syn_admit_ok_typed a0 a1 a2 a3 a4 a5 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_accept_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_accept_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_accept_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_tx_ok : forall (a0 a1 a2 a3 a4 a5 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_tx_ok_typed a0 a1 a2 a3 a4 a5 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_tx_ok_typed a0 a1 a2 a3 a4 a5 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_tcp_srv_rx_pub_ok : forall (a0 a1 a2 a3 a4 a5 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_tcp_srv_rx_pub_ok_typed a0 a1 a2 a3 a4 a5 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_tcp_srv_rx_pub_ok_typed a0 a1 a2 a3 a4 a5 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_loopback_event_class_ok : forall (a0 a1 a2 a3 a4 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_loopback_event_class_ok_typed a0 a1 a2 a3 a4 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_loopback_event_class_ok_typed a0 a1 a2 a3 a4 := by intros; rfl
theorem bridge_os_net_tcp_srv_access_os_net_loopback_join_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 : Int),
    OsWholeSystemExtracted.os_net_tcp_srv_access_os_net_loopback_join_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 =
    OsNetTcpSrvExtracted.os_net_tcp_srv_access_os_net_loopback_join_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 := by intros; rfl
theorem bridge_os_vault_v2_access_valid_id_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_valid_id_p_typed a0 =
    OsVaultV2Extracted.os_vault_v2_access_valid_id_p_typed a0 := by intros; rfl
theorem bridge_os_vault_v2_access_valid_ts_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_valid_ts_p_typed a0 =
    OsVaultV2Extracted.os_vault_v2_access_valid_ts_p_typed a0 := by intros; rfl
theorem bridge_os_vault_v2_access_flag_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_flag_p_typed a0 =
    OsVaultV2Extracted.os_vault_v2_access_flag_p_typed a0 := by intros; rfl
theorem bridge_os_vault_v2_access_action_rcpt_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_action_rcpt_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 =
    OsVaultV2Extracted.os_vault_v2_access_action_rcpt_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_import_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_import_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_import_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_export_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_export_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_export_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_restore_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_restore_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_restore_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_hw_unlock_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_hw_unlock_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_hw_unlock_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_passkey_uv1_admit_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_passkey_uv1_admit_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_passkey_uv1_admit_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_passkey_uv1_sign_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_passkey_uv1_sign_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_passkey_uv1_sign_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_sync_wire_admit_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_sync_wire_admit_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_sync_wire_admit_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_sync_merge_pick : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_sync_merge_pick_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_sync_merge_pick_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_group_op_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_group_op_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_group_op_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 := by intros; rfl
theorem bridge_os_vault_v2_access_os_vlt_v2_group_ctrl_recv_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 : Int),
    OsWholeSystemExtracted.os_vault_v2_access_os_vlt_v2_group_ctrl_recv_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 =
    OsVaultV2Extracted.os_vault_v2_access_os_vlt_v2_group_ctrl_recv_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 := by intros; rfl
theorem bridge_os_ui_v2_sm_v2_in_p : forall (a0 a1 a2 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_v2_in_p_typed a0 a1 a2 =
    OsUiV2SmExtracted.os_ui_v2_sm_v2_in_p_typed a0 a1 a2 := by intros; rfl
theorem bridge_os_ui_v2_sm_v2_flag_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_v2_flag_p_typed a0 =
    OsUiV2SmExtracted.os_ui_v2_sm_v2_flag_p_typed a0 := by intros; rfl
theorem bridge_os_ui_v2_sm_v2_id_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_v2_id_p_typed a0 =
    OsUiV2SmExtracted.os_ui_v2_sm_v2_id_p_typed a0 := by intros; rfl
theorem bridge_os_ui_v2_sm_v2_ts_p : forall (a0 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_v2_ts_p_typed a0 =
    OsUiV2SmExtracted.os_ui_v2_sm_v2_ts_p_typed a0 := by intros; rfl
theorem bridge_os_ui_v2_sm_v2_permit_valid_p : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_v2_permit_valid_p_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 =
    OsUiV2SmExtracted.os_ui_v2_sm_v2_permit_valid_p_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p : forall (a0 a1 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed a0 a1 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed a0 a1 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_clip_write_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_clip_write_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_clip_write_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_clip_read_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32 a33 a34 a35 a36 a37 a38 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_clip_read_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32 a33 a34 a35 a36 a37 a38 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_clip_read_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32 a33 a34 a35 a36 a37 a38 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_install_ceiling_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32 a33 a34 a35 a36 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32 a33 a34 a35 a36 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 a25 a26 a27 a28 a29 a30 a31 a32 a33 a34 a35 a36 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_install_commit_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_install_commit_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_install_commit_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_hw_media_pending_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_hw_media_active_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 a11 a12 a13 a14 a15 a16 a17 a18 a19 a20 a21 a22 a23 a24 := by intros; rfl
theorem bridge_os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok : forall (a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 : Int),
    OsWholeSystemExtracted.os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 =
    OsUiV2SmExtracted.os_ui_v2_sm_os_ui_v2_hw_media_retire_complete_ok_typed a0 a1 a2 a3 a4 a5 a6 a7 a8 a9 a10 := by intros; rfl

/- ===========================================================================
   Section 3: W10 -- IPv6 Wire Routing, Bounded TCP Server & Loopback Confinement
   =========================================================================== -/

private theorem pmtu_clamp_range {ol mtu : Int} (hmtu : inFix61 mtu) :
    1280 <= os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 /\
    os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 <= 1500 := by
  unfold os_net_ipv6_access_os_net_v6_pmtu_clamp_typed
  simp only [wrap hmtu, w_0, w_1, w_1280, w_1500]
  split
  · omega
  · split
    · omega
    · split
      · split <;> simp only [Bool.and_eq_true, decide_eq_true_eq] at * <;> omega
      · split <;> simp only [Bool.and_eq_true, decide_eq_true_eq] at * <;> omega

private theorem mss_clamp_range {ol mtu pmss : Int} (hmtu : inFix61 mtu) (hpmss : inFix61 pmss) :
    1220 <= os_net_ipv6_access_os_net_v6_mss_clamp_typed ol mtu pmss /\
    os_net_ipv6_access_os_net_v6_mss_clamp_typed ol mtu pmss <=
      os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 - 60 := by
  have hp := pmtu_clamp_range (ol := ol) hmtu
  have hpin : inFix61 (os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0) :=
    fix_of (by omega) (by omega)
  have h60in : inFix61 (60 : Int) := fix_of (by omega) (by omega)
  have hsubin : inFix61 (os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 - 60) :=
    fix_of (by omega) (by omega)
  have hsub : aFxSubInt (os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0) 60 =
              os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 - 60 :=
    sub_in hpin h60in hsubin
  unfold os_net_ipv6_access_os_net_v6_mss_clamp_typed os_net_ipv6_access_os_net_v6_pmtu_mss_typed
  rw [hsub]
  simp only [wrap hpmss, wrap hsubin, w_1220]
  split
  · omega
  · split <;> omega

/-- W10a: Root 34 rejects ipv6_enabled = 0, Vault {18,19} and TC-STORE [64..99] callers and held bits,
    extension headers, UDP zero-checksum, PTB/RS/RA/Redirect ICMPv6, NDP with hop_lim != 255,
    ::ffff:0:0/96, NAT64 64:ff9b::/96, off-link ULA, and LOOPBACK wire zones, and guarantees
    PMTU >= 1280 and TCP MSS in [1220, PMTU - 60]. -/
theorem W10a_v6_rejects_ext_hdr_mapped_nat64_ula
    (ie cd held ver nh hl ucs it sh0 sh1 sh2 sh3 sh4 sh5 sh6 sh7
     dh0 dh1 dh2 dh3 dh4 dh5 dh6 dh7 az cz ol mtu pmss cc me pc mp q f : Int)
    (hie : inFix61 ie) (hcd : inFix61 cd) (hheld : inFix61 held)
    (hver : inFix61 ver) (hnh : inFix61 nh) (hhl : inFix61 hl) (hucs : inFix61 ucs) (hit : inFix61 it)
    (hcz : inFix61 cz) (hmtu : inFix61 mtu) (hpmss : inFix61 pmss)
    (hcc : inFix61 cc) (hq : inFix61 q) (hf : inFix61 f)
    (hok : os_whole_access_os_wc_v6_wire_route_ok_typed
             ie cd held ver nh hl ucs it sh0 sh1 sh2 sh3 sh4 sh5 sh6 sh7
             dh0 dh1 dh2 dh3 dh4 dh5 dh6 dh7 az cz ol mtu pmss cc me pc mp q f = true) :
    ie = 1 /\ cd != 18 /\ cd != 19 /\ (cd < 64 \/ cd > 99) /\
    aFxAndInt held 182452224 = 0 /\ ver = 6 /\ (nh = 6 \/ nh = 17 \/ nh = 58) /\
    (nh = 17 -> ucs >= 1) /\
    (nh = 58 -> (it = 128 \/ it = 135 \/ it = 136) /\ ((it = 135 \/ it = 136) -> hl = 255)) /\
    os_net_ipv6_access_os_net_v6_norm_family_typed sh0 sh1 sh2 sh3 sh4 sh5 sh6 sh7 = 6 /\
    os_net_ipv6_access_os_net_v6_norm_family_typed dh0 dh1 dh2 dh3 dh4 dh5 dh6 dh7 = 6 /\
    (os_net_ipv6_access_os_net_v6_ifc_finalize_typed az = 2 \/
     os_net_ipv6_access_os_net_v6_ifc_finalize_typed az = 3) /\
    os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 >= 1280 /\
    (nh = 6 ->
      1220 <= os_net_ipv6_access_os_net_v6_mss_clamp_typed ol mtu pmss /\
      os_net_ipv6_access_os_net_v6_mss_clamp_typed ol mtu pmss <=
        os_net_ipv6_access_os_net_v6_pmtu_clamp_typed ol mtu 0 - 60) /\
    q = 0 /\ f = 0 := by
  have hpmtu_r := pmtu_clamp_range (ol := ol) hmtu
  have hmss_r := mss_clamp_range (ol := ol) hmtu hpmss
  have hns_in : inFix61 (os_net_ipv6_access_os_net_v6_norm_family_typed sh0 sh1 sh2 sh3 sh4 sh5 sh6 sh7) := by
    unfold os_net_ipv6_access_os_net_v6_norm_family_typed
    split
    · exact fix_of (by omega) (by omega)
    · split
      · exact fix_of (by omega) (by omega)
      · split <;> exact fix_of (by omega) (by omega)
  have hnd_in : inFix61 (os_net_ipv6_access_os_net_v6_norm_family_typed dh0 dh1 dh2 dh3 dh4 dh5 dh6 dh7) := by
    unfold os_net_ipv6_access_os_net_v6_norm_family_typed
    split
    · exact fix_of (by omega) (by omega)
    · split
      · exact fix_of (by omega) (by omega)
      · split <;> exact fix_of (by omega) (by omega)
  have hzf_in : inFix61 (os_net_ipv6_access_os_net_v6_ifc_finalize_typed az) := by
    unfold os_net_ipv6_access_os_net_v6_ifc_finalize_typed
    split
    · exact fix_of (by omega) (by omega)
    · split
      · exact fix_of (by omega) (by omega)
      · split <;> exact fix_of (by omega) (by omega)
  unfold os_whole_access_os_wc_v6_wire_route_ok_typed at hok
  simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
             decide_eq_true_eq, decide_eq_false_iff_not,
             wrap hie, wrap hcd, wrap hheld, wrap hver, wrap hnh, wrap hhl, wrap hucs, wrap hit,
             wrap hcz, wrap hcc, wrap hq, wrap hf, wrap hns_in, wrap hnd_in, wrap hzf_in, wrap_and,
             w_0, w_1, w_2, w_3, w_4, w_6, w_7, w_17, w_18, w_19, w_58, w_60, w_64, w_99,
             w_135, w_136, w_255, w_1220, w_1280, w_16777272, w_182452224] at hok
  obtain ⟨hie1, _, h18, h19, h64, _, _, hforb, hhdr, hicmp, _, _, hns, hnd, _, hzone, _, _, _, _, _, _, hndp⟩ := hok
  unfold os_net_ipv6_access_os_net_v6_hdr_ok_typed at hhdr
  simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
             decide_eq_true_eq, decide_eq_false_iff_not, and_assoc,
             wrap hver, wrap hnh, wrap hhl, wrap hucs, w_0, w_1, w_6, w_17, w_58, w_255, w_65535] at hhdr
  obtain ⟨hver6, hnh_ok, _, _, _, _, hucs_ok⟩ := hhdr
  unfold os_net_ipv6_access_os_net_v6_ndp_tx_ok_typed at hndp
  simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hcc, wrap hq, wrap hf, w_0, w_256] at hndp
  obtain ⟨_, _, hq0, hf0⟩ := hndp
  have hicmp_res : nh = 58 -> (it = 128 \/ it = 135 \/ it = 136) /\ ((it = 135 \/ it = 136) -> hl = 255) := by
    intro h58
    rcases hicmp with hne | ⟨htok, hndphl⟩
    · exact absurd h58 hne
    · unfold os_net_ipv6_access_os_net_v6_icmp_type_ok_typed at htok
      simp only [Bool.or_eq_true, decide_eq_true_eq, wrap hit, w_128, w_135, w_136] at htok
      refine ⟨?_, fun hit135 => ?_⟩
      · rcases htok with (h1 | h2) | h3
        · exact Or.inl h1
        · exact Or.inr (Or.inl h2)
        · exact Or.inr (Or.inr h3)
      · rcases hndphl with ⟨hne135, hne136⟩ | h255
        · rcases hit135 with rfl | rfl <;> contradiction
        · exact h255
  have h18b : (cd != 18) = true := by simp [bne, h18]
  have h19b : (cd != 19) = true := by simp [bne, h19]
  refine ⟨hie1, h18b, h19b, h64, hforb, hver6, ?_, ?_, hicmp_res, hns, hnd, hzone, hpmtu_r.1, fun _ => hmss_r, hq0, hf0⟩
  · rcases hnh_ok with (h6 | h17) | h58
    · exact Or.inl h6
    · exact Or.inr (Or.inl h17)
    · exact Or.inr (Or.inr h58)
  · intro h17
    rcases hucs_ok with hne | hge
    · exact absurd h17 hne
    · exact hge

/-- W10b: Root 35 enforces domain isolation, NET-LISTEN|NET-TCP-SRV ownership, zero TCP-SRV-FORBID bits,
    closed IPv6/family-mask bounds, ipv6_enabled = 1 for IPv6, bind_zone in {1,2}, and 1 <= peer_zone <= bind_zone <= 2
    on phases 2..5 (never PUBLIC 3). -/
theorem W10b_tcp_srv_never_public_or_vault_or_clip_or_store
    (op ie cd held cok fm rfb bz pz a0 a1 a2 a3 a4 a5 : Int)
    (hop : inFix61 op) (hie : inFix61 ie) (hcd : inFix61 cd) (hheld : inFix61 held)
    (hfm : inFix61 fm) (hrfb : inFix61 rfb) (hbz : inFix61 bz) (hpz : inFix61 pz)
    (hok : os_whole_access_os_wc_tcp_srv_op_ok_typed op ie cd held cok fm rfb bz pz a0 a1 a2 a3 a4 a5 = true) :
    cd != 18 /\ cd != 19 /\ (cd < 33 \/ cd > 48) /\ (cd < 64 \/ cd > 99) /\
    aFxAndInt held 16777232 = 16777232 /\ aFxAndInt held 251592224 = 0 /\
    (ie = 0 \/ ie = 1) /\ 1 <= fm /\ fm <= 3 /\ (rfb = 1 \/ rfb = 2) /\
    aFxAndInt fm rfb = rfb /\ (rfb = 2 -> ie = 1) /\
    (bz = 1 \/ bz = 2) /\
    ((op = 2 \/ op = 3 \/ op = 4 \/ op = 5) -> 1 <= pz /\ pz <= bz /\ bz <= 2) := by
  unfold os_whole_access_os_wc_tcp_srv_op_ok_typed at hok
  simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
             decide_eq_true_eq, decide_eq_false_iff_not,
             wrap hop, wrap hie, wrap hcd, wrap hheld, wrap hfm, wrap hrfb, wrap hbz, wrap hpz, wrap_and,
             w_0, w_1, w_2, w_3, w_4, w_5, w_16777232, w_251592224] at hok
  obtain ⟨hdom, _, hreq, hforb, hie01, hfm1, hfm3, hrfb12, hfmok, hv6, hbz12, hphase⟩ := hok
  have hd := nonpriv_dom_elim hcd hdom
  refine ⟨hd.2.2.1, hd.2.2.2.1, hd.2.2.2.2.1, hd.2.2.2.2.2, hreq, hforb, hie01, hfm1, hfm3, hrfb12, hfmok, ?_, hbz12, ?_⟩
  · intro h2
    rcases hv6 with hne | h1
    · exact absurd h2 hne
    · exact h1
  · intro hop25
    rcases hop25 with rfl | rfl | rfl | rfl <;> (
      simp only [dite_f, dite_t, Bool.or_eq_true, decide_eq_true_eq,
                 show ¬ ((2 : Int) = 1) by omega, show ¬ ((3 : Int) = 1) by omega,
                 show ¬ ((3 : Int) = 2) by omega, show ¬ ((4 : Int) = 1) by omega,
                 show ¬ ((4 : Int) = 2) by omega, show ¬ ((4 : Int) = 3) by omega,
                 show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                 show ¬ ((5 : Int) = 3) by omega, show ¬ ((5 : Int) = 4) by omega, ↓reduceDIte] at hphase
      omega)

private theorem dite_false_else {p : Prop} [Decidable p] {b : Bool} :
    (if _h : p then false else b) = true <-> (¬ p /\ b = true) := by
  by_cases h : p <;> simp [h]

private theorem loopback_join_elim {pk shwm sfhwm ssk sdom ddom anc lse : Int}
    (hshwm : inFix61 shwm) (hssk : inFix61 ssk) (hsdom : inFix61 sdom) (hddom : inFix61 ddom)
    (hok : os_net_tcp_srv_access_os_net_loopback_join_ok_typed pk shwm sfhwm ssk sdom ddom anc lse = true) :
    shwm <= 2 /\ (sdom != ddom -> shwm <= 1) /\ aFxAndInt ssk 8 = 8 /\ ssk != 1 /\
    aFxAndInt (aFxShrInt pk 4) 15 < 2 := by
  unfold os_net_tcp_srv_access_os_net_loopback_join_ok_typed at hok
  simp only [dite_false_else, dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc,
             wrap hshwm, wrap hssk, wrap hsdom, wrap hddom, wrap_and, w_0, w_1, w_2, w_8, w_63] at hok
  obtain ⟨_, _, _, _, _, _, hcap, _, _, _, _, hs8, _, _, _, hdf_lt, _⟩ := hok
  have hne1 : (ssk != 1) = true := by
    by_cases h1 : ssk = 1
    · subst h1; exact absurd hs8 (by decide)
    · simp [bne, h1]
  refine ⟨?_, ?_, hs8, hne1, hdf_lt⟩
  · by_cases heq : sdom = ddom
    · simp only [heq, ↓reduceDIte, w_2] at hcap; omega
    · simp only [heq, ↓reduceDIte, w_1] at hcap; omega
  · intro hne
    have hne' : ¬ (sdom = ddom) := by simpa [bne] using hne
    simp only [hne', ↓reduceDIte, w_1] at hcap; exact hcap

/-- W10c: Root 36 enforces client NET-ENDPOINT + ZONE-LOOPBACK, server NET-LISTEN|NET-TCP-SRV + zero TCP-SRV-FORBID,
    non-Vault/non-driver/non-Store endpoints, and in BOTH directions (dir=0 client->server, dir=1 server->client):
    snd_hwm <= 2 (never CLS-SECRET 3), cross-domain snd_hwm <= 1, snd_sinks & 8 = 8 (excluding Space-4 exact mask 1),
    receiver post-join dst_fhwm' < 2, and zero Vault/Store bits on both endpoints. -/
theorem W10c_loopback_never_leaks_secret_or_space4_sink
    (dir cd ch cz sd sh chwm cfhwm csk shwm sfhwm ssk evc dlen hfin dok tok anc lse : Int)
    (hdir : inFix61 dir) (hcd : inFix61 cd) (hch : inFix61 ch) (hcz : inFix61 cz)
    (hsd : inFix61 sd) (hsh : inFix61 sh)
    (hchwm : inFix61 chwm) (_hcfhwm : inFix61 cfhwm) (hcsk : inFix61 csk)
    (hshwm : inFix61 shwm) (_hsfhwm : inFix61 sfhwm) (hssk : inFix61 ssk)
    (hok : os_whole_access_os_wc_tcp_srv_loopback_ok_typed
             dir cd ch cz sd sh chwm cfhwm csk shwm sfhwm ssk evc dlen hfin dok tok anc lse = true) :
    (dir = 0 \/ dir = 1) /\
    cd != 18 /\ cd != 19 /\ (cd < 33 \/ cd > 48) /\ (cd < 64 \/ cd > 99) /\
    sd != 18 /\ sd != 19 /\ (sd < 33 \/ sd > 48) /\ (sd < 64 \/ sd > 99) /\
    aFxAndInt ch 8 = 8 /\ aFxAndInt cz 1 = 1 /\ aFxAndInt ch 182452224 = 0 /\
    aFxAndInt sh 16777232 = 16777232 /\ aFxAndInt sh 251592224 = 0 /\
    aFxAndInt sh 182452224 = 0 /\
    (dir = 0 -> chwm <= 2 /\ (cd != sd -> chwm <= 1) /\ aFxAndInt csk 8 = 8 /\ csk != 1 /\
      aFxAndInt (aFxShrInt (os_access_os_acc_hwm_recv_typed shwm sfhwm ssk chwm cfhwm csk cd sd) 4) 15 < 2) /\
    (dir = 1 -> shwm <= 2 /\ (sd != cd -> shwm <= 1) /\ aFxAndInt ssk 8 = 8 /\ ssk != 1 /\
      aFxAndInt (aFxShrInt (os_access_os_acc_hwm_recv_typed chwm cfhwm csk shwm sfhwm ssk sd cd) 4) 15 < 2) := by
  unfold os_whole_access_os_wc_tcp_srv_loopback_ok_typed at hok
  simp only [dite_f, dite_t, Bool.or_eq_true, decide_eq_true_eq, wrap hdir, wrap hcd, wrap hch, wrap hcz,
             wrap hsd, wrap hsh, wrap_and, w_0, w_1, w_7, w_8, w_16777232, w_182452224, w_251592224] at hok
  obtain ⟨hd01, hcdom, hsdom, _, hcep, _, _, hcz1, hcforb, hshv, hsreq, hsforb, _, hjoin⟩ := hok
  have hdc := nonpriv_dom_elim hcd hcdom
  have hds := nonpriv_dom_elim hsd hsdom
  have hshr := held_v3_valid_elim hsh hshv
  have hsh_vlt_store : aFxAndInt sh 182452224 = 0 :=
    and_submask_zero hshr.1 hshr.2 (by omega) (by omega) (by omega) (by omega) (by decide) hsforb
  have hdir0 : dir = 0 -> chwm <= 2 /\ (cd != sd -> chwm <= 1) /\ aFxAndInt csk 8 = 8 /\ csk != 1 /\
      aFxAndInt (aFxShrInt (os_access_os_acc_hwm_recv_typed shwm sfhwm ssk chwm cfhwm csk cd sd) 4) 15 < 2 := by
    intro h0
    subst h0
    simp only [↓reduceDIte] at hjoin
    exact loopback_join_elim hchwm hcsk hcd hsd hjoin
  have hdir1 : dir = 1 -> shwm <= 2 /\ (sd != cd -> shwm <= 1) /\ aFxAndInt ssk 8 = 8 /\ ssk != 1 /\
      aFxAndInt (aFxShrInt (os_access_os_acc_hwm_recv_typed chwm cfhwm csk shwm sfhwm ssk sd cd) 4) 15 < 2 := by
    intro h1
    subst h1
    simp only [show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte] at hjoin
    exact loopback_join_elim hshwm hssk hsd hcd hjoin
  exact ⟨hd01, hdc.2.2.1, hdc.2.2.2.1, hdc.2.2.2.2.1, hdc.2.2.2.2.2,
         hds.2.2.1, hds.2.2.2.1, hds.2.2.2.2.1, hds.2.2.2.2.2,
         hcep, hcz1, hcforb, hsreq, hsforb, hsh_vlt_store, hdir0, hdir1⟩

/-- W10d: Root 35 TX (4) and RX-PUB (5) immediately deny whenever quarantined=1 or cap_live/anc_alive/lease_ok/ifc_ep_match=0. -/
theorem W10d_tcp_srv_quarantine_or_revoke_cuts_tx_rx
    (op ie cd held cok fm rfb bz pz st cl aa lo ifc q : Int)
    (hop : op = 4 \/ op = 5)
    (hcl : inFix61 cl) (haa : inFix61 aa) (hlo : inFix61 lo) (hifc : inFix61 ifc) (hq : inFix61 q)
    (hcut : q = 1 \/ cl = 0 \/ aa = 0 \/ lo = 0 \/ ifc = 0) :
    os_whole_access_os_wc_tcp_srv_op_ok_typed op ie cd held cok fm rfb bz pz st cl aa lo ifc q = false := by
  by_cases h : os_whole_access_os_wc_tcp_srv_op_ok_typed op ie cd held cok fm rfb bz pz st cl aa lo ifc q = true
  · exfalso
    unfold os_whole_access_os_wc_tcp_srv_op_ok_typed at h
    rcases hop with rfl | rfl
    · simp only [dite_f, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, w_1, w_2, w_3, w_4] at h
      have hphase := h.2.2.2.2.2.2.2.2.2.2.2
      simp only [dite_f, Bool.or_eq_true, decide_eq_true_eq,
                 show ¬ ((4 : Int) = 1) by omega, show ¬ ((4 : Int) = 2) by omega,
                 show ¬ ((4 : Int) = 3) by omega, ↓reduceDIte] at hphase
      have htx := hphase.2.2
      unfold os_net_tcp_srv_access_os_net_tcp_srv_tx_ok_typed at htx
      simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap hcl, wrap haa, wrap hlo, wrap hifc, wrap hq, w_0, w_1] at htx
      rcases hcut with rfl | rfl | rfl | rfl | rfl <;> omega
    · simp only [dite_f, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, w_1, w_2, w_3, w_4, w_5] at h
      have hphase := h.2.2.2.2.2.2.2.2.2.2.2
      simp only [dite_f, Bool.or_eq_true, decide_eq_true_eq,
                 show ¬ ((5 : Int) = 1) by omega, show ¬ ((5 : Int) = 2) by omega,
                 show ¬ ((5 : Int) = 3) by omega, show ¬ ((5 : Int) = 4) by omega, ↓reduceDIte] at hphase
      have hrx := hphase.2.2
      unfold os_net_tcp_srv_access_os_net_tcp_srv_rx_pub_ok_typed at hrx
      simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap hcl, wrap haa, wrap hlo, wrap hifc, wrap hq, w_0, w_1] at hrx
      rcases hcut with rfl | rfl | rfl | rfl | rfl <;> omega
  · cases hval : os_whole_access_os_wc_tcp_srv_op_ok_typed op ie cd held cok fm rfb bz pz st cl aa lo ifc q
    · rfl
    · exact absurd hval h

/- ===========================================================================
   Section 4: W11 -- AlienKey V2 Portability, HW UV=1 & AOSVLTSYNC1 Transit
   =========================================================================== -/

/-- W11a: Root 37 enforces vault_v2_enabled = 1, caller_dom = 19, zero VLT-UI-FORBID bits,
    enc_only = 1 on EXPORT, all_del_zero = 1 on IMPORT & RESTORE, and vstate = 0 /\ store_abs = 1 on GENESIS_ABSENT restore. -/
theorem W11a_portability_no_plaintext_export_no_delegable
    (op v2e tier tpm wasm cd cu held b lb ds vs le lle qs fro
     rmode sabs npl inb p0 p1 p2 p3 p4 rc lc ores oq ac se ke adz
     rv ru rcd rtk ro ram rdm rbe rle rde rdec nm rexp : Int)
    (hop : inFix61 op) (hv2e : inFix61 v2e) (hcd : inFix61 cd) (hheld : inFix61 held)
    (hrm : inFix61 rmode) (hvs : inFix61 vs) (hsabs : inFix61 sabs)
    (hp0 : inFix61 p0) (hadz : inFix61 adz)
    (hok : os_whole_access_os_wc_vault_v2_portability_ok_typed
             op v2e tier tpm wasm cd cu held b lb ds vs le lle qs fro
             rmode sabs npl inb p0 p1 p2 p3 p4 rc lc ores oq ac se ke adz
             rv ru rcd rtk ro ram rdm rbe rle rde rdec nm rexp = true) :
    v2e = 1 /\ cd = 19 /\ aFxAndInt held 4194304 = 4194304 /\ aFxAndInt held 230686271 = 0 /\
    (op = 1 -> adz = 1) /\
    (op = 2 -> p0 = 1) /\
    (op = 3 -> adz = 1 /\ (rmode = 1 \/ (rmode = 2 /\ vs = 0 /\ sabs = 1))) := by
  unfold os_whole_access_os_wc_vault_v2_portability_ok_typed at hok
  simp only [dite_f, decide_eq_true_eq, wrap hop, wrap hv2e, wrap hcd, wrap hheld, wrap_and,
             w_0, w_1, w_2, w_3, w_19, w_4194304, w_230686271] at hok
  obtain ⟨hv1, _, hcd19, _, hreq, hforb, hphase⟩ := hok
  refine ⟨hv1, hcd19, hreq, hforb, ?_, ?_, ?_⟩
  · intro h1; subst h1
    simp only [↓reduceDIte, dite_f] at hphase
    have hi := hphase.2
    unfold os_vault_v2_access_os_vlt_v2_import_ok_typed at hi
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap hadz, w_1] at hi
    exact hi.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1
  · intro h2; subst h2
    simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, dite_f] at hphase
    have he := hphase.2
    unfold os_vault_v2_access_os_vlt_v2_export_ok_typed at he
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap hp0, w_1] at he
    exact he.2.2.2.1
  · intro h3; subst h3
    simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega,
               ↓reduceDIte, dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
               wrap hrm, wrap hvs, wrap hsabs, w_0, w_1, w_2] at hphase
    have hr := hphase.2
    unfold os_vault_v2_access_os_vlt_v2_restore_ok_typed at hr
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hadz, w_1] at hr
    refine ⟨?_, ?_⟩
    · repeat (rcases hr with ⟨_, hr⟩)
      all_goals omega
    · rcases hphase.1 with ⟨hrm1, _⟩ | ⟨hrm2, _, _, _, hvs0, _, _, hs1⟩
      · exact Or.inl hrm1
      · exact Or.inr ⟨hrm2, hvs0, hs1⟩

/-- W11b: Root 38 enforces vault_v2_enabled = 1, caller_dom = 19, anchor_boot = live_boot,
    anchor_ep = live_anchor_ep >= 1, anchor_mode in {1,2} on HW-UNLOCK (1),
    unlocked state /\ is_agent = 0 /\ uv_lep = live_lock_ep /\ now_mono - uv_ts <= 300000 on UV1-ADMIT (2),
    and unlocked state /\ uv_admitted = 1 /\ uv_lep = live_lock_ep /\ new_sc = old_sc + 1 on UV1-SIGN (3). -/
theorem W11b_hw_uv1_user_only_anchor_bound_monotonic_sc
    (ph v2e tier tpm wasm cd held am ab lb aep laep b ds vs le lle qs fro
     u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 u21 u22 u23 u24 u25 u26 u27 u28 : Int)
    (hph : inFix61 ph) (hv2e : inFix61 v2e) (hcd : inFix61 cd) (hheld : inFix61 held)
    (ham : inFix61 am) (hab : inFix61 ab) (hlb : inFix61 lb) (haep : inFix61 aep) (hlaep : inFix61 laep)
    (hvs : inFix61 vs) (hlle : inFix61 lle) (hu0 : inFix61 u0) (hu1 : inFix61 u1) (hu6 : inFix61 u6) (hu7 : inFix61 u7)
    (hu9 : inFix61 u9) (hu11 : inFix61 u11) (hu12 : inFix61 u12)
    (hok : os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed
             ph v2e tier tpm wasm cd held am ab lb aep laep b ds vs le lle qs fro
             u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 u21 u22 u23 u24 u25 u26 u27 u28 = true) :
    v2e = 1 /\ cd = 19 /\ aFxAndInt held 230686271 = 0 /\
    ab = lb /\ aep = laep /\ 1 <= laep /\
    (ph = 1 -> am = 1 \/ am = 2) /\
    (ph = 2 -> vs = 1 /\ u1 = 0 /\ u9 = lle /\ u11 <= u12 /\ u12 - u11 <= 300000) /\
    (ph = 3 -> vs = 1 /\ u0 = 1 /\ u1 = lle /\ u7 = u6 + 1) := by
  unfold os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed at hok
  simp only [dite_f, decide_eq_true_eq, wrap hph, wrap hv2e, wrap hcd, wrap hheld,
             wrap ham, wrap hab, wrap hlb, wrap haep, wrap hlaep, wrap_and,
             w_0, w_1, w_2, w_3, w_19, w_4194304, w_230686271] at hok
  obtain ⟨hv1, _, hcd19, _, _, hforb, _, habl, _, _, hlaep_ok, haepeq, hphase⟩ := hok
  have hle1 := ba_valid_id_elim hlaep hlaep_ok
  refine ⟨hv1, hcd19, hforb, habl, haepeq, hle1.1, ?_, ?_, ?_⟩
  · intro h1; subst h1
    simp only [↓reduceDIte, dite_f, dite_t, Bool.or_eq_true, decide_eq_true_eq, wrap ham, w_1, w_2] at hphase
    exact hphase.1
  · intro h2; subst h2
    simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, dite_f] at hphase
    have hun := hphase.1
    unfold os_vault_access_os_vlt_state_unlocked_ok_typed at hun
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hvs, w_1] at hun
    have ha := hphase.2
    unfold os_vault_v2_access_os_vlt_v2_passkey_uv1_admit_ok_typed at ha
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hu1, wrap hu9, wrap hlle, wrap hu11, wrap hu12,
               w_0, w_1, w_300000] at ha
    have h11_id := vlt2_valid_id_elim hu11 ha.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1
    have h12_id := vlt2_valid_id_elim hu12 ha.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1
    have hdiff_in : inFix61 (u12 - u11) := fix_of (by omega) (by omega)
    have hsub := sub_in hu12 hu11 hdiff_in
    have hdiff := ha.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1
    rw [hsub, wrap hdiff_in] at hdiff
    exact ⟨hun.2.2.2.1, ha.2.2.1, ha.2.2.2.2.2.2.2.2.2.2.2.2.1, ha.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.2.1, hdiff⟩
  · intro h3; subst h3
    simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega, ↓reduceDIte, dite_f,
               decide_eq_true_eq, wrap hu0, w_1] at hphase
    have hun := hphase.1
    unfold os_vault_access_os_vlt_state_unlocked_ok_typed at hun
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hvs, w_1] at hun
    have hs := hphase.2.2
    unfold os_vault_v2_access_os_vlt_v2_passkey_uv1_sign_ok_typed at hs
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hu1, wrap hlle, wrap hu6, wrap hu7, w_0, w_1, w_u32max] at hs
    have h6_lo := hs.2.2.2.2.2.2.2.2.2.1
    have h6_hi := hs.2.2.2.2.2.2.2.2.2.2.1
    have h6p1_in : inFix61 (u6 + 1) := fix_of (by omega) (by omega)
    have h1in : inFix61 (1 : Int) := fix_of (by omega) (by omega)
    have hadd := add_in hu6 h1in h6p1_in
    have heq := hs.2.2.2.2.2.2.2.2.2.2.2
    rw [hadd, wrap h6p1_in] at heq
    exact ⟨hun.2.2.2.1, hphase.2.1, hs.2.2.1, heq⟩

/-- W11c: Root 39 enforces vault_v2_enabled = 1 /\ vault_sync_enabled = 1, per-frame-kind vaultd/alien-key
    confinement, transit-dom isolation (transport bit held, zero Vault/Store bits, zero Space-4 cap, dom not in {18,19} U [64..99]),
    and AEAD+sig+app_del=0 on DATA-DELTA (1), sig+active+unrevoked on GROUP-CTRL-RECV (2), and parent_fin+oob+ep+1 on GROUP-OP-INIT (3). -/
theorem W11c_sync_transit_blind_to_net_and_wireless
    (fk v2e vse tier tpm wasm ad ah td th ts4 b lb ds vs le lle qs fro
     f0 f1 f2 f3 f4 f5 f6 f7 f8 f9 f10 f11 f12 f13 f14 f15 f16 f17 f18 f19 f20 f21 f22 : Int)
    (hfk : inFix61 fk) (hv2e : inFix61 v2e) (hvse : inFix61 vse) (had : inFix61 ad) (hah : inFix61 ah)
    (htd : inFix61 td) (hth : inFix61 th) (hts4 : inFix61 ts4)
    (hf0 : inFix61 f0) (hf1 : inFix61 f1) (hf2 : inFix61 f2) (hf3 : inFix61 f3) (hf4 : inFix61 f4) (hf18 : inFix61 f18)
    (hok : os_whole_access_os_wc_vault_v2_sync_transit_ok_typed
             fk v2e vse tier tpm wasm ad ah td th ts4 b lb ds vs le lle qs fro
             f0 f1 f2 f3 f4 f5 f6 f7 f8 f9 f10 f11 f12 f13 f14 f15 f16 f17 f18 f19 f20 f21 f22 = true) :
    v2e = 1 /\ vse = 1 /\
    (fk = 1 ->
      ad = 18 /\ aFxAndInt ah 228388920 = 0 /\
      td != 18 /\ td != 19 /\ (td < 64 \/ td > 99) /\
      aFxAndInt th 182452224 = 0 /\ ts4 = 0 /\ f0 = 1 /\ f3 = 1 /\ f18 = 0) /\
    (fk = 2 ->
      ad = 18 /\ aFxAndInt ah 228388920 = 0 /\
      td != 18 /\ td != 19 /\ (td < 64 \/ td > 99) /\
      aFxAndInt th 182452224 = 0 /\ ts4 = 0 /\ f0 = 1 /\ f1 = 1 /\ f2 = 0) /\
    (fk = 3 ->
      ad = 19 /\ aFxAndInt ah 230686271 = 0 /\ f1 = 1 /\ f2 = 1 /\ f4 = f3 + 1) := by
  unfold os_whole_access_os_wc_vault_v2_sync_transit_ok_typed at hok
  simp only [dite_f, dite_t, decide_eq_true_eq, Bool.not_eq_true', decide_eq_false_iff_not,
             wrap hfk, wrap hv2e, wrap hvse, wrap had, wrap hah, wrap htd, wrap hth, wrap hts4, wrap_and,
             w_0, w_1, w_2, w_3, w_18, w_19, w_64, w_99, w_262152, w_35651584, w_37748736,
             w_182452224, w_228388920, w_230686271] at hok
  obtain ⟨hv1, hs1, _, _, _, hphase⟩ := hok
  refine ⟨hv1, hs1, ?_, ?_, ?_⟩
  · intro h1; subst h1
    simp only [↓reduceDIte, dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, Bool.not_eq_true',
               decide_eq_true_eq, decide_eq_false_iff_not,
               wrap had, wrap hah, wrap htd, wrap hth, wrap hts4, wrap_and,
               w_0, w_18, w_19, w_64, w_99, w_262152, w_35651584, w_182452224, w_228388920] at hphase
    obtain ⟨had18, _, hforb, ⟨_, ht18, ht19, ht64, _, _, htf, hts40⟩, hwire⟩ := hphase
    unfold os_vault_v2_access_os_vlt_v2_sync_wire_admit_ok_typed at hwire
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hf0, wrap hf3, wrap hf18, w_0, w_1] at hwire
    have h18b : (td != 18) = true := by simp [bne, ht18]
    have h19b : (td != 19) = true := by simp [bne, ht19]
    refine ⟨had18, hforb, h18b, h19b, ht64, htf, hts40, ?_, ?_, ?_⟩ <;> (
      repeat (rcases hwire with ⟨_, hwire⟩)
      all_goals omega)
  · intro h2; subst h2
    simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true,
               Bool.not_eq_true', decide_eq_true_eq, decide_eq_false_iff_not,
               wrap had, wrap hah, wrap htd, wrap hth, wrap hts4, wrap_and,
               w_0, w_18, w_19, w_64, w_99, w_262152, w_35651584, w_182452224, w_228388920] at hphase
    obtain ⟨had18, _, hforb, ⟨_, ht18, ht19, ht64, _, _, htf, hts40⟩, hctrl⟩ := hphase
    unfold os_vault_v2_access_os_vlt_v2_group_ctrl_recv_ok_typed at hctrl
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hf0, wrap hf1, wrap hf2, w_0, w_1] at hctrl
    have h18b : (td != 18) = true := by simp [bne, ht18]
    have h19b : (td != 19) = true := by simp [bne, ht19]
    exact ⟨had18, hforb, h18b, h19b, ht64, htf, hts40, hctrl.2.1, hctrl.2.2.1, hctrl.2.2.2.1⟩
  · intro h3; subst h3
    simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega,
               ↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap had, wrap hah, wrap_and,
               w_0, w_19, w_37748736, w_230686271] at hphase
    obtain ⟨had19, _, hforb, hgop⟩ := hphase
    unfold os_vault_v2_access_os_vlt_v2_group_op_ok_typed at hgop
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hf1, wrap hf2, wrap hf3, wrap hf4, w_0, w_1, w_max_id] at hgop
    have hf3_lo := hgop.2.2.2.2.2.1
    have hf3_hi := hgop.2.2.2.2.2.2.1
    have hf3p1_in : inFix61 (f3 + 1) := fix_of (by omega) (by omega)
    have h1in : inFix61 (1 : Int) := fix_of (by omega) (by omega)
    have hadd := add_in hf3 h1in hf3p1_in
    have hne := hgop.2.2.2.2.2.2.2.1
    rw [hadd, wrap hf3p1_in] at hne
    exact ⟨had19, hforb, hgop.2.2.2.1, hgop.2.2.2.2.1, hne⟩

/-- W11d: At equal (ms, cnt), TOMBSTONE (op = 2) strictly dominates UPSERT (op = 1) in BOTH argument orders. -/
theorem W11d_sync_tombstone_dominates_equal_clock
    (ms cnt adhi adlo adig bdhi bdlo bdig : Int) (hms : inFix61 ms) (hcnt : inFix61 cnt) :
    os_vault_v2_access_os_vlt_v2_sync_merge_pick_typed ms cnt 2 adhi adlo adig ms cnt 1 bdhi bdlo bdig = 1 /\
    os_vault_v2_access_os_vlt_v2_sync_merge_pick_typed ms cnt 1 bdhi bdlo bdig ms cnt 2 adhi adlo adig = 0 := by
  constructor <;> (
    unfold os_vault_v2_access_os_vlt_v2_sync_merge_pick_typed
    simp only [wrap hms, wrap hcnt, w_1, w_2, gt_iff_lt,
               show ¬ (ms < ms) by omega, show ¬ (cnt < cnt) by omega,
               show (1 : Int) < 2 by omega, show ¬ ((2 : Int) < 1) by omega, ↓reduceDIte])

/-- W11e: Vault V2 actors admitted by Root 37, Root 38, or Root 39 NEVER hold UI-CLIPBOARD (2^26) or UI-STORE-APP (2^27). -/
theorem W11e_vault_v2_disjoint_from_clipboard_and_store
    (h : Int) (hh : inFix61 h)
    (hadmit :
      (exists op v2e tier tpm wasm cd cu b lb ds vs le lle qs fro rmode sabs npl inb p0 p1 p2 p3 p4 rc lc ores oq ac se ke adz rv ru rcd rtk ro ram rdm rbe rle rde rdec nm rexp,
        os_whole_access_os_wc_vault_v2_portability_ok_typed op v2e tier tpm wasm cd cu h b lb ds vs le lle qs fro rmode sabs npl inb p0 p1 p2 p3 p4 rc lc ores oq ac se ke adz rv ru rcd rtk ro ram rdm rbe rle rde rdec nm rexp = true) \/
      (exists ph v2e tier tpm wasm cd am ab lb aep laep b ds vs le lle qs fro u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 u21 u22 u23 u24 u25 u26 u27 u28,
        os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed ph v2e tier tpm wasm cd h am ab lb aep laep b ds vs le lle qs fro u0 u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12 u13 u14 u15 u16 u17 u18 u19 u20 u21 u22 u23 u24 u25 u26 u27 u28 = true) \/
      (exists fk v2e vse tier tpm wasm ad td th ts4 b lb ds vs le lle qs fro f0 f1 f2 f3 f4 f5 f6 f7 f8 f9 f10 f11 f12 f13 f14 f15 f16 f17 f18 f19 f20 f21 f22,
        os_whole_access_os_wc_vault_v2_sync_transit_ok_typed fk v2e vse tier tpm wasm ad h td th ts4 b lb ds vs le lle qs fro f0 f1 f2 f3 f4 f5 f6 f7 f8 f9 f10 f11 f12 f13 f14 f15 f16 f17 f18 f19 f20 f21 f22 = true)) :
    aFxAndInt h 201326592 = 0 := by
  rcases hadmit with h37 | h38 | h39
  · rcases h37 with ⟨op, v2e, tier, tpm, wasm, cd, cu, b, lb, ds, vs, le, lle, qs, fro, rmode, sabs, npl, inb, p0, p1, p2, p3, p4, rc, lc, ores, oq, ac, se, ke, adz, rv, ru, rcd, rtk, ro, ram, rdm, rbe, rle, rde, rdec, nm, rexp, hok⟩
    unfold os_whole_access_os_wc_vault_v2_portability_ok_typed at hok
    simp only [dite_f, decide_eq_true_eq, wrap hh, wrap_and, w_0, w_230686271] at hok
    have hr := held_v3_valid_elim hh hok.2.2.2.1
    exact and_submask_zero hr.1 hr.2 (by omega) (by omega) (by omega) (by omega) (by decide) hok.2.2.2.2.2.1
  · rcases h38 with ⟨ph, v2e, tier, tpm, wasm, cd, am, ab, lb, aep, laep, b, ds, vs, le, lle, qs, fro, u0, u1, u2, u3, u4, u5, u6, u7, u8, u9, u10, u11, u12, u13, u14, u15, u16, u17, u18, u19, u20, u21, u22, u23, u24, u25, u26, u27, u28, hok⟩
    unfold os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed at hok
    simp only [dite_f, decide_eq_true_eq, wrap hh, wrap_and, w_0, w_230686271] at hok
    have hr := held_v3_valid_elim hh hok.2.2.2.1
    exact and_submask_zero hr.1 hr.2 (by omega) (by omega) (by omega) (by omega) (by decide) hok.2.2.2.2.2.1
  · rcases h39 with ⟨fk, v2e, vse, tier, tpm, wasm, ad, td, th, ts4, b, lb, ds, vs, le, lle, qs, fro, f0, f1, f2, f3, f4, f5, f6, f7, f8, f9, f10, f11, f12, f13, f14, f15, f16, f17, f18, f19, f20, f21, f22, hok⟩
    unfold os_whole_access_os_wc_vault_v2_sync_transit_ok_typed at hok
    simp only [dite_f, decide_eq_true_eq, wrap hh, wrap_and, w_0, w_228388920, w_230686271] at hok
    have hr := held_v3_valid_elim hh hok.2.2.2.2.1
    have hph := hok.2.2.2.2.2
    by_cases hf1 : aFxWrap fk = aFxWrap 1
    · simp only [hf1, ↓reduceDIte, dite_f, decide_eq_true_eq, wrap hh, wrap_and, w_0, w_228388920] at hph
      exact and_submask_zero hr.1 hr.2 (by omega) (by omega) (by omega) (by omega) (by decide) hph.2.2.1
    · by_cases hf2 : aFxWrap fk = aFxWrap 2
      · rw [hf2] at hph
        simp only [w_1, w_2, show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, dite_f, decide_eq_true_eq, wrap hh, wrap_and, w_0, w_228388920] at hph
        exact and_submask_zero hr.1 hr.2 (by omega) (by omega) (by omega) (by omega) (by decide) hph.2.2.1
      · by_cases hf3 : aFxWrap fk = aFxWrap 3
        · rw [hf3] at hph
          simp only [w_1, w_2, w_3, show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega,
                     ↓reduceDIte, dite_f, decide_eq_true_eq, wrap hh, wrap_and, w_0, w_230686271] at hph
          exact and_submask_zero hr.1 hr.2 (by omega) (by omega) (by omega) (by omega) (by decide) hph.2.2.1
        · simp only [hf1, hf2, hf3, ↓reduceDIte] at hph; exact absurd hph (by decide)

/- ===========================================================================
   Section 5: W12 -- Desktop V2 Clipboard, TC-STORE, MediaSlotState & V3 Revocation
   =========================================================================== -/

private theorem clip_elig_wrap_elim {h d : Int}
    (hok : os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed h d = true) :
    aFxWrap d = 3 \/ aFxWrap d = 4 \/ aFxWrap d = 5 \/ aFxWrap d = 6 := by
  unfold os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed at hok
  simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, w_3, w_4, w_5, w_6] at hok
  rcases hok.2 with ((h3 | h4) | h5) | h6
  · exact Or.inl h3
  · exact Or.inr (Or.inl h4)
  · exact Or.inr (Or.inr (Or.inl h5))
  · exact Or.inr (Or.inr (Or.inr h6))

private theorem clip_elig_elim {h d : Int} (hd : inFix61 d)
    (hok : os_ui_v2_sm_os_ui_v2_clip_eligible_dom_p_typed h d = true) :
    d = 3 \/ d = 4 \/ d = 5 \/ d = 6 := by
  have hw := clip_elig_wrap_elim hok
  rw [wrap hd] at hw
  exact hw

/-- W12a: Root 40 confines subject apps strictly to {3,4,5,6} (excluding vaultd 18, alien-key 19, TC-STORE 64..99, drivers),
    forbids CLIP-FORBID bits on all 3 ops, enforces src_hwm < 3 /\ src_fhwm < 2 on WRITE (1) and consented READ (3, mode=1),
    and enforces tcb_initiated = 1 /\ secure_mode = 1 with both src/dst in {3,4,5,6} on TCB-GRANT-MINT (2). -/
theorem W12a_clipboard_builtin_only_tcb_mint_confined
    (op ad ah sh unl sm fro q
     c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15 c16 c17 c18 c19
     c20 c21 c22 c23 c24 c25 c26 c27 c28 c29 c30 c31 c32 c33 c34 : Int)
    (hop : inFix61 op) (had : inFix61 ad) (hah : inFix61 ah) (hsm : inFix61 sm)
    (hc0 : inFix61 c0) (hc1 : inFix61 c1) (hc5 : inFix61 c5) (hc8 : inFix61 c8) (hc9 : inFix61 c9)
    (hc13 : inFix61 c13) (hc29 : inFix61 c29) (hc30 : inFix61 c30)
    (hok : os_whole_access_os_wc_ui_v2_clipboard_ok_typed
             op ad ah sh unl sm fro q
             c0 c1 c2 c3 c4 c5 c6 c7 c8 c9 c10 c11 c12 c13 c14 c15 c16 c17 c18 c19
             c20 c21 c22 c23 c24 c25 c26 c27 c28 c29 c30 c31 c32 c33 c34 = true) :
    aFxAndInt ah 67108864 = 67108864 /\ aFxAndInt ah 201256992 = 0 /\
    (op = 1 -> ad = c1 /\ (ad = 3 \/ ad = 4 \/ ad = 5 \/ ad = 6) /\ c8 < 3 /\ c9 < 2) /\
    (op = 2 -> c0 = 1 /\ sm = 1 /\ (c9 = 3 \/ c9 = 4 \/ c9 = 5 \/ c9 = 6) /\
               ad = c13 /\ (ad = 3 \/ ad = 4 \/ ad = 5 \/ ad = 6)) /\
    (op = 3 -> ad = c1 /\ (ad = 3 \/ ad = 4 \/ ad = 5 \/ ad = 6) /\
               (c5 = 1 -> c29 < 3 /\ c30 < 2)) := by
  unfold os_whole_access_os_wc_ui_v2_clipboard_ok_typed at hok
  simp only [dite_f, decide_eq_true_eq, wrap hop, wrap had, wrap hah, wrap_and,
             w_0, w_1, w_2, w_3, w_67108864, w_201256992] at hok
  obtain ⟨_, hreq, hforb, hphase⟩ := hok
  refine ⟨hreq, hforb, ?_, ?_, ?_⟩
  · intro h1; subst h1
    simp only [↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap had, wrap hc1] at hphase
    obtain ⟨heq, hw⟩ := hphase
    unfold os_ui_v2_sm_os_ui_v2_clip_write_ok_typed at hw
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hc8, wrap hc9, w_2, w_3] at hw
    have hel := clip_elig_elim hc1 hw.2.2.2.2.1
    rw [heq]
    refine ⟨rfl, hel, ?_, ?_⟩ <;> (repeat (rcases hw with ⟨_, hw⟩); all_goals omega)
  · intro h2; subst h2
    simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap had, wrap hc13] at hphase
    obtain ⟨heq, _, _, _, hm⟩ := hphase
    unfold os_ui_v2_sm_os_ui_v2_clip_grant_mint_ok_typed at hm
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hsm, wrap hc0, wrap hc9, wrap hc13, w_1] at hm
    obtain ⟨_, hsm1, _, _, hc0_1, _, _, _, _, _, _, _, _, hsel_p, hseq, _, _, _, hdel_p, hdeq, _⟩ := hm
    have hsel : c9 = 3 \/ c9 = 4 \/ c9 = 5 \/ c9 = 6 := by
      have hw := clip_elig_wrap_elim hsel_p
      rw [hseq] at hw; exact hw
    have hdel : c13 = 3 \/ c13 = 4 \/ c13 = 5 \/ c13 = 6 := by
      have hw := clip_elig_wrap_elim hdel_p
      rw [hdeq] at hw; exact hw
    rw [heq]
    exact ⟨hc0_1, hsm1, hsel, rfl, hdel⟩
  · intro h3; subst h3
    simp only [show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega,
               ↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq, wrap had, wrap hc1] at hphase
    obtain ⟨heq, hr⟩ := hphase
    unfold os_ui_v2_sm_os_ui_v2_clip_read_ok_typed at hr
    simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hc5, w_0, w_1] at hr
    have hel := clip_elig_elim hc1 hr.2.2.2.2.1
    refine ⟨heq, by rw [heq]; exact hel, ?_⟩
    intro hm1
    have hrm := hr.2.2.2.2.2.2.2.2.2.2
    rw [hm1] at hrm
    simp only [show ¬ ((1 : Int) = 0) by omega, ↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc,
               wrap hc29, wrap hc30, w_2, w_3] at hrm
    refine ⟨?_, ?_⟩ <;> (repeat (rcases hrm with ⟨_, hrm⟩); all_goals omega)

/-- W12b: Root 41 enforces installed_held_v3 has UI-STORE-APP and ZERO STORE-FORBID bits on both phases,
    reserved_dom in 64..99, dom_sinks_cap = 2, zero FS/Net/IPC/KS/Res/Media, and app_svn >= app_floor on CEILING (1),
    and staged_dom = receipt_dom in 64..99, root18_decide_ok = 1, and app_svn >= live_app_floor on COMMIT (2). -/
theorem W12b_store_app_zero_non_ui_authority
    (ph ih unl fro q ss
     s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 s16 s17 s18 s19
     s20 s21 s22 s23 s24 s25 s26 s27 s28 s29 s30 s31 s32 : Int)
    (hph : inFix61 ph) (hih : inFix61 ih)
    (hs0 : inFix61 s0) (hs5 : inFix61 s5) (hs6 : inFix61 s6) (hs10 : inFix61 s10) (hs11 : inFix61 s11)
    (hs14 : inFix61 s14) (hs19 : inFix61 s19) (hs20 : inFix61 s20) (hs21 : inFix61 s21)
    (hs22 : inFix61 s22) (hs23 : inFix61 s23) (hs26 : inFix61 s26) (hs27 : inFix61 s27)
    (hok : os_whole_access_os_wc_ui_v2_store_install_ok_typed
             ph ih unl fro q ss
             s0 s1 s2 s3 s4 s5 s6 s7 s8 s9 s10 s11 s12 s13 s14 s15 s16 s17 s18 s19
             s20 s21 s22 s23 s24 s25 s26 s27 s28 s29 s30 s31 s32 = true) :
    aFxAndInt ih 134217728 = 134217728 /\ aFxAndInt ih 134217279 = 0 /\
    (ph = 1 -> 64 <= s27 /\ s27 <= 99 /\ s26 = 2 /\ s14 = 0 /\
               s19 = 0 /\ s20 = 0 /\ s21 = 0 /\ s22 = 0 /\ s23 = 0 /\ s10 >= s11) /\
    (ph = 2 -> s0 = 1 /\ 64 <= s5 /\ s5 <= 99 /\ s5 = s6 /\ s11 >= s10) := by
  unfold os_whole_access_os_wc_ui_v2_store_install_ok_typed at hok
  simp only [dite_f, decide_eq_true_eq, wrap hph, wrap hih, wrap_and,
             w_0, w_1, w_2, w_134217279, w_134217728] at hok
  obtain ⟨_, hreq, hforb, hphase⟩ := hok
  refine ⟨hreq, hforb, ?_, ?_⟩
  · intro h1; subst h1
    simp only [↓reduceDIte] at hphase
    unfold os_ui_v2_sm_os_ui_v2_install_ceiling_ok_typed os_ui_v2_sm_v2_in_p_typed at hphase
    simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, and_assoc,
               wrap hs10, wrap hs11, wrap hs14, wrap hs19, wrap hs20, wrap hs21, wrap hs22, wrap hs23, wrap hs26, wrap hs27,
               w_0, w_1, w_2, w_64, w_99] at hphase
    repeat (rcases hphase with ⟨_, hphase⟩)
    all_goals omega
  · intro h2; subst h2
    simp only [show ¬ ((2 : Int) = 1) by omega, ↓reduceDIte] at hphase
    unfold os_ui_v2_sm_os_ui_v2_install_commit_ok_typed os_ui_v2_sm_v2_in_p_typed at hphase
    simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, and_assoc,
               wrap hs0, wrap hs5, wrap hs6, wrap hs10, wrap hs11,
               w_1, w_64, w_99] at hphase
    repeat (rcases hphase with ⟨_, hphase⟩)
    all_goals omega

/-- W12c: Root 42 phases 1..3 require media_slots_enabled = 1, unlocked = 1, framed_ro = 0, quarantined = 0,
    exact device-class capability bit binding (3 -> 512 CAMERA, 4 -> 1024 MIC; speaker-only 2048 fails),
    and indicator_on = 1 on PENDING/ACTIVE; while RETIRE-COMPLETE (4) remains permitted under lock/quarantine/disable. -/
theorem W12c_media_slot_cutoff_and_retire_permitted
    (ph mse held ind unl fro q ss rep lep
     m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18 : Int)
    (hph : ph = 1 \/ ph = 2 \/ ph = 3)
    (hmse : inFix61 mse) (hheld : inFix61 held) (hind : inFix61 ind)
    (hunl : inFix61 unl) (hfro : inFix61 fro) (hq : inFix61 q) (hm5 : inFix61 m5)
    (hok : os_whole_access_os_wc_ui_v2_media_slot_ok_typed
             ph mse held ind unl fro q ss rep lep
             m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18 = true) :
    mse = 1 /\ unl = 1 /\ fro = 0 /\ q = 0 /\
    aFxAndInt held 174063616 = 0 /\
    ((m5 = 3 /\ aFxAndInt held 512 = 512) \/ (m5 = 4 /\ aFxAndInt held 1024 = 1024)) /\
    ((ph = 2 \/ ph = 3) -> ind = 1) := by
  unfold os_whole_access_os_wc_ui_v2_media_slot_ok_typed os_whole_access_os_wc_v3_media_sensor_bit_typed at hok
  rcases hph with rfl | rfl | rfl <;> (
    simp only [dite_f, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq,
               show ¬ ((2 : Int) = 1) by omega, show ¬ ((3 : Int) = 1) by omega, show ¬ ((3 : Int) = 2) by omega,
               ↓reduceDIte, wrap hmse, wrap hheld, wrap hind, wrap hm5, wrap_and,
               w_0, w_1, w_2, w_3, w_4, w_512, w_1024, w_174063616] at hok
    obtain ⟨_, hforb, hrest⟩ := hok
    split at hrest
    · rename_i h3
      simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, w_0, w_1, w_512] at hrest
      try (
        unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hrest
        simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hunl, wrap hfro, wrap hq, w_0, w_1] at hrest
        obtain ⟨hmse1, _, hbit, hunl1, hfro0, hq0, _⟩ := hrest
        exact ⟨hmse1, hunl1, hfro0, hq0, hforb, Or.inl ⟨h3, hbit⟩, fun h => by rcases h with h | h <;> omega⟩)
      try (
        unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at hrest
        simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hunl, wrap hfro, wrap hq, w_0, w_1] at hrest
        obtain ⟨hmse1, _, hbit, hind1, hunl1, hfro0, hq0, _⟩ := hrest
        exact ⟨hmse1, hunl1, hfro0, hq0, hforb, Or.inl ⟨h3, hbit⟩, fun _ => hind1⟩)
      try (
        unfold os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed at hrest
        simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hunl, wrap hfro, wrap hq, w_0, w_1] at hrest
        obtain ⟨hmse1, _, hbit, hind1, hunl1, hfro0, hq0, _⟩ := hrest
        exact ⟨hmse1, hunl1, hfro0, hq0, hforb, Or.inl ⟨h3, hbit⟩, fun _ => hind1⟩)
    · split at hrest
      · rename_i h4
        simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, w_0, w_1, w_1024] at hrest
        try (
          unfold os_ui_v2_sm_os_ui_v2_hw_media_acquire_ok_typed at hrest
          simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hunl, wrap hfro, wrap hq, w_0, w_1] at hrest
          obtain ⟨hmse1, _, hbit, hunl1, hfro0, hq0, _⟩ := hrest
          exact ⟨hmse1, hunl1, hfro0, hq0, hforb, Or.inr ⟨h4, hbit⟩, fun h => by rcases h with h | h <;> omega⟩)
        try (
          unfold os_ui_v2_sm_os_ui_v2_hw_media_pending_ok_typed at hrest
          simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hunl, wrap hfro, wrap hq, w_0, w_1] at hrest
          obtain ⟨hmse1, _, hbit, hind1, hunl1, hfro0, hq0, _⟩ := hrest
          exact ⟨hmse1, hunl1, hfro0, hq0, hforb, Or.inr ⟨h4, hbit⟩, fun _ => hind1⟩)
        try (
          unfold os_ui_v2_sm_os_ui_v2_hw_media_active_ok_typed at hrest
          simp only [dite_f, Bool.and_eq_true, decide_eq_true_eq, and_assoc, wrap hunl, wrap hfro, wrap hq, w_0, w_1] at hrest
          obtain ⟨hmse1, _, hbit, hind1, hunl1, hfro0, hq0, _⟩ := hrest
          exact ⟨hmse1, hunl1, hfro0, hq0, hforb, Or.inr ⟨h4, hbit⟩, fun _ => hind1⟩)
      · simp only [dite_f, decide_eq_true_eq, w_0] at hrest
        omega)

theorem W12c_media_slot_cutoff_false
    (ph mse held ind unl fro q ss rep lep
     m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18 : Int)
    (hph : ph = 1 \/ ph = 2 \/ ph = 3)
    (hmse : inFix61 mse) (hheld : inFix61 held) (hind : inFix61 ind)
    (hunl : inFix61 unl) (hfro : inFix61 fro) (hq : inFix61 q) (hm5 : inFix61 m5)
    (hcut : mse = 0 \/ unl = 0 \/ fro = 1 \/ q = 1) :
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      ph mse held ind unl fro q ss rep lep
      m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18 = false := by
  by_cases h : os_whole_access_os_wc_ui_v2_media_slot_ok_typed
                 ph mse held ind unl fro q ss rep lep
                 m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18 = true
  · exfalso
    have hc := W12c_media_slot_cutoff_and_retire_permitted
                 ph mse held ind unl fro q ss rep lep
                 m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18
                 hph hmse hheld hind hunl hfro hq hm5 h
    rcases hcut with rfl | rfl | rfl | rfl <;> omega
  · cases hv : os_whole_access_os_wc_ui_v2_media_slot_ok_typed
                 ph mse held ind unl fro q ss rep lep
                 m0 m1 m2 m3 m4 m5 m6 m7 m8 m9 m10 m11 m12 m13 m14 m15 m16 m17 m18
    · rfl
    · exact absurd hv h

/-- W12d: Any valid V3 epoch advance (reboot with per-boot reset OR same-boot gen/participating-epoch advance)
    on ANY fixed subs_v3 (including partial masks 0..15) strictly revokes coherence at the recorded prior epochs. -/
theorem W12d_v3_epoch_advance_revokes_coherence
    (subs cd g1 b1 lb lg rv6 rsg rvs rae rus rum
     v6e1 sge1 vse1 aep1 usf1 ume1
     b2 g2 v6e2 sge2 vse2 aep2 usf2 ume2 : Int)
    (hsubs : inFix61 subs) (hcd : inFix61 cd)
    (hg1 : inFix61 g1) (hb1 : inFix61 b1) (hlb : inFix61 lb) (hlg : inFix61 lg)
    (hrv6 : inFix61 rv6) (hrsg : inFix61 rsg) (hrvs : inFix61 rvs) (hrae : inFix61 rae)
    (hrus : inFix61 rus) (hrum : inFix61 rum)
    (hv61 : inFix61 v6e1) (hsg1 : inFix61 sge1) (hvs1 : inFix61 vse1) (hae1 : inFix61 aep1)
    (hus1 : inFix61 usf1) (hum1 : inFix61 ume1)
    (hb2 : inFix61 b2) (hg2 : inFix61 g2) (hv62 : inFix61 v6e2) (hsg2 : inFix61 sge2)
    (hvs2 : inFix61 vse2) (hae2 : inFix61 aep2) (hus2 : inFix61 usf2) (hum2 : inFix61 ume2)
    (hcoh1 : os_whole_access_os_wc_v3_ext_coherent_p_typed
               subs cd g1 b1 lb lg rv6 rsg rvs rae rus rum
               v6e1 sge1 vse1 aep1 usf1 ume1 = true)
    (hrev : os_whole_access_os_wc_v3_ext_epoch_revokes_p_typed
              subs b1 g1 v6e1 sge1 vse1 aep1 usf1 ume1
              b2 g2 v6e2 sge2 vse2 aep2 usf2 ume2 = true) :
    os_whole_access_os_wc_v3_ext_coherent_p_typed
      subs cd g2 b2 lb lg rv6 rsg rvs rae rus rum
      v6e2 sge2 vse2 aep2 usf2 ume2 = false := by
  by_cases hcoh2 : os_whole_access_os_wc_v3_ext_coherent_p_typed
                     subs cd g2 b2 lb lg rv6 rsg rvs rae rus rum
                     v6e2 sge2 vse2 aep2 usf2 ume2 = true
  · exfalso
    unfold os_whole_access_os_wc_v3_ext_coherent_p_typed at hcoh1 hcoh2
    unfold os_whole_access_os_wc_v3_ext_epoch_revokes_p_typed at hrev
    simp only [dite_f, dite_t, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, and_assoc,
               wrap hsubs, wrap hcd, wrap hg1, wrap hb1, wrap hlb, wrap hlg,
               wrap hrv6, wrap hrsg, wrap hrvs, wrap hrae, wrap hrus, wrap hrum,
               wrap hv61, wrap hsg1, wrap hvs1, wrap hae1, wrap hus1, wrap hum1,
               wrap hb2, wrap hg2, wrap hv62, wrap hsg2, wrap hvs2, wrap hae2, wrap hus2, wrap hum2,
               wrap_and, w_0, w_1, w_2, w_4, w_8, w_15] at hcoh1 hcoh2 hrev
    obtain ⟨_, _, _, _, _, hlb1, hlg1, _, _, _, _, _, _, hv6c1, hsgc1, hvsc1, husc1⟩ := hcoh1
    obtain ⟨_, _, _, _, _, hlb2, hlg2, _, _, _, _, _, _, hv6c2, hsgc2, hvsc2, husc2⟩ := hcoh2
    obtain ⟨_, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, _, hbr⟩ := hrev
    rcases hbr with hboot | ⟨hb_eq, _, _, _, _, _, hstr⟩
    · omega
    · rcases hstr with (((hgen | ⟨hs1, hv6⟩) | ⟨hs2, hsg⟩) | ⟨hs4, hvsa⟩) | ⟨hs8, husm⟩
      · omega
      · simp only [hs1, ↓reduceDIte, decide_eq_true_eq] at hv6c1 hv6c2; omega
      · simp only [hs2, ↓reduceDIte, decide_eq_true_eq] at hsgc1 hsgc2; omega
      · simp only [hs4, ↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq] at hvsc1 hvsc2
        rcases hvsa with hv | ha <;> omega
      · simp only [hs8, ↓reduceDIte, dite_f, Bool.and_eq_true, decide_eq_true_eq] at husc1 husc2
        rcases husm with hu | hm <;> omega
  · cases hv : os_whole_access_os_wc_v3_ext_coherent_p_typed
                 subs cd g2 b2 lb lg rv6 rsg rvs rae rus rum
                 v6e2 sge2 vse2 aep2 usf2 ume2
    · rfl
    · exact absurd hv hcoh2

/- ===========================================================================
   Section 6: W12e -- Constructive Per-Branch Satisfiability, Disabled-Switch & Negative Witnesses
   =========================================================================== -/

theorem W12e_witness_r34_v6_tcp_ok_and_disabled :
    os_whole_access_os_wc_v6_wire_route_ok_typed
      1 5 8 6 6 64 0 0 8193 3512 0 0 0 0 0 1 8193 3512 0 0 0 0 0 2
      3 4 0 1500 1440 4 256 1 32 0 0 = true /\
    os_whole_access_os_wc_v6_wire_route_ok_typed
      0 5 8 6 6 64 0 0 8193 3512 0 0 0 0 0 1 8193 3512 0 0 0 0 0 2
      3 4 0 1500 1440 4 256 1 32 0 0 = false := by
  decide

theorem W12e_witness_r35_all_5_phases_and_v6_disabled :
    os_whole_access_os_wc_tcp_srv_op_ok_typed 1 1 5 16777232 1 3 2 2 0 0 8 0 0 0 0 = true /\
    os_whole_access_os_wc_tcp_srv_op_ok_typed 2 1 5 16777232 0 3 2 2 2 64 0 0 32 1 0 = true /\
    os_whole_access_os_wc_tcp_srv_op_ok_typed 3 1 5 16777232 1 3 2 2 1 1 1 100 30000 0 0 = true /\
    os_whole_access_os_wc_tcp_srv_op_ok_typed 4 1 5 16777232 0 3 2 2 1 3 1 1 1 1 0 = true /\
    os_whole_access_os_wc_tcp_srv_op_ok_typed 5 1 5 16777232 0 3 2 2 1 3 1 1 1 1 0 = true /\
    os_whole_access_os_wc_tcp_srv_op_ok_typed 1 0 5 16777232 1 3 2 2 0 0 8 0 0 0 0 = false /\
    os_whole_access_os_wc_tcp_srv_op_ok_typed 2 1 5 16777232 0 3 2 2 3 64 0 0 32 1 0 = false := by
  decide

theorem W12e_witness_r36_both_dirs_and_negatives :
    -- dir = 0 (client -> server) and dir = 1 (server -> client)
    os_whole_access_os_wc_tcp_srv_loopback_ok_typed 0 3 8 1 5 16777232 1 0 8 0 0 8 3 64 0 1 0 1 1 = true /\
    os_whole_access_os_wc_tcp_srv_loopback_ok_typed 1 3 8 1 5 16777232 0 0 8 1 0 8 3 64 0 1 0 1 1 = true /\
    -- Negative: client with held_v3 = 0 (no NET-ENDPOINT) and driver dom 40 both rejected
    os_whole_access_os_wc_tcp_srv_loopback_ok_typed 0 3 0 1 5 16777232 1 0 8 0 0 8 3 64 0 1 0 1 1 = false /\
    os_whole_access_os_wc_tcp_srv_loopback_ok_typed 0 40 8 1 5 16777232 1 0 8 0 0 8 3 64 0 1 0 1 1 = false := by
  decide

theorem W12e_witness_r37_all_3_ops_and_genesis_absent :
    -- IMPORT (1), EXPORT (2), RESTORE MERGE unlocked (3, rmode=1), RESTORE GENESIS_ABSENT (3, rmode=2), and disabled
    os_whole_access_os_wc_vault_v2_portability_ok_typed
      1 1 5 0 1 19 0 4194304 1 1 1 1 1 1 0 0 0 0 0 1024 0 0 0 0 0 0 0 0 0 1 0 1 1
      1 1 18 7 128 1 1 1 1 1 1 100 200 = true /\
    os_whole_access_os_wc_vault_v2_portability_ok_typed
      2 1 5 0 1 19 0 4194304 1 1 1 1 1 1 0 0 0 0 0 0 1 1 1 1 1 0 0 0 0 0 0 0 0
      1 1 18 7 256 1 1 1 1 1 1 100 200 = true /\
    os_whole_access_os_wc_vault_v2_portability_ok_typed
      3 1 5 0 1 19 0 4194304 1 1 1 1 1 1 0 0 1 0 16 1024 1 1 1 0 0 0 0 0 0 1 0 1 1
      1 1 18 7 1024 1 1 1 1 1 1 100 200 = true /\
    os_whole_access_os_wc_vault_v2_portability_ok_typed
      3 1 5 0 1 19 0 4194304 1 1 1 0 0 0 0 0 2 1 16 1024 1 1 1 0 0 0 0 0 0 1 0 1 1
      1 1 18 7 1024 1 1 1 1 1 1 100 200 = true /\
    os_whole_access_os_wc_vault_v2_portability_ok_typed
      1 0 5 0 1 19 0 4194304 1 1 1 1 1 1 0 0 0 0 0 1024 0 0 0 0 0 0 0 0 0 1 0 1 1
      1 1 18 7 128 1 1 1 1 1 1 100 200 = false := by
  decide

theorem W12e_witness_r38_all_3_uv_phases_and_anchor_modes :
    -- HW-UNLOCK (1, anchor_mode=2), UV1-ADMIT (2, anchor_mode=0), UV1-SIGN (3, anchor_mode=0), and HW-UNLOCK rejected at mode=0
    os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed
      1 1 5 0 1 19 4194304 2 1 1 5 5 1 1 0 0 0 0 0
      100 50 0 16 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 32 1 0 1 0 0 0 = true /\
    os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed
      2 1 5 0 1 19 4194304 0 1 1 1 1 1 1 1 7 7 0 0
      0 0 9 1 1 1 1 1 19 7 1 100 200 1 1 0 1 1 18 7 2048 1 1 1 1 1 1 200 300 = true /\
    os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed
      3 1 5 0 1 19 4194304 0 1 1 1 1 1 1 1 7 7 0 0
      1 7 100 200 1 1 0 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 = true /\
    os_whole_access_os_wc_vault_v2_hw_uv1_ok_typed
      1 1 5 0 1 19 4194304 0 1 1 1 1 1 1 0 0 0 0 0
      100 50 0 16 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 1 32 1 0 1 0 0 0 = false := by
  decide

theorem W12e_witness_r39_all_3_sync_kinds_and_disabled :
    -- DATA-DELTA (1), GROUP-CTRL-RECV (2), GROUP-OP-INIT (3), and sync disabled
    os_whole_access_os_wc_vault_v2_sync_transit_ok_typed
      1 1 1 5 0 1 18 35651585 17 8 0 1 1 1 1 1 1 0 0
      1 1 0 1 1 1 1 256 1 1 0 0 1 1 1000 1000 0 1 0 1 0 0 0 = true /\
    os_whole_access_os_wc_vault_v2_sync_transit_ok_typed
      2 1 1 5 0 1 18 35651585 17 8 0 1 1 1 1 1 1 0 0
      1 1 0 1 2 1 1 1 1 2 2 1 1 0 0 0 0 0 0 0 0 0 0 = true /\
    os_whole_access_os_wc_vault_v2_sync_transit_ok_typed
      3 1 1 5 0 1 19 37749184 0 0 0 1 1 1 1 1 1 0 0
      0 1 1 1 2 2 1 1 1 1 1 1 18 7 4096 1 1 1 1 1 1 100 200 = true /\
    os_whole_access_os_wc_vault_v2_sync_transit_ok_typed
      1 1 0 5 0 1 18 35651585 17 8 0 1 1 1 1 1 1 0 0
      1 1 0 1 1 1 1 256 1 1 0 0 1 1 1000 1000 0 1 0 1 0 0 0 = false := by
  decide

theorem W12e_witness_r40_all_3_clipboard_ops :
    -- WRITE (1), TCB-GRANT-MINT (2), READ consented (3, read_mode=1), and READ local-slot (3, read_mode=2)
    os_whole_access_os_wc_ui_v2_clipboard_ok_typed
      1 5 67108864 0 1 0 0 0
      3 5 1 5 1 1 64 1 1 0 6 6 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 = true /\
    os_whole_access_os_wc_ui_v2_clipboard_ok_typed
      2 5 67108864 67108864 1 1 0 0
      1 1 0 1 1 1 1 1 3 3 1 1 5 5 1 1 1 1 1 1 1 1 100 0 0 0 0 0 0 0 0 0 0 0 0 = true /\
    os_whole_access_os_wc_ui_v2_clipboard_ok_typed
      3 5 67108864 0 1 0 0 0
      3 5 1 5 1 1 0 0 0 1 3 1 1 0 1 1 1 3 5 1 1 1 1 1 1 1 100 5000 200 1 0 6 0 0 6 = true /\
    os_whole_access_os_wc_ui_v2_clipboard_ok_typed
      3 5 67108864 0 1 0 0 0
      3 5 1 5 1 0 1 5 1 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 = true := by
  decide

theorem W12e_witness_r41_both_store_phases :
    os_whole_access_os_wc_ui_v2_store_install_ok_typed
      1 134218176 1 0 0 1
      2 1 0 1 1 1 1 1 1 1 2 1 0 3 0 0 0 0 1 0 0 0 0 0 2 1048576 2 64 0 0 0 1 0 = true /\
    os_whole_access_os_wc_ui_v2_store_install_ok_typed
      2 134218176 1 0 0 2
      1 1 1 1 1 64 64 1 1 1 1 2 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 = true := by
  decide

theorem W12e_witness_r42_all_4_media_phases_and_speaker_denied :
    -- ACQUIRE (1, CAMERA=3), PENDING (2, MIC=4), ACTIVE (3, CAMERA=3),
    -- RETIRE-COMPLETE (4) while disabled + locked + quarantined, disabled-media denials (1..3), and SPEAKER-only denied
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      1 1 512 0 1 0 0 0 0 0
      1 1 1 1 3 3 1 1 1 1 1 1 1 1 1 1 100 200 1 = true /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      2 1 1024 1 1 0 0 1 1 1
      1 1 1 1 4 4 1 1 1 1 1 1 1 1 1 1 100 200 1 = true /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      3 1 512 1 1 0 0 2 1 1
      1 1 1 1 3 3 1 1 1 1 1 1 1 1 1 1 100 200 1 = true /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      4 0 512 0 0 1 1 3 0 0
      1 1 1 1 1 1 1 0 100 200 0 0 0 0 0 0 0 0 0 = true /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      1 0 512 0 1 0 0 0 0 0
      1 1 1 1 3 3 1 1 1 1 1 1 1 1 1 1 100 200 1 = false /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      2 0 1024 1 1 0 0 1 1 1
      1 1 1 1 4 4 1 1 1 1 1 1 1 1 1 1 100 200 1 = false /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      3 0 512 1 1 0 0 2 1 1
      1 1 1 1 3 3 1 1 1 1 1 1 1 1 1 1 100 200 1 = false /\
    os_whole_access_os_wc_ui_v2_media_slot_ok_typed
      1 1 2048 0 1 0 0 0 0 0
      1 1 1 1 3 3 1 1 1 1 1 1 1 1 1 1 100 200 1 = false := by
  decide

theorem W12e_witness_r43_r44_same_boot_reboot_reset_and_nonparticipant :
    -- Same-boot V3-only epoch advance (v6_ep 1 -> 2, subs = 1)
    os_whole_access_os_wc_v3_ext_coherent_p_typed 1 5 1 7 7 1 1 0 0 0 0 0 1 1 1 1 1 1 = true /\
    os_whole_access_os_wc_v3_ext_epoch_revokes_p_typed 1 7 1 1 1 1 1 1 1 7 1 2 1 1 1 1 1 = true /\
    -- Reboot with per-boot counter reset (boot 7 -> 8, per-boot 9 -> 1, persistent vlt_sync_ep 3 -> 3)
    os_whole_access_os_wc_v3_ext_epoch_revokes_p_typed 15 7 9 9 9 3 4 9 9 8 1 1 1 3 4 1 1 = true /\
    -- Negative: advancing non-participating epoch (v6_ep 1 -> 2 when subs = 2 TCP-SRV only) does NOT satisfy Root 44
    os_whole_access_os_wc_v3_ext_epoch_revokes_p_typed 2 7 1 1 1 1 1 1 1 7 1 2 1 1 1 1 1 = false := by
  decide

end OsWholeSystemSafetyV3
