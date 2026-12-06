#!/usr/bin/env python3
"""A100-80GB ViT-B/16 inference and training: PyTorch, JAX and ONNX Runtime vs Alien-ML (REP-VISION-VIT).

Workload: canonical ViT-Base/16 (224x224x3 images, 16x16 patches -> 196 patches + 1 CLS token = 197
tokens, 12 pre-LayerNorm encoder blocks, hidden 768, 12 heads of 64, MLP 768 -> 3072 -> 768 with the
tanh GELU in every framework, LayerNorm eps 1e-6, final LayerNorm and a 768 -> 1000 CLS head).

Frameworks, each on its strongest native path:
  * PyTorch: inference torch.compile(mode="max-autotune") (Inductor CUDA graphs, autotuned GEMMs,
    F.scaled_dot_product_attention); training torch.compile(mode="max-autotune-no-cudagraphs") +
    torch.optim.AdamW(fused=True); BF16 inference runs a native BF16 model, BF16 training keeps FP32
    master weights under torch.autocast(bfloat16); FP32 forces IEEE FP32 (no TF32 anywhere).
  * JAX: jax.jit whole forward / whole training step (value_and_grad + AdamW, donated state), default
    XLA flags and Triton GEMM disabled (faster configuration per cell), cuDNN or XLA attention (faster
    per cell), FP32 under jax.default_matmul_precision("highest"); AdamW is the faster of optax.adamw
    and a hand-fused jitted AdamW.
  * ONNX Runtime GPU: CUDA EP, ORT_ENABLE_ALL, IO binding, CUDA graph, TF32 off for FP32.

Modes:
  fixture      deterministic shared weights, images and labels (numpy PCG64) -> --data
  gold         FP64 PyTorch eager reference logits and 5-step AdamW training trace
  pt-bench / jax-bench / ort-bench   one trial (one fresh process) -> --out-json
  pt-parity / jax-parity / ort-parity   framework outputs on the fixture -> --data/out_<fw>_*
  check        every framework output (Alien-ML included) vs the FP64 gold -> --out-json
  merge        3 trials per engine + parity -> results_a100_vit.json scorecard

Timing: CUDA-event (or block_until_ready) windows of back-to-back steps after warmup; a trial
reports the median window; the scorecard takes median / p95 / min / max over 3 trial processes.
"""

from __future__ import annotations

import argparse
import datetime
import hashlib
import json
import math
import os
import statistics
import sys
import time
from typing import Any, Callable, Dict, List, Optional, Sequence, Tuple

import numpy as np

