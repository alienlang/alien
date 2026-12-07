# AlienOS Hardware HAL & Universal Device Brokers: Proven Device Access, Embedded `T0`/`T1` HAL & Real-Metal Ring-3 IOMMU Drivers

- **Status**: v1.0 Normative Specification (Round-0 Cross-Model Design Review)
- **Scope**: One capability-native hardware layer for AlienOS across all 4 tiers (`T0`/`T1` embedded, `T2` server, `T3-Wasm` browser, `T3-HW` desktop): (1) **Universal Device Brokers** for trusted time (RTC + authenticated Roughtime/NTS), hardware entropy feeding the crypto-owned CSPRNG, and watchdog/power; (2) a bare-metal **embedded HAL** (UART, SPI, I2C, GPIO, DMA) whose raw SPI-NOR/SPI-NAND `FsBackend` upholds every AlienFS `AOSB`/`AOSK` dual-mirror, erase-evidence and power-loss rule; (3) **real-metal Ring-3 drivers** isolated by an IOMMU (NVMe, USB xHCI + HID boot protocol, ACPI static tables, PCIe, Intel VT-d, Arm SMMUv3) plus the Arm64 platform core (DTB, GICv3, generic timer, PSCI); and (4) **Proven Device Access** (`lib/os_dev_access.aln`), a pure scalar `fx*` policy kernel mechanically extracted by `build/alien-lean` into Lean 4 (`OsDevAccessExtracted.lean` + `OsDevAccessSafety.lean` + `OsDevAccessObligations.lean` + `AlienOsDevCert.lean`).
- **Builds On**:
  - [`docs/ALIEN-FS-PROVEN-ACCESS-DESIGN.md`](ALIEN-FS-PROVEN-ACCESS-DESIGN.md) (v42.0): `FsBackend` (Section 6.1), the erase-evidence invariant (Section 1.2), `AOSB`/`AOSK` geometry and mount tables (Section 5.1), the provenance-preserving `DomainState` and the DMA freeze rule (Section 3.1), lock hierarchy and single-owner quarantine (Section 3.2).
  - [`docs/ALIEN-OS-DESIGN.md`](ALIEN-OS-DESIGN.md) and [`docs/ALIEN-OS-API.md`](ALIEN-OS-API.md): Layer-0 frame/IOMMU/IPC primitives, the 15 syscalls, the error registry in [`lib/os_sys.aln`](../lib/os_sys.aln).
  - [`docs/ALIEN-S.md`](ALIEN-S.md): checked MMIO accessors and hardware fences for Typed Alien-S leaves; [`docs/ALIEN-OS-BOOT.md`](ALIEN-OS-BOOT.md) and [`docs/ALIEN-OS-SMP-NET.md`](ALIEN-OS-SMP-NET.md): the shipped x86-64 KVM guests, VirtIO-MMIO drivers and SMP bring-up this layer generalizes.
  - The AlienOS Networking & Proven Egress specification (`docs/ALIEN-OS-NETWORKING-DESIGN.md`, in its own review): consumer of the secure-time contract (Section 5.2), the link backends (Section 6.1) and the driver watchdog (Section 5.4).
- **Hard Boundaries**:
  - **`CRYPTO_HITS = 0`**: zero edits to crypto-owned files (`lib/crypto*`, `lib/acr_tls*`, `lib/acr_quic_crypto.aln`, `lib/asn1.aln`, `lib/webauth.aln`, `tools/ir_verify/xa_irv_ct*`, `bench/verify/crypto/`). The DRBG, conditioning, AES-SIV-CMAC and TLS exporters this layer needs are requested from the crypto owners (Section 12); Roughtime reuses `ed25519-verify` and `sha512` from [`lib/crypto.aln`](../lib/crypto.aln) read-only; fingerprints use the zero-import builtin `sha256`.
  - **No compiler edits**: every ISA intrinsic, freestanding target, PAL and atomic this layer needs is a named dependency on the compiler and OS tracks (Section 12); HW-HAL tracks never edit `src/`.
  - **Wave R0 (0 waivers)**: every `lib/**/*.aln <= 2,000` LOC, every tool `<= 3,000` LOC, every function `<= 150` LOC with an adjacent `;;` docblock; no legacy experimental-tier paths or imports; 100% ASCII.

---

## 1. Thesis, Threat Model & Non-Goals

### 1.1 Why a Capability-Native HAL

POSIX-era hardware access (`/dev` nodes, `ioctl`, `mmap` of device files, root-only `iopl`, in-kernel drivers sharing one address space) creates five failures AlienOS removes by construction:

1. **Ambient device authority**: a POSIX process with the right UID can open `/dev/mem`, program a DMA engine, or bind a raw interrupt. In AlienOS every MMIO window, port range, interrupt vector, DMA window and device-class service is a kernel-held capability (`DevCap`) with lineage, epochs and attenuation (Section 4). A domain holding no `DevCap` cannot name, probe or touch any device.
2. **Drivers inside the TCB**: a monolithic kernel runs every NVMe, USB and NIC driver in Ring 0, so one descriptor-parsing bug or malicious USB device compromises the machine. AlienOS runs every DMA-capable driver as an **untrusted Ring-3 domain** whose DMA is confined by an IOMMU domain, whose interrupts pass through interrupt remapping, and whose only outputs are IPC frames to one broker (Section 7). A compromised driver can corrupt or withhold the I/O it carries; it cannot read kernel memory, other domains, or other devices.
3. **Policy scattered across drivers**: time, randomness, watchdog and power policy live in unrelated subsystems with unrelated trust assumptions. AlienOS concentrates each in one **Universal Device Broker** whose decision core is a pure, Lean-extracted function shared by every tier (Section 5).
4. **Untested power-loss behavior**: flash drivers usually assume erase and program are atomic and that an all-`0xFF` region is programmable. AlienOS makes the raw-flash backend prove the AlienFS erase-evidence invariant with a journaled crash-atomic erase and conservative blank certification (Section 6.2), validated by exhaustive power-cut injection at every bus transaction of a deterministic chip model (Section 11).
5. **Embedded bloat**: embedded HALs drag PCI, ACPI, USB and crypto into microcontroller images. The 4-tier import gates keep `T0` to console, GPIO, monotonic time and watchdog, with `0 B` of PCI, ACPI, IOMMU, USB, NVMe, crypto, UI, browser or DB (Section 3).

### 1.2 TCB, Adversaries & Residual Risks

- **Trusted Computing Base**:
  - Layer-0 kernel including the HAL platform core: physical frame allocator, MMU and **IOMMU page tables**, interrupt routing (IOAPIC/MSI programming, GICv3 distributor), PCI configuration space, the flash journal (`AOSEJ1`, Section 6.2) on `T1`, and `os_dev_access` (extracted roots plus wrappers).
  - The brokers for the property each one owns: `timed` (time), `entropyd` (entropy accounting and health tests; the DRBG itself is crypto-owned), `powerd` (watchdog and power), `inputd` (input routing).
  - Lean 4.36.0, `build/alien-lean`, and the `make verify-alienhal` gate; firmware-provided ACPI tables or DTB as data (validated, never executed).
- **Untrusted and fault-contained**:
  - Ring-3 driver domains `blk_drv` and `usb_drv` (and the networking `nic_drv`): confined to their IOMMU domain, their granted MMIO windows and vectors, and IPC to their broker.
  - Devices and device firmware (hostile NVMe firmware, malicious USB descriptors, DMA attacks), network time servers, application domains.
- **Enforced properties**:
  1. **No ambient device authority**: every device operation runs through the extracted `os-dev-*-core` roots (Section 4.4), denied by default.
  2. **DMA confinement**: with an IOMMU, a device can only reach frames mapped into its domain by `os-dev-dma-map-allowed-core`; frames lent by an application whose provenance rises (`dom_hwm_cls >= 2` or `dom_sinks_ceil != 63`) are unmapped and their future DMA denied before the application observes the sensitive bytes, exactly as AlienFS Section 3.1 requires (theorem `H6`).
  3. **Interrupt integrity**: an untrusted driver's MSI/MSI-X vectors are only granted when interrupt remapping is enabled (theorem `H4`); devices behind a bridge without ACS isolation share one isolation group and one driver domain (Section 7.2).
  4. **Flash power-loss safety**: interrupted erases are completed before AlienFS mounts, and no unit that may have received a program attempt since its last completed erase is ever certified blank (theorems `H18`..`H20`).
  5. **Time and entropy integrity**: authenticated time never moves below its floor or yields to an unauthenticated source; random bytes are never released before the DRBG is seeded from health-tested sources in the current boot and snapshot epoch (theorems `H10`..`H15`).
- **Residual risks (explicitly out of scope for v1)**:
  - A compromised `blk_drv` sees plaintext of unencrypted Spaces and can drop, misdirect or replay writes (AlienFS SHA-256 CIDs detect tampering, `os_fs_crypto` AEAD protects encrypted Spaces; whole-image rollback is an AlienFS non-goal). A compromised `usb_drv` can log or inject keystrokes and can talk to any attached USB device; v1 binds only HID boot-protocol interfaces.
  - Platforms without an IOMMU (most embedded SoCs) cannot isolate DMA-capable drivers: on `T0`/`T1` only the kernel programs DMA, with every descriptor validated (`os-dev-dma-desc-ok`, Section 6.1). On `T2`/`T3-HW` an untrusted DMA-capable driver is refused without an IOMMU (theorem `H5`).
  - Microarchitectural and timing channels, Rowhammer, and physical attacks (bus probing, cold boot, fault injection). Coarse time for untrusted domains (Section 5.2) is a best-effort mitigation, not a guarantee.
  - Firmware below the kernel (SMM, TrustZone, PSCI firmware, option ROMs, BMC). Snapshot or clone of a VM by a hypervisor that does not signal a new restore epoch (Section 5.3) is a residual entropy risk.

### 1.3 Explicit Non-Goals

- POSIX `/dev`, `ioctl`, Linux driver ABI compatibility, binary blobs, and an ACPI AML interpreter (only static tables are parsed; Section 7.1).
- GPU, display, audio, camera and Wi-Fi/Bluetooth drivers (the GPU belongs to the OS GPU track; the AlienFS demo camera is served by a synthetic frame source in v1), USB mass storage, USB hubs, PCIe hotplug and Thunderbolt, AMD-Vi, GICv3 ITS/LPIs, SR-IOV, ATS/PRI/PASID (disabled for every device), S3/S4 suspend and DVFS.
- Cortex-M and other non-AArch64/x86-64 microcontrollers: Alien targets x86-64, AArch64 and Wasm32, so "embedded" here means headless AArch64 (and x86-64) boards with a bounded static footprint. Execute-in-place from the same flash chip as the AlienFS store is unsupported.

---

## 2. Shared Spine Alignment (Normative)

HW-HAL introduces no new identity, provenance or sink concept; it binds to the shared AlienOS spine as follows:

- **Error registry**: all results use `os_sys` codes (`CODE: detail`). HW-HAL adds exactly two codes, `ERR_DEV_FAULT` (device-reported failure, bus/IOMMU fault, quarantine) and `ERR_DEV_TIMEOUT` (bounded device wait expired), and reuses `ERR_ARG`, `ERR_RIGHTS`, `ERR_REVOKED`, `ERR_STALE`, `ERR_PRINCIPAL`, `ERR_STATE`, `ERR_QUOTA`, `ERR_RO`, `ERR_ONESHOT`, `ERR_LIMIT`, `ERR_NOSYS`, `ERR_KIND` and the AlienFS `ERR_CORRUPT` (malformed or checksum-failing firmware tables, DTB, journal and descriptors).
- **Exact 52-bit identities and counters**: every ID, epoch, sequence number, LBA, IOVA, offset and length crossing a root is an exact integer in `0 .. ACC_MAX_ID = 2^52 - 1`, checked before use. Raw 64-bit hardware values (TSC, `CNTVCT_EL0`, 64-bit BARs above `2^52`) never enter high-level Alien: Typed Alien-S leaves convert them (for example ticks to microseconds with `umulh`) or reject them. The JS bridges reject `!Number.isSafeInteger(x) || x < 0 || x > 4503599627370495` with `ERR_ARG`.
- **Domains**: HW-HAL reads the AlienFS `DomainState(dom_id, gen, untrusted, hwm_cls, foreign_hwm, sinks_ceil)` and never writes it. It requests the never-reused domain-ID range **`32..47`** for system device domains (registered in the AlienFS canonical profile table): `33 timed`, `34 entropyd`, `35 powerd`, `36 inputd`, `40 blk_drv`, `41 usb_drv` (`32`, `37..39`, `42..47` reserved; the networking `nic_drv` is proposed at `46`). The flagship demo domains keep their spine IDs: `dom=1` kernel, `dom=3` files, `dom=6` alien-pic, `dom=7` browser-chrome, `dom=8` browser-tab-0 (untrusted).
- **Sink bitmask**: HW-HAL defines no sink bit and reads only the numeric 6-bit mask (`1, 2, 4, 8, 16, 32`, spine names `LOCAL, UI-RENDER, IPC, NET-LAN, NET-EXTERNAL, SYNC`). Its only sink-dependent rule is the AlienFS DMA freeze predicate `dom_hwm_cls >= 2 || dom_sinks_ceil != 63`, which is invariant under the pending AlienFS/networking renaming of bits `4`, `8` and `32`.
- **Capability discipline**: depth-8 ancestor chains use the identical 5-bit hop encoding as `os-acc-chain-alive` (present `1`, active `2`, epoch `4`, generation `8`, lease `16`; hops below the depth equal `31`, hops at or past it equal `0`). Flag bits align with `os_access`: `1 = CAP-FLAG-ONESHOT` (single use, non-delegable, **burned immediately before the side-effecting device command and never un-burned**), `4 = CAP-FLAG-UNTRUSTED` (sticky). `cap_derive` caps derivation at depth 8 and 128 slots per domain.
- **Lock hierarchy**: HW-HAL locks rank strictly below every AlienFS and networking lock and never call back up (Section 4.3).
- **Single-owner quarantine**: one function, `enter-dev-quarantine`, owns device quarantine with the same latch-then-drain guard contract as AlienFS `enter-quarantine` (Section 4.3).
- **Boot-pinned digests**: the device, broker and partition policy is pinned by the canonical SHA-256 fingerprint **`AOSH1`** (Section 4.6), alongside `AOSP1`/`AOSBS1` (storage) and `AOSN1` (network). `T2`/`T3` verify `AOSH1` at boot; `T0`/`T1` bind it at build time.

---

## 3. Strict 4-Tier Modularity, Profiles & Module Inventory

### 3.1 Profile Closures

Lower tiers never transitively import higher-tier modules. `tests/run_os_hal_modularity_test.aln` checks every closure recursively, runs deliberate negative forbidden-import probes, measures linked deltas on native ELF and `wasm32-web`, and runs the zero-crypto-edit diff check. Bare-metal hardware legs that are unavailable print `[SKIP]`.

