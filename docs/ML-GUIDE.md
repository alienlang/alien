# Machine Learning with Alien (`exp.ml`): Developer Guide

Modern ML engineering splits one problem across four incompatible worlds: Python for model authoring, C++ for tensor runtimes and allocators, CUDA C++ or Triton for GPU kernels, and C++/NCCL for distributed training. That split produces hidden `.grad` mutation bugs, fragile graph-capture breaks, multi-minute kernel rebuilds, and silent collective deadlocks.

**Alien-ML (`exp.ml`)** is an opt-in experimental ML stack written in Alien that spans every tier in one pure, immutable S-expression language, with live Python rendering (`alien-render --lang py`) for familiar code review:

- **Zero core compiler bloat**: All ML code lives under `lib/exp/ml/` and `ext/ml/`. Core Alien (`src/xa_*.aln`), static ELF64 defaults, Stage-2 == Stage-3 fixed point, and Lean 4 proofs stay untouched.
- **Zero LLVM, zero compile-time CUDA/NCCL SDK**: Alien-S-GPU compiles kernels directly to NVIDIA PTX 7.x (`sm_80` / `sm_90`) or headerless C11, and the local runtime daemon loads `libcuda.so.1`, `libcublas.so.*`, and `libnccl.so.2` via `dlopen` at runtime.
- **One AST from Transformer blocks down to PTX**: Pure graph construction (`--caps none`), higher-order reverse-mode autodiff, automatic kernel fusion, static SIMT barrier verification, and deadlock-safe distributed collectives share one representation.

---

## Choose Your Track

