# AlienOS `/dev/kvm` syscall and microkernel benchmark

This benchmark boots a real 64-bit x86-64 guest under Linux KVM and times hardware `SYSCALL`/`SYSRET` round trips from Ring 3 into Ring-0 kernel handlers. The handlers are the Typed Alien-S Layer-0 primitives (bitmap frame allocator, 64-bit PTE codec, `CapSlot` capabilities, bounded IPC ring). They are compared against a bare-metal C (`gcc -O3`) twin and against host Linux syscalls on the same pinned CPU.

To reproduce the fresh pinned CPUs 20-23 standalone run on CPU 20, pool five VMM processes:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
ALIEN_KVM_BENCH_PROCS=5 taskset -c 20-23 ./bench/alien_os/run_kvm_bench.aln \
  "$WORK/k1" 9 200000 20 "$WORK/results.json"
```

To reproduce the interleaved A/B run with the `aos_before_kvm` comparison column recorded in [`results.json`](results.json), first emit the pre-change `be1f73d99` image (`inline-opt-align64`) into `$WORK/base`, then pass `$WORK/base` as the sixth argument:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
mkdir -p "$WORK/base"
{ cat src/xa_compiler_all.aln; printf '\n';
  cat tests/alien_s_os_selftest.aln; printf '\n';
  git show be1f73d99:bench/alien_os/kvm/kvm_os_inline.aln; printf '\n';
  git show be1f73d99:bench/alien_os/kvm/kvm_os_kernels.aln; } > "$WORK/base/emit.aln"
./build/alien-compiler --call xa-compile-air-m4b-elf-packed \
  --aln-file-arg "$WORK/base/emit.aln" --out-elf "$WORK/base/emit"
"$WORK/base/emit" --call xa-os-kvm-emit-mode \
  --args "(\"$WORK/base/aos.elf\" \"$WORK/base/offsets.txt\" \"inline-opt-align64\")"

ALIEN_KVM_BENCH_PROCS=5 taskset -c 20-23 ./bench/alien_os/run_kvm_bench.aln \
  "$WORK/k1" 9 200000 20 bench/alien_os/kvm/results.json "$WORK/base"
```

It needs `gcc` (the VMM and the C arms), `timeout`, and `build/alien-compiler`. Without `/dev/kvm`, or with `ALIEN_KVM_BENCH_NO_KVM=1`, the guest arms print `[SKIP]` and the direct-call and Linux arms still run. `ALIEN_KVM_BENCH_PROCS` (default 3) sets how many independent VMM processes are pooled. The last optional argument is `plain` for the un-inlined baseline or a directory containing another image and offsets. The earlier unaligned vs aligned A/B remains at [`../kvm_results.json`](../kvm_results.json).

## Pinned Genoa Results (CPUs 20-23)

Pooled across 5 independent VMM processes x 9 interleaved rounds x 200,000 iterations on AMD EPYC-Genoa (CPU 20, TSC 1,547,672 kHz; 16/16 S1 trap probes + 200,000 differential fuzz steps passed):

- **All 5/5 functional Ring-0 workloads beat bare-metal GCC `-O3` (`0.916x-0.998x`, winning 5/5 standalone VMM processes); the `null` round-trip control sits at the identical-`31 c0 c3` indirect-call ceiling (`0.999x` interleaved / `1.014x` standalone)** ([`results.json`](results.json)):
  - `cap_check`: **31.7 ns** (`49.1` cyc) vs C `34.7 ns` (`53.6` cyc) = **`0.916x`** (`0.92x`, 2.16x Linux `fcntl(F_GETFD)`).
  - `pte_map`: **31.5 ns** (`48.7` cyc) vs C `33.8 ns` (`52.2` cyc) = **`0.933x`** (`0.93x`, 13.32x Linux `mprotect`).
  - `ipc_send_recv`: **62.7 ns** (`97.1` cyc) vs C `65.8 ns` (`101.8` cyc) = **`0.954x`** (`0.95x`, 2.55x Linux `eventfd`).
  - `cap_mint_check_revoke`: **90.9 ns** (`140.8` cyc) vs C `92.8 ns` (`143.7` cyc) = **`0.979x`** (`0.98x`, down from `94.3 ns` / `145.9` cyc before; direct call `7.9` vs `9.6` cyc = **`0.82x`**).
  - `frame_alloc_free`: **70.8 ns** (`109.6` cyc) vs fastest C `71.0 ns` (`109.9` cyc, `c_noipa_kvm`; `c_kvm` `74.5 ns`) = **`0.998x`** (`1.00x`, 28.45x Linux `mmap`+`munmap`).
  - `null` round-trip control: **36.0 ns** (`55.7` cyc) vs C `36.0 ns` (`55.8` cyc) = **`0.999x`** (`1.00x` interleaved; `hw_floor` `32.3 ns` / `50.0` cyc; direct call `2.7` vs `3.7` cyc).
