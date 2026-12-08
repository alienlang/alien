# AlienOS Hardware HAL & Universal Device Brokers: Proven Device Access, Embedded `T0`/`T1` HAL & Real-Metal Ring-3 IOMMU Drivers

- **Status**: v1.3 Normative Specification, proposed (Round-3 Cross-Model Design Review; Section 0 maps each Round-2 finding to its resolution). Nothing here is implemented yet.
- **Scope**: One capability-native hardware layer for AlienOS across all tiers (`T0`/`T1` embedded, `T2` server, `T3-Wasm` browser, `T3-HW` desktop, plus the pre-kernel `BOOT-STAGE1` profile): (1) **Universal Device Brokers** for trusted time, hardware entropy feeding the crypto-owned CSPRNG, watchdog/power, root-of-trust devices and sensors; (2) a bare-metal **embedded HAL** (UART, SPI, I2C, GPIO, DMA) whose raw SPI-NOR/SPI-NAND `FsBackend` upholds the AlienFS `AOSB`/`AOSK` erase-evidence and power-loss rules through a journaled crash-atomic erase and exact program-attempt tracking; (3) **real-metal Ring-3 drivers** confined by an IOMMU (NVMe, USB xHCI + HID boot protocol) over ACPI static tables, PCIe, Intel VT-d and Arm SMMUv3, plus the Arm64 platform core (DTB, GICv3, generic timer, PSCI); and (4) **Proven Device Access** (`lib/os_dev_access.aln`, normative source in Appendix D), 28 pure scalar `fx*` roots mechanically extracted by `build/alien-lean` into `OsDevAccessExtracted.lean`, with the theorems of Section 4.5 to be proved in `OsDevAccessSafety.lean` + `OsDevAccessObligations.lean` + `AlienOsDevCert.lean` (Section 1.3 states what is validated today).
- **Builds On**:
  - [`docs/ALIEN-FS-PROVEN-ACCESS-DESIGN.md`](ALIEN-FS-PROVEN-ACCESS-DESIGN.md) (v42.0): `FsBackend` (Section 6.1), the erase-evidence invariant (Section 1.2), `AOSB`/`AOSK` mount tables and rollover (Section 5.1), the NOR dirty-tail rule (Section 5.2), `DomainState` and the DMA rule (Section 3.1), quarantine (Section 3.2).
  - [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md) and [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md): Layer-0 frame/IOMMU/IPC primitives, the 15 syscalls, the error registry and `os-trap` in [`lib/os_sys.aln`](../lib/os_sys.aln), domain crash custody (Section 6.4).
  - [`docs/ALIEN-S.md`](ALIEN-S.md): checked MMIO accessors and fences; [`docs/ALIEN-OS-BOOT.md`](ALIEN-OS-BOOT.md) and [`docs/ALIEN-OS-SMP-NET.md`](ALIEN-OS-SMP-NET.md): the shipped KVM guests this layer generalizes.
  - Companion drafts in their own reviews (cited by name and section, linked once they land): AlienOS Networking v3.0 (`docs/ALIEN-OS-NETWORKING-DESIGN.md`: global lock order Section 4.1, TLS policy Sections 6.1/6.3, link rules Section 6.6, NIC data path and teardown Sections 7.1-7.2, power transitions Section 7.5), the desktop shell design (`docs/ALIEN-OS-DESKTOP-SHELL-DESIGN.md`: input router, consent, media broker, capture permits) and the boot/package/keystore design v1.1 (`docs/ALIEN-OS-BOOT-PKG-KEYSTORE-DESIGN.md`: keystore backend, OTP and TPM use, trial boots, domain ranges).
- **Hard Boundaries**:
  - **`CRYPTO_HITS = 0`**: zero edits to crypto-owned files (`lib/crypto*`, `lib/acr_tls*`, `lib/acr_quic_crypto.aln`, `lib/asn1.aln`, `lib/webauth.aln`, `tools/ir_verify/xa_irv_ct*`, `bench/verify/crypto/`). The DRBG, conditioning, AES-SIV-CMAC and TLS exporter are requested from the crypto owners (`D5`); Roughtime reuses `ed25519-verify` and `sha512` from [`lib/crypto.aln`](../lib/crypto.aln) read-only; fingerprints use the zero-import builtin `sha256`.
  - **No compiler or kernel-core edits**: every ISA intrinsic, freestanding target, PAL hook and kernel change is a named dependency (`D4`); HW-HAL tracks never edit `src/`.
  - **Wave R0 (0 waivers)**: `lib/**/*.aln <= 2,000` LOC, tools `<= 3,000` LOC, functions `<= 150` LOC with adjacent `;;` docblocks; no legacy experimental-tier paths or imports; 100% ASCII.

---

## 0. Round-2 Resolution Map

Round 2 confirmed most Round-1 resolutions. Reviewers are labeled `A`, `B` and `C` as in Round 1, with their Round-2 finding numbers.

| Round-2 finding (reviewer) | Resolution in v1.3 |
| :--- | :--- |
| A verified final record that later decays looks like a torn append; a newer snapshot lost during reclamation lets an older one win (A C1, B L13) | Every non-snapshot record is a verified pair and the HAL acts only after both copies verify; old segments lose their header before the first append to a new journal; the residual two-failure loss is stated (Sections 1.2, 6.2) |
| A torn attempt from an earlier boot resurfaces and ties (B M-1) | Every pool segment except the current journal is erased before any snapshot write (Section 6.2) |
| Reset acknowledgement is not a DMA reuse barrier; multi-group drivers (A C2, B L2) | Reuse needs a drain-qualified invalidation or a device barrier including a posted-write flush read with Relaxed Ordering off; `dev_dma_lend` refused otherwise; one group per driver (`V4c`); custody on every terminal path (Sections 7.3, 7.7) |
| Refinement claim too strong; CRC-only `AOSB` slots can tear-alias (A H1, B L4) | Conservative per-unit abstraction; `FAILED` records and `range-maybe-torn`; `D2` asks AlienFS for tear-safe classification (Sections 6.2, 6.5, 9.2) |
| Mount view validated too late (A H2) | Exclusive media token from `open-ro`; `promote-rw` re-checks AlienFS's evidence before any write (Section 6.5) |
| Snapshot lists, recovery and sequence bounds (A H3, B L3) | Bounded lists (worst case 50,076 B), one pending erase per device, sequence headroom check (Section 6.2) |
| Reprovisioning order, grown-bad reuse, NAND retirement (A H4, C M2, C L1, B L10) | `FORMAT` invalidates old headers first and carries the grown-bad list; spares replace grown-bad targets in recovery; qualified program-disturb behavior; retirement re-detection (Sections 6.2, 6.4) |
| Lent-buffer release owner (A H5, B L9) | Lender-owned release after `fenced`/`lost` hand-back (Sections 7.7, 7.8) |
| Install versus revoke race; lease boundary (A H6, B L14) | Publish then re-check epochs; revoke marks dead, drains installers, sweeps; lease timer at `lease_exp + 1` ms (Section 7.3) |
| Driver role and freeze composition (A H7, B L5) | Role bound at domain creation; `D4i` owns the remaining freeze gates (Sections 2, 12) |
| Inherited DMA protection, ATS/PRI/PASID, shared INTx, `PMEN` (A H8, B L14) | Verified inherited state only; features disabled; shared SPIs merge groups; `PMEN` disabled (Sections 7.1-7.2) |
| Lock and wait rules; power locking; watchdog quarantine scope (A H9, B M-3, B M-4, B L6) | Explicit per-lock wait list; `PowerResLock`; management paths release before waiting; device quarantine never stops pets (Sections 4.3, 5.4) |
| Floor ratchet across reboots; operators; quorum availability (A H10, B M-2, B L11, B L12) | Persisted floor anchor; operator IDs in `AOSH1`; `r >= f + 1`; holdover wording (Sections 1.2, 5.2, B.1) |
| Consent cancellation and capture-permit identity (A H11, B L7) | Root 28 binds the display epoch; Root 27 checks sensor and session; per-frame checks; `power_epoch` starts at 1 (Sections 5.1, 5.6) |
| Policy authenticity and validator gaps (A H12, B M-5, C M1) | Wire version `2`; digest bound in the boot design's signed `AOSU1.aosh1` and checked before any mint or DMA enable (`D7`); kind, dynamic-domain, interrupt-window and placement rules (Section 4.6) |
| Raw-flash trial boot (A H13) | Boot design writes boot control through a qualified pre-boot service, else restricted mode (`D7`) |
| `timed` lacks an `RngCap` (C M3) | Demo row added; digests recomputed (Appendix C.1) |
| Classification, proof boundary and range checks (A M2, A M4) | Sticky milestone in rule 8; Roots 22, 24, 25 tightened; projection inputs named (Sections 4.4-4.5, 6.5) |
| TimePage, NVMe, xHCI, firmware parsers, track edges, OTP/TPM, RNG resume (A M5-M7, A M9-M11, B L8, B L15) | Normative rules in Sections 5.2-5.5, 7.1-7.5; `os_hal_leaf`; `ahal-4` split (Section 13) |
| RSDP vector reported invalid (A M1) | Rechecked: valid; the byte sums are 1,024 and 1,536, both multiples of 256 (Appendix C.4) |
| Honesty and tense (A L1-L2, B L16) | Wear caveats, future tense for planned suites, SP 800-90B conformance note (Sections 1.1, 5.3, 6.2) |

---

## 1. Thesis, Trust Model, Proof Boundary & Non-Goals

### 1.1 Why a Capability-Native HAL

POSIX-era hardware access (`/dev` nodes, `ioctl`, `mmap` of device files, in-kernel drivers in one address space) creates five failures AlienOS removes by construction:

1. **Ambient device authority**: every MMIO window, interrupt vector, DMA window and device-class service is a kernel-held capability (`DevCap`) with lineage, epochs and attenuation (Section 4); a domain without one cannot name, probe or touch a device.
2. **Drivers inside the TCB**: every DMA-capable driver runs as a Ring-3 domain whose DMA is confined by an IOMMU domain, whose interrupts are remapped, and whose only outputs are IPC frames to one broker (Section 7). Section 1.2 states exactly what a compromised driver can and cannot do.
3. **Policy scattered across drivers**: time, randomness, watchdog, power and input policy each live in one **Universal Device Broker** whose decision core is a pure, Lean-extracted function shared by every tier (Section 5).
4. **Untested power-loss behavior**: the raw-flash backend journals every erase and the exact extent of every program attempt (Section 6.2), to be validated by power-cut injection inside every bus transaction of deterministic chip models (Section 11).
5. **Embedded bloat**: the import gates keep `T0` to console, GPIO, time, watchdog and reset with `0 B` of PCI, ACPI, IOMMU, USB, NVMe, crypto, UI, browser or DB (Section 3).

### 1.2 Trust Model, Adversaries & Guarantees

- **Trusted Computing Base**:
  - The Layer-0 kernel with the HAL platform core: frame allocator, MMU and IOMMU tables, interrupt routing, PCI configuration space, the flash journal on `T1`, and the `os_dev_access` roots with their wrappers.
  - The brokers for the property each owns: `timed` (time), `entropyd` (entropy accounting; the DRBG itself is crypto-owned), `powerd` (watchdog, power), `inputd` (input routing), plus the desktop input router and consent manager (`dom=14`, owned by the shell design).
  - `usb_drv` **for input integrity and confidentiality** on `T3-HW`: it runs in Ring 3 so its memory and DMA faults are contained, but it decides which keystrokes exist, so a compromised `usb_drv` can log or forge input, including the secure attention sequence and consent keystrokes.
  - `blk_drv` **for availability and integrity of its whole controller, and for the confidentiality of unencrypted data on it**: it controls every namespace, queue and admin command of the controller it drives and can read every transfer. `os_fs_crypto` AEAD protects encrypted Spaces; unkeyed CIDs detect accidental corruption but not a writer that replaces content and its hash tree together; AlienFS durability and readback claims assume an honest controller and an honest `blk_drv` (whole-image rollback stays an AlienFS non-goal).
  - `nic_drv` and its device **for the confidentiality and destination of `PLAIN` network bytes** (networking Section 7.1): DMA-only lending keeps buffers out of the driver's CPU mappings, but the device can still move them.
  - Lean 4.36.0, `build/alien-lean` and the `make verify-alienhal` gate; firmware tables and DTB as validated data.
- **Untrusted and fault-contained**: application domains and dynamic domains (`>= 2^20`); device DMA (confined to the IOMMU domain); individual network time servers (quorum, Section 5.2); USB and PCI devices and their firmware, except as stated above.
- **Guarantees** (with their basis per Section 1.3):
  1. **No ambient device authority**: device operations pass the Group A roots (`H1`..`H9`) on kernel-held capability state.
  2. **DMA confinement**: with an isolating IOMMU, a device reaches only frames mapped into its domain by Root 5 (`H5`, `H6`); no application frame is ever device-mapped in v1, so the AlienFS Section 3.1 DMA rule holds for every application domain.
  3. **Interrupt integrity**: untrusted MSI vectors exist only with remapping on and compatibility-format interrupts blocked (`H4`); MSI-X tables are never mapped to drivers (`H3`).
  4. **Flash power-loss safety**: after any sequence of power cuts, an interrupted erase is either never started or completed before AlienFS writes, no unit that may hold a program attempt since its last completed erase is certified blank, and every never-attempted unit at or above its block's `cert_from` stays certifiable (Section 6.2; `H21`..`H24` plus journal model checking in Section 11).
  5. **Time and entropy integrity**: authenticated time never yields to a lower-quality sample (only the explicit holdover rule downgrades it) and never moves below its floor (`H10`..`H13`); DRBG output is released only from a seed of at least 256 health-tested bits in the live boot and restore generation (`H14`..`H16`).
- **Residual risks (explicitly out of scope)**:
  - Platforms without an isolating IOMMU (most embedded SoCs): only the kernel programs DMA there (Section 6.1); an untrusted DMA-capable driver is refused (`H5`).
  - Microarchitectural and timing channels, Rowhammer, physical attacks; coarse time for untrusted domains is best effort (Section 5.2).
  - Firmware below the kernel (SMM, TrustZone, PSCI firmware, option ROMs, BMC), including DMA by bus masters that firmware left enabled before the kernel enables the IOMMU, unless firmware keeps DMA protection through the hand-off (Section 7.1).
  - VM snapshots and clones: without the `D4g` resume barrier, DRBG output is clone-safe only across reboots (Section 5.3).
  - A NAND program failure whose `BAD` record is cut off by a power loss leaves that block in service until it fails again (reliability only; `E1`..`E5` still hold, Section 6.4).
  - Loss of every copy of the final relied-upon journal record (two independent media failures), and erase-torn old journal records on NOR parts not qualified `erase_monotone`, which are rejected only probabilistically (Section 6.2).
  - Latent media failures beyond the ECC and CRC detection of Section 6 (they fail closed, never silently).

### 1.3 Proof Boundary

- **To be proved in Lean 4** (`make verify-alienhal`, delivered by track `ahal-1`, Section 4.5): every statement `H1`..`H27` over the extracted `_typed` functions of the 28 roots, under explicit `inFix61` hypotheses, plus the manifest properties of the pinned demo profiles (`AlienOsDevCert`).
- **Validated for this revision (evidence, not proof)**: Appendix D compiles under `--caps none --strict-types`; `build/alien-lean` extracts all 28 roots with `_typed` companions and Lean 4.36.0 typechecks the extraction (`0 sorry`); the 91 witnesses of Appendix C.7 hold; 112,000 mutation checks and 105,712 exhaustive small-domain checks of the `H` statements against the compiled roots found no counterexample.
- **Wrapper and protocol invariants (tested, not proved)**: that wrappers pass truthful inputs (for example `cert_from` from journal replay, frame ownership, IOMMU capability bits, quarantine state), lock discipline, the quarantine and teardown protocols, journal recovery, broker I/O and the transducer drivers. Section 11 tests them with deterministic models and exhaustive power-cut injection.
- **Physical and platform assumptions (stated, not tested)**: flash program/erase behavior as modeled in Section 6.2 and qualified per part, IOMMU invalidation semantics per the VT-d and SMMUv3 specifications, honest controllers for durability, vendor RNG quality, and RTC drift within the manifest bound.

### 1.4 Explicit Non-Goals (v1)

- POSIX `/dev`, `ioctl`, Linux driver ABI compatibility, binary blobs, and any ACPI AML interpretation.
- GPU, display and audio drivers (owned elsewhere); real camera and microphone drivers (v1 exposes the sensor interface on a synthetic source, Section 5.6); Wi-Fi/Bluetooth stacks; USB hubs, mass storage and non-boot HID; PCIe hotplug and Thunderbolt; AMD-Vi; interrupt-driven GICv2 (polled instead); GICv3 ITS/LPIs; SR-IOV; ATS/PRI/PASID (disabled for every device); S3/S4 suspend and DVFS; RPMB; NOR with on-die ECC; application-lent DMA (`frame_kind 1`).
- Cortex-M and other microcontrollers: Alien targets x86-64, AArch64 and Wasm32, so "embedded" means headless AArch64 (and x86-64) boards with a bounded static footprint. Execute-in-place from the AlienFS flash chip is unsupported.

---

## 2. Shared Spine Alignment & Domain Registry

- **Error registry**: all results use `os_sys` codes. HW-HAL adds `ERR_DEV_FAULT` (device-reported failure, bus or IOMMU fault, quarantine) and `ERR_DEV_TIMEOUT` (bounded device wait expired) and reuses `ERR_ARG`, `ERR_RIGHTS`, `ERR_REVOKED`, `ERR_STALE`, `ERR_PRINCIPAL`, `ERR_STATE`, `ERR_QUOTA`, `ERR_RO`, `ERR_ONESHOT`, `ERR_LIMIT`, `ERR_NOSYS`, `ERR_KIND`, and the AlienFS `ERR_CORRUPT` (checksum or structure failures in firmware tables, DTB, descriptors and the journal).
- **Exact 52-bit integers**: every ID, epoch, sequence number, LBA, IOVA, offset and length crossing a root is in `0 .. ACC_MAX_ID = 2^52 - 1` and checked inside the root. Raw 64-bit hardware values (TSC, `CNTVCT_EL0`, RNG words, BARs above `2^52`) stay inside Typed Alien-S leaves or byte strings and are converted or rejected there. JS bridges reject `!Number.isSafeInteger(x) || x < 0 || x > 4503599627370495` with `ERR_ARG`.
- **Domain registry** (one registry for all OS tracks):
  - `1..13`: the AlienFS persistent registry verbatim (`1` kernel, `2` init, `3` files, `4` terminal, `5` alien-browser, `6` alien-pic, `7` notes-db, `8` pulse-feed, `11` sec-inspector, the rest as AlienFS assigns).
  - `14..17`: desktop shell domains (`14` display: compositor, input router, window manager, launcher and consent manager; `15` retired, never reused; `16` media broker; `17` ui-decode, a zero-capability decoder sandbox). The boot/package design currently reserves `17..31`; its owners and the shell's reconcile `17` under `D1`.
  - `32..47`: HW-HAL device domains, requested from AlienFS (`D1`): `33` timed, `34` entropyd, `35` powerd, `36` inputd, `37` tpm_drv, `40` blk_drv, `41` usb_drv, `46` nic_drv (confirmed by networking v3.0); `32`, `38`, `39`, `42..45`, `47` reserved.
  - `48..63` reserved and `64..2^20 - 1` installed applications (boot/package design: allocated by `os_init`, never reused).
  - `>= 2^20`: dynamic untrusted domains (browser tabs, fetchers) spawned by `init`; they never appear in boot rows, and HW-HAL brokers give them only template caps (Section 5.1); other designs may grant them their own capabilities.
- **Trust binding**: a domain's `untrusted` bit is bound once from the AlienFS `AOSP1` `DomainState`; every `AOSH1` row for that domain must agree (validator `V2`, Section 4.6).
- **Driver-role exclusivity**: a domain holding any `MMIO`, `IRQ` or `DMA` device capability holds no AlienFS capability and no NetCap, and its only IPC endpoints are fixed-format channels to its broker and the kernel (validators `V4` and `V4b` across `AOSP1`/`AOSN1`/`AOSH1`; the kernel refuses any spawn, respawn or `cap_derive` that would combine the roles). Frames moved into a driver with `sys-ipc-send-move` are never device-mappable (`frame_kind 3`). A domain's role is bound when it is created: changing role needs a fresh generation with an empty capability inventory, and all of a driver's device grants lie in one isolation group (`V4c`). A driver's provenance state therefore stays `(0, 0, 63)`; the bytes its device moves are covered by the trust statements of Section 1.2, not by provenance.
- **Sink bitmask**: the AlienFS v42 names, adopted verbatim by networking v3.0 (`1 LOCAL`, `2 UI-RENDER`, `4 IPC-LOCAL`, `8 NET-LOOPBACK`, `16 NET-EXTERNAL`, `32 AI-AGENT`). HW-HAL defines no sink bit.
- **Capability discipline**: depth-8 chains use the `os-acc-chain-alive` hop encoding (Root 1); flag bits align with `os_access` (`1 ONESHOT`: on broker consent caps it is burned immediately before the side effect and never un-burned, and it is never set on device caps in v1; `4 UNTRUSTED`, sticky); derivation is capped at depth 8 and 128 slots per domain.
- **Locks**: HW-HAL device locks are rank 10, the innermost rank of the shared AlienFS/networking order; HAL code never acquires ranks 1 to 9 and never calls up (Section 4.3).
- **Quarantine and digests**: one single-owner `enter-dev-quarantine` per isolation group (Section 4.3); the device policy is pinned by `AOSH1` (Section 4.6) next to `AOSP1`/`AOSBS1` and `AOSN1`.

---

## 3. Profiles, Modules & Import Closures

### 3.1 Profile Closures

`tests/run_os_hal_modularity_test.aln` checks every closure recursively, runs negative forbidden-import probes, measures linked deltas (`.text`, `.rodata`, `.data`, `.bss` and worst-case stack) on native ELF and `wasm32-web`, and runs the zero-crypto-edit check; unavailable hardware legs print `[SKIP]`.

- **`T0` (`embedded-min`)**: `os_dev_access`, `os_hal_leaf`, `os_hal_core`, `os_hal_uart`, `os_hal_gpio`, `os_time` (monotonic clock, MMIO/CMOS RTC, floor), `os_power` (watchdog, reset; the PCI watchdog adapter lives in `os_hal_pci` and is not in `T0`), and `os_hal_psci` on AArch64. Excluded (`0 B`): flash, SPI, I2C, DMA, `os_rng`, `os_time_auth`, FDT/ACPI/PCI/IOMMU/GIC/NVMe/xHCI/HID/input/TPM/OTP/sensor modules, `os_hal_sim_*`, `crypto*`, `acr_tls*`, UI, browser, DB, touch.
- **`BOOT-STAGE1`** (freestanding pre-kernel image, no domains, no `os_sys` traps): `os_hal_leaf` (with the watchdog-arm leaves), `os_hal_otp` and the `os_hal_tpm` transport (Section 5.5), checked as source imports and as linked bytes. Everything else is excluded.
- **`T1` (`embedded-io`)**: `T0` plus `os_hal_spi`, `os_hal_i2c`, `os_hal_dma`, `os_hal_flash` and the board's `os_hal_spinor` or `os_hal_spinand`; `os_hal_fdt` when the board boots with a DTB; `os_hal_gic` on GICv3 boards. Excluded: `os_rng` (plain `T1` links no crypto, so it offers no CSPRNG), `os_time_auth`, PCI, ACPI, IOMMU, NVMe, xHCI, HID, `crypto*`, UI.
- **`T1-Enc` / `T1-TLS`**: `T1` plus `os_rng` and the crypto-owned DRBG; `T1-TLS` also links `os_time_auth`. Optional on either: `os_hal_tpm`, `os_hal_otp`.
- **`T2` (`server-hw`)**: `os_dev_access`, `os_hal_core`, `os_hal_uart`, `os_time`, `os_time_auth`, `os_rng` + DRBG, `os_power`, `os_hal_fdt`, `os_hal_acpi`, `os_hal_pci`, `os_hal_iommu`, `os_hal_gic`, `os_hal_psci`, `os_hal_nvme`, `os_hal_tpm`. Excluded: xHCI, HID, input, sensor, UI, browser.
- **`T3-Wasm` (`desktop-wasm`)**: `os_dev_access`, `os_hal_core`, `os_time` and `os_power` through host bridges, `os_rng` + DRBG over the host CSPRNG source, `examples/alien_os/web_hal_bridge.mjs`. Excluded (`0 B`): every bus, flash, platform and driver module.
- **`T3-HW` (`desktop-hw`)**: `T2` plus `os_hal_xhci`, `os_hal_hid`, `os_hal_inputd`, `os_hal_sensor`.

### 3.2 Module Inventory, Imports & Wave R0 Caps

| Module | Allowed Imports | Cap |
| :--- | :--- | :---: |
| `lib/os_dev_access.aln` (28 roots, Appendix D) | none | `1,300` |
| `lib/os_dev_profiles.aln`, `lib/os_dev_cert.aln` (policy rows, validator, `AOSH1`, Lean cert emitter) | `result`, `str`, `os_dev_access` (cert also `os_dev_profiles`) | `900` / `700` |
| `lib/os_dev.aln` (Tier-1 typed broker wrappers) | `result`, `os_sys` | `800` |
| `lib/os_hal_leaf.aln` (freestanding: `DevOutcome`, `BusOp` executor, MMIO/PIO and watchdog register leaves) | `result` | `700` |
| `lib/os_hal_core.aln` (registry, interface records, quarantine, installed-authority registry) | `result`, `os_sys`, `os_dev_access`, `os_hal_leaf` | `1,300` |
| `lib/os_hal_{uart,gpio}.aln` | `result`, `os_hal_core` | `600` each |
| `lib/os_hal_{spi,i2c,dma}.aln` | `result`, `os_hal_core` | `800` each |
| `lib/os_hal_flash.aln` (`AOSEJ2` journal, `FsBackend` adapter, bad-block map) | `result`, `os_sys`, `os_dev_access`, `os_hal_core` | `1,900` |
| `lib/os_hal_{spinor,spinand}.aln` (command sets, SFDP, supported-part tables) | `result`, `os_hal_core`, `os_hal_spi` | `1,000` each |
| `lib/os_time.aln`, `lib/os_time_auth.aln` | `result`, `os_dev_access`, `os_hal_core`; auth also `os_time`, `crypto` (read-only) and the networking broker API | `1,100` / `1,000` |
| `lib/os_rng.aln`, `lib/os_power.aln` | `result`, `os_dev_access`, `os_hal_core`; rng also the crypto DRBG (read-only) | `1,000` each |
| `lib/os_hal_{fdt,acpi,pci,iommu,gic,psci}.aln` | `result`, `os_hal_core` (pci and iommu also `os_dev_access`) | `1,000` / `1,300` / `1,400` / `1,900` / `900` / `500` |
| `lib/os_hal_{nvme,xhci,hid,sensor,inputd}.aln` | `result`, `os_dev_access`, `os_hal_core` | `1,700` / `1,900` / `700` / `500` / `800` |
| `lib/os_hal_{tpm,otp}.aln` (transport and fuse leaves freestanding) | `result`, `os_hal_leaf` (runtime adapters also `os_dev_access`, `os_hal_core`) | `900` / `600` |
| `lib/os_hal_sim_{flash,bus,plat,dev}.aln` (test-only models) | `result`, `os_hal_core` | `1,600` / `1,400` / `1,800` / `1,900` |

