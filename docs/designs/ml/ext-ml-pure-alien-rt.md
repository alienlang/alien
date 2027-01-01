# Pure-Alien `alien-ml-rt` Design: A Native Runtime Under `ext/ml/rt_aln/`

**Status:** v11. Draft v9 merged after its Round 6 review, and v10 set the export contract at `93` symbols and
named the nine C-family files that outlive the cutover. V11 retires the source-size budgets as phase gates and
records the Phase 3 build-system cutover that's now under way. It changes no runtime contract, and it doesn't
move either default artifact.
**Scope:** `ext/ml/rt_aln/`, `tests/ml/rt_aln/`, the build rules that produce both artifacts, and the legacy
files the cutover deletes.
**Baseline:** `5d0a3379aa`, counted as section 1.2 describes.
**Landed snapshot:** `68ebb2edf0`. Statements tied to that snapshot still describe that commit, and section 2
lists which paths exist there. Where v11 gives a current count or a current build result, it says so, because
`ffi/`, `wire/` and `bridge/` have landed since the snapshot and the runtime hasn't stopped growing.
**Companions:** [design review](../../design-review.md), [Pure-Alien GPU stack](alien-pure-aln-gpu-design.md),
[hosted daemon prototype](daemon-control-plane-aln-proto.md), [ML internals](../../internals/ml-internals.md).

Leaf families may land before this doc passes only behind `cpu/rt_iface.aln`, a temporary adapter that ships
in neither artifact. This contract wins wherever the two differ. Before Phase 1 exits, the adapter re-exports
`core/` and `wire/`: the 32,768 slot table and seeded generation handles replace its own,
`verb-register-prefix!` goes away, and tag dispatch replaces stored handler closures. A family that needs a
driver takes it as a function argument and never stores it in a struct or map. Spikes may run
in scratch or on topic branches that never merge, and their results come back here as evidence, including
the ones that didn't go well.

## At a Glance

- **One native runtime replaces three copies of the same logic, and it isn't smaller.** The C host, its C-ABI
  leaf mirrors and the C-emitting suites that restate that ABI give way to `ext/ml/rt_aln/`, which held `455`
  `.aln` and `.als` files at `268,717` lines when I measured it at
  `4dc8667f2e`, with `386` files at `344,247` lines under `tests/ml/rt_aln/`.
  The tree has kept growing since, so those counts belong to that commit rather than to whichever one you're
  reading this on. Deleting the legacy side is
  still worth doing because the packing, the mirrors and their tests go away with it, but nobody should sell
  this cutover as a line-count win.
- **The `35K` and `25K` budgets no longer stop a phase.** At that same commit, production was `7.7x` the old
  ceiling and tests were `13.8x` theirs, so keeping either number as a gate would only have kept the C
  runtime alive while the tree
  carried both implementations. V11 retires them and keeps the counting rules, because the manifest still has
  to say exactly what the deletion takes and what stays. Section 1.2 keeps the original ratios as history
  rather than quietly redefining the denominator.
- **Phase 3 build work is active, and the defaults haven't moved.** `ext/ml/` holds `188` C-family files
  (`.c`, `.cpp`, `.h` and `.m`), of which section 7.1 keeps nine, so `179` of them are in the bulk deletion set
  beside the leaf mirrors and their suites. The cutover checker doesn't agree with that number yet. Its
  `--report` says `legacy_c files=183`, because `retained_sdk` in `tools/scripts/check-ml-phase3-cutover.aln`
  holds only the five SDK adapter files, and the four headers section 7.1 also keeps are still in its
  `legacy_c` class: the three public C API headers `rt_ffi_api.h`, `rt_dlpack.h` and `rt_dw_stream.h`, plus the
  held Blackwell header `rt_cuda_flash_fa4_sm100.h`. Those four are the whole difference, which is why section
  7.1 says the checker has to learn them. Explicit Pure Alien targets now build beside the default artifacts
  instead of overwriting them, because the daemon still serves the CPU backend only and the shared library
  still fails its link closed on exports that don't exist yet. Section 7 has the order, and none of its parity,
  memory, performance or hardware gates went away with the size budget.
- **Flat foreign state, not heap state.** Everything that outlives one call lives in `malloc` memory behind
  named locks, anchored by a small Typed Alien-S object, because each OS thread owns a private GC heap and
  the only GC-rooted handles stop at `62` per thread.
- **The same bytes for clients.** The `V1` protocol, the shared-memory ring, the CLI, the environment, and
  both C API result channels keep today's behavior, and differential tests compare replies, tensor bytes,
  and session state rather than text alone.

Two limits belong up front. The compiler can't yet guard a mapping, gate an attach-in-progress fork, call a
driver function pointer from Typed Alien-S, or export the DW stream ABI, so section 3.6 names one Tier-3
compiler and runtime prerequisite that gates the Phase 1 shared-library cutover. Vulkan and Metal also stay
behind five thin C and Objective-C SDK adapter files; for Metal the reason is that `MTLSize` crosses Objective-C
methods by value. Calling either limit solved in Pure Alien today would be false, and section 1.5 says exactly
which pieces a spike did prove.

## 1. Goal and Scope

### 1.1 What the new runtime replaces

The legacy stack keeps three copies of much of the same logic, and that is the real problem this design
fixes. The C host validates a verb, a freestanding leaf plans it again across a C ABI, and a C-emitting
test re-states the ABI a third time to check the first two.

- **Legacy C and header host:** `167` files in the program inventory, about `115K` lines. This covers
  `alien_ml_rt.c`, `alien_ml_rt_lib.c`, `alien_ml_dlpack.c`, `rt_common.h`, and the verb, plan, CPU, CUDA,
  distributed, and IO headers the two binaries include.
- **Obsolete C-ABI leaf mirrors:** `161` leaf files, plus `build_fs_leaf_obj.aln` and
  `build_rt_lib_leaves.aln`, about `124K` lines. Their logic is worth keeping, but their shape isn't.
  Freestanding leaves can't hold state, allocate, or call another module, so every verb pays for flat
  argument packing on both sides.
- **Companion leaf-ABI test suites:** `110` suites that emit C into strings and compile it, about `116K`
  lines. They mostly test the packing, which stops existing once the runtime is one program.

Together that's about `355K` lines. The replacement is one native runtime under `ext/ml/rt_aln/` that uses
the `112` top-level `--caps none` GIR-to-PTX emitters in the program inventory as ordinary Alien functions.

### 1.2 Baseline audit and counting rules

Physical lines at the baseline don't match the planning inventory, because the inventory counts program
scope while a glob counts whatever sits on disk. Phase 1 therefore generates and reviews the baseline
manifest before any sizing decision depends on it, rather than waiting for Phase 3.

- `ext/ml/` holds `173` root C and header files at `142,521` lines, or `170` files at `141,086` lines once
  the three mock driver libraries come out. Subdirectories add `16` C and header files at `3,633` lines
  plus one `.cpp` file at `104` lines, and `rt_metal_ops.m` adds `722` lines of Objective-C.
- The literal `*_leaves.aln` pattern matches `125` files under `ext/ml/`. The broader `*_leaves*.aln` glob
  matches `166` files at `122,970` lines, and the two builders add `2,695` lines.
- `ext/ml/kernels/` held `277` `emit_*.aln` files at the baseline, `273` of them using explicit `any`.
  `emit_ml_ptx.aln` emits `69` headers and `emit_ml_ptx_w3e.aln` emits `29`, for `93` unique PTX headers.
  Topic-folder moves since then changed paths (`emit_ml_ptx_w3e.aln` now sits in `emit_llm_mods/`), which is
  exactly why the manifest carries paths and the gates don't.
- Under `tests/ml/`, `126` suites both reference a leaf object and emit C, at `132,006` lines. The manifest
  pins the selection predicate, so that count becomes reproducible instead of approximate.

The same count at the landed snapshot shows that the legacy side hasn't shrunk yet, because the new runtime lands
beside it:

- **Legacy:** `173` root C and header files at `142,069` lines, `165` non-builder leaf files plus the two builders
  (`166` leaf-pattern files at `124,672` lines including `build_rt_lib_leaves.aln` at `819` lines, and `2,817` lines
  across the two builders).
- **New production:** `183` `.aln` and `.als` files at `132,991` lines under `ext/ml/rt_aln/`.
- **New tests:** `135` files at `108,361` lines under `tests/ml/rt_aln/`, against the `25K` budget below.

The counting rules are part of the manifest. Production, tests, retained dependencies, generated output,
and relocated code each get their own line, moved helpers count where they land, and production under
`ext/ml/rt_aln/` is reported with replacement tests beside it. Those rules outlived the budgets they were
written for, because they're also what keeps a deletion wave honest about which files it took.

Both ratios below are the original targets, kept because the decision to retire them shouldn't erase what was
promised. Each one uses one perimeter on each side, and neither double-counts a move or a generated copy:

- **Production to production:** roughly `239K` lines (`115K` C host plus `124K` leaf mirrors) become `20K` to
  `35K` lines under `ext/ml/rt_aln/` plus `3,652` retained lines (the three public headers at `1,131` and the
  five SDK adapter files at `2,521`) and the bounded C11 prologue asset from section 3.5. That's `6.2x` to
  `10.1x`. The held Blackwell header adds `546` lines until section 3.8 releases it.
- **Full perimeter to full perimeter:** roughly `355K` lines, which add the `116K` of C-emitting leaf suites,
  become that same production total plus a `15K` to `25K` line budget for the differential harness and its
  replacement suites. That's `5.6x` to `9.2x`.

The generated manifest recomputes every current number from paths. If the manifest disagrees with a count
here, this doc takes the manifest's number, and the ratios above stay where they are as the original promise.

V10 left the cutover stopped because both snapshot counts were past their limits, production at `3.8x` its
ceiling and tests at `4.3x` theirs. That stop is superseded. Measured with `wc -l` over the tracked files at
`4dc8667f2e`, `ext/ml/rt_aln/` held `455` `.aln` and `.als` files at
`268,717` lines (`7.7x` the `35K` ceiling) and `tests/ml/rt_aln/` held `386` files at `344,247` lines
(`13.8x` the `25K` one). Both trees grow with almost every landing, this revision's own guard tests
included, so treat the pair as a dated measurement to recount rather than a standing fact. Neither number
gates Phase 3 any more. The reason isn't that size stopped mattering. It's that the alternative
on offer was worse: holding the cutover for a rewrite nobody had scoped would have left the tree carrying the C
runtime, the mirrors and the replacement at once, with every fix landing in more than one of them.

Size still gets reported, and it still has teeth in the places where a number means something. The retained
emitter closure and the artifact it produces still get measured in Phase 1, the line caps and directory caps of
section 5 still apply to new code, and the deletion still tightens the size ratchets in section 7. What went
away is only the claim that the replacement had to be a fraction of the original before anyone could delete it.

### 1.3 In scope and out of scope

In scope:

- The daemon, its `V1` protocol, its shared-memory ring, its CLI, and its environment.
- `libalien_ml_rt.so`, which exports `93` symbols, listed in Appendix B. Three headers declare `90` of them (`66`
  in `rt_ffi_api.h`, `13` in `rt_dlpack.h`, `11` in `rt_dw_stream.h`). The legacy C library adds
  `alien_ml_ffi_live_state` and `alien_ml_test_shampoo_reg_stats`, for `92`, and both stay exported. The new
  library adds one more, `alien_ml_bridge_dispose`, its own disposal entry point.
- CPU execution, checkpoint and bulk IO, CUDA and Hopper execution, distributed collectives, and the engine
  bridges the daemon serves today.
- The shipped target matrix: Linux x86-64 and AArch64 with CPU, CUDA, and Vulkan, plus Darwin AArch64 with
  CPU, Metal, and Vulkan through the Darwin loader. Section 3.7 keeps the MoltenVK probe and the fallback
  behavior CI already exercises. The daemon has no ROCm backend, since `--backend` accepts only `auto`, `cpu`, `cuda`,
  `metal`, and `vulkan`, and the separate ROCm driver keeps its own owners.
- Build consumers, which include `lib/ml/runtime_build.aln` and `.github/` CI. Both compile or invoke legacy
  files directly, so neither can be left for later.

Out of scope: kernel rewrites, client behavior changes in `lib/ml/runtime.aln` and `runtime_ffi.aln`, and new
verbs or ABI before the cutover. If a client has to change to keep working, that's a parity bug here.

### 1.4 Why not keep shrinking the C shell, and what the prototype said

The approved Pure-Alien GPU design planned a `1,600` line C shell owning locks, sessions, and exports while
stateless Alien modules planned. Incremental leaf work has the opposite problem: each wave deletes real C
and grows the mirrors and their C-emitting tests by more, so the total rises as the C count falls. Section
3.8 maps every safety obligation from that approved design onto this host, because superseding its cutover
doesn't supersede its invariants.

The hosted daemon prototype concluded **"No-go for replacing the daemon."** Its median RPC latency rose
`4.9%`, p99 rose `6.6%`, throughput fell `6.9%`, steady RSS grew `63.8%`, and peak RSS went from `21,536`
to `41,320` KiB on maximum-frame tests. That prototype also reparsed every request inside the old
dispatcher and materialized each fragmented line twice, so it priced the available ABI rather than a native
runtime. Four things differ here, and section 6 makes each one measurable:

- Dispatch is a tag map plus a static `match`, so a request parses once and no closure crosses a struct.
- State is flat foreign memory, so the collector isn't asked to hold sessions, plans, or caches.
- Emitters compile at `-Os` and emit lazily, which is what keeps the artifact and its startup cost in reach at
  all, whatever became of the source budget.
- Hot CPU kernels sit behind a Typed Alien-S boundary instead of running as hosted element loops.

None of that overturns the prototype on its own. The performance gate in section 6.3 does, or the cutover
doesn't happen.

### 1.5 Spike evidence, including what it doesn't prove

Topic-branch spikes have run ahead of this doc, as the review guide allows. They aren't merged code, and
Phase 1 has to reproduce each result in tree before depending on it.

- A tag-dispatch spike linked `20` runtime modules with `12` emitter families producing `10.4 MB` of PTX,
  using a pure tag map and static `match` with zero `!dyn`. A later integration spike went further: with
  stored `!ffi` closures in maps and structs, `171` of `274` emitters failed to compile beside the wire
  layer, while pure integer tag dispatch linked all `274/274` into one `-O2` binary with the wire layer and
  its C calls. That settles whether the closure clash was real, and it doesn't settle size, since `-O2` is
  exactly the level section 3.1 rejects for emitters. Section 3.5 adopts the tag shape.
- A wire spike answered `120,000` random request lines and matched the C daemon apart from two deliberate
  differences: unknown verbs returned a different code, and the leading `V1` was optional. Both differences
  break this contract, so the spike proves framing and reply formatting, not parity. The in-tree gate in
  section 6.1 requires exact replies with those two behaviors reverted.
- An ABI spike kept registry storage in a hidden Typed Alien-S object, exported `21` core symbols through
  `export-c`, and drove the library from a hosted caller and a foreign pthread. That covers the state anchor
  in section 3.3 for one registry, not sessions, DLPack, or fork.
- A GPU smoke program with no C files opens `libcuda` and cuBLASLt through `dlopen` and `call-c-fn`. It passed
  `4/4` checks with no skips on both GPUs of a `2x H100` host and on an A100, under
  `compute-sanitizer --tool memcheck --leak-check full`, which reported zero errors and zero leaked bytes.
  The checks cover driver initialization and copies, a `4,096` element PTX launch compared bit for bit, a
  `64x64` FP32 cuBLASLt GEMM with zero maximum absolute error, and a two-node graph replayed three times.
  Teardown left no live handles. The first hardware run also caught a wrong `CUBLAS_COMPUTE_32F` value that
  no CPU test could see, which argues for section 6.4 rather than against it.