- **Standalone 5-process repeatability check** (separate verification run with no `aos_before_kvm` arm, CPU 20): all 5/5 functional workloads won 5/5 VMM processes (`cap_check` `0.978x`, `frame_alloc_free` `0.953x`, `pte_map` `0.890x`, `ipc_send_recv` `0.961x`, `cap_mint_check_revoke` `0.980x` at `141.1` vs `143.9` cyc), while the `null` control measured `1.014x` (`52.6` vs `51.9` cyc, identical 3-byte `31 c0 c3`).
- **Microarchitectural ceiling on `null` (`0.999x-1.014x`)**: Both Alien-S `sys_null` and GCC `-O3` `sys_null_inl` / `sys_null_ipa` emit the exact same 3-byte x86-64 machine code (`31 c0 c3`: `xor %eax, %eax; ret`) at 64-byte alignment. On direct calls Alien-S is faster (`2.7` vs `3.7` cyc). Inside KVM, any `0.0-0.7` cycle (`0.0-0.5 ns`) difference is strictly Zen 4 indirect-call target distance and page placement (`kvm_syscall_entry` at `0x4036bb` calling `sys_null_inl` 704 bytes away on the same 4 KiB/2 MiB page `0x403000` vs `G_AOS + 0x2600 = 0x802600` 4.2 MiB away; even the two identical C `31 c0 c3` handlers 128 bytes apart differ by `0.5` cyc under 2 MiB host hugepages).
- **Root-cause fixes closing `cap_mint_check_revoke` (and layout-tuning disclosure)**:
  - `kvm_os_inline.aln`: general SSA `i64` 32+32 bit pack/unpack folding (`xa-os-il-fold-pack-fn`) removes the 5 redundant shift/or/mask instructions exposed when `cap_mint` inlines into `sys_cap_mint` (re-verified by `xa-air-verify-mod-opts` and S1 checks).
  - `kvm_os_kernels.aln`: `xa-os-kvm-opt-ret-fn` inlines cold backward `jmp ret` stubs into direct `ret` instructions, aligns `rt_prim_oob` to a 32-byte boundary via `(191)` (`align32`, verified by `objdump` to emit 29 bytes of NOP padding at `0x2a83..0x2a9f` before `rt_prim_oob` at `0x2aa0`), and spaces `ret` at least 16 bytes past a preceding `jcc` via `(191 6)` when separated by two short instructions plus `xor %eax, %eax` (eliminating `~1.5M/1M-iter` Zen 4 BTB fetch-window branch mispredictions in `sys_cap_revoke`, cutting `cap_mint_check_revoke` by `-5.1` cyc / `-3.4 ns`).
  - **Disclosure on microarchitecture-specific layout tuning**: While handler entry alignment is symmetric across the Ring-0 entry handlers (`inline-opt-align64` on Alien-S and `aligned(64)` on `KHANDLER` in `kvm_os_bench.c` for both C arms), GCC `-O3` is not given `-falign-functions=64` for non-`KHANDLER` helpers nor Zen 4 `jcc..ret` NOP-spacing flags; the `(191 6)` `jcc..ret` spacing and `(191)` `rt_prim_oob` 32-byte alignment are Zen 4 microarchitecture-specific layout rules applied only to the Alien-S image.

