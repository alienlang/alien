# OS, Bare-Metal Kernel, AlienFS, AlienNet & AlienBrowser Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants, then follow this playbook for AlienOS, freestanding bare-metal x86-64/AArch64 kernels, AlienFS, AlienNet, AlienVault, AlienBrowser, ACR networking, and OpenTelemetry.

## 1. Freestanding Bare-Metal Typed Alien-S First

- **Port C Kernel/HAL/VMM Leaves to Typed Alien-S:** Before retaining or adding any bare-metal C/H code across boot, HAL, VMM, TPM, Keystore, Display, or NetBroker, author it in freestanding zero-GC **Typed Alien-S** ([`docs/ALIEN-S.md`](../ALIEN-S.md), [`docs/ALIEN-S-FREESTANDING-LEAN-DESIGN.md`](../ALIEN-S-FREESTANDING-LEAN-DESIGN.md)) targeting `--target x86-64-none` and `--target aarch64-none`.
- **MIR Verification & Extraction Gates:** Validate unprivileged freestanding leaves under `build/alien-ir-verify --strict-unpriv` (privileged kernel leaves follow the privileged AIR/MIR verification policy in [`docs/ALIEN-OS-HW-HAL-DESIGN.md`](../ALIEN-OS-HW-HAL-DESIGN.md)), verify bit-for-bit x86-64 / AArch64 parity, and run `make verify-alien-s-extract`, `make verify-os-extract`, and `make verify-os-unified-extract` whenever modifying extracted kernel or HAL leaves.

## 2. AlienOS Tiers, Boot, HAL, Vault & Desktop Gates

- **Respect Per-Profile Tier Budgets ([`docs/ALIEN-OS-API.md`](../ALIEN-OS-API.md), [`docs/ALIEN-OS-BOOT.md`](../ALIEN-OS-BOOT.md), [`docs/ALIEN-OS-NETWORKING-V2-DESIGN.md`](../ALIEN-OS-NETWORKING-V2-DESIGN.md)):** Hold per-profile static budgets strictly (`T0` embedded-min `+0 B` regressions and `0 B` of `lib/crypto*` in `T0`/`T1` runtime images where excluded by spec, `T1-TLS` networking static budget `<= 128 KiB`, and lean `T3`-Wasm Desktop bundles).
- **Live KVM / QEMU & Proof Verification:** Run the relevant OS suites before pushing:
  - Boot, HAL & Unified Dual-Arch KVM/QEMU: `make test-os-hal`, `make test-os-unified`, `make test-os-unified-a64`, `make test-os-capstone`, `make test-os-capstone-dyn-pkg`, `make verify-alienboot`, `make verify-alienhal`, `make verify-os`, `make verify-os-capstone`.
  - AlienFS, AlienVault, Whole-Access & AlienNet: `make verify-alienfs`, `make test-os-vault`, `make verify-alienvault`, `make test-os-whole-access`, `make verify-os-whole-access`, `make verify-aliennet` (preserve CoW snapshot consistency, 64-cap bounds, and Lean 4.36.0 provenance bridges).
  - AlienOS Desktop & Wasm Demo: `make test-os-desktop`, `make test-os-desktop-browser`, `make test-os-wasm`, `make verify-os-ui`, plus `./examples/alien_os/desktop/render_showcase_gif.aln --check` when desktop visuals change ([`docs/ALIEN-OS-DESKTOP-GUIDE.md`](../ALIEN-OS-DESKTOP-GUIDE.md)).

## 3. AlienBrowser Safety, Wasm32 Budgets & Showcase Gates

- **Security & Standards Parity ([`docs/ALIEN-BROWSER-GUIDE.md`](../ALIEN-BROWSER-GUIDE.md)):** Keep HTML5 parsing strict `O(n)` (zero quadratic open-tag/stack walks on adversarial multi-MB inputs), preserve capability sandboxing (`--caps none` pure engines) and security assertions, and hold Wasm32 cold-bundle and image-decoder size budgets with zero budget raises.
- **Verification & Visual Gates:** Run `make test-browser`, `make verify-browser`, and `./examples/alien_browser/render_showcase_gif.aln --check` when UI changes; keep `bench/browser/results.json` and companion docs aligned (`[BROWSER-BENCH-SYNC]` in `sync-doc-links --check`).

## 4. ACR Networking, Wire Codecs & Zero-Cost OpenTelemetry

- **ACR Green Actors ([`docs/ACR.md`](../ACR.md), [`docs/concurrency-guide.md`](../concurrency-guide.md)):** Validate preemption safepoints, per-TC state, work-stealing, epoll/kqueue reactors, and authenticated TCP actor transport (`tests/node_auth_check.sh`) with `make test-acr` (x86-64), `make test-acr-a64` (AArch64), and `make verify-acr`.
- **Checked Wire, Web, Auth & PKI Codecs at Untrusted Boundaries:** Use Alien's 16 Lean-verified checked wire, web, auth & PKI codecs (`lib/{dns,ws,http2,quic,tls13,hpack,asn1,cbor,proto,wasm,msgpack,jwt,http1,uri,pem,x509}_checked.aln`, preferring allocation-free APIs such as `-into` where provided) and [`lib/codec_emit.aln`](../../lib/codec_emit.aln) for protocol parsing/encoding (see [`docs/agents/verification.md`](verification.md)).
- **Zero-Cost OpenTelemetry (`--otel` / `--no-otel`, [`docs/ALIEN-OTEL-GUIDE.md`](../ALIEN-OTEL-GUIDE.md)):** Preserve exact `0` instructions / `0 B` emitted delta when `--no-otel` is active, CFG LIFO scope verification, and `make test-otel` + `make verify-otel`.
