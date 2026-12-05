# Alien Experimental Library Tier (`lib/exp/`)

Per Yariv's guidance (*"be wary of adding too many apis to stdlib. maybe add new apis that aren't super fundamental to some experimental package"*), `lib/exp/` provides an **opt-in experimental package tier** (20 top-level modules: 14 data, protocol, confinement, testing, text, codec, cryptography and WebAssembly modules below plus 6 scripting modules documented in [`SCRIPTING.md`](SCRIPTING.md), in addition to the `exp.ml.*` extension described below).

## Core Invariants

1. **Zero Runtime Bloat**: Code in `lib/exp/` adds ZERO bytes to embedded standard library images, runtime binaries, compiler builtins, or runtime primitives.
2. **Opt-in via `--lib-dir lib`**: Modules are only loaded when explicitly imported using `(import exp.<name>)` or `(import exp.<name> :as <alias>)` with compiler flag `--lib-dir lib`. Unimported modules are never parsed or compiled.
3. **Pure & Static Capabilities**: Packages are pure by default and strictly capability-checked (`--caps none` compatible where stated). Only `exp.path` is extractable to Lean 4 via `alien --lean` (checked by `./tests/run_exp_pkg_test.aln` / `make test-exp`); `exp.str` contains f64 literals, so `--lean` of it or its importers (such as `exp.cli`) fails closed. A `--verify` run reporting zero contracts and zero theorems does not certify the module's exports. `--sandbox`/`--safe-jit` cannot resolve `lib/` modules: amalgamate the module source into the program first.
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
  - Rejects invalid UTF-8 in string literals (overlong forms, CESU-8-encoded surrogates, code points above U+10FFFF).
  - Accepts at most 128 nested arrays/objects (empty or not); 129 levels are rejected.
  - Rejects integer literals longer than 4300 digits (BigInt conversion is quadratic; the cap keeps parsing linear).
- **Key policy**: For repeated decoded object keys, `parse` keeps the last value. Use `parse-unique` (or `exp.sjson/decode`) if duplicate keys must be rejected; names are compared after escape decoding, so `"\u0061"` and `"a"` collide. `parse-array-item`/`parse-unique-array-item` reserve one nesting level for an enclosing array.
- **Safe Field Accessors** (accept any parsed value: a document that is not an object returns `fallback` instead of raising; `json-*` aliases are also exported for every parser/serializer/accessor):
  - `parse` / `json-parse`: `(parse s) -> (cons t value) | (cons nil err-msg)`
  - `quote-str` / `json-quote-str`: `(quote-str s) -> str`
  - `get-str` / `json-get-str`: `(get-str m key fallback) -> str`
  - `get-int` / `json-get-int`: `(get-int m key fallback) -> i64` (strictly guards 61-bit fixnum range `[-1152921504606846976, 1152921504606846975]` so arbitrary-precision bignums never trigger `-> i64` runtime overflow).
  - `get-bool` / `json-get-bool`: `(get-bool m key fallback) -> bool`
- **Safe Serializer**:
  - `stringify` / `json-stringify`: serializes maps, vectors, strings, numbers, booleans, and nulls. Converts non-finite floats to `null`. Bytes that are not valid UTF-8 are escaped as `\u00XX` (lossy). Non-string keys are coerced with `str`, and colliding decoded member names are emitted only once. The serializer enforces the parser's limits of 128 nesting levels and 4300 integer digits.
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
  - `starts-with-p`, `has-nul-p`: prefix check and embedded-NUL guard.
  - `resolve-lexical`: joins the path to the workspace, normalizes it, and only then checks containment, so re-entrant paths such as `/a/b/x/../../b/y` are accepted (as `/a/b/y`) exactly as `exp.fs_safe/resolve-canonical` accepts them; rejects empty workspace, empty path, embedded NUL bytes, and any path that normalizes outside the workspace. `..` above `/` stays at `/`. Normalization joins segments in O(L log N).

### `exp.jsonl` (`lib/exp/jsonl.aln`)
Pure JSON Lines (JSONL) parser and formatter:
- **Capabilities**: Pure, `--caps none` compatible.
- **Features**:
  - `parse-lines`: parses a multi-line JSONL string into a list of values. Errors use 1-based physical line numbers; when an error includes an offset, it is a zero-based byte offset into the original line, including its indentation. `parse-lines-recover` uses the same coordinates.
  - `parse-lines-recover`: lenient parser for streaming or append-only logs. When the last physical line has no final `\n` and fails to parse, it returns preceding valid records and the raw tail as `(values (cons t records) tail-str)`. The parser cannot distinguish truncation from other corruption on that line. Invalid LF-terminated records (including CRLF) return 1-based line errors.
  - `encode-line`: serializes value to JSON and appends `\n`.
  - `encode-lines`: serializes list of values into multi-line JSONL string.

