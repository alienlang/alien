# AlienOS Extracted-Code Refinement & Weak-Memory SMP Proofs (`bench/verify/os/extract/`)

Machine-checked **Init-only Lean 4.36.0** proofs that close two gaps left by the hand-written model in [AlienOS Layer-0 Formal Verification](ALIEN-OS-FORMAL.md): the gap between the abstract model and the Typed Alien-S kernel leaves that actually run, and the gap between a sequential model and multi-core weak memory.

- **Zero hand-translation**: [`tools/os_lean_extract.aln`](../tools/os_lean_extract.aln) reads [`tests/alien_s_os_selftest.aln`](../tests/alien_s_os_selftest.aln) directly and emits [`ExtractedS1.lean`](../bench/verify/os/extract/ExtractedS1.lean). `--check` fails closed on one byte of drift.
- **Zero `sorry`, zero `native_decide` / `bv_decide`, zero custom axioms**: every public theorem (178 in the two proof files) is audited 1-to-1 with `#print axioms` (only `propext`, `Quot.sound`, `Classical.choice`).
- **Model fidelity is tested, not assumed**: inside the Lean kernel, the extracted model replays the native self-test vectors. `os_kernel_e2e` and `os_hardening_e2e` both return `42`, and every frame and slot reject probe returns `0`, just as the x86-64 and AArch64 ELFs do.

## Files

| File | Role |
|---|---|
| [`ExtractedS1.lean`](../bench/verify/os/extract/ExtractedS1.lean) | Generated: Typed Alien-S semantics prelude + all 22 leaves (kernel module + hardening probes) |
| [`S1RefinementProofs.lean`](../bench/verify/os/extract/S1RefinementProofs.lean) | Bit-level refinement of the extracted leaves + `AlienOSModel` correspondence |
| [`ConcurrentSmpProofs.lean`](../bench/verify/os/extract/ConcurrentSmpProofs.lean) | x86-64 TSO and ARMv8 release/acquire models, SPSC ring and TLB shootdown proofs |

## The Extractor (`tools/os_lean_extract.aln`)

The pure core (no effect tags) parses the quoted module returned by `xa-os-s-kernel-mod-src`, then appends the `probe` leaves of `xa-os-s-emit-hardening-probe`, the same module the native hardening ELF compiles. It recomputes each `struct-layout` with the expander's natural or `:packed` alignment rules and translates every `def` into a shallow Lean 4 embedding:

- `i64` is `BitVec 64`: `+ - *` wrap, `shl`/`shr`/`sar` mask the count to `0..63`, comparisons are signed (`BitVec.slt`) or unsigned (`BitVec.ult`), and `ctz`/`clz`/`popcnt`/`bswap64`/`umulh`/`mulh` are exact.
- Slices carry their signed `i64` length word. `load-u*`, `at`, `put*!` and `field-get`/`field-put!` are little-endian byte accesses. Each checks `0 <= i` and `i + span <= len`. A field access checks the base against `offset + width` before adding the offset, so a negative base traps. Sub-64-bit stores also check `0 <= v < 2^(8w)`. A failed check returns `none`, the `bounds` trap.
- Mutable slices are threaded through every store and `call-leaf`. A `while` loop becomes a structurally recursive helper over a `2^64`-iteration budget that returns `Flow.ret` (early `return`) or `Flow.next` (loop exit).
- Unsupported forms fail closed: MMIO, fences, a slice passed twice to one `call-leaf` with a mutable use, a mutating `call-leaf` under a short-circuit operand, and a body that can fall off its end.

```sh
build/alien-run --lib-dir lib tools/os_lean_extract.aln            # regenerate ExtractedS1.lean
build/alien-run --lib-dir lib tools/os_lean_extract.aln --check    # fail on any drift
```

## Refinement Theorems (`S1RefinementProofs.lean`)

- **`extracted_pte_roundtrip`**: `pte_phys (pte_encode p f nx)` is exactly `p &&& 0x000FFFFFFFFFF000`, a 52-bit, 4 KiB aligned address. The 12 flag bits and bit-63 NX round-trip. `pte_check` returns `1` iff present+writable and, for an execute check, NX is clear (`extracted_pte_check_spec` covers every PTE word).
- **`extracted_cap_derive_monotonic`**: a successful `cap_derive` on the 32-byte CapSlot byte table reads a parent with nonzero flags, the `GRANT` right (32), a positive epoch, and an epoch equal to the object's current one. The child keeps `obj_id` and `obj_epoch`, gets exactly `parent &&& mask`, and satisfies `(child &&& ~~~parent) = 0`. No byte outside the destination slot changes.
- **`extracted_obj_revoke_invalidates_and_no_aba`**: `obj_revoke_all` either increments a positive epoch by exactly one with no signed wrap, or retires the object at `-1`. Every capability that `cap_check` accepted for that object now returns `0`. Capabilities to other objects, and every other object's epoch, are unchanged.
- **`extracted_cap_check_rejects_forged_epochs`**: a capability epoch `<= 0` (including the forged `0` and `-1` of the hardening probe) never validates, for any slot, rights mask or object table.
- **`extracted_phys_alloc_free_conservation`**: `phys_alloc_frame` either returns `-1` with every whole-word frame allocated, or returns the lowest free frame and sets only its bit, increasing the allocated count by exactly one. `phys_free_frame` either rejects without mutation or clears only the named bit. Freeing an allocated frame decreases the count by exactly one. A double free leaves the bitmap byte-for-byte unchanged.
- **`extracted_ipc_ring_fifo_and_bounds`**: on a well-formed ring (`2^p` slots, `p < 32`, every slot inside the slice), `ipc_ring_push` succeeds whenever the ring is not full and the queue becomes `q ++ [desc]`. `ipc_ring_pop` returns the oldest frame id and leaves the tail of the queue. 32-bit modular occupancy changes by exactly one. Full, empty and corrupted rings are rejected without mutation.
- **Correspondence** (`corr_*`): the PTE mask, `pte_phys`, the `GRANT` bit, `ctz`, and the bitmap word updates equal their `AlienOSModel` counterparts. `corr_ring_to_list` shows the byte-level queue is the model's `ring_to_list` of the abstracted `SpscRing`.