- A flat-state spike with no C files settled the state anchor and the host deleter. Cross-thread reads came
  back exact at `1,024/1,024` after the creating thread exited, across `64` overlapping threads, and with
  forced collection on every reading thread, while Valgrind reported zero errors and allocations equal to
  frees. The negative control matters as much: a GC-rooted `ffi-handle` read from another thread returns
  `nil`, which is why this design doesn't use one. Library collection tests trigger explicit allocation
  churn, because `--gc-size` doesn't shrink per-thread `--lib` heaps and a small-heap test would collect
  nothing.
- The same spike ran a freestanding `.als` deleter directly on foreign pthreads. It released `1,024/1,024`
  exports after session destroy with each shared tensor freed exactly once inside the deleter, held up when
  four threads raced for the last pin, and still released `32/32` after library shutdown. A hosted
  `ffi-callback` ran `0/1,000` times on foreign pthreads, so the freestanding requirement isn't a preference.
  What this doesn't prove is the CUDA case or a clean production link, and sections 3.3 and 3.6 own both.
- A socket wire spike put real `signalfd` and `poll()` in a Pure-Alien daemon and passed `50/50` `SIGTERM`
  and `SIGINT` kills with a worst exit latency of `16 ms`. A dedicated Pure-Alien probe with a nonblocking
  `signalfd`, `poll()` over the target and signal descriptors,
  and the parent-death recheck exited and cleaned up its socket, lock, and directory in under a millisecond
  in every mode it tried, with a worst case of `0.268 ms` across twenty repeats against the legacy daemon's
  `12 ms`. Neither spike covered the shared-memory ring wait, so section 3.4 specifies one shutdown source for
  every wait instead of claiming
  the socket result covers them.
- Three measurements in this draft come from scans rather than spikes. An exhaustive environment scan over
  all of `ext/ml/` found `125` runtime names, and a literal-`getenv` count had also picked up a name that lives
  only in a comment. The legacy pair measured `19,262,888` bytes at the pinned toolchain in section 6.3,
  which rules out the same cap on the deployed pair. And `--alien-s` probes confirmed that
  static storage, atomics, and a leaf address taken through `const-ptr-table` on ELF64 Linux work today, while
  `extern-fn`, `call-indirect`, `sigsetjmp`, and `-shared` thread-local storage don't.

## 2. Directory Layout

Every directory holds at most `50` direct files, with no grace for new code.

Large families split into topic folders named after the family, so `cuda/` doesn't have to hold all of them.

**Landed under `ext/ml/rt_aln/`,** `18` folders with `183` source files:

- `builder/` (`5`): the staged build in `builder/runtime_build_pure.aln`, the ELF audit in `builder/runtime_build_elf.aln`, the Valgrind gate, and the
  A-B-B-A statistics. The design first called this folder `build/`.
- `core/` (`7`): `dist_io_ops.aln`, `exact_f32_parse.aln`, `fork_guard.aln`, `plan_ptr_patch.aln`,
  `ptx_disk_cache.aln`, and the SDK adapter helpers `metal_as_helpers.als` and `vulkan_as_helpers.als`.
- `cpu/` (`43`): CPU verbs, `cpu/static_dispatch.aln`, the temporary `cpu/rt_iface.aln`, and the SIMD tier.
  `cpu/simd_kernels.aln` is the portable kernel interface, and the wide kernels sit in `simd_*.als` files beside it.
- `io/` (`14`): checkpoints, Safetensors, GGUF, NPY, DLPack, the ring, the wire codec, and `io/path_guard.aln`.
- `cuda/` (`31`): the `cuda_attn*`, `cuda_core_vision*`, `cuda_kv*`, `cuda_llm*`, and `cuda_optim*` families and
  `cuda_ptx_catalog.aln`. These five families don't have folders of their own yet.
- Split-out CUDA families: `cuda_async_ckpt/` (`5`), `cuda_cublas/` (`2`), `cuda_cublaslt/` (`4`), `cuda_dlpack/`
  (`1`), `cuda_dyn_emb/` (`5`), `cuda_ffi_abi/` (`5`), `cuda_frontier_llms/` (`5`), `cuda_moe/` (`3`), and
  `cuda_recsys_ext/` (`4`).
- `dist/` (`16`), `engines/` (`10`), `hopper/` (`11`), and `submods/` (`12`): NCCL and host reduction, the engine
  bridges, Hopper and Blackwell routes, and the daemon CLI and accept loop with the Vulkan and Metal backends.

**Planned, not in the tree yet:**

- `ffi/`, `bridge/`, and `smoke/`. `wire/cli_entry.aln` has landed as the Pure Alien UDS daemon entry point.
  It creates a `0700` temp dir and `0600` socket, ignores `SIGPIPE`, blocks `SIGTERM`/`SIGINT` into a
  `signalfd` polled beside the listener and each client, arms `PR_SET_PDEATHSIG` before mkdir, sweeps
  dead `alien-ml-rt.*` dirs at startup, removes socket and dir on every exit (exit `0` on signal,
  `SHUTDOWN`, or parent death), and prints `READY <socket> <folder> cpu`. Tensor handle blocks come from
  `getentropy` per daemon so tensor handles practically never validate across daemons (random 44-bit seed). Process-local ids (`DYN_EMB`, `GGUF`) differ from C. Pointers stay `c-ptr`/`int`, never
  61-bit `i64`. Verbs are `PING`/`VERSION`/`INFO`/`QUIT`/`SHUTDOWN`/`SYNC` (`OK` no-op),
  `cpu.static_dispatch` verbs, `14` `io.safetensors` verbs (`ST_TEARDOWN` takes no args), `GGUF_*`
  (`8`), `CKPT_*` (`4`), and `ALLOC`/`FREE`/`GET`/`MATMUL` with exact C codes (`ALLOC` arity/negative/
  uppercase to `ERR_PARSE`, stale `FREE`/`GET` including max `u64` to `ERR_STALE_HANDLE`). Names in
  `unported-verb?` that the CPU/IO dispatcher does not handle return `ERR_UNSUPPORTED` (verbs handled
  on CPU succeed via the CPU path first; other unknown verbs return `ERR_PARSE`). Pure-Alien only:
  `RESHAPE` returns `OK <new-handle>`,
  `CKPT_LOAD` returns `OK <handle ...>` in manifest order, `CKPT_MANIFEST` returns `OK version=...`.
  `--backend cpu --device 1` and `ALIEN_ML_TF32=1` are accepted, a malformed
  `ALIEN_ML_CU_POOL_MAX_MB` warns without bypassing checks, at most `253` args per line (`256` tokens
  with the V1 header) for standard verbs including `CKPT_LOAD`, and up to `4096` tokens for `CKPT_SAVE`
  (300+ tensors). The session directory follows one fixed order: an absolute `ALIEN_ML_TMPDIR` wins
  first, because it's the daemon's explicit override; otherwise `/dev/shm` when `statvfs` reports at
  least `64` MiB (`67108864` bytes) available, which is C's rule; then an absolute `TMPDIR`; and finally
  `/tmp`. Relative and empty environment values count as unset. The daemon validates only the directory
  it chose, so a missing or whitespace `TMPDIR` can't stop a start that `ALIEN_ML_TMPDIR` or a roomy
  `/dev/shm` already settled, while whitespace or a missing path in the chosen base still exits `1`
  before mkdir. When staging the session directory itself fails, the daemon prints `session dir failed`
  and exits `1`, as C does.
  The builder still names one missing entry point, `bridge/libalien_ml_rt_exports.aln`, and fails closed without it, so the shared artifact still does not build today.
- In `core/`: `core/checked_size.aln`, `core/path_guard.aln`, `core/state_anchor.als`, `core/dlpack_deleter.als`,
  `core/sigbus_guard.als`, and the other modules section 3.3 names. The Typed Alien-S objects land in Phase 1,
  because Phase 2 can't be built on an unproven link route.

**Tests** live in `tests/ml/rt_aln/` (topic subdirs plus top-level legacy files, actively migrating into subdirs as suites land). `tests/ml/run_ml_tests.aln` discovers them.

Dependencies run one way. `ffi/` imports nothing here, `core/` imports `ffi/`, verb families import `core/`,
and `wire/` and `bridge/` sit on top. The build gate checks the import graph rather than trusting review.

## 3. Frozen Interface Contract v1

### 3.1 Build shape, size, and strictness

- Imports are dotted, with `--lib-dir lib --lib-dir ext/ml/kernels --lib-dir ext/ml/rt_aln` adjusted for
  topic folders as they land. The program builds with `--caps all`, while modules keep narrow effects.
- Hosted code compiles to an object, Typed Alien-S objects compile separately, and the host linker produces
  both artifacts. `--link-shared` can add an `.als` object through `--link-lib`, which is how the spike linked, but it can't
  take a version script or the linker flags below, so it isn't the production route. The library links with a
  version script on ELF and an exported-symbols
  list on Mach-O, in the shape `ext/ml/diffusion/` already uses, and the daemon links `dl`, `pthread`, and
  `m` without linking CUDA, cuBLAS, or NCCL. The ELF library links with `-Wl,-z,nodelete` and `-Wl,-z,defs`,
  so the loader pins it before any export runs and an undefined symbol fails the link instead of the first
  call. A probe confirmed both flags on a Typed Alien-S object, including `FLAGS_1 NODELETE` in the dynamic
  section. Mach-O has no `nodelete`, so Darwin keeps a loader-time self-reference through `dladdr` and
  `dlopen` with `RTLD_NODELETE`, and section 3.3 says what a failure there means.
- Weak and optional driver symbols resolve at run time, so a CPU-only host still starts the binary.

Size decided the optimization level, and the measurements are blunt. Nine emitter families alone built to
`12,836,320` bytes at `-O2` in `24.7` seconds, which already exceeds the `12,582,912` byte packed budget.
The same program came to `3,059,168` bytes at `-Os`. Emitters therefore compile at `-Os`, emit lazily on
first use, and cache PTX as flat bytes plus the verified disk cache section 3.8 specifies. First use cost
`20` to `1,006` ms per family in that spike, so section 6.3 gates cold and warm first use separately instead
of hiding it inside a median.

A later spike linked the Phase 1 modules, the Phase 2 CUDA, LLM, MoE, and optimizer families, and all `180`
PTX catalog modules covering `1,477` kernels at `-Os`, and the stripped binary measured `11.5 MB`. That fits
inside the `12,582,912` byte per-artifact cap with room to spare, while the same link at `-O2` ran out of
compiler heap at `8 GiB`, so `-Os` isn't a tuning preference. It also doesn't close the question, because that
spike wasn't the finished runtime and CPU, IO, distributed, Vulkan, and Metal code still has to fit.

Phase 1 must still prove the full closure, with every planned emitter entry retained rather than imported
and left for dead-code elimination. If the retained set misses the budget at `-Os`, the pre-approved fallback
is build-time PTX packing by an Alien build script that calls the same emitters, with no checked-in dumps and
no C. Choosing between those two by measurement is a Phase 1 exit decision recorded here, not a later
surprise.

Strictness splits for a similar reason. `--strict-types` is whole-program, and one emitter import already
fails on an explicit `any` in `ptx_emit_cabi`, while section 1.3 forbids rewriting `273` emitter files.
Modules under `ext/ml/rt_aln/` that don't transitively import emitters build with `--strict-types`, the full
program builds with `--verify-ir` and without it, and the typed boundary is the emitter entry signature each
family calls. Per-module strictness in the compiler would be better, and this design doesn't depend on it.

The budget is per artifact, because that's what the checker has always enforced and because the legacy pair
settles the wording. `check-ml-rt-size.aln` sets `12,582,912` bytes for a packed daemon or a packed
library, and the measured legacy pair is `19,262,888` bytes (`9,392,088` plus `9,870,800`), so a
`12,582,912` byte cap on the pair would have failed the runtime this design replaces. The daemon stays a
standalone executable rather than linking the library to share emitters, since clients locate and spawn that
binary on its own and a load-path dependency is a deployment change nobody asked for.

- Each artifact stays at or below `12,582,912` bytes, which puts the deployed pair at or below `25,165,824`
  bytes. Both numbers appear in the gate output, so nobody has to infer one from the other.
- `check-ml-rt-size.aln --emitter-only` has landed. It exits nonzero when neither `--bin` nor `--lib` is given or
  when a named artifact is missing, and it never turns an unbuilt artifact into a `[SKIP]`. It accepts one artifact
  alone, so the cutover gate has to pass both.
- The standing downward-only compilation and header budgets stay independent of this ceiling. Meeting the new
  aggregate doesn't excuse a tracked file that grew.

### 3.2 `ffi/`: foreign calls and full-width handles

Planned files: `dl_loader`, `cuda_driver`, `cuda_vmm_ipc`, `cublaslt`, `nccl`.

- `dl_loader` declares `dlopen`, `dlsym`, `dlclose`, `dladdr`, and `dlerror` through `extern-c`. Everything
  else resolves symbols through it and calls them with `(call-c-fn ...)`. A missing library and a missing
  symbol are different errors, required misses fail initialization, and optional misses disable one route
  and show up in `INFO`.
- Driver calls that take a struct by value, such as the 64-byte IPC handles, need a named per-platform
  passing rule with a mock that takes the real C struct. x86-64 has a spike; AArch64 hasn't run, so it's
  Phase 1 work rather than an assumption.
- Versioned driver names stay versioned. Structs crossing by pointer live in byte buffers with named offsets,
  and each layout gets a size and offset test against the vendor header on the certification host.
- Hosted Alien code is entered only on threads the runtime owns or threads that called an export. The daemon
  never hands an `ffi-callback` to `pthread_create`, because that callback silently returned zero on a
  foreign pthread under `--link-exe`, while the same shape auto-attached under `--lib`. CPU workers are
  hosted threads in both artifacts.

Handles split by type, since one convention can't describe them all:

- Foreign pointers, device addresses, driver handles, and raw ABI words are `int`, which carries full
  64-bit values through the fixnum and BigInt representation. Each type carries its own validity rule in
  flat state, as a separate valid flag or a type-specific sentinel, and code never infers validity from a
  global zero rule.
- Device `0` is the first GPU and stream `0` is the legacy default stream, so both are valid values.
  `RT_DLPACK_STREAM_RESTORE` is `UINT64_MAX` and round-trips exactly, as do high-bit mock addresses, the
  fixnum boundary, and `MAP_FAILED`.
- Tensor and session tokens stay below `2^60` by construction, which is what lets `lib/ml/runtime_ffi.aln`
  keep holding them as `i64`. Phase 1 tests zero, `UINT64_MAX`, the fixnum boundary, and high-bit values
  before families adopt the interface.

**Checked geometry has one owner, `core/checked_size.aln` (planned).** Full-width transport didn't protect any of
this, since `(fx* 288230376151711744 8)` prints `0` and a wrapped zero passes every later bound. So no
module computes a request size, element count, shape product, stride, offset, byte extent, or allocation
length with raw `fx*`, `fx+`, `fx-`, or wrapping `i64` arithmetic, and section 5 makes that a gate rather
than a convention.

- The helper takes exact arbitrarily precise `int` values and returns a checked extent or a typed error. It
  rejects a negative input, a product or sum above the caller's named cap, and any value that wouldn't
  survive narrowing, all before anything allocates, maps, copies, or touches state. Typed Alien-S gets the
  same contract as checked `u64` primitives that test overflow before the operation rather than after it.
- Caps come from the legacy site rather than from one global guess. A tensor slot keeps
  `RT_MAX_SLOT_BYTES` at `64 GiB`, and the per-export and per-verb manifests record the signed or unsigned
  range, the cap, and the error code and precedence for every geometry field each interface accepts.
