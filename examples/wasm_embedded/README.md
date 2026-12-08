# Freestanding Embedded WebAssembly (`--wasm-embedded`) Example

This example demonstrates compiling a pure Alien DSP and reactive signal-filtering module to a
freestanding `wasm32-unknown-unknown` library using `--wasm-embedded` (zero WASI imports,
zero EH/SIMD/tail-call instructions, stripped debug names, and compact linear memory footprint).

## Build and Run

```sh
build/alien --target wasm32-unknown-unknown --lib -O2 --wasm-embedded \
  --file examples/wasm_embedded/dsp_signal.aln --out-obj /tmp/dsp_signal.wasm
build/alien-run --lib-dir lib tests/multi_target/wasm_embedded_example_test.aln
```
