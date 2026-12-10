# AlienOS Bare-Metal `1280 x 800` KVM Desktop (`T3-HW`)

Bare-metal x86-64 `1280 x 800` graphical desktop executing live on Linux `/dev/kvm` via a dedicated zero-external-runtime-dependency C11 VMM ([`desktop_hw_vmm.c`](desktop_hw_vmm.c)) and freestanding 64-bit guest kernel ([`desktop_hw_guest.c`](desktop_hw_guest.c)), paired with the Appendix B.5 `T3-HW` profile vector ([`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln)) and pure hardware-adapter stack ([`lib/os_ui_hw.aln`](../../../lib/os_ui_hw.aln), [`lib/os_display_paint.aln`](../../../lib/os_display_paint.aln)).

## Architecture & Live `/dev/kvm` Scope

All four scenarios (A, B, C, and D) execute real x86-64 guest machine instructions inside `KVM_RUN` on a 32 MiB identity-mapped 64-bit guest VM (`image_kind = "bare_metal_t3_hw_1280x800"`):

- **Guest Physical Memory & MMIO Contract ([`desktop_hw_abi.h`](desktop_hw_abi.h)):**
  - `0x00100000`: freestanding 64-bit guest kernel ELF (`desktop_hw_guest.elf`, entered via [`desktop_hw_entry.S`](desktop_hw_entry.S) and [`desktop_hw_guest.ld`](desktop_hw_guest.ld)).
  - `0x01000000`: `1280 x 800 x 4` (`4,096,000 B`) RGBA8 VirtIO-GPU framebuffer written directly by guest code and dumped by the VMM as a binary `P6` PPM (`3,072,016 B`).
  - `0xD0002000`: VirtIO-GPU MMIO aperture (`KVM_EXIT_MMIO`) for framebuffer registration and tagged scanout flushes (`UNLOCKED_A`, `CONSENT_PEND`, `CONSENT_ALLOW`, `LOCKED_C`, `UNLOCKED_D`).
  - `0xD0003000`: VirtIO-Input MMIO aperture (`KVM_EXIT_MMIO`) delivering sequenced keyboard and passphrase events with millisecond timestamps into the running guest.
  - `0xD0004000`: P8 Hardware Keystore MMIO aperture (`KVM_EXIT_MMIO`) enforcing in-guest monotonic `wctr` sealing backed by an atomically written (`tmp + fsync + rename + dir fsync`) CRC32C-checked local FloorPort file (`AOSF`), rejecting stale `wctr <= cur_wctr` replays with `DHW_KS_ERR_ROLLBACK` and supporting `--require-floor` fail-closed startup. Note: the local host CRC32C FloorPort file provides crash-consistent persistence and in-guest `wctr` monotonic enforcement; adversarial host-file rollback defense requires hardware TPM NV storage as in `examples/alien_os/unified_x64/ktpm.c` + `kkeystore.c`.
  - `0x3F8` / `0x604`: COM1 serial telemetry and clean VMM shutdown via `KVM_EXIT_IO`.
- **Byte-Exact `1280 x 40` TCB Strip Proof:**
  - The guest embeds the exact 95-glyph `5 x 8 -> 8 x 16` bitmap table from [`lib/os_ui_font.aln`](../../../lib/os_ui_font.aln) ([`desktop_hw_font.h`](desktop_hw_font.h)) and implements the exact `draw-strip-into!` algorithm of [`lib/os_display_paint.aln`](../../../lib/os_display_paint.aln).
  - For every captured `1280 x 800` guest PPM, [`desktop_hw_runner.aln`](desktop_hw_runner.aln) verifies all `204,800` RGBA8 bytes of `[0, 1280) x [0, 40)` via `paint/os-paint-strip-verify` AND enforces a 3-way 52-bit FNV-1a lockstep between the guest's COM1-reported `strip_fnv`, the captured PPM strip, and `paint/os-paint-strip-scratch`.
- **Appendix B.5 `T3-HW` Profile & Binary Authentication:**
  - [`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln) pins the canonical 7-row, 882-byte `1280 x 800` Appendix B.5 `T3-HW` `AOSD1` profile (`e944e1c5c5208aaecfea67adf203f7dbba2371d6d95c12fcdc7460f4743b93ec`) and validates `AOSD1` + `AOSP1` cross-confinement.
  - `desktop_hw_manifest.sexp` pins `image_kind`, `t3_hw_profile_aosd1`, `vmm_sha256`, and `guest_sha256`. Both `build_desktop_hw.aln --check-only` and `desktop_hw_runner.aln` authenticate every artifact via `stat` (owner/type/mode, rejecting symlinks and group-/world-writable paths) and SHA-256 before executing `desktop_hw_vmm`. Callers can additionally bind an external trust anchor via `--pin-vmm-sha256 <hex>` and `--pin-guest-sha256 <hex>`.
  - `build_desktop_hw.aln` compiles `desktop_hw_guest.elf` with `-mgeneral-regs-only -mno-sse -mno-sse2 -mno-mmx -mno-avx` (verified at build time via `objdump -d` to contain 0 `xmm`/`ymm` instructions) so the freestanding guest never triggers `#UD` on GCC 12+ or Clang without `CR4.OSFXSR`.
  - Both scripts default to a private `mktemp -d` (`chmod 0700`) work directory owned by the current UID, reject symlinks and group-/world-writable paths, and write FloorPort and PPM outputs into fresh per-invocation subdirectories so stale PPMs are never reused.

## Live `/dev/kvm` Scenarios

- **Scenario A (Unlocked `1280 x 800` Desktop Scanout + Byte-Exact Strip + P3 Latch):**
  - Guest renders the `1280 x 40` unlocked TCB strip (`Keys: AlienPic` / `app` / `12:00`) and live app windows (`AlienPic` + `AlienFiles`) in `[0, 1280) x [40, 800)`.
  - Host verifies `3,072,016 B` fresh `P6` PPM, byte-exact `os-paint-strip-verify`, 3-way FNV-1a match (`1170699308421657`), live non-black app pixels, and `os_ui_hw` P3 scanout latch.
  - Set `ALIEN_HW_KVM_OUT_PPM=<path>` (or pass `--save-ppm-dir DIR`) to save the captured `1280 x 800` bare-metal KVM desktop PPM for inspection.
- **Scenario B (VirtIO-Input 400 ms Quiet-Window Consent inside Guest + Differential P7 Parity):**
  - Guest anchors its 400 ms quiet window at the actual overlay-commit timestamp read from `DHW_GPU_REG_CLOCK_MS`, resets the quiet window on every competing input event, and requires an observed focus anchor before accepting `KEY_ENTER`.
  - VMM injects `KEY_TAB` (`100..110 ms`), premature `KEY_ENTER` (`250..260 ms`, `dt = 140 ms < 400 ms`), and post-quiet-window `KEY_ENTER` (`700..710 ms`, `dt = 440 ms >= 400 ms`) into the running guest.
  - Guest rejects premature `Enter` (`DESKTOP_HW_CONSENT_REJECT reason=quiet_window elapsed_ms=140`), commits `ALLOW` at `440 ms` (`DESKTOP_HW_CONSENT_ALLOW elapsed_ms=440`), updates the overlay `GRANTED` badge, and seals the secure consent strip (`strip_fnv=2374355733402381`). Host feeds the exact same event list and guest-reported `overlay_commit_ms` through `lib/os_ui_hw.aln` (`os-ui-hw-input-commit-act`) for differential parity, including negative checks that Tab-press-50ms-before-Enter (`1:15:1:600, 1:28:1:650`) and lone Enter without a focus anchor are rejected by both guest and `os_ui_hw`.
- **Scenario C (SAK Lock Barrier + P8 `wctr` Anti-Rollback + 100% App-Region Blanking):**
  - VMM injects hardware SAK (`KEY_SYSRQ`) into the running guest. Guest tests and verifies rejection of stale `wctr` replays (`rollback_rejects=2`), seals monotonic `wctr` (`1 -> 2`, persisted to FloorPort), blanks all `972,800` app pixels in `[0, 1280) x [40, 800)` to opaque black, and latches the `LOCKED` strip (`strip_fnv=375728849693417`).
  - Host scans 100% of all `972,800` pixels row-by-row via `string-eq-at` (`0` leaked pixels, zero striding, verified by corner-pixel tamper self-check) and couples `os_ui_hw` P3/P7 lock fence transitions.
- **Scenario D (Passphrase Unlock + P3 Gap Custody + P6 LED):**
  - While locked and 100% blanked, VMM injects a wrong passphrase (`wrong-pass`) followed by the valid passphrase (`alien-hw-unlock`).
  - Guest verifies SHA-256 against the provisioned digest (rejecting the wrong attempt while remaining locked, unlocking on the valid attempt), restores live `1280 x 800` app windows and the `12:02` strip (`strip_fnv=3644438029601`), and host verifies both locked and unlocked PPMs plus `os_ui_hw` P3 vblank gap custody and P6 LED power-off enforcement.

## Files

- [`desktop_hw_abi.h`](desktop_hw_abi.h): shared guest/VMM physical memory map and VirtIO-GPU / VirtIO-Input / P8 Keystore MMIO ABI.
- [`desktop_hw_font.h`](desktop_hw_font.h): exact 95-glyph `5 x 8` bitmap table from `lib/os_ui_font.aln`.
- [`desktop_hw_entry.S`](desktop_hw_entry.S) and [`desktop_hw_guest.ld`](desktop_hw_guest.ld): minimal 64-bit bare-metal entry and linker script.
- [`desktop_hw_guest.c`](desktop_hw_guest.c): freestanding x86-64 `1280 x 800` KVM guest implementing Scenarios A, B, C, and D.
- [`desktop_hw_vmm.c`](desktop_hw_vmm.c): zero-external-runtime-dep C11 Linux `/dev/kvm` VMM.
- [`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln): pure Appendix B.5 `T3-HW` profile vector, Netpbm `P6` PPM parser, strip RGBA extractor, and zero-striding blanking scanner.
- [`build_desktop_hw.aln`](build_desktop_hw.aln): executable builder emitting `desktop_hw_vmm`, `desktop_hw_guest.elf`, and authenticated `desktop_hw_manifest.sexp` into a private `0700` directory.
- [`desktop_hw_runner.aln`](desktop_hw_runner.aln): executable runner authenticating manifest SHA-256s and driving live `/dev/kvm` Scenarios A, B, C, and D (plus `--scenario offline`, `--check-profile`, `--check-ppm`, `--verify-ppm`).

## Build, Run & Test

```sh
# 1. Build the bare-metal 1280x800 KVM VMM, guest ELF, and authenticated manifest
WORK_DIR=$(mktemp -d /tmp/alien-desktop-hw-XXXXXX)
chmod 0700 "$WORK_DIR"
./build/alien-run --lib-dir lib examples/alien_os/desktop_hw/build_desktop_hw.aln "$WORK_DIR"

# 2. Run all 4 live /dev/kvm scenarios (and optionally save captured 1280x800 PPMs)
./build/alien-run --lib-dir lib examples/alien_os/desktop_hw/desktop_hw_runner.aln \
  --work-dir "$WORK_DIR" --save-ppm-dir "$WORK_DIR/ppms" --require-kvm

# 3. Run the 6-group bare-metal KVM desktop test suite (fails closed on missing /dev/kvm)
./build/alien-run --lib-dir lib tests/run_os_desktop_hw_kvm_test.aln --require-kvm

# 4. Run the companion pure T3-HW adapter unit suite
./build/alien-run --lib-dir lib tests/run_os_desktop_hw_test.aln
```
