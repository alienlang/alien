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
  - **Kernel & pinning**: Linux `6.16.1`, 4 vCPUs pinned to `72,73,74,75`.
  - **Backing fsync medium & determinism**: `fsync_medium = tmpfs` (`/dev/shm`), `tpm_seed_deterministic = true`, `pq_mode = CAPSTONE_PQ_STAGE1=0` (with interleaved `CAP-B4 PQ` comparing `CAPSTONE_PQ_STAGE1=0` vs `CAPSTONE_PQ_STAGE1=1`).
  - **Per-suite `CAP_TSC_SKEW` (8-round min-RTT probe)**: `max_vcpu_tsc_skew_us = 0 us` and `tsc_skew_rtt_us = 0 us` across all suites (`cap_b1_b2`, `cap_b3`, `cap_b4_s6`, `cap_b4_s0`, `cap_b4_ring3`, and `cap_b4_pq`).
  - **Host loadavg & noise disclosure**: `46.72 48.58 49.67` before run, `44.62 46.19 48.59` after run (`quiet_window = false`, executed with `--allow-noisy --require-kvm`; `noisy_preemption_aborts = 0` across all `149` total 4-vCPU boots; zero valid timed samples dropped).

## Measured Results (15 Timed Iterations, 3 Warmup)

- **`CAP-B1` (V1 Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`, `max_skew = 0 us`, `rtt = 0 us`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`, `main()` exec to first dual-band `RESOURCE_FLUSH`)**: `58.36 ms` median (IQR `57.17..59.89 ms`, p95 `65.22 ms`, min `50.75 ms`, max `67.46 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `23.19 ms` median (IQR `22.59..23.85 ms`, p95 `25.80 ms`, min `20.54 ms`, max `25.91 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `16.24 ms` median (IQR `15.54..16.48 ms`, p95 `17.73 ms`, min `13.88 ms`, max `18.99 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `46.62 ms` median (IQR `44.83..46.90 ms`, p95 `48.39 ms`, min `40.15 ms`, max `48.56 ms`).
- **`CAP-B2` (V1 End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`, `--tab-delay-ms 0 --input-delay-ms 450`)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `473.46 ms` median (IQR `472.61..473.92 ms`, p95 `474.49 ms`, min `471.19 ms`, max `474.63 ms`; includes the single `450 ms` scripted confirmation delay enforcing Root 11 `>= 400 ms` quiet interval).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.24 ms` median (IQR `450.23..450.26 ms` / `34 us`, p95 `450.29 ms`, min `450.19 ms`, max `450.33 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `23.18 ms` median (IQR `22.28..23.63 ms`, p95 `24.25 ms`, min `21.00 ms`, max `24.34 ms`; pure end-to-end OS execution covering GPU compositing, gesture token, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` TWO-PHASE `fdatasync`).
- **`CAP-B3` (4-vCPU Real `#PF` Crash-Reclaim-Respawn Recovery Latency, calibrated guest `clock_ns()`, `unified_test.elf`, `cap_b3_max_skew_us = 0 us`, `rtt = 0 us`)**:
  - **Hardware `#PF` (`pf_vec=14`) -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + direct-PT `as_destroy_capstone` + `fpu_scrub`) -> zero-double-copy `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `3.81 ms` median (IQR `3.75..3.87 ms`, p95 `4.01 ms`, min `3.72 ms`, max `5.08 ms`; `1.31x` faster wall-time than the prior `5.01 ms` capture on a `1,547,672 kHz` host; faulting AP `rdtsc()` calibrated into BSP clock frame via 8-round min-RTT probe offset, `cap_b3_max_skew_us = 0 us`, `cap_b3_tsc_skew_rtt_us = 0 us`).
- **`CAP-B4` (V2.1 `CAPSTONE-KVM-V21`: End-to-End Feature Cost vs V1, release `unified.elf`, `CAPSTONE_PQ_STAGE1=0`, `fsync_medium = tmpfs`)**:
  - **Steady-state `S6` cold reboot (provisioned vTPM unseal + PCR 12/13 close + encrypted `export.log` replay + `export2.log` `AOSKBLK1` CoW commit; `max_skew = 0 us`, `rtt = 0 us`)**:
    - **Wall-clock cold boot**: `74.09 ms` median (IQR `71.77..75.47 ms`, p95 `87.10 ms`, min `71.11 ms`, max `88.56 ms`).
    - **Guest Stage-1 verify + vTPM `S6` unseal**: `36.79 ms` median (IQR `35.93..37.24 ms`, p95 `40.07 ms`, min `34.84 ms`, max `43.11 ms`).
    - **Guest domain spawn + `files` `TPM_H_FRESH` reconcile**: `20.06 ms` median (IQR `19.51..21.02 ms`, p95 `21.54 ms`, min `18.60 ms`, max `24.33 ms`).
    - **Guest first dual-band flush**: `62.76 ms` median (IQR `61.62..64.78 ms`, p95 `67.24 ms`, min `60.65 ms`, max `74.62 ms`).
    - **Slice elapsed excl. exposure**: `22.76 ms` median (IQR `22.48..24.17 ms`, p95 `24.66 ms`, min `21.25 ms`, max `24.67 ms`; total slice `472.99 ms` median including `450.23 ms` exposure).
  - **First-boot `S0->S6` provisioning + Region-3 genesis (fresh vTPM + blank Region-3 disk; `max_skew = 0 us`, `rtt = 0 us`)**:
    - **Wall-clock cold boot**: `98.98 ms` median (IQR `96.81..102.75 ms`, p95 `111.09 ms`, min `93.62 ms`, max `129.40 ms`).
    - **Guest Stage-1 verify + `S0->S6` provisioning**: `48.48 ms` median (IQR `47.63..49.23 ms`, p95 `54.68 ms`, min `45.62 ms`, max `54.98 ms`).
    - **Guest domain spawn + `KS_OP_AOSK_GENESIS`**: `32.02 ms` median (IQR `31.25..33.44 ms`, p95 `37.85 ms`, min `30.01 ms`, max `42.29 ms`).
    - **Guest first dual-band flush**: `87.77 ms` median (IQR `85.12..90.22 ms`, p95 `96.13 ms`, min `83.25 ms`, max `102.40 ms`).
    - **Slice elapsed excl. exposure**: `23.75 ms` median (IQR `22.74..24.29 ms`, p95 `26.74 ms`, min `21.26 ms`, max `27.38 ms`; total slice `473.98 ms` median including `450.23 ms` exposure).
- **`CAP-B4` (V2.1 True Ring-3 `SYS_KEYSTORE_OP` Round-Trip, `unified_test.elf --capstone-test v21_b4_ring3`, 15x15 serialized `lfence; rdtsc; lfence` CPL=3 ops, `tsc_khz = 1,198,200`, `max_skew = 0 us`, `rtt = 0 us`)**:
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_COUNTER_READ` (`DOM_INIT`, real `SYSCALL` + `8 B` pinned physical `copyout` + `SYSRETQ`)**: `386 cycles` median (`322 ns`; IQR `341..394 cyc` / `285..329 ns`, p95 `408 cyc` / `341 ns`, min `224 cyc` / `187 ns`, max `409 cyc` / `341 ns`; `+292 cyc` / `+244 ns` over in-kernel Ring-0 direct call).
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_AOSK_SEAL_BLOCK` (`DOM_FILES`, real `SYSCALL` + `4,056 B` copyin + bitsliced CT AES-256-GCM-SIV + SHA-256 + `4,096 B` pinned copyout + `SYSRETQ`)**: `150,647 cycles` median (`126 us`; IQR `96,138..151,464 cyc` / `80..126 us`, p95 `154,105 cyc` / `129 us`, min `93,236 cyc` / `78 us`, max `154,616 cyc` / `129 us`; `+90,695 cyc` / `+76 us` over direct Ring-0 `aosk_seal_sector`).
- **`CAP-B4` (V2.1 In-Kernel Ring-0 Leaf Costs, `unified_test.elf --capstone-test v21_w2_105`, 15x15 serialized `lfence; rdtsc; lfence` ops, `tsc_khz = 1,198,200`)**:
  - **`in-kernel kkeystore_syscall COUNTER_READ` (bypasses Ring-3 `SYSCALL`/copyout)**: `94 cycles` median (`78 ns`; IQR `93..95 cyc` / `78..79 ns`, p95 `98 cyc` / `82 ns`, min `93 cyc` / `78 ns`, max `102 cyc` / `85 ns`).
  - **`in-kernel aosk_seal_sector` (`4,032 B` payload -> `4,096 B` `AOSKBLK1` sector, bitsliced constant-time GPR-only AES-256-GCM-SIV + 5-bit `mulq` 4-block aggregated POLYVAL)**: `59,952 cycles` median (`50 us`; IQR `59,704..61,697 cyc` / `50..51 us`, p95 `65,656 cyc` / `55 us`, min `57,696 cyc` / `48 us`, max `67,969 cyc` / `57 us`; `2.02x` faster wall-time than the prior `101 us` capture on a `1,547,672 kHz` host).
  - **`in-kernel TPM_H_FRESH 112 B NV commit` (64-bit CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`)**: `1,052,228 cycles` median (`878 us` / `0.88 ms`; IQR `1,035,652..1,069,430 cyc` / `864..893 us`, p95 `1,135,116 cyc` / `947 us`, min `1,020,089 cyc` / `851 us`, max `1,151,158 cyc` / `961 us`; `1.67x` faster wall-time than the prior `1.47 ms` capture on a `1,547,672 kHz` host).
