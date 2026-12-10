# AlienOS Prototype & Zero-Server WebAssembly Demo

This directory contains the Layer-1 capability/actor microkernel prototype, its zero-server `wasm32-web` browser demo, and the two freestanding x86-64 KVM guest images ([`boot_x64/`](boot_x64/README.md) and [`smp_net_x64/`](smp_net_x64/README.md)). See [`docs/ALIEN-OS-DESIGN.md`](../../docs/ALIEN-OS-DESIGN.md) for the three-layer architecture, [`docs/ALIEN-OS-FORMAL.md`](../../docs/ALIEN-OS-FORMAL.md) for the 38/38 headline invariants in Lean 4.36.0 (215 public / 389 total theorems, 0 `sorry`), and [`tests/alien_s_os_selftest.aln`](../../tests/alien_s_os_selftest.aln) for the native Layer-0 `Alien-S` kernel primitives.

## Files

- [`os_kernel.aln`](os_kernel.aln): Pure (`--caps none`) functional microkernel state machine (hardware-isolated domains, supervision tree, authoritative 64-bit `ObjectTable` epochs, monotonically attenuated `CapTable` slots with a depth-8 delegation cap returning `ERR_LIMIT`, zero-copy linear physical frame IPC with `ERR_MOVED` tombstones, `os_vfs`-backed capability-gated RamFS with 64 KiB / 256-file / 512 KiB quotas, 9-digit snapshot ID ceilings `< 10^9`, display-safe control/bidi sanitization and UTF-8-safe 256 B audit truncation, and crash reclamation + supervisor restart).
- [`os_shell.aln`](os_shell.aln): Pure (`--caps none`) interactive command shell and educational V1 MIR policy simulation. `apps` lists and `run <app> [args]` runs the compact built-in capability-checked `app-cat`, `app-pipe`, and `app-monitor` apps directly over `os_kernel` + `os_vfs` with loader-derived capabilities (while `os_apps.aln` + `os_app_driver.aln` remain the full Tier 1 App SDK conformance driver tested in `test_os_apps.aln`); `uam-demo` stops and rolls back cleanly on any step failure; `os-exec-cmd-fx` also returns structured effects.
- [`os_apps.aln`](os_apps.aln): Sample apps `app-cat` (attenuated read-only `DirCap`, proves RO write and `../` denial), `app-pipe` (linear IPC across two domains, proves sender `ERR_MOVED`) and `app-monitor` (domain, clock and timer health via `ClockCap` + `InspectCap` + `ConsoleCap`), written only against the Tier 1 App API [`os`](../../lib/os.aln) ([`docs/ALIEN-OS-API.md`](../../docs/ALIEN-OS-API.md)).
- [`os_app_driver.aln`](os_app_driver.aln): Pure (`--caps none`) AlienOS driver binding the Tier 2 trap interface to `os_kernel.aln` transitions (conformance profile 1, with atomic multi-page allocation rollback and canonical Tier 2 error passthrough); the same apps also run on the reference microkernel `os_ref` and the host adapter `os_host`.
- [`os_wasm.aln`](os_wasm.aln) and [`os_snapshot.aln`](os_snapshot.aln): Idempotent `!ffi` adapter and pure snapshot validator. The caller owns the simulation state; validation is not authentication. Requests are limited to 2 MiB, commands to 64 KiB, and returned state to 1 MiB; null output pointers with nonzero capacity return `-1` while keeping zero-capacity size probes. Commands exceeding 64 KiB are rejected at the Wasm wire envelope with `ERR_STATE:` (`ok: false`, no state) and in the native shell with `ERR_SIZE:`.
- [`boot_x64/`](boot_x64/README.md) and [`smp_net_x64/`](smp_net_x64/README.md): Freestanding x86-64 `/dev/kvm` bootable images (Ring-3 ELF64 + AlienFS + warm replay in [`docs/ALIEN-OS-BOOT.md`](../../docs/ALIEN-OS-BOOT.md); 1-4 vCPU SMP + VirtIO-Net in [`docs/ALIEN-OS-SMP-NET.md`](../../docs/ALIEN-OS-SMP-NET.md)). Both guests verify every emitted leaf MIR under `alien-ir-verify --strict-unpriv` on x86-64 and AArch64. The SMP + VirtIO-Net C `-O3` twin ([`net_c.c`](smp_net_x64/net_c.c)) applies the same hardened S1 epoch and capability checks as the Typed Alien-S leaves, and [`leaf_security_test.c`](smp_net_x64/leaf_security_test.c) runs hostile inputs against both.
- [`unified_x64/`](unified_x64/README.md): Unified 1-4 vCPU preemptive SMP + Ring-3 microkernel with per-domain XSAVE state, ELF64 spawning from VirtIO-Blk, IRQ-driven VirtIO-Blk/Net/GPU 2D (320x200 scanout with kernel-owned trusted overlay band rows 168..199)/Input (GSI 19), 32-slot generation-bearing `CapHandle` (`CAP_FLAG_ONESHOT`), and the 20-call Layer-0 syscall ABI ([`unified_abi.h`](unified_x64/unified_abi.h)), verified live by [`tests/run_os_unified_test.aln`](../../tests/run_os_unified_test.aln).
- [`web/`](web/): Zero-server browser terminal + 5-tab visual kernel inspector (`index.html`, `os_demo.mjs`, `os_demo.css`) with an interactive **V2.1 vTPM CRB + `AOSKBLK1` Attack Lab** (`cap vtpm-lab` / `?demo=vtpm-lab` executing real state-machine checks for PCR 12 close-before-init `TPM_RC_INITIALIZE` + `TPM_RC_POLICY_FAIL`, `NEG-11b` single-block replay `AOS_EAOSK_STALE` latching `hw_frozen=1` + `AOS_EAOSK_FROZEN` + `cap ks-recover`, and `NEG-10a` bidirectional V1/V2.1 downgrade `ERR_TPM_FAULT` / `ERR_CORRUPT`), text-only DOM rendering (zero `innerHTML`), strict CSP with `require-trusted-types-for 'script'`, `[U+XXXX]` rendering for raw control/bidi data bytes, unsigned in-bounds Wasm allocator checks, serialized command execution, responsive portrait mobile layout (`>= 12px` readable fonts, `>= 44px` tap targets, `0` horizontal overflow; verified live in Mobile Safari on iPhone 18 Pro · iOS 27.0 Simulator across `?demo=vtpm-lab`, `?demo=aosw-audit`, and single-file standalone HTML), and `alien_wasm_reset` / fresh-instance trap recovery.
- [`build_os_wasm.aln`](build_os_wasm.aln): Compiles with the repo's `build/alien` using `--lib --wasm-strip --wasm-compact --wasm-no-eh --wasm-min-pages 16` (`265,811 B` / `259.6 KiB` raw, `112,207 B` / `109.6 KiB` gz9, `401,727 B` standalone HTML, `16` pages / `1 MiB` initial linear memory, `0` custom sections), runs a fail-closed structural WebAssembly 1.0 zero-import and required-export gate (`--check-wasm`), and builds both a multi-file static site and a portable single-file HTML bundle (`alien_os_standalone.html`) with hash-pinned inline CSP sources.
- [`test_os_native.aln`](test_os_native.aln), [`test_os_fuzz.aln`](test_os_fuzz.aln), [`test_os_wasm.aln`](test_os_wasm.aln), and [`test_os_apps.aln`](test_os_apps.aln): Native E2E tests, deterministic state-machine properties, live compiled Wasm E2E tests (including the SDK apps; see also [`tests/os_wasm_live_test.aln`](../../tests/os_wasm_live_test.aln) for 60-iteration GC-pressure stress), and SDK app tests across the demo, reference and host drivers.

