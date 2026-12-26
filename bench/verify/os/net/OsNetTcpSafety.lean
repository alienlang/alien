-- @alien-proof: extracted
/-
  OsNetTcpSafety: universal Lean 4 safety theorems NT1..NT8 (including NT4-Active, NT4-Tombstone,
  and NT4-Total) for the zero-import AlienNet v2 native client TCP scalar decision kernel
  (lib/os/net_tcp_access.aln -> bench/verify/os/OsNetTcpExtracted.lean).
  Specification: docs/ALIEN-OS-NETWORKING-V2-DESIGN.md Section 2.5.
  Init-only Lean 4, zero sorry, zero axiom, zero native_decide, 100% #print axioms audited.
-/

import AlienPrelude
import OsNetTcpExtracted

open AlienPrelude
open OsNetTcpExtracted

namespace OsNetTcpSafety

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

private theorem aFxAddInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a + b)) :
    aFxAddInt a b = a + b := by
  unfold aFxAddInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem aFxSubInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a - b)) :
    aFxSubInt a b = a - b := by
  unfold aFxSubInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem aFxMulInt_of_inFix61 {a b : Int}
    (ha : inFix61 a) (hb : inFix61 b) (hab : inFix61 (a * b)) :
    aFxMulInt a b = a * b := by
  unfold aFxMulInt
  rw [aFxWrap_of_inFix61 ha, aFxWrap_of_inFix61 hb, aFxWrap_of_inFix61 hab]

private theorem dite_false_true {P : Prop} [Decidable P] {b : Bool} :
    ((if _ : P then b else false) = true) <-> (P /\ b = true) := by
  by_cases h : P <;> simp [h]

private theorem dite_true_true {P : Prop} [Decidable P] {b : Bool} :
    ((if _ : P then true else b) = true) <-> (P \/ b = true) := by
  by_cases h : P <;> simp [h]

private theorem wl (n : Nat) (h : n < 1152921504606846976) :
    aFxWrap (no_index (OfNat.ofNat n : Int)) = OfNat.ofNat n := by
  show aFxWrap (n : Int) = (n : Int)
  have h1 : Int.emod (n : Int) aFxModVal = n :=
    Int.emod_eq_of_lt (Int.natCast_nonneg n) (Int.ofNat_lt.mpr (Nat.lt_trans h (by decide)))
  unfold aFxWrap
  rw [h1]
  exact ite_eq_right_iff.mpr (fun hc => absurd (Int.ofNat_le.mp hc) (Nat.not_le.mpr h))

private theorem nat_and_u32_eq_mod (k : Nat) : k &&& 4294967295 = k % 4294967296 := by
  have h : (4294967295 : Nat) = 2 ^ 32 - 1 := rfl
  rw [h]
  exact Nat.and_two_pow_sub_one_eq_mod k 32

private theorem aFxAndInt_u32_eq_emod (a : Int) :
    aFxAndInt a 4294967295 = Int.emod a 4294967296 := by
  unfold aFxAndInt aFxModVal
  have hmask : (Int.emod (4294967295 : Int) 2305843009213693952).toNat = 4294967295 := rfl
  rw [hmask, nat_and_u32_eq_mod]
  have hnn : 0 <= Int.emod a 2305843009213693952 := Int.emod_nonneg a (by omega)
  have hlt : ((Int.emod a 2305843009213693952).toNat % 4294967296) < 4294967296 :=
    Nat.mod_lt _ (by omega)
  have hin : inFix61 (Int.ofNat ((Int.emod a 2305843009213693952).toNat % 4294967296)) := by
    unfold inFix61
    change -1152921504606846976 <= (((Int.emod a 2305843009213693952).toNat % 4294967296 : Nat) : Int) /\
           (((Int.emod a 2305843009213693952).toNat % 4294967296 : Nat) : Int) <= 1152921504606846975
    omega
  rw [aFxWrap_of_inFix61 hin]
  have hof : Int.ofNat ((Int.emod a 2305843009213693952).toNat % 4294967296) =
      Int.emod (((Int.emod a 2305843009213693952).toNat : Nat) : Int) 4294967296 := rfl
  rw [hof, Int.toNat_of_nonneg hnn]
  have hdvd : (4294967296 : Int) ∣ (2305843009213693952 : Int) := ⟨536870912, rfl⟩
  exact Int.emod_emod_of_dvd a hdvd

private theorem u32_eq_emod (a : Int) :
    os_net_tcp_access_os_net_tcp_u32_typed a = a % 4294967296 :=
  aFxAndInt_u32_eq_emod a

private theorem u32_inFix61 (a : Int) : inFix61 (os_net_tcp_access_os_net_tcp_u32_typed a) := by
  rw [u32_eq_emod]
  unfold inFix61; omega

private theorem seq_diff_eq_emod {a b : Int} (ha : inFix61 a) (hb : inFix61 b)
    (hsub : inFix61 (b - a)) :
    os_net_tcp_access_os_net_tcp_seq_diff_typed a b = (b - a) % 4294967296 := by
  simp only [os_net_tcp_access_os_net_tcp_seq_diff_typed]
  rw [aFxSubInt_of_inFix61 hb ha hsub, aFxAndInt_u32_eq_emod]
  rfl