## Weak-Memory SMP Theorems (`ConcurrentSmpProofs.lean`)

Two explicit memory models over the same protocol state spaces:

- **x86-64 TSO**: coherent memory and one FIFO store buffer per core. Buffers drain asynchronously and forward to their own core's loads. `mfence` (`fence-seq`) and locked RMWs wait for an empty buffer.
- **ARMv8 release/acquire**: a promise-free view machine with append-only per-location message histories and thread views `cur`/`acq`/`rel`. It models plain and `ldar`/`load-acq` loads, plain and `stlr`/`store-rel` stores, `dmb oshld` (`fence-acq`), and `dmb osh`/`dsb sy` (`fence-seq`). Every location in both protocols has a single writer, so append-only coherence is exact.

Headline results, over every interleaving, every stale but coherent read, and every store-buffer delay:

- **`arm_spsc_ring_linearizable`, `tso_spsc_ring_linearizable`**: the producer writes the descriptor words and then `store-rel tail`. The consumer does `load-acq tail`, reads the words, and then `store-rel head`. The consumer delivers exactly the published stream in FIFO order with both words from the same descriptor (zero torn reads). The producer writes a slot only after the descriptor `N` positions earlier has been consumed (zero overwrite of unread slots).
- **`arm_tlb_shootdown_safe`, `tso_tlb_shootdown_safe`**: this is the [`tlb_shoot`/`tlb_wait`/`tlb_ack`](../examples/alien_os/smp_net_x64/net_emit.aln) protocol for any number `n` of remote APs. The BSP clears the PTE, bumps the epoch, and publishes `addr`, then `seq` behind a release fence. Each AP acquires `seq`, reads `addr`, runs `INVLPG`, fences, and acknowledges. Once the BSP has seen every acknowledgement, no AP caches the old translation, and every page walk any AP can still perform reads the cleared PTE.
- **`tlb_no_release_fence_unsafe`, `tlb_no_acquire_fence_unsafe`**: concrete ARMv8 executions for `n = 1`. Removing either fence lets the AP refill its TLB from the stale PTE after it acknowledges, so the BSP finishes while the stale entry is live. On TSO the release ordering is free (FIFO buffer), which the TSO proof uses.
- **Non-vacuity** (`arm_spsc_delivery_witness`, `tso_spsc_delivery_witness`, `arm_tlb_fenced_done_witness`, `tso_tlb_done_witness`): concrete executions of the fenced protocols deliver a descriptor and complete a shootdown, so none of the safety theorems holds vacuously.

## Findings

- **2^32-slot ring boundary** (`ipc_ring_2pow32_mask_wraps_witness`): the occupancy is computed modulo `2^32`, so with `mask = 2^32 - 1` a ring holding `2^32 - 1` entries accepts another push and then reads as empty. The FIFO theorem therefore requires `p < 32`.
- **Double free is silent**: `phys_free_frame` returns `0` for an already-free frame. It never corrupts the bitmap (the proven no-op), but it does not report the error.
- **Frame index width**: `phys_alloc_frame` returns `idx * 64 + bit` as an `i64`, which is exact for bitmaps below `2^60` bytes. The theorem states the result as `BitVec.ofNat 64 f`.

## Model Scope & Trust Boundaries

- Distinct slice parameters are modelled as disjoint memories. Callers must pass non-aliasing buffers, which the native self-test does.
- The ARMv8 model has no promises (load buffering). In both protocols, every cross-core plain access is ordered by an acquire load, a release store or a fence that forbids that reordering on ARMv8.
- Page-table walks are coherent loads, bounded on ARMv8 by the walking core's view after its invalidation sequence and reading coherent memory on x86-64. The IPI is abstracted as AP polling. One shootdown round is modelled. The example's increasing sequence numbers repeat the same argument per round.
- Lowering from Typed Alien-S to machine code is covered separately by the AIR verifier, the IR verifier and the native execution tests.

## Running the Gate

```sh
make verify-os-extract                                                    # fails closed without lean
build/alien-run --lib-dir lib tests/run_os_extract_lean_test.aln          # prints [SKIP] without lean
build/alien-run --lib-dir lib tests/run_os_extract_lean_test.aln --require-lean
```

[`tests/run_os_extract_lean_test.aln`](../tests/run_os_extract_lean_test.aln) runs these checks in order:

1. The extractor drift check, plus a one-byte mutation that must be rejected.
2. A scanner self-test against smuggling attacks.
3. The canonical `run_verify.aln --scan-lean-file` scanner on every module.
4. A static anti-cheating audit: `sorry`, `sorryAx`, `axiom`, `admit`, `native_decide`, `bv_decide`, `unsafe`, `implemented_by` and other escape hatches, `!`-interpolation, imports, Unicode dashes, and the 19 required headline theorems.
5. `lean -DwarningAsError=true` on all three modules, with `AlienOSModel.lean` built read-only as a dependency.
6. The 1-to-1 `#print axioms` audit.
