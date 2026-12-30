# Alien Codebase Weight, Growth Velocity, and Low-Value LOC Audit

Point-in-time read-only codebase weight, growth velocity, and signal-density audit of
`github.com/alienlang/alien` at baseline commit `1164f8835fec3a1610c45127e697a02b39d5019f` (2026-12-23 UTC).
Subsequent follow-through commits on `main` already implemented several top recommendations from this audit,
including untracking `src/xa_compiler_all.aln` (`3e8415ef`), compacting `bench/**/*.json` (`dc07350d`),
adding `tools/scripts/loc_hygiene.aln` (`0cadca3b`), and extracting niche scientific packages to
`alienlang/alien-sci` (`841490b5`).

## 1. Executive Summary

The Alien repository currently totals 8,192,763 text LOC (521.3 MB of text plus 46.2 MB of binary assets) across 20,490 text files (21,048 total files). Five structural conclusions stand out immediately:

1. Raw LOC overstates hand-written code by roughly 1.05 million LOC (12.8 percent). Checked-in build artifacts, pretty-printed benchmark JSON dumps, mechanically extracted Lean mirrors, curated rendered examples, and external conformance test vectors account for 1,047,067 LOC. The single largest artifact is src/xa_compiler_all.aln (577,949 LOC, 7.05 percent of the entire repo), which is a 1:1 concatenation of the 261 modular src/*.aln files and double-counts every compiler diff.
2. Underlying organic growth is roughly 280k LOC per day and accelerating, temporarily masked by one-time
   PTX deletions. Over the recent 72-hour window (893 commits from 5199b2f7db to 1164f8835f), headline repo
   LOC appeared to fall by 102,629 LOC ONLY because Pure-Alien GPU burn-down waves retired 1,015,049 LOC of
   checked-in PTX header monoliths in ext/ml/. Excluding ext/ deletions and src/xa_compiler_all.aln
   double-counting, organic growth across the rest of the repository was +841,624 LOC in ~72 hours and
   +383,585 LOC in the last 24 hours alone. Once the remaining 183,866 LOC of ext/ml/*.h finishes retiring,
   no large deletion windfall will remain to offset this pace.
3. The repository has remarkably clean core compiler and stdlib function hygiene, but substantial low-value
   weight has piled up in four concrete pockets: pretty-printed benchmark JSON arrays (262,381 LOC, 94.3
   percent reducible losslessly), uncompressed hand-written Lean 4 proofs (411,028 LOC, with -105k to -150k
   LOC of proven Wave 5B/5C compression upside), copy-pasted test harnesses and manually unrolled test
   frames in tests/ (1.96M LOC, growing +174k in 24h), and multi-megabyte inline review-log prose in
   docs/designs/ (77,554 LOC, 15.80 MB, with single lines up to 44,044 characters).
4. Between 350k and 450k LOC can be reclaimed at zero-to-low risk without dropping a single feature, test case, benchmark metric, or formal theorem. Including a build-time move for src/xa_compiler_all.aln (-578k LOC, subject to Yariv sign-off) and in-flight ext/ml/ header retirement (-150k LOC), total concrete reduction potential reaches 1.08M to 1.25M LOC (13 to 15 percent of the repo).
5. Five lightweight, strictly non-blocking soft guardrails (visibility-first effective-LOC telemetry, exit-0 advisory pre-push notices, compact benchmark JSON formatting, reviewer reuse checklists, and periodic cleanup sweeps) can curb low-value boilerplate growth without slowing down compiler, performance, proof, or burn-down work.

## 2. Repo-Wide Weight Distribution and Effective Source LOC

### Top-Level Directory Breakdown (origin/main at 1164f8835f)

- tests/: 1,963,989 LOC (23.97 percent), 11,707 text files, 227 binary files, 127.39 MB text. Primarily Pure Alien .aln (1,888,848 LOC across 7,086 files), plus .txt test vectors (27,442 LOC), C-ABI interop tests (14,224 LOC), and 4,336 tiny .expected files (11,714 LOC).
- lib/: 1,868,987 LOC (22.81 percent), 2,432 text files, 0 binary files, 118.18 MB text. Contains 1,847,000 LOC of .aln across 2,416 modules, plus 17,650 LOC across two misplaced Lean 4 proof files (the browser proof, now at bench/verify/browser/verify_sec_theorems.lean, and lib/touch/verify_touch_theorems.lean) and 3,255 LOC of Markdown docs.
- bench/: 1,630,463 LOC (19.90 percent), 3,125 text files, 36 binary files, 91.61 MB text. Dominated by Lean 4 verification proofs (566,113 LOC across 376 files), Alien benchmark arms and verification runners (329,900 LOC), pretty-printed JSON snapshots (262,381 LOC across 361 files), and external rival baselines in Python (158,893 LOC), C (94,626 LOC), Go (75,602 LOC), Rust (43,974 LOC), and JS/MJS/CJS (48,148 LOC).
- src/: 1,155,752 LOC (14.11 percent), 271 text files, 0 binary files, 79.14 MB text. Split almost 50/50 between 261 modular compiler .aln files (577,689 LOC), one assembled concatenation file src/xa_compiler_all.aln (577,949 LOC), and 9 small .sexp files (114 LOC).
- ext/: 587,677 LOC (7.17 percent), 1,070 text files, 3 binary files, 33.11 MB text. Led by ext/ml/ (497,712 LOC, 84.7 percent of ext/), ext/touch/ (40,384 LOC), ext/db_mobile/ (21,450 LOC), ext/audio_rt/ (9,981 LOC), ext/ml_mobile/ (9,685 LOC), ext/game/ (4,208 LOC), ext/media_mobile/ (2,594 LOC), and ext/touch_kit/ (1,663 LOC).
- tools/: 541,731 LOC (6.61 percent), 389 text files, 0 binary files, 32.64 MB text. 96.2 percent Pure Alien .aln (521,017 LOC), plus tools/bootstrap/stage0_vm.c (13,560 LOC) and two remaining Python files in tools/py/ (4,235 LOC).
- examples/: 269,716 LOC (3.29 percent), 695 text files, 263 binary files, 15.36 MB text. Dominated by examples/alien_os/ (174,328 LOC, 64.6 percent of examples/), examples/alienpic/ (32,936 LOC), and examples/alien_browser/ (15,228 LOC).
- docs/: 167,277 LOC (2.04 percent), 786 text files, 29 binary files, 23.29 MB text. Split across docs/designs/ (77,554 LOC, 15.80 MB), docs/rendered/ (36,842 LOC, 1.51 MB), top-level docs/ guides (33,864 LOC, 4.15 MB), and docs/assets/ SVGs (16,947 LOC, 1.58 MB).
- Root and metadata files (Makefile, README.md, AGENTS.md, .github/, .githooks/, skills/, .vscode/): 7,171 LOC (0.09 percent) across 15 text files.

### Language Composition Across the Full Repository

- Pure Alien (.aln): 6,247,403 LOC (76.26 percent of all text LOC across 12,139 files; 5,669,454 LOC excluding src/xa_compiler_all.aln).
- Lean 4 (.lean): 583,861 LOC (7.13 percent across 379 files).
- JSON (.json): 266,663 LOC (3.25 percent across 381 files; 98.4 percent inside bench/).
- C headers (.h): 206,370 LOC (2.52 percent across 314 files; 183,866 LOC inside ext/ml/).
- C source (.c): 181,790 LOC (2.22 percent across 433 files; 94,626 in bench/ rivals, 55,720 in ext/, 14,224 in tests/, 13,560 in tools/bootstrap/).
- Python (.py): 169,301 LOC (2.07 percent across 384 files; 158,893 in bench/ rivals, 4,235 in tools/py/, 3,262 in tests/).
- Markdown (.md): 131,933 LOC (1.61 percent across 448 files, 22.84 MB).
- Other rival/shim/rendered languages: Go (80,562 LOC), Rust (47,958 LOC), JS/MJS/CJS (77,231 LOC), .txt test vectors (36,264 LOC), CUDA .cu/.cuh (27,726 LOC), SVG (17,681 LOC), Java (17,259 LOC), C++ (16,871 LOC), .expected files (11,714 LOC), Swift (7,975 LOC), Erlang (6,065 LOC), Kotlin (5,711 LOC), assembly .s/.inc (11,272 LOC).

### High-Value Hand-Written Code vs. Generated, Assembled, and Data Artifacts

Separating hand-written engineering code from derived or data artifacts clarifies where actual human/agent authoring effort lives:

- Checked-in assembled compiler duplicate (src/xa_compiler_all.aln): 577,949 LOC (7.05 percent of repo, 39.6 MB). Pure build-time concatenation of modular src/*.aln.
- Pretty-printed benchmark result snapshots (bench/**/*.json): 262,381 LOC (3.20 percent of repo, 8.50 MB). Machine-emitted measurement outputs; 247,500 LOC is formatting whitespace and one-scalar-per-line arrays.
- Mechanically extracted Lean 4 source mirrors (*Extracted.lean): 131,266 LOC (1.60 percent of repo). Auto-generated from .aln by alien-lean; required for proof checking, not hand-authored.
- Curated multi-syntax rendered examples (docs/rendered/): 36,842 LOC (0.45 percent of repo, 171 files). Auto-generated by tools/scripts/render-src.aln for 17 showcase and tutorial examples across 10 syntaxes; already pruned down from ~17.3M LOC a week ago and linked directly from README.md and docs/language-guide.md.
- External conformance test data (tests/data/): 34,526 LOC (0.42 percent of repo, 39 files). Primarily Unicode UCD files (NormalizationTest.txt 19,973 LOC, WordBreakTest.txt 1,828 LOC, CaseFolding.txt 1,592 LOC) and Parquet/Arrow golden outputs.
- Generated x86-64 runtime template shards (src/xa_air_rt_x64_tmpl*.aln): 4,103 LOC (0.05 percent, 8 files). Regenerated by tests/run_air_m4b_gen_templates.aln.
- Subtotal of generated, assembled, extracted, and data artifacts: 1,047,067 LOC (12.78 percent of repo).
- Remaining PTX-bearing headers in ext/ml/*.h: 79,205 LOC across 104 files (plus 104,661 LOC across 77 monolithic C runtime headers), already scheduled for Pure-Alien retirement.
- Effective hand-written codebase (excluding the 1,047k generated/data/assembled layer): 7,145,696 LOC across production compiler/stdlib/runtime/tools (~3.17M LOC), hand-written tests (~1.93M LOC), hand-written Lean proofs and verification harnesses (~531k LOC), benchmark arms and external rivals (~697k LOC), examples/OS (~270k LOC), ext/ non-PTX runtime (~508k LOC), and canonical/design docs (~130k LOC, though 21.8 MB in bytes).

## 3. Growth Velocity Analysis (24h, 72h, 7d, 14d, 30d)

Measuring net git deltas on origin/main reveals a striking divergence between headline LOC (which looks flat or negative due to giant cleanups) and true organic authoring velocity:

- Last 30 days (9e1daddf40 to 1164f8835f, 6,457 commits): +7,741,146 raw net LOC (+7,312,584 excluding src/xa_compiler_all.aln; +6,724,907 excluding both xa_compiler_all.aln and ext/). Virtually the entire 8.19M-LOC repository was built at a sustained average of roughly 258k LOC per day.
- Last 14 days (9404ce4360 to 1164f8835f, 4,718 commits): raw net -9,835,236 LOC only because docs/ shed -12,730,840 LOC (pruning full-repo docs/rendered/) and ext/ shed -521,035 LOC. Meanwhile, tests/ grew +1,019,124 LOC, lib/ grew +849,692 LOC, bench/ grew +797,324 LOC, modular src/ grew +206,487 LOC (+410,445 raw with xa_compiler_all.aln), examples/ grew +193,195 LOC, and tools/ grew +142,557 LOC.
- Last 7 days (74d94f92ba to 1164f8835f, 2,075 commits): raw net -16,759,810 LOC due to -17,269,647 LOC pruned in docs/ and -881,344 LOC retired in ext/. Organic growth across the remaining directories was +1,391,181 LOC (~199k LOC/day): tests/ +482,511, bench/ +482,022, lib/ +173,383, modular src/ +68,605 (+137,232 raw), tools/ +61,044, examples/ +51,835.
- Last ~72 hours (5199b2f7db to 1164f8835f, 893 commits): raw net -102,629 LOC ONLY because ext/ml/ deleted -1,015,049 LOC of checked-in PTX .h monoliths across pure-Alien GPU header retirement passes. Excluding ext/ and src/xa_compiler_all.aln (+70,796), organic growth surged to +841,624 LOC (~280k LOC/day):
  - tests/: +281,884 LOC (+91.4k in tests/ml/, +53.3k in tests/<flat>, +50.9k in tests/multi_target/, +14.9k in tests/compiler/, +13.3k in tests/ml_mobile/)
  - bench/: +266,389 LOC (+199.6k in bench/verify/ alone, +18.6k in bench/ml/, +15.5k in bench/alien_os/, +14.9k from one commit adding bench/pgo/results.json)
  - lib/: +143,262 LOC (+109.3k in lib/<flat>, +16.5k in lib/ml/, +11.9k in newly added lib/surface/ Alien-H transpiler)
  - modular src/: +70,779 LOC (+141,575 raw with xa_compiler_all.aln mirror)
  - examples/: +50,602 LOC (+46.1k in examples/alien_os/)
  - docs/: +15,283 LOC
  - tools/: +11,197 LOC net (+17.7k in tools/scripts/ and +7.3k in tools/tv/, partially offset by -18.8k retired in tools/py/)
- Last 24 hours (aecf4d8c1c to 1164f8835f, 362 commits): raw net +196,168 LOC despite -214,630 LOC deleted in ext/. Excluding ext/ and xa_compiler_all.aln (+27,213), single-day organic growth hit +383,585 LOC: tests/ +174,185, bench/ +82,370 (+67.8k in bench/verify/), lib/ +57,190, modular src/ +27,199, tools/ +21,777, examples/ +12,412, docs/ +7,151.

Key velocity takeaway: Nearly 65 percent of all organic LOC growth over the last 72 hours came from just two buckets: tests/ (+282k) and bench/ (+266k, dominated by new Lean proof files and multi-thousand-line JSON dumps). Without visibility and soft guardrails, the repository is on pace to add roughly 2.0M to 2.5M organic LOC per week once the remaining 184k LOC of ext/ml/ headers finishes retiring.

## 4. Deep Forensic Audit by Weight Center

### 4.1 tests/ (1,963,989 LOC, 11,707 files, +281.9k / 72h, +174.2k / 24h)

Weight distribution: tests/<flat> (495,183 LOC, 869 files), tests/ml/ (414,922 LOC, 615 files),
tests/multi_target/ (184,010 LOC, 350 files), tests/regress/ (166,369 LOC, 8,575 files), tests/compiler/
(97,401 LOC, 94 files), tests/acr/ (89,774 LOC, 195 files), tests/web/ (57,385 LOC), tests/touch/ (56,501
LOC), tests/ml_mobile/ (49,669 LOC), tests/db_mobile/ (47,005 LOC), tests/audio_rt/ (43,313 LOC),
tests/crypto/ (41,740 LOC), tests/data/ (34,526 LOC), tests/db/ (34,248 LOC), tests/browser/ (31,995 LOC,
only 27 files, averaging 1,185 LOC per file), tests/mvc/ (26,899 LOC), tests/media/ (25,898 LOC).

What is healthy: Pure-.aln burn-down succeeded decisively; 96.2 percent of tests/ LOC is now Pure Alien (1,888,848 LOC) and only 14,224 LOC is C.

Low-value, duplicate, and over-verbose pockets found:

- Cross-file block and function copy-pasta: 40,624 non-blank lines (2.60 percent of all test .aln code)
  appear verbatim inside 8-line blocks shared by 2 or more test files, and 690 exact or renamed function
  definitions (6+ LOC) repeat across files for 11,459 extra LOC. Duplication is concentrated in tests/ml/
  (15,715 duplicated lines, 4.7 percent), tests/<flat> (6,375 lines), tests/regress/ (4,958 lines, 4.4
  percent), tests/multi_target/ (3,269 lines), tests/acr/ (2,850 lines, 4.0 percent), and tests/compiler/
  (2,809 lines, 3.3 percent).
- Repeated ad-hoc harness boilerplate across hundreds of files:
  - Trampoline and sandbox builders mk-a64-tramp-pkg, mk-x64-tramp-pkg, and xa-jit-compile-sandbox are copy-pasted across 22 to 33 separate test files (1,407 extra LOC).
  - ML GPU harness helpers (load-ptx!, resolve-daemon!, fill-f32!, med3, sanitize-tool!, check-trap-case!) are copy-pasted verbatim across 5 to 17 files inside tests/ml/ (dominated by m13_* with 149 files / 99.6k LOC, m11_* with 86 files / 49.6k LOC, m15_* with 52 files / 36.8k LOC). Several multi-GPU parity tests share 55 to 61 percent of their code verbatim (for example m15_msl_4gpu_ep_moe_train_oss_parity_test.aln and m15_msl_8gpu_ep8_moe_train_oss_parity_test.aln).
  - Repeated top-level test entrypoints: main appears in 5,724 test files (46,061 LOC), xa-cli-main in 1,120 files (28,144 LOC), run-suite in 62 files (2,870 LOC), driver-preamble in 15 files (792 LOC), and wasi-runner-js in 4 files (87 extra LOC).
  - OS formal extraction tests (run_os_extract_lean_test.aln, run_os_unified_extract_test.aln, run_os_density_test.aln, run_os_kvm_md_test.aln) share 34 to 61 percent of their lines verbatim.
- Monolithic oversized test files: 34 files exceed 3,000 LOC (176,537 LOC combined) and 105 files exceed 2,000 LOC (351,817 LOC combined). Top examples:
  - tests/run_pkg_test.aln (10,103 LOC, 564 defs): a monolithic package test runner repeating nearly identical compilation, heap-mode, and transcript-check stanzas for 180+ packages (the tally-threading runner pattern appears 204 times). Turning this into a table-driven catalog runner would eliminate ~6k to 7k LOC.
  - tests/browser/test_browser_regress.aln (8,535 LOC) and test_browser_security.aln (7,384 LOC).
  - tests/compiler/selftest/xa_air_opt_selftest_d.aln (7,872 LOC) and tests/multi_target/freestanding/freestanding_lib_and_air_opt_test.aln (7,822 LOC).
  - tests/ml/pure_aln_gpu_sm90a_bridge_test.aln (4,356 LOC), m40_serve_cuda_pure_aln_test.aln (3,688 LOC), and ptx_emit_cabi_test.aln (3,540 LOC).
- Manually unrolled giant synthetic functions: 102 test functions exceed 200 LOC (46,405 LOC combined).
  The worst cases are literal unrolled local-variable sequences written out line-by-line to force large
  stack frames: tests/acr/memory/t27_large_frame_stack_guard.aln (6,115 LOC with two 3,000-line functions big-rec
  and big-leaf), tests/regress/audit_r5-r15/codegen/audit_r15_bex64_backend_tables.aln (2,245 LOC, 2,103-line function
  huge), tests/regress/audit_effects_and_variance/backend_and_runtime/audit1_r15_a64_sb_guard.aln (2,007-line function big-frame-rec),
  tests/regress/audit_effects_and_variance/backend_and_runtime/audit1_r15_a64_frame_abi_edge.aln (2,305 LOC with two 1,125-line functions), and
  audit_r12_airra_liveness_tiers.aln (1,105-line and 724-line functions). Generating these fixtures at test
  runtime or via a small macro would shrink ~13.5k LOC down to ~300 LOC with identical stack-frame coverage.
- tests/regress/ file proliferation: 8,575 files totaling 166,369 LOC consist of 4,286 tiny .aln tests
  (averaging 37.8 LOC) paired 1:1 with 4,286 .expected files (averaging 1.0 LOC each; 5,088 files in
  tests/regress/ are 5 LOC or fewer). While each regression test has real value, storing 4,286 one-line
  .expected files adds inode/git overhead without meaningful code weight; embedding single-line expectations
  as a header comment or grouping related micro-regressions would cut file count in half if desired later.
- Exact duplicate golden data files: three pairs in tests/data/parquet/ (flat_dict_snappy_v2.expected vs flat_plain_v1.expected, nested_snappy_v1.expected vs nested_v2.expected, lz4_raw_v1.expected vs zstd_v2.expected) are byte-for-byte identical, wasting 2,696 LOC.

### 4.2 lib/ (1,868,987 LOC, 2,432 files, +143.3k / 72h, +57.2k / 24h)

What is healthy: Function and file hygiene inside lib/ is notably strong. Zero functions exceed 200 LOC (the
largest across all 159,394 definitions is 150 LOC), per-file length strictly respects the 2,000-LOC cap
(only 4 files sit at exactly 2,000 LOC), cross-file 8-line block duplication is just 0.91 percent (13,452
lines), and truly unreferenced orphan files are virtually nonexistent (only 3 files totaling 287 LOC:
lib/lzma_emit_range.aln, lib/lzma_symbol.aln, and lib/db_mobile/profile_local_native.aln).

Where the 1.87M LOC is actually distributed:

- Vertical platform and runtime subsystems (~870k LOC, 46.5 percent of lib/): os_*/acr_* OS and actor
  runtime modules in lib/<flat> (262,091 LOC, 328 files), lib/ml/ (257,523 LOC, 355 files), lib/audio_rt/
  (84,539 LOC, 116 files), lib/browser/ (61,634 LOC of .aln, 107 files), lib/dw/ (54,455 LOC, 56 files),
  lib/touch/ (50,827 LOC of .aln, 67 files), lib/db_mobile/ (46,270 LOC, 59 files), lib/db/ (42,827 LOC, 64
  files), lib/mvc/ (36,085 LOC, 58 files), lib/web/ (34,717 LOC, 54 files), lib/ml_mobile/ (14,500 LOC, 28
  files), lib/surface/ (11,857 LOC, 12 files, newly added Alien-H transpiler), lib/otel/ (9,099 LOC),
  lib/game/ (7,901 LOC), lib/touch_kit/ (3,428 LOC), lib/privacy/ (1,115 LOC).
