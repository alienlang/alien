# AlienOS Networking & Proven Egress Specification (`os_net_access` + `os_net_*`)

- **Status:** Shipped / Archived Historical Design Record (v31.0 approved and landed on `main`; extended and superseded for newer transports by [AlienOS Networking v2](alien-os-networking-v2-design.md) and [AlienOS Networking v3](alien-os-networking-v3-design.md); see canonical live documentation in [`docs/os-networking.md`](../../os-networking.md)).
- **Scope:** Capability-addressed, non-POSIX networking for AlienOS: (1) zero-import pure decision kernel [`lib/os_net_access.aln`](../../../lib/os_net_access.aln) (44 functions) mechanically extracted via `build/alien-lean` into `bench/verify/os/OsNetAccessExtracted.lean` (**510 public / 532 total** theorems across `OsNetAccessSafety`, `OsNetAccessObligations`, `OsNetAccessBridge`, and `AlienOsNetCert`), (2) `NetBroker` (`lib/os_net_core*.aln`) enforcing invariants `K1..K18`, (3) transport backends (`native`, `native-vmm`, `host`, `browser-live`, `mock`), and (4) certified per-boot network policy `AOSN1` v3.
- **Companion specifications:** [AlienFS & Proven Access](alien-fs-proven-access-design.md) (shared spine), [AlienOS App API & SDK](../../os.md), [AlienOS Networking v2](alien-os-networking-v2-design.md), [AlienOS Networking v3](alien-os-networking-v3-design.md).
- **Shared spine & hard boundaries:** `ACC_MAX_ID = 4503599627370495` (`2^52 - 1`), saturating counters (never wrap), closed 6-bit sink ABI (`SINK-LOCAL=1`, `SINK-UI-RENDER=2`, `SINK-IPC-LOCAL=4`, `SINK-NET-LOOPBACK=8`, `SINK-NET-EXTERNAL=16`, `SINK-AI-AGENT=32`; v1 grants use `16`), `DomainState` + `DomainProvLock[dom_id]`, canonical domain registry (`1..13`, `33=timed`, `46=nic_drv`), `CRYPTO_HITS = 0`, and Wave R0 caps (`<= 2,000` LOC/file, `<= 150` LOC/fn, 0 waivers).

---

## 0. Review Resolution Map

Archived: Rounds 1 through 29 tripartite adversarial review findings (final convergence `v31.0`, resolving FLOW rank-3 guard locator `F0 -> F1b`, native packet test ownership, and UDP rollover error codes) were folded into the normative specification below and implemented on `main`.

---

## 1. Thesis, Threat Model & Proof Boundary

### 1.1 Why Capability-Addressed Networking

Eliminates five POSIX networking hazards by construction:
1. **No ambient authority:** every outbound request, listener, and object export requires a live kernel-held `NetCap` naming host pattern, port range, scheme set, zone set, sink set, TLS mode, and quotas.
2. **Unified resolve-classify-dial:** the broker resolves DNS, classifies every answer through an extracted classifier (`os-net-zone-v4` / `os-net-zone-v6`), and dials strictly the exact classified literal.
3. **Broker-owned redirects (`K13`):** cross-origin hops strip caller credentials, headers, and bodies permanently and re-authorize every hop.
4. **Unified storage-network provenance:** application egress checks live `DomainState` provenance; network ingress merges provenance before any observation.
5. **Opt-in zero-bloat profiles:** `T0` links `0 B` of networking; `T1` links zero crypto.

### 1.2 Trust Model, Adversaries, Guarantees & Non-Goals

- **TCB:** Layer-0 kernel, `os_access`, `os_net_access`, `NetBroker`, read-only crypto modules, pinned `AOSP1` / `AOSN1` boot policies, plus backend-specific TCB (`MMU + IOMMU` on `native`, reference VMM on `native-vmm`, host OS/ACR on `host`, host browser on `browser-live`).
- **Guarantees (`G1..G8`):** `G1` no ambient authority; `G2` destination zone confinement; `G3` provenance-gated egress; `G4` TLS peer authentication before payload; `G5` single-use `ONESHOT` burn at commit; `G6` chain-sticky redirect safety; `G7` ingress provenance merge before observation; `G8` bounded revocation/quarantine tail.
- **Non-goals:** availability against peers/on-path attackers/`nic_drv`, traffic-analysis timing/size side channels, covert timing of permitted requests.

