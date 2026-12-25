# AlienOS `/dev/kvm` syscall and microkernel benchmark

This benchmark boots a real 64-bit x86-64 guest under Linux KVM and times hardware `SYSCALL`/`SYSRET` round trips from Ring 3 into Ring-0 kernel handlers. The handlers are the Typed Alien-S Layer-0 primitives (bitmap frame allocator, 64-bit PTE codec, `CapSlot` capabilities, bounded IPC ring). They are compared against a bare-metal C (`gcc -O3`) twin and against host Linux syscalls on the same pinned CPU.

To reproduce the fresh pinned CPUs 20-23 standalone run on CPU 20, pool five VMM processes:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
ALIEN_KVM_BENCH_PROCS=5 taskset -c 20-23 ./bench/alien_os/kvm/run_kvm_bench.aln \
  "$WORK/k1" 9 200000 20 "$WORK/results.json"
```

To reproduce the interleaved A/B run with the `aos_before_kvm` comparison column recorded in [`results.json`](results.json), set `BASE` to the full commit ID of [`e90dd0941`](https://github.com/alienlang/alien/commit/e90dd09418a364be27b07c55cacb6a785f0bf05c). Emit the pre-change image (`inline-opt-align64`) into `$WORK/base`, then pass `$WORK/base` as the sixth argument:

```sh
export PATH="$PWD/build:$PATH"
WORK=$(mktemp -d)
mkdir -p "$WORK/base"
{ cat build/xa_compiler_all.aln; printf '\n';
  cat tests/alien_s_os_selftest.aln; printf '\n';
  git show "${BASE:?Set BASE to the pre-change commit ID above}:bench/alien_os/kvm/kvm_os_inline.aln"; printf '\n';
  git show "${BASE:?Set BASE to the pre-change commit ID above}:bench/alien_os/kvm/kvm_os_kernels.aln"; } > "$WORK/base/emit.aln"
./build/alien-compiler --call xa-compile-air-m4b-elf-packed \
  --aln-file-arg "$WORK/base/emit.aln" --out-elf "$WORK/base/emit"
"$WORK/base/emit" --call xa-os-kvm-emit-mode \
  --args "(\"$WORK/base/aos.elf\" \"$WORK/base/offsets.txt\" \"inline-opt-align64\")"

ALIEN_KVM_BENCH_PROCS=5 taskset -c 20-23 ./bench/alien_os/kvm/run_kvm_bench.aln \
  "$WORK/k1" 9 200000 20 "$WORK/results.json" "$WORK/base"
