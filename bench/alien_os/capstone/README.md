# AlienOS Capstone 4-vCPU KVM Benchmarks (`CAP-B1..CAP-B3`)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench-os-capstone-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench-os-capstone-light.svg">
    <img src="../../../docs/assets/bench-os-capstone-light.svg" alt="AlienOS Capstone 4-vCPU KVM benchmark" width="390">
  </picture>
</p>

Pinned 4-vCPU KVM measurements for the `CAPSTONE-KVM-V1` boot-to-desktop-app vertical slice on [`examples/alien_os/unified_x64/`](../../../examples/alien_os/unified_x64/README.md). Source data lives in [`results.json`](results.json) and is generated live by [`run_bench.aln`](run_bench.aln).

## Invocation

```sh
./build/alien-run --lib-dir lib bench/alien_os/capstone/run_bench.aln
```

- **Optional flags**:
  - `--pin C0,C1,C2,C3`: pin the 4 KVM vCPUs to explicit host CPU IDs (default selects 4 high CPUs such as `72,73,74,75`).
  - `--warmup N`: warmup runs per suite before timed sampling (default `3`).
  - `--iters N`: timed iterations per suite (default `15`).
  - `--out-json PATH`, `--out-svg-light PATH`, `--out-svg-dark PATH`: override output paths.
  - `--work DIR`: retain build artifacts in `DIR` instead of using a temporary directory.

## Methodology & Host Disclosure

- **Clean state per iteration**: `capstone_disk.img` Region 3 (`AlienFS`) and `floor.bin` (`SVN=1`) are reset from clean golden copies before every warmup and timed iteration (`page_cache_state = warm_per_iter_disk_copy_clean_region3_and_floor1`).
- **Zero PPM disk I/O during timed runs**: `--scanout-ppm` is disabled for all timed runs. A separate validation pass runs afterward with `--scanout-ppm` (`192,015 B` P6 `320x200` RGB check) and `tools/os_capstone_pack.aln --verify-fs-region` (`etc/os-release`, `sunset.ppm`, `export.log` with `cls=1`, `sinks=23`).
- **Release kernel for `CAP-B1` and `CAP-B2`**: `CAP-B1` and `CAP-B2` execute on the clean release `unified.elf` (zero test hooks or test symbols). `CAP-B3` executes `--capstone-test bench_b3` on `unified_test.elf` to inject the `#PF` fault trap on 4 vCPUs.
- **Single-clock discipline**: `CAP-B1` reports host `CLOCK_MONOTONIC` wall-clock boot time separately from guest `clock_ns()` phase splits. `CAP-B2` reads all four milestones strictly from guest `clock_ns()` (`SYS_CLOCK_NS`) with zero cross-clock subtraction.
- **Equal-work baseline rule**: Per [`docs/ALIEN-OS-CAPSTONE-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-DESIGN.md) Section 6.3, only measured AlienOS Capstone absolute latencies are reported here, with zero fabricated targets and zero speculative Linux ratios.
- **Measured host environment**:
  - **CPU**: AMD EPYC-Genoa Processor (`192` logical CPUs, `x86-64`, `hypervisor_guest = true`, `tsc_known_freq = true`, `tsc_scale = true`, `constant_tsc = false`, `invariant_tsc = false`).
  - **Kernel**: Linux `6.16.1`, 4 vCPUs pinned to CPUs `72,73,74,75`.
  - **Host loadavg**: `17.77 25.79 30.79` before run, `17.11 24.27 30.02` after run.

## Measured Results (15 Timed Iterations, 3 Warmup)

- **`CAP-B1` (Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`)**: `69.07 ms` median (IQR `67.52..72.39 ms`, p95 `74.60 ms`, min `66.84 ms`, max `75.24 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `18.73 ms` median (IQR `18.10..19.66 ms`, p95 `20.16 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `9.58 ms` median (IQR `8.91..10.66 ms`, p95 `11.67 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `29.88 ms` median (IQR `28.41..31.81 ms`, p95 `33.41 ms`).
- **`CAP-B2` (End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `919.5 ms` median (IQR `919.05..920.12 ms`, p95 `922.3 ms`; includes two scripted `450 ms` human input delays).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.8 ms` median (IQR `450.70..450.97 ms`, p95 `451.2 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `468.8 ms` median (IQR `468.35..469.11 ms`, p95 `470.2 ms`; includes the initial `450 ms` scripted `KEY_TAB` focus delay plus GPU compositing, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` `fdatasync`).
- **`CAP-B3` (4-vCPU Crash-Reclaim-Respawn Recovery Latency, guest `clock_ns()`, `unified_test.elf`)**:
  - **`#PF` -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + `as_destroy_capstone` + `fpu_scrub`) -> `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `4.71 ms` median (IQR `4.68..4.73 ms`, p95 `4.74 ms`, min `4.66 ms`, max `4.78 ms`).