GPU_NAME = "NVIDIA A100-SXM4-80GB"
TIE_PCT = 3.0
IMG, PATCH, CH = 224, 16, 3
NP_ = (IMG // PATCH) ** 2
S = NP_ + 1
D, H, DH, FF, L, NC = 768, 12, 64, 3072, 12, 1000
EPS = 1e-6
PK = CH * PATCH * PATCH
INFER_B = (1, 8, 32, 64)
TRAIN_B = (32, 64)
DTYPES = ("bf16", "f32")
N_BATCH = 5
MAXB = 64
PARAM_CHUNK = 1 << 24
LR, BETA1, BETA2, ADAM_EPS, WD = 1e-4, 0.9, 0.999, 1e-8, 0.05
PARITY_GATES = {
    "infer": {"f32": {"cos": 0.99999, "max_abs": 1e-4}, "bf16": {"cos": 0.9995}},
    "train": {"f32": {"cos": 0.9999}, "bf16": {"cos": 0.999}},
}


def param_specs() -> List[Tuple[str, Tuple[int, ...]]]:
    """Canonical flat parameter order shared by every framework and the Alien-ML runner."""
    specs: List[Tuple[str, Tuple[int, ...]]] = [
        ("patch_w", (D, CH, PATCH, PATCH)), ("patch_b", (D,)), ("cls", (D,)), ("pos", (S, D))]
    for i in range(L):
        p = f"l{i}."
        specs += [(p + "ln1_w", (D,)), (p + "ln1_b", (D,)), (p + "qkv_w", (3 * D, D)), (p + "qkv_b", (3 * D,)),
                  (p + "proj_w", (D, D)), (p + "proj_b", (D,)), (p + "ln2_w", (D,)), (p + "ln2_b", (D,)),
                  (p + "fc1_w", (FF, D)), (p + "fc1_b", (FF,)), (p + "fc2_w", (D, FF)), (p + "fc2_b", (D,))]
    specs += [("norm_w", (D,)), ("norm_b", (D,)), ("head_w", (NC, D)), ("head_b", (NC,))]
    return specs


def param_offsets() -> Tuple[Dict[str, Tuple[int, Tuple[int, ...]]], int]:
    """Maps each parameter name to (flat offset, shape) and returns the total element count."""
    out: Dict[str, Tuple[int, Tuple[int, ...]]] = {}
    off = 0
    for name, shape in param_specs():
        out[name] = (off, shape)
        off += int(np.prod(shape))
    return out, off


def unflatten(flat: np.ndarray) -> Dict[str, np.ndarray]:
    """Splits a flat parameter vector into named views in canonical shapes."""
    offs, total = param_offsets()
    assert flat.size == total, (flat.size, total)
    return {k: flat[o:o + int(np.prod(sh))].reshape(sh) for k, (o, sh) in offs.items()}


def init_params(seed: int) -> np.ndarray:
    """Deterministic ViT weights: N(0, 0.02) matrices, small random biases, LN gains near 1."""
    rng = np.random.Generator(np.random.PCG64(seed))
    parts = []
    for name, shape in param_specs():
        base = name.split(".")[-1]
        n = int(np.prod(shape))
        if base.endswith("_w") and base.startswith(("ln", "norm")):
            v = 1.0 + 0.1 * rng.standard_normal(n)
        elif base.endswith("_b") or base == "cls":
            v = 0.02 * rng.standard_normal(n)
        else:
            v = 0.02 * rng.standard_normal(n)
        parts.append(v.astype(np.float32))
    return np.concatenate(parts)


def mode_fixture(args: argparse.Namespace) -> None:
    """Writes params.f32.NNN chunks, images.K.f32 [64, 3, 224, 224] and labels.K.i64 [64] per batch K."""
    os.makedirs(args.data, exist_ok=True)
    flat = init_params(args.seed)
    rng = np.random.Generator(np.random.PCG64(args.seed + 1))
    files = []
    for k in range(0, flat.size, PARAM_CHUNK):
        files.append(f"params.f32.{k // PARAM_CHUNK:03d}")
        flat[k:k + PARAM_CHUNK].tofile(os.path.join(args.data, files[-1]))
    for k in range(N_BATCH):
        rng.standard_normal((MAXB, CH, IMG, IMG)).astype(np.float32).tofile(os.path.join(args.data, f"images.{k}.f32"))
        rng.integers(0, NC, size=(MAXB,), dtype=np.int64).tofile(os.path.join(args.data, f"labels.{k}.i64"))
        files += [f"images.{k}.f32", f"labels.{k}.i64"]
    offs, total = param_offsets()
    man = {"seed": args.seed, "n_params": total, "n_batches": N_BATCH, "max_batch": MAXB, "param_chunk": PARAM_CHUNK,
           "params": [{"name": k, "offset": o, "shape": list(sh)} for k, (o, sh) in offs.items()],
           "sha256": {f: sha256_file(os.path.join(args.data, f)) for f in files}}
    with open(os.path.join(args.data, "manifest.json"), "w") as f:
        json.dump(man, f, indent=1)
    print(f"fixture: {total} params ({total / 1e6:.2f}M) -> {args.data}")


def sha256_file(path: str) -> str:
    """SHA-256 hex digest of a file."""
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for chunk in iter(lambda: f.read(1 << 22), b""):
            h.update(chunk)
    return h.hexdigest()


def load_fixture(data: str) -> Tuple[np.ndarray, np.ndarray, np.ndarray]:
    """Loads (flat params, images [5, 64, 3, 224, 224], labels [5, 64])."""
    _offs, total = param_offsets()
    nchunks = (total + PARAM_CHUNK - 1) // PARAM_CHUNK
    flat = np.concatenate([np.fromfile(os.path.join(data, f"params.f32.{k:03d}"), dtype=np.float32)
                           for k in range(nchunks)])
    imgs = np.stack([np.fromfile(os.path.join(data, f"images.{k}.f32"), dtype=np.float32).reshape(MAXB, CH, IMG, IMG)
                     for k in range(N_BATCH)])
    labels = np.stack([np.fromfile(os.path.join(data, f"labels.{k}.i64"), dtype=np.int64) for k in range(N_BATCH)])
    return flat, imgs, labels


def fwrite(path: str, arr: Any) -> None:
    """Writes an array as raw little-endian float32."""
    np.asarray(arr, dtype=np.float32).tofile(path)


def stats_ms(xs: Sequence[float]) -> Dict[str, float]:
    """Median / p95 / min / max summary of a sample list."""
    s = sorted(xs)
    p95 = s[min(len(s) - 1, int(math.ceil(0.95 * len(s))) - 1)]
    return {"median": statistics.median(s), "p95": p95, "min": s[0], "max": s[-1]}


# ---------------------------------------------------------------------------------------------
# PyTorch
# ---------------------------------------------------------------------------------------------

def torch_strict_fp32() -> Dict[str, str]:
    """Forces IEEE FP32 matmul / conv everywhere (no TF32) and reports the effective settings."""
    import torch
    if hasattr(torch.backends.cuda.matmul, "fp32_precision"):
        torch.backends.cuda.matmul.fp32_precision = "ieee"
        torch.backends.cudnn.fp32_precision = "ieee"
        torch.backends.cudnn.conv.fp32_precision = "ieee"
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.set_float32_matmul_precision("highest")
    return {"matmul_fp32_precision": str(getattr(torch.backends.cuda.matmul, "fp32_precision", "n/a")),
            "allow_tf32": str(torch.backends.cuda.matmul.allow_tf32),
            "cudnn_allow_tf32": str(torch.backends.cudnn.allow_tf32)}


def torch_vit_class() -> Any:
    """Builds the PyTorch ViT-B/16 nn.Module class (imported lazily so other arms skip torch)."""
    import torch
    import torch.nn as nn
    import torch.nn.functional as F

    class Block(nn.Module):
        """Pre-LN encoder block: x + proj(SDPA(qkv(LN1 x))); x + fc2(gelu_tanh(fc1(LN2 x)))."""

        def __init__(self) -> None:
            """Creates the LayerNorm, QKV, projection and MLP sublayers."""
            super().__init__()
            self.ln1 = nn.LayerNorm(D, eps=EPS)
            self.qkv = nn.Linear(D, 3 * D)
            self.proj = nn.Linear(D, D)
            self.ln2 = nn.LayerNorm(D, eps=EPS)
            self.fc1 = nn.Linear(D, FF)
            self.fc2 = nn.Linear(FF, D)

        def forward(self, x: Any) -> Any:
            """Bidirectional multi-head self-attention then the GELU MLP, both residual."""
            b, s, _ = x.shape
            qkv = self.qkv(self.ln1(x)).view(b, s, 3, H, DH).permute(2, 0, 3, 1, 4)
            a = F.scaled_dot_product_attention(qkv[0], qkv[1], qkv[2])
            x = x + self.proj(a.transpose(1, 2).reshape(b, s, D))
            return x + self.fc2(F.gelu(self.fc1(self.ln2(x)), approximate="tanh"))

    class ViT(nn.Module):
        """ViT-B/16: conv patch embedding, CLS + learned positions, 12 blocks, final LN, CLS head."""

        def __init__(self) -> None:
            """Creates the patch embedding, CLS token, positions, blocks, final LN and head."""
            super().__init__()
            self.patch = nn.Conv2d(CH, D, PATCH, PATCH)
            self.cls = nn.Parameter(torch.zeros(1, 1, D))
            self.pos = nn.Parameter(torch.zeros(1, S, D))
            self.blocks = nn.ModuleList([Block() for _ in range(L)])
            self.norm = nn.LayerNorm(D, eps=EPS)
            self.head = nn.Linear(D, NC)

        def forward(self, img: Any) -> Any:
            """Returns [B, 1000] logits."""
            x = self.patch(img).flatten(2).transpose(1, 2)
            x = torch.cat([self.cls.expand(x.shape[0], -1, -1).to(x.dtype), x], dim=1) + self.pos
            for blk in self.blocks:
                x = blk(x)
            return self.head(self.norm(x)[:, 0])

    return ViT


def torch_param_list(model: Any) -> List[Any]:
    """Model parameters in the canonical flat order of param_specs()."""
    ps = [model.patch.weight, model.patch.bias, model.cls, model.pos]
    for b in model.blocks:
        ps += [b.ln1.weight, b.ln1.bias, b.qkv.weight, b.qkv.bias, b.proj.weight, b.proj.bias,
               b.ln2.weight, b.ln2.bias, b.fc1.weight, b.fc1.bias, b.fc2.weight, b.fc2.bias]
    ps += [model.norm.weight, model.norm.bias, model.head.weight, model.head.bias]
    return ps


def torch_model(flat: np.ndarray, dtype: Any, device: str = "cuda") -> Any:
    """Instantiates the ViT with the shared fixture weights in the given dtype."""
    import torch
    m = torch_vit_class()()
    named = unflatten(flat)
    with torch.no_grad():
        for p, (name, _shape) in zip(torch_param_list(m), param_specs()):
            src = named[name]
            p.copy_(torch.from_numpy(np.ascontiguousarray(src)).reshape(p.shape))
    return m.to(device=device, dtype=dtype)


def torch_flat_grads(model: Any) -> np.ndarray:
    """Concatenates parameter gradients in canonical order as float32 numpy."""
    import torch
    return torch.cat([p.grad.detach().float().reshape(-1) for p in torch_param_list(model)]).cpu().numpy()


def torch_time(fn: Callable[[], Any], warm: int, iters: int, reps: int) -> List[float]:
    """CUDA-event ms per step over `reps` windows of `iters` back-to-back calls after `warm` calls."""
    import torch
    for _ in range(warm):
        fn()
    torch.cuda.synchronize()
    out = []
    for _ in range(reps):
        a = torch.cuda.Event(enable_timing=True)
        b = torch.cuda.Event(enable_timing=True)
        a.record()
        for _ in range(iters):
            fn()
        b.record()
        b.synchronize()
        out.append(a.elapsed_time(b) / iters)
    return out


def torch_infer_fn(flat: np.ndarray, dt: str, b: int, x_np: np.ndarray) -> Tuple[Callable[[], Any], Any]:
    """Compiled (max-autotune, CUDA graphs) inference step on a static device input."""
    import torch
    tdt = torch.bfloat16 if dt == "bf16" else torch.float32
    model = torch_model(flat, tdt).eval()
    x = torch.from_numpy(np.ascontiguousarray(x_np[:b])).cuda().to(tdt)
    cm = torch.compile(model, mode="max-autotune", fullgraph=True, dynamic=False)

    def step() -> Any:
        """One timed step."""
        with torch.inference_mode():
            return cm(x)
    return step, model


def torch_train_setup(flat: np.ndarray, dt: str, b: int) -> Tuple[Any, Any, Callable[[Any, Any], Any]]:
    """Compiled (max-autotune-no-cudagraphs) FP32-master model, fused AdamW and the step closure."""
    import torch
    import torch.nn.functional as F
    model = torch_model(flat, torch.float32).train()
    opt = torch.optim.AdamW(torch_param_list(model), lr=LR, betas=(BETA1, BETA2), eps=ADAM_EPS,
                            weight_decay=WD, fused=True)
    cm = torch.compile(model, mode="max-autotune-no-cudagraphs", fullgraph=True, dynamic=False)

    def step(x: Any, y: Any) -> Any:
        """One timed step."""
        if dt == "bf16":
            with torch.autocast("cuda", dtype=torch.bfloat16):
                logits = cm(x)
        else:
            logits = cm(x)
        loss = F.cross_entropy(logits.float(), y)
        loss.backward()
        return loss
    return model, opt, step


def mode_pt_bench(args: argparse.Namespace) -> None:
    """One PyTorch trial: every requested inference and training cell -> --out-json."""
    import torch
    flat, imgs, labels = load_fixture(args.data)
    prec = torch_strict_fp32()
    cells: Dict[str, Any] = {}
    for kind, dt, b in selected_cells(args):
        torch.manual_seed(0)
        t0 = time.time()
        if kind == "infer":
            step, _ = torch_infer_fn(flat, dt, b, imgs[0])
            ms = torch_time(step, args.warmup, infer_iters(b), args.reps)
        else:
            model, opt, step = torch_train_setup(flat, dt, b)
            x = torch.from_numpy(np.ascontiguousarray(imgs[0][:b])).cuda()
            y = torch.from_numpy(labels[0][:b]).cuda()

            def tstep() -> Any:
                """Forward, backward, fused AdamW step and gradient reset."""
                step(x, y)
                opt.step()
                opt.zero_grad(set_to_none=True)
            ms = torch_time(tstep, args.warmup, train_iters(b), args.reps)
            del model, opt
        key = cell_key(kind, dt, b)
        cells[key] = cell_record(kind, dt, b, ms, {"setup_s": round(time.time() - t0, 1)})
        print(f"[pt] {key}: {statistics.median(ms):.3f} ms", flush=True)
        torch._dynamo.reset()
        torch.cuda.empty_cache()
    write_trial(args.out_json, "pytorch", cells, {"torch": torch.__version__, "cuda": torch.version.cuda,
                                                    "cudnn": torch.backends.cudnn.version(), **prec})


def mode_pt_parity(args: argparse.Namespace) -> None:
    """PyTorch compiled outputs on the fixture: logits per inference cell, 5-step trace per train cell."""
    import torch
    flat, imgs, labels = load_fixture(args.data)
    torch_strict_fp32()
    for kind, dt, b in selected_cells(args):
        tag = f"{args.data}/out_pytorch_{cell_key(kind, dt, b)}"
        if kind == "infer":
            step, _ = torch_infer_fn(flat, dt, b, imgs[0])
            step()
            fwrite(tag + "_logits.f32", step().float().cpu().numpy())
        else:
            model, opt, step = torch_train_setup(flat, dt, b)
            losses, g1, g5 = [], None, None
            for k in range(N_BATCH):
                x = torch.from_numpy(np.ascontiguousarray(imgs[k][:b])).cuda()
                y = torch.from_numpy(labels[k][:b]).cuda()
                losses.append(float(step(x, y)))
                if k == 0:
                    g1 = torch_flat_grads(model)
                if k == N_BATCH - 1:
                    g5 = torch_flat_grads(model)
                opt.step()
                opt.zero_grad(set_to_none=True)
            fwrite(tag + "_losses.f32", losses)
            fwrite(tag + "_grads1.f32", g1)
            fwrite(tag + "_grads5.f32", g5)
        print(f"[pt-parity] {tag}", flush=True)
        torch._dynamo.reset()


def mode_gold(args: argparse.Namespace) -> None:
    """FP64 eager PyTorch reference: logits for B=64 and the 5-step AdamW trace per training B."""
    import torch
    import torch.nn.functional as F
    flat, imgs, labels = load_fixture(args.data)
    torch_strict_fp32()
    gdir = os.path.join(args.data, "gold")
    os.makedirs(gdir, exist_ok=True)
    model = torch_model(flat, torch.float64).eval()
    with torch.no_grad():
        lg = model(torch.from_numpy(imgs[0]).cuda().double())
    np.asarray(lg.cpu().numpy(), dtype=np.float64).tofile(os.path.join(gdir, "logits_b64.f64"))
    del model
    for b in TRAIN_B:
        model = torch_model(flat, torch.float64).train()
        opt = torch.optim.AdamW(torch_param_list(model), lr=LR, betas=(BETA1, BETA2), eps=ADAM_EPS,
                                weight_decay=WD, foreach=True)
        losses = []
        for k in range(N_BATCH):
            x = torch.from_numpy(np.ascontiguousarray(imgs[k][:b])).cuda().double()
            y = torch.from_numpy(labels[k][:b]).cuda()
            loss = F.cross_entropy(model(x), y)
            loss.backward()
            losses.append(float(loss))
            if k in (0, N_BATCH - 1):
                fwrite(os.path.join(gdir, f"train_b{b}_grads{k + 1}.f32"), torch_flat_grads(model))
            opt.step()
            opt.zero_grad(set_to_none=True)
        np.asarray(losses, dtype=np.float64).tofile(os.path.join(gdir, f"train_b{b}_losses.f64"))
        print(f"[gold] b={b} losses={losses}", flush=True)
        del model, opt
        torch.cuda.empty_cache()


# ---------------------------------------------------------------------------------------------
# JAX
# ---------------------------------------------------------------------------------------------

def jax_params(flat: np.ndarray, dt: str) -> Dict[str, Any]:
    """Device pytree of the fixture weights: patch / embeddings / head plus a list of 12 layer dicts."""
    import jax.numpy as jnp
    named = unflatten(flat)
    jdt = jnp.bfloat16 if dt == "bf16" else jnp.float32
    top = {k: jnp.asarray(v, dtype=jdt) for k, v in named.items() if not k.startswith("l")}
    top["layers"] = [{k.split(".")[1]: jnp.asarray(v, dtype=jdt) for k, v in named.items()
                      if k.startswith(f"l{i}.")} for i in range(L)]
    return top


def jax_flatten(tree: Dict[str, Any]) -> np.ndarray:
    """Flattens a parameter-shaped pytree (params or grads) in canonical order to float32 numpy."""
    parts = []
    for name, _shape in param_specs():
        if name.startswith("l") and "." in name:
            i, k = name.split(".")
            parts.append(np.asarray(tree["layers"][int(i[1:])][k], dtype=np.float32).reshape(-1))
        else:
            parts.append(np.asarray(tree[name], dtype=np.float32).reshape(-1))
    return np.concatenate(parts)


def jax_layernorm(x: Any, w: Any, b: Any, out_dt: Any) -> Any:
    """LayerNorm with FP32 statistics (flax convention), result cast to out_dt."""
    import jax
    import jax.numpy as jnp
    x32 = x.astype(jnp.float32)
    mu = jnp.mean(x32, axis=-1, keepdims=True)
    var = jnp.mean(jnp.square(x32 - mu), axis=-1, keepdims=True)
    y = (x32 - mu) * jax.lax.rsqrt(var + EPS)
    return (y * w.astype(jnp.float32) + b.astype(jnp.float32)).astype(out_dt)


def jax_forward(p: Dict[str, Any], img: Any, cdt: Any, attn: str) -> Any:
    """ViT-B/16 forward; matmuls run in cdt, the residual stream / LN stats in FP32 when cdt is bf16."""
    import jax
    import jax.numpy as jnp
    b = img.shape[0]
    x = jax.lax.conv_general_dilated(img.astype(cdt), p["patch_w"].astype(cdt), (PATCH, PATCH), "VALID",
                                     dimension_numbers=("NCHW", "OIHW", "NCHW"))
    x = x.reshape(b, D, NP_).transpose(0, 2, 1) + p["patch_b"].astype(cdt)
    rdt = jnp.float32
    cls = jnp.broadcast_to(p["cls"].astype(rdt), (b, 1, D))
    x = jnp.concatenate([cls, x.astype(rdt)], axis=1) + p["pos"].astype(rdt)[None]
    for lp in p["layers"]:
        h = jax_layernorm(x, lp["ln1_w"], lp["ln1_b"], cdt)
        qkv = (h @ lp["qkv_w"].astype(cdt).T + lp["qkv_b"].astype(cdt)).reshape(b, S, 3, H, DH)
        a = jax.nn.dot_product_attention(qkv[:, :, 0], qkv[:, :, 1], qkv[:, :, 2],
                                         implementation=None if attn == "auto" else attn)
        x = x + (a.reshape(b, S, D) @ lp["proj_w"].astype(cdt).T + lp["proj_b"].astype(cdt)).astype(rdt)
        h = jax_layernorm(x, lp["ln2_w"], lp["ln2_b"], cdt)
        u = jax.nn.gelu(h @ lp["fc1_w"].astype(cdt).T + lp["fc1_b"].astype(cdt), approximate=True)
        x = x + (u @ lp["fc2_w"].astype(cdt).T + lp["fc2_b"].astype(cdt)).astype(rdt)
    c = jax_layernorm(x[:, 0], p["norm_w"], p["norm_b"], cdt)
    return c @ p["head_w"].astype(cdt).T + p["head_b"].astype(cdt)


def jax_attn_impls(dt: str) -> List[str]:
    """Attention implementations to try: cuDNN fused SDPA (BF16 only) and the XLA composition."""
    return ["cudnn", "xla"] if dt == "bf16" else ["xla"]


def jax_precision_ctx(dt: str) -> Any:
    """default_matmul_precision('highest') for strict FP32 cells, a no-op context for BF16."""
    import contextlib
    import jax
    return jax.default_matmul_precision("highest") if dt == "f32" else contextlib.nullcontext()


def jax_infer_fn(flat: np.ndarray, dt: str, b: int, x_np: np.ndarray, attn: str) -> Callable[[], Any]:
    """jax.jit whole forward on device-resident params and images."""
    import jax
    import jax.numpy as jnp
    cdt = jnp.bfloat16 if dt == "bf16" else jnp.float32
    p = jax_params(flat, dt)
    x = jnp.asarray(x_np[:b], dtype=cdt)
    with jax_precision_ctx(dt):
        f = jax.jit(lambda pp, xx: jax_forward(pp, xx, cdt, attn)).lower(p, x).compile()
    return lambda: f(p, x)


def jax_loss(p: Dict[str, Any], x: Any, y: Any, dt: str, attn: str) -> Any:
    """Mean cross-entropy on FP32 logits (BF16 compute with FP32 master params for bf16 cells)."""
    import jax
    import jax.numpy as jnp
    cdt = jnp.bfloat16 if dt == "bf16" else jnp.float32
    logits = jax_forward(p, x, cdt, attn).astype(jnp.float32)
    lse = jax.nn.logsumexp(logits, axis=-1)
    return jnp.mean(lse - jnp.take_along_axis(logits, y[:, None], axis=-1)[:, 0])


def jax_adamw_fused(p: Any, g: Any, m: Any, v: Any, t: Any) -> Tuple[Any, Any, Any]:
    """Hand-fused decoupled AdamW (PyTorch semantics) over a pytree; t is the 1-based step."""
    import jax
    import jax.numpy as jnp
    c1 = 1.0 - jnp.power(BETA1, t)
    c2 = 1.0 - jnp.power(BETA2, t)

    def leaf(pp: Any, gg: Any, mm: Any, vv: Any) -> Tuple[Any, Any, Any]:
        """AdamW update of one leaf (returns parameter, m, v)."""
        mm = BETA1 * mm + (1.0 - BETA1) * gg
        vv = BETA2 * vv + (1.0 - BETA2) * gg * gg
        upd = (mm / c1) / (jnp.sqrt(vv / c2) + ADAM_EPS)
        return pp * (1.0 - LR * WD) - LR * upd, mm, vv
    out = jax.tree.map(leaf, p, g, m, v)
    is3 = lambda z: isinstance(z, tuple) and len(z) == 3  # noqa: E731
    return (jax.tree.map(lambda z: z[0], out, is_leaf=is3), jax.tree.map(lambda z: z[1], out, is_leaf=is3),
            jax.tree.map(lambda z: z[2], out, is_leaf=is3))


def jax_train_fns(flat: np.ndarray, dt: str, attn: str, opt_kind: str,
                  with_grads: bool = False) -> Tuple[Any, Callable[..., Any]]:
    """Initial training state and a jitted (state, x, y) -> (state, loss[, grads]) step (state donated)."""
    import jax
    import jax.numpy as jnp
    p = jax_params(flat, "f32")
    if opt_kind == "optax":
        import optax
        tx = optax.adamw(LR, b1=BETA1, b2=BETA2, eps=ADAM_EPS, weight_decay=WD)
        state = (p, tx.init(p))
    else:
        zeros = jax.tree.map(jnp.zeros_like, p)
        state = (p, (zeros, jax.tree.map(jnp.zeros_like, p), jnp.zeros((), jnp.float32)))

    def step(st: Any, x: Any, y: Any) -> Any:
        """One timed step."""
        params, os_ = st
        loss, g = jax.value_and_grad(jax_loss)(params, x, y, dt, attn)
        if opt_kind == "optax":
            upd, os_ = tx.update(g, os_, params)
            params = optax.apply_updates(params, upd)
        else:
            m, v, t = os_
            t = t + 1.0
            params, m, v = jax_adamw_fused(params, g, m, v, t)
            os_ = (m, v, t)
        return ((params, os_), loss, g) if with_grads else ((params, os_), loss)
    with jax_precision_ctx(dt):
        jf = jax.jit(step, donate_argnums=0)
    return state, jf


def jax_time(fn: Callable[[], Any], warm: int, iters: int, reps: int) -> List[float]:
    """Wall ms per step over windows of back-to-back dispatches, one block_until_ready per window."""
    import jax
    for _ in range(warm):
        jax.block_until_ready(fn())
    out = []
    for _ in range(reps):
        t0 = time.perf_counter()
        r = None
        for _ in range(iters):
            r = fn()
        jax.block_until_ready(r)
        out.append((time.perf_counter() - t0) * 1000.0 / iters)
    return out


def jax_train_timer(flat: np.ndarray, dt: str, b: int, imgs: np.ndarray, labels: np.ndarray, attn: str,
                    opt_kind: str, args: argparse.Namespace) -> List[float]:
    """Times the donated jitted training step for one (attention, optimizer) configuration."""
    import jax.numpy as jnp
    state, jf = jax_train_fns(flat, dt, attn, opt_kind)
    x = jnp.asarray(imgs[0][:b])
    y = jnp.asarray(labels[0][:b])
    box = [state]

    def one() -> Any:
        """One donated training step; returns the loss."""
        box[0], loss = jf(box[0], x, y)
        return loss
    with jax_precision_ctx(dt):
        return jax_time(one, args.warmup, train_iters(b), args.reps)


def mode_jax_bench(args: argparse.Namespace) -> None:
    """One JAX trial (one XLA flag configuration): every cell, best attention / optimizer variant kept."""
    import jax
    flat, imgs, labels = load_fixture(args.data)
    cells: Dict[str, Any] = {}
    for kind, dt, b in selected_cells(args):
        best: Optional[Tuple[float, List[float], str]] = None
        variants = [(a, o) for a in jax_attn_impls(dt) for o in (("fused", "optax") if kind == "train" else ("-",))]
        for attn, opt_kind in variants:
            try:
                if kind == "infer":
                    with jax_precision_ctx(dt):
                        ms = jax_time(jax_infer_fn(flat, dt, b, imgs[0], attn), args.warmup, infer_iters(b), args.reps)
                else:
                    ms = jax_train_timer(flat, dt, b, imgs, labels, attn, opt_kind, args)
            except Exception as e:  # noqa: BLE001 - an unsupported variant is skipped, never scored
                print(f"[jax] {cell_key(kind, dt, b)} {attn}/{opt_kind} unsupported: {str(e)[:200]}", flush=True)
                continue
            med = statistics.median(ms)
            print(f"[jax] {cell_key(kind, dt, b)} attn={attn} opt={opt_kind}: {med:.3f} ms", flush=True)
            if best is None or med < best[0]:
                best = (med, ms, f"attn={attn},opt={opt_kind}")
            jax.clear_caches()
        if best is not None:
            cells[cell_key(kind, dt, b)] = cell_record(kind, dt, b, best[1], {"variant": best[2], "config": args.config})
    write_trial(args.out_json, "jax", cells, {"jax": jax.__version__, "config": args.config,
                                               "xla_flags": os.environ.get("XLA_FLAGS", "")})


def mode_jax_parity(args: argparse.Namespace) -> None:
    """JAX outputs on the fixture (cuDNN attention for BF16, XLA for FP32, hand-fused AdamW)."""
    import jax.numpy as jnp
    flat, imgs, labels = load_fixture(args.data)
    for kind, dt, b in selected_cells(args):
        tag = f"{args.data}/out_jax_{cell_key(kind, dt, b)}"
        attn = jax_attn_impls(dt)[0] if kind == "infer" else "xla"  # cuDNN has no S=197 backward
        with jax_precision_ctx(dt):
            if kind == "infer":
                fwrite(tag + "_logits.f32", np.asarray(jax_infer_fn(flat, dt, b, imgs[0], attn)(), dtype=np.float32))
                continue
            state, jf = jax_train_fns(flat, dt, attn, "fused", with_grads=True)
            losses = []
            for k in range(N_BATCH):
                state, loss, g = jf(state, jnp.asarray(imgs[k][:b]), jnp.asarray(labels[k][:b]))
                losses.append(float(loss))
                if k in (0, N_BATCH - 1):
                    fwrite(tag + f"_grads{k + 1}.f32", jax_flatten(g))
            fwrite(tag + "_losses.f32", losses)
        print(f"[jax-parity] {tag}", flush=True)


# ---------------------------------------------------------------------------------------------
# ONNX Runtime (CUDAExecutionProvider)
# ---------------------------------------------------------------------------------------------

ORT_ATTN = ("fused_attention", "fused_mha", "standard")


def ort_variants(dt: str) -> List[str]:
    """Graph variants (attention:patch-embedding); ONNX Conv has no BF16 type, so BF16 uses MatMul patches."""
    patches = ("matmul",) if dt == "bf16" else ("conv", "matmul")
    return [f"{a}:{p}" for a in ORT_ATTN for p in patches]


class OnnxGraph:
    """Minimal ONNX graph builder with inline initializers (one model per dtype and variant)."""

    def __init__(self, otype: int, npdt: Any) -> None:
        """Starts an empty graph for one ONNX element type and numpy dtype."""
        import onnx
        self.onnx, self.otype, self.npdt = onnx, otype, npdt
        self.nodes: List[Any] = []
        self.inits: List[Any] = []
        self.n = 0

    def name(self, base: str) -> str:
        """Fresh value name."""
        self.n += 1
        return f"{base}_{self.n}"

    def node(self, op: str, ins: List[str], n_out: int = 1, domain: str = "", **attrs: Any) -> List[str]:
        """Appends a node; returns its output names ('' for skipped optional outputs is allowed)."""
        outs = [self.name(op.lower()) for _ in range(n_out)]
        self.nodes.append(self.onnx.helper.make_node(op, ins, outs, domain=domain or None, **attrs))
        return outs

    def init(self, arr: np.ndarray, cast: bool = True) -> str:
        """Adds an initializer (cast to the model dtype unless cast is False)."""
        nm = self.name("w")
        a = np.array(arr.astype(np.float32).astype(self.npdt) if cast else arr, copy=True, order="C")
        t = self.onnx.numpy_helper.from_array(a, nm)
        self.inits.append(t)
        return nm

    def model(self, b: int, out_type: int) -> Any:
        """Model proto: img [b, 3, 224, 224] -> logits [b, 1000] (static shapes, opset 21 + com.microsoft)."""
        oh = self.onnx.helper
        ins = [oh.make_tensor_value_info("img", self.otype, [b, CH, IMG, IMG])]
        outs = [oh.make_tensor_value_info("logits", out_type, [b, NC])]
        g = oh.make_graph(self.nodes, "vit_b16", ins, outs, self.inits)
        m = oh.make_model(g, opset_imports=[oh.make_opsetid("", 21), oh.make_opsetid("com.microsoft", 1)])
        m.ir_version = 10
        return m


def ort_embed(g: OnnxGraph, w: Dict[str, np.ndarray], b: int, patch: str) -> str:
    """Patch embedding (Conv, or Reshape/Transpose + MatMul), CLS concat and position add -> x [b, 197, 768]."""
    if patch == "conv":
        pe = g.node("Conv", ["img", g.init(w["patch_w"]), g.init(w["patch_b"])], kernel_shape=[PATCH, PATCH],
                    strides=[PATCH, PATCH])[0]
        pe = g.node("Reshape", [pe, g.init(np.array([0, D, NP_], np.int64), cast=False)])[0]
        pe = g.node("Transpose", [pe], perm=[0, 2, 1])[0]
    else:
        gr = IMG // PATCH
        pe = g.node("Reshape", ["img", g.init(np.array([b, CH, gr, PATCH, gr, PATCH], np.int64), cast=False)])[0]
        pe = g.node("Transpose", [pe], perm=[0, 2, 4, 1, 3, 5])[0]
        pe = g.node("Reshape", [pe, g.init(np.array([b, NP_, PK], np.int64), cast=False)])[0]
        pe = g.node("Add", [g.node("MatMul", [pe, g.init(w["patch_w"].reshape(D, PK).T)])[0], g.init(w["patch_b"])])[0]
    cls = g.init(np.broadcast_to(w["cls"].reshape(1, 1, D), (b, 1, D)))
    x = g.node("Concat", [cls, pe], axis=1)[0]
    return g.node("Add", [x, g.init(w["pos"].reshape(1, S, D))])[0]


def ort_gelu_tanh(g: OnnxGraph, u: str) -> str:
    """Standard-op tanh GELU 0.5 x (1 + tanh(sqrt(2/pi) (x + 0.044715 x^3))) (ORT fuses it to FastGelu)."""
    c = lambda v: g.init(np.array(v, np.float32))  # noqa: E731
    x3 = g.node("Mul", [g.node("Mul", [u, u])[0], u])[0]
    inner = g.node("Mul", [g.node("Add", [u, g.node("Mul", [x3, c(0.044715)])[0]])[0], c(math.sqrt(2.0 / math.pi))])[0]
    th = g.node("Add", [g.node("Tanh", [inner])[0], c(1.0)])[0]
    return g.node("Mul", [g.node("Mul", [u, c(0.5)])[0], th])[0]


def ort_attention(g: OnnxGraph, lw: Dict[str, np.ndarray], h: str, variant: str) -> str:
    """Self-attention of LN output h -> pre-projection context [B, 197, 768]."""
    if variant == "fused_attention":
        return g.node("Attention", [h, g.init(lw["qkv_w"].T), g.init(lw["qkv_b"])], domain="com.microsoft",
                      num_heads=H)[0]
    if variant == "fused_mha":
        perm = np.arange(3 * D).reshape(3, H, DH).transpose(1, 0, 2).reshape(-1)
        qkv = g.node("MatMul", [h, g.init(lw["qkv_w"][perm].T)])[0]
        qkv = g.node("Add", [qkv, g.init(lw["qkv_b"][perm])])[0]
        qkv = g.node("Reshape", [qkv, g.init(np.array([0, 0, H, 3, DH], np.int64), cast=False)])[0]
        return g.node("MultiHeadAttention", [qkv], domain="com.microsoft", num_heads=H)[0]
    qkv = g.node("Add", [g.node("MatMul", [h, g.init(lw["qkv_w"].T)])[0], g.init(lw["qkv_b"])])[0]
    qkv = g.node("Reshape", [qkv, g.init(np.array([0, 0, 3, H, DH], np.int64), cast=False)])[0]
    qkv = g.node("Transpose", [qkv], perm=[2, 0, 3, 1, 4])[0]
    q, k, v = g.node("Split", [qkv, g.init(np.array([1, 1, 1], np.int64), cast=False)], n_out=3, axis=0)
    sq = g.init(np.array([0], np.int64), cast=False)
    q, k, v = (g.node("Squeeze", [t, sq])[0] for t in (q, k, v))
    sc = g.node("MatMul", [q, g.node("Transpose", [k], perm=[0, 1, 3, 2])[0]])[0]
    sc = g.node("Mul", [sc, g.init(np.array(1.0 / math.sqrt(DH), np.float32))])[0]
    ctx = g.node("MatMul", [g.node("Softmax", [sc], axis=-1)[0], v])[0]
    ctx = g.node("Transpose", [ctx], perm=[0, 2, 1, 3])[0]
    return g.node("Reshape", [ctx, g.init(np.array([0, 0, D], np.int64), cast=False)])[0]


def ort_block(g: OnnxGraph, lw: Dict[str, np.ndarray], x: str, h: str, variant: str) -> Tuple[str, str]:
    """One encoder block given residual x and its LN1 output h; returns (FC2 output before bias, residual)."""
    a = ort_attention(g, lw, h, variant)
    a = g.node("MatMul", [a, g.init(lw["proj_w"].T)])[0]
    if variant.startswith("fused"):
        h2, _m, _iv, x = g.node("SkipLayerNormalization", [a, x, g.init(lw["ln2_w"]), g.init(lw["ln2_b"]),
                                                           g.init(lw["proj_b"])], n_out=4, domain="com.microsoft",
                                epsilon=EPS)
        u = g.node("FastGelu", [g.node("MatMul", [h2, g.init(lw["fc1_w"].T)])[0], g.init(lw["fc1_b"])],
                   domain="com.microsoft")[0]
    else:
        x = g.node("Add", [x, g.node("Add", [a, g.init(lw["proj_b"])])[0]])[0]
        h2 = g.node("LayerNormalization", [x, g.init(lw["ln2_w"]), g.init(lw["ln2_b"])], axis=-1, epsilon=EPS)[0]
        u = g.node("Add", [g.node("MatMul", [h2, g.init(lw["fc1_w"].T)])[0], g.init(lw["fc1_b"])])[0]
        u = ort_gelu_tanh(g, u)
    return g.node("MatMul", [u, g.init(lw["fc2_w"].T)])[0], x


def ort_build(flat: np.ndarray, dt: str, variant: str, b: int, f32_out: bool = False) -> Any:
    """Builds the ViT-B/16 ONNX model for one dtype, graph variant (attention:patch) and batch size; f32_out
    appends an exact Cast of the logits to float32 (parity fetch of BF16 models, never timed)."""
    import ml_dtypes
    otype, npdt = (16, ml_dtypes.bfloat16) if dt == "bf16" else (1, np.float32)
    g = OnnxGraph(otype, npdt)
    w = unflatten(flat)
    variant, patch = variant.split(":")
    x = ort_embed(g, w, b, patch)
    t: Optional[str] = None
    prev_b = w["l0.fc2_b"]
    for i in range(L):
        lw = {k.split(".")[1]: v for k, v in w.items() if k.startswith(f"l{i}.")}
        if t is None:
            h = g.node("LayerNormalization", [x, g.init(lw["ln1_w"]), g.init(lw["ln1_b"])], axis=-1, epsilon=EPS)[0]
        elif variant.startswith("fused"):
            h, _m, _iv, x = g.node("SkipLayerNormalization", [t, x, g.init(lw["ln1_w"]), g.init(lw["ln1_b"]),
                                                              g.init(prev_b)], n_out=4, domain="com.microsoft",
                                   epsilon=EPS)
        else:
            x = g.node("Add", [x, g.node("Add", [t, g.init(prev_b)])[0]])[0]
            h = g.node("LayerNormalization", [x, g.init(lw["ln1_w"]), g.init(lw["ln1_b"])], axis=-1, epsilon=EPS)[0]
        t, x = ort_block(g, lw, x, h, variant)
        prev_b = lw["fc2_b"]
    x = g.node("Add", [x, g.node("Add", [t, g.init(prev_b)])[0]])[0]
    c = g.node("Gather", [x, g.init(np.array(0, np.int64), cast=False)], axis=1)[0]
    c = g.node("LayerNormalization", [c, g.init(w["norm_w"]), g.init(w["norm_b"])], axis=-1, epsilon=EPS)[0]
    lg = g.node("Add", [g.node("MatMul", [c, g.init(w["head_w"].T)])[0], g.init(w["head_b"])])[0]
    if f32_out and dt == "bf16":
        g.nodes.append(g.onnx.helper.make_node("Cast", [lg], ["logits"], to=1))
        return g.model(b, 1)
    g.nodes.append(g.onnx.helper.make_node("Identity", [lg], ["logits"]))
    return g.model(b, otype)


def ort_session(model: Any, cuda_graph: bool) -> Any:
    """CUDA EP session (ORT_ENABLE_ALL, TF32 off, optional CUDA graph) that must place every node on CUDA."""
    import onnxruntime as ort
    if hasattr(ort, "preload_dlls"):
        ort.preload_dlls()
    so = ort.SessionOptions()
    so.graph_optimization_level = ort.GraphOptimizationLevel.ORT_ENABLE_ALL
    so.log_severity_level = 3
    so.add_session_config_entry("session.disable_cpu_ep_fallback", "0" if os.environ.get("VIT_ORT_DEBUG") else "1")
    if os.environ.get("VIT_ORT_DEBUG"):
        so.log_severity_level = 1
    prov = {"device_id": "0", "use_tf32": "0", "enable_cuda_graph": "1" if cuda_graph else "0",
            "cudnn_conv_algo_search": "EXHAUSTIVE"}
    return ort.InferenceSession(model.SerializeToString(), so, providers=[("CUDAExecutionProvider", prov)])


def ort_runner(flat: np.ndarray, dt: str, b: int, x_np: np.ndarray, variant: str,
               cuda_graph: bool = True, f32_out: bool = False) -> Tuple[Callable[[], Any], Callable[[], np.ndarray], Any]:
    """IO-bound replay closure, a logits fetcher and the sync function for one inference cell."""
    import ml_dtypes
    import onnxruntime as ort
    sess = ort_session(ort_build(flat, dt, variant, b, f32_out), cuda_graph)
    npdt, otype = (ml_dtypes.bfloat16, 16) if dt == "bf16" else (np.float32, 1)
    host = np.ascontiguousarray(x_np[:b]).astype(npdt)
    xin = ort.OrtValue.ortvalue_from_shape_and_type(list(host.shape), otype, "cuda", 0)
    xin.update_inplace(host.view(np.uint16) if dt == "bf16" else host)
    out = ort.OrtValue.ortvalue_from_shape_and_type([b, NC], 1 if f32_out else otype, "cuda", 0)
    io = sess.io_binding()
    io.bind_ortvalue_input("img", xin)
    io.bind_ortvalue_output("logits", out)
    ro = ort.RunOptions()
    ro.add_run_config_entry("disable_synchronize_execution_providers", "1")
    keep = [sess, xin, out, io, ro]

    def step() -> None:
        """One timed step."""
        keep[0].run_with_iobinding(keep[3], keep[4])

    def fetch() -> np.ndarray:
        """Synchronizes and returns the logits as float32 numpy."""
        io.synchronize_outputs()
        return np.asarray(out.numpy()).astype(np.float32)
    return step, fetch, io.synchronize_outputs


def ort_time(step: Callable[[], Any], sync: Callable[[], Any], warm: int, iters: int, reps: int) -> List[float]:
    """Wall ms per replay over windows of back-to-back runs with one device sync per window."""
    for _ in range(warm):
        step()
    sync()
    out = []
    for _ in range(reps):
        t0 = time.perf_counter()
        for _ in range(iters):
            step()
        sync()
        out.append((time.perf_counter() - t0) * 1000.0 / iters)
    return out


def mode_ort_bench(args: argparse.Namespace) -> None:
    """One ONNX Runtime trial: every inference cell, fastest graph variant that runs fully on CUDA kept."""
    import onnxruntime as ort
    flat, imgs, _labels = load_fixture(args.data)
    cells: Dict[str, Any] = {}
    for kind, dt, b in selected_cells(args):
        if kind != "infer":
            continue
        best: Optional[Tuple[float, List[float], str]] = None
        for variant in ort_variants(dt):
            try:
                step, _fetch, sync = ort_runner(flat, dt, b, imgs[0], variant)
                ms = ort_time(step, sync, args.warmup + 2, infer_iters(b), args.reps)
            except Exception as e:  # noqa: BLE001 - unsupported kernels for a dtype are skipped, never scored
                print(f"[ort] {cell_key(kind, dt, b)} {variant} unsupported: {str(e)[:240]}", flush=True)
                continue
            med = statistics.median(ms)
            print(f"[ort] {cell_key(kind, dt, b)} {variant}: {med:.3f} ms", flush=True)
            if best is None or med < best[0]:
                best = (med, ms, variant)
        if best is not None:
            cells[cell_key(kind, dt, b)] = cell_record(kind, dt, b, best[1], {"variant": best[2]})
    write_trial(args.out_json, "onnxruntime", cells, {"onnxruntime": ort.__version__})


def mode_ort_parity(args: argparse.Namespace) -> None:
    """ONNX Runtime logits on the fixture for every inference cell (fastest-variant order of preference)."""
    flat, imgs, _labels = load_fixture(args.data)
    for kind, dt, b in selected_cells(args):
        if kind != "infer":
            continue
        for variant in ort_variants(dt):
            try:
                step, fetch, _sync = ort_runner(flat, dt, b, imgs[0], variant, f32_out=True)
                step()
                fwrite(f"{args.data}/out_onnxruntime_{cell_key(kind, dt, b)}_{variant.replace(':', '-')}_logits.f32", fetch())
                print(f"[ort-parity] {cell_key(kind, dt, b)} {variant}", flush=True)
            except Exception as e:  # noqa: BLE001
                print(f"[ort-parity] {cell_key(kind, dt, b)} {variant} unsupported: {str(e)[:200]}", flush=True)


# ---------------------------------------------------------------------------------------------
# Parity check against the FP64 gold reference
# ---------------------------------------------------------------------------------------------

ENGINES = ("alien_ml", "pytorch", "jax", "onnxruntime")
LOSS_REL_GATE = {"f32": 1e-4, "bf16": 5e-3}


def cosine(a: np.ndarray, b: np.ndarray) -> float:
    """Cosine similarity of two flattened vectors in float64."""
    a = np.asarray(a, np.float64).reshape(-1)
    b = np.asarray(b, np.float64).reshape(-1)
    den = float(np.linalg.norm(a) * np.linalg.norm(b))
    return float(np.dot(a, b) / den) if den > 0 else 0.0


def out_prefix(data: str, engine: str) -> str:
    """Output file prefix of an engine ('alien_ml' writes out_alien_*)."""
    return f"{data}/out_{'alien' if engine == 'alien_ml' else engine}_"


def check_infer(data: str, engine: str, dt: str, b: int) -> Optional[Dict[str, Any]]:
    """Logit parity of one inference cell vs the FP64 gold (best ORT variant file when several exist)."""
    gold = np.fromfile(f"{data}/gold/logits_b64.f64", dtype=np.float64).reshape(MAXB, NC)[:b]
    key = cell_key("infer", dt, b)
    paths = [f"{out_prefix(data, engine)}{key}_logits.f32"]
    if engine == "onnxruntime":
        paths = [f"{out_prefix(data, engine)}{key}_{v.replace(':', '-')}_logits.f32" for v in ort_variants(dt)]
    recs = []
    for path in paths:
        if not os.path.exists(path):
            continue
        got = np.fromfile(path, dtype=np.float32).reshape(b, NC)
        g = PARITY_GATES["infer"][dt]
        cos, mad = cosine(got, gold), float(np.max(np.abs(got - gold)))
        ok = bool(np.all(np.isfinite(got))) and cos >= g["cos"] and mad < g.get("max_abs", float("inf"))
        recs.append({"file": os.path.basename(path), "cosine": cos, "max_abs": mad,
                     "top1_agree": float(np.mean(np.argmax(got, 1) == np.argmax(gold, 1))), "pass": ok})
    if not recs:
        return None
    return {"variants": recs, "pass": all(r["pass"] for r in recs), "gate": PARITY_GATES["infer"][dt]}


def check_train(data: str, engine: str, dt: str, b: int) -> Optional[Dict[str, Any]]:
    """Step-1 / step-5 gradient cosine and per-step loss error of one training cell vs the FP64 gold."""
    pre = f"{out_prefix(data, engine)}{cell_key('train', dt, b)}"
    if not os.path.exists(pre + "_losses.f32"):
        return None
    gl = np.fromfile(f"{data}/gold/train_b{b}_losses.f64", dtype=np.float64)
    loss = np.fromfile(pre + "_losses.f32", dtype=np.float32).astype(np.float64)
    rel = np.abs(loss - gl) / np.abs(gl)
    rec: Dict[str, Any] = {"losses": loss.tolist(), "gold_losses": gl.tolist(), "loss_rel_err_max": float(rel.max())}
    g = PARITY_GATES["train"][dt]
    ok = bool(np.all(np.isfinite(loss))) and float(rel.max()) <= LOSS_REL_GATE[dt]
    offs, _ = param_offsets()
    for step in (1, N_BATCH):
        got = np.fromfile(f"{pre}_grads{step}.f32", dtype=np.float32)
        ref = np.fromfile(f"{data}/gold/train_b{b}_grads{step}.f32", dtype=np.float32)
        per = {k: cosine(got[o:o + int(np.prod(sh))], ref[o:o + int(np.prod(sh))]) for k, (o, sh) in offs.items()}
        worst = min(per, key=per.get)
        rec[f"grad_step{step}"] = {"cosine": cosine(got, ref), "worst_tensor": worst, "worst_tensor_cosine": per[worst],
                                   "finite": bool(np.all(np.isfinite(got)))}
        ok = ok and rec[f"grad_step{step}"]["finite"] and rec[f"grad_step{step}"]["cosine"] >= g["cos"]
    rec.update({"pass": ok, "gate": {**g, "loss_rel": LOSS_REL_GATE[dt]}})
    return rec


def mode_check(args: argparse.Namespace) -> None:
    """Parity of every engine output present in --data vs the FP64 gold -> --out-json."""
    out: Dict[str, Any] = {"reference": "PyTorch eager FP64 on the shared fixture", "gates": PARITY_GATES,
                           "loss_rel_gates": LOSS_REL_GATE, "engines": {}}
    for engine in ENGINES:
        cells = {}
        for kind, dt, b in selected_cells(args):
            r = check_infer(args.data, engine, dt, b) if kind == "infer" else check_train(args.data, engine, dt, b)
            if r is not None:
                cells[cell_key(kind, dt, b)] = r
                print(f"[check] {engine:12s} {cell_key(kind, dt, b):16s} pass={r['pass']} "
                      f"{json.dumps({k: v for k, v in r.items() if k in ('variants', 'grad_step1', 'grad_step5', 'loss_rel_err_max')})[:300]}",
                      flush=True)
        out["engines"][engine] = cells
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=1)