- Long-tail scientific and engineering domain tier (~465k LOC, 24.9 percent of lib/): 353 domain modules in
  lib/<flat> (322,296 LOC) plus 170 modules across lib/num/ (78,627 LOC), lib/series/ (35,704 LOC), and
  lib/stats/ (28,610 LOC). This tier spans highly specialized engineering domains including solar
  photovoltaics (pv_solar), X-ray crystallography (cryst_xrd), NASA-7 combustion (combust_cea),
  pharmacokinetics (physio_pk), semiconductor TCAD (semi_tcad), turbomachinery (turbo_cycle), flight
  dynamics (flight_dyn), rotor vibration (vib_rotor), MHD plasma (plasma_mhd), cosmology (cosmo_star),
  polymer rheology (rheo_poly), continuum mechanics (mat_constit), battery electrochemistry (echem_battery),
  power grids (power_grid), SPICE circuits, geotechnical engineering, and acoustics. Paired with ~353k LOC
  of dedicated tests in tests/ (plus its share of run_pkg_test.aln), this scientific long tail represents
  roughly 828k LOC (~10.1 percent of the entire repository). It is clean Pure-Alien code rather than
  copy-pasta, but Yariv should be explicitly aware that one-tenth of repo weight lives in niche scientific
  domains outside core language, compiler, OS, mobile, web, DB, and ML workloads.