Driver families never import each other: they compose through interface records in `os_hal_core` (`FlashChip`, `ClockSource`, `WatchdogOps`, `PlatformOps`, `LinkBackend`, `SensorOps`) wired by the boot image. The `os_hal_sim_*` models are excluded from every deployable profile.

### 3.3 Three-Layer Driver Architecture

1. **Data plane (Typed Alien-S leaves)**: register access with the checked MMIO accessors and fences, ring updates and doorbells; `noguard` and allocation-free; unprivileged leaves are gated by `alien-ir-verify --strict-unpriv` on x86-64 and AArch64, kernel leaves by the privileged AIR verifier (`xa-air-verify-mod-opts`); emitted per track by `examples/alien_os/hal/hal_emit_{bus,plat,drv}.aln`.
2. **Control plane (pure `--caps none` transducers)**: each driver is a total function `(DrvState, DevEvent) -> (DrvState', (list BusOp))` with `BusOp` one of `MmioRd`, `MmioWr`, `Fence`, `WaitEvent(kind, deadline_us)`, `DelayUs`, `DmaSync(iova, len, dir)`; read results arrive as events. The identical code runs against the deterministic models of Section 11 and against hardware.
3. **Effect adapter (thin)**: executes `BusOp` lists through layer-1 leaves in a domain holding the matching `DevCap`s, using the PAL mapping handles of `D4e` on `T2`/`T3-HW`.

Hot paths (NVMe submission/completion, xHCI transfer events) run entirely in layer 1 over pre-validated ring memory; layer 2 handles setup and exceptions.

---

## 4. Proven Device Access (`lib/os_dev_access.aln`)

### 4.1 Encodings

- **Capability kinds**: `0 MMIO`, `1 PIO` (kernel-only in v1, never granted), `2 IRQ`, `3 DMA`, `4 CLASS` (broker endpoint), `5 ADMIN` (kernel-only, never delegable or granted to an untrusted domain).
- **Device classes (`u16`)**: `1 BLOCK`, `2 FLASH`, `3 USB-HOST`, `4 INPUT`, `5 CLOCK`, `6 RNG`, `7 WATCHDOG`, `8 POWER`, `9 UART`, `10 SPI`, `11 I2C`, `12 GPIO`, `13 DMA-ENGINE`, `14 NIC`, `15 PCI-HOST`, `16 IOMMU`, `17 IRQCHIP`, `18 TPM`, `19 OTP`, `20 SENSOR`.
- **Operations (6-bit)**: `1 READ` (register read; DMA: the device reads memory), `2 WRITE` (register write; DMA: the device writes memory), `4 MAP`, `8 IRQ`, `16 RESET`, `32 ADMIN`.
- **Device flags (5-bit)**: `1 ONESHOT` (reserved: never set on a device capability in v1, enforced by Root 6 and `V10`), `2 SCOPED-DEV` (bound to one discovered instance), `4 UNTRUSTED` (sticky), `8 NO-ATS` (sticky), `16 REQUIRE-IR` (sticky).
- **DMA frame kinds**: `0` driver-private frame that `dma_alloc_pinned` allocated to the caller and that never left it, `1` application-lent frame (reserved: always denied in v1), `2` kernel I/O buffer lent DMA-only by the in-kernel AlienFS store or network broker, `3` anything else, including every frame received through `sys-ipc-send-move` (never mappable).

### 4.2 `DevOutcome`, Classification & Trap ABI

Every state-changing device or broker operation returns `(DevOutcome hst' res)`, aligned with `FsOutcome` and `NetOutcome`:

- **`DevOk`**: completed and verified.
- **`DevErrClean`**: rejected before any side effect; a `ONESHOT` cap is not burned.
- **`DevErrReset`**: the burn point was crossed, but Root 23 classifies the operation `NOT-ISSUED` (no command frame reached the device, for example because its deadline expired or a reset or quarantine came first); `ONESHOT` stays burned.
- **`DevErrIndeterminate`**: the operation may have taken effect; `ONESHOT` stays burned and the caller reconciles after recovery.

**Whole-operation classification (Root 23, `H22`)**: an operation is `NOT-ISSUED` only if (a) no command frame of any of its sub-commands may have reached the device (SPI: no byte clocked onto the bus; NVMe and xHCI: no doorbell written), (b) no journal record of the operation may be durable (an `INTENT` or `PROG` whose append was attempted counts, even if its readback failed), and (c) it was never delivered to an untrusted driver domain, whose own report of progress is not trusted. Once any of these holds, the operation stays issued for its whole remaining lifetime: the milestone is sticky, so a later veto (power-fail warning, quarantine, deadline) can end it only as issued. For the AlienFS `FsBackend`, `NOT-ISSUED` is the AlienFS `"not-issued"` class (definitive zero FS-visible mutation), every other failure is an issued failure (AlienFS Stage 3/Stage 4), and an uncorrectable read is `ErrEccFault`. The token spelling is frozen with `D2`.

**Trap ABI**: `os-trap` restores the input kernel state whenever a driver reports `ok = nil`. Device service calls and broker requests therefore report only pure, state-free pre-validation failures as failed traps; every outcome that burns a cap, latches quarantine or touches a device is a **successful** trap, `(os-ok kst' (DevOutcome tag detail))`, whose returned kernel state `kst'` is authoritative for burns, quarantine latches and journal state, so the change survives `os-trap`. The payload schema is `tag` (`0 DevOk`, `1 DevErrClean`, `2 DevErrReset`, `3 DevErrIndeterminate`) and `detail` (an `os_sys` error-code index, or `0`). The five `dev_*` services accept only callers holding a device capability; broker requests arrive only over their broker channels. A regression through `OsDriver` asserts that a burned slot and a quarantine latch persist after a `DevErrIndeterminate`.

### 4.3 Lock Order, Reservations & Single-Owner Quarantine

- **Shared order**: HW-HAL device locks are rank 10 of the single AlienFS/networking order (networking Section 4.1). Inside rank 10: **`PowerResLock -> DevCoordinator -> DevDeliveryGate -> DevQueueBarrier[group, q] -> DmaMapLock -> IommuLock[unit] -> IrqChipLock -> HwRegLock[dev]`** (any path may skip; never invert).
- **Composition**: storage and network I/O enter HW-HAL holding their own locks (AlienFS `Log/AOSB`; networking `IfcQueueLock[ifc, q]`) and take only shared `DevDeliveryGate` and the locks below it. HW-HAL never acquires a rank 1 to 9 lock, never calls up while holding a HW-HAL lock, and posts completions to driver event queues delivered by IPC. Management paths (attach, reset, quarantine, teardown, power transitions) hold no rank 1 to 9 lock.
- **Wait rules**:
  - Under ranks 4 to 8 no HW-HAL call waits on a device; the only call made there is `dev-dma-freeze(dom, gen)` under `DomainProvLock` (rank 8), which in v1 only sets `dma_frozen[dom, gen]` in `O(1)`. It needs no unmapping because no application frame is device-mapped and driver-role domains never receive AlienFS or network data (Section 2).
  - Under networking's rank-9 `IfcQueueLock`, HW-HAL calls are non-blocking ring and doorbell operations only.
  - The AlienFS storage path is the one path that waits on a device while holding a rank-9 lock (`Log/AOSB`, as AlienFS v42 specifies media I/O under it). Each such wait is bounded by a deadline (supported-part table or device registers) and polls the group's quarantine latch. Networking `K5` is asked to carve out this path (`D3`).
  - Locks held across a bounded wait are limited:
    - An I/O device wait holds at most shared `DevDeliveryGate` and `DevQueueBarrier[group, q]`.
    - The IOMMU invalidation-completion poll holds `IommuLock[unit]` and nothing below it.
    - No other rank-10 lock (`PowerResLock`, `DevCoordinator`, exclusive `DevDeliveryGate`, `DmaMapLock`, `IrqChipLock`, `HwRegLock`) is held across any wait.
  - Management paths (power, teardown, reset) latch state under their lock, release it, wait, and revalidate after waking. Quarantine latches first and only then drains, so waiters observe the latch, end with the Root 23 classification and release.
- **Reservations**: an I/O submission is reserved while it holds shared `DevDeliveryGate`, observes its isolation group in state `RUNNING`, and holds `DevQueueBarrier[group, q]`; exclusive `DevDeliveryGate` drains earlier reservations.
- **`enter-dev-quarantine(group)`**: the first detector (IOMMU fault interrupt, device fatal status, watchdog miss, interrupt storm, ring invariant violation) wins one atomic `RUNNING -> QUARANTINING` transition of the group's state and becomes the single owner; later detectors observe a non-`RUNNING` state and return. Interrupt and fault context does only lock-free work: it latches the transition, masks the group's vectors at lock-free mask points (MSI-X vector-control writes in the kernel-owned table, GIC `ICENABLER` bits) and queues the teardown worker. The worker runs the staged teardown of Section 7.7 holding no rank 1 to 9 lock, including every remapping-entry change, invalidation and wait for in-flight handlers. Only the respawn protocol returns the group to `RUNNING`.

### 4.4 The 28 Extracted Roots

The roots are pure scalar `fx*` functions with zero imports (`--caps none --strict-types`), at most 32 arguments, and every argument a root uses is range-checked inside it. Some facts are wrapper inputs (projections) the roots take on trust: focus, leases and physical origin (Root 8), vector identity (Root 6 narrows only counts), frame ownership, and journal-derived `cert_from` and DONE physical blocks. Appendix D is their normative source: it compiles under `--caps none --strict-types`, `build/alien-lean --roots` extracts all 28 with `_typed` companions (45 extracted definitions including helpers), and Lean 4.36.0 typechecks the extraction (`0 sorry`).

| Root | Decides |
| :--- | :--- |
| 1 `os-dev-chain-alive` | depth-8 ancestor chain, identical to `os-acc-chain-alive` |
| 2 `os-dev-lifecycle-ok` | live cap: active, ancestors, boot, owner, generation, device and slot epochs, lease, not quarantined |
| 3 `os-dev-mmio-map-ok` | page-granular BAR mapping inside the window, permission subset, disjoint from the MSI-X table/PBA pages |
| 4 `os-dev-irq-allowed-core` | vector bind/mask/ack; an untrusted or `REQUIRE-IR` MSI needs remapping and blocked compatibility format |
| 5 `os-dev-dma-map-allowed-core` | IOMMU mapping: page-granular IOVA containment, permission, frame kind `0`/`2`, caller provenance, isolating IOMMU |
| 6 `os-dev-derive-allowed-core` | monotonic derivation of MMIO, IRQ or DMA caps only; no `ONESHOT` parent or child; no `RESET`/`ADMIN` ops to untrusted targets |
| 7 `os-dev-blk-range-ok` | one NVMe command of `count = NLB + 1` LBAs inside the store range |
| 8 `os-dev-input-route-ok` | events only from authorized devices; desktop: every event to the input router; otherwise SAK to the shell, other events to focus |
| 9 `os-time-sample-ok` | sample acceptance: valid current interval at every quality, no downgrade, quorum for `AUTH`, non-empty merged interval |
| 10-11 `os-time-merge-lo`, `os-time-merge-hi` | merged interval bounds |
| 12-13 `os-time-lo-at`, `os-time-hi-at` | drift-widened interval at an elapsed time |
| 14 `os-time-cert-ok` | certificate valid across the whole interval |
| 15-16 `os-rng-rct-next`, `os-rng-apt-next` | SP 800-90B repetition count and adaptive proportion steps |
| 17 `os-rng-release-ok` | DRBG release gate |
| 18-19 `os-wdt-client-alive`, `os-wdt-pet-ok` | client liveness; no-zombie pet with trial-boot progress |
| 20-21 `os-power-admit-ok`, `os-power-commit-ok` | power request admission (before the burn) and commit (quiesced, or the kernel deadline path) |
| 22 `os-flash-op-ok` | legality of one flash command (program commands stay inside one program page) |
| 23 `os-flash-outcome` | whole-operation outcome: OK, NOT-ISSUED, INDETERMINATE, ECC-FAULT |
| 24 `os-ej-blank-cert` | blank certification of one program unit |
| 25 `os-ej-cert-next` | one journal replay step: `INTENT`, `DONE`, `PROG(start, end)`, `BAD` |
| 26 `os-otp-advance-ok` | monotone OTP counter advance within capacity |
| 27 `os-sensor-on-ok` | sensor power and capture only with a live controlling channel, a guaranteed privacy indicator and a current `AOSCP1` permit for this sensor and session |
| 28 `os-consent-ok` | consent-bound broker request: live caller-held `ONESHOT` cap, argument binding, live minter instance and display epoch, unexpired |

### 4.5 Lean 4 Theorems & Witnesses

Every theorem carries `inFix61` hypotheses on every `Int` parameter and is stated over the extracted `_typed` functions; `OsDevAccessObligations.lean` checks statement types; `0 sorry`, `-DwarningAsError=true`, name-matched `#print axioms`.

| Theorem | Statement |
| :--- | :--- |
| **`H1_dev_lifecycle_deny`** | If any Root 2 condition fails, Roots 2-6 return `false`. |
| **`H2_chain_alive_exact`** | Root 1 is `true` iff `0 <= depth <= 8`, hops below `depth` are `31` and hops at or past it are `0`. |
| **`H3_mmio_map_confinement`** | Root 3 `true` implies `cap_kind = 0`, `req_perm in {1, 3}` within `cap_ops`, page alignment, `win_off <= map_off`, `map_off + map_len <= win_off + win_len`, and disjointness from `[msix_lo, msix_hi)`. |
| **`H4_irq_remap_required`** | Root 4 `true` implies `0 <= vec_idx < irq_count` and (`is_msi = 1` and `cap_flags &&& 20 != 0`) `=> ir_enabled = 1 && cfi_blocked = 1`. |
| **`H5_dma_frame_confinement`** | Root 5 `true` implies `frame_holder = caller_dom`, `frame_kind in {0, 2}`, `len >= 4096`, page alignment, `iova_lo <= iova`, `iova + len <= iova_hi`, `perm` within `cap_ops`, and `cap_flags &&& 4 = 4 => iommu_ok = 1`. |
| **`H6_dma_provenance`** | Root 5 `true` implies `frame_kind != 1`, (`frame_kind = 0 => frame_owner = caller_dom && owner_hwm <= 1 && owner_sinks = 63 && owner_frozen = 0`) and (`frame_kind = 2 => frame_owner = 1`). |
| **`H7_dev_derive_monotonic`** | Root 6 `true` implies `p_flags &&& 1 = 0`, `c_flags &&& 1 = 0`, `p_kind in {0, 2, 3}`, `c_kind = p_kind`, op, window, vector and lease narrowing, sticky flags, untrusted target `=> c_flags &&& 12 = 12 && c_ops &&& 48 = 0 && (c_kind = 2 => c_flags &&& 16 = 16)`, `c_depth = p_depth + 1 <= 8`, `dom_slots < 128`. |
| **`H8_blk_range_confinement`** | Root 7 `true` implies `cap_lo <= lba`, `lba + count <= cap_hi <= ns_lbas` and `1 <= count <= 65536`. |
| **`H9_input_trusted_path`** | Root 8 `true` implies a live cap held by `target_dom`, `dev_quarantined = 0`, `dev_epoch_ok = 1`, `dev_authorized = 1`, (`desktop = 1 => target_dom = router_dom`) and (`desktop = 0 => (event_sak = 1 => target_dom = shell_dom) && (event_sak = 0 => target_dom = focus_dom)`). |
| **`H10_time_no_downgrade`** | Root 9 `true` implies `src_q >= cur_q`, `src_q = 3 => quorum_ok = 1`, `s_hi >= floor`, and for `src_q = cur_q` a non-empty `[max(cur_lo, s_lo, floor), min(cur_hi, s_hi)]`. |
| **`H11_time_merge_sound`** | Root 9 `true` implies `0 <= Root 10`, `Root 10 <= Root 11`, `Root 10 >= floor`, and for `src_q = cur_q` also `Root 10 >= cur_lo` and `Root 11 <= cur_hi`. |
| **`H12_time_widen_sound`** | Every non-negative Root 12 result is `>= floor` and non-decreasing in `elapsed_ms`; when Roots 12 and 13 are both non-negative, `lo <= hi` and `floor <= hi`, then Root 12 `<=` Root 13. |
| **`H13_cert_conservative`** | Root 14 `true` implies `q >= min_q >= 2`, `not_before <= now_lo` and `now_hi <= not_after`. |
| **`H14_rct_exact`** | Root 15 equals its specification: `-1` on invalid input or when `same = 1 && count + 1 >= cutoff`, `1` when `same = 0`, else `count + 1`. |
| **`H15_apt_exact`** | Root 16 equals its specification, with failure (`count + match >= cutoff`) checked before the window reset (`pos + 1 = window`). |
| **`H16_rng_release_gate`** | Root 17 `true` implies `seed_bits >= 256`, `credited_healthy = 1`, `0 <= reseed_ctr < reseed_max`, `drbg_boot = live_boot`, `gen_match = 1`, `quarantined = 0`. |
| **`H17_wdt_alive_exact`** | Root 18 is `true` iff its inputs are valid and `now_ms - last_hb_ms <= period_ms + grace_ms`. |
| **`H18_wdt_no_zombie_pet`** | Root 19 `true` implies `crit_alive = crit_total`, `tick_advanced = 1`, `transition_pending = 0`, `quarantined = 0`, and (`trial_pending = 1 => trial_progress = 1`), (`trial_pending = 0 => powerd_alive = 1`). |
| **`H19_power_admit`** | Root 20 `true` implies a live cap held by the caller, `kind in {1, 2}` within `kind_mask`, `transition_pending = 0`, and `oneshot_required = 1 => cap_oneshot = 1 && binding_ok = 1`. |
| **`H20_power_commit`** | Root 21 `true` implies all three quiesce flags, or `force = 1 && caller_dom = 1 && deadline_passed = 1`. |
| **`H21_flash_discipline`** | Root 22 `true` implies `prog_unit <= ppage <= erase_blk`, the range lies in the partition and outside `[wp_lo, wp_hi)`; `PROGRAM` and `INVALIDATE-PROGRAM` stay inside one program page (`off mod ppage + len <= ppage`); `PROGRAM => blank_cert = 1 && in_erase = 0`; `INVALIDATE-PROGRAM => in_erase = 1 && reprog_ok = 1 && erase_no_rev = 1`; every mutating op `=> power_fail = 0 && quarantined = 0 && read_only = 0`. |
| **`H22_outcome_classification`** | For valid inputs Root 23 is `1` iff `any_started = 0 && jrec_maybe_durable = 0 && delivered_untrusted = 0 && all_ok = 0`; `0` implies `any_started = 1 && all_ok = 1`; `3` implies `op = 1 && ecc_uncorr = 1`. |
| **`H23_blank_cert_conservative`** | Root 24 `true` implies `reads_erased = 1`, `ecc_clean = 1`, `blk_state in {0, 1}`, (`blk_state = 0 => cert_from = 0`), (`blk_state = 1 => cert_from >= 1`) and `cert_from <= unit_idx < units_per_blk`. |
| **`H24_journal_step`** | Root 25: every non-negative result has `1 <= units <= 32768`; a non-negative `PROG(a, b)` result is `OPEN` with `cert_from = b` and requires `blk_state <= 1` and `old cert_from <= a < b <= units`; `DONE` succeeds only from `PENDING` and yields `FRESH` with `0`; `INTENT` (with `a = b = 0`) yields `PENDING` with `cert_from = units` from every valid state; `BAD` (with `a = b = 0`) yields `BAD` with `cert_from = units` except that `PENDING` stays `PENDING`; a non-negative result requires `blk_state = 1 => cert_from >= 1`; any other kind, and any `PROG` with `a < cert_from`, yields `-1`. |
| **`H25_otp_monotone`** | Root 26 is `true` iff `1 <= capacity <= 65535` and `0 <= cur <= value <= capacity`. |
| **`H26_sensor_indicator`** | Root 27 `true` implies `channel_alive = 1`, `permit_boot = live_boot`, `permit_sensor = sensor`, `permit_sess = sess`, `permit_power_epoch = live_power_epoch`, `now_ms < permit_expires_ms`, (`led_class = 1 => led_readback = 1`) and (`led_class = 0 => ui_indicator = 1`). |
| **`H27_consent_bound`** | Root 28 `true` implies `cap_active = 1`, `cap_holder = caller_dom`, `cap_gen = caller_gen`, `cap_boot = live_boot`, `cap_oneshot = 1`, `binding_ok = 1`, `minter_gen = live_minter_gen`, `consent_epoch = live_consent_epoch` and `now_ms < expires_ms`. |

**Witnesses**: Appendix C.7 lists 91 tuples covering all 28 roots, each checked against the reference source: every boolean root has an accepting tuple and a rejecting tuple differing in one or two fields, every integer root has tuples for its valid and `-1` branches, and the Round-1 counterexamples to `H11` and `H25` are included as rejecting tuples. `OsDevAccessObligations.lean` evaluates them `by decide` on the `_typed` functions, so no theorem holds vacuously.

### 4.6 `AOSH1` Policy Fingerprint, Validator & Demo Profiles

- **Contents**: device grants, broker grants (including dynamic-domain template rows with `dom_id = 0`), time sources, entropy sources, watchdog clients, storage partitions and platform constants (Appendix B.1). `aosh1 = sha256(AOSH1_wire)` with the builtin `sha256`.
- **Validator (boot minter and `os_dev_cert`, every rule fail-closed with `ERR_ARG`)**:
  - `V1` structure: wire version `2`, rows sorted by their keys with no duplicates, string and count bounds of Appendix A.
  - `V2` trust: one `untrusted` value per `dom_id`, equal to the `AOSP1` `DomainState` value; minting fails closed when any row names a domain other than `1` and the `AOSP1` table is absent; `dom_id = 0` only in broker template rows; every other `dom_id` in `2..DYN_DOM_BASE - 1`, so no static row names a dynamic domain (kernel-resident devices appear only as `dom_id = 1` partitions).
  - `V3` device grants: `cap_kind in {0, 2, 3, 4}` for every domain other than the kernel (no PIO or ADMIN rows); untrusted grants carry `flags &&& 12 = 12` and never `op_mask &&& 48`; IRQ grants to untrusted domains carry `REQUIRE-IR`; DMA windows are non-empty, page-aligned and disjoint from the x86 interrupt window `0xFEE00000..0xFEEFFFFF`; MMIO windows are page-aligned.
  - `V4` driver-role exclusivity: a `dom_id` with any MMIO, IRQ or DMA grant has no `AOSP1` `AppGrantSpec` and no `AOSN1` `NetGrantSpec` rows, and no broker grant other than `TIME` `READ-MONO`.
  - `V4b` driver channels: such a domain's IPC endpoints are exactly its broker channel and the kernel; boot images create no other channel to it, and the kernel refuses later ones.
  - `V4c` one group per driver: all MMIO, IRQ and DMA grants of one domain resolve to functions of one isolation group.
  - `V5` broker grants: `POWER` and `TIME` `SET` only to the input router (`dom=14`, desktop profiles) or `init` (`dom=2`, other profiles), always `ONESHOT-REQUIRED`; `INPUT` only to the input router (desktop) or the shell (other profiles), `ONESHOT-REQUIRED` whenever `AUTHORIZE` is granted; template rows only for `TIME` (`ops <= 3`, flags `UNTRUSTED|COARSE`) and `RNG` (flag `UNTRUSTED`, quota `<= 1,048,576` B/s).
  - `V6` sources: `AUTH` time sources carry a non-zero 32-byte key; raw noise sources (`MMIO-TRNG`, `JITTER`) carry the Section 5.3 RCT and APT cutoffs recomputed from their credited min-entropy; every other source carries the stuck-output RCT cutoff `2` and no APT, except `BOOT-SEED`, which carries no cutoffs and no credit.
  - `V7` partitions: page- and erase-block-aligned, outside every write-protected range, with an evidence class allowed for the media type; `grant_id = 0` iff `dom_id = 1`. Overlap, write protection and one store per controller are checked on the resolved physical identity (PCI function and `nsid`, or flash chip and offset), never on grant IDs. Writable store partitions pin a non-zero `media_id` (NVMe NGUID, or EUI-64 zero-extended; SPI flash factory unique ID zero-extended), so a replaced medium needs explicit re-provisioning. Each raw-flash store has exactly one `HAL-RESERVED` partition on the same chip that holds its journal pool, and spare blocks come from the store partition's own good blocks beyond its logical count; all extents are disjoint and resolved against the discovered topology.
  - `V8` constants: only known keys, each within its range (Appendix A).
  - `V9` binding: PCI grants pin a BDF selector with a present bit (`match_b = 2^32 | segment << 16 | bus << 8 | device << 3 | function`, so `00:00.0` is expressible); every grant of one `dom_id` and BDF binds the same discovered instance; the boot-resolved topology and the IOMMU mode go into a boot audit record.
  - `V10` the device flag `ONESHOT` is never set on a boot grant (and Root 6 never adds it).
  - Authenticity: the boot minter accepts an `AOSH1` table only when its digest equals the boot design's signed `AOSU1.aosh1` (`D7`); a mismatch fails before any device capability is minted or device DMA is enabled.
- **Certified properties (`AlienOsDevCert.lean`)**: `manifest_untrusted_drivers_flagged`, `manifest_no_admin_to_untrusted`, `manifest_driver_role_exclusive`, `manifest_files_zero_device_grants` (`dom=3`), `manifest_alienpic_zero_device_grants` (`dom=6`), `manifest_browser_zero_device_grants` (`dom=5`), `manifest_dynamic_template_untrusted_coarse`, `manifest_power_router_oneshot`, `manifest_writable_store_media_pinned`, and both demo digests as named constants. They certify the pinned rows; IOMMU presence is checked at boot (Root 5 `iommu_ok`).
- **Demo profiles** (Appendix C.1):
  - **`T3-HW` x86-64** (`aosh1_demo_t3hw`, 1,184 B): `blk_drv` (`dom=40`) holds NVMe BAR0 `[0, 0x2000)` at BDF `00:04.0`, two remapped vectors and a 64 MiB DMA window; `usb_drv` (`dom=41`) holds xHCI BAR0 `[0, 0x3000)` at BDF `00:05.0`, one vector and a 16 MiB DMA window (both windows assume the MSI-X table and PBA sit above them; binding fails closed otherwise); `files`, `alien-browser` and `alien-pic` hold time and RNG; the input router `dom=14` alone holds input, time `SET` and power, each `ONESHOT-REQUIRED`; `timed` holds the `RngCap` for its Roughtime nonces; drivers heartbeat every 500 ms with 500 ms grace; dynamic untrusted domains receive coarse untrusted time and a 64 KiB/s RNG quota from the template rows; the AlienFS store is 256 MiB of NVMe namespace 1 (pinned `media_id`) with `512 B` program units and `TWO-PHASE` erase; the Roughtime source pins its dialect.
  - **`T1-Enc` AArch64 SPI-NOR board** (`aosh1_demo_t1enc`, 450 B): all drivers kernel-resident; a 6 MiB AlienFS partition on an 8 MiB non-ECC NOR (pinned `media_id`) with `JOURNALED-ATOMIC` evidence (read-only until `D2` ratifies the class, Section 6.2), a 1 MiB HAL-reserved journal and spare region, bootloader range `[0, 0x100000)` write-protected; a raw-byte TRNG credited at 2 bits per byte with RCT cutoff `11` and APT cutoff `178`; no `AUTH` time source.