# ---------------------------------------------------------------------------------------------
# Scorecard merge
# ---------------------------------------------------------------------------------------------

def load_trials(runs: str) -> Dict[str, Dict[int, List[Dict[str, Any]]]]:
    """Groups trial JSON files (<engine>_r<trial>[_<config>].json, comma separated) by engine and trial."""
    out: Dict[str, Dict[int, List[Dict[str, Any]]]] = {}
    for path in [p for p in runs.split(",") if p]:
        with open(path) as f:
            rec = json.load(f)
        stem = os.path.basename(path).rsplit(".", 1)[0]
        trial = int(stem.split("_r")[-1].split("_")[0])
        rec["_file"] = os.path.basename(path)
        out.setdefault(rec["engine"], {}).setdefault(trial, []).append(rec)
    return out


def trial_best(recs: List[Dict[str, Any]], key: str) -> Optional[Dict[str, Any]]:
    """Fastest record of one cell across the configurations run in one trial (JAX: XLA flag sets)."""
    best = None
    for r in recs:
        c = r["cells"].get(key)
        if c is not None and (best is None or c["ms_per_step"] < best["ms_per_step"]):
            best = {**c, "config_file": r["_file"]}
    return best


def engine_cell(trials: Dict[int, List[Dict[str, Any]]], key: str, b: int) -> Optional[Dict[str, Any]]:
    """Median / p95 / min / max of ms/step over trials, plus images/sec and the raw per-trial records."""
    per = [t for t in (trial_best(trials[k], key) for k in sorted(trials)) if t is not None]
    if not per:
        return None
    ms = [t["ms_per_step"] for t in per]
    st = stats_ms(ms)
    return {"n_trials": len(per), "ms_per_step": {k: round(v, 5) for k, v in st.items()},
            "images_per_sec": {"median": round(b * 1000.0 / st["median"], 2), "p95_floor": round(b * 1000.0 / st["p95"], 2)},
            "trials": per}


