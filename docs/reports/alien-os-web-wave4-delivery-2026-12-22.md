# AlienOS / AlienWeb-on-AlienOS Wave 4: Landed Delivery Report

## 1. Landing summary

- Landed commit on origin/main (github.com/alienlang/alien): 7ccad3e7df4456e6385b069d4c5b1b58c21c6192
- Parent commit: 800a42c21627538103100677cb30f9496d2ae034
- Remote confirmation: git ls-remote origin refs/heads/main returned 7ccad3e7df4456e6385b069d4c5b1b58c21c6192 right after the push.
- Push mode: plain fast-forward with an explicit refspec to refs/heads/main. No force push.
- Title: perf(os,uk_web): Wave 4c knock-outs (PAL check-free recycled zeroing, 512 KiB guest nursery, short-text escape fast path, asymmetric vCPU:vhost layouts) + 5-round results
- Scope: 19 files touched, 0 files under src/. The commit carries three Reviewed-By trailers (independent-reviewer, independent-reviewer, independent-reviewer, each 0C/0H/0M/0L).

Rebase history during landing: the reviewed tree sat on 11bf24291e. While we were landing, origin/main moved twice:
- First to 75ec7441c0. That range overlapped two of our files, lib/web/h1.aln and lib/web/html_escape.aln, where upstream added small u64 literal fast paths. The rebase applied cleanly with no conflicts.
- Then to 800a42c216, adding 0e965f5cef, which edits src/ runtime, link and par files. None of these overlap our 19 files.

After each rebase we re-ran the full verification set on the exact tree we pushed. After the second rebase we also rebuilt the compiler and tools from the new src/ (fixed point verified) before re-running the tests. Section 5 lists the results.

## 2. Code footprint

- 0 edits under src/. 0 lines of C and 0 lines of hand-written assembly in the guest. The guest kernel, PAL, TCP/IP stack, virtio driver and HTTP engine are all Alien.
- Net non-.aln LOC under bench/alien_os/uk_web compared with pinned Wave 3 (45ba45df8a) went from 2,100 to 2,082.
  - uk_vmm.c went from 1,117 LOC / 49,758 B to 1,099 LOC / 49,733 B, with 0 lines over 120 columns. CLI parsing moved into Alien leaves (vmm_cli_opt, vmm_cli_finish).
  - uk_wire_probe.go is unchanged at 983 LOC.
- bench/web/loadgen.go is now a pure native syscall boundary. It takes a hex --cpu-mask, decodes it into a sched_setaffinity mask and validates it. All CPU-list parsing (ranges, commas, bounds) is done in Alien in run_uk_web_bench.aln. Every arm, AlienOS and Linux alike, is pinned through the same path, with zero taskset exec hops.
- The final tree has README.md byte-identical to the gen_readme.aln output for results.json against pinned Wave 3.

## 3. Architecture and performance work delivered

Lanes A to D (Wave 4a and 4b) and Wave 4c delivered the following.

- BCFG v1 batched VirtIO-MMIO bring-up. The guest negotiates from features published in the boot block, builds both rings, then commits once to vendor register 0xf0. The VMM leaf vmm_mmio_batch replays the standard VirtIO 1.x sequence through the unchanged MMIO state machine.
  - Boot MMIO exits drop from 47 to 1.
  - Before applying any register change, the leaf validates the whole snapshot: power-of-two queue sizes up to 256, no 64-bit truncation, feature check, and ring alignment.
- 512 KiB L2-resident guest GC nursery, down from 2 MiB and chosen from a 256 KiB to 8 MiB sweep. 1c W4 CPU per page drops 13%, and peak RSS drops about 60%, from 22.8 MiB to 9.0 MiB. In the landed 5-round run, aw-1v-halt-1c measures 8.80 MiB on W1 and 9.01 MiB on W4.
- Zero-copy TSO TX with 2-descriptor frames.
  - Each connection tracks its in-flight ZC frames with an O(1) counter (K-CF-ZCINFL) that each completion decrements. This replaces the O(N) descriptor scans.
  - Every ring writer applies backpressure while a frame is in flight, so an early ACK can no longer cause in-flight bytes to be overwritten.
  - Closed slots that still have frames in flight are quarantined until their last completion.
  - Kernel plus aos instructions per W4 request (14.4 KB responses) fell from 28,923 to 3,601 (minus 87.5%), with TX staging going from 26,165 to 1,174. W1 fell from 3,083 to 2,978.
- Fused aos hooks. A keep-alive request now makes 4 guest hook crossings instead of 7.
- Shared-core halt kick coalescing (Lane A). One per-queue vhost plan computes a single effective busyloop timeout for both the vhost and the guest kick mode. Deferred kicks are allowed only in the safe layout: halt mode, one-queue vCPU, no spin, and vCPU and vhost on the same core.
- Unconditional RX wakeup. Any RX repost now kicks whenever the device has not set NO_NOTIFY. This fixes a Round 1 critical starvation bug that occurred after a burst drained the RX ring. Steady-state kick counts are unchanged.
- lib/web/h1.aln (Lane C). Credit returns now use multiple return values, and per-connection state is reused. Lane C measured an 8,384 B smaller guest ELF. The landed uk_alienweb.elf is 545,744 B.
- lib/web/html_escape.aln. Texts under 32 B go straight to the inline clean-run scanner, with byte-identical output.
- PAL fresh-page zero elision. A monotonic high-water mark means only recycled pages are zeroed. The zeroing loop checks the range once per call instead of once per store.
- Asymmetric vCPU-to-vhost layouts (aw-3v1h-poll-4c, aw-6v2h-poll-8c, aw-7v1h-poll-8c). Vhost workers that share a core run without busy-polling.
- loadgen --cpu-mask pinning for all arms (see section 2).

