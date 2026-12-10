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
  - Exact guest RDTSC cycle distributions are reported alongside time conversions using the live KVM-reported `tsc_khz = 1,547,672`.
- **Single-clock, multi-round min-RTT `CAP_TSC_SKEW` probe & calibrated `CAP-B3` timing**: Host `CLOCK_MONOTONIC` wall-clock boot time is reported separately from guest `clock_ns()` phase splits (with strict `stage1_us > 0`, `spawn_us > 0`, and `stage1_us + spawn_us <= first_flush_us`, zero clamping). Vertical-slice timings (`CAP-B2` and `CAP-B4` slice milestones) read all four timestamps strictly from guest `clock_ns()` (`SYS_CLOCK_NS`) with zero cross-clock subtraction. At every 4-vCPU boot before starting the scheduler, `smp_boot()` runs a 16-round serialized BSP-to-AP Cristian/NTP probe per AP, keeps the minimum-RTT round per AP (`CAP_TSC_SKEW max_us=<N> rtt_us=<M>`), and stores the signed min-RTT offset `g_ap_tsc_offset_cyc[c]`. `CAP-B3` calibrates the faulting sibling vCPU's serialized `#PF` `rdtsc()` into the BSP's clock frame via `g_ap_tsc_offset_cyc[c]`, and both `max_vcpu_tsc_skew_us` and `tsc_skew_rtt_us` are recorded per suite in `results.json`. Summary percentiles use symmetric floor indexing `idx = (n - 1) * num / den`.
- **Equal-work baseline rule**: Per [`docs/ALIEN-OS-CAPSTONE-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-DESIGN.md) Section 6.3, only measured AlienOS Capstone absolute latencies and cycle counts are reported here, with zero fabricated targets and zero speculative Linux ratios.
- **Measured host environment**:
  - **CPU & virtualization**: AMD EPYC-Genoa Processor (`192` logical CPUs, 1 thread per core, `x86-64`, nested `hypervisor_guest = true`, `tsc_known_freq = true`, `tsc_scale = true`, `constant_tsc = false`, `invariant_tsc = false`, live guest `tsc_khz = 1,547,672`).
  - **Kernel & pinning**: Linux `6.16.1`, 4 vCPUs pinned to idle physical CPUs `35,66,106,150`.
  - **Backing fsync medium & determinism**: `fsync_medium = tmpfs` (`/dev/shm`), `tpm_seed_deterministic = true`, `pq_mode = CAPSTONE_PQ_STAGE1=0`.
  - **Per-suite `CAP_TSC_SKEW` (16-round min-RTT probe)**: `max_vcpu_tsc_skew_us = 0 us` across all suites (`cap_b1_b2 = 0 us` / `rtt = 1 us`, `cap_b3 = 0 us` / `rtt = 0 us`, `cap_b4_s6 = 0 us` / `rtt = 0 us`, `cap_b4_s0 = 0 us` / `rtt = 0 us`, `cap_b4_ring3 = 0 us` / `rtt = 0 us`; overall max `skew = 0 us`, `rtt = 1 us`).
  - **Host loadavg & noise disclosure**: `62.52 64.50 65.70` before run, `56.59 62.25 64.81` after run (`quiet_window = false`, executed with `--allow-noisy --require-kvm`; `noisy_preemption_aborts = 0` across all `112` total 4-vCPU boots: `1` golden `S6` provisioning + `108` warmup/timed boots across 6 suites + `3` validation boots, plus `1` single-vCPU `tsc_khz` probe boot; zero valid timed samples dropped).

## Measured Results (15 Timed Iterations, 3 Warmup)

- **`CAP-B1` (V1 Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`, `max_skew = 0 us`, `rtt = 1 us`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`, `main()` exec to first dual-band `RESOURCE_FLUSH`)**: `52.01 ms` median (IQR `49.58..53.31 ms`, p95 `57.66 ms`, min `46.55 ms`, max `60.17 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `22.49 ms` median (IQR `21.26..24.10 ms`, p95 `26.77 ms`, min `20.70 ms`, max `27.07 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `13.60 ms` median (IQR `12.88..14.18 ms`, p95 `15.63 ms`, min `12.12 ms`, max `16.62 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `42.03 ms` median (IQR `38.24..42.40 ms`, p95 `46.14 ms`, min `37.26 ms`, max `48.44 ms`).
- **`CAP-B2` (V1 End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`, `--tab-delay-ms 0 --input-delay-ms 450`)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `469.35 ms` median (IQR `468.27..469.58 ms`, p95 `469.93 ms`, min `467.37 ms`, max `471.08 ms`; includes the single `450 ms` scripted confirmation delay enforcing Root 11 `>= 400 ms` quiet interval).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.20 ms` median (IQR `450.19..450.21 ms` / `18 us`, p95 `450.23 ms`, min `450.18 ms`, max `450.23 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `19.12 ms` median (IQR `18.07..19.39 ms`, p95 `19.71 ms`, min `17.18 ms`, max `20.86 ms`; pure end-to-end OS execution covering GPU compositing, gesture token, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` TWO-PHASE `fdatasync`).
- **`CAP-B3` (4-vCPU Real `#PF` Crash-Reclaim-Respawn Recovery Latency, calibrated guest `clock_ns()`, `unified_test.elf`, `cap_b3_max_skew_us = 0 us`, `rtt = 0 us`)**:
  - **Hardware `#PF` (`pf_vec=14`) -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + direct-PT `as_destroy_capstone` + `fpu_scrub`) -> zero-double-copy `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `5.01 ms` median (IQR `4.90..5.04 ms`, p95 `5.20 ms`, min `4.77 ms`, max `5.38 ms`; faulting AP `rdtsc()` calibrated into BSP clock frame via 16-round min-RTT probe offset, `cap_b3_max_skew_us = 0 us`, `cap_b3_tsc_skew_rtt_us = 0 us`).
- **`CAP-B4` (V2.1 `CAPSTONE-KVM-V21`: End-to-End Feature Cost vs V1, release `unified.elf`, `CAPSTONE_PQ_STAGE1=0`, `fsync_medium = tmpfs`)**:
  - **Steady-state `S6` cold reboot (provisioned vTPM unseal + PCR 12/13 close + encrypted `export.log` replay + `export2.log` `AOSKBLK1` CoW commit; `max_skew = 0 us`, `rtt = 0 us`)**:
    - **Wall-clock cold boot**: `73.90 ms` median (IQR `72.53..79.49 ms`, p95 `88.82 ms`, min `69.92 ms`, max `89.54 ms`).
    - **Guest Stage-1 verify + vTPM `S6` unseal**: `42.74 ms` median (IQR `41.52..46.95 ms`, p95 `53.26 ms`, min `40.88 ms`, max `54.44 ms`).
    - **Guest domain spawn + `files` `TPM_H_FRESH` reconcile**: `16.45 ms` median (IQR `15.26..17.09 ms`, p95 `18.26 ms`, min `15.04 ms`, max `19.07 ms`).
    - **Guest first dual-band flush**: `64.03 ms` median (IQR `61.39..69.81 ms`, p95 `75.83 ms`, min `60.57 ms`, max `76.98 ms`).
    - **Slice elapsed excl. exposure**: `18.99 ms` median (IQR `18.24..19.83 ms`, p95 `20.46 ms`, min `17.70 ms`, max `21.05 ms`; total slice `469.19 ms` median including `450.22 ms` exposure).
  - **First-boot `S0->S6` provisioning + Region-3 genesis (fresh vTPM + blank Region-3 disk; `max_skew = 0 us`, `rtt = 0 us`)**:
    - **Wall-clock cold boot**: `114.79 ms` median (IQR `110.55..116.59 ms`, p95 `121.14 ms`, min `108.61 ms`, max `131.08 ms`).
    - **Guest Stage-1 verify + `S0->S6` provisioning**: `58.38 ms` median (IQR `57.04..59.01 ms`, p95 `62.84 ms`, min `55.39 ms`, max `70.25 ms`).
    - **Guest domain spawn + `KS_OP_AOSK_GENESIS`**: `40.28 ms` median (IQR `39.74..41.87 ms`, p95 `44.61 ms`, min `39.00 ms`, max `45.24 ms`).
    - **Guest first dual-band flush**: `105.18 ms` median (IQR `101.06..106.45 ms`, p95 `110.94 ms`, min `98.63 ms`, max `120.33 ms`).
    - **Slice elapsed excl. exposure**: `17.88 ms` median (IQR `17.62..18.07 ms`, p95 `19.97 ms`, min `16.95 ms`, max `20.19 ms`; total slice `468.09 ms` median including `450.22 ms` exposure).
- **`CAP-B4` (V2.1 True Ring-3 `SYS_KEYSTORE_OP` Round-Trip, `unified_test.elf --capstone-test v21_b4_ring3`, 15x15 serialized `lfence; rdtsc; lfence` CPL=3 ops, `tsc_khz = 1,547,672`, `max_skew = 0 us`, `rtt = 0 us`)**:
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_COUNTER_READ` (`DOM_INIT`, real `SYSCALL` + `8 B` pinned physical `copyout` + `SYSRETQ`)**: `448 cycles` median (`289 ns`; IQR `442..452 cyc` / `286..292 ns`, p95 `515 cyc` / `333 ns`, min `411 cyc` / `266 ns`, max `655 cyc` / `423 ns`; `+167 cyc` / `+107 ns` over in-kernel Ring-0 direct call).
  - **`Ring-3 SYS_KEYSTORE_OP KS_OP_AOSK_SEAL_BLOCK` (`DOM_FILES`, real `SYSCALL` + `4,056 B` copyin + bitsliced CT AES-256-GCM-SIV + SHA-256 + `4,096 B` pinned copyout + `SYSRETQ`)**: `200,203 cycles` median (`129 us`; IQR `198,419..201,289 cyc` / `128..130 us`, p95 `246,665 cyc` / `159 us`, min `196,736 cyc` / `127 us`, max `279,141 cyc` / `180 us`; `+43,778 cyc` / `+28 us` over direct Ring-0 `aosk_seal_sector`).
- **`CAP-B4` (V2.1 In-Kernel Ring-0 Leaf Costs, `unified_test.elf --capstone-test v21_w2_105`, 15x15 serialized `lfence; rdtsc; lfence` ops, `tsc_khz = 1,547,672`)**:
  - **`in-kernel kkeystore_syscall COUNTER_READ` (bypasses Ring-3 `SYSCALL`/copyout)**: `281 cycles` median (`182 ns`; IQR `279..285 cyc` / `180..184 ns`, p95 `299 cyc` / `193 ns`, min `278 cyc` / `180 ns`, max `391 cyc` / `253 ns`).
  - **`in-kernel aosk_seal_sector` (`4,032 B` payload -> `4,096 B` `AOSKBLK1` sector, bitsliced constant-time AES-256-GCM-SIV)**: `156,425 cycles` median (`101 us`; IQR `154,561..160,226 cyc` / `100..104 us`, p95 `178,572 cyc` / `115 us`, min `153,781 cyc` / `99 us`, max `197,519 cyc` / `128 us`).
  - **`in-kernel TPM_H_FRESH 112 B NV commit` (full CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`)**: `2,267,910 cycles` median (`1.47 ms`; IQR `2,220,688..2,314,725 cyc` / `1.44..1.50 ms`, p95 `2,511,664 cyc` / `1.62 ms`, min `2,202,396 cyc` / `1.42 ms`, max `2,549,263 cyc` / `1.65 ms`).