- Alignment, divisibility, and in-bounds offset checks run on the checked extent. A caller can't narrow to
  `i64`, `u32`, or a C `size_t` until the helper has proved the value fits that width.
- Boundary tests cover `2^58 * 8`, `2^60 - 1`, `2^60`, `2^61`, `2^63 - 1`, `UINT64_MAX`, a negative element
  count, a valid value immediately below each cap, and the cap itself. Section 6.1 adds mutation cases that
  remove one check at a time and require a test to fail.

Fallible calls return `(cons 'ok val)` or `(cons 'err (make-RtErr code msg))`, and driver result codes
translate at this boundary. Nothing above `ffi/` sees a raw `CUresult`.

### 3.3 `core/`: flat state, threads, and lifetime

Planned files: `error`, `checked_size`, `path_guard`, `device`, `context`, `stream`, `event`, `cuda_graph`,
`mem_pool`, `tensor_table`, `ptx_module`, `kernel_launch`, `ptx_registry`, `dlpack`, `arena_planner`, `rt_state`,
plus the Typed Alien-S objects named below. Section 2 lists the `core/` modules that have landed.

All long-lived state is flat foreign memory. Sessions, plans, graphs, tensor tables, the module and PTX
caches, DLPack refcounts, fork state, thread-local error text, and every lock live in `malloc` allocations
whose addresses stay stable while collectors move values on private heaps. Managed values exist only for the
duration of one call, and nothing stores a GC string, closure, or registry entry where another thread might
read it. PTX caches hold bytes and lengths, and callers copy out under the cache lock or take a retained
reference to an immutable flat entry.

A small Typed Alien-S object, `core/state_anchor.als` (planned), makes that state findable. It compiles with
`--allow-static-mut`, holds the process root word and an atomic state word, and stays hidden in both
artifacts. The spike proved that much today, including publishing a root with a compare-and-swap and reading
it back exact from threads that never attached. It didn't prove a mutex, because Typed Alien-S can't yet
call `pthread_mutex_init` on the address of its own static storage, so section 3.6 puts proper `extern-c` in
the prerequisite instead of pretending the anchor owns a lock.

First initialization is serialized and total. One caller moves the state word from uninitialized to
initializing with a compare-and-swap, allocates the root, initializes its locks, and
publishes the root with a release store that moves the state to ready. A caller that arrives during
initialization waits on the state word with a bounded spin-then-futex wait rather than reading a half-built
root or starting its own, and a caller that arrives after a failed initialization gets the recorded
initialization error instead of retrying into a partial root. `pthread_once` isn't the mechanism here,
because the fork rules in section 3.4 need a state the child can classify, and an opaque once control doesn't
say whether it was mid-initialization when the fork happened.

- **Locking matches the legacy contract.** One runtime mutex serializes calls into a process, while the
  worker pool still parallelizes each kernel. A CUDA session binds its context on the calling thread for the
  call and restores the thread's previous binding whenever the driver can report it, including on failed
  create and on destroy. When destroy can't bind the
  session context at all, it leaves device state to the driver instead of tearing it down in the caller's
  context. Registry entries carry their owning context, so sessions can't see each other's.
- **Sessions keep their tokens.** A session token is salted, odd, and below `2^60`, and it names a slot
  rather than pointing at state. `alien_ml_ffi_create` keeps singleton `RT_FFI_E_BUSY` behavior, while the
  GPU create path allows `64` contexts.
- **Tensor handles carry a generation.** The layout is the legacy one: `15` slot bits, `32,768` slots with
  slot zero reserved, and a generation masked to `45` bits so the handle stays positive inside a 61-bit
  integer. Fresh entropy seeds each session, and freeing a slot bumps its generation.
- **Dtype codes are frozen:** `DT_F32 0`, `DT_F64 1`, `DT_I32 2`, `DT_U32 3`, `DT_I64 4`, `DT_U64 5`,
  `DT_BOOL 6`, `DT_F16 7`, `DT_BF16 8`, `DT_U8 9`.
- **Lifetimes are explicit.** Streams, events, graphs, modules, pool blocks, and exports each have one owner
  and one release path, and teardown runs them in a fixed order. Finalizers don't release device resources.

**DLPack deleters free their own buffer, in the deleter.** `core/dlpack_deleter.als` (planned) is a freestanding
Typed Alien-S function whose address comes from `const-ptr-table`, so it needs no thread attachment and runs
on threads Alien never saw. There's no reaper queue in this design and no
release that waits for a future call, since a queue drained only on export entry would leak the last buffer
after destroy.

- Every export points at a flat pin record that holds an atomic reference count, the buffer kind, its address
  and byte length, the accounting words it must decrement, and, for CUDA, the keepalive below. The record
  never points back at a session, since the session may be gone.
- The deleter decrements the count with acquire-release ordering. Whoever drops the last reference releases
  the buffer right there: `free` for host memory, `msync` then `munmap` for a writable mapping and `munmap`
  alone for a read-only one, then the descriptor and the pin record itself. Accounting decrements happen in
  the same call, so a zero counter means the memory went back rather than meaning somebody queued it.
- A detached CUDA buffer carries a keepalive that the session builds before teardown finishes. It holds a
  retained primary context, an extra reference on the driver library taken through `dladdr`, its own atomic
  count, and cached pointers for `cuMemFree_v2`, `cuCtxSetCurrent`, optional `cuCtxGetCurrent`, and
  `cuDevicePrimaryCtxRelease_v2` (falling back to `cuDevicePrimaryCtxRelease`), matching the legacy driver
  surface in `rt_cuda_kernels.h`. The last deleter queries the thread's current context when `cuCtxGetCurrent`
  is available, binds the keepalive context via `cuCtxSetCurrent` if different, frees the device memory,
  restores the caller's previous binding when known and different, and drops the keepalive, which releases the
  context retain and the driver reference when its count reaches zero. That needs `call-indirect` in Typed
  Alien-S, which doesn't exist yet, so it's part of the section 3.6 prerequisite rather than a claim about
  today.
- Quarantine is the failure mode, never a free in the wrong context. If the context won't bind, if the driver
  is already tearing down, or if teardown couldn't build a keepalive at all, the buffer stays allocated and
  the detached counters keep saying so. Leaking device memory is recoverable. Freeing it under a live export,
  or in a foreign context, isn't.
- The reference count includes the owner's reference, which is what keeps pool reuse honest. Detaching a host
  or mapped buffer drops the owner reference at once, so its last export frees it. A detached device buffer
  stays on the session's list while the session lives, and the session returns it to its pool once no export
  remains, exactly as the legacy code does and with the same pool statistics. Destroy reaps what it can, hands
  every buffer an export still references to a keepalive, and then drops the owner reference, so from that
  point the last deleter is the only owner left and it frees the memory itself. No state exists in which a
  buffer waits for a call that may never come.

**Imported memory keeps the five legacy ownership rules,** restated here because a header reference didn't
tell an implementer what to store per slot. Each slot records whether it's external, whether the runtime
adopted it, and the deleter and context when it did.

1. A borrowed slot never transfers ownership. `alien_ml_dlpack_from_dlpack` with `take_ownership=0` and
   `alien_ml_dlpack_wrap_cuda` both leave the allocation with the caller, so retirement never calls a deleter
   and never calls `free` or `cuMemFree_v2` on that address. The caller keeps the buffer alive until the
   handle is freed and submitted work has completed.
2. Adoption happens only on success. With `take_ownership` nonzero and a non-null deleter, a call that
   returns `RT_FFI_OK` adopts the managed tensor, and every error path leaves it untouched for the caller to
   delete. A null deleter adopts nothing.
3. An adopted deleter runs exactly once on safe retirement, which covers free, epoch pop, donation, and
   destroy. Retirement clears the slot and bumps its generation first, so a reentrant deleter that calls back
   into the runtime sees a retired handle rather than a live one.
4. A failed CUDA drain skips the deleter for good. When completion can't be confirmed, work may still be
   touching that memory, so the runtime quarantines it, poisons the session where the legacy code does, and
   never hands the buffer back.
5. Rebind and re-export stay narrow. `alien_ml_dlpack_rebind_cuda` accepts only a borrowed external CUDA slot
   from `wrap_cuda`, refusing runtime-owned handles and any slot holding a deleter. DLPack export refuses
   external slots outright, along with read-only mappings, arena tensors, and Metal tensors, each with its
   legacy error.

Imported deleters run outside the runtime mutex with the caller's CUDA context restored, because a deleter is
foreign code that may call the runtime or the driver. Deferring them to the end of the call that retired the
slot keeps the unlocking in one place rather than scattering it across retirement routes. Section 6.1 traces
each rule, including a reentrant deleter and a drain failure.

Unload follows from the same reasoning, and the loader does it rather than the runtime. The ELF library links
with `-Wl,-z,nodelete`, so there's no runtime pin to fail, no first-attach race, and no caller who has to
decide what a failed pin means. Darwin has no
linker equivalent, so the generated library initializer takes a self-reference at load time through `dladdr` and `dlopen`
with `RTLD_NODELETE`, before any export can publish a callback or a thread-local destructor. If that reference
fails, initialization records a fatal error and every export returns it, because running unpinned is a
crash a probe reproduced rather than a degraded mode. Section 6.2 defines the leak gate around that decision
instead of pretending the library unloads.

### 3.4 Signals, mappings, and fork

This is core Phase 1 architecture. It's part of the public ABI, and late discovery would force new C or a
changed contract.

**One shutdown source wakes every daemon wait.** Before creating workers, block `SIGTERM` and `SIGINT` and
ignore `SIGPIPE`. On Linux keep the two termination signals blocked on every thread and consume them through a
nonblocking `signalfd`. On Darwin create the nonblocking self-pipe and install the freestanding handlers while
the signals are blocked, then unblock them only on the designated main receiver thread, or supply that
unblocked mask atomically in every receiver wait. Workers and the watchdog retain the blocked mask. The
handler only writes one byte to a nonblocking pipe and preserves `errno`. A compiler child restores the
default mask and dispositions before `exec`. The watchdog uses `kill(getpid(), SIGTERM)`, not thread-directed
`raise`, or writes the same shutdown pipe directly. Phase 1 on Linux and Phase 2 on Darwin verify the actual
thread masks and bounded idle
and parent-death shutdown on both implementations, including an unchanged ring client.

- Every wait includes that descriptor. Startup before `READY`, `accept`, socket `recv`, a partial frame, the
  ring spin and its futex slices, blocking descriptor reads, and teardown joins all wait through
  `ppoll` or an equivalent bounded wait that the shutdown descriptor interrupts. No wait becomes unbounded
  because it sits in a different module.
- The ring needs care, since a futex wait can't also watch a descriptor. The ring loop keeps its bounded
  futex slices, checks the shutdown descriptor between slices, and caps a slice at `10 ms` so the whole loop still meets
  the bound below. A request still wakes the futex immediately, so shorter slices cost idle wakeups rather
  than latency. Slices aren't a timeout bolted on for signals; they're how the loop already notices client
  death.
- Parent death arrives through the same source. Linux sets `PR_SET_PDEATHSIG(SIGTERM)` and rechecks the parent
  after setting it, since a parent that died in between delivers nothing. Darwin keeps the watchdog that polls
  `getppid()` and sends `kill(getpid(), SIGTERM)` or writes the shutdown pipe directly. Either way the daemon
  doesn't need a second shutdown path.
- The bound is `50 ms` from signal delivery to exit initiation while idle in any mode, and the daemon wakes
  unchanged ring clients on the way out by publishing the close bit and waking every waiter. A client that
  hangs because its daemon exited cleanly is a parity bug. Tests cover idle in accept, idle in receive, idle in
  the ring, a partial frame, startup, and parent death, for `SIGTERM` and `SIGINT` both.
- The library installs no termination handler, since a host process owns its own.

**Runtime accesses to file mappings go through a guarded copy with per-thread state.** `core/sigbus_guard.als`
(planned) owns the handler, the chain records, and both a guarded read and a guarded write-back, because
in-place updates of mapped tables fault exactly like reads do. Several workers can sit inside the guard at once,
so the armed flag and jump buffer can't be process-wide. Typed Alien-S thread-local storage is Local-Exec and
fails to link with `-shared` by design, which a probe confirmed, so the guard keeps its record behind a
`pthread_key_t` created once by the loader-time initializer (never deleted while the library is loaded) and
reached through `pthread_getspecific`. That record holds the armed flag, the jump buffer, and the chaining
depth. POSIX does not standardize `pthread_getspecific` as async-signal-safe, so this design relies on glibc
(Linux) and libpthread (Darwin) lock-free TSD slot reads for an already-created key: Phase 1 on Linux and Phase
2 on Darwin verify that assumption under signal stress (including with >= 32 keys allocated by the host),
allocates and installs a thread's record via `pthread_setspecific` strictly outside signal context before
arming, and clears the armed flag before any thread-exit destructor runs, so a thread with no record is unarmed
by construction. The runtime doesn't install an alternate stack, since `SA_ONSTACK` in the legacy code means the
handler uses the host's when the host set one. The jump stays inside that freestanding object and never crosses
an Alien frame, and kernels never dereference a mapping directly, since the runtime stages the chunks it needs
into private memory first and writes results back through the guarded write.

The guard keeps the legacy semantics in `rt_common.h`, which `rt_sigbus_init`, `rt_sigbus_handler`, and
`rt_sigbus_uninstall_and_drain` define and `tests/ml/rt_cuda/m21_rt_guard_sigbus.aln` exercises:

- It installs lazily with `SA_SIGINFO | SA_ONSTACK`, publishes the record of the handler it's replacing before
  its own handler can run, and verifies on every call that its handler is still live. A host replacement isn't
  clobbered, and guarded access fails closed rather than touching mapped memory unprotected.
- An unarmed fault chains to the previous handler with the kernel's original `siginfo_t` and `ucontext_t`, the
  previous mask, and its flags honored. `SA_NODEFER` unblocks the signal for the chained call, a one-shot
  `SA_RESETHAND` handler runs exactly once because only the thread that retires its record may call it, and a
  handler that leaves through `siglongjmp` doesn't corrupt the in-flight count.
- `SIG_IGN` and `SIG_DFL` keep their distinction between repeating synchronous faults and queued or
  asynchronous reports. A repeating fault can't be ignored, so the guard reinstates the default action and
  lets the access die with its real `siginfo_t`, while anything else is re-raised.
- Concurrent disposition replacement, install and uninstall races, chain-record reuse, and a displaced handler
  all keep their legacy outcomes, including leaving the library pinned when a later handler may chain back into
  it.
- Restoration is refcounted by live sessions rather than tied to an arbitrary destroy. The last live session
  uninstalls and drains in-flight chained handlers within the bounded grace window, restoring the previous
  disposition, or `SIG_DFL` when the previous handler was one-shot and already ran.

A truncated backing file returns `ERR_IO` on read and on write-back, while reads through a pointer the caller
took from a tensor view stay the caller's own, exactly as the header says today. Phase 1 ports the sigbus suite
rather than restating it, and it adds armed writes on several threads at once.

**Fork needs a gate before attachment, and that gate belongs to the compiler runtime.** A runtime mutex taken
inside a managed body is far too late, because a fork during `pthread_key_create` in library initialization
already left the child with inherited initialization state and no thread to finish it. The idle child has its
own problem: Alien's fork-join pool for `par-let` is inherited without its threads, so pooled work in the child
hangs even when nobody held a lock. Section 3.6 makes both part of the Tier-3 prerequisite, and this section
freezes what that work has to deliver. `core/fork_guard.aln` has landed the runtime's half: the fork record, the
idle and busy states, and the prepare, parent, and child steps. Registering the handlers, checking before a thread
attaches, and resetting the pool still need the compiler runtime.

