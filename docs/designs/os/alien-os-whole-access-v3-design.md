# AlienOS Whole-OS Composed Proven Access V3 (`AOSW3`) Design

**Status:** Approved v4.1 (unanimous 3-way adversarial review sign-off: Claude Opus 5.5 APPROVE R4, GPT-6.2 Sol APPROVE R5, Gemini 4 Neon APPROVE R2/R3/R4)

**Owner:** AlienOS Whole-OS & Capability Architecture (`lib/os_whole_access.aln`, `lib/os_whole_audit_v3.aln`, `tools/os_whole_audit.aln`, `bench/verify/whole_v3/`)

**Extends:** Strictly extends [Whole-OS Composed Proven Access V1](alien-os-proven-access-composed-design.md) (`AOSW1`, 20 roots) and [Whole-OS Composed Proven Access V2](alien-os-whole-access-v2-design.md) (`AOSW2`, 33 roots) without modifying any V1 or V2 root signature, constant, or theorem.

---

## 1. Executive Summary & Hard Boundaries

Whole-OS V2 (`AOSW2`, `lib/os_whole_access.aln#L1-L1097`) composed seven AlienOS scalar decision kernels (`os_access`, `os_net_access`, `os_ui_access`, `os_dev_access`, `os_boot_access`, `os_net_wl_access`, `os_vault_access`) across 33 mechanically extracted roots and 64 public (`108` total) Init-only Lean 4.36.0 theorems. Four new zero-import scalar decision kernels subsequently landed on `origin/main`:

- **AlienNet V3 IPv6 & NDP** ([`lib/os_net_ipv6_access.aln`](../../../lib/os_net_ipv6_access.aln), 302 LOC, zero imports; proved in `OsNetIpv6Safety.lean`).
- **AlienNet V3 Bounded TCP Server & Loopback Confinement** ([`lib/os_net_tcp_srv_access.aln`](../../../lib/os_net_tcp_srv_access.aln), 468 LOC, zero imports; proved in `OsNetTcpSrvSafety.lean`).
- **AlienKey Vault V2 Portability, COSE Hardware Unlock, UV=1 Passkeys & `AOSVLTSYNC1` Sync** ([`lib/os_vault_v2_access.aln`](../../../lib/os_vault_v2_access.aln), 218 LOC, zero imports; proved in `bench/verify/vault/OsVaultV2Safety.lean`).
- **Desktop Shell V2 Clipboard (`SYSTGT-CLIPBOARD = 8`), `TC-STORE` App Store (`dom 64..99`) & `MediaSlotState`** ([`lib/os_ui_v2_sm.aln`](../../../lib/os_ui_v2_sm.aln), 451 LOC, zero imports; proved in `OsUiV2SmSafety.lean`).

Whole-OS V3 (`AOSW3`) composes all **11 AlienOS decision kernels** in one pure scalar composition layer (`WC-ROOT-COUNT-V3 = 44`, Roots `34..44`), proves cross-subsystem theorems `W10..W12` in Init-only Lean 4.36.0 (`0 sorry`, `0` user axioms, `-DwarningAsError=true`), extends `tools/os_whole_audit.aln` via a zero-crypto shard `lib/os_whole_audit_v3.aln` (`(aosw3 (version 3) ...)`, `--require-v3`, `aosw3_digest`), and adds a live Capstone KVM `AOSW3` audit test (`tests/os/run_os_capstone_aosw3_test.aln`).

### Hard Non-Negotiable Boundaries

- **Zero edits to `src/`** (compiler, `alien-lean` extractor, linker, runtime untouched).
- **Zero edits to `lib/crypto*`** and **zero crypto module imports** in `lib/os_whole_*.aln` and `tools/os_whole_audit.aln` (`aosw3_digest` uses the language builtin `sha256` only, identical to `lib/os_whole_audit_v2.aln#L1-L20`).
- **Zero edits to frozen peer decision kernels:** all 11 imported peer decision kernels remain strictly read-only.
- **100% V1 & V2 backward compatibility:** `WC-ROOT-COUNT = 20`, `WC-ROOT-COUNT-V2 = 33`, Roots `1..33`, `OsWholeSystemSafety.lean`, and `OsWholeSystemSafetyV2.lean` stay untouched and green.
- **Zero embedded footprint regression:** `0 B` delta on `T0`, `T1`, `T1-Enc`, `Stage-1`, and `alien_os_desktop.wasm` (all `os_whole_*` modules remain strictly opt-in).
- **File-size discipline:** Every library `.aln` file stays strictly `<= 2,000` physical lines (`lib/os_whole_access.aln` `1,097 -> ~1,580 LOC`; `lib/os_whole_audit_v3.aln` `<= 650 LOC`). `tools/os_whole_audit.aln` (under `tools/`, 3,000-LOC cap) delegates V3 parsing, auditing, and certificate emission to `lib/os_whole_audit_v3.aln` to stay `<= 2,000 LOC`.

---

## 2. Verified Frozen Peer Interfaces (`nl -ba` Grounded)

Every V3 composed root invokes exported functions of the four newly composed frozen kernels directly rather than restating their predicates. Every helper in all four kernels is pure, non-recursive `fx*` scalar arithmetic with zero imports, already extracted cleanly by `build/alien-lean` into their respective `*Extracted.lean` files:

- **`lib/os_net_ipv6_access.aln` (`:as v6`):**
  - Constants: `V6-MIN-PMTU = 1280` (`#L36`), `V6-MAX-ONLINK-MTU = 1500` (`#L38`), `V6-MIN-MSS = 1220` (`#L40`), `V6-HDR-OVERHEAD = 60` (`#L42`), `V6-NDP-MAX-ENTRIES = 256` (`#L82`), `V6-NDP-MAX-PENDING = 32` (`#L84`).
  - Roots: `os-net-v6-link-local-p` (`#L133`), `os-net-v6-hdr-ok` (`#L152`), `os-net-v6-icmp-type-ok` (`#L162`), `os-net-v6-wire-addr-ok` (`#L169`), `os-net-v6-wire-src-ok` (`#L181`), `os-net-v6-norm-family` (`#L190`), `os-net-v6-ifc-finalize` (`#L236`), `os-net-v6-ptb-admit-p` (`#L246`), `os-net-v6-pmtu-clamp` (`#L252`), `os-net-v6-mss-clamp` (`#L266`), `os-net-v6-ndp-cache-ok` (`#L290`), `os-net-v6-ndp-tx-ok` (`#L299`).
- **`lib/os_net_tcp_srv_access.aln` (`:as srv`):**
  - Constants: `SRV-MAX-LISTENERS = 8` (`#L85`), `SRV-MAX-SYN-BACKLOG = 32` (`#L87`), `SRV-MAX-ACCEPT-QUEUE = 16` (`#L89`), `SRV-MAX-SYN-PER-SRC = 4` (`#L91`), `SRV-MAX-SYN-PER-SEC = 64` (`#L93`), `SRV-ACCEPT-QUEUE-TTL-MS = 30000` (`#L99`), `SRV-MIN-MSS-V4 = 536` (`#L101`), `SRV-MIN-MSS-V6 = 1220` (`#L103`).
  - Roots: `os-net-tcp-srv-listen-ok` (`#L256`), `os-net-tcp-srv-syn-admit-ok` (`#L270`), `os-net-tcp-srv-accept-ok` (`#L308`), `os-net-tcp-srv-tx-ok` (`#L326`), `os-net-tcp-srv-rx-pub-ok` (`#L336`), `os-net-loopback-event-class-ok` (`#L402`), `os-net-loopback-join-ok` (`#L423`).
- **`lib/os_vault_v2_access.aln` (`:as vlt2`):**
  - Roots: `os-vlt-v2-import-ok` (`#L37`, `op = 128`), `os-vlt-v2-export-ok` (`#L56`, `op = 256`), `os-vlt-v2-restore-ok` (`#L67`, `op = 1024`), `os-vlt-v2-hw-unlock-ok` (`#L89`), `os-vlt-v2-pass-only-allowed-p` (`#L116`), `os-vlt-v2-passkey-uv1-admit-ok` (`#L120`, `op = 2048`), `os-vlt-v2-passkey-uv1-sign-ok` (`#L140`), `os-vlt-v2-sync-wire-admit-ok` (`#L152`), `os-vlt-v2-sync-merge-pick` (`#L176`), `os-vlt-v2-group-op-ok` (`#L188`, `op = 4096`), `os-vlt-v2-group-ctrl-recv-ok` (`#L204`).
- **`lib/os_ui_v2_sm.aln` (`:as ui2`):**
  - Constants: `V2-STORE-DOM-MIN = 64` (`#L90`), `V2-STORE-DOM-MAX = 99` (`#L93`), `V2-STORE-MAX-SURFACES = 2` (`#L96`), `V2-STORE-MAX-FRAME-BYTES = 4096000` (`#L99`).
  - Roots: `os-ui-v2-clip-eligible-dom-p` (`#L228`), `os-ui-v2-clip-write-ok` (`#L233`), `os-ui-v2-clip-grant-mint-ok` (`#L249`), `os-ui-v2-clip-read-ok` (`#L276`), `os-ui-v2-install-ceiling-ok` (`#L325`), `os-ui-v2-install-commit-ok` (`#L353`), `os-ui-v2-hw-media-acquire-ok` (`#L377`), `os-ui-v2-hw-media-pending-ok` (`#L394`), `os-ui-v2-hw-media-active-ok` (`#L412`), `os-ui-v2-hw-media-retire-complete-ok` (`#L430`).

---

## 3. V3 Closed Encodings & 28-Bit `held-v3` Authority Algebra

`lib/os_whole_access.aln` preserves all V1 bits (`0..17`, `WC-HELD-MAX = 262,143`, `WC-HELD-PRIV = 192,544`) and all V2 bits (`18..23`, `WC-HELD-V2-MAX = 16,777,215`, `WC-HELD-V2-PRIV = 6,746,144`) identically and adds four one-hot V3 authority bits (`24..27`):