---

## 5. Universal Device Brokers

### 5.1 Broker Model, Capabilities & Consent

- A broker is a trusted service with one pure decision core and tier adapters: kernel-resident on `T0`/`T1`, Ring-3 domains `33..36` on `T2`/`T3-HW`, the kernel worker on `T3-Wasm`. The decision code is byte-identical across tiers.
- **Broker capabilities** (`TimeCap`, `RngCap`, `InputCap`, `PowerCap`) are minted at boot from `BrokerGrantSpec` rows and exchanged over Layer-0 IPC channels; no Layer-0 syscall is added and `lib/os.aln` is untouched (typed wrappers live in `lib/os_dev.aln`). They are non-delegable in v1. When `init` spawns a dynamic untrusted domain, each broker mints that domain's template caps (rows with `dom_id = 0`) bound to its `(dom_id, gen, boot_id)`.
- **Encodings**: `broker` `1 TIME` (ops `1 READ-MONO`, `2 READ-WALL`, `4 SET`), `2 RNG` (op `1 READ`; `quota` in bytes per second), `3 INPUT` (ops `1 RECEIVE`, `2 AUTHORIZE`), `4 POWER` (ops `1 REBOOT`, `2 POWEROFF`); `flags` `1 ONESHOT-REQUIRED` (applies to `SET`, `AUTHORIZE`, `REBOOT`, `POWEROFF`), `4 UNTRUSTED`, `32 COARSE` (time only).
- **Consent binding (Root 28, `H27`)**: a request needing `ONESHOT-REQUIRED` presents a `ONESHOT` cap minted for that single request by the input router `dom=14` after its secure-overlay confirmation (desktop profiles), or by the kernel for `init` (other profiles). The cap binds `(boot_id, action, consent_id, sha256(canonical args), minter_gen, consent_epoch, expires_ms)`: the minting instance's generation, the display epoch in which the decision was confirmed, and an expiry (the desktop uses `decided_ms + 5,000 ms`). In one critical section of its broker, the broker:
  1. recomputes the digest (`binding_ok`);
  2. evaluates Root 28 against the live minter generation, display epoch and `now_ms`;
  3. for power requests, feeds the result to Root 20 as `binding_ok`;
  4. burns the cap immediately before the side effect.

  A consent minted by a crashed or restarted router instance, confirmed in a display epoch that has since ended, or stale is therefore void, and every cap is single-use. The desktop's own trusted-confirmation path accepts only authorized live input (Section 7.5, `D6`).
- Every broker request returns a `DevOutcome` through the trap ABI of Section 4.2.

### 5.2 Trusted Time (`os_time`, `os_time_auth`)

