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
  - `--allow-noisy`: allow execution when host 1-minute `/proc/loadavg` exceeds `4.0` (default fails closed on noisy hosts; `results.json` records `"quiet_window": false` and the SVG discloses actual loadavg).
  - `--out-json PATH`, `--out-svg-light PATH`, `--out-svg-dark PATH`: override output paths.
  - `--work DIR`: retain build artifacts in `DIR` instead of using a temporary directory.

## Methodology & Host Disclosure

- **Clean state per iteration**: `capstone_disk.img` Region 3 (`AlienFS`) and `floor.bin` (`SVN=1`) are reset from clean golden copies before every warmup and timed iteration (`page_cache_state = warm_per_iter_disk_copy_clean_region3_and_floor1`).
- **Zero PPM disk I/O during timed runs**: `--scanout-ppm` is disabled for all timed runs. A separate validation pass runs afterward with `--scanout-ppm` (`192,015 B` P6 `320x200` RGB check) and `tools/os_capstone_pack.aln --verify-fs-region` (`etc/os-release`, `sunset.ppm`, `export.log` with `cls=1`, `sinks=23`).
- **Release kernel for `CAP-B1` and `CAP-B2`**: `CAP-B1` and `CAP-B2` execute on the clean release `unified.elf` (zero test hooks or test symbols). `CAP-B1` wall-clock time is latched once per VM lifetime in `kvm_unified` from `main()` exec entry (`vm_main_start_ns`) to the first dual-band `RESOURCE_FLUSH` (`VGPU_RES_CLIENT` followed by `VGPU_RES_OVERLAY`), while guest `CAP_B1_GUEST` lines are buffered until immediately before `poweroff` so COM1 UART output never sits inside `CAP-B2`'s timed window.
- **Real hardware `#PF` for `CAP-B3`**: `CAP-B3` executes `--capstone-test bench_b3` on `unified_test.elf`, resuming `alien-pic` on a sibling vCPU at unmapped Ring-3 VA `0x401f0000` so the CPU raises a real hardware `#PF` (`pf_vec=14`) into `trap_dispatch -> domain_fault -> capstone_cut1_fault`, verified `pf_vec=14` on every timed sample.
- **Single-clock & cross-vCPU TSC discipline**: `CAP-B1` reports host `CLOCK_MONOTONIC` wall-clock boot time separately from guest `clock_ns()` phase splits (with strict `stage1_us > 0`, `spawn_us > 0`, and `stage1_us + spawn_us <= first_flush_us`, zero clamping). `CAP-B2` reads all four milestones strictly from guest `clock_ns()` (`SYS_CLOCK_NS`) with zero cross-clock subtraction. At every 4-vCPU boot, the kernel measures pairwise `|tsc_ap - tsc_bsp|` across all online vCPUs (`CAP_TSC_SKEW`).
- **Equal-work baseline rule**: Per [`docs/ALIEN-OS-CAPSTONE-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-DESIGN.md) Section 6.3, only measured AlienOS Capstone absolute latencies are reported here, with zero fabricated targets and zero speculative Linux ratios.
- **Measured host environment**:
  - **CPU & virtualization**: AMD EPYC-Genoa Processor (`192` logical CPUs, `x86-64`, nested `hypervisor_guest = true`, `tsc_known_freq = true`, `tsc_scale = true`, `constant_tsc = false`, `invariant_tsc = false`).
  - **Measured cross-vCPU TSC skew**: `max_vcpu_tsc_skew_us = 0 us` across all 30 timed 4-vCPU KVM boots.
  - **Kernel**: Linux `6.16.1`, 4 vCPUs pinned to CPUs `72,73,74,75`.
  - **Host loadavg**: `25.15 29.10 26.88` before run, `24.26 28.42 26.72` after run (`quiet_window = false`, executed with `--allow-noisy`).

## Measured Results (15 Timed Iterations, 3 Warmup)

- **`CAP-B1` (Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`, `main()` exec to first dual-band `RESOURCE_FLUSH`)**: `66.82 ms` median (IQR `66.06..67.78 ms`, p95 `69.13 ms`, min `64.88 ms`, max `71.77 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + simultaneous double-scalar Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `16.43 ms` median (IQR `16.01..16.67 ms`, p95 `17.02 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `9.41 ms` median (IQR `9.19..10.20 ms`, p95 `11.18 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `27.18 ms` median (IQR `26.44..27.78 ms`, p95 `28.92 ms`).
- **`CAP-B2` (End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`, `--tab-delay-ms 0 --input-delay-ms 450`; note: earlier captures before `--tab-delay-ms 0` included an additional scripted 450 ms `KEY_TAB` focus wait in `elapsed_excl_exposure_us` and are not directly comparable)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `466.8 ms` median (IQR `466.43..468.07 ms`, p95 `470.2 ms`; includes the single `450 ms` scripted confirmation delay enforcing Root 11 `>= 400 ms` quiet interval).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.2 ms` median (IQR `450.19..450.22 ms` / `31 us`, p95 `450.23 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `16.59 ms` median (IQR `16.25..17.87 ms`, p95 `19.96 ms`; pure end-to-end OS execution covering GPU compositing, gesture token, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` TWO-PHASE `fdatasync`).
- **`CAP-B3` (4-vCPU Real `#PF` Crash-Reclaim-Respawn Recovery Latency, guest `clock_ns()`, `unified_test.elf`)**:
  - **Hardware `#PF` (`pf_vec=14`) -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + direct-PT `as_destroy_capstone` + `fpu_scrub`) -> zero-double-copy `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `4.74 ms` median (IQR `4.68..5.05 ms`, p95 `5.22 ms`, min `4.61 ms`, max `5.23 ms`).
