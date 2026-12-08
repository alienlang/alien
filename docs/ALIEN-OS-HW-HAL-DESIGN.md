# AlienOS Hardware HAL & Universal Device Brokers: Proven Device Access, Embedded `T0`/`T1` HAL & Real-Metal Ring-3 IOMMU Drivers

- **Status**: v1.12 Normative Specification, proposed (Round-12 Cross-Model Design Review; Section 0 maps each Round-11 finding to its resolution). Nothing here is implemented yet. Raw-flash stores stay read-only in v1 until `D2` ratifies `JOURNALED-ATOMIC` (item c) and items f, h, k, l, m and n land; items i and j are accepted (Sections 6.2, 12).
- **Scope**: One capability-native hardware layer for AlienOS across all tiers (`T0`/`T1` embedded, `T2` server, `T3-Wasm` browser, `T3-HW` desktop, plus the pre-kernel `BOOT-STAGE1` profile): (1) **Universal Device Brokers** for trusted time, hardware entropy feeding the crypto-owned CSPRNG, watchdog/power, root-of-trust devices and sensors; (2) a bare-metal **embedded HAL** (UART, SPI, I2C, GPIO, DMA) whose raw SPI-NOR/SPI-NAND `FsBackend` upholds the AlienFS `AOSB`/`AOSK` erase-evidence and power-loss rules through a journaled crash-atomic erase and exact program-attempt tracking; (3) **real-metal Ring-3 drivers** confined by an IOMMU (NVMe, USB xHCI + HID boot protocol) over ACPI static tables, PCIe, Intel VT-d and Arm SMMUv3, plus the Arm64 platform core (DTB, GICv3, generic timer, PSCI); and (4) **Proven Device Access** (`lib/os_dev_access.aln`, normative source in Appendix D), 28 pure scalar `fx*` roots mechanically extracted by `build/alien-lean` into `OsDevAccessExtracted.lean`, with the theorems of Section 4.5 to be proved in `OsDevAccessSafety.lean` + `OsDevAccessObligations.lean` + `AlienOsDevCert.lean` (Section 1.3 states what is validated today).
- **Builds On**:
  - [`docs/ALIEN-FS-PROVEN-ACCESS-DESIGN.md`](ALIEN-FS-PROVEN-ACCESS-DESIGN.md) (v42.0): `FsBackend` (Section 6.1), the erase-evidence invariant (Section 1.2), `AOSB`/`AOSK` mount tables and rollover (Section 5.1), the NOR dirty-tail rule (Section 5.2), `DomainState` and the DMA rule (Section 3.1), quarantine (Section 3.2).
  - [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md) and [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md): Layer-0 frame/IOMMU/IPC primitives, the 15 syscalls, the error registry and `os-trap` in [`lib/os_sys.aln`](../lib/os_sys.aln), domain crash custody (Section 6.4).
  - [`docs/ALIEN-S.md`](ALIEN-S.md): checked MMIO accessors and fences; [`docs/ALIEN-OS-BOOT.md`](ALIEN-OS-BOOT.md) and [`docs/ALIEN-OS-SMP-NET.md`](ALIEN-OS-SMP-NET.md): the shipped KVM guests this layer generalizes.
  - Companion drafts in their own reviews, which evolve independently (cited by name, section and mechanism, not by revision; linked once they land): AlienOS Networking (`docs/ALIEN-OS-NETWORKING-DESIGN.md`: global lock order Section 4.1, TLS policy Sections 6.1/6.3, link rules Section 6.6, NIC data path and teardown Sections 7.1-7.2, power transitions Section 7.5), the desktop shell design (`docs/ALIEN-OS-DESKTOP-SHELL-DESIGN.md`: input router, consent, media broker, capture permits) and the boot/package/keystore design (`docs/ALIEN-OS-BOOT-PKG-KEYSTORE-DESIGN.md`: keystore backend, OTP and TPM use, trial boots, domain ranges).
- **Hard Boundaries**:
  - **`CRYPTO_HITS = 0`**: zero edits to crypto-owned files (`lib/crypto*`, `lib/acr_tls*`, `lib/acr_quic_crypto.aln`, `lib/asn1.aln`, `lib/webauth.aln`, `tools/ir_verify/xa_irv_ct*`, `bench/verify/crypto/`). The DRBG, conditioning, AES-SIV-CMAC and TLS exporter are requested from the crypto owners (`D5`); Roughtime reuses `ed25519-verify` and `sha512` from [`lib/crypto.aln`](../lib/crypto.aln) read-only; fingerprints use the zero-import builtin `sha256`.
  - **No compiler or kernel-core edits**: every ISA intrinsic, freestanding target, PAL hook and kernel change is a named dependency (`D4`); HW-HAL tracks never edit `src/`.
  - **Wave R0 (0 waivers)**: `lib/**/*.aln <= 2,000` LOC, tools `<= 3,000` LOC, functions `<= 150` LOC with adjacent `;;` docblocks; no legacy experimental-tier paths or imports; 100% ASCII.

---

## 0. Round-11 Resolution Map

Reviewers are labeled `A`, `B` and `C` as in earlier rounds, with their Round-11 finding numbers.

| Round-11 finding (reviewer) | Resolution in v1.12 |
| :--- | :--- |
| No writable target after two clean cuts (A H2, B H1, C C1) | Step 1 protects only `K` and the anchor (the newest journal that carried an operation), so `N_j >= 3` always leaves a target; Step 3 then erases every older started segment (Section 6.2) |
| One lost `START` block plus erase cuts elects a stale journal (A C1, C H1) | A `START`-only segment counts only with both `START` copies; a completed erase with good status leaves its block erased (a qualified relation), so a lane-B leftover can never start a segment (Section 6.2) |
| `FORMAT` spare cleanup (A H1, B L1, C M1) | Old remap targets are not erased by `FORMAT`; `media_history` records that copies may survive (Section 6.2) |
| NVMe fallback (A H3, B L5, C M2) | Unsupported revisions and reserved combinations refuse writable mode; `NABSPF` decoded zero-based (Section 7.4) |
| Power fence undone by a respawn (A H4) | The transition latch denies every attach, respawn, context-enable and bus-master-enable path until the platform action (Section 5.4) |
| DMA ordering (A H5, B L8) | Release barrier before every doorbell, acquire barrier after every phase bit; coherent DMA and queues required, non-coherent memory only for the kernel's embedded path (Section 7.3) |
| Kernel NIC authority (A H6) | A signed `dom_id = 1` DMA row per NIC group; Root 5 evaluated with the kernel as caller, owner and holder; beneficiary in the loan record (Sections 4.6, 7.8) |
| TPM hand-off (A H7, B L3, C L1) | `phEnable = 0` readback only; sessions bound to `B_idx` and `cpHashA`; anchor slots and UDS unused by the boot design's v1 (Sections 5.5, 12) |
| Medium and low items (A M1-M10, A L1-L4, B L2, B L4, B L6-L7) | `AOSW1` logical mirrors with the pinned map; vectors retired until reset; display-only `TimePage` reads; scoped oracle; budgets as `BootHandoff` fields; per-operation milestones; both-copy wipe evidence; board-map coherency; manifests; joint fixture; `SensorPermitLock`; OTP count bound (Sections 3.1, 4.2-4.3, 5.2-5.6, 6.5, 7.5, 7.7, 11-13, B.5-B.6) |

---

## 1. Thesis, Trust Model, Proof Boundary & Non-Goals

### 1.1 Why a Capability-Native HAL

POSIX-era hardware access (`/dev` nodes, `ioctl`, `mmap` of device files, in-kernel drivers in one address space) creates five failures AlienOS removes by construction:

1. **Ambient device authority**: every MMIO window, interrupt vector, DMA window and device-class service is a kernel-held capability (`DevCap`) with lineage, epochs and attenuation (Section 4); a domain without one cannot name, probe or touch a device.
2. **Drivers inside the TCB**: on the real-metal profiles (`T2`, `T3-HW`), every DMA-capable driver runs as a Ring-3 domain whose DMA is confined by an IOMMU domain, whose interrupts are remapped, and whose only outputs are IPC frames to one broker (Section 7). Section 1.2 states exactly what a compromised driver can and cannot do. Embedded profiles keep their drivers in the kernel, and `T3-Wasm` reaches devices through host bridges; both boundaries are stated per profile (Section 3.1).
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
  - VM snapshots, clones and warm resets: without `D4g`'s resume barrier and fresh-entropy handoff, no DRBG clone safety is claimed; cold boots rely on fresh physical sources (Section 5.3).
  - A NAND program failure whose `BAD` record is cut off by a power loss leaves that block in service until it fails again (reliability only; `E1`..`E5` still hold, Section 6.4).
  - Loss of both copies of the final relied-upon journal record, of both slot-0 copies of the newest started snapshot, or of a stable snapshot the high-water mark must see (any of which can let an older candidate win silently); each needs failures in two fault locations, which is a copy-loss residual rather than a claim of statistical independence (Section 6.2).
  - Repeated `boot_index` values after a storage rollback on boards without a hardware boot counter (`D1`).
  - Re-use of grown-bad blocks after the journal itself was lost (re-detected on failure), and exhausted journal budgets (torn extents after more interrupted reclaim writes than the reserve covers, sequence space, lane slots, spares, pool segments), each ending read-only (Section 6.2).
  - On x86-64, a storm from an untrusted endpoint that ignores its mask bits is stopped host-side by the withheld EOI, which also delays other untrusted groups' interrupts on the designated CPU until the teardown worker runs (availability only, Section 7.7).
  - Latent media failures outside the program, erase and read-stability relations of Section 6.2: ECC and CRC detect them with high probability, not with certainty.

### 1.3 Proof Boundary

- **To be proved in Lean 4** (`make verify-alienhal`, delivered by track `ahal-1`, Section 4.5): every statement `H1`..`H27` over the extracted `_typed` functions of the 28 roots, under explicit `inFix61` hypotheses, plus the manifest properties of the pinned demo profiles (`AlienOsDevCert`).
- **Validated for this revision (evidence, not proof)**: Appendix D compiles under `--caps none --strict-types`; `build/alien-lean` extracts all 28 roots with `_typed` companions and Lean 4.36.0 typechecks the extraction (`0 sorry`); the 116 witnesses of Appendix C.7 hold; 112,000 mutation checks (28 batches) and 136,432 exhaustive small-domain checks of the `H` statements against the compiled roots found no counterexample.
- **Wrapper and protocol invariants (to be tested by the suites of Section 11, not proved)**: that wrappers pass truthful inputs (for example `cert_from` from journal replay, frame ownership, IOMMU capability bits, quarantine state), lock discipline, the quarantine and teardown protocols, journal recovery, broker I/O and the transducer drivers. Section 11 tests them with deterministic models and exhaustive power-cut injection.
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
  - `14..17`: desktop shell domains (`14` display: compositor, input router, window manager, launcher and consent manager; `15` retired, never reused; `16` media broker; `17` ui-decode, a zero-capability decoder sandbox); `18..31` reserved (boot/package design).
  - `32..47`: HW-HAL device domains, ratified by AlienFS (`D1`): `33` timed, `34` entropyd, `35` powerd, `36` inputd, `37` tpm_drv, `40` blk_drv, `41` usb_drv, `46` nic_drv (confirmed by the networking design); `32`, `38`, `39`, `42..45`, `47` reserved.
  - `48..63` reserved and `64..2^20 - 1` installed applications (boot/package design, ratified by AlienFS: allocated by `os_init`, never reused).
  - `>= 2^20`: dynamic domains, which AlienOS core has not yet defined (the networking design keeps browser tabs inside the single `alien-browser` principal). If the core defines them (`D1`), they never appear in boot rows and HW-HAL brokers give them only template caps (Section 5.1); until then the template rows are unused.
- **Boot identity**: every root's `boot` input is the boot design's positive 52-bit `boot_index` (`D1`).
- **Trust binding**: a domain's `untrusted` bit is bound once from the AlienFS `AOSP1` `DomainState`; every `AOSH1` row for that domain must agree (validator `V2`, Section 4.6).
- **Driver-role exclusivity**: a domain holding any `MMIO`, `IRQ` or `DMA` device capability holds no AlienFS capability and no NetCap, and its only IPC endpoints are fixed-format channels to its broker and the kernel, and its `net_recv_ok` is `0` (validators `V4` and `V4b` across `AOSP1`/`AOSN1`/`AOSH1`; the kernel refuses any spawn, respawn or `cap_derive` that would combine the roles). Frames moved into a driver with `sys-ipc-send-move` are never device-mappable (`frame_kind 3`). A domain's role is bound when it is created: changing role needs a fresh generation with an empty capability inventory, and all of a driver's device grants lie in one isolation group (`V4c`). A driver's provenance state therefore stays `(0, 0, 63)`; the bytes its device moves are covered by the trust statements of Section 1.2, not by provenance.
- **Sink bitmask**: the AlienFS v42 names, adopted verbatim by the networking design (`1 LOCAL`, `2 UI-RENDER`, `4 IPC-LOCAL`, `8 NET-LOOPBACK`, `16 NET-EXTERNAL`, `32 AI-AGENT`). HW-HAL defines no sink bit.
- **Capability discipline**: depth-8 chains use the `os-acc-chain-alive` hop encoding (Root 1); flag bits align with `os_access` (`1 ONESHOT`: on broker consent caps it is burned immediately before the side effect and never un-burned, and it is never set on device caps in v1; `4 UNTRUSTED`, sticky); derivation is capped at depth 8 and 128 slots per domain.
- **Locks**: HW-HAL device locks are rank 10, the innermost rank of the shared AlienFS/networking order; HAL code never acquires ranks 1 to 9 and never calls up (Section 4.3).
- **Quarantine and digests**: one single-owner `enter-dev-quarantine` per isolation group (Section 4.3); the device policy is pinned by `AOSH1` (Section 4.6) next to `AOSP1`/`AOSBS1` and `AOSN1`.

---

## 3. Profiles, Modules & Import Closures

### 3.1 Profile Closures

`tests/run_os_hal_modularity_test.aln` checks every closure recursively, runs negative forbidden-import probes, measures linked deltas (`.text`, `.rodata`, `.data`, `.bss` and worst-case stack) on native ELF and `wasm32-web`, and runs the zero-crypto-edit check; unavailable hardware legs print `[SKIP]`. Every native runtime closure also includes `result`, `os_sys` (which brings `str`) and `os_hal_types`; `BOOT-STAGE1` has no `os_sys` and includes only its leaves' own imports; `os_time_auth` brings the read-only `crypto` module and the networking broker API with their closures. `ahal-2a` publishes the manifest schemas and initial HAL and whole-image manifests per base and optional profile; each owning track appends the exact source and linked-symbol closure of its modules (the `crypto` and networking closures included) before its profile can be enabled. The `BOOT-STAGE1` manifest covers the HAL transport closure, distinct from the full signed boot image. The manifests are a release prerequisite, and every zero-byte claim is tied to the artifact it measures. Each list below is the recursive import allowlist of its base profile; optional variants (TPM and OTP on `T2`/`T3-HW`, the `T1-Enc` options) have their own allowlists, and linked deltas are reported separately for the HAL modules and for the whole-system closure.

- **`T0` (`embedded-min`)**: `os_dev_access`, `os_hal_leaf`, `os_hal_core`, `os_hal_uart`, `os_hal_gpio`, `os_time` (monotonic clock, MMIO/CMOS RTC, floor), `os_power` (watchdog, reset; the PCI watchdog adapter lives in `os_hal_pci` and is not in `T0`), and `os_hal_psci` on AArch64. Excluded (`0 B`): flash, SPI, I2C, DMA, `os_rng`, `os_time_auth`, FDT/ACPI/PCI/IOMMU/GIC/NVMe/xHCI/HID/input/TPM/OTP/sensor modules, `os_hal_sim_*`, `crypto*`, `acr_tls*`, UI, browser, DB, touch.
- **`BOOT-STAGE1`** (freestanding pre-kernel image, no domains, no `os_sys` traps): `os_hal_leaf` (with the watchdog-arm leaves), `os_hal_otp` and the `os_hal_tpm` transport (Section 5.5), checked as source imports and as linked bytes. Everything else is excluded.
- **`T1` (`embedded-io`)**: `T0` plus `os_power_xn`, `os_hal_spi`, `os_hal_i2c`, `os_hal_dma`, `os_hal_flash` and the board's `os_hal_spinor` or `os_hal_spinand`; `os_hal_fdt` when the board boots with a DTB; `os_hal_gic` on GICv3 boards. Excluded: `os_rng` (plain `T1` links no crypto, so it offers no CSPRNG), `os_time_auth`, PCI, ACPI, IOMMU, NVMe, xHCI, HID, `crypto*`, UI.
- **`T1-Enc` / `T1-TLS`**: `T1` plus `os_rng` and the crypto-owned DRBG; `T1-TLS` also links `os_time_auth`, and stays non-deployable until a joint profile amendment with networking and boot/package. Optional on either: `os_hal_tpm`, `os_hal_otp`, `os_hal_rot_drv`.
- **`T2` (`server-hw`)**: `os_dev_access`, `os_hal_leaf`, `os_hal_core`, `os_hal_uart`, `os_time`, `os_time_auth`, `os_rng` + DRBG, `os_power`, `os_power_xn`, `os_hal_fdt`, `os_hal_acpi`, `os_hal_pci`, `os_hal_iommu`, `os_hal_gic`, `os_hal_psci`, `os_hal_nvme`; on boards with a TPM or OTP, the optional variant adds `os_hal_tpm`, `os_hal_otp` and `os_hal_rot_drv`. Excluded: xHCI, HID, input, sensor, UI, browser.
- **`T3-Wasm` (`desktop-wasm`)**: `os_dev_access`, `os_hal_types`, `os_hal_core` (which imports `result`, `os_sys`, `os_dev_access` and `os_hal_types`, never the native leaves), `os_time` and `os_power` through host bridges, `os_rng` + DRBG over the host CSPRNG source, `examples/alien_os/web_hal_bridge.mjs`. Excluded (`0 B`): every bus, flash, platform and driver module.
- **`T3-HW` (`desktop-hw`)**: `T2` plus `os_hal_xhci`, `os_hal_hid`, `os_hal_inputd`, `os_hal_sensor`.

### 3.2 Module Inventory, Imports & Wave R0 Caps

| Module | Allowed Imports | Cap |
| :--- | :--- | :---: |
| `lib/os_dev_access.aln` (28 roots, Appendix D) | none | `1,300` |
| `lib/os_dev_profiles.aln`, `lib/os_dev_cert.aln` (policy rows, validator, `AOSH1`, Lean cert emitter) | `result`, `str`, `os_dev_access` (cert also `os_dev_profiles`) | `900` / `700` |
| `lib/os_dev.aln` (Tier-1 typed broker wrappers) | `result`, `os_sys` | `800` |
| `lib/os_hal_types.aln` (pure: `DevOutcome`, `BusOp`, interface record types) | `result` | `400` |
| `lib/os_hal_leaf.aln` (freestanding native leaves: `BusOp` executor, MMIO/PIO and watchdog register leaves) | `result`, `os_hal_types` | `700` |
| `lib/os_hal_core.aln` (registry, interface records, quarantine, installed-authority registry) | `result`, `os_sys`, `os_dev_access`, `os_hal_types` | `1,300` |
| `lib/os_hal_{uart,gpio}.aln` | `result`, `os_hal_core` | `600` each |
| `lib/os_hal_{spi,i2c,dma}.aln` | `result`, `os_hal_core` | `800` each |
| `lib/os_hal_flash.aln` (`AOSEJ2` journal, `FsBackend` adapter, bad-block map) | `result`, `os_sys`, `os_dev_access`, `os_hal_core` | `1,900` |
| `lib/os_hal_{spinor,spinand}.aln` (command sets, SFDP, supported-part tables) | `result`, `os_hal_core`, `os_hal_spi` | `1,000` each |
| `lib/os_time.aln`, `lib/os_time_auth.aln` | `result`, `os_dev_access`, `os_hal_core`; auth also `os_time`, `crypto` (read-only) and the networking broker API | `1,100` / `1,000` |
| `lib/os_rng.aln`, `lib/os_power.aln` (watchdog, reset), `lib/os_power_xn.aln` (consented transitions, quiesce) | `result`, `os_dev_access`, `os_hal_core`; rng also the crypto DRBG (read-only); `os_power_xn` also `os_power` | `1,000` each |
| `lib/os_hal_{fdt,acpi,pci,iommu,gic,psci}.aln` | `result`, `os_hal_core` (pci and iommu also `os_dev_access`) | `1,000` / `1,300` / `1,400` / `1,900` / `900` / `500` |
| `lib/os_hal_{nvme,xhci,hid,sensor,inputd}.aln` | `result`, `os_dev_access`, `os_hal_core` | `1,700` / `1,900` / `700` / `500` / `800` |
| `lib/os_hal_{tpm,otp}.aln` (freestanding transport and fuse leaves) | `result`, `os_hal_leaf` | `900` / `600` |
| `lib/os_hal_rot_drv.aln` (runtime TPM/OTP adapters for `tpm_drv` and the kernel) | `result`, `os_dev_access`, `os_hal_core`, `os_hal_tpm`, `os_hal_otp` | `600` |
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

Every state-changing device or broker operation returns a `DevOutcome`, aligned with `FsOutcome` and `NetOutcome`:

- **`DevOk`**: completed and verified.
- **`DevErrClean`**: rejected before any side effect; a `ONESHOT` cap is not burned.
- **`DevErrReset`**: the burn point was crossed, but Root 23 classifies the operation `NOT-ISSUED` (no command frame reached the device, for example because its deadline expired or a reset or quarantine came first); `ONESHOT` stays burned.
- **`DevErrIndeterminate`**: the operation may have taken effect; `ONESHOT` stays burned and the caller reconciles after recovery.

**Whole-operation classification (Root 23, `H22`)**: an operation is `NOT-ISSUED` only if (a) no mutating command frame of any of its sub-commands may have reached the device (read-only preflight frames such as status reads and blank checks do not count) (SPI: no byte clocked onto the bus; NVMe and xHCI: no doorbell written), (b) no journal record of the operation may be durable (an `INTENT` or `PROG` whose append was attempted counts, even if its readback failed), and (c) it was never delivered to an untrusted driver domain, whose own report of progress is not trusted. It becomes issued at the first positive milestone, the OR of the converses: a command frame may have reached the device, a journal record of it may be durable, or it was delivered to an untrusted driver. Once issued it stays issued for its whole remaining lifetime: the milestone is sticky, so a later veto (power-fail warning, quarantine, deadline) can end it only as issued. For the AlienFS `FsBackend`, `NOT-ISSUED` is the AlienFS `"not-issued"` class (definitive zero FS-visible mutation). Every other failure of a mutating operation is issued; a failed read is never a mutation, and an uncorrectable read is `ErrEccFault`. The parent AlienFS stage is AlienFS's to assign (`D2` item a). The token spelling is frozen with `D2`.

**Trap ABI**: `os-trap` restores the input kernel state whenever a driver reports `ok = nil`. Device service calls and broker requests therefore report only pure, state-free pre-validation failures as failed traps; every outcome that burns a cap, latches quarantine or touches a device is a **successful** trap, `(os-ok kst' payload)`, whose returned kernel state `kst'` is authoritative for burns, quarantine latches and journal state, so the change survives `os-trap`.
  - The payload is exactly `(tag error_token value diag)`: `tag` is `0 DevOk`, `1 DevErrClean`, `2 DevErrReset` or `3 DevErrIndeterminate`; `error_token` is the `os_sys` error token string (empty on success); `value` is the typed per-service success value defined in `lib/os_dev.aln` (mapping handle, `irq` object, IOVA, time interval, random bytes), or `nil` when absent; `diag` is an `i64` diagnostic (for example a PSCI return code) or `0`.
  - Milestones are projected per operation: a read's own execution counts for the read; a mutation's read-only preflight (status reads, blank checks) does not count for it; a durability command (`flush`) is issued at its first frame; a maintenance-only journal rotation is issued at its first pool erase. AlienFS maps them through its Stages 1, 3 and 4 (`D2` item a).
  - The payload is a four-element `vec` with an `i64` tag and a `str` token. Per-tag invariants: `DevOk` has an empty `error_token`; the error tags have a non-empty `error_token` and `value = nil`.
  - Only the trusted wrapper builds the outer `os-trap` vector, and the trusted adapter validates the payload. A malformed payload keeps `kst'`, because effects may have happened, and is reported as `DevErrIndeterminate` with `ERR_STATE`.
  - A failed read is never an AlienFS mutation; the parent AlienFS stage is AlienFS's to assign (`D2` item a). The `dev_*` services accept only callers holding a device capability, except `dev_dma_lend`, which only the kernel-side lender calls (Section 7.3), and every other service is default-deny for driver domains, as for `framed_ro` domains. Broker requests arrive only over their broker channels. A regression through `OsDriver` asserts that a burned slot and a quarantine latch persist after a `DevErrIndeterminate`.

### 4.3 Lock Order, Reservations & Single-Owner Quarantine

- **Shared order**: HW-HAL device locks are rank 10 of the single AlienFS/networking order (networking Section 4.1). Inside rank 10: **`PowerResLock -> PetLock -> DevCoordinator -> DevDeliveryGate -> DevQueueBarrier[group, q] -> InstallLock[group] -> FrameLock -> DmaMapLock -> IommuLock[unit] -> IrqChipLock -> HwRegLock[dev]`** (any path may skip; never invert). `PetLock` serializes every hardware watchdog pet with transition admission (Section 5.4). The desktop design's `PermitLock` is a kernel leaf taken after any of these, under which nothing else is acquired: receipt burns and every receipt invalidation run under it (desktop `P8`). `SensorPermitLock`, the per-sensor capture-permit guard (Section 5.6), is another such leaf, never held together with `PermitLock`.
- **Composition**: storage and network I/O enter HW-HAL holding their own locks (AlienFS `Log/AOSB`; networking `IfcQueueLock[ifc, q]`) and take only shared `DevDeliveryGate` and the locks below it. HW-HAL never acquires a rank 1 to 9 lock, never calls up while holding a HW-HAL lock, and posts completions to driver event queues delivered by IPC. Management paths (attach, reset, quarantine, teardown, power transitions) hold no rank 1 to 9 lock.
- **Wait rules**:
  - Under ranks 4 to 8 no HW-HAL call waits on a device; the only call made there is `dev-dma-freeze(dom, gen)` under `DomainProvLock` (rank 8), which in v1 only sets `dma_frozen[dom, gen]` in `O(1)`. It needs no unmapping because no application frame is device-mapped and driver-role domains never receive AlienFS or network data (Section 2).
  - Under networking's rank-9 `IfcQueueLock`, HW-HAL calls are non-blocking ring and doorbell operations only.
  - The AlienFS storage path is the one path that waits on a device while holding a rank-9 lock (`Log/AOSB`, as AlienFS v42 specifies media I/O under it). Each such wait is bounded by a deadline (supported-part table or device registers) and polls the group's quarantine latch. Networking's `K5` carves out this path (accepted, `D3`).
  - Locks held across a bounded wait are limited:
    - An I/O device wait holds at most shared `DevDeliveryGate` and `DevQueueBarrier[group, q]`.
    - The IOMMU invalidation-completion poll holds `IommuLock[unit]` and nothing below it.
    - No other rank-10 lock (`PowerResLock`, `DevCoordinator`, exclusive `DevDeliveryGate`, `InstallLock`, `FrameLock`, `DmaMapLock`, `IrqChipLock`, `HwRegLock`) is held across any wait.
  - Management paths (power, teardown, reset) latch state under their lock, release it, wait, and revalidate after waking. Quarantine latches first and only then drains, so waiters observe the latch, end with the Root 23 classification and release.
- **Reservations**: an I/O submission is reserved while it holds shared `DevDeliveryGate`, observes its isolation group in state `RUNNING`, and holds `DevQueueBarrier[group, q]`; exclusive `DevDeliveryGate` drains earlier reservations.
- **`enter-dev-quarantine(group)`**: the first detector (IOMMU fault interrupt, device fatal status, watchdog miss, interrupt storm, ring invariant violation) wins one atomic transition of the group's state from `RUNNING` or `DRAINING` to `QUARANTINING` and becomes the single owner; later detectors observe `QUARANTINING` and return. Interrupt and fault context does only lock-free work: it latches the transition, masks the group's vectors at lock-free mask points (MSI-X vector-control writes in the kernel-owned table, GIC `ICENABLER` bits) and queues the teardown worker. The worker runs the staged teardown of Section 7.7 holding no rank 1 to 9 lock, including every remapping-entry change, invalidation and wait for in-flight handlers, after draining installer claims (Section 7.3). Only the respawn protocol returns the group to `RUNNING`.

### 4.4 The 28 Extracted Roots

The roots are pure scalar `fx*` functions with zero imports (`--caps none --strict-types`), at most 32 arguments, and every argument a root uses is range-checked inside it. Root 8 ignores the focus and shell inputs on desktop profiles and the router input elsewhere, and off desktop it needs only the shell id for SAK and only the focus id otherwise. Some facts are wrapper inputs (projections) the roots take on trust: focus, leases and physical origin (Root 8), vector identity (Root 6 narrows only counts), frame ownership, and journal-derived `cert_from` and DONE physical blocks. Appendix D is their normative source: it compiles under `--caps none --strict-types`, `build/alien-lean --roots` extracts all 28 with `_typed` companions (45 extracted definitions including helpers), and Lean 4.36.0 typechecks the extraction (`0 sorry`).

| Root | Decides |
| :--- | :--- |
| 1 `os-dev-chain-alive` | depth-8 ancestor chain, identical to `os-acc-chain-alive` |
| 2 `os-dev-lifecycle-ok` | live cap: active, ancestors, boot, owner, generation, device and slot epochs, lease, not quarantined |
| 3 `os-dev-mmio-map-ok` | page-granular BAR mapping inside a window that ends within 52 bits, permission subset, disjoint from the MSI-X table/PBA pages, no finite lease (as for Roots 4-5) |
| 4 `os-dev-irq-allowed-core` | vector bind/mask/ack; an untrusted or `REQUIRE-IR` MSI needs remapping and blocked compatibility format |
| 5 `os-dev-dma-map-allowed-core` | IOMMU mapping: page-granular IOVA containment, permission, frame kind `0`/`2`, caller provenance, isolating IOMMU |
| 6 `os-dev-derive-allowed-core` | monotonic derivation of MMIO, IRQ or DMA caps only; no `ONESHOT` parent or child; no finite lease; no `RESET`/`ADMIN` ops to untrusted targets |
| 7 `os-dev-blk-range-ok` | one NVMe command of `count = NLB + 1` LBAs inside the store range |
| 8 `os-dev-input-route-ok` | events only from authorized devices, except non-SAK keyboard events during desktop lock bootstrap; desktop: every event to the input router; otherwise SAK to the shell, other events to focus |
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
| 28 `os-consent-ok` | consent-bound request burn: live caller-held `ONESHOT` cap, argument binding, live minter instance, display epoch and consumer incarnation, no lock fence, unexpired |

### 4.5 Lean 4 Theorems & Witnesses

Every theorem carries `inFix61` hypotheses on every `Int` parameter and is stated over the extracted `_typed` functions; `OsDevAccessObligations.lean` checks statement types; `0 sorry`, `-DwarningAsError=true`, name-matched `#print axioms`.

