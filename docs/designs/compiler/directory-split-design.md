# Library Directory Split: 50 Files per Directory

Status: draft v1, awaiting design review.

Every directory should hold at most 50 direct tracked files. This design covers `lib/`, `ext/` and `bench/`. No file moves until it is approved.

Evidence is pinned to `c8680d1e38` unless a line says otherwise. Trials ran in a scratch clone and are not committed.

## 1. Decisions

- **Rename modules and rewrite every import (option a).** No alias, forwarding module or extra library root. This is what the 18 earlier package moves did, and it needs no `src/` edit.
- **Prefer turning an underscore into a dot.** `os.net_tcp` becomes `os.net.tcp`, in `lib/os/net/tcp.aln`. The name keeps its length, and `alien-lean` emits the same identifier, so proofs do not change.
- **Keep 28 hub modules at the `lib/` root.** They carry 8,715 of 11,552 root import lines (75%). Moving the other 359 unheld modules touches only 1,871 lines.
- **Land the gates first (wave W0).** Several checks would otherwise pass while checking less.
- **`lib/` cannot reach 50 without the crypto owner.** The unscheduled crypto and TLS modules alone number 67. After every wave here the root holds 99 files.
- **No `src/` change is needed**, provided `acr_qos` and `macros` stay at the root.

## 2. What the Earlier Moves Teach

Eighteen commits on 2026-12-22 and 2026-12-23 moved root families into packages, including `acc1adf7bf` (268 files to `lib/os/`), `a579c7d92f` (34 to `lib/data/`) and `0c98446ca4` (32 to `lib/store/`).

- **Old names:** removed in the same commit, with "zero legacy alias shims". An old import fails with `Module error: module 'x' not found in E or lib`.
- **What broke outside:** `alien-sci` needed two repair commits, `dc62486` (optimizers now in `num.*`) and `d8fbbd9` (`devtools.prop`).
- **What needed hand work inside:**
  - struct tags: 890 `__struct_os_x/` literals in the OS move alone;
  - module lists in test runners, dependency-closure fixtures and `--opt-notes-fn` targets;
  - benchmark harnesses that compare against an older revision, which must accept both layouts;
  - formatter coverage, because the package list in [`xa_run_tests.aln`](../../../tools/xa_run_tests.aln) is explicit.
- **What needed a preparatory commit:** `39fdf68fb7` taught the validators both layouts before the OS move. `check_pre_push.aln` runs validators from `origin/main`, so they must understand the new paths before the move lands.
- **Line cost:** `lib/` grew by 3 to 24 lines per move.

## 3. Options Compared

### 3.1 Option a: rename and rewrite (recommended)

- **Breaks:** outside code that imports a moved name. Of 2,145 core imports in `alien-sci` at `d8fbbd9`, this plan breaks 16: 13 of `raster_math`, 2 of `png`, 1 of `san_probe`. Keeping `math_tabs` at the root avoids another 55.
- **Costs:** 8,263 import lines for 1,162 `lib/` files, plus about 6,100 path literals that the move tool rewrites.
- **Trial of two waves:** every importing file gave the same type-check result as before.
  - Image (52 files): 117 importing files checked, 106 pass in both trees, 11 fail in both, 0 differ.
  - Audio (76 files): 112 checked, 111 pass in both, 1 fails in both, 0 differ.
  - The import rewrite changed 971 lines in place, for a net change of 0 lines. The formatter found no new differences.
- **`src/`:** none.

### 3.2 Option b: map old names to new files

A map such as `png_decode -> image/png_decode.aln` lets a moved file keep its old `(module ...)` name.

- **Breaks:** little at first. Module names stay, so binaries and proofs stay.
- **Costs:**
  - The rule that a path is a module name is implemented separately in `alien` ([`xac-find-mod-file-prepped`](../../../tools/alien_cli/xa_cli_bundle.aln)), `alien-run` ([`xar-find-mod-file-prepped`](../../../tools/run/xa_run_core.aln)), `alien-opt`, `alien-tv`, `alien-mvc` and the language server.
  - Another 23 files convert dots to slashes themselves, mostly OS audits.
  - The map becomes a permanent second source of truth that every reader must consult.
- **`src/`:** none, but it changes six tools. It is a workable fallback if outside compatibility outweighs simplicity.

### 3.3 Option c: search subfolders through extra roots

Files move, names stay, and each command passes one more `--lib-dir` per folder.

