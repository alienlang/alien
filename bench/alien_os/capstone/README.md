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
- **End-to-end feature cost vs in-kernel Ring-0 leaf primitives (`CAP-B4`)**: Per [`docs/ALIEN-OS-CAPSTONE-V21-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-V21-DESIGN.md) Section 4.2, V2.1 full-boot and `export.log` slice numbers are labeled explicitly as **end-to-end feature cost** relative to V1 because V2.1 performs durable vTPM CRB NV persistence, PCR 12/13 authentication, HKDF key derivation, and `AOSKBLK1` AEAD encryption. The isolated `CAP-B4` micro-benchmarks (`unified_test.elf --capstone-test v21_w2_105`, 3 outer warmup + 15 outer timed 4-vCPU VM boots, each averaging 15 inner timed ops after 3 inner warmup ops = 225 timed ops per primitive, serialized with `lfence; rdtsc; lfence` and fail-closed return checks on every call) measure **in-kernel Ring-0 leaf costs** directly inside `kkeystore_run_v21_test`:
  - `in-kernel kkeystore_syscall COUNTER_READ`: direct Ring-0 call that bypasses Ring-3 `SYSCALL`/copyout entry and exit overhead.
  - `in-kernel aosk_seal_sector`: direct Ring-0 leaf call sealing a `4,032 B` payload into a `4,096 B` `AOSKBLK1` sector via bitsliced constant-time AES-256-GCM-SIV (bypasses Ring-3 `SYSCALL`/IPC/block-driver framing).
  - `in-kernel TPM_H_FRESH 112 B NV commit`: direct Ring-0 `ktpm_fresh_write` performing full CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`.
  - Exact guest RDTSC cycle distributions are reported alongside time conversions using the live KVM-reported `tsc_khz = 1,547,672`.
- **Single-clock, `CAP_TSC_SKEW` probe & cross-vCPU disclosure**: Host `CLOCK_MONOTONIC` wall-clock boot time is reported separately from guest `clock_ns()` phase splits (with strict `stage1_us > 0`, `spawn_us > 0`, and `stage1_us + spawn_us <= first_flush_us`, zero clamping). Vertical-slice timings (`CAP-B2` and `CAP-B4` slice milestones) read all four timestamps strictly from guest `clock_ns()` (`SYS_CLOCK_NS`) with zero cross-clock subtraction. At every 4-vCPU boot before starting the scheduler, the kernel estimates cross-vCPU TSC skew (`CAP_TSC_SKEW`) via a BSP-to-AP round-trip midpoint probe (`|ap_tsc - (bsp_before + bsp_after)/2|`), recorded separately per suite in `results.json`. `CAP-B3` subtracts guest `clock_ns()` timestamps captured on the faulting sibling vCPU (`g_b3_pf_start_ns`) and on the BSP, so `cap_b3_max_skew_us` is reported explicitly alongside `CAP-B3`. Summary percentiles use symmetric floor indexing `idx = (n - 1) * num / den`.
- **Equal-work baseline rule**: Per [`docs/ALIEN-OS-CAPSTONE-DESIGN.md`](../../../docs/ALIEN-OS-CAPSTONE-DESIGN.md) Section 6.3, only measured AlienOS Capstone absolute latencies and cycle counts are reported here, with zero fabricated targets and zero speculative Linux ratios.
- **Measured host environment**:
  - **CPU & virtualization**: AMD EPYC-Genoa Processor (`192` logical CPUs, `x86-64`, nested `hypervisor_guest = true`, `tsc_known_freq = true`, `tsc_scale = true`, `constant_tsc = false`, `invariant_tsc = false`, live guest `tsc_khz = 1,547,672`).
  - **Kernel & pinning**: Linux `6.16.1`, 4 vCPUs pinned to CPUs `168,187,27,70`.
  - **Backing fsync medium & determinism**: `fsync_medium = tmpfs` (`/dev/shm`), `tpm_seed_deterministic = true`, `pq_mode = CAPSTONE_PQ_STAGE1=0`.
  - **Per-suite `CAP_TSC_SKEW` (`max_vcpu_tsc_skew_us`)**: `cap_b1_b2_max_skew_us = 2,165 us`, `cap_b3_max_skew_us = 6,782 us`, `cap_b4_s6_max_skew_us = 1,624 us`, `cap_b4_s0_max_skew_us = 118 us` (overall max `6,782 us`; host preemption during the boot midpoint probe on a loaded host widens the upper bound).
  - **Host loadavg & noise disclosure**: `220.14 218.21 228.96` before run, `216.26 213.56 225.23` after run (`quiet_window = false`, executed with `--allow-noisy --require-kvm`; `noisy_preemption_aborts = 1`, specifically `cap_b4_s0_timed = 1` and `0` across all other stages, out of `95` total 4-vCPU boots: `1` golden `S6` provisioning + `90` warmup/timed boots + `3` validation boots + `1` retried `tlb_wait` timeout, plus `1` single-vCPU `tsc_khz` probe boot; zero valid timed samples dropped).

## Measured Results (15 Timed Iterations, 3 Warmup)

- **`CAP-B1` (V1 Cold Boot to First Accepted App+Overlay Frame, release `unified.elf`, `cap_b1_b2_max_skew_us = 2,165 us`)**:
  - **Wall-clock cold boot (host `CLOCK_MONOTONIC`, `main()` exec to first dual-band `RESOURCE_FLUSH`)**: `145.65 ms` median (IQR `131.76..152.72 ms`, p95 `182.90 ms`, min `123.94 ms`, max `187.41 ms`).
  - **Guest Boot Stage 1 verify (`AOSC` + `AOSSLOT1` + Ed25519 + `AOSU1` + `AOSB1` + `vdev_reset`)**: `27.08 ms` median (IQR `24.99..27.20 ms`, p95 `29.72 ms`, min `21.73 ms`, max `30.61 ms`).
  - **Guest domain spawn (`init`, `blk_drv`, `nic_drv`, `files`, `display`, `alien-pic`)**: `21.07 ms` median (IQR `18.60..22.40 ms`, p95 `30.56 ms`, min `16.69 ms`, max `33.27 ms`).
  - **Guest first dual-band flush (`0..167` client + `168..199` trusted overlay)**: `50.25 ms` median (IQR `45.49..54.68 ms`, p95 `58.13 ms`, min `40.00 ms`, max `61.77 ms`).
- **`CAP-B2` (V1 End-to-End Signed App Vertical Slice, single-clock guest `clock_ns()`, release `unified.elf`, `--tab-delay-ms 0 --input-delay-ms 450`)**:
  - **Total vertical slice (`start_ns` to `end_ns`)**: `467.24 ms` median (IQR `463.05..470.87 ms`, p95 `479.13 ms`, min `461.72 ms`, max `480.08 ms`; includes the single `450 ms` scripted confirmation delay enforcing Root 11 `>= 400 ms` quiet interval).
  - **Observed protected exposure (`confirm_ns - overlay_ns`, Root 11 `>= 400 ms`)**: `450.25 ms` median (IQR `450.21..450.27 ms` / `57 us`, p95 `451.41 ms`, min `450.19 ms`, max `452.08 ms`).
  - **Elapsed excluding protected exposure (`total - observed_exposure`)**: `16.73 ms` median (IQR `12.79..19.46 ms`, p95 `28.86 ms`, min `11.46 ms`, max `29.84 ms`; pure end-to-end OS execution covering GPU compositing, gesture token, `Cap32` mint, connected LAN UDP export, and AlienFS `export.log` TWO-PHASE `fdatasync`).
- **`CAP-B3` (4-vCPU Real `#PF` Crash-Reclaim-Respawn Recovery Latency, guest `clock_ns()`, `unified_test.elf`, `cap_b3_max_skew_us = 6,782 us`)**:
  - **Hardware `#PF` (`pf_vec=14`) -> Cut-1/Cut-2 quiescence (`tlb_shoot`/`tlb_wait` + direct-PT `as_destroy_capstone` + `fpu_scrub`) -> zero-double-copy `init` respawn (`g2 > g1`) -> first healthy IPC reply**: `4.83 ms` median (IQR `4.68..5.11 ms`, p95 `13.91 ms`, min `4.52 ms`, max `24.02 ms`; note: subtracts sibling vCPU `g_b3_pf_start_ns` from BSP `clock_ns()`, with `cap_b3_max_skew_us = 6,782 us` measured across the 15 timed boots on this loaded host).
- **`CAP-B4` (V2.1 `CAPSTONE-KVM-V21`: End-to-End Feature Cost vs V1, release `unified.elf`, `CAPSTONE_PQ_STAGE1=0`, `fsync_medium = tmpfs`)**:
  - **Steady-state `S6` cold reboot (provisioned vTPM unseal + PCR 12/13 close + encrypted `export.log` replay + `export2.log` `AOSKBLK1` CoW commit; `cap_b4_s6_max_skew_us = 1,624 us`)**:
    - **Wall-clock cold boot**: `176.02 ms` median (IQR `147.01..195.84 ms`, p95 `247.75 ms`, min `139.38 ms`, max `380.41 ms`).
    - **Guest Stage-1 verify + vTPM `S6` unseal**: `48.86 ms` median (IQR `45.30..50.85 ms`, p95 `56.97 ms`, min `43.62 ms`, max `61.12 ms`).
    - **Guest domain spawn + `files` `TPM_H_FRESH` reconcile**: `28.16 ms` median (IQR `24.65..30.97 ms`, p95 `41.10 ms`, min `21.59 ms`, max `49.50 ms`).
    - **Guest first dual-band flush**: `78.75 ms` median (IQR `76.12..85.97 ms`, p95 `97.65 ms`, min `69.80 ms`, max `101.34 ms`).
    - **Slice elapsed excl. exposure**: `23.99 ms` median (IQR `20.03..32.11 ms`, p95 `69.15 ms`, min `15.71 ms`, max `73.77 ms`; `+7.26 ms` end-to-end feature cost over V1 `16.73 ms` for full `AOSKBLK1` encryption + durable `TPM_H_FRESH` CoW persistence; total slice `474.24 ms` median including `450.24 ms` exposure).
  - **First-boot `S0->S6` provisioning + Region-3 genesis (fresh vTPM + blank Region-3 disk; `cap_b4_s0_max_skew_us = 118 us`)**:
    - **Wall-clock cold boot**: `261.54 ms` median (IQR `217.84..272.78 ms`, p95 `333.88 ms`, min `177.31 ms`, max `408.21 ms`).
    - **Guest Stage-1 verify + `S0->S6` provisioning**: `76.62 ms` median (IQR `68.40..83.33 ms`, p95 `133.49 ms`, min `63.25 ms`, max `133.98 ms`).
    - **Guest domain spawn + `KS_OP_AOSK_GENESIS`**: `60.76 ms` median (IQR `55.02..64.22 ms`, p95 `88.54 ms`, min `45.00 ms`, max `116.11 ms`).
    - **Guest first dual-band flush**: `144.59 ms` median (IQR `130.39..165.29 ms`, p95 `196.97 ms`, min `114.18 ms`, max `223.89 ms`).
    - **Slice elapsed excl. exposure**: `29.55 ms` median (IQR `22.42..40.64 ms`, p95 `56.88 ms`, min `19.09 ms`, max `64.81 ms`; total slice `482.18 ms` median including `450.26 ms` exposure).
- **`CAP-B4` (V2.1 In-Kernel Ring-0 Leaf Costs, `unified_test.elf --capstone-test v21_w2_105`, 15x15 serialized `lfence; rdtsc; lfence` ops, `tsc_khz = 1,547,672`)**:
  - **`in-kernel kkeystore_syscall COUNTER_READ` (bypasses Ring-3 `SYSCALL`/copyout)**: `308 cycles` median (`199 ns`; IQR `295..321 cyc` / `191..207 ns`, p95 `471 cyc` / `304 ns`, min `281 cyc` / `182 ns`, max `487 cyc` / `315 ns`).
  - **`in-kernel aosk_seal_sector` (`4,032 B` payload -> `4,096 B` `AOSKBLK1` sector, bitsliced constant-time AES-256-GCM-SIV)**: `164,961 cycles` median (`107 us`; IQR `153,170..169,358 cyc` / `99..109 us`, p95 `225,165 cyc` / `145 us`, min `150,331 cyc` / `97 us`, max `229,698 cyc` / `148 us`).
  - **`in-kernel TPM_H_FRESH 112 B NV commit` (full CRB MMIO + persistent host `fsync` + `rename` + `dirsync` on `tmpfs`)**: `3,120,134 cycles` median (`2.02 ms`; IQR `2,555,642..3,833,877 cyc` / `1.65..2.48 ms`, p95 `4,191,778 cyc` / `2.71 ms`, min `2,260,706 cyc` / `1.46 ms`, max `4,771,201 cyc` / `3.08 ms`).
