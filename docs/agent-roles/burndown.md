# Migration to Pure Alien

Apply the [root rules](../../AGENTS.md) everywhere. The goal is **only bootstrap C** (`tools/bootstrap/stage0_vm.c`) outside external baselines and unavoidable platform boundaries. A file's current language is not evidence that it must stay that way.

## Port the Logic, Then Shrink the Boundary

- Write all convertible code in compiled `.aln`: runtime, tools, scripts, tests, examples, harnesses, ML infrastructure, GPU kernels and generators. Use executable [scripts](../../lib/SCRIPTING.md) with `#!/usr/bin/env alien-run`, `(def xa-cli-main () ...)` and opt-in `lib/{str,sjson,cli,sh,bench,testkit}`. Extend opt-in libraries, not the embedded stdlib or runtime.
- Before keeping any C or header, try freestanding zero-GC [Typed Alien-S](../alien-s.md). Identify the exact missing compiler or ABI capability, [close the gap](compiler.md), prove parity and retire the shim. Apply this to assembly, runtime, drivers, kernels, mobile, audio and ML. Keep the language guide, root instructions, [skill](../../skills/alien/SKILL.md) and maintainer-owned README current as gaps close.
- For [GPU work](../agents/ml-gpu.md), improve the native `.aln -> GPU` backend (PTX, Metal or Vulkan) instead of adding `.cu`, `.cuh` or PTX `.h` dumps. Reuse shared generators. Compare outputs and performance on real devices.
- Preserve only the four root exceptions. Thin boundaries include cold bootstrap, `tools/scripts/setup-deps.sh`, `install.sh`, `install.ps1`, `packaging/npm/cli/bin/alien.js`, `Makefile`, `tests/node_auth_check.sh`, native iOS/Android shells, DOM/Canvas glue, driver FFI under 1,500 lines and ticketed temporary ISA fallbacks with a retirement plan. No application logic in glue.
- No net convertible non-`.aln` growth in lines or bytes. `make check-perf-guard-quick` enforces literal `+0` for `size.{tools,tests,examples}_non_aln.loc`. The one-line numerical allowance for `size.ext_ml_{h,cu,c}.loc` is not permission to grow. Ratchet `size.ext_ml.tu_bytes` and `size.ext_{touch,db_mobile,ml_mobile,other}.loc` down too. `size.tests.loc` growth from pure tests is `INFO` only.

## Review Tier of a Burn-Down Batch

- A commit takes the highest tier of all its paths. A batch that touches only files on the Tier 1 burn-down list needs one review from another family. One unlisted `ext/`, `tests/`, `lib/` or `tools/` file raises it to two reviews, and one Tier 3 path to three. The [review protocol](../agents/review.md) has all tiers.
- **Tier 1 burn-down list:** [`tools/scripts/pre_push/tier1_burndown_allowlist.txt`](../../tools/scripts/pre_push/tier1_burndown_allowlist.txt) is the only list of the leaf files that one review can land, by exact path. It is Tier 3 itself and is read from `--trusted-ref`, so a new wave first lands one Tier 3 commit that adds its paths. The [review protocol](../agents/review.md) has the rules.
- **Tier 3 paths outside `lib/` and `src/` (any letter case):** `tests/crypto*`, `tests/security*`, `tests/ci/` and every `ext/` path that contains `crypt` or `security`.

## Reuse Before Rewriting

- Use [verified codecs](../agents/verification.md) across all `lib/**/*_checked.aln`, including new ones. Prefer reusable `-into` buffers at untrusted boundaries and [shared emitters](../../lib/codec_emit.aln). For new critical codecs, require extracted proofs of exact errors and round trips plus production mutation tests.
- Use [SwissTable](../../lib/swiss_map.aln) SIMD16 control masks (`u8-vec-eq16-mask`, `u8-vec-msb16-mask`), [correctly rounded f32 math](../../lib/f32_math.aln) and inline `f64->f32-bits` and `f32-bits->f64`. Gate hot paths against optimizer fallback.
- Use `map-get-or`, `get-or`, `vec-get-or`, `pvec-get-or`, `list-head-or` or `try-parse-lisp`. Use `with-arena`, `slice`, `bytes-*`, `string-eq-at`, `string-find`, `par-let`, `pmap-vec` and `pfold`. Avoid composite struct, ADT, `pvec` and multiple-value return guards on tail `funcall` or `apply`. Scalar and built-in collection guards keep constant stack via `rt_tail_guard`.

## Migrate Derived Files Safely

- Merge handwritten readers, shard text outside generated markers and `docs/rendered/README.md` normally. For generated content use `git config merge.alien-derived.side ours`, not `git merge -X ours`, to choose ours. Regenerate even if the kept bytes look current.
- Track rendered views only for curated examples and tutorials. Use `build/alien-render` or `render-src.aln --all --out-dir /tmp/...` elsewhere. Resolve old modify/delete conflicts by removing `src/xa_compiler_all.aln` with `git rm` and running `make assemble`. Likewise remove retired `docs/rendered/*/{src,tools,lib}` trees and run `make render-src`.

## Couple Proofs and Reduce Repetition

- Read [proof authoring](../agents/proof-authoring.md) first. Migrate duplicated models to typed `alien-lean` extraction from live `.aln` or Typed Alien-S. Tag a proof `-- @alien-proof: proof-of-extracted` only when `run_verify.aln --provenance-check` accepts it and `--statement-links <file>` passes. The source must ship: use `proof-of-unshipped` for benchmarks, tests, fixtures, examples, reference models and mirrors. A file that mixes bound and unbound claims is `design-model-only` and says why in its header. Neither catches regressions in shipped code. Add no new abstract models, and make helper lemmas `private`. Check freshness, provenance and per-claim semantic mutants. A header alone proves nothing. Require Init-only Lean 4, audited `#print axioms` for every public theorem and no skipped proofs. Prefer exhaustive pure tests over redundant proofs.
- Share harnesses and table-driven fixtures. Generate large cases with private `defmacro`s. Prefer shallow-compact benchmark JSON, `AlienTypedPrelude`, `AlienSimp` and `decide`. Keep design docs about architecture, not review transcripts. `tools/scripts/loc_hygiene.aln` and `[LOC-ADVISORY]` are strictly non-blocking (exit 0), unlike hard caps.
- Add no new niche scientific domains here. Maintain existing modules without niche tuning. Route niche science and engineering packages, tests and benchmarks to [alienlang/alien-sci](https://github.com/alienlang/alien-sci). Preserve history, independent builds and CI before removing migrated code. Keep shared linear algebra, FFT, autodiff, sparse, rational and statistics primitives in core.