- **Works in principle:** three programs built with an extra root were byte-identical to the originals.
- **Breaks:** any command that lacks the new flag. The repository has 6,136 lines that pass `--lib-dir`, and 1,411 scripts start with `#!/usr/bin/env alien-run`, which adds only `<repo>/lib`. Installed toolchains also default to one root.
- **Costs:**
  - About 45 roots, or new default-root logic in two tools.
  - `--stdlib-cache` is bypassed ([`xac-sc-multi-root-bypass`](../../../tools/alien_cli/xa_cli_compile_b.aln)). This matters less than expected: on a small program a warm cache took 0.31 s and the bypass 0.19 s.
  - Lookup time is not a concern. With 41 roots, expansion of a large test stayed at 1.2 to 1.4 s.
- **`src/`:** none. Rejected for `lib/`, but suitable for `ext/ml/kernels`, which is private and built by few commands (Section 7.3).

### 3.4 Option d: forwarding modules

- **Does not work:** a module can only export what it defines. `(module png (export png-encode) (import image.png :as n))` fails with `exported symbol png-encode is not defined in module png`.
- Wrapping each function compiles, but types cannot be forwarded: `symbol pngdecoded is not exported by module png`.
- It also leaves the file count unchanged. Real re-exports would need a `src/` change.

## 4. Modules That Stay at the Root

The rule: at least 50 import lines, a name the toolchain hardcodes, the base of a family that has its own folder, or a small helper that proofs, tools or `alien-sci` build on.

- **Core:** `result` (2,267 import lines), `str` (2,040), `sh` (1,919), `sjson` (450), `common_util` (368), `json` (174), `json_scan` (59), `internal_util` (72), `macros` (58), `cli` (57), `testkit` (156), `bench` (55), `path` (17), `fs_safe` (34), `result_io` (1).
- **Family bases:** `ptx_emit_cabi` (329), `acr_net` (264), `acr_supervisor` (104), `acr_http` (52), `image` (97), `image_codec` (50), `deflate` (68), `os` (8).
- **Hardcoded:** `acr_qos`. [`xa_acr_driver.aln`](../../../src/acr/xa_acr_driver.aln) matches `(module acr_qos ...)` by name, so moving it needs a `src/` edit. `macros` is named in `xa_comp_newtype.aln`.
- **Proof bases and `alien-sci`:** `swiss_map`, `f32_math`, `codec_emit`, `math_tabs`.
- **Not modules:** `README.md`, `SCRIPTING.md`, `FDLIBM-NOTICE.txt`.

That is 31 files. It leaves 19 places under the cap for crypto entry points.

## 5. The Import Rewrite

`dirsplit.py` rewrites paths. A second pass must rewrite names. It reads the same move list and prints every match it does not change.

