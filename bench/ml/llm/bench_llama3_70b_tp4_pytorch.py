#!/usr/bin/env python3
"""Full Llama-3 70B decode baseline on four A100s using BF16 and NCCL 2.10.3.

The timing fixture uses independently initialized dense weights and preseeded
K/V, with all 80 layers resident. It times autoregressive decode after a
context of the requested length and excludes model/cache initialization.

Run decode with `flock -o /tmp/alien-swarm/all4gpu.lock /tmp/torch_python ...`.
Use `--pack-hf DIRECTORY PREFIX` to quantize a local Llama-3 checkpoint on CPU.
"""

import argparse
from contextlib import ExitStack, contextmanager
import ctypes
from dataclasses import dataclass
from datetime import timedelta
import gc
import json
import math
import mmap
import os
import struct
import sys
import tempfile
import time
from pathlib import Path

import torch
from torch.nn import functional as F
import torch.distributed as dist
import torch.multiprocessing as mp

WORLD = 4
NCCL_SUM = 0
NCCL_F32 = 7
NCCL_BF16 = 9
GIB = 1 << 30


@dataclass(frozen=True)
class Shape:
    layers: int = 80
    width: int = 8192
    heads: int = 64
    kv_heads: int = 8
    head_dim: int = 128
    ffn: int = 28672
    vocab: int = 128256


def configure_torch():
    torch.set_num_threads(1)
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    torch.backends.cuda.matmul.allow_bf16_reduced_precision_reduction = False


class NcclId(ctypes.Structure):
    _fields_ = [("internal", ctypes.c_uint8 * 128)]


class Nccl:
    """Use Gloo only to exchange the ID and coordinate ranks on the host."""

    def __init__(self, rank, path):
        pointer = ctypes.c_void_p
        self.lib = ctypes.CDLL(path)
        self.lib.ncclGetVersion.argtypes = [ctypes.POINTER(ctypes.c_int)]
        self.lib.ncclGetUniqueId.argtypes = [ctypes.POINTER(NcclId)]
        self.lib.ncclCommInitRank.argtypes = [ctypes.POINTER(pointer), ctypes.c_int, NcclId, ctypes.c_int]
        self.lib.ncclCommDestroy.argtypes = [pointer]
        self.lib.ncclCommAbort.argtypes = [pointer]
        self.lib.ncclAllReduce.argtypes = [pointer, pointer, ctypes.c_size_t, ctypes.c_int, ctypes.c_int, pointer, pointer]
        self.lib.ncclAllGather.argtypes = [pointer, pointer, ctypes.c_size_t, ctypes.c_int, pointer, pointer]
        self.lib.ncclGetErrorString.argtypes = [ctypes.c_int]
        self.lib.ncclGetErrorString.restype = ctypes.c_char_p
        version = ctypes.c_int()
        self.check(self.lib.ncclGetVersion(ctypes.byref(version)), "ncclGetVersion")
        self.version = version.value
        uid = NcclId()
        if rank == 0:
            self.check(self.lib.ncclGetUniqueId(ctypes.byref(uid)), "ncclGetUniqueId")
        message = [bytes(uid.internal)]
        dist.broadcast_object_list(message, src=0)
        self.comm = pointer()
        self.check(self.lib.ncclCommInitRank(ctypes.byref(self.comm), WORLD, NcclId.from_buffer_copy(message[0]), rank),
                   "ncclCommInitRank")

    def check(self, result, operation):
        if result:
            message = self.lib.ncclGetErrorString(result).decode()
            raise RuntimeError(f"{operation} failed ({result}): {message}")

    def sum(self, data):
        stream = torch.cuda.current_stream().cuda_stream
        ptr = data.data_ptr()
        self.check(self.lib.ncclAllReduce(ptr, ptr, data.numel(), NCCL_BF16, NCCL_SUM, self.comm, stream),
                   "ncclAllReduce")

    def gather(self, local, output):
        stream = torch.cuda.current_stream().cuda_stream
        self.check(self.lib.ncclAllGather(local.data_ptr(), output.data_ptr(), local.numel(), NCCL_F32,
                                         self.comm, stream), "ncclAllGather")

    def close(self, healthy):
        if healthy:
            self.check(self.lib.ncclCommDestroy(self.comm), "ncclCommDestroy")
        else:
            self.lib.ncclCommAbort(self.comm)