### 1.3 Proof Boundary

- **Mechanically verified (`OsNetAccessSafety.lean`):** theorems `N1..N19` and witnesses `NW1..NW19` over extracted `lib/os_net_access.aln` plus cross-module provenance bridge `N17` in `OsNetAccessBridge.lean`.
- **Stateful broker invariants (`K1..K18`, enforced by `os_net_core` and adversarial tests):** `K1` single egress reservation+claim (`H-TX`), `K2` ingress merge before exposure, `K3` burn at commit (`S4`), `K4` exact classified-literal dial, `K5` zero blocking I/O under Ranks 4-8/`IfcQueueLock`, `K6` 9-tuple epoch binding on `ConnRecord`, `K7` hierarchical connection ledgers, `K8` reboot-only quarantine, `K9` canonical 8-hop ancestor words, `K10` TLS session gate before payload, `K11` strict DNS all-answers validation, `K12` copy-out from DMA before parsing, `K13` chain-sticky redirect re-authorization, `K14` `ONESHOT` continuation projection, `K15` TLS leaf key consistency, `K16` closed mint paths (boot `AOSN1` + `net-derive`), `K17` single-transaction delivery publication with provenance merge, `K18` bidirectional DMA-vs-NetBroker pool exclusion.

### 1.4 Principals & Domain Registry

Uses AlienFS canonical domain IDs (`1..13`, plus `33 = timed` and `46 = nic_drv` for HW-HAL). `alien-browser` (`dom = 5`) is a single AlienOS principal; tabs are isolated inside AlienBrowser (extended by per-tab `TabFetchTicket` in v2/v3). `NetBroker` lives inside the kernel TCB (`dom = 1`) on native targets.

---

## 2. Profiles, Backends, Modules & Import Closures

### 2.1 Network Profiles

- **`T0`:** `0 B` static net RAM; zero `os_net*` modules linked.
- **`T1`:** Ethernet, ARP, IPv4, ICMPv4, UDP on `ZONE-LAN` only; certified host map; zero crypto; `<= 16,384 B` static net RAM.
- **`T1-TLS`:** Deferred to [Networking v2](alien-os-networking-v2-design.md) / [v3](alien-os-networking-v3-design.md).
- **`T2` / `T3-HW`:** `native` / `native-vmm` (connected UDP + DNS over UDP in v1; native TCP/IPv6/TLS added in v2/v3) and `host` (HTTP/1.1 + TLS 1.3 + DoH).
- **`T3-Wasm`:** `browser-live` (HTTPS `REQUEST` over host `fetch` with reduced guarantees) and `mock` (full deterministic simulation including flows).

### 2.2 Transport Backends & v1 Feature Matrix

Separates IPv4 literal dialing (`native`/`native-vmm`/`host`), DNS resolution (UDP/DoH), HTTP/1.1, TLS 1.3 (`host` in v1; native in v2/v3), `flow-export` (`host`/`mock`), and reduced browser-live `fetch`.

### 2.3 Module Inventory

Core v1 pure and effectful modules under `lib/os_net_*.aln`: `os_net_access` (zero-import extracted kernel), `os_net_abi`, `os_net_url`, `os_net_profiles`, `os_net_l2l3`, `os_net_dns`, `os_net_http1`, `os_net_flow`, `os_net_core_state`, `os_net_core_ifc`, `os_net_core_pipe`, `os_net_core_t1`, `os_net_core`, `os_net_client`, `os_net_virtio`, `os_net_native_loop`, `os_net_tls_host`, `os_net_host_loop`, `os_net_entropy_host`, `os_net_mock`, `os_net_wasm_port`, `os_net_wasm`.

### 2.4 Exact Import Closures per Profile

Enforced mechanically by `tests/os/net/run_os_net_modularity_test.aln` against checked-in closure manifests in `tests/fixtures/os_net_closures/` (`T0` zero net imports, `T1` zero crypto/host/wasm/browser imports, `T2-host` zero native/virtio/wasm imports, `T3-Wasm` zero native/acr/host imports).

### 2.5 Deferred Items & Companion Prerequisites

Items deferred in v1 (native TCP, native IPv6/NDP, HW-HAL `LinkBackend` & resume, `T1-TLS`, duplex `wss://`/`alnr://`, QUIC/HTTP/3, HTTP/2, native TCP server, `SINK-NET-LOOPBACK = 8`, AlienBrowser `TabFetchTicket`) were subsequently designed and landed in [AlienOS Networking v2](alien-os-networking-v2-design.md) and [AlienOS Networking v3](alien-os-networking-v3-design.md).

