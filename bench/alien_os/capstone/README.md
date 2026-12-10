# AlienOS Capstone 4-vCPU KVM Benchmarks (`CAP-B1..CAP-B4`)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/bench-os-capstone-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/bench-os-capstone-light.svg">
    <img src="../../../docs/assets/bench-os-capstone-light.svg" alt="AlienOS Capstone 4-vCPU KVM benchmark CAP-B1 to CAP-B4" width="390">
  </picture>
</p>

Pinned 4-vCPU KVM measurements for the `CAPSTONE-KVM-V1` (`CAP-B1..CAP-B3`) and `CAPSTONE-KVM-V21` (`CAP-B4`) boot-to-desktop-app vertical slices on [`examples/alien_os/unified_x64/`](../../../examples/alien_os/unified_x64/README.md). Source data lives in [`results.json`](results.json) (schema `alien-os-capstone-bench/2`) and is generated live by [`run_bench.aln`](run_bench.aln).

## Invocation

```sh
./build/alien-run --lib-dir lib bench/alien_os/capstone/run_bench.aln --require-kvm --work /dev/shm/alien_cap_bench
```

- **Optional flags**:
  - `--pin C0,C1,C2,C3`: pin the 4 KVM vCPUs to explicit host CPU IDs (default selects 4 high CPUs such as `72,73,74,75`).
  - `--warmup N`: warmup runs per suite before timed sampling (default `3`, requires `>= 0`).
  - `--iters N`: timed iterations per suite (default `15`, requires `>= 1`).
  - `--only-pq`: run only the interleaved `CAP-B4 PQ` (`CAPSTONE_PQ_STAGE1=0` vs `CAPSTONE_PQ_STAGE1=1` `S6` cold reboot + in-guest `cap_mldsa65_verify` serialized `rdtsc`) suite and update `cap_b4_pq` in `--out-json` (full runs always emit `cap_b4_pq` as well).
  - `--require-kvm`: fail closed (exit `1`) when any required host prerequisite (`build/alien*`, `cc`, `as`, `ld`, `/dev/kvm`, or host `pcid`) is unavailable (default prints `[SKIP]` and exits `0`).
  - `--allow-noisy`: allow execution when host 1-minute `/proc/loadavg` exceeds `4.0` (default fails closed on noisy hosts; `results.json` records `"quiet_window": false`, exact `noisy_preemption_aborts`, per-suite `noisy_preemption_aborts_by_suite`, and actual `loadavg`, and the SVG discloses loadavg and `fsync_medium`). Under `--allow-noisy`, retries trigger strictly on explicit `tlb_wait`/`tlb_shoot` host-preemption timeout markers (never on generic app errors or domain faults).
  - `--out-json PATH`, `--out-svg-light PATH`, `--out-svg-dark PATH`: override output paths.
  - `--work DIR`: stage binaries, disk images, and vTPM state in `DIR` (use a `tmpfs` path such as `/dev/shm/...` to isolate host filesystem sync latency; detected automatically via `stat -f -c %T` and recorded in `fsync_medium`; when omitted, a temporary directory is auto-cleaned on both success and error).

## Methodology & Host Disclosure