<details>
<summary>Full 6-workload K1 matrix (5 VMM procs x 9 rounds x 200,000 iters, CPU 20)</summary>

| Workload | `aos_kvm` cyc (ns) | `c_kvm` cyc (ns) | `c_noipa_kvm` cyc (ns) | `aos/best_c` | `aos_direct` | `c_direct` | `aos_before_kvm` |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| `null` | 55.7 (36.0) | 55.8 (36.0) | 55.9 (36.1) | 1.00x | 2.7 (1.7) | 3.7 (2.4) | 55.6 (35.9) |
| `cap_check` | 49.1 (31.7) | 53.6 (34.7) | 54.6 (35.3) | 0.92x | 3.7 (2.4) | 4.2 (2.7) | 49.0 (31.7) |
| `frame_alloc_free` | 109.6 (70.8) | 115.4 (74.5) | 109.9 (71.0) | 1.00x | 9.7 (6.3) | 10.1 (6.5) | 109.9 (71.0) |
| `pte_map` | 48.7 (31.5) | 52.2 (33.8) | 62.9 (40.6) | 0.93x | 5.5 (3.6) | 4.5 (2.9) | 48.9 (31.6) |
| `ipc_send_recv` | 97.1 (62.7) | 101.8 (65.8) | 107.2 (69.2) | 0.95x | 5.8 (3.8) | 6.8 (4.4) | 97.1 (62.7) |
| `cap_mint_check_revoke` | 140.8 (90.9) | 143.7 (92.8) | 151.7 (98.0) | 0.98x | 7.9 (5.1) | 9.6 (6.2) | 145.9 (94.3) |

</details>

## Files

| File | Role |
| --- | --- |
| [`kvm_os_bench.c`](kvm_os_bench.c) | VMM and guest: GDT/IDT/TSS, W^X 4-level page tables (`G_PT0` unmapping NULL page `0x0000`, RO+X supervisor code PDEs 2..5, separate RO+X user code PDE 8 and RW+NX user stack PDE 9, CPUID NX check + `EFER.NXE`), strict ELF/PHDR & offset loader, `STAR`/`LSTAR`/`SFMASK`, shared Ring-0 entry stub, Ring-3 loops, host Linux arms, `leaf_security_checks`, trap probes, and differential fuzz |
| [`kvm_c_kernel.h`](kvm_c_kernel.h) | Bare-metal C twin of the Layer-0 leaves and handlers (including symmetric overflow-free bounds, epoch, monotonic `obj_init`, and 32-bit modular ring hardening), built twice: free inlining (`c_kvm`) and the same call boundaries as Alien-S (`c_noipa_kvm`) |
| [`kvm_os_kernels.aln`](kvm_os_kernels.aln) | Typed Alien-S syscall handlers over the S1 Layer-0 leaves, the image emitter, and `xa-os-kvm-dump-mir` (emitting x86-64 and AArch64 MIR dumps for `alien-ir-verify --strict-unpriv`) |
| [`kvm_os_inline.aln`](kvm_os_inline.aln) | AIR-L call-leaf inliner used by the kernel image build (re-verified before codegen) |
| [`../run_kvm_bench.aln`](../run_kvm_bench.aln) | Driver: builds both binaries, pools the samples, checks checksums, prints tables, writes JSON |

## Method

