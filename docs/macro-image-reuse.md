# Checked macro image reuse

## Scope

A macro expansion wave still contains the same helper definitions, compiled macros and walker. The native host
wraps that immutable source in a descriptor authenticated by the private scratch-capability closure
(`#(caps src cache7)`). Stage-0 keeps the original source list. Each descriptor owns a cache; there is no global
or cross-import cache.

The adapter reuses checked machine IR and pristine linked bytes, not a live sandbox. The runtime still allocates
and installs a fresh JIT mapping, initializes fresh globals and quotes, resets the sandbox heap and limits, and
uses the original execution, result evacuation and cleanup path for every attempt.

Cache propagation is strictly pure-functional and zero-mutation:

- The runtime NEVER writes into caller `forms` or any caller-owned object.
- When `xa-jit-compile-sandbox` returns a closure-tagged 3-element sidecar `#(caps pkg cache7)` where `caps` is a
  closure pointer matching slot 0 and `cache7` is a 7-slot vector, `rt_w2s_sb_unwrap_pkg` performs a read-only unwrap.
- Only AFTER `rt_w2s_install_jit` succeeds (`init_fn != 0`) does `rt_w2s_sb_runner` store `cache7` into the private
  runtime-allocated request vector `req[4]`, and `rt_w2s_sb_common` returns it in slot 5 of a fresh 6-element stats
  vector (`#(tag payload steps mem ns cache7)`). Failed compilation or rejected packages return the unchanged
  5-element stats vector and publish nothing.
- `xa-umac-exec-batches` threads the returned `cache7` functionally into a fresh descriptor across 512-form
  batches, flat retries, and OOM batch splits via `xa-umac-bundle-advance`.
- Inside the compiler, `xa-umac-jit-sandbox` validates `(xa-macro-scratch-caps-p caps)` and
  `(xa-macro-scratch-caps-p (at forms 0))` by exact pointer identity with the compiler-private
  `xa-macro-scratch-sentinel` closure. On a same-address hit it returns the plain cached package directly.
- Ordinary callers and standalone user programs defining custom `xa-jit-compile-sandbox` (or even
  `xa-jit-compile-sandbox-image`) hooks see their input vectors completely untouched and receive the exact ordinary
  5-element loader error on invalid packages.

A cache hit requires the same architecture, host-symbol bindings and typechecking flags. No capabilities are added
to the sandbox. Non-cached JIT links skip all streamability scans and host-binding merges.

## Work of a cold image

A cold image costs a JIT compile of the whole wave, often more than the expansion itself. Two rules bound it:

- `xa-umac-live-hmod` drops every function that the walker, the compiled macros, the module data and the hook roots cannot
  reach. A macro helper that reads one struct field brings in all accessors and updaters of the struct, and most of them
  are never called. The whole unit is type checked and lowered first, so a faulty unused helper reports the same error.
  Verification, register allocation and code generation then see only code that can run, so an unused helper no longer
  fails on a code generation limit such as the frame size. x86-64 and AArch64 share it.
- With more than 64 ready macros, `xa-umac-chunk-disps` orders the dispatch clauses by name length and tests the length
  before each 64-clause chunk. The walker asks for every list head whether it names a macro, and most heads are short
  names such as `let`, so they skip all string comparisons. Names of one length keep their order, so the first match wins
  as before.

[`o2_compile_time_parity_test.aln`](../tests/compiler/perf/o2_compile_time_parity_test.aln), part of
`make test-umac-batch-image` and the native runner, compares the emitted bytes with the host expansion at `-O1`, `-O2` and
`-Os` and bounds both costs by allocation counts. Expansion results and gensym IDs do not depend on either rule.

## In-process compilation

The runtime refuses every sandbox call inside another sandbox or inside `xa-try`, including the host probe that decides
whether a wave is sealed. The in-process compiler (`xa-umac-run-pass-try-mpm`: JIT, daemon and module cache builds)
therefore guards only host-side work with `xa-try`. `xa-umac-bundle-forms` assembles the source there without touching
the sandbox. `xa-umac-cache-bundle` and `xa-umac-exec-batches` run after the guard returns. A program that wraps the
whole compile, or its own `xa-jit-sandbox` call, in `xa-try` still gets the refusal.

## Relocation

On x86-64, the scratch compiler keeps external references deferred during streaming assembly when a cache package is
requested. A later mapping can replay the prepared code, rebase unit-local label addresses and relative fixup sites,
merge the unchanged absolute host addresses, and regenerate data and exports. Every referenced external must retain
its original near/far classification; otherwise the original normalized-IR linker is used. Images containing absolute
label quads in code or unsupported chunk representations also retain that fallback. AArch64 reuses checked machine IR
and uses its original linker at a changed mapping. No address-stability assumption is made.

## Model and verification

`bench/verify/alien_macro_proofs.lean` is a design model, not an extraction of this runtime adapter. Its batch
isolation, adaptive OOM splitting, determinism, fuel and hygiene statements still describe the unchanged walker
and scheduler. `xa-umac-run-batch`, `xa-umac-fast-exec-wave` and `xa-umac-run-pass-core-gm-ords` are unchanged;
`xa-umac-build-bundle`, `xa-umac-bundle-forms` and `xa-umac-exec-batches` update their production pins in `bench/verify/core_diff/core_diff_pins.sexp`
(with `xa-umac-cache-bundle` and `xa-umac-bundle-advance` listed in `bench/verify/core_diff_pins.aln`). This change
does not claim that the model proves machine-code relocation or the host cache channel.

`make test-umac-batch-image`, also wired directly into the Make-free native runner `tools/xa_run_tests.aln` via
`tests/compiler/run_umac_batch_image_test.aln`, tests 520 and 1100 macro-bearing definitions against the ordinary
sandbox executor, exact emitted ELF chunks, gensym IDs and fuel accounting. It asserts one full JIT build per wave,
proves original bundle descriptors are never mutated, compares relocated image bytes and exports with ordinary
assembly across both stable and changed near/far layouts on x86-64 (cleanly skipping that x64-only subcheck on
AArch64 hosts), and checks warm-image fuel exhaustion, OOM, recovery, capability denial and forged descriptors
(including forged closure tokens). It also runs a sandbox wave through the in-process pass, checks that a caller's own
`xa-try` around it is refused without affecting the next wave, and checks that `nth` past the end of a list expands on
the host exactly as in the sandbox. `tests/regress/mac/hygiene_and_splicing/mac_sandbox_wave_in_process_ok.aln` covers
the same path end to end.

`tests/regress/audit_optimizer_and_runtime/sandbox_and_limits/audit_r13_w2sb_user_hook_immut.aln` verifies that a standalone user program
defining custom `xa-jit-compile-sandbox` and `xa-jit-compile-sandbox-image` hooks returning 2-element or
closure-tagged 3-element sidecar vectors leaves both quoted and closure-tagged caller forms vectors (and shared inner
references) completely untouched and produces the ordinary 5-element loader error across `-O1`, `-O2`, `-Os`, `gc64k`
and AArch64.