- Core stdlib, codecs, formats, networking, crypto, and verified anti-CVE codecs (~516k LOC, 27.6 percent of lib/): data formats and parsers (147,114 LOC), core data structures and OS/utility primitives (73,540 LOC), general unclassified helpers (65,960 LOC), media codecs (36,193 LOC), networking/web protocols (33,176 LOC), 33 Lean-verified anti-CVE *_checked codecs (26,546 LOC, very high value per LOC), and crypto/auth (24,703 LOC).
- Import graph insight: 1,367 lib/ modules (1,178,189 LOC) are imported by production/tooling/example/ext/bench code, 785 modules (539,397 LOC) are internal helpers imported by other lib/ modules (and tests), and 196 modules (111,581 LOC) are imported ONLY by tests/ (largely specialized domain leaves and standalone protocol/runtime facades such as crdt_rga_fast, acr_reload, os_hal_iommu, posting_query, and recsys_emb_cache).

Low-value and hygiene opportunities in lib/:

- At audit time, two Lean 4 proofs inside lib/ accounted for 17,650 LOC: the browser proof (9,464 LOC, now at bench/verify/browser/verify_sec_theorems.lean) and lib/touch/verify_touch_theorems.lean (8,186 LOC).
- Repeated small internal helpers: 317 exact or renamed cross-file duplicate definitions (4,164 extra LOC), led by pack-words (47 files, 282 LOC), ok-let (29 files, 201 LOC), meta-write (19 files, 278 LOC), utf8-step (10 files, 240 LOC across checked codecs), put-le32 / push-u32-le (11 files), hex-digit (6 files), dtype-bytes (7 files), swar-bad-u64 (4 files), and emit-block-sum (3 files). Factoring these into shared internal modules trims ~3k to 6k LOC cleanly.
- Flat directory sprawl: lib/<flat> still holds 1,201 files (991,619 LOC, 53.1 percent of lib/). Continuing the Wave 3C package grouping pattern (which moved 74 numerics modules into lib/num/) improves discoverability without changing LOC.