- **Root count constants:**
  - `WC-ROOT-COUNT = 20` (V1, frozen)
  - `WC-ROOT-COUNT-V2 = 33` (V2, frozen)
  - `WC-ROOT-COUNT-V3 = 44` (V3, Roots `1..44`)
- **V3 participant subsystem mask (`subs-v3` in `0..15`):**
  - `WC-SUB-V6 = 1` (IPv6/NDP interface epoch)
  - `WC-SUB-TCP-SRV = 2` (Bounded TCP server listener generation)
  - `WC-SUB-VLT-V2 = 4` (AlienKey V2 sync epoch & Boot M7 anchor epoch)
  - `WC-SUB-UI-V2 = 8` (Desktop V2 session fence generation & media slot epoch)
  - `WC-SUB-V3-MAX = 15`
- **One-hot V3 `held-v3` bits (`24..27`, exact powers of 2):**
  - `WC-HELD-NET-TCP-SRV = 16777216` (`2^24 = 0x1000000`) -- bounded TCP server listener/accept authority
  - `WC-HELD-VLT-V2-SYNC = 33554432` (`2^25 = 0x2000000`) -- AlienKey V2 `AOSVLTSYNC1` sync & group-epoch authority (privileged)
  - `WC-HELD-UI-CLIPBOARD = 67108864` (`2^26 = 0x4000000`) -- Desktop V2 capability-scoped clipboard (`SYSTGT-CLIPBOARD = 8`) authority
  - `WC-HELD-UI-STORE-APP = 134217728` (`2^27 = 0x8000000`) -- Desktop V2 `TC-STORE` installed third-party app (`dom 64..99`) marker
- **Bounds & privilege partition (every value mechanically checked by `run_os_whole_access_test.aln` and proved in Lean 4 `W5-V3` against independent `2^k` bitwise-OR definitions):**
  - `WC-HELD-V3-MAX = 268435455` (`2^28 - 1 = 0xfffffff`; validated by `os-wc-held-v3-valid-p`)
  - `WC-HELD-V3-PRIV = 40300576` (`0x266f020 = WC-HELD-V2-PRIV (6,746,144) | WC-HELD-VLT-V2-SYNC (33,554,432)`)
  - `WC-HELD-MASK-UI-MEDIA = 3584` (`0x0000e00 = WC-HELD-UI-CAMERA (512) | WC-HELD-UI-MIC (1,024) | WC-HELD-UI-SPEAKER (2,048)`)
  - `WC-HELD-MASK-V3-ALL-VLT = 48234496` (`0x2e00000 = WC-HELD-VAULT-SECRET (2,097,152) | WC-HELD-VLT-UI (4,194,304) | WC-HELD-VLT-LEASE (8,388,608) | WC-HELD-VLT-V2-SYNC (33,554,432)`)
  - `WC-HELD-MASK-V3-VLT-PRIV = 39845888` (`0x2600000 = WC-HELD-VAULT-SECRET | WC-HELD-VLT-UI | WC-HELD-VLT-V2-SYNC`)
- **Named V3 exclusion masks (single canonical declaration each, proved equal to independent `2^k` bitwise-ORs in `W5-V3`):**
  - `WC-HELD-V3-TCP-SRV-FORBID = 251592224` (`0xefefe20 = NET-ADMIN (32) | MASK-UI-MEDIA (3,584) | MASK-DEV (61,440) | KS-PRIV (131,072) | MASK-WL (1,835,008) | MASK-V3-ALL-VLT (48,234,496) | UI-CLIPBOARD (67,108,864) | UI-STORE-APP (134,217,728)`) -- forbids inbound TCP servers from holding raw Camera/Mic/Speaker capture, Clipboard, Vault, Store, Wireless, Device, Keystore-Priv, or Net-Admin authority (`WC-HELD-KS-USE` bit 16 is intentionally permitted as standard app key-use authority, not supervisor keystore privilege).
  - `WC-HELD-V3-VLT-SYNC-FORBID = 228388920` (`0xd9cf038 = MASK-NET (56) | MASK-DEV (61,440) | MASK-WL (1,835,008) | VLT-LEASE (8,388,608) | NET-TCP-SRV (16,777,216) | UI-CLIPBOARD (67,108,864) | UI-STORE-APP (134,217,728)`) -- permits `FS-SPACE (1)` so `vaultd (dom 18)` can hold its isolated Space-4 storage grant (separately bound to Space 4 by V2 Root 27 `os-wc-vault-space-isolation-ok` and manifest audit) while forbidding all direct network, device, wireless, listener, blind-agent, clipboard, and store bits.
  - `WC-HELD-V3-CLIP-FORBID = 201256992` (`0xbfef020 = NET-ADMIN (32) | MASK-DEV (61,440) | KS-PRIV (131,072) | MASK-WL (1,835,008) | MASK-V3-ALL-VLT (48,234,496) | NET-TCP-SRV (16,777,216) | UI-STORE-APP (134,217,728)`)
  - `WC-HELD-V3-STORE-FORBID = 134217279` (`0x7fffe3f = WC-HELD-V3-MAX (268,435,455) ^ (UI-DESKTOP-ROOT (64) | UI-SURFACE (128) | UI-INPUT (256) | UI-STORE-APP (134,217,728))`) -- `UI-DESKTOP-ROOT (64)` is the standard unprivileged Desktop client root cap minted to every Desktop app (`lib/os_whole_ceilings.aln#L101`, matching `ui-len = 1` in `lib/os_ui_v2_sm.aln#L345`); every non-UI-render authority (FS, Net, TCP-Srv, Camera/Mic/Speaker, Dev, Keystore, Wireless, Vault, Clipboard) is forbidden.
  - `WC-HELD-V3-VLT-UI-FORBID = 230686271` (`0xdbffe3f = WC-HELD-V3-MAX (268,435,455) ^ (UI-DESKTOP-ROOT (64) | UI-SURFACE (128) | UI-INPUT (256) | VLT-UI (4,194,304) | VLT-V2-SYNC (33,554,432))`) -- restricts `dom 19` (`alien-key`) strictly to basic Desktop UI + `VLT-UI` (+ `VLT-V2-SYNC` when initiating sync-group operations; note `alien-key` receives `VLT-V2-SYNC` only when `vault-v2.sync-enabled == 1`), forbidding all FS, Net, TCP-Srv, Media, Dev, KS, WL, `VAULT-SECRET`, `VLT-LEASE`, Clipboard, and Store bits.
  - `WC-HELD-V3-V6-ROUTE-FORBID = 182452224` (`0xae00000 = MASK-V3-ALL-VLT (48,234,496) | UI-STORE-APP (134,217,728)`) -- intentionally permits `UI-CLIPBOARD` because built-in Desktop apps such as AlienBrowser (`dom 5`) hold both `NET-ENDPOINT` and `UI-CLIPBOARD`, whereas `TCP-SRV-FORBID` isolates inbound TCP server listeners from the Desktop clipboard.
  - `WC-HELD-V3-MEDIA-SLOT-FORBID = 174063616` (`0xa600000 = MASK-V3-VLT-PRIV (39,845,888) | UI-STORE-APP (134,217,728)`)

### Canonical Role Disjointness Verification (Checked in `W5-V3`)

- **`vaultd` (`dom 18`):** `FS-SPACE | VLT-SEC | VLT-V2-SYNC = 35,651,585` -> `& VLT-SYNC-FORBID == 0`.
- **`alien-key` (`dom 19`):** `UI-ROOT | UI-SURF | UI-INP | VLT-UI [| VLT-V2-SYNC]` -> `& VLT-UI-FORBID == 0`.
- **Built-in Desktop app (`dom in {3, 4, 5, 6}`):** `FS-SPACE | UI-ROOT | UI-SURF | UI-INP | UI-CLIP` -> `& CLIP-FORBID == 0`.
- **Bounded TCP server app (`dom` outside `{18, 19} U [33..48] U [64..99]`):** `NET-LIS | NET-TCP-SRV` (and optionally `NET-EP`, zero UI-Media) -> `& TCP-SRV-FORBID (251,592,224) == 0`.
- **Certified network/wireless transit daemon (`netd` / `wl_mgr`):** `NET-EP | WL-RADIO` -> `& MASK-V3-ALL-VLT == 0` and `& UI-STORE-APP == 0`.
- **`TC-STORE` third-party app (`dom in 64..99`):** `UI-ROOT | UI-SURF | UI-INP | UI-STORE` -> `& STORE-FORBID == 0`.

---

## 4. The 11 Mechanically Extracted V3 Composed Roots (`Roots 34..44`)

All 11 roots reside in `lib/os_whole_access.aln`, use only the `alien-lean` scalar allowlist (zero recursion, zero dynamic shifts `fxshl`, zero heap allocation, zero crypto), and are extracted into `bench/verify/os/OsWholeSystemExtracted.lean`. Every multi-stage subsystem uses explicit phase/operation dispatch so no root ever conjoins mutually incompatible lifecycle states.

### Root 34: `os-wc-v6-wire-route-ok` (Native IPv6 Wire Admission, Zone, PMTU/MSS & NDP TX Gate)

