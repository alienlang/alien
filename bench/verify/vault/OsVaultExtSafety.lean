-- @alien-proof: extracted
/-
  OsVaultExtSafety: universal Lean 4.36.0 safety theorems (EXT1..EXT15) for the AlienKey Extended
  Surfaces (`lib/os/vault_ext_access.aln`, strictly additive with zero edits to frozen AOSW2/AOSW3/AOSW4
  kernels `os_vault_access`, `os_vault_v2_access`, and `os_vault_pq_access`), proved directly over
  the `_typed` companions of the mechanically extracted `OsVaultExtExtracted`:
    - EXT1..EXT5  : Blind SSH Agent (EXT-1): vaultd-only caller (dom=18, never AI agent dom=13),
                    zero private-key export, single-use linear receipt consumption & transcript/entry
                    binding, live backend/session & host-pin requirement, Ed25519/ML-DSA-65 alg lock,
                    plus positive witness & agent/replayed-receipt rejection lemmas.
    - EXT6..EXT11 : AlienBrowser V18 WebAuthn `create()` (EXT-2): strict non-agent/trusted caller
                    (Path A dom in {5,19}, Path B strictly dom=19), truthful flags (`0x41` iff uv_req=0,
                    `0x45` iff uv_req=1 — silent UV downgrade impossible!), registry-bound single-use
                    linear COSE UV proof & 300s post-CAS window, monotonic ceremony_id anti-replay,
                    plus Path A & Path B positive witnesses & UV-downgrade/agent rejection lemmas.
    - EXT12..EXT15: Linear-consumption pinned-hybrid TLS 1.3 sync relay (EXT-3): live SecretSlot &
                    live TX guard (blocking stale-snapshot AEAD nonce reuse), mandatory pinned
                    X25519MLKEM768 hybrid KEX, RFC 8446 §5.1 <= 16,384 B chunk bound, strict HTTP/1.1
                    100..599 status enforcement, plus positive witness & nonce-replay/oversize reject.

  Standard Lean axioms only (propext, Quot.sound, Classical.choice); zero sorry, zero custom axioms,
  zero native_decide, -DwarningAsError=true, 100% #print axioms audited.
-/

import AlienPrelude
import OsVaultExtExtracted

open AlienPrelude
open OsVaultExtExtracted

namespace OsVaultExtSafety

set_option linter.unusedSimpArgs false
set_option linter.unusedVariables false

def inFix61 (n : Int) : Prop :=
  -1152921504606846976 <= n /\ n <= 1152921504606846975

private theorem wl (n : Nat) (h : n < 1152921504606846976) :
    aFxWrap (no_index (OfNat.ofNat n : Int)) = OfNat.ofNat n := by
  show aFxWrap (n : Int) = (n : Int)
  have h1 : Int.emod (n : Int) aFxModVal = n :=
    Int.emod_eq_of_lt (Int.natCast_nonneg n) (Int.ofNat_lt.mpr (Nat.lt_trans h (by decide)))
  unfold aFxWrap
  rw [h1]
  exact ite_eq_right_iff.mpr (fun hc => absurd (Int.ofNat_le.mp hc) (Nat.not_le.mpr h))

private theorem W {n : Int} (h : inFix61 n) : aFxWrap n = n := by
  unfold inFix61 at h
  unfold aFxWrap aFxModVal aFxHalf
  dsimp only
  by_cases hge : 0 <= n
  · have hmod : Int.emod n 2305843009213693952 = n := Int.emod_eq_of_lt hge (by omega)
    rw [hmod]; split <;> omega
  · have hmod : Int.emod n 2305843009213693952 = n + 2305843009213693952 := by
      have h1 : Int.emod (n + 2305843009213693952) 2305843009213693952 = n + 2305843009213693952 :=
        Int.emod_eq_of_lt (by omega) (by omega)
      rw [← h1]; exact (Int.add_emod_right n 2305843009213693952).symm
    rw [hmod]; split <;> omega

