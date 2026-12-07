# Machine Learning with Alien (`exp.ml`): Developer Guide

Modern ML engineering splits one problem across four incompatible worlds: Python for model authoring, C++ for tensor runtimes and allocators, CUDA C++ or Triton for GPU kernels, and C++/NCCL for distributed training. That split produces hidden `.grad` mutation bugs, fragile graph-capture breaks, multi-minute kernel rebuilds, and silent collective deadlocks.

**Alien-ML (`exp.ml`)** is an opt-in ML stack written in Alien that spans every tier in one pure, immutable S-expression language, with live Python rendering (`alien-render --lang py`) for high-level models, autograd, and distributed code, and live C++20 rendering (`alien-render --lang cpp`) for low-level GPU kernels, PTX/FlashAttention-2, the certifying Triton-like `deftile` DSL, and static GPU verifiers:

- **Zero core compiler bloat**: All ML code lives under `lib/exp/ml/` and `ext/ml/`. Core Alien (`src/xa_*.aln`), static ELF64 defaults, the Stage-2 == Stage-3 fixed point (the compiler compiling itself twice to byte-identical outputs), and core Lean 4 proofs stay untouched.
- **Zero LLVM, zero compile-time CUDA/NCCL SDK**: Alien-S-GPU and `exp.ml.triton` (`deftile`) compile kernels directly to NVIDIA PTX 7.x (`sm_80` / `sm_90`, including `cp.async` and `mma.sync.aligned.m16n8k16`) or headerless C11, and the local runtime daemon loads `libcuda.so.1`, `libcublas.so.*`, and `libnccl.so.2` via `dlopen` at runtime.
- **One AST from Transformer blocks down to PTX**: Pure graph construction (`--caps none`), higher-order reverse-mode autodiff, mixed precision (`bf16`/`f16`), automatic kernel fusion, static SIMT barrier and 32-bank SMEM verification, **352 Lean 4 `0 sorry` theorems** (`209` extracted across `10` pure modules + `143` hand-modeled in `bench/verify/ml/*.lean`), full-stack LLM serving & closed-loop online RLVR, and deadlock-safe multi-GPU collectives share one representation.

---

## Choose Your Track