private theorem seq_diff_range (a b : Int) :
    0 <= os_net_tcp_access_os_net_tcp_seq_diff_typed a b /\
    os_net_tcp_access_os_net_tcp_seq_diff_typed a b <= 4294967295 := by
  simp only [os_net_tcp_access_os_net_tcp_seq_diff_typed]
  rw [aFxAndInt_u32_eq_emod]
  change 0 <= aFxSubInt b a % 4294967296 /\ aFxSubInt b a % 4294967296 <= 4294967295
  omega

private theorem seq_le_refl (a : Int) (ha : inFix61 a) :
    os_net_tcp_access_os_net_tcp_seq_le_typed a a = true := by
  simp only [os_net_tcp_access_os_net_tcp_seq_le_typed]
  rw [seq_diff_eq_emod ha ha (by unfold inFix61; omega), Int.sub_self]
  decide

private theorem seq_lt_imp_le (a b : Int) :
    os_net_tcp_access_os_net_tcp_seq_lt_typed a b = true ->
    os_net_tcp_access_os_net_tcp_seq_le_typed a b = true := by
  simp only [os_net_tcp_access_os_net_tcp_seq_lt_typed, os_net_tcp_access_os_net_tcp_seq_le_typed,
    Bool.and_eq_true, decide_eq_true_eq]
  exact And.right

private theorem wadd {a b : Int} (h : inFix61 (aFxWrap a + aFxWrap b)) :
    aFxWrap (aFxAddInt a b) = aFxWrap a + aFxWrap b := by
  unfold aFxAddInt
  rw [aFxWrap_of_inFix61 h, aFxWrap_of_inFix61 h]

private theorem dite_bounds {P : Prop} [Decidable P] {a b lo hi : Int}
    (ha : lo <= a /\ a <= hi) (hb : lo <= b /\ b <= hi) :
    lo <= (if _ : P then a else b) /\ (if _ : P then a else b) <= hi := by
  by_cases h : P <;> simp [h, ha, hb]

private theorem state_step_bounds (state ev sub : Int) :
    0 <= os_net_tcp_access_os_net_tcp_state_step_typed state ev sub /\
    os_net_tcp_access_os_net_tcp_state_step_typed state ev sub <= 8 := by
  unfold os_net_tcp_access_os_net_tcp_state_step_typed
  repeat (first | apply dite_bounds | exact ⟨by omega, by omega⟩)

-- ---------------------------------------------------------------------------
-- NT1: Valid Client-Only Transitions & Generation Bump on Every Slot Release
-- ---------------------------------------------------------------------------

theorem NT1_valid_client_transitions_and_gen_bump (state ev sub : Int)
    (hstate : 0 <= state /\ state <= 8) :
    let next := os_net_tcp_access_os_net_tcp_state_step_typed state ev sub
    (0 <= next /\ next <= 8) /\
    (state = 0 -> next = 0 \/ (next = 1 /\ aFxWrap ev = 0 /\ aFxWrap sub = 1)) /\
    ((1 <= state /\ state <= 7 /\ (next = 0 \/ next = 8)) ->
      os_net_tcp_access_os_net_tcp_release_bump_gen_p_typed state next = true) /\
    (forall g : Int, inFix61 g ->
      (g >= 4503599627370495 -> os_net_tcp_access_os_net_tcp_gen_saturated_p_typed g = true /\
                                os_net_tcp_access_os_net_tcp_gen_next_typed g = 4503599627370495) /\
      (1 <= g /\ g < 4503599627370495 ->
        os_net_tcp_access_os_net_tcp_gen_saturated_p_typed g = false /\
        os_net_tcp_access_os_net_tcp_gen_next_typed g = g + 1)) := by
  have hs_w : aFxWrap state = state := aFxWrap_of_inFix61 (by unfold inFix61; omega)
  have hb := state_step_bounds state ev sub
  refine And.intro hb (And.intro ?_ (And.intro ?_ ?_))
  . intro h0
    subst h0
    unfold os_net_tcp_access_os_net_tcp_state_step_typed
    rw [dite_eq_left (rfl : aFxWrap 0 = aFxWrap 0)]
    split
    . rename_i hc
      simp +decide only [Bool.and_eq_true, decide_eq_true_eq, wl] at hc
      exact Or.inr (And.intro rfl hc)
    . exact Or.inl rfl
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_release_bump_gen_p_typed, hs_w, wl,
      aFxWrap_of_inFix61 (show inFix61 (os_net_tcp_access_os_net_tcp_state_step_typed state ev sub) by
        unfold inFix61; omega), Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq]
    omega
  . intro g hg
    have hgw : aFxWrap g = g := aFxWrap_of_inFix61 hg
    simp +decide only [os_net_tcp_access_os_net_tcp_gen_saturated_p_typed,
      os_net_tcp_access_os_net_tcp_gen_next_typed, hgw, wl, decide_eq_true_eq, decide_eq_false_iff_not]
    refine And.intro (fun h => And.intro h ?_) (fun h => And.intro (by omega) ?_)
    . rw [dite_eq_right (by omega), dite_eq_left h]
    . rw [dite_eq_right (by omega), dite_eq_right (by omega)]
      exact aFxAddInt_of_inFix61 hg (by unfold inFix61; omega) (by unfold inFix61; omega)

-- ---------------------------------------------------------------------------
-- NT2: ISN Entropy & Atomic Tombstone Reservation Prerequisite
-- ---------------------------------------------------------------------------

