# Documentation, Visual Assets & Hygiene Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants and [`docs/WRITING-STYLE-GUIDE.md`](../WRITING-STYLE-GUIDE.md) for voice and layout standards, then follow this playbook for any documentation, `README.md`, changelog, SVG chart, or showcase GIF change.

## 1. Documentation Routing Map

Keep `README.md` concise and human-friendly (highlights, verified runnable examples, quickstart, headline benchmarks, doc map, repo layout; never dump raw compiler specs, opcode lists, TLS offsets, edge-case walls, or bug lists onto `README.md`). Route detailed content to its owning destination:

- Language rules, syntax, macro/reader/numeric/tail-call/`map-keys` semantics -> [`docs/language-guide.md`](../language-guide.md)
- Builtin signatures, collections, SIMD vectors, syscalls, `lib/macros.aln` -> [`docs/api-reference.md`](../api-reference.md)
- CLI options, runtime binary flags, daemon/XAO/deps/formatting/rendering -> [`docs/cli-and-tooling.md`](../cli-and-tooling.md)
- Contracts, Lean 4 / `alien-verify` model fidelity, E-graph optimizer, capabilities, sandboxes, TCP auth -> [`docs/verification-and-security.md`](../verification-and-security.md)
- Compiler modules and passes, GC/symtab, runtime authoring (Alien-S v2, Typed Alien-S), Known Issues -> [`docs/internals.md`](../internals.md)
- Benchmark charts, auto-updated 7-language, 6-language concurrency, Alien-ML & Lean 4 scorecards -> [`docs/benchmarks.md`](../benchmarks.md)
- AIR IR specification, GC/ABI contracts & x86-64/AArch64 backend kits -> [`docs/AIR.md`](../AIR.md)
- Typed Alien-S portable runtime leaf dialect -> [`docs/ALIEN-S.md`](../ALIEN-S.md)
- Opt-in ACR green-actor runtime internals -> [`docs/ACR.md`](../ACR.md)
- Concurrency usage guide (fork-join, OS-thread actors, `--acr`) -> [`docs/concurrency-guide.md`](../concurrency-guide.md)
- Human-facing overview of multi-agent workflow, review gates, automated audits, and status -> [`docs/HOW-ALIEN-IS-BUILT.md`](../HOW-ALIEN-IS-BUILT.md)
- Daily engineering changelogs since initial public release -> [`docs/CHANGELOG.md`](../CHANGELOG.md) and `docs/changelog/YYYY-MM-DD.md`

## 2. `README.md` Single-Owner, Style & Same-Commit Sync Rules