- **Clean state per iteration**: Every warmup and timed iteration resets from clean golden copies (`page_cache_state = warm_per_iter_golden_disk_and_tpm_copy`). V1 resets Region 3 (`AlienFS`) and `floor.bin` (`SVN=1`). V2.1 steady-state `S6` resets from a golden provisioned `S6` vTPM state + generation-1 encrypted `AOSKBLK1` Region-3 image; V2.1 first-boot `S0->S6` resets from a blank Region-3 disk and empty vTPM state.
- **Zero PPM disk I/O during timed runs**: `--scanout-ppm` is disabled for all timed runs. A separate 3-boot post-run validation pass verifies V1, V2.1 first-boot (`reboot=0`, `space3_oid=1`), and V2.1 steady-state `S6` (`reboot=1`, `space3_oid=2`) with `--scanout-ppm` (`192,015 B` P6 `320x200` RGB pixel checks), V1 `tools/os_capstone_pack.aln --verify-fs-region` (`etc/os-release`, `sunset.ppm`, `export.log` with `cls=1`, `sinks=23`, `floor_after = 2`), both V2.1 disk images with `tools/os_capstone_pack.aln --verify-fs-region --aosk-key <derived_hex32>` (key independently derived from deterministic `--tpm-seed`), and a raw `1,022`-page (`4,186,112 B` / `3.99 MiB`) Region-3 zero-plaintext scan on both V2.1 images.
- **Release kernel for `CAP-B1`, `CAP-B2`, and `CAP-B4` E2E**: All end-to-end suites execute on the clean release `unified.elf` (zero test hooks or test symbols). `CAP-B1` and `CAP-B4` wall-clock boot time is latched once per VM lifetime in `kvm_unified` from `main()` exec entry (`vm_main_start_ns`) to the first dual-band `RESOURCE_FLUSH` (`VGPU_RES_CLIENT` followed by `VGPU_RES_OVERLAY`), while guest `CAP_B1_GUEST` lines are buffered until immediately before `poweroff` so COM1 UART output never sits inside the timed vertical-slice window.
- **Real hardware `#PF` for `CAP-B3`**: `CAP-B3` executes `--capstone-test bench_b3` on `unified_test.elf`, resuming `alien-pic` on a sibling vCPU at unmapped Ring-3 VA `0x401f0000` so the CPU raises a real hardware `#PF` (`pf_vec=14`) into `trap_dispatch -> domain_fault -> capstone_cut1_fault`, verified `pf_vec=14` on every timed sample.
- **End-to-end feature cost, true Ring-3 `SYS_KEYSTORE_OP` round-trip, and Ring-0 leaf primitives (`CAP-B4`)**: Per [`docs/ALIEN-OS-CAPSTONE-V21-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-V21-DESIGN.md) Section 4.2, V2.1 full-boot and `export.log` slice numbers are labeled explicitly as **end-to-end feature cost** relative to V1 because V2.1 performs durable vTPM CRB NV persistence, PCR 12/13 authentication, HKDF key derivation, and `AOSKBLK1` AEAD encryption. Isolated `CAP-B4` micro-benchmarks measure BOTH true Ring-3 `SYSCALL` + `copyout` round-trip costs (`unified_test.elf --capstone-test v21_b4_ring3`) and in-kernel Ring-0 direct leaf primitives (`unified_test.elf --capstone-test v21_w2_105`), each using 3 outer warmup + 15 outer timed 4-vCPU VM boots averaging 15 inner timed ops after 3 inner warmup ops (`225` timed ops per primitive, serialized with `lfence; rdtsc; lfence` and fail-closed return and payload checks on every call):
  - `Ring-3 SYS_KEYSTORE_OP KS_OP_COUNTER_READ` (`DOM_INIT`, `CPL=3`): full Ring-3 `SYSCALL` -> `KeystoreOpMutex` -> `PermitLock` -> `FrameLock -> PermitLock -> SchedLock` pinned physical `8 B` `copyout` -> `SYSRETQ` round-trip.
  - `Ring-3 SYS_KEYSTORE_OP KS_OP_AOSK_SEAL_BLOCK` (`DOM_FILES`, `CPL=3`): full Ring-3 `SYSCALL` -> `4,056 B` `copyin` -> bitsliced constant-time AES-256-GCM-SIV -> SHA-256 sector hash -> `4,096 B` pinned physical `copyout` -> `SYSRETQ` round-trip.
  - `in-kernel kkeystore_syscall COUNTER_READ`: direct Ring-0 call that bypasses Ring-3 `SYSCALL`/copyout entry and exit overhead.
  - `in-kernel aosk_seal_sector`: direct Ring-0 leaf call sealing a `4,032 B` payload into a `4,096 B` `AOSKBLK1` sector via bitsliced constant-time AES-256-GCM-SIV (bypasses Ring-3 `SYSCALL`/copyin/copyout/SHA-256 framing).
  - `in-kernel TPM_H_FRESH 112 B NV commit`: direct Ring-0 `ktpm_fresh_write` performing full CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`.
  - Exact guest RDTSC cycle distributions are reported alongside time conversions using the live KVM-reported `tsc_khz = 1,198,200`.
- **Single-clock, multi-round min-RTT `CAP_TSC_SKEW` probe & calibrated `CAP-B3` timing**: Host `CLOCK_MONOTONIC` wall-clock boot time is reported separately from guest `clock_ns()` phase splits (with strict `stage1_us > 0`, `spawn_us > 0`, and `stage1_us + spawn_us <= first_flush_us`, zero clamping). Vertical-slice timings (`CAP-B2` and `CAP-B4` slice milestones) read all four timestamps strictly from guest `clock_ns()` (`SYS_CLOCK_NS`) with zero cross-clock subtraction. At every 4-vCPU boot before starting the scheduler, `smp_boot()` runs an 8-round serialized BSP-to-AP Cristian/NTP probe per AP, keeps the minimum-RTT round per AP (`CAP_TSC_SKEW max_us=<N> rtt_us=<M>`), and stores the signed min-RTT offset `g_ap_tsc_offset_cyc[c]`. `CAP-B3` calibrates the faulting sibling vCPU's serialized `#PF` `rdtsc()` into the BSP's clock frame via `g_ap_tsc_offset_cyc[c]`, and both `max_vcpu_tsc_skew_us` and `tsc_skew_rtt_us` are recorded per suite in `results.json`. Summary percentiles use symmetric floor indexing `idx = (n - 1) * num / den`.
- **Equal-work baseline rule**: Per [`docs/ALIEN-OS-CAPSTONE-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-DESIGN.md) Section 6.3, only measured AlienOS Capstone absolute latencies and cycle counts are reported here, with zero fabricated targets and zero speculative Linux ratios.
- **Measured host environment**:
  - **CPU & virtualization**: AMD EPYC-Genoa Processor (`166` logical CPUs, 2 threads per core, `x86-64`, nested `hypervisor_guest = true`, `tsc_known_freq = true`, `tsc_scale = true`, `constant_tsc = false`, `invariant_tsc = false`, live guest `tsc_khz = 1,198,200`).
  - **Kernel & pinning**: Linux `6.16.1`, 4 vCPUs pinned to low-utilization physical cores `163,137,102,135`.
  - **Backing fsync medium & determinism**: `fsync_medium = tmpfs` (`/dev/shm`), `tpm_seed_deterministic = true`, `pq_mode = CAPSTONE_PQ_STAGE1=0`.
  - **Per-suite `CAP_TSC_SKEW` (8-round min-RTT probe)**: `max_vcpu_tsc_skew_us = 0 us` across all suites (`cap_b1_b2 = 0 us` / `rtt = 1 us`, `cap_b3 = 0 us` / `rtt = 1 us`, `cap_b4_s6 = 0 us` / `rtt = 1 us`, `cap_b4_s0 = 0 us` / `rtt = 0 us`, `cap_b4_ring3 = 0 us` / `rtt = 1 us`; overall max `skew = 0 us`, `rtt = 1 us`).
  - **Host loadavg & noise disclosure**: `107.76 127.61 124.10` before run, `87.56 116.37 120.49` after run (`quiet_window = false`, executed with `--allow-noisy --require-kvm`; `noisy_preemption_aborts = 0` across all `112` total 4-vCPU boots: `1` golden `S6` provisioning + `108` warmup/timed boots across 6 suites + `3` validation boots, plus `1` single-vCPU `tsc_khz` probe boot; zero valid timed samples dropped).

## Measured Results (15 Timed Iterations, 3 Warmup)

- **`CAP-B1` (V1 Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`, `max_skew = 0 us`, `rtt = 1 us`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`, `main()` exec to first dual-band `RESOURCE_FLUSH`)**: `76.41 ms` median (IQR `70.24..79.69 ms`, p95 `83.50 ms`, min `66.01 ms`, max `84.56 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `31.62 ms` median (IQR `27.59..33.68 ms`, p95 `36.33 ms`, min `26.91 ms`, max `37.05 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `22.16 ms` median (IQR `19.42..22.81 ms`, p95 `23.47 ms`, min `17.88 ms`, max `24.50 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `63.05 ms` median (IQR `57.53..66.27 ms`, p95 `68.10 ms`, min `52.61 ms`, max `69.86 ms`).
- **`CAP-B2` (V1 End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`, `--tab-delay-ms 0 --input-delay-ms 450`)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `479.40 ms` median (IQR `477.01..479.87 ms`, p95 `482.30 ms`, min `474.14 ms`, max `483.61 ms`; includes the single `450 ms` scripted confirmation delay enforcing Root 11 `>= 400 ms` quiet interval).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.25 ms` median (IQR `450.23..450.27 ms` / `44 us`, p95 `450.29 ms`, min `450.19 ms`, max `450.48 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `29.15 ms` median (IQR `26.81..29.62 ms`, p95 `32.03 ms`, min `23.85 ms`, max `33.32 ms`; pure end-to-end OS execution covering GPU compositing, gesture token, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` TWO-PHASE `fdatasync`).
- **`CAP-B3` (4-vCPU Real `#PF` Crash-Reclaim-Respawn Recovery Latency, calibrated guest `clock_ns()`, `unified_test.elf`, `cap_b3_max_skew_us = 0 us`, `rtt = 1 us`)**:
  - **Hardware `#PF` (`pf_vec=14`) -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + direct-PT `as_destroy_capstone` + `fpu_scrub`) -> zero-double-copy `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `3.99 ms` median (IQR `3.67..4.20 ms`, p95 `4.91 ms`, min `3.53 ms`, max `6.50 ms`; `1.26x` faster wall-time than the prior `5.01 ms` capture on a `1,547,672 kHz` host, and `2.13x` faster than `8.48 ms` in the matched same-host A/B below; faulting AP `rdtsc()` calibrated into BSP clock frame via 8-round min-RTT probe offset, `cap_b3_max_skew_us = 0 us`, `cap_b3_tsc_skew_rtt_us = 1 us`).
- **`CAP-B4` (V2.1 `CAPSTONE-KVM-V21`: End-to-End Feature Cost vs V1, release `unified.elf`, `CAPSTONE_PQ_STAGE1=0`, `fsync_medium = tmpfs`)**:
  - **Steady-state `S6` cold reboot (provisioned vTPM unseal + PCR 12/13 close + encrypted `export.log` replay + `export2.log` `AOSKBLK1` CoW commit; `max_skew = 0 us`, `rtt = 1 us`)**:
    - **Wall-clock cold boot**: `98.79 ms` median (IQR `88.22..111.29 ms`, p95 `124.11 ms`, min `83.59 ms`, max `132.12 ms`).
    - **Guest Stage-1 verify + vTPM `S6` unseal**: `51.61 ms` median (IQR `45.22..56.51 ms`, p95 `60.33 ms`, min `41.49 ms`, max `63.63 ms`).
    - **Guest domain spawn + `files` `TPM_H_FRESH` reconcile**: `25.15 ms` median (IQR `23.18..29.84 ms`, p95 `37.95 ms`, min `22.12 ms`, max `40.06 ms`).
    - **Guest first dual-band flush**: `84.48 ms` median (IQR `75.44..94.42 ms`, p95 `108.47 ms`, min `71.33 ms`, max `117.05 ms`).
    - **Slice elapsed excl. exposure**: `28.84 ms` median (IQR `24.90..31.67 ms`, p95 `34.26 ms`, min `23.34 ms`, max `36.87 ms`; total slice `479.05 ms` median including `450.27 ms` exposure).
  - **First-boot `S0->S6` provisioning + Region-3 genesis (fresh vTPM + blank Region-3 disk; `max_skew = 0 us`, `rtt = 0 us`)**:
    - **Wall-clock cold boot**: `119.87 ms` median (IQR `114.46..135.20 ms`, p95 `144.98 ms`, min `102.27 ms`, max `167.98 ms`).
    - **Guest Stage-1 verify + `S0->S6` provisioning**: `59.00 ms` median (IQR `53.06..71.38 ms`, p95 `73.20 ms`, min `46.71 ms`, max `83.62 ms`).
    - **Guest domain spawn + `KS_OP_AOSK_GENESIS`**: `39.98 ms` median (IQR `38.32..42.69 ms`, p95 `46.48 ms`, min `31.82 ms`, max `52.78 ms`).
    - **Guest first dual-band flush**: `106.10 ms` median (IQR `101.05..119.32 ms`, p95 `129.06 ms`, min `91.06 ms`, max `147.60 ms`).
    - **Slice elapsed excl. exposure**: `28.67 ms` median (IQR `25.61..30.11 ms`, p95 `34.76 ms`, min `23.33 ms`, max `39.47 ms`; total slice `478.89 ms` median including `450.28 ms` exposure).
- **`CAP-B4` (V2.1 True Ring-3 `SYS_KEYSTORE_OP` Round-Trip, `unified_test.elf --capstone-test v21_b4_ring3`, 15x15 serialized `lfence; rdtsc; lfence` CPL=3 ops, `tsc_khz = 1,198,200`, `max_skew = 0 us`, `rtt = 1 us`)**:
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_COUNTER_READ` (`DOM_INIT`, real `SYSCALL` + `8 B` pinned physical `copyout` + `SYSRETQ`)**: `348 cycles` median (`290 ns`; IQR `303..358 cyc` / `253..299 ns`, p95 `408 cyc` / `341 ns`, min `222 cyc` / `185 ns`, max `4,058 cyc` / `3,387 ns`; `+247 cyc` / `+206 ns` over in-kernel Ring-0 direct call).
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_AOSK_SEAL_BLOCK` (`DOM_FILES`, real `SYSCALL` + `4,056 B` copyin + bitsliced CT AES-256-GCM-SIV + SHA-256 + `4,096 B` pinned copyout + `SYSRETQ`)**: `138,001 cycles` median (`115 us`; IQR `134,000..144,794 cyc` / `112..121 us`, p95 `159,065 cyc` / `133 us`, min `93,916 cyc` / `78 us`, max `160,852 cyc` / `134 us`; `+72,581 cyc` / `+60 us` over direct Ring-0 `aosk_seal_sector`).
- **`CAP-B4` (V2.1 In-Kernel Ring-0 Leaf Costs, `unified_test.elf --capstone-test v21_w2_105`, 15x15 serialized `lfence; rdtsc; lfence` ops, `tsc_khz = 1,198,200`)**:
  - **`in-kernel kkeystore_syscall COUNTER_READ` (bypasses Ring-3 `SYSCALL`/copyout)**: `101 cycles` median (`84 ns`; IQR `97..156 cyc` / `81..130 ns`, p95 `169 cyc` / `141 ns`, min `95 cyc` / `79 ns`, max `726 cyc` / `606 ns`).
  - **`in-kernel aosk_seal_sector` (`4,032 B` payload -> `4,096 B` `AOSKBLK1` sector, bitsliced constant-time GPR-only AES-256-GCM-SIV + 5-bit `mulq` 4-block aggregated POLYVAL)**: `65,420 cycles` median (`55 us`; IQR `60,081..65,828 cyc` / `50..55 us`, p95 `85,492 cyc` / `71 us`, min `59,597 cyc` / `50 us`, max `98,774 cyc` / `82 us`; `1.84x` faster wall-time than the prior `101 us` capture on a `1,547,672 kHz` host, and `4.72x` faster than `308,837 cyc` in the matched same-host `1,198,200 kHz` A/B below).
  - **`in-kernel TPM_H_FRESH 112 B NV commit` (64-bit CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`)**: `1,210,213 cycles` median (`1.01 ms`; IQR `1,166,325..1,268,368 cyc` / `0.97..1.06 ms`, p95 `1,516,388 cyc` / `1.27 ms`, min `1,040,569 cyc` / `0.87 ms`, max `1,521,700 cyc` / `1.27 ms`; `1.45x` faster wall-time than the prior `1.47 ms` capture on a `1,547,672 kHz` host, and `4.14x` faster than `4.18 ms` in the matched same-host `1,198,200 kHz` A/B below).
- **`CAP-B4 PQ` (Real In-Guest Post-Quantum Stage-1 `CAPSTONE_PQ_STAGE1=1` vs `CAPSTONE_PQ_STAGE1=0`, interleaved 3-warmup + 15-timed 4-vCPU `S6` cold reboot A/B on `tmpfs`, pinned CPUs `36,122,52,66`, `tsc_khz = 1,198,200`, `max_skew = 0 us`, `rtt = 1 us`, noisy host `loadavg 199.36 -> 199.67`, `quiet_window = false`)**:
  - **In-guest Ring-0 `cap_mldsa65_verify` (FIPS 204 ML-DSA-65 `ctx = "AOSTS1"`, `20/20` `--strict-unpriv` leaves, `0` SIMD/FP/x87 instructions in `mldsa65-leaf.x64.o` and `.alien.leaves`, only kernel FPU save/restore `fxsave64`/`xsave64` in the outer kernel, serialized `lfence; rdtsc; lfence`)**: `3,425,148 cycles` median (`2,859 us` / `2.86 ms`; IQR `2,900,472..3,572,904 cyc` / `2.42..2.98 ms`, p95 `3,901,800 cyc` / `3.26 ms`, min `1,912,068 cyc` / `1.60 ms`, max `3,964,512 cyc` / `3.31 ms`).
  - **Matched `S6` cold reboot wall-clock (`PQ=0` vs `PQ=1`)**: `124.81 ms` median (IQR `117.79..150.28 ms`, p95 `234.19 ms`, min `84.13 ms`, max `306.71 ms`) vs `144.07 ms` median (IQR `120.28..160.39 ms`, p95 `181.54 ms`, min `99.34 ms`, max `182.51 ms`; median delta `+19.26 ms`, min delta `+15.22 ms`).
  - **Matched `S6` guest Stage-1 verify + vTPM `S6` unseal (`PQ=0` vs `PQ=1`)**: `61.64 ms` median (min `40.91 ms`, p95 `77.13 ms`) vs `75.62 ms` median (min `54.14 ms`, p95 `80.53 ms`; median delta `+13.98 ms`).
  - **Matched `S6` guest first dual-band flush (`PQ=0` vs `PQ=1`)**: `107.93 ms` median (min `72.25 ms`, p95 `175.77 ms`) vs `125.04 ms` median (min `87.82 ms`, p95 `138.58 ms`; median delta `+17.12 ms`).
  - **Statistical noise disclosure**: Under `quiet_window = false` (`loadavg ~199`), the full-boot E2E wall and Stage-1 median deltas (`+19.26 ms` / `+13.98 ms`, `IQR ~16 ms`) lie within noisy-host scheduling variance; the serialized in-guest `rdtsc` counter isolates the exact Ring-0 `cap_mldsa65_verify` cost at `2.86 ms` median (`1.60 ms` min, `3,425,148` cyc).

## Same-Host A/B Comparison & Cross-Host Caveat

- **Matched same-host A/B Before vs After (identical `1,198.2 MHz` VM, identical noisy host load)**:
  - `CAP-B1` (V1 cold boot wall-clock): `110.34 -> 76.41 ms` (**1.44x**).
  - `CAP-B4 S6` (V2.1 steady-state cold reboot wall-clock): `194.06 -> 98.79 ms` (**1.96x**).
  - `CAP-B4 S0->S6` (V2.1 first-boot provisioning wall-clock): `315.91 -> 119.87 ms` (**2.64x**).
  - `CAP-B3` (4-vCPU `#PF` crash-reclaim-respawn): `8.48 -> 3.99 ms` (**2.13x**).
  - Ring-0 `aosk_seal_sector` (`seal_4k`): `308,837 -> 65,420 cyc` (**4.72x**).
  - Ring-3 `KS_OP_AOSK_SEAL_BLOCK` (`seal_4k`): `371,980 -> 138,001 cyc` (**2.70x**).
  - Ring-0 `TPM_H_FRESH` 112 B NV commit: `4.18 -> 1.01 ms` (**4.14x**).
- **Wall-time comparison against the prior `1,547,672 kHz` capture (do not compare raw TSC cycle ratios across different TSC frequencies `1,547,672 kHz` vs `1,198,200 kHz`)**:
  - `in-kernel aosk_seal_sector` (`seal_4k`): `101 -> 55 us` (**1.84x** wall-time; raw TSC cycles `156,425 -> 65,420 cyc` span different TSC frequencies).
  - `in-kernel TPM_H_FRESH` 112 B NV commit: `1.47 -> 1.01 ms` (**1.45x** wall-time; raw TSC cycles `2,267,910 -> 1,210,213 cyc` span different TSC frequencies).
  - `CAP-B3`: `5.01 -> 3.99 ms` (**1.26x** wall-time).
- **Cross-host E2E caveat**: Cross-host wall-clock E2E numbers (`52.01 ms` on the quieter `1,547.7 MHz` host vs `76.41 ms` on the noisy `loadavg 88..108`, `1,198.2 MHz` host) are NOT directly comparable across different TSC frequencies and host contention. Use the matched same-host A/B numbers above for direct Before vs After comparisons.
