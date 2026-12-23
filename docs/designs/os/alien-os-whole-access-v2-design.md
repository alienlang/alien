# AlienOS Whole-OS Composed Proven Access V2 (`AOSW2`): Seven-Subsystem Composition with Wireless & AlienKey Credential Vault

- **Status:** Approved v3.7 (Unanimous 3-way adversarial review: Claude Opus 5.5 `APPROVE`, GPT-6.2 Sol `APPROVE`, Gemini 4 Neon `APPROVE`)
- **Builds On:**
  - V1 Whole-OS Composed Access: [`docs/designs/os/alien-os-proven-access-composed-design.md`](alien-os-proven-access-composed-design.md) (`AOSW1`, 5 subsystems, Roots `1..20`, `W1..W6`)
  - Proven Wireless Access: [`docs/designs/os/alien-os-wireless-design.md`](alien-os-wireless-design.md) (`lib/os_net_wl_access.aln`, 23 frozen extracted roots, `bench/verify/os/OsNetWlSafety.lean`)
  - AlienKey Credential Vault: [`docs/designs/os/alien-os-vault-design.md`](alien-os-vault-design.md) (`lib/os_vault_access.aln`, 18 frozen extracted roots, `bench/verify/vault/OsVaultSafety.lean`, `PREREQ-REG`)

---

## 1. Motivation, Architectural Thesis, and Honest Threat Model

### 1.1 The Seven-Subsystem Composition Gap

Whole-OS Composed Proven Access V1 ([`lib/os_whole_access.aln`](../../../lib/os_whole_access.aln), `AOSW1`) composes five AlienOS decision kernels (AlienFS `os_access`, AlienNet `os_net_access`, Desktop `os_ui_access`, HW-HAL `os_dev_access`, Boot `os_boot_access`) across 20 mechanically extracted scalar roots (`W1..W6`) plus the build-time auditor [`tools/os_whole_audit.aln`](../../../tools/os_whole_audit.aln).

Two additional AlienOS security subsystems have landed with frozen, mechanically extracted `Init`-only Lean 4.36.0 decision kernels:

- **AlienOS Wireless (`lib/os_net_wl_access.aln`, 23 frozen roots):** Wi-Fi / SAE / OWE, BLE RPA / Pairing / ATT, 802.15.4 WPAN / 6LoWPAN, WWAN MBIM PDN, RF-kill kill-switch, and untrusted RX-scheduling radio driver isolation.
- **AlienKey Credential Vault (`lib/os_vault_access.aln`, 18 frozen roots, `PREREQ-REG`):** `dom = 18 vaultd` (`TCB_SERVICE`, zero AlienNet grants), `dom = 19 alien-key` (trusted UI), encrypted `user_vault` Space (`space_id = 4`, `CLS-SENSITIVE (3)`, `SINK-LOCAL (1)` only, `SINK-AI-AGENT = 0`), single-use TCB consent receipts (`SYSTGT-VAULT-LEASE = 6`, `SYSTGT-VAULT-ACTION = 7`), and blind agent credential delegation (Browser / Net / Certified App sinks) under the explicit `WC-PATH-VAULT-BLIND` / `WC-HELD-VAULT-SECRET` declassification boundary.

Each subsystem proves local invariants (`OsNetWlSafety.lean`, `OsVaultSafety.lean`), leaving four cross-subsystem properties uncomposed until joined inside `os_whole_access.aln`, proved in `bench/verify/os/OsWholeSystemSafetyV2.lean`, and audited over the full manifest grant inventory by `tools/os_whole_audit.aln`:

- **Wireless driver isolation across subsystems:** An untrusted wireless radio driver holding `WC-HELD-WL-RADIO` may hold only HW-HAL device bits (`WC-HELD-MASK-DEV`, with per-radio physical resource binding checked separately by HW-HAL / `AOSWL1` `WV1..WV12`) plus `WC-HELD-WL-RADIO` under `single_iso_grp = 1`, must hold zero AlienFS, AlienNet, Desktop UI, Keystore, Scan, BLE-ATT, or Vault capabilities simultaneously, must never belong to the supervisor (`1, 2`), storage (`3`), display (`14`), netstack (`17`), vault (`18, 19`), or Wi-Fi credential consumer (`43`) sets, and must satisfy `net_recv_ok = 0` and `single_iso_grp = 1`.
- **Tier-bound radio emission & route confinement:** Across canonical Whole-OS tiers `0..11`, only `T3-HW` (`tier = 6`) maps to a wireless-capable profile (`wl_profile = 5`); every other tier (`0..5`, `7..11`) maps to a wired/Wasm profile (`0..4`) where `os-wl-profile-matrix-ok` forces `wl_flags = 0`, unconditionally denying all five operational wireless roots (`22..26`). On `T3-HW`, global RF-kill (`global_rfkill = 1`), quarantine, or terminal latch denies every emission phase including `REQUAL-INIT`, and OWE/WWAN `DATA` traffic is confined to `dir_inbound_new = 0`, `req_zone = 3 (ZONE-PUBLIC)`, and `req_tls_mode >= 1` using internally derived route flags bound to the kernel-owned radio and live negotiated-link record.
- **Vault `user_vault` exclusivity, `vaultd` zero-net isolation, and read-to-egress non-disclosure:** `user_vault` (`space_id = 4`, `CLS-SENSITIVE (3)`, `SINK-LOCAL (1)` only) is accessible solely to `dom = 18 vaultd` holding `WC-HELD-VAULT-SECRET` with zero AlienNet, Desktop UI, HW-HAL, supervisor Keystore (`KS-PRIV`), Wireless, `VLT-UI`, or `VLT-LEASE` bits (permitting only `FS`, app `KS-USE`, and `WC-HELD-VAULT-SECRET` at Root 27). In the auditor, inventory-driven checks enforce globally that no other domain holds `WC-HELD-VAULT-SECRET` or any AlienFS grant referencing `space_id = 4`, that `dom = 18` holds AlienFS grants exclusively on `space_id = 4` (never other Spaces), and that `dom = 18` holds zero AlienNet, UI, HW-HAL, `KS-PRIV`, or Wireless grants. In Lean, `W8b` proves end-to-end across `os-acc-hwm-next` and `os-acc-egress-allowed-core` that reading any `user_vault` object (`obj_cls = 3, obj_sinks = 1`) forces post-read domain sink ceiling `<= 1` (`SINK-LOCAL`), making AlienFS egress to any non-local sink (`2, 4, 8, 16, 32`) impossible for every capability and state. Credential use by agents occurs exclusively via `WC-PATH-VAULT-BLIND = 6` with mode-bound sink targets (`Browser = 5`, `AlienNet = 17`, certified non-agent App).
- **Immediate state denial vs. permanent monotone epoch revocation:** State changes (RF-kill, `radio_state != 0`, vault lock, desktop lock, quarantine, framed-RO) immediately deny `os-wc-v2-ext-coherent-p` (`W9b`). Monotone counter advances (boot, domain gen, FS/Net/UI/Dev triples, Wireless `(att, rf_ep)`, Vault `(lock_ep, disp_ep, pol_ep)`) permanently invalidate stale authorities (`W9a`) even after RF-kill or lock clears.

### 1.2 Architectural Thesis and Honest Enforcement Boundary

Extend the Whole-OS composition from 5 subsystems (`AOSW1`, Roots `1..20`, `W1..W6`) to **7 subsystems (`AOSW2`, Roots `1..33`, `W1..W9`)** under four invariants:

- **100% V1 backward compatibility:** Existing Roots `1..20`, `WC-ROOT-COUNT = 20`, `WC-HELD-MAX = 262143`, `WC-HELD-PRIV = 192544`, `WC-PATH-RENDER..LOOPBACK = 1..5`, `W1..W6`, and `AOSW1` manifest parsing remain unchanged. V2 appends `WC-ROOT-COUNT-V2 = 33`, Roots `21..33`, `WC-PATH-VAULT-BLIND = 6`, extended held bits `18..23`, `AOSW2` manifests, and `W7..W9`.
- **Zero restatement, definitional `rfl` bridges:** Every V2 root calls frozen exported roots of `os_net_wl_access`, `os_vault_access`, `os_access`, and `os_boot_access` directly; `OsWholeSystemSafetyV2.lean` proves `rfl` definitional equality for every transitively extracted callee against `OsNetWlExtracted` and `OsVaultExtracted`.
- **Zero modularity impact (`0 B` delta) and zero crypto in auditor:** `lib/os_whole_access.aln` and `tools/os_whole_audit.aln` remain strictly opt-in (`0 B` delta on `T0`, `T1`, `T1-Enc`, Stage-1). `tools/os_whole_audit.aln` never imports `lib/os_net_wl_profiles.aln` or any `lib/crypto*` module; it imports only crypto-free modules (`os_net_wl_access`, `os_net_wl_abi`, `os_vault_access`, `os_vault_profiles`) and runtime builtin `sha256`.
- **Honest Enforcement & Proof Boundary:** Consistent with V1 Section 4.11 (`Runtime Integration Status`):
  - **Build-time enforcement (`tools/os_whole_audit.aln` + `AlienOsWholeSystemCert.lean`):** Audits the complete manifest grant inventory across all 7 subsystems, derives `held-v2` from declared grants (`FSCAP`, `NETCAP`, `UICAP`, `DEVCAP`, `KSCAP`, `WLCAP`, `VLTCAP`), rejects every privilege widening, omitted driver/vault declaration, or cross-domain `user_vault` leak fail-closed, and emits the deterministic Lean 4 certificate.
  - **Runtime adapter contract (implemented separately under AlienKey `PREREQ-REG` and Wireless `awl-1..4` with zero edits to frozen runtime modules in this track):** The `dom = 1` kernel adapter constructs all inputs from kernel-authoritative state under `PermitLock`. For operational active-radio calls (`tx-phase in {1, 2}`, Scan, WPAN, WWAN, BLE ATT) and Vault calls, it derives `subs-ext` strictly from the operation (`1` for Wireless, `2` for Vault, `3` for combined Wireless+Vault; never `0`), binds BOTH the V2 operational root and `os-wc-v2-ext-coherent-p` (Root 32) to the exact same caller (`caller-dom`, `caller-gen`), authority (`wl-boot`, `wl-radio-id`, `wl-att`, `wl-rf-ep` / `vlt-boot`, `vlt-lock-ep`, `vlt-disp-ep`, `vlt-pol-ep`), and live state records, and evaluates the frozen subsystem sink predicate (`os-vlt-blind-{browser,net,app}-ok` for blind auth; Root 22 as the final TX gate supplemented by Roots 24/25 for WPAN/WWAN, with `req-wl-bit`, `link-gen`, `live-link-auth-mode`, and route attributes all read from the same kernel-owned TX/radio/link record). **Mandatory Space-4 runtime mediation and lock linearization:** Every AlienFS operation with ANY kernel-resolved operand targeting reserved `WC-VLT-SPACE-ID (4)` (`user_vault`), including source operands in multi-Space operations and calls entering through generic or legacy AlienFS entry points, is normatively classified as a Vault call and MUST linearize Root 27 (`os-wc-vault-space-isolation-ok`) + Root 32 (`os-wc-v2-ext-coherent-p` with `subs-ext` bit `2` set) against Vault lock and epoch transitions through the operation's commit point: either holding `PermitLock` across authorization and access, or revalidating Roots 27 and 32 under `PermitLock` at commit and discarding any staged read bytes/references or uncommitted mutation on failure; for every read, the decoded `os-acc-hwm-next` provenance (`dom_sinks_ceil <= 1`) is installed on the reading domain before publishing bytes or a usable reference and is supplied to every subsequent egress check. For `REQUAL-INIT` (`tx-phase = 0`, `radio-state = 2` firmware staging, which skips Root 32's `radio-state = 0` check), the adapter evaluates Root 22 together with V1 Root 6 `os-wc-coherent-p(0, caller-dom, caller-gen, live-boot, launch-boot, launch-gen, ...)` so boot and driver incarnation freshness (`launch-boot == live-boot`, `launch-gen == caller-gen`) are enforced on requalification too. Check + lease-use accounting / TX emission execute under the same `PermitLock`, and `att` / `rf_ep` bump on radio reset while `lock_ep` / `disp_ep` / `pol_ep` bump on lock/session/policy transitions so stale authorities stay permanently revoked after recovery. Mandatory negative runtime adapter tests in `awl-1..4` / `PREREQ-REG` cover missing `subs-ext` bit, mismatched authority/coherence records, stale requalification launch, `test_generic_fs_space4_denied_when_vault_locked` verifying that the generic AlienFS entry point denies Space 4 whenever the Vault is locked (`vlt-state != 1`) or `caller-dom != 18`, and `test_space4_lock_transition_aborts_before_commit` verifying that if the Vault locks between initial authorization and commit, no staged bytes/references are published and no Space-4 mutation commits (with pure scalar combined-gate probes included in `tests/run_os_whole_kernel_test.aln`).
  - **Adapter-attested inputs:** Low-level protocol predicates such as `fw-qualified`, `link-up`, `scan-permit-ok`, `len-ok`, and `rcpt-*-eq` are adapter-attested by `dom = 1` / `dom = 18` under `PermitLock` (consistent with V1's `digest-ok`/`signer-ok` boundary); all cross-subsystem epoch checks, tier-to-profile mappings, route flags, and unlock states are computed inside the extracted roots.

### 1.3 Threat Model and Principal Classification

- **TCB Domains (excluded from untrusted app/agent and wireless driver roles):**
  - `dom = 1`: Layer-0/1 kernel (`supervisor`, `PermitLock`, `VaultLeaseTable`, `VaultPublishToken`, radio RF-kill and epoch authority).
  - `dom = 2`: `init` (`supervisor`, keystore `COUNTER` principal).
  - `dom = 3`: `AlienFiles` (system-provisioned file manager, `trust_class = 1`; authorized in frozen `os-vlt-os-cred-use-ok` for `cred_kind = 2` AlienFS Space DEK alongside `dom = 1`; excluded from blind agent and wireless driver roles).
  - `dom = 14`: Display compositor (secure layer and TCB consent UI authority).
  - `dom = 17`: AlienNet stack (`netstack`, blind HTTPS header-injection sink `lease_mode = 4`; excluded from wireless driver roles).
  - `dom = 18`: `vaultd` (`TCB_SERVICE`, sole owner of `user_vault` `space_id = 4` and sole holder of `WC-HELD-VAULT-SECRET`; zero AlienNet, UI, HW-HAL, Wireless, `VLT-UI`, or `VLT-LEASE` authority).
  - `dom = 19`: `alien-key` (trusted display-confined Vault UI; sole holder of `WC-HELD-VLT-UI`; zero direct AlienFS, AlienNet, HW-HAL, Keystore, Wireless, `VAULT-SECRET`, or `VLT-LEASE` authority).
  - `dom = 43`: Wireless network manager / OS Wi-Fi credential consumer (authorized in frozen `os-vlt-os-cred-use-ok` for `cred_kind = 3`; excluded from untrusted wireless driver roles).
- **Non-TCB Domains:**
  - `dom = 5` (`AlienBrowser`): browser sink for blind form/Passkey/TOTP injection (`lease_mode in 1..3`); excluded from blind agent roles.
  - Blind AI agents: strictly `(4, 6..13) U (64..1048575)` (excluding `1, 2, 3, 5, 14, 17, 18, 19, 43`), holding `WC-HELD-VLT-LEASE` and zero `WC-HELD-V2-PRIV` bits.
  - Untrusted wireless radio drivers: domains outside `{1, 2, 3, 14, 17, 18, 19, 43}` holding `WC-HELD-WL-RADIO` and HW-HAL device grants only (`net_recv_ok = 0`, `single_iso_grp = 1`, zero FS/Net/UI/KS/Scan/BLE-ATT/Vault bits; per-radio physical resource binding is enforced separately by HW-HAL / `AOSWL1` `WV1..WV12`).

---

## 2. Modularity, Import Boundaries, and the Zero-Edit Set

### 2.1 Zero-Edit Set (Hard Boundaries)

Track 3 (`wos-v2`) makes **ZERO edits** to:

- `src/` (compiler, runtime, AIR, `alien-lean`)
- `lib/crypto*.aln` (`CRYPTO_HITS = 0`)
- `lib/os_net_wl_access.aln`, `lib/os_net_wl_abi.aln`, `lib/os_net_wl_profiles.aln` (frozen read-only)
- `lib/os_vault_access.aln`, `lib/os_vault_abi.aln`, `lib/os_vault_ui_abi.aln`, `lib/os_vault_profiles.aln`, `lib/os_vault_store.aln`, `lib/os_vault_lease.aln`, `lib/os_vault_broker.aln`, `lib/os_vault_browser.aln`, `lib/os_vault_net.aln`, `lib/os_vault_net_host.aln`, `lib/os_vault_app_sink.aln` (frozen read-only)
- `bench/verify/vault/*` and `bench/verify/os/OsNetWl*.lean` (frozen read-only; imported via `LEAN_PATH`)
- `lib/os_access.aln`, `lib/os_net_access.aln`, `lib/os_ui_access.aln`, `lib/os_dev_access.aln`, `lib/os_boot_access.aln` (frozen read-only)
- `lib/os_fs_*.aln`, `lib/os_ui_svc*.aln`, `examples/alien_os/desktop/apps/*`

### 2.2 Permitted File Edits and New Files

- `docs/designs/os/alien-os-whole-access-v2-design.md`: Normative V2 specification (this document), indexed in `docs/README.md`.
- `docs/README.md`: Index entry linking `ALIEN-OS-WHOLE-ACCESS-V2-DESIGN.md`.
- `docs/verification-and-security.md`: Register `OsWholeSystemSafetyV2.lean` in the Lean proof inventory.
- `lib/os_whole_access.aln` (`<= 1,400` LOC): Import `os_net_wl_access` and `os_vault_access`; keep Roots `1..20` and `WC-ROOT-COUNT = 20` unchanged; append V2 constants (`WC-PATH-VAULT-BLIND`, `WC-HELD-VAULT-SECRET`, `WC-ROOT-COUNT-V2 = 33`), tier-profile maps, and Roots `21..33`.
- `lib/os_whole_ceilings.aln` (`<= 280` LOC): Add canonical V2 Wireless and AlienKey Vault tier expectations, `dom = 18` / `dom = 19` declarations, `user_vault` Space ID (`4`) ceiling row, and canonical `T3-HW` `AOSWL1` digest constant (pinned by cross-test parity against `os_net_wl_profiles`).
- `tools/os_whole_audit.aln` (`<= 1,950` LOC): Support both `AOSW1` (unchanged V1 behavior; rejected under `--require-v2`) and `AOSW2` (version 2 manifests, `WLCAP`, `VLTCAP`, `WL_PROFILE`, `WL_DRIVER`, `VAULT_PROFILE`, `VAULT_SPACE`, `VAULT_UI`, `BIND aoswl1`/`aosvp1`, inventory-driven role and exclusivity checks, and V2 certificate emission). Zero crypto imports (verified transitively: `os_vault_profiles` -> `os_vault_abi` -> `os_vault_ui_abi` -> `os_vault_access` + `result`; `os_net_wl_abi` -> `os_net_abi` + `result`).
- `bench/verify/os/OsWholeSystemExtracted.lean` (generated): Mechanically re-extracted by `build/alien-lean` over all 33 roots.
- `bench/verify/whole_v2/OsWholeSystemSafetyV2.lean` (`<= 1,400` LOC, new): `Init`-only Lean 4.36.0 proofs of `W5-V2` `rfl` bridges, named mask derivations, and universal theorems `W7..W9` (`0 sorry`, no user-declared axioms, `0 native_decide`).
- `lib/os_whole_audit_v2.aln` (`<= 450` LOC, new, zero crypto): Pure `--caps none --strict-types` `AOSW2` parser, inventory-driven 7-subsystem auditor, and V2 certificate theorem emitter imported exclusively by `tools/os_whole_audit.aln` (`0 B` impact on `T0`/`T1`/`T1-Enc`/Stage-1).
- `bench/verify/os/OsWholeSystemObligations.lean` (extended): Add V2 obligation rows for Roots `21..33` and `W7..W9`.
- `bench/verify/os/AlienOsWholeSystemCert.lean` (generated): Emitted by `tools/os_whole_audit.aln --canonical`, importing `OsWholeSystemSafety` and `OsWholeSystemSafetyV2`.
- `tests/run_os_whole_kernel_test.aln` and `tests/os/run_os_whole_{audit,proof,access}_test.aln` (extended): Append `bench/verify/vault` to `LEAN_PATH` in `run_os_whole_proof_test.aln`, add V2 root extraction/parity/mutation tests, add 27+ negative `AOSW2` manifest probes (covering omitted declarations, partial wireless flags, and every V2 held bit), verify zero crypto in `tools/os_whole_audit.aln`'s transitive import closure, verify canonical `AOSWL1` digest parity against `os_net_wl_profiles`, pin canonical header tier-to-profile parity (`tier 6 -> wl_profile 5`, `tier 5 -> wl_profile 4`), and preserve `0 B` modularity on `T0`/`T1`/`T1-Enc`/Stage-1.
- `Makefile`: Wire `OsWholeSystemSafetyV2.lean` into `verify-os-whole-access` / `check-test-hygiene` if required.

---

## 3. Verified Frozen Callee ABI Inventory (Exact Verbatim Signatures)

Every signature below was read verbatim from the frozen source files in this repository.

### 3.1 Frozen Wireless Roots (`lib/os_net_wl_access.aln`)

- **R01 `os-wl-valid-id-p`** (1 arg): `(x)` -> `1 <= x <= 4503599627370495`.
- **R02 `os-wl-valid-ts-p`** (1 arg): `(x)` -> `0 <= x <= 4503599627370495`.
- **R03 `os-wl-flag-p`** (1 arg): `(x)` -> `x == 0 || x == 1`.
- **R04 `os-wl-lease-ok`** (2 args): `(now-ms lease-exp)` (transitively called by R16).
- **R05 `os-wl-rfkill-clear-p`** (4 args): `(global-rfkill radio-state quarantined term-latch)`.
- **R06 `os-wl-driver-role-ok`** (6 args): `(dom-id has-net-cap has-fs-cap has-ks-cap net-recv-ok single-iso-grp)`.
- **R08 `os-wl-scan-admit-ok`** (24 args): `(boot live-boot radio live-radio att live-att pgen live-pgen sess live-sess sep live-sep rpep live-rpep dep live-dep now-ms exp-ms led-class led-hw-qual led-rb ui-ind rfkill quarantined)`.
- **R16 `os-wl-ble-att-ok`** (31 args): `(dir cap-active anc-alive boot-eq att-eq conn-eq sec-gen-eq db-eq owner-eq gen-eq slot-ep-eq req-match now-ms lease-exp enc-link enc-key-size link-sec cap-min-sec op-bit cap-ops svc-match mtu cap-max-mtu bytes-used req-len byte-quota dom-hwm dom-fhwm dom-sinks rfkill quarantined)`.
- **R17 `os-wl-wpan-tx-ok`** (9 args): `(sec-level req-sec-level tx-fc persistent-tx-ctr-ok key-prov-ok pan-match peer-known rfkill quarantined)`.
- **R20 `os-wl-wwan-pdn-ok`** (15 args): `(apn-match basic-connect-cid reg-state roaming-allowed roaming-consent plmn-consent-match reg-gen-eq pdn-gen-eq pkt-family-ok bytes-used pkt-len metered-quota mtu rfkill quarantined)`.
- **R21 `os-wl-route-ifc-ok`** (5 args): `(ifc-owe ifc-wwan dir-inbound-new req-zone req-tls-mode)`.
- **R22 `os-wl-tx-emit-ok`** (16 args): `(tx-phase cmd-class radio-state fw-qualified reset-inc-eq att-eq rf-ep-eq link-gen-eq link-up scan-permit-ok uses-entropy ent-restore-match ent-reseed-match len-ok term-latch quarantined)`.
- **R23 `os-wl-profile-matrix-ok`** (2 args): `(profile-id wl-flags)`.

### 3.2 Frozen AlienKey Vault Roots (`lib/os_vault_access.aln`)

- **R01 `os-vlt-valid-id-p`** (1 arg): `(x)` -> `1 <= x <= 4503599627370495`.
- **R03 `os-vlt-flag-p`** (1 arg): `(x)` -> `x == 0 || x == 1`.
- **R04 `os-vlt-lease-time-ok`** (2 args): `(now-ms exp-ms)` (transitively called by R11, R17).
- **Private helper `os-vlt-action-receipt-ok`** (14 args, transitively extracted via R08, R15).
- **R05 `os-vlt-state-unlocked-ok`** (8 args): `(boot live-boot desktop-state vault-state lock-ep live-lock-ep qstate framed-ro)`.
- **R08 `os-vlt-reveal-ok`** (18 args): `(caller-dom caller-untrusted unlocked-ok cred-kind totp-interval-ok rcpt-valid rcpt-unused rcpt-consumer-dom rcpt-target-kind rcpt-op rcpt-action-match rcpt-entry-match rcpt-boot-eq rcpt-lock-ep-eq rcpt-disp-ep-eq rcpt-decision now-ms rcpt-exp-ms)`.
- **R11 `os-vlt-lease-live-ok`** (27 args): `(boot live-boot lock-ep live-lock-ep disp-ep live-disp-ep policy-ep live-policy-ep lease-active agent-dom live-agent-dom agent-gen live-agent-gen entry-id live-entry-id policy-ver live-policy-ver lease-mode req-mode used-cnt max-uses now-ms exp-ms desktop-state vault-state qstate framed-ro)`.
- **R15 `os-vlt-os-cred-use-ok`** (18 args): `(caller-dom unlocked-ok cred-kind obj-id-match op-auth rcpt-valid rcpt-unused rcpt-consumer-dom rcpt-target-kind rcpt-op rcpt-action-match rcpt-entry-match rcpt-boot-eq rcpt-lock-ep-eq rcpt-disp-ep-eq rcpt-decision now-ms rcpt-exp-ms)`.
- **R16 `os-vlt-profile-matrix-ok`** (5 args): `(profile-id has-vault-mod has-net-grant-vaultd tpm-backed wasm-disclosed)`.
- **R17 `os-vlt-publish-commit-ok`** (35 args): `(pub-state boot live-boot lock-ep live-lock-ep disp-ep live-disp-ep desktop-state vault-state qstate framed-ro lease-revoked now-ms lease-exp-ms agent-dom live-agent-dom agent-gen live-agent-gen broker-gen live-broker-gen entry-id live-entry-id policy-ver live-policy-ver policy-ep live-policy-ep target-dom live-target-dom target-gen live-target-gen sink-ep live-sink-ep lease-mode req-mode totp-step-eq)`.

### 3.3 Frozen AlienFS & Boot Roots Reused in V2 (`lib/os_access.aln`, `lib/os_boot_access.aln`)

- **`acc/os-acc-hwm-next`** (8 args, `lib/os_access.aln:230`): `(cur-hwm cur-fhwm cur-sinks obj-cls origin-foreign obj-sinks caller-dom obj-owner)` -> computes `ns = fxand cur-sinks obj-sinks`, packed as `nh + nf*16 + ns*256`.
- **`acc/os-acc-egress-allowed-core`** (19 args, `lib/os_access.aln:278`): `(cap-active anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen cap-obj-ep live-obj-ep cap-slot-ep live-slot-ep cap-sinks dom-hwm dom-fhwm dom-sinks-ceil req-sink now-ms lease-exp)` -> calls `os-acc-sink-gate-ok(cap-sinks, dom-hwm, dom-fhwm, dom-sinks-ceil, req-sink)`, which requires `(fxand dom-sinks-ceil req-sink) == req-sink`.
- **`acc/os-acc-fs-allowed-core`** (43 args, `lib/os_access.aln:433`): `(cap-active obj-erased anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen cap-obj-ep live-obj-ep cap-slot-ep live-slot-ep cap-space target-space cap-obj-id target-obj-id cap-grantor cap-pol-ep obj-pol-ep cap-ops cap-types cap-sinks cap-flags cap-max-cls conf-cls sealed new-cls new-sealed old-sinks new-sinks old-foreign new-foreign space-min-cls dom-hwm dom-fhwm dom-sinks-ceil obj-owner obj-type scope-ok req-op now-ms lease-exp)`.
- **`ba/os-ba-valid-id-p`** (1 arg, `lib/os_boot_access.aln`): `(x)` -> `1 <= x <= 4503599627370495`.

---

## 4. `lib/os_whole_access.aln` V2: Complete Frozen ABI & Normative Specification

### 4.1 Closed V2 Encodings (V1 Constants Strictly Preserved)

All V1 constants remain **unchanged**: `WC-ROOT-COUNT = 20`, `WC-PATH-RENDER..LOOPBACK = 1..5`, `WC-SUB-FS..DEV = 1..8`, `WC-HELD-FS-SPACE..KS-PRIV = 1..131072`, `WC-HELD-MAX = 262143`, `WC-HELD-PRIV = 192544`, `WC-OP-* = 1..9`.

V2 appends:

- **Root count:** `WC-ROOT-COUNT-V2 = 33` (Roots `1..20` V1 + Roots `21..33` V2).
- **Enumerated Vault Declassification Path (`PREREQ-REG`):**
  - `WC-PATH-VAULT-BLIND = 6`: the single explicit vault blind-injection boundary (`os-wc-v2-path-sink(6) = 0`, never an AlienFS raw-byte egress sink; paths `1..5` delegate identically to V1 `os-wc-path-sink`).
- **Extended Subsystem Bits:**
  - `WC-SUB-WL = 16` (bit 4), `WC-SUB-VLT = 32` (bit 5), `WC-SUB-V2-MAX = 63`, plus ext-pair mask `subs-ext in 0..3` (`1 = Wireless`, `2 = Vault`) for Roots `32..33`.
- **Extended 24-bit Held-Authority Mask (`held-v2 in 0..16777215`):**
  - Bits `0..17`: identical to V1 `WC-HELD-*`.
  - `WC-HELD-WL-RADIO = 262144` (bit 18, privileged: wireless radio driver only).
  - `WC-HELD-WL-SCAN = 524288` (bit 19: wireless scan permit holder).
  - `WC-HELD-WL-BLE-ATT = 1048576` (bit 20: BLE ATT client cap).
  - `WC-HELD-VAULT-SECRET = 2097152` (bit 21, privileged: `dom = 18 vaultd` ONLY; exact `PREREQ-REG` symbol).
  - `WC-HELD-VLT-UI = 4194304` (bit 22, privileged: `dom = 19 alien-key` ONLY).
  - `WC-HELD-VLT-LEASE = 8388608` (bit 23: blind `VaultAuthLease` agent handle).
  - `WC-HELD-V2-MAX = 16777215` (`2^24 - 1`).
  - `WC-HELD-V2-PRIV = 6746144` (`192544 + 262144 + 2097152 + 4194304`).
  - Named subsystem & role exclusion masks (verified algebraically in Lean from bit definitions, never opaque literals):
    - `WC-HELD-MASK-FS = 7` (bits `0..2`)
    - `WC-HELD-MASK-NET = 56` (bits `3..5`)
    - `WC-HELD-MASK-UI = 4032` (bits `6..11`)
    - `WC-HELD-MASK-DEV = 61440` (bits `12..15`)
    - `WC-HELD-MASK-KS = 196608` (bits `16..17`)
    - `WC-HELD-MASK-WL = 1835008` (bits `18..20`)
    - `WC-HELD-MASK-VLT = 14680064` (bits `21..23`)
    - `WC-HELD-WL-DRV-FORBID = 16453631` (`FS + NET + UI + KS + WL-SCAN + WL-BLE-ATT + VLT`, exact complement of `DEV | WL-RADIO` in `0..16777215`)
    - `WC-HELD-VLT-SPC-FORBID = 14614520` (`NET + UI + DEV + KS-PRIV + WL + VLT-UI + VLT-LEASE`, exact complement of `FS | KS-USE | VAULT-SECRET` in `0..16777215`)
    - `WC-HELD-VLT-UI-FORBID = 12578879` (`FS + NET + DEV + KS + WL + VAULT-SECRET + VLT-LEASE`, exact complement of `UI | VLT-UI` in `0..16777215`)
    - `WC-HELD-VLT-OS-FORBID = 12845056` (`WL-RADIO + VLT-UI + VLT-LEASE`)
- **Reserved Principal & Vault Space Constants:**
  - `WC-DOM-VAULTD = 18`, `WC-DOM-VAULT-UI = 19`, `WC-VLT-SPACE-ID = 4`, `WC-VLT-SPACE-CLS = 3`, `WC-VLT-SPACE-SINK-MASK = 1`.

### 4.2 Internal Pure Scalar Tier-Profile Maps & Helpers (Canonical Tiers `0..11`)

Every V2 operational root takes the canonical Whole-OS `tier` (`0..11`, matching `lib/os_vault_profiles.aln` and `lib/os_whole_ceilings.aln`) and maps it internally via pure extracted scalar helpers (zero free profile spoofing):

- **`os-wc-tier-wl-profile(tier)`** (`0..11 -> 0..5`, `-1` out of range):
  - `tier 0 (T0)` -> `0` (`wl_flags = 0`)
  - `tier 1 (T1)` -> `1` (`wl_flags = 0`)
  - `tier 2 (T1-Enc)` -> `1` (`wl_flags = 0`)
  - `tier 3 (T1-TLS)` -> `2` (`wl_flags = 0`)
  - `tier 4 (T2)` -> `3` (`wl_flags = 0`)
  - `tier 5 (T3-Wasm)` -> `4` (`wl_flags = 0`)
  - `tier 6 (T3-HW)` -> `5` (`wl_flags in 0..15`)
  - `tier 7 (Stage-1)` -> `0` (`wl_flags = 0`)
  - `tier 8 (Browser-Cold)` -> `4` (`wl_flags = 0`)
  - `tier 9 (T1-UDP)` -> `1` (`wl_flags = 0`)
  - `tier 10 (T2-TPM)` -> `3` (`wl_flags = 0`)
  - `tier 11 (T2-Testbed)` -> `3` (`wl_flags = 0`)
  - Any other `tier` -> `-1` (rejected by `os-wl-profile-matrix-ok`).
- **`os-wc-tier-vlt-profile(tier)`** (`0..11 -> 0..11`, `-1` out of range): identity on `0..11`, `-1` otherwise (exact match with `os-vlt-profile-matrix-ok`: headless/Stage-1/Browser-Cold tiers `0, 1, 2, 3, 7, 8, 9` require `has_vault_mod = 0`; `4, 6, 11` require `has_vault_mod = 1, tpm = 0, wasm = 0`; `5` requires `has_vault_mod = 1, tpm = 0, wasm = 1`; `10` requires `has_vault_mod = 1, tpm = 1, wasm = 0`).
- **`os-wc-held-v2-valid-p(held-v2)`:** `(and (fx>= held-v2 0) (fx<= held-v2 16777215))`.
- **`os-wc-blind-agent-dom-p(dom)`:** `(and (or (and (fx>= dom 4) (fx<= dom 13)) (and (fx>= dom 64) (fx<= dom 1048575))) (not (fx= dom 5)))` (excludes `1, 2, 3, 5, 14..63`, including `14, 17, 18, 19, 43`).
- **`os-wc-blind-target-ok(lease-mode, target-dom, target-held-v2, agent-dom)`:**
  - `lease-mode in {1, 2, 3}` (Browser): `(fx= target-dom 5)` (`AlienBrowser`)
  - `lease-mode == 4` (AlienNet): `(fx= target-dom 17)` (`netstack`)
  - `lease-mode == 5` (Certified App): `(and (os-wc-blind-agent-dom-p target-dom) (not (fx= target-dom agent-dom)) (os-wc-held-v2-valid-p target-held-v2) (fx= (fxand target-held-v2 8388608) 0) (fx= (fxand target-held-v2 6746144) 0))` (non-agent, unprivileged target domain; app-sink certification is enforced alongside by frozen `os-vlt-blind-app-ok` at the runtime adapter)
  - Any other `lease-mode`: `nil`.
- **`os-wc-v2-path-sink(path)`:** returns `0` for `path = 6` (`WC-PATH-VAULT-BLIND`), delegates to V1 `os-wc-path-sink(path)` for `1..5`, else `0`.

### 4.3 Authoritative Specification of Roots `21..33` (Exact Signatures & Arities)

Every arity below matches its printed parameter tuple exactly, and all 13 roots are `<= 49` scalar parameters (matching V1's already-extracted 49-arg `os-wc-flow-transfer-ok`).

- **Root 21: `os-wc-wl-driver-containment-ok` (4 args)**
  - Signature: `(dom-id held-v2 net-recv-ok single-iso-grp)`
  - Semantics: `os-wc-held-v2-valid-p(held-v2)`, `dom-id` not in `{1, 2, 3, 14, 17, 18, 19, 43}`, `(fxand held-v2 262144) == 262144` (`WC-HELD-WL-RADIO`), `(fxand held-v2 16453631) == 0` (`WC-HELD-WL-DRV-FORBID`: zero FS, Net, UI, KS, Scan, BLE-ATT, Vault; HW-HAL `DEV` bits permitted subject to `single-iso-grp = 1` and HW-HAL/`AOSWL1` per-radio binding), AND `wl/os-wl-driver-role-ok(dom-id, 0, 0, 0, net-recv-ok, single-iso-grp)`.
- **Root 22: `os-wc-wl-tx-route-ok` (33 args)**
  - Signature: `(tier wl-flags req-wl-bit caller-dom held-v2 net-recv-ok single-iso-grp global-rfkill radio-state quarantined term-latch tx-phase cmd-class fw-qualified reset-inc live-reset-inc att live-att rf-ep live-rf-ep link-gen live-link-gen link-up scan-permit-ok uses-entropy ent-restore-match ent-reseed-match len-ok link-auth-mode live-link-auth-mode dir-inbound-new req-zone req-tls-mode)`
  - Semantics:
    - `wl/os-wl-profile-matrix-ok(os-wc-tier-wl-profile(tier), wl-flags)`, `req-wl-bit in {1, 2, 4, 8}`, `(fxand wl-flags req-wl-bit) == req-wl-bit`.
    - `os-wc-wl-driver-containment-ok(caller-dom, held-v2, net-recv-ok, single-iso-grp)` (uses live `net-recv-ok` and `single-iso-grp`, never hardcoded!).
    - `wl/os-wl-flag-p(global-rfkill)` AND `(fx= global-rfkill 0)` (global RF-kill blocks ALL phases including `tx-phase = 0` `REQUAL-INIT`).
    - When `tx-phase != 0`: `wl/os-wl-rfkill-clear-p(global-rfkill, radio-state, quarantined, term-latch)`.
    - Valid IDs on `live-reset-inc`, `live-att`, `live-rf-ep`, `live-link-gen`; inline equalities `ri-eq`, `att-eq`, `rf-eq`, `lg-eq`.
    - Calls `wl/os-wl-tx-emit-ok(tx-phase, cmd-class, radio-state, fw-qualified, ri-eq, att-eq, rf-eq, lg-eq, link-up, scan-permit-ok, uses-entropy, ent-restore-match, ent-reseed-match, len-ok, term-latch, quarantined)`.
    - Phase-scoped disjoint link-auth encoding (derived by the adapter from the same kernel-owned radio and live link context as `req-wl-bit` and `link-gen`):
      - For `tx-phase in {0, 1}` (`REQUAL-INIT` / `PRE-LINK-CTRL`, before association completes): require `link-auth-mode == 0` AND `live-link-auth-mode == 0`.
      - For `tx-phase == 2` (`DATA`) and `req-wl-bit == 1` (Wi-Fi): require `link-auth-mode in {1, 2}` (`1 = WPA3-SAE`, `2 = OWE`), `live-link-auth-mode in {1, 2}`, and `link-auth-mode == live-link-auth-mode`.
      - For `tx-phase == 2` (`DATA`) and `req-wl-bit != 1`: require `link-auth-mode == 0` AND `live-link-auth-mode == 0`.
      - Derive `ifc-wwan = if (fx= req-wl-bit 8) 1 0` and `ifc-owe = if (and (fx= req-wl-bit 1) (fx= live-link-auth-mode 2)) 1 0`. When `tx-phase == 2`, call `wl/os-wl-route-ifc-ok(ifc-owe, ifc-wwan, dir-inbound-new, req-zone, req-tls-mode)`.
- **Root 23: `os-wc-wl-scan-gate-ok` (30 args)**
  - Signature: `(tier wl-flags caller-dom held-v2 radio-state term-latch boot live-boot radio live-radio att live-att pgen live-pgen sess live-sess sep live-sep rpep live-rpep dep live-dep now-ms exp-ms led-class led-hw-qual led-rb ui-ind rfkill quarantined)`
  - Semantics: `wl/os-wl-profile-matrix-ok(os-wc-tier-wl-profile(tier), wl-flags)`, `(fxand wl-flags 1) == 1`, `wl/os-wl-valid-id-p(caller-dom)`, `caller-dom not in {18, 19}`, `os-wc-held-v2-valid-p(held-v2)`, `(fxand held-v2 524288) == 524288` (`WC-HELD-WL-SCAN`), `(fxand held-v2 14680064) == 0` (0 Vault bits), `wl/os-wl-rfkill-clear-p(rfkill, radio-state, quarantined, term-latch)`, AND `wl/os-wl-scan-admit-ok(boot live-boot radio live-radio att live-att pgen live-pgen sess live-sess sep live-sep rpep live-rpep dep live-dep now-ms exp-ms led-class led-hw-qual led-rb ui-ind rfkill quarantined)`.
- **Root 24: `os-wc-wl-wpan-gate-ok` (21 args)**
  - Signature: `(tier wl-flags caller-dom held-v2 net-recv-ok single-iso-grp radio-state term-latch att live-att rf-ep live-rf-ep sec-level req-sec-level tx-fc persistent-tx-ctr-ok key-prov-ok pan-match peer-known rfkill quarantined)`
  - Semantics: `wl/os-wl-profile-matrix-ok(os-wc-tier-wl-profile(tier), wl-flags)`, `(fxand wl-flags 4) == 4`, `os-wc-wl-driver-containment-ok(caller-dom, held-v2, net-recv-ok, single-iso-grp)`, `wl/os-wl-rfkill-clear-p(rfkill, radio-state, quarantined, term-latch)`, `wl/os-wl-valid-id-p(live-att)`, `fx= att live-att`, `wl/os-wl-valid-id-p(live-rf-ep)`, `fx= rf-ep live-rf-ep`, AND `wl/os-wl-wpan-tx-ok(sec-level, req-sec-level, tx-fc, persistent-tx-ctr-ok, key-prov-ok, pan-match, peer-known, rfkill, quarantined)`. (Supplements final TX gate Root 22.)
- **Root 25: `os-wc-wl-wwan-gate-ok` (32 args)**
  - Signature: `(tier wl-flags caller-dom held-v2 net-recv-ok single-iso-grp radio-state term-latch att live-att rf-ep live-rf-ep apn-match basic-connect-cid reg-state roaming-allowed roaming-consent plmn-consent-match reg-gen live-reg-gen pdn-gen live-pdn-gen pkt-family-ok bytes-used pkt-len metered-quota mtu dir-inbound-new req-zone req-tls-mode rfkill quarantined)`
  - Semantics: `wl/os-wl-profile-matrix-ok(os-wc-tier-wl-profile(tier), wl-flags)`, `(fxand wl-flags 8) == 8`, `os-wc-wl-driver-containment-ok(caller-dom, held-v2, net-recv-ok, single-iso-grp)`, `wl/os-wl-rfkill-clear-p(rfkill, radio-state, quarantined, term-latch)`, valid IDs & equalities on `(att, live-att)`, `(rf-ep, live-rf-ep)`, `(reg-gen, live-reg-gen)`, `(pdn-gen, live-pdn-gen)`, `wl/os-wl-wwan-pdn-ok(...)`, AND `wl/os-wl-route-ifc-ok(0, 1, dir-inbound-new, req-zone, req-tls-mode)`. (Supplements final TX gate Root 22.)
- **Root 26: `os-wc-wl-ble-att-gate-ok` (41 args)**
  - Signature: `(tier wl-flags caller-dom held-v2 radio-state term-latch boot live-boot att live-att rf-ep live-rf-ep dir cap-active anc-alive conn-eq sec-gen-eq db-eq owner-eq gen-eq slot-ep-eq req-match now-ms lease-exp enc-link enc-key-size link-sec cap-min-sec op-bit cap-ops svc-match mtu cap-max-mtu bytes-used req-len byte-quota dom-hwm dom-fhwm dom-sinks rfkill quarantined)`
  - Semantics: `wl/os-wl-profile-matrix-ok(os-wc-tier-wl-profile(tier), wl-flags)`, `(fxand wl-flags 2) == 2`, `wl/os-wl-valid-id-p(caller-dom)`, `caller-dom not in {18, 19}`, `os-wc-held-v2-valid-p(held-v2)`, `(fxand held-v2 1048576) == 1048576`, `(fxand held-v2 14680064) == 0`, `wl/os-wl-rfkill-clear-p(rfkill, radio-state, quarantined, term-latch)`, valid IDs on `live-boot`, `live-att`, `live-rf-ep` with inline `boot-eq`, `att-eq` and `fx= rf-ep live-rf-ep`, AND `wl/os-wl-ble-att-ok(dir, cap-active, anc-alive, boot-eq, att-eq, conn-eq, sec-gen-eq, db-eq, owner-eq, gen-eq, slot-ep-eq, req-match, now-ms, lease-exp, enc-link, enc-key-size, link-sec, cap-min-sec, op-bit, cap-ops, svc-match, mtu, cap-max-mtu, bytes-used, req-len, byte-quota, dom-hwm, dom-fhwm, dom-sinks, rfkill, quarantined)`.
- **Root 27: `os-wc-vault-space-isolation-ok` (49 args, exact match to V1's 49-arg `os-wc-flow-transfer-ok`)**
  - Signature (6 V2 args + exact 43 args of `acc/os-acc-fs-allowed-core`):
    `(tier tpm-backed wasm-disclosed held-v2 cap-kind cap-meta cap-active obj-erased anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen cap-obj-ep live-obj-ep cap-slot-ep live-slot-ep cap-space target-space cap-obj-id target-obj-id cap-grantor cap-pol-ep obj-pol-ep cap-ops cap-types cap-sinks cap-flags cap-max-cls conf-cls sealed new-cls new-sealed old-sinks new-sinks old-foreign new-foreign space-min-cls dom-hwm dom-fhwm dom-sinks-ceil obj-owner obj-type scope-ok req-op now-ms lease-exp)`
  - Semantics:
    - `vlt/os-vlt-profile-matrix-ok(os-wc-tier-vlt-profile(tier), 1, 0, tpm-backed, wasm-disclosed)`.
    - Pinned `user_vault` Space identity matching auditor: `(fx= target-space 4)` AND `(fx= cap-space 4)` (`WC-VLT-SPACE-ID`).
    - Exclusive `vaultd` principal & held mask: `(fx= caller-dom 18)`, `(fx= obj-owner 18)`, `os-wc-held-v2-valid-p(held-v2)`, `(fxand held-v2 2097152) == 2097152` (`WC-HELD-VAULT-SECRET`), `(fxand held-v2 14614520) == 0` (`WC-HELD-VLT-SPC-FORBID`: zero Net, UI, Dev, `KS-PRIV`, Wireless, `VLT-UI`, `VLT-LEASE`).
    - Confidentiality & local-only sink floor: `(fx= space-min-cls 3)`, `(fx= conf-cls 3)`, `(fx= new-cls 3)`, `(fx= cap-sinks 1)`, `(fx= old-sinks 1)`, `(fx= new-sinks 1)`, `(fx= cap-meta 0)`.
    - Calls `os-wc-fs-within-p(cap-kind, cap-space, cap-ops, cap-types, cap-sinks, cap-meta, cap-max-cls, 4, 1, 63, 4095, 1, 0, 3)`.
    - Calls `acc/os-acc-fs-allowed-core` directly over all 43 verbatim arguments.
- **Root 28: `os-wc-vault-blind-lease-ok` (32 args)**
  - Signature: `(tier tpm-backed wasm-disclosed held-v2 path boot live-boot lock-ep live-lock-ep disp-ep live-disp-ep policy-ep live-policy-ep lease-active agent-dom live-agent-dom agent-gen live-agent-gen entry-id live-entry-id policy-ver live-policy-ver lease-mode req-mode used-cnt max-uses now-ms exp-ms desktop-state vault-state qstate framed-ro)`
  - Semantics: `(fx= path 6)` (`WC-PATH-VAULT-BLIND`), `vlt/os-vlt-profile-matrix-ok(os-wc-tier-vlt-profile(tier), 1, 0, tpm-backed, wasm-disclosed)`, `os-wc-blind-agent-dom-p(agent-dom)`, `os-wc-held-v2-valid-p(held-v2)`, `(fxand held-v2 8388608) == 8388608` (`WC-HELD-VLT-LEASE`), `(fxand held-v2 6746144) == 0` (zero `WC-HELD-V2-PRIV`), `vlt/os-vlt-state-unlocked-ok(boot, live-boot, desktop-state, vault-state, lock-ep, live-lock-ep, qstate, framed-ro)`, AND `vlt/os-vlt-lease-live-ok(...)` (27 args).
- **Root 29: `os-wc-vault-blind-commit-ok` (41 args)**
  - Signature: `(tier tpm-backed wasm-disclosed held-v2 target-held-v2 path pub-state boot live-boot lock-ep live-lock-ep disp-ep live-disp-ep desktop-state vault-state qstate framed-ro lease-revoked now-ms lease-exp-ms agent-dom live-agent-dom agent-gen live-agent-gen broker-gen live-broker-gen entry-id live-entry-id policy-ver live-policy-ver policy-ep live-policy-ep target-dom live-target-dom target-gen live-target-gen sink-ep live-sink-ep lease-mode req-mode totp-step-eq)`
  - Semantics: `(fx= path 6)`, `vlt/os-vlt-profile-matrix-ok(os-wc-tier-vlt-profile(tier), 1, 0, tpm-backed, wasm-disclosed)`, `os-wc-blind-agent-dom-p(agent-dom)`, `os-wc-held-v2-valid-p(held-v2)`, `(fxand held-v2 8388608) == 8388608`, `(fxand held-v2 6746144) == 0`, **`os-wc-blind-target-ok(lease-mode, target-dom, target-held-v2, agent-dom)`** (binds modes `1..3` to `target-dom = 5`, mode `4` to `target-dom = 17`, mode `5` to an unprivileged non-agent app domain with `target-held-v2 & (VLT-LEASE | V2-PRIV) == 0`), AND `vlt/os-vlt-publish-commit-ok(...)` (35 args).
- **Root 30: `os-wc-vault-ui-reveal-ok` (28 args)**
  - Signature: `(tier tpm-backed wasm-disclosed held-v2 rcpt-boot live-boot desktop-state vault-state rcpt-lock-ep live-lock-ep rcpt-disp-ep live-disp-ep qstate framed-ro caller-dom caller-untrusted cred-kind totp-interval-ok rcpt-valid rcpt-unused rcpt-consumer-dom rcpt-target-kind rcpt-op rcpt-action-match rcpt-entry-match rcpt-decision now-ms rcpt-exp-ms)`
  - Semantics: `rcpt-boot`, `rcpt-lock-ep`, and `rcpt-disp-ep` are normatively the exact epoch fields stored inside the consumed `SYSTGT-VAULT-ACTION (7)` receipt. Enforces `vlt/os-vlt-profile-matrix-ok(os-wc-tier-vlt-profile(tier), 1, 0, tpm-backed, wasm-disclosed)`, `os-wc-held-v2-valid-p(held-v2)`, `(fxand held-v2 4194304) == 4194304` (`WC-HELD-VLT-UI`), **`(fxand held-v2 12578879) == 0`** (`WC-HELD-VLT-UI-FORBID`: zero FS, Net, Dev, KS, WL, `VAULT-SECRET`, `VLT-LEASE`), `vlt/os-vlt-state-unlocked-ok(rcpt-boot, live-boot, desktop-state, vault-state, rcpt-lock-ep, live-lock-ep, qstate, framed-ro)`, `vlt/os-vlt-valid-id-p(live-disp-ep)`, `(fx= rcpt-disp-ep live-disp-ep)`, AND `vlt/os-vlt-reveal-ok(caller-dom, caller-untrusted, 1, cred-kind, totp-interval-ok, rcpt-valid, rcpt-unused, rcpt-consumer-dom, rcpt-target-kind, rcpt-op, rcpt-action-match, rcpt-entry-match, 1, 1, 1, rcpt-decision, now-ms, rcpt-exp-ms)`.
- **Root 31: `os-wc-vault-os-cred-ok` (28 args)**
  - Signature: `(tier tpm-backed wasm-disclosed held-v2 rcpt-boot live-boot desktop-state vault-state rcpt-lock-ep live-lock-ep rcpt-disp-ep live-disp-ep qstate framed-ro caller-dom cred-kind obj-id-match op-auth rcpt-valid rcpt-unused rcpt-consumer-dom rcpt-target-kind rcpt-op rcpt-action-match rcpt-entry-match rcpt-decision now-ms rcpt-exp-ms)`
  - Semantics: `rcpt-boot`, `rcpt-lock-ep`, and `rcpt-disp-ep` are the receipt's stored epochs (on `cred-kind = 4`, the exact consumed `SYSTGT-VAULT-ACTION` receipt; on `cred-kind in 1..3`, the kernel-minted live session tuple). Enforces `vlt/os-vlt-profile-matrix-ok(os-wc-tier-vlt-profile(tier), 1, 0, tpm-backed, wasm-disclosed)`, `os-wc-held-v2-valid-p(held-v2)`, **`(fxand held-v2 12845056) == 0`** (`WC-HELD-VLT-OS-FORBID`: zero `WL-RADIO`, `VLT-UI`, `VLT-LEASE`), `vlt/os-vlt-state-unlocked-ok(rcpt-boot, live-boot, desktop-state, vault-state, rcpt-lock-ep, live-lock-ep, qstate, framed-ro)`, `vlt/os-vlt-valid-id-p(live-disp-ep)`, `(fx= rcpt-disp-ep live-disp-ep)`, AND `vlt/os-vlt-os-cred-use-ok(caller-dom, 1, cred-kind, obj-id-match, op-auth, rcpt-valid, rcpt-unused, rcpt-consumer-dom, rcpt-target-kind, rcpt-op, rcpt-action-match, rcpt-entry-match, 1, 1, 1, rcpt-decision, now-ms, rcpt-exp-ms)`.
- **Root 32: `os-wc-v2-ext-coherent-p` (28 args)**
  - Signature: `(subs-ext caller-dom caller-gen live-boot launch-boot launch-gen wl-boot wl-radio-id wl-att wl-rf-ep live-wl-radio-id live-wl-att live-wl-rf-ep wl-rfkill wl-radio-state wl-quar wl-term vlt-boot vlt-lock-ep vlt-disp-ep vlt-pol-ep live-vlt-lock-ep live-vlt-disp-ep live-vlt-pol-ep vlt-desk-st vlt-state vlt-qstate vlt-framed-ro)`
  - Semantics:
    - `0 <= subs-ext <= 3`, `ba/os-ba-valid-id-p` on `caller-dom`, `caller-gen`, `live-boot`, `launch-boot == live-boot`, `launch-gen == caller-gen`.
    - Live counters `live-wl-radio-id`, `live-wl-att`, `live-wl-rf-ep`, `live-vlt-lock-ep`, `live-vlt-disp-ep`, `live-vlt-pol-ep` are always valid positive IDs (`>= 1`).
    - When `(fxand subs-ext 1) == 1`: `wl-boot == live-boot`, `wl-radio-id == live-wl-radio-id`, `wl-att == live-wl-att`, `wl-rf-ep == live-wl-rf-ep`, `wl/os-wl-rfkill-clear-p(wl-rfkill, wl-radio-state, wl-quar, wl-term)`. When absent (`0`): `wl-boot = wl-radio-id = wl-att = wl-rf-ep = wl-rfkill = wl-radio-state = wl-quar = wl-term = 0`.
    - When `(fxand subs-ext 2) == 2`: `vlt/os-vlt-state-unlocked-ok(vlt-boot, live-boot, vlt-desk-st, vlt-state, vlt-lock-ep, live-vlt-lock-ep, vlt-qstate, vlt-framed-ro)`, `vlt-disp-ep == live-vlt-disp-ep`, `vlt-pol-ep == live-vlt-pol-ep`. When absent (`0`): `vlt-boot = vlt-lock-ep = vlt-disp-ep = vlt-pol-ep = vlt-desk-st = vlt-state = vlt-qstate = vlt-framed-ro = 0`.
- **Root 33: `os-wc-v2-ext-epoch-revokes-p` (15 args)**
  - Signature: `(subs-ext boot1 gen1 wl-att1 wl-rf-ep1 vlt-lock-ep1 vlt-disp-ep1 vlt-pol-ep1 boot2 gen2 wl-att2 wl-rf-ep2 vlt-lock-ep2 vlt-disp-ep2 vlt-pol-ep2)`
  - Semantics: `0 <= subs-ext <= 3`; all 14 live-state counters are valid positive IDs (`1..4503599627370495`); monotone step matching V1 `os-wc-epoch-step-ok`: `boot2 >= boot1`, `(boot2 > boot1 || gen2 >= gen1)` (within a boot `gen` is non-decreasing; across a reboot `boot2 > boot1`, `gen` may reset), AND `>=` on the 5 persistent/monotone Wireless/Vault counters (`wl-att2 >= wl-att1`, `wl-rf-ep2 >= wl-rf-ep1`, `vlt-lock-ep2 >= vlt-lock-ep1`, `vlt-disp-ep2 >= vlt-disp-ep1`, `vlt-pol-ep2 >= vlt-pol-ep1`). Strict revocation holds iff `boot2 > boot1 || gen2 > gen1 || (subs-ext & 1 == 1 && (wl-att2 > wl-att1 || wl-rf-ep2 > wl-rf-ep1)) || (subs-ext & 2 == 2 && (vlt-lock-ep2 > vlt-lock-ep1 || vlt-disp-ep2 > vlt-disp-ep1 || vlt-pol-ep2 > vlt-pol-ep1))`.

---

## 5. Lean 4.36.0 Verification Suite (`bench/verify/os/OsWholeSystemSafetyV2.lean`)

All proofs compile with `lean -DwarningAsError=true` (`Init`-only Lean 4.36.0, `0 sorry`, no user-declared axioms, `0 native_decide`, 100% `#print axioms` audited). `LEAN_PATH` includes `bench/verify/os` and `bench/verify/vault` (read-only).

### 5.1 Definitional `rfl` Composition Bridges (`W5-V2`) & Mask Derivation Lemmas

Every extracted function in `OsWholeSystemExtracted` is module-prefixed (matching V1's namespace convention with zero name collisions) and bridged via `:= rfl` against `OsNetWlExtracted` / `OsVaultExtracted` over the exact transitive callee closure:

- Wireless bridges: `os_wl_valid_id_p`, `os_wl_valid_ts_p`, `os_wl_flag_p`, `os_wl_lease_ok`, `os_wl_rfkill_clear_p`, `os_wl_driver_role_ok`, `os_wl_scan_admit_ok`, `os_wl_ble_att_ok`, `os_wl_wpan_tx_ok`, `os_wl_wwan_pdn_ok`, `os_wl_route_ifc_ok`, `os_wl_tx_emit_ok`, `os_wl_profile_matrix_ok`.
- Vault bridges: `os_vlt_valid_id_p`, `os_vlt_flag_p`, `os_vlt_lease_time_ok`, `os_vlt_action_receipt_ok`, `os_vlt_state_unlocked_ok`, `os_vlt_reveal_ok`, `os_vlt_lease_live_ok`, `os_vlt_os_cred_use_ok`, `os_vlt_profile_matrix_ok`, `os_vlt_publish_commit_ok`.
- Mask derivation lemmas (proved by `decide`/`rfl` from named constants): `mask_wl_drv_forbid_eq` (`16453631`), `mask_vlt_spc_forbid_eq` (`14614520`), `mask_vlt_ui_forbid_eq` (`12578879`), `mask_vlt_os_forbid_eq` (`12845056`), `mask_v2_priv_eq` (`6746144`).

### 5.2 Universal Theorems `W7`, `W8`, and `W9`

- **`W7` (Wireless Cross-Subsystem Containment):**
  - `W7a_wl_driver_isolation`: Root 21 implies `dom not in {1, 2, 3, 14, 17, 18, 19, 43}`, `held & WC_HELD_WL_DRV_FORBID = 0` (zero FS, Net, UI, KS, Scan, BLE-ATT, Vault), `held & 262144 = 262144`, `net_recv_ok = 0`, and `single_iso_grp = 1`.
  - `W7b_wl_wired_wasm_zero_ops`: For every tier `tier in {0, 1, 2, 3, 4, 5, 7, 8, 9, 10, 11}`, ALL five wireless roots (`22..26`) return `false` for EVERY input.
  - `W7c_wl_rfkill_quarantine_latch_blocks_all`: Whenever `global_rfkill = 1 \/ quarantined = 1 \/ term_latch = 1`, ALL five wireless roots (`22..26`, including `tx-phase = 0` on `global_rfkill = 1`) return `false`.
  - `W7d_wl_owe_wwan_route_confined`: In Root 22 (`tx-phase = 2` with `req-wl-bit = 8` OR `(req-wl-bit = 1 /\ live-link-auth-mode = 2)`) and in Root 25 (WWAN PDN), necessarily `dir_inbound_new = 0 /\ req_zone = 3 /\ req_tls_mode >= 1`.
  - `W7e_wl_scan_and_ble_no_vault`: Roots 23 and 26 enforce `caller_dom not in {18, 19}` and `held & WC_HELD_MASK_VLT = 0`.
- **`W8` (AlienKey Vault Non-Disclosure & `vaultd` Isolation):**
  - `W8a_vault_space_vaultd_only`: Root 27 implies `target_space = 4`, `cap_space = 4`, `caller_dom = 18`, `obj_owner = 18`, `held & 2097152 = 2097152`, `held & WC_HELD_VLT_SPC_FORBID = 0` (zero Net, UI, Dev, `KS-PRIV`, WL, `VLT-UI`, `VLT-LEASE`), `cap_meta = 0`, and `tier in {4, 5, 6, 10, 11}`.
  - `W8b_vault_read_to_egress_non_disclosure`: Two-step scalar theorem over frozen `os_access` (under the §1.2 runtime invariant that the reading domain installs the decoded `os-acc-hwm-next` provenance before bytes become visible and supplies it to subsequent egress checks):
    1. Root 27 enforces `conf_cls = 3`, `cap_sinks = 1`, `old_sinks = 1`, `new_sinks = 1`.
    2. For ANY well-formed pre-read domain provenance (`cur_hwm in 0..4`, `cur_fhwm in 0..4`, `cur_sinks in 0..63`, `origin_foreign in 0..1`, valid IDs `caller_dom` & `obj_owner`) and any `user_vault` read (`obj_cls = 3`, `obj_sinks = 1`), whenever `os_acc_hwm_next_typed` succeeds (`>= 0`, which holds unconditionally on well-formed inputs per `lib/os_access.aln:233-245`), its decoded `dom_sinks_ceil = cur_sinks & 1 <= 1`, AND universally over ALL 19 arguments of `os_acc_egress_allowed_core_typed`, whenever `dom_sinks_ceil <= 1` and `req_sink in {2, 4, 8, 16, 32}`, `os_acc_egress_allowed_core_typed ... = false`.
  - `W8c_vault_zero_net_all_tiers`: `os_vlt_profile_matrix_ok_typed` forces `has_net_grant_vaultd = 0` on all profiles, and forces `has_vault_mod = 0` on all headless/Stage-1/Browser-Cold tiers (`0, 1, 2, 3, 7, 8, 9`).
  - `W8d_blind_agent_unprivileged_and_target_bound`: Roots 28 and 29 enforce `path = 6`, `os_wc_v2_path_sink(6) = 0`, `agent_dom in (4, 6..13) U (64..1048575) \ {5}`, `held & WC_HELD_V2_PRIV = 0`, `desktop_state = 1`, `vault_state = 1`, `qstate = 0`, `framed_ro = 0`, AND Root 29 enforces `os_wc_blind_target_ok(lease_mode, target_dom, target_held_v2, agent_dom)` (`1..3 -> 5`, `4 -> 17`, `5 -> unprivileged non-agent target with target_held_v2 & (VLT_LEASE | V2_PRIV) = 0`; app-sink certification is enforced alongside by frozen `os-vlt-blind-app-ok`).
  - `W8e_vault_ui_and_os_separation`: Root 30 enforces `caller_dom = 19`, `held & 4194304 = 4194304`, `held & 12578879 = 0` (zero FS, Net, Dev, KS, WL, `VAULT-SECRET`, `VLT-LEASE`), and forbids OS secrets (`1..4`) and Passkeys (`9`); Root 31 enforces `cred_kind in 1..4`, `caller_dom in {1, 3, 43, 18}`, and `held & 12845056 = 0` (zero `WL-RADIO`, `VLT-UI`, `VLT-LEASE`).
- **`W9` (Seven-Subsystem Coherence, Immediate State Denial, Epoch Revocation & Non-Vacuity):**
  - `W9a_seven_sub_epoch_revokes`: Fix any capability tuple `C` and live states `L1 -> L2` for combined mask `(subs_v1 in 0..15, subs_ext in 0..3)` with `subs_v1 + subs_ext > 0`. If `os_wc_coherent_p_typed(subs_v1, C_v1, L1_v1)` AND `os_wc_v2_ext_coherent_p_typed(subs_ext, C_ext, L1_ext)` hold, AND (`os_wc_epoch_revokes_p_typed(subs_v1, L1_v1, L2_v1)` OR `os_wc_v2_ext_epoch_revokes_p_typed(subs_ext, L1_ext, L2_ext)`), then `not (os_wc_coherent_p_typed(subs_v1, C_v1, L2_v1) /\ os_wc_v2_ext_coherent_p_typed(subs_ext, C_ext, L2_ext))`.
  - `W9a_per_root_live_revocation`: Stated per root and phase holding the minted authority fixed while advancing live counters over every epoch checked by that root:
    - Root 22 (`tx-phase = 0`): advancing `live_reset_inc` or `live_att` falsifies Root 22.
    - Root 22 (`tx-phase in {1, 2}`): advancing `live_att`, `live_rf_ep`, or `live_link_gen` falsifies Root 22.
    - Root 23 (Scan): advancing any of the 8 scan epochs (`live_boot`, `live_radio`, `live_att`, `live_pgen`, `live_sess`, `live_sep`, `live_rpep`, `live_dep`) falsifies Root 23.
    - Root 24 (WPAN): advancing `live_att` or `live_rf_ep` falsifies Root 24.
    - Root 25 (WWAN): advancing `live_att`, `live_rf_ep`, `live_reg_gen`, or `live_pdn_gen` falsifies Root 25.
    - Root 26 (BLE ATT): advancing `live_boot`, `live_att`, or `live_rf_ep` falsifies Root 26.
    - Root 27 (Vault Space): advancing `live_boot`, `caller_gen`, `live_obj_ep`, or `live_slot_ep` unconditionally falsifies Root 27 (via frozen `os-acc-lifecycle-ok`), and advancing `obj_pol_ep` past `cap_pol_ep` falsifies Root 27 on object-scoped operations where `os-acc-fs-allowed-core` checks `cap_pol_ep == obj_pol_ep` (with stale-authority parity probes covering all five fields).
    - Root 28 (Blind lease): advancing `live_boot`, `live_lock_ep`, `live_disp_ep`, `live_policy_ep`, `live_agent_gen`, or `live_policy_ver` falsifies Root 28.
    - Root 29 (Blind commit): advancing `live_boot`, `live_lock_ep`, `live_disp_ep`, `live_policy_ep`, `live_agent_gen`, `live_broker_gen`, `live_policy_ver`, `live_target_gen`, or `live_sink_ep` falsifies Root 29.
    - Root 30 (UI reveal): advancing `live_boot`, `live_lock_ep`, or `live_disp_ep` revokes any fixed consumed receipt issued at the prior epoch.
    - Root 31 (OS cred): advancing `live_boot`, `live_lock_ep`, or `live_disp_ep` revokes any fixed consumed receipt on `cred-kind = 4` and rejects stale session tuples on `cred-kind in {1..3}`.
  - `W9b_immediate_state_denial`: Flipping `wl_rfkill = 1 \/ wl_radio_state != 0 \/ wl_quar = 1 \/ wl_term = 1` (when `subs_ext & 1 = 1`) OR `vlt_desk_st != 1 \/ vlt_state != 1 \/ vlt_qstate != 0 \/ vlt_framed_ro != 0` (when `subs_ext & 2 = 2`) immediately forces `os_wc_v2_ext_coherent_p_typed = false`.
  - `W9c_v2_non_vacuity_and_malformed_reject`: Constructive `decide` positive witnesses for EVERY root `21..33` covering every branch (including `req-wl-bit = 1` at `tx-phase in {0, 1, 2}`, combined `(Root 22 + Root 32)` active-radio witness, `REQUAL-INIT` `tx-phase = 0` witness, `lease-mode in {1, 4, 5}`, `subs-ext in {1, 2, 3}` with `subs-v1 = 0`) AND deny-by-default rejection witnesses for out-of-range `tier`, `held-v2`, `subs-ext`, and `path`.

---

## 6. Build-Time Zero-Lean Auditor (`tools/os_whole_audit.aln`) & `AOSW2`

### 6.1 `AOSW1` vs. Normative `AOSW2` Manifest Grammar & Inventory-Driven Validation

- **`AOSW1` (`version = 1`):** Accepted unchanged for V1 compatibility; rejected under `--require-v2` (never authorizes Wireless or Vault deployments).
- **`AOSW2` (`version = 2`):**
  - Header: `AOSW2 <mode> <tier> <boot> <svn> <arch>` (`tier` in the 5 canonical repository tiers `1, 2, 4, 5, 6`; specialized profiles `T2-TPM = 10` and `T2-Testbed = 11` are verified in `OsWholeSystemSafetyV2` and `bench/verify/vault/` rather than `--canonical` `AOSW2` emission).
  - **Normative V2 Grant Directives** (combined with V1 `FSCAP`, `NETCAP`, `UICAP`, `DEVCAP`, `KSCAP` to compute each domain's exact 24-bit derived `held-v2`):
    - `WLCAP <dom> <bit>`: grants one wireless bit `bit in {262144, 524288, 1048576}` (`WL-RADIO`, `WL-SCAN`, `WL-BLE-ATT`) to `<dom>`. Unknown bit, duplicate `(dom, bit)`, ANY `WLCAP` when `wl_flags == 0`, `WL-SCAN (524288)` when `(wl_flags & 1) == 0` (WLAN disabled), or `WL-BLE-ATT (1048576)` when `(wl_flags & 2) == 0` (BLE disabled) -> `ERR_WOS_WL_CAP`.
    - `VLTCAP <dom> <bit>`: grants one vault bit `bit in {2097152, 4194304, 8388608}` (`VAULT-SECRET`, `VLT-UI`, `VLT-LEASE`) to `<dom>`. Unknown bit, duplicate `(dom, bit)`, or ANY `VLTCAP` when `has_vault_mod == 0` -> `ERR_WOS_VLT_CAP`. Every domain holding `WC-HELD-VLT-LEASE (8388608)` MUST satisfy `os-wc-blind-agent-dom-p(dom)` AND `(held-v2 & 6746144) == 0` (zero privileged bits; otherwise `ERR_WOS_VLT_CAP`).
  - **Unconditional Reserved-Space & Reserved-Principal Guard (Independent of `has_vault_mod`):**
    - On EVERY `AOSW2` manifest (including when `has_vault_mod == 0`), the auditor scans all grant/ceiling tables unconditionally:
      - When `has_vault_mod == 0`: ANY `FSCAP`/`FSCEIL` referencing reserved `space_id = 4` (`user_vault`) fails `ERR_WOS_VLT_SPACE`, ANY grant or ceiling targeting `dom = 18` (`held-v2(18) != 0` or any `dom = 18` row) fails `ERR_WOS_VLT_SPACE`, and ANY grant or ceiling targeting `dom = 19` (`held-v2(19) != 0` or any `dom = 19` row) fails `ERR_WOS_VLT_UI`.
      - When `has_vault_mod == 1`: ONLY `dom = 18` may reference `space_id = 4`, every `FSCAP`/`FSCEIL` on `dom = 18` must target ONLY `space_id = 4`, and any `KSCAP` on `dom = 18` must carry zero supervisor ops (`ops & 56 == 0`; `ERR_WOS_VLT_SPACE` otherwise).
  - **Hardened R1/R2 Code-Review Invariants:**
    - **Declared-domain enforcement (`lib/os_whole_audit_v2.aln`):** Every `WLCAP`, `VLTCAP`, `WL_DRIVER`, and `VAULT_UI` domain MUST be declared in `(principals ...)` or `(apps ...)` (rejecting undeclared doms with `ERR_WOS_WL_CAP` / `ERR_WOS_VLT_CAP` / `ERR_WOS_WL_DRIVER` / `ERR_WOS_VLT_UI`), and when `has_vault_mod == 1`, both `dom = 18` (`vaultd`) and `dom = 19` (`alien-key`) MUST be declared.
    - **Root 21 positive wireless driver identity:** `os-wc-wl-driver-containment-ok` enforces `33 <= dom-id <= 48` with `dom-id != 43` (excluding apps/browser/TCB/daemons), and `WLCAP` restricts `WL-RADIO (262144)` to that exact range.
    - **Root 27 `dom-sinks-ceil = 1` & Space-4 FS-CAP/FS-CEIL parity:** Root 27 directly pins `dom-sinks-ceil = 1` (discharging `W8b_root27_implies_zero_nonlocal_egress` directly from Root 27 = true), and the auditor enforces Root 27 `(kind/kinds = 0/1, sinks = 1, meta = 0, max-cls = 3)` across BOTH `FSCAP` and `FS-CEIL` rows of `dom = 18`.
    - **Root 29 kernel call-site invariant:** On `lease-mode = 5` (blind app IPC), `os-wc-blind-target-ok` requires `target-untrusted = 0` and `target-sink-certified = 1` in addition to `target-dom != agent-dom` and zero `VLT-LEASE | V2-PRIV` on `target-dom`. Both `target-untrusted` and `target-sink-certified` MUST be supplied by the kernel call site from the live domain table (never accepted from the requesting agent).
  - **Bind Digests:**
    - `BIND aoswl1 <64-hex>`: required iff `wl_flags != 0`, forbidden iff `wl_flags == 0` (`ERR_WOS_WL_BIND`). In `--canonical` mode, checked against the pinned `T3-HW` canonical `AOSWL1` SHA-256 (verified by cross-test parity against `os_net_wl_profiles/os-wl-policy-digest-hex`); in `--manifest` consistency mode, validated as canonical lowercase non-zero 64-hex (structural consistency mode, matching V1 `AOSW1` bind semantics).
    - `BIND aosvp1 <64-hex>`: required iff `has_vault_mod == 1`, forbidden iff `has_vault_mod == 0` (`ERR_WOS_VLT_BIND`). In `--canonical` mode, verified directly via crypto-free `os_vault_profiles/vlt-policy-digest-hex`.
  - **Required V2 Policy Directives (Inventory-Driven):**
    - `WL_PROFILE <wl-flags>`: exactly one per `AOSW2` manifest; `profile-id` derived from `<tier>` via `os-wc-tier-wl-profile(tier)` and checked with `wl/os-wl-profile-matrix-ok`.
    - `WL_DRIVER <dom> <net-recv-ok> <single-iso-grp>`: forbidden when `wl_flags == 0`; no duplicates; **inventory completeness**: every domain holding `WC-HELD-WL-RADIO (262144)` in `WLCAP` MUST have a matching `WL_DRIVER` declaration (omitted declaration -> `ERR_WOS_WL_DRIVER`), and every `WL_DRIVER` is checked with Root 21 `os-wc-wl-driver-containment-ok` using its full derived `held-v2`. *(Honest scope: `net-recv-ok = 0` and `single-iso-grp = 1` are manifest-declared platform attestations checked for consistency with the domain's grant inventory, analogous to V1 `AOSW1` launch admission declarations; per-radio physical `DEVCAP`-to-radio resource binding and PCIe/IOMMU hardware topology verification remain with `AOSWL1` `WV1..WV12` and HW-HAL rather than the V2 whole-OS manifest auditor.)*
    - `VAULT_PROFILE <has-vault-mod> <has-net-grant-vaultd> <tpm-backed> <wasm-disclosed>`: exactly one per `AOSW2` manifest; `profile-id` derived from `<tier>` via `os-wc-tier-vlt-profile(tier)`; cross-checked against actual inventory (if `dom = 18` holds ANY `NETCAP`, auditor forces `has-net-grant-vaultd = 1` -> `ERR_WOS_VLT_MATRIX`).
    - `VAULT_SPACE <owner-dom> <space-id> <min-cls> <max-cls> <sinks-mask>`: required iff `has_vault_mod == 1`, forbidden iff `has_vault_mod == 0`, at most one; enforces `owner-dom == 18`, `space-id == 4`, `min-cls == max-cls == 3`, `sinks-mask == 1`, derived `held-v2` of `dom = 18` has `WC-HELD-VAULT-SECRET` and `(held-v2 & 14614520) == 0` (zero Net, UI, Dev, `KS-PRIV`, Wireless, `VLT-UI`, `VLT-LEASE`), every `FSCAP` and `FSCEIL` on `dom = 18` targets ONLY `space_id = 4` (zero access to non-vault Spaces), any `KSCAP` on `dom = 18` carries only app key-use ops (`ops & 56 == 0`, zero supervisor ops), AND no other domain holds `WC-HELD-VAULT-SECRET`.
    - `VAULT_UI <dom>`: required iff `has_vault_mod == 1`, forbidden iff `has_vault_mod == 0`, at most one; enforces `dom == 19`, derived `held-v2` of `dom = 19` has `WC-HELD-VLT-UI` and `(held-v2 & 12578879) == 0`, AND no other domain holds `WC-HELD-VLT-UI`.

### 6.2 Stable V2 Error Codes

- `ERR_WOS_WL_MATRIX`: `WL_PROFILE` missing, duplicated, or fails tier-bound `os-wl-profile-matrix-ok`.
- `ERR_WOS_WL_CAP`: Unknown/duplicate `WLCAP` bit, or any `WLCAP` present when `wl_flags == 0`.
- `ERR_WOS_WL_DRIVER`: `WL_DRIVER` fails Root 21 against full derived `held-v2`, is duplicated, is present when `wl_flags == 0`, or is omitted for a domain holding `WC-HELD-WL-RADIO`.
- `ERR_WOS_WL_BIND`: Missing/malformed `BIND aoswl1` when `wl_flags != 0`, or unexpected `BIND aoswl1` when `wl_flags == 0`.
- `ERR_WOS_VLT_MATRIX`: `VAULT_PROFILE` missing, duplicated, violates tier-bound `os-vlt-profile-matrix-ok`, or contradicts actual `dom = 18` `NETCAP`.
- `ERR_WOS_VLT_CAP`: Unknown/duplicate `VLTCAP` bit, or any `VLTCAP` present when `has_vault_mod == 0`.
- `ERR_WOS_VLT_SPACE`: `VAULT_SPACE` missing/unexpected, violates `owner = 18`, `space_id = 4`, `cls = 3`, `sinks = 1`, `dom = 18` `WC-HELD-VLT-SPC-FORBID` confinement, `dom = 18` holds any grant/ceiling when `has_vault_mod = 0`, `dom = 18` holds an FS grant outside `space_id = 4` or `KS-PRIV` ops, or another domain holds `WC-HELD-VAULT-SECRET` / an FS grant to `space_id = 4`.
- `ERR_WOS_VLT_UI`: `VAULT_UI` missing/unexpected, violates `dom = 19`, `dom = 19` holds any grant/ceiling when `has_vault_mod = 0`, violates `WC-HELD-VLT-UI-FORBID` confinement, or another domain holds `WC-HELD-VLT-UI`.
- `ERR_WOS_VLT_BIND`: Missing/malformed/mismatched `BIND aosvp1` when `has_vault_mod == 1`, or unexpected `BIND aosvp1` when `has_vault_mod == 0`.

---

## 7. Verification Gate and Enumerated Security Mutation Matrix

- **Extraction & Lean 4.36.0 gate:** `build/alien-lean` extracts all 33 roots of `lib/os_whole_access.aln` with zero drift into `OsWholeSystemExtracted.lean`; all five Lean modules compile under `lean -DwarningAsError=true` (`0 sorry`, no user-declared axioms, `0 native_decide`, 100% `#print axioms` audited).
- **Scalar parity (`Alien == Lean`):** Positive witnesses for every branch of Roots `21..33` plus boundary negatives verified across compiled Alien `-O2` and Lean `decide`.
- **Enumerated security mutations (each MUST fail the named gate):**
  - Drop `16453631` mask or `dom != 43` in Root 21 -> breaks `W7a_wl_driver_isolation`.
  - Drop `global-rfkill == 0` on `tx-phase = 0` in Root 22 -> breaks `W7c_wl_rfkill_quarantine_latch_blocks_all`.
  - Drop `ifc-wwan` / `ifc-owe` derivation in Root 22 -> breaks `W7d_wl_owe_wwan_route_confined`.
  - Widen `os-wc-tier-wl-profile(5)` from `4` to `5` -> breaks `W7b_wl_wired_wasm_zero_ops`.
  - Change `12578879` back to `12554303` in Root 30 -> breaks `W8e_vault_ui_and_os_separation` and `mask_vlt_ui_forbid_eq`.
  - Allow `target-dom = 18` in Root 29 -> breaks `W8d_blind_agent_unprivileged_and_target_bound`.
  - Allow `cap-sinks = 33` or `caller-dom = 19` in Root 27 -> breaks `W8a_vault_space_vaultd_only` / `W8b_vault_read_to_egress_non_disclosure`.
  - Drop `live-lock-ep` equality in Root 32 -> breaks `W9a_seven_sub_epoch_revokes`.
- **Negative `AOSW2` auditor probes (31+ probes):** `AOSW1` under `--require-v2`; every V2 error code (`WL_MATRIX`, `WL_CAP`, `WL_DRIVER`, `WL_BIND`, `VLT_MATRIX`, `VLT_CAP`, `VLT_SPACE`, `VLT_UI`, `VLT_BIND`); omitted `WL_DRIVER` for a `WL-RADIO` holder; partial-flags wireless grant (`wl_flags = 1` with `WLCAP <dom> 1048576` BLE ATT -> `ERR_WOS_WL_CAP`); omitted `VAULT_SPACE`/`VAULT_UI` when vault enabled; lingering `WLCAP`/`VLTCAP` when disabled; `VLTCAP 17 8388608` (non-agent lease holder) and `VLT-LEASE` combined with `DEVCAP`; `FSCAP`/`FSCEIL` targeting reserved `space_id = 4` when `has_vault_mod = 0` AND from a non-18 domain when `has_vault_mod = 1`; `dom = 18` `FSCAP` targeting `space_id = 1` both when `has_vault_mod = 0` and when `has_vault_mod = 1` -> `ERR_WOS_VLT_SPACE`; `dom = 19` grant when `has_vault_mod = 0` -> `ERR_WOS_VLT_UI`; `dom = 18` `KSCAP` with supervisor `KS-PRIV` ops -> `ERR_WOS_VLT_SPACE`; `NETCAP` on `dom = 18`; `DEVCAP` on `dom = 19`; duplicate grants and unknown bits; canonical header tier-to-profile parity (`tier 6 -> wl_profile 5`, `tier 5 -> wl_profile 4`).
- **Modularity & zero-crypto gate:** `tests/run_os_fs_modularity_test.aln` verifies `0 B` delta on `T0`, `T1`, `T1-Enc`, Stage-1; transitive import closure of `tools/os_whole_audit.aln` has `0` `lib/crypto*` modules; `make verify-os-whole-access`, `make test-os-whole-access`, `make test-os-vault`, `make check-test-hygiene`, `tools/scripts/sync-doc-links.aln --check`, and `alien-test --only 0` all PASS.

---

## 8. Delivery Plan

- **Step 1 (3-Way Design Review):** Unanimous `APPROVE` from Opus + Sol + Neon on Draft v3.7.
- **Step 2 (`wos-v2-kernel`):** Implement V2 constants, tier maps, and Roots `21..33` in `lib/os_whole_access.aln`; extract `OsWholeSystemExtracted.lean`; prove `W5-V2` `rfl` bridges, mask derivation lemmas, and `W7..W9` in `bench/verify/os/OsWholeSystemSafetyV2.lean`; update `OsWholeSystemObligations.lean`, `docs/README.md`, and `docs/verification-and-security.md`.
- **Step 3 (`wos-v2-audit`):** Extend `lib/os_whole_ceilings.aln` and `tools/os_whole_audit.aln` (`AOSW1` + `AOSW2`, zero crypto); regenerate `AlienOsWholeSystemCert.lean`; extend `tests/run_os_whole_kernel_test.aln` and `tests/os/run_os_whole_*.aln` with 27+ negative/parity/mutation tests and `AOSWL1` digest parity; pass cross-family code review; run full verification gates and land on `origin/main`.