---

## 3. Proven Networking: `lib/os_net_access.aln`

### 3.1 Encodings

All decision roots take scalar fixnum-domain inputs (`inFix61`, `[0, ACC_MAX_ID]` for counters/epochs/timestamps, bitmasks for zones/schemes/sinks/ops/flags, 8-hop ancestor words `h0..h7` for `os-net-chain-alive`).

### 3.2 Kernel State

Pure stateless predicates evaluated by `NetBroker` over live snapshots of `NetCapRecord`, `DomainState`, `ConnRecord`, and `IfcState`.

### 3.3 Normative Reference Source

The full normative 44-function zero-import decision kernel is checked in verbatim at [`lib/os_net_access.aln`](../../../lib/os_net_access.aln) and mechanically extracted without edits into `bench/verify/os/OsNetAccessExtracted.lean`.

### 3.4 Lean 4 Theorems & Witnesses

Verified in `bench/verify/os/OsNetAccessSafety.lean`, `OsNetAccessObligations.lean`, `OsNetAccessBridge.lean`, and `AlienOsNetCert.lean` (**510 public / 532 total** theorems, `0 sorry`):

- `N1_lifecycle_and_quarantine`, `N2_zone_classification` (against independent literal `ZoneSpec`), `N3_zone_sink_confinement`, `N4_provenance_egress`, `N5_tls_session_gate`, `N6_scheme_port_host`, `N7_untrusted_confinement`, `N8_derive_attenuation`, `N9_redirect_policy`, `N10_stream_liveness_and_quota`, `N11_flow_pairing`, `N12_quota_no_overflow`, `N13_chain_alive_canonical`, `N14_listen_accept`, `N15_admin_supervisor_only`, `N16_deny_by_default_bounds`, `N17_prov_rule_matches_os_access`, `N18_revoke_authority`, `N19_relational_clauses`, plus witnesses `NW1..NW19`.

### 3.5 Extraction & Verification Pipeline

Extracted via `build/alien --expand-macros` + `build/alien-lean --module OsNetAccessExtracted --import-prelude`, checked by `make verify-aliennet` (`bench/verify/run_verify.aln --verify-acr-file`) with `#print axioms` audits and semantic mutation kills in `tests/run_os_net_access_test.aln`.

---

## 4. NetBroker Semantics

### 4.1 Global Lock Order, Reservations, Claims & the No-I/O Rule

Total lock order across AlienFS, AlienNet, and HW-HAL (acquired strictly in ascending rank, zero blocking I/O under AlienNet locks `K5`):
1. `StoreCoordinator` (AlienFS)
2. `DeliveryGate` (AlienFS)
3. `SpaceCommitBarrier[space_id]` (AlienFS)
4. `NetCoordinator` (AlienNet mutex: mint/derive/revoke/admin)
5. `NetDeliveryGate` (AlienNet writer-preferring RW: shared operational cuts; exclusive quarantine/reset/publish)
6. `ConnBarrier[id]` (per `OpRecord`/`ConnRecord`/`ResolveRecord`)
7. `NetSlotLock` (RW over `NetCapTable` & ledgers)
8. `DomainProvLock[dom_id]` (shared AlienFS/AlienNet provenance lock)
9. `AOSK -> Log/AOSB` (AlienFS) or `IfcQueueLock[ifc, q]` (AlienNet non-blocking NIC ring/doorbell cut)
10. HW-HAL device locks (ordered after Rank 9).

### 4.2 `NetOutcome` ABI & Milestones

Every non-blocking service call returns typed `NetOutcome` outcomes (`NetOk`, clean pre-commit failure, reset, or indeterminate after transport contact), with `K17` single-transaction publication merging ingress provenance before any caller-visible status/header/body byte is released.

### 4.3 Outbound Request Lifecycle (`net-request`, `net-open`)

Staged pipeline `S0..S9`: `S0` validate URL/headers/staging copy, `S1` cache lookup, `S2` resolver query if needed, `S3` classify all answers + route selection, `S4` commit & `ONESHOT` burn (`K3`), `S5` dial exact literal (`K4`), `S6` TLS session gate (`K10`), `S7` `H-TX` claimed writes (`K1`), `S8` RX copy-out + provenance merge (`K2`/`K17`), `S9` orderly close / redirect hop (`K13`).