### `exp.fs_safe` (`lib/exp/fs_safe.aln`)
Syscall-backed confinement and traversal companion:
- **Status**: Live & verified (integrated with `sys-lstat`, `sys-readlink`, `sys-readdir`, and `sys-getcwd`).
- **Capabilities**: `!fs-ro !try`.
- **Advisory only (time-of-check/time-of-use)**: every answer is computed from path strings at one instant. A process that can rename or replace components inside the tree concurrently can make a later `read-file` of an approved path reach a different object. Use these helpers to reject static escapes (symlinks, `..`, unreadable components); they are not a sandbox against concurrent writers. Alien has no descriptor-relative (`openat`/`O_NOFOLLOW`/`RESOLVE_BENEATH`) primitive yet.
- **Fail-closed resolution**: `sys-lstat` cannot report errno, so a failed `lstat` counts as "missing" only when the parent directory can be listed and lacks the name. An unlistable or unsearchable parent, an entry that is listed but cannot be stat'ed, and a regular file used as an intermediate component (`f.txt/..`) are errors, never "not a symlink". Canonicalization is linear in the number of components (`..` pops a prefix stack; per-call memoization keeps symlink farms cheap), and at most 40 symlinks are followed.
- **Functions**:
  - `symlink-p`: `(symlink-p p) -> bool` (queries `sys-lstat` checking `S_IFLNK` bitmask `40960`; `nil` whenever `lstat` fails, so use the resolvers below for confinement decisions).
  - `realpath-m`: `(realpath-m p) -> (cons t canonical-path) | (cons nil err-msg)` (`realpath -m`: missing trailing components are allowed and resolved lexically; fails closed as described above).
  - `resolve-canonical`: `(resolve-canonical workspace raw-path) -> (cons t confined-canonical-path) | (cons nil err-msg)` (canonicalizes the workspace and the path and requires the result to equal or lie beneath the canonical workspace).
  - `walk-files-safe`: `(walk-files-safe dir workspace) -> (cons t file-paths) | (cons nil err-msg)`. `dir` (relative paths resolve against `workspace`) must stay inside `workspace`, and the walk never leaves `dir`: hidden entries (names starting with `.`) are skipped; escaping, dangling and looping symlinks are ignored; symlinks to regular files inside `dir` are reported by link path; directory symlinks are not followed (an in-`dir` target is reached once through its real path); FIFOs, sockets and devices are skipped. An unreadable directory or an entry that cannot be stat'ed fails the walk with `(cons nil err)` instead of being skipped silently. Each listed directory is re-checked (still a real directory inside `dir`) after reading it, and every returned path is a child of a verified directory. Cost is linear in the size of the tree (each directory is reached by concatenating its verified parent; an 1800-deep tree walks in about 0.4 s of CPU).

### `exp.sse` (`lib/exp/sse.aln`)
Pure WHATWG Server-Sent Events (SSE) parser and OpenAI Chat Completions streaming accumulator:
- **Capabilities**: Pure, `--caps none` compatible (depends on `exp.json`).
- **WHATWG SSE Helpers**:
  - `parse-chunk-line`: `(parse-chunk-line line) -> (cons kind val)`, incremental single-line classifier (`'blank`, `'comment`, `'data`, `'event`, `'id`, `'retry`, `'other`) that decodes UTF-8 with replacement, strips a trailing line ending and drops one optional space after `:`. For `'other`, `val` is `(cons field field-value)`.
  - `sse-state-init`, `sse-state-retry`, `sse-feed-line`, `sse-feed-lf-line`, `sse-flush`: pure incremental SSE line-by-line state machine.
  - `sse-chunk-state-init`, `sse-feed-chunk`, `sse-chunk-events`: incremental arbitrary-chunk streaming SSE state machine.
  - `parse-events`: `(parse-events raw-text) -> list`, splits on `\r\n`, `\n`, or `\r`, strips optional UTF-8 BOM, ignores `: comment` lines and NUL `id:` values, joins multi-line `data:` with `\n`, persists `id:`, and dispatches on blank lines (incomplete events are discarded at EOF).
- **OpenAI Streaming Accumulator**:
  - `openai-state-init`, `openai-state-content`, `openai-state-tool-calls`, `openai-state-choice`, `openai-state-choices`, `openai-done-p`, `openai-finish-reason`: state constructor and accessors.
  - `accumulate-openai-event`: `(accumulate-openai-event state data-str) -> (cons t (list next-state delta-str)) | (cons nil err-msg)`, handles `[DONE]`, detects in-stream `{"error": ...}` payloads, rejects malformed JSON, yields immediate `choices[0].delta.content` deltas, and merges `choices[0].delta.tool_calls` across sparse numeric indices, split `function.name` chunks, empty continuation `id`/`name`, and streamed `function.arguments` fragments.
  - `parse-openai-stream`: `(parse-openai-stream raw-sse) -> (cons t (list content tool-calls)) | (cons nil err-msg)`, full-stream helper rejecting premature streams missing `[DONE]`.

### `exp.jsonrpc` (`lib/exp/jsonrpc.aln`)
Pure, strict JSON-RPC 2.0 message parser, validator, and single-line encoder. Transport framing (such as LSP `Content-Length` headers) belongs to the caller: pass only the JSON payload.
- **Capabilities**: Pure, `--caps none` compatible (depends on `exp.json`).
- **Standard Error Codes**:
  - `err-parse` (`-32700`), `err-invalid-request` (`-32600`), `err-method-not-found` (`-32601`), `err-invalid-params` (`-32602`), `err-internal` (`-32603`).