### 4.3 bench/ (1,630,463 LOC, 3,125 files, +266.4k / 72h, +82.4k / 24h)

Weight distribution: bench/verify/ (641,978 LOC, 39.4 percent of bench/, +199.6k in 72h), bench/ml/ (293,411 LOC, 18.0 percent), bench/alien_os/ (86,670 LOC, 5.3 percent), bench/db/ (34,035 LOC), bench/touch/ (27,078 LOC), bench/<flat> (25,278 LOC), bench/web/ (18,293 LOC), bench/dw/ (15,229 LOC), bench/pgo/ (14,940 LOC, one single JSON file!), plus 175 domain benchmark subdirectories (473,581 LOC).

Three massive, concrete bloat and compression centers sit inside bench/:

1. Pretty-printed JSON bloat across bench/**/*.json (262,381 LOC, 361 files, 8.50 MB) is the highest-ROI, zero-risk cleanup in the entire repository:
   - Giant snapshots print raw numeric measurement arrays with one scalar per line:
     bench/ml/moe/results_h100_alien_moe.json (18,129 LOC, 15,225 array items),
     bench/ml/moe/results_a100_alien_moe.json (17,547 LOC, 15,158 array items), bench/pgo/results.json
     (14,940 LOC added in a single commit adf85496ab, 5,534 array items),
     bench/ml/results/results_a100_infer.json (11,227 LOC), bench/rattle/results.json (8,179 LOC),
     bench/db/results/results_pager_w11.json (8,158 LOC), bench/ml/results_a100_train.json (7,188 LOC),
     bench/ml/results/a100/results_a100_vit.json (6,397 LOC), and bench/alien_os/uk_web/results.json (5,188 LOC).
   - Byte-for-byte duplicate JSON: bench/alien_os/kvm/results.json and bench/alien_os/results/kvm_results.json are identical (3,475 wasted LOC).
   - Lossless compression proof: formatting all 361 valid bench/**/*.json files with readable shallow-compact JSON (keeping top-level keys and benchmark records on individual lines so git diffs remain clean, while keeping short leaf dicts and numeric arrays on one line up to 120 columns) reduces 262,381 LOC to 14,881 LOC, saving 247,500 LOC (94.3 percent) and ~2.5 MB with 100 percent schema and value fidelity. Even a conservative subset targeting files >= 500 LOC recovers >220k LOC immediately.