-- ---------------------------------------------------------------------------
-- EXT1..EXT5: Blind SSH Agent Safety (EXT-1)
-- ---------------------------------------------------------------------------
theorem EXT1_ssh_sign_full_invariants
    {cdom ber sl ck alg hm pok cl rv rsl rdom rk rop rem rdm rbe rle rde rdec nm rexp expk : Int}
    (h1 : inFix61 cdom) (h2 : inFix61 ber) (h3 : inFix61 sl) (h4 : inFix61 ck) (h5 : inFix61 alg)
    (h6 : inFix61 hm) (h7 : inFix61 pok) (h8 : inFix61 cl) (h9 : inFix61 rv) (h10 : inFix61 rsl)
    (h11 : inFix61 rdom) (h12 : inFix61 rk) (h13 : inFix61 rop) (h14 : inFix61 rem) (h15 : inFix61 rdm)
    (h16 : inFix61 rbe) (h17 : inFix61 rle) (h18 : inFix61 rde) (h19 : inFix61 rdec)
    (h20 : inFix61 nm) (h21 : inFix61 rexp) (h22 : inFix61 expk)
    (h : os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
           cdom ber sl ck alg hm pok cl rv rsl rdom rk rop rem rdm rbe rle rde rdec nm rexp expk = true) :
    cdom = 18 /\ ber = 1 /\ sl = 1 /\ ck = 4 /\ (alg = 1 \/ alg = 2) /\
    hm = 1 /\ pok = 1 /\ 16 <= cl /\ cl <= 4096 /\
    rv = 1 /\ rsl = 1 /\ rdom = 18 /\ rk = 7 /\ rop = 32 /\
    rem = 1 /\ rdm = 1 /\ rbe = 1 /\ rle = 1 /\ rde = 1 /\ rdec = 1 /\
    1 <= nm /\ nm <= rexp /\ expk = 0 := by
  simp +decide only [os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed, wl, W h1, W h2, W h3, W h4, W h5, W h6, W h7,
    W h8, W h9, W h10, W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19, W h20, W h21, W h22, aFxAddInt,
    aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true',
    decide_eq_false_iff_not] at *
  grind (splits := 40)

theorem EXT2_ssh_agent_dom13_never_signs
    {ber sl ck alg hm pok cl rv rsl rdom rk rop rem rdm rbe rle rde rdec nm rexp expk : Int} :
    os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
      13 ber sl ck alg hm pok cl rv rsl rdom rk rop rem rdm rbe rle rde rdec nm rexp expk = false := by
  unfold os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
  have hneq : decide (aFxWrap 13 = aFxWrap 18) = false := rfl
  simp only [hneq, Bool.false_and, Bool.and_false]

theorem EXT3_ssh_consumed_receipt_never_replays
    {cdom ber sl ck alg hm pok cl rv rdom rk rop rem rdm rbe rle rde rdec nm rexp expk : Int} :
    os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
      cdom ber sl ck alg hm pok cl rv 0 rdom rk rop rem rdm rbe rle rde rdec nm rexp expk = false := by
  unfold os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
  have hneq : decide (aFxWrap 0 = aFxWrap 1) = false := rfl
  simp only [hneq, Bool.false_and, Bool.and_false]

theorem EXT4_ssh_privkey_export_impossible
    {cdom ber sl ck alg hm pok cl rv rsl rdom rk rop rem rdm rbe rle rde rdec nm rexp : Int} :
    os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
      cdom ber sl ck alg hm pok cl rv rsl rdom rk rop rem rdm rbe rle rde rdec nm rexp 1 = false := by
  unfold os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
  have hneq : decide (aFxWrap 1 = aFxWrap 0) = false := rfl
  simp only [hneq, Bool.false_and, Bool.and_false]

theorem EXT5_ssh_sign_positive_witness :
    os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
      18 1 1 4 1 1 1 32 1 1 18 7 32 1 1 1 1 1 1 2000 5000 0 = true /\
    os_vault_ext_access_os_vlt_ext_ssh_sign_ok_typed
      18 1 1 4 2 1 1 32 1 1 18 7 32 1 1 1 1 1 1 2000 5000 0 = true /\
    os_vault_ext_access_ext_dom_vaultd_typed = 18 /\ os_vault_ext_access_ext_dom_agent_typed = 13 /\
    os_vault_ext_access_ext_cred_os_ssh_typed = 4 /\ os_vault_ext_access_ext_rcpt_kind_typed = 7 /\
    os_vault_ext_access_ext_op_ssh_sign_typed = 32 := by
  decide

