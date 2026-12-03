# Alien Experimental Scripting Extensions & `alien-run`

[Repository README](../../README.md) · [CLI & Tooling](../../docs/cli-and-tooling.md) · [API Reference](../../docs/api-reference.md) · [Standard Macros](../macros.aln)

Alien compiles standalone, zero-libc native ELF64 binaries fast enough to use directly for day-to-day scripts, test harnesses, and CLI tooling. The experimental `lib/exp/` scripting modules and the native `build/alien-run` script runner make that workflow ergonomic without growing the core compiler or runtime.

---

## Design: Zero Core Bloat

- **Opt-in library modules**: Everything under `lib/exp/` is pure Alien source code resolved via `(import exp.<name>)` and `--lib-dir lib` (auto-detected by `build/alien-run` whenever `<repo>/lib` exists). Nothing in `lib/exp/` is embedded in `src/xa_stdlib.aln` or the runtime binary.
- **Zero external dependencies**: Both `build/alien-run` (`tools/xa_run.aln`) and the compiled scripts it runs are standalone zero-libc ELF64 binaries requiring only the Linux kernel (plus standard POSIX utilities when invoking shell/cache helpers).
- **Capability-enforced isolation**: Pure helper modules compile under `--caps none` and are safe in sandboxes and `par-let`/`pmap-vec`; OS-facing scripting modules explicitly declare only the capabilities they use (`!io`, `!fs`, `!exec`, `!actors`).
- **Transitive SHA-256 caching**: `build/alien-run` parses `(import ...)` forms recursively via builtin `parse-lisp`, hashes the script, every transitively imported module, optimization tier (`O1`/`O2`), and compiler/CLI fingerprints with builtin `sha256`, and caches compiled ELF64 binaries atomically in a mode-`0700` user-owned directory.

---

## Quickstart with `build/alien-run`

### 1. Minimal Script with Verbatim Argument Forwarding

Write a script defining `(def xa-cli-main () ...)` — its integer return value is the process exit code, and `(cdr (sys-argv))` receives every argument after `<script.aln>` verbatim:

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

---

## `build/alien-run` CLI Reference

```text
Usage: alien-run [options] [--] <script.aln> [script-args...]
Options:
  --lib-dir <dir>       Module library root (default: auto-detected <repo>/lib if present)
  --compiler <path>     Path to alien-compiler (default: sibling of alien-run or build/alien-compiler)
  --cli <path>          Path to alien CLI (default: sibling of alien-run or build/alien)
  --cache-dir <dir>     Binary cache directory (default: $ALIEN_SCRIPT_CACHE, else <repo>/.build_cache/scripts, else ${TMPDIR:-/tmp}/alien-script-cache-<uid>)
  --build-only          Compile/fetch cached ELF binary and print its path (do not execute)
  --no-cache            Bypass binary cache and compile into a private temp dir (cleaned up after run)
  -O2, --o2             Compile script with -O2 optimization
  --self-test           Run built-in self-test suite
  -h, --help            Print usage and exit 0
```

**Key guarantees & runtime notes**:

- **Option-parsing stop rule**: `alien-run` stops parsing its own flags at the first non-option `<script.aln>` (or after `--`). Any subsequent tokens — including `-h`, `--help`, `-j`, `--check`, or `--` — are forwarded verbatim to the compiled script. *(Runtime note: Alien's ELF `_start` stub still pre-scans `argv[1..]` before `--` for `--gc-size`/`--gc-thresh` and intercepts a leading `argv[1] == "--sandbox-worker"`; pass `--` before user arguments if those flags may appear.)*
- **Exit code & I/O propagation**: Captures child stdout/stderr via `sys-exec`, emits zero bytes for empty streams, preserves newline-terminated output without extra blank lines, and normalizes signal deaths to POSIX `128 + sig`. *(Runtime note: `print`/`print-err` append a trailing `\n` to non-empty output lacking one, and `sys-exec` supplies empty stdin `""`; for raw binary stdout/stderr or piped `stdin` streaming, run the compiled binary path printed by `--build-only` directly.)*
- **Safe binary cache**: Refuses symlinked cache directories (including symlinked parent prefixes or relative paths inside a symlinked CWD) and directories not owned by the current user; enforces mode `0700` (clearing any inherited setgid bit); publishes verified `.sha256` sidecars before binaries via atomic same-filesystem `sys-rename`; and rebuilds automatically if an entry's sidecar is missing or corrupt.
- **Flag safety**: Combining `--build-only` with `--no-cache` is rejected with exit status `2`.

---

## Experimental Scripting Modules (`lib/exp/`)

Import any module via `(import exp.<name>)` (unqualified) or `(import exp.<name> :as <alias>)` (qualified) with `--lib-dir lib` (or automatically via `build/alien-run`):

| Module | File | Capabilities | Role |
|---|---|---|---|
| `exp.str` | `lib/exp/str.aln` | `pure` (`--caps none`) | Pure string splitting, trimming, joining, prefix/suffix/replace, and ASCII text utilities |
| `exp.sjson` | `lib/exp/sjson.aln` | `pure` (`--caps none`) | Pure structured JSON/S-expression encoding, escaping, and lightweight parsing helpers |
| `exp.cli` | `lib/exp/cli.aln` | `pure` (`--caps none`) | Pure declarative CLI flag/subcommand parsing, validation, and usage formatting over `argv` lists |
| `exp.sh` | `lib/exp/sh.aln` | `!io !fs !exec` | Subprocess execution, status/output helpers, command composition, and POSIX shell quoting |
| `exp.bench` | `lib/exp/bench.aln` | `!io !fs !exec` | Nanosecond wall-clock timing (`sys-time-ns`), warmup/iteration loops, and benchmark summary reporting |
| `exp.testkit` | `lib/exp/testkit.aln` | `!io !fs !exec !actors` | Lightweight script/CLI test assertions, temporary workspace isolation, and parallel test-case helpers |

### Capability Tiers

1. **Pure modules (`exp.str`, `exp.sjson`, `exp.cli`)** — require zero capabilities (`--caps none`). They can be imported freely into verified pure logic, parallel `par-let`/`pmap-vec` pipelines, and sandboxed code.
2. **OS scripting modules (`exp.sh`, `exp.bench`, `exp.testkit`)** — declare explicit `!io`, `!fs`, `!exec`, and/or `!actors` capabilities on effectful entrypoints so scripts retain Alien's static capability auditability while staying concise.