2. Lean 4 proof compression upside across bench/verify/ (and misplaced lib/ proofs):
   - Repo-wide Lean 4 code totals 583,861 LOC across 379 files (563,535 in bench/verify/, 2,578 in bench/u64/U64AluProofs.lean, 17,650 in lib/, 98 in ext/ml/).
   - Removing 131,266 LOC of auto-extracted mirrors (*Extracted.lean) leaves 452,595 LOC of hand-written proofs containing 21,397 theorems/lemmas, 41,134 have steps, 59,068 simp calls, 62,273 omega calls, 47,953 blank/comment lines, and 45,243 lines (8.4 percent) of verbatim 8-line cross-file duplicated Lean code.
   - Wave 5B/5C already proved this compression recipe works at zero soundness risk: 7 recent commits migrating 9 *_checked codecs plus Media, Zstd, and SwissMap proofs onto AlienTypedPrelude and AlienSimp saved 17,787 LOC (1.22x to 2.16x compression, ~1.7x average) while preserving 100 percent of theorems and mutant kills.
   - Remaining Tier-1 upside (*_checked codecs): 23 of 32 *_checked proof files totaling 56,373 LOC have NOT
     yet been migrated onto AlienTypedPrelude and AlienSimp (largest: WebpCheckedProof 4,130,
     Tls13CheckedProof 4,096, JwtCheckedProof 3,559, MsgpackCheckedProof 3,521, FlacCheckedProof 3,058,
     Lz4CheckedProof 2,725, BmpCheckedProof 2,600, Http1CheckedProof 2,579, PemCheckedProof 2,368,
     Http2CheckedProof 2,344). Migrating these 23 files at the observed 1.5x to 2.0x ratio yields -19,000 to
     -28,000 LOC cleanly.
   - Remaining Tier-2 upside (large domain and translation-validation proof suites): roughly 342k LOC of
     hand-written proofs sit completely uncompressed, led by bench/verify/os/ (110,722 LOC, 91 files),
     bench/verify/tv/ (91,852 LOC, 20 files, including X64Bridge.lean 19,122 LOC at 89.4 LOC/theorem,
     TvCheckAlloc.lean 11,014 LOC at 64.0 LOC/theorem, TvSemantics.lean 10,669 LOC at 80.2 LOC/theorem,
     TvStage3Wasm.lean 8,125 LOC at 105.5 LOC/theorem, TvCheckReshape.lean 7,965 LOC, TvStage1.lean 7,715
     LOC at 85.7 LOC/theorem), bench/verify/acr/ (46,390 LOC), bench/verify/crypto/ (26,405 LOC),
     bench/verify/web/ (19,873 LOC), bench/verify/db/ (14,194 LOC), bench/verify/db_mobile/ (13,333 LOC),
     bench/verify/ml/ (11,226 LOC), bench/verify/ml_mobile/ (10,945 LOC), bench/verify/alien_s/ (10,457
     LOC), bench/verify/otel/ (8,664 LOC), alien_macro_proofs.lean (8,237 LOC), and
     lib/touch/verify_touch_theorems.lean (8,186 LOC). Only 2 of 186 uncompressed hand-written Lean files
     define custom tactic macros. Shared domain preludes and tactic macros targeting a modest 25 to 35
     percent compression save an additional -85,000 to -120,000 LOC (total remaining Lean upside: -105,000
     to -150,000 LOC).
   - Non-Lean bench/verify/ scripts (78,443 LOC): bench/verify/run_verify.aln alone is 14,398 LOC (monolithic runner ripe for modularization/table-driving), and at audit time the Bzip2 and JPEG mutant scripts (1,150 and 1,007 LOC) had not yet migrated onto lib/verify_mutants.aln (34 others already had). Both now use the [shared runner](../../bench/verify/run-mutants.aln).
3. bench/ml/ (293,411 LOC, 445 files) and rival baselines:
   - bench/ml/ consists of 116,241 LOC of JSON (107 files, including 40 flat JSONs and 49 in bench/ml/results/), 91,153 LOC of Python (140 files), 79,395 LOC of .aln (178 files), and 4,920 LOC of .cu.
   - Python benchmark harnesses inside bench/ml/ exhibit 7.0 percent exact 8-line cross-file duplication
     (5,552 duplicated code lines across 140 scripts, led by 2k to 4.8k LOC drivers like
     bench_a100_pt_vs_aln_train.py 4,791 LOC, serve_scale/gate_a_oracle.py 3,208 LOC,
     ops/bench_cpu_oss_frameworks.py 2,220 LOC, and bench_a100_oss_frameworks.py 2,102 LOC). Factoring
     common timing, warmup, and JSON-writing utilities into a single shared bench/ml/common module would
     remove ~4k to 6k LOC of Python boilerplate.
   - Across bench/ excluding bench/verify/, external rival baselines (.py, .c, .go, .rs, .js/.mjs/.cjs, .cpp, .cu, .erl) total ~433k LOC. These are essential for honest head-to-head benchmarking and should not be pruned blindly, though duplicate timer helpers (e.g., 3 identical copies of timer.c in bench/{raft,textfmt,tsdb}/) and superseded versioned JSON snapshots (such as *_w10, *_w11, *_w14) should be audited and consolidated. The timer helpers are retired now: all six timer.c copies (-336 C LOC) gave way to one shared Typed Alien-S timer, bench/wait4_timer.als, which every suite that used a copy now builds through lib/algorithms_mods/bench.aln, while the external rival baselines around them stay exactly as they were.

### 4.4 src/ (1,155,752 LOC raw; 577,689 LOC modular + 577,949 LOC assembled; +70.8k modular / 72h)

