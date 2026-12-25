# K1: AlienOS `/dev/kvm` Ring-3/Ring-0 syscall & microkernel benchmark

Branch `os-swarm/k1-os-bench-kvm` (base `ce7a5b974`), 2 local commits, not pushed:

- `db71f8b11` bench(os): /dev/kvm Ring-3/Ring-0 SYSCALL/SYSRET microkernel benchmark (AlienOS Alien-S vs bare-metal C vs host Linux)
- `1bf78f8db` perf(os): KVM bench call-leaf inlining + AIR-L opt for the Layer-0 kernel image, 4K-alias-free stub, trap probes, differential fuzz, pooled processes

## TL;DR

- **New, self-contained OSS benchmark** in `bench/alien_os/` (zero deps beyond Linux + gcc). A C VMM boots a
  real long-mode guest in `/dev/kvm` with a real GDT, IDT, TSS and 4-level page tables (supervisor kernel
  pages, a U=1 user page), `STAR`/`LSTAR`/`SFMASK` and `EFER.SCE`, enters Ring 3 with `SYSRET`, and times
  Ring-3 loops of hardware `SYSCALL`s with guest `RDTSC`. One shared Ring-0 entry stub dispatches through a
  64-byte descriptor table to **actual compiled Typed Alien-S Layer-0 machine code** (bitmap frame
  alloc/free, PTE encode/walk/check, CapSlot mint/check/revoke, IpcRing push/pop) or to a bare-metal C `-O3`
  twin. Host Linux syscalls (`getpid`, `clock_gettime` vDSO and raw, `eventfd`, `pipe2` 8B/64B ping-pong,
  `mmap`/`munmap` 4 KiB, plus the `fcntl`/`mprotect` analogs) are timed on the same pinned CPU.
  Without `/dev/kvm` the guest arms print `[SKIP]` and everything else still runs.
- **AlienOS vs bare-metal C in Ring 0 (after):** AOS is faster on `cap_check` (0.90x), `pte_map` (0.90x) and `ipc_send_recv` (0.93x), equal on `null` (1.00x), and slower on `cap_mint_check_revoke` (1.03x) and `frame_alloc_free` (1.07x). Before this work it trailed on 4 of 6, by up to 12%.
- **AlienOS vs host Linux, same CPU:** null syscall 1.71x faster than `getpid`, capability check 2.13x faster than `fcntl(F_GETFD)`, IPC send+recv 2.62x faster than `eventfd` write+read, PTE update 23x faster than `mprotect`, frame alloc+free 27x faster than `mmap`+`munmap` of a 4 KiB page. The Linux calls do more work (see Methodology), so these numbers show the cost of a full Linux entry path, not of equivalent kernels.
- **Hardware ceiling:** a bare `SYSCALL`->`SYSRET` round trip costs **47.0 cycles** (`hw_floor`). AOS null = 52.3 cycles: floor + 5.3 cycles for the stub (stack switch, bounds check, descriptor loads, indirect call). C null is the same 52.3. On null, AOS sits at the measured floor of this ABI.
- **S1 soundness kept:** 16/16 trap probes (bounds and u32-range traps, in-guest Ring 0 and direct, all images and C variants) stop at the expected trap. A 200000-step random differential fuzz with edge-case arguments hashes identically across all arms. All checksums agree.

## Environment (disclosed)

- `AMD EPYC-Genoa Processor` (the CPUID model string of a QEMU/KVM virtual CPU). The bench host is itself a KVM guest, so our VM is a **nested (L2) guest**. Guest `SYSCALL`/`SYSRET`/`RDTSC` run natively without exits; host timer ticks still preempt.
- Linux 6.16.1. Host mitigations: `spectre_v2: Vulnerable; IBPB: disabled; STIBP: disabled`, `spec_rstack_overflow: Vulnerable`, `retbleed`/`meltdown: Not affected`. With mitigations off, the Linux numbers are close to Linux's best case.
- TSC 1,547,672 kHz (`KVM_GET_TSC_KHZ`). Pinned to CPU 40 (idle while sampling, load avg 5-17 on 192 vCPUs). gcc 14.4.1 (defaults to `x86-64-v3`, so the guest enables `CR4.OSXSAVE` and sets XCR0 from CPUID leaf 0xD).

## Methodology

