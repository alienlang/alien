# AlienOS Networking v2 Design Specification (`os_net_*` v2)

- **Status:** Shipped / Archived Historical Design Record (v16.0 approved and 100% landed across `anet-v2-0..4`; extended by [AlienOS Networking v3](alien-os-networking-v3-design.md); see canonical live guide in [`docs/os-networking.md`](../../os-networking.md)).
- **Builds On (Unmodified v1 Core Spine & Landed Foundations):**
  - [`docs/designs/os/alien-os-networking-design.md`](alien-os-networking-design.md) (`lib/os_net_access.aln`, `N1..N19`, `K1..K18`, `AOSN1` v3)
  - [`docs/designs/os/alien-fs-proven-access-design.md`](alien-fs-proven-access-design.md) (`ACC_MAX_ID`, 6-bit sink ABI, `DomainState`, `DomainProvLock`)
  - [`docs/designs/os/alien-os-hw-hal-design.md`](alien-os-hw-hal-design.md) (`os_hal_core`, `os_hal_types`, `os_time`, `os_dev_access`)
  - [`docs/designs/os/alien-os-capstone-design.md`](alien-os-capstone-design.md) (freestanding Typed Alien-S leaves & `C4b` Lean bridge)
  - [`lib/browser/os_browser.aln`](../../../lib/browser/os_browser.aln) (`TabPolicy`), [`lib/browser/limits.aln`](../../../lib/browser/limits.aln), [`lib/browser/cors.aln`](../../../lib/browser/cors.aln), and read-only [`docs/cryptography.md`](../../cryptography.md) / `acr_*` modules.

---

## 0. Status, Round 1 Resolution, Scope, Shared Spine Compatibility & Hard Boundaries

### 0.1 Round 1 Resolution Table (v1.0 -> v2.0)

Archived (consolidated across `### 0.1` through `### 0.15` below).

### 0.2 Round 2 Resolution Table (v2.0 -> v3.0)

Archived: folded into final v16.0 specification below.

### 0.3 Round 3 Resolution Table (v3.0 -> v4.0)

Archived: folded into final v16.0 specification below.

### 0.4 Round 4 Resolution Table (v4.0 -> v5.0)

Archived: folded into final v16.0 specification below.

### 0.5 Round 5 Resolution Table (v5.0 -> v6.0)

Archived: folded into final v16.0 specification below.

### 0.6 Round 6 Resolution Table (v6.0 -> v7.0)

Archived: folded into final v16.0 specification below.

### 0.7 Round 7 Resolution Table (v7.0 -> v8.0)

Archived: folded into final v16.0 specification below.

### 0.8 Round 8 Resolution Table (v8.0 -> v9.0)

Archived: folded into final v16.0 specification below.

### 0.9 Round 9 Resolution Table (v9.0 -> v10.0)

Archived: folded into final v16.0 specification below.

### 0.10 Round 10 Resolution Table (v10.0 -> v11.0)

Archived: folded into final v16.0 specification below.

### 0.11 Round 11 Resolution Table (v11.0 -> v12.0)

Archived: folded into final v16.0 specification below.

### 0.12 Round 12 Resolution Table (v12.0 -> v13.0)

Archived: folded into final v16.0 specification below.

### 0.13 Round 13 Resolution Table (v13.0 -> v14.0)

Archived: folded into final v16.0 specification below.

### 0.14 Round 14 Resolution Table (v14.0 -> v15.0)

Archived: folded into final v16.0 specification below.

### 0.15 Round 15 Resolution & Maintainer Escalation Record (v15.0 -> v16.0)

Archived: v16.0 settled after Round 15 under [`docs/design-review.md`](../../design-review.md) and landed 100% across `anet-v2-0..4` on `main`.

### 0.16 Scope of v2 (Four Engineering Pillars)

