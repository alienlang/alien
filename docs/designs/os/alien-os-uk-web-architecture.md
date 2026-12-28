# AlienOS KVM Web Unikernel & AArch64 Architecture Summary (Waves 1-7)

Status: shipped Wave 7 (7A+7B+7C+7D) architecture summary consolidating `bench/alien_os/uk_web/`. For the original
hosted-target specification see [`alien-os-target.md`](alien-os-target.md); for live benchmark
numbers and reproduction commands see
[`bench/alien_os/uk_web/README.md`](../../../bench/alien_os/uk_web/README.md); for the W4
multi-core analysis and SPSC render-worker pool see
[`alien-os-uk-web-w4-multicore.md`](alien-os-uk-web-w4-multicore.md); for the dual-tier
EL1/EL0 AArch64 capstone design see
[`alien-os-unified-a64-design.md`](alien-os-unified-a64-design.md).

## 1. Hosted Guest Architecture (`x86-64-alienos` & `aarch64-alienos`)

- **Two-object zero-C guest split:** `uk_alienweb.elf` (`719,320 B`) contains `0` C and `0`
  hand-written assembly. Pure-Alien [`uk_elf_link.aln`](../../../bench/alien_os/uk_web/uk_elf_link.aln)
  statically links two compiler-emitted ELF64 objects into 3 disjoint 4 KiB-aligned W^X `PT_LOAD`
  segments (`R E` `.text` at `0x400000`, `R` `.rodata` at `0x700000`, `RW` `.data/.bss` at
  `0x800000`, unmapped Page 0, and per-vCPU 4 KiB stack guard pages):
  - `uk_os.o` (`--target x86-64-none --allow-priv-isa -O2 --verify-ir`, `--strict-unpriv` MIR
    verified): freestanding Ring-0 Typed Alien-S kernel (`uk_guest_{layout,pal,virtio,l3,tcp,os}.aln`)
    implementing the 13-function `alienos_pal_*` C-ABI, VirtIO-net split queues, AlienNet TCP/IP
    with 64-byte per-connection TX header/checksum templates, and lockless guest-RAM SPSC rings
    with zero HTTP or application code.
  - `uk_alienweb.o` (`--target x86-64-alienos --lib --strict-types -O2 --verify-ir`): ordinary
    GC-managed Alien code importing transport-agnostic
    [`lib/web/h1.aln`](../../../lib/web/h1.aln), [`lib/web/router.aln`](../../../lib/web/router.aln),
    [`lib/web/html.aln`](../../../lib/web/html.aln),
    [`lib/web/html_escape.aln`](../../../lib/web/html_escape.aln), and the shared pure handlers in
    [`bench/web/bench_web_handlers.aln`](../../../bench/web/bench_web_handlers.aln).
- **Zero host-OS leakage:** hosted AlienOS objects emit zero `syscall`/`svc`, zero `%gs:`/`TPIDR_EL0`
  TLS (TC pinned in `r15` on x86-64 and `x28` on AArch64), zero `libc`/`pthread` imports, and runtime
  imports restricted to the 13 `alienos_pal_*` symbols plus explicit `extern-c` `aos_*` kernel leaves.