def verdict(alien: Optional[Dict[str, Any]], other: Optional[Dict[str, Any]]) -> Dict[str, Any]:
    """Alien-ML vs one framework on one cell: speedup = framework median ms / Alien-ML median ms (3% tie rule)."""
    if alien is None or other is None:
        return {"status": "missing"}
    a, o = alien["ms_per_step"]["median"], other["ms_per_step"]["median"]
    sp = o / a
    status = "win" if sp > 1.0 + TIE_PCT / 100.0 else ("loss" if sp < 1.0 - TIE_PCT / 100.0 else "tie")
    return {"status": status, "speedup": round(sp, 4)}


def mode_merge(args: argparse.Namespace) -> None:
    """Builds results_a100_vit.json from 3 trials per engine and the parity check JSON."""
    trials = load_trials(args.runs)
    parity = json.load(open(args.parity_json)) if args.parity_json else {}
    cells: Dict[str, Any] = {}
    summary: Dict[str, Dict[str, int]] = {}
    for kind, dt, b in all_cells():
        key = cell_key(kind, dt, b)
        engines = ("alien_ml", "pytorch", "jax") + (("onnxruntime",) if kind == "infer" else ())
        rec = {"kind": kind, "dtype": dt, "batch": b, "engines": {}, "vs_alien_ml": {}}
        for e in engines:
            rec["engines"][e] = engine_cell(trials.get(e, {}), key, b)
            pe = parity.get("engines", {}).get(e, {}).get(key)
            if rec["engines"][e] is not None:
                rec["engines"][e]["parity_pass"] = None if pe is None else pe["pass"]
        for e in engines[1:]:
            v = verdict(rec["engines"]["alien_ml"], rec["engines"][e])
            rec["vs_alien_ml"][e] = v
            summary.setdefault(e, {"win": 0, "tie": 0, "loss": 0, "missing": 0})[v["status"]] += 1
        meds = {e: r["ms_per_step"]["median"] for e, r in rec["engines"].items() if r is not None}
        rec["fastest"] = min(meds, key=meds.get) if meds else None
        cells[key] = rec
    versions = {e: next(iter(t.values()))[0].get("versions", {}) for e, t in trials.items()}
    out = {
        "schema_version": 1, "suite": "a100_vit_b16_inference_training",
        "model": {"name": "ViT-B/16", "image": [CH, IMG, IMG], "patch": PATCH, "tokens": S, "layers": L, "hidden": D,
                  "heads": H, "head_dim": DH, "mlp": FF, "classes": NC, "params": param_offsets()[1],
                  "gelu": "tanh approximation (all engines)", "layernorm_eps": EPS},
        "training": {"loss": "mean cross-entropy", "optimizer": "AdamW", "lr": LR, "betas": [BETA1, BETA2],
                     "eps": ADAM_EPS, "weight_decay": WD,
                     "bf16_policy": "FP32 master weights, gradients and moments; BF16 GEMM / attention compute"},
        "hardware": {"gpu": GPU_NAME, "vram_gib": 80, "compute_cap": "8.0", "bf16_tc_peak_tflops": 312.0,
                     "fp32_peak_tflops": 19.5},
        "provenance": {"date_utc": utc_now(), "git_commit": args.git_commit,
                       "generated_by": "bench/ml/bench_a100_vit_models.py --mode merge",
                       "script_sha256": {f: sha256_file(os.path.join(os.path.dirname(__file__), f))
                                         for f in ("bench_a100_vit_models.py", "bench_a100_vit_models.aln")
                                         if os.path.exists(os.path.join(os.path.dirname(__file__), f))},
                       "versions": versions},
        "timing_protocol": {
            "alien_ml": "CUDA-event pair around N back-to-back CUDA Graph replays / N; median of windows",
            "pytorch": "CUDA-event pair around N back-to-back compiled calls / N; median of windows",
            "jax": "N back-to-back jitted dispatches, one block_until_ready per window; median of windows",
            "onnxruntime": "N back-to-back run_with_iobinding CUDA-graph replays, one sync per window; median",
            "statistics": "median / p95 / min / max over independent trial processes (warmup excluded)"},
        "tie_rule": f"tie unless one side's median is more than {TIE_PCT}% faster",
        "reproduce": {
            "fixture": "python bench/ml/bench_a100_vit_models.py --mode fixture --data $DATA",
            "gold": "python bench/ml/bench_a100_vit_models.py --mode gold --data $DATA  (PyTorch FP64 eager)",
            "alien_ml": "build/alien --file bench/ml/bench_a100_vit_models.aln --lib-dir lib --bin $BIN -O2; "
                        "$BIN --call main -- --mode bench|parity --data $DATA --rt <alien-ml-rt> --out-json alien_r<k>.json",
            "pytorch": "python bench/ml/bench_a100_vit_models.py --mode pt-bench|pt-parity --data $DATA --out-json pytorch_r<k>.json",
            "jax": "[XLA_FLAGS=--xla_gpu_enable_triton_gemm=false] python bench/ml/bench_a100_vit_models.py --mode "
                   "jax-bench|jax-parity --config xla_default|xla_no_triton_gemm --out-json jax_r<k>_<config>.json",
            "onnxruntime": "python bench/ml/bench_a100_vit_models.py --mode ort-bench|ort-parity --kinds infer "
                           "--out-json onnxruntime_r<k>.json",
            "check": "python bench/ml/bench_a100_vit_models.py --mode check --data $DATA --out-json parity.json",
            "merge": "python bench/ml/bench_a100_vit_models.py --mode merge --runs <trial jsons> --parity-json parity.json",
            "gpu": "every GPU step runs alone on one A100 (CUDA_VISIBLE_DEVICES=0, serialized by a lock file)"},
        "alien_active_handles_end": [r.get("active_handles_end") for t in sorted(trials.get("alien_ml", {}))
                                     for r in trials["alien_ml"][t]],
        "parity": parity, "cells": cells, "summary_vs_alien_ml": summary,
        "losses": [f"{k}:{e}" for k, c in cells.items() for e, v in c["vs_alien_ml"].items() if v["status"] == "loss"],
    }
    with open(args.out_json, "w") as f:
        json.dump(out, f, indent=1)
    print(json.dumps(summary), "losses:", out["losses"])