- **Identical stub, page tables and user loops for every guest arm.** Only the 9 handler addresses in the descriptor table differ. Each descriptor binds the syscall number to its kernel objects as two `(ptr, len)` slices. Handlers share one ABI, `(a0, a1, slice1, slice2) -> i64`, in Alien-S and in C.
- **Arms.** `hw_floor` (`LSTAR` -> `cmp; sysretq`), `aos_kvm` (the Alien-S image), `c_kvm` (C `-O3`, leaves inlined freely), `c_noipa_kvm` (C `-O3` with the same leaf call boundaries as Alien-S `call-leaf`), `aos_before_kvm` (the original un-inlined Alien-S build, interleaved in the same process), and the `*_direct` twins (the same handlers called directly on the host, with no ring switch).
- **Workloads per iteration.** `null` (1 syscall); `cap_check` (1, after 8 untimed mints); `frame_alloc_free` (2: alloc, then free of the result); `pte_map` (1: encode, store, walk the previous entry, check); `ipc_send_recv` (2); `cap_mint_check_revoke` (3).
- **Checks.** checksum = sum of syscall results folded with an FNV-1a hash of the final kernel state, required equal across arms (the VMM and the driver both check). Before timing: trap probes and the differential fuzz.
- **Statistics.** Medians of per-sample TSC cycles/iteration. Arms are interleaved and rotated per round, with 1M iterations per sample. The "after" figures pool **3 independent VMM processes x 9 rounds** (27 samples per arm), because host page placement moves in-guest medians by 2-8 cycles from one process to the next (measured: the same image gave 109.8 vs 116.8 cycles on `frame_alloc_free` in two processes). Within a process the spread is +/-1-2%.

## Before / After

### A. In-ring (`/dev/kvm`, Ring 3 -> Ring 0 -> Ring 3): median TSC cycles per iteration

Before = commit `db71f8b11` (1 process x 15 rounds x 1M, CPU 40). After = `bench/alien_os/kvm_results.json` (3 x 9 x 1M, CPU 40). "best C" = the faster of `c_kvm` and `c_noipa_kvm`.

- **null:** hw_floor: 47.0; AOS before: 55.2; AOS after: **52.3**; best C before: 55.1; best C after: 52.2; AOS/best C before: 1.00x; AOS/best C after: **1.00x**
- **cap_check:** AOS before: 58.8; AOS after: **47.3**; best C before: 52.7; best C after: 52.5; AOS/best C before: 1.12x; AOS/best C after: **0.90x**
- **frame_alloc_free (2 sc):** AOS before: 108.8; AOS after: 116.8; best C before: 108.5; best C after: 108.7; AOS/best C before: 1.00x; AOS/best C after: 1.07x
- **pte_map:** AOS before: 56.0; AOS after: **47.5**; best C before: 53.4; best C after: 52.7; AOS/best C before: 1.05x; AOS/best C after: **0.90x**
- **ipc_send_recv (2 sc):** AOS before: 98.4; AOS after: **94.0**; best C before: 100.4; best C after: 100.6; AOS/best C before: 0.98x; AOS/best C after: **0.93x**
- **cap_mint_check_revoke (3 sc):** AOS before: 160.1; AOS after: **148.0**; best C before: 148.7; best C after: 143.2; AOS/best C before: 1.08x; AOS/best C after: 1.03x

In ns at the 1.548 GHz TSC, AOS after is 33.8 / 30.5 / 75.5 / 30.7 / 60.8 / 95.6 ns.

### B. The same process, interleaved: original (`plain`) image vs the new image under the new stub

This isolates the kernel image change from the harness fix:

- **null:** aos_before_kvm (plain): 51.7; aos_kvm (inline-opt-align): 52.3
- **cap_check:** aos_before_kvm (plain): 59.1; aos_kvm (inline-opt-align): **47.3** (-20%)
- **frame_alloc_free:** aos_before_kvm (plain): **110.0**; aos_kvm (inline-opt-align): 116.8
- **pte_map:** aos_before_kvm (plain): 57.3; aos_kvm (inline-opt-align): **47.5** (-17%)
- **ipc_send_recv:** aos_before_kvm (plain): 99.0; aos_kvm (inline-opt-align): **94.0** (-5%)
- **cap_mint_check_revoke:** aos_before_kvm (plain): 153.7; aos_kvm (inline-opt-align): **148.0** (-4%)

### C. Direct calls (no ring switch, host): median cycles per iteration