theorem NT2_isn_entropy_and_tombstone_reservation
    (ent_q isn_d conn_room tw_res tw_act max_tw quar retired : Int) :
    os_net_tcp_access_os_net_tcp_open_admit_typed ent_q isn_d conn_room tw_res tw_act max_tw quar retired = true ->
    aFxWrap ent_q = 1 /\ aFxWrap isn_d = 1 /\ aFxWrap conn_room >= 1 /\
    0 <= aFxWrap tw_res /\ 0 <= aFxWrap tw_act /\
    aFxWrap tw_res + 1 + aFxWrap tw_act <= aFxWrap max_tw /\
    aFxWrap quar = 0 /\ aFxWrap retired = 0 := by
  intro h
  unfold os_net_tcp_access_os_net_tcp_open_admit_typed at h
  simp +decide only [Bool.and_eq_true, decide_eq_true_eq, wl] at h
  rw [wadd (by unfold inFix61; omega)] at h
  omega

-- ---------------------------------------------------------------------------
-- NT3: Conserved Byte-Credit Ledger & Single Authoritative Wire Window
-- ---------------------------------------------------------------------------

theorem NT3_conserved_ledger_and_single_window
    (tx_used tx_add tx_cap rx_used rx_add rx_cap rcv_edge rcv_nxt : Int)
    (htxu : 0 <= tx_used /\ tx_used <= tx_cap /\ tx_cap <= 65536)
    (hrxu : 0 <= rx_used /\ rx_used <= rx_cap /\ rx_cap <= 65536)
    (hedge : 0 <= rcv_edge /\ rcv_edge <= 4294967295)
    (hnxt : 0 <= rcv_nxt /\ rcv_nxt <= 4294967295)
    (hwnd_pre : os_net_tcp_access_os_net_tcp_rcv_wnd_typed rcv_edge rcv_nxt <= 65535) :
    (os_net_tcp_access_os_net_tcp_tx_admit_typed tx_used tx_add tx_cap = true ->
      1 <= aFxWrap tx_add /\ tx_used + aFxWrap tx_add <= tx_cap /\ tx_cap <= 65536) /\
    (os_net_tcp_access_os_net_tcp_rx_admit_typed rx_used rx_add rx_cap = true ->
      0 <= aFxWrap rx_add /\ rx_used + aFxWrap rx_add <= rx_cap /\ rx_cap <= 65536) /\
    (let next_edge := os_net_tcp_access_os_net_tcp_rcv_right_edge_next_typed rcv_edge rcv_nxt rx_used rx_cap
     os_net_tcp_access_os_net_tcp_seq_le_typed rcv_edge next_edge = true /\
     0 <= os_net_tcp_access_os_net_tcp_rcv_wnd_typed next_edge rcv_nxt /\
     os_net_tcp_access_os_net_tcp_rcv_wnd_typed next_edge rcv_nxt <= 65535) := by
  have htxu_in : inFix61 tx_used := by unfold inFix61; omega
  have htxc_in : inFix61 tx_cap := by unfold inFix61; omega
  have hrxu_in : inFix61 rx_used := by unfold inFix61; omega
  have hrxc_in : inFix61 rx_cap := by unfold inFix61; omega
  have hn_in : inFix61 rcv_nxt := by unfold inFix61; omega
  refine And.intro (fun htx => ?_) (And.intro (fun hrx => ?_) ?_)
  . simp +decide only [os_net_tcp_access_os_net_tcp_tx_admit_typed, Bool.and_eq_true, decide_eq_true_eq,
      aFxWrap_of_inFix61 htxu_in, aFxWrap_of_inFix61 htxc_in, wl] at htx
    rw [wadd (by rw [aFxWrap_of_inFix61 htxu_in]; unfold inFix61; omega), aFxWrap_of_inFix61 htxu_in] at htx
    omega
  . simp +decide only [os_net_tcp_access_os_net_tcp_rx_admit_typed, Bool.and_eq_true, decide_eq_true_eq,
      aFxWrap_of_inFix61 hrxu_in, aFxWrap_of_inFix61 hrxc_in, wl] at hrx
    rw [wadd (by rw [aFxWrap_of_inFix61 hrxu_in]; unfold inFix61; omega), aFxWrap_of_inFix61 hrxu_in] at hrx
    omega
  . dsimp only
    let free := rx_cap - rx_used
    let win := if free > 65535 then (65535 : Int) else free
    have hwin_range : 0 <= win /\ win <= 65535 := by
      dsimp only [win, free]; split <;> omega
    have hwin_in : inFix61 win := by unfold inFix61; omega
    let cand := os_net_tcp_access_os_net_tcp_u32_typed (rcv_nxt + win)
    have hne_eq : os_net_tcp_access_os_net_tcp_rcv_right_edge_next_typed rcv_edge rcv_nxt rx_used rx_cap =
        (if os_net_tcp_access_os_net_tcp_seq_lt_typed rcv_edge cand = true
         then cand else os_net_tcp_access_os_net_tcp_u32_typed rcv_edge) := by
      unfold os_net_tcp_access_os_net_tcp_rcv_right_edge_next_typed
      dsimp only
      have hfree_w : aFxWrap free = free := aFxWrap_of_inFix61 (by unfold inFix61; omega)
      have hfr : ((decide ((aFxWrap rx_used) >= (aFxWrap 0))) &&
          (decide ((aFxWrap rx_used) <= (aFxWrap rx_cap)))) = true := by
        simp +decide only [aFxWrap_of_inFix61 hrxu_in, aFxWrap_of_inFix61 hrxc_in, wl,
          Bool.and_eq_true, decide_eq_true_eq]; omega
      rw [dite_eq_left hfr, aFxSubInt_of_inFix61 hrxc_in hrxu_in (by unfold inFix61; omega)]
      have hwin_eq : (if _h : (aFxWrap free) > (aFxWrap 65535) then 65535 else free) = win := by
        simp +decide only [hfree_w, wl, dite_eq_ite]
        rfl
      rw [hwin_eq, aFxAddInt_of_inFix61 hn_in hwin_in (by unfold inFix61; omega), dite_eq_ite]
    have hedge_u32 : os_net_tcp_access_os_net_tcp_u32_typed rcv_edge = rcv_edge := by
      rw [u32_eq_emod]; omega
    rw [hne_eq, hedge_u32]
    by_cases hlt : os_net_tcp_access_os_net_tcp_seq_lt_typed rcv_edge cand = true
    . rw [ite_eq_left hlt]
      refine And.intro (seq_lt_imp_le rcv_edge cand hlt) (And.intro (seq_diff_range rcv_nxt cand).1 ?_)
      simp only [os_net_tcp_access_os_net_tcp_rcv_wnd_typed]
      rw [seq_diff_eq_emod hn_in (u32_inFix61 _) (by rw [u32_eq_emod]; unfold inFix61; omega), u32_eq_emod]
      omega
    . rw [ite_eq_right hlt]
      exact And.intro (seq_le_refl rcv_edge (by unfold inFix61; omega))
        (And.intro (seq_diff_range rcv_nxt rcv_edge).1 hwnd_pre)