- **Monotonic clock**: one boot-local `mono_us` (52-bit, about 142 years) from the invariant TSC (`CPUID.80000007H:EDX[8]`; frequency from `CPUID` leaf `0x15` or the VMM-provided `tsc_khz`; per-CPU offsets checked at bring-up), the Arm generic timer, or the host on `T3-Wasm`. When the invariant TSC is absent, its frequency is unknown or the offset check fails, `mono_us` comes from the HPET main counter (64-bit mode) or the ACPI PM timer extended in software, and `TimePage` raw counter fields are zero (IPC reads only). AlienFS leases use `now_ms = max(1, floor(mono_us / 1000))`, never wall time.
- **Wall-time state**: `TimeState(boot_id, quality, base_mono_us, utc_lo_ms, utc_hi_ms, floor_ms, drift_ppm, epoch)` with qualities `0 FLOOR`, `1 UNAUTH`, `2 HOST-TRUSTED`, `3 AUTH`; quality `0` carries the interval `[floor_ms, ACC_MAX_ID]`. A query returns `[Root 12, Root 13]` at `elapsed_ms` since `base_mono_us`.
- **Advance-then-merge**: every reply interval is first advanced to one common instant `m` (the latest receipt) with Roots 12-13; the combined sample must pass Root 9, merges with Roots 10-11, and finally `base_mono_us = m`. Within one quality level the lower bound never decreases (`H11`, `H12`); an upgrade to a higher quality replaces the interval.
- **Sources**: `UNAUTH` (CMOS RTC, PL031, I2C RTCs through `os_hal_i2c`; a consent-bound `SET` also yields `UNAUTH`); `HOST-TRUSTED` (`T3-Wasm` host clock); `AUTH`: Roughtime or, once its crypto dependencies land, NTS (RFC 8915, `D5`).
- **Roughtime verification** (read-only `ed25519-verify` and `sha512`, in the `dialect` pinned by the source row; each row also names its `operator`, Appendix B.1): the request carries a fresh 32-byte nonce from `timed`'s own `RngCap` and the pinned `VER` value. The reply is accepted only if the delegation (`DELE`) verifies under the pinned long-term key, the signed response (`SREP`) verifies under the delegated key, the midpoint lies inside the delegation's `[MINT, MAXT]`, and the Merkle path (`PATH`, `INDX`) proves the nonce's inclusion under the signed root. A reply sent at local `t_send` and received at `t_recv` with midpoint `T` and radius `R` gives the interval `[T - R, T + R + (t_recv - t_send)]` at instant `t_recv`.
- **Fault tolerance**: with `n` configured `AUTH` sources run by distinct `operator` IDs and `f = floor((n - 1) / 2)`, `timed` collects replies within the round deadline. Each reply counts only if fresh (nonce echoed in the round), and only one reply counts per operator.
  - With `r` such replies, `quorum_ok = 1` iff `r >= f + 1` and the region covered by at least `r - f` of the intervals (advanced to the round's common instant) is non-empty; the merged sample is the smallest interval containing that region.
  - Every honest interval contains the true time, and at least `r - f` replies are honest, so the region contains it; faulty replies can only widen the result, which fails certificate checks closed.
  - Otherwise the round fails, the state is unchanged and holdover continues.
  - A single configured source (the `T3-HW` demo) is trusted outright (`f = 0`); production profiles should configure at least three operators.
- **Floor policy**: only results of quality `>= 2` raise the floor (`floor_ms = max(floor_ms, lo)`), persisted at most once per minute (`T1` and up: a `timed`-owned AlienFS object, `D1`; `T0`: build floor only). Floor jumps have a cumulative budget anchored by a separately persisted `anchor_floor_ms`. Only agreement of at least two `AUTH` replies from distinct operators, or a consent-bound `SET`, may move the anchor; otherwise the floor may not exceed `anchor_floor_ms + FLOOR_JUMP_MAX_MS` (default 7 days), across reboots as well. Repeated updates and reboots cannot ratchet past the budget, and not raising the floor is always safe. A consent-bound `SET` with a floor-reset argument recovers a poisoned floor; it rewrites the anchor, the persisted floor and the published state.
- **Holdover**: without an `AUTH` sample for `TIME_HOLDOVER_MS` (default 24 h) the quality drops to `UNAUTH`; drift widening already makes certificate checks fail as the interval grows.
- **Consumer contract**: certificate validity uses Root 14 over the whole interval with `min_q = 3` (native TLS, networking v3.0 Sections 6.1/6.3) or `2` (`T3-Wasm`). X.509 seconds convert conservatively: `not_before_ms = s * 1000`, `not_after_ms = s * 1000 + 999`. Pinned-key connections (networking `tls_mode = 3`) need no time, so authenticated sources bootstrap without circularity.
- **Quality-0 interval**: the `[floor_ms, ACC_MAX_ID]` interval of quality `0` is never widened (it saturates); Roots 12-13 apply only from quality `1` up.
- **`TimePage` (`AOSTP1`, Appendix B.3)**: read-only pages updated under a seqlock (`D4b`; the writer makes `seq` odd, writes the fields, issues a release fence and makes `seq` even), one per permission class: `MONO`, `WALL`, `COARSE-MONO` and `COARSE-WALL`. A `TimeCap` maps exactly the page of its class, so mono-only holders never see wall fields. Each page carries `valid_until_mono_us`. A reader that finds `now > valid_until_mono_us` (holdover expiry, broker stall) treats the page as stale and uses an IPC read. Readers retry at most 64 times, then fall back to an IPC read. `seq` is a u64 advanced by 2 per update and never wraps. Revoking a `TimeCap` unmaps its page with a TLB shootdown; a writer that dies with an odd `seq` is replaced by the broker's respawn, which rewrites the page. Coarse pages carry no raw counter fields, 1 ms quantization and a base the kernel tick advances independently of the broker, so `valid_until_mono_us` is checked against that base and a stalled broker is detected. A PM-timer fallback is read by the kernel tick at least twice per counter wrap. They work only together with disabling direct counter access for untrusted domains (`D4f`). On `T3-Wasm` timing is host-relative: the browser's own coarsening applies and is outside HW-HAL confinement.

### 5.3 Hardware Entropy & CSPRNG Broker (`os_rng`)

- **Ownership split**: HW-HAL owns entropy sources, health tests on raw source samples, entropy accounting, reseed scheduling and the release gate (Root 17); the crypto owners own conditioning, the DRBG, zeroization and the AlienOS binding of `sys-random-bytes` (`D5`; ownership of the health tests is to be confirmed by them). `os_rng` implements no cryptographic primitive.
- **Sources**: `1 CPU-SEED` (`RDSEED`, gated by `CPUID.(EAX=7,ECX=0):EBX[18]`; `RNDRRS`, gated by `ID_AA64ISAR0_EL1.RNDR >= 1`), `2 CPU-RAND` (`RDRAND`, `CPUID.01H:ECX[30]`; `RNDR`), `3 VIRTIO-RNG`, `4 MMIO-TRNG`, `5 TPM2` (through `os_hal_tpm`), `6 BOOT-SEED` (DTB `/chosen/rng-seed`, mixed in once per boot as uncredited additional input and never after a restore-generation change), `7 HOST-CSPRNG`, `8 JITTER` (reserved). Instruction sources retry at most 10 times per word with a pause and report failure through the carry flag (`RDRAND`/`RDSEED`) or `NZCV` (`RNDR`/`RNDRRS`); raw words stay in byte strings.
- **Health tests**: SP 800-90B start-up testing over the first 1,024 samples before any credit, then continuous RCT (`C = 1 + ceil(20 / H)`) and APT on raw noise sources through Roots 15-16. Both the standard's APT and this implementation count the window's reference sample. The cutoff here is the smallest `C` with `P[1 + Binom(W - 1, 2^-H) >= C] <= 2^-20`, which gives `178` for `H = 2`, `W = 512`. That is a deliberate deviation, one count less sensitive than the SP 800-90B formula `1 + CRITBINOM(W, 2^-H, 1 - 2^-20) = 177`, whose false-alarm probability under the exact counting distribution is `1.198 x 10^-6 > 2^-20`. A source using `178` is therefore not conformant for SP 800-90B validation; profiles that need validation set the cutoff to the standard's value. Conditioned instruction outputs get a stuck-output RCT with cutoff `2` on 64-bit words. A failing source is unhealthy for the rest of the boot; a restart repeats the start-up test.
- **Credit binding and accounting**: every health-tested sample is consumed at most once. An instantiate or reseed records exactly which samples it consumed and their credit, and `seed_bits` counts only those. Sources are assigned independence classes in the manifest (for example `RDRAND` and `RDSEED` of one CPU share a class). A class contributes at most the largest per-source credit among its members, never their sum. `credited_healthy = 1` requires every credited source to be still healthy at release; a later failure forces a reseed from the remaining healthy sources.
- **Restore generation and release transaction**: `gen_match` compares the DRBG's recorded 128-bit restore generation with the live one, a clone-unique random identifier the VMM rewrites on every warm reset or snapshot restore (`D4g`, the VMGenID model). A release reads the generation, generates, re-reads the generation, and delivers only if both reads match; on any change it discards the output and all queued results and reseeds from fresh source output.
- **Clone safety needs a resume barrier**: a snapshot taken between the second read and delivery would still deliver the same bytes in both clones. Clone safety is advertised only when all of the following hold; otherwise a platform advertises DRBG clone safety only across reboots (Section 1.2):
  - `D4g`'s resume barrier: on restore, the VMM raises the generation change and the kernel invalidates all prepared output before any guest thread runs.
  - The generation is read atomically (a 128-bit read under the page's seqlock).
  - Every delivery path (syscall, IPC and PAL) re-checks the generation at its final copy-out.
  - After a restore, virtual sources (`VIRTIO-RNG`, `HOST-CSPRNG`) count as possibly replayed until the DRBG has reseeded from instruction or TPM sources.

  Consumers that need clone uniqueness bind the generation into their own state.
- **Service**: `RngCap` `READ n` (`1 <= n <= 65,536` per request, per-domain quota); the DRBG runs inside `entropyd` on `T2`/`T3-HW` and inside the kernel on `T1-Enc`/`T1-TLS`.

### 5.4 Watchdog & Power Broker (`os_power`)

- **Hardware watchdogs** (kernel-resident register access): SBSA Generic Watchdog, SP805, BCM2835 PM watchdog, and the PCI i6300ESB on x86-64 virtual machines (adapter in `os_hal_pci`); timeout `WDT_TIMEOUT_MS` (default 30 s, clamped to the hardware maximum), petted at least every `WDT_PET_MS` (default 10 s) while Root 19 holds.
- **Client liveness (challenge-response)**: each period the kernel sends every manifest client a fresh challenge with a send deadline. A heartbeat counts only if it echoes the current challenge of the client's live generation before the deadline. At most one challenge is outstanding per client generation, so queued, duplicated or old-generation heartbeats never count. Root 18 judges liveness on the kernel-stamped time of the last valid reply. A miss runs the client's action (`1 RESTART-DOMAIN`, `2 SYSTEM-RESET`). A critical client also counts in Root 19, so the hardware resets the system unless the restarted client answers within one hardware timeout. This proves liveness, not progress. Drivers additionally report a progress counter that must advance while work is outstanding, and the driver watchdog treats a stalled counter as a miss.
- **No zombie petting (Root 19, `H18`)**: pets need every critical client alive, the kernel tick advancing, no pending transition, no quarantine of the watchdog/power broker itself or kernel-global failure, and either `powerd` alive or, during a trial, trial progress. Device-group quarantine never stops pets, so one faulting device cannot force a system reset.
- **Trial on every boot** (boot/package design, its SPINE-9):
  - `BOOT-STAGE1` calls `wdt-arm(timeout_ms)` on every system boot, so every boot starts with `trial_pending = 1`. `wdt-arm` fails `ERR_ARG` above the hardware maximum; longer deadlines are enforced in software, with the hardware timeout as backstop.
  - `trial_progress = 1` only while `os_init`'s progress reports are fresh and `now_ms < handoff_ms + trial_deadline_ms`.
  - `wdt-trial-confirm` is accepted only after the kernel's health token (plus the boot design's `C2` commit for a `PENDING` slot). It clears `trial_pending`, after which the default rule applies, so a forged `GOOD` bit cannot skip the deadline.
- **Power transitions** (`REBOOT`, `POWEROFF`; CPU hotplug is kernel-internal and not a broker request):
  1. **Preflight** (fallible, no side effect): validate the request and its consent cap; a rejection is `DevErrClean`.
  2. **Reserve, burn and latch atomically**: inside one critical section under `PowerResLock` (the first rank-10 lock, held without any wait):
     - evaluate Root 28 against live state and Root 20 against the current `transition_pending = 0`;
     - set `transition_pending` to the request ID;
     - burn the `ONESHOT` cap.

     A request that finds a transition pending gets `DevErrClean`. The global deadline starts here; pets stop, so the transition must finish within one hardware timeout or the watchdog resets the system.
  3. **Quiesce** with no HW-HAL lock held: AlienFS `fs-quiesce` (`D2`), then networking `net-quiesce(ifc)` per interface (networking Section 7.5).
  4. **Devices**:
     - Under exclusive `DevCoordinator`, only latch `draining` (no new submissions), then release it.
     - Holding no rank-10 lock across device waits (Section 4.3): stop and revoke drivers; perform NVMe normal shutdown (`CC.SHN = 01b`, wait `CSTS.SHST = 10b`), xHCI halt and flash idle; clear bus mastering on every function; and set every IOMMU context or stream table entry to abort with completed invalidations. IOMMUs stay enabled and blocking, never disabled or in bypass.
     - Teardowns of quarantined groups proceed concurrently.
  5. **Commit (Root 21)**: all three quiesce flags, or the kernel's own deadline path (`caller_dom = 1`, deadline passed, `force = 1`). The forced path still performs step 4's bus-master and IOMMU fence (bounded, no device-completion waits) before step 6, and never releases or reuses DMA-reachable memory.
  6. **Platform action**: PSCI `SYSTEM_RESET`/`SYSTEM_OFF` on Arm64; on x86-64 the FADT `RESET_REG`, then `0xCF9`, then a triple fault; power-off through `SLEEP_CONTROL_REG` (hardware-reduced ACPI) or `PM1a_CNT`/`PM1b_CNT` with the manifest's `ACPI_S5_SLP_TYPA/B`, else the AlienOS VMM shutdown port. If every action returns, the system stays quiesced and the stopped pets let the watchdog reset it. Without a hardware watchdog, the kernel retries the actions a bounded number of times and then halts every CPU with interrupts disabled. A consented `POWEROFF` therefore authorizes "power off, or reset if power-off fails", and the consent prompt says so.
- **Power-fail warning** (brown-out interrupt): a best-effort admission latch; every new program or erase is refused as `DevErrClean`; commands already in flight are covered by Section 6.2.

### 5.5 Root-of-Trust Devices & `BOOT-STAGE1` (`os_hal_tpm`, `os_hal_otp`)

- **TPM 2.0 transport**: raw command/response transport at locality 0 with locality request and grant, the TCG timeouts `TIMEOUT_A..D` (750 ms, 2,000 ms, 200 ms, 30 ms) and command-duration bounds, as two separate state machines:
  - TIS (FIFO): `TPM_STS` `commandReady`, `burstCount`, `stsValid`, `dataAvail` and `Expect`.
  - CRB: `CRB_CTRL_REQ` `cmdReady`/`goIdle`, `CRB_CTRL_STS`, `CRB_CTRL_START`, and the command and response buffers named by `CRB_CTRL_CMD_ADDR`/`SIZE` and `CRB_CTRL_RSP_ADDR`/`SIZE`. The buffers are used only when they lie inside the granted MMIO window.
  - On `T2`/`T3-HW` the transport runs in the Ring-3 `tpm_drv` (`dom=37`, MMIO only, no DMA). The transport claims availability only. Integrity covers only commands in the keystore's authenticated (salted HMAC) sessions, and confidentiality only the parameters it encrypts (boot/package design).
- **OTP counters**: thermometer-coded fuses with ids `1 SVN`, `2 RECOVERY-SVN`, `3 TRUST-EPOCH`, `4 WIPE-EPOCH`, `5 OWNER-SVN` (reserved, unused by the boot design in v1); `otp-counter-read(id)`, `otp-counter-capacity(id)` (fused width) and `otp-counter-advance(id, value)` admitted by Root 26 (`ERR_LIMIT` above capacity, `ERR_ARG` below the current value), which burns, verifies and returns the stored value. Fuses never unburn, so an interrupted burn reads back `old <= value <= new`, exactly `new` only on `DevOk`; a weak bit still unstable after the bounded verify retries is `DevErrIndeterminate`.
- **OTP anchor slots**: `otp-slot-count`, `otp-slot-read(i)` and `otp-slot-burn(i, bytes)` expose write-once multi-byte fuse rows for the keystore's hardware anchors.
  - Rows are burned in increasing index order. A burn programs, verifies and returns `DevOk` only on an exact readback.
  - The active anchor is the highest-index row whose keystore check verifies, and each row embeds a strictly increasing epoch. An interrupted burn leaves a row the check rejects, so selection falls back to the previous valid row until the next row is burned.
  - A board's slot count is its anchor budget.
- **OTP program lock**: `otp-program-lock(bank)` sets the SoC's fuse write lock until reset, for one bank where the SoC has per-bank locks and globally otherwise. `BOOT-STAGE1` sets it before handing off to any non-vendor mode. Boards without a lock report `ERR_NOSYS`, and the board map records that residual. Where only a global lock exists, the board map marks the owner-scoped counter unavailable after the lock.
- **UDS (DICE)**: a Stage-1-only transaction. `otp-uds-read-once` exists only in `BOOT-STAGE1` builds and only before the lock. It copies the 32-byte unique device secret into a caller buffer, which the caller derives from and then zeroizes. `otp-uds-lock` sets the SoC's sticky read lock until reset, which also disables any hardware KDF keyed by the UDS. Stage 1 calls the lock unconditionally before any hand-off, and an unlocked hand-off is a boot failure. Reads after the lock fail `ERR_RO`; where the silicon has no sticky lock the capability is absent (`ERR_NOSYS`); runtime kernels never link `otp-uds-read-once`.
- **`BOOT-STAGE1`**: a freestanding subset (Section 3.1) for the immutable pre-kernel stage: OTP read, slots, program lock and UDS lock, `wdt-arm`, and the TPM transport. It has no flash write path; boot-control writes on raw flash happen in the kernel through `os_hal_flash` under a qualified evidence class and are otherwise unavailable (`D7`). Every Stage-1 timeout returns `DevErrIndeterminate` once and is never retried indefinitely, so Stage 1 can fail closed to "no device keys this boot". The runtime `tpm_drv` uses the same transport transducers.
- **Not provided in v1**: an RPMB transport (no eMMC or UFS driver) and secure-world services; recorded as a `D7` gap.

### 5.6 Sensors, Privacy Indicators & Capture Permits (`os_hal_sensor`)

- **Interface (`SensorOps`)** for the media broker (`dom=16`): `sensor-power(on/off)` with an off acknowledgment carrying the new `power_epoch` (which starts at `1` at boot), `led-class` (`0 NONE`, `1 SOFTWARE`, `2 HARDWIRED`), `led-set` and `led-state` readback, and a dead-man switch: the kernel powers the sensor off when the controlling channel from `dom=16` dies.
- **Capture permits (`AOSCP1`, Appendix B.4)**: one read-only kernel page per sensor, written only by the kernel under a seqlock with the `TimePage` reader rules. Fields, in order: `boot_id`, `sensor`, `sess_id`, `sess_epoch`, `power_epoch`, `display_epoch`, `expires_ms`.
  - `power_epoch` is kernel-owned and advances on every sensor power-off (dead-man, expiry and fault included).
  - The desktop design renews `expires_ms` only from a strictly newer presentation report of the live display, and revokes synchronously by writing `expires_ms = 0`.
  - The sensor driver checks the permit at power-on, before every capture and before delivering every captured frame; a failed or stale read counts as expired. A frame in flight at a revocation is discarded.
  - The driver powers the sensor off by itself at expiry, and wherever the kernel controls the power rail (GPIO or regulator) the kernel also forces it off at `expires_ms`.
  - The kernel enforces `sess_epoch` and `display_epoch` by rewriting `expires_ms = 0` in the same transition that changes them.
- **Rule (Root 27, `H26`)**: a sensor may be powered and capture only while all of the following hold:
  - its channel is alive;
  - its privacy indicator is guaranteed: a hard-wired LED, a software LED whose readback shows it lit, or, without an LED, the display's on-screen indicator confirmed by `dom=14`;
  - its permit names this sensor and the session it serves, is from the live boot and power cycle, and is unexpired against `now_ms`.

  Root 27 samples state at each check. The indicator stays lit until the off acknowledgment (a normative wrapper rule).
- v1 ships a synthetic sensor source implementing this interface; real camera and microphone drivers are later work.

---

## 6. Embedded HAL & Raw-Flash `FsBackend`

### 6.1 Bus Drivers & DMA Without an IOMMU

- **UART**: PL011 and MMIO 16550 (port-I/O 16550 needs `D4a`); polled in `T0`, interrupt-driven FIFOs in `T1`.
- **SPI**: PL022, DesignWare APB SSI, BCM2835 SPI0, with explicit chip-select control so the flash layer knows when a command frame completed. **I2C**: DesignWare and BCM2835 BSC with bounded clock stretching. **GPIO**: PL061 and BCM2835 GPIO, pins granted individually.
- **Interrupt controllers**: GICv3 boards run `T1` drivers interrupt-driven; boards with other controllers (for example GICv2) run them polled.
- **DMA engines without an IOMMU**: only the kernel programs them, and every descriptor passes the wrapper check `os-dev-dma-desc-ok` (source and destination inside kernel-owned bounce buffers or a board-descriptor FIFO address, bounded length, no overlap with page tables or kernel text) before the controller starts. Applications never receive a `DMA` cap on such platforms.
- **Non-coherent DMA**: bounce buffers are cache-line aligned and exclusive (no other data shares their lines), cleaned before device reads and invalidated after device writes by virtual address with `dsb` (`D4a`).

### 6.2 The `AOSEJ2` Flash Journal

Raw NOR and NAND neither erase atomically nor reveal whether an all-`0xFF` region received an interrupted program. `os_hal_flash` therefore keeps a small journal in the manifest's `HAL-RESERVED` region. It gives the following guarantees for media that behave as qualified. The qualified tear relation of Section 11: an interrupted program, and on parts qualified `erase_monotone` an interrupted erase, only leave bits that should read `0` reading `1`, possibly unstably. A completed and verified program stays readable.

- **`E0` record integrity**: a journal record verifies only if it reads exactly as written.
- **`E1` erase atomicity as observed by AlienFS**: after any sequence of power cuts and before AlienFS writes, every block whose erase was issued is either untouched (the erase never started) or completely erased.
- **`E2` no false certificate**: no unit that may hold a program attempt since its block's last completed erase is reported blank.
- **`E3` no false uncertainty**: every unit of a `FRESH` or `OPEN` block at or above its `cert_from` that reads erased is certified, because no program was ever attempted there.
- **`E4` repeated cuts**: `E0`..`E3` hold across power cuts during recovery, rotation and journal appends.
- **`E5` fail safe**: corrupt, ambiguous or missing journal state makes the device read-only (`ERR_CORRUPT`), never optimistic. The one undetected loss mode needs two independent media failures: every copy of the final relied-upon record decaying (Section 1.2).

**Records** (Appendix B.2): a 32-byte header plus an optional payload; stride 32 B on NOR (when the part's partial-program limit allows that many programs per program page, else one program page), one page on NAND. Kinds: `1 FORMAT`, `2 ROTATE` (both carry a snapshot payload), `3 INTENT(blk)`, `4 DONE(blk, phys, count)`, `5 PROG(blk, start, end)`, `6 BAD(phys)`, `7 FAILED(blk, start, end)`.

- **Integrity (`E0`)**: the header carries a CRC32C over its fields and then the count of zero bits in the fields and CRC (a Berger code); the payload has the same pair.
  - Under the tear relation, a tear only turns intended `0` bits into `1`. That strictly lowers the actual zero count, while it can only raise the stored count's value. So a torn record never verifies, and no tear of one record can produce a different valid record.
  - On NOR parts not qualified `erase_monotone` (some pre-program cells to `0` when an erase starts), an erase-torn old record is rejected only probabilistically (about `2^-32`).
  - On SPI-NAND the checks run on ECC-corrected data and an uncorrectable page counts as an invalid slot; ECC miscorrection beyond the code's design distance is outside the qualified relation.
- **Verified pairs (decay tolerance)**: every non-snapshot record is written as at least two byte-identical verified copies in consecutive slots. A copy whose readback fails is retried in the next slot, up to four slots per record; if that limit is reached, the operation ends `DevErrIndeterminate` and the device refuses mutations until the next `promote-rw`.
  - The HAL acts on a record (issues the next protocol step or data command) only after two copies have verified.
  - Replay accepts a record when any copy verifies and treats a run of identical copies as one record. Invalid slots between or after copies are torn attempts or decayed copies and are skipped.
  - Accepted records must have consecutive `seq` values; a gap (both copies of a middle record lost) is `ERR_CORRUPT`.
  - A final record with one valid copy is accepted, which is conservative: a cut during its second copy means the HAL had not acted on it.
- **Sequence numbers**: `seq` is 48-bit. Before an operation, the HAL refuses (read-only) if `seq` plus the operation's worst-case records would exceed `2^48 - 1`.
- **Placement**: a segment's snapshot record always starts at slot 0, and appends start at the first stride after its payload. Appends are never scanned in an uncommitted segment, and strides inside a verified payload are never parsed as records.

**Segments**: the journal pool holds `N_j >= 2` segments (`N_j >= 4` recommended) of `jseg_blocks` erase blocks each, all inside the `HAL-RESERVED` partition.

- **Commit and selection**: a segment is **committed** iff its slot-0 record is a `FORMAT` or `ROTATE` whose header and payload verify. The journal is the committed segment with the highest first-record `seq`. Two candidates with the same `seq` fail closed (`ERR_CORRUPT`). So does any valid record in the pool whose `seq` exceeds the journal's last `seq`.
- **Writing a snapshot** (`promote-rw`, rotation):
  1. Erase, with good status, every pool segment except the current journal. Stale attempts from earlier power cycles, including torn ones whose marginal cells could later read valid, can therefore never resurface.
  2. Write the snapshot into one of them with a fresh `seq`, one greater than every `seq` written so far, and read it back. On a readback failure, return to step 1 (at most `N_j - 1` attempts), else stay read-only with the current journal intact.
  3. The new segment is now committed. Erase the old journal header block first, then its other blocks, all before the first append to the new journal.
  4. Append.

  If the new snapshot later becomes unreadable before step 3 finishes, the old journal still wins and holds exactly the same state. After step 3 there is a single committed segment, and losing it is `ERR_CORRUPT`, never a silent fallback.
- **When snapshots are written**: every writable mount and every rotation writes a fresh `ROTATE`. A rotation happens before any operation for which the active segment cannot hold that operation's worst-case slots. Each segment is therefore appended to by exactly one power cycle.
- **Provisioning (`FORMAT`)**, an explicit operation, in this order:
  1. Read the grown-bad list of any readable journal.
  2. Erase the header block of every pool segment, then the rest of the pool. From the first header erase on, no old generation can mount.
  3. Erase every partition block except factory-bad ones, which are never erased.
  4. Write `FORMAT` with every logical block `FRESH` and the factory plus carried-forward grown-bad lists.

  A cut anywhere leaves no committed segment, so `promote-rw` fails `ERR_CORRUPT`, `open-ro` reports no unit blank, and provisioning reruns.

**Snapshot and sizing**: the snapshot payload (Appendix B.2) is dense and bounded. It holds the geometry, the factory and grown bad lists (at most 1,024 entries together), the remap list (at most 1,024), the retired pool segments (at most 64), the `FAILED` extents (at most 64), a 2-bit state per logical block and a 16-bit `cert_from` per logical block.

- **Limits**: partitions have `n_logical <= 16,384` and `units_per_blk <= 32,768` (Roots 24-25), so the worst-case payload is 50,076 B, under the `u16` limit. Exceeding a list bound makes the device read-only.
- **Sizing invariant**: at `FORMAT` and at every `promote-rw` the HAL checks that one segment holds the worst-case snapshot record, the worst-case slots of one operation (each record up to four slots), and 16 further records. Otherwise it refuses to format or mounts read-only.
- **Recovery bound**: at most one erase is outstanding per device, so a mount recovers at most one `PENDING` block plus its spare substitution.
- **Snapshot sizes**: the `T1-Enc` NOR partition (1,536 blocks) has a 3,484-byte payload (111 strides with header and trailer). A 1 GiB SPI-NAND with 8,192 logical blocks and empty lists has an 18,460-byte payload (10 pages).

**Per-block state**: `FRESH` (`cert_from = 0`), `OPEN` (`1 <= cert_from <= units`), `PENDING` (erase announced, `cert_from = units`), `BAD` (mapped physical block failed, `cert_from = units`). Replay folds the snapshot and then every record through Root 25 (`H24`):

- `PROG(a, b)` requires `cert_from <= a < b <= units` and sets `cert_from = b`.
- `INTENT` makes the block `PENDING` from any state.
- `DONE(blk, phys, count)` returns a `PENDING` block to `FRESH` and maps it to `phys`.
- `BAD(phys)` adds `phys` to the grown-bad list and makes the logical block mapped to it `BAD`, unless that block is `PENDING`.
- `FAILED(blk, a, b)` records a known-torn extent until the block's next `DONE` (wrapper-level; Root 25 does not see it).
- The wrapper rejects (`ERR_CORRUPT`) any record whose block, physical block or extent is out of bounds or whose unused fields are non-zero. It also rejects a `DONE` that maps to a factory- or grown-bad block, breaks the one-to-one remap, or lowers a physical block's erase count, and a `FORMAT`/`ROTATE` whose segment index is not its own.

So `cert_from` equals the end of the last attempted program of the current erase generation, whether or not that program completed, and is never derived from reading data.

**Write protocol** (`write-slice`, `write-key-block`):

1. Root 22 admits each program command: `PROGRAM` needs `blank_cert` (Root 24 for every unit), stays inside one program page, and so also proceeds in ascending order because `cert_from` only grows.
2. Append one verified `PROG(blk, start, end)` pair per touched erase block, all before the first program command.
3. Issue the program commands in ascending order, each waiting for completion and readback.
4. On a program failure or readback mismatch, append a verified `FAILED` pair for the attempted extent (on NAND also a `BAD` pair) before reporting.
5. Report the Root 23 outcome.

Once any step-2 append may have reached the media, the operation is issued. `E2` holds because `cert_from` already covers every attempted range.

**Erase protocol** (`erase-block`):

1. Root 22 admits it.
2. Append a verified `INTENT(blk)` pair. Once that append may have reached the media, the erase is issued (`H22`).
3. On a part qualified `V42-INVALIDATE` (Section 6.3), program `0x00` over the whole block, one program page per command (Root 22 `INVALIDATE-PROGRAM`).
4. Erase the target and check the status. The target is a spare whenever the logical block is `BAD` or its mapped physical block is on the grown-bad list; a NAND erase failure appends a `BAD` pair and moves to another spare.
5. Append a verified `DONE(blk, phys, count)` pair.

Only then is the result `DevOk`, so AlienFS never programs a block before its `DONE` is durable.

**Recovery** runs only in `promote-rw`: the (at most one) `PENDING` block is erased under the same target rule and receives `DONE` in the new segment. `cert_from` is already exact from replay, so no data is scanned.

**What AlienFS observes after a cut (conservative abstraction)**: per unit, the HAL never presents as blank a unit that silicon could hold programmed at the cut, and every unit it presents uncertified lies inside a durable reservation (a `PROG` extent, or the gap below it).

- For a single-slot write (`AOSB`/`AOSK` slots) the presentation equals silicon's at some instant of the operation: a reserved but unstarted slot reads `TORN`, as after a cut just after its first programmed bit, and an announced erase reads complete, as after a cut just after the erase finished.
- For a multi-block `write-slice`, extra uncertified units lie only inside the reserved log extents, which AlienFS treats as a dirty tail and compacts.
- Rows 1-4 therefore have no HAL-specific entry point, and ordinary single cuts during publications and rollovers end in Row 2 or Row 3 (Section 9.2).
- Row 4(b) stays reachable on any backend from a Row 2 state whose other mirror already has a trailing `TORN` slot (`D2` item h).
- Across read-only boots, an `INTENT` whose only copy was torn may present its block as erased in one boot and as old contents in another. The erase never started, and the first writable mount fixes one view.
- **Programmed-slot classification is AlienFS's encoding**: AlienFS decodes `AOSB`, `AOSK` and log records with CRC32C, which a qualified tear can alias exactly as it could alias v1.1 journal records. Reviewer A built a torn 100-byte `AOSB` slot that decodes as a valid record with an unissued `sb_seq`. The HAL therefore reports `range-maybe-torn` (Section 6.5 rule 13) for the journal's tail `PROG` extent and every `FAILED` extent, and `D2` asks AlienFS to classify those ranges as `TORN` or to adopt a tear-detecting encoding. The AlienFS row claims above hold only with one of the two.
- Recovery steps are themselves operations covered by these rules. Section 11 checks sequences of up to three cuts against a reference AlienFS model; that is bounded checking, not an inductive proof.

**Overhead and wear**: verified pairs cost two slots per record: four slots per erase and two per touched block per `write-slice`, about eight slots per AlienFS commit. With `R` usable slots per segment, each pool segment is erased about once per `R * N_j / 8` commits plus once per `N_j / 2` writable mounts.

- **`T1-Enc` demo**: `jseg_blocks = 4` (16 KiB, 512 slots, about 400 usable) and `N_j = 16` (256 KiB of its 1 MiB reserved region). Each segment is erased about once per 800 commits, against about once per 40 commits for each 40-slot superblock block.
- **SPI-NAND** (`jseg_blocks = 2`, 128 pages, about 118 usable, `N_j = 16`): about once per 236 commits, against about once per 63 for each 64-slot superblock block.
- These figures are for clean operation. A mount that recovers a pending erase adds one block erase; failed snapshot attempts, interrupted reclamation and spare substitutions add one segment or block erase each. The AlienFS wear benchmark reports measured values.

**Erase evidence and v1 writability**: `JOURNALED-ATOMIC` (`E1`) is a backend-internal crash-atomic erase. AlienFS v42 restricts NOR to silicon guarantees or a qualified invalidate-before-erase, so HW-HAL requests ratification of `JOURNALED-ATOMIC` for NOR and NAND (`D2`). Until then a raw-flash store is writable only on a part qualified as `V42-INVALIDATE` (both v42 certifications: safe `1 -> 0` re-programming of programmed units, and no `0 -> 1` reversal of invalidation bits by a partial erase). The supported-part table ships with no part qualified, so **in v1 no raw-flash store is writable until `D2` ratifies `JOURNALED-ATOMIC` or a part is qualified in review**; the `T1-Enc` demo and flow 3 of Section 9.2 assume ratification.

### 6.3 SPI-NOR (`os_hal_spinor`)

- **Supported-part table**: keyed by JEDEC manufacturer and device ID. It gives density, address mode, erase types, program page size, maximum program and erase times, reset sequence, status and error-flag registers, the program/erase suspend and abort behavior, the partial-page program limit, the factory unique-ID command, and the qualification flags `reprog_ok`, `erase_no_rev` and `erase_monotone` (an interrupted erase never clears a bit). Parts without an entry are refused for writable mounts.
- **Discovery**: JEDEC ID (`0x9F`), the SFDP Basic Flash Parameter Table (density, erase types, page size, address bytes) and, for 4-byte addressing, the 4-Byte Address Instruction Table; dedicated 4-byte opcodes are used only when that table (or the part entry) declares them, never the stateful `EN4B` mode.
- **Geometry**: `erase-block-size = 4096`, `prog-unit = 1`, `ppage` from the part (typically 256); a program never crosses a program page. NOR with on-die ECC is refused for writable mounts (`ERR_KIND`).
- **Commands**: `WREN`, then the program or erase opcode; `WEL` is checked before the command frame; completion is polled on `WIP` with the part's maximum time as the deadline.
- **Classification**: a command is unstarted until the first byte of its first command frame is clocked. Root 23 classifies the whole operation, so an earlier durable `PROG` or `INTENT` already makes it issued, and a failed program is never retried on the same addresses.
- **Protection**: block-protect bits are configured at provisioning and never changed at runtime; mount refuses a writable store overlapping a protected range or the manifest `wp` range.

### 6.4 SPI-NAND & Bad Blocks (`os_hal_spinand`)

- **Commands**: page read to cache, then read from cache; `WREN` before program load/program execute and before block erase; get/set feature for protection, configuration (on-die ECC enabled) and status (`OIP`, `E_FAIL`, `P_FAIL`, ECC status). Part-specific layouts (spare bytes, ECC status encoding, factory bad-block marker pages and bytes, cache addressing) come from the supported-part table.
- **Geometry**: `prog-unit` = page size (2 KiB or 4 KiB, within the AlienFS bound `<= min(erase_blk, max_rec_payload / 2)`), `erase-block-size` = block size; the minimum AlienFS partition is `16 * erase_blk` plus four metadata blocks.
- **Program rules**: one program per page between erases and ascending page order within a block (both enforced by `cert_from`); `is-range-blank` additionally requires an ECC status of "no errors".
- **Bad blocks**:
  - Factory-marked blocks are recorded at `FORMAT` and never erased. Logical block `i` maps to the `i`-th good physical block; the remaining good blocks are spares.
  - A program failure appends verified `FAILED` and `BAD(phys)` pairs before reporting the failure. The logical block becomes `BAD`: its committed pages stay readable through the old mapping, but no unit is certifiable, so AlienFS moves on.
  - The next `erase-block` of that logical block, or the recovery of an interrupted one, erases a spare whenever the mapped block is on the grown-bad list, and its `DONE(blk, phys', count)` switches the mapping. An erase failure appends `BAD(phys)` and retries on a spare. Snapshots carry the factory and grown bad lists and every remap, and `FORMAT` carries the grown-bad list forward.
  - An exhausted spare pool makes the device read-only.
  - A power cut between a program failure and its `BAD` append loses that finding: the block stays in service until it fails again (Section 1.2). `E1`..`E5` are unaffected because the failed range is still covered by its `PROG` and reported `range-maybe-torn` as the tail extent. Parts are qualified so that a failed or interrupted page program does not disturb other pages of the block; without that, the part is not supported for writable mounts.
- **Journal pool**: a pool segment whose erase or program fails is listed as retired in the next snapshot and never used again; fewer than two usable segments make the device read-only. A retirement lost to a power cut is re-detected, because that segment's erase or verify fails again before any use.
- Correctable-error counts are reported per block; read-disturb scrubbing is later work.

### 6.5 `FsBackend` Contract & Mount Protocol

Every writable backend (raw NOR, raw NAND, NVMe, VirtIO-Blk, RAM test backend) passes `tests/run_alienhal_flash_test.aln`:

1. Geometry (`erase-block-size`, `prog-unit`, `usable-bytes`) is constant, power-of-two where AlienFS requires it, and matches the partition.
2. No unit of the AlienFS partition is programmed unless certified blank, except `INVALIDATE-PROGRAM` inside a journaled erase.
3. `E0`..`E5` hold under the cut model of Section 11 (raw flash), and the AlienFS erase-evidence invariant holds at every write and flush boundary with arbitrary reordering between flushes (overwritable media).
4. `not-issued` only under Root 23; failed programs are never retried in place.
5. `flush` returns only after every earlier command completed durably (NOR/NAND: `WIP`/`OIP` clear; NVMe: `FLUSH` completion when a volatile write cache exists).
6. Uncorrectable reads return `ErrEccFault`; correctable reads succeed and are counted.
7. `write-key-block(ab, bytes)` programs erase block `2 + ab` from offset `0` under the write protocol (with its own `PROG`); AlienFS erases the block first.
8. A power-fail warning refuses every operation that has not yet appended a journal record as `not-issued`; an operation past that milestone ends issued (Root 23 is sticky).
9. Reads after a completed write return the written bytes; overwritable media declare `TWO-PHASE` or `ATOMIC-UNIT-WRITE` evidence (Section 7.4).
10. **Mount protocol**:
    - `open-ro(token)` takes an exclusive media token, binding the device instance (`media_id`), the partition and the journal identity. The token is held until unmount or promotion, so the medium cannot be replaced or re-provisioned in between. `open-ro` performs zero media writes, replays the journal once, and returns its journal epoch `(first seq, last seq)`. It presents `PENDING` blocks as erased: their units read `0xFF` and classify as blank for read-only inspection, but they are never programmable before `promote-rw`.
    - AlienFS calls `promote-rw(token, epoch, evidence)` only after its own read-only replay (`AOSB` row selection, `AOSK` authentication, log reconciliation, and the boot design's anchor verdict) has decided to write, and never in a zero-write state (Rows 1 and 4, failed `AOSK` authentication) (`D2`). `evidence` lists the ranges and SHA-256 digests AlienFS relied on, for example the authenticated `AOSK` copy.
    - Before any recovery write, `promote-rw` re-reads and re-checks that evidence and the journal epoch, refusing with `ERR_STALE` and zero writes on any mismatch. It then reuses the cached replay, runs recovery, and re-presents the post-recovery view, which must equal the `open-ro` view (else `ERR_CORRUPT`). If recovery fails (an erase failure with no spare), it fails and the device stays read-only.
    - No authority is published and no physical wipe is acknowledged until recovery and `erase-completed` (rule 11) succeed.
    - `open-raw` is a supervisor-only diagnostic read of physical bytes without the virtual view.
11. `media-retains-erased-data(blk)` reports whether a logical block was ever remapped away from a physical block that was not erased (NAND), so AlienFS treats a key-slot wipe there as logical only (its Section 1.2 caveat). `erase-completed(blk)` reports whether the block's last erase has a durable `DONE`; a virtual erased view is never evidence of key destruction.
12. A backend that cannot meet rules 2-5 mounts read-only and its writable mount fails `ERR_KIND` (AlienFS v42 names `ERR_INVAL`, which is not a registry code; alignment requested in `D2`).
13. `range-maybe-torn(off, len)` (raw flash) is true iff the range overlaps the extent of the journal's tail `PROG`, whose data command may have been interrupted, or a `FAILED` extent of the current erase generation. AlienFS classifies such slots as `TORN` even when their CRC verifies (`D2` item i). The tail extent is conservative: a write that completed just before the cut is flagged too, which AlienFS's two-mirror publication tolerates (Section 9.2).

---

## 7. Real-Metal Platform & Ring-3 Drivers

### 7.1 Boot Handoff, Early DMA Protection & Firmware Discovery

- **Handoff**: x86-64 PVH (AlienOS VMMs and others) and Multiboot2 (hardware), with the RSDP from `hvm_start_info.rsdp_paddr` or the Multiboot2 ACPI tags; AArch64 Linux `Image` protocol of the freestanding boot track (`D4d`) with the DTB address in `x0`.
- **Early DMA protection** (before any enumeration or driver). Protection starts when step 2 enables translation. Bus masters that firmware left enabled can issue DMA before that point unless firmware kept DMA protection through the hand-off (Section 1.2).
  1. Discover the IOMMUs (DMAR on x86-64; DT `iommu-map`/`iommus` on Arm64).
  2. Install blocking tables:
     - VT-d: install a root table whose only present context entries are identity mappings of each RMRR range, for exactly the devices that RMRR names, after checking that every range lies in firmware-reserved memory that the kernel never allocates. Enable queued invalidation and interrupt remapping with compatibility-format interrupts blocked, then enable translation, then disable any firmware protected-memory regions (`PMEN`).
     - An inherited state counts as protection only when the kernel reads translation enabled (`GSTS.TES = 1`) and validates that the inherited tables block every requester; the DMAR `DMA_CTRL_PLATFORM_OPT_IN_FLAG` alone is not evidence. Only then does it switch to its own tables with translation kept enabled (set root table pointer plus global invalidations). Otherwise the window before step 2 remains the stated residual.
     - SMMUv3: set `GBPA.ABORT`, install a stream table whose entries all abort (IORT RMR ranges handled like RMRRs; the v1 DT boards have none), then enable.
     - From here on every device DMA outside the RMRR ranges is blocked.
  3. During enumeration, clear Bus-Master-Enable on every function firmware left enabled, and disable ATS, PRI and PASID in every function that implements them; a function behind an unknown or uncovered path is never attached.
  4. Hand off firmware-owned USB controllers (Section 7.5), halt them and reset them, with a bounded wait. Then remove their RMRR entries and invalidate (context cache, then IOTLB with completion wait). A failed hand-off leaves the controller unassigned.
  5. Only then attach drivers.
- **ACPI (static tables only)**:
  - Checksums: the RSDP checksum over 20 B and, for revision `>= 2`, the extended checksum over its `Length` field (`>= 36`); every table's checksum is zero over its declared length.
  - Bounds: every length lies inside the mapped region, and every substructure length is at least its header.
  - Tables read: XSDT, MADT, MCFG, DMAR, FADT (revision-dependent fields, `RESET_REG`, `PM1a_CNT_BLK`/`PM1b_CNT_BLK`, `SLEEP_CONTROL_REG`, hardware-reduced flag), HPET, SPCR.
  - Generic address structures are accepted only in system memory (naturally aligned, access size matching a register width of 8, 16, 32 or 64 bits) or system I/O (8, 16 or 32 bits), with a non-zero address, a bit offset and width inside the access size, and an address inside a permitted aperture: never RAM, kernel memory, or IOMMU, interrupt-controller or other device registers. Revision-dependent fields are read only when the table's length covers them.
  - No AML is read: S5 sleep types come only from the manifest constants `ACPI_S5_SLP_TYPA/B`; without them ACPI power-off is disabled.
- **DTB**:
  - Layout: a version 17 header; the memory reservation block, structure block and strings block are pairwise disjoint, lie after the header and inside `totalsize`; reservation entries end with a zero entry before the structure block.
  - Tokens: `BEGIN_NODE 1`, `END_NODE 2`, `PROP 3`, `NOP 4`, `END 9`; nesting depth `<= 32`; at most 4,096 properties; NUL-terminated names inside their block.
  - Resolution: `#address-cells`/`#size-cells` (each at most 4), phandles that resolve to an existing node; `reg` and `ranges` translation through the parents; `interrupt-parent` inheritance and phandles; `#interrupt-cells` of the interrupt parent (GICv3 three-cell specifiers: SPI `n` -> INTID `32 + n`, PPI `n` -> `16 + n`); `interrupt-map` for PCI INTx; `compatible`, `/memory`, `/chosen` and `/psci`.
  - Appendix C.3 is a token and interrupt-parent fixture with a GICv3 interrupt parent; it is not a complete board description.

### 7.2 PCIe Enumeration, Isolation Groups & Interrupts

- **ECAM**: an MCFG entry's base corresponds to bus 0 of its segment (`addr = base + (bus << 20 | dev << 15 | fn << 12)` for `start_bus <= bus <= end_bus`); a DT `pci-host-ecam-generic` `reg` starts at the first bus of `bus-range` (`addr = reg + ((bus - bus_start) << 20 | dev << 15 | fn << 12)`). Both are normalized to a typed segment/bus origin before use.
- **Enumeration**: vendor `0xFFFF` is absent; header types 0 and 1; BARs (including 64-bit pairs) are sized with memory/I/O decode and bus mastering disabled and their firmware values restored; v1 keeps firmware assignments and validates that BARs lie inside host-bridge windows, never overlap RAM or each other, and fit below `2^52`. Capability lists are walked with at most 48 standard and 1,024 extended steps, rejecting cycles and out-of-range pointers. MSI-X table and PBA locations (BIR, offset, size) must lie inside their BAR.
- **Isolation groups**:
  - Bridges: every bridge or port between a function and the root complex must have ACS Source Validation, Request Redirect, Completion Redirect and Upstream Forwarding both advertised **and enabled**; otherwise every function below it joins one group.
  - Multi-function devices: all functions of one device join one group unless the device itself advertises and enables ACS peer-to-peer controls.
  - Aliases and coverage: requester-ID aliasing (PCIe-to-PCI bridges, phantom functions) merges the aliases, and a function not covered by an IOMMU unit (DRHD scope or include-all; DT `iommu-map`) is refused.
  - Mapping: a group maps to exactly one IOMMU domain and one driver domain; a grant that would split a group is refused; faults and resets fence the whole group.
- **Resets** act on a physical reset domain, the set of functions a reset method affects, and are used only when every function in that domain is fenced:
  - Function-level reset only when the function advertises it, after waiting (bounded) for `Transactions Pending` to clear, followed by 100 ms and a configuration restore.
  - Secondary bus reset only when every function below the bridge belongs to fenced groups.
  - Otherwise the driver's class reset.
- **Interrupts**: x86-64 MSI/MSI-X go through VT-d interrupt remapping with source-ID validation and the compatibility format blocked; MSI without per-vector masking is masked at its remapping entry. Arm64 v1 uses PCI INTx through `interrupt-map` to GICv3 SPIs; an SPI shared by functions of different groups merges those groups, and level-triggered sources stay masked at the distributor until the driver acknowledges. MSI-X tables are kernel-owned: never mapped to a driver (Root 3, whose `msix_lo`/`msix_hi` is the page hull of the table and PBA within the mapped BAR, empty when they live in another BAR) and programmed only by the kernel's `irq_register`. An interrupt storm (more than `IRQ_STORM_PER_MS` per millisecond) masks the source and quarantines the group.

### 7.3 IOMMU Programming, DMA Lifecycle & Revocation

- **Attach gating**: a unit is used only with a 4 KiB translation granule, at least 48-bit input addresses, coherent table walks (`ECAP.C`, `IDR0.COHACC`) or explicit cache maintenance of the tables, complete requester coverage, and an acknowledged enable (`GSTS` bits; `CR0ACK`).
- **Intel VT-d** (legacy translation): requires `CAP.SAGAW` with 4-level tables, `ECAP.QI` and `ECAP.IR`; one domain ID per isolation group; context entries with translation type "untranslated only" (no ATS). After any change, in order: context-cache invalidation; domain-selective IOTLB invalidation with the drain-read and drain-write bits when `CAP.DRD`/`CAP.DWD` advertise them; interrupt-entry-cache invalidation after any IRTE change; each followed by an invalidation-wait descriptor whose status write is polled with a deadline. Fault recording registers and the fault interrupt quarantine the faulting group; an invalidation timeout fails closed (Section 7.7).
- **Arm SMMUv3**: requires `IDR0.S2P` (stage 2); `GBPA.ABORT` is set before `CR0.SMMUEN`; a linear stream table when `2^SIDSIZE` entries fit in 64 KiB, otherwise a two-level table; stage-2 stream table entries with one VMID per group and a 4 KiB granule; configuration changes use `CMD_CFGI_STE`, translation changes `CMD_TLBI_S2_IPA` or `CMD_TLBI_S12_VMALL`, each followed by `CMD_SYNC` polled with a deadline; `CR0ACK` is checked after every enable change; the event queue and `GERROR` quarantine the faulting group or fail closed.
- **Kernel services** (five new Tier-2 service names in `lib/os_sys.aln`, through the shared append window; `ERR_NOSYS` on drivers without them): `dev_mmio_map` (Root 3), `dev_dma_map` (Root 5), `dev_dma_unmap`, `dev_dma_lend` (DMA-only lending of kernel I/O buffers: mapped in the device's IOMMU domain, never in the driver's CPU address space), `dev_reset`. Interrupts reuse the Layer-0 syscalls: an `IRQ` grant mints one `irq` object per vector, and `irq_register`/`irq_ack` apply Root 4. The existing `dma_alloc_pinned` allocates driver-private pinned frames (`frame_kind 0`) charged to the domain; it refuses a frozen `(dom, gen)`, and its frames are mapped only through `dev_dma_map`.
- **Frame reuse belongs to the kernel**: a driver's unmap request, or a lender's request to return a lent buffer, only clears the entry and starts invalidation; a driver's report that the device stopped using the IOVA is never trusted. A frame or IOVA is reused only after one of two barriers:
  - **Invalidation barrier**: an invalidation whose completion drains every earlier translated transaction. On VT-d that is IOTLB invalidation with `CAP.DRD`/`CAP.DWD` advertised and the drain bits set, then the wait descriptor. On SMMUv3 it is TLB invalidation completed by `CMD_SYNC`, on implementations qualified for that completion property.
  - **Device barrier** (PCIe), all of:
    1. Bus-Master-Enable cleared.
    2. A non-posted configuration read of each function's Device Status completes. Relaxed Ordering and ID-Based Ordering have been disabled in Device Control since attach, so under PCIe ordering that completion cannot pass any posted write the function issued earlier.
    3. `Transactions Pending` reads clear.
    4. The IOMMU entries abort, with their invalidation completed.

  A successful class or function reset alone never releases a frame. Platforms that can provide neither barrier, including non-PCIe DMA masters without an equivalent flush, refuse `dev_dma_lend` and repeated unmaps. Their drivers use a fixed set of driver-private frames mapped once and released only at platform reset, a bounded pin rather than a leak per I/O.
- **Installed authority dies with its capability**: every MMIO mapping, bound vector and IOVA mapping is registered under the capability slot `(slot_id, slot_epoch)` that authorized it.
  - **Installation**: Root 2 admits, the entry is published and registered, and then the installer re-checks the slot, ancestor, device and owner epochs; on a mismatch it removes what it published.
  - **Revocation** of the slot or an ancestor, a bump of its slot or device epoch, or lease expiry runs before the revoking call returns: first mark the lineage dead (epoch bump), then wait for in-flight installers, then sweep. The sweep unmaps the MMIO pages with a TLB shootdown, masks and unbinds the vectors and waits for in-flight handlers, and unmaps the IOVAs under the reuse rule above.
  - The kernel's lease timer fires at `lease_exp + 1` ms, matching Root 2's inclusive `now_ms <= lease_exp`.
  - Derivation never changes `dev_id` or widens an IOVA window, child vectors are a prefix of the parent's, and device caps never carry `ONESHOT` (Root 6).
- **Freeze**: `dev-dma-freeze(dom, gen)` sets `dma_frozen[dom, gen]` in `O(1)`; Root 5 then refuses every driver-private frame of that generation. In v1 it never needs to unmap anything (Section 4.3).
- **No isolating IOMMU**: an untrusted DMA-capable driver is refused (`H5`); such devices are unused or driven in-kernel under an explicit `AOSH1` grant without `UNTRUSTED`.

### 7.4 NVMe (`os_hal_nvme`, `blk_drv`)

- **Trust scope**: `blk_drv` controls its whole controller (Section 1.2); Root 7 checks every command it builds, but it is an honest-driver correctness check, not isolation from a compromised `blk_drv`, and only one AlienFS store per controller is supported.
- **Initialization**:
  - Require `CAP.MPSMIN = 0` (page sizes are encoded as `2^(12 + n)`, so `0` is 4 KiB; `CAP.MPSMAX >= 0` trivially) and the NVM command set in `CAP.CSS`.
  - Set `CC.EN = 0` and wait for `CSTS.RDY = 0`, with deadline `max(1, CAP.TO) x 500 ms`.
  - Program `AQA`, `ASQ`, `ACQ`; set `CC` (`CSS = NVM`, `MPS = 0` for 4 KiB, `IOSQES = 6`, `IOCQES = 4`); set `CC.EN = 1` and wait for `RDY = 1`.
  - Identify Controller and Namespace. The LBA format is the one `FLBAS` selects, with metadata size `0` (no metadata or protection information in v1).
  - Negotiate the I/O queue count with Set Features (Number of Queues) and queue depths `<= CAP.MQES + 1`; doorbell stride from `CAP.DSTRD`.
- **Data path**:
  - PRP lists only: PRP1 dword-aligned, PRP2 a page or list pointer, at most `MDTS` per transfer, and list pages inside the driver's DMA window.
  - Commands: `READ 0x02`, `WRITE 0x01` (FUA when requested), `FLUSH 0x00` when `VWC` reports a volatile write cache.
  - Completions are matched on `(queue epoch, SQ ID, CID)` and accepted only for an outstanding command with the expected phase tag and a sane SQ head pointer. Every controller reset retires all queues and starts a new queue epoch, so no completion crosses a reset. A CID is not reused until its completion has been consumed, and an unmatched completion quarantines the group.
  - `MDTS` is decoded as `2^MDTS` minimum pages (`0` means no limit, capped by the PRP list size), `AWUPF`/`NAWUPF` and `NABSPF` as zero-based LBA counts; any unsupported or inconsistent value selects `TWO-PHASE` and the smallest transfer.
  - The wire `NLB` is zero-based, so Root 7 checks `count = NLB + 1`. The Appendix C.5 fixtures assume 512-byte LBAs; on 4 KiB-LBA media eight LBAs need a PRP list.
- **`FsBackend` mapping**: `prog-unit` = LBA data size (512 B or 4 KiB); `erase-block-size = max(4096, 8 x LBA size)` so each superblock block keeps 8 slots; `usable-bytes` = partition size; `flush` = `FLUSH` and wait.
- **Erase evidence**: `ATOMIC-UNIT-WRITE` only when the power-fail atomic write unit covers one aligned erase block. The unit is `AWUPF + 1` LBAs, or `NAWUPF + 1` when `NSFEAT` bit 1 is set. When `NABSPF` is non-zero, the erase block must also lie inside one atomic boundary of `NABSPF + 1` LBAs offset by `NABO`; `NABSPF = 0` means no boundary constraint. Otherwise the AlienFS `TWO-PHASE` erase (`0x00`, `FLUSH`, `0xFF`, `FLUSH`) applies.
- **Errors**: controller fatal status (`CSTS.CFS`), timeouts and IOMMU faults quarantine the group; recovery is a controller reset and the teardown of Section 7.7, never a silent replay. v1 binds namespace 1.

### 7.5 USB xHCI, HID & the Input Broker (`os_hal_xhci`, `os_hal_hid`, `os_hal_inputd`)

- **Controller bring-up**:
  - Legacy hand-off through the `USBLEGSUP` extended capability: set OS-owned, wait for BIOS-owned to clear, disable the SMI enables in `USBLEGCTLSTS`.
  - Halt (`Run/Stop = 0`, wait `HCH = 1`), then `HCRST` (wait for `HCRST` and `CNR` to clear).
  - Configuration: page size from `PAGESIZE`; context size 32 or 64 bytes from `HCCPARAMS1.CSZ`; `MaxSlotsEn`; scratchpad buffers (count from `HCSPARAMS2`, page-aligned, array pointer in `DCBAA[0]`, all driver-private DMA).
  - Rings: a command ring and transfer rings (driver produces, cycle state toggled by each Link TRB) and an event ring segment table (driver consumes, accepting a TRB only when its cycle bit equals the consumer cycle state, which toggles at each wrap). Ring and dequeue pointers must stay inside their segments, and `ERDP` updates set `EHB`.
  - Interrupter 0 with moderation, then run.
- **Enumeration** (root-hub ports only):
  - Port reset: USB2 port reset, or USB3 warm reset when the link needs it.
  - Slot setup: `Enable Slot`, `Address Device` (`BSR = 0`), endpoint 0 max packet from `bMaxPacketSize0` (with `Evaluate Context` when it changes).
  - Bounded descriptor reads (`wTotalLength <= 4,096`, every `bLength` checked), then `SET_CONFIGURATION`, `SET_PROTOCOL (boot)` only for an interface whose subclass is boot (`1`), `SET_IDLE` (a stall is tolerated), and `Configure Endpoint` for the first boot interface.
  - TRB types: `Normal 1`, `Setup 2`, `Data 3`, `Status 4`, `Link 6`, `Enable Slot 9`, `Address Device 11`, `Configure Endpoint 12`, `Evaluate Context 13`, `Reset Endpoint 14`, `Set TR Dequeue Pointer 16`. Events: `Transfer 32`, `Command Completion 33`, `Port Status Change 34`.
  - Completion codes other than Success (and Short Packet on IN transfers) recover the endpoint with `Reset Endpoint` and `Set TR Dequeue Pointer`; a second failure within one second quarantines the group.
- **Reports**: 8-byte keyboard and 3-byte mouse boot reports; the transferred length is the requested length minus the event's residual. A shorter report is dropped (never padded with stale buffer bytes), and extra bytes are ignored. There is no report-descriptor parser in v1.
- **Input routing (Root 8, `H9`)**: `usb_drv` forwards reports over IPC to `inputd`, which attaches `(device_instance_id, attach_epoch, authorized)` to every event.
  - Events from unauthorized devices are dropped on every profile; device attach and detach are reported to the router or shell as separate notifications, not as input events.
  - Desktop profiles: every event goes only to the input router `dom=14`, which routes to applications through its own desktop capabilities (applications never see raw HID).
  - Other profiles: the secure attention sequence goes only to the shell (`dom=4`), and other events only to the focus holder.
  - Focus, leases and physical origin are wrapper inputs to Root 8, not facts it proves.
- **Keyboard authorization**:
  - A newly attached keyboard is unauthorized until `dom=14` sends `HidAuthorize{boot_id, device_instance_id, attach_epoch, consent_id}` over a kernel-held channel, after a decision made with an already-authorized keyboard (pointer clicks never authorize keyboards).
  - An authorization names one attach epoch, so a replug needs a new decision, and queued reports from an old epoch are dropped.
  - The keyboards present at boot are authorized only when the manifest constant `HID_BOOT_AUTHORIZE = 1` (single-user devices).
  - Boot HID does not attest physical identity, and these protections are only as strong as `usb_drv` itself (Section 1.2).

### 7.6 Arm64 Platform Core: GICv3, Generic Timer & PSCI

- **GICv3**:
  - Distributor: write `GICD_CTLR` with `ARE_NS` and `EnableGrp1NS`, then wait for `RWP` to clear. Implemented SPIs come from `GICD_TYPER.ITLinesNumber`; each SPI gets group, priority, trigger, enable and `GICD_IROUTER` affinity.
  - Redistributors: walk the frames, using the firmware-described stride when present (otherwise 128 KiB, or 256 KiB when `GICR_TYPER.VLPIS` is set), until the frame whose `GICR_TYPER` affinity matches the CPU's `MPIDR_EL1`, stopping at the `Last` bit. Clear `ProcessorSleep` in `GICR_WAKER` and wait for `ChildrenAsleep = 0`. SGI/PPI configuration is in the SGI frame, with `GICR_CTLR.RWP` waits.
  - CPU interface: `ICC_SRE_EL1.SRE = 1`, `ICC_PMR_EL1 = 0xF0`, `ICC_BPR1_EL1 = 0`, `ICC_CTLR_EL1.EOImode = 0` (a write to `ICC_EOIR1_EL1` drops priority and deactivates), `ICC_IGRPEN1_EL1 = 1`.
  - Acknowledge through `ICC_IAR1_EL1`. The special INTIDs `1020..1023` are never treated as device interrupts and are not EOIed.
- **Generic timer**: virtual timer PPI 11 (INTID `27`), `CNTFRQ_EL0` (or the DTB `clock-frequency` when firmware left it zero), `CNTVCT_EL0`, `CNTV_CVAL_EL0`/`CNTV_CTL_EL0`.
- **PSCI**:
  - Conduit `hvc` or `smc` from `/psci method`. `PSCI_VERSION 0x84000000` must report at least 1.0 to use `PSCI_FEATURES 0x8400000A`. Versions 0.2 to 0.x use only `CPU_OFF 0x84000002`, `CPU_ON 0xC4000003`, `AFFINITY_INFO 0xC4000004`, `SYSTEM_OFF 0x84000008` and `SYSTEM_RESET 0x84000009`. PSCI 0.1 is unsupported.
  - After `CPU_ON`, `SUCCESS` or `ON_PENDING (-5)` is followed by polling `AFFINITY_INFO` until the CPU is on (bounded). The kernel then waits, with a deadline, for the secondary's own entry acknowledgement (a per-CPU flag written from its entry path). A CPU that never acknowledges is marked failed and never scheduled.
  - `ALREADY_ON (-4)` is an error unless the kernel already knows that CPU's entry state. `NOT_SUPPORTED (-1)`, `INVALID_PARAMS (-2)`, `DENIED (-3)` and `INTERNAL_FAILURE (-6)` map to `ERR_DEV_FAULT` with the code in the detail.
- System-register access, `hvc`/`smc` and cache maintenance need the `D4a` intrinsics; until they land these paths stay in the freestanding assembly glue of the AArch64 boot track and the pure layer-2 logic is verified against models.

### 7.7 Driver Crash, Teardown & Respawn

1. **Latch** (any context, lock-free): the first detector moves the isolation group `RUNNING -> QUARANTINING` (Section 4.3), masks the group's vectors at lock-free mask points (MSI-X vector control in the kernel-owned table, GIC `ICENABLER`), stops admitting submissions and queues the teardown worker. The supervisor then stops the driver domain.
2. **Fence** (teardown worker, no rank 1 to 9 lock):
   - Clear the present bit of the group's interrupt remapping entries with an interrupt-entry-cache invalidation, and wait for in-flight handlers of those vectors to finish.
   - Revoke the driver's MMIO, IRQ and IPC capabilities and unmap its MMIO mappings with a TLB shootdown.
   - Clear Bus-Master-Enable on every function of the group and wait (at most 100 ms) for `Transactions Pending` to clear.
   - Set the group's context or stream table entries to abort and invalidate (context cache or `CMD_CFGI_STE`, then the IOTLB with drain bits where advertised, then the completion wait).
   - Aborting translation before the device reset means a device that ignores Bus-Master-Enable still cannot reach memory.
3. **Quiesce the device**: the class reset (NVMe `CC.EN = 0` and wait `RDY = 0`; xHCI halt and `HCRST`; virtio device status `0`, polled until it reads `0`), each with its deadline, then a function-level reset of the fenced reset domain if the class reset times out.
4. **Reclaim**: only after steps 2 and 3 complete and a reuse barrier of Section 7.3 holds is any frame released.
   - Driver-private frames are zeroed and freed.
   - Lent kernel I/O buffers are handed back to their lender with a `fenced` acknowledgement; the lender (AlienFS store or network broker) scrubs and reuses them only after retiring its own holders of the old generation.
   - If any step times out, or no barrier is available, the frames stay pinned and are never reused (their lenders get a `lost` signal), and the group stays fenced until platform reset: a bounded leak, never a use-after-free by DMA.
   - A driver domain's device grants all lie in one isolation group (validator `V4c`), so stopping the domain fences exactly that group.
5. **Respawn**: the supervisor restarts the driver at `gen + 1`; the kernel installs a fresh IOMMU domain and re-enables bus mastering only after the new context exists. Requests delivered to the old instance complete as `DevErrIndeterminate`; requests never delivered complete as `DevErrClean`.
- **Networking alignment**: steps 1-3 are the hardware realization of networking Section 7.2 steps 2-5 (mask interrupts, clear Bus-Master-Enable, abort the IOMMU context, synchronize the IOTLB); networking keeps its own interface latch (its step 1) and connection aborts (its step 6), and its page reclaim (its step 7) is step 4 here. The HAL's driver watchdog (500 ms heartbeat period plus the row's grace, Section 5.4) is the missed-heartbeat trigger.
- **Crash custody**: `ALIEN-OS-API` Section 6.4 moves a crashing domain's frames to kernel custody at `domain_begin_crash`; frames pinned for DMA are excluded from that custody transfer until step 4 completes, on every terminal path (crash, `domain_fail`, failed recovery) (kernel requirement `D4h`).

### 7.8 NIC Drivers & `LinkBackend`

- **Ownership**: NIC device drivers (`os_net_virtio` first) belong to the networking design; HW-HAL supplies the `LinkBackend` interface record in `os_hal_core`, the device capabilities and services, the driver watchdog and the teardown of Section 7.7.
- **`LinkBackend`** (`{tx-frame, rx-frame, link-state, mac}`, networking Section 6.6):
  - `tx-frame(ifc_epoch, buf_id, gen, len)` returns a `DevOutcome`.
  - `rx-frame()` yields completions `(ifc_epoch, buf_id, gen, len)`, so the broker can reject a completion from an earlier posting of the same buffer (networking `K12`).
  - `link-state()` returns `(up, speed_mbps)`; `mac()` returns 6 bytes.
  - v1 carries Ethernet II frames only; raw-IP links such as SLIP over `os_hal_uart` are deferred.
- **`nic_drv`** (`dom=46`, `untrusted = 1`, zero NetCaps, no AlienFS capability, validators `V4`/`V4b`):
  - It holds MMIO, IRQ and DMA grants for its device.
  - Its descriptor rings are driver-private pinned frames (`frame_kind 0`). Packet buffers are the in-kernel network broker's I/O buffers, allocated by the kernel with `dma_alloc_pinned` (networking Section 7.1) and lent DMA-only with `dev_dma_lend` (`frame_kind 2`), never mapped into `nic_drv`'s CPU address space.
  - Networking's statement that the driver can read TX buffers still holds in effect, because the device can copy them into driver-visible memory; the trust statement of Section 1.2 is unchanged.
  - On teardown, buffers return to the broker with the `fenced` or `lost` acknowledgement of Section 7.7. The broker owns their release: it marks a buffer `FREE`, scrubs it or reposts it only after its own generation retirement and connection aborts.
  - The broker copies every received frame into broker-private memory before parsing it (networking `K12`), so no application frame is ever device-mapped. Non-coherent platforms run `dma-sync-for-cpu` (the `DmaSync` bus operation of Section 3.3) before the copy.
- **Platform requirements**: virtio devices negotiate `VIRTIO_F_ACCESS_PLATFORM` so their DMA is translated by the IOMMU; ATS stays disabled (`NO-ATS`); without an isolating IOMMU the frame driver links into the kernel image (`T1`), as networking Section 7.4 states. The demo profiles of Appendix C.1 carry no `nic_drv` rows.

---

## 8. `T3-Wasm` Host Bridges

`examples/alien_os/web_hal_bridge.mjs` binds the same broker cores to the browser: `performance.now()` (converted to integer microseconds) for the monotonic clock and `Date.now()` as the `HOST-TRUSTED` wall source, with coarse pages for untrusted tabs (host-relative timing, outside HW-HAL confinement); `crypto.getRandomValues` as the `HOST-CSPRNG` source feeding the crypto-owned DRBG; worker heartbeats with `Worker.terminate()` as the watchdog action; page-lifecycle hooks for power. Every integer crossing the bridge passes the safe-integer check of Section 2. There is no device, bus or DMA access on `T3-Wasm`.

---

## 9. Error Codes & End-to-End Flagship Flows

### 9.1 Error Code Extensions

`ERR_DEV_FAULT` and `ERR_DEV_TIMEOUT` are appended to `err-codes` in `lib/os_sys.aln` and documented in `docs/ALIEN-OS-API.md` Section 3.2 through the shared append window (Section 12), with no change to existing codes.

### 9.2 Flagship Flows

1. **AlienPic saves a photo on a `T3-HW` NVMe disk**: `alien-pic` (`dom=6`, no device grants) calls `fs-create`; the in-kernel AlienFS store lends its block buffers DMA-only to `blk_drv` (`frame_kind 2`); `blk_drv` issues `WRITE`s checked by Root 7 and the store's `FLUSH`; the dual-mirror `AOSB` publication completes with readback. If `blk_drv` crashes mid-write, Section 7.7 returns `DevErrIndeterminate`, AlienFS treats it as an issued failure, and the respawned driver serves recovery.
2. **AlienPic reads its logs, then a sensitive object**: when a read raises `dom_hwm_cls` to `2`, the kernel sets `dma_frozen` for `alien-pic`'s generation before returning the bytes; `alien-pic` holds no DMA capability and no device frame, so no device can move those bytes.
3. **Embedded `T1-Enc` NOR board loses power** (single-cut traces against the AlienFS v42 mount table from a clean pair, with `N` the last acknowledged superblock; Section 6.2's refinement claim covers every other cut point):
   - *During a normal publication's first mirror program into block 0*: the last `PROG(0, ...)` covers only that slot; it reads `TORN`, every later slot of block 0 is `BLANK`, block 1 holds `VALID(N)`: Row 2 selects `N`.
   - *After block 0's `VALID(N + 1)` verified but before `PROG(1, ...)`*: block 0 ends with `VALID(N + 1)` and `BLANK` slots, block 1 with `VALID(N)`: Row 3 repairs block 1.
   - *After rollover Step 3 (`VALID(N + 1)` in slot 0 of the freshly erased X) but before Step 4*: X's later slots are `BLANK` because no `PROG` covered them: Row 3 repairs Y.
   - *During rollover Step 2 (erase of X)*: `INTENT(X)` without `DONE`; `promote-rw` completes the erase before AlienFS writes, X reads all `BLANK`, Y pins `VALID(N)`: Row 3.
   - *After `PROG(0, ...)` is durable but before any data frame*: the slot reads uncertified, so `TORN`, as after a silicon cut just after the first programmed bit: Row 2 selects `N`.
   - *During rollover Step 4 (erase of Y)*: `INTENT(Y)` without `DONE`; the `open-ro` view shows Y erased and X pinning `VALID(N + 1)`: Row 3.
   - *During a log program*: the dirty range lies inside that program's `PROG` extents; AlienFS compacts into `FRESH` blocks.
   These traces assume `D2` ratifies `JOURNALED-ATOMIC` and that AlienFS classifies `range-maybe-torn` slots as `TORN` or uses a tear-detecting encoding (Section 6.2); before that the board mounts read-only. A slot that completed just before the cut is flagged too. At the first mirror this gives Row 2 (`N + 1` was never acknowledged); at the second mirror, Row 3 keeps the acknowledged `N + 1` from block 0.
4. **A browser tab tries hardware access**: a dynamic untrusted tab (`dom >= 2^20`) holds only its template time and RNG caps and no device capability, so every `dev_mmio_map`, `irq_register` or `dev_dma_map` fails `ERR_RIGHTS` before any root runs.
5. **TLS needs the time** (available once networking's `TlsSansIoPort` and `D5` land): native TLS validates a CA certificate with Root 14 against the `timed` interval after an authenticated Roughtime sample; before that sample exists only pinned-key connections succeed.

---

## 10. Design Targets (Provisional Until Measured)

All targets are design targets until measured and committed in `bench/alien_os/alienhal_results.json` (with mobile-friendly Light/Dark SVGs) by Track `ahal-7`. Comparisons use C `-O3` twins of the same leaves and transducers, as the existing Layer-0 benchmarks do; unavailable hardware legs are `[SKIP]`.

- **Policy roots** (native x86-64 `-O2`): Root 5 `< 60 ns` p50; Roots 14 and 24 `< 15 ns`; Wasm32 `< 2 us`.
- **`TimePage` read** (seqlock, no IPC): `< 25 ns` native p50.
- **NVMe 4 KiB QD1 through `blk_drv`** (hardware leg): driver CPU cost per command `<= 1.0x` the C twin; end-to-end latency overhead over the device's raw latency reported, not targeted.
- **FDT parse of a 64 KiB DTB**: at least as fast as the C twin; ACPI table walk `< 50 us` for a typical server table set.
- **Flash journal**: two records per erase and one per touched block per `write-slice`; a writable mount of the 8 MiB NOR demo with no pending erase `< 0.5 s` (two segment erases plus replay, no data scan); each recovered pending erase adds one block erase; measured write amplification and peak replay RAM are reported.
- **Footprint** (native): `T0` HAL `<= 24 KiB` of `.text` and `<= 8 KiB` of `.rodata` + `.data` + `.bss`, worst-case stack `<= 4 KiB`; `T1` adds `<= 48 KiB` of `.text` and `<= 16 KiB` of data; `0 B` PCI/ACPI/IOMMU/USB/NVMe/crypto/UI in `T0`/`T1`, enforced by the linked-delta gate.

---

## 11. Verification Matrix

1. **Formal (`make verify-alienhal`, track `ahal-1`)**: `OsDevAccessExtracted` (byte-exact re-extraction of Appendix D's 28 roots), `OsDevAccessSafety` (`H1..H27`), `OsDevAccessObligations` (statement types and the Appendix C.7 witnesses `by decide`) and `AlienOsDevCert` (byte-exact `AOSH1` digests and manifest theorems), registered in `bench/verify/run_verify.aln`. Negative mutations (weakening a theorem, allowing an unremapped untrusted MSI, certifying a unit below `cert_from`, accepting a downgrade) must fail the gate. Validated for this revision (Section 1.3): Appendix D compiles under `--caps none --strict-types`; all 91 witness tuples hold; 112,000 mutation checks (implication checks, exact checks where a theorem is an iff, accepting cases for every root) and 105,712 exhaustive small-domain checks of Roots 8-11 and 24-26 found zero violations; `build/alien-lean` extracts all 28 roots with `_typed` companions; Lean 4.36.0 typechecks the extraction with `0 sorry`. The theorem files themselves are delivered by `ahal-1`.
2. **Adversarial access suite (`tests/run_os_dev_access_test.aln`)**: runtime parity of every root with its statement over random and boundary inputs, argument-swap mutations, `ACC_MAX_ID` edges, parity of Root 1 with `os-acc-chain-alive` (`[SKIP]` until `os_access` lands), JS safe-integer checks.
3. **Flash and `FsBackend` suite (`tests/run_alienhal_flash_test.aln`)**:
   - **Cut model (the qualified tear relation)**: chip models (`os_hal_sim_flash`) for non-ECC SPI-NOR and SPI-NAND in which an interrupted program clears an arbitrary subset of the targeted bits and may leave cells marginal (reading erased now, unstable later), an interrupted erase sets an arbitrary subset of the block's bits and leaves cells marginal, and status reads and readbacks can be lost. Relative to the intended content, every error turns a `0` into a `1`; parts are qualified against this relation. Cuts are injected at every bus byte boundary, inside every chip-select frame, during every autonomous program and erase, and between every journal append and its readback.
   - **Repeated cuts**: cut sequences of length up to 3 across recovery, rotation and the AlienFS repair writes. This is bounded checking; a restart-closure argument for the journal is part of `ahal-2`'s proof obligations.
   - **Decay**: single-copy loss of any verified record, including the final one, and loss of the newest snapshot during and after reclamation (accepted or `ERR_CORRUPT`, never a silent rollback).
   - **A reference AlienFS superblock/log model** (v42 Rows 1-4, rollover Steps 1-4, `AOSK` updates, log append and compaction) drives multi-command workloads; after every cut sequence the suite asserts:
     - `E0`..`E5`;
     - that the model's exact attempt record never shows a certified attempted unit;
     - that the HAL's presentation is no more blank than silicon's for every unit, and lies inside durable reservations where it is less blank;
     - that the AlienFS row reached equals the reference model's row for some silicon cut instant, given the admitted prestate;
     - that no acknowledged commit is lost.

     Availability is asserted only for single-cut honest media.
   - Fixtures: `0xFF` data across program pages (NOR) and full `0xFF` pages (NAND); double-program and in-place-retry negatives; duplicate and skipped `seq`; torn `ROTATE`; a durable `ROTATE` whose readback fails, then a cut after appends to the retry segment; a torn attempt in boot `k` that reads valid in boot `k + 2` after a reclamation cut in boot `k + 1` (erased before the next snapshot, so no tie); equal first `seq` and a valid record above the journal (both `ERR_CORRUPT`); an interrupted `FORMAT` at every step; `P_FAIL`, `BAD`, `INTENT`, cut, then recovery onto a spare; no committed segment; a cut in the second block of a two-block `write-slice`; the Round-1 tear-alias pair (`INTENT(9, 0)` torn into `INTENT(9, 457)`, valid under CRC alone, rejected by the zero count); Reviewer A's torn `AOSB` slot aliasing an unissued `sb_seq` (flagged `range-maybe-torn`); partial erases of an old segment header; NAND program and erase failures with `BAD` and remap at the next erase; a cut between `P_FAIL` and `BAD`; snapshot sizing refusal; the `open-ro` virtual view and a stale-epoch `promote-rw`.
4. **Bus, platform and driver suites** (`tests/run_alienhal_bus_test.aln`, `tests/run_alienhal_platform_test.aln`, `tests/run_alienhal_drivers_test.aln`): every transducer against its model (`os_hal_sim_bus`, `os_hal_sim_plat`, `os_hal_sim_dev`); fuzzed DTB, ACPI tables, USB descriptors and NVMe completions (bounded, `ERR_CORRUPT`, no crash); isolation groups over synthetic topologies including disabled ACS controls and RID aliases; interrupt-storm quarantine; teardown ordering (no frame reclaimed before its group is fenced, reset and invalidated; timeouts leave frames pinned); a device write translated before an invalidation and delivered after it, including after a successful class reset, never lands in a reused frame; an installer paused between admission and publication across a revoke, for each authority type; revoke and lease expiry remove mappings, vectors and IOVAs before returning; RMRR identity entries removed after hand-off; MSI-X pages never mapped.
5. **Broker suite (`tests/run_alienhal_brokers_test.aln`)**: time downgrade, conflict, quorum with a faulty overlapping source and with missing replies (`r < f + 1`, no update), duplicate replies from one operator, serial floor updates and reboots against the persisted anchor, floor reset, advance-then-merge, Roughtime delegation, Merkle-path and dialect negatives, `TimePage` seqlock under concurrent updates, writer death and holdover expiry; RNG start-up and continuous test trips, one-use samples, independence classes, restore-generation change between generate and deliver; watchdog stale, duplicate and old-generation heartbeats, zombie-pet and trial negatives (trial armed on every boot, forged `GOOD` without a health token), a device-group quarantine that must not stop pets; power admission races, consent expiry, minter restart and a display epoch change, queued input reports across detach, focus change and display restart, and quiesce timeouts.
6. **Root-of-trust suite (`tests/run_alienhal_rot_test.aln`)**: separate TPM CRB and TIS models with every timeout and out-of-window buffers, OTP counter and slot burns interrupted at every bit (anchor selection falls back to the previous valid row), program-lock and UDS-lock stickiness, an unlocked Stage-1 hand-off refused; sensor permits (expired, stale `power_epoch`, wrong session, torn page read, revocation during a capture) refuse power-on, capture and delivery.
7. **Validator negatives**: a mint vector for each rule, including wire version `1`, PIO or ADMIN rows for non-kernel domains, static rows for dynamic domains, DMA windows inside `0xFEE00000..0xFEEFFFFF`, grants spanning two isolation groups, overlapping journal and store extents, and an `AOSH1` digest not matching the signed release.
8. **Modularity (`tests/run_os_hal_modularity_test.aln`)**: the closures of Section 3.1 as source imports and as linked bytes, negative imports, linked deltas, and the zero-crypto-edit check.
9. **Integration (`tests/run_alienhal_integration_test.aln`)**: Typed Alien-S leaves under `alien-ir-verify --strict-unpriv` (unprivileged) and the privileged AIR verifier (kernel) on x86-64 and AArch64; live `/dev/kvm` legs once the AlienOS VMMs expose the needed devices; optional full-system emulator legs (x86-64 with VT-d, NVMe and xHCI; AArch64 `virt` with GICv3, SMMUv3 and PL011) selected through `ALIEN_QEMU_SYSTEM_X64` and `ALIEN_QEMU_SYSTEM_A64`, each `[SKIP]` when unset.

Every runner is an executable `#!/usr/bin/env alien-run` script registered in a `make test-os-hal` target (shared append window), passes `make check-test-hygiene`, and takes future regressions into these family suites rather than per-round files.

---

## 12. Dependencies & Cross-Spec Coordination

- **`D1` AlienFS `afs-1` (blocking)**: `lib/os_access.aln` (`DomainState`, chain encoding), `ERR_CORRUPT`, a `timed`-owned floor object, and one domain registry agreed by AlienFS, the shell, boot/package, networking and HW-HAL. The registry covers `1..13`; the shell's `14..17` with `15` retired (boot/package currently reserves `17..31`); HAL `32..47`; reserved `48..63`; installed applications `64..2^20 - 1`; and dynamic `>= 2^20`. `ahal-1` does not freeze its demo rows before that table is agreed.
- **`D2` AlienFS `afs-2` (`FsBackend` freeze)**: (a) the `not-issued`/issued token spelling; (b) `write-key-block` semantics (Section 6.5 rule 7); (c) ratification of `JOURNALED-ATOMIC` for raw NOR and NAND; (d) replacing `ERR_INVAL` with a registry code; (e) an `fs-quiesce` entry point; (f) the `open-ro`/`promote-rw` mount protocol, with promotion only after the AlienFS read-only replay (`AOSB` row selection, `AOSK` authentication, log reconciliation) decides to write and never in a zero-write state; (g) `media-retains-erased-data` and `erase-completed`; (h) cleaning a mirror's trailing `TORN` suffix (the rollover Step 1 sync) before the next normal publication, since a torn first-mirror write from such a Row 2 state reaches Row 4(b) on any backend, with a restart rule when a cut consumes the last reserved slot; (i) classifying slots that overlap `range-maybe-torn` as `TORN`, or giving `AOSB`, `AOSK` and log records a tear-detecting encoding (a CRC32C-only record can be torn into a different valid record); (j) the `open-ro` token and the `promote-rw` evidence list.
- **`D3` Networking v3.0** (adopted there): secure-time contract (its Sections 6.1/6.3), `LinkBackend` (Section 6.6; raw-IP links deferred), NIC data path and teardown order (Sections 7.1-7.2, matched by Sections 7.7-7.8 here), `net-quiesce`/`net-resume` (Section 7.5), `nic_drv = 46`, HW-HAL locks as rank 10. Requested, blocking for `ahal-4b`:
  - a `K5` carve-out for the AlienFS rank-9 storage path and for the bounded rank-10 waits of Section 4.3;
  - `(ifc_epoch, buf_id, gen, len)` completions in `LinkBackend`, and the `fenced`/`lost` hand-back of lent buffers (Sections 7.7-7.8);
  - an `AOSN1` service row for `timed` (`dom=33`, UDP to its configured time servers only). The networking validator currently limits domain rows to `1..13`.
- **`D4` Compiler, OS and VMM tracks** (no HW-HAL edits to `src/` or kernel cores):
  - `D4a` Typed Alien-S privileged and ISA intrinsics: 8-bit and 16-bit checked MMIO accessors; x86-64 port I/O (8/16/32-bit), `rdmsr`/`wrmsr`, `cpuid`, `rdtsc`, `rdrand`/`rdseed` with the carry flag, `hlt`; AArch64 `mrs`/`msr` over an allowlist (`CNTVCT_EL0`, `CNTFRQ_EL0`, `CNTV_*`, `ICC_*_EL1`, `MPIDR_EL1`, `ID_AA64ISAR0_EL1`, `RNDR`, `RNDRRS`), `hvc #0`/`smc #0`, `wfi`, cache maintenance by VA, `dsb`/`isb`.
  - `D4b` S2 atomic slice operations for the `TimePage` seqlock and rings; `D4c` the `attrs (isr)` calling convention; `D4d` freestanding `x86_64-none`/`aarch64-none` targets and the AArch64 boot image.
  - `D4e` the AlienOS PAL for Ring-3 Alien drivers, including kernel-validated MMIO mapping handles callable from high-level Alien.
  - `D4f` per-domain disabling of direct counter access (`CR4.TSD` on context switch, `CNTKCTL_EL1`).
  - `D4g` a VMM-provided 128-bit, clone-unique, randomly chosen restore generation readable by the guest at any time (read-only MMIO register or shared page), rewritten on every warm reset or snapshot restore, plus a resume barrier: on restore the generation change reaches the kernel before any guest thread runs, and the generation is readable atomically (Section 5.3).
  - `D4h` kernel crash custody that excludes DMA-pinned frames until teardown completes, on every terminal path including `domain_fail` and failed recovery (Section 7.7).
  - `D4i` kernel changes owned by the OS core track: the five `dev_*` services, Root 4 inside `irq_register`, the role-exclusivity refusals in spawn, respawn and `cap_derive` (`V4`/`V4b`), the frozen-generation refusal in `dma_alloc_pinned`, the frame-reuse barriers and installed-authority registry of Section 7.3, role binding at domain creation (a role change needs a fresh generation with an empty capability inventory), the lease timer, and, listed so it has an owner, the AlienFS v42 freeze rule's denial of legacy `os_vfs` ramfs writes and of generic IPC or loopback deliveries that would change a frozen domain's provenance.
- **`D5` Crypto owners**: a DRBG module (SP 800-90A construction of their choice) with instantiate/reseed/generate/zeroize, the AlienOS binding of `sys-random-bytes`, and for NTS AES-SIV-CMAC-256 (RFC 5297, the RFC 8915 mandatory AEAD) plus the TLS 1.3 exporter; confirmation of the health-test ownership split (Section 5.3). Roughtime needs nothing new.
- **`D6` Desktop shell** (adopted there): input router and consent manager `dom=14`; consent caps bound to arguments, minter generation and expiry (Root 28); `HidAuthorize` with the attach epoch; the media broker `dom=16` and its sensor interface; and the `AOSCP1` capture-permit page, renewed only from live presentation reports (its prerequisite `P6`).
- **`D7` Boot/package/keystore** (v1.2, aligned):
  - Its SPINE-9(d) arms the trial watchdog on every boot (Section 5.4).
  - The expected `AOSH1` digest is bound in its signed release record (`AOSU1.aosh1`, after `aosd1`; boot event 12). The kernel checks the computed digest against it before minting any device capability or enabling device DMA, and on a mismatch does neither.
  - Requested: register the magics `AOSH1`, `AOSJ`, `AOST` and `AOCP` in its magic registry.
  - Gap resolutions: boot control (`AOSC`) is written by Stage 1 through the board's qualified pre-boot storage service, else the board boots in a restricted mode with no update arming (a qualified raw-flash `BOOT-STAGE1` write path stays open); without RPMB, TPM 2.0 is the only hardware keystore backend in v1.
  - It is the consumer of `ahal-8`: keystore backend calls over `os_hal_tpm`/`os_hal_otp` (counters including `OWNER-SVN`, anchor slots, program lock, the Stage-1 UDS transaction), trial-boot watchdog hooks and `BOOT-STAGE1`. `ahal-8` publishes its API before `bpk-3` starts.
- **Shared append window (SSAW)**: `lib/os_sys.aln` (two error codes, five service names), `docs/ALIEN-OS-API.md` Section 3.2, `bench/verify/run_verify.aln`, `Makefile` (`verify-alienhal`, `test-os-hal`), `docs/cli-and-tooling.md`, `docs/README.md`, `examples/alien_os/hal/build_hal.aln` (each track appends its emitter shard) and `tests/run_os_hal_modularity_test.aln` (each track appends the closure rows of its modules) are shared. HW-HAL edits there are append-only hunks, one commit per track, rebased after the AlienFS (`afs-1`) and networking (`anet-1`) hunks, never rewriting another track's lines; they are listed per track below but are not exclusive ownership.

---

## 13. Partitioned Tracks (Disjoint File Ownership)

| Track | Deps | Owned Files |
| :--- | :--- | :--- |
| **`ahal-1-proven-dev-lean`** | `D1` | `lib/os_dev_access.aln`, `lib/os_dev_profiles.aln`, `lib/os_dev_cert.aln`, `lib/os_dev.aln`, `bench/verify/os/{OsDevAccessExtracted,OsDevAccessSafety,OsDevAccessObligations,AlienOsDevCert}.lean`, `tests/run_os_dev_access_test.aln` |
| **`ahal-2-flash-journal`** *(API and golden-vector freeze)* | `ahal-1`, `D2` | `lib/os_hal_leaf.aln`, `lib/os_hal_core.aln`, `lib/os_hal_flash.aln`, `lib/os_hal_sim_flash.aln`, `tests/run_alienhal_flash_test.aln` |
| **`ahal-3-embedded-bus`** | `ahal-2`, `D4a`, `D4d` | `lib/os_hal_{uart,spi,i2c,gpio,dma,spinor,spinand}.aln`, `lib/os_hal_sim_bus.aln`, `examples/alien_os/hal/{hal_emit_bus,build_hal}.aln`, `examples/alien_os/hal/README.md`, `tests/run_alienhal_bus_test.aln`, `tests/run_os_hal_modularity_test.aln` |
| **`ahal-4a-time-power`** | `ahal-1`, `ahal-2`, `D4b`, `D4f` | `lib/os_time.aln`, `lib/os_power.aln`, `tests/run_alienhal_brokers_test.aln` |
| **`ahal-4b-auth-rng`** | `ahal-4a`, `D3`, `D4g`, `D5`, `D6` | `lib/os_time_auth.aln`, `lib/os_rng.aln`, `examples/alien_os/web_hal_bridge.mjs` |
| **`ahal-5-platform-iommu`** | `ahal-2`, `D4a`, `D4d`, `D4i` | `lib/os_hal_{fdt,acpi,pci,iommu,gic,psci}.aln`, `lib/os_hal_sim_plat.aln`, `examples/alien_os/hal/hal_emit_plat.aln`, `tests/run_alienhal_platform_test.aln` |
| **`ahal-6-ring3-drivers`** | `ahal-5`, `D4b`, `D4c`, `D4e`, `D4h`, `D4i`, `D6` | `lib/os_hal_{nvme,xhci,hid,sensor,inputd}.aln`, `lib/os_hal_sim_dev.aln`, `examples/alien_os/hal/hal_emit_drv.aln`, `tests/run_alienhal_drivers_test.aln`, `tests/run_alienhal_integration_test.aln` |
| **`ahal-7-bench`** | `ahal-2`, `ahal-3`, `ahal-4a`, `ahal-4b`, `ahal-5`, `ahal-6`, `ahal-8` | `bench/alien_os/alienhal_bench.aln`, `bench/alien_os/alienhal_results.json`, responsive benchmark SVGs |
| **`ahal-8-rot`** *(API published before `bpk-3`)* | `ahal-2`, `D4a`, `D4d` | `lib/os_hal_tpm.aln`, `lib/os_hal_otp.aln`, `tests/run_alienhal_rot_test.aln` |

---

## Appendix A: Normative Structs & Field Ranges

```lisp
;; Device capability slot (kernel CapTable; slot-id never reused).
(struct DevCapRecord
  (slot-id i64) (cap-kind i64) (parent-slot-id i64) (parent-slot-epoch i64) (depth i64)
  (boot-id i64) (owner-dom i64) (owner-gen i64) (dev-id i64) (dev-epoch i64) (slot-epoch i64)
  (dev-class i64) (op-mask i64) (flags i64) (win-index i64) (win-off i64) (win-len i64)
  (irq-count i64) (iova-lo i64) (iova-hi i64) (lease-exp i64) (active bool))

;; Installed authority registered under the slot that authorized it (Section 7.3).
(struct DevInstalled
  (slot-id i64) (slot-epoch i64)
  (kind i64)                       ;; 0 MMIO mapping, 1 bound vector, 2 IOVA mapping
  (base i64) (len i64))

;; Boot policy rows (os_dev_profiles), encoded into AOSH1 (Appendix B.1).
(struct DevGrantSpec
  (dom-id i64) (grant-id i64) (untrusted bool) (cap-kind i64) (dev-class i64)
  (match-kind i64)                 ;; 0 PCI-CLASS, 1 PCI-ID, 2 DT-COMPAT, 3 ACPI-HID, 4 STATIC
  (match-str str) (match-a i64) (match-b i64)   ;; PCI: match-a class code or vendor<<16|device,
                                                ;; match-b 2^32 | seg<<16 | bus<<8 | dev<<3 | fn
  (op-mask i64) (win-index i64) (win-off i64) (win-len i64)
  (irq-count i64) (iova-lo i64) (iova-hi i64) (flags i64))
(struct BrokerGrantSpec
  (dom-id i64)                     ;; 0 = template for dynamic untrusted domains
  (broker i64)                     ;; 1 TIME, 2 RNG, 3 INPUT, 4 POWER
  (op-mask i64) (flags i64) (quota i64))
(struct TimeSourceSpec
  (src-id i64) (kind i64)          ;; 1 RTC, 2 NTS, 3 ROUGHTIME, 4 HOST-CLOCK, 5 BUILD-FLOOR
  (quality-cap i64) (operator i64)  ;; operator: independent operator ID (0 = none); one reply per operator
  (max-drift-ppm i64) (host str) (port i64)
  (dialect i64)                    ;; Roughtime VER value sent and required; 0 for other kinds
  (pubkey str))
(struct EntropySourceSpec
  (src-id i64) (kind i64) (indep-class i64) (credit-milli i64)
  (rct-cutoff i64) (apt-cutoff i64) (apt-window i64))
(struct WdtClientSpec
  (dom-id i64) (period-ms i64) (grace-ms i64) (critical bool) (action i64))
(struct StorePartSpec
  (part-id i64) (dom-id i64) (grant-id i64) (nsid i64) (media-id str)
  (offset i64) (size i64) (erase-blk i64) (prog-unit i64) (ppage i64)
  (evidence i64)                   ;; 0 NONE, 1 SILICON-ATOMIC, 2 JOURNALED-ATOMIC, 3 TWO-PHASE,
                                   ;; 4 ATOMIC-UNIT-WRITE, 5 V42-INVALIDATE
  (role i64)                       ;; 1 ALIENFS-STORE, 2 BOOT-IMAGE, 3 HAL-RESERVED
  (wp-lo i64) (wp-hi i64))
(struct PlatConstSpec (key i64) (value i64))

;; Broker and journal state.
(struct TimeState
  (boot-id i64) (quality i64) (base-mono-us i64) (utc-lo-ms i64) (utc-hi-ms i64)
  (floor-ms i64) (drift-ppm i64) (epoch i64))
(struct RngSourceState
  (src-id i64) (healthy bool) (rct-count i64) (apt-count i64) (apt-pos i64) (apt-ref i64)
  (credited-milli i64))
(struct FlashBlockState
  (logical i64) (phys i64) (state i64) (cert-from i64))   ;; state 0 FRESH, 1 OPEN, 2 PENDING, 3 BAD
(struct JournalRecord
  (kind i64) (seq i64) (blk i64) (a i64) (b i64) (payload str))   ;; seq 1..2^48 - 1; kinds 1..7
```

- **Ranges**: IDs and epochs `1..ACC_MAX_ID` (`dom-id 0` only in template broker rows); offsets, lengths, quotas and windows `0..ACC_MAX_ID` and within their wire width (Appendix B.1); `op-mask 0..63`; device-grant `flags 0..31`, broker-grant `flags 0..63`; `irq-count 0..2048`; `credit-milli 0..65,535`; `indep-class 1..255`; `period-ms 1..86,400,000`, `grace-ms 0..86,400,000`; `max-drift-ppm 0..1000`; `dialect 0..2^32 - 1`; `operator 0..2^32 - 1`; `pubkey` exactly 32 bytes (zero when unused); `media-id` exactly 16 bytes (zero means unpinned, allowed only for partitions that are never writable); `host` at most 253 bytes; `match-str` at most 128 bytes; raw-flash partitions at most 16,384 erase blocks.
- **Platform constants** (`PlatConstSpec.key`): `1 BUILD_FLOOR_MS`, `2 FLOOR_JUMP_MAX_MS` (`<= 31,536,000,000`), `3 WDT_TIMEOUT_MS` (`1,000..600,000`, at most the hardware maximum), `4 WDT_PET_MS` (`< WDT_TIMEOUT_MS / 2`), `5 INPUT_ROUTER_DOM`, `6 SHELL_DOM`, `7 DYN_DOM_BASE` (`2^20`), `8 DESKTOP` (`0`/`1`), `9 ACPI_S5_SLP_TYPA` and `10 ACPI_S5_SLP_TYPB` (`0..7`), `11 TIME_HOLDOVER_MS`, `12 IRQ_STORM_PER_MS` (`1..65,535`), `13 RNG_RESEED_MS`, `14 HID_BOOT_AUTHORIZE` (`0`/`1`).

## Appendix B: Canonical Wire Layouts

### B.1 `AOSH1` Policy Fingerprint

All integers little-endian; `str(x) = u16(len) || utf8`; rows sorted ascending by the bracketed key; duplicate keys fail closed. The format name stays `AOSH1`; this revision's wire version is `2`.

```
AOSH1_wire = "AOSH1" (5 B) || u16(version = 2)
  || u16(n_grants) || u16(n_brokers) || u16(n_time) || u16(n_rng) || u16(n_wdt) || u16(n_parts) || u16(n_consts)
  || grant*  [dom_id, grant_id]:
       u64(dom_id) || u32(grant_id) || u8(untrusted) || u8(cap_kind) || u16(dev_class)
       || u8(match_kind) || str(match_str) || u64(match_a) || u64(match_b)
       || u16(op_mask) || u8(win_index) || u64(win_off) || u64(win_len)
       || u16(irq_count) || u64(iova_lo) || u64(iova_hi) || u16(flags)                  (74 B + len(match_str))
  || broker* [dom_id, broker]: u64(dom_id) || u8(broker) || u16(op_mask) || u16(flags) || u32(quota)   (17 B)
  || time*   [src_id]: u32(src_id) || u8(kind) || u8(quality_cap) || u32(operator) || u32(max_drift_ppm)
                       || str(host) || u16(port) || u32(dialect) || pubkey[32]                   (54 B + len(host))
  || rng*    [src_id]: u32(src_id) || u8(kind) || u8(indep_class) || u16(credit_milli) || u16(rct_cutoff)
                       || u16(apt_cutoff) || u16(apt_window)                                     (14 B)
  || wdt*    [dom_id]: u64(dom_id) || u32(period_ms) || u32(grace_ms) || u8(critical) || u8(action)   (18 B)
  || part*   [part_id]: u32(part_id) || u64(dom_id) || u32(grant_id) || u32(nsid) || media_id[16]
                        || u64(offset) || u64(size) || u32(erase_blk) || u32(prog_unit) || u32(ppage)
                        || u8(evidence) || u8(role) || u64(wp_lo) || u64(wp_hi)                  (82 B)
  || const*  [key]: u16(key) || u64(value)                                                       (10 B)
aosh1 = sha256(AOSH1_wire)
```

### B.2 `AOSEJ2` Flash Journal Record

`AOSEJ2` names the format; on media each record starts with the magic `AOSJ` and version byte `2`. `zeros(x)` is the number of zero bits in `x`.

```
0..4     magic        = "AOSJ"
4        version      = u8 (2)
5        kind         = u8 (1 FORMAT, 2 ROTATE, 3 INTENT, 4 DONE, 5 PROG, 6 BAD, 7 FAILED)
6..8     payload_len  = u16 LE (0 except FORMAT and ROTATE)
8..14    seq          = u48 LE (1..2^48 - 1)
14..18   blk          = u32 LE (logical block: INTENT, DONE, PROG, FAILED; physical block: BAD; segment index: FORMAT, ROTATE)
18..22   a            = u32 LE (DONE: physical block now mapped; PROG, FAILED: start unit; else 0)
22..26   b            = u32 LE (DONE: erase count, low 32 bits; PROG, FAILED: end unit, exclusive; else 0)
26..30   hdr_crc      = u32 LE Castagnoli CRC32C over [0..26)
30..32   hdr_zc       = u16 LE zeros([0..30))
32..     payload      = payload_len bytes, then u32 LE crc32c(payload), then u32 LE zeros(payload || crc)
```

- A record verifies iff magic, version, both CRCs and both zero counts match. A record occupies `ceil((32 + payload_len + 8 * [payload_len > 0]) / stride)` strides; unused bytes stay erased. Non-snapshot records are stored as verified pairs of byte-identical copies (Section 6.2).
- **Snapshot payload** (`FORMAT` and `ROTATE`):
  ```
  u32(n_logical) || u32(n_phys) || u32(units_per_blk) || u32(jseg_blocks) || u16(n_jseg)
  || u16(n_factory_bad) || u32(phys)* || u16(n_grown_bad) || u32(phys)*
  || u16(n_remap) || (u32(logical) || u32(phys))* || u16(n_retired) || u16(segment)*
  || u16(n_failed) || (u32(logical) || u32(start) || u32(end))*
  || state[ceil(n_logical / 4)] || u16(cert_from)[n_logical]
  ```
- `state` packs 2 bits per logical block, least significant pair first, in the runtime encoding (`0 FRESH`, `1 OPEN`, `2 PENDING`, `3 BAD`). Validation requires `cert_from = 0` for `FRESH`, `0 < cert_from <= units_per_blk` for `OPEN`, and `cert_from = units_per_blk` for `PENDING` and `BAD`; anything else is `ERR_CORRUPT`.
- Logical block `i` maps to the `i`-th physical block not in the factory list, unless a remap entry overrides it. Bounds: `n_factory_bad + n_grown_bad <= 1,024`, `n_remap <= 1,024`, `n_retired <= 64`, `n_failed <= 64`, `n_logical <= 16,384`, so the payload never exceeds 50,076 B. With empty lists the payload is `28 + ceil(n_logical / 4) + 2 * n_logical` bytes (3,484 B for the `T1-Enc` partition).

### B.3 `AOSTP1` Time Page

`AOSTP1` names the format; the page starts with the magic `AOST` and version `2`. One page exists per permission class (`MONO`, `WALL`, `COARSE-MONO`, `COARSE-WALL`).

```
0     u32 magic "AOST"        4    u32 version (2)
8     u64 seq (odd while an update is in progress; advanced by 2 per update)
16    u64 boot_id             24   u64 base_mono_us
32    u64 counter_base        40   u64 mult (Q32 ticks-to-us; 0 on coarse pages and without a qualified counter)
48    u32 shift               52   u32 flags (bit 0 wall fields valid, bit 1 coarse)
56    u64 utc_lo_ms           64   u64 utc_hi_ms
72    u64 floor_ms            80   u32 drift_ppm
84    u32 quality             88   u64 epoch
96    u64 valid_until_mono_us
104   u32 coarse_quantum_us   108  u32 reserved (0)
```

The writer makes `seq` odd, writes the fields, issues a release fence and makes `seq` even. Readers load `seq` with acquire semantics, retry while it is odd (at most 64 times, then fall back to an IPC read), read the fields, issue an acquire fence and re-read `seq`, accepting only an unchanged even value. A page whose `valid_until_mono_us` has passed is stale; on coarse pages the kernel tick advances `base_mono_us` independently of the broker, and staleness is judged against it. `counter_base` and `mult` are consumed only by Typed Alien-S leaves; `MONO` pages have `flags` bit 0 clear and zero wall fields.

### B.4 `AOSCP1` Capture-Permit Page

`AOSCP1` names the format; the page starts with the magic `AOCP` and version `1`. One page exists per sensor, written only by the kernel; the rest of the page is zero.

```
0     u32 magic "AOCP"        4    u32 version (1)
8     u64 seq (seqlock, as B.3)
16    u64 boot_id             24   u64 sensor
32    u64 sess_id             40   u64 sess_epoch
48    u64 power_epoch         56   u64 display_epoch
64    u64 expires_ms (HAL monotonic now_ms; 0 = revoked)
```

Every value lies in `0..ACC_MAX_ID`. Readers follow the B.3 seqlock rules; a failed read counts as an expired permit. A power-on or capture needs `boot_id` equal to the live boot, `power_epoch` equal to the live power epoch and `now_ms < expires_ms` (Root 27).

## Appendix C: Golden Vectors

All vectors were computed independently of the implementation (Python `hashlib` plus a bitwise CRC32C, exact rational arithmetic for the binomial cutoffs) and are mandatory in the owning suites.

### C.1 `AOSH1` Demo Profiles

- **`aosh1_demo_t3hw`**: wire length `1,184 B`; `sha256 = 46b0620d6cfd722ecf485da9ac6d53bec8453d2fded8879d4a34febff6d8bb58`. Rows:
  - grants `(dom, grant, untrusted, kind, class, match_kind, match_a, match_b, ops, win_index, win_off, win_len, irq_count, iova_lo, iova_hi, flags)`, all with `match_str = ""`: `(40,1,1,0,1,0,0x010802,0x100000020,3,0,0,0x2000,0,0,0,14)`, `(40,2,1,2,1,0,0x010802,0x100000020,8,0,0,0,2,0,0,30)`, `(40,3,1,3,1,0,0x010802,0x100000020,7,0,0,0,0,0x10000000,0x14000000,14)`, `(41,1,1,0,3,0,0x0C0330,0x100000028,3,0,0,0x3000,0,0,0,14)`, `(41,2,1,2,3,0,0x0C0330,0x100000028,8,0,0,0,1,0,0,30)`, `(41,3,1,3,3,0,0x0C0330,0x100000028,7,0,0,0,0,0x20000000,0x21000000,14)`.
  - brokers `(dom, broker, ops, flags, quota)`: `(0,1,3,36,0)`, `(0,2,1,4,65536)`, `(3,1,3,0,0)`, `(3,2,1,0,1048576)`, `(5,1,3,0,0)`, `(5,2,1,0,1048576)`, `(6,1,3,0,0)`, `(6,2,1,0,1048576)`, `(14,1,7,1,0)`, `(14,2,1,0,1048576)`, `(14,3,3,1,0)`, `(14,4,3,1,0)`, `(33,2,1,0,65536)`.
  - time `(src, kind, quality_cap, operator, ppm, host, port, dialect, pubkey)`: `(1,1,1,0,200,"",0,0,0^32)`, `(2,3,3,1,100,"time.alienos.example",2002,0x8000000C,K)` with `K = sha256("AOSH1-DEMO-ROUGHTIME-KEY-V1") = ffeb3fc7a805af58236ce73ab80d646b437fba9280ad596fef5218a58471d03d` (an opaque demo constant, not a production key; tests use keys derived from a fixed test seed), `(3,5,0,0,0,"",0,0,0^32)`.
  - rng `(src, kind, indep_class, credit, rct, apt, window)`: `(1,1,1,32000,2,0,0)`, `(2,2,1,0,2,0,0)`.
  - wdt `(dom, period, grace, critical, action)`: `(14,1000,1000,1,1)`, `(33,1000,1000,1,1)`, `(34,1000,1000,1,1)`, `(35,1000,2000,1,2)`, `(36,1000,1000,1,1)`, `(40,500,500,0,1)`, `(41,500,500,0,1)`.
  - partition `(part, dom, grant, nsid, media_id, offset, size, erase_blk, prog_unit, ppage, evidence, role, wp_lo, wp_hi)`: `(1,40,1,1,M_nvme,0x100000,0x10000000,4096,512,512,3,1,0,0)` with `M_nvme = sha256("AOSH1-DEMO-NVME-NGUID-V1")[0..16) = 8d55f1dfe0b795990da241f642be38f0`.
  - constants `(key, value)`: `(1,1796601600000)` (2026-12-07T00:00:00Z), `(2,604800000)`, `(3,30000)`, `(4,10000)`, `(5,14)`, `(6,14)`, `(7,1048576)`, `(8,1)`.
- **`aosh1_demo_t1enc`**: wire length `450 B`; `sha256 = 4c26e0cc17bef6ce64df0ef01388c490b057c0469251170ee09071e6c34d2790`. Rows: no grants; brokers `(2,4,3,1,0)`, `(6,1,3,0,0)`, `(6,2,1,0,65536)`; time `(1,1,1,0,100,"",0,0,0^32)`, `(3,5,0,0,0,"",0,0,0^32)`; rng `(1,4,1,2000,11,178,512)`, `(2,6,2,0,0,0,0)`; wdt `(6,2000,2000,0,1)`; partitions `(1,1,0,0,M_nor,0x100000,0x600000,4096,1,256,2,1,0,0x100000)` and `(2,1,0,0,M_nor,0x700000,0x100000,4096,1,256,2,3,0,0x100000)` with `M_nor = sha256("AOSH1-DEMO-SPINOR-UID-V1")[0..16) = 464d8a351c9f15cdcec906b581c15ef9`; constants `(1,1796601600000)`, `(2,604800000)`, `(3,30000)`, `(4,10000)`, `(6,4)`, `(8,0)`.
- **SP 800-90B cutoffs** (`alpha = 2^-20`, `H = 2` bits per byte sample): RCT `1 + ceil(20 / 2) = 11`; APT `178` under the exact counting distribution (`P[1 + Binom(511, 1/4) >= 178] = 7.455 x 10^-7`, while `177` gives `1.198 x 10^-6`); the SP 800-90B formula `1 + CRITBINOM(512, 1/4, 1 - 2^-20)` gives `177`.

### C.2 `AOSEJ2` Records

- `INTENT(seq = 7, blk = 4)`: `414f534a0203000007000000000004000000000000000000000085ac68eccc00` (`hdr_crc = 0xec68ac85`, `hdr_zc = 204`).
- `DONE(seq = 8, blk = 4, phys = 4, count = 1)`: `414f534a020400000800000000000400000004000000010000005aea5064ce00` (`hdr_crc = 0x6450ea5a`, `hdr_zc = 206`).
- `PROG(seq = 9, blk = 4, start = 0, end = 100)`: `414f534a02050000090000000000040000000000000064000000d6c7ca9dc600` (`hdr_crc = 0x9dcac7d6`, `hdr_zc = 198`).
- `BAD(seq = 10, phys = 1543)`: `414f534a020600000a0000000000070600000000000000000000c6ea4cb2c800` (`hdr_crc = 0xb24ceac6`, `hdr_zc = 200`).
- `FAILED(seq = 11, blk = 4, start = 100, end = 200)`: `414f534a020700000b00000000000400000064000000c80000003d9bf2a7c000` (`hdr_crc = 0xa7f29b3d`, `hdr_zc = 192`).
- Reference check: `crc32c("123456789") == 0xE3069283` (identical to AlienFS Appendix A.3).
- Tear regression: under the v1.1 encoding (CRC only), `INTENT(9, 457)` is reachable from `INTENT(9, 0)` by an interrupted program and both verify. Under `AOSEJ2` neither record's tears verify; 60,000 random tears of three records produced no valid record.

### C.3 DTB Token and Interrupt-Parent Fixture

Source, in this node and property order: root `#address-cells = <2>`, `#size-cells = <2>`, `compatible = "linux,dummy-virt"`, `interrupt-parent = <1>`; `/chosen` with `rng-seed = [00 01 .. 1f]` and `stdout-path = "/pl011@9000000"`; `/intc@8000000` with `compatible = "arm,gic-v3"`, `#interrupt-cells = <3>`, `interrupt-controller` (empty), `reg = <0x0 0x08000000 0x0 0x10000 0x0 0x080a0000 0x0 0xf60000>`, `phandle = <1>`; `/pl011@9000000` with `compatible = "arm,pl011", "arm,primecell"`, `reg = <0x0 0x09000000 0x0 0x1000>`, `interrupts = <0 1 4>`. Header: `magic 0xd00dfeed`, `off_mem_rsvmap = 40` (one zero terminator entry), `off_dt_struct = 56`, `off_dt_strings = 488`, `version = 17`, `last_comp_version = 16`, `boot_cpuid_phys = 0`; strings in first-use order. Expected: `totalsize = 625`, `size_dt_struct = 432`, `size_dt_strings = 137`, `sha256 = 829caefeca9d94fe379c8b3caa3425c56a685ed8a210042981e60f722d94a878`; decoded UART base `0x09000000` size `0x1000`, interrupt parent phandle 1 (GICv3 distributor `0x08000000`, redistributors `0x080a0000`), INTID `33` level-high, 32-byte boot seed. The fixture exercises token parsing, address translation and interrupt decoding; it is not a deployable board description (no clocks).

### C.4 ACPI RSDP v2

`OEMID = "ALIEN "`, `revision = 2`, `RsdtAddress = 0`, `Length = 36`, `XsdtAddress = 0x07FE0000`: `checksum = 0x56`, `extended checksum = 0xd7`, bytes `525344205054522056414c49454e200200000000240000000000fe0700000000d7000000`. Check: the byte sum over `[0..20)` is 1,024 and over `[0..36)` is 1,536, both multiples of 256 (without the checksum byte the first 20 bytes sum to 938, and `938 + 0x56 = 1,024`).

### C.5 NVMe Submission Queue Entries

Both fixtures assume 512-byte LBAs, so eight LBAs fill one 4 KiB page addressed by `PRP1`.

- `READ` (`CID = 1`, `NSID = 1`, `PRP1 = 0x100000`, `SLBA = 0x10`, wire `NLB = 7`, that is 8 LBAs): `02000100010000000000000000000000000000000000000000001000000000000000000000000000100000000000000007000000000000000000000000000000`.
- `WRITE` with FUA (`CID = 2`, `NSID = 1`, `PRP1 = 0x101000`, `SLBA = 0x800`, wire `NLB = 7`): `01000200010000000000000000000000000000000000000000101000000000000000000000000000000800000000000007000040000000000000000000000000`.

### C.6 Time Interval Widening

`lo = 1796682878000`, `hi = 1796682878500`, `elapsed_ms = 3600000`, `drift_ppm = 100`, `floor = 1796682000000`: `d = 360`, `lo_at = 1796686477640`, `hi_at = 1796686478860`.

### C.7 Root Witnesses

Each line is `(root args...) = result` for the Appendix D source: 91 tuples covering all 28 roots. Every boolean root has an accepting tuple and at least one rejecting tuple that differs from it in one or two fields; every integer root has tuples for valid results and for its `-1` or classification branches. `lo-at-max` and `hi-at-max` are the Round-0 `H12` overflow inputs; `time-q0-bad` and `otp-neg-cur` are the Round-1 `H11` and `H25` counterexamples, now rejected.

- `chain+`: `(os-dev-chain-alive 2 31 31 0 0 0 0 0 0)` = `true`
- `chain-`: `(os-dev-chain-alive 2 31 31 31 0 0 0 0 0)` = `false`
- `life+`: `(os-dev-lifecycle-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0)` = `true`
- `life-q`: `(os-dev-lifecycle-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 1)` = `false`
- `mmio+`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 0 8192 0 8192 8192 16384)` = `true`
- `mmio-msix`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 0 8192 0 8192 4096 16384)` = `false`
- `irq+`: `(os-dev-irq-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 8 30 1 2 1 1 1)` = `true`
- `irq-noir`: `(os-dev-irq-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 8 30 1 2 1 0 1)` = `false`
- `dma+`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 0 40 40 0 63 0 1)` = `true`
- `dma-hwm2`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 0 40 40 2 63 0 1)` = `false`
- `dma-kind1`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 1 40 40 0 63 0 1)` = `false`
- `der+`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 14 0 1 0 1 3)` = `true`
- `der-reset`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 19 0 67108864 0 4096 0 0 14 14 0 1 0 1 3)` = `false`
- `der-oneshot`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 15 0 1 0 1 3)` = `false`
- `der-class`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 4 4 7 3 0 67108864 0 4096 0 0 14 14 0 1 0 1 3)` = `false`
- `blk+`: `(os-dev-blk-range-ok 2048 526336 2048 8 1000000)` = `true`
- `blk-over`: `(os-dev-blk-range-ok 2048 526336 526329 8 1000000)` = `false`
- `in+`: `(os-dev-input-route-ok 1 0 1 0 1 14 14 14 14 1 14 2 2 7 7)` = `true`
- `in-app`: `(os-dev-input-route-ok 1 0 1 0 1 6 14 14 14 1 6 2 2 7 7)` = `false`
- `in-sak+`: `(os-dev-input-route-ok 1 0 1 1 1 14 14 14 14 1 14 2 2 7 7)` = `true`
- `in-sak-unauth`: `(os-dev-input-route-ok 0 0 1 1 1 14 14 14 14 1 14 2 2 7 7)` = `false`
- `in-unauth`: `(os-dev-input-route-ok 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7)` = `false`
- `time+`: `(os-time-sample-ok 1 1000 2000 500 3 1500 1600 1)` = `true`
- `time-noq`: `(os-time-sample-ok 1 1000 2000 500 3 1500 1600 0)` = `false`
- `time-q0+`: `(os-time-sample-ok 0 0 4503599627370495 500 1 1500 1600 0)` = `true`
- `time-q0-bad`: `(os-time-sample-ok 0 -1 -1 0 1 0 10 0)` = `false`
- `lo-at`: `(os-time-lo-at 1796682878000 3600000 100 1796682000000)` = `1796686477640`
- `hi-at`: `(os-time-hi-at 1796682878500 3600000 100)` = `1796686478860`
- `lo-at-floor`: `(os-time-lo-at 1000 0 0 5000)` = `5000`
- `lo-at-max`: `(os-time-lo-at 4503599627370495 1 0 0)` = `-1`
- `hi-at-max`: `(os-time-hi-at 4503599627370495 1 0)` = `-1`
- `mlo-up`: `(os-time-merge-lo 1 1000 3 900 950)` = `950`
- `mlo-eq`: `(os-time-merge-lo 3 1000 3 1500 0)` = `1500`
- `mlo-down`: `(os-time-merge-lo 3 1000 1 1500 0)` = `-1`
- `mhi-eq`: `(os-time-merge-hi 3 2000 3 1600)` = `1600`
- `mhi-down`: `(os-time-merge-hi 3 2000 1 1600)` = `-1`
- `cert+`: `(os-time-cert-ok 3 1000 2000 0 3000 3)` = `true`
- `cert-q1`: `(os-time-cert-ok 1 1000 2000 0 3000 3)` = `false`
- `rct+`: `(os-rng-rct-next 3 1 11)` = `4`
- `rct-fail`: `(os-rng-rct-next 10 1 11)` = `-1`
- `apt+`: `(os-rng-apt-next 5 100 1 512 178)` = `6619142`
- `apt-fail-last`: `(os-rng-apt-next 177 511 1 512 178)` = `-1`
- `apt-done`: `(os-rng-apt-next 176 511 1 512 178)` = `0`
- `rel+`: `(os-rng-release-ok 256 1 0 1048576 7 7 1 0)` = `true`
- `rel-gen`: `(os-rng-release-ok 256 1 0 1048576 7 7 0 0)` = `false`
- `alive+`: `(os-wdt-client-alive 2000 1600 500 500)` = `true`
- `alive-late`: `(os-wdt-client-alive 2601 1600 500 500)` = `false`
- `pet+`: `(os-wdt-pet-ok 3 3 1 1 0 0 0 0)` = `true`
- `pet-trial`: `(os-wdt-pet-ok 3 3 1 0 0 0 1 1)` = `true`
- `pet-trial-stall`: `(os-wdt-pet-ok 3 3 1 0 0 0 1 0)` = `false`
- `admit+`: `(os-power-admit-ok 1 14 14 2 2 7 7 1 3 1 1 1 0)` = `true`
- `admit-nobind`: `(os-power-admit-ok 1 14 14 2 2 7 7 1 3 1 1 0 0)` = `false`
- `commit+`: `(os-power-commit-ok 1 1 1 1 0 14 0)` = `true`
- `commit-nofs`: `(os-power-commit-ok 1 0 1 1 0 14 0)` = `false`
- `commit-force`: `(os-power-commit-ok 1 0 1 1 1 1 1)` = `true`
- `flash+`: `(os-flash-op-ok 2 4096 256 4096 1 256 6291456 1048576 0 1048576 1 0 0 0 0 0 0)` = `true`
- `flash-uncert`: `(os-flash-op-ok 2 4096 256 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 0)` = `false`
- `flash-xpage`: `(os-flash-op-ok 2 4224 256 4096 1 256 6291456 1048576 0 1048576 1 0 0 0 0 0 0)` = `false`
- `flash-inval`: `(os-flash-op-ok 4 4096 256 4096 1 256 6291456 1048576 0 1048576 0 1 1 1 0 0 0)` = `true`
- `flash-inval-cert`: `(os-flash-op-ok 4 4096 256 4096 1 256 6291456 1048576 0 1048576 0 1 0 1 0 0 0)` = `false`
- `out-not-issued`: `(os-flash-outcome 2 0 0 0 0 0 0)` = `1`
- `out-untrusted`: `(os-flash-outcome 2 0 0 0 1 0 0)` = `2`
- `out-ok`: `(os-flash-outcome 2 1 1 0 0 0 0)` = `0`
- `out-ecc`: `(os-flash-outcome 1 1 0 0 0 1 0)` = `3`
- `blank+`: `(os-ej-blank-cert 1 1 1 100 100 4096)` = `true`
- `blank-below`: `(os-ej-blank-cert 1 1 1 99 100 4096)` = `false`
- `blank-open0`: `(os-ej-blank-cert 1 1 1 0 0 4096)` = `false`
- `rep-prog`: `(os-ej-cert-next 1 100 4096 5 100 200)` = `801`
- `rep-back`: `(os-ej-cert-next 1 100 4096 5 99 200)` = `-1`
- `rep-intent`: `(os-ej-cert-next 1 200 4096 3 0 0)` = `16386`
- `rep-intent-args`: `(os-ej-cert-next 1 200 4096 3 5 0)` = `-1`
- `rep-open0`: `(os-ej-cert-next 1 0 4096 3 -1 4503599627370496)` = `-1`
- `rep-done`: `(os-ej-cert-next 2 4096 4096 4 0 0)` = `0`
- `rep-done-orphan`: `(os-ej-cert-next 1 200 4096 4 0 0)` = `-1`
- `rep-intent-bad`: `(os-ej-cert-next 3 4096 4096 3 0 0)` = `16386`
- `rep-bad`: `(os-ej-cert-next 1 200 4096 6 0 0)` = `16387`
- `rep-bad-pending`: `(os-ej-cert-next 2 4096 4096 6 0 0)` = `16386`
- `rep-units-max`: `(os-ej-cert-next 0 0 32769 5 0 1)` = `-1`
- `otp+`: `(os-otp-advance-ok 3 5 64)` = `true`
- `otp-back`: `(os-otp-advance-ok 5 3 64)` = `false`
- `otp-neg-cur`: `(os-otp-advance-ok -1 0 1)` = `false`
- `sen+`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 9 9 3 3 1000 1250)` = `true`
- `sen-dark`: `(os-sensor-on-ok 1 1 0 0 7 7 2 2 9 9 3 3 1000 1250)` = `false`
- `sen-expired`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 9 9 3 3 1250 1250)` = `false`
- `sen-epoch`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 9 9 2 3 1000 1250)` = `false`
- `sen-sess`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 8 9 3 3 1000 1250)` = `false`
- `con+`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 4 4 1000 1250)` = `true`
- `con-expired`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 4 4 1250 1250)` = `false`
- `con-epoch`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 3 4 1000 1250)` = `false`
- `con-minter`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 4 5 4 4 1000 1250)` = `false`
- `con-nobind`: `(os-consent-ok 1 14 14 2 2 7 7 1 0 5 5 4 4 1000 1250)` = `false`

## Appendix D: Normative Reference Source (`lib/os_dev_access.aln`)

The complete source of the 28 roots. It compiles under `--caps none --strict-types`, satisfies every witness of Appendix C.7, and is what `build/alien-lean --roots` extracts into `OsDevAccessExtracted.lean`.

```lisp
;;; lib/os_dev_access.aln -- HW-HAL Proven Device Access: pure scalar decision roots (reference source).
;;;
;;; Zero imports, --caps none --strict-types. Every root range-checks every argument and fails closed;
;;; build/alien-lean extracts each root with _typed companions (docs/ALIEN-OS-HW-HAL-DESIGN.md Section 4).