class GpuProfile:
    """Use untimed profiler steps to avoid event-record overhead in latency."""

    def __init__(self):
        self.events = {name: [] for name in ("step", "allreduce", "other_nccl")}

    def measure(self, name, fn, *args):
        start, stop = torch.cuda.Event(enable_timing=True), torch.cuda.Event(enable_timing=True)
        start.record()
        result = fn(*args)
        stop.record()
        self.events[name].append((start, stop))
        return result

    def metrics(self):
        torch.cuda.synchronize()
        steps = len(self.events["step"])
        result = {name + "_ms": sum(a.elapsed_time(b) for a, b in events) / steps
                  for name, events in self.events.items()}
        result["noncollective_ms"] = result["step_ms"] - result["allreduce_ms"] - result["other_nccl_ms"]
        return result


def rms_norm(x, gain):
    return F.rms_norm(x, (x.shape[-1],), gain, 1e-5)


def rope(x, cos, sin):
    first, second = x.float().chunk(2, dim=-1)
    return torch.cat((first * cos - second * sin, second * cos + first * sin), dim=-1).to(x.dtype)


def weight(rows, cols, generator, device):
    bound = 1 / (cols ** 0.5)
    return torch.empty((rows, cols), device=device, dtype=torch.bfloat16).uniform_(-bound, bound, generator=generator)