-- ---------------------------------------------------------------------------
-- NT4-Active: Disjoint Active-Record Permits 1..4 & Shared Live-Authority Cut
-- ---------------------------------------------------------------------------

theorem NT4_Active_disjoint_permits
    (state conn_open pay_len ctrl_b chunk_len hs_used tx_cls seg_len is_retx retx_cnt
     dif snd_wnd cwnd sid lsid sep rlo rhi rep lrlo lrhi lrep hok
     k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw inv : Int) :
    (¬ (os_net_tcp_access_os_net_tcp_setup_ctrl_ok_typed state conn_open pay_len ctrl_b
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc = true /\
        os_net_tcp_access_os_net_tcp_ctrl_emit_ok_typed state conn_open pay_len ctrl_b
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw = true)) /\
    (os_net_tcp_access_os_net_tcp_setup_ctrl_ok_typed state conn_open pay_len ctrl_b
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc = true ->
      aFxWrap conn_open = 0 /\ (aFxWrap state = 1 \/ aFxWrap state = 2) /\
      aFxWrap pay_len = 0 /\ aFxWrap ctrl_b >= 1 /\
      os_net_tcp_access_os_net_tcp_live_auth_ok_typed k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true) /\
    (os_net_tcp_access_os_net_tcp_tls_hs_ok_typed state conn_open chunk_len hs_used
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc = true ->
      aFxWrap conn_open = 0 /\ aFxWrap state = 2 /\
      1 <= aFxWrap chunk_len /\ aFxWrap hs_used + aFxWrap chunk_len <= 32768 /\
      os_net_tcp_access_os_net_tcp_live_auth_ok_typed k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true) /\
    (os_net_tcp_access_os_net_tcp_claimed_tx_ok_typed state tx_cls seg_len is_retx retx_cnt
          dif snd_wnd cwnd sid lsid sep rlo rhi rep lrlo lrhi lrep hok
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw = true ->
      aFxWrap state ≠ 0 /\ aFxWrap state ≠ 8 /\
      1 <= aFxWrap tx_cls /\ aFxWrap tx_cls <= 3 /\
      aFxWrap sid = aFxWrap lsid /\
      aFxWrap rlo = aFxWrap lrlo /\ aFxWrap rhi = aFxWrap lrhi /\ aFxWrap rep = aFxWrap lrep /\
      aFxWrap hok = 1 /\
      (aFxWrap is_retx ≠ 0 ->
        aFxWrap is_retx = 1 /\ aFxWrap seg_len <= aFxWrap dif /\
        0 <= aFxWrap retx_cnt /\ aFxWrap retx_cnt <= 8) /\
      os_net_tcp_access_os_net_tcp_live_auth_ok_typed k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true) /\
    (os_net_tcp_access_os_net_tcp_ctrl_emit_ok_typed state conn_open pay_len ctrl_b
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw = true ->
      aFxWrap pay_len = 0 /\ aFxWrap ctrl_b >= 1 /\
      aFxWrap state ≠ 0 /\ aFxWrap state ≠ 1 /\ aFxWrap state ≠ 8 /\
      os_net_tcp_access_os_net_tcp_live_auth_ok_typed k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true) /\
    (os_net_tcp_access_os_net_tcp_session_ctl_ok_typed state conn_open pay_len inv
          k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw = true ->
      1 <= aFxWrap pay_len /\ aFxWrap pay_len <= 256 /\ aFxWrap inv = 0 /\
      os_net_tcp_access_os_net_tcp_live_auth_ok_typed k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true) /\
    (os_net_tcp_access_os_net_tcp_live_auth_ok_typed k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true ->
      aFxWrap k14 = 1 /\ aFxWrap anc = 1 /\ aFxWrap sse < 4503599627370495 /\ aFxWrap sse = aFxWrap lse /\
      aFxWrap ogen = 1 /\ aFxWrap quar = 0 /\ aFxWrap sne = aFxWrap lne /\
      aFxWrap sie = aFxWrap lie /\ aFxWrap iup = 1 /\ aFxWrap tgm = 1 /\
      os_net_tcp_access_os_net_tcp_lease_ok_typed now lexp = true) := by
  and_intros
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_setup_ctrl_ok_typed,
      os_net_tcp_access_os_net_tcp_ctrl_emit_ok_typed, dite_false_true, dite_true_true, Bool.or_eq_true,
      decide_eq_true_eq, wl] at h
    omega
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_setup_ctrl_ok_typed,
      os_net_tcp_access_os_net_tcp_normal_cut_ok_typed, dite_false_true, Bool.or_eq_true, decide_eq_true_eq,
      wl] at h
    simp only [h, and_self]
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_tls_hs_ok_typed,
      os_net_tcp_access_os_net_tcp_normal_cut_ok_typed, dite_false_true, wl] at h
    rw [wadd (by unfold inFix61; omega)] at h
    simp only [h, and_self]
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_claimed_tx_ok_typed,
      os_net_tcp_access_os_net_tcp_normal_cut_ok_typed, os_net_tcp_access_os_net_tcp_orderly_close_ok_typed,
      dite_false_true, Bool.or_eq_true, decide_eq_true_eq, wl] at h
    have hlive : os_net_tcp_access_os_net_tcp_live_auth_ok_typed
        k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true := by
      have h2 := h.2.2.2.2.2.2.2.2.2.2.2.2.2.1
      split at h2 <;> simp only [dite_false_true] at h2 <;> simp only [h2]
    have hrx := h.2.2.2.2.2.2.2.2.2.2.2.2.2.2
    simp only [h, hlive, and_self, and_true, true_and]
    refine And.intro (by omega) (And.intro (by omega) (fun hne => ?_))
    rw [dite_eq_right hne] at hrx
    simp +decide only [Bool.and_eq_true, dite_false_true, decide_eq_true_eq, wl] at hrx
    omega
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_ctrl_emit_ok_typed,
      os_net_tcp_access_os_net_tcp_normal_cut_ok_typed, os_net_tcp_access_os_net_tcp_orderly_close_ok_typed,
      dite_false_true, dite_true_true, Bool.or_eq_true, decide_eq_true_eq, wl] at h
    have hlive : os_net_tcp_access_os_net_tcp_live_auth_ok_typed
        k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp = true := by
      rcases h.2.2 with h | h <;> simp only [h]
    simp only [h, hlive, and_self, and_true, true_and]
    rcases h.2.2 with h' | h' <;> omega
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_session_ctl_ok_typed,
      os_net_tcp_access_os_net_tcp_normal_cut_ok_typed, os_net_tcp_access_os_net_tcp_orderly_close_ok_typed,
      dite_false_true, dite_true_true, Bool.or_eq_true, decide_eq_true_eq, wl] at h
    refine And.intro h.1 (And.intro h.2.1 (And.intro h.2.2.1 ?_))
    rcases h.2.2.2 with h | h <;> simp only [h]
  . intro h
    simp +decide only [os_net_tcp_access_os_net_tcp_live_auth_ok_typed, dite_false_true, wl] at h
    simp only [h, and_self, true_and, and_true] <;> omega

