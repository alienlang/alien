# Library Directory Split: 50 Files per Directory

Status: draft v6. All three round 4 reviews approve this design, and the five owners approved it on condition of three approvals. v6 records the round 4 fixes to W0 (Section 10) and the density gate, which has landed.

Every directory should hold at most 50 direct tracked files. This design covers `lib/`, `ext/`, `bench/` and `docs/assets/bench/`. No file moves until it is approved.

Evidence marked *v6* comes from the final W0 code, branch `reorg/dirsplit-w0-v3` on `b19e353886`. *v3* to *v5* mark earlier W0 code. Other evidence is from the v2 prototype at `55d933038a`. Moved trees were scratch checkouts and are not committed.

## 1. Decisions

- **Move files, keep every module name.** A package may group files into *topic folders* whose name ends in `_mods`. Module `png_decode` moves from `lib/png_decode.aln` to `lib/image_mods/png_decode.aln`. Its name, its `(module ...)` line and every import stay the same.
- **A library root must opt in.** Topic folders exist only in a root that holds the marker file `TOPIC-FOLDERS`. No other `--lib-dir` changes meaning.
- **One lookup, used by every tool and audit.** `devtools.mod_path` (`lib/devtools/mod_path.aln`, on the W0 branch) returns found, absent, ambiguous, refused or I/O error. Five tools, the language server and the repository's own audits call it.
- **No rename, no alias, no map file, and no `src/` change.**
- **The first wave (W0) moves nothing.** It lands the lookup, the trusted checks that accept both layouts, and the checks that would otherwise read fewer files.
- **`lib/` reaches 50 only when the crypto owner moves files too.** After every wave here the root holds 96 files: 68 crypto files and 28 that stay.

The complete old-to-new list is [`directory-split-moves.tsv`](directory-split-moves.tsv): wave, old path, new path. It has 1,170 library rows and 200 benchmark and chart rows. No module is renamed, so there is no name list. The 13 files of Wave 3AA-1, which is on hold, are included and keep their names.

## 2. Why v1 Was Wrong

v1 proposed renaming modules, for example `os.net_tcp` to `os.net.tcp`. The reviews found three failures. I rebuilt each as a real program against `lib/`:

- **A program can change its answer.** Type tags come from the module name. With `web.cache_http` renamed, `(mod (at (c/CacheShared) 0) 7)` returns 1 instead of 3. Both binaries are 109,920 bytes.
- **A type nobody moved can change.** Renaming only `os.net_abi` changes the tag of `db_mobile.query`'s `QPredTrue` from 1923624 to 1923688.
- **An app can refuse its own database.** A migration stores a hash of its expanded source. With `mvc.auth_flows` renamed, the checksum changes from `d6ede2a6` to `7e9603ea`, and startup fails with `migration checksum drift on version 1`.

Keeping names removes the cause of all three, instead of adding a proof step for each.

## 3. The Lookup

### Rule

- **Marker.** A root opts in with a regular file `TOPIC-FOLDERS` whose first line is `alien-topic-folders 1`. A linked, unreadable or unknown marker stops the search. A marker is one small file; a generated inventory would conflict on every move.
- **Entry directory first, by exact path only.** It never has topic folders, even with a marker.
- **Then every library root, in order.** In each root the exact path wins. If it is absent and the root opted in, the tool looks for the same file name in the topic folders of that package. Folders do not nest.
- **Names are lowercase and portable.** A topic is a lowercase letter followed by lowercase letters, digits or `_`, then `_mods`. Any other name ending in `_mods` is refused in an opted-in root, so a shell glob and the lookup always see the same folders. In this repository, module files and all folders below `lib/` must also have lowercase names: on macOS and Windows, `M.aln` answers for module `m`, while Linux ignores it. The trusted check refuses an uppercase letter there. Other files, such as `README.md`, are free, and hidden files are ignored.
- **The first hit wins, but any stop in any root ends the search.** Stops are:
  - *ambiguous:* two topic folders of a package hold the same file name;
  - *refused:* a link, or something that is not a regular file or a real directory, on the way to the module; or a topic folder that is not a real directory;
  - *I/O error:* anything that cannot be read or listed.
- **Later roots count too, with two limits.** An ambiguity or a link in a later root is fatal even after an earlier hit, as links already were in the compiler. But the first match wins, so a later file that exists and cannot be *read* is not an error: only the winning file is opened. And a module found in the entry directory ends the search before any library root is looked at.
- **The lookup never reads a module.** After it returns a file, each tool checks the `(module ...)` form with its own reader, exactly as for an exact path. So uppercase, comments, spaces and several modules in one file behave the same in both places, and a wrong header is an error that names the file. There is no second header parser to keep in step.
- **Copies.** For the lookup alone, an exact file wins over a copy in a topic folder. The repository does not allow such copies: the trusted extraction check and the full extraction run fail when a module has two files (6.3). That check does not depend on the density gate.
- **One place for the extension.** Typed Alien-S files will be renamed from `.aln` to `.als` by separate work. W0 does not add that lookup. The extension is one constant in `mod_path.aln`, and two files of one module are compared by module, so `m.aln` beside `m.als` must count as a duplicate when the second extension is added there.