| Audience | What You Care About | Jump To |
| :--- | :--- | :--- |
| **PyTorch Developers** | `nn` / `ops` (`F`) / `AdamW`, pure functional `value-and-grad` & `grad(grad(f))` on arbitrary PyTrees, strict `.safetensors` interchange, PyTorch-like Python views via `alien-render --lang py` | [Track 1: PyTorch Developers](#track-1-for-pytorch-developers) |
| **GPU Kernel Hackers** | Custom SIMT kernels (`Alien-S-GPU`) with shared memory, `warp-shfl-down`, `bar.sync`, static uniformity verification, deterministic `RAW`/`WAR`/`WAW` race sim, direct PTX 7.x (`sm_80`/`sm_90`, 0 spills), auto-fusion (**13x fewer launches, up to 4.73x speedup**), `cuBLAS` & async streams | [Track 2: GPU Kernel Hackers](#track-2-for-gpu-kernel-hackers) |
| **Distributed Systems Engineers** | Effect-typed collectives (`!ml-dist`), preflight schedule agreement (`ERR_DIST_SCHEDULE_MISMATCH`), bounded fail-closed timeouts, authenticated TCP ring & `libnccl.so.2`, transactional `BATCH_RUN` + generation-checked `:donate`, DDP, ZeRO-1, FSDP (**2.16x lower `peak_bytes`**), 1D TP & `2x2` DPxTP | [Track 3: Distributed Systems Engineers](#track-3-for-distributed-systems-engineers) |
| **GPU Infrastructure / Ops** | Turnkey `sm_80+` silicon runbook, NCCL multi-GPU launch commands, runtime `INFO` telemetry, honest certification boundary | [Turnkey NVIDIA GPU Runbook](#turnkey-nvidia-gpu-runbook-sm_80) |

---

## 60-Second Quickstart

The examples in this guide come from six runnable scripts in [`examples/ml/guide/`](../examples/ml/guide/). Run them from the repository root with the Alien toolchain already built. The daemon-backed examples also need a C11 compiler (`cc`, `gcc`, or `clang`); the CPU path needs no CUDA SDK or GPU. The Python renderings are review views, not standalone Python programs. The Alien excerpts below omit their surrounding imports and helpers; use the linked scripts to run them. The separate [DDP training showcase](../examples/ml/train_ddp_minigpt.aln) always parses its generated PTX with Alien and runs NVIDIA `ptxas` only when it finds the assembler.

```bash
# Run any guide example directly (compiles to native ELF64 and runs)
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_01_minigpt.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_03_custom_kernel.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_04_fusion.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_05_distributed.aln --run main
./build/alien -O1 --lib-dir lib --file examples/ml/guide/guide_06_cuda_gpu.aln --run main

# Render any Alien-ML file as clean, reviewable Python
./build/alien-render --lang py examples/ml/guide/guide_01_minigpt.aln
```

`auto` keeps this quickstart usable on a CPU-only host. In the example outputs below, the compiler's build line and the native runner's printed return value (`0` for the daemon-backed scripts) are omitted.

Pure modules (autograd, layers, optimizer math, kernel parser/verifier, SIMT simulator, PTX emitter) compile with zero capabilities (`--caps none`):

```bash
./build/alien -O1 --caps none --lib-dir lib --file examples/ml/guide/guide_02_autograd.aln --run main
# -> "loss=0.7584502100944519 d2(x^3)=15.0 nested_tag=2.0 GUIDE_02_OK"
```

---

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
| **Language Surface** | Python + C++/ATen + Triton/CUDA C++ + NCCL | One language (Alien S-expr), with live `alien-render --lang py` view for code review |
| **Graph Capture & Autodiff** | Eager mutation (`.grad`, `zero_grad()`); `torch.compile` traces Python bytecode and can hit graph breaks | Pure immutable DAGs (`--caps none`); single explicit `ml-run!` boundary; invocation-scoped `TagLeaf` AD handles higher-order `grad(grad(f))` and nested closures without perturbation confusion |
| **Custom GPU Kernels** | Triton (Python DSL -> MLIR -> LLVM -> PTX) or CUDA C++ (`nvcc`) | `Alien-S-GPU` S-expr kernels -> structured GPU-IR -> direct PTX 7.0/7.8 (zero LLVM, zero `nvcc`), plus deterministic CPU SIMT race simulator and C11 CPU backend |
| **Static Kernel Safety** | Runtime illegal-memory-access / silent warp deadlock on divergent `bar.sync` | Compile-time control-dependence uniformity verifier rejects divergent barriers/shuffles; launch-time slice non-overlap + `:alias` RMW checks; non-trapping `_err_flag` fault model |
| **Distributed Safety** | Collective mismatch or rank drop commonly hangs until NCCL watchdog timeout | Preflight schedule digest rejects mismatches immediately (`ERR_DIST_SCHEDULE_MISMATCH`); bounded `poll()` deadlines; auth-token TCP ring; fail-closed `ERR_DIST_GROUP_ABORTED` |
| **Buffer Reuse & Memory Safety** | Caching allocator + manual `del`/in-place ops (aliasing hazards) | Whole-graph `:donate` liveness analysis + generation-tagged handles (`ERR_STALE_HANDLE` on escaped refs) + `with-ml-epoch` deterministic cleanup + transactional rollback |
| **Weight Interchange** | Native `.safetensors`, HuggingFace Hub, massive pretrained ecosystem | Strict `.safetensors` read/write (duplicate-key & overlap rejecting, `"__metadata__"` compatible with PyTorch/HF) |
| **Ecosystem & Maturity (Honest Trade-off)** | Production-hardened across thousands of models, FlashAttention-3, FP8/FP4 Tensor Cores, multi-node RDMA/InfiniBand | Experimental research/systems stack: `f32`/`f64` compute (`f16`/`bf16` storage-only in v1), no Tensor Core `wgmma`/`tcgen05` yet, no InfiniBand RDMA yet, CPU-devserver verified (`ptxas` + `ptx_interp` + mocks) with turnkey `sm_80+` GPU runbook ready for live silicon |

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

And here is the driver pipeline in `guide_03_custom_kernel.aln` rendered verbatim as Python: it parses the kernel, runs static uniformity verification, executes the deterministic race-checking SIMT simulator, emits PTX 7.0 (`sm_80`), parses & executes the exact emitted PTX text in `ptx_interp`, and asserts **bit-for-bit IEEE-754 `f32` equality** between `ptx_interp` and `simt_sim`:

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_03_custom_kernel.aln
# [Alien pure view (python) | 4 fns, 0 structs | 0 effectful]
# (top boilerplate & swish_gate_row_kernel AST omitted; functions below are verbatim)

import exp.ml.bin_codec as bc
import exp.ml.gpu_fe as gpu
import exp.ml.gpu_verify as gv
import exp.ml.simt_sim as sim
import exp.ml.ptx_emit as ptx
import exp.ml.ptx_interp as pi

# Checks bit-for-bit IEEE-754 f32 equality between two output lists.
def f32_bits_equal(xs, ys):
    if ((xs is None) and (ys is None)):
        return True
    elif ((xs is None) or (ys is None)):
        return None
    elif al_num_eq(bc.f32_to_bits(head(xs)), bc.f32_to_bits(head(ys))):
        return f32_bits_equal(tail(xs), tail(ys))
    else:
        return None

# Parses, verifies, SIMT-simulates, emits PTX 7.0 (sm_80), and checks bit-exact PTX == SIMT parity.
def main() -> str:
    k = unwrap("parse-kernel", gpu.parse_kernel(swish_gate_row_kernel()))
    _verified = unwrap("verify-kernel", gv.verify_kernel(k))
    x_buf = sim.buf_f32_from_list([1.0, -2.0, 3.0, 0.5, 0.25, 0.5, -1.0, 2.0])
    g_buf = sim.buf_f32_from_list([0.5, 1.0, -0.5, 2.0, 1.5, -1.0, 0.0, 0.8])
    out_buf = sim.buf_f32_make(8, 0.0)
    grid = [2, 1, 1]
    args = [
        sim.sim_arg_slice(sym("f32"), x_buf),
        sim.sim_arg_slice(sym("f32"), g_buf),
        sim.sim_arg_slice(sym("f32"), out_buf),
        sim.sim_arg_scalar(sym("i32"), 2),
        sim.sim_arg_scalar(sym("i32"), 4),
        sim.sim_arg_scalar(sym("f32"), 1.0e-5)
    ]
    sim_res = unwrap("sim-launch", sim.sim_launch(k, grid, args, 200000))
    ptx_src = unwrap("emit-ptx", ptx.emit_ptx(k, sym("sm_80")))
    _parsed = unwrap("ptx-parse", pi.ptx_parse(ptx_src))
    ptx_res = unwrap("ptx-launch", pi.ptx_launch_for_kernel(ptx_src, k, grid, args, 200000))
    sim_out = sim.buf_f32_to_list(head(tail(sim_res)).get("out"))
    ptx_out = sim.buf_f32_to_list(head(tail(ptx_res)).get("out"))
    if (al_num_eq(head(sim_res), 0) and
        al_num_eq(head(ptx_res), 0) and
        al_truthy(f32_bits_equal(sim_out, ptx_out))):
        return ("ptx_bytes=" + str(al_len(ptx_src)) + " out0=" + str(head(sim_out)) + " GUIDE_03_OK")
    else:
        raise RuntimeError("GUIDE_03_FAILED")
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
| **1. Static Verifier** | `lib/exp/ml/gpu_verify.aln` | Control-dependence uniformity analysis rejects `sync-threads` or `warp-shfl-*` inside any divergent `if`/`while` or after a divergent exit (including uniform constants merged on divergent edges); rejects `block_size % 32 != 0` with warp shuffles, `.shared > 49152 B`, `i32` global indices, RO slice writes, and cross-lane indexing on `:alias`-declared in-place slices. |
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

Look at [`examples/ml/guide/guide_04_fusion.aln`](../examples/ml/guide/guide_04_fusion.aln) rendered verbatim as Python:

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_04_fusion.aln
# (top boilerplate & sequence helpers omitted; functions below are verbatim)

import exp.str as strx
import exp.ml.tensor as ten
import exp.ml.ops as f
import exp.ml.fuse as fuse
import exp.ml.fuse_rt as fuse_rt
import exp.ml.ptx_emit as ptx
import exp.ml.runtime as rt
import exp.ml.exec_rt as xrt

# Transformer residual block: RMSNorm(x, w) + bias -> GELU -> + residual.
def residual_block(ins):
    x = nth(0, ins)
    w = nth(1, ins)
    bias = nth(2, ins)
    h = f.t_rmsnorm(x, w, 1.0e-5)
    act = f.t_gelu(f.t_add(h, bias))
    return f.t_add(act, x)

# Compiles the residual block, compares fused vs eager outputs, and prints generated PTX.
# !caps: (!io !fs !fs-ro !net !exec !try !dyn)
def main() -> int:
    rt_bin = unwrap("build-rt", rt.rt_build_daemon(".", None))
    sess = unwrap("rt-start", rt.rt_start(rt_bin, "auto"))
    specs = [["x", sym("f32"), [4, 16]], ["w", sym("f32"), [16]], ["bias", sym("f32"), [16]]]
    cg = unwrap("ml-compile-plan", fuse_rt.ml_compile_plan(sess, "transformer_block", 1, residual_block, specs, None))
    plan = fuse_rt.compiled_graph_plan(cg)
    unfused = fuse.fusedplan_unfused_ops(plan)
    launches = fuse.fusedplan_fused_launches(plan)
    kernels = fuse.fusedplan_fused_kernels(plan)
    _log1 = print(("unfused_ops=" + str(unfused) + " fused_launches=" + str(launches) + " fused_kernels=" + str(al_len(kernels))))
    x = unwrap("up-x", xrt.ml_upload_tensor_bang(
        sess,
        ten.tensor_from_f32_list([4, 16], make_seq(0, 64, -0.5, 0.02, None))
    ))
    w = unwrap("up-w", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([16], make_seq(0, 16, 0.8, 0.03, None))))
    b = unwrap("up-b", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([16], make_seq(0, 16, -0.1, 0.01, None))))
    inputs = [x, w, b]
    fused_out = head(unwrap("ml-exec-compiled!", fuse_rt.ml_exec_compiled_bang(sess, cg, inputs, None)))
    eager_out = head(unwrap("ml-run!", xrt.ml_run_bang(sess, [residual_block(inputs)], None)))
    fused_vals = unwrap("dl-fused", xrt.ml_to_host_list_bang(sess, fused_out))
    eager_vals = unwrap("dl-eager", xrt.ml_to_host_list_bang(sess, eager_out))
    first_gir = head(tail(head(kernels)))
    ptx_src = unwrap("emit-ptx", ptx.emit_ptx(first_gir, sym("sm_80")))
    _log2 = print(("--- PTX snippet (sm_80) ---\n" + head_lines(ptx_src, 12)))
    _fc = fuse_rt.ml_free_compiled_bang(sess, cg)
    _f1 = rt.rt_free(sess, ten.tensor_rt_handle(fused_out))
    _f2 = rt.rt_free(sess, ten.tensor_rt_handle(eager_out))
    _f3 = rt.rt_free(sess, ten.tensor_rt_handle(x))
    _f4 = rt.rt_free(sess, ten.tensor_rt_handle(w))
    _f5 = rt.rt_free(sess, ten.tensor_rt_handle(b))
    _stop = rt.rt_stop(sess)
    if ((launches < unfused) and
        (al_len(kernels) >= 1) and
        al_truthy(allclose(fused_vals, eager_vals, 0.0001))):
        print("GUIDE_04_OK")
        return 0
    else:
        raise RuntimeError("GUIDE_04_FAILED")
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

Look at [`examples/ml/guide/guide_06_cuda_gpu.aln`](../examples/ml/guide/guide_06_cuda_gpu.aln) (`scaled-residual` in compact Alien S-expr, followed by the verbatim Python rendering of its portable launch & `with-ml-epoch` leak-free scope):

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

```python
# Rendered directly via: ./build/alien-render --lang py examples/ml/guide/guide_06_cuda_gpu.aln
# (top boilerplate & axpy_kernel AST omitted; functions below are verbatim)

import exp.str as strx
import exp.ml.tensor as ten
import exp.ml.gpu_fe as gpu
import exp.ml.gpu_verify as gv
import exp.ml.simt_sim as sim
import exp.ml.runtime as rt
import exp.ml.exec_rt as xrt

# Uploads inputs, launches the compiled kernel on sess, and downloads outputs.
# !caps: (!io !fs !fs-ro !net !try)
def run_axpy_step_bang(sess, kid, alpha, x_vals, y_vals, n):
    tx = unwrap("up-x", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([8], x_vals)))
    ty = unwrap("up-y", xrt.ml_upload_tensor_bang(sess, ten.tensor_from_f32_list([8], y_vals)))
    ho = unwrap("fill-o", rt.rt_fill(sess, "f32", n, 0.0))
    args = [
        [sym("s"), sym("f32"), alpha],
        [sym("r"), sym("f32"), ten.tensor_rt_handle(tx)],
        [sym("r"), sym("f32"), ten.tensor_rt_handle(ty)],
        [sym("w"), sym("f32"), ho],
        [sym("s"), sym("i32"), n]
    ]
    ef = unwrap("launch", rt.rt_kernel_launch(sess, kid, [1, 1, 1], [32, 1, 1], True, args))
    to = ten.tensor_from_rt_handle(ho, sym("f32"), [8])
    vals = unwrap("dl-o", xrt.ml_to_host_list_bang(sess, to))
    if al_num_eq(ef, 0):
        return vals
    else:
        raise RuntimeError("kernel fault")

# Launches a verified custom kernel on CPU or CUDA inside with-ml-epoch and verifies parity.
# !caps: (!io !fs !fs-ro !net !exec !try !dyn)
def main() -> int:
    backend_req = pick_backend(tail(sys_argv()))
    rt_bin = unwrap("build-rt", rt.rt_build_daemon(".", None))
    sess = unwrap("rt-start", rt.rt_start(rt_bin, backend_req))
    k = unwrap("parse-kernel", gpu.parse_kernel(axpy_kernel()))
    _verified = unwrap("verify-kernel", gv.verify_kernel(k))
    kid = unwrap("rt-kernel-load", rt.rt_kernel_load(sess, k))
    x_vals = [1.0, 2.0, 3.0, 4.0, 5.0, 6.0, 7.0, 8.0]
    y_vals = [0.5, -1.0, 1.5, -2.0, 2.5, -3.0, 3.5, -4.0]
    n = 8
    alpha = 2.5
    rt_out = unwrap("with-ml-epoch", rt.with_ml_epoch(
        sess,
        (lambda : run_axpy_step_bang(sess, kid, alpha, x_vals, y_vals, n)),
        (lambda _res: None)
    ))
    info = unwrap("rt-info", rt.rt_info(sess))
    active = strx.parse_int_strict(info.get("active_handles"))
    _log = print(("backend=" + info.get("backend") + " active_handles=" + info.get("active_handles") + " cuda_reuses=" + info.get("cuda_reuses")))
    sim_args = [
        sim.sim_arg_scalar(sym("f32"), alpha),
        sim.sim_arg_slice(sym("f32"), sim.buf_f32_from_list(x_vals)),
        sim.sim_arg_slice(sym("f32"), sim.buf_f32_from_list(y_vals)),
        sim.sim_arg_slice(sym("f32"), sim.buf_f32_make(n, 0.0)),
        sim.sim_arg_scalar(sym("i32"), n)
    ]
    sim_res = unwrap("sim-launch", sim.sim_launch(k, [1, 1, 1], sim_args, 100000))
    sim_out = sim.buf_f32_to_list(head(tail(sim_res)).get("out"))
    _stop = rt.rt_stop(sess)
    if (al_num_eq(active, 0) and al_truthy(allclose(rt_out, sim_out, 1.0e-6))):
        print("GUIDE_06_OK")
        return 0
    else:
        raise RuntimeError("GUIDE_06_FAILED")
```

#### Real Observed Output (`guide_06_cuda_gpu.aln`)

```text
backend=cpu active_handles=0 cuda_reuses=0
GUIDE_06_OK
```

Notice `active_handles=0`: no handles existed before the example entered the epoch, and it exports none. `rt/with-ml-epoch` retires non-exported handles created by its body; it does not retire handles from outer epochs. On CUDA, reusable buffers go back to the session's stream-ordered pool.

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
     | Layer-level FSDP (ZeRO-3) | **`59,648 B`** | **2.16x lower** | Matches within `1e-4`; rank 0 == rank 1 bit-identical |

2. **Orthogonal `2x2` DPxTP Process Groups**:
   - Four worker processes split cleanly into orthogonal `dp-pg` (data-parallel replicas) and `tp-pg` (tensor-parallel shards) groups with independent `(pg-id, seq-num)` schedules, matching the single-rank training trajectory within `1e-4`.
   - Transport selection (`"tcp"` vs. `"nccl"`) is orthogonal to parallelism strategy: switching a multi-GPU host from daemon TCP to `libnccl.so.2` requires changing only the transport flag (`--transport nccl`).

---

## Turnkey NVIDIA GPU Runbook (`sm_80+`)

### Hardware-Certification Boundary (Read First)

Be clear about what is already verified on CPU-only devservers vs. what requires a physical NVIDIA GPU:

- **Verified on CPU-only devservers**:
  - Real NVIDIA `ptxas` compilation (`sm_80` PTX 7.0 and `sm_90` PTX 7.8, 0 errors, 0 bytes spills) + `nvdisasm` SASS inspection.
  - Bit-for-bit emitter faithfulness (`ptx_interp(ptx_emit(ir)) == simt_sim(ir)`).
  - C11 runtime daemon under `-fsanitize=address,undefined` with fatal UBSan reports (0 leaks, 0 UB), and the daemon plus all three GPU mocks built that way so clang's `-fsanitize=function` checks every CUDA Driver, `cuBLAS`, and `NCCL` call against the shared `ext/ml/rt_device_abi.h` types.
  - Exact CUDA Driver, `cuBLAS`, and `NCCL` ABI call sequences via `mock_libcuda.so`, `mock_libcublas.so`, and `mock_libnccl.so` (`ALIEN_ML_ALLOW_MOCK=1`).
- **Requires physical silicon (`sm_80+` GPU host, e.g. `devvm22069`)**:
  - Real driver PTX JIT (`cuModuleLoadDataEx`), real GPU VRAM execution, live `cuBLAS` numerical throughput, and live NVLink/PCIe `libnccl.so.2` multi-GPU collectives.

### Step-by-Step Live Silicon Runbook

Run the following on a Linux host with 1+ NVIDIA `sm_80+` GPUs (Ampere A100/RTX 30xx, Hopper H100, etc.):

```bash
# 1. Preflight: verify GPU driver, cuBLAS, NCCL, and optional ptxas
nvidia-smi
ldconfig -p | grep -E 'libcuda\.so\.1|libcublas\.so|libnccl\.so\.2'
command -v ptxas && ptxas --version

# 2. Build Alien toolchain (if not already built)
make all

# 3. Run the CUDA/GPU ML test suite (and optionally the full ML test suite)
./tests/ml/run_ml_tests.aln cuda
./tests/ml/run_ml_tests.aln all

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
| `active_handles` | Live tensor handle count (must return to `0` after `with-ml-epoch` or clean shutdown) |

Useful runtime environment knobs:
- `ALIEN_ML_DEVICE_ID=<n>`: pin the daemon to CUDA device `<n>` (automatically set per rank by `train_ddp_minigpt.aln`).
- `ALIEN_ML_NO_CUBLAS=1`: force fallback from `cuBLAS` to Alien-S-GPU PTX GEMM kernels for A/B numerical comparison.
- `ALIEN_ML_ALLOW_MOCK=1`: test-only gate permitting `ALIEN_ML_CUDA_LIB` / `ALIEN_ML_CUBLAS_LIB` / `ALIEN_ML_NCCL_LIB` overrides (logged loudly to `stderr`).

---

## Module Map & Further Reading

- **Full Architecture & Design Spec**: [`docs/EXP-ML.md`](EXP-ML.md)
- **Guide Examples**: [`examples/ml/guide/`](../examples/ml/guide/) (`guide_01_minigpt.aln` .. `guide_06_cuda_gpu.aln`)
- **End-to-End Showcases**: [`examples/ml/train_minigpt.aln`](../examples/ml/train_minigpt.aln), [`examples/ml/train_ddp_minigpt.aln`](../examples/ml/train_ddp_minigpt.aln)
- **Standalone Test Runner**: [`tests/ml/run_ml_tests.aln`](../tests/ml/run_ml_tests.aln)
- **Library Modules (`lib/exp/ml/`)**:
  - Numeric substrate: `num.aln`, `math_pure.aln`, `bin_codec.aln`, `philox.aln`
  - Alien-S-GPU & backends: `gpu_ir.aln`, `gpu_fe.aln`, `gpu_verify.aln`, `simt_sim.aln`, `ptx_emit.aln`, `ptx_parse.aln`, `ptx_interp.aln`, `cpu_emit.aln`, `cuda_ops.aln`, `kernels.aln`
  - Runtime bridge: `runtime.aln`, `exec_rt.aln` + C11 daemon [`ext/ml/alien_ml_rt.c`](../ext/ml/alien_ml_rt.c)
  - Tensors, AD & fusion: `shape.aln`, `tensor.aln`, `ops.aln`, `autograd.aln`, `graph.aln`, `fuse.aln`, `fuse_rt.aln`
  - Models, optimizers, checkpoints & distributed: `nn.aln`, `optim.aln`, `ckpt.aln`, `dist.aln`