## 4. Benchmark highlights (5 rounds, medians)

Setup and baselines:
- Host: AMD EPYC Genoa with nested KVM, 5 rounds, 37 arms, workloads W1, W8a and W4.
- Each cell compares the best AlienWeb-on-AlienOS arm with Linux alienweb on loopback and Linux alienweb-veth. Pinned Wave 3 is 45ba45df8a.

1 core: the full sweep, ahead of Linux on every workload.
- W1: 195,383 req/s, which is 1.09x over loopback and 1.10x over veth.
- W8a: 223,956 req/s, which is 1.29x over loopback and 1.23x over veth.
- W4: 39,841 req/s, which is 1.13x over loopback and 1.13x over veth.

2 cores:
- W4 leads Linux: 69,116 req/s, 1.05x over loopback and 1.01x over veth.

8 cores:
- W1 reaches parity with Linux loopback: 744,025 req/s, 1.00x over loopback and 0.88x over veth. That is 5.7% above pinned Wave 3.

Cold start and wake (lower is better):
- In the landed 5-round run under load, cold-from-zero to the first HTTP 200 is 10.76 ms on W1 for aw-1v-halt-1c.
  - Integration runs with the direct loadgen pin measured 10.04 ms, a 43% drop from the Wave 3 path.
  - On a quiet CPU carve-out, the Wave 4b full bench measured 7.95 ms, compared with 10.72 ms for Wave 3 in the same session.
- These numbers are bounded below by a measured nested-KVM floor of about 5.7 ms: KVM_CREATE_VM plus memory slot takes 1.42 ms, and KVM_CREATE_VCPU takes 4.31 ms. Getting under 5 ms would need a pre-created or snapshot VM, which counts as warm rather than cold.
- Warm wake of a parked VM is 0.74 ms on quiet CPUs and 1.09 ms in the landed run under load.
- Linux alienweb-1 cold start is 53.55 ms in the same run.

Honest status of multi-core cells:
- Seven multi-core cells still trail Linux loopback:
  - 2c W1 at 0.94x
  - 2c W8a at 0.95x
  - 4c W1 at 0.83x
  - 4c W8a at 0.90x
  - 4c W4 at 0.87x
  - 8c W8a at 0.93x
  - 8c W4 at 0.76x
- These seven, plus 8c W1 at parity, are tagged Active WIP in the generated README.
- PMU breakdown: guest PMU sampling is not available under nested KVM, and host perf guest and host modifiers do not separate the two sides. Instruction attribution therefore comes from a deterministic userspace driver linked against uk_os.o and counted with perf_event_open. That method produced the per-request kernel instruction numbers in section 3.
- The main remaining multi-core costs are vhost and vCPU exits under nested KVM. The README gives per-arm CPU-per-request and RSS telemetry for every cell.
- Wave 5 lanes, which are separate from this landing, report early runs that move 2c W1, 2c W8a and 4c W8a past Linux. Those results are not part of this commit and will be reported when they land.

## 5. Verification and audit trail

On the exact pushed tree (rebased onto 800a42c216, with compiler and tools rebuilt from the new src/):
- tests/os/run_os_uk_web_test.aln with live KVM required: 105/105 PASS, 0 failures.
- tests/web/pure/h1_engine_test.aln: PASS at -O1, at -O2, and at -O2 with a 64 KiB GC size.
- check_pre_push with base origin/main, require-ff and require-3-llm: PASS, 19 changed files, 0 violations. The pre-push hook ran again on the push and also passed.
- gen_readme.aln regeneration matches README.md byte for byte.
- git diff of origin/main against HEAD limited to src/ is empty.
- uk_vmm.c is 1,099 LOC and 49,733 B, with 0 lines over 120 columns.

Earlier on the identical pre-rebase payload:
- tests/multi_target/freestanding/alienos_target_test.aln with live A64 required: 81/81 PASS.
- sync-doc-links check: 0 drift.
- check-oss-hygiene: STRICT_IP_HITS=0, ASCII only.
- alien-fmt check, gofmt and go vet: all clean.

Adversarial audit: 5 rounds by a 3-LLM panel.
- Rounds 1 to 3 found issues that are all fixed in this commit:
  - 1 critical: RX starvation.
  - 2 high: zero-copy TX lifetime, and a stale flags write-back.
  - Several medium and low findings, including moving CPU-list parsing out of Go and adding canonical digest checks.
- Round 5 was unanimous APPROVE with 0C/0H/0M/0L from independent reviewer, independent reviewer and independent-reviewer Sol.

## 6. Notes

- The pre-push tool printed an informational notice about OSS Playground inputs. It is not a violation, and no playground deploy was triggered by this landing.
- The temporary Wave 4 worktree, branch and scratch logs on the dev host were removed after the landing.