**One stricter case for exact paths:** an unreadable directory used to count as "not found", so a later root could answer. It is now an I/O error. A test in `m39_moe_cuda_pure_aln` recorded the old behaviour as a known gap and now requires the stop.

### Cost

A search lists each package once, on the first module it does not find at the exact path. The index lives in a value that the caller threads through one invocation. A daemon request and one language server message each start a new one. The language server also remembers loaded modules, keyed by the folder of the importing document and the library root. The tests check both halves.

*v5*, warm `alien-run`, 160 imports, median of 41 runs on a busy host:

- exact paths: 7.9 to 8.1 ms with the tools of main, 8.3 ms now;
- 1 topic folder: 8.6 ms. 20: 9.3 ms. 80: 10.2 ms.
- **Budget:** at 160 imports, at most 1.5 times the exact-path time with 20 folders and 2 times with 80. The number of directory listings must be one per topic folder plus one per package. `lib/` ends with 22 root folders.

### Who uses it

- **Tools:** `alien`, `alien-run`, `alien-opt`, `alien-tv`, `alien-mvc`, and `run-load` in [`alien-lsp.aln`](../../../tools/scripts/alien-lsp.aln). v2 named the wrong function for the language server.
- **`alien-opt`** used to keep a program unchanged when an import was unreadable, linked or ambiguous. It now stops with the error. It also resolves the lowercase name, as the compiler does.
- **`alien-tv`:** the helper joins the pinned trusted closure. The strict closure check also failed on main, because `lib/testkit.aln` was still pinned but no longer imported. W0 removes that pin.
- **Audits and harnesses** call small functions that raise on a stop and follow the same rules: `module-file` (name to file), `locate` (repository path to the place it has today), `package-files` (a package with its topic folders) and `library-files` (the whole library, one file per module). They need the marker, refuse links, and report listing errors.
- **Path to name:** `flat-path` removes the topic folder. v2 said nothing derives a name from a path. That was wrong: the database import gate does.
- **Reviews:** changes to the helper and the marker require three reviews.

### What still changes for users

- **Old tools with a moved library.** They cannot find a moved module. With one root they say so. With two roots they can silently pick another root's module of the same name. Mixing old tools with a moved library is not supported, and the release notes must say so.
- **Compiling a library file on its own.** `alien --check-only --file lib/png_decode.aln` works today without `--lib-dir`, because the file's folder is `lib/`. After the move it needs `--lib-dir lib`.

**Folder names.** Use the family prefix where there is one: `lib/os/fs_mods/`, `lib/acr_mods/`, `lib/db/acr_mods/`. Path rules such as `lib/os/fs_` and `lib/acr_` then still match. A folder without modules is a plain folder: `lib/web/assets/`. v3 renames the folders that sat next to a package with nearly the same name, and splits the mixed ones: `unicode`, `regex`, `bpe`, `document`, `compressors`, `time`, `algorithms` and `net`.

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
  - Outside code: source keeps working, and other library roots keep their meaning. `alien-sci` and private users must rebuild the tools when they update.
  - Work: one 320-line helper, 198 fewer lines in the tools that use it, and the Section 6 fixes. No import line changes.
  - Folders can follow the subject and not the spelling, and one rule covers every package.
  - Clarity: a path no longer spells the whole module name. The file name still does, so searching for `png_decode.aln` finds it. This is the main price.

**Why F over E:** same safety, but F needs no renames, keeps file names and history, and is the only option tested that gets every library package except the root to 50. All three round 2 reviewers agreed and found no simpler option.

**Extra roots and forwarding modules** stay rejected, as in v1. 6,136 lines pass `--lib-dir`, and a forwarding module cannot export another module's types.

## 5. Evidence

### W0 code (*v6*)

All 1,170 library files were moved in a scratch tree built from the W0 branch, as 100% renames.

- **Shared lookup cases:** 40 cases against 8 tool modes and 14 audit cases, 0 failures. They cover links, pipes, unreadable files and folders, ambiguity in either root, bad and Windows-style markers, misnamed folders, headers, and two open documents that each have their own module `m`.
- **Attacks on the trusted gate:** 43 real commits judged by the full push gate, with every attack from the reviews. All weakening attacks are rejected. The accepted ones are exact moves, exact moves back with the density trailer, harmless edits, and one control that weakens a macro-generated file in place, which main accepts too. When another gate rejected a commit first, the library check was run alone and rejected it as well. Measured on the same code before its last rebase.
- **Planted violations:** 24 checks, each with a violation at the path where the module is stored. All 24 are caught on the flat tree and on the moved tree. Measured on the same code before its last rebase.
- **Gates, main against W0 against all files moved:** 249 gates and tests, output compared line by line. This run is in progress on the final commit, and its result will be added here. Partial runs on earlier code found new failures from main to W0 only in audits that flag files W0 edits (6.2), and from W0 to the moved tree only in checks with hash pins that the wave must refresh (6.4) and in one ML test with a time limit.
- **Byte-identical binaries at `-O2` (*v3*, one marker and lookup revision earlier):** of 200 of the 815 programs that import a moved module directly, 164 are identical, 0 differ, and 36 fail in both trees with the same message.
- **Hand steps in the moved tree**, which every wave needs: Markdown links, and the pins listed in 6.5.