1. **Pillar 1 (`anet-v2-1`): Native Client TCP & HW-HAL Live Integration** -- pure sans-I/O RFC 9293 + RFC 5681 client TCP (`os_net_tcp_access`, `os_net_tcp`, `OsNetTcpSafety.lean`: 13 public / 56 total theorems), driver-neutral `LinkBackend` (`os_net_hal_link`, `os_net_core_ifc`), `timed` Roughtime support (`os_net_timed`), and qualified native entropy (`os_net_entropy_hal`).
2. **Pillar 2 (`anet-v2-2`): Host Modern Transports** -- IPv6 AAAA / TCP6 + native IPv6/NDP codec (`os_net_ipv6`), duplex TLS 1.3 lanes for `wss://` (`os_net_ws*`) and `alnr://` (`os_net_alnr*`), and pure HTTP/3 + static QPACK codec (`os_net_h3`, `os_net_quic_host`).
3. **Pillar 3 (`anet-v2-3`): AlienBrowser `TabPolicy` Per-Tab Fetch Adapter & Service** -- `lib/browser/net_tab.aln` and `lib/browser/net_svc.aln` binding per-tab `(tab_slot, tab_gen, nav_token_str)` tickets and K13 redirect continuations on `host`/`mock` backends.
4. **Pillar 4 (`anet-v2-4`): Native TLS & Capstone V2 Freestanding Scalar Leaves** -- `TlsSansIoPort`, `os_net_tls_native`, `os_net_t1_tls_loop` (`T1-TLS` Profile 2 PIN-only), and 6 freestanding Typed Alien-S scalar leaves (`os_net_freestanding`, `OsNetFreestandingBridge.lean`: 9 public / 31 total theorems).

### 0.17 Shared Spine Compatibility & Non-Goals

- Preserves v1 `ACC_MAX_ID = 2^52 - 1`, closed 6-bit sink ABI (`SINK-NET-EXTERNAL = 16` only in v2), domain registry (`1..13`, `14=display`, `33=timed`, `46=nic_drv`), all 17 `os_sys` error codes, and `K1..K18` + `K5` lock ordering verbatim.
- Deferred in v2 (later addressed in [Networking v3](alien-os-networking-v3-design.md)): listeners/loopback, native IPv4 off-link gateway, `T1-TLS` CA mode, live QUIC v1 client, HTTP/2, `T3-Wasm` `browser-live` V2 tab tickets, and HW-HAL live Path A/B resume.

### 0.18 Hard Boundaries

`CRYPTO_HITS = 0`, Wave R0 caps (`<= 2,000` LOC/file, `<= 150` LOC/fn, 0 waivers), pure `--caps none --strict-types` core modules with zero transitive `os_sys` imports, clean ASCII, zero tables.

---

## 1. Module Architecture, Exact Direct Import Graph, Profile Closures & Purity Tiers

### 1.1 New v2 Module Inventory (Strictly Acyclic Across Waves 0..4)

- **Wave `anet-v2-0` (scaffolding & Wave R0 splits):** `os_net_core_v2` (pure), `os_net_core_route` (pure), `os_net_http1_codec` (pure), `os_net_native_core` (`!io`, zero virtio/TCP/IPv6), `os_net_host_state`, `os_net_host_resolve`, `os_net_host_http`, `os_net_host_duplex`.
- **Wave `anet-v2-1`:** `os_net_tcp_access` (zero-import extracted kernel), `os_net_tcp` (pure), `os_net_hal_link`, `os_net_timed`, `os_net_entropy_hal`.
- **Wave `anet-v2-2`:** `os_net_ipv6`, `os_net_ws_codec`, `os_net_ws`, `os_net_alnr_codec`, `os_net_alnr`, `os_net_h3`, `os_net_quic_host`.
- **Wave `anet-v2-3`:** `lib/browser/net_tab.aln` (pure), `lib/browser/net_svc.aln`.
- **Wave `anet-v2-4`:** `os_net_tls_native`, `os_net_t1_tls_loop`, `os_net_freestanding`.

### 1.2 Amended v1 Modules (Complete List, Single Owner & Wave R0 Headroom Plan)

Additive edits strictly within `<= 2,000` LOC to `os_net_abi` (`NetTimeInterval`), `os_net_profiles` (`AOSN1` v4), `os_net_core_state`, `os_net_core_ifc`, `os_net_core_pipe`, `os_net_core`, `os_net_client`, `os_net_dns`, `os_net_tls_host`, `os_net_native_loop`, `os_net_host_loop`.

### 1.3 Exact Profile Closures & Modularity Fixtures (v2)