- **`T0` (`embedded-min`)**:
  - *Includes*: `os_dev_access`, `os_hal_core`, `os_hal_uart`, `os_hal_gpio`, `os_time` (monotonic clock, MMIO/CMOS RTC, build floor), `os_power` (watchdog, reset), and `os_hal_psci` on AArch64 boards.
  - *Excludes (`0 B`)*: `os_hal_flash`, `os_hal_spi*`, `os_hal_i2c`, `os_hal_dma`, `os_rng`, `os_time_auth`, `os_hal_{fdt,acpi,pci,iommu,gic,nvme,xhci,hid}`, `os_hal_sim_*`, `crypto*`, `acr_tls*`, UI, browser, DB, touch.
- **`T1` (`embedded-io`)**:
  - *Includes*: `T0` plus `os_hal_spi`, `os_hal_i2c`, `os_hal_dma`, `os_hal_flash`, and the board's `os_hal_spinor` or `os_hal_spinand`; `os_hal_fdt` when the board boots with a DTB; `os_hal_gic` on AArch64 boards with a GICv3 (boards with other interrupt controllers run the `T1` drivers polled).
  - *Excludes*: `os_rng` (plain `T1` has no CSPRNG service because it links no crypto), `os_time_auth`, PCI, ACPI, IOMMU, NVMe, xHCI, HID, `crypto*`, UI.
- **`T1-Enc` / `T1-TLS`**:
  - *Includes*: `T1` plus `os_rng` and the crypto-owned DRBG; `T1-TLS` also links `os_time_auth` (Roughtime/NTS over the networking stack).
  - *Excludes*: PCI, ACPI, IOMMU, NVMe, xHCI, HID, UI.
- **`T2` (`server-hw`)**:
  - *Includes*: `T1-TLS` plus `os_hal_{fdt,acpi,pci,iommu,gic,psci,nvme}`.
  - *Excludes*: `os_hal_xhci`, `os_hal_hid`, UI, browser.
- **`T3-Wasm` (`desktop-wasm`)**:
  - *Includes*: `os_dev_access`, `os_time` and `os_power` through host bridges, `os_rng` over the host CSPRNG source, `examples/alien_os/web_hal_bridge.mjs`.
  - *Excludes (`0 B`)*: every bus, flash, platform and driver module.
- **`T3-HW` (`desktop-hw`)**:
  - *Includes*: `T2` plus `os_hal_xhci`, `os_hal_hid`.

### 3.2 Module Inventory, Imports & Wave R0 Caps

| Module | Allowed Imports | Cap |
| :--- | :--- | :---: |
| `lib/os_dev_access.aln` (23 extracted roots, `--caps none --strict-types`) | none | `1,300` |
| `lib/os_dev_profiles.aln` (`DevGrantSpec`, `BrokerGrantSpec`, source/partition tables, demo profiles) | `result`, `os_dev_access` | `700` |
| `lib/os_dev_cert.aln` (`AOSH1` encoder, builtin `sha256`, Lean cert emitter) | `result`, `str`, `os_dev_access`, `os_dev_profiles` | `700` |
| `lib/os_dev.aln` (Tier-1 typed broker wrappers: `TimeCap`, `RngCap`, `InputCap`, `PowerCap`) | `result`, `os_sys` | `800` |
| `lib/os_hal_core.aln` (`DevOutcome`, `BusOp` transducer executor, device registry, quarantine) | `result`, `os_sys`, `os_dev_access` | `1,200` |
| `lib/os_hal_uart.aln`, `lib/os_hal_gpio.aln` | `result`, `os_hal_core` | `600` each |
| `lib/os_hal_spi.aln`, `lib/os_hal_i2c.aln`, `lib/os_hal_dma.aln` | `result`, `os_hal_core` | `800` each |
| `lib/os_hal_flash.aln` (`FsBackend` adapter, `AOSEJ1` journal, blank certification, bad-block map) | `result`, `os_sys`, `os_dev_access`, `os_hal_core` | `1,800` |
| `lib/os_hal_spinor.aln`, `lib/os_hal_spinand.aln` (command sets, SFDP, qualification table) | `result`, `os_hal_core`, `os_hal_spi` | `1,000` each |
| `lib/os_time.aln` (time state machine, `TimePage`, MMIO and CMOS RTC drivers; I2C RTC adapters live in `os_hal_i2c`) | `result`, `os_dev_access`, `os_hal_core` | `1,000` |
| `lib/os_time_auth.aln` (Roughtime, NTS adapters) | `result`, `os_time`, `crypto` (read-only), networking broker API | `1,000` |
| `lib/os_rng.aln` (sources, health tests, accounting, DRBG binding) | `result`, `os_dev_access`, `os_hal_core`, crypto DRBG (read-only) | `1,000` |
| `lib/os_power.aln` (MMIO watchdog drivers, liveness, power transitions; the PCI i6300ESB adapter lives in `os_hal_pci`) | `result`, `os_dev_access`, `os_hal_core` | `1,000` |
| `lib/os_hal_fdt.aln`, `lib/os_hal_acpi.aln` (bounded parsers) | `result`, `os_hal_core` | `1,000` / `1,300` |
| `lib/os_hal_pci.aln`, `lib/os_hal_iommu.aln` (ECAM, isolation groups, MSI-X; VT-d and SMMUv3 tables and queues) | `result`, `os_dev_access`, `os_hal_core` | `1,300` / `1,800` |
| `lib/os_hal_gic.aln`, `lib/os_hal_psci.aln` | `result`, `os_hal_core` | `900` / `500` |
| `lib/os_hal_nvme.aln`, `lib/os_hal_xhci.aln`, `lib/os_hal_hid.aln` | `result`, `os_dev_access`, `os_hal_core` | `1,700` / `1,900` / `700` |
| `lib/os_hal_sim_flash.aln`, `lib/os_hal_sim_bus.aln`, `lib/os_hal_sim_plat.aln`, `lib/os_hal_sim_dev.aln` (test-only models: flash chips; UART/SPI/I2C/GPIO/DMA; PCI/VT-d/SMMUv3/GIC; NVMe/xHCI/HID) | `result`, `os_hal_core` | `1,600` / `1,400` / `1,800` / `1,900` |

Driver families never import each other: they compose through interface records defined in `os_hal_core` (`FlashChip`, `ClockSource`, `WatchdogOps`, `PlatformOps`, `LinkBackend`) that the boot image wires together, so for example `os_hal_flash` drives whichever `FlashChip` the board supplies and `os_power` resets the machine through the `PlatformOps` record (PSCI, ACPI or VMM port) without importing a platform module. The `os_hal_sim_*` models are excluded from every deployable profile by the negative-import gate.

### 3.3 Three-Layer Driver Architecture

Every driver splits into three layers so that the logic that decides is pure, testable and portable, and the code that touches hardware is tiny:

1. **Data plane (Typed Alien-S leaves)**: register access through `mmio-load-u32`/`mmio-put-u32!`/`mmio-*-u64`, `fence-acq`/`fence-rel`/`fence-seq`, ring producer/consumer updates and doorbells. Leaves are `noguard`, allocation-free and gated by `alien-ir-verify --strict-unpriv` on x86-64 and AArch64, emitted by `examples/alien_os/hal/hal_emit.aln` exactly like `kernel_emit.aln` and `net_emit.aln` today.
2. **Control plane (pure `--caps none` transducers)**: each driver is a total function `(DrvState, DevEvent) -> (DrvState', (list BusOp))` where `BusOp` is one of `MmioRd(win, off, width)`, `MmioWr(win, off, width, val)`, `Fence(kind)`, `WaitEvent(kind, deadline_us)`, `DelayUs(n)`, `DmaSync(iova, len, dir)`, and read results arrive as events. Initialization, enumeration, error recovery and every policy decision live here, so the identical code runs against the deterministic device models of Section 11 (with power cuts injectable between any two `BusOp`s) and against hardware.
3. **Effect adapter (thin)**: executes `BusOp` lists through layer-1 leaves inside a domain holding the matching `DevCap`s. On `T2`/`T3-HW` driver domains this requires the AlienOS PAL mapping handles of dependency `D4e` (Section 12).

Hot I/O paths (NVMe submission/completion, xHCI transfer events) run entirely in layer 1 over pre-validated ring memory; layer 2 handles setup and exceptions only.

---

## 4. Proven Device Access (`lib/os_dev_access.aln`)

### 4.1 Encodings