- **Validation, Parsing & Dispatch**:
  - `valid-id-p`: `(valid-id-p v) -> bool`, accepts `nil`, `'json-null`, strings, exact integers of at most 4300 decimal digits (excluding the sign), and finite `f64` values. It rejects booleans, other symbols, containers, non-finite floats and larger integers. Also exports `valid-error-code-p` and `valid-params-p`.
  - `parse-frame` / `parse-single-frame`: `(parse-frame line) -> (cons t frame-map) | (cons nil err-map)`, validates the `"jsonrpc": "2.0"` envelope and classifies `'request`, `'notification`, or `'response`. `parse-frame` also accepts non-empty arrays as `'batch` and validates each item independently. Errors carry `-32700` or `-32600` and a safe `id` (or `'json-null`).
  - `dispatch-frame`: `(dispatch-frame line handler)` parses and dispatches JSON-RPC frames to a handler callback.
- **Single-Line Encoders**:
  - `encode-request`, `encode-notification`, `encode-result`, `encode-error`, `encode-error-data`, `encode-batch` (raising on invalid inputs) and non-raising `try-encode-request`, `try-encode-notification`, `try-encode-result`, `try-encode-error`, `try-encode-error-data`, `try-encode-batch`: emit clean single-line JSON-RPC 2.0 frames with zero unescaped newlines.

### `exp.lsp` (`lib/exp/lsp.aln`)
Pure core of the zero-dependency Alien language server; [`tools/scripts/alien-lsp.aln`](../../tools/scripts/alien-lsp.aln) is its imperative shell:
- **Capabilities**: Pure, `--caps none --strict-types` compatible (imports only `result`, `exp.json_scan` and `exp.path`, which are strict-clean). The server never performs I/O: `server-handle` returns outgoing JSON bodies plus `Cmd` values (`CCheck`, `CFmt`, `CLoad`, `CExit`) that the shell executes and feeds back through `server-check-done`, `server-format-done` and `server-add-module`.
- **Protocol**: strict JSON (`json-parse`/`json-encode` over the `Json` ADT: UTF-8 validated, unpaired surrogates and duplicate keys rejected, 64 nesting levels), `Content-Length` framing (`framer-*` for buffered input with resynchronization after malformed headers, `hdr-feed`/`hdr-resync` for line-driven input; bodies over 32 MiB and header blocks over 8 KiB are refused), and JSON-RPC 2.0 validation with `-32700`, `-32600`, `-32601`, `-32602` and LSP `-32002`/`-32803` errors. Batches are answered as one array.
- **Positions and URIs**: `offset-to-pos`/`pos-to-offset` map byte offsets to UTF-8, UTF-16 or UTF-32 positions (lines end at `\n`, `\r\n` or `\r`; out-of-range positions clamp); `uri-to-path` accepts `file://` URIs with an empty or `localhost` authority and rejects remote hosts, queries, fragments, NUL, encoded `/`, malformed escapes, invalid UTF-8 and `.`/`..` segments.
- **Indexing**: `read-source` is a position-tracking reader that mirrors `try-parse-lisp` (identical error texts, the same soft-error override rules) and recovers past errors; `index-source` extracts `def`, `def-`, `defun`, `defun-local`, `defmacro`, `struct` (with its generated names), `data` constructors, `type`, `extern-c`, `export-c`, `import` and `module` members with ranges, signatures, effects and `;;` docblocks, and reports any disagreement with `try-parse-lisp`.
- **Features**: lifecycle, full and incremental `didChange`, `documentSymbol`, `workspace/symbol`, `hover` (docblocks, signatures, effects, locals and builtin docs, extended from `docs/api-reference.md` by `server-with-api-docs`), `definition` (current document, local binders and imported modules), `references`, `completion` (locals, definitions, `alias/name` imports, builtins, keywords), reader diagnostics and compiler diagnostics mapped from `alien --json` output, and formatting through alien-fmt.
- **Shell**: run the compiled binary (`build/alien-run --build-only tools/scripts/alien-lsp.aln` prints its path) as the editor's server command; `alien-run` itself gives scripts an empty stdin. A pipe stdin is read exactly (headers with `read-line`, each body with `head -c N` on `/proc/<pid>/fd/0`); socket stdin falls back to line reads, so socketpair clients (VS Code, Neovim) launch `sh -c 'cat | exec "$0"' <binary>`. `--oneshot-index FILE`, `--replay FILE` and `--self-test` work through `alien-run`.