# ---------------------------------------------------------------------------------------------
# Shared cell bookkeeping
# ---------------------------------------------------------------------------------------------

def cell_key(kind: str, dt: str, b: int) -> str:
    """Cell id such as infer_bf16_b8 or train_f32_b64."""
    return f"{kind}_{dt}_b{b}"


def all_cells() -> List[Tuple[str, str, int]]:
    """Every (kind, dtype, batch) cell: 8 inference + 4 training."""
    return [("infer", dt, b) for dt in DTYPES for b in INFER_B] + [("train", dt, b) for dt in DTYPES for b in TRAIN_B]


def selected_cells(args: argparse.Namespace) -> List[Tuple[str, str, int]]:
    """Cells filtered by --kinds / --dtypes / --batches (comma lists)."""
    kinds = args.kinds.split(",")
    dts = args.dtypes.split(",")
    bs = [int(x) for x in args.batches.split(",")] if args.batches else None
    return [c for c in all_cells() if c[0] in kinds and c[1] in dts and (bs is None or c[2] in bs)]


def infer_iters(b: int) -> int:
    """Back-to-back steps per timing window for an inference batch size."""
    return {1: 50, 8: 30, 32: 20, 64: 10}.get(b, 10)


def train_iters(b: int) -> int:
    """Back-to-back steps per timing window for a training batch size."""
    return 5 if b <= 32 else 3