- **Imports:** rewrite `(import old` everywhere, including comments, strings and Markdown, because tests generate programs. Keep `:as` and `:only` text. Tokenized source has 11,552 root import lines in 5,031 files. A plain text search finds 12,384, because it also counts strings and comments.
- **Module headers:** rewrite `(module old` only in the moved file.
- **Aliases:** nearly all root imports use `:as`, so their call sites do not change. Only 173 of the 11,552 are unaliased.
- **Qualified names without an alias:** rewrite `old/name` when `old` is a moved module and not a local alias. Aliases win: many files import `store.sql :as sql`.
- **Macros:** exported macro names do not change. Their templates often spell the module's own full name, such as `web.cache_http/...`, and must be rewritten even though the file does not import itself. The trial tool flagged 23 such sites across all waves.
- **Struct tags:** rewrite `__struct_old/`. The waves contain about 680 of them.
- **Module names inside strings:** never rewrite automatically. `"png"` can be a module or a file format. The tool lists each one, and the author classifies it. Expect about 5,000 to review, led by OS boot/HAL/FS (1,051) and OS networking (973).
- **Generated files:** regenerate with their own commands. Do not edit `docs/rendered/**`, chart SVGs or emitted PTX headers by hand.
- **Lean extraction:**
  - Update the 53 `*_roots.txt` files, the watched paths in [`check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln), and the `.pins` files.
  - Regenerate extracted files and require zero drift for underscore-to-dot renames.
  - Other renames change Lean identifiers. The same substitution then applies to handwritten proofs, which must be checked with Lean again.

The tool must be pure Alien if it is committed. It belongs in a new `tools/reorg/`, next to a machine-readable old-to-new name list that outside users can run on their own code.

### Proving a move changes nothing

Binaries are not byte-identical after a rename, for two reasons:

- names of functions and structs are stored in the binary;
- [`xa-data-str-hash`](../../../src/comp/xa_comp_mac_struct.aln) derives each data type's tag number from its qualified name.

So the proof has layers:

1. **Source:** reverse the rename on the new file and compare with the old one. They must be byte-identical, except for listed hand edits.
2. **AIR:** emit AIR-H and AIR-L before and after, reverse the names, and compare line by line. The only allowed difference is one consistent one-to-one mapping of type tags and name lengths. In the image trial, 17 of 24 sampled programs could be compiled this way, and all 17 matched. The other 7 do not emit AIR for the host in either tree.
3. **Binary:** programs that import nothing moved must be byte-identical. With an underscore-to-dot rename, size must also be identical. The PNG trial changed about 570 bytes out of 1.9 MB, with no size change.
4. **Tests:** the list of tests each runner executes must be equal before and after, once mapped through the move list. A green exit code is not enough.

One visible change remains: printing a raw data value shows its tag number, so stored transcripts can change. The data move already met this.

## 6. Paths, Globs and Budgets

### 6.1 Checks that would pass while checking less

- **Makefile:** `ALN_TOOL_LIBS` uses `$(wildcard lib/*.aln)` and `ALN_SERVE_LIBS` uses `$(wildcard lib/*.aln lib/ml/*.aln)`. Moved files would stop triggering rebuilds, which leaves stale binaries and no error. `ML_KERNEL_ALN_SRCS`, `ML_RT_HEADERS` and the packed-PTX rule have the same problem under `ext/ml`. W0 replaces the `lib/` ones with a recursive list.
- **Built paths:** the Makefile builds `lib/ml_mobile_$(1)_native.aln` and `lib/ml_mobile_$${u}_native.aln`, which no path rewrite can see.
- **Formatter:** `xrt-fmt-check-files` lists directories without recursing. Files in `lib/ml/cuda/` would leave the check. W0 makes it recursive.
- **PTX packing:** `pack-ptx.aln` reads `ext/ml` with a flat `sys-readdir`, so headers in subfolders would not be packed.
- **Cache prebuild:** `xal-sc-prebuild-stdlib-mode` names 10 root files and skips missing ones silently. Five of them are crypto files.
- **Crypto audit:** `crypto_footgun_audit.aln` and `run_os_net_modularity_test.aln` select files by prefixes such as `lib/acr_`. The crypto owner must review those lines.

### 6.2 Files that must still require three reviews

`three-llm-path-p` in [`check_pre_push.aln`](../../../tools/scripts/check_pre_push.aln) matches path prefixes. This plan would drop 19 files out of it:

- 11 files `lib/db/acr_*`: add `lib/db/acr/`;
- 6 files `lib/mvc/auth_*`: add `lib/mvc/auth/`;
- `lib/browser/net_tab_access.aln`: add `lib/browser/net/tab_access`;
- `lib/non_aln_scope.aln`: add `lib/devtools/non_aln_scope.aln`.

W0 adds the new prefixes and keeps the old ones. `lib/acr/` is already listed, and the `lib/os/` rules match both `_vault` and `/vault`, so those moves lose nothing. Every wave then runs the old and new path of each file through the function and fails if a file loses the requirement.

Separately, 12 crypto-owned root files do not require three reviews today: `age`, `argon2`, `asn1`, `asn1_checked`, `bech32`, `cose_checked`, `ct`, `jwt_checked`, `noise`, `noise_pq`, `pem`, `pem_checked`. That gap exists already and needs an owner decision.

### 6.3 Budgets

- **`tools/size_ratchet.sexp`:** no effect. It has no entries.
- **`size.lib.loc`:** the budget is 1,460,819 with a 2% tolerance, so the limit is 1,490,035.
  - At `c8680d1e38` the count was 1,492,503, which is 2,468 over.
  - At `c0c643cb43` it is 1,489,473, which is 562 under. Recheck it before each wave.
  - The rewrite adds 0 lines. Past moves added 3 to 24 lines to `lib/` through hand edits. Each wave here must add 0.
- **Subsystem budgets:** no wave moves lines between them. That is why the mobile ML entry files go to `lib/native/` and not `lib/ml_mobile/`, whose budget has no room for 3,990 more lines.
- **Binary size:** names that grow make binaries grow. The single-codec objects grew by 32 to 136 bytes, within their 4,096-byte limit.
- **Workload pins:** `bench/perf_guard` files that import a moved module change their SHA-256 pin in `budgets.json`. Refresh it with a `Perf-Workload-Update:` trailer. This affects W10, W11, W12 and W21.
- **Performance catalog:** it hardcodes 7 moved paths: four `media_ffi_*`, two `db_mobile/profile_*` and `non_aln_scope`.

### 6.4 The freeze on non-Alien files

`check_pre_push.aln` accepts a moved `.h`, `.c` or `.js` file only when its content is unchanged. A header cannot move and have its `#include` lines edited in the same push. Header moves must therefore be pure renames, with new `-I` flags.

## 7. Waves

Common gates for every wave:

- the move list check, and the four proof layers of Section 5;
- `check_ci_coverage.aln`, `check-test-hygiene.aln`, the doc link check and `alien-fmt --check`;
- the affected `make test-*` and `make verify-*` targets, `make check-perf-guard`, and `check_pre_push.aln --require-ff`;
- three-family review.

To replay on a moved main: reset to it, run both tools, apply the hand patch, and rerun the gates. Never resolve conflicts by hand.

"Branches" below counts branches with commits in the last three days that edit a file the wave moves. There were 402 recent branches. Of the 151 that are unmerged, 40 were excluded because their diffs cover more than 400 files each and say nothing about overlap. Start after the test-directory lanes land, because both rewrite the same test files.

### 7.1 Library waves, in order

- **W0. Gates and tools (0 moves).** Section 6.1 fixes, Section 6.2 prefixes, the rewrite tool, the density gate, and validators that accept both layouts. Put the new code under `tools/`, because `lib/` has no line budget to spare.
- **W1. Audio runtime (pilot):** 76 files, 433 import lines, 0 branches. Creates `lib/audio_rt/` `emit` (23), `nodes` (22), `opus` (11), `x64` (11), `a64` (9); 41 stay. Type-checked in the trial. Gates: `test-audio-rt`, `verify-audio-rt`.
- **W2. Touch:** 30 files, 112 lines, 0 branches. `lib/touch/aot` (30); 38 stay.
- **W3. Data warehouse:** 17 files, 119 lines, 1 branch. `lib/dw/aql` (10), `lib/dw/gpu` (7); 39 stay.
- **W4. Database:** 21 files, 84 lines, 2 branches. `lib/db/acr` (11), `lib/db/embed` (10); 43 stay. Security paths.
- **W5. Mobile database:** 17 files, 77 lines, 3 branches. `lib/db_mobile/profile` (10), `step` (7); 43 stay.
- **W6. MVC:** 16 files, 81 lines, 1 branch. `lib/mvc/adapters` (10), `auth` (6); 42 stay. Security paths.
- **W7. Web:** 12 files, 61 lines, 0 branches. `lib/web/compress` (5), `assets` (4), `cache` (3); 42 stay.
- **W8. PTX kernels:** 68 files, 138 lines, 1 branch. New `lib/ptx` (10) with `dw` (21), `diffusion` (11), `vlm` (11), `train` (8), `audio` (7). Root: 458 to 390. Gate: `verify-ptx-repro.aln` output is byte-identical.
- **W9. Compression:** 24 files, 146 lines, 0 branches. `lib/compress` 20 to 44. Root 366. About 1,400 Lean references.
- **W10. Text and documents:** 47 files, 272 lines, 4 branches. `lib/text` 31 to 43, `lib/doc` 14 to 23, `lib/jtools` 10 to 15, new `lib/markup` (11), `lib/tokenize` (10). Root 319.
- **W11. Images:** 52 files, 346 lines, 0 branches. New `lib/image` (29), `lib/image/webp` (23). Root 267. Type-checked and AIR-sampled in the trial. About 1,200 Lean references.
- **W12. Media:** 45 files, 376 lines, 2 branches. New `lib/media` (36), `lib/graphics` (9). Root 222.
- **W13. Formats, network and tooling:** 44 files, 264 lines, 5 branches. New `lib/binary` (12), `lib/native` (10), `lib/net` (5); `lib/devtools` 16 to 24, `lib/data` 35 to 40, `lib/qr` 6 to 8, and one each to `lib/num` and `lib/store`. Root 178. Edits 4 crypto-held files' import lines.
- **W14. Actor runtime:** 37 files, 230 lines, 0 branches. New `lib/acr` (37). Root 141. Edits the crypto audit.
- **W15. OS boot, HAL, storage:** 76 files, 677 lines, 0 branches. `lib/os` `hal` (32), `fs` (15), `boot` (14), `keystore` (8), `whole` (7).
- **W16. OS networking:** 92 files, 1,157 lines, 0 branches. `lib/os/net` (47) with ten subfolders of 2 to 9.
- **W17. OS desktop and vault:** 57 files, 418 lines, 0 branches. `lib/os/vault` (31), `ui` (26); 43 stay in `lib/os`.
- **W18. ML CUDA:** 110 files, 836 lines, 0 branches. `lib/ml/cuda` (13) with `ops` (38), `recsys` (34), `rank` (25).
- **W19. ML recommendation and GPU:** 99 files, 800 lines, 3 branches. `lib/ml/recsys` (33), `recsys/serve` (17), `gpu` (23), `gpu/ptx` (26).
- **W20. ML models, serving, training:** 115 files, 1,002 lines, 0 branches. `lib/ml/models` (37), `plan` (29), `train` (26), `serve` (23); 37 stay in `lib/ml`.
- **W21. Browser:** 65 files, 535 lines, 2 branches that together edit 29 `lib/browser` files. `web` (33), `js` (15), `aml` (8), `net` (6), `storage` (3); 44 stay. Wait for the rendering-parity branches.
- **W22. Checked codecs:** 42 files, 99 lines, 0 branches. New `lib/checked`, so `png_checked` becomes `checked.png`. Root 99. Last, because it is the most expensive to prove: about 66,000 Lean references in 82 files, and `104df6ccb9` is still changing these proofs.

All OS moves are underscore-to-dot, so the 19,500 Lean references to `os_*` names stay valid. An extraction of `os.boot_sm` under both names was identical. For `png_checked`, swapping the name changed 183 of 439 lines, and all matched after reversing the swap.

`lib/os/net` ends at 47 and `lib/game` is at exactly 50 today. Neither has much room for new files.

### 7.2 Benchmark and asset waves, any time after W0

- **B1. `bench/ml`:** 155 to 32. `scorecards` (40 JSON), `gpu` (38), `frontier` (33), `ptx` (12). Four top-level Python files import the sibling `_bench_common.py`. It must stay, because 52 scripts in subfolders already find it there.
- **B2. `bench/verify/os`:** 88 to 43. `net` (30), `ui` (15). Lean imports use module names, not paths. Three-family review still applies.
- **B3. `bench/verify`, `bench/alien_os`, `bench/db`:** 29 negative fixtures to `neg`, 21 files to `fs`, `hal` and `net`, and 14 JSON files to `results`. `bench/verify` had 60 files at the pin and has 70 now, so it ends at 41. The others end at 39 and 38.
- **B4. Chart SVGs:** `docs/assets/bench/ml` 100 to 36 with `recsys` (44) and `tabular` (20). `docs/assets/bench` 56 to 38. The generators own these paths, and the root README links to some of them, so the documentation maintainer must agree.

### 7.3 Blocked: `ext/ml` and `ext/ml_mobile`

Ten `burn/rt-*` branches have commits from 2026-12-24. All of them edit both `ext/ml/*.h` and `ext/ml/kernels/*_leaves.aln`, and four edit the Makefile. Together they touch 37 files under `ext/ml`. These waves start only after those branches land or are abandoned.

- **E1. Kernel emitters:** about 285 files, into folders by subject. Names stay flat, and the build passes one extra root per folder (option c). Of 497 internal imports, 213 cross the proposed folders, and 92 of those are `emit_ptx_common`. Shared helpers stay in `ext/ml/kernels`.
- **E2. Kernel leaves:** about 150 files, in at least four folders. Choose the folders after the branches land.
- **E3. Headers:** 165 headers as pure renames with `-I` flags. `pack-ptx.aln` must recurse first.
- **E4. `ext/ml_mobile`:** 54 to 44, by moving 10 operator files to `ops`. Two active branches edit 4 files there.

### 7.4 Crypto: listed, not scheduled

67 modules and `crypto_cabi.h` belong to the crypto owner:

- `crypto` and 24 `crypto_*`; `x509` and 6 `x509_*`; `asn1`, `asn1_checked`, `pem`, `pem_checked`, `noise`, `noise_pq`, `age`, `argon2`, `bech32`, `ct`; `webauth`, `webauth_jwks`;
- 9 `acr_tls*`, 8 `acr_quic*`, `acr_grpc_tls`, `acr_http_tls_buf`;
- `cose_checked`, `jwt_checked`, `ssh_checked`, `tls13_checked`. The first three are a judgment call.

To bring the root to 50, at least 49 of these 68 files must move. For the working target of 44, it is 55. `lib/crypto/` fits the existing security prefix and line budget. It would need subfolders of its own.

### 7.5 Over 50 elsewhere, not planned here

- `examples/alienpic/assets/photos` 240, `examples/alien_os/unified_x64` 121, `examples/alien_os/boot_x64` 52
- `tools/scripts` 67, `docs` 64, `src/comp` 58
- 61 directories under `tests/`, owned by the test lanes

## 8. The Final Gate: `check-dir-density`

- **Count:** direct entries per directory from `git ls-tree -r -z <head>`, or from the index in staged mode. Every tracked entry counts, and there are no exemptions by file type. Untracked files do not count.
- **Baseline:** `tools/dir_density.sexp`, sorted, one `("path" count)` per line. It starts with today's 88 directories.
- **Limit:** for each directory, the smallest of:
  - the entry in the pushed table, or 50 if there is none;
  - the entry in the table on the comparison commit, or 50 if there is none;
  - the larger of 50 and the directory's actual count on the comparison commit.
- **Why three values:** the table lets CI check `main` on its own. The older table stops a push from editing its own limit. The actual count stops slack: if a directory falls from 88 to 70, it cannot return to 88 even if nobody updated the table.
- **Comparison commit:** `origin/main` for a push to main, and the merge base for a topic push, so an old branch is not blamed for splits it has not merged.
- **New directories:** the limit is 50 from the first commit. Renaming an oversized directory creates a new path, so it must be split.
- **Merges:** check the merged tree. Two branches can each add the 50th file and merge to 51. The later push fails and moves one file.
- **After a split, old branches:** Git follows a moved file, but a new file added to a directory that still exists stays there. The gate then fails on main with the name of the directory.
- **Table errors that fail:** missing or unreadable table, duplicate or unsorted entries, an entry for a missing directory, an entry of 50 or less, a new entry, a raised entry.
- **No silent raise:** there is no environment variable, flag or trailer. The table, the gate module and `check_pre_push.aln` all require three reviews, and deleting the table fails, as it does for the CI coverage allowlist.
- **Lowering:** `--tighten` rewrites each entry to the smaller of its value and the real count. Use it after a merge conflict too.
- **Placement:** the logic goes in `tools/scripts/gates/dir_density.aln`, imported as `gates.dir_density`. `check_pre_push.aln` has 163 lines left under its 3,000-line cap, so it gets only the call. The pre-commit, pre-push and CI paths all use it.
- **Tests:** 50 passes and 51 fails; a grandfathered directory may shrink or stay but not grow; a new directory at 51; a raised or added entry; slack that is reused; a renamed oversized directory; two branches that merge to 51; staged deletions; a path with spaces; a deleted table.

## 9. Decisions That Need an Owner

1. **Library lead:** approve breaking old names without aliases, as before, and publish the name list for outside users.
2. **Crypto owner:** schedule the 49 or more root files, decide who owns `cose`, `jwt` and `ssh`, close the three-review gap in Section 6.2, and review the edits to the crypto audits.
3. **ML owners:** approve the `lib/ml` folders (W18 to W20) and name the point at which the `ext/ml` waves may start.
4. **OS and browser owners:** approve W15 to W17 and W21.
5. **Proof owners:** confirm that W22 is worth re-checking 42 proof suites. The alternative is to leave the checked codecs at the root, which then cannot reach 50.
6. **Documentation maintainer:** approve one README link for each new top-level `lib/` folder, which the layout check requires, and the chart paths in B4.
7. **Budget owner:** decide what happens if `size.lib.loc` is over its limit when a wave is ready.

## 10. Limits of This Evidence

- Two of the 22 library waves were tried. Both were type-checked, and only the image wave had a sample of AIR comparisons. No test suites, Lean checks or performance runs were done for either.
- Import counts for later waves come from a scan. The active-branch counts will change.
- `--stdlib-cache` rejected one PNG test on unmodified main with `cross-unit interface of 8 uses Wave-T21 records without the t21 marker`. That failure is separate from this plan.
- Private consumers of these modules were not measured.
