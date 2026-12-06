# AlienBrowser Examples & WebAssembly Demo

This directory contains runnable examples for **AlienBrowser** ([`docs/ALIEN-BROWSER-DESIGN.md`](../../docs/ALIEN-BROWSER-DESIGN.md)), built on **AlienOS** (`lib/exp/os*.aln`) and `lib/exp/browser/*.aln`.

## Files

- [`browser_cli.aln`](browser_cli.aln): Headless CLI showcase that parses an interactive `.aml` S-expression document, runs 4-gate security validation (`aml-sec-audit`), encodes a canonical `.amlb` binary slab, computes `256x256` tile hashes, renders PNG output, and demonstrates Safe Reader Mode upgrading hostile legacy HTML to Tier 0 `PURE_STATIC`.
- [`browser_wasm.aln`](browser_wasm.aln): Thin `!ffi` WebAssembly adapter (`--target wasm32-web`) exporting `browser_audit_aml_json` and `browser_render_aml_png` for zero-server client-side browser execution.

## Quickstart

```bash
# 1. Run headless CLI showcase
./build/alien --lib-dir lib -O2 --file examples/alien_browser/browser_cli.aln --bin /tmp/ab_cli
/tmp/ab_cli --call main

# 2. Run full formal proofs + 77 adversarial security assertions + 50,000-trial fuzzer + live Wasm E2E
./build/alien-run --lib-dir lib tests/browser/run_browser_tests.aln

# 3. Run reproducible W1..W5 benchmarks (parse, layout, 720p paint, AlienOS recycle, Legacy JS VM)
./build/alien --lib-dir lib -O2 --file bench/browser/run_browser_bench.aln --bin /tmp/ab_bench
/tmp/ab_bench --call main
```