```

The runner needs `gcc`, `timeout`, `build/alien` (compiles the VMM), `build/alien-compiler`, and `build/alien-ir-verify`. Without `/dev/kvm`, the required guest CPU features, or with `ALIEN_KVM_BENCH_NO_KVM=1`, guest arms print `[SKIP]` and direct-call and Linux arms still run. `ALIEN_KVM_BENCH_PROCS` (default 3) sets how many independent VMM processes are pooled. The last optional argument is `plain` for a locally built, verified, un-inlined control, or a directory containing a **trusted** historical image and offsets. The build gate does not retroactively verify an external baseline. The earlier unaligned vs aligned A/B remains at [`../results/kvm_results.json`](../results/kvm_results.json).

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

- **`null`:**
  - **`aos_kvm` cyc (ns):** 55.7 (36.0)
  - **`c_kvm` cyc (ns):** 55.8 (36.0)
  - **`c_noipa_kvm` cyc (ns):** 55.9 (36.1)
  - **`aos/best_c`:** 1.00x
  - **`aos_direct`:** 2.7 (1.7)
  - **`c_direct`:** 3.7 (2.4)
  - **`aos_before_kvm`:** 55.6 (35.9)
- **`cap_check`:**
  - **`aos_kvm` cyc (ns):** 49.1 (31.7)
  - **`c_kvm` cyc (ns):** 53.6 (34.7)
  - **`c_noipa_kvm` cyc (ns):** 54.6 (35.3)
  - **`aos/best_c`:** 0.92x
  - **`aos_direct`:** 3.7 (2.4)
  - **`c_direct`:** 4.2 (2.7)
  - **`aos_before_kvm`:** 49.0 (31.7)
- **`frame_alloc_free`:**
  - **`aos_kvm` cyc (ns):** 109.6 (70.8)
  - **`c_kvm` cyc (ns):** 115.4 (74.5)
  - **`c_noipa_kvm` cyc (ns):** 109.9 (71.0)
  - **`aos/best_c`:** 1.00x
  - **`aos_direct`:** 9.7 (6.3)
  - **`c_direct`:** 10.1 (6.5)
  - **`aos_before_kvm`:** 109.9 (71.0)
- **`pte_map`:**
  - **`aos_kvm` cyc (ns):** 48.7 (31.5)
  - **`c_kvm` cyc (ns):** 52.2 (33.8)
  - **`c_noipa_kvm` cyc (ns):** 62.9 (40.6)
  - **`aos/best_c`:** 0.93x
  - **`aos_direct`:** 5.5 (3.6)
  - **`c_direct`:** 4.5 (2.9)
  - **`aos_before_kvm`:** 48.9 (31.6)
- **`ipc_send_recv`:**
  - **`aos_kvm` cyc (ns):** 97.1 (62.7)
  - **`c_kvm` cyc (ns):** 101.8 (65.8)
  - **`c_noipa_kvm` cyc (ns):** 107.2 (69.2)
  - **`aos/best_c`:** 0.95x
  - **`aos_direct`:** 5.8 (3.8)
  - **`c_direct`:** 6.8 (4.4)
  - **`aos_before_kvm`:** 97.1 (62.7)
- **`cap_mint_check_revoke`:**
  - **`aos_kvm` cyc (ns):** 140.8 (90.9)
  - **`c_kvm` cyc (ns):** 143.7 (92.8)
  - **`c_noipa_kvm` cyc (ns):** 151.7 (98.0)
  - **`aos/best_c`:** 0.98x
  - **`aos_direct`:** 7.9 (5.1)
  - **`c_direct`:** 9.6 (6.2)
  - **`aos_before_kvm`:** 145.9 (94.3)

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
- **Repeatability across runs**: Run 2 also won 5/5 functional workloads across all 3/3 individual processes (`cap_check` **45.85** vs 49.05, `frame_alloc_free` **103.22** vs 104.36, `pte_map` **47.10** vs 53.85, `ipc_send_recv` **92.22** vs 93.82, `cap_mint_check_revoke` **141.75** vs 144.49; `null` 52.00 vs 51.05). Run 1 (under higher host load 10.15) won 4/5 (`cap_check` **48.47** vs 54.34, `pte_map` **48.26** vs 53.21, `ipc_send_recv` **97.39** vs 98.19, `cap_mint_check_revoke` **141.19** vs 144.14), while `frame_alloc_free` trailed at 109.70 vs 105.30/108.56 due to a process-1 page-placement spike (`null` 56.17 vs 55.77). Near-tie `frame_alloc_free` margins remain sensitive to host page placement and background load. Neither [`../results/kvm_results.json`](../results/kvm_results.json), [`results.json`](results.json), [`../results/results.json`](../results/results.json), nor any SVG was regenerated.

## K1 KVM hardening and paired verification

Run the standalone K1 security and parity regression suite from the repository root (`--require-kvm` fails closed if any KVM check skips; a host without CPUID UMIP reports the UMIP witness as an explicit host-feature `[SKIP]` instead of failing):

```sh
taskset -c 24-27 ./build/alien-run --lib-dir lib tests/os/run_os_kvm_test.aln --require-kvm
```

It passes 34/34 checks with 0 skips on a UMIP-capable KVM host:

- **Fail-closed MIR build gate ([`kvm_build.aln`](kvm_build.aln), [`kvm_os_kernels.aln`](kvm_os_kernels.aln))**: 28/28 x86-64 (2,151 insts) and 28/28 AArch64 (1,930 insts) `--strict-unpriv` MIR through `build/alien-ir-verify`, structural S-expression dump parsing, exact `.globl`/`.type`/`.set` export parity of `aos.S` against the emitted `aos.elf.map` with unique, strictly increasing in-blob offsets, and `offsets.txt` equal to the map plus one `end` offset. `--check-mir` rejects 17/17 tampered MIR/wrapper/map/offsets/blob/verifier sets (with the alias-mutation precondition checked), and the build removes stale regular files and dangling symlinks and fails closed on a directory blocker. [`kvm_aos_link_probe.aln`](../../../tests/os/kvm_aos_link_probe.aln) links `aos.S` and calls the routines through their 28 exported symbols (including the `rt_prim_oob` exit 99).
- **Pre-`/dev/kvm` loaders, port policy and CLI ([`kvm_vmm_load.aln`](kvm_vmm_load.aln), [`kvm_policy.aln`](kvm_policy.aln), [`kvm_policy_probe.aln`](../../../tests/os/kvm_policy_probe.aln))**: 48/48 malformed `--kernel` images are rejected with exit `1` (never `77`) under `--kvm-dev /nonexistent`, including W+X, a same-page 4 KiB W^X conflict (precondition checked with exact integer page floors), PA 0, reserved low and high regions, RAM wrap, `p_offset + p_filesz` and `p_paddr + p_memsz` overflow, bad alignment and congruence, non-identity, unsorted or overlapping loads, an uncovered `e_entry`, `PT_TLS`, an executable stack, corrupted, mismatched, missing or duplicate `.k1_layout` (also with `sh_offset` 0), one flipped text byte, bad ELF headers, truncation, a `mkfifo` FIFO, a directory, an empty and a missing file; 7/7 malformed Alien-S images and offsets sidecars are rejected the same way, and offsets symbols may have 127 bytes but not 128. 37/37 invalid CLI invocations exit `2` with `Usage:`, 10/10 unavailable-KVM invocations of KVM-only modes exit `77` (`EXIT_NO_KVM`), and bench mode without KVM still skips only the guest arms. The strict Alien probe links the VMM's own `kvm_vmm.o` and tests all 65,536 ports, every direction and width byte, payload bounds, CLI parsing and page rounding against the host `struct kvm_run`. Its C ABI adapter refuses `-DNDEBUG`. Live, 4/4 disallowed guest I/O exits (port `0x80`, `outw`, `inb`, `outl`) stop the VM, and the one modeled `outb 0xe9` resumes it.
- **`--timeout`**: runs that would take minutes exit `124` with exactly one message, with `--no-kvm`, in KVM bench mode (both also with `SIGALRM` inherited blocked) and during the guest workloads. With faults injected by `strace`, an alarm during a Linux operation publishes no sample for it, and a failing `setitimer` disarm exits `1` (or `124` when the timeout expired by then) and never prints `ok`, also when alarms arrive during cleanup.
- **Guest x86-64 witnesses**: the live boot probe attests SREGS, MSRs and the 32 gates; the Ring-3 flag-leak witness reports `dirty_traps=3 flag_leaks=0` across raw `IA32_FMASK` SYSCALL entry, `#UD` and `#PF` (error 5 at `CR2 = 0x4000`), with `idt_vectors=32 smep=1 smap=1`; the Ring-3 UMIP witness reports `umip=1 umip_gp=1 umip_vec=13` (`sgdt` raises `#GP`). With CPUID SMAP masked, the guest halts with diagnostic 49 before `lidt` (no IDT activated, `CR4.SMEP|SMAP` clear, no triple fault). `--kernel` on the VMM's own ELF reproduces the identical witness line and the identical parity line.
- **Functional parity**: all 6 workloads agree with the `c_direct` oracle across the Alien-S and both C `-O3` arms in KVM and as direct calls, with 12/12 S1 trap probes, 200,000 differential fuzz steps (`5b4d19463b684d1c`) and `os_ipra_mix = 114701`, and one bench round attests the vCPU again after timing.

