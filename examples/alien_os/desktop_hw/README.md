# AlienOS Bare-Metal `1280 x 800` KVM Desktop (`T3-HW`)

Bare-metal x86-64 `1280 x 800` graphical desktop executing live on Linux `/dev/kvm` via a dedicated zero-external-runtime-dependency C11 VMM ([`desktop_hw_vmm.c`](desktop_hw_vmm.c)) and freestanding 64-bit guest kernel ([`desktop_hw_guest.c`](desktop_hw_guest.c)), paired with the Appendix B.5 `T3-HW` profile vector ([`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln)) and pure hardware-adapter stack ([`lib/os_ui_hw.aln`](../../../lib/os_ui_hw.aln), [`lib/os_ui_access.aln`](../../../lib/os_ui_access.aln), [`lib/os_display_paint.aln`](../../../lib/os_display_paint.aln)).

## Architecture & Live `/dev/kvm` Scope

All six scenarios (A, B, C, D, E, and F) execute real x86-64 guest machine instructions inside `KVM_RUN` on a 32 MiB 64-bit guest VM (`image_kind = "bare_metal_t3_hw_1280x800"`) with hardware Ring-0 / Ring-3 CR3 page-table isolation, a PC Client PTP TPM 2.0 CRB MMIO device, and VirtIO-GPU / VirtIO-Input MMIO:

- **Hardware Ring-0 / Ring-3 CR3 Isolation (`desktop_hw_entry.S`, `desktop_hw_guest.ld`, `desktop_hw_guest.c`):**
  - **64-Bit GDT, TSS & IDT:** The guest installs a 64-bit GDT with Ring-0 CS/DS (`0x08`/`0x10`), Ring-3 DS/CS (`0x1B`/`0x23`), and a 64-bit TSS (`0x28`) with dedicated Ring-0 trap stack (`RSP0`), plus a 256-entry IDT wiring `#GP` (vector 13), `#PF` (vector 14), and a DPL-3 `INT 0x80` syscall gate (`SYS_UI_COMMIT`, `SYS_APP_EXIT`).
  - **Ring-0 Kernel/TCB CR3 (`CPL=0`, `dom=14`):** 4-level 4 KiB page tables (`PML4 -> PDPT -> PD -> PT`) mapping guest RAM, the `1280 x 800 x 4` scanout framebuffer (`0x01000000`), VirtIO-GPU/Input MMIO (`0xD0002000`, `0xD0003000`), FloorPort MMIO (`0xD0004000`), and TPM 2.0 CRB MMIO (`0xFED40000`) strictly supervisor-only (`PTE_U = 0`).
  - **Ring-3 App User CR3 (`CPL=3`, `dom=4`/`dom=6`):** Maps ONLY the dedicated page-aligned `.user_text` code section (`0x00400000`, `PTE_P | PTE_U`, read-only executable), the 64 KiB Ring-3 app stack (`0x00500000`, `PTE_P | PTE_W | PTE_U | PTE_NX`, bracketed by unmapped guard pages), and the 4 MiB private off-screen RGBA surface buffer (`0x00600000`, `PTE_P | PTE_W | PTE_U | PTE_NX`). The `1280 x 800` scanout framebuffer (`0x01000000`, including the `1280 x 40` TCB strip `0x01000000..0x01032000`), VirtIO MMIO, and TPM 2.0 CRB MMIO (`0xFED40000`) are completely unmapped (`PTE_P = 0`), while Ring-0 trap/kernel pages (`0x00000000..0x003FFFFF`) are supervisor-only (`PTE_U = 0`).
  - **Confined App Commit (`SYS_UI_COMMIT`):** Normal apps (such as `AlienPic`, `dom=6`) execute in real `CPL=3`, draw into their private surface (`0x00600000`), and invoke `SYS_UI_COMMIT`. Ring-0 validates `dst_y >= 40` and surface bounds before blitting into `[0, 1280) x [40, 800)`, rejecting any commit targeting `[0, 40)`.
- **Guest Physical Memory & MMIO Contract ([`desktop_hw_abi.h`](desktop_hw_abi.h)):**
  - `0x00100000`: freestanding 64-bit Ring-0 kernel ELF (`desktop_hw_guest.elf`).
  - `0x00400000`: `.user_text` Ring-3 app code page (`ring3_app_alienpic`, `ring3_rogue_app_strip`, `ring3_rogue_app_tpm`).
  - `0x00500000`: 64 KiB Ring-3 app stack (`DHW_APP_STACK_GPA`).
  - `0x00600000`: 4 MiB Ring-3 private off-screen RGBA surface (`DHW_APP_SURF_GPA`).
  - `0x01000000`: `1280 x 800 x 4` (`4,096,000 B`) RGBA8 VirtIO-GPU scanout framebuffer dumped by the VMM as a binary `P6` PPM (`3,072,016 B`).
  - `0xD0002000`: VirtIO-GPU MMIO aperture (`KVM_EXIT_MMIO`) for framebuffer registration, deterministic virtual clock, and tagged scanout flushes (`UNLOCKED_A`, `CONSENT_PEND`, `CONSENT_ALLOW`, `LOCKED_C`, `UNLOCKED_D`, `ROGUE_E`, `PTR_F`).
  - `0xD0003000`: VirtIO-Input MMIO aperture (`KVM_EXIT_MMIO`) delivering sequenced keyboard, passphrase, mouse pointer move (`DHW_INP_PTR_MOVE`), and pointer button (`DHW_INP_PTR_BTN`) events into the running guest.
  - `0xFED40000`: PC Client PTP TPM 2.0 CRB MMIO aperture (`unified_x64/vmm_tpm.h` wire protocol) supporting `TPM2_Startup`, `TPM2_NV_ReadPublic`, `TPM2_NV_DefineSpace`, `TPM2_NV_Increment`, `TPM2_NV_Read`, and `TPM2_NV_Write` (rejecting direct counter writes with `TPM_RC_NV_AUTHORIZATION`), backed by an atomic 3-barrier (`tmp + fsync + rename + dir fsync`) CRC32C + monotonic `nv_gen` TPM NV image (`--tpm-nv <path>`, fail-closed with `--require-tpm-nv`).
  - `0xD0004000`: Legacy FloorPort MMIO aperture (`AOSF` CRC32C file, kept alongside TPM 2.0 CRB for compatibility).
  - `0x3F8` / `0x604`: COM1 serial telemetry and clean VMM shutdown via `KVM_EXIT_IO`.
- **Byte-Exact `1280 x 40` TCB Strip Proof:**
  - The guest embeds the exact 95-glyph `5 x 8 -> 8 x 16` bitmap table from [`lib/os_ui_font.aln`](../../../lib/os_ui_font.aln) ([`desktop_hw_font.h`](desktop_hw_font.h)) and implements the exact `draw-strip-into!` algorithm of [`lib/os_display_paint.aln`](../../../lib/os_display_paint.aln).
  - For every captured `1280 x 800` guest PPM, [`desktop_hw_runner.aln`](desktop_hw_runner.aln) verifies all `204,800` RGBA8 bytes of `[0, 1280) x [0, 40)` via `paint/os-paint-strip-verify` AND enforces a 3-way 52-bit FNV-1a lockstep between the guest's COM1-reported `strip_fnv`, the captured PPM strip, and `paint/os-paint-strip-scratch`.
- **Appendix B.5 `T3-HW` Profile & Binary Authentication:**
  - [`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln) pins the canonical 7-row, 882-byte `1280 x 800` Appendix B.5 `T3-HW` `AOSD1` profile (`e944e1c5c5208aaecfea67adf203f7dbba2371d6d95c12fcdc7460f4743b93ec`) and validates `AOSD1` + `AOSP1` cross-confinement.
  - `desktop_hw_manifest.sexp` pins `image_kind`, `t3_hw_profile_aosd1`, `vmm_sha256`, and `guest_sha256`. Both `build_desktop_hw.aln --check-only` and `desktop_hw_runner.aln` authenticate every artifact via `stat` (owner/type/mode, rejecting symlinks and group-/world-writable paths) and SHA-256 before executing `desktop_hw_vmm`. Callers can additionally bind an external trust anchor via `--pin-vmm-sha256 <hex>` and `--pin-guest-sha256 <hex>`.
  - `build_desktop_hw.aln` compiles `desktop_hw_guest.elf` with `-mgeneral-regs-only -mno-sse -mno-sse2 -mno-mmx -mno-avx` (verified at build time via `objdump -d` to contain 0 `xmm`/`ymm` instructions) so the freestanding guest never triggers `#UD` without `CR4.OSFXSR`.

## Live `/dev/kvm` Scenarios

- **Scenario A (Unlocked `1280 x 800` Desktop Scanout + Ring-3 `AlienPic` Commit + Byte-Exact Strip + P3 Latch):**
  - Ring-0 TCB renders the `1280 x 40` unlocked TCB strip (`Keys: AlienPic` / `app` / `12:00`) and window chrome, then drops into real `CPL=3` (`dom=6`, `CR3 = app_cr3`) where `AlienPic` renders its sunset canvas into its private surface and commits via `SYS_UI_COMMIT`.
  - Host verifies `3,072,016 B` fresh `P6` PPM, byte-exact `os-paint-strip-verify`, 3-way FNV-1a match (`1170699308421657`), live non-black app pixels, `r3_dom=6 r3_commits=1`, and `os_ui_hw` P3 scanout latch.
- **Scenario B (VirtIO-Input 400 ms Quiet-Window Consent inside Guest + Differential P7 Parity):**
  - Guest anchors its 400 ms quiet window at the overlay-commit timestamp read from `DHW_GPU_REG_CLOCK_MS`, resets on competing input events, and requires an observed focus anchor before accepting `KEY_ENTER`.
  - Guest rejects premature `Enter` (`dt = 140 ms < 400 ms`), commits `ALLOW` at `440 ms`, updates the overlay `GRANTED` badge, and seals the secure consent strip (`strip_fnv=2374355733402381`). Host feeds the exact same event list through `lib/os_ui_hw.aln` (`os-ui-hw-input-commit-act`) for differential parity, including negative checks.
- **Scenario C (SAK Lock Barrier + TPM 2.0 CRB NV & P8 `wctr` Anti-Rollback + 100% App-Region Blanking):**
  - VMM injects hardware SAK (`KEY_SYSRQ`). Guest advances the TPM 2.0 CRB monotonic NV index `0x01A1B00E` (`1 -> 2` via `TPM2_NV_Increment` and verifies `TPM2_NV_Write` returns `TPM_RC_NV_AUTHORIZATION`), verifies FloorPort anti-rollback (`rollback_rejects=2`), blanks all `972,800` app pixels in `[0, 1280) x [40, 800)` to opaque black, and latches the `LOCKED` strip (`strip_fnv=375728849693417`).
  - Host scans 100% of all `972,800` pixels row-by-row (`0` leaked pixels, zero striding, verified by corner-pixel tamper check) and couples `os_ui_hw` P3/P7 lock fence transitions.
- **Scenario D (Passphrase Unlock + Ring-3 Restoration + P3 Gap Custody + P6 LED):**
  - While locked and 100% blanked, VMM injects a wrong passphrase (`wrong-pass`) followed by the valid passphrase (`alien-hw-unlock`).
  - Guest verifies SHA-256 against the provisioned digest, restores `1280 x 800` apps via Ring-3 `SYS_UI_COMMIT` and the `12:02` strip (`strip_fnv=3644438029601`), and host verifies both locked and unlocked PPMs plus `os_ui_hw` P3 vblank gap custody and P6 LED power-off enforcement.
- **Scenario E (Adversarial Ring-3 CR3 `#PF` Rogue-App Containment + Cross-Restart TPM 2.0 NV Rollback Rejection):**
  - Run 1 advances TPM 2.0 CRB NV `wctr` (`1 -> 2`, persisted atomically to `--tpm-nv`), renders the `1280 x 40` TCB strip, and launches two real `CPL=3` rogue apps: `dom=4` attempts a forged `SYS_UI_COMMIT` (`y=10 < 40`, rejected by Ring-0) followed by a direct store to `0x01000000` (TCB strip), and `dom=6` attempts a direct store to `0xFED40000` (TPM 2.0 CRB MMIO).
  - Hardware MMU traps `#PF` (vector 14) on both attacks with exact `CR2` (`0x01000000` and `0xFED40000`) and `err=6` (`PF_USER | PF_WRITE`). Ring-0 quarantines each offending domain cleanly and proves 0 bytes altered in `[0, 1280) x [0, 40)` (`strip_fnv=1170699308421657`).
  - Run 2 cold-boots a fresh KVM VM against the persisted `--tpm-nv` (`--require-tpm-nv`) with a stale sealed blob (`--sealed-wctr 1`): the guest reads TPM NV `wctr = 2` via `TPM2_NV_Read` and rejects it with `TPM_NV_ROLLBACK`. A 1-byte tampered TPM NV file is also rejected fail-closed by CRC32C verification.
- **Scenario F (Live VirtIO-Input Mouse Pointer + Click Hit-Test Confinement + Root 7 Differential Parity):**
  - VMM injects 8 sequenced pointer move/click events (`--ptr-move`, `--ptr-btn`) across unlocked desktop, secure consent overlay (`KEY_E`), and locked screen (`KEY_SYSRQ`): TCB strip click `(20, 16)` -> `DISPLAY (1)`, `AlienPic` client click `(300, 200)` -> `OWNER (2)`, titlebar decor click `(300, 105)` -> `DISPLAY (1)`, negative/positive OOB clicks `(-10, 200)` and `(1400, 200)` -> `DROP (0)`, unauthenticated pointer click `(300, 200)` -> `DROP (0)`, click `(300, 200)` over secure consent overlay -> `DISPLAY (1)`, and click `(300, 200)` while `LOCKED` -> `DROP (0)`.
  - Host verifies 8/8 exact differential parity between every guest-logged routing decision and the formally verified `lib/os_ui_access.aln` Root 7 (`os-ui-ptr-route-core`).

## Files

- [`desktop_hw_abi.h`](desktop_hw_abi.h): shared guest/VMM memory map, Ring-3 syscall/PF ABI, TPM 2.0 CRB MMIO constants, and VirtIO-GPU / VirtIO-Input / FloorPort registers.
- [`desktop_hw_font.h`](desktop_hw_font.h): exact 95-glyph `5 x 8` bitmap table from `lib/os_ui_font.aln`.
- [`desktop_hw_entry.S`](desktop_hw_entry.S) and [`desktop_hw_guest.ld`](desktop_hw_guest.ld): 64-bit bare-metal entry, GDT/TSS/IDT loaders, Ring-0/Ring-3 `IRETQ` + `INT 0x80` + `#PF`/`#GP` trampolines, and page-separated `.user_text` linker script.
- [`desktop_hw_guest.c`](desktop_hw_guest.c): freestanding x86-64 `1280 x 800` KVM guest implementing Ring-3 CR3 isolation, TPM 2.0 CRB driver, Root 7 pointer router, and Scenarios A..F.
- [`desktop_hw_vmm.c`](desktop_hw_vmm.c): zero-external-runtime-dep C11 Linux `/dev/kvm` VMM with TPM 2.0 CRB NV device, VirtIO-GPU, VirtIO-Input pointer/key injection, and FloorPort.
- [`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln): pure Appendix B.5 `T3-HW` profile vector, Netpbm `P6` PPM parser, strip RGBA extractor, and zero-striding blanking scanner.
- [`build_desktop_hw.aln`](build_desktop_hw.aln): executable builder emitting `desktop_hw_vmm`, `desktop_hw_guest.elf`, and authenticated `desktop_hw_manifest.sexp` into a private `0700` directory.
- [`desktop_hw_runner.aln`](desktop_hw_runner.aln): executable runner authenticating manifest SHA-256s and driving live `/dev/kvm` Scenarios A..F (plus `--scenario offline`, `--check-profile`, `--check-ppm`, `--verify-ppm`).

## Build, Run & Test

```sh
# 1. Build the bare-metal 1280x800 KVM VMM, guest ELF, and authenticated manifest
WORK_DIR=$(mktemp -d /tmp/alien-desktop-hw-XXXXXX)
chmod 0700 "$WORK_DIR"
./build/alien-run --lib-dir lib examples/alien_os/desktop_hw/build_desktop_hw.aln "$WORK_DIR"

# 2. Run all 6 live /dev/kvm scenarios (and optionally save captured 1280x800 PPMs)
./build/alien-run --lib-dir lib examples/alien_os/desktop_hw/desktop_hw_runner.aln \
  --work-dir "$WORK_DIR" --save-ppm-dir "$WORK_DIR/ppms" --require-kvm

# 3. Run the 8-group bare-metal KVM desktop test suite (fails closed on missing /dev/kvm)
./build/alien-run --lib-dir lib tests/run_os_desktop_hw_kvm_test.aln --require-kvm

# 4. Run the companion pure T3-HW adapter unit suite
./build/alien-run --lib-dir lib tests/run_os_desktop_hw_test.aln
```
