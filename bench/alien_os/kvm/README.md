# AlienOS `/dev/kvm` syscall and microkernel benchmark

This benchmark boots a real 64-bit x86-64 guest under Linux KVM and times hardware `SYSCALL`/`SYSRET` round trips from Ring 3 into Ring-0 kernel handlers. The handlers are the Typed Alien-S Layer-0 primitives (bitmap frame allocator, 64-bit PTE codec, `CapSlot` capabilities, bounded IPC ring). They are compared against a bare-metal C (`gcc -O3`) twin and against host Linux syscalls on the same pinned CPU.

To reproduce the [recorded A/B](../kvm_results.json), emit the unaligned `inline-opt` image for `BASELINE_WORK`, then pool five VMMs with all arms pinned to CPU 36:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
BASELINE_WORK="$WORK/legacy"
mkdir "$BASELINE_WORK"
for source in src/xa_compiler_all.aln tests/alien_s_os_selftest.aln \
  bench/alien_os/kvm/kvm_os_inline.aln bench/alien_os/kvm/kvm_os_kernels.aln; do
  cat "$source"
  printf '\n'
done > "$WORK/emit.aln"
./build/alien-compiler --call xa-compile-air-m4b-elf-packed \
  --aln-file-arg "$WORK/emit.aln" --out-elf "$WORK/emit"
"$WORK/emit" --call xa-os-kvm-emit-mode \
  --args "(\"$BASELINE_WORK/aos.elf\" \"$BASELINE_WORK/offsets.txt\" \"inline-opt\")"
ALIEN_KVM_BENCH_PROCS=5 taskset -c 36-39 ./bench/alien_os/run_kvm_bench.aln \
  "$WORK/ab" 9 200000 36 "$WORK/kvm_results.json" "$BASELINE_WORK"
```

It needs `gcc` (the VMM and the C arms), `timeout`, and `build/alien-compiler`. Without `/dev/kvm`, or with `ALIEN_KVM_BENCH_NO_KVM=1`, the guest arms print `[SKIP]` and the direct-call and Linux arms still run. `ALIEN_KVM_BENCH_PROCS` (default 3) sets how many independent VMM processes are pooled. The last optional argument is `plain` for the un-inlined baseline or a directory containing another image and offsets. In the [recorded A/B](../kvm_results.json) the extra arm was the prior `inline-opt` image, without alignment.

On the recorded Genoa run, `cap_check` dropped from 36.46 ns unaligned to 33.42 ns aligned, versus 33.59 ns for the fastest C arm. An earlier run without the legacy arm had Alien-S slightly behind, so treat it as near parity, not a repeatable win. Four of five functional workloads beat the faster C control in this run; C won `cap_mint_check_revoke` (92.03 ns vs 94.04 ns). The `null` round-trip control is not one of the five and was also slower than C.

## Files

| File | Role |
| --- | --- |
| [`kvm_os_bench.c`](kvm_os_bench.c) | VMM and guest: GDT/IDT/TSS, 4-level page tables (supervisor kernel pages, one user page), `STAR`/`LSTAR`/`SFMASK`, the shared Ring-0 entry stub, the Ring-3 loops, host Linux arms, trap probes and the differential fuzz |
| [`kvm_c_kernel.h`](kvm_c_kernel.h) | Bare-metal C twin of the Layer-0 leaves and handlers, built twice: free inlining (`c_kvm`) and the same call boundaries as Alien-S (`c_noipa_kvm`) |
| [`kvm_os_kernels.aln`](kvm_os_kernels.aln) | Typed Alien-S syscall handlers over the S1 Layer-0 leaves, and the image emitter |
| [`kvm_os_inline.aln`](kvm_os_inline.aln) | AIR-L call-leaf inliner used by the kernel image build (re-verified before codegen) |
| [`../run_kvm_bench.aln`](../run_kvm_bench.aln) | Driver: builds both binaries, pools the samples, checks checksums, prints tables, writes JSON |

## Method

- **One stub for every guest arm.** `SYSCALL` enters `kvm_syscall_entry`, which saves the user stack pointer, switches to the kernel stack, bounds-checks the syscall number and calls the handler through a 64-byte descriptor (handler, then the kernel objects bound to that number as two `(ptr, len)` slices). Only the handler addresses differ between arms. `hw_floor` points `LSTAR` at a bare `SYSRET` to measure the hardware round trip.
- **Same work, same checks.** Every arm runs the same Ring-3 loop and starts from the same kernel state. Its result is the sum of the syscall results folded with an FNV-1a hash of the final state, and all Layer-0 arms must agree. Before timing, 200000 random syscalls with edge-case arguments must hash identically on every direct arm, and two trap probes must stop every arm at the S1 check: a short page-table slice (bounds) and a ring tail at 2^32-1 (u32 store range). Alien-S stops in `rt_prim_oob`, C in `ud2`.
- **Timing.** Guest arms read `RDTSC` in Ring 3 around the loop. Direct-call and Linux arms read `RDTSC` on the host. TSC cycles become ns through `KVM_GET_TSC_KHZ`. Arms are interleaved and rotated each round on one pinned CPU, and the medians pool all processes.
- **Kernel image build.** `inline-opt-align64` (the default) lowers the Alien-S module, inlines `call-leaf` callees (at most 64 instructions; trap blocks are copied verbatim), runs the AIR-L optimizer, re-runs the privileged AIR verifier and the S1 leaf checks (noguard, no GC values, zero MIR safepoints), and starts each routine on a 64-byte cache-line boundary. `kvm_os_bench.c` sets `aligned(64)` on `KHANDLER` in both C controls, `c_kvm` and `c_noipa_kvm`, so the entry alignment is symmetric. `inline-opt-align` aligns to 16 bytes, and `plain` is the original packed build.
- **Linux analogs.** `getpid` (null), `fcntl(F_GETFD)` (fd-table capability lookup), `mmap`+`munmap` of a populated 4 KiB page (frame alloc/free), `mprotect` of a 4 KiB page (PTE update), `eventfd` write+read (same-thread IPC). The table also lists `clock_gettime` (vDSO and raw syscall) and `pipe2` ping-pong between two processes pinned to the same CPU. These do more work than the Layer-0 handlers: they show the cost of a full Linux entry path, not equivalent kernels.
