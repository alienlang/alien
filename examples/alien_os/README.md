# AlienOS Prototype & Zero-Server WebAssembly Demo

This directory contains the Layer-1 capability/actor microkernel prototype and its zero-server `wasm32-web` browser demo (architecture and Phase S1/V1 design in [`docs/ALIEN-OS-DESIGN.md`](../../docs/ALIEN-OS-DESIGN.md); native Layer-0 `Alien-S` kernel primitives live in [`tests/alien_s_os_selftest.aln`](../../tests/alien_s_os_selftest.aln)).

## Files

- [`os_kernel.aln`](os_kernel.aln): Pure (`--caps none`) functional microkernel state machine (hardware-isolated domains, supervision tree, authoritative 64-bit `ObjectTable` epochs, monotonically attenuated `CapTable` slots, zero-copy linear physical frame IPC with `ERR_MOVED` tombstones, capability-gated RamFS, and crash reclamation + supervisor restart).
- [`os_shell.aln`](os_shell.aln): Pure (`--caps none`) interactive command shell and educational V1 MIR policy simulation. `apps` lists and `run <app> [args]` runs the SDK sample apps; `os-exec-cmd-fx` also returns structured effects.
- [`os_apps.aln`](os_apps.aln): Sample apps `app-cat` (attenuated read-only `DirCap`, proves RO write and `../` denial), `app-pipe` (linear IPC across two domains, proves sender `ERR_MOVED`) and `app-monitor` (domain, clock and timer health via `ClockCap` + `InspectCap` + `ConsoleCap`), written only against the Tier 1 App API [`exp.os`](../../lib/exp/os.aln) ([`docs/ALIEN-OS-API.md`](../../docs/ALIEN-OS-API.md)).
- [`os_app_driver.aln`](os_app_driver.aln): Pure (`--caps none`) AlienOS driver binding the Tier 2 trap interface to `os_kernel.aln` transitions (conformance profile 1); the same apps also run on the reference microkernel `exp.os_ref` and the host adapter `exp.os_host`.
- [`os_wasm.aln`](os_wasm.aln) and [`os_snapshot.aln`](os_snapshot.aln): Idempotent `!ffi` adapter and pure snapshot validator. The caller owns the simulation state; validation is not authentication. Requests are limited to 2 MiB, commands to 64 KiB, and returned state to 1 MiB.
- [`web/`](web/): Zero-server browser terminal + 4-tab visual kernel inspector (`index.html`, `os_demo.mjs`, `os_demo.css`).
- [`build_os_wasm.aln`](build_os_wasm.aln): Builds both a multi-file static site and a portable single-file HTML bundle (`alien_os_standalone.html`).
- [`test_os_native.aln`](test_os_native.aln), [`test_os_fuzz.aln`](test_os_fuzz.aln), [`test_os_wasm.aln`](test_os_wasm.aln), and [`test_os_apps.aln`](test_os_apps.aln): Native E2E tests, deterministic state-machine properties, live compiled Wasm E2E tests (including the SDK apps), and SDK app tests across the demo, reference and host drivers.

Slot revocation invalidates derived capabilities without revoking siblings. A crash revokes the instance's slots and invalidates handles to objects it owned. The restart provisions a fresh frame but does not recreate old authority. Frame allocation provisions a new ID in this demo; reclaimed frames stay in kernel custody without a live mapping. This is not a fixed-size physical allocator.

## Quickstart

```bash
# 1. Run native Layer-0 Typed Alien-S kernel primitives (x86-64 + qemu-aarch64)
./build/alien-run --lib-dir lib tests/run_alien_s_os_selftest.aln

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