| Audience | What You Care About | Jump To |
| :--- | :--- | :--- |
| **PyTorch Developers** | `nn` / `ops` (`F`) / `AdamW`, pure functional `value-and-grad` & `grad(grad(f))` on arbitrary PyTrees, HuggingFace GPT-2 & Llama-3/Qwen + BPE + KV-cache + LoRA, strict `.safetensors` interchange, Python views via `alien-render --lang py` | [Track 1: PyTorch Developers](#track-1-for-pytorch-developers) & [GPT-2, Llama-3 & LoRA](#huggingface-gpt-2-llama-3qwen-bpe-kv-cache-and-lora-m7c--m8-llama) |
| **GPU Kernel Hackers** | Custom SIMT kernels (`Alien-S-GPU` / `defkernel`), FlashAttention-2 & `mma.sync`/`cp.async`, certifying Triton-like `deftile` DSL + `ptxas`/`nvdisasm` auto-tuner, 83 built-in and generated PTX modules (445 0-spill kernels verified by `audit_all_ptx_sass.py` & `m10_ptx_hygiene_test.aln`), cuBLASLt, CUDA Graphs & multi-stream overlap, C++20 views via `alien-render --lang cpp` | [Track 2: GPU Kernel Hackers](#track-2-for-gpu-kernel-hackers), [Mixed Precision & FlashAttention-2](#mixed-precision-bf16f16-cublasgemmex-and-flashattention-2-m7a--m7b), [Certifying Tile GPU DSL](#certifying-triton-like-tile-gpu-dsl-expmltriton--deftile) & [Phase 2 GPU Stack](#phase-2-nvidia-a100-gpu-stack-445-0-spill-ptx-kernels) |
| **Distributed Systems Engineers** | Effect-typed collectives (`!ml-dist`), preflight schedule agreement (`ERR_DIST_SCHEDULE_MISMATCH`), bounded fail-closed timeouts, authenticated TCP ring & `libnccl.so.2` (P2P, 1F1B, AllToAll, uneven collectives), transactional `BATCH_RUN` + `:donate`, DDP, ZeRO-1, FSDP (**2.16x lower `peak_bytes`**), 1D TP, `2x2` DPxTP, and 4-GPU sharded RecSys | [Track 3: Distributed Systems Engineers](#track-3-for-distributed-systems-engineers) |
| **Verification & Performance Engineers** | 352 Lean 4 `0 sorry` theorems (209 extracted across 10 pure modules + 143 hand-modeled in `bench/verify/ml/*.lean`), 4-way GPU/PTX/C11 fuzzer, 20-DAG fusion TV, 33-op gradcheck, TSan/ASan/UBSan/DST hardening, AVX-512F CPU microkernels, SHM-IPC quantized inference & closed-loop RLVR | [M8 & M9 Full-Stack Verifiability](#m8-full-stack-verifiability-and-turnkey-proof-certificates), [Performance & Benchmarks](#performance-engineering-and-measured-benchmarks-perf-swarm-r1--recsysm7r2) & [M9 Inference & Closed-Loop RLVR](#m9-full-stack-inference-and-closed-loop-online-rlvr) |
| **GPU Infrastructure / Ops** | Turnkey `sm_80+` silicon runbook, NCCL multi-GPU launch commands, runtime `INFO` telemetry, honest certification boundary | [Turnkey NVIDIA GPU Runbook](#turnkey-nvidia-gpu-runbook-sm_80) |

---

## 60-Second Quickstart

The examples in this guide come from six runnable scripts in [`examples/ml/guide/`](../examples/ml/guide/) plus five end-to-end showcases in [`examples/ml/`](../examples/ml/). Run them from the repository root with the Alien toolchain already built. Use default gradual typing: the ML and serving modules under `lib/exp/ml/` that these examples import are not yet `--strict-types` compatible. The daemon-backed examples also need a C11 compiler (`cc`, `gcc`, or `clang`); the CPU path needs no CUDA SDK or GPU. The Python and C++20 renderings are code-review views, not standalone programs. The Alien excerpts below omit their surrounding imports and helpers; use the linked scripts to run them. The separate [DDP training showcase](../examples/ml/train_ddp_minigpt.aln) always parses its generated PTX with Alien and runs NVIDIA `ptxas` only when it finds the assembler.

```bash
# Run any guide example directly (compiles to native ELF64 and runs)
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_01_minigpt.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_03_custom_kernel.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_04_fusion.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_05_distributed.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_06_cuda_gpu.aln --run main

# Render high-level ML files as idiomatic Python
./build/alien-render --lang py --file examples/ml/guide/guide_01_minigpt.aln

# Render low-level GPU kernels & verifiers as idiomatic C++20
./build/alien-render --lang cpp --file examples/ml/guide/guide_03_custom_kernel.aln
./build/alien-render --lang cpp --file lib/exp/ml/flash_attn.aln
```

`auto` keeps this quickstart usable on a CPU-only host. In the example outputs below, the compiler's build line and the native runner's printed return value (`0` for the daemon-backed scripts) are omitted.

Pure modules (autograd, layers, optimizer math, kernel parser/verifier, SIMT simulator, PTX emitter) compile with zero capabilities (`--caps none`):

```bash
./build/alien -O1 --caps none --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
# -> "loss=0.7584502100944519 d2(x^3)=15.0 nested_tag=2.0 GUIDE_02_OK"
```

---

## Streaming Parquet and Arrow IPC on CPU

Use [`exp.ml.parquet_rt`](../lib/exp/ml/parquet_rt.aln) to open an immutable,
regular file with `columnar-open!`. Build a plan with
[`exp.ml.parquet`](../lib/exp/ml/parquet.aln)'s `columnar-plan` against the
returned schema. A plan can combine raw numeric tensors, a packed f32 dense
matrix with optional FeatPrep transforms, and i64 CSR bags with optional
modulo or hashing. Outputs are daemon-backed and require no Python or
intermediate export.

Call `columnar-read-batch!` with an absolute row cursor. Advance by the returned
row count, not the requested size: physical groups and Parquet's 65,536-row
ceiling can produce a short batch. A zero-row batch is EOF. Release
batches with `columnar-free-batch!` or in a daemon epoch, then close the reader
with `columnar-close!`. [`exp.ml.trainer`](../lib/exp/ml/trainer.aln)'s
`columnar-dataloader-open` wraps this sequence for train/eval and resumes from
the checkpoint's absolute row cursor without converting to ALNDATA1.

Supported inputs are Parquet PLAIN or dictionary pages (uncompressed or
Snappy) and uncompressed Arrow IPC V4/V5 files or streams without dictionaries.
Supported projections use signed numeric or byte/string leaves, including
one-level lists for CSR. Unsigned leaves and null scalar values or list items
are not projectable. Null lists with empty spans produce empty bags. Large
Parquet row groups are read in windows, with byte-limited prefetch for lists
and strings. See the runtime client module for page, batch, and memory limits.
Do not modify input files while a reader is open.

## Architecture at a Glance: PyTorch + Triton + NCCL vs. Alien-ML

```text
  Tier 4: Distributed Training (dist.aln)
    DDP | ZeRO-1 | Layer-Level FSDP | 1D Tensor Parallel | 2x2 DPxTP
    Effect-ordered collectives (!ml-dist) + preflight schedule agreement
         |
  Tier 3: Model & Optimizer Layer (nn.aln, optim.aln, ckpt.aln)
    Pure PyTrees | MiniGPT, RMSNorm, SwiGLU, RoPE, CausalSDPA | AdamW | .safetensors
         |
  Tier 2: Pure Tensor Graph, Reverse-Mode AD & Auto-Fusion (tensor, ops, autograd, graph, fuse)
    120-bit node IDs | TagLeaf higher-order AD | Pointwise + Row-Reduction Fusion
         |
  Tier 1: Host-Device Runtime Bridge (runtime.aln + ext/ml/alien_ml_rt.c)
    0600 AF_UNIX daemon | Generation-tagged handles | Transactional BATCH_RUN & :donate
    Runtime dlopen: libcuda.so.1 (PrimaryCtx + async stream), libcublas, libnccl.so.2
         |
  Tier 0: Alien-S-GPU Kernel Compiler & Verifier (gpu_fe, gpu_verify, simt_sim, ptx_emit, ptx_interp, cpu_emit)
    Static uniformity & :alias checks -> SIMT Race Simulator | Direct PTX 7.x | C11 CPU
```

### Honest Comparison

| Dimension | PyTorch + Triton + NCCL | Alien-ML (`exp.ml`) |
| :--- | :--- | :--- |
| **Language Surface** | Python + C++/ATen + Triton/CUDA C++ + NCCL | One language (Alien S-expr), with live `alien-render --lang py` (high-level ML) and `alien-render --lang cpp` (low-level GPU) views for code review |
| **Graph Capture & Autodiff** | Eager mutation (`.grad`, `zero_grad()`); `torch.compile` traces Python bytecode and can hit graph breaks | Pure immutable DAGs (`--caps none`); single explicit `ml-run!` boundary; invocation-scoped `TagLeaf` AD handles higher-order `grad(grad(f))` and nested closures without perturbation confusion |
| **Custom GPU Kernels** | Triton (Python DSL -> MLIR -> LLVM -> PTX) or CUDA C++ (`nvcc`) | `Alien-S-GPU` (`defkernel`), `air_ptx`, and certifying Triton-like `deftile` DSL -> structured GPU-IR -> direct PTX 7.0/7.8 (`cp.async` + `mma.sync.aligned.m16n8k16`, zero LLVM, zero `nvcc`), plus deterministic SIMT race sim and C11 CPU backend |
| **Static Kernel Safety** | Runtime illegal-memory-access / silent warp deadlock on divergent `bar.sync` | Compile-time control-dependence uniformity verifier, 32-bank static SMEM analyzer (`gpu_bank_check.aln`), `cp.async` drain checks, `:alias` RMW checks, non-trapping `_err_flag` fault model, and 352 Lean 4 `0 sorry` theorems (209 extracted across 10 pure modules + 143 hand-modeled) |
| **Distributed Safety** | Collective mismatch or rank drop commonly hangs until NCCL watchdog timeout | Preflight schedule digest rejects mismatches immediately (`ERR_DIST_SCHEDULE_MISMATCH`); bounded `poll()` deadlines; auth-token TCP ring; fail-closed `ERR_DIST_GROUP_ABORTED` |
| **Buffer Reuse & Memory Safety** | Caching allocator + manual `del`/in-place ops (aliasing hazards) | Whole-graph `:donate` liveness analysis + `pytree_uniq` static/dynamic linear ownership (`ERR_DOUBLE_DONATE`, `ERR_ALIAS_LIVE_INPUT`, `ERR_USE_AFTER_DONATE`) + generation-tagged handles (`ERR_STALE_HANDLE`) + `with-ml-epoch` deterministic cleanup + transactional rollback |
| **Weight Interchange** | Native `.safetensors`, HuggingFace Hub, massive pretrained ecosystem | Strict `.safetensors` read/write (duplicate-key & overlap rejecting, `"__metadata__"` compatible with PyTorch/HF), HuggingFace GPT-2 & Llama-3/Qwen loaders, byte-level BPE, KV-cache, and LoRA |
| **Ecosystem & Maturity (Honest Trade-off)** | Production-hardened across thousands of models, FlashAttention-3, FP8/FP4 Tensor Cores, multi-node RDMA/InfiniBand | Active systems ML stack: `f32`/`f64` + `bf16`/`f16` mixed precision (`cublasGemmEx`/`cuBLASLt` + `mma.sync.aligned.m16n8k16`), native-BSHD FlashAttention-2, GPU PagedAttention & W4/W8 Tensor-Core MMA / Turbo GEMV, fused `ROPE_PAGED_KV_WRITE`, CUDA Graphs, 4xA100 P2P IPC / Host-SHM DDIO + NCCL TP/FSDP, zero-copy DLPack CPU offload, AVX-512F/BF16/VNNI CPU microkernels (`140/144` Genoa scale CPU wins, `53/7/0` A100-80GB Llama-3 inference), full M9 LLM serving & closed-loop RLVR; single-GPU A100 `gpt-f32` training is a parity-verified win (`1.007x` PyTorch 2.17 / `1.057x` JAX 0.12.1) while strict 5-step BF16 training parity (7/8 cells currently `parity_failed`, timing-only `1.080x-1.281x` PT / `1.070x-1.184x` JAX) remains in progress, and Hopper `wgmma`/`tcgen05` and multi-node InfiniBand RDMA are not yet implemented |

---

## Track 1: For PyTorch Developers

### 1.1 Familiar `nn` + `optim` + `AdamW`, Zero Hidden Mutation

If you know PyTorch's `torch.nn.functional` (`F`) and `AdamW`, Alien-ML's model layer feels immediately familiar, with one structural upgrade: **tensors, parameters, and optimizer states are immutable values**. There is no `optimizer.zero_grad()`, no in-place `.grad` accumulation hazard, and no hidden tape state.

Instead, a training step is a pure functional DAG transformation (`loss -> value-and-grad -> clip-grad-norm -> adamw-step`) followed by a single effectful realization call `ml-run!` that passes the previous step's parameter and moment handles in `donated` for safe in-place buffer reuse.

Here is the core training step from [`examples/ml/guide/guide_01_minigpt.aln`](../examples/ml/guide/guide_01_minigpt.aln), first in compact Alien S-expressions and then verbatim as rendered by `alien-render --lang py`:

```lisp
;; Compact Alien S-expr (from examples/ml/guide/guide_01_minigpt.aln)
(def loss-fn (cfg params x-ids y-ids)
  (nn/minigpt-loss cfg params x-ids y-ids -100))

(def train-step! (sess cfg ks params opt-state x-ids y-ids step total) (!io !fs !fs-ro !net !try !dyn)
  (let* ((lr (optim/cosine-warmup-lr (- step 1) 4 total 0.04 0.005))
         (vg (ag/value-and-grad (lambda (p) (loss-fn cfg p x-ids y-ids)) params))
         (grads (car (optim/clip-grad-norm (cdr vg) 1.0)))
         (upd (optim/adamw-step params grads opt-state lr 0.9 0.999 1e-8 0.01))
         (new-p (car upd))
         (new-opt (cdr upd))
         (outs (cons (car vg)
                     (append (map-vals new-p ks)
                             (append (map-vals (optim/adamstate-m new-opt) ks)
                                     (map-vals (optim/adamstate-v new-opt) ks)))))
         (donated (append (map-vals params ks)
                          (append (map-vals (optim/adamstate-m opt-state) ks)
                                  (map-vals (optim/adamstate-v opt-state) ks))))
         (realized (unwrap "ml-run!" (xrt/ml-run! sess outs donated)))
         (n (length ks))
         (loss-val (car (unwrap "dl-loss" (xrt/ml-to-host-list! sess (car realized)))))
         (_free (unwrap "free-loss" (rt/rt-free sess (ten/tensor-rt-handle (car realized)))))
         (rest1 (cdr realized))
         (p1 (zip-map ks (take n rest1) (make-map)))
         (rest2 (drop n rest1))
         (m1 (zip-map ks (take n rest2) (make-map)))
         (v1 (zip-map ks (drop n rest2) (make-map))))
    (list loss-val p1 (optim/make-adamstate (optim/adamstate-step new-opt) m1 v1))))
```

Now look at the exact Python view rendered directly by Alien's toolchain:

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_01_minigpt.aln
# (top boilerplate Alien runtime helper defs omitted; functions below are verbatim)

import exp.sh as sh
import exp.ml.philox as philox
import exp.ml.tensor as ten
import exp.ml.nn as nn
import exp.ml.optim as optim
import exp.ml.autograd as ag
import exp.ml.ckpt as ckpt
import exp.ml.runtime as rt
import exp.ml.exec_rt as xrt

# Pure language-modeling cross-entropy loss for MiniGPT.
def loss_fn(cfg, params, x_ids, y_ids):
    return nn.minigpt_loss(cfg, params, x_ids, y_ids, -100)

# Executes one AdamW training step with whole-graph :donate buffer reuse.
# !caps: (!io !fs !fs-ro !net !try !dyn)
def train_step_bang(sess, cfg, ks, params, opt_state, x_ids, y_ids, step, total):
    lr = optim.cosine_warmup_lr((step - 1), 4, total, 0.04, 0.005)
    vg = ag.value_and_grad((lambda p: loss_fn(cfg, p, x_ids, y_ids)), params)
    grads = head(optim.clip_grad_norm(tail(vg), 1.0))
    upd = optim.adamw_step(params, grads, opt_state, lr, 0.9, 0.999, 1.0e-8, 0.01)
    new_p = head(upd)
    new_opt = tail(upd)
    outs = cons(
        head(vg),
        append(
            map_vals(new_p, ks),
            append(map_vals(optim.adamstate_m(new_opt), ks), map_vals(optim.adamstate_v(new_opt), ks))
        )
    )
    donated = append(
        map_vals(params, ks),
        append(map_vals(optim.adamstate_m(opt_state), ks), map_vals(optim.adamstate_v(opt_state), ks))
    )
    realized = unwrap("ml-run!", xrt.ml_run_bang(sess, outs, donated))
    n = al_len(ks)
    loss_val = head(unwrap("dl-loss", xrt.ml_to_host_list_bang(sess, head(realized))))
    _free = unwrap("free-loss", rt.rt_free(sess, ten.tensor_rt_handle(head(realized))))
    rest1 = tail(realized)
    p1 = zip_map(ks, take(n, rest1), {})
    rest2 = drop(n, rest1)
    m1 = zip_map(ks, take(n, rest2), {})
    v1 = zip_map(ks, drop(n, rest2), {})
    return [loss_val, p1, optim.make_adamstate(optim.adamstate_step(new_opt), m1, v1)]

# Trains a 2-layer MiniGPT, verifies loss drops, and round-trips .safetensors weights.
# !caps: (!io !fs !fs-ro !net !exec !try !dyn)
def main() -> int:
    rt_bin = unwrap("build-rt", rt.rt_build_daemon(".", None))
    sess = unwrap("rt-start", rt.rt_start(rt_bin, "auto"))
    tmpdir = sh.mktemp_dir("guide-01")
    cfg = nn.make_minigptcfg(16, 16, 2, 2, 32, 8, 10000.0, 1.0e-5)
    init_p = nn.init_minigpt(cfg, philox.rng_key(42, 7))
    ks = map_keys(init_p)
    init_opt = optim.adamw_init(init_p)
    p0 = upload_params_bang(sess, init_p, ks)
    opt0 = optim.make_adamstate(
        0,
        upload_params_bang(sess, optim.adamstate_m(init_opt), ks),
        upload_params_bang(sess, optim.adamstate_v(init_opt), ks)
    )
    x_ids = unwrap("up-x", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_i64_list([2, 8], [1, 2, 3, 4, 5, 6, 7, 8, 2, 3, 4, 5, 6, 7, 8, 9])
    ))
    y_ids = unwrap("up-y", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_i64_list([2, 8], [2, 3, 4, 5, 6, 7, 8, 9, 3, 4, 5, 6, 7, 8, 9, 10])
    ))
    res = train_loop_bang(sess, cfg, ks, p0, opt0, x_ids, y_ids, 1, 20, 0.0, 0.0)
    host_p = download_params_bang(sess, nth(2, res), ks)
    ckpt_path = (tmpdir + "/minigpt.safetensors")
    meta = map_put(map_put({}, "arch", "MiniGPT"), "steps", "20")
    _save = unwrap("save", ckpt.safetensors_save(ckpt_path, host_p, meta))
    loaded = unwrap("load", ckpt.safetensors_load(ckpt_path))
    _rm = sh.rm_rf(tmpdir)
    _stop = rt.rt_stop(sess)
    if ((nth(1, res) < (0.5 * nth(0, res))) and
        al_equal(ten.tensor_to_list(host_p.get("tok_emb")), ten.tensor_to_list(head(loaded).get("tok_emb")))):
        print("GUIDE_01_OK")
        return 0
    else:
        raise RuntimeError("GUIDE_01_FAILED")
```

#### Real Observed Output (`guide_01_minigpt.aln`)

```text
step 1/20 loss=3.2805025577545166
step 5/20 loss=0.965681254863739
step 10/20 loss=0.26751136779785156
step 15/20 loss=0.0385507307946682
step 20/20 loss=0.014188561588525772
GUIDE_01_OK
```

#### Verified 5-Step PyTorch `f32` Parity (`tests/ml/m4_model_train_test.aln`)

Starting from identical shared `.safetensors` weights (`tests/ml/fixtures/m4_init.safetensors`, 2-layer MiniGPT with RoPE, RMSNorm, SwiGLU, CausalSDPA, and AdamW `lr=0.01, wd=0.01`), Alien-ML matches single-threaded deterministic PyTorch `f32` (`tests/ml/fixtures/m4_golden.json`) step-for-step within **1 `f32` ULP (`2.38e-7`)**:

| Step | PyTorch `f32` Loss | Alien-ML Loss | Absolute Delta |
| :--- | :---: | :---: | :---: |
| Step 1 | `2.740647315979004` | `2.740647315979004` | `0.00e+00` |
| Step 2 | `3.0036325454711914` | `3.0036323070526123` | `2.38e-07` |
| Step 3 | `2.885014295578003` | `2.885014057159424` | `2.38e-07` |
| Step 4 | `2.8071537017822266` | `2.8071539402008057` | `2.38e-07` |
| Step 5 | `2.765260696411133` | `2.765260934829712` | `2.38e-07` |

**Why strict `.safetensors` matters**: `ckpt/safetensors-save` and `ckpt/safetensors-load` implement a custom duplicate-key-rejecting JSON header parser (capped at 64 MiB header, rank <= 8), validate checked shape products and non-overlapping exact byte offsets, preserve `"__metadata__"`, and publish atomically via temp file + `fsync` + `rename`. `m4_model_train_test.aln` verifies both Python/PyTorch round-trips and 11 adversarial malformed-checkpoint rejection cases.

---

### 1.2 Pure Functional Autodiff & Higher-Order `grad(grad(f))`

In Alien-ML, `autograd` operates on **immutable 120-bit content-addressed DAGs** with zero global tape state. Every `value-and-grad` invocation wraps parameter leaves in a transparent `TagLeaf(primal, canonical-path, trace-tag)`. This design eliminates three classic autodiff bugs in one stroke:

1. **Equal-valued distinct parameters** (e.g., two zero-initialized biases): distinct `canonical-path` -> distinct `leaf-id` -> independent gradients.
2. **Explicitly tied weights**: reusing the same `TagLeaf` in multiple sites shares the same `leaf-id` -> cotangents accumulate automatically.
3. **Higher-order AD & Siskind-Pearlmutter perturbation confusion**: nested traces with distinct tags (`ag.grad_tagged(..., "inner")` inside `ag.grad_tagged(..., "outer")`) isolate inner differentiation from outer variables, while outer `backward` treats inner `TagLeaf` nodes as transparent identity ops so `grad(grad(f))` flows cleanly back to `x`.

Look at [`examples/ml/guide/guide_02_autograd.aln`](../examples/ml/guide/guide_02_autograd.aln) rendered verbatim as Python. Notice the renderer header: **`0 effectful`** (it compiles cleanly with `--caps none`):

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_02_autograd.aln
# [Alien pure view (python) | 5 fns, 0 structs | 0 effectful]
# (top boilerplate Alien runtime helper defs omitted; functions below are verbatim)

import exp.ml.philox as philox
import exp.ml.tensor as ten
import exp.ml.ops as f
import exp.ml.nn as nn
import exp.ml.autograd as ag

# Builds a nested PyTree for a custom RMSNorm + SwiGLU MLP block.
def init_block(d_model, d_ff):
    return map_put(map_put({}, "norm", nn.init_rmsnorm(d_model)), "mlp", nn.init_swiglu(philox.rng_key(7, 1), d_model, d_ff))

# Pure forward pass: RMSNorm -> SwiGLU -> residual -> MSE loss.
def block_loss(params, x, target):
    mlp = params.get("mlp")
    h = nn.rmsnorm_fwd(params.get("norm"), 1.0e-5, x)
    out = f.t_add(x, nn.swiglu_fwd(mlp.get("w_gate"), mlp.get("w_up"), mlp.get("w_down"), h))
    diff = f.t_sub(out, target)
    return f.t_mean(f.t_mul(diff, diff), None, None)

# Evaluates a scalar Tensor purely in-process with zero runtime side effects.
def eval_scalar(t):
    return head(ten.tensor_to_list(ten.ml_eval_pure(t)))

# Verifies 1st-order PyTree AD, 2nd-order grad(grad(f)), tied weights, and nested TagLeaf isolation.
def main() -> str:
    params = init_block(4, 8)
    x = ten.tensor_from_f32_list([2, 4], [0.5, -0.2, 0.3, 0.8, -0.4, 0.6, -0.1, 0.2])
    target = ten.tensor_from_f32_list([2, 4], [0.2, 0.1, -0.3, 0.5, 0.1, 0.3, 0.2, -0.2])
    vg = ag.value_and_grad((lambda p: block_loss(p, x, target)), params)
    loss_val = eval_scalar(head(vg))
    g_norm = ten.tensor_to_list(ten.ml_eval_pure(tail(vg).get("norm")))
    g_down = ten.tensor_to_list(ten.ml_eval_pure(tail(vg).get("mlp").get("w_down")))
    w0 = ten.tensor_from_f64_list([2], [2.0, -1.0])
    three = ten.tensor_full([2], sym("f64"), 3.0)
    g_tied = ten.tensor_to_list(ten.ml_eval_pure(ag.grad((lambda w: f.t_sum(f.t_add(f.t_mul(w, w), f.t_mul(three, w)), None, None)), w0)))
    x0 = ten.tensor_full(None, sym("f64"), 2.5)
    d2x = eval_scalar(ag.grad_tagged((lambda z: ag.grad_tagged((lambda u: f.t_mul(f.t_mul(u, u), u)), z, "d1")), x0, "d2"))
    one = ten.tensor_full(None, sym("f64"), 1.0)
    sp = eval_scalar(ag.grad_tagged(
        (lambda a: f.t_mul(a, ag.grad_tagged((lambda b: f.t_mul(a, b)), one, "inner"))),
        one,
        "outer"
    ))
    if ((loss_val > 0.0) and
        al_num_eq(al_len(g_norm), 4) and
        al_num_eq(al_len(g_down), 32) and
        al_truthy(approx_eq(nth(0, g_tied), 7.0, 1.0e-9)) and
        al_truthy(approx_eq(nth(1, g_tied), 1.0, 1.0e-9)) and
        al_truthy(approx_eq(d2x, 15.0, 1.0e-9)) and
        al_truthy(approx_eq(sp, 2.0, 1.0e-9))):
        return ("loss=" + str(loss_val) + " d2(x^3)=" + str(d2x) + " nested_tag=" + str(sp) + " GUIDE_02_OK")
    else:
        raise RuntimeError("GUIDE_02_FAILED")
```

#### Real Observed Output (`guide_02_autograd.aln`)

```text
"loss=0.7584502100944519 d2(x^3)=15.0 nested_tag=2.0 GUIDE_02_OK"
```

---

## Track 2: For GPU Kernel Hackers

### 2.1 Custom Structured SIMT Kernels (`Alien-S-GPU`) Directly Next to Your Model

When you need a fused kernel that does not exist in `ops`, you do not switch to C++ or invoke an LLVM/MLIR toolchain. You write an **Alien-S-GPU** kernel as plain structured data right inside your Alien module:

- **Explicit memory & precision semantics**: global slices carry `(ptr u64, len i64)` with mandatory `i64` global indexing (no 32-bit overflow on large embeddings), explicit `:smem` declarations, explicit `.rn` float rounding (no silent `mul+add` contraction), and explicit approximate intrinsics (`rsqrt-approx`, `exp2-approx`, `log2-approx`).
- **Warp & block primitives**: `(tid-x/y/z)`, `(bid-x/y/z)`, `(bdim-x/y/z)`, `(warp-shfl-down val delta)` / `(warp-shfl-xor val mask)` (exact `0x1f` clamp semantics matched identically across PTX, SIMT, and C11), `(sync-threads)`, and `(atomic-add ...)`.
- **Non-poisoning fault model**: in checked mode (default), out-of-bounds loads/stores or `INT_MIN / -1` atomically set `_err_flag = 1` (`red.global.or.b32`), suppress invalid writes, return `0`/`0.0`, and **continue to subsequent barriers** (never emitting PTX `trap;`, which permanently poisons the CUDA primary context).

Here is a fused row `RMSNorm + Swish gate` kernel from [`examples/ml/guide/guide_03_custom_kernel.aln`](../examples/ml/guide/guide_03_custom_kernel.aln). Because Alien-S-GPU kernels are S-expression ASTs, they are simultaneously concise to write and trivial for the compiler's fusion pass (`fuse.aln`) to synthesize programmatically:

```lisp
;; Compact Alien-S-GPU kernel AST (from examples/ml/guide/guide_03_custom_kernel.aln)
(def swish-gate-row-kernel () -> any
  '(def-kernel swish-gate-row
     ((x (slice f32 global))
      (gate (slice f32 global))
      (out (slice f32 global mut))
      (rows i32)
      (cols i32)
      (eps f32))
     (:block (32 1 1)
      :smem ((ssq f32 32)))
     (let ((row i32 (bid-x)))
       (if (< row rows)
         (if (> cols 0)
           (let* ((tid i32 (tid-x))
                  (stride i64 (cast i64 (bdim-x)))
                  (cols64 i64 (cast i64 cols))
                  (base i64 (* (cast i64 row) cols64))
                  (log2e f32 1.4426950408889634)
                  (acc f32 0.0)
                  (c i64 (cast i64 tid)))
             (while (< c cols64)
               (let ((v f32 (at x (+ base c))))
                 (set! acc (fma v v acc)))
               (set! c (+ c stride)))
             (set! acc (+ acc (warp-shfl-down acc 16)))
             (set! acc (+ acc (warp-shfl-down acc 8)))
             (set! acc (+ acc (warp-shfl-down acc 4)))
             (set! acc (+ acc (warp-shfl-down acc 2)))
             (set! acc (+ acc (warp-shfl-down acc 1)))
             (shared-put! ssq tid acc)
             (sync-threads)
             (let ((inv-rms f32 (rsqrt-approx (+ (/ (shared-at ssq 0) (cast f32 cols)) eps)))
                   (j i64 (cast i64 tid)))
               (while (< j cols64)
                 (let* ((idx i64 (+ base j))
                        (xn f32 (* (at x idx) inv-rms))
                        (g f32 (at gate idx))
                        (sig f32 (/ 1.0 (+ 1.0 (exp2-approx (* (neg g) log2e))))))
                   (put! out idx (* xn (* g sig))))
                 (set! j (+ j stride))))))))))
```

And here is the driver pipeline in `guide_03_custom_kernel.aln` rendered verbatim as C++20 via `./build/alien-render --lang cpp --file examples/ml/guide/guide_03_custom_kernel.aln`: it parses the kernel, runs static uniformity verification, executes the deterministic race-checking SIMT simulator, emits PTX 7.0 (`sm_80`), parses & executes the exact emitted PTX text in `ptx_interp`, and asserts **bit-for-bit IEEE-754 `f32` equality** between `ptx_interp` and `simt_sim`:

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file examples/ml/guide/guide_03_custom_kernel.aln
// [Alien pure view (cpp) | 4 fns, 0 structs | 0 effectful]
// (C++20 runtime header preamble & swish_gate_row_kernel AST omitted; functions below are verbatim)

// namespace bc = exp::ml::bin_codec  (import exp.ml.bin_codec)
// namespace gpu = exp::ml::gpu_fe  (import exp.ml.gpu_fe)
// namespace gv = exp::ml::gpu_verify  (import exp.ml.gpu_verify)
// namespace sim = exp::ml::simt_sim  (import exp.ml.simt_sim)
// namespace ptx = exp::ml::ptx_emit  (import exp.ml.ptx_emit)
// namespace pi = exp::ml::ptx_interp  (import exp.ml.ptx_interp)

/// Checks bit-for-bit IEEE-754 f32 equality between two output lists.
[[nodiscard]] AlVal f32_bits_equal(auto xs, auto ys) {
  if ((al_is_null(xs) && al_is_null(ys))) {
    return true;
  } else if ((al_is_null(xs) || al_is_null(ys))) {
    return nullptr;
  } else if ((bc::f32_to_bits(al_head(xs)) == bc::f32_to_bits(al_head(ys)))) {
    return f32_bits_equal(al_tail(xs), al_tail(ys));
  } else {
    return nullptr;
  }
}

/// Parses, verifies, SIMT-simulates, emits PTX 7.0 (sm_80), and checks bit-exact PTX == SIMT parity.
[[nodiscard]] std::string main_() {
  const auto k = unwrap("parse-kernel", gpu::parse_kernel(swish_gate_row_kernel()));
  const auto _verified = unwrap("verify-kernel", gv::verify_kernel(k));
  const auto x_buf = sim::buf_f32_from_list(sexp(1.0, -2.0, 3.0, 0.5, 0.25, 0.5, -1.0, 2.0));
  const auto g_buf = sim::buf_f32_from_list(sexp(0.5, 1.0, -0.5, 2.0, 1.5, -1.0, 0.0, 0.8));
  const auto out_buf = sim::buf_f32_make(8, 0.0);
  const auto grid = sexp(2, 1, 1);
  const auto args = al_list(
    sim::sim_arg_slice(al_sym("f32"), x_buf),
    sim::sim_arg_slice(al_sym("f32"), g_buf),
    sim::sim_arg_slice(al_sym("f32"), out_buf),
    sim::sim_arg_scalar(al_sym("i32"), 2),
    sim::sim_arg_scalar(al_sym("i32"), 4),
    sim::sim_arg_scalar(al_sym("f32"), 1.0e-5)
  );
  const auto sim_res = unwrap("sim-launch", sim::sim_launch(k, grid, args, 200000));
  const auto ptx_src = unwrap("emit-ptx", ptx::emit_ptx(k, al_sym("sm_80")));
  const auto _parsed = unwrap("ptx-parse", pi::ptx_parse(ptx_src));
  const auto ptx_res = unwrap("ptx-launch", pi::ptx_launch_for_kernel(ptx_src, k, grid, args, 200000));
  const auto sim_out = sim::buf_f32_to_list(al_get(al_head(al_tail(sim_res)), "out"));
  const auto ptx_out = sim::buf_f32_to_list(al_get(al_head(al_tail(ptx_res)), "out"));
  if (((al_head(sim_res) == 0) &&
    (al_head(ptx_res) == 0) &&
    al_truthy(f32_bits_equal(sim_out, ptx_out)))) {
    return al_cat("ptx_bytes=", al_str(al_len(ptx_src)), " out0=", al_str(al_head(sim_out)), " GUIDE_03_OK");
  } else {
    throw std::runtime_error(al_str("GUIDE_03_FAILED"));
  }
}
```

#### Real Observed Output & Genuine Generated PTX 7.0 (`swish_gate_row`)

Running `guide_03_custom_kernel.aln` produces:

```text
"ptx_bytes=6208 out0=0.1648932844400406 GUIDE_03_OK"
```

Here are verbatim excerpts of the **real PTX 7.0 (`sm_80`)** emitted by `ptx/emit-ptx` for `swish-gate-row` (showing the frozen `(ptr, len)` launch ABI, `.shared` array, non-trapping OOB `red.global.or.b32`, explicit `fma.rn.f32`, `shfl.sync.down.b32`, `bar.sync 0`, `rsqrt.approx.f32`, and `ex2.approx.f32`):

```ptx
.version 7.0
.target sm_80
.address_size 64

.visible .entry swish_gate_row(
    .param .u64 p_x_ptr,
    .param .u64 p_x_len,
    .param .u64 p_gate_ptr,
    .param .u64 p_gate_len,
    .param .u64 p_out_ptr,
    .param .u64 p_out_len,
    .param .s32 p_rows,
    .param .s32 p_cols,
    .param .f32 p_eps,
    .param .u64 p__err_flag
)
.maxntid 32, 1, 1
{
    .shared .align 8 .b8 smem_ssq[128];
    ...
L_2:
    setp.lt.s64 %p2, %rd8, %rd3;
    @!%p2 bra L_3;
    add.s64 %rd9, %rd6, %rd8;
    cvt.u64.s64 %rdu11, %rd9;
    setp.lt.s64 %p3, %rd9, 0;
    setp.ge.u64 %p4, %rdu11, %rdu2;
    or.pred %p5, %p3, %p4;
    @%p5 bra L_4;
    ...
    ld.global.f32 %f5, [%rdu13];
    bra L_5;
L_4:
    red.global.or.b32 [%rdu10], 1;
    mov.f32 %f5, 0f00000000;
L_5:
    mov.f32 %f6, %f5;
    fma.rn.f32 %f7, %f6, %f6, %f4;
    mov.f32 %f4, %f7;
    add.s64 %rd10, %rd8, %rd1;
    mov.s64 %rd8, %rd10;
    bra L_2;
L_3:
    mov.s32 %r8, 16;
    mov.b32 %rb0, %f4;
    cvt.u32.s32 %ru3, %r8;
    shfl.sync.down.b32 %rb1, %rb0, %ru3, 31, 0xffffffff;
    mov.b32 %f8, %rb1;
    add.rn.f32 %f9, %f4, %f8;
    ...
    st.shared.f32 [%ru11], %f4;
    bra L_7;
L_6:
    red.global.or.b32 [%rdu10], 1;
L_7:
    bar.sync 0;
    ...
    ld.shared.f32 %f18, [%ru15];
    ...
    cvt.rn.f32.s32 %f19, %r1;
    div.rn.f32 %f20, %f18, %f19;
    add.rn.f32 %f21, %f20, %f0;
    rsqrt.approx.f32 %f22, %f21;
    ...
    neg.f32 %f31, %f28;
    mul.rn.f32 %f32, %f31, %f2;
    ex2.approx.f32 %f33, %f32;
    add.rn.f32 %f34, %f30, %f33;
    div.rn.f32 %f35, %f29, %f34;
    ...
    st.global.f32 [%rdu22], %f38;
```

---

### 2.2 Static Uniformity Verification, `:alias` RMW Rules & Race Detection

Every kernel passes a 4-stage verification pipeline before it ever touches a GPU driver:

| Stage | Module / Tool | What It Guarantees |
| :--- | :--- | :--- |
| **1. Static Verifier & Bank Check** | `lib/exp/ml/gpu_verify.aln`, `lib/exp/ml/gpu_bank_check.aln` | Control-dependence uniformity analysis rejects `sync-threads` or `warp-shfl-*` inside any divergent `if`/`while` or after a divergent exit; checks `cp.async` drain invariants, `block_size % 32 != 0` with warp shuffles, `.shared > 49152 B`, `i32` global indices, RO slice writes, cross-lane indexing on `:alias`-declared in-place slices, and 32-bank shared-memory bounds + conflict degree. |
| **2. SIMT Race Simulator** | `lib/exp/ml/simt_sim.aln` | Tracks per-element `(write_epoch, writer, read_epoch, readers, atomic_used)` across barrier epochs on both `.shared` and global backing buffers to catch intra-block and cross-block **`RAW`**, **`WAR`**, **`WAW`**, and **mixed atomic/non-atomic races** (e.g. dropping either `sync-threads` in `tiled_matmul_f32` fails immediately), plus OOB faults and step-budget limits. |
| **3. PTX Semantic Parity** | `lib/exp/ml/ptx_interp.aln` | Parses and executes the exact emitted PTX text and checks **`ptx_interp(ptx_emit(ir)) == simt_sim(ir)` bit-for-bit**, certifying emitter faithfulness on NaNs, signed zeros, `.rn` rounding, and `0x1f` shuffle clamping. |
| **4. Real NVIDIA `ptxas` / `nvdisasm`** | `ptxas --gpu-name=sm_80` / `sm_90` | Compiles emitted `.version 7.0` (`sm_80`) and `.version 7.8` (`sm_90`) PTX to real SASS with **0 errors and 0 bytes stack/register spills** (`FFMA`/`LDG`/`LDS`/`BAR`/`SHFL` verified via `nvdisasm`). |

**In-place kernels and `:alias`**: By default, `KERNEL_LAUNCH` enforces strict byte-range non-overlap between every mutable slice and every other slice in a launch. Kernels that intentionally perform in-place updates (such as fused `AdamW`) declare `:alias ((ro-param mut-param) ...)`. `gpu_verify` then bars `ro-param` as a uniform source and statically enforces **same-index RMW** (every load from `ro-param` and store to `mut-param` must use the identical SSA index value).

---

### 2.3 Automatic Graph Fusion: 13x Launch Reduction, Up to 4.73x Speedup

Because Alien-ML models are pure computation DAGs and Alien-S-GPU kernels are plain S-expression data, `fuse.aln` automatically lowers static-shape subgraphs into verified Alien-S-GPU kernels with zero external compiler dependencies:

1. **Maximal pointwise + broadcast chains**: collapses elementwise/broadcast/cast graphs into a single 1D kernel.
2. **1-pass and 2-pass innermost-row reductions + prologue/epilogue**: synthesizes shared-memory + warp-shuffle kernels for `RMSNorm`, `LayerNorm`, `Softmax`, and `CrossEntropy` across arbitrary row widths (`D < 32` and `D > block_size`).
3. **GEMM boundaries & collective barriers**: routes `matmul`/`bmm` to `cuBLAS` (on CUDA) or blocked C11 (on CPU), and **never** fuses or reorders across distributed collective token edges.

Look at [`examples/ml/guide/guide_04_fusion.aln`](../examples/ml/guide/guide_04_fusion.aln) rendered verbatim as C++20 via `./build/alien-render --lang cpp --file examples/ml/guide/guide_04_fusion.aln`:

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file examples/ml/guide/guide_04_fusion.aln
// (C++20 runtime header preamble & sequence helpers omitted; functions below are verbatim)

// namespace strx = exp::str  (import exp.str)
// namespace ten = exp::ml::tensor  (import exp.ml.tensor)
// namespace f = exp::ml::ops  (import exp.ml.ops)
// namespace fuse = exp::ml::fuse  (import exp.ml.fuse)
// namespace fuse_rt = exp::ml::fuse_rt  (import exp.ml.fuse_rt)
// namespace ptx = exp::ml::ptx_emit  (import exp.ml.ptx_emit)
// namespace rt = exp::ml::runtime  (import exp.ml.runtime)
// namespace xrt = exp::ml::exec_rt  (import exp.ml.exec_rt)

/// Transformer residual block: RMSNorm(x, w) + bias -> GELU -> + residual.
[[nodiscard]] AlVal residual_block(auto ins) {
  const auto x = al_nth(0, ins);
  const auto w = al_nth(1, ins);
  const auto bias = al_nth(2, ins);
  const auto h = f::t_rmsnorm(x, w, 1.0e-5);
  const auto act = f::t_gelu(f::t_add(h, bias));
  return f::t_add(act, x);
}

/// Compiles the residual block, compares fused vs eager outputs, and prints generated PTX.
/* effects: (!io !fs !fs-ro !net !exec !try !dyn) */
[[nodiscard]] int64_t main_() {
  const auto rt_bin = unwrap("build-rt", rt::rt_build_daemon(".", nullptr));
  const auto sess = unwrap("rt-start", rt::rt_start(rt_bin, "auto"));
  const auto specs = al_list(
    al_list("x", al_sym("f32"), sexp(4, 16)),
    al_list("w", al_sym("f32"), sexp(16)),
    al_list("bias", al_sym("f32"), sexp(16))
  );
  const auto cg = unwrap(
    "ml-compile-plan",
    fuse_rt::ml_compile_plan(sess, "transformer_block", 1, residual_block, specs, nullptr)
  );
  const auto plan = fuse_rt::compiled_graph_plan(cg);
  const auto unfused = fuse::fusedplan_unfused_ops(plan);
  const auto launches = fuse::fusedplan_fused_launches(plan);
  const auto kernels = fuse::fusedplan_fused_kernels(plan);
  const auto _log1 = al_print(al_cat("unfused_ops=", al_str(unfused), " fused_launches=", al_str(launches), " fused_kernels=", al_str(al_len(kernels))));
  const auto x = unwrap(
    "up-x",
    xrt::ml_upload_tensor_bang(
      sess,
      ten::tensor_from_f32_list(sexp(4, 16), make_seq(0, 64, -0.5, 0.02, nullptr))
    )
  );
  const auto w = unwrap(
    "up-w",
    xrt::ml_upload_tensor_bang(
      sess,
      ten::tensor_from_f32_list(sexp(16), make_seq(0, 16, 0.8, 0.03, nullptr))
    )
  );
  const auto b = unwrap(
    "up-b",
    xrt::ml_upload_tensor_bang(
      sess,
      ten::tensor_from_f32_list(sexp(16), make_seq(0, 16, -0.1, 0.01, nullptr))
    )
  );
  const auto inputs = al_list(x, w, b);
  const auto fused_out = al_head(unwrap("ml-exec-compiled!", fuse_rt::ml_exec_compiled_bang(sess, cg, inputs, nullptr)));
  const auto eager_out = al_head(unwrap("ml-run!", xrt::ml_run_bang(sess, al_list(residual_block(inputs)), nullptr)));
  const auto fused_vals = unwrap("dl-fused", xrt::ml_to_host_list_bang(sess, fused_out));
  const auto eager_vals = unwrap("dl-eager", xrt::ml_to_host_list_bang(sess, eager_out));
  const auto first_gir = al_head(al_tail(al_head(kernels)));
  const auto ptx_src = unwrap("emit-ptx", ptx::emit_ptx(first_gir, al_sym("sm_80")));
  const auto _log2 = al_print(al_cat("--- PTX snippet (sm_80) ---\n", head_lines(ptx_src, 12)));
  const auto _fc = fuse_rt::ml_free_compiled_bang(sess, cg);
  const auto _f1 = rt::rt_free(sess, ten::tensor_rt_handle(fused_out));
  const auto _f2 = rt::rt_free(sess, ten::tensor_rt_handle(eager_out));
  const auto _f3 = rt::rt_free(sess, ten::tensor_rt_handle(x));
  const auto _f4 = rt::rt_free(sess, ten::tensor_rt_handle(w));
  const auto _f5 = rt::rt_free(sess, ten::tensor_rt_handle(b));
  const auto _stop = rt::rt_stop(sess);
  if (((launches < unfused) &&
    (al_len(kernels) >= 1) &&
    al_truthy(allclose(fused_vals, eager_vals, 0.0001)))) {
    (void)(al_print("GUIDE_04_OK"));
    return 0;
  } else {
    throw std::runtime_error(al_str("GUIDE_04_FAILED"));
  }
}
```

#### Real Observed Output (`guide_04_fusion.aln`) & Fusion Benchmark (`m3b_fuse_test.aln`)

```text
unfused_ops=17 fused_launches=2 fused_kernels=2
--- PTX snippet (sm_80) ---
.version 7.0
.target sm_80
.address_size 64

.visible .entry fused_rmsnorm_0(
    .param .u64 p_x_ptr,
    .param .u64 p_x_len,
    .param .u64 p_w_ptr,
    .param .u64 p_w_len,
    .param .u64 p_out_ptr,
    .param .u64 p_out_len,
    .param .s32 p_rows,
GUIDE_04_OK
```

| Fusion Workload | Unfused Ops | Fused Launches | Launch Reduction | Measured Wall-Time Speedup (`cpu-rt`) |
| :--- | :---: | :---: | :---: | :---: |
| `bias + gelu + residual` (`tests/ml/m3b_fuse_test.aln`) | `13` | `1` | **13.0x** | **3.66x - 4.73x** (up to **4.73x** peak; `3.66x` under load) |
| `RMSNorm(x, w) + bias -> GELU -> + residual` (`guide_04_fusion.aln`) | `17` | `2` | **8.5x** | Matches eager within `1e-4`; emits 2 verified PTX 7.0 kernels |

---

### 2.4 Portable CPU/CUDA Execution, `cuBLAS` Fast Path & `with-ml-epoch`

The exact same Alien-S-GPU kernel compiles seamlessly to either:
- **CUDA (`sm_80` / `sm_90`)**: `rt/rt-kernel-load` selects the PTX target for the session and loads the module via `cuModuleLoadDataEx`. Kernel launches and available `cuBLAS` GEMM/BMM routines execute on the session's CUDA stream. The daemon enables cuBLAS only if `cublasSetMathMode` is present and successfully sets `CUBLAS_PEDANTIC_MATH`. If the setter is missing or fails, the daemon destroys the cuBLAS handle, unloads `libcublas`, and uses generated PTX for supported GEMM/BMM instead.
- **Compiled C11 CPU**: `cpu_emit.aln` lowers uniform regions outside work-item loops, splits at every `sync-threads` and `warp-shfl-*`, compiles with `-std=c11 -O3 -ffp-contract=off -fno-fast-math`, caches `.so` artifacts under a SHA-256-verified `0700` directory, and parallelizes blocks across a fixed pthread pool.

Look at [`examples/ml/guide/guide_06_cuda_gpu.aln`](../examples/ml/guide/guide_06_cuda_gpu.aln) (`scaled-residual` in compact Alien S-expr, followed by the verbatim C++20 rendering via `./build/alien-render --lang cpp --file examples/ml/guide/guide_06_cuda_gpu.aln` of its portable launch & `with-ml-epoch` leak-free scope):

```lisp
;; Compact Alien-S-GPU kernel (from examples/ml/guide/guide_06_cuda_gpu.aln)
(def axpy-kernel () -> any
  '(def-kernel scaled-residual
     ((alpha f32)
      (x (slice f32 global))
      (y (slice f32 global))
      (out (slice f32 global mut))
      (n i32))
     (:block (32 1 1))
     (let* ((idx i64 (+ (* (cast i64 (bid-x)) (cast i64 (bdim-x))) (cast i64 (tid-x))))
            (n64 i64 (cast i64 n)))
       (if (< idx n64)
         (put! out idx (fma alpha (at x idx) (at y idx)))))))
```

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file examples/ml/guide/guide_06_cuda_gpu.aln
// (C++20 runtime header preamble & axpy_kernel AST omitted; functions below are verbatim)

// namespace strx = exp::str  (import exp.str)
// namespace ten = exp::ml::tensor  (import exp.ml.tensor)
// namespace gpu = exp::ml::gpu_fe  (import exp.ml.gpu_fe)
// namespace gv = exp::ml::gpu_verify  (import exp.ml.gpu_verify)
// namespace sim = exp::ml::simt_sim  (import exp.ml.simt_sim)
// namespace rt = exp::ml::runtime  (import exp.ml.runtime)
// namespace xrt = exp::ml::exec_rt  (import exp.ml.exec_rt)

/// Uploads inputs, launches the compiled kernel on sess, and downloads outputs.
/* effects: (!io !fs !fs-ro !net !try) */
[[nodiscard]] AlVal run_axpy_step_bang(auto sess, auto kid, auto alpha, auto x_vals, auto y_vals, auto n) {
  const auto tx = unwrap(
    "up-x",
    xrt::ml_upload_tensor_bang(sess, ten::tensor_from_f32_list(sexp(8), x_vals))
  );
  const auto ty = unwrap(
    "up-y",
    xrt::ml_upload_tensor_bang(sess, ten::tensor_from_f32_list(sexp(8), y_vals))
  );
  const auto ho = unwrap("fill-o", rt::rt_fill(sess, "f32", n, 0.0));
  const auto args = al_list(
    al_list(al_sym("s"), al_sym("f32"), alpha),
    al_list(al_sym("r"), al_sym("f32"), ten::tensor_rt_handle(tx)),
    al_list(al_sym("r"), al_sym("f32"), ten::tensor_rt_handle(ty)),
    al_list(al_sym("w"), al_sym("f32"), ho),
    al_list(al_sym("s"), al_sym("i32"), n)
  );
  const auto ef = unwrap(
    "launch",
    rt::rt_kernel_launch(sess, kid, sexp(1, 1, 1), sexp(32, 1, 1), true, args)
  );
  const auto to = ten::tensor_from_rt_handle(ho, al_sym("f32"), sexp(8));
  const auto vals = unwrap("dl-o", xrt::ml_to_host_list_bang(sess, to));
  if ((ef == 0)) {
    return vals;
  } else {
    throw std::runtime_error(al_str("kernel fault"));
  }
}

/// Launches a verified custom kernel on CPU or CUDA inside with-ml-epoch and verifies parity.
/* effects: (!io !fs !fs-ro !net !exec !try !dyn) */
[[nodiscard]] int64_t main_() {
  const auto backend_req = pick_backend(al_tail(sys_argv()));
  const auto rt_bin = unwrap("build-rt", rt::rt_build_daemon(".", nullptr));
  const auto sess = unwrap("rt-start", rt::rt_start(rt_bin, backend_req));
  const auto k = unwrap("parse-kernel", gpu::parse_kernel(axpy_kernel()));
  const auto _verified = unwrap("verify-kernel", gv::verify_kernel(k));
  const auto kid = unwrap("rt-kernel-load", rt::rt_kernel_load(sess, k));
  const auto x_vals = sexp(1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0);
  const auto y_vals = sexp(0.5, -1.0, 1.5, -2.0, 2.5, -3.0, 3.5, -4.0);
  const auto n = 8;
  const auto alpha = 2.5;
  const auto rt_out = unwrap(
    "with-ml-epoch",
    rt::with_ml_epoch(
      sess,
      [&]() -> AlVal {
        return run_axpy_step_bang(sess, kid, alpha, x_vals, y_vals, n);
      },
      [&](auto _res) -> AlVal {
        return nullptr;
      }
    )
  );
  const auto info = unwrap("rt-info", rt::rt_info(sess));
  const auto active = strx::parse_int_strict(al_get(info, "active_handles"));
  const auto _log = al_print(al_cat("backend=", al_get(info, "backend"), " active_handles=", al_get(info, "active_handles"), " cuda_reuses=", al_get(info, "cuda_reuses")));
  const auto sim_args = al_list(
    sim::sim_arg_scalar(al_sym("f32"), alpha),
    sim::sim_arg_slice(al_sym("f32"), sim::buf_f32_from_list(x_vals)),
    sim::sim_arg_slice(al_sym("f32"), sim::buf_f32_from_list(y_vals)),
    sim::sim_arg_slice(al_sym("f32"), sim::buf_f32_make(n, 0.0)),
    sim::sim_arg_scalar(al_sym("i32"), n)
  );
  const auto sim_res = unwrap("sim-launch", sim::sim_launch(k, sexp(1, 1, 1), sim_args, 100000));
  const auto sim_out = sim::buf_f32_to_list(al_get(al_head(al_tail(sim_res)), "out"));
  const auto _stop = rt::rt_stop(sess);
  if (((active == 0) && al_truthy(allclose(rt_out, sim_out, 1.0e-6)))) {
    (void)(al_print("GUIDE_06_OK"));
    return 0;
  } else {
    throw std::runtime_error(al_str("GUIDE_06_FAILED"));
  }
}
```

#### Real Observed Output (`guide_06_cuda_gpu.aln`)

```text
backend=cpu active_handles=0 cuda_reuses=0
GUIDE_06_OK
```

Notice `active_handles=0`: no handles existed before the example entered the epoch, and it exports none. `rt/with-ml-epoch` retires non-exported handles created by its body; it does not retire handles from outer epochs. On CUDA, reusable buffers go back to the session's stream-ordered pool.

### 2.5 CUDA Graph Capture and Replay (`exp.ml.cuda_graph`)

`cg-begin!` / `cg-end!` / `cg-run!` / `cg-free!` wrap the daemon's `CGRAPH_*` verbs: work issued between `cg-begin!` and `cg-end!` is recorded (not executed) and replayed by each `cg-run!`. The capture contract:

- An allocation that misses the session pool may `cuMemAlloc` mid-capture: the daemon switches its thread to relaxed capture mode for the call. `cg-end!` returns an opaque graph ID (never reused) and hands the session's scratch pool, plus every buffer freed mid-capture, to the graph until `cg-free!`.
- Keep every tensor that is live at `cg-end!` alive until the last replay. Once one of them is freed, `cg-run!` refuses with `ERR_STALE_HANDLE`, so a replay can never write into memory a later tensor reuses.
- Any request that fails mid-capture aborts the capture and leaves the session usable: its error ends with `(CUDA Graph capture aborted)` and the next `cg-end!` reports `no active CUDA Graph capture`. Requests CUDA cannot capture fail this way: `SYNC` and `DIST_*` with `ERR_INVALID_ARG`; checked kernel launches, `DOWNLOAD` / `DOWNLOAD_INLINE`, all bulk transfers (`UPLOAD_MULTI`, `UPLOAD_MULTI_INTO`, `DOWNLOAD_MULTI` and their shared variants), uploads too large to record as memset nodes (over 1 KiB, or over 256 bytes when the size is not a multiple of 4), `FILL` patterns that would need a host copy, and `PLAN_FREE` of a plan that owns its own CUDA Graph with `ERR_CAPTURE`; `UNIQUE_CONSECUTIVE`, which reads device data back to the host, with `ERR_UNSUPPORTED`. The binary upload and download frames of the default shared-memory transport follow the same rules, and a text request that transport rejects before parsing (oversized, or holding a NUL, CR or embedded LF byte) aborts the capture too. Upload such data before `cg-begin!`. `CGRAPH_FREE` of another graph is allowed mid-capture.

**Bulk host/device transfers.** Import `exp.ml.runtime_bulk` for large frames or many small tensors. Construct a list of `BulkTensor`s with `(make-bulktensor dtype numel raw-bytes)`. `rt-upload-multi-bytes` returns handles in input order; `rt-upload-multi-into` updates distinct handles of the same dtype and size. `rt-download-multi-bytes` returns immutable `BulkView` slices that can outlive the next RPC. On Linux, `rt-with-download-multi-arena` instead passes read-only `ArenaView`s to a callback without copying the entire response into the Alien heap. Use `arena-read-bytes` to copy just the windows you need. Finish all reads before returning and do not issue another bulk call on that session from the callback. Use the owned API if you need to retain the bytes or run on a host without the arena. See the [bulk wire protocol](EXP-ML.md#52-complete-frozen-v1-wire-protocol-ascii-line-control--private-blob-data-plane).
- `BATCH_RUN` and `PLAN_RUN` are recorded without their commit synchronization.
- The RecSys ops run as CUDA kernels in both direct verbs and plans and record into graphs: `TBE_FWD` (f32, bf16 or f16 weights), `TBE_BWD_ADAGRAD` (in place, round to nearest), `TBE_QUANT_FWD` (INT8 / INT4; `TBE_QUANT_PACK` packs once on the host and uploads), `INTERACT_DOT_FWD` / `INTERACT_DOT_BWD`, `GEMM_EPI`, `HSTU_ATTN_FWD` / `HSTU_ATTN_BWD` (D up to 256) and `PADDED_TO_JAGGED`, which binary-searches its offsets on the device. These kernels never read offsets or indices on the host, so a malformed bag, sequence or out-of-range index contributes nothing instead of failing with `ERR_RANGE` as on the CPU. `TBE_BWD_ADAGRAD` sizes its row scratch for at most `min(numel(indices), rows)` distinct rows; when bag offsets that overlap across tables reference more rows than that, only that many rows are updated and the plan's active-row output never exceeds that bound. A plan whose `TBE_BWD_ADAGRAD` updates plan inputs (`p:`) rather than handles or registers, or uses stochastic rounding, stays eager. The plan's persistent `TBE_BWD_ADAGRAD` scratch is laid out from `numel(indices)`, so a run whose index count moves the gradient rows re-zeroes them before accumulating. `tests/ml/m12_gpu_plan_recsys_test.aln` covers the ops and full DLRM and HSTU plans, `tests/ml/m12_gpu_plan_tbe_scratch_test.aln` replays a `TBE_BWD_ADAGRAD` plan with changing index counts against the CPU, and `bench/ml/bench_gpu_recsys_plan.aln` compares them with PyTorch. On a CUDA session, `ml-run!` and `ml-plan-compile!` lower the RecSys tensor ops (`t-embedding-bag` and its backward, `t-rowwise-adagrad-state` / `-param`, `t-jagged-to-padded`, `t-padded-to-jagged`, `t-argsort`, `t-bucketize`, `t-tbe-fwd`, `t-dot-interact` and its backward, `t-hstu-attn-bwd`) to these device verbs. `t-hstu-attn` keeps its cuBLAS decomposition for uniform offsets known at lowering time and uses `HSTU_ATTN_FWD` for jagged ones and for offsets passed as `ml-plan-compile!` inputs, whose run-time values may differ from the sample. Operand dtypes those kernels lack (for example an f64 embedding table, or an argsort over a non-innermost axis) fail at lowering with a message that names the requirement (`tests/ml/m12_recsys_bug_c5_test.aln`).
- With `ALIEN_ML_PLAN_CGRAPH=1`, `PLAN_RUN` also captures a static plan into its own graph on first use and replays it afterwards. Inside a `cg-begin!` capture it does neither, because both synchronize: the plan runs eagerly and is recorded into the caller's graph. If a plan's own capture fails, that request reruns eagerly and the plan stays eager; a failure after the capture succeeded (launching the new graph, or copying its outputs out) is reported instead, so the plan never runs twice.

The mock driver in `ext/ml/mock_libcuda.c` models these rules (recorded nodes, replay, capture modes, and capture invalidation on forbidden calls), and `tests/ml/m9_cgraph_ptx_audit_test.aln` exercises them.

### Compiled sparse updates (`ml-compile-fast-tbe!`)

On CUDA, [`exp.ml.fuse_rt`](../lib/exp/ml/fuse_rt.aln) exposes `ml-compile-fast-tbe!` to compile a graph and append one in-place, round-to-nearest `TBE_BWD_ADAGRAD` update. A `TbeUpdate` from [`exp.ml.cuda_fuse_recsys`](../lib/exp/ml/cuda_fuse_recsys.aln) identifies the pooled-gradient output and sparse metadata inputs by zero-based position, and sets the optimizer scalars and pooling mode. Pass the resident table and f32 accumulator handles at compile time. On each `ml-exec-compiled!` call, supply resident inputs, including the original table tensor in its input position; neither state handle may be aliased, replaced, or donated. Each successful run returns the graph outputs computed before the update. Free the compiled plan before releasing its persistent state handles.

### Weight-only FP8 for RecSys (`exp.ml.fp8`)

[`exp.ml.fp8`](../lib/exp/ml/fp8.aln) packs an FP32 table or projection into E4M3FN bytes `[rows, cols]` and one FP32 scale per row. Use `fp8/rt-pack` once, then `fp8/rt-tbe-fwd` for sum or mean pooling, or `fp8/rt-qgemm` for `A[M,K] @ W[N,K]^T`. QGEMM accepts FP32 and BF16 activations and returns FP32. `fp8/qgemm-plan-line` and `fp8/tbe-plan-line` emit the same operations for `PLAN_CREATE`. The wire token is `fp8`; `e4m3` and `e4m3fn` are aliases. Scales bring the packed footprint to `rows * (cols + 4)` bytes, approaching 4× smaller than FP32 and 2× smaller than BF16 as rows widen.

The codec rounds ties to even, preserves signed zero and NaN, and saturates to ±448 (including infinities). By default, all devices dequantize weights without converting activations to FP8 and accumulate in FP32. The CPU and portable CUDA paths can differ in reduction order.

On `sm_89+` (Ada and newer), `ALIEN_ML_FP8_NATIVE=1` enables experimental FP8 tensor cores for aligned QGEMM shapes, using native PTX or a workspace-free cuBLASLt algorithm if one is available. The device requires activations to round-trip exactly and excludes subnormal or non-finite operands and extreme scales. Failed guards fall back to the original weight-only FP32 accumulation, without a host readback during graph replay. The Lt qualification and speculative matmul can still cost time when the guard fails. Tensor cores can accumulate at reduced internal precision even with FP32 output, so exact input conversion does not imply FP32-equivalent results. Keep the default path if you require FP32 accumulation. Either `ALIEN_ML_FP8_LT=0` or `ALIEN_ML_NO_CUBLASLT_GEMM=1` disables FP8 Lt, not native PTX. A driver that cannot load the native module uses portable PTX.

Run the `fp8` section of [`tests/ml/run_ml_tests.aln`](../tests/ml/run_ml_tests.aln) for codec, PTX and plan checks. Set `ALIEN_ML_FP8_GPU=1` within an exclusive GPU allocation for live CUDA; the test enables CUDA Graph capture in its daemon, so no other flag is needed. The `cuda` section always requires the live FP8 graph check. To certify the experimental tensor-core arithmetic itself on `sm_89+`, also set `ALIEN_ML_FP8_NATIVE=1`. The native test compares asymmetric 16×32×1024 dots (both FP32 and BF16 activations) with a binary64 reference, requiring per-output absolute error below 0.1% of the sum of absolute products. This is a certification tolerance for that fixture, not a general error bound. Portable QGEMM is checked on the same fixture with a tighter 0.001% tolerance. Native execution requires physical hardware and is separate from PTX assembly checks. To require an actual cuBLASLt run rather than a skip when no suitable algorithm is available, also set `ALIEN_ML_FP8_LT=1` and leave the global Lt opt-out unset. `INFO` reports `fp8_qgemm=portable` or `fp8_qgemm=native` after the first CUDA FP8 QGEMM.

[`bench/ml/bench_fp8_recsys.aln`](../bench/ml/bench_fp8_recsys.aln) compares persistent weight bytes, eager RPC latency including synchronization, and error versus FP32. Each format is warmed and measured in a fresh daemon. The benchmark reports median and p95 from 100 calls per block, with an independent `FP32/recheck` block after the variants to show baseline drift. These are not device-kernel timings. Set `ALIEN_ML_FP8_GPU=1` within an exclusive GPU allocation to include CUDA.

### 2.6 Apple Silicon Metal GPU Sessions (`exp.ml.metal_rt`)

`alien_ml_rt --device metal` (also `metal:0` or `--backend metal`) opens the Metal backend in [`ext/ml/rt_metal_ops.m`](../ext/ml/rt_metal_ops.m), wired into the daemon by [`ext/ml/rt_metal_dispatch.h`](../ext/ml/rt_metal_dispatch.h):

- Every tensor of a Metal session is a shared-storage `MTLBuffer` whose CPU view backs the slot, so uploads, downloads, `FILL` and all host verbs work in place, and the generic `GEMM` / `CAST` (f32, f16) verbs run on the GPU.
- The destination-passing `MTL_*` verbs (`GEMM`, `GEMV`, `Q8_0_GEMV`, `Q4_G32_GEMV`, `RMSNORM`, `ROPE` with a position offset, `SOFTMAX`, `SWIGLU`, `SDPA` over a strided `[Hkv, Skcap, D]` KV cache, `ADD`, `EMBED`, `CAST`, `COPY`, `SIMDGROUP`, `INFO`) run on Metal, and on `--device cpu` sessions through an FP32 host reference, so one client can compare both backends.
- FP32 and FP16 GEMM use 64x64 `simdgroup_matrix` tiles (FP32 accumulators) when `M`, `N` and `K` are at least 16 on Apple7+ or Mac2 GPUs, and the 16x16 kernels otherwise (`ALIEN_METAL_NO_SIMDGROUP=1` or `MTL_SIMDGROUP 0` forces the fallback).
- Without Metal, the daemon prints `ERR_NO_METAL <reason>` and exits with status 3 before creating a session; `mtl-open` returns `(err . "ERR_NO_METAL: ...")`.

[`lib/exp/ml/metal_rt.aln`](../lib/exp/ml/metal_rt.aln) wraps the verbs and runs a Llama-style decoder (`llama-load!`, `llama-forward!`, `llama-generate!`) with FP32, FP16, Q8_0 or Q4_G32 weights. Only token ids are uploaded and only the final logits are downloaded per step. `make-llamaweights` and `make-llamalayerw` build a model from your own tensors; `llama-load!` checks the config and the length of every tensor before it uploads anything, and it uploads inside a runtime epoch, so a failure part way (out of memory, a full slot table, a NaN or Inf weight to quantize) returns `(err . msg)` and frees everything it had uploaded. [`tests/ml/m13_metal_ml_rt_test.aln`](../tests/ml/m13_metal_ml_rt_test.aln) checks a 2-layer model (16-token prefill plus 8 decode steps) against a pure-Alien reference, and on macOS it also compares the Metal session with the CPU session. The daemon builds on Linux and macOS: [`ext/ml/rt_common.h`](../ext/ml/rt_common.h) keeps the Linux-only interfaces (`futex`, `prctl(PR_SET_PDEATHSIG)`, `accept4`/`SOCK_CLOEXEC`, `posix_fallocate`) behind `__linux__` and gives Darwin POSIX equivalents (a mutex/condvar parking lot for the thread pool, a polling wait for the SHM ring, a `getppid()` watchdog thread, `fcntl(FD_CLOEXEC)` plus `SO_NOSIGPIPE`). On Linux the test also compiles the daemon in a simulated Darwin environment (`__APPLE__` defined, `__linux__` undefined, Linux-only headers rejected) so a new Linux-only dependency fails the gate. `exp.ml.runtime` compiles `rt_metal_ops.m` with the daemon's sanitizer flags on Darwin and reports an error if that compile fails. On hosts without an Apple GPU, [`tests/ml/m13_metal_msl_emu_test.aln`](../tests/ml/m13_metal_msl_emu_test.aln) runs all 18 MSL kernels (including the `simdgroup_matrix` GEMMs) on a CPU emulator, with IEEE denormals and with flush-to-zero, against FP64 or bit-exact references.

---

### 2.7 Vulkan Compute Sessions

`make ml-runtime` builds `ext/ml/build/alien-ml-rt` and `ext/ml/build/libalien_ml_rt.so`. The Vulkan backend needs no SDK or link-time Vulkan library. At runtime it needs a Vulkan 1.1 loader and a compute-capable device, including software ICDs such as Lavapipe for explicit requests. Start the daemon with `--device vulkan` (or `vulkan:0`), use `rt-start` with `"vulkan"` in `exp.ml.runtime`, or pass `"vulkan"` to `rtf-start` in `exp.ml.runtime_ffi`. An unavailable backend returns `ERR_NO_VULKAN UNAVAILABLE` instead of opening a CPU session. `READY` and `INFO` report the selected backend.

`auto` still prefers CUDA. Outside macOS, without an explicit CUDA ordinal or deterministic mode, it next tries Vulkan on integrated or discrete GPUs only, then falls back to CPU. On macOS, `auto` skips Vulkan and uses the native CPU path when CUDA is unavailable. Use `vulkan` explicitly on macOS or to select a virtual GPU or software ICD on other platforms. Metal remains an explicit daemon selection. Automatic Vulkan sessions can fall back to CPU for generic GEMM if staging or dispatch fails.

The [Vulkan adapter](../ext/ml/rt_vulkan_dispatch.h) stages only the active operand and destination slices for each synchronous dispatch. It accelerates generic FP32 `GEMM` and eleven existing `MTL_*` verbs on a Vulkan session: FP32 `ADD`, `SWIGLU`, `RMSNORM`, `SOFTMAX`, `ROPE`, `GEMM`, `GEMV`, `Q8_0_GEMV`, and the on-device LLM verbs `Q4_G32_GEMV` (Metal / NEON nibble and per-group scale layout), `SDPA` (causal GQA attention over a `[B, H_kv, Sk_cap, D]` KV cache with the Metal mask and NaN rules), and `EMBED` (`u32` / `i32` / `i64` token ids, validated against `[0, V)` before dispatch and re-checked in the shader so no table read is out of bounds). Use the `exp.ml.metal_rt` verb wrappers with a session opened by `rt-start`. Other operations, including FP16 verbs, `CAST`, and `COPY`, run on the host. All eleven SPIR-V kernels are emitted in C by [`rt_vulkan_spirv.h`](../ext/ml/rt_vulkan_spirv.h) and checked by its verifier; [`tests/multi_target/p10_mt_apple_android_ml_test.aln`](../tests/multi_target/p10_mt_apple_android_ml_test.aln) runs them on a SPIR-V interpreter and any live Vulkan ICD against CPU references. DLPack exports reference CPU memory, not Vulkan handles; the exported buffers can outlive the session. Inspect `vulkan_dispatches`, `vulkan_active_handles`, and `vulkan_live_bytes` in `INFO` to confirm dispatch and staging cleanup.

Run `make test-ml-vulkan` on Linux to check strict builds, no-ICD behavior and FP64 reference parity. Set `ALIEN_ML_AARCH64_SYSROOT` to a Linux AArch64 sysroot to also cross-compile the runtime objects.

---

## Track 3: For Distributed Systems Engineers

### 3.1 Why Distributed ML Fails in Practice (and How Alien-ML Fixes It)

Distributed training failures rarely look like clean exceptions; they look like 64 GPUs idling at 100% power until a 30-minute NCCL watchdog fires, silent parameter divergence across ranks, or corrupted optimizer states after a partial failure. Alien-ML addresses each failure mode structurally:

| Production Failure Mode | How Alien-ML Fixes It by Construction |
| :--- | :--- |
| **Silent collective deadlock** (rank 0 calls `allreduce([4])` while rank 1 calls `allreduce([5])` or skips an op) | **Preflight schedule agreement**: before transferring data, peers exchange `(pg-id, seq-num, op, shape, dtype)` on the control ring and abort immediately with `ERR_DIST_SCHEDULE_MISMATCH`. |
| **Unbounded hang on dead peer** | Every socket `poll()` and collective wait carries a bounded `timeout-ms`; any peer drop or timeout fails closed (`ERR_DIST_TIMEOUT` / `ERR_DIST_PEER_CLOSED`) and invalidates the process group (`ERR_DIST_GROUP_ABORTED`) for clean checkpoint restart. |
| **Non-deterministic reduction order across ranks** | PyTree maps traverse keys in **canonical lexicographic order**, unused parameters contribute deterministic zero tensors, and effect-typed collectives (`!ml-dist`) thread explicit `(pg-id, seq-num, dist-token, phase)` edges that `graph.aln` and `fuse.aln` never CSE, reorder, or dead-code prune. |
| **Local-user traffic injection on shared hosts** | Daemon-owned TCP rings verify `(pg-id, rank, auth-token)` on every peer connection (`ERR_DIST_AUTH` on mismatch); local RPC runs over a `0600` `AF_UNIX` socket inside a `0700` `flock`-guarded session directory. |
| **Memory leaks or half-updated state on partial failure** | Inside `BATCH_RUN`, every op writes to provisional allocations or validated `:donate` slots. Pre-overwrite errors roll back all provisional memory cleanly; post-overwrite or async CUDA errors poison the session (`ERR_SESSION_POISONED`) so callers cannot blindly double-step an optimizer. |

---

### 3.2 DDP, ZeRO-1, 1D Tensor Parallel & Deadlock Safety (`guide_05_distributed.aln`)

[`examples/ml/guide/guide_05_distributed.aln`](../examples/ml/guide/guide_05_distributed.aln) spawns two real worker OS processes over the authenticated TCP ring and runs four distributed workloads back-to-back in one script:

1. **DDP token-weighted gradient sync** (`dist.ddp_sync_grads_bang`): sums gradients and valid tokens across ranks and divides once by the global valid-token count.
2. **ZeRO-1 sharded AdamW** (`dist.zero1_init_bang` + `dist.zero1_step_bang`): shards optimizer moments `1/W` per rank, updates locally, and all-gathers updated weights.
3. **1D Tensor Parallel MLP + sharded grad clipping** (`dist.tp_mlp_fwd_bwd_bang` + `dist.tp_clip_grad_norm_bang`): `ColParallelLinear -> SiLU -> RowParallelLinear` with bias added strictly after the forward all-reduce, and global grad-norm clipping that counts replicated parameter norms once while all-reducing sharded parameter norms.
4. **Deliberate shape mismatch** (rank 0 passes length `4`, rank 1 passes length `5`): immediately rejected by preflight agreement with `ERR_DIST_SCHEDULE_MISMATCH`.

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_05_distributed.aln
# (top boilerplate & coordinator spawn plumbing omitted; run_worker_bang below is verbatim)

import exp.str as strx
import exp.sh as sh
import exp.ml.tensor as ten
import exp.ml.runtime as rt
import exp.ml.exec_rt as xrt
import exp.ml.dist as dist

# Runs rank's 2-process DDP + ZeRO-1 + 1D Tensor Parallel + schedule-mismatch check.
# !caps: (!io !fs !fs-ro !net !exec !try !dyn)
def run_worker_bang(rank, port, rt_bin, out_path):
    sess = unwrap("rt-start", rt.rt_start(rt_bin, "cpu"))
    pg = unwrap("dist-init!", dist.dist_init_bang(sess, 0, rank, 2, "tcp", "127.0.0.1", port, "guide05_tok", 15000))
    w0 = unwrap("up-w", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([4], [1.0, 2.0, 3.0, 4.0])))
    g_vals = ([0.2, 0.4, 0.6, 0.8] if al_num_eq(rank, 0) else [0.6, 0.8, 1.0, 1.2])
    g0 = unwrap("up-g", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([4], g_vals)))
    ddp_res = unwrap("ddp-sync-grads!", dist.ddp_sync_grads_bang(pg, 1, ["w"], map_put({}, "w", g0), 2))
    ddp_g = head(ddp_res).get("w")
    ddp_vals = unwrap("dl-ddp", xrt.ml_to_host_list_bang(sess, ddp_g))
    p_map = map_put({}, "w", w0)
    zstate = unwrap("zero1-init!", dist.zero1_init_bang(pg, p_map, ["w"]))
    zres = unwrap("zero1-step!", dist.zero1_step_bang(
        pg,
        tail(ddp_res),
        p_map,
        head(ddp_res),
        zstate,
        ["w"],
        0.05,
        0.9,
        0.999,
        1.0e-8,
        0.01
    ))
    zero_vals = unwrap("dl-zero1", xrt.ml_to_host_list_bang(sess, (nth(0, zres)).get("w")))
    w1_full = ten.tensor_from_f32_list([8, 4], make_seq(0, 32, -0.3, 0.02, None))
    b1_full = ten.tensor_from_f32_list([8], make_seq(0, 8, 0.1, 0.01, None))
    w2_full = ten.tensor_from_f32_list([4, 8], make_seq(0, 32, -0.2, 0.015, None))
    b2_rep = unwrap("up-b2", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([4], [0.05, 0.06, 0.07, 0.08])))
    col = unwrap("tp-shard-col!", dist.tp_shard_col_bang(pg, w1_full, b1_full))
    w2_row = unwrap("tp-shard-row!", dist.tp_shard_row_bang(pg, w2_full))
    x = unwrap("up-x", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([2, 4], make_seq(0, 8, 0.2, 0.05, None))))
    dy = unwrap("up-dy", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([2, 4], make_seq(0, 8, -0.1, 0.02, None))))
    tp = unwrap("tp-mlp-fwd-bwd!", dist.tp_mlp_fwd_bwd_bang(pg, nth(2, zres), x, head(col), tail(col), w2_row, b2_rep, dy))
    clip = unwrap("tp-clip-grad-norm!", dist.tp_clip_grad_norm_bang(pg, nth(6, tp), [nth(5, tp)], [nth(2, tp), nth(3, tp), nth(4, tp)], 0.5))
    tp_y = unwrap("dl-tp-y", xrt.ml_to_host_list_bang(sess, nth(0, tp)))
    tp_norm = nth(2, clip)
    bad_n = (4 if al_num_eq(rank, 0) else 5)
    bad_t = unwrap("up-bad", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_f32_list([bad_n], make_seq(0, bad_n, 1.0, 0.0, None))
    ))
    sched_res = dist.dist_all_reduce_bang(pg, nth(3, clip), bad_t, sym("sum"))
    sched_msg = (tail(sched_res) if al_eq(head(sched_res), sym("err")) else "unexpected-ok")
    _destroy = dist.dist_destroy_bang(pg)
    _stop = rt.rt_stop(sess)
    write_file(out_path, format_sexp([ddp_vals, zero_vals, tp_y, tp_norm, sched_msg]))
    return 0
```

#### Real Observed Output (`guide_05_distributed.aln`)

```text
DDP synced grad=(0.20000000298023224 0.30000001192092896 0.4000000059604645 0.5)
ZeRO-1 weights=(0.9494999647140503 1.9490000009536743 2.948499917984009 3.947999954223633) TP grad_norm=0.16906987314937852
Preflight safety=ERR <request-id> 0 ERR_DIST_SCHEDULE_MISMATCH collective schedule mismatch (seq=8 vs 8, op=1 vs 1)
GUIDE_05_OK
```

Both ranks produce bit-identical DDP gradients, ZeRO-1 weights, and 1D TP outputs, then abort cleanly on the mismatched `allreduce` in milliseconds instead of hanging.

---

### 3.3 Layer-Level FSDP (2.16x Lower `peak_bytes`) & `2x2` DPxTP Composition

Beyond DDP, ZeRO-1, and 1D TP, `lib/exp/ml/dist.aln` provides two higher-scale strategies verified in [`tests/ml/m5_dist_test.aln`](../tests/ml/m5_dist_test.aln):

1. **Layer-level FSDP (ZeRO-3) via `fsdp-apply`**:
   - Forward gathers `W_full` (`:phase 'fwd`), runs the layer, immediately releases `W_full` back to the allocator, and retains only `(shard-params, x)` for backward.
   - Its custom backward VJP re-gathers `W_full` (`:phase 'bwd`, never CSE'd with `:phase 'fwd`!), computes `(dW_full, dx)`, releases `W_full` immediately, and `reduce-scatter`s `dW_full` onto each rank's shard.
   - **Measured peak resident memory** (`tests/ml/m5_dist_test.aln`, 2-rank 4-layer MLP):

     | Strategy | Measured `peak_bytes` (per rank) | Reduction vs. DDP | Parity vs. Single-Rank Ref |
     | :--- | :---: | :---: | :---: |
     | Replicated DDP baseline | `129,316 B` | `1.00x` | Reference |
     | Layer-level FSDP (ZeRO-3) | **`59,648 B`** | **2.16x lower** | Matches within `1e-4` (or 4 f32 ulps); rank 0 == rank 1 bit-identical |

2. **Orthogonal `2x2` DPxTP Process Groups**:
   - Four worker processes split cleanly into orthogonal `dp-pg` (data-parallel replicas) and `tp-pg` (tensor-parallel shards) groups with independent `(pg-id, seq-num)` schedules, matching the single-rank training trajectory within `1e-4` absolute, widened to a relative `2^-21` (4 to 8 f32 ulps) for outputs above about 210, because sharded and single-rank f32 reductions may round an ulp apart.
   - Transport selection (`"tcp"` vs. `"nccl"`) is orthogonal to parallelism strategy: switching a multi-GPU host from daemon TCP to `libnccl.so.2` requires changing only the transport flag (`--transport nccl`).

---

## Mixed Precision (`bf16`/`f16`), `cublasGemmEx` and FlashAttention-2 (M7a + M7b)

Alien-ML extends its pure `--caps none` graph and kernel stack with end-to-end mixed-precision training, Tensor Core GEMM, FlashAttention-2, staged kernel macros, and static PyTree linear donation verification:

- **Pure Mixed Precision (`lib/exp/ml/mixed_precision.aln`)**: `make-bf16-policy` and `make-f16-policy` wrap linear and attention projections (`autocast-linear`, `autocast-causal-sdpa`, `autocast-causal-mha`, `autocast-swiglu`, `autocast-transformer-block`, `autocast-minigpt-forward`, `autocast-minigpt-loss`) in `bf16` or `f16` while keeping `RMSNorm`, `Softmax`, residual accumulations, `CrossEntropy`, and optimizer master weights in `f32`. Dynamic loss scaling (`grad-scaler-init`, `grad-scaler-scale-loss`, `grad-scaler-unscale-grads`, `grad-scaler-has-nonfinite-p`, `grad-scaler-update`) and `mp-adamw-step` handle underflow/overflow purely without mutating global state. On CUDA, mixed-precision GEMMs dispatch through `cublasGemmEx` (`CUDA_R_16BF` / `CUDA_R_16F` inputs with `CUBLAS_COMPUTE_32F` accumulation).
- **FlashAttention-2 and Tensor Core `mma.sync` / `cp.async` (`lib/exp/ml/flash_attn.aln`)**:
  - `flash-attn-fwd-kernel` emits a tiled online-softmax FlashAttention-2 forward kernel (`O` and log-sum-exp `L` in `O(N)` memory, supporting causal and non-causal masks).
  - `flash-attn-bwd-kernel` emits the matching tiled recomputation backward kernel (`dQ`, `dK`, `dV` in `O(N)` memory).
  - `mma-bf16-gemm-kernel` emits a `16x8x16` BF16 Tensor Core GEMM (`D = A * B + C`) using `cp.async` global-to-shared staging and `mma.sync.aligned.m16n8k16.row.col.f32.bf16.bf16.f32`.
- **Staged Kernel Macros & AIR-to-PTX Bridge (`lib/exp/ml/defkernel.aln`, `lib/exp/ml/air_ptx.aln`)**:
  - `defkernel`, `defkernel-checked`, and `defkernel-ptx` eliminate quoted AST boilerplate by validating kernel headers at macro-expansion time and compiling directly through `gpu_fe`, `gpu_verify`, and `ptx_emit`.
  - `air-routine->gir` and `air-routine->ptx` lower Typed Alien-S / AIR-L `(routine ...)` forms with `(par-for (i start end) ...)` grid-stride loops directly into verified `GirKernel` IR and PTX 7.0/7.8 (`sm_80`/`sm_90`).
- **Static Nested-PyTree Donation Verification (`lib/exp/ml/pytree_uniq.aln`)**:
  - Deterministic `pytree-flatten` / `pytree-unflatten` plus `plan-pytree-donation` and the staged `(with-donated-pytree ...)` macro statically and dynamically reject `ERR_DOUBLE_DONATE`, `ERR_ALIAS_LIVE_INPUT`, and `ERR_USE_AFTER_DONATE` before any buffer is overwritten.

Here are verbatim C++20 functions from [`lib/exp/ml/flash_attn.aln`](../lib/exp/ml/flash_attn.aln) rendered via `./build/alien-render --lang cpp --file lib/exp/ml/flash_attn.aln` (the entire 1,335-line rendered file passes `g++ -std=c++20 -fsyntax-only` cleanly):

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file lib/exp/ml/flash_attn.aln
// (C++20 runtime header preamble & full kernel bodies omitted; functions below are verbatim)

/// Computes ceiling division ceil(a / b) for positive integers a, b.
// local
[[nodiscard]] int64_t ceil_div(int64_t a, int64_t b) {
  if ((a <= 0)) {
    return 1;
  } else {
    return ((a + (b - 1)) / b);
  }
}

/// Computes the 3D launch grid (grid-x grid-y grid-z) for flash-attn-fwd-kernel.
[[nodiscard]] std::vector<int64_t> flash_attn_fwd_grid(int64_t bh, int64_t seq_len, int64_t br) {
  return std::vector<int64_t>{ceil_div(seq_len, br), ((bh <= 0) ? 1 : bh), 1};
}

/// Computes the 3D launch grid (grid-x grid-y grid-z) for flash-attn-bwd-kernel.
[[nodiscard]] std::vector<int64_t> flash_attn_bwd_grid(int64_t bh, int64_t seq_len, int64_t bc) {
  return std::vector<int64_t>{ceil_div(seq_len, bc), ((bh <= 0) ? 1 : bh), 1};
}
```

---

## HuggingFace GPT-2, Llama-3/Qwen, BPE, KV-Cache and LoRA (M7c + M8-Llama)

Alien-ML provides zero-Python HuggingFace model loading, tokenization, incremental KV-cached decoding, and LoRA fine-tuning, all using strict `.safetensors` serialization:

- **Byte-Level BPE (`lib/exp/ml/bpe.aln`)**: 100% pure (`--caps none`) GPT-2-style byte-level BPE with 256 raw byte tokens, reserved special-token IDs (callers insert them: `bpe-encode` encodes a special spelling as ordinary bytes), an incremental `O(N log N)` heap trainer that never merges across `<|endoftext|>` (`bpe-train`), an `O(N log N)` rank-bucket encoder that matches the reference merge loop exactly (`bpe-encode`), and lossless UTF-8 decoding (`bpe-decode`).
- **HuggingFace GPT-2 (`lib/exp/ml/hf_gpt2.aln`, `examples/ml/gpt2_lora_demo.aln`)**: Canonical HF `.safetensors` load/save with automatic `Conv1D [in, out]` vs `Linear [out, in]` weight handling, full-sequence causal forward/loss (`gpt2-forward`, `gpt2-loss`), and incremental KV-cached generation (`gpt2-prefill`, `gpt2-decode-step`, `gpt2-generate`).
- **HuggingFace Llama-3 / Qwen (`lib/exp/ml/hf_llama.aln`, `tests/ml/m8_llama_test.aln`)**: Pre-norm `RMSNorm`, Rotary Position Embeddings (RoPE) with `pos_offset`, Grouped-Query Attention (`llama-repeat-kv` + causal mask), SwiGLU MLP (`llama-swiglu`), pre-allocated incremental KV-cache (`llama-kvcache-init`, `llama-prefill`, `llama-decode-step`, `llama-generate`) verified to **`0.0` parity** against full-sequence recompute, and `llama-default-lora-config`.
- **Pure LoRA Adapters (`lib/exp/ml/lora.aln`)**: Zero-perturbation initialization (scaled Gaussian `A`, exact zero `B`), lazy effective-parameter construction (`lora-apply-params`) so `autograd` differentiates only with respect to adapters while base weights stay frozen, and zero-overhead merging (`lora-merge-into-base`) verified to **`0.0` merge diff** against unmerged adapter forward passes.
- **Pure Alien Benchmark Runner (`bench/ml/run_bench.aln`)**: Executable Alien (`#!/usr/bin/env alien-run`) orchestrator for the ML benchmark suite (`gemm_f32_256`, `minigpt_step_small`, `fused_rmsnorm_gelu_block`, `gpt2_kv_decode`, `cold_compile_plan`), replacing legacy shell orchestration.

Here is the LoRA training step from [`examples/ml/gpt2_lora_demo.aln`](../examples/ml/gpt2_lora_demo.aln) rendered verbatim as Python via `./build/alien-render --lang py --file examples/ml/gpt2_lora_demo.aln`:

```python
# Rendered directly via: ./build/alien-render --lang py --file examples/ml/gpt2_lora_demo.aln
# (top boilerplate & helper defs omitted; lora_train_step_bang below is verbatim)

def lora_train_step_bang(sess, cfg, lora_cfg, rt_base, ad_ks, adapters, opt_state, x_ids, y_ids):
    vg = ag.value_and_grad(
        (lambda ad: (
            lambda eff:
                gpt2.gpt2_loss(cfg, eff, x_ids, y_ids, -100)
        )(lora.lora_apply_params(rt_base, ad, lora_cfg))),
        adapters
    )
    loss_expr = head(vg)
    grads = tail(vg)
    upd = opt.adamw_step(adapters, grads, opt_state, 0.05, 0.9, 0.999, 1.0e-8, 0.0)
    new_ad = head(upd)
    new_opt = tail(upd)
    n = al_len(ad_ks)
    out_exprs = cons(
        loss_expr,
        append(
            map_vals_by_keys(new_ad, ad_ks),
            append(
                map_vals_by_keys(opt.adamstate_m(new_opt), ad_ks),
                map_vals_by_keys(opt.adamstate_v(new_opt), ad_ks)
            )
        )
    )
    donate_ts = append(
        map_vals_by_keys(adapters, ad_ks),
        append(
            map_vals_by_keys(opt.adamstate_m(opt_state), ad_ks),
            map_vals_by_keys(opt.adamstate_v(opt_state), ad_ks)
        )
    )
    realized = assert_ok("ml-run! lora step", xrt.ml_run_bang(sess, out_exprs, donate_ts))
    loss_t = head(realized)
    rest1 = tail(realized)
    ad_ts = list_take(n, rest1)
    rest2 = list_drop(n, rest1)
    m_ts = list_take(n, rest2)
    v_ts = list_drop(n, rest2)
    loss_val = head(assert_ok("dl loss", xrt.ml_to_host_list_bang(sess, loss_t)))
    _fl = assert_ok("free loss", rt.rt_free(sess, ten.tensor_rt_handle(loss_t)))
    ad1 = map_from_keys_vals(ad_ks, ad_ts)
    opt1 = opt.make_adamstate(
        opt.adamstate_step(new_opt),
        map_from_keys_vals(ad_ks, m_ts),
        map_from_keys_vals(ad_ks, v_ts)
    )
    return [loss_val, ad1, opt1]
```

### GGUF `Q8_0` / `Q4_0` Llama Inference (Head-to-Head with llama.cpp)

Alien-ML loads llama.cpp's GGUF files directly and keeps their exact block-quantized weights:

- **Formats and numerics (`ext/ml/rt_qdecode.h`)**: `ggml_q8_0` and `ggml_q4_0` weights are GGUF blocks of 32 along K with an fp16 scale (`w = d * q`, Q4 nibbles offset by 8). `QGEMM ggml_q8_0|ggml_q4_0` quantizes each activation row to Q8_0 blocks exactly like llama.cpp's x86 path, computes exact int32 block dot products (AVX-512 VNNI `vpdpbusd`, an AVX2 tier, or scalar), and sums `isum * (d_w * d_a)` per block in order. The AVX-512 VNNI tier (AVX-512F + VNNI, no BW/DQ needed), the AVX2 tier and the scalar tier, every thread count and every M are bit-identical ([`tests/ml/m14_qdecode_ggml_test.aln`](../tests/ml/m14_qdecode_ggml_test.aln) checks them against a pure-Alien reference; [`tests/ml/m14_qdecode_isa_subset_test.aln`](../tests/ml/m14_qdecode_isa_subset_test.aln) runs five ISA-subset daemon builds plus GCC and Clang builds with `-ffp-contract=fast`, which the header's pragmas keep bit-identical). Blocks whose fp16 scale rounds to zero quantize to exactly zero on every tier, scales that would be fp16 infinities and NaN / Inf inputs are rejected without raising FP exceptions, and [`tests/ml/m14_qdecode_hardening_test.aln`](../tests/ml/m14_qdecode_hardening_test.aln) checks those cases, extents near `INT64_MAX`, and the session-owned QGEMM scratch under ASan, UBSan, LeakSanitizer and FP traps, plus hostile GGUF headers (50,000 seeded mutations).
- **Loader (`lib/exp/ml/gguf.aln`)**: `gguf-open-rt` parses the header through the daemon's `FILE_READ`, and `gguf-load-llama!` streams tensors straight from the file into daemon slots: `Q8_0` / `Q4_0` stay quantized (including a tied embedding, gathered with `QGATHER`), `F32` / `F16` / `BF16` become f32, llama.cpp's Q/K RoPE row permutation is undone at pack time, and Llama 3 `rope_freqs.weight` scales the RoPE frequencies.
- **Generation (`lib/exp/ml/static_gen.aln`)**: `static-gen-init!` captures a static decode plan, `static-gen-prefill!` runs the prompt as one ragged batch, and `static-gen-generate!` decodes inside the daemon with `PLAN_DECODE_GREEDY` (no client round trip between tokens).

```lisp
(import exp.ml.gguf :as gg)
(import exp.ml.static_gen :as sg)
;; sess is a CPU rt/RtSession; ids are the prompt's token ids (BOS first).
(let* ((g (cdr (gg/gguf-open-rt sess "llama32-1b-q4_0.gguf")))
       (mw (cdr (gg/gguf-load-llama! sess g)))
       (gen (cdr (sg/static-gen-init! sess mw 512 16)))
       (r (sg/static-gen-generate! gen ids 64)))   ; (ok . (tokens prefill-ns decode-ns))
  (car (cdr r)))
```

[`bench/ml/bench_qdecode_llamacpp.aln`](../bench/ml/bench_qdecode_llamacpp.aln) measures both engines on the same GGUF files and the same CPU list, alternating them rep by rep, and checks greedy token agreement (free-running and teacher-forced, where any disagreement must be a near-tie of both engines' logits). Llama-3.2-1B-Instruct, `llama-quantize --pure` files (every 2-D tensor in the named format), prefill = 128-token batch, decode = 128 greedy tokens, medians of 5 interleaved reps on the 16 most idle CPUs of a shared 192-vCPU AMD EPYC Genoa host (1-minute load 39 to 59 during the run). RSS is the Alien daemon's peak resident set and llama-bench's maximum RSS; Q4_0 needs about half of llama.cpp's memory because Alien reads tensors into packed buffers instead of mapping the whole file. Greedy decoding of "The capital of France is" agrees on 32 of 32 tokens for Q4_0; for Q8_0 the engines agree teacher-forced on 30 of 32 steps, and both disagreements are near-ties (llama.cpp's top-2 logit gap 0.071 and 0.014, Alien's margin 0.011 and 0.030), the size of the shift that changing only Alien's KV page size causes:

| Weights | Threads | Alien decode tok/s | llama.cpp decode tok/s | Decode | Alien prefill tok/s | llama.cpp prefill tok/s | Prefill | Alien RSS MiB | llama.cpp RSS MiB |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Q8_0 | 1 | 26.2 | 17.5 | 1.50x | 210 | 49.2 | 4.27x | 1,335 | 1,353 |
| Q8_0 | 8 | 104.7 | 89.4 | 1.17x | 1,119 | 354 | 3.16x | 1,330 | 1,349 |
| Q8_0 | 16 | 130.0 | 114.9 | 1.13x | 2,012 | 653 | 3.08x | 1,330 | 1,346 |
| Q4_0 | 1 | 42.8 | 30.1 | 1.42x | 219 | 104 | 2.11x | 740 | 1,419 |
| Q4_0 | 8 | 157.7 | 134.1 | 1.18x | 1,236 | 639 | 1.93x | 736 | 1,419 |
| Q4_0 | 16 | 192.9 | 178.8 | 1.08x | 2,170 | 1,117 | 1.94x | 736 | 1,419 |

Per-rep rates, loads, CPU lists and token ids of this run: [`bench/ml/results_qdecode_llamacpp.json`](../bench/ml/results_qdecode_llamacpp.json). Reproduce (weights and llama.cpp are downloaded and built outside the repository):

```bash
./bench/ml/bench_qdecode_llamacpp.aln --model /m/llama32-1b-q8_0.gguf,/m/llama32-1b-q4_0.gguf \
  --llama-cpp /path/to/llama.cpp --threads 1,8,16 --prompt-len 128 --gen 128 --reps 5 --json /tmp/qd.json
```

---

## Certifying Triton-Like Tile GPU DSL (`exp.ml.triton` / `deftile`)

For developers who want Triton's tile-level productivity without LLVM, Python tracing, or silent miscompilations, [`lib/exp/ml/triton.aln`](../lib/exp/ml/triton.aln) provides a pure (`--caps none`) certifying tile-level GPU DSL (`deftile` / `TileSpec`) paired with [`lib/exp/ml/triton_autotune.aln`](../lib/exp/ml/triton_autotune.aln):

### Five Pure Automatic GPU Optimization Passes

`compile-tile-kernel` lowers high-level tile programs (`tl-program-id`, `tl-arange`, masked `tl-load`/`tl-store`, `tl-dot`, `tl-sum`, `tl-max`) into verified `GirKernel` IR and PTX 7.0/7.8 through five pure passes and emits a structured `TileOptReport`:

| Pass | Transformation | Concrete Effect |
| :--- | :--- | :--- |
| **Pass 1** | Coalesced lane mapping & masked load/store lowering | Eliminates uncoalesced global accesses and enforces `:mask` / `:other` bounds semantics |
| **Pass 2** | Shared-memory bank-conflict elimination (`smem-optimal-pad`) | Automatically pads/swizzles `.shared` row strides, collapsing **`16x` / `32x` bank conflicts down to `1x`** |
| **Pass 3** | 2-stage `cp.async` double-buffered loads | Stages each next tile into the alternate buffer with `LDGSTS`; copies finish before compute resumes, because `gpu_verify` forbids shared-memory access while a `cp.async` is pending |
| **Pass 4** | Tensor Core `mma.sync.aligned.m16n8k16` & warp `shfl.sync` lowering | Emits real `HMMA` Tensor Core instructions and warp-shuffle reductions |
| **Pass 5** | Register epilogue fusion | Fuses bias, GELU, SiLU, ReLU, and residual adds directly in registers (zero extra HBM round-trips) |

The specialized families (matmul epilogue, RMSNorm, softmax, FlashAttention-2, Q8 and Q4 GEMV, and paged decode) lower only bodies that match their canonical templates, with local names free to differ. Any other body in those families, such as a Q8 GEMV with an extra epilogue, is rejected with an error instead of being compiled as the template. Generic 1D bodies support i64 index arithmetic and explicit masks.

Here are the bank-conflict padding logic and the built-in `tile_fused_rmsnorm_silu` kernel from [`lib/exp/ml/triton.aln`](../lib/exp/ml/triton.aln), rendered verbatim as C++20 via `./build/alien-render --lang cpp --file lib/exp/ml/triton.aln`:

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file lib/exp/ml/triton.aln
// (C++20 runtime header preamble & helper defs omitted; functions below are verbatim)

/// Returns the static 32-bank conflict degree gcd(stride * words_per_elem, 32).
[[nodiscard]] int64_t smem_bank_conflict_degree(int64_t stride, AlSym elem_ty) {
  const auto bytes = max_i64(4, ir::ty_bytes(elem_ty));
  const auto words = max_i64(1, (bytes / 4));
  const auto word_stride = (max_i64(1, stride) * words);
  return gcd_i64(word_stride, 32);
}

/// Computes the swizzle/+1 padding applied to a shared-memory row stride.
[[nodiscard]] int64_t smem_optimal_pad(int64_t stride, AlSym elem_ty, int64_t requested_pad) {
  const auto min_gcd = smem_min_bank_degree(elem_ty);
  if ((requested_pad <= 0)) {
    return 0;
  } else if ((smem_bank_conflict_degree(stride, elem_ty) <= min_gcd)) {
    return 0;
  } else {
    return find_conflict_free_pad(stride, elem_ty, requested_pad, 32, min_gcd);
  }
}

/// Built-in TileSpec for fused row-wise RMSNorm + SwiGLU/SiLU gate using tl-sum warp reduction.
[[nodiscard]] TileSpec tile_fused_rmsnorm_silu() {
  return make_tile_spec_from_ast(
    al_sym("tile-fused-rmsnorm-silu"),
    sexp(
      sexp(al_sym("x"), sexp(al_sym("slice"), al_sym("f32"), al_sym("global"))),
      sexp(al_sym("w"), sexp(al_sym("slice"), al_sym("f32"), al_sym("global"))),
      sexp(al_sym("gate"), sexp(al_sym("slice"), al_sym("f32"), al_sym("global"))),
      sexp(
        al_sym("out"),
        sexp(al_sym("slice"), al_sym("f32"), al_sym("global"), al_sym("mut"))
      ),
      sexp(al_sym("rows"), al_sym("i32")),
      sexp(al_sym("cols"), al_sym("i32")),
      sexp(al_sym("eps"), al_sym("f32"))
    ),
    sexp(al_sym("block_n")),
    sexp(
      sexp(
        al_sym("tl-let"),
        sexp(
          sexp(al_sym("row"), sexp(al_sym("tl-program-id"), 0)),
          sexp(al_sym("offs"), sexp(al_sym("tl-arange"), 0, al_sym("block_n"))),
          sexp(
            al_sym("x-tile"),
            sexp(
              al_sym("tl-load"),
              al_sym("x"),
              sexp(al_sym("row"), al_sym("offs")),
              al_sym(":mask"),
              sexp(al_sym("<"), al_sym("offs"), al_sym("cols")),
              al_sym(":other"),
              0.0
            )
          ),
          sexp(
            al_sym("w-tile"),
            sexp(
              al_sym("tl-load"),
              al_sym("w"),
              sexp(al_sym("offs")),
              al_sym(":mask"),
              sexp(al_sym("<"), al_sym("offs"), al_sym("cols")),
              al_sym(":other"),
              0.0
            )
          ),
          sexp(
            al_sym("g-tile"),
            sexp(
              al_sym("tl-load"),
              al_sym("gate"),
              sexp(al_sym("row"), al_sym("offs")),
              al_sym(":mask"),
              sexp(al_sym("<"), al_sym("offs"), al_sym("cols")),
              al_sym(":other"),
              0.0
            )
          ),
          sexp(al_sym("sq"), sexp(al_sym("tl-mul"), al_sym("x-tile"), al_sym("x-tile"))),
          sexp(al_sym("sum-sq"), sexp(al_sym("tl-sum"), al_sym("sq"), al_sym(":axis"), 0)),
          sexp(al_sym("mean-sq"), sexp(al_sym("tl-div"), al_sym("sum-sq"), al_sym("cols"))),
          sexp(
            al_sym("inv-rms"),
            sexp(al_sym("tl-rsqrt"), sexp(al_sym("tl-add"), al_sym("mean-sq"), al_sym("eps")))
          ),
          sexp(
            al_sym("normed"),
            sexp(
              al_sym("tl-mul"),
              sexp(al_sym("tl-mul"), al_sym("x-tile"), al_sym("inv-rms")),
              al_sym("w-tile")
            )
          ),
          sexp(
            al_sym("gated"),
            sexp(al_sym("tl-mul"), sexp(al_sym("tl-silu"), al_sym("normed")), al_sym("g-tile"))
          )
        ),
        sexp(
          al_sym("tl-store"),
          al_sym("out"),
          sexp(al_sym("row"), al_sym("offs")),
          al_sym("gated"),
          al_sym(":mask"),
          sexp(al_sym("<"), al_sym("offs"), al_sym("cols"))
        )
      )
    )
  );
}
```

### Built-In 3-Way Translation Validation & Real `ptxas`/`nvdisasm` Auto-Tuning

- **3-Way Translation Validation (`verify-tile-opt-equiv`)**: Every optimized `TileSpec` is checked against its unoptimized baseline across **`simt_sim == ptx_interp == cpu_emit`** (verified in [`tests/ml/m8_triton_dsl_test.aln`](../tests/ml/m8_triton_dsl_test.aln) on `tile-fused-matmul-epilogue` with aligned, non-aligned `13x11x20`, and BF16 Tensor Core MMA configs, `tile-fused-rmsnorm-silu`, `tile-softmax-online`, and causal/non-causal `tile-flash-attn-fwd`).
- **Real CUDA 13.3 `ptxas -v` / `nvdisasm` Occupancy Auto-Tuner (`lib/exp/ml/triton_autotune.aln`)**: Compiles candidate `TileOptConfig` grids to real `sm_80` (A100) and `sm_90` (H100) cubins, parses `ptxas --verbose` register/smem/spill counts and `nvdisasm` SASS instruction histograms, filters out register spills and bank conflicts, and ranks candidates by analytical SM occupancy and arithmetic intensity. On `sm_80` and `sm_90`, the winning Tensor Core matmul candidate achieves **100% occupancy, 0 register spills, `HMMA=1`, and `LDGSTS=4`**.

---

## M8 Full-Stack Verifiability and Turnkey Proof Certificates

Milestone M8 elevates Alien-ML from unit-tested to **machine-checked end-to-end**, combining Lean 4 kernel proofs, static 32-bank SMEM analysis, 4-way differential fuzzing, fusion translation validation, exhaustive finite-difference gradchecks, and sanitizer/DST runtime hardening.

### 352 Lean 4 `0 sorry` Theorems (209 Extracted Across 10 Pure Modules + 143 Hand-Modeled)

| Formal Module / Suite | Lean 4 Theorems (`0 sorry`) | Invariants Proven |
| :--- | :---: | :--- |
| [`lib/exp/ml/shape.aln`](../lib/exp/ml/shape.aln) | `21` | Broadcast compatibility, checked element counts, strided offset bounds, FlashAttention tile counts, KV-cache position bounds |
| [`lib/exp/ml/verify_num.aln`](../lib/exp/ml/verify_num.aln) | `40` | IEEE-754 `f32`/`f16`/`bf16` pack/unpack round-trips, Philox counter advance, dynamic `GradScaler` clamp/grow/backoff bounds |
| [`lib/exp/ml/verify_pytree.aln`](../lib/exp/ml/verify_pytree.aln) | `20` | Linear donation ownership, duplicate-donate rejection, live-input aliasing rejection, post-consume use rejection |
| [`lib/exp/ml/verify_gpu.aln`](../lib/exp/ml/verify_gpu.aln) | `17` | Uniform barrier depth (`div-depth == 0`), `cp.async` commit/wait-group accounting, shared-memory bounds, exact 32-bank conflict degree |
| [`lib/exp/ml/verify_fusion_laws.aln`](../lib/exp/ml/verify_fusion_laws.aln) | `25` | Algebraic fusion rewrite soundness laws certified both in Lean 4 and by `./build/alien-verify --equiv-orig` |
| [`lib/exp/ml/verify_paged_kv.aln`](../lib/exp/ml/verify_paged_kv.aln) | `18` | Paged KV block/slot bounds, GQA head mapping, CoW exclusivity, block conservation, and fork/truncation refcount deltas |
| [`lib/exp/ml/verify_infer.aln`](../lib/exp/ml/verify_infer.aln) | `17` | Q8/Q4 group packing bounds, VNNI chunk overflow safety, speculative decoding cursor conservation, and sampling invariants |
| [`lib/exp/ml/verify_mem_plan.aln`](../lib/exp/ml/verify_mem_plan.aln) | `16` | CUDA memory planning, liveness disjointness, in-place buffer reuse, dying-input handoff, and dtype slot sizing |
| [`lib/exp/ml/verify_checkpoint.aln`](../lib/exp/ml/verify_checkpoint.aln) | `16` | GPU activation checkpointing, segment ownership, microbatch accumulation, and peak memory bounds |
| [`lib/exp/ml/verify_tbe_hstu.aln`](../lib/exp/ml/verify_tbe_hstu.aln) | `19` | TBE sharding adjacency/coverage, INT8/INT4 quantization bounds, and jagged Flash-HSTU tile/sequence invariants |
| **Extracted Subtotal (10 pure `--caps none` modules)** | **`209` (`0 sorry`)** | Checked via `./tests/ml/run_ml_tests.aln verify` (`--verify-native` + Lean 4 `--verify`) |
| [`bench/verify/ml/ArenaPlanProofs.lean`](../bench/verify/ml/ArenaPlanProofs.lean) | `42` | Hand-modeled Lean 4 proofs for static arena planning, interval non-overlap, and slot reuse safety |
| [`bench/verify/ml/QuantBoundProofs.lean`](../bench/verify/ml/QuantBoundProofs.lean) | `55` | Hand-modeled Lean 4 proofs for quantized packing/unpacking bounds and scale invariants |
| [`bench/verify/ml/SpecDecodeProofs.lean`](../bench/verify/ml/SpecDecodeProofs.lean) | `46` | Hand-modeled Lean 4 proofs for lossless speculative decoding acceptance, rollback, and cursor invariants |
| **Hand-Modeled Subtotal (3 `bench/verify/ml/*.lean` suites)** | **`143` (`0 sorry`)** | Standalone Init-only Lean 4 suites (`0 sorry`, `0 sorryAx`) |
| **Grand Total** | **`352` (`0 sorry`)** | **`209` mechanically extracted + `143` hand-modeled Lean 4 proofs** |

### 32-Bank Static Shared-Memory Analyzer (`gpu_bank_check.aln` & `verify_gpu.aln`)

[`lib/exp/ml/gpu_bank_check.aln`](../lib/exp/ml/gpu_bank_check.aln) evaluates `GirKernel` shared-memory index expressions over both sound integer intervals (for static OOB detection) and 32-lane warp traces (for exact 32-bank conflict degree), while verifying `cp.async` drain and uniform barrier invariants backed by the Lean 4 theorems in [`lib/exp/ml/verify_gpu.aln`](../lib/exp/ml/verify_gpu.aln).

Interval arithmetic is exact (BigInt-safe, with no 61-bit `fx` operations) and checked against each IR type. If a value could wrap past its `i32`, `u32`, `i64`, or `u64` range, or comes from a float-to-int cast, it is treated as unknown, and an access that uses it is reported as possibly out of bounds instead of proved. A one-sided `min`/`max` clamp keeps its known side. `bit-or` and `bit-xor` of non-negative operands are bounded by the smallest all-ones mask that covers both, computed exactly so 64-bit operands are never capped at 32 bits. An `if` guard such as `(< i n)` can only narrow the interval of `i`. A loop induction variable keeps its entry lower bound only when its single update is a positive, non-wrapping step at the end of the loop body. Assignments in either arm of an `if` are joined after the branch.

Warp-lane values, which drive the bank-conflict degree, are exact in the same way. `div` and `rem` truncate toward zero like PTX, negative indices keep their own words and banks, and the lowest and highest lane index must also be in bounds. At the top of a loop body and after the loop, every local assigned in the loop has unknown lane values and an unknown interval (only a qualifying induction variable keeps bounds inside the body). `cp.async` counts are tracked per path. The `else` arm starts from the counts before the `if`, the two arms join by maximum, and a loop's counts cover zero, one, or more trips. [`tests/ml/m8_formal_proofs_test.aln`](../tests/ml/m8_formal_proofs_test.aln) runs wrapping, 64-bit literal, bit-mask, and branch-join counterexamples through both the analyzer and `simt_sim`, and also checks the `cp.async` joins and loop lane facts.

Here are the core barrier, `cp.async`, and 32-bank conflict contracts from [`lib/exp/ml/verify_gpu.aln`](../lib/exp/ml/verify_gpu.aln) rendered verbatim as C++20 via `./build/alien-render --lang cpp --file lib/exp/ml/verify_gpu.aln`:

```cpp
// Rendered directly via: ./build/alien-render --lang cpp --file lib/exp/ml/verify_gpu.aln
// (C++20 runtime header preamble omitted; functions below are verbatim)

/// Verify that sync-threads occurs at uniform control-flow depth (div-depth == 0).
[[nodiscard]] int64_t bar_uniform_depth_safe(int64_t div_depth) {
  al_assert((div_depth >= 0), "requires");
  const auto result = [&]() -> int64_t {
    if ((div_depth == 0)) {
      return 1;
    } else {
      return 0;
    }
  }();
  al_assert(((result >= 0) &&
  (result <= 1) &&
  ((result == 0) || (div_depth == 0)) &&
  ((result == 1) || (div_depth > 0))), "ensures");
  return result;
}

/// Model cp.async.wait_group wait-n, bounding remaining committed groups to min(committed, wait-n).
[[nodiscard]] int64_t cp_async_wait(int64_t committed, int64_t wait_n) {
  al_assert(((committed >= 0) && (wait_n >= 0)), "requires");
  const auto result = [&]() -> int64_t {
    if ((committed < wait_n)) {
      return committed;
    } else {
      return wait_n;
    }
  }();
  al_assert(((result >= 0) &&
  (result <= committed) &&
  (result <= wait_n)), "ensures");
  return result;
}

/// Map any non-negative shared-memory byte address to its 32-bank index ((byte-addr / 4) mod 32) in [0, 31].
[[nodiscard]] int64_t warp_bank_index(int64_t byte_addr) {
  al_assert((byte_addr >= 0), "requires");
  const auto result = ((byte_addr / 4) % 32);
  al_assert(((result >= 0) && (result <= 31)), "ensures");
  return result;
}

/// Compute exact 32-bank conflict degree in [1, 32] for a constant 32-bit word stride across a 32-lane warp.
[[nodiscard]] int64_t bank_stride_degree(int64_t stride) {
  al_assert((stride >= 0), "requires");
  const auto result = [&]() -> int64_t {
    if (((stride % 32) == 0)) {
      return 32;
    } else if (((stride % 16) == 0)) {
      return 16;
    } else if (((stride % 8) == 0)) {
      return 8;
    } else if (((stride % 4) == 0)) {
      return 4;
    } else if (((stride % 2) == 0)) {
      return 2;
    } else {
      return 1;
    }
  }();
  al_assert(((result >= 1) && (result <= 32)), "ensures");
  return result;
}
```

### Differential Fuzzing, Fusion TV, Autograd Gradcheck & Runtime Hardening

| Verification Suite | Test File | Coverage |
| :--- | :--- | :--- |
| **Formal Proofs & Exhaustive Bit-Exact Formats** | [`tests/ml/m8_formal_proofs_test.aln`](../tests/ml/m8_formal_proofs_test.aln), [`tests/ml/m9_formal_infer_test.aln`](../tests/ml/m9_formal_infer_test.aln), [`tests/ml/m10_formal_gpu_proofs_test.aln`](../tests/ml/m10_formal_gpu_proofs_test.aln) | All 10 extracted Lean 4 modules (`209` theorems) + 3 hand-modeled Lean 4 suites (`143` theorems in `bench/verify/ml/*.lean`) = **`352` theorems, `0 sorry`**, `gpu_bank_check` on real kernels, PagedKV/Radix & quant/sampling/mem-plan/checkpoint/TBE/HSTU proofs, plus **exhaustive `65,536` `f16` + `65,536` `bf16`** bit-for-bit parity against C11 `ext/ml/rt_common.h` |
| **4-Way GPU-IR Differential Fuzzer** | [`tests/ml/m8_diff_verify_test.aln`](../tests/ml/m8_diff_verify_test.aln) | **26 diverse `GirKernel`s** verified 4 ways: `simt_sim == ptx_interp == cpu_emit == ptxas` |
| **Certified Fusion Translation Validation** | [`tests/ml/m8_diff_verify_test.aln`](../tests/ml/m8_diff_verify_test.aln) | **20 fusion DAGs** checked fused vs eager + `./build/alien-verify --equiv-orig` kernel-certified rewrite pairs |
| **Exhaustive Autograd Gradcheck** | [`tests/ml/m8_diff_verify_test.aln`](../tests/ml/m8_diff_verify_test.aln) | **33-op** central finite-difference gradcheck spanning `ops`, `nn`, `flash_attn` backward, `lora`, and `mixed_precision` |
| **Runtime & Distributed Hardening** | [`tests/ml/m8_rt_hardening_test.aln`](../tests/ml/m8_rt_hardening_test.aln) | **TSan** + **ASan/UBSan**, **65 hostile wire-protocol** rejection tests, **36 malformed `.safetensors`** rejection tests, and distributed deterministic simulation testing (**DST**) |
| **M9 Inference & Closed-Loop RLVR E2E** | [`tests/ml/m9_quant_paged_test.aln`](../tests/ml/m9_quant_paged_test.aln), [`tests/ml/m9_sampling_spec_test.aln`](../tests/ml/m9_sampling_spec_test.aln), [`tests/ml/m9_serve_e2e_test.aln`](../tests/ml/m9_serve_e2e_test.aln), [`tests/ml/m9_rlvr_e2e_test.aln`](../tests/ml/m9_rlvr_e2e_test.aln) | Quantized Q8/Q4 GEMM + PagedAttention, Philox Top-K/Top-P + speculative decode parity, ACR HTTP/SSE OpenAI serving, continuous batching, and closed-loop online GRPO/RLVR with strict `active_handles == 0` |

Generate a signed, machine-readable JSON verification certificate in one command:

```bash
./tests/ml/run_ml_tests.aln verify --cert /tmp/ml_verify_cert.json
```

---

## Performance Engineering and Measured Benchmarks (Perf Swarm R1 + RecSys/M7R2)

Across Perf Swarm Round 1 (`9e480be`), M7R2 (`aaebe95`), and the M9 RecSys stack (`568e3b3`), Alien-ML's C11 CPU runtime (`ext/ml/rt_ops.h`, `ext/ml/alien_ml_rt.c`) and compiler passes (`lib/exp/ml/{cpu_emit,bpe,flash_attn,fuse,runtime}.aln`) received AVX-512F and AVX2/F16C microkernels, inline batched RPC, fast strided copies, vectorized fusion codegen, and byte-preserving `CONCAT2` KV-cache updates.

### Measured CPU Benchmarks (AMD EPYC Genoa AVX-512F)

Memory columns below report two different metrics: Alien-ML `peak_bytes` is the daemon tensor-pool peak, whereas PyTorch reports full-process RSS.

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml-1-light.svg"><img src="assets/bench/ml-1-light.svg" alt="Alien-ML vs PyTorch CPU: Core Ops and Training (ms)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml-2-light.svg"><img src="assets/bench/ml-2-light.svg" alt="Alien-ML vs PyTorch CPU: Graph Plan Compile (ms)" width="390"></picture>
</p>

<!-- BENCH:ML_BENCH_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, `0` leaked handles), Alien-ML compiles graph plans **2,128x–33,579x faster** than PyTorch `2.15.0+cpu` (`0.027`–`0.098 ms` vs `57.0`–`2,938 ms`), runs the MiniGPT training step **2.64x faster** (`1.84` vs `4.85 ms`), runs fused RMSNorm+GELU **1.98x faster** (`0.016` vs `0.032 ms`), and runs `256x256` single GEMM **2.56x faster** (`982` vs `384 GF/s`).
<!-- BENCH:ML_BENCH_SUMMARY:END -->

<!-- BENCH:ML_BENCH_TABLE:START -->
#### Alien-ML vs. PyTorch (`2.15.0+cpu`) (CPU Training, Fusion & Graph Compilation)

| Workload | **Alien-ML** | PyTorch (`2.15.0+cpu`) | Comparison | Alien-ML tensor-pool peak | PyTorch process RSS |
|---|---:|---:|---:|---:|---:|
| `gemm_f32_256` (single) | **0.034 ms (982 GF/s)** | 0.087 ms (384 GF/s) | **2.56x faster single** | 6.00 MiB | 232.1 MiB |
| `gemm_f32_256` (batch-8) | **0.204 ms (1319 GF/s)** | 0.504 ms (532 GF/s) | **2.48x faster batch-8** | 6.00 MiB | 232.1 MiB |
| `fused_rmsnorm_gelu_block` (eager, unfused) | **0.077 ms** | 0.121 ms | **1.57x faster eager** | 0.44 MiB | 411.2 MiB |
| `fused_rmsnorm_gelu_block` (fused) | **0.016 ms** (29 -> 1 launches) | 0.032 ms | **1.98x faster fused** | 0.44 MiB | 411.2 MiB |
| `fused_rmsnorm_gelu_block` (graph compile) | **0.087 ms** | 2,938 ms | **33,579x faster** | 0.44 MiB | 411.2 MiB |
| `cold_compile_plan` (1st) | **0.098 ms** | 867.7 ms | **8,847x faster** | 0 B | 419.3 MiB |
| `cold_compile_plan` (median) | **0.027 ms** | 57.0 ms | **2,128x faster** | 0 B | 419.3 MiB |
| `gpt2_kv_decode` (16 tok) | **0.106 ms/tok (9,466 tok/s)** | 0.266 ms/tok (3,757 tok/s) | **2.52x faster** (1.57x vs recompute) | 0.51 MiB | 411.2 MiB |
| `minigpt_step_small` (64 tok/step) | **1.84 ms (34,865 tok/s)** | 4.85 ms (13,209 tok/s) | **2.64x faster** | 2.63 MiB | 310.7 MiB |

*Memory note: `Alien-ML tensor-pool peak` measures the daemon tensor-pool allocator peak, while `PyTorch process RSS` measures full-process `ru_maxrss`; they measure different quantities and are not a like-for-like comparison.*

#### Alien-ML Quantized Inference, Radix Prefix Cache & CoW Fork (`llama`, 2L / `d=128`)

| Inference Mode / Feature | Metric | Storage / Speedup | Notes |
|---|---|---:|---|
| FP32 | 0.15 ms TTFT / 0.04 ms TPOT (27,750 tok/s) | 1,152 KiB (1.00x) | Baseline weights |
| Q8_0 | 0.14 ms TTFT / 0.03 ms TPOT (35,391 tok/s) | 296 KiB (3.89x) | 74% smaller linear weights |
| Q8_VNNI | 0.12 ms TTFT / 0.02 ms TPOT (**42,547 tok/s**) | 296 KiB (3.89x) | AVX-512 VNNI int8 path |
| **Q4_G32** | 0.15 ms TTFT / 0.03 ms TPOT (33,332 tok/s) | **180 KiB (6.40x)** | 84% smaller linear weights |
| **Radix Prefix Cache** (32-tok prefix) | 0.64 ms cold -> **0.08 ms** warm TTFT | **7.58x faster** | 87% lower warm TTFT |
| **CoW Fork Rollouts** (4x8 tok, 23 shared) | 1.98 ms indep -> **1.18 ms** fork | **1.68x faster** | Copy-on-write KV sharing |
| Speculative Decode (Q4 draft `k=4` -> FP32) | 1.29 ms vs **0.82 ms** FP32 ref (12 tok) | 0.64x | Exact speculative-decode parity verified |

*Host: `AMD EPYC-Genoa Processor` (`8` threads, median of `20` runs, commit `a7fe4640b`); peak inference tensor pool: `6.94 MiB`; active handles after all benchmarks: `0` (0 leaks).*
<!-- BENCH:ML_BENCH_TABLE:END -->

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml-inf-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml-inf-1-light.svg"><img src="assets/bench/ml-inf-1-light.svg" alt="Alien-ML Quantized Decode by Mode" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml-inf-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml-inf-2-light.svg"><img src="assets/bench/ml-inf-2-light.svg" alt="Alien-ML Quantized Weights, Prefix Cache and CoW Fork" width="390"></picture>
</p>

<!-- BENCH:ML_INFER_SUMMARY:START -->
On `AMD EPYC-Genoa Processor` (`8` threads, median of `5` trials per mode, `0` leaked handles), in quantized inference (Alien-only settings), Alien-ML shrinks linear weights by **6.4x** with `Q4_G32` (`180 KiB` vs `1,152 KiB`), accelerates warm TTFT by **7.58x** with radix prefix caching (`0.08` vs `0.64 ms`), and speeds up CoW fork rollouts by **1.68x** (`1.18` vs `1.98 ms`).
<!-- BENCH:ML_INFER_SUMMARY:END -->

### Scale CPU LLM Inference Scorecard (192-vCPU AMD EPYC-Genoa, GAP-4/4b)

Across Llama-3.2 `1B` and `3B` at `8` and `16` threads (`prompt_len=32`, `max_new=16`, `5` reps, full-vocab `128,256` `FP32` and `BF16` parity PASS; raw JSON: [`bench/ml/results_scale.json`](../bench/ml/results_scale.json)), Alien-ML wins **140 / 144 same-precision cells (`97.2%`)** against PyTorch oneDNN and `torch.compile`, with **100% clean sweeps** across all `BF16` (`40/40`), `Q8_VNNI` (`24/24`), `Q4_G32` (`16/16`), and `B=4` continuous-batching (`32/32`) cells:

- **`BF16` B=1 (vs strongest PyTorch arm: `bf16` eager / `bf16_onednn` / `compile_bf16`)**: `1B 8T` `36.24` / `20.05 ms` TTFT/TPOT vs `66.45` (`bf16_onednn`, **1.83x**) / `22.58 ms` (`bf16_onednn`, **1.13x**); `1B 16T` `26.05` / `17.45 ms` vs `41.96` (`compile_bf16`, **1.61x**) / `18.71 ms` (`bf16` eager, **1.07x**); `3B 8T` `89.84` / `38.18 ms` vs `165.22` (`compile_bf16`, **1.84x**) / `55.29 ms` (`bf16_onednn`, **1.45x**); `3B 16T` `58.62` / `35.89 ms` vs `98.67` (`compile_bf16`, **1.68x**) / `41.96 ms` (`bf16` eager, **1.17x**).
- **`Q8_VNNI` & `Q4_G32` B=1**: `3B 8T Q8_VNNI` runs `64.28` / `30.60 ms` (**2.18x** / **2.70x** vs PyTorch `int8`, **1.57x** / **1.42x** vs `int8_onednn_head`); `1B 16T Q4_G32` reaches `70.0 tok/s` (`21.32` / `14.29 ms`) and `3B 16T Q4_G32` reaches `44.6 tok/s` (`42.44` / `22.43 ms`).
- **`B=4` continuous batching**: Alien-ML sweeps `32/32` cells (`1B 16T` `BF16` `242.0` vs `123.8 tok/s` compile, **1.95x**; `INT8` `244.3` vs `182.6 tok/s`, **1.34x**; `3B 16T` `BF16` `97.6` vs `56.2 tok/s`, **1.74x**; `INT8` `125.5` vs `97.9 tok/s`, **1.28x**).
- **4 remaining losses (honest breakdown)**: (1) `3B 8T B=1 q8_0` (FP32-act) TTFT vs PyTorch `int8` (`167.48` vs `139.94 ms`, `+19.7%`, where `Q8_VNNI` wins `2.18x` at `64.28 ms`); (2) `3B 16T B=1 fp32` TPOT (`83.46` vs `81.39 ms` `fp32_onednn`, `+2.5%`); (3) `3B 16T` continuous-batch `B=1 fp32` step (`76.36` vs `72.17 ms`, `+5.8%`); and (4) `1B 16T` continuous-batch `B=1 fp32` step (`32.57` vs `28.87 ms`, `+12.8%` step latency / `-11.3%` throughput).

Additional verified speedups and workloads landed in M7R2 and M9 RecSys:
- **AVX2/F16C Mixed-Precision & Decode Kernels (`ext/ml/rt_ops.h`)**: `-88.3%` FP16 GEMM, `-74.3%` BF16 GEMM, `-76.6%` FP32 decode projection, and `-93.9%` scalar broadcast latency, while preserving exhaustive bit-exact `f16`/`bf16` parity.
- **Compiler & Tokenizer Optimizations**: `-57.4%` BPE encoding latency via merge-rank edge caching (`lib/exp/ml/bpe.aln`) and `-21.5%` FlashAttention-2 forward time via clipped tile bounds (`lib/exp/ml/flash_attn.aln`).
- **RecSys & DLRM Stack (`lib/exp/ml/recsys.aln`, `examples/ml/train_dlrm.aln`, `tests/ml/m9_recsys_dlrm_test.aln`)**: Variable-length jagged `EmbeddingBag` / `EmbeddingBagCollection` with reverse-mode AD, numerically stable `BCEWithLogitsLoss`, Normalized Entropy (NE), Low-Rank DCN, `RowWiseAdagrad`, `Adagrad`, coupled-L2 `Adam`, DLRM, Two-Tower ESR, and a verified Alien-S-GPU `EmbeddingBag` PTX kernel.

Reproduce the full CPU/GPU benchmark comparison directly via the pure Alien runner (writing [`bench/ml/results.json`](../bench/ml/results.json) with quantized inference results):

```bash
./build/alien-run bench/ml/run_bench.aln --backend auto --iters 20 --warmup 5 --out-json bench/ml/results.json --with-infer
```

---

## M9 Full-Stack Inference and Closed-Loop Online RLVR

**M9 (`exp.ml.infer`)** is now landed and verified end-to-end, extending Alien-ML into a unified, formally verified LLM serving and online post-training binary with zero Python and zero serialization between training and serving (full design spec: [`docs/EXP-ML-INFER.md`](EXP-ML-INFER.md)):

- **Zero-Serialization Shared-Slot Live Train <-> Serve**: Trainer (`autograd`/`optim`/`lora`) and inference engine ([`lib/exp/ml/infer_engine.aln`](../lib/exp/ml/infer_engine.aln), [`lib/exp/ml/infer_model.aln`](../lib/exp/ml/infer_model.aln)) share root-epoch-pinned (`EPOCH_KEEP`) tensor handles via generation-stamped `WeightSnapshot` and `AdapterSnapshot` descriptors over POSIX SHM SPSC Ring IPC (`ext/ml/rt_shm.h`), eliminating `.safetensors` disk round-trips and mid-stream weight tearing.
- **Formally Verified PagedAttention & Quantized Decode**: Pure `--caps none` 2-phase block table + leaf-only LRU radix prefix cache ([`lib/exp/ml/kv_pager.aln`](../lib/exp/ml/kv_pager.aln)), `q8_0` / `q8_vnni` (`vpdpbusd`) / `q4_g32/64/128` quantized GEMM ([`lib/exp/ml/quant.aln`](../lib/exp/ml/quant.aln)), ragged `PAGED_ATTN`, lossless speculative decoding ([`lib/exp/ml/spec_decode.aln`](../lib/exp/ml/spec_decode.aln)), and certified `deftile` PTX kernels (`tile-q4-gemv`, `tile-q8-gemv`, `tile-paged-attn-decode`).
- **Multi-Tenant Zero-Copy LoRA Hot-Swapping & Closed-Loop Online RLVR/GRPO**: Single-binary prefill-once + `infer-fork-rollouts!` copy-on-write rollouts, pure `--caps none` deterministic grading, GRPO with differentiable Schulman `k3` KL against the frozen base policy (`adapter = nil`), live in-memory `infer-publish-lora!`, and OpenAI-compatible SSE serving ([`lib/exp/ml/infer_openai.aln`](../lib/exp/ml/infer_openai.aln), [`examples/ml/serve_llm.aln`](../examples/ml/serve_llm.aln)).
- **35 Lean 4 `0 sorry` Serving Theorems**: [`lib/exp/ml/verify_paged_kv.aln`](../lib/exp/ml/verify_paged_kv.aln) (18 theorems) and [`lib/exp/ml/verify_infer.aln`](../lib/exp/ml/verify_infer.aln) (17 theorems), part of the **352 Lean 4 `0 sorry` theorem** corpus (`209` extracted across `10` pure modules + `143` hand-modeled in `bench/verify/ml/*.lean`).

### Measured M9 Inference & RLVR Benchmarks (AMD EPYC Genoa AVX-512F, POSIX SHM SPSC Ring IPC)

- **Quantized Inference, Radix Prefix Cache, CoW Fork & Speculative Decode (`bench/ml/bench_infer.aln`)**: See the auto-generated table in [Measured CPU Benchmarks](#measured-cpu-benchmarks-amd-epyc-genoa-avx-512f) for current FP32 / `Q8_0` / `Q8_VNNI` / `Q4_G32` decode latencies, weight footprint, radix prefix cache speedup, CoW fork rollouts, and speculative decode (where greedy token parity against FP32 is verified).
- **Closed-Loop Online RLVR (`examples/ml/rlvr_loop_demo.aln`)**: Baseline `0.563` -> **Post-RLVR `0.875` (`+0.313` reward gain)** over 12 online GRPO + Schulman `k3` KL steps, `fork_shared = 3`, `adapter_ver = 1..13`, **0 bytes serialized to disk**, exact live train-serve LoRA parity (`0` skew), `active_handles = 0`.

```bash
# Run closed-loop online RLVR/GRPO demo, inference benchmark, or M9 E2E suites
./build/alien-run examples/ml/rlvr_loop_demo.aln
./build/alien-run -O2 bench/ml/bench_infer.aln
./tests/ml/run_ml_tests.aln m9
```

---

## Phase 2 NVIDIA A100 GPU Stack (445 0-Spill PTX Kernels)

The Phase 2 and Wave 3.1/4 GPU stack integrates **83 self-contained built-in and generated CUDA PTX modules/variants (445 kernel entries, audited by [`tools/scripts/audit_all_ptx_sass.py`](../tools/scripts/audit_all_ptx_sass.py) and [`tests/ml/m10_ptx_hygiene_test.aln`](../tests/ml/m10_ptx_hygiene_test.aln) at `0` bytes spill and `0` bytes stack on `sm_80`/`sm_89`/`sm_90`)** alongside the CUDA/Metal/Vulkan Alien modules under `lib/exp/ml/` and GPU certification/fuzz/stress suites under `tests/ml/`:

<p align="center">
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml-a100-1-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml-a100-1-light.svg"><img src="assets/bench/ml-a100-1-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Decode B=1 (ms/tok)" width="390"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="assets/bench/ml-a100-2-dark.svg"><source media="(prefers-color-scheme: light)" srcset="assets/bench/ml-a100-2-light.svg"><img src="assets/bench/ml-a100-2-light.svg" alt="Alien-ML vs PyTorch A100-80GB: Prefill S=512 (ms)" width="390"></picture>
</p>

| Subsystem | C11 Runtime Header (`ext/ml/`) | Alien Module (`lib/exp/ml/`) | Capabilities |
| :--- | :--- | :--- | :--- |
| **cuBLASLt Tensor Core Epilogues** | `rt_cublaslt.h` | [`cuda_cublaslt.aln`](../lib/exp/ml/cuda_cublaslt.aln) | Heuristic-cached BF16/F16/F32 GEMM + bias/GELU/ReLU epilogue fusion |
| **FlashAttention-2 Fwd/Bwd/Train/Decode** | `rt_cuda_flash_attn.h` (37 kernels) | [`cuda_flash_attn.aln`](../lib/exp/ml/cuda_flash_attn.aln) | Built-in `sm_80`/`sm_90` causal/non-causal FlashAttention-2 (`FLASH_ATTN_FWD`, `FLASH_ATTN_IEEE_FWD/BWD`, and BF16 `FLASH_ATTN_TRAIN_FWD/BWD` with optional token-major `bshd` layout) with CUDA Graph slot validation |
| **Fused Transformer & Skinny-GEMM Ops** | `rt_cuda_xform_ops.h` (30 kernels), `rt_cuda_skinny_gemm.h` (5 kernels) | [`cuda_xform_ops.aln`](../lib/exp/ml/cuda_xform_ops.aln) | Fused RMSNorm/LayerNorm, Softmax/XEnt, SwiGLU, RoPE, KV-append, DecodeAttn, Embed, AdamW, two-pass argmax, skinny-M GEMM, and `ALIEN_ML_STATIC_WEIGHTS=1` FP32 K-major prefill tuning |
| **GPU PagedAttention & W4/W8 Quant** | `rt_cuda_paged_attn.h`, `rt_cuda_quant.h`, `rt_cuda_quant_w4_turbo.h` | [`cuda_paged_attn.aln`](../lib/exp/ml/cuda_paged_attn.aln), [`cuda_quant.aln`](../lib/exp/ml/cuda_quant.aln), [`cuda_quant_w4_turbo.aln`](../lib/exp/ml/cuda_quant_w4_turbo.aln) | Paged KV decode + W8A16/W4A16 Turbo GEMV kernels |
| **On-GPU Sampling & Training Span Optim** | `rt_cuda_sampling.h` (23 kernels), `rt_cuda_optim.h` (12 kernels) | [`cuda_sampling.aln`](../lib/exp/ml/cuda_sampling.aln), [`cuda_optim.aln`](../lib/exp/ml/cuda_optim.aln) | Device-resident Philox Top-K/Top-P sampling, multi-tensor AdamW/grad-clip, and flat-layout training spans (`OPTIM_TRAIN_SPANS_NEW/SPANS/SPANS_PACK/SPANS_FREE`, `OPTIM_TRAIN_SPAN_SUMSQ/ADAMW`, `OPTIM_TRAIN_EMBED_BWD/SUMSQ`, `OPTIM_TRAIN_SPLITK_REDUCE`) |
| **Fused Vision Transformer (`ViT-B/16`)** | `rt_cuda_vit_fused.h` (30 kernels) | [`tests/ml/m14_vit_parity_test.aln`](../tests/ml/m14_vit_parity_test.aln) | Graph-capturable `VIT_PREPARE`, `VIT_PATCHIFY`, `VIT_LN`/`VIT_LN_BWD`, `VIT_ATTN_FWD`/`VIT_ATTN_BWD`, `VIT_COLSUM`, `VIT_EMBED_BWD`, `VIT_TRANSPOSE`, `VIT_ADAMW`, and shape-tuned `VIT_GEMM` (see [`docs/EXP-ML.md`](EXP-ML.md#52-complete-frozen-v1-wire-protocol-ascii-line-control--private-blob-data-plane)) |
| **CUDA Fusion, Memory Planning & Checkpointing** | `rt_cuda_graph.h`, `rt_cuda_streams.h`, `rt_cuda_kernels.h` (S15 HBM2e) | [`cuda_fuse_lower.aln`](../lib/exp/ml/cuda_fuse_lower.aln), [`cuda_mem_plan.aln`](../lib/exp/ml/cuda_mem_plan.aln), [`cuda_checkpoint.aln`](../lib/exp/ml/cuda_checkpoint.aln), [`cuda_streams.aln`](../lib/exp/ml/cuda_streams.aln) | Automatic CUDA pointwise/view fusion, in-place buffer aliasing, activation checkpointing, multi-stream overlap, monotonic/safe CUDA Graph lifecycle, 64-bit grid-stride HBM2e kernels, 32k handle slots, 4 GiB chunked streaming upload/download |
| **RecSys v2, Flash-HSTU, CPU TBE & 4-GPU NCCL** | `rt_cuda_recsys.h`, `rt_cuda_recsys_v2.h` (25 kernels), `rt_nccl_p2p.h`, `rt_tbe_ops.h`, `rt_hstu_ops.h` | [`cuda_recsys_v2.aln`](../lib/exp/ml/cuda_recsys_v2.aln), [`dist_4gpu.aln`](../lib/exp/ml/dist_4gpu.aln), [`recsys_sharded_4gpu.aln`](../lib/exp/ml/recsys_sharded_4gpu.aln), [`tbe.aln`](../lib/exp/ml/tbe.aln), [`flash_hstu.aln`](../lib/exp/ml/flash_hstu.aln) | Mixed-precision BF16/F16 RecSys v2, deterministic TBE backward (`SET_DETERMINISTIC`), 4-GPU NCCL P2P / 1F1B / AllToAll sharded DLRM, jagged Flash-HSTU, and CPU INT8/INT4 quantized TBE + bucketed DDP |

### Measured NVIDIA A100-80GB 60-Cell Llama-3 Inference Scorecard (GAP-1..3 & GAP-2b)

On `NVIDIA A100-SXM4-80GB` (`sm_80`, TF32 disabled, 3 independent processes per arm, interval-overlap / `<3%` tie rule; raw JSON: [`bench/ml/results_a100_infer.json`](../bench/ml/results_a100_infer.json), commit `0b7d1a09`), Alien-ML (`alien-ml-cuda`) scores **53 wins / 7 ties / 0 PyTorch wins** across the 60-cell Llama-3 (`1B`/`3B`/`8B`) matrix against PyTorch `2.17.0a0` `gpt-fast` (`torch.compile` + CUDA Graphs + Triton `3.8.0` + FlashAttn-2 + cuBLAS `13.5.1`), flipping the pre-campaign `17 / 14 / 29` baseline:

- **By phase**: Decode **35 / 1 / 0**, Prefill **18 / 6 / 0**.
- **By precision**: `W8A16` **15 / 0 / 0** (clean sweep, up to **2.18x** prefill and **1.35x** decode), `W4A16` **15 / 0 / 0** (clean sweep, up to **4.18x** prefill and **2.61x** `B=32` decode), `BF16` **13 / 2 / 0** (`8B` `S=512` at `33.52` vs `34.62 ms` and `B=1` at `10.04` vs `11.24 ms`, `73.4%` HBM2e peak; ties at `1B S=128` and `8B B=8`), strict IEEE `FP32` **10 / 5 / 0** (`9/9` decode wins, `1/6` prefill win + `5` prefill ties within `0.6%-2.3%`).
- **Key landed optimizations**: `GAP-1` W8A16/W4A16 tensor-core MMA GEMM (`M > 8`) + batched W4T GEMV; `GAP-2` native-BSHD `FLASH_ATTN_FWD` + bounded cached cuBLASLt on cuBLAS `13.5.1`; `GAP-2b` stream-drained cuBLASLt tuning budget + 64-row CTA FP32 FlashAttention forward; `GAP-3` fused `ROPE_PAGED_KV_WRITE`, 128-bit BF16 GEMV, and fused residual RMSNorm + SwiGLU.
- **Parity & leak gate**: **7/7** parity cases PASS (`f32`/`bf16`/`w8a16`/`w4a16` on `1B`, `f32`/`bf16` on `3B`, `bf16` on `8B`), `active_handles == 0` on every run. See the full 60-cell table in [`docs/benchmarks.md`](benchmarks.md#51-nvidia-a100-80gb-60-cell-llama-3-inference-scorecard).
- **Single-GPU A100-SXM4 LLM pre-training status (honest note, [`bench/ml/results_a100_train.json`](../bench/ml/results_a100_train.json))**: `gpt-f32` (1/8) is a parity-verified win (`128.56 ms`, `1.007x` vs PyTorch 2.17, `1.057x` vs JAX 0.12.1). All 7 BF16 cells (`gpt-bf16`, `350m-b4`, `350m-b8`, `1b-v32k`, `1b-v128k`, `8b-block`, `8b-4layer`) currently record `parity_failed` on strict 5-step gradient parity (timing-only ratios of `1.080x-1.281x` vs PyTorch / `1.070x-1.184x` vs JAX); BF16 parity remains in progress and no BF16 training wins are claimed yet.

### Measured 4xA100-40GB Multi-GPU Collectives, TP2/TP4, DP4 FSDP & Zero-Copy DLPack Offload (GAP-6)

On `4x NVIDIA A100-SXM4-40GB` PCIe Gen4 x16 (`PHB`, `BF16`, 3 runs, PyTorch `2.17.0a0` with CUDA Graphs + `symm_mem` `one_shot_all_reduce` + matched `NCCL_P2P_LEVEL`, `active_handles == 0`; raw JSON: [`bench/ml/results_a100_multigpu.json`](../bench/ml/results_a100_multigpu.json)):

- **Small-message `BF16` AllReduce (`<= 512 KB`)**: Direct P2P IPC (`W=2`) runs `4 KB` / `16 KB` in `17.79` / `21.73 us` (**1.27x** / **1.36x** vs PyTorch `symm_mem`, **3.71x** / **3.64x** vs NCCL). Zero-copy Host-SHM DDIO (`W=4`) runs `4 KB` / `16 KB` in `37.68` / `47.81 us` (**1.15x** / **3.19x** vs `symm_mem`, **8.59x** / **7.17x** vs NCCL) and `64 KB` / `256 KB` at **6.86x** / **2.94x** vs NCCL. On large NCCL sizes (`1 MB` / `16 MB` / `64 MB`), both engines route through NCCL (`0.963x-1.064x`; Alien leads 5, ties 2, PyTorch leads 11), with PyTorch holding a `<4%` edge on several large NCCL sizes (`11/18` cells: `W=4` `1 MB` ReduceScatter `0.963x`; `W=4` AllReduce `0.978x-0.984x`).
- **Llama-3 8B `BF16` Tensor Parallel (`10/10` wins)**: `TP2` wins all 5 cells (`1.07x-1.21x`: `B=1` `8.85` vs `9.72 ms`, `B=8` `10.22` vs `12.32 ms`, `B=32` `15.36` vs `17.94 ms`, `S=128` `30.24` vs `34.43 ms`, `S=512` `104.01` vs `111.41 ms`); `TP4` wins all 5 cells (`1.05x-3.70x`: `B=1` `7.11` vs `10.72 ms` **1.51x**, `B=8` `10.01` vs `37.04 ms` **3.70x**, `B=32` `19.01` vs `43.18 ms` **2.27x**, `S=128` `60.44` vs `65.22 ms` **1.08x**, `S=512` `128.96` vs `135.03 ms` **1.05x**).
- **Overlapped `DP4` FSDP (16-layer Llama-3 1B `BF16`, full-math parity)**: `1,081.08 ms` (`3,788.8 tok/s`) vs PyTorch `1,086.01 ms` (`3,771.6 tok/s`, **1.005x**, layer-15 grad sumsq rel diff `1.2e-6`, exact `go0`/`ggu0` match).
- **Zero-Copy DLPack Host CPU Offload (`8` threads, 0 copies, pointer-verified)**: Quantized reward scoring (`q8_vnni`) `0.233 ms` (**1.66x** vs PyTorch `qint8`, **8.23x** vs `fp32`), batched TBE prep `0.309 ms` `fp32` (**1.18x**) / `0.341 ms` `int8` (**1.07x**), ANN top-k retrieval `1.778 ms` Flat (**1.52x**) / `0.672 ms` HNSW (**4.02x**, `0.9875` recall@10), fused RMSNorm+SwiGLU `0.215 ms` (**2.16x** vs `torch.compile`, **3.01x** vs eager).

---

## Turnkey NVIDIA GPU Runbook (`sm_80+`)

### Hardware-Certification Boundary (Read First)

Be clear about what is already verified on CPU-only hosts vs. what requires a physical NVIDIA GPU:

- **Verified on CPU-only hosts**:
  - Real NVIDIA `ptxas` compilation (`sm_80` PTX 7.0 and `sm_90` PTX 7.8, 0 errors, 0 bytes spills) + `nvdisasm` SASS inspection.
  - Bit-for-bit emitter faithfulness (`ptx_interp(ptx_emit(ir)) == simt_sim(ir)`).
  - C11 runtime daemon under `-fsanitize=address,undefined` with fatal UBSan reports (0 leaks, 0 UB), and the daemon plus all three GPU mocks built that way so clang's `-fsanitize=function` checks every CUDA Driver, `cuBLAS`, and `NCCL` call against the shared `ext/ml/rt_device_abi.h` types.
  - Exact CUDA Driver, `cuBLAS`, and `NCCL` ABI call sequences via `mock_libcuda.so`, `mock_libcublas.so`, and `mock_libnccl.so` (`ALIEN_ML_ALLOW_MOCK=1`).
- **Requires physical silicon (`sm_80+` NVIDIA GPU host)**:
  - Real driver PTX JIT (`cuModuleLoadDataEx`), real GPU VRAM execution, live `cuBLAS` numerical throughput, and live NVLink/PCIe `libnccl.so.2` multi-GPU collectives.

### Step-by-Step Live Silicon Runbook

Run the following on a Linux host with 1+ NVIDIA `sm_80+` GPUs (Ampere A100/RTX 30xx, Hopper H100, etc.):

```bash
# 1. Preflight: verify GPU driver, cuBLAS, NCCL, and optional ptxas
nvidia-smi
ldconfig -p | grep -E 'libcuda\.so\.1|libcublas\.so|libnccl\.so\.2'
command -v ptxas && ptxas --version

# 2. Build Alien toolchain (if not already built), then expose alien-run for shebang scripts.
make all
export PATH="$PWD/build:$PATH"

# 3. Run the CUDA/GPU ML test suite, full ML suite, or turnkey M8 proof certificate
./tests/ml/run_ml_tests.aln cuda
./tests/ml/run_ml_tests.aln all
./tests/ml/run_ml_tests.aln verify --cert /tmp/ml_verify_cert.json

# 4. Run a custom Alien-S-GPU kernel on physical CUDA silicon
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_06_cuda_gpu.aln \
  --out-elf /tmp/guide_06_cuda_gpu
/tmp/guide_06_cuda_gpu --call main -- --backend cuda

# 5. Train 2-layer MiniGPT end-to-end on GPU 0 (with cuBLAS GEMM + PTX kernels)
./build/alien -O1 --lib-dir lib --file examples/ml/train_minigpt.aln \
  --out-elf /tmp/train_minigpt
/tmp/train_minigpt --call main -- --backend cuda --device 0 --steps 50

# 6. Train 2-rank DDP MiniGPT across GPU 0 and GPU 1 over real libnccl.so.2
#    (the coordinator automatically pins GPU device <rank> per worker)
./build/alien -O1 --lib-dir lib --file examples/ml/train_ddp_minigpt.aln \
  --out-elf /tmp/train_ddp_minigpt
/tmp/train_ddp_minigpt --call main -- --backend cuda --transport nccl --world 2
```

### Inspecting Live `INFO` Telemetry Fields

Calling `(rt/rt-info sess)` queries the daemon's `INFO` RPC. It returns `(ok . fields)` with string keys and values, or `(err . message)` if the RPC fails:

| `INFO` Field | Meaning & What to Check on Live Silicon |
| :--- | :--- |
| `backend` | `"cuda"` when initialized on GPU (`"cpu"` on host fallback) |
| `device_id` / `device_name` | Active CUDA device ordinal and sanitized GPU model name (e.g. `NVIDIA_A100-SXM4-80GB`) |
| `sm_arch` | Detected compute capability target used for PTX emission (e.g. `sm_80`, `sm_90`) |
| `cublas` | `1` when `libcublas.so.*` loaded and bound to the session stream (`0` if disabled via `ALIEN_ML_NO_CUBLAS=1`) |
| `cublas_calls` | Total `GEMM`/`BMM` dispatches executed through `cuBLAS` |
| `cuda_launches` | Total PTX `cuLaunchKernel` dispatches on the session's async stream |
| `cuda_syncs` | Explicit stream synchronizations (keep low: batched ops run asynchronously on one stream) |
| `cuda_allocs` / `cuda_reuses` | Raw `cuMemAlloc` count vs. stream-event-safe pool hits (`cuda_reuses` should dominate after step 1) |
| `pool_bytes` / `active_bytes` / `peak_bytes` | Cached pool bytes, currently live tensor bytes, and high-water mark (resettable via `RESET_PEAK`) |
| `last_batch_ms` | GPU event-timed duration (ms) of the most recent `BATCH_RUN` execution |
| `vram_free` / `vram_total` | Live CUDA device free and total VRAM bytes (`cuMemGetInfo_v2`, outside graph capture) |
| `capturing` / `live_graphs` | `1` during active CUDA Graph capture, and count of currently instantiated live CUDA Graphs |
| `deterministic` / `cublas_workspaces` | `1` when fixed-order deterministic RecSys backward is active (`ALIEN_ML_DETERMINISTIC=1` / `SET_DETERMINISTIC`), plus attached persistent per-stream 32 MiB cuBLAS workspaces |
| `active_handles` | Live tensor handle count (must return to `0` after `with-ml-epoch` or clean shutdown) |

Useful runtime environment knobs:
- `ALIEN_ML_DEVICE_ID=<n>`: pin the daemon to CUDA device `<n>` (automatically set per rank by `train_ddp_minigpt.aln`).
- `ALIEN_ML_NO_CUBLAS=1`: force fallback from `cuBLAS` to Alien-S-GPU PTX GEMM kernels for A/B numerical comparison.
- `ALIEN_ML_STATIC_WEIGHTS=1`: opt-in inference mode declaring that FP32 `[N, K]` `B` weights passed to packed `XFORM_GEMM` (`M > 8`) are never mutated in place after first use, enabling per-slot-generation K-major transposed copies (`wt[K, N]`) for NN cuBLASLt prefill tuning.
- `ALIEN_ML_ALLOW_MOCK=1`: test-only gate permitting `ALIEN_ML_CUDA_LIB` / `ALIEN_ML_CUBLAS_LIB` / `ALIEN_ML_NCCL_LIB` overrides (logged loudly to `stderr`).

---

## M8 Full-Stack Verification

M8 combines formal proofs of pure integer and ownership models with tests of the actual ML stack. The proved modules cover shape/index rules, numeric encodings and counter arithmetic, PyTree donation, GPU control flow and shared memory, and exact-integer fusion laws. They do not prove arbitrary tensor programs or floating-point rewrites correct.

From the repository root, with `build/alien-run`, `build/alien`, `build/alien-verify`, Lean 4, a C11 compiler, and a compiler that can build sanitized programs (such as a Clang with sanitizer runtimes) available:

```bash
export PATH="$PWD/build:$PATH"
./tests/ml/run_ml_tests.aln verify --cert "$PWD/build/ml_verify_cert.json"
```

The [runner](../tests/ml/run_ml_tests.aln) runs native and Lean verification over all seven formal sources (five M8 + two M9 inference), then the formal/runtime parity, differential, runtime hardening, and M9 inference/RLVR fixtures at `-O1`. The JSON records each module and suite, including failures and skipped subchecks. An optional skip makes the certificate `PARTIAL`, not `PASS`; a required failure makes it `FAIL`. `./tests/ml/run_ml_tests.aln m8` and `./tests/ml/run_ml_tests.aln m9` run milestone tests under `-O1`, `-O2`, and `-O1` with a 64 KiB heap. Sanitizer gates (ASan/UBSan, TSan and MSan builds of the daemon and of C fixtures, including `rt-build-daemon` with ASan and `exp.ml.runtime_build`'s `san-cc-for`) use [`exp.san_probe`](../lib/exp/SCRIPTING.md#safety-notes), which compiles, links and runs a small sanitized program with `ALIEN_ML_SAN_CC`, then `ALIEN_ML_SANITIZER_CC`, then `clang`, `gcc` and `cc`, and uses the first that works. When none can, the gate prints `[SKIP] <gate>: <reason>` and `rt-build-daemon` returns `(no-sanitizer . reason)`, which is distinct from `(err . msg)` for a real compile error (still a failure) and from `(no-cc . msg)` when no C11 compiler exists. Set `ALIEN_ML_SAN_CC` to choose the compiler, and add `ALIEN_ML_SAN_CC_ONLY=1` to try only the named compilers (`ALIEN_ML_SAN_CC=/usr/bin/gcc ALIEN_ML_SAN_CC_ONLY=1` reproduces a host without sanitizer runtimes). The runner fails closed: a suite that exits `0` without its pass marker is a skip only if it printed a `[SKIP-SUITE] <reason>` sentinel and no failure line, a run in which no suite passed is a failure, and any skip turns the summary into `PASSED-WITH-SKIPS`. The runtime hardening fixture checks malformed runtime and checkpoint inputs and local distributed recovery.

Set `ALIEN_ML_PTXAS` to an executable `ptxas` path or put it on `PATH` to check assembly and register spills for `sm_80` and `sm_90`. The Triton auto-tuner accepts the path only when it is absolute and every directory on it is owned by root or the current user and is not group- or world-writable. Without it, the assembly check is skipped; the SIMT, PTX interpreter, and native C11 comparisons still run. Assembly is not a GPU execution check. Use the [live GPU runbook](#turnkey-nvidia-gpu-runbook-sm_80) for silicon testing.

### M14 Regression Suite (`GAP-1..6`, ViT, OSS Parity, Safety & Quantized Decode)

Run `./tests/ml/run_ml_tests.aln m14` (also included in `./tests/ml/run_ml_tests.aln all`) to execute the M14 regression suites (GPU-only suites report `[SKIP]` cleanly on CPU-only hosts; `./tests/ml/run_ml_tests.aln cuda` and `./tests/ml/run_ml_tests.aln multigpu` enforce physical single-GPU and multi-GPU execution):

- `m14_gap1_quant_mma_test`: W8A16/W4A16 tensor-core MMA GEMM and batched W4T GEMV.
- `m14_gap2_prefill_bshd_cublaslt_test`: Native-BSHD `FLASH_ATTN_FWD` and bounded cached cuBLASLt dispatch (`GAP-2` / `GAP-2b`).
- `m14_gap3_decode_gemv_fused_test`: Fused `ROPE_PAGED_KV_WRITE`, 128-bit BF16 GEMV, and fused residual RMSNorm + SwiGLU.
- `m14_gap4_cpu_bf16_prefill_test`: CPU BF16/quantized weight-pack prefill and decode paths (`GAP-4` / `GAP-4b`).
- `m14_gap5_a100_train_parity_test`: A100 training numerical parity probes (`FLASH_ATTN_TRAIN_FWD/BWD` BHSD/BSHD, `OPTIM_TRAIN_*` spans & row-sparse embeddings).
- `m14_gap6_multigpu_dlpack_test`: Multi-GPU P2P/SHM collectives and zero-copy DLPack CPU offload.
- `m14_r62_wpack_release_test`: `CPU_WPACK` registry release on session teardown and fork.
- `m14_vit_parity_test`: ViT-B/16 `VIT_*` fused kernel pack parity and scorecard integrity gate.
- `m14_oss_frameworks_parity_test`: Open-source GPU framework scorecard integrity and `rt_cuda_skinny_gemm.h` / `ALIEN_ML_STATIC_WEIGHTS=1` live CUDA parity.
- `m14_oss_cpu_frameworks_parity_test`: Cross-framework CPU ML parity (`GEMM_EPI` packed BF16 + optional ONNX Runtime / JAX / `llama.cpp`).
- `m14_w34_safety_safetensors_test`: PathGuard jail, safetensors loader hardening, and Wave 3 libFuzzer smoke suite.
- `m14_w5_tbe_vec4_test`: CUDA RecSys `TBE_FWD` / `TBE_BWD_ADAGRAD` `D=64` vec4 parity and graph replay suite.
- `m14_qdecode_ggml_test`, `m14_qdecode_hardening_test`, `m14_qdecode_isa_subset_test`: GGUF `Q8_0` / `Q4_0` block-quantized decode kernels, hostile-input hardening, and ISA-subset builds.

## Module Map & Further Reading

- **Full Architecture & Design Spec**: [`docs/EXP-ML.md`](EXP-ML.md)
- **M9 Inference & Closed-Loop RLVR Design Spec**: [`docs/EXP-ML-INFER.md`](EXP-ML-INFER.md)
- **Guide Examples**: [`examples/ml/guide/`](../examples/ml/guide/) (`guide_01_minigpt.aln` .. `guide_06_cuda_gpu.aln`)
- **End-to-End Showcases**: [`examples/ml/train_minigpt.aln`](../examples/ml/train_minigpt.aln), [`examples/ml/train_ddp_minigpt.aln`](../examples/ml/train_ddp_minigpt.aln), [`examples/ml/gpt2_lora_demo.aln`](../examples/ml/gpt2_lora_demo.aln), [`examples/ml/train_dlrm.aln`](../examples/ml/train_dlrm.aln), and the [`serve_llm.aln` HTTP/SSE self-test](../examples/ml/serve_llm.aln), which runs with `./build/alien --acr -O1 --lib-dir lib --file examples/ml/serve_llm.aln --run xa-cli-main`.
- **Standalone Test & Benchmark Runners**: [`tests/ml/run_ml_tests.aln`](../tests/ml/run_ml_tests.aln), [`bench/ml/run_bench.aln`](../bench/ml/run_bench.aln)
- **Library Modules (`lib/exp/ml/`, 134 modules grouped by domain)**:
  - **Numeric substrate & formal proofs (14)**: `num.aln`, `math_pure.aln`, `bin_codec.aln`, `philox.aln`, `shape.aln`, `verify_num.aln`, `verify_pytree.aln`, `verify_gpu.aln`, `verify_fusion_laws.aln`, `verify_paged_kv.aln`, `verify_infer.aln`, plus the three GPU/RecSys proof modules `verify_mem_plan.aln`, `verify_checkpoint.aln`, and `verify_tbe_hstu.aln` (209 extracted Lean 4 theorems + 143 hand-modeled in `bench/verify/ml/*.lean` = 352 total, `0 sorry`)
  - **Alien-S-GPU, certifying tile DSL & codegen backends (19)**: `gpu_ir.aln`, `gpu_fe.aln`, `gpu_verify.aln`, `gpu_bank_check.aln`, `defkernel.aln`, `air_ptx.aln`, `flash_attn.aln`, `triton.aln`, `triton_autotune.aln`, `triton_emit.aln`, `triton_pat.aln`, `simt_sim.aln`, `ptx_emit.aln`, `ptx_parse.aln`, `ptx_interp.aln`, `cpu_emit.aln`, `cpu_lower.aln`, `kernels.aln`, `tensor_kernels.aln`
  - **CUDA, Apple Metal & Vulkan accelerators (19)**: `cuda_ops.aln`, `cuda_cublaslt.aln`, `cuda_flash_attn.aln`, `cuda_xform_ops.aln`, `cuda_paged_attn.aln`, `cuda_quant.aln`, `cuda_quant_w4_turbo.aln`, `cuda_kv_quant.aln` (Wave 3.1/4 FP8/INT8 KV-quant), `cuda_lora.aln` (Wave 3.1/4 LoRA/QLoRA), `cuda_sampling.aln`, `cuda_optim.aln`, `cuda_graph.aln`, `cuda_streams.aln`, `cuda_mem_plan.aln`, `cuda_checkpoint.aln`, `cuda_fuse_lower.aln`, `cuda_fuse_recsys.aln`, `cuda_recsys_v2.aln`, `metal_rt.aln` (Apple Silicon Metal & Vulkan `MTL_*` compute sessions)
  - **Runtime bridge, execution & static planning (16)**: `runtime.aln`, `runtime_build.aln`, `runtime_bulk.aln`, `runtime_ffi.aln`, `exec_rt.aln`, `exec_rt_cuda.aln`, `exec_rt_lower.aln`, `exec_wire.aln`, `fuse_rt.aln`, `fuse_rt_cpu.aln`, `fuse_rt_preload.aln`, `fuse_rt_util.aln`, `fuse_rt_wire.aln`, `static_gen.aln`, `static_plan.aln`, `plan_opt_rt.aln` + C11 daemon [`ext/ml/alien_ml_rt.c`](../ext/ml/alien_ml_rt.c)
  - **Tensors, autograd, donation, fusion & PyTorch import (12)**: `tensor.aln`, `shape_fast.aln`, `shape_rank.aln`, `ops.aln`, `autograd.aln`, `autograd_index.aln`, `pytree_keys.aln`, `pytree_uniq.aln`, `graph.aln`, `fuse.aln`, `fx_import.aln`, `pt_import.aln`
  - **Models, mixed precision, GGUF (`Q4_0`/`Q8_0` beating `llama.cpp`), trainers & checkpoints (14)**: `nn.aln`, `optim.aln`, `mixed_precision.aln`, `fp8.aln`, `bpe.aln`, `hf_gpt2.aln`, `hf_llama.aln`, `lora.aln`, `quant.aln`, `gguf.aln`, `ckpt.aln`, `safetensors.aln`, `trainer.aln`, `trainer_core.aln`
  - **LLM serving, PagedAttention & Wave 3.1/4 scale serving (13)**: `kv_pager.aln`, `sampling.aln`, `spec_decode.aln`, `infer_engine.aln`, `infer_engine_publish.aln`, `infer_model.aln`, `infer_openai.aln`, `llama3_70b_tp4.aln`, `llama3_scheduler.aln`, `llama3_serve.aln`, `serve_gpu.aln`, `serve_pool.aln`, `serve_quant.aln`
  - **Data pipelines, FeatPrep, ANN retrieval, RecSys & HSTU (23)**: `data.aln`, `parquet.aln`, `parquet_rt.aln`, `featprep.aln`, `featprep_rt.aln`, `ann.aln`, `ann_rt.aln`, `recsys.aln`, `recsys_models.aln`, `recsys_serve.aln`, `recsys_serve_bundle.aln`, `recsys_serve_codec.aln`, `recsys_serve_plan.aln`, `recsys_serve_recommend.aln`, `recsys_serve_util.aln`, `recsys_sharded_4gpu.aln`, `tbe.aln`, `tbe_rt.aln`, `dyn_emb.aln`, `dyn_emb_rt.aln`, `hybrid_tbe.aln`, `hybrid_tbe_rt.aln`, `flash_hstu.aln`
  - **Distributed training & collectives (4)**: `dist.aln`, `dist_comm.aln`, `dist_train.aln`, `dist_4gpu.aln`

---

## Using Alien-ML with Universal AlienMVC & Verified Privacy (Level 4)

Applications built on Universal AlienMVC can opt into pure `--caps none` ML ranking, warehouse feature export, and streaming AI assist via [`lib/exp/mvc/ml.aln`](../lib/exp/mvc/ml.aln):

- **Policy-checked feature specs (`MvcFeatureSpec`)**: Every feature input column is validated by name against the table's `PrivacyPolicy` (blocking `VIS-OWNER` fields like `email` or `private_notes` and requiring `PURP-ML-RANKING` or `PURP-ML-TRAINING`).
- **Consent- & erasure-filtered WH -> ML export & RecSys/ANN ranking**: `mvc-ml-export-dw-matrix` enforces the live warehouse analytics fence and `PURP-ML-TRAINING` consent before exporting `[N, D]` `DwMlTensor` via `exp.dw.ml_bridge`; `mvc-ml-rank-candidates` pre-filters erased and opted-out subjects before `dw-ann-exact-simd-topk` and `exp.ml.recsys_serve/format-recommend-response`.
- **Policy-checked AI prompt projection & SSE (`exp.ml.infer_openai`)**: `mvc-ai-build-chat-prompt` admits only `PURP-AI-ASSIST` record fields into Llama-3/ChatML templates, and `mvc-ai-stream-tokens` emits UTF-8-safe OpenAI SSE chunks.
- **Reference sample**: See [`examples/alienpic/mvc/alienpic_ml.aln`](../examples/alienpic/mvc/alienpic_ml.aln), the **[App Builder Guide](ALIEN-APP-BUILDER-GUIDE.md)**, and the **[Verified Privacy Guide](ALIEN-PRIVACY-GUIDE.md)**.