- Generated export trampolines check a raw fork record before `rt_lib_attach_tc_slow`, before any
  `pthread_key_create`, and before touching a lock. The record holds the owner process id and a generation, and
  loader-time initialization first allocates and frees one block through `malloc`, in a form the
  compiler can't remove, then creates the per-thread key, and then registers the `pthread_atfork`
  handlers, all before an export can run, so the key exists even in a child forked during first
  initialization. The allocation comes first because prepare handlers run in reverse order of
  registration: an interposed allocator that registers its own fork handlers on first use has to do
  so before the runtime does, or it already holds its heap locks when the runtime's prepare handler
  allocates. If any step fails, every status export returns the recorded initialization error and
  create returns NULL. If a thread's record can't be allocated or installed,
  `alien_ml_ffi_last_error` follows the fallback rule below. Checking the process id in the
  trampoline as well covers a fork that happened before registration could matter.
- The prepare handler first checks the raw fork record. In a busy child it does nothing, and a further child
  stays busy until `exec`. Otherwise it gets the forking thread's per-thread record before it touches a lock,
  and allocates one if the thread has none, since a fresh host thread may fork before it ever called an
  export. If the allocation or `pthread_setspecific` fails, it takes no lock, the parent handler finds no
  record and releases nothing, and the child handler finds none and marks the child busy. With a record it
  try-locks the initialization and runtime locks, never blocks, and notes in the record which locks it got.
  When it gets both it holds them across the fork, so an idle child's copy is consistent; when it doesn't, the
  child is busy. The result lives in that record, behind the loader-time `pthread_key_t`, because handlers of
  concurrent forks can overlap, so this needs no thread-local storage from Typed Alien-S. The parent handler
  releases only the locks noted in its own record and leaves the error text unchanged. Each pin stores the
  fork generation that created it, and a deleter compares that value, so a pin inherited by a child stays
  untouched even after the child creates its own runtime. The runtime's own compiler child skips these
  handlers' reset. The child handler does only async-signal-safe work, since `pthread_atfork` child handlers
  run before `fork` returns and can't allocate or call the driver.
- A busy child refuses without attaching and without allocating. A child forked during initialization, during
  attachment, or while another thread held the runtime never tries to finish the parent's initialization and
  never calls `malloc` or touches an uninitialized `pthread_key_t`: handle-taking exports return
  `RT_FFI_E_CLOSED` via their per-export fork-refusal return value, `alien_ml_ffi_create` and
  `alien_ml_ffi_gpu_create` enter through a freestanding pre-check that returns NULL, and both publish a
  pointer to a static constant error literal (`"ERR_CLOSED ..."` or `"ERR_INIT ..."`) in a lock-free
  freestanding fallback word (using the per-thread buffer only if the error key is initialized and the
  thread's buffer already exists). The word is shared, so threads without a buffer in a busy child may see
  each other's fixed text. Sessionless exports (`alien_ml_ffi_abi_version`, `alien_ml_dlpack_abi_version`,
  `alien_ml_ffi_last_error`, `alien_ml_ffi_dlpack_stats`, `alien_ml_ffi_scratch_cas`) stay freestanding so
  they never attach; `alien_ml_ffi_last_error` never returns NULL and never allocates. It returns the thread's
  buffer when present. Without one, it returns the shared fallback literal if one was published, otherwise the
  static `"ERR_INIT ..."` string in a busy child and `""` in any other process. Outside a busy child only one
  case publishes that literal: an export that has an error to report but can't allocate or install the
  thread's record. It stores a pointer to the static `"ERR_INIT ..."` string in the word, without allocating,
  and still returns its error code or NULL. From then on a thread without a record may read that fixed text
  although it had no error itself, and a record installed later keeps it until a call on that thread clears or
  replaces it. That is the one named exception to thread-local errors and to `""` without an error, and the
  header comment and the export manifest state it. The next error on a thread without a record tries the
  allocation again. A new record starts with the text that `alien_ml_ffi_last_error` would have returned on
  that thread before, so a record that the prepare handler or the mapping guard installs doesn't change the
  thread's error text. When their allocation fails they publish nothing. An inherited Vulkan runtime
  likewise fails create with NULL and `"ERR_INIT ..."` until `exec`.
- An idle child gets a real runtime. The reset abandons inherited sessions without freeing or unlinking parent
  resources, reinitializes every lock and condition variable the child may touch, drops inherited thread
  contexts and thread-local records, and resets the fork-join worker pool so the child builds its own workers.
  Creating a session and running `par-let` in that child has to work.
- The parent stays unaffected in every case, and escaped DLPack deleters check the same fork record before they
  touch a pin, since a deleter in a child mustn't free the parent's buffer. It returns without touching the
  pin, which leaks in the child and leaves the parent exact.

Tests cover an idle child that creates and runs pooled work, a busy child, an attach-in-progress child, a
concurrent fork, a Vulkan child, a child that leaves through `exit()` while another thread holds the guard lock,
and a parent control for each one. Tests also make the record allocation and `pthread_setspecific` fail on a
fresh forking thread, check that the parent can still create and enter a runtime, and fork again in the
resulting busy child, with zero allocations and the same refusals. A C host that links the library
directly and runs with a preloaded jemalloc also forks from its main thread and from a fresh thread
before any export has created a record, and both forks return. Error storage tests cover a thread
whose allocation fails beside a healthy thread without a record, two such failing threads, a failed
`pthread_setspecific`, recovery once a record can be installed, a record that the prepare handler
installs after such a failure, and an allocation that fails only in the prepare handler, which
leaves the parent's error text unchanged. If the compiler work can't express the guarded jump or the
fork reset, the choices are a larger compiler feature or a narrow C11 signal boundary under the
hardware exception in `AGENTS.md`, and either one comes back to the panel rather than landing
quietly.

### 3.5 `wire/`: protocol, ring, CLI, and environment

Planned files: `verb_registry`, `wire_protocol`, `plan_exec`, `transport`, `core_verbs`, `elem_verbs`, `cli_main`.
Dispatch maps a verb name to an integer tag and matches on it statically, so handlers stay ordinary
definitions with their own effects and the dispatcher needs no `!dyn`.

`cpu/static_dispatch.aln` has landed that shape for `252` CPU verbs in eighteen modules (`bf16`,
`fast_lowbit_gemm`, `fp8`, `mt_accel`, `ops`, `quant_extra`, `tbe`, `thread_pool`, `gemm`, `cpu_fused`,
`lora`, `moe_ssm`, `interact`, `hstu`, `linalg_fft`, `featprep`, `dyn_emb`, and `ann_pq`). It stores no handler
closures, and its differential test matches the registry on `252/252` verbs for success, errors, and poison. The
remaining CPU verb modules (compat, optim_sched, sampling, vision_audio and similar families outside the
eighteen) still register closures through `cpu/rt_iface.aln` and have to move to tags before that
adapter goes away.

The Q4_0 and Q8_0 verbs of `fast_lowbit_gemm` run the SIMD leaves of `cpu/q4_simd_fast.als` when
`ALIEN_ML_QSIMD_LIB` holds the absolute path of a shared object linked from them, and a portable path otherwise.
The library must report the module's ABI number and define the leaves itself: those of a library that it needs do not
count. A session looks for it once, even when several threads ask first, and the process keeps it open. Opening a file
runs its constructors before it can be refused, so the path needs the same trust as `LD_LIBRARY_PATH`.

`ST_LOAD` reads tensors of 4 MiB and more on up to eight threads when `ALIEN_ML_ST_LOAD_LIB` holds the absolute path of
a shared object built from `io/st_load_leaf.als`; the file's header has the build commands. Without it, or with another
ABI number, loads stay on one thread. The path needs the same trust as `LD_LIBRARY_PATH`.

- A request is `V1 <req_id> <VERB>` plus arguments, LF terminated, and the `V1` isn't optional. Replies are
  `OK <req_id>` with an optional payload, or `ERR` with request id, operation index, code, and message.
  Unknown verbs keep the legacy `ERR_PARSE`.
- `req_id` travels as `int`, since it's a full unsigned 64-bit value. One line may reach `16 MiB` including
  the LF, NUL and CR fail before dispatch with NUL winning, verbs are bounded at `64` bytes, ordinary paths
  take at most `256` tokens, and plan paths keep their wider limits (`4,096` plan inputs, `256` plans,
  `2,048` blobs, `4,096` kernels). `INFO` keeps its capability tokens and its two trailing path fields,
  since clients parse capabilities out of that line.
- Rejection isn't always side-effect free, and the contract says where. The dispatcher invalidates a hybrid
  TBE fence before it rejects a bad `req_id`, and sending an error aborts an open capture and joins streams.
  Validation otherwise runs in legacy order, so a rejected argument doesn't narrow floats or set exception
  flags before the checks that used to come first.
- Plans and batches report the failing operation index, staged uploads keep their guard, and a failure that
  already mutated caller memory poisons the session.

**A generated manifest owns the verb set.** A static `match` doesn't prove that a name exists once, that its
arguments match the legacy ones, or that a spike didn't invent it, so Phase 1 generates one authoritative
registry from a reviewed and versioned inventory of the legacy `ext/ml/` dispatch. Each row carries the exact
verb name, its tag, its owning module, its argument schema, its reply shape, its validation order, whether a
failure mutates or poisons, and the transports that may carry it.

- Existing names keep their exact legacy argument schemas and reply shapes, with no overloading. A name the
  legacy runtime rejects stays rejected, which the differential gate checks directly rather than assuming a
  topic branch got it right. `PARQUET_CLOSE` still answers `OK <req_id>` with no payload, and typed
  projections still parse as the legacy code parses them.
- Dispatch looks up the whole verb name. No module claims a prefix, since `ANN_` already has two legacy
  claimants and `MOE_` and `VLM_` invite the same mistake, and a name that only matches a prefix is unknown.
- A duplicate verb name or a duplicate tag fails closed at build time, and the registry verifies the same
  thing again at startup. Exact-name overwrite isn't a registration mode.
- Adding, removing, or changing a row is a reviewed manifest change with differential cases in the same commit.
  The build gate fails when the tree and the manifest disagree in either direction.

**One poison gate covers all three ingress paths.** Text requests on the socket, text and binary frames on the
ring, and direct C-ABI calls all pass through the same check before dispatch, because ring frames bypass the
text dispatcher in the legacy layout and a per-verb check is a check somebody forgets.

- Only `SHUTDOWN` is admitted on a poisoned session over either wire transport. There isn't a small allowed
  set, and `QUIT` isn't a legacy verb. Binary upload, download, and bulk-into frames get refused by the same
  gate, including a bulk update chained to a `SHUTDOWN` line, since the update itself is work.
- `TBE_QUANT_PACK` isn't an exception to admission. It keeps its own error code when its own failure poisoned
  the session, which is a rule about which code the poisoning request reports. Sending it to an already
  poisoned session gets `ERR_SESSION_POISONED` like anything else.
- Earlier parse precedence still applies, and the request that poisoned the session reports
  `ERR_SESSION_POISONED` itself and never returns `OK`.
- The C ABI gate sits in the shared entry helper, and the per-export manifest records each export's
  disposition instead of trusting a list in prose. The session exports that still work while poisoned are the
  ones that read counters or tear down: `alien_ml_ffi_destroy`, `alien_ml_ffi_dw_close`, `alien_ml_ffi_stats`,
  `alien_ml_ffi_gpu_is_cuda`, `alien_ml_ffi_session_id`, `alien_ml_dlpack_get_stream`,
  `alien_ml_ctx_pool_stats`, the two plan statistics exports, `alien_ml_ffi_pinned_free` for NULL or non-CUDA
  host pointers (CUDA `is_cu_host` pointers still return `RT_FFI_E_POISONED`), and the two text exports.
  `alien_ml_ffi_rpc` and `alien_ml_ffi_exec_cmd` run `SHUTDOWN`. For any other request they keep the text
  channel: `rpc` returns `RT_FFI_OK` and `exec_cmd` returns the reply length, with an `ERR_SESSION_POISONED`
  line in the buffer. Sessionless exports such as the DLPack counters and the scratch compare-and-swap have no
  session to poison. Every other session export returns `RT_FFI_E_POISONED`, and section 6.1 tests each export
  against a poisoned session so the manifest can't drift from the code.

**The shared-memory ring is part of the freeze,** because unchanged clients use it by default unless
`ALIEN_ML_SHM=0`. The layout in `rt_shm.h` is normative by reference, and these parts of it are contract:

- A `64` byte v2 header at fixed offsets, with magic, version, flags, request and response offsets and
  capacities, sequences, lengths, sleeping flags, and a reserved word. Cross-process atomics are lock-free
  32-bit words, and the file is `rpc.shm` in the session directory, mapped shared by both sides.
- Publication uses release stores for length then sequence, and acquire loads on the other side. The server
  snapshots a request into private memory before validating it, since bounds checks on a live shared buffer
  prove nothing. A client accepts a response only when the masked sequence equals its own.
- Binary frames are `0x01` upload, `0x02` download, and `0x03` bulk-into with a chained run and its read flag,
  beside text lines, capacity errors, and the spawn of `SHM_INIT`, `SHM_ENTER`, and `SHM_READY`.
- Close sets the closed flag, then ORs the close bit into the response sequence and wakes every waiter, so an
  already-published response still counts. The server holds an exclusive file lock for its whole life, which
  lets a client detect death by `SIGKILL` inside its wait slices. Waits use cross-process futexes on Linux
  and the documented polling equivalent elsewhere.

**One path capability confines every client-supplied path.** `core/path_guard.aln` (planned) carries the whole
`rt_path_guard.h` contract, since `O_NOFOLLOW` on the last component says nothing about how the parent
descriptor was obtained. Every verb and C-ABI entry that opens, creates, reads, writes, stats, or unlinks a
client path goes through it, including bulk and checkpoint IO, safetensors and Parquet readers and their index
and shard followups, blob paths, profile export, and PTX file loads. Section 5 bans direct opens outside it.
`io/path_guard.aln` has landed the confinement for Linux CPU IO only, and it moves into `core/` in Phase 1.

- A relative path resolves under the session directory. An absolute path has to stay lexically inside the
  session directory, `/tmp`, `$TMPDIR` when it isn't `/`, or one of up to `16` colon-separated
  `$ALIEN_ML_PATH_ROOTS` entries. Each entry is shorter than `4096` characters, carries no `..`, and has no
  trailing slash. Paths with `..`, dot-files, reserved session files, another session's directory, and the
  kernel cache are refused, and walk errors collapse to one message so the daemon isn't an existence oracle.
- The walk is component by component through `openat` with `O_NOFOLLOW` and `O_CLOEXEC`, starting from a
  duplicated session descriptor or a descriptor for the matched root. It checks directory identity on the way
  down, so swapping a component for a symlink between the check and the open doesn't help.
- Reads open the leaf with `O_NOFOLLOW` and `O_NONBLOCK` and check `fstat` twice for a regular file. Writers
  stage a `0600` hidden temporary with `O_CREAT | O_EXCL | O_NOFOLLOW` in the target directory, then
  `renameat` it over an absent leaf or a regular leaf the effective user owns. A symlinked, non-regular, or
  foreign-owned leaf isn't replaced, the session directory keeps its file quota, and a failed commit unlinks
  the temporary rather than leaving a partial file under the real name.
- `ALIEN_ML_ALLOW_UNSAFE_PATHS=1` is the only override, and it keeps the legacy shape: exactly `1`, still
  resolved through a directory descriptor and a leaf, still staged on write.