### v2 prototype, all 1,161 files moved

- **Reviewer programs from round 1:** all three byte-identical. The old database opens. The renamed build refuses it.
- **Byte-identical binaries, images and OS networking:** in a random sample of 200 of 473 affected programs, 184 were identical, 14 fail to build in both trees with the same message, and 2 differed because the move tool had rewritten a path that the program prints. The keep list removes that.
- **Byte-identical binaries, all waves:** of 300 programs, 227 were identical and 17 fail in both trees. The other 56 link `lib/ml/runtime_build.aln`, whose list of source paths had changed. W0 removes the cause (below).
- **Reviewers' own samples:** Opus found 166 of 170 at `-O2`, 50 of 50 at `-O1`, 60 of 60 for AArch64 and 16 of 40 for wasm32 identical. The rest fail in both trees. Neon found 17 of 17 across five targets.
- **Type check:** 3,649 affected files. 3,508 pass in both trees, 141 fail in both with the same message, and 0 differ.
- **Caches:** `--stdlib-cache` gives the same binary, cold and warm. A move costs one miss.

### What stays equal, and what does not

Three separate claims:

1. **The compiler's output does not change.** For the same source and library, `alien` before and after W0 gives the same binary.
2. **W0 changes one library module on purpose.** `runtime_build.aln` now finds its inputs with the shared lookup and stops when one is missing. Programs that import it grow: a small driver that computes the daemon key goes from 239,776 to 267,632 bytes at `-O2`, which is 12%. Round 3 measured 6% for the version before audits shared the full lookup rules. The ML daemon key also changes once, because it contains the digests of the tools, and W0 changes the tools. For fixed tools, W0 computes the same key as main.
3. **A move changes nothing.** Moved files are byte-identical, names do not change, and the daemon key uses logical paths. A move changes neither the key nor any program, and an edit to a moved input still changes the key.

**Debug builds:** with `-g`, debug information holds source paths, so files differ. Compare the code sections, which must be identical, and the source paths after mapping them through the move list.

**Not tested:** full `make test`, W0 on macOS, GPU and device runs, macOS and Windows builds, Lean proof replay, performance suites, the benchmark and chart moves, and private users of the library.

### How each wave proves it changed nothing

1. **Names:** the set of `(module ...)` names under `lib/` is equal before and after, and no import line changed.
2. **Source:** every moved library file is byte-for-byte equal to the old one, so Git shows only 100% renames. References in *other* files are updated in the same push. The path in a moved file's own comments is updated in a later push. Any other difference is a hand edit, and `dirsplit.py check` reports it.
3. **Binaries:** compile the *unmodified old* test source against both trees. Output must be byte-identical for builds without `-g`. If a program contains moved path text on purpose, restore that text and show that the difference disappears.
4. **Lean:** `check-lean-extraction.aln` passes with zero drift.
5. **Coverage:** run every gate on both trees and compare the output line by line, after removing times and topic folders. Counts must match, not only exit codes.
6. **Planted violations:** comparing output cannot find a check that prints no count. `plant.py` therefore plants one violation for every check in 6.1 at the place where the module is stored, and requires the check's own message. Run it before and after each wave. Round 3 found a gate that read 0 of its 16 files after a move and still passed. This step catches that.

## 6. What W0 Changes

Everything in 6.1 to 6.3 is implemented on `reorg/dirsplit-w0-v3`, unless a line says otherwise.

### 6.1 Checks that would pass while checking less

- **Import audits that skip a missing file:** `test_desktop_apps`, `run_os_desktop_hw`, `run_os_desktop_svc`, `run_os_desktop`, `run_os_keystore`, `run_os_keystore_tpm`, `run_os_stage1_commit`, `run_aliennet_mock` and `test_browser_modcap_data_regress`. They now follow moved modules and stop on a refused path.
- **Flat scans:**
  - PTX budget (`check-ml-rt-size`), Pure-Alien PTX cap (`check-pure-aln-gpu`, which now prints its count of 16 warehouse emitters and also runs, on a snapshot that includes `lib/`, when one of them changes), ML hygiene (`m10_ptx_hygiene`);
  - the source renderer (`render-src`), which would have lost 40 `acr_*` files;
  - browser line cap (`run_browser_tests`), touch companion imports (`test_touch_size_budgets`), web and MVC source gates (`w8_static_gates`), database import gate (`w12_lite_import_gate`);
  - the formatter list (`xa_run_tests`), the touch core filter, and two Makefile wildcards.
