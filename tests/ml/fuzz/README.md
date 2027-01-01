# libFuzzer harnesses for the alien-ml-rt Wave 3 host parsers

The harnesses are Alien `--lib` objects that export the libFuzzer entry points. They call the daemon's static functions through
one C file, `w3_ipc_line_fuzz.c`, which includes `ext/ml/alien_ml_rt.c` and asserts the struct layouts that the harnesses read. Nothing here
is linked into the daemon. `w3_fuzz_kit.aln` holds their shared helpers and turns an Alien error into the `abort()` that
libFuzzer reports.

- **`w3_json_fuzz.aln`:**
  - **Target:** `w3_json_strict.aln`, the strict RFC 8259 parser and UTF-8 decoder that `w3_ipc_line_fuzz` uses as an oracle
  - **Oracle:** any input, encoded as a JSON string, must parse and give valid UTF-8 back unchanged
- **`w3_ipc_line_fuzz.aln`:**
  - **Target:** whole V1 lines through the real `handle_line`, in process, on the mock driver (`w3_mock_cuda_ext.aln`): BATCH_INLINE/BATCH_RUN with W2/XFORM/FLASH/LT bridge ops, SAFETENSORS_* wire verbs, the path guard, jagged/moe/kv_quant/lora/dcn/pretrain/llama3/interact parsers
  - **Oracle:** ASan/UBSan; every reply is one OK/ERR line without raw control bytes; a PROF_REPORT reply or PROF_EXPORT_CHROME file, should the daemon gain a profiler, is strict JSON; poisoned sessions are logged
- **`w3_path_guard_fuzz.aln`:**
  - **Target:** `rt_path_guard.h` `rt_pg_resolve` / `rt_pg_create_tmp` / `rt_pg_commit_tmp` with hostile paths (`//`, `/./`, trailing `/`, `..`, > NAME_MAX, >= PATH_MAX, control bytes, dot-files, reserved names) and hostile `TMPDIR` / `ALIEN_ML_PATH_ROOTS` (odd separators, relative, `..`, `/`, overlong)
  - **Oracle:** independent reference model: the parent fd is the lexical parent under the longest allowed root (no symlink followed, never outside the root), no foreign session dir, no write into a cache dir / dot-file / reserved name, no fd leak
- **`w3_num_parse_fuzz.aln`:**
  - **Target:** `rt_parse_u64/i64/int/hex_u64`, `rt_parse_scalar_val`, `stio_spec`, `rt_jag_parse_f`, `rt_jag_opts`, `rt_optim_parse_f64`
  - **Oracle:** differential against strict reference grammars
- **`w5h_stream_tag_fuzz.aln`:**
  - **Target:** `rt_streams_park` / `rt_streams_free_parked` of `rt_cuda_streams.h`
  - **Oracle:** a drain hands exactly the parked pointers to `cuMemFree`, in order

`build_mock_cuda.aln` builds a mock `libcuda.so` from an Alien driver over the Pure Alien mock: here `w3_mock_cuda_ext.aln`,
and `../fixtures/m13_cr8_r89_defer_cuda.aln` for the RecSys ordering tests. The shared builder renames every entry point of the
base mock that the driver exports to `mock_base_<name>` and turns on the twelve `mbx_*` test-seam exports, which are the internal
helpers the drivers use plus a function apiece for the address of each state cell. There's no C debug info left to check the handle
layouts the drivers repeat, so the DSO ABI test reads those layouts back out of a live library instead.

A sanitizer flag passed to `build_mock_cuda.aln` reaches the final link alone. The fuzzer process still carries the sanitizer
runtime, the daemon C it includes stays instrumented, and libc still sees the mock's bulk copies, but the mock library itself
isn't instrumented anymore. The AddressSanitizer and UBSan checks inside the C mock, including clang's function-signature check,
are dropped rather than replaced.

The mock driver extension zero-fills device memory, accepts every live stream, provides capture/graph/event/priority
symbols, and caps "device" allocations (256 MiB each, 1 GiB live) so fuzzed sizes behave like a full GPU. Kernels
never run, so device-side bugs need the real daemon (compute-sanitizer). `w3_ipc_line_fuzz` lifts the engines'
`is_mock` gates after init, refuses every `dlopen` except the mock driver and mock cuBLAS (no real CUDA, cuBLASLt or
NCCL library is touched), and does not dispatch `DIST_*`, `SHM_*`, `KERNEL_LOAD c11` or lines whose absolute paths
leave its sandbox.

`tests/ml/cpu/m14_w34_safety_safetensors_test.aln` builds `w3_ipc_line_fuzz.c` with strict C11 and every harness, and runs a deterministic,
seeded smoke pass of each under ASan+UBSan through a small libFuzzer-compatible driver, so no libFuzzer runtime is
needed for the regression gate.

## Build (repo root)