### 4.4 AlienFS `flow-export` Composition (`net-flow-export`)

Composes a `CAP-FLAG-ONESHOT | CAP-FLAG-SCOPED-OBJ` AlienFS picker `ObjectCap` (`cap_kind = 2`, pinned `cid`, `sinks = 16`) with an HTTPS `NetCap` (`flow_method in {PUT, POST}`, exact `flow_path`, `max_redirects = 0`): `F0` returns an opaque rank-3 guard locator (`FsOwnerLookup`), `F1b` locks rank-3 before ranks 5..8, and `FsChunkCheck` authorizes per-chunk streaming with atomic burn at commit.

### 4.5 Ingress Provenance, FLOW Labels & DMA Exclusion

Applies `os-acc-hwm-recv` on every received peer/resolver outcome (`K17`) and enforces `K18` bidirectional DMA-vs-NetBroker pool separation so no delivery-eligible domain shares DMA memory with untrusted NIC rings.

### 4.6 Derivation, Revocation, Ledgers, Leases & Application Policies

`net-derive` enforces strict monotone attenuation (`N8`, `depth < 8`, `target_slots < 128`), hierarchical connection ledgers (`K7`), and `net-revoke` bumps `slot_epoch` (`N18`) immediately invalidating descendant chains (`N13`).

### 4.7 Network Quarantine

One-way terminal quarantine (`K8`, reboot-only exit in v1) under exclusive `NetDeliveryGate` halts all new reservations/claims and drains in-flight records cleanly.

### 4.8 Listeners & Loopback (Deferred)

Reserved in `os_net_access` (`N14`) in v1; implemented in [AlienOS Networking v3](alien-os-networking-v3-design.md).

### 4.9 Service Calls, Handles & Permission Matrix

Tier-2 non-blocking `os_sys` service calls (`net-request`, `net-open`, `net-send`, `net-recv`, `net-poll`, `net-close`, `net-flow-export`, `net-derive`, `net-revoke`, `net-admin`) operating on principal-bound `(handle, handle_gen)` pairs (foreign handle -> `ERR_PERM`).

---

## 5. Naming, Resolution & Address Classification

### 5.1 Canonical URLs (`os_net_url`)

Strict RFC 3986 parser rejecting userinfo, non-ASCII/unnormalized hosts, invalid ports, and ambiguous paths.

### 5.2 Host Patterns

Supports exact hostnames and single leading wildcard labels (`*.example.com`) checked against canonical lowercase hostnames; IP literals never match hostname wildcards.

### 5.3 Resolution

Checks certified host map and bounded DNS cache first (`S1`), then queries certified resolvers (`S2`) under hardened `DnsOpts` (`K11`) requiring **all** returned answers to pass zone classification before admission (`S3`).

### 5.4 Classification Rules

Uses extracted `os-net-zone-v4` and `os-net-zone-v6` (`0 = ZONE-DENY`, `1 = ZONE-LOOPBACK`, `2 = ZONE-LAN`, `3 = ZONE-PUBLIC`) plus native on-link effective-zone reclassification (`pipe-effective-zone-v4`), blocking IMDS (`169.254.169.254`, `fd00:ec2::254`, `fd20:ce::254`), unspecified, multicast, and reserved ranges.

---

## 6. Transport Security & Protocol Adapters

### 6.1 TLS Policy

Requires TLS 1.3 only (`tls_ver = 13`, `resumed = 0`, ALPN checked, `N5`) across modes `1 = CA`, `2 = CA+PIN`, `3 = PIN-only`, and optional hybrid PQ KEX (`kex_policy`).

### 6.2 `host` Backend Adapter (Exact Read-Only Calls)

Consumes `lib/acr_net.aln` and `lib/acr_tls.aln` strictly read-only (`CRYPTO_HITS = 0`), enforcing `K4` literal dialing and `K15` parsed-leaf key consistency between CertificateVerify and SAN/pin checks.

### 6.3 Native TLS Prerequisite: `TlsSansIoPort` (Crypto-Owned Request)

Specified as a v1 prerequisite; implemented in [Networking v2](alien-os-networking-v2-design.md) and upgraded to `TlsSansIoPortV2` in [Networking v3](alien-os-networking-v3-design.md).

### 6.4 HTTP/1.1 Adapter (`os_net_http1`)