- **Capability kinds (`cap_kind`)**: `0 = MMIO`, `1 = PIO`, `2 = IRQ`, `3 = DMA`, `4 = CLASS` (device-class service endpoint), `5 = ADMIN` (kernel-only, never delegable, never granted to an untrusted domain).
- **Device classes (`dev_class`, `u16`)**: `1 BLOCK`, `2 FLASH`, `3 USB-HOST`, `4 INPUT`, `5 CLOCK`, `6 RNG`, `7 WATCHDOG`, `8 POWER`, `9 UART`, `10 SPI`, `11 I2C`, `12 GPIO`, `13 DMA-ENGINE`, `14 NIC`, `15 PCI-HOST`, `16 IOMMU`, `17 IRQCHIP`.
- **Operation mask (`op_mask`, 6-bit)**: `1 = READ` (register read; DMA: device may read memory), `2 = WRITE` (register write; DMA: device may write memory), `4 = MAP` (create DMA mappings), `8 = IRQ` (bind, mask, unmask, acknowledge), `16 = RESET` (function-level reset), `32 = ADMIN`.
- **Flags (`cap_flags`, 5-bit)**: `1 = ONESHOT`, `2 = SCOPED-DEV` (pinned to one discovered device instance; non-delegable to another instance), `4 = UNTRUSTED` (sticky), `8 = NO-ATS` (sticky; ATS/PRI/PASID stay disabled), `16 = REQUIRE-IR` (sticky; MSI requires interrupt remapping).
- **Frame kinds for DMA** (`frame_kind`): `0` driver-private frame owned by the caller, `1` frame lent by an application or service domain (subject to the DMA freeze rule), `2` kernel I/O buffer lent by the in-kernel AlienFS store or network broker, `3` anything else (kernel text/data, page tables, IOMMU tables, another device's rings, unlent frames): never mappable.

### 4.2 `DevOutcome` and the `FsBackend` Classification

Every state-changing device operation returns a 4-variant `(DevOutcome hst' res)`, aligned with `FsOutcome` and `NetOutcome`:

- **`DevOk`**: the command completed and its status verified.
- **`DevErrClean`**: rejected before any device command was issued (policy denial, validation failure, quarantine latched, power-fail warning). Zero device side effects; a `ONESHOT` cap is **not** burned because the burn point was not reached.
- **`DevErrReset`**: the burn point was crossed but the HAL can prove the command never reached the device (for example the controller was reset before the doorbell write, or the SPI transfer aborted before chip-select deassertion completed a command frame). `ONESHOT` stays burned.
- **`DevErrIndeterminate`**: the command may have executed (timeout after the doorbell, controller fatal status, power-fail after issue, partial SPI transfer ending on a byte boundary). `ONESHOT` stays burned; the caller must reconcile after recovery.

The extracted classifier `os-flash-outcome` (Root 22) maps low-level observations to this partition. For the AlienFS `FsBackend`, `DevErrClean` and `DevErrReset` are reported as the AlienFS **`"not-issued"`** class (definitive zero FS-visible media mutation) and `DevErrIndeterminate` as an **issued** failure (AlienFS Stage 3/Stage 4 handling); an uncorrectable read is the typed **`ErrEccFault`**. Theorem `H19` proves `not-issued` holds only when no command frame started. The exact token spelling is frozen jointly with the AlienFS `FsBackend` API freeze (dependency `D2`).

### 4.3 Lock Hierarchy, Reservation & Single-Owner Device Quarantine

- **HW-HAL chain**: **`DevCoordinator -> DevDeliveryGate -> DevQueueBarrier[dev, q] -> DmaMapLock -> IommuLock[unit] -> IrqChipLock -> HwRegLock[dev]`** (any path may skip locks; never invert).
- **Composition with AlienFS and networking**:
  1. Storage and network I/O enter HW-HAL while holding their own locks (`... -> Log/AOSB` and `... -> NicRingLock`), acquiring at most shared `DevDeliveryGate` and the locks below it. HW-HAL locks therefore rank strictly below `Log/AOSB` and `NicRingLock`.
  2. HW-HAL **never** acquires an AlienFS or networking lock or `DomainProvLock`, and never calls up into those subsystems while holding any HW-HAL lock. Completions are posted to driver event queues and delivered by IPC, never by callback under a lock.
  3. `DevCoordinator` is taken only by management paths (attach, detach, reset, quarantine, power transitions) that hold no subsystem lock.
  4. The DMA freeze (Section 7.3) is the one call made while a caller holds `DomainProvLock[d]`: it takes only `DmaMapLock -> IommuLock`, performs no device-command wait, and completes after a bounded IOMMU invalidation sync. `dev_dma_map` reads the owner's `hwm_cls`/`sinks_ceil` as a snapshot without `DomainProvLock`; the authoritative check is `dma_frozen[dom, gen]`, read under `DmaMapLock`, and a concurrent provenance rise is caught because the freeze serializes on `DmaMapLock` and unmaps every mapping of the owner's frames, including one installed an instant earlier.
  5. Brokers hold their state locks (`TimeStateLock`, `RngPoolLock`, `PowerStateLock`, `InputRouteLock`) only around pure updates, never across IPC, network or device I/O; the power broker calls the AlienFS and networking quiesce APIs with no HW-HAL lock held (Section 5.4).
- **Bounded waits**: every device wait has a deadline from the qualification table or device registers (for example `CAP.TO` for NVMe enable) and polls `dev.quarantine_pending`; either aborts the wait with `DevErrIndeterminate` (or `DevErrReset` when provably not issued), so quarantine never waits on a dead device.
- **Irrevocable reservation**: an I/O submission is reserved when it holds shared `DevDeliveryGate`, observes `dev.quarantined == 0 && dev.quarantine_pending == 0`, and holds `DevQueueBarrier[dev, q]`. Exclusive `DevDeliveryGate` drains all earlier reservations.
- **`enter-dev-quarantine(dev, held_locks)`**: (a) a caller already holding exclusive `DevDeliveryGate` reuses it; (b) otherwise it latches `dev.quarantine_pending = true` under its current guard (denying new reservations at once), releases every held HW-HAL lock below `DevDeliveryGate` in reverse order plus any shared `DevDeliveryGate`, acquires exclusive `DevDeliveryGate`, sets `dev.quarantined = true`, and then, in order: masks the device's MSI/MSI-X and INTx, clears PCI Command Bus-Master-Enable, switches the device's IOMMU context or stream table entry to abort, invalidates the IOTLB with a completion wait, and notifies the supervisor. Each step takes and releases its own lock (`HwRegLock`, `IrqChipLock`, `IommuLock`), so no two of them are ever nested out of order. The first detector (IOMMU fault interrupt, completion-status fault, watchdog, interrupt storm) is the single owner; later detectors observe `quarantined` and return. A quarantined device stays quarantined until the respawn protocol of Section 7.7 completes.

### 4.4 The 23 Mechanically Extracted Roots

All roots are pure scalar `fx*` functions with zero imports (`--caps none --strict-types`), at most 33 arguments, extracted with `_typed` companions by `build/alien-lean --roots` (a 30-argument scalar probe with cross-root calls extracts cleanly today). Every argument is range-checked inside the root so wrappers cannot pass a value the theorems do not cover.

```lisp
;; ---- Group A: device authority ----
;; 1. Depth-8 ancestor chain; identical semantics to os-acc-chain-alive.
(def os-dev-chain-alive ((depth i64) (h0 i64) (h1 i64) (h2 i64) (h3 i64)
                         (h4 i64) (h5 i64) (h6 i64) (h7 i64)) -> bool)

;; 2. Device capability lifecycle (all IDs/epochs in 1..ACC_MAX_ID; lease 0 = boot-lifetime).
(def os-dev-lifecycle-ok ((cap-active i64) (anc-alive i64) (cap-boot i64) (live-boot i64)
                          (cap-owner i64) (caller-dom i64) (cap-gen i64) (caller-gen i64)
                          (cap-dev-ep i64) (live-dev-ep i64) (cap-slot-ep i64) (live-slot-ep i64)
                          (now-ms i64) (lease-exp i64) (dev-quarantined i64)) -> bool)

;; 3. MMIO/PIO register access inside a granted window (req-op 1 READ or 2 WRITE; width 1/2/4/8).
(def os-dev-mmio-allowed-core (<15 lifecycle args of Root 2>
                               (cap-kind i64) (cap-ops i64) (req-op i64)
                               (win-len i64) (off i64) (width i64)) -> bool)

;; 4. Interrupt bind/mask/unmask/ack (MSI from an untrusted domain requires remapping).
(def os-dev-irq-allowed-core (<15 lifecycle args>
                              (cap-kind i64) (cap-ops i64) (vec-idx i64) (irq-count i64)
                              (is-msi i64) (ir-enabled i64) (cap-flags i64)) -> bool)

;; 5. IOMMU mapping of one frame range (frame-kind per Section 4.1; owner-* from DomainState).
(def os-dev-dma-map-allowed-core (<15 lifecycle args>
                                  (cap-kind i64) (cap-ops i64) (cap-flags i64)
                                  (iova-lo i64) (iova-hi i64) (iova i64) (len i64) (perm i64)
                                  (frame-kind i64) (frame-owner i64) (frame-holder i64)
                                  (owner-hwm i64) (owner-sinks-ceil i64) (owner-dma-frozen i64)
                                  (iommu-present i64)) -> bool)

;; 6. Monotonic derivation (no ONESHOT/ADMIN delegation; window, vectors and lease only shrink).
(def os-dev-derive-allowed-core (<15 lifecycle args of the parent>
                                 (p-kind i64) (c-kind i64) (p-ops i64) (c-ops i64)
                                 (p-off i64) (p-len i64) (c-off i64) (c-len i64)
                                 (p-irqs i64) (c-irqs i64) (p-flags i64) (c-flags i64)
                                 (p-depth i64) (c-depth i64) (c-lease i64)
                                 (target-untrusted i64) (dom-slots i64)) -> bool)

;; 7. Block-range confinement of one NVMe command (NLB 1..65536).
(def os-dev-blk-range-ok ((cap-lo i64) (cap-hi i64) (lba i64) (nlb i64) (ns-lbas i64)) -> bool)

;; 8. Input routing: SAK only to the shell, other events only to the focused live holder.
(def os-dev-input-route-ok ((dev-authorized i64) (dev-quarantined i64) (event-sak i64)
                            (target-dom i64) (focus-dom i64) (shell-dom i64)
                            (cap-active i64) (cap-owner i64) (cap-gen i64) (target-gen i64)
                            (cap-boot i64) (live-boot i64)) -> bool)

;; ---- Group B: brokers ----
;; 9. Accept one time sample (quality 0 FLOOR, 1 UNAUTH, 2 HOST-TRUSTED, 3 AUTH).
(def os-time-sample-ok ((cur-q i64) (cur-lo i64) (cur-hi i64) (floor i64)
                        (src-q i64) (s-lo i64) (s-hi i64) (quorum-ok i64)) -> bool)
;; 10-11. Merge an accepted sample into the interval (-1 on invalid input).
(def os-time-merge-lo ((cur-q i64) (cur-lo i64) (src-q i64) (s-lo i64) (floor i64)) -> i64)
(def os-time-merge-hi ((cur-q i64) (cur-hi i64) (src-q i64) (s-hi i64)) -> i64)
;; 12-13. Interval at elapsed-ms since the last update, widened by drift (ppm 0..1000).
(def os-time-lo-at ((lo i64) (elapsed-ms i64) (drift-ppm i64) (floor i64)) -> i64)
(def os-time-hi-at ((hi i64) (elapsed-ms i64) (drift-ppm i64)) -> i64)
;; 14. Conservative certificate validity over the whole uncertainty interval.
(def os-time-cert-ok ((q i64) (now-lo i64) (now-hi i64) (not-before i64) (not-after i64)
                      (min-q i64)) -> bool)
;; 15-16. SP 800-90B repetition count and adaptive proportion tests (-1 = failure or invalid).
(def os-rng-rct-next ((count i64) (same i64) (cutoff i64)) -> i64)
(def os-rng-apt-next ((count i64) (pos i64) (match i64) (window i64) (cutoff i64)) -> i64)
;; 17. Release gate for DRBG output.
(def os-rng-release-ok ((assessed-bits i64) (min-bits i64) (healthy-srcs i64)
                        (reseed-ctr i64) (reseed-max i64) (drbg-epoch i64) (live-epoch i64)
                        (drbg-boot i64) (live-boot i64) (quarantined i64)) -> bool)
;; 18-19. Watchdog client liveness and the no-zombie pet rule.
(def os-wdt-client-alive ((now-ms i64) (last-hb-ms i64) (period-ms i64) (grace-ms i64)) -> bool)
(def os-wdt-pet-ok ((crit-total i64) (crit-alive i64) (tick-advanced i64) (powerd-alive i64)
                    (transition-pending i64) (quarantined i64)) -> bool)
;; 20. Power transition (kind 1 REBOOT, 2 POWEROFF, 4 CPU-ON, 8 CPU-OFF).
(def os-power-transition-ok ((cap-active i64) (cap-owner i64) (caller-dom i64) (cap-gen i64)
                             (caller-gen i64) (cap-boot i64) (live-boot i64)
                             (cap-oneshot i64) (oneshot-required i64) (kind i64) (kind-mask i64)
                             (fs-quiesced i64) (devs-quiesced i64) (force i64)) -> bool)

;; ---- Group C: raw flash ----
;; 21. Legality of one low-level flash command (op 1 READ, 2 PROGRAM, 3 ERASE, 4 INVALIDATE-PROGRAM).
(def os-flash-op-ok ((op i64) (off i64) (len i64) (erase-blk i64) (prog-unit i64) (part-size i64)
                     (part-off i64) (wp-lo i64) (wp-hi i64) (blank-cert i64) (reprog-ok i64)
                     (in-erase i64) (power-fail i64) (quarantined i64) (read-only i64)) -> bool)
;; 22. Outcome classifier: 0 OK, 1 NOT-ISSUED, 2 INDETERMINATE, 3 ECC-FAULT (reads), -1 invalid.
(def os-flash-outcome ((op i64) (started i64) (completed i64) (status-ok i64)
                       (timed-out i64) (ecc-uncorr i64)) -> i64)
;; 23. Blank certification of one program unit (blk-state 0 FRESH, 1 OPEN, 2 PENDING, 3 BAD).
(def os-ej-blank-cert ((reads-erased i64) (ecc-clean i64) (blk-state i64)
                       (unit-idx i64) (cert-from i64) (units-per-blk i64)) -> bool)
```

Normative details the roots enforce (and the theorems state):

- **Root 2**: lease semantics are identical to `os-acc-lease-ok` (`lease_exp = 0` means boot lifetime; `lease_exp > 0` requires `1 <= now_ms <= lease_exp`); every ID and epoch in `1..ACC_MAX_ID`; every flag argument in `{0, 1}`.
- **Root 3**: `cap_kind in {0, 1}`, `req_op in {1, 2}`, `(cap_ops & req_op) == req_op`, `width in {1, 2, 4, 8}`, `off % width == 0`, `0 <= off <= win_len - width`, `1 <= win_len <= ACC_MAX_ID`.
- **Root 4**: `cap_kind == 2`, `(cap_ops & 8) == 8`, `1 <= irq_count <= 2048`, `0 <= vec_idx < irq_count`, and `is_msi == 1 && (cap_flags & 20) != 0 => ir_enabled == 1` (an untrusted or `REQUIRE-IR` grant never gets an unremapped MSI).
- **Root 5**: `cap_kind == 3`, `(cap_ops & 4) == 4`, `perm in {1, 2, 3}` with `(cap_ops & perm) == perm`, `iova` and `len` 4 KiB aligned, `iova_lo <= iova`, `len <= iova_hi - iova`, `frame_holder == caller_dom`, `frame_kind in {0, 1, 2}`, `frame_kind == 0 => frame_owner == caller_dom`, `frame_kind == 2 => frame_owner == 1`, `frame_kind == 1 => owner_hwm <= 1 && owner_sinks_ceil == 63 && owner_dma_frozen == 0`, and `(cap_flags & 4) == 4 => iommu_present == 1`.
- **Root 6**: `(p_flags & 1) == 0`, `p_kind != 5`, `c_kind == p_kind`, `(c_ops & p_ops) == c_ops`, `p_off <= c_off`, `c_len <= p_len - (c_off - p_off)`, `c_irqs <= p_irqs`, `(c_flags & (p_flags & 30)) == (p_flags & 30)`, `target_untrusted == 1 => (c_flags & 12) == 12`, `c_depth == p_depth + 1 <= 8`, `0 <= c_lease` with `lease-exp == 0 || (1 <= c_lease <= lease-exp)`, `dom_slots < 128`.
- **Root 9**: `cur_q in {0..3}`, `src_q in {1, 2, 3}` (the floor is not a sample); `src_q < cur_q` is rejected (no downgrade), so `src_q == 1` is accepted only when `cur_q <= 1`; `src_q == 3` requires `quorum_ok == 1`; `src_q == cur_q` requires overlap `s_lo <= cur_hi && cur_lo <= s_hi`; `src_q > cur_q` replaces the interval; always `0 <= s_lo <= s_hi <= ACC_MAX_ID` and `s_hi >= floor`.
- **Roots 10-11**: an upgrade (`src_q > cur_q`) yields `[max(s_lo, floor), s_hi]`; an equal-quality sample yields the intersection `[max(cur_lo, s_lo, floor), min(cur_hi, s_hi)]`.
- **Roots 12-13**: with `d = ceil(elapsed_ms * drift_ppm / 10^6)` (`0 <= elapsed_ms <= 2^42`, `0 <= drift_ppm <= 1000`, so every product stays below `2^52`), `lo_at = max(floor, lo + elapsed_ms - d)` and `hi_at = hi + elapsed_ms + d`, returning `-1` if any result would exceed `ACC_MAX_ID`.
- **Roots 15-16**: `2 <= cutoff <= 65,535` and `1 <= count < cutoff` for the RCT; for the APT `2 <= window <= 4,096`, `2 <= cutoff <= window`, `1 <= count < cutoff`, `1 <= pos < window`, and the result packs `new_count + 65,536 * new_pos`; at `pos + 1 == window` the result is `0`, meaning the next sample becomes the new reference.
- **Root 17**: `min_bits >= 256`, `1 <= reseed_max <= 2^48`, epochs and boots in `0..ACC_MAX_ID`.
- **Root 21**: every range lies inside `[0, part_size)` without overflow and its absolute image `[part_off + off, part_off + off + len)` is disjoint from `[wp_lo, wp_hi)`; `PROGRAM` needs `prog_unit`-aligned `off`/`len`, `blank_cert == 1`, `read_only == 0`, `power_fail == 0`, `quarantined == 0`; `ERASE` needs `off % erase_blk == 0`, `len == erase_blk`, `read_only == 0`, `power_fail == 0`, `quarantined == 0`; `INVALIDATE-PROGRAM` (programming `0x00` over already programmed units, `prog_unit`-aligned) is legal **only** with `in_erase == 1` and `reprog_ok == 1` (a certified non-ECC NOR device inside the journaled erase of Section 6.2).
- **Root 22**: inputs are valid iff every flag is in `{0, 1}`, `op in {1, 2, 3, 4}`, `completed == 1 => started == 1`, `status_ok == 1 => completed == 1`, and `ecc_uncorr == 1 => op == 1 && completed == 1`. Then `NOT-ISSUED` iff `started == 0`; `OK` iff `started == completed == status_ok == 1 && timed_out == 0 && ecc_uncorr == 0`; `ECC-FAULT` iff `op == 1 && ecc_uncorr == 1`; every other valid combination is `INDETERMINATE`.
- **Root 23**: `true` iff `reads_erased == 1`, `ecc_clean == 1`, `blk_state in {0, 1}`, `1 <= units_per_blk <= 2^32`, `0 <= cert_from <= units_per_blk`, `cert_from <= unit_idx < units_per_blk`, and `blk_state == 0 => cert_from == 0`. The wrapper computes `cert_from` by the rules of Section 6.2.

### 4.5 Lean 4 Safety Theorems (`bench/verify/os/OsDevAccessSafety.lean`)

Every theorem carries explicit `inFix61` hypotheses on every `Int` parameter and is stated over the extracted `_typed` functions; `OsDevAccessObligations.lean` checks statement-type compatibility; `0 sorry`, `-DwarningAsError=true`, name-matched `#print axioms` on every public theorem.

| Theorem | Statement (over `OsDevAccessExtracted`) |
| :--- | :--- |
| **`H1_dev_lifecycle_deny`** | If `cap_active != 1`, `anc_alive != 1`, any of boot/owner/generation/device-epoch/slot-epoch differs from live, the lease is expired, or `dev_quarantined != 0`, then Roots 2-6 return `false`. |
| **`H2_chain_alive_exact`** | Root 1 is `true` iff `0 <= depth <= 8`, every hop below `depth` is `31` and every hop at or past `depth` is `0` (the same characterization as `os-acc-chain-alive`). |
| **`H3_mmio_window_confinement`** | Root 3 `true` implies the Root 3 conditions of Section 4.4, in particular `off + width <= win_len` without overflow. |
| **`H4_irq_remap_required`** | Root 4 `true` implies `0 <= vec_idx < irq_count` and (`is_msi == 1 && (cap_flags & 20) != 0`) `=> ir_enabled == 1`. |
| **`H5_dma_frame_confinement`** | Root 5 `true` implies `frame_holder == caller_dom`, `frame_kind in {0, 1, 2}`, IOVA containment and alignment, `perm` within `cap_ops`, and untrusted `=> iommu_present == 1`. |
| **`H6_dma_freeze_alignment`** | Root 5 `true` and `frame_kind == 1` imply `owner_hwm <= 1`, `owner_sinks_ceil == 63` and `owner_dma_frozen == 0` (the AlienFS Section 3.1 rule). |
| **`H7_dev_derive_monotonic`** | Root 6 `true` implies every Root 6 condition of Section 4.4 (no `ONESHOT`/`ADMIN` delegation, kind equality, op/window/vector/lease narrowing, sticky flags, untrusted `=> UNTRUSTED|NO-ATS`, depth and slot bounds). |
| **`H8_blk_range_confinement`** | Root 7 `true` implies `cap_lo <= lba`, `nlb <= cap_hi - lba`, `cap_hi <= ns_lbas` and `1 <= nlb <= 65536`. |
| **`H9_input_trusted_path`** | Root 8 `true` implies `dev_authorized == 1`, `dev_quarantined == 0`, a live cap held by `target_dom`, and (`event_sak == 1 => target_dom == shell_dom`), (`event_sak == 0 => target_dom == focus_dom`). |
| **`H10_time_no_downgrade_no_conflict`** | Root 9 rejects every `src_q < cur_q`, every `src_q == 1` with `cur_q >= 2`, every `src_q == 3` without quorum, and every disjoint same-quality sample. |
| **`H11_time_floor_monotone`** | Every non-negative result of Root 10 is `>= floor`, and `>= cur_lo` when `src_q == cur_q`; every non-negative result of Root 12 is `>= floor` and non-decreasing in `elapsed_ms`. |
| **`H12_time_interval_sound`** | When Root 9 accepts a sample (with `floor <= cur_hi` for equal quality), Root 10 `<=` Root 11; for the same `elapsed_ms` and `drift_ppm`, Root 12 `<=` Root 13 whenever `lo <= hi` and `floor <= hi`. |
| **`H13_cert_conservative`** | Root 14 `true` implies `q >= min_q >= 2`, `not_before <= now_lo` and `now_hi <= not_after`. |
| **`H14_rng_health_exact`** | Root 15 returns `-1` exactly when `same == 1 && count + 1 >= cutoff` (valid inputs), else the next count; Root 16 returns `-1` exactly when `count + match >= cutoff`, and resets to `0` at `pos + 1 == window`. |
| **`H15_rng_release_gate`** | Root 17 `true` implies `assessed_bits >= min_bits >= 256`, `healthy_srcs >= 1`, `reseed_ctr < reseed_max`, equal epochs, equal boots and `quarantined == 0`. |
| **`H16_wdt_no_zombie_pet`** | Root 19 `true` implies `crit_alive == crit_total`, `tick_advanced == 1`, `powerd_alive == 1`, `transition_pending == 0`, `quarantined == 0`; Root 18 is `true` iff `last_hb_ms <= now_ms` and `now_ms - last_hb_ms <= period_ms + grace_ms`. |
| **`H17_power_oneshot_quiesce`** | Root 20 `true` implies a live cap held by the caller, `kind` a single bit of `kind_mask`, `oneshot_required == 1 => cap_oneshot == 1`, and (`fs_quiesced == 1 && devs_quiesced == 1`) or (`force == 1 && caller_dom == 1 && kind in {1, 2}`). |
| **`H18_flash_program_discipline`** | Root 21 `true` implies every Root 21 condition of Section 4.4; in particular `PROGRAM => blank_cert == 1` and `INVALIDATE-PROGRAM => in_erase == 1 && reprog_ok == 1`, and no command overlaps `[wp_lo, wp_hi)`. |
| **`H19_not_issued_exact`** | Root 22 returns `1` iff `started == 0` (valid inputs); `0` implies `started == completed == status_ok == 1`, `timed_out == 0`, `ecc_uncorr == 0`; `3` implies `op == 1`. |
| **`H20_blank_cert_conservative`** | Root 23 `true` implies `reads_erased == 1`, `ecc_clean == 1`, `blk_state in {0, 1}` and `cert_from <= unit_idx < units_per_blk`; a `PENDING` or `BAD` block, or any unit below `cert_from`, is never certified. |

**Non-vacuity witnesses** `HW1..HW6`: `HW1` an NVMe `blk_drv` mapping of a driver-private frame inside its IOVA window is allowed; `HW2`/`HW3` the same mapping of a lent frame is allowed at `owner_hwm = 1, owner_sinks_ceil = 63` and denied at `owner_hwm = 2` (paired, identical otherwise); `HW4` an authenticated Roughtime sample upgrades an `UNAUTH` interval and a certificate valid across the merged interval passes Root 14; `HW5` Root 17 releases after `256` assessed bits from one healthy source in the live epoch; `HW6` a `ONESHOT` reboot with both quiesce flags is allowed while the identical request with `fs_quiesced = 0, force = 0` is denied.

### 4.6 `AOSH1` Policy Fingerprint, Boot Binding & Demo Profiles

- **Contents**: device grants (`DevGrantSpec`), broker grants (`BrokerGrantSpec`), time sources, entropy sources, watchdog clients and storage partitions (Appendix A, wire layout in Appendix B.1). `aosh1 = sha256(AOSH1_wire)` with the builtin `sha256`.
- **Validation (boot minter and `os_dev_cert`, fail closed with `ERR_ARG`)**: every untrusted grant carries `UNTRUSTED|NO-ATS` (`flags & 12 == 12`), never `cap_kind == 5` and never `op_mask & 48`; every untrusted `IRQ` grant carries `REQUIRE-IR`; every `DMA` grant has a non-empty 4 KiB-aligned window; one `untrusted` value per `dom_id`; no grant to `dom_id` outside `2..ACC_MAX_ID`; duplicate sort keys rejected; partition ranges disjoint and outside every write-protected range; the device flag `ONESHOT` is never set on a boot grant (one-shot caps are minted at runtime), while broker grants may carry `ONESHOT-REQUIRED` (Section 5.1).
- **Device binding**: grants name match rules, not topology. At boot, discovery (Section 7) binds each `SCOPED-DEV` grant to the first matching device in ascending ECAM order (PCI) or DTB order, and records the bound instance IDs in the boot-local audit log. A grant that matches nothing mints nothing.
- **Cross-manifest invariant (checked at boot once `AOSP1`/`AOSN1` tables exist)**: driver domains (`untrusted == 1` in the `32..47` range) hold zero AlienFS `AppGrantSpec` rows and zero `NetGrantSpec` rows, so their only output is IPC to their broker.
- **Certified manifest properties (`AlienOsDevCert.lean`)**: `manifest_untrusted_drivers_need_iommu` (every untrusted grant has `NO-ATS`, every untrusted IRQ grant has `REQUIRE-IR`), `manifest_no_admin_to_untrusted`, `manifest_files_zero_device_grants` (`dom=3`), `manifest_alienpic_zero_device_grants` (`dom=6`), `manifest_browser_tab_zero_device_grants` (`dom=8`), `manifest_power_requires_oneshot` (every `POWER` broker grant has `flags & 1`), and the pinned digests below as named constants.
- **Canonical demo profiles (golden vectors, Appendix C.1)**:
  - **`T3-HW` x86-64** (`aosh1_demo_t3hw`, 1,021 B): `blk_drv` (`dom=40`, untrusted) holds an MMIO grant on the NVMe BAR0 (PCI class `0x010802`, `0x4000` B), two remapped MSI-X vectors and a 64 MiB DMA window; `usb_drv` (`dom=41`, untrusted) holds the xHCI BAR0 (class `0x0C0330`, 64 KiB), one vector and a 16 MiB DMA window; `files`, `alien-pic` and `browser-chrome` hold time, RNG and (except `files`) input broker grants; `browser-tab-0` holds coarse untrusted time and a 64 KiB/s RNG quota and **zero device or input grants**; `init` alone may request reboot or power-off, always `ONESHOT`; the AlienFS store partition is 256 MiB of NVMe namespace 1 with `512 B` program units and `TWO-PHASE` erase.
  - **`T1-Enc` AArch64 SPI-NOR board** (`aosh1_demo_t1enc`, 330 B): every driver is kernel-resident (`dom=1`, zero device grants); a 6 MiB AlienFS partition at `0x100000` on an 8 MiB non-ECC NOR with `JOURNALED-ATOMIC` erase evidence (writable once `D2` ratifies that class, read-only before), a 1 MiB HAL-reserved journal and spare region, the bootloader range `[0, 0x100000)` write-protected; a raw-byte TRNG credited at 2 bits per byte with RCT cutoff `11` and APT cutoff `177` (`W = 512`).

---

## 5. Universal Device Brokers

### 5.1 Broker Model

- A broker is a trusted service with one pure decision core (Group B roots plus wrappers) and tier-specific adapters. On `T0`/`T1` brokers are kernel-resident modules of the single image (`dom=1`); on `T2`/`T3-HW` they are Ring-3 domains (`33..36`) holding only the device caps their adapters need; on `T3-Wasm` they run in the kernel worker over `web_hal_bridge.mjs`. The decision code is byte-identical across tiers.
- Applications reach brokers only through broker capabilities minted at boot from `BrokerGrantSpec` (`TimeCap`, `RngCap`, `InputCap`, `PowerCap`) and exchanged over Layer-0 IPC channels (`sys-ipc-send-move`); no new Layer-0 syscall is added. Broker caps are non-delegable in v1 (depth 0, revoked with the holder's generation). The app-facing typed wrappers live in a new Tier-1 module `lib/os_dev.aln` so `lib/os.aln` is untouched.
- **`BrokerGrantSpec` encoding**: `broker` `1 TIME` (ops `1 READ-MONO`, `2 READ-WALL`, `4 SET`), `2 RNG` (op `1 READ`; `quota` = bytes per second), `3 INPUT` (op `1 RECEIVE-FOCUSED`), `4 POWER` (ops `1 REBOOT`, `2 POWEROFF`, `4 CPU-ON`, `8 CPU-OFF`); `flags` `1 ONESHOT-REQUIRED`, `4 UNTRUSTED`, `32 COARSE` (time only); `quota = 0` means no rate limit for brokers other than `RNG`, where `0` means no access.
- Every broker request returns a `DevOutcome`. A grant with `ONESHOT-REQUIRED` only entitles its holder to receive one-shot request caps: each request must present a `ONESHOT` cap minted for that single request by the trusted shell's confirmation path (the AlienFS Photo Picker pattern) or by the kernel itself, and the broker burns it immediately before the side effect (power transition, manual time set).

### 5.2 Trusted Time & Authenticated Time (`os_time`, `os_time_auth`)

- **Clocks**: one boot-local monotonic microsecond clock `mono_us` (`>= 1` after boot, 52-bit exact, about 142 years) derived by Typed Alien-S leaves from the invariant TSC (frequency from CPUID leaf `0x15` or the VMM-provided `tsc_khz`, as the SMP guest already does), the Arm generic timer (`CNTVCT_EL0`/`CNTFRQ_EL0`), or the host on `T3-Wasm`. AlienFS leases use `now_ms = max(1, floor(mono_us / 1000))` (so `now_ms >= 1` after boot as AlienFS requires), never wall time, so a wall-clock step can never revive a lease.
- **Wall-time model**: the broker keeps `TimeState(boot_id, quality, base_mono_us, utc_lo_ms, utc_hi_ms, floor_ms, drift_ppm, epoch)`. Queries return the interval `[lo_at, hi_at]` of Roots 12-13 at the current `elapsed_ms`; `lo_at` never goes below the floor and never decreases while the quality level is unchanged (`H11`); an upgrade to a higher quality may move it, because the lower-quality interval was not trustworthy. Only samples of quality `>= 2` raise the floor (`floor_ms = max(floor_ms, lo)`), so a wrong RTC can never push the floor into the future.
- **Sources (quality)**:
  - `0 FLOOR`: the build-time floor pinned in the image plus the persisted authenticated floor (on `T1`+ an AlienFS object in a `timed`-owned Space, written at most once per minute and only upward; `T0` uses the build floor only).
  - `1 UNAUTH`: CMOS RTC, PL031 or I2C RTC chips. Accepted only while no authenticated source has been seen in this boot (`H10`).
  - `2 HOST-TRUSTED`: `T3-Wasm` host clock (the browser host is in the `T3-Wasm` TCB).
  - `3 AUTH`: Roughtime responses verified with read-only `ed25519-verify` and `sha512` against server keys pinned in `AOSH1`, or NTS (RFC 8915) once its crypto dependencies land (`D5`). A sample's interval is the server's midpoint plus or minus its radius plus half the round-trip time. `quorum_ok == 1` requires overlapping intervals from a strict majority of the configured `AUTH` sources (one source configured means one suffices).
- **Bootstrap without circularity**: authenticated sources are pinned by key (Roughtime) or by SPKI (NTS-KE with the networking `TLS13-PINNED` mode), so validating them never needs the current time.
- **Secure-time consumer contract**: certificate validation (networking TLS) uses Root 14 with `min_q = 3` on `T1-TLS`/`T2`/`T3-HW` and `min_q = 2` on `T3-Wasm`: a certificate passes only if valid across the entire uncertainty interval. Until authenticated time exists, pinned-key connections still work and CA-validated connections fail closed.
- **`TimePage` (`AOSTP1`, Appendix B.3)**: a read-only page mapped into each `TimeCap` holder, updated by the broker under a seqlock (requires the S2 atomics, `D4b`), so reads cost a few loads and no IPC. Untrusted domains (`COARSE` flag) share a page with no raw counter fields, 1 ms quantization and `base_mono_us` advanced by the kernel tick; it is effective only together with disabling direct counter access for those domains (`CR4.TSD`, `CNTKCTL_EL1.EL0VCTEN = 0`, dependency `D4f`).
- **Manual set**: `TimeCap` op `SET` is supervisor-only, `ONESHOT`, accepted as a `UNAUTH` sample, and can never lower the floor.

### 5.3 Hardware Entropy & CSPRNG Broker (`os_rng`)

- **Ownership split**: HW-HAL owns entropy **sources**, per-source health tests, entropy accounting, reseed scheduling and the release gate (Root 17). The crypto owners own the **DRBG** (instantiate, reseed, generate, uninstantiate), conditioning, zeroization, and the AlienOS binding of `sys-random-bytes`/`rt_pal_getrandom` (`D5`). `os_rng` imports the DRBG read-only and never implements a cryptographic primitive.
- **Sources (`kind`)**: `1 CPU-SEED` (`RDSEED`, `RNDRRS`), `2 CPU-RAND` (`RDRAND`, `RNDR`), `3 VIRTIO-RNG`, `4 MMIO-TRNG` (SoC TRNG with a per-board descriptor), `5 TPM2` (reserved), `6 BOOT-SEED` (DTB `/chosen/rng-seed`), `7 HOST-CSPRNG` (`crypto.getRandomValues` on `T3-Wasm`, `getrandom` when hosted), `8 JITTER` (reserved, uncredited). Each source carries a manifest credit in millibits per sample; unassessed sources are mixed with credit `0`.
- **Instruction sources**: `RDSEED`/`RDRAND` retry at most 10 times per word with a pause between attempts and report failure on the carry flag; `RNDR`/`RNDRRS` are used only when `ID_AA64ISAR0_EL1.RNDR` says so and report failure through `NZCV`. Conditioned outputs get a stuck-output check (RCT with cutoff `2` on 64-bit words); raw noise sources get the full SP 800-90B Section 4.4 RCT (`C = 1 + ceil(20 / H)`) and APT (`C = 1 + CRITBINOM(W, 2^-H, 1 - 2^-20)`, `W = 512`) through Roots 15-16. A failing source is marked unhealthy for the rest of the boot.
- **Release gate (Root 17, `H15`)**: no byte leaves the DRBG until it holds at least 256 assessed bits from at least one healthy source, the reseed counter is below its limit, and `drbg_epoch == live_epoch` and `drbg_boot == live_boot`.
- **Snapshot and clone safety**: `live_epoch` is the VMM restore-generation counter, a value the guest can read at any time and that the VMM increments on every warm reset or snapshot restore (dependency `D4g`; `0` where no VMM provides it). `entropyd` re-reads it before every release, so after a restore the gate closes and the DRBG reseeds from fresh source output before any byte is released; `live_boot` covers reboots. Hypervisors that do not provide the counter are a residual risk (Section 1.2).
- **Service**: `RngCap` `READ n` (`1 <= n <= 65,536` per request, per-domain byte quota from `BrokerGrantSpec`); the DRBG runs inside `entropyd` on `T2`/`T3-HW` and inside the kernel on `T1-Enc`/`T1-TLS`.

### 5.4 Watchdog & Power Broker (`os_power`)

- **Hardware watchdogs** (kernel-resident register access on every tier, so a dead broker cannot keep the system alive): Arm SBSA Generic Watchdog (refresh and control frames from the DTB), Arm SP805, BCM2835 PM watchdog, and the PCI i6300ESB on x86-64 virtual machines. Intel iTCO is a later addition. Default timeout `30 s`, petted at most every `10 s`.
- **Client liveness**: every client domain listed in the manifest sends an IPC heartbeat each `period_ms` (driver default `500 ms`, matching the networking driver watchdog; broker default `1000 ms`). Root 18 judges liveness. A missed heartbeat triggers the client's action: `1 RESTART-DOMAIN` (through `svc-domain-begin-crash`) or `2 SYSTEM-RESET` (stop petting at once). A missed **critical** client also counts against Root 19, so the hardware watchdog resets the system unless the restarted client heartbeats again within one hardware timeout.
- **No zombie petting (Root 19, `H16`)**: the kernel pets the hardware watchdog only if every critical client is alive, the kernel tick advanced since the previous pet, `powerd` itself is alive, no power transition is pending and the broker is not quarantined. A hung kernel, a hung `powerd` or a stuck shutdown therefore ends in a hardware reset, which AlienFS and `AOSEJ1` treat exactly like a power loss.
- **Power transitions (Root 20, `H17`)**: `REBOOT`, `POWEROFF`, `CPU-ON`, `CPU-OFF`.
  1. Validate and burn the shell-minted `ONESHOT` `PowerCap` (Section 5.1); set `transition_pending` (pets stop, so the whole shutdown must finish within one watchdog timeout).
  2. With no HW-HAL lock held, call the AlienFS quiesce API (flush dirty log tails, wait for in-flight publications, refuse new mutations; dependency `D2`) and the networking quiesce API.
  3. Under exclusive `DevCoordinator`: NVMe normal shutdown (`CC.SHN = 01b`, wait `CSTS.SHST = 10b`), xHCI halt, wait flash idle, write the `AOSEJ1` `CLEAN` record (after which the flash layer refuses every program and erase), disable bus mastering, disable the IOMMUs.
  4. Issue the platform action: PSCI `SYSTEM_RESET`/`SYSTEM_OFF` on Arm64; on x86-64 the FADT `RESET_REG`, then the `0xCF9` reset control, then a triple fault; power-off through the FADT `SLEEP_CONTROL_REG` on hardware-reduced ACPI, else `PM1a_CNT` with the `\_S5` sleep type from the bounded decoder of Section 7.1, else the AlienOS VMM shutdown port; `CPU-ON`/`CPU-OFF` through PSCI or INIT-SIPI-SIPI.
  5. A quiesce timeout lets only the kernel itself (`caller_dom == 1`) force `REBOOT`/`POWEROFF`, without writing `CLEAN`.
- **Power-fail warning** (boards with a brown-out interrupt): on assertion the flash layer refuses every new program or erase with `DevErrClean` (`not-issued`), so a dying board never starts a flash command it cannot finish.

---

## 6. Embedded `T0`/`T1` HAL

### 6.1 Bus Drivers & DMA Without an IOMMU

- **UART**: PL011 and 16550 (MMIO; port-I/O 16550 needs the `D4a` intrinsics), polled console in `T0`, interrupt-driven FIFOs in `T1`, and SLIP framing as a networking link backend.
- **SPI**: PL022, DesignWare APB SSI, BCM2835 SPI0; programmed-I/O and DMA transfer modes; explicit chip-select control so the flash layer knows when a command frame completed.
- **I2C**: DesignWare I2C and BCM2835 BSC with bounded clock-stretching waits (`ERR_DEV_TIMEOUT`); used for RTC and sensor devices.
- **GPIO**: PL061 and BCM2835 GPIO (direction, level, edge interrupts); `GpioCap` pins are granted individually.
- **Discovery**: DTB `compatible` strings (Section 7.1) or a static board descriptor compiled into the image.
- **DMA engines without an IOMMU**: only the kernel programs DMA controllers, and every descriptor passes the wrapper check `os-dev-dma-desc-ok` (source and destination inside kernel-owned bounce buffers or a device FIFO address from the board descriptor, lengths within bounds, no overlap with page tables or kernel text) before the controller is started. Applications never receive a `DMA` cap on such platforms.
- **Non-coherent DMA** (common on embedded SoCs): DMA buffers are cleaned before device reads and invalidated after device writes with cache maintenance by virtual address plus `dsb` (`D4a`); on cache-coherent platforms these are no-ops recorded in the transducer trace.

### 6.2 Raw-Flash `FsBackend`: the `AOSEJ1` Flash Journal

AlienFS requires that an interrupted erase never leaves an older slot `VALID` while a newer one reads `BLANK`, and that `is-range-blank` certifies a range only if it is genuinely safe to program. Raw NOR and NAND give neither: an interrupted erase can leave marginal cells that read `1`, and an interrupted program can leave cells that read `0xFF` but are not erased. `os_hal_flash` closes both gaps with a small journal kept outside the AlienFS partition (the manifest's `HAL-RESERVED` region):

- **Records** (Appendix B.2; 32-byte header, optional CRC-protected payload, stride `32` on NOR and one page on NAND): `1 FORMAT`, `2 INTENT(blk)`, `3 DONE(blk)`, `4 PROG(blk)`, `5 CLEAN`, `6 ROTATE` (with a snapshot payload), `7 BAD(phys)`, `8 REMAP(logical, phys)`. `seq` increases by exactly one per new record, `1 <= seq <= ACC_MAX_ID`. A record slot is programmed once and read back; a failed append is retried with the **same** record in the next slot, so replay accepts a byte-identical duplicate of the previous record and rejects a different record with a reused `seq` (`ERR_CORRUPT`). A torn slot is skipped, never rewritten; after an unclean mount the first slot after the last valid record is also skipped.
- **Serial, ascending programs**: the HAL issues flash commands one at a time per chip and waits for each to complete; inside an AlienFS block, programs are issued at strictly ascending offsets (the AlienFS log and superblock writers only append, and `write-key-block` starts at offset `0` of a freshly erased block). At any instant at most one program is in flight per chip.
- **Per-block state**: `FRESH` (`DONE` and no later `PROG`), `OPEN` (a `PROG` after its last `DONE`), `PENDING` (`INTENT` without `DONE`), `BAD`.
- **Journaled crash-atomic erase** of logical block `X`: (1) append `INTENT(X)` and read it back (a failure here is `DevErrClean`: the FS-visible block is untouched); (2) on a re-program-certified non-ECC NOR device, program `0x00` over every programmed unit of `X` (the AlienFS-sanctioned invalidate-before-erase, Root 21 `INVALIDATE-PROGRAM`); (3) erase and check the status; (4) append `DONE(X)` and read it back. Only then does `erase-block` return `DevOk`, so AlienFS never programs `X` before `DONE(X)` is durable. A failure after step (1) is `DevErrIndeterminate`; a failed `DONE` append rotates the journal, and if that also fails the device is quarantined read-only.
- **`PROG` before every block switch**: before a program into block `X`, if the most recent `PROG` record does not name `X`, the HAL appends `PROG(X)` and reads it back; consecutive programs into the same block need no record. Because programs are serial, every program into a block other than the one named by the last durable `PROG` had completed before that `PROG` was written, so **after a power loss only the block named by the last durable `PROG` can hold an in-flight program**. A `FRESH` block provably never received a program attempt.
- **Programmed-page marker (NAND)**: every page the HAL programs carries a `0x00` marker byte at a per-part ECC-protected user spare offset (from the qualification table, never the factory bad-block marker byte), written by the same program operation, so a programmed page never reads erased whatever its data.
- **`cert_from` (per block, in program units; units below it are never certified)**:
  - `FRESH`: `0`.
  - `OPEN`, at a **clean** mount (no program was in flight): NAND, the page after the last marked page; non-ECC NOR, the byte after the last non-blank byte (any later byte is unprogrammed or was programmed with `0xFF` data, which leaves the cells erased, so programming it is safe).
  - The block named by the last `PROG`, at an **unclean** mount: NAND, `last_marked + 2` pages with `last_marked = -1` when no page is marked (the page after the last marked one may hold the interrupted program); non-ECC NOR, `units_per_blk` (nothing in that block is certified until it is erased, because the interrupted program may sit anywhere after the last completed one). Every other `OPEN` block uses the clean rule.
  - During a boot, each issued program raises `cert_from` of its block to the end of that program (RAM).
  - `PENDING` and `BAD`: never certified (Root 23).
- **Mount recovery (before AlienFS reads any block)**:
  1. Select the newest journal block whose `ROTATE` (or `FORMAT`) record and snapshot payload verify and whose own erase is evidenced by a `DONE` in its predecessor block; replay later records in `seq` order.
  2. The mount is **clean** iff the last record is `CLEAN`.
  3. Re-erase every `PENDING` block with a fresh `INTENT`/`DONE` pair.
  4. Compute `cert_from` for every block as above; expose the `FsBackend`.
- **Blank certification (Root 23, `H20`)**: `is-range-blank(off, len)` is `Ok(true)` only if every program unit in the range reads erased (NAND: main data and marker) with a clean ECC status, its block is `FRESH` or `OPEN`, and every unit is at or above the block's `cert_from`.
- **At most one uncertain block per unclean mount (normative)**: program uncertainty is confined to the single block named by the last `PROG`. AlienFS therefore never sees trailing `TORN` superblock slots in **both** `AOSB` mirrors because of the HAL (which its Section 5.1 Row 4(b) would rightly treat as possible rollback evidence): the uncertain mirror shows at most one trailing `TORN` slot (NAND) or no `BLANK` slot (NOR), which Rows 2 and 3 and the rollover rules handle by recycling that block while the peer pins `VALID(N)`. An uncertain log tail is a dirty tail that AlienFS compacts into `FRESH` blocks.
- **Rotation**: when the active journal block has two record slots left, the HAL journals `INTENT`/`DONE` of the next pool block in the active block, erases it, and writes `ROTATE` with a snapshot of every block state, the last `PROG` block, the bad-block map and the clean flag; operations resume only after the snapshot verifies, so a torn rotation falls back to the intact predecessor. Pool blocks rotate round-robin.
- **Overhead and wear**: two records per erase and at most one per block switch (three per AlienFS commit, which programs a log block and both superblock mirrors). Each pool block is erased once per `R * N_j` records (`R = erase_blk / stride`, `N_j` pool blocks): NOR at 4 KiB blocks holds `R = 128` records, so a 16-block pool erases each journal block about once per 680 commits while each 40-slot superblock block is erased about once per 40; NAND at 128 KiB blocks with 2 KiB pages holds `R = 64`, so a 16-block pool erases each journal block about once per 340 commits against about once per 63 for each 64-slot superblock block. The superblock blocks `0`/`1` stay the hottest blocks and are reported by the AlienFS wear benchmark.
- **Erase-evidence class `JOURNALED-ATOMIC`**: this is a backend-internal crash-atomic erase. AlienFS v42 names crash-atomic erase for overwritable media and restricts NOR to silicon guarantees or invalidate-before-erase; HW-HAL asks AlienFS to ratify `JOURNALED-ATOMIC` for NOR and NAND (`D2`). Until then, writable mounts are offered only on re-program-certified non-ECC NOR, which satisfies v42 literally: step (2) is the v42 invalidate-before-erase, and because the journal re-erases any partially erased block before AlienFS mounts, a partial erase can never make an invalidated header readable again. Every other raw-flash device mounts read-only (`ERR_KIND`). The qualification table (keyed by JEDEC manufacturer and device ID) ships with `reprog_ok = 0` for every part until a datasheet statement permitting `1 -> 0` re-programming of programmed units is cited in review.

### 6.3 SPI-NOR Specifics (`os_hal_spinor`)

- **Identification**: JEDEC ID (`0x9F`) and SFDP (JESD216 Basic Flash Parameter Table: density, erase types and opcodes, page size, address bytes); parts without SFDP need a qualification table entry.
- **Commands**: `WREN 0x06`, `RDSR 0x05` (`WIP` bit 0, `WEL` bit 1), page program with dedicated 4-byte opcodes when the part exceeds 16 MiB (`0x12`, `0x21`, `0x13`; never the stateful `EN4B` mode, so a reset cannot leave a boot ROM facing 4-byte addressing), `0x02`/`0x20`/`0x03` otherwise, software reset `0x66`/`0x99`.
- **Geometry**: `erase-block-size = 4096` (sector erase), `prog-unit = 1`, `ppage = 256`. Programs never cross a 256-byte page. v1 supports non-ECC NOR only; NOR with on-die ECC granules is refused for writable mounts (`ERR_KIND`) until its behavior on all-`0xFF` granules and interrupted programs is qualified.
- **Precise issue classification**: a page program is `not-issued` only if the `WREN`/`WEL` precheck failed or the controller reported an error before the command frame started; once the opcode, address and at least one data byte were clocked and chip-select deasserted, any failure is `DevErrIndeterminate`. A failed program is never retried on the same addresses.
- **Protection**: status-register block protection is configured at provisioning, never changed at runtime; mount refuses a writable store overlapping a protected range or the manifest `wp` range.

### 6.4 SPI-NAND Specifics & Bad-Block Management (`os_hal_spinand`)

- **Commands**: page read to cache (`0x13`) then read from cache (`0x03`/`0x0B`), program load (`0x02`) then program execute (`0x10`), block erase (`0xD8`), get/set feature (`0x0F`/`0x1F`: protection, configuration with on-die ECC enabled, status with `OIP`, `E_FAIL`, `P_FAIL` and the ECC status bits).
- **Geometry**: `prog-unit` = page size (2 KiB or 4 KiB, within the AlienFS bound `<= min(erase_blk, max_rec_payload / 2)`), `erase-block-size` = block size (for example 128 KiB). The AlienFS minimum on such parts is `ring_cap >= 16 * erase_blk` plus four metadata blocks, so a 2.5 MiB partition at 128 KiB blocks.
- **Program constraints**: one program per page between erases (no partial programs), ascending page order within a block, the programmed-page marker of Section 6.2 in every programmed page. `is-range-blank` additionally requires an ECC status of "no errors" and an erased marker byte.
- **Bad blocks**: factory markers are read at `FORMAT` and those blocks are never erased; logical block `i` maps to the `i`-th good physical block of the partition and the remaining good blocks form the spare pool. A failed erase or program marks the block with `BAD` and `REMAP` records (the failing command still returns `DevErrIndeterminate`); a later erase of that logical block lands on the spare. An exhausted spare pool makes the device read-only.

### 6.5 `FsBackend` Conformance Contract

Every writable backend (raw NOR, raw NAND, NVMe, VirtIO-Blk, RAM test backend) must pass `tests/run_alienhal_flash_test.aln`, which checks:

1. Geometry reported by `erase-block-size`, `prog-unit` and `usable-bytes` is constant, power-of-two where AlienFS requires it, and matches the partition.
2. No unit of the AlienFS partition is programmed unless `is-range-blank` certified it, except `INVALIDATE-PROGRAM` inside a journaled erase (Root 21).
3. The erase-evidence invariant holds under a power cut at every bus transaction (raw flash) or at every write and flush boundary with arbitrary reordering between flushes (overwritable media).
4. `not-issued` is reported only when no command frame started (Root 22); a failed program is never retried in place.
5. `flush` returns only after every earlier command completed and is durable (NOR/NAND: `WIP`/`OIP` clear; NVMe: `FLUSH` completion when a volatile write cache exists).
6. Uncorrectable reads return `ErrEccFault`; correctable reads succeed and are counted.
7. `write-key-block(ab, bytes)` programs erase block `2 + ab` from offset `0` and requires certified blank space; AlienFS performs the erase itself (semantics frozen with `D2`).
8. Power-fail warnings turn every new program or erase into `not-issued`.
9. Reads after a completed write return the written bytes (the AlienFS byte-compare readback); overwritable media declare `TWO-PHASE` or `ATOMIC-UNIT-WRITE` erase evidence (Section 7.4).
10. A backend that cannot meet rules 2-5 mounts read-only and its writable mount request fails `ERR_KIND`. (AlienFS v42 names `ERR_INVAL` for this case; it is not a registry code, and alignment is requested in `D2`.)

---

## 7. Real-Metal `T2`/`T3-HW` Platform & Ring-3 IOMMU Drivers

### 7.1 Boot Handoff & Firmware Discovery

- **x86-64**: PVH (the AlienOS KVM VMMs, other VMMs) and Multiboot2 (bootloaders on hardware). The RSDP comes from `hvm_start_info.rsdp_paddr` or the Multiboot2 ACPI tags.
- **AArch64**: the Linux `Image` protocol of the freestanding boot track (`D4d`) with the DTB physical address in `x0`.
- **ACPI (static tables only, `os_hal_acpi`)**: RSDP (checksum over 20 B and extended checksum over 36 B), XSDT, and the tables MADT (local APIC, x2APIC, IOAPIC, overrides), MCFG (ECAM segments and bus ranges), DMAR (VT-d units, include-all scope, RMRRs, interrupt-remapping flags), FADT (`RESET_REG`, `PM1a_CNT_BLK`, `SLEEP_CONTROL_REG`, hardware-reduced flag), HPET and SPCR. Every table checksum must be zero over its declared length, every length is bounded by the mapped region, and every substructure length is at least its header (`ERR_CORRUPT` otherwise). No AML is executed. The only DSDT access is a bounded `\_S5` decoder that searches for the byte pattern `NameOp '_S5_' PackageOp` and accepts it only if it occurs exactly once and decodes to integer elements; anything else disables ACPI power-off (Section 5.4 falls back), never guesses.
- **DTB (`os_hal_fdt`)**: version 17 header (`magic 0xd00dfeed`), memory reservation block, structure tokens `BEGIN_NODE 1`, `END_NODE 2`, `PROP 3`, `NOP 4`, `END 9`, strings block; every offset and length is checked against `totalsize` before use, nesting depth is capped at 32 and property count at 4,096, names must be NUL-terminated inside their block. The parser resolves `#address-cells`/`#size-cells`, `reg`, `ranges`, `interrupts` (GICv3 three-cell specifiers: SPI `n` -> INTID `32 + n`, PPI `n` -> INTID `16 + n`), `interrupt-map` for PCI INTx, `compatible`, `/memory`, `/chosen` (`stdout-path`, `bootargs`, `rng-seed`) and `/psci` (`method`). Golden vector in Appendix C.3.

### 7.2 PCIe Enumeration, Isolation Groups & Interrupts

- **Enumeration** over ECAM (`base + (bus << 20 | dev << 15 | fn << 12)`): vendor `0xFFFF` means absent; header types 0 and 1; BARs are sized with memory and I/O decode disabled; v1 keeps firmware resource assignments and only validates that BARs lie inside host-bridge windows, never overlap RAM or each other, and fit below `2^52`.
- **Capabilities**: PCI Power Management, MSI, MSI-X, PCI Express (FLR support), and the extended ACS, ATS, PRI, PASID and SR-IOV capabilities. ATS, PRI and PASID stay disabled; SR-IOV is not enabled.
- **Isolation groups**: walking from a function to the root complex, any bridge or multifunction device without ACS Source Validation, Request Redirect, Completion Redirect and Upstream Forwarding merges every function below it into one group. A group maps to exactly one IOMMU domain and one driver domain; a grant that would split a group is refused.
- **Bus mastering** is enabled only after the function's IOMMU context is installed and is cleared first on quarantine.
- **Interrupts**: x86-64 MSI/MSI-X go through VT-d interrupt remapping with source-ID validation; Arm64 v1 uses PCI INTx through `interrupt-map` to GICv3 SPIs (ITS is a non-goal). An untrusted driver never receives an MSI vector without remapping (`H4`). An interrupt storm (more than a manifest limit per millisecond) masks the source and enters quarantine.
- **Legacy hand-off and RMRRs**: firmware-owned USB controllers are handed off through the xHCI `USBLEGSUP` extended capability before the RMRR identity mapping is dropped; any other device with an RMRR is refused for untrusted assignment.

### 7.3 IOMMU & the DMA Lifecycle

- **Intel VT-d (legacy translation mode)**: root and context tables, one domain ID per isolation group, 4-level second-level page tables (48-bit IOVA), translation type "untranslated only" (no ATS), queued invalidation with an invalidation-wait completion, fault recording registers and the fault interrupt (any fault quarantines the device), and the interrupt-remapping table.
- **Arm SMMUv3**: linear stream table with stage-2 translation, a VMID per isolation group, 4 KiB granule, command queue (`CMD_CFGI_STE`, `CMD_TLBI_S2_IPA`, `CMD_TLBI_S12_VMALL`, `CMD_SYNC`), and the event queue (any translation or permission fault quarantines the device).
- **Kernel services** (five new Tier-2 service names added to `lib/os_sys.aln` in the shared append window, `ERR_NOSYS` on drivers without them): `dev_mmio_map`, `dev_dma_map`, `dev_dma_unmap`, `dev_dma_lend`, `dev_reset`. Interrupts reuse the existing Layer-0 syscalls: an `IRQ` grant mints one `irq` object slot per vector, and `irq_register`/`irq_ack` (`I` right) apply Root 4 when they bind or acknowledge it.
- **Map**: `dev_dma_map` checks Root 5, pins the frame and installs the IOMMU entry. `dev_dma_lend` lends a frame **DMA-only**: it appears in the device's IOMMU domain but never in the driver's CPU address space, so `blk_drv` programs PRPs with IOVAs it cannot dereference.
- **Unmap**: clear the entry, invalidate the IOTLB, wait for the invalidation completion, then unpin. A frame never moves (`sys-ipc-send-move`), is never reclaimed and never changes owner while pinned; once its mapping is invalidated, a late device access faults instead of corrupting memory.
- **Freeze (`dev-dma-freeze(dom, gen)`)**: invoked by the kernel delivery path whenever AlienFS or networking is about to expose bytes that raise `dom_hwm_cls >= 2` or narrow `dom_sinks_ceil != 63`: under `DmaMapLock -> IommuLock` it unmaps every IOMMU entry for frames owned by `(dom, gen)`, performs one invalidation with completion wait, and sets `dma_frozen[dom, gen]`, after which Root 5 denies those frames (`H6`). Requests in flight on those frames fail at the device and surface as `DevErrIndeterminate`. Driver-private and kernel-lent frames are unaffected, so I/O through bounce buffers keeps working, matching the AlienFS broker-camera example.
- **No IOMMU**: untrusted DMA-capable drivers are refused (`H5`); such devices are either unused or driven in-kernel as trusted code under an explicit `AOSH1` grant without `UNTRUSTED`.

### 7.4 NVMe (`os_hal_nvme`, `blk_drv`)

- **Initialization**: `CC.EN = 0`, wait `CSTS.RDY = 0` (deadline `CAP.TO x 500 ms`); program `AQA`, `ASQ`, `ACQ`; `CC` with `CSS = NVM`, `MPS = 4 KiB`, `IOSQES = 6`, `IOCQES = 4`; `CC.EN = 1`, wait `RDY = 1`; Identify Controller and Namespace; create one I/O completion and submission queue pair per CPU up to the granted vectors; doorbell stride from `CAP.DSTRD`.
- **Data path**: PRP lists only (no SGL); `READ 0x02`, `WRITE 0x01` (FUA when requested), `FLUSH 0x00` when a volatile write cache is present; phase-tag completion polling or MSI-X; every command checked by Root 7 against the store partition (`H8`).
- **`FsBackend` mapping**: `prog-unit` = LBA data size (512 B or 4 KiB), `erase-block-size = max(4096, 8 x LBA size)` (so every superblock block keeps 8 slots), `usable-bytes = partition size`; `flush` = `FLUSH` and wait. Erase evidence: `ATOMIC-UNIT-WRITE` only when the controller and namespace report a power-fail atomic write unit and boundary (`AWUPF`, `NAWUPF`, `NABSPF`) covering one aligned erase block, so one `WRITE` of `0xFF` is crash-atomic; otherwise the AlienFS `TWO-PHASE` erase (`0x00`, `FLUSH`, `0xFF`, `FLUSH`).
- **Errors**: controller fatal status (`CSTS.CFS`), timeouts and IOMMU faults enter quarantine; recovery is a controller reset (`CC.EN = 0`), never a silent command replay. v1 binds namespace 1 only.

### 7.5 USB xHCI, HID Boot Protocol & the Input Broker (`os_hal_xhci`, `os_hal_hid`, `inputd`)

- **Controller**: legacy hand-off, `HCRST` (wait `CNR = 0`), `MaxSlotsEn`, device context base array with scratchpad buffers (driver-private DMA), command ring, event ring segment table, interrupter 0 with moderation, run.
- **Enumeration** (root-hub ports only in v1): port reset, `Enable Slot`, `Address Device`, bounded descriptor reads (every descriptor `bLength` checked against `wTotalLength` and the buffer), `Configure Endpoint` for the first HID boot interface, `SET_PROTOCOL (boot)`, `SET_IDLE`; TRB types `Normal 1`, `Setup 2`, `Data 3`, `Status 4`, `Link 6`, `Enable Slot 9`, `Address Device 11`, `Configure Endpoint 12`; events `Transfer 32`, `Command Completion 33`, `Port Status Change 34`.
- **Reports**: fixed 8-byte keyboard and 3-to-4-byte mouse boot reports; no report-descriptor parser in v1.
- **Input broker (Root 8, `H9`)**: `usb_drv` forwards reports over IPC to `inputd`, which translates them and delivers events only to the domain that currently holds focus (set by the shell) and a live `InputCap`. The secure attention sequence is delivered only to the shell domain (`dom=4`, the trusted terminal in the demo profile), never to applications. A newly attached keyboard stays unauthorized (its events dropped) until an already authorized keyboard confirms it in the shell; the first keyboard present at boot is authorized when the manifest allows it.

### 7.6 Arm64 Platform Core: GICv3, Generic Timer & PSCI

- **GICv3**: distributor with affinity routing (`ARE_NS`) and Group 1 non-secure enabled; per-CPU redistributor wake-up (clear `ProcessorSleep` in `GICR_WAKER`, wait for `ChildrenAsleep = 0`); SGIs and PPIs through the redistributor SGI frame, SPIs through the distributor with `GICD_IROUTER` affinity; CPU interface through `ICC_SRE_EL1`, `ICC_PMR_EL1`, `ICC_IGRPEN1_EL1`, `ICC_IAR1_EL1` and `ICC_EOIR1_EL1` (spurious INTID `1023` ignored).
- **Generic timer**: virtual timer PPI 11 (INTID `27`), `CNTFRQ_EL0` (or the DTB `clock-frequency` when firmware left it zero), `CNTVCT_EL0`, `CNTV_CVAL_EL0`/`CNTV_CTL_EL0`.
- **PSCI**: conduit `hvc` or `smc` from `/psci method`; `PSCI_VERSION 0x84000000`, `CPU_OFF 0x84000002`, `CPU_ON 0xC4000003`, `SYSTEM_OFF 0x84000008`, `SYSTEM_RESET 0x84000009`, `PSCI_FEATURES 0x8400000A`; negative return codes (`NOT_SUPPORTED -1`, `INVALID_PARAMS -2`, `DENIED -3`, `ALREADY_ON -4`, `ON_PENDING -5`, `INTERNAL_FAILURE -6`) map to `ERR_DEV_FAULT` with the code in the detail.
- System-register access, `hvc`/`smc` and cache maintenance require the privileged ISA intrinsics of `D4a`; until they land, these paths stay in the freestanding assembly glue of the Arm64 boot track and the pure layer-2 logic is verified against models.

### 7.7 Driver Crash, Watchdog & Respawn

1. A driver fault (page fault, general protection), an IOMMU fault, a fatal device status, an invariant violation in a ring, or a missed heartbeat starts `svc-domain-begin-crash(drv)` and `enter-dev-quarantine(dev)` (single owner).
2. Quarantine completes (Section 4.3) **before** any frame of the domain is reclaimed: interrupts masked, bus mastering off, IOMMU context set to abort, invalidation complete.
3. Every outstanding request fails with `DevErrReset` (never submitted) or `DevErrIndeterminate` (submitted); clients reconcile (AlienFS through its recovery rules).
4. The supervisor respawns the driver at `gen + 1`; the kernel resets the device (function-level reset when supported, else the class reset), installs a fresh IOMMU domain and page tables, re-enables bus mastering, and clears quarantine.

---

## 8. `T3-Wasm` Host Bridges

`examples/alien_os/web_hal_bridge.mjs` binds the same broker cores to the browser: `performance.timeOrigin + performance.now()` and `Date.now()` for `HOST-TRUSTED` time (with coarse pages for untrusted tabs), `crypto.getRandomValues` as the `HOST-CSPRNG` source feeding the crypto-owned DRBG, worker heartbeats with `Worker.terminate()` as the watchdog action, and page-lifecycle hooks for power. Every integer crossing the bridge passes the safe-integer check of Section 2. There is no device, bus or DMA access on `T3-Wasm`.

---

## 9. Error Codes & End-to-End Flagship Flows

### 9.1 Error Code Extensions

`ERR_DEV_FAULT` and `ERR_DEV_TIMEOUT` are appended to `err-codes` in `lib/os_sys.aln` and documented in `docs/ALIEN-OS-API.md` Section 3.2 through the shared append window (Section 12), with zero changes to existing codes.

### 9.2 Flagship Flows

1. **AlienPic saves a photo on a `T3-HW` NVMe disk**: `alien-pic` (`dom=6`, zero device grants) calls `fs-create`; the in-kernel AlienFS store lends its block buffers DMA-only to `blk_drv` (`frame_kind = 2`); `blk_drv` issues `WRITE` commands confined by Root 7 and the store's `FLUSH`; the dual-mirror `AOSB` publication completes with readback. If `blk_drv` crashes mid-write, the flow of Section 7.7 returns `DevErrIndeterminate`, AlienFS treats it as an issued failure (Stage 3/4), and the respawned driver serves recovery.
2. **AlienPic reads its logs, then a sensitive object**: when a later read raises `dom_hwm_cls` to `2`, the kernel unmaps and freezes every frame `alien-pic` had lent for DMA before returning the bytes (`H6`), so no device can be used to move those bytes; ordinary bounce-buffer I/O continues.
3. **Embedded `T1-Enc` board loses power during a superblock rollover erase**: the next boot finds `INTENT(1)` without `DONE`, re-erases block 1 and records `DONE(1)` before AlienFS mounts; AlienFS sees block 1 all `BLANK` and repairs the mirror through its Row 3 path. A power cut during a log program instead leaves only the tail block (named by the last `PROG`) uncertain; AlienFS classifies the tail as dirty and compacts into `FRESH` blocks, while both superblock mirrors stay certifiable.
4. **Browser tab tries hardware access**: `browser-tab-0` (`dom=8`, untrusted) holds zero device and input grants, gets coarse time and a rate-limited `RngCap`; every `dev_mmio_map`, `irq_register` or `dev_dma_map` attempt fails `ERR_RIGHTS` (`manifest_browser_tab_zero_device_grants`, `H1`).
5. **TLS needs the time**: the networking broker validates a CA certificate with Root 14 against the `timed` interval after an authenticated Roughtime sample (`HW4`); before that sample exists only pinned-key connections succeed.

---

## 10. Design Targets (Provisional Until Measured)

All targets below are design targets until measured and committed in `bench/alien_os/alienhal_results.json` (with mobile-friendly Light/Dark SVGs) by Track `ahal-7`. Comparisons use C `-O3` twins of the same leaves and transducers, following the existing Layer-0 practice. Hardware legs that are unavailable are reported as `[SKIP]`.

- **Policy roots** (native x86-64 `-O2`): Root 5 `< 60 ns` p50; Root 23 `< 15 ns`; Root 14 `< 15 ns`; Wasm32 `< 2 us`.
- **`TimePage` read** (seqlock, no IPC): `< 25 ns` native p50.
- **NVMe 4 KiB QD1 read through `blk_drv`** (hardware leg): driver CPU cost per command `<= 1.0x` the C twin; end-to-end latency within `10%` of the device's raw latency.
- **FDT parse of a 64 KiB DTB**: at least as fast as the C twin; **ACPI table walk**: `< 50 us` for a typical server table set.
- **Flash journal overhead** (simulated NOR, 4 KiB erase): 2 records per erase and at most 3 per AlienFS commit; mount scan of an 8 MiB part `< 0.5 s` at 50 MB/s reads.
- **Footprint** (`.text`, native): `T0` HAL `<= 24 KiB`; `T1` adds `<= 48 KiB` (bus drivers, flash journal, one flash command set); `0 B` PCI/ACPI/IOMMU/USB/NVMe/crypto/UI in `T0`/`T1`, verified by the linked-delta gate.

---

## 11. Verification & Red-Team Matrix

1. **Formal (`make verify-alienhal`)**: registers `OsDevAccessExtracted` (23 roots, byte-exact re-extraction), `OsDevAccessSafety` (`H1..H20`), `OsDevAccessObligations` (statement types, witnesses `HW1..HW6`) and `AlienOsDevCert` (byte-exact `AOSH1` digests and manifest theorems) in `bench/verify/run_verify.aln`; negative mutation tests (weakening a theorem, allowing untrusted MSI without remapping, certifying a unit below `cert_from`, accepting a downgrade sample) must fail the gate.
2. **Adversarial access suite (`tests/run_os_dev_access_test.aln`)**: runtime parity of every root with its Lean statement over randomized and boundary inputs, argument-swap mutations, overflow edges at `ACC_MAX_ID`, parity of `os-dev-chain-alive` with `os-acc-chain-alive` (once `os_access` lands; `[SKIP]` before), and JS safe-integer boundary checks.
3. **Flash and `FsBackend` suite (`tests/run_alienhal_flash_test.aln`)**: Appendix C vectors; the conformance contract of Section 6.5 for every backend; **exhaustive power-cut injection** at every `BusOp` boundary of the deterministic SPI-NOR and SPI-NAND chip models (`os_hal_sim_flash`, modelling marginal cells after interrupted program and erase, NAND on-die ECC status, bad blocks and status bits) across format, every journal record kind, rotation, every AlienFS superblock rollover step, `AOSK` updates and log appends, asserting after each cut that mount recovery terminates, no `PENDING` block survives, no unit that received a program attempt since its last completed erase is certified (the model tracks attempts exactly), at most one block carries program uncertainty, the AlienFS mount never reaches Row 4 because of the HAL, the AlienFS mount tables never observe `[VALID(old), BLANK(new)]`, and acknowledged AlienFS commits survive; `0xFF`-data fixtures (a committed record ending in `0xFF` bytes across a program page on NOR and a full `0xFF` page on NAND); double-program and in-place retry negative fixtures; duplicate-`seq` journal records; journal wear accounting.
4. **Bus, platform and driver suites (`tests/run_alienhal_bus_test.aln`, `tests/run_alienhal_platform_test.aln`, `tests/run_alienhal_drivers_test.aln`)**: every transducer against its model (`os_hal_sim_bus`: UART, SPI, I2C, GPIO, DMA engine; `os_hal_sim_plat`: PCI configuration space, VT-d and SMMUv3 queues, GICv3; `os_hal_sim_dev`: NVMe controller, xHCI with HID devices), malformed and fuzzed DTB, ACPI tables, USB descriptors and NVMe completions (bounded, `ERR_CORRUPT`, no crash), isolation-group computation over synthetic topologies, interrupt-storm quarantine, and the crash-respawn protocol (no frame reclaimed before invalidation completes).
5. **Broker suite (`tests/run_alienhal_brokers_test.aln`)**: time downgrade, conflict, quorum and floor attacks, drift widening, `TimePage` seqlock under concurrent updates, RNG source failures and health-test trips, epoch change after a simulated warm reset (no byte released before reseed), watchdog zombie-pet negatives, and power transitions with quiesce timeouts.
6. **Modularity (`tests/run_os_hal_modularity_test.aln`)**: the profile closures of Section 3.1, negative imports, linked deltas, and the zero-crypto-edit check.
7. **Integration (`tests/run_alienhal_integration_test.aln`)**: Typed Alien-S leaves under `alien-ir-verify --strict-unpriv` on x86-64 and AArch64; live `/dev/kvm` legs on the AlienOS VMMs once they expose the needed devices; optional full-system emulator legs (x86-64 with VT-d, NVMe and xHCI; AArch64 `virt` with GICv3, SMMUv3 and PL011) selected through `ALIEN_QEMU_SYSTEM_X64` and `ALIEN_QEMU_SYSTEM_A64`, each printing `[SKIP]` when unset.

Every runner is an executable `#!/usr/bin/env alien-run` script registered in a `make test-os-hal` target (shared append window), passes `make check-test-hygiene`, and appends future regressions to these family suites instead of creating per-round files.

---

## 12. Dependencies & Cross-Spec Coordination

- **`D1` AlienFS `afs-1`**: `lib/os_access.aln` (`DomainState`, chain-alive encoding), `ERR_CORRUPT`, and registration of the `32..47` device-domain range in the canonical profile table.
- **`D2` AlienFS `afs-2` (API freeze)**: the `not-issued`/issued token spelling, `write-key-block` semantics (Section 6.5 rule 7), ratification of `JOURNALED-ATOMIC` erase evidence for raw NOR and NAND, replacing `ERR_INVAL` with a registry code, and an `fs-quiesce` entry point for power transitions.
- **`D3` Networking (`anet-1`, `anet-2`)**: link backends (`tx-frame`, `rx-frame`, link state) for UART-SLIP, SPI Wi-Fi modules and NICs; the secure-time contract (Root 14); the `nic_drv` domain ID and heartbeat; a quiesce entry point.
- **`D4` Compiler and OS tracks** (no HW-HAL edits to `src/`):
  - `D4a` privileged and ISA intrinsics for Typed Alien-S: 8-bit and 16-bit checked MMIO accessors (alongside the shipped 32/64-bit ones); x86-64 port I/O (`in`/`out`, 8/16/32-bit), `rdmsr`/`wrmsr`, `cpuid`, `rdtsc`, `rdrand`/`rdseed` with the carry flag, `hlt`; AArch64 `mrs`/`msr` over an allowlist (`CNTVCT_EL0`, `CNTFRQ_EL0`, `CNTV_*`, `ICC_*_EL1`, `MPIDR_EL1`, `ID_AA64ISAR0_EL1`, `RNDR`, `RNDRRS`), `hvc #0`/`smc #0`, `wfi`, cache maintenance by VA, `dsb`/`isb`.
  - `D4b` S2 atomic slice operations (acquire load, release store, CAS) for the `TimePage` seqlock and rings.
  - `D4c` the `attrs (isr)` calling convention for interrupt entry leaves.
  - `D4d` freestanding `x86_64-none`/`aarch64-none` targets and the AArch64 boot image.
  - `D4e` the AlienOS PAL for Ring-3 Alien driver domains, including kernel-validated MMIO mapping handles callable from high-level Alien.
  - `D4f` per-domain disabling of direct counter access (`CR4.TSD` on context switch, `CNTKCTL_EL1`) for coarse time.
  - `D4g` a VMM restore-generation counter the guest can read at any time (a read-only MMIO register or shared page), incremented by the AlienOS VMMs on every warm reset or snapshot restore.
- **`D5` Crypto owners**: a DRBG module (SP 800-90A construction of their choice) with instantiate/reseed/generate/zeroize; the AlienOS binding of `sys-random-bytes`; and, for NTS, AES-SIV-CMAC-256 (RFC 5297, the RFC 8915 mandatory AEAD) and the TLS 1.3 exporter. Roughtime needs nothing new.
- **`D6` Shell**: focus ownership and the secure attention target for `inputd`.
- **Shared append window (SSAW)**: `lib/os_sys.aln` (two error codes, five service names), `docs/ALIEN-OS-API.md` Section 3.2, `bench/verify/run_verify.aln`, `Makefile` (`verify-alienhal`, `test-os-hal`), `docs/cli-and-tooling.md` and `docs/README.md` are shared with the AlienFS and networking tracks. HW-HAL edits there are append-only hunks landed in one commit per track, rebased after the AlienFS (`afs-1`) and networking (`anet-1`) hunks, and never rewrite another track's lines. They are listed per track below but are not exclusive ownership.

---

## 13. Partitioned Tracks (Disjoint File Ownership)

| Track | Deps | Owned Files |
| :--- | :--- | :--- |
| **`ahal-1-proven-dev-lean`** | `D1` | `lib/os_dev_access.aln`, `lib/os_dev_profiles.aln`, `lib/os_dev_cert.aln`, `lib/os_dev.aln`, `bench/verify/os/{OsDevAccessExtracted,OsDevAccessSafety,OsDevAccessObligations,AlienOsDevCert}.lean`, `tests/run_os_dev_access_test.aln` (+ SSAW hunks) |
| **`ahal-2-flash-fsbackend`** *(API and golden-vector freeze)* | `ahal-1`, `D2` | `lib/os_hal_core.aln`, `lib/os_hal_flash.aln`, `lib/os_hal_spinor.aln`, `lib/os_hal_spinand.aln`, `lib/os_hal_sim_flash.aln`, `tests/run_alienhal_flash_test.aln` |
| **`ahal-3-embedded-bus`** | `ahal-2`, `D4a`, `D4d` | `lib/os_hal_{uart,spi,i2c,gpio,dma}.aln`, `lib/os_hal_sim_bus.aln`, `examples/alien_os/hal/{hal_emit,build_hal}.aln`, `examples/alien_os/hal/README.md`, `tests/run_alienhal_bus_test.aln`, `tests/run_os_hal_modularity_test.aln` |
| **`ahal-4-brokers`** | `ahal-1`, `ahal-2`, `D3`, `D4b`, `D5` | `lib/os_time.aln`, `lib/os_time_auth.aln`, `lib/os_rng.aln`, `lib/os_power.aln`, `examples/alien_os/web_hal_bridge.mjs`, `tests/run_alienhal_brokers_test.aln` |
| **`ahal-5-platform-iommu`** | `ahal-1`, `ahal-2` | `lib/os_hal_{fdt,acpi,pci,iommu,gic,psci}.aln`, `lib/os_hal_sim_plat.aln`, `tests/run_alienhal_platform_test.aln` |
| **`ahal-6-ring3-drivers`** | `ahal-5`, `D4e` | `lib/os_hal_{nvme,xhci,hid}.aln`, `lib/os_hal_sim_dev.aln`, `tests/run_alienhal_drivers_test.aln`, `tests/run_alienhal_integration_test.aln` |
| **`ahal-7-bench`** | `ahal-2..6` | `bench/alien_os/alienhal_bench.aln`, `bench/alien_os/alienhal_results.json`, responsive benchmark SVGs |

---

## Appendix A: Normative Structs

```lisp
;; Device capability slot (kernel CapTable; slot-id never reused).
(struct DevCapRecord
  (slot-id i64) (cap-kind i64) (parent-slot-id i64) (parent-slot-epoch i64) (depth i64)
  (boot-id i64) (owner-dom i64) (owner-gen i64) (dev-id i64) (dev-epoch i64) (slot-epoch i64)
  (dev-class i64) (op-mask i64) (flags i64) (win-index i64) (win-off i64) (win-len i64)
  (irq-count i64) (iova-lo i64) (iova-hi i64) (lease-exp i64) (active bool))

;; Boot policy rows (os_dev_profiles), encoded into AOSH1 (Appendix B.1).
(struct DevGrantSpec
  (dom-id i64) (grant-id i64) (untrusted bool) (cap-kind i64) (dev-class i64)
  (match-kind i64)                ;; 0 PCI-CLASS, 1 PCI-ID, 2 DT-COMPAT, 3 ACPI-HID, 4 STATIC
  (match-str str) (match-a i64) (match-b i64)
  (op-mask i64) (win-index i64) (win-off i64) (win-len i64)
  (irq-count i64) (iova-lo i64) (iova-hi i64) (flags i64))
(struct BrokerGrantSpec
  (dom-id i64) (broker i64)       ;; 1 TIME, 2 RNG, 3 INPUT, 4 POWER
  (op-mask i64) (flags i64) (quota i64))
(struct TimeSourceSpec
  (src-id i64) (kind i64)         ;; 1 RTC, 2 NTS, 3 ROUGHTIME, 4 HOST-CLOCK, 5 BUILD-FLOOR
  (quality-cap i64) (max-drift-ppm i64) (host str) (port i64) (pubkey str))
(struct EntropySourceSpec
  (src-id i64) (kind i64) (credit-milli i64) (rct-cutoff i64) (apt-cutoff i64) (apt-window i64))
(struct WdtClientSpec
  (dom-id i64) (period-ms i64) (grace-ms i64) (critical bool) (action i64))
(struct StorePartSpec
  (part-id i64) (dom-id i64) (grant-id i64) (offset i64) (size i64)
  (erase-blk i64) (prog-unit i64) (ppage i64)
  (evidence i64)                  ;; 0 NONE, 1 SILICON-ATOMIC, 2 JOURNALED-ATOMIC, 3 TWO-PHASE, 4 ATOMIC-UNIT-WRITE
  (role i64)                      ;; 1 ALIENFS-STORE, 2 BOOT-IMAGE, 3 HAL-RESERVED
  (wp-lo i64) (wp-hi i64))

;; Broker state.
(struct TimeState
  (boot-id i64) (quality i64) (base-mono-us i64) (utc-lo-ms i64) (utc-hi-ms i64)
  (floor-ms i64) (drift-ppm i64) (epoch i64))
(struct RngSourceState
  (src-id i64) (healthy bool) (rct-count i64) (apt-count i64) (apt-pos i64) (apt-ref i64)
  (assessed-milli i64))
(struct FlashBlockState
  (logical i64) (phys i64) (state i64) (cert-from i64))     ;; state 0 FRESH, 1 OPEN, 2 PENDING, 3 BAD
```

Field ranges: every `*-id`, epoch, `quota`, offset and window bound is in `0..ACC_MAX_ID` (IDs `>= 1`) and within its wire width (Appendix B.1); `op-mask 0..63`; device-grant `flags 0..31`, broker-grant `flags 0..63`; `credit-milli 0..65,535`; `period-ms`, `grace-ms 1..86,400,000`; `max-drift-ppm 0..1000`; `pubkey` exactly 32 bytes (all zero when unused); `host` at most 253 bytes.

## Appendix B: Canonical Wire Layouts

### B.1 `AOSH1` Policy Fingerprint

All integers little-endian; `str(x) = u16_le(len) || utf8`; rows sorted ascending by the key in brackets; duplicate keys fail closed.

```
AOSH1_wire = "AOSH1" (5 B) || u16(version = 1)
  || u16(n_grants) || u16(n_brokers) || u16(n_time) || u16(n_rng) || u16(n_wdt) || u16(n_parts)
  || grant*   [dom_id, grant_id]:
       u64(dom_id) || u32(grant_id) || u8(untrusted) || u8(cap_kind) || u16(dev_class)
       || u8(match_kind) || str(match_str) || u64(match_a) || u64(match_b)
       || u16(op_mask) || u8(win_index) || u64(win_off) || u64(win_len)
       || u16(irq_count) || u64(iova_lo) || u64(iova_hi) || u16(flags)                 (74 B + len(match_str))
  || broker*  [dom_id, broker]:  u64(dom_id) || u8(broker) || u16(op_mask) || u16(flags) || u32(quota)  (17 B)
  || time*    [src_id]: u32(src_id) || u8(kind) || u8(quality_cap) || u32(max_drift_ppm)
                        || str(host) || u16(port) || pubkey[32]                                  (46 B + len(host))
  || rng*     [src_id]: u32(src_id) || u8(kind) || u16(credit_milli) || u16(rct_cutoff)
                        || u16(apt_cutoff) || u16(apt_window)                                    (13 B)
  || wdt*     [dom_id]: u64(dom_id) || u32(period_ms) || u32(grace_ms) || u8(critical) || u8(action)  (18 B)
  || part*    [part_id]: u32(part_id) || u64(dom_id) || u32(grant_id) || u64(offset) || u64(size)
                         || u32(erase_blk) || u32(prog_unit) || u32(ppage) || u8(evidence) || u8(role)
                         || u64(wp_lo) || u64(wp_hi)                                             (62 B)
aosh1 = sha256(AOSH1_wire)
```

### B.2 `AOSEJ1` Flash Journal Record

```
0..4     magic        = "AOSJ"
4        version      = u8 (1)
5        kind         = u8 (1 FORMAT, 2 INTENT, 3 DONE, 4 PROG, 5 CLEAN, 6 ROTATE, 7 BAD, 8 REMAP)
6..8     payload_len  = u16 LE (0 except FORMAT and ROTATE)
8..16    seq          = u64 LE (1..ACC_MAX_ID, previous + 1)
16..24   blk          = u64 LE (logical block; physical block for BAD; next journal block for ROTATE)
24..28   aux          = u32 LE (REMAP: physical target; DONE: erase count low 32 bits; else 0)
28..32   hdr_crc32c   = u32 LE Castagnoli CRC32C over [0..28)
32..     payload      = payload_len bytes, then u32 LE CRC32C over the payload (when payload_len > 0)
```

A record occupies `ceil((32 + payload_len + (payload_len > 0 ? 4 : 0)) / stride)` strides; unused bytes stay erased. The `ROTATE` payload is `u32(n_blocks) || state[ceil(n_blocks / 4)]` (2 bits per logical block, least significant pair first: `0 FRESH`, `1 OPEN`, `3 BAD`; `PENDING` never appears because rotation runs between operations) `|| u64(last_prog_blk) || u32(n_remap) || (u64 logical || u64 phys)* || u8(clean)`. The `FORMAT` payload is `u32(n_phys) || u32(n_factory_bad) || u64(phys)*` (the factory bad-block list).

### B.3 `AOSTP1` Time Page

```
0     u32 magic "AOST"        4    u32 version (1)
8     u64 seq (odd while an update is in progress)
16    u64 boot_id             24   u64 base_mono_us
32    u64 counter_base        40   u64 mult (Q32 ticks-to-us; 0 on coarse pages)
48    u32 shift               52   u32 quality
56    u64 utc_lo_ms           64   u64 utc_hi_ms
72    u64 floor_ms            80   u32 drift_ppm
84    u32 coarse_quantum_us   88   u64 epoch
```

Readers load `seq` with acquire semantics, retry while it is odd, read the fields, issue an acquire fence and re-read `seq`, accepting only an unchanged even value; `counter_base` and `mult` are consumed only by Typed Alien-S leaves.

## Appendix C: Golden Vectors

All vectors below were computed independently of the implementation (Python `hashlib` plus a bitwise CRC32C) and are mandatory in the owning test suites.

### C.1 `AOSH1` Demo Profiles

- **`aosh1_demo_t3hw`**: wire length `1,021 B`; `sha256 = 21df97e4bb6c6911e0058a808063f81dde56ebc27046cf1bc97c8714b1fb3b48`. Rows:
  - grants `(dom, grant, untrusted, kind, class, match_kind, match_a, ops, win_index, win_len, irq_count, iova_lo, iova_hi, flags)`: `(40,1,1,0,1,0,0x010802,3,0,0x4000,0,0,0,14)`, `(40,2,1,2,1,0,0x010802,8,0,0,2,0,0,30)`, `(40,3,1,3,1,0,0x010802,7,0,0,0,0x10000000,0x14000000,14)`, `(41,1,1,0,3,0,0x0C0330,3,0,0x10000,0,0,0,14)`, `(41,2,1,2,3,0,0x0C0330,8,0,0,1,0,0,30)`, `(41,3,1,3,3,0,0x0C0330,7,0,0,0,0x20000000,0x21000000,14)`, all with `match_str = ""`, `match_b = 0`, `win_off = 0`.
  - brokers `(dom, broker, ops, flags, quota)`: `(2,4,3,1,0)`, `(3,1,3,0,0)`, `(3,2,1,0,1048576)`, `(4,3,1,0,0)`, `(6,1,3,0,0)`, `(6,2,1,0,1048576)`, `(6,3,1,0,0)`, `(7,1,3,0,0)`, `(7,2,1,0,1048576)`, `(7,3,1,0,0)`, `(8,1,3,36,0)`, `(8,2,1,4,65536)`.
  - time `(src, kind, quality_cap, ppm, host, port, pubkey)`: `(1,1,1,200,"",0,0^32)`, `(2,3,3,100,"time.alienos.example",2002,K)` with `K = sha256("AOSH1-DEMO-ROUGHTIME-KEY-V1") = ffeb3fc7a805af58236ce73ab80d646b437fba9280ad596fef5218a58471d03d` (an opaque demo constant, not a production key), `(3,5,0,0,"",0,0^32)`.
  - rng `(src, kind, credit, rct, apt, window)`: `(1,1,32000,2,0,0)`, `(2,2,0,2,0,0)`.
  - wdt `(dom, period, grace, critical, action)`: `(33,1000,1000,1,1)`, `(34,1000,1000,1,1)`, `(35,1000,2000,1,2)`, `(36,1000,1000,1,1)`, `(40,500,500,0,1)`, `(41,500,500,0,1)`.
  - partition `(part, dom, grant, offset, size, erase_blk, prog_unit, ppage, evidence, role, wp_lo, wp_hi)`: `(1,40,1,0x100000,0x10000000,4096,512,512,3,1,0,0)`.
- **`aosh1_demo_t1enc`**: wire length `330 B`; `sha256 = e4ea5eeaa44b4fca44caf2f6c3199b6a237296b781345118c27ec84ddd13dbe3`. Rows: zero grants; brokers `(2,4,3,1,0)`, `(6,1,3,0,0)`, `(6,2,1,0,65536)`; time `(1,1,1,100,"",0,0^32)`, `(3,5,0,0,"",0,0^32)`; rng `(1,4,2000,11,177,512)`, `(2,6,0,0,0,0)`; wdt `(6,2000,2000,0,1)`; partitions `(1,1,0,0x100000,0x600000,4096,1,256,2,1,0,0x100000)` and `(2,1,0,0x700000,0x100000,4096,1,256,2,3,0,0x100000)`.
- **SP 800-90B cutoffs** used above (`alpha = 2^-20`, `H = 2` bits per byte sample): RCT `1 + ceil(20 / 2) = 11`; APT `1 + CRITBINOM(512, 1/4, 1 - 2^-20) = 177`.

### C.2 `AOSEJ1` Records

- `INTENT(seq = 7, blk = 4, aux = 0)`: `414f534a010200000700000000000000040000000000000000000000ec505b96` (`hdr_crc32c = 0x965b50ec`).
- `DONE(seq = 8, blk = 4, aux = 1)`: `414f534a0103000008000000000000000400000000000000010000004607f505` (`hdr_crc32c = 0x05f50746`).
- `PROG(seq = 9, blk = 4, aux = 0)`: `414f534a0104000009000000000000000400000000000000000000001afc24a3` (`hdr_crc32c = 0xa324fc1a`).
- Reference check: `crc32c("123456789") == 0xE3069283` (identical to AlienFS Appendix A.3).

### C.3 Minimal DTB

Source: root `#address-cells = <2>`, `#size-cells = <2>`, `compatible = "linux,dummy-virt"`; `/chosen` with `rng-seed = [00 01 .. 1f]` and `stdout-path = "/pl011@9000000"`; `/pl011@9000000` with `compatible = "arm,pl011", "arm,primecell"`, `reg = <0x0 0x09000000 0x0 0x1000>`, `interrupts = <0 1 4>`. Header version 17, last compatible version 16, empty reservation map, strings in first-use order. Expected: `totalsize = 410`, `size_dt_struct = 280`, `size_dt_strings = 74`, `sha256 = 56fec7480704da266a6ae1df548ace03f9825432bc841f6b9400c08f06b80630`; decoded UART base `0x09000000` size `0x1000`, INTID `33` level-high, 32-byte boot seed.

### C.4 ACPI RSDP v2

`OEMID = "ALIEN "`, `revision = 2`, `RsdtAddress = 0`, `Length = 36`, `XsdtAddress = 0x07FE0000`: `checksum = 0x56`, `extended checksum = 0xd7`, bytes `525344205054522056414c49454e200200000000240000000000fe0700000000d7000000`.

### C.5 NVMe Submission Queue Entries

- `READ` (`CID = 1`, `NSID = 1`, `PRP1 = 0x100000`, `SLBA = 0x10`, `NLB = 7`): `02000100010000000000000000000000000000000000000000001000000000000000000000000000100000000000000007000000000000000000000000000000`.
- `WRITE` with FUA (`CID = 2`, `NSID = 1`, `PRP1 = 0x101000`, `SLBA = 0x800`, `NLB = 7`): `01000200010000000000000000000000000000000000000000101000000000000000000000000000000800000000000007000040000000000000000000000000`.

### C.6 Time Interval Widening

`lo = 1796682878000`, `hi = 1796682878500`, `elapsed_ms = 3600000`, `drift_ppm = 100`, `floor = 1796682000000`: `d = 360`, `lo_at = 1796686477640`, `hi_at = 1796686478860`.
