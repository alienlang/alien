# AlienOS Bare-Metal KVM Graphical Desktop Dev-Fixture & `T3-HW` Bridge

Bare-metal x86-64 graphical desktop integration running on Linux `/dev/kvm` via the native zero-external-dependency VMM ([`kvm_unified.c`](../unified_x64/kvm_unified.c)), live VirtIO-GPU 2D scanout, live VirtIO-Input event streams, and the pure hardware-adapter stack ([`lib/os_ui_hw.aln`](../../../lib/os_ui_hw.aln) and [`lib/os_display_paint.aln`](../../../lib/os_display_paint.aln)).

## Honest Profile vs Dev-Fixture Scope

This directory maintains an explicit boundary between the live `/dev/kvm` guest image and the separately attested Appendix B.5 `T3-HW` profile vector, recorded in `desktop_hw_manifest.sexp` and in runner output:

- **Live KVM Guest Dev-Fixture (`image_kind = "dev_fixture_capstone_w2_320x200"`):**
  - `desktop_hw_w2.img` embeds Capstone's 5-row demo `AOSD1` policy and boots the 4-vCPU x86-64 microkernel (`unified.elf`) plus Ring-3 trusted display server ([`user_cap_display.c`](../unified_x64/user_cap_display.c)) on a `320 x 200` VirtIO-GPU 2D scanout (`[0, 168)` untrusted client area, `[168, 200)` kernel-owned trusted overlay band).
  - Live KVM runs are labeled `[KVM-GUEST: dev_fixture_capstone_w2_320x200]`.
- **Separately Attested Appendix B.5 `T3-HW` Profile Vector (`t3_hw_profile_aosd1`):**
  - [`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln) pins the canonical 7-row, 882-byte `1280 x 800` Appendix B.5 `T3-HW` `AOSD1` profile (`strip_h = 40`, `sak_chord = 2`, `privacy_led_class = 1`, `UI-SCENE-RING = 32`, `UI-MAX-INPUT-LAG-MS = 100`, `EV-L`, `takeover_credits = 2`, hardware keystore required, zero network/FS boot grants for system domains `11`, `14`, `16`, and `17`).
  - Pins `t3_hw_profile_aosd1 = e944e1c5c5208aaecfea67adf203f7dbba2371d6d95c12fcdc7460f4743b93ec` and validates `AOSD1` + `AOSP1` cross-confinement via `os_ui_profiles` and `os_ui_cert`.
- **Manifest & Binary Authentication:**
  - `desktop_hw_manifest.sexp` binds `image_kind`, `t3_hw_profile_aosd1`, `vmm_sha256` (actual SHA-256 of `kvm_unified`), `image_sha256` (actual SHA-256 of `desktop_hw_w2.img`), and all ELF artifact digests.
  - Both `build_desktop_hw.aln --check-only` and `desktop_hw_runner.aln` authenticate `kvm_unified`, `unified.elf`, and `desktop_hw_w2.img` against `desktop_hw_manifest.sexp` before executing `kvm_unified`.
- **Private Work Directories & Fresh Per-Invocation Outputs:**
  - Both scripts default to a freshly created private `mktemp -d` (`chmod 0700`) directory owned by the current UID and reject user-supplied symlinks, non-owner directories, or world-writable directories via `stat`.
  - Mutable FloorPort and scanout PPM files are always written inside a fresh per-invocation `mktemp -d` subdirectory (`chmod 0700`) and verified absent before launch and non-empty after exit so stale PPMs are never reused.

## Verification Coverage

- **Pure P6 PPM Parser & Full-Band Trusted Overlay Verifier ([`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln)):**
  - `parse-ppm-p6` supports full Netpbm whitespace (`SP`, `HT`, `LF`, `VT`, `FF`, `CR`), LF- and CR-terminated `#` comments, strict bounds (`<= 3840 x 2160`, `maxval = 255`), exact payload sizing, and untouched byte-0 binary raster preservation.
  - `ppm-verify-w2-consent-scanout` exhaustively checks every pixel of all `32 x 320` pixels in `[0, 320) x [168, 200)` (full border rows/columns, zero spoofed red pixels, exact button geometry, per-character glyph coverage across the full disclosure string plus `DENY` and `ALLOW` labels, and deterministic full-band + client SHA-256 pins).
