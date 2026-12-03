# Alien Experimental Library Tier (`lib/exp/`)

Per Yariv's guidance (*"be wary of adding too many apis to stdlib. maybe add new apis that aren't super fundamental to some experimental package"*), `lib/exp/` provides an **opt-in experimental package tier** (12 modules total: 6 data/protocol/confinement modules below plus 6 scripting modules documented in [`SCRIPTING.md`](SCRIPTING.md)).

## Core Invariants

1. **Zero Runtime Bloat**: Code in `lib/exp/` adds ZERO bytes to embedded standard library images, runtime binaries, compiler builtins, or runtime primitives.
2. **Opt-in via `--lib-dir lib`**: Modules are only loaded when explicitly imported using `(import exp.<name>)` or `(import exp.<name> :as <alias>)` with compiler flag `--lib-dir lib`. Unimported modules are never parsed or compiled.
3. **Pure & Static Capabilities**: Packages are pure by default, strictly capability-checked (`--caps none` compatible where stated), and extractable to Lean 4 via `alien --lean`.
4. **Evolving Surface**: APIs in `lib/exp/` may evolve as patterns harden across practical Alien applications before any eventual graduation.

## Available Modules

### `exp.json` (`lib/exp/json.aln`)
Hardened, pure RFC 8259 JSON parser and serializer:
- **Capabilities**: Pure, `--caps none` compatible.
- **Strict RFC 8259 Compliance**:
  - Rejects leading zeros in integers (`01`, `-01`, `00`).
  - Rejects digitless exponents (`1e+`, `1e-`, `1e`).
  - Rejects non-finite floats (`1.2e+999`, `inf`, `nan`).
  - Rejects unpaired UTF-16 surrogates (`\uD800`, `\uDC00`) while properly decoding valid surrogate pairs (e.g. `\uD83D\uDE00` -> `😀`).
  - Rejects unescaped control characters (< ASCII 32) in string literals.
  - Guards against deeply nested structures (> 128 levels).
- **Safe Field Accessors**:
  - `get-str`: `(get-str m key fallback) -> str`
  - `get-int`: `(get-int m key fallback) -> i64` (strictly guards 61-bit fixnum range `[-1152921504606846976, 1152921504606846975]` so arbitrary-precision bignums never trigger `-> i64` runtime overflow).
  - `get-bool`: `(get-bool m key fallback) -> bool`
- **Safe Serializer**:
  - `stringify`: serializes maps, vectors, strings, numbers, booleans, and nulls. Safely converts non-finite floats to `null` per standard JSON practice.
- **Value Helpers**:
  - `json-null`, `json-true`, `json-false`
  - `json-null-p`, `json-true-p`, `json-false-p`, `json-bool-p`

### `exp.path` (`lib/exp/path.aln`)
Pure lexical path manipulation and workspace confinement:
- **Capabilities**: 100% pure, `--caps none` compatible, mechanically extractable to Lean 4 via `alien --lean`.
- **Pure Lexical Helpers**:
  - `strip-trailing-slash`: strips trailing `/` characters (preserves root `/` cleanly).
  - `split-segments`: splits path into non-empty segment strings.
  - `normalize-lexical`: canonicalizes `.`, `..`, and repeated slashes without filesystem access.
  - `segs-safe-p`: verifies relative segments never escape starting depth.
  - `segs-safe-root-p`: checks segments against root depth 0.
  - `resolve-lexical`: resolves path against workspace; rejects empty workspace, empty path, embedded NUL bytes, and `..` directory traversal escapes. Handles root `/` workspace cleanly.

### `exp.jsonl` (`lib/exp/jsonl.aln`)
Pure JSON Lines (JSONL) parser and formatter:
- **Capabilities**: Pure, `--caps none` compatible.
- **Features**:
  - `parse-lines`: parses multi-line JSONL string into a list of parsed JSON values with 1-based line numbers in error messages.
  - `parse-lines-recover`: lenient parser for streaming / append-only logs (e.g. agent turn logs). If an unexpected process termination causes a truncated tail on the final non-empty line, preceding valid records are recovered and the truncated tail string is returned via `(values (cons t records) tail-str)`. Corruption on interior lines returns standard 1-based line errors.
  - `encode-line`: serializes value to JSON and appends `\n`.
  - `encode-lines`: serializes list of values into multi-line JSONL string.

### `exp.fs_safe` (`lib/exp/fs_safe.aln`)
Syscall-backed confinement and traversal companion:
- **Status**: Live & verified (integrated with `sys-lstat`, `sys-readlink`, and `sys-getcwd`).
- **Capabilities**: `!fs-ro`.
- **Functions**:
  - `symlink-p`: `(symlink-p p) -> bool` (queries `sys-lstat` checking `S_IFLNK` bitmask `40960`).
  - `realpath-m`: `(realpath-m p) -> (cons t canonical-path) | (cons nil err-msg)` (resolves all intermediate symlinks to root, bounded to 40 hops).
  - `resolve-canonical`: `(resolve-canonical workspace raw-path) -> (cons t confined-canonical-path) | (cons nil err-msg)` (validates path confinement against workspace root, resolving symlinks to prevent escapes).
  - `walk-files-safe`: `(walk-files-safe dir workspace) -> (cons t file-paths) | (cons nil err-msg)` (traverses directory hierarchy collecting regular files while ignoring escaping symlinks, dangling symlinks, and directory loops).

