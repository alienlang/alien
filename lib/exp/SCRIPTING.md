# Alien Experimental Scripting Extensions & `alien-run`

[Repository README](../../README.md) · [CLI & Tooling](../../docs/cli-and-tooling.md) · [API Reference](../../docs/api-reference.md) · [Standard Macros](../macros.aln)

Alien compiles standalone, zero-libc native ELF64 binaries fast enough to use directly for day-to-day scripts, test harnesses, and CLI tooling. The experimental `lib/exp/` scripting modules and the native `build/alien-run` script runner make that workflow ergonomic without growing the core compiler or runtime.

---

## Design: Zero Core Bloat

- **Opt-in library modules**: Everything under `lib/exp/` is pure Alien source code resolved via `(import exp.<name>)` and `--lib-dir lib` (auto-detected by `build/alien-run` whenever `<repo>/lib` exists). Nothing in `lib/exp/` is embedded in `src/xa_stdlib.aln` or the runtime binary.
- **Zero external dependencies**: Both `build/alien-run` (`tools/xa_run.aln`) and the compiled scripts it runs are standalone zero-libc ELF64 binaries requiring only the Linux kernel (plus standard POSIX utilities when invoking shell/cache helpers).
- **Capability-enforced isolation**: Pure helper modules compile under `--caps none` and are safe in `par-let`/`pmap-vec` (for `--sandbox`/`--safe-jit`, amalgamate the module source into the program: those modes cannot resolve `lib/` imports); OS-facing scripting modules explicitly declare only the capabilities each function uses (`!io`, `!fs-ro`, `!fs`, `!exec`, `!actors`, `!try`, with zero `!dyn` thanks to effect-polymorphic `sh/with-temp-dir`). Importing an OS module into a build restricted with `--caps` requires every capability the module declares, even if you only call its pure helpers.
- **Transitive SHA-256 caching**: `build/alien-run` parses `(import ...)` forms recursively via builtin `parse-lisp`, hashes the script, every transitively imported module, compile flags (`-O2`, `--caps`, `--check-contracts`, `--shake`, `--fast`, `--no-typecheck`), and compiler/CLI fingerprints with builtin `sha256`, and caches compiled ELF64 binaries atomically in a mode-`0700` user-owned directory. Warm cache hits execute with zero extra forks (`~11 ms` warm latency) and inject the canonical `ALIEN_SCRIPT_PATH` environment variable into the running script.

---

## Quickstart with `build/alien-run`

### 1. Minimal Script with Verbatim Argument Forwarding

Write a script defining `(def xa-cli-main () ...)`: its integer return value is the process exit code, and `(cdr (sys-argv))` receives every argument after `<script.aln>` verbatim:

```lisp
;; hello_script.aln
(def xa-cli-main () !io
  (let ((args (cdr (sys-argv))))
    (print (cat "args=" (format-sexp args)))
    0))
```

Run it with `build/alien-run`:

```bash
# Cold compile (cached automatically for subsequent runs):
build/alien-run hello_script.aln --help --unknown -j 4
# => args=("--help" "--unknown" "-j" "4")

# Warm cache hit reuses the verified ELF64 binary directly:
build/alien-run hello_script.aln --help --unknown -j 4

# Pass flags before <script.aln> to alien-run; everything after <script.aln> (or --) goes to the script:
build/alien-run -O2 --build-only hello_script.aln
build/alien-run --no-cache hello_script.aln --dry-run
```

### 2. Importing Modules from `lib/`

`build/alien-run` auto-detects `<repo>/lib` as `--lib-dir`, so scripts can import `macros` or `exp.*` modules directly:

```lisp
;; greet.aln
(import macros)

(def xa-cli-main () !io
  (let ((args (cdr (sys-argv))))
    (if-let (who (if (pairp args) (car args) nil))
      (print (cat "hello, " who))
      (print "hello, alien"))
    0))
```

```bash
build/alien-run greet.aln world
# => hello, world
```

When you edit `greet.aln` or any transitively imported module under `lib/` (including dotted paths like `(import exp.sh :as sh)` -> `lib/exp/sh.aln`), `build/alien-run` automatically computes a new SHA-256 cache key and recompiles cleanly.