- Exceptions are named rather than implied. `rt_dw_source_file_open` (and `alien_ml_ffi_dw_open`, which
  delegates to it) opens a caller path directly today, because the in-process caller already holds the
  process's file authority. Both keep that behavior, with the regular-file check, and the manifest lists them
  as named exceptions. Daemon-owned paths the client never names, such as the socket, the ring file, and blob
  files under the session descriptor, aren't client paths and don't go through lexical confinement. A writable
  `TBE_MMAP_OPEN` still resolves its path through `core/path_guard.aln` with every confinement rule. It is an
  exception only to staging: the guard opens an existing regular leaf the effective user owns, in place, and
  never stages or renames. Fixed system paths under `/proc` and `/dev` are listed in the manifest.

Tests cover a parent symlink, a leaf symlink, `..` in several positions, an out-of-root absolute path, a
non-regular file, a foreign-owned leaf, a rename race, a failed commit, the quota, and the override, against
unchanged callers on each route that takes a path.

**`KERNEL_LOAD c11` stays, with a named and bounded exemption.** The stock client sends C11 source on the CPU
backend from `lib/ml/runtime.aln`, and tests exercise it directly, so retiring it would be a contract change
for a live caller. The runtime prepends a fixed prologue, forks the host compiler, and loads the result, which
means this design can't also claim that no C text exists anywhere near it.

- The prologue is one pure-data asset, counted in the retained lines, capped at its legacy `88` lines, and named in
  section 5 as the single exemption. The build embeds its bytes in both artifacts as read-only data, so
  neither one needs a file beside it at run time. It holds no runtime logic, and the
  gate fails if a second file like it appears or if it grows. User kernel source is data the client sent, and
  the runtime writes it out without interpreting it as its own code.
- Compilation keeps the legacy argument vector and cache discipline: `gcc` then `cc`, `-std=c11 -O3
  -march=native` with the legacy floating-point flags, the forbidden-token check on the source, a cache key
  over the flag tag, the host instruction-set fingerprint, the prologue, and the source, plus an exclusive
  cache lock and a verified digest before anything loads.
- Process handling is explicit. The runtime forks and executes an argument vector, never a shell, so a kernel
  name or path can't inject a command. Temporary files live in a `0700` cache directory, created with
  `O_CREAT | O_EXCL | O_NOFOLLOW` at `0600`, and every failure path unlinks what it created. A predeclared
  timeout kills and reaps a hung compiler and reports `ERR_COMPILE`, the child keeps no daemon descriptors, and
  a host that auto-reaps children still has to produce a fresh verified object before the runtime loads it.
- A missing host compiler is `ERR_COMPILE`, not a crash and not a silent CPU fallback. The daemon otherwise
  needs no C toolchain, and section 6.1 tests the missing-compiler path by running with an empty `PATH`.

The CLI keeps `--serve`, `--backend`, and `--device`, with their exact edges. A repeated `--backend` uses the
last value, a duplicate `--device` errors, `--device vulkan:N` beyond the highest-ranked device is rejected,
and startup prints `READY <sock_path> <session_dir> <backend>` or the specific failure: `ERR_NO_CUDA`,
`ERR_CUDA_INIT_FAIL`, `ERR_NO_METAL`, or Vulkan unavailable with exit code `4`. The socket sits in a private
session directory at mode `0600`, and a parent that exits still takes the daemon with it.

Environment handling comes from a generated manifest, not from memory. The generator scans all of `ext/ml/`
with comments stripped, and it follows the data rather than matching one spelling: literal and ternary
`getenv` arguments, every wrapper whose parameter reaches `getenv` (six of them today, including
`rt_plan_env_eq` and `rt_hstu_env_mode`), string tables indexed into a `getenv` call, macro concatenation, and
the Alien getters and their wrappers. An expression it can't resolve to names fails the generation instead of
being skipped. That scan found `211` names in total and `125` that the runtime artifacts read, with the rest
classified as mock and test controls or as other products and build tools. Appendix A lists the `125`. A
literal-`getenv` count in root C and headers misses `ALIEN_ML_PLAN_ARENA`, `ALIEN_ML_FA_B128`, the distributed
and graph knobs behind wrappers and tables, and `ALIEN_METAL_NO_SIMDGROUP` in `rt_metal_ops.m`, while listing
`LD_HWCAP_MASK` from a comment that explains why the code doesn't read it.

Phase 1 generates that inventory into the tree, marks each name kept or retired with a reason, records where
it's read and what values mean, and fails when the tree and the manifest disagree. Client-side names the daemon
doesn't read, such as `ALIEN_ML_SHM`, stay in the manifest as client contract rather than disappearing.
The file-path allowlist deserves its own line: `ALIEN_ML_PATH_ROOTS` sets allowed roots and
`ALIEN_ML_ALLOW_UNSAFE_PATHS` relaxes them, so path guards, mock loading through `ALIEN_ML_ALLOW_MOCK`, driver
overrides, thread limits, pool caps, and route kill switches all get differential cases.

### 3.6 `bridge/`: the C ABI and its compiler prerequisite

The three public headers stay. `rt_ffi_api.h`, `rt_dlpack.h`, and `rt_dw_stream.h` carry the structs,
constants, and contracts that `--emit-header` doesn't produce, since that tool emits flat prototypes and
`--emit-struct-defs` is freestanding-only. They're a thin SDK boundary under `AGENTS.md`, the pure GPU gate
already treats them as permanent, and the build compiles the bridge against them instead of generating them.

The one change to the retained headers is the comment of `alien_ml_ffi_last_error`, which names the exception
of section 3.4. No signature and no layout changes.

- The symbol gate compares dynamic symbols against a per-platform manifest. On Linux that's the `93` ML symbols
  in Appendix B and nothing else, because the version script keeps the `19` `alien_*` lifecycle and ext-bytes
  symbols local rather than asking reviewers to allowlist them. Internal and leaf globals don't leak either.
  `tests/ml/rt_aln/core/p3_ml_shared_abi_test.aln` pins `92` names for the C library and `93` for the new one.
- The landed builder meets that contract: `shared-exports` in `builder/runtime_build_pure.aln` returns exactly `93`
  names, the `82` base symbols plus the `11` public `rt_dw_*` aliases, while the `11` `alien_ml_dw_*` bridge spellings
  stay local via `local: *;`. `builder/runtime_build_pure.aln` verifies each alias pair against unstripped `.symtab`
  addresses before stripping, `builder/runtime_build_elf.aln` enforces the exact `93`-symbol set on the stripped DSO,
  and `tests/ml/rt_aln/builder/p3_runtime_build_hook_test.aln` pins the same set with distinct DW return values and
  fault tests for mis-bound aliases.
- No public header declares `alien_ml_bridge_dispose`, but it isn't missing any more. `bridge/` has landed, and
  `bridge/libalien_ml_rt_exports.aln` exports it beside the
  session, tensor and DLPack stream exports, though the bridge doesn't define the full contract yet. The per-export manifest
  has to give the disposal entry point an ownership rule and a poison disposition like every other export.
- A per-export manifest references the header contract and pins status, error lifetime, caller-visible writes,
  and ownership. Symbol parity alone doesn't prove any of that.
- The C API has two result channels. `alien_ml_ffi_rpc` returns `RT_FFI_OK` with an `ERR` line for a protocol
  rejection, `RT_FFI_SHUTDOWN` for an acknowledged shutdown, and documented output writes on
  `RT_FFI_E_OVERFLOW`. Status codes run from `RT_FFI_E_INVAL -1` through `RT_FFI_E_INIT -12`, `last_error`
  follows the thread-local rule and sole fallback exception of section 3.4 and holds `"<ERR_CODE> <message>"`
  for daemon-reported failures, and in-process sessions refuse shared-memory transport verbs.
- Every export validates pointers and lengths and never lets a trap unwind into the host. `:on-error`
  sentinels are a backstop rather than the error path.

**Compiler and runtime prerequisite, Tier 3, gating the Phase 1 shared-library cutover.** Probes settled what
exists today, so this list doesn't ask for anything the compiler already does. Typed Alien-S has static
storage and atomics behind `--allow-static-mut`, it takes a leaf address through `const-ptr-table` on ELF64
Linux and through read-only `static-data` with `leaf-addr` on ELF64 and Mach-O, and
`--link-shared` links an `.als` object through `--link-lib`. Calling `free` through `extern-leaf` even works
in a spike, but it emits an undefined `xa_leafsig_free_*` companion, so `-Wl,-z,defs` rejects the production
link. A spike that links without `-z defs` hasn't proved a shippable library, and building on an undefined
signature companion would be exactly the kind of quiet workaround this design isn't allowed.

- **Typed Alien-S foreign calls:** proper `extern-c` for libc and pthread functions, including void returns and
  the address of static storage as an argument, plus `call-indirect` for a function pointer held in flat state.
  The deleter needs the second one for cached CUDA entry points, the guard needs both for `sigaction` and its
  `pthread_key_t`, and the hot paths below need both for driver calls.
- **Guarded access:** a `sigsetjmp` and `siglongjmp` helper whose jump stays inside one freestanding object,
  with signal fences around the armed region and a per-thread record behind `pthread_key_t`. Local-Exec
  thread-local storage can't serve a shared library.
- **Fork:** the raw pre-attach gate, the `pthread_atfork` handlers, and the idle-child reset of locks, thread
  contexts, and the fork-join pool that section 3.4 specifies. This work lives in `src/air/rt/`, because the
  generated trampolines are the only code that runs early enough.
- **Export names and widths:** an explicit way to export the `rt_dw_*` names and the freestanding hot entries
  without opening reserved prefixes, since `export-c` rejects `rt_` and Typed Alien-S rejects an `alien_`
  leaf name. `u8`, `u16`, `i8`, and `i16` export returns come with it, using the masking rules `call-c-fn`
  already applies.
- **Mach-O leaf addresses (gating Darwin Phase 2):** the compiler half has landed. Read-only `static-data` accepts
  `(leaf-addr f)` on `aarch64-apple-darwin`, while `const-ptr-table` is still refused there. Darwin Phase 2 still
  has to link and run `core/dlpack_deleter.als`, `core/sigbus_guard.als`, and the self-pipe signal handler on
  macOS through that route without C shims.
- **DW aggregates, both directions:** by-value aggregate returns for `rt_dw_source_file_open`,
  `rt_dw_source_fd_open`, and `rt_dw_source_mem_open`, which hosted `--lib` exports reject today. Typed Alien-S
  leaves can now return a C aggregate over `16` bytes on both ABIs, so a freestanding entry is a possible route
  once the `rt_dw_*` names can be exported. The by-value parameter in `rt_dw_stream_create(rt_dw_source_t)`
  already compiles as a `c-struct` parameter, and a C caller passed a `32` byte source between two pointers and
  got the right field back, so that direction needs qualification rather than new lowering. Neither direction
  becomes a hidden pointer in the public ABI.

Phase 1 proves all of it with real calls on x86-64 SysV and AArch64 AAPCS64 against the unchanged
`rt_dw_stream.h`, including a source vtable opened, consumed by create, and closed by the runtime, source
ownership on create success and on failure, and direct calls in both directions from a C caller that includes
only the public header. The existing DW FFI suite wraps both open and create, so it doesn't count as that
proof. These are general capabilities rather than ML-specific compiler hacks. Approving this doc doesn't
approve that `src/` change, and the Phase 1 library doesn't cut over until it lands under its own Tier-3
review. Daemon work that doesn't depend on it may proceed, since the daemon has no fork contract and no
escaped callbacks.

**Three hot exports keep a zero-allocation path, and sessionless/fork-safe metadata entries also stay
freestanding.** A managed `int` boxes a BigInt above `2^60 - 1`, which covers `RT_DLPACK_STREAM_RESTORE` and
plenty of device addresses, and a fresh thread's first managed entry maps a thread context. So
`alien_ml_dlpack_plan_run_ptrs`, `alien_ml_ffi_cgraph_launch_fast`, and `alien_ml_ffi_scratch_cas` enter
through freestanding zero-thread-context Typed Alien-S entry points that take raw `u64` words and read flat
state directly. `alien_ml_ffi_last_error`, `alien_ml_ffi_abi_version`, `alien_ml_dlpack_abi_version`, and
`alien_ml_ffi_dlpack_stats`
likewise enter as freestanding zero-thread-context entries (and `alien_ml_ffi_create` /
`alien_ml_ffi_gpu_create` run a freestanding fork pre-check before handing off to managed initialization) so a
busy-fork child can always report `"ERR_INIT ..."` through a non-null `alien_ml_ffi_last_error()`.

- The measured interval is the steady-state call: a captured plan replayed on a caller stream, a captured graph
  launched, and a scratch compare-and-swap.   The two launch entries take the flat runtime mutex and bind the
  session context through cached driver
  pointers, so they don't need a thread context to be safe. `alien_ml_ffi_scratch_cas` is one atomic
  compare-and-swap on the caller's word: it takes no lock, reads no session, and never waits, even while
  another thread is inside the runtime. Inside it there's no BigInt boxing at any argument value, no GC
  allocation, no `malloc`, and no mapping, including on a thread that has never called the library before.
- First run, capture, pointer rebinding that changes a graph, pool growth, and formatting an unusual error are
  slow paths. The freestanding entry recognizes them from flat state and hands off to a hosted trampoline whose
  address initialization registered. That handoff is the one-time thread-attachment boundary, it sits outside
  the measured interval, and a fresh thread that takes it pays attachment once and then replays without it.
- Errors on the hot path don't allocate either. The entry writes a static message into the
  per-thread record behind the `pthread_key_t`, allocating that record only on a thread's first
  error, which the gate treats as a slow path and tests separately. That holds outside a busy child,
  which never allocates a record and follows the busy-child rule of section 3.4 instead.
- The four-part check then means something. Retain the complete conservative linked call graph of each public
  entry, including every registered indirect slow target. The zero-allocation oracle is path-sensitive under a
  named, validated steady-state admission predicate: the dispatcher and every target reachable on that
  admitted branch must reach neither an allocator nor thread attachment. Prove that the predicate excludes
  slow handoff, and instrument the run to fail if any slow target executes during the measured call. The
  complete graph may reach allocation and attachment only through declared slow branches outside that
  guarantee. Fresh-thread mapping checks and live allocation and attachment mutants run on admitted high-bit
  and sentinel cases. `scratch_cas` remains a separate sessionless raw atomic primitive with no root
  initialization, runtime mutex, or CUDA context binding.

Every other managed export keeps ordinary attachment, with the boundary stated rather than implied. A thread's
first managed call may map a context and collect, and no gate measures that call as if it were steady state.

### 3.7 Targets and backends

- **Linux x86-64 and AArch64** cover CPU, CUDA, and Vulkan. AArch64 cross-compilation and a CPU differential
  run belong to Phase 1 exit, not Phase 3, because the `.als` objects and the SIMD boundary have to work there
  before families assume them.
- **SDK adapters:** `rt_vulkan_ops.c`, `rt_vulkan_ops.h`, `rt_vulkan_spirv.h`, `rt_metal_ops.m`, and
  `rt_metal_ops.h` stay outside `ext/ml/rt_aln/` as the Vulkan and Metal boundary. `make -C ext/ml sdk-adapters`
  builds both adapter libraries from those five files, the Alien helpers in `core/`, and the shader emitters, with
  no leaf object. An unresolved helper fails that link.
- **Darwin AArch64** keeps `rt_metal_ops.m` as a thin Objective-C SDK boundary, called through `ffi/`, with
  Metal and Foundation linked and an `@rpath` install name. Pure Alien can't express `MTLSize` by value into
  Objective-C methods today. An `objc_msgSend` spike may revisit that later, and this design doesn't wait for
  it.
