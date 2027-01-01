# Alien Daily Changelog

Daily engineering summaries of `main` since Alien's initial public snapshot (`9e1daddf40`, `2026-12-02`, `America/Los_Angeles`). Each daily page (~1 page) covers important new features, performance wins, bug fixes and hardening, and formal verification and testing milestones. Every community GitHub PR and issue contributor is credited with their public `@handle` and clickable PR/issue link (with no cap on how many contributors are thanked; inline or cleanly grouped on high-volume days).

**Coverage:** `2026-12-02` through `2026-12-29` (`28` complete days, `13,166` first-parent commits on `main` after the initial snapshot).

## Unreleased
- **A queued WebSocket Pong no longer waits for another frame:** the plain `ws://` reader keeps one automatic Pong in flight and the latest Ping queued behind it (RFC 6455 5.5.3), but it only looked for the writer acknowledgement when a frame arrived, so a client waiting for that Pong and a reader waiting for the client deadlocked until a timeout closed the connection. The reader now waits on the socket in short slices while a Pong is queued, dispatching the latest queued Pong between slices once the writer acknowledges. Socket data, EOF, polls and receive deadlines keep their usual timing, and a Ping flood still coalesces to the latest Ping. `t29` sends Ping pairs in single TCP writes and also covers a writer stuck on a peer that isn't reading, frames split across slices, and a large fragmented message in front of thousands of queued receives, which the reader doesn't scan per frame.
- **`dist-alnr-kill9` returns only when the shard's files are closed:** the kill used to settle for the end of stdout and the timeout wrapper's status, and neither one says that the node, a grandchild, has finished leaving, so a caller that opened the data directory at once could still find it locked. The library now records the process group from its own shell before the node runs, then waits until every thread of every process in that group is a zombie or has gone (a multi-threaded node's leader can be a zombie while a sibling thread is still tearing down), which it does before reaping the wrapper that keeps the group number ours. Callers don't retry anything, the node's reported pid still isn't trusted, and a kill whose group teardown check cannot run (EMFILE, a missing or masked /proc, a sys-exec failure) answers -1 rather than claiming the wrapper's 137. A new multi-threaded check (the test binary itself as the node, holding its data-directory lock with a 512 MiB mapping faulted in) covers the thread-wait directly, alongside the stopped-node check.
- **The web profiler stand-ins wait for the process they just started:** each one counts the complete lines of the shared process record before it spawns a child or helper, then waits for that count plus the processes it started. A load that leaves a process holding its stderr open no longer treats the server's three earlier lines as proof that its own process has recorded itself, so cleanup can't kill that process before the check can see it. The waits keep their existing bounds, and the profiler itself doesn't change.
- **Timing tests get a census and a conversion design:** the new [design](designs/compiler/timing-test-conversion-design.md) explains why single-sample timing can't gate a release, and it sequences work counts, deadline polling and variance-derived bounds. A Pure-Alien census script recomputes every count from the reviewed sites and requires each exact bound inside its anchored lines, so no threshold changes on trust.
- **New features get offered an author-owned home first:** triage now reads the policy in `AGENTS.md`, which is
  where both the operations catalog and the review playbook already sent it, rather than in `CONTRIBUTING.md`.
  A feature that can live as a package starts in `alien-deps` with its author setting the scope and pace, while
  compiler features, runtime primitives and correctness fixes stay in core because nothing downstream can supply
  them. The policy also tells triage to say plainly that `alien-deps` is young; its hosted CI is green on
  `8152d7888705`, but that isn't a mature ecosystem yet.
- **The Vulkan job dispatch leaves C:** `ext/ml/rt_vulkan_dispatch.c` is deleted, and a freestanding Typed Alien-S leaf stages each job's slices, runs its operation through the retained SDK adapter, and frees every handle on success and failure alike. Typed Alien-S reserves the `rt_` symbol prefix, so the leaf uses `vkdisp_` names and each link binds them to the adapter symbols, exactly as the pure Vulkan drivers already did. A recording-mock suite in the C7C test checks the exact adapter trace for 200 cases, covering every operation, a failure at every step, every input mask, every transpose-flag pair, a free that fails, unknown ops, and bad embed kinds above i32 range. The leaf is bigger and a little slower than the C it replaces: its exact `.text` section is 2,038 bytes against 1,174 at `-O2` (+74%) and 1,675 against 957 at `-Os` (+75%, GCC 14 with `-fPIC` on x86-64), while dispatch overhead measured about 31 ns against about 27 ns. An earlier draft of this bullet compared `size` totals instead, which fold the C object's `.eh_frame` and `.rodata` into its text column and flatter the leaf, since the leaf carries neither section. It builds for x86-64 and AArch64 Linux, Android, and Darwin, though the Darwin `ld64 -alias` link itself wasn't executed, because this work ran on Linux.
- **The Android mobile ML audit needs a real `sdot` instruction now:** the check searched the whole disassembly for the
  substring `sdot`, so a symbol called `neon_as_sdot_i8_i64` could pass a library that contained no DotProd instruction at
  all. The matcher now requires an address field, the exact mnemonic in the instruction column, and a vector destination,
  and planted controls run even without an NDK: a symbol-only listing fails, while the LLVM, GNU, raw-word, indexed and
  64-bit instruction forms each pass. A dead duplicate of the diffusion CUPTI classification kernel goes in the same change,
  because every build and test already uses the shipped Typed Alien-S copy. The Pure-Alien CUPTI gate that replaced the C
  shim also audits through the libcupti the program actually linked, since a search path could otherwise shadow that copy
  with an unversioned or newer one, and its Makefile rule passes the caller's `ALIEN_IR_VERIFY` to the compiler. The gate
  counts loaded objects by their program headers rather than probing names or trusting a relocation bias, so two
  separately loaded copies refuse at `-7` even when they share a soname or a bias of zero, and it copies the one copy's
  loader name under the loader's lock so a close right after the walk can't leave it reading freed memory. Its callback
  reads a direct index the subscribe built, which makes an armed miss 5.05x faster than the retired shim in an
  interleaved mock benchmark (4.786 ns against 24.159 ns at the median).
- **The DW stream and Hopper microkernel refusal paths now have pure coverage:** a new rt_aln suite pins the DW public ABI numbers in the pure wire, the CUDA submit plans for streams with no history or no dense columns, the exact disable-flag spellings, the permanent and transient RMSNorm loader states, microkernel init rollback, and the dispatch guards that must refuse before they touch the driver. The C-ABI harness fixture now names retained files instead of the legacy implementations, so the cutover won't trip over it, while the held-file guard keeps both the live DW implementation and its retained header out of the Tier 1 list.
- **A replication frame can no longer wipe an `ALNR` follower:** a follower takes from a frame only a write. A frame with the
  local wipe of a snapshot install removed every row, was answered as a success, and left the follower's `HEALTH` counts as
  they were.
- **Intentional traps stop paying for core dumps, which makes the `v256` suite 5.7x faster under the CI runner:** the callee-saved guard helper ran each faulting program under a core limit of 0, and a piped core dump handler ignores 0, so 363 guard faults each went to the handler and the runner's own limit was undone. `ml.cabi_callee_guard` now exports `no-core-argv`, which sets the 1-byte limit the kernel does honor and keeps 0 as the fallback where there's no `prlimit`. The suite also puts its 165 bounds traps through that wrapper, checks the wrapper against a starting limit of 0, and compiles each pure-Alien host once instead of once per level (30 host compiles become 7). On four CPUs with the AArch64 qemu proof live, the suite falls from 137s to 24s, and every guard, trap, lane and signal check stays.
- **Wasm32 translation validation certifies pruned inlined helpers again:** the dead-twin pass now deletes a private helper it inlined at every call site, and the strict Stage 1 checker refused the result because it needs every source function to survive, so `--verify-compile` rejected honest Wasm32 libraries. Wasm32 certificates now fall back to the call-closed subset checker that native `--lib` objects already use, and `source_to_wasm_sound` proves the identical `WasmRefinesAirH` either way, since Stage 3 pins every claimed function into the optimized module first. New negatives keep the fallback honest: a pruned callee that something still calls, a wrong surviving body, an unknown extra function, and a manifest that claims a missing function all still fail. The Wasm32 driver also gained the source-export check native `--lib` already had, since neither checker can see an export dropped from AIR-L, metadata and binary alike, and live exploits now cover a dropped export, one rebound to its caller, decoy and symbol-keyed duplicate records, and rebinding across same-named functions in different modules, through an import alias, and under a partial `--verify-compile-fn` scope.
- **The Touch runtime headers stop declaring the engine to itself:** `am_runtime.h` falls 17% from 615 to 513 lines and `am_aot_rt.h` from 319 to 311, so `size.ext_touch.loc` is the measured 15,658, down 110 from 15,768 with no headroom and no library lines touched. The turn pipeline, the engine entries, the staged tables, the codec readers, the sized verifier variants, the six hidden arena prototypes and the dead slab sizes all go, because `am_runtime.c` was their only C caller and the tests that still call the symbols spell their own foreign declarations. `AM_WASM_NOINLINE` goes too, along with the `AM_WASM_OUTLINE_HELPERS` flag the Wasm build still passed to headers that no longer read it. The records and pinned constants stay whole, since the layout and VM pin scripts compare every field against the leaves, `am_vm_invoke` and `am_bc_verify_profile` stay because callers outside the engine are told to use them, and `am_rt_mk_str` stays because the Node addon's ABI check matches its sources against these headers. The ABI check now requires all 65 retired names to stay absent under Clang and GCC, and it compares the seven runtime rows and twelve codec rows its drivers still call against the code that owns them, result and every parameter, with planted drift to show those comparisons can still fail. The release VM (91,431 raw bytes, 44,261 gzip-9), the AOT core (65,792, 31,422) and the dev VM (128,693) keep their exact bytes, and the showcase GIF is regenerated.
- **A100 (`sm_80`) KV-Quant Flash-Decode: faster INT8/FP8 kernels, certified against official PyTorch `2.11.0+cu128` (`emit_kv_quant_decode.aln`, `emit_paged_attn_decode.aln`, `bench/ml/llm/bench_a100_kv_quant_decode*`):** INT8->BF16x2 unpack drops from 12 to 8 instructions, K, V and scale loads overlap before the QK MMAs, and each `d128` block needs one CTA barrier. In the same run INT8 decode is `1.107x-1.203x` and FP8 `1.043x-1.069x` faster than the previous kernels; all `27/27` cells beat PyTorch (INT8 `1.585x-1.849x`, FP8 `1.477x-1.717x`, BF16 `1.053x-1.424x`). A token with a `-inf` logit and a NaN value scale no longer turns the quantized output into NaN.
- **`alien-ir-verify` keeps a tag test through a lane fold:** The AArch64 GC-root checker now carries a flag-held
  fixnum test across binary operations that don't write NZCV, and the destination joins the tested registers when
  both inputs are fixnums on that outcome. A loop that tests a lane, ORs it into a proven accumulator and only
  then selects -1 on the failing arm no longer looks like it spilled a raw word into a GC slot. Fixtures still
  refuse the wrong select polarity, an unproven accumulator, `adds-r` writing the flags, and an alloc-derived lane.
- **Touch core headers keep only what C still calls:** `am_mem.h` falls 72% from 167 to 46 lines and `am_protocol.h` 20% from 232 to 186, because the copy, fill, wire loads, UTF-8 check, digest, outline macros and six profile predicates had no C, Objective-C, C++ or emitted C11 caller left once the engine moved to Typed Alien-S. `size.ext_touch.loc` is the measured 15,768, down 167 from 15,935 with no headroom, while `lib/` and `lib/touch` each fall 45 lines. Emitted C11 keeps the I_MOB range, conversion, clamping and six checked operations, and `touch.proto_ids` keeps the predicates that Java and JavaScript still get from the generator. The Phase 0 contracts pin the registry and its adapter tables to the same independent bit masks that `check_vm_pins.aln` ran over the C predicates, so the pin script drops its LLVM interpreter and keeps every record, macro and constant pin. The release VM (90,495 raw bytes, 43,913 gzip-9) and AOT core (64,916, 31,095) keep their exact sizes, and the showcase GIF is regenerated. C code that called the retired helpers should assemble wire words itself, hash through the codec leaf, and take slab sizes from `AmSlabConfig`.
- **The live sync notices a restored database:** each change can get a random mark in its own commit. A client that sends the mark of its last change loads everything again when that change isn't in the history of the server,
  after a restore, a file copy or a power failure. For clients without marks, `mvc.sync_server` keeps the `db-gen` in the database and in a file outside of it, and raises it when the database is another one. New: the module `mvc.sync_server`,
  `sync-publish-marked`, `sync-broker-sweep-place`, `sync-grant-make-marked`, `sync-delta->sse-marked` and `sync-http-handle-pull-marked` ([guide](mvc.md#92-authenticated-multi-platform-live-sync-mvcsync--mvcsync_broker)). An app that uses none of
  this works as before.
- **Ampere `sm_80` Pure-Alien Multimodal MMA FA2 kernels (`bench/ml/multimodal/cuda_a100_mm_sm80_ptx.aln`, `bench_h100_multimodal_oss_pure_aln.aln`, `tests/ml/vlm/test_h100_vit_mm_pure_aln.aln`):** Added `--caps none` structured `ptx_emit_cabi` Ampere `sm_80` MMA FA2 kernels for Flux.1-schnell (`k_mm_a100_flux_attn_qkv_bf16`, `D=128`, 256T, 65,536 B SMEM, `S=4352` at `1024x1024`) and Qwen3-VL-8B ViT (`k_mm_a100_qwen_vit_attn_bf16`, `D=72/80`, 128T, 40,960 B split XOR-swizzled double-buffered SMEM, exact 0.0 dirty-padding immunity), leaving Hopper `sm_90a` untouched and loading only on `sm_8x` when Flux/Qwen is requested; verified 0-stack/0-spill on CUDA 12.8 & 13.0, nonuniform differential parity across `S=47/128/133/196` with fail-closed NaN/Inf rejection, `10/10` device traps (error 719), and 4-tool `compute-sanitizer` `0/0/0/0` (`results_a100_multimodal_oss.json` unchanged pending pretrained OSS weights).
- **A100 (`sm_80`) Tier P1-B Batch-1 54-cell official PyTorch `2.11.0+cu128` capture (`bench/ml/results/results_a100_p1b_pure_aln.json`, `bench/ml/recsys_p1b/bench_p1b_pure_aln_pt.py`, `bench_p1b_recsys_pure_aln.aln`):** Replaced provisional `2.17.0a0` capture with official PyPI PyTorch `2.11.0+cu128` (`11,677` `torch/` files + `3,472` `.pyc` code objects including `co_exceptiontable` verified with symlink and unreadable-dir rejection, fresh per-pass `/proc/<pid>/maps` CUDA/NVIDIA/NCCL library hashing with fail-closed deleted-mapping check, matched `reps=10` on all 8 AdamW cells, fail-closed TF32-off readback and pass-level `pass_speedup_{lo,hi}` verdict rule): **53/54 (98.1%) WIN, 1 TIE (`lt_acc_grad_f32` `1.007x`), 0 ACTIVE_WIP** (`pr1_ops` `23/24` WIN + `1` TIE, `14/24` PTX-only + `6/24` PTX+cuBLAS/cuBLASLt + `4/24` pure `cublaslt`; `recsys` `30/30` WIN against handwritten `eager_cgraph` comparators; `max rel_l2 = 0.00309`, `active_handles_end = 0`).
- **`disk-db-create` and `pitr-restore-to-dir` no longer write over a database that was made while they ran:** create
  looked for it before it took the lock and not again, and a restore took no lock, so a commit that was acknowledged
  there could be lost. Both now look and write under the `LOCK` of the directory. A restore also refuses a database whose
  `MANIFEST` is missing; a create does not see one yet ([details](db.md#opening-transacting-group-commit--fencing)).
- **The Alien-S Lean mutants fit the nightly again:** the whole suite needs about 2,900 seconds of CPU time, so it could
  never finish in 800 seconds beside the other Lean checks. Its two parts now end the existing compiler and Lean jobs,
  at 489 and 527 seconds on four CPUs, with every mutant, control and coverage check still running between them. The shared mutant gate also compiles the whole committed proofs beside the targeted proof slices instead
  of one after another.
- **A100 (`sm_80`) Pure-Alien ViT-B/16 attention & small-batch PTX optimizations (`bench/ml/multimodal/cuda_h100_vit_f32_attn_ptx.aln`, `cuda_h100_vit_bwd_ptx.aln`, `bench_h100_vit_pure_aln.aln`):** Compact 4-slot `64x68` `70,144 B` `sm_80` backward SMEM (`2 CTAs/SM` on A100), coalesced `sm_80` `stage-t64-dual`, fail-closed `_tot <= 2^32 - 1` guarded row-major `u32` `delta_{f32,bf16}` (`86.54 -> 30.61 us`, `2.83x`), and `sm_80` `m < 512` Bias+GELU SM-occupancy dispatch (keeping Hopper `sm_90a` PTX and dispatch byte-for-byte identical to `origin/main`) cut A100 FP32 `attn-bwd` by `-232 us/layer` (`B=32`, `-2.78 ms/step`) and `-485 us/layer` (`B=64`, `-5.82 ms/step`) and `infer_f32_b1` from `3.608` to `3.401 ms` (`12/12` ViT-B/16 cells faster than official PyTorch `2.11.0+cu128`; `8/8` `ptxas` 0-spill CUDA 12.8/13.0, `4/4` `compute-sanitizer` `0/0/0/0`, FP64 gold parity PASS).
- **Strict-FP32 DCN-V2 fused SIMT forward training opt-in (`lib/ml/plan_mods/plan_dcn_fuse.aln`, `lib/ml/exec_rt.aln`, `bench/ml/a100/bench_a100_recsys.aln`):** Added explicit opt-in strict-FP32 DCN-V2 training compilation (`dcn-fused-plan-compile-strict-f32!`, validating/compiling before enforcing `SET_TF32 0` fail-closed while keeping default `dcn-fused-plan-compile!` byte-identical for live `SET_TF32` toggling) routing eligible `f32` shapes (`rows >= 1024`, `128 <= dim <= 1024`, `dim % 8 == 0`, `w-kn=nil`) through `alien_dcn_f32_fused_fwd_nk` with distinct saved `x_1..x_{L-1}` buffers, wired into `bench-dcn-f32!` (`dcnv2_b4096_d512_l4_train_f32`: `1,807.99 -> 1,722.86 us`, **1.049x** vs base, **1.060x** vs PyTorch; `M13_CR16_DCN_F32_TRAIN_PASS` + 3-tool sanitizer `0/0/0`).
- **AlienDW tables keep their files private:** a commit, a flush and an upgrade gave every new file the rights `0644` less the
  umask, also in a table whose files were `0600`. Now a new file is never open to more people than the files of its table.
  **Change needed for tables that only a group can read (`0640`), also those made under the umask `0027`, and for tables that
  all but one group can read (`0604`):** new files are `0600`, because the group of a file can't be seen. Give the rights again
  after a commit ([details](dw.md)).
  Lock files that earlier versions made `0644` lose the read right of others at their owner's next use.
- **AlienDW: no reader waits for ever after a failed vacuum.** A file of more than 64 MiB in a table raised an error instead of
  returning one, `dw-vacuum-online!` then kept its lock, and the next reader never came back. Such a file is an error now, and
  each lock is given back also when the work under it raises.
- **AlienDW: a failed streaming scan no longer keeps old versions on disk.** When the memory ran out in
  `dw-stream-group-topn-mmap` or `dw-stream-q1-mmap`, the scan raised and its reader lease stayed until the process ended, so
  `dw-vacuum-online!` could not remove any version since. Now the scan returns an error and releases the lease once the end of
  all its workers is shown. Where it isn't, the lease stays and the error says so.
- **AlienDW: a parallel group-by takes less memory, and a failed parallel scan leaves nothing behind.** The workers of
  `dw-stream-group-topn-mmap` sent their sums, up to 4 MB each, all at once. Now the caller asks for them two at a time, so 32
  workers fit under a heap cap of 64 MiB. When a parallel Q1 scan or group-by fails, it stops its workers and waits for their
  end. Before, unread sums could stay in the mailbox of the caller and make each later scan run out of memory.
- **Verified Windows C calls:** Typed Alien-S leaves can now call C functions directly in Win64 COFF objects, with up to 16 scalar or pointer arguments, home space, stack arguments and `--verify-ir`. The verifier takes the exact signature from command-line policy, never from the dump, and it forgets every fact about a buffer that C received. Indexed borrows, one past the end and unknown stack offsets now fail closed, frame escape survives later C calls, leaf imports keep their Tier-2 evidence, Windows callers without C functions stay byte-identical at `-O2` and `-Os`, and a `local-buf` may travel in any positional slot, including Win64 stack slots 4 to 15, and a leaf import and a C call that both need stack arguments verify together.
- **The compiler sheds 0.59% of its `.data` without changing what it emits:** Removing layout that the reader ignores from 895 embedded AIR templates cuts x86-64 `.data` by 49,344 bytes (8,433,920 to 8,384,576) and gives AArch64 the same saving. Each template was checked against the compiler reader, including the spaces that separate concatenated fragments, while packed messages, diagnostics, and generated header text stay byte for byte identical.
- **The Touch core has no C file:** `am_runtime.c` is deleted, and `build_runtime.aln` joins the Typed Alien-S implementation, VM host or stub, allocator and thread leaf for each mode, so an AOT-only object carries no `am_vm_*` or `am_bc_*` symbol and only a test build carries the trace entrypoints. Nothing moved into `am_runtime.h`, which stays the declaration header C callers read, and the pin checkers include headers into an empty unit instead of compiling one as a source file. `size.ext_touch.loc` falls 8.4% from 17,392 to the measured 15,935 (14,676 under `ext/touch` and 1,259 under `ext/touch_kit`), with `lib/` and `lib/touch` unchanged in lines. The release VM is 91,431 raw bytes and 44,289 gzip-6 (44,261 gzip-9), the AOT core 65,792 and 31,431 (31,422), and dev 128,693 and 60,606 (60,568), all inside their budgets. The runtime clears and copies a word at a time through unaligned views, on every target and with no libc symbol, which takes an in-place scroll from 10.0 us to 1.1 us and a widget app's init in a reused slab from 693 us to 8.2 us on x86-64; a text edit the frame arena refuses also comes back as AM_ERR_OOM now, where a scroll behind it used to hide the failure and commit half the batch. Android builds the mode its options name or takes a prebuilt object per mode, the Swift package offers a product per runtime mode (`AlienTouchUIKitDebug` and `AlienTouchUIKit`, because SwiftPM conditions build settings on the configuration but not target dependencies), and the iOS SDK and simulator smoke build `am_runtime.o` for the mode each leg needs. Host APIs and wire formats don't change; C callers keep `AM_SLAB_*`, whose declarations now carry the runtime's lowercase linker names.
- **Fifteen checked codec suites run their remaining proof-file faults on trimmed copies:** The 120 faults without a counterexample in ASN.1, DNS, FLAC, HTTP/1.1, HTTP/2, MessagePack, multipart, PEM, PNG, protobuf, QUIC, SSH, tar, URI and wire now check the target theorem and everything it names instead of the whole proof file, which cut those runs by 43% of their CPU time and about thirteen runner minutes. Every complete suite gave the same verdict for all 1,284 mutants, and the strict rule still gives no credit when Lean reports a limit anywhere in a copy.
- **Native IR verification avoids caller-first rescans:** x86-64 no-heap summaries propagate trap kinds along reverse call edges. Typed Alien-S settles recursive components with a FIFO worklist. After the exact-work budget, bounds widening counts repeated increases per parameter instead of widening its first late update.
- Closed all 21 Active-WIP cells in Pure-Alien Tier P1-B Batch 2A RecSys on 1x A100 (`27/29` WIN, `2` TIE, `0` Active WIP, `1.5157x` geomean) via 22 new zero-spill Pure-Alien PTX kernels in [`bench/ml/recsys_p1b/`](../bench/ml/recsys_p1b/).
- **Touch VM pins move out of C:** `am_runtime.h` loses 145 of its 749 lines (19%), landing at 604 (`size.ext_touch.loc` 17,676 -> 17,531, -145 with zero headroom), and the
  release, dev and AOT-core Wasm modules stay byte-identical. The `#ifdef AM_VM_PINS` block, its overloadable
  prototype guards, and the optimizer-unrolled predicate check moved to `ext/touch/core/check_vm_pins.aln`, which
  `build_wasm.aln` and the VM suite run: Clang reports how the target lays out the C core and the emitted leaf
  header, and the script compares every shared and fixed record, emitted macro, repeated constant, and profile
  predicate, the last of those by running Clang's own IR over the inputs the C block unrolled. The pin suite
  rejects 219 planted field, macro, constant and predicate drifts across five target controls, beside 46 pure checks for the compiler spellings no compiler here produces. The showcase GIF is regenerated with it. C code that
  defined `AM_VM_PINS` should drop the definition and run the script instead, because the macro no longer does
  anything.
- **A100-80GB Pure-Alien Split-K Flash-Decode L2 cache-policy separation (`lib/ml/cuda_attn_mods/cuda_fused_flash_decode_tc.aln`):** Adds fast-path (`tcf`/`tc2wf`) KV `L2::evict_first` + `L2::256B` prefetch, all-TC `L2::evict_last` FP32 `part_o`/`part_lse` epilogue stores, and `ld.global.ca` loads in the 8-warp FP32 reducer (100/100 4-arch `ptxas` 0-spill on CUDA 12.8 & 13.0, 4-tool `compute-sanitizer` `0/0/0/0`, same-session A/B gain `1.028x-1.044x` on `B=4 Tkv=8192` dense & paged shapes; full 11-shape scorecard vs PyTorch `2.11.0+cu128` SDPA: `8/8` matched dense `1.126x-1.818x` CG up to `1,560.9 GB/s`, `3/3` randomized paged-KV `1.097x-1.421x` CG, `10/11 >=1.10x`, `11/11 >=1.097x` CG / `>=1.129x` Eager).
- **Touch checked arithmetic and digest become Typed Alien-S leaves:** `am_mem.h` drops 100 of its 267 lines (37%), because `am_rt_leaf_s.als` owns the six checked operations generated C11 calls and `am_codec_leaf_s.als` owns the freestanding move and `am_sha256`, while the wire loads keep a standard C11 byte assembly for compilers and byte orders without an unaligned load. Generated apps need no new link input, since every build already links both leaves, and the release Wasm VM shrinks from 42,206 to 42,133 gzip bytes while the AOT-only core stays byte-identical at 29,967. The copy, fill and constant-time compare stay in C, because opaque leaves grew the VM module when I measured them.
- **Dead inlined helpers leave the binary.** The dead-twin pass now treats every strictly unit-local (`def-`)
  original as a candidate, not only originals a surviving clone named, and the fused 64+ function `-O2`
  pipeline prunes originals instead of clones alone. Nothing drops that a live call, closure,
  symbol address, module data, witness proof, hook (ACR `__acr_rt_*` stubs included), export or reflective
  runtime can still name. Pruning is not removal-only: dropping dead twins before the later passes also shifts
  their decisions on live functions, such as which loops get versioned. Labels still come from the pre-prune
  module, so a surviving worker keeps its owner's `-g` symbol and backtrace frame. The runtime diets now follow
  the source call graph past pruned helpers, so a tiny program can't lose its BigInt diet just because a helper
  was inlined away, and a pruned owner's `with-arena` can't lose the slab fast path either. The slab pool
  header also drops its last 16 B, and the BSS layout picks whichever order wastes less alignment. Cached XAO
  units keep their originals, because the linker already shakes dead spans and pruning there only shifted data
  labels onto stronger span alignments.
- **A100-80GB Pure-Alien diffusion headroom closer (`lib/ptx_models_mods/diffusion_ptx_sm80_opt.aln`):** Adds 4 zero-spill `sm_80` PTX kernels (`ad_flash_attn_d128_8w_bhsd_bf16_v2_kernel`, division-free vectorized `ad_qkv_qknorm_rope_pack_bf16_v2_kernel`, 4-CTA/SM XOR-swizzled `ad_flash_attn_bf16_d72_v2_kernel`, and `ad_small_m_gemm_bf16_bias_kernel_m8`) and 32-candidate cuBLASLt autotuning while preserving exact FP32 FLUX single-stream `proj_out` (71/71 zero-spill PTX across CUDA 12.8 & 13.0, 4/4 `compute-sanitizer` 0/0/0/0, `dit_256_b4_dpm25` 1.0875x, `dit_256_b1_dpm25` 1.1506x, `dit_256_b1_ddim50` 1.2081x, `flux_512_b1_8` 1.2317x, `flux_1024_b1_8` 1.1674x vs `torch.compile(reduce-overhead)` on A100-80GB).
- Added `k_bf16_a100_bm8_swiglu_bf16` (39th Part 2 inference kernel) and `sm_80` FP32 prefill dispatch in [`bench/ml/infer/`](../bench/ml/infer/), flipping the final 2 A100 Llama-3 60-cell inference ties to **60/60 (100.0%) WIN** (`0` ties, `0` losses) with a companion live H100 refresh.
- **Touch layout pins move out of C:** `am_layout_v2.h` loses 139 of its 199 lines (70%), landing at 60 (Touch falls from 17,531 to 17,392 lines), and the release, dev and
  AOT-core Wasm modules stay byte-identical. The header keeps the whole narrow ABI and its unconditional assertions
  for both varlist records and the three return codes, so every native C and Objective-C caller still gets those checks from the compiler
  itself, while the six retired lazy limits stay pinned in the Alien test. The `#ifdef AM_LAYOUT_PINS` block moved to `ext/touch/core/check_layout_pins.aln`, which the varlist suite runs beside the build's own dump check: it asks Clang how the target lays out the C core and the emitted leaf header, then
  compares every shared and fixed record, emitted macro and repeated constant. The pin suite rejects 95 planted
  field, macro and constant drifts across five target controls, and it accepts eleven correct headers spelled in
  awkward ways, such as bit-fields in a record nothing pins, so a harmless header can't break the reader. C code that defined `AM_LAYOUT_PINS` should drop
  the definition and run the script instead, because the macro no longer does anything.

- **A100-80GB Pure-Alien PTX fused RecSys closer (`bench/ml/recsys/recsys_a100_fused_ptx.aln`):** Adds 20 Pure-Alien PTX kernels (0 `src/`/`lib/`/`ext/` edits, 0 C LOC) closing the standalone `fullstack_v2` A100 suite to `5/5` strict wins (`1.2672x` geomean, per-cell `1410 MHz` SM clock locked across both Alien and PyTorch) and raising the 15-cell A100 B2B composed pipeline suite from `9/15` (`1.1067x`) to `14/15` wins (`1.1926x`, `1` tie, `0` Active WIP). Adds full CPU + GPU analytical float64 oracle, 6/6 live CUDA 719 trap coverage, and 4/4 pure-CPU fail-closed `reduce_a100` refusal tests in `tests/ml/recsys/cuda_layers/m47_recsys_a100_fused_ptx_test.aln` (wired into `tests/ml/run_ml_tests.aln`).

- **Typed Alien-S dispatches Wasm32 pointers, and the mobile CPU has no C file:** `(const-ptr-table ... :u32)` emits
  the 4-byte C pointer slots that a Wasm32 caller reads, while `extern-data` addresses a symbol another object owns
  and `:weak` reads as 0 when that object wasn't linked. The 52 lines of `ext/ml_mobile/ampk_cpu.c` are gone because
  one CPU object now serves scalar, SIMD128 and relaxed modules, and native builds ask `getauxval` or `sysctlbyname`
  from Alien-S. The verifier holds each table relocation to a slot of its segment's width.
- **The compiler can emit a whole public C header:** Typed Alien-S gains `header-enum`, `header-define`,
  `opaque-struct` and `header-decl`, plus `c-int` and `(ptr c-char)` fields. `--header-portable` keeps
  target-specific layout numbers out, `--header-guard` picks the guard, and `--emit-modulemap --module-name`
  now works for Typed Alien-S too. The AMPK runtime API in
  [`ampk_public_abi_s.als`](../ext/ml_mobile/ampk_public_abi_s.als) is the first user. Clang reads the emitted
  `ampk.h` as the same declarations as the handwritten one. The JNI bridge compiles against it, as does the module import,
  and the emitted header parses on its own for freestanding Wasm32. Every build has since moved to the emitted
  header and modulemap under `build/ml_mobile/include`, so the handwritten header and its modulemap are gone.
  That was the last one: `ext/ml_mobile/` now contains zero `.c`, `.h`, `.m`, or `.mm` files (0/19), and its
  counted non-Alien source is 163 lines, the JavaScript Wasm loader alone.
- **The Wasm32 mobile tiers have no C file either:** `ext/ml_mobile/wasm/build_wasm.aln` builds one object per tier,
  with the kernels and their 4-byte dispatch table together, so the 31 lines of `ampk_tier_wasm.c` are gone and no
  compiler change was needed. The relaxed object carries both tables because its tier borrows SIMD128 kernels, while
  the SIMD128 object holds no relaxed instruction. The probe audit pins every slot of both tables and refuses a
  planted swap.
- **ML Mobile I8MM moves to Typed Alien-S:** AArch64 prefill keeps bit-exact Q4_0, Q8_0, Q4_K and Q6_K results,
  and the scalar object now holds all four native dispatch tables, so ELF emits the verified object directly while
  Mach-O certifies its code alone and attaches the tables as data without moving text. This removes 413 lines of
  C and headers, and it was the last C file in `ext/ml_mobile/`, with a certified stack cap of 6,144 B. The tradeoffs are real: I8MM takes 7,253 B of AArch64 ELF
  text against 6,601 B for the former C object (+652 B, about 10%), although the lower tiers keep their sizes and
  no guarded budget row had to grow. Modeled cycles mostly rise too. Q8_0 four- and eight-token tiles take 1.19x
  to 1.70x on big cores and 2.31x to 2.32x on Cortex-A510, Q4_0 at 16 tokens takes 1.15x to 1.29x and 1.41x,
  and at `m=8, nb=8, groups=8` Q4_K takes 1.20x on Neoverse N2, 1.26x on Neoverse V2 and 1.26x on Apple M4,
  while Q6_K takes 0.95x, 1.10x and 1.13x on the same models. On Cortex-A510 the Q4_K and Q6_K cases take
  1.84x to 2.00x. [The full comparison](designs/ml/alien-ml-mobile-design.md#7-the-executor) uses `llvm-mca` on
  QEMU instruction traces, not hardware timings.
- **The mobile kernel headers are gone:** `ext/ml_mobile/` loses 33% of its counted non-Alien source (356 to
  239 lines), because deleting `ampk_kernels.h` and `ampk_numerics.h` takes 117 lines and the whole
  `include/` directory with them. The public header followed in the change above, which leaves the 163-line
  JavaScript Wasm loader as the directory's only counted non-Alien source. No layout coverage goes with the headers: the ABI probes now state all six block
  records in every probe run, the known-answer jobs execute the shipping kernels over blocks
  built from those records, and the CPU jobs pin the prototypes at their definitions and callers.
- **The AUv3 public header is generated:** [`adsp_auv3_abi.aln`](../ext/audio_rt/apple/adsp_auv3_abi.aln)
  now writes `<out>/apple/adsp_auv3.h` and `<out>/adsp_auv3.h`, removing the checked-in 132-line declarations-only
  `ext/audio_rt/apple/adsp_auv3.h` (the five control-thread lifecycle entry points and `adsp_auv3_enter` already moved
  to [`adsp_auv3_lifecycle_leaf_s.als`](../ext/audio_rt/apple/adsp_auv3_lifecycle_leaf_s.als), so this change introduces
  no object code or `.text` change). Add `-I<out>/include-relative -I<out>` beside `-Iext/audio_rt` to C/Objective-C
  builds and link `adsp_auv3_lifecycle_leaf_s.o`. The generated header keeps the same 11 public declarations and hidden
  `adsp_auv3_enter` declaration without declaring the 7 internal `adsp_s_auv3_*` helper leaves. If you overlay
  `ext/audio_rt/apple/adsp_auv3.h`: quoted includes would otherwise find it before the generated header.
- For nine [checked codecs](verification-and-security.md#running-source-mutants) a planted source fault now counts only
  when Lean's kernel proves the named theorem false for it, on a concrete input: 902 faults across 318 public theorems.
  Five faults that counted before did not contradict their theorem. Four theorems now say more: the exact checksum fold
  of a network packet, a WebM frame that fits exactly, every rejected Ogg page field, and the column types of any
  deferred Parquet schema.
- Every handwritten public theorem over extracted code in the vault, Alien-S, AlienDB, AlienDB Mobile, media, touch, touch
  kit, game, codec, f32, Zstd, typed pilot, recommendation serving and MXFP4 proofs now has a source fault that contradicts
  it.
- In the gates of these suites, and in the MySQL, RESP and launch geometry gates, a counterexample can no longer switch
  the kernel off or change what a statement means. The statement is the type of the theorem in the whole proof file. In
  the AlienDB, AlienDB Mobile, media, touch, touch kit and game gates it comes from a contract file, and Lean checks for
  every fault that it is that type. The statement is compiled first, in a module of its own that holds no text of a
  refutation, and a clean Lean process checks every finished refutation and its exact statement again. Lean also has to
  reject every counterexample on the unedited source. A new public theorem over extracted code fails these gates by name
  until a fault contradicts it. The binding gates check their refutations in the kernel a second time too.
- **A `db.pager` opened during a vacuum keeps its rows:** a process that opened a pager while another one vacuumed it could get the
  old `pager.db`, lock it after the vacuum had closed it, and commit into a file that was already replaced. It answered ok, and
  the rows were gone at the next open. The vacuum now locks the new file before it renames it, and an open takes the file that
  has the name once it holds the lock, or is refused as locked (`PG-ERR-LOCKED`). It opens `pager.wal` only then. Where the
  system has no `flock`, nothing keeps a second opener away, as before.
  - On a file system without file numbers (some Windows ones) a vacuum now changes nothing and returns `PV-ERR-IDENT`.
- **Touch arenas leave C, and both Wasm modules get smaller:** `ext/touch/core/am_arena.h` is deleted whole (110 lines, one file), with no body folded into another header, and `size.ext_touch.loc` falls from 17,824 to the measured 17,727, which is 97 lines once the six hidden prototypes in `am_runtime.h` count against the deletion (16,468 under `ext/touch` and 1,259 under `ext/touch_kit`). The value runtime leaf owns the bump arenas and checked objects now, which is where the object check already lived, so the release VM goes from 41,927 to 41,861 gzip-6 bytes and the AOT core from 29,855 to 29,798, measured on the LLVM 21 toolchain. Host APIs, wire formats and generated C11 don't change, and an app that owns a like-named helper still can't replace the engine's; C that called the retired inline helpers directly should go through `am_rt_*` instead, as [Touch memory compatibility](internals/touch-memory-compatibility.md) spells out.
- **Touch headers drop their unused C helpers:** `am_mem.h`, `am_arena.h` and `am_aot_rt.h` lose 132 of their
  828 lines (16%), and the release, dev and AOT-core Wasm modules stay byte-identical. Every `am_rt_*` and
  `am_app_*` declaration, record and emitted C11 dependency remains, because live hosts or generated apps use
  them, so this breaks only C code that called the retired inline helpers directly:
  - Wire stores and arena objects: replace `am_wr_u32`, `am_wr_u64` and `am_wr_i32` with your own little-endian
    byte stores, and replace `am_arena_init`, `am_arena_alloc_obj_header`, `am_arena_alloc_obj` and
    `am_arena_alloc_obj_uninit` by assigning the `AmArena` fields and building objects through `am_rt_mk_*`.
  - Values and budgets: resolve values through the `am_rt_*` readers; replace `am_val_is_fixnum`, `am_val_to_i59`
    and `am_val_get_i64` with an `am_val_tag` test, `am_u64_to_i64(v) / 8` and `am_i_mob_in_range`; and charge
    `ctx->work` inline instead of calling `am_ctx_charge_work`, as emitted C11 already does.
  - Sole-caller closures: `am_align8`, `am_u32_to_i32`, `am_val_raw_ptr`, `am_vec_elems`, `am_vec_count` and
    `am_i64_to_u64` are gone too. See [Touch memory compatibility](internals/touch-memory-compatibility.md)
    for the exact replacement for each name and for the coverage that stayed.
- **The Touch C protocol header now carries only native-used declarations:** `am_protocol.h` shrinks from 494 to
  283 lines, while the wire values themselves don't change. This is a public header break for C, Objective-C and
  C++ embedders, so code that named a retired declaration needs a small migration.
  - The header no longer declares 117 constants with no native caller, including unused status, view, property,
    event, presentation, alignment, form, lifecycle and gesture IDs, plus unused limits, magics and header sizes.
    `lib/touch/proto_ids.aln` still owns every value. The Java and JavaScript mirrors don't change, but neither one
    carries that whole registry: the JavaScript mirror, for example, does not export `AM_INPUT_TEXT`.
  - `am_profile_prop_i32_admitted`, `am_profile_prop_str_admitted`, `am_profile_effect_admitted` and
    `am_prop_i32_valid` are gone from C. Use the matching predicates in `touch.proto_ids`. The shipped
    `am_core_s_prop_i32_valid` leaf covers only the property range check, while the generic effect-admission helper
    survives only as a Phase 0 test adapter, so it isn't a shipped replacement symbol.
  - Fifteen protocol enum typedefs are retired, so only `AmViewKind` and `AmAbortReason` still name C enum types.
    The other remaining enums are anonymous, and fully unused enum groups aren't declared at all.
  - Native callers in the runtime, Android bridge, iOS reconciler header, emitted C11 apps and embedded-C
    examples keep every name they use. Tests pin all 117 retired values to the Alien registry, require their C
    absence, and still check every property default, property range and admission boundary.
- **The Touch C protocol header drops its property-default table:** `am_protocol.h` loses another 51 of its
  283 lines (18%), `size.ext_touch.loc` falls from 17,727 to the measured 17,676, and the release, dev and AOT-core Wasm modules stay byte-identical. `am_prop_i32_default`
  had no C, Objective-C, C++ or emitted C11 caller, because the layout leaf decides which properties differ
  from their defaults and the UIKit leaf seeds its own property state. C embedders that called it should
  spell the six non-zero defaults themselves, or read `am-prop-i32-default` from `touch.proto_ids` in Alien.
  See [Touch memory compatibility](internals/touch-memory-compatibility.md) for the values and for the
  coverage that stayed, which now pins both Alien sides to the frozen defaults for every `uint16_t` ID.
- **ACR socket waits keep their deadline when the reactor runs first:** A timed socket wait in native main, before
  anything is spawned, now latches the worker count it sizes its shards from, and the scheduler reuses that exact
  count when it starts. The two used to count CPUs separately, so a process restricted to fewer CPUs than the
  machine has online could get reactor shards that no worker ever ran, and a wait dealt to one of those shards
  never ended, whether data was waiting or only its time limit. The new `t116` fixture parks main on an empty
  listener first, then checks data and timeout actors, including a one-allowed-CPU run with no worker count set.
- **Touch C11 no longer includes the arena header:** Generated apps use the public execution-context record in
  `am_aot_rt.h`, retain inline fuel, depth and scalar comparisons, and preserve the first trap on direct vtable calls.
  Compiler checks cover the remaining runtime helper declarations and fresh/preexisting overflow and division traps.
- **Linux system calls without C or libc:** Two Typed Alien-S files, [`linux_sys_x64.als`](../lib/os/linux_mods/linux_sys_x64.als) and
  [`linux_sys_a64.als`](../lib/os/linux_mods/linux_sys_a64.als) export 46 system calls under the same `als_linux_*` names.
  The leaves cover calls from `mount`, `clone` and `capset` through `sendmsg` with `SCM_RIGHTS`, `signalfd4` and `mmap`.
  The module [`os.linux_sys_ffi`](../lib/os/linux_mods/linux_sys_ffi.aln) wraps them for Alien programs, also on the `alienos` targets.
  It refuses arguments that the kernel would silently misread, such as a descriptor beyond 32 bits or a path with a zero byte.
  It also closes the descriptors of a message that arrives cut off.
  The tests run static programs on x86-64 and in `qemu-aarch64`.
  They pass a sealed `memfd_create` descriptor over `SCM_RIGHTS` and check that the peer can read the original bytes but cannot change the file.
  `sys-renameat2` atomically moves or exchanges entries relative to directory descriptors, with an option to refuse an existing destination.
  `sys-fcntl` passes full-width arguments, including tagged pointers, without narrowing them.
  `F_SEAL_FUTURE_WRITE` (16) blocks future `write(2)` and new writable `MAP_SHARED` mappings, while already mapped writable pages stay writable.
  `F_SEAL_WRITE` (8) also blocks `write(2)` and new shared writable mappings.
  Adding `F_SEAL_WRITE` via `F_ADD_SEALS` returns `-EBUSY` while writable mappings remain (including a read-only shared mapping created from a read-write descriptor) or while pages remain pinned in a pipe (among other kernel page-pin checks).
  Private mappings and read-only mappings from read-only descriptors do not block it, and new private writable mappings stay allowed after sealing.
  The module exports 25 new POSIX and Linux constants (`EPERM`, `SEEK-SET`, `F-ADD-SEALS`, `RENAME-NOREPLACE`, and others), so callers with local definitions of those names should import it qualified (`:as`).
- **Touch internal C headers:** Use `alien --alien-s --emit-header` on the following sources instead of
  getting these declarations from `am_runtime.h`:
  - `ext/touch/core/am_codec_leaf_s.als`: `AmPw`, `am_amev_decode`, `am_ascii_id_valid`, `am_bytes_have_nul`,
    `am_eff_native_validate_payload`, `am_deep_link_route_valid`, `am_amef_parse_header`, `am_ammq_write_header`,
    `am_pw_begin`, `am_pw_finish`, `am_pw_create`, `am_pw_set_root`, `am_pw_present_begin`, `am_pw_present_entry`,
    `am_pw_remove_child`, `am_pw_destroy`, `am_pw_move_child`, `am_pw_insert_child`, `am_pw_set_i32`,
    `am_pw_set_str`, `am_pw_unset`, `am_pw_bind`, `am_pw_frame`, `am_pw_list_window`, `am_pw_scroll_to`,
    `am_pw_scroll_restore`, `am_sd_index`, `am_amst_encode`, `am_amst_header`, `am_amst_decode_direct`,
    `am_amst_decode_amstval`, `am_ambp_parse_header`.
  - `ext/touch/core/am_layouts.als` (joined to the codec, with `--emit-struct-defs`): `AmMKey`, `AmFlexItem`,
    `AmLazyIn`, `AmLazyOut`.
  - `ext/touch/core/am_reload_leaf_s.als`: `am_reload_s_base`, `am_reload_s_finish`, `am_reload_s_schema_hex`.
  - `lib/touch/am_core_reload_leaf_s.aln` (Typed Alien-S): `am_reload_s_next`, `am_reload_s_emit`, `am_reload_s_hash`,
    `am_reload_s_skip_name`, `am_reload_s_skip_texpr`, `am_reload_s_name_eq`, `am_reload_s_ctor`, `am_reload_s_heights`.
  - `lib/touch/am_core_leaf_s.aln` (Typed Alien-S): `am_core_s_rd_le`, `am_core_s_wr_le`, `am_core_s_utf8_at`,
    `am_core_s_prop_i32_valid`, `am_core_s_ambp_present`, `am_core_s_ambp_list_win`, `am_core_s_ambp_next_op`,
    `am_core_s_wire_op`, `AmBpOp` (emitted as `ambpop`, with `--emit-struct-defs`), `am_ambp_next_op`,
    `am_ambp_next_op_profile`. The two readers take `uint32_t *pos` and `uint32_t *op`, so don't cast a
    `size_t *` or a `struct ambpop *` at them. Declare `uint32_t pos[sizeof(size_t) / sizeof(uint32_t)] =
    { (uint32_t)offset };`, which is two words with the high one zero on a 64-bit target and the single word the
    leaf touches on Wasm32, and pass it with `op.raw` from `union { struct ambpop typed; uint32_t
    raw[sizeof(struct ambpop) / sizeof(uint32_t)]; } op;`. The union holds the whole 136- or 120-byte record at
    its 8-byte alignment. `am_ambp_parse_header` likewise spells its packet `const uint32_t *buf`, so a buffer
    cast from `const uint8_t *` needs 4-byte alignment, while `len` still counts bytes.
  - The inline `am_tree_find_prop` has no leaf symbol; scan the node's `am_tree_props` as needed.
  - The private AMST constructor and reload plan constants no longer have C names, and C keeps the
    40-byte measurement-cache slot `AmMEntry` opaque because it only reserves and clears it.
    `ext/touch/core/am_layouts.als` still declares its fields. Reload flags and modes remain;
    the protocol header bullet above covers the enum typedefs. See [header migration details](internals/touch-memory-compatibility.md#removed-am_runtimeh-declarations)
    and the [AMSD and AMST v1 wire grammar](internals/touch-internals.md#amsd-and-amst-v1-wire-grammar).
- **The AMPK Wasm32 host adapter has no C file:** Typed Alien-S now owns the staged open protocol, validator calls,
  synchronous reader and WASI callbacks, RGB8 ingress, the 8 MiB staging buffer, and freestanding memory routines
  that don't need bulk-memory. Callback state stays on each invocation's stack, so a nested WASI open can't clobber
  the outer prefix. Wasm32 static storage now reaches 16 MiB, and call arguments share the outlined `-Os` u32 guard
  with addresses. Every Wasm32 profile shrinks, by 107 to 250 bytes, and the AArch64 profiles don't move.
- **AMPK has no private runtime C header:** `ext/ml_mobile/ampk_abi_s.als` now spells the model and the rest of
  the runtime records on its own, so the private header and its 89 lines are gone. The ABI checks judge those
  records beside `ampk.h` under each compiler, and the same checks cover the tier, CPU features and block
  records from the Alien-S definitions and their callers.
- **The CoreAudio duplex engine has no C file:** `adsp_coreaudio_duplex_leaf_s.als` now holds `adsp_ca_duplex_ctx_init`,
  `adsp_ca_duplex_ctx_destroy` and `adsp_ca_duplex_render_callback` next to the policy leaves that already made their
  decisions, and the 95 lines of `adsp_coreaudio_duplex.c` are gone. The header is unchanged. Builds drop the C file, add
  `--allow-extern-c`, and no longer need the generated leaf header. A host that runs under the RT interposer now enters its
  scope around the callback itself. With a trivial kernel, a 64-frame callback takes about 371 ns instead of 325 ns on
  x86-64. The suite verifies all five targets, compares every layout and
  prototype with the C headers, and drives the public functions with 21 new planted faults.
- **The CoreAudio headers aren't checked in anymore:** [`adsp_coreaudio_abi.aln`](../ext/audio_rt/apple/adsp_coreaudio_abi.aln)
  now generates the headers that used to be checked in as `ext/audio_rt/apple/adsp_coreaudio.h` and
  `ext/audio_rt/apple/adsp_coreaudio_duplex.h`, from its constant, record and prototype tables.
  The declarations, layouts and contract comments are the same as before.
  Builds generate both views into their own output directory and compile callers with `-I<out> -Iext/audio_rt`.
  That second flag isn't optional, because the views include the gate and FIFO headers as `native/...` rather than
  by a path relative to wherever they were staged. [The audio guide](audio-dsp.md) shows the commands.
  Anyone whose overlay still carries checked-in copies of the two headers should delete them, because a stale
  copy on the include path can't follow the tables.
- **The AAudio shim ships no checked-in public header:** [`emit_adsp_aaudio_h.aln`](../ext/audio_rt/android/emit_adsp_aaudio_h.aln)
  now writes `adsp_aaudio.h` from its constant, record and prototype tables. C11 and C++ see the same declarations,
  macros and layouts as before. An embedder generates it to `<out>/android/adsp_aaudio.h`, generates the shared ABI to
  `<out>`, and adds `-I<out>/include-relative -I<out> -Iext/audio_rt -I<out>/android` (anchor FIRST).
  Ship both generated headers with the native library; [the audio guide](audio-dsp.md) has the command. The
  suites generate it into their own directories and still pin every record size, field offset and constant.
- **The AAudio duplex header is generated:** [`emit_adsp_aaudio_duplex_h.aln`](../ext/audio_rt/android/emit_adsp_aaudio_duplex_h.aln)
  now writes `<out>/android/adsp_aaudio_duplex.h`. If you overlay `ext/audio_rt` onto an older tree, delete any stale
  checked-in `ext/audio_rt/android/adsp_aaudio_duplex.h`: quoted includes would otherwise find it before the generated header.
- **The shared audio ABI header is generated:** `ext/audio_rt/adsp_abi.h` is no longer checked in.
  [`adsp_abi_gen.aln`](../ext/audio_rt/adsp_abi_gen.aln) emits its constants, records and kernel declarations into each
  build's include root. Put `-I<out>/include-relative` before every other `-I` option so relative includes cannot
  pick up a stale parent header. Overlay users must delete any stale checked-in `ext/audio_rt/adsp_abi.h`;
  [the audio guide](audio-dsp.md) shows the generation and compile commands.
- **Three audio C headers are gone:** The AlienOS media gate's header now comes from `--emit-header` with
  `--emit-struct-defs`, which also works in C++17. C embedders that included `adsp_os_media_gate.h` see six header-level
  API breaks (object ABI unchanged): no `ADSP_OS_MEDIA_*` constants, plain `uint64_t` instead of `_Atomic` fields,
  `uint8_t slots[15456]` instead of `struct adsp_os_media_block slots[4]`, non-`const` `float *far_end`, a
  `int32_t (*)(void *, void * const *, void * const *, uint32_t)` kernel callback type (not directly compatible with
  `adsp_kernel_vtable.process`), and no `adsp_os_media_process_fn`/`adsp_os_media_hook_fn` typedef names; [the audio guide](audio-dsp.md)
  lists all six breaks and the status values. `adsp_gate.h` declares the three RT interposer hooks itself, and the x86-64
  oracles link an MXCSR wrapper encoded in Alien instead of compiling `adsp_oracle_x64.h`.
- **The AArch64 FP wrapper isn't a C header anymore:** [`audio_rt.a64_fp_obj`](../lib/audio_rt/a64_mods/a64_fp_obj.aln)
  encodes the six `adsp_a64_*` functions and the 24-byte state that `adsp_fp_a64.h` declared, so the C11 oracle and the
  Studio example link that object instead of compiling 64 lines of inline asm. Enter now zeroes the padding after
  `fpcr_changed`, which the C version left as the caller wrote it, and everything else matched the C object word for
  word under `qemu-aarch64`. A C embedder that included the header has to declare what it calls and link the encoded
  object now, because there's no checked-in declaration left to include.
- **Mobile Media holds no C at all:** [`emit_amm_core.aln`](../ext/media_mobile/core/emit_amm_core.aln)
  now writes the public `amm_core.h` from its constant, record and declaration tables, and the XCFramework and
  Android packagers, the tested README commands and every media suite generate it into their own build directory.
  SwiftPM sees no change, because it already consumed the header from inside the binary XCFramework. Anyone who
  distributes the native library should ship the generated header beside it, rather than pointing an include
  path at the checkout. The pthread wrapper is gone too: a Typed Alien-S host
  ([`amm_core_host_s.als`](../ext/media_mobile/core/amm_core_host_s.als), built by
  [`build_host.aln`](../ext/media_mobile/core/build_host.aln) in its production, testing or Android keep-runtime
  mode) now owns the worker thread, its mutex and condition variables, thread-local error text and the public
  functions whose shapes don't fit the leaf, under `--verify-ir`. The media suites still pin every prototype,
  typedef, field offset and width, and the boundary suite tracks the heap of the host beside the leaf's, runs
  both profiles under Memcheck and kills 13 planted host faults. Allocation failure now returns `AMM_ERR_OOM`
  where a status exists, with admission on the stack preserving each output contract; shutdown drains without
  allocating error text. The context is static, each diagnostic belongs to its thread, and retirement
  deletes the pthread key once caller threads quiesce, so repeated loads leak neither heap nor keys. Reading
  a diagnostic creates nothing, and a cold encode allocation failure keeps the exact text without another SDK heap allocation,
  even where the C library can't provide thread-specific storage. Android keeps
  the whole leaf and host text sections, because Typed Alien-S doesn't support function sections; the engine still gets section collection.


- The HTTPS server of `acr-https-start` survives a spawn that `ALIEN_ACR_MAX_LIVE` refuses. It closes that client's socket at
  once and goes on. Before, its reaper ended, and the server took connections but never answered one again.
- **HTTPS connections release their keys however their actor ends:** a connection actor that was killed inside `force`,
  whose handler had a long cleanup, or that was killed while parsing a request or finishing a streamed response left up to
  four `SecretSlot`s in use until the process ended. With long request heads, about 2,000 such kills could fill the table of
  4,096. The server's reaper, or in `web.tls_split` one small keeper actor for each server, now wipes them shortly after the
  actor has ended. It hears of new keys while the read or write that made them can still wipe them itself. A kill within a
  few steps of a KeyUpdate, before that, can still lose the two new slots.
- `web.tls_split` survives a spawn that `ALIEN_ACR_MAX_LIVE` refuses. Before, the acceptor ended and never served again, and a
  refused guard of an HTTP/2 connection left four `SecretSlot`s in use. Under a small `ALIEN_ACR_MAX_MBOX`, the HTTPS server
  of `acr_tls` waits for room in the mailbox of its reaper instead of losing connections. Near
  `ALIEN_ACR_MAX_LIVE`, the keeper of `web.tls_split` costs one client. It makes room if the server has no other connection,
  and comes back later.
- **The AAudio core has no C file:** Typed Alien-S now owns gate entry and exit, kernel and platform
  dispatch, hooks, allocation, selector and replay handling, bounded stop waits, polling and destruction,
  beside the policy leaves that already decided each step. Channel tables live on the callback stack, so the
  real-time path allocates nothing. A host running under the RT interposer enters that scope before calling
  the callback, because a leaf can't make the call conditional; the Oboe Alien path and the native test build
  both do this. The core suite checks every record size and field offset against the public headers for Linux,
  Android and Darwin, then runs parity, the real adapter, register guards and planted faults.

- **Float-only callees verify again after a float-only call:** The IR verifier now reads every return lane in a Tier-2 signature, so a leaf that takes four `f64` values and returns two no longer looks as though it reads `x0` or `rax` at `ret`. A ray tracer's slab test and the wrapper that forwards to it pass `--verify-ir` at `-O1`, `-O2` and `-Os` on AArch64 and x86-64, in plain Alien-S and through `--quoted-def`. A body that really reads the dead register, on one branch or through a callee, still fails, and so does an external leaf that may take it.
- **AArch64 table loops verify again:** The IR verifier keeps a loop-carried scaled table offset tied to the row its guard bounds, through an exact affine relation that a clobbered side, a mismatched step or a missing guard drops. Strength-reduced byte-table scans that read a deferred byte through `add` and `ldurb` now pass `--verify-ir` at `-O2` and `-Os`, without a source workaround.
- **ACR preemption polls behind type refinements:** `--acr` builds at `-O2` and `-Os` no longer stop with "Pinned op
  h.refine must appear only in the leading prefix of block" when a loop header begins with a type refinement. The
  preemption poll and the rematerialized foreign pointers now go behind such a prefix. `tests/dw/dw_wide_domain_test.aln`
  builds and passes with `--acr -O2` on x86-64 and AArch64, and `make test-acr` runs it.

- **The AUv3 render bridge has no C file:** `adsp_auv3_render_leaf_s.als` now exports the six public render and
  parameter entry points itself, enters and leaves the callback gate with the orders `adsp_gate.h` spells inline,
  and calls the kernel through a typed vtable, so the 159-line C boundary is deleted. The layout asserts that file
  carried became a compiled-header comparison in the render suite, which also gained gate mutants, iOS and iOS
  Simulator objects, and TSan instrumentation for the bridge's own atomics.
- **The AUv3 header contains declarations only:** All eight lifecycle bodies moved to
  `adsp_auv3_lifecycle_leaf_s.als`, shrinking `adsp_auv3.h` from 262 to 132 lines without changing its include path,
  layouts or C prototypes. The header no longer includes `<stdlib.h>` transitively; embedders using `calloc` or
  `free` must include it directly. AUv3 builds now link `adsp_auv3_lifecycle_leaf_s.o` for the same Apple target and
  minimum OS as the render and wrapper objects. The new out-of-line `adsp_auv3_enter` is hidden; the five adapter
  controls explicitly use default visibility even with `--hidden`. Tests check Mach-O and header visibility,
  compare shipped and emitted declarations, and plant admission, vtable validation and teardown faults in the leaf.
- **Eager interaction BMM scratch:** The new `ibmm_session` module in `ext/ml/rt_aln/cuda_interact_bmm/` hands each stream scratch space that's already ordered after its older work, keeps held buffers off limits until a release succeeds, and leaves a stream alone when it finds somebody else's capture on it. One gate handles every driver answer, so failures and unusable handles stay on record until teardown or an explicit abandon settles them.
- **Unsent changes of an offline client have an owner:** `mvc.sync` and `touch.offline_sync` keep them when a session ends and send them only for the account that made them, if the app names
  the account. Changes of another or an unknown account are held with their content. A user sees and decides only about the own ones, and about unknown ones under the same user id. New: `sync-outbox-set-owner`,
  `sync-client-suspend`, `sync-outbox-resume`, `sync-outbox-save`, `sync-outbox-load`, `sync-outbox-dismiss-rejected`, `offline-enqueue-op-for`, `offline-sendable-ops`, `offline-save-place` and the functions for held changes ([guide](mvc.md#92-authenticated-multi-platform-live-sync-mvcsync--mvcsync_broker)).
  `offline-put-cursor` now refuses a `next-client-seq` that goes back, which lost changes before. The saved form of `touch.offline_sync` stays version 1.
  An app that uses none of this grows by 2.6 to 6.6 KB of code with `mvc.sync` and 11.2 KB with `touch.offline_sync` (x86-64, `-Os`).
- **`os.vfs_cap` hardens hand-built snapshots and fencing:** `VfsState` is now built only via `vfs-make-state` (nodes, digest, mtime), which always computes the sorted flag from the nodes themselves, and `VfsAuthPolicy` only via `vfs-make-auth-policy` (locked, revocation-pending, storage-quarantined, display-locked, display-quarantined, session-epoch, focus-epoch, foreground-app, grants); the raw `make-vfsstate` and `make-vfsauthpolicy` makers are unexported, so no forged sorted flag escapes and identical node vectors always yield an identical derived sorted flag. Positional `match` binds four `VfsState` fields (nodes, tree-digest, next-mtime-ms, sorted) and nine `VfsAuthPolicy` fields in struct order (locked, revocation-pending, session-epoch, focus-epoch, foreground-app, grants, storage-quarantined, display-locked, display-quarantined), with predicates narrowing optionals.
  - Behavior: deleting a repeated path now refuses `READ-ONLY` instead of removing all matching copies; the three new fences (`storage-quarantined`, `display-locked`, `display-quarantined`) refuse every storage operation including single-use consent (grant kept); mutations under a repeated parent are refused while reads stay allowed; an unsorted `vfs-rename` retags moved nodes in place so untouched apps keep their exact scoped order, hash, and digest; and `vfs-auth-digest` now folds all five fences (locked, revocation-pending, storage-quarantined, display-locked, display-quarantined) into its SHA-256, so digests differ from the previous format.
- **X.509 verifier size:** The v1-root RSA and ECDSA signature-algorithm sets use `case` keys instead of quoted lists,
  so programs with no other static quotes don't carry the lazy quote unpacker or its cells.
- **AArch64 stack objects can use `x6` and `x7`:** A `local-buf`, slot address or pointer table may now be the seventh or eighth integer argument of a C call, a callback or a local leaf on AArch64, so audio calls that take their buffer last need no wrapper. The compiler had used the six-register SysV limit on every target, even though the backend and the IR verifier already handled all eight AAPCS64 registers. Scalars past the registers still go on the stack, and x86-64 and Wasm32 keep their previous limits.
- **Shared UDP sockets keep every reader:** On the epoll backend, the UDP receives now sample the socket readiness epoch before trying the kernel, much as TCP accept already did. A reader that was still on its way to the reactor when a peer consumed the edge retries instead of timing out with its datagram queued.
- **Cached ELFs match the direct runtime diets:** The XAOA linker now applies every link-time runtime diet that direct
  `-O2` applies and that live relocations can prove, including the no-arena slab set, R1 handle scanners, closure arity
  diagnostic, and the `--` argument builder. On the `sjson` + `crypto` fixture, the `--stdlib-cache` ELF goes from 3.4% larger
  than direct to 0.49% larger (2.9% smaller in absolute terms), and `json_web` stays 4.1% smaller than direct. New
  witnesses keep the full paths honest for `with-arena` escapes, FFI handles, indirect closure calls, and dynamic
  interning, and pin cross-unit symbol identity under the deduping interner.
- **The Android JNI bridge is Typed Alien-S, and `ext/touch/android/` has no C or headers left.** The bridge keeps its exact
  JNI exports, slot and registry behavior, and build-mode exclusions, because each mode now links only the modules it
  needs instead of compiling code out. Wave 3 and AOT-only libraries therefore contain no mutable registry at all. The
  live JVM suites pass in dev and release under `-Xcheck:jni` and AddressSanitizer, and the bridge cases add Memcheck
  coverage for a finish-apply that retires a deferred-destroy slot. Fixed-size bridge buffers keep the C model's stack
  storage, so release, destroy and staged publication can't fail on allocation, and a pure-Alien renamer restores JNI
  symbol case without asking a host `objcopy` to understand the target. The SDK caches each mode and embed variant
  under its own key and reads a prebuilt object's symbol table at configure time, so a raw or wrong-variant object
  fails there instead of at load.
- **Touch layout ABI:** Native packages include the compiler-emitted Typed Alien-S layout header. The layout audit compares emitted record sizes, field offsets and widths against the C hosts, and the compatibility header retains the narrow C ABI and the Wasm build pins.

- `dist-alnr-lingering` reads `/proc`, counts processes with its path, or a path below it, as an argument, and answers `-1` when it
  can't tell. It used `pgrep -f`, which read the path as a pattern and counted a missing `pgrep` as no process.
- `dist-alnr-kill9` kills the process group of the child that it started, not a process number that another process can have by then,
  and returns when the node has ended. No `ALNR` node is started while SIGCHLD is ignored.
- Fixed shard moves of the `ALNR` cluster that lost acknowledged writes or left two owners. A coordinator that got no reply to
  `MIG_COMMIT` took the move for failed and undid it, although the destination already served the interval; after a coordinator
  died there, the next move thawed the old source. A move is now a transaction decided by its destination, with durable records
  at both shards. An unknown outcome keeps the source frozen, and the new `dist-alnr-move-recover` settles it. It reports nothing
  left only when every shard has said so with a majority that answered just then, and when these shards have every key
  exactly once; `dist-alnr-move-report` names what is left. Each move has a name of 16 random bytes, drawn once by its
  coordinator and compared as a whole with its shards and interval, so what a shard says is always about this very move. A frozen
  source thaws only after the destination has recorded an abort. The move messages changed, so stop the cluster and finish moves
  before upgrading. `EXPORT` (48) and `IMPORT` (49), which had no caller, are gone. The functions that move need `!fs-ro` and `!try`.
- **A Raft cluster that got no leader after a server had left:** `acr_raft` gave each voter an election slot by its id modulo the
  number of voters. When server 1 of 0, 1 and 2 left, the two others had the same slot and campaigned against each other,
  often for more than 10 s. The slot is now the voter's rank among the voters, which is the same for the ids of a new cluster. After
  a try without a leader it comes from the term and the number of the server, which no two servers of a cluster share, since
  servers can know different lists of voters for a while.
  - A write that waits while its leader loses its office was answered like one that is refused, though a later leader can
    commit it. `raft-write-outcome` says `unknown` for it. The functions that return a bool still give nil.
- **Private files of a persistent ACR Raft cluster stay private:** each snapshot, which a node takes by itself after 256
  entries, wrote its three files new with mode `0644`. So everybody could read the keys and values of a node whose files had
  mode `0600`. New files now keep the rights of the old ones ([details](acr.md)). **Check the rights of files that you protected
  this way.** The group of a new file never gets more than everybody has. **If a group reads these files, you have to act:**
  `0640` becomes `0600`, also on a node that was made under umask `027`. Run `chmod 644` on the files once and keep others out
  at the directory (`chmod 750`).
- **Private files of a TCP Raft node and of a saved vector index stay private:** each start of a node wrote its log new
  with mode `0644`, and so did `compact-save` with an index. So everybody could read the rows of a node, or the index, that
  had mode `0600`. They now keep the rights of the files that they replace. **Check the rights of files that you
  protected this way.** The group of a new file never gets more than everybody has. **You have to act if a group reads
  these files:** `0640` becomes `0600`, also under umask `027`. Give the files `0644` and keep others out at the directory
  (`chmod 750`).
- **A FIFO no longer hangs a running TCP Raft node or the load of a vector index:** one at the log of a node left it
  answering nothing at the next entries.
- Touch's Android JNI bridge asks Typed Alien-S for AMBS gate storage and the chunk header size. `ext/touch/core/am_ambp_stream.h`,
  which only tests included, is gone. The reconcile suite compares the gate's records field for field with those of
  `am_layouts.als` on 64-bit targets and Wasm32, and the layout test pins every offset and size as a number.

- **Pure Alien host verbs and DLPack export:** The ML runtime has its 18 core tensor verbs
  ([`core_verbs`](../ext/ml/rt_aln/wire/core_verbs.aln)) and 27 elementwise, reduction, norm and matmul verbs
  ([`elem_verbs`](../ext/ml/rt_aln/wire/elem_verbs.aln)) as host reference kernels, dispatched by integer tag from
  [`verb_registry`](../ext/ml/rt_aln/wire/verb_registry.aln). [`core.dlpack`](../ext/ml/rt_aln/core/dlpack.aln) exports
  DLPack v0.8 and v1.0 descriptors from a pin table that keeps a buffer alive until its last consumer is done.
  The daemon does not call them yet; it still runs the verbs of `cpu.ops` and `cpu.gemm` and the exporter of `io.dlpack`.
- **AlienTouch primitive ABI:** Android and the iOS reconciler call the Typed Alien-S leaves directly. The core test
  checks compiler-emitted signatures on Clang 17, 21 and 23; only UIKit, Wasm and the C ABI fixture include the old header.
  Public header break: `ext/touch/ios/am_ios_reconciler.h` dropped the transitive `#include "../core/am_primitives.h"`.
  Callers naming `AmPrimSection` or `AmPrimPinned` must now `#include "../core/am_primitives.h"` directly.
  `am_ios_host_sticky_header` now takes `const void *` sections and `void *` output; typed function pointers must update.
- **Native views in generated Swift apps report two more numbers:** `emitEvent`, the callback that
  `<AppName>NativeViewSlot.makeNativeView` hands to a hand-written view, now takes `(Int32, UInt32, Int32, String)`:
  the event code, two integers and the payload. Kotlin had them already; from Swift, `update` always got 0 for both.
  Source break for apps with their own Swift slot: give `emitEvent` the new type, and pass `0, 0` where a view has
  nothing to add. Direct calls of `dispatchNativeEvent` must name `arg1:` and `arg2:`, which have no defaults.
- **Touch `am_anim.h` keeps only what sibling hosts need:** the header still declares the six shared records
  (`AmAnimEngine`, `AmAnimHandle`, `AmSpringConfig`, `AmDecayConfig`, `AmHeroRect`, `AmAnimOut`), the 20 entry
  points, `AM_ANIM_MAX_SLOTS`, `AM_ANIM_INVALID_SLOT`, the default rest epsilons and the Q4/Q8 formats.
  What each check covers, and what it does not see:
  - `tests/touch/unit/test_touch_anim.aln` compares the return types and pointer parameter types of the 20 exported
    functions against the first textual declaration in `ext/touch/core/am_anim.h` across all 8 targets at `-O2`/`-Os`;
    it drops ALL non-pointer parameter types (not only integer width and signedness; pre-existing parser quirk at line 287)
    and target-specific preprocessor branches (the only one today is the `__wasm32__` `AmAnimHandle` typedef, which this
    text comparison does not expand per target).
  - `tests/touch/c11/touch_abi_check.aln` (declarations and debug info of Clang and GCC) pins exact C function and struct field
    types on compiled targets, EXCEPT the underlying scalar type of the Wasm `AmAnimHandle` typedef: on `__wasm32__`
    only `sizeof(AmAnimHandle) == 8` is pinned independently, and both the header declarations and the checks spell the
    type as `AmAnimHandle`, so changing `int64_t` to `double` still passes with size 8.
  - `bench/touch/abi/header_check.aln` (`bench_abi.aln --fast`) pins record sizes, checked field offsets, and field types
    (NOT record alignment) for the 6 retained records (`AmAnimEngine`, `AmAnimHandle`, `AmSpringConfig`, `AmDecayConfig`,
    `AmHeroRect`, `AmAnimOut`) plus `AM_ANIM_FMT_Q4` and `AM_ANIM_MAX_SLOTS`.
  - Retained float constants (`AM_ANIM_DEFAULT_POS_EPS`, `AM_ANIM_DEFAULT_VEL_EPS`) are NOT checked against
    `ext/touch/core/am_anim_abi.als`.
  Removed pins and their replacements:
- **Touch SDK C header break (object ABI unchanged):** `am_anim.h` retains six host declarations and no longer
  declares `am_anim_s_is_active`, `am_anim_s_get_state`, `am_anim_s_spring_preset`, `am_anim_s_decay_default`,
  `am_anim_s_pick_detent`, `am_anim_s_hero_eval`, `am_anim_s_to_fixed`, `am_anim_s_decay_start`,
  `am_anim_s_snap_detent`, `am_anim_s_hero_start`, `am_anim_s_hero_get_rect`, `am_anim_s_tick_spring`,
  `am_anim_rubber_band`, or `am_anim_project_resting`. It drops `AmDecayConfig`, the `AmAnimValueFormat` typedef
  (the Q4/Q8 constants remain), and the transitive `<stddef.h>` and `<stdbool.h>` includes. Include those standard
  headers directly if you use them. `AmAnimHandle` remains `int64_t` on Wasm32 and a packed slot/generation record on native hosts.
  - `am_layout_v2.h` no longer declares `am_varlist_clamp_height`, `am_varlist_set_height`, `am_varlist_prefix`,
    `am_varlist_total_height`, `am_varlist_find_offset`, `am_varlist_window`, or `am_varlist_anchor_scroll`.
  - Animation migration (retained and removed functions in one C11 translation unit): generate `am_anim_abi.h` with
    `alien --alien-s --hidden --allow-fp-simd -O2 --verify-ir --file ext/touch/core/am_anim_abi.als --emit-header am_anim_abi.h --out-obj am_anim_abi.o`.
    Define `AM_ANIM_RECORDS_ONLY` before `#include "am_anim.h"`, then `#include "am_anim_abi.h"`. The first header
    supplies `AmAnimEngine`, `AmSpringConfig`, `AmAnimOut` and `AmHeroRect` without conflicting prototypes; the emitted
    header supplies all 20 functions. Cast record addresses to `uint8_t *` or `const uint8_t *`, pass byte lengths,
    and use `int64_t` handles and format values, not native `AmAnimHandle` records, for these declarations.
    `AmDecayConfig` is not defined by either header: use a separate struct or a suitably aligned 56-byte raw buffer.
    Its layout in `ext/touch/core/am_layouts.als` is six doubles (decel_rate, vel_eps, min_bound, max_bound, rubber_dim,
    rubber_coeff) at 0, 8, 16, 24, 32, 40, then `uint8_t` has_bounds and bounce_back at 48 and 49, plus six padding bytes.
  - Layout migration: generate `am_layout_leaf_s.h` with
    `alien --alien-s --hidden -O2 --verify-ir --file ext/touch/core/am_layout_leaf_s.als --emit-header am_layout_leaf_s.h --out-obj am_layout_leaf_s.o`.
    Define `AM_LAYOUT_V2_RECORDS_ONLY` before `#include "am_layout_v2.h"`, then `#include "am_layout_leaf_s.h"`.
    The records and constants remain available without conflicting `am_varlist_*` prototypes. Use the emitted
    declarations for retained and removed functions alike: narrow integer arguments become `size_t`, `int` returns
    become `ptrdiff_t`. Cast `AmVarList *` to `uint64_t *` for init and `const uint64_t *` for other varlist calls,
    height buffers to `uint32_t *`/`const uint32_t *`, and `AmVarListWindow *` to `int64_t *` for window output.
    Storage layouts are unchanged; update typed function pointers too.
    `--emit-struct-defs` is optional for the emitted lowercase records, not needed for either migration above.
    Both include sequences and calls to retained plus removed functions compile with GCC and Clang under
    `-std=c11 -Wall -Wextra -Werror`.
  - The animation unit test and benchmark ABI check compare all six retained signatures with the emitted declarations.
    The C11 audit independently compares all 14 removed animation rows in `touch_abi.aln` with `am_anim_abi.als`
    emitted signatures, checking return, arity, width and signedness with only exact named pointer/handle substitutions.
    It also checks the underlying Wasm32 handle type. The comment at `ext/touch/ios/build_leaf_xcframework.aln:93`
    is updated: `am_anim.h` retains only six compatibility declarations; full animation prototypes are emitted from `am_anim_abi.als`.
- **Earlier Touch animation pin removals and their replacements:**
  - `AM_ANIM_DECEL_NORMAL` (0.998): pass 0.998 to `am_anim_s_decay_default`; the engine default stays 0.998.
  - `AM_ANIM_DECEL_FAST` (0.990): dropped, not in `am_anim_abi.als`; pass 0.990 explicitly where needed.
  - `AM_ANIM_RUBBER_COEFF` (0.55): pass 0.55 explicitly; `am_anim_s_decay_default` still seeds dim 400.0 and coeff 0.55.
  - `AM_ANIM_HERO_POS_EPS` and `AM_ANIM_HERO_VEL_EPS` (0.001): hero eps defaults to 0.001 when zero; the
    default rest epsilons 0.01 stay in the header.
  - `AM_ANIM_INVALID_HANDLE`: use slot `AM_ANIM_INVALID_SLOT` (0xFFFF) with generation 0, as a word 65535; a failed
    start returns 65535.
  - `AmSpringPreset` (`AM_SPRING_SNAPPY/BOUNCY/GENTLE/STIFF` 0..3): pass preset numbers 0..3 to
    `am_anim_s_spring_preset`; preset stiffness and damping live in the `PRESETS` table of `am_anim_abi.als`.
  - `AmAnimPropKind` (5, 8, 23, 24, 25, 26, 30, 31, 32): pass raw `prop_kind` numbers. Shared IDs 5, 8, 23, 24, 25
    and 26 match the same-valued `AM_PROP_*` entries of `am_protocol.h`, but animation-only 30 (scroll X), 31
    (scroll Y) and 32 (hero progress) do NOT live there (`am_protocol.h` has `AM_PROP_INPUT_TYPE`, `AM_PROP_RETURN_KEY`
    and `AM_PROP_FOCUSED` at those numbers).
- The iOS leaf XCFramework now stages the declarations that the Typed Alien-S compiler emits, and nothing written by hand.
  The staged core and iOS headers can be included together in either order. The public UIKit and reconciler headers are unchanged.
  - `ext/touch/ios/am_ios_leaf_s.h` is gone: no C, Objective-C or Swift file included it. A package that
    `touch_cli.aln pack --target ios` writes now has no such file. Pack into a new folder when you upgrade, because an old
    folder keeps the header of the last run.
  - The staged iOS header no longer has `AmIosIndexEntry`, `AmNativeServiceArgs` and the inline
    `am_validate_native_service_json`. The 99 declarations that the compiler emits stay, `am_nsv_parse` among them. A caller
    of the inline function passes its own buffers to `am_nsv_parse` (124 bytes for the title, 7,808 for the text, 2,056 for the
    URL and 32 for a key) and reads the three lengths and the flags from the four words of the result: bit 0 a title, bit 1 a
    text, bit 2 a URL. An index entry is two `uint32_t` words, the key and the value.
- **Per-module compiler build:** Declare the AArch64 ACR object writers' `!try` effects so `compiler-fast` can compile them.
- **Compiler macro expansion:** The host evaluator now packs runtime tables with a bounded native codec instead of
  interpreting the codec for every table. It checks the prepared macro and helpers before selecting the native path.
  The packed bytes, round-trip check, and macro allocation limits are unchanged.
- The Typed Alien-S verifier checks the full outgoing C stack argument window at the highest possible stack pointer
  after frame realignment. The x86-64 and AArch64 checks use byte counts for both direct calls and callbacks.
- On x86-64 and AArch64, a leaf's transitive write summary must prove an argument read-only before it can take a
  constant-data address. For AArch64 summaries, long branches use the same control flow as short branches, and an
  indirect jump is not evidence that a leaf keeps its arguments from escaping.

- `os.a11y` and `os.comms_store` pass `--strict-types`: the tree builder types its temporary entry
  vector, the private key-rotation loops return typed tuples, and `CommsResult.val` is now the closed
  union `CommsResultVal` (BREAKING: was `any`; exported from `os.comms_store`). Default-mode callers
  narrow with the member predicates (such as `redactedpreview-p`) or adapt through a `-> any` helper
  as `tests/os/svc/test_os_comms_store.aln` does. Vector and scalar narrowing on `CommsResultVal` is explicit:
  `vecp` permits `(len v)` and element narrowing via `contact-p`/`messagethread-p` (empty vecs are distinguished
  by the producing API), and `fixnump` vs `(eq v t)`/`(null v)` distinguishes `i64` from `bool`/`nil`.
  `comms-redact-preview` routes an unexpected payload through the existing fail-closed error arm with no second
  banner construction, hiding all content with zero counts even when unlocked. `test_os_comms_store` now asserts
  distinct monotonic nonces across 2 non-empty threads after key rotation and visible preview content on unlocked
  stores. A new `tests/os/svc` gate checks `.aln` modules strictly with the shared `non_aln_scope` classifier
  (lowercasing paths so uppercase `.ALN`/`.ALS` cannot slip through), rejects convertible non-`.aln` sources plus
  extensionless non-`alien-run` shebang scripts under `lib/os`, caps top-level `.aln`/`.als` modules at 50, and runs
  `--strict-types --check-only` on `.aln` modules only. `.als` files count toward the `<= 50` top-level cap and are
  validated by their own freestanding `--alien-s` build targets rather than hosted `--strict-types --check-only`
  (0 `.als` modules exist under `lib/os/svc_mods/` today). The gate keeps one exemption for `svc_mods/pkg_sandbox.aln`
  until the explicit `any` fields in `os.keystore` are typed, requiring both `explicit 'any' is forbidden` and
  `os.keystore/` in stderr. Those `os.keystore` struct `any` fields (`hwlockstate`/`bootoutcome`) currently cause
  transitive strict-type failure on `pkg_sandbox` and can mask strict-type errors inside `pkg_sandbox` itself until
  `os.keystore` removes explicit `any`.
- **Static AArch64 Linux roles:** An ordinary GC-managed Alien program can now link into a W^X `ET_EXEC` image with no libc and no system linker. A Typed Alien-S platform layer supplies real kernel mappings, entropy, clocks and output, `_start` preserves the role's exact exit status, and the Pure Alien linker aligns segments for 64 KiB pages while it keeps the fixed unikernel layout available. The [guide](../lib/os/linux_mods/README.md) covers the role contract, and QEMU runs a role that keeps a 48 MiB buffer live through collection. The live suite also checks that 4, 16, and 64 KiB page handling releases every page after whole frees and tail trims, and that debug roles link with unwind metadata.
- **`--verify-ir` is fast again for Typed Alien-S on x86-64.** The proofs behind callbacks, pointer tables and computed buffer
  addresses had made every leaf two to three times slower to verify, even a leaf that uses none of them. Such a leaf now passes
  without these proofs, and any other is verified in full as before. What is accepted and what each error says stay the same.
  A loop with 800 compare arms verifies about ten times faster.
- **Typed Alien-S pointer and callback array elements:** `(array (ptr T [mut]) N)` and `(array (c-fn ...) N)`
  elements read back as their own typed value through a `(ptr S [mut])` (no `i64` cast) and store a value of that
  type (constant `0` stores null; `(ptr void mut)` elements also take `i64` words, like single fields; a `c-ptr`
  element through a struct pointer refuses a typed pointer such as `(ptr u8 mut)`, just like a single `c-ptr`
  field, and only raw bytes take any pointer value). Bare `(array c-fn N)` is intentionally stricter than a single
  bare `c-fn` field: every accessor refuses a bare array element (`field-at` and `field-at-put!`, in both
  struct-pointer and raw-bytes forms), whereas a single bare `c-fn` field reads as a number where an `i64` is
  expected and takes an `i64` through raw bytes. Raw bytes store an `i64` address word into signature-bearing or typed
  elements and never forge a typed value, slice reads of signature-bearing `c-fn`, non-void pointer, and read-only
  `(ptr void)` elements stay rejected, and `(field-at ...)` does yield an `i64` number for `(ptr void mut)` and
  `c-ptr` elements (a typed non-void pointer never yields one directly; take `ptr-addr` or `ptr-null?`), while
  `(call-fn-ptr (field-at S f p i) ...)` infers its
  callback signature like a plain `c-fn` `field-get`. Covered live on x86-64, Wasm32, and AArch64 by a Pure Alien
  (zero-C) driver in `tests/multi_target/alien_s_ptr_struct_field_test.aln`.
- XAO interface extraction checks reserved names before export visibility, without treating unexpanded macro
  arguments as code. Macro-free modules receive one frontend scan; expanded macro results still get shape checks.
- AArch64 IR verification preserves read-only table provenance through a scaled integer offset, so loaded table
  bytes can be passed to local leaves. Writes, escapes, shifted table addresses and unproved offsets within a function remain rejected.
- **IR verifier condition flags:** AArch64 in-place `subs` uses the result for sign and zero tests and does not
  prune ordering edges from a potentially wrapped inverse. Flag-setting immediate forms discard XZR writes,
  while their shifted GPR results preserve stack-derived provenance. The x86-64 verifier no longer carries a
  comparison across `bzhi`, and retains valid comparisons across unrelated `mov` and `movzx` writes.
- **Plugin and WASAPI teardown with a late callback:** When a stop timed out, `destroy` of the CLAP adapter and of the WASAPI shim
  freed the retired context even if its callback was still inside, and the CLAP adapter with it. The callback then read freed
  memory. The slab and the sample buffers were never freed. Now destroy frees each idle retired context with its buffers, and
  keeps one that is still in use, along with the CLAP adapter. That is a deliberate leak of at most one context for each stop that
  timed out. The WASAPI shim keeps such a context on `retired_list`, and a second destroy frees it once the callback has returned.
- **AlienWeb DST stress test takes its FD baseline after the reactor is open:** `dst_stress_20seed_test` failed with
  `alnr-no-fd-leak ... base=4 now=6`. No socket leaked: the two descriptors were the epoll and eventfd that the ACR reactor
  opens when an actor first waits on a socket, and keeps until exit. The warm-up never waited, so its baseline missed them. It now
  waits once, and a new check requires that one open socket counts as exactly one and that closing it leads back to the baseline.
- **Compiler XAO effects:** The AArch64 ACR unwind-object helpers declare their `!try` effect, so per-module
  compiler builds pass capability checks.
- **`db.pager` refuses the WAL of another database:** two new databases couldn't be told apart, so `pager.db` of one opened with
  `pager.wal` of the other without an error and held rows of both. New databases get a random number, and such an open
  fails with `PG-ERR-WAL`. Two new databases with the same rows are therefore no longer the same bytes
  ([details](db.md#damaged-meta-pages-dbpager)).
- Embedded database tests compile every public header declaration with typed C11 consumers, keep reactive handles
  as unsigned pointers, and distinguish missing external toolchains from failed library builds. DB fixture discovery
  runs all suites. Native game drivers honor compiler argument lists and release their buffers; the Android tagged
  allocator enters only after its shared runtime has initialized.
- **Persistent ACR Raft clusters (`raft-start-persistent`) no longer lose acknowledged writes in these cases:**
  - A node locks its directory, so a second process on it is refused. Two of them destroyed each other's entries.
  - A start cuts off only an append that never finished, and says so. Behind some kinds of damage in `wal.bin` it used to cut
    off acknowledged entries without a message. Now it refuses the file and leaves it unchanged. Damage
    to the last append that looks like an unfinished one still can't be told apart.
  - Entries above 32 MiB can be read back. They were acknowledged, but the next start refused the log or cut them off. Logs
    that could not be started for this reason start again. A node that had missed more than 64 MiB of writes catches up.
  - No size stops a cluster for good. More than 64 MiB of data ended the nodes at their next snapshot. Now they go on without
    one, until the log is full. A node with a full log says so and refuses writes, but it can be read and started. The
    limits are in the [ACR guide](acr.md).
  - A node takes a snapshot after 64 MiB of entries too, not only after 256 entries, so large writes no longer fill the log.
    No node started with a log above 256 MiB. A start reads such a log in pieces now, and the cluster goes on.
  - A start that takes more than 10 seconds goes on and says so. The node used to stay down without a message.
  - A missing or empty `wal.bin` of a node that has had a term is refused. It was taken for a new log.
  - A leader that can't write its log any more after a disk error leaves its office, and another server takes over. It used to
    stay leader and refuse every write.
  - `raft-start-persistent` and `raft-store-actor-start` can write to standard error, so their callers need `!io`.
- **ACR `try-spawn`:** The `__acr_rt_try_spawn` hook returns `nil` at the live actor limit so a caller can decline
  work without unwinding. It needs only `!actors`; ordinary `spawn` still raises at the limit.
- `-O2` AIR-L upper-bound analysis indexes its transfer instructions once and only revisits functions that can
  contribute facts. Return-fact stamping avoids work on non-call instructions, and dominator cleanup uses the
  existing SSA definition index instead of rebuilding it. The optimization rules are unchanged.
- **Stage 0 and Phase 23:** The regression runner derives the Stage 0 tool names from the VM's dispatch table and reports
  skips emitted by Phase 23 children. The executable bit was added to one test whose shebang was verified to build and
  run. The sandbox freeze test now distinguishes an out-of-memory trap at the first send from failures during setup.
- **Borrowed tail calls and native libraries:** Borrow metadata no longer prevents tail-call inlining or mutual recursion
  from becoming a loop, and is not emitted in AIR-L. Native `export-c` libraries honor `--no-shake`; callback-only
  libraries use the ordinary Alien export roots when shaking. An explicit `(export ...)` list still drops unexported
  definitions in every mode, and the default `-Os --lib` keeps shaking unreachable imported tables (the `ml.math_pure`
  floor stays at 6,248 B of `.rodata`).

- **`make compiler-fast` links again:** `alien-link` wrote every ELF file from one string, so it stopped with `String length
  limit exceeded` when the per-module compiler grew past 64 MiB. It now writes a larger image in blocks of 32 MiB. The
  compiler also expands all of its own macros on the host again. The packed runtime tables had sent its whole macro wave
  through the sandbox a second time, because their helpers used `vec` and `string-join`, which the host evaluator does not
  have, and because a whole wave had the 64 MiB allocation allowance of one sandbox batch. A wave may now allocate 256
  MiB there, and each form in it at most 64 MiB.
- **Long numbers in JSON:** `jsonb-parse` of `db.jsonb` took 3 s for an integer of 4 MiB of digits. It now takes 11 ms.
  Results are the same.
- The AlienDB guide warns that an older handle of a `db.storage` database must
  [never be used again](db.md#known-problem-older-handles-arent-refused-dbstorage): it can remove acknowledged commits
  without an error.
- **Typed Alien-S objects with `v256` constants are reproducible:** A loop with two or more constant splats, such as
  `v256-set1-i32`, could compile to a different object each time, because the compiler moved them in front of the loop in
  the order of a map walk. They now keep their order in the source. The generated code was correct in every order.
- **AlienDB guide:** The [known problems](db.md#known-problems-acknowledged-writes-can-be-lost) of the `ALNR` cluster now
  name the `async` tier: a power failure of one server and the outage of another can lose a write that a majority has
  acknowledged. They also say that neither a replica nor a session notices a directory or a port of another cluster, and
  that a replica doesn't notice a directory of another shard either. A group that just has its majority takes no writes
  any more after an attempt to add a replica. The guide says how to get it back without removing the primary.
- The AlienMVC guide warns about two problems of the live sync (`mvc.sync`, `mvc.sync_broker`, `mvc.sync_http`, `touch.offline_sync`). Unsent changes of a client can be lost when its session
  ends or after a full reload, and after a restore of the server a client can keep old rows and miss new ones without an error. The guide says what an app has to do in both cases.
- **`alien --batch` works where `/bin/sh` is BusyBox ash, as on Alpine.** It stopped with "cannot start the batch supervisor".
- OTel `--lib-shared-rt` exports restore their entry span and synchronous-operation depths when a host C++ callback
  throws, including reentrant exports on x86-64 and AArch64. AArch64 `--acr --lib` uses the same cleanup. Builds without
  `--otel` keep the same export code.
- The AlienMVC guide warns that an app with more than 64 MiB of rows gets no checkpoints any more and reports no error.
  The server then doesn't start after a crash in the middle of a WAL write, or, once the WAL is above 256 MiB, even
  after a clean stop. The rows are still in the files, and the guide shows how to get them out. It also said that a
  graceful drain writes a checkpoint, which it doesn't.
- Compiler regression gates retain full Havlak coverage after its flat-CSR rewrite by checking the exact two LICM
  register-pressure diagnostics and the allocating `finder-make` PWF diagnostic; any new or changed fallback fails.
  Wave 2 x86-64 pins preserve the outlined vector-length fixture with `--no-shake` and require exactly one entry
  length load and a call-free hot loop, rather than failing when the default optimizer inlines the function.
- `alien-render` applies explicit module exports to `def`, `def-`, `defun` and `defun-local` declarations across all
  nine foreign targets while annotations retain original source heads. Top-level visibility and source views stay
  unchanged. Visibility stays in immutable renderer scope state under a non-string key that cannot collide with
  source names. Trait/impl members and forwarders stay public regardless of module export lists.
  Source calls named `:alien-visibility` and `_alien-visibility` remain intact in code and annotations; no added
  symbols affect mangling or C++ forward declarations. Self-tests cover five real libraries on every foreign target
  (skipping missing files outside the repository), exact annotation placement for `-default-` names, macro kinds,
  empty and merged export lists, literal `*` and `:all` exports, user `defn` calls, rendered nested scopes and macros,
  `__def_exports` structs and match bindings, and exact Erlang exports for `ml/num_cast` and cross-module impls.
- **Lossy WebP stream functions decode every frame:** The four `vp8-decode-rgba-stream` functions of `webp_vp8_decode`
  failed with an empty error text when their SIMD core declined a frame. That happened for small pictures such as 16x16,
  with little memory in `max-bytes`, and for every picture under `ALIEN_NO_HW_MEDIA=1`. They now take the slower path over
  whole YUV planes, as `webp-decode` already did, and every failure names its reason. That path also accepts up to
  67,108,864 pixels instead of 33,554,432, so 48 MP photos work without SIMD.
- **`--stdlib-cache` units are as compact as direct `-O2` code:** x86-64 cached units and the cached runtime now go through the same
  encoder as direct builds (1-byte `leave`, compares with memory, tags folded into `lea`), and the peephole passes treat calls between
  cached units like calls inside one program. Cached programs without a JIT host also lose their sandbox tests, on AArch64 too. A
  program that uses `sjson` and `crypto` falls from 305,392 to 293,104 bytes (direct: 282,968). Every cached build of a program that
  uses the JIT makes two passes, the first with units that lack the tests. A warm build makes the first pass too, and user units
  without a cache entry compile twice.
- **The iOS UIKit host is written in Typed Alien-S.** `AMUIKitHost.m` keeps 64 lines without logic, and the three headers behind it
  are gone. Apps need no new build step, and `AMUIKitHost.h` keeps every method and function. A few things behave differently, such
  as sheets in the style of their page, a Back bar below the status bar, and an effect handler that throws. The
  [mobile FAQ](touch-faq.md#what-changed-when-the-ios-host-moved-from-objective-c-to-alien) lists them all.
- **TouchKit for iOS is Typed Alien-S too, without a header.** `AMTouchKitAdapter.h` is gone. An app asks for the class with
  `am_touch_kit_controller_class`, which makes it at run time, and copies the declarations that it needs from the
  [guide](touch-kit.md#opt-in-companion-host-adapters-exttouch_kit). A Swift app needs no Objective-C file for the Kit any more.
  - To upgrade, remove the import and use the lines of the guide. A link that fails on `_am_touch_kit_attach` still has the old header.
    Pack into a new folder, because an old folder keeps the header of the last run.
  - A subclass or a category of `AMTouchKitViewController` becomes a subclass of `AMUIKitViewController` that gets the Kit's methods. With
    several such classes, ask for the one at the top.
  - An Objective-C exception below a Kit method ends the app: catch it in your handler. One that is raised while the Kit's controller presents
    a sheet ends in a line in the log, and the sheet isn't shown. A `@catch` of yours around that call doesn't run any more.
  - An app without the Kit has nothing of it.
  - With mixed versions in one process, the UIKit host and the Kit's share of this version, and the older Kit's share, learn of a presentation
    that failed on a controller of the new Kit. A UIKit host from before this change does not: it takes the sheet as shown. With two images of
    the older Kit beside a new one, the share of the second older class does not either, if a class of the older Kit was the first of the process.
    If the new Kit is first, older classes that load later share by its code.
- Touch test runners now distinguish host `CC` from the Clang C driver used for cross builds. They verify the
  exact cross command, reject opaque C++ wrappers, and look for LLVM tools beside the compiler, not its launcher.
  Legacy single-path callers discover past launcher-dependent `CC` and diagnose asserted `CLANG`; real-driver tests probe identity before use.
- The iOS reconciler host now implements its existing C ABI in [Typed Alien-S](alien-s.md). The verified host calls the
  same UIKit callbacks; reload and gesture recording stay in a separate object omitted from release links.
- Explicit module exports expose `def-` and `defun-local` at XAO and interface boundaries without changing whole-program roots or binary bytes. Provider signature edits invalidate cached callers, old scanner caches rescan, and exported constrained generics retain their templates.
- A durable HTAP table with more than 2,048 rows could not be flushed any more after an update or a delete. `dw-htap-durable-flush` or the push that triggered the flush failed with "non-canonical
  chunk grid", and the files kept the old rows until the next start. Such changes are now written.
- In a durable HTAP table whose key column is not an integer, an update left the old row beside the new one. It now replaces the row. A delete in such a table, or in one whose integer
  key is not the row key, could get lost while push and flush said ok. It is now refused by name, and so is a row whose key value is not its row
  key in a table where all others are ([details](dw.md)).
- With AlienMVC (`mvc-dw-durable-start`) a durable table that had once written a change could not be started again in its directory; the start was refused as behind the files. The table now starts and
  follows the snapshot of the database.
- After a refused push, the actor of a durable HTAP table answers every other push, flush, query and stats request with an error that names the refused transaction, until that one is accepted or the table is started
  again. Before, a later flush could say ok, and with AlienMVC the next change took the place of the refused one.
- A durable HTAP table (`dw-htap-durable-start`, `mvc-dw-durable-start`) could keep the rows of an old history on disk when its database had been restored and had reached the same
  transaction number again. A flush and `dw-verify-table!` didn't notice it. The start now compares the files with the database and writes the whole table again when they differ. An unchanged
  table is not written. The comparison takes time: 0.6 s for a million rows with two columns. A database table with a column segment and more than
  2,048 rows can now be written; such a start failed before when it had to write.
- Typed Alien-S freestanding leaves gain over-aligned stack buffers, slot addresses, borrowed pointers and pointer tables, C functions
  and callbacks (`--allow-extern-c`) on x86-64, AArch64 and Wasm32, all covered by `--verify-ir`
  ([rules](alien-s.md)). A new suite runs each pair of module forms in one program on x86-64 and QEMU AArch64.
  - `--verify-ir` follows addresses that go to C in stack arguments: constants and static buffers are accepted there, and a result
    that may be a constant or a leaf address is not written through. A static address stays tracked when the stack pointer moves up,
    and in an over-aligned frame through both ways to address a word. A leaf may use the integer result of one callback parameter next
    to a `void` one. A module may reach its static storage through up to 65,536 calling contexts.
  - When a leaf calls another leaf, `--verify-ir` takes the result for an address in a stack buffer only if the callee can return it.
    On x86-64 it also keeps checking accesses through a register that the callee does not write, which it used to forget.
  - `--verify-ir` counts an address in a stack argument or a pointer table like one in a register when it decides which frame words C can
    reach. The proof of which callback a call reaches follows every move of the AArch64 stack pointer and gives up on a frame word that
    may be overwritten through a reloaded address. `alien-ir-verify` refuses an `@fn#k=` signature that `@fn=` does not list.
  - A C function may overwrite the words that carried its stack arguments, so `--verify-ir` forgets them at the call and refuses to read
    one back, also as a saved register. They may not reach the saved frame pointer or the return address. A frame address in a register
    that a called leaf leaves alone still counts as one after the call.
- **Preload libraries without C:** The allocation audits of diffusion, DW-GPU and VLM and the ChaCha20-Poly1305 leaf probe are
  Typed Alien-S now. `lib/devtools_mods/abi_thunks.aln` encodes the few instructions that a leaf can't express as an ELF
  object for x86-64 and AArch64 Linux, and refuses what they can't hold. The DW-GPU gate no longer calls a null pointer when
  `dlsym` doesn't find a function, and a `calloc` during a lookup gets a block of its own size or fails. As in the C version,
  the DW-GPU gate doesn't intercept `free` or `realloc` on such a block, so `dlsym` must not pass one to them. The diffusion
  audit takes its blocks back.
- `--verify-ir` accepts a leaf that reads the CPU flags (`x64-rdflags`) and passes them on while a caller keeps a static address in its
  frame. It took the flags for that address and refused the K4 density guest. A static address that is read back is still refused.
- **Hot loops keep their in-place writes in large programs:** At `-O2`, the compiler looks for read-only helpers that a loop
  can call without losing its proof that it owns a vector. That search stopped at 256 helpers per program, so new
  code in one module could slow down a loop in another: ten new helpers in the CSS selector cost the HTML5 parser its
  fast path. The search now covers every helper. The CI gate for the HTML5 hot loops passes again.
  On x86-64, the compiler also runs this analysis for packed-vector loops in modules above 2,048 functions with no
  write-proof proposals. A reverse-call worklist replaces repeated full-module scans for single-value call summaries.
- **`wal-db-create` no longer writes over a database whose `MANIFEST` is missing or can't be read.** It answered ok and wrote an
  empty WAL over the rows of epoch 1. It now refuses a directory with files that hold rows, names them and changes nothing
  ([details](db.md#3-tier-walwriter-durability-dbwal)).
- **A private `WalDb` database and `wal_fast` log stay private:** each checkpoint made its files new with mode `0644`, so
  everybody could read a database with mode `0600` afterwards. New files now have the rights of those that they replace.
  **Check the rights of databases that you protected this way** ([details](db.md#3-tier-walwriter-durability-dbwal)).
  - **You have to act if a group reads or writes your database:** it loses that access at the next checkpoint. The group of a
    file can't be seen, so `0640` and `0660` become `0600`, and `0664` becomes `0644`. This also hits a program with umask `0027`,
    whose database files are `0640`. Set the rights again after each checkpoint, or let the group read through the program that
    has the database open. On Windows rights are not kept.
  - A `LOCK` of `WalDb` or `wal_fast` that is a link, or no regular file, is refused now.
- **A private `db.pager` stays private:** `pager-vacuum` and `pschema-vacuum` wrote all rows into a new `pager.db` with mode
  `0644`, so everybody could read a file that had `0600`. It now keeps its rights, and so does `schema.aps` after a new index
  (not those of the group: `0640` becomes `0600`).
  A file that is missing (`pager.wal`, `heap.dat`) was made again with `0644`; now it gets the tightest rights of the others.
  **Check the rights of files that you vacuumed** ([details](db.md#opt-in-online-vacuum-dbpager_vacuum)).
- The database design points to the known problems of change streams and rejoins.
- **A TCP Raft node looks at the length of its metadata and of a stored snapshot before it reads them:** with a `raft_meta.bin` or
  `raft_snap.bin` of 100 MB, `db.acr_raft_tcp` took 202 MB of memory before it refused to start. It now takes 1.6 and 3 MB. A named pipe in the place of these files or of
  `raft_log.bin` no longer holds the start up for ever, and a link to nowhere no longer counts as a missing file: the node refuses both.
- **A TCP Raft node refuses another number of nodes:** nothing compared the length of `--ports` with anything. Nodes started with
  a shorter list formed majorities of their own, and rows that they had acknowledged were gone once all nodes ran again. Each
  node records the number in `raft_size.bin` now. See [docs/db.md](db.md#the-number-of-nodes-is-fixed).
- **One slow disk no longer unsettles a TCP Raft cluster:** a follower counted the ticks that had queued while it wrote and synced
  as silence of its leader, and campaigned against it after every append. With one of three disks slow, the term rose from 1 to
  77 in 45 s of light writing. Waiting ticks count as one now. A slow leader is still voted out. See
  [docs/db.md](db.md#what-a-node-does-when-its-disk-fails).
- **A TCP Raft node that runs out of memory says so:** its ticker is an actor, and one that gets no memory ends before its first line. The
  node of `db.acr_raft_tcp` then stayed alive without elections or heartbeats, and printed nothing. It now ends with a message. A
  leader notices at its next heartbeat when a request to another node is lost this way; before, that cost an election. The
  message itself can be lost for lack of memory, so a supervisor should also ask a node for its status.
- **A TCP Raft follower that is far behind catches up:** `db.acr_raft_tcp` put up to 64 entries in one request, whatever their size, and
  requests over 4 MiB are never sent. A follower that had missed that much got nothing at all, not even a heartbeat, and its
  elections pushed the leader out again and again. Requests are now limited in bytes too, and the leader refuses a row that
  can't fit into one. Older versions took rows that were up to 69 bytes too long. An entry with such a row is sent too, once
  both nodes run this version.
- **A TCP Raft node with more than 64 MiB of rows:** a status request joined all rows into one string for their checksum. That
  raised, and the node answered nothing any more. The checksum is now computed row by row, with the same value.
- **A row limit for TCP Raft clusters:** at 100,000 rows, one write of a new row was committed and could never be applied. From then
  on every write was answered with an error, and no linearizable read was answered. The leader now refuses such a write with
  `RAFT-ST-FULL`, and a delete makes room. Clusters that are stuck go on when their nodes are started with this version.
- **A size limit for TCP Raft clusters:** `db.acr_raft_tcp` never shortens its log. At 256 MiB of row WAL, writes were committed that could
  never be applied, linearizable reads got no answer, and a node with a longer log didn't start again. The leader now refuses
  writes from 224 MiB on with a status of its own, `RAFT-ST-FULL`. A full cluster can still be read and restarted, and nodes that
  are past the limit start again. See [docs/db.md](db.md#the-size-limits-of-a-raft-cluster).
- **TCP Raft nodes on a failing disk:** after one failed write or `fdatasync`, a node of `db.acr_raft_tcp` went on and acknowledged
  entries behind a broken frame of `raft_log.bin`. Its next start cut them off, so it refused to start, or started without
  entries it had acknowledged. With one such follower, an acknowledged row could be lost.
  - A failed write is now cut back and refused. After a failed `fdatasync`, rename or row WAL write the node stops, with a
    message and a nonzero exit status.
  - A start drops only a last entry that was never finished. It refuses damaged files and leaves them unchanged. Entries
    that older versions left in the log twice are accepted.
  - A start compares the rows with the log. Rows that were applied and that the row WAL has lost are written again.
  - A leader on a full disk makes room for another node. A node whose core actor fails ends instead of staying silent.
  - A node stores a snapshot before it installs it. When it can't finish, it stops, and its next start installs the snapshot
    as a whole. Entries of another history behind a snapshot are dropped.
  - A start checks such a stored snapshot like one that comes from a leader, and refuses when it is damaged or when the
    metadata is missing or older. It never installs one that isn't newer than the last applied entry.
  - [docs/db.md](db.md#a-raft-node-that-refuses-to-start) says what to do with a node that refuses to start, and how to
    [take the rows out](db.md#taking-the-rows-out-of-a-stopped-cluster) of a cluster whose log is full.
- **A TCP Raft node with a log of more than 64 MiB:** `db.acr_raft_tcp` joined the whole log into one string to replace
  `raft_log.bin`, and a string can't be longer than 64 MiB. A node with a torn tail never started again, and a running
  node whose last entries were in conflict with a new leader stopped answering. The log is now written in pieces.
- **`db.pager_schema`: no sync of the log goes ahead of `heap.dat` any more.** A full pool or WAL buffer made the pager sync
  index changes before the commit and before `heap.dat`. A power failure then destroyed rows of older, committed
  transactions that the open one wrote over; a single row could be enough when the pool was small or had just become full.
  `heap.dat` is now synced first there, at a checkpoint in no-WAL mode, and when an open recovers the log of a killed
  process. An open refuses a table that has a log but no `heap.dat`. Not covered: without sync mode older rows can
  still be lost, because the kernel may write `pager.wal` before `heap.dat`, and a part of a transaction that never
  committed can still be there after a kill or a power failure
  ([details](db.md#known-problem-older-rows-without-sync-mode-and-parts-of-an-open-transaction-dbpager_schema)).
- **`pschema-close` writes nothing staged after an error:** if `heap.dat` could not be synced, it still committed the index,
  and a power failure then lost rows of older commits. Now it closes with the last commit, also after a rejected row or a
  failed query, and answers with the error as before.
- The AlienDB guide has more known problems. A promotion and rejoining a replica that isn't outdated can lose
  acknowledged writes in the `ALNR` cluster. An archive of `db.pitr` can mix two histories when the old
  archive and the old cursor are used again after a restore. For most of these there is no safe way yet, and the guide
  says so.
- **Typed Alien-S leaves can choose their symbol visibility:** `(attrs (visibility default))` keeps an exported leaf public in a
  `--hidden` build, and `(attrs (visibility hidden))` hides one in any build. A shared library no longer needs C forwarding functions
  or a second object for its public entry points. It works on ELF64, Mach-O64 and Wasm32, and `--emit-header` declares the same
  visibility. `--verify-ir` now also checks that a `--hidden` object exports only the leaves declared default. Modules that
  don't use the attribute compile to the same bytes.
- `alien-ir-verify` keeps GC root provenance through partial shifts and masks on x86-64 and AArch64, so a reconstructed
  root cannot hide in an uncounted stack slot across a collecting call. Exact root copies are separate must-facts:
  masks, shifts, multiply, partial loads and mixed-path joins cannot count as saves in C re-entry functions, even
  when a mask precedes a shift that reaches or crosses bit 64. AArch64 functions with a leading `align32` may
  take their own entry address without being mistaken for catch handlers. The verifier also recognizes the exact
  arities of four ACR descriptor I/O wrappers; the builtin-table regression audit has no drift.
- **`db.storage` checkpoints can be larger than 64 MiB:** a checkpoint was built as one string, which holds at most 64
  MiB. All tables together count. A row with a number and a text takes 32 bytes more than the text, so 1.6 million rows
  with 10 bytes of text were too many.
  Above that, every checkpoint failed, the WAL could never be shortened, and after a crash that left a torn WAL tail the
  database did not open. Checkpoints are now written and read in pieces, in the same format. A database that did not open for
  this reason opens with this version. The heap of 8 GiB is the limit now, and the guide says how to stay below it
  ([details](db.md#on-disk-format--offline-salvage)). `WalDb`, `db.pitr` backups and AlienMVC still have the old limit.
- The AlienDB guide lists the known problems of the `ALNR` cluster and of TCP Raft. Acknowledged writes can be lost
  after a failover, a membership change or a stale read in a transaction.
  Clusters with one replica for each shard are affected by the stale reads. The guide gives advice only where a test has shown that it works, and no longer promises
  exactly-once change streams.
- **The rules that will repair failover in the `ALNR` cluster**, as pure functions:
  [`db.replica_rule`](../lib/db/dist_mods/replica_rule.aln) decides who may lead a replica group, who counts as a
  follower, what may be stored and when a copy may replace a log. A member is a directory with an id, so a replica that
  has lost its disk comes back as a new member. A change of the members that leaves the group without a majority can be
  taken back by the members from before it. Lean proves 43 claims over the shipped code. It also proves that a group of
  any size that asks these functions keeps every acknowledged write, also when members change or lose their disks,
  when the power fails and entries that no replica has confirmed are gone, when several groups start at the same time on
  the same directories, and when the survivor of a pair goes on alone. The
  proof names what the cluster around the functions has to keep, and what ensures it: a write has to be on the disk
  before it is confirmed, and a copy as a whole together with its epoch, which the `async` tier doesn't do after a power
  failure, and nobody may put an older copy of a directory back. Two searches call the same functions and go through crashes, power failures, lost disks, promotions, copies, late
  messages and membership changes in all orders that fit into small limits, one in groups of two and three replicas and
  one in groups of up to six. They find no lost write. The first one also finds no group that can't go on although a
  majority of its members has its disks and is still in it. With today's rules a write is lost within four to six steps. The
  cluster does not use the new rules yet. The guide now warns about a replica that is started on an older copy of its
  directory.
- Removed the seven unreachable `DL-CLEAR`..`DL-DRAW-TEXT` opcode constants from `lib/os/ui_mods/raster_2d.aln` (they were shadowed by the case-insensitively equal `dl-clear`..`dl-draw-text` builder functions).
- **A killed ACR actor's cleanup no longer waits behind another actor beside an idle worker:** when a file job ended just as
  the cleanup parked for it, the scheduler queued the actor again without waking a sleeping peer. The worker could then
  run another actor for a whole slice or a long builtin while the 100 ms bound of the cleanup ran out. This park now shows
  and counts the worker's other actors and wakes a peer, as an ordinary I/O wait does, on x86-64 and AArch64. The handover
  probe ends the job at every step of the park, with other work in each of the four queues.
- Compilation fails closed on unknown capability names instead of silently dropping a zero bit. AIR closure and
  runtime-call lowering reject unknown names before emitting code, and the linker rejects malformed or unknown
  capabilities in XAO stubs. The early OTel interface reader still ignores unknown names, as before; it does not
  replace compile-time validation.
- **AlienDB pager refuses a database whose newer meta page is damaged and whose older one names a root that was split
  since:** `pager-open` used to report no error, find only the keys below the old root (252 of 900 in the regression test)
  and write a checkpoint with that root. It now fails with `PG-ERR-CRC` and changes neither file. Databases that can be
  repaired from the WAL or the data pages still open, now also with the right height of the tree: after a bulk load into an
  emptied table it could stay wrong for good, and batch updates and vacuum failed. With one bad meta page an open now
  compares the good one, the WAL and the whole tree before it writes, and refuses the file if they contradict each other.
  It used to write a wrong row count, and once a page could be read again, a bulk load removed all rows of a table that
  counted as empty. A repair that is stopped starts again at the next open, and buffered puts of an older WAL don't go over
  a newer tree: such files are refused. A WAL with wrong records under a right checksum no longer makes `pager-open` raise
  ([details](db.md#damaged-meta-pages-dbpager)).
- **ML test drivers in Alien:** The ALDW stream, Hopper Batch 2 and embedding cache suites build their mock CUDA
  drivers, C ABI shims, host ABI callers and white-box probes from Alien and Typed Alien-S sources instead of C text. The
  stream suite also checks that a stream ends with a CUDA error when a batch can't be acquired.
- **`acr-net-splice` with a second reader on `io_uring`:** With `ALIEN_ACR_IO_URING=1`, a read of the source during a
  splice could turn buffered receive back on, even if it timed out with no bytes. The splice then missed what the
  peer sent next and could report a normal end. A running splice now keeps buffered receive off for its source,
  counted so that several splices can share one source, and every exit allows it again. The default `epoll` backend
  was not affected.
- **Several readers of one socket on `io_uring`:** With `ALIEN_ACR_IO_URING=1` and more than one worker, a read that
  waited beside a splice or another reader could return later bytes before earlier ones, or report the end too early.
  The read that started the reactor could also wait until its timeout although bytes had arrived. Every read and
  splice now makes one locked check before it touches the socket. A read that a splice interrupts keeps its timeout,
  which used to start again (a limit of 600 ms could take 1,050 ms). Small reads of a socket with many blocked writers
  are also faster, because they no longer walk the list of those writers.
- The Wasm32 leaf body and leaf inline tests also check Homebrew's `llvm@18` and `lld` kegs for `wasm-ld` on macOS, matching `wasm32_leaf_size_test.aln`.
- The Wasm32 SIMD loop test now checks the same Homebrew LLVM and LLD kegs, including `llvm@18`, for `wasm-ld` on macOS.
- `alien-ir-verify` destroys undefined integer results after local and external `void` and FP-only calls, while
  permitting harmless unused integer lanes in FP-only callees and retaining caller address refusal taint.
  Native checks cover raw-mode routing, narrow address-register cases, empty dumps and unreachable indirect
  branches. Broader global, mask, memory and FP taint detours remain a separate soundness issue.
- Added `lib/checked_mods/flatbuffers_checked.aln`, a pure, allocation-free FlatBuffers validator and emitter. It checks
  roots, vtables, fields, vectors and strings, and walks nested tables described by a small schema under depth and work
  limits, so deep chains and shared subtrees cannot run away. The suite compares it with `data.flatbuffers` on truncated
  and mutated buffers. It extracts to Lean but has no proofs yet, and the walker does not follow unions.
- Added [checked XML 1.0 validation](../lib/checked_mods/xml_checked.aln): well-formedness with depth, attribute, node and
  name limits, fail-closed DOCTYPE and ENTITY rejection, and a canonical escaping encoder, all allocation-free with a reused
  work vector. Tests check parity with `data.xml`. It has no Lean proofs yet.
- **Wasm32 SIMD loops in Typed Alien-S run about 1.75 times as fast:** at `-O2` and `-Os` a counted loop that only reads memory
  now checks its pointers and its last address once, before it starts, instead of in every iteration. An `f32` dot product
  over 4,096 values takes about 11.4 ms instead of 20 ms for 20,000 calls in Node 22. That is within 3% of Clang's C at `-O2`
  and at least 5% less at `-Os`. The pass that shortens `-Os` bodies now also handles SIMD and runs at `-O2`, so the function
  shrinks by 21% at both levels. The repository's 94 leaf modules that build for `wasm32-none` shrink by 7.7% at `-O2` and 1.6%
  at `-Os`, and none grows. A bad pointer still traps, but it may trap before the loop, with the message `unreachable`.
- **Smaller x86-64 compiler binary:** `.text` drops 1.78% (about 659 KB), back under its budget, with no
  measurable change in compile time. A last pass over the compiler's own machine code lets neighbouring allocations share
  one heap-pointer update, tests object kinds with shorter instructions, and clears stack slots on slow paths with
  push and pop. Programs you compile are byte-identical. Fourteen duplicate helper functions are gone too, so the
  AArch64 compiler stays the same size to within 0.01%.
- Touch AMBS reassembly runs in a single freestanding Typed Alien-S object, with overlap-safe word copies and no Wasm32 shadow stack. The reconciliation suite pins both AMBS records and checks each AMBP header guard independently.

- `alien-ir-verify` rejects oversized ELF function extents and tests longest-alias, nested-function and bounded Mach-O entry checks.

- **C++ hosts can catch exceptions thrown through AArch64 `--acr --lib` exports:** these objects had no unwind tables, so
  an exception thrown by a C++ callback ended in `std::terminate` before it reached the host's `catch`, at `-O1`, `-O2` and
  `-Os`. Now each export and callback it leaves restores the thread's call depth, saved frames, string buffers, arenas and
  open `--otel` spans, and poisons taken handles as a trap does. The tables add 29 KiB to a small library. x86-64 output is
  byte-identical, and its `--acr --lib` objects still terminate.
- **Apple `--lib-shared-rt` objects link with `ld64.lld`:** the linker rejected the macOS and iOS module and runtime objects
  over the form of their personality pointers. They now use the indirect form of Apple's own compiler. The linker also took
  labels inside functions for functions without unwind tables, which hid the tables of the code after them (a third of
  the calls in a small library). Such labels are gone from these symbol tables, except those that a relocation needs: one
  or two in each export and callback of a `--lib-shared-rt` library, for example six in a small one for macOS.
- **AArch64 `--lib-shared-rt` survives a C++ exception followed by a collection:** an exception thrown from a C callback
  through exported Alien functions left the thread's list of saved Alien frames pointing into discarded stack. The next
  collection then crashed, never finished, or missed live lists of the surviving frames, at every optimization level. The
  runtime now unlinks those frames as the exception passes each export, as x86-64 already did. A new test throws through
  five nested exports and collects, on both targets.
- Macro expansion reuses its verified refinement-free syntax scan before type-alias expansion, with a one-entry
  per-pass structural memo. It never caches user macro results or gensyms. The permanent macro soundness gate
  covers hits, changed and foreign inputs, pure calls, local shadowing, module redefinition and exact ELF bytes.

- **Programs with many macros compile faster at the same output bytes:** when a macro needs the compile-time sandbox, the
  compiler no longer verifies, allocates and emits helpers that no macro can reach, such as the unused accessors of a
  struct. It also finds macro names by length first. The AlienPic touch app at `-O2` takes 10% fewer instructions.

- **`(const-ptr-table ...)` works on `wasm32-none`:** function-pointer dispatch tables (such as `ampk_tier_wasm*`)
  now lower through `R_WASM_TABLE_INDEX_I32` entries in `reloc.DATA` plus an active Elem segment on the imported
  `env.__indirect_function_table`, with `R_WASM_MEMORY_ADDR_I32` entries for `static-addr`/`const-addr` targets.
  C or Alien callers load a function pointer from the table and dispatch through `call_indirect` after `wasm-ld`.
  The freestanding verifier accepts valid tables and refuses forged, out-of-bounds, wrong-kind, or non-const table
  entries. Entry kinds with no Wasm32 lowering (`isr-addr`, `leaf-offset`, `blob-addr`/`blob-end`, `link-addr`)
  stay rejected fail-closed.
- **Large native libraries compile in 6% to 17% less memory:** for an object with 1,024 or more functions, the compiler now
  collects its heap once between optimization and code generation, when little of it is live. Before, the heap could fill
  up just before exit, and the copying collection then held two large heaps at once, about 100 MiB more. On one worker, the
  full AArch64 media library peaks at 576 MiB instead of 646 MiB, its decoder at 309 instead of 371 MiB, and the x86-64
  mobile database core at 592 instead of 629 MiB. The objects are byte-identical, and builds aren't slower. The largest
  AArch64 objects that aren't libraries (from 2,048 definitions, or 4,096 at `-O2`) usually compile in fused parallel
  chunks. That path doesn't collect here, and neither do Wasm32 objects, ELF executables or the native Windows compiler.
- **Wasm32 copying GC:** a program no longer runs out of memory because the collector has no room for a second copy of the
  old generation. When a major collection cannot map a to-space, it now marks the live objects and slides them together
  in place, and reports out of memory only if they and the pending request still do not fit.
  - Until that point nothing changes: a program that never got there keeps its collections, addresses and page counts.
  - With 300 rounds that each drop 4 MB under the default 256 MiB maximum, live sets of up to 94% of the maximum now
    finish; before, 16% failed. The in-place collections become frequent above about 85%.
  - It works the same way for an imported memory whose host grants less than the module declares, including one that cannot
    grow at all, and above 1 GiB, which is the most that one to-space can hold.
  - An instance without exceptions can be used again after `alien_wasm_reset()` even when it ran out of memory with a full
    old generation.
  - A program that catches out of memory can see a request succeed that used to fail.
  - One `AlienMediaWasm` object now decodes 12 MP pictures one after another in the same instance. Before, each one after
    the first started a new instance.
  - The collector now shares one copy loop between minor and major collections and drops checks that can never fail on
    Wasm32. Modules with it are about 2 KB smaller than with the first version of the in-place fallback, and about 1 KB
    smaller than before the fallback. Heap-free modules do not change.
  - The Wasm suite runner also turns off V8 fast API calls, because Node 22 can crash inside its own `fd_write` when that
    call collects the V8 heap. That host crash looked like a Wasm heap failure in list-building loops.
- **`fork()` in a process that uses an Alien `--lib` library:** A child could hang at 100% CPU when another thread was
  attaching to or detaching from the library during the fork, and always hung when it used a worker pool that the parent
  had started. The library now registers `pthread_atfork` handlers for all its runtime locks and resets what the missing
  threads left behind. See the [fork contract](multi-target.md#c-abi-lifecycle-functions--dlclose-quiescence-contract).
  A library that itself serves the `malloc` of its program keeps working: what the registration allocates no longer sends
  it into endless recursion or a deadlock, also when several threads make the first call at once.
- **`<pfx>alien_lib_shutdown()` unbinds a bound `ExtBytesRegistry`:** the host may free the registry right after the
  shutdown, and binds one again when it restarts the library.
- The `make verify` wiring check temporarily accepts either of two complete sets of Make cache macros, so a follow-up can replace them and narrow it back.
  It now also refuses a pinned macro that is conditional, uses `?=`, `+=` or `override`, or has the `CACHE_OS_SH` body of the other system.
- `--verify-ir` on `wasm32-none` no longer rejects valid code that mixes more than 16 large integers into one value, such as
  a `usize` hash at `-Os`. The Wasm verifier took every five-byte `i32.const` for a possible static-data address. It now
  tracks only the ones `reloc.CODE` relocates. The 16-address cap, bounds and `.rodata` write checks on those are unchanged.
- **`--opt-notes` accepts Apple clang 21 / `ld-27106.1` (Xcode 27.2, [#57](https://github.com/alienlang/alien/issues/57)):** With no inputs this linker
  exits 1 on an undefined `_main`. The probe takes that exact report after a versioned Apple `ld` banner, its build lines and
  its search paths, and refuses anything else. When the probe refuses a linker, the error now gives the reason and the line.
- `--fail-on-opt-fallback` and `--opt-notes` see definitions emitted by macros that expand in the JIT sandbox, such as
  one that reads a vector literal. With `--no-cache`, a fallback in such a definition passed the gate with exit 0 and
  wrote the output. It now exits 2 and writes nothing, like the same definition written by hand.
- **x86-64 `-O2` vectorizes 4-lane `u64` hash loops again:** since `1a0d6948c1` the untagged loop index was stepped as
  `((i << 3) + 256) >> 3`, which hid the stride from the AVX-512 (`vpmullq`) and AVX2 stripe loops. The compiler now
  proves from the range of the loop limit that the step cannot wrap, and emits `i + 32`. A 16 KiB stripe hash runs about
  1.1x faster than before this fix. Steps that can pass `2^60` keep the exact wrapping form.
- `alien-ir-verify` checks more of the GC root rules around C calls on x86-64 and AArch64. In a function that calls C it
  now refuses:
  - fewer counted GC slots than callee-saved root registers, in the metadata or in a constant count the prologue writes;
  - MIR that calls a C function more or less often than AIR-L, or AIR-L that drops a call AIR-H makes;
  - a root register that is read, or that reaches a call, trap or exit, with a value from before the C call, also one that
    came back through an uncounted stack slot.

  In any function it refuses a caller's root register kept in an uncounted stack slot across a call that may collect, or
  across any call or trap once the function has a catch handler. Compiler-emitted programs without C calls verify as
  before; a hand-made dump without C calls may now be refused.
  [Exact rules and gaps](internals.md#known-issues--open-work). Two kinds of correct code that this refused at first verify
  again: some functions with two or more catch handlers, such as `--otel` code that pops scratch registers in the second
  one, and a function that takes the address of its own entry.
- **`alien-ir-verify` accepts the newest builtins:** `fd-fchmod`, `proc-spawn-pgrp` and `proc-kill-pgrp` verify on
  x86-64 and AArch64 when called right after a user function, which was refused as a stale argument register. The
  tracing builtins (`trace-event` and the rest of the 25 `--otel` closures) verify as first-class values. The reference
  evaluator runs the three builtins and charges their capabilities, and `alien-mvc` reserves their names. A new audit
  compares the verifier's closure, arity, ACR and AArch64 return-value tables with the compiler's own table functions,
  so a builtin missing from one of them fails `irv_regress_test.aln`.
- Parallelized `make test-ml-serve`, `make test-ml-train`, and `make test-ml-vulkan` via the Pure-Alien streaming
  runner `tests/ml/runners/run_ml_domain_tests.aln` (configurable with `ML_DOMAIN_TEST_JOBS=1..16`, default `4`),
  isolating timing-sensitive serve checks solo and preserving process-group cleanup and fail-closed CI coverage checks.
- **`sys-fd-read-bytes` no longer blocks an ACR scheduler worker (Linux and macOS):** an actor that read from an empty pipe,
  FIFO, terminal or socket held its worker until input came. With `ALIEN_ACR_WORKERS=1` every other actor stopped, and a
  forced exit waited for a writer. The read now runs on the dirty I/O pool, called directly or as a value, as it already did
  for direct calls on Windows. Results, errors, timeouts and capabilities are unchanged, and a program's own
  `sys-fd-read-bytes` still runs as written. A forced exit interrupts a waiting read with `SIGURG`, for which such a program
  now installs a handler, or with a free real-time signal when the host program handles `SIGURG` itself. Each exit call
  returns only after the read has ended, so later input is never lost to a killed actor.
- **`<pfx>alien_lib_shutdown()` of an `--acr --lib` library no longer crashes on macOS and iOS:** since the change above,
  shutdown also resets the signal that ends such a read. On Apple targets the helpers for that cleared a field of the thread
  context, which a host thread does not have there, so the first shutdown ended in SIGSEGV or overwrote 8 bytes of the host's
  memory.
- TouchKit C11 parity tests find Clang on `PATH` or use an explicit `CLANG` path. The flat-JSON harness is now
  Clang-only; the prior `gcc` fallback was dropped. Invalid overrides fail instead of skipping. The Alien drivers
  link the production iOS parsers without generating C source files, pin all four parser signatures and compare
  the native-service leaf's emitted header with the handwritten declarations. Numeric macro values and both
  flat-JSON array dimensions are checked independently of integer suffix spelling.
- AArch64 `alien-ir-verify` no longer reports a false R1 violation for `lib/num/rational.aln` at `-O2`. Its GC-root check
  dropped a tag test held in the flags at a `cset`, although `cset` does not write flags, so the guarded `csel` after it
  looked like a raw word in `x22`. The compiled code was correct: the value is a negated fixnum or zero.
- The web server no longer sends a body when it answers `HEAD` with an error of its own (RFC 9110 section 9.3.2). A bad
  request target, a missing asset, an unusable response from a handler and the like now give `HEAD` the status and fields
  of `GET` alone, over HTTP/1.1, HTTPS and HTTP/2, in MVC apps and in the development servers. Before, the text could be
  read as the start of the next HTTP/1.1 answer, and HTTP/2 clients gave up the stream. `acr_http`, refused `acr_ws`
  upgrades and the HTTP endpoint of the warehouse no longer send a body for `HEAD` either. The warehouse and the Touch
  DevTools server now also answer `HEAD` for a page with the status of `GET` instead of 404.
- Fix stale `opt_notes_test` `-O2` leaf-loop provenance expectation: dead integer-specialized twin `sum-n__fx` is pruned (`854f5b33b1`), so `sum-n` inlining now reports `"into":["main"]`.
- **ACR scheduler lock race fixed:** a worker that gave up its queue lock to drain its remote inbox went on without the
  lock when a thief had emptied the inbox first. It could then lose actors, damage its overflow list or release a lock
  that another thread held. It now takes the lock back before it touches the list. A probe steps through the race on
  x86-64 and AArch64, and a stress fixture runs overflow lists, inboxes and thieves together.
- **`alien --file X --run f` keeps finished executables between runs (Linux):** a second run of an unchanged program skips the
  compiler. A web test that takes 1.5 s to build starts in about 11 ms, and a one-line program in 4 ms instead of 11 ms.
  - An entry belongs to the exact sources, options, compiler and `alien` binary. Output, exit codes and executable bytes are those
    of a build without the [run cache](cli-and-tooling.md#run-cache). Failed builds and `--verify-ir` builds are never kept.
  - `--cache-dir` or `ALIEN_RUN_CACHE_DIR` moves the cache. A directory that is not private is refused with a warning.
    `ALIEN_CACHE_PORTABLE=1` lets a copied checkout with a copied cache hit.
  - `--no-cache` or `ALIEN_NO_CACHE=1` turns off this cache and the macro, module and stdlib caches. `--batch`, `--emit-air`,
    `--expand-macros`, `--verify-native` and `--pgo-emit-marks` take the flag too.
- **Objective-C burn-down:** Typed Alien-S `extern-data` symbols now allow `$` and `.` for Objective-C class names such as `OBJC_CLASS_$_NSObject` on ELF, Mach-O, and COFF objects; and hosted `extern-c` allows distinct Alien bindings to share one C symbol such as `objc_msgSend` with a single `UND` symbol while keeping per-site type checking. Covered by `tests/multi_target/alien_s/als_osx_extern_test.aln` at `-O1`, `-O2`, and `-Os` on x86-64-linux, aarch64-linux, and aarch64-apple-darwin, including live x86-64 execution and symbol-table checks. See [Typed Alien-S](alien-s.md).
- **`ffi-callback` under `--lib-shared-rt` plus smaller AArch64 hosted callbacks (80% smaller):** `ffi-callback` now works under `--lib-shared-rt` on x86-64 and both AArch64 targets with `--verify-ir` clean; hosted AArch64 callback trampolines fell from 1,568 B to 312 B on `aarch64-linux` (-80.1%, IR 1,612 to 324 B -79.9%; Darwin IR 1,564 to 324 B -79.3%) by sharing TC helpers, and `ffi-callback` entry/exit now emit the same cleanup marks as `export-c` so C++ exceptions and `pthread_cancel` unwinds decrement call depth cleanly. Covered by `tests/multi_target/ffi/ffi_callback_shared_rt_test.aln` (live x86-64 and AArch64 under `qemu-aarch64`).
- The Wasm32 leaf size test also finds `wasm-ld` in Homebrew's `llvm`, `lld` and `llvm@18` directories on macOS.
- Register `fd-fchmod`, `proc-spawn-pgrp`, and `proc-kill-pgrp` in the AIR verifier's builtin closure table (restoring Phase 0 parity after `1ac5b8c205`; the `sys` template pin already matches on `main` and passed Z3 checks against live code generation).
- **Fixed wrong Typed Alien-S AVX2 results at `-Os`.** When `-Os` inlined a private `(attrs avx2-fma)` leaf, the leaf's
  `vzeroupper` came along, and a constant or another 256-bit value kept live across it lost its upper half. In a loop, every
  iteration after the first could store wrong lanes. `--verify-ir` refused such code, but a plain build did not. The compiler now
  inlines first and places `vzeroupper` afterwards, and a loop that makes calls keeps its constants inside. This also fixes
  `-Os` builds that stopped with `post-inline AIR verify failed`. Calls to `(attrs avx2-fma)` and `(attrs avx512)` leaves are
  checked for a CPU guard before inlining. New tests compare every lane at `-O1`, `-O2` and `-Os`, and check that an unguarded
  call is refused at each level even when the leaf uses only 128-bit operations.
- The Touch dev push hub no longer misses or repeats saves:
  - It read stdin inside an actor, which blocked a scheduler thread and could leave the file watcher parked until the next
    command, so an edit was never pushed. With one ACR worker no save arrived at all, and `devtools-http` never answered.
    Both servers now read stdin on the native main thread.
  - A save made while the daemon first compiled the app, before its hub was watching, was never pushed. The hub now
    watches from the source that was compiled.
  - A save that landed between the watcher's stat and its read could be reported twice.
  - Fatal server errors close the listener and remove a generated key without signalling a process or writing stdin.
    Main returns 1 at its next mailbox check; a blocked stdin read still needs EOF or a complete command.
- Fix `--xao-cache` and `alien-eval` rejecting `(import m :only (Case make-Case case-x))` with
  `Malformed case clauses` (and the `Cond`, `Match`, and `Let` spellings): the pre-expansion walker in
  `xa-check-no-internal-ops` (and its evaluator parity in `xae-pv-form-b`) had no `import` rule, so it checked the
  `:only` name list as a `case` form. Both now validate `import` and `export` name lists symbol by symbol as data.
  Export entries that are not symbols are checked as expressions, and imports are checked before both
  expansions in `alien-eval`. The XIF1 `!`/`&` trigger path needed no change, since `xal-xif-trig-idxs` already strips those
  prefixes and `newtype Case (!vec i64)` functions taking `&Case` and `!Case` pass cold and warm cached builds;
  cold and warm cached ELF outputs are byte-identical to each other (they differ from the uncached build).
- The Touch clean AOT benchmark uses a shared Pure Alien UIKit entry point for both iOS backends and adds a host-only
  Linux C11 link and first-frame parity self-check. The Swift and Kotlin compiler comparators remain unchanged.
- **Fast expansion of user macros inside binding forms:** A user macro inside `if-some`, `when-some`, `if-match`,
  `when-match` or a `record` pattern no longer sends its whole expansion wave to a freshly compiled sandbox image. The
  direct host walker now expands these forms itself, with the output, gensym ids and scoping of the sandbox walker. For
  20 to 100 call sites macro expansion takes about 5 ms instead of 170 ms (about 30 times faster). Self-tests compare
  27 shapes with the sandbox walker and check one expansion per call in a single wave.
- **Per-wave checked macro image reuse:** Macro sandbox batches now reuse one checked image per expansion wave instead
  of recompiling it at every 512-form boundary or depth/OOM retry. Cache state is returned purely in a fresh slot of
  `xa-jit-sandbox-stats` only after a valid image installs and is threaded functionally across batches -- the runtime
  never mutates any caller-supplied `forms` vector, leaving ordinary callers and custom `xa-jit-compile-sandbox` hooks
  completely untouched. Eligible x86-64 cached images also reuse assembled code across fresh mapping addresses
  (falling back to normalized IR on near/far layout changes) with zero extra scans on non-cached JIT links. Sandbox
  mappings, heap, initialization, isolation and fuel limits remain fresh. Wired 520/1100-definition and user-hook
  immutability regressions cover exact expansion, hygiene, fuel, ELF bytes, relocation and denial.
  - In-process builds (JIT, daemon, module cache) again expand macros that need the sandbox. Sealing the image probed the
    sandbox inside the compiler's own `xa-try`, so these builds failed with `xa-jit-sandbox cannot be nested inside a
    sandbox or xa-try`. Real nesting is still refused.
  - A macro that reads past the end of a list with `nth` gets `nil` in the direct host walker too, as at run time, and no
    longer needs a sandbox image. The audio kernel example and two audio tests go from 2 images to 0 with the same bytes.
- **Open-FD permissions (`fd-fchmod`) and opt-in process-group subprocess lifecycle (`proc-spawn-pgrp`, `proc-kill-pgrp`):**
  Added `(fd-fchmod fd mode) -> i64 !fs` for TOCTOU-free permission updates on already-open descriptors (`-EBADF`/`-EINVAL`
  range validation, `EINTR` retry, `-ENOSYS` on Win64, compile-time rejection on Wasm), plus POSIX opt-in process-group spawning `(proc-spawn-pgrp argv)`
  and lock-held `(proc-kill-pgrp h)` (`!exec`). Grouped handles establish `PGID == child PID` (`setpgid` on Linux,
  `POSIX_SPAWN_SETPGROUP` on macOS, fail-closed on Win64), sweep `-pgid` in both stock and ACR `proc-wait` after proving
  leader exit via `waitid(WNOWAIT)` (including when a grandchild inherits stdout), and kill `-pgid` on forced ACR actor exit
  during active subprocess I/O. Covered in both stock and ACR by `tests/test_fd_fchmod.aln` and `tests/test_proc_pgrp.aln`.
- Touch benchmark drivers use Alien slab-address objects instead of generated C adapters. The live-edit host checks
  exact header prototypes and poisons active output bytes before timing, with full-capacity poisoning in live checks.

- The package runner can list the resolved sections of each shard and rejects exclusions that match no selected
  rows. The CI coverage gate checks reachability and full recipes for the targets that cover excluded library suites.
- **Docs-only CI fast path:** Every push to `main` runs the full matrix. Before, a docs push that replaced a waiting code
  push could turn CI green for code that never ran. Only a pull request that changes nothing but the changelog, reports or
  agent guides still takes the fast path.

- CPU Safetensors requires every shape prefix to fit in an unsigned 64-bit integer, even when a later zero
  makes the tensor empty, and returns a normal error when a save header exceeds 64 MiB. New CPU tests cover
  Safetensors refusals and thread isolation, BF16 pack lifetime across frees and forks, and exact HSTU results
  and gradients for nonzero inputs.
- Added hardware-free contract tests for frontier LLM and DW-GPU dispatch and CPU recommendation operators.
  The suite checks exact errors, hand-calculated tensor results and matching outputs under three compiler modes without a C compiler.
- Pure Alien ML tests now execute the emitted grammar masks and state advance at their exact limits, reject an open
  SPIR-V block at function end, and cover mixed-precision and bulk f32 NaN boundaries.
- `ALIEN_ML_PURE_RT=1` opts `ml.runtime` into the Pure Alien daemon builder. `auto` uses that builder when available
  for a non-sanitized build. Unset, empty and `0` still select the C daemon. The two builders publish under separate names,
  even when the caller supplies an output path.
- The ELF loader audit now calls the updated symbol table parser, restoring native runtime artifact verification.
- Added a seeded structure-aware fuzz suite for the pure ML runtime's Safetensors, wire, reply, number and PTX cache
  parsers and all 30 Metal and Vulkan helper exports. It checks 4,458 cases with exact refusals at `-O2`, `-O1` and with
  a 64 KiB GC nursery, without a C compiler.
- Optimized x86-64 executables fold more address adjustments when flags are dead. Standalone ELF programs with a custom CLI entrypoint keep only the export rows they can use, without dropping backtrace names.
- **Typed Alien-S loop unrolling now substitutes induction variables in `cond` tests as well as bodies.**
  Unrolled field-array accesses retain runtime bounds checks for dynamic indexes; if substitution produces a
  constant out-of-range index, the original loop is kept.
- The compiler drops integer-specialized twins and other generated clones that later inlining orphaned, along
  with the private originals they left without a caller. Whole-module reachability keeps anything an export,
  closure, module data, witness proof or cross-unit caller can still name, so a self-recursive dead twin no
  longer keeps itself alive. The rule runs at `-O1`, `-Os` and `-O2` on every whole-module pipeline. An `-O2`
  object build of the Lean tool sheds 1.5% of its bytes and 2.2% of its text, and its AArch64 executable sheds
  1.7%; `-Os` shrinks the same way with unchanged answers.
- A hop between two [ACR](acr.md) actors on one worker costs less again. The wakeup fix for handovers had added 6.6% to the
  instructions of the ping-pong benchmark on x86-64. The receive path now takes its last look at the private actors once,
  right before the switch, or when no switch happens, and keeps nothing in memory for the rare call that shows some. The
  benchmark runs about 1.4% fewer instructions than before that fix. The wakeup guarantees are unchanged, and a check of
  the emitted code keeps values out of that routine's stack frame.

- Freestanding Wasm32 Alien-S `-Os` uses i32 for proven narrow comparisons and low-bit arithmetic, folds
  constant pointer displacements into memory operands where the 64-bit address cannot wrap, and reuses
  same-type locals confined to straight-line code. Bounds and configured trap behavior are preserved.
- Fixed `--acr` actors that skipped their `unwind-protect` and `defer` cleanups when killed on Linux, Android and Apple,
  leaking whatever the cleanup would have released. The first preemption check inside a cleanup saw the kill again and
  aborted it. The cleanups of a killed actor now share one bound of 100 ms and 4,096 reductions that is never renewed.
  Loops, file jobs, FIFOs and connections to other nodes all end with it, and other actors keep running meanwhile. A
  subprocess call that is still queued by then ends its child, which is reaped as soon as no other actor uses it. Under
  `--acr-coop`, only waits meet the bound. `--xao-cache` and `alien-link --acr` builds behave the same. Programs without
  cleanups carry none of this code, except in those two shared-runtime builds.
- Added a Linux shared-library test that audits all 92 ML runtime exports and checks all 79 public FFI and DLPack
  calls against the CPU contract. When a candidate is supplied, it also compares results and diagnostics with the C library.
- Native Alien CPU tests now check fused math, HSTU, table-batched embeddings, BF16 packed logits and pack lifetime,
  Safetensors framing and round trips, and the pure iSTFT and transposed convolution evaluators without C fixtures.
- CI runs its slowest library suites in halves (`deflate`, `zstd` and four `dw_*` suites) and starts the longest
  suites first, in six `test-lib` shards instead of four. The 22 CPU shards are repacked by measured time. The suite names
  still run every check, and the runner refuses to start when a row would be dropped or repeated. `check-ci-coverage`
  fails when a `test-lib` shard or a `test-ml-cpu` part is missing, repeated or narrowed, or when the checks that belong
  to one shard only run on another or on none. In both copies of the workflow it also pins the whole job that runs them
  (`linux-domain-suites`) by SHA-256, so any edit to that job needs a new pin; other jobs are not pinned. The `sql.js`
  comparison now runs even when another suite on its shard fails.

- Typed Alien-S `wasm32-none -Os` can inline small private callees and larger single-site callees when the ABI
  checks are redundant. It drops unreferenced bodies, computes low address bits in i32 after proving or checking
  the full address, and reuses Wasm locals across control-flow scopes; traps of loads that are used stay.
- Bound-proof gates now read fueled native bridge requests and every loop class emitted by `alien-lean`, restoring
  `make verify-acr` and `make verify-domains`. Fuel-dependent wrappers use the same native-claim rejection as loops;
  compiled representation bridges remain mandatory for other definitions. Unknown requests still fail closed, and
  regression tests cover malformed requests, fuel handling and attempts to bypass the compiled audit.
- Freestanding Wasm32 Typed Alien-S code is 4.8% smaller at `-Os` over the repository's 97 `.als` files that build for it.
  A final pass over each body keeps unsigned 32-bit values and pointers in `i32` locals instead of widening them at entry,
  splits locals that hold unrelated values, merges copies and reuses parameter slots. Results, traps and the
  stack-pointer checks of `alien-ir-verify` don't change, and `-O1` and `-O2` emit the same bytes as before.
- Bound-proof gates now check what the operators and numbers in a statement mean. They used to accept a claim or a
  representation bridge that brought its own type class instance, such as a `<` that is always false or a numeral that reads as
  999 and means 261, a bridge that held for empty arrays only, because any positive size limit would do, and a bridge that
  left out the value 0 where nothing divides by it. Now every instance has to be in a reviewed list of 55 forms, a size
  limit has to be at least `2^30`, and only the divisor of `mul_ratio` may be assumed to be not zero. This holds for the
  actor runtime and app suites that go through these gates, not for every proof. None of them used any of these gaps.
  999 and means 261, and a bridge that held for empty arrays only, because any positive size limit would do. Now every
  instance has to be in a reviewed list of 55 forms, and a size limit has to be at least `2^30`. No proof on `main` used
  either gap: the bound suites use exactly the listed forms, and both of their size limits are `2^30`.
- **AArch64 I8MM and quantized NEON in Typed Alien-S:** leaves can check for I8MM themselves instead of building the whole module with
  `--a64-i8mm`, and they get 26 more `v128` operations: pairwise sums, byte shifts, shift-and-insert, multiply-accumulate with
  lanes, deinterleaving, and narrowing without saturation. Each is one instruction on AArch64, where kernels had to
  leave the vector registers or go through table lookups before. `(cpu-has-a64-i8mm)` and `(cpu-has-a64-dotprod)` pick a
  kernel at run time on Linux, Android and bare metal, `(attrs a64-i8mm)` and `(attrs a64-dotprod)` carry the proof across
  calls and modules, also when `-O2` inlines the callee. `v128-smmla-i8->i32` is one `smmla` there, and dot products behind a
  DotProd proof become `sdot` and `udot` without a flag. The compiler and
  `alien-ir-verify` each reject an unproven instruction, and the verifier also decodes these instructions from the
  object and compares them with the MIR. Values that the allocator recomputes for a branch go before its CPU check, and so
  do the instructions that quiet `f32` NaNs, so the check stays next to the branch even in a kernel that also scales by
  `f32` values. The backend stops if a later pass parts the two. Execution was checked under QEMU, not on hardware. See
  [the guide](alien-s.md#aarch64-neon-dotprod-and-i8mm-operations).
- **AVX-512 BF16 in Typed Alien-S:** x86-64 ELF leaves can convert `f32` vectors to BF16 pairs and run the BF16 dot
  product (`v512-cvtneps2bf16`, `v512-cvtne2ps2bf16` and `v512-dpbf16ps`), which is what a BF16 matrix multiply needs.
  `(cpu-has-avx512-bf16)` picks the kernel at run time from the same cached probe, and `(attrs avx512-bf16)` contracts
  work across modules, also combined with VNNI. Neither feature proves the other: the compiler and `alien-ir-verify`
  each reject BF16 under a VNNI check and VNNI under a BF16 check, and the verifier pins the probe's leaf 7 subleaf 1
  read and the exact EVEX bytes from GNU as. There's no new flag, because `--allow-fp-simd` is already the opt-in.
  `als_v512_bf16_test.aln` compares the conversions with an integer round-to-nearest-even reference and runs spilled,
  masked-tail and combined kernels on hardware. See [the guide](alien-s.md#x86-64-v512-simd-avx-512-vnni-and-bf16).
- **Faster and more precise checks of Alien-S struct arrays:** `--verify-ir` took about 40 seconds for some modules in which one
  leaf used `field-at` and others were large, and now takes less than one. It also accepts an AArch64 helper that checks the length
  of a slice and then reuses its register, which it used to reject with a slice bounds error.
- The Win64 PE/COFF audit now flips all 32 `.drectve` characteristics bits independently, tests all 15 non-one-byte
  alignment encodings and requires all 65 damaged objects to fail. The existing checks for directive text, relocations,
  line numbers and DLL exports remain intact. Its comments distinguish the emitter's exact flag and alignment contract
  from the PE/COFF specification.

- Mutation suites can run in slices. `--shard K --shards N`, or `ALIEN_MUTANT_SHARD=K/N` with a `make verify-*-checked` target,
  runs every N-th mutant from the K-th one, so N slices run each mutant exactly once. Runs without it still take all of
  them. One slice is not a full check: `run-mutants.aln` adds axiom queries only for the theorems its mutants aim at, and Arrow
  IPC splits its 22 runtime kills. Only a complete set of slices covers everything. Runners with their own mutant loop, such as
  Ogg, MP4 and EBML, ignore the variable. `make check` and `make verify` refuse to start with it. Reports name the slice, and one
  that killed all of its mutants prints a `[MUTANT-SLICE]` receipt.
  The 30 Lean CI shards now take their targets and slices from a planner that packs them by cost, longest first. It refuses a
  Makefile recipe that runs another suite than its target owes, or only a slice of a target that is planned whole. Each shard
  checks that the plan leaves nothing out, that every slice printed its receipt with the planned suite, and that no whole target
  printed one. The summary job fails unless all 30 shards computed the same plan.
- The x86-64 standalone `export-c` exit for JIT hosts now links, because the object builder roots the runtime
  helpers named by entry and FFI trampolines (AArch64 already linked and ran; this aligns x86-64). The tests also
  call `add1_c` live from C on both targets. Demand JIT now refuses `export-c` with the canonical diagnostic,
  including the new `--jit-aln --call f` case when the export is unused. The IR verifier now recognizes the exact
  AArch64 bool slow path in linked images and in relocatable `--out-obj` files, where both halves of the `adrp`/`ldr`
  pair must name `rt_val_t`.
- **Thumbnails of progressive JPEG photos work inside the default 16 MiB.** The scaled decoder walks the file once, then
  moves all scans forward together one MCU row at a time, so a 12 or 48 megapixel photo needs one row of coefficients
  and gives the same pixels as libjpeg-turbo. At 1/8 the 48 megapixel test photo takes about half the instructions of
  libjpeg-turbo. Scans, repeated walks and failed attempts are charged by what they cost, so a hostile file stops early
  while ordinary photos stay far below the default work limit. The marker walk skips empty tables and metadata in bulk
  after the EXIF search limit, charges every byte and budgets the dispatch of each marker parsed individually.
  At 1/8, discarded AC scans skip fill bytes in bulk and charge extra for stuffed pairs and restart markers. The tile probe and
  tail validator also charge marker dispatch. Whole-plane fallback admission includes the scaled component planes
  and the coefficient row used during rendering.
- The compiler binary reserves 5.4% less `.bss` (357 KB). Runtime tables that only Windows and AlienOS builds read are
  now [packed at compile time](internals.md#init-prefix-and-static-quote-images) and rebuilt when one of those targets is
  selected. The objects it emits do not change.
- **Three real-Windows results now match what NTFS and Winsock actually do.** An exclusive create of an existing
  directory returns `-17` on Windows stock, as on Linux, where NTFS's access-denied answer used to become `-21`;
  with a trailing separator after an ordinary name it stays `-21`, as on Linux, while a root (including a long-form
  `\\?\` or `\\.\` drive root or a UNC share root) or a `.`/`..` tail still gives `-17`. Unlinking a file that the same process maps frees its name
  on current NTFS, because the runtime already asks for a POSIX delete, while Wine refuses with `-13` and changes
  nothing; the tests and guide now accept only those two whole answers on Windows and still require Linux to free
  the name. The native port-sharing control also uses a listener that set `SO_REUSEADDR` itself, since enhanced
  socket security won't share a plain listener's exact address with anyone. Alien listeners stay exclusive, and
  Wine alone may skip that takeover control.
- **ACR appends to streams on Windows:** an ACR program can now append through a link to a named pipe, a mailslot
  or NUL with a write-only `fd-open` or with `append-file`, and a disk append with truncation works for the first
  time. The dirty-I/O open used to refuse every handle that wasn't a disk file, because the append bit means
  `FILE_CREATE_PIPE_INSTANCE` on a pipe. It now asks for ordinary access, classifies the handle it got, reopens a
  disk file for kernel appends before it cuts anything, reserves the descriptor before it opens anything so a full
  table truncates nothing, asks for append access in an exclusive create itself, and records the access of the handle
  the descriptor keeps, so `fd-pwrite` on an append descriptor appends at the end of the file as it does on Linux. Plain and readable
  opens of a stream keep their old refusal on purpose, positional calls refuse a stream, and an append-only file
  behind a link in the last component keeps its `-13`, since the handle check that doesn't take a refused pipe
  in that case can't follow the link either. Device and namespace names themselves stay refused by the path policy.
- Temporary directories and new XAO caches use mode `0700` under setgid parents.
  Writable cache use repairs user-owned mode-`2700` caches by clearing the setgid bit.
  Diagnostics include a repair command when the directory's permissions need changing.
  Make verification runs uncached when its build cache path is unsafe.
  Make recipes no longer inherit `ALIEN_SCRIPT_CACHE` from the caller, and the hygiene gate rejects a second or
  target-specific definition of a cache macro. `make clean-cache` refuses an unmarked
  cache that `alien-run` created and asks the user to remove it manually; `alien-run` never writes the marker.
  The `make verify` wiring check again accepts only one set of cache macro bodies, the current one.
  It still reads the set before it in the Makefile of a base commit, so harnesses that already ran there do not look new.

- **C structs by value on outbound calls:** `extern-c` and `call-c-fn` now pass and return
  `c-struct` values on SysV x86-64, Win64 live via Wine, AArch64 Linux via qemu and Apple objects,
  and Wasm32. Alien code supplies caller-owned buffers; the backend copies each parameter before
  C can touch it, and the frontend does not size-check raw pointer or integer arguments, so the
  caller must pass a buffer of at least the struct's layout size. That covers Rect and Point
  shapes, mixed composites, register exhaustion, sret and spring-style animation calls without a
  hand-written C wrapper. Both AIR verifiers check the exact signature, and the cross-target
  suite runs the 19 shapes live on SysV, Wasm32 and AArch64 with a reentrant-GC check natively
  and in Wasm, full-field result comparisons, and canary guards around every narrow shape.
- **`AlienJniBridge.loadLibrary()` in a packed Android module:** The call failed when it came first in an app that has only
  the packed module, because it asked only for `libalien_touch_jni.so` and the module ships `libalientouch.so`. It now
  takes the second one when the first is absent. A library that is there (if it can be seen to be there) but does not
  load now throws its own error, also on first use, where the other library used to replace it without a word. When
  both are absent, the error names both. No app source changes are needed: pack and build the module again to get the
  new bridge.
- `alien-ir-verify` accepts the length of a packed vector minus one as a raw argument when the machine code of every
  caller passes a vector constructor's result and no store or call that the checks follow may write the vector's header
  or length word in between. Only calls of allowlisted runtime routines keep the proof. `num.sparse` verifies at x86-64
  `-O2` again.
- Fixed a memory leak in every exiting OS-thread actor. Each exit left about 4 KiB of resident memory and 32 KiB of
  address space behind, because the runtime took a new 32 KiB permanent slab for one 40-byte list node. That node now
  lives in the exiting thread's own context, short-lived actors no longer reserve a slab for small permanent
  allocations, and actor records are reused once no sender can still reach them. With a 64 KiB nursery, resident
  memory holds at 600 KiB from 2,500 to 100,000 actors. `send` gains two atomic operations, about 3 ns on an
  uncontended self-send.
- gRPC frame errors now carry one `grpc: ` prefix, where a compressed message without a supported
  `grpc-encoding` used to double it. Tests pin the exact text of each refusal, including errors from
  the decompressor.
- Fixed [ACR](acr.md) scheduler routes on which a ready actor could wait up to a full 20 ms time slice while another
  worker slept without a time limit. As its last step before every switch, a worker now publishes its private deque
  actors, whether or not a peer is idle, and wakes a sleeper. A full barrier on x86-64 and AArch64 keeps the store and the
  check for sleepers in order. Whether an actor becomes visible no longer depends on that check, which could miss a peer
  moving between a short nap and sleep, in either direction. A worker that takes its newest actor back from the public
  part of its deque now takes one, not up to eight that it would have to publish again. A path that puts an actor back
  wakes a sleeper for it.
- The ACR scheduler now also wakes a sleeping peer when a preempted actor, or one whose I/O wait completes before it
  parks, goes back to a queue while the worker has other work in its deque, inbox or `runnext` slot. Actors that thieves
  have already taken no longer count. A probe runs the shipped routines on x86-64 and AArch64, with one or two peers
  going idle at every step of 31 cases, and a check of the emitted code pins the memory barrier and the last look before
  each of the eight switches between actors.
- `ALIEN_CACHE_PORTABLE=1` lets the `alien-run` script cache, the macro expansion cache and the module cache key
  the configured tools by content alone, so a cache restored beside a fresh unpack of the same standalone binaries
  hits in full instead of missing every entry because they landed at a new path with new inodes. Setting the
  variable is the caller's statement that those tools do not invoke binaries or configs beside them, since no
  inspection of a tool's bytes can show that. Without it, every tool keeps the local identity the caches always
  used, its canonical path with the full kernel stamp, so identical launcher bytes in two directories and a folder
  replaced in place both derive fresh entries. The module cache follows that same split, local by default and content-keyed under `ALIEN_CACHE_PORTABLE=1`. A tool portable mode cannot read returns to that local identity,
  a cache restored from another user id has its owner sentinel repaired, and old entries are retired by a key
  version bump, so the first run after the change recompiles once.
- The AlienTouch UIKit host uses Typed Alien-S to compose VoiceOver traits and decide when a tapped container
  can inherit a child label. The UIKit leaf suite compares those decisions with the former host logic.
- `sh/run-parallel` and `sh/exec-timed-rss` now start programs from ACR on Windows when the path uses backslashes, as every
  path from `sh/abs-path` does there. They took such a path for a bare name and answered `command not found`, or raised
  `File I/O error` on a drive that has `/usr/bin/env`, such as drive `Z:` of Wine. Names of system programs such as `cmd.exe`
  work too. No function of `sh` looks for its POSIX tools on the current drive of Windows any more. So a planted
  `\usr\bin\env.exe` never runs, a CPU pin is ignored on every drive, and calls that need such a tool return `127` or `nil`.
  A new suite compares process starts on Linux and under Wine byte for byte: about a thousand awkward arguments, three
  streams of more than 190 KiB at once, exit codes, start failures, inheritance and children that run at the same time.
- Added a size check for stripped ML runtime artifacts that does not scan legacy sources.
  The gate rejects empty files and repeated path flags instead of silently replacing earlier inputs.
- The [Pure Alien ML runtime builder](../ext/ml/rt_aln/builder/runtime_build.aln) checks native ELF headers,
  the daemon's entry point and interpreter, the shared library's ABI, and both files' dynamic imports before publishing.
  Before stripping, it verifies in the unstripped .symtab that each `rt_dw_*` name resolves to the exact same code address
  as its paired `alien_ml_dw_*` name, failing with `alias address mismatch` when one is bound to the wrong target.
  It then strips .symtab and verifies the stripped DSO exports exactly 93 public .dynsym names.
  `--verify --daemon PATH --lib PATH` runs the check without loading either file. On the stripped library `--verify`
  checks the exact 93 `.dynsym` exports, while the build additionally checks the 11 pre-strip `.symtab` aliases before stripping.
  `--build REPO_ROOT OUT_DIR` replaces
  `OUT_DIR/current` in one rename only if both builds used the same source bytes. Individual builds keep their existing output paths.

- **Rescue open for AlienDB Mobile:** a database that no longer opens because a power cut took the end of a log can now be
  opened for reading, so that an app can copy its rows into a new one. The app must ask for it with the new open-verify
  option `rescue`, on Android, iOS, the Web and in C. It shows the state before the first lost write, and `stats()` tells
  which log numbers are missing. It never changes the damaged files. Its sync state cannot be used: join the group again
  with a new database. Sealed databases can be rescued on the Web and in C, not yet from Kotlin and Swift. On the Web,
  every open of a sealed database now also refuses a newer log with a frame that its manifest does not name, as native apps
  and plain databases do. Before, it silently showed an older state when the newest manifest was damaged and such a log
  held rows. See
  [the recipe](db-mobile.md#30-my-database-does-not-open).
- **A sealed AlienDB Mobile database opens again after a power cut in the middle of an open:** when the power failed while a
  native app was creating a new log, a log with a damaged header could stay behind, and then every later open of a sealed
  database failed, mostly with `database-corrupt`. Such a log holds no data yet, and the open now treats it as empty. An
  affected database opens again after the update and shows every flushed row.
  - Only a log that is no longer than its header (100 bytes) and whose header is cut short or fails its checksum counts as
    empty. A longer log with a damaged header is still refused, and so is a whole header that belongs to another log or
    database, or has another version, role or cipher suite.
- **AlienDB Mobile sync after a power loss:** with `normal` durability (the Web default), a crash could lose a write that
  another device had already received, and the next write could then get the same version. Two different writes shared one
  version, and a merge could show a row that nobody had written. Every open now marks its writes with a random id of its
  own, so an updated device can no longer cause this. Update the app on every device of a sync group: a device that still
  runs the old version can still cause it by a crash of its own. Message and file formats are unchanged, so both versions
  sync with each other. The update does not repair what happened before it: rows already mixed stay as they are, and two
  writes that already share a version can still mix when they first meet in a sync. Writing the whole row again
  afterwards, on a device that shows it, repairs it everywhere.
- **AlienDB Mobile keeps a database readable after a crash and a later power cut:** when the app was killed with writes that
  were not flushed yet, was opened again, and the power failed soon after, the database could no longer be opened
  (`database-corrupt`). The open called the recovered writes durable without flushing them. It could also overwrite the last
  flushed manifest while the newer one was not flushed, which put `full` durability at risk too. With `normal` and `full`
  durability, every open that writes now first flushes what it builds on, also what an older version of the app left
  unflushed. The added old-file flushes are one for each such open, and one more for each older log since the last
  checkpoint; `none` still flushes nothing. Update the app: a database that still opens needs nothing else after an open for
  writing has succeeded once.
  - If such a flush fails, retry with writable optional where needed, and copy readable rows before rebooting or deleting
    anything. In a native app the first open fails with `persist-failed` (-7) even when writable is optional, and the next
    open with writable optional reads the rows. On the Web the first open with writable optional already reads them. A power
    cut can still lose rows that are readable now. A restart can clear eligible native quarantine; it cannot recover bytes
    that did not survive. On the Web the database stays read-only, so continue in a new one.
  - The order is now right on Android, iOS and the Web. Only Android can promise that flushed data survives a power cut, and
    only on ext4 and f2fs with the mount options that the
    [storage design](designs/db/alien-db-mobile-storage-design.md#4-durability-classes-and-platform-premises) lists. On
    other Android file systems, on iOS and on the Web a flush protects against the end of the app, and what a power cut
    leaves is up to the system.
  - A database that no longer opens is not repaired. Keep a copy of all its files, and of the keys if it is sealed. Restore a
    backup or sync into a new database, and check that nothing is missing before you delete the damaged one: the last local
    changes may exist nowhere else, also when sync is set up.
- **512-bit SIMD in Typed Alien-S:** x86-64 ELF leaves can use `f32x16`, `f64x8` and 512-bit integer vectors with
  `--allow-fp-simd`: loads and stores with tail masks, FMA, `f32`, `f64` and `i32` arithmetic, bitwise operations,
  reductions, and the VNNI byte dot product. `(cpu-has-avx512)` and `(cpu-has-avx512-vnni)` pick a kernel at run time, and
  `ALIEN_NO_AVX512=1` forces the fallback. The compiler and `alien-ir-verify` each reject an AVX-512 instruction or call
  that no CPU check covers, also across modules, and `(attrs isr)` leaves cannot use the types.
  `als_v512_simd_test.aln` compares every operation and two `ext/ml` kernel tiles with scalar C, and the verifier
  self-test gains 85 AVX-512 cases. See [the guide](alien-s.md#x86-64-v512-simd-avx-512-vnni-and-bf16).
- **256-bit SIMD and half precision in Typed Alien-S:** x86-64 ELF leaves can now use AVX2, FMA3 and F16C through
  `f32x8`, `f64x4`, `i32x8`, `i64x4`, `i16x16` and `i8x32` locals and 77 `v256-*` operators named after the
  `_mm256_*` intrinsics. AVX2 code must sit under `(if (cpu-has-avx2-fma) ...)` or in an `(attrs avx2-fma)` leaf, so one
  binary carries the AVX2 and scalar paths; `(cpu-features-init! off)` probes the CPU at startup and keeps
  `ALIEN_NO_AVX2=1` working. The compiler places `vzeroupper` and spills full 32-byte vectors, and `alien-ir-verify`
  proves the guards, the flag word, the clean upper halves and that no live vector loses its upper half again from the
  final instructions. A module may hold leaves of both widths: a leaf without wide vectors picks one with `(cpu-has-avx512)`
  and `(cpu-has-avx2-fma)`. `f16` and `bf16` convert to and from `f32` as vectors on x86-64 and as scalars on every target, with
  round to nearest even. All 2^32 `f32` inputs give the same bits as `vcvtps2ph` and as the C `bf16` reference.
  See [Typed Alien-S](alien-s.md#freestanding-bare-metal-targets--direct-lean-4-extraction).
- **Vector and scalar spill slots on one loop edge:** a loop that carried a 128-bit vector and a scalar across a call could
  overwrite one with the other when both moved between the same stack slots, at every optimization level. Edge copies now
  treat the 8-byte and 16-byte views of a slot as one location.
- **Return-SROA no longer depends on unrelated code, and `-O2` programs shrink:** A caller without a loop could ask
  for 256 or 64 clones depending on how many instructions earlier callers had already cloned, so five lines added to
  `lib/crypto.aln` cost `ml.tp4_awq_engine/parse-cfg` its `sjson/decode` clone. The cap now follows the build
  profile alone (64 for every `--lib` build, with or without an `export-c`), and a module over its budget spends it in
  the order of source names, and clones of one function in the order of their code and metadata. Private originals that
  nothing uses after their callers move to the clone leave the binary. `alien` shrinks by 2.6%, `.text` of the DW
  benchmark by 2.1% and of the OS network benchmark by 1.6%.
- **Closure forwarders are inlined outside the thin-inline budget:** `-O2` splices a wrapper that only hands its
  arguments to one other function at the calls that pass it a closure created in the caller, before other
  forwarders. A closure's opt-note no longer changes when unrelated code uses that budget up. A call qualifies when the
  caller proves every argument check of the wrapper and at most 3 constants, repeated arguments or returned values stay
  beside the call (none at `-Os`). One caller may keep at most 12 of them, so code growth stays bounded. All other calls
  spend the budget as before.
- Moved six ML benchmark scorecards into result subdirectories and updated their readers and documentation links.
  The scorecards retain their original bytes.
- Typed Alien-S can export immutable dispatch tables with verified symbol-address relocations on ELF64,
  Mach-O64 and COFF. Native leaves can borrow checked read-only slices from raw addresses and return
  C aggregates over 16 bytes on SysV AMD64 and AAPCS64. The linked C tests exercise the last word of
  an 8 MiB zero-fill buffer and compare all bytes of 24-, 32- and 48-byte results.

- **Breaking (distributed AQL):** shards started through `daq/dist-aql-node-main` refuse a cluster base that is a symlink,
  another user's, or gives group or others write access, and an `mtls.cfg` that group or others can access or whose
  certificate and seed do not match. Before an upgrade run `chmod 0700 <base>` and `chmod 0600 <base>/mtls.cfg`
  ([rules](db.md#distributed-aql-over-live-alnr-shards-dbacr_dist_aql_alnr)). Two launches that worked before now fail,
  for plaintext clusters too:
  - A cluster whose base is missing fails under umask `002`, because the launcher creates the base with group write
    access. It still works under `022` and `077`. Create the base first with `mkdir -m 700 <base>`.
  - A base path with a `.` or `..` segment, such as `./dotcl`, is refused. Use `dotcl` or an absolute path.
- The compiler expands its own macros 1.39x faster (3.59 s to 2.58 s), because the direct evaluator's step cap now
  grows with the number of forms. The compiler had outgrown the fixed cap, so it threw that work away and repeated it
  in the sandbox JIT, which had turned the dense AIR-L parity suite red. The `par-let` nursery checks read the
  surviving bytes of the scratch heap, whose collections no longer count as the caller's, and the Win64 `fd-open`
  check runs the disassembled flag translation on every access mode and flag set.
- Stock Win64 executables can start actor threads through the Win32 PAL. The runtime joins completed
  threads and closes their handles before reclaiming their thread contexts.
- **Runtime / GC (`rt_b_unwind_protect` MV-lane clamping across x86-64, AArch64, and Wasm32):** Clamp unused
  multi-value return lanes (`k >= mv_count`) to `nil` before saving them into counted GC root slots on
  `unwind-protect` across x86-64, AArch64, and Wasm32 (preventing stale unboxed register values in native
  `return-val` lanes or Wasm multi-value scratch lanes from being scanned as heap pointers during cleanup GC),
  enforce the clamp in `alien-ir-verify` with per-lane clobber tracking, and add `x64`, `a64`, and `wasm32`
  64K-GC regressions plus `--a64-mv-gc` fuzz coverage.

- **Typed Alien-S leaves speak more of the C ABI:** a leaf or an `extern-leaf` can take and return `i32` and `u32` and
  can return `void`, on x86-64 (Linux and Windows), AArch64 (Linux and Apple) and Wasm32. On Wasm32, `extern-leaf` takes
  `:module "name"` for host imports, and `(static-addr buf)` gives the host a buffer's address. `alien-ir-verify` now
  rejects code that depends on the undefined upper half of a 32-bit C value, or that passes one to a call. In a module
  with such types, `(x64-rdflags)` must follow a flag-setting instruction, as `pushfq` copies every flag. A new list,
  `--allow-wasm-import`, names the host functions a module may use. An exported leaf may take a public `alien_ml_NAME`
  or `rt_dw_NAME` through `link-name`, while every other `alien_` and `rt_` name stays reserved. That now holds for the
  final name: `--sym-prefix r` no longer turns a leaf `t_gc_run` into `rt_gc_run`, and `link-name` refuses a leading
  `_`. On x86-64 a wrong `extern-leaf` type no longer depends on a relocation that LLD 18 ignores to fail the link,
  which costs 7 bytes in a leaf that calls one import. See the
  [guide](alien-s.md#multi-leaf-modules-struct-layout-and-call-leaf).

- Typed Alien-S adds opt-in `v128` multiply-add, signed and unsigned byte dot products, horizontal
  reductions, widening, and packed BF16 and FP16 conversions on x86-64, AArch64, and Wasm32.
  AArch64 uses baseline NEON by default and emits `SDOT` and `UDOT` with `--a64-dotprod`.
  x86-64 and Wasm32 use packed SIMD for dot products, widening, and widening conversions.

- Typed Alien-S `v128` gains integer lane arithmetic, comparisons, min/max, immediate shifts, `i32x4`/`f32x4`
  conversions, an int8 matrix product, a pairwise int8 dot product, and `prefetch-read` on x86-64, AArch64, and Wasm32.
  `--a64-i8mm` selects `SMMLA`, and `--wasm-relaxed-simd` permits the Wasm relaxed dot products.
  The pairwise dot takes 4 AArch64 instructions per 16 bytes, where `v128-sdot-i8->i32` takes 6.
- Typed Alien-S `-O2` now inlines small private helpers and hoists checks out of loops with a look-ahead test such as
  `(<= (+ i 8) n)`. A 1,024-element `v128` FP32 dot runs 2.2x fewer AArch64 instructions (3,730 to 1,712).
- On x86-64, vector reductions, lane operations, and `v.sdot` now save borrowed XMM registers in the frame. `--verify-ir`
  therefore accepts them in a function whose calls pass arguments on the stack. Inlining on x86-64 skips a caller that
  would still make a call. An unguarded call to an `(attrs avx2-fma)` or `(attrs avx512)` leaf is refused before it can
  be inlined.
- `--verify-ir` accepts vector loads and stores through a `field-slice` (16, 32 or 64 bytes), and still rejects one that
  leaves the field by a byte or writes a read-only object. It used to know only the element's width, so such loops failed
  in the function itself, and since the change above also when `-O2` inlined the helper that had them. Read-only loops
  over struct arrays now keep the bounds checks that the verifier needs, instead of failing at `-O2`.
- **Windows ACR reads across many sockets:** A new parity suite,
  [`win64_multi_socket_parity_test.aln`](../tests/multi_target/win64_parity_core/win64_multi_socket_parity_test.aln), checks one
  actor that holds up to 80 sockets while data and stream ends arrive on those it is not waiting on. Reads that timed out
  in such programs under Wine 11.22 came from a Wine defect that loses the event for an `accept`, not from the runtime.
- **Standalone `export-c` and `ffi-callback` stack-range thread-context check (`--out-obj`):** `rt_lib_enter` now
  matches `rsp`/`sp` against each thread's fixed startup stack bounds (`[TC[73808] - 64 KiB, top)`, rejecting limits
  below `64 KiB`) instead of the mutable `TC[504]` stack guard, which is zeroed during error unwinds and switched inside
  `xa-jit-sandbox`, preventing standalone library callbacks from entering a freed stack or refusing valid calls during
  unwind/sandbox execution. Each thread stores its fixed startup lower bound before publishing its anchor so concurrent
  callers never observe an incomplete entry or run with the wrong context. The check compares `sp` with a stack range
  recorded when the thread starts, not the thread itself. The limit of `main`'s range can be an estimate (on x86-64
  Linux and Android it is 6 MiB + 64 KiB below `main`'s saved startup stack pointer). A foreign thread whose stack lies
  in a recorded range is accepted; one outside every recorded range is refused (returning the export's `:on-error`
  value, or 0 for callbacks). An exact thread-owner check is a separate follow-up.
- Conv1d, Whisper, omni and omni talker CUDA verbs now run from Typed Alien-S call frames, which
  removed 160 net C lines while C keeps driver calls, handles, allocation and capture recording.
  A fake-driver test pins every device kernel, exact parameter bytes, errors, capture handles and
  cleanup against the parent trace. The two tiny conv1d verbs stay direct in C, because a leaf
  frame cost more than the C parameter loop it would replace.
- Fixed CUDA sampling scratch that two unordered streams could share or free too early, on forked auxiliary streams,
  streams adopted through DLPack and replayed graphs. Each request now records one CUDA event after its launches, and
  scratch changes hands or is freed only in the order that the event gives.
  `SAMPLE_ARGMAX` and `SAMPLE_TOPK_TOPP` now refuse `CU_STREAM_PER_THREAD`.
- CUDA sampling, SwiGLU and FP4 quantize verbs lay out their kernel, grid and parameter cells in Typed Alien-S leaves.
  Driver calls, replies, `errno` and floating-point exception flags match the replaced C on a fake driver. Accepted
  argmax, top-k and top-p requests take 12% to 35% less host time on one stream and 3% to 6% less on 18 streams with
  `gcc -O2` (6% to 23% and 1% to 2% with `clang -O2`). Accepted FP4 requests take 23% to 34% less with either.
- Added Typed Alien-S Wave S3-8a across the compiler, ELF64 and Mach-O64 emitters, independent MIR and
  staged-ELF64 verifier (`tools/ir_verify/xa_irv_fs_array.aln`), Lean 4 extractor, and CLI: fixed-length
  struct array fields `(array T N)`, `:align` overrides, compile-time layout queries (`sizeof`, `alignof`,
  `offsetof`, `countof`, `elem-sizeof`), bounds-checked `field-at`/`field-at-put!`, `field-slice`, typed
  `(ptr S [mut])` parameters and fields with SHA-256 `xa_leafsig_*`/`xa_dsig_*` companions, read-only
  relocated pointer tables `(const-ptr-table ...)`, externally defined objects `(extern-object ...)` /
  `(link-addr ...)` / `(link-range ...)` gated by `--allow-extern-object`, and `:borrowed` slice enforcement
  with byte-identical output for existing programs. The verifier follows one written abstract domain
  (`docs/designs/compiler/alien-s-struct-array-verifier-domain.md`) through calls, spills, loops, and 64-bit wraparound,
  and is fuzzed with `alien-ir-verify --fs-array-fuzz`. It lets no struct pointer, slice, or object address reach a system
  register, an I/O port, the kernel, or firmware, and treats what a system register returns as a possible address.
  A bare `--allow-extern-leaf sym` no longer inherits `:borrowed` from the source, and `sym:bM` grants it without argument
  counts. A leaf may use the module's statics before and after it calls an `extern-leaf`. Windows x64 objects accept the new struct layouts and constant queries. Every other new form is rejected there by
  the compiler and the verifier. The verifiers no longer accept an AArch64 `adr-lbl` that writes the stack pointer.
- AlienDB Mobile sync reuses push validation, skips redundant row joins and digests, and tracks packed
  timestamps until the single clock update per message. Regression tests cover merge ties, clock limits,
  and acknowledgement order.
- AlienDB Mobile's native conformance tests now attach the mock engine's pthreads through hosted Alien
  callbacks. The integration tests link directly to the engine entry points, removing 74 lines of C test shims.
- Win64 ACR supports positional ring writes on dirty-I/O workers, with optional file flushing and
  no change to the descriptor's sequential cursor.

- **Dual-arch P1-B Batch-2E 43-Cell Core RecSys & 16-Bit SeqOps certification vs official PyTorch cu128 wheel `2.11.0+cu128`:**
  Replaced provisional `bench/ml/results/results_h100_recsys.json` in place and published the dual-arch A100-80GB
  companion `bench/ml/results/results_a100_recsys_pure_aln.json` (leaving historical `results_a100_recsys.json`
  untouched for `ml-recsys-{1..4}` SVG charts) from one uniform committed harness revision and `-O2` binaries across
  10 interleaved `PLAN_RUN` cells (`bench_gpu_recsys_inproc.aln`; all 10 cells incl. sparse-row DLRM train vs all 6
  PyTorch arms incl. `compile_cudagraph`) and 33 fused RecSys/SeqOps cells (`bench_a100_recsys_inproc.aln`, Hopper
  `sm_90a` WGMMA dispatch on H100 alongside cuBLASLt GEMMs; DCN-V2 f32 train parameter grads only; Sparse MoE
  includes `torch._grouped_mm`) using `allow_tf32=False`, fresh empty per-run Inductor/Triton caches, 6
  counterbalanced alternating interleaved rounds/shard, zero missing arms, zero-recompile assertion, independent
  reducer recomputation of medians/CIs/verdicts from raw trials (paired-block 2000-resample bootstrap 95% CIs), full
  106-tensor fused parity on all 6 rounds (`5e-2` tol on MMoE train + `dlrm_b4096_train_bf16`; unscaled FP16
  subnormal `dlrm_b4096_train_f16` records `rel_l2=0.1817` on `d_emb` and cell `max_abs=8.875e-5`) + 100% timed
  PyTorch arm vs eager parity, Gate S (`58/58` PASS on CUDA `12.8.93` & `13.0.88`), and Gate M (`bench_m45_san_inproc`
  `4/4 0/0/0/0` on both GPUs; ungraphed 33-cell `memcheck`/`initcheck`/`synccheck` `0/0/0` on A100 with `racecheck`
  480s timeout; H100 ungraphed 33-cell `memcheck` `0`, `initcheck` 180s timeout, `racecheck` not run, `synccheck`
  aborted early in DLRM infer with 16,096 errors; kept log shows the last 2 of 100 printed errors, both in
  `libcublasLt.so.12`, others not recorded): H100 `35/43 WIN (81.4%)`,
  `7` ties, `1` Active WIP (`dcnv2_b4096_d512_l4_train_f32` `0.9903x`), `1.1855x` published / `1.1957x` all-arms
  best-round (Interleaved `9/10` `1.2070x`, Fused `26/33` `1.1790x`, min unpaired WIN margin `0.9965x` on
  `dlrm_b32_infer_int8`); A100-80GB `38/43 WIN (88.4%)`, `5` ties, `0` Active WIP, `1.2947x` published / `1.2998x`
  all-arms best-round (Interleaved `10/10` `1.3737x`, Fused `28/33` `1.2717x`, within-capture min unpaired WIN
  `1.0200x`, observed `1410 MHz` on all 4 fused shards; cross-capture 31-cell geomeans H100 `1.143x->1.146x`,
  A100 `1.203x->1.215x`).
- The compiler no longer crashes with `Expected integer` when a BigInt shift count or raw f32 constant reaches
  the x86-64 scaled-offset fold, the `-O2` equality bitmask fold, the Wasm32 leaf multiply fold, the AArch64
  f32 quieting scan, or the `-O2` i32 loop vectorizer, where a 32-bit vector loop shifting by 2^62 + 4 crashed
  every target. Each scan now checks the fixnum range first and declines its optimization or leaves the constant
  unknown, a direct f32 bitcast keeps its exact low 32 bits, and the verifier reports a BigInt external-call
  arg count instead of crashing on it. Ordinary immediates keep the code they had before, and the regression
  suite now compiles AArch64 with `--verify-ir` even when qemu is absent.

- **Touch hot reload no longer restarts effect ids at 1.** `State` survives a reload and can hold the id of an earlier
  timer or request, so a new one could take that id and the app could match its answer to the wrong call. Ids now run
  on, and answers from before the reload are still dropped.
- **Apple `ld-prime` works with `--opt-notes` again ([#57](https://github.com/alienlang/alien/issues/57)):**
  The probe validates the linker's `-Xlinker -v` banner and exit-1 no-objects message, because `ld-prime`
  prints an Apple banner before exiting 1 with `ld: no object files specified` when it gets no inputs.
  Exit 0 keeps its original rule exactly. At exit 1, one stream must carry a one-space or two-space
  `ld64`, `dyld` or `ld` banner before that exact line. Other `ld:` lines may only be warnings, and only
  empty lines, warnings and the usual exit-code-1 trailer may follow the diagnostic or appear on the
  other stream. Foreign linker names stay refused outside search-path tab lines. Paths containing
  foreign linker names such as `mold` or `LLD` at exit 0 remain refused as on `main`, which is
  pre-existing behavior outside issue #57.
- **The on-screen keyboard stays open on Android:** In apps that handle window insets, tapping a text field opened the
  keyboard and closed it again about 30 ms later, so nobody could type without a hardware keyboard. The host rebuilt
  every view when the keyboard changed the insets, and that destroyed the focused field. Now only a new display scale or
  font size rebuilds. Turning the device also keeps the field and its text. iOS was not affected. Rebuild the app, with
  no change to its code.
- **RecSys E2E step from a prepared command list:** An Alien-S leaf now lists the driver commands of a step once, and C only
  submits them for every device: 0.63x to 0.88x of the CPU time to submit the commands, 0.77x to 0.98x for a whole FP8 step,
  on a driver that does nothing. Checkpoint
  tensors, the seeded start and the state checks moved to Alien, and the quick self test keeps one pass over each part. A new
  test compares driver calls, kernels and their modules, errors and checkpoints with the earlier C code, also with each driver
  call refused once.
- The Linux audio real-time tests now keep 44 C lines instead of 124. The interposer driver makes 18 of its 32
  negative calls directly from Alien, and C keeps the 14 whose symbol the fortified headers or the compiler choose.
  The forwarding check now runs all 32 calls outside a callback and compares each result. Reads take 4 bytes of
  `/dev/zero` into a poisoned buffer and check both the count and the bytes, so a stub that never reads fails.
  Struct offsets live in one Alien table, which the suite renders as about 120 lines of C and checks against the
  real headers under GCC and Clang. That unit also holds the callback that allocates on purpose. Without a checker
  the run with that callback has to finish 4 periods with no errors, and four planted faults have to break it.

- AlienDB Mobile now uses verified Typed Alien-S to admit bounded reads, publish their sizes, and route
  manifest and edition records to their codecs. The POSIX adapter still issues the reads and owns the
  descriptors. Differential tests compare 10,304 cases with the prior C decisions and catch 21 planted
  faults across the leaves and adapter.
- The Touch layout engine no longer imports the wire codec, and the Touch primitives no longer import the macro library,
  so the browser fuzz suite loads 253 modules instead of 255. The byte-string checks moved to `touch.proto_ids`;
  behavior is unchanged.

- The mobile media C boundary moves allocation records, lifecycle effects and diagnostics into Typed Alien-S.
  The C wrapper shrinks from 321 to 308 lines, with 13,654 parity cases and 26 detected mutants.

- The CLAP adapter uses Typed Alien-S for event scheduling, note-off drain, and batch transitions.
- **AlienKey file permissions:** `tools/alienkey.aln` now refuses a store that belongs to another user, a slot that group
  or others can access, and a directory or anchor that they can write. Run `chmod 700` on the directory and `chmod 600`
  on its files to open such a store again. New files are created exclusively, checked for mode `0600` before any data goes
  in, and synced before and after the rename. `init` and `restore` with `--force` remove the old slot, which used to stay,
  and without it they refuse a slot that has no anchor. On Windows, where files can't be kept private this way, every
  command that uses a store is refused before it reads a password. The same happens when the current directory can't be read.
  An `import` with an even number of rows used to overwrite the live slot, so a crash before the anchor was written lost the
  store. Now no change writes to the live slot. `backup` and `restore` refuse a backup file inside the store directory. See
  [Store File Permissions](os/os-vault.md#store-file-permissions-toolsalienkeyaln).

- Windows x64 ACR now supports `fd-fallocate-keep-size` on writable files for WAL preallocation.

- Moved 33 benchmark files from `bench/ml/` into its `h100/`, `a100/` and `standalone/` folders. Seven
  standalone files changed only the paths in their usage text and commands, and the rest did not change a byte. The H100 certs and collectors now find each source by its recorded name, scan `bench/ml/` and
  every direct subfolder, hash the file on disk, and fail when it is missing, misplaced, linked or has a second copy. New tests
  put a source in each of these states to prove it.
- Moved five more benchmark files from `bench/ml/` into its `a100/`, `multi_gpu/` and `standalone/` folders. Two
  changed only the paths in their header comments, and the three that result files pin by hash did not change a
  byte. The other 24 scripts reviewed with them stay, because their own code, a script they import from, or a
  recorded hash check still expects them in `bench/ml/`. The RecSys merge script writes the new paths into its
  reproduce commands, and a test checks that every `bench/ml/` file those commands name exists.

- **Cryptography leaf audit:** The AArch64 AES-GCM leaves, the short-message x86-64 AES-GCM leaves and the x86-64
  AES-256-GCM-SIV leaf may now branch on a tag verdict only in reviewed encodings, which the audit pins by SHA-256.
  The post-quantum NTT and multiplication leaves got a named range-gate policy instead. When secret lanes reach
  their builtins, `--ct-check` prints range notes for x86-64 only, and it doesn't check that the lanes stay within
  those bounds. The C-ABI object test requires every AEAD leaf that each object must define by name, so a missing
  leaf can't pass by omission. `--open-paths` walks each path of the x86-64 AES-256-GCM-SIV open leaf and checks
  the tag decision, the writes and the wipe on a mismatch. Four x86-64 AEAD leaves remain unpinned, so this isn't
  yet a check of every leaf.
- **X25519 ladder:** All 255 ladder steps and the final swap now run in one leaf on x86-64 and on AArch64, where the
  portable loop stays as the fallback and each result keeps the same bits. The tests start the ladder from states that
  reach its rare second corrections, which random points practically never do, and they cover the inputs from `p` up
  and the low-order points. The AArch64 leaf was run in an emulator and only compiled for Apple targets, so there's
  no timing claim for it yet.
- **SecretSlot ownership in TLS and Noise:** Each step of a handshake or a key update, and a Noise transport, now
  takes the `SecretSlot`s it needs as a set or not at all, and short-lived slots are wiped however a call ends.
  Whoever owns a TLS connection also wipes its keys and closes its socket when a call raises, and the split reader can ask its writer
  to send the fatal alert that bad framing calls for. The new tests meet each entry point with every number of free
  slots below its need, along with live connections whose handshake or key update finds the table full.
- **Secret codecs:** TOTP secrets and recovery keys now share one Base32 module, and the checked PEM code gained
  private-key entry points. The decoder works on the block in a bounded window, although that window can still read
  up to 8 bytes past the END line or the size limit. Both codecs say plainly what they treat as public, such as a
  text's length and its final verdict. For Base32, the static checks read compiler dumps of instrumented copies of
  selected code, covering the codec and parts of the code that joins it to its callers, for x86-64 and AArch64 at
  `-O1` and `-O2`. That still isn't a guarantee about timing.
- **Mach-O disassembly in the C-ABI test:** The test prefers `llvm-objdump` for AArch64 Mach-O objects when it's
  installed with AArch64 support. Without it, an AArch64-capable GNU objdump can still be picked, and the Mach-O
  step then stops with an error asking for `llvm-objdump` instead of reading the object. When the tool runs, the
  test indexes the disassembly once and walks the entry guards and fast paths only, following calls, conditional
  branches, resolved hex targets and fall-through into inner labels. The slow blocks after a valid guard aren't
  walked. Negative self-tests cover each term the audit forbids, so dropping any one term fails the test.
- Touch browser exports now share verified Typed Alien-S turn, buffer, animation handle, and AOT metadata checks.
  The Wasm engines grew 1.5% to 1.8% gzipped, and a small full turn took about 3% longer.

- **Touch browser bridge:** Turn admission, output records, buffer planning, lazy memory regions and sticky headers of the Wasm bridge are now Typed Alien-S in `ext/touch/web/am_wasm_exports_s.als`, and the AOT core exports its runtime calls directly instead of through 22 C wrappers. The exports are unchanged, and sticky-header lookups run 2.4x to 11x faster.

- Retired `tests/audio_rt/periodic_probe.c` (-26 C LOC) and the unused C function it wrapped. The periodic audio probe
  callbacks are now verified Typed Alien-S (`tests/audio_rt/periodic_probe_s.als`, no undefined symbols on x86-64 or
  AArch64). The probe checks the exact peak bits and output hash of the Linux runner, including runs where an early
  period or channel holds the peak or a NaN and everything after it is silent, runs whose largest sample is negative
  or -Inf, and runs with two different NaN words, where the last one is the peak and both are hashed. The expected hash
  is computed in the driver without the production hash. Twelve planted faults fail as expected, five of them in the C
  wrapper. The hosted `fp-env-enter!`/`fp-env-leave!` forms match `ext/audio_rt/adsp_oracle_x64.h` when run on x86-64
  from 7 MXCSR states, including products that have to round, and four planted faults fail there. On AArch64 only the
  emitted MIR constants and register operations are checked against `ext/audio_rt/adsp_fp_a64.h`; nothing runs there.
- The freestanding access leaves in `examples/alien_os/embedded/freestanding/t0_leaves.als` have corrected class checks.
  `t0_hwm_next` accepts classes 0 to 4 and raises the foreign high-water mark only for foreign objects of class 2 or
  higher. The visibility and filesystem leaves refuse a class ceiling of 4, and also reject negative classes and zero
  type or operation bits. The live test makes 63,504 comparisons with `os-acc-hwm-next` in `lib/os/access.aln` (42,336
  same-domain and 21,168 cross-domain) and 22,235 leaf guard and table checks (144 chain, 1,440 visibility, 9,600
  filesystem, 1,584 argument sweeps, 6,642 identity cases, 13 pinned, 2,368 bit flips, 378 mask bits, 65 probe and 1
  result). The sweeps set each argument of an accepted call to every value from -5 to 16, and the identity cases try all
  boot, owner and space pairs from 0 to 8. The test also changes each of the 33 comparisons in the leaves in turn: every
  other operator, always true, always false, a limit one higher or lower, both sides cut to 32 bits, and both sides
  modulo 3 or modulo 5. An equality with a nonzero side also becomes nonzero or positive, the three identity tests also
  become a check of the sum of both sides, and mask tests get looser forms. Of 462 changes 437 fail as expected, and the
  other 25 are listed because they compute the same function.

- `-Os` and compact Wasm32 no longer box a wide `u64` on every `u8-vec-set-u64` or `strbuf-push-u64!`
  call. The size-compact lowering still makes one direct runtime call per site instead of inlining the
  store, but that call now takes the raw 64-bit word, so a decoder's match copies allocate nothing per
  iteration, just as they do at `-O1` and `-O2`. Standalone Zstandard decoders also got smaller on
  AArch64 and compact Wasm32, and stayed the same size on x86-64. The compiler also gained an
  AArch64 `-Os` MIR dump entry, which the independent verifier accepts, so a test can now audit
  size-compact AArch64 lowering directly. The verifier's own source mode still checks `-O1` and
  `-O2`, and the new dump has no target-bound variant yet. The verifier also proves the raw
  stores' leading lanes and append width on direct calls and tail transfers, with a single pass,
  without outer fixpoint iteration, that demotes a direct select of a raw word. Each anchored
  select scans its block, and `csneg` checks a named first input with a raw second, and the reverse. It also
  forbids `adr-lbl` and `adr-lbl-add` of both routines on AArch64, since the compiler only calls
  them directly. The guard doesn't claim more than that: an anchored copy of a selected raw word, a select behind another select, a
  control-flow join, a GC spill or reload, and a raw word kept in x19..x22 across a call aren't
  covered, because chasing those hypothetical second faults rejected real library modules.
- The MoE dry-run tests prefer `TMPDIR` for private cache fixtures when the compiler accepts its ancestry
  and check that `ALIEN_SCRIPT_NO_CACHE=1` suppresses module cache writes.

- The Win64 ACR socket parity test checks that an idle TCP accept uses its timeout and a UDP receive
  stays parked until cancellation. The native control stream tolerates longer phases, and invalid
  Wine, linker or import library overrides fail explicitly.

- **Capability summaries:** A function's summary now includes the effects of calls that only a type names, taken from
  what each call instantiates, including a callable handed to `xa-try`. Its callers must declare them, its type as a
  value carries them, and object files record them. Merging dynamic-call facts no longer depends on the order closures
  appear in. Unused effect-carrying parameters, strings and quoted data add nothing, and propagation is linear in any
  source order. A function that calls a constructor, updater or effect-polymorphic helper that only stores or returns
  closures still declares the effect, but its callers need not. A function that builds a closure whose effect only a
  type names counts as performing it. Unused private functions are checked against the same summaries, except under
  `--no-typecheck` and for functions dropped beside an `(export ...)` list. Across separately compiled units, whatever
  takes an effectful value, a builder or a constructor included, counts at its declared effect.

- Compiling the AlienDB Mobile `core` profile for native targets needs about 3% less compiler allocation, which keeps its
  peak memory at about 640 MB instead of 780 MB. Large functions with integer arguments existed twice, once with checks
  and once without, although only one copy was called. Nothing changes for apps, and the x86-64 objects are slightly smaller.
- The Apple AUv3 wrapper's allocation plan, buffer marshalling, event-node headers, and timestamp
  conversion moved into a verified Typed Alien-S leaf (`adsp_auv3.m`: 221 to 205 lines, with the new
  layout assertions included). Objective-C keeps the SDK objects, blocks, gate span, input pull, and
  the `AURenderEvent` union walk, because Alien-S has no indirect block calls and shouldn't guess the
  SDK's flexible MIDI layout. Callers compiling `adsp_auv3.m` must generate the leaf header and link
  the leaf object. The differential suite checks 12,858 cases against the former C logic over the real
  portable structs, kills 13 planted faults, and audits hidden, undefined-free ELF and Mach-O objects.

- `make test-os-wasm` passes on Node 22 again. Its check that every timed arm has its own function code read V8's call
  feedback with `%GetFeedback`, which Node 22 lacks, and then failed with a bare file error. It now reads the same
  slots from `%DebugPrint` there, and a failed engine run reports the engine's own error.
- `test_os_wasm.aln` and `run_os_bpk_bench_wasm_test.aln`, both in `make test-os-wasm`, now run the Node that `NODE_BIN`
  names by absolute path, else the first one on `PATH`. Both ignored `NODE_BIN`. The first also got the bare name `node`
  instead of a path when a shell function of that name was exported and `/bin/sh` is Bash, and the second preferred
  `/usr/bin/node` to `PATH`. A `NODE_BIN` that is not an executable at an absolute path is now an error in both.
- `make test-os-desktop` no longer fails on a busy host while it builds the Pages bundle a second time. That build takes
  about 40 s on an idle host and had 120 s; it now has 600 s. A build that the limit stops (exit 124) says that it timed
  out. One that SIGKILL ends (exit 137) names both possible causes: the limit, when the build does not exit within 5 s
  of SIGTERM, or a kill from outside, such as by the kernel when memory runs out.
- **AlienFS service policy in Typed Alien-S:** `capstone_fs/user_cap_files_leaves.aln` now holds the context setup, state
  commits, ticket and grant checks, and effect decoding of the ring-3 Files service in `examples/alien_os/unified_x64`.
  Each storage FSM action becomes one record that one C executor runs. Buffer addresses and lengths in a record are
  checked against a region table, including the pointers of a publication and the keystore and checkpoint lengths. A
  failed check or an unknown action fences the store and exits, and operands that an action does not use are ignored.
  The scalar service state is one struct with ABI-table layout checks. `user_cap_files.c` and its five include files go
  from 702 to 535 lines, and `cap_files.elf` uses 63 of its 64 pages.
  `test_user_cap_files_leaves.aln` compares the shipped C and leaves with the replaced C loops over 7,000 scripted runs
  and over one long run on the real FSM objects (V2.1 genesis, remounts with missing seeds, client requests, V1 log
  compaction and wrap). It also checks 6,000 arbitrary effects and each limit at its boundary, and kills 43 leaf and 20 C mutants.
  These are host-process tests: no live KVM kernel boot ran for this change, because the host has no `/dev/kvm`.
- A `u64` shift by a constant past the fixnum range now builds with `-g` on every target. The debug-locals scan
  compared that BigInt immediate with a fixnum operation while it looked for the fixnum tag, so `-O1 -g` and
  `-O2 -g` stopped with `Expected integer` on programs that compiled cleanly without debug info.
- Native audio certification adds AAudio and CoreAudio host policy boundary cases, a CoreAudio
  restart regression for an oversized effective slice, and an ELF visibility audit for both host leaves.
  The AAudio duplex dimension packer rejects negative values at its C ABI.

- The macOS and Android AArch64 smoke harnesses leave the callee-saved sentinels, each kernel call's verdict, the
  hostile FPCR/FPSR words, and all frame-pointer backtrace state to Typed Alien-S
  (`tests/audio_rt/compiler/a64_smoke_s.aln`), and share one register-capture stub whose record layout is pinned to
  the leaves field by field. C falls from 622 to 473 lines in total. The stub now puts `x18` back after recording
  what a kernel left there, and a backtrace sample in the last 80 bytes of the address space no longer counts as a
  body hit. A differential suite checks the leaves against the old C formulas for 298,617 cases and catches 33
  planted faults. Hosts without Xcode now compile the Apple harness to Mach-O, check each platform's imports, and
  run it on `qemu-aarch64` against a stand-in SDK, where nine more planted faults each fail with their own message.

- Capstone kernel self-tests now index per-domain capability tables in a verified Typed Alien-S leaf.
  The leaf checks that the complete table fits, and the kernel traps an invalid index before a caller can use it.
- AlienTouch codecs share their packet headers, header admission, and State decode setup, and the Typed Alien-S
  byte scan now finds the native effect body too. Patch reservation stayed in C, where a 64-bit end sum keeps a
  corrupt writer length from wrapping the capacity check. `am_codec.c` loses 7 lines and 38 bytes. Against base
  `1974e4ea`, raw Wasm changes by -46/-145/-12 bytes (release/dev/AOT core, Clang 21.1.0)
  and -46/-151/-2 bytes (Clang 23.1.3).
- The CoreAudio duplex callback delegates admission, capture gaps, chunk limits and completion accounting to
  verified Typed Alien-S leaves. The native suite checks 3,072 cases and eight planted faults.
  Compared with the previous C implementation, the callback took about 4-5% longer in unpinned 16- and
  64-frame measurements and the combined `.text` grew about 38-42%, with callers now required to generate
  `adsp_coreaudio_duplex_leaf_s.h` and link `adsp_coreaudio_duplex_leaf_s.o`.


- The parallel handoff test accounts for transparent huge pages faulted during pool startup and keeps its
  30 MiB budget for the measured batch run. The AArch64 ACR mobile test builds and audits objects without a
  glibc cross sysroot and fails closed if a partial sysroot or toolchain fails.
- **Typed Alien-S refuses `--hidden` on Windows:** COFF has no hidden visibility, but
  `--alien-s --target win64 --hidden` used to accept the flag and ignore it. It now stops with the error that stock and
  `--lib` builds give and writes no file. A build that passed the flag gets the same object by leaving it out.
- **AAudio core policy moved to Typed Alien-S:** Callback plans, chunk and capture routing, telemetry and
  plain lifecycle state now live in `adsp_aaudio_core_leaf_s.aln`, leaving the C file as the indirect-call
  and atomics shell that Typed Alien-S still needs. The extra hidden object costs 4,584 bytes on Android
  arm64 with no undefined symbols or exports, and the C shell is 12 lines smaller. The standalone suite
  strictly verifies and ELF-audits x86-64 Linux, AArch64 Linux and Android arm64, runs 5,138 differential
  cases plus the real adapter, and kills 14 leaf and 10 C adapter mutants.

- **Archives can no longer name a Windows device.** `compress.archive`, `zip_checked` and `tar_checked` accepted member
  paths such as `CON`, `dir/nul.txt` or `COM1.tar.gz`, which Windows opens as a device instead of a file. They now refuse
  a path when any component is `CON`, `PRN`, `AUX`, `NUL`, `CONIN$`, `CONOUT$`, `CLOCK$`, or `COM` or `LPT` followed by
  `0` to `9` or a superscript 1, 2 or 3, in any letter case and with any extension or trailing dots and spaces.
  - The rule holds on every platform, when packing and when unpacking, so an archive from Linux that holds a file such as
    `aux.c` is now refused as well. `compress.archive` reports `Windows device name: <path>`. The checked modules keep
    their codes (`zip_checked` `-10` and `-14`, `tar_checked` `-7`, `-8`, `-9` and `-14`) and also apply the rule to link
    targets.
  - An archive may store its names in another character set, where a superscript 1, 2 or 3 has other bytes. The checked
    modules therefore refuse `COM` or `LPT` before any bytes that are not valid UTF-8, without a list of character sets, and
    no valid UTF-8 name is refused for it. `compress.archive` already refused every name that is not valid UTF-8.
  - The rule covers character sets that keep ASCII letters and store superscripts as invalid UTF-8, such as code pages 437,
    850, 949 and 1252, GB18030, Shift_JIS-2004 and EUC-JIS-2004. It does not cover EBCDIC (in code page 037, the bytes
    `C3 D6 D5` read as `CON`), Johab (its superscripts `DD 98`, `DD 99` and `DD 9A` are valid UTF-8 for U+0758, U+0759 and
    U+075A), UTF-7 or modified UTF-7 (both write the superscripts in ASCII). A caller that decodes names must check the
    final decoded path.
  - The tar packer no longer shortens a long path to a device name in the plain header that old readers use.
  - In `compress.archive` the path check costs about 40 ns more for a path of five components. In an archive of 5-byte
    files that is about 20% more time to pack or unpack tar and about 10% more to unpack zip; larger files dilute it. In
    the checked modules, the check costs about 130 ns more for such a path.
  - Lean theorems for `zip_checked` and `tar_checked` cover every device name in any letter case, at any position and with
    any number of trailing spaces. The proof stops compiling when the code drops a name. Further theorems show that the
    UTF-8 check is exact. All 114 new source faults are killed. A fault counts as killed when Lean no longer accepts the
    proof of the theorem it names, which does not prove that the theorem is false for the faulty code.
- **Zstandard compression is now a separate module:** `import zstd_compress` provides `compress`, `compress-level`, the
  reusable `CCtx` with its functions, and `zstd-compress-par` with its variants. `zstd` only decodes. Names, arguments and
  output bytes stay the same, so a caller that compresses adds the import and uses its alias. The levels 1 to 19 encoder
  had joined the imports of `zstd`, so every program that only decodes compiled it too. Splitting it off takes 31% of
  the compile instructions off the data warehouse benchmark and 19% off the full browser, and both outputs stay byte for
  byte the same. The small `encode-frame` of `zstd_fse`, which only tests use, moves to `compress.zstd_fse_frame` for
  the same reason. A new check walks the imports of both programs and of the library decoders.
- The Linux RT-safety interposer now uses Typed Alien-S for allocator precedence, fortified abort or
  forward decisions, and fallback routes. C still looks up symbols and checks their presence. The
  `__fread_unlocked_chk` fallback dispatches locally when the checked libc symbol is absent, avoiding
  recursion through an overriding `fread_unlocked`. The unpinned Linux comparison measured about 17.1 ns
  versus 13.4 ns before per outside-callback `malloc`/`free` pair in linked mode (roughly 28% slower).
- The CoreAudio core now uses verified Typed Alien-S for buffer silencing, callback plans and telemetry,
  capture and chunk decisions, and manager transitions. Its C shell keeps allocation, gate atomics and calls
  through function pointers, and the shell drops from 257 to 232 lines. Build the policy with
  `build/alien --alien-s --hidden -O2 --verify-ir --target aarch64-apple-darwin --minos 14.0 --file ext/audio_rt/apple/adsp_coreaudio_core_leaf_s.aln --out-obj adsp_coreaudio_core_leaf_s.o --emit-header adsp_coreaudio_core_leaf_s.h`. The object costs 4,568 B on x86-64 Linux, 4,600 B on AArch64 Linux and 4,120 B on Apple AArch64,
  with no data, BSS or undefined symbols.

- Moved AUv3 buffer and parameter span decoding and audio transfers into checked Typed Alien-S leaves.
  Overlapping outputs use memmove. Disjoint copies validate their span lengths before the vector loop.
  With a simple gain kernel, interleaved callback medians on unpinned Linux x86-64, in ns at
  64/256/512/1024 frames (C baseline to Typed Alien-S), were 279.40 to 302.90, 502.90 to 541.45, 785.55 to 866.95, and 1371.60 to 1538.05
  with separate buffers (+8.4%, +7.7%, +10.4%, +12.1%). In-place medians were 237.05 to 242.95,
  438.50 to 444.20, 706.15 to 712.75, and 1250.20 to 1254.80 (+2.5%, +1.3%, +0.9%, +0.4%).
  For overlapping outputs, the 8-byte `slice-memmove!` increased callback time by
  13%, 23%, 28%, and 33% at the same frame counts (+19% to +30% at 512 and 1024 frames with an empty kernel).
  Apple arm64 is the deployment target and was not timed.
- **Upload filenames can no longer name a Windows device.** `upload-sanitize-filename` returned `CON` unchanged, even
  though `mime-safe-filename` now also guards `CLOCK$` alongside those names. The upload sanitizer now applies the same check and prefixes
  `_`, so `nul.txt` becomes `_nul.txt` on every platform. Because stripping and truncation can create a device name
  that the raw input did not quite hold, the check runs on the finished name. Storage downloads inherit the fix through
  the shared sanitizer.
- The audio oracles now decide their own results in Alien. The AArch64 drivers write and exit through Typed
  Alien-S syscalls, carry their certified layout offsets as an embedded blob, and turn raw register observations
  into the same failure codes as before, while the x86-64 driver calls every kernel itself and checks that the C
  MXCSR wrapper restored its bits. That removes 40 of the 329 C lines across the three harnesses. The rest is the
  bare entry points, memory mapping, indirect kernel calls, the register assembly, and a typed vtable that makes C
  check every generated kernel signature. Nine planted faults now prove that each moved check still fires.
- Android AAudio duplex now handles read limits, xrun and drift state, capture assembly, and render accounting in
  Typed Alien-S. The C callback owns platform calls, synchronization, and allocation. On x86-64 with GCC `-O2`, the C
  object's code goes from 4,638 to 3,918 bytes, and the new leaf object adds 1,650 bytes, so the pair is 930 bytes
  larger. A two-thread test now checks that the leaf's atomic adds keep every update, which ThreadSanitizer cannot see there.
- Two ml_mobile test suites pass again: the runtime suite's main function is split so that it meets the 150-line limit, and the
  speech suite's poison check builds on hosts that have GCC but no Clang.
- The WebP VP8 test suite is split into three files, because it was 9 lines below the 2,000-line limit. Its 333 checks are the same.
- Split the POSIX leaf and UIKit parity fixtures while preserving their import paths.
- Restored ML Mobile Lean verification by refreshing the typed prelude and two quantization proof digests, with a negative test that a changed typed prelude is rejected.
- Split the iOS UIKit parity fixtures into two files under 1,400 lines each, preserving all references and checks.
- An `--acr` program for Windows compiles again when the optimizer removes every call of a runtime hook, such as a UDP receive
  behind a constant condition. It used to stop with `acr-coff: hook eliminated before rewrite`. Live hook calls always reach the
  runtime there now, also when the program brings its own hook stub: the compiler no longer inlines the portable body of a stub or
  believes what it returns, and it refuses a malformed stub at `-O2` as at `-O1`. `--emit-air` accepts `--acr --target win64`.
- Win64 ACR UDP batch receive waits for the first ready datagram before allocating a packet buffer and
  drains the ready batch under one reactor turn.
- Win64 ACR descriptors now support positional reads and writes without moving the sequential file
  cursor, and read-only mappings retain their length and contents after the descriptor closes.
- The ML mobile AArch64 GCC ISA audit uses GCC's freestanding headers when the cross-libc sysroot is missing.
- **Windows programs can read their environment.** The new `sys-getenv` builtin calls
  `GetEnvironmentVariableW` in stock and ACR alike, and `sh/getenv`, `sh/getenv-or` and `sh/getenv-many`
  now go through it there instead of asking `/usr/bin/env`, which Windows doesn't have. An ACR program
  therefore stops reading every name as unset, and a stock one stops raising. Case folds the way Windows
  does, while UTF-8 names and values, an empty value, `=C:` and long values stay exact. On a non-Windows
  target that supports `!exec`, `sys-getenv` answers `-38` for any name that could occur, so `lib/sh` keeps
  its exact POSIX spelling through `/usr/bin/env -0`. A name that can't occur there, such as `""`, returns
  `nil` rather than `-38`, as it does on Windows. Targets without `!exec` (Wasm32 and Wasm32-WASI, Android,
  iOS) reject the call while compiling.
- **Win64 `fs_safe` confinement:** the library now confines drive paths on Windows instead of
  reading a backslash as part of a name, so `..\secret.txt` gets the refusal `../secret.txt`
  always got, in both runtimes. Either separator separates there, a drive root bounds how far
  `..` can climb, and an absolute junction target read under ACR restarts resolution at its own
  drive, which is what lets confinement see the escape. Spellings the library can't confine
  exactly are errors (shares and device or verbatim paths, drive-relative paths, alternate data
  streams, reserved device names, components ending in a dot or a space), for an argument, a
  link target and a directory entry alike. Linux keeps POSIX meanings throughout, and the
  filesystem parity suite checks the whole list under Wine at `-O1` and `-O2` while reading and
  writing only what `fs_safe` approved, folders that can't be listed and a working directory
  removed underneath the program included. One call lists a folder at most once, so a Wine
  walk over 1,000 files and 1,000 links into the same folder runs about 5x faster than the
  same walk would with a fresh listing per link. That memo folds case only where a parent's
  listing proves one folder has the name, so a folder made case-sensitive keeps its `A` and
  its `a` apart. A child names its parent by a small integer ID and itself by one name, so
  the memo holds one short entry per listed folder instead of growing with the spellings a
  tree of links disagrees about, and a Linux model suite counts the listings, the memo entries
  and the lstats the caller code actually makes.

- The OS media gate's decisions moved from C to Typed Alien-S (`ext/audio_rt/native/adsp_os_media_gate.c`:
  118 to 96 lines, and the public header didn't change). Gate steps chase the ring's stored permit pointer and
  own every argument check, authorization, frame cap, and mute around the caller callbacks, because Alien-S
  still has no indirect C calls. C keeps the compile-time layout assertions, the stack buffers a kernel sees,
  and the hook and kernel calls themselves. A differential suite runs the public ABI beside an independent
  model for 8,768 operations and compares the whole ring, permit, outputs, and callback traces each time, and
  it kills ten planted faults in the leaves. Both x86-64 and AArch64 leaves verify, and the AArch64 objects
  link with no undefined symbols. The measured cost is 18-26% more code and 3-9% more time per block.
- Moved Android AAudio host request, buffer and fallback policy into verified Typed Alien-S leaves.
  The fake SDK checks data and error callback forwarding and verifies that the adapter closes any stream
  returned with an open error.
- **SMP network C rival:** The SMP network suite now checks that the `gcc -O3` twin imports no leaf logic, on top
  of checking that it exports all 21 leaves. The import check backs up the linker's undefined-reference
  errors and reports parser, `nm -u`, and leaf-symbol failures distinctly. The shared guest glue supplies
  the compiler's memory intrinsics for both images.
- The [Windows ACR live workflow](../.github/workflows/windows-acr.yml) now runs stock pool and GC parity and
  ACR pool, GC and actor parity at `-O1` and `-O2`. Stock parity executables reserve 8 MiB of stack for inline
  futures. The runner checks child thread origins, resets scheduler settings between cases and reports them on
  failure. The workflow runs on manual `workflow_dispatch` or pushes to `win-acr-live-*` branches. Ordinary
  pushes to `main` leave it idle. See the [Windows testing guide](windows.md#how-windows-is-tested).
- The Capstone Wave-1 and Wave-2 kernel tests now plan every action in MIR-verified Typed Alien-S
  (`capstone_ktest/kcapstone_w1w2_leaves.aln`), so C keeps only the locks, privileged instructions and
  kernel calls (355 to 305 lines across both waves). The shared context fields have compile-time offset
  assertions, and the atomic, ring and consent helpers reject null slices.
  A differential test covers 3,622 cases against the old C decisions, with ABI numbers rendered from
  `kabi_*.aln`, and it kills all ten planted faults.
- Offline outbox WAL-limit tests run large checkpoints and acknowledgement batches in separate Wasm instances so each case fits the existing heap limit.
- The Android game host reuses its input frame and uses Typed Alien-S to validate rendered frames and plan GLES3 batches.
  The batch planner rejects oversized vertex counts, and host tests cover frame bounds and GLES3 draw calls.

- **The web scroll controller of TouchKit is checked against the proved kernel.** A new test compares the JavaScript scroll
  step and the touch arbiter with `collapse-step` in `lib/touch_kit/kernel.aln` on 5,955 steps, as numbers and as BigInt, and
  checks how a list returns to its committed position where the browser rounds scroll positions. Repeated branches in
  `touch_kit_scroll.mjs` are gone. It behaves as before and is 179 bytes smaller.
- The fresh Wasm swap test forces GC before sampling, checks young-heap headroom, and uses the median of five
  sample deltas with concurrent recompilation disabled. It requires exactly 0 B of growth and checks that a single
  boxed double in the swap loop fails with exactly 16 B.
- The headless Android backend shares one cleanup path for replaced and destroyed images, and the Android SDK loader admits waiting images in a single loop.
- Split the media tile tests into smaller modules and added direct and indexed PNG streaming regressions
  for bytes after the Adler-32 trailer inside IDAT.
- The AlienDB Mobile POSIX adapter uses Typed Alien-S to match fault rules and update
  storage-handle cache and stabilization state.
- AlienGames stages rollback input records, selects the earliest conflicting tick in each bundle, and plans the rewind in the shared Wasm core.
- Android reconciler patches use one JNI decode call when the tape fits, and long ASCII identifiers avoid
  substring allocations. The host checks both native capabilities before creating an app.

- AMPK checks tokenizer flags, input size, and output buffer bounds in Typed Alien-S before encoding.
- The Linux periodic audio runner uses Typed Alien-S for deadline arithmetic, clock conversion, timing
  samples, percentile and overrun accounting, and buffer validation. The Linux thread adapter still
  handles absolute sleeps, clock reads, and kernel callbacks.
- The Oboe comparator now uses verified Typed Alien-S for channel and frame limits, callback actions, and stream
  shutdown decisions. Its C++ adapter applies those decisions through the Oboe SDK, render callback and gate.
- The CoreAudio output host builds and validates planar float32 stream formats, checks the effective
  sample rate and frame limit, and selects lifecycle actions in Typed Alien-S. The C adapter handles
  AudioUnit calls and render callback marshalling. Callers compiling `adsp_coreaudio_host.c` must
  generate the leaf header and link the compiled leaf object.
- **Android draw:** Animate tap feedback through view scale, respect reduced motion, and avoid stacking identical rounded clips around undecorated single-child groups. Tap, opacity, and modal animations now avoid a crash on Android API 24 and 25, and translucent or transformed wrappers keep their rounded clips.

- AlienTouch gained error-path tests for its C core, chosen by source coverage: hostile bytecode, deltas, reloads, state
  bytes, runtime helpers, animation admission and scratch exhaustion. Each refusal is checked with buffers of exactly
  the claimed size, and refused reloads and steps must leave the committed state as it was.
- **Dual-arch P1-B Batch-2B Composed RecSys Pipelines certification vs official PyTorch cu128 wheel `2.11.0+cu128`:**
  Replaced the provisional `2.17.0a0` eager-only offline-host scorecards across all 7 Batch-2B composed pipeline JSONs
  (`results_a100_p1b_b2b_pipelines_pure_aln.json`, `results_a100_recsys_{e2e,fullstack,fullstack_v2}_pure_aln.json`,
  `results_h100_recsys_{e2e,fullstack,fullstack_v2}.json`; 15 composed pipelines/GPU pairing 3-9 Pure-Alien PTX
  modules with cuBLASLt GEMMs; `recsys_fullstack_v2` uses a synthetic BHLD-reinterpreted HSTU layout feeding
  `[B*L, H*D]` Q/K/V directly as `[B, H, L, D]` without transpose on either side) using strict `allow_tf32=False`,
  live `PLAN_INFO cgraph=1 cg_patch=0` (with output-copy bytes per replay recorded per row), 6 interleaved alternating
  suite rounds (`PT->ALN, ALN->PT x3`; 30 pooled trials/side; 20 warmup replays; paired-block bootstrap CI; `WIN` if
  `speedup>=1.03` and `ci95_lo>1.0`, `ACTIVE_WIP` if `speedup<=0.97` or `ci95_hi<1.0`, else `TIE`), matched 1-to-1
  backward weight gradients audited directly on the actual timed compiled Inductor FX graphs of both `torch.compile`
  arms (`default` + `max-autotune-no-cudagraphs` with fresh empty per-run Inductor/Triton caches, unique per-`(cell, arm)`
  code objects, zero-recompile assertion, and per-round timed-graph parity), live 103-check float64 parity verified on
  all 6 rounds (including 2-step in-place AdamW progression `t=0 -> t=1 -> t=2` across every arm), Gate S (`100/100`
  across exact 50 PTX kernels on CUDA `12.8.93` & `13.0.88`), Gate M (`cert_p1b_b2b` single-execution CUDA-Graph smoke
  without cuBLASLt, `4/4 0/0/0/0` on both GPUs), and log-bound deterministic transactional reduction: H100 `8/15 WIN`
  (`0` ties, `7` Active WIP, `1.1220x` overall; `recsys_e2e` `0/5` `0.8164x`, `recsys_fullstack` `4/5` `1.3090x`,
  `recsys_fullstack_v2` `4/5` `1.3217x`) and A100-80GB `9/15 WIN` (`1` tie, `5` Active WIP, `1.1067x` published /
  `1.0763x` best-round over all arms; two equivalent runs with the same benchmark code and binaries gave `1.0667x` and `1.1067x`,
  published is the higher; `recsys_e2e` `0/5` `1` tie `0.9248x` published / `0.8510x` best-round with `serve_b256`
  shifting `TIE -> ACTIVE_WIP` at best rounds, `recsys_fullstack` `4/5` `1.1745x`, `recsys_fullstack_v2` `5/5`
  `1.2479x` published / `1.2402x` best-round).
- **Win64 unwind gate:** the truncated-object check no longer cuts the fixture at a fixed 300 bytes. That
  count used to land exactly at the end of the section table, and the new `.drectve` section moved the end, so
  the reader correctly refused the file with a different message than the test expected. The test now reads the
  boundaries from the object's own header, cutting inside the header and on both sides of the table ends. This
  keeps the header, section table, symbol table and string table refusals covered as the layout changes. The
  same run had been hiding a plan-count mismatch behind that failure: compiler commit `1a0d6948` gave
  `u64_hash_16` a frame (99 instructions vs 70 unframed before), so the kernels check now expects four
  framed bodies instead of three.
- The Wave-3 and AlienFS live-test executors in AlienOS `unified_x64` now keep only their effects in C
  (744 to 701 lines across `kcapstone_w3_tests.inc` and `kcapstone_fs_tests.inc`, layout locks included).
  Lock-order and fault-injection plans, the Section 2.2 authority snapshot copies, script frame building,
  slot selection and the quiescence checks moved to 30 Typed Alien-S leaves that both targets verify under
  `--strict-unpriv`. Compile-time `_Static_assert`s beside the C calls pin every structured offset those
  leaves hard-code, and the parity suite compiles the locks against the live kabi tables, covers the lock
  transition over every held and wanted pair, and kills twelve planted faults. Every test assertion stayed
  where it was, and the release image still carries none of these symbols. The live KVM modes were skipped
  on the KVM-less build host, which had no `/dev/kvm`, so this entry doesn't claim they ran.
- The AlienFS store authority in the unified x86-64 kernel now makes its wrapper decisions in Typed
  Alien-S too. Live-domain scans, ticket and reply routing, grant and policy word packing, user-range
  bounds, Space operation prechecks and the small non-atomic slice updates moved from
  `kcapstone_afs.inc` (579 to 541 lines) to `capstone_afs_leaves.aln`, which verifies under
  `--strict-unpriv` on x86-64 and AArch64, while the test-only expiry hook lives in its own module
  that only test kernels link. C keeps every lock, atomic operation and external hook, because
  externally defined objects wait on S3-8a, and lock order didn't change. Atomic snapshots now land
  in explicit locals in their original order, since argument evaluation order isn't specified. Leaf
  struct layouts join the build's ABI-LEAF-LAYOUT gate (195 to 342 checked fields), with
  `_Static_assert`s for the strides it can't see. A Cut-1 slot outside the mask still sets the
  emergency fence, and a device submission naming no real ticket fails closed instead of handing
  back an unbacked token. The differential suite covers 19,057 boundary and fuzz cases and kills
  twelve planted mutations, but no live KVM kernel boot was run on this host.
- **Packed CPU GEMM and quant dispatch cleanup:** f32 and bf16 weight packs share one set of AVX-512 register blocks, one
  plan layout and one driver (`ext/ml/rt_cpu_bf16.h`). Each format keeps its own Alien-S planner. QUANT_MATMUL and the Q3
  BF16 MoE verbs each launch from one place. Results are bit-identical. Packed products up to 4x4x4 take 6% to 45% less
  time, and Clang builds no longer spill registers in the 12-row bf16 block. A new trace test compares every driver call
  with the previous C and fails each load, lookup, launch, allocation, fill, synchronize and cuBLASLt setup call in turn.
  Module unload, device free and cuBLASLt destroy calls are recorded but not made to fail.
- Moved the Mamba-2, MXFP4, quantization-suite, W8A8 and vision CUDA verbs of the ML runtime to Typed Alien-S
  (`ext/ml/rt_cuda_{mamba2,mxfp4,quant_suite,w8a8,vision_vit}.h`: 2,143 to 1,743 lines): leaves hold the verb tables, validate
  each request and queue its launches, and one C executor per family submits them. Launches, errors, `errno` and FP exception
  flags match the previous C in `tests/ml/ffi/cuda_leaves/m18_quant_verb_frames_fs_test.aln` (156 cases, every reachable
  kernel), host dispatch takes about 25% less time on average, and the stack that a launch needs falls by 60% at its peak.
  `W8A8_GEMM_S8_DEQUANT_BF16` now fails with `ERR_CUDA` on every request when cuBLASLt cannot be loaded, instead of crashing
  on the second one.
- The ML runtime no longer carries C that production never runs. This removes callerless helpers, macros, enum
  names, leaf prototypes and build-flag guards, including two retired FP8 headers, while tests now call the
  production functions directly where a test-only wrapper used to hide them. Apart from one Alien-S leaf that
  only a test used, runtime object code stays the same, and so do the exported symbols, so the gain is a smaller
  surface to maintain rather than a speed change.
- Moved the ANN, HSTU shared-prefix, RecSys quant and RL CUDA verbs of the ML runtime to Typed Alien-S call frames
  (`ext/ml/rt_cuda_{ann,hstu_prefix,recsys_quant,rl}.h`: 1,514 to 1,083 lines). Leaves name the arguments of each verb,
  validate the request and queue its driver calls, and C parses tokens, submits the queue and reports errors. Launches,
  errors, `errno` and FP exception flags match the previous C in
  `tests/ml/ffi/cuda_leaves/m18_ann_rl_verb_frames_fs_test.aln` (100 cases, all 67 kernels), and host dispatch runs about
  12% fewer instructions at the median, with no more stack than before.
- CPU PR1 operators: Conv1d now plans and runs as a one-row Conv2d, 1D padding as a one-row image, and all eight share
  one argument parser. iSTFT buffer offsets and window tables moved to Typed Alien-S. Results are bit-identical.
- Moved the elastic giant-TBE verbs of the ML runtime (`ETBE_*`, `ext/ml/rt_cuda_elastic_tbe.h`: 1,259 to 1,020 lines) to
  Typed Alien-S call frames: a leaf validates each request and queues its fills and launches, and one C executor submits
  them from a frame of the verb's own size. Snapshot and apply plans and the delta checkpoint format live in the same leaf
  module. Launches, replies, `errno`, FP exception flags, files and teardown match the previous C in
  `tests/ml/ffi/cuda_leaves/m18_etbe_frames_fs_test.aln` (78 cases, all 25 kernels, each allocation and each
  driver call that can fail in it failing once), host dispatch takes about 17% fewer instructions, and no request needs more stack.
- **Shorter CUDA kernel, XFORM and FlashAttention headers:** `ext/ml/rt_cuda_{kernels,xform_ops}.h` and
  `rt_cuda_flash_{attn,b128}.h` share their launch code and one kernel table, and FlashAttention looks up its kernels
  through a new shared helper (385 fewer lines). A trace test compares start-up and 345 requests with the C code before the change. The
  runtime now always needs the W2D and W4A leaf objects, also without PTX.
- **Parquet and Arrow readers:** File indexing, page walking and record-batch loading now run as step programs in
  Typed Alien-S, which removes about 380 lines of C. C keeps the reads, allocations and bulk copies that a program asks
  for. Results, error texts and I/O order are unchanged. Hashing long strings is at least 1.6x faster. Other reads and opens
  take about the same time, and no request needs more stack than before.
- The embedding tokenizer can now apply Unicode NFC, and it stays off unless a caller asks for it. `qwen-tok-load`, which the served programs call, doesn't normalize, so their token IDs haven't moved, and a new loader takes the setting from the caller. The program that serves a checkpoint decides the setting. With the option on, one comparison against the Hugging Face library reading a Qwen3-8B `tokenizer.json` matched every ID across 120,000 random strings, and that result says nothing about other checkpoints. Added tokens such as `<|endoftext|>` stay ordinary text here in both settings, unlike in the reference. The option costs about one nanosecond per text when it's off, since the encoder is chosen at load; when it's on, longer ASCII, French-style documents and long CJK stay within 1.03x, while tiny ASCII texts cost 1.09x to 1.16x in instructions and text where nearly every word carries an accent runs about 1.09x to 1.12x when it's short and 1.06x to 1.09x when it's long.
- **LayerNorm backward test:** The fused autograd suite no longer expects a backward hint on LayerNorm,
  which has had its own packed backward operation for a while, and the whole suite passes again. The
  LayerNorm cases now check the graph the derivative actually builds, one packed backward that every
  cotangent slices, so the correction didn't cost the test its strength.
- **Proofs for two shipped mobile planners:** Lean theorems now cover how AlienDB Mobile picks and retries its manifest
  slots, and how the iOS reconciler grows its arrays without overflowing or looping forever.
- **`alien-lean --alien-s --slice-roots`** extracts the `--roots` closure from a leaf file that also holds raw pointers and
  constant tables, which used to block every proof about their neighbours. Without the flag, every leaf is still validated.
- **Touch development reload:** Web, Android, and iOS clients hash the base and check the rebuilt target once in the VM's
  own slot. `am_bc_apply_delta_unverified` defers the target check to load. Standalone C, Web, and Android apply
  still check both digests. Web and Android request at most one full image per recoverable refused delta.
  Both can recover from a newer refusal after a bad snapshot, and replayed edits cannot start another
  request. The once-per-generation recovery guarantee applies to a single hub and excludes two hubs
  that alternate without sending full images. Web retries a full image if a font or pixel-density
  change invalidates its measurements.
- JPEG encoder tests now cover the portable path on machines without native JPEG row kernels.
- **AlienDB Mobile engine suites in shards:** The native C suite and the sealed end-to-end suite each ran in one
  process against a 300-second limit and hit it on slow machines, even alone. They now run as eight and six
  shards under the directory runner:
  - Shards took 39 to 113 seconds on the busy shared host, where the two suites took 334 and 288 seconds.
  - Every command of the old suites still runs. The runner checks each shard's completion record and the totals.
  - The sealed adapter mutants no longer recompile the three C files that no mutant changes.
- Photo galleries can ask to use the small picture stored in a JPEG. Thumbnail calls still use the main photo by default.
- Media SDK exchange-buffer, configured input, and encoded output errors name the affected setting and show the required byte count when known.
- Randomized media tests compare encoded bytes and decoded pixels for RGBA and WebP lossless preset 4 alongside the existing cases.
  They check portable and native row dispatch and distinguish the AVX2 mask settings on hosts that support both tiers.
- **Prefix maps for Windows debug paths:** `-g` prefix maps now apply to drive paths (`T:\sub\a.aln`, `T:/sub/a.aln`),
  UNC paths and their `\\?\` forms, on every target. They were taken for relative paths, so `T:\=/src/` matched nothing
  and the object kept the Windows path. It now has the same bytes as the object of a POSIX build, and runtime sources
  below a Windows checkout are named relative to it. POSIX paths give the same bytes as before, with two exceptions
  where an empty name broke the file table: a map of a whole source file to nothing (`/w/a.aln=`) now writes `a.aln`,
  and `--debug-rt-root /al --debug-rt /al/` now writes `/al/`.
  This concerns the `--debug-*` flags of the compiler driver; the packaged Windows compiler still refuses `-g`. See the
  [rules for Windows paths](debug-info.md#7-paths--reproducible-builds---debug-prefix-map).
- AlienTouch now tests selected turns with too little memory. A sweep of each arena and buffer finds the sizes where a
  different allocation is the first to fail, on the bytecode VM and on C11 AOT, and checks the error, the committed bytes
  and that the retried turn gives the same patch. Failures that a whole turn hides are tested on their own. All C code
  that borrows free arena space asks one checked helper for room, so the node constructor no longer writes into an arena
  that reports more used than it has, and a tape recording can start after a turn that spent its whole work budget.
- An AlienTouch hot reload that migrates the app's state no longer resets it when the migration runs out of memory, work
  or nesting levels. It returns the error with an empty report and keeps the running code and state, as any other failed
  reload does, and UIKit shows the error on screen. `AM_RELOAD_FLAG_FORCE_RESET` still starts the state over, and so does
  a plain differential reload (`am_app_hot_reload_diff`) to another schema whose code has no `migrate()`.
- **AlienDB Mobile step responses:** All profiles restore the previous handle state when a result cannot be encoded.
- **AlienDB Mobile sync pages:** Updated devices choose page prefixes that fit the receiver's log-frame, response and
  heap limits. The rest of the page is sent again. Update all devices in a group to use the same page sizing.
- **AlienDB Mobile engine-level code no longer drops sync, search or vector state:** a checkpoint by an Alien program that
  imports `db_mobile.engine` directly used to lose the sync group, row versions, delete markers and index entries, so
  deleted rows could come back from other devices. It now fails with `EngProfileRequired` (status `115`, "unsupported
  profile" in every SDK) and changes no file, as do writes to synced tables that have sync state. Open the database with
  its profile to make the checkpoint, also between the steps of a
  [migration](db-mobile.md#applying-a-schema-migration-plan). The shipped profiles behave as before.
  - **Changed signatures:** `eng-open-for-recovery`, `eng-open-for-recovery-v2` and `eng-promote-writable-open` now take the
    decoded manifest instead of single fields of it, and `eng-open-for-recovery` also the scan of its logs.
    `eng-with-v2-meta` is no longer exported: the engine takes these facts from the manifest only.
  - An engine whose logs were not replayed to the end can no longer write or drop a file. Before, a rotating checkpoint
    then deleted a log that held unread rows.
  - A log rotation keeps the mark of format 2 row segments, without which the next open failed as corrupt.
- **AlienTouch apps can ask whether a text starts with another:** `(str-starts-with? text prefix)` answers yes or no
  and never fails on two strings. Until now an app had to cut the text first, and a cut inside a character such as an
  accented letter ended the whole turn, so a search field or a deep link could stop working. All engines give the same
  answer at the same cost, and the compiler names an argument that is not a string. Apps that don't use it do not
  change. An app that uses it needs a host from this version or later, because an older one refuses to load it. The
  [guide](touch.md#strings-search-and-deep-links) has a search and a deep link example.
- **AlienTouch can cut a text without breaking a character:** `(str-slice-floor text start end)` moves both ends back to
  the start of a character, so a preview of the first 80 bytes no longer ends the turn when byte 80 falls inside an
  accented letter or an emoji. `str-slice-bytes` keeps its strict rule. The same host version rule applies.
- **Dual-arch P1-B Batch-2A Core RecSys certification vs official PyTorch cu128 wheel `2.11.0+cu128`:** Replaced
  the provisional `2.17.0a0` eager-only offline-host scorecards across all 5 Batch-2A JSONs
  (`results_a100_p1b_b2a_pure_aln.json`, `results_h100_recsys_{cross,mmoe,loss}.json`,
  `results_h100_listwise_attn.json`; 29 cells/GPU: 24 Pure-Alien PTX + 5 mixed PTX+cuBLASLt `recsys_cross` cells)
  using strict `allow_tf32=False`, live `PLAN_INFO cgraph=1 cg_patch=0` across all 29 cells (with output-copy bytes
  per replay recorded per row), 6 interleaved alternating suite rounds (`PT->ALN, ALN->PT x3`; 30 pooled trials/side;
  paired-block bootstrap CI; 3% tie band), unweakened `torch.compile` arms (`default` + `max-autotune-no-cudagraphs`
  with unique per-`(cell, arm)` code objects, zero-recompile assertion, and per-round timed-graph parity), live
  104-tensor float64 parity verified on all 6 rounds, Gate S (`136/136` across exact 68 PTX kernels on CUDA `12.8.93`
  & `13.0.88`), Gate M (`cert_p1b_b2a` eager/plan smoke, CUDA Graphs disabled, `4/4 0/0/0/0` on both GPUs), and
  log-bound deterministic transactional reduction: H100 `7/29 WIN` (`0` ties, `22` Active WIP, `0.7433x` overall;
  `listwise_attn` `7/8` `1.3405x`) and A100-80GB `8/29 WIN` (`0` ties, `21` Active WIP, `0.7770x` overall;
  `listwise_attn` `8/8` `1.3908x`).
- **AlienDB Mobile says "corrupt" only for damaged files:** some opens of a healthy database failed as `CORRUPT`, and an app
  may delete its data then. C, Kotlin and Swift now report argument or capacity errors for incompatible search
  definitions and unreadable or oversized open definitions. All four hosts report an unsupported profile when given
  a seal key for a plain database. Unknown seal statuses report protocol errors, and damaged sealed headers and files
  of the wrong size report corruption.
  - A checkpoint of a database without a seal whose new file does not read back as written is now "persist failed", since
    the database still has its old files.
  - An engine status that the C core does not know is `BAD_RECORD` (`-2`). No status is new.
- **AlienDB Mobile opens again after shutdown:** Once a native app had shut its last `AlienDB` down, every later one in
  that process failed with an I/O error, and with two open at once the shutdown of one could end the other. The
  runtimes now stay for the next database and end when the library is unloaded.
- **Windows paths in `alien-lsp` and `alien-test`:** on Windows, the language server finds imports, `rootPath`, `libDir`
  and the workspace API reference on drives and `//server/share` directories, and names those files by the URIs that the
  client uses, whatever the case of a drive or server name. `wsl$` and IPv6 servers work too. It starts without child
  processes, which stock Windows programs cannot run, so there it reports only what it finds itself. On Windows and on
  sockets it answers a request as soon as its last byte arrives, without waiting for a newline. LSP positions clamp
  at the end of CRLF lines. `alien-test` runs the self-checks of Phase 0 on Windows, takes a drive or share path for
  `--work-dir`, and lists the other phases as skipped. `--version` finds its package however the program was started.
- [Typed Alien-S](alien-s.md#windows-x64-objects) now compiles to Windows x64 objects with
  `--alien-s --target x86-64-windows`. Leaves follow the Microsoft calling convention, carry unwind records, and can be
  exported from a DLL. The IR verifier checks the machine code and the finished object. The tests compile and verify
  the audio leaves and the shared shim leaves at every optimization level. They also run separate test leaves under Wine,
  whose results match Linux.
- **Web media SDK, many large pictures on one object:** a second 12 MP progressive JPEG or lossless WebP no longer stops
  `AlienMediaWasm` at the heap limit. A call that finds the heap full of earlier results runs again in a new instance,
  at most once per call. Twenty 12 MP pictures in a row equal the results of new objects, with linear memory flat and
  limits and Wasm size unchanged. `decodeRegion` results above the output buffer decode once instead of twice.
- **Android apps that shrink their release build with R8 work again.** R8 could drop or reorder parameters of our
  native methods, and C read the wrong ones. An AlienTouch app then stopped at start, for example with
  "out-of-envelope or rollover Wave 3 insets tuple". AlienDB Mobile and AlienMedia had the same fault. In an app with
  TouchKit, R8 also renamed what TouchKit finds by name, so its input gating and its Back handler for sheets did
  nothing. Each SDK now has a `consumer-rules.pro`. The Android module that `touch_cli.aln pack` writes carries it, so
  pack again. An app that compiles our sources itself must add the file to `proguardFiles`. With `shrinkResources`, R8
  also removed `ic_*` icons that only bytecode names. The SDK's `res` folder, which has our icons, and the module,
  which has none, now carry a file that keeps every `ic_*` drawable of the app. An app must still keep its own
  pictures that only bytecode or a server names, in its `res/raw/keep.xml`. A new test fails when a native method, or
  a name that C code or reflection looks up directly, has no rule. It also runs R8 on sample apps, and the shrunken
  host classes on a JVM.
- **The AlienGames Android host now has R8 rules too.** In a shrunken app, R8 dropped constant arguments of its native methods,
  and C read the wrong ones. List `ext/game/android/consumer-rules.pro` in `proguardFiles`.
- **Typed Lean extraction with shared preludes:** `alien-lean --import-prelude` emits native Lean definitions by default. Use `--untyped` for legacy boxed output. The extraction and mutation gates pin the output mode and check the generated bridges.
- Added a 38-request default-limit thumbnail test at 12 MP and 48 MP. Fourteen baseline JPEG requests work, including EXIF orientation and grouped 4:4:4 and 4:2:2 sampling. Progressive JPEG, PNG, and lossy and lossless WebP hit the 16 MiB working-memory limit. The PNG fixtures also exceed the 536,870,912-unit work budget. The media guide shows how to set full-decode limits and Web SDK buffers. Reduced-size and row-wise decoding improvements are in progress.
- **Default AlienDB Mobile builds ship one Alien runtime instead of two.** The host codec (names, adapter records,
  manifest headers, mount table, CRC32C) is now Typed Alien-S in `ext/db_mobile/core/adm_codec_s.als` for Android and
  Apple builds. The stripped `core` Android library is 4.1% smaller (`local` 5.2%, `full` 2.7%), an app thread that
  calls the codec no longer gets a heap for it, and the codec keeps working after the engine shuts down. The new test
  makes 272,765 comparisons, nearly all with the old codec, which remains as the reference.
- `touch_cli.aln build --target android-apk` stores the library uncompressed and 16 KiB aligned, sets
  `extractNativeLibs="false"`, and refuses an APK Android could not map in place, such as one with a compressed or
  misaligned library, a segment outside the library or two entries of one name. An installed app keeps one copy of the
  library, not two. No device has run such an APK yet.
- CUDA launch and strided-copy refusals name the actual problem again, and the m6 and m9 mock-driver suites now run in the CPU test suite.

- **Reused AlienTouch views start out like new ones.** With TouchKit on the web, a photo no longer goes blank at the
  next update or stays while the next one loads, and an image that fails to load keeps its look, role, test ID, tap
  action and disabled state. TouchKit icons on Android leave an image view's own name and tag alone, and iOS
  views get their default border, clipping and picture back after reuse or a removed `chrome:` role. Apps need no changes.
- **AlienOS FPU state in Typed Alien-S:** The unified x86-64 kernel no longer hand-emits its per-domain
  XSAVE and FXSAVE helpers. The boot CPU caches the CPU profile once, after it sets `XCR0`, so a context
  switch still runs no `CPUID` and no `XGETBV`, while the transfer leaves now check the area, the mask and
  the restore header. The FXSAVE fallback keeps its own module, because the probe traps on a CPU without
  XSAVE. A live differential covers 4,015 cases against the raw instructions, scrubbed areas included.
- **Smaller AlienTouch engine in size-optimized native builds:** the arm64 AOT-only engine loses 3,392 B of
  dead-stripped text at the release benchmark flags and 7,552 B at the `-Os` flags the generated Xcode project
  uses. The Android engine loses 6,024 B, and no Wasm, debug or `-O2` build grows.
  - Large or cold header helpers share one hidden weak copy instead of one static copy per translation unit.
    Its private link name keeps an app's own function from replacing it. Small per-value accessors stay inline,
    because sharing those measured slower on the frame workloads.
  - The core leaf's wire writer sits last, so it forms its own Mach-O atom and strips from apps whose host
    writes events itself.
  - The Android SDK library now links with section collection.
  - Patch traces, error codes and animation checksums don't change. The `-Os` frame runs 0.3% to 1.8% more
    instructions, and the `-Oz` frame runs 0.3% to 0.9% fewer.
- Unicode scans use in-bounds word checks before continuing long ASCII runs, with a separate entry scan for whole
  strings. Word segmentation batches ASCII letters and digits and consumes the following space when it is already
  in the loaded word.
- **Context-Parallel Ring Attention backward workspace reclamation & live 2x A100 certification:**
  Released the full BF16 layer weight slab (`w-lay`) and pre-attention RMSNorm activation (`h1`)
  prior to `ring-attn-alloc-bwd!` in `lib/ml/train_mods/cp_train_8gpu.aln` (re-casting only the
  compact `rms1+rms2+wqkv` prefix and recomputing `rms1` after `ring-attn-free-bwd!`), trimming an
  extra 122-346 MiB off long-context peak VRAM (`cp8_s64k` 12.10 GiB, `cp8_s128k` 14.08 GiB /
  -30.4% vs legacy / 1.085x vs the frozen 8x A100 PyTorch 2.8 baseline; live 2x A100-80GB CP=2
  4K-128K 1.22x-1.69x lower peak VRAM than live PyTorch 2.17 with exact byte-for-byte
  `cp-vram-accounting` match, 0 handle leaks, and 4-tool `compute-sanitizer` 0/0/0/0 across Alien
  kernels). Added optional `--live-2gpu` physical multi-GPU hardware certification mode to
  `tests/ml/llm/multi_gpu/m15_ring_attn_vram_cert_test.aln`.
- Protobuf checks the full raw-field list shape before sizing and keeps schema token spans at four bytes per token.
- Typed Alien-S adds an opt-in cached x86-64 FPU profile for relocatable objects, AArch64 FPSIMD state transfer,
  and FP environment save and restore on hosted and freestanding native targets. The integration suite checks
  transfer guards, FP operation ordering, and execution on x86-64 and AArch64. `alien-ir-verify` follows save buffers
  as values, so static, local, and sliced buffers, loops, branches, and any form of length check verify, while edited
  machine code that skips a guard does not. A module cannot import an AArch64 transfer leaf as an ordinary function.
- JPEG output from the full media Wasm bundle skips the direct encoders that always give up on Wasm. The bundle loses
  another 17,414 bytes, and a 128x128 JPEG encode needs 6% fewer instructions with the same output in the measured cases.
- PNG output no longer links the DEFLATE encoders it can't use. The filtered encoder has its own block loop again, so the
  full media Wasm bundle drops from 792,985 to 780,320 bytes. Output bytes and native instruction counts are effectively
  unchanged in the measured cases, and the web SDK audit now fails if PNG output reaches one of those encoders again.
- AlienWeb servers now build and run on Windows, static assets included. The runtime file transfer keeps the Linux contract there by reading at most 256 KiB at a time on the dirty file lane and sending each buffer through the Winsock reactor, since `TransmitFile` does not fit a readiness reactor; acceptors share one exclusive listener, asset roots may be drive paths, and request timestamps come from the portable wall clock instead of `/proc`. One live suite serves assets from 0 bytes to 20 MiB, ranges, shrinking files, killed clients and actors, and 1,000 keep-alive requests on Linux and in the Windows suite. `verified-asset-create` now refuses UNC, device and stream paths, reserved device names, names that Windows cannot hold (such as `a*b` or `trailing.`) and the root `/` on every platform.
- AlienMVC apps with static, stream or live assets start again. `mvc.app` still registered its in-memory assets below `/`, which `verified-asset-create` now refuses, so startup stopped with `asset: invalid root directory`. The apps use a root that can hold no files, and `/` stays refused.
- Hyper-dual sine keeps its four lanes unboxed and shares one large-angle reduction
  across the sine and cosine kernels. The autodiff benchmark checks allocation on
  both sine ranges and the Hessian workload.
- Raft skips full chunks of a known term in conflict searches, resolves each chunk once in replication slices,
  and builds the ordered Ready list directly when a follower catches up on commits.

- Shell timeouts accept Homebrew's `gtimeout` from a checked PATH after the usual `timeout` lookup and still refuse to run without a timer.
- **Appending to pipes on Windows:** stock Windows programs can append to a named pipe or a mailslot with `fd-open` or
  `append-file`, as Linux programs do with a FIFO. The open used to succeed and then every write failed. A local disk
  file still gets atomic appends, now also when the open truncates it. The runtime reopens the file it already has and
  not the path, so a log that is renamed during the open keeps its writer and no empty file appears at the old name. If
  Windows refuses that or cannot tell which file or what kind of file it opened, `fd-open` returns the error and never
  falls back to a seek before each write. An existing file is emptied last, after the open has the append access and a descriptor, so a
  failure before that leaves the old text alone. An append, a read-only open or a no-follow open never empties a file
  that it created itself, because another process may have written to that one already. `fd-ftruncate` now works on
  append descriptors too, also after the file was deleted.
- **Windows descriptors and actor backtraces match Linux:** Stock Windows programs can now use every `fd-open` flag.
  Opening with `O_NOFOLLOW`, `O_NONBLOCK`, the regular-file check or `O_DIRECTORY` used to fail with `ENOSYS`, which
  stopped `alien-pkg` manifests and the write-ahead log. Links report `ELOOP`, and directories open for reading and
  report `EISDIR` for writing. `fd-flock`, `fd-mmap-ro` and `fd-fsync-dir` work too. Two cases stay `ENOSYS`:
  `O_NONBLOCK` on a named pipe, whatever the other flags, and a lock on a standard descriptor. An open that fails to
  truncate keeps the contents. An unlink of a file mapped by the same process frees its name on current NTFS, as on Linux,
  while Wine refuses with `EACCES` and changes nothing, also when another thread in that process maps it at that moment
  (maps held only by another process still use `DeleteFileW`, which under Wine returns success and keeps the name until
  that map ends). An unlink of a file open for reading via a stock
  program's own descriptor frees its name at once under Wine too, and positional I/O never reaches a new file of that
  name. An uncaught error in a
  Windows actor program now prints a `Backtrace:` as on Linux; its frames are recorded when the error is raised, since
  Windows actor code has returned from them by the time it is reported. They also survive an `unwind-protect` cleanup,
  after which Linux only shows the frames outside it.
- **Linux and Windows program comparison:** [`win64_diff_driver.aln`](../tests/multi_target/win64_diff/win64_diff_driver.aln)
  builds seeded random programs for Linux and for Windows x64 at every optimization tier both support, runs the Windows
  ones under Wine and compares exit status, standard output and standard error. It groups differences by signature and
  shrinks the first case of each group. A fixed seed set runs in `make test-mt` when Wine is installed. One known
  difference stays out of that set: stock `spawn` does not work on Windows yet.
- **CI compiles the Swift, Kotlin and Java host files of the mobile SDKs and examples.** No required check covered 19 of them.
  Java and Kotlin are checked against Android 15 and the class library of Java 8. Three Swift files that need UIKit or
  SwiftUI are only parsed on Linux. A [new test](../tests/touch/host_sources_test.aln) fails for a host file that it does
  not list.
- **The mobile database SDKs build and shut down again.** `AlienDB.kt` called a function that does not exist, so no
  Android app could compile it. On iOS, shutting down one of two open databases and releasing it freed its native
  shell twice and crashed. Two new suites compile the SDK files with `kotlinc` and `swiftc`; they skip without them.
- AlienTouch resumes layout across text measurement replies, reducing repeated tree walks and row rendering while preserving requests, patches and metering.
- The pre-commit and pre-push hooks now [check the OS flash D2 pins](../tools/scripts/pre_push/check-os-d2.aln), so an edit to a
  pinned file can't land without a regenerated manifest, outer pin and normative design hash. The manifest's rows must match the
  runner's import closure, and pull requests are judged as merged. Capability enforcement also keeps the no-OpenAI Tier 3 review
  panel.
- Baseline JPEG scaled decode now handles equivalent sampling ratios, including ffmpeg's 4:4:4 and 4:2:2 output.
- **Smaller direct ARM64 [AlienTouch](touch.md) objects:** AlienPic `.text` falls by `36%` (`58,832` to `37,856` bytes)
  and the counter, feed and benchmark workloads by `36%` to `40%`, at the same frame cost (`-0.4%` to `+0.14%` executed
  instructions), with `11%` to `15%` fewer in the emitter and byte-identical traces. Failing runtime stubs return
  straight to the function's error exit, metering, allocation and arena checks exist once per module, and a complete
  fast path traps instead of repeating its test in the C runtime.
- **Standard library parity on Windows x64:** A new gate builds 41 library workloads for Linux and Windows at `-O1` and
  `-O2`, runs the Windows programs under Wine, and requires the expected exit status and last line plus identical standard
  output and standard error. It covers `sh/cwd` and `sh/abs-path` in both runtimes. The Windows path rules are public as
  the pure `sh/win-abs-path`, which works on any host. `sh/cwd` itself is unchanged, and new tests pin what it does on Linux:
  `nil` once the path of the working directory no longer exists, which includes the `/proc` directory of an ended
  process, and an error when a parent directory cannot be searched.
- **ACR on Windows:** `acr-net-uring-probe`, `acr-net-uring-shards` and `acr-net-splice` no longer raise `Expected string`.
  Windows has neither `io_uring` nor `splice`. The first two now answer `-38` and `0`, like a Linux kernel without
  `io_uring`, and `acr-net-splice` returns `nil`. Three socket suites written for the Linux reactor join the Windows
  live suite. On Apple, which has no `splice` either, `acr-net-splice` of zero bytes now returns `nil` instead of `0`, and
  no call opens a pipe first.
- **ANN and AWQ loaders in Typed Alien-S:** ANN creation, training checks, growth, index writing and load
  materialization use Typed Alien-S leaves, with index writing, load materialization and symmetric AWQ rows running as the three sealed step programs, and the AWQ and GPTQ loaders read safetensors records where
  they live instead of packing copies in C. C keeps files, allocation, threads, handles and driver calls. A
  parent-digest test covers damaged and truncated indexes, failing allocations and I/O, and a failing mock
  CUDA driver, with no change to file images, errors or driver call order, apart from ANN_SAVE on a damaged HNSW index, which now reports an error instead of writing from bad levels.
- Freestanding Wasm32 at `-O2` and `-Os` emits structured control flow for more Typed Alien-S loops, shares repeated
  trap epilogues, and forwards adjacent local writes and reads. The Wasm32 structured control-flow planner now
  takes near-linear time on nested and sequential loops and on deep joins, which a metered step count enforces. The
  Node regression suite checks seven leaf modules at both levels for Code section size bounds, which do not depend on
  the `wasm-ld` version, exact results, and traps.
- **Hopper `sm_90a` WGMMA grouped GEMM serpentine swizzle, TMA L2 hints, FA3 hoist, and FP8 autotune:**
  Added serpentine (zigzag) `GROUP_M=16` N-tile swizzle, TMA `.L2::cache_hint` (`evict_last` for A,
  `evict_normal` for B via `wgmma_isa/tma-l2`), fast shift/mask decoding for `gmr in {8, 16}`, and
  unit-scale (`alpha == 1.0f`) epilogue fast-path skip in `wgmma_standalone_gemm.aln` (0 spills,
  168 regs, 4-tool `compute-sanitizer` 0/0/0/0 on H100). Hoisted loop-invariant FP8 V-transpose
  index math and deduplicated jagged/dense range helpers in `emit_sm90a_wgmma_attn_d128.aln`,
  ratcheting `ext/ml/` raw PTX bytes down from `46,998` to `46,553`. Expanded large-shape FP8
  cuBLASLt autotuning (`lim_cnt=48`, `prewarm=4`, `probe_rep=3`) in `rt_cublaslt_fp8_leaves.aln`,
  and restored the `250e9` FMA `n_samples` boundary in `rt_cublaslt_leaves.aln` so slow large BF16
  GEMMs stay within the 800 ms plain autotuning budget contract.
- Android AAudio and Apple CoreAudio shims delegate context setup, callback telemetry, and buffer preparation to
  Typed Alien-S. Native tests cover packed channel masks, chunk offsets, and duplex accounting.
- **Zstandard workspace, small and incompressible frames:** The zero-allocation runner now decodes more one-block
  frames without entering the block stages, and reuses tables it already holds. Against the previous workspace at
  `-O2` (medians of 9 interleaved rounds, AMD EPYC 9D64, shared host):
  - Raw frames: 2.27x to 3.29x at 64 bytes to 128 KiB. Raw blocks use the SIMD byte copy.
  - Literal-only frames: 1.44x at 1 KiB and 1.14x at 4 KiB. They no longer parse the Huffman tree twice.
  - JSON frames of 128 and 200 bytes: 1.22x and 1.25x. Frames without a content size: 1.07x at 4 KiB.
  - Frames that send their own tables with a dictionary: 1.08x at 64 KiB, now 1.07x C `libzstd` 1.5.5, and 0 B of
    warm allocation where each frame used to allocate 544 B.
  - Predefined tables stay in place between frames, so a run of small frames builds them once.
  - The nine `bench/zstd` workloads moved by 0.5% or less, and small frames still trail `libzstd`: 1.38x its time at
    128 bytes and 1.89x with a dictionary.
  - A program that uses the runner shrinks at `-Os`: `.text` falls by 512 B on x86-64 and 992 B on AArch64, and Wasm32
    code by 1,166 B. Standalone `zstd/decompress` and `decompress-limits` are unchanged.
- **An audit of the mobile and web host code fixed twelve more defects.** On Android, a database now closes when its
  coroutine is cancelled, and callers of `shutdown()` and `close()` wait for the one teardown, so a new `AlienDB` can
  open it at once. Only a callback on the database thread that calls `close()` during the teardown returns before its
  end. A slow collector gets the newest live hint and the newest 16 durability losses; older losses are dropped. An
  engine error without a name reads as the new `AlienDBStatus.UNKNOWN_STATUS`, with its number in
  `AlienDBException.engineStatus`, and no longer as `CORRUPT`: an exhaustive `when` needs a branch for it. On iOS,
  `execRaw` accepts slices of a larger `Data`, and a released database ends its live-hint streams. AlienTouch on Android
  answers the system Back gesture in sheets, and Back now closes sheets, alerts and pages under every profile, also
  after a recovery. It survives running out of memory while decoding or scaling an image, and passes low memory warnings
  on. The web host no longer stays reachable after `destroy()`.
- **AlienDB Mobile reopens a migrated, synced database with its newest schema:** when a nullable column was added in a later
  log than the table's sync data, an open kept the older sync schema, so writes to the table were refused and sync with an
  upgraded device failed. The open path now replays migrations and sync data in log order, whatever order the files are
  loaded in, and shares the existing registers instead of rebuilding them. Files that the earlier behavior left behind open
  without loss.
- `make test-lib` now runs the media checks as five sections (`media_suites_a`, `media_wasm_a`, `media_suites_b`, `media_wasm_b` and `media_sdk`) instead of one section that timed out on a hosted 4-CPU machine. The sections are `--part` slices that partition the media runner, so every suite, wasm32 probe and freshness check still runs in the same modes, while `make test-media` keeps running the whole runner in one process.
- ML mobile maps weights from sealed memfds on older Linux kernels.
- Correct the mobile quickstarts and Web TypeScript import, restore Kotlin SDK compilation, and compile the AlienTouch Kit example in its bundle suite.
- **Thumbnails of large PNG photos:** a PNG that is too large to decode as a whole within the working-memory limit is now
  decoded row by row, straight into the thumbnail. PNG files of 48 megapixels work with the default 16 MiB, in all colour
  types and bit depths and with EXIF orientation, and give the same pixels as resizing the full picture. Interlaced files
  still need the memory for the whole picture.
- **PNG thumbnails above 205 KB:** with the default limits, thumbnails of PNG files over about 205 KB of compressed data were
  refused because admission charged 2,560 work units per byte. The PNG decoder now charges each compressed block before it
  builds its tables, under the same work and memory limits. Region and strip decodes use the same accounting, so small PNGs
  with several blocks are no longer refused. The fast decoder also builds the fixed tables once per stream instead of once
  per fixed block, which makes streams of many small fixed blocks about 50x cheaper to decode.
- **Windows programs use all of the vector registers at `-O2`.** The allocator only handed out `xmm0` to `xmm5` on
  Windows x64, so loops that need more lost their AVX2 and AVX-512 forms and fell back to SSE2. It now has the same 15
  registers as on Linux, which is safe because every entry from native code already saves `xmm6` to `xmm15`. Adding five
  million keys to a Count-Min sketch takes 16 ms instead of 1,024 ms. The SSE2 forms of 64-bit vector multiplies and of
  vector shifts stay in registers too, on Linux as well, instead of going through the stack.
- **Hopper `sm_90a` WGMMA grouped GEMM, FA3 D=128 barrier reduction, and cuBLASLt autotuning:**
  Upgraded `wgmma_standalone_gemm.aln` from a 3-stage TMA ring (148 KB) to a 4-stage bitwise-indexed
  ring (216 KB, `GROUP_M=16` L2 super-tile swizzle), switched consumer `mbar_empty` arrivals to
  2 warpgroup leaders (`@%p_lt0`), and added an 18 KB warp-private SMEM-staged 128-byte coalesced
  `st.global.cs.v4.b32` BF16 fast epilogue (0 spills, 4-tool `compute-sanitizer` 0/0/0/0 on H100).
  Switched Hopper FA3 D=128 (`emit_sm90a_wgmma_attn_d128*.aln`) consumer `Ke`/`Ve`/`Qe` releases to
  warpgroup leaders, ratcheting `ext/ml/` raw PTX bytes down from `47,046` to `46,998`. Enabled
  `"sm_90a"` in `sk_as_abba_eligible` and expanded `n_samples=3` in `lt_as_plain_tune_cfg` up to
  `2.5e12` FMAs across GPU architectures to reduce single-sample autotuning jitter.
- Opus packet and Ogg encoding reject overfull frames. The error reports the payload budget and, when available, the bitrate where the next payload size starts. The frame may still exceed that budget. Standalone CELT and SILK return empty bytes and keep the input encoder state on overflow.
- **Ogg Opus files start on time and keep their end:** `opus-encode-ogg` put silence in front of the audio although the encoder
  already adds its own delay, so the sound came late and ordinary playback cut the same amount from the end.
  - The added silence was 120 samples (2.5 ms at 48 kHz) in CELT files, 312 (6.5 ms) in voice files and 53 (1.1 ms) in hybrid
    files. Measured lag: CELT 120; narrowband voice 307 at 0.5 to 2 kHz; mediumband and wideband voice 312 to 313 below
    2.5 kHz; hybrid 53 at 0.5 to 5 kHz and 120 at 9 to 16 kHz. Near the top of a voice band the lag was up to about
    20 samples longer, because of the voice decoder's resampler.
  - Encode files made before this fix again from the source. Some old files still hold the delayed end after the point where
    playback stops, others only part of it or none. The oldest history checked, from 2026-12-25, already has the error, so treat every
    earlier file as affected.
  - New tests cover files that end at or near a packet border.
- **Low-bitrate Opus voice and hybrid files no longer burst into noise:** a frame that was hard to fit was sent as noise, sometimes
  many times louder than the recording. It is now quiet, and voice and hybrid frames always fit. Encode voice files of up to
  19 kbit/s and hybrid files of up to 32 kbit/s again.
- **Loud onsets in Opus voice and hybrid files no longer crackle:** a sudden loud sound could decode as a full-scale peak or as heavy
  distortion, mostly from 24 kbit/s up. Encode files with such spots again. Files without either fault come out byte for byte the same.
- **Low and high sounds in hybrid Opus files play together again:** sound above 8 kHz came 1.4 ms after the sound below it, which can
  blur attacks. Encode hybrid files again.
- **Narrowband voice Ogg files no longer play 0.1 ms early.** Nobody can hear that, so nothing needs to be done.
- **Opus music files that start with silence now start silent:** the first 10 to 50 ms held faint noise, mostly at low bitrates. Nothing
  needs to be done unless the noise disturbs you. The packets of leading silence change, and sometimes packets with sound after
  it (mostly the first 30 ms, in rare cases for seconds), nearly always with the same or a smaller error than before.
- `opus-encoder-delay` gives the delay of an Opus encoder, for programs that write their own files.
- **Opus streams can change their settings without a click:** `opus-encoder-switch` changes the bitrate, the bandwidth of music and hybrid,
  and wideband voice to hybrid and back, while the stream goes on. Until now only a new encoder could do that, and it clicked even
  for another bitrate. Changes it [can't make](audio-dsp.md) return an error. Existing files need nothing.
- **Win64 large-buffer parity test:**
  [`win64_large_buf_mem_parity_test.aln`](../tests/multi_target/platforms/win64_large_buf_mem_parity_test.aln) runs one
  program on Linux and Win64 at `-O1` and `-O2`. It allocates 3.5 GB in blocks of 16 MiB and more under a 160 MiB heap
  cap, checks unaligned byte spans and nested views across page edges, and reads and writes an 8 MiB file at many offsets.
  Both targets must print the same checksums, with peak RSS below 256 MiB when GNU `time` is installed. A Win64 linker
  without Wine still links the programs and checks that each is an AMD64 PE32+ image. Hosted CI has neither the import
  libraries nor Wine, so it checks the Linux run and the Win64 imports only. The Win64 program has run under Wine 11.22,
  not yet on real Windows.
- **Windows ACR port tests:** The Windows live suite now attacks the ports of `acr-tcp-listen-reuseport` listeners from
  a second process, and checks that a refused HTTP listener group leaves no port bound while a single listener serves.
  The hosted run fails if that attack cannot take over even a listener that set `SO_REUSEADDR` itself, which only
  Wine may skip; a plain listener never shares its exact address under enhanced socket security.
  The [ACR guide](acr.md#6-native-windows-x64-x86-64-pc-windows-msvc) says what the reuseport calls do on Windows.
- WebP photos of 12 and 48 megapixels now give thumbnails inside the default 16 MiB of working memory, native and
  Wasm. Lossy files keep three macroblock rows, lossless ones a ring of the last 1,048,456 pixels. All rows are still
  decoded, with their loop filter, alpha filter or predictor, but only the rows that the thumbnail samples are turned
  into RGB. The pixels equal a full decode with the same turn and resize. Still pictures with an `ALPH` plane, which
  had no thumbnails before, work the same way. The portable lossless decoder also
  got faster: areas of one colour are filled at once, and pictures with noisy alpha need about a quarter fewer instructions.
- Lossy WebP pictures with much detail decode faster where the kernel is missing, as in Wasm: large coefficients are read
  in registers, which makes a picture of noise about 3 times as fast at quality 95 to 100 and 1.5 times at 75. Thumbnails
  now pay 32 work units per byte of the lossy picture data, so the default limit refuses a 32 MB file of noise before it
  is decoded, while a 48-megapixel photo may take up to 10.6 MB. Full lossy decode admission also counts padded
  macroblocks and cropped pixels. PNG and WebP thumbnails share one sampler.
- The audio web test shims now run the live host and hand back what they saw, without judging it. Alien encodes
  each oracle event record, decodes the slab bytes that come back, checks the GC gate's processor counters and
  every worklet ordering log, and settles the live Studio page from its raw text. No check got weaker, and a few
  got stricter, since a missing processor name or a wrong quantum count can't pass any more.
- The ml_mobile test harness now calls its integer and void CPU kernels from Alien through typed tier slots, including
  across the two WebAssembly modules, while C keeps the binary32 returns that have to preserve signaling NaNs, plus the typed calls native sanitizer builds need to check each implementation. Alien also
  judges Wasm replays, supplies the relaxed-SIMD probe, and handles the AArch64 floating-point environment and bracketed
  scale, so the C and JavaScript harness loses 44 lines and gains exact type pins for every slot Alien calls.
- Small test gaps from recent reviews are closed: `ORDER BY` over wildcards and repeated aggregates, live query results
  of an unknown shape, a wrapped benchmark clock, malformed Swift number literals, and the visibility and exact C types
  of the Vulkan entry points that the P10 driver calls.
- **The AUv3 render decisions now live in Typed Alien-S.** A render machine in the plugin leaf module
  validates buffers, drains note-offs, applies dirty parameters and events, allocates voices and arms
  the suffix scan, while the C file keeps only what the compiler can't express yet: the public
  signatures, the callback gate, the kernel vtable calls, the buffer copies and gathering the pointers
  the machine asks for, in the order the old code read them. Behavior matches the original across
  randomized renders with failing callbacks on both architectures, and the helper costs a few hundred
  nanoseconds more per typical call because each callback now takes a round trip through the boundary.
- AlienDB Mobile `migrate-apply-plan-resumable` retains progress at rebuild checkpoints and verifies partial steps on resume.
- Markdown parsing and HTML rendering accept a leading UTF-8 BOM before the first block, including in CRLF documents.

- PNG thumbnails and `media-probe` now honour an orientation tag (`eXIf`) stored after the image data, as
  the full decode does. The search skips other chunks by length and type, inside the existing limits.
- AArch64 `alien-ir-verify` now passes `lib/acr_quic_pqc.aln`, `lib/image.aln`, and `lib/num/rational.aln` at `-O1`
  and `-O2`. The evidence producer keeps each merged multi-value epilogue's own clear instruction and never anchors a
  value to a reserved heap register. The verifier keeps names both select arms share when it renames, extends, or drops
  a name, lets only the identity-class root's checked reload name a bare tag-0 frame word, ignores only constant
  anchors that fused onto a neighbour's select, and carries a tag-test fact across an exact `and -8`. No verifier
  invariant changed. A wrong-polarity select, a stale entry root or a copy anchor offered as a root, and a heap select
  arm renamed as a raw parameter all still fail.
- **Fixed stale lists and strings after a C callback that collects:** on x86-64 and AArch64, when Alien called C and C
  called back an exported function that ran the garbage collector, a function further up the stack could be left holding
  moved objects. It then failed with a type error, crashed or read wrong values, at every optimization level. Functions
  that call C (`extern-c` or `call-c-fn`) now save all root registers where the collector scans them, at most four extra
  stack slots each, even when they keep nothing else, and reload them from there when the call returns, so code after
  the call no longer hands the collector the stale values C put back (that crashed once the same function allocated or
  called C again). `alien-ir-verify` now rejects a function that calls C without those saves. Wasm32 was not affected.
- **Zstandard compression, levels 1 to 19:** `z/compress`, `z/compress-level` and the reusable `z/CCtx` now encode complete
- **Zstandard compression, levels 1 to 19:** `compress`, `compress-level` and the reusable `CCtx` now encode complete
  RFC 8878 frames in pure Alien, with Huffman literals, FSE sequence tables, repeated tables and raw or RLE fallback at
  every level. Levels 1 to 3 use hash tables, 4 to 12 hash buckets with lookahead, and 13 to 19 rows and binary trees
  with an optimal parser from level 16. Level 0 and negative levels select 3. A warm context allocates nothing per frame
  at `-O1` and `-O2`; `-Os` still boxes 64-bit stores.
  The Huffman and FSE writers below now work on that shared context.
  `zstd-compress-par` and its variants use the same encoder, so their output bytes change and levels up to 19 are
  accepted. Decoder code is unchanged.
- **AlienDB Mobile search merges:** Budgeted merges no longer stop for good behind a clean segment that fills the budget
  by itself, and they no longer build a segment too large for the 64 MiB format when front-coded blocks shift. When the
  cheap size bound refuses a pair, the call counts the exact merged size, without building or encoding a whole
  segment. `search-merge-budgeted` moved to [`db_mobile.search_merge`](../lib/db_mobile/search_mods/search_merge.aln). An
  idle call can return the same generation with new progress in the index, so callers must keep the returned index and
  call again until `search-merge-done-p` is true. Maintenance action 12 now answers `[segments, generation, done]`, and
  the keystroke cache stays when nothing merged.
- AlienDB Mobile live queries now report a change only when the visible result changed, so Web
  subscriptions emit fewer `update` events. Callers of the raw subscription check read the current
  snapshot LSN from every successful answer, and clear a shown error on its status, not on the change
  flag.
- The native, duplex, and plugin audio shim suites no longer check in C test bridges. Their kernel
  wrappers, platform mocks, and race pthreads now run in Pure-Alien `--lib` bridges, with Typed
  Alien-S atomics keeping cross-thread flags visible to ThreadSanitizer. Each runner generates only
  the public-header boundary, so layout assertions and production static inlines keep every mode's
  defines and instrumentation.
- The [AlienOS web glue audit](reports/alien-os-web-glue-audit-2026-12-26.md) inventories all 28 `.mjs` files and records
  why none of the candidates it prototyped or screened through the current bridges avoids a bigger or slower page.
- **Dual-arch Pure-Alien 60-cell Llama-3 inference suite (A100 `sm_80` + H100 `sm_90a`):** Added 38 dual-arch
  `--caps none` Pure-Alien PTX kernels under `bench/ml/infer/` (core, overlapped `cp.async.cg` FP32 FlashAttention
  and Split-K GEMM, and `prmt.b32` + `ldmatrix` W8A16 TC engines; 118 `sm_80` / 151 `sm_90a` combined with Wave A/B),
  plus a 60-cell driver, evidence-backed fail-closed `-O1`/`-O2` collector, and 4-part certifier
  (`tests/ml/gpu/hopper/test_h100_infer_pure_aln_cert.aln`). Paired 3-pair ABBA sweeps vs PyTorch 2.11.0 fastest mode
  score **58W/2T/0L** (`60/60` strictly faster, `1.0122x..7.3945x`) on A100 and **45W/13T/2L** (`53/60` strictly
  faster, `0.9276x..9.8138x`; zero losses on BF16, FP32, and W4A16) on H100, with Gate S `0` spills (`ptxas` 12.8
  and 13.0), 4-tool unmasked `compute-sanitizer` `0/0/0/0` across all `38/38` verified kernels, `4/4` CUDA `719`
  device traps, and `7/7` shared-weight parity on both GPUs ([certification report](reports/alien-h100-infer-60-pure-aln.md)).
- **Media permit gate in Typed Alien-S:** The fenced seqlock, permit validation, and ring state now export
  the same C ABI from Typed Alien-S, while the remaining C covers only callbacks and kernels. Produce plus
  consume runs about 4.2x faster at 960 frames because block moves and scrubs use portable v128.
- The Linux periodic audio harness builds with Clang 23 RealtimeSanitizer again. Its `[[clang::nonblocking]]`
  attribute sat before the declaration, where Clang 23 refuses a function-type attribute, so the harness now puts
  it after the parameter list. Plain Clang and GCC objects stay byte-identical, while the sanitizer run passes the
  real kernels and still catches a callback that calls `malloc`.
- The Android and Apple audio certification smoke harnesses now get their signal, 512-frame parity plan,
  block formatting, render energy, `--w3-size` parsing, and frame-pointer backtrace verdicts from one
  shared Typed Alien-S leaf module. C keeps only the kernel function-pointer tables, the callee-saved
  sentinel and hostile FPCR/FPSR assembly, SDK calls, and `main`, because Typed Alien-S has no indirect
  calls, floating-point control registers, or exported entry point yet. The hostile window still spans
  only checked kernel calls and block captures, and a new differential harness checks the leaves against
  the original formulas on 44,131 cases.
- The Apple mobile ML footprint gate now selects each profile with linker roots from the Alien size report, which
  checks those roots against the headers on every host. Only its main stays in C, at 11 lines rather than 68, and the
  timing adapter gained struct width assertions beside its offset assertions.
- **Typed Alien-S loops and SIMD:** freestanding `-O2` leaves check slice bounds once before an eligible loop instead of on
  every iteration (64x64 `f32` matrix multiply runs 1.6x faster than `-O1`), with traps, floating-point flags and exceptions
  unchanged. [Portable `v128` intrinsics](alien-s.md) now cover splat, unpack, shuffle, pack, lane and widening-multiply
  operations on x86-64, AArch64 and Wasm32.
- **Faster pure-Alien Zstd sequence decompression (`lib/compressors_mods/zstd_seq.aln`):** On x86-64 (11-round pinned
  interleaved medians on EPYC 9D25), pure-Alien Zstd decompression gains +14.0% on `zstd-19-binary`, +7.2% on
  `int64_col_l3_nocheck`, +3.7% on 9,000-row literal-heavy SQL (`zstd -1`), and +3.3% on `huff_heavy_l1_nocheck`, while
  preserving single-block raw/RLE stateless latency and allocation parity (`1.00x`). `seq-u8-fast` adds a fused
  straight-line `a == 8, v == 1, l > 0, l + m <= 8` single-`u64` fast path and a portable `0 <= l <= 8`
  `emit-dist8-u64` emitter (keeping `l == 0, dist == 8, m <= 24` inline), `direct-exec-seqs-core` verifies active FSE
  state ranges `[0 .. 1 << ll-lg)` and `[768 .. 768 + (1 << ml-lg))` extra-bit-free once per block before routing
  `2 * count < ll <= 5 * count`, `count >= 7168` blocks into `seq-u8-fast`, and `seq-u8-lit` adds a 256-byte inline
  literal copy (`4x vmovdqu64`) while decoding all `meb >= 0` and `m <= 32` match copies inline. Measured standalone
  `zstd/decompress` and `zstd/decompress-limits` `-Os` sizes strictly shrink below base across all three targets:
  x86-64 `.text` -480 B / -416 B (bin -8 B), AArch64 `.text` -64 B (bin -40 B), and compact stripped Wasm32 -61 B; warm workspace
  allocation stays 0 B/iter at `-O1`/`-O2` (and exact base parity at `-Os`), and Lean extraction (`zstd` and
  `zstd-checked`) remains byte-identical.
- **Windows DLL exports:** a `--target win64 --lib` object now carries `-export:` directives in a `.drectve`
  section, so `link.exe /dll` and `lld-link /dll` export the lifecycle entries and every `export-c` symbol with
  no `/export:` flags and no `.def` file. Both linkers used to succeed and export nothing, which meant
  `--link-shared` produced an empty DLL unless you passed the exports yourself. Runtime symbols stay local,
  program objects and the ELF, Mach-O and Wasm outputs do not change by a byte, and CI now links and runs DLL
  hosts with both linkers at `-O1` and `-O2`.
- The Oboe comparator now validates callbacks and zeroes output with the same Typed Alien-S leaves as the AAudio
  core, so its C++ copy of that logic is gone. Its constructor resolves those shared-library calls on the control
  thread, because a lazily linked application would otherwise leave that work to the first real-time callback. The
  host itself stays C++ because Oboe hands it virtual classes to derive from, and an audit of the two floating-point
  headers confirmed they still need the planned hosted `fp-env-enter!` and `isa-dispatch` forms.
- **LZ4 decompression is 1.30x faster by geometric mean** across 64 KiB and 1 MiB source, JSON, binary and
  match-heavy blocks at `-O2`, with smaller standalone decompress binaries on x86-64, AArch64 and compact Wasm32.
  The output size estimator now samples a compressed prefix that scales with the input instead of parsing small
  blocks twice (2.34x and 2.18x on 64 KiB source and JSON), the fast loop keeps 15 to 48 byte literal runs inline,
  and the cold path drops its byte-at-a-time overlap loop. Compression output is unchanged, and the decoder still
  trails C liblz4 in-process (0.59x by geometric mean), so that gap stays Active WIP.
- **JS boundary benchmark in Alien:** The touch runner now owns the workload table, argument checks, statistics and JSON report for the JavaScript arms, and a Typed Alien-S leaf formats the addon error messages. The worker keeps the JavaScript the clock covers, so the measured frames and their patch hashes stay the same, while the addon loses its unused bytecode entry points and the self-check now covers every JS workload against the native patch.
- **120 Hz animation benchmark in Alien:** Counts, statistics and the JSON report now come from `anim_bench.aln` over the shared engine statistics, while C keeps only the timed ticks and the seeding whose configs pass by value. Over a deterministic clock the report is byte-identical to the C driver's, the timed loop has the same instructions (the few setup instructions between the first clock read and the loop differ by compiler), and the touch bench self-check now runs the benchmark for real, under UBSan and against planted clock faults instead of only compiling it.
- The JNI leaf suite runs as eight sequential shards under the directory runner, which took the filtered
  four-job runner from `143` to `37` seconds here (`3.9x`), with the same 224 mutants and every target,
  sanitizer, Valgrind, JVM and version-script leg. Running the suite file directly still does everything in
  the original order. Valgrind no longer inherits an unreachable debuginfod server, and the unit driver now
  sequences a slot operation before it prints the result, so gcc and clang agree.

- Generated Kotlin now runs `AlienTurnRunner` on `ReentrantLock` conditions instead of `java.lang.Object` casts, so apps compile cleanly with `kotlinc -Werror`; a new probe pins queued close, job errors, and interruption.
- **Windows x64 ACR subprocesses and links:** ACR programs on Windows now run `sys-exec`, `proc-spawn`, `proc-write`,
  `proc-read-line`, `proc-wait` and `sys-readlink` on the dirty I/O pool without blocking a scheduler. Bare program names
  resolve only in the system directory, batch files are refused, `..` after a link leaves the directory it leads to,
  children inherit only their standard handles, and killed actors have their children reaped off the scheduler. See
  [Windows processes and links](acr.md) and the [live suite](../tests/acr/win64/win64_subproc.aln).
- Test probes now see what the ABI leaves to the callee, the Wasm AOT build refuses a linked gesture leaf from its linker map, and the Typed Alien-S guide documents the one integer-to-pointer return, alongside smaller cleanup, skip-reporting and boundary cases from recent reviews.
- The development push hub now holds its connection limits under a flood: it takes one socket at a time on the default backend (the opt-in io_uring reactor prefetches below it, pausing at 128 queued descriptors without that being a hard bound), closes the oldest unauthenticated one first and keeps counting it until its worker lets go, and queues broadcasts behind SYNC in a bounded per-client queue so a clogged client cannot freeze the hub or miss a frame it should have had.
- **Faster Zstd Huffman/FSE table build and literal decoding:** Replaced the 10-arg 56-bit reservoir finisher with a 6-GPR-arg pure-fixnum single-pass `u8-fin-u56` leaf, added a 4-GPR-arg 1-symbol/iter `weight-tail-wksp` leaf with `rem >= 24` fast-loop draining, folded rank zeroing and `(0, 0)` zero-pair skips into `sum-and-ranks-wksp`, switched `decode-quad-x1-5` to eager `u16` pair stores (freeing 4 GPRs in `quad4-x1-cnt`) and `decode-lane-x1-5` to pure-fixnum `u32` packing, simplified `normalized-fast-sc` to pure fixnum shifts, and branchlessly computed `cbase` in `transitions-len-1280-disj`. Speeds up Huffman-heavy and multi-block decompression (`zstd-19-text` +3.1%, `match_heavy_l3` +2.4%, `source_l9` +1.7%, `pages_64k_l3` +1.5%, `dict_4k_l3` +1.4%, `zstd-19-json` +1.0%, `int64_col_l3` +1.0%, `json_l3` +0.8%, with `source_l3_nocheck` at -1.0% / still 1.11x C) with `0 B/iter` warm allocation at `-O1`/`-O2` and byte-identical Lean extractions. Standalone `zstd/decompress` and `zstd/decompress-limits` binaries shrink across x86-64 (-24 B to -32 B), AArch64 (-24 B to -192 B), and Wasm32 (-159 B to -181 B at `-Os`, -859 B stripped `-O2`); unpadded `--out-obj` `.text` shrinks on AArch64 `-Os` (-48 B) and grows modestly on x86-64 (`-Os` +64/+160 B, `-O1` +1,184/+1,216 B, `-O2` +1,184/+1,472 B) and AArch64 `-O1` (+880 B).
- The Linux audio RT drivers now build their kernel and fake-kernel vtables in Alien, and the periodic probe's sample loop runs as an Alien-S leaf while the driver resolves the interposer hooks itself. Plain C keeps only what the checks depend on: the fortified probes whose rewriting differs between Clang and GCC, the static-wrapper include, and the allocating callback on the audio thread. Rendered output hashes are unchanged.
- The NEON parity, full Metal, ViT split-K guard, Q8 quantizer and mock CUDA test drivers now hold their own
  wiring in Alien, and five checked-in C and Objective-C bridges (375 lines) are gone. Each runner compiles the
  headers under test with its own compiler, target, warnings and sanitizers and exposes them through a generated
  table that also pins every signature, so a header change breaks the build instead of quietly changing a call.
  The checks themselves didn't move. What differs is narrower: macOS still compiles the Metal table as
  Objective-C with ARC, a cross compiler without target libc headers now falls back to clang instead of failing,
  and the drivers take their tools from the shared harness, so an invalid `CC` is an error. The ThreadSanitizer
  stress bridges and the C++ Metal shading language emulator stay as they are, because the first needs
  instrumented atomics and the second compiles the production shader text itself.
- Typed Alien-S now records why the two freestanding footprint entries and the AArch64 EL0 entry stay assembly. The
  compiler has no bare `_start`, interior-label, or stackless transfer form, and the closest leaves miss the audited
  bytes, stack, and symbols, so no check was weakened to force a conversion.
- Malformed TBE requests name the verb and the argument count or field that is wrong again, instead of the generic
  "bad TBE_* args" the leaf port in dd231e5ec3 left behind. `TBE_FWD` and `TBE_QUANT_FWD` still answer only `bad <verb> args`
  for a bad field in a request with the right count, and for a wrong count inside `BATCH_INLINE`.
- **ML plan code:** Bind the kernels of both CUDA plan modules from one static table, build both AdamW descriptors with one leaf,
  free a plan through one path after every `PLAN_CREATE` failure, and drop parsers and error code without callers (201 fewer C/H
  lines). `tests/ml/ffi/cuda_leaves/m18_plan_traces_fs_test.aln` compares launches, parameters, uploads, errors and state of plan
  verbs, `PLAN_CREATE` and `PLAN_RUN` with the previous C.
- Moved the jagged attention, HSTU and LayerNorm CUDA verbs of the ML runtime to Typed Alien-S call frames
  (`ext/ml/rt_cuda_jagged_attn.h`): one planner leaf validates each request, one leaf queues its driver calls, and a
  single C executor submits them. The Tensor Core launchers share one kernel table (`ext/ml/rt_cuda_jagged_bmm_attn.h`),
  and kernels that no verb launches lost their C wrappers. Driver calls, errors, `errno` and FP exception flags match the
  previous C in `tests/ml/ffi/cuda_leaves/m18_jagged_frames_fs_test.aln`: random and single faults of 90 requests, and
  requests at each limit of the planners.
- The Windows runtime can now be measured against Linux instead of only tested for correctness. One
  26-measurement program builds unchanged for both systems, with actors and with the stock runtime, and a
  manual workflow runs it on hosted machines and ranks Windows time over Linux time. No number can fail
  that workflow, and calls a runtime lacks appear as named skips rather than disappearing.
- Fixed every AArch64 `--lib --emit-lib-rt`, which had begun failing with `Expected pair` while resolving the
  runtime's hidden globals. The compiler now tells a dotted global record from a symbol tuple before it measures
  either one, and its list counter stops at an improper tail instead of assuming `nil`.

- Hosted `--lib` exports can now take C structs by value on x86-64 SysV and AArch64 AAPCS64, including a
  128-byte struct between pointer and integer arguments in a function that also calls back into C. A small
  adapter decodes the exact C signature and then calls the ordinary hosted trampoline, so GC, threads,
  reentrancy and `:on-error` keep their usual behavior; struct returns still require `--freestanding`.

- Android native libraries now export only their JNI names, plus `am_jni_register_aot_vtable` from the APK
  library the CLI builds itself, so the linker can finally drop what the JNI surface
  never reaches. The packed touch library also carries its app again, because its CMake never defined the embed
  flag and section garbage collection had removed the whole object. Against stub Bionic libraries, stripped
  sizes fell 18.9% for packed touch (206,192 to 167,248 B, counting the app the old build dropped), 13.4% for
  the release APK library (270,128 to 233,856 B stripped, and nothing stripped it before, so 301,632 B used
  to ship), 6.0% for db_mobile core (1,660,408 to 1,560,424 B) and 6.0% for media decode (992,872 to
  932,936 B), while every JNI name and the debug hot-reload surface stayed. A packed app now attaches
  through `bindEmbeddedAot()`, and a release APK build strips what it ships with `llvm-strip` and publishes
  `libalien_touch_jni.so.unstripped` beside the APK for crash symbolication.
- The three Android packagers now read the library the linker wrote, and stop if a segment doesn't fit 16 KiB pages, the
  stack is executable, the section headers or their names are missing, a dynamic hash table is unusable, or the library
  exports an unexpected name ([`android_so`](../lib/binary_mods/android_so.aln)). They keep a refused library under another name.
  A debug APK built over a release one no longer leaves the release's unstripped library beside it, also when both builds
  run at once. A release whose files can't be staged says what is in the way.
- AArch64 `-O2` programs no longer allocate a closure per iteration for a local lambda that never escapes, matching
  x86-64. Bounds checks on a plain vector's window inside a loop now merge again, and 8-lane `f32` copy loops keep their
  paired 128-bit code on Wasm32.
- On AArch64 the register allocator now keeps values in place on the way from an unrolled loop into its remainder loop
  when some loop variables restart from a constant there. A 14-variable test loop needs 1 register move instead of 5.
- Fixed zstd decoding of Huffman literals that start 256 MiB or more into the input. They were rejected as corrupt.
- `alien-ir-verify --ct-leaf` accepts the tag branch of a hardware AEAD leaf only in reviewed builds, by SHA-256, for the
  three AArch64 leaves and for four of the seven x86-64 ones; the self-test names the other three. The range checks in
  the AVX2 NTT leaves need a policy that names the leaf and its limits, and `--ct-check` prints those limits when secret
  lanes reach the NTT builtins.
- `alien-ir-verify --ct-leaf --open-paths` is a new aid for the review of the x86-64 AES-256-GCM-SIV and AVX2
  ChaCha20-Poly1305 leaves. On every path of an open it checks that one comparison of the whole tag decides the result
  and that a mismatch zeroes output that was already written. It accepts only the 128 instruction forms that these
  leaves have. It does not check that the compared value is the right tag; that rests on the pins, review and tests.
- `alien-ir-verify` no longer rejects valid AArch64 code that builds large constants with `movk`.
- **Smaller RecSys example binaries:** `train_dlrm` is `18%` smaller (`2,487,232` to `2,045,328` bytes) and
  `serve_recsys` is `10%` smaller (`2,312,312` to `2,089,096` bytes), with identical training output. DLRM programs can
  now evaluate with `ml.recsys/dlrm-eval` and save with `ml.ckpt/safetensors-save-with`, which leave out the attention,
  normalization and audio kernels that `ml.ops/ml-eval-pure` links. When no daemon is prebuilt, `serve_recsys` builds
  it in an `alien-run` child, so the server no longer contains the build tooling.
- **ML CPU decode burst and W7 daemon hardening:** Eliminate per-step daemon decode RPC overhead in
  `lib/ml/serve_mods/{infer_engine,spec_fast}.aln`, `lib/ml/plan_mods/static_plan.aln`, and
  `lib/ml/models_mods/hf_gpt2.aln` via donated BATCH_INLINE verify descriptors, `!strbuf`-formatted
  `PLAN_DECODE_GREEDY`, lazy scalar GPT-2 inputs/cached causal SDPA constants, and adaptive greedy
  CPU decode bursts on both the FP32 and quantized arms (`burst-target-ms = 10000`,
  `burst-max-k = 32`). Growth at most doubles per measured chunk (`1 -> 2 -> 4 -> ... -> 32`) and
  step 0 of each burst can shrink its own tail, which bounds expected RPC time without promising
  that a spike inside an RPC already sent stays under the timeout. The bursts also get
  pre-reservation eligibility and KV safety preflights, partial-tail/fallback non-retry, `[0, vocab)`
  EOS filtering with unwind-safe descriptor cleanup, live RPC, slow-latency, and spike coverage in
  `tests/ml/llm/m14_spec_fast_kv_commit_test.aln`, and invalid-separator batch-ref coverage in
  `tests/ml/runtime_leaves/m18_w7_rt_daemon_fs_test.aln`.
- **Smaller compiler:** The x86-64 compiler host drops unreachable trap pauses and generic loop padding, cutting its text by about 0.7% with byte-identical user output and intact fatal backtraces.
- Documented why the Web AudioWorklet code in [`ext/audio_rt/web/`](../ext/audio_rt/web/README.md) stays JavaScript
- **Win64 file, environment, and clock parity:**
  - `sys-readdir` returned `nil` for every directory in stock Win64 programs. It and `sys-readdir-result` now list the
    directory.
  - `sys-rename-noreplace`, exclusive `fd-open`, `fd-unlinkat` with `AT_REMOVEDIR`, `fd-fstat`, `fd-fstatat`,
    `fd-pread`, `fd-pwrite`, `fd-ftruncate`, `fd-fsync`, and `fd-fdatasync` work instead of returning `-38`.
  - Paths resolve `.`, `..`, and trailing separators as on Linux. Win32 folds them as text, so removals, renames, and
    writes could act on another file when a component was missing or a link. Names that Win32 would change, such as
    `file.` and `file::$DATA`, are refused. Renaming a directory onto a file no longer deletes the file.
  - Exclusive creation never follows a link, removal acts on a link itself, and read-only files can be removed or
    replaced. Positional I/O uses its own file object, so host threads of a library can mix it with sequential I/O on
    one descriptor, and an append-only descriptor always appends.
  - `fd-fsync` and `fd-fdatasync` return an error instead of `0` when Windows refuses the flush. `fd-fsync-dir`
    reports `-38` instead of `-13`.
  - A path whose full form passes the classic Win32 length limit gets a verbatim prefix. Sleeps and poll timeouts no
    longer round down or wrap, `ALIEN_MAX_HEAP` applies, and more Win32 errors map to their POSIX codes.
  - The Win64 ACR runtime gains `sys-readdir-result`, `sys-rename-noreplace`, `fd-fsync`, and exclusive
    `fd-open`. Its stat calls now agree with stock ones on links, read-only directories, and files that refuse to open.
  - [`win64_fs_parity_test.aln`](../tests/multi_target/platforms/win64_fs_parity_test.aln) requires the same output from
    one program on Linux and Win64.
- **Win64 web and network parity test:** One program for the HTTP, HPACK, DNS, WebSocket, URI, JWT and CORS libraries and
  one for live ACR HTTP/1.1, HTTP/2 and WebSocket loopback print the same bytes on Linux and, under Wine, on Win64.
  [`win64_web_net_parity_test.aln`](../tests/multi_target/platforms/win64_web_net_parity_test.aln) links stock and ACR
  programs under their separate contracts, and checks the COFF objects on machines without Wine too.
- Self-tail loops now keep [`u64`](designs/compiler/alien-u64-design.md) parameters in raw 64-bit registers at any
  number of parameters and blocks, on every target and at `-Os`. Before, loops above 32 AIR blocks boxed high-bit values
  on every iteration unless the source masked them to 60 bits. The caller-buffer Inflate kernels drop those masks and run
  about 3% faster on x86-64 than the masked code, and about 1.6x faster than unmasked code on the old compiler.
- Fixed a compiler crash on `u64` shifts by a constant of `2^60` or more.
- **Faster diff and 3-way merge, with lower peak memory on distinct lines:** Myers, patience, GNU and merge
  paths on 100,000-line files run `1.7x` to `2.1x` faster, and unified formatting runs `1.14x` faster. Compact
  Wasm32 peak memory on 20,000 unique lines falls from `96` to `72` pages for unified formatting and from `192`
  to `104` pages for Myers, patience and GNU, while an 18,000-line block swap falls from `224` to `144` pages
  for patience and GNU and from `112` to `72` pages for patience unified formatting. Interner tables now grow
  with distinct content, patience anchors are bounded by the smaller side, and the fast unified path checks
  `max-lines` before it builds offset vectors. Repetitive short-token cycles aren't a uniform win, because
  Myers runs `0.815x..1.067x` and unified formatting runs `0.938x..0.954x` there. A representative stripped
  `-Os` program is `1.1%` smaller natively and `4.3%` smaller as compact Wasm32.
- **Faster BM25 Boolean and single-term search, exact scores:** common single-term top-10 runs about `1.5x` faster,
  and Boolean AND, parsed OR/AND and NOT run `1.4x` to `1.5x` faster in pinned interleaved A/B. Boolean terms now
  merge directly from the flat posting arrays, while a multi-term `QTerm` clause still sums its own terms first, so
  doc ids, order and f64 score bits do not change. Filtered single-term queries keep their own tight scalar loop
  and stay at or above parity, instead of paying for the unfiltered reject leaf they cannot use.
- The audio C shims no longer carry checked-in copies of their Typed Alien-S leaf prototypes. Each build generates
  `adsp_native_leaf_s.h`, `adsp_shim_leaf_s.h`, `adsp_plugin_leaf_s.h` and `adsp_interpose_s.h` with `--emit-header`
  beside the object it links, so the declarations can't drift from the leaves. The Windows shims keep their inline
  leaf copies in their own headers, behind macros only their own C files define, and the standalone Linux
  interposer keeps its copies in its C file, below the line that disables fortification. Every compiled shim
  object is byte-identical at `-O2`, after normalizing the four-byte COFF timestamp on Clang MinGW.
  Its parity test compiles that whole standalone file, so an inactive copy can't stand in for the leaves it ships.
- `sh/cwd` and `sh/abs-path` now understand the Windows spellings the operating system returns, such as a drive
  root or a share, while a drive spelling stays an ordinary relative name on POSIX. Reading the environment also
  keeps the names an operating system hands out, so UTF-8 names, `ProgramFiles(x86)` and a per-drive `=C:` read
  back, and records without an `=` no longer make the parser quadratic. A new suite runs the same console, argument
  and environment child on Linux and Windows in both runtimes. It pins the runtime gaps it found, the largest being
  that `lib/sh` still cannot read the environment on Windows.
- Dynamic embedding tables (`DYN_EMB_*`) are now managed by Typed Alien-S leaves: hash table, LRU and LFU eviction,
  row init, planning and stats. Results on valid tables are bit-identical, except that the payload and sign of a NaN may
  differ. Most lookups are faster, and most damage to a table entry is now refused with `ERR_INVALID_ARG`.
- **Training VRAM:** Reduce the static arena with split master weights, lifetime-based workspace reuse and smaller
  FP8 buffers. Preserve exact FP32 bits at BF16 midpoint ties, reject shared-region size overflow, and check W1-W4
  planner sizes against fresh typed Lean extraction.
- **A Windows x64 guide that a test keeps honest:** [`docs/windows.md`](windows.md) now holds the whole story in one place, from cross-compiling on Linux and linking with `link.exe` or `lld-link` to what each runtime supports. Actors and sockets need `--acr`, because stock actor threads don't run on Windows, and neither runtime can start a subprocess. A new suite extracts the guide's commands, runs the Linux and Wine ones, checks the Windows link lines against the workflows that run them, and compiles a probe for each group of runtime features under both runtimes.
- **ML runtime daemon request path in Typed Alien-S:** Argument and state checks of the control verbs, their error replies,
  `KERNEL_LOAD` checks and the whole `KERNEL_LIST` reply now come from the daemon leaves, and request parsers read the
  tokens in place instead of copying them. This removes about 320 lines of C from `ext/ml/alien_ml_rt.c`. Replies are
  unchanged, `INFO` runs about 40% fewer instructions, and the kernel verbs need about 27 KB less stack.
- **Gate A engine suites in pure Alien:** `bench/ml/serve_scale/gate_a_engine.aln` now runs smoke's C-ABI half,
  the Llama smoke, routing, the adversarial sampler and negative ABI suite, and the isolated routing, sanitizer
  and collective-timeout subtests on the raw frozen C ABI, so `gate_a_oracle.py` drops 672 lines and keeps the
  driver, tokenizer, PyTorch reference and the BF16 and AWQ suites. The driver tokenizes for them before their
  engine opens, copies the library under test to a private file and hashes that copy, and compute-sanitizer now
  instruments the engine program directly. A mock-library test in `make test-ml-serve` pins the Python call
  logs, descriptor checksums included, and plants a defect for each check, with no GPU. This isn't a new
  certification result, because the program hasn't run on a GPU host.
- `(f64 x)` on a multi-value return slot that the callee body proves to be a fixnum now converts inline at `-O1`,
  `-Os`, and `-O2` on every target, instead of calling the generic conversion that links the string-to-number parser.
  String, BigInt, mixed and unproven slots keep the full conversion. The AlienBrowser cold web module no longer links
  the parser or the generic `+`, `-` and `*` helpers.
- `alien-run` also refuses scripts that hold only `defstruct`, `newtype`, `trait` or `impl` declarations and helper functions.
  They exited 0 without running anything.
- The native Windows host tools have a [Wine parity suite](multi-target.md#native-windows-x64-host-build)
  for formatting, compilation, and script execution. It checks the package manifest and current build inputs
  before reusing any Windows binaries.
- **Native Windows host CI:** a manual and `win-host-live-*` workflow cross-builds the Windows tools, verifies their manifest, and runs a 43-check suite against the real tools on hosted Windows. It links the tools and their programs with both MSVC `link.exe` and `lld-link.exe`. The tools themselves still have no real-Windows result until that workflow runs.
- **Native Windows x64 tools:** `make windows-host` cross-builds `alien.exe`, `alien-run.exe`, `alien-fmt.exe` and
  `alien-compiler.exe`. They have run only under Wine 11.22. There the native compiler wrote the same objects as the cross
  compiler for 1,713 of 2,050 library modules and refused 336 whose macros it cannot evaluate. No package is
  published yet. See the [host guide](multi-target.md#native-windows-x64-host-build).
- **Windows command lines are checked against Linux:**
  [`win64_cli_flags_errors_parity_test.aln`](../tests/multi_target/platforms/win64_cli_flags_errors_parity_test.aln) runs
  seven tools and the native compiler on both hosts with the same bad flags, unreadable or malformed files, CRLF sources,
  JSON diagnostics, script exit codes and awkward arguments, and compares status and output. It also records where the
  Windows drivers differ on purpose: `alien.exe` exits 2 on a usage error where Linux exits 1, has no `--json`, and
  refuses a repeated option. Without Wine the Linux half still runs and the rest is a visible skip. `--require-wine`,
  `--no-skip` and a local `ALIEN_NO_SKIP=1` turn that into a failure. Only on hosted runners, which set `CI=true` and have
  no Wine, it stays a skip under `ALIEN_NO_SKIP=1`. A tool variable that is set but unusable fails the suite, and so does a
  Wine server that does not stop, whose private prefix is then kept and named.
- **AlienDB Mobile native tests:** Moved most of the seven C shims of the store, engine, POSIX-fault and white-box suites to Alien, from 1,285 to 467 lines, including planted memory faults that ASan, Memcheck and an alignment check must report. One [ABI table](../tests/db_mobile/c_core/adm_abi.aln) of layouts and constants is checked against the C headers, and the concurrent callers and the mock engine run on real threads under ASan, TSan and Valgrind.
- **Stock Windows x64 runtime fixes, checked live under Wine:**
  - Fixed memory corruption in actor mailboxes: unmapping one 4 KiB message page released its whole 64 KiB block, so
    a mailbox with more than 2,048 queued messages could read freed memory. `munmap` on Windows now keeps the other
    pages of a block and releases the block with its last page, in any order, so no address space stays reserved.
  - `ALIEN_NODE_COOKIE` was ignored, so `node-connect` could never authenticate; it is now read as UTF-8, and
    library shutdown wipes the cached copy.
  - At shutdown and after a failed init, a Windows library now frees its cached actor messages, where 64 KiB stayed
    behind, and closes its connections to peer nodes, which stayed open.
  - `tests/multi_target/platforms/win64_stock_live_test.aln` compares a stock program on Linux and Windows x64.
- Programs that use `self`, `recv` or `make-pid` without calling a closure failed to compile to an object for Linux,
  Android, Windows and macOS in the default object mode (`undefined intra-text branch target: rt_err_arity_clo`).
  `--lib`, `--acr`, iOS and executables were not affected.
- Fixed incremental [`--xao-cache`](internals.md) builds of programs that use AlienMVC. Exported `newtype`s and types
  that only a macro's helpers name now reach other units, and a struct with an `i64-vec` field before a list field links.
  A generic `data` constructor may be called at a type that promises an effect, such as one holding a `!pure` callback,
  because its unit publishes a proof that it only stores its arguments. User functions and overrides of a constructor
  are still refused. A `match` binder now always has the field type the `data` declaration gives. Before, a program could
  replace the field's accessor and read an integer as a string.
- AArch64 ELF objects now enforce cross-module Typed Alien-S signatures with a real unreachable `JUMP26` branch in
  each calling leaf, matching Mach-O, because older LLD releases discard `R_AARCH64_NONE` and would link a mismatched
  slice. The compiler also got slightly smaller, while its multi-target checks now track the current SHA probe,
  512-node Apple message slab cache, scheduled carry chains, odd callee-saved pairing, and `--as-needed` shared links.
- `num.rational` now honours its digit limit at the edge: `1e-64` at limit 64 no longer returns a 65-digit denominator, while `5e-64` stays legal because reduction brings it back inside, and a literal with two full components is no longer refused for its separator. Literal text may run to four times the digit limit plus 64 characters.
- **Faster compiles, same output:** The compiler executes about 7% fewer branches on the WebP-only AArch64 library and
  about 6% fewer on the leaf C-ABI library, with byte-identical objects. AArch64 opcode dispatch now tests the most frequent opcodes
  first, branch-tail deduplication rejects functions without a repeated tail in one scan, `ldp`/`stp` pairing skips its
  frame analysis when no adjacent pair exists, and leaf interval analysis does one lookup per map read.
- The ML runtime's `guard` and `dlopen` suites now check what a `fork()` child does with inherited locks, counts, tables and
  registries, and which libraries stay mapped after `dlclose`. They catch 31 planted faults that they missed before.
- Extended the clean-room Lean 4.36.0 x86-64 translation validation model to 108 Tier-1 opcodes by adding
  `cmpRM64` (`0x3B` reg-mem 64-bit compare across all 7 disp0/disp8/disp32/SIB/REX forms, with non-equal,
  equality, and nonzero-displacement semantic theorems plus positive/negative mutants) and upgraded
  `X64{Syntax,Decode,Encode,Sem,Bridge}.lean` from `debt:unbound-tv` to `pinned-model`
  (`pinned:tv_x86_model_test`) via [`tests/tv/tv_x86_model_test.aln`](../tests/tv/tv_x86_model_test.aln) wired
  unconditionally into `make verify-tv-x86` (Leg 1B live `xa-emit-elf-packed` compiler-vs-model differential
  with 3 byte-mutation + swapped-operand + equal + nonzero-displacement controls, Leg 2 52 pos / 8 neg + 7/7
  `objdump`, Leg 3C `rtClosure=true` + literal Tier-1/Tier-2 `.cmpRM64` decode check, and Leg 4 44-vector physical x86-64 CPU parity
  with 30 EFLAGS checks). Added x86-64 `as --64` / `objdump` capability preflight directly inside
  `tools/ir_verify/xa_irv_core.aln` across every candidate binary path in search order so broken or non-x86-64
  binaries fall through to working tools on `PATH` and non-x86-64 hosts skip only the binutils comparison leg
  while still running all binutils-independent byte checks.
- **x86-64 Adler-32 NMAX chunk caps:** Raised `rt_adler32_hw` outer-loop modulo-65521 deferral caps to provable unsigned 32-bit NMAX limits (VNNI 48 -> 86, AVX2 128 -> 173, SSSE3 128 -> 347), lifting AVX-512 VNNI throughput +15.4% at 64 KiB (+13.5% at 1 MiB) and SSSE3 +10.0% with +0 B code size.
- **Training arena C diet:** Deleted the dead internal `at_arena_manifest.h` C wrappers. The Typed Alien-S arena leaves already own the 672-byte sublayout bundle and the engine calls them directly, while the public training header now carries the `AtConfig` and `AtArenaPlan` layout assertions itself. A focused Alien test pins every bundle field offset and the small-config plan.
- **C test programs in Alien:** The packed-PTX codec checks and the AlienDW-GPU header checks now run as Alien host programs
  that call the headers' C inline functions directly. The header boundary still builds with the same compilers under sanitizers, with DW UBSan now nonrecovering, and
  Valgrind still covers the codec. The DW port checks the drain model status rather than the removed mock observation that a
  lease stayed untouched after a fault; M38 separately covers the real staging path. Two C programs (419 lines) are gone. The ports also check forwarded driver options, the
  plain `dlsym` result and outputs after a failed decode.
- **`--link-exe` executables inherit the environment:** Linux programs that start in a C `main` (`--link-exe`, or a
  linked `--out-obj`) now pass their environment to `sys-exec` and `proc-spawn` children, and honor runtime settings
  such as `ALIEN_MAX_HEAP`, as static `--out-elf` programs already did. Android programs, which reject `!exec`,
  inherit it for `ALIEN_MAX_HEAP` and other runtime environment queries. Both follow the current libc `environ`, so
  changes made by C constructors or by FFI code reach those uses too.
- Hardened library, multi-target, media, DB, and u64 test suites against CI and host flakes without weakening assertions: compiled live HTML5 conformance kernels under `--fail-on-opt-fallback` on x86-64 and AArch64, wrapped Node WASI `fd_write` imports and retained default 256 MiB compact Zstd Wasm32 coverage alongside 512 MiB for the full corpus, preferred `build/alien-compiler-selftest` (falling back to `build/alien-compiler` when absent) with trimmed stdout matching in `a64_isel_fusion_test`, resampled load-only relative timing misses with cumulative minimums in `html5_r72_regress_test`, ran media Valgrind offline (`DEBUGINFOD_URLS=""`), used monotonically rising RPC terms and exact term-preservation checks in `raft_tcp_r55_test`, paired 30s holders with <= 5s escalation/return ceilings and explicit `-k 0.5` checks in `oracle_check_test`, and skipped cross-AArch64 C11 linking in `w12_lite_import_gate_test` only when probe stderr shows missing target libc.
- **AArch64 NEON base-displacement sharing:** At `-O2`, a lone 16-byte vector access now adds its displacement to the
  buffer base instead of the index, so copy loops compute `base + offset` once. Repeated bases may also use `x17` within
  one straight-line block. Zstandard decompression executes 2.0% fewer instructions on a text frame and 2.6% fewer on
  a structured-record frame (long-repeat data is unchanged), with 480 to 544 bytes less code. Measured `-Os` and
  `traits_demo` sizes and x86-64 output are unchanged. The pass stays linear on blocks with thousands of distinct
  displacements.
- Added an opt-in Zstandard Huffman literals encoder (`compress.zstd_huff_enc`) with reusable
  buffers and no warm per-block allocation. It emits RAW, RLE, and single- or four-stream
  compressed sections with direct or FSE-compressed weights, and it reuses a tree treelessly
  only after a genuinely compressed section commits that tree.
- The media golden generator now runs in Alien, with a C boundary 3.6x smaller than the old program (231 lines
  instead of 843) because it keeps only libpng's setjmp sequences, the macro and inline wrappers, and libwebp's
  private header decode. All three modes write byte-identical files and manifest, libpng warnings now fail the run
  instead of leaving a fixture the manifest misdescribes, and the build checks every struct layout, field type,
  constant, and lowered C declaration against the pinned headers.
- The Android game lifecycle test now supplies its mock JNI table and game fixture from the Pure-Alien driver, deleting 55 net C lines while the shipped JNI, GLES3, and iOS bridge objects stay byte-identical.
- The mobile media oracle now runs in Alien. Parsing, limits, outcome classification, digests and the fault tests
  moved out of C, which keeps only the libpng and libjpeg sequences a live setjmp frame owns, the header-only Wuffs
  decoder, libwebp's internal VP8L probe and the struct-layout assertions. Every record still matches the C oracle
  byte for byte, plain and sanitized, and the untimed oracle finishes its PNG corpus about 3.6x sooner because the
  raster digest uses the hardware SHA-256 path.
- The libpng, libwebp, libjpeg-turbo and libyuv benchmark arms now run their drivers, fixtures, golden data and
  JPEG evaluation in Alien, which takes 28% out of `media_arms.c` (733 lines instead of 1,017) and 28% out of
  `yuv_arm.c` (129 instead of 180). The timed loops stay in C with the codec sequences they time, every fixture
  stays byte-identical, libpng warnings now fail fixture building, and the build checks every lowered C declaration
  against the pinned headers in both the scored and sanitized flavors.
- The native-codegen oracle and the ARM64 struct/vector parity driver now run in Pure Alien on the shared Touch ABI table, with byte-identical ATOB traces and a small freestanding C kernel left for startup and syscalls. Benchmark size, link-time and runtime rows now use app-only hosts and turn drivers of equal scope in every language, rather than the oracle or a generated parity main. Their next published numbers will therefore be smaller because the method changed, not because the app code improved.
- **Fixed: attention over int8 and fp8 KV caches.** The BF16 decode kernels behind `PAGED_ATTN_DECODE_INT8` and
  `PAGED_ATTN_DECODE_FP8` unpacked cached values wrongly. Attention output could be wrong from the first affected decode
  on, which could change generated tokens.
  - Wrong since `75a95ce51f` (2026-12-22), for single requests and batches: all int8 output, and with fp8 output
    columns 3 and 7 of every 8.
  - Affected: Llama-3 serving (`llama3_serve`) and W8A8 serving with an int8 or fp8 KV cache, AWQ and GPTQ serving with an
    fp8 KV cache, and the Llama-3 tensor-parallel engine (`LLAMA3_INIT`) with `kv=int8` or `kv=fp8`.
  - Prefill is not affected in the servers, but it is in the tensor-parallel engine, which runs prompts through the same
    kernels.
  - Not affected: BF16 KV caches, the kernels that write the cache, and F32 queries.
  - A new CPU test writes a prompt, appends a token and decodes it with the emitted PTX, and compares int8 and fp8 with a
    BF16 cache.
- **Fixed: correct weight group addressing in the W4 GEMM kernels.** For every group of 128 columns, `l3_w4_gemm_m16`,
  `m32`, `m64`, `m64_fast` and `sk_m64_fast` read weight group 0 of the next 8 rows and scale 0 of the next row.
  - Wrong since `1591ee2ebb` (2026-12-21), in every launch of these kernels: `L3_W4_GEMM` and the Llama-3 tensor-parallel
    engine (`LLAMA3_INIT`) with 4-bit weights for 2 or more rows and for one row with 2 or more splits, the engine with
    option `bi` for every shape, and `SV_W4_GEMM` wherever it falls back to them, also for one row.
  - Not affected: `l3_w4_gemv_m1`, `l3_w4_dequant`, `W4T_GEMV` and the kernels of `SV_W4_GEMM` itself.
  - A new CPU test runs the emitted PTX of the kernels for 1 to 64 rows and compares it with the exact product.
- The pure-Alien Zstandard encoder gained its FSE sequence writer, covering all four RFC 8878 modes in
  every combination at about 105 million sequences per second for packed blocks, with 0 bytes allocated
  per warm block and no size change for decompress-only programs. Repeat tables commit only after a block
  seals, so an overflow or a failed prepare cannot leave a decoder without the table a later block names.
  The package tests decode 113 generated frames across the native modes, and they also hand every frame to
  a live `zstd -dc` when that tool is installed.
- The Zstandard package tests now put Huffman literals and FSE sequences in the same blocks, which
  neither encoder suite did on its own. Ten frames cross the stream and header thresholds, carry entropy
  state past raw, RLE and empty blocks, and reach the regenerated block limit exactly, and the reference
  decoder checks them beside Alien's own.
- AlienOS host baselines now run in Alien: the Linux loopback and socketpair arms make the same libc socket calls a C
  program would make, with replies from a verified zero-GC leaf, and the syscall baseline times raw `getppid` and
  `sched_yield` in a leaf. The layout header for the C twin is rendered at build time and checked against the leaf
  constants, while the twin itself stays in C because it is the rival being measured.
- **Fixed: wrong 64-bit constants in four CUDA kernels.** Wrong since `75a95ce51f` (2026-12-22), on CUDA only.
  - Affected: builds of the CUDA ML runtime from the source of `v0.1.0` and `v0.1.1`. The release archives do not contain
    that runtime.
  - ALDW batch streaming: positive finite dense features can come out wrong, and sparse ids were hashed to other rows
    than on the CPU and before that commit. This concerns `aldw-open` in a CUDA session (its `auto` follows the session), and
    `rt_dw_stream_create` with `RT_DW_CUDA`, or with `RT_DW_AUTO` when the calling thread has a current CUDA context on
    an `sm_80` or newer device.
  - The recsys end-to-end program (`alien-recsys-e2e`), training and serving, BF16 and FP8: sparse ids were hashed to
    other embedding rows.
  - Tensorwise AdamClippy (V3 with the tensorwise flag): a finite step other than 0 was not limited where its limit is 0,
    which needs `gamma2 = 0` and either a zero weight or `gamma1 = 0`.
  - **After this fix ids map to rows as they did before `75a95ce51f`.** Data is affected only where the wrong code was
    really used:
    - Embedding tables and models trained with sparse ids that CUDA hashed, even if the training started before. Tables
      that were only read are unchanged.
    - Models trained on dense features that CUDA preprocessed.
    - Models trained with tensorwise AdamClippy on CUDA in the case above.
    - Such a checkpoint still loads, without a message. Restore one that is known to be unaffected and train again from
      there. Saving an affected one again does not repair it, and moving rows is no general repair, because ids that
      shared a row may now need different ones.
  - A new CPU test runs the emitted PTX, compares it with the CPU path of the runtime, and compares its constants with
    27 pinned 64-bit operands of the old text.
- **Fixed: MXFP4 quantization on CUDA stored the scale 0 for every block.** All weights quantized with
  `QS_QUANT_MXFP4` (`qs-quant-mxfp4!`, and `aq-compress-mxfp4!` for whole models) read back as about 0.
  - Wrong since `1591ee2ebb` (2026-12-21). Not affected: reading MXFP4 checkpoints made elsewhere, and NVFP4.
  - `aq-compress-mxfp4!` quantizes the projections of the layers; embeddings, norms and the LM head stay BF16.
  - Affected files cannot be repaired; quantize the original BF16 weights again. A strong sign is that all bytes of the
    `.mxfp4_scales` tensors are 0 in a file made by an affected version on CUDA from weights that are not tiny. The
    packed file alone proves neither case, since zero or tiny weights give such scales too. Compare it with the original
    BF16 weights, or simply quantize again.
  - A new CPU test compares the emitted PTX with a plain quantizer, and the GPU test now bounds the error.
- Compiler helpers used by only one module are now private, which removes unused ones from the compiler binary.
- Fixed an [ACR](acr.md) wake-up race: a worker leaving the napper count now checks its own queues as well as its
  peers' queues before dispatching other work. This lets it pass on a wake when remote inbox work remains queued.
- **Faster TOML parsing:** the [TOML parser](../lib/document_mods/toml.aln) runs 1.3x faster on average across
  [14 document shapes](../bench/textfmt/toml_shapes.aln) and allocates 40% less. Nested inline
  tables gain 2.4x, runs of dotted keys 2.0x, services with sub-tables 1.4x and Cargo manifests 1.4x. Values, key order,
  limits and error messages are unchanged.
- **Faster TOML parsing:** the [TOML parser](../lib/document_mods/toml.aln) runs 1.3x faster on average across
  [14 document shapes](../bench/textfmt/toml_shapes.aln) and allocates 40% less. Nested inline
  tables gain 2.4x, runs of dotted keys 2.0x, services with sub-tables 1.4x and Cargo manifests 1.4x. Values, key order,
  limits and error messages are unchanged.
- XXH64 on x86-64 pipelines four 64-byte groups on AVX-512 for inputs of at least 512 bytes. Interleaved medians on
  one EPYC 9D64 (Zen 4) core rise 8.2% at 1 KiB, 12.6% at 4 KiB and 14.0% to 14.6% from 16 KiB to 4 MiB, which
  brings AVX-512 level with the existing AVX2 loop on that CPU. Inputs of 256 to 511 bytes now use the AVX2 loop
  (6% to 7% faster); AVX2-only and scalar dispatch are unchanged within 1%. One loop body also drains the remainder,
  so the standalone `-O2` Zstd decoder grows 448 bytes of text and 0 bytes of file size, and `-Os` output is
  byte-identical. The codec regression compares all three paths at stripe and tail boundaries.
- `alien-ir-verify` now tracks an x86-64 immediate stack store without discarding CPU-feature evidence
  in adjacent slots, while invalidating any evidence in the overwritten slot.
- Linux skips redundant byte-vector zero fills on fresh slabs and untouched startup nursery spans without
  lowering the regular-thread large-object threshold. Exclusive large byte vectors can freeze short prefixes
  in place; parallel graph transfers charge the resulting strings by logical size. Tradeoff: sparse zero vectors
  of `12 MiB` and up keep only touched pages resident, but writing one densely now takes its page faults at first
  touch instead of in one batch. Buffers the compiler proves are overwritten first still populate up front.
- Native Windows x64 ACR (`build/alien --acr --target x86-64-pc-windows-msvc --out-obj|--link-exe`) is now wired into the
  public CLI with `/cetcompat` and `synchronization.lib` link args, fail-closed flag validation, string-packed Windows
  runtime IR, and Section 6 documentation in [docs/acr.md](acr.md).
- Windows executables linked by `--link-exe` reserve an 8 MiB main stack, as on Linux (was 1 MiB). ACR threads reserve
  exactly their own stack sizes instead of the executable default.
- `--json` now includes `--warn` results for `--acr` object and `--link-exe` builds on every target. They were dropped on
  Linux, Android and Apple object builds as well as on Windows.
- Fixed Qwen tokenization of a newline followed by trailing spaces, which the vision benchmark
  and the embedding tokenizer had been splitting with tiktoken's cl100k profile. Published
  cl100k tries `\s++$` first and keeps trailing whitespace in one piece, while the Hugging Face
  regex those checkpoints carry ends its newline branch at the last newline, so the library now
  gives that regex its own `hf-next-piece` entry point and every Hugging Face caller uses it.
  Both Qwen callers also take one number at a time across all of `\p{N}` now, where they used to
  group numerals outside ASCII and a short list of ranges. The whitespace scan itself is
  unchanged, since a wider one made o200k prose and non-breaking-space runs slower, and pinned
  alternating runs leave all three existing profiles where they were. All four profiles match
  their real regexes on 2,141 whitespace-heavy texts, tiktoken cl100k included.
- **Context-parallel training:** Reduce modeled peak VRAM with phase-scoped BF16/F32 ring
  buffers, O(L) backward/optimizer wiring, and fail-closed session invalidation when an SHM CP
  phase or lean-step rollback cannot confirm quiescence. The CPU certificate exercises static and
  lean SHM ring parity, DMA ordering, multi-chunk CE, CP/DP gradient routing, and fault rollback.
- **iOS host feature selection design:** A draft design for leaving unused UIKit host features out of release AOT-only builds, measured feature by feature on a Mac, where a PulseFeed-shaped build drops 29.2% of its code and a missing feature fails the link rather than the user.
- [AlienTouch](touch.md) Android Java builds cleanly on JDK 21, and its arm64 native code no longer imports
  outline-atomic helpers. Release 8 targeting keeps every code lint as an error and silences only the warning that
  release 8 itself is obsolete, while the image loader builds its validated HTTPS URL through `URI` and the JVM
  allocation probes resolve a thread ID without the deprecated name. The APK and Android Studio builds now pass
  `-mno-outline-atomics`, and the host leaf suite checks the compiled JNI bridge and the exact native exports of a
  freestanding AArch64 link instead of scraping Java source lines.
- **Both AlienTouch iOS Swift packages now build in Xcode, and a Release app carries no hot reload:** the generated package gets a module map that names its own target and a bridge that imports it, the repository package drops the umbrella module that pulled include fragments into explicit-module precompiles, and `touch_cli.aln pack --ios-size-flags` opts a local package into the benchmark's `-Oz -mno-outline`. Xcode already dead strips and strips an archive, so the SwiftUI benchmark comparator now gets `-dead_strip` too.
- The x86-64 compiler binary needs 15% less `.bss` and starts with a 34% smaller
  [init prefix](internals.md#init-prefix-and-static-quote-images). Lazy quote shards now store shared cells once when at
  least 256 cells are shared across shards, small quotes unpack from a packed image instead of 12,000 startup `cons`
  calls, and quote slots hold link-time addresses. Compiles materialize about 20% fewer quoted cells. Large user programs
  with many cross-shard shared or small quotes can also reduce `.bss` and startup `.text`.
- Tightened the buffer-bounds validation of a FLUX image verb in the CUDA runtime. Image generation in `lib/ml` is not
  affected.
- Exact image diffs in [`lib/devtools_mods/image_qa.aln`](../lib/devtools_mods/image_qa.aln) no longer allocate for
  every pixel. For two 4096x4096 RGBA8 images on x86-64 at the default `-O1`, with alpha excluded and threshold 0, the
  median time fell from 217 to 7.6 ms with one changed pixel and from 533 to 96 ms with every pixel changed to random
  values. In a separate `-O1` sweep, a flat color change was about 1.5x faster at width 1024. Images narrower than 8
  pixels keep the previous loop and do not use the wide-image optimization; a fully changed image 1 pixel wide measured
  about 5% slower at `-O1`. Reports are unchanged and are now tested against a plain reference.
- The ML serve suites and the capstone v21 work directory no longer fail when `/dev/shm` or `TMPDIR` is mounted `noexec`, although the Wave 1 capstone suite's offline children still take `TMPDIR` from `lib/sh` and fail there. The radix mock publishes stats snapshots by rename and tries for 1.4 s to write its last one at shutdown, and otherwise the previous complete snapshot stays, and `make test-ml-serve` Valgrind steps no longer wait on debuginfod.
- **SQLite reference benchmarks in Alien:** the FTS5 search and W7 vector rivals in `bench/db_mobile` are now Alien
  drivers with Typed Alien-S corpus generation, while their timed SQLite loops and the exact C cosine scan stay in C
  with the flags they always had. Call traces, the databases they write and every recorded hash match the C programs
  they replaced, and the committed results still come from those programs.
- **Apple Silicon Metal overlay memory:** `ml.runtime_build` now emits `metal-msl`, `vulkan-spirv` and `shaders` through
  the small shader CLI instead of compiling the full CUDA PTX emitter graph, which exhausted the compiler heap for
  arm64 macOS objects. Emitted headers stay byte-identical and compile peak RSS drops more than `60x` for that target.
- AlienTrain Gate A now runs in pure Alien (`bench/ml/train/gate_a_parity.aln`, `make -C ext/ml/train gate-a`), with Python holding only the PyTorch reference model, its passes and its optimiser. A NaN reference loss fails the trajectory check instead of passing, and the regression suite runs the whole gate on stand-ins against output, calls and reports recorded from the Python program. The new driver has not run on a GPU.
- **Gate A HTTP and process suites in pure Alien:** `bench/ml/serve_scale/gate_a_http_process.aln` now runs the soak, fault-injection and compute-sanitizer orchestration, server lifecycle and isolated subtests, so `gate_a_oracle.py` keeps the PyTorch reference and `ctypes` engine suites and drops 777 lines. A mock-server test in `make test-ml-serve` covers every suite, with planted defects for the main guards, with no GPU.
- **iOS smoke test on the shared Touch ABI table:** `test_ios_smoke.aln` now reads the mock and the patch writer, builds patch envelopes, and calls the host directly in Alien, so its emitted C shrinks from 156 lines of forwarding accessors to 98 static assertions generated from `touch_abi.aln` plus the by-value mock callbacks, slab preset addresses, and foreign pthread entry that need a C compiler. The runner builds those assertions in the same invocation as the engine, which means a layout that differs in a release or sanitizer build now fails that program's own compile.
- The ML test fixtures took another slice of C into Alien: the Vulkan driver now calls `rt_vulkan_*` itself from a signature table that `ml_abi_check.aln` compiles against `rt_vulkan_ops.h`, while the plan-run and FlashAttention/XForm drivers hold their own mock callbacks (matched against their C prototypes by the same check), fault injection, socket and dispatcher tokenization. What stays in C is the access to static functions and private structs, plus the two callback stores ASan needs to instrument; requests, tokens and the token array get exact-size blocks, so planted reads past them fail under Memcheck and ASan where the padded buffers had hidden them.
- `alien-link --stdlib-cache`: cache HMAC-authenticated (`ALNXSTD2`) macro preludes (`pre_<sha256>.xmp`) across unseen user files using a strict linear allowlist inert-tail trimmer (`O(N)`, zero prefix rescan), 64 MiB persistent size cap, and read-only executable scratch isolation for `--stdlib-cache-verify-ir` (`~85 ms` warm 1T `compile_json_xlang` vs `~1.2-1.6 s` direct).
- `alien --batch <manifest> [--jobs N]`: compile multiple `.aln` programs through one bounded x86-64 Linux worker pool with atomic staging/publication, `fd-fstatat` snapshot verification, and guaranteed cleanup on failure or cancellation.
- **Faster Zstandard dictionary, page and Huffman decoding, no size growth:** the dictionary sequence loop keeps its three
  FSE states unpacked, single-block frames get a direct 64-byte match arm, and depth-9 four-stream Huffman carries a byte
  cursor and residual shift per lane so the next window load overlaps the fifth lookup.
  - Matched in-process medians against `feb077bf` (15 interleaved rounds on one pinned, shared EPYC 9D64 CPU): `dict_4k`
    0.732 to 0.646 ms (1.13x, now 1.23x libzstd 1.5.5), `pages_64k` 1.774 to 1.723 ms (1.03x, now 1.06x libzstd) and the
    xlang `zstd-1-binary` frame 2.015 to 1.925 ms (1.05x). The other seven `bench/zstd` rows moved by less than 1.5%.
    `zstd-1-binary` process wall time, which includes startup and file reads, fell by 1.6%. The level 19 binary frame,
    whose literals are raw, was 1.2% slower.
  - Standalone `zstd/decompress` at `-Os`, file bytes then executable or Wasm code-section bytes: x86-64 254,256 (unchanged)
    and 231,222 to 231,094; AArch64 189,000 to 186,856 and 166,208 to 165,792; plain Wasm32 123,555 to 123,342 and 102,117
    to 101,904; compact stripped Wasm32 96,716 to 96,513 and 90,310 to 90,107.
  - `zstd/decompress-limits` at `-Os`: x86-64 254,168 (unchanged) and 231,158 to 231,030; AArch64 188,912 to 186,704 and
    166,144 to 165,728; plain Wasm32 123,513 to 123,300 and 102,094 to 101,881; compact stripped Wasm32 96,700 to 96,497
    and 90,295 to 90,092.
  - At `-O2`, `decompress` file size changes by -4,096 bytes on x86-64, -64 on AArch64 and -1,880 on stripped Wasm32.
    `decompress-limits` changes by 0, -64 and -1,880.
  - New workspace and stateless regressions cover match lengths and distances 63, 64 and 65, and depth-9 four-stream lanes.
- `alien-link --prebuild-stdlib`: include `internal_util.aln` so `sjson` stdlib caches prebuild with zero misses on first strict build.
- DLPack tensor and argument validation and output overlap planning in the ML runtime now run on native 64-bit words in
  Typed Alien-S (`ext/ml/kernels/rt_wave_mods/rt_w7_dlpack_leaves.aln`) with bounds-checked shape and stride reads. Planning 16 or more
  disjoint buffers takes 0.20x to 0.40x the time, and checking two or more plan arguments 0.56x to 0.73x.
- **Parallel builtins on stock Windows x64:** `pmap`, `pmap-vec`, `pfold`, `par-let` and `future` raised
  `Thread spawn/pool error`, which also broke the parallel paths of compression, linear algebra and other libraries.
  They now run sequentially in the caller with the same values and errors.
- A [`future`](api-reference.md#zero-capability-pure-concurrency) that runs in `force` itself, as with one pool worker,
  now keeps its error, so forcing it again no longer repeats the work or holds its captured data. Nested parallel calls
  inside `xa-try` no longer fail at about 1,800 levels with `Catch-return nesting depth exceeded`.
- **CPU ANN and embedding tables:** Move index and scratch planning to Typed Alien-S, bound HNSW result
  selection by the requested top-k, and report allocated upper-link capacity in `ANN_INFO`.
- **TP4 OpenAI server tail latency:** Idle wake now coalesces concurrent HTTP arrivals for up to 12 ms before the
  first step, so a 32-client burst triggers the ITL guard. Decode steps, including the first after prefill, start
  at most 4 submits. A drain may handle one message for progress, then checks the 2 ms deadline again after each
  dequeue and defers a late message at the FIFO head. Tokenization already started runs to completion. Health,
  metrics, abort and shutdown messages run ahead of queued submits; the pending ring avoids bulk FIFO reversals. Text
  that cannot fit the context is rejected before tokenization, and dirty KV block-table rows upload in one
  bounds-checked RPC per 64 rows. In the scheduler simulation calibrated to 4x A100 runs, C=32 ITL p99 falls from
  107.7 to at most 68 ms (70B) and from 109.9 to at most 68 ms (235B); live GPU confirmation is pending.
- **Windows CI and installer readiness:** Multi-target CI now has a native Windows x64 job. It links stock COFF programs with `link.exe` and `lld-link`, runs them, calls an Alien library from C and tests `install.ps1` under Windows PowerShell 5.1 and PowerShell 7. The installer, still disabled, now survives stale lock files, briefly locked files, .NET Framework before 4.7.2 and failed cleanup or `PATH` updates. The [promotion checklist](designs/compiler/release-distribution.md#windows-promotion-checklist) lists what remains before Windows packages ship.
- **Win64 ACR sockets:** Servers keep accepting after an idle stretch: a zero-byte read of an open listener now returns
  `""` as on Linux instead of nil. `acr-tcp-listen-reuseport` and its IPv6 form exist on Windows and bind exclusively, so
  a second listener on the port returns nil. A listener whose events fail for good now ends its accept loop, and an
  HTTP or HTTPS server whose acceptors ended early stops at once instead of after 3 s. New live tests cover stale and
  wrong-kind handles, expired waiters, shared receivers, packet limits, DNS replies and leaked slots.
- Extended the benchmark chart refresh to the AlienFS, AlienHAL, AlienBoot, AlienKey Vault, and Desktop light/dark pairs, the adaptive Web and OS charts, and legacy single-mode cards. Aligned the ML Mobile renderer and documented the shared palette without changing benchmark data.
- **Paired Zstandard literals in the workspace runner:** **1.116x** over the previous workspace and
  **1.057x** over C `libzstd` on `zstd-1-binary`, at **`0 B/iter`** of warm allocation. The runner now
  looks one block ahead from a large literal-only depth-9 block and decodes both sections in four
  rotating six-chain phases, since eight chains at once spill and run slower. The lookahead reuses the
  workspace it already owns and never grows the caller's output buffer, while a pending flag set only at
  pair commit means no trailer from an earlier frame can ever be trusted. The size tradeoff is confined
  to that path: `bench_zstd` grows **+4.85%** at `-Os` (`442,304` to `463,752 B`) and **+5.79%** at `-O2`
  (`942,904` to `997,456 B`), whereas standalone `zstd/decompress` and `decompress-limits` stay `+0 B`
  across `-Os`, `-O1` and `-O2`.
- [`data.parquet`](../lib/data/parquet.aln) `read-parallel` now splits a lone required PLAIN ZSTD chunk by page, so
  reading one column of a file with one row group no longer runs on one thread. With 8 threads on 2.8M rows the
  medians are 3.9x faster for INT64 (26.0 to 6.7 ms), 4.2x for DOUBLE, 3.0x for INT32 and 6.5x for short BYTE_ARRAY
  values (AMD EPYC 9D25, shared host).
  - [`data.parquet_par`](../lib/data/parquet_par.aln) checks every decoded slice and joins them in waves bounded by
    decoded bytes (at most 8 MiB). The 22.4 MB INT64 column decodes in a 36 MiB heap, compared with 33 MiB for the
    sequential reader.
  - The decision to split reads only page headers. A single chunk that is not split now decodes on the calling thread
    and starts no worker. A split starts at most three workers first, as before, and adds more only while the system
    allows it. The stock runtime's pool no longer raises when the system refuses a worker thread at startup, so
    under a process limit such as `RLIMIT_NPROC` the read decodes on the calling thread instead of failing. That
    fallback covers the stock runtime only: an `--acr` build still raises its scheduler initialization error when
    the system won't start its threads.
  - With a pool of one thread, or on Wasm32, a split has no one to share with: INT64 and DOUBLE take 9% longer than
    before (14% for a 1 MiB chunk), while INT32 and BYTE_ARRAY are faster. Use `read` when only one thread is wanted.
  - `read` and `read-column` binaries are byte-identical at `-Os` and `-O2` on x86-64 and AArch64. A `read-parallel`
    binary grows by about 22 KB at `-Os`.
- Removed recursion-depth overrides from the generated desktop Lean certificate. Its wire proof uses
  `decide +kernel`; certificate statements and axiom reports are unchanged.
- **Win64 COFF hardening:** `--lib --otel` objects for `x86-64-pc-windows-msvc` link again (the TC lookup behind
  `alien_otel_after_fork` uses `TlsGetValue`, not `pthread_getspecific`). The COFF emitter rejects unknown unwind ops,
  out-of-order unwind code offsets and unknown `.text` relocation kinds. `lib/binary_mods/pe.aln` reads and validates
  overflowed relocation counts (`IMAGE_SCN_LNK_NRELOC_OVFL`), and accepts section numbers above 32767, size-0 string
  tables, and string tables without symbols.
- **Unified benchmark chart visual design:** Standardized 170 light and dark benchmark SVGs and 18 `.aln` chart generators across ML overview, ML training, VLM, Rattle, AWFY, audio, embedded, OTel, media, touch, mobile DB, and OS onto the canonical card frame (`rx="10"`), track styling, Alien Teal accent, distinct canonical rival bar colors, and Teal callout footers while preserving all benchmark numbers.
- The AlienTrain ABBA and PyTorch references now share one Alien lookup for GPU architecture and dense BF16/FP8
  peaks, without guessing peaks for unknown GPUs. The PyTorch training reference resolves specs before warmup and
  can still use an explicit BF16 peak when the helper is unavailable.
- Ported the AlienGames G1/G2A benchmark harness ([`bench/games/bench_w4.aln`](../bench/games/bench_w4.aln)) to pure
  Alien with a `--caps none` core (`bench_w4_core.aln`), linear-time selection, exact binary64 rounding, and signed
  zeros kept apart across the worker wire so `+0` and `-0` don't pass as one checksum. The runner reuses the shared
  `games_bench_host.aln` watchdog for the JS worker and its scratch directory. `--out-json` writes a temporary file
  beside its target, fsyncs it and renames it into place, and an ordinary error removes that file or
  names it if it can't be removed, while a run killed as it writes, as by `SIGKILL`, can leave it behind. Regular-file stdout and stderr stay guarded against
  `RLIMIT_FSIZE`, including the parent `alien-run`, and Node flag forwarding (`--engine-arg`) still reaches the
  worker. The unminified V8/JSC worker (`bench/games/bench_w4.mjs`, `211 -> 75` LOC) keeps the exact JS
  `Float64Array` rival kernels, warmup, arm order and timing loop, tested by
  [`tests/game/bench_w4_test.aln`](../tests/game/bench_w4_test.aln) under `make test-game`. The AlienGames benchmarks now
  give every child an absolute `TMPDIR`, so `run_all_benchmarks.aln` also works with a relative one.
- The Win64 leaf unwind gate's `plan`, `check`, `receipt` and `mutate` commands are now pure Alien
  (`bench/leaf_cabi/win64_unwind_live.aln`), and Python remains only for the live Windows `run` worker. The commands
  keep the original command lines, outputs, exit codes and in-place output writes for those subcommands. Malformed
  specs and results get a clean error, including some that the Python accepted, such as numbers that aren't integers
  in a list of addresses, `NaN` and duplicate keys. Some malformed COFF that the Python never checked is now rejected,
  an output file that the kernel refuses to write is an error, and `--help` exits 0. `plan` looks for objdump in the
  caller's `PATH` with `execvp`, which gives up at some errors where Python went on. `check` keeps the original's
  limit too: it tests that a result is consistent with the plan, not that it came from a real Windows run, so a
  receipt is only as trustworthy as whoever ran `run`.
- The two [AlienDB Wasm vs `sql.js` benchmarks](internals/db-internals.md) now run in Alien (`bench_wasm_vs_sqljs.aln` and
  `bench_wasm_wal_vs_sqljs.aln`). Their JavaScript shrinks from 1,059 to 699 lines. The timed workloads
  are unchanged, while some bookkeeping between the timers moved. The published numbers are from the JavaScript drivers.
  The benchmarks now refuse runs with missing samples, wrong answers or a stopped clock. On a deterministic running clock,
  reports and output are byte-identical to the replaced programs on Node and Bun. CI runs the real comparison against a
  pinned `sql.js`.
- The AlienServe-Scale Gate B paired ABBA benchmark orchestrator is now pure Alien
  ([`bench/ml/serve_scale/run_abba.aln`](../bench/ml/serve_scale/run_abba.aln) plus
  `run_abba_guard.aln` and the `--caps none` modules `run_abba_core.aln`, `run_abba_proto.aln`, and
  `run_abba_stats.aln`, removing the 1,874-line Python `run_abba.py`). It reads Qwen3 and Llama-3
  HuggingFace `tokenizer.json` files directly, probes engines over ACR TCP, and keeps the Python's
  schedule, equal-work gates, and paired 95% Student-t intervals. Engines run in their own process
  group, and the startup clock starts at launch. The model-readiness retry sleep is 2 ms for the first
  second and 50 ms after that, where the Python always used 50 ms, so startup rows aren't comparable with older
  reports. Each run writes driver output into a directory it created exclusively, and checks are
  stricter than the Python: a short request count, the wrong workload, a tokenizer added token that
  occurs in the corpus, an engine that dies mid-workload, and a port another server already holds all fail instead of scoring. Build it
  with `--acr` as the file header shows.
- The 18-part [AlienServe certification gate](ml/ml-serve.md#verification-suite) now runs in Alien (`bench/ml/serve/gate_a.aln`), including its
  engine checks through the C ABI. Python keeps only the independent reference (`1,240 -> 50` lines): PyTorch logits, the Hugging Face
  tokenizer, and the AutoAWQ weights that NumPy dequantizes from the checkpoint. The gate shares its server launcher, crash guard and HTTP
  client (`serve_runner.aln`) with the speculative decoding benchmark, and `make test-ml-serve` runs it without a GPU.

- In the [AlienDW](internals/dw-internals.md) open-format interop test, Python now only calls PyArrow, DuckDB and
  ClickHouse (`bench/dw/test_w7d_open_interop.py`, 60 -> 23 LOC). Alien checks every row it reads, every column
  that PyArrow reads back, and a count and a sum from DuckDB and ClickHouse. `make test-dw` runs the test, which
  prints a `[SKIP]` only for engines that are absent, because an installed engine that does not import fails. The
  query fuzzer keeps its Python DuckDB checker, since reading DuckDB through command-line text output would lose
  result types and corrupt some strings.
- Gate A of [AlienEmbed](ml/ml-embed.md) is now pure Alien (`make -C ext/ml/embed gate-a`). Python only computes the PyTorch
  reference embeddings. The gate is stricter: nonfinite embeddings, failed items, wrong embeddings in the three-slot
  test and references that don't have length 1 now fail it, and a bad BF16 reference can no longer lower the limit for
  BF16 embeddings below 0.99. Cosines use float64 instead of float32, which can matter very close to a limit.
- The [AlienVLM Gate N parity comparator](ml/ml-vlm.md#gate-n-numerical-parity-comparator-against-huggingface)
  now runs in Alien, and `verify_parity.py` shrank from `198` to `131` lines as the PyTorch reference
  worker. Alien generates the same RGB fixtures byte for byte, runs each step under a time limit, and
  checks every threshold with compensated summation and a `1e-12` margin on each float limit, so it
  can't pass an input NumPy rejects. Its GPU-free suite pins the boundary vectors and the worker faults.

- The [speculative decoding tie-break probe](ml/ml-serve.md) for AlienServe is now pure Alien and needs no Python, NumPy or
  Transformers. A new test runs it without a GPU, with the real server on a toy engine. On that tested toy fixture, its
  trace matched the Python trace byte for byte except for the cosines, which it accumulates in binary64 instead of
  binary32.
  The documented CUDA results are historical Python results that were not measured again. The probe records divergence gaps
  without enforcing a 1-ULP bound, and prompts now use the server's tokenizer, so it no longer cross-checks Hugging Face.
- AlienOS retired four assembly files. The embedded audit's result record is now Typed Alien-S static data
  (`examples/alien_os/embedded/freestanding/result.als`), checked by strict MIR and object verification on x86-64 and
  AArch64, and `.aln` emitters build the `boot_x64` user entry, fault probes and `boot_probe` entry. Program headers
  and loaded segment bytes are unchanged (ELF file header section offsets differ on `boot_probe`). The AArch64 embedded
  audit also runs with GNU `as` when clang is missing.
- The compiler now generates the private C header of the audio media-gate leaves (`adsp_os_media_gate_s.h`) with
  `--emit-header`, replacing the checked-in copy.
- Fixed deadlocks and crashes in nested [`par-let`](api-reference.md#zero-capability-pure-concurrency) and `future`.
  `catch-return` frames now survive a `par-let`, `pmap` or `force` whose tasks use `catch-return` themselves. A blocked
  `force` or join no longer runs unrelated work, and a future that runs `par-let` on its forcer no longer hangs when a
  pool worker waits for it. With 8 threads, `2x2x2` `par-let` trees and two futures (or branches) of four futures now
  run about 8x faster than with one thread, up from 4x.
- **AlienDB Mobile Lean mutants:** Copy `lib/devtools`, which the verifier now imports, into the suite snapshots, so `make test-db-mobile` works again when Lean is installed.
- [`pmap`, `pmap-vec` and `par-let`](internals.md#zero-copy-borrowed-fork-join-parallelism) now return strings and typed
  vectors of 64 KiB to 1 MiB without copying them once the caller has allocated 4 MiB. A caller with a large live heap or
  an open arena still gets copies, because freeing dead large objects would cost it a full collection.
- The pool that reuses dead large objects now holds up to 2,400 of them instead of 256, within the same byte limit, and
  finds one by size without walking the others. Repeated batches of 400 to 2,000 results of 64 KiB no longer map and
  unmap memory every time.
- Added native Lean proofs for SwissTable control/key/value offset safety and exact six-bit privacy purpose
  admission, without replacing any existing boxed obligations.
- Fixed a Typed Alien-S miscompile in modules with static data. The step that clears static addresses before a return
  also zeroed the second integer result of `(values ...)` functions (`rdx` on x86-64, `x1` on AArch64) at `-O1`, `-O2`
  and `-Os`. On AArch64, functions that return only `f32` or `f64` could also leave a static address in `x0`; they now
  clear it. Missing, unknown or unpaired return metadata is now an internal compiler error.
- **Windows ACR scheduler and heap fixes:** A lone CPU-bound actor no longer wakes an idle worker after every time slice.
  When timers expire together on one worker, it now wakes an idle one, so no actor waits behind another's whole slice.
  A collection of an actor heap above 2 MiB now decommits its unused tail instead of asking `VirtualFree` to release an
  interior address, which Windows refuses. The [Windows live suite](../tests/acr/win64/win64_acr_live.aln) gains builds
  with a software shadow stack, fiber-switch sentinels, spurious and delayed waits, high-word sequence steps and failed
  fibers, threads, first entries and clocks, plus controls that each detector must catch.
- **Smaller compiler ELF data:** Pack compiler-host exports into 12-byte records and materialize unreferenced closures in a sparse, lock-free cache on x86-64 and AArch64.
- At `-O2`, comparing the result of [`udp-send-batch`](acr.md) or `acr-udp-send-gso` directly with a number could give the
  wrong answer under ACR, although the datagrams were sent. This is fixed on every platform.
- The gRPC server now waits up to 1 second for a client to finish sending, over cleartext or TLS, before it closes a
  connection it has ended with GOAWAY. Windows clients could lose the GOAWAY, because a reset there discards data that has
  already arrived.
- [Windows x64 ACR](acr.md#6-native-windows-x64-x86-64-pc-windows-msvc) programs can use QUIC, HTTP/3 and gRPC over HTTP/3. The UDP batch calls they need
  now work there, and so does `make-pid`.
- Windows x64 ACR programs no longer lose 4 KiB of memory for each message over 4 KiB, or for each message that could not
  be encoded.
- The [Win64 ACR COFF suite](../tests/multi_target/platforms/win64_acr_coff_test.aln) now verifies the complete runtime
  AIR before tree shaking, checks slab release operands and old-space mapping, and tests rejection of missing rewrite
  anchors and unauthorized entries into escape consumers. New COFF controls cover unwind code offsets, the 255-byte
  prologue cap, REL32 trailing counts, relocation targets, duplicate labels, and mutated unwind and relocation records.
- The [AlienServe-Scale](designs/ml/alien-serve-scale-design.md) TP=2 `ar_cutoff_bytes` calibration runner is now pure
  Alien (`calibrate_ar_cutoff{,_core,_ffi}.aln`) and replaces `bench/ml/serve_scale/calibrate_ar_cutoff.py`. It runs
  linear-time selection, exact binary64 rounding, pipe-backed bounded child execution with `PR_SET_PDEATHSIG`,
  regular-file `RLIMIT_FSIZE` guards, and atomic `0644` JSON publication, verified under `make test-ml-serve`.
- The [AlienServe Pillar 3 Radix KV benchmark](ml/ml-serve.md) for long-prefix (2K/4K/8K) and 4-turn multi-turn
  conversations is now pure Alien (`bench/ml/serve/bench_radix_multiturn.aln`) with a capability-free core,
  linear-time introselect percentiles, atomic mode-0644 report publication, and RLIMIT_FSIZE-guarded stdio.
- The synthetic H100/A100 [AlienDiffusion A-B-B-A benchmark](ml/ml-diffusion.md) now runs in pure Alien
  (`bench/ml/diffusion/bench_h100_synthetic_core.aln` with `--caps none` and
  `bench/ml/diffusion/bench_h100_synthetic.aln`), shrinking `bench/ml/diffusion/bench_h100_synthetic.py`
  to the minimal PyTorch worker (`795 -> 301` LOC, preserving exact module call count and RNG order). It
  streams byte-for-byte SHA-256 identical NumPy PCG64+Ziggurat BF16 checkpoints and F32/I32 conditioning
  tensors inside a private `0700` FD-relative scratch directory guarded by a fail-closed watchdog, computes
  linear-time introselect/BFPRT medians and exact MT19937 bootstrap intervals with BigInt IEEE-754
  ties-to-even rounding, enforces closed-stdio, `RLIMIT_FSIZE`, `alien-run` launcher cancellation, and
  PID-reuse-safe signal teardown, publishes exact `0644` JSON atomically with ancestor `fsync`, and wires
  `make test-ml-diffusion-synth` into CI.
- Ported the Wave 6 vision benchmark case generator and answer checker (`bench/ml/w6/w6_vl_cases.py`, 165 -> 0 LOC) to
  pure Alien (`w6_vl_cases.aln`, `w6_vl_cases_core.aln`, `w6_vl_cases_images.aln`, `w6_vl_cases_model.aln`). The Linux
  CLI preserves byte-exact PNG, RGB, Qwen2-VL/Qwen2.5-VL/Qwen3-VL prompt and `tokenizer_config.json` semantics, checks
  answers in linear time via Aho-Corasick, tolerates `hidepid=2` hidden parents, enforces `RLIMIT_FSIZE` and
  `umask`-independent `0644` publication with a pre-registered `setsid` staging cleanup guard and `cases.json` last,
  and leaves the independent Hugging Face GPU oracle unchanged.
- Ported the [DiT-XL/2-256 checkpoint converter](../bench/ml/diffusion/convert_dit_safetensors.aln) from Python
  (`108 -> 0` LOC Python) to pure Alien (`convert_dit_safetensors_core.aln` with `--caps none` and syscall-native
  runner `convert_dit_safetensors.aln`). It parses modern PyTorch ZIP/ZIP64 and legacy 5-pickle `.bin` checkpoints
  via a strict allowlisted `weights_only=True` Pickle VM (binary Protocols 1..5, `OrderedDict._metadata` `BUILD`
  support, `torch.storage.UntypedStorage` byte-aligned `_rebuild_tensor_v3` conversion, fail-closed tensor metadata
  validation, and shared-storage rejection), streams lossless contiguous, strided/transposed, and DEFLATE F32 tensors
  in bounded RAM past 60 MiB into byte-exact 8-byte aligned HuggingFace safetensors files, accepts a caller-supplied
  symlink for `--dit-dir` and HuggingFace-cache symlinked input `.bin` files while keeping `transformer/`, `vae/`,
  output leaves, stale BF16 paths, and all `--out-json` segments strictly `O_NOFOLLOW`, enforces closed-stdio pinning
  (failing closed when parent `alien-run` `/proc/<ppid>/fd/1` is closed or unreadable) and fail-closed `RLIMIT_FSIZE`
  guards, stages both models and `--out-json` with explicit `0600 -> fchmod 0644` (including under `umask 0277`/`0777`),
  bounded-chunk `fd-pread` readback verification, ancestor directory `fd-fsync`, rollback-safe multi-output
  `RENAME_EXCHANGE`/`RENAME_NOREPLACE` publication with deferred `--remove-old-bf16`, and an isolated `setsid`
  dirfd-anchored `--internal-guard` watchdog that cleans staged temps/probes and rolls back partial commits on
  `SIGINT`/`SIGHUP`/`SIGTERM`/`SIGKILL` (on filesystems lacking `renameat2` flags/`RENAME_EXCHANGE`, fresh outputs
  still roll back via unlink while overwriting pre-existing outputs falls back to a non-reversible plain rename),
  wired into `make check-diffusion`.
- The [speculative decoding benchmark](ml/ml-serve.md) for AlienServe is now pure Alien. It fails when a completion differs
  from the target, and stops every tracked server process even if the benchmark itself is killed.
- Fixed `rt_b_par_run` AlienOS serial fallback, AArch64 `ldr19` probe and POSIX CPU-affinity check in `par_pool_nursery_perf_test`, and deterministic THP Case B static lane dispatch in `gc_los_nonmoving_test`.
- Added tests that check the shipped [Raft](acr.md) code itself where Lean models could only check a copy. One runs the
  replica actors on 2,100 seeded schedules, playing the network and the clocks, and checks the safety properties after
  every step. The other cuts and damages the write-ahead log at every byte, stops a snapshot between its files, fills
  the disk, and compares random logs with a table.
- Added checks for limits of the [HTTP/2 and QUIC](acr.md) senders that no test noticed when they were removed: the
  HTTP/2 connection window, the QUIC congestion window, and requests on even or finished HTTP/2 streams. The HTTP pool
  tests now also cover a name that moves to another address, a second CA beside the same pin, client certificates, and
  the pool's leases with callers that are killed at any point.
- Added a test that runs the compiler's own [preemption](acr.md) verifier, poll and AArch64 switch code on the host,
  taken from the compiler source, with good and broken programs.
- Added [OpenTelemetry](otel.md) tests over whole input domains: all sampling ratios and configurations, every byte of a
  `traceparent`, and UTF-8 repair. The span ring runs against a queue with exact limits, a batch ends before
  2 MiB, and a drain capability is now tested to work for its owner only.
- Added [web](internals/web-internals.md) tests for small decisions whose removal no test noticed, among them the byte credit of
  streams, conditional writes, rate-limit keys, object names, the cache order and files of an upload in progress.
  Escaping, routes and tokens are checked at every length and place, since they read several bytes at a time.
- Added live [web](internals/web-internals.md) tests for read leases, change events, TLS connection limits and stops, live view
  visitors and grants, client workers that get old acknowledgements, and a host shutdown that has to report a part
  that did not end in time.

- **AlienDB Mobile W3 benchmark in Alien:** Move the driver, workload, request encoding, decoding and report of the durable OLTP benchmark from C to Alien and Typed Alien-S. The hot read and insert loops stay in C, and both engines receive the same calls in the same timed regions. A self-test and pinned row digests now guard the shared generator and decoder. Cheaper row formatting and encoding lower the seed and batch times of both engines, those of AlienDB Mobile by more.
- Ported the AlienDB Mobile R2 reopen and vector benchmark drivers from C to Alien and Typed Alien-S. Only the timed query loops stay in C, and the drivers now run on Linux only.
- [`text.template`](../lib/README.md#template-templatealn) renders escaped text faster: 1.01x to 1.45x on short dense
  HTML and attribute strings (N=16..28), 1.03x to 1.30x when specials sit 7-8 bytes apart, 1.06x to 1.89x on sparse
  HTML, attribute and JSON text, 1.73x on 1 KiB clean JSON, and 1.52x to 4.25x on dense markup and JSON (64 B to
  1 KiB). Clean short HTML (0.95x to 1.06x), 5-field clean JSON objects (1.03x to 1.10x), nested JSON objects, and
  50-row flat tables stay near parity or faster. Percent-encoding text that needs escapes is about 8-14% slower, in
  exchange for exact shadow-safe budgets. HTML, attribute and JSON text stream directly in one pass for sparse runs
  and in up to 1 KiB window-mask chunks for dense runs, with exact arithmetic byte and step budgets across all paths
  including `urlencode` (zero `strbuf-len` calls) and zero-copy tight-budget preflight. Results, limits and errors are
  unchanged.
- **Touch bench drivers in Alien:** Ported `bench_engine.c` and `bench_reload_iter.c` to Alien, retired the duplicate
  `feed_vm.c`, and kept only a small C shim around the timed engine calls. Traces, JSON fields and engine call
  sequences are unchanged. In Callgrind runs of 8 warm-up and 40 sampled frames, the timed regions of `w1` to `w5` ran at
  most 0.2% more instructions. A frame at the bottom of the `w3` list, which does almost no work, ran up to 0.73% more.
  The touch suite now self-checks the drivers with injected engine faults.
- **Mobile Media core:** Move every worker lifecycle decision and the public record layouts from `amm_core.c` to Typed Alien-S, and add a test that explores every schedule of submit, startup, trap, drain and shutdown.
- **Web dev push test in Alien:** An ACR driver relays, frames and checks the AMDV v2 web client session; its JavaScript keeps only the browser stand-ins, and every host call is now compared exactly.
- Moved the [AlienTouch](touch.md) gesture reducers and resize admission from C to Typed Alien-S.
  Pinned replay cases compare them with the replaced C on x86-64, AArch64 and Wasm. Web engines grow by at most 0.4% gzipped.
- **iOS staged tree in Typed Alien-S:** Pass-1 tree ops, the final check, frame runs and the pass-2 plan of the iOS reconciler now run in `lib/touch/am_ios_leaf_s.aln`. C keeps decoding, allocation, callbacks, the bind and scroll policy and publication, with 132 fewer code lines, unchanged results and 8 bytes less arm64 iOS text (Clang 23.1.3, C at -Os, leaf at -O2).
- **iOS mock and native services in Typed Alien-S:** The mock UIKit runtime that tests and benchmarks link now lives in its own object, so it still cannot ship in an app, and the JSON string scanner joined the iOS leaf, where it reuses the UTF-8 check. The URL and object scanners stay in C because moving them grew the dead-stripped release link, which comes out smaller this way, and new case drivers plant faults in both.
- **Multi-target regression audits:** Keep Wave-4U WASI writes off Node's fast native callback, compare Mach-O branch targets using emitted DWARF spans without external tools, and verify AArch64 MV epilogue and NEON byte equality codegen.
- Scaled pure `lib/flac*.aln` (RFC 9639 lossless audio) and `lib/webp_mods/webp*.aln` (VP8/VP8L still + animation) codecs
- **Touch browser bridge:** Turn admission, output records, buffer planning, lazy memory regions and sticky headers of the Wasm bridge are now Typed Alien-S in `ext/touch/web/am_wasm_exports_s.als`, and the AOT core exports its runtime calls directly instead of through 22 C wrappers. Same exports, no larger engine, and sticky-header lookups run 2.4x to 11x faster.
- **AlienDB Mobile file operations:** Moved the descriptor cache, manifest and log pins, rotation and flush policy of an
  open POSIX handle to Typed Alien-S. One C loop performs its requests. The suite replays the recorded system calls of the
  retired C with an error at every traced call, close and fault hook. One fix changes behavior: after a failed flush, a
  read that evicts a dirty file closes it instead of flushing it again, which could report lost data as flushed.
- **AlienDB Mobile edition protocols:** Moved the crash order of creation, preparation and destruction on POSIX, its
  durability conditions and its failure policy from C to one Typed Alien-S table, together with S7 handle admission.
  A test replays the system-call traces of the old C sequences, with a failure at each write, flush, stat, unlink and
  create in twelve scenarios.
- Scaled pure `lib/flac*.aln` (RFC 9639 lossless audio) and `lib/webp*.aln` (VP8/VP8L still + animation) codecs
  across T=1, 2, 3, 4, 8, and 16 via statically separated `pmap-vec` `-par` APIs with 100% bit-exact parity
  (`T1 == T2 == T3 == T4 == T8 == T16 == scalar`), exact sequential first-error order, wave-bounded per-worker
  `with-arena` reclamation and per-worker slice handoff (no full-batch vector capture in `pmap-vec` closures;
  default-heap extra peak RSS `<= +64.0 MiB` across all measured WebP and single-stream FLAC shapes, and up to
  `~+85 MiB` on some 24/32-bit or non-power-of-two FLAC batch-encode shapes), `+0 B` SHA-256 byte-identical
  dual-arch scalar `-Os` binaries (x86-64 and AArch64) and `app_dw_x64 -O2`, zero new files directly in `lib/`,
  zero new `struct`/`data` declarations, zero `src/` or `budgets.json` edits, and `0` new `--opt-notes` fallbacks
  on both x86-64 and AArch64:
  - FLAC (`lib/flac_frame.aln`, `lib/flac_enc.aln`, `lib/flac.aln`): added parallel byte-partitioned CRC-8/CRC-16
    anchor scanner (`scan-frames-par`) with bounded SIMD sync scanning (`find-sync-bounded` via `bytes-find-byte-in`)
    and a per-cut confirmation byte budget (`min(2 * cut_len, 262144)`) preventing quadratic DoS on repeated
    false-header PCM with seamless linear fallback (`scan-frames-bounded` / `scan-seq`); added wave-bounded
    `flac-encode-par`, `flac-encode-opts-par` (overlapping serial RFC 9639 STREAMINFO MD5 with wave 0 frame
    encoding), `flac-encode-batch-par`, `flac-encode-batch-opts-par`, `flac-decode-par`, `flac-decode-opts-par`,
    `flac-decode-full-par`, `flac-decode-batch-par`, and `flac-decode-batch-opts-par` (peeking STREAMINFO headers
    before wave allocation, routing unknown-length `total == 0` and oversized/forged-total streams sequentially in
    single-item scalar waves for strict RSS safety (`+0.0 MiB` under `ALIEN_MAX_HEAP=1073741824`) and exact scalar
    error parity). Note on single-stream MD5 scaling: because RFC 9639 STREAMINFO MD5 hashes raw PCM bytes serially,
    single-stream `flac-encode-par` (with MD5) is bounded by the overlapped serial MD5 pass (~4.7x at T=16 vs ~7.2x
    with MD5 disabled), and single-stream `flac-decode-par` (with MD5) scales ~1.7x vs ~3.6x without MD5, whereas
    batch APIs (`flac-encode-batch-par`, `flac-decode-batch-par` on known-length streams) parallelize independent MD5
    streams across cores (8.1x-10.4x at T=16).
  - WebP (`lib/webp_mods/webp.aln`, `lib/webp_mods/webp_encode.aln`, `lib/webp_mods/webp_anim_enc.aln`, `lib/webp_mods/webp_vp8_enc.aln`): added wave-bounded
    `webp-decode-anim-par` (`<= 16 MiB` RGBA sub-frames/wave, `2 MiB + 24 B/px` worker model under a `120 MiB` peak
    cap), `webp-decode-anim-fold-par` (`<= 4 MiB` RGBA sub-frames/wave with direct scalar step when `k <= 1` so large
    1024x1024 streaming folds stay at `+0.0 MiB` extra RSS), `webp-encode-anim-par` (lossy/lossless and sticky
    auto-crop animations with calibrated per-worker fixed + pixel arena peak capping, `<= 8 MiB` RGBA waves, and
    exact sequential tight-budget re-verification of output/work/working-memory errors), `webp-decode-batch-par`,
    `webp-decode-batch-opts-par`, `webp-decode-batch-ex-par` (upfront RIFF/VP8/VP8L/VP8X header peeking before
    pixel-buffer allocation to reject `16384x16384` decompression bombs while preserving exact sequential first-error
    order, `<= 16 MiB` decoded pixels/wave, `2 MiB + 24 B/px` worker cap, and zero-reparse sequential wave decode
    when `k <= 1`), `webp-encode-batch-par`, `webp-encode-batch-opts-par` (calibrated per-worker fixed + pixel arena
    capping, per-worker image-slice handoff, and `<= 8 MiB` RGBA waves), `webp-encode-vp8-batch-par`, and
    `webp-encode-vp8-batch-opts-par`.
  - Scaling across 256x256..1448x1448 (`taskset -c 64-79`, `ALIEN_POOL_MAX_WORKERS=16`, bit-exact):
    - FLAC (`4M` stereo frames = 64 MiB `i64-vec`; 32x 131k batch): `flac-encode-batch-par` T2 1.99x / T3 2.96x / T4
      3.81x / T8 6.73x / T16 10.39x (`178.22 -> 17.15 ms`), `flac-decode-batch-par` T16 8.10x (`87.56 -> 10.82 ms`),
      `flac-encode-opts-par` (no MD5) T16 7.17x (`148.18 -> 20.66 ms`), `flac-encode-par` (MD5) T16 4.67x
      (`172.24 -> 36.86 ms`), `flac-decode-opts-par` (no MD5) T16 3.60x (`58.63 -> 16.30 ms`), `flac-decode-par` (MD5)
      T16 1.73x (`84.66 -> 48.89 ms`).
    - WebP 256x256 (32x batch and 32-frame anim): `webp-encode-anim-par` (P0) T16 ~5.4x,
      `webp-encode-vp8-batch-par` T16 10.64x (`293.10 -> 27.54 ms`), `webp-decode-batch-par` (VP8) T16 9.66x
      (`40.52 -> 4.20 ms`), `webp-decode-batch-par` (VP8L) T16 7.66x (`13.00 -> 1.70 ms`), `webp-decode-anim-par` T16
      6.42x (`3.24 -> 0.51 ms`), `webp-encode-batch-opts-par` (VP8L P3) T16 ~4.5x.
    - WebP 300x300..1448x1448 (isolated fresh-process T16 vs T1 under calibrated RSS cap):
      `webp-encode-batch-opts-par` distinct noise `128x 300x300` P4 3.14x, `96x 384x384` P3 2.51x, `64x 512x512` P0
      2.59x / P2 RGB 3.34x / P3 1.89x / P6 1.88x; `webp-encode-anim-par` `64x 300x300` P6 1.95x, `32x 420x420` P5
      2.00x / P6 1.87x, `32x 512x512` P0 2.33x / P3 1.98x; `webp-decode-batch-par` `16x 1024x1024` VP8 3.84x / VP8L
      3.72x and `4x 1448x1448` VP8 1.91x; `webp-decode-anim-par` `16x 1024x1024` VP8 3.91x. Note on memory-capped
      large high-preset shapes: to keep every worst-case incompressible workload within `<= +64 MiB` extra RSS, large
      high-preset shapes (`32x 512x512` P6 anim encode, `24x 700x700` P6 batch encode, `1024x1024` VP8L encode, and
      `1024x1024` streaming `webp-decode-anim-fold-par` `<= 4 MiB` RGBA/wave) intentionally fall back to `k = 1`
      (`~1.0x`, `+0.0 MiB`).
  - Isolated fresh-process `T16 - T1` MaxRSS proofs (default heap: `<= +64.0 MiB` across all measured WebP and
    single-stream FLAC shapes; FLAC batch encode stays `<= +42.0 MiB` on 16-bit power-of-two batches and can reach
    `~+85 MiB` on some 24/32-bit or non-power-of-two shapes due to heap-growth steps without growing with batch size):
    FLAC single-stream encode (64 MiB `i64-vec`, MD5 / no MD5) `+52.5 / +33.0 MiB`; FLAC distinct-noise batch encode
    (`24 MiB` wave cap: 16-bit `32x 131k` `+34.5 MiB`, `64x 65k` `+36.0 MiB`, `24x 174k` `+40.1 MiB`, `128x 32k`
    `+42.0 MiB`; 24/32-bit and `40x 100k` up to `+84.5 MiB`);
    FLAC single-stream decode (64 MiB `i64-vec`) `+57.8 MiB`; 2x 4M silent stereo `total == 0` FLAC batch decode
    `+0.0 MiB`; distinct-noise VP8L batch encode `128x 300x300` P4 (`+4.5 MiB`), `64x 512x512` P3/P6 (`-56.2 /
    -48.0 MiB`), `96x 384x384` P3 (`-31.6 MiB`); `webp-decode-batch-par` `16x 1024x1024` VP8/VP8L (`+6.5 / -9.8 MiB`)
    and `4x 1448x1448` VP8 (`+13.4 MiB`); `webp-decode-anim-par` `16x 1024x1024` VP8 (`-15.0 MiB`); 63 padded small
    WebPs (100k JUNK chunks each) + 1 large WebP runs in `36 -> 43 ms` (`1920x1920`) and `52 -> 52 ms` (`2560x2560`,
    `k = 1` zero-reparse); hostile 16x `16384x16384` WebP bombs, 16x forged FLAC headers, and 10,000 empty-item floods
    reject immediately under `ALIEN_MAX_HEAP=50000000`. Known limitation under `ALIEN_MAX_HEAP` (e.g. `1 GiB` cap):
    disabling LOS shifts large buffers into the copying old-gen, so `T>=2 - T1` extra RSS is workload- and
    harness-dependent and is not bounded to `+64 MiB` (measured up to `~+137 MiB` on large distinct-image WebP/FLAC
    batches).
  - Extended `tests/stdlib/media/audio_test.aln`, `tests/stdlib/media/audio_regress_test.aln`, and
    `tests/stdlib/media/gif_webp_test.aln` with T1..T16 parity (mono/stereo 8/16/24-bit, non-4096 tails, false
    `0xFFF8` sync payloads, 2 MiB false-header verbatim DoS timing regression, `scan-seq` false-sync fallback,
    segment `want-next` gap rejection, late-slice sample-range error, forged STREAMINFO `total` and `total == 0`
    batch decode, VP8/VP8L/alpha/auto-crop animations, tight-budget exact error parity across VP8/VP8L/auto-crop,
    exact `total_work - 1` (`1469707`) anim-decode work re-check mutant kill, dual-error first-error-order checks,
    16x `16384x16384` WebP bomb rejection, and nested `pmap-vec` deadlock checks).
- **`alien-ir-verify` false positives:** Carry tag-2 string proofs through cross-block register copies in x86-64 interprocedural parameter analysis (`os_kernel.aln` `-O2`) and match AArch64 A-CSP tag guards whose `tst` and `b.cond` are split by constant or register moves (`json_par.aln` `-O2`), with no codegen or budget change.
- **Warm KVM build and AlienOS `par-let`:** `alien-ir-verify` now treats an adjacent x86-64 `setcc r8; movzx r, r8` pair
  as exactly 0 or 1 even when `r` last held a static pointer, so the warm KVM bench verifies again. Both AlienOS targets
  compile again: the serial `rt_b_par_run` fallback is back outside the `portable` arm. No other target's code changes.
- **AArch64 `-O2` `alien-ir-verify` false positives:** Dump evidence no longer names the x27 heap bump or a scheduled
  neighbour's `csel` as the definition of a value (`asn1.aln`, reverse-load loops), a value keeps its definition when a
  codeless same-arm select shares its register, and the static-label return summary follows a delta `movk` across a
  fall-through branch (`dsp_spectral.aln`). Emitted code is unchanged.
- [Windows x64 ACR](acr.md#standard-input-and-hash-builtins) supports offloaded `read-line` and the SHA-256, SHA-1, HMAC, HKDF-SHA256 and CRC32C builtins.
- Sharded [ETS tables](acr.md#6-native-windows-x64-x86-64-pc-windows-msvc) now build and run on Windows x64 ACR.
- **AArch64 isel and ABI codegen optimizations:** Unify shift emission (`xa-be-a64-emit-shift`), streamline AArch64 instruction selection and call-ABI lowering (`xa_be_a64_{abi,isel_a,isel_b}.aln`), shrink compiler RW `.bss` and Darwin text size, and add `tests/multi_target/aarch64/a64_isel_abi_opt_test.aln`.
- **AArch64 API/ELF emitter and terminator fast paths:** Optimize AArch64 ELF branch-relaxation/layout and terminator emission (`xa_be_a64_{api_a,api_b,elf,term}.aln`), improving `-O1` compile speed, shrinking `traits_demo -Os` by 2,016 B, and adding `tests/multi_target/aarch64/a64_api_elf_opt_test.aln`.
- Scaled pure-stdlib structured data parsers, formatters, and validators across `T = 1, 2, 3, 4, 8, 16` cores with
  explicit, statically separated `pmap-vec` `-par` APIs (`lib/data/csv_par.aln`, `lib/jtools/jsonl_par.aln`,
  `lib/jtools/jsonl.aln`, `lib/jtools/json_par.aln`, `lib/document_mods/jsonschema.aln`), strict 100%
  bit-exact parity (`T1 == T2 == T3 == T4 == T8 == T16 == scalar`), exact sequential first-error order,
  streaming byte-capped `<= +64 MiB` extra peak RSS (`T16 - T1`) across CSV, JSON batch (`parse-batch-par`,
  `stringify-batch-par`), `encode-lines-par`, and JSON Schema batch validation workloads (including adversarial
  60 MiB / nested wide-map / large array-of-objects / `16 x (list <3 MiB>)` inputs; see JSONL note below for
  uncapped GC-slack RSS vs minimum-heap delta on `parse-lines-par` and `filter-encode-lines-par`), `+0 B` SHA-256
  byte-identical dual-arch scalar `-Os` binaries on both `x86-64-linux` and `aarch64-linux` plus `app_dw_x64 -O2`,
  and `0` new `@opt-hot` / `--fail-on-opt-fallback` fallbacks on both `x86-64-linux` and `aarch64-linux`:
  - **Parallel CSV (`data.csv_par`)**: added `csv-parse-par`, `csv-parse-opts-par`, `csv-parse-flat-par`,
    `csv-parse-flat-opts-par`, `csv-format-par`, `csv-format-opts-par`, `csv-format-table-par`, and
    `csv-format-table-opts-par`, plus full `CsvFlat` offset/US/RS invariant validation in `csv-build-flat`. Uses an
    8-byte SWAR parallel quote-parity boundary scanner to find exact RFC 4180 record boundaries across quoted
    newlines, escaped quotes (`""`), CRLF/LF/CR, BOM, custom delimiters/quotes, ragged vs strict columns, and
    clamped limits (`max-bytes`, `max-rows`, `max-cols`, `max-cells`, `max-field-bytes`), with byte-bounded `with-arena`
    waves and direct single-row fallback for oversized cells. Warm 30-32 MiB scaling (`T1 -> T2 -> T16`):
    `csv-parse-flat-par` LF 2.48x at T2 / 4.50x at T16 (`133.5 -> 53.8 -> 29.7 ms`), quoted+CRLF `csv-parse-flat-par`
    1.09x at T2 / 3.40x at T16 (`117.8 -> 108.3 -> 34.7 ms`). Boxed `csv-parse-par` (`0.61x` at T2, `1.06x` at T16)
    and fast unquoted `csv-format-par` (`0.63x` at T2, `1.03x` at T16) pay `pmap-vec` heap-graph/wave-copy overhead at
    low thread counts; prefer `csv-parse-flat-par` or `T >= 8` on heavier workloads.
  - **Parallel JSONL (`jtools.jsonl_par`, re-exported from `jtools.jsonl`)**: added `jsonl-default-opts` /
    `jsonl-opts-with-max-{lines,bytes,depth}` (with safe `< 3` lane guards), `parse-lines-par` (`jsonl-parse-par`,
    unlimited lines matching scalar), `parse-lines-opts-par` (`jsonl-parse-opts-par`), `jsonl-parse-vec[-opts]-par`,
    `encode-lines-par` (`jsonl-encode-par`), `encode-lines-opts-par` (`jsonl-encode-opts-par`), and
    `filter-encode-lines-par` with carry-free exact RFC 8259 whitespace SWAR (`{9, 10, 13, 32}`), exact 1-based
    physical line numbers, zero-alloc blank-line wave skipping, byte-and-record-capped dense waves, and byte-bounded
    adaptive encode waves (256-item initial probe, 2 MiB wave target, organic `!strbuf` growth without Wave-0 bimodal
    over-reservation; small records scale cleanly while multi-KB records can be faster at T1 due to wave-copy
    overhead). Warm ~30 MiB scaling (`T1 -> T2 -> T16`): `filter-encode-lines-par` 1.81x at T2 / 5.44x at T16
    (`118.1 -> 65.2 -> 21.7 ms`), and boxed `parse-lines-par` 0.59x at T2 / 1.33x at T16 (`92.8 -> 156.9 -> 69.8 ms`;
    crosses over at `T >= 4..8` due to decoded AST transfer). Memory note on large arrays-of-objects JSONL lines:
    under the uncapped default GC, heap-slack swings can push `T16 - T1` RSS above `+64 MiB` on `parse-lines-par`
    (up to `+147..+228 MiB` median, while T1 alone swings `262..402 MiB`) and `filter-encode-lines-par` (up to
    `+67..+89 MiB`), whereas true working-set overhead measured by smallest succeeding `ALIEN_MAX_HEAP` is at most
    `+38 MB` for `parse-lines-par` and `+3 MB` for `filter-encode-lines-par`.
  - **Parallel JSON Batch (`jtools.json_par`) & JSON Schema Batch Validation (`jsonschema`)**: added `parse-batch-par`
    (`json-parse-batch-par`), `parse-batch-opts-par` (`json-parse-batch-opts-par`), and adaptive 2 MiB wave-bounded
    `stringify-batch-par` (`json-stringify-batch-par`, probing `<= 8` items in Wave 0 and capping active wave workers
    to `min(k, wave-items)` with live-ancestor `32 * map-len` key budget restored on map close) in `lib/jtools/json_par.aln`
    (keeps `T16 - T1` extra RSS `<= +36 MiB` across small and large array-of-objects batches; small records scale at
    `T >= 2..16` while large multi-hundred-KB items limit active workers per 2 MiB wave and can be slower at low `T`;
    boxed `parse-batch-par` 1.07x at T2 / 1.20x at T16), plus `js-validate-batch-par` (`jsonschema-validate-batch-par`),
    `js-valid-batch-par` (`jsonschema-valid-batch-par`), and `js-validate-text-batch-par`
    (`jsonschema-validate-text-batch-par`) in `lib/document_mods/jsonschema.aln` (warm ~30 MiB scaling:
    `js-validate-text-batch-par` 1.60x at T2 / 5.99x at T16 `82.3 -> 51.3 -> 13.8 ms` with shared `(res/Ok nil)` and
    per-wave `with-arena` `JVal` reclamation; `js-valid-batch-par` 1.69x at T2 / 4.30x at T16 `14.8 -> 8.8 -> 3.45 ms`).
  - Added `tests/stdlib/formats/json/data_par_test.aln` wired into `tests/run_pkg_test.aln` (`csv`, `pkg`, and
    `jsonschema` suites passing across `-O1`, `-O2`, `GC64K`, AArch64 `qemu-aarch64`, nested `pmap-vec`,
    quoted-newline/CRLF boundary sweeps, SWAR borrow & control-byte regressions, `jc-push-esc` escaping / invalid
    UTF-8 / `f64` edges / bigints / non-string map keys / depth `11..13` & `127..129` parity, nested wide-map
    cumulative ancestor key-budget & deep sibling-map restoration, large arrays-of-objects batch parity, forged
    `CsvFlat` invariant checks, cross-wave `> 8,192` / `> 4.5 MiB` mutant killers, dual-error first-error order,
    `> 5M`-line unlimited JSONL and `5.1M`-cell CSV flat error parity, `16 x (list <3 MiB>)` soft-stop RSS parity,
    and 16 MiB floods + `1,048,577` `{}` schema + `1.5M` empty stringify + bimodal JSONL encode under
    `ALIEN_MAX_HEAP=50000000`).
- The ML runtime library's 1,540-line C self-test is now two pure-Alien suites, `guard` and `dlopen`, of
  `tests/ml/m21_rt_cuda_selftest_ffi_test.aln`. Full gates require the exact suite list, checks that cannot run print
  `[SKIP]`, and the `m19` warm-call allocation checks fail if their heap counter stops working.
- Optimized AArch64 assembler/peephole passes (`src/be/a64/xa_be_a64_asm_a.aln`,
  `src/be/a64/xa_be_a64_asm_b.aln`, `src/be/a64/xa_be_a64_r5_leaf_b.aln`): constant/delta `movk` &
  `+-4095` `add-i`/`sub-i` reuse (preserving `rt_alloc`/`rt_alloc_clo` verifier fences), intra-block
  `[sp]`/`[x29]` store-to-load forwarding, `x16`/`x17` adjacent frame load, TC->frame copy, and
  `[x28, #>=512]` store pairing, multi-store `movz 0 -> xzr`, `orr-bm`, and `(add-i|sub-i)`+mem folding
  with zero-alloc fast-path prescans (`-0.35%..-0.89%` faster AArch64 `-O1` compile speed, `-2,752 B` on
  `pathfind -O2`, `-576 B` on `pathfind -Os`, `-112 B` on `hello_darwin_a64 -O2`, `0` `.bss` growth,
  `0` `f64-fma`, `0` x86-64 drift); verified by `tests/multi_target/aarch64/a64_asm_leaf_opt_test.aln`,
  `a64_peep_opt_test.aln` (`5200/5200` fuzz), `xa-air-rt-selftest`, `alien-ir-verify`, and AArch64 TV
  binding (68/68 tamper kills).
- Optimized AArch64 PAL/FFI, lock, and TCP runtime kernels (`src/air/rt/xa_air_rt_pal_ffi.aln`,
  `src/air/rt/xa_air_rt_w2_par_lock.aln`, `src/air/rt/xa_air_rt_w2_par_tcp.aln`): 16B-aligned ARMv8.5-A
  MTE-safe NEON `rt_ffi_read_cstr` & `rt_ffi_cstr_to_val` (zero cross-granule loads across 28,464
  synchronous MTE test cases), lock/atomic contention tightening, and TCP/socket buffer fast paths with
  `0` `.bss` growth and `0` x86-64 template drift; verified by
  `tests/multi_target/aarch64/a64_rt_pal_lock_tcp_test.aln`, `xa-air-rt-selftest`, `alien-ir-verify`, and
  AArch64 TV binding (68/68 tamper kills).
- Expanded AArch64 peephole optimizations and R5 NEON media leaves (`src/be/a64/xa_be_a64_peep.aln`,
  `src/be/a64/xa_be_a64_r5_leaf.aln`): shift/bitfield (`ubfm`/`sbfm`/`ubfx`/`sbfx`) + `tbz`/`tbnz` folding,
  extended `cset`-gap fusion (`csinc`/`csinv`/`csneg`/`fcsel`/`cbz`/`tbz0`/`eor-bm`/`neg-r`), 12-bit
  `movz`+ALU/compare & `csel` `xzr` folding, branchless PNG Paeth bpp=1, SWAR 5-insn JPEG 0xFF scan, and
  NEON 8x8 `fdct8x8` transpose with `-1.04%` faster AArch64 `-O1` compile speed, `-288 B` compiler `.bss`,
  `0` `f64-fma`, and `0` x86-64 template drift; verified by
  `tests/multi_target/aarch64/a64_peep_r5_opt_test.aln`, `a64_peep_opt_test.aln` (`5200/5200` fuzz),
  `xa-air-rt-selftest`, `alien-ir-verify`, and AArch64 TV binding (68/68 tamper kills).
- Scaled Alien's pure-stdlib compression codecs (`lib/compressors_mods/zstd.aln` / `lib/compressors_mods/zstd_fse.aln`, `lib/compressors_mods/deflate.aln` /
  `lib/compressors_mods/deflate_enc.aln` / `lib/compressors_mods/deflate_inf.aln` / `lib/compressors_mods/deflate_stream.aln`, `lib/compressors_mods/lz4.aln`, and `lib/compressors_mods/brotli.aln` /
  `lib/compressors_mods/brotli_huff.aln`) across `T=1, 2, 3, 4, 8, 16` cores via wave-bounded `pmap-vec` `-par` APIs with 100%
  RFC/CLI wire interop (`zstd -dc`, Python `compression.zstd`, `gzip -dc`, Python `gzip`, `lz4 -dc`, and Node
  `zlib.brotliDecompressSync` / `zlib.brotliCompressSync`), exact bit-for-bit determinism (`T1 == T2 == T3 == T4 ==
  T8 == T16`), strict `<= +64 MiB` extra parallel RSS at both `T=4` and `T=16` across all 14 isolated fresh-process
  64 MiB real Alien stdlib corpus compress/decompress, 128 MiB multi-frame bombs (`cap = 64 MiB`), and 16 MiB
  empty-frame floods (`ALIEN_MAX_HEAP=50000000`; worst-case extra RSS `+40.2 MiB`), `+0 B` SHA-256 byte-identical
  scalar `-Os` binaries on BOTH x86-64 AND AArch64 (10/10 + `app_dw_x64 -O2`), zero new files in `lib/`, zero new
  `struct`/`data` types, zero `src/` or `budgets.json` edits, and `0` new `@opt-hot` fallbacks on x86-64 and AArch64:
  - Zstandard (`lib/compressors_mods/zstd.aln`, `lib/compressors_mods/zstd_fse.aln`): added pure RFC 8878 LZ77 + predefined Appendix A FSE frame
    encoder (with per-block `with-arena` reclamation and 60-bit packed repeat offsets) and wave-bounded
    `zstd-compress-par`, `zstd-compress-level-par`, `zstd-compress-opts-par`, `zstd-decompress-par`, and
    `zstd-decompress-opts-par` (`<= 512 KiB`/worker non-LOS direct-leaf waves, O(N_frames) pre-scanned LOS `!u8-vec`
    output with zero-copy `bytes-from-tvec` freeze, and exact `est-sum` accounting for large frames). On 64 MiB
    real Alien stdlib corpus (isolated-process 3-run medians): compress `9.09x` at T16 (`618 -> 68 ms`, `-1.5 MiB`
    at T4 / `+19.7 MiB` at T16); decompress `2.65x` at T16 (`151 -> 57 ms`, `+8.9 MiB` at T4 / `+37.5 MiB` at T16;
    single-frame delegates at `+0.0 MiB`, `32 x 2 MiB` frames scale `1.91x` at `+61.6 MiB`); 128 MiB multi-frame
    bomb rejects in `29 ms` (`+13.2 MiB` at T4 / `+28.6 MiB` at T16); 16 MiB empty-frame flood under
    `ALIEN_MAX_HEAP=50000000` peaks at `16.5 MiB` (`-16.5 MiB` vs T1).
  - GZIP / DEFLATE (`lib/compressors_mods/deflate.aln`, `lib/compressors_mods/deflate_enc.aln`, `lib/compressors_mods/deflate_inf.aln`, `lib/compressors_mods/deflate_stream.aln`): added
    deterministic multi-member RFC 1952 `gzip-compress-par`, `gzip-compress-level-par`, `gzip-compress-opts-par`,
    `gzip-decompress-par`, `gzip-decompress-opts-par` (supporting both `AL` and standard BGZF `BC` hints with
    `<= 512 KiB`/worker non-LOS direct-leaf waves, per-member `with-arena`, pre-scanned LOS `!u8-vec` output, and
    exact scalar fallback on spoofed hints or errors), `deflate-compress-batch-par`, `deflate-decompress-batch-par`,
    and `zlib-stream-inflate-batch-par`. On 64 MiB stdlib corpus (3-run medians): gzip compress `7.30x` at T16
    (`701 -> 96 ms`, `-1.5 MiB` at T4 / `+25.5 MiB` at T16); gzip decompress `3.31x` at T16 (`195 -> 59 ms`,
    `-29.9 MiB` at T4 / `-7.1 MiB` at T16); 128 MiB bomb rejects in `31 ms` (`+24.8 MiB` at T4 / `+40.2 MiB` at
    T16); 16 MiB empty-member flood peaks at `16.5 MiB` (`-16.5 MiB` vs T1).
  - LZ4 (`lib/compressors_mods/lz4.aln`): added independent-block (`B.Indep = 1`) RFC LZ4 frame `lz4-compress-par`,
    `lz4-compress-opts-par`, `lz4-decompress-par`, and `lz4-decompress-opts-par` supporting both independent-block
    frames and concatenated multi-frame streams (shared LOS `!u8-vec` output with zero-copy `bytes-from-tvec` freeze,
    direct-into-`dst` multi-block and scalar/linked tail frames, non-LOS `<= 240 KiB` chunked worker handoff for
    `> 512 KiB` decoded outputs with zero `gc-trim!` calls, per-block `with-arena`, and 0-spill
    `lz4-pack-indep-4`/`lz4-pack-indep-8`). On 64 MiB stdlib corpus: compress `6.19x` at T16 (`-7.5 MiB` T4 /
    `-5.2 MiB` T16); decompress `1.98x` at T16 (`-44.6 MiB` T4 / `-18.2 MiB` T16); across the 17-shape stock `lz4`
    CLI corpus (`256 KiB`, `1 MiB`, `4 MiB`, `8 MiB`, mixed `16 x 256 KiB + 60 MiB` `-BI`/`-BD`, and `-B6`/`-B7`
    indep), observed extra RSS peaks at `+53.0 MiB` at both T4 and T16 (strictly within the `<= +64.0 MiB` ceiling)
    with zero `gc-trim!`, and `64 x 1 MiB` frames with 10M live list cells run `1.7x-2.5x` faster than T1; 128 MiB
    multi-frame bomb `-27.7 MiB` T4/T16.
  - Brotli (`lib/compressors_mods/brotli.aln`, `lib/compressors_mods/brotli_huff.aln`) & adaptive batch halving (`lib/compressors_mods/deflate.aln`,
    `lib/compressors_mods/deflate_stream.aln`, `lib/compressors_mods/brotli.aln`): added pure RFC 7932 LZ77 + canonical Huffman `brotli-compress`
    (per-64 KiB meta-block `with-arena` reclamation, exact RFC 7932 FIFO distance ring, uncompressed fallback, and
    explicit `67,043,328`-byte max input limit) plus O(N) wave-planned `brotli-compress-batch-par` (`<= 8 MiB`
    wave input cap; distinct `64 x 1 MiB` stdlib `6.28x` at `-3.0 MiB` T16, incompressible random `3.66x` at
    `+51.0 MiB` T16), `brotli-decompress-batch-par`, `brotli-decompress-batch-budget-par`, and
    `brotli-decompress-batch-aux-cap-par`. Adaptive `active / 2` halving (halving only when `>= 3` overflowing
    workers remain in the wave, while sequentially retrying isolated outliers without reducing parallelism) keeps all
    3 batch decompressors scaling in parallel on uniform `1.25 / 2 / 4 MiB` items, multi-oversized batches
    (`5-of-16` and `7-of-16` @ `1.25 MiB`), and mixed outlier batches (`1 x 20 MiB + 176 x 256 KiB`); 1,000,000 empty
    Brotli streams compress in `53 ms` and decompress in `25 ms` (strictly O(N)).
  - High-ratio (`>100x`) repetitive 64 MiB ZSTD (`+7.1 MiB` T4 / `+37.0 MiB` T16) and GZIP (`-30.2 MiB` T4 /
    `-4.0 MiB` T16) and 512 KiB no-FCS ZSTD (`-20.7 MiB` T4 / `+9.1 MiB` T16, `3.31x` speedup) stay strictly
    `<= +64 MiB` extra RSS via Wave-0 empirical sizing, RFC 8878 block-header output upper bounds, and 2/3-limit cap
    jumps.
  - Expanded `tests/stdlib/codec/{lz4_test,zstd_test}.aln`, `tests/stdlib/codec/compression/{deflate_w7u_test,deflate_stream_test}.aln`,
    and `tests/stdlib/checked/brotli_checked_test.aln` with `T=1/2/3/4/8/16` parity, +/-1 boundaries, >256-frame/item
    multi-wave, 2.5 MiB multi-wave LOS output + large-frame parity, 16,384-item O(N) Brotli multi-wave batch, spoofed
    FEXTRA hint resilience, BGZF, hostile bombs, empty-frame floods, dual-error precedence, nested `pmap-vec`, genuine
    T=16 soft-cap retry, adaptive halving & partial-worker preservation on all 3 batch decompressors, ZSTD 3-byte
    sequence count (`nseq=32,548`), cross-block repeat-offset order, 64 MiB error parity, no-FCS waves, Brotli distance
    ring & 65,520 B window edge, LZ4 parallel block/content checksum, content size & `lz4-dec-scalar-blocks!`
    content-size/content-checksum/multi-frame-cap coverage, and deflate exact cumulative encode budget (+/-1) plus
    full-wave 18-item oversized encode retry coverage.
- Ported seven C hosts of the multi-target library tests, the mobile ML sampler harness and the thread split of the mobile
  ML benchmark to Alien. The [hosts](../tests/multi_target/fixtures/lib_host_util.aln) now also run the Android objects on
  glibc for both ISAs, and they call the libraries through assembly probes that check callee-saved registers and the
  caller's stack. Plain C callers still use the generated headers.
- Proved 77 claims about decision rules of the [database](db.md), the [web framework](mvc.md), the [data warehouse](dw.md)
  and the compiler's capability check, over code extracted from the shipped sources. They cover in-doubt transactions,
  replica quorums, log frames, page slots, recovery targets, serializable isolation, redirects, session nonces,
  repository writes, sync cursors and stripe pruning. `make verify` plants 130 faults in those sources, and Lean refutes
  the claims for every one. It also fails when a caller stops asking a proved rule.

- Optimized AArch64 bignum arithmetic and bytes/vector hot kernels (`src/air/rt/xa_air_rt_w1_num_big.aln`,
  `src/air/rt/xa_air_rt_w1_data_bytes.aln`): tighter carry/borrow & Barrett division loops, 4x-unrolled
  `rt_b_i32_vec_filter_sel` and strictly sequential IEEE-754 `rt_b_f64_vec_dot_sel` (`0` `f64-fma`),
  GPR-resident `rt_w1d_u8_swizzle16` (`1.33x`), `vec_filter_dot_sel` (`1.24x`), `big_str_parse_fmt` (`1.13x`),
  and `big_div_fix` (`1.12x`), shrinking compiler RW `.bss` by `-55,136 B` and `hello_darwin_a64 -O2` by `-56 B`
  `__text` (`-40 B` file) with `0` x86-64 template drift; verified by
  `tests/multi_target/aarch64/a64_rt_num_big_bytes_test.aln`, `xa-air-rt-selftest`, `alien-ir-verify`, and
  AArch64 TV binding (68/68 tamper kills).
- Optimized AArch64 string, HTML-scan, and vector data runtime kernels (`src/air/rt/xa_air_rt_w1_data_str.aln`,
  `src/air/rt/xa_air_rt_core_str.aln`): frameless nursery bump + 16B/64B NEON & 8B SWAR `string-downcase`,
  overlap-safe NEON `rt_w1d_u8_move`, lowered NEON thresholds in `rt_b_vec_make`/`rt_w1d_blit2d_rows`, NEON
  `rt_vec_slow`/`rt_vec_set_raw`, and boxed `vec-append`/`vec-push`/`vec-sub` fast paths (`vecx 1.44x`,
  `eq48 1.43x`, `html4k 1.28x`, `dc64 1.20x`, `find 1.14x`) with `+0 B` `hello_darwin_a64` delta, `0` `.bss`
  growth, and `0` x86-64 template drift; verified by `tests/multi_target/aarch64/a64_rt_str_data_test.aln`,
  `xa-air-rt-selftest`, `alien-ir-verify`, and AArch64 TV binding (68/68 tamper kills).
- Optimized AArch64 GC scanning, write barriers, remset compaction, sparse handle bitmaps, and weak-symbol
  sweeping (`src/air/rt/xa_air_rt_w1_sys_gc.aln`, `src/air/rt/xa_air_rt_w1_sys_gc_b.aln`): zero-spill root/frame
  leaves, 5-insn immediate-tag write-barrier fast exit (`rt_rem_slot`), `ctz` (`rbit+clz`) 62-bit handle
  bitmap traversal, 64B NEON symbol-bucket sweep, and frameless call-free `rt_w1s_sbin_reindex`, shrinking
  `hello_darwin_a64 -O2` by `-824 B` (`-752 B` `__text`), Linux `hello_pure -Os` by `-1,320 B`, and compiler RW
  `.bss` by `-124,176 B` with `0` x86-64 template drift; verified by
  `tests/multi_target/aarch64/a64_rt_sys_gc_test.aln`, `xa-air-rt-selftest`, `alien-ir-verify`, and AArch64
  TV binding (68/68 tamper kills).
- Scaled pure-stdlib image codecs and 2D vector rasterizer (`lib/image_mods/png.aln`, `lib/image_mods/png_enc.aln`, `lib/image_mods/png_decode.aln`,
  `lib/image_mods/jpeg.aln`, `lib/image_mods/jpeg_enc.aln`, `lib/image_mods/jpeg_fdct.aln`, `lib/image_mods/jpeg_color.aln`, `lib/graphics_mods/raster.aln`,
  `lib/graphics_mods/raster_scan.aln`) across `T = 1, 2, 3, 4, 8, 16` cores with explicit statically-separated `pmap-vec` `-par`
  entry points, 100% bit-exact pixel/wire parity, exact sequential first-error order, `T=2`/`T=3` sentinel padding,
  strict `<= +64 MiB` extra parallel RSS even on high-entropy pseudo-random noise 4K images and 16x 1024x1024 batches
  (5-run fresh-process medians at T=16 vs T=1: uncapped `-10.5 MiB` on 4096x4096 q90 noise JPEG `DRI=0` opt Huffman
  and fast, `+0.0 MiB` on 4096x4096 q90 noise JPEG `DRI=256`, `-3.0 MiB` on 3840x2160 q90 noise JPEG fast, `+6.0 MiB`
  on 4096x4096 48-shape Raster, `+20.9 MiB` on 16x 1024x1024 RGBA noise PNG batch encode, `-5.7 MiB` on 16x 1024x1024
  RGB noise JPEG batch encode; under hard cap `ALIEN_MAX_HEAP=200000000`: `+9.0 MiB` on 4096x4096 q90 noise JPEG
  `DRI=0` opt Huffman and `+0.0 MiB` on fast), `0` new `--opt-notes --fail-on-opt-fallback` fallbacks across all 9
  modified `lib/` modules on both `x86-64-linux` and `aarch64-linux`, and `+0 B` SHA-256 byte-identical binaries on
  all 6 dual-arch scalar `-Os` wrappers plus `app_dw_x64 -O2` (zero new structs, zero new files in `lib/`, zero
  `src/` or `budgets.json` edits):
  - **PNG**: `png-encode-par` / `png-encode-opts-par` (wave-bounded `<= 16 MiB`/wave parallel row-strip filtering:
    4.78x on 2048x2048 L0 adaptive at T=16), `png-encode-batch-par` / `png-encode-batch-opts-par` (per-item arena
    reclamation and 3x+512 KiB working-set wave budgeting: 12.49x on 32x 256x256 RGBA L6 and 2.57x at `+20.9 MiB` RSS
    on 16x 1024x1024 RGBA noise L6 at T=16), and `png-decode-batch-par` / `png-decode-batch-opts-par` /
    `png-decode-image-batch-par` / `png-decode-image-batch-opts-par` (IHDR-peeked `<= 48 MiB`/wave: 11.39x on 32x
    256x256 at T=16).
  - **JPEG**: `jpeg-encode-par` / `jpeg-encode-fast-par` / `jpeg-encode-opts-par` (arena-scoped wave-bounded Pass-1
    R5 FDCT+quant with 5.7 KiB histogram-only trimming, O(T) DC-predictor boundary stitching, and Wave-1-sized
    `!strbuf` parallel bit-aligned Pass-2 Huffman emission even at `DRI=0`: 10.01x at `DRI=0` and 8.97x at `DRI=128`
    on 2048x2048 RGB8; on 4096x4096 q90 noise `DRI=0`, 10.65x-11.09x opt Huffman at `-10.5 MiB` uncapped / `+9.0 MiB`
    under `ALIEN_MAX_HEAP=200000000` and 1.55x-1.56x fast at `-10.5 MiB` uncapped / `+0.0 MiB` under
    `ALIEN_MAX_HEAP=200000000` -- candid note: 4K noise scalar opt takes the streaming scalar path while parallel uses
    R5 multi-wave with 4-worker wave cap to stay strictly within `<= +64 MiB` under hard heap caps; `DRI>0` frames
    above scalar's `worst-tok-bytes <= 32 MiB` cap fall back to streaming scalar at `+0.0 MiB` RSS, and 1-pass
    `DRI=0` `T<=3` delegates to fused scalar for 1.00x parity; 100% byte-identical), `jpeg-decode-par` /
    `jpeg-decode-opts-par` / `jpeg-decode-image-par` / `jpeg-decode-image-opts-par` (parallel baseline 4:2:0 DRI bands
    with exact 2-row fancy-upsampling seam stitching: 7.43x on 2048x2048 at T=16), plus wave-bounded
    `jpeg-encode-batch-par` / `jpeg-decode-batch-par` (14.15x encode and 7.51x decode on 32x 512x512, and 4.04x at
    `-5.7 MiB` RSS on 16x 1024x1024 RGB noise encode at T=16).
  - **2D Rasterizer**: `canvas-fill-path-par`, `canvas-stroke-path-par`, and `canvas-render-scene-par` (parallel
    path/stroke prep preserving exact first-error order even before `DrawClear`, f64-clamped edge bounds matching
    scalar on extreme coordinates such as `1.0e19` and `5.0e18`, 0-ULP exact scalar 64-row strip edge accumulation
    swept across band-local row offsets in `raster_scan/px32-fill-ops-band` with upfront `max-op-bw` strip buffer
    sizing and exact `step-lin-t0` linear/radial seam stepping across all `T=1..16`, `<= 4 MiB`/wave band pixels:
    8.62x on 1024x1024, 10.16x on 2048x2048, and 10.02x on 4096x4096 48-shape mixed scenes at T=16).
  - Expanded `tests/stdlib/media/{png_test,jpeg_test,raster_test}.aln` with boundary dimensions (`1x1`, `1x17`, `17x1`,
    `33x65`, `128x65`, `131x197`), huge-f64 coordinate fill/stroke regressions (`1.0e19`, `5.0e18`, `-1.0e19`), 0-ULP
    radial gradient seam `y=33` and single-shape diagonal edge regressions across `T=1,2,3,4,5,8,9,10,11,12,13,15,16`,
    targeted `q=100` `0xFF` seam byte-stuffing and multi-wave R5 noise mutant killers (`8192x176 q90 fast`,
    `8192x352 q100 opt` at `T=4`, empirically killing cross-wave DC carry, histogram DC carry, bit carry, and
    histogram merge mutations), dual-error-order, hostile 16384x16384 bombs, nested `pmap-vec`, and `-O1`/`-O2`/GC64K/
    live `qemu-aarch64` parity.
- Scaled pure `lib/compress/` (`bzip2`, `xz`, `snappy`, and `archive` PKZIP) multi-core `pmap-vec` pipelines across
  `T=1..16` (including real `T=2` and `T=3` parallelism via 4-lane no-op padding while capping active tasks at
  `min(threads, 16)`) with 100% bit-exact and error-exact parity, RFC/CLI interop (`bzip2 -dc`, `xz -dc`, `unzip -tq`,
  and Lean-verified `snappy_checked`), zero `-Os` bloat on scalar-only callers (`+0 B` SHA-256 byte-identical on BOTH
  `x86-64-linux` and `aarch64-linux` across all four scalar `-Os` binaries plus `app_dw_x64 -O2`), strict `<= +64 MiB`
  extra parallel RSS across EVERY valid and error encode/decode path on 64 MiB inputs and hostile streams, zero `src/`
  or `budgets.json` edits, and `0` opt fallbacks (`--opt-notes --fail-on-opt-fallback` exit `0` on all four new
  parallel modules on both x86-64 and AArch64):
  - Added dedicated pure `--caps none --strict-types` helper modules `compress.bzip2_par`, `compress.xz_par`,
    `compress.snappy_framed`, and `compress.archive_par` (all zero-struct internally so AArch64 scalar `-Os` emits
    zero unused struct tag strings) exporting explicit `-par` entry points on the parent modules:
    - Bzip2: `bzip2-encode-par` / `bzip2-encode-opts-par` (delegates small caps `<= 256 KiB` or `max-block < 1000`
      straight to scalar before pre-scanning + cap-bounded zero-alloc SWAR RLE1 boundary pre-scan + per-wave
      `with-arena` and `gc-trim!` parallel BWT/MTF/Huffman capped at 16 workers on L1..L5, 6 on L6, and 4 on L7..L9 +
      32-bit word bit-stream stitching, bit-identical to sequential) and `bzip2-decode-par` / `bzip2-decode-opts-par`
      (delegates directly to zero-GC scalar `bzip2-decode-opts` at T=1 and on tiny `<= 3`-block `< 8 KiB` streams;
      bit-aligned 48-bit magic scan + working-set-capped waves of up to 8 workers on L1..L5 and 6 workers on L6..L9
      with Wave-0 output pre-sizing snapped to `maxo` above 75% of cap, bounding high-expansion waves (`est-out > 2 *
      budget`) to 3 workers (or 2 workers when `est-out > 6 MiB`) with pre-sized worker RLE1 buffers, applying the
      `2 * budget` per-worker cap only when `est-out <= 2 * budget`, calling tail-position `gc-trim!` ONLY on oversized
      sparse-block fallback, `>= 16 MiB` `dst` growth, and 16 MiB output-boundary crossings of high-expansion waves
      while ordinary decode waves never trim so large live caller heaps stay full speed, single-block isolation of
      `> 13 MiB` oversized run-heavy blocks before immediately resetting `est-out` on ordinary blocks to resume
      parallel waves, and exact sequential first-error order across multi-block and concatenated streams).
    - XZ: `xz-encode-par` / `xz-encode-opts-par` (bit-identical and error-identical multi-block XZ across all 4 Check
      IDs with per-block `with-arena` hash-chain reclamation, per-wave `gc-trim!`, and sequential fallback on errors or
      output within 64 KiB of cap) and `xz-decode-par` / `xz-decode-opts-par` (O(num_blocks) backwards Stream Footer +
      Index pre-validation validating 0-block empty members in O(1) memory without storing them, read-only header CRC
      pass + flat stride-10 `i64-vec` jobs with 0 PWF/LICM fallbacks, pre-allocation delegation to scalar
      `xz-decode-opts` whenever any block exceeds the 16 MiB single-block/wave budget so oversized `2 x 32 MiB` streams
      add `+0.00 MiB` RSS, 16 MiB payload wave costing scaling real `xz -6` 8 MiB dict and `xz -9` 64 MiB dict streams,
      `gc-trim!` ONLY after `>= 16 MiB` accumulated decoded waves on `> 32 MiB` streams and before sequential error
      fallback for 100% exact first-error precedence).
    - Snappy Framing Format v1.1: `compress-framed` / `compress-framed-par` (64 KiB chunks, hardware masked CRC-32C,
      automatic `0x01` uncompressed fallback, <= 256-chunk / 16 MiB waves without 1-chunk `pmap-vec` tails) and
      `decompress-framed` / `decompress-framed-limit` / `decompress-framed-par` / `decompress-framed-limit-par`
      (zero-allocation O(num_chunks) Pass-1 pre-validation that validates and skips storing metadata for empty 0-byte
      chunks, followed by fixed 8 KiB streaming <= 256-chunk / <= 16 MiB waves with zero inter-wave `gc-trim!` that
      run tiny `< 64 KiB` byte-waves inline sequentially and preserve exact first-error order).
    - PKZIP `.zip`: `zip-pack-par` / `zip-pack-opts-par` (byte-balanced wave-bounded parallel DEFLATE matching
      `zip-pack-opts` bit-for-bit) and `zip-unpack-par` / `zip-unpack-opts-par` (full EOCD/CD/LFH/overlap/limit
      pre-validation before byte-balanced wave-bounded parallel extraction and CRC-32 verification in exact first-error
      order).
  - Interleaved 5-round warm medians on 16 pinned cores atop `d3e96f75` (real `lib/` Alien source corpus,
    `T1` / `T2` / `T3` / `T4` / `T8` / `T16`, bit-exact):
    `zip-unpack-32x256K` 0.99x / 1.43x / 2.64x / 3.48x / 6.40x / 10.87x (12.76 ms -> 1.17 ms),
    `xz-enc-8M-32blk` 1.01x / 1.94x / 2.75x / 3.57x / 5.51x / 10.74x (227.41 ms -> 21.18 ms),
    `bz2-enc-L5-16blk` 1.02x / 1.83x / 2.73x / 3.25x / 5.96x / 9.91x (425.15 ms -> 42.90 ms),
    `snappy-fenc-16M` 1.00x / 2.06x / 3.05x / 3.97x / 7.17x / 9.09x (48.78 ms -> 5.37 ms),
    `xz6-dec-21M-256K` (real `xz -6`, 8 MiB dict) 0.98x / 1.79x / 2.45x / 3.45x / 6.17x / 7.98x (297.82 ms -> 37.33 ms),
    `xz-dec-8M-32blk` 1.02x / 1.89x / 2.85x / 3.47x / 5.90x / 7.49x (126.29 ms -> 16.87 ms),
    `zip-pack-32x256K` 1.00x / 1.86x / 2.65x / 3.20x / 5.04x / 7.31x (88.78 ms -> 12.14 ms),
    `snappy-fdec-16M` 1.15x / 2.19x / 3.40x / 2.12x / 6.51x / 7.11x (26.22 ms -> 3.69 ms),
    `bz2-dec-L5-16blk` 5.15x fresh / 4.94x warm at T=16 (8-worker L1..L5 cap; 21 MB L5 5.64x fresh / 5.54x warm at
    +25.50 MiB RSS, 64 MiB L5 5.13x fresh / 6.27x warm at +0.77 MiB RSS),
    `xz9-dec-21M-1M` (real `xz -9`, 64 MiB dict) 0.99x / 1.87x / 2.40x / 3.20x / 5.85x / 7.01x (276.90 ms -> 39.50 ms),
    `xz6-dec-21M-1M` (real `xz -6`, 8 MiB dict) 0.98x / 1.84x / 2.42x / 3.20x / 5.86x / 6.59x (274.31 ms -> 41.63 ms),
    `bz2-dec-L9-50M-sparse` (6 MiB sparse block + 44 MiB source corpus) 3.35x at T=16 (618.7 ms -> 184.6 ms; capped to
    6 workers/wave on L6..L9 for strict RSS control),
    `bz2-dec-L9-16M-all-sparse` (single-block all-zeros L9) 0.97x / 1.00x (11.21 ms -> 11.21 ms, scalar delegation),
    `snappy-fdec-1Mx1B` (`1,000,000` x 1 B chunks) 1.00x at T=16 (29.85 ms -> 29.81 ms), and `snappy-fdec-100kx100B`
    (`100,000` x 100 B chunks, `< 64 KiB` inline wave threshold) 1.07x at T=16 (7.32 ms -> 6.84 ms).
  - Verified 64 MiB & hostile-stream MaxRSS (`<= +64 MiB` extra over scalar on EVERY path) and large-live-caller-heap
    scaling (empty / 1M / 3M live list nodes kept alive across decode on 16 pinned cores):
    - Snappy 64 MiB decode: +15.00 MiB RSS at T=16 (232.50 -> 247.50 MiB), 2.62x empty / 2.33x 1M live / 2.92x 3M live
      (T=8: 2.51x / 2.16x / 2.61x; zero inter-wave `gc-trim!`).
    - Bzip2 64 MiB L9 ordinary decode: +36.21 MiB RSS at T=16 (205.75 -> 241.96 MiB), 4.89x warm (4.27x fresh) empty /
      4.48x warm (3.80x fresh) with 3M live nodes (zero trims on ordinary waves); ordinary L5 decode (capped at 8 workers
      per wave): 21 MB L5 +25.50 MiB RSS (90.00 -> 115.50 MiB, 5.64x fresh / 5.54x warm) and 64 MiB L5 +0.77 MiB RSS
      (219.92 -> 220.69 MiB, 5.13x fresh / 6.27x warm); zero-heavy & mixed oversized-block L9 decode (3-worker
      high-expansion waves, 2 workers when `est-out > 6 MiB`, single-block isolation for `> 13 MiB` blocks): `GPT
      random.Random(61)` 64 MiB L9 1.42x at +33.58 MiB RSS, `20 MB zeros + 44 MB corpus` 2.57x at +45.73 MiB RSS,
      `16 MB zero gap in middle` 3.11x at +6.41 MiB RSS, `14 MB zero gap near start` 3.22x at +49.80 MiB RSS, `64 MiB
      sparse` 1.72x at +44.38 MiB RSS, `50 MB sparse` 2.96x at +45.62 MiB RSS (1.30x at +17.33 MiB on repeating sparse),
      `60 MB zero-padded text` 1.88x at +42.30 MiB RSS, and `alternating 3 MB zeros / 3 MB text` 2.09x at +22.76 MiB
      RSS (candid live-heap tradeoff: high-expansion waves execute tail-position `gc-trim!` on oversized blocks and
      16 MiB output boundaries -- at most 1-3 trims across 64 MiB -- which traces the caller's live GC heap, so
      zero-heavy shapes with 3M live nodes can dip to 0.6x-1.2x while ordinary 64 MiB L9 stays 4.5x-5x+ with 0 trims,
      keeping every measured shape strictly <= +50 MiB extra RSS); 21 MB / 64 MiB L9 encode +2.38 MiB / +33.84 MiB.
    - XZ 64 MiB oversized `2 x 32 MiB` (`xz -1 --block-size=32MiB`) valid + final-block CRC64 flipped: +0.00 MiB RSS at
      T=16 (189.14 -> 189.13 MiB valid; 141.00 -> 141.00 MiB error, exact `"xz: block check mismatch"`, scalar
      delegation before `dst` allocation).
    - XZ 64 MiB multi-wave decode (strict `16 MiB` wave budget): `16 x 4 MiB` `xz -1` valid +50.26 MiB (148.76 ->
      199.02 MiB), `16 x 4 MiB` final-block CRC64 flipped +50.27 MiB corpus / +59.50 MiB high-entropy mix (exact `"xz:
      block check mismatch"`), `xz -1 32 x 2 MiB` +40.16 MiB (163.51 -> 203.67 MiB; 4.14x empty / 3.54x 1M live /
      2.76x 3M live), `xz -6 32 x 2 MiB` +59.88 MiB (143.15 -> 203.02 MiB; 3.78x empty / 3.32x 1M live / 2.54x 3M
      live), 21 MB `xz -6` 256 KiB blocks +33.00 MiB (zero trims), 64 MiB XZ `32 x 2 MiB` encode +14.30 MiB. Candid
      live-heap tradeoff: `bzip2-encode-opts-par` and `xz-encode-opts-par` call per-wave `gc-trim!` between multi-block
      encode waves, `bzip2-decode-opts-par` trims only on oversized sparse fallback and high-expansion (`wmax > 2 *
      budget`) waves (zero trims on ordinary decode), and `xz-decode-opts-par` retains `gc-trim!` after `>= 16 MiB`
      decoded on `> 32 MiB` streams (at most 3 trims on 64 MiB; 0 trims on `<= 32 MiB` streams) to enforce the strict
      `<= +64 MiB` RSS cap; each trim traces the caller's live GC heap (on 64 MiB XZ decode, trimming T=16 speedup from
      2.71x-4.14x on an empty heap to 2.04x-2.76x with 3M live list nodes, still `> 2x` faster than scalar).
    - Hostile caps under `ALIEN_MAX_HEAP=100000000` at T=16: `1,750,000` concatenated empty XZ members (`max-output=0`)
      return `Ok ""` cleanly without OOM; 64 MiB Bzip2 L9 with `max-block-bytes=5`, `max-output-bytes=14` returns exact
      `"bzip2: output exceeds limit"` in 0.06 ms and 63.00 MiB RSS without OOM.
  - Expanded `tests/stdlib/codec/compression/bzip2_xz_regress_test.aln`, `tests/stdlib/codec/compression/run_bzip2_xz_oracle.aln`,
    `tests/stdlib/codec/snappy_w7w_test.aln`, and `tests/stdlib/codec/archive_test.aln` with `T=1/2/3/4/8/16` bit-exact
    parity, real `xz -6` (8 MiB dict) and `xz -9` (64 MiB dict) multi-block parallel decode checks, real `xz -1
    --block-size=32MiB` (`2 x 32 MiB` valid + CRC64-flipped) oversized-block parity, XZ near-cap sweeps, corrupt
    block-header CRC (killing disabled `check-all-hdr-crcs`), Delta filter `dist = 1` and `dist = 7` (killing broken
    `dist > 1` `unfilter`), payload-level dual-error (killing returning parallel error without `seq-fallback`) and
    forged-Index error-precedence pins, 4,096 concatenated empty XZ members, Bzip2 `>= 16 KiB` main-path CRC/room/
    error-order pins, mixed normal + 2 MB oversized sparse Bzip2 18-block single-stream pins (killing `out-room` fatal
    error and dropped `decode-one-seq-step` CRC update mutants), tight-cap Bzip2 encode guard, Snappy `300 x 512 B` /
    `257 x 512 B` multi-wave `pmap-vec` + `600 x 1 B` / `300 x 128 B` tiny-wave + empty-chunk flood pins, ZIP
    uncompressed-size mismatch pins (killing all 18/18 live verified mutants), and nested `pmap-vec` coverage across
    `-O1`, `-O2`, `GC64K`, live `qemu-aarch64`, and `Wasm32 compact/no-tail-call`.
- Compacted AArch64 Mach-O object emission and Darwin trampoline/epilogue codegen (`src/obj/xa_obj_macho.aln`,
  `src/be/a64/xa_be_a64_tramp.aln`, `src/air/rt/xa_air_rt_link_b.aln`): added intra-atom ADRP+ADD -> ADR+NOP,
  LDR-literal, and `ARM64_RELOC_ADDEND` folding with `-dead_strip` atom isolation, 5-bit packed `ALIEN_GC_STATS`
  key unpacking, and `-Os` epilogue outlining, shrinking `hello_darwin_a64` by `-1,840 B` at `-O2` and
  `-4,352 B` at `-Os` (`-23,696 B` on `browser_rt -Os`) with `0` `.bss` growth and `0` x86-64 drift; verified
  by `tests/multi_target/aarch64/a64_macho_compact_test.aln`, `xa-air-rt-selftest`, `alien-ir-verify`, and
  AArch64 TV binding (68/68 tamper kills).
- Optimized AArch64 NEON media-leaf and branch-tail codegen (`src/be/a64/xa_be_a64_media_leaf.aln`,
  `src/be/a64/xa_be_a64_prog_a.aln`, `src/be/a64/xa_be_a64_prog_b.aln`): added guarded NEON copy-elision
  (`vN != vD` / `vM != vD`) and typed branch-tail dedup keys, shrinking `hello_darwin_a64 -O2` by `-256 B`
  `__text` (`-152 B` file) with `0` `.bss` growth and `0` x86-64 template drift; verified by
  `tests/multi_target/aarch64/a64_media_leaf_opt_test.aln`, `xa-air-rt-selftest`, `alien-ir-verify --arch aarch64`,
  and AArch64 TV binding (68/68 tamper kills).
- Optimized AArch64 multicore pool, symbol-intern, and R5 media runtime hot paths across `src/air/rt/`
  (`xa_air_rt_w2_par.aln`, `xa_air_rt_w2_par_pool.aln`, `xa_air_rt_w1_r5.aln`): tightened worker-pool trap checks,
  long-symbol interning (`1.75x`), JPEG emit/decode (`4.00x`/`1.57x`), alpha splice (`2.30x`), PNG core (`1.70x`),
  and multicore primitive transfers (`1.39x`) with `+0 B` `hello_darwin_a64` delta, `0` `.bss` growth, and `0`
  x86-64 template drift; verified by `tests/multi_target/aarch64/a64_rt_par_r5_test.aln`, `xa-air-rt-selftest`,
  `alien-ir-verify --arch aarch64`, and AArch64 TV binding (68/68 tamper kills).
- Fixed AArch64 GC-safety Rule P1 violation in `rt_b_equal` (`src/air/rt/xa_air_rt_core.aln`): replaced the
  AArch64 `(tailcall "rt_w1x_eq_bytes_avx_val" (i64->ptr (+ wa 14)) (i64->ptr (+ wb 14)) la)` call (which passed
  live interior `ptr` values to a cross-group callee during standalone core-module AIR verification) with
  `(tailcall "rt_w1d_eq_bytes_val" (+ wa 14) la (+ wb 14) la)` (preserving the AArch64 NEON 32B/128B fast paths
  while passing `i64` offsets); `./build/alien-compiler-selftest --call xa-air-rt-selftest` now passes (206 core routines).
- Optimized AArch64 P3 post-RA scheduling, spill/reload pairing, and C-ABI thunk lowering across `src/be/a64/`
  (`xa_be_a64_p3.aln`, `xa_be_a64_abi.aln`): added fail-closed `x29` escape-guarded private-frame pairing,
  opposite-bank `ldp`/`v-dup-gpr` hazard checks, `-O0`/`-Os` scheduling isolation, and compact ABI register moves;
  verified by `tests/multi_target/aarch64/a64_p3_sched_abi_test.aln`, `a64_neon_opt_test.aln`,
  `a64_cli_tramp_compact_test.aln`, `alien-ir-verify --arch aarch64`, and AArch64 TV binding (68/68 tamper kills).
- Scaled pure `lib/stats/` multi-core `pmap-vec` workloads across T=1, T=4, T=8, and T=16 (`sample.aln`,
  `hypothesis.aln`, `regression.aln`, `core.aln`, `trees_kmeans.aln`, `trees_kdtree.aln`, `trees_bins.aln`,
  `trees_hist.aln`, `trees_gbdt.aln`, `trees.aln`) with strict bit-exact determinism across `-O1`, `-O2`, `GC64K`,
  AArch64 (`qemu-aarch64`), and `T1 == T4 == T8 == T16`, zero `src/` or `budgets.json` edits, zero `-Os` bloat on
  scalar-only callers (x86-64: `stats.core` `+0 B`, `stats.trees` `+0 B`, `app_dw_x64` `+0 B`; AArch64: `stats.core`
  `+0 B`, `stats.trees` `+88 B` / `+0.027%`), and `0` `@opt-hot` fallbacks on both x86-64 and AArch64:
  - `stats.sample` / `stats.hypothesis` / `stats.regression`: added bit-exact 16-way stable co-rank merge sort
    (`sort-indices-par`), `spearman-par` (retaining `par-let` ranking from 512 lanes), `mann-whitney-u-par`,
    `ks-2sample-par`, independent disjoint-Weyl SplitMix64 `bootstrap-mean` / `bootstrap-mean-par` with per-replicate
    overflow/underflow scaling, `pearson-matrix` / `pearson-matrix-par`, and panel-batched in-place FBIP Householder
    QR (`ols-par`, `ridge-par`).
  - `stats.trees_kmeans` / `stats.trees_kdtree` / `stats.trees_bins` / `stats.trees_hist` / `stats.trees_gbdt`:
    kept legacy `tiles` untouched and added `kmeans-fit-par`, `kmeans-fit-fixed-par` (wave-bounded parallel SoA
    transpose and `cxt` build padded to `>= 4` tasks, ZMM k-means++ seeding, 64-chunk work-stealing Hamerly-Lloyd with
    `(u=+Inf, l=-Inf)` init for `dim < 4`, and genuine per-iteration feature-parallel centroid updates matching both
    row-order and cluster-ordered ZMM stationary reduction orders bit-for-bit without per-iteration regathering), and
    flat-leaf `kmeans-predict-par`; added `kdtree-build-par`, wave-bounded flat-leaf `kdtree-knn-batch` /
    `kdtree-knn-batch-par` (reusing one heap per worker, padded to `>= 4` tasks), and cap-guarded single-pass +
    zero-alloc exact count-only sub-wave `kdtree-radius-batch` / `kdtree-radius-batch-par` (writing exact final
    `Neighbors` buffers directly in reverse order so sparse-to-dense waves never trust earlier misses); and added
    strided/wave-bounded `bin-matrix-par` (`>= 4` padded tasks/wave, reading exact quantile-rank values directly on
    `rows >= 400,000` constant columns to preserve `+0.0` vs `-0.0` `f64->bits` parity), `hist-build-reg-par`,
    `gbdt-fit-reg-par` (per-round `with-arena` reclamation of gradient/partition/histogram LOS slabs with in-place
    reusable `raw`/`delta` and branchless bin-cut delta scoring), `gbdt-fit-bin-par` (compact 5 B/row
    `(row_id, leaf_id)` subtree waves), and zero-copy offset-scoring `gbdt-predict-par` / `gbdt-predict-raw-par`.
  - Interleaved 3-round warm medians vs sequential baseline (`taskset -c 48-63`, `ALIEN_POOL_MAX_WORKERS` 1/4/8/16,
    `unique_chks=1`): large-input scaling stays parallel across every wave (`bin-matrix-par` `200k x 16` 10.30x at T16
    `130.61 -> 12.68 ms`, `500k x 16` 5.74x `319.80 -> 55.70 ms`, `1M x 16` 3.34x `627.78 -> 187.76 ms`;
    `gbdt-fit-reg-par` `500k x 16` d6 10t 2.67x-2.85x end-to-end and 2.23x-2.28x boosting-only; `gbdt-fit-bin-par`
    `500k x 16` d5 6t 2.79x `938.12 -> 335.78 ms`; `kdtree-radius-batch-par` sparse `50k x 8, 2k q` 9.70x
    `788.17 -> 81.24 ms`, sparse-to-dense `2 misses + 62 x 160k` 8.84x `387.37 -> 43.81 ms`, and
    `100 misses + 400 x 25k` 4.20x `225.96 -> 53.85 ms`, with a candid T1 dense-radius tradeoff of ~0.43x from the
    two-pass count-then-fill sub-wave path; planted stationary `kmeans-fit-fixed-par` `32k x 16` 10t 1.13x-1.55x at
    T16 `6.06 -> 3.91 ms` and `200k x 16` 10t 1.73x-1.77x at T16 `39.34 -> 22.18 ms`, with candid T1 tradeoffs of
    `0.56x` on `32k x 16` and `0.75x` on `200k x 16` from parallel chunk handoff; prefer scalar entry points when
    pinned to 1 thread), alongside medium-input T16 speedups (`bootstrap-mean-par` 4k x 2k 13.76x, `bin-matrix-par`
    32k x 16 12.20x, `kdtree-knn-batch-par` 50k x 8 2k q 10.74x, `kmeans-predict-par` 32k x 16 8.33x,
    `gbdt-predict-par` 200k x 16 7.88x, `kmeans-fit-fixed-par` uniform 32k x 16 6.28x, `ks-2sample-par` 50k x 2 4.40x,
    `ols-par` 20k x 128 2.92x, `mann-whitney-u-par` 50k x 2 2.64x, `pearson-matrix-par` 2k x 32 2.50x,
    `kdtree-build-par` 50k x 8 2.39x, `spearman-par` 100k 2.25x, nested 16-way `pmap-vec` 12.53x).
  - Memory model (T=16 fresh-process peak RSS vs sequential): on the measured fixtures, wave-bounded kernels stay
    `<= +64 MiB` extra RSS (sparse-to-dense KD radius `2 misses + 62 x 160k` `-88.8 MiB` at `139.9 MiB`,
    `100 misses + 400 x 25k` `+19.6 MiB` at `245.8 MiB`, sparse `50k x 8` `-27.6 MiB` at `18.4 MiB`, `bin-matrix-par`
    `200k x 16` `+39.9 MiB`, `500k x 16` `+5.4 MiB` at `139.8 MiB`, `1M x 16` `+43.0 MiB` at `230.4 MiB`,
    `gbdt-fit-reg-par` `500k x 16` d6 end-to-end `+17.2 MiB` at 10t / `+21.2 MiB` at 20t / `+24.1 MiB` at 36t and
    `boost-reg-all-par` boosting-only `+12.9 MiB` at 10t / `+14.4 MiB` at 20t / `+25.5 MiB` at 36t,
    `gbdt-fit-bin-par` `500k x 16` d5 6t `+61.4 MiB` at `252.7 MiB`, `spearman-par` `4M` `+26.1 MiB` at `274.9 MiB`);
    note that GBDT per-round working buffers (`gvec`, `part`, `delta`) still scale proportionally with row count
    (`O(N)`) on huge shapes such as `4M x 4` or `1M x 16`, and full-tree/full-dataset handoff kernels scale with
    `O(N * dim)` / `O(N)` on multi-million-row inputs (`kdtree-build-par` `2M x 8` `+178.2 MiB` at `568.3 MiB`;
    `kmeans-fit-fixed-par` `5M x 3` `+425.4 MiB` at `737.7 MiB`). Added deep parity and empirically verified
    mutant-killing coverage (`hist-node-col-count`, `hist-4f`, `hist-root-chunk` crossing `>= 163,840` non-root cells,
    sparse-to-dense 2+ outer-wave boundary at `q=512` and 2+ dense-subwave radius, 2+ wave k-NN, `400,000 x 4`
    strided constant-column signed-zero `+0.0`/`-0.0` `f64->bits` parity, 2+ wave regression/binary GBDT subtrees,
    2+ wave bin transpose, and `> 2M`-cell K-means centers + inertia parity) in `tests/stdlib/stats/stats_test.aln`
    and `tests/stdlib/data/trees_test.aln`.
- Scaled pure-stdlib Arrow IPC (`lib/data/arrow_ipc{,_read,_write,_lz4}.aln`) across T=1, 4, 8, and 16 cores with
  100% bit-exact parity (`+0 B` byte-identical on `app_dw_x64` at `1,116,256 B` vs `418576b01d`, `-Os` reader-only
  `read-stream` + `int-at` 4-row int64 binary `553,416 -> 559,024 B` / `+5,608 B` / `+1.01%` ELF and
  `495,687 -> 502,023 B` / `+6,336 B` / `+1.28%` RX on x86-64 and `450,936 -> 456,240 B` / `+5,304 B` / `+1.18%`
  ELF and `393,568 -> 397,312 B` / `+3,744 B` / `+0.95%` RX on AArch64, `-Os` write+read `read-stream` 4-row int64
  binary `714,488 -> 715,400 B` / `+912 B` / `+0.13%` ELF and `639,951 -> 639,951 B` / `+0 B` / `+0.00%` RX on
  x86-64 and `593,264 -> 592,448 B` / `-816 B` / `-0.14%` ELF and `515,936 -> 514,400 B` / `-1,536 B` / `-0.30%`
  RX on AArch64, 0/25,000 differential stream fuzz mismatches, 0/120,000 random nested-schema file parity
  differences across uncompressed and compressed files, exact 1-batch uncompressed `read-ipc`/`file-batch`
  column-by-column mixed-error and child-first parity plus exact multi-batch file-vs-stream `List<Utf8>` dual-error
  parity, and full R3-R6 regression and mutation-killing tests):
  - Replaced legacy `decompress-bucket-packed` with flat-`(? str)` LZ4 (`data.arrow_ipc_lz4/decompress-bucket-flat`)
    and ZSTD (`dec-zstd-bucket-flat`, reusing `zstd/decompress-range` without pulling `zstd/make-dctx`) bucket
    decoders supporting 1-spec jobs up to `64 MiB` and multi-spec buckets up to `16 MiB` (targeting `>= 1 MiB`
    and `<= 8 MiB` `rt_slab_pool` power-of-2 buckets rounded to multiples of 16 for LZ4 >= 16 MiB), enabling
    zero-copy worker LOS ownership transfer (`rt_w2p_sbin_take`), hard `<= 16 MiB` bin-packing capacity with 1-spec
    slots for `> 8 MiB` LZ4 / `>= 1 MiB` ZSTD jobs and 2..11 homogeneous jobs, partial prefix preservation on late
    bucket failures (reusing already-decoded jobs `0..k-1` and falling back in parallel only on `k..m-1`), and
    parallel `pmap-vec` fallback via `run-fallback-idxs`.
  - Added allocation-free frame and block-header pre-validators (`lz4-hdr-bp` + `lz4-frame-precheck` with
    first-sequence bounds and 255x expansion cap; unified `zstd-scan-frame` + `zstd-blocks-precheck` walking 3-byte
    RFC 8878 block headers, `block_type != 3`, exact Raw/RLE/Compressed bounds, `window <= 128 MiB`, FCS match, and
    32,768x cap) plus lazy job-0-before-multi-job-alloc decoding in `dec-zstd-u8-flat` and `dec-flat-loop` so
    `53.8 KB` hostile `200 x 4 MiB` ZSTD reserved-block (`1.02 ms`, `1.53 MiB` MaxRSS) and valid-block-chain garbage
    (`1.98 ms`, `1.51 MiB` MaxRSS) inputs reject without worker slab blowup.
  - Replaced O(N^2) `sort-lpt` with shared zero-`funcall` O(N log N) saturating bottom-up merge sort (`sort-w-desc`,
    `sat-add-fx` clamped at `2^60 - 1`), unified 2-3 active read/write/validation parallel dispatch onto 4-lane
    no-op-padded `pmap-vec` (eliminating `par-let` / `rt_b_par_run`), decoupled `validate-batches-par-core` from
    `validate-array-full-core` so `read-stream` shakes out strict UTF-8 and popcnt code in `-Os` builds, unified
    structural and full array/layout/offset/index validation, parallelized `read-stream-limited` with batch-0 inline
    fast-fail, parameterized `collect-scan-work` with `post-order?` (`validate-batches-parallel-post`
    child-before-parent for `read-stream` matching `stream-next`, vs `validate-batches-parallel` /
    `validate-batches-parallel-full` parent-first for multi-batch files/tables matching `mmap-validate-table`, while
    1-batch uncompressed `read-ipc` and `file-batch` validate inline via `mode 0` preserving exact base column-order
    and child-first parity), added `replay-step-err` full rerun on failing frames for exact cross-batch and
    within-batch column-order parity, and upgraded `validate-batches-par-core` with zero-alloc uniform `pmap-vec`
    (gating LPT skew sorting on `hi >= 65,536`) plus LPT-balanced bucket dispatch for skewed batches.
  - Interleaved A/B benchmarks (x86-64 CPUs 64-79 vs `ae575519` / `f1a7dd09`, exact checksum parity): T16 warm
    `lz4 130x64k` `2.04 -> 0.48 ms` (`4.22x`) on structured repeating payloads (`1.094 -> 0.661 ms` / `1.66x` and
    `0.984 -> 0.388 ms` / `2.54x` all-zero; candid payload note: `1.4x-1.7x` slower on random/varied-text payloads
    where `<= 8` buckets under-utilize 16 cores), `lz4 3x4M` `4.53 -> 1.81 ms` (`2.51x`, `2.43x` at T4),
    `zstd 64x1M` (64 x 1 MiB RLE-block ZSTD frames) `15.72 -> 1.44 ms` (`10.90x`, `5.42x` at T4), `stream_plain_48b`
    `0.93 -> 0.16 ms` (`5.72x`, `3.04x` at T4), `val_3b_200k` `0.17 -> 0.06 ms` (`2.77x`, `2.87x` at T4),
    `val-full 600b` 2-col `0.153 -> 0.136 ms` (`1.12x`), `write-lz4 600b` cold `2.453 -> 2.316 ms` (`1.06x`),
    `lz4 200x1M` T1 `69.78 -> 65.45 ms` (`1.07x`) and T16 `22.05 -> 18.85 ms` (`1.17x`), `lz4 46x4M` T1
    `115.9 -> 103.3 ms` (`1.12x`), `zstd 200x1M` T1 `256.3 -> 250.4 ms` (`1.02x`), real multi-job bucket
    `late-lz4-multi 128x256k` (16 buckets x 8 jobs, 7 valid prefix + 1 late fail) `5.21 -> 1.02 ms` (`5.09x`) on
    structured payloads and `5.65 -> 5.25 ms` (`1.08x`) on dense 1.78x-ratio text, alongside earlier T16 wins
    (`lz4_skew_184b` `4.05x`, `read-stream plain_46b` `8.65x`, `val-full skew_184b` `3.10x`, `lz4 12x17M` `2.01x`,
    `zstd 65x9M` `2.13x`); accepted tradeoffs: `read-stream 3b` cold `0.030 -> 0.041 ms` (`+11 us` sub-1ms
    validation setup), `zstd 130x64k` T1 (`1.14x` slower warm / `1.5x` slower cold from bucket/precheck overhead),
    `lz4 46x4M` T16 `17.07 -> 18.52 ms` (`0.92x`), `zstd 200x1M` T16 `43.06 -> 44.52 ms` (`0.97x`), and nested
    4-way outer `pmap-vec` `lz4 200x1M` `154.7 -> 185.0 ms` (`0.84x`).
- Fixed two AArch64 CI regressions across `tools/tv/` and `src/obj/xa_obj_elf.aln`:
  - Extended `tools/tv/tv_elf_obj_arch.aln` and `tools/tv/tv_elf_obj_a64_abi.aln` with bit-exact ARMv8-A encodings,
    fail-closed operand checks (including distinct destinations `Rt != Rt2` on `ldp-q-off`), and symbolic leaf rules
    for newly emitted AArch64 NEON/ALU/memory ops (`v-movi0`, `v-movi-b16`, `v-dup-gpr`, `stp-q-off`, `ldp-q-off`,
    `ldur-d`/`stur-d`, `ldr-d`/`str-d`, `ldr-q`/`str-q`, `ldr-rw`/`str-rw`, `ldrsw-rx`, `ldr-rd`/`str-rd`, `fmov-dd`,
    `eor-r-lsr`, `cmp-r-asr`, `add-ext`/`sub-ext`, `ubfm` UBFX, `cmn-i`/`cmn-i12`, `add-r-lsl`/`sub-r-lsl`, `mvn-r`,
    `csneg`, `cset`), and updated `tests/tv/tv_a64_abi_exploit_driver.aln` (`E19g`, `E19h`) to match `-O2` `ubfm` and
    `add-r-lsl` codegen (68/68 tamper kills passing including `ldp-q-off` duplicate-destination rejection).
  - Replaced `xa-macho-u32-at` calls in `src/obj/xa_obj_elf.aln` with a self-contained `xa-obj-elf-u32-at` helper so
    standalone `xa_obj_elf` loads (such as `tests/multi_target/lib_objects/elf_stream_and_acr_android_r16_test.aln`)
    no longer require `xa-macho-u32-at`.
- Scaled `lib/query/graph*.aln` (`graph_comm.aln`, `graph_cent.aln`, `graph_cent_par.aln`, `graph_spectral.aln`)
  multi-core `pmap-vec` pipelines across T=1, T=4, T=8, and T=16 (and `w > 16` up to 64) with 100% bit-exact
  `f64->bits` parity across `-O1`, `-O2`, `GC64K`, AArch64, Wasm32, and all worker counts under both default and
  tight `max-cells` limits while statically separating all sequential and `-par` call graphs (0 worker-pool runtime
  linkage and `-2.40%..+0.07%` single-API wrapper `-Os` ELF size delta across all 9 scalar-only APIs vs `ae5755194c`,
  `+0 B` on `app_dw_x64`, while pre-existing `workers`-arg `graph-closeness` shrank `-9.45%` by dropping Brandes/bp56
  code; zero T=1 CSR validator regression at `1.01x-1.03x` on 1M ring, 60k/600k circulant, `graph-modularity`,
  `graph-kcore`, and `graph-triangles`): kept `graph-hits` pure sequential and added `graph-hits-par` (deferring
  incoming-CSR transpose past iteration 1 for zero 1-iter regular-graph overhead and rejecting degenerate
  `max-deg > m/4` inbound/outbound stars for flat nested 16-way RSS; 3.03x faster at T=16 and 1.19x at T=1 on
  50k/400k directed ER); added parallel L1d-tiled push (`n <= 65,536`) and incoming-CSR pull `graph-pagerank-par` /
  `graph-ppr-par` (gated on `(not use-tile)` with shared sticky periodic mass guard matching `graph-pagerank` so
  8-regular `10,000..65,536` graphs scale 1.84x at T=8/T=16; 1.72x faster at T=16 on 200k/2M ER, with an honest T=1
  `-par` tradeoff of `74.0 ms` vs `56.5 ms` sequential from incoming-CSR construction); upgraded `graph-betweenness`
  and `graph-closeness` in `graph_cent_par.aln` with packed non-isolated (`out-deg > 0`) active sources and
  worker-count-independent canonical chunking (16 or 64 chunks over `active[0..na)`, single-worker `dag-ok` gate +
  wave-width reduction for 0-ULP `T1==T4==T8==T16` parity even at tight `max-cells`), beating base on clustered
  unweighted Brandes (1.60x faster at T=16 on 20k/src<1250/200k and 1.37x at T=16 on 8192/src<512/65k) while
  preserving sparse wins (22.9x faster and 4.6x lower RSS at T=16 on 60k/m=300), and adding a capped hybrid
  sparse-or-dense single accumulator per weighted chunk (switching once past `n/2` pairs to one `(n+1)`-lane dense
  accumulator and zero-alloc coalescing multi-source sparse chunks through zeroed `d2[2n..3n)` for exact 0-ULP
  `T1==T4==T8==T16` parity on sparse weighted graphs: connected 2k/16k T=16 `25.5 MB` RSS 1.17x faster, 3k/100k T=16
  `30.0 MB` RSS 1.12x faster, `max-cells=1M` `25.5 MB`, nested 16-way 2k/16k `120.0 MB` vs `519.8 MB` base, and
  nested sparse 5k/200 `< 2 MB` 2.9x faster; note: stricter `max-cells` accounting in weighted and unweighted Brandes
  charges live `active[na]`, `cends[nch]`, and peak hybrid workspace, intentionally rejecting some tight budgets near
  `6n` unweighted or between `7n+64` and `10n+69+na+nch` weighted that base previously accepted while exceeding
  `max-cells`); added native-LOS-slab-modeled (`<= 64 MiB` live scratch including pow2+16 KiB LOS buckets up to 8 MiB
  and 2 MiB THP alignment above; `34.1 MiB` live scratch on 540,672-vertex circulant at T=16) work-weighted
  `pmap-vec` `graph-triangles-par` (3.15x at T=16 on 64k SBM; T=1 `-par` tradeoff `23.3 ms` vs `19.8 ms` seq),
  `graph-clustering-par`, and `graph-modularity-par` in `graph_comm.aln`; added nnz-balanced parallel Laplacian SpMV
  and parallel Lloyd assignment for `graph-fiedler-par` (2.00x at T=16 on 64k/1.6M SBM, T=1 neutral),
  `graph-sweep-cut-par`, and `graph-spectral-cluster-par` in `graph_spectral.aln`; and added full threshold-crossing
  bit-exact seq==par, analytical (`bt[1400]==189000`), `hits-iterations == 1`/`2`, rank pull-gate and
  inbound/outbound star fast-path, tight-budget `2k/12k/400k` Brandes, clustered `w=32`, hybrid dense weighted,
  sparse weighted 0-ULP coalescing (`n=400` 40-vtx component and `n=2000` `src<200` `m=3000`), weighted workspace
  dispatch cutoff (`2,000`-vertex cycle `w=1, max-cells=16064` and `140`-vertex cycle `1672/1673`), unweighted
  `140`-vertex cycle `max-cells` tier boundaries (`841/842`, `982/1045/1046`, `1404/1467/1468`), `n=300`
  directed-path weighted betweenness `k*(n-1-k)` oracle, forged large-CSR, mutant-killing, and pinned
  `T1 == T4 == T8 == T16` SHA-256 parity tests in `tests/stdlib/data/graph_comm_review_test.aln` and
  `tests/run_pkg_test.aln` with 0 `@opt-hot` fallbacks on x86-64 and AArch64.
- Optimized AArch64 R5/leaf peephole passes and private-frame reload forwarding across `src/be/a64/`
  (`xa_be_a64_r5_leaf.aln`, `xa_be_a64_r5_leaf_b.aln`): added NZCV-safe redundant compare deduplication (properly
  invalidating on `ccmp-i`/`msr-sysreg`), aliasing-safe store pairing and 8B-aligned FP reload forwarding (with
  fail-closed `xa-be-a64-pp-priv-frame-ok-p` guarding `xzr`/`x16` tracking against escaping `x29`/`sp` and non-`x29`
  stores), shrinking `hello_darwin_a64 -O2` by another `-68 B` text / `-64 B` file (`75,444 B` text / `104,680 B`
  total, `0` `.bss` delta, `0` x86-64 template drift); verified by `tests/multi_target/aarch64/a64_r5_leaf_opt_test.aln`
  (GNU and LLVM `objdump`, live `qemu-aarch64` escaping-`x29` alias tests, and `alien-ir-verify --arch aarch64`).
- Optimized AArch64 instruction selection and terminator lowering across `src/be/a64/` (`xa_be_a64_isel_a.aln`,
  `xa_be_a64_isel_b.aln`, `xa_be_a64_term.aln`): added constant multiply strength reductions (`-2^k`, `2^k-1`,
  `(2^k+1)*2^s`), ALU identity and `(-1 - x) -> mvn` folding, unsigned `pow2`/`(2^k-1)` `tst-bm` and `tbz #63`
  comparisons, `csinc`/`csinv` immediate-arm selection, `f32`/`f64` zero compares (`fcmp #0.0`), sign-mask bitcast
  `fabs`/`fneg` and direct `frint*`, `v.broadcast -1 -> movi #0xff`, live `subs+br` and `and+gt/le -> cbz/cbnz`,
  safe `shr+and+eq -> tbz` (guarded for bigint shifts `>= 2^60`), and compact sparse/dense switch lowering
  (`hello_darwin_a64 -O2` `-52 B` `__text` / `-48 B` file, `bench/pathfind/driver.aln` `-60 B` `-Os` / `-276 B` `-O2`,
  `0` x86-64 template drift); verified by `tests/multi_target/aarch64/a64_isel_term_opt_test.aln` (both GNU and LLVM
  `objdump`, isolated per-probe raw AIR-L QEMU execution, and `alien-ir-verify --arch aarch64 --strict-binding`).
- Added native Hopper `sm_90a` PTX 8.5 support (with forward-compatible `sm_90` selection on Blackwell) across
  the Pure-Alien RecSys Fullstack (v1+v2) and Oblivious GBDT GPU modules, added `lib/recsys_mods/cuda_gbdt_oblivious_sm90a.aln`
  (64 KiB dynamic SMEM histogram, exact `s64` warp-shuffle split finder with 128-bit/106-bit double-double gain accumulation,
  128-bit leaf advance, and 48 KiB SMEM-cached inference), wired zero-recompute DCN-V2/HSTU backward and fused `LT_GEMM_ACC`
  residual epilogues into the RecSys Fullstack v1/v2 benchmarks (with FusedLN skip-residual gradient wiring), added the
  dual-arch certification test `tests/ml/recsys/cuda_layers/m45_p1b_recsys_gbdt_sm90a_cert_test.aln`
  (`docs/designs/ml/alien-p1b-recsys-gbdt-sm90a-design.md`), and published certified H100 ABBA scorecards
  (`bench/ml/recsys/results_h100_recsys_fullstack.json`, `bench/ml/recsys/results_h100_recsys_fullstack_v2.json`,
  `bench/ml/recsys/results_h100_gbdt_oblivious.json`, plus separate A100-80GB scorecards): 32/34 WIN across H100
  (`sm_90a`, 16/17 wins, 2.6070x overall / 1.3310x 10-cell RecSys geomean) and A100-80GB (`sm_80`, 16/17 wins,
  2.6200x overall / 1.3084x 10-cell RecSys geomean) vs fastest successful measured public PyPI PyTorch 2.11.0+cu128 arm.
- Added native Hopper `sm_90a` PTX 8.5 and vectorized Ampere `sm_80` GPU engines for Tabular Deep Learning
  (`ml.cuda_ple`, `ml.cuda_node_tree`, `ml.cuda_node_flash_sm90a`), Histogram Leaf-Wise GBDT
  (`ml.cuda_gbdt_lw_sm90a`), and Multi-Task Vector-Leaf GBDT (`ml.cuda_gbdt_mt_sm90a`), added the dual-arch
  certification suite `tests/ml/recsys/cuda_layers/m46_p1b_tabular_gbdt_sm90a_cert_test.aln`
  (`docs/designs/ml/alien-p1b-tabular-gbdt-sm90a-design.md`), and published provisional dual-GPU scorecards
  (`bench/ml/results/h100/results_h100_tabular.json`, `bench/ml/results/h100/results_h100_gbdt_hist_leafwise.json`,
  `bench/ml/results/h100/results_h100_gbdt_multitask.json`). Each GPU had 21 faster medians against the fastest
  measured PyTorch arm per workload. GBDT checks sampled root splits and outputs against untimed eager PyTorch;
  the tabular benchmark does not check output parity. See the [measurement limits](benchmarks.md#55-multi-gpu-70b-live-serving-rl-speculative-decoding-sparse-moe-ep4ep8--multimodal-scorecards).

- Accelerated AArch64 core vector, string, and HAMT runtime kernels across `src/air/rt/` (`xa_air_rt_core.aln`,
  `xa_air_rt_core_str.aln`, `xa_air_rt_w1_data_hamt_b.aln`): added NEON 32B/16B `rt_b_vec` / `rt_w1d_alloc_nil_vec`
  copy/fill, NEON byte-equality and ASCII `rt_string_downcase_slow` (preserving exact Tier-1 sandbox fuel parity on
  empty strings), and 16B NEON HAMT node copy + `<= 32 B` string-key compare in `rt_w1d_map_put_child_slow`,
  `rt_w1d_fbip_map_put_str_lvl2`, and `rt_w1d_fbip_map_put_deep` (`fill64+sum 2.76x`, `f_str_upd 1.95x`, `eq256 1.86x`,
  `-Os` shrank `-184 B`, `0` x86-64 template drift, and `hello_darwin_a64` Gate 1/2 PASS); verified by
  `tests/multi_target/aarch64/a64_rt_core_hamt_test.aln` across `-O1`/`-O2`/`-Os`/`GC64K`.
- Scaled pure `lib/text/` multi-core `pmap-vec` pipelines across `T=1..16` (including `T=2` and `T=3` via 4-lane
  no-op padding so `rt_b_pmap_vec` forks cleanly while executing strictly `<= threads` non-empty work items) across
  `bm25_build.aln`, `bm25_bmw.aln`, `bm25.aln`, `search.aln`, `aho_corasick.aln`, `fm_index.aln`, `textidx_fm.aln`,
  `textidx_myers.aln`, and `wordpiece.aln` with strict bit-exact deterministic parity, zero `-Os` bloat on scalar-only
  callers (`+0 B` byte-identical across all six scalar-only `-Os` binaries and `app_dw_x64`), zero `src/` or
  `budgets.json` edits, and 0 `@opt-hot` fallbacks across both x86-64 and AArch64:
  - Added explicit `-par` APIs completely separated from scalar paths (`threads` is a strict upper bound on non-empty
    `pmap-vec` tasks across both initial and retry waves via a shared remaining slot budget `rem-slots <= threads`,
    capped at `16` or `32`) with flat zero-box primitive-vector `pmap-vec` worker handoff, chunk-level wave retry on
    soft-cap output overflow (zero discarded parallel work), and exact per-row first-error-order validation:
    `bm25-build-par` / `bm25-build-cfg-par` (2-stage partitioned parallel shard + k-way term merge + parallel BMW
    blocks + exact vocab hash table, whole-struct `equal` and live-query parity with `bm25-build-cfg`),
    `bm25-search-batch` / `bm25-search-batch-par`, `bm25-query-batch` / `bm25-query-batch-par` (parallel per-row
    parse+eval preserving exact first-error order), `hybrid-build-par` / `hybrid-build-cfg-par`,
    `hybrid-query-batch-opts` / `hybrid-query-batch-par` / `hybrid-query-batch-opts-par`, `ac-count-par` /
    `ac-find-all-par` (fast short-text/T=1 guard before pattern-length scan, exact `(max-pat-len - 1)`-byte overlap
    warmup, bounded Wu-Manber range scan, and zero-alloc early-stop count-first flat `!i32-vec` dense path rejecting
    `max-results=1` on 2 MB of `'a'` in `~4.5 us` and default `1M`-result 2M-byte dense overflows at `1.5 MiB` RSS vs
    `69.0 MiB` scalar -- `45.4x` lower RSS and `30x` faster), `ac-count-batch-par` / `ac-find-all-batch-par` /
    `ac-find-leftmost-longest-batch-par` / `ac-replace-all-batch-par`, `fm-count-batch-par` / `fm-count-slices-par` /
    `fm-locate-batch-par`, `textidx-fm-count-batch-par` / `textidx-fm-locate-batch-par`, `textidx-myers-search-par`
    (exact `2 * m` overlap with `wm-verify-only` avoiding redundant single-threaded scans on false-positive WM seeds:
    `2.31x`/`3.52x`/`3.40x` at T4/T8/T16) / `textidx-myers-distance-batch-par` / `textidx-myers-search-batch-par`, and
    `wordpiece-encode-batch-par`.
  - Interleaved 5-round warm medians vs `f1a7dd093f` (pinned to 16 cores, `T1` / `T4` / `T8` / `T16`, bit-exact
    checksums including live `bm25-search` on parallel-built indexes): Myers batch distance 1.00x / 3.86x / 7.61x /
    14.72x, BM25 boolean/phrase query batch 1.00x / 3.78x / 7.45x / 14.34x, Aho-Corasick single-text count 1.00x /
    3.89x / 7.55x / 14.28x, FM batch locate 1.01x / 3.79x / 7.71x / 13.90x (large 6k x 1000-hit wave-retry batch
    3.90x / 7.48x / 14.90x), hybrid query batch 1.00x / 3.80x / 6.90x / 11.78x, Aho-Corasick single-text WM find-all
    0.99x / 3.24x / 5.91x / 9.86x, FM batch count 0.98x / 3.42x / 6.15x / 9.79x, WordPiece encode batch 1.02x / 3.40x /
    5.79x / 9.66x (large 32 x 1.2 MB wave-retry batch 3.73x / 6.77x / 11.58x), BM25 search batch 0.99x / 3.85x /
    7.64x / 9.45x (large 120k k=10 wave-retry batch 3.48x / 6.09x / 9.46x), Myers single-text search 1.00x / 2.88x /
    5.08x / 8.24x, TextIdx FM batch count 1.00x / 3.01x / 4.95x / 7.14x, BM25 English stemmed build 1.08x / 2.27x /
    4.52x / 5.91x, and BM25 ASCII build 1.01x / 1.85x / 1.58x / 3.14x. Nested `pmap-vec` calls execute without
    deadlock (caveat: single-text `ac-count-par` / `ac-find-all-par` invoked inside an outer `pmap-vec` still run
    chunk overlap warmups sequentially; callers already inside an outer `pmap-vec` should pass `threads = 1` or call
    the scalar API).
  - Added whole-index `Bm25Index` `equal` + live query parity, threshold-crossing, boundary overlap `+/-1` (exact
    65,536 B DFA, WM, and forced-sparse automata, Myers strict `2 * m` / `drop-le +/-1` / end-0 / multi-word), WM
    result-limit sum & false-positive checks, in-module Aho-Corasick retry-wave slot-budget invariant (`<= threads`
    verified under 3-tail `T=4` overflow), whole-result distinct-row wave-overflow retry tests across all 8 retry-wave
    APIs (including both `ac-find-all-batch-par` and `ac-find-leftmost-longest-batch-par`),
    BM25 merge limits, dual-error-order (BM25 phrase-limit vs syntax, AC result-limit vs text-limit, WordPiece `> 4 MB`
    length vs UTF-8), nested `pmap-vec`, and `T=1/2/3/4/8/16` bit-exact parity tests across
    `tests/stdlib/text/{search_test,automata_test,textidx_test,bpe_test}.aln` (100% pure ASCII, verified across `-O1`,
    `-O2`, `GC64K`, and live `qemu-aarch64`).
- Accelerated AArch64 polymorphic equality, numeric vector/struct NaN and equality scans, string quoting/escaping,
  `u8-vec` copy/fill, and streaming I/O runtime kernels across `src/air/rt/` (`xa_air_rt_w1_data_poly.aln`,
  `xa_air_rt_w1_sys_io.aln`, `xa_air_rt_w1_fd.aln`): added NEON 32B/16B `f64-vec` / `f32-vec` / boxed-vec / raw-struct
  equality and NaN scans (`-0.0 == +0.0`, `NaN != NaN`), 17..32B string key equality (`rt_w1d_key_eq`), NEON two-pass
  JSON/string quote-escaping with dense-escape scalar fallback, NEON `u8-vec` forward/backward overlap-safe copy and
  fill, and 16B NEON newline/whitespace scanning in `unix-readline` and file-descriptor I/O (gated off `-Os` with
  `0 B` `-Os` growth, `0` x86-64 template drift, and `hello_darwin_a64` Gate 1/2 PASS); verified by
  `tests/multi_target/aarch64/a64_rt_poly_io_test.aln` across `-O1`/`-O2`/`-Os`/`GC64K`.
- Accelerated AArch64 GC evacuation, remembered-set, freeze, Lisp parser, and HAMT/vector copy runtime kernels across
  `src/air/rt/` (`xa_air_rt_w1_sys_gc.aln`, `xa_air_rt_w1_sys_gc_b.aln`, `xa_air_rt_w1_data.aln`): added a shared leaf
  NEON evacuation copy helper (`rt_w1s_evac_copy_mem`), bitmask subtag dispatch in `rt_w1s_gc_scan_obj_minor` /
  `rt_w1s_gc_scan_obj_2gen`, NEON remembered-set / shared-bin zeroing and compaction, 32B NEON string/symbol scanning
  in `rt_w1s_parse_lisp_core`, and NEON `f64-vec` / HAMT / freeze copies (gated strictly off `-Os` with `-Os` `.text`
  shrank below baseline and `hello_darwin_a64` Gate 1/2 PASS); verified by
  `tests/multi_target/aarch64/a64_rt_gc_hash_test.aln` across `-O0`/`-O1`/`-O2`/`-Os`/`GC64K`.
- Replaced the four A100 latency charts in the README's [Alien-ML section](../README.md#2-machine-learning-alien-ml)
  with four overview charts: inference vs open-source frameworks, multi-GPU speedup, training, and ML beyond LLMs.
  Each bar is a geometric mean with its range, computed from checked-in JSON. Trailing results are marked WIP, and
  near ties, synthetic weights and results that predate the Pure-Alien PTX port are labeled. The A100 charts stay in
  [Benchmarks](benchmarks.md#readme-overview-charts-sources-and-method), which also lists every source and limit. Also
  corrected the README's Whisper and AlienVLM ranges, split 2xH100 70B decode from prefill, and updated the public
  GPU/ML theorem count from 1,167 to 1,388 to match the checked proof inventory.
- Added AArch64 ELF short-relocation folding and split-chunk compaction across `src/be/a64/xa_be_a64_elf.aln`,
  `src/be/a64/xa_be_a64_p3.aln`, and `src/obj/xa_obj_elf.aln`: folds intra-slice `ADRP+ADD` to `ADR` and `ADRP+LDR` to
  literal `LDR` in `ET_REL` objects (rejecting self-overlapping and relocated-load spans), compacts `B.cond+8; B` /
  `ADRP+ADD` pairs in executable ELF chunks while preserving exact `align8/16/32` alignment in both standard and
  short-mode `-Os` emitters with 8-word re-pad safety margins and fail-closed overflow checks, and uses an amortized
  O(1) monotonic slice cursor for split folding; verified by `tests/multi_target/aarch64/a64_elf_short_reloc_test.aln`
  (`PASS=42 FAIL=0 SKIP=0`).
- Accelerated AArch64 byte-scan, hash, and vector runtime kernels across `src/air/rt/`
  (`xa_air_rt_w1_data_bytes.aln`, `xa_air_rt_w1_data_str.aln`): added AArch64 NEON 64B Harley-Seal Carry-Save Adder
  Hamming (`u8-vec-hamming-rows`), 4-row simultaneous `f32` dot (`vfma`), single-`vmask` sparse `f64` range mask
  filtering, NEON ASCII case-folding / non-ASCII / JSON-special scanning, overlapping 16..64B byte patch fills, 2x
  unrolled XXH32 stripes, 32-bit packed ADC loads, and unfused NEON `f64` RNG diversity filtering, gated strictly off
  `-Os` (`<= 0 B` `-Os` `.text` delta and `+0 B` on `hello_darwin_a64` Gate 1/2), with full x86-64/AArch64 parity
  coverage in `tests/multi_target/aarch64/a64_rt_num_vec_test.aln`.
- Scaled `lib/num/` multi-core numerical pipelines across T=1, T=4, T=8, and T=16 with threshold-safe
  `<= 16`-strip `pmap-vec` dispatch and 100% bit-exact (`f64->bits`) parity vs `471c84e931e3` (interleaved median
  of 3 reps on 16 pinned x86-64 cores):
  - `lib/num/dsp.aln`, `lib/num/dsp_spectral.aln`, `lib/num/dsp_core.aln`: zero-box flat `f64-vec` frame/row strip
    parallelism for `dsp-yin-track` (`262,144` samples `2048/512`: `15.15x` warm / `10.47x` cold at T=16, `7.85x` at
    T=8, `3.95x` at T=4, `1.00x` at T=1, `1.06x` nested 16-way `pmap-vec`), `dsp-dct2-ortho` (`2048 x 128 -> 128`:
    `7.72x` warm / `2.94x` cold at T=16, `5.50x` at T=8, `3.28x` at T=4, `0.97x` T=1 gather-copy tradeoff, `1.06x`
    nested; gated on `n-out >= 8` and `n * n-out >= 1024` so skinny `90000 x 12 -> 1` stays sequential at `1.02x`
    cold, with a candid `0.68x` cold pool-init tradeoff on narrow-output `8192 x 128 -> 8`), new explicit
    `dsp-stft-power-par` (`1,048,576` samples `2048/512`: `5.04x` warm / `5.33x` cold at T=16, `4.07x` at T=8,
    `2.96x` at T=4; `0.82x` at T=1 due to strip gather, while sequential `dsp-stft-power` stays `1.01x` at T=1,
    `1.06x` nested, and `+40 B` / `+0.013%` `-Os` scalar ELF size vs base by keeping `pmap-vec` completely out of the
    scalar call graph), and coarsened `ola-par-4s` (`k = 16` for `nb > 64` with `h + 24` L1D padding: `1M x 1024` IR
    `1.20x` warm / `2.16x` cold at T=16, `1.04x` / `1.50x` at T=8, `1.05x` / `1.71x` at T=4; `1M x 16384` IR `1.16x`
    warm / `1.45x` cold at T=16).
  - `lib/num/sparse_spmm.aln` + `lib/num/sparse_core.aln`: unified work-balanced parallel Gustavson `csr-spmm`
    (split cleanly into `num.sparse_spmm` to stay under the 2,000-line cap while preserving all upstream `sparse_core`
    SpOp/grid2d/SELL-12 optimizations) dropping per-row heapsort, radix sort, and dense column scans in favor of
    in-place insertion sort (`nt <= 32`), zero-sort pre-sorted detection (`spmm-sorted-p` for ascending columns such
    as `A * dense B`), and cache-bounded 64K-entry chunked linear O(nnz + ncb) in-place double-transpose per parallel
    strip (with tail-called `spmm-finish-dt` on sequential fallback and compact `SpmmCtx` keeping `bi`/`bd` directly
    in registers). `spmm-choose-strips` searches `ns in [4, 36]` (checking both `ceil(nr/ns)` and `floor(nr/ns)`
    strip sizes to maximize concurrent wave width `W in [4, 16]` with fewest waves and zero-LOS `< 1 MiB` strips
    where feasible). In `spmm-par`, Phase 1 runs exact post-cancellation counting (`spmm-count-exact` in the identical
    summation order as `spmm-loop`, wave-capped to `min(ns, 16)` when `16 * ncb + 48 <= 120 KiB` and `4` otherwise so
    Phase 1 never maps extra `8 MiB` worker old-gen blocks beyond Phase 2's active workers), catching `f64` overflow
    and `sparse-max-nnz` with zero output allocation, skipping Phase 2 completely on `0`-nnz full cancellation, and
    sizing exact final `(cp, ci, cd)` once with zero temporary over-allocated output buffer or trim copy on partial
    cancellation; `spmm-strip-numeric` short-circuits `cap <= 0` strips without allocating accumulators, Phase 2
    streams each wave directly in place into exact final `(cp, ci, cd)` (dropping `wparts` via tail call before the
    next wave), and Phase 2 falls back directly to sequential via exported `spmm-phase2-admit?` whenever exact
    concurrent extra parallel scratch exceeds `64 MiB`. `spmm-strip-metrics` / `spmm-wave-extra-bytes` /
    `spmm-par-extra-wave` ALWAYS sum the true concurrent overlap on BOTH allocators: on the default allocator
    (`ALIEN_MAX_HEAP` unset), ALL `ns` retained result LOS slabs (`sum-los`) PLUS `W` active workers' `8 MiB` old-gen
    blocks (whenever non-LOS worker allocs exceed the `120 KiB` soft nursery), worker LOS scratch, `xf` transfer
    blocks, and `W` wave-decoded strips; on non-LOS `ALIEN_MAX_HEAP`, `W` active workers' `8 MiB` old-gen blocks +
    full `xf` transfer blocks (`+ 4 MiB` at `>= 16 MiB`) + `W` wave-decoded strips. Possible double-transpose scratch
    is charged for every positive `cap > 0` (keeping only `cap == 0` zero-cost, because `spmm-loop` triggers double
    transpose whenever a row touches `>= 33` unsorted columns prior to cancellation). Verified 5/5 runs each via
    prewarmed T=16 `strace -f -e mmap,munmap` on BOTH default (`ALIEN_MAX_HEAP` unset) and `ALIEN_MAX_HEAP=1073741824`
    (all 120/120 runs `<= 64.00 MiB` extra parallel scratch, 100% bit-exact vs `origin/main` across T=1 and T=16):
    `58,000 x 3 * 3 x 5,680` partial cancellation (`nnz=114`, rows touching `>= 33` unsorted cols before cancelling,
    `ns=32, W=7`) `56.00 MiB` on both allocators (down from `128.00 MiB`); `21,772 x 7 * 7 x 128` partial cancellation
    `B[0,0]=7.0` (`nnz=21,772`) `0.00 MiB` on both allocators (down from `70.01 MiB` before exact Phase 1);
    `21,772 x 7 * 7 x 128` 1-surviving-row (`nnz=128`) `0.00 MiB` on both; `21,772 x 7 * 7 x 128` full cancellation
    (`nnz=0`, `0` Phase-2 waves) `0.00 MiB` on both; `21,772 x 7 * 7 x 128` streamed overflow (`Err`) `0.00 MiB` on
    both; `10k x 10k` deg=20 full cancellation (`nnz=0`) `0.00 MiB` and partial cancellation (`nnz=100,000`)
    `56.00 MiB` on both; `10k x 10k` deg=20 dense (`ns=32, W=4`, `0` strip LOS) `48.00 MiB` (`50.30 MiB` incl. GC
    mark-bitmap) on default and `48.01 MiB` on `1G`; `16,369 x 7 * 7 x 128` dense (`ns=30, W=6`, `0` LOS) `48.01 MiB`
    on both; `21,772 x 7 * 7 x 128` dense (`ns=36, W=6`, `0` LOS) `48.01 MiB` on both; `2k x 2k` deg=150 (`ns=32,
    W=4`, `0` LOS) `48.01 MiB` (`51.44 MiB` incl. GC mark-bitmap) on default and `48.01 MiB` on `1G`; and `20k x 20k`
    deg=12 (`ns=12, W=4`) `56.21 MiB` on default and `48.01 MiB` on `1G`.
    Interleaved 3x5-rep warm medians on 16 pinned x86-64 cores vs `origin/main` (`4f0101db90`):
    `16,369 x 7 * 7 x 128` (`ns=30, W=6`) `4.43x` at T=16 (`3.86x` T=8, `3.54x` T=4, `1.32x` T=1);
    `21,772 x 7 * 7 x 128` (`ns=36, W=6`) `4.19x` at T=16 (`4.83x` T=8, `3.51x` T=4, `1.32x` T=1); `2k x 2k`
    deg=150 (`ns=32, W=4`) `4.63x` at T=16 (`4.74x` T=8, `4.08x` T=4, `1.14x` T=1); `10k x 10k` deg=12 (`ns=8,
    W=4`) `2.68x` at T=16 (`2.91x` T=8, `2.93x` T=4, `1.10x` T=1); `10k x 10k` deg=20 random-column (`ns=32, W=4`)
    `3.34x` at T=16 (`3.31x` T=8, `3.13x` T=4, `1.14x` T=1); candid T=1 multi-strip tradeoffs (`0.78x-0.90x` on `20k`,
    `10k deg=12` cold/varied shapes, and skewed `2k`, plus wider/lower-degree random-column matrices: `20k x 20k`
    deg=12 `ns=12, W=4` `2.72x` at T=16 / `0.77x` T=1, `10k x 10k` deg=8 `ns=4, W=4` `par-1fork` `2.14x` at T=16 /
    `0.86x` T=1, `10k x 10k` deg=7 `ns=4, W=4` `par-1fork` `2.07x` at T=16 / `0.89x` T=1); sequential fallbacks
    above the `64 MiB` cap or wide-matrix `work >= 10 * ns * ncb` gate stay at baseline (`0.00 MiB` parallel scratch
    on `43,663 x 7 * 7 x 128`, `10k x 10k` deg=24, `20k x 20k` deg=20, `40k x 40k` deg=9, `60k x 70k` deg=8).
  - `lib/num/fft.aln` + `lib/num/fft_plan.aln`: new explicit `stft-par` over packed `[re | im]` flat `f64-vec` strips
    (`1,048,576` samples `2048/512`: `4.3x-5.37x` warm / `4.52x` cold at T=16, `4.59x` at T=8, `3.00x` at T=4;
    `0.71x` warm / `0.51x` cold at T=1 due to strip pack/unpack and pool init, while sequential `stft` stays
    `0.99x-1.04x` at T=1..16, `1.02x` nested, and `+32 B` / `+0.010%` `-Os` scalar ELF size vs base via dedicated
    `stft-prepare` + `stft-frames-loop` with zero `pmap-vec` references) and parallel arbitrary non-power-of-two
    `fft2-par`/`ifft2-par` (`500 x 500`: `7.30x` warm / `6.86x` cold at T=16, `5.25x` at T=8, `3.44x` at T=4,
    `1.00x` warm / `0.93x` cold at T=1).
  - `tests/stdlib/math/{fft,scicomp}_test.aln`, `tests/stdlib/media/dsp_test.aln`: independent oracle, deterministic
    `<= 64 MiB` admission-decision tests (`spmm-choose-strips` / `spmm-strip-extra-bytes` / `spmm-strip-extra-upper`
    / `spmm-strips-total-bytes` / `spmm-wave-extra-bytes` / `spmm-phase2-admit?`), default-allocator concurrent
    worker-old-gen + LOS regression (`10k x 10k` deg=20 rejecting `ns=15/W=5` at `80.23 MiB > 64 MiB` and admitting
    zero-LOS `ns=32/W=4` at `53.61 MiB <= 64 MiB`), production Phase-2 wave-cap enforcement via `spmm-run-with-plan`
    verifying exact `(mode, ns, wave-w)` on `10k20` (`32, 4`), `21,772` dense (`36, 6`), `21,772` full-cancel
    (`36, 0`), and `16,369` dense (`30, 6`) so bypassing wave batching (`w2 = ns`) fails immediately, exact Phase-1
    partial-cancellation & streamed wave edge tests (`21,772` `B[0,0]=7.0` with `nnz=21,772`, 1-surviving-row with
    `nnz=128` + trailing all-zero waves, all-zero wave sandwiched between non-empty waves 0 & 2 with `nnz=256`,
    overflow inside streamed `par-2phase` caught with `0` Phase-2 waves, and `58,000 x 3 * 3 x 5,680` partial
    cancellation with `nt=34 >= 33` unsorted columns canceling to `nnz=114` enforcing `W <= 7` and bit-exact CSR),
    reachable Phase-2 sequential fallback
    witness (`1400 x 1 * 1 x 35,000` via `csr-spmm-with-mode` verifying `'seq-p2-fallback` + `csr-validate` +
    `A*(B*x)` through the sole production call site, killing both a `1 GiB` call-site bypass mutant and a
    fallback-to-`Err` mutant), sequential double-transpose mutant killer (`32 x 32 * 32 x 16,000` with 40
    non-monotonic columns/row verified via `csr-validate`, killing removal of `spmm-finish-dt`), `21,772 x 7 * 7 x 128`
    full cancellation (`0` stored entries), varied-length parallel chunked double-transpose (`33, 34, 41, 65, 100`
    nonzeros), sequential wide `ncb = 70,000` (`cols 65537..68317`, `nt = 140`), partial cancellation (`nt > 32 -> 8`),
    2-phase `work > sparse-max-nnz` (`Ok`, `Err`), sequential & parallel SpMM overflow guards, wave-batched
    `<= 64 MiB` boundaries (`43,663 x 7 * 7 x 128` and `60k x 70k` deg=8 rejected to `ns=1`), `> 75%` dominant-row
    fallback, all-strip STFT power, all-row DCT-II, and long-kernel `nb >= 8` OLA coverage verified across `-O1`,
    `-O2`, `GC64K`, AArch64 QEMU, and `ALIEN_POOL_MAX_WORKERS=1,4,8,16`.
- Moved [AlienTouch](touch.md) flex sizing, child placement and list windows from C to Typed Alien-S, with 183 fewer lines in `am_layout.c`, smaller engines on every target, and no recursion in the width and height passes.
- Moved the [AlienTouch](touch.md) hot-reload State migration from C to freestanding Typed Alien-S. The recursion is now
  an explicit 64-level stack, and `ext/touch/core/am_reload.c` loses 234 lines. Migrating large lists and structs is up to
  43% faster natively. The dev web engine grows by 7 KB (3.2 KB gzipped); release builds are byte-identical. A pure-Alien
  driver checks results, arena layout and errors against digests of the replaced C code, and replays cases on AArch64
  and Wasm.
- Improved AArch64 NEON/FP code generation and media/checksum leaf kernels across `src/be/a64/` (`xa_be_a64_prog_a.aln`,
  `xa_be_a64_prog_b.aln`, `xa_be_a64_r5_leaf.aln`, `xa_be_a64_media_leaf.aln`, `xa_be_a64_api_b.aln`): added
  `v-dup-elt` CSE/hoisting, indexed `FMUL`/`FMLA` lane folding, Q-register `LDP`/`STP` pairing, `FADDP`/`FCVTL2`
  lowering, and `-O2` NEON unrolling across R4/R5 media and Adler-32/CRC32 leaves gated strictly off `-Os` (`<= 0 B`
  `-Os` delta), with full MIR mutant and QEMU parity coverage in `tests/multi_target/aarch64/a64_neon_opt_test.aln`.
- The [AlienFSM](ml/ml-fsm.md) head-to-head benchmark suite is now driven by pure Alien (`bench/ml/fsm/bench_all_core.aln`
  with `--caps none`, `bench/ml/fsm/bench_all_ffi.aln` with `--caps ffi,io`, and `bench/ml/fsm/bench_all.aln`),
  shrinking `bench/ml/fsm/bench_all.py` in place from 589 to 189 LOC as a thin stdin/stdout worker for optional
  Python-only rival packages (`xgrammar`, `llguidance`, `outlines_core`) and the Python call-boundary arm. It runs
  exact BPE vocab/trace/draft-tree generation, native C-ABI ABBA with `0x5A` struct poisoning and 64-bit checksum
  equality checks (requiring even `--rounds`), exact binary64 rounding, `RLIMIT_FSIZE` guards, and atomic `0644`
  publication, verified by `make test-ml-fsm`.
- Improved parallel multi-core scaling and throughput across `lib/ann/` (`ann.aln`, `ann_hnsw.aln`, `ann_pq.aln`,
  `hnsw.aln`) with zero-box flat `f64-vec` `pmap-vec` handoff, up-front fast-fail query validation preserving exact
  first-error order, zero-alloc in-place beam rescore/sort, L2-cache-adaptive certified AVX2 slab flat search with
  scale-invariant Higham bounds (`n >= 1024`), up-front subsampled slab selectivity probing plus per-chunk tie-aware
  retry/slab bailout (`1` query for chunks `< 16`, `2` for `>= 16`), and 0 `@opt-hot` fallbacks on x86-64 and
  AArch64, held-out-validated plus selectivity-probed orthonormal subspace early-abandon for exact Cosine and Dot
  top-k (restoring original L2 MGS acceptance and binary32 range gating with exact `f64` fallback on extreme-norm
  queries), and new bit-exact `pq-search-batch-par` and `ivfpq-search-batch-par` entrypoints (tradeoff:
  `bench/search/hnsw_alien.aln` `-O2` binary `523,904 -> 619,664 B`, `+95,760 B` / `+18.3%`). Interleaved 5-round
  medians vs `471c84e931e3`: clustered 10k x 128d x 1k exact Cosine 3.15x/2.42x/2.41x and Dot 2.99x/2.67x/2.95x at
  T1/T8/T16; 4,096 x 128d x 240 clustered Cosine/Dot 1.33x-2.28x on tight clusters and 1.00x-1.69x on uniform
  `[0,1]` / biased batches; L2 noisy/uniform/large-k (`k=100`) neutral at 0.98x-1.01x; `ann.hnsw` flat search
  2.12x-2.33x on clustered 5k x 128d Cosine and 2.03x-2.21x on L2 (T1/T8/T16), 2.28x/3.18x on 1e-3 small-scale L2,
  1.22x-1.95x on 5k x 1536d uniform L2 (T1/T8/T16), 1.07x-1.11x on small `n=512, d=768` corpora (sparse +/-1 Cosine
  1.10x at `nq=32` T8 and 1.07x at `nq=4` T1, clustered Cosine 1.11x at `nq=32` T8 via exact SIMD scan below
  `n=1024`), and on tie-/duplicate-heavy `n=5k` shapes: 512 exact ties 1.14x-1.18x, 40 duplicated vectors
  1.21x-1.26x, moderate `250 x 20` duplicates (`nq=64`) about 0.75x-1.2x depending on duplicate layout and dimension (`d=128`:
  0.94x-1.24x T1, 0.97x-1.22x T8; `d=768`: 0.75x-1.03x T1, 0.71x-0.86x T8 where per-chunk fallback fires), and sparse +/-1 `d=768` 1.03x at `nq=64` T1 (with ~0.78x-0.90x on small/8-way sparse chunks when the
  256-row probe passes and triggers per-chunk bailout); NaN query-0 parallel batches reject in 0.1 us (matching
  base); `ann.hnsw` HNSW 5k x 128d x 500q neutral-to-faster at 0.95x-1.10x T1/T8; `ann.ann` HNSW 7.23x/9.83x,
  `pq-search-batch-par` 5.06x/5.64x, and `ivfpq-search-batch-par` 7.64x/8.61x at T8/T16 vs T1, backed by end-to-end
  naive `f64` oracle, extreme-norm, Cosine/Dot MGS and flat rounding/certificate mutation-killing (10/10 mutants
  killed at `n >= 1024`), first-error-order, greedy tie-breaking, and bit-exact parity tests in
  `tests/stdlib/data/ann_test.aln` and `tests/stdlib/text/search_test.aln`.
- Optimized AArch64 post-RA peepholes and NZCV target-deadness guards: added stack-slot forwarding (`sm`), redundant zero/sign-extend elimination (`em`), gapped `STP`/`LDP` pairing with a unified `[x29, -24..8]` GC-header fence across both new and production passes (covering `-16/-24` and `-32/-24`), and `TBZ`/`TBNZ` bit-branch folding with `O(1)` `flag-m` fan-in and unified `xa-be-a64-peep-flag-tgt-dead-p` across all `src/be/a64/` NZCV consumers (`tests/multi_target/aarch64/a64_peep_opt_test.aln`).
- Improved AArch64 instruction selection and branch/flag fusion: fused `l.sub` + `cmp 0` + branch/select into `SUBS` (preserving `Rn != 31` for `0 - imm` and exact live `l.sub` `csp-v1` anchors), lowered `ADD`/`SUB` shifted-register and `SXTW`/`UXTW` addressing modes, fused `CBNZ`/`CBZ`/`TBNZ`/`TBZ` and `c2hsel` `fcmp`/`bcond` with intact `imap` ranges, and expanded `CSEL`/`CSINC`/`CSINV`/`CSNEG` lowering (`tests/multi_target/aarch64/a64_isel_fusion_test.aln`).
- Fixed the intermittent 2-vCPU `cap_tlb_shoot_sync` SMP deadlock and BSP idle starvation in AlienOS `unified_x64`: restored the `percpu[c].timer_on` check on `VEC_TIMER` (48) and ignore classification on `VEC_SPURIOUS` (255) in `kc3_kern_trap_id`, unconditionally suppressed and restored `percpu[me].timer_on` under `cli` inside `cap_tlb_shoot_sync`, and added the freestanding Typed Alien-S leaf `kc3_kern_yield_bsp_idle` (gated strictly on Capstone CPU 0 timer ticks) with deterministic ABI/disassembly and dispatcher regression coverage (`test_kabi.aln`, `os_wave19c_probe.aln` Case 12).
- Optimized AArch64 Darwin Mach-O code size (`-2.0%..-3.1%` `-Os`), trampolines, and register allocator compile speed: added same-atom `ADRP+ADD`/`ADRP+LDR` -> `ADR`/`LDR-lit` + `NOP` Mach-O folding guarded against referenced `pc+4` targets (symbols, relocations, PC-relative branches, `ADR`, and unrelocated `ADRP`) while preserving `__ALIEN,__leaf` twin qualification; compacted Darwin `_main` and lifecycle trampolines (`-72 B`); replaced sparse RCS liveness maps with dense `!i64-vec` bitsets and 29-entry interference tables; and removed the redundant post-MIR AIR call-use rescan in IPRA enrichment (`tests/multi_target/aarch64/a64_macho_short_tramp_test.aln`).
- Scaled `lib/vision/` multi-core `pmap-vec` pipelines across T=1, T=4, T=8, and T=16 while preserving bit-exact
  parity across `-O1`, `-O2`, `GC64K`, and all worker counts: added balanced power-of-two `choose-par-strips` (8
  strips below 524,288 px, 16 strips at >= 524,288 px; >= 2,097,152 px for grayscale nearest resize, while keeping
  the prior strip selector on grayscale Gaussian blur, Harris response, and Harris corners for cold-start parity) and
  `strip-halo-rows` in `vision_core.aln`; fused horizontal and vertical passes into single-fork strip-parallel
  `pmap-vec` workers with halo-ratio gates for box blur (`i32-vec` prefix/column accumulators, hoisted `r <= 128`
  exact multiply-shift reciprocal vs `r > 128` division path, 12.4x-16.2x warm T8/T16, 8.57x cold T16, and 4.20x
  warm T1 on 1080p r=5) and morphology (branchless fused scalar interior r=1 loops and reused monotonic-deque buffers
  with 8-partition independent column-parallel fallback for wide-short `h < 32` shapes and large radii, 6.3x-7.4x
  warm T8/T16 and 3.55x cold T16 on 1080p r=1 erode, 1.05x-1.08x cold T16 and 1.00x-1.04x warm T1/T8/T16 on 1080p
  r=5/32/128); fused RGBA Gaussian blur (3.0x-3.3x warm T8/T16, 1.71x cold T16) and RGBA resampling (1.8x-2.1x warm
  Lanczos-3, 1.72x cold T16, and ~19x nearest at T=16) via SIMD `u8-vec-deinterleave`/`u8-vec-interleave` strip
  workers (with a ~12-26% peak RSS tradeoff on sequential 2048x2048 RGBA strips); packed parallel Sobel strips into
  flat `f64-vec` leaves for parallel decode (1.54x at T=16) alongside 1.30x-1.95x T=16 gains on bilateral, median,
  and warps; and added independent naive-reference oracles plus pinned
  `T1 == T4 == T8 == T16` SHA-256 parity across 17 parallel vision cases in
  `tests/stdlib/media/vision_regress_test.aln` and `tests/run_pkg_test.aln`.
- Accelerated AArch64 NEON runtime kernels with `-Os` size-neutral gating (`<= 0 B` `-Os`): 64B/iter NEON loops for `rt_w1x_find_byte_sse`, `rt_b_bytes_find_byte_in`, `rt_w1x_skip_ws_avx`, `rt_w1x_scan_atom_avx`, `rt_w1x_html_special_sse`, `rt_w1x_i32_filter_count_avx`, `rt_w1x_f64_axpy_avx`, `rt_w1d_eq_bytes_val`/`rt_w1x_eq_bytes_avx_val`, `rt_w1d_sfind_neon`, `rt_w1d_quote_bytes`, `rt_w1d_u8_move`, `rt_w1s_evac_copy_mem`, `rt_w1d_u64_to_str`, and long string/vector copy helpers (`quote_bytes` 8.22x, `str_append2` 2.38x, `sfind` 2.09x in QEMU microbenches; `tests/multi_target/aarch64/a64_neon_runtime_test.aln`).
- Fixed three AArch64 codegen/debug correctness bugs: preserved `-g` vs stripped `_start` and `xa_init_program` short-prefix parity (including initializers straddling the 32 KiB cutoff, fixing `p3_dwarf_a64_macho_test` and `p4_dwarf_locals_inlined_test` parity failures), fixed IPRA `bl` callee-live killing `x12..x15` in `xa-be-a64-peep-gpr-dead-in-p` (eliminating live miscompiles verified across 15,000+ differential fuzz modules), and guarded TCE outlining against non-terminator fallthrough (`tests/multi_target/aarch64/a64_w2a_bugfix_test.aln`).
- Accelerated `data.parquet/read-parallel` multi-core scaling on homogeneous required INT64/INT32 PLAIN/SNAPPY/LZ4_RAW
  workloads (interleaved x86-64 CPUs 64-79 vs `49f5515d0af`; warm `parquet_par_read` `2x16x16,384` Snappy INT64:
  T8 `-2.09%`, T16 `-7.22%`, default-16 `-2.75%` on 15x3 reps and T16 `-1.03%` / default-16 `-2.09%` on 15x5 reps;
  warm 15-rep 8x `read + column-values`: small `2x32x4,096` Snappy INT64 T8 `-6.68%`, mixed `16 SNAPPY + 16 raw` 30k
  INT64 T8 `-7.01%` / default-16 `-7.60%`, `32x30k` LZ4_RAW INT64 T8 `-6.89%` / T16 `-7.34%`, `2x` skew
  `8x60k + 24x30k` Snappy INT64 T8 `-8.25%` / T16 `-5.33%`, Pass-15 `8x163,840` Snappy INT64 THP slabs T8 `-11.29%`,
  128-job `8x65,536 + 120x4,096` Snappy INT64 T8 `-50.67%` / T16 `-42.56%`; cold first-read fresh-process
  `read + column-values`: 128-job T8 `-65.71%` / T16 `-46.44%`, mixed `16 SNAPPY + 16 raw` 30k T8 `-6.74%` / T16
  `-4.06%`, `32x30k` LZ4_RAW T8 `-5.84%` / T16 `-4.76%`, `8x163,840` THP slabs T8 `-17.99%`, and `0.98x-1.04x` cold &
  warm parity across `> 126`-job 136/161/184/208-group INT64/DOUBLE fallback shapes; tradeoff on small-chunk buckets
  `64x4,096` / `32x8,192`: ~4-20% faster warm vs ~0-10% / ~75-120 us slower cold first-read at T16) via caller-side
  pre-planning (`prep-1chunk-plans`/`prep-leaf-plans`, zero wasted worker decode on decline, capped at `<= 64` pages on
  standalone jobs, `<= 256` pages across grouped INT64 slab jobs, and `<= 1,024` pages caller-wide), per-span codec
  `{0,1,7}` dispatch in `PlainSpan` and `data.parquet_pages/scan-plain-list` (with fail-closed
  `decompress-plain-span`), saturating 61-bit LPT weighting and O(n log n) heapsort (`sat-add-fx`, `chunk-lpt-w`,
  `job-lpt-w`, `sort-weights-desc`, `lpt-sort-jobs`, `pack-lpt-buckets`, with `lpt-sort`/`lpt-sort-jobs` gated to
  `nj <= 126` so `pmap-vec` contiguous chunking above 126 tasks preserves original job order), direct LPT-ordered
  raw-leaf `pmap-vec` for medium/large standalone chunks (`n <= 126`) with 16-bucket scratch-reusing packing gated to
  small chunks (`<= 64 KiB/chunk`) or `n > 126` (keeping `< 1 MiB` and all INT32 chunks `column-val-off == 0`,
  zero-copy `column-values`), and Pass-15 `>= 2 MiB` THP slab preservation for `>= 1 MiB` INT64 chunks (`+0 B`
  byte-identical on `app_dw_x64`, `1,112,048 B`).
- Accelerated AlienDB `ColSegment` filtered and unfiltered aggregations (`db-col-sum-where-ge` and `db-col-sum-i64` in
  `lib/db/store.aln`) with `< 128`-row frameless scalar dispatch, single-pass fused per-group non-trapping raw-64-bit
  validity proofs (`col-sum-ge-pos-2x` pure-leaf 2x sign-bit-checked filtered scan and `col-sum-u64-4x` 4x biased
  signed-range unfiltered scan, zero whole-column pre-pass), preserving exact `DB-I61-MAX`/`DB-I61-MIN`, raw
  out-of-range `i64-vec` lane error ordering, O(1) early overflow exit, NULL/non-1 validity, and short-`valid`
  length-guard semantics (native `db_multi_shard` 1.51-1.58x faster across T1/T4/T8; `db-col-sum-i64` ~1.70-1.90x on
  all-valid/signed/late-overflow/tail-NULL and ~1.03x on 1-NULL/16 with 1.88 us per 100 1M-row early-overflow calls;
  wasm32 `embed_lite_wasm` `alndb_wasm_sum_ge` 1.30-1.49x faster in normal `-O2` at `thresh >= 0`, while
  `--wasm-compact` is 1.07-1.20x faster at the benchmark `thresh=50000` across 10K-200K and roughly neutral overall at
  ~0.99x geomean across 21 size/threshold combinations including 0.93-0.96x at 10K `thresh=0`, with `--wasm-compact`
  size `61,702 -> 63,343 B` raw (`+1,641 B`) and `26,817 -> 27,456 B` gzip-9 (`+639 B`)).
- The native ml_mobile test harnesses now do their guard pages and file input in
  [one Alien module](../tests/ml_mobile/harness/rt_io.aln) and their output in
  [another](../tests/ml_mobile/harness/rt_out.aln). The no-libc AArch64 layer and the thread-pool audit callbacks are
  Typed Alien-S, which removes about 220 lines of C.
- The [online HTTP benchmark of AlienEmbed](ml/ml-embed.md) against vLLM is now pure Alien and needs no Python client.
  It checks malformed AE01 frames and embeddings strictly, and leaves no server behind, even after `SIGKILL`.
- The [AlienServe HTTP/SSE benchmark harness](ml/ml-serve.md) now runs in pure Alien (`bench_harness_core.aln` with
  `--caps none` and ACR runner `bench_harness.aln`), shrinking `bench_harness.py` in place to a 51-line
  `AutoTokenizer` prompt-sizing helper (with `--prompts-json` for zero-Python runs). It adds strict segmented
  HTTP/1.1 + SSE verification, `/proc` RSS/CPU% and bounded `nvidia-smi` HBM sampling, linear-time percentile
  selection, atomic mode-0644 JSON publication, and `RLIMIT_FSIZE` stdio guards.
- Added K1 bare-metal VirtIO-GPU 2D scanout, VirtIO-Input, and VirtIO-Sound freestanding Typed Alien-S drivers (`examples/alien_os/unified_a64/a64_os_media_leaves.als`), dedicated `L2[34]` media DMA (`0x44400000..0x44600000`) with persisted media state at `0x445FF000`, post-probe `AOS_A64:SCAN` UART milestone, and the live `qemu-system-aarch64` `A64-LIVE-MEDIA` gate in `tests/os/run_os_unified_a64_test.aln`.
- Improved AArch64 scalar and NEON post-RA codegen (`src/be/a64/`): generalized loop-invariant
  `add x16, base, #disp` hoisting across rotated, branch-preheader, and multi-use natural loops while
  preserving `cmp/cmn/tst + b.cond` macro-op fusion; added `sub/add + cmp/cmn` -> `subs/adds` fusion,
  index-offset folding, 3-instruction `movemask_4s == 0` (`v-sminv + fmov + tbz/tbnz`) and
  `popcnt(movemask)` lowering, `ldp-q`/`stp-q` vector pairing, and 3-instruction repeated-halfword
  64-bit immediate materialization, cutting dynamic instructions across AWFY (`Sieve` -15.2%, `Bounce`
  -8.2%, `Havlak` -5.0%, `DeltaBlue` -3.7%, `Richards` -2.5%, `CD` -1.3%, `Json` -0.6%) with real-silicon
  wins on Grace Neoverse-V2 and Apple M4 Pro and zero x86-64/Wasm32 diff; also propagated IPRA `call-use-m`
  clobber masks through post-RA liveness and recorded IPRA leaves under both entry IR labels and AIR names
  (fixing a pre-existing `call.rt` IPRA clobber-mask drop that could clobber live `x12..x15` across leaf calls).
- Moved the remaining test logic of the [ML host-parser fuzzers](../tests/ml/fuzz/README.md) and of the two mock CUDA drivers
  from C to Alien. Two small C adapters over the runtime and the base mock replace seven files. The IPC fuzzer now sends
  `SAFETENSORS_*` lines through the daemon's own dispatcher, the parked-memory fuzzer checks which pointers are freed, and a
  self-check proves that the deferred CUDA mock really defers. Branches for a profiler, a fast IPC path and a stream tag
  table, none of which the runtime has, are gone.
- Replaced three C test hosts of the [in-process ML runtime](internals/ml-internals.md) with pure Alien: the fork, `dlclose` and
  SIGBUS lifecycle harness (its pthread bodies now run Alien code, its signal handlers are Typed Alien-S), the CPU fuzz
  launcher and the Vulkan FFI smoke driver. The first and last guard every buffer and out-parameter they lend to the runtime, so a
  write past it fails on hosts without ASan or Valgrind too; one Alien table supplies the C signatures, struct offsets and
  constants and is compiled against the public header; and a probe checks that the 13 entry points the first host
  calls preserve the x86-64 callee-saved registers.
- Ported the [gpt-oss Harmony BPE tokenizer](../bench/ml/llm/gpt_oss_tokenize.aln) from Python to pure Alien with a
  `--caps none` full-Unicode `o200k_base` core, `O(N log N)` batch-rank BPE merge engine, closed-stdio pinning,
  `RLIMIT_FSIZE`-guarded I/O, and atomic `0644` output publication.
- Fixed slow [actor](acr.md) fan-out at 8 threads on AArch64 with 128-byte spacing of hot state, `isb` spin pauses, and lock-free spawns (follow-up native AArch64 tuning should re-measure the `1024`/`2048` spin limits in `rt_spin_lock`, `rt_acr_pool_lock`, and `xa-acr-links-worker-spin` calibrated for `yield` once running with `isb`).
- FlashAttention backward launch ordering and argument packing, FP8 post-epilogue packing, and transformer tensor-reference decoding now run in freestanding Typed Alien-S leaves. CUDA driver calls and capture error handling remain in the host adapter.
- For 772 of the 774 public theorems of 23 [checked codec suites](verification-and-security.md#running-source-mutants),
  Lean's kernel now proves the statement false for a planted source fault, on a concrete input. Before, 594 of them had
  a fault, which only had to break the proof. The counterexamples cover 1,780 faults. The other 192 still only have to
  break a proof. The two theorems left are arithmetic facts about `swiss_map` that use no shipped code. The 399
  generated theorems have no fault of their own and are not counted. One fault for each theorem does not show that the
  faults or the theorems are complete. Several proofs that had relied on a lemma now check the shipped function, and
  the TLS 1.3 handshake theorem also covers a badly framed second message.
- The AlienPic playground query guard now holds aggregates and empty results to the 24-column output cap that it already
  applied to scans, projections, joins and windows. A grouped query with 10 group columns and 16 aggregates used to pass
  with 26 columns, and so did a wider query whose filter can never be true.
- Thirteen new audio suites compare the shipped audio runtime with references written from the published equations and
  formats: RNNoise, RNN-VAD, reverb, filter bank, echo canceller, binaural and pitch nodes, synthesizer nodes, both
  channels and off-centre settings of mixers, dynamics, chorus, convolution and effects, Opus framing and range coding,
  register pools, emitted loops, the Windows object auditor, the native shims' queue, drift and clock steps, and the
  worklet's event copy. The older suites missed many planted faults in this code. The new ones catch them, and they found
  no bug in the shipped runtime. The [verification guide](verification-and-security.md) names examples of what is still
  not covered.
- Deleted three handwritten Lean models of the audio runtime (`AdspPhase2`, `AdspPhase3` and `AdspWave345`, 81 theorems)
  with their frozen contracts and runner stages. They used no shipped code, so they stayed true whatever the code did,
  and still counted as audio proofs. The [suites above check the shipped code](designs/compiler/lean-coupling-remediation-design.md#audio-and-cryptography),
  theorem by theorem, with one gap closed on the way: the compiler must not exchange loops whose groups share state, and
  a test now checks that for both kinds of loop that it exchanges. The audio gate now audits 175 theorems instead of 256.
- Optimized AArch64 `-O2` bump allocation, cold-call shrink-wrapping, and `i32-vec` bounds-check codegen: enabled
  inline small-vector allocation (`vec-make-fast`) for spilled destinations with strictly ascending zero-overlap 16B
  `stp` fills (avoiding backward overlapping store-buffer stalls on Neoverse-V2), added post-pair straight-line
  batch-allocation coalescing onto `x27` with a single deferred bump, extended Case-B frameless shrink-wrapping for
  multi-cold-allocation leaves with trimmed prologue nil-inits, and propagated `INT32_MAX`/`INT32_MIN` constants
  and `x16` logical-immediate reuse across `i32-vec` range checks. Cuts AArch64 dynamic instructions by 9.2% on
  `Storage` (1.42x wall / 1.47x cycles on Grace Neoverse-V2), 10.9% on `Towers` (1.18x on Apple M4 Pro), and 11.0%
  on `Permute` (1.30x on Apple M4 Pro, 1.27x on Grace Neoverse-V2) with zero x86-64/Wasm32 template diff and
  size-neutral guarded AArch64 binaries.
- Closed AArch64 NEON runtime parity across 10 reachable byte/string/JSON/HTML/HAMT/FFI helpers (`rt_w1d_u8_sum_lanes`,
  `rt_w1x_eq_bytes_avx_val`, `rt_b_u8_vec_eq_range`, `rt_w1d_eq_bytes_raw`, `rt_b_bytes_find_json_special`,
  `rt_b_bytes_find_byte_in`, `rt_w1x_find_byte_sse`, `rt_w1x_html_special_sse`, `rt_ffi_scan_copy_json_str`,
  `rt_ffi_scan_copy_json_str_long`) with `"aarch64-os"` `-Os` impl-chain gating, delivering 1.55x Grace / 1.44x M4 Pro
  speedups on `u8-vec-sum`, 1.23x Grace / 1.51x M4 Pro on `u8-vec-eq-range`, -23.4% `hot.aln json` JSON special-scan
  instructions, 2.05x fewer instructions on 1 KiB `ffi-scan-copy-json-str`, and 2.03x fewer instructions on 1 KiB HAMT
  key equality (`rt_w1d_eq_bytes_raw`) while keeping short/bounded scans frameless (`<=` baseline instructions) and zero
  `-Os` / guarded binary size regression (`-64 B` `mini_os_a64`, `+0 B` `app_dbm_native_a64`, `-432 B` / `-60 B`
  `.text` `app_media_full_a64`, `-60 B` `.text` `--lib -Os --emit-lib-rt`, `-60 B` `.text` / `-256 B` `.rodata` `hot.aln -Os` object,
  `+0 B` `deltablue_os_a64` / `bounce_os_a64`) with byte-identical x86-64/Wasm32 output.

- Added [`--error-format=json`](cli-and-tooling.md) backed by pure
  [`lib/devtools_mods/diag_json.aln`](../lib/devtools_mods/diag_json.aln) for structured RFC 8259 UTF-8
  compiler/CLI diagnostics, isolated process-group deadline reaping in
  [`lib/devtools_mods/proc_group.aln`](../lib/devtools_mods/proc_group.aln), and pure-Alien RGB8/RGBA8 visual QA
  metrics in [`lib/devtools_mods/image_qa.aln`](../lib/devtools_mods/image_qa.aln).
- Reduced AArch64 `-Os`/`-O2` binary sizes and compile-time instructions via single-pass prologue register-safety
  bitmasking, frequency-ordered peephole predicates, expanded Tier-2 prologue/tail-call/`-Os` memcpy outlining,
  and static ELF `ADR`/`LDR-lit`/short-branch relaxation, shrinking `deltablue_os_a64` by 5.01% (`61,960 -> 58,856 B`),
  `mini_os_a64` by 4.66% (`203,224 -> 193,752 B`), `bounce_os_a64` by 4.24% (`52,792 -> 50,552 B`),
  `bench/perf_guard/browser_rt.aln` `-Os` by 3.51% (`484,280 -> 467,288 B`), and `browser_os_a64` by 2.44%
  (`1,446,312 -> 1,410,984 B`) while cutting `perf stat -e instructions:u` compile instructions by 0.16% to 1.30%
  on `mini_os_a64`, `browser_rt`, and `hello_darwin_a64` `-O2` (near-neutral on small `-Os` targets) with
  byte-identical x86-64/Wasm32 output.
- Moved the [ABBA benchmark of AlienVLM against PyTorch](ml/ml-vlm.md#abba-benchmark-against-pytorch) orchestration from
  Python to Alien (`run_a100_abba.aln` + capability-free `run_a100_abba_core.aln`) and shrunk `run_a100_abba.py` in
  place to the thin PyTorch/Transformers rival probe invoked by default (with `--py-bin`/`--pt-script` or `--pt-bin`
  overrides). Malformed output ends the benchmark, bounded per-cut timeouts and session cleanup end leftover processes,
  and pre-commit failures preserve the old results.
- Fixed standalone Darwin Mach-O `(cli-args)` and `ALIEN_GC_STATS=1` stderr reporting, enabled Darwin
  `acr_allowed_cpus` oversubscription detection, added AArch64 TTAS `sched_yield` backoff in `rt_spin_lock`, and
  calibrated AArch64 ACR spin thresholds (`rt_acr_pool_lock`, `xa-acr-links-worker-spin`), improving `bench_mc_acr`
  T4 p95 by 2.97x and T8 by 1.22x on Apple M4 Pro (Virtual) and T4 by 1.20x and T8 by 1.22x on Grace Neoverse-V2.

- [AArch64 FP and NEON](https://github.com/alienlang/alien/commit/0484baf0cc94ac1fe6c680f14f92702f4b799d19): added indexed floating-point multiply, compare against zero, and paired vector loads and stores. The multiply preserves NaN payload priority without using FMA.
  - On bare-metal Grace Neoverse-V2, the landing reports `1.03x` faster Bounce by wall time.
  - On a virtualized Apple M4 Pro, it reports `1.044x` faster NBody by wall time.
  - Guarded AArch64 binaries did not grow. The checked x86-64 and Wasm32 outputs are byte-identical.

- Cut the C bridge of the [AlienTouch](touch.md) test suites from 1,104 lines to 521. The tests now read and write engine
  structs, call exported functions and drive processes in Alien, from one table of offsets, constants and signatures. The
  bridge asserts every row of that table against the C headers, with the flags it is itself compiled with. As before, these
  differ from the engine's flags in the AOT-only browser V17 smoke and in two size-optimized AMBP stream programs.
- One Typed Alien-S leaf now decodes and checks each [AlienTouch](touch.md) event record, replacing a C loop around the
  checks, and the State check after every update walks its schema once instead of twice. In microbenchmarks, events
  without text decode up to 1.6x faster on x86-64 and 2.0x to 2.8x faster in Wasm, long text takes about as long as
  before, and State with named types checks 1.3x to 1.7x faster. Each web engine shrinks slightly.
- The [AlienOS Capstone](../examples/alien_os/unified_x64/README.md#kernel-test-scripts) in-kernel tests are now
  declarative scripts in ordinary Alien, compiled into one step table and run by a single small Alien-S leaf. This
  replaced seven hand-written state machines with 61% less source and kept every check, failure tag and banner.
- Moved the [AlienTouch](touch.md) hot-reload patch reader, bytecode writer and State-migration schema walkers from C
  to freestanding Typed Alien-S. This removes 363 lines of C, cuts native reload code by 9% to 19%, and makes the dev
  web engine smaller. Release builds are byte-identical. An embedded C11 oracle checks the new code on random and
  corrupted patches and schemas.
- Moved the 13 pure 59-bit integer arithmetic, shift, bitwise and ordered-comparison VM opcodes (`vm_arith`)
  out of `ext/touch/core/am_vm.c` into the hidden Typed Alien-S leaf `am_vm_s_arith` in
  `ext/touch/core/am_vm_leaf_s.aln` (`size.ext_touch.loc` `-26` LOC, `-1,135` C bytes; unrelated Pure Alien
  app rows do not link `am_vm.c` and are excluded). Representative linked whole-artifact sizes (`before -> after`):
  x86-64 `libalien_touch_jni.so` (Clang 21 + `ld.lld` stripped `-Os` `248,648 -> 248,232 B` `-416 B`, `-O2`
  `291,408 -> 290,944 B` `-464 B`; Clang 23 + GNU `ld.bfd` stripped `0 B` at `-Os` `251,776 B` and `-O2`
  `296,824 B` with `.text` `-430/-332 B`, unstripped `+40 B` strictly from non-allocated `.symtab`/`.strtab`
  metadata `24+14+2` for hidden `am_vm_s_arith`, not a section-transfer waiver); AArch64 freestanding core
  proxy `libam_core_{rel,dev,aot}.so` (`aarch64-linux-android29`, Clang 21 + `ld.lld` stripped, 4K/16K: `-Os`
  rel `114,688 -> 114,432 B` `-256 B`, dev `135,360 -> 135,104 B` `-256 B`, AOT `105,920 B` `0 B`; `-O2` rel
  `141,568 -> 141,376 B` `-192 B`, dev `166,656 -> 166,464 B` `-192 B`, AOT `130,496 B` `0 B`; proxy only,
  with true Android NDK APK and Apple/iOS final links honestly skipped on Linux); Wasm32 (Clang 21 + `wasm-ld`
  raw/gz9): release `87,172/42,613 -> 86,761/42,551 B` (`-411/-62 B`), dev `107,557/51,762 -> 107,147/51,734 B`
  (`-410/-28 B`), AOT `62,474/30,322 B` unchanged, `0 B` leaf shadow stack. Single-`cond` dispatch with direct
  `&r[a]` writes cuts x86-64 Callgrind `am_vm_invoke` instructions by `9.1%-33.6%` on the hot
  `CMP_LT/JMP_IF_FALSE/ADD/JMP` loop (not app-wide), while an all-13-op mixed loop is `-7.5%` at Clang 23 `-Os`,
  `-1.6%` at GCC 11 `-O2`, and `~2-3%` higher at Clang 23 `-O2` depending on operand mix (`+2.1%` builder,
  `+3.1%` independent). Backed by 8-target audits, C11 oracle fuzzing and 85 exact-exit leaf mutants.
- [Media SDK](media.md) builds now generate their private C headers from Alien instead of keeping hand-written copies,
  and the Android bridge's argument checks, error texts and result packing moved from C to Typed Alien-S. A new test
  runs the documented C11 build commands and checks the objects they produce for x86-64 Linux, AArch64 Linux and AArch64
  macOS. A fault-injection test checks buffer, reference and array rules on 15,369 success and failure paths of the bridge.
- The [Android model bridge](../examples/ml_mobile/android/ampk_jni.c) and the Apple timing host now take their diagnostics,
  option parsing and verdicts from Typed Alien-S. Every model call runs through one shared path that the compiler specializes
  for each entry point, so on x86-64 at the shipped `-Os` all successful and nearly all failing calls run fewer instructions. A
  model JVM replays 7,067 success and failure paths, byte for byte, against traces recorded from the previous bridge.
- Repaired two [AlienPic playground](../examples/alienpic/playground/README.md) test suites that failed on `main`: the
  builder stub now copies `pg_html.aln`, and the Alien-H diagnostic check derives its line and column from the source.
- Ported four more C hosts of the [leaf C-ABI](designs/compiler/alien-leaf-cabi-design.md) suite to pure Alien. They run
  as Alien libraries on foreign and library-owned threads. Small assembly stubs overwrite scratch registers and dead
  stack around library calls, callbacks and libc calls, so a library that reads a stale value no longer passes by luck.
- The ml_mobile tests now keep the C constants and struct layouts that their Alien harnesses rely on in
  [one Alien table](../tests/ml_mobile/mlm_abi_pins.aln). Each script that builds a harness first compiles the table against
  the headers for x86-64, AArch64 and Wasm32, in C and C++, and a new `abi` suite also proves the compilers judge every
  row. The counters behind the zero-allocation tests are Typed Alien-S, and each audit first shows that every counter
  works. The floating-point environment test runs its probes as an Alien callback. This removes about 650 lines of C, C++
  and headers.
- Moved more of the [AlienPic playground](../examples/alienpic/playground/README.md) host logic from JavaScript to Alien:
  the backend Wasm now appends and compacts the WAL in one call per write, one compiler call returns the UI delta and
  State schema hash, and Alien emits the Workbench and AlienOS UI updates. A separate Alien check reads headers,
  transaction ids, sequence numbers, lengths and checksums from the database bytes themselves, so an outdated image, or
  one damaged in any of these, never replaces saved data. It does not decode the contents of rows. IPC cleanup now also
  reports custody and discards the host buffer when the core is down. The shipped JavaScript shrinks by 4.5 KB.
- Ported three more of them: the live AArch64 host, and the runtime stubs that the AArch64 and x86-64 hosts share. Threads,
  TLS keys and a signal-safe store decoder are now Typed Alien-S. The AArch64 `-Os` suite also passes where the default
  model of `qemu-aarch64` has no LSE atomics.
- The [AlienEmbed corpus generator](ml/ml-embed.md) is now pure Alien (`bench/ml/embed/gen_corpora.aln` and
  `bench/ml/embed/gen_corpora_core.aln`) with zero Python, NumPy, PIL, or HuggingFace checkpoint dependencies.
  It generates deterministic SplitMix64 text corpora and native Baseline DCT JPEG / VP8 WebP images, publishes
  files atomically at mode `0644`, and guards regular-file `RLIMIT_FSIZE` on both output files and stdio.
- The [u64 ALU exact-integer oracle](designs/compiler/alien-u64-design.md) is now pure Alien (`bench/u64/oracle_check_core.aln`
  with `--caps none` and `bench/u64/oracle_check.aln`) and deletes `bench/u64/oracle_check.py`. It recomputes all 25
  `u64` builtins from independent arbitrary-precision integers, checks `results.json` summaries and ratios strictly,
  captures child output through a private `0700` FD-relative directory, and guards regular-file stdout/stderr writes
  against `RLIMIT_FSIZE` / `SIGXFSZ`.
- Moved [AlienTouch](touch.md) schema type-expression validation to Typed Alien-S for native and Wasm builds.
  The same leaf now checks sequence depth and named references wherever the C codec walks a descriptor.
- The [AlienBrowser comparison with WKWebView and Mobile Safari](../bench/browser/README.md#wkwebview-and-mobile-safari-on-a-mac)
  now runs in pure Alien instead of Python. A failed Safari check exits 1, and the asset version follows the web app.
- Accelerated AlienDW parallel `Q3` and `Q4` (`dw_q3` and `dw_q4`) with `with-arena` reclamation and `pmap-vec` Phase-2 reduction over 1024-key L1 blocks with min-replace Top-K (`topn-pos-scan`), zero-flatten stripe probing (`dw-q4-surv-stripes`, `dw-q4-u8-walk`), and an 8-sink rotating cmov probe leaf (`q4-dense-leaf-u8`, preserving `q4-dense-leaf-u8-ts` for boundary chunks), removed dead bit-1 tracking in `q1-surviving-stripes`, deduplicated cold `lib/dw/` `__fx` clones to stay within `size.app_dw_x64` budgets, and added `T=1..8` parity and edge-case regression coverage in `tests/dw/run_dw_tests.aln` (`w3d-par-q3-q4-parity`).
- Accelerated AlienDW parallel/serial `Q1` and `Q2` and AlienDB `db-col-sum-where-ge` (`dw_q1`, `dw_q2`, and `db_multi_shard`) with AVX2 range-mask Dekker TwoSum, zero-flatten stripe binary search, flat worker-partial folding, and non-negative `i61` checked sum fast paths while preserving bit-exact `T=1..64` parity.
- Bounded ACR slab cold-slot ledger growth (`acr_slab_cold_pages`) to `min(2048, ceil(acr_max_live / 510) + 16)` pages, moved cold-page `mmap`/`munmap` outside `acr_slab_lock` with bounded spare-page retention (`acr_slab_cold_spare`) on failed `munmap` and `--lib` teardown, and restored unpushed slots on `mmap` outage (`t80_acr_slab_cold_outage`).
- Accelerated AArch64 NEON 2D blits (`u8-vec-blit-2d`), long string/buffer copies (`rt_w1d_str_append_copy_long`,
  `rt_w1d_join_copy_long`, `rt_w1d_u8_move`, `rt_w1d_strbuf_reserve`), dynamic `l.memcpy` loops, and lowered
  `v.packh` directly to single-instruction NEON `zip2.2d` (`v-zip2-d`) across the AArch64 ELF/Mach-O backends
  and `alien-ir-verify`, cutting `dom_browser` instructions by 74.9% (2.76x kernel wall on Apple M4 Pro, 2.08x on
  Grace Neoverse-V2), `copy_concat` by 61.5% (~1.5x kernel wall), and `awfy_bounce` by 7.6% (~1.14x wall) with zero
  x86-64/Wasm32 template diff and size-neutral or smaller guarded AArch64 benchmarks.
- [Alien-H (`.alh`)](language-guide.md) now maps hyphenated identifiers bijectively to bare `snake_case` (breaking change for unbackticked literal-underscore `.alh` identifiers; use backticks for literal underscores), uses `::` for module qualification (`nn::swiglu_fwd`), adds `===`/`!==` numeric equality infix operators alongside `==`/`!=` (`equal`) and `eq(...)`, and formats idiomatic constructs against a 78-column soft line-width target (see [Design Section 6.5](designs/compiler/alien-surface-syntax-design.md#65-pretty-printer-formatting--78-column-soft-wrapping-libsurfaceprintaln) for wrapping behavior and soft-target boundaries).
- Added [AlienTouch](touch.md) tests for Android role lengths, UIKit role IDs and mixed Clang Wasm witnesses.
- The [KV-cache decode benchmark](../bench/ml/xform/README.md) now has a pure Alien driver instead of a shell script.
  It checks all settings before any GPU work, finds its own checkout and replaces each log atomically.
- `alien-run` now exits 1 instead of dying from `SIGXFSZ` when the output of a script would exceed `RLIMIT_FSIZE`. It
  also exits 1 when the script succeeds but its stderr cannot be written.
- The [AlienPic](../examples/alienpic/playground/README.md) and
  [AlienDB Mobile](../examples/db_mobile/playground/README.md) playground pages are now generated by pure Alien at build
  time, with byte-identical output.

- The [media studio](media.md) now takes its decode plans, output formats, encode statistics and frame readout from one
  pure Alien module, and its end-to-end test is Alien instead of JavaScript. Test code left the shipped core module,
  which is 16% smaller.
- Moved more of the [audio studio](audio-dsp.md) out of JavaScript: parameter, routing and meter math now runs in
  pure-Alien Wasm, controls and the WebAudio graph are declared in the `.aln` page generator, and
  [media studio](media.md) reset text moved into `.aln` HTML attributes.
- Added a [pre-push check](../tools/scripts/pre_push/check-dir-density.aln) that stops directories from growing past 50 files.
  Moving a file without changing its bytes no longer requires formatting it first.
- [Perf-Guard](../bench/perf_guard/README.md) `--full` now covers the 13 [multicore workloads](../bench/multicore/README.md#perf-guard)
  at 1, 4 and 8 threads. A slower single-thread time, a drop in scaling or a wrong checksum fails the run.
  `--quick` is unchanged.
- Moved AlienOS [desktop](os/os-desktop.md) panel layouts, input routing, Wasm admission, media permit gates and browser
  store framing from JavaScript to pure Alien. The new `alien_desktop_ui.wasm` adds about 97 KiB gzipped to the cold
  boot. The AlienKey **Reset Demo** button now works: its confirmation step used to clear itself.
- Fixed a desktop app size test that passed when `gzip` failed.

- The [GPU training scorecard](designs/ml/alien-train-gpu-design.md) now formats A100 and H100 results in pure Alien.
  It rejects unsafe public labels and non-finite metrics before replacing an output file.

- On Apple Silicon, [`make ml-runtime`](cli-and-tooling.md) skips CUDA PTX generation and packing by default
  to avoid running out of memory. It still builds Metal and Vulkan shaders.

- Moved the [ABBA benchmark of AlienTrain-GPU against PyTorch](../bench/ml/train/bench_abba.aln) from Python to Alien.
  Each arm now has private compiler caches, malformed results of a run end the benchmark, and a failure keeps the old results.

- Split AlienDB Mobile test drivers, Web SDK probes and mutant fixtures into modules without changing coverage.

- The [AlienDiffusion Gate B A-B-B-A benchmark harness](ml/ml-diffusion.md) is now orchestrated in pure Alien
  (`bench/ml/diffusion/bench_abba_core.aln` with `--caps none` and `bench/ml/diffusion/bench_abba.aln`),
  shrinking `bench/ml/diffusion/bench_abba.py` in place to the minimal PyTorch/diffusers rival worker and
  1 kHz NVML sampler. All CLI validation, linear-time selection, SplitMix64 bootstrap CI95, `ldd` CUDA closure
  accounting, page-cache prewarming, bounded `setsid` child teardown, `RLIMIT_FSIZE`/`fdinfo`-guarded stream
  writes, and atomic `0644` JSON publication run in pure Alien.

- The [AlienDiffusion checkpoint verifier](designs/ml/alien-diffusion-design.md) is now pure Alien and needs no Python.
  It refuses symbolic links inside checkpoints and malformed manifests, and replaces its output file atomically.

- The [AlienServe invariant checks](ml/ml-serve.md) for the radix KV cache and speculative sampling are now pure Alien and
  need no Python or NumPy. They check the cache after every operation instead of every 100th.

- Mobile ML tests now decode Wasm binaries directly to avoid runaway LLVM 18 output on Ubuntu 24.04.
  They also reject unsafe AArch64 helper calls and invalid file sizes without raising footprint limits.

- Sped up [AlienFS](../bench/alien_os/README.md#alienfs--proven-access-make-bench-alienfs) replacement writes by `1.07x`.
  They still trail SQLite3 WAL, at `0.80x` its speed instead of `0.74x`. These before and after figures are medians of
  30 interleaved runs that are not in the results file.
  - The entries trie keeps one node per run of single-child levels and resumes branch hashes from a saved SHA-256
    state. Root hashes and the on-media format are unchanged.
  - A superblock rollover still rescans both mirrors before it erases one. On RAM-backed stores with 4 KiB blocks
    and more than two slots per mirror, it now leaves a scan cache once both new mirrors verify, so the next commit does
    not rescan them. The median p99 falls from `17.4 us` to `14.5 us`.
  - The replacement benchmark now runs 4,016 warm-up puts on both sides. With 16, page faults could double the
    AlienFS result. Ratios from earlier captures are not comparable.
  - `alienfs_bench.aln --check` judges recorded numbers against the budgets in its source, not stored pass flags.
  - Native `os.*` `.text` is over 1% smaller in T1 and T1-Enc. All three native targets remain open.

- Fixed GCC -O3 warnings in the [AlienTouch](touch.md) iOS reconciler and split its leaf tests from UIKit parity checks.

- The [proof provenance gate](agents/proof-authoring.md) now lets a grandfathered Lean proof move to a new path when its
  bytes and its lock entry stay the same. Copies, edited moves and swapped proofs are still rejected.

- Moved option parsing, planning and reporting of the KVM [warm-reset](os-boot.md),
  [multi-domain](../bench/alien_os/kvm_md/README.md) and [web](../bench/alien_os/uk_web/README.md) benchmarks from
  Typed Alien-S into their regular Alien runners. The timed VMM loops and the JSON schemas are unchanged.

- Fixed AlienOS Capstone first boots failing with `ERR_TPM_FAULT reason=provision` on busy hosts: Stage 1 now waits 10 s, not 1 s, for the host to sync each virtual TPM commit. Hung, tampered and failed-sync TPMs still halt before `init`. The KVM suites now keep TPM state in `/dev/shm`.
- Trimmed the [AlienTouch](touch.md) web bundle by 122 B gzipped and checked all 11 Kit roles against Android's parser.

- Fixed Chrome boxing wide [AudioWorklet](audio-dsp.md) ring cursors and sample positions during successive shared-memory swaps.
- Fixed [AudioWorklet](audio-dsp.md) hot swaps allocating boxed timestamps when the sample counter crosses 2^31 or wraps.
- Fixed a GCC 13+ `-O1 -Werror` build failure (`-Wstringop-overread`) in the [AlienTouch](touch.md) SHA-256 header.
- Removed a garbage-collection source from the [audio_rt AudioWorklet](audio-dsp.md) hot swap: replayed events no longer
  allocate a boxed number per record when V8 leaves the event writer out of line, as Node 22 does. The audio_rt suites
  now also pass with real Chrome, a clang that defaults to PIE, and valgrind on slow hosts.
- Added an opt-in [map canvas and tile cache](designs/touch/map-canvas.md) to AlienTouch Kit.

- Fixed [AlienTouch](touch.md) web taps firing twice when a busy page delayed the browser's click. The
  guard now ends after 13 timer intervals of 50 ms (650 ms), not counting any that took over 150 ms.
- Fixed races in the [multicore runtime](concurrency-guide.md):
  - Actors: a detached `--lib` thread or failed `spawn` answers every monitor. Monitor nodes become
    the `down` messages, so delivery allocates nothing.
  - TCP: each connection has its own pending-byte counter, so unread bytes of closed connections no
    longer count against new ones. A failed `node-listen` never exposes a node id and can be retried.
  - Mailboxes: when memory runs out while a busy actor's fan-in lane moves into its mailbox, messages that
    were already accepted now stay queued in order. They used to be dropped with no error on either side.
  - Pool and large vectors: a failed pool start releases its lock, and a vector lent to a pool task is
    never updated in place.
  - Futures: a pool worker no longer keeps a finished result as a GC root after resetting its heap. On x86-64 a later
    future on the same worker could crash in the collector.

- Fixed a memory and speed regression in parallel jobs with results of 1 MiB or more. The caller now collects
  before it dispatches a batch, not while it takes over that batch's results, so workers reuse dead buffers at
  once. With `--acr`, a large future result is copied once instead of twice. Medians on the
  [Arrow IPC](../bench/arrow_ipc/README.md) benchmark, before and after:
  - 8 cores: in-memory write 10.03 to 2.50 ms (peak RSS 453 to 270 MiB), LZ4 file read 20.06 to 15.18 ms (255 to 210 MiB).
  - 16 cores: in-memory write 6.28 to 2.06 ms (peak RSS 486 to 309 MiB), LZ4 file read 19.72 to 15.26 ms (260 to 216 MiB).

- Proved 108 claims about decision rules of the [actor runtime libraries](acr.md), the web header check, the
  [OpenTelemetry](otel.md) raw header check and the playground query guard, over code extracted from the shipped sources.
  `make verify` plants 119 faults in those sources, and Lean refutes the claims for every one. Merging two registers with
  equal values is 1.6x to 6x faster. Values that differ take longer: 8 to 12 ns when the first bytes differ, and
  up to 1.3x as long after a long equal prefix.

- Fixed [Raft](acr.md) clusters that could stay without a leader for good. A leader that removed itself while cut off kept
  the removal in its log alone and never stood for election again. No other server could win against its longer log. It
  now stands until the removal is committed. It then takes a snapshot, so that it stays quiet after a restart and can be
  added back without an election.

- Fixed the [AlienTouch](touch.md) Wasm engine build with Clang 17 and with Ubuntu 24.04's Clang 18. Its stack audit
  stopped with `changed linked recursion witness: conf_val` because it knew only the Clang 21 and 23 code shapes. The
  depth guards and measured stack are the same on all four compilers, and a mix of shapes still fails.

- Moved the [AlienPic playground benchmark](../bench/playground/run_bench.aln) from JavaScript to Alien. A bridge
  of 80 lines remains for V8 and JavaScriptCore.

- Moved the [audio_rt Wasm benchmark](../bench/audio_rt/README.md#wasm-benchmark) from JavaScript to Alien. A bridge
  of 80 lines remains for V8 and JavaScriptCore.

- Unified [ML Mobile proof extraction](designs/ml/alien-ml-mobile-design.md#101-proofs) under five typed modules.
  - The five suites audit 132 public obligations, 179 including private helpers.
  - Plan keeps its 21 original obligations and adds `scratch_alignment_agrees` over the typed extract.
  - Native vectors check scratch rounding in both allocator modes, including an already-aligned 3,072-byte request.
  - Vision moves all 12 theorems without changes and preserves all 30 native replay fault checks.
  - Retired the last four `debt:*` rows under `bench/verify/ml_mobile/` in the
    [structural lock](../bench/verify/proof_value.lock), leaving zero. The `verify_plan.aln` projections remain
    model-level with no direct production callers.

- Bound [mobile control proofs](designs/ml/alien-ml-mobile-design.md#101-proofs) to typed extraction.
  - Check blank suppression, BPE packing and sampler ordering against 28 native faults and a changed sampler limit.

- Moved [mobile scalar quantization and packed dot products](../ext/ml_mobile/ampk_scalar_s.aln) to
  freestanding Typed Alien-S, preserving the C API and the two-lane floating-point reduction order.

- Added typed quantization and layout contracts to [ML Mobile verification](verification-and-security.md),
  with live checks of scratch allocation, packed scales and production KV cache writes.

- Fixed [AlienDB Mobile](db-mobile.md) queries that exceeded the heap budget for small rows with large column limits.
  Rows now charge their stored bytes in memory, after a checkpoint and after a reopen. A page reserves only its own
  rows and one lookahead. Selecting a narrow column from wide in-memory rows now charges every full row the query
  visits, as reads after a reopen already did, so such a query may need a larger `maxHeap`. In-memory ranges charge
  work for absent keys. Scans charge 16 units of work for each stored row, and also for deleted rows that a checkpoint
  has not yet removed.

- Fixed [AlienDB Mobile](db-mobile.md) data loss in Chromium Incognito windows left idle for 10 minutes.
  The Web worker now keeps the active log alive while a database is open for writing.

- Fixed Android native event delivery after rebinding, keyboard focus and dismissal, bundled asset paths,
  and rounded clipping with foreground borders in [AlienTouch](touch.md).

- Fixed iOS VoiceOver labels and tap roles, focus restoration, reentrant effect delivery and HTTP/storage effect leaks.

- Fixed iOS VoiceOver skipping labelled containers that hold only images, and native views announcing their own
  label instead of the node's. A native view that an app reuses gets its own label back. Corrected the haptic effect
  kind (`3`) in the [AlienTouch](touch.md) guide and widget gallery.

- Moved the [desktop audio DSP benchmark](../bench/alien_os/README.md#desktop-audio-dsp-benchmark) from JavaScript
  to Alien. A bridge of 180 lines remains for V8, AudioWorklet and Chromium.

- Moved the [embedded Wasm32 benchmark](../bench/embedded/README.md#wasm32-benchmark) from JavaScript to Alien.
  A bridge of 80 lines remains for V8 and JavaScriptCore.

- Moved the [boot, package and keystore Wasm32 benchmark](../bench/alien_os/README.md#boot-package-and-keystore-wasm32-benchmark)
  from JavaScript to Alien. A bridge of 80 lines remains for V8, JavaScriptCore and `node:crypto`.

- Moved the [W7 browser RPC benchmark](../bench/web/README.md#extended-suite-run_extended_benchaln-bench_w2b_h3aln) from
  JavaScript to Alien. A program of 167 lines remains for the Node.js rival server and the client of both arms.

- Moved the [AlienFSM](../bench/verify/fsm/verify_lean.aln), [AlienTrain-GPU](../bench/verify/train/verify_lean.aln) and
  [AlienDW-GPU](../bench/verify/dw_gpu/verify_lean.aln) Lean proof gates from Bash and Python to Alien. All three now
  compile the exact text they checked, replay it through the kernel with `leanchecker` and audit every compiled constant.

- Moved the [`u64` Wasm32 parity check](../bench/u64/README.md) from JavaScript to Alien.
  A bridge of 60 lines remains to run modules on V8.

- Moved the [AlienGames benchmark runner](../bench/games/README.md) from JavaScript to Alien.
  A bridge of 50 lines remains for Go Wasm and zlib on V8.

- Cut the instructions of opening an [AlienDB Mobile](db-mobile.md) database by 5x, measured on the 100k-row lazy v2
  open call (shell creation excluded, matched repository benchmark). Every checksum and ordering check stays in place.

- Moved the server control of the [AlienWeb profiler](../bench/web/profile_web.aln) from an embedded shell script to
  Alien. It stops servers with all their children, also when the profiler is killed, reports failed passes and tools, and
  never writes through links in `WORK_DIR`. The [benchmark guide](../bench/web/README.md) states which processes it finds.

- Moved the [AlienGames compile-time and live-edit benchmark](../bench/games/README.md) (G4) from JavaScript to Alien.
  A bridge of 65 lines remains to run the edits on V8.

- Added [PostgreSQL v3.0 checked framing](../lib/checked_mods/pgwire_checked.aln) and 16 canonical encoders.
  The clean-room extraction and mutation methodology was inspired by [Rattle](https://github.com/anthropics/rattle).
- Added [checked MQTT 3.1.1 and 5.0 framing](../lib/checked_net_mods/mqtt_checked.aln) and canonical packet encoders.
  The [mechanically extracted proof suite](../bench/verify/mqtt_checked/) uses a clean-room
  checked-codec methodology inspired by [anthropics/rattle](https://github.com/anthropics/rattle).
- Added [Redis and Valkey RESP2/RESP3 checked framing](../lib/checked_net_mods/resp_checked.aln) with resumable pipelines and
  canonical request encoders, using the same methodology.
- Added [MySQL and MariaDB checked packets](../lib/checked_mods/mysql_checked.aln): multi-packet runs, sequence rules, strict
  length-encoded integers, command and response validation, and canonical encoders proved to round-trip.
- Added [checked PDF 1.0-2.0 classic framing](../lib/checked_mods/pdf_checked.aln) and a minimal PDF 1.4 encoder.
  The [mechanically extracted proof suite](../bench/verify/pdf_checked/) uses a clean-room
  checked-codec methodology inspired by [anthropics/rattle](https://github.com/anthropics/rattle).
- Added [checked Apache Arrow IPC validation](../lib/checked_mods/arrow_ipc_checked.aln) for streams, files and
  tensors, with a minimal UInt8 stream encoder. The [mechanically extracted proof suite](../bench/verify/arrow_ipc_checked/)
  uses a clean-room checked-codec methodology inspired by [anthropics/rattle](https://github.com/anthropics/rattle).

- **AArch64 P3 Late Scheduler, Media Leaves, Outliner, and Zero-Memset Folding (`src/be/a64/xa_be_a64_p3.aln`, `xa_be_a64_prog_a.aln`, `xa_be_a64_prog_b.aln`, `xa_be_a64_media_leaf.aln`)**:
  - Added post-diet `-O2` GPR+FP+NEON latency scheduler (`xa-be-a64-p3-sched-late`), GC-slot-safe adjacent `ldp`/`stp` pairing (`xa-be-a64-p3-pair-adj`), constant-zero small `l.memset` (`8..64 B`) `stp xzr, xzr` folding, dead raw frame-slot store elimination, `0..2`-mid `cset; cmp #0; csel` folding with exact frame-provenance stepping, and `-Os` framed `l.memset`/`l.memcpy` outlining.
  - Upgraded `xa-a64md-adler32-ir` to a 12-insn/32B ARMv8.0 NEON `uaddlp`/`uadalp`/`umull`/`umlal` loop, `xa-a64md-crc32-ieee-ir` to 4-way interleaved 64B `pmull`/`pmull2`, and `xa-r4a-resample-{h,v16}-ir` to paired `ldp` 2x tap loops, reclaiming ~5.8 KiB of compiler RW `.bss` with 0 `f64-fma` and 0 x86-64 template drift.
  - Added `tests/multi_target/aarch64/a64_p3_media_opt_test.aln` verifying 31 MIR, disassembly, `-Os` IPRA, Adler-32 all-`0xFF` (`4160..65536 B`), and cross-target live QEMU parity checks.
- **AArch64 Runtime Poly, OTel, and R5 Media Optimizations (`src/air/rt/xa_air_rt_w1_data_poly.aln`, `src/air/rt/xa_air_rt_w1_otel.aln`, `src/air/rt/xa_air_rt_w1_r5.aln`)**:
  - Vectorized AArch64 NEON fast paths for `quote_bytes`, `fmt_sym`, `sfind_twoway`, `beam_step_chk`, base-10^9 `big_to_str`, OTel `bag_valid`/`ts_valid`/`copy_a64`/`zero_a64`/`ring_push`/`span_end` (keeping single-copy-atomic `load-acq i64` shard scans), and R5 `idct8x8`/`fdct8x8_sw`/`color420`/`vp8_fancy`/`resize_row_ext`/`vp8_p0_row`/`vp8l_xform`/`vp8_lpf_line`.
  - Reclaimed ~80 KiB of compiler RW `.bss` (~33.5 KiB net RW segment reduction) via compact string-parsed AArch64 routine builders with `+0 B` AArch64 `-Os` delta and `0` x86-64 template drift.
  - Added `tests/multi_target/aarch64/a64_rt_poly_otel_r5_test.aln` verifying cross-target parity across `-O1`, `-O2 --verify-ir`, `-Os`, `GC64K`, `ALIEN_NO_HW_MEDIA=1` SW fallback, and `--otel`.
- **AArch64 Runtime IO, FD, Buffer, Checksum, and PAL Fast Paths (`src/air/rt/xa_air_rt_w1_sys_io.aln`, `src/air/rt/xa_air_rt_w1_fd.aln`, `src/air/rt/xa_air_rt_pal.aln`)**:
  - Added Linux AArch64 `lseek`/`pread64` + NEON `\n` scanning in `read-line`, 64B/32B/16B NEON NUL validation, single-load `u8-vec-u56-at`, frameless nursery FBIP `u8-vec-set-u{16,32,56,64}` fast paths, and 128B/iter paired `ldp`/`stp q` `u8` copy/fill/blit2d loops.
  - Fixed AArch64 `rt_crc32_ieee_raw` hardware dispatch (`f & 2` PMULL gate), added inline `<= 64 B` CRC32C and direct `rt_adler32_hw` tailcalls, and vectorized AArch64 PAL `rt_lib_ffi_{find_byte,memeq,memcpy,memset}` and `rt_mut_bytes_{fill,copy_from}` while shrinking compiler RW `.bss` by 7.1 KiB (`+0 B` AArch64 `-Os`).
  - Added `tests/multi_target/aarch64/a64_rt_io_fd_test.aln` verifying cross-target parity across `-O1`, `-O2 --verify-ir`, `-Os`, `GC64K`, seekable/pipe stdin, and `ALIEN_A64_CRC32=0 ALIEN_NO_HW_MEDIA=1` SW fallback.
- **API change:** `ets-size`, `ets-expire-now`, `ets-i64-size` and `ets-i64-expire-now` in
  [`acr_ets`](../lib/acr_mods/acr_ets.aln) now return `(? i64)`: `nil` when a shard is unavailable, never a
  partial count. Compare results with `equal`, not `fx=`. ETS tables also survive overloaded clients,
  and killing an actor blocked in `force` or on a socket now ends it promptly.

- Made message and MIR-name deduplication in the [K3 KVM builder](../bench/alien_os/kvm_md/kvm_md_build.aln) linear
  instead of quadratic: 4,096 distinct messages take 0.22 ms instead of 20.7 ms. Every build output is byte-identical.

- Separated Lean proofs that are bound to shipped code from design models and from proofs over code that does not ship.
  Lean itself now decides [which statements reach extracted code](designs/compiler/lean-provenance-audit.md), and the
  [verification inventory](verification-and-security.md#complete-lean-4-verification-inventory) counts each kind apart.
- Extended the [AlienSimp](../bench/verify/AlienSimp.lean) proof tactics with 125 proven lemmas from the shared typed
  library, covering 61-bit fixnum arithmetic, vector and string access, and checked buffers. `alien_omega` and
  `alien_bounds` now try plain `omega` before the full simp set, which cuts Lean time for the eleven proof files that
  use them most by about 20%. A [test](../tests/lean_typed/prelude_simp_test.aln) covers every added lemma.

- The iOS ADMP generator derives the Swift codec's max nesting depth from the Alien protocol
  and checks that the public opcodes and internal checkpoint exclusions cover every valid opcode.

## Daily Entries (Newest First)

- **[2026-12-29](changelog/2026-12-29.md)** (1,740 commits):
  - Retired Wasm ML C kernels, `ampk_pool.c`, `ampk_tok.c`, the Apple process shim, AMPK text dispatch, AUv3 lifecycle bodies, and parallel actor `--lib` hosts into [Typed Alien-S](alien-s.md); closed A100 [RecSys](ml/ml-recsys.md) `fullstack_v2` to 5/5 wins (`1.2672x` geomean) and 15-cell B2B to 14/15 wins (`1.1926x`) with 20 Pure-Alien PTX kernels; and landed browser `js_web_apis`, `TypedArrays`/`DataView`, `js_collections`, and a read-only stdio MCP server.
  - Upgraded fault gates across codecs, ML, vault, Alien-S, [AlienDB](db.md), [AlienDB Mobile](db-mobile.md), media, [AlienTouch](touch.md), and game proofs so Lean's kernel refutes each theorem on a concrete input with a planted source fault while rejecting every counterexample on unedited source; added non-colliding Raft election slots, `unknown` write outcomes, and store `LOCK` hardening; enforced clean public commit hygiene and stale-chart pre-push checks; and landed Genoa ratchets through Wave-53 alongside Opus CELT, regex, Wasm VM, and Win64 parity wins.
  - Across [`alienlang/*`](https://github.com/alienlang): `mobileos` landed AlienDroid-Lite Step 1 APK/DEX AOT, Obsidian UI/Arcade, TLS/HSTS, and a 1,500-case lock proof; `alien-harness` released `v0.7.0` through `v0.8.0`; `alien-migrate` released `v0.2.0` through `v0.4.0`; and `homebrew-tap` added `alien-migrate` and bumped `alien-harness`.
  - Thanks to [@tuannx](https://github.com/tuannx) for ten landed PRs ([#48](https://github.com/alienlang/alien/pull/48), [#49](https://github.com/alienlang/alien/pull/49), [#50](https://github.com/alienlang/alien/pull/50), [#52](https://github.com/alienlang/alien/pull/52), [#55](https://github.com/alienlang/alien/pull/55), [#56](https://github.com/alienlang/alien/pull/56), [#70](https://github.com/alienlang/alien/pull/70)-[#73](https://github.com/alienlang/alien/pull/73)) and RFCs [#66](https://github.com/alienlang/alien/issues/66), [#68](https://github.com/alienlang/alien/issues/68); and to [@tony-aikit](https://github.com/tony-aikit) for Win64 issues [#74](https://github.com/alienlang/alien/issues/74)-[#78](https://github.com/alienlang/alien/issues/78) and PRs [#79](https://github.com/alienlang/alien/pull/79)-[#81](https://github.com/alienlang/alien/pull/81). [Full credits](changelog/2026-12-29.md#community-and-project-credits).

- **[2026-12-28](changelog/2026-12-28.md)** (1,595 commits):
  - [Typed Alien-S](alien-s.md) added x86-64 ELF AVX2/FMA3/F16C 256-bit SIMD and `f16`/`bf16`, per-leaf symbol visibility (verified on ELF64/Mach-O64), and over-aligned stack buffers, borrow tables, and typed C callbacks (`--allow-extern-c`) under `--verify-ir` (bringing the compiler to 280 modules). Retired `am_vm.c`, the [AlienTouch](touch.md) C codec and AMBS stream C code, and four C preload/probe files (558 lines) into Typed Alien-S, while preserving explicit module exports and profile-determined return-SROA budgets.
  - Added CI shape, timing, and cost budgets to Perf-Guard and the [Rational Tradeoff Framework](tradeoff-framework.md), sharded multi-target CI into four `linux-mt-suites` jobs, landed Wave-32 Genoa downward-only ratchets (37 tightened, clean Row 299), cached Linux `alien --file --run` executables, pruned unreachable helpers and sped macro dispatch in the compile-time sandbox, and accelerated WebP VP8, Parquet hybrid run scanning, and XLSX lookups.
  - Documented [AlienDB](db.md#known-problems-acknowledged-writes-can-be-lost) `ALNR`/Raft cluster warnings (linked from `README.md`) and [`db.pitr`](db.md#known-problem-archiving-after-a-restore-dbpitr) archive caveats, hardened archives against Windows device names (raising uncalled library proofs to `41` files / `1,282` public theorems), retired the manual `lib/README.md` catalog count, and trimmed `AGENTS.md` back under 10,240 bytes (ending at 10,118 bytes).
  - Thanks to [@tuannx](https://github.com/tuannx) for [#60](https://github.com/alienlang/alien/issues/60), [#57](https://github.com/alienlang/alien/issues/57), new browser PRs [#70](https://github.com/alienlang/alien/pull/70)-[#73](https://github.com/alienlang/alien/pull/73), new RFCs [#66](https://github.com/alienlang/alien/issues/66)-[#69](https://github.com/alienlang/alien/issues/69), follow-ups on [#48](https://github.com/alienlang/alien/pull/48) and [#56](https://github.com/alienlang/alien/pull/56) (plus project replies on [#52](https://github.com/alienlang/alien/pull/52), [#55](https://github.com/alienlang/alien/pull/55), [#62](https://github.com/alienlang/alien/issues/62), and [#65](https://github.com/alienlang/alien/issues/65)); and to [anthropics/rattle](https://github.com/anthropics/rattle) for clean-room inspiration. [Full credits](changelog/2026-12-28.md#community-and-project-credits).

- **[2026-12-27](changelog/2026-12-27.md)** (1,148 commits):
  - [Typed Alien-S](alien-s.md) added Windows x64 COFF objects, 18 AArch64 NEON ML SIMD ops, and x86-64 AVX-512/VNNI vectors (bringing the compiler to 277 modules). The Pure-Alien ML runtime added freestanding Metal and Vulkan/SPIR-V helper leaves, Hopper/Blackwell host orchestration, and an NCCL implementation in Alien, tested only with mock drivers (not yet run on a GPU; the runtime still used its C entry points), ring-3 AlienFS retired C, and [AlienDB Mobile](db-mobile.md) added read-only `rescue` open.
  - Expanded Windows x64 parity suites and hosted measurements, withdrew non-comparable crypto claims and synced stdlib charts, and regenerated [ML overview SVGs](ml.md) to match the latest certified H100 sweep (`1.30x`, `35W/9T/1L` against the strongest baseline, Llama-3 8B BF16 at length 128 at `0.973x`, superseding earlier `41W/4T/0L` and `36W/8T/1L` sweeps).
  - Split 30-shard Lean verification into `lean-verify.yml`, enabled `sync-doc-links --check` on every push, and split 18 guides into `docs/{internals,os,ml}/` (top-level `docs/` 65 -> 47).
  - Thanks to [@tuannx](https://github.com/tuannx) for [#51](https://github.com/alienlang/alien/pull/51), [#53](https://github.com/alienlang/alien/pull/53), [#54](https://github.com/alienlang/alien/pull/54), [#57](https://github.com/alienlang/alien/issues/57), open PRs [#52](https://github.com/alienlang/alien/pull/52), [#55](https://github.com/alienlang/alien/pull/55), [#56](https://github.com/alienlang/alien/pull/56) (plus updates to [#46](https://github.com/alienlang/alien/pull/46), [#48](https://github.com/alienlang/alien/pull/48), [#50](https://github.com/alienlang/alien/pull/50)), and issues [#58](https://github.com/alienlang/alien/issues/58)-[#65](https://github.com/alienlang/alien/issues/65); and to [anthropics/rattle](https://github.com/anthropics/rattle) for clean-room inspiration. [Full credits](changelog/2026-12-27.md#community-and-project-credits).

- **[2026-12-26](changelog/2026-12-26.md)** (711 commits):
  - Typed Alien-S gained portable 128-bit SIMD and `-O2` loop-invariant code motion. Zstandard compression now supports levels 1 through 19 with a reusable context.
  - [A100 and H100 training](changelog/2026-12-26.md#measured-performance) led in all 15 paired chunked-loss comparisons, but not in two separate single-run standard-loss comparisons. RecSys and GBDT led in 16 of 17 cases per GPU.
  - Lean proofs supplement tests. Added boundary cases for Zstandard, Deflate, Snappy, XZ/LZMA2, and bzip2.
  - Thanks to [@tuannx](https://github.com/tuannx) for [#46](https://github.com/alienlang/alien/pull/46)-[#50](https://github.com/alienlang/alien/pull/50), [#22](https://github.com/alienlang/alien/issues/22), and [#42](https://github.com/alienlang/alien/issues/42); to [@knevan](https://github.com/knevan) for [#21](https://github.com/alienlang/alien/issues/21#issuecomment-8110436986); and to [anthropics/rattle](https://github.com/anthropics/rattle). [Full credits](changelog/2026-12-26.md#community-and-project-credits).

- **[2026-12-25](changelog/2026-12-25.md)** (523 commits):
  - [Alien-H](language-guide.md) now uses `::` module paths, `snake_case` names, and fewer backticks. The CLI gained JSON diagnostics, and the new [repository template](../tools/repo-template/README.md) provides trusted Git hooks and a pinned toolchain.
  - [Core library](changelog/2026-12-25.md#measured-performance): **2.144x** geomean against the fastest eligible native rivals, with 159 of 161 workload medians ahead.
  - [AlienBrowser](browser.md): **14.3% smaller** gzipped binary AML and **1.12x faster** first visible frame than HTML on the same repeated-card page.
  - H100: **29 wins, 10 ties and six losses** against the strongest tested PyTorch CUDA Graph baseline in the synthetic fixed-KV suite. The [AlienDW GPU captures](changelog/2026-12-25.md#measured-performance) remain provisional.
  - Thanks to [@tuannx](https://github.com/tuannx) for [#22](https://github.com/alienlang/alien/issues/22) and the contributions in [#33](https://github.com/alienlang/alien/pull/33), [#34](https://github.com/alienlang/alien/pull/34), [#35](https://github.com/alienlang/alien/pull/35), [#36](https://github.com/alienlang/alien/pull/36), [#37](https://github.com/alienlang/alien/pull/37), [#38](https://github.com/alienlang/alien/pull/38), [#39](https://github.com/alienlang/alien/pull/39), and [#44](https://github.com/alienlang/alien/pull/44).
  - Thanks also to [@tuannx](https://github.com/tuannx) for the report and proposals [#40](https://github.com/alienlang/alien/issues/40), [#41](https://github.com/alienlang/alien/issues/41), [#42](https://github.com/alienlang/alien/issues/42), and [#43](https://github.com/alienlang/alien/issues/43); to [@yariv](https://github.com/yariv) for [#45](https://github.com/alienlang/alien/pull/45); and to [anthropics/rattle](https://github.com/anthropics/rattle) for inspiration. [Full credits](changelog/2026-12-25.md#community-and-project-credits).

- **[2026-12-24](changelog/2026-12-24.md)** (460 commits):
  - Rename [Alien-H](language-guide.md) files from `.al` to `.alh`. Canonical `.aln` files are unchanged.
  - [AlienBrowser](browser.md) compared binary AML with HTML on the same page:
    - The first frame appeared **1.16x faster** with binary AML.
    - Gzipped binary AML was **34.1% larger**.
  - The [core library](https://github.com/alienlang/alien/blob/69899294a744a26a7e151560e477290ff7829d75/bench/stdlib_summary.json) averaged **2.137x** the speed of the fastest eligible native rival per workload, weighting suites equally.
  - [Multicore tests](benchmarks.md#41-native-arm64--multicore-scaling) met 9 of 13 eight-worker targets on each host. With the default strict floating-point setting, [AlienDW](dw.md) now preserves results across worker counts for three parallel queries.
  - Thanks to [@tuannx](https://github.com/tuannx) for the audit ([#22](https://github.com/alienlang/alien/issues/22)) and database work:
    - Merged: [#23](https://github.com/alienlang/alien/pull/23), [#26](https://github.com/alienlang/alien/pull/26), [#27](https://github.com/alienlang/alien/pull/27), [#28](https://github.com/alienlang/alien/pull/28). Profiling follow-up: [#25](https://github.com/alienlang/alien/pull/25).
    - GPU fixes landed directly: [#29](https://github.com/alienlang/alien/pull/29), [#30](https://github.com/alienlang/alien/pull/30), [#31](https://github.com/alienlang/alien/pull/31), [#32](https://github.com/alienlang/alien/pull/32).
    - Under review at the day boundary: [#33](https://github.com/alienlang/alien/pull/33), [#34](https://github.com/alienlang/alien/pull/34), [#35](https://github.com/alienlang/alien/pull/35).
  - Thanks to [@yariv](https://github.com/yariv) for the linker report ([#15](https://github.com/alienlang/alien/issues/15)), [@Harding-Stardust](https://github.com/Harding-Stardust) for Windows reports ([#16](https://github.com/alienlang/alien/issues/16), [#17](https://github.com/alienlang/alien/issues/17)) and [@knevan](https://github.com/knevan) for the Windows actor question ([#21](https://github.com/alienlang/alien/issues/21)).
  - Thanks to [@sigalor](https://github.com/sigalor) for the Hydra proposal ([#24](https://github.com/alienlang/alien/issues/24)) and [anthropics/rattle](https://github.com/anthropics/rattle) for clean-room verification inspiration. See [all credits](changelog/2026-12-24.md#community-and-project-credits).

- **[2026-12-23](changelog/2026-12-23.md)** (431 commits):
  - Released [v0.1.0](https://github.com/alienlang/alien/releases/tag/v0.1.0) and [v0.1.1](https://github.com/alienlang/alien/releases/tag/v0.1.1) with [prebuilt toolchains](install.md) for Linux and Apple Silicon.
  - Added a [toolchain MCP server](../tools/scripts/alien-mcp.aln) from [@tuannx](https://github.com/tuannx) ([PR #13](https://github.com/alienlang/alien/pull/13)) and 71 expandable Alien-H examples.
  - Moved specialized science and engineering packages to [alienlang/alien-sci](https://github.com/alienlang/alien-sci). The smaller core benchmark set finished the day with:
    - **2.018x** geometric mean speedup over the fastest native rival per workload, weighting suites equally.
    - **34 of 34** suite averages in Alien's favor.
    - **158 of 161** workload wins, including an eight-core TSDB query against single-core rivals. On that query, Alien still trailed C on one core and in process wall time.
    - TAR, eight-core sparse matrix-vector multiplication and one Zstd workload remained Active WIP.
  - Fixed CSV round trips and signed decimal parsing with contributions from [@diopisemou](https://github.com/diopisemou) ([#10](https://github.com/alienlang/alien/pull/10), [#12](https://github.com/alienlang/alien/pull/12), [#19](https://github.com/alienlang/alien/pull/19)).
  - Added freestanding Wasm32 verification and shared Lean test runners. See the [full contributor credits](changelog/2026-12-23.md#community-and-project-credits).

- **[2026-12-22](changelog/2026-12-22.md)** (390 commits):
  - Launched **Alien-H** (now `.alh`) bidirectional Pure-Alien surface syntax, live Wasm32 Playground toggle, and first-listed 10th rendered syntax across `alien-render`, [Tutorial](tutorial.md), and [Language Guide](language-guide.md).
  - Closed [Issue #7](https://github.com/alienlang/alien/issues/7) with Wave 2 ACR overload and supervision guarantees (thanks to [@nshkrdotcom](https://github.com/nshkrdotcom)).
  - Swept C `libzstd`:
    - **9/9 `#1`** across workloads (`1.13x` geomean)
    - `76` Lean 4 proofs
  - Crossed **`810` verified perf merges** and pushed stdlib geomean higher:
    - **`2.62x`** best native
    - **`2.96x`** Rust
  - Shipped **`x86-64-alienos`/`aarch64-alienos`** hosted targets with `lib/web.aln` beating Linux on `/dev/kvm`, and accelerated Stage-0 bootstrap `~20x`.
  - Delivered **`alien-lean --typed`** (compressing `-34.3k` Lean proof LOC) and expanded formally verified anti-CVE wire codecs to **40**.
  - Reached **0 frozen PTX headers** repo-wide alongside 100%-win Pure-Alien [AlienVLM](ml/ml-vlm.md) and Whisper Large-v3 dual-arch GPU engines, plus zero-CUDA `ext/ml/moe/` and `ext/ml/dw_gpu/`.
  - Jumped [AlienBrowser](browser.md) to **`5,416/8,480` WPT CSS Reftests**.
  - Untracked `src/xa_compiler_all.aln` (`-581.8k` LOC).
  - Reorganized `10,760` files across `tests/`, `bench/`, `docs/assets/`, and canonical dotted `lib/{series,stats,num,text,doc}/`.
  - Clean-room codec and SIMD inspiration credited to [anthropics/rattle](https://github.com/anthropics/rattle).

- **[2026-12-21](changelog/2026-12-21.md)** (260 commits):
  - Shipped [Proof-Safe PGO](designs/compiler/alien-pgo-design.md) (`--pgo-profile`) and slashed compiler `.text` by `-1.05 MB`.
  - Retired over `957k` lines of CUDA and PTX headers, bringing [`ext/ml/diffusion/`](../ext/ml/diffusion/) and [`ext/ml/train/`](../ext/ml/train/) to `0` CUDA files alongside `50` retired PTX monoliths and Hopper `sm_90a` PTX 8.5.
  - Crossed `773` verified perf merges (`436/436` swings) and pushed [`bench/stdlib_summary.json`](../bench/stdlib_summary.json) (`142/143` suites):
    - **`2.51x`** best native
    - **`2.66x`** C
    - **`2.85x`** Rust (`125/125`)
    - **`4.44x`** Go (`141/141`)
  - Jumped [AlienBrowser](browser.md) by `+683` WPT CSS Reftest passes.
  - Expanded Lean-verified checked wire codecs to `16` (adopting `13` across live production boundaries).
  - Reorganized [`docs/`](README.md) into `62` canonical lowercase guides plus `docs/designs/<domain>/`.
  - Launched the 7-lesson [Beginner Tutorial](tutorial.md) with `63` rendered views and distilled [`docs/tradeoff-framework.md`](tradeoff-framework.md) into a concise developer guide.
  - Clean-room PGO and SIMD inspiration credited to [anthropics/rattle](https://github.com/anthropics/rattle).

- **[2026-12-20](changelog/2026-12-20.md)** (348 commits):
  - Dual-licensed Alien under `MIT OR Apache-2.0`.
  - Crossed the 750th perf merge (`#1096`) and completed all `143/143` stdlib suites:
    - **`2.20x`** best native
    - **`2.34x`** C `-O3`
  - Swept `4/4 #1` over C `libFLAC`.
  - Landed the Wasm32 `T0` bulk-memory diet.
  - Reclaimed `#1` cold `-O1` compile speed (`58.2 ms`, `1.37x` faster than Go).
  - Hit `13/14 #1` (`11/11` classic) on AWFY.
  - Retired hundreds of thousands of non-`.aln` LOC, bringing [`ext/ml/embed/`](../ext/ml/embed/), [`ext/ml/hopper/`](../ext/ml/hopper/), and [`ext/ml/vlm/`](../ext/ml/vlm/) to `0` `.cu/.cuh` files alongside pure-Alien `.aln -> PTX` Whisper-large-v3 ASR and [AlienDW-GPU](designs/ml/alien-dw-pure-aln-gpu-design.md).
  - Shipped the `34.6 KB` pure [Typed Alien-S](alien-s.md) `/dev/kvm` web unikernel ([`uk_web`](../bench/alien_os/uk_web/README.md)), `12` Lean-verified checked wire codecs, and the 3-tier Lean provenance ratchet.
  - Rolled out live [Tradeoff Framework](tradeoff-framework.md) Wave 2/3 governance and role-based agent playbooks ([`docs/agents/`](agents/README.md)).
  - Merged community PRs validating [OpenTelemetry](otel.md) JIT sync tokens and rejecting ambiguous CSV headers (thanks to [@diopisemou](https://github.com/diopisemou) for [#8](https://github.com/alienlang/alien/pull/8) and [#9](https://github.com/alienlang/alien/pull/9)).
  - Guaranteed ACR lifecycle `EXIT`/`DOWN` delivery under full mailboxes (thanks to [@nshkrdotcom](https://github.com/nshkrdotcom) for [#7](https://github.com/alienlang/alien/issues/7)).
  - Clean-room compiler, SIMD, and codec passes inspired by [anthropics/rattle](https://github.com/anthropics/rattle).

- **[2026-12-19](changelog/2026-12-19.md)** (318 commits):
  - Shipped per-compile Lean 4.36.0 [Translation Validation](translation-validation.md) (`--verify-compile`) and structured [`--opt-notes`](designs/compiler/alien-opt-notes-design.md) diagnostics.
  - Landed 100% pure `.aln -> PTX` Hopper `sm_90a` kernels (`-56.8k` C LOC, [Tier P1-B](designs/ml/alien-p1b-pure-aln-design.md)).
  - Delivered five dual-arch GPU engines: [AlienVLM](ml/ml-vlm.md), [AlienDiffusion](ml/ml-diffusion.md), [AlienMoE](designs/ml/alien-moe-design.md), [AlienServe-Scale](designs/ml/alien-serve-scale-design.md) TP=2, and [AlienDW-GPU](designs/ml/alien-dw-gpu-design.md).
  - Achieved cross-target x86-64/AArch64/Wasm32 SIMD parity (clean-room inspiration credited to [anthropics/rattle](https://github.com/anthropics/rattle)).
  - Pushed stdlib geomean higher:
    - **`2.10x`** best native
    - **`2.24x`** C
    - **`2.35x`** Rust
  - Reached `13/14 #1` vs Clang on AWFY.
  - Reached `33 #1 / 2 Tie / 28 Active WIP` on head-to-head [`bench/rattle`](../bench/rattle/README.md).
  - Swept [OpenTelemetry](otel.md) Waves 5-6 W3a/W5 `#1` (thanks to [@richardhp](https://github.com/richardhp) for [#5](https://github.com/alienlang/alien/issues/5)).
  - Stabilized Linux AlienFS R8 streaming mount memory checks (thanks to [@diopisemou](https://github.com/diopisemou) for [#6](https://github.com/alienlang/alien/pull/6)).

- **[2026-12-18](changelog/2026-12-18.md)** (229 commits):
  - Shipped [AlienTrain-GPU](designs/ml/alien-train-gpu-design.md) A100/H100 BF16 and Hopper FP8 training, [AlienTouch Kit](touch-kit.md), and [Dual-Body Verified Hardware Leaves](verified-hardware-leaves.md).
  - Delivered Waves 2-4 of [OpenTelemetry](otel.md) (thanks to [@richardhp](https://github.com/richardhp) for [#5](https://github.com/alienlang/alien/issues/5)).
  - Landed overlapping vector tails, alias-guarded cell promotion, and a Lean 4.36.0 x86-64 Tier-1 model (clean-room inspiration credited to [anthropics/rattle](https://github.com/anthropics/rattle)).
  - Swept `7/7` on [`bench/wasm`](../bench/wasm/README.md) vs V8 JIT.
  - Hit `12/14 #1` on AWFY:
    - `1.61x` faster than Clang
    - `1.51x` faster than GCC
  - Added Rattle permanently to Alien's official benchmarked languages ([`bench/rattle`](../bench/rattle/README.md)).

- **[2026-12-17](changelog/2026-12-17.md)** (241 commits):
  - Launched three ML serving engines: [AlienServe](ml/ml-serve.md), [AlienEmbed](ml/ml-embed.md), and [AlienFSM](ml/ml-fsm.md).
  - Shipped Wave 1 zero-cost [OpenTelemetry](designs/web/alien-otel-design.md) tracing with an 11-bit capability system (thanks to [@richardhp](https://github.com/richardhp) for [#5](https://github.com/alienlang/alien/issues/5)).
  - Added 512-bit AVX-512 EVEX ZMM loop vectorizers across `f64`, `f32`, and `i32`.
  - Landed over `160` new machine-checked Lean 4 theorems across OpenTelemetry, Zstd, AlienFSM, and Media alongside a `5/5 #1` sweep on the 7-language core suite.

- **[2026-12-16](changelog/2026-12-16.md)** (306 commits):
  - Landed full Wasm32 catchable `xa-try` and GC telemetry, sub-quadratic BigInt arithmetic, and zero-copy `c-bytes-view` FFI parameters.
  - Added pre-expanded AES/HKDF crypto contexts and pure-Alien `istft`/Conv/RoPE/SDPA ML ops (thanks to [@Reubend](https://github.com/Reubend) for [#1](https://github.com/alienlang/alien/pull/1)).
  - Eliminated Big-O cliffs across the compiler, runtime, and `150+` library modules.
  - Combined Glass v2 Wasm32 speedups and 4-wide 64-bit AVX2/EVEX vectorization to reach the 300-for-300 benchmark milestone.

- **[2026-12-15](changelog/2026-12-15.md)** (371 commits):
  - Delivered the zero-copy TC-free C-ABI crypto stack, Wave 4H 3-architecture leaf C-ABI promotion, and modular [Perf-Guard](designs/compiler/alien-perf-guard-v3-design.md) v3.0.
  - Swept `77/77` (`100%`) across the 8-runtime AWFY R26 suite.
  - Landed major ELF, AArch64, and Compose/SwiftUI binary-size diets alongside disassembly audits of the x86-64 and AArch64 MIR verifiers.

- **[2026-12-14](changelog/2026-12-14.md)** (363 commits):
  - Landed standalone Swift 6/SwiftUI and Kotlin/Jetpack Compose native codegen backends.
  - Shipped zero-allocation QUIC v1 1-RTT packet protection, whole-program reachability dead-export stripping, and `check-perf-guard`.
  - Broad compiler, runtime, media, and scientific-computing optimizations pushed AWFY, FFT, and binary-size metrics to new marks while sealing dozens of parser and codec bugs.

- **[2026-12-13](changelog/2026-12-13.md)** (315 commits):
  - Expanded Leaf C-ABI through Waves 4A-3, 4B, 4C, and 4D, adding hardware IEEE-754 rounding builtins and a bounded large-slab GC reuse pool.
  - Drove AWFY R9-R20 to `10/11 #1`:
    - `1.367x` faster than C++
    - `1.725x` faster than Rust
  - Hit `22/23 #1` on Media and swept `8/8 #1` on Embedded.
  - Landed zero-stall Blackwell FA4 backward kernels.

- **[2026-12-12](changelog/2026-12-12.md)** (476 commits):
  - Shipped the unified AIR-L Leaf C-ABI pipeline and zero-copy `export-c` `c-mut-bytes` slices.
  - Landed [AlienBrowser](browser.md) WebKit visual-parity and CSS `display:contents` upgrades.
  - Pushed AWFY R2-R8 passes to `1.202x` C++ geomean and shipped 2-CTA Blackwell FA4 kernels.
  - Completed Media Waves 20-43 (`21/23 #1` plus AArch64 NEON JPEG/VP8).

- **[2026-12-11](changelog/2026-12-11.md)** (438 commits):
  - Shipped pure-Alien TensorCore Flash-Decoding and MoE PTX kernels.
  - Landed Whole-OS Composed Proven Access V4, the AlienFS hardware Layer-1 release gate, and Cycle 3 embedded compiler passes.
  - Advanced AlienBrowser production maturity alongside broad Data Warehouse, stdlib, and SciComp benchmark sweeps.

- **[2026-12-10](changelog/2026-12-10.md)** (404 commits):
  - Landed AlienBrowser V16, Whole-OS Composed Proven Access, and AlienKey post-quantum sync.
  - Shipped AlienNet v3, Wireless v3/v4, 4x NVIDIA B300 Blackwell Ultra kernels, and direct x86-64 AVX2/FMA Audio DSP codegen.

- **[2026-12-09](changelog/2026-12-09.md)** (340 commits):
  - Launched [AlienGames](games.md) Waves 1-6, AlienBrowser V13 and V15, and Hopper `sm_90a` and pure-PTX ML engines.
  - Shipped [AlienAudio](audio-dsp.md) voice DSP and AArch64 AdvSIMD codegen, plus [AlienOS](os.md) Capstone V2.1, Unified AArch64, and `os_net` v2.
  - Matured [AlienDB Mobile](db-mobile.md), added [Mobile Media](media.md) VP8/VP8L codecs, and landed Milestone 350 binary-size diets.

- **[2026-12-08](changelog/2026-12-08.md)** (222 commits):
  - Productionized mobile, audio, OS, and web pillars alongside Wave 13 compiler passes.
  - Landed AlienLive, turnkey auth and admin views, AlienFS CoW log, and AlienOS HW-HAL, boot, and desktop proven roots.
  - Delivered AlienDB Mobile and ML Mobile foundations, Mobile Media pipelines, and real-weight Llama-3.1-8B proofs.

- **[2026-12-07](changelog/2026-12-07.md)** (482 commits):
  - Flattened experimental packages into [`lib/`](../lib/) and delivered [AlienTouch](touch.md) live hot-reload and 120 Hz physics.
  - Shipped AlienBrowser V6 through Wave 3, AlienOS unified SMP, and AlienFS Proven Access.
  - Landed multi-node A100 Llama-3 70B ML pillars, 256-bit AVX2 vectorization, and a six-round security sweep.

- **[2026-12-06](changelog/2026-12-06.md)** (391 commits):
  - Landed AlienOS Ring-3 ELF64 and SMP KVM microkernels alongside AlienBrowser V3 and V4.
  - Completed the AlienQL-only pivot for AlienDB and [AlienDW](dw.md) and shipped universal [AlienMVC](mvc.md).
  - Delivered Wave-T14 through Wave-T18 language features plus pure scientific and cryptography suites.

- **[2026-12-05](changelog/2026-12-05.md)** (327 commits):
  - Unified around the 6-pillar Alien Stack (`7d1ae4efb3`), shipping [AlienDB](db.md), [AlienDW](dw.md), and [AlienWeb](web.md).
  - Shipped cross-platform AlienPic mobile/Wasm apps and opt-in DWARF 4 debug info (`-g`).
  - Added over twenty zero-dependency experimental `lib/` codecs and Wave R0-R5 structural sharding.

- **[2026-12-04](changelog/2026-12-04.md)** (171 commits):
  - Expanded into a multi-target toolchain covering Linux ELF64, C-ABI `!ffi`, Apple Silicon Mach-O, Win64, and `wasm32`.
  - Landed Wave-T9A and Wave-T9B static types (closed unions, typed actors, effect-parameterized data, and length-indexed vectors).
  - Shipped a full [ACR](acr.md) network protocol stack and extended [Alien-ML](ml.md) through M8 verification, M9 inference/RLVR, and CPU/GPU [RecSys](ml/ml-recsys.md).

- **[2026-12-03](changelog/2026-12-03.md)** (102 commits):
  - Retired the legacy x86-64 compiler and runtime (`-81,084` LOC net) to become a pure portable AIR toolchain (`acbeb6e75c`).
  - Graduated the Alien Concurrency Runtime ([ACR](acr.md)) to `--acr` and landed Wave-T7 static types across all 14 tools.
  - Delivered [Alien-ML](ml.md) Milestones M0-M7.

- **[2026-12-02](changelog/2026-12-02.md)** (65 commits):
  - Published Alien's initial public repository snapshot (`9e1daddf40`) with overhauled docs and benchmark SVGs.
  - Landed the first wave of compiler, stdlib, rendering, and portable AIR runtime improvements across x86-64 and AArch64.
  - Ported `lib/{result,result_io,macros}.aln` to Wave 2 polymorphism and shipped nestable `xa-try` alongside the Typed [Alien-S](alien-s.md) prototype.
