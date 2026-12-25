# AlienGames Benchmarks

Measures the [AlienGames](../../docs/games.md) Wasm32 kernels, payloads, compile times and live edits against JavaScript and Go. Published results are in [benchmarks](../../docs/benchmarks.md).

## Run

```bash
./build/alien-run --lib-dir lib bench/games/run_all_benchmarks.aln
```

- Needs Node. Go and Bun are optional and appear as `SKIP` when absent. One on `PATH` that cannot run is an error.
- Rebuilds the showcase games and benchmark kernels first.
- Prints `results.json`, and writes it with `results_g4.json` into `bench/games`. `--out-dir DIR` writes elsewhere.
- Writes nothing when a child fails, prints malformed output, or disagrees on a checksum.
- Refuses a build output that is not a regular file before any program reads it.
- Ctrl-C also ends the running child.
- `--self-test` only runs the validator controls, which also run before every benchmark.
- `NODE_BIN` and `BUN_BIN` name other executables. Without `BUN_BIN`, `~/bin/bun` is tried before `PATH`.
- A wrapper script for any tool must `exec` it, because the time limit of a child only ends the process it started.
- No CPU is pinned. Prefix the command with `taskset -c LIST` to choose CPUs.

## Workloads

- **G1:** 5,000 enemies, 1,000 XP gems and 512 projectiles for 300 ticks.
- **G2A:** 200 colliding circles for 300 ticks.
- **G3:** raw and gzip-9 size of every game, the web host, lazy modules and Go Wasm.
- **G4:** compile time of a full game, and 100 live edits from source to frame.

G1 and G2A report the median of 7 runs. Every engine must agree on the checksum within `1e-4`.

## Files

- `run_all_benchmarks.aln`: builds, runs every comparator and publishes the reports.
- `games_bench_checks.aln`, `games_bench_report.aln`, `games_bench_json.aln` and `games_bench_selftest.aln`: pure validation, statistics, report layout, JavaScript number text and planted-fault controls.
- `games_v8_bridge.mjs`: runs Go Wasm and zlib on V8 and returns raw samples and byte counts.
- `bench_kernels_wasm.aln`: Alien kernels. `g1_g2_go.go` is the Go comparator.
- `bench_w4.mjs`: G1 and G2A in Alien Wasm and JavaScript on one engine.
- `bench_g4.mjs`: G4.

[`tests/game/test_games_bench_runner.aln`](../../tests/game/test_games_bench_runner.aln) covers the runner and is part of `make test-game`.