class Block:
    def __init__(self, shape, generator, device):
        self.q_size = shape.heads * shape.head_dim // WORLD
        self.kv_size = shape.kv_heads * shape.head_dim // WORLD
        self.qkv = weight(self.q_size + 2 * self.kv_size, shape.width, generator, device)
        self.out = weight(shape.width, self.q_size, generator, device)
        self.gate_up = weight(2 * shape.ffn // WORLD, shape.width, generator, device)
        self.down = weight(shape.width, shape.ffn // WORLD, generator, device)
        self.attn_norm = torch.ones(shape.width, device=device, dtype=torch.bfloat16)
        self.ffn_norm = torch.ones_like(self.attn_norm)

    def decode(self, x, k_mem, v_mem, pos, cos, sin, head_dim, sum_partial, profile):
        batch = x.shape[0]
        qkv = F.linear(rms_norm(x, self.attn_norm), self.qkv)
        q, k, v = [part.reshape(batch, -1, 1, head_dim)
                   for part in qkv.split((self.q_size, self.kv_size, self.kv_size), dim=-1)]
        q, k = rope(q, cos, sin), rope(k, cos, sin)
        end = pos + 1
        k_mem[:, :, pos:end].copy_(k)
        v_mem[:, :, pos:end].copy_(v)
        attn = F.scaled_dot_product_attention(q, k_mem[:, :, :end], v_mem[:, :, :end], enable_gqa=True)
        out = F.linear(attn.reshape(batch, self.q_size), self.out)
        if profile is None:
            sum_partial(out)
        else:
            profile.measure("allreduce", sum_partial, out)
        x = x + out
        gate, up = F.linear(rms_norm(x, self.ffn_norm), self.gate_up).chunk(2, dim=-1)
        out = F.linear((F.silu(gate.float()) * up.float()).to(gate.dtype), self.down)
        if profile is None:
            sum_partial(out)
        else:
            profile.measure("allreduce", sum_partial, out)
        return x + out


class Model:
    def __init__(self, shape, rank, device, comm):
        self.shape = shape
        self.rank = rank
        self.comm = comm
        self.device = device
        self.local_vocab = shape.vocab // WORLD
        self.generator = torch.Generator(device).manual_seed(1500 + rank)
        self.layers = [Block(shape, self.generator, device) for _ in range(shape.layers)]
        self.embed = weight(self.local_vocab, shape.width, self.generator, device)
        self.head = weight(self.local_vocab, shape.width, self.generator, device)
        self.final_norm = torch.ones(shape.width, device=device, dtype=torch.bfloat16)
        self.inverse_freq = 500000 ** (-torch.arange(0, shape.head_dim, 2, device=device, dtype=torch.float32) / shape.head_dim)

    def cache(self, batch, size, context):
        shape = (len(self.layers), batch, self.shape.kv_heads // WORLD, size, self.shape.head_dim)
        k = torch.empty(shape, device=self.device, dtype=torch.bfloat16)
        v = torch.empty_like(k)
        # Fill history outside the timed region. Future slots are written by decode.
        k[..., :context, :].fill_(1 / 64)
        v[..., :context, :].fill_(-1 / 64)
        return k, v

    def step(self, token, pos, cache, rope_table, local_candidates, all_candidates, profile=None):
        local_id = token - self.rank * self.local_vocab
        owns = (0 <= local_id) & (local_id < self.local_vocab)
        x = self.embed[local_id.clamp(0, self.local_vocab - 1)] * owns.unsqueeze(1)
        if profile is None:
            self.comm.sum(x)
        else:
            profile.measure("other_nccl", self.comm.sum, x)
        cos, sin = rope_table[pos]
        for i, block in enumerate(self.layers):
            x = block.decode(x, cache[0][i], cache[1][i], pos, cos, sin, self.shape.head_dim, self.comm.sum, profile)
        logits = F.linear(rms_norm(x, self.final_norm), self.head)
        score, index = logits.max(dim=-1)
        local_candidates[:, 0].copy_(score)
        local_candidates[:, 1].copy_(index + self.rank * self.local_vocab)
        if profile is None:
            self.comm.gather(local_candidates, all_candidates)
        else:
            profile.measure("other_nccl", self.comm.gather, local_candidates, all_candidates)
        rank = all_candidates[:, :, 0].argmax(dim=0, keepdim=True)
        return all_candidates[:, :, 1].gather(0, rank).squeeze(0).long()


def bench_point(model, batch, context, args):
    device = model.device
    torch.cuda.reset_peak_memory_stats()
    begin_pos = context
    capacity = begin_pos + max(args.warmup, args.steps, args.profile_steps)
    start_token = (torch.arange(batch, device=device) + 1) % model.shape.vocab
    frequency = torch.outer(torch.arange(capacity, device=device, dtype=torch.float32), model.inverse_freq)
    rope_table = list(zip(frequency.cos().unbind(), frequency.sin().unbind()))
    local = torch.empty((batch, 2), device=device, dtype=torch.float32)
    gathered = torch.empty((WORLD, batch, 2), device=device, dtype=torch.float32)
    cache = model.cache(batch, capacity, context)
    torch.cuda.synchronize()
    return start_token, rope_table, local, gathered, cache


def oom_message(error):
    return str(error).splitlines()[0]


def run_point(model, batch, context, args):
    # Coordinate OOMs before entering any collective, including asymmetric OOMs.
    error = None
    try:
        buffers = bench_point(model, batch, context, args)
    except torch.OutOfMemoryError as exc:
        error = oom_message(exc)
    errors = [None] * WORLD
    dist.all_gather_object(errors, error)
    if any(errors):
        return {"status": "oom", "rank_errors": errors}

    start_token, rope_table, local, gathered, cache = buffers
    begin_pos = context
    token = start_token
    for pos in range(begin_pos, begin_pos + args.warmup):
        token = model.step(token, pos, cache, rope_table, local, gathered)
    torch.cuda.synchronize()
    dist.barrier()
    start = time.perf_counter()
    token = start_token
    for pos in range(begin_pos, begin_pos + args.steps):
        token = model.step(token, pos, cache, rope_table, local, gathered)
    torch.cuda.synchronize()
    latency_ms = (time.perf_counter() - start) * 1000 / args.steps
    terminal_tokens = token.tolist()

    profile = GpuProfile()
    token = start_token
    for pos in range(begin_pos, begin_pos + args.profile_steps):
        token = profile.measure("step", model.step, token, pos, cache, rope_table, local, gathered, profile)
    free, total = torch.cuda.mem_get_info()
    rank_metrics = {"latency_ms": latency_ms,
                    "peak_allocated_gib": torch.cuda.max_memory_allocated() / GIB,
                    "peak_reserved_gib": torch.cuda.max_memory_reserved() / GIB,
                    "device_used_gib": (total - free) / GIB,
                    "terminal_tokens": terminal_tokens,
                    **profile.metrics()}
    ranks = [None] * WORLD
    dist.all_gather_object(ranks, rank_metrics)
    if any(r["terminal_tokens"] != terminal_tokens for r in ranks):
        raise RuntimeError("TP ranks produced different token sequences at the end of decode")
    critical = max(ranks, key=lambda item: item["latency_ms"])
    return {"status": "ok", "ms_per_decode_step": critical["latency_ms"],
            "tokens_per_second": 1000 * batch / critical["latency_ms"],
            "allreduce_ms_per_step": critical["allreduce_ms"],
            "other_nccl_ms_per_step": critical["other_nccl_ms"],
            "noncollective_ms_per_step": critical["noncollective_ms"], "ranks": ranks}


@torch.inference_mode()
def worker(rank, args):
    configure_torch()
    torch.cuda.set_device(rank)
    dist.init_process_group("gloo", rank=rank, world_size=WORLD, timeout=timedelta(minutes=3),
                            init_method=f"file://{args.rendezvous}")
    healthy = False
    comm = None
    try:
        comm = Nccl(rank, args.nccl)
        shape = REFERENCE_SHAPE if args.smoke else Shape()
        if rank == 0:
            print(json.dumps({"torch": torch.__version__, "nccl": comm.version, "shape": vars(shape),
                              "dtype": "bf16", "weights": "synthetic", "kv_history": "synthetic",
                              "timed_steps": args.steps, "profile_steps": args.profile_steps}), flush=True)
        error = None
        try:
            model = Model(shape, rank, torch.device("cuda", rank), comm)
            torch.cuda.synchronize()
        except torch.OutOfMemoryError as exc:
            error = oom_message(exc)
        errors = [None] * WORLD
        dist.all_gather_object(errors, error)
        for batch in args.batch:
            for context in args.context:
                if any(errors):
                    result = {"status": "oom", "phase": "weights", "rank_errors": errors}
                else:
                    result = run_point(model, batch, context, args)
                if rank == 0:
                    print(json.dumps({"batch": batch, "context": context, **result}), flush=True)
                gc.collect()
                torch.cuda.empty_cache()
        healthy = True
    finally:
        if comm is not None:
            comm.close(healthy)
        dist.destroy_process_group()



REFERENCE_SHAPE = Shape(4, 1024, 16, 4, 64, 2816, 1024)
# Wave 6: the engine's "scaled8" model (eight KV heads, FFN 3072) that also shards over TP = 8.
REFERENCE_SHAPES = {"scaled": REFERENCE_SHAPE, "scaled8": Shape(4, 1024, 16, 8, 64, 3072, 1024)}
REFERENCE_STEPS = 10


def fixture_weights(rows, cols, seed, scale, device):
    """Decode per-word hashed nibbles directly in logical, unsharded order."""
    mask = (1 << 32) - 1
    row = torch.arange(rows, device=device, dtype=torch.int64).view(-1, 1)
    col = torch.arange(cols, device=device, dtype=torch.int64).view(1, -1)
    word = seed ^ ((row * 0x9E3779B9) & mask) ^ (((col // 8) * 0x85EBCA6B) & mask)
    word = ((word ^ (word >> 16)) * 0x7FEB352D) & mask
    word = ((word ^ (word >> 15)) * 0x846CA68B) & mask
    word = word ^ (word >> 16)
    q = (word >> (4 * (col % 8))) & 15
    return ((q - 8) * scale).to(torch.bfloat16)


def reference_norm(x):
    wide = x.float()
    return (wide * (wide.square().mean(dim=-1, keepdim=True) + 1e-5).rsqrt()).to(torch.bfloat16)


@torch.inference_mode()
def write_reference(path, shape_name="scaled"):
    """Run the complete 1-GPU reference without TP collectives or W4 kernels."""
    configure_torch()
    device = torch.device("cuda", 0)
    shape = REFERENCE_SHAPES[shape_name]
    embed = fixture_weights(shape.vocab, shape.width, 101, 1 / 64, device)
    head = fixture_weights(shape.vocab, shape.width, 102, 1 / 1024, device)
    kv_size = shape.kv_heads * shape.head_dim
    matrices = [(shape.width, shape.width), (kv_size, shape.width), (kv_size, shape.width),
                (shape.width, shape.width), (shape.ffn, shape.width), (shape.ffn, shape.width),
                (shape.width, shape.ffn)]
    weights = [[fixture_weights(n, k, 1000 + 7 * layer + index, 1 / 512, device)
                for index, (n, k) in enumerate(matrices)] for layer in range(shape.layers)]
    keys = torch.empty((shape.layers, shape.kv_heads, REFERENCE_STEPS, shape.head_dim), device=device,
                       dtype=torch.bfloat16)
    values = torch.empty_like(keys)
    inverse = 500000 ** (-torch.arange(0, shape.head_dim, 2, device=device, dtype=torch.float32) / shape.head_dim)
    token = torch.ones((1,), device=device, dtype=torch.long)
    lines = []
    for pos in range(REFERENCE_STEPS):
        cos, sin = (pos * inverse).cos(), (pos * inverse).sin()
        x = embed[token]
        residual = x
        for layer, (wq, wk, wv, wo, wg, wu, wd) in enumerate(weights):
            norm = reference_norm(residual)
            query = rope(F.linear(norm, wq).reshape(shape.kv_heads, -1, shape.head_dim), cos, sin)
            key = rope(F.linear(norm, wk).reshape(shape.kv_heads, shape.head_dim), cos, sin)
            value = F.linear(norm, wv).reshape(shape.kv_heads, shape.head_dim)
            keys[layer, :, pos].copy_(key)
            values[layer, :, pos].copy_(value)
            scores = query.float() @ keys[layer, :, :pos + 1].transpose(1, 2).float()
            probabilities = (scores * shape.head_dim ** -0.5).softmax(dim=-1)
            attn = probabilities @ values[layer, :, :pos + 1].float()
            out = F.linear(attn.reshape(1, shape.width).to(torch.bfloat16), wo)
            # Fused residual RMSNorm normalizes the wide sum and stores a BF16 copy.
            residual = x.float() + out.float()
            x = residual.to(torch.bfloat16)
            norm = reference_norm(residual)
            gate = F.linear(norm, wg).float()
            up = F.linear(norm, wu).float()
            out = F.linear((F.silu(gate) * up).to(torch.bfloat16), wd)
            residual = x.float() + out.float()
            x = residual.to(torch.bfloat16)
        logits = F.linear(reference_norm(residual), head)
        token = logits.argmax(dim=-1)
        lines.append("\t".join([str(pos), str(token.item()), *[format(v, ".9g") for v in logits[0].tolist()]]))
    Path(path).write_text("\n".join(lines) + "\n", encoding="ascii")
    print(f"PYTORCH_TP1_REFERENCE PASS torch={torch.__version__} steps={REFERENCE_STEPS}")


def read_trace(path):
    lines = Path(path).read_text(encoding="ascii").splitlines()
    if len(lines) != REFERENCE_STEPS:
        raise ValueError(f"{path}: expected {REFERENCE_STEPS} rows, got {len(lines)}")
    result = []
    for expected_step, line in enumerate(lines):
        step, token, *values = line.split("\t")
        if int(step) != expected_step or not 0 <= int(token) < REFERENCE_SHAPE.vocab:
            raise ValueError(f"{path} has invalid metadata for step {expected_step}")
        logits = tuple(map(float, values))
        if len(logits) != REFERENCE_SHAPE.vocab or not all(map(math.isfinite, logits)):
            raise ValueError(f"{path} has an invalid logit vector at step {step}")
        result.append((int(token), logits))
    return result


def compare_traces(ref, actual):
    expected = read_trace(ref)
    measured = read_trace(actual)
    matches = True
    print("step\tmax_abs_diff\tref_token\talien_token")
    for step, ((rtoken, rlogits), (atoken, alogits)) in enumerate(zip(expected, measured)):
        err = max(abs(rel - act) for rel, act in zip(rlogits, alogits))
        matches &= err < 5e-3 and rtoken == atoken
        print(f"{step}\t{err:.9g}\t{rtoken}\t{atoken}")
    print("LLAMA3_TP4_PYTORCH_PARITY " + ("PASS" if matches else "FAIL"))
    return 0 if matches else 1

GROUP = 128
SHARD_MAGIC = 0x3154334C
SAFETENSOR_DTYPES = {"F32": (torch.float32, 4), "F16": (torch.float16, 2), "BF16": (torch.bfloat16, 2)}


class HfCheckpoint:
    """Read local safetensors, mapping each input matrix without materializing it."""

    def __init__(self, directory):
        self.directory = Path(directory)
        index = self.directory / "model.safetensors.index.json"
        self.weight_map = None
        if index.is_file():
            self.weight_map = json.loads(index.read_text(encoding="utf-8"))["weight_map"]
        self.headers = {}

    def _header(self, path):
        if path not in self.headers:
            with path.open("rb") as stream:
                size_bytes = stream.read(8)
                size = int.from_bytes(size_bytes, "little")
                file_size = os.fstat(stream.fileno()).st_size
                if not 0 < size <= 100_000_000 or 8 + size > file_size:
                    raise ValueError(f"invalid safetensors header in {path}")
                metadata = json.loads(stream.read(size))
                self.headers[path] = (metadata, 8 + size, file_size)
        return self.headers[path]

    def _path(self, name):
        if self.weight_map is None:
            return self.directory / "model.safetensors"
        filename = self.weight_map.get(name)
        if filename is None:
            raise KeyError(name)
        if Path(filename).name != filename or not filename.endswith(".safetensors"):
            raise ValueError(f"invalid safetensors shard filename for {name}")
        return self.directory / filename

    def contains(self, name):
        return name in self.weight_map if self.weight_map is not None else name in self._header(self._path(name))[0]

    @contextmanager
    def tensor(self, name, shape):
        path = self._path(name)
        metadata, offset, file_size = self._header(path)
        entry = metadata[name]
        if tuple(entry["shape"]) != shape or entry["dtype"] not in SAFETENSOR_DTYPES:
            raise ValueError(f"{name} must be float16, bfloat16 or float32 with shape {shape}")
        dtype, item_size = SAFETENSOR_DTYPES[entry["dtype"]]
        begin, end = entry["data_offsets"]
        count = math.prod(shape)
        if not (0 <= begin < end <= file_size - offset and end - begin == count * item_size):
            raise ValueError(f"invalid safetensors byte range for {name}")
        with path.open("rb") as stream, mmap.mmap(stream.fileno(), length=0, access=mmap.ACCESS_COPY) as mapped:
            # ACCESS_COPY gives torch a writable buffer while protecting the source file.
            # Callers consume the view inside this context, including strided column shards.
            yield torch.frombuffer(mapped, dtype=dtype, count=count, offset=offset + begin).view(shape)


def hf_shape(checkpoint):
    config = json.loads((checkpoint.directory / "config.json").read_text(encoding="utf-8"))
    layers, width, heads, kv_heads, ffn, vocab = (
        config[key] for key in ("num_hidden_layers", "hidden_size", "num_attention_heads", "num_key_value_heads",
                                "intermediate_size", "vocab_size")
    )
    if not all(type(value) is int and value > 0 for value in (layers, width, heads, kv_heads, ffn, vocab)):
        raise ValueError("invalid Llama-3 dimensions in config.json")
    shape = Shape(layers, width, heads, kv_heads, width // heads, ffn, vocab)
    if shape not in (Shape(), REFERENCE_SHAPE) or config.get("head_dim", shape.head_dim) != shape.head_dim:
        raise ValueError(f"unsupported Llama-3 dimensions {shape}")
    if (config.get("model_type") != "llama" or config.get("hidden_act", "silu") != "silu"
            or config.get("rms_norm_eps", 1e-5) != 1e-5 or config.get("rope_theta", 10000) != 500000
            or config.get("rope_scaling") is not None or config.get("rope_parameters") is not None
            or config.get("attention_bias", False) or config.get("mlp_bias", False)):
        raise ValueError("conversion requires Llama-3 SiLU, RMS epsilon 1e-5, unscaled RoPE theta 500000 and no bias")
    return shape, config.get("tie_word_embeddings", False)


def write_quantized_weights(output, matrix):
    rows, cols = matrix.shape
    groups = (cols + GROUP - 1) // GROUP
    scales = torch.empty((rows, groups), dtype=torch.float32)
    # Bound scratch space even for the very large embedding and LM head matrices.
    for start in range(0, rows, 256):
        wide = matrix[start:start + 256].float()
        if not torch.isfinite(wide).all():
            raise ValueError("nonfinite checkpoint weight")
        padded = F.pad(wide, (0, groups * GROUP - cols)) if cols % GROUP else wide
        grouped = padded.view(wide.shape[0], groups, GROUP)
        scale = grouped.abs().amax(dim=-1).div_(7)
        scale.masked_fill_(scale == 0, 1.0)
        scales[start:start + wide.shape[0]].copy_(scale)
        codes = grouped.div(scale.unsqueeze(-1)).round_().clamp_(-7, 7).add_(8).to(torch.uint8)
        codes = codes.view(wide.shape[0], -1)[:, :cols]
        packed = codes[:, 0::2] | (codes[:, 1::2] << 4)
        output.write(packed.numpy().tobytes())
    output.write(scales.numpy().tobytes())


def write_hf_matrix(checkpoint, outputs, name, full_shape, split_dim=0):
    with checkpoint.tensor(name, full_shape) as matrix:
        for output, shard in zip(outputs, matrix.chunk(WORLD, dim=split_dim)):
            write_quantized_weights(output, shard)


def write_hf_norm(checkpoint, outputs, name, width):
    with checkpoint.tensor(name, (width,)) as tensor:
        gain = tensor.to(torch.bfloat16)
        if not torch.isfinite(gain).all():
            raise ValueError(f"nonfinite RMS gain {name}")
        data = gain.view(torch.uint16).numpy().tobytes()
        for output in outputs:
            output.write(data)


def write_hf_weights(checkpoint, outputs, shape, tied):
    width, ffn = shape.width, shape.ffn
    kv = shape.kv_heads * shape.head_dim
    vocab_matrix = (shape.vocab, width)
    embedding = "model.embed_tokens.weight"
    write_hf_matrix(checkpoint, outputs, embedding, vocab_matrix)
    for index in range(shape.layers):
        layer = f"model.layers.{index}."
        for suffix in ("input_layernorm.weight", "post_attention_layernorm.weight"):
            write_hf_norm(checkpoint, outputs, layer + suffix, width)
        projections = [("self_attn.q_proj", (width, width), 0), ("self_attn.k_proj", (kv, width), 0),
                       ("self_attn.v_proj", (kv, width), 0), ("self_attn.o_proj", (width, width), 1),
                       ("mlp.gate_proj", (ffn, width), 0), ("mlp.up_proj", (ffn, width), 0),
                       ("mlp.down_proj", (width, ffn), 1)]
        for suffix, matrix_shape, split_dim in projections:
            write_hf_matrix(checkpoint, outputs, layer + suffix + ".weight", matrix_shape, split_dim)
    write_hf_norm(checkpoint, outputs, "model.norm.weight", width)
    head = "lm_head.weight"
    if tied and not checkpoint.contains(head):
        head = embedding
    write_hf_matrix(checkpoint, outputs, head, vocab_matrix)


def pack_hf_checkpoint(directory, prefix):
    """Quantize TP4 CPU shards without overwriting existing output files."""
    if sys.byteorder != "little":
        raise ValueError("checkpoint packing requires a little-endian host")
    torch.set_num_threads(min(8, os.cpu_count() or 1))
    checkpoint = HfCheckpoint(directory)
    shape, tied = hf_shape(checkpoint)
    prefix = Path(prefix).absolute()
    if any(char.isspace() for char in str(prefix)):
        raise ValueError("output prefix cannot contain whitespace in the Alien runtime protocol")
    targets = [Path(f"{prefix}.{rank}.bin") for rank in range(WORLD)]
    for target in targets:
        if target.exists() or target.is_symlink():
            raise FileExistsError(target)
    with tempfile.TemporaryDirectory(dir=prefix.parent, prefix=".alien-tp4-pack-") as temporary:
        staged = [Path(temporary, f"{rank}.bin") for rank in range(WORLD)]
        with ExitStack() as stack:
            outputs = [stack.enter_context(path.open("wb")) for path in staged]
            for rank, output in enumerate(outputs):
                os.fchmod(output.fileno(), 0o600)
                output.write(struct.pack("<10I", SHARD_MAGIC, 1, rank, WORLD, shape.layers, shape.width,
                                         shape.heads, shape.kv_heads, shape.ffn, shape.vocab))
            write_hf_weights(checkpoint, outputs, shape, tied)
        published = []
        try:
            for source, target in zip(staged, targets):
                # A hard link publishes only completed shards and fails on an existing target.
                os.link(source, target)
                published.append(target)
        except OSError:
            for target in published:
                target.unlink()
            raise
    print(f"LLAMA3_TP4_HF_PACK PASS prefix={prefix}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--reference", metavar="OUTPUT_TSV", help="write the independent small-model TP=1 trace")
    mode.add_argument("--compare", nargs=2, metavar=("REFERENCE_TSV", "ALIEN_TSV"), help="check full logit and token parity")
    mode.add_argument("--pack-hf", nargs=2, metavar=("CHECKPOINT_DIR", "OUTPUT_PREFIX"),
                      help="convert a local Hugging Face Llama-3 safetensors checkpoint to Alien TP4 W4")
    parser.add_argument("--nccl", default="/tmp/cuda_libs/libnccl.so.2.10.3")
    parser.add_argument("--batch", type=int, nargs="+", default=[1, 4, 16])
    parser.add_argument("--context", type=int, nargs="+", default=[512, 2048])
    parser.add_argument("--steps", type=int, default=10)
    parser.add_argument("--warmup", type=int, default=2)
    parser.add_argument("--profile-steps", type=int, default=2)
    parser.add_argument("--smoke", action="store_true", help="use four scaled layers")
    parser.add_argument("--shape", choices=sorted(REFERENCE_SHAPES), default="scaled",
                        help="reference model geometry for --reference (scaled8 shards over TP = 8)")
    args = parser.parse_args()
    if args.pack_hf is not None:
        try:
            pack_hf_checkpoint(*args.pack_hf)
        except (KeyError, OSError, TypeError, ValueError) as exc:
            parser.exit(1, f"checkpoint conversion failed: {exc}\n")
        return 0
    if args.reference is not None:
        write_reference(args.reference, args.shape)
        return 0
    if args.compare is not None:
        return compare_traces(*args.compare)
    if min(args.batch + args.context + [args.steps, args.profile_steps]) < 1 or args.warmup < 0:
        parser.error("batch, context and measured step counts must be positive, with nonnegative warmup")
    with tempfile.TemporaryDirectory(prefix="llama3-tp4-pytorch-") as temp:
        args.rendezvous = os.path.join(temp, "rendezvous")
        mp.spawn(worker, args=(args,), nprocs=WORLD, join=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
