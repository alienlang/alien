# AlienOS Capstone 4-vCPU KVM Benchmarks (`CAP-B1..CAP-B4`)

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="../../../docs/assets/charts/bench-os-capstone-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="../../../docs/assets/charts/bench-os-capstone-light.svg">
    <img src="../../../docs/assets/charts/bench-os-capstone-light.svg" alt="AlienOS Capstone 4-vCPU KVM benchmark CAP-B1 to CAP-B4" width="390">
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
- **End-to-end feature cost, true Ring-3 `SYS_KEYSTORE_OP` round-trip, and Ring-0 leaf primitives (`CAP-B4`)**: Per [`docs/designs/os/alien-os-capstone-v21-design.md`](../../../docs/designs/os/alien-os-capstone-v21-design.md) Section 4.2, V2.1 full-boot and `export.log` slice numbers are labeled explicitly as **end-to-end feature cost** relative to V1 because V2.1 performs durable vTPM CRB NV persistence, PCR 12/13 authentication, HKDF key derivation, and `AOSKBLK1` AEAD encryption. Isolated `CAP-B4` micro-benchmarks measure BOTH true Ring-3 `SYSCALL` + `copyout` round-trip costs (`unified_test.elf --capstone-test v21_b4_ring3`) and in-kernel Ring-0 direct leaf primitives (`unified_test.elf --capstone-test v21_w2_105`), each using 1 outer warmup + 5 outer timed 4-vCPU VM boots averaging 15 inner timed ops after 3 inner warmup ops (`75` timed ops per primitive, serialized with `lfence; rdtsc; lfence` and fail-closed return and payload checks on every call):
  - `Ring-3 SYS_KEYSTORE_OP KS_OP_COUNTER_READ` (`DOM_INIT`, `CPL=3`): full Ring-3 `SYSCALL` -> `KeystoreOpMutex` -> `PermitLock` -> `FrameLock -> PermitLock -> SchedLock` pinned physical `8 B` `copyout` -> `SYSRETQ` round-trip.
  - `Ring-3 SYS_KEYSTORE_OP KS_OP_AOSK_SEAL_BLOCK` (`DOM_FILES`, `CPL=3`): full Ring-3 `SYSCALL` -> `4,056 B` `copyin` -> bitsliced constant-time AES-256-GCM-SIV -> SHA-256 sector hash -> `4,096 B` pinned physical `copyout` -> `SYSRETQ` round-trip.
  - `in-kernel kkeystore_syscall COUNTER_READ`: direct Ring-0 call that bypasses Ring-3 `SYSCALL`/copyout entry and exit overhead.
  - `in-kernel aosk_seal_sector`: direct Ring-0 leaf call sealing a `4,032 B` payload into a `4,096 B` `AOSKBLK1` sector via bitsliced constant-time AES-256-GCM-SIV (bypasses Ring-3 `SYSCALL`/copyin/copyout/SHA-256 framing).
  - `in-kernel TPM_H_FRESH 112 B NV commit`: direct Ring-0 `ktpm_fresh_write` performing full CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`.
  - Exact guest RDTSC cycle distributions are reported alongside time conversions using the live KVM-reported `tsc_khz = 1,547,672`.
- **Single-clock, multi-round min-RTT `CAP_TSC_SKEW` probe & calibrated `CAP-B3` timing**: Host `CLOCK_MONOTONIC` wall-clock boot time is reported separately from guest `clock_ns()` phase splits (with strict `stage1_us > 0`, `spawn_us > 0`, and `stage1_us + spawn_us <= first_flush_us`, zero clamping). Vertical-slice timings (`CAP-B2` and `CAP-B4` slice milestones) read all four timestamps strictly from guest `clock_ns()` (`SYS_CLOCK_NS`) with zero cross-clock subtraction. At every 4-vCPU boot before starting the scheduler, `smp_boot()` runs an 8-round serialized BSP-to-AP Cristian/NTP probe per AP, keeps the minimum-RTT round per AP (`CAP_TSC_SKEW max_us=<N> rtt_us=<M>`), and stores the signed min-RTT offset `g_ap_tsc_offset_cyc[c]`. `CAP-B3` calibrates the faulting sibling vCPU's serialized `#PF` `rdtsc()` into the BSP's clock frame via `g_ap_tsc_offset_cyc[c]`, and both `max_vcpu_tsc_skew_us` and `tsc_skew_rtt_us` are recorded per suite in `results.json`. Summary percentiles use symmetric floor indexing `idx = (n - 1) * num / den`.
- **Equal-work baseline rule**: Per [`docs/designs/os/alien-os-capstone-design.md`](../../../docs/designs/os/alien-os-capstone-design.md) Section 6.3, only measured AlienOS Capstone absolute latencies and cycle counts are reported here, with zero fabricated targets and zero speculative Linux ratios.
- **Measured host environment**:
  - **CPU & virtualization**: AMD EPYC-Genoa Processor (`192` logical CPUs, `x86-64`, nested `hypervisor_guest = true`, `tsc_known_freq = true`, `tsc_scale = true`, `constant_tsc = false`, `invariant_tsc = false`, live guest `tsc_khz = 1,547,672`).
  - **Kernel & pinning**: Linux `6.16.1`, 4 vCPUs pinned to `117,118,119,120`.
  - **Backing fsync medium & determinism**: `fsync_medium = tmpfs` (`/dev/shm`), `tpm_seed_deterministic = true`, `pq_mode = CAPSTONE_PQ_STAGE1=0` (with interleaved `CAP-B4 PQ` comparing `CAPSTONE_PQ_STAGE1=0` vs `CAPSTONE_PQ_STAGE1=1`).
  - **Per-suite `CAP_TSC_SKEW` (8-round min-RTT probe)**: `max_vcpu_tsc_skew_us = 5 us` and `tsc_skew_rtt_us = 12 us` overall (`b1_b2 = 0 us`, `b3 = 0 us / rtt 1 us`, `b4_s6 = 5 us`, `b4_s0 = 0 us`, `b4_ring3 = 0 us`, `b4_pq = 0 us / rtt 1 us`).
  - **Host loadavg & noise disclosure**: `42.26 53.57 67.71` before run, `36.63 48.91 64.75` after run (`quiet_window = false`, executed with `--allow-noisy --require-kvm --warmup 1 --iters 5`; `noisy_preemption_aborts = 0` across all `53` total 4-vCPU boots; zero valid timed samples dropped).