| Theorem | Statement |
| :--- | :--- |
| **`H1_dev_lifecycle_deny`** | If any Root 2 condition fails, Roots 2-6 return `false`. |
| **`H2_chain_alive_exact`** | Root 1 is `true` iff `0 <= depth <= 8`, hops below `depth` are `31` and hops at or past it are `0`. |
| **`H3_mmio_map_confinement`** | Root 3 `true` implies `lease_exp = 0`, `win_off + win_len <= ACC_MAX_ID`, `cap_kind = 0`, `req_perm in {1, 3}` within `cap_ops`, page alignment, `win_off <= map_off`, `map_off + map_len <= win_off + win_len`, and disjointness from `[msix_lo, msix_hi)`. |
| **`H4_irq_remap_required`** | Root 4 `true` implies `lease_exp = 0`, `0 <= vec_idx < irq_count` and (`is_msi = 1` and `cap_flags &&& 20 != 0`) `=> ir_enabled = 1 && cfi_blocked = 1`. |
| **`H5_dma_frame_confinement`** | Root 5 `true` implies `lease_exp = 0`, `frame_holder = caller_dom`, `frame_kind in {0, 2}`, `len >= 4096`, page alignment, `iova_lo <= iova`, `iova + len <= iova_hi`, `perm` within `cap_ops`, and `cap_flags &&& 4 = 4 => iommu_ok = 1`. |
| **`H6_dma_provenance`** | Root 5 `true` implies `frame_kind != 1`, (`frame_kind = 0 => frame_owner = caller_dom && owner_hwm <= 1 && owner_sinks = 63 && owner_frozen = 0`) and (`frame_kind = 2 => frame_owner = 1`). |
| **`H7_dev_derive_monotonic`** | Root 6 `true` implies `p_flags &&& 1 = 0`, `c_flags &&& 1 = 0`, `p_kind in {0, 2, 3}`, `c_kind = p_kind`, `lease_exp = 0`, `c_lease = 0`, op, window and vector-count narrowing, sticky flags, untrusted target `=> c_flags &&& 12 = 12 && c_ops &&& 48 = 0 && (c_kind = 2 => c_flags &&& 16 = 16)`, `c_depth = p_depth + 1 <= 8`, `dom_slots < 128`. |
| **`H8_blk_range_confinement`** | Root 7 `true` implies `cap_lo <= lba`, `lba + count <= cap_hi <= ns_lbas` and `1 <= count <= 65536`. |
| **`H9_input_trusted_path`** | Root 8 `true` implies a cap marked active and held by `target_dom` in the live boot (lease and ancestry are wrapper inputs), `dev_quarantined = 0`, `dev_epoch_ok = 1`, (`dev_authorized = 1` or (`desktop = 1`, `lock_bootstrap = 1`, `dev_is_kbd = 1`, `event_sak = 0`)), (`desktop = 1 => target_dom = router_dom`) and (`desktop = 0 => (event_sak = 1 => target_dom = shell_dom) && (event_sak = 0 => target_dom = focus_dom)`). |
| **`H10_time_no_downgrade`** | Root 9 `true` implies `src_q >= cur_q`, `src_q = 3 => quorum_ok = 1`, `s_hi >= floor`, and for `src_q = cur_q` a non-empty `[max(cur_lo, s_lo, floor), min(cur_hi, s_hi)]`. |
| **`H11_time_merge_sound`** | Root 9 `true` implies `0 <= Root 10`, `Root 10 <= Root 11`, `Root 10 >= floor`, and for `src_q = cur_q` also `Root 10 >= cur_lo` and `Root 11 <= cur_hi`. |
| **`H12_time_widen_sound`** | Every non-negative Root 12 result is `>= floor`; for `e1 <= e2` with both Root 12 results non-negative, the first is `<=` the second; when Roots 12 and 13 are both non-negative, `lo <= hi` and `floor <= hi`, then Root 12 `<=` Root 13. |
| **`H13_cert_conservative`** | Root 14 `true` implies `q >= min_q >= 2`, `not_before <= now_lo` and `now_hi <= not_after`. |
| **`H14_rct_exact`** | Root 15 equals its specification: `-1` on invalid input or when `same = 1 && count + 1 >= cutoff`, `1` when `same = 0`, else `count + 1`. |
| **`H15_apt_exact`** | Root 16 equals its specification, with failure (`count + match >= cutoff`) checked before the window reset (`pos + 1 = window`). |
| **`H16_rng_release_gate`** | Root 17 `true` implies `seed_bits >= 256`, `credited_healthy = 1`, `0 <= reseed_ctr < reseed_max`, `drbg_boot = live_boot`, `gen_match = 1`, `quarantined = 0`. |
| **`H17_wdt_alive_exact`** | Root 18 is `true` iff its inputs are valid and `now_ms - last_hb_ms <= period_ms + grace_ms`. |
| **`H18_wdt_no_zombie_pet`** | Root 19 `true` implies `crit_alive = crit_total`, `tick_advanced = 1`, `transition_pending = 0`, `quarantined = 0`, and (`trial_pending = 1 => trial_progress = 1`), (`trial_pending = 0 => powerd_alive = 1`). |
| **`H19_power_admit`** | Root 20 `true` implies `cap_active = 1`, `cap_owner = caller_dom`, `cap_gen = caller_gen` and `cap_boot = live_boot` (all positive), `kind in {1, 2}` within `kind_mask`, `transition_pending = 0`, and `oneshot_required = 1 => cap_oneshot = 1 && binding_ok = 1`. Ancestry, lease liveness and the manifest's `oneshot_required` are wrapper premises, not Root 20 inputs. |
| **`H20_power_commit`** | Root 21 `true` implies all three quiesce flags, or `force = 1 && caller_dom = 1 && deadline_passed = 1`. |
| **`H21_flash_discipline`** | Root 22 `true` implies `prog_unit <= ppage <= erase_blk`, the range lies in the partition and outside `[wp_lo, wp_hi)`; `PROGRAM` and `INVALIDATE-PROGRAM` stay inside one program page (`off mod ppage + len <= ppage`); `PROGRAM => blank_cert = 1 && in_erase = 0`; `INVALIDATE-PROGRAM => in_erase = 1 && reprog_ok = 1 && erase_no_rev = 1`; every mutating op `=> power_fail = 0 && quarantined = 0 && read_only = 0`. |
| **`H22_outcome_classification`** | For valid inputs Root 23 is `1` iff `any_started = 0 && jrec_maybe_durable = 0 && delivered_untrusted = 0 && all_ok = 0`; `0` implies `any_started = 1 && all_ok = 1`; `3` implies `op = 1 && ecc_uncorr = 1`. |
| **`H23_blank_cert_conservative`** | Root 24 `true` implies `reads_erased = 1`, `ecc_clean = 1`, `blk_state in {0, 1}`, (`blk_state = 0 => cert_from = 0`), (`blk_state = 1 => cert_from >= 1`) and `cert_from <= unit_idx < units_per_blk`. |
| **`H24_journal_step`** | Root 25: every non-negative result has `1 <= units <= 32768`; a non-negative `PROG(a, b)` result is `OPEN` with `cert_from = b` and requires `blk_state <= 1` and `old cert_from <= a < b <= units`; `DONE` succeeds only from `PENDING` and yields `FRESH` with `0`; `INTENT` (with `a = b = 0`) yields `PENDING` with `cert_from = units` from every valid state; `BAD` (with `a = b = 0`) yields `BAD` with `cert_from = units` except that `PENDING` stays `PENDING`; a non-negative result requires `blk_state = 1 => cert_from >= 1`; any other kind, and any `PROG` with `a < cert_from`, yields `-1`. |
| **`H25_otp_monotone`** | Root 26 is `true` iff `1 <= capacity <= 65535` and `0 <= cur <= value <= capacity`. |
| **`H26_sensor_indicator`** | Root 27 `true` implies `channel_alive = 1`, `permit_boot = live_boot`, `permit_sensor = sensor`, `permit_sess = sess`, `permit_power_epoch = live_power_epoch`, `now_ms < permit_expires_ms`, (`led_class = 1 => led_readback = 1`) and (`led_class = 0 => ui_indicator = 1`). |
| **`H27_consent_bound`** | Root 28 `true` implies `cap_active = 1`, `cap_holder = caller_dom`, `cap_gen = caller_gen`, `cap_boot = live_boot`, `cap_oneshot = 1`, `binding_ok = 1`, `minter_gen = live_minter_gen`, `consent_epoch = live_consent_epoch`, `consumer_gen = live_consumer_gen`, `lock_ok = 1` and `now_ms < expires_ms`. |

`H14` and `H15` equal their specifications on all inputs (invalid inputs give `-1`). "Valid inputs" in `H17` and `H22` means the root's own validity conjuncts hold (the range conjuncts of Root 18, and the first `cond` test of Root 23); the theorems quantify over exactly those inputs. The quality-0 interval `[floor, ACC_MAX_ID]` is a wrapper invariant, not something Root 9 checks.

**Witnesses**: Appendix C.7 lists 116 tuples covering all 28 roots, each checked against the reference source: every boolean root has an accepting tuple and a rejecting tuple differing in one or two fields, every integer root has tuples for its valid and `-1` branches, and the Round-1 counterexamples to `H11` and `H25` are included as rejecting tuples. `OsDevAccessObligations.lean` evaluates them `by decide` on the `_typed` functions, which shows every root's premise is satisfiable. Accepting witnesses exist for the branches listed in C.7, for example `frame_kind 2`, trusted and untrusted interrupt derivations, Root 22 `READ` and `ERASE`, Root 15's reset branch, LED classes `0` and `2` and non-desktop focus routing; other branches are covered only by the fuzz and exhaustive checks. The tuples are examples, not proofs, and scalar results establish nothing about journal persistence, frame identity, heartbeat truth or input provenance.

### 4.6 `AOSH1` Policy Fingerprint, Validator & Demo Profiles

