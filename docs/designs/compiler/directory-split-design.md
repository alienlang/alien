# Library Directory Split: 50 Files per Directory

Status: draft v2, awaiting design review. v2 replaces the v1 recommendation (rename modules) after three reviews disproved its safety claims.

Every directory should hold at most 50 direct tracked files. This design covers `lib/`, `ext/`, `bench/` and `docs/assets/bench/`. No file moves until it is approved.

Evidence is pinned to `55d933038a` unless a line says otherwise. The trials ran in scratch clones and are not committed.

## 1. Decisions

- **Move files, keep every module name (option F).** A package may group files into *topic folders* whose name ends in `_mods`. Module `png_decode` moves from `lib/png_decode.aln` to `lib/image_mods/png_decode.aln`. Its name, its `(module ...)` line and every import stay the same.
- **One lookup rule, one helper.** If the exact path is missing, a tool looks for the same file name in the `_mods` folders of that package. Five tools and the language server share one helper of about 115 lines.
- **No rename, no alias, no map file, and no `src/` change.**
- **Fix the gates first (wave W0).** Some checks list a directory without recursing, and some security audits skip a file they cannot find. Both would pass while checking less.
- **`lib/` reaches 50 only when the crypto owner moves files too.** After every wave here the root holds 100: 68 crypto files, 4 that Wave 3AA-1 moves, and 28 that stay. Topic folders let the crypto owner move files without changing a name.

The complete old-to-new list is [`directory-split-moves.tsv`](directory-split-moves.tsv): wave, old path, new path. It has 1,161 library rows and 305 benchmark and chart rows. No module is renamed, so there is no name list.

## 2. Why v1 Was Wrong

v1 proposed renaming modules, for example `os.net_tcp` to `os.net.tcp`. The reviews found three failures. I rebuilt each as a real program against `lib/`:

- **A program can change its answer.** Type tags come from the module name. With `web.cache_http` renamed, `(mod (at (c/CacheShared) 0) 7)` returns 1 instead of 3. Both binaries are 109,920 bytes.
- **A type nobody moved can change.** Renaming only `os.net_abi` changes the tag of `db_mobile.query`'s `QPredTrue` from 1923624 to 1923688.
- **An app can refuse its own database.** A migration stores a hash of its expanded source. With `mvc.auth_flows` renamed, the checksum changes from `d6ede2a6` to `7e9603ea`, and startup fails with `migration checksum drift on version 1`.

Keeping names removes the cause of all three, instead of adding a proof step for each.

## 3. The Rule

- **Exact path first.** `a.b_c` is looked up at `a/b_c.aln`, as today. If it exists, it wins and nothing else is read. Hub modules such as `result` and `str` cost nothing extra.
- **Then topic folders.** Otherwise the tool lists directory `a/` and tries `a/<topic>_mods/b_c.aln` for each entry that ends in `_mods`. There is one level, with no recursion.
- **The header decides.** A file counts only if its first form is `(module a.b_c`. A name in a comment or string does not count.
- **Two matches are an error** that names both files.
- **A link or special file is refused**, as it is for an exact path. A topic folder that is itself a link is not searched.
- **The entry file's own directory is searched by exact path only.** A user project cannot match by accident.
- **Several `--lib-dir` roots:** each root is settled completely before the next, so root order still decides.
- **Cache keys** need no change. `alien-run` keys on module name and source text. The macro cache keys on source text.
- **Compatibility:** no path in the repository contains `_mods/` today, so the rule changes no existing lookup.
- **One stale-copy risk:** if an old branch adds `lib/png_decode.aln` back, the exact path wins silently. The density gate therefore also fails when two files under `lib/` declare one module. There are none today.

**Folder names.** Use the family prefix where there is one: `lib/os/fs_mods/`, `lib/acr_mods/`, `lib/db/acr_mods/`. Path rules such as `lib/os/fs_` and `lib/acr_` then still match. I tested all 1,161 moves against `three-llm-path-p` and the budget classifier: no file loses its three-review rule, and no file changes budget.

### Where names become paths

