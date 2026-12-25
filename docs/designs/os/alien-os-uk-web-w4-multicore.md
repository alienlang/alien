# AlienWeb-on-AlienOS W4 multi-core scaling analysis (Wave 5 Lane 7)

Status: Wave 5 Lane 7 analysis. Wave 6 implements a pure-Alien guest-RAM SPSC render-worker pool that lifts the
exit-free half-budget limit described below; see
[Implemented: pure-Alien guest-RAM SPSC render workers](#implemented-pure-alien-guest-ram-spsc-render-workers).

In Wave 4, [`bench/alien_os/uk_web/`](../../../bench/alien_os/uk_web/README.md) AlienWeb-on-AlienOS beat Linux
`alienweb` on W4 (14 KiB SSR HTML, 32 keep-alive connections) at 1 and 2 reserved cores but trailed it at 4 and 8,
analyzed here in Wave 5 Lane 7 on the nested-KVM development host (`AMD EPYC-Genoa`, Linux 6.16.1 L1, CPUs 96-127,
server cores on even CPUs 96..110, load generator on even CPUs 112..126). All Lane 7 numbers below are medians of
interleaved rounds on a shared, heavily loaded host (load average 30 to 250), so absolute rates sit well below the
measured README tables; ratios are taken within a round.

## Root cause: connections per vCPU, not core count

W4 runs only 32 connections (W1 and W8a run 64). Each vCPU owns a fixed TAP queue and the eBPF `rr` steering spreads
connections evenly, so a vCPU serves 32, 16, 8 and 4 connections at 1, 2, 4 and 8 vCPUs.

- With 16 to 32 connections per vCPU the vCPU never runs dry: 0.04 to 0.12 guest `HLT`s per request, 15 to 50 RX frames
  per batch, and AlienOS's shorter request path wins (1c 1.08x, 2c 1.21x of Linux in the same rounds).
- With 4 to 8 connections per vCPU the vCPU idles between requests: 0.25 (4 vCPUs) to 0.52 (8 vCPUs) `HLT` idle cycles
  per request. In nested KVM every idle-to-busy transition is an L2 `HLT` exit to the VMM, a `poll()` sleep, the
  co-located vhost worker, an eventfd wake and a `KVM_RUN` re-entry.
- The guest-measured round trip of an exit is 13,400 TSC cycles in-kernel (`kexit`, 11.2 us at 1,198,200 kHz) and 18,900
  cycles through userspace (`uexit`, 15.8 us), so an idle cycle costs about 30 us of CPU and 22 to 32 us of latency:
  single-connection W4 p50 is 74 us for halt arms, 41 to 54 us for exit-free poll arms and 52 us for Linux loopback and
  veth.
- Fixed per-vCPU concurrency isolates the cause. With 4 connections per core, halt-mode AlienOS trails Linux at any core
  count, including one core: 1v at 4 connections 0.59x, 2v at 8 0.61x, 4v at 16 0.65x, 8v at 32 0.51x. Server CPU per
  request at one vCPU rises from 35.0 us (32 connections) to 65.4 us (4 connections), while Linux only goes from 35.6 us
  to 40.2 us.
- On top of the idle cost, 8 vCPUs pay an extra, still unattributed multi-vCPU penalty at equal per-vCPU concurrency:
  78.5 us per request at 4v/16 connections versus 122.7 us at 8v/32 connections (Linux 41.9 versus 43.5 us).

## Why exit-free poll layouts do not close the gap

Poll vCPUs never exit, but each vhost-net queue is served by its own vhost worker thread, and a worker only busy-polls
without starving others when it owns a core. Exit-free layouts therefore give at most half of the budget to rendering:
2 render vCPUs at 4c and 4 at 8c.

- W4 rendering is about 15 to 18 us per request in the guest. At 128 connections `aw-4v-poll-8c` stays near 150 to 180k
  req/s with its vCPUs about 80% busy rendering (guest samples: `aos_net_poll_dev` plus `rx_poll_os` about 11% of guest
  time), while its vhost cores spend about a third of their samples in the busy-poll loop (`__get_user_nocheck_2`, the
  `vhost_net` poll helper). Linux reaches 187 to 212k req/s on 8 render threads.
- Asymmetric layouts (`aw-3v1h-poll-4c`, `aw-5v3h-poll-8c`, `aw-6v2h-poll-8c`) co-locate 2 or 3 vhost workers per core.
  With `--busyloop-us 50` the spinning worker starves its neighbours until its timeout (p99 above 3 ms); with busyloop 0
  the guest kicks TX through an MMIO exit (0.15 to 0.35 kicks per request) and each packet wakes a sleeping worker. They
  also inherit uneven connection splits (32 over 3, 5 or 6 queues), and the closed loop ends with the busiest vCPU.

## Ruled out

- TX kicks in halt mode: 0.000 kicks and 0.000 MMIO exits per request (shared-core kick coalescing already folds every
  TX kick into the next `HLT` exit).
- TCP: 0 retransmits, 0 duplicate ACKs, 0 TX-ring-full events, 0 credit waits, one 14,331-byte TSO frame per response,
  zero-copy TX quarantine never binding. Each request costs 2 RX frames: the request and a pure ACK the client's stack
  sends as soon as it reads more than one MSS. Linux loopback (64 KiB MTU) piggybacks that ACK on the next request.
- GC nursery size (256 KiB to 2 MiB) could not be separated from host noise, and PAL page zeroing is about 0.8% of guest
  samples at 8v.

## Experiments rejected

- VMM halt polling (`sched_yield` spin of 10 to 80 us on the call eventfds before `poll()`): 8v +9 to +14%, 4v -2 to -4%
  paired; not a general win.
- Pure-ACK wake filter (a VMM leaf that keeps a halted vCPU asleep while only pure TCP ACKs arrived and no TX wait is
  pending): `HLT`s per request -28% at 8v and -13% at 4v, CPU per request -1 to -5%, throughput 0.93x to 1.00x paired;
  the wake moves to the host thread without shortening the request path.
- Guest adaptive spin before `HLT` (`--spin-us 20`) on a shared core: 99.7% spin misses and 6x lower throughput, because
  the spinning vCPU starves the vhost worker that would deliver the packet.
- vhost busy-poll in halt mode (`--busyloop-us 10` / `30`): -6 to -26%.

## Benchmark hazard: cross-vCPU TSC skew aborts

On this host, multi-vCPU `uk_vmm` boots intermittently stop with `cross-vCPU TSC skew >= 100 us` (most often under
load), the likely cause of `tests/os/run_os_uk_web_test.aln` failing `w3/diff-http-kv-parity` with `rc=8` (`NO_READY`)
here on both `origin/main` and this branch. The L1 kernel marks its TSC unstable (only `kvm-clock` and `acpi_pm` are
available clocksources), although a cross-CPU `rdtsc` ping-pong shows L1 TSCs agreeing within about 50 cycles. With an
unstable host TSC, KVM (as we read `kvm_arch_vcpu_load`) rebases a vCPU's TSC offset on every `vcpu_load` to the guest
TSC saved at the last `vcpu_put` and only catches it up on the next `KVM_RUN` entry, so each pre-run
`KVM_GET_MSRS(IA32_TSC)` sample lags by however long its thread was off-CPU (measured offsets of 120 to 830 us).
Tightening the `CLOCK_MONOTONIC` bracket in `sample_vcpu_tsc` (200 us to 20 us), sampling all vCPUs from one thread,
and copying vCPU 0's `KVM_VCPU_TSC_OFFSET` to the others were each tried and none removed the aborts reliably, so no
VMM change is kept; this lane's driver retried each boot up to 8 times.

## Directions

- An in-kernel irqchip with `irqfd` and KVM halt polling would handle guest `HLT` inside the L1 kernel (about 4.6 us
  cheaper per exit than the userspace path) and let the L1 halt-poll window absorb short idle gaps.
- A vhost worker shared across queues on one core (today vhost-net binds one worker per device fd) would let exit-free
  layouts give 5 to 6 of 8 cores to rendering.
- A 64 KiB-MTU TAP link would remove the per-request pure ACK, as Linux loopback does (done in Wave 7R, see
  [Implemented: Wave 7R](#implemented-wave-7r-cross-core-copies-link-mtu-and-cheaper-exits); it needs no larger RX
  buffers, because the guest still advertises a 1460-byte MSS).

## Implemented: pure-Alien guest-RAM SPSC render workers

Wave 6 removes the half-budget limit of exit-free layouts with pure-Alien SPSC scheduling and helper partitioning in
`uk_vmm_leaves.aln`, paired with the Wave 5B+6 VMM C diet (`uk_vmm.c` net `-85` LOC: `983 -> 898` LOC, including
zero-queue helper boot-phase and `UK_SPSC_STATS` telemetry). Instead of giving each render vCPU its own TAP queue (and
therefore its own vhost worker core), a layout now runs a few I/O vCPUs that own the queues plus helper render vCPUs
that own none, so most of the core budget renders HTML while only the I/O queues need a busy vhost core.

- Topologies: `aw-3v1q-spsc-4c` (1 I/O vCPU + 2 render vCPUs + 1 vhost core), `aw-6v2q-spsc-8c` (2 + 4 + 2) and
  `aw-5v3q-spsc-8c` (3 + 2 + 3), selectable in
  [`run_uk_web_bench.aln`](../../../bench/alien_os/uk_web/run_uk_web_bench.aln). Every vCPU polls, so none of them
  takes the nested `HLT` exit, `poll()` sleep and eventfd wake that cap halt-mode W4 at low connections per vCPU.
- Partitioning: `vmm_partition_devs` in [`uk_vmm_leaves.aln`](../../../bench/alien_os/uk_web/uk_vmm_leaves.aln)
  accepts `nqueues < ncpu`: vCPUs `0..nqueues-1` own one queue each and the helper vCPUs own zero (while `uk_vmm.c`
  stays at `898` LOC, net `-85` LOC from `983`, including zero-queue helper telemetry). `vmm_build_prefault_list`
  prefaults the SPSC control page and each helper's slabs on its own vCPU thread.
- Rings: lock-free single-producer single-consumer rings with cacheline-isolated heads live in shared guest RAM
  (`aos_spsc_*` Typed Alien-S leaves in [`uk_guest_os.aln`](../../../bench/alien_os/uk_web/uk_guest_os.aln)). An I/O
  vCPU that parses a keep-alive `GET /table/:page` on a connection with cached response headers calls `aos-spsc-push`
  to enqueue `(page, cid, generation, device)` on the least-loaded helper FIRST, and only calls `aos-tcp-rx-consume`
  after `aos-spsc-push` succeeds (falling back to rendering locally on the I/O vCPU if the ring is full), then moves
  on to the next ready connection. In halt mode, `should-halt-p` suppresses `aos-idle-halt` while any slot is `sbusy`
  or any owned helper has an unconsumed job so helper completions never stall on a 2 ms timer tick.
- Rendering: the helper runs the same shared `bench_web_handlers.aln` `w4-page-resp` as every other arm (ordinary GC
  Alien on its own heap shard) and copies the escaped HTML bytes into one of its four fixed 32 KiB guest-RAM slabs,
  publishing the length with a release fence. No GC pointer ever crosses vCPUs.
- Completion: the I/O vCPU drains finished jobs, rechecks the connection generation (stale connections release their
  credit and re-arm any reused active slot), writes the cached keep-alive head and copies the slab straight into the
  TCP circular TX ring with zero additional GC allocation for the body transfer. Oversized pages (above 32 KiB) or
  header-cache misses fall back to a local render on the I/O vCPU (failing closed with HTTP 500 if still uncacheable).
- Gates: live KVM tests `w6/spsc-3v1q-w4`, `w6/spsc-6v2q-w4`, and `w6/spsc-3v1q-halt-w4-latency` check byte-exact W4
  parity against the shared handler, assert non-zero helper offload (`UK_SPSC_STATS`: `spsc_sub > 0`,
  `spsc_done == spsc_sub`, `helpers_active >= 1`), and verify sub-millisecond sequential W4 latency in halt mode;
  `w6/prefault-per-vcpu-partition` checks the full `1..8 x 1..8` per-vCPU prefault split, and production-linked
  `w6/spsc-stale-slot-and-ring-full` and `w6/multidev-fairness-and-bounded-chain` exercise `uk_alienweb.aln` +
  `uk_os.o` directly, all in [`tests/os/run_os_uk_web_test.aln`](../../../tests/os/run_os_uk_web_test.aln).
- Historical 5-round Wave 5B+6 Genoa throughput (pinned to prior snapshot commit
  [`51d0617508`](https://github.com/alienlang/alien/commit/51d0617508751b712957cf9080b16ed41d43ac20) of
  `bench/alien_os/uk_web/results.json`; pinned CPUs `0-47`, THP `madvise`, host loadavg
  `75.80 -> 56.36`; `0` checksum mismatches across all 40 arms on W1/W8a and all 39 non-Go arms on W4, with `go-4` W4
  verified round-to-round against its own digest because Go `html/template` encodes `"` as `&#34;` rather than
  `&quot;`; median `0` drops/retx, max `0` `tx_full`):
  - **1 and 2 cores W4:** `aw-1v-halt-1c` `74,389` (`+86.7%` vs Wave 4; `0.93x` Linux `alienweb-1` `79,898`, `0.91x`
    `alienweb-veth-1` `81,828`); `aw-2v-halt-2c` `128,462` (`+85.9%` vs Wave 4; `1.01x` Linux `alienweb-2` `127,061`
    with overlapping IQR, `0.87x` `alienweb-veth-2` `147,696`).
  - **4 cores W4:** `aw-4v-halt-4c` `170,067` (`+93.5%` vs Wave 4; `0.67x` Linux `alienweb-4` `252,945` and `0.67x`
    `alienweb-veth-4` `252,766`), `aw-2v-poll-4c` `167,687` (`+83.4%`), `aw-3v1q-spsc-4c` `129,634`
    (`[124,133..144,377]`, p99 `410.6 us`, `20.18 MiB` RSS) vs Wave 2 `uk-2v-poll` `125,245`, `c-4` `79,198`, and
    `c-veth-4` `89,192`.
  - **8 cores W4:** `aw-2v6q-poll-8c` `190,366` (`+111.1%` vs Wave 4; `0.76x` Linux `alienweb-8` `250,326`, `0.94x`
    `alienweb-veth-8` `202,665`), `aw-5v3q-spsc-8c` `183,410` (`[153,292..185,703]`, `31.30 MiB` RSS; `0.73x`
    `alienweb-8`, `0.90x` `alienweb-veth-8`, `1.27x` Wave 2 `uk-4v-poll` `144,523`), `aw-4v-poll-8c` `150,268` (p75
    `210,146`), and `aw-6v2q-spsc-8c` `106,821` (`[73,544..156,051]`, round-5 peak `201,098`, `41.05 MiB` RSS) vs
    `c-8` `124,431` and `c-veth-8` `109,716`.
  - **Takeaway for Wave 7:** Wave 5B+6 shared web changes (including `html-special-mask64` SWAR escaping and packed
    integer formatting, without a single-factor ablation in this sweep) improved both AlienOS (best-per-budget W4 gains
    `+36.6%` at 8c to `+86.7%` at 1c; full common per-arm range `-20.9%` to `+149.4%`) and Linux `alienweb` (`+9.7%` on
    `alienweb-veth-8` to `+141.8%` on `alienweb-4`). Every AlienWeb-on-AlienOS W4 budget's best median now exceeds Wave
    2 hand-written Typed Alien-S `uk-*` (`1.32x` to `1.55x`, with overlapping IQRs against `uk-1v-halt-1c` and
    `uk-4v-poll`) and C (`1.53x` to `2.41x`, with overlapping IQR against `c-8`), while all 4 W4 budgets remain Active
    WIP vs Linux `alienweb` (`1c`: `0.93x` lo / `0.91x` veth; `2c`: `1.01x` lo overlapping IQR / `0.87x` veth; `4c`:
    `0.67x` lo / `0.67x` veth for `aw-4v-halt-4c`; `8c`: `0.76x` lo / `0.94x` veth for `aw-2v6q-poll-8c` and `0.73x` lo
    / `0.90x` veth for `aw-5v3q-spsc-8c`). Closing these remaining W4 gaps in Wave 7 points to vhost queue-sharing,
    64 KiB TAP MTU, and in-kernel irqchip halt polling.
  - **Wave 7 update (current [`README.md`](../../../bench/alien_os/uk_web/README.md) and
    [`results.json`](../../../bench/alien_os/uk_web/results.json)):** Stacking Waves 7A-7D (`IdTablePlan` + `DIGITS2`
    partitioned loops + zero-copy `sb-freeze-id-table`, multi-vCPU THP bulk prefault, depth-2 SPSC render rings with
    direct pinned-TXB writes, ZC TSO header templates, and single-parse `try-local-w4-fast-fn` fallback on the I/O vCPU)
    lifted 8-core `aw-5v3q-spsc-8c` W4 to `272,210 req/s` (`+48.4%` vs Wave 5B+6, `1.12x` Linux `alienweb-8` `244,094`,
    `1.18x` `alienweb-veth-8` `230,378`, `2.56x` `c-8` `106,280`) and `aw-4v-poll-8c` to `267,324 req/s` (`+77.9%`).
    AlienWeb-on-AlienOS now leads Linux `alienweb` on W4 at 1 core (`73,555` vs `72,132`, `1.02x`) and 8 cores
    (`272,210` vs `244,094`, `1.12x`; both with overlapping IQRs under ~50% host load `101.30 -> 102.02`), while 2-core
    (`0.87x`) and 4-core (`0.80x`) W4 remain Active WIP.

## Implemented: Wave 7R cross-core copies, link MTU and cheaper exits

Wave 7R profiled the 4-core arms with `perf record` (guest samples symbolized through `uk_os.o` and `uk_alienweb.o`),
`perf stat`, per-stage ring occupancy and the exit calibration. All numbers below are paired medians from interleaved
rounds on the shared nested-KVM Genoa host (CPUs 0-47, load average 50 to 85), so compare ratios, not absolute rates.

### Root causes

- **W4: a 14 KB copy into lines another core still holds.** On `aw-1v3q-poll-4c` 42.6% of the vCPU's cycles were the
  copy of the rendered page into the connection's TX ring. The vhost worker has just read those lines, so every vector
  store waits for an ownership read. A two-thread microbenchmark puts the 14 KB copy at 2.6 to 3.1 us with AVX-512
  stores and 0.6 to 0.7 us with `rep movsq`, which claims whole lines without reading them. Below 2 KiB both cost the
  same, and on one shared core there is nothing to win.
- **W4: one pure ACK per page.** With a 1500-byte MTU the client counts a page as ten segments and ACKs at once, so the
  guest received 2.0 frames per request.
- **Halt arms: extra traps on every exit.** The VMM gave the guest `XCR0 = 0xE7` while the host runs `0x2E7`, so KVM
  executed `XSETBV` before each guest entry and after each exit. It also swapped `TSC_AUX` on each `KVM_RUN` from
  userspace. Under nested virtualization each of those four instructions traps to the outer hypervisor.
- **W1 and W8a at 4 cores: the vhost cores, not the guest.** Sampling the rings of `aw-1v3q-poll-4c` found on average 23
  of 64 requests published for TX and not yet completed, while the vCPU was 28 to 43% idle. A worker that only transmits
  saturates near 390,000 small responses per second (2.5 us each), 57% of it in the client's own `tcp_v4_rcv`, which
  Linux loopback pays as well. More connections remove the gap: at 128 connections the same arm serves 1.26x of
  `alienweb-4`.

### Changes

- `write-shared` in `uk_alienweb.aln` copies long bodies with `rep movsq` after checking the destination itself.
- `tcp_one_frame` in `uk_guest_l3.aln` sends a page as one plain frame when the link carries it whole. The limit is
  `min(peer MSS, link MTU - 40)`; the VMM reads the TAP's MTU and reports it in `K-BP-LMTU`, so a 1500-byte TAP behaves
  as before. A frame that does not end the response, or that leaves a writer waiting for ring space, stays GSO at the
  MSS: otherwise the client delays its ACK and a body longer than the TX ring stalls (60 ms instead of 17 ms for five
  16 KB pages on one connection). After a retransmission timeout the connection falls back to GSO at the MSS, so a
  1500-byte hop behind a jumbo TAP costs one timeout. `uk_vmm` refuses TAP MTUs below 128.
- The benchmark sets both the TAP and the veth pair to MTU 65521 and removes the TAP's `fq_codel` qdisc, which `lo` and
  `veth` never have. That qdisc cost the clients 0.4 us of kernel time per request.
- The VMM requests the `XCR0` components KVM advertises among SSE, AVX, AVX-512 and PKRU, and tries to set a pinned
  vCPU's `IA32_TSC_AUX` to the host CPU's value (best-effort: ignored when KVM or the host does not expose the MSR). On
  this host the two `XCR0` values then match, which removes the `XSETBV` traps on entry and exit. KVM still swaps `PKRU`
  when the guest and host values differ. A userspace exit fell from 17,356 to 12,538 TSC cycles and an in-kernel exit
  from 12,284 to 10,815 (medians of nine boots).

### Results against Wave 7O and Linux

These rounds ran before the change was rebased. The baseline was Wave 7O before it landed as
[`78a1c1873f`](https://github.com/alienlang/alien/commit/78a1c1873f3da30486d97598947eb37aefadc12c), on an older tree
without the HTTP admission fix
([`f0e99e5e5e`](https://github.com/alienlang/alien/commit/f0e99e5e5ecf1551921322bf0824610cdd9693cf)) and the Typed
Alien-S VMM control flow
([`99e61e29e6`](https://github.com/alienlang/alien/commit/99e61e29e6ad3fdbdf9454f3b62f7f7c57d5af9b)). Two five-round spot
checks of the rebased change kept the gains:

- Against main at [`3d8b4c5308`](https://github.com/alienlang/alien/commit/3d8b4c5308f9ce546edf21a7a0067ba1646be116) (load
  average 45 to 51), before the timeout fallback and the TAP MTU check: W4 `aw-1v3q-poll-4c` +44.7% and `aw-2v-poll-4c`
  +12.0% (5 of 5 rounds each), `aw-4v-halt-4c` W1 +9.0% (4 of 5) and W8a +8.3% (5 of 5).
- Against main at [`ed2fdb4f4c`](https://github.com/alienlang/alien/commit/ed2fdb4f4c8bd9901b76e88c69c60ae8e334e5f1) (load
  average 77 to 81), with both: W4 `aw-1v3q-poll-4c` +36.2% (5 of 5) and `aw-4v-halt-4c` +18.9% (4 of 5), W1
  `aw-4v-halt-4c` +4.7% (4 of 5).

The baseline ran with its own link settings (TAP at MTU 1500 with `fq_codel`). Ratios to Linux use the faster of
`alienweb-N` and `alienweb-veth-N` at MTU 1500, by median rate; `alienweb-veth-N` at MTU 65521 was never faster than
both by a significant margin.

- **4 cores (24 rounds; 11 for `aw-4v-halt-4c` W4):**
  - W4: `aw-2v-poll-4c` +13.7% (24 of 24 rounds), `aw-1v3q-poll-4c` +52.9% (24 of 24), `aw-4v-halt-4c` +3.8%. The best
    arm goes from 0.94x to 1.10x of Linux.
  - W1: `aw-4v-halt-4c` +6.9%, `aw-1v3q-poll-4c` unchanged. The best arm stays level with Linux (1.01x).
  - W8a: `aw-4v-halt-4c` +8.2%, `aw-1v3q-poll-4c` +2.2% (not significant). The best arm still trails (0.97x, from
    0.93x).
- **8 cores (11 rounds, 24 for W8a):** W4 `aw-4v-poll-8c` +6.1% (1.13x), W1 `aw-2v6q-poll-8c` +4.4% (not significant,
  1.06x), W8a `aw-2v6q-poll-8c` +2.3% (not significant, 1.04x; the baseline measured 1.00x).
- **1 and 2 cores (11 rounds):** +6.2% and +4.2% on W1, +12.3% and +3.7% on W8a, +9.7% and +10.3% on W4.

W1 and W8a at 4 cores remain Active WIP.

### Tried and rejected

- Separate vhost instances for RX and TX (one RX core, two TX cores): 8% slower on W8a.
- Sending a response on the least loaded sibling TX queue of the vCPU: up to 7% slower at 4 cores, although a queueing
  model predicted +5%.
- `IFF_NAPI` on the TAP: 7% slower on W8a, no gain on W4.
- Reading the first lines of a whole RX batch ahead: at most 0.03 us per request.
- Publishing TX after every response, or after every four, instead of every two: 3% and 2 to 6% slower.
- Transparent huge pages for all guest RAM, and shorter or longer scheduler slices: no significant change.
