# Machine Learning, Pure-Alien GPU & Serving Playbook

Read [`AGENTS.md`](../../AGENTS.md) for universal invariants, then follow this playbook for all `lib/ml/`, `ext/ml/`, GPU kernel, training, RecSys, GBDT, and LLM/VLM/Diffusion/MoE serving work.

## 1. Native Alien-ML Only Rule (No PyTorch Interop)

- **Zero PyTorch Runtime Bridges:** Do NOT build, expand, or optimize PyTorch runtime interoperability bridges (`torch.compile(..., backend="alien")`, Python/ATen dispatch wrappers, or PyTorch host-runtime bindings). Execute Alien-ML training, serving, distributed collectives, and GPU kernel pipelines natively in compiled Alien (`.aln`) plus minimal native driver shims.
- **Baselines & Parity Oracles Only:** PyTorch, vLLM, SGLang, Triton, JAX, ONNX Runtime, and `llama.cpp` belong strictly in `bench/ml/` and `tests/ml/` as external comparison baselines and numerical parity references, never as execution hosts.

## 2. Pure-Alien `.aln -> GPU` Stack & `ext/ml/` Diet

- **No New Hand-Written CUDA or PTX Dumps
  ([`docs/designs/ml/alien-pure-aln-gpu-design.md`](../designs/ml/alien-pure-aln-gpu-design.md),
  [`docs/designs/ml/alien-p1b-pure-aln-design.md`](../designs/ml/alien-p1b-pure-aln-design.md)):** Never add
  new hand-written `.cu`/`.cuh` files, new checked-in generated PTX `.h` string dumps, or avoidable host
  C/Python ML glue. Whenever a kernel needs an ISA feature not yet emitted by Alien's native `.aln -> PTX` /
  Metal / Vulkan compiler (`sm_80` `mma.sync`/`cp.async`, `sm_90a` `wgmma`/TMA/`mbarrier`/FP8, `sm_103`
  NVFP4/MXFP4, ROCm/Metal intrinsics), upgrade `lib/ml/`'s GPU compiler backend first so the kernel lives
  purely in `.aln`.
- **Enforced Anti-Bloat & Scan Gates:** Run `make check-pure-aln-gpu` and `make check-perf-guard-quick` (zero-net-growth policy backed by a tight 1-line mechanical ceiling `abs_limit_bytes = 1` on `size.ext_ml_{h,cu,c}.loc` and downward-only `size.ext_ml.tu_bytes`; ratchet downward as legacy files retire).

## 3. Kernel Hygiene, Quantization & Zero-Spill Standards

- **Zero-Spill Multi-Arch `ptxas` Gate:** Every GPU kernel across `sm_80` (A100), `sm_90a` (H100), and `sm_103` (Blackwell) must compile cleanly under `ptxas -v` with **`0` register spills, `0` stack bytes, and `0` warnings**.
- **Memory Safety & Zero-Alloc Graph Replay:** Pass all 4 `compute-sanitizer` tools (`memcheck`, `racecheck`, `initcheck`, `synccheck` = `0/0/0/0`), confirm zero leaked device handles, and verify zero runtime allocations during CUDA Graph replay (CUPTI / `LD_PRELOAD` zero-alloc replay checks).
- **Numerical Parity & Quantized Formats:** Verify strict float64 / BF16 / FP8 (`E4M3`/`E5M2`) / AWQ `W4A16` / NVFP4 / MXFP4 / GGUF `Q4_0`/`Q8_0` numerical parity (cosine similarity, max ULP/abs/rel error, or PSNR for diffusion/vision) against live reference outputs before claiming any speedup.

## 4. Serving Latency, Memory & Proof Guardrails