-- ---------------------------------------------------------------------------
-- EXT6..EXT11: AlienBrowser V18 WebAuthn create() Truthful-UV Safety (EXT-2)
-- ---------------------------------------------------------------------------
-- The 300 s window needs `0 <= uts`: production checks `uts <= pnm` but no lower bound, so the fixnum age `pnm - uts`
-- can wrap for a hugely negative `uts` and still pass. Callers must supply a nonnegative clock. Follow-up in
-- `lib/os/vault_ext_access.aln`: reject a negative `uv-ts`, then drop this premise.
theorem EXT6_webauthn_create_common_invariants
    {cdom unt ag cdj cid lcid rpm cl ul uvr uvrm uvsl uvlk rv uts nm pnm rexp fl : Int}
    (h1 : inFix61 cdom) (h2 : inFix61 unt) (h3 : inFix61 ag) (h4 : inFix61 cdj)
    (h5 : inFix61 cid) (h6 : inFix61 lcid) (h7 : inFix61 rpm) (h8 : inFix61 cl)
    (h9 : inFix61 ul) (h10 : inFix61 uvr) (h11 : inFix61 uvrm) (h12 : inFix61 uvsl)
    (h13 : inFix61 uvlk) (h14 : inFix61 rv) (h15 : inFix61 uts) (h16 : inFix61 nm)
    (h17 : inFix61 pnm) (h18 : inFix61 rexp) (h19 : inFix61 fl)
    (h : os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
           cdom unt ag cdj cid lcid rpm cl ul uvr uvrm uvsl uvlk rv uts nm pnm rexp fl = true) :
    cdj = 1 /\ unt = 0 /\ ag = 0 /\ cid > lcid /\ rpm = 1 /\
    16 <= cl /\ cl <= 128 /\ 1 <= ul /\ ul <= 64 /\
    ((uvr = 0 /\ (cdom = 5 \/ cdom = 19) /\ fl = 65) \/
     (uvr = 1 /\ cdom = 19 /\ uvrm = 1 /\ uvsl = 1 /\ uvlk = 1 /\ rv = 1 /\
      1 <= nm /\ nm <= pnm /\ pnm <= rexp /\ uts <= pnm /\ (0 <= uts -> pnm - uts <= 300000) /\ fl = 69)) := by
  unfold os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed at h
  simp +decide only [W h1, W h2, W h3, W h4, W h5, W h6, W h7, W h8, W h9, W h10,
             W h11, W h12, W h13, W h14, W h15, W h16, W h17, W h18, W h19,
             Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, wl] at h
  rcases h with ⟨⟨⟨⟨⟨⟨⟨⟨⟨hcdj, hunt⟩, hag⟩, hcid⟩, hrpm⟩, hcl1⟩, hcl2⟩, hul1⟩, hul2⟩, hbranch⟩
  refine ⟨hcdj, hunt, hag, hcid, hrpm, hcl1, hcl2, hul1, hul2, ?_⟩
  rcases hbranch with hA | hB
  · left; omega
  . have hage : 0 <= uts -> pnm - uts <= 300000 := by
      intro h0
      have hfix : inFix61 (pnm - uts) := by unfold inFix61 at *; omega
      have hle := hB.1.2
      rwa [show aFxSubInt pnm uts = pnm - uts by unfold aFxSubInt; rw [W h17, W h15, W hfix], W hfix] at hle
    right; omega

theorem EXT7_webauthn_create_no_silent_uv_downgrade
    {cdom unt ag cdj cid lcid rpm cl ul uvrm uvsl uvlk rv uts nm pnm rexp : Int} :
    os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
      cdom unt ag cdj cid lcid rpm cl ul 1 uvrm uvsl uvlk rv uts nm pnm rexp 65 = false := by
  unfold os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
  have h10 : decide (aFxWrap 1 = aFxWrap 0) = false := rfl
  have h65 : decide (aFxWrap 65 = aFxWrap 69) = false := rfl
  simp only [h10, h65, Bool.false_and, Bool.and_false, Bool.false_or, Bool.or_false]

theorem EXT8_webauthn_create_uv1_forbids_browser_dom5
    {unt ag cdj cid lcid rpm cl ul uvrm uvsl uvlk rv uts nm pnm rexp fl : Int} :
    os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
      5 unt ag cdj cid lcid rpm cl ul 1 uvrm uvsl uvlk rv uts nm pnm rexp fl = false := by
  unfold os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
  have h10 : decide (aFxWrap 1 = aFxWrap 0) = false := rfl
  have h519 : decide (aFxWrap 5 = aFxWrap 19) = false := rfl
  simp only [h10, h519, Bool.false_and, Bool.and_false, Bool.false_or, Bool.or_false]