- **Darwin Vulkan ships too.** The legacy loader probes `libvulkan.1.dylib` and then `libMoltenVK.dylib`, and
  macOS CI builds the runtime, checks `--device vulkan:99` rejection, and runs the Vulkan FFI smoke program
  against the library without a Vulkan device. That's build and fallback evidence rather than live parity, and
  this design says so. Phase 2 keeps the probe order, the unavailable message, exit code `4`, and the
  CLI and ABI fallback behavior under differential test on macOS CI, and it claims live Darwin Vulkan parity
  only if a MoltenVK host actually runs it.
- **The Metal boundary loses its leaf dependency.** `rt_metal_ops.m` calls seven `mtl_as_*` helpers for slot
  resolution, allocation rounding, pool admission, and operation planning. The legacy build takes them from
  `rt_vk_metal_leaves.o`, so keeping the `.m` file while deleting leaf objects wouldn't have linked. They have
  landed as ordinary Typed Alien-S in `core/metal_as_helpers.als` with the same flat layouts, beside the three
  `w5a_md_metal_*` checks that `rt_metal_ops.h` calls, and `core/vulkan_as_helpers.als` does the same for Vulkan.
  The build gate still has to prove that no `*_leaves.aln` source and no leaf object appears in the Darwin
  closure. Stubbing them to unavailable isn't an option, since
  the current source already shows what that costs.

Clean Darwin builds of both artifacts, unchanged callers, a Metal smoke check, and the Vulkan fallback cases are
Phase 2 exit criteria, and section 7 won't delete either legacy route before they pass.
- Windows isn't a shipped target for this runtime, and ROCm isn't a daemon backend. Neither one gets a
  deferral that implies otherwise.

### 3.8 Safety obligations carried from the approved GPU design

- **Route admission:** the authoritative request-route check runs before any cache lookup, module load, or
  vendor call, and the binary admission checks for PTX, cubin, and vendor routes follow it in that order. Kill
  switches from the environment manifest feed both, and the load-time local-memory check stays.
- **Backing ownership:** a per-device interval index tracks physical backing in `O(log N + k)`, overlap and
  disjointness checks use canonical physical addresses with VMM and non-VMM domains kept apart, and in-place
  safety needs an exact provenance check.
- **Quiescence:** stream exclusion spans enqueue and finalization with no unlocked gap. When completion is
  unknown, the runtime quarantines the memory rather than recycling it, and unknown capture stays quarantined
  for good.
- **Bounded waits:** collectives, downloads, and teardown keep their deadlines and report timeouts as the
  legacy runtime does. No wait becomes unbounded because the code moved.
- **Zero allocation on hot paths:** graph replay and the three exports in section 3.6 keep the four-part
  zero-allocation check, covering the linked call graph, collection statistics, fresh-thread mappings, and
  live allocation mutants.
- **PTX cache identity and trust:** the in-process cache keys on the full tuple of context, context generation,
  kernel identity, specification hash, and request route metadata, compared in full rather than by hash alone.
  The disk cache can't key on a content address, since the content isn't known before the emission the cache
  exists to skip, so its key carries the emitter build hash, the parameters hash, the architecture, and the
  route metadata. A context generation belongs only to the in-process key, since it means nothing to the next process, and the
  disk key carries the architecture in its place. Entries live in a `0700` directory reached by descriptor,
  and each one carries exact framing
  with a magic, a length, the key digest, the image kind, the route metadata, and a payload SHA-256. A reader
  verifies all of it and requires exact end of file, so a stale entry can't survive an emitter fix and a
  truncated or swapped entry is a miss rather than a module. Writers stage and rename through the path guard's
  discipline.
- **Proof obligations:** the `PAG-1` through `PAG-7` invariants, the Lean coverage and mutant counts, and the
  `ptxas` zero-spill matrix over the certified targets keep their owners and their negative controls. Moving
  the host doesn't retire a proof, and a wave that can't name the gate covering a shipping route doesn't ship
  that route.
- **Blackwell doesn't get certified by Hopper.** The legacy build carries an `sm_100f` flash-attention route in
  `rt_cuda_flash_fa4_sm100.h`, and A100 and H100 can't qualify it. Either live Blackwell hardware certifies the
  replacement route, or that header stays with the route failing closed behind its environment switch and its
  deletion waits for live `sm_100f` qualification. Deleting it on the strength of `sm_90a` results isn't
  available. The replacement in `hopper/hopper_blackwell.aln` has landed without that qualification, so the header
  is held today (still included by `rt_cuda_flash_b128.h:91` until cutover deletes `rt_cuda_flash_b128.h`). After cutover it stays only as reference source, not as a build input: it includes
  `rt_cuda_flash_fa4_cg2_sm100.h` and needs leaf objects, and the cutover deletes both.
- **Statistical claims carry over:** the approved design's wave non-inferiority gate and its public certification
  procedure aren't superseded by section 6.3, which gates this runtime against the legacy one. Where the two
  overlap, the stricter bound applies, and a public performance claim still needs the simultaneous interval
  procedure that design requires.
- **Fork and pinning:** a lock-free first-entry owner check covers every export and every escaped deleter, and
  the DLPack export turnstile stays fair.

Each item gets a named fault or concurrency test in the phase that implements it. A clean hardware memcheck
doesn't exercise any of them, so it doesn't stand in for those tests.

## 4. Phase Plan

At the landed snapshot, Phase 2 families are well ahead of Phase 1, and `ffi/`, `wire/`, `bridge/` and `smoke/`
don't exist there. Since then the first three have landed, along with the one builder that makes both artifacts
and the `ALIEN_ML_PURE_RT` switch in `lib/ml/runtime_build.aln`. Phase 1 still hasn't exited on the list below,
`smoke/` still doesn't exist, and the compiler prerequisite in section 3.6 is still open.

Phase 3 build work has started anyway, because wiring the targets doesn't need any of that to be finished and
finding out early what won't link is the point. As v11 is written, `make ml-rt-pure` builds and audits the daemon,
which serves the CPU backend and refuses CUDA, Vulkan and Metal. `make ml-lib-pure` doesn't link: the bridge
doesn't define the full `93`-symbol contract the builder's version script and DW aliases require, so the link
fails closed
and publishes nothing, and `make ml-runtime-pure` therefore leaves no pair behind either. The C runtime is still
the default for both artifacts, and that's the correct state until section 7 says otherwise.

- **Phase 1** builds `ffi/`, `core/`, `wire/`, `bridge/`, `smoke/`, and `builder/`, and it settles the risks
  that could sink the design. Exit needs the Tier-3 compiler prerequisite landed and proven, the flat state
  anchor with create, use, and destroy on different threads across `64` contexts, a deleter that frees host,
  mapped, and mock-CUDA buffers after destroy and `dlclose`, the guarded read and write-back, idle, busy, and
  attach-in-progress fork cases, bounded shutdown in every wait, the retained emitter closure measured for
  artifact size, startup and RSS, the differential harness with its legacy self-control, the generated
  baseline, environment, verb, and export manifests, the `--emitter-only` size mode, an AArch64 build with a CPU
  differential run, and
  real DW calls in both directions. The shared library doesn't cut over before that list passes.
- **Phase 2** adds CPU and IO, then CUDA, Hopper, distributed, and engine families. Each family lands with its
  differential traces and mock-driver failure tests. Darwin and Metal smoke checks close the phase.
- **Phase 3** switches the default, soaks, and only then deletes. Section 7 has the order.

The legacy binary stays the shipped default through Phase 2, with a build flag selecting the new runtime for
tests. There's no per-verb or per-path fallback inside one process, because tensors live in one runtime and the
new one may contain no C. A path that misses its gate blocks the family, and the only real fallback is whole
backend selection of the legacy binary.

## 5. Anti-Gaming Gates

`builder/` will hold a Pure-Alien gate that pre-push calls and that fails closed on a missing tool. It's planned;
so far `runtime_build_pure.aln`, `runtime_build_elf.aln`, `valgrind_gate.aln`, and `abba_stats.aln` have landed there.

- Zero C, header, Objective-C, CUDA, or assembly files under `ext/ml/rt_aln/`. The nine files in section 7.1
  live outside it and are named in this doc, so the gate doesn't need an exception list that grows.
- Zero C inside `.aln` string literals, zero leaf imports or leaf object references, and zero
  `(lambda (...) !cap ...)` annotations. The one named exemption is the `88` line C11 kernel prologue asset
  from section 3.5, which the gate pins by path and size and refuses to let grow or multiply. User kernel
  source arriving over the wire is data, and test fixtures that send it say so.
- Zero direct file opens outside `core/path_guard.aln`, with the DW file source, `alien_ml_ffi_dw_open`,
  daemon-owned session files, and fixed system paths under `/proc`
  and `/dev` as the named exceptions in the manifest. Zero raw `fx*`, `fx+`, or `fx-` on request sizes, offsets, strides,
  or extents outside `core/checked_size.aln`.
- Exactly one poison gate and one verb registry. The gate fails on a per-verb poison check, a prefix dispatch,
  a duplicate verb name or tag, and a verb or export that the manifests don't describe.
- No undefined signature companions and no link without `-Wl,-z,defs`. A build that needs an unresolved
  `xa_leafsig_*` symbol is a build that hasn't met the compiler prerequisite.
- At most `150` lines per definition and `50` direct files per directory, with no waivers for new code.
- No checked-in PTX or generated header dumps. PTX exists at run time, in the verified disk cache, or in a
  build-time pack that an Alien script produced.
- Import direction, narrowest caps per module, the split strictness rule from section 3.1, `alien-fmt --check`,
  and the symbol manifest for both artifacts.

## 6. Parity, Memory, Performance, and Hardware

### 6.1 Differential parity

The harness runs the legacy and new runtimes side by side over stateful sessions, across the socket, the
shared-memory ring, and the in-process library. A request-line count alone can't be the gate, because matching
text doesn't establish blob contents or caller buffers.

- **The oracle runs against itself first.** Every differential run includes a legacy-versus-legacy self-control
  over the same corpus, since six repeats of one `PLAN_PROFILE` request already produced several distinct
  replies from a single legacy session. A field the self-control shows moving has to be named below or the run
  is inconclusive, and a harness that can't pass its own control doesn't get to judge the candidate.
- **Normalization is typed and closed.** Each session keeps a one-to-one map between legacy and new tensor
  handles, and the harness checks slot reuse, generation bumps, staleness, aliasing, and scope against that map
  rather than erasing handles. Non-tensor identifiers and foreign output pointers compare by their identity and
  aliasing rules rather than by value. Session paths in `INFO`, `SHM_INIT`, and blob replies normalize through a
  named field list, and everything else compares byte for byte.
- **Variable fields get invariants, not exemptions.** Wall-clock fields, process and thread identifiers, and
  free-memory readings are variable where a reply carries them. `PLAN_PROFILE` timing values, their induced
  rank order, and membership at a top-k cutoff are variable fields. Compare full operation and kind lists by
  stable identity, not their measured rank, while checking identities, kernel names and counts against the
  plan inventory. Validate each reply independently: times are non-negative, its own entries are sorted by its
  own times within printed rounding, identities are unique, and per-kind totals and counts are consistent with
  the total. Two independent profiles need not have the same rank even when neither has a tie. Truncated
  `top_ops`, `by_kind` and `other_kinds` cases use deterministic-clock fixtures to compare cutoff membership
  exactly; an unstable cutoff without that fixture is inconclusive. Keep all remaining non-variable fields
  exact and do not ignore a whole reply.
- **Coverage comes from a matrix.** Every verb, frame type, export, environment name kept, and error path gets a
  row, with accepted, first-use, wrong-count, out-of-range, and malformed-last-argument cases. The corpus runs
  to at least `120,000` request lines on top of that matrix. Values differ from each other, so swapped
  parameters can't pass.
- **Observations go past replies.** Downloads, blobs, caller output buffers, and downloads after asynchronous
  writes compare bytes exactly, and the harness compares session, capture, staging, and poison state after each
  step. Failure injection fails each driver call in a verb and checks the state afterwards, and buffers ending
  at a `PROT_NONE` page catch reads that run long.
- **C ABI traces** cover singleton and multi-session use, poison on every session export, shutdown, overflow,
  DW ownership on success and failure, cross-thread create and destroy, forced collection with live foreign
  buffers, and a reentrant deleter. DLPack gets a trace per ownership rule in section 3.3, plus a detached host,
  mapped, and mock-CUDA export released on a fresh thread after destroy and `dlclose` with the memory proved
  gone rather than the counters proved zero. Each family also plants at least five faults, including a missing
  observer, and shows the committed tests catching them.
- **Named regression cases** cover the failure modes above: bounded shutdown idle in accept, receive, and the ring,
  during a partial frame, at startup, and on parent death, with an unchanged ring client woken each time;
  duplicate verb registration, prefix collisions, and topic-only verb names; geometry boundaries and the
  mutation cases from section 3.2; the path cases from section 3.5; `KERNEL_LOAD c11` success, a load from
  each artifact copied alone into an empty directory, forbidden
  tokens, a missing compiler, a hung compiler, and cache reuse; armed mapped writes on several threads; and an
  idle fork child that runs pooled work. Ring cases include wrap, timeout, and close and death, not only the
  happy path.

### 6.2 Memory

Valgrind is the tool here, because it observes the generated instructions. Linking an Alien object into a
Clang AddressSanitizer harness doesn't instrument that object's loads and stores, and a probe showed a
one-byte past-end read in Alien code exiting zero under ASan while Valgrind caught the same load and the C
positive control failed as expected. Resident-set and leak observations don't detect invalid accesses or races
either, so none of them stand in for a memory checker.

- `memcheck` covers single-threaded and parallel paths, session teardown, the library create and destroy
  cycle, detached DLPack release, and the ring. `helgrind` or DRD covers the worker pool, the export turnstile,
  the guard's per-thread records, and concurrent deleters. A path that no tool can observe fails closed rather
  than passing by absence.
- Parallel paths aren't excluded. Alien's own `par-let` teardown leaves `272` bytes possibly lost in thread
  spawning and thread-local allocation, so known runtime-only noise gets precise suppressions fingerprinted by
  tool, error kind, size, and the full allocation or access stack. A suppression that matches runtime frames
  under `ext/ml/rt_aln/`, or that silences a whole path, fails the gate, and each suppression names the runtime
  behavior that forced it and the version it was measured on.
- Planted faults prove the gate works with those suppressions in place. One negative control reads one byte
  past a buffer inside Alien and Typed Alien-S code on a parallel path, another races two workers on one flat
  word, and a third frees a pin twice. Each one has to fail the tool it's aimed at, in the same configuration
  the real suite uses.
- Because the library is linked `nodelete`, a `dlopen` and `dlclose` cycle can't prove unloading. The check
  instead requires mappings and resident set to stay flat after the first load, across ten cycles with worker
  threads that call exports and exit after `dlclose`. An unpinned library grew from `24` to `32` mappings in
  that test, and Valgrind's malloc leak check missed it.
- Stack depth is measured, not asserted. The harness paints a thread stack, runs one request, and finds the
  deepest changed byte for accepted, first-use, refused, and malformed cases, and it reports the Alien shadow
  stack beside the host stack.

### 6.3 Performance and size

The matrix is pinned before anyone measures, because a gate whose workloads get chosen afterwards isn't a gate.
Each row records its host class, backend, synchronization boundary, and metric direction, and the run records the
exact processor, GPU, driver, toolchain, and affinity it measured on. A row that didn't run blocks its phase.

- **Transport rows** on Linux x86-64 CPU: socket small RPC, ring text RPC, ring binary upload and download at
  `64 KiB` and at the maximum frame, a `4,096` input plan create, cold and warm startup, and cold and warm first
  kernel use per emitter family. The boundary is the reply received by an unchanged client, with the ring's
  publication sequence observed rather than assumed.