- **Keep [`docs/WRITING-STYLE-GUIDE.md`](../WRITING-STYLE-GUIDE.md) Current:** Whenever the project maintainer adopts a new documentation, tone, formatting, or visual-layout preference, update `docs/WRITING-STYLE-GUIDE.md` in the same commit.
- **`README.md` Single-Owner & Anti-Bloat:** Route all human-written `README.md` updates through the documentation maintainer (excluding mechanical `update-bench-docs` `<!-- BENCH:* -->` refreshes). Cap every new feature or suite at 1 concise bullet using high-level summary ranges with links out to `docs/benchmarks.md` or pillar guides, trim older verbose bullets as highlights land, and never create dedicated single-rival sections or chart walls.
- **Developer-First Guides & Cross-Links:** Lead every top-level pillar guide (`docs/*-GUIDE.md`) with headline benchmarks and Light/Dark SVGs near the top; move low-level wire formats, VM opcodes, ABI tables, and exhaustive proof checklists to `docs/<PILLAR>-INTERNALS.md` with bidirectional links. Cross-link the first meaningful mention of subsystems, modules, source files, proofs, and benchmark JSONs per page without link clutter.
- **Timeless, Concrete & Scannable Prose:** Never mention Wave/Phase/Cycle/Round labels, commit hashes, or sprint dates in `README.md` or user guides (`[README-TIMELESS]`, `[GUIDE-TIMELESS]`). Lead with concrete speed, throughput, latency, memory, or binary-size comparisons rather than win-rate ratios, and break dense multi-metric paragraphs into short 1-metric sub-bullets.
- **Live Verification & Same-Commit Mechanical Sync (`make sync-doc-links` / `sync-doc-links --check`):**
  - Test every new or modified `.aln` example **and CLI flag** against live `build/alien*` binaries (never copy stale counts or guess argument order).
  - Run `make sync-doc-links` whenever refactors shift line numbers (`#L<line>` deep links), and pass `./tools/scripts/sync-doc-links.aln --check` before pushing.
  - Index every new `docs/*.md` (outside `docs/rendered/`) in [`docs/README.md`](../README.md) (`[ORPHAN-DOC]`; major guides also in `README.md`) with zero malformed link tails (`[GARBLED-LINK]`) and zero near-consecutive duplicate long lines (`[DUP-LINE]`).
  - Keep volatile counts in their authoritative owner and sync `[COMPILER-MOD-COUNT]`, `[SUBSYS-MOD-COUNT]`, `[TOOL-COUNT]` (across `README.md`, `AGENTS.md`, `docs/README.md`, `docs/cli-and-tooling.md`, `docs/internals.md`, `docs/language-intro.md`, `docs/benchmarks.md`), `[LEAN-INVENTORY]` (always distinguishing **public (non-private)** vs **total** theorems), `[VERIFY-TARGET-DOC]`, `[TEST-TARGET-DOC]`, `[X64-OPCODE-MAX]`, `[BENCH-MARKER]`, `[BENCH-OUTPUT-COUNT]`, `[BROWSER-BENCH-SYNC]`, and renamed-subsystem paths (`[LAYOUT-DIR-DOC]`, `[RENDERED-LANG-DOC]`, `[STALE-PATH]`) in the same commit.
  - Remove stale negation/placeholder notes ("not yet supported / deferred / planned"), resolved Known Issues in `docs/internals.md`, and completed campaign/design plan statuses (`docs/REFACTORING-PLAN.md`, `docs/*-DESIGN.md`) in the same commit a feature lands. Update `docs/cli-and-tooling.md` and `docs/verification-and-security.md` together whenever `Makefile` `verify:` prerequisites change, and sync `docs/benchmarks.md`, `docs/concurrency-guide.md`, `docs/ACR.md`, owning `docs/*-GUIDE.md`, `bench/*/README.md`, and both `README.md` top-pillar highlights and section body/doc-map whenever benchmark prose changes.

## 3. Responsive, Mobile-Friendly Visual Assets (SVGs & GIFs)

- **No Stacked Text-Box, Architecture, or Scorecard SVGs:** Reserve SVGs strictly for **banners/lockups/icons** and **numeric data charts**. Render stacked boxes, architecture diagrams, and scorecards as selectable HTML/Markdown (`<blockquote>`/`<details>` + nested bullets).
- **Light/Dark & Mobile/Desktop Compatibility:** Every SVG (and raster/GIF visual where applicable) must render cleanly on both GitHub Mobile (`358px-390px`) and Desktop (`~840px-890px`) in Light and Dark themes using GitHub `<picture>` blocks (`prefers-color-scheme: dark` / `light`). Never rely on GitHub-stripped HTML/CSS (`<style>`, `style="..."`, `class="..."`, `<img srcset/sizes>`) or compound `(prefers-color-scheme: ...) and (max-width: ...)` media queries that break GitHub's manual theme switcher.
- **Reflowing Inline Panel Layout & Pixel Floor:** Emit individual self-contained panel SVGs (`width="390"` for 2-col desktop -> 1-col mobile benchmark charts; `width="168"` with `<br>` row breaks for 4x2 -> 2x4 icon tiles; `<= 560px` viewBox with `>= 19.5px` subtitles for banners/lockups) wrapped in `<p align="center">`. Author text to meet the iPhone 13 rendered-pixel targets (`effective_px = font_size * min(1, 358 / viewBox_width)` targeting `>= 12.0px` for badges/captions, `>= 13.0px` for bar labels/body, `>= 15.0px` for headings; `tools/scripts/bench_docs_xml.aln` mechanically enforces the `11.5px` minimum floor on qualifying SVGs). Prefer compact `386px` panel viewBoxes (`>= 13px` badges, `14.5px` labels, `16.5px` titles), wrap long subtitles onto 2 lines, and verify zero text/box overflows under wider fallback fonts. Implement generated-SVG changes in `tools/scripts/update-bench-docs.aln` and chart generators, never by hand-editing generated SVGs.
- **Interactive Showcase GIFs:** Follow [`docs/agents/mobile-embedded.md`](mobile-embedded.md) and [`docs/WRITING-STYLE-GUIDE.md`](../WRITING-STYLE-GUIDE.md) for live-captured pure-Alien GIF generators (`lib/gif_encode.aln` + `lib/png.aln`), fail-closed `--check` gates, keyframe inspection, and placement in both `README.md` (icon row + pillar section) and the owning guide.