## Measured Results (5 Timed Iterations, 1 Warmup)

- **`CAP-B1` (V1 Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`, `max_skew = 0 us`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`, `main()` exec to first dual-band `RESOURCE_FLUSH`)**: `36.56 ms` median (IQR `36.46..36.69 ms`, p95 `36.69 ms`, min `36.21 ms`, max `36.87 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `15.59 ms` median (IQR `15.47..15.63 ms`, p95 `15.63 ms`, min `15.43 ms`, max `15.80 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `11.52 ms` median (IQR `11.50..11.70 ms`, p95 `11.70 ms`, min `11.45 ms`, max `11.93 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `30.97 ms` median (IQR `30.80..31.08 ms`, p95 `31.08 ms`, min `30.68 ms`, max `31.25 ms`).
- **`CAP-B2` (V1 End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`, `--tab-delay-ms 0 --input-delay-ms 450`)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `464.06 ms` median (IQR `463.95..464.13 ms`, p95 `464.13 ms`, min `463.93 ms`, max `466.80 ms`; includes the single `450 ms` scripted confirmation delay enforcing Root 11 `>= 400 ms` quiet interval).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.22 ms` median (IQR `450.21..450.22 ms`, p95 `450.22 ms`, min `450.19 ms`, max `450.22 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `13.84 ms` median (IQR `13.76..13.92 ms`, p95 `13.92 ms`, min `13.71 ms`, max `16.58 ms`; pure end-to-end OS execution covering GPU compositing, gesture token, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` TWO-PHASE `fdatasync`).
- **`CAP-B3` (4-vCPU Real `#PF` Crash-Reclaim-Respawn Recovery Latency, calibrated guest `clock_ns()`, `unified_test.elf`, `cap_b3_max_skew_us = 0 us`, `rtt = 1 us`)**:
  - **Hardware `#PF` (`pf_vec=14`) -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + direct-PT `as_destroy_capstone` + `fpu_scrub`) -> zero-double-copy `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `1.75 ms` median (IQR `1.72..1.75 ms`, p95 `1.75 ms`, min `1.72 ms`, max `1.90 ms`; faulting AP `rdtsc()` calibrated into BSP clock frame via 8-round min-RTT probe offset).
- **`CAP-B4` (V2.1 `CAPSTONE-KVM-V21`: End-to-End Feature Cost vs V1, release `unified.elf`, `CAPSTONE_PQ_STAGE1=0`, `fsync_medium = tmpfs`)**:
  - **Steady-state `S6` cold reboot (provisioned vTPM unseal + PCR 12/13 close + encrypted `export.log` replay + `export2.log` `AOSKBLK1` CoW commit; `max_skew = 5 us`)**:
    - **Wall-clock cold boot**: `59.62 ms` median (IQR `58.92..59.95 ms`, p95 `59.95 ms`, min `58.23 ms`, max `60.42 ms`).
    - **Guest Stage-1 verify + vTPM `S6` unseal**: `29.97 ms` median (IQR `29.95..30.26 ms`, p95 `30.26 ms`, min `28.50 ms`, max `30.28 ms`).
    - **Guest domain spawn + `files` `TPM_H_FRESH` reconcile**: `18.45 ms` median (IQR `18.43..18.92 ms`, p95 `18.92 ms`, min `17.67 ms`, max `19.37 ms`).
    - **Guest first dual-band flush**: `53.59 ms` median (IQR `52.61..53.71 ms`, p95 `53.71 ms`, min `52.53 ms`, max `54.15 ms`).
    - **Slice elapsed excl. exposure**: `17.65 ms` median (IQR `17.36..18.22 ms`, p95 `18.22 ms`, min `15.37 ms`, max `18.86 ms`; total slice `467.88 ms` median including `450.22 ms` exposure).
  - **First-boot `S0->S6` provisioning + Region-3 genesis (fresh vTPM + blank Region-3 disk; `max_skew = 0 us`)**:
    - **Wall-clock cold boot**: `66.02 ms` median (IQR `65.21..66.27 ms`, p95 `66.27 ms`, min `64.11 ms`, max `66.67 ms`).
    - **Guest Stage-1 verify + `S0->S6` provisioning**: `34.70 ms` median (IQR `34.00..34.74 ms`, p95 `34.74 ms`, min `33.65 ms`, max `35.27 ms`).
    - **Guest domain spawn + `KS_OP_AOSK_GENESIS`**: `21.90 ms` median (IQR `21.60..22.13 ms`, p95 `22.13 ms`, min `21.09 ms`, max `22.37 ms`).
    - **Guest first dual-band flush**: `60.39 ms` median (IQR `59.67..60.52 ms`, p95 `60.52 ms`, min `58.66 ms`, max `60.67 ms`).
    - **Slice elapsed excl. exposure**: `13.89 ms` median (IQR `13.80..14.26 ms`, p95 `14.26 ms`, min `13.72 ms`, max `14.28 ms`; total slice `464.12 ms` median including `450.23 ms` exposure).
- **`CAP-B4` (V2.1 True Ring-3 `SYS_KEYSTORE_OP` Round-Trip, `unified_test.elf --capstone-test v21_b4_ring3`, 5x15 serialized `lfence; rdtsc; lfence` CPL=3 ops, `tsc_khz = 1,547,672`, `max_skew = 0 us`)**:
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_COUNTER_READ` (`DOM_INIT`, real `SYSCALL` + `8 B` pinned physical `copyout` + `SYSRETQ`)**: `527 cycles` median (`341 ns`; IQR `518..535 cyc` / `335..346 ns`, p95 `535 cyc` / `346 ns`, min `512 cyc` / `331 ns`, max `618 cyc` / `399 ns`; `+216 cyc` / `+140 ns` over in-kernel Ring-0 direct call).
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_AOSK_SEAL_BLOCK` (`DOM_FILES`, real `SYSCALL` + `4,056 B` copyin + bitsliced CT AES-256-GCM-SIV + SHA-256 + `4,096 B` pinned copyout + `SYSRETQ`)**: `121,544 cycles` median (`79 us`; IQR `120,585..122,104 cyc` / `78..79 us`, p95 `122,104 cyc` / `79 us`, min `120,281 cyc` / `78 us`, max `130,856 cyc` / `85 us`; `+36,097 cyc` / `+24 us` over direct Ring-0 `aosk_seal_sector`).
- **`CAP-B4` (V2.1 In-Kernel Ring-0 Leaf Costs, `unified_test.elf --capstone-test v21_w2_105`, 5x15 serialized `lfence; rdtsc; lfence` ops, `tsc_khz = 1,547,672`)**:
  - **`in-kernel kkeystore_syscall COUNTER_READ` (bypasses Ring-3 `SYSCALL`/copyout)**: `311 cycles` median (`201 ns`; IQR `307..312 cyc` / `198..202 ns`, p95 `312 cyc` / `202 ns`, min `301 cyc` / `194 ns`, max `425 cyc` / `275 ns`).
  - **`in-kernel aosk_seal_sector` (`4,032 B` payload -> `4,096 B` `AOSKBLK1` sector, bitsliced constant-time GPR-only AES-256-GCM-SIV + 5-bit `mulq` 4-block aggregated POLYVAL)**: `85,447 cycles` median (`55 us`; IQR `85,349..87,387 cyc` / `55..56 us`, p95 `87,387 cyc` / `56 us`, min `85,168 cyc` / `55 us`, max `135,078 cyc` / `87 us`).
  - **`in-kernel TPM_H_FRESH 112 B NV commit` (64-bit CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`)**: `950,655 cycles` median (`614 us` / `0.61 ms`; IQR `945,803..954,063 cyc` / `611..616 us`, p95 `954,063 cyc` / `616 us`, min `936,024 cyc` / `605 us`, max `955,054 cyc` / `617 us`).