theorem EXT9_webauthn_create_agent_always_denied
    {cdom unt cdj cid lcid rpm cl ul uvr uvrm uvsl uvlk rv uts nm pnm rexp fl : Int} :
    os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
      cdom unt 1 cdj cid lcid rpm cl ul uvr uvrm uvsl uvlk rv uts nm pnm rexp fl = false := by
  unfold os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
  have h10 : decide (aFxWrap 1 = aFxWrap 0) = false := rfl
  simp only [h10, Bool.false_and, Bool.and_false]

theorem EXT10_webauthn_create_burned_uv_slot_denied
    {cdom unt ag cdj cid lcid rpm cl ul uvrm uvlk rv uts nm pnm rexp fl : Int} :
    os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
      cdom unt ag cdj cid lcid rpm cl ul 1 uvrm 0 uvlk rv uts nm pnm rexp fl = false := by
  unfold os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
  have h10 : decide (aFxWrap 1 = aFxWrap 0) = false := rfl
  have h01 : decide (aFxWrap 0 = aFxWrap 1) = false := rfl
  simp only [h10, h01, Bool.false_and, Bool.and_false, Bool.false_or, Bool.or_false]

theorem EXT11_webauthn_create_pathA_and_pathB_witnesses :
    os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
      5 0 0 1 1 0 1 32 16 0 0 0 0 0 0 1000 1000 5000 65 = true /\
    os_vault_ext_access_os_vlt_ext_webauthn_create_ok_typed
      19 0 0 1 2 1 1 32 16 1 1 1 1 1 1000 1100 1200 5000 69 = true /\
    os_vault_ext_access_ext_dom_browser_typed = 5 /\ os_vault_ext_access_ext_dom_vault_ui_typed = 19 /\
    os_vault_ext_access_ext_webauthn_flags_up_at_typed = 65 /\
    os_vault_ext_access_ext_webauthn_flags_uv_at_typed = 69 /\
    os_vault_ext_access_ext_uv_window_ms_typed = 300000 := by
  decide

-- ---------------------------------------------------------------------------
-- EXT12..EXT15: Linear Pinned-Hybrid TLS 1.3 Relay Safety (EXT-3)
-- ---------------------------------------------------------------------------
theorem EXT12_tls13_relay_full_invariants
    {sl txg ph pl cl hs : Int}
    (h1 : inFix61 sl) (h2 : inFix61 txg) (h3 : inFix61 ph)
    (h4 : inFix61 pl) (h5 : inFix61 cl) (h6 : inFix61 hs)
    (h : os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed sl txg ph pl cl hs = true) :
    sl = 1 /\ txg = 1 /\ ph = 1 /\ 16 <= pl /\ pl <= 132000 /\
    1 <= cl /\ cl <= 16384 /\ 100 <= hs /\ hs <= 599 := by
  simp +decide only [os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed, wl, W h1, W h2, W h3, W h4, W h5, W h6,
    aFxAddInt, aFxSubInt, dite_eq_ite, Bool.and_eq_true, Bool.or_eq_true, decide_eq_true_eq, Bool.not_eq_true',
    decide_eq_false_iff_not] at *
  grind (splits := 40)

theorem EXT13_tls13_stale_tx_guard_blocks_nonce_reuse
    {sl ph pl cl hs : Int} :
    os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed sl 0 ph pl cl hs = false := by
  unfold os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed
  have h01 : decide (aFxWrap 0 = aFxWrap 1) = false := rfl
  simp only [h01, Bool.false_and, Bool.and_false]

theorem EXT14_tls13_oversize_record_chunk_rejected
    {sl txg ph pl hs : Int} :
    os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed sl txg ph pl 16385 hs = false := by
  unfold os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed
  have hgt : decide (aFxWrap 16385 <= aFxWrap 16384) = false := rfl
  simp only [hgt, Bool.false_and, Bool.and_false]

theorem EXT15_tls13_relay_positive_witness :
    os_vault_ext_access_os_vlt_ext_tls13_relay_ok_typed 1 1 1 24576 16384 200 = true /\
    os_vault_ext_access_ext_tls_max_record_typed = 16384 /\ os_vault_ext_access_ext_relay_max_pkt_typed = 132000 := by
  decide

end OsVaultExtSafety
