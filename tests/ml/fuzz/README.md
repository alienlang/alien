# libFuzzer harnesses for the alien-ml-rt Wave 3 host parsers

Each harness does `#define main alien_runtime_main` and `#include "../../../ext/ml/alien_ml_rt.c"`, so it calls the
daemon's static functions directly. Nothing here is linked into the daemon.

- **`w3_prof_json_fuzz.c`:**
  - **Target:** `rt_cuda_profile.h`: PROF_MARK validation (`rt_prof_valid_text`, `rt_prof_utf8`, < 128 bytes), raw `rt_prof_begin` names (verb, kernel and extension-op names, cut at 128 bytes), `rt_prof_begin_op` / `_compute` / graph / copy samples, fake CUDA events with fuzzed timings (NaN, Inf, negative, subnormal) and failures, the 8192-sample ring, `rt_prof_report`, `rt_prof_trace`
  - **Oracle:** strict RFC 8259 parser (`w3_json_strict.aln`) on every report (also after the wire's control-byte scrub) and trace; structure, counts, finite numbers, byte-exact name round trip; `rt_prof_utf8` checked differentially against the parser's UTF-8 decoder; no CUDA event leak
- **`w3_ipc_line_fuzz.c`:**
  - **Target:** whole V1 lines through the real `handle_line`, in process, on the mock driver (`w3_mock_cuda_ext.c`): BATCH_INLINE/BATCH_RUN with W2/XFORM/FLASH/LT bridge ops (`rt_w2_bridge_prescan`, `rt_w2_bridge_exec`), SAFETENSORS_* wire verbs, the path guard, jagged/moe/kv_quant/lora/dcn/pretrain/llama3/interact parsers, PROF_*
  - **Oracle:** ASan/UBSan; every reply is one OK/ERR line without raw control bytes; every PROF_REPORT reply, PROF_EXPORT_CHROME file and final profile is strict JSON (no lenient mode: every name is wire-reachable); poisoned sessions are logged
- **`w3_path_guard_fuzz.c`:**
  - **Target:** `rt_path_guard.h` `rt_pg_resolve` / `rt_pg_create_tmp` / `rt_pg_commit_tmp` with hostile paths (`//`, `/./`, trailing `/`, `..`, > NAME_MAX, >= PATH_MAX, control bytes, dot-files, reserved names) and hostile `TMPDIR` / `ALIEN_ML_PATH_ROOTS` (odd separators, relative, `..`, `/`, overlong)
  - **Oracle:** independent reference model: the parent fd is the lexical parent under the longest allowed root (no symlink followed, never outside the root), no foreign session dir, no write into a cache dir / dot-file / reserved name, no fd leak
- **`w3_num_parse_fuzz.c`:**
  - **Target:** `rt_parse_u64/i64/int/hex_u64`, `rt_fast_u64/int`, `rt_parse_scalar_val`, `rt_w2_split_ref`, `rt_st_parse_spec`, `rt_jag_parse_f`, `rt_jag_opts`, `rt_optim_parse_f64`
  - **Oracle:** differential against strict reference grammars

The mock driver extension zero-fills device memory, accepts every live stream, provides capture/graph/event/priority
symbols, and caps "device" allocations (256 MiB each, 1 GiB live) so fuzzed sizes behave like a full GPU. Kernels
never run, so device-side bugs need the real daemon (compute-sanitizer). `w3_ipc_line_fuzz` lifts the engines'
`is_mock` gates after init, refuses every `dlopen` except the mock driver and mock cuBLAS (no real CUDA, cuBLASLt or
NCCL library is touched), and does not dispatch `DIST_*`, `SHM_*`, `KERNEL_LOAD c11` or lines whose absolute paths
leave its sandbox.

Each harness guards the parts of its target that the current tree lacks (`#ifdef` on the target header's include
guard): without `rt_cuda_profile.h`, `w3_prof_json_fuzz` fuzzes the strict JSON parser and UTF-8 oracle on their own;
`rt_safetensors.h` is compiled in but its `SAFETENSORS_*` verbs only reach `handle_line` once the daemon dispatches
them; `w5h_stream_tag_fuzz` falls back to the `rt_cuda_streams.h` park/drain bookkeeping when the tagged pool is absent.

`tests/ml/cpu/m14_w34_safety_safetensors_test.aln` builds every harness with strict C11 and runs a deterministic,
seeded smoke pass of each under ASan+UBSan through a small libFuzzer-compatible driver, so no libFuzzer runtime is
needed for the regression gate.

## Build (repo root)

```
CL=${CL:-clang}   # any clang with libFuzzer + ASan/UBSan (e.g. clang 17+)
F="-std=c11 -O1 -g -fsanitize=fuzzer,address,undefined -fno-sanitize-recover=all -Wall -Wextra -Werror -pthread"
O=/tmp/w3fuzz; mkdir -p $O
LEAVES=$(./build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --batch-w2 all --repo . --out-dir $O --cache)
for h in w3_prof_json_fuzz w3_path_guard_fuzz w3_num_parse_fuzz w3_ipc_line_fuzz w5h_stream_tag_fuzz; do
  ./build/alien --lib --lib-prefix "${h}_" --lib-dir lib -O2 --file tests/ml/fuzz/$h.aln --out-obj $O/${h}_aln.o
  $CL $F tests/ml/fuzz/$h.c $O/${h}_aln.o $LEAVES -o $O/$h -lm -ldl
done
# mock driver + mock cuBLAS for w3_ipc_line_fuzz (found next to the binary, or via W3IPC_MOCK_CUDA / W3IPC_MOCK_CUBLAS)
./build/alien-run --lib-dir lib ext/ml/build_rt_lib_leaves.aln --out-dir $O --leaf mock_libcuda_fs
./build/alien --lib --lib-prefix w3_mock_cuda_ext_ --lib-dir lib -O2 --file tests/ml/fuzz/w3_mock_cuda_ext.aln --out-obj $O/w3_mock_cuda_ext_aln.o
$CL -shared -fPIC -O1 -g -fsanitize=address -I ext/ml tests/ml/fuzz/w3_mock_cuda_ext.c $O/w3_mock_cuda_ext_aln.o $O/mock_libcuda_fs.o -o $O/libw3cuda.so -lm -lpthread
./build/alien-run --lib-dir lib ext/ml/build_rt_lib_leaves.aln --out-dir $O --leaf mock_libcublas_fs
$CL -shared -fPIC -O1 -g -fsanitize=address -w -I ext/ml ext/ml/mock_libcublas.c $O/mock_libcublas_fs.o -o $O/libw3cublas.so
```

## Run

```
export ASAN_OPTIONS=protect_shadow_gap=0:detect_leaks=0:halt_on_error=1:abort_on_error=1
export UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1
mkdir -p $O/{prof,pg,num,ipc}/{corpus,crashes}
$O/w3_prof_json_fuzz -fork=3 -max_total_time=900 -max_len=4096 -artifact_prefix=$O/prof/crashes/ $O/prof/corpus
W3PG_SANDBOX=$O/pg/sandbox $O/w3_path_guard_fuzz -fork=2 -max_total_time=900 -max_len=2048 \
  -artifact_prefix=$O/pg/crashes/ $O/pg/corpus
$O/w3_num_parse_fuzz -max_total_time=900 -artifact_prefix=$O/num/crashes/ $O/num/corpus
W3IPC_SANDBOX=$O/ipc/sb W3IPC_POISON_LOG=$O/ipc/poison.log \
  $O/w3_ipc_line_fuzz -fork=6 -timeout=30 -rss_limit_mb=4096 -max_len=8192 -max_total_time=1800 \
  -artifact_prefix=$O/ipc/crashes/ $O/ipc/corpus
```

`w3_ipc_line_fuzz` input: `'\n'`-separated lines; a line without `V1 ` gets `V1 <n> ` prepended. Placeholders:
`@0`..`@14` are pool tensors (f32[1], f32[64], f32[4096], bf16[256], f16[256], i32[64], i64[64], u8[512], u32[256],
f32[65536], f64[64], i32 cu_seqlens {0,3,7,16}, f32[16384], bf16[4096], then f32[1] again), `@15` is a stale handle,
`$0`..`$7` is the first number of the reply N dispatched lines back (handles, writer/file/graph/list ids), `%S` is
the session dir and `%T` the sandbox. `W3IPC_DEBUG=1` prints every line and reply; `W3IPC_ABORT_ON_POISON=1` turns
a poisoned session into a crash.

Use at most 12 libFuzzer workers in total on a shared host, and cap memory (`systemd-run --user --scope -p MemoryMax=...`).