- **Scenarios ([`desktop_hw_runner.aln`](desktop_hw_runner.aln)):**
  - **Scenario A (Live KVM Consent + Coupled Software Bridges):** Boots 4-vCPU KVM with `--scanout-ppm` (fresh per-invocation path) and `--tab-delay-ms 250 --input-delay-ms 900`, verifies `CAPSTONE_W2_OK`, FloorPort `1 -> 2`, and full-band `320 x 200` PPM integrity (`[KVM-GUEST]`), then feeds real measured `elapsed_ms`, `first_flush_us`, `floor_after`, and PPM-derived submission ID into `lib/os_ui_hw.aln` P3/P7 bridges and `lib/os_display_paint.aln` TCB strip sealing (`[BRIDGE-SW]`).
  - **Scenario B (Live KVM Premature Enter `< 400 ms` + P7 Quiet-Window Parity):** Boots 4-vCPU KVM with `--input-delay-ms 100` and fresh `--scanout-ppm`, verifies `CAPSTONE_W2_CONSENT_ERR src=14 err=9`, `CAPSTONE_DOM_END dom_id=6 why=1 code=7`, and Allow-focused overlay presentation (`[KVM-GUEST]`), then verifies exact quiet-window rejection (`ERR_STATE: competing event/loss/auth inside conservative quiet window`) in `lib/os_ui_hw.aln` P7 (`[BRIDGE-SW]`).
  - **Scenario C (Live App Clearing + SAK Lock Fence + 100% Pixel Scan):** Composes a visible non-black app surface (`320 x 160`) into a `1280 x 800` framebuffer, asserts non-black client pixels exist, drives `SAK -> LOCKING -> keystore barrier -> LOCKED` on that live display state, and checks all `972,800` pixels in `[0, 1280) x [40, 800)` row-by-row via `u8-vec-eq-range` against an opaque-black row (`0` residual pixels, zero striding).
  - **Scenario D (P3 Vblank Gap Custody + P6 Sensor/LED Power-Off):** Verifies `os-ui-hw-scanout-vblank` gap custody pinning/reconciliation and `os-ui-hw-sensor-power-ack` / `power-off-obs` LED readback enforcement.
- **Strict CLI & Isolation Invariants:**
  - `--scenario` is restricted to `all|a|b|c|d|offline` (exit `2` otherwise), `--require-kvm` is rejected on non-KVM modes (`offline`, `c`, `d`, `--check-profile`, `--check-ppm`, `--verify-ppm`), and exit `0` requires at least one passing scenario.
  - Group 1 of [`tests/run_os_desktop_hw_kvm_test.aln`](../../../tests/run_os_desktop_hw_kvm_test.aln) performs a `parse-lisp` AST transitive import audit across `t3_hw_profile_vector.aln`, `build_desktop_hw.aln`, and `desktop_hw_runner.aln` (failing closed on unresolved imports or any transitive `desktop_wasm`, `os_keystore_fixture`, or `os_keystore_sim` import).

## Files

- [`t3_hw_profile_vector.aln`](t3_hw_profile_vector.aln): pure Appendix B.5 `T3-HW` profile vector, `AOSD1` certificate check, Netpbm `P6` PPM parser, and full-band `[0, 320) x [168, 200)` TCB overlay verifiers.
- [`build_desktop_hw.aln`](build_desktop_hw.aln): executable builder emitting `kvm_unified`, `unified.elf`, Ring-3 ELFs, `desktop_hw_w2.img`, and authenticated `desktop_hw_manifest.sexp` into a private `0700` directory (never touching `build/`).
- [`desktop_hw_runner.aln`](desktop_hw_runner.aln): executable runner authenticating manifest SHA-256s and driving live `/dev/kvm` Scenarios A and B plus software-bridge Scenarios C and D (supports `--save-ppm-dir DIR` and `--verify-ppm FILE`).
- [`tests/run_os_desktop_hw_kvm_test.aln`](../../../tests/run_os_desktop_hw_kvm_test.aln): 5-group test suite covering AST MOD isolation, PPM/CLI/work-dir guards, live KVM Scenarios A and B, full-band tamper, binary authentication, stale-PPM rejection, and full `T3-HW` lock/custody/LED lifecycles.

## Build, Run & Test

```sh
export PATH="$PWD/build:$PATH"

# 1. Create a private 0700 work directory and build the KVM dev-fixture & manifest
WORK_DIR=$(mktemp -d /tmp/alien-desktop-hw-XXXXXX)
chmod 0700 "$WORK_DIR"
./build/alien-run --lib-dir lib examples/alien_os/desktop_hw/build_desktop_hw.aln "$WORK_DIR"

# 2. Run all 4 scenarios (and optionally save the live VirtIO-GPU scanout PPM)
./build/alien-run --lib-dir lib examples/alien_os/desktop_hw/desktop_hw_runner.aln \
  --work-dir "$WORK_DIR" --save-ppm-dir "$WORK_DIR/ppms" --require-kvm

# 3. Run the 5-group KVM & T3-HW desktop test suite (fails closed on missing /dev/kvm with --require-kvm)
./build/alien-run --lib-dir lib tests/run_os_desktop_hw_kvm_test.aln --require-kvm

# 4. Run the companion pure T3-HW adapter unit suite
./build/alien-run --lib-dir lib tests/run_os_desktop_hw_test.aln
```