### `exp.prop` (`lib/exp/prop.aln`), `exp.prop_json`, `exp.prop_try`
QuickCheck-style property testing with integrated rose-tree shrinking:
- **Capabilities**: `exp.prop` is pure and compiles with `--caps none --strict-types`; [`prop_json.aln`](prop_json.aln) (JSON reports through `exp.sjson`) is pure but gradual, because `exp.sjson` values are; [`prop_try.aln`](prop_try.aln) needs `!try`.
- **Randomness**: `PropRng` is SplitMix64 kept in two 32-bit fixnum halves, bit-exact with the reference `splitmix64.c` (`rng-from-seed`, `rng-next`, `rng-u64-hex`, `rng-below`, `rng-range`, `rng-unit-f64`, `rng-fold`). There is no global state: trial `i` of seed `s` always uses `(rng-fold (rng-from-seed s) i)` at size `i mod (max-size + 1)`.
- **Generators**: a `(Gen a)` maps a state and a size to a `(Rose a)` whose children are a lazy `LSeq` stream of shrink candidates, simplest first, so every combinator shrinks automatically and a candidate is built only when the shrinker reaches it (custom trees use `make-rose`, `rose-list` and the `lseq-*` helpers): `gen-const`, `gen-bool`, `gen-i64-range`, `gen-i64` (biased toward `0`, `+-1`, `+-2^31`, `+-(2^60-1)` and other limits), `gen-f64` (signed zeros, subnormals, and optionally `+-inf`/NaN), `gen-ascii-str`, `gen-utf8-str`, `gen-bytes`, `gen-str-from`, `gen-sym`, `gen-list`, `gen-list-range`, `gen-list-n`, `gen-vec`, `gen-map`, `gen-pair`, `gen-one-of`, `gen-elements`, `gen-frequency`, `gen-map-val`, `gen-bind`, `gen-filter` (at most 100 retries, then the case is discarded), `gen-sized`, `gen-resize`, `gen-no-shrink`, and `gen-sexp` (text that `parse-lisp` reads as one form, from the `Sexp` ADT).
- **Running**: `prop-for-all` (bool predicate), `prop-for-all-verdict` (`Pass`/`Fail msg`/`Discard`), `prop-check`, and `prop-check-suite` run trials until the requested number pass, then greedily shrink the first failure within `shrink-budget` evaluations (a budget of 0 reports the original without expanding any candidate), so a run always ends. A `PropReport` records `seed`, `trial`, `size`, `shrink-steps`, `shrink-attempts`, `shrink-path`, `original`, `minimal` and `error`. Rerunning with `only-trial` reproduces the failure exactly, and `prop-replay` rebuilds the typed minimal value. `prop-format-report` and `prop-format-suite` render text; `exp.prop_json` renders JSON.
- **Errors**: `prop-check` lets a raising property abort. `exp.prop_try/prop-check-try` traps each evaluation with `xa-try`, so the error is shrunk and reported as `raised: <message>`.
- **CLI**: [`tools/scripts/alien-prop.aln`](../../tools/scripts/alien-prop.aln) runs law suites for `exp.sjson`, `exp.json`, `exp.jsonl`, `exp.str`, `exp.path`, `parse-lisp`/`format-sexp`, sorting, HAMT maps and `pvec`s (`--seed`, `--trials`, `--suite`, `--prop`, `--trial`, `--json`, `--list`, `--self-test`; `--suite demo` shows deliberately false laws being shrunk).

### `exp.regex` (`lib/exp/regex.aln`)
Pure, zero-dependency regular expressions with a linear-time guarantee: a parser and Thompson NFA compiler feed a Pike VM that keeps at most one thread per NFA state and input byte, so every search is O(N * M) for N subject bytes and M NFA states. Nothing backtracks, so patterns such as `(a+)+b`, `(a|aa)+b`, `(a*)*b` and thirty `a?` followed by thirty `a` stay linear (`tests/exp_regex_redos_test.aln` checks each on 5000-byte inputs in well under 25 ms). Yes/no searches of subjects of 256 bytes or more run on a lazily built DFA over the same program when the pattern has no assertion other than `\A`; its cache is bounded and cleared when full, so the bound still holds.
- **Capabilities**: Pure, `--caps none --strict-types` compatible (imports only `result`).
- **Semantics**: byte-oriented, matching Python `re` on bytes patterns: leftmost-first alternation, greedy and lazy repeats, captures from the last iteration, and an optional repeat iteration that matches empty ends its loop (`(a|)*` on `aa` captures `(2,2)`, as in Python and Perl). `\d`, `\w`, `\s` and `\b` are ASCII, `(?i)` folds ASCII letters only, `.` excludes `\n` unless `(?s)`, and `$` also matches before a final `\n` (`\z` is the absolute end). Differences from Python: `\B` matches an empty subject (as in Perl and Go), inline flags such as `(?i)` apply to the rest of the enclosing group rather than the whole pattern, and a `{` that does not start a valid counted repeat is an error instead of a literal (so is `{,}`, which Python reads as `*`).
- **Syntax**: literals and escaped metacharacters, `.`, `\d \D \w \W \s \S`, `\n \r \t \f \v \a \0 \xHH`, classes (`[a-z0-9_]`, `[^...]`, a leading `]` or a leading or trailing `-` is literal, escapes and `\b` (backspace) inside), anchors `^ $ \A \z \b \B`, `|`, `(...)`, `(?:...)`, `*`, `+`, `?`, `{m}`, `{m,}`, `{m,n}`, `{,n}` and their lazy `?` forms, and flags `(?ims)`, `(?-i)`, `(?i:...)` (`m` makes `^`/`$` match at line breaks, `s` lets `.` match `\n`). Lookaround, backreferences, named groups, possessive repeats, `\Z` and octal escapes are rejected with a clear error.
- **Limits**: patterns of at most `max-pattern-len` (8192) bytes, `max-states` (1000) NFA instructions, `max-repeat` (1000) per counted repeat, `max-depth` (64) nested groups and `max-groups` (32) capture groups. The NFA size is computed before anything is expanded, so `a{999999}`, `(a{30}){40}` and deep nesting fail as `(r/Err "regex: ...")` without large allocations or deep recursion; a quantified group that can match empty is compiled twice (non-empty and empty iteration copies), which counts toward the state limit. A `{0}` repeat or a repeat of an empty body (such as `(?:){1000}`) matches only the empty string and compiles to nothing, so nested ones like `(?:(?:(?:){1000}){1000}){1000}` compile in microseconds; capture groups under `{0}` keep their numbers and stay unset.
- **API**:
  - `regex-compile`: `(regex-compile pattern) -> (r/Result Regex str)`; `regex-pattern` and `regex-group-count` read a compiled `Regex`.
  - `regex-match-p` (match anywhere) and `regex-full-match-p` (match all of the subject): `(regex-match-p re s) -> bool`.
  - `regex-find` and `regex-find-at` (search from a byte offset; `^` and `\b` still see the bytes before it): `-> (? RegexMatch)`. A `RegexMatch` has `regexmatch-start`, `regexmatch-end`, `regexmatch-text`, `regexmatch-groups` (an `i64-vec` of start and end offsets for groups 1..n, `-1` when a group did not participate) and `regexmatch-subject`; `regex-group`, `regex-group-start`, `regex-group-end` (group 0 is the whole match, out-of-range groups give `nil`/`-1`) and `regex-groups` read it.
  - `regex-find-all`: `(regex-find-all re s) -> (list RegexMatch)`, non-overlapping and left to right with Python 3.7+ rules for empty matches: after an empty match at offset e, the next match may start at e only if it is not empty, so `a*` over `bbb` yields four empty matches and every iteration terminates. Each search is O(N * M), but a search may read past its match to settle priorities, so iterating (`regex-find-all`, `regex-replace-all`, `regex-split`) can cost O(N^2 * M) on adversarial pattern and subject pairs, as in RE2 and Rust `regex`.
  - `regex-replace` (first match) and `regex-replace-all`: `(regex-replace-all re s template) -> str`, where `$0`..`$9` and `${n}` insert group n (empty when unset or undefined), `$$` is a literal `$` and any other `$` stays literal.
  - `regex-split` and `regex-split-n` (at most n splits; n <= 0 means all): `(regex-split re s) -> (list str)`, the pieces between matches as Python `re.split` returns them without captured groups.
  - `regex-escape`: `(regex-escape s) -> str`, a pattern that matches s literally.