- **Contents**: device grants, broker grants (including dynamic-domain template rows with `dom_id = 0`), time sources, entropy sources, watchdog clients, storage partitions and platform constants (Appendix B.1). `aosh1 = sha256(AOSH1_wire)` with the builtin `sha256`.
- **Validator (boot minter and `os_dev_cert`, every rule fail-closed with `ERR_ARG`)**:
  - `V1` structure: wire version `5` (sensor rows with `kind` and `flags`; earlier versions' vectors are void), rows sorted by their keys with no duplicates, string and count bounds of Appendix A.
  - `V2` trust: one `untrusted` value per `dom_id`, equal to the `AOSP1` `DomainState` value; minting fails closed when any row names a domain other than `1` and the `AOSP1` table is absent; `dom_id = 0` only in broker template rows; every other `dom_id` in `2..DYN_DOM_BASE - 1` (`DYN_DOM_BASE` defaults to `2^20` when the constant is absent), so no static row names a dynamic domain (kernel-resident devices appear only as `dom_id = 1` partitions and, for NIC groups, as the kernel's `dom_id = 1` DMA mapping-authority rows of Section 7.8); reserved and unassigned registry IDs (`15`, `18..31`, the unassigned HAL IDs `32`, `38`, `39`, `42..45` and `47`, and `48..63`) are refused, and no device or broker row names the zero-capability `ui-decode` (`17`).
  - `V3` device grants: every selector form (PCI, DT, ACPI, static) resolves to exactly one device of the row's class, whose service is the one the class names. Base plus offset never overflows the device's physical aperture. `cap_kind in {0, 2, 3, 4}` for every domain other than the kernel (no PIO or ADMIN rows), with operations limited per kind (`MMIO`: `READ`, `WRITE`, and `RESET` only for trusted domains, since mapping is implied by the kind; `IRQ`: `IRQ`; `DMA`: `READ`, `WRITE`, `MAP`; `CLASS`: `READ`, `WRITE`); untrusted grants carry `flags &&& 12 = 12` and never `op_mask &&& 48`; IRQ grants to untrusted domains carry `REQUIRE-IR`, and on x86-64 the untrusted vectors bound to one designated CPU total at most 16; DMA rows require `DMA_RESET_QUALIFIED = 1` and never name `nic_drv` (`dom=46`), and a `dom_id = 1` DMA row is admitted only as the mapping authority of one NIC group; DMA windows are non-empty, page-aligned and disjoint from the x86 interrupt window `0xFEE00000..0xFEEFFFFF`; MMIO windows are page-aligned.
  - `V4` driver-role exclusivity: a `dom_id` with any MMIO, IRQ or DMA grant has no `AOSP1` `AppGrantSpec` and no `AOSN1` `NetGrantSpec` rows, `net_recv_ok = 0`, and no broker grant other than `TIME` `READ-MONO`.
  - `V4b` driver channels: such a domain's IPC endpoints are exactly its broker channel and the kernel; boot images create no other channel to it, and the kernel refuses later ones.
  - `V4c` one group per driver: all grants of one domain resolve to functions of one isolation group.
  - `V5` broker grants (op masks and identifiers validated per broker, not only by width): `POWER` and `TIME` `SET` only to the input router (`dom=14`, desktop profiles) or `init` (`dom=2`, other profiles), always `ONESHOT-REQUIRED`; `INPUT` only to the input router (desktop) or the shell (other profiles), `ONESHOT-REQUIRED` whenever `AUTHORIZE` is granted; template rows only for `TIME` (`ops <= 3`, flags `UNTRUSTED|COARSE`) and `RNG` (flag `UNTRUSTED`, quota `<= 1,048,576` B/s).
  - `V6` sources: `AUTH` time sources carry a non-zero 32-byte key, and distinct `operator` IDs name distinct keys and hosts; raw noise sources (`MMIO-TRNG`, `JITTER`) carry the Section 5.3 RCT and APT cutoffs recomputed from their credited min-entropy; every other source carries the stuck-output RCT cutoff `2` and no APT, except `BOOT-SEED`, which carries no cutoffs and no credit, and `RESTORE-SEED`, which carries no cutoffs and is credited only on platforms qualified for `D4g`'s authenticated handoff.
  - `V7` partitions: page- and erase-block-aligned, outside every write-protected range, with an evidence class allowed for the media type; `grant_id = 0` iff `dom_id = 1`. Overlap, write protection and one store per controller are checked on the resolved physical identity (PCI function and `nsid`, or flash chip and offset), never on grant IDs. Writable store partitions pin a non-zero `media_id` (NVMe NGUID, or EUI-64 zero-extended; SPI flash factory unique ID zero-extended), so a replaced medium needs explicit re-provisioning. Each raw-flash store has exactly one `HAL-RESERVED` partition on the same chip that holds its journal pool. Its geometry is signed: `n_logical` in the store row, and `N_j` and `jseg_blocks` in the reserved row. Spare blocks come from the store partition's own good blocks beyond `n_logical`, and `usable-bytes` excludes them. All extents are disjoint and resolved against the discovered topology.
  - `V8` constants: only known keys, each within its range (Appendix A).
  - `V9` binding: PCI grants pin a BDF selector with a present bit (`match_b = 2^32 | segment << 16 | bus << 8 | device << 3 | function`, so `00:00.0` is expressible); every grant of one `dom_id` and BDF binds the same discovered instance; the boot-resolved topology and the IOMMU mode go into a boot audit record.
  - `V10` the device flag `ONESHOT` is never set on a boot grant (and Root 6 never adds it).
  - `V11` watchdog rows: every driver-role domain has a watchdog row, non-critical with action `RESTART-DOMAIN` (period and grace `500` ms for `nic_drv`, whose fault trigger the networking design fixes), and `os_init` has a critical row.
  - `V12` sensor rows: each `SensorSpec` resolves to exactly one discovered device of its `kind` (`SENSOR` or a speaker endpoint); `dom_id = 16` with a matching grant; `led_class` equals the board map's indicator wiring; and each `flags` bit (`capture_cut_qualified`, `indicator_takeover_qualified`, and for speakers `output_confined_qualified`) is set only when the supported-board table in the signed image names that device as qualified for it.
  - Authenticity: the boot minter accepts an `AOSH1` table only when its digest equals the boot design's signed `AOSU1.aosh1` (`D7`); a mismatch fails before any device capability is minted or device DMA is enabled. An all-zero `AOSU1.aosh1` is accepted only on `T0`/`T1`, whose `AOSH1` is bound at build time inside the signed image.
- **Certified properties (`AlienOsDevCert.lean`)**: `manifest_untrusted_drivers_flagged`, `manifest_no_admin_to_untrusted`, `manifest_driver_role_exclusive`, `manifest_files_zero_device_grants` (`dom=3`), `manifest_alienpic_zero_device_grants` (`dom=6`), `manifest_browser_zero_device_grants` (`dom=5`), `manifest_dynamic_template_untrusted_coarse`, `manifest_power_router_oneshot`, `manifest_writable_store_media_pinned`, `manifest_dma_requires_reset_qualification`, and both demo digests as named constants. They certify the pinned rows; IOMMU presence is checked at boot (Root 5 `iommu_ok`).
- **Demo profiles** (Appendix C.1):
  - **`T3-HW` x86-64** (`aosh1_demo_t3hw`, 1,222 B): `blk_drv` (`dom=40`) holds NVMe BAR0 `[0, 0x2000)` at BDF `00:04.0`, two remapped vectors and a 64 MiB DMA window; `usb_drv` (`dom=41`) holds xHCI BAR0 `[0, 0x3000)` at BDF `00:05.0`, one vector and a 16 MiB DMA window (both windows assume the MSI-X table and PBA sit above them; binding fails closed otherwise); `files`, `alien-browser` and `alien-pic` hold time and RNG; the input router `dom=14` alone holds input, time `SET` and power, each `ONESHOT-REQUIRED`; `timed` holds the `RngCap` for its Roughtime nonces; drivers heartbeat every 500 ms with 500 ms grace, and `os_init` is a critical client; the platform constant `DMA_RESET_QUALIFIED = 1` states the demo's assumption that every reset source stops and drains DMA; the template rows (coarse untrusted time, a 64 KiB/s RNG quota) stay unused until the core defines dynamic domains; the AlienFS store is 256 MiB of NVMe namespace 1 (pinned `media_id`) with `512 B` program units and `TWO-PHASE` erase; the Roughtime source pins its dialect.
  - **`T1-Enc` AArch64 SPI-NOR board** (`aosh1_demo_t1enc`, 486 B): all drivers kernel-resident; a 6 MiB AlienFS partition on an 8 MiB non-ECC NOR (pinned `media_id`) with `JOURNALED-ATOMIC` evidence (read-only until `D2` ratifies the class, Section 6.2), a 1 MiB HAL-reserved journal region (`N_j = 16`, `jseg_blocks = 4`, signed), bootloader range `[0, 0x100000)` write-protected; a raw-byte TRNG credited at 2 bits per byte with RCT cutoff `11` and APT cutoff `178`; `os_init` as a critical watchdog client; no `AUTH` time source.
  - Both digests are content-hash vectors; validator admission is tested by the joint fixture of Section 11 item 7.

---

## 5. Universal Device Brokers

### 5.1 Broker Model, Capabilities & Consent

- A broker is a trusted service with one pure decision core and tier adapters: kernel-resident on `T0`/`T1`, Ring-3 domains `33..36` on `T2`/`T3-HW`, the kernel worker on `T3-Wasm`. The decision code is byte-identical across tiers.
- **Broker capabilities** (`TimeCap`, `RngCap`, `InputCap`, `PowerCap`) are minted at boot from `BrokerGrantSpec` rows and exchanged over Layer-0 IPC channels; no Layer-0 syscall is added and `lib/os.aln` is untouched (typed wrappers live in `lib/os_dev.aln`). They are non-delegable in v1. When `init` spawns a dynamic untrusted domain, each broker mints that domain's template caps (rows with `dom_id = 0`) bound to its `(dom_id, gen, boot_id)`.
- **Encodings**: `broker` `1 TIME` (ops `1 READ-MONO`, `2 READ-WALL`, `4 SET`), `2 RNG` (op `1 READ`; `quota` in bytes per second), `3 INPUT` (ops `1 RECEIVE`, `2 AUTHORIZE`), `4 POWER` (ops `1 REBOOT`, `2 POWEROFF`); `flags` `1 ONESHOT-REQUIRED` (applies to `SET`, `AUTHORIZE`, `REBOOT`, `POWEROFF`), `4 UNTRUSTED`, `32 COARSE` (time only).
- **Consent binding (Root 28, `H27`)**: a request needing `ONESHOT-REQUIRED` presents a `ONESHOT` cap minted for that single request by the input router `dom=14` after its secure-overlay confirmation (desktop profiles), or by the kernel for `init` (other profiles). The cap binds `(boot_id, action, consent_id, sha256(canonical args), minter_gen, consent_epoch, expires_ms)`: the minting instance's generation, the display epoch in which the decision was confirmed, and an expiry (the desktop uses `decided_ms + 5,000 ms`). The burn is one kernel receipt-burn transaction. It runs under the desktop's kernel leaf `PermitLock`, taken after the consumer's HAL guard (for power, `PowerResLock` then `PetLock`) and under which nothing else is acquired, so it is serialized with every invalidator of the receipt or its target, each of which also runs under `PermitLock`: the desktop's lock fence, consumer or minter restart, target-generation change, and display epoch change (`D4i`). In it, the kernel:
  1. recomputes the digest (`binding_ok`);
  2. evaluates Root 28 against the live minter generation, display epoch, consumer incarnation (`powerd`, `timed` or `inputd`), lock state (`lock_ok = 1` only before the lock fence begins) and `now_ms`;
  3. for power requests, feeds the result to Root 20 as `binding_ok`;
  4. burns the cap; the consumer then performs the side effect.

  A cap burned before the lock fence may complete after it; none burns after it.

  A consent minted by a crashed or restarted router instance, confirmed in a display epoch that has since ended, or stale is therefore void, and every cap is single-use. The desktop's own trusted-confirmation path accepts only authorized live input (Section 7.5, `D6`).
- Every broker request returns a `DevOutcome` through the trap ABI of Section 4.2.

### 5.2 Trusted Time (`os_time`, `os_time_auth`)

- **Monotonic clock**: one boot-local `mono_us` (52-bit, about 142 years) from the invariant TSC (`CPUID.80000007H:EDX[8]`; frequency from `CPUID` leaf `0x15` or the VMM-provided `tsc_khz`; per-CPU offsets checked at bring-up), the Arm generic timer, or the host on `T3-Wasm`. When the invariant TSC is absent, its frequency is unknown or the offset check fails, `mono_us` comes from the HPET main counter (64-bit mode) or the ACPI PM timer extended in software, and `TimePage` raw counter fields are zero (IPC reads only). AlienFS leases use `now_ms = max(1, floor(mono_us / 1000))`, never wall time.
- **Wall-time state**: `TimeState(boot_id, quality, base_mono_us, utc_lo_ms, utc_hi_ms, floor_ms, drift_ppm, epoch)` with qualities `0 FLOOR`, `1 UNAUTH`, `2 HOST-TRUSTED`, `3 AUTH`; quality `0` carries the interval `[floor_ms, ACC_MAX_ID]`. A query returns `[Root 12, Root 13]` at the elapsed time since `base_mono_us`, computed first in checked integer microseconds as `e_us = now_us - base_mono_us`.
  - A local clock whose rate lies in `[1 - rho, 1 + rho]` of real time maps `e` to a real elapsed time in `[e / (1 + rho), e / (1 - rho)]`. Root 12 therefore gets `floor(max(0, e_us - err_us) / 1000)` and `drift_ppm`; Root 13 gets `ceil((e_us + err_us) / 1000)` and `ppm_hi = ceil(drift_ppm * 10^6 / (10^6 - drift_ppm))`, where `err_us` bounds the error of a difference of two `mono_us` timestamps, so it covers both endpoints' read errors with opposite signs, cross-CPU synchronization and quantization. `e (1 - rho)` lies below the first bound and `e (1 + rho_hi)` above the second, so the interval stays sound; `drift_ppm <= 999` keeps `ppm_hi` within Root 13's range.
- **Advance-then-merge**: the current interval and every reply interval are first advanced to one common instant `m` (the latest receipt) with Roots 12-13 under the same conversions. The combined sample must then pass Root 9 and merges with Roots 10-11, and finally `base_mono_us = m`. Two perfect consecutive samples therefore always intersect. Within one quality level the lower bound never decreases (`H11`, `H12`); an upgrade to a higher quality replaces the interval.
- **Sources**: `UNAUTH` (CMOS RTC, PL031, I2C RTCs through `os_hal_i2c`; a consent-bound `SET` also yields `UNAUTH`); `HOST-TRUSTED` (`T3-Wasm` host clock); `AUTH`: Roughtime. NTS (RFC 8915) is deferred in v1, because its key establishment needs TLS over TCP, which a UDP-only `timed` row cannot carry, and because its AEAD and exporter depend on `D5`.
- **Roughtime verification** (read-only `ed25519-verify` and `sha512`, in the `dialect` pinned by the source row; each row also names its `operator`, Appendix B.1): the request carries a fresh 32-byte nonce from `timed`'s own `RngCap` and the pinned `VER` value. The dialect pins the exact transcript: `VER = 0x8000000C` is the IETF Roughtime draft revision 12, which fixes request framing and padding, tag sizes and order, signature context strings, the nonce-leaf and Merkle-node hashing, path-length bounds, and the units of `MIDP` and `RADI`, converted to milliseconds with checked arithmetic (lower endpoint rounded down, upper rounded up). `ahal-4b` ships that draft's published test vectors and signed transcripts. The reply is accepted only if the delegation (`DELE`) verifies under the pinned long-term key, the signed response (`SREP`) verifies under the delegated key, the midpoint lies inside the delegation's `[MINT, MAXT]`, and the Merkle path (`PATH`, `INDX`) proves the nonce's inclusion under the signed root. A reply sent at local `t_send` and received at `t_recv` with midpoint `T` and radius `R` gives the interval `[T - R, T + R + rtt + d]` at instant `t_recv`, where `rtt = ceil((t_recv_us - t_send_us + err_us) / 1000)` and `d = ceil(rtt * ppm_hi / 10^6)` cover the local clock's error over the round trip. Public time servers need networking's amendment; until then `AUTH` sources are on-link LAN servers (networking design), and the demo host name is a fixture.
- **Fault tolerance**: with `n` configured `AUTH` sources run by distinct `operator` IDs and `f = floor((n - 1) / 2)`, `timed` collects replies within the round deadline. Each reply counts only if fresh (nonce echoed in the round), and only one reply counts per operator.
  - With `r` such replies, `quorum_ok = 1` iff `r >= f + 1` and the region covered by at least `r - f` of the intervals (advanced to the round's common instant) is non-empty; the merged sample is the smallest interval containing that region.
  - Every honest interval contains the true time, and at least `r - f` replies are honest, so the region contains it; faulty replies can only widen the result, which fails certificate checks closed.
  - Independence is a provisioning fact: distinct `operator` IDs must name distinct keys and hosts (validator `V6`).
  - Otherwise the round fails, the state is unchanged and holdover continues.
  - A single configured source (the `T3-HW` demo) is trusted outright (`f = 0`); production profiles should configure at least three operators.
- **Floor policy**: only results of quality `>= 2` raise the floor (`floor_ms = max(floor_ms, lo)`), persisted at most once per minute (`T1` and up: a `timed`-owned AlienFS object, `D1`; `T0`: build floor only). Floor jumps have a cumulative budget anchored by a persisted `anchor_floor_ms`.
  - The anchor moves only to the `lo` of an accepted quorum round whose region is covered by at least `max(2, f + 1)` fresh replies from distinct operators, or by a consent-bound `SET`.
  - Otherwise the floor may not exceed `anchor_floor_ms + FLOOR_JUMP_MAX_MS` (default 7 days), across reboots as well. Up to `f` colluding operators cannot move the anchor, repeated updates and reboots cannot ratchet past the budget, and not raising the floor is always safe.
  - Anchor and floor are one crash-atomic AlienFS object.
  - On single-operator profiles the anchor moves only by consent, so the floor stops 7 days past the build or last consented anchor.
  - A consent-bound `SET` with a floor-reset argument recovers a poisoned floor; it rewrites the anchor, the persisted floor and the published state.
- **Holdover**: when `TIME_HOLDOVER_MS` (default 24 h) passes since the last accepted `AUTH` sample, the quality drops to `UNAUTH`; drift widening already makes certificate checks fail as the interval grows.
- **Consumer contract**: certificate validity applies Root 14 to every certificate of the chain, over the whole interval, with `min_q = 3` (native TLS, networking design Sections 6.1/6.3) or `2` (`T3-Wasm`). X.509 seconds convert as `not_before_ms = s * 1000`, `not_after_ms = s * 1000 + 999`. That is exactly RFC 5280's inclusive comparison at second granularity (`floor(t / 1000) <= s` iff `t <= s * 1000 + 999`), not an extension. Pinned-key connections (networking `tls_mode = 3`) need no time, so authenticated sources bootstrap without circularity.
- **Quality-0 interval**: the `[floor_ms, ACC_MAX_ID]` interval of quality `0` is never widened (it saturates); Roots 12-13 apply only from quality `1` up.
- **`TimePage` (`AOSTP1`, Appendix B.3)**: read-only pages with one publisher, the kernel. The broker submits each new sample over IPC, and the kernel advances the coarse clock each tick. Updates use a seqlock (`D4b`): the writer stores `seq` odd, issues a store-store fence, writes the fields as relaxed atomic stores, issues a release fence and stores `seq` even. There is one page per permission class: `MONO`, `WALL`, `COARSE-MONO` and `COARSE-WALL`. A `TimeCap` maps exactly the page of its class, so mono-only holders never see wall fields. Each page carries `valid_until_mono_us`. A reader that finds `now > valid_until_mono_us` (holdover expiry, broker stall) treats the page as stale and uses an IPC read. Readers retry at most 64 times, then fall back to an IPC read. `seq` is a u64 advanced by 2 per update and never wraps. Revoking a `TimeCap` unmaps its page with a TLB shootdown; a publication interrupted with an odd `seq` is completed or rewritten by the kernel, the only writer. Coarse pages carry no raw counter fields and 1 ms quantization. A separate `coarse_now_us` field, advanced by the kernel tick, is the live clock. The sample anchor (`base_mono_us` and the UTC bounds) changes only with a new sample, and `valid_until_mono_us` is checked against `coarse_now_us`, so a stalled broker is detected. A PM-timer fallback is read by the kernel tick at least twice per counter wrap. They work only together with disabling direct counter access for untrusted domains (`D4f`). On `T3-Wasm` timing is host-relative: the browser's own coarsening applies and is outside HW-HAL confinement. Page reads serve display and scheduling only: every authorization decision (Root 14 certificate checks, lease and permit expiry) uses the checked IPC interval of Section 5.2, which carries the qualified timestamp-difference bound and coarse quantization that a page reader cannot apply.

### 5.3 Hardware Entropy & CSPRNG Broker (`os_rng`)

- **Ownership split**: HW-HAL owns entropy sources, health tests on raw source samples, entropy accounting, reseed scheduling and the release gate (Root 17); the crypto owners own conditioning, the DRBG, zeroization and the AlienOS binding of `sys-random-bytes` (`D5`; ownership of the health tests is to be confirmed by them). `os_rng` implements no cryptographic primitive.
- **Sources**: `1 CPU-SEED` (`RDSEED`, gated by `CPUID.(EAX=7,ECX=0):EBX[18]`; `RNDRRS`, gated by `ID_AA64ISAR0_EL1.RNDR >= 1`), `2 CPU-RAND` (`RDRAND`, `CPUID.01H:ECX[30]`; `RNDR`), `3 VIRTIO-RNG`, `4 MMIO-TRNG`, `5 TPM2` (through `os_hal_tpm`), `6 BOOT-SEED` (DTB `/chosen/rng-seed`, mixed in once per boot as uncredited additional input and never after a restore-generation change), `7 HOST-CSPRNG`, `8 JITTER` (reserved). Instruction sources retry at most 10 times per word with a pause and report failure through the carry flag (`RDRAND`/`RDSEED`) or `NZCV` (`RNDR`/`RNDRRS`); raw words stay in byte strings.
- **Health tests**: SP 800-90B start-up testing over the first 1,024 samples before any credit, then continuous RCT (`C = 1 + ceil(20 / H)`) and APT on raw noise sources through Roots 15-16. Both the standard's APT and this implementation count the window's reference sample. The cutoff here is the smallest `C` with `P[1 + Binom(W - 1, 2^-H) >= C] <= 2^-20`, which gives `178` for `H = 2`, `W = 512`. That is a deliberate deviation, one count less sensitive than the SP 800-90B formula `1 + CRITBINOM(W, 2^-H, 1 - 2^-20) = 177`, whose false-alarm probability under the exact counting distribution is `1.198 x 10^-6 > 2^-20`. A source using `178` is therefore not conformant for SP 800-90B validation; profiles that need validation set platform constant `15 RNG_APT_STANDARD = 1`, a cutoff-selection and qualification gate rather than evidence that the source or the full SP 800-90B procedure was validated. Validator `V6` then requires the standard's value, admissible windows and qualified sources, and rejects zero-credit raw-source configurations. Passing RCT and APT is not itself a min-entropy estimate: per-source credit comes from source qualification. Conditioned instruction outputs get a stuck-output RCT with cutoff `2` on 64-bit words. A failing source is unhealthy for the rest of the boot; a restart repeats the start-up test.
- **Credit binding and accounting**: every health-tested sample is consumed at most once. An instantiate or reseed records exactly which samples it consumed and their credit, and `seed_bits` counts only those. Sources are assigned independence classes in the manifest (for example `RDRAND` and `RDSEED` of one CPU share a class). A class contributes at most the largest per-source credit among its members, never their sum. `credited_healthy = 1` requires every credited source to be still healthy at release; a later failure forces a reseed from the remaining healthy sources.
- **Restore generation and release transaction**: `gen_match` compares the DRBG's recorded 128-bit restore generation with the live one, a clone-unique random identifier the VMM rewrites on every warm reset or snapshot restore (`D4g`, the VMGenID model). A release reads the generation, generates, re-reads the generation, and delivers only if both reads match; on any change it discards the output and all queued results and reseeds from fresh source output.
- **Clone safety needs a resume barrier**: a snapshot taken between the second read and delivery would still deliver the same bytes in both clones. No clone-safety claim is made for snapshots or warm resets unless all of the following hold; cold boots rely on fresh entropy sources alone (Section 1.2):
  - `D4g`'s resume barrier: on restore, the VMM raises the generation change and the kernel invalidates all prepared output before any guest thread runs.
  - The generation is read atomically (a 128-bit read under the page's seqlock).
  - Every delivery path (syscall, IPC and PAL) re-checks the generation at its final copy-out.
  - After a restore, every virtualized source counts as possibly replayed, including emulated CPU instructions and a virtual TPM with restored state. The DRBG reseeds from a qualified post-restore channel that the VMM fills with fresh host entropy independent of guest snapshot state, delivered with the generation change, and mixes the 128-bit generation in as a clone-unique input. That channel is source `9 RESTORE-SEED`: one use per generation, credited only on platforms qualified for `D4g`'s authenticated handoff and uncredited elsewhere. Until `D4g` lands, release after a generation change stays disabled (`gen_match = 0` fails Root 17).

  The generation separates domains; it is never credited as entropy. Consumers that need clone uniqueness bind it into their own state.
- **Service**: `RngCap` `READ n` (`1 <= n <= 65,536` per request, per-domain quota); the DRBG runs inside `entropyd` on `T2`/`T3-HW` and inside the kernel on `T1-Enc`/`T1-TLS`.

### 5.4 Watchdog & Power Broker (`os_power`)

- **Hardware watchdogs** (kernel-resident register access): SBSA Generic Watchdog, SP805, BCM2835 PM watchdog, and the PCI i6300ESB on x86-64 virtual machines (adapter in `os_hal_pci`); timeout `WDT_TIMEOUT_MS` (default 30 s, clamped to the hardware maximum), petted at least every `WDT_PET_MS` (default 10 s) while Root 19 holds.
- **Driver rows**: driver-role domains' watchdog rows are non-critical with action `RESTART-DOMAIN` (validator `V11`), and every critical client answers heartbeats from a path that never waits on a driver (for example `inputd` never blocks its heartbeat on `usb_drv`). A quarantined or failing device can therefore never stop pets or reset the system.
- **Client liveness (challenge-response)**: each period the kernel sends every manifest client a fresh challenge with a send deadline. A newly spawned generation is in grace until its first deadline (spawn time plus one period plus the row's grace): Root 18 reads `last_hb_ms = spawn_ms` as live only inside that window, and only a recorded answer for the current generation extends liveness beyond it, so a client that never answers misses its first deadline. The critical-client set is fixed from the manifest before the first client spawns; `os_init` is critical from boot, and during the trial it counts through its progress reports as well as its heartbeats. Storm quarantine masks interrupt floods so heartbeat paths keep a scheduling budget; starvation beyond that is an availability residual. A heartbeat counts only if it echoes the current challenge of the client's live generation before the deadline. At most one challenge is outstanding per client generation, so queued, duplicated or old-generation heartbeats never count. Root 18 judges liveness on the kernel-stamped time of the last valid reply. A miss runs the client's action (`1 RESTART-DOMAIN`, `2 SYSTEM-RESET`). A critical client also counts in Root 19, so the hardware resets the system unless the restarted client answers within one hardware timeout. This proves liveness, not progress. Drivers additionally report a progress counter that must advance while work is outstanding, and the driver watchdog treats a stalled counter as a miss.
- **No zombie petting (Root 19, `H18`)**: pets need every critical client alive, the kernel tick advancing, no pending transition, no quarantine of the watchdog/power broker itself or kernel-global failure, and either `powerd` alive or, during a trial, trial progress. Device-group quarantine never stops pets, so one faulting device cannot force a system reset.
- **Trial on every boot** (boot/package design, its SPINE-9):
  - `BOOT-STAGE1` calls `wdt-arm(timeout_ms)` on every system boot, so every boot starts with `trial_pending = 1`. On a phase-2 (format) boot the format runs after `os_init` has started the storage and TPM drivers, and `os_init`'s progress reports drive petting while the trial deadline covers the format budget (the boot design's rule, `D7`). Stage 1 passes the arming and format budgets as `BootHandoff`'s `arming-budget-ms` and `format-budget-ms`, valued from the signed board map; a format budget longer than one hardware arming is valid when the arming and the software trial deadline each pass. `wdt-arm` fails `ERR_ARG` above the hardware maximum; longer deadlines are enforced in software, with the hardware timeout as backstop.
  - `trial_progress = 1` only while `os_init`'s progress reports are fresh and `now_ms < handoff_ms + trial_deadline_ms`, with `handoff_ms` recorded by the kernel at entry. The hardware timeout armed by Stage 1 remains the backstop until the boot health token hands petting to the runtime rule.
  - `wdt-trial-confirm` is accepted only after the kernel's health token (plus the boot design's `C2` commit for a `PENDING` slot). It clears `trial_pending`, after which the default rule applies, so a forged `GOOD` bit cannot skip the deadline.
- **Power transitions** (`REBOOT`, `POWEROFF`; CPU hotplug is kernel-internal and not a broker request):
  1. **Preflight** (fallible, no side effect): validate the request and its consent cap; a rejection is `DevErrClean`.
  2. **Reserve, burn and latch atomically**, with no MMIO inside and no lock held across a wait (the desktop design's receipt-burn contract, `P8`):
     - prepare under `PowerResLock`, then `PetLock` (rank 10, Section 4.3): Root 20 against the current `transition_pending = 0`;
     - then take the desktop's kernel leaf `PermitLock`, under which nothing else is acquired, for the final live target, policy and fence check (Root 28 against live generations and target binding), the burn of the `ONESHOT` cap and the non-failing latch of `transition_pending` to the request ID. Every receipt invalidation (lock fence, consumer or minter restart, display epoch change) runs under the same `PermitLock`.

     A request that finds a transition pending gets `DevErrClean` and never pets. The latch also denies every attach, respawn, context-enable and bus-master-enable path until the platform action or a qualified reset; enables already admitted drain under the same transition generation, and every fenced result is held until then. Every periodic pet evaluates Root 19 and writes the watchdog under `PetLock`, so no pet that checked the pre-latch state can land after the latch.
  3. **Final pet**: the latch owner, and only it, pets the watchdog once under `PetLock`, the single post-latch pet (a wrapper rule outside Root 19, which governs periodic pets). A pet counts as confirmed only when the watchdog's readback shows the new expiry. The forced path's software deadline is the budget left since the last confirmed pet minus the board's qualified worst-case fence time (step 5); when that budget is unknown or too small, the kernel takes the qualified platform reset at once. The burn stays in force either way.
  4. **Quiesce** with no HW-HAL lock held: AlienFS `fs-quiesce` (`D2`), then networking `net-quiesce(ifc)` per interface (networking Section 7.5).
  5. **Devices**:
     - Move every isolation group `RUNNING -> DRAINING`, the same admission latch submissions observe, so no new reservation starts. A group already `QUARANTINING` stays with its teardown owner, and power waits for that teardown.
     - Wait, holding no lock, until each group's earlier reservations complete or time out. Then move each group `DRAINING -> QUARANTINING` with cause `planned`, by the same compare-and-swap a fault detector uses, so every group has exactly one fence owner, its teardown worker (Section 7.7). Whoever wins the swap owns the fence; a later fault only records its cause. For cause `planned` the worker performs the class's normal shutdown (NVMe `CC.SHN = 01b`, xHCI halt, flash idle) before its fence. Power waits for every group's fenced result, and on the forced path takes the qualified platform reset when one does not arrive in time.
     - Each worker's fence (Section 7.7 step 2), holding no rank-10 lock across device waits (Section 4.3), revokes the driver's MMIO mappings with a TLB shootdown and stops the driver domain, so no doorbell can be rung afterwards; clears bus mastering on every function; and sets every IOMMU context or stream table entry to abort with completed invalidations (NVMe normal shutdown first waits for `CSTS.SHST = 10b`). IOMMUs stay enabled and blocking, never disabled or in bypass.
     - Teardowns of quarantined groups proceed concurrently.
  6. **Commit (Root 21)**: all three quiesce flags, or the kernel's own deadline path (`caller_dom = 1`, deadline passed, `force = 1`). The forced path still performs step 5's bus-master and IOMMU fence (bounded, no device-completion waits) before step 7, and never releases or reuses DMA-reachable memory. If the IOMMU fence itself cannot be acknowledged, the kernel uses a platform reset qualified to stop DMA, or halts without returning memory to use.
     - DMA-capable drivers are enabled only on platforms where every reset source that can fire while DMA is enabled (watchdog, panic, triple fault, PSCI, ACPI and fallback resets) is a platform reset qualified to stop and drain all DMA, resetting every bus master with Bus-Master-Enable clear before memory is reused.
     - This qualification is the signed platform constant `DMA_RESET_QUALIFIED` (Appendix B.1): `V3` refuses DMA rows without it, the boot audit records it, and the kernel checks it, against the board map's discovered reset paths, at the first bus-master or DMA enable of every group and every kernel loan or ring mapping (a NIC with no DMA rows included), and at every re-enable. Elsewhere DMA grants are refused. Translation left enabled across a reset is not sufficient, because a live context may still map pinned pages and a translated write may still be in flight. Pins prevent reuse only within one boot.
     - Board qualification also records that every platform reset path, watchdog and warm resets included, runs through Stage 1 and resets the TPM (`_TPM_Init`, then `TPM2_Startup(CLEAR)`), and that firmware regions have TCG Platform Reset Attack Mitigation, as the boot design requires.
  7. **Platform action**: PSCI `SYSTEM_RESET`/`SYSTEM_OFF` on Arm64; on x86-64 the FADT `RESET_REG`, then `0xCF9`, then a triple fault; power-off through `SLEEP_CONTROL_REG` (hardware-reduced ACPI) or `PM1a_CNT`/`PM1b_CNT` with the manifest's `ACPI_S5_SLP_TYPA/B`, else the AlienOS VMM shutdown port. If every action returns, the system stays quiesced and the stopped pets let the watchdog reset it. Without a hardware watchdog, the kernel retries the actions a bounded number of times and then halts every CPU with interrupts disabled. A consented `POWEROFF` therefore authorizes "power off, or reset if power-off fails", and the consent prompt says so.
- **Power-fail warning** (brown-out interrupt): a best-effort admission latch. A new program or erase that is not yet issued (Root 23) is refused as `DevErrClean`; one already issued (for example after its `PROG` append) ends as issued, and commands in flight are covered by Section 6.2.

### 5.5 Root-of-Trust Devices & `BOOT-STAGE1` (`os_hal_tpm`, `os_hal_otp`)

- **TPM 2.0 transport**: raw command/response transport at locality 0 with locality request and grant, the TCG timeouts `TIMEOUT_A..D` (750 ms, 2,000 ms, 200 ms, 30 ms) and command-duration bounds, as two separate state machines:
  - TIS (FIFO): `TPM_STS` `commandReady`, `burstCount`, `stsValid`, `dataAvail` and `Expect`.
  - CRB: `CRB_CTRL_REQ` `cmdReady`/`goIdle`, `CRB_CTRL_STS`, `CRB_CTRL_START`, and the command and response buffers named by `CRB_CTRL_CMD_ADDR`/`SIZE` and `CRB_CTRL_RSP_ADDR`/`SIZE`. The buffers are used only when they lie inside the granted MMIO window.
  - On `T2`/`T3-HW` the transport runs in the Ring-3 `tpm_drv` (`dom=37`, MMIO only, no DMA). The transport claims availability only. Integrity covers the responses the keystore verifies with its own session keys; confidentiality covers only responses whose obfuscation key includes a secret authValue (boot/package design). Any unauthenticated outcome, every TPM error code included, is indeterminate for the keystore. A transport timeout is `DevErrIndeterminate`; retry, lock and halt policy belongs to the boot design's caller. Its sessions are bound to `B_idx` and `cpHashA` per its per-command table, and Stage 1 reads back `TPM_PT_STARTUP_CLEAR.phEnable = 0` before every hand-off, halting otherwise; there is no "protected hierarchy" alternative. The boot design's v1 uses neither OTP anchor slots nor the UDS transaction, which HAL still offers for later consumers.
- **OTP counters**: thermometer-coded fuses with ids `1 SVN`, `2 RECOVERY-SVN`, `3 TRUST-EPOCH`, `4 WIPE-EPOCH`, `5 OWNER-SVN` (reserved, unused by the boot design in v1); `otp-counter-read(id)`, `otp-counter-capacity(id)` (fused width) and `otp-counter-advance(id, value)` admitted by Root 26 (`ERR_LIMIT` above capacity, `ERR_ARG` below the current value), which burns, verifies and returns the stored value. Fuses never unburn, so an interrupted burn reads back `old <= value <= new`. `DevOk` means acknowledged. A cut can still leave exactly `new`, which a later boot reads as burned; a weak bit still unstable after the bounded verify retries is `DevErrIndeterminate`.
- **OTP anchor slots**: `otp-slot-count`, `otp-slot-read(i)` and `otp-slot-burn(i, bytes)` expose write-once, fixed-size multi-byte fuse rows for the keystore's hardware anchors. They are offered only on boards with an OTP program lock: without one, a compromised non-vendor kernel could burn a well-formed higher row and take over the anchor, so those boards expose counters only.
  - Rows have a canonical HAL format: `payload || u16 zeros(payload)` (Appendix B.5). An unburned row reads all zero; a burn only sets bits, so an interrupted burn raises the payload's zero count while it can only lower the stored count, and no strict monotone tear verifies as a different row.
  - Only fresh (all-zero) rows are burned, in increasing index order; a partly burned row is skipped, never retried. A burn verifies and returns `DevOk` only on an exact readback. A cut can leave exactly the intended row valid, which counts as burned.
  - The active anchor is the highest-index verifying row, and each row embeds a strictly increasing epoch. An interrupted burn leaves a non-verifying row, so selection falls back to the previous valid row. In v1 the boot design never rotates OTP anchors (OTP-only boards keep Stage 1's embedded epoch-1 anchor set), so `TRUST-EPOCH` never moves on OTP and no counter gap arises. SVN floors advance only in vendor-mode kernels before the program lock, and `ERR_LIMIT` or `ERR_RO` means that floor step is not taken; readback decides (`D7`).
  - A board's slot count is its anchor budget.
- **OTP program lock**: `otp-program-lock(bank)` sets the SoC's fuse write lock until reset, for one bank where the SoC has per-bank locks and globally otherwise. `BOOT-STAGE1` sets it before handing off to any non-vendor mode. Boards without a lock report `ERR_NOSYS`, and the board map records that residual. Where only a global lock exists, the board map marks the owner-scoped counter unavailable after the lock. The boot design adopts the same rule: no anchor slots without a program lock, while counter burning on lockless boards stays a denial-of-service residual (`D7`).
- **UDS (DICE)**: a Stage-1-only transaction. `otp-uds-read-once` exists only in `BOOT-STAGE1` builds and only before the lock. It copies the 32-byte unique device secret into a caller buffer, which the caller derives from and then zeroizes. `otp-uds-lock` sets the SoC's sticky read lock until reset, which also disables any hardware KDF keyed by the UDS. Stage 1 calls the lock unconditionally before any hand-off, and an unlocked hand-off is a boot failure. Reads after the lock fail `ERR_RO`; where the silicon has no sticky lock the capability is absent (`ERR_NOSYS`); runtime kernels never link `otp-uds-read-once`.
- **`BOOT-STAGE1`**: a freestanding subset (Section 3.1) for the immutable pre-kernel stage: OTP read, slots, program lock and UDS lock, `wdt-arm`, and the TPM transport. It has no flash write path. Stage 1 writes boot control through the board's qualified pre-boot storage service; a board without one boots in the boot design's restricted mode, with trial boot unavailable (`D7`). Runtime adapters live in `os_hal_rot_drv`. Every Stage-1 timeout returns `DevErrIndeterminate` once and is never retried indefinitely, so Stage 1 can fail closed to "no device keys this boot". The runtime `tpm_drv` uses the same transport transducers.
- **Not provided in v1**: an RPMB transport (no eMMC or UFS driver) and secure-world services; recorded as a `D7` gap.

### 5.6 Sensors, Privacy Indicators & Capture Permits (`os_hal_sensor`)

- **Interface (`SensorOps`)** for the media broker (`dom=16`): `sensor-power(on/off, cmd_id)` with a monotonic `cmd_id`, whose acknowledgment echoes `(boot_id, attachment, sess_id, cmd_id, prior power_epoch, resulting power_epoch, state)` and is accepted once, only for the outstanding command (`power_epoch` starts at `1` at boot); `led-class` (`0 NONE`, `1 SOFTWARE`, `2 HARDWIRED`), `led-set` and `led-state` readback, and a dead-man switch: the kernel powers the sensor off when the controlling channel from `dom=16` dies.
- **Capture permits (`AOSCP1`, Appendix B.4)**: one read-only kernel page per sensor, written only by the kernel under a seqlock with the `TimePage` reader rules. Fields, in order: `boot_id`, `sensor`, `sess_id`, `sess_epoch`, `power_epoch`, `display_epoch`, `expires_ms`.
  - `power_epoch` is kernel-owned and advances on every sensor power-off (dead-man, expiry and fault included).
  - The desktop design renews `expires_ms` only from a strictly newer presentation report of the live display, and revokes synchronously by writing `expires_ms = 0`.
  - The sensor driver checks the permit at power-on and before every capture; a failed or stale read counts as expired.
  - **Capture-admission cut**: the driver checks the permit at the point after which a capture is irrevocable, serialized with revocation (including commands already queued to the device), with expiry enforced by the device clock or a hardware interlock. A capture admitted before a revocation may complete and is then discarded.
  - A driver that cannot provide this cut is delivery-only. The signed sensor row's `capture_cut_qualified` bit (Appendix B.1) says which, so the indicator path never presents a delivery-only driver as covered.
  - **Indicator interlock** (desktop `P6`): a physical capture claim needs admission only while a qualified indicator is actually visible, either an LED or annunciator, or a scanout latch the HAL certifies at the cut; a permit plus a takeover capability alone is delivery-only. The row's `indicator_takeover_qualified` bit marks an annunciator, or an emergency frame latchable without a live scanout driver.
  - Frame delivery to `dom=16` is a kernel transition that evaluates Root 27 under `SensorPermitLock` (the per-sensor permit guard, a kernel leaf like `PermitLock`, Section 4.3), so a revocation linearizes strictly before or after each delivery.
  - The driver powers the sensor off by itself at expiry, and wherever the kernel controls the power rail (GPIO or regulator) the kernel also forces it off at `expires_ms`.
  - The kernel enforces `sess_epoch` and `display_epoch` by rewriting `expires_ms = 0` in the same transition that changes them.
- **Rule (Root 27, `H26`)**: a sensor may be powered and capture only while all of the following hold:
  - its channel is alive;
  - its privacy indicator is guaranteed: a hard-wired LED, a software LED whose readback shows it lit, or, without an LED, the display's on-screen indicator confirmed by `dom=14`;
  - its permit names this sensor and the session it serves, is from the live boot and power cycle, and is unexpired against `now_ms`.

  Root 27 samples state at each check. A hardware or software LED stays lit until the off acknowledgment (a normative wrapper rule).
- **What v1 claims**: unconditionally, only for the synthetic source, plus kernel-observed delivery revocation. A display can go dark before the kernel observes its failure, and an admitted capture can finish after revocation. So a physical sensor counts as covered only with a hardware cut that binds actual indicator visibility to capture admission, with a stated in-flight exposure (`capture_cut_qualified`); otherwise it is advertised as delivery-only.
- **Autonomous power-off notice**: for every power-off the kernel or driver performs on its own (dead-man, permit expiry, fault, kernel rail-off), one kernel transition advances `power_epoch`, supersedes the outstanding command, invalidates the permit and disables delivery. A driver's raw report is `power-off-observed{boot_id, attachment, sess_id, prior_power_epoch, cause, observed_off_us}`, an input to this one kernel transition; no consumer mutates state on it. In the same transition the kernel sends `PowerLost{boot_id, attachment, sess_id, prior power_epoch, resulting power_epoch, cause, observed_off_us}` to `dom=16`, once per epoch change, as that transition's notification only. Causes are `1` dead-man, `2` permit expired, `3` fault and `4` kernel rail. A `PowerLost` never matches a command acknowledgment.
- **Sensor lane reliability**: power acknowledgments and `power-off-observed` travel in a tagged envelope `{sensor, boot_id, attachment, producer_incarnation, lane_seq, body}`, and the driver retransmits every unacknowledged lane record, the final one included, every 20 ms from the kernel's cumulative acknowledgment point. The kernel may send `power-resync{sensor, boot_id, attachment, resync_gen, cmd_frontier}`, answered out of band by `power-state{sensor, boot_id, attachment, producer_incarnation, resync_gen, covers_lane_seq, cmd_frontier, power_epoch, state}` taken after a command barrier, and accepted only with matching identity and a `cmd_frontier` at least the requested one: every command up to `cmd_frontier` completed or was cancelled at the device cut, and any uncertain command makes `state` unknown. A `power-state` reporting off never records off by itself; the kernel then sends a fresh off command.
- **Speaker flush** (audio output, desktop quarantine), a single-command protocol outside the sensor envelope: at quarantine election the kernel issues `speaker-flush{boot_id, speaker_incarnation, speaker_gen, cmd_id}` with the target endpoint's incarnation and the post-bump generation. The certified speaker endpoint answers on its kernel-held channel with `{boot_id, speaker_incarnation, speaker_gen, cmd_id, state}`, where `FLUSHED` attests that every older-generation submission retired and the device was flushed or muted, and the other states are `FAILED` and `UNKNOWN`. A backend qualified for this keeps at most one 20 ms period of audio in flight, granted by credits; every other backend always answers `UNKNOWN`. A speaker row's `output_confined_qualified` bit certifies the exact endpoint, confined DMA, no onward payload channel and scrubbing before reuse.
- v1 ships a synthetic sensor source and a synthetic speaker implementing these interfaces; real camera, microphone and audio drivers are later work.

---

## 6. Embedded HAL & Raw-Flash `FsBackend`

### 6.1 Bus Drivers & DMA Without an IOMMU

- **UART**: PL011 and MMIO 16550 (port-I/O 16550 needs `D4a`); polled in `T0`, interrupt-driven FIFOs in `T1`.
- **SPI**: PL022, DesignWare APB SSI, BCM2835 SPI0, with explicit chip-select control so the flash layer knows when a command frame completed. **I2C**: DesignWare and BCM2835 BSC with bounded clock stretching. **GPIO**: PL061 and BCM2835 GPIO, pins granted individually.
- **Interrupt controllers**: GICv3 boards run `T1` drivers interrupt-driven; boards with other controllers (for example GICv2) run them polled.
- **DMA engines without an IOMMU**: only the kernel programs them, and every descriptor passes the wrapper check `os-dev-dma-desc-ok` (source and destination inside kernel-owned bounce buffers or a board-descriptor FIFO address, bounded length, no overlap with page tables or kernel text) before the controller starts. Applications never receive a `DMA` cap on such platforms.
- **Non-coherent DMA**: bounce buffers are cache-line aligned and exclusive (no other data shares their lines), cleaned before device reads and invalidated after device writes by virtual address with `dsb` (`D4a`).

### 6.2 The `AOSEJ2` Flash Journal

Raw NOR and NAND neither erase atomically nor reveal whether an all-`0xFF` region received an interrupted program. `os_hal_flash` therefore keeps a small journal in the manifest's `HAL-RESERVED` partition. Its guarantees hold for writable media qualified under three relations (Section 11):
- **Program relation**: an interrupted program leaves a subset of the intended `0` bits programmed, the rest reading `1`, possibly unstably.
- **Erase relation**: an interrupted erase turns a subset of the block's `0` bits (relative to its pre-erase content) into `1`, possibly unstably, and an erase that completes with good status leaves every bit of its block erased, so no earlier content can reappear. Writable NOR parts must be qualified `erase_monotone`, so no bit is ever cleared.
- **Read stability**: a completed and verified program stays readable unless its erase block fails. Arbitrary decay and random read errors are outside these relations: the CRC detects them with high probability, never with certainty.

- **`E0` record integrity**: a journal record verifies only if it reads exactly as written.
- **`E1` erase atomicity as observed by AlienFS**: after any sequence of power cuts and before AlienFS writes, every block whose erase was issued is either untouched (the erase never started) or completely erased.
- **`E2` no false certificate**: no unit below the highest durably reserved end (exclusive) of its block's current erase generation is reported blank. A reservation consumes every unit below its end, including holes it skipped (prefix consumption). The skipped holes are never programmed or treated as data; the token authorizes the reserved extent itself exactly once.
- **`E3` no false uncertainty**: every unit of a `FRESH` or `OPEN` block at or above that reserved end that reads erased with clean ECC is certified, because no program was ever attempted there.
- **`E4` repeated cuts**: `E0`..`E3` hold across power cuts during recovery, rotation and journal appends.
- **`E5` fail safe**: corrupt, ambiguous or missing journal state makes the device read-only (`ERR_CORRUPT`), never optimistic. Under the three relations, the only undetected losses are both copies of the final relied-upon record, or both slot-0 copies of the newest started snapshot (or of a stable snapshot the high-water mark must see), which can let an older candidate win. Each pair of copies sits in two different erase blocks, so either loss needs failures in two fault locations; that is a stated copy-loss residual, not a claim that the two failures are statistically independent (Section 1.2).

**Records** (Appendix B.2): a 32-byte header plus an optional payload. Stride is 32 B on NOR (writable parts have no partial-program limit, Section 6.3) and one page on NAND. Kinds:
- `1 FORMAT`, `2 ROTATE` (both carry a snapshot payload);
- `3 INTENT(blk)`, `4 DONE(blk, phys, count)`, `5 PROG(blk, start, end)`, `6 BAD(phys)`;
- `7 FAILED(blk, start, end)`, `8 VERIFIED(blk, start, end)`, `9 RETIRE(segment)` (journal-pool retirement, distinct from `BAD`, which names store blocks), `10 START(segment)` (the first append of every journal segment).

- **Integrity (`E0`)**: the header carries a CRC32C over its fields and then the count of zero bits in the fields and CRC (a Berger code); the payload has the same pair.
  - Under the program relation a tear only turns intended `0` bits into `1`, and under the erase relation it only turns the old record's `0` bits into `1`. Either way the actual zero count strictly drops, while the stored count's value can only rise. So a record that verifies is exactly the record intended, or exactly the old record (a cut can leave exactly those bytes), never a different one.
  - On SPI-NAND the checks run on ECC-corrected data; an uncorrectable page is an invalid slot, and ECC miscorrection beyond the code's design distance is outside the qualified relation.
- **Two lanes, verified pairs**: each segment is split into lane A (its first half of erase blocks) and lane B (its second half). Every record, the snapshot included, is written as one byte-identical copy in each lane, so the two copies sit in different erase blocks and program pages.
  - **Lane order**: every record, snapshots included, is written and read back in lane A first; its lane-B copy is written only after the lane-A copy completed and verified.
  - An append copy whose readback fails is retried in its lane's next slot with the byte-identical record, up to two retries per lane; past that the operation ends `DevErrIndeterminate` and the device refuses mutations until the next `promote-rw`.
  - The HAL acts on a record (issues the next protocol step or data command) only after both copies have verified.
  - Replay first filters each lane to its verifying copies (invalid slots are torn attempts or decayed copies). In that filtered stream, a run is up to three copies with the same `seq` lying within three physical slots of each other, all byte-identical (else `ERR_CORRUPT`). `seq` strictly increases between runs.
  - Replay then merges the lanes by `seq` and accepts a record when any copy verifies. Copies of one `seq` in the two lanes must be byte-identical (else `ERR_CORRUPT`).
  - Accepted appends must have consecutive `seq` values starting one above the segment's snapshot `seq`, and the first must be the segment's `START`; any other gap or order is `ERR_CORRUPT`.
  - A final record with one valid copy is accepted. Copy count never shows whether the HAL acted (the other copy may have decayed), and accepting is conservative either way.
- **Sequence numbers**: `seq` is 48-bit. Before an operation, the HAL refuses (read-only) if `seq` plus the operation's worst-case records, the high-water jump, and the next snapshot write's eleven values (two attempts, `START`, two `RETIRE`s, and a recovery erase's `INTENT`, four `BAD`s and `DONE`) would exceed `2^48 - 1`.
- **Scanning**: the snapshot copies start at slot 0 of each lane, and appends follow them in each lane. Selection reads the two slot-0 copies of every segment. Append lanes are scanned only in committed segments, and strides inside a verified payload are never parsed as records. Before any cleanup, the selected snapshot's mapping, lists and lengths are fully validated (Appendix B.2).

**Segments**: the journal pool holds `N_j >= 3` segments of `jseg_blocks` erase blocks each (an even count, at least 2), all inside the `HAL-RESERVED` partition. `N_j` and `jseg_blocks` are signed in `AOSH1` (`V7`), and replay refuses media whose geometry differs.

- **Commit and selection**: a segment is **committed** iff a slot-0 copy in either lane is a `FORMAT` or `ROTATE` whose header and payload verify and whose snapshot names the partition's signed `media_id` and the signed store and pool extents (`AOSH1`). If both copies verify they must be byte-identical (else `ERR_CORRUPT`). A committed segment is **started** iff its first accepted append is a `START` naming it; its **`top`** is then the `seq` of its last accepted append. A segment whose only append is its `START` counts as started only when both `START` copies verify; one with an accepted append after `START` (written only after both `START` copies read back) needs one. The **anchor** is the newest started segment with such a later append, the newest journal that ever carried an operation.
  - Selection runs in one order: (1) take each committed segment's longest valid append prefix; (2) the journal is the started segment with the highest `top`, regardless of `journal_uuid` (a `FORMAT` deliberately supersedes every older generation, and the signed identity already excludes other stores); (3) a started segment with records beyond a gap or misorder makes the store `ERR_CORRUPT` unless its snapshot `seq` lies below the journal's, which makes it an older generation whose damage (for example after a failed erase) is ignored.
  - Two started segments with equal `top` cannot arise from the rules below and fail closed (`ERR_CORRUPT`). A committed segment that is not started never wins. With no started segment the store is `ERR_CORRUPT`, and only `provision` recovers it.
- **High-water mark**: every snapshot write, rotation, promotion and `FORMAT` fence alike, takes its first attempt's `seq` as `B = max(top(K), H) + 1`, where `K` is the selected journal (`top(K) = 0` when there is none) and `H` is the highest `seq + 1` over every verifying slot-0 header copy in the pool, whatever its segment's state, taken from the mount scan before any erase. A second attempt takes `B + 1`, and the segment's `START` is one above its snapshot's `seq`.
- **Why no exclusion is needed**:
  - The HAL appends `START` only after both snapshot copies read back in the same power cycle, so every started segment's snapshot was fully programmed and verified by its writer, in two lanes on different erase blocks. It stays readable at every later boot unless both of those blocks fail. Its `START`, by contrast, may be the marginal last write of a power cycle, visible at some boots and not at others.
  - A single surviving `START` copy, whether a marginal cut or one left behind when a fault took the other lane's copy, never starts a segment by itself, so chains of marginal `START`s cannot form. A snapshot that is itself marginal never got a `START` at all, so it never wins. Every snapshot that could ever be started and has not been erased is therefore visible to each later snapshot write, which takes `seq` above its `seq + 1`, so above that segment's `START` whether or not the `START` is visible then. Started segments thus rank in creation order, and a chain of marginal `START`s built at earlier boots can never outrank a later write.
  - Erasing a segment cannot reopen that gap. A pool erase removes lane A completely, with good status, before touching lane B (below), and by the erase relation lane A's content cannot reappear. After a cut in an erase, a `START`-only segment keeps at most its lane-B `START` copy and can never count as started again. A segment with operations needs only one copy, but it is erased only when a journal with a higher `top` exists: in Step 3, under a new journal whose `START` read back in both lanes, or in Step 1, which never erases the anchor and so only erases segments the selected journal outranks. Every later write lies above that journal, so whatever of the segment survives is outranked.
  - No store operation is issued under a segment until both of its `START` copies have read back, and every program or erase, recovery included, follows its own durable record (`PROG`, `INTENT`) in that segment. The journal therefore holds every record the HAL acted on, except when both copies of a record or of a newer started snapshot are lost: two erase blocks lost, the copy-loss residual of `E5`.
  - Erasing predecessors and failed attempts is pool hygiene, not a safety precondition. No negative read is relied upon, and the pool uses no bad-block markers.
- **Erase order and failed erases**: every erase of a pool segment erases lane A's blocks in ascending order, block 0 first, each to completion with good status, and only then lane B's blocks in ascending order. A failed append readback is transient and retried in its lane (above); an erase or program failure status, or a failed snapshot readback, is terminal and retires the segment: a `RETIRE` pair (Section 6.4) in the current journal, or an entry in the retired list of the snapshot being written. Retirement is durable once a started segment records it; a cut before that can lose it, and the next boot then rediscovers the failure when it reuses the segment, which is safe because every write is verified. Relative to the selected journal, a retired segment is never erased or written again; its header may still verify, and the rules above cover it. A failure in the active journal's own append ends the operation `DevErrIndeterminate` and refuses mutations until the next `promote-rw`, whose snapshot write rotates away from that segment and retires it. Fewer than three non-retired segments leave the device read-only.
- **Writing a snapshot** (`promote-rw`, rotation) from journal `K`, with `next(i)` the next non-retired segment after `i` in cyclic order. Every snapshot records the actual indices of its predecessor journal (`prev`) and of a failed attempt (`failed`). Retirements discovered during the write go into the new snapshot's retired list, never into `K`.
  1. Prepare two targets: erase `next(K)`, `next(next(K))` and so on in cyclic order (from index 0 when there is no `K`), never `K` and never the anchor, so the newest journal that carried an operation survives until a successor is confirmed. Stop when two are fully erased or every eligible segment was tried; with at most two protected segments and `N_j >= 3`, at least one target exists unless segments are retired. With one target the write proceeds and a readback failure leaves the device read-only with `K` intact; with none, nothing is written.
  2. Write both copies of the snapshot into the first target with `seq = B` and read them back. If either fails, that target is retired and the snapshot goes into the second with `seq = B + 1`, recording `failed`; a second failure leaves the device read-only with `K` intact.
  3. Append a `START` pair to the new segment `T`, one above its snapshot's `seq`. Once both copies read back, `T` is the journal. Then erase every other started segment (`K` and the anchor included) and, at `promote-rw`, `K.prev`, skipping any segment that is retired, is `T` or `T.failed`, or was a target of this write (an index this write reused), and appending a `RETIRE` pair to `T` for each failure.
  4. Append.
- **When snapshots are written**: every writable mount, including each `provision` resume, and every rotation writes a fresh snapshot before its first append. A rotation happens before any operation for which a lane cannot hold that operation's worst-case slots. Each segment is therefore appended to by exactly one power cycle, and a journal takes no append once a snapshot write from it has started.
- **Provisioning (`FORMAT`)** is an explicit, restartable state machine, run only through the separately authorized `provision` entry point. Ordinary `open-ro`/`promote-rw` and AlienFS inspection or publication are refused while the journal records any phase other than `done`. Its phase is recorded in every snapshot it writes.
  1. **Inventory**, under the exclusive media token: fold the selected journal, appends included, and collect the store bad-block set `U_store` (the factory markers on NAND, the folded grown-bad list, and the bad lists of every readable snapshot) and the pool retired set `R_pool` (the folded retired set, every readable snapshot's retired list, and segments containing a factory-bad block), together with the folded remap and retained lists. The two sets are never mixed. If no snapshot is readable, previously grown-bad blocks may be reused; each is re-detected at its next failure, which costs reliability but not safety, because every program is verified.
  2. **Fence**: write a `FORMAT` snapshot by Steps 1 to 3 above, with the high-water mark `B` and the same target rule. It carries a fresh `journal_uuid`, every logical block `PENDING`, `U_store` as the format-time bad list, `R_pool` and this step's retirements as the retired list, and phase `cleanup`. Once its `START` reads back, `F` outranks every started segment and every segment that could later be started.
  3. **Cleanup**: erase every other non-retired pool segment (header block first) in index order; a failure appends a `RETIRE` pair, rotating as needed. Then write a `ROTATE` with phase `erase`.
  4. **Erase**: for each logical block still `PENDING` (blocks whose `DONE` survived are skipped), append an `INTENT` pair, erase its mapped physical block under the erase protocol (spare retries with `BAD` pairs), then append its `DONE` pair, rotating as needed. Old remap targets that are now unassigned spares are not erased here (spares are erased before first use); because a remap implies a grown-bad block, `media_history` is then already set, as it is whenever an old mapped block cannot be positively erased or the history is incomplete (the forced path). Provisioning snapshots are the format worklist, so the single-`PENDING` rule does not apply while phase `erase` is recorded; the live reservation is the latest `INTENT` without a `DONE`. Spares are not touched here; the erase protocol prepares a spare when it first uses it. Finally write a `ROTATE` with phase `done`, which clears provisioning.

  `provision` resumes from the journal's recorded phase after writing a fresh snapshot, repeating cleanup in full if that phase is recorded. With no started segment it runs only under its separate `force` authorization, which inventories factory markers only. A cut anywhere therefore resumes with `U_store` intact, and no block is ever presented `FRESH` before its erase completed. `provision` reports that data held in bad or retired blocks may survive it (always possible on NAND with grown-bad blocks). Phase `done` leaves a store without an AlienFS image; its first mirrored publication is AlienFS's separately authorized genesis entry point (`D2` item n), never ordinary Row 1 handling.

**Snapshot and sizing**: the snapshot payload (Appendix B.2) is dense and bounded by per-profile maxima: format-time and grown bad blocks, remaps (NAND: at most the spare count; NOR: none), retired segments (at most `N_j`), and torn extents (at most 64), plus a 2-bit state and a 16-bit `cert_from` per logical block.

- **Limits**: partitions have `n_logical <= 16,384` and `units_per_blk <= 32,768` (Roots 24-25). AlienFS issues no `write-slice` spanning more than `k_max = 5` erase blocks (`ERR_ARG` otherwise). An erase tries at most 4 spares. Outside provisioning at most one block is `PENDING`.
- **Admission against the successor state**: before its first mutation, every transition (operation, promotion, recovery, each provisioning step) reserves its whole worst case, and if the reservation does not fit it makes no write and the device stays as it is, read-only when the shortfall is permanent. The checked equations, per lane, count three slots per record (one copy plus two retries):
  - A write of `b` blocks reserves `2b + 1` records (`PROG` and `VERIFIED` or `FAILED` per block, plus one `BAD`), so `3(2b + 1)` slots (33 at `k_max`). An erase reserves 6 records (`INTENT`, four `BAD`, `DONE`), so 18 slots.
  - A snapshot write's own appends are at most 9 records (`START`, two `RETIRE`s, and a recovery erase's `INTENT`, four `BAD`s and `DONE`), so 27 slots, all in the new segment. Every transition also keeps the sequence room above and torn entries equal to the blocks it touches.
  - Nothing else is reserved implicitly. Forward progress is not claimed under unbounded repeated cuts: each exhausted budget (sequence space, lane slots, torn entries, spares, pool segments) ends read-only, a stated availability limit.
  - Torn extents have two thresholds, with `n_torn_max = 64`. An ordinary write touching `b` blocks needs `n_torn + b <= 32`. A write AlienFS tags as reclaim (relocating the live data of flagged blocks into clean space and publishing both mirrors before erasing them, `D2` item m), mirror publications included, needs `n_torn + b <= 64`. The HAL guarantees only this per-write limit. Completing a reclaim transaction across cuts (its identity, verified work, abandoned destinations and remaining mirror obligations) is AlienFS's replayable plan under `D2` item m; repeated interruptions can exhaust the reserve, after which the device is read-only, the stated availability limit.
  - Between the two thresholds there is room for 32 interrupted single-block reclaim writes, or six five-block ones, counted as torn extents. Erases, which clear torn extents, are admitted whenever their own records fit. The device strands itself read-only through torn extents only after more interrupted reclaim writes than that, a stated availability limit. AlienFS's own reclaim needs (destination space, mirror publications) are its own budget (`D2` item m).
  - A veto (power-fail warning, quarantine) arriving after reservations closes every open extent with `FAILED` pairs if it can, or latches the device mutation-disabled until the next `promote-rw`.
- **Sizing invariant**: at `FORMAT` and at every `promote-rw` the HAL checks that each lane holds the worst-case snapshot under those maxima plus 60 slots (the snapshot write's 27 and the 33-slot worst operation). With the admission rule above, every reachable state stays within the maxima and every successor snapshot fits. Otherwise it refuses to format or mounts read-only.
- **Snapshot sizes**: the `T1-Enc` NOR partition (1,536 blocks) has a 3,556 B payload with empty lists and 4,356 B at its worst (138 strides with framing, leaving 118 slots in each lane, 58 after the reserve). A 1 GiB SPI-NAND (8,192 physical blocks: 8,000 logical, 128 spares, a 64-block pool) has an 18,100 B payload with empty lists (9 pages, leaving 119 page slots in each lane) and 20,948 B at its worst (11 pages, leaving 117).

**Per-block state**: `FRESH` (`cert_from = 0`), `OPEN` (`1 <= cert_from <= units`), `PENDING` (erase announced, `cert_from = units`), `BAD` (mapped physical block failed, `cert_from = units`). Replay folds the snapshot and then every record through Root 25 (`H24`); `FAILED` and `VERIFIED` are wrapper-level:

- `PROG(a, b)` requires `cert_from <= a < b <= units` and sets `cert_from = b`, the highest durably reserved end.
- `INTENT` makes the block `PENDING` from any state.
- `DONE(blk, phys, count)` returns a `PENDING` block to `FRESH`, maps it to `phys`, and clears its torn extents.
- `BAD(phys)` adds `phys` to the grown-bad list and makes the logical block mapped to it `BAD`, unless that block is `PENDING`.
- A `PROG` extent is **closed** by a later `VERIFIED` (its program completed and read back) or `FAILED` (it did not) of the same extent.
- **Torn extents** are the snapshot's torn list plus every `FAILED` extent and every unclosed `PROG` extent. Operations are serial, so after a cut at most the extents of one operation are unclosed.
- The wrapper rejects (`ERR_CORRUPT`) any record whose block, physical block or extent is out of bounds or whose unused fields are non-zero. It also rejects a `DONE` that maps to a bad block or breaks the one-to-one remap, a second simultaneous `PENDING` block while phase `done` is recorded (in phase `erase` the snapshot is the worklist, and only the latest `INTENT` may lack its `DONE`), a `VERIFIED` or `FAILED` matching no open reservation, and a `FORMAT`/`ROTATE` whose segment index is not its own.

**Write protocol** (`write-slice`, `write-key-block`):

1. Before reserving, Root 24 certifies every unit of the range (Root 22 `PROGRAM` with `blank_cert`). The HAL then issues a single-use reservation token bound to the device, the block's erase generation, the extent and its position in the operation.
2. Append one `PROG(blk, start, end)` pair per touched erase block, all before the first program command.
3. For each block in ascending order:
   - Issue its program commands, each admitted by Root 22 with the token (live power-fail, quarantine and read-only flags), staying inside one program page.
   - Wait for completion and read back, then append a `VERIFIED` pair for the extent.
   - On a program failure or readback mismatch, append a `FAILED` pair for that extent (on NAND also a `BAD` pair), then a `FAILED` pair for every remaining reserved extent of the operation (abandoned, never programmed), and stop. No reservation stays open.
   - The reservation token carries a page cursor, and each program command consumes exactly one page position, never twice.
4. Report the Root 23 outcome. `DevOk` is reported only after every `VERIFIED` pair is durable.

Once any step-2 append may have reached the media, the operation is issued. `E2` holds because `cert_from` already covers every attempted range.

**Erase protocol** (`erase-block`):

1. Root 22 admits it.
2. Append an `INTENT(blk)` pair. Once that append may have reached the media, the erase is issued (`H22`).
3. On a part qualified `V42-INVALIDATE` (Section 6.3), program `0x00` over the whole block, one program page per command (Root 22 `INVALIDATE-PROGRAM`).
4. Erase the target and check the status. The target is a spare whenever the logical block is `BAD` or its mapped physical block is on the grown-bad list; a NAND erase failure appends a `BAD` pair and moves to another spare (at most 4).
5. Append a `DONE(blk, phys, count)` pair.

Only then is the result `DevOk`, so AlienFS never programs a block before its `DONE` is durable.

**Recovery** runs only in `promote-rw`, in this order: replay; write the new snapshot, which records the `PENDING` block, and its `START`, each verified in both copies; the Step 3 hygiene erases; a fresh `INTENT` pair for the block in the new segment; only then the recovery erase under the same target rule; then its `DONE`. No destructive command therefore acts on a lone `INTENT` copy: it acts on the new segment's verified snapshot and `START`.
- At most one block is `PENDING` outside provisioning.
- Every unclosed `PROG` extent moves into the new snapshot's torn list, so it stays torn across boots until its block's next `DONE`.
- `cert_from` is already exact from replay, so no data is scanned.

**What AlienFS observes after a cut (conservative abstraction)**: per unit, the HAL never presents as blank a unit that silicon could hold programmed at the cut. Every unit it presents uncertified lies inside, or below the end of, a durable reservation of its block's current erase generation, so consumed holes read uncertified too. The claim is this safety relation over three separate outputs: physical certificates (`is-range-blank`, never true for a unit silicon could hold programmed), virtual pre-classes (`PENDING` and torn ranges, classification aids only), and the authority AlienFS selects from them (no acknowledged authority lost). It is not equality with a silicon instant:
- A reserved but unstarted slot reads `TORN`, which is safe because AlienFS never received success for it, even when its intended bytes are all `0xFF`.
- An announced erase reads virtually complete for classification while its physical bytes may be intact; it is never a physical certificate, and for `AOSK` it is never evidence that an old key was destroyed.

For a multi-block `write-slice`, extra uncertified units lie only inside, or below the end of, its reserved log extents, which AlienFS treats as a dirty tail; a NOR log tail at a consumed location is compacted, never appended to, even when it reads `0xFF`. So Rows 1-4 have no HAL-specific entry point.

- **Torn extents are exact, persistent and never mask an acknowledged write.** `range-maybe-torn` (Section 6.5 rule 13) reports exactly the torn extents.
  - A write the backend acknowledged has a durable `VERIFIED` pair and is never flagged, so a flag never turns an acknowledged copy into a synthetic second fault.
  - A completed but unacknowledged write with a single verified `VERIFIED` copy reads closed and its slot `VALID`; with none, it is flagged and reads `TORN`. Either outcome is safe because AlienFS never acknowledged it: Row 3 may adopt it, or Row 2 may not.
  - A flagged extent stays flagged across rotations, promotions and later appends until its block is erased.
  - Under `D2` item i, AlienFS classifies flagged slots as `TORN`. A CRC-valid alias of a torn `AOSB` slot (Reviewer A's `sb_seq = 3027` fixture) can therefore never be accepted later, and a completed but unacknowledged slot can never conflict with a later publication of the same `sb_seq`.
- Ordinary single cuts during publications and rollovers end in Row 2 or Row 3 (Section 9.2). Row 4(b) stays reachable on any backend from a Row 2 state whose other mirror already has a trailing `TORN` slot (`D2` item h).
- `PENDING` blocks: `open-ro` reports them through `range-pending-erase`, not `is-range-blank`; the virtual erased view is a classification aid, never a programming certificate (Section 6.5 rule 10). An `INTENT` whose only copy was torn may make a block pending in one read-only boot and not in another. The erase never started, and the first writable mount fixes one view.
- Recovery steps are themselves operations covered by these rules. Section 11 checks sequences of up to three cuts against a reference AlienFS model; that is bounded checking, and the restart-closure proof is part of `ahal-2b`.

**Overhead and wear**: each record is a pair (one slot per lane). An AlienFS commit (about four single-block writes, each `PROG` plus `VERIFIED`) uses about eight records nominally; an erase uses two. A rotation costs three segment erases. These are nominal figures; the worst-case reserve above is what admission checks.

- **`T1-Enc` demo** (`jseg_blocks = 4`, 16 KiB, 118 slots per lane after the snapshot copy, `N_j = 16`, 256 KiB of the 1 MiB reserved region): nominally (eight slots per commit, the next operation's worst case of 9 to 33 slots reserved) 10 to 13 commits per rotation. Each pool segment is erased about once per 53 to 69 commits, against about once per 40 commits for each 40-slot superblock block. A clean writable mount erases four segments (the two targets, `K` and `K.prev`: 16 blocks), about 0.67 s typical and 6.7 s at the parts' maximum erase time; a rotation inside a power cycle erases three. It assumes a part qualified `unlimited_partial_program` (Section 6.3).
- **SPI-NAND** (`jseg_blocks = 4`, 119 page slots per lane after the 9-page snapshot copy): similarly once per 53 to 69 commits, against about once per 63 for each 64-slot superblock block. Replay holds every committed candidate's snapshot only while scanning it, so its peak RAM is one snapshot plus the folded state.
- A mount that recovers a pending erase adds one block erase plus at most four spare attempts; a failed snapshot attempt adds one segment erase. The AlienFS wear benchmark reports measured values.

**Erase evidence and v1 writability**: `JOURNALED-ATOMIC` (`E1`) is a backend-internal crash-atomic erase. AlienFS v42 restricts NOR to silicon guarantees or a qualified invalidate-before-erase, so HW-HAL requests ratification of `JOURNALED-ATOMIC` for NOR and NAND (`D2`). Until then a raw-flash store is writable only on a part qualified as `V42-INVALIDATE` (both v42 certifications: safe `1 -> 0` re-programming of programmed units, and no `0 -> 1` reversal of invalidation bits by a partial erase). The supported-part table ships with no part qualified, so **in v1 no raw-flash store is writable until `D2` ratifies `JOURNALED-ATOMIC` or a part is qualified in review**; the `T1-Enc` demo and flow 3 of Section 9.2 assume ratification.

### 6.3 SPI-NOR (`os_hal_spinor`)

- **Supported-part table**: keyed by JEDEC manufacturer and device ID. It gives density, address mode, erase types, program page size, maximum program and erase times, reset sequence, status and error-flag registers, the program/erase suspend and abort behavior, the partial-page program limit, the factory unique-ID command, and the qualification flags `reprog_ok`, `erase_no_rev`, `erase_monotone` (an interrupted erase never clears a bit) and `unlimited_partial_program`. Parts without an entry or without `erase_monotone` are refused for writable mounts. Writable NOR also needs the affirmative flag `unlimited_partial_program` (any number of `1 -> 0` programs within a program page, without disturbing other bits), because journal slots and AlienFS slots and records share pages; a part merely listing no limit does not qualify. NOR has no bad-block management for the store: an erase failure there makes the device read-only, while a failing journal-pool segment is retired (Section 6.2).
- **Discovery**: JEDEC ID (`0x9F`), the SFDP Basic Flash Parameter Table (density, erase types, page size, address bytes) and, for 4-byte addressing, the 4-Byte Address Instruction Table; dedicated 4-byte opcodes are used only when that table (or the part entry) declares them, never the stateful `EN4B` mode. A part above 16 MiB without declared 4-byte opcodes is refused, never driven with 3-byte commands.
- **Geometry**: `erase-block-size = 4096`, `prog-unit = 1`, `ppage` from the part (typically 256); a program never crosses a program page. NOR with on-die ECC is refused for writable mounts (`ERR_KIND`).
- **Commands**: `WREN`, then the program or erase opcode; `WEL` is checked before the command frame; completion is polled on `WIP` with the part's maximum time as the deadline.
- **Classification**: a command is unstarted until the first byte of its first command frame is clocked. Read-only preflight frames (status reads, blank checks) belong to the preflight, not to the mutating operation, so they never issue it; a brown-out after them still refuses the operation as not issued. Root 23 classifies the whole operation, so an earlier durable `PROG` or `INTENT` already makes it issued, and a failed program is never retried on the same addresses.
- **Protection**: block-protect bits are configured at provisioning and never changed at runtime; mount refuses a writable store overlapping a protected range or the manifest `wp` range.

### 6.4 SPI-NAND & Bad Blocks (`os_hal_spinand`)

- **Commands**: page read to cache, then read from cache; `WREN` before program load/program execute and before block erase; get/set feature for protection, configuration (on-die ECC enabled) and status (`OIP`, `E_FAIL`, `P_FAIL`, ECC status). Part-specific layouts (spare bytes, ECC status encoding, factory bad-block marker pages and bytes, cache addressing) come from the supported-part table.
- **Geometry**: `prog-unit` = page size (2 KiB or 4 KiB, within the AlienFS bound `<= min(erase_blk, max_rec_payload / 2)`), `erase-block-size` = block size; the minimum AlienFS partition is `16 * erase_blk` plus four metadata blocks.
- **Program rules**: one program per page between erases and ascending page order within a block (both enforced by `cert_from`); `is-range-blank` additionally requires an ECC status of "no errors".
- **Bad blocks**:
  - Factory-marked blocks are recorded at `FORMAT` and never erased. Logical block `i` maps to the `i`-th good physical block; the remaining good blocks are spares, and the effective map stays one-to-one (Appendix B.2).
  - A program failure appends verified `FAILED` and `BAD(phys)` pairs before reporting the failure. Runtime never writes bad-block markers, because they would reprogram a page that may hold live data; the journal, carried into `FORMAT`'s fence record, is the durable record. The logical block becomes `BAD`: its committed pages stay readable through the old mapping, but no unit is certifiable, so AlienFS moves on.
  - The next `erase-block` of that logical block, or the recovery of an interrupted one, erases a spare whenever the mapped block is on the grown-bad list, and its `DONE(blk, phys', count)` switches the mapping. An erase failure appends `BAD(phys)` and retries on a spare (at most 4 per erase); only a fully erased spare is used. Replay applies the same rule deterministically: a `DONE(blk, phys', count)` with `phys'` different from the current `eff(blk)` adds `blk` to the sticky `retained` list, because remaps happen only away from failed blocks, whose old copies may survive. Snapshots carry the bad lists, every remap, the retained list and the sticky `media_history` flag (Appendix B.2), and `FORMAT` carries the bad lists and that flag into its fence record.
  - An exhausted spare pool makes the device read-only.
  - A power cut between a program failure and its `BAD` append loses that finding: the block stays in service until it fails again (Section 1.2). `E1`..`E5` are unaffected because the failed range is still covered by its `PROG` and torn, by a surviving `FAILED` or as an unclosed `PROG`, so it is reported `range-maybe-torn` until its block's erase. Parts are qualified so that a failed or interrupted page program does not disturb other pages of the block; without that, the part is not supported for writable mounts.
- **Journal pool**: a pool segment whose erase or program fails is retired (Section 6.2), with a `RETIRE` pair in the journal of the current power cycle or an entry in the next snapshot's retired list. It is never written again, and `FORMAT` carries it forward. No marker is written into it. Fewer than three usable segments make the device read-only.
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
8. An operation is issued as soon as any of these has happened (an OR of positive milestones): a journal append attempted, a mutating command frame sent (read-only preflight frames excluded), or delivery to an untrusted driver. Before that it is `not-issued`, and a power-fail warning refuses it as such; once issued it stays issued (Root 23 is sticky). Flushes follow the same rule. A command-free operation (an empty flush) returns `DevOk` without consulting Root 23. On overwritable backends the milestone is the first command frame, or delivery to an untrusted driver such as `blk_drv`, whichever comes first. The parent AlienFS commitment is AlienFS's to classify (v42 Stage 3/4 and `FsCommittedRepairPending`; `D2` item a).
9. Reads after a completed write return the written bytes; overwritable media declare `TWO-PHASE` or `ATOMIC-UNIT-WRITE` evidence (Section 7.4).
10. **Mount protocol**:
    - `open-ro(token)` takes an exclusive media token, binding the device instance (`media_id`), the partition and the journal identity. The token is held through any writable mount until unmount, so the medium cannot be replaced or re-provisioned under AlienFS. `open-ro` performs zero media writes, replays the journal once, and returns its journal epoch `(first seq, last seq)`.
    - `PENDING` blocks are reported through `range-pending-erase(off, len)`. `is-range-blank` stays false for them (it remains a physical, safe-to-program certificate) until `promote-rw` completes their erase.
    - Classification (`D2` items i and k): HAL contributes two pre-classes, applied first.
      1. Pending erase: `BLANK` for read-only inspection. A pending log block counts as a dirty tail requiring compaction, and that decision stays pinned after recovery cleans it.
      2. `range-maybe-torn`: `TORN`, before any CRC, header or MAC check, so a CRC-valid alias never reaches v42's abort paths.

      Every other slot goes through v42's own `AOSB` and `AOSK` classifiers unchanged, including the full-stride physical `BLANK` rule (`is-range-blank`, which is false for consumed holes), `INVALID_HEADER` only with a valid CRC, the `AOSK` outer-CRC and bad-MAC abort, and verbatim repair of authenticated bytes.
    - AlienFS calls `promote-rw(token, epoch, witness)` only after its own read-only replay (`AOSB` row selection, `AOSK` authentication, log reconciliation, and the boot design's anchor verdict) has decided to write, and never in a zero-write state (Rows 1 and 4, failed `AOSK` authentication) (`D2`).
    - `witness` is the complete, versioned `AOSW1` byte encoding of Appendix B.6, in two parts:
      - **Precondition**, checked before any mutation: the token, device attachment generation, journal epoch, the anchor verdict re-read under the boot design's version pin (held until AlienFS publishes authority), and physical evidence. Under the token the journal is replayed again from media and must equal the cached replay, so a marginal record that flips between views refuses promotion with zero writes. The evidence is digests of erase blocks 0-3 and every log range relied on. It excludes `PENDING` blocks, torn extents and ECC-fault ranges, whose raw bytes are unstable; their descriptors and fault classes are hashed instead.
      - **Semantic witness**, compared after recovery: the `AOSB`/`AOSK` authority decision (every slot classification under the precedence above, the selected rows, the authenticated `AOSK` sources) and the log replay and repair decisions.
    - Before the first recovery or rotation write, `promote-rw` re-checks the precondition, refusing with `ERR_STALE` and zero writes on any mismatch. It then reuses the cached replay, runs recovery and writes its snapshot. Afterwards only the semantic witness is compared, recomputed by the same projection from the recorded pending-range descriptors and the pinned dirty-tail decision. Recovery and the new snapshot legitimately change pending bytes and the journal epoch, so those are excluded; a difference is `ERR_CORRUPT`. Physical blank certificates for repair destinations are checked independently. `promote-rw` returns the new journal epoch, which AlienFS pins.
    - A failed `promote-rw`, including recovery that cannot find a spare, leaves the device read-only until the token is released and the medium is mounted again. AlienFS keeps the token and the projected decision pinned through its Step C and the publication of authority.
    - No authority is published until recovery succeeds. A physical wipe is acknowledged only when, for both old key-copy locations captured before the wipe (both `AOSK` mirrors, with their effective physical blocks and erase generations), `erase-completed` holds and `media-retains-erased-data` is false, and `media-history-unclean()` is false (rule 11); otherwise the wipe is reported as logical.
    - `open-raw` is a supervisor-only diagnostic read of physical bytes without the virtual view.
11. `media-retains-erased-data(blk)` is true, so AlienFS treats a key-slot wipe as logical only (its Section 1.2 caveat), on every FTL-backed or remapping backend (NVMe, VirtIO-Blk) unless the board qualifies it for physical destruction, and on raw NAND whenever the block is on the retained list or its history was lost. Both queries are scoped to the current store generation: `media-history-unclean()` reports the sticky `media_history` flag, set when copies from an earlier generation may survive in bad or retired blocks, and AlienFS never uses a current-generation answer to acknowledge destruction of an earlier generation's keys. `erase-completed(blk)` reports a durable `DONE` for the block's last erase (raw flash) or a completed two-phase erase (overwritable media, Section 7.4). Neither is a physical key-destruction certificate beyond those terms, and a virtual erased view is never evidence of key destruction.
12. A backend that cannot meet rules 2-5 mounts read-only and its writable mount fails `ERR_KIND` (AlienFS v42 names `ERR_INVAL`, which is not a registry code; alignment requested in `D2`).
13. `range-maybe-torn(off, len)` (raw flash) is true iff the range overlaps a torn extent (Section 6.2): a `FAILED` extent, an unclosed `PROG` extent, or one carried in the snapshot's torn list. These persist until the block's next erase. AlienFS classifies such slots as `TORN` even when their CRC verifies (`D2` item i). Writes reported `DevOk` always have a durable `VERIFIED` pair and are never flagged.
14. `torn-pressure()` reports how much torn budget remains. Past the ordinary threshold, untagged writes are refused with `ERR_LIMIT`, while reclaim-tagged writes and erases continue. AlienFS then relocates the live data of the blocks `range-maybe-torn` names, publishes both mirrors and erases those blocks (`D2` item m).

---

## 7. Real-Metal Platform & Ring-3 Drivers

### 7.1 Boot Handoff, Early DMA Protection & Firmware Discovery

- **Handoff**: x86-64 PVH (AlienOS VMMs and others) and Multiboot2 (hardware), with the RSDP from `hvm_start_info.rsdp_paddr` or the Multiboot2 ACPI tags; AArch64 Linux `Image` protocol of the freestanding boot track (`D4d`) with the DTB address in `x0`.
- **Early DMA protection** (before any enumeration or driver). Protection starts when step 2 enables translation. Each supported platform qualifies one of two contracts with the boot design: a pre-entry DMA stop (no device can write the RAM Stage 1 verified, before the kernel gets control), or continuous inherited protection (validated as below, including requester aliases, peer-to-peer routes and translation caches). Without either, DMA before step 2 is the stated residual of Section 1.2. Signed-boot profiles refuse such platforms, and later containment never authenticates RAM exposed earlier. Pre-existing firmware DMA is distinguished from DMA the HAL itself enables, which happens only after step 2 and only per grant.
  1. Discover the IOMMUs (DMAR on x86-64; DT `iommu-map`/`iommus` on Arm64).
  2. Install blocking tables:
     - VT-d: install a root table whose only present context entries are identity mappings of each RMRR range, for exactly the devices that RMRR names, after checking that every range lies in firmware-reserved memory that the kernel never allocates. Enable queued invalidation and interrupt remapping with compatibility-format interrupts blocked, then enable translation, then disable any firmware protected-memory regions (`PMEN`).
     - An inherited state counts as protection only when the kernel reads translation enabled (`GSTS.TES = 1`), first issues global context-cache and IOTLB invalidations polled to completion (so no stale cached translation survives), and then validates that the inherited tables block every requester and alias, except the RMRR ranges of the requesters those RMRRs name. The DMAR `DMA_CTRL_PLATFORM_OPT_IN_FLAG` alone is not evidence, and the platform contract must cover peer routes and requester aliases.
     - These kernel checks are continuation checks only. They cannot show that a write already past translation, or issued through a cached mapping before the invalidation, did not reach memory. Protection before kernel entry is the platform and Stage-1 contract's to establish: requester and peer-path coverage, the verified RAM excluded from every inherited mapping, and in-flight DMA drained before Stage 1 retains its first verified payload byte (`D7`). A platform qualifies continuous inherited protection only with that contract, and Section 5.4's stricter reset qualification still applies.
     - The kernel then builds its own tables with exactly the same allowed set. It switches the root table pointer with translation kept enabled (`SRTP`, then wait for `GSTS.RTPS`), issues global context-cache and IOTLB invalidations polled to completion, and only then disables `PMEN`, waiting for its status bit. Both tables block the same requesters throughout, so there is no window.
     - Otherwise the window before step 2 remains the stated residual.
     - SMMUv3, in this order: set `GBPA.ABORT` through the `GBPA.UPDATE` handshake (write with `UPDATE = 1`, poll until it clears); disable an inherited enabled unit (`SMMUEN = 0`, wait for `CR0ACK`), after which `GBPA.ABORT` governs new traffic but recalls nothing issued earlier (the contract above covers that); with the queues disabled, program `CR1` (table and queue cacheability and shareability) and `CR2`, then `CMDQ_BASE`, `EVENTQ_BASE` and their `PROD`/`CONS` indices (zeroed), then set `CMDQEN` and `EVENTQEN` and wait for `CR0ACK`; install a stream table whose entries all abort (`STRTAB_BASE`, `STRTAB_BASE_CFG`; IORT RMR ranges handled like RMRRs, and the v1 DT boards have none); issue `CMD_CFGI_ALL`, then `CMD_SYNC` polled to completion; only then set `SMMUEN` and wait for `CR0ACK`.
     - The 52-bit policy aperture is intersected with the unit's actual address widths (VT-d `MGAW`/`SAGAW`; SMMUv3 `IAS`/`OAS`). Unsupported geometry, or a transition whose protection cannot be shown from entry through hand-off, is refused.
     - From here on every device DMA outside the RMRR ranges is blocked.
  3. During enumeration, clear Bus-Master-Enable on every function firmware left enabled except RMRR-scoped USB controllers awaiting hand-off. Disable ATS, PRI and PASID in every function that implements them. A function behind an unknown or uncovered path is never attached.
  4. Hand off firmware-owned USB controllers (Section 7.5), halt them, reset them and clear their Bus-Master-Enable, with a bounded wait. Then remove their RMRR entries and invalidate (context cache, then IOTLB with completion wait). A controller whose hand-off is not qualified under the platform's contract, or fails, stays unassigned.
  5. Only then attach drivers.
- **ACPI (static tables only)**:
  - Checksums: the RSDP checksum over 20 B and, for revision `>= 2`, the extended checksum over its `Length` field (`>= 36`); every table's checksum is zero over its declared length.
  - Bounds: every length lies inside the mapped region, and every substructure length is at least its header.
  - Tables read: XSDT, MADT, MCFG, DMAR, FADT (revision-dependent fields, `RESET_REG`, `PM1a_CNT_BLK`/`PM1b_CNT_BLK`, `SLEEP_CONTROL_REG`, hardware-reduced flag), HPET, SPCR.
  - MCFG entries, BARs and DT `ranges` are resolved to effective physical ranges and accepted only inside permitted apertures, with duplicate or ambiguous bindings refused.
  - Each generic address structure is accepted only for its named purpose (`RESET_REG`, the PM1 control blocks, `SLEEP_CONTROL_REG`), bound to a board-qualified register address and bit mask, never as general register authority, and only in system memory (naturally aligned, access size matching a register width of 8, 16, 32 or 64 bits) or system I/O (8, 16 or 32 bits), with a non-zero address, a bit offset and width inside the access size, and an address inside a permitted aperture: never RAM, kernel memory, or IOMMU, interrupt-controller or other device registers. Revision-dependent fields are read only when the table's length covers them.
  - No AML is read: S5 sleep types come only from the manifest constants `ACPI_S5_SLP_TYPA/B`; without them ACPI power-off is disabled.
- **DTB**:
  - Layout: a version 17 header; the memory reservation block, structure block and strings block are pairwise disjoint, lie after the header and inside `totalsize`; reservation entries end with a zero entry before the structure block.
  - Tokens: `BEGIN_NODE 1`, `END_NODE 2`, `PROP 3`, `NOP 4`, `END 9`; nesting depth `<= 32`; at most 4,096 properties; NUL-terminated names inside their block.
  - Resolution: `#address-cells`/`#size-cells` (each at most 4), phandles that resolve to an existing node; `reg` and `ranges` translation through the parents; `interrupt-parent` inheritance and phandles; `#interrupt-cells` of the interrupt parent (GICv3 three-cell specifiers: SPI `n` -> INTID `32 + n`, PPI `n` -> `16 + n`); `interrupt-map` for PCI INTx; `compatible`, `/memory`, `/chosen` and `/psci`.
  - Appendix C.3 is a token and interrupt-parent fixture with a GICv3 interrupt parent; it is not a complete board description.

- **MMIO contract** (all device MMIO, ECAM, IOMMU and GIC mappings):
  - Mappings are uncached: `UC` on x86-64, `Device-nGnRE` (`Device-nGnRnE` for ECAM) on AArch64. Write-combining is allowed only for prefetchable BARs a grant explicitly permits.
  - Leaves access registers at their exact width, never split or widened.
  - After a control, mask or reset write that a protocol step relies on, the driver reads back a register of the same function (or bridge) before starting any delay or poll.
  - Each driver track freezes a register table (width, attributes, side effects, readback-required writes) that the drivers suite checks. Checked Alien-S accesses and fences supply none of this by themselves.

### 7.2 PCIe Enumeration, Isolation Groups & Interrupts

- **ECAM**: an MCFG entry's base corresponds to bus 0 of its segment (`addr = base + (bus << 20 | dev << 15 | fn << 12)` for `start_bus <= bus <= end_bus`); a DT `pci-host-ecam-generic` `reg` starts at the first bus of `bus-range` (`addr = reg + ((bus - bus_start) << 20 | dev << 15 | fn << 12)`). Both are normalized to a typed segment/bus origin before use.
- **Enumeration**: vendor `0xFFFF` is absent; header types 0 and 1; BARs (including 64-bit pairs) are sized with memory/I/O decode and bus mastering disabled and their firmware values restored; v1 keeps firmware assignments and validates that BARs lie inside host-bridge windows, never overlap RAM or each other, and fit below `2^52`. Capability lists are walked with at most 48 standard and 1,024 extended steps, rejecting cycles and out-of-range pointers. MSI-X table and PBA locations (BIR, offset, size) must lie inside their BAR.
- **Isolation groups**:
  - Bridges: every bridge or port between a function and the root complex must have ACS Source Validation, Request Redirect, Completion Redirect and Upstream Forwarding both advertised **and enabled**; otherwise every function below it joins one group.
  - Multi-function devices: all functions of one device always join one group. ACS advertised by the endpoint itself is not trusted, since endpoint firmware is outside the TCB.
  - Aliases and coverage: requester-ID aliasing (PCIe-to-PCI bridges, phantom functions) merges the aliases, and a function not covered by an IOMMU unit (DRHD scope or include-all; DT `iommu-map`) is refused.
  - Mapping: a group maps to exactly one IOMMU domain and one driver domain; a grant that would split a group is refused; faults and resets fence the whole group.
- **Resets** act on a physical reset domain, the set of functions a reset method affects, and are used only when every function in that domain is fenced:
  - Function-level reset only when the function advertises it, after waiting (bounded) for `Transactions Pending` to clear, followed by 100 ms and a configuration restore.
  - Secondary bus reset only when every function below the bridge belongs to fenced groups.
  - Otherwise the driver's class reset.
- **Interrupts**: x86-64 MSI/MSI-X go through VT-d interrupt remapping with source-ID validation and the compatibility format blocked; Endpoint mask bits (MSI-X vector control, per-vector MSI masks) are implemented by the device: they stop compliant devices and, being kernel-owned, keep a compromised driver from unmasking, but they bind no misbehaving endpoint. Untrusted devices therefore use MSI-X or per-vector-maskable MSI only with the host-side emergency stop of Section 7.7; otherwise only trusted devices may use MSI. On x86-64, INTx is trusted-only, and the untrusted vectors bound to one designated CPU never exceed the 16 of its lowest priority class (`V3`). Arm64 v1 uses PCI INTx through `interrupt-map` to GICv3 SPIs; an SPI shared by functions of different groups merges those groups, and level-triggered sources stay masked at the distributor until the driver acknowledges. MSI-X tables are kernel-owned: never mapped to a driver (Root 3, whose `msix_lo`/`msix_hi` is the page hull of the table and PBA within the mapped BAR, empty when they live in another BAR) and programmed only by the kernel's `irq_register`. An interrupt storm (more than `IRQ_STORM_PER_MS` per millisecond) masks the source and quarantines the group.

### 7.3 IOMMU Programming, DMA Lifecycle & Revocation

- **DMA coherency and ordering**: v1 admits NVMe, xHCI and NIC devices only where device DMA is cache-coherent for the exact requester path (x86-64; Arm64 with DT `dma-coherent`, or on ACPI boards a signed board-map classification, since v1 evaluates no AML such as `_CCA`), so queues, completions, PRP lists and payloads need no cache maintenance; other devices are refused. Coherence does not order ownership: every producer issues a release barrier (`DMB OSHST`, or `SFENCE` where stores are weakly ordered) after writing ring entries and before the doorbell, and every consumer issues an acquire barrier (`DMB OSHLD`) after seeing a phase or cycle bit and before reading the entry. Only the kernel-resident embedded DMA path of `T1` handles non-coherent memory, with clean-before-device-read, invalidate before and after device-write, and cache-line-exclusive buffers.
- **Attach gating**: a unit is used only with a 4 KiB translation granule, at least 48-bit input addresses, coherent table walks and, on SMMUv3, coherent command and event queues (`ECAP.C`, `IDR0.COHACC`), complete requester coverage, and an acknowledged enable (`GSTS` bits; `CR0ACK`).
- **Intel VT-d** (legacy translation): requires `CAP.SAGAW` with 4-level tables, `ECAP.QI` and `ECAP.IR`; one domain ID per isolation group; context entries with translation type "untranslated only" (no ATS). After any change, in order: context-cache invalidation; domain-selective IOTLB invalidation with the drain-read and drain-write bits when `CAP.DRD`/`CAP.DWD` advertise them; interrupt-entry-cache invalidation after any IRTE change; each followed by an invalidation-wait descriptor whose status write is polled with a deadline. Fault recording registers and the fault interrupt quarantine the faulting group; an invalidation timeout fails closed (Section 7.7).
- **Arm SMMUv3**: requires `IDR0.S2P` (stage 2); `GBPA.ABORT` is set before `CR0.SMMUEN`; a linear stream table when `2^SIDSIZE` entries fit in 64 KiB, otherwise a two-level table; stage-2 stream table entries with one VMID per group and a 4 KiB granule; configuration changes use `CMD_CFGI_STE`, translation changes `CMD_TLBI_S2_IPA` or `CMD_TLBI_S12_VMALL`, each followed by `CMD_SYNC` polled with a deadline; `CR0ACK` is checked after every enable change; the event queue and `GERROR` quarantine the faulting group or fail closed.
- **Kernel services** (five new Tier-2 service names in `lib/os_sys.aln`, through the shared append window; `ERR_NOSYS` on drivers without them): `dev_mmio_map` (Root 3), `dev_dma_map` (Root 5), `dev_dma_unmap`, `dev_dma_lend` (DMA-only lending of kernel I/O buffers: mapped in the device's IOMMU domain, never in the driver's CPU address space; called only by the kernel-side lender, never by a driver holding a device capability), `dev_reset`.
- **Driver allowlist**: a driver domain may call only `ipc_send_move`, `ipc_recv` and `ipc_wait` on its broker channel, `irq_register` and `irq_ack`, `dma_alloc_pinned` (DMA-granted drivers only), `mem_alloc_pages` and `mem_unmap` for its own private memory, `cap_inspect`, `clock_ns`, `yield`, and the services `dev_mmio_map`, `dev_dma_map`, `dev_dma_unmap` and `dev_reset`. Every other syscall and service is refused. Interrupts reuse the Layer-0 syscalls: an `IRQ` grant mints one `irq` object per vector, and `irq_register`/`irq_ack` apply Root 4. The existing `dma_alloc_pinned` allocates driver-private pinned frames (`frame_kind 0`) charged to the domain; it refuses a frozen `(dom, gen)`, and its frames are mapped only through `dev_dma_map`.
- **Frame reuse belongs to the kernel**: a driver's unmap request, or a lender's request to return a lent buffer, only clears the entry and starts invalidation; a driver's report that the device stopped using the IOVA is never trusted, and neither is any device-reported state (Bus-Master-Enable compliance, `Transactions Pending`, ordering attributes).
  - A frame, IOVA or IOMMU domain ID is reused only after one of two qualified barriers. The first is an invalidation whose completion drains every earlier translated read and write: on VT-d, IOTLB invalidation with `CAP.DRD`/`CAP.DWD` advertised and the drain bits set, then the wait descriptor; on SMMUv3, TLB invalidation completed by `CMD_SYNC` on implementations qualified for that property. The second is a platform reset qualified to stop all DMA.
  - Platforms with DMA grants (so with qualified resets, Section 5.4) but no qualified invalidation barrier refuse `dev_dma_lend` and repeated unmaps. Their drivers use a fixed set of driver-private frames, mapped once and released only at such a reset: a bounded pin rather than a leak per I/O.
  - A successful device, class or function reset alone never releases a frame.
- **DMA pins and loans are part of frame lifetime**: `dev_dma_map` and `dev_dma_lend` take a per-frame pin count under `FrameLock` (rank 10, between `InstallLock` and `DmaMapLock`), the same synchronization as moves, staged move reservations, revocation and frees. These are mutually exclusive, so a staged move won before a pin prevents the mapping, and a pin prevents the move.
  - A lent kernel buffer has a separate loan record (owner kernel, loan to one group and generation). The driver gets no CPU handle and no IPC authority over it; Root 5's `frame_holder` for `frame_kind 2` is that loan's driver. While a frame is pinned, both IPC move paths (direct and staged) and allocator reuse refuse it. An IOVA range is mapped only if it overlaps no live mapping of the same IOMMU domain, and each mapping covers whole pages of one frame run inside the granted window. On every terminal path (unmap, revoke, crash, `domain_fail`, failed recovery), pinned frames pass to one kernel retirement owner, which releases them only after a qualified barrier.
- **Installed authority dies with its capability**: every MMIO mapping, bound vector and IOVA mapping is registered under the capability slot `(slot_id, slot_epoch)` that authorized it.
  - **Installation**: under the isolation group's `InstallLock[group]` (ordered before `DmaMapLock` in rank 10, never held across a device wait), the installer evaluates Root 2 against live epochs, then publishes and registers the entry exactly once.
  - Every lock-taking invalidator takes the same lock to mark authority dead: revocation of a slot or any ancestor (all of a driver's slots and their descendants lie in one group, `V4c`), and slot or device epoch bumps.
  - The quarantine latch runs lock-free in interrupt context, so publication is interlocked with it by an admission claim.
    - The group's state and claim count share one atomic word. An installer increments the claim count only while that word says `RUNNING` (binding a vector also requires `RUNNING`), publishes, then drops the claim.
    - If the installer then finds the group no longer `RUNNING`, it masks the vector it just bound itself.
    - The teardown worker waits for the claims to drain before its final mask and sweep.
  - So no entry published after any invalidation survives it.
  - **Revocation**, and the other invalidations, run before the invalidating call returns: mark authority dead under `InstallLock[group]`, then sweep. The sweep unmaps the MMIO pages with a TLB shootdown, masks and unbinds the vectors and waits for in-flight handlers, and unmaps the IOVAs under the reuse rule above.
  - Finite leases are refused on MMIO, IRQ and DMA caps, whose installed entries are used asynchronously; leases apply only to broker endpoints (`CLASS`), whose every use passes Root 2 at the kernel. The kernel's lease timer fires at `lease_exp + 1` ms, matching Root 2's inclusive `now_ms <= lease_exp`.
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
  - PRP lists only: PRP1 dword-aligned; PRP2 is a page pointer when the length remaining after PRP1's first-page offset fits one page, else a list pointer; at most `MDTS` per transfer; list pages inside the driver's DMA window. Identify fields are decoded per the NVMe base specification revisions the track supports (1.4 and 2.0); any other revision, or an unsupported field combination, selects `TWO-PHASE`.
  - Commands: `READ 0x02`, `WRITE 0x01` (FUA when requested), `FLUSH 0x00` when `VWC` reports a volatile write cache.
  - Completions are matched on `(SQ ID, CID)` and accepted only for an outstanding command with the expected phase tag and a sane SQ head pointer.
  - Queue memory, queue IDs and CIDs are DMA state: their frames and IOVAs follow the reuse barrier of Section 7.3, and `CSTS.RDY = 0` alone is not that barrier.
  - Queues are created with Create I/O CQ, then Create I/O SQ. Their labels and memory are reused only after retirement: every software worker on the queue has stopped, and the queue is deleted (Delete I/O SQ, then CQ, both completed) or the controller reset has reached `CSTS.RDY = 0`. They are then recreated in fresh, zeroed memory, so no completion crosses a retirement. A CID is not reused until its completion has been consumed, and an unmatched completion quarantines the group.
  - `MDTS` is decoded as `2^MDTS` minimum pages (`0` means no limit, capped by the PRP list size), and `AWUPF`/`NAWUPF` as zero-based LBA counts (`NABSPF` is handled under erase evidence below); any unsupported or inconsistent value selects `TWO-PHASE` and the smallest transfer. Every decoded field is range-checked before it is used as a shift or index.
  - The wire `NLB` is zero-based, so Root 7 checks `count = NLB + 1`. The Appendix C.5 fixtures assume 512-byte LBAs; on 4 KiB-LBA media eight LBAs need a PRP list.
- **`FsBackend` mapping**: `prog-unit` = LBA data size (512 B or 4 KiB); `erase-block-size = max(4096, 8 x LBA size)` so each superblock block keeps 8 slots; `usable-bytes` = partition size; `flush` = `FLUSH` and wait.
- **Erase evidence**: `ATOMIC-UNIT-WRITE` only when every admitted erase is one qualified command; otherwise the AlienFS `TWO-PHASE` erase (`0x00`, `FLUSH`, `0xFF`, `FLUSH`) applies. Every command of either `TWO-PHASE` pass satisfies one predicate over its start LBA and length: inside one atomic unit (`AWUPF + 1` LBAs, or `NAWUPF + 1` when `NSFEAT` bit 1 is set), within `MDTS` and one PRP list, and inside one boundary or wholly below `NABO`, with FUA or a following `FLUSH` as its durability mode. A single-LBA command always meets the unit part, since the unit is at least one LBA, and commands are split at every boundary. The whole zero pass is durable (`FLUSH` completion, or FUA) before any erased-pattern write. The fields used, identical in revisions 1.4 and 2.0 for the NVM command set:

  | Field | Source | Rule |
  | :--- | :--- | :--- |
  | `AWUPF` | Identify Controller, zero-based LBAs | atomic unit `AWUPF + 1` |
  | `NAWUPF` | Identify Namespace, zero-based | replaces the unit (`NAWUPF + 1`) only when `NSFEAT` bit 1 is set |
  | `NABSPF`, `NABO` | Identify Namespace | `NABSPF = 0`: no boundary. Otherwise the boundary size is `NABSPF + 1` LBAs (zero-based, as `AWUPF`), boundaries start at LBA `NABO` of the namespace and repeat every boundary size, and the erase block must lie inside one boundary. LBAs below `NABO` form a partial first region, and a write there is qualified only if it ends at or before `NABO`; `NABO` at or above the boundary size is a reserved combination |
  | `MDTS` | Identify Controller | the erase block must fit one transfer (`2^MDTS` minimum pages, `0` no limit) and one PRP list |
  | `VWC` | Identify Controller | with a volatile cache, each erase write uses FUA and `flush` sends `FLUSH`; durability counts only from FUA or `FLUSH` completion |

  Any other revision, a reserved combination or a value outside these rules refuses writable mode: `TWO-PHASE` is used only when the table affirmatively qualifies each of its commands. Fixtures straddle each candidate boundary, set `MDTS` below one erase block, and exercise controller and namespace values.
- **Errors**: controller fatal status (`CSTS.CFS`), timeouts and IOMMU faults quarantine the group; recovery is a controller reset and the teardown of Section 7.7, never a silent replay. v1 binds namespace 1.

### 7.5 USB xHCI, HID & the Input Broker (`os_hal_xhci`, `os_hal_hid`, `os_hal_inputd`)

- **Controller bring-up**:
  - Legacy hand-off through the `USBLEGSUP` extended capability: set OS-owned, wait for BIOS-owned to clear, disable the SMI enables in `USBLEGCTLSTS`.
  - Halt (`Run/Stop = 0`, wait `HCH = 1`), then `HCRST` (wait for `HCRST` and `CNR` to clear).
  - Configuration: page size from `PAGESIZE`; context size 32 or 64 bytes from `HCCPARAMS1.CSZ`; `MaxSlotsEn`; scratchpad buffers (count from `HCSPARAMS2`, page-aligned, array pointer in `DCBAA[0]`, all driver-private DMA).
  - Rings: a command ring and transfer rings (driver produces; the producer cycle state toggles at a Link TRB with Toggle Cycle set) and an event ring segment table (driver consumes, accepting a TRB only when its cycle bit equals the consumer cycle state, which toggles when the dequeue pointer wraps from the last segment of the table back to the first, not at each segment). Ring and dequeue pointers must stay inside their segments, and `ERDP` updates set `EHB`.
  - Interrupter 0 with moderation, then run.
- **Enumeration** (root-hub ports only):
  - Port reset: USB2 port reset, or USB3 warm reset when the link needs it.
  - Slot setup: `Enable Slot`, then `Address Device` (`BSR = 0`) with the initial endpoint 0 max packet for the port speed (low and full speed 8, high speed 64, SuperSpeed 512) and the dequeue cycle state `1`. The first 8-byte device descriptor read then gives `bMaxPacketSize0`, decoded per speed (SuperSpeed encodes `2^n`, so `9` is 512 bytes), applied with `Evaluate Context` when it differs.
  - Bounded descriptor reads (`wTotalLength <= 4,096`, every `bLength` checked; every parse requires its exact minimum length, for example 8 bytes before `bMaxPacketSize0` is read, with the residual validated against the submitted TD, so a Short Packet event alone never completes the control TD; after a successful Status Stage the data is parsed when its verified actual length meets the parser's minimum, and only then are the TD and its resources retired), then `SET_CONFIGURATION`, `SET_PROTOCOL (boot)` only for an interface whose subclass is boot (`1`), `SET_IDLE` (a stall is tolerated), and `Configure Endpoint` for the first boot interface.
  - TRB types: `Normal 1`, `Setup 2`, `Data 3`, `Status 4`, `Link 6`, `Enable Slot 9`, `Address Device 11`, `Configure Endpoint 12`, `Evaluate Context 13`, `Reset Endpoint 14`, `Stop Endpoint 15`, `Set TR Dequeue Pointer 16`. Events: `Transfer 32`, `Command Completion 33`, `Port Status Change 34`.
  - Completion codes are handled per a frozen table:
    - Success, and Short Packet on IN transfers (including control reads during enumeration), complete normally.
    - Codes that halt the host endpoint (Stall, Babble, USB Transaction Error) recover with `Reset Endpoint`, then `Set TR Dequeue Pointer` (with the dequeue cycle state). A stalled non-control endpoint also gets the USB `CLEAR_FEATURE(ENDPOINT_HALT)` request to the device.
    - A transfer ring is re-rung only once its endpoint reads `Running` or `Stopped` with the dequeue pointer set past every retired TD, and only for TDs not yet completed; a stalled non-control endpoint also needs the device's `CLEAR_FEATURE(ENDPOINT_HALT)` to complete first.
    - A failed command is never treated as an endpoint state. Before any recovery command, the driver reads the endpoint's state from the output device context and applies only the transition legal from it: `Running` -> `Stop Endpoint`; `Halted` -> `Reset Endpoint`, then `Set TR Dequeue Pointer`; `Stopped` or `Error` -> `Set TR Dequeue Pointer`. Each step waits (bounded) for its Command Completion and re-reads the state. `Disabled`, any other state, or a Context State Error on the recovery command itself quarantines the group.
    - A second failure within one second quarantines the group.
- **Reports**: 8-byte keyboard and 3-byte mouse boot reports; the transferred length is the requested length minus the event's residual. A shorter report becomes a sequenced loss marker for its attachment (never padded with stale buffer bytes), as does a keyboard report whose key array holds `ErrorRollOver` (`0x01`) or another error code: never a set of presses or releases, and only a later complete baseline restores the state. Extra bytes are ignored. There is no report-descriptor parser in v1.
- **Input admission, ordering and state** (desktop prerequisites `P3`/`P7`):
  - `inputd` keeps authorization state per attachment and class (keyboard, pointer). Touch and pen have no v1 driver and are refused.
  - Per-attachment token buckets apply, with round-robin across attachments, so a flooding device cannot starve authorized ones. Button-bitmap changes are emitted as ordered, non-coalescible `PTR-DOWN`/`PTR-UP` edges before any motion coalescing. Only pointer motion and wheel deltas are coalesced, before sequencing; key and button edges never are.
  - Anything a bucket drops becomes a loss marker in the event sequence before the watermark may cross it, and the attachment's state becomes unknown until its next snapshot.
  - Every delivered event carries an observation interval `[t_lo_us, t_hi_us]` (HAL `mono_us`). `t_lo_us` is `usb_drv`'s first observation, at the xHCI Transfer Event; `t_hi_us` is `inputd`'s delivery. Translation keeps the interval, and coalescing keeps the earliest `t_lo_us` and the latest `t_hi_us`.
  - One sequencer assigns a single global `in_seq` namespace, contiguous and monotonic in `t_hi_us`. It covers events, loss markers, snapshots, watermarks, and the device transitions attach, detach, authorize and revoke, each as a record `{attachment, attach_epoch, in_seq, t_lo_us, t_hi_us}`, so the watermark covers them too.
  - Every sequenced record carries `seq_epoch`. Epoch reset (desktop `P3`/`P7`) is separate from attachment resync:
    - After a genuine sequence loss (transport fault or `inputd` restart, as opposed to bucket drops, which are loss markers), `inputd` notifies the router, which sends `seq-reset-request{boot_id, retired_seq_epoch, request_id}` with a fresh `request_id`. Only a pair answering that live request is accepted: `SeqReset{boot_id, producer_incarnation, request_id, retired_seq_epoch, seq_epoch, cut_us, first_in_seq}` and then a complete `Inventory` bound to the same tuple, `{boot_id, producer_incarnation, request_id, retired_seq_epoch, seq_epoch, cut_us, first_in_seq, auth_version, attachments[(device_instance_id, attach_epoch, class, baseline, baseline_valid)]}`, taken at one upstream cut. `baseline_valid = 0` marks an attachment whose state is unknown at the cut. `seq_epoch` is issued by the kernel, one counter per boot.
    - The router acknowledges with `seq-reset-ack{boot_id, producer_incarnation, seq_epoch, request_id, next_in_seq, adv_seen}`, naming the first `in_seq` it is missing; `adv_seen` echoes the frozen `retain_last`, or the empty-range marker, from a watermark advertisement it has seen, and is set only after one. `retain_last` is frozen at the first valid acknowledgment of the pair, and `inputd` retains and retransmits `[first_in_seq, retain_last]` until an acknowledgment passes it.
    - The desktop intersects its own authorization table with the inventory, never takes the union.
  - `inputd` sends a completeness watermark `{seq_epoch, in_seq, through_t_us, retaining, reset tuple, retain_last}` at least every 10 ms. `retaining = 1` exactly while a frozen reset retention range is not yet fully acknowledged; every watermark then advertises the exact frozen tuple and `retain_last`, or an explicit empty range, until a `seq-reset-ack` echoes it, and the router gives that advertisement a non-renewable deadline from pair acceptance. Unknown attachment state is carried by loss markers, snapshot `req_gen` and `baseline_valid`, not here. The watermark is sent even when idle, advancing it only after both `usb_drv`'s queue (reported per attachment with each batch) and its own have drained everything observed at or before `through_t_us`. These times are bounds under `usb_drv`'s trust (Section 1.2), not hardware attestations.
  - `InputSnapshot{boot_id, seq_epoch, attachment, attach_epoch, in_seq, t_us, class, state, reason, req_gen, request_id}` is sent after every attach (`reason = 1`), after every authorization (`2`), and once per `resync-request{boot_id, seq_epoch, attachment, attach_epoch, request_id, after_in_seq}` (`3`, echoing `request_id`; `0` for reasons 1 and 2).
    - `req_gen` has one authority: a per-attachment counter allocated only by `inputd`, advancing at every loss and authorization. Every loss marker carries the `req_gen` it allocated, and every snapshot the `req_gen` current at its cut. The router sends only `request_id`, and requests are deduplicated on `(boot_id, seq_epoch, attachment, attach_epoch, request_id)`.
    - Its `in_seq` is assigned at the baseline cut, under a barrier over that attachment's reports: every report observed before the cut gets a lower `in_seq`, every later one a higher one. The cut follows the loss or authorization it repairs.
    - `state` is the boot-protocol baseline: modifier byte and pressed key codes for keyboards, the button bitmap for pointers.
    - The router applies a snapshot only if its `req_gen` is at least that of the newest loss marker it has seen for that attachment. A request overtaken by a newer loss is answered by a snapshot cut after that loss, so one reply repairs both; repeated requests are idempotent.
- **Input routing (Root 8, `H9`)**: `usb_drv` forwards reports over IPC to `inputd`, which attaches `(device_instance_id, attach_epoch, authorized)` to every event.
  - Events from unauthorized devices are dropped on every profile, with one exception. While `dom=14` reports lock bootstrap (session state `NEVER-UNLOCKED` or `LOCKED`, no authorized keyboard attached, and the current lock frame latched; Root 8 `lock_bootstrap`, set only from its kernel-held channel), non-SAK keyboard edges from unauthorized attachments go only to `dom=14` as candidate edges, flagged `authorized = 0`, so the desktop can elect or re-elect the bootstrap attachment. Only the elected attachment's keys after that latch may carry passphrase bytes, and its lock screen alone consumes them (`D6`).
  - Device transitions reach the router or shell only as the sequenced records above.
  - Desktop profiles: every event goes only to the input router `dom=14`, which routes to applications through its own desktop capabilities (applications never see raw HID).
  - Other profiles: the secure attention sequence goes only to the shell (`dom=4`), and other events only to the focus holder.
  - Focus, leases and physical origin are wrapper inputs to Root 8, not facts it proves.
- **Keyboard authorization**:
  - A newly attached keyboard is unauthorized until one of two things happens. Either `dom=14` sends `HidAuthorize{boot_id, device_instance_id, attach_epoch, consent_id}` over a kernel-held channel, after a decision made with an already-authorized keyboard (pointer clicks never authorize keyboards). Or, during lock bootstrap, the kernel's own unlock transition authorizes exactly the still-live elected attachment that typed the successful passphrase, committed together with that successful unlock attempt and never on a verdict notification (`D6`). `lock_bootstrap` names the elected `(device_instance_id, attach_epoch)`.
  - An authorization names one attach epoch, so a replug needs a new decision, and queued reports from an old epoch are dropped.
  - Devices of every supported class present at boot are authorized only when the manifest constant `HID_BOOT_AUTHORIZE = 1` (single-user devices), and `HidAuthorize` applies per attachment to every class.
  - Boot HID does not attest physical identity, and these protections are only as strong as `usb_drv` itself (Section 1.2).

### 7.6 Arm64 Platform Core: GICv3, Generic Timer & PSCI

- **GICv3**:
  - Distributor: clear the group enables in `GICD_CTLR` and wait for `RWP`, set `ARE_NS` and wait again, then set `EnableGrp1NS` and wait. Implemented SPIs come from `GICD_TYPER.ITLinesNumber`; each SPI gets group, priority, trigger, enable and `GICD_IROUTER` affinity.
  - Redistributors: walk the frames, using the firmware-described stride when present (otherwise 128 KiB, or 256 KiB when `GICR_TYPER.VLPIS` is set), until the frame whose `GICR_TYPER` affinity matches the CPU's `MPIDR_EL1`, stopping at the `Last` bit. Clear `ProcessorSleep` in `GICR_WAKER` and wait for `ChildrenAsleep = 0`. SGI/PPI configuration is in the SGI frame, with `GICR_CTLR.RWP` waits.
  - CPU interface: `ICC_SRE_EL1.SRE = 1`, `ICC_PMR_EL1 = 0xF0`, `ICC_BPR1_EL1 = 0`, `ICC_CTLR_EL1.EOImode = 0` (a write to `ICC_EOIR1_EL1` drops priority and deactivates), `ICC_IGRPEN1_EL1 = 1`.
  - Acknowledge through `ICC_IAR1_EL1`. The special INTIDs `1020..1023` are never treated as device interrupts and are not EOIed.
- **Generic timer**: virtual timer PPI 11 (INTID `27`), `CNTFRQ_EL0` (or the DTB `clock-frequency` when firmware left it zero), `CNTVCT_EL0`, `CNTV_CVAL_EL0`/`CNTV_CTL_EL0`.
- **PSCI**:
  - Conduit `hvc` or `smc` from `/psci method`. `PSCI_VERSION 0x84000000` must report at least 1.0 to use `PSCI_FEATURES 0x8400000A`. Versions 0.2 to 0.x use only `CPU_OFF 0x84000002`, `CPU_ON 0xC4000003`, `AFFINITY_INFO 0xC4000004`, `SYSTEM_OFF 0x84000008` and `SYSTEM_RESET 0x84000009`. PSCI 0.1 is unsupported.
  - After `CPU_ON`, `SUCCESS` or `ON_PENDING (-5)` is followed by polling `AFFINITY_INFO` until the CPU is on (bounded). The kernel then waits, with a deadline, for the secondary's own entry acknowledgement (a per-CPU flag written from its entry path). A CPU that never acknowledges is marked failed and never scheduled.
  - `ALREADY_ON (-4)` is an error unless the kernel already knows that CPU's entry state. `NOT_SUPPORTED (-1)`, `INVALID_PARAMS (-2)`, `DENIED (-3)` and `INTERNAL_FAILURE (-6)` map to `ERR_DEV_FAULT`, with the firmware code in the outcome's diagnostic field.
- System-register access, `hvc`/`smc` and cache maintenance need the `D4a` intrinsics; until they land these paths stay in the freestanding assembly glue of the AArch64 boot track and the pure layer-2 logic is verified against models.

### 7.7 Driver Crash, Teardown & Respawn

1. **Latch** (any context, lock-free):
   - The first detector moves the isolation group from `RUNNING` or `DRAINING` to `QUARANTINING` (Section 4.3).
   - It stops the group's interrupts host-side, without locks and without the endpoint:
     - x86-64: every vector of an untrusted group is allocated in the lowest LAPIC priority class and targets one designated CPU, whose kernel interrupt handlers never nest (they run with interrupts disabled). Each group has one atomic word holding `withheld` and `cleared`.
     - A handler running while the group is `QUARANTINING` tries a compare-and-swap of the word from `{cleared = 0, withheld = 0}` to `{0, 1}`. If it succeeds it returns without EOI, so that CPU's in-service bit blocks the class; if it sees `cleared = 1` it sends a normal EOI.
     - After step 2 has cleared the remapping entries with a completed interrupt-entry-cache invalidation and waited for in-flight handlers, the worker does a fetch-or of `cleared` and, only if the old value had `withheld`, issues the single deferred EOI on the designated CPU from an IPI handler that has already sent its own EOI. Since that CPU's handlers never nest, the EOI clears exactly the withheld bit. A quarantine latched outside an interrupt (watchdog miss, IOMMU fault) withholds nothing and issues no blind EOI.
     - A quarantined group's vectors are retired until platform reset in v1 and never reassigned, since an interrupt may still be latched for them; a respawned instance gets fresh vectors. An interrupt-entry-cache completion is never treated as evidence of a LAPIC drain. Fault reporting is re-armed at most once per heartbeat period per remapping unit.
     - Higher classes (timer, IPIs, trusted devices, heartbeat paths) keep running, and messages a device forges to its own remapped vectors are blocked the same way. Remapping faults are bounded by the fault-recording registers, which raise no further fault interrupt once they overflow until the kernel clears them.
     - Arm64 v1: `GICD_ICENABLER` at the distributor stops delivery of the group's SPIs, outside the endpoint and without locks.
     - Endpoint mask bits are also written, as a best effort.

     It stops admitting submissions and queues the teardown worker. A newly bound vector's remapping entry is made present only after its installer's admission claim succeeded; a quarantine that races a paused, claimed installer is covered by the same withheld EOI, because the worker's sweep waits for the claim and clears the entry. No stop depends on the endpoint's cooperation or on scheduling the worker in the middle of a storm.
  - The driver can still ring doorbells through its BAR until step 2 unmaps it; frames stay pinned until step 4, so that window cannot reach reused memory.
   - The supervisor then stops the driver domain.
2. **Fence** (teardown worker, no rank 1 to 9 lock):
   - Clear the present bit of the group's interrupt remapping entries with an interrupt-entry-cache invalidation, and wait for in-flight handlers of those vectors to finish.
   - Revoke the driver's MMIO, IRQ and IPC capabilities and unmap its MMIO mappings with a TLB shootdown.
   - Clear Bus-Master-Enable on every function of the group and wait (at most 100 ms) for `Transactions Pending` to clear.
   - Set the group's context or stream table entries to abort and invalidate (context cache or `CMD_CFGI_STE`, then the IOTLB with drain bits where advertised, then the completion wait).
   - Aborting translation before the device reset means a device that ignores Bus-Master-Enable still cannot reach memory.
3. **Quiesce the device**: the class reset (NVMe `CC.EN = 0` and wait `RDY = 0`; xHCI halt and `HCRST`; virtio device status `0`, polled until it reads `0`), each with its deadline, then a function-level reset of the fenced reset domain if the class reset times out.
4. **Reclaim**: only after steps 2 and 3 complete and a qualified reuse barrier of Section 7.3 holds is any frame released.
   - Driver-private frames are zeroed and freed.
   - Lent kernel I/O buffers are handed back to their lender with a `fenced` acknowledgement; the lender (AlienFS store or network broker, adopted by the networking design) scrubs and reuses them only after retiring its own holders of the old generation.
   - If any step times out, or no barrier is available, the frames stay pinned and are never reused (their lenders get a `lost` signal), and the group stays fenced until platform reset: a bounded leak, never a use-after-free by DMA.
   - A driver domain's device grants all lie in one isolation group (validator `V4c`), so stopping the domain fences exactly that group.
5. **Respawn**: the supervisor restarts the driver at `gen + 1`; the kernel installs a fresh IOMMU domain and re-enables bus mastering only after the new context exists. Each request carries one sticky milestone record that the trusted wrapper shares between submission and retirement. Retirement maps it: an effect-free request to `DevErrClean`, one whose consent was burned but which issued nothing to `DevErrReset`, and anything issued or delivered to the old instance to `DevErrIndeterminate`.
- **Networking join** (networking design Section 7.2, which lists the HAL fault request among its triggers):
  - On a `nic_drv` fault, step 1's masking and admission denial run at once. The worker then sends the in-kernel broker a fault request and waits for its acknowledgement that the interface epoch is retired, holding no lock either side needs; the broker never acquires a HW-HAL lock while answering.
  - Steps 2-4 follow. Lent buffers come back `fenced` (reusable only after the broker's own holder retirement) or `lost` (never `FREE` again).
  - Every HAL request, acknowledgement, provisional driver resource and final publication is bound to the broker's lifecycle ticket for the interface. Planned quiesce (`net-quiesce`, broker-initiated) supersedes an automatic restart after a fault (HAL-initiated); superseded provisional resources are disposed of, and the broker alone owns respawn. The HAL's driver watchdog (500 ms heartbeat period plus the row's grace, Section 5.4) is the missed-heartbeat trigger.
- **Crash custody**: `ALIEN-OS-API` Section 6.4 moves a crashing domain's frames to kernel custody at `domain_begin_crash`; frames pinned for DMA are excluded from that custody transfer until step 4 completes, on every terminal path (crash, `domain_fail`, failed recovery) (kernel requirement `D4h`).

### 7.8 NIC Drivers & `LinkBackend`

- **Ownership**: NIC device drivers (`os_net_virtio` first) belong to the networking design; HW-HAL supplies the `LinkBackend` interface record in `os_hal_core`, the device capabilities and services, the driver watchdog and the teardown of Section 7.7.
- **`LinkBackend`** (`{post-credit-acquire, post-credit-release, tx-frame, rx-frame, link-state, mac}`, networking Sections 6.6 and 7.1):
  - `post-credit-acquire(ifc_epoch, q, buf_id, gen, ticket)` is non-waiting and runs under the broker's `IfcQueueLock`. It takes a bounded admission claim on the group's state word (the one the quarantine latch observes, Section 7.3), publishes a retirement-tracked handoff record for that buffer, and returns a preallocated token bound to the queue, buffer and generation, interface epoch and lifecycle ticket. It fails at once if the group is not `RUNNING`.
  - Once a token exists, a HAL quarantine either completes the post or retires the buffer as `fenced` or `lost`; the fence accounts for every acquired token exactly once, including unused ones and one paused during the broker's copy. `post-credit-release(token)` returns an unused token.
  - `tx-frame(token, ifc_epoch, buf_id, gen, iova, len)` consumes the token in the networking post shape and returns a `DevOutcome` (completion shape adopted by the networking design).
  - `rx-frame()` yields completions `(ifc_epoch, buf_id, gen, len)`, so the broker can reject a completion from an earlier posting of the same buffer (networking `K12`); RX and TX completions are validated separately per queue, and a TX used length of `0` or the posted length is success.
  - `link-state()` returns `(up, speed_mbps)`; `mac()` returns 6 bytes.
  - v1 carries Ethernet II frames only; raw-IP links such as SLIP over `os_hal_uart` are deferred.
- **`nic_drv`** (`dom=46`, `untrusted = 1`, zero NetCaps, no AlienFS capability, validators `V4`/`V4b`):
  - It holds MMIO and IRQ grants for its device and no DMA authority (networking `K18`; `V3` refuses DMA rows for `dom=46`). It calls neither `dma_alloc_pinned` nor `dev_dma_map`.
  - Its descriptor rings and the packet buffers come from the kernel device allocator, which marks their backing pages device-backed until confirmed retirement and scrub. At interface bring-up the kernel maps the rings for the device in the group's IOMMU domain and into `nic_drv` for descriptor access; packet buffers are lent DMA-only with `dev_dma_lend` (`frame_kind 2`), never mapped into `nic_drv`'s CPU address space. These mappings are authorized by a kernel-held, non-delegable DMA slot for the group, minted from a signed `dom_id = 1` DMA grant row that names the NIC group, IOVA window and permissions (`V3` admits `dom_id = 1` DMA rows only as such NIC mapping authority). Root 5 is evaluated with `caller_dom = cap_owner = frame_holder = 1`; the beneficiary `nic_drv`, the lifecycle ticket and the retirement owner live in the loan record, not in Root 5, and `nic_drv`'s own inventory never contains the slot. Revoking the slot finds and retires every ring and loan bound to it.
  - Networking's statement that the driver can read TX buffers still holds in effect, because the device can copy them into driver-visible memory; the trust statement of Section 1.2 is unchanged.
  - On teardown, buffers return to the broker with the `fenced` or `lost` acknowledgement of Section 7.7. A `fenced` buffer becomes `FREE`, scrubbed or reposted only after the broker's own generation retirement and connection aborts; a `lost` buffer never becomes `FREE`.
  - The broker copies every received frame into broker-private memory before parsing it (networking `K12`), so no application frame is ever device-mapped. NIC DMA is coherent (Section 7.3), so ownership transfers need only the ring barriers there: a release barrier after the broker writes a TX buffer or reposts an RX buffer and before the doorbell, and an acquire barrier after a completion and before the copy.
  - HAL automatic reattach is disabled on `T1` and on the reference VMM (networking Section 7.3), where an interface fault is terminal for the boot.
- **Platform requirements**: on native hardware, virtio devices negotiate `VIRTIO_F_ACCESS_PLATFORM` so their DMA is translated by the IOMMU. The reference VMM (`native-vmm`) has its own admission profile: it offers neither that feature nor remapped interrupts, its fixed software DMA aperture replaces the IOMMU and is pinned for the boot (Root 5's `iommu_ok` is the aperture's qualification bit), and its driver polls, so it holds no `IRQ` grant. A post credit the broker acquired before a HAL quarantine completes as an irrevocable handoff or is retired through `fenced`/`lost`, never refused late; ATS stays disabled (`NO-ATS`); without an isolating IOMMU the frame driver links into the kernel image (`T1`), as networking Section 7.4 states, and without an IOMMU a kernel-linked `T1` frame driver needs a board-qualified stop and acknowledgment readback, else the interface is `DEAD`. On `native-vmm` the networking design fixes one interface with two 64-entry queues and 64 RX and 64 TX buffers of 1,536 B (a `0x42000` aperture). The demo profiles of Appendix C.1 carry no `nic_drv` rows.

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
   - *During rollover Step 3 (programming slot 0 of the freshly erased X)*: X's first slot reads `TORN` and Y pins a clean `VALID(N)`: Row 3 selects `N` and repairs X.
   - *After rollover Step 3 (`VALID(N + 1)` in slot 0 of the freshly erased X) but before Step 4*: X's later slots are `BLANK` because no `PROG` covered them: Row 3 repairs Y.
   - *During rollover Step 2 (erase of X)*: `INTENT(X)` without `DONE`; `promote-rw` completes the erase before AlienFS writes, X reads all `BLANK`, Y pins `VALID(N)`: Row 3.
   - *After `PROG(0, ...)` is durable but before any data frame*: the slot reads uncertified, so `TORN`, which is safe because AlienFS never received success for it: Row 2 selects `N`.
   - *During rollover Step 4 (erase of Y)*: `INTENT(Y)` without `DONE`; the `open-ro` view shows Y erased and X pinning `VALID(N + 1)`: Row 3.
   - *During a log program*: the dirty range lies inside that program's `PROG` extents; AlienFS compacts into `FRESH` blocks.
   This flow is a conditional model. It needs `D2` items c, f, h, k, l, m and n in addition to the accepted i and j, and before `D2` ratifies `JOURNALED-ATOMIC` the board mounts read-only (Section 6.2). Only extents without any verified `VERIFIED` copy are flagged. A completed but unacknowledged slot reads `TORN` (no copy) or `VALID` (one copy), and either is safe because AlienFS never received success for it. Flags persist until the block's erase, so a later boot can neither accept an aliased torn slot nor see two different `VALID(N + 1)` slots.
4. **An application tries hardware access**: `alien-browser` (`dom=5`; its tabs live inside that one principal, networking design Section 1.4) holds time and RNG caps but no device capability, so every `dev_mmio_map`, `irq_register` or `dev_dma_map` fails `ERR_RIGHTS` before any root runs.
5. **TLS needs the time** (available once networking's `TlsSansIoPort`, its native-TLS validator amendment and `D5` land): native TLS validates a CA certificate with Root 14 against the `timed` interval after an authenticated Roughtime sample; before that sample exists only pinned-key connections succeed.

---

## 10. Design Targets (Provisional Until Measured)

All targets are design targets until measured and committed in `bench/alien_os/alienhal_results.json` (with mobile-friendly Light/Dark SVGs) by Track `ahal-7`. Comparisons use C `-O3` twins of the same leaves and transducers, as the existing Layer-0 benchmarks do; unavailable hardware legs are `[SKIP]`.

- **Policy roots** (native x86-64 `-O2`): Root 5 `< 60 ns` p50; Roots 14 and 24 `< 15 ns`; Wasm32 `< 2 us`.
- **`TimePage` read** (seqlock, no IPC): `< 25 ns` native p50.
- **NVMe 4 KiB QD1 through `blk_drv`** (hardware leg): driver CPU cost per command `<= 1.0x` the C twin; end-to-end latency overhead over the device's raw latency reported, not targeted.
- **FDT parse of a 64 KiB DTB**: at least as fast as the C twin; ACPI table walk `< 50 us` for a typical server table set.
- **Flash journal**: two records per erase and two per touched block per `write-slice` (`PROG`, `VERIFIED`), each stored as a two-lane pair; a writable mount of the 8 MiB NOR demo with no pending erase `< 1 s` typical (four segment erases, 16 blocks, plus replay, no data scan; about 6.7 s at the parts' maximum erase times), and a rotation inside a power cycle three segment erases; each recovered pending erase adds one block erase; measured write amplification, peak mount working memory (one snapshot plus the folded state) and linked static bytes are reported separately.
- **Footprint** (native): `T0` HAL `<= 24 KiB` of `.text` and `<= 8 KiB` of `.rodata` + `.data` + `.bss`, worst-case stack `<= 4 KiB`; `T1` adds `<= 48 KiB` of `.text` and `<= 16 KiB` of data; `0 B` PCI/ACPI/IOMMU/USB/NVMe/crypto/UI in `T0`/`T1`, enforced by the linked-delta gate.

---

## 11. Verification Matrix

1. **Formal (`make verify-alienhal`, track `ahal-1`)**: `OsDevAccessExtracted` (byte-exact re-extraction of Appendix D's 28 roots), `OsDevAccessSafety` (`H1..H27`), `OsDevAccessObligations` (statement types and the Appendix C.7 witnesses `by decide`) and `AlienOsDevCert` (byte-exact `AOSH1` digests and manifest theorems), registered in `bench/verify/run_verify.aln`. Negative mutations (weakening a theorem, allowing an unremapped untrusted MSI, certifying a unit below `cert_from`, accepting a downgrade) must fail the gate. Validated for this revision (Section 1.3): Appendix D compiles under `--caps none --strict-types`; all 116 witness tuples hold; 112,000 mutation checks (28 batches of 4,000 random mutations; implication checks, exact checks where a theorem is an iff, accepting cases for every root) and 136,432 exhaustive small-domain checks of Roots 8-11 and 24-26 found zero violations; `build/alien-lean` extracts all 28 roots with `_typed` companions; Lean 4.36.0 typechecks the extraction with `0 sorry`. The theorem files themselves are delivered by `ahal-1`.
2. **Adversarial access suite (`tests/run_os_dev_access_test.aln`)**: runtime parity of every root with its statement over random and boundary inputs, argument-swap mutations, `ACC_MAX_ID` edges, parity of Root 1 with `os-acc-chain-alive` (`[SKIP]` until `os_access` lands), JS safe-integer checks.
3. **Flash and `FsBackend` suite (`tests/run_alienhal_flash_test.aln`)**:
   - **Cut model (the qualified tear relation)**: chip models (`os_hal_sim_flash`) for non-ECC SPI-NOR and SPI-NAND in which an interrupted program clears an arbitrary subset of the targeted bits and may leave cells marginal (reading erased now, unstable later), an interrupted erase sets an arbitrary subset of the block's bits and leaves cells marginal, and status reads and readbacks can be lost. Relative to the intended content an interrupted program only turns intended `0` bits into `1`, and relative to the pre-erase content an interrupted erase only turns `0` bits into `1`; parts are qualified against these relations. A cut can also leave a record's exact bytes, which then verify, and the virtual `PENDING` view is a classification aid, never a physical blank certificate. Cuts are injected at every bus byte boundary, inside every chip-select frame, during every autonomous program and erase, and between every journal append and its readback.
   - **Repeated cuts**: cut sequences of length up to 3 across recovery, rotation and the AlienFS repair writes. **Marginal visibility**: every record and snapshot copy written at a cut may read valid or invalid independently at each later boot; this is explored exhaustively for pools of 3 to 6 segments, snapshots spanning one and two blocks per lane, over 8 boots with up to 6 cuts, erase cuts at every block of both lanes and erase failures, checking that the selected journal always holds every record the HAL acted on and that the store never bricks without a media failure. Both are bounded checking; the restart-closure proof for the started-segment rule is part of `ahal-2b`'s proof obligations.
   - **Decay**: loss of one lane's copy of any verified record (including the final one, the snapshot, and a whole erase block of one lane), which changes nothing; and loss of both slot-0 copies of the newest snapshot, the stated two-block residual, where the fixture records which older candidate wins.
   - **Two-boot traces**:
     - A cut tears an `AOSB` slot into a CRC-valid alias; the next boot promotes and keeps writing; a later boot still flags it.
     - A completed slot is cut off before its `VERIFIED` pair; a different `VALID(N + 1)` is published later; a later boot sees no Row 4(a).
     - A cut lands in the first block of a multi-block `write-slice`.
     - A cut lands between `T`'s commit and `K`'s erase, followed by `T`'s decay.
   - **A reference AlienFS superblock/log model** (v42 Rows 1-4, rollover Steps 1-4, `AOSK` updates, log append and compaction) drives multi-command workloads; after every cut sequence the suite asserts:
     - `E0`..`E5`;
     - that the model's exact attempt record never shows a certified attempted unit;
     - the safety relation of Section 6.2: the presentation is no more blank than silicon's for every unit, and for `FRESH` and `OPEN` blocks every unit it presents less blank lies inside, or below the end of, the selected replay's accepted program frontier of the block's current erase generation (prefix coverage); `BAD` and `PENDING` blocks have their own rule (no certificate at all). This is checked against separate program and erase reference images, erase errors being relative to the pre-erase content, while preservation of every acted record is checked separately;
     - that no acknowledged authority or commit is lost;
     - physical certificates, virtual pre-classes, authority selection and wipe completion as four separately checked outputs, with exact AlienFS rows only for named fixtures: Row 1 and Row 4 with zero writes, the last-slot rollover Step 1 recovery, Step 3 before and after its `VERIFIED`, and an `AOSK` wipe before and after its physical `DONE`.

     Availability is asserted only for single-cut honest media.
   - Fixtures, part 1: the stale-journal traces of Rounds 4 to 8, each ending in the correct journal or `ERR_CORRUPT`:
     - a cut before Step 3, then a promotion and appends, then loss of one header copy (the other wins) and of both (the residual);
     - a failed predecessor erase, a retired segment whose stale header still verifies, then the active snapshot losing one copy;
     - Reviewer B's four-boot chain of marginal attempts with a failed `J` erase, Reviewer A's `100/101/102/103` trace with `PROG` and `INTENT` variants, and the Round-9 five-boot chain of marginal `START`s (`N_j >= 5`, with `INTENT`, `PROG`/`VERIFIED` and `FORMAT` variants): the high-water mark puts every later write above them;
     - a marginal `START`, and a marginal final record of `K` visible at one boot and not the next, around a snapshot write, including a recovery erase cut before its `DONE`;
     - `N_j = 3` with the first snapshot attempt failing, so the new journal reuses `K.prev`'s index (Step 3 must not erase it), and cuts at each later erase;
     - the Round-11 traces: two clean cuts on `N_j = 3` (a target always remains), and a lane-A `START` block that becomes unreadable but erases with good status, followed by a lane-B header erase cut (the leftover lane-B `START` never starts the segment);
     - the Round-10 traces: Reviewer C's six-boot trace with a cut in a lane-B header erase; Reviewer A's second-lane header cut after a lane-A erase; Reviewer B's `N_j = 3` and `N_j = 4` marginal-winner traces, with the retired-journal silent variant; and Reviewer A's ring wrap with a surviving retired candidate and a cut before the successor's first write;
     - `FORMAT` immediately after append-only `BAD`, remap and `RETIRE` records, without an intervening rotation;
     - provisioning erase-phase cuts after the first `BAD`, during the final spare erase and during the transition to `done`;
     - a cut between detecting a pool failure and recording it, then reuse of that segment on the next boot;
     - promotion with a lone `INTENT` copy that verifies on both scans and vanishes on the next boot, with a second cut before and during the recovery erase (the erase follows the new segment's `START`);
     - `provision` cut during the fence, repeatedly, at each cleanup erase, after each `DONE` and at the final rotation, each resumed with `U_store` intact; a late ordinary `ROTATE` attempt becoming visible at each of those boundaries (it never outranks the started fence); `N_j = 3`;
     - torn-budget exhaustion at both thresholds, turning into reclaim mode and recovering through reclaim writes, with a second cut during the mirror repair; the smallest admissible reclaim transaction with a real mirror publication, cut once (it completes) and repeatedly (it may exhaust the reserve);
     - sequence space near `2^48 - 1`; a cut consuming rollover Step 1's last reserved slot; a cut after reserving two blocks but before the first program frame;
     - same-lane duplicate runs from lost readbacks.
   - Fixtures, part 2: `0xFF` data across program pages (NOR) and full `0xFF` pages (NAND); double-program and in-place-retry negatives; duplicate and skipped `seq`; torn `ROTATE`; a durable `ROTATE` whose readback fails, then a cut after appends to the retry segment; a torn attempt in boot `k` that reads valid in boot `k + 2` after a reclamation cut in boot `k + 1` (erased by the next Step 1, so no tie); round-robin targets with retired segments; equal `top` among started segments (`ERR_CORRUPT`); a header-valid, payload-invalid attempt (ignored, then erased); `P_FAIL`, `BAD`, `INTENT`, cut, then recovery onto a spare; no committed segment; a cut in the second block of a two-block `write-slice`; a clean `promote-rw` whose new epoch differs from `open-ro`'s while the semantic witness matches; the Round-1 tear-alias pair (`INTENT(9, 0)` torn into `INTENT(9, 457)`, valid under CRC alone, rejected by the zero count); Reviewer A's torn `AOSB` slot aliasing an unissued `sb_seq` (flagged `range-maybe-torn`); partial erases of an old segment header; NAND program and erase failures with `BAD` and remap at the next erase, effective-map aliasing and spare-pool negatives, the retained list after a remap away from a failed block, and `base -> s -> BAD(s) -> rotate -> t` including `AOSK` and a reformat; a cut between `P_FAIL` and `BAD`; snapshot sizing refusal; the `open-ro` virtual view and a stale-epoch `promote-rw`.
4. **Bus, platform and driver suites** (`tests/run_alienhal_bus_test.aln`, `tests/run_alienhal_platform_test.aln`, `tests/run_alienhal_drivers_test.aln`): every transducer against its model (`os_hal_sim_bus`, `os_hal_sim_plat`, `os_hal_sim_dev`); fuzzed DTB, ACPI tables, USB descriptors and NVMe completions (bounded, `ERR_CORRUPT`, no crash); isolation groups over synthetic topologies including disabled ACS controls and RID aliases; interrupt-storm quarantine; teardown ordering (no frame reclaimed before its group is fenced, reset and invalidated; timeouts leave frames pinned); a device write translated before an invalidation and delivered after it, including after a successful class reset and from a device model that ignores Bus-Master-Enable and sets Relaxed Ordering on its own, never lands in a reused frame; an installer paused between admission and publication while an ancestor revoke or an epoch bump runs, for each authority type (each waits on `InstallLock[group]`, so nothing is published after it); IPC moves and frees of pinned frames refused; IOVA overlap refused; a power transition racing a group teardown, a reserved submitter and a fault during `DRAINING`; an installer racing the lock-free quarantine latch (one atomic state-and-claims word, claims drained before the sweep, self-masking after a lost race); a watchdog reset during a stalled fence on a platform whose reset is not qualified (DMA grants refused at boot); a staged IPC move racing a pin; revoke and lease expiry remove mappings, vectors and IOVAs before returning; RMRR identity entries removed after hand-off; MSI-X pages never mapped.
5. **Broker suites**. `tests/run_alienhal_brokers_test.aln` (`ahal-4a`) covers the monotonic clock, the `TimePage` seqlock (including its weak-memory test), watchdog and reset cases. `tests/run_alienhal_auth_rng_test.aln` (`ahal-4b`) covers Roughtime, quorum, floor, RNG, consent and power-transition cases. Queued-input cases belong to the drivers suite. The cases: time downgrade, conflict, quorum with a faulty overlapping source and with missing replies (`r < f + 1`, no update), duplicate replies from one operator, serial floor updates and reboots against the persisted anchor, floor reset, advance-then-merge, Roughtime delegation, Merkle-path and dialect negatives, `TimePage` seqlock under concurrent updates, writer death and holdover expiry; RNG start-up and continuous test trips, one-use samples, independence classes, restore-generation change between generate and deliver; watchdog stale, duplicate and old-generation heartbeats, zombie-pet and trial negatives (trial armed on every boot, forged `GOOD` without a health token), a device-group quarantine that must not stop pets; `f` colluding operators that cannot move the floor anchor, two perfect consecutive samples that must merge, distinct operators with a shared key rejected, and a cut between anchor and floor updates; power admission races, consent expiry, minter restart, a display epoch change, a consumer restart and a lock fence racing a burn, two concurrent power requests, a periodic pet racing the latch, a receipt invalidation between preflight and the latch, an unconfirmed final pet, a forced-path budget smaller than the fence time, the 500-microsecond and 1,000-ppm time-conversion cases of Section 5.2, opposite-sign endpoint errors for both queries and the Roughtime RTT, spawn grace for a client that never answers, and quiesce timeouts.
6. **Root-of-trust suite (`tests/run_alienhal_rot_test.aln`, `ahal-8`)**: separate TPM CRB and TIS models with every timeout and out-of-window buffers; OTP counter and slot burns interrupted at every bit (anchor selection falls back to the previous valid row, and a partly burned row is skipped); anchor slots refused without a program lock; program-lock and UDS-lock stickiness; an unlocked Stage-1 hand-off refused.
   - Sensor and input cases live in the drivers suite (`ahal-6`), which also owns the `AOSCP1` weak-memory test.
     - Sensors: permits that are expired, have a stale `power_epoch` or the wrong session, a torn page read, and revocation during a capture all refuse power-on, capture and delivery; captures admitted before revocation are discarded. Duplicate or stale power acknowledgements never match, `power-off-observed` drives exactly one transition, and `PowerLost` is sent once per epoch. Speaker flush answers `FLUSHED` only after older-generation submissions retired, and `UNKNOWN` on unqualified backends.
     - Input: `InputSnapshot` after attach, authorization and resync, with a request overtaken by a newer loss, `req_gen` from loss markers only, and the cut barrier racing a concurrent key-down; `ErrorRollOver` and short reports as loss markers; the bootstrap-candidate lane and re-election; the epoch-reset request, pair and acknowledgment, with stale paired records, the last retained record lost and retransmitted, and the watermark advertising the frozen tuple; sensor-lane retransmission, a `power-state` below the requested command frontier, and speaker flush aimed at a stale incarnation; short control reads, a parseable short reply followed by a failed Status Stage, and a stall during recovery; the acknowledgment of an empty retention range lost; loss markers before watermark advance for rate-limited releases; device-transition records and button edges ordered against events; `SeqReset` and `Inventory` after an `inputd` restart; observation intervals across coalescing; watermark drain; lock-bootstrap authorization.
     - Drivers: a power fence racing a fault between the last drain check and the first device write; NVMe transfers at the maximum PRP1 offset and each Identify boundary, `MDTS` below one erase block, a controller qualifying only single-LBA atomicity with cuts in both `TWO-PHASE` passes, and delayed DMA after queue retirement; xHCI short control reads, the endpoint-state recovery table, the initial EP0 packet size and the speed-dependent decoder; the command-free `DevOk` path; an endpoint that ignores its MSI-X mask and keeps writing its MSI address (blocked by the withheld EOI until the worker clears the remapping entries), a paused claimed installer, a non-interrupt quarantine, the handler-versus-worker interleaving on the withheld-EOI word, and a pending interrupt delivered right after the deferred EOI or racing vector reuse; a `LinkBackend` post credit acquired just before the quarantine latch; an xHCI two-segment event-ring wrap; a NOR part above 16 MiB without 4-byte opcodes (refused).
7. **Validator fixtures**: one jointly accepted `AOSP1`/`AOSBS1`/`AOSN1`/`AOSH1`/`AOSU1` fixture naming every principal, with negative cross-pairings, plus a mint vector for each rule, including wire version `1`, PIO or ADMIN rows for non-kernel domains, operations outside a kind's allowed set, static rows for dynamic domains, DMA windows inside `0xFEE00000..0xFEEFFFFF`, grants spanning two isolation groups, overlapping journal and store extents, journal geometry differing from the signed rows, critical or `SYSTEM-RESET` watchdog rows for drivers, receive-enabled driver principals, sensor rows that bind to no discovered sensor, name a holder other than `dom=16`, mismatch the board's LED wiring or claim `capture_cut_qualified` without board qualification (`V12`), DMA rows without `DMA_RESET_QUALIFIED = 1` or naming `dom=46`, a NIC with no DMA rows on an unqualified platform and a watchdog reset path that mismatches the board map (both refused at bus-master enable), more than 16 untrusted vectors on one designated CPU, untrusted x86 INTx, a driver without a watchdog row, a phase-2 format budget just above the hardware maximum, reserved registry IDs, and an `AOSH1` digest not matching `AOSU1.aosh1`. The demo digests are content-hash vectors; admission is what the joint fixture tests, including an admitted non-empty sensor row, the kernel NIC mapping authority, a grant bound to the wrong effective aperture, a signed `AOSU1.aosh1` cross-pair and wire version `4` as the immediate-predecessor rejection. That fixture is frozen in `ahal-1` once `D1`, `D3`, `D6` and `D7` freeze their encodings, a release gate rather than evidence for this revision.
8. **Modularity (`tests/run_os_hal_modularity_test.aln`)**: the closures of Section 3.1 as recursive import allowlists, one per base profile and per optional variant; forbidden-import probes; linked deltas, reported separately for the HAL modules and for the whole-system closure; and the zero-crypto-edit check. The Appendix D binary is scalar evidence, not a footprint measurement.
9. **Integration (`tests/run_alienhal_integration_test.aln`)**: Typed Alien-S leaves under `alien-ir-verify --strict-unpriv` (unprivileged) and the privileged AIR verifier (kernel) on x86-64 and AArch64; live `/dev/kvm` legs once the AlienOS VMMs expose the needed devices; optional full-system emulator legs (x86-64 with VT-d, NVMe and xHCI; AArch64 `virt` with GICv3, SMMUv3 and PL011) selected through `ALIEN_QEMU_SYSTEM_X64` and `ALIEN_QEMU_SYSTEM_A64`, each `[SKIP]` when unset.

Every runner is an executable `#!/usr/bin/env alien-run` script registered in a `make test-os-hal` target (shared append window), passes `make check-test-hygiene`, and takes future regressions into these family suites rather than per-round files. Each suite has a model-first gate (deterministic models only) and a hardware-ready gate (real leaves; for flash, `ahal-2b` plus `ahal-3`'s bus leaves). Compiling Appendix D establishes neither closures nor footprints; those come from the linked-delta gate.

---

## 12. Dependencies & Cross-Spec Coordination

- **`D1` AlienFS `afs-1` (owner `alien fs`, which owns `afs-1..afs-5`; ranges `32..47` and `64..2^20 - 1` ratified)**: `lib/os_access.aln` (`DomainState`, chain encoding), `ERR_CORRUPT`, a `timed`-owned floor object, and one domain registry agreed by AlienFS, the shell, boot/package, networking and HW-HAL. The registry covers:
  - `1..13`;
  - the shell's `14..17` (`15` retired, `17` ui-decode), with `18..31` reserved;
  - HAL `32..47`, and reserved `48..63`;
  - installed applications `64..2^20 - 1`;
  - dynamic domains `>= 2^20`, which AlienOS core has not yet defined (networking design Section 1.4; boot/package design), so HAL template rows stay unused until it does.

  The roots' `boot` input is the boot design's positive 52-bit `boot_index`, under its boot-identity rule (a hardware boot counter where one exists, else a best-effort sequence that can repeat after a storage rollback, a stated residual for capability scoping). Nonce-bound objects stay separate. `ahal-1` freezes its demo rows against the ratified table.
- **`D2` AlienFS `afs-2` (`FsBackend` freeze; accepted for `afs-2-core-cow-log`: items i and j; release gates for any writable raw-flash store: items c, f, h, k, l, m and n)**: (a) the `not-issued`/issued token spelling; (b) `write-key-block` semantics (Section 6.5 rule 7); (c) ratification of `JOURNALED-ATOMIC` for raw NOR and NAND; (d) replacing `ERR_INVAL` with a registry code; (e) an `fs-quiesce` entry point; (f) the `open-ro`/`promote-rw` mount protocol, with promotion only after the AlienFS read-only replay (`AOSB` row selection, `AOSK` authentication, log reconciliation) decides to write and never in a zero-write state; (g) `media-retains-erased-data` and `erase-completed`; (h) cleaning a mirror's trailing `TORN` suffix (the rollover Step 1 sync) before the next normal publication, since a torn first-mirror write from such a Row 2 state reaches Row 4(b) on any backend. Proposed restart rule: when a cut consumes that mirror's last reserved slot, the next mount takes rollover Step 2 on it (erase while the clean peer pins `N`) instead of a normal publication; (i) classifying slots that overlap `range-maybe-torn` as `TORN` (the torn extents persist until erase), or giving `AOSB`, `AOSK` and log records a tear-detecting encoding (a CRC32C-only record can be torn into a different valid record); (j) the `open-ro` token and the complete `promote-rw` witness; (k) `range-pending-erase` as a read-only classification aid, distinct from `is-range-blank`, with the classification precedence of Section 6.5 rule 10; (l) at most `k_max = 5` erase blocks per `write-slice`; (m) answering `torn-pressure` by rolling over or compacting the flagged blocks, as a replayable reclaim plan (identity, verified work, abandoned destinations, remaining mirror obligations) whose writes, publications included, are tagged as reclaim; the HAL guarantees only the per-write limit; the current-generation scope of `media-retains-erased-data` and `media-history-unclean()` (Section 6.5 rule 11); (n) a separately authorized AlienFS genesis entry point that writes the first mirrored publication on a freshly provisioned store, cut-tested through that publication, leaving ordinary Row 1 unchanged.
- **`D3` Networking design** (adopted there, including the fault join): secure-time contract (its Sections 6.1/6.3), `LinkBackend` (Section 6.6; raw-IP links deferred), NIC data path and teardown order (Sections 7.1-7.2, matched by Sections 7.7-7.8 here), `net-quiesce`/`net-resume` (Section 7.5), `nic_drv = 46`, HW-HAL locks as rank 10. Accepted and adopted by the networking design (its Sections 0, 4.1, 7.1-7.2):
  - `K5` covers only AlienNet's locks; AlienFS rank-9 and HW-HAL rank-10 bounded waits follow their owners' rules.
  - The `fenced`/`lost` hand-back, with `lost` buffers never reused, and the Section 7.7 teardown order.
  - Posts `(ifc_epoch, buf_id, gen, iova, len)` and completions `(ifc_epoch, buf_id, gen, len)`, validated per queue; non-waiting post credits; NIC rings and buffers from the kernel device allocator under a kernel-held mapping authority, with no DMA authority for `nic_drv` (`K18`, its Section 7.1); the `native-vmm` geometry; a board-qualified stop and acknowledgment readback for a kernel-linked `T1` frame driver without an IOMMU.
  - Sync item: the networking draft's `LinkBackend` record (its Section 6.6) should list `post-credit-acquire` and `post-credit-release`, which its Section 7.1 already requires.
  - The fault join of Section 7.7: its Section 7.2 lists the HAL fault request among its triggers, with the lifecycle ticket and planned quiesce superseding automatic restart. On the reference VMM (its Section 7.3) and on `T1`, a fault is terminal for the boot, so HAL automatic reattach is off there.
  - A `timed` (`33`) `AOSN1` row to on-link LAN time servers on UDP ports 123 and 2002.

  Public time servers wait for networking's `ZONE-PUBLIC` proof. Its interim rule mints no NetCaps while any domain holds `dma` authority, which includes the `T3-HW` demo's `blk_drv` and `usb_drv`, so that demo runs without networking until `K18`'s device-backed designation lands. Landing both designs remains the gate for the joint mechanisms.
- **`D4` Compiler, OS and VMM tracks** (no HW-HAL edits to `src/` or kernel cores):
  - `D4a` Typed Alien-S privileged and ISA intrinsics: 8-bit and 16-bit checked MMIO accessors; x86-64 port I/O (8/16/32-bit), `rdmsr`/`wrmsr`, `cpuid`, `rdtsc`, `rdrand`/`rdseed` with the carry flag, `hlt`; AArch64 `mrs`/`msr` over an allowlist (`CNTVCT_EL0`, `CNTFRQ_EL0`, `CNTV_*`, `ICC_*_EL1`, `MPIDR_EL1`, `ID_AA64ISAR0_EL1`, `RNDR`, `RNDRRS`), `hvc #0`/`smc #0`, `wfi`, cache maintenance by VA, `dsb`/`isb`.
  - `D4b` S2 atomic slice operations for the `TimePage` seqlock and rings; `D4c` the `attrs (isr)` calling convention; `D4d` freestanding `x86_64-none`/`aarch64-none` targets and the AArch64 boot image.
  - `D4e` the AlienOS PAL for Ring-3 Alien drivers, including kernel-validated MMIO mapping handles callable from high-level Alien.
  - `D4f` per-domain disabling of direct counter access (`CR4.TSD` on context switch, `CNTKCTL_EL1`).
  - `D4g` a VMM-provided 128-bit, clone-unique, randomly chosen restore generation readable by the guest at any time (read-only MMIO register or shared page), rewritten on every warm reset or snapshot restore, plus a resume barrier (the generation change reaches the kernel before any guest thread runs, and the generation is readable atomically). It also needs an authenticated, generation-bound fresh-entropy handoff on restore and on warm reset (Section 5.3); without that the snapshot and warm-reset clone claims are withheld.
  - `D4h` kernel crash custody that excludes DMA-pinned frames until teardown completes, on every terminal path including `domain_fail` and failed recovery (Section 7.7).
  - `D4i` kernel changes owned by the OS core track: the five `dev_*` services, Root 4 inside `irq_register`, the role-exclusivity refusals in spawn, respawn and `cap_derive` (`V4`/`V4b`), the frozen-generation refusal in `dma_alloc_pinned`, the frame-reuse barriers and installed-authority registry of Section 7.3, role binding at domain creation (a role change needs a fresh generation with an empty capability inventory), `InstallLock[group]` with installer claims (one atomic state-and-claims word) against the lock-free quarantine latch, `FrameLock` with per-frame pins and loan records, the `DRAINING` admission latch (and `DRAINING -> QUARANTINING`), driver-independent heartbeat paths, qualified DMA-stopping reset sources (DMA grants refused otherwise), the receipt-burn transaction serialized with every receipt and target invalidator under the desktop's kernel leaf `PermitLock`, taken after the consumer's HAL guard, refusal of receive-enabled driver principals and of provenance-changing deliveries to drivers, the lease timer, and, listed so it has an owner, the AlienFS v42 freeze rule's denial of legacy `os_vfs` ramfs writes and of generic IPC or loopback deliveries that would change a frozen domain's provenance.
- **`D5` Crypto owners** (approved by the crypto owners for v1.8: Section 5.3, Root 17 and `V6`, with zero crypto edits; NTS deferred in v1, Section 5.2): a DRBG module (SP 800-90A construction of their choice) with instantiate/reseed/generate/zeroize, the AlienOS binding of `sys-random-bytes`, and for NTS AES-SIV-CMAC-256 (RFC 5297, the RFC 8915 mandatory AEAD) plus the TLS 1.3 exporter; confirmation of the health-test ownership split (Section 5.3). Roughtime needs nothing new.
- **`D6` Desktop shell** (adopted there; the desktop design cites HAL text verbatim): input router and consent manager `dom=14`; consent caps bound to arguments, minter generation and expiry (Root 28); `HidAuthorize` with the attach epoch; the media broker `dom=16` and its sensor interface; and the `AOSCP1` capture-permit page, renewed only from live presentation reports (its prerequisite `P6`). Adopted by the desktop design:
  - Root 28's display epoch.
  - `P6`: sensor commands with `cmd_id`, exact acknowledgements and `PowerLost`.
  - `P3` input half and `P7`: observation intervals, the drain-gated watermark, one global `in_seq` covering events, loss markers, snapshots and device-transition records, `seq_epoch` with `SeqReset` and `Inventory`, ordered button edges, `InputSnapshot` with `reason`, `req_gen` and the cut barrier, per-class authorization, rate limits, lock bootstrap, and the kernel-owned unlock-to-attachment authorization.
  - `P6` capture: the capture-admission cut and the signed `capture_cut_qualified` sensor bit.
  - `P8`: the kernel receipt-burn, serialized with every invalidator of the receipt or its target (lock fence, consumer or minter restart, display epoch change) under the desktop's kernel leaf `PermitLock`, taken after the consumer's HAL guard (`PowerResLock` for power, Section 5.4).
  - Adopted by the desktop design from its later rounds, provided here: the `request_id`-only resync request with `req_gen` from `inputd`; the epoch-reset request, pair (with the common tuple and `baseline_valid`) and acknowledgment with `adv_seen`, `retaining` and `retain_last` as retention, and the watermark's advertisement of the frozen tuple; the `P8` lock contract (`PermitLock` as a kernel leaf after the HAL guard); the indicator interlock with `indicator_takeover_qualified` and the speaker's `output_confined_qualified`; the bootstrap-candidate lane in `NEVER-UNLOCKED` and `LOCKED`, with authorization committed with the successful unlock; speaker flush with the target and acknowledging `speaker_incarnation`; `power-off-observed` as the raw report behind `PowerLost`; the tagged sensor-lane envelope, retransmission and `power-resync` with `cmd_frontier`.

  The scanout half of `P3` belongs to the companion display-driver track.
- **`D7` Boot/package/keystore** (aligned with its SPINE-9 (a) to (g)):
  - Its SPINE-9(d) arms the trial watchdog on every boot (Section 5.4).
  - The expected `AOSH1` digest is bound in its signed release record (`AOSU1.aosh1`, after `aosd1`; boot event 12). The kernel checks the computed digest against it before minting any device capability or enabling device DMA, and on a mismatch does neither. An all-zero `AOSU1.aosh1` means a `T0`/`T1` image whose `AOSH1` is bound at build time inside the signed image, a joint rule stated in both designs.
  - Gap resolutions: boot control (`AOSC`) is written by Stage 1 through the board's qualified pre-boot storage service, else the board boots in a restricted mode with no update arming (a qualified raw-flash `BOOT-STAGE1` write path stays open); without RPMB, TPM 2.0 is the only hardware keystore backend in v1.
  - OTP: anchor slots exist only on boards with a program lock, in both designs; counter burning on lockless boards stays a denial-of-service residual. The boot design's v1 uses neither anchor slots nor the UDS transaction and never rotates OTP anchors, so no `TRUST-EPOCH` gap arises (Section 5.5); the canonical slot rows of Appendix B.5 serve later consumers.
  - TPM: the keystore's sessions are bound to `B_idx` and `cpHashA` under its per-command table, verified with its own keys, and freeze the object on any unauthenticated outcome; the HAL transport claims availability only (Section 5.5). Stage 1 reads back `phEnable = 0` before every hand-off and halts otherwise, and resume never re-enables the platform hierarchy. Every platform reset path resets the TPM (board qualification, Section 5.4).
  - Inherited DMA protection: the platform and Stage-1 contract of Section 7.1 (coverage, verified RAM excluded, in-flight DMA drained before the first verified payload byte is retained).
  - `BootHandoff` is the boot design's Appendix A record. HAL consumes `boot-index` with `boot-index-persistent` (the persistent logical counter with the root seed, else a best-effort sequence), `trial-deadline-ms`, `arming-budget-ms` and `format-budget-ms` (valued from the signed board map), and the verified RAM spans `kernel-ram-base/len` and `init-ram-base/len` for the Section 7.1 contract. Its other fields (`anchors-wire`, `bcb-published`, `bcb-evidence`) are the boot design's; the anchor rotation commit runs in Stage 1 under its ceremony writer, so no kernel writes the hardware anchor, and signed `T2`/`T3-HW` profiles require the Section 7.1 pre-entry DMA contract. On a phase-2 boot the format runs after `os_init` starts the storage and TPM drivers, with progress-driven pets and the trial deadline covering the format budget (Section 5.4).
  - It is the consumer of `ahal-8`: keystore backend calls over `os_hal_tpm`/`os_hal_otp` (counters, the program lock), trial-boot watchdog hooks and `BOOT-STAGE1`. `ahal-8` publishes its API before `bpk-3` starts.

- **Shared append window (SSAW)**: `lib/os_sys.aln` (two error codes, five service names), `docs/ALIEN-OS-API.md` Section 3.2, `bench/verify/run_verify.aln`, `Makefile` (`verify-alienhal`, `test-os-hal`), `docs/cli-and-tooling.md`, `docs/README.md`, `examples/alien_os/hal/build_hal.aln` (each track appends its emitter shard) and `tests/run_os_hal_modularity_test.aln` (each track appends the closure rows of its modules) are shared. HW-HAL edits there are append-only hunks, one commit per track, rebased after the AlienFS (`afs-1`) and networking (`anet-1`) hunks, never rewriting another track's lines; they are not exclusive ownership. Each hunk belongs to the track that adds the module it covers (the modularity rows and emitter shard of a module go with that module's track), and hunks merge in the track dependency order of Section 13, after `ahal-2a` (on which every module track depends) creates the two shared HAL files. Initial hunks belong to `ahal-1` (`bench/verify/run_verify.aln`, the `verify-alienhal` Makefile target, `docs/cli-and-tooling.md`) and `ahal-2a` (`lib/os_sys.aln` error codes and service names, `docs/ALIEN-OS-API.md` Section 3.2, the `test-os-hal` target); the `docs/README.md` entry lands with this design.

---

## 13. Partitioned Tracks (Exclusive Files Plus Shared Hunks)

| Track | Deps | Owned Files |
| :--- | :--- | :--- |
| **`ahal-1-proven-dev-lean`** | `D1` | `lib/os_dev_access.aln`, `lib/os_dev_profiles.aln`, `lib/os_dev_cert.aln`, `lib/os_dev.aln`, `bench/verify/os/{OsDevAccessExtracted,OsDevAccessSafety,OsDevAccessObligations,AlienOsDevCert}.lean`, `tests/run_os_dev_access_test.aln` |
| **`ahal-2a-core-api`** *(API freeze)* | `ahal-1` | `lib/os_hal_types.aln`, `lib/os_hal_leaf.aln`, `lib/os_hal_core.aln`; creates the shared `examples/alien_os/hal/build_hal.aln` and `tests/run_os_hal_modularity_test.aln` |
| **`ahal-2b-flash-journal`** *(golden-vector freeze)* | `ahal-2a`, `D2` | `lib/os_hal_flash.aln`, `lib/os_hal_sim_flash.aln`, `tests/run_alienhal_flash_test.aln` |
| **`ahal-3-embedded-bus`** *(polled first; interrupt-driven after `ahal-5`)* | `ahal-2a`, `D4a`, `D4b`, `D4c`, `D4d` | `lib/os_hal_{uart,spi,i2c,gpio,dma,spinor,spinand}.aln`, `lib/os_hal_sim_bus.aln`, `examples/alien_os/hal/hal_emit_bus.aln`, `examples/alien_os/hal/README.md`, `tests/run_alienhal_bus_test.aln` |
| **`ahal-4a-time-power`** | `ahal-1`, `ahal-2a`, `D4a`, `D4b`, `D4f` | `lib/os_time.aln`, `lib/os_power.aln` (watchdog, reset), `tests/run_alienhal_brokers_test.aln` |
| **`ahal-4b-auth-rng`** | `ahal-4a`, `D2`, `D3`, `D4g`, `D5`, `D6` | `lib/os_time_auth.aln`, `lib/os_rng.aln`, `lib/os_power_xn.aln` (consented transitions and quiesce), `examples/alien_os/web_hal_bridge.mjs`, `tests/run_alienhal_auth_rng_test.aln` |
| **`ahal-5-platform-iommu`** | `ahal-2a`, `D4a`, `D4d`, `D4i` | `lib/os_hal_{fdt,acpi,pci,iommu,gic,psci}.aln`, `lib/os_hal_sim_plat.aln`, `examples/alien_os/hal/hal_emit_plat.aln`, `tests/run_alienhal_platform_test.aln` |
| **`ahal-6-ring3-drivers`** | `ahal-5`, `D4b`, `D4c`, `D4e`, `D4h`, `D4i`, `D6` | `lib/os_hal_{nvme,xhci,hid,sensor,inputd}.aln`, `lib/os_hal_sim_dev.aln`, `examples/alien_os/hal/hal_emit_drv.aln`, `tests/run_alienhal_drivers_test.aln`, `tests/run_alienhal_integration_test.aln` |
| **`ahal-7-bench`** | `ahal-2b`, `ahal-3`, `ahal-4a`, `ahal-4b`, `ahal-5`, `ahal-6`, `ahal-8` | `bench/alien_os/alienhal_bench.aln`, `bench/alien_os/alienhal_results.json`, responsive benchmark SVGs |
| **`ahal-8-rot`** *(API published before `bpk-3`; `D7` is a release integration gate, not a build edge)* | `ahal-2a`, `D4a`, `D4d` | `lib/os_hal_tpm.aln`, `lib/os_hal_otp.aln` (freestanding), `lib/os_hal_rot_drv.aln` (runtime adapters), `tests/run_alienhal_rot_test.aln` |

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
                                   ;; canonical fields per kind: PCI-CLASS and PCI-ID: match_a class or
                                   ;; vendor << 16 | device, match_b BDF; DT-COMPAT: match_str compatible,
                                   ;; match_a reg base; ACPI-HID: match_str HID, match_a UID; STATIC:
                                   ;; match_a physical base, match_b size; every unused field zero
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
  (src-id i64) (kind i64) (indep-class i64) (credit-milli i64)   ;; kind 1..9 as Section 5.3 (9 RESTORE-SEED)
  (rct-cutoff i64) (apt-cutoff i64) (apt-window i64))
(struct WdtClientSpec
  (dom-id i64) (period-ms i64) (grace-ms i64) (critical bool) (action i64))
(struct StorePartSpec
  (part-id i64) (dom-id i64) (grant-id i64) (nsid i64) (media-id str)
  (offset i64) (size i64) (erase-blk i64) (prog-unit i64) (ppage i64)
  (evidence i64)                   ;; 0 NONE, 1 SILICON-ATOMIC, 2 JOURNALED-ATOMIC, 3 TWO-PHASE,
                                   ;; 4 ATOMIC-UNIT-WRITE, 5 V42-INVALIDATE
  (role i64)                       ;; 1 ALIENFS-STORE, 2 BOOT-IMAGE, 3 HAL-RESERVED
  (wp-lo i64) (wp-hi i64)
  (geom-a i64) (geom-b i64))       ;; raw-flash store: n_logical, 0; HAL-RESERVED: N_j, jseg_blocks; else 0, 0
(struct PlatConstSpec (key i64) (value i64))
(struct SensorSpec
  (sensor-id i64) (dom-id i64) (grant-id i64)
  (kind i64)                       ;; 1 SENSOR (camera, microphone), 2 SPEAKER
  (led-class i64)                  ;; 0 NONE, 1 SOFTWARE, 2 HARDWIRED
  (flags i64))                     ;; bit 0 capture_cut_qualified, bit 1 indicator_takeover_qualified,
                                   ;; bit 2 output_confined_qualified (SPEAKER only); see Section 5.6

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
  (kind i64) (seq i64) (blk i64) (a i64) (b i64) (payload str))   ;; seq 1..2^48 - 1; kinds 1..10
```

- **Ranges**: IDs and epochs `1..ACC_MAX_ID`, with exactly three sentinels: `dom-id 0` only in template broker rows, `grant-id 0` only on kernel partitions (`dom-id 1`, `V7`), and `operator 0` only on non-`AUTH` time rows; offsets, lengths, quotas and windows `0..ACC_MAX_ID` and within their wire width (Appendix B.1); `op-mask 0..63`; device-grant `flags 0..31`, broker-grant `flags 0..63`; `irq-count 0..2048`; `credit-milli 0..65,535`; `indep-class 1..255`; `period-ms 1..86,400,000`, `grace-ms 0..86,400,000`; `max-drift-ppm 0..999` (so the upper-side rate of Section 5.2 stays within Root 13's `0..1000`); `dialect 0..2^32 - 1`; `operator 0..2^32 - 1`; `pubkey` exactly 32 bytes (zero when unused); `media-id` exactly 16 bytes (zero means unpinned, allowed only for partitions that are never writable); `host` at most 253 bytes; `match-str` at most 128 bytes; raw-flash partitions at most 16,384 erase blocks.
- **Platform constants** (`PlatConstSpec.key`): `1 BUILD_FLOOR_MS`, `2 FLOOR_JUMP_MAX_MS` (`<= 31,536,000,000`), `3 WDT_TIMEOUT_MS` (`1,000..600,000`, at most the hardware maximum), `4 WDT_PET_MS` (`< WDT_TIMEOUT_MS / 2`), `5 INPUT_ROUTER_DOM`, `6 SHELL_DOM`, `7 DYN_DOM_BASE` (`2^20`), `8 DESKTOP` (`0`/`1`), `9 ACPI_S5_SLP_TYPA` and `10 ACPI_S5_SLP_TYPB` (`0..7`), `11 TIME_HOLDOVER_MS`, `12 IRQ_STORM_PER_MS` (`1..65,535`), `13 RNG_RESEED_MS`, `14 HID_BOOT_AUTHORIZE` (`0`/`1`), `15 RNG_APT_STANDARD` (`0`/`1`), `16 DMA_RESET_QUALIFIED` (`0`/`1`: every reset source of the platform is qualified to stop and drain all DMA, Section 5.4; absent means `0`).

## Appendix B: Canonical Wire Layouts

### B.1 `AOSH1` Policy Fingerprint

All integers little-endian; `str(x) = u16(len) || utf8`; rows sorted ascending by the bracketed key; duplicate keys fail closed. The format name stays `AOSH1`; this revision's wire version is `5`, the bytes `05 00`; it differs from version `4` only in the sensor row (added `kind` and `flags`).

```
AOSH1_wire = "AOSH1" (5 B) || u16(version = 5)
  || u16(n_grants) || u16(n_brokers) || u16(n_time) || u16(n_rng) || u16(n_wdt) || u16(n_parts) || u16(n_consts)
  || u16(n_sensors)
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
                        || u8(evidence) || u8(role) || u64(wp_lo) || u64(wp_hi)
                        || u32(geom_a) || u32(geom_b)                                            (90 B)
  || const*  [key]: u16(key) || u64(value)                                                       (10 B)
  || sensor* [sensor_id]: u32(sensor_id) || u64(dom_id) || u32(grant_id) || u8(kind)
                         || u8(led_class) || u8(flags)                                           (19 B)
aosh1 = sha256(AOSH1_wire)
```

### B.2 `AOSEJ2` Flash Journal Record

`AOSEJ2` names the format; on media each record starts with the magic `AOSJ` and version byte `2`. `zeros(x)` is the number of zero bits in `x`.

```
0..4     magic        = "AOSJ"
4        version      = u8 (2)
5        kind         = u8 (1 FORMAT, 2 ROTATE, 3 INTENT, 4 DONE, 5 PROG, 6 BAD, 7 FAILED, 8 VERIFIED, 9 RETIRE, 10 START)
6..8     payload_len  = u16 LE (0 except FORMAT and ROTATE)
8..14    seq          = u48 LE (1..2^48 - 1)
14..18   blk          = u32 LE (logical block: INTENT, DONE, PROG, FAILED, VERIFIED; store physical block: BAD;
                                 pool segment index: FORMAT, ROTATE, RETIRE, START)
18..22   a            = u32 LE (DONE: physical block now mapped; PROG, FAILED, VERIFIED: start unit; else 0)
22..26   b            = u32 LE (DONE: erase count, low 32 bits, informational; PROG, FAILED, VERIFIED: end unit, exclusive; else 0)
26..30   hdr_crc      = u32 LE Castagnoli CRC32C over [0..26)
30..32   hdr_zc       = u16 LE zeros([0..30))
32..     payload      = payload_len bytes, then u32 LE crc32c(payload), then u32 LE zeros(payload || crc)
```

- A record verifies iff magic, version, both CRCs and both zero counts match. A record occupies `ceil((32 + payload_len + 8 * [payload_len > 0]) / stride)` strides; unused bytes stay erased. Every record, snapshots included, is stored as byte-identical copies, one in each lane: lane A is the segment's first `jseg_blocks / 2` erase blocks and lane B the rest, and each lane starts with its snapshot copy at slot 0 (Section 6.2).
- **Snapshot payload** (`FORMAT` and `ROTATE`):
  ```
  u32(n_logical) || u32(n_phys) || u32(units_per_blk) || u32(jseg_blocks) || u16(n_jseg)
  || u16(prev) || u16(failed) || u8(phase) || u8(flags) || journal_uuid[16] || media_id[16]
  || u64(store_off) || u64(store_size) || u64(pool_off) || u64(pool_size)
  || u16(n_factory_bad) || u32(phys)* || u16(n_grown_bad) || u32(phys)*
  || u16(n_remap) || (u32(logical) || u32(phys))* || u16(n_retained) || u32(logical)*
  || u16(n_retired) || u16(segment)*
  || u16(n_torn) || (u32(logical) || u32(start) || u32(end))*
  || state[ceil(n_logical / 4)] || u16(cert_from)[n_logical]
  ```
- `state` packs 2 bits per logical block, least significant pair first, in the runtime encoding (`0 FRESH`, `1 OPEN`, `2 PENDING`, `3 BAD`). Validation requires `cert_from = 0` for `FRESH`, `0 < cert_from <= units_per_blk` for `OPEN`, and `cert_from = units_per_blk` for `PENDING` and `BAD`; anything else is `ERR_CORRUPT`.
- Logical block `i` maps to the `i`-th physical block not in the factory list, unless a remap entry overrides it. Bounds are per profile: `n_factory_bad + n_grown_bad`, `n_remap` and `n_retained` at most the signed spare count (`0` on NOR), `n_retired <= N_j`, `n_torn <= 64`, `n_logical <= 16,384`; the payload never exceeds 65,535 B. With empty lists the payload is `100 + ceil(n_logical / 4) + 2 * n_logical` bytes (3,556 B for the `T1-Enc` partition, 4,356 B at its worst case).
- `retained` lists the logical blocks whose data may survive in a superseded physical block. Replay adds `blk` for every `DONE` that remaps it (`phys` different from the current `eff(blk)`). It is sticky until `FORMAT`, which starts it empty for the new store generation; data of earlier generations held in bad or retired blocks is what `provision` reports it cannot destroy.
- `prev` and `failed` are the actual segment indices of the predecessor journal and of a failed attempt (`0xFFFF` for none; `FORMAT` has `prev = 0xFFFF`).
- `phase` is `0` done, `1` cleanup or `2` erase. `flags` bit 0 is the sticky `media_history` flag: copies from an earlier store generation may survive in bad or retired blocks. `FORMAT` sets it when its inventory found grown-bad blocks, a non-empty retained list or no readable snapshot, and carries it forward; v1 never clears it. Other bits are zero.
- `journal_uuid` is chosen by `FORMAT`. `media_id` and the four extents must equal the signed `AOSH1` rows.
- Canonical validation, before any cleanup: lists sorted and duplicate-free; every torn extent inside its block's consumed prefix; states and `cert_from` values consistent; all lengths within the profile maxima. The factory list holds every block marked bad when the partition was formatted.
- **Effective map**: `eff(l)` is the remap target of logical block `l` if one exists, else the `l`-th store physical block not in the factory list. Spare membership is positional and independent of health: the spares are the store's non-factory-bad physical blocks beyond the base map. Validation requires `eff` to be one-to-one over `0..n_logical - 1`; every `eff(l)` a store physical block outside the factory list, and outside the grown-bad list unless `l` is `BAD` or `PENDING`; and every remap target a spare. Unassigned spares stay unmapped. A `DONE(blk, phys, count)` with `phys = eff(blk)` records an in-place erase of a healthy mapped block (the only form on NOR); one with `phys` different must name a healthy, unassigned spare outside both bad lists.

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
112   u64 coarse_now_us (coarse pages: live clock advanced by the kernel tick; else 0)
```

The kernel is the only writer: it stores `seq` odd, issues a store-store fence, writes the fields as relaxed atomic stores, issues a release fence and stores `seq` even. Readers load `seq` with acquire semantics, retry while it is odd (at most 64 times, then fall back to an IPC read), read the fields, issue an acquire fence and re-read `seq`, accepting only an unchanged even value. `seq` never wraps: when the next update would overflow it, the kernel unmaps and retires the page, and readers fall back to IPC for time and fail closed for capture permits. A page whose `valid_until_mono_us` has passed is stale; on coarse pages staleness is judged against `coarse_now_us`, while the sample anchor (`base_mono_us`, UTC bounds) changes only with a new sample. `counter_base` and `mult` are consumed only by Typed Alien-S leaves; `MONO` pages have `flags` bit 0 clear and zero wall fields.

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

Every value except `seq` (a u64 that is never compared with root inputs) lies in `0..ACC_MAX_ID`. Readers follow the B.3 seqlock rules; a failed read counts as an expired permit. A power-on or capture needs `boot_id` equal to the live boot, `sensor` and `sess_id` equal to the driver's own, `power_epoch` equal to the live power epoch and `now_ms < expires_ms` (Root 27).

### B.5 OTP Anchor-Slot Row

```
row = payload || u16 LE zeros(payload)      (zeros = number of zero bits in payload; payload <= 8,191 B)
```

Rows have one fixed size per board. An unburned row reads all zero and is empty. A burn only sets bits, so an interrupted burn raises `zeros(payload)` while it can only lower the stored count; a row is valid iff the stored count equals `zeros(payload)` and the row is not all zero. Only all-zero rows are burned, a partly burned row is skipped, and the active anchor is the highest-index valid row (Section 5.5).

### B.6 `AOSW1` Promotion Witness

`AOSW1` names the `promote-rw` witness encoding (Section 6.5 rule 10). All integers are little-endian; each list is sorted by its full tuple and duplicate-free.

```
u32 magic "AOSW" || u16 version (1) || u16 0
|| u64 token || u64 attach_gen || u64 epoch_first_seq || u64 epoch_last_seq
|| u64 anchor_version || u8 anchor_verdict || u8 0[7]
|| u16 n_digest || (u32 erase_blk || u32 offset || u32 length || u8 sha256[32])*
                   the stable subranges of erase blocks 0-3 and of every relied-on log block, in order;
                   bytes covered by a descriptor below are never hashed
|| u16 n_desc   || (u32 erase_blk || u8 class || u8 0[3] || u32 start_unit || u32 end_unit)*
                   key (erase_blk, class, start_unit); class 1 PENDING, 2 TORN extent, 3 ECC-FAULT range;
                   same-class ranges in one block merged when they overlap or touch, different classes kept
|| u16 n_slot   || (u8 table || u8 mirror || u8 class || u8 0 || u16 index)*   table 1 AOSB, 2 AOSK;
                   mirror = the logical block (0..3); class as v42
|| (u32 eff_phys || u32 erase_gen)[4]                                the pinned pre-recovery effective map of
                   logical blocks 0..3
|| u8 sha256[32] semantic
```

`semantic = sha256("AOSW1-SEM" || u8 recovery_row || u16 n_rows || (u8 table || u8 mirror || u16 index || u64 sb_seq)* || u16 n_src || (u8 mirror || u16 index)* || u32 log_decision_len || log_decision)`, where `recovery_row` is the v42 row selected (1 to 4), covering the selected rows, the authenticated `AOSK` sources and AlienFS's log replay and repair decisions in AlienFS's own canonical byte form (`D2` item j). The precondition covers every field before `semantic`; the semantic witness is the `n_slot` list and `semantic`. Blocks inside a descriptor are hashed as descriptors, never as raw bytes. AlienFS acquires the anchor version pin before `open-ro` returns and releases it after publishing authority. Recovery may change only the expected pending-block remap in that map. A positive fixture with two disjoint torn extents in one block, a NAND remap of a mirror, mirrored slot-0 duplicates, swapped mirror classifications and a stable log prefix next to a torn suffix, and a same-journal, changed-anchor negative (zero writes), are `ahal-2b` golden vectors.

## Appendix C: Golden Vectors

All vectors were computed independently of the implementation (Python `hashlib` plus a bitwise CRC32C, exact rational arithmetic for the binomial cutoffs) and are mandatory in the owning suites.

### C.1 `AOSH1` Demo Profiles

- **`aosh1_demo_t3hw`**: wire length `1,222 B`; `sha256 = 763f8c3ec6ea57796c3d411e390c5e76771a85d34e529b4ba90fead7778ddef4`. Rows (no sensor rows):
  - grants `(dom, grant, untrusted, kind, class, match_kind, match_a, match_b, ops, win_index, win_off, win_len, irq_count, iova_lo, iova_hi, flags)`, all with `match_str = ""`: `(40,1,1,0,1,0,0x010802,0x100000020,3,0,0,0x2000,0,0,0,14)`, `(40,2,1,2,1,0,0x010802,0x100000020,8,0,0,0,2,0,0,30)`, `(40,3,1,3,1,0,0x010802,0x100000020,7,0,0,0,0,0x10000000,0x14000000,14)`, `(41,1,1,0,3,0,0x0C0330,0x100000028,3,0,0,0x3000,0,0,0,14)`, `(41,2,1,2,3,0,0x0C0330,0x100000028,8,0,0,0,1,0,0,30)`, `(41,3,1,3,3,0,0x0C0330,0x100000028,7,0,0,0,0,0x20000000,0x21000000,14)`.
  - brokers `(dom, broker, ops, flags, quota)`: `(0,1,3,36,0)`, `(0,2,1,4,65536)`, `(3,1,3,0,0)`, `(3,2,1,0,1048576)`, `(5,1,3,0,0)`, `(5,2,1,0,1048576)`, `(6,1,3,0,0)`, `(6,2,1,0,1048576)`, `(14,1,7,1,0)`, `(14,2,1,0,1048576)`, `(14,3,3,1,0)`, `(14,4,3,1,0)`, `(33,2,1,0,65536)`.
  - time `(src, kind, quality_cap, operator, ppm, host, port, dialect, pubkey)`: `(1,1,1,0,200,"",0,0,0^32)`, `(2,3,3,1,100,"time.alienos.example",2002,0x8000000C,K)` with `K = sha256("AOSH1-DEMO-ROUGHTIME-KEY-V1") = ffeb3fc7a805af58236ce73ab80d646b437fba9280ad596fef5218a58471d03d` (an opaque demo constant, not a production key; tests use keys derived from a fixed test seed), `(3,5,0,0,0,"",0,0,0^32)`.
  - rng `(src, kind, indep_class, credit, rct, apt, window)`: `(1,1,1,32000,2,0,0)`, `(2,2,1,0,2,0,0)`.
  - wdt `(dom, period, grace, critical, action)`: `(2,1000,1000,1,2)`, `(14,1000,1000,1,1)`, `(33,1000,1000,1,1)`, `(34,1000,1000,1,1)`, `(35,1000,2000,1,2)`, `(36,1000,1000,1,1)`, `(40,500,500,0,1)`, `(41,500,500,0,1)`.
  - partition `(part, dom, grant, nsid, media_id, offset, size, erase_blk, prog_unit, ppage, evidence, role, wp_lo, wp_hi, geom_a, geom_b)`: `(1,40,1,1,M_nvme,0x100000,0x10000000,4096,512,512,3,1,0,0,0,0)` with `M_nvme = sha256("AOSH1-DEMO-NVME-NGUID-V1")[0..16) = 8d55f1dfe0b795990da241f642be38f0`.
  - constants `(key, value)`: `(1,1796601600000)` (2026-12-07T00:00:00Z), `(2,604800000)`, `(3,30000)`, `(4,10000)`, `(5,14)`, `(6,14)`, `(7,1048576)`, `(8,1)`, `(16,1)`.
- **`aosh1_demo_t1enc`**: wire length `486 B`; `sha256 = 812f116f04ee48e5352a0d4034c87a3b99329526015591064540b8f4b653cf72` (no sensor rows). Rows: no grants; brokers `(2,4,3,1,0)`, `(6,1,3,0,0)`, `(6,2,1,0,65536)`; time `(1,1,1,0,100,"",0,0,0^32)`, `(3,5,0,0,0,"",0,0,0^32)`; rng `(1,4,1,2000,11,178,512)`, `(2,6,2,0,0,0,0)`; wdt `(2,2000,2000,1,2)`, `(6,2000,2000,0,1)`; partitions `(1,1,0,0,M_nor,0x100000,0x600000,4096,1,256,2,1,0,0x100000,1536,0)` and `(2,1,0,0,M_nor,0x700000,0x100000,4096,1,256,2,3,0,0x100000,16,4)` with `M_nor = sha256("AOSH1-DEMO-SPINOR-UID-V1")[0..16) = 464d8a351c9f15cdcec906b581c15ef9`; constants `(1,1796601600000)`, `(2,604800000)`, `(3,30000)`, `(4,10000)`, `(6,4)`, `(8,0)`.
- **SP 800-90B cutoffs** (`alpha = 2^-20`, `H = 2` bits per byte sample): RCT `1 + ceil(20 / 2) = 11`; APT `178` under the exact counting distribution (`P[1 + Binom(511, 1/4) >= 178] = 7.455 x 10^-7`, while `177` gives `1.198 x 10^-6`); the SP 800-90B formula `1 + CRITBINOM(512, 1/4, 1 - 2^-20)` gives `177`.

### C.2 `AOSEJ2` Records

- `INTENT(seq = 7, blk = 4)`: `414f534a0203000007000000000004000000000000000000000085ac68eccc00` (`hdr_crc = 0xec68ac85`, `hdr_zc = 204`).
- `DONE(seq = 8, blk = 4, phys = 4, count = 1)`: `414f534a020400000800000000000400000004000000010000005aea5064ce00` (`hdr_crc = 0x6450ea5a`, `hdr_zc = 206`).
- `PROG(seq = 9, blk = 4, start = 0, end = 100)`: `414f534a02050000090000000000040000000000000064000000d6c7ca9dc600` (`hdr_crc = 0x9dcac7d6`, `hdr_zc = 198`).
- `BAD(seq = 10, phys = 1543)`: `414f534a020600000a0000000000070600000000000000000000c6ea4cb2c800` (`hdr_crc = 0xb24ceac6`, `hdr_zc = 200`).
- `FAILED(seq = 11, blk = 4, start = 100, end = 200)`: `414f534a020700000b00000000000400000064000000c80000003d9bf2a7c000` (`hdr_crc = 0xa7f29b3d`, `hdr_zc = 192`).
- `VERIFIED(seq = 12, blk = 4, start = 0, end = 100)`: `414f534a020800000c000000000004000000000000006400000060a877fec800` (`hdr_crc = 0xfe77a860`, `hdr_zc = 200`).
- `RETIRE(seq = 13, segment = 2)`: `414f534a020900000d00000000000200000000000000000000009955915ccc00` (`hdr_crc = 0x5c915599`, `hdr_zc = 204`).
- `START(seq = 21, segment = 0)`: `414f534a020a00001500000000000000000000000000000000002648b4a4d000` (`hdr_crc = 0xa4b44826`, `hdr_zc = 208`), the first append after the framed snapshot below.
- Framed snapshot: a `FORMAT` at `seq = 20` in segment 0 of a 4-block NOR test partition (`n_logical = n_phys = 4`, `units_per_blk = 4096`, `jseg_blocks = 2`, `n_jseg = 3`, `prev = failed = 0xFFFF`, phase `1` cleanup, `journal_uuid = sha256("AOSEJ2-DEMO-JOURNAL-UUID-V1")[0..16) = b93b152a43ca0b3bec4f32f8db9883cc`, `media_id = M_nor`, extents `0x100000`, `0x4000`, `0x700000` and `0x6000`, empty lists, every block `PENDING` with `cert_from = 4096`).
  - Payload, 109 B (`100 + 1 + 8`): `040000000400000000100000020000000300ffffffff0100b93b152a43ca0b3bec4f32f8db9883cc464d8a351c9f15cdcec906b581c15ef90000100000000000004000000000000000007000000000000060000000000000000000000000000000000000aa0010001000100010`.
  - Header `414f534a02016d0014000000000000000000000000000000000079f5fb98c400`; payload CRC `0x8c44e446`, payload zero count `710`.
  - The 149 B record fills 5 strides, padded with `0xFF` to 160 B (`sha256 = ed9df54fef96be806396920c36e6f14d082c69aa952481e5f8bae35e2c854cfc`). Both lanes hold this record at slot 0. The vector comes from an inventoried clean predecessor, so `flags = 0`; a forced format with no readable snapshot would carry `media_history = 1`.
- Reference check: `crc32c("123456789") == 0xE3069283` (identical to AlienFS Appendix A.3).
- Tear regression: under the v1.1 encoding (CRC only), `INTENT(9, 457)` is reachable from `INTENT(9, 0)` by an interrupted program and both verify. Under `AOSEJ2` no strict monotone tear of either record verifies as a different record; 60,000 random tears of three records produced no valid record.

### C.3 DTB Token and Interrupt-Parent Fixture

Source, in this node and property order: root `#address-cells = <2>`, `#size-cells = <2>`, `compatible = "linux,dummy-virt"`, `interrupt-parent = <1>`; `/chosen` with `rng-seed = [00 01 .. 1f]` and `stdout-path = "/pl011@9000000"`; `/intc@8000000` with `compatible = "arm,gic-v3"`, `#interrupt-cells = <3>`, `interrupt-controller` (empty), `reg = <0x0 0x08000000 0x0 0x10000 0x0 0x080a0000 0x0 0xf60000>`, `phandle = <1>`; `/pl011@9000000` with `compatible = "arm,pl011", "arm,primecell"`, `reg = <0x0 0x09000000 0x0 0x1000>`, `interrupts = <0 1 4>`. Header: `magic 0xd00dfeed`, `off_mem_rsvmap = 40` (one zero terminator entry), `off_dt_struct = 56`, `off_dt_strings = 488`, `version = 17`, `last_comp_version = 16`, `boot_cpuid_phys = 0`; strings in first-use order. Expected: `totalsize = 625`, `size_dt_struct = 432`, `size_dt_strings = 137`, `sha256 = 829caefeca9d94fe379c8b3caa3425c56a685ed8a210042981e60f722d94a878`; decoded UART base `0x09000000` size `0x1000`, interrupt parent phandle 1 (GICv3 distributor `0x08000000`, redistributors `0x080a0000`), INTID `33` level-high, 32-byte boot seed. The fixture exercises token parsing, address translation and interrupt decoding; it is not a deployable board description (no clocks).

### C.4 ACPI RSDP v2

`OEMID = "ALIEN "`, `revision = 2`, `RsdtAddress = 0`, `Length = 36`, `XsdtAddress = 0x07FE0000`: `checksum = 0x56`, `extended checksum = 0xd7`, bytes `525344205054522056414c49454e200200000000240000000000fe0700000000d7000000`. Check: the byte sum over `[0..20)` is 1,024 and over `[0..36)` is 1,536, both multiples of 256 (without the checksum byte the first 20 bytes sum to 938, and `938 + 0x56 = 1,024`).

### C.5 NVMe Submission Queue Entries

Both fixtures assume 512-byte LBAs, so eight LBAs fill one 4 KiB page addressed by `PRP1`.

- `READ` (`CID = 1`, `NSID = 1`, `PRP1 = 0x100000`, `SLBA = 0x10`, wire `NLB = 7`, that is 8 LBAs): `02000100010000000000000000000000000000000000000000001000000000000000000000000000100000000000000007000000000000000000000000000000`.
- `WRITE` with FUA (`CID = 2`, `NSID = 1`, `PRP1 = 0x101000`, `SLBA = 0x800`, wire `NLB = 7`): `01000200010000000000000000000000000000000000000000101000000000000000000000000000000800000000000007000040000000000000000000000000`.

### C.6 Time Interval Widening

- Scalar roots: `lo = 1796682878000`, `hi = 1796682878500`, `elapsed_ms = 3600000`, `drift_ppm = 100`, `floor = 1796682000000`: `d = 360`, `lo_at = 1796686477640`, `hi_at = 1796686478860`.
- Section 5.2 wrapper, the same sample with `e_us = 3,600,000,000` and `err_us = 0`: Root 12 gets `3600000` ms and `100` ppm (`lo_at = 1796686477640`); Root 13 gets `3600000` ms and `ppm_hi = ceil(100 x 10^6 / 999,900) = 101`, so `d_hi = 364` and `hi_at = 1796686478864`.

### C.7 Root Witnesses

Each line is `(root args...) = result` for the Appendix D source: 116 tuples covering all 28 roots. Every boolean root has an accepting tuple and at least one rejecting tuple that differs from it in one or two fields; every integer root has tuples for valid results and for its `-1` or classification branches. `lo-at-max` and `hi-at-max` are the Round-0 `H12` overflow inputs; `time-q0-bad` and `otp-neg-cur` are the Round-1 `H11` and `H25` counterexamples, now rejected.

- `chain+`: `(os-dev-chain-alive 2 31 31 0 0 0 0 0 0)` = `true`
- `chain-`: `(os-dev-chain-alive 2 31 31 31 0 0 0 0 0)` = `false`
- `life+`: `(os-dev-lifecycle-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0)` = `true`
- `life-q`: `(os-dev-lifecycle-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 1)` = `false`
- `mmio+`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 0 8192 0 8192 8192 16384)` = `true`
- `mmio-msix`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 0 8192 0 8192 4096 16384)` = `false`
- `mmio-lease`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 2000 0 0 3 3 0 8192 0 8192 8192 16384)` = `false`
- `mmio-winend`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 4503599627366400 8192 4503599627366400 4096 0 0)` = `false`
- `mmio-winend+`: `(os-dev-mmio-map-ok 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 0 3 3 4503599627358208 8192 4503599627358208 4096 0 0)` = `true`
- `irq+`: `(os-dev-irq-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 8 30 1 2 1 1 1)` = `true`
- `irq-noir`: `(os-dev-irq-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 8 30 1 2 1 0 1)` = `false`
- `dma+`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 0 40 40 0 63 0 1)` = `true`
- `dma-hwm2`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 0 40 40 2 63 0 1)` = `false`
- `dma-kind1`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 1 40 40 0 63 0 1)` = `false`
- `dma-kind2+`: `(os-dev-dma-map-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 7 14 268435456 335544320 268435456 4096 3 2 1 40 0 63 0 1)` = `true`
- `der+`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 14 0 1 0 1 3)` = `true`
- `der-reset`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 19 0 67108864 0 4096 0 0 14 14 0 1 0 1 3)` = `false`
- `der-oneshot`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 15 0 1 0 1 3)` = `false`
- `der-class`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 4 4 7 3 0 67108864 0 4096 0 0 14 14 0 1 0 1 3)` = `false`
- `der-lease`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 14 14 0 1 5000 1 3)` = `false`
- `der-trusted+`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 3 3 7 3 0 67108864 0 4096 0 0 0 0 0 1 0 0 3)` = `true`
- `der-irq-untrusted+`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 2 8 8 0 67108864 0 4096 4 2 30 30 0 1 0 1 3)` = `true`
- `der-irq-untrusted-noir`: `(os-dev-derive-allowed-core 1 1 7 7 40 40 3 3 5 5 9 9 1000 0 0 2 2 8 8 0 67108864 0 4096 4 2 14 14 0 1 0 1 3)` = `false`
- `blk+`: `(os-dev-blk-range-ok 2048 526336 2048 8 1000000)` = `true`
- `blk-over`: `(os-dev-blk-range-ok 2048 526336 526329 8 1000000)` = `false`
- `in+`: `(os-dev-input-route-ok 1 0 1 0 1 14 14 14 14 1 14 2 2 7 7 0 1)` = `true`
- `in-app`: `(os-dev-input-route-ok 1 0 1 0 1 6 14 14 14 1 6 2 2 7 7 0 1)` = `false`
- `in-sak+`: `(os-dev-input-route-ok 1 0 1 1 1 14 14 14 14 1 14 2 2 7 7 0 1)` = `true`
- `in-sak-unauth`: `(os-dev-input-route-ok 0 0 1 1 1 14 14 14 14 1 14 2 2 7 7 0 1)` = `false`
- `in-unauth`: `(os-dev-input-route-ok 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7 0 1)` = `false`
- `in-boot-kbd`: `(os-dev-input-route-ok 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7 1 1)` = `true`
- `in-desk-nofocus`: `(os-dev-input-route-ok 1 0 1 0 1 14 14 0 0 1 14 2 2 7 7 0 1)` = `true`
- `in-nodesk+`: `(os-dev-input-route-ok 1 0 1 0 0 14 14 14 14 1 14 2 2 7 7 0 1)` = `true`
- `in-nodesk-nofocus`: `(os-dev-input-route-ok 1 0 1 0 0 14 14 0 14 1 14 2 2 7 7 0 1)` = `false`
- `in-nodesk-sak-nofocus`: `(os-dev-input-route-ok 1 0 1 1 0 4 14 0 4 1 4 2 2 7 7 0 1)` = `true`
- `in-boot-sak`: `(os-dev-input-route-ok 0 0 1 1 1 14 14 14 14 1 14 2 2 7 7 1 1)` = `false`
- `in-boot-ptr`: `(os-dev-input-route-ok 0 0 1 0 1 14 14 14 14 1 14 2 2 7 7 1 0)` = `false`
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
- `rct-reset`: `(os-rng-rct-next 5 0 11)` = `1`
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
- `flash-erase+`: `(os-flash-op-ok 3 4096 4096 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 0)` = `true`
- `flash-erase-ro`: `(os-flash-op-ok 3 4096 4096 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 0 0 1)` = `false`
- `flash-read+`: `(os-flash-op-ok 1 4096 100 4096 1 256 6291456 1048576 0 1048576 0 0 0 0 1 1 1)` = `true`
- `out-not-issued`: `(os-flash-outcome 2 0 0 0 0 0 0)` = `1`
- `out-untrusted`: `(os-flash-outcome 2 0 0 0 1 0 0)` = `2`
- `out-ok`: `(os-flash-outcome 2 1 1 0 0 0 0)` = `0`
- `out-ecc`: `(os-flash-outcome 1 1 0 0 0 1 0)` = `3`
- `out-invalid`: `(os-flash-outcome 5 0 0 0 0 0 0)` = `-1`
- `blank+`: `(os-ej-blank-cert 1 1 1 100 100 4096)` = `true`
- `blank-below`: `(os-ej-blank-cert 1 1 1 99 100 4096)` = `false`
- `blank-open0`: `(os-ej-blank-cert 1 1 1 0 0 4096)` = `false`
- `rep-prog`: `(os-ej-cert-next 1 100 4096 5 100 200)` = `801`
- `rep-back`: `(os-ej-cert-next 1 100 4096 5 99 200)` = `-1`
- `rep-intent`: `(os-ej-cert-next 1 200 4096 3 0 0)` = `16386`
- `rep-intent-args`: `(os-ej-cert-next 1 200 4096 3 5 0)` = `-1`
- `rep-intent-range`: `(os-ej-cert-next 1 200 4096 3 -1 4503599627370496)` = `-1`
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
- `sen-led0+`: `(os-sensor-on-ok 1 0 0 1 7 7 2 2 9 9 3 3 1000 1250)` = `true`
- `sen-led0-noui`: `(os-sensor-on-ok 1 0 1 0 7 7 2 2 9 9 3 3 1000 1250)` = `false`
- `sen-led2+`: `(os-sensor-on-ok 1 2 0 0 7 7 2 2 9 9 3 3 1000 1250)` = `true`
- `sen-expired`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 9 9 3 3 1250 1250)` = `false`
- `sen-epoch`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 9 9 2 3 1000 1250)` = `false`
- `sen-sess`: `(os-sensor-on-ok 1 1 1 0 7 7 2 2 8 9 3 3 1000 1250)` = `false`
- `con+`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 4 4 6 6 1 1000 1250)` = `true`
- `con-expired`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 4 4 6 6 1 1250 1250)` = `false`
- `con-locked`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 4 4 6 6 0 1000 1250)` = `false`
- `con-consumer`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 4 4 5 6 1 1000 1250)` = `false`
- `con-epoch`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 5 5 3 4 6 6 1 1000 1250)` = `false`
- `con-minter`: `(os-consent-ok 1 14 14 2 2 7 7 1 1 4 5 4 4 6 6 1 1000 1250)` = `false`
- `con-nobind`: `(os-consent-ok 1 14 14 2 2 7 7 1 0 5 5 4 4 6 6 1 1000 1250)` = `false`

## Appendix D: Normative Reference Source (`lib/os_dev_access.aln`)

The complete source of the 28 roots. It compiles under `--caps none --strict-types`, satisfies every witness of Appendix C.7, and is what `build/alien-lean --roots` extracts into `OsDevAccessExtracted.lean`.

```lisp
;;; lib/os_dev_access.aln -- HW-HAL Proven Device Access: pure scalar decision roots (reference source).
;;;
;;; Zero imports, --caps none --strict-types. Every root range-checks every argument it uses and fails closed;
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
         (fx= lease-exp 0) (fx= cap-kind 0) (in-p cap-ops 0 63)
         (or (fx= req-perm 1) (fx= req-perm 3)) (fx= (fxand cap-ops req-perm) req-perm)
         (nat-p win-off) (page-p win-off) (in-p win-len 4096 4503599627370495) (page-p win-len)
         (fx<= win-off (fx- 4503599627370495 win-len))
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
         (fx= lease-exp 0) (fx= cap-kind 2) (in-p cap-ops 0 63) (fx= (fxand cap-ops 8) 8) (in-p cap-flags 0 31)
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
         (fx= lease-exp 0) (fx= cap-kind 3) (in-p cap-ops 0 63) (fx= (fxand cap-ops 4) 4) (in-p cap-flags 0 31)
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

  ;; Root 6 helper: window, vector, depth and slot-quota narrowing; device caps never carry a finite lease.
  (def- derive-bounds-ok ((p-off i64) (p-len i64) (c-off i64) (c-len i64) (p-irqs i64) (c-irqs i64)
                          (p-depth i64) (c-depth i64) (p-lease i64) (c-lease i64) (dom-slots i64)) -> bool
    (and (nat-p p-off) (nat-p p-len) (nat-p c-off) (nat-p c-len)
         (fx>= c-off p-off) (fx<= (fx- c-off p-off) p-len) (fx<= c-len (fx- p-len (fx- c-off p-off)))
         (in-p p-irqs 0 2048) (in-p c-irqs 0 p-irqs)
         (in-p p-depth 0 7) (fx= c-depth (fx+ p-depth 1))
         (fx= p-lease 0) (fx= c-lease 0)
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
  ;; input-router domain (and, while the desktop reports lock bootstrap, non-SAK keyboard events from an
  ;; unauthorized device too); other profiles send SAK only to the shell and other events only to focus.
  (def os-dev-input-route-ok ((dev-authorized i64) (dev-quarantined i64) (dev-epoch-ok i64) (event-sak i64)
                              (desktop i64) (target-dom i64) (router-dom i64) (focus-dom i64) (shell-dom i64)
                              (cap-active i64) (cap-owner i64) (cap-gen i64) (target-gen i64)
                              (cap-boot i64) (live-boot i64) (lock-bootstrap i64) (dev-is-kbd i64)) -> bool
    (and (bit-p dev-authorized) (bit-p lock-bootstrap) (bit-p dev-is-kbd)
         (fx= dev-quarantined 0) (fx= dev-epoch-ok 1) (bit-p event-sak) (bit-p desktop)
         (or (fx= dev-authorized 1)
             (and (fx= desktop 1) (fx= lock-bootstrap 1) (fx= dev-is-kbd 1) (fx= event-sak 0)))
         (id-p target-dom)
         (cond ((fx= desktop 1) (id-p router-dom)) ((fx= event-sak 1) (id-p shell-dom)) (t (id-p focus-dom)))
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
  ;; instance in the live display epoch, burned by the live consumer incarnation before any lock fence.
  (def os-consent-ok ((cap-active i64) (cap-holder i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                      (cap-boot i64) (live-boot i64) (cap-oneshot i64) (binding-ok i64)
                      (minter-gen i64) (live-minter-gen i64) (consent-epoch i64) (live-consent-epoch i64)
                      (consumer-gen i64) (live-consumer-gen i64) (lock-ok i64)
                      (now-ms i64) (expires-ms i64)) -> bool
    (and (fx= cap-active 1) (id-p cap-holder) (fx= cap-holder caller-dom) (id-p cap-gen) (fx= cap-gen caller-gen)
         (id-p cap-boot) (fx= cap-boot live-boot) (fx= cap-oneshot 1) (fx= binding-ok 1)
         (id-p minter-gen) (fx= minter-gen live-minter-gen)
         (id-p live-consent-epoch) (fx= consent-epoch live-consent-epoch)
         (id-p live-consumer-gen) (fx= consumer-gen live-consumer-gen) (fx= lock-ok 1)
         (nat-p now-ms) (id-p expires-ms) (fx< now-ms expires-ms))))
```