- **Compute rows** on Linux x86-64 CPU and AArch64 CPU: FP32 GEMM at `64x64x64`, `1024x1024x1024`, and
  `16x4096x4096`, a `16M` element elementwise and reduction chain, flash attention at one decode token and at
  `512` prefill tokens with `32` heads and head dimension `128`, an embedding bag of `1024` rows by `64`, and a
  `256 MiB` checkpoint save and load, each at one thread and at eight. The boundary is the completed reply,
  with worker joins inside it.
- **GPU rows** on H100 and on A100: the same GEMM and attention shapes, plan replay through
  `alien_ml_dlpack_plan_run_ptrs`, captured graph launch through `alien_ml_ffi_cgraph_launch_fast`, collectives on
  two devices, and the arena planner. Host latency measures enqueue to return on the caller stream, and device
  time measures to a stream synchronization the row names. Mixing the two in one number isn't allowed.
- **Library rows**: create and destroy, upload and download, tensor view, DLPack export and release, and the
  three hot exports from section 3.6 on a fresh thread and an attached one.

The protocol runs each row paired and interleaved in A-B-B-A order against the legacy binary, with an exact copy
of the legacy binary as a control arm. A result needs at least `24` A-B-B-A session blocks and `500` timed
iterations per arm, verified effective CPU affinity, and a stated synchronization boundary. Iterations inside one
session aren't independent, so the resampling unit is the whole block.

- **Pass rule:** the gate bootstraps block-level paired ratios with `B = 10,000` resamples and takes the
  one-sided `97.5%` upper bound on each of at most two looks. Latency passes only when that bound on
  `candidate / legacy` sits at or below
  `1.03` for the median and `1.10` for p99. Throughput runs the other way, so the bound on
  `legacy / candidate` has to sit at or below `1.03`, since an upper bound on candidate throughput would reward
  being slower. Startup and warm first kernel use stay at or below `1.03` on the same latency ratio, cold
  emission stays at or below `1.1` seconds for any one family with the disk cache making the second process
  warm, and a clean build of both artifacts stays at or below `2x` the legacy build and inside ten minutes.
- **Inconclusive is predeclared.** A control arm outside its limits, a host that throttles, or an interval
  that straddles the bound makes the row inconclusive rather than green. The release decision has at most two
  predeclared looks and a total
  one-sided error budget of 0.05 per threshold. Allocate alpha=0.025 to each look, so each bootstrap upper
  bound uses the 97.5th percentile; define inconclusive using the corresponding lower and upper bounds.
  Exactly one unchanged-configuration rerun with double the blocks is allowed after an inconclusive first
  look, and both runs are reported. A different two-look procedure is permitted only with a predeclared joint
  calibration that proves the same total error bound. The stricter carried-over GPU and simultaneous
  public-certification procedures remain independent requirements. A second inconclusive result blocks the
  family. Nobody reruns until a number looks good, and nobody drops a row after seeing it. The `1.01` control
  limit applies to the median ratio. The p99 control must meet the same `1.10` upper bound as the candidate.
  The `500` iterations are the total per arm across all blocks. The interval is the two-sided `95%` bootstrap
  interval, whose upper end is the one-sided `97.5%` per-look bound.
- **Memory:** steady resident set stays at or below `1.10x` the legacy binary on the same session, and peak
  resident set on a maximum-frame session stays at or below `1.25x`. The prototype's `63.8%` steady growth
  would fail both, which is the point of writing them down. A family that can't meet a limit blocks its phase
  instead of waiving it.
- **Size:** each artifact stays at or below `12,582,912` bytes and the pair at or below `25,165,824`, checked by
  `build/alien-run --lib-dir lib tools/scripts/check-ml-rt-size.aln --check --emitter-only --bin
  ext/ml/build/alien-ml-rt --lib ext/ml/build/libalien_ml_rt.so`.
  That mode fails closed when either path is missing or unbuilt, as section 3.1 requires.

The legacy baseline is reproducible because the toolchain is named. At `2a5e030afd` on Linux x86-64, with
`CC=gcc` at GCC `14.4.1`, GNU `ld` `2.41`, and the tree's own `build/alien`, `make ml-runtime CC=gcc` produced
a `9,392,088` byte daemon and a `9,870,800` byte library, `19,262,888` bytes together. Clang produces a different number, which
is why the toolchain is part of the figure. Artifact provenance records the commit, the compiler and linker
versions, the flags, and
the Alien build, and a comparison across toolchains isn't a comparison.

### 6.4 Hardware

Certification runs live on `2x H100` and on A100, covering `sm_80` and `sm_90a` routes, collectives, graphs, and
the arena planner. The GPU smoke program is the entry point and needs `--require-gpu`, so a missing driver can't
turn into a pass.

- All four `compute-sanitizer` tools run on every shipping route they apply to: `memcheck`, `racecheck`,
  `initcheck`, and `synccheck`, each reporting zero errors, with leak checking on where the tool supports it.
  Adding tools as families land would let a route ship under `memcheck` alone. A route that a
  tool can't run on says why in the gate output, and a planted fault per tool proves the tool would have caught
  something.
- Blackwell follows section 3.8. Live `sm_100f` hardware certifies the replacement flash-attention route, or the
  legacy header stays and the route fails closed until that hardware exists.
- Vulkan qualifies on Linux with a real device, and Darwin keeps the MoltenVK probe and fallback cases from
  section 3.7 under macOS CI. Metal qualifies on Darwin with a clean build of both artifacts, unchanged callers,
  and a smoke check that exercises the helpers that used to come from the leaf object.

A run that didn't happen on hardware says so, and mock-driver results never stand in for a hardware row.

## 7. Phase 3 Cutover, Soak, and Deletion

The build system gets there in two moves, and only the first one is safe to land early. Explicit targets come
first: `make ml-rt-pure`, `make ml-lib-pure` and `make ml-runtime-pure` in the top-level `Makefile`, with
`rt-pure`, `lib-pure` and `runtime-pure` in `ext/ml/Makefile` delegating to them behind one shared tools
prerequisite, plus `test-ml-rt-aln-pure` for the build hook suite alone. The library switch suite isn't
duplicated there, because `test-ml-cpu` discovers both among the `rt_aln` suites and the standalone target
stays the one suite whose completion marker its recipe can require by name. The build targets call the one builder in
`ext/ml/rt_aln/builder/runtime_build.aln`, which stages only `lib/`, `ext/ml/rt_aln/` and the kernel emitters,
so no legacy C source or leaf object can reach either link even while the tree still holds them all. The daemon
takes the `-pure` name that `lib/ml/runtime_build.aln` already publishes for a checkout, the shared library keeps
its SONAME in a folder of its own, and the pair target publishes both as one verified generation. A current
single artifact is a stamp cache hit, so a warm `ml-rt-pure` leaves the daemon on the same inode. The pair has no
cache of its own, and `ml-runtime-pure` stages both artifacts afresh before it replaces `current/`, so that
claim doesn't carry over to it. Neither default artifact is overwritten either, and that isn't a property of the
default names alone. Each recipe checks its output first and refuses an empty value, the checkout root as a pair
directory, a `..` segment, a symlink in any prefix of the path, or any path whose lexical or canonical
form lands on a legacy artifact. Normalization only ever says no here. The builder still gets the caller's spelling intact, because
resolving a path for it would hide exactly the links its own `lstat` and `O_NOFOLLOW` checks exist to catch.
The unset library default now follows the Makefile on Linux, and `0` names the legacy rollback. That default is split by backend rather than wholly pure: the pure daemon serves CPU, while a legacy companion beside it serves CUDA, auto, Metal and Vulkan, because `cli_cuda_session_dispatch` hasn't got live core or attention drivers. A standalone pure daemon therefore refuses an opened CUDA context, and its builder refuses a stale companion beside an explicit output, since the daemon would exec whatever sits at that name. Before any exec the pure daemon checks the companion's owner and mode and settles the mock CUDA override for `cuda` and `auto`, so a named mock that won't load fails by key and value instead of letting `auto` serve CPU. The companion and this paragraph go away together when pure GPU dispatch lands.

