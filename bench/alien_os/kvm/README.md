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
  "$WORK/k1" 9 200000 20 "$WORK/results.json" "$WORK/base"
```

The runner needs `gcc`, `timeout`, `build/alien-compiler`, and `build/alien-ir-verify`. Without `/dev/kvm`, the required guest CPU features, or with `ALIEN_KVM_BENCH_NO_KVM=1`, guest arms print `[SKIP]` and direct-call and Linux arms still run. `ALIEN_KVM_BENCH_PROCS` (default 3) sets how many independent VMM processes are pooled. The last optional argument is `plain` for a locally built, verified, un-inlined control, or a directory containing a **trusted** historical image and offsets. The build gate does not retroactively verify an external baseline. The earlier unaligned vs aligned A/B remains at [`../kvm_results.json`](../kvm_results.json).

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

## Local CPU-16 audit

The equal-algorithm audit used `taskset -c 16-19` with CPU 16: three VMM processes, 11 interleaved rounds per process, and 200,000 iterations per round (TSC 1,547,672 kHz). Both Alien-S and C `-O3` execute the exact same `phys_alloc_frame` algorithm (no Alien-S-only handler fast path). Each run verified 28/28 MIR functions on x86-64 and 28/28 on AArch64 under `--strict-unpriv`, passed all 12 trap probes, checked `os_ipra_mix = 114701`, and matched the 200,000-step differential fuzz hash (`5b4d19463b684d1c`). Across three standalone 11-round runs, pooled median TSC cycles per workload iteration (lower is better) were:

- **Quiet run (Run 3, load 6.4, 5/5 functional wins)**:
  - `cap_check`: Alien-S **45.78**; C `-O3` 51.76; C no-IPA 48.63 (`0.941x`).
  - `frame_alloc_free`: Alien-S **103.09**; C `-O3` 104.75; C no-IPA 103.82 (`0.993x`).
  - `pte_map`: Alien-S **46.99**; C `-O3` 53.81; C no-IPA 60.30 (`0.873x`).
  - `ipc_send_recv`: Alien-S **91.55**; C `-O3` 97.16; C no-IPA 93.23 (`0.982x`).
  - `cap_mint_check_revoke`: Alien-S **141.78**; C `-O3` 144.00; C no-IPA 157.32 (`0.985x`).
  - `null` (control): Alien-S 52.08; C `-O3` **50.92**; C no-IPA 51.51 (`1.023x`).
- **Repeatability across runs**: Run 2 also won 5/5 functional workloads across all 3/3 individual processes (`cap_check` **45.85** vs 49.05, `frame_alloc_free` **103.22** vs 104.36, `pte_map` **47.10** vs 53.85, `ipc_send_recv` **92.22** vs 93.82, `cap_mint_check_revoke` **141.75** vs 144.49; `null` 52.00 vs 51.05). Run 1 (under higher host load 10.15) won 4/5 (`cap_check` **48.47** vs 54.34, `pte_map` **48.26** vs 53.21, `ipc_send_recv` **97.39** vs 98.19, `cap_mint_check_revoke` **141.19** vs 144.14), while `frame_alloc_free` trailed at 109.70 vs 105.30/108.56 due to a process-1 page-placement spike (`null` 56.17 vs 55.77). Near-tie `frame_alloc_free` margins remain sensitive to host page placement and background load. Neither [`../kvm_results.json`](../kvm_results.json), [`results.json`](results.json), [`../results.json`](../results.json), nor any SVG was regenerated.

## Files

| File | Role |
| --- | --- |
| [`kvm_os_bench.c`](kvm_os_bench.c) | VMM and guest: strict ELF and offset loader, W^X paging and CPU readback, HLT-only exits, host Linux arms, S1 probes and differential fuzz |
| [`kvm_c_kernel.h`](kvm_c_kernel.h) | Bare-metal C twin built at `-O3` with freely inlined leaves (`c_kvm`) and with leaf call boundaries kept (`c_noipa_kvm`) |
| [`kvm_os_kernels.aln`](kvm_os_kernels.aln) | Typed Alien-S handlers, x86-64 ELF emitter, both MIR dumps, and the verification and byte-binding gate |
| [`kvm_os_inline.aln`](kvm_os_inline.aln) | AIR-L call-leaf inliner used by the kernel image build (re-verified before codegen) |
| [`../run_kvm_bench.aln`](../run_kvm_bench.aln) | Driver: clears stale outputs, stages and publishes verified images, pools samples, checks checksums, and optionally writes JSON |

## Method

- **Guest paging and loader.** The Alien ELF loader accepts a fixed-base `ET_EXEC` or zero-linked `ET_DYN` with an RX load and at most one empty load. It validates ELF/PHDR identity, alignment and overflow-free ranges, checks ordered offsets, and seals a private anonymous RW snapshot as RX. The guest maps validated supervisor image pages at 4 KiB granularity, rejects writable/executable segments and shared RX/RW pages, leaves NULL unmapped, and separates Ring-3 RX code from its RW+NX stack. It requires NX, SMEP and SMAP and reads back `EFER.NXE`, `CR0.WP`, `CR4.SMEP|SMAP` and syscall MSRs. Every IDT trap/exception stub starts with `cld; clac` because IDT gates do not clear `DF` or `AC` (`SFMASK` covers `SYSCALL` only). The VMM accepts only `KVM_EXIT_HLT`; it rejects every `KVM_EXIT_IO` without reading the I/O payload or resuming the guest.
- **One stub for every guest arm.** `SYSCALL` enters `kvm_syscall_entry`, which saves the user stack pointer, switches to the kernel stack, bounds-checks the syscall number and calls the handler through a 64-byte descriptor (handler, then the kernel objects bound to that number as two `(ptr, len)` slices). Only the handler addresses differ between arms. `hw_floor` points `LSTAR` at a bare `SYSRET` to measure the hardware round trip.
- **Same work, same checks.** The Ring-3 loops start from the same state and all implementation arms must agree on return values folded with an FNV-1a hash of the final state. Before timing, both C twins and Alien-S check monotonic epochs and saturation, forged epoch and missing rights rejection, allocator bounds and idempotent double-free, and 32-bit IPC cursor wrap and corruption. `os_ipra_mix` must return `114701`. The direct arms must also agree on 200,000 differential fuzz operations. The bounds and out-of-range `u32` trap probes must stop in `rt_prim_oob` for Alien-S or `ud2` for C. A historical baseline without direct leaf offsets cannot run the `u32` store probe.
- **Timing.** Guest arms read `RDTSC` in Ring 3 around the loop (for `cap_check`, the 8 initial `cap_mint` setup calls run before `RDTSC`, matching the direct-call `prepare_kind()` helper). Direct-call and Linux arms read `RDTSC` on the host. TSC cycles become ns through `KVM_GET_TSC_KHZ`. Arms are interleaved and rotated each round on one pinned CPU, and the medians pool all processes.
- **Kernel image gate.** `alien-ir-verify --strict-unpriv` must report **28/28 functions on x86-64 and 28/28 on AArch64**, with no exclusions (19 Layer-0 routines and nine syscall handlers, including `os_ipra_mix`). On x86-64 the compact callee saves are rewritten as canonical raw frames (rejecting unmatched bare `ret` inside a converted frame) before the MIR is serialized and encoded. Byte-binding certifies exact equality of the verified MIR function bodies together with the trusted encoder's fixed `_start`/`rt_prim_oob` stubs and ELF headers by re-encoding the persisted x86-64 MIR through the trusted encoder and comparing every ELF byte and the complete ordered symbol/offset file, alongside checking the routine inventory on both targets. Missing verification, a nonzero exit, a wrong count, or a binding mismatch prevents publication. Stale `OUT_JSON`, ELF, offsets, and MIR artifacts are unlinked upfront before any skip or failure exit; on success, verified sidecars are published before the ELF. AArch64 is a verification target here, not a KVM timing arm.
- **Code generation.** `inline-opt-align64` inlines small leaves, optimizes and rechecks AIR-L and the S1 invariants, then aligns handler entry points to 64 bytes, matching both C arms. Both Alien-S (`sys_frame_alloc` calling `phys_alloc_frame`) and C `-O3` execute the identical bitmap scan algorithm. The `plain` control keeps leaf calls. Gated x86-64 modes use the standard ABI clobbers modeled by the strict verifier rather than IPRA call masks.
- **Linux analogs.** `getpid` (null), `fcntl(F_GETFD)` (fd-table capability lookup), `mmap`+`munmap` of a populated 4 KiB page (frame alloc/free), `mprotect` of a 4 KiB page (PTE update), `eventfd` write+read (same-thread IPC). The table also lists `clock_gettime` (vDSO and raw syscall) and `pipe2` ping-pong between two processes pinned to the same CPU. These do more work than the Layer-0 handlers: they show the cost of a full Linux entry path, not equivalent kernels.