Slot revocation invalidates derived capabilities without revoking siblings. A crash revokes the instance's slots and invalidates handles to objects it owned. The restart provisions a fresh frame but does not recreate old authority. Frame allocation provisions a new ID in this demo; reclaimed frames stay in kernel custody without a live mapping. This is not a fixed-size physical allocator.

## Quickstart

```bash
# 1. Run native Layer-0 Typed Alien-S S1 & S2 kernel primitives (x86-64 + qemu-aarch64 + --strict-unpriv MIR)
./build/alien-run --lib-dir lib tests/run_alien_s_os_selftest.aln
./build/alien-run --lib-dir lib tests/run_alien_s_s2_mmio_test.aln

# 2. Run pure --caps none Layer-1 kernel + shell tests natively
./build/alien-run --lib-dir lib examples/alien_os/test_os_native.aln
./build/alien-run --lib-dir lib examples/alien_os/test_os_fuzz.aln

# 2b. Run the SDK apps on all three drivers, and the App API conformance suite
./build/alien-run --lib-dir lib examples/alien_os/test_os_apps.aln
./build/alien-run --lib-dir lib tests/os_app_api_test.aln

# 3. Compile & run live wasm32-web E2E tests in Node.js
./build/alien-run --lib-dir lib examples/alien_os/test_os_wasm.aln

# 4. Build browser static site + standalone single-file HTML
./build/alien-run --lib-dir lib examples/alien_os/build_os_wasm.aln --out-dir dist/alien-os-demo
# Open dist/alien-os-demo/alien_os_standalone.html directly in any browser!
```
