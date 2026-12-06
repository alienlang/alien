# AlienOS Prototype & Zero-Server WebAssembly Demo

This directory contains the Layer-1 capability/actor microkernel prototype and its zero-server `wasm32-web` browser demo (architecture and Phase S1/V1 design in [`docs/ALIEN-OS-DESIGN.md`](../../docs/ALIEN-OS-DESIGN.md); native Layer-0 `Alien-S` kernel primitives live in [`tests/alien_s_os_selftest.aln`](../../tests/alien_s_os_selftest.aln)).

## Files

- [`os_kernel.aln`](os_kernel.aln): Pure (`--caps none`) functional microkernel state machine (hardware-isolated domains, supervision tree, authoritative 64-bit `ObjectTable` epochs, monotonically attenuated `CapTable` slots, zero-copy linear physical frame IPC with `ERR_MOVED` tombstones, capability-gated RamFS, and crash reclamation + supervisor restart).
- [`os_shell.aln`](os_shell.aln): Pure (`--caps none`) interactive command shell and educational V1 MIR policy simulation.
- [`os_wasm.aln`](os_wasm.aln): Thin `!ffi` idempotent snapshot adapter compiled directly by `build/alien --target wasm32-web -O2` (zero `emcc`, zero `wasm-ld`, zero server).
- [`web/`](web/): Zero-server browser terminal + 4-tab visual kernel inspector (`index.html`, `os_demo.mjs`, `os_demo.css`).
- [`build_os_wasm.aln`](build_os_wasm.aln): Builds both a multi-file static site and a portable single-file HTML bundle (`alien_os_standalone.html`).
- [`test_os_native.aln`](test_os_native.aln) and [`test_os_wasm.aln`](test_os_wasm.aln): Native and live compiled `.wasm` E2E test harnesses.

## Quickstart

```bash
# 1. Run native Layer-0 Typed Alien-S kernel primitives (x86-64 + qemu-aarch64)
./build/alien-run --lib-dir lib tests/run_alien_s_os_selftest.aln

# 2. Run pure --caps none Layer-1 kernel + shell tests natively
./build/alien-run --lib-dir lib examples/alien_os/test_os_native.aln

# 3. Compile & run live wasm32-web E2E tests in Node.js
./build/alien-run --lib-dir lib examples/alien_os/test_os_wasm.aln

# 4. Build browser static site + standalone single-file HTML
./build/alien-run --lib-dir lib examples/alien_os/build_os_wasm.aln --out-dir dist/alien-os-demo
# Open dist/alien-os-demo/alien_os_standalone.html directly in any browser!
```