- **PAL allocator, DRBG, GC, & 2-crossing fused hot loop:**
  - Per-vCPU `64 MiB` lossless `O(log P)` segment-tree bitmap heap shards keep a monotonic fresh
    high-water page so only recycled pages are zeroed (`pal_zero_pages` checks bounds once per range,
    emitting zero per-store bounds checks); `512 KiB` L2-resident guest nursery plus a 2-slot old-gen
    ping-pong ring curb major-GC churn (live 5-round Wave 7 `results.json` on the `719,320 B` ELF,
    `uk_vmm` `96,256 B`, host loadavg `101.30 -> 102.02` (~50% host load), THP `madvise`, median `0`
    drops/retx, max `0` `tx_full`, `0` checksum mismatches across all 40 arms on W1/W8a and all 39
    non-Go arms on W4 with `go-4` W4 self-consistent on `&#34;` escaping: recycled pages zeroed
    dropped from `265,368 -> 38,040 KiB` W1 and `234,648 -> 7,320 KiB` W4, with 1-core peak RSS
    `9.63 MiB` W1 and `9.02 MiB` W4). Balanced Wave 7 vs prior Wave 5B+6
    ([`51d0617508`](https://github.com/alienlang/alien/commit/51d0617508751b712957cf9080b16ed41d43ac20))
    sweep notes:
    8-core W4 jumped to `272,210 req/s` (`aw-5v3q-spsc-8c`, `+48.4%` vs prior `183,410`; `1.12x`
    Linux `alienweb-8` `244,094`), and 8-core W1 reached `909,224 req/s` (`aw-2v6q-poll-8c`, `+27.0%`
    vs prior best 8c arm `aw-4v-poll-8c` `715,829`, `+56.7%` vs prior noisy `aw-2v6q-poll-8c`
    `580,186`; `1.01x` `alienweb-8` `896,270`). In this sweep, which ran at higher host load (`101.30
    -> 102.02` vs `75.80 -> 56.36`), 9 of 12 workload/core budgets had lower absolute median RPS
    (`-1.1%` to `-14.6%`): most rivals also fell, though AlienOS fell more than its rivals on 2-core
    W1 (`-13.7%` vs `-9.8%` to `+1.1%`, shifting 2c W1 to Active WIP at `311,039` vs
    `alienweb-veth-2` `314,474`, `0.99x`) and on 2-core and 4-core W8a (`-13.3%` and `-14.6%`), so
    observed regressions cannot be attributed solely to the code changes. The 8c W4, 8c W1, and 1c W4
    leads over Linux `alienweb` have overlapping IQRs, and multi-vCPU poll THP bulk prefault trades
    higher peak RSS and multi-vCPU cold-start latency (`aw-4v-poll-8c` W1 RSS `22.31 -> 34.76 MiB`;
    `aw-2v6q-poll-8c` W1 `first200_ms` `7.59 -> 14.68 ms`, `prefault` `1.37 -> 5.64 ms`).
  - `alienos_pal_getrandom` runs a per-vCPU RFC 8439 ChaCha20 fast-key-erasure DRBG seeded by host
    `getrandom(2)` in `PAL_META` before `KVM_RUN`.
  - Keep-alive request handling takes 2 fused `aos_*` crossings (`aos_tcp_tx_claim_cur` +
    `aos_tcp_step_done_any`) with 3-span zero-concat TX (`tx-write3-cur` + `web-h1-conn-step-mv3`),
    round-robin multi-device fairness with top-of-poll periodic TCP timers in `aos_net_poll_any`,
    rotating ready-cursor `K-H-RDYCUR` in `rdy_pop_view`, bounded `<= 64`-view chaining per outer
    scheduler turn, `K-H-RDY` non-sleep in `vnet_rings_pending`/`aos_idle_halt`, and SPSC inflight
    halt suppression so clock refresh, timeouts, credit waiters, higher CIDs, quiet sibling timers,
    and helper completions never starve.
- **SafeHtml 8-byte `u64` SWAR streaming (`html-special-mask64`) & Wave 7C-2 `IdTablePlan`:**
  `html-render-id-table-safe`, `html-compile-id-table-plan`, `html-render-id-table-plan-safe`, and
  `lib/web/html_escape.aln` combine an exact 8-byte `u64` SWAR special-byte mask
  (`html-special-mask64`, single-instruction logical immediates on AArch64 with fail-closed non-zero
  fallback), a 200-byte read-only `DIGITS2` LUT with decimal-width-partitioned 5-arg zero-spill
  2-row-unrolled primary loops and 6-arg chunked mixed-stride loops, isolated zero-copy FBIP
  `sb-freeze-id-table` (`rt_fbip_strbuf_to_str`), one-time primary/alternate URL classification
  (`O(URL + rows)`), a cumulative `16 MiB` streaming cap, and opaque effect-sealed `IdTablePlan` plus
  unforgeable tag-checked `SafeDigits`/`SafeUrlPrefix` tokens.

## 2. Pure-`.aln` VMM Boundary & VirtIO Data-Plane Invariants

- **Hosted Alien boundary (at most `105` lines) + `--strict-unpriv` Alien-S functions:**
  [`uk_vmm_entry.aln`](../../../bench/alien_os/uk_web/uk_vmm_entry.aln) runs the step leaves of
  [`uk_vmm_main.aln`](../../../bench/alien_os/uk_web/uk_vmm_main.aln) and performs their requests:
  `pthread_create`, `sigaction`, CPUID, and slices over mapped memory. Those are the only operations
  a hosted Typed Alien-S leaf cannot express yet. The signal handler is a leaf. Main reports a thread that
  never runs its first step within 10 seconds and restores the TAP link. The runner parses options and plans queues before the
  VMM starts, so `boot_us` and `first200_ms` of captures taken since then exclude that work. The step leaves own boot order, thread roles,
  shutdown, and error exits. Linux system calls live in
  [`uk_vmm_sys.aln`](../../../bench/alien_os/uk_web/uk_vmm_sys.aln), and the test suite pins their
  structure layouts and constants with `_Static_assert`. All pure VMM logic lives in [`uk_vmm_leaves.aln`](../../../bench/alien_os/uk_web/uk_vmm_leaves.aln):
  guest memory layout (rejecting flat `nqueues < ncpu` while
  supporting ELF SPSC worker layouts), linear-time ELF64 validation (the full-read fallback copies
  `PT_LOAD` bytes from the already-validated image buffer so post-validation file swaps cannot reach
  guest RAM), 4-level W^X page tables, `vmm_plan_vhost_prepare`/`vmm_plan_vhost_start` ioctl plans,
  `vmm_vcpu_boot`, `PAL_META` and boot-block builders, VirtIO-MMIO routing, contiguous per-vCPU
  prefault planning/retry state machine, rtnetlink packing/parsing, index-addressed TAP altname
  locking (`uk_vmm.if<ifindex>` plus `IFLA_TUN_NUM_QUEUES == 0` and
  `IFLA_TUN_NUM_DISABLED_QUEUES == 0`), and `UK_STATS`/`UK_CAL`/`UK_MEM`/`UK_HEAP`/`UK_SPSC_STATS`/
  `UK_READY`/`UK_BOOT` formatting (`-1.0` overflow sentinel on wrapping ns phases; `0.0` guest boot
  phases for zero-queue SPSC helpers without reading queue 0; multi-queue `K-T-VNET` max across all
  owned queues; direct pre-`KVM_RUN` guest TSC `first_kvm_run_to_entry_us`).
- **Always-on async TAP bring-up & `link_lock`/`restore_link` safety:** the TAP role always
  runs asynchronously overlapping kernel validation and VM creation (returning `77` on missing
  `/dev/kvm` before starting the TAP role). Under `link_lock`, the held-link flag that `vmm_x_exit` checks
  is armed only when `uk_vmm` itself brings an originally-`IFF_UP` multi-queue TAP down during
  attach, so rejected kernels restore an originally-UP link without ever mutating an initially-DOWN
  link to UP; final activation runs in `vmm_x_vhost` once all queues are live.
- **BCFG v1 batched bring-up:** when offered via `K-BC-OFFER`, `vnet_init_batch` writes negotiated
  driver features and RX/TX split-queue layouts into `bp[3584..3680)` and commits them with one write
  of BCFG magic (`1195787074`) to vendor register `0xf0`. `vmm_mmio_batch` replays the standard
  VirtIO-MMIO register sequence through `vmm_mmio_write` and mirrors MAC and final status (`15`),
  replacing `47` boot MMIO exits with `1` exit (falling back to `vnet_init` if unoffered).
- **2-descriptor zero-copy TSO TX quarantine:** for multi-MSS TSO frames, `tx_head_zc` chains a
  header descriptor (`VIRTQ_DESC_F_NEXT`) to a second free descriptor pointing straight into the
  connection's circular TX ring (no staging copy; `<= 1` MSS frames stay single-descriptor). Each
  connection maintains `K-CF-ZCINFL` in `O(1)` per `zc_done` completion: `zc_busy` back-pressures TX
  ring writers while any ZC frame is in flight (even after an early ACK or ring wrap, arming
  `K-FL-ZCWAIT` / `K-H-ZCWAIT` so TX completion notifications stay active), and `conn_free` quarantines
  any closed slot with `K-CF-ZCINFL > 0` (`K-H-ZCNPEND`) until its final completion releases it.
- **Host-matched `XCR0` and `TSC_AUX`:** with `--simd max`, `vmm_cpuid_scan` requests the `XCR0` components that KVM
  advertises among SSE, AVX, AVX-512 (all three parts or none) and PKRU. When the host enables nothing else (AMX, for
  example), guest and host `XCR0` match and KVM skips the `XSETBV` on each guest entry and exit. KVM still swaps `PKRU`
  itself whenever the guest and host values differ. For a pinned vCPU, `vmm_sys_match_tsc_aux` also tries to set
  `IA32_TSC_AUX` to the host CPU's value, which saves two `WRMSR` per userspace exit. That step is best-effort: a failure
  is ignored, for example when KVM or the host does not expose the MSR. Under nested virtualization each skipped `XSETBV`
  or `WRMSR` would have been a trap to the outer hypervisor.
- **Link MTU:** the VMM reads the TAP's `IFLA_MTU` and stores it in `K-BP-LMTU` before `DRIVER_OK` completes. The guest
  sends a payload longer than the MSS as one unsegmented frame only within `min(peer MSS, link MTU - 40)`, and only when
  it ends the response (`tcp_one_frame`). Such frames count in `jumbo_tx`, GSO segments in `tso_segs`.
  - **Smaller MTU further along the path:** the guest does not process ICMP "fragmentation needed". Instead, the first
    retransmission timeout lowers the connection's unsegmented limit to its MSS (at most 1460), so a 1500-byte hop behind
    a jumbo TAP costs a connection one timeout.
  - **Minimum:** Linux allows TAP MTUs from 68, but the guest's smallest MSS is 88, so `uk_vmm` refuses a TAP MTU below
    128 with an error before the guest can send. The guest itself treats a reported MTU below 128 as 1500.
- **Unconditional RX kick invariant:** `ring_flush` publishes reposted RX buffers and kicks
  `K-M-NOTIFY 0` whenever `VIRTQ_USED_F_NO_NOTIFY` (used-ring flag bit 0) is clear, regardless of
  batch size (only shared-core `K-H-KICKMODE 1` defers kicks to the imminent `HLT` exit). This
  prevents RX-ring starvation after bursts such as UDP floods.

## 3. Fail-Closed Multi-vCPU TSC Interval-Skew Calibration

- **Monotonic-raw bracketing (`vmm_tsc_bracket`):** each vCPU reads `MSR_IA32_TSC` bracketed by host
  `CLOCK_MONOTONIC_RAW` (`m0, m1`, immune to NTP slew), retrying brackets wider than `20 us` (up to
  `64` tries) and keeping the narrowest bracket satisfying `0 < m0 <= m1` and `m1 - m0 < 199,999 ns`
  (guaranteeing half-width `h < 100 us` and ruling out signed wrap). Persistent stalls keep no sample
  (`c = 0`) and fail closed. vCPU 0 records its wall clock only from a valid `CLOCK_REALTIME` bracket;
  a subsequent narrower retry without one carries wall time forward only when the midpoint delta lies
  in `[0, 1 s]` and otherwise clears it so a fresh TSC is never paired with a stale wall clock.
- **Rate-bounded interval arithmetic (`vmm_tsc_bound`, `vmm_tsc_check`):** `vmm_tsc_check` requires a
  slice of whole `32`-byte records (`khz`, `tsc`, midpoint `c`, half-width `h`), identical `khz` in
  `(0, 10^8]`, and pairwise separation `max(c) - min(c) <= 20 ms` (as well as `|c_v - c_0| <= 20 ms`).
  Each record's offset interval against vCPU 0 is widened by
  `e = ceil(h * khz / 10^6) + 2 + r` cycles (`+2` for product truncation and integer TSC read), where
  `r = ceil((|dm| + h) * khz / 5e8) + ceil((|dm| + h) / 10^6)` bounds a `2,000 ppm` rate error plus
  `< 1 kHz` `KVM_GET_TSC_KHZ` truncation (`(|dm| + h) * khz <= 2.01e15`, overflow-free).
- **Exact pass vs proven-skew verdicts (`O(n)`):** with true rate in
  `[khz_lo, khz_hi] = khz -+ (ceil(khz / 500) + 1)`, `vmm_tsc_check` returns `0` (pass) only when
  every pair's largest possible skew is strictly `< floor(khz_lo / 10)` cycles (`< 100 us` at every
  permitted rate), `-2` (proven skew) when some pair's smallest possible skew is
  `>= ceil(khz_hi / 10)` cycles (`>= 100 us` at every permitted rate), and `-3` (inconclusive, fail
  closed) otherwise. Verified by `w5/vmm-leaves-unit` in
  [`tests/os/run_os_uk_web_test.aln`](../../../tests/os/run_os_uk_web_test.aln).

## 4. Cold-Start Anatomy

- **Strict 1-core cold-from-zero (`first200_ms`, live 5-round Wave 7 `results.json` on the
  `719,320 B` ELF, `uk_vmm` `96,256 B`, host loadavg `101.30 -> 102.02`, THP `madvise`):**
  `aw-1v-halt-1c` reaches its first complete HTTP 200 in `9.36 ms` (W1, up from `5.51 ms` in the
  quieter prior sweep; VMM `UK_READY` `6.89 ms`; `2.26x` faster than `--prefault 0` at `21.17 ms`),
  `9.34 ms` on W8a (`5.59x` faster than `--prefault 0` at `52.20 ms`; note `first200_ms` is the
  median of 5 independent cold boots, one per round, spread not recorded, sensitive to host load,
  measuring `1.59x` in the quieter prior run), and `8.23 ms` on W4, vs `64.99 ms` for Linux
  `alienweb-1` (`6.94x` faster) and `6.45 ms` for 4-core `go-4`. Separately reported parked-VM
  `warm_wake_ms` (idle in `HLT` for `100 ms`) is `0.77 ms` (`[0.74..1.23]`).
- **Nested-KVM kernel floor (Wave 7 `results.json` on the `719,320 B` ELF):** W1 median VMM
  `UK_READY` (`6.89 ms`) is dominated by host KVM setup: cumulative timestamps from VMM `main` reach
  `3.80 ms` at memory-slot registration complete (vCPU creation precedes memory-slot registration)
  and `3.88 ms` at vCPU boot-register setup complete (`KVM_SET_REGS`, `+0.08 ms` delta; `56.3%` of
  `6.89 ms`), plus `0.53 ms` parallel `prefault`. All four guest-side boot phase medians before
  `aos-ready` sum to `0.74 ms`: `uk_main` prologue `0.07 ms`, BCFG virtio-net `0.24 ms`, ARP/net
  barrier `0.13 ms`, and `guest_app_init` (`uk_boot_guest_app_init_ms`, router + W4 plan; KV skipped
  on W1) `0.30 ms`.
- **Cold-start engineering levers:**
  - **Parallel per-vCPU boot prefault (`vmm_build_prefault_list`):** zero-preserving
    `MADV_POPULATE_WRITE` (skipping loader-written `p_filesz` pages) + checked
    `KVM_PRE_FAULT_MEMORY` retry loop run in parallel across vCPU threads over disjoint owned ranges
    (page tables, active `PAL_META`, stack tops, `PT_LOAD`, contiguous owned queue blocks, SPSC
    slabs, and per-vCPU heaps), with `prefault_us` measured across the parallel completion barrier.
    Halt mode (`is_halt == 1`) and 1-vCPU poll (`ncpu == 1`) keep the minimal P4 split heap working
    set (`< 2 MiB`) with post-prefault `MADV_HUGEPAGE` THP and `vmm_lazy_bounds` backfilling the
    remaining heap tail in `64 KiB` chunks during idle gaps (via `halt_wait` in halt mode and vendor
    MMIO `0xf4` / `vmm_poll_backfill` in 1-vCPU poll, falling back to the guest's own EPT warmer
    when `KVM_PRE_FAULT_MEMORY` is unavailable). Multi-vCPU poll (`is_halt == 0 && ncpu >= 2`)
    enables `MADV_HUGEPAGE` on `[q_gpa, mem_size)` before boot prefault and prefaults one 2 MiB THP
    span + `24 KiB` ZC metadata per owned queue and `6 MiB` (`3 x 2 MiB` THP pages) per vCPU heap in
    parallel (covering both I/O vCPUs and SPSC helpers), pre-completing `vmm_lazy_bounds`
    (`start == end`, one initial `0xf4` probe replying `done=2`, zero steady-state bulk backfill
    exits).
  - **Async TAP bring-up:** the TAP role (`vmm_x_tap_open`, `vmm_x_tap_finish`) and per-queue
    `vmm_x_prepare` threads run asynchronously across all topologies, overlapping kernel validation,
    vCPU setup, and boot prefault.
  - **Mode-gated zero-copy KV init:** router setup and `build-kv-table-pure` (run only when
    `K-BP-APPMODE == 1`, so W1/W4 pay `0` KV init) complete before `aos-ready` (reported as
    `guest_app_init_us` in `UK_BOOT`, while `guest_net_us` in both `UK_READY` and `UK_BOOT` ends at
    the pre-app barrier timestamp `K-T-BAR`). `build-kv-table-pure` writes 1..5-digit slots via
    direct LE carry-counter stores (plus a zero-alloc scalar writer above 99,999, valid for
    `0 <= n <= 2,097,152`) into a single pre-zeroed `!u8-vec` and freezes it in-place via
    zero-copy FBIP `bytes-from-tvec` (byte-identical 320,000-byte table at `n = 10,000`).

## 5. Live `aarch64-alienos` AlienWeb & Full AArch64 KVM Bring-Up Checklist

- **Shipped live AArch64 parity (`tests/os/run_os_a64_alienweb_test.aln --require-live-a64`):**
  compiles [`uk_a64_http.aln`](../../../bench/alien_os/uk_web/uk_a64_http.aln) + shared
  `lib/web/h1.aln` + `bench/web/bench_web_handlers.aln` with `--target aarch64-alienos --lib
  --gc-size 65536 -O2 --strict-types --verify-ir`, links with freestanding Typed Alien-S
  [`uk_a64_pal.aln`](../../../bench/alien_os/uk_web/uk_a64_pal.aln) (`--target aarch64-none`) and the
  isolated 2-syscall Linux-user launcher
  [`uk_a64_linux_entry.aln`](../../../bench/alien_os/uk_web/uk_a64_linux_entry.aln) via
  `uk_elf_link.aln` into a `433,416 B` static AArch64 ELF.
  - Audited invariants: `0` `svc` and `0` `tpidr_el0` across HTTP+PAL objects (`2` exact `svc #0`
    instructions in the launcher only), `0` unresolved symbols, bit-for-bit SHA-256 wire parity vs
    native x86-64 for W1 (`209 B`), W8a (`169 B`), and W4 (`14,070 B`) under `qemu-aarch64`, live GC
    and PAL page recycling (`nursery=65536`: `minor=76`, `major=10`, `mmap=12`, `munmap=20`,
    `recycled_pages_zeroed=864`), and uncaught Alien error mapping to process exit `1`.
  - Full `uk_alienweb.aln` also compiles cleanly for `aarch64-alienos` (`687,760 B` object, `.text`
    `450,396 B`, `-25.3%` vs `x86-64-alienos` `.text` `603,029 B` / `797,552 B` object, `0`
    `svc`/`tpidr_el0`, 32B/iter NEON in `rt_w1x_html_special_sse`).
- **EL1 / GICv3 / VirtIO-MMIO bring-up checklist for full AArch64 KVM (`uk_web` Wave 7):**
  - **Guest arch primitives (`uk_os_a64.o`):** replace x86-64-only primitives in
    `uk_guest_{pal,os,tcp,virtio}.aln` (`x64-rdtsc` -> `CNTVCT_EL0`/`CNTFRQ_EL0`, `x64-out32!`/
    `x64-out8!` -> VMM event/console MMIO page, `x64-hlt` -> `WFI`, `x64-rdseed`/`rdrand` -> optional
    `RNDR` or VMM-seeded ChaCha20 DRBG) and port the sharded `O(log P)` bitmap PAL in `uk_guest_pal.aln`
    (replacing fixture-only `uk_a64_pal.aln`).
  - **EL1 boot, W^X MMU, & NEON enablement:** add an EL1 prologue + `VBAR_EL1` vector table (synchronous
    traps, IRQs, stack-guard `uk_fatal_ret`), configure `MAIR_EL1` (Normal WB-WA RAM, `Device-nGnRnE`
    for VirtIO-MMIO/GIC/event MMIO), `TCR_EL1` (4 KiB granule, 48-bit VA), 4 KiB W^X L0-L3 tables
    matching `uk_elf_link.aln`'s 3 `PT_LOAD` segments + guard pages, enable `SCTLR_EL1.M|C|I`, and set
    `CPACR_EL1.FPEN = 0b11` so `aarch64-alienos` NEON executes at EL1 without trapping.
  - **GICv3 interrupt wakeups:** instantiate KVM in-kernel GICv3 (`KVM_DEV_TYPE_ARM_VGIC_V3`,
    `GICD`/`GICR` GPAs, per-queue SPIs bound to `vhost-net` `call` eventfds via `KVM_IRQFD`) and add
    EL1 `ICC_SRE_EL1`/`ICC_PMR_EL1`/`ICC_IGRPEN1_EL1`/`ICC_IAR1_EL1`/`ICC_EOIR1_EL1` handling for
    `WFI` halt wakeups.
  - **VirtIO-MMIO & AArch64 VMM backend:** extend `uk_vmm_leaves.aln` ELF64 validation and page-table
    builders for `EM_AARCH64` (`183`); add `KVM_ARM_PREFERRED_TARGET` + `KVM_ARM_VCPU_INIT` (PSCI for
    secondary vCPUs), `KVM_SET_ONE_REG` register setup, MMIO-only `KVM_IOEVENTFD` `QueueNotify`
    routing, `CNTVCT_EL0`/`CNTFRQ_EL0` calibration, and `DMB ISH`/`DSB OSH` barriers around VirtIO
    split-queue ring updates.