- **A test that would delete nothing:** `run_os_whole_access` removes modules from a copy of `lib/` with `rm -f`. After a move the paths would not exist, and the test would compare a build with itself.
- **ML daemon key:** see Section 5.
- **Vault audit:** v2 reported that `run_os_vault_modularity` never followed an import. That is fixed on main (`bbc5d532db`), and W0 moves its new walker to the shared lookup. The new Lean mutant manifest (`lean_source_manifest`) listed one folder and is converted too.

### 6.2 Checks that would fail

- **Assembled paths:** 15 CPU kernel tests, `m12_recsys_perf_c3`, `w7_static_gates`, `run_touch_tests`, `run_mvc_tests`, `mlm_test_common`, `run_sanitizers_test`, eight `db_mobile` build and test scripts, two `size_report` scripts, `p10_mt_apple_android_ml`, `alien-mcp` and `build_hal`.
- **Mutant harnesses:** `run-mutants`, `verify_mutants`, ten `test-*-mutants` for checked codecs, two DCN harnesses, and the media, vault and touch suites. No review had found the ten.
- **Copies of `lib/`:** `check-db-mobile-extraction`, `lean_mutant_helpers`, `test_zero_bloat` and `run_tv_negatives`.
- **Import walkers:** `run_os_net_modularity`, `run_os_fs_modularity`, `run_os_bpk_modularity`, `run_os_hal_modularity`, `run_os_desktop_hw_kvm`, `run_aliennet_integration`, `run_alienfs_desktop_sync`, `run_alienfs_hw_storage`, `run_pkg_test`, `moe_deps` and one showcase renderer.
- **Partial copies of `lib/`:** `m39_moe_cuda_pure_aln`, `m18_w1c_rt_ops_fs`, `m31_pure_aln_gpu_lint` and `m18_w2d_kernels_xform_fs` stage a few modules in a scratch tree. They now stage what W0 needs.
- **README rule:** `sdh-check-layout-dirs` skips real topic folders under a marked `lib/`. It still checks `ext/` and reports links and misnamed folders.
- **Partial copies need the marker:** `lean_mutant_gate`, `lean_mutant_helpers` and `check-db-mobile-extraction` now copy it.
- **Path literals the move tool rewrites:** `run_os_boot_access_test` failed on a moved tree in review. It writes its mutated copy into a scratch `lib/` without topic folders and now uses the logical path there.
- **Needs an acknowledgement:** the AlienFS audit counts any change to the Makefile and `run_pkg_test` as a crypto-owned edit. W0 changes both, so that audit fails on the branch. It compares with the merge base, so it should pass once W0 is on main. `test_zero_bloat` compares tool binaries with main. It already fails there, and W0 changes five more tools on purpose. `run_os_whole_access` and `run_os_whole_kernel` also report edited test files. They should clear once W0 is on main. Wave M11 will need an acknowledgement there.
- **Left to their owner:** `test-crypto-mutants` and `csprng_secret_test` assemble paths of crypto modules, which this plan does not move.

### 6.3 Trusted checks and installed hooks

- **Both layouts.** The hook runs the Lean extraction scripts of `origin/main` against a disposable snapshot of the candidate. Before a trusted run, [`check-lean-extraction.aln`](../../../bench/verify/check-lean-extraction.aln) now renames moved files in that snapshot to the place the trusted ref expects. All extraction scripts then see one layout, in both directions: a wave against older main, and an old branch against newer main. Changed paths are matched under both names, and a moved input is not a new registration.
- **First, one file per module.** This holds once W0 has landed. Before anything is aligned, and also in the full run, the check reads the candidate's library as a compiler would. It fails when:
  - a module exists at its exact path and in a topic folder, or in two topic folders;
  - the marker of `lib/` itself is unsupported, or topic folders exist and `lib/` has none. A marker in a parent or in a package does not count;
  - anything on the way is a link or a special file, a topic folder is misnamed, or a module file or folder has an uppercase letter;
  - a file declares the bare name of another library module, or a watched file would import a neighbour instead of the library module. The real lookup decides this.

  The full run also requires every registered path to be where the file is. A push gets this check when it touches a topic folder, the marker, the old path of a moved module, or a package file named like a module of the library root.
- **An exact move or nothing.** A push may move a library file or change it, never both. The next part explains why.
- **Older branches.** A branch from before W0 has no marker, so the check lends it the trusted one, unless the branch itself changed the marker.
- **Simulated with exact moves (*v4*):**
  - same layout: 124 of 124 checks pass, 3 deferred;
  - all files moved, trusted scripts at W0: 94 of 94 pass, 4 deferred;
  - an old branch against a moved main, and moving everything back: 94 of 94 pass, 4 deferred;
  - tools older than W0: the check stops with the message below.
