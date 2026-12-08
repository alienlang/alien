# Native Alien ML tools

`make build-aln-tools` builds three Linux native executables under `build/aln/`.
`make test-aln-tools` checks them against synthetic inputs and runs the native
recommender engine CPU self-test. Building that engine requires a C11 compiler,
but not CUDA or a GPU. To use an already-built engine, set
`ALN_TOOLS_RECSYS=/path/to/engine`. To use a different Alien compiler driver,
set `ALN_TOOLS_COMPILER=/path/to/alien`; optionally set
`ALN_TOOLS_BACKEND=/path/to/alien-compiler` to select its native backend explicitly.
The three tools do not require Python.

## Checkpoint utility

```sh
build/aln/aln_ckpt_tool inspect manifest.json
build/aln/aln_ckpt_tool to-safetensors manifest.json weights.bin model.safetensors
build/aln/aln_ckpt_tool inspect model.safetensors
build/aln/aln_ckpt_tool from-safetensors model.safetensors restored.json restored.bin
build/aln/aln_ckpt_tool verify weights.bin restored.bin
```

The split ALNCKPT representation is a JSON array of tensor descriptors and a
separate raw payload. Each descriptor has `name`, `dtype`, `rank`, `shape`,
`bytes`, and `offset`. Offsets are relative to the start of the raw payload.
For example, a two-element BF16 tensor starts at offset zero:

```json
[{"name":"weights","dtype":"BF16","rank":1,"shape":[2],"bytes":4,"offset":0}]
```

If a safetensors input contains global string metadata, the split JSON uses an
object with `tensors` (the descriptor array) and `__metadata__`. `inspect`
treats `.json` inputs as split manifests and all other inputs as safetensors.
The single-file recommender checkpoint envelope (magic and trailing SHA-256)
is not the split format and is not accepted as input.

The utility checks shape sizes, dtype widths, name uniqueness and exact payload
tiling. It supports byte-aligned dtypes, scalar tensors, and empty tensors.
Conversion preserves data bytes and normalizes manifest serialization and dtype
spelling; it does not preserve input whitespace or arbitrary JSON field order.
Payloads are streamed in bounded chunks and neither conversion overwrites an
existing file. Headers and split manifests are limited to 64 MiB, the runtime
string limit. Do not modify input or output paths during a conversion.
`verify` prints both FNV-1a-32 checksums and the maximum absolute byte difference
where both files have a byte. Length is checked separately, so a file with only
extra trailing bytes still fails. Status is 0 for identical files, 1 for a
mismatch, or 2 for usage or I/O errors. FNV is not a cryptographic digest, and
checksums do not substitute for the exact byte comparison.

## Scorecard reporter

```sh
build/aln/aln_scorecard_report --in=run-a.json run-b.json \
    --out-md=scorecard.md --out-json=scorecard.json
```

Pass one or more files using repeated `--in` or positional paths. Each file can
contain a row, an array of rows, or a `rows` array in a suite object. For example:

```json
{"suite":"example","gates":{"max_p95_ms":3,"min_speedup":1.25},"rows":[{"id":"serve","p50_ms":2,"p95_ms":2.5,"baseline_ms":4,"qps":500,"hbm_gbs":128,"parity_ok":true}]}
```

Latency is normalized to milliseconds. Speedup uses the baseline latency ratio,
the throughput ratio if latency is unavailable, or an explicit speedup value.
Parity is required by default, and an applicable gate without a metric fails.
Status 1 means the reports were written but at least one row failed a gate;
status 2 indicates malformed input, invalid usage, an output error, or an
internal error. The Markdown report escapes untrusted strings. See the
schema comment in `aln_scorecard_report.aln` for aliases and all gate fields.

## Recommender runner

```sh
build/aln/aln_recsys_runner --self-test-cpu --json
build/aln/aln_recsys_runner --mode=sweep --batches=8,16 --dtypes=bf16,fp8 \
    --gpus=0 --max-serve-p95-ms=10 --out-json=run.json
```

Use `--engine` to select the executable. Benchmark modes require a supported
GPU and the engine's normal runtime libraries. Each benchmark checks the child
exit status, requested dtype, the shape, finiteness, and nesting depth (at
most 64 levels) of its telemetry, and any supplied thresholds. The default
rejects BF16 fallback for an FP8 request. Use `--allow-fp8-fallback` to opt in;
the report flags the fallback and records BF16 as the effective dtype. Run
`--help` for all options.