-- ---------------------------------------------------------------------------
-- NT4-Tombstone: Permit 5 (TW-TOMBSTONE-ACK) With Live Lease Deadline
-- ---------------------------------------------------------------------------

theorem NT4_Tombstone_tw_ack
    (quar ifc_up ifc_ep live_ifc_ep now_ms tw_exp_ms slot_rev anc_alive eff_lease ctrl_b : Int) :
    os_net_tcp_access_os_net_tcp_tw_ack_ok_typed
      quar ifc_up ifc_ep live_ifc_ep now_ms tw_exp_ms slot_rev anc_alive eff_lease ctrl_b = true ->
    aFxWrap quar = 0 /\ aFxWrap ifc_up = 1 /\ aFxWrap ifc_ep = aFxWrap live_ifc_ep /\
    aFxWrap now_ms < aFxWrap tw_exp_ms /\ aFxWrap slot_rev = 0 /\ aFxWrap anc_alive = 1 /\
    (aFxWrap eff_lease = 0 \/ (1 <= aFxWrap now_ms /\ aFxWrap now_ms <= aFxWrap eff_lease)) /\
    aFxWrap ctrl_b >= 1 := by
  intro h
  simp +decide only [os_net_tcp_access_os_net_tcp_tw_ack_ok_typed,
    os_net_tcp_access_os_net_tcp_lease_ok_typed, dite_false_true, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, wl] at h
  simp only [h, and_self]

-- ---------------------------------------------------------------------------
-- NT4-Total: Total Reachable-State Permit Coverage & Exhausted-Budget no-output
-- ---------------------------------------------------------------------------