- **Still deferred to CI:** the manifest edit and three certificate generators, which run candidate code. In v3, eight more suites were deferred because their sources define macros and the wave had edited a comment in them. An unchanged file needs no deferral.
- **Old tools stop.** When the snapshot or the trusted ref has topic folders, the check first compiles a two-file probe with the hook's own `alien` and `alien-run`. If that fails it prints `rebuild them and run make install-hooks`. This sits in the trusted script, so installed hooks need no change to benefit.
- **Validators stay put.** The 18 modules that hook validators import do not move: `cli`, `fs_safe`, `internal_util`, `json_scan`, `macros`, `non_aln_scope`, `path`, `result`, `sh`, `sjson`, `str`, two `devtools` modules and five `crypto` modules. That keeps the hook itself running. It does not make old tools able to check moved modules, which v2 implied.
- **Hubs that also stay:** `acr_qos` is named in `src/`. `common_util`, `result_io`, `json`, `os`, `bench`, `f32_math`, `math_tabs`, `swiss_map`, `codec_emit`, `image`, `testkit` and `verify_mutants_guard` have no family folder.

#### Why a move must be exact

The `bench/verify` review found that a proof could be weakened in the push that moved it. A changed file at a new path looked like one file removed and another added, so nothing compared the two.

I tested W0 for the same hole with real commits against the full push gate. Each commit weakened a bounds check or a load in a checked codec.

- **Accepted by v3, wrongly:**
  - a weakened second copy of `gif_checked` in a topic folder, beside the good file;
  - `cbor_checked` moved and weakened. It defines macros, so its check was only deferred to CI. The same edit without the move is deferred too, so the move hid the change but skipped no check.
- **Rejected by v4:** move and weaken, move and swap two modules, a second copy (weakened or identical), deleting the good copy afterwards, moving files and deleting the marker, a neighbour that declares another module's name, a linked or misnamed folder, moving back later with a change, moving to another folder later with a change, and tampering with a moved file behind a clean copy at its old path. A comment edit together with a move is rejected too.
- **Accepted by v4:** an exact move, an exact move back, an exact move to another topic folder, an exact move together with edits to files that did not move, and an old branch that edits or ignores a file that main has moved. An edit is then judged as an edit in place.
- **What decides "moved":** the push itself touched the path where the trusted ref keeps the file. An old branch is therefore not blamed for a move on main.
- **Limit:** a push that only *adds* another kind of duplicate is not checked by the hook, only by the full run in CI.
- **Moving back:** once W0 has landed, a file that returns to a full directory needs the density gate's `Dir-Density-Revert` trailer, in a commit of its own.
- **Tests:** eleven cases with real commits in group `g8` of `test_lean_extraction_gate.aln`. They pass on the flat tree and on the fully moved tree. Each safeguard was removed in turn, and a test failed every time.

**The proof ratchet has the same hole on main today.** Deleting a theorem from `AlienOsWlCert.lean` is rejected in place and accepted when the file moves in the same push, or moves back later. This plan's library waves move no proof file. The proof files under `bench/verify` move with the bench lane, which is adding an exact-move rule to the ratchet (branch `reorg/dirsplit-bench-verify-prep-v2` and its successors). They are no longer in this plan.

### 6.4 Reviews and budgets

- **Three reviews:** no moved file loses the rule. W0 adds the helper, the marker and the 12 crypto files that lack it today: `age`, `argon2`, `asn1`, `asn1_checked`, `bech32`, `cose_checked`, `ct`, `jwt_checked`, `noise`, `noise_pq`, `pem`, `pem_checked`. The crypto owner asked for this. A path is also classified without its topic folder, so a later move cannot lift the rule.
- **`size.lib.loc`:** the limit is 1,490,035. The count is 1,486,773 on the W0 branch, of which W0 adds 332. Every other wave adds 0.
- **Subsystem budgets:** no change. `bloat.aln` already searches `lib/` recursively, so nested files keep counting.
- **`tools/size_ratchet.sexp`:** no effect. It has no entries.
- **Workload pins:** files under `bench/perf_guard` that name a moved path change their SHA-256 pin. Refresh it with a `Perf-Workload-Update:` trailer.
- **Hash pins:** 141 files that mention a moved path are pinned by hash elsewhere, 98 of them in `proof_value.lock`. Rewriting a path in a comment would break the pin for nothing.

### 6.5 The move tool

`dirsplit.py` moves files and rewrites path references. `mdlinks.py` then fixes Markdown links. The rules:

- **Moved library files are never rewritten.** `waveplan.py` marks each one `# keep:`, and also every Lean file and everything in `src/`. On the full move, 889 files would have been edited, all of them only in comments or in quoted comment text, so nothing needs the edit to work.
- **Leave other bytes alone where the path is only a comment or a label.** The move list starts with 188 `# keep:` lines for this: files pinned by hash, frozen non-Alien files, crypto-owned files, files that print or hash a logical path, and two browser proof tools that use library paths as keys.
- **Refresh 10 pins by hand:** `perf_guard/catalog.aln`, `flash_journal_d2_manifest.json`, two OS design docs that it pins, `check-ml-mobile-vectors.aln`, `verify_touch_theorems.pins`, `m42_pr1_cuda_ops_test.aln` and three Python benchmark references. Until then `audit_proof_value`, `lean_provenance_test` and `warm_cache_test` fail.
- **One hand edit in M10:** `bench/db/bench_wasm_vs_sqljs.mjs` builds `lib/db/<profile>.aln` from a name.
- **Trim 28 bytes.** The push gate forbids growth of non-Alien code in `bench/`, and three Python references and one `.mjs` file hold longer paths in code. The wave that touches them shortens a comment in the same files.
- **Report paths built from pieces.** The tool cannot see `(path-join lib "ml/ptx_emit_sm80.aln")`. A scan of the final tree found three such uses of real files, all in `m39_moe_cuda_pure_aln`, and W0 fixes them. The others build temporary test trees.
- **Rewrite only full paths with an extension.** Today it also turns the message `lib/regex compile failed` into `lib/text_mods/regex compile failed`.
- **Report every string that is a partial prefix of a moved path.** A scan found 29 such prefixes. 11 keep matching, and 18 do not. Most of the 18 are messages. The real rules are listed in 6.1 and 6.2.
- **Rewrite relative links and heading anchors in Markdown.** `mdlinks.py` runs after `dirsplit.py`. It handles links relative to the document, documents that move themselves, reference links, and anchors of headings that contain a moved path. It skips code and `# keep:` files. Results of `sync-doc-links --check`: wave M4 went from 9 errors to 0, M9 from 1 to 0, and all waves together from 83 to 0.
- **Skip the move list itself.**

If it is committed, it must be pure Alien and live in `tools/reorg/`.

## 7. Waves

Names do not change, so one topic folder is a complete unit. A wave may land in several pushes, and a failed one is reverted alone, with the trailer that the density gate asks for (Section 8). No library topic folder exceeds 40 files, and the chart folder in B4 has 44.

**Common gates:** Section 5 proofs, `check_ci_coverage.aln`, `check-test-hygiene.aln`, the doc link check, `alien-fmt --check`, affected `make test-*` and `verify-*` targets, `make check-perf-guard`, `check_pre_push.aln --require-ff`, and three-family review. For each check in 6.1 that a wave touches, plant one violation at the new path and show that it fails.

**Replay:** reset to the newest main, run the tool, apply the hand patch, rerun the gates. Never resolve conflicts by hand.

"Branches" counts unmerged branches from the last three days that edit a file the wave moves. Of 389 recent branches, 44 were excluded because their diffs exceed 400 files.

### 7.1 Library waves, in order

- **W0. Lookup and checks (0 moves).** Section 6, on branch `reorg/dirsplit-w0-v3`. It lands after the density gate (Section 8). Everyone rebuilds tools and reinstalls hooks after it.
- **M1. Audio runtime (pilot):** 77 files, 0 branches. `emit` (23), `nodes` (22), `opus` (12), `x64` (11), `a64` (9).
- **M2. Touch and web:** 42 files, 0 branches. `touch/aot` (30), `web/compress` (5), `web/cache` (3), and the plain folder `web/assets` (4).
- **M3. Images:** 60 files, 1 branch. `image` (30), `webp` (23), `graphics` (7).
- **M4. Compression:** 25 files, 0 branches. `compressors` (25), with `inflate_stream`.
- **M5. Media and sound:** 36 files, 0 branches. `media` (27), `sound` (9).
- **M6. Documents and text:** 51 files, 4 branches. `document` (29), `bpe` (10), `unicode` (9), `regex` (3).
- **M7. Binary formats, network, small groups:** 39 files, 3 branches. `binary` (12), `ml_mobile` (10), `net` (6), `audit` (5), `algorithms` (4), `time` (2).
- **M8. PTX kernels:** 69 files, 1 branch. `ptx_models` (37), `ptx_dw` (21), `ptx` (11).
- **M9. Actor runtime:** 40 files, 0 branches. `acr` (40).
- **M10. Database, warehouse, MVC:** 72 files, 5 branches. `db/acr` (11), `db/embed` (10), `dw/aql_exec` (10), `dw/gpu` (7), `mvc/adapters` (11, with the new `sync_http`), `mvc/auth` (6), `db_mobile/profile` (10), `db_mobile/step` (7). `dw/aql_session` stays.
- **M11. OS boot, HAL, storage:** 76 files, 1 branch. `os/hal` (32), `fs` (15), `boot` (14), `keystore` (8), `whole` (7).
- **M12. OS networking:** 92 files, 0 branches. `os/net` (39), `net_proto` (28), `net_radio` (16), `net_wl` (9).
- **M13. OS vault and desktop:** 57 files, 0 branches. `os/vault` (31), `ui` (26).
- **M14. ML CUDA:** 110 files, 0 branches. `ml/cuda_ops` (38), `cuda_recsys` (34), `cuda_rank` (25), `cuda_attn` (13).
- **M15. ML recommendation and GPU:** 99 files, 3 branches. `ml/recsys_core` (33), `ptx` (26), `gpu` (23), `recsys_serve` (17).
- **M16. ML models, serving, training:** 115 files, 0 branches. `ml/models` (37), `plan` (29), `train` (26), `serve` (23).
- **M17. Checked codecs:** 46 files, 0 branches. `checked` (34), `checked_media` (12). It includes `arrow_ipc_checked`, `mqtt_checked`, `pdf_checked` and `resp_checked`, which are new on main. Names stay, so no proof changes.
- **M18. Browser:** 64 files, 2 branches that together edit 29 of them. `web_v` (20), `js` (15), `web` (13), `aml` (8), `net` (5), `storage` (3).