What is healthy: Modular src/ is the highest signal-density directory in the entire repository. Across 261 modular files (42,202 definitions, 483,864 non-blank code lines), there are ZERO exact duplicate functions, only 4 renamed duplicate functions (35 extra LOC), and just 0.47 percent (2,285 lines) of 8-line cross-file duplication. Only 5 functions exceed 200 LOC, and all 5 are mechanically generated x86-64 runtime template shards (src/xa_air_rt_x64_tmpl_*.aln, 4,103 LOC total).

Where the +70,779 LOC of 72-hour modular src/ growth went: legitimate general-purpose compiler capabilities
across frontend/types/Alien-S (+20,518 LOC), AIR optimization passes (+18,410 LOC, notably f32 loop
vectorization xa_air_opt_loop_vec_f32{,_b,_c}.aln +8,800 LOC, PGO xa_air_pgo.aln +2,527 LOC, SIMD BCE +1,944
LOC, outer-loop vectorization +1,916 LOC), AIR core (+9,254 LOC), shared leaf backend metadata and unwind
(+7,712 LOC), x64 backend (+2,995 LOC), AArch64 backend (+2,917 LOC), object linker (+2,269 LOC), and Wasm32
backend (+2,055 LOC). Per Yariv's 2026-12-21 policy, clean zero-copy-pasta compiler growth that preserves
compile speed and improves runtime performance should remain unblocked.

Two structural issues to highlight:

- src/xa_compiler_all.aln double-counting (577,949 LOC, 39.6 MB): built directly by Makefile line 757 by
  concatenating the 261 modular src/*.aln files in under 0.3 seconds. Checking it into git inflates raw repo
  LOC by 7.05 percent, doubles every compiler commit diff, adds 39.6 MB of object churn per compiler commit,
  and requires a dedicated git merge driver (tools/scripts/git-merge-derived.sh). Currently 42 references
  across Makefile, tools/bootstrap/stage0_vm.c, tools/xa_run_tests.aln, tools/ci/multi-target.yml, and 8
  scripts expect src/xa_compiler_all.aln. Generating it into build/xa_compiler_all.aln at build/bootstrap
  time is a clean medium-effort migration that should be proposed explicitly to Yariv before touching src/
  or bootstrap paths.
- 3,000-LOC cap packing effect: 146 of 261 modular src/*.aln files (56 percent) are 2,500 to 3,000 LOC, with 11 files at exactly 3,000 LOC and over 70 files between 2,950 and 3,000 LOC, forcing mechanical suffix shards (_a, _a2, _b, _c, r2 through r8). This keeps individual files manageable, though new passes should split along clean conceptual boundaries rather than packing existing files to 2,999 LOC.

### 4.5 ext/ (587,677 LOC, 1,070 files, -1,015.0k / 72h, -214.6k / 24h)

Weight distribution: ext/ml/ (497,712 LOC, 84.7 percent of ext/), ext/touch/ (40,384 LOC), ext/db_mobile/ (21,450 LOC), ext/audio_rt/ (9,981 LOC), ext/ml_mobile/ (9,685 LOC), ext/game/ (4,208 LOC), ext/media_mobile/ (2,594 LOC), ext/touch_kit/ (1,663 LOC).

Key findings:

- Pure-Alien GPU burn-down already delivered over 1.0M LOC of real deletion in 72 hours, bringing ext/ml/ down to 262,454 LOC of Pure .aln (513 files), 183,866 LOC of .h (181 files), 25,387 LOC of .c (18 files), and 22,248 LOC of .cu/.cuh (39 files).
- Remaining legacy C/PTX monoliths in ext/ml/: 104 header files (79,205 LOC) still show PTX/cubin indicators, and 77 header files (104,661 LOC) are monolithic C runtime headers led by ext/ml/rt_ops.h (15,645 LOC), rt_plan.h (5,766 LOC), rt_cpu_fused_ops.h (5,453 LOC), rt_cpu_fused_verbs.h (4,493 LOC), rt_hstu_ops.h (4,017 LOC), rt_ann_ops.h (3,884 LOC), plus alien_ml_rt_lib.c (12,771 LOC) and alien_ml_rt.c (6,578 LOC).
- Watch emerging .aln boilerplate inside ext/ml/: as C/PTX moves into Pure .aln, 4,107 lines (1.8 percent)
  of 8-line cross-file duplicates and 43 giant functions >= 200 LOC (21,163 LOC, mostly inline Alien-S leaf
  source blobs such as xa-w4d-vlm-vit-rl-leaves-src at 1,218 LOC and xa-w5a-cuda-plan-leaves-src at 1,142
  LOC) have appeared, along with tiny PTX builder helpers (ptr-off, smem-off, u64-shl, v-u64, v-f32,
  unroll-go) redefined verbatim in 20 to 29 separate emitter files. Centralizing a shared PTX IR emitter
  prelude will stop ext/ml/*.aln from recreating the verbosity it just retired.

### 4.6 tools/ (541,731 LOC, 389 files, +11.2k net / 72h, +21.8k / 24h)

Weight distribution: tools/ir_verify/ (103,190 LOC, 38 files), tools/scripts/ (73,955 LOC, 72 files, +17.7k
in 72h), tools/render/ (53,812 LOC), tools/eval/ (50,583 LOC), tools/lean/ (47,204 LOC), tools/verify/
(36,087 LOC), tools/xao_linker/ (19,900 LOC), tools/<flat> (19,401 LOC), tools/self_test/ (18,629 LOC),
tools/alien_cli/ (18,487 LOC), tools/opt/ (18,051 LOC), tools/air_eval/ (14,177 LOC), tools/bootstrap/
(13,578 LOC, stage0_vm.c 13,560 LOC), tools/fmt/ (13,535 LOC), tools/tv/ (13,143 LOC, +7.3k in 24h),
tools/py/ (4,235 LOC, down -18.8k in 72h).

Key findings:

- Overall cross-file duplication in tools/ is low (1.01 percent, 4,384 lines; 0 functions >= 200 LOC), except in tools/<flat> (6.9 percent, 1,105 duplicated lines), where tools/os_lean_extract.aln duplicates AST walker functions (gs-while, walk-module, gx-andor, gx-call, gx-shift, gx-if, let-binds, emit-leaf) that already exist in tools/lean/.
- tools/scripts/ is the fastest-growing tooling pocket (+17.7k LOC in 72h from bench_history.aln 2,973 LOC, check-oss-hygiene.aln 2,831 LOC, bench_history_debt.aln 2,399 LOC, ml_guard/ptx_scan.aln 2,031 LOC, check-pure-aln-gpu.aln 1,962 LOC). Meanwhile 73 separate CLI scripts each define their own xa-cli-main and arg-parsing boilerplate (2,616 LOC combined).
- tools/py/alien_torch_backend/ptx_sm90a_wgmma.py (3,714 LOC) is the sole large Python generator left in tools/py/ after 4 other generators (-18.8k LOC) were retired.
- tools/ir_verify/ packs nearly all 38 files right up against the 3,000-LOC cap (18 files between 2,988 and 3,000 LOC).

### 4.7 examples/ (269,716 LOC, 695 text files, +50.6k / 72h, +12.4k / 24h)

Weight distribution: examples/alien_os/ accounts for 64.6 percent (174,328 LOC across 409 files, +46.1k in 72h: unified_x64 76.8k, unified_a64 16.4k, boot_x64 14.7k, desktop 14.6k, smp_net_x64 14.3k, desktop_hw 12.5k), followed by examples/alienpic/ (32,936 LOC), examples/alien_browser/ (15,228 LOC), examples/touch/ (8,971 LOC), examples/games/ (7,985 LOC), examples/db_mobile/ (6,641 LOC), and examples/ml/ (5,679 LOC).

Key findings:

- Cross-file 8-line duplication is 2.87 percent (5,672 lines), with 109 duplicate function groups (1,597 extra LOC). Inside examples/alien_os/ (3,805 duplicated lines), mini x86-64 assembler and ELF object encoders (asm-pass1, asm-pass2, encode-syms, build-strtab-loop, enc-ehdr, enc-shdr, encode-relas) are copy-pasted across 5 to 12 separate files spanning boot_x64, unified_x64, and desktop_hw. Extracting one shared internal assembler/ELF module eliminates ~2k to 4k LOC of OS emitter drift.
- examples/games/ (7.0 percent duplication) and examples/touch_kit_showcase/ (7.1 percent) share repeated boilerplate loops, and examples/alien_browser/browser_wasm_media.aln (3,518 LOC) exceeds the 3,000-LOC per-file norm.
- Structurally, examples/alien_os/ is no longer a small example; it is a full operating system and VMM implementation inside examples/. Keeping that in mind prevents misreading examples/ growth as demo sprawl.

### 4.8 docs/ (167,277 LOC, 786 files, 23.29 MB, +15.3k / 72h)

Weight distribution: docs/designs/ (77,554 LOC, 119 files, 15.80 MB), docs/rendered/ (36,842 LOC, 171 files, 1.51 MB), top-level docs/ guides (33,864 LOC, 63 files, 4.15 MB), docs/assets/ SVGs (16,947 LOC, 398 files, 1.58 MB), docs/changelog/ (1,264 LOC, 20 files), docs/agents/ (636 LOC, 11 files).

Key findings:

- docs/designs/ hides ~3x more weight in bytes than raw LOC shows: 15.80 MB for 77,554 lines equals 204
  bytes per line (262 bytes/line in docs/designs/os/, 254 bytes/line in docs/designs/ml/). Repeated 3-LLM
  design review rounds appended multi-paragraph reconciliation notes inline onto existing bullets, creating
  14,111 lines longer than 300 characters, 2,105 lines longer than 1,000 characters, and extreme single-line
  paragraphs up to 44,044 characters (docs/designs/os/alien-os-desktop-shell-design.md line 871) and 22,531
  characters (docs/designs/web/alien-web-wave7-design.md line 1964). At normal 80 to 100 column prose
  length, docs/designs/ equals roughly 200k+ effective lines.
- Lifecycle accumulation in docs/designs/: 48 of 119 design docs are already marked shipped or complete, 1 is marked superseded, and 62 carry no status header at all. Parallel superseded versions sit side by side (for example alien-os-networking-design.md at 3,158 LOC / 449 KB alongside alien-os-networking-v2-design.md at 1,387 LOC / 539 KB; and wave-t15, wave-t18, wave-t21, air-pareto-w13 totaling 12,637 LOC for already-landed compiler waves).
- docs/rendered/ (36,842 LOC, 1.51 MB) is ALREADY cleanly pruned down to 17 curated examples across 10 syntaxes and directly linked from README.md and docs/language-guide.md. Do NOT delete it; simply exclude it from effective hand-written LOC counts.

## 5. Ranked Cleanup, Deduplication, and Compression Opportunities

Ordered by LOC saved relative to effort and risk:

1. Lossless readable compaction of bench/**/*.json plus exact duplicate prune (Tier: Zero Risk, Low Effort)
   - Estimated savings: -230,000 to -248,000 LOC (plus ~2.5 MB bytes saved, including -3,475 LOC from deleting duplicate bench/alien_os/results/kvm_results.json vs bench/alien_os/kvm/results.json).
   - Action: Run a Pure-Alien shallow-compact JSON formatter keeping top-level records diff-friendly on separate lines while collapsing leaf numeric arrays and short dicts onto single lines (<= 120 columns). Verify update-bench-docs --check, sync-doc-links --check, and all benchmark parsers pass 100 percent unchanged.