- **Guest paging & loader hardening.** `guest_open` verifies CPUID NX (`0x80000001` EDX bit 20) before calling `KVM_SET_SREGS` with `EFER.NXE` enabled. `guest_tables` explicitly zeroes `PML4`, `PDPT`, and `PD` (keeping unused PDEs `6..7` and `10..15` unmapped), uses a 4 KiB page table `G_PT0` for PDE 0 to unmap physical NULL page `0x0000` and mark supervisor data/tables/stacks RW+NX, maps PDE 1 (exception stack) RW+NX, maps PDEs `2..5` (C and Alien-S Ring-0 code) read-only + executable (hardware W^X), and splits Ring-3 user code (PDE 8, R+X) from the Ring-3 user stack (PDE 9, RW+NX, `G_USER_STACK_TOP = 0x13f0000`). `load_aos` strictly validates ELF64/PHDR fields (`ET_EXEC`, `EM_X86_64`, `PF_R|PF_X`, `p_memsz == p_filesz`) and parses `<symbol> <uint64>\n` offset files via `parse_offset_line` without accepting overflow, duplicates, or out-of-range offsets.
- **One stub for every guest arm.** `SYSCALL` enters `kvm_syscall_entry`, which saves the user stack pointer, switches to the kernel stack, bounds-checks the syscall number and calls the handler through a 64-byte descriptor (handler, then the kernel objects bound to that number as two `(ptr, len)` slices). Only the handler addresses differ between arms. `hw_floor` points `LSTAR` at a bare `SYSRET` to measure the hardware round trip.
- **Same work, same checks.** Every arm runs the same Ring-3 loop and starts from the same kernel state. Its result is the sum of the syscall results folded with an FNV-1a hash of the final state, and all Layer-0 arms must agree. Before timing, `leaf_security_checks` verifies symmetric Layer-0 hardening across Alien-S and C direct leaves (overflow-free id/slot wraparound, monotonic `obj_init` non-resurrection, forged `-1`/zero/negative epoch rejection, 32-bit modular IPC ring wraparound and full/corrupted ring rejection), 200,000 random syscalls with edge-case arguments must hash identically on every direct arm, and two trap probes must stop every arm at the S1 check: `P_SLICE` (short page-table slice, bounds) and `P_U32` (`ku_probe_u32` calling `ipc_ring_push` with `src = 2^32`, out-of-range `u32` store, since ring `head`/`tail` counters now wrap legally modulo `2^32`). Alien-S stops in `rt_prim_oob`, C in `ud2`.
- **Timing.** Guest arms read `RDTSC` in Ring 3 around the loop. Direct-call and Linux arms read `RDTSC` on the host. TSC cycles become ns through `KVM_GET_TSC_KHZ`. Arms are interleaved and rotated each round on one pinned CPU, and the medians pool all processes.
- **Kernel image build & `--strict-unpriv` MIR verification.** `inline-opt-align64` (the default) lowers the Alien-S module, inlines `call-leaf` callees (at most 64 instructions; trap blocks are copied verbatim), runs the AIR-L optimizer, re-runs the privileged AIR verifier and the S1 leaf checks (noguard, no GC values, zero MIR safepoints), applies `xa-os-kvm-opt-ret-fn` (tail-return inlining, post-peephole folding, and `jcc..ret` spacing), and starts each routine on a 64-byte cache-line boundary. `xa-os-kvm-dump-mir` emits both x86-64 and AArch64 MIR for the 28-function K1 module (19 Layer-0 functions + 9 syscall handlers): **27/28** x86-64 (all **9/9** Ring-0 syscall handlers + 18/19 leaves; only the synthetic 8-live-value IPRA test leaf `os_ipra_mix`, which emits a frameless `push r14` save/restore, remains outside x86-64 `--strict-unpriv`) and **28/28** AArch64 pass `alien-ir-verify --strict-unpriv`. `kvm_os_bench.c` sets `aligned(64)` on `KHANDLER` in both C controls, `c_kvm` and `c_noipa_kvm`, so the entry alignment is symmetric. `inline-opt-align` aligns to 16 bytes, and `plain` is the original packed build.
- **Linux analogs.** `getpid` (null), `fcntl(F_GETFD)` (fd-table capability lookup), `mmap`+`munmap` of a populated 4 KiB page (frame alloc/free), `mprotect` of a 4 KiB page (PTE update), `eventfd` write+read (same-thread IPC). The table also lists `clock_gettime` (vDSO and raw syscall) and `pipe2` ping-pong between two processes pinned to the same CPU. These do more work than the Layer-0 handlers: they show the cost of a full Linux entry path, not equivalent kernels.