```
CL=${CL:-clang}   # any clang with libFuzzer + ASan/UBSan (e.g. clang 17+)
F="-std=c11 -O1 -g -fsanitize=fuzzer,address,undefined -fno-sanitize-recover=all -Wall -Wextra -Werror -pthread"
O=/tmp/w3fuzz; mkdir -p $O
LEAVES=$(./build/alien-run --lib-dir lib ext/ml/kernels/build_fs_leaf_obj.aln --batch-w2 all --repo . --out-dir $O --cache)
$CL $F -c tests/ml/fuzz/w3_ipc_line_fuzz.c $(printf '%s\n' $LEAVES | grep '^-D') -o $O/w3_rt.o
for h in w3_json_fuzz w3_path_guard_fuzz w3_num_parse_fuzz w3_ipc_line_fuzz w5h_stream_tag_fuzz; do
  ./build/alien --lib --lib-prefix "${h}_" --lib-dir lib -O2 --file tests/ml/fuzz/$h.aln --out-obj $O/${h}_aln.o
  RT="$O/w3_rt.o $(printf '%s\n' $LEAVES | grep -v '^-D')"; [ $h != w3_json_fuzz ] || RT=   # the JSON oracle needs no runtime
  $CL -g -fsanitize=fuzzer,address,undefined $O/${h}_aln.o $RT -o $O/$h -lm -ldl -pthread
done
# mock driver + mock cuBLAS for w3_ipc_line_fuzz (found next to the binary, or via W3IPC_MOCK_CUDA / W3IPC_MOCK_CUBLAS)
./build/alien-run --lib-dir lib tests/ml/fuzz/build_mock_cuda.aln --driver tests/ml/fuzz/w3_mock_cuda_ext.aln \
  --out $O/libw3cuda.so --cc $CL -O1 -g -fsanitize=address
# The cuBLAS DSO finds AddressSanitizer in the fuzzer process, so one build serves both; the CUDA mock above isn't instrumented either
./build/alien-run --lib-dir lib ext/ml/kernels/build_mock_libcublas.aln --out $O/libw3cublas.so
```

## Run

```
export ASAN_OPTIONS=protect_shadow_gap=0:detect_leaks=0:halt_on_error=1:abort_on_error=1
export UBSAN_OPTIONS=print_stacktrace=1:halt_on_error=1
mkdir -p $O/{json,pg,num,ipc}/{corpus,crashes}
$O/w3_json_fuzz -fork=3 -max_total_time=900 -max_len=4096 -artifact_prefix=$O/json/crashes/ $O/json/corpus
W3PG_SANDBOX=$O/pg/sandbox $O/w3_path_guard_fuzz -fork=2 -max_total_time=900 -max_len=2048 \
  -artifact_prefix=$O/pg/crashes/ $O/pg/corpus
$O/w3_num_parse_fuzz -max_total_time=900 -artifact_prefix=$O/num/crashes/ $O/num/corpus
W3IPC_SANDBOX=$O/ipc/sb W3IPC_POISON_LOG=$O/ipc/poison.log \
  $O/w3_ipc_line_fuzz -fork=6 -timeout=30 -rss_limit_mb=4096 -max_len=8192 -max_total_time=1800 \
  -artifact_prefix=$O/ipc/crashes/ $O/ipc/corpus
```

`w3_path_guard_fuzz` and `w3_ipc_line_fuzz` work in `<sandbox>/<pid>`, so that `-fork` jobs do not share files.

`w3_ipc_line_fuzz` input: `'\n'`-separated lines; a line without `V1 ` gets `V1 <n> ` prepended. Placeholders:
`@0`..`@14` are pool tensors (f32[1], f32[64], f32[4096], bf16[256], f16[256], i32[64], i64[64], u8[512], u32[256],
f32[65536], f64[64], i32 cu_seqlens {0,3,7,16}, f32[16384], bf16[4096], then f32[1] again), `@15` is a stale handle,
`$0`..`$7` is the first number of the reply N dispatched lines back (handles, writer/file/graph/list ids), `%S` is
the session dir and `%T` the sandbox. `W3IPC_DEBUG=1` prints every line and reply; `W3IPC_ABORT_ON_POISON=1` turns
a poisoned session into a crash.

Use at most 12 libFuzzer workers in total on a shared host, and cap memory (`systemd-run --user --scope -p MemoryMax=...`).

## Cutover status

Only `w3_json_fuzz` builds without the legacy runtime, because its target is the Pure-Alien strict parser in
`w3_json_strict.aln`. The other harnesses call static functions of the C daemon through `w3_ipc_line_fuzz.c`, and
the mock driver and mock cuBLAS builds need legacy C and leaf objects as well. That is why the build above still
names those inputs: pointing it at the Pure-Alien runtime today would document a build that cannot link, since the
harnesses import C symbols such as `w3i_handle_line` and `w3pg_resolve` that the Pure-Alien bridge does not export.

Pure-Alien counterparts for much of this coverage already run in the runtime suites:

- `tests/ml/rt_aln/io/p3_io_fuzz_adapter_repl_test.aln` covers strict JSON, integer and float tokens, malformed
  SafeTensors images and one clean reply line per request, with no C compilation.
- `tests/ml/rt_aln/core/p1_path_guard_test.aln` covers path confinement for the Pure-Alien runtime.

The final cutover should delete the C harnesses, their mock builds and the matching sections of this file together,
once it has confirmed that the runtime suites cover the verb dispatch and option parsers that the IO suite lists as
gaps. Until then, keep this file accurate for the harnesses that still build.