(module os_dev_access
  (export os-dev-max os-dev-chain-alive os-dev-lifecycle-ok os-dev-mmio-map-ok os-dev-irq-allowed-core
          os-dev-dma-map-allowed-core os-dev-derive-allowed-core os-dev-blk-range-ok os-dev-input-route-ok
          os-time-sample-ok os-time-merge-lo os-time-merge-hi os-time-lo-at os-time-hi-at os-time-cert-ok
          os-rng-rct-next os-rng-apt-next os-rng-release-ok os-wdt-client-alive os-wdt-pet-ok
          os-power-admit-ok os-power-commit-ok os-flash-op-ok os-flash-outcome os-ej-blank-cert
          os-ej-cert-next os-otp-advance-ok os-sensor-on-ok os-consent-ok)

  ;; ---------------------------------------------------------------------------
  ;; Shared helpers (extracted as callees)
  ;; ---------------------------------------------------------------------------

  ;; ACC_MAX_ID = 2^52 - 1, identical to os-ctr-max in os_sys and ACC-MAX-ID in os_access.
  (def os-dev-max () -> i64 4503599627370495)

  ;; Positive identifier or epoch: 1 <= x <= 2^52 - 1.
  (def- id-p ((x i64)) -> bool
    (and (fx>= x 1) (fx<= x 4503599627370495)))

  ;; Exact non-negative 52-bit counter, offset or timestamp.
  (def- nat-p ((x i64)) -> bool
    (and (fx>= x 0) (fx<= x 4503599627370495)))

  ;; Closed 0/1 flag.
  (def- bit-p ((x i64)) -> bool
    (or (fx= x 0) (fx= x 1)))

  ;; Value inside [lo, hi].
  (def- in-p ((x i64) (lo i64) (hi i64)) -> bool
    (and (fx>= x lo) (fx<= x hi)))

  ;; Positive power of two.
  (def- pow2-p ((x i64)) -> bool
    (and (fx>= x 1) (fx= (fxand x (fx- x 1)) 0)))

  ;; Multiple of 4096 (page granular).
  (def- page-p ((x i64)) -> bool
    (fx= (fxand x 4095) 0))

  ;; Lease rule identical to os-acc-lease-ok: 0 = boot lifetime, else 1 <= now <= lease.
  (def- lease-ok ((now-ms i64) (lease-exp i64)) -> bool
    (and (nat-p now-ms) (nat-p lease-exp)
         (or (fx= lease-exp 0) (and (fx>= now-ms 1) (fx<= now-ms lease-exp)))))

  ;; One ancestor hop: 31 below the depth, canonical 0 at or past it (same as os_access Root 7).
  (def- hop-ok ((depth i64) (i i64) (h i64)) -> bool
    (and (fx>= h 0) (fx<= h 31)
         (or (fx>= i depth) (fx= h 31))
         (or (fx< i depth) (fx= h 0))))

  ;; Larger of two integers.
  (def- max2 ((a i64) (b i64)) -> i64
    (if (fx>= a b) a b))

  ;; Smaller of two integers.
  (def- min2 ((a i64) (b i64)) -> i64
    (if (fx<= a b) a b))

  ;; ---------------------------------------------------------------------------
  ;; Group A: device authority
  ;; ---------------------------------------------------------------------------

  ;; Root 1: depth-8 ancestor chain liveness, the same characterization as os-acc-chain-alive.
  (def os-dev-chain-alive ((depth i64) (h0 i64) (h1 i64) (h2 i64) (h3 i64)
                           (h4 i64) (h5 i64) (h6 i64) (h7 i64)) -> bool
    (and (fx>= depth 0) (fx<= depth 8)
         (hop-ok depth 0 h0) (hop-ok depth 1 h1) (hop-ok depth 2 h2) (hop-ok depth 3 h3)
         (hop-ok depth 4 h4) (hop-ok depth 5 h5) (hop-ok depth 6 h6) (hop-ok depth 7 h7)))

  ;; Root 2: live device capability: active, ancestors alive, device not quarantined, and boot,
  ;; owner, generation, device epoch and slot epoch valid and equal to the live kernel values.
  (def os-dev-lifecycle-ok ((cap-active i64) (anc-alive i64) (cap-boot i64) (live-boot i64)
                            (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                            (cap-dev-ep i64) (live-dev-ep i64) (cap-slot-ep i64) (live-slot-ep i64)
                            (now-ms i64) (lease-exp i64) (dev-quarantined i64)) -> bool
    (and (fx= cap-active 1) (fx= anc-alive 1) (fx= dev-quarantined 0)
         (id-p cap-boot) (fx= cap-boot live-boot)
         (id-p cap-owner) (fx= cap-owner caller-dom)
         (id-p cap-gen) (fx= cap-gen caller-gen)
         (id-p cap-dev-ep) (fx= cap-dev-ep live-dev-ep)
         (id-p cap-slot-ep) (fx= cap-slot-ep live-slot-ep)
         (lease-ok now-ms lease-exp)))

  ;; Root 3: map a page range of a BAR into the holder's address space: inside the granted window,
  ;; page granular, permission within the cap, and disjoint from the MSI-X table/PBA page range.
  (def os-dev-mmio-map-ok ((cap-active i64) (anc-alive i64) (cap-boot i64) (live-boot i64)
                           (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                           (cap-dev-ep i64) (live-dev-ep i64) (cap-slot-ep i64) (live-slot-ep i64)
                           (now-ms i64) (lease-exp i64) (dev-quarantined i64)
                           (cap-kind i64) (cap-ops i64) (req-perm i64)
                           (win-off i64) (win-len i64) (map-off i64) (map-len i64)
                           (msix-lo i64) (msix-hi i64)) -> bool
    (and (os-dev-lifecycle-ok cap-active anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen
                              cap-dev-ep live-dev-ep cap-slot-ep live-slot-ep now-ms lease-exp dev-quarantined)
         (fx= cap-kind 0) (in-p cap-ops 0 63)
         (or (fx= req-perm 1) (fx= req-perm 3)) (fx= (fxand cap-ops req-perm) req-perm)
         (nat-p win-off) (page-p win-off) (in-p win-len 4096 4503599627370495) (page-p win-len)
         (nat-p map-off) (page-p map-off) (in-p map-len 4096 4503599627370495) (page-p map-len)
         (fx>= map-off win-off) (fx<= map-len win-len) (fx<= (fx- map-off win-off) (fx- win-len map-len))
         (nat-p msix-lo) (nat-p msix-hi) (fx<= msix-lo msix-hi) (page-p msix-lo) (page-p msix-hi)
         (or (fx= msix-lo msix-hi) (fx<= (fx+ map-off map-len) msix-lo) (fx>= map-off msix-hi))))

  ;; Root 4: bind, mask, unmask or acknowledge one vector; an untrusted or REQUIRE-IR grant gets an
  ;; MSI only with interrupt remapping on and compatibility-format interrupts blocked.
  (def os-dev-irq-allowed-core ((cap-active i64) (anc-alive i64) (cap-boot i64) (live-boot i64)
                                (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                                (cap-dev-ep i64) (live-dev-ep i64) (cap-slot-ep i64) (live-slot-ep i64)
                                (now-ms i64) (lease-exp i64) (dev-quarantined i64)
                                (cap-kind i64) (cap-ops i64) (cap-flags i64) (vec-idx i64) (irq-count i64)
                                (is-msi i64) (ir-enabled i64) (cfi-blocked i64)) -> bool
    (and (os-dev-lifecycle-ok cap-active anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen
                              cap-dev-ep live-dev-ep cap-slot-ep live-slot-ep now-ms lease-exp dev-quarantined)
         (fx= cap-kind 2) (in-p cap-ops 0 63) (fx= (fxand cap-ops 8) 8) (in-p cap-flags 0 31)
         (in-p irq-count 1 2048) (fx>= vec-idx 0) (fx< vec-idx irq-count)
         (bit-p is-msi) (bit-p ir-enabled) (bit-p cfi-blocked)
         (or (fx= is-msi 0) (fx= (fxand cap-flags 20) 0) (and (fx= ir-enabled 1) (fx= cfi-blocked 1)))))

  ;; Root 5 helper: the frame-kind and provenance rules (kind 1, application-lent, is reserved in v1).
  (def- dma-frame-ok ((caller-dom i64) (frame-kind i64) (frame-owner i64) (frame-holder i64)
                      (owner-hwm i64) (owner-sinks i64) (owner-frozen i64)) -> bool
    (and (fx= frame-holder caller-dom) (in-p owner-hwm 0 4) (in-p owner-sinks 0 63) (bit-p owner-frozen)
         (or (and (fx= frame-kind 0) (fx= frame-owner caller-dom)
                  (fx<= owner-hwm 1) (fx= owner-sinks 63) (fx= owner-frozen 0))
             (and (fx= frame-kind 2) (fx= frame-owner 1)))))

  ;; Root 5: install one IOMMU mapping: page-granular range inside the granted IOVA window,
  ;; permission within the cap, permitted frame kind, and an isolating IOMMU for untrusted holders.
  (def os-dev-dma-map-allowed-core ((cap-active i64) (anc-alive i64) (cap-boot i64) (live-boot i64)
                                    (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                                    (cap-dev-ep i64) (live-dev-ep i64) (cap-slot-ep i64) (live-slot-ep i64)
                                    (now-ms i64) (lease-exp i64) (dev-quarantined i64)
                                    (cap-kind i64) (cap-ops i64) (cap-flags i64)
                                    (iova-lo i64) (iova-hi i64) (iova i64) (len i64) (perm i64)
                                    (frame-kind i64) (frame-owner i64) (frame-holder i64)
                                    (owner-hwm i64) (owner-sinks i64) (owner-frozen i64) (iommu-ok i64)) -> bool
    (and (os-dev-lifecycle-ok cap-active anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen
                              cap-dev-ep live-dev-ep cap-slot-ep live-slot-ep now-ms lease-exp dev-quarantined)
         (fx= cap-kind 3) (in-p cap-ops 0 63) (fx= (fxand cap-ops 4) 4) (in-p cap-flags 0 31)
         (in-p perm 1 3) (fx= (fxand cap-ops perm) perm)
         (nat-p iova-lo) (nat-p iova-hi) (fx< iova-lo iova-hi) (page-p iova-lo) (page-p iova-hi)
         (nat-p iova) (page-p iova) (in-p len 4096 4503599627370495) (page-p len)
         (fx>= iova iova-lo) (fx<= len (fx- iova-hi iova))
         (dma-frame-ok caller-dom frame-kind frame-owner frame-holder owner-hwm owner-sinks owner-frozen)
         (bit-p iommu-ok) (or (fx= (fxand cap-flags 4) 0) (fx= iommu-ok 1))))

  ;; Root 6 helper: kind (only MMIO 0, IRQ 2, DMA 3 derive), op, flag and untrusted-target rules.
  (def- derive-shape-ok ((p-kind i64) (c-kind i64) (p-ops i64) (c-ops i64)
                         (p-flags i64) (c-flags i64) (target-untrusted i64)) -> bool
    (and (or (fx= p-kind 0) (fx= p-kind 2) (fx= p-kind 3)) (fx= c-kind p-kind)
         (in-p p-ops 0 63) (in-p c-ops 0 63) (fx= (fxand c-ops p-ops) c-ops)
         (in-p p-flags 0 31) (in-p c-flags 0 31) (fx= (fxand p-flags 1) 0) (fx= (fxand c-flags 1) 0)
         (fx= (fxand c-flags (fxand p-flags 30)) (fxand p-flags 30))
         (bit-p target-untrusted)
         (or (fx= target-untrusted 0)
             (and (fx= (fxand c-flags 12) 12) (fx= (fxand c-ops 48) 0)
                  (or (not (fx= c-kind 2)) (fx= (fxand c-flags 16) 16))))))

  ;; Root 6 helper: window, vector, depth, lease and slot-quota narrowing.
  (def- derive-bounds-ok ((p-off i64) (p-len i64) (c-off i64) (c-len i64) (p-irqs i64) (c-irqs i64)
                          (p-depth i64) (c-depth i64) (p-lease i64) (c-lease i64) (dom-slots i64)) -> bool
    (and (nat-p p-off) (nat-p p-len) (nat-p c-off) (nat-p c-len)
         (fx>= c-off p-off) (fx<= (fx- c-off p-off) p-len) (fx<= c-len (fx- p-len (fx- c-off p-off)))
         (in-p p-irqs 0 2048) (in-p c-irqs 0 p-irqs)
         (in-p p-depth 0 7) (fx= c-depth (fx+ p-depth 1))
         (nat-p c-lease) (or (fx= p-lease 0) (and (fx>= c-lease 1) (fx<= c-lease p-lease)))
         (in-p dom-slots 0 127)))

  ;; Root 6: derive an attenuated child device cap from a live durable parent (no ONESHOT device caps in v1).
  (def os-dev-derive-allowed-core ((cap-active i64) (anc-alive i64) (cap-boot i64) (live-boot i64)
                                   (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                                   (cap-dev-ep i64) (live-dev-ep i64) (cap-slot-ep i64) (live-slot-ep i64)
                                   (now-ms i64) (lease-exp i64) (dev-quarantined i64)
                                   (p-kind i64) (c-kind i64) (p-ops i64) (c-ops i64)
                                   (p-off i64) (p-len i64) (c-off i64) (c-len i64)
                                   (p-irqs i64) (c-irqs i64) (p-flags i64) (c-flags i64)
                                   (p-depth i64) (c-depth i64) (c-lease i64)
                                   (target-untrusted i64) (dom-slots i64)) -> bool
    (and (os-dev-lifecycle-ok cap-active anc-alive cap-boot live-boot cap-owner caller-dom cap-gen caller-gen
                              cap-dev-ep live-dev-ep cap-slot-ep live-slot-ep now-ms lease-exp dev-quarantined)
         (derive-shape-ok p-kind c-kind p-ops c-ops p-flags c-flags target-untrusted)
         (derive-bounds-ok p-off p-len c-off c-len p-irqs c-irqs p-depth c-depth lease-exp c-lease dom-slots)))

  ;; Root 7: one block command of count LBAs (count = wire NLB + 1) stays inside [cap-lo, cap-hi).
  (def os-dev-blk-range-ok ((cap-lo i64) (cap-hi i64) (lba i64) (count i64) (ns-lbas i64)) -> bool
    (and (nat-p cap-lo) (nat-p cap-hi) (nat-p ns-lbas) (nat-p lba)
         (fx< cap-lo cap-hi) (fx<= cap-hi ns-lbas) (in-p count 1 65536)
         (fx>= lba cap-lo) (fx<= lba cap-hi) (fx<= count (fx- cap-hi lba))))

  ;; Root 8: deliver one input event from an authorized device. Desktop profiles send every event only to the
  ;; input-router domain; other profiles send SAK only to the shell and other events only to focus.
  (def os-dev-input-route-ok ((dev-authorized i64) (dev-quarantined i64) (dev-epoch-ok i64) (event-sak i64)
                              (desktop i64) (target-dom i64) (router-dom i64) (focus-dom i64) (shell-dom i64)
                              (cap-active i64) (cap-owner i64) (cap-gen i64) (target-gen i64)
                              (cap-boot i64) (live-boot i64)) -> bool
    (and (fx= dev-authorized 1) (fx= dev-quarantined 0) (fx= dev-epoch-ok 1) (bit-p event-sak) (bit-p desktop)
         (id-p target-dom) (id-p router-dom) (id-p focus-dom) (id-p shell-dom)
         (fx= cap-active 1) (fx= cap-owner target-dom) (id-p cap-gen) (fx= cap-gen target-gen)
         (id-p cap-boot) (fx= cap-boot live-boot)
         (if (fx= desktop 1)
           (fx= target-dom router-dom)
           (if (fx= event-sak 1) (fx= target-dom shell-dom) (fx= target-dom focus-dom)))))

  ;; ---------------------------------------------------------------------------
  ;; Group B: brokers
  ;; ---------------------------------------------------------------------------

  ;; Root 9 helper: the current interval is valid at every quality (quality 0 carries [floor, ACC_MAX_ID]).
  (def- time-cur-ok ((cur-q i64) (cur-lo i64) (cur-hi i64) (floor i64)) -> bool
    (and (in-p cur-q 0 3) (nat-p floor) (nat-p cur-lo) (nat-p cur-hi) (fx<= cur-lo cur-hi) (fx<= floor cur-hi)))

  ;; Root 9: accept one time sample: no downgrade, quorum for AUTH, non-empty merged interval.
  (def os-time-sample-ok ((cur-q i64) (cur-lo i64) (cur-hi i64) (floor i64)
                          (src-q i64) (s-lo i64) (s-hi i64) (quorum-ok i64)) -> bool
    (and (time-cur-ok cur-q cur-lo cur-hi floor)
         (in-p src-q 1 3) (nat-p s-lo) (nat-p s-hi) (fx<= s-lo s-hi) (fx>= s-hi floor) (bit-p quorum-ok)
         (or (not (fx= src-q 3)) (fx= quorum-ok 1))
         (fx>= src-q cur-q)
         (or (fx> src-q cur-q)
             (fx<= (max2 (max2 cur-lo s-lo) floor) (min2 cur-hi s-hi)))))

  ;; Root 10: lower bound after an accepted sample (-1 on invalid input or downgrade).
  (def os-time-merge-lo ((cur-q i64) (cur-lo i64) (src-q i64) (s-lo i64) (floor i64)) -> i64
    (cond ((not (and (in-p cur-q 0 3) (in-p src-q 1 3) (nat-p cur-lo) (nat-p s-lo) (nat-p floor))) -1)
          ((fx> src-q cur-q) (max2 s-lo floor))
          ((fx= src-q cur-q) (max2 (max2 cur-lo s-lo) floor))
          (t -1)))

  ;; Root 11: upper bound after an accepted sample (-1 on invalid input or downgrade).
  (def os-time-merge-hi ((cur-q i64) (cur-hi i64) (src-q i64) (s-hi i64)) -> i64
    (cond ((not (and (in-p cur-q 0 3) (in-p src-q 1 3) (nat-p cur-hi) (nat-p s-hi))) -1)
          ((fx> src-q cur-q) s-hi)
          ((fx= src-q cur-q) (min2 cur-hi s-hi))
          (t -1)))

  ;; Drift allowance ceil(elapsed * ppm / 10^6) for 0 <= elapsed <= 2^42, 0 <= ppm <= 1000.
  (def- drift-ms ((elapsed-ms i64) (drift-ppm i64)) -> i64
    (fx/ (fx+ (fx* elapsed-ms drift-ppm) 999999) 1000000))

  ;; Inputs accepted by Roots 12-13.
  (def- widen-ok ((v i64) (elapsed-ms i64) (drift-ppm i64)) -> bool
    (and (nat-p v) (in-p elapsed-ms 0 4398046511104) (in-p drift-ppm 0 1000)))

  ;; Root 12: lower bound widened by drift and clamped to the floor (-1 if out of range).
  (def os-time-lo-at ((lo i64) (elapsed-ms i64) (drift-ppm i64) (floor i64)) -> i64
    (if (and (widen-ok lo elapsed-ms drift-ppm) (nat-p floor))
      (let ((v (fx- (fx+ lo elapsed-ms) (drift-ms elapsed-ms drift-ppm))))
        (if (fx> v 4503599627370495) -1 (max2 v floor)))
      -1))

  ;; Root 13: upper bound widened by drift (-1 if out of range).
  (def os-time-hi-at ((hi i64) (elapsed-ms i64) (drift-ppm i64)) -> i64
    (if (widen-ok hi elapsed-ms drift-ppm)
      (let ((v (fx+ (fx+ hi elapsed-ms) (drift-ms elapsed-ms drift-ppm))))
        (if (fx> v 4503599627370495) -1 v))
      -1))

  ;; Root 14: a certificate is acceptable only if valid across the whole interval (all in ms).
  (def os-time-cert-ok ((q i64) (now-lo i64) (now-hi i64) (not-before i64) (not-after i64) (min-q i64)) -> bool
    (and (in-p min-q 2 3) (in-p q 0 3) (fx>= q min-q)
         (nat-p now-lo) (nat-p now-hi) (fx<= now-lo now-hi)
         (nat-p not-before) (nat-p not-after) (fx<= not-before not-after)
         (fx<= not-before now-lo) (fx<= now-hi not-after)))

  ;; Root 15: SP 800-90B repetition count step: next count, or -1 on failure or invalid input.
  (def os-rng-rct-next ((count i64) (same i64) (cutoff i64)) -> i64
    (cond ((not (and (in-p cutoff 2 65535) (fx>= count 1) (fx< count cutoff) (bit-p same))) -1)
          ((fx= same 0) 1)
          ((fx>= (fx+ count 1) cutoff) -1)
          (t (fx+ count 1))))

  ;; Root 16: SP 800-90B adaptive proportion step over (count, pos): -1 on failure (checked first) or
  ;; invalid input, 0 when the window completes, else count + 65536 * pos.
  (def os-rng-apt-next ((count i64) (pos i64) (match i64) (window i64) (cutoff i64)) -> i64
    (cond ((not (and (in-p window 2 4096) (in-p cutoff 2 window) (fx>= pos 1) (fx< pos window)
                     (fx>= count 1) (fx<= count pos) (fx< count cutoff) (bit-p match))) -1)
          ((fx>= (fx+ count match) cutoff) -1)
          ((fx= (fx+ pos 1) window) 0)
          (t (fx+ (fx+ count match) (fx* 65536 (fx+ pos 1))))))

  ;; Root 17: release DRBG output only when seeded with >= 256 health-tested bits from sources still
  ;; healthy, below the reseed limit, in the live boot and the live restore generation.
  (def os-rng-release-ok ((seed-bits i64) (credited-healthy i64) (reseed-ctr i64) (reseed-max i64)
                          (drbg-boot i64) (live-boot i64) (gen-match i64) (quarantined i64)) -> bool
    (and (in-p seed-bits 256 4503599627370495) (fx= credited-healthy 1)
         (in-p reseed-max 1 281474976710656) (fx>= reseed-ctr 0) (fx< reseed-ctr reseed-max)
         (id-p drbg-boot) (fx= drbg-boot live-boot) (fx= gen-match 1) (fx= quarantined 0)))

  ;; Root 18: a watchdog client is alive iff its last kernel-stamped heartbeat is within period + grace.
  (def os-wdt-client-alive ((now-ms i64) (last-hb-ms i64) (period-ms i64) (grace-ms i64)) -> bool
    (and (nat-p now-ms) (nat-p last-hb-ms) (fx<= last-hb-ms now-ms)
         (in-p period-ms 1 86400000) (in-p grace-ms 0 86400000)
         (fx<= (fx- now-ms last-hb-ms) (fx+ period-ms grace-ms))))

  ;; Root 19: pet the hardware watchdog only with every critical client alive, the kernel tick
  ;; advancing, no transition pending, and (outside a trial boot) powerd alive, (in one) trial progress.
  (def os-wdt-pet-ok ((crit-total i64) (crit-alive i64) (tick-advanced i64) (powerd-alive i64)
                      (transition-pending i64) (quarantined i64) (trial-pending i64) (trial-progress i64)) -> bool
    (and (in-p crit-total 0 4096) (in-p crit-alive 0 crit-total) (fx= crit-alive crit-total)
         (fx= tick-advanced 1) (fx= transition-pending 0) (fx= quarantined 0)
         (bit-p powerd-alive) (bit-p trial-pending) (bit-p trial-progress)
         (if (fx= trial-pending 1) (fx= trial-progress 1) (fx= powerd-alive 1))))

  ;; Root 20: admit a REBOOT (1) or POWEROFF (2) request before its burn point.
  (def os-power-admit-ok ((cap-active i64) (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                          (cap-boot i64) (live-boot i64) (kind i64) (kind-mask i64)
                          (oneshot-required i64) (cap-oneshot i64) (binding-ok i64) (transition-pending i64)) -> bool
    (and (fx= cap-active 1) (id-p cap-owner) (fx= cap-owner caller-dom) (id-p cap-gen) (fx= cap-gen caller-gen)
         (id-p cap-boot) (fx= cap-boot live-boot)
         (or (fx= kind 1) (fx= kind 2)) (in-p kind-mask 0 3) (fx= (fxand kind-mask kind) kind)
         (bit-p oneshot-required) (bit-p cap-oneshot) (bit-p binding-ok) (fx= transition-pending 0)
         (or (fx= oneshot-required 0) (and (fx= cap-oneshot 1) (fx= binding-ok 1)))))

  ;; Root 21: commit an admitted transition: everything quiesced, or the kernel's own deadline path.
  (def os-power-commit-ok ((kind i64) (fs-quiesced i64) (devs-quiesced i64) (net-quiesced i64)
                           (force i64) (caller-dom i64) (deadline-passed i64)) -> bool
    (and (or (fx= kind 1) (fx= kind 2)) (bit-p fs-quiesced) (bit-p devs-quiesced) (bit-p net-quiesced)
         (bit-p force) (bit-p deadline-passed) (id-p caller-dom)
         (or (and (fx= fs-quiesced 1) (fx= devs-quiesced 1) (fx= net-quiesced 1))
             (and (fx= force 1) (fx= caller-dom 1) (fx= deadline-passed 1)))))

  ;; Root 22 helper: partition geometry (prog-unit <= program page <= erase block) and range placement.
  (def- flash-geom-ok ((off i64) (len i64) (erase-blk i64) (prog-unit i64) (ppage i64) (part-size i64) (part-off i64)
                       (wp-lo i64) (wp-hi i64)) -> bool
    (and (pow2-p erase-blk) (fx>= erase-blk 4096) (pow2-p prog-unit) (pow2-p ppage)
         (fx<= prog-unit ppage) (fx<= ppage erase-blk)
         (in-p part-size erase-blk 4503599627370495) (fx= (fxand part-size (fx- erase-blk 1)) 0)
         (nat-p part-off) (fx= (fxand part-off (fx- erase-blk 1)) 0) (fx<= part-off (fx- 4503599627370495 part-size))
         (nat-p wp-lo) (nat-p wp-hi) (fx<= wp-lo wp-hi)
         (fx>= len 1) (fx>= off 0) (fx<= len part-size) (fx<= off (fx- part-size len))
         (or (fx= wp-lo wp-hi) (fx<= (fx+ (fx+ part-off off) len) wp-lo) (fx>= (fx+ part-off off) wp-hi))))

  ;; Root 22: legality of one low-level flash command (1 READ, 2 PROGRAM, 3 ERASE, 4 INVALIDATE-PROGRAM);
  ;; a program command never crosses a program page.
  (def os-flash-op-ok ((op i64) (off i64) (len i64) (erase-blk i64) (prog-unit i64) (ppage i64) (part-size i64)
                       (part-off i64) (wp-lo i64) (wp-hi i64) (blank-cert i64) (reprog-ok i64)
                       (erase-no-rev i64) (in-erase i64) (power-fail i64) (quarantined i64) (read-only i64)) -> bool
    (and (in-p op 1 4) (flash-geom-ok off len erase-blk prog-unit ppage part-size part-off wp-lo wp-hi)
         (bit-p blank-cert) (bit-p reprog-ok) (bit-p erase-no-rev) (bit-p in-erase)
         (bit-p power-fail) (bit-p quarantined) (bit-p read-only)
         (or (fx= op 1)
             (and (fx= power-fail 0) (fx= quarantined 0) (fx= read-only 0)
                  (cond ((fx= op 2) (and (fx= (fxand off (fx- prog-unit 1)) 0) (fx= (fxand len (fx- prog-unit 1)) 0)
                                         (fx<= (fx+ (fxand off (fx- ppage 1)) len) ppage)
                                         (fx= blank-cert 1) (fx= in-erase 0)))
                        ((fx= op 3) (and (fx= (fxand off (fx- erase-blk 1)) 0) (fx= len erase-blk)))
                        (t (and (fx= (fxand off (fx- prog-unit 1)) 0) (fx= (fxand len (fx- prog-unit 1)) 0)
                                (fx<= (fx+ (fxand off (fx- ppage 1)) len) ppage)
                                (fx= in-erase 1) (fx= reprog-ok 1) (fx= erase-no-rev 1))))))))

  ;; Root 23: whole-operation outcome: 0 OK, 1 NOT-ISSUED, 2 INDETERMINATE, 3 ECC-FAULT, -1 invalid.
  (def os-flash-outcome ((op i64) (any-started i64) (all-ok i64) (jrec-maybe-durable i64)
                         (delivered-untrusted i64) (ecc-uncorr i64) (timed-out i64)) -> i64
    (cond ((not (and (in-p op 1 4) (bit-p any-started) (bit-p all-ok) (bit-p jrec-maybe-durable)
                     (bit-p delivered-untrusted) (bit-p ecc-uncorr) (bit-p timed-out)
                     (or (fx= all-ok 0) (and (fx= any-started 1) (fx= timed-out 0) (fx= ecc-uncorr 0)))
                     (or (fx= ecc-uncorr 0) (and (fx= op 1) (fx= any-started 1))))) -1)
          ((fx= all-ok 1) 0)
          ((and (fx= any-started 0) (fx= jrec-maybe-durable 0) (fx= delivered-untrusted 0)) 1)
          ((fx= ecc-uncorr 1) 3)
          (t 2)))

  ;; Root 24: certify one program unit as blank (block state 0 FRESH, 1 OPEN, 2 PENDING, 3 BAD).
  (def os-ej-blank-cert ((reads-erased i64) (ecc-clean i64) (blk-state i64)
                         (unit-idx i64) (cert-from i64) (units-per-blk i64)) -> bool
    (and (fx= reads-erased 1) (fx= ecc-clean 1) (in-p blk-state 0 1)
         (in-p units-per-blk 1 32768) (in-p cert-from 0 units-per-blk)
         (fx>= unit-idx cert-from) (fx< unit-idx units-per-blk)
         (if (fx= blk-state 0) (fx= cert-from 0) (fx>= cert-from 1))))

  ;; Root 25: one journal replay step for a logical block; returns state + 4 * cert_from, or -1.
  ;; Record kinds (Appendix B.2): 3 INTENT, 4 DONE, 5 PROG(a = start unit, b = end unit), 6 BAD (the
  ;; wrapper applies BAD(phys) to the logical block mapped to phys; a pending erase keeps it PENDING).
  (def os-ej-cert-next ((blk-state i64) (cert-from i64) (units-per-blk i64)
                        (rec-kind i64) (rec-a i64) (rec-b i64)) -> i64
    (cond ((not (and (in-p blk-state 0 3) (in-p units-per-blk 1 32768) (in-p cert-from 0 units-per-blk)
                     (or (not (fx= blk-state 0)) (fx= cert-from 0))
                     (or (not (fx= blk-state 1)) (fx>= cert-from 1))
                     (or (fx< blk-state 2) (fx= cert-from units-per-blk)))) -1)
          ((fx= rec-kind 3) (if (and (fx= rec-a 0) (fx= rec-b 0)) (fx+ 2 (fx* 4 units-per-blk)) -1))
          ((fx= rec-kind 4) (if (and (fx= blk-state 2) (in-p rec-a 0 4294967295) (in-p rec-b 0 4294967295)) 0 -1))
          ((fx= rec-kind 5) (if (and (fx<= blk-state 1) (fx>= rec-a cert-from) (fx< rec-a rec-b) (fx<= rec-b units-per-blk))
                              (fx+ 1 (fx* 4 rec-b))
                              -1))
          ((fx= rec-kind 6) (if (and (fx= rec-a 0) (fx= rec-b 0)) (fx+ (if (fx= blk-state 2) 2 3) (fx* 4 units-per-blk)) -1))
          (t -1)))

  ;; Root 26: advance an OTP thermometer counter to value (never backwards, never past capacity).
  (def os-otp-advance-ok ((cur i64) (value i64) (capacity i64)) -> bool
    (and (in-p capacity 1 65535) (in-p cur 0 capacity) (in-p value cur capacity)))

  ;; Root 27: a sensor may be powered (and capture) only while its controlling channel is alive, its
  ;; privacy indicator is guaranteed (led-class 0 NONE needs the display indicator, 1 SOFTWARE a lit
  ;; readback), and its AOSCP1 capture permit names this sensor and session, the live boot and power cycle,
  ;; and is unexpired.
  (def os-sensor-on-ok ((channel-alive i64) (led-class i64) (led-readback i64) (ui-indicator i64)
                        (permit-boot i64) (live-boot i64) (permit-sensor i64) (sensor i64) (permit-sess i64) (sess i64)
                        (permit-power-epoch i64) (live-power-epoch i64) (now-ms i64) (permit-expires-ms i64)) -> bool
    (and (fx= channel-alive 1) (in-p led-class 0 2) (bit-p led-readback) (bit-p ui-indicator)
         (id-p permit-boot) (fx= permit-boot live-boot)
         (id-p sensor) (fx= permit-sensor sensor) (id-p sess) (fx= permit-sess sess)
         (id-p live-power-epoch) (fx= permit-power-epoch live-power-epoch)
         (nat-p now-ms) (nat-p permit-expires-ms) (fx< now-ms permit-expires-ms)
         (cond ((fx= led-class 2) t)
               ((fx= led-class 1) (fx= led-readback 1))
               (t (fx= ui-indicator 1)))))

  ;; Root 28: a consent-bound broker request (time SET, input AUTHORIZE, REBOOT, POWEROFF) presents a
  ;; live, unexpired ONESHOT cap held by the caller, bound to its arguments, minted by the live minter
  ;; instance in the live display epoch.
  (def os-consent-ok ((cap-active i64) (cap-holder i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                      (cap-boot i64) (live-boot i64) (cap-oneshot i64) (binding-ok i64)
                      (minter-gen i64) (live-minter-gen i64) (consent-epoch i64) (live-consent-epoch i64)
                      (now-ms i64) (expires-ms i64)) -> bool
    (and (fx= cap-active 1) (id-p cap-holder) (fx= cap-holder caller-dom) (id-p cap-gen) (fx= cap-gen caller-gen)
         (id-p cap-boot) (fx= cap-boot live-boot) (fx= cap-oneshot 1) (fx= binding-ok 1)
         (id-p minter-gen) (fx= minter-gen live-minter-gen)
         (id-p live-consent-epoch) (fx= consent-epoch live-consent-epoch)
         (nat-p now-ms) (id-p expires-ms) (fx< now-ms expires-ms))))
```