Except `web/assets`, every folder name above ends in `_mods` on disk. After M18 the direct counts are: `lib` 96, `lib/ml` 37, `lib/os` 43, `lib/audio_rt` 40, `lib/browser` 45, `lib/touch` 38, `lib/db` 43, `lib/db_mobile` 44, `lib/mvc` 42, `lib/dw` 39, `lib/web` 42. `lib/game` is at exactly 50 today and is not planned.

**Wave 3AA-1** planned to rename 13 modules, with the risks of option A. It is on hold. Its files are in M4, M6 and M7 under their present names. Its edits to other files can land on their own.

### 7.2 Extra gates the owners asked for

- **M3, M17:** regenerate with `check-lean-extraction.aln --all`; `make verify-provenance`; `test_lean_extraction_gate.aln`; `proof_value.lock` in the same commit. M17 starts only after the active `--typed` migration and an explicit go from Quality.
- **M8, M14 to M16:** `check-lean-pins.aln --all --require-lean`, `audit_proof_value.aln`, `m13_lean_ml_proofs_test.aln --require-lean`, `check_dcn_{launch,wide}_{plans,mutants}.aln`. Update `lib/ml` paths in the mutant checkers and pins in the same commit. `perf_guard/catalog.aln` must count the same files. Tell ML before the first of these starts. M8 adds `dw_gpu_pure_aln_ptxas_test.aln`.
- **M9:** send the diff to the crypto owner before landing. `crypto_footgun_audit.aln` must read the same files.
- **M11:** `make test-os-hal`, `build_hal.aln`, `run_os_hal_modularity_test.aln`. Start after the HAL audit, AlienFS and vault changes land.
- **M12:** `run_os_net_modularity_test.aln` closure fixtures unchanged.
- **M18:** closure counts in `test_browser_modcap_data_regress.aln` must not rise. Compressed Wasm size for the web, full and slim profiles unchanged. On hold until the OS owner says the browser lanes are clear.

### 7.3 Benchmarks and charts, any time after W0

These are plain folders, not modules. Files that import a sibling stay with it. Three drivers that move to `bench/ml/frontier` find the repository root by climbing a fixed number of folders from `__file__`. Fix that first and check that each opens its inputs. These moves are planned but not tried: run `pincheck.py` on each, because the keep list covers only the library waves.

- **B1. `bench/ml`:** another lane is preparing this split, and its list replaces these rows. 155 to 35. `scorecards` (39 JSON), `gpu` (38), `frontier` (34), `p1b` (9). `results.json` stays, as ML asked, and so does `_bench_common.py`.
- **`bench/verify`, `bench/verify/os`, `bench/alien_os` and `bench/db`:** done or planned by the bench lane, with its own move list. This plan no longer lists them. Proof files move only after that lane's change to the ratchet has landed.
- **B4. Charts:** `docs/assets/bench/ml` 100 to 36, `recsys` (44), `tabular` (20); `docs/assets/bench` 56 to 40, `data` (16). The documentation maintainer must agree, because the README links some of them.

### 7.4 Held: `ext/ml` and `ext/ml_mobile`

Of 11 `burn/rt-*` branches, 10 are already on main by patch id. Only `rt-featprep-interact` has an unmerged commit. ML must also confirm that its own waves are done before E1 to E3 start.