- **`CAP-B4 PQ` (Real In-Guest Post-Quantum Stage-1 `CAPSTONE_PQ_STAGE1=1` vs `CAPSTONE_PQ_STAGE1=0`, interleaved 1-warmup + 5-timed 4-vCPU `S6` cold reboot A/B on `tmpfs`, pinned CPUs `117,118,119,120`, `tsc_khz = 1,547,672`, `max_skew = 0 us`, `rtt = 1 us`, host `loadavg 37.03 -> 36.63`, `quiet_window = false`)**:
  - **In-guest Ring-0 `cap_mldsa65_verify` (FIPS 204 ML-DSA-65 `ctx = "AOSTS1"`, `20/20` `--strict-unpriv` leaves, `0` SIMD/FP/x87/AMX instructions in `mldsa65-leaf.x64.o` and `.alien.leaves`, only kernel FPU save/restore `fxsave64`/`xsave64` in the outer kernel, serialized `lfence; rdtsc; lfence`)**: `1,605,506 cycles` median (`1,037 us` / `1.04 ms`; IQR `1,589,432..1,619,145 cyc` / `1.03..1.05 ms`, p95 `1,619,145 cyc` / `1.05 ms`, min `1,582,891 cyc` / `1.02 ms`, max `2,061,655 cyc` / `1.33 ms`).
  - **Matched `S6` cold reboot wall-clock (`PQ=0` vs `PQ=1`)**: `52.48 ms` median (IQR `51.88..53.10 ms`, p95 `53.10 ms`, min `50.66 ms`, max `53.65 ms`) vs `54.67 ms` median (IQR `54.62..55.38 ms`, p95 `55.38 ms`, min `53.61 ms`, max `65.78 ms`; median delta `+2.19 ms` / `+2,194 us`).
  - **Matched `S6` guest Stage-1 verify + vTPM `S6` unseal (`PQ=0` vs `PQ=1`)**: `27.58 ms` median (IQR `27.25..28.02 ms`, p95 `28.02 ms`, min `26.78 ms`, max `28.14 ms`) vs `29.68 ms` median (IQR `28.77..30.23 ms`, p95 `30.23 ms`, min `28.70 ms`, max `36.91 ms`; median delta `+2.10 ms` / `+2,095 us`).
  - **Matched `S6` guest first dual-band flush (`PQ=0` vs `PQ=1`)**: `46.66 ms` median (IQR `46.13..46.88 ms`, p95 `46.88 ms`, min `44.97 ms`, max `47.99 ms`) vs `48.85 ms` median (IQR `48.30..49.47 ms`, p95 `49.47 ms`, min `47.79 ms`, max `58.64 ms`; median delta `+2.19 ms` / `+2,189 us`).
  - **Noise disclosure**: Executed with `--allow-noisy` under `quiet_window = false` (`loadavg 37.03 -> 36.63` on 192 logical CPUs, `0` preemption aborts); the serialized in-guest `rdtsc` counter isolates Ring-0 `cap_mldsa65_verify` at `1.04 ms` median (`1.02 ms` min, `1,605,506` cyc), accounting for `1.04 ms` of the `+2.10 ms` Stage-1 delta (and `+2.19 ms` full-boot wall delta, with the remainder reflecting PQ metadata/PCR-13 work and noisy-host scheduling variance).

## Cross-Host Comparison Caveat

- **Do not compare raw TSC cycle counts across hosts with different TSC frequencies (`1,547,672 kHz` vs `1,198,200 kHz`)**: Wall-clock E2E latencies also depend on host contention (`quiet_window = false`, `loadavg 42.26 -> 36.63`) and TSC rate, so treat cross-host comparisons strictly as directional context.