def cell_record(kind: str, dt: str, b: int, ms: List[float], extra: Dict[str, Any]) -> Dict[str, Any]:
    """One cell's trial record: window samples, median ms/step and images/sec."""
    med = statistics.median(ms)
    return {"kind": kind, "dtype": dt, "batch": b, "windows_ms": [round(x, 5) for x in ms],
            "ms_per_step": round(med, 5), "images_per_sec": round(b * 1000.0 / med, 2), **extra}


def write_trial(path: str, engine: str, cells: Dict[str, Any], versions: Dict[str, Any]) -> None:
    """Writes one trial JSON."""
    rec = {"engine": engine, "gpu": GPU_NAME, "date_utc": utc_now(), "versions": versions, "cells": cells}
    with open(path, "w") as f:
        json.dump(rec, f, indent=1)


def utc_now() -> str:
    """Current UTC timestamp, ISO 8601."""
    return datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ")


def parse_args(argv: Optional[List[str]] = None) -> argparse.Namespace:
    """Command-line options shared by every mode."""
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--mode", required=True)
    ap.add_argument("--data", default="./vit_data")
    ap.add_argument("--seed", type=int, default=1234)
    ap.add_argument("--kinds", default="infer,train")
    ap.add_argument("--dtypes", default="bf16,f32")
    ap.add_argument("--batches", default="")
    ap.add_argument("--warmup", type=int, default=3)
    ap.add_argument("--reps", type=int, default=7)
    ap.add_argument("--out-json", default="")
    ap.add_argument("--config", default="default")
    ap.add_argument("--runs", default="")
    ap.add_argument("--git-commit", default="")
    ap.add_argument("--parity-json", default="")
    return ap.parse_args(argv)


MODES: Dict[str, Callable[[argparse.Namespace], None]] = {
    "fixture": mode_fixture, "gold": mode_gold, "pt-bench": mode_pt_bench, "pt-parity": mode_pt_parity,
    "jax-bench": mode_jax_bench, "jax-parity": mode_jax_parity,
    "ort-bench": mode_ort_bench, "ort-parity": mode_ort_parity,
    "check": mode_check, "merge": mode_merge,
}


def main(argv: Optional[List[str]] = None) -> int:
    """Dispatches --mode."""
    args = parse_args(argv)
    if args.mode not in MODES:
        print(f"unknown mode {args.mode}; known: {sorted(MODES)}", file=sys.stderr)
        return 2
    MODES[args.mode](args)
    return 0


if __name__ == "__main__":
    sys.exit(main())