theorem NT4_Total_reachable_permit_coverage
    (state conn_open is_tls out_kind ctrl_b : Int)
    (hreach : os_net_tcp_access_os_net_tcp_reachable_tuple_p_typed state conn_open is_tls = true) :
    let p := os_net_tcp_access_os_net_tcp_classify_permit_typed state conn_open is_tls out_kind ctrl_b
    (0 <= p /\ p <= 7) /\
    (aFxWrap state = 2 /\ aFxWrap is_tls = 0 -> aFxWrap conn_open = 1) /\
    (aFxWrap state = 5 -> aFxWrap conn_open = 1) /\
    ((aFxWrap state = 0 \/ aFxWrap out_kind = 0) -> p = 0) /\
    (((aFxWrap out_kind = 1 \/ aFxWrap out_kind = 6) /\ aFxWrap ctrl_b <= 0) -> p = 0) /\
    ((1 <= aFxWrap state /\ aFxWrap state <= 7 /\ aFxWrap out_kind = 1 /\ aFxWrap ctrl_b >= 1) ->
      p = 1 \/ p = 5) /\
    ((aFxWrap state = 8 /\ aFxWrap out_kind = 6 /\ aFxWrap ctrl_b >= 1) -> p = 7) := by
  dsimp only
  simp only [os_net_tcp_access_os_net_tcp_classify_permit_typed, hreach]
  unfold os_net_tcp_access_os_net_tcp_reachable_tuple_p_typed at hreach
  simp +decide only [os_net_tcp_access_os_net_tcp_flag_p_typed, wl, dite_eq_ite, Bool.or_eq_true, Bool.and_eq_true,
    decide_eq_true_eq, Bool.not_true, Bool.false_or] at hreach |-
  grind (splits := 40)

-- NT4-Total Preservation: state_step + conn_open_step preserve reachable_tuple_p across ALL transitions.
theorem NT4_Total_step_preserves_reachable
    (state conn_open is_tls ev sub : Int)
    (hreach : os_net_tcp_access_os_net_tcp_reachable_tuple_p_typed state conn_open is_tls = true) :
    os_net_tcp_access_os_net_tcp_reachable_tuple_p_typed
      (os_net_tcp_access_os_net_tcp_state_step_typed state ev sub)
      (os_net_tcp_access_os_net_tcp_conn_open_step_typed state conn_open is_tls ev sub)
      is_tls = true := by
  have hsb := state_step_bounds state ev sub
  have hnw := aFxWrap_of_inFix61 (show inFix61 (os_net_tcp_access_os_net_tcp_state_step_typed state ev sub) by
    unfold inFix61; omega)
  unfold os_net_tcp_access_os_net_tcp_reachable_tuple_p_typed at hreach |-
  simp +decide only [os_net_tcp_access_os_net_tcp_conn_open_step_typed, os_net_tcp_access_os_net_tcp_flag_p_typed,
    hnw, wl, dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq, apply_ite aFxWrap] at hreach |-
  grind (splits := 40)

-- NT4-Total Bridge: classify_permit = k + authority/bounds implies the real permit predicate k holds.
theorem NT4_Total_classify_implies_permit
    (state conn_open is_tls out_kind ctrl_b
     k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw : Int)
    (hnorm : os_net_tcp_access_os_net_tcp_normal_cut_ok_typed
               k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc = true)
    (hord : os_net_tcp_access_os_net_tcp_orderly_close_ok_typed
              k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp ccw = true) :
    let p := os_net_tcp_access_os_net_tcp_classify_permit_typed state conn_open is_tls out_kind ctrl_b
    (p = 1 ->
      os_net_tcp_access_os_net_tcp_setup_ctrl_ok_typed state conn_open 0 ctrl_b
        k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc = true) /\
    (p = 5 ->
      os_net_tcp_access_os_net_tcp_ctrl_emit_ok_typed state conn_open 0 ctrl_b
        k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw = true) /\
    (forall chunk_len hs_used : Int,
      p = 2 -> 1 <= aFxWrap chunk_len -> aFxWrap chunk_len <= 32768 ->
      0 <= aFxWrap hs_used -> aFxWrap hs_used <= 32768 ->
      aFxWrap hs_used + aFxWrap chunk_len <= 32768 ->
      os_net_tcp_access_os_net_tcp_tls_hs_ok_typed state conn_open chunk_len hs_used
        k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc = true) /\
    (forall pay_len : Int,
      p = 6 -> 1 <= aFxWrap pay_len -> aFxWrap pay_len <= 256 ->
      os_net_tcp_access_os_net_tcp_session_ctl_ok_typed state conn_open pay_len 0
        k14 anc sse lse ogen quar sne lne sie lie iup tgm now lexp opnc cnc ccw = true) := by
  dsimp only
  simp only [os_net_tcp_access_os_net_tcp_classify_permit_typed, os_net_tcp_access_os_net_tcp_setup_ctrl_ok_typed,
    os_net_tcp_access_os_net_tcp_ctrl_emit_ok_typed, os_net_tcp_access_os_net_tcp_tls_hs_ok_typed,
    os_net_tcp_access_os_net_tcp_session_ctl_ok_typed, aFxAddInt]
  simp +decide only [wl, dite_eq_ite, Bool.or_eq_true, Bool.and_eq_true, decide_eq_true_eq, hnorm, hord]
  refine And.intro ?_ (And.intro ?_ (And.intro (fun c u _ h1 h2 h3 h4 h5 => ?_) ?_))
  . grind
  . grind
  . have := aFxWrap_of_inFix61 (show inFix61 (aFxWrap u + aFxWrap c) by unfold inFix61; omega)
    grind
  . grind

