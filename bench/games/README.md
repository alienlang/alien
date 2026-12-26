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
- A watchdog ends every child when the run ends for any reason, including Ctrl-C and `SIGKILL`. It also ends processes that a child detached.
- Children write their output to a private directory below `TMPDIR`, which the watchdog removes.
- `--self-test` only runs the validator controls, which also run before every benchmark.
- `NODE_BIN` and `BUN_BIN` name other executables. Without `BUN_BIN`, `~/bin/bun` is tried before `PATH`.
- The time limit of a child sends `SIGTERM` to its whole process group, and `SIGKILL` a second later, so a wrapper script may start the tool as its own child.
- No CPU is pinned. Prefix the command with `taskset -c LIST` to choose CPUs.

G4 also runs alone, on the games that [`build-games-site.aln`](../../tools/scripts/build-games-site.aln) built:

```bash
./build/alien-run --lib-dir lib bench/games/bench_g4.aln --no-write
```

- Prints `results_g4.json`. Without `--no-write` it also replaces the file in `bench/games`.
- Compiles into a private directory below `TMPDIR`, which is removed on success, on failure and when the run is killed.

## Workloads

- **G1:** 5,000 enemies, 1,000 XP gems and 512 projectiles for 300 ticks.
- **G2A:** 200 colliding circles for 300 ticks.
- **G3:** raw and gzip-9 size of every game, the web host, lazy modules and Go Wasm.
- **G4:** compile time of a full game, and 100 live edits from source to frame.

G1 and G2A report the median of 7 runs. Every engine must agree on the checksum within `1e-4`.

## Files

- `run_all_benchmarks.aln`: builds, runs every comparator and publishes the reports.
- `games_bench_checks.aln`, `games_bench_report.aln`, `games_bench_json.aln` and `games_bench_selftest.aln`: pure validation, statistics, report layout, JavaScript number text and planted-fault controls.
- `games_bench_host.aln`: finds the checkout and programs, supervises children and scratch directories, and writes reports for the runners.
- `games_v8_bridge.mjs`: runs Go Wasm and zlib on V8 and returns raw samples and byte counts.
- `bench_kernels_wasm.aln`: Alien kernels. `g1_g2_go.go` is the Go comparator.
- `bench_w4.aln` and the pure `bench_w4_core.aln`: G1 and G2A in Alien Wasm and JavaScript on one engine (`bench_w4.mjs` only instantiates Wasm, runs the matched JS `Float64Array` rival kernels, and delegates standalone CLI runs to `bench_w4.aln`). Its `--out-json FILE` writes a temporary file beside `FILE`, fsyncs it and renames it into place, and an ordinary error removes that file, or names it in the message if it can't be removed. A run killed while it writes, as by `SIGKILL`, can leave the temporary file behind, and that's accepted because `FILE` is then the old report, the new one, or still absent if there was none, and never a partial one. The leftover is safe to delete.
- `bench_g4.aln` and the pure `bench_g4_core.aln`: G4. `bench_g4.mjs` only runs the live edits and zlib on V8.

[`tests/game/test_games_bench_runner.aln`](../../tests/game/test_games_bench_runner.aln), [`tests/game/bench_g4_test.aln`](../../tests/game/bench_g4_test.aln) and [`tests/game/bench_w4_test.aln`](../../tests/game/bench_w4_test.aln) cover the runners. All three are part of `make test-game`.