2. Scale Wave 5B/5C Lean 4 proof compression, Phase 1: remaining 23 *_checked codec proofs (Tier: Zero Risk, Low-Medium Effort)
   - Estimated savings: -19,000 to -28,000 LOC (out of 56,373 LOC across the 23 unmigrated *_checked proof files).
   - Action: Migrate WebpCheckedProof, Tls13CheckedProof, JwtCheckedProof, MsgpackCheckedProof, FlacCheckedProof, Lz4CheckedProof, BmpCheckedProof, Http1CheckedProof, and the other 15 unmigrated *_checked proofs onto AlienTypedPrelude and AlienSimp, mirroring the proven 1.5x to 2.0x Wave 5B/5C recipe. Verified mechanically by Lean 4 + 100 percent mutant kill gates.
3. tests/ shared harness extraction, unrolled-frame replacement, and run_pkg_test.aln catalog refactor (Tier: Zero-to-Low Risk, Medium Effort)
   - Estimated savings: -45,000 to -80,000 LOC (100 percent of test cases, assertions, and mutant kills preserved).
   - Action: (a) Deduplicate 3 exact-duplicate parquet .expected files (-2,696 LOC); (b) migrate the last 2
     non-shared mutant harnesses in bench/verify/{bzip2,jpeg}_checked/ onto lib/verify_mutants.aln (-700
     LOC); (c) replace ~13,500 LOC of manually unrolled giant stack-frame functions
     (t27_large_frame_stack_guard.aln, audit1_r15_a64_*, audit_r15_bex64_*) with programmatic/macro generators
     (-12k to -13k LOC); (d) factor shared helpers for tests/ml/ PTX/daemon/f32 runners, tests/regress/
     trampoline/sandbox builders, and tests/multi_target/ driver preambles (-15k to -30k LOC);
     (e) convert tests/run_pkg_test.aln (10,103 LOC) into a table-driven catalog runner (-6k to -7k LOC);
     and (f) consolidate duplicated OS extraction test scaffolding (-2k to -4k LOC).
4. docs/designs/ archival and inline review-transcript compaction (Tier: Zero Risk, Low Effort)
   - Estimated savings: -30,000 to -50,000 LOC and -8 to -11 MB of text weight.
   - Action: Compact completed/superseded wave design docs by stripping raw multi-round inline review-log chatter (20k to 44k char lines) down to crisp final architecture summaries and explicit status headers, while verifying sync-doc-links --check passes with 0 errors.