Moving the defaults is the second move, and it's step 3 below rather than a build cleanup anyone can do on the way
past. The Linux default now links the pair with all `93` exports through that switch, while Darwin keeps the legacy
default because the builder makes native ELF for Linux only and CI builds `ml-runtime` on macOS too. That split
doesn't retire the gates in step 2: the soak, hardware rows and deletion waves still have to prove the exact tree,
and the legacy suites that audit packed PTX, relocated builds or C sanitizers name the rollback until they move. The SDK adapters don't wait for any of that: `make -C ext/ml
sdk-adapters` already links each adapter with its Typed Alien-S helpers and the shader overlay the emitters write,
and nothing else in `ext/ml/` takes part, so deleting the C runtime can't take them with it.

1. Re-generate the manifest against the landing tree, including hidden and config paths, generated references,
   and C inside `.aln` strings. It lists every legacy file, its consumers, and the replacement module and test.
2. Prove parity, memory, performance, and hardware certification on the exact tree being cut over. Anything
   skipped names itself and blocks.
3. Switch every consumer together: `Makefile`, `ext/ml/Makefile`, `lib/ml/runtime_build.aln`, and `.github/` CI,
   which invokes the leaf builder directly today. A clean-tree consumer check has to find nothing still pointing
   at the C host or the builders, and `check-ml-rt-size.aln` retires its tracked-header budgets in this change.
   During the soak the deliberately surviving legacy-only route stays selectable, so the consumer check
   distinguishes the clean default from that one named route instead of failing on its own rollback plan.
4. Run the full matrices on the switched default and refresh benchmark results if a number moves. Then freeze a
   normalized golden corpus from the legacy binary while it still exists, because the parity gate needs something
   to compare against after deletion.
5. Soak for at least seven days of real use with the legacy files intact and selectable. Rollback here is a
   one-line switch revert, and the soak restarts if a parity or performance fix lands.
6. Delete in an order that keeps every intermediate tree buildable: C-emitting leaf suites and leaf mirrors
   first, then the C host, or both atomically where a consumer needs it. Each deletion names the tests that stay
   and replays the faults the removed suite was known to catch. The files in section 7.1 stay, and the bulk
   deletion waits for the engine packages in section 7.2. Darwin's Metal and Vulkan routes aren't deleted before
   their clean builds and fallback cases pass.
7. Remove mock drivers that only served deleted suites, packer scripts with no consumer, stale ratchet entries,
   and dead build variables, then ratchet the `ext_ml` size budgets down to what remains.

A pinned legacy build stays available outside the tree through deletion validation, so intermediate changes
still have an oracle to run against. Rollback after deletion means reverting the deletions in order and then
the switch, since reverting the switch
alone points the build at files that no longer exist. The cutover tests that restore procedure for both artifacts
before anyone needs it.

### 7.1 Files that stay

Nine C-family files survive the bulk deletion, and the manifest pins them by name. All of them are in `ext/ml/`:

- **Five SDK adapter files** (`2,521` lines): `rt_vulkan_ops.c`, `rt_vulkan_ops.h`, `rt_vulkan_spirv.h`,
  `rt_metal_ops.m`, and `rt_metal_ops.h`.
- **Three public C API headers** (`1,131` lines): `rt_ffi_api.h`, `rt_dlpack.h`, and `rt_dw_stream.h`.
- **One held header** (`546` lines): `rt_cuda_flash_fa4_sm100.h`, until live Blackwell `sm_100f` hardware certifies
  its replacement. Section 3.8 has the rule. The first eight files stay for good.

The C11 kernel prologue from section 3.5 isn't a tenth file. It lives in `rt_common.h` today and becomes a planned
data asset of the new runtime before that header goes.

This list is also where the two deletion counts in the tree part company, so it's worth saying plainly rather than
letting a deletion wave pick one. This design keeps nine files out of `188` and deletes `179`. The checker in
`tools/scripts/check-ml-phase3-cutover.aln` reports `legacy_c files=183`, because its `retained_sdk` class holds
the five SDK adapter files and nothing else. The four disputed headers are `rt_ffi_api.h`, `rt_dlpack.h` and
`rt_dw_stream.h`, the three public C API headers the bridge builds against, and `rt_cuda_flash_fa4_sm100.h`, which
stays until live Blackwell hardware certifies its replacement. The checker counts all four as `legacy_c`, and its
strict post-cutover allowlist would refuse a tree that kept them, so neither number is a typo and `183` isn't
permission to delete the headers. Step 1 above has to teach the checker and the generated manifest this list,
with the held header's release condition attached, before the bulk deletion or the strict gate can mean anything.

### 7.2 Engine packages have to build first

The deletion also removes inputs of the engine packages beside the runtime, so it waits until all `11` of them
(`audio_gpu`, `diffusion`, `dw_gpu`, `embed`, `fsm`, `hopper`, `moe`, `rocm`, `serve`, `train`, and `vlm`) build as
Pure Alien without a file from the deletion set. Only `audio_gpu` does today.

- **The shared CUDA driver shim goes first.** Nine packages, all but `audio_gpu` and `rocm`, compile
  `ext/ml/hopper/h100_cu_driver.c` (`254` lines). A planned Pure-Alien shim replaces it before the bulk deletion. It
  opens `libcuda` through `dlopen` and `dlsym` and keeps the helper names and error codes the packages call, so
  the C file isn't on the kept list.
- **The shim alone doesn't reach `11/11`.** The Makefiles of `diffusion`, `dw_gpu`, `moe`, `rocm`, `serve`, `train`,
  and `vlm` also build `*_leaves.aln` files, and `dw_gpu` builds its Gate Z preload library from
  `ext/ml/dw_gpu/dw_gate_z_preload.als`. Those inputs need replacements outside the deletion set too.
- **Package headers need a decision.** Public headers such as `ext/ml/moe/alien_moe_cuda.h` aren't among the nine
  files. Each one gets a generated replacement or a reviewed entry in section 7.1 before the deletion.

## 8. Risks and Spikes

1. **Compiler prerequisite (core, Phase 1, gating the library cutover).** Typed Alien-S can't call libc or a
   driver function pointer in a `-z defs` link, the guard has no jump, the fork gate doesn't exist, and the DW
   ABI can't be exported. Test: a freestanding object that calls `pthread_key_create` and an indirect driver
   pointer under `-Wl,-z,defs`, plus real DW calls in both directions with a source vtable, on x86-64 and
   AArch64, against the retained headers with only the section 3.4 `alien_ml_ffi_last_error` comment
   amendment.
2. **Flat state and threads (core, Phase 1).** Test: create, use, and destroy across different threads with `64`
   contexts, forced GC with live foreign buffers, a reentrant deleter, and a deleter on a fresh thread after
   destroy and `dlclose`.
3. **Guarded access and shutdown (core, Phase 1).** Test: truncation during a read, a write-back, and a
   download, several workers armed at once, the ported sigbus suite, a full disk on write, and bounded
   `SIGTERM` and `SIGINT` exit in every daemon wait.
4. **Fork (core, Phase 1).** Test: an idle child that creates a session and runs pooled work, busy,
   attach-in-progress, concurrent, and Vulkan children, a child that exits while another thread holds the guard
   lock, and a parent control for each.
5. **Emitter closure (core, Phase 1).** Test: every planned entry retained, then size, compile time, startup,
   RSS, and cold and warm first use, choosing between in-process `-Os` and build-time packing by those numbers.
6. **Typed Alien-S linking (core, Phase 1).** Static state, a foreign-thread deleter, and `--link-lib` into a
   shared library already ran in a spike, but that link didn't use `-z defs`. The phase still has to prove the
   signal object, the hot entries, and wide SIMD on x86-64 and AArch64 under `-Wl,-z,defs`, with identical bits
   and timings against the C kernels.
7. **Vendor layouts and CPU speed (core, Phase 1 and 2).** Offset and size tests run against installed headers.
   CPU kernels time at small sizes and at one and eight threads before a family claims parity, and the `.als`
   boundary growing past a handful of kernels is a design signal. `13` `simd_*.als` files have landed, so that
   review is due.
8. **Size (core, every phase, reported rather than gated).** Families report lines landed against lines
   replaced under the manifest rules. V11 retired the `35K` and `25K` stops that this risk used to carry, for
   the reason section 1.2 gives, and the risk that remains is the ordinary one: a runtime this large is a
   maintenance cost whether or not the C original is still beside it. Shrinking it is follow-up work with its
   own evidence, not a precondition for deleting the duplicate.
9. **Vulkan and Metal (non-core, Phase 2).** Both have thin coverage and plenty of platform behavior, and Darwin
   Vulkan has build and fallback evidence rather than live parity. Settle by spike or test in Phase 2, keeping
   the legacy binary selectable for a backend that hasn't reached parity, and don't delete either route first.
10. **Blackwell (core, before deletion).** No `sm_100f` hardware has run this design's route. Test: live
    certification, or the legacy header stays with the route failing closed.
11. **Registry completeness (core, Phase 1).** A generated verb manifest is only as good as the inventory it
    comes from. Test: the legacy self-control over the full corpus, topic-only names rejected, and every verb in
    the manifest reached by at least one differential case.
12. **Engine package inputs (core, before deletion).** The driver shim and the package leaves have no landed
    replacement. Test: all `11` packages build and pass their suites in a tree without the deletion set.

## 9. Decision Record

- Draft v1 proposed heap-held state, `i64` handles, whole-program strictness, and a library that unloads. Review
  reproduced failures for each one, so v2 replaces them with flat foreign state behind a Typed Alien-S anchor,
  full-width `int` handles with per-type validity, split strictness, and a pinned library.
- V2 also names the compiler prerequisite, keeps the public headers and the Metal boundary, freezes the ring and
  the environment, and gives the parity, memory, and performance gates numbers they can actually be judged by.
- V3 removes the reaper, since a deleter that frees its own buffer doesn't need a consumer. It moves the fork
  gate into the compiler runtime where it can run before attachment, gives the daemon one shutdown descriptor
  instead of a poll, links the library `nodelete` instead of pinning it at run time, and puts verb names, poison,
  geometry, and paths under single owners with generated manifests. It also keeps `KERNEL_LOAD c11` with a named
  exemption, restores the per-artifact size budget, drops the mixed-perimeter headline, and says plainly which
  Typed Alien-S capabilities a spike proved and which ones the prerequisite still owes.
- V4 applies the Round 3 replacement texts: Darwin signal masks, profile comparison by identity, busy-child
  create and error reporting, Mach-O leaf addresses, and the smaller corrections to fork locks, the embedded
  prologue, poisoned exports, hot entries, the landing adapter, CUDA context binding, and two-look statistics.
- V5 gives the busy fork child error storage that exists before it needs it, keeps writable `TBE_MMAP_OPEN`
  inside path confinement, and closes three smaller corrections.
- V6-V8 (Round 5) settle section 3.4 fork prepare ordering (allocate before try-lock, no allocation on a second
  fork in a busy child), add `alien_ml_dlpack_abi_version` to the freestanding list in section 3.6, and finalize
  the single fallback-word exception for `alien_ml_ffi_last_error` plus its header comment amendment.
- V9 (Round 6) warms up an interposed allocator with one `malloc` allocation and free before
  loader-time initialization creates the per-thread key or registers the fork handlers, and a test
  forks a directly linked C host that runs with a preloaded jemalloc from its main thread and from a
  fresh thread before any export has created a record. Section 3.6 now points at the busy-child rule
  of section 3.4 instead of restating the error text.
- V10 syncs the doc with `68ebb2edf0`. It sets the export contract at `93` symbols and records that the builder
  still publishes `104`, replaces the planned directory layout with the landed one, names the nine files that
  outlive the cutover, puts the engine packages and their shared driver shim ahead of the bulk deletion, and
  reports that the landed runtime is past its size budget.
- V11 supersedes that stop rather than the counts behind it. It retires the `35K` production and `25K` test
  budgets as phase gates, keeps the original ratios and the counting rules, and says plainly that the replacement
  isn't smaller than what it replaces. It also records the Phase 3 build targets, which ask the one builder for
  the Pure Alien daemon, shared library and verified pair beside the defaults, and it leaves every other gate
  where it was: the pair doesn't link yet, the daemon is CPU only, Darwin has no Pure Alien route, and the defaults move
  in section 7 step 3 or not at all.

## Appendix A. Runtime Environment Names

These `125` names are the ones the runtime artifacts read, from the exhaustive scan section 3.5 describes:
all of `ext/ml/` with comments stripped, following literal and ternary `getenv` arguments, wrappers whose
parameter reaches `getenv`, string tables indexed into a call, macro concatenation, and the Alien getters.
The scan found `211` names in total. The other `86` belong to mock drivers and tests or to other products and
build tools, and the generated manifest classifies every one of them rather than dropping them. Phase 1
generates this list into that manifest with a kept or retired decision per name, and the gate fails when the
tree disagrees.

```text
ALIEN_C1D_TILE ALIEN_METAL_NO_SIMDGROUP ALIEN_ML_ALLOW_MOCK ALIEN_ML_ALLOW_UNSAFE_PATHS
ALIEN_ML_BULK_DIRECT_CG ALIEN_ML_BULK_PIN_ARENA ALIEN_ML_BULK_PREALLOC ALIEN_ML_COLRED
ALIEN_ML_CP_AC ALIEN_ML_CUBLASLT_LIB ALIEN_ML_CUBLAS_LIB ALIEN_ML_CUDA_CAST ALIEN_ML_CUDA_LIB
ALIEN_ML_CUDA_POOL_MAX_MB ALIEN_ML_CUDA_POOL_MIN_FREE_MB ALIEN_ML_CU_POOL_MAX_MB
ALIEN_ML_DETERMINISTIC ALIEN_ML_DEVICE_ID ALIEN_ML_DISABLE_HSOC_FA3 ALIEN_ML_DISABLE_HSOC_GG
ALIEN_ML_DISABLE_HSOC_RMSNORM ALIEN_ML_DISABLE_SM90A_F16_ACC ALIEN_ML_DIST_ASYNC_AUDIT
ALIEN_ML_DIST_FAST_EXCHANGE ALIEN_ML_DIST_FAULT ALIEN_ML_DIST_GRAPH ALIEN_ML_DIST_GRAPH_DRAIN_ASYNC
ALIEN_ML_DIST_GRAPH_MARK_STRIDE ALIEN_ML_DIST_HOSTRED_BYTES ALIEN_ML_DIST_HOSTRED_FORCE
ALIEN_ML_DIST_HOSTRED_THREADS ALIEN_ML_DIST_INLINE_BYTES ALIEN_ML_DIST_MULTIMEM
ALIEN_ML_DIST_ONESHOT_BATCH_WAIT ALIEN_ML_DIST_ONESHOT_BYTES ALIEN_ML_DIST_ONESHOT_MARKS
ALIEN_ML_DIST_ONESHOT_TRANSPORT ALIEN_ML_DIST_REJECT_TOGETHER ALIEN_ML_DIST_TRUSTED_BYTES
ALIEN_ML_DIST_TWOSHOT_BYTES ALIEN_ML_ENABLE_SM90A_WGMMA ALIEN_ML_EP8_FORCE_REMAT ALIEN_ML_FA4_B256
ALIEN_ML_FA4_BWD ALIEN_ML_FA4_CG2 ALIEN_ML_FA4_SM100 ALIEN_ML_FA_B128 ALIEN_ML_FA_GQA_DECODE
ALIEN_ML_FLASH_BWD_V2 ALIEN_ML_FORCE_GQA8_TC ALIEN_ML_FP8_FAST_ACCUM ALIEN_ML_FP8_LT
ALIEN_ML_FP8_LT_AUTOTUNE ALIEN_ML_FP8_LT_FORCE_FALLBACK ALIEN_ML_FP8_NATIVE ALIEN_ML_FUSED_SILU_GEMM
ALIEN_ML_GEMM_EPI_NO_LT ALIEN_ML_GEMM_FP32_REDUCTION ALIEN_ML_HSTU_FAST ALIEN_ML_HSTU_SCRATCH_FLOATS
ALIEN_ML_HSTU_TC ALIEN_ML_LLAMA3_ALLOW_PRESEED ALIEN_ML_LLAMA3_BATCH_INVARIANT
ALIEN_ML_LLAMA3_CONTROL ALIEN_ML_LLAMA3_FAST_NORM ALIEN_ML_LLAMA3_FOLD_NORM ALIEN_ML_LLAMA3_FUSE
ALIEN_ML_LLAMA3_GEMM ALIEN_ML_LLAMA3_L3_SPLITS ALIEN_ML_LLAMA3_ONESHOT_BYTES
ALIEN_ML_LLAMA3_OV_BLOCKS ALIEN_ML_LLAMA3_OV_PRIO ALIEN_ML_LLAMA3_STEP_GRAPH ALIEN_ML_LT_BF16_SWEEP
ALIEN_ML_LT_COLD_BUCKETS ALIEN_ML_LT_NO_STALL_CACHE ALIEN_ML_LT_TUNE_BUDGET_MS
ALIEN_ML_LT_TUNE_MIN_HITS ALIEN_ML_LT_TUNE_SCRATCH_MB ALIEN_ML_MULTI_PACK_KERNEL
ALIEN_ML_NCCL_LAUNCH_WAIT_MS ALIEN_ML_NCCL_LIB ALIEN_ML_NCCL_TIMEOUT_MS ALIEN_ML_NO_CUBLAS
ALIEN_ML_NO_CUBLASLT_GEMM ALIEN_ML_NVFP4_FAST_GEMV ALIEN_ML_P2P_SHM_W2 ALIEN_ML_PATH_ROOTS
ALIEN_ML_PLAN_ARENA ALIEN_ML_PLAN_CGRAPH ALIEN_ML_PLAN_CG_BATCH_COPY ALIEN_ML_PLAN_CG_BIND
ALIEN_ML_PLAN_CG_PATCH ALIEN_ML_PLAN_CG_PATCH_RELEASE ALIEN_ML_PLAN_CUDA_ARENA
ALIEN_ML_PLAN_CUDA_ARENA_MAX_BYTES ALIEN_ML_PLAN_LT_GEMM_NO_LT ALIEN_ML_POOL_SPIN_US
ALIEN_ML_QD_DISABLE_FAST ALIEN_ML_QGEMM_IMPL ALIEN_ML_SHM_DMA_CAP ALIEN_ML_SHM_DMA_CHUNK_KB
ALIEN_ML_SHM_DMA_FORCE ALIEN_ML_SHM_DMA_MIN_BYTES ALIEN_ML_SHM_DMA_ZC_CTAS ALIEN_ML_SKINNY_GEMM
ALIEN_ML_SK_PREFER_F32_INPLACE ALIEN_ML_SK_TUNE_BUDGET_MS ALIEN_ML_STATIC_WEIGHTS ALIEN_ML_SYM_GEMM
ALIEN_ML_TBE_FAST ALIEN_ML_TBE_PREFETCH ALIEN_ML_TF32 ALIEN_ML_THREADS ALIEN_ML_TOPK_FAST
ALIEN_ML_VIT_FORCE_SPLITK_TEST ALIEN_ML_VIT_GEMM_SWEEP ALIEN_ML_VIT_GEMM_SWEEP_MS
ALIEN_VD_CONV_NARROW CUDA_DEVICE_MAX_CONNECTIONS LD_LIBRARY_PATH NCCL_CONF_FILE NCCL_SHM_DISABLE
TMPDIR XDG_CACHE_HOME
```

## Appendix B. Shared Library Exports

These `93` symbols are the whole dynamic export surface of the new Linux `libalien_ml_rt.so`. The legacy C library
exports all of them except `alien_ml_bridge_dispose`.

```text
alien_ml_bridge_dispose alien_ml_ctx_pool_stats alien_ml_ctx_set_pool_cap_mb alien_ml_ctx_trim_pool
alien_ml_dlpack_abi_version alien_ml_dlpack_from_dlpack alien_ml_dlpack_get_stream alien_ml_dlpack_load_ptx
alien_ml_dlpack_plan_patch_stats alien_ml_dlpack_plan_run_ptrs alien_ml_dlpack_plan_stats
alien_ml_dlpack_rebind_cuda alien_ml_dlpack_set_stream alien_ml_dlpack_wrap_cuda alien_ml_ffi_abi_version
alien_ml_ffi_adam_clippy_step alien_ml_ffi_adam_clippy_v3_step alien_ml_ffi_cgraph_begin
alien_ml_ffi_cgraph_end alien_ml_ffi_cgraph_free alien_ml_ffi_cgraph_launch_ex
alien_ml_ffi_cgraph_launch_fast alien_ml_ffi_create alien_ml_ffi_cuda_sync alien_ml_ffi_destroy
alien_ml_ffi_dlpack_export alien_ml_ffi_dlpack_stats alien_ml_ffi_download alien_ml_ffi_download_async
alien_ml_ffi_download_f32 alien_ml_ffi_download_f32_as_f64 alien_ml_ffi_download_multi alien_ml_ffi_dw_close
alien_ml_ffi_dw_next_batch alien_ml_ffi_dw_open alien_ml_ffi_exec_cmd alien_ml_ffi_ext_multi
alien_ml_ffi_fp8_lt_gemm_ex alien_ml_ffi_fp8_lt_prepare alien_ml_ffi_free alien_ml_ffi_gpu_create
alien_ml_ffi_gpu_is_cuda alien_ml_ffi_last_error alien_ml_ffi_live_state alien_ml_ffi_nccl_alltoall
alien_ml_ffi_nccl_alltoallv alien_ml_ffi_nccl_comm_sync alien_ml_ffi_nccl_comm_wait
alien_ml_ffi_paged_attn_step alien_ml_ffi_pinned_alloc alien_ml_ffi_pinned_free alien_ml_ffi_plan_run
alien_ml_ffi_plan_run_handles alien_ml_ffi_plan_run_repeat alien_ml_ffi_plan_sync_io alien_ml_ffi_qgemm_step
alien_ml_ffi_quant_matmul alien_ml_ffi_rowwise_adagrad_step alien_ml_ffi_rpc alien_ml_ffi_scratch_cas
alien_ml_ffi_session_id alien_ml_ffi_shampoo_create alien_ml_ffi_shampoo_destroy alien_ml_ffi_shampoo_step
alien_ml_ffi_stats alien_ml_ffi_swish_ln_bwd alien_ml_ffi_swish_ln_fwd alien_ml_ffi_swish_ln_prepare
alien_ml_ffi_tensor_ptr alien_ml_ffi_tensor_view alien_ml_ffi_upload alien_ml_ffi_upload_async
alien_ml_ffi_upload_direct alien_ml_ffi_upload_f32 alien_ml_ffi_upload_f32_from_f64
alien_ml_ffi_upload_multi alien_ml_ffi_upload_multi_into alien_ml_ffi_wgmma_grouped_gemm
alien_ml_ffi_wgmma_jagged_attn_fwd alien_ml_ffi_wgmma_prepare alien_ml_ffi_write
alien_ml_test_shampoo_reg_stats rt_dw_dense_ref rt_dw_hash_ref rt_dw_source_fd_open rt_dw_source_file_open
rt_dw_source_mem_open rt_dw_stream_acquire_gpu_batch rt_dw_stream_create rt_dw_stream_destroy
rt_dw_stream_release_gpu_batch rt_dw_stream_start rt_dw_uhm_ref
```