Enforced by `tests/os/net/run_os_net_modularity_test.aln`: `t1.txt` / `t1_hal.txt` keep `0 B` of virtio/TCP/IPv6/TLS/host/browser; `t1_tls.txt` keeps `<= 128 KiB` static envelope; `t2_host_v2.txt` stays free of native/wasm modules.

---

## 2. Native Client TCP (`lib/os_net_tcp_access.aln`, `lib/os_net_tcp.aln`) & Lean 4 Safety Proof Plan

### 2.1 Closed Client-Only State Machine

9-state client-only FSM (`0 = TCP-CLOSED` through `8 = TCP-TIME-WAIT`, zero passive `LISTEN`/`SYN_RECEIVED`). Every transition into `TCP-CLOSED` bumps monotonic `tcp_gen`; terminal/quarantined/revoked/down states emit zero wire segments except authorized `Permit 5` `TIME-WAIT` tombstone ACKs.

### 2.2 Bounded Static Pools, Conserved Byte-Credit Ledger & `TIME-WAIT` Tombstones

- **Pools:** `MAX-TCP-CONNS = 1` (`T1-TLS`) or `64` (`T2`/`T3-HW`); separate `TcpTwTable` (`8` / `128` tombstones, `2 * MSL = 60,000 ms`) atomically reserved at active open so `TIME-WAIT` never consumes `K7` active slots.
- **Conserved byte-credit ledger:** `tx_cap` and `rx_cap <= 65,536 B` (`8,192 B` on `T1-TLS`), single monotonic `rcv_right_edge`, `MAX-TCP-OOO-SEGS = 4`.
- **MSS, RTO & Congestion Control:** rejects peer MSS `< 536` (IPv4) or `< 1220` (IPv6); off-link IPv6 uses `eff_mtu = 1,280 B`; RFC 6298 integer SRTT/RTTVAR (`RTO 200..60,000 ms`, Karn's algorithm); RFC 5681 Slow Start, Congestion Avoidance, Fast Retransmit over payload-only `data_in_flight`; `MAX-SYN-RETX = 5`, `MAX-DATA-RETX = 8`, header-only zero-window probes.

### 2.3 Security Invariants (ISN Entropy, RFC 5961, Modular Serial Arithmetic & Control Budgets)

- Fail-closed qualified single-owner ISN draw from `os_net_entropy_hal` outside all locks (`K5`).
- Modular 32-bit serial arithmetic and RFC 9293 Table 5 4-case acceptability (`os-net-tcp-seq-in-wnd`).
- RFC 5961 blind-RST (exact `seg_seq == rcv_nxt`), blind-SYN challenge-ACK, and separate ACK plausibility vs `snd_una` advancement; RFC 1337 TIME-WAIT RST drop; interface-wide `IFC-MAX-CTRL-PKTS-PER-SEC` budget.

### 2.4 `NetBroker` Integration (Common Final Checked-Post Cut, Phase Permits & Pre-Reclamation Publication)

Single shared `net-live-authority-p` under `IfcQueueLock` (checking K14 `cap-active`, `os-net-lease-ok`, epochs, quarantine) projecting onto Normal Active Cut and `OrderlyCloseAuth`, partitioning every outbound TCP segment into 5 disjoint permits:
1. `Permit 1 (TCP-SETUP-CTRL)` (`conn_open == 0`, 0-payload setup/SYN/pre-Ready ACK).
2. `Permit 2 (TLS-HANDSHAKE-CT)` (`conn_open == 0`, birth class `CLS-TLS-HS`, `<= 32,768 B`).
3. `Permit 3 (APP-PAYLOAD-TX)` (3a first claim `CLS-APP` via `os-net-tx-chunk-ok`, 3b deferred/retx via `os-net-tcp-claimed-tx-ok`).
4. `Permit 4 (SESSION-CTRL)` (4a 0-payload `os-net-tcp-ctrl-emit-ok`, 4b post-handshake TLS control `CLS-SESSION-CTL <= 256 B`).
5. `Permit 5 (TW-TOMBSTONE-ACK)` (active-record-free `TIME-WAIT` kernel ACK under live lease/epoch).

Strictly terminal `net-close` and pre-reclamation `K17` terminal publication prevent stale completions from bleeding into reused slots.

### 2.5 Lean 4 Safety Proof Plan (Wired Into `make verify-aliennet`)

Mechanically extracts `lib/os_net_tcp_access.aln` into `bench/verify/os/OsNetTcpExtracted.lean` and proves `NT1..NT8` (`NT4-Active`, `NT4-Tombstone`, `NT4-Total`) in `bench/verify/os/OsNetTcpSafety.lean` (**13 public / 56 total** theorems, `0 sorry`).

---

## 3. HW-HAL Live Integration (`os_net_hal_link`, `net-resume`, `timed`, `os_net_entropy_hal`)

### 3.1 Driver-Neutral Frame Service Loop (`lib/os_net_hal_link.aln`)

Decouples `T1` and `T2`/`T3-HW` from `os_net_virtio` via HW-HAL's `LinkQual` (`rx-prefix = 0`, `rx-span = 1,514`, oversize-drop, completion/drain qualification) and 6-member `LinkBackend` contract with non-coherent `DMA-FROM-DEVICE`/`DMA-TO-DEVICE` sync.

### 3.2 Fault Recovery Scaffold, Fail-Closed Interlock Gate, Path B Scope & Complete `net-ifc-on-hal-latch` (`lib/os_net_core_ifc.aln` + `lib/os_net_hal_link.aln`)

Implements the 7-state `net-ifc-on-hal-latch` scaffold while keeping live automatic Path A/B resume fail-closed (`net-ifc-supports-resume-p` returning `nil`) until HW-HAL checked-post/checked-commit interlocks land in [Networking v3](alien-os-networking-v3-design.md).

### 3.3 `timed` (`dom = 33`) Roughtime-Only Support & `lib/os_net_timed.aln` (HW-HAL Section 5.2)

Provides bounded authenticated Roughtime-only UDP (port 2002) interval feeds (`NetTimeInterval(quality, lo_ms, hi_ms)`) for `dom = 33`; unauthenticated port-123 NTP stays disabled.

### 3.4 Qualified Native Entropy (`lib/os_net_entropy_hal.aln`, HW-HAL Section 5.3 Verbatim)

Single-owner consume-once HAL entropy source (`HalEntropyStateV2`, bounded seqlock retries `<= 8`, health/qualification flags) failing closed with `ERR_NOSYS` / `ERR_STATE` when unqualified or exhausted.

---

## 4. IPv6 Data Path (Host AAAA / TCP6 + Native IPv6 / NDP Codec)

### 4.1 Exact Zone Classification Reuse (`os-net-zone-v6`) & Family Normalization

Reuses unmodified extracted `os-net-zone-v6`: normalizes `::ffff:0:0/96` to canonical IPv4 first, denies NAT64 `64:ff9b::/96` and IMDS (`fd00:ec2::254`, `fd20:ce::254`), keeps `::1` as `ZONE-LOOPBACK (1)` (denied in v2), and applies backend-aware `os-net-effective-zone-v6` (reclassifying on-link certified prefixes to `ZONE-LAN`, denying off-link ULA, routing off-link `ZONE-PUBLIC` via certified `gateway_ipv6`).

### 4.2 Host AAAA DNS Resolution & IPv6 Dialing (`os_net_dns` + `os_net_tls_host`)

Gated by `AOSN1` `global_flags` bit 3 (`allow_ipv6 = 1`); emits hardened `K11` QTYPE 28 (`AAAA`) queries and dials classified IPv6 literals over `acr-tcp6-connect-opt`.

### 4.3 Native IPv6 & NDP / ICMPv6 Pure Wire Codec (`lib/os_net_ipv6.aln`)

Pure IPv6 header (rejecting extension headers and zero UDP checksums) + NDP Neighbor Solicitation/Advertisement codec with pending-only current-epoch NA completion and explicit on-link security residual disclosure (NDP is unauthenticated L2/L3 resolution, not peer auth).

---

## 5. Duplex TLS (`os_net_ws`, `os_net_alnr`) & Host QUIC / HTTP/3 (`os_net_h3`, `os_net_quic_host`)

### 5.1 Shared Duplex TLS 1.3 Lane Contract (`wss://` and `alnr://`)

Shared full-duplex TLS 1.3 framing enforcing `K1..K18`, per-direction credit bounds, and deterministic dual-lane key/connection scrubbing on close or invalidation.

### 5.2 WebSocket Codec (`lib/os_net_ws_codec.aln`) & Adapter (`lib/os_net_ws.aln`)

Pure RFC 6455 incremental fragmentation decoder (`<= 1 MiB` reassembly published in `<= 64 KiB` chunks, streaming UTF-8 validation, strict masking/control-frame bounds) bound to `wss://` (scheme bit 2).

### 5.3 Typed `ALNR` RPC Codec (`lib/os_net_alnr_codec.aln`) & Adapter (`lib/os_net_alnr.aln`)

Length-framed typed RPC wire codec bound to `alnr://` over the same duplex TLS 1.3 lane.

### 5.4 Host QUIC / HTTP/3 Client Lane (`lib/os_net_h3.aln` + `lib/os_net_quic_host.aln`)

Pure HTTP/3 frame + static-table QPACK codec (`os_net_h3`) verified offline; live QUIC dialing in `os_net_quic_host` fails closed `ERR_NOSYS` in v2 until QUIC v1 lands in [Networking v3](alien-os-networking-v3-design.md).

---

## 6. AlienBrowser `TabPolicy` Per-Tab Fetch Adapter (`lib/browser/net_tab.aln`) & Service (`lib/browser/net_svc.aln`)

### 6.1 Opaque Per-Tab Fetch Ticket, Authoritative `TabPolicyView` & Positive 56-Bit `nav_token`

Defines per-tab `TabFetchTicket` bound to `(tab_slot, tab_gen, nav_token_str)` (positive 56-bit decimal string) and `DestDeliveryTicket` tracking `validator` handoff credits without holding canonical `.amlb` bytes inside `net_svc`.

### 6.2 Dual Gate: Resource-Kind Admission, CORS, Backend Scope & Complete K13 Continuation (`redirect_limit = 0`)

Routes `RES-DOC-NAV` and `RES-EMBED` strictly through `net -> validator (ch-net-val) -> chrome (ch-val-chrome) -> dest-tab (ch-<dest-slot>-in)` with `SINK-IPC-LOCAL` egress + `os-acc-hwm-recv` provenance mediation on both data legs and control-metadata transfers into `chrome`, while verifying `NavResult.raw-sha256 == CapRequest.raw-sha256` before target recycle and executing K13 redirects hop-by-hop (`redirect_limit = 0` per broker hop).

### 6.3 Authoritative Linearization (Hosted/Model Scope), One-Use Dispatch Claim & Provenance Model

`os-net-tab-reconcile` cancels tickets on slot recycle/drain, retains cancellation tombstones and `MAX-TAB-INFLIGHT` credits until physical `CloseRetired` or broker-confirmed `NoHandleFinal(dispatch-id, err-code)` (releasing exactly once), and invokes `net-req-close-retire` outside the serialization cut.

---

## 7. Native TLS (`TlsSansIoPort`, `os_net_tls_native`, `T1-TLS`) & Capstone V2 Freestanding Leaves

### 7.1 Crypto-Owned `TlsSansIoPort` Interface Contract (`CRYPTO_HITS = 0`)

Read-only sans-I/O TLS 1.3 port contract with caller-owned `16,656 B` record buffers, class-homogeneous ciphertext takes, explicit `AUTH_EOF` vs unauthenticated truncation (`ERR_NET_RESET`), and mandatory `TlsSansIoScrub`.

### 7.2 Pure Native TLS Adapter (`lib/os_net_tls_native.aln`) & `T1-TLS` Profile `2`

Pure TLS 1.3 record/handshake state machine (`os_net_tls_native`) and `T1-TLS` PIN-only (`tls_mode = 3`) executor (`os_net_t1_tls_loop`, `109,040 B <= 128 KiB` static RAM envelope, zero `os_net_dns` dependency).

### 7.3 Capstone V2 Freestanding Scalar Leaves (`lib/os_net_freestanding.aln`) & Lean 4 Bridge

Six freestanding Typed Alien-S scalar leaves (`os_net_zone_v4`, `os_net_zone_ok`, `os_net_prov_ok`, `os_net_dial_allowed_core`, `os_net_tx_chunk_ok`, `os_net_rx_chunk_ok`) verified via `OsNetFreestandingBridge.lean` (**9 public / 31 total** theorems, `0 sorry`) to discharge Capstone `C4b`.

---

## 8. `AOSN1` Policy Extensions & Backwards Compatibility (`V1..V15` + v2 Flags)

### 8.1 Canonical Wire Compatibility (`version = 3` Preserved + Canonical `version = 4` Native IPv6)

Preserves `version = 3` bit-for-bit; adds `version = 4` carrying IPv6 interface fields (`has_v6`, `ipv6`, `v6_prefix_len`, `gateway_ipv6`, `link_local_ipv6`) and `global_flags` bit 3 (`allow_ipv6`).

### 8.2 Amended Validator Rules (`V1..V15`, All Fail-Closed)

Extends `V1..V15` to validate IPv6 prefix lengths (`1..128`), unicast link-local `fe80::/10`, non-denied certified gateways, and family-consistent resolvers/grants fail-closed.

---

## 9. Threat Model, Adversarial Test Matrix, Benchmarks & Track Plan

### 9.1 v2 Threat Model Delta & Security Invariants

Covers blind TCP RST/SYN/ACK spoofing (RFC 5961), `TIME-WAIT` assassination (RFC 1337), tiny-MSS amplification (`NT8`), IPv6 mapped/NAT64/IMDS SSRF, unauthenticated TLS `FIN` truncation, cross-tab stale browser delivery, and post-close TX emission (`NT4-Total`).

### 9.2 Adversarial Test Matrix (Wired Into `make test-aliennet` & `make verify-aliennet`)

Wired suites: `tests/os/net/run_os_net_tcp_test.aln`, `tests/run_os_net_hal_test.aln`, `tests/run_os_net_ipv6_test.aln`, `tests/run_os_net_duplex_test.aln`, `tests/os/net/run_os_net_browser_tab_test.aln`, `tests/run_os_net_tls_native_test.aln`, `tests/os/net/run_os_net_freestanding_test.aln`, plus `make verify-aliennet`.

### 9.3 Benchmarks (Zero Fabricated Numbers; Strictly Comparable Methodology)

Deferred full cross-stack comparative benchmarks to `bench/os_net/run_bench.aln` (landed in [Networking v3](alien-os-networking-v3-design.md)).

### 9.4 Sequenced 5-Track Implementation Plan (`anet-v2-0` First; Explicit Wave Prerequisites)

All five tracks (`anet-v2-0` through `anet-v2-4`) landed on `main` (raising live AlienNet Lean proofs to 532 public / 619 total at v2 completion, further expanded in v3).

---

## Appendix A: Normative v2 Structs, Wire Encodings & Packing Layouts

### A.1 Native TCP Core Structs (`lib/os_net_tcp.aln`)

Normative fields for `TcpConn`, `TcpTwEntry`, `TcpOutCmd`, and `TcpSeg` live directly in `lib/os_net_tcp.aln`.

### A.2 Native TCP Total Deterministic State Transition Table (9 States x All Events)

Complete 9-state (`0..8`) client-only transition table implemented in `lib/os_net_tcp_access.aln` and verified by `NT1..NT8` in `bench/verify/os/OsNetTcpSafety.lean`.

### A.3 Wire Layouts for v2 Codecs (`WS` Envelope, `ALNR`, `AOSN1` v4 Interface Extension, Roughtime `timed`)

Normative wire decoders live in `lib/os_net_ws_codec.aln`, `lib/os_net_alnr_codec.aln`, `lib/os_net_profiles.aln`, and `lib/os_net_timed.aln`.

### A.4 Freestanding Typed Alien-S Bounded-Slice Argument Buffers (`lib/os_net_freestanding.aln`)

Fixed flat scalar argument buffer layouts matching `OsNetFreestandingBridge.lean`.

### A.5 AlienBrowser `TabFetchTicket` & `TabPolicy` Bridge Error Mapping (`lib/browser/net_tab.aln`)

Maps AlienNet `NetOutcome` error codes deterministically onto browser fetch error codes without leaking cross-origin metadata.