5. Scale Wave 5B/5C Lean 4 proof compression, Phase 2: uncompressed OS, TV, ACR, DB, Web, and Crypto suites (Tier: Low-Medium Risk, Medium-High Effort)
   - Estimated savings: -85,000 to -120,000 LOC (25 to 35 percent compression across ~342k LOC of uncompressed hand-written proofs and 45.2k lines of cross-file Lean duplication).
   - Action: Introduce shared domain preludes and tactic macros for bench/verify/tv/ (91.9k LOC, 64 to 106 LOC/theorem), bench/verify/os/ (110.7k LOC), bench/verify/acr/ (46.4k LOC), bench/verify/crypto/ (26.4k LOC), bench/verify/web/ (19.9k LOC), bench/verify/db/ (14.2k LOC), and bench/verify/db_mobile/ (13.3k LOC).
6. Targeted structural dedup across lib/, examples/, tools/, and bench/ml/*.py (Tier: Low Risk, Low-Medium Effort)
   - Estimated savings: -15,000 to -25,000 LOC (plus 17,650 LOC cleaner lib/ accounting).
   - Action: Move the remaining Lean proof from lib/touch/ to bench/verify/ (browser proof relocated);
     delete the 3 truly unreferenced lib/ orphans (-287 LOC); share repeated internal helpers in lib/
     (pack-words, ok-let, meta-write, utf8-step, put-le32, hex-digit, -3k to -6k LOC) and ext/ml/ PTX
     emitter preludes (-2k to -4k LOC); consolidate examples/alien_os/ duplicated x64/ELF emitters (-2k to
     -4k LOC); factor tools/os_lean_extract.aln onto tools/lean/ (-1k LOC); extract shared bench/ml/ Python
     harness utilities (-4k to -6k LOC); and modularize bench/verify/run_verify.aln (14.4k LOC).
7. Move src/xa_compiler_all.aln from checked-in git file to build-time generated artifact (Tier: Medium Risk, Medium Effort, REQUIRES YARIV SIGN-OFF)
   - Estimated savings: -577,949 LOC (-7.05 percent of repo, -39.6 MB of git object churn on every compiler commit).
   - Action: Assemble build/xa_compiler_all.aln on demand in Makefile (takes < 0.3s via cat), update the ~12 script/CI/stage0_vm references, and retire the custom merge driver for xa_compiler_all.aln. Keep src/ untouched until Yariv explicitly approves.
8. Complete ongoing ext/ml/ remaining header and tools/py/ retirement (Tier: Medium Risk, Already In Flight)
   - Estimated savings: -100,000 to -188,000 LOC across 183.9k LOC of remaining ext/ml/*.h and 3.7k LOC of tools/py/alien_torch_backend/ptx_sm90a_wgmma.py.

Total reclaimable LOC summary:
- Zero-to-Low Risk cleanup alone (Items 1 through 6): -350k to -450k LOC (plus ~11 to 14 MB saved) with zero behavior, test, benchmark, or proof regressions.
- Including build-time src/xa_compiler_all.aln (Item 7) and ongoing ext/ml/ burn-down (Item 8): -1.08M to -1.25M LOC (-13 to -15 percent of raw repo LOC).

## 6. Five Lightweight, Non-Blocking Soft Guardrails

To stop an endless slide into low-value boilerplate WITHOUT adding rigid caps or blocking legitimate compiler, performance, proof, or burn-down landings, adopt five visibility-first soft guardrails:

1. Two-Number Effective-LOC and Organic Velocity Scorecard (periodic codebase monitoring + append-only bench/history/loc_velocity.jsonl)
   - Track and display BOTH Raw Repo LOC and Effective Hand-Written LOC (excluding src/xa_compiler_all.aln, bench/**/*.json, *Extracted.lean, docs/rendered/, tests/data/, and generated runtime template shards), broken down by directory and explicitly separating the scientific/engineering long-tail tier (~828k LOC across lib/ + tests/).
   - Report rolling 72-hour and 7-day organic net LOC delta excluding one-time deletion windfalls (such as ext/ml/ PTX retirements) so high-velocity bloat in tests/, bench/, or docs/designs/ is immediately visible every week.
2. Exit-0 Advisory LOC-Hygiene Notices in tools/scripts/check_pre_push.aln (Strictly Non-Blocking)
   - Print brief informational [LOC-ADVISORY] notices during pre-push checks without ever returning a
     non-zero exit code when a commit: (a) adds > 1,500 net LOC in tests/ or docs/designs/; (b) introduces
     or grows any bench/**/*.json file above 500 LOC with low byte density (< 45 bytes/line, signaling
     pretty-printed scalar arrays); (c) adds a single test .aln file over 2,500 LOC or a design doc line
     over 500 characters; or (d) introduces > 40 lines of verbatim 8-line cross-file duplicated code inside
     tests/ or lib/. Agents see bloat feedback immediately at push time while legitimate large waves land
     unhindered.
3. Shallow-Compact Default Formatter for All Benchmark JSON Writers
   - Ship one small shared shallow-compact JSON formatting helper (top-level keys and benchmark records on separate lines, short leaf objects and numeric arrays compact up to 120 columns) and wire it into bench/ emitters and update-bench-docs. This prevents bench/**/*.json from re-inflating back to 260k+ LOC automatically, with zero human friction.
4. Lightweight Reuse and Proof-Density Prompts in Reviewer Checklists (AGENTS.md and docs/design-review.md)
   - Add two advisory review checks (never hard blockers on core perf/compiler waves): (a) when adding new tests or mutant suites, prefer reusing lib/verify_mutants.aln, shared domain test harnesses, and programmatic generators rather than copy-pasting setup blocks or hand-unrolling 1,000-line fixtures; (b) when adding new Lean 4 proofs, import AlienTypedPrelude and AlienSimp from day one (aiming for <= 30 LOC per theorem rather than 60 to 100+ LOC per theorem).
5. Standing Non-Blocking Hygiene Sweep Cadence and Explicit Scope Visibility
   - Run an ongoing, strictly non-blocking codebase-hygiene lane (disjoint from active src/ and perf pushes) that periodically compacts oversized JSON snapshots, deduplicates top test/example/tool copy-pasta pockets, migrates remaining *_checked proofs onto AlienTypedPrelude/AlienSimp, and archives completed wave design docs.
   - Surface a one-line breakdown of growth by strategic pillar (Core Compiler/Runtime/Mobile/Web/OS/DB/ML vs. Verification Proofs vs. Long-Tail Scientific Stdlib vs. Generated/Data) in weekly status summaries so Yariv can steer investment naturally without imposing brittle hard caps.