- **Signature (35 scalar `i64` args):** `(ipv6-enabled caller-dom held-v3 ver next-hdr hop-lim udp-csum icmp-type sh0..sh7 dh0..dh7 acc-zone cap-zones on-link ifc-mtu peer-mss cache-cnt max-entries pending-cnt max-pending quarantined ifc-fenced) -> bool`.
- **Composes:** `v6/os-net-v6-hdr-ok`, `v6/os-net-v6-icmp-type-ok`, `v6/os-net-v6-wire-src-ok`, `v6/os-net-v6-wire-addr-ok`, `v6/os-net-v6-norm-family`, `v6/os-net-v6-link-local-p`, `v6/os-net-v6-ifc-finalize`, `v6/os-net-v6-pmtu-clamp`, `v6/os-net-v6-mss-clamp`, `v6/os-net-v6-ndp-cache-ok`, `v6/os-net-v6-ndp-tx-ok`.
- **Enforces:**
  - Audited policy switch: `ipv6-enabled == 1` (bound to the manifest `ipv6-policy.enabled` boot-policy snapshot; `0` unconditionally denies native IPv6 wire routing).
  - Caller identity & authority: `ba/os-ba-valid-id-p caller-dom`, `caller-dom != 18`, `caller-dom != 19`, `not (64 <= caller-dom <= 99)`, `os-wc-held-v3-valid-p held-v3`, `(held-v3 & (WC-HELD-MASK-NET | WC-HELD-NET-TCP-SRV)) != 0`, and `(held-v3 & WC-HELD-V3-V6-ROUTE-FORBID) == 0` (directly excluding Vault TCB domains `{18, 19}` and `TC-STORE` `64..99` inside the extracted predicate).
  - Header & ICMPv6/NDP discipline: `v6/os-net-v6-hdr-ok ver next-hdr hop-lim udp-csum`; when `next-hdr == 58` (ICMPv6), requires `v6/os-net-v6-icmp-type-ok icmp-type` AND if `icmp-type in {135 NS, 136 NA}` requires `hop-lim == 255`.
  - Native IPv6 addresses: `v6/os-net-v6-wire-src-ok sh0..sh7`, `v6/os-net-v6-wire-addr-ok dh0..dh7`, `v6/os-net-v6-norm-family sh0..sh7 == 6`, `v6/os-net-v6-norm-family dh0..dh7 == 6`, and rejects link-local destination off-link (`(v6/os-net-v6-link-local-p dh0) => on-link == 1`).
  - Wire zone mapping without variable shifts: `eff-zone = (v6/os-net-v6-ifc-finalize acc-zone)` must be in `{2 LAN, 3 PUBLIC}` (wire packets never route LOOPBACK `1`; loopback uses Root 36); `cap-zones in 1..7`; `zbit = (if (fx= eff-zone 2) 2 4)`; `(cap-zones & zbit) == zbit`.
  - Note on zone provenance: `acc-zone` and `on-link` are supplied by the authoritative `os-net-v6-ifc-step` fold over the live interface table (pinned in Wave test `T-V3-V6-FOLD`); Root 34 guarantees that any folded `ULA-PENDING (4)` or `DENY (0)` finalizes to rejection.
  - Effective PMTU & MSS relation: `eff-pmtu = (v6/os-net-v6-pmtu-clamp on-link ifc-mtu 0)` (since PTB is unconditionally dropped by `os-net-v6-ptb-admit-p`), `eff-mss = (v6/os-net-v6-mss-clamp on-link ifc-mtu peer-mss)`; requires `eff-pmtu >= 1280` and, when `next-hdr == 6 (TCP)`, requires `eff-mss >= 1220` and `eff-mss <= eff-pmtu - 60`.
  - NDP cache & TX cutoff: `v6/os-net-v6-ndp-cache-ok` and `v6/os-net-v6-ndp-tx-ok`.

### Root 35: `os-wc-tcp-srv-op-ok` (Phase-Dispatched Bounded TCP Server Gate & Domain Isolation)

