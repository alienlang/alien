# Mini-Alien 7-Language Benchmark Specification

All 7 implementations (`mini_alien.aln`, `mini_alien.py`, `mini_alien.js`, `mini_alien.c`, `mini_alien.rs`, `mini_alien.go`, `mini_alien.erl`) MUST expose the exact same CLI and produce **100% bit-for-bit identical stdout** on all 4 workloads:

## CLI Interface
```
<bin> parse-audit <aln-file>
<bin> eval-symbolic <bench/workload_eval.aln>
<bin> parallel-batch <corpus-root> <workers>
<bin> live-codegen <n-funcs> <iters-per-func>
```

The first three Alien workloads run from an ordinary compiled binary. For `live-codegen`, use the compiler-linked ELF that [`run_bench.aln`](run_bench.aln) builds; a plain `alien --file ... --out-elf ...` build does not embed the JIT compiler. To run the one-shot Alien arm from the repository root:

```bash
build/alien-compiler --jit-aln bench/mini_alien.aln --call bm-live-codegen --args '(20 50000)' --raw
```

## Exact Output Formats & Semantics

### 1. `parse-audit <aln-file>`
- Parse all top-level S-expressions (supporting `;...\n` comments, `"..."` strings with `\"`/`\\`/`\n`/`\t`/`\r`, `'x` -> `(quote x)`, `#(...)` vector literals, dotted pairs `(a . b)`, signed arbitrary integers / 64-bit ints, case-insensitive symbols lowercased).
- Representation-independent AST node count (`count_nodes`):
  - Atom (`nil`, `t`, symbol, integer, string): `1`
  - Empty list `()`: `1` (same as `nil`)
  - Non-empty proper list `(e1 ... ek)`: `1 + sum(count_nodes(e_i))`
  - Improper dotted list `(e1 ... ek . tail)` (`tail != nil`): `1 + sum(count_nodes(e_i)) + count_nodes(tail)`
  - Vector `#(e1 ... ek)`: `1 + sum(count_nodes(e_i))`
- Static audit across all top-level `(defun name (params...) body)`, `(defun-local name (params...) body)`, `(def name (params...) body)`, and `(def- name (params...) body)`:
  - Collect `arities[name] = len(params)` and top-level `(defvar name ...)` into `globals`.
  - Builtins = all 126 Alien builtins (the 113 original builtins plus 13 v2 1-token defaults `len at put str sym int cat sub byte get has del map`):
    `cons car cdr cadr cddr caar cdar list null not pairp symbolp stringp numberp functionp eq equal append reverse length nth elt assoc member + - * / mod < > <= >= = string-length string-ref substring string-append string-downcase char-code symbol-to-string string-to-symbol string-to-number number-to-string format-sexp parse-lisp format-program print print-err read-file write-file cli-args apply funcall error vec vec-ref vec-set vec-len vecp make-map map-get map-put map-del map-has map-len map-keys mapp bytes-byte bytes-u32 bytes-u64 bytes-concat bytes-patch-u32 bytes-write-file bytes-u32-at bytes-u64-at char-code-at string-eq-at string-find string-join xa-jit-call fx+ fx- fx* fx/ fxmod fx< fx> fx<= fx>= fx= fxand fxor fxxor fxshl fxshr spawn self pidp send recv recv-timeout monitor node-listen node-connect make-pid sys-argv sys-stat sys-mkdir sys-rename sys-unlink sys-time-ns sys-readdir sys-exec len at put str sym int cat sub byte get has del map`
  - Special forms (24):
    `quote if let let* and or cond case lambda progn setq while catch-return return-val values mv-let bind defun defun-local def def- defvar struct export`
  - Walk every defun body with lexical `bound` set (`let` parallel, `let*` sequential, `lambda` params, `mv-let` vars, `quote` skipped, `case` skips key datums and checks branch bodies):
    - Issue if bare symbol not in `bound | arities | globals | builtins | {t, nil}`.
    - Issue if head of call is in `bound` (call-local) or in `arities` with wrong arg count or unknown non-special/non-builtin.
- Print exact line:
  `AUDIT defuns=<D> forms=<F> nodes=<N> issues=<I>`

### 2. `eval-symbolic <bench/workload_eval.aln>`
- Parse & evaluate all top-level `defun` forms in `<file>`, then call `(bench-main)` with 0 args.
- Must support: `defun`, `quote`, `if`, `let`, `let*`, `and`, `or`, `cond`, `lambda`, `progn`, tail-call optimization (50,000-depth self/mutual recursion!), closures, lists, symbols, ints (64-bit), strings, `make-map`/`map-get`/`map-put`/`map-len`, `funcall`, and core arithmetic/list builtins used in `bench/workload_eval.aln`.
- Print exact line:
  `EVAL <sexp-formatted-result>`