- **Tests**: `tests/exp_regex_test.aln` (every construct, capture semantics, empty matches, NUL and high bytes, malformed patterns) and `tests/exp_regex_redos_test.aln` run in `./tests/run_exp_pkg_test.aln regex` at `-O1`, `-O2` and GC64K, plus an AArch64 `-O2` run under `qemu-aarch64` (`[SKIP]` without it). The engine was also checked against Python `re` on tens of thousands of random patterns and subjects.

### `exp.deflate` (`lib/exp/deflate.aln`)
Zero-dependency RFC 1951 DEFLATE, RFC 1950 zlib and RFC 1952 gzip codec:
- **Capabilities**: Pure, `--caps none --strict-types` compatible (imports only `result`).
- **Checksums**: `crc32` / `crc32-update` (IEEE 802.3, reflected polynomial `0xEDB88320`, 256-entry table, slicing-by-4 from 2 KiB of input) and `adler32` / `adler32-update` (RFC 1950, both sums reduced every 5552 bytes). The `-update` forms continue a running value, like zlib's `crc32(crc, buf)`.
- **Decoders**: `deflate-decompress`, `zlib-decompress` and `gzip-decompress`, plus `-limit` variants taking `max-out-bytes`, return `(Ok bytes)` or `(Err msg)` and never raise. They decode all three block types (stored with `LEN == ~NLEN`, fixed, dynamic with code length repeats 16/17/18) through canonical tables that reject oversubscribed and incomplete code sets (a lone 1-bit code and an empty distance set are accepted, as in zlib), and reject length codes 286/287, distance codes 30/31, distances before the start of output, truncated input and bytes after the end of the stream.
- **Decompression bombs**: every write is checked against `max-out-bytes` before it happens (default `16 MiB`, `default-max-out-bytes`; a negative cap acts as 0 and one above the runtime's 64 MiB string limit as 64 MiB), failing with `(Err "deflate: output exceeds limit")`. Output is built from 4 KiB pages, so memory follows the bytes actually produced: a 100 MiB bomb fails at a 64 KiB cap in about 1 ms.
- **zlib framing**: CM = 8, CINFO <= 7, FCHECK, FDICT = 0 (preset dictionaries are rejected), Adler-32 trailer, no trailing bytes.
- **gzip framing**: magic `1f 8b`, CM = 8, reserved FLG bits clear, FEXTRA/FNAME/FCOMMENT skipped, FHCRC verified, CRC-32 and ISIZE checked per member. Concatenated members are decoded and joined (RFC 1952 section 2.2) under one shared cap; empty input, trailing garbage and zero padding are rejected.
- **Encoders**: `deflate-compress`, `zlib-compress` and `gzip-compress` (level 6), plus `-level` variants (0 stores, 1..3 greedy, 4..9 lazy matching with zlib's good/lazy/nice/chain table; a negative level means 6, above 9 means 9). A hash-chain LZ77 matcher over the 32 KiB window feeds blocks that are emitted as the smallest of stored, fixed and dynamic Huffman (length-limited codes, run-length coded headers); ratios are on par with zlib at the same level (Alien source 3.7x, JSON 3.7x, English prose 2.8x, repetitive data over 900x). `gzip-compress-opts` adds FNAME, FCOMMENT, FEXTRA, MTIME and FHCRC (`GzipOpts`). Incompressible input falls back to stored blocks, which add at most 42 bits per 16 KiB block (zlib framing adds 6 bytes, gzip 18), so inputs up to 64 MiB minus 24 KiB always fit the output string (`gzip-compress-opts` also needs room for its header fields).
- **Tests**: `./tests/run_exp_pkg_test.aln deflate` runs `tests/exp_deflate_test.aln` (-O1, -O2, GC64K and AArch64), the ratio checks on real files and the bomb timing check `tests/exp_deflate_bomb_time.aln`.

### `exp.crypto` (`lib/exp/crypto.aln`)
Pure, zero-dependency RFC-verified cryptography suite (imports only `result`):
- **Capabilities**: Pure, `--caps none --strict-types` compatible. Every fallible operation returns `(res/Result str str)` instead of raising.
- **Constant-Time & Codecs (RFC 4648)**:
  - `ct-eq`: constant-time equality over equal-length byte strings without short-circuiting on mismatch.
  - `hex-encode`, `hex-decode`: lowercase encoding and strict even-length decoding (rejecting whitespace and non-hex characters).
  - `base64-encode`, `base64-decode`, `base64url-encode`, `base64url-decode`, `base64url-nopad-encode`, `base64url-nopad-decode`: strict alphabet enforcement (`+/` vs `-_`), canonical `=` padding validation, and zero trailing-bit checks.
- **Hashes, MAC & KDFs (FIPS 180-4, RFC 2104 / 4231 / 5869 / 2898 / 6070)**:
  - `sha256`, `sha256-hex`, `sha512`, `sha512-hex`: streaming zero-copy block hashing; SHA-512 uses exact split 32+32-bit unsigned 64-bit arithmetic with zero 61-bit fixnum truncation.
  - `hmac-sha256`, `hmac-sha256-hex`, `hmac-sha512`, `hmac-sha512-hex`: handles keys shorter and longer than block size (64 / 128 bytes).
  - `hkdf-extract`, `hkdf-expand`, `hkdf-sha256`: RFC 5869 Extract/Expand over SHA-256; `hkdf-expand` and `hkdf-sha256` take `(prk info length)` and `(salt ikm info length)`, rejecting `length < 0` or `length > 255 * 32` with `(res/Err ...)`.
  - `pbkdf2-hmac-sha256`: RFC 2898 / RFC 6070 key derivation over `(password salt iterations dklen)` with precomputed HMAC midstates, rejecting `iterations <= 0` or `dklen <= 0`.
- **AEAD (RFC 8439)**:
  - `chacha20-block`, `chacha20-xor`, `poly1305-mac`, `chacha20-poly1305-seal`, `chacha20-poly1305-open`: validates 32-byte keys, 12-byte nonces, and 32-bit block counter bounds; `chacha20-poly1305-open` verifies the 16-byte tag in constant time before decrypting and rejects any 1-bit flip in AAD, ciphertext, or tag.
- **Public-Key (RFC 7748 / RFC 8032)**:
  - `x25519`, `x25519-base`: Curve25519 Montgomery ladder in 15-limb radix-2^17 `GF(2^255 - 19)` arithmetic with exact scalar clamping, bit-255 masking of `u`, non-canonical `u` reduction, and constant-time rejection of all-zero low-order shared secrets via `(res/Err "crypto: low-order point")`.
  - `ed25519-public-key`, `ed25519-sign`, `ed25519-verify`: deterministic Ed25519 signing with masked fixed-window base-point multiplication, and strict verification enforcing canonical `S < L`, canonical `R`/`A` decoding, and small-order point rejection.
- **Tests**: `tests/exp_crypto_test.aln` runs all official FIPS 180-4, RFC 4231, RFC 5869, RFC 6070, RFC 8439, RFC 7748 (including the 1,000-iteration test and low-order points), and RFC 8032 (vectors 1..5 plus malleability and torsion checks) in `./tests/run_exp_pkg_test.aln crypto` across `-O1`, `-O2`, GC64K, and AArch64 `-O2` (`qemu-aarch64`).

### `exp.wasm` (`lib/exp/wasm.aln`)
Pure WebAssembly binary decoder, static validator and fuel-bounded interpreter. It runs real `alien --target wasm32-unknown-unknown` binaries (GC, closures, tail calls, BigInts, floats) with output identical to the native build.
- **Capabilities**: Pure, `--caps none --strict-types` compatible (imports only `result`). Every malformed module, validation failure, trap and exhausted limit is a `(r/Err "wasm: ...")`; nothing raises.
- **Decoding**: exact magic and version, LEB128 at canonical maximum widths (5 bytes for u32/s32, 10 for s64) with unused-bit checks, sections in strict order (custom sections anywhere), each consumed exactly, UTF-8 names, and caps on module bytes, entry counts, locals, body size and `br_table` length that bound the time and memory hostile input can cost (label lookups are logarithmic in the nesting depth and repeated `br_table` targets are checked once).
- **Validation**: the spec algorithm over every body (operand stack heights and types, polymorphic stacks after `unreachable`/`br`/`return`/`throw`, block, loop and `if` signatures, label depths and `br_table` arities, immutable `global.set`, `align <= log2(width)`, memory, table, data, element and tag indices, constant expressions, start function, unique export names). Each body is then compiled to a slot-addressed code vector with resolved branch targets.
- **Language**: Wasm 1.0 plus what Alien's wasm32 backend emits: multi-value, sign extension, saturating truncation, bulk memory (`memory.copy`, `memory.fill`, `memory.init`, `data.drop`), tail calls, extended constants, legacy exception handling (`try`, `catch`, `catch_all`, `throw`, `rethrow`, `delegate`), typed `select`, several funcref tables and `v128` locals, loads, stores and constants. Other SIMD, reference-type and table instructions, GC, threads, multiple memories and non-function imports fail as `"wasm: unsupported: ..."`. `wasm-mvp-config` accepts exactly Wasm 1.0.
- **Execution**: values live in 32-bit slots (an i64 or f64 is a lo/hi pair, floats are IEEE bit patterns), so integer arithmetic wraps exactly and float results are bit-exact (round-to-nearest-even conversions, NaN operands propagate quieted, new NaNs are canonical). Traps include `"wasm: trap: integer divide by zero"`, `"... integer overflow"`, `"... invalid conversion to integer"`, `"... out of bounds memory access"`, `"... indirect call type mismatch"`, `"... uninitialized element"` and `"... unreachable"`; an uncaught exception is `"wasm: uncaught exception"`. Each executed instruction costs one unit of fuel (`"wasm: out of fuel"`), and call depth and value-stack slots are capped (`"wasm: call stack exhausted"`). Linear memory uses 64 KiB pages up to `max-pages`, and `memory.grow` past it returns -1. Throughput is 50M to 80M instructions per second at `-O2` on x86-64.
- **Limits** (`wasm-default-config`; `make-wasmconfig` and the `wasmconfig-with-*` updaters change them): 256 pages (16 MiB), call depth 1024, 1M value slots, 100M fuel per invocation, 16 MiB modules, 50000 locals and 7654321-byte bodies per function, 65520 `br_table` entries and 1M table elements.
- **API**:
  - `wasm-decode` / `wasm-decode-with`: `(wasm-decode bytes) -> (r/Result WasmModule str)`; `wasm-validate` checks and compiles a decoded module, and `wasm-compile` / `wasm-compile-with` do both steps. `wasm-export-names`, `wasm-import-names` (`"module.field"`) and `wasm-func-count` inspect a module.
  - `wasm-instantiate`: `(wasm-instantiate m hosts) -> (r/Result WasmInstance str)`, where `hosts` is a `(map str HostFn)` keyed `"module.field"` and a `HostFn` is a pure `(fn ((list WasmVal)) (r/Result (list WasmVal) str))` (an `Err` traps as `"wasm: host: <message>"`). It applies data and element segments and runs the start function.
  - `wasm-invoke` / `wasm-invoke-fuel`: `(wasm-invoke-fuel inst "name" args fuel) -> (r/Result WasmOutcome str)`. `wasmoutcome-vals` holds the results, `wasmoutcome-fuel` the fuel left and `wasmoutcome-inst` the updated instance; instances are immutable values, so the original instance still holds the state before the call.
  - `wasm-memory-read`, `wasm-memory-write`, `wasm-memory-size` and `wasm-global-get` (exported globals) access an instance.
  - Values: `WI32`, `WI64`, `WF32`, `WF64`, `WV128` with the builders `wasm-i32`, `wasm-i64`, `wasm-i64-hl`, `wasm-f32`, `wasm-f32-bits`, `wasm-f64`, `wasm-f64-hl` and the readers `wasm-val-i64`, `wasm-val-f64`, `wasm-val-str`, `wasm-vals-str` (`"i32:-1 f64:0x3ff8000000000000"`).
- **Tests**: `tests/exp_wasm_test.aln` (479 checks built with an in-test assembler: integer, float and conversion semantics, memory, bulk memory, control flow, calls, tables, host imports, globals, exceptions, `v128`, every limit, malformed and invalid modules and Wasm 1.0 mode) and `tests/exp_wasm_e2e_test.aln` (Alien programs compiled to wasm32 at `-O1` and `-O2`, run in `exp.wasm` and compared with the native binary, plus runtime errors and an `export-c` call) run in `./tests/run_exp_pkg_test.aln wasm` at `-O1`, `-O2` and GC64K, plus an AArch64 `-O2` run under `qemu-aarch64` (`[SKIP]` without it). The section also runs `tests/exp_wasm_scale_test.aln` (`--caps io`), which requires a 100000-slot table with 2000 active element segments to instantiate in under 100 ms and 5000 nested blocks with a 60000-entry `br_table` to validate in under 200 ms. The suite's fixtures and thousands of random valid and mutated modules were also checked against Node's `WebAssembly.validate` and `WebAssembly.Instance`, and thousands of mutated Alien binaries were decoded and run without a crash. Compiled to wasm32, the `exp.wasm`, `exp.regex` and `exp.prop` suites pass when run inside `exp.wasm` (3.5 billion instructions for the interpreter running its own suite).

## Scripting Extensions (`SCRIPTING.md`)

Six additional opt-in modules support executable Alien scripts (`#!/usr/bin/env alien-run`), test harnesses, benchmarks, and developer tooling without growing the embedded stdlib. See [`SCRIPTING.md`](SCRIPTING.md) for the full `build/alien-run` CLI reference, examples, and exact per-function capability tiers.

| Module | File | Capabilities (max) | Role |
|---|---|---|---|
| `exp.str` | [`str.aln`](str.aln) | `pure` (`--caps none`) | String predicates, search, trimming, splitting, formatting, strict int parsing, sorting/stats, and hex encoding/decoding |
| `exp.sjson` | [`sjson.aln`](sjson.aln) | `pure` (`--caps none`) | Strict RFC 8259 JSON with reserved-symbol sentinels for `null`/`true`/`false`, separate from decoded strings and containers, plus `encode`/`encode-pretty`/`decode` and typed `jget-*` accessors |
| `exp.cli` | [`cli.aln`](cli.aln) | `pure` (`--caps none`) | Result helpers (`ok`/`err`/`ok-p`/`unwrap-or`), declarative typed `parse-args`, and `format-usage` |
| `exp.sh` | [`sh.aln`](sh.aln) | `pure` + `!io !fs-ro !fs !exec !actors !try` | Pure path helpers, zero-fork `!fs-ro` queries (`cwd`, `abs-path`, `symlink-p`, `exists-p`, `file-p`, `dir-p`, `exec-p`, `file-size`, `rand-hex`), canonicalization with `realpath` (allows a missing final component) or `realpath-existing` (requires the full path to exist), `!fs !try` `write-atomic`, env/temp/tool discovery, and subprocess / parallel actor execution (`exec-*`, `run-parallel`) |
| `exp.bench` | [`bench.aln`](bench.aln) | `pure` + `!io !fs !exec` | Pure i64/f64 statistics, exact fixed-decimal formatting & ratio gates, `time-cmd-reps`, and interleaved A/B `run-ab-bench` |
| `exp.testkit` | [`testkit.aln`](testkit.aln) | `pure` + `!fs-ro !exec !try` | Zero-fork `check-assembled`, `backend-entry`/`compile-aln`, `[SKIP]` log scanning (`skip-scan`/`skip-tools`), and `expect-*` assertions |

## Experimental ML Extension (`exp.ml.*`, [`docs/ML-GUIDE.md`](../../docs/ML-GUIDE.md), [`docs/EXP-ML.md`](../../docs/EXP-ML.md))

Opt-in full-stack machine learning extension under `lib/exp/ml/` (with optional native host-device runtime daemon under `ext/ml/`, standalone test runner `tests/ml/run_ml_tests.aln`, and step-by-step walkthrough examples under `examples/ml/guide/`):

- **M0 Numeric Substrate (`--caps none`)**: `exp.ml.num`, `exp.ml.bin_codec` (exact Boldo-Melquiond round-to-odd `f32-fma` + IEEE LE codecs), `exp.ml.math_pure`, `exp.ml.philox`.
- **M1 Alien-S-GPU & PTX (`--caps none`)**: `exp.ml.gpu_ir`, `exp.ml.gpu_fe`, `exp.ml.gpu_verify`, `exp.ml.simt_sim`, `exp.ml.kernels`, `exp.ml.ptx_emit`, `exp.ml.ptx_parse`, `exp.ml.ptx_interp`.
- **M2 Host-Device Runtime & Strided Tensors**: `exp.ml.cpu_emit` (`--caps none`), `exp.ml.runtime` (`ext/ml/alien_ml_rt.c`), `exp.ml.shape` (`--caps none`, `--verify-native` + Lean 4 verified), `exp.ml.tensor` (`--caps none`), `exp.ml.ops` (`--caps none`), `exp.ml.exec_rt`.
- **M3 Pure Autodiff & Kernel Fusion**: `exp.ml.autograd` (`--caps none`), `exp.ml.graph` (`--caps none`), `exp.ml.fuse` (`--caps none`), `exp.ml.fuse_rt`.
- **M4 Models, Optimizers & Checkpoints**: `exp.ml.nn` (`--caps none`), `exp.ml.optim` (`--caps none`), `exp.ml.ckpt` (strict duplicate-key-rejecting `.safetensors` + resumable checkpoints), `examples/ml/train_minigpt.aln`.
- **M5 Distributed Training**: `exp.ml.dist` (DDP, ZeRO-1, FSDP, 1D Tensor Parallel, 2x2 DPxTP, daemon TCP ring + `dlopen("libnccl.so.2")`), `examples/ml/train_ddp_minigpt.aln`.
- **M6 CUDA Certification & Practical Guide**: `lib/exp/ml/cuda_ops.aln` (CUDA PTX op kernels), `ext/ml/rt_cublas.h` (dynamic `libcublas` GEMM/BMM + `cublasGemmEx` loader), `ext/ml/rt_device_abi.h` (SDK-free CUDA Driver / `cuBLAS` / `NCCL` types shared by the daemon and the mocks), `ext/ml/mock_libcublas.c` (CPU-only mock cuBLAS harness), `tests/ml/m6_cuda_cert_test.aln` (CUDA certification test suite), `examples/ml/guide/` (guide examples), and [`docs/ML-GUIDE.md`](../../docs/ML-GUIDE.md).
- **M7 Modern GPU ML, Benchmarks & Language Uplift (Wave-T7, zero `!dyn`)**: `exp.ml.mixed_precision` (`--caps none`, `bf16`/`f16` autocast + `GradScaler` + FP32 master-weight `AdamW` + Tensor Core `cublasGemmEx`), `exp.ml.flash_attn` (`--caps none`, tiled online-softmax FlashAttention-2 fwd/bwd + warp `mma.sync` / `cp.async`), `exp.ml.bpe` / `exp.ml.hf_gpt2` / `exp.ml.lora` (`examples/ml/gpt2_lora_demo.aln`, byte-level BPE + HuggingFace `.safetensors` + KV-cache + LoRA), `exp.ml.defkernel` / `exp.ml.air_ptx` / `exp.ml.pytree_uniq` (staged `defkernel` macro, AIR-L->PTX bridge, static PyTree donation), `bench/ml/` (Alien-ML vs. PyTorch harness), and `tests/ml/m7_*_test.aln`.