-- ---------------------------------------------------------------------------
-- NT5: RFC 5961 Exact-Match RST Safety Across Synchronized States & RFC 1337 TW
-- ---------------------------------------------------------------------------

theorem NT5_rfc5961_exact_match_rst (state seg_seq rcv_nxt rcv_wnd : Int) :
    (aFxWrap state = 8 ->
      os_net_tcp_access_os_net_tcp_rst_action_typed state seg_seq rcv_nxt rcv_wnd = 0) /\
    (os_net_tcp_access_os_net_tcp_rst_action_typed state seg_seq rcv_nxt rcv_wnd = 2 ->
      2 <= aFxWrap state /\ aFxWrap state <= 7 /\
      os_net_tcp_access_os_net_tcp_u32_typed seg_seq = os_net_tcp_access_os_net_tcp_u32_typed rcv_nxt) /\
    (os_net_tcp_access_os_net_tcp_rst_action_typed state seg_seq rcv_nxt rcv_wnd = 1 ->
      2 <= aFxWrap state /\ aFxWrap state <= 7 /\ aFxWrap rcv_wnd > 0 /\
      os_net_tcp_access_os_net_tcp_seq_lt_typed rcv_nxt seg_seq = true /\
      os_net_tcp_access_os_net_tcp_seq_lt_typed seg_seq
        (os_net_tcp_access_os_net_tcp_u32_typed (aFxAddInt rcv_nxt rcv_wnd)) = true) /\
    (¬ (2 <= aFxWrap state /\ aFxWrap state <= 7 /\ 0 <= aFxWrap rcv_wnd /\ aFxWrap rcv_wnd <= 65535 /\
        (os_net_tcp_access_os_net_tcp_u32_typed seg_seq = os_net_tcp_access_os_net_tcp_u32_typed rcv_nxt \/
         (aFxWrap rcv_wnd > 0 /\
          os_net_tcp_access_os_net_tcp_seq_lt_typed rcv_nxt seg_seq = true /\
          os_net_tcp_access_os_net_tcp_seq_lt_typed seg_seq
            (os_net_tcp_access_os_net_tcp_u32_typed (aFxAddInt rcv_nxt rcv_wnd)) = true))) ->
      os_net_tcp_access_os_net_tcp_rst_action_typed state seg_seq rcv_nxt rcv_wnd = 0) := by
  have hu := fun x => aFxWrap_of_inFix61 (u32_inFix61 x)
  unfold os_net_tcp_access_os_net_tcp_rst_action_typed
  simp +decide only [wl, dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq, hu, dite_false_true]
  grind

-- ---------------------------------------------------------------------------
-- NT6: Extracted OOO Reassembly Cap (<= 4 Segments & <= rx_cap - rx_credit_used)
-- ---------------------------------------------------------------------------

theorem NT6_ooo_reassembly_cap (ooo_count seg_len rx_used rx_cap overlaps : Int)
    (hrxu : 0 <= rx_used /\ rx_used <= rx_cap /\ rx_cap <= 65536) :
    os_net_tcp_access_os_net_tcp_ooo_admit_typed ooo_count seg_len rx_used rx_cap overlaps = true ->
    0 <= aFxWrap ooo_count /\ aFxWrap ooo_count + 1 <= 4 /\ aFxWrap overlaps = 0 /\
    1 <= aFxWrap seg_len /\ rx_used + aFxWrap seg_len <= rx_cap := by
  intro h
  have hrxu_in : inFix61 rx_used := by unfold inFix61; omega
  simp +decide only [os_net_tcp_access_os_net_tcp_ooo_admit_typed, os_net_tcp_access_os_net_tcp_rx_admit_typed,
    dite_false_true, Bool.and_eq_true, decide_eq_true_eq, wl, aFxWrap_of_inFix61 hrxu_in,
    aFxWrap_of_inFix61 (show inFix61 rx_cap by unfold inFix61; omega)] at h
  rw [wadd (by rw [aFxWrap_of_inFix61 hrxu_in]; unfold inFix61; omega), aFxWrap_of_inFix61 hrxu_in] at h
  omega

-- ---------------------------------------------------------------------------
-- NT7: RTO Monotonic Bounded Backoff (200 <= rto' <= 60000 and rto' >= rto)
-- ---------------------------------------------------------------------------

theorem NT7_rto_monotonic_bounded_backoff (rto_ms : Int)
    (hrto : 200 <= rto_ms /\ rto_ms <= 60000) :
    let next := os_net_tcp_access_os_net_tcp_rto_backoff_typed rto_ms
    200 <= next /\ next <= 60000 /\ next >= rto_ms := by
  have hin : inFix61 rto_ms := by unfold inFix61; omega
  simp +decide only [os_net_tcp_access_os_net_tcp_rto_backoff_typed, aFxWrap_of_inFix61 hin, wl,
    aFxMulInt_of_inFix61 hin (show inFix61 2 by unfold inFix61; omega)
      (show inFix61 (rto_ms * 2) by unfold inFix61; omega)]
  split <;> (try split) <;> omega