### 3. `parallel-batch <corpus-root> <workers>`
- Fixed 18-file list repeated 4 times (`72` jobs total):
  `src/xa_ir_asm.aln`, `src/xa_stdlib.aln`, `src/xa_stdlib_embed.aln`, `src/xa_air.aln`, `src/xa_air_lower.aln`, `src/xa_air_rt_w1_data.aln`, `src/xa_be_x64.aln`, `src/xa_be_a64.aln`, `src/xa_comp_mac.aln`, `src/xa_comp_traits.aln`, `src/xa_comp_types.aln`, `src/xa_comp_o2.aln`, `src/xa_comp_caps.aln`, `src/xa_comp_mod.aln`, `tools/xa_cli.aln`, `tools/xa_xao_linker.aln`, `tools/xa_eval_ext.aln`, `tools/xa_self_test.aln`.
- **Frozen corpus (`bench/corpus.tar.gz`, `bench/corpus.sha256`)**: These exact 18 files are frozen at commit `dc287ba6eed759bb53c734840b1c56c1e591eaeb` into the reproducible archive [`corpus.tar.gz`](corpus.tar.gz) with per-file SHA-256 digests in [`corpus.sha256`](corpus.sha256), so `parallel-batch` timings and counts stay invariant across repository refactors and file splits. [`run_bench.aln`](run_bench.aln) extracts `bench/corpus.tar.gz` into the gitignored directory `build/bench_corpus/` (cached on a `.stamp` matching `bench/corpus.sha256`), verifies every file's SHA-256 digest and rejects symlinks or path traversal fail-closed, and passes `build/bench_corpus` as `<corpus-root>` to all 7 implementations. (`tar` and `gzip` are preflighted only when extraction is needed; core build/test gates never depend on them.)
- Dispatch all 72 jobs across parallel workers (Alien's persistent work-stealing `pmap` pool, Python `ProcessPoolExecutor`, Node.js `worker_threads` with `SharedArrayBuffer` + `Atomics.add`, C `pthreads`, Rust scoped threads, Go goroutines with `sync.WaitGroup` + `atomic.Int64`, Erlang BEAM `spawn_link` process pool). For Alien, `<workers>` selects the serial path at `1` or below and the runtime-managed pool otherwise; it does not set that pool's size.
- **Erlang scheduler fairness (`+S 4:4`)**: The harness compiles (`ERL_AFLAGS="+S 4:4" erlc ...`) and runs (`erl +S 4:4 -noshell ...`) Erlang with 4 BEAM schedulers online so BEAM does not pay an artificial startup/coordination tax spawning 100+ idle schedulers on high-vCPU hosts, while matching the 4-worker concurrency of `parallel-batch`.
- Each worker reads the file, parses all S-expressions, counts `(defuns, forms, nodes)` using the exact `count_nodes` rule above.
- Sum across all 72 jobs and print exact line:
  `PAR files=72 defuns=<D> forms=<F> nodes=<N>`

### 4. `live-codegen <n-funcs> <iters-per-func>`
- Default test call: `live-codegen 20 50000`.
- For each `k` in `0 .. n-funcs - 1`, dynamically generate at runtime a function `gen_fn_<k>(n)` computing:
  - `acc = k + 7`
  - `m = k * 7 + 13`, `c = k * 11 + 31`, `d = k + 3`
  - For `i = 0` to `n - 1`:
    - If `acc % d == 0`: `acc = (acc * m + c + i * 3) % 1048576`
    - Else: `acc = (acc * (m + 2) + c + i) % 1048576`
  - Return `acc`.
- Compile/load and execute each generated function cleanly using the language's real runtime codegen mechanism:
  - Alien: `(xa-jit-call forms fn-name (list n))` (in-process W^X JIT)
  - Python: `exec(src, ns)` + `ns[fn_name](n)`
  - Node.js: `new Function("n", src)` + `fn(n)` (V8 runtime compilation)
  - C: emit C file -> `gcc -O2 -shared -fPIC` -> `dlopen`/`dlsym` -> call -> `dlclose` + unlink
  - Rust: emit `.rs` cdylib -> `rustc -O --crate-type cdylib` -> `dlopen`/`dlsym` (via tiny `extern "C"` FFI to `libc` `dlopen`) or standalone binary -> call -> unlink!
  - Go: emit `.go` plugin source -> `go build -buildmode=plugin -o gen_k.so gen_k.go` -> `plugin.Open`/`Lookup` -> call -> unlink
  - Erlang: emit Erlang module source -> in-process `erl_scan:string/1` + `erl_parse:parse_form/1` + `compile:forms/2` + `code:load_binary/3` -> call `Mod:gen_fn(iters)` -> `code:delete/1` + `code:purge/1`
- Sum all `n-funcs` returned values into `checksum` and print exact line:
  `CODEGEN n=<n-funcs> checksum=<checksum>`