The hardening does not change any timed instruction: `aos.elf` and `offsets.txt` are byte-identical to those at [`0dfcaeaa0`](https://github.com/alienlang/alien/commit/0dfcaeaa012e30346257eddd516c37b2ca2b42d6), the hot `kvm_syscall_entry` and `kvm_raw_entry` paths keep the same instructions (only their cold exit branches moved), the Ring-3 loops are unchanged, and the new boot, exit and trap code lives in `.text.unlikely` so the C handlers keep their previous distance behind the 4 KiB-aligned stubs (for example `sys_null_inl` at `+0x300`). Both arms keep the identical algorithm and security checks.

Paired A/B ([`hardening_ab.json`](hardening_ab.json), raw samples included): 5 VMM processes per side in ABBA order, each 11 interleaved rounds x 200,000 iterations on CPU 24 (affinity `24-27`, AMD EPYC-Genoa, TSC 1,547,672 kHz), before = `kvm_os_bench.c` at [`0dfcaeaa0`](https://github.com/alienlang/alien/commit/0dfcaeaa012e30346257eddd516c37b2ca2b42d6). Pooled median TSC cycles per iteration, `[p25..p75]`, before vs after:

- `null`: `aos_kvm` 53.23 `[51.49..56.94]` vs 51.66 `[50.94..53.15]`; `c_kvm` 52.22 `[51.05..56.14]` vs 51.02 `[50.28..52.52]`; `hw_floor` 46.54 vs 46.21; `aos/best_c` `1.019x` vs `1.013x` (the identical-`31 c0 c3` control).
- `cap_check`: `aos_kvm` 47.27 `[45.63..48.89]` vs 45.74 `[45.31..47.05]`; best C (`c_noipa_kvm`) 50.11 `[48.54..54.88]` vs 48.63 `[48.08..51.70]`; `0.943x` vs `0.941x`.
- `frame_alloc_free`: `aos_kvm` 104.11 `[103.06..109.80]` vs 103.58 `[102.81..104.77]`; best C (`c_noipa_kvm`) 105.48 `[103.54..108.84]` vs 103.82 `[103.11..105.04]`; `0.987x` vs `0.998x`.
- `pte_map`: `aos_kvm` 48.05 `[46.68..49.08]` vs 47.06 `[46.62..48.51]`; best C (`c_kvm`) 53.46 `[51.62..54.40]` vs 51.74 `[49.65..52.99]`; `0.899x` vs `0.910x`.
- `ipc_send_recv`: `aos_kvm` 93.94 `[92.21..97.69]` vs 92.09 `[91.62..93.38]`; best C (`c_noipa_kvm`) 97.13 `[93.18..99.93]` vs 93.14 `[92.37..98.82]`; `0.967x` vs `0.989x`.
- `cap_mint_check_revoke`: `aos_kvm` 140.83 `[139.41..142.95]` vs 142.15 `[140.41..143.31]`; best C (`c_kvm`) 143.67 `[141.91..144.60]` vs 143.63 `[142.19..144.80]`; `0.980x` vs `0.990x`.

All 5 functional workloads stay below `1.000x` after the hardening. Every before/after IQR pair overlaps. The `-0.5%` to `-4.5%` drops shared by the Alien-S and both C KVM arms track the 1-minute host load falling from 9.25 to 5.44 during the run (ABBA ordering balances but cannot cancel a monotone trend) and are not a code speedup. Direct-call Alien-S arms moved by at most `0.41%`; C direct calls moved with code placement (`c_direct` `null` 2.65 to 3.66 cycles, already bimodal before with IQR `2.61..3.65`; `cap_check` -11.5%, `pte_map` -6.7%). Neither [`results.json`](results.json), [`../results/results.json`](../results/results.json), [`../results/kvm_results.json`](../results/kvm_results.json), nor any SVG was regenerated.

## Files

- **Host VMM in Typed Alien-S** (one module, concatenated in this order by [`kvm_build.aln`](kvm_build.aln)):
  - **[`kvm_policy.aln`](kvm_policy.aln):** `KVM_EXIT_IO` port/direction/width rules, overflow-safe `kvm_run` payload bounds, strict CLI values, page rounding
  - **[`kvm_vmm_sys.aln`](kvm_vmm_sys.aln):** Shared arena layout, message table, text output, error convention, `--timeout` alarm, small syscall helpers
  - **[`kvm_vmm_load.aln`](kvm_vmm_load.aln):** Strict CLI, process setup, pre-`/dev/kvm` validate-then-copy ELF64 loader (embedded image or `--kernel`), Alien-S image and offsets loader
  - **[`kvm_vmm_guest.aln`](kvm_vmm_guest.aln):** W^X paging, GDT/TSS/IDT, vCPU SREGS/MSR setup and attestation, `KVM_RUN` loop with the fail-closed I/O policy, workload runs, Ring-3 witnesses
  - **[`kvm_vmm_bench.aln`](kvm_vmm_bench.aln):** The step machine: S1 trap probes, table-driven leaf checks, differential fuzz, checksum parity, timed rounds, host Linux arms, report
- **[`kvm_os_bench.c`](kvm_os_bench.c):** Guest side and C boundary (507 lines, down from 2,530 when it also held the host VMM): the guest stubs as top-level `__asm__` (Ring-0 entry, traps, boot gate and I/O probes, Ring-3 loops and witnesses), the `.k1_layout` record, the rival [`kvm_c_kernel.h`](kvm_c_kernel.h) compiled twice at `-O3`, and what Typed Alien-S cannot express on Linux yet (indirect calls, each through its callee's exact prototype, and their timed loop, `RDTSC`, the vDSO clock, signal handlers, `strerror`, slices from mapped addresses)
- **[`kvm_policy.h`](kvm_policy.h):** C ABI of `kvm_policy.aln` for the policy probe, with the same declarations as the generated `kvm_vmm.h`
- **[`kvm_policy_probe.aln`](../../../tests/os/kvm_policy_probe.aln):** Shared K1/K3/K4 host policy tests with unconditional checks.
- **[`kvm_build.aln`](kvm_build.aln):** Standalone gated build, `--vmm-only WORKDIR` (the verified VMM alone) and `--check-mir WORKDIR [VERIFIER]` gate: 28/28 x86-64 and 28/28 AArch64 `--strict-unpriv` MIR, `aos.S`/`aos.elf.map`/`offsets.txt` parity, stale-output cleanup
- **[`kvm_aos_link_probe.aln`](../../../tests/os/kvm_aos_link_probe.aln):** Checks linked `aos.S` symbols against the map, calls leaves and handlers, and triggers the checked-store trap in a separate process.
- **[`kvm_c_kernel.h`](kvm_c_kernel.h):** Bare-metal C twin built at `-O3` with freely inlined leaves (`c_kvm`) and with leaf call boundaries kept (`c_noipa_kvm`)
- **[`kvm_os_kernels.aln`](kvm_os_kernels.aln):** Typed Alien-S handlers, x86-64 ELF emitter, both MIR dumps, routine map and export wrapper, and the verification and byte-binding gate
- **[`kvm_os_inline.aln`](kvm_os_inline.aln):** AIR-L call-leaf inliner used by the kernel image build (re-verified before codegen)
- **[`../run_kvm_bench.aln`](../run_kvm_bench.aln):** Driver: clears stale outputs, stages and publishes verified images, pools samples, checks checksums, and optionally writes JSON
- **[`../../../tests/os/run_os_kvm_test.aln`](../../../tests/os/run_os_kvm_test.aln):** Standalone K1 hardening and functional regression suite (`--require-kvm`)

## Method

- **C boundary.** [`kvm_os_bench.c`](kvm_os_bench.c) calls the exported leaf `k1_step` in a loop. Each step returns the one operation C must do next: make one typed call, read `RDTSC`, look up `strerror`, install the `SIGALRM` handler, or time a loop. All other control flow, every system call and all state checks are Typed Alien-S, verified by `alien-ir-verify --strict-unpriv --allow-syscall --allow-static-mut --target x86-64-linux` on both the MIR and the object. The guest bytes and both C arms are unaffected: they still come from the same assembly and the same `kvm_c_kernel.h` with the same `gcc -O3` flags. Sanitizer builds skip the guest arms because Ring-0 code cannot call a sanitizer runtime; a trap-only build has none, so `clang -fsanitize=function -fsanitize-trap=function -DKVM_SANITIZED=0` checks every indirect call with the guest arms on.
- **`--timeout`.** Only this option handles `SIGALRM` (otherwise an inherited `alarm(2)` keeps its default action). The first alarm sets `immediate_exit`, so `KVM_RUN` returns; the VMM checks for expiry after every step and guest run and before any result line, and exits `124`. If a step takes one more second, a second alarm ends the process. The timer stops before the final result line and before cleanup. If it cannot be stopped, the VMM blocks `SIGALRM`, reports `setitimer` and exits `1` instead of publishing success.
- **Guest paging and loaders.** Every image is validated before `/dev/kvm` is opened. The Alien ELF loader accepts a fixed-base `ET_EXEC` or zero-linked `ET_DYN` with an RX load and at most one empty load. It validates ELF/PHDR identity, alignment and overflow-free ranges, checks ordered offsets, and seals a private anonymous RW snapshot as RX. The guest supervisor is the VMM's own non-PIE image. A validate-then-copy ELF64 loader plans it from the embedded (live) program headers or from an on-disk `--kernel` copy read through `O_NONBLOCK` regular-file checks (a FIFO is refused without blocking). It enforces overflow-safe `p_offset + p_filesz` and `p_paddr + p_memsz`, identity linking, PA 0 and reserved-region disjointness (only the `0x400000..0x800000` image window), sorted non-overlapping spans, 4 KiB page-level W^X, no `PT_TLS` or executable stack, and a file-backed executable `e_entry`. A `--kernel` image must also carry a `.k1_layout` record equal to the running VMM's, the same `PT_LOAD` spans, and byte-identical read-only and executable segments, because the guest enters the supervisor code at the VMM's link addresses. Only the validated plan is copied into guest RAM. The guest maps validated supervisor image pages at 4 KiB granularity, leaves NULL unmapped, and separates Ring-3 RX code from its RW+NX stack.
- **Guest CPU hardening and attestation.** The host requires NX, SMEP and SMAP in `KVM_GET_SUPPORTED_CPUID` before it writes the IDT, and starts the vCPU with no IDT and without `CR4.SMEP|SMAP|UMIP`. `kvm_kstart` checks its own CPUID for SMEP and SMAP (and UMIP when advertised), enables `CR4.SMEP|SMAP[|UMIP]`, and only then activates the 32-gate IDT with `lidt`. That gate path runs no `clac` and touches no stack, so a vCPU without SMAP halts with diagnostic 49 (written to the modeled port) instead of triple-faulting. All 32 exception stubs (vectors `0..31`) start with unconditional `cld; clac` because IDT gates do not clear `DF` or `AC` (`SFMASK` covers `SYSCALL` only), push a uniform frame, reload canonical CPL0 data and stack segments, classify Ring-3 (`CS 0x2b`) and CPL0 faults (anything else is an unexpected trap), and consume the single-use continuation that `kvm_kstart` arms; every halt path consumes it and the host checks it is spent. After a boot run, after witnesses, and after the timed rounds, the VMM attests `CR0.PG|WP|PE`, `CR4.PAE|SMEP|SMAP[|UMIP]`, `EFER.SCE|LME|LMA|NXE`, `CR3`, `IDTR`, `GDTR`, a CPL0 `CS`/`SS` halt, the 32 gates (DPL0 interrupt gates whose stubs start with `cld; clac`), and `STAR`, `LSTAR`, `CSTAR`, `SFMASK` and `SYSENTER_*` with `KVM_GET_SREGS`/`KVM_GET_MSRS` and poisoned readback slots. Every SYSCALL exit path records the raw CPL0 `RFLAGS` before any `cld`/`clac`, and each run fails if `AC` or `DF` survived `IA32_FMASK`.
- **I/O exits.** HLT ends each run. The only modeled port is a one-byte `OUT` to `0xe9` (supervisor diagnostics); [`kvm_policy.aln`](kvm_policy.aln) rejects any other port, `IN`, or width/count before the payload is touched, then bounds the payload inside the `kvm_run` mapping (64-bit `size * count`) before reading the byte and resuming. Ring-3 port I/O always faults (no TSS I/O bitmap).
- **One stub for every guest arm.** `SYSCALL` enters `kvm_syscall_entry`, which saves the user stack pointer, switches to the kernel stack, bounds-checks the syscall number and calls the handler through a 64-byte descriptor (handler, then the kernel objects bound to that number as two `(ptr, len)` slices). Only the handler addresses differ between arms. `hw_floor` points `LSTAR` at a bare `SYSRET` to measure the hardware round trip.
- **Same work, same checks.** The Ring-3 loops start from the same state and all implementation arms must agree on return values folded with an FNV-1a hash of the final state. Before timing, both C twins and Alien-S check monotonic epochs and saturation, forged epoch and missing rights rejection, allocator bounds and idempotent double-free, and 32-bit IPC cursor wrap and corruption. `os_ipra_mix` must return `114701`. The direct arms must also agree on 200,000 differential fuzz operations. The bounds and out-of-range `u32` trap probes must stop in `rt_prim_oob` for Alien-S or `ud2` for C. A historical baseline without direct leaf offsets cannot run the `u32` store probe.
- **Timing.** Guest arms read `RDTSC` in Ring 3 around the loop (for `cap_check`, the 8 initial `cap_mint` setup calls run before `RDTSC`, matching the direct-call step `k1_mint`). Direct-call and Linux arms read `RDTSC` on the host. TSC cycles become ns through `KVM_GET_TSC_KHZ`. Arms are interleaved and rotated each round on one pinned CPU, and the medians pool all processes.
- **Kernel image gate.** `alien-ir-verify --strict-unpriv` must report **28/28 functions on x86-64 and 28/28 on AArch64**, with no exclusions (19 Layer-0 routines and nine syscall handlers, including `os_ipra_mix`). On x86-64 the compact callee saves are rewritten as canonical raw frames (rejecting unmatched bare `ret` inside a converted frame) before the MIR is serialized and encoded. Byte-binding certifies exact equality of the verified MIR function bodies together with the trusted encoder's fixed `_start`/`rt_prim_oob` stubs and ELF headers by re-encoding the persisted x86-64 MIR through the trusted encoder and comparing every ELF byte and the complete ordered symbol/offset file, alongside checking the routine inventory on both targets. The emitter also writes `aos.elf.map` (one `name offset` line per routine) and an `aos.S` wrapper that `.incbin`s the unmodified `aos.elf` and exports every routine with `.globl`/`.type`/`.set`; both are rebound against the re-encoded labels, and [`kvm_build.aln`](kvm_build.aln) `--check-mir` checks structural dump parsing, the exact 28-routine inventory on both targets, wrapper export parity against the map with unique, strictly increasing in-blob offsets, and that `offsets.txt` is the map plus one `end` offset. Missing verification, a nonzero exit, a wrong count, or a binding mismatch prevents publication. Stale `OUT_JSON`, ELF, offsets, and MIR artifacts are unlinked upfront before any skip or failure exit; on success, verified sidecars are published before the ELF. AArch64 is a verification target here, not a KVM timing arm.
- **Code generation.** `inline-opt-align64` inlines small leaves, optimizes and rechecks AIR-L and the S1 invariants, then aligns handler entry points to 64 bytes, matching both C arms. Both Alien-S (`sys_frame_alloc` calling `phys_alloc_frame`) and C `-O3` execute the identical bitmap scan algorithm. The `plain` control keeps leaf calls. Gated x86-64 modes use the standard ABI clobbers modeled by the strict verifier rather than IPRA call masks.
- **Linux analogs.** `getpid` (null), `fcntl(F_GETFD)` (fd-table capability lookup), `mmap`+`munmap` of a populated 4 KiB page (frame alloc/free), `mprotect` of a 4 KiB page (PTE update), `eventfd` write+read (same-thread IPC). The table also lists `clock_gettime` (vDSO and raw syscall) and `pipe2` ping-pong between two processes pinned to the same CPU. These do more work than the Layer-0 handlers: they show the cost of a full Linux entry path, not equivalent kernels.