- **null:** AOS before: 2.6; AOS after: **2.6**; C `-O3`: 3.7; C noipa: 3.7
- **cap_check:** AOS before: 7.7; AOS after: **3.8**; C `-O3`: 3.8; C noipa: 6.3
- **frame_alloc_free:** AOS before: 11.5; AOS after: 10.6; C `-O3`: 10.1; C noipa: **8.6**
- **pte_map:** AOS before: 9.9; AOS after: 5.2; C `-O3`: **4.7**; C noipa: 10.5
- **ipc_send_recv:** AOS before: 10.9; AOS after: **6.9**; C `-O3`: 7.4; C noipa: 8.4
- **cap_mint_check_revoke:** AOS before: 19.6; AOS after: 11.3; C `-O3`: **11.0**; C noipa: 15.8

### D. AlienOS (`aos_kvm`, after) vs host Linux on the same CPU

- **null:** AOS cycles (ns): 52.3 (33.8); Linux analog: `getpid`; Linux cycles (ns): 89.2 (57.6); AOS speedup: 1.71x
- **cap_check:** AOS cycles (ns): 47.3 (30.5); Linux analog: `fcntl(F_GETFD)`; Linux cycles (ns): 100.7 (65.1); AOS speedup: 2.13x
- **frame_alloc_free:** AOS cycles (ns): 116.8 (75.5); Linux analog: `mmap`+`munmap` 4 KiB (`MAP_POPULATE`); Linux cycles (ns): 3161.5 (2042.7); AOS speedup: 27.1x
- **pte_map:** AOS cycles (ns): 47.5 (30.7); Linux analog: `mprotect` 4 KiB; Linux cycles (ns): 1104.1 (713.4); AOS speedup: 23.3x
- **ipc_send_recv:** AOS cycles (ns): 94.0 (60.8); Linux analog: `eventfd` write+read; Linux cycles (ns): 246.2 (159.1); AOS speedup: 2.62x

Other Linux rows: `clock_gettime` vDSO 51.6 cycles (33.3 ns), raw syscall 165.8 (107.2 ns); `pipe2` ping-pong across two processes on one CPU, per round trip: 3513.8 cycles (2270 ns) for 8B and 3513.5 cycles (2270 ns) for 64B. The `mprotect` and `mmap` medians also swing a lot between runs on this shared host: 641 vs 1104 and 2968 vs 3161 cycles.

## What was optimized (root causes, each measured)

1. **Call depth (the dominant gap).** `c_noipa_kvm` ~ `aos_kvm(before)`: the C deficit came from call
   boundaries, not instruction quality. Each Alien-S syscall was a framed wrapper -> `call-leaf` -> framed
   leaf (-> `obj_get_epoch`). Fix: `bench/alien_os/kvm/kvm_os_inline.aln`, an **AIR-L call-leaf inliner**
   for the kernel image build. It copies a callee of at most 64 instructions into its caller, renames every
   SSA value and block (with collision-checked `il#k#` prefixes), substitutes parameters by call operands,
   turns `ret` into a jump to a continuation block, copies trap blocks verbatim, and recomputes effects.
   The AIR-L optimizer then runs. The result must pass the privileged AIR verifier and the S1 leaf checks
   (noguard, no `val`, zero MIR safepoints) before codegen. Handlers become frameless and call-free.
   Impact: `cap_check` and `pte_map` -17..-20% in-ring, and about 2x faster as direct calls.
2. **4K store->load aliasing in the shared stub (harness, affected every arm).** The stub saved the user RSP at `0x7000`, and the very next handler load is the bitmap at `0x10000`: the same low 12 bits. This was masquerading as an "inlining regression" on IPC. A bisection with hybrid images showed only the inlined recv was slow, and a slower recv made the pair faster. Moving the slot to `0x7f80` (clear of every hot 4 KiB offset) made IPC an AOS win (111 -> 94-100) and evened out null.
3. **Routine alignment.** The byte-identical `sys_null` (`xor eax,eax; ret`) differed by about 3.5 cycles depending on placement. The emitter now starts each routine on a 16-byte boundary (`align16`), as gcc does.
4. **Methodology fixes found along the way.** A C-twin UB found by UBSan (signed overflow at `INT64_MIN - 1` in pte_map, reached by the fuzz; Alien-S wraps, so the C now wraps explicitly). The kernel `uname` suffix is not recorded. Multi-process pooling.

## Remaining gaps (honest) and the next concrete step