- **E1, E2. `ext/ml/kernels` (440):** topic folders work under any `--lib-dir` root. Every kernel build passes `--lib-dir ext/ml/kernels` once, instead of one root per folder. Keep the `ML_*_LEAVES_O` names that `rv_mk_wiring.aln` requires. `check-ml-rt-size.aln` must read kernel folders, and `runtime_build.aln` must hash nested kernels and headers and find leaf sources in them. Today it lists `ext/ml` and `ext/ml/kernels` without recursing, so an edit to a moved kernel would reuse a stale daemon.
- **E3. Headers (165):** move them unchanged and add `-I` flags. First give the build, `bloat.aln` (`resolve-one-include`), `pack-ptx.aln`, `check-ml-rt-size.aln` and `m10_ptx_hygiene_test.aln` one shared list of header folders.
- **E4. `ext/ml_mobile` (56):** needs its owner's agreement and `$(wildcard $(MLM_DIR)/*.h)` widened.

The file lists for E1 to E4 are not in the move list. They depend on what those branches leave behind.

### 7.5 Crypto: listed, not scheduled

67 modules and `crypto_cabi.h` belong to the crypto owner. Five are hook modules and stay. A suggestion that needs no rename: `crypto_mods` (20), `acr_tls_mods` (11), `x509_mods` (11, with ASN.1 and PEM), `acr_quic_mods` (8), `webauth_mods` (2), and 10 others. That leaves `lib/` at about 34.

v1 suggested `lib/crypto/` for everything. That was wrong: it would move 35,506 lines into `size.lib_crypto.loc`, whose budget is 14,656. With topic folders each family keeps its present prefix and budget. `run_os_net_modularity` compares exact paths of `x509_pqc`, `asn1` and `webauth`, so that wave must update it.

### 7.6 Over 50 elsewhere, not planned here

`tools/scripts` 71, `docs` 64, `src/comp` 58, `examples/alienpic/assets/photos` 240, `examples/alien_os/unified_x64` 121, `examples/alien_os/boot_x64` 52, and the `tests/` directories owned by the test lanes.

## 8. The Density Gate

The gate is separate work with its own design. It landed first, in `6bf6e60c60`, and only warned for `lib` and ten `lib/*` folders. **W0 removes those 11 lines.** From then on, no directory under `lib/` may gain files beyond the larger of 50 and its count at that point, and a new library file goes into a topic folder or a package. Every other entry on the gate's list is still over 50.

- **Undoing a wave:** the revert is one commit pushed alone to `main`, with three reviews and `Dir-Density-Revert: <id of the wave's move commit>`.
- **Independent check:** the one-file-per-module check in 6.3 does not depend on the gate.

## 9. Decisions That Need an Owner

Owners approved parts of v1. The recommendation changed, so these need a new answer.

1. **Library lead (Core):** approve topic folders, the `_mods` suffix and the marker file. This replaces the approval for renaming without aliases.
2. **Everyone with a checkout:** agree on a date to rebuild tools and reinstall hooks after W0. Without that, moved modules are not found.
3. **Quality:** review the trusted-check change in 6.3. Confirm when M17 may start.
4. **ML:** confirm the `lib/ml` folders (contents as in v1, new folder names), who owns `ptx_dw`, and when E1 to E3 may start.
5. **OS and browser:** confirm M11 to M13 and M18 with the new folder names. The audits in 6.1 are yours to review.
6. **Crypto:** accept or change the suggestion in 7.5. Review the M9 diff.
7. **Documentation:** approve one README sentence on topic folders, and the chart paths in B4.
8. **`alien-sci` and private users:** no import changes. Rebuild the tools when updating past M1, and never mix old tools with a moved library.

## 10. Response to the Round 4 Reviews

All three seats approved the design. Earlier findings are closed. The fixes below are in W0.

- **Names that differ only in case (neon H1, opus M1):** module files and folders must be lowercase, and an uppercase letter always triggers the library check.
- **Marker of the wrong place or version (neon M1, opus M2, gpt M1):** only the marker of `lib/` itself counts, and it is checked even while no file has moved. Neither a parent nor a package can opt in.
- **Imports before alignment (gpt M1):** the real lookup resolves the imports of every watched file, with and without its neighbours.
- **Language server (gpt M2):** the path decides which module is meant. An open buffer is used only when it is that file. This also separates two modules of one name in "find references".
- **GPU gate for flat files (opus M3):** its snapshot now includes `lib/`.
- **README audit (gpt L1):** it uses the shared marker check, so an unsupported version does not count.
- **Test that failed after the first wave (opus L1):** fixed, and run on the fully moved tree.
- **False duplicates (opus L2):** only module files are compared, and hidden files are ignored.
- **Three-review rule after a move (opus L3):** a path is classified with and without its topic folder.
- **Text (gpt design L1, opus design L1 and L2):** Section 6.3 says that the check holds once W0 has landed, Section 3 states the lowercase rule, and Section 4 has the current sizes.

**Conditions of the owners:** `check-perf-guard-quick` passes on main and on W0 with no budget raised: 0 failures on both, with 19 and 24 warnings, measured before the last rebase. The `runtime_build` tests are part of the comparison that is still running. The crypto condition (`crypto_footgun_audit.aln` scans the same files) is checked in wave M9.