- **Dispatches strictly on `srv-op in {1 LISTEN, 2 SYN-ADMIT, 3 ACCEPT, 4 TX, 5 RX-PUB}`** so no two lifecycle phases ever collide or deadlock at full listener/backlog capacity.
- **Common domain, family & authority checks (all 5 phases):**
  - `ba/os-ba-valid-id-p caller-dom`, `caller-dom != 18`, `caller-dom != 19`, `not (33 <= caller-dom <= 48)`, `not (64 <= caller-dom <= 99)`.
  - `os-wc-held-v3-valid-p held-v3`, `(held-v3 & (WC-HELD-NET-LISTEN | WC-HELD-NET-TCP-SRV)) == (WC-HELD-NET-LISTEN | WC-HELD-NET-TCP-SRV)`, and `(held-v3 & WC-HELD-V3-TCP-SRV-FORBID) == 0`.
  - **IPv6 switch & family-mask enforcement across all 5 phases:** `ipv6-enabled in {0, 1}`, `family-mask in 1..3`, `req-family-bit in {1 V4, 2 V6}`, `(family-mask & req-family-bit) == req-family-bit`, and `(req-family-bit == 2 => ipv6-enabled == 1)` (unconditionally denying IPv6 `LISTEN`, `SYN-ADMIT`, `ACCEPT`, `TX`, and `RX-PUB` when `ipv6-policy.enabled == 0` or when the peer family mismatches the listener's `family-mask`!).
- **Phase-specific frozen kernel composition:**
  - `1` (`LISTEN`): `srv/os-net-tcp-srv-listen-ok listen-core-ok family-mask req-family-bit bind-zone active-listeners max-listeners row-count` (`bind-zone in {1, 2}`, `active-listeners < max-listeners <= 8`).
  - `2` (`SYN-ADMIT`): enforces `bind-zone in {1, 2}`, `peer-zone in {1, 2}`, `peer-zone <= bind-zone` (a LOOPBACK listener never admits a LAN SYN), derives `zone-ok = 1` internally, and calls `srv/os-net-tcp-srv-syn-admit-ok syn-bucket-rem src-half-open backlog-cnt max-backlog 1 listen-live`.
  - `3` (`ACCEPT`): enforces `bind-zone in {1, 2}`, `peer-zone in {1, 2}`, `peer-zone <= bind-zone`, and calls `srv/os-net-tcp-srv-accept-ok accept-core-ok family-mask req-family-bit peer-zone pre-reserved live-conn-room accept-age-ms accept-ttl-ms`.
  - `4` (`TX`): enforces `bind-zone in {1, 2}`, `peer-zone in {1, 2}`, `peer-zone <= bind-zone` AND calls `srv/os-net-tcp-srv-tx-ok state cap-live anc-alive lease-ok ifc-ep-match quarantined`.
  - `5` (`RX-PUB`): enforces `bind-zone in {1, 2}`, `peer-zone in {1, 2}`, `peer-zone <= bind-zone` AND calls `srv/os-net-tcp-srv-rx-pub-ok state cap-live anc-alive lease-ok ifc-ep-match quarantined`.
- **Per-phase runtime provenance & lifecycle invariant (verified by Wave test `T-V3-TCPSRV-LIFECYCLE`):**
  - `LISTEN (1)`: reads `(family-mask, bind-zone, max-listeners, max-backlog)` from the audited manifest ceiling row and mints an authenticated kernel listener record `(listen-id, listen-gen, bind-zone, family-mask)`.
  - `SYN-ADMIT (2)`: reads `(bind-zone, family-mask)` from the live listener record and derives `(peer-zone, req-family-bit)` exclusively from the **trusted ingress interface classifier** under the same `IfcQueueLock` commit fence (`v6/os-net-v6-ifc-finalize` for IPv6 packets, V1 adapter `net/os-net-zone-v4` for IPv4 packets; never copied from `bind-zone` and never supplied by untrusted callers). On admission, pins `(listen-id, listen-gen, bind-zone, peer-zone, family-mask, req-family-bit)` onto the half-open SYN / accept-queue entry.
  - `ACCEPT (3)`: reads `(bind-zone, peer-zone, family-mask, req-family-bit)` exclusively from that pinned half-open / accept-queue entry (checking `listen-id` and `listen-gen` match the live listener) and copies them onto the established kernel connection record.
  - `TX (4)` & `RX-PUB (5)`: read `(bind-zone, peer-zone, family-mask, req-family-bit, cap-live, ifc-ep-match)` exclusively from that live kernel connection record under `IfcQueueLock`, paired with Root 43 `(subs-v3 & WC-SUB-TCP-SRV) == WC-SUB-TCP-SRV`.
  - `T-V3-TCPSRV-LIFECYCLE` explicitly tests rejecting PUBLIC-ingress (`peer-zone = 3`) SYNs targeting a LAN (`bind-zone = 2`) listener on both IPv4 and IPv6, rejecting IPv6 operations when `ipv6-enabled == 0` or on IPv4-only listeners (`family-mask == 1`), and rejecting stale `listen-gen` / mismatched listener bindings across phases `2..5`.

### Root 36: `os-wc-tcp-srv-loopback-ok` (Bidirectional Loopback TCP Capability, Provenance Join & Secret/Space-4 Exclusion)

- **Composes:** `acc/os-acc-hwm-recv`, `srv/os-net-loopback-event-class-ok`, `srv/os-net-loopback-join-ok`.
- **Clean separation of connection roles `(cli, srv)` from per-event data-flow direction `dir in {0 CLIENT->SERVER, 1 SERVER->CLIENT}`:**
  - **Connection role authority (invariant for both directions):**
    - `ba/os-ba-valid-id-p cli-dom`, `ba/os-ba-valid-id-p srv-dom`, neither in `{18, 19} U [33..48] U [64..99]`.
    - Client (`cli-held-v3`): `os-wc-held-v3-valid-p cli-held-v3`, `(cli-held-v3 & WC-HELD-NET-ENDPOINT) == WC-HELD-NET-ENDPOINT`, `cli-cap-zones in 1..7`, `(cli-cap-zones & 1) == 1` (`ZONE-LOOPBACK = 1`), and `(cli-held-v3 & (WC-HELD-MASK-V3-ALL-VLT | WC-HELD-UI-STORE-APP)) == 0`.
    - Server (`srv-held-v3`): `os-wc-held-v3-valid-p srv-held-v3`, `(srv-held-v3 & (WC-HELD-NET-LISTEN | WC-HELD-NET-TCP-SRV)) == (WC-HELD-NET-LISTEN | WC-HELD-NET-TCP-SRV)`, and `(srv-held-v3 & WC-HELD-V3-TCP-SRV-FORBID) == 0`.
  - **Per-event directional provenance join:**
    - `dir in {0, 1}` selects `(snd-dom, snd-hwm, snd-fhwm, snd-sinks)` and `(rcv-dom, rcv-hwm, rcv-fhwm, rcv-sinks)`: when `dir == 0`, `(snd, rcv) = (cli, srv)`; when `dir == 1`, `(snd, rcv) = (srv, cli)`.
    - Computes `packed = (acc/os-acc-hwm-recv rcv-hwm rcv-fhwm rcv-sinks snd-hwm snd-fhwm snd-sinks snd-dom rcv-dom)` directly from `os_access` Root 10 in the actual transfer direction.
    - Passes `srv/os-net-loopback-event-class-ok ev-class data-len has-fin data-ok terminal-ok` and `srv/os-net-loopback-join-ok packed snd-hwm snd-fhwm snd-sinks snd-dom rcv-dom anc-alive lease-ok`.

### Root 37: `os-wc-vault-v2-portability-ok` (AlienKey V2 Zero-Plaintext Portability Gate)

- **Composes:** `vlt/os-vlt-profile-matrix-ok`, `vlt/os-vlt-state-unlocked-ok`, `vlt2/os-vlt-v2-import-ok`, `vlt2/os-vlt-v2-export-ok`, `vlt2/os-vlt-v2-restore-ok`.
- **Common checks (all 3 operations):**
  - Audited policy switch: `vault-v2-enabled == 1` (bound to manifest `vault-v2.enabled`; `0` unconditionally denies V2 portability).
  - `vlt/os-vlt-profile-matrix-ok (os-wc-tier-vlt-profile tier) 1 0 tpm-backed wasm-disclosed` (literal `1` = vault module present, `0` = `vaultd` holds no network grant).
  - `caller-dom == 19` (uniformly enforced across `IMPORT`, `EXPORT`, and `RESTORE`).
  - `os-wc-held-v3-valid-p held-v3`, `(held-v3 & WC-HELD-VLT-UI) == WC-HELD-VLT-UI` (static configured UI authority of `dom 19`, present in both locked-genesis and unlocked states, identical to V2 Root 30), and `(held-v3 & WC-HELD-V3-VLT-UI-FORBID) == 0`.
- **Phase dispatch on `port-op in {1 IMPORT, 2 EXPORT, 3 RESTORE}`:**
  - `1` (`IMPORT`): requires `vlt/os-vlt-state-unlocked-ok` and passes literal `1` for `unlocked` into `vlt2/os-vlt-v2-import-ok` (`caller-dom == 19`, `kinds-elig == 1`, `all-del-zero == 1`, `op = 128`).
  - `2` (`EXPORT`): requires `vlt/os-vlt-state-unlocked-ok` and passes literal `1` for `unlocked` into `vlt2/os-vlt-v2-export-ok` (`caller-dom == 19`, `enc-only == 1`, `nonexp-excl == 1`, `key-tcb == 1`, `op = 256`).
  - `3` (`RESTORE`): requires `rmode in {1, 2}`:
    - if `rmode == 1` (`MERGE_UNLOCKED`): requires `vlt/os-vlt-state-unlocked-ok` and passes `vstate = 1` into `vlt2/os-vlt-v2-restore-ok`;
    - if `rmode == 2` (`GENESIS_ABSENT`): requires `ba/os-ba-valid-id-p live-boot`, `boot == live-boot`, `desktop-state == 1`, `qstate == 0`, `framed-ro == 0`, `vstate == 0`, `store-abs == 1`, and passes them into `vlt2/os-vlt-v2-restore-ok` (`caller-dom == 19`, `aead-ok == 1`, `kdf-ok == 1`, `key-tcb == 1`, `kinds-elig == 1`, `all-del-zero == 1`, `op = 1024`).

### Root 38: `os-wc-vault-v2-hw-uv1-ok` (COSE Hardware Unlock, Boot M7 Anchor Binding & UV=1 Passkey Cut)

- **Composes:** `vlt/os-vlt-profile-matrix-ok`, `vlt/os-vlt-state-unlocked-ok`, `vlt2/os-vlt-v2-hw-unlock-ok`, `vlt2/os-vlt-v2-passkey-uv1-admit-ok`, `vlt2/os-vlt-v2-passkey-uv1-sign-ok`.
- **Common checks:**
  - Audited policy switch: `vault-v2-enabled == 1` (bound to manifest `vault-v2.enabled`; `0` unconditionally denies V2 HW-unlock and UV=1 signing).
  - `vlt/os-vlt-profile-matrix-ok (os-wc-tier-vlt-profile tier) 1 0 tpm-backed wasm-disclosed`.
  - `caller-dom == 19`, `os-wc-held-v3-valid-p held-v3`, `(held-v3 & WC-HELD-VLT-UI) == WC-HELD-VLT-UI`, and `(held-v3 & WC-HELD-V3-VLT-UI-FORBID) == 0`.
  - **Boot M7 anchor-mode compatibility (Option (a), matching Section 6.1):**
    - `ba/os-ba-valid-id-p live-boot`, `anchor-boot == live-boot`, `anchor-mode in {0 NONE, 1 FLOORPORT, 2 TPM-AOSHF-AGG1}`, `ba/os-ba-valid-id-p live-anchor-ep`, `anchor-ep == live-anchor-ep` (when `anchor-mode == 0`, the kernel supplies the canonical no-anchor genesis epoch `live-anchor-ep == 1` so Root 43 coherence stays uniform).
    - **Hardware unlock (`uv-phase = 1`) strictly requires a hardware/floor anchor (`anchor-mode in {1, 2}`)**, while software-passphrase-unlocked sessions with `boot-anchor.mode == 0` may still execute `UV1-ADMIT (2)` and `UV1-SIGN (3)` (and still require `anchor-ep == live-anchor-ep`!).
    - **Trusted-adapter provenance boundary (verified by Wave test `T-V3-ANCHOR-BIND`):** Consistent with V1/V2 scalar kernels, Root 38 proves exact scalar agreement of `(anchor-mode, anchor-boot, anchor-ep)` against the kernel-supplied live verified anchor tuple from `os_keystore` (`ks-anchor-reconcile`); untrusted callers cannot forge `live-anchor-ep` or `anchor-mode`.
- **Phase dispatch on `uv-phase in {1 HW-UNLOCK, 2 UV1-ADMIT, 3 UV1-SIGN}`:**
  - `1` (`HW-UNLOCK`, executes while locked): requires `anchor-mode in {1, 2}` AND `vlt2/os-vlt-v2-hw-unlock-ok` (`ds == 1`, `vs in {0, 2}`, `qs == 0`, `fro == 0`, `sig-ok == 1`, `up-ok == 1`, `uv-ok == 1`, `prf-len == 32`, monotonic counter).
  - `2` (`UV1-ADMIT`, pre-CAS burn cut while unlocked): requires `vlt/os-vlt-state-unlocked-ok` (binding `uv-lep == live-lock-ep`), passes literal `1` for `unlocked` and `live-lock-ep` for `live-lep` into `vlt2/os-vlt-v2-passkey-uv1-admit-ok` (`caller-dom == 19`, `is-agent == 0`, `now-mono - uv-ts <= 300000`, `op = 2048`).
  - `3` (`UV1-SIGN`, post-CAS signature cut while unlocked): requires `vlt/os-vlt-state-unlocked-ok` (binding `uv-lep == live-lock-ep`), `admit-burned == 1`, and passes literal `1` for `unlocked` and `live-lock-ep` for `live-lep` into `vlt2/os-vlt-v2-passkey-uv1-sign-ok` (`cas-ok == 1`, `cas-cred-eq == 1`, `new-sc == old-sc + 1`).

### Root 39: `os-wc-vault-v2-sync-transit-ok` (`AOSVLTSYNC1` Sync Transit & Group Epoch Control)

- **Composes:** `vlt/os-vlt-profile-matrix-ok`, `vlt/os-vlt-state-unlocked-ok`, `vlt2/os-vlt-v2-sync-wire-admit-ok`, `vlt2/os-vlt-v2-group-ctrl-recv-ok`, `vlt2/os-vlt-v2-group-op-ok`.
- **Common checks:**
  - Audited policy switches: `vault-v2-enabled == 1` AND `vault-sync-enabled == 1` (bound to manifest `vault-v2.enabled` and `vault-v2.sync-enabled`).
  - `vlt/os-vlt-profile-matrix-ok (os-wc-tier-vlt-profile tier) 1 0 tpm-backed wasm-disclosed`.
  - `vlt/os-vlt-state-unlocked-ok` (live boot/desktop/vault/lock epoch; passes literal `1` for `unlocked` into all `vlt2` calls).
  - **Transit domain separation (required on `frame-kind in {1, 2}`):** `ba/os-ba-valid-id-p transit-dom`, `transit-dom != 18`, `transit-dom != 19`, `not (64 <= transit-dom <= 99)`, `os-wc-held-v3-valid-p transit-held-v3`, `(transit-held-v3 & (WC-HELD-NET-ENDPOINT | WC-HELD-WL-RADIO)) != 0` (must be an actual network/wireless transport role), `(transit-held-v3 & (WC-HELD-MASK-V3-ALL-VLT | WC-HELD-UI-STORE-APP)) == 0`, and `transit-space4-cap == 0` (derived by the manifest auditor from `fscap` rows targeting Space 4; runtime adapter binds `transit-dom` to the manifest-declared `vault-v2.transit-dom`).
- **Phase dispatch on `frame-kind in {1 DATA-DELTA, 2 GROUP-CTRL-RECV, 3 GROUP-OP-INIT}`:**
  - `1` (`DATA-DELTA` on `vaultd`): `actor-dom == 18`, `os-wc-held-v3-valid-p actor-held-v3`, `(actor-held-v3 & (WC-HELD-VAULT-SECRET | WC-HELD-VLT-V2-SYNC)) == (WC-HELD-VAULT-SECRET | WC-HELD-VLT-V2-SYNC)`, `(actor-held-v3 & WC-HELD-V3-VLT-SYNC-FORBID) == 0`, and `vlt2/os-vlt-v2-sync-wire-admit-ok` (`sig-ok == 1`, `aead-ok == 1`, `app-del == 0`, contiguous `d-seq`, HLC skew `<= 600 s`).
  - `2` (`GROUP-CTRL-RECV` on `vaultd`): same `vaultd (18)` held checks + `transit-dom` separation, and `vlt2/os-vlt-v2-group-ctrl-recv-ok` (`sig-ok == 1`, `s-act-p == 1`, `s-rev-w == 0`, `snap-ok == 1`, quorum finality). Group control frames carry signed epoch/membership control rather than credential deltas, proved separately in `W11c`.
  - `3` (`GROUP-OP-INIT` on `alien-key`): `actor-dom == 19`, `os-wc-held-v3-valid-p actor-held-v3`, `(actor-held-v3 & (WC-HELD-VLT-UI | WC-HELD-VLT-V2-SYNC)) == (WC-HELD-VLT-UI | WC-HELD-VLT-V2-SYNC)`, `(actor-held-v3 & WC-HELD-V3-VLT-UI-FORBID) == 0`, and `vlt2/os-vlt-v2-group-op-ok` (`parent-fin == 1`, `oob-ok == 1`, `new-ep == prev-ep + 1`, `op = 4096`).

### Root 40: `os-wc-ui-v2-clipboard-ok` (Capability-Scoped Clipboard `SYSTGT-CLIPBOARD = 8` Confinement)

- **Composes:** `ui2/os-ui-v2-clip-write-ok`, `ui2/os-ui-v2-clip-grant-mint-ok`, `ui2/os-ui-v2-clip-read-ok`.
- **Clean TCB vs App separation:**
  - `app-dom` and `app-held-v3` always name the **subject application domain** (writer on `clip-op = 1`, grantee `live-dst-dom` on `clip-op = 2`, reader on `clip-op = 3`).
  - Common app-subject invariant (all 3 ops): `os-wc-held-v3-valid-p app-held-v3`, `(app-held-v3 & WC-HELD-UI-CLIPBOARD) == WC-HELD-UI-CLIPBOARD`, `(app-held-v3 & WC-HELD-V3-CLIP-FORBID) == 0`.
- **Phase dispatch on `clip-op in {1 WRITE, 2 TCB-GRANT-MINT, 3 READ}`:**
  - `1` (`WRITE`): requires `app-dom == caller-dom` and `ui2/os-ui-v2-clip-write-ok` (`caller-dom in {3, 4, 5, 6}`, `secure-mode == 0`, `src-hwm < 3`, `src-fhwm < 2`, dual-sink `6`).
  - `2` (`TCB-GRANT-MINT`): executed by Desktop TCB in `secure-mode == 1` (`tcb-initiated == 1`, `root18-decide-ok == 1`); binds `app-dom == live-dst-dom`, verifies `src-held-v3` (clipboard source app) also holds `WC-HELD-UI-CLIPBOARD` and zero `CLIP-FORBID` bits (without requiring the TCB itself to hold app clipboard bits), and calls `ui2/os-ui-v2-clip-grant-mint-ok` (forcing both `live-src-dom` and `live-dst-dom` in `{3, 4, 5, 6}`).
  - `3` (`READ`): requires `app-dom == caller-dom` and `ui2/os-ui-v2-clip-read-ok` (`caller-dom in {3, 4, 5, 6}`, `read-mode = 0` private local-slot OR `read-mode = 1` single-use `<= 15 s` Root-18 grant with `src-hwm < 3`, `src-fhwm < 2`).

### Root 41: `os-wc-ui-v2-store-install-ok` (Phase-Dispatched `TC-STORE` App Confinement & Commit)

- **Dispatches strictly on `install-phase in {1 CEILING, 2 COMMIT}`.**
- **Common installed-app confinement (both phases):**
  - `os-wc-held-v3-valid-p installed-held-v3`, `(installed-held-v3 & WC-HELD-UI-STORE-APP) == WC-HELD-UI-STORE-APP`, and `(installed-held-v3 & WC-HELD-V3-STORE-FORBID) == 0` (zero FS, Net, TCP-Srv, Media, Dev, KS, WL, Vault, or Clipboard bits).
- **Phase-specific frozen kernel composition:**
  - `1` (`CEILING`, `slot-state == 1`): enforces `ui2/os-ui-v2-install-ceiling-ok` (`reserved-dom in 64..99`, `dom-sinks-cap == 2`, `fs/net/ipc/ks/res/media == 0`, `max-surfaces in 1..2`, `max-frame-bytes <= 4,096,000`, `app-svn >= app-floor`).
  - `2` (`COMMIT`, `slot-state == 2`): enforces `ui2/os-ui-v2-install-commit-ok` (`staged-dom == receipt-dom in 64..99`, `root18-decide-ok == 1`, `receipt-unused == 1`, `digest-bound-ok == 1`, `sess-fgen-staged == sess-fgen-live`, `app-svn >= live-app-floor`).

### Root 42: `os-wc-ui-v2-media-slot-ok` (Full 4-Phase Kernel-Owned `MediaSlotState` Lifecycle Gate)

- **Composes:** ALL FOUR frozen media roots (`ui2/os-ui-v2-hw-media-acquire-ok`, `ui2/os-ui-v2-hw-media-pending-ok`, `ui2/os-ui-v2-hw-media-active-ok`, `ui2/os-ui-v2-hw-media-retire-complete-ok`), binding `req-sensor` directly to its exact capability bit.
- **Exact device-class-to-capability-bit mapping (zero `fxshl`, verified against `lib/os_ui_v2_sm.aln#L145`):**
  - `req-sensor == 3` (`CAP-CAMERA`) -> `sbit = WC-HELD-UI-CAMERA (512)`.
  - `req-sensor == 4` (`CAP-MIC`) -> `sbit = WC-HELD-UI-MIC (1,024)`.
  - Any other `req-sensor` -> `sbit = 0` (rejected on phases `1..3`).
  - Because `v2-permit-valid-p` (`lib/os_ui_v2_sm.aln#L145-L146`) enforces `permit-sensor == req-sensor` and `req-sensor in {3, 4}`, binding `(held-v3 & sbit) == sbit` guarantees the caller holds the exact capability bit for the requested capture device class (e.g., a Speaker-only or Camera-only domain cannot acquire a Mic slot).
- **Common confinement:** `os-wc-held-v3-valid-p held-v3` and `(held-v3 & WC-HELD-V3-MEDIA-SLOT-FORBID) == 0`.
- **Phase dispatch on `media-phase in {1 ACQUIRE, 2 PENDING, 3 ACTIVE, 4 RETIRE-COMPLETE}`:**
  - `1` (`ACQUIRE`, `slot-state == 0`): requires `media-slots-enabled == 1` (bound to audited manifest `ui-v2.media-slots`), `sbit > 0`, `(held-v3 & sbit) == sbit`, and `ui2/os-ui-v2-hw-media-acquire-ok` (which enforces `unlocked == 1`, `framed-ro == 0`, `quarantined == 0`, `permit-sensor == req-sensor`, live V1 permit).
  - `2` (`PENDING -> ACTIVE`, `slot-state == 1`): requires `media-slots-enabled == 1`, `sbit > 0`, `(held-v3 & sbit) == sbit`, `indicator-on == 1`, and `ui2/os-ui-v2-hw-media-pending-ok` (which enforces `unlocked == 1`, `framed-ro == 0`, `quarantined == 0`, `req-epoch == live-epoch`, `permit-sensor == req-sensor`, live V1 permit).
  - `3` (`ACTIVE`, `slot-state == 2`): requires `media-slots-enabled == 1`, `sbit > 0`, `(held-v3 & sbit) == sbit`, `indicator-on == 1`, and `ui2/os-ui-v2-hw-media-active-ok` (which enforces `unlocked == 1`, `framed-ro == 0`, `quarantined == 0`, `req-epoch == live-epoch`, `permit-sensor == req-sensor`, live V1 permit).
  - `4` (`RETIRE-COMPLETE`, `slot-state == 3`): enforces `ui2/os-ui-v2-hw-media-retire-complete-ok` (`acq-settled == 1`, `retire-failed == 0`, tracks ended, worklet drained, AudioContext closed within `drain-deadline-ms`) **WITHOUT** requiring `media-slots-enabled == 1`, `unlocked == 1`, `framed-ro == 0`, or `quarantined == 0`, so hardware teardown completion remains permitted even during lock, SAK, quarantine, or policy disable.

### Root 43: `os-wc-v3-ext-coherent-p` (V3 4-Extension Commit-Point Coherence)

- Paired with V1 Root 6 (`os-wc-coherent-p`) and V2 Root 32 (`os-wc-v2-ext-coherent-p`) for 11-subsystem commit-point coherence.
- **Authoritative operation-to-required-`subs-v3` binding (enforced by runtime commit adapters & tested in Wave test `T-V3-COH-BIND`):**
  - Root 34 (`os-wc-v6-wire-route-ok`) requires `(subs-v3 & WC-SUB-V6) == WC-SUB-V6` (`1`).
  - Roots 35, 36 (`os-wc-tcp-srv-op-ok`, `os-wc-tcp-srv-loopback-ok`) require `(subs-v3 & WC-SUB-TCP-SRV) == WC-SUB-TCP-SRV` (`2`).
  - Roots 37, 38, 39 (`os-wc-vault-v2-*`) require `(subs-v3 & WC-SUB-VLT-V2) == WC-SUB-VLT-V2` (`4`).
  - Roots 40, 41, 42 (`os-wc-ui-v2-*`) require `(subs-v3 & WC-SUB-UI-V2) == WC-SUB-UI-V2` (`8`).
  - Operations execute under a single commit fence capturing `(live-boot, caller-gen, live-v3-epochs)` so the operation root and Root 43 evaluate the identical snapshot.
- **Strict `>= 1` vs `0`-sentinel discipline:** All 6 live V3 coherence epochs (`live-v6-ifc-ep`, `live-srv-listen-gen`, `live-vlt-sync-ep`, `live-boot-anchor-ep`, `live-ui-sess-fgen`, `live-ui-media-ep`) are 1-indexed monotone generation counters validated by `ba/os-ba-valid-id-p` (`>= 1`, `<= 2^52 - 1`); `0` is strictly reserved as the non-participating sentinel.
- Checks `subs-v3 in 0..15`, `launch-boot == live-boot`, `launch-gen == caller-gen`, valid `caller-dom`/`caller-gen`/`live-boot` and all 6 live epochs (`>= 1`), and for each participating bit:
  - bit `1` (`WC-SUB-V6`): `v6-ifc-ep == live-v6-ifc-ep`, else `v6-ifc-ep == 0`.
  - bit `2` (`WC-SUB-TCP-SRV`): `srv-listen-gen == live-srv-listen-gen`, else `srv-listen-gen == 0`.
  - bit `4` (`WC-SUB-VLT-V2`): `vlt-sync-ep == live-vlt-sync-ep` AND `boot-anchor-ep == live-boot-anchor-ep`, else `vlt-sync-ep == 0` AND `boot-anchor-ep == 0`.
  - bit `8` (`WC-SUB-UI-V2`): `ui-sess-fgen == live-ui-sess-fgen` AND `ui-media-ep == live-ui-media-ep`, else `ui-sess-fgen == 0` AND `ui-media-ep == 0`.

### Root 44: `os-wc-v3-ext-epoch-revokes-p` (V3 Monotone Epoch Advance & Reboot-Safe Strict Revocation)

- **Epoch persistence classification:**
  - **Persistent across reboots:** `boot`, `vlt-sync-ep` (multi-device group epoch), `boot-anchor-ep` (NV anchor epoch).
  - **Per-boot (may reset to `1` when `boot2 > boot1`):** `gen`, `v6-ifc-ep`, `srv-listen-gen`, `ui-sess-fgen`, `ui-media-ep`.
- **Exact executable contract (two disjoint branches, zero contradiction):**
  - All pre/post scalars (`boot1..ui-media-ep2`) satisfy `ba/os-ba-valid-id-p` (`>= 1`), and `subs-v3 in 0..15`.
  - **Branch 1 (reboot, `boot2 > boot1`):** requires persistent monotonicity (`vlt-sync-ep2 >= vlt-sync-ep1` AND `boot-anchor-ep2 >= boot-anchor-ep1`); per-boot epochs (`gen2`, `v6-ifc-ep2`, `srv-listen-gen2`, `ui-sess-fgen2`, `ui-media-ep2`) need only satisfy `>= 1` (so a clean reboot resetting per-boot epochs `9 -> 1` succeeds and revokes all prior-boot records via `boot2 > boot1`!).
  - **Branch 2 (same boot, `boot2 == boot1`):** requires componentwise monotonicity on all epochs (`gen2 >= gen1` AND all 6 V3 epochs `e2 >= e1`) AND strict advance (`>`) in `gen` OR at least one epoch belonging to a participating bit of the **same pinned `subs-v3`**.

---

## 5. Formal Safety Proof Plan (`bench/verify/whole_v3/OsWholeSystemSafetyV3.lean`)

- **Extraction pipeline:** `tests/os/run_os_whole_proof_test.aln` (invoked by `make verify-os-whole-access`) runs `build/alien-lean` directly on `lib/os_whole_access.aln` to emit `bench/verify/os/OsWholeSystemExtracted.lean` covering all 44 roots (`1..20` V1, `21..33` V2, `34..44` V3) and transitive callees across all 11 kernels.
  - **Wave 1 extraction gate (`T-V3-EXTRACT`):** Verifies zero symbol collisions across all 11 kernels, zero `fxshl` or recursive helpers in extracted roots, exact arity & exported-symbol checks for Roots `34..44`, and clean builds of all **five** Lean files (`OsWholeSystemExtracted.lean`, V1 `OsWholeSystemSafety.lean`, V2 `OsWholeSystemSafetyV2.lean`, V3 `OsWholeSystemSafetyV3.lean`, and `AlienOsWholeSystemCert.lean`) under Lean `4.36.0` `Init`-only `-DwarningAsError=true`, `0 sorry`, `0` user axioms, and default `maxHeartbeats`.
- **Non-tautological `W5-V3` bridge & mask-algebra lemmas:**
  - 11 `rfl` bridge lemmas binding each extracted V3 `_typed` root.
  - Independent `Nat` bitwise-OR (`1 <<< k`) mask-algebra proofs equating every constant (`WC-HELD-V3-PRIV`, `WC-HELD-MASK-V3-*`, all 7 `WC-HELD-V3-*-FORBID` masks) to its independent `2^k` bit sum, proving pairwise bit disjointness across all 28 bits, `WC-HELD-V3-PRIV <= WC-HELD-V3-MAX`, and zero `&&&` overlap for all 6 canonical role bitmasks.
- **Theorem groups (`W10..W12`):**
  - **`W10a_v6_rejects_ext_hdr_mapped_nat64_ula`:** Root 34 directly rejects `ipv6_enabled = 0`, extension headers (`next_hdr not in {6, 17, 58}`), UDP zero-checksum, disallowed ICMPv6 types (PTB/RS/RA/Redirect), NDP with `hop_lim != 255`, `::ffff:0:0/96`, NAT64 `64:ff9b::/96`, off-link ULA (`acc_zone = 4`), LOOPBACK wire zone (`1`), caller domains in `{18, 19} U [64..99]`, and Vault/Store held bits; and guarantees `eff_pmtu >= 1280` and (`next_hdr = 6 -> 1220 <= eff_mss <= eff_pmtu - 60`).
  - **`W10b_tcp_srv_never_public_or_vault_or_clip_or_store`:** Root 35 directly enforces on all 5 phases: `caller_dom not in {18, 19} U [33..48] U [64..99]`, `(held_v3 &&& (WC-HELD-NET-LISTEN ||| WC-HELD-NET-TCP-SRV)) = (WC-HELD-NET-LISTEN ||| WC-HELD-NET-TCP-SRV)`, `(held_v3 &&& WC-HELD-V3-TCP-SRV-FORBID) = 0` (`251,592,224`), `ipv6_enabled in {0, 1}`, `family_mask in 1..3`, `req_family_bit in {1, 2}`, `(family_mask &&& req_family_bit) = req_family_bit`, `(req_family_bit = 2 -> ipv6_enabled = 1)`, `bind_zone in {1, 2}`, and on `SYN-ADMIT`/`ACCEPT`/`TX`/`RX-PUB`, `1 <= peer_zone <= bind_zone <= 2` (never PUBLIC `3` and never `<= 0`). Lifecycle binding across phases is additionally verified by `T-V3-TCPSRV-LIFECYCLE`.
  - **`W10c_loopback_never_leaks_secret_or_space4_sink`:** Root 36 enforces client `(cli_held_v3 &&& WC-HELD-NET-ENDPOINT) = WC-HELD-NET-ENDPOINT` + `(cli_cap_zones &&& 1) = 1`, server `(srv_held_v3 &&& (WC-HELD-NET-LISTEN ||| WC-HELD-NET-TCP-SRV)) = (WC-HELD-NET-LISTEN ||| WC-HELD-NET-TCP-SRV)` + `(srv_held_v3 &&& WC-HELD-V3-TCP-SRV-FORBID) = 0`, `cli_dom, srv_dom not in {18, 19} U [33..48] U [64..99]`, and in **both** directions (`dir = 0` client->server and `dir = 1` server->client): `snd_hwm <= 2` (never `CLS-SECRET = 3`), `snd_dom != rcv_dom -> snd_hwm <= 1`, `snd_sinks &&& 8 = 8` (strictly excluding Space-4's `SINK-LOCAL = 1` mask), `rcv_fhwm' < 2`, and zero `WC-HELD-MASK-V3-ALL-VLT | WC-HELD-UI-STORE-APP` bits on both endpoints (plus constructive witnesses for both `dir = 0` and `dir = 1` and negative witnesses proving `cli_held_v3 = 0` or `cli_dom = 40` is rejected).
  - **`W10d_tcp_srv_quarantine_or_revoke_cuts_tx_rx`:** Root 35 (`TX` and `RX-PUB`) returns `false` whenever `quarantined = 1 \/ cap_live = 0 \/ anc_alive = 0 \/ lease_ok = 0 \/ ifc_ep_match = 0`.
  - **`W11a_portability_no_plaintext_export_no_delegable`:** Root 37 enforces `caller_dom = 19` on all 3 ops (`IMPORT`, `EXPORT`, `RESTORE`), `(held_v3 &&& WC-HELD-V3-VLT-UI-FORBID) = 0`, rejects `enc_only = 0` on `EXPORT`, rejects `all_del_zero = 0` on `IMPORT` and `RESTORE`, and on `RESTORE(rmode = 2)` forces `vstate = 0 /\ store_abs = 1`.
  - **`W11b_hw_uv1_user_only_anchor_bound_monotonic_sc`:** Root 38 enforces `caller_dom = 19`, `anchor_boot = live_boot`, `anchor_ep = live_anchor_ep >= 1`; on `HW-UNLOCK (1)` requires `anchor_mode in {1, 2}`; on `UV1-ADMIT (2)` rejects `is_agent = 1`, binds `uv_lep = live_lock_ep`, and enforces `now_mono - uv_ts <= 300000`; on `UV1-SIGN (3)` forces `new_sc = old_sc + 1` and live unlocked lock-epoch match.
  - **`W11c_sync_transit_blind_to_net_and_wireless`:** Root 39 proves per `frame_kind`:
    - `DATA-DELTA (1)`: `actor_dom = 18`, `aead_ok = 1`, `sig_ok = 1`, `app_del = 0`, `actor_held_v3 &&& WC-HELD-V3-VLT-SYNC-FORBID = 0`, `transit_dom not in {18, 19} U [64..99]`, `transit_held_v3 &&& (WC-HELD-MASK-V3-ALL-VLT ||| WC-HELD-UI-STORE-APP) = 0`, `transit_space4_cap = 0`;
    - `GROUP-CTRL-RECV (2)`: same `vaultd`/`transit` isolation + `sig_ok = 1 /\ s_act_p = 1 /\ s_rev_w = 0`;
    - `GROUP-OP-INIT (3)`: `actor_dom = 19`, `parent_fin = 1`, `oob_ok = 1`, `new_ep = prev_ep + 1`, `actor_held_v3 &&& WC-HELD-V3-VLT-UI-FORBID = 0`.
  - **`W11d_sync_tombstone_dominates_equal_clock`:** For equal `(ms, cnt)` with `op = 2 (TOMBSTONE)` vs `op = 1 (UPSERT)`, `os-vlt-v2-sync-merge-pick` returns `1` when tombstone is argument A and `0` when tombstone is argument B (both orders proved).
  - **`W11e_vault_v2_disjoint_from_clipboard_and_store`:** Roots 37 (`held_v3`), 38 (`held_v3`), and 39 (`actor_held_v3`) each imply `(h &&& (WC-HELD-UI-CLIPBOARD ||| WC-HELD-UI-STORE-APP)) = 0`.
  - **`W12a_clipboard_builtin_only_tcb_mint_confined`:** Root 40 proves: on `WRITE (1)`, `caller_dom = app_dom in {3, 4, 5, 6} /\ src_hwm < 3 /\ src_fhwm < 2`; on `TCB-GRANT-MINT (2)`, `tcb_initiated = 1 /\ secure_mode = 1 /\ live_src_dom in {3, 4, 5, 6} /\ live_dst_dom = app_dom in {3, 4, 5, 6}`; on `READ (3)`, `caller_dom = app_dom in {3, 4, 5, 6}` (and on `read_mode = 1`, `src_hwm < 3 /\ src_fhwm < 2`); and on all 3 ops `(app_held_v3 &&& WC-HELD-V3-CLIP-FORBID) = 0`.
  - **`W12b_store_app_zero_non_ui_authority`:** Root 41 proves: on `CEILING (1)`, `reserved_dom in 64..99 /\ dom_sinks_cap = 2 /\ fs = net = ipc = ks = res = media = 0 /\ app_svn >= app_floor`; on `COMMIT (2)`, `staged_dom = receipt_dom in 64..99 /\ root18_decide_ok = 1 /\ app_svn >= live_app_floor`; and on both phases `(installed_held_v3 &&& WC-HELD-V3-STORE-FORBID) = 0`.
  - **`W12c_media_slot_cutoff_and_retire_permitted`:** Root 42 proves `ACQUIRE (1)`, `PENDING (2)`, and `ACTIVE (3)` all return `false` when `media_slots_enabled = 0 \/ unlocked = 0 \/ framed_ro = 1 \/ quarantined = 1`, require exact device-class bit binding (`req_sensor = 3 -> (held_v3 &&& 512) = 512`, `req_sensor = 4 -> (held_v3 &&& 1024) = 1024`; speaker-only `2048` fails both), and require `indicator_on = 1` on `PENDING`/`ACTIVE`; while `RETIRE-COMPLETE (4)` is permitted (satisfiable) even when `media_slots_enabled = 0 /\ unlocked = 0 /\ quarantined = 1`.
  - **`W12d_v3_epoch_advance_revokes_coherence`:** For any fixed `subs_v3`, if Root 43 holds at `E1` and Root 44 holds for `(subs_v3, E1, E2)`, then Root 43 is `false` at `E2` with `E1`'s recorded epochs -- accompanied by explicit witnesses for (a) same-boot V3-only epoch advance (`boot2 = boot1 /\ gen2 = gen1`), (b) reboot with per-boot counter reset (`boot2 = boot1 + 1`, per-boot `9 -> 1`, persistent `vlt_sync_ep` monotonic), and (c) negative rejection of non-participating-only epoch change!
  - **`W12e` per-branch constructive satisfiability & disabled-switch witnesses:** Explicit witness theorem for every dispatch branch of Roots `34..44` (including `GENESIS_ABSENT` restore, `UV1` under `anchor_mode = 0` and `HW-UNLOCK` under `anchor_mode = 2`, all 3 sync frame kinds, `TCB-GRANT-MINT`, both `TC-STORE` phases, all 4 media phases including `RETIRE-COMPLETE` with `media_slots_enabled = 0 /\ unlocked = 0 /\ quarantined = 1`, all 5 TCP-Srv phases, and disabled-switch denials for `ipv6_enabled = 0`, `vault_v2_enabled = 0`, `vault_sync_enabled = 0`, and `media_slots_enabled = 0`).

---

## 6. `AOSW3` Zero-Crypto Manifest, Auditor & Live Capstone KVM Gate

### 6.1 Closed `(aosw3 (version 3) ...)` Grammar, Canonicalization & Two-Pass `held-v3` Derivation (`lib/os_whole_audit_v3.aln`)

Matches `tools/os_whole_audit.aln#L322` (`(aosw1 ...)` and `(aosw2 ...)`):

- Top-level form: **`(aosw3 (version 3) ...)`**, accepting all `aosw2` keys PLUS five strictly allowlisted top-level V3 keys:
  - `(ipv6-policy (enabled 0|1) (pmtu-floor 1280) (mss-floor 1220) (ndp-max N) (ndp-pending P))` -- singleton; unconditionally validates `enabled in {0, 1}`, `pmtu-floor == 1280`, `mss-floor == 1220`, `ndp-max in 1..256`, `ndp-pending in 1..32`, `ndp-pending <= ndp-max` in **both** `enabled = 0` and `enabled = 1` modes!
  - `(tcp-srv-cap (dom D) (family-mask M) (bind-zone Z) (max-listeners L) (max-backlog B))` -- repeatable (zero or more); requires `D` declared in manifest apps, unique per `D`, `M in 1..3` (and rejects `(M & 2) != 0` when `ipv6-policy.enabled == 0`), `Z in {1, 2}`, `L in 1..8`, `B in 1..32`, and `D not in {18, 19} U [33..48] U [64..99]`.
  - `(vault-v2 (enabled 0|1) (hw-required 0|1) (sync-enabled 0|1) (transit-dom T))` -- singleton; requires `hw-required == 0 /\ sync-enabled == 0` when `enabled == 0`; when `enabled == 1`, requires `vault-profile.has-vault-mod == 1`; when `sync-enabled == 1`, requires `T` declared in manifest apps/drivers and `T not in {18, 19} U [64..99]`; when `sync-enabled == 0`, requires `T == 0`.
  - `(ui-v2 (clipboard-doms (D ...)) (store-doms (S ...)) (media-slots 0|1))` -- singleton; requires every `D` in `clipboard-doms` is declared, unique, and in `{3, 4, 5, 6}`; requires `store-doms` to equal the **exact** set of all declared manifest apps having `trust-class == 2` OR `dom in 64..99` (closing the `store-doms` omission attack), with every `S` unique, in `64..99`, `trust-class == 2`, and `ui-len == 1`.
  - `(boot-anchor (mode M) (aoshf-agg1-digest "64-hex"))` -- singleton; `M in {0 NONE, 1 FLOORPORT, 2 TPM-AOSHF-AGG1}`; when `M == 2`, requires non-zero lowercase 64-hex `aoshf-agg1-digest`; when `vault-v2.hw-required == 1`, requires `M in {1, 2}`.
- **Strict parser vs semantic error-code separation (pinned in Wave test `T-V3-ERR-CODES`):**
  - Structural/syntax violations (missing required singleton section, duplicate key, unknown key, wrong type/arity) emit `ERR_WOS_ARG`.
  - All semantic domain/range/policy violations emit their owning Pass-2 section code (`ERR_WOS_V3_IPV6`, `ERR_WOS_V3_TCP_SRV`, `ERR_WOS_V3_VAULT_SYNC`, `ERR_WOS_V3_CLIPBOARD`, `ERR_WOS_V3_STORE`, `ERR_WOS_V3_ANCHOR`, `ERR_WOS_V3_MEDIA`), evaluated strictly in Pass-2 order.
- **Strict version/section fail-closed rules:**
  - `(aosw1 ...)` requires `(version 1)` and rejects all V2/V3 keys (`ERR_WOS_ARG`).
  - `(aosw2 ...)` requires `(version 2)` and rejects all V3 keys (`ERR_WOS_ARG`).
  - `(aosw3 ...)` requires `(version 3)` and all four singleton V3 sections (`ipv6-policy`, `vault-v2`, `ui-v2`, `boot-anchor`).
  - CLI flags: default accepts `{1, 2, 3}`; `--require-v2` accepts `{2, 3}` and rejects `1` (`ERR_WOS_VERSION`); `--require-v3` accepts `{3}` only and rejects `1` and `2` (`ERR_WOS_VERSION`); `--require-v2 --require-v3` enforces `--require-v3`.
- **Deterministic two-pass `held-v3` derivation & fixed Pass-2 error precedence:**
  - **Pass 1 (accumulate complete 28-bit `held-v3` and `has-space4-cap` per declared domain):**
    - Bits `0..23`: derived from V1 (`fscap`, `netcap`, `uicap`, `devcap`, `kscap`) and V2 (`wl-driver`, `wlcap`, `vltcap`, `vault-space`, `vault-ui`) rows.
    - Bit `24` (`WC-HELD-NET-TCP-SRV`): set iff domain appears in `tcp-srv-cap`.
    - Bit `25` (`WC-HELD-VLT-V2-SYNC`): set on `dom 18` (`vaultd`) and `dom 19` (`alien-key`) iff `vault-v2.sync-enabled == 1`.
    - Bit `26` (`WC-HELD-UI-CLIPBOARD`): set iff domain appears in `ui-v2.clipboard-doms`.
    - Bit `27` (`WC-HELD-UI-STORE-APP`): set iff domain appears in `ui-v2.store-doms`.
    - `has-space4-cap(dom)`: true iff any `fscap` row of `dom` targets `space == 4`.
  - **Pass 2 (fixed deterministic check order):**
    1. **`ipv6-policy` (`ERR_WOS_V3_IPV6`):** validate bounds unconditionally and cross-check `tcp-srv-cap` IPv6 bit `2` when `enabled == 0`.
    2. **`tcp-srv-cap` (`ERR_WOS_V3_TCP_SRV`):** validate domain/zone/ceiling bounds, require `(held-v3 & WC-HELD-NET-LISTEN) == WC-HELD-NET-LISTEN` (every TCP server holds a matching listen grant), and enforce `(held-v3 & WC-HELD-V3-TCP-SRV-FORBID) == 0` (`251,592,224`, so a domain in both `tcp-srv-cap` and `clipboard-doms` deterministically emits `ERR_WOS_V3_TCP_SRV`).
    3. **`vault-v2` (`ERR_WOS_V3_VAULT_SYNC`):** whenever `vault-v2.enabled == 1`, enforce `dom 19` (`alien-key`, if declared) satisfies `(held-v3 & WC-HELD-V3-VLT-UI-FORBID) == 0`; whenever `sync-enabled == 1`, additionally enforce `dom 18` satisfies `(held-v3 & WC-HELD-V3-VLT-SYNC-FORBID) == 0`, and `transit-dom` has `(held-v3 & (WC-HELD-NET-ENDPOINT | WC-HELD-WL-RADIO)) != 0`, `(held-v3 & (WC-HELD-MASK-V3-ALL-VLT | WC-HELD-UI-STORE-APP)) == 0`, and `has-space4-cap(transit-dom) == false`.
    4. **`clipboard-doms` (`ERR_WOS_V3_CLIPBOARD`):** validate domain membership in `{3, 4, 5, 6}` and enforce `(held-v3 & WC-HELD-V3-CLIP-FORBID) == 0`.
    5. **`store-doms` (`ERR_WOS_V3_STORE`):** enforce set equality with all declared apps having `trust-class == 2 \/ dom in 64..99` (rejecting omitted `TC-STORE` apps), enforce `(held-v3 & WC-HELD-V3-STORE-FORBID) == 0`, and enforce zero `fscap`, `netcap`, `devcap`, `kscap`, `wlcap`, `vltcap`, or media `uicap` rows.
    6. **`boot-anchor` (`ERR_WOS_V3_ANCHOR`):** enforce mode/digest and `hw-required == 1 => mode in {1, 2}`.
    7. **`media-slots` (`ERR_WOS_V3_MEDIA`):** when `ui-v2.media-slots == 0`, reject any declared app holding `WC-HELD-MASK-UI-MEDIA` (`512 | 1024 | 2048`) and bind runtime Root 42 `media-slots-enabled = 0`.
- **Byte-for-byte deterministic `canonical-v3-spec` & `aosw3_digest` (verified by Wave test `T-V3-DIGEST-CANON`):**
  - `canonical-v3-spec` serializes sections in exact fixed order:
    1. `ipv6:<enabled>,<pmtu>,<mss>,<ndp_max>,<ndp_pending>;`
    2. `tcpsrv:` followed by `tcp-srv-cap` rows sorted strictly ascending by `dom` as `<dom>:<fmask>:<zone>:<maxl>:<maxb>,` + `;`
    3. `vlt2:<enabled>,<hw_req>,<sync_en>,<transit_dom>;`
    4. `ui2:clip=` + `clipboard-doms` sorted ascending CSV + `,store=` + `store-doms` sorted ascending CSV + `,media=<media_slots>;`
    5. `anchor:<mode>,<lowercase_64hex_or_empty>;`
  - `aosw3_digest = sha256("AOSW3:" || aosw2_digest || ":" || canonical-v3-spec)` via builtin `sha256` (zero crypto imports). Tested for permutation invariance (reordered `tcp-srv-cap` / `clipboard-doms` / `store-doms` yield identical `aosw3_digest`) and single-field sensitivity (flipping any V3 field changes `aosw3_digest`). Stripping V3 top-level sections and relabeling `(aosw2 (version 2) ...)` is rejected both by `--require-v3` and by `AOSWS1` digest binding.

### 6.2 Live Capstone KVM Boot + `AOSW3` Policy Audit Gate (`tests/os/run_os_capstone_aosw3_test.aln`)

- **Honest scope statement:** Boots the real 4-vCPU KVM Capstone `unified.elf` V2.1 (`--tpm-file`, pinned deterministic TPM state file) to capture live Stage-1 -> init -> blk/files/display/nic + KeystoreCap + `AOSKBLK1` + cold-reboot SVN/OID/anchor provenance, hashes the live V2.1 TPM anchor transcript to bind `boot-anchor.aoshf-agg1-digest` (mode `2`) to that exact KVM boot, and combines it with declared V3 IPv6/TCP-Srv/Vault-V2/UI-V2 policy rows in a canonical `(aosw3 (version 3) ...)` manifest (explicitly labeled as live-KVM-boot-provenance + static-V3-policy audit).
- **KVM availability policy:** If `/dev/kvm` is absent or inaccessible without `--require-kvm`, prints `[SKIP] run_os_capstone_aosw3_test: /dev/kvm not available` and still runs the complete offline `AOSW3` positive + hostile mutation matrix; with `--require-kvm`, fails closed with non-zero exit if `/dev/kvm` cannot open RW.
- **Determinism & 12-case negative matrix (asserting exact `ERR_WOS_*` codes):**
  1. Downgraded `(aosw2 (version 2) ...)` under `--require-v3` -> `ERR_WOS_VERSION`.
  2. Missing required V3 top-level section (`boot-anchor`) in `(aosw3 ...)` -> `ERR_WOS_ARG`.
  3. `tcp-srv-cap` binding `PUBLIC (3)` or `dom = 18` (`vaultd`) -> `ERR_WOS_V3_TCP_SRV`.
  4. Cross-section overlap: same domain in both `tcp-srv-cap` and `ui-v2.clipboard-doms` -> `ERR_WOS_V3_TCP_SRV`.
  5. `vault-v2` `sync-enabled = 1` with `transit-dom = 18` or `transit-dom` holding Space-4 `fscap` -> `ERR_WOS_V3_VAULT_SYNC`.
  6. `ui-v2.clipboard-doms` containing `18`, `19`, or `64` (with `vault-v2.enabled = 0` on `18`/`19` fixtures so Pass-2 step 4 isolates `ERR_WOS_V3_CLIPBOARD`; when `vault-v2.enabled = 1`, step 3 deterministically catches `19` first with `ERR_WOS_V3_VAULT_SYNC`, pinned in `T-V3-ERR-CODES`) -> `ERR_WOS_V3_CLIPBOARD`.
  7. `ui-v2.store-doms` containing `64` with an `fscap` or `netcap` row, or out-of-range dom `50` -> `ERR_WOS_V3_STORE`.
  8. Omitted `TC-STORE` app: declared app with `dom = 65` (`trust-class = 2`) missing from `ui-v2.store-doms` -> `ERR_WOS_V3_STORE`.
  9. `boot-anchor` `mode = 2` with all-zero `aoshf-agg1-digest` -> `ERR_WOS_V3_ANCHOR`.
  10. `vault-v2.hw-required = 1` with `boot-anchor.mode = 0` -> `ERR_WOS_V3_ANCHOR`.
  11. `ipv6-policy.enabled = 0` with `tcp-srv-cap.family-mask = 2` (IPv6) or `pmtu-floor = 1200` -> `ERR_WOS_V3_IPV6`.
  12. `ui-v2.media-slots = 0` while a declared app holds Camera/Mic media `uicap` -> `ERR_WOS_V3_MEDIA`.

---

## 7. Verification Gates & Acceptance Criteria

- `make verify-os-whole-access`: re-extracts `OsWholeSystemExtracted.lean` via `build/alien-lean` from `lib/os_whole_access.aln` and compiles all five Lean files (`OsWholeSystemExtracted.lean`, `OsWholeSystemSafety.lean`, `OsWholeSystemSafetyV2.lean`, `OsWholeSystemSafetyV3.lean`, `AlienOsWholeSystemCert.lean`) under Lean `4.36.0` `Init`-only `-DwarningAsError=true` with `0 sorry` and `0` user axioms.
- `make test-os-whole-access` & `make test-os-capstone-aosw3`: runs `run_os_whole_access_test.aln`, `run_os_whole_audit_test.aln` (V1 + V2 + V3 + `T-V3-DIGEST-CANON`), `run_os_whole_kernel_test.aln` (`T-V3-V6-FOLD`, `T-V3-TCPSRV-LIFECYCLE`, `T-V3-ANCHOR-BIND`, `T-V3-COH-BIND`), `run_os_whole_proof_test.aln` (`T-V3-EXTRACT`), and `run_os_capstone_aosw3_test.aln`.
- `make test-alienfs-modularity`: confirms `0 B` delta on `T0`, `T1`, `T1-Enc`, and Stage-1, and `0` crypto edits/imports.
- `./build/alien-test --only 0`, `make check-test-hygiene`, and `tools/scripts/sync-doc-links.aln --check`: 0 violations, 0 unwired tests/proofs, 0 drifted links.