### 3. Direct Executable `#!` Shebang Scripts

Alien's reader (across `alien-compiler`, `alien`, `alien-run`, `alien-fmt`, `alien-eval`, `alien-opt`, `alien-render`, `alien-lean`, `alien-verify`, and `alien-link`) skips a leading `#!` line 0, so scripts can be marked executable and invoked directly:

```lisp
#!/usr/bin/env alien-run
(import exp.str :as s)

(def xa-cli-main () !io
  (let ((args (cdr (sys-argv))))
    (print (s/join-nonempty (cons "hi" args) " "))
    0))
```

```bash
chmod +x hello.aln
PATH="$PWD/build:$PATH" ./hello.aln alien shebang
# => hi alien shebang
```

---

## `build/alien-run` CLI Reference

```text
Usage: alien-run [options] [--] <script.aln> [script-args...]
Options:
  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib from runner/CLI build/ parent)
  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or PATH)
  --cli <path>          Path to alien CLI (default: sibling of alien-run or PATH)
  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)
  --caps <list>         Enforce static capability isolation at compile time (none, all, *, or comma list)
  --check-contracts     Enable runtime requires/ensures contract checks
  --fast                Use warm compile daemon when running (falls back to cold)
  --shake               Enable dead-code elimination for smaller cached binaries
  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)
  --no-cache            Bypass binary cache and compile into a private temp dir (also via ALIEN_SCRIPT_NO_CACHE=1)
  --no-typecheck        Skip offline static type checking for faster script launch
  -O2, --O2, --o2       Compile script with -O2 optimization
  --gc-size <N>, --gc-thresh <N>  Tune alien-run's own runtime GC heap (and --self-test children); pass after <script.aln> to tune the script's heap
  --self-test           Run built-in 20-check self-test suite
  -h, --help            Print usage and exit 0
```

**Key guarantees & runtime notes**:

- **Zero-fork warm cache hit (`~11 ms`)**: Warm runs verify the SHA-256 sidecar and launch the cached ELF64 binary directly with zero extra forks, maintaining separate cache entries across flag combinations (`-O2`, `--caps`, `--check-contracts`, `--shake`, `--fast`, `--no-typecheck`).
- **`ALIEN_SCRIPT_PATH` injection**: Injects the canonical absolute script path into the `ALIEN_SCRIPT_PATH` environment variable for the executed script without adding an extra fork.
- **Option-parsing stop rule**: `alien-run` stops parsing its own flags at the first non-option `<script.aln>` (or after `--`). Any subsequent tokens (including `-h`, `--help`, `-j`, `--check`, or `--`) are forwarded verbatim to the compiled script. *(Runtime note: Alien's ELF `_start` stub still pre-scans `argv[1..]` before `--` for `--gc-size`/`--gc-thresh` and intercepts a leading `argv[1] == "--sandbox-worker"`; pass `--` before user arguments if those flags may appear.)*
- **Exit code & I/O propagation**: Captures child stdout/stderr via `sys-exec`, emits zero bytes for empty streams, preserves newline-terminated output without extra blank lines, and normalizes signal deaths to POSIX `128 + sig`. *(Runtime note: `print`/`print-err` append a trailing `\n` to non-empty output lacking one, and `sys-exec` supplies empty stdin `""`; for raw binary stdout/stderr or piped `stdin` streaming, run the compiled binary path printed by `--build-only` directly.)*
- **Safe binary cache**: Refuses symlinked cache directories (including symlinked parent prefixes or relative paths inside a symlinked CWD) and directories not owned by the current user; enforces mode `0700` (clearing any inherited setgid bit); publishes verified `.sha256` sidecars before binaries via atomic same-filesystem `sys-rename`; and rebuilds automatically if an entry's sidecar is missing or corrupt. Setting `ALIEN_SCRIPT_NO_CACHE=1` bypasses the cache like `--no-cache` (unless `--build-only` is passed).
- **Self-test & flag safety**: `build/alien-run --self-test` executes 20 built-in checks (including `--caps` isolation, `--check-contracts`, per-flag cache separation, warm cache latency `< 50 ms`, `ALIEN_SCRIPT_PATH`, `--no-typecheck` bypass + cache-key separation, mountinfo `noexec`/non-POSIX-DAC over-mount guards, hardlink `nlink == 1` cache checks, symlink trailing-slash `realpath`, untrusted CWD `./build/`/`./lib/` isolation, compiler `dev:ino:ctime` fingerprint invalidation, and unsetting stale inherited `ALIEN_SCRIPT_PATH`). Combining `--build-only` with `--no-cache` is rejected with exit status `2`.

---

## Experimental Scripting Modules (`lib/exp/`)

Import any module via `(import exp.<name>)` (unqualified) or `(import exp.<name> :as <alias>)` (qualified) with `--lib-dir lib` (or automatically via `build/alien-run`):

| Module | File | Capabilities (max across exports) | Actual Exports & Role |
|---|---|---|---|
| `exp.str` | [`lib/exp/str.aln`](str.aln) | `pure` (`--caps none`) | String predicates/search (`starts-with`, `ends-with`, `contains`, `index-of`, `last-index-of`, `blank-p`, `digits-p`), trimming (`trim`, `trim-left`, `trim-right`, `rstrip-nl`), splitting/replacing (`split-lines`, `split-char`, `split-ws`, `split-str`, `replace-all`, `join-nonempty`), formatting (`repeat`, `pad-left`, `pad-right`, `trunc`, `fmt-commas`, `fmt-f64-1`, `fmt-f64-2`, `fmt-ms-from-ns`, `fmt-table`), strict int parsing (`parse-uint`, `parse-pos-int`, `parse-int-strict`), sorting/dedup/stats (`sort-strings`, `sort-ints`, `sort-f64s`, `uniq-sorted`, `median-i64`, `min-i64`, `max-i64`, `median-f64`, `min-f64`, `max-f64`), and hex (`bytes-to-hex`, `hex-to-bytes`) |
| `exp.sjson` | [`lib/exp/sjson.aln`](sjson.aln) | `pure` (`--caps none`) | Strict RFC 8259 JSON sentinels as reserved symbols that `decode` can never produce (`SJNull`, `SJTrue`, `SJFalse` constructors, `sjsonatom-p`, `sjnull-p`, `sjtrue-p`, `sjfalse-p`, `json-null`, `json-true`, `json-false`, `json-null-p`, `json-true-p`, `json-false-p`, `json-bool-p`, `json-bool`), encoding/decoding (`json-escape`, `encode`, `encode-pretty`, `decode`), and safe typed object accessors (`jget-str`, `jget-int`, `jget-f64`, `jget-bool`, `jget-map`, `jget-vec`) |
| `exp.cli` | [`lib/exp/cli.aln`](cli.aln) | `pure` (`--caps none`) | Result helpers (`ok`, `err`, `ok-p`, `unwrap-or`), declarative typed option parsing (`parse-args` for `flag`, `str`, `int`, `pos-int`, `f64`, `multi-str`, `--`, `_pos`, built-in `--help`/`-h`), and help formatting (`format-usage`) |
| `exp.sh` | [`lib/exp/sh.aln`](sh.aln) | `pure` + `!io !fs-ro !fs !exec !actors !try` | Env (`getenv`, `getenv-or`, `getenv-many`), pure paths (`dirname`, `basename`, `path-join`), filesystem/temp (`cwd` `-> (? str)`, `realpath`, `abs-path`, `exists-p`, `file-p`, `dir-p`, `exec-p`, `symlink-p`, `file-size`, `files-equal-p`, `read-file-or`, `write-atomic`, `mkdir-p`, `rm-rf`, `cp-file`, `copy-tree`, `chmod`, `hardlink`, `mktemp-dir`, `mktemp-file` `-> (? str)`, effect-polymorphic `with-temp-dir` `(!fs-ro !exec !try !e)`), host/tool discovery & CSPRNG (`sys-which`/`which`/`find-qemu-aarch64`/`find-gnu-time` `-> (? str)`, `nproc`, `find-lean`, `rand-hex`), and typed tuple process execution / monitored parallel actor pool (`norm-rc`, `exec-cmd`/`exec-env`/`exec-in-dir`/`exec-timeout`/`exec-ulimit-v` `-> (tuple i64 str str)`, `exec-timed` `-> (tuple i64 str str i64)`, `exec-timed-rss` `-> (tuple i64 str str i64 any)`, `run-parallel` `-> (list (tuple any i64 str str i64))`) |
| `exp.bench` | [`lib/exp/bench.aln`](bench.aln) | `pure` + `!io !fs !exec` | Pure i64/f64 stats (`median-i64`, `min-i64`, `max-i64`, `median-f64`, `min-f64`), Ryu-backed decimal formatting & ratio gates (`fmt-f64-1`, `fmt-f64-2`, `ratio-str`, `exceeds-limit-p`), command repetition timing (`time-cmd-reps` `-> (tuple bool f64 f64 str str)`: `!io !exec`), and interleaved A/B compiler benchmarking (`run-ab-bench` `-> (tuple bool (list (tuple str f64 f64 f64 f64 str i64)) str)`: `!io !fs !exec`) |
| `exp.testkit` | [`lib/exp/testkit.aln`](testkit.aln) | `pure` + `!fs-ro !exec !try` | Zero-fork Makefile/assembly freshness check (`check-assembled`: `!fs-ro !try`), backend entrypoint mapping & compilation (`backend-entry` `-> (? str)`: pure, `compile-aln` `-> (tuple i64 str str)`: `!exec`), `[SKIP]` log extraction (`skip-scan`, `skip-tools`: pure), and structured assertions (`expect-eq`, `expect-contains`, `expect-rc` `-> (tuple bool str str)`: pure) |

### Capability Tiers

1. **Pure modules (`exp.str`, `exp.sjson`, `exp.cli`)**: require zero capabilities (`--caps none`) and can be imported into pure logic and parallel `par-let`/`pmap-vec` pipelines. They are not Lean-extractable (`exp.str` uses f64 literals, so `--lean`/`--verify` of an importer fails closed), and sandboxed code (`--sandbox`/`--safe-jit`) needs the module source amalgamated into the program.
2. **OS scripting modules (`exp.sh`, `exp.bench`, `exp.testkit`)**: keep pure helpers capability-free at the function level (`dirname`, `basename`, `path-join`, `norm-rc`, `median-*`, `min-*`, `max-*`, `fmt-f64-*`, `ratio-str`, `exceeds-limit-p`, `backend-entry`, `skip-scan`, `skip-tools`, `expect-*`; importing the module into a `--caps`-restricted build still requires the capabilities the module declares) and annotate each effectful entrypoint with its minimal capability set (`!fs-ro`, `!fs`, `!io`, `!exec`, `!actors`, `!try`, zero `!dyn`):
   - `exp.sh`: `!fs-ro` (`cwd`, `abs-path`, `exists-p`, `file-p`, `dir-p`, `exec-p`, `symlink-p`, `file-size`, `rand-hex`; `cwd`, `abs-path`, and `symlink-p` are zero-fork syscalls), `!fs-ro !try` (`files-equal-p`, `read-file-or`), `!fs` (`mkdir-p`), `!fs !try` (`write-atomic`), `!exec` (`getenv*`, `realpath`, `cp-file`, `copy-tree`, `chmod`, `hardlink`, `mktemp-*`, `exec-cmd`, `exec-env`, `exec-in-dir`, `exec-ulimit-v`), `!fs-ro !exec` (`rm-rf`, `sys-which`, `which`, `nproc`, `find-*`, `exec-timeout`), `!io !exec` (`exec-timed`), `!io !fs !exec !try` (`exec-timed-rss`), `!fs-ro !exec !try !e` (effect-polymorphic `with-temp-dir`, propagating the thunk's effects without `!dyn`), `!io !fs-ro !exec !actors !try` (`run-parallel`). *(Note: Alien's `xa-try` is nestable outside sandboxes across all compiled backends and `alien-eval`, so `!try` helpers such as `read-file-or` and `write-atomic` work safely inside `with-temp-dir` thunks; `xa-try` remains disallowed inside `xa-jit-sandbox*`.)*
   - `exp.bench`: `!io !exec` (`time-cmd-reps`), `!io !fs !exec` (`run-ab-bench`).
   - `exp.testkit`: `!fs-ro !try` (`check-assembled`), `!exec` (`compile-aln`).

### Safety Notes

- **`exp.sjson` sentinels**: JSON `null`/`true`/`false` decode to the reserved symbols `'__sjson_null`/`'__sjson_true`/`'__sjson_false`; `decode` never produces symbols, so a JSON array such as `[3595241]` stays a vector and can never pass `json-true-p`/`jget-bool`. `encode` accepts Alien `t` and `nil` (true/null), rejects other symbols, non-empty lists (use `vec`), non-string keys and invalid UTF-8 strings, and cannot tell ADT/struct values from plain vectors (both are flat vectors at runtime). `decode` rejects duplicate object keys and integer literals over 4300 digits; `json-escape` stays total but writes invalid UTF-8 bytes as `\u00XX`.
- **`exp.str` formatting and parsing**: `fmt-f64-1`/`fmt-f64-2` (and `exp.bench`'s versions) never use exponent form: exact integers keep every digit, f64 values round once from their exact binary value with ties away from zero (`1.25` -> `"1.3"`, `2.675` -> `"2.67"` because it is stored as 2.67499...). `parse-uint`/`parse-pos-int`/`parse-int-strict` reject inputs over 4300 digits. `pad-*`/`trunc` never split a UTF-8 code point (a multi-byte fill may leave the result up to 3 bytes short), `fmt-table` lines never end in spaces, `join-nonempty` raises on non-string elements, and `contains`/`index-of`/`split-str`/`replace-all` are O(n·m) in the worst case for adversarial needles.
- **`exp.cli`**: a value option never takes `--` or a known option as its separate-token value (write `--out=--verbose` for such values), `-o=VALUE` strips the `=`, `--no-<flag>` turns off a flag (needed for flags defaulting to `t`), and spec defaults are validated against their kinds.
- **`exp.sh` process wrappers**: every wrapper resolves a bare `argv[0]` exactly like `sys-exec` (first executable in `/usr/bin`, `/bin`, `/usr/local/bin`; never the CWD or `$PATH`, so empty `PATH` entries and planted binaries are never selected) and returns `#(127 "" msg)` when it is not found. `exec-timeout` (and `run-parallel` timeouts) run `timeout -k 2 -- <secs>` and fail closed with rc 127 when no trusted `timeout` exists; a grandchild that escapes into its own session and keeps the output pipes open can still delay the return.
- **`exp.sh` environment**: `getenv`/`getenv-or`/`getenv-many` read the real process environment from `/proc/self/environ` (falling back to `/usr/bin/env -0`), never shell variables such as `SHLVL`, `RANDOM` or `PWD`.
- **`exp.sh/rm-rf`**: besides the textual guards, it canonicalizes the entry it would delete (the link itself for a symlink) and refuses `/`, top-level directories, `$HOME`, `$TMPDIR`, `/tmp`, the current directory, and any ancestor of those; an existing path that cannot be canonicalized is refused. The check is advisory against concurrent renames between the check and the `rm`.
- **`exp.sh` tool discovery**: `sys-which`/`which`/`find-lean` reject hits that other users could replace: world-writable files or directories, group-writable entries unless the group is the user's private group, ancestors (of the hit and of its symlink target) that others can write without the sticky bit, and symlinks into such directories.
- **`exp.bench/run-ab-bench`**: `cap-argv` wraps the compiles and the untimed parity warmups only; timed samples run the binaries directly (plus `taskset` when pinned) so wrapper startup never skews ratio gates. Cap the whole bench process if the timed runs need a memory bound too.
- **`exp.testkit`**: `expect-contains` fails on an empty needle, and `skip-scan` raises on a non-string argument instead of reporting "no skips".
- **Tests**: `PATH="$PWD/build:$PATH" ./tests/run_exp_pkg_test.aln [all|pkg|fs|pure|os|fastpaths]` (also run by `make test` and `make test-exp`) covers every module across `-O1`, `-O2`, GC64K, and `air-m4b`, plus Lean 4 extraction of `exp.path`; `fastpaths` runs the cross-library fast-path regressions ([`tests/exp_lib_fastpaths_test.aln`](../../tests/exp_lib_fastpaths_test.aln)) and their deleted-cwd `exp.fs_safe` contract.