### `exp.sse` (`lib/exp/sse.aln`)
Pure WHATWG Server-Sent Events (SSE) parser and OpenAI Chat Completions streaming accumulator:
- **Capabilities**: Pure, `--caps none` compatible (depends on `exp.json`).
- **WHATWG SSE Helpers**:
  - `parse-chunk-line`: `(parse-chunk-line line) -> (cons kind val)` — incremental single-line classifier (`'blank`, `'comment`, `'data`, `'event`, `'id`, `'other`) stripping trailing `\r`/`\n` and one optional leading space after `:`.
  - `sse-state-init`, `sse-feed-line`, `sse-flush`: pure incremental SSE line-by-line state machine.
  - `parse-events`: `(parse-events raw-text) -> list` — splits on `\r\n`, `\n`, or `\r`, strips optional UTF-8 BOM, ignores `: comment` lines and NUL `id:` values, joins multi-line `data:` with `\n`, persists `id:`, and flushes on blank lines or EOF.
- **OpenAI Streaming Accumulator**:
  - `openai-state-init`, `openai-state-content`, `openai-state-tool-calls`, `openai-done-p`, `openai-finish-reason`: state constructor and accessors.
  - `accumulate-openai-event`: `(accumulate-openai-event state data-str) -> (cons t (list next-state delta-str)) | (cons nil err-msg)` — handles `[DONE]`, detects in-stream `{"error": ...}` payloads, rejects malformed JSON, yields immediate `choices[0].delta.content` deltas, and merges `choices[0].delta.tool_calls` across sparse numeric indices, split `function.name` chunks, empty continuation `id`/`name`, and streamed `function.arguments` fragments.
  - `parse-openai-stream`: `(parse-openai-stream raw-sse) -> (cons t (list content tool-calls)) | (cons nil err-msg)` — full-stream helper rejecting premature streams missing `[DONE]`.

### `exp.jsonrpc` (`lib/exp/jsonrpc.aln`)
Pure, strict JSON-RPC 2.0 frame parser, validator, and single-line encoder (reusable for MSP, MCP, and LSP):
- **Capabilities**: Pure, `--caps none` compatible (depends on `exp.json`).
- **Standard Error Codes**:
  - `err-parse` (`-32700`), `err-invalid-request` (`-32600`), `err-method-not-found` (`-32601`), `err-invalid-params` (`-32602`), `err-internal` (`-32603`).
- **Validation & Parsing**:
  - `valid-id-p`: `(valid-id-p v) -> bool` — accepts only fixnum integers, strings, `nil`, or `'json-null` (rejects floats, booleans, lists, arrays, maps, and out-of-range BigInts).
  - `parse-frame`: `(parse-frame line) -> (cons t frame-map) | (cons nil err-map)` — validates `"jsonrpc": "2.0"` envelope, classifies `'request`, `'notification`, or `'response` (result/error), or returns structured protocol error (`-32700` / `-32600`) with extracted safe `id` (or `'json-null`).
- **Single-Line Encoders**:
  - `encode-request`, `encode-notification`, `encode-result`, `encode-error`, `encode-error-data` — emit clean single-line JSON-RPC 2.0 frames with zero unescaped newlines.

## Scripting Extensions (`SCRIPTING.md`)

Six additional opt-in modules support executable Alien scripts (`#!/usr/bin/env alien-run`), test harnesses, benchmarks, and developer tooling without growing the embedded stdlib. See [`SCRIPTING.md`](SCRIPTING.md) for the full `build/alien-run` CLI reference, examples, and exact per-function capability tiers.

| Module | File | Capabilities (max) | Role |
|---|---|---|---|
| `exp.str` | [`str.aln`](str.aln) | `pure` (`--caps none`) | String predicates, search, trimming, splitting, formatting, strict int parsing, sorting/stats, and hex encoding/decoding |
| `exp.sjson` | [`sjson.aln`](sjson.aln) | `pure` (`--caps none`) | Strict RFC 8259 JSON sentinels (`SJsonAtom`), `encode`/`encode-pretty`/`decode`, and typed `jget-*` accessors |
| `exp.cli` | [`cli.aln`](cli.aln) | `pure` (`--caps none`) | Result helpers (`ok`/`err`/`ok-p`/`unwrap-or`), declarative typed `parse-args`, and `format-usage` |
| `exp.sh` | [`sh.aln`](sh.aln) | `pure` + `!io !fs-ro !fs !exec !actors !try !dyn` | Pure path helpers, zero-fork `!fs-ro` queries (`cwd`, `abs-path`, `symlink-p`, `exists-p`, `file-p`, `dir-p`, `exec-p`, `file-size`, `rand-hex`), `!fs !try` `write-atomic`, env/temp/tool discovery, and subprocess / parallel actor execution (`exec-*`, `run-parallel`) |
| `exp.bench` | [`bench.aln`](bench.aln) | `pure` + `!io !fs !exec` | Pure i64/f64 statistics, Ryu-backed formatting & ratio gates, `time-cmd-reps`, and interleaved A/B `run-ab-bench` |
| `exp.testkit` | [`testkit.aln`](testkit.aln) | `pure` + `!fs-ro !exec !try` | Zero-fork `check-assembled`, `backend-entry`/`compile-aln`, `[SKIP]` log scanning (`skip-scan`/`skip-tools`), and `expect-*` assertions |