- `frame_alloc_free` in-ring +7% (116.8 vs 108.7) and `cap_mint_check_revoke` +3% (148.0 vs 143.2). Shifting the image across 4 guest bases (`0x800000`/`400`/`800`/`c00`) does not change it (114-118), so it is **handler latency, not placement**. In-ring, `SYSCALL`/`SYSRET` serialize, so a handler's dependency-chain latency is exposed, while the direct-call loop hides it through overlap (the direct gap is only 0.5 cycles). Alien x86-64 codegen versus gcc on these paths:
  - `ctz` lowers to `bsf` + `cmove 64` (portable, no BMI1 assumption) instead of `tzcnt`;
  - free does load/op/store instead of a memory-destination `and`;
  - every slice access is `lea r11,[base+idx]` + `mov (r11)` instead of a SIB operand;
  - `shl %cl` + `or` instead of `bts`;
  - the loop-invariant `len < 8` check is not hoisted out of the `phys_alloc_frame` scan.
  
  These are general x86-64 backend instruction-selection items (`src/xa_be_x64_*`), out of scope for this harness worker because they need `make templates`, the Stage-2 == Stage-3 fixed point and full `make test`. They are the recommended next compiler task. SIB folding plus RMW forms should also help the runtime in general.
- Open question: the old `plain` build is faster in-ring on frame_alloc_free (110.0) than the inlined one (116.8), although it is slower as a direct call. The hybrid bisection (only alloc, or only free, taken from plain) did not recover it. Our hypothesis is a latency/store-commit interaction across the privilege change, but it is not proven.
- `pte_map` as a direct call: 5.2 vs 4.7 cycles (the same backend items).

## Verification

- `gcc -std=gnu11 -O3 -Wall -Wextra -Werror -no-pie -fno-stack-protector`: clean (the driver builds it on every run).
- `clang.par -fsanitize=address,undefined -fno-sanitize-recover=undefined -Wall -Wextra -Werror`: clean on the non-KVM path (direct arms, Linux arms, trap probes, fuzz). A sanitizer build disables the KVM arms by design. Fuzz hash `5b4d19463b684d1c`, identical to the gcc build.
- `bench/alien_os/kvm/run_kvm_bench.aln`: runs end to end (KVM and `ALIEN_KVM_BENCH_NO_KVM=1` degrade paths), with checksums matching and 16/16 trap probes passing.
- `./build/alien-fmt --check` on all new `.aln`: clean. `./build/alien-test --only 0`: PASS (size ratchet and module lists OK). `tools/scripts/sync-doc-links.aln --check`: 0 errors. IP_HITS=0 (no internal hostnames, paths or names; no em dashes in `bench/alien_os/`).
- No src/ compiler module changed, so no fixed-point or templates impact. The inliner lives in the kernel-image build appended at emit time.
- **Not done by this worker:** the mandatory independent adversarial review (no subagent tool in this session). Requested from the coordinator before merge. Suggested focus: inliner soundness (dominance and SSA renaming, `switch`/`sw-arm` rewriting, effects recompute), the guest GDT/TSS/IDT setup, and the trap-probe classification.

## Files

- `bench/alien_os/kvm/kvm_os_bench.c`: VMM, guest stubs, Ring-3 loops, host Linux arms, trap probes, fuzz
- `bench/alien_os/kvm/kvm_c_kernel.h`: C twin (included twice: inline and noipa)
- `bench/alien_os/kvm/kvm_os_kernels.aln`: Alien-S syscall handlers and image emitter (build modes `plain`, `inline`, `inline-opt`, each with an optional `-align`)
- `bench/alien_os/kvm/kvm_os_inline.aln`: AIR-L call-leaf inliner
- `bench/alien_os/kvm/run_kvm_bench.aln`: driver (builds, pools processes, checks, tables, JSON)
- `bench/alien_os/kvm/README.md`: usage and method
- `bench/alien_os/kvm_results.json`: committed results (schema `alien-os-kvm-bench/1`, raw samples included)

## Reproduce

```sh
PATH="$PWD/build:$PATH" alien-run --lib-dir lib bench/alien_os/kvm/run_kvm_bench.aln <scratch-dir> 9 1000000 40 bench/alien_os/kvm_results.json plain
ALIEN_KVM_BENCH_NO_KVM=1 alien-run --lib-dir lib bench/alien_os/kvm/run_kvm_bench.aln <scratch-dir> 3 200000 40
```