- **`CAP-B4 PQ` (Real In-Guest Post-Quantum Stage-1 `CAPSTONE_PQ_STAGE1=1` vs `CAPSTONE_PQ_STAGE1=0`, interleaved 3-warmup + 15-timed 4-vCPU `S6` cold reboot A/B on `tmpfs`, pinned CPUs `72,73,74,75`, `tsc_khz = 1,198,200`, `max_skew = 0 us`, `rtt = 0 us`, host `loadavg 40.14 -> 44.62`, `quiet_window = false`)**:
  - **In-guest Ring-0 `cap_mldsa65_verify` (FIPS 204 ML-DSA-65 `ctx = "AOSTS1"`, `20/20` `--strict-unpriv` leaves, `0` SIMD/FP/x87/AMX instructions in `mldsa65-leaf.x64.o` and `.alien.leaves`, only kernel FPU save/restore `fxsave64`/`xsave64` in the outer kernel, serialized `lfence; rdtsc; lfence`)**: `1,679,928 cycles` median (`1,402 us` / `1.40 ms`; IQR `1,610,412..1,695,228 cyc` / `1.34..1.42 ms`, p95 `1,800,672 cyc` / `1.50 ms`, min `1,534,188 cyc` / `1.28 ms`, max `1,933,272 cyc` / `1.61 ms`).
  - **Matched `S6` cold reboot wall-clock (`PQ=0` vs `PQ=1`)**: `72.67 ms` median (IQR `72.26..76.57 ms`, p95 `83.72 ms`, min `67.91 ms`, max `84.61 ms`) vs `75.97 ms` median (IQR `74.72..83.31 ms`, p95 `88.02 ms`, min `73.82 ms`, max `95.51 ms`; median delta `+3.31 ms` / `+3,305 us`).
  - **Matched `S6` guest Stage-1 verify + vTPM `S6` unseal (`PQ=0` vs `PQ=1`)**: `36.66 ms` median (IQR `35.47..37.99 ms`, p95 `40.22 ms`, min `33.98 ms`, max `41.89 ms`) vs `39.10 ms` median (IQR `38.84..40.78 ms`, p95 `43.35 ms`, min `38.41 ms`, max `44.26 ms`; median delta `+2.45 ms` / `+2,447 us`).
  - **Matched `S6` guest first dual-band flush (`PQ=0` vs `PQ=1`)**: `62.00 ms` median (IQR `61.54..64.08 ms`, p95 `70.99 ms`, min `57.80 ms`, max `72.09 ms`) vs `64.78 ms` median (IQR `63.69..66.53 ms`, p95 `72.66 ms`, min `63.43 ms`, max `74.45 ms`; median delta `+2.78 ms` / `+2,782 us`).
  - **Noise disclosure**: Executed with `--allow-noisy` under `quiet_window = false` (`loadavg 40.14 -> 44.62` on 166 logical CPUs, `0` preemption aborts); the serialized in-guest `rdtsc` counter isolates Ring-0 `cap_mldsa65_verify` at `1.40 ms` median (`1.28 ms` min, `1,679,928` cyc), accounting for `1.40 ms` of the `+2.45 ms` Stage-1 delta (and `+3.31 ms` full-boot wall delta, with the remainder reflecting PQ metadata/PCR-13 work and noisy-host scheduling variance).

## Cross-Host Comparison Caveat

- **Wall-time comparison against the prior `1,547,672 kHz` capture (do not compare raw TSC cycle ratios across different TSC frequencies `1,547,672 kHz` vs `1,198,200 kHz`)**:
  - `in-kernel aosk_seal_sector` (`seal_4k`): `101 -> 50 us` (**2.02x** wall-time; raw TSC cycles `156,425 -> 59,952 cyc` span different TSC frequencies).
  - `in-kernel TPM_H_FRESH` 112 B NV commit: `1.47 -> 0.88 ms` (**1.67x** wall-time; raw TSC cycles `2,267,910 -> 1,052,228 cyc` span different TSC frequencies).
  - `CAP-B3`: `5.01 -> 3.81 ms` (**1.31x** wall-time).
- **Cross-host E2E caveat**: Cross-host wall-clock E2E numbers (`52.01 ms` on the quieter `1,547.7 MHz` host vs `58.36 ms` on the noisy `loadavg 46.72 -> 44.62`, `1,198.2 MHz` host) are NOT directly comparable across different TSC frequencies and host contention.