-- ---------------------------------------------------------------------------
-- NT8: MSS Clamping & Small-MSS Rejection Soundness (Incl. Off-Link IPv6)
-- ---------------------------------------------------------------------------

theorem NT8_mss_clamping_and_small_mss_rejection (family peer_mss eff_mtu : Int)
    (hpm : inFix61 peer_mss) (hmtu : inFix61 eff_mtu) :
    ((family = 4 /\ 576 <= eff_mtu /\ eff_mtu <= 65536) ->
      (peer_mss < 536 -> os_net_tcp_access_os_net_tcp_mss_clamp_typed 4 peer_mss eff_mtu = -1) /\
      (peer_mss >= 536 ->
        let m := os_net_tcp_access_os_net_tcp_mss_clamp_typed 4 peer_mss eff_mtu
        536 <= m /\ m <= peer_mss /\ m <= eff_mtu - 40 /\ m <= 1460)) /\
    ((family = 6 /\ 1280 <= eff_mtu /\ eff_mtu <= 65536) ->
      (peer_mss < 1220 -> os_net_tcp_access_os_net_tcp_mss_clamp_typed 6 peer_mss eff_mtu = -1) /\
      (peer_mss >= 1220 ->
        let m := os_net_tcp_access_os_net_tcp_mss_clamp_typed 6 peer_mss eff_mtu
        1220 <= m /\ m <= peer_mss /\ m <= eff_mtu - 60 /\ m <= 1440)) /\
    (forall ifc_mtu : Int, inFix61 ifc_mtu -> 1280 <= ifc_mtu ->
      os_net_tcp_access_os_net_tcp_eff_mtu_typed 6 ifc_mtu 1 = 1280 /\
      (peer_mss >= 1220 -> os_net_tcp_access_os_net_tcp_mss_clamp_typed 6 peer_mss 1280 = 1220)) := by
  have hpw := aFxWrap_of_inFix61 hpm
  have hmw := aFxWrap_of_inFix61 hmtu
  unfold os_net_tcp_access_os_net_tcp_mss_clamp_typed os_net_tcp_access_os_net_tcp_eff_mtu_typed
  simp +decide only [wl, dite_eq_ite, Bool.or_eq_true, decide_eq_true_eq, hpw, hmw, apply_ite aFxWrap]
  refine And.intro (fun h => ?_) (And.intro (fun h => ?_) (fun i hi h => ?_))
  . have h1 := aFxSubInt_of_inFix61 (b := 40) hmtu (by unfold inFix61; omega) (by unfold inFix61; omega)
    have h2 := aFxWrap_of_inFix61 (show inFix61 (eff_mtu - 40) by unfold inFix61; omega)
    grind
  . have h1 := aFxSubInt_of_inFix61 (b := 60) hmtu (by unfold inFix61; omega) (by unfold inFix61; omega)
    have h2 := aFxWrap_of_inFix61 (show inFix61 (eff_mtu - 60) by unfold inFix61; omega)
    have h3 : aFxWrap 1440 = 1440 := rfl
    grind
  . have := aFxWrap_of_inFix61 hi
    have h1 : aFxSubInt 1280 60 = 1220 := rfl
    have h2 : aFxWrap 1220 = 1220 := rfl
    grind

-- ---------------------------------------------------------------------------
-- RFC 5681 Piecewise IW & Congestion Control Step Safety Witness
-- ---------------------------------------------------------------------------

theorem NT_cc_step_rfc5681_witness :
    os_net_tcp_access_os_net_tcp_iw_typed 1220 65536 = 3660 /\
    os_net_tcp_access_os_net_tcp_iw_typed 1095 65536 = 4380 /\
    os_net_tcp_access_os_net_tcp_iw_typed 1460 65536 = 4380 /\
    os_net_tcp_access_os_net_tcp_iw_typed 1460 2048 = 2048 /\
    os_net_tcp_access_os_net_tcp_cc_step_typed 2 4380 65536 0 4380 1460 65536 = 1460 /\
    os_net_tcp_access_os_net_tcp_cc_step_typed 1 8760 65536 0 8760 1460 65536 = 4380 := by
  decide

end OsNetTcpSafety

#print axioms OsNetTcpSafety.NT1_valid_client_transitions_and_gen_bump
#print axioms OsNetTcpSafety.NT2_isn_entropy_and_tombstone_reservation
#print axioms OsNetTcpSafety.NT3_conserved_ledger_and_single_window
#print axioms OsNetTcpSafety.NT4_Active_disjoint_permits
#print axioms OsNetTcpSafety.NT4_Tombstone_tw_ack
#print axioms OsNetTcpSafety.NT4_Total_reachable_permit_coverage
#print axioms OsNetTcpSafety.NT4_Total_step_preserves_reachable
#print axioms OsNetTcpSafety.NT4_Total_classify_implies_permit
#print axioms OsNetTcpSafety.NT5_rfc5961_exact_match_rst
#print axioms OsNetTcpSafety.NT6_ooo_reassembly_cap
#print axioms OsNetTcpSafety.NT7_rto_monotonic_bounded_backoff
#print axioms OsNetTcpSafety.NT8_mss_clamping_and_small_mss_rejection
#print axioms OsNetTcpSafety.NT_cc_step_rfc5681_witness