- **Must change, share the helper:** `alien` ([`xa_cli_bundle.aln`](../../../tools/alien_cli/xa_cli_bundle.aln)), `alien-run` ([`xa_run_core.aln`](../../../tools/run/xa_run_core.aln)), `alien-opt` ([`xa_opt_guard.aln`](../../../tools/opt/xa_opt_guard.aln)), `alien-tv` ([`alien_tv_driver.aln`](../../../tools/tv/alien_tv_driver.aln)), `alien-mvc` ([`alien_mvc.aln`](../../../tools/mvc/alien_mvc.aln)), and the language server (`module-rel-path-u` in [`lsp_util.aln`](../../../lib/devtools/lsp_util.aln)). The first five are patched and built in the prototype. The language server is not.
- **Lean gate, two places:** `resolve-import-rel` and the import-mode entry in [`check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln), and `tokens-ok-p` in [`lean_extract_manifest_ast.aln`](../../../bench/verify/lean_extract_manifest_ast.aln). Patched in the prototype.
- **No change:** `alien-render`, `alien-eval`, `alien-fmt` and `alien-lean` do not resolve library imports by name.
- **Audits and harnesses:** 23 other files turn a module name into a path themselves (Section 6.1).
- **Path to name:** nothing derives a module name from a path. The `(module ...)` line is the authority.
- **`src/`:** nothing. The helper is concatenated into three tool bundles through the Makefile, as `tools/common/xa_make_scan.aln` already is. Tests that list those bundles by hand (`run_alien_s_num_selftest.aln`, `opt_notes_test.aln`) need the same line.

## 4. Options Compared

- **A. Rename and rewrite imports**
  - Correctness: the three failures in Section 2, name capture inside macros, and strings that look like module names.
  - Proofs: names appear in extracted Lean as `__struct_<module>/` and `__data_<n>:<module>/`. About 66,000 references change for the checked codecs alone.
  - Outside code: 16 of 2,145 `alien-sci` core imports break. Private users were never measured.
  - Work: 8,263 import lines, about 5,000 strings to classify by hand, no tool change.
  - Clarity: best. A path is a module name.
- **B. Map file from old name to new path**
  - Correctness, proofs and outside code: as good as F.
  - Work: the same tools, plus a file that every tool must find, trust and cache, and that every move must edit.
  - Clarity: worst. The map is a second source of truth.
- **E. An underscore may be a folder** (`png_decode` at `lib/png/decode.aln`)
  - Correctness, proofs and outside code: as good as F in the tests below.
  - It does not finish the job: the best grouping leaves 122 files in `lib/` and 88 in `lib/ml`. About 25 `*_checked` modules have no partner, so they need one-file folders or renames.
  - Files get new names. `lib/os/fs/crypto.aln` would sit in a folder whose modules import root `crypto`, which is the entry-directory clash that review `opus` M2 found.
  - Lookup must try every underscore, and `dw_*` files join a package that is already full.
- **E plus renames**
  - Reaches 50, but brings back the risks of A for every renamed file.
- **F. Topic folders (recommended)**
  - Correctness and proofs: names do not change, so compiled output does not change. Section 5 has the evidence.
  - Outside code: source keeps working. A tool built before W0 cannot find a moved module and says so. `alien-sci` and private users must rebuild the tools when they update.
  - Work: about 150 lines of tool change and the Section 6 gate fixes. No import line changes.
  - Folders can follow the subject and not the spelling, and one rule covers every package.
  - Clarity: a path no longer spells the whole module name. The file name still does, so searching for `png_decode.aln` finds it. This is the main price.

**Why F over E:** same safety, but F needs no renames, keeps file names and history, and is the only option tested that gets every library package except the root to 50.

**Extra roots and forwarding modules** stay rejected, as in v1. 6,136 lines pass `--lib-dir`, and a forwarding module cannot export another module's types.

## 5. Evidence

Prototypes: E moved 142 files (images and OS networking). F moved all 1,161. Both toolchains were built from the moved trees.

- **Reviewer programs, compiled against the F tree:** all three are byte-identical to the originals. They print 3, and the tags 4599400 and 1923624, as before.
- **Existing database:** the old build creates the database and the F build opens it with nothing to apply. The renamed build refuses it.
- **The same three programs under E:** also byte-identical, and the database opened.
- **Byte-identical binaries, images and OS networking (F):** 473 programs reach a moved image or networking module. In a random sample of 200, 184 were identical, 14 fail to build in both trees with the same message, and 2 differed. The two that differed print a library path that the move tool had rewritten. With the keep list of Section 6.5 both are identical.
- **Byte-identical binaries, random sample of all waves (F):** of 300 programs, 227 were identical and 17 fail to build in both trees with the same message. The other 56 are ML programs that link `lib/ml/runtime_build.aln`. That module holds a list of library source paths, so its text must change with the move. With only that file's old text restored, all 56 were identical.
- **Random sample under E:** of 80 programs, 69 were identical, 9 fail to build in both trees with the same message, and 2 differed. Both of those tests contain a moved path as a string literal, which the move tool had rewritten.
- **Type check of every affected file (F):** 3,649 files are moved or reach a moved module. 3,508 pass in both trees, 141 fail in both with the same message, and 0 differ.
- **Lean extraction, all suites in the manifest:** 143 of 143 suites pass at the base. Under F, 143 of 143 pass after four path fixes: `check-lean-extraction.aln` and its manifest reader, `check-media-extraction.aln`, and a shell glob in `check_browser_extraction.aln`. No extracted code changes. One generated file, `ExtractedOsNetFreestanding.lean`, names its source path in a header line and must be regenerated.
- **AlienNet module audit:** 328 of 328 checks pass at the base and under F, with the audit patched to use the helper.
- **Other audits on the F tree, before their W0 fixes:** `run_os_desktop_svc_test.aln` passes on the unpatched F tree although its import walk covers 28 modules instead of 44. This is the silent case that Section 6.1 fixes. `run_os_fs_modularity_test.aln` fails loudly. `run_os_hal_modularity_test.aln` also fails loudly, and it already fails 10 of 549 checks at the base.
- **Hostile lookups (F):** two topic folders that define one module are an error. A linked file and a named pipe are refused. A linked folder is ignored, so the module is not found. A wrong header or a name in a comment does not match. A topic folder in the entry directory is ignored. With two roots, the first root wins in both `alien` and `alien-run`. A warm `alien-run` still works after the file moves between folders, and sees a later edit.
- **Lookup cost:** an exact-path import costs nothing extra (9.5 ms before and after for a warm `alien-run` with three hub imports). A warm run that resolves 40 moved modules rose from 20.0 to 24.6 ms, about 0.1 ms each. W0 should list each folder once per process. `alien --check-only` showed no measurable change.
- **`--stdlib-cache`:** a program that imports three moved modules gives the same binary, cold and warm, in both trees, with 4 of 4 warm hits.
- **Other tools:** `alien-opt` output is identical on both trees. `alien-mvc routes` output is identical. `alien-tv` stage 1 passes on both with the same image hash.
- **Clean replay:** a fresh clone, the committed rules and the keep list gave the Lean, AlienNet and certificate results above.
- **`lib/` line count:** the moves add 0 lines. The path rewrite edits 790 files that do not move. No import line changes, and the set of module names is the same.

**Not tested:** full `make test`, GPU and device runs, macOS and Windows builds, the language server change, Lean proof replay, performance suites, and private users of the library.

### How each wave proves it changed nothing

1. **Names:** the set of `(module ...)` names under `lib/` is equal before and after, and no import line changed.
2. **Source:** every moved file equals the old one, except for rewritten path text. The move tool's `check` reports anything else as a hand edit, and `pincheck.py` reports any broken hash pin.
3. **Binaries:** compile the *unmodified old* test source against both trees. Output must be byte-identical. If a program contains moved path text on purpose, restore that text and show that the difference disappears.
4. **Lean:** `check-lean-extraction.aln` passes with zero drift.
5. **Coverage:** the list of tests each runner executes, and the list of files each audit reads, are equal after mapping through the move list. A green exit code is not enough.

## 6. Checks That Path Moves Affect (W0)

### 6.1 Would pass while checking less

- **Import audits that skip a missing file.** These walk a program's imports to prove that forbidden modules are absent. A moved module looks like a dead end, so the walk stops and the audit passes: `test_desktop_apps.aln`, `run_os_desktop_hw_test.aln`, `run_os_desktop_svc_test.aln`, `run_os_desktop_test.aln`, `run_os_keystore_test.aln`, `run_os_keystore_tpm_test.aln`, `run_os_stage1_commit_test.aln`, `run_os_vault_modularity_test.aln`, `run_aliennet_mock_test.aln` and `test_browser_modcap_data_regress.aln`. W0 switches them to the helper and makes a missing library module an error.
- **An audit that is already empty:** `run_os_vault_modularity_test.aln` tests `(stringp rd)` on the result of `xa-try`, which is a vector. So on main today it never follows an import, and its "zero vault imports" checks prove little. Fix it on its own, before M13.
- **The same conversion, but it fails loudly:** `run_aliennet_integration_test.aln`, `run_os_net_modularity_test.aln` (patched in the prototype), `run_os_fs_modularity_test.aln`, `run_os_bpk_modularity_test.aln`, `run_os_hal_modularity_test.aln`, `run_os_desktop_hw_kvm_test.aln`, `run_os_whole_access_test.aln`, `run_alienfs_desktop_sync_test.aln`, `run_alienfs_hw_storage_test.aln`, `run_pkg_test.aln`, `build_hal.aln`, `moe_deps.aln` and one showcase renderer.
- **Flat directory scans:**
  - `check-pure-aln-gpu.aln` finds `dw_gpu_engine_ptx_*` only directly in `lib/`.
  - `m10_ptx_hygiene_test.aln` reads only direct `lib/ml` files. Its floor of 75 files stays, and it must also compare the exact list.
  - `xrt-fmt-check-files` in [`xa_run_tests.aln`](../../../tools/xa_run_tests.aln) must read topic folders for `lib`, `lib/ml` and every listed package, plus `tools/scripts` subfolders.
- **Makefile:** `ALN_TOOL_LIBS` and `ALN_SERVE_LIBS` use `$(wildcard lib/*.aln)`. Add `lib/*_mods/*.aln` and `lib/ml/*_mods/*.aln`, or edits would not trigger rebuilds.
- **Change filter:** `run_touch_tests.aln:929` diffs `:(glob)lib/*.aln`. Add the topic folders.

### 6.2 Would fail, so the wave must edit them

- **Path lists in library code:** `lib/ml/runtime_build.aln` names 12 moved source files. The move tool rewrites them.
- **Built paths:** `lib/ml_mobile_$(1)_native.aln` in three Makefile rules and two scripts; `lib/db_mobile/profile_*` in eight build and test scripts; `lib/ml/cuda_dcn_tc_*` in `check_dcn_launch_mutants.aln`; `lib/ml/<name>.aln` in 15 CPU batch tests.
- **Flat copies of `lib/`:** `check-db-mobile-extraction.aln`, `lean_mutant_helpers.aln` and `run_tv_negatives.aln` copy `lib/*.aln` to a scratch tree. They must copy topic folders too.
- **Lean tools:** `run-mutants.aln` and `check-media-extraction.aln` build `lib/<name>.aln`, and `check_browser_extraction.aln` reads `lib/browser/*.aln`. Proof directories and suite names do not change.
- **Files with no `(module ...)` line:** 32 moved files, such as `ml_mobile_*_native`, `media_ffi_*`, `db_mobile/profile_*` and four JavaScript files. Commands address them by path, so the move tool updates those commands. No file imports one of them by name.
- **README rule:** `sdh-check-layout-dirs` wants a README entry for each new `lib/` folder. Skip `*_mods`, because a topic folder is not a package. One README sentence explains the rule.

### 6.3 Files that must stay at their exact path

Installed git hooks run an old `alien-run` against the newest `lib/`. That binary does not know topic folders. These 22 modules are imported by hook validators and must not move until hooks are reinstalled everywhere: `cli`, `fs_safe`, `internal_util`, `json_scan`, `macros`, `non_aln_scope`, `path`, `result`, `sh`, `sjson`, `str`, `testkit`, `verify_mutants`, `verify_mutants_guard`, three `devtools` modules, and `crypto`, `crypto_ecc_vm`, `crypto_field25519`, `crypto_hash`, `crypto_scalar25519`.

Two more reasons to stay: `acr_qos` is named in `src/`, and `common_util`, `result_io`, `json`, `os`, `bench`, `f32_math`, `math_tabs`, `swiss_map`, `codec_emit` and `image` are hubs with no family folder.

A new test fails if a hook validator imports a module from a topic folder.

### 6.4 Reviews and budgets

- **Three reviews:** no moved file loses the rule. W0 also adds the 12 crypto files that lack it today: `age`, `argon2`, `asn1`, `asn1_checked`, `bech32`, `cose_checked`, `ct`, `jwt_checked`, `noise`, `noise_pq`, `pem`, `pem_checked`. The crypto owner asked for this.
- **`size.lib.loc`:** the limit is 1,490,035. The count was 1,490,082 at the pin, 47 over, and is 1,488,876 at `d7abdc1cfa`, 1,159 under. W0 adds about 130 lines. Every other wave adds 0.
- **Subsystem budgets:** no change. `bloat.aln` already searches `lib/` recursively, so nested files keep counting.
- **`tools/size_ratchet.sexp`:** no effect. It has no entries.
- **Workload pins:** files under `bench/perf_guard` that name a moved path change their SHA-256 pin. Refresh it with a `Perf-Workload-Update:` trailer.
- **Hash pins:** 141 files that mention a moved path are pinned by hash elsewhere, 98 of them in `proof_value.lock`. Rewriting a path in a comment would break the pin for nothing.

### 6.5 The move tool

`dirsplit.py` moves files and rewrites path references. It needs these rules:

- **Leave bytes alone where the path is only a comment or a label.** The move list starts with 173 `# keep:` lines for this:
  - 129 files pinned by hash, and 5 other Lean files;
  - 27 C, header and other frozen non-Alien files;
  - 7 crypto-owned files, which the AlienNet gate does not let us edit;
  - 4 library files that print their own path into generated output. Rewriting them changed three Lean certificates;
  - 1 comment in `src/acr/xa_acr_pass.aln`.
- **Refresh 11 pins by hand.** These pinned files use a moved path in code: `perf_guard/catalog.aln`, `flash_journal_d2_manifest.json` and its design doc, `check-ml-mobile-vectors.aln`, `verify_touch_theorems.pins`, `m42_pr1_cuda_ops_test.aln` and five Python benchmark references. The regenerated Lean file of Section 5 is a twelfth. A replay with the keep list leaves exactly these 12 stale.
- **Rewrite only full paths with an extension.** Today it also turns the message `lib/regex compile failed` into `lib/text_mods/regex compile failed`.
- **Report every string that is a partial prefix of a moved path.** A scan found 29 such prefixes. 11 keep matching, and 18 do not. Most of the 18 are messages. The real rules are listed in 6.1 and 6.2.
- **Skip the move list itself.**

If it is committed, it must be pure Alien and live in `tools/reorg/`.

## 7. Waves

Names do not change, so one topic folder is a complete unit. A wave may land in several pushes, and a failed one is reverted alone. No folder exceeds 42 files.

**Common gates:** Section 5 proofs, `check_ci_coverage.aln`, `check-test-hygiene.aln`, the doc link check, `alien-fmt --check`, affected `make test-*` and `verify-*` targets, `make check-perf-guard`, `check_pre_push.aln --require-ff`, and three-family review. For each check in 6.1 that a wave touches, plant one violation at the new path and show that it fails.

**Replay:** reset to the newest main, run the tool, apply the hand patch, rerun the gates. Never resolve conflicts by hand.

"Branches" counts unmerged branches from the last three days that edit a file the wave moves. Of 389 recent branches, 44 were excluded because their diffs exceed 400 files.

### 7.1 Library waves, in order

- **W0. Lookup rule and gates (0 moves).** The helper, the five tools, the language server, Section 6 fixes, and the density gate. Everyone rebuilds tools and reinstalls hooks after it.
- **M1. Audio runtime (pilot):** 77 files, 0 branches. `emit` (23), `nodes` (22), `opus` (12), `x64` (11), `a64` (9).
- **M2. Touch and web:** 42 files, 0 branches. `touch/aot` (30), `web/compress` (5), `web/assets` (4), `web/cache` (3).
- **M3. Images:** 60 files, 1 branch. `image` (30), `webp` (23), `graphics` (7).
- **M4. Compression:** 24 files, 0 branches. `compress` (24).
- **M5. Media and sound:** 36 files, 0 branches. `media` (27), `sound` (9).
- **M6. Text and web formats:** 49 files, 4 branches. `web_text` (27), `text` (22).
- **M7. Binary formats and network data:** 38 files, 3 branches. `binary` (12), `net` (11), `ml_mobile` (10), `audit` (5).
- **M8. PTX kernels:** 69 files, 1 branch. `ptx_models` (37), `ptx_dw` (21), `ptx` (11).
- **M9. Actor runtime:** 40 files, 0 branches. `acr` (40).
- **M10. Database, warehouse, MVC:** 71 files, 5 branches. `db/acr` (11), `db/embed` (10), `dw/aql_exec` (10), `dw/gpu` (7), `mvc/adapters` (10), `mvc/auth` (6), `db_mobile/profile` (10), `db_mobile/step` (7). `dw/aql_session` stays.
- **M11. OS boot, HAL, storage:** 76 files, 1 branch. `os/hal` (32), `fs` (15), `boot` (14), `keystore` (8), `whole` (7).
- **M12. OS networking:** 92 files, 0 branches. `os/net` (39), `net_proto` (28), `net_radio` (16), `net_wl` (9).
- **M13. OS vault and desktop:** 57 files, 0 branches. `os/vault` (31), `ui` (26).
- **M14. ML CUDA:** 110 files, 0 branches. `ml/cuda_ops` (38), `cuda_recsys` (34), `cuda_rank` (25), `cuda_attn` (13).
- **M15. ML recommendation and GPU:** 99 files, 3 branches. `ml/recsys_core` (33), `ptx` (26), `gpu` (23), `recsys_serve` (17).
- **M16. ML models, serving, training:** 115 files, 0 branches. `ml/models` (37), `plan` (29), `train` (26), `serve` (23).
- **M17. Checked codecs:** 42 files, 0 branches. `checked` (42). Names stay, so no proof changes.
- **M18. Browser:** 64 files, 2 branches that together edit 29 of them. `web_v` (20), `js` (15), `web` (13), `aml` (8), `net` (5), `storage` (3).

Every folder name above ends in `_mods` on disk. After M18 the direct counts are: `lib` 100, `lib/ml` 37, `lib/os` 43, `lib/audio_rt` 40, `lib/browser` 45, `lib/touch` 38, `lib/db` 43, `lib/db_mobile` 43, `lib/mvc` 42, `lib/dw` 39, `lib/web` 42. `lib/game` is at exactly 50 today and is not planned.

**Left for Wave 3AA-1:** `inflate_stream`, `radix_sort`, `toml` and `toml_lex`. That wave is not in any branch on `origin`, so I could not read its exact list from git. These four come from its description. Recheck before M4 and M6.

### 7.2 Extra gates the owners asked for

- **M3, M17:** regenerate with `check-lean-extraction.aln --all`; `make verify-provenance`; `test_lean_extraction_gate.aln`; `proof_value.lock` in the same commit. M17 starts only after the active `--typed` migration and an explicit go from Quality.
- **M8, M14 to M16:** `check-lean-pins.aln --all --require-lean`, `audit_proof_value.aln`, `m13_lean_ml_proofs_test.aln --require-lean`, `check_dcn_{launch,wide}_{plans,mutants}.aln`. Update `lib/ml` paths in the mutant checkers and pins in the same commit. `perf_guard/catalog.aln` must count the same files. Tell ML before the first of these starts. M8 adds `dw_gpu_pure_aln_ptxas_test.aln`.
- **M9:** send the diff to the crypto owner before landing. `crypto_footgun_audit.aln` must read the same files.
- **M11:** `make test-os-hal`, `build_hal.aln`, `run_os_hal_modularity_test.aln`. Start after the HAL audit, AlienFS and vault changes land.
- **M12:** `run_os_net_modularity_test.aln` closure fixtures unchanged.
- **M18:** closure counts in `test_browser_modcap_data_regress.aln` must not rise. Compressed Wasm size for the web, full and slim profiles unchanged. On hold until the OS owner says the browser lanes are clear.

### 7.3 Benchmarks and charts, any time after W0

These are plain folders, not modules. Files that import a sibling stay with it. These moves are planned but not tried: run `pincheck.py` on each, because the keep list covers only the library waves.

- **B1. `bench/ml`:** 155 to 35. `scorecards` (39 JSON), `gpu` (38), `frontier` (34), `p1b` (9). `results.json` stays, as ML asked, and so does `_bench_common.py`.
- **B2. `bench/verify/os`:** 88 to 40. `net` (31), `ui` (17). Update the certificate paths in `rv_provenance.aln`.
- **B3. `bench/verify`** 70 to 41, `neg` (29); **`bench/alien_os`** 60 to 45, `results` (11), `reference` (4); **`bench/db`** 52 to 39, `results` (13). `rv_provenance.aln` runs from `origin/main`, so it must accept both layouts first.
- **B4. Charts:** `docs/assets/bench/ml` 100 to 36, `recsys` (44), `tabular` (20); `docs/assets/bench` 56 to 40, `data` (16). The documentation maintainer must agree, because the README links some of them.

### 7.4 Held: `ext/ml` and `ext/ml_mobile`

Of 11 `burn/rt-*` branches, 10 are already on main by patch id. Only `rt-featprep-interact` has an unmerged commit. ML must also confirm that its own waves are done before E1 to E3 start.

- **E1, E2. `ext/ml/kernels` (440):** topic folders work under any `--lib-dir` root. Every kernel build passes `--lib-dir ext/ml/kernels` once, instead of one root per folder. Keep the `ML_*_LEAVES_O` names that `rv_mk_wiring.aln` requires. Teach `check-ml-rt-size.aln` the same lookup.
- **E3. Headers (165):** move them unchanged and add `-I` flags. First give the build, `bloat.aln` (`resolve-one-include`), `pack-ptx.aln`, `check-ml-rt-size.aln` and `m10_ptx_hygiene_test.aln` one shared list of header folders.
- **E4. `ext/ml_mobile` (55):** needs its owner's agreement and `$(wildcard $(MLM_DIR)/*.h)` widened.

The file lists for E1 to E4 are not in the move list. They depend on what those branches leave behind.

### 7.5 Crypto: listed, not scheduled

67 modules and `crypto_cabi.h` belong to the crypto owner. Five are hook modules and stay. A suggestion that needs no rename: `crypto_mods` (20), `acr_tls_mods` (11), `x509_mods` (11, with ASN.1 and PEM), `acr_quic_mods` (8), `webauth_mods` (2), and 10 others. That leaves `lib/` at about 34.

v1 suggested `lib/crypto/` for everything. That was wrong: it would move 35,506 lines into `size.lib_crypto.loc`, whose budget is 14,656. With topic folders each family keeps its present prefix and budget.

### 7.6 Over 50 elsewhere, not planned here

`tools/scripts` 68, `docs` 64, `src/comp` 58, `examples/alienpic/assets/photos` 240, `examples/alien_os/unified_x64` 121, `examples/alien_os/boot_x64` 52, and the `tests/` directories owned by the test lanes.

## 8. The Final Gate: `check-dir-density`

**No table.** The limit for a directory is the larger of 50 and its own count in the comparison tree. History is the baseline, so there is no file to raise, forget or conflict on. This replaces the v1 table, which rejected its own first commit.

- **Count:** direct tracked files per directory in the candidate tree. The repository root is `.`.
- **Comparison tree:**
  - staged check: `HEAD`, using `git write-tree` on the index. With unmerged entries `write-tree` fails, and so does the check. During a merge, each parent is compared and the larger count wins;
  - push to main: the remote's current commit;
  - topic push: the merge base with `origin/main`;
  - pull request: the merged tree from `git merge-tree`, against the base branch.
- **Old branches:** a branch from before the gate, or before a split, is compared with its own merge base, so it passes unless it adds files to a full directory.
- **New or renamed directories:** the limit is 50 at once.
- **Merges:** two branches can each reach 50 and merge to 51. The second push fails.
- **Reverts:** a revert of a split needs a trailer, `Dir-Density-Revert: <split sha>`. The named commit must be on main. The limit becomes the count before that commit, so extra files still fail. The commit needs three reviews.
- **One module, one file:** fail if two files under `lib/` declare the same module.
- **No silent raise:** there is no flag, variable or number to edit. W0 adds `tools/scripts/pre_push/` to `three-llm-path-p`, so the gate's own files require three reviews.
- **New files after W0:** put a new `lib/` file in a topic folder or a package. The error message names the topic folders of that package.
- **Start in two steps:** replayed on 682 commits on main since 2026-12-22, the rule would have rejected 130 (19%), mostly in `ext/ml/kernels`, `tests/multi_target`, `tests/ml/ffi` and `lib`. So from W0 it blocks any directory that is at or under 50, and only warns for the ones still over. One reviewed line makes it blocking everywhere after the last split.
- **Placement:** [`check_pre_push.aln`](../../../tools/scripts/check_pre_push.aln) has 4 lines left under its 3,000-line cap. The engine is a separate script, `tools/scripts/pre_push/dir_density.aln`, run from the trusted archive, as the CI coverage engine already is. There is no new import, so the legacy hook self-test, which archives only `lib` and `check_pre_push.aln`, still passes. If the trusted copy lacks the engine, the check prints `PENDING`.
- **Pure-move format exception:** Core and Quality approved skipping the format check for a file that is byte-identical to one deleted in the same commit. It goes in the same folder, matches one to one, and has negative tests for a one-byte edit and for two copies of one deletion.

A model of the rule passes 16 cases on real git repositories: first commit, old branches, two branches that merge to 51, regrowth after a split, plain and marked reverts, a revert with an extra file, staged deletion, a renamed full directory, a path with a space, and an unmerged index.

## 9. Decisions That Need an Owner

Owners approved parts of v1. The recommendation changed, so these need a new answer.

1. **Library lead (Core):** approve topic folders and the `_mods` suffix. This replaces the approval for renaming without aliases.
2. **Everyone with a checkout:** agree on a date to rebuild tools and reinstall hooks after W0. Without that, moved modules are not found.
3. **Quality:** approve the table-free gate, its two-step start, and the revert trailer. Confirm when M17 may start.
4. **ML:** confirm the `lib/ml` folders (contents as in v1, new folder names), who owns `ptx_dw`, and when E1 to E3 may start.
5. **OS and browser:** confirm M11 to M13 and M18 with the new folder names. The audits in 6.1 are yours to review.
6. **Crypto:** accept or change the suggestion in 7.5. Review the M9 diff.
7. **Documentation:** approve one README sentence on topic folders, and the chart paths in B4.
8. **`alien-sci` and private users:** no import changes. Rebuild the tools when updating past M1.

## 10. Response to the v1 Reviews

Finding numbers are from the three round 1 reviews.

**neon**

- **C1, Lean output changes under renaming:** correct. Not applicable now, because no name changes. Zero drift is measured, not assumed (Section 5).
- **C2, the four-layer proof is unsound:** correct. Dropped. The proof is now byte-identical binaries from unmodified source.
- **H1, import rewriting corrupts macros, fixtures and generators:** not applicable. No import, symbol or string that names a module is rewritten.
- **H2, checks that cover less:** fixed in 6.1, 6.2, 6.4 and 7.4. The name-pattern checks need no change. `size.lib_ml.loc` already recurses.
- **H3, the gate rejects old branches, and staged mode and pull requests are undefined:** fixed in Section 8.
- **H4, `lib/crypto/` breaks its budget:** correct. Fixed in 7.5.
- **M1, private users not measured, and no single migration step:** no import breaks. The remaining cost is one tool rebuild (Section 9).
- **M2, README lockstep, large waves, no list or collision check:** fixed in 6.2, Section 7 and the move list. Paths are unique, and no module name appears twice in a package.
- **L1, counting terms and the root key:** fixed in Section 8.
- **L2, struct tag count mixed `.aln` and `.lean`:** not applicable.
- **Q1:** `aql_session.aln` stays. **Q2:** no import of a private user changes.

**opus**

- **H1, stored migration checksums:** correct and reproduced. Not applicable now; the old database opens (Section 5).
- **H2, checks that match partial names:** names do not change, so those checks keep working. The path-based ones are in 6.1.
- **M1, reversed comparison hides wrong strings:** fixed. Nothing is reversed.
- **M2, a new file name shadows a root module:** fixed. File names do not change. Each moved file was also type-checked as an entry (Section 5).
- **M3, the gate rejects its first commit:** fixed. No table.
- **M4, a wave cannot be reverted:** fixed with the revert trailer.
- **M5, wasm size changes:** not applicable. Output is identical.
- **M6, the name list is missing:** fixed. The path list is committed.
- **L1, `burn/rt-*` is nearly landed:** correct. Fixed in 7.4.
- **L2, growth stops at W0:** fixed in Section 8.
- **L3, option b undersold:** fixed in Section 4.

**astra**

- **C1, changed answers with equal binary size:** correct and reproduced, for both programs. Not applicable now; both binaries are byte-identical.
- **H1, lexical and inline-module capture:** not applicable. No symbol is rewritten.
- **H2, contradictory string rules:** not applicable for module names. Path strings are covered in 6.5.
- **H3, waves need edits to crypto files:** resolved. No import changes. Comment edits in seven crypto-owned files are skipped (6.5).
- **H4, AlienNet checks lose their subject:** fixed. The audit is patched and run (Section 5).
- **H5, Lean manifest and mutant tools reject dotted names:** the grammar stays, because names stay. The path lookups are in 3 and 6.2.
- **H6, a new import breaks the legacy hook test:** fixed. The engine is a separate archived script.
- **H7, ML hygiene covers less:** fixed in 6.1, with an exact list and the floor.
- **M1, `-I` flags do not repair the include scanner:** accepted. Precondition of E3.
- **M2, M3, table start-up, `--tighten` and reused slack:** fixed. No table.
- **M4, the crypto budget:** correct. Fixed in 7.5.