Pure bounded HTTP/1.1 client codec (`<= 64 KiB` response head) enforcing `K13` per-hop redirect re-authorization and chain-sticky cross-origin stripping (`N9`).

### 6.5 Duplex TLS Adapters (Deferred)

Implemented as `wss://` (`os_net_ws*`) and `alnr://` (`os_net_alnr*`) in [Networking v2](alien-os-networking-v2-design.md).

### 6.6 L2, L3 & UDP Rules (`native`, `native-vmm`)

Bounded Ethernet II, ARP (on-link certified subnet only), IPv4 (no fragments/options), ICMPv4 minimal error handling, and connected UDP endpoints (`os_net_l2l3`).

### 6.7 Native TCP (Deferred)

Implemented in [Networking v2](alien-os-networking-v2-design.md) (`os_net_tcp_access`, `os_net_tcp`) and extended with native TCP server in [Networking v3](alien-os-networking-v3-design.md).

---

## 7. NIC Driver Isolation & Recovery (`native`, `native-vmm`)

### 7.1 Authority, Data Path & Completion Protocol

Untrusted Ring-3 `nic_drv` (`dom = 46`, zero NetCaps) owns zero policy authority; `NetBroker` copies every RX frame out of DMA into private memory (`K12`) and validates completion generations before parsing.

### 7.2 Fault Handling & Teardown Order

Faults fence the interface under exclusive `NetDeliveryGate`, wait for confirmed IOMMU/device teardown before releasing DMA frames, and keep faults terminal in v1 (automatic checked-post resume added in v2/v3).

### 7.3 `native-vmm` (Reference VMM) Contract

Uses the software DMA aperture of [`alien-os-smp-net.md`](alien-os-smp-net.md) on KVM guests.

### 7.4 Platforms Without an Enforceable DMA Boundary

Non-IOMMU `T1` boards link the frame driver into the kernel TCB with static pool-only programming and explicit board qualification.

### 7.5 Power Transitions

Suspends/quiesces interfaces through the ordered fence before platform power state transitions.

---

## 8. Browser Wasm Backends (`T3-Wasm`)

### 8.1 Confinement

Single-thread Wasm32 confinement with zero native/ACR/OS-socket imports (`tests/fixtures/os_net_closures/t3_wasm_prod.txt`).

### 8.2 `browser-live` (Reduced Guarantees)

Routes HTTPS `REQUEST` through host `fetch()` (`credentials: "omit"`, `redirect: "error"`) with explicit disclosure that the host browser controls DNS/IP/TLS and Private Network Access; `<= 12.3125 MiB` working set.

### 8.3 `mock`

Deterministic pure simulation backend supporting full `S0..S9` and `flow-export` coverage offline.

---

## 9. `AOSN1` Certified Network Policy

### 9.1 Wire Layout (Version 3)

Canonical little-endian binary policy (`"AOSN1POL"`, `version = 3`, global flags, domain rows, interface rows, resolver rows, host-map rows, and grant rows) with SHA-256 digest bound into `AOSP1` / boot manifests.

### 9.2 Boot Validator (`os_net_profiles`, All Rules Fail-Closed)

Validates rules `V1..V15` at boot: canonical version/flags, strictly sorted unique IDs, domain registry membership (`V6`), `allow_loopback = 0`, single native interface (`V11`), `PLAIN` LAN confinement (`V9`), and cross-checks against `AOSP1`.

### 9.3 Canonical Demo Policies & Certified Properties

Pinned canonical demo policies (`t0`, `t1`, `t2h`, `t3w`) certified by `AlienOsNetCert.lean`.

### 9.4 Runtime Changes

Policies are immutable for the lifetime of a boot; runtime updates require reboot/policy rollover.

---

## 10. Flagship Flows

### 10.1 AlienPic Single-Photo Upload (AlienFS + AlienNet)

`files` mints one `ONESHOT | SCOPED-OBJ` `ObjectCap` (`cid`-pinned, `sinks = 16`); `alien-pic` invokes `net-flow-export` through `NetBroker`, which burns the picker cap atomically at commit and streams the single verified photo over HTTPS without widening domain provenance.

### 10.2 AlienBrowser Chrome (Single Principal)

`alien-browser` (`dom = 5`) mediates all outbound HTTPS fetches through `NetBroker` under `ZONE-PUBLIC`-only grants (`N7` / `AOSN1`), merging ingress provenance into `dom = 5`.

---

## 11. Error Codes