- **Track End-to-End Serving Metrics:** Across [`AlienServe`](../ml/ml-serve.md),
  [`AlienServe-Scale`](../designs/ml/alien-serve-scale-design.md), [`AlienEmbed`](../ml/ml-embed.md),
  [`AlienFSM`](../ml/ml-fsm.md), [`AlienVLM`](../ml/ml-vlm.md), [`AlienDiffusion`](../ml/ml-diffusion.md),
  [`AlienMoE`](../designs/ml/alien-moe-design.md),
  [`AlienTrain-GPU`](../designs/ml/alien-train-gpu-design.md), and
  [`AlienDW-GPU`](../designs/ml/alien-dw-gpu-design.md), measure and protect steady-state throughput, TTFT
  p50, ITL p99 tail latency, cold-start time, host peak RSS, and strict per-process NVML VRAM.
- **Static VRAM Arenas:** Test the live planner and device paths for single-slab non-aliasing, tile bounds and
  KV/prefix-cache invariants. Compare actual offsets and extents against independent widened arithmetic in Pure
  `.aln`. Follow the [proof authoring rules](proof-authoring.md) before adding Lean: require a stronger guarantee
  tied to production, not a second arena model or a hash alone. Keep applicable checks running: `make verify-ml`,
  `make verify-train`, `make verify-moe`, `make verify-vlm`, `make verify-diffusion`, `make verify-fsm`,
  `make verify-dw-gpu`, `make test-ml-cpu`, `make test-ml-serve`, `make test-ml-train`, `make test-moe` and
  `make check-diffusion`.
- **Moved Benchmark Sources:** Some files named `bench/ml/<name>` in results now sit in `bench/ml/h100/`,
  `bench/ml/a100/`, `bench/ml/recsys_p1b/` or `bench/ml/standalone/`. The result files keep the old name as a key. A
  cert or collector must scan `bench/ml/` and every direct subfolder, hash the bytes on disk, and fail if it finds no
  copy, more than one, or a link. Use `h100_cert_sources.aln` in the H100 certs. Moved files that a recorded digest
  lists stay byte for byte the same, so their own usage text and the commands they write into new results still show the
  old path. The exception is a Python baseline that finds the repository or another script from its own path. It has to
  change with the move, so its recorded digest matches only the version at the measured commit.
  - The MSL sources in `bench/ml/msl/` instead changed their location strings when they moved, so each parity
    test accepts exactly one full `script_sha256` key set and fails on a mixed, incomplete or padded one. The
    archived set keeps the old `bench/ml/bench_msl_*` keys, and the test first rejects any source that still
    carries an old path or repository-root depth. Only then does the test undo the move's own strings to check
    the recorded digest, alongside a pinned historical test hash. A fresh `--merge` keys the current
    `bench/ml/msl/bench_msl_*` paths, and the test hashes those files raw on disk plus the live test source.
    Two mergers still emit bare filenames, so there the pinned historical test hash alone picks the archived
    branch, and the 2x H100 result carries scalar hashes, so its pinned whole file picks that branch.
- **Sources That Stay in `bench/ml/`:** The H100 infer cert requires `bench_a100_pt_infer.py` at its recorded path, and
  that script reads `bench_a100_pt_vs_aln_infer.aln` from its own folder. The A100 W4A16 result records a digest of
  `m15_w4a16_llama3_8b_oss_parity_test.aln`, which names the paths of both `bench_a100_w4a16_llama3_8b_oss` files. The
  8-GPU 70B result records the digests of both `bench_8gpu_70b_oss` files, and `--merge` looks for them in the folder of
  its output file. Move any of these six only together with a new measurement.
- **Building H100 Drivers:** The H100 drivers and the collector in `bench/ml/infer/`, and the H100 drivers in
  `bench/ml/multimodal/`, import modules from `bench/ml/h100/`. Build them with
  `--lib-dir lib --lib-dir bench/ml --lib-dir bench/ml/h100`. Their headers do not say so, because result files record
  a hash of them.
- **Matched Benchmarking & Honest Provenance:** Refresh CPU ML benchmarks with matched threads (`./bench/ml/run_bench.aln --threads 8 --iters 20 --warmup 5 --out-json bench/ml/results/cpu/results.json --with-infer`), use interleaved A-B-B-A sampling on GPU benchmarks, declare `execution_mode` honestly in JSON metadata, mark trailing cells `Active WIP (optimization in progress)`, and regenerate charts with `make update-bench-docs`.
