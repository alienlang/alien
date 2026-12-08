# Native Alien ML tools

`make build-aln-tools` builds three Linux native utilities and the model server
(`aln_serve_daemon` plus its `aln_serve_engine`) under `build/aln/`.
`make test-aln-tools` checks them against synthetic inputs, runs the native
recommender engine CPU self-test, and runs a live loopback CPU smoke of every
model server endpoint. The model server engine and the recommender engine are
linked by a C11 compiler, but need no CUDA SDK or GPU. To use an already-built
recommender engine, set
`ALN_TOOLS_RECSYS=/path/to/engine`. To use a different Alien compiler driver,
set `ALN_TOOLS_COMPILER=/path/to/alien`; optionally set
`ALN_TOOLS_BACKEND=/path/to/alien-compiler` to select its native backend explicitly.
The tools do not require Python.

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

## Model server

`aln_serve_daemon` serves dense MLP models over HTTP/1.1 with bounded dynamic
micro-batching, in the style of TorchServe or Triton Inference Server:

```sh
export LD_LIBRARY_PATH=$PWD/ext/ml/build
build/aln/aln_serve_daemon --model demo=tools/aln/fixtures/serve_mlp_v1.json --port 8080
build/aln/aln_serve_daemon client --port 8080 --method POST --path /predict/demo \
    --body '{"inputs":[[1,2,3],[4,5,6]]}'
# STATUS 200
# {"model":"demo","version":1,"outputs":[[9.0,5.5],[21.0,11.5]]}
```

The server prints `LISTENING 127.0.0.1:<port>` once it accepts connections
(`--port 0` picks a free port). `client` is a small dependency-free HTTP client
that prints `STATUS <code>` and the body of each response; `--concurrency N`
sends N identical requests at once. Run `--help` on either for all options.

Endpoints:

- `GET /health`: engine status, device and the registered models with their
  shapes and versions. It returns 503 once the engine process has exited.
- `GET /metrics`: Prometheus text with global counters and latency quantiles
  plus per-model `aln_serve_model_*` series; `?format=json` returns JSON.
  The global `recsys_serve_active_version` gauge counts successful reloads
  across all models; per-model versions are in `aln_serve_model_version`.
- `POST /predict/<model>`: the body is `{"inputs": [[...], ...]}` (rows) or
  `{"inputs": [...]}` (one row). Every row needs exactly the model's
  `input_dim` JSON numbers (integers or floats, finite, within f32 range); the
  response always holds `outputs` as rows. Malformed bodies get 400. A
  request whose outputs are not finite (for example after an f32 overflow)
  gets 422 without failing the other requests in its batch.
- `POST /reload/<model>`: re-reads the file registered for that model at
  startup. The body must be empty. The new file is fully parsed, validated
  and uploaded before it replaces the old one, so a failed reload (422 for an
  invalid file, 409 for changed input or output widths) keeps the previous
  version serving. Every batch runs entirely on one version, and the
  `version` field of each response names it. Concurrent reloads of one
  model share a single reload.

Batching: each model has a queue. While the engine is idle, a batch is sent
as soon as the queue holds `--max-batch-rows` rows (default 64) or its oldest
request has waited `--max-batch-delay-ms` (default 2). A batch never exceeds
`--max-batch-rows` rows, and a single request may not either. While the engine
is busy, requests keep queueing up to `--max-queue-rows` rows (default 1024);
past that the server answers 429 with `Retry-After`. Requests that miss
`--request-timeout-ms` get 504, and expired requests still in the queue are
dropped before they reach the engine.

Model files use the `aln-mlp-v1` JSON format: `input_dim` and an array of
1 to 64 `layers`, each with a row-major `weight` matrix (`input width` rows of
`output width` numbers), an optional `bias`, and an optional `activation`
(`none`, `relu`, `sigmoid`, `silu`, `gelu` or `gelu_tanh`). An optional
`description` string is ignored; other keys are rejected. Files are limited
to 64 MiB and 16,777,216 parameters. See `tools/aln/fixtures/` for examples.

`--backend=cpu` (default) or `--backend=cuda` selects the runtime backend. A
device that cannot start fails at startup with status 2. Each layer runs as
one fused `GEMM_EPI` (matrix multiply, bias and activation) through
`lib/ml/runtime_ffi.aln`.

Security defaults:

- The server listens on 127.0.0.1. `--bind any` (with an explicit nonzero
  `--port`) listens on all interfaces; the API has no TLS or authentication,
  so put it behind a proxy that provides them. With `--bind any`,
  `POST /reload` answers 403 unless `--allow-remote-reload` is also given.
- Requests can only name a model registered with `--model NAME=PATH`. Model
  names are 1 to 64 characters of `[A-Za-z0-9_.-]`. No request field selects
  a path or an executable, and the engine executable is fixed at startup
  (`--engine`, default `aln_serve_engine` next to the daemon).
- Model paths must be regular files. A registered file swapped for a FIFO
  between the check and the read can still stall the engine, so keep model
  directories writable only by the operator.
- Bodies are limited by `--max-body-bytes` (default 4 MiB).

Design and limits:

- The HTTP front runs on the ACR green-actor runtime, which cannot link C
  code, so inference runs in a separate `aln_serve_engine` process that links
  `libalien_ml_rt.so`. Run the daemon with `LD_LIBRARY_PATH` naming the
  directory that holds the library (`ext/ml/build` after `make ml-runtime`).
- Startup is bounded: the daemon records the engine's pid from `/proc` right
  after spawning it (and refuses to start without one), waits at most
  `--startup-timeout-ms` (default 300000) for `READY`, and kills and reaps an
  engine it will not serve (bad READY, timeout, failed bind). Stray lines
  before `READY` are logged and skipped. An `--engine` wrapper script must
  `exec` the engine so the pid it reports is the spawned child.
- Cleanup signals only the spawned child. Processes it forks itself, and an
  engine left behind if the daemon is killed with SIGKILL, are expected to
  exit when their stdin closes, as `aln_serve_engine` does.
- One engine process serves every model and runs one batch at a time.
- Every engine reply echoes its request's sequence number; other lines the
  engine writes to stdout are logged to stderr and skipped.
- A watchdog stops an engine whose batch outlives `--engine-timeout-ms`
  (default 60000), and an idle engine is checked every second, so `/health`
  notices a crash without traffic. A stopped or crashed engine is not
  restarted: predict and reload return 503 and `/health` reports
  `unavailable` until the server is restarted.
- A request that times out (504) while its batch is already running still
  completes in the engine; only its reply is discarded.
- The test suite covers the CUDA path only as a fail-closed startup check on
  hosts without a usable CUDA runtime. On a CUDA host the same smoke runs a
  CUDA prediction.