Uses 17 canonical `os_sys` error codes (`net-err-codes` in `lib/os_net_abi.aln`), including `ERR_PERM`, `ERR_RIGHTS`, `ERR_INVAL`, `ERR_STATE`, `ERR_LIMIT`, `ERR_SIZE`, `ERR_CORRUPT`, `ERR_NOSYS`, `ERR_NET_RESET`, `ERR_NET_TIMEOUT`, `ERR_NET_PROTO`, and `ERR_NET_DNS`.

---

## 12. Performance & Footprint Targets (Provisional Until Measured in `anet-5`)

### 12.1 Measured Native `-O2` + Typed Alien-S S2 Results (`anet-5`)

Measured and continuously verified via `bench/alien_os/aliennet_bench.aln --check` (wired into `make test-aliennet`) and superseded for full v3 comparative benchmarking by `bench/os_net/run_bench.aln`.

---

## 13. Verification Matrix & Partitioned 6-Track Roadmap

### 13.1 Verification Matrix

Covered by `make verify-aliennet` (Lean 4 `OsNetAccess*` + `AlienOsNetCert`) and `make test-aliennet` (`tests/run_os_net_access_test.aln`, `tests/os/net/run_os_net_modularity_test.aln`, `tests/run_aliennet_{l2l3,dns,http,flow_exec,mock,test}.aln`, `tests/os/net/run_os_net_proto_test.aln`).

### 13.2 Tracks (Disjoint File Ownership)

All six v1 tracks (`anet-0` through `anet-5`) landed on `main` and were extended by v2 (`anet-v2-0..4`) and v3 (`anet-v3-0..5`).

---

## Appendix A: Normative Structs, Encodings & Verified Golden Vectors

### A.1 Core Structs

Canonical structs (`NetCapRecord`, `ConnRecord`, `OpRecord`, `ResolveRecord`, `IfcState`, `FsOwnerLookup`, `NetResponseHead`, `NetOutcome`) live in `lib/os_net_abi.aln` and `lib/os_net_core_state.aln`.

### A.2 Encodings

Fixed little-endian binary encodings for `AOSN1` v3 records, bitmasks, and canonical 8-hop ancestor words.

### A.3 Verified Golden Vectors

Pinned policy SHA-256 digests and wire golden vectors live directly in `bench/verify/os/AlienOsNetCert.lean` and `tests/run_os_net_access_test.aln`.

### A.4 Address Classification Matrix (70 Normative Vectors)

All 70 normative IPv4/IPv6 zone-classification vectors (`NW11`) are kernel-verified in `bench/verify/os/OsNetAccessSafety.lean` and tested in `tests/run_os_net_access_test.aln`.

### A.4a Normative Zone Prefix Table (the source of `ZoneSpec`)

Independent hand-transcribed IPv4 (`0.0.0.0/8`, `10.0.0.0/8`, `100.64.0.0/10`, `127.0.0.0/8`, `169.254.0.0/16`, `172.16.0.0/12`, `192.168.0.0/16`, multicast/reserved) and IPv6 (`::/128`, `::1/128`, `::ffff:0:0/96`, `64:ff9b::/96`, `fc00::/7`, `fd00:ec2::254`, `fd20:ce::254`, `fe80::/10`, `ff00::/8`, `2000::/3` minus documentation/special prefixes) table verified in `OsNetAccessSafety.lean`.

### A.5 Redirect Truth Table (`os-net-redirect-step`)

Encodes exact RFC 9110 redirect status handling (`301`/`302`/`303`/`307`/`308`), `max_redirects <= 5`, HTTPS-only scheme preservation, and chain-sticky cross-origin safe-method/empty-body stripping (`N9`).

### A.6 `T1` Static Network Data Layout (Page-Mapped, Allocated at Init)

Fixed `<= 16,384 B` static layout for `T1` embedded IPv4/ARP/UDP pools, single interface record, `next_open_not_before` pacing word, and RX/TX frame buffers.

### A.7 Per-Root Input Domains (`N16`)

Complete scalar outer-bound domains checked by `N16_deny_by_default_bounds` in `bench/verify/os/OsNetAccessSafety.lean`.

### A.8 Witness Argument Tuples (`NW1..NW10`, `NW12..NW19`)

Executable `by decide` positive and negative witness tuples verified in `bench/verify/os/OsNetAccessSafety.lean` and `OsNetAccessObligations.lean`.
