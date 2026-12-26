#!/usr/bin/env python3
"""
Gate A Certification Suite for AlienServe-Scale (v6 Section 8.1).

Python is restricted strictly to the external PyTorch / transformers / safetensors
oracle boundary, C-ABI ctypes binding checks, and HTTP/SSE fault-injection and soak
verification against the compiled Pure-Alien server binary.

Suites (--suite, comma-separated or repeated):
  smoke            Frozen legacy ABI + TP=2 Qwen3-8B quick parity + /health & /metrics
  parity_8b        Qwen3-8B BF16 TP=1 & TP=2 (mb=2 on/off): spec cosine thresholds vs PyTorch FP32
                   truth, accuracy >= PyTorch BF16 over an 8-prompt x 9-position panel, 32-position
                   greedy agreement (mismatch only at certified BF16 ties), padded buckets B=3/B=33
  parity_32b       Qwen3-32B BF16 TP=2 (same gates), TP=1 GQA-8 prefill regression, B=24->48,
                   mb=2 on/off, uncapped KV capacity at --gpu-mem-util 0.90
  awq_32b          Qwen3-32B-AWQ TP=2 exact 0.000000 dequant across ALL 4 projections
                   (0=qkv, 1=o, 2=gate_up, 3=down) on ALL ranks, production GEMM parity vs FP32
                   matmul (GEMV/Marlin V4/dequant+cuBLASLt, M=1,16,32,64,384,385, layers 0 & L/2),
                   cross-M top-1, negative FP8 / F32-scale / OOB-scale / non-FP16-exact BF16 scale
  routing_perturb  Bit-exact inter-rank parity across AUTO/P2P/HOST/DMA/no-P2P/no-DMA-qual,
                   chunked prefill (num_logits_rows==0), exact AsTpInfo routing assertions,
                   ALIEN_SERVE_TEST_JITTER_US=500 across all transports, padded buckets,
                   eager M=33 (M_eff=48) after dirtying padding rows, duplicate
                   logits_tok_idx with num_logits_rows > num_tokens (1->2 in graph),
                   seeded next_logits_gen across 2^31 and 2^32
  sampler_abi      Unified finite sampler + 2D vocab gather (rank 0 & rank 1) + Philox
                   determinism + negative descriptor/ABI checks (-7, -8, -10, -12, -13,
                   -14, -15, raw int64 FFI overflow 4294967298, invalid gpu_mem_util,
                   AsTpConfig.struct_size, forced P2P/DMA fail-closed, RoPE overflow,
                   CLI --tp 4 exit 2)
  soak             Live HTTP/SSE server soak under c=1..32 mixed prompt lengths, radix
                   eviction pressure, mid-stream aborts, zero false -15, 100% HTTP 200,
                   exact KV conservation
  llama70b_smoke   (stretch) Llama-3.1-70B-Instruct-AWQ TP=2 creation, uncapped KV capacity,
                   prefill + 8-step decode mismatch_bits == 0 && nonfinite_count == 0, coherent text
  sanitizer        compute-sanitizer memcheck + racecheck (0 errors / 0 hazards) on TP=2 Qwen3-8B
                   covering eager PeerDMA prefill, P2PFused, PeerDMA mb=2, PeerDMA single,
                   HostFused, StagedHostDMA, stochastic sampler tail and clear_seq_slot
  fault_injection  Split fault-injection certification:
                   (1) Collective timeout (ALIEN_SERVE_TP_TIMEOUT_MS=200,
                       ALIEN_SERVE_TP_HOST_DEADLINE_MS=1000,
                       ALIEN_SERVE_TEST_STALL_RANK1_MS=400): bounded drain < 500 ms,
                       lock-free /health HTTP 503 poisoned=true, pre-header HTTP 503,
                       active SSE terminal error frame WITHOUT [DONE]
                   (2) Non-collective GPU stall (ALIEN_SERVE_TP_TIMEOUT_MS=200,
                       ALIEN_SERVE_TP_HOST_DEADLINE_MS=600,
                       ALIEN_SERVE_TEST_HANG_MS=3000): child exits non-zero (_exit(1))
                       within < 1,500 ms
  all              Run every suite above in sequence
"""
import argparse
import asyncio
import ctypes
import hashlib
import json
import math
import os
import random
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import threading
import time
import urllib.error
import urllib.request
from pathlib import Path

import aiohttp
import numpy as np
import torch
from safetensors import safe_open
from safetensors.torch import save_file as save_safetensors
from transformers import AutoModelForCausalLM, AutoTokenizer

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

# ============================================================================
# Frozen C-ABI & Additive TP=2 Constants (alien_serve_cuda.h)
# ============================================================================
AS_MAX_BATCH = 256
AS_MAX_TOKENS = 4096
AS_BLOCK_SIZE = 16
AS_MAX_BLOCKS_PER_SEQ = 2560
AS_MAX_BLOCK_DELTAS = 8192
AS_PIPELINE_SLOTS = 2
AS_SPEC_MAX_K = 8

AS_QUANT_BF16 = 0
AS_QUANT_AWQ_INT4 = 1
AS_QUANT_FP8_E4M3 = 2

AS_TP_ABI_VERSION = 1
AS_TP_MAX_RANKS = 8
AS_TP_MAX_FUSED_ROWS = 64

AS_TP_TRANSPORT_AUTO = 0
AS_TP_TRANSPORT_P2P = 1
AS_TP_TRANSPORT_HOST = 2
AS_TP_TRANSPORT_DMA = 3

AS_TP_GRAPH_NONE = 0
AS_TP_GRAPH_FUSED_PER_RANK = 1
AS_TP_GRAPH_MB2_PER_RANK = 2
AS_TP_GRAPH_DMA_SINGLE_PER_RANK = 3

AS_TP_SCHED_NONE = 0
AS_TP_SCHED_FUSED = 1
AS_TP_SCHED_DMA_SINGLE = 2
AS_TP_SCHED_DMA_MB2 = 3
AS_TP_SCHED_HOST_DMA = 4

AS_ARCH_LLAMA3 = 0
AS_ARCH_QWEN3 = 1

DEFAULT_ROOT = os.environ.get(
    "ALIEN_ROOT",
    os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..")),
)
DEFAULT_MODELS_DIR = os.environ.get("ALIEN_SERVE_MODELS", os.path.join(DEFAULT_ROOT, "models"))
DEFAULT_BIN = os.environ.get(
    "ALIEN_SERVE_BIN",
    os.path.join(DEFAULT_ROOT, "ext", "ml", "serve", "build", "alien-serve-stripped"),
)
DEFAULT_SO = os.environ.get(
    "ALIEN_SERVE_SO",
    os.path.join(DEFAULT_ROOT, "ext", "ml", "serve", "build", "libalien_serve_cuda.so"),
)
DEFAULT_CUDA_HOME = os.environ.get("CUDA_HOME", "/usr/local/cuda")


# ============================================================================
# C-ABI ctypes Struct Definitions (Exact Match with alien_serve_cuda.h)
# ============================================================================
class AsModelInfo(ctypes.Structure):
    _fields_ = [
        ("arch", ctypes.c_int32),
        ("quant_mode", ctypes.c_int32),
        ("hidden_size", ctypes.c_int32),
        ("intermediate_size", ctypes.c_int32),
        ("num_hidden_layers", ctypes.c_int32),
        ("num_attention_heads", ctypes.c_int32),
        ("num_kv_heads", ctypes.c_int32),
        ("head_dim", ctypes.c_int32),
        ("vocab_size", ctypes.c_int32),
        ("max_position_emb", ctypes.c_int32),
        ("num_kv_blocks", ctypes.c_int32),
        ("kv_capacity_tokens", ctypes.c_int32),
        ("has_qk_norm", ctypes.c_int32),
        ("eos_ids", ctypes.c_int32 * 4),
        ("num_eos_ids", ctypes.c_int32),
        ("rms_norm_eps", ctypes.c_float),
        ("rope_theta", ctypes.c_float),
        ("weight_bytes", ctypes.c_int64),
        ("kv_cache_bytes", ctypes.c_int64),
        ("scratch_bytes", ctypes.c_int64),
        ("load_time_ms", ctypes.c_double),
        ("graph_capture_ms", ctypes.c_double),
    ]


class AsBlockDelta(ctypes.Structure):
    _fields_ = [
        ("seq_slot", ctypes.c_int32),
        ("logical_block", ctypes.c_int32),
        ("physical_block", ctypes.c_int32),
    ]


class AsFsmBind(ctypes.Structure):
    _fields_ = [
        ("seq_slot", ctypes.c_int16),
        ("schema_id", ctypes.c_int16),
        ("init_state", ctypes.c_int32),
    ]


class AsStepDesc(ctypes.Structure):
    _fields_ = [
        ("slot", ctypes.c_int32),
        ("is_pure_decode", ctypes.c_int32),
        ("num_tokens", ctypes.c_int32),
        ("num_decode_rows", ctypes.c_int32),
        ("num_prefill_seqs", ctypes.c_int32),
        ("num_logits_rows", ctypes.c_int32),
        ("num_block_deltas", ctypes.c_int32),
        ("max_kv_len", ctypes.c_int32),
        ("num_fsm_binds", ctypes.c_int32),
        ("fsm_active", ctypes.c_int32),
        ("spec_k", ctypes.c_int32),
        ("spec_draft_tokens", ctypes.c_int32 * AS_SPEC_MAX_K),
        ("spec_draft_probs", ctypes.c_float * AS_SPEC_MAX_K),
        ("token_ids", ctypes.c_int32 * AS_MAX_TOKENS),
        ("token_pos", ctypes.c_int32 * AS_MAX_TOKENS),
        ("token_seq_slot", ctypes.c_int32 * AS_MAX_TOKENS),
        ("token_prev_out", ctypes.c_int32 * AS_MAX_TOKENS),
        ("decode_seq_slot", ctypes.c_int32 * AS_MAX_BATCH),
        ("decode_kv_len", ctypes.c_int32 * AS_MAX_BATCH),
        ("prefill_seq_slot", ctypes.c_int32 * AS_MAX_BATCH),
        ("prefill_tok_off", ctypes.c_int32 * AS_MAX_BATCH),
        ("prefill_tok_len", ctypes.c_int32 * AS_MAX_BATCH),
        ("prefill_kv_len", ctypes.c_int32 * AS_MAX_BATCH),
        ("logits_tok_idx", ctypes.c_int32 * AS_MAX_BATCH),
        ("sample_temp", ctypes.c_float * AS_MAX_BATCH),
        ("sample_top_p", ctypes.c_float * AS_MAX_BATCH),
        ("sample_top_k", ctypes.c_int32 * AS_MAX_BATCH),
        ("sample_seed", ctypes.c_uint64 * AS_MAX_BATCH),
        ("sample_abs_pos", ctypes.c_int32 * AS_MAX_BATCH),
        ("block_deltas", AsBlockDelta * AS_MAX_BLOCK_DELTAS),
        ("fsm_binds", AsFsmBind * AS_MAX_BATCH),
    ]


class AsStepResult(ctypes.Structure):
    _fields_ = [
        ("num_outputs", ctypes.c_int32),
        ("sampled_tokens", ctypes.c_int32 * AS_MAX_BATCH),
        ("spec_accepted_cnt", ctypes.c_int32),
        ("spec_accepted_tokens", ctypes.c_int32 * (AS_SPEC_MAX_K + 1)),
    ]


class AsTpConfig(ctypes.Structure):
    _fields_ = [
        ("struct_size", ctypes.c_uint32),
        ("abi_version", ctypes.c_uint32),
        ("tp_size", ctypes.c_int32),
        ("transport_mode", ctypes.c_int32),
        ("enable_mb_overlap", ctypes.c_int32),
        ("num_device_ids", ctypes.c_int32),
        ("device_ids", ctypes.c_int32 * AS_TP_MAX_RANKS),
        ("ar_cutoff_bytes", ctypes.c_int32),
        ("timeout_ms", ctypes.c_int32),
    ]


class AsTpInfo(ctypes.Structure):
    _fields_ = [
        ("struct_size", ctypes.c_uint32),
        ("abi_version", ctypes.c_uint32),
        ("tp_size", ctypes.c_int32),
        ("requested_transport", ctypes.c_int32),
        ("active_small_transport", ctypes.c_int32),
        ("tp_graph_mode", ctypes.c_int32),
        ("mb_overlap_enabled", ctypes.c_int32),
        ("ar_cutoff_bytes", ctypes.c_int32),
        ("p2p_all_pairs", ctypes.c_int32),
        ("poisoned", ctypes.c_int32),
        ("last_step_transport", ctypes.c_int32),
        ("last_step_schedule", ctypes.c_int32),
        ("total_gpu_mem_bytes", ctypes.c_int64),
    ]


def make_tp_config(
    tp_size=2,
    transport_mode=AS_TP_TRANSPORT_AUTO,
    enable_mb_overlap=-1,
    device_ids=None,
    ar_cutoff_bytes=0,
    timeout_ms=0,
):
    cfg = AsTpConfig()
    cfg.struct_size = ctypes.sizeof(AsTpConfig)
    cfg.abi_version = AS_TP_ABI_VERSION
    cfg.tp_size = tp_size
    cfg.transport_mode = transport_mode
    cfg.enable_mb_overlap = enable_mb_overlap
    if device_ids:
        cfg.num_device_ids = len(device_ids)
        for i, d in enumerate(device_ids):
            cfg.device_ids[i] = d
    else:
        cfg.num_device_ids = 0
    cfg.ar_cutoff_bytes = ar_cutoff_bytes
    cfg.timeout_ms = timeout_ms
    return cfg


def make_tp_info():
    info = AsTpInfo()
    info.struct_size = ctypes.sizeof(AsTpInfo)
    return info


def load_cuda_lib(so_path):
    lib = ctypes.CDLL(so_path)

    lib.as_engine_create.argtypes = [
        ctypes.c_char_p,
        ctypes.c_float,
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.POINTER(AsModelInfo),
    ]
    lib.as_engine_create.restype = ctypes.c_void_p

    lib.as_engine_create_ex.argtypes = [
        ctypes.c_char_p,
        ctypes.c_float,
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.POINTER(AsTpConfig),
        ctypes.POINTER(AsModelInfo),
        ctypes.POINTER(AsTpInfo),
    ]
    lib.as_engine_create_ex.restype = ctypes.c_void_p

    lib.as_engine_destroy.argtypes = [ctypes.c_void_p]
    lib.as_engine_destroy.restype = None

    lib.as_engine_get_desc_buf.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_get_desc_buf.restype = ctypes.POINTER(AsStepDesc)

    lib.as_engine_get_result_buf.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_get_result_buf.restype = ctypes.POINTER(AsStepResult)

    lib.as_engine_launch_step.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_launch_step.restype = ctypes.c_int32

    lib.as_engine_wait_step.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_wait_step.restype = ctypes.c_int32

    lib.as_engine_poll_step.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_poll_step.restype = ctypes.c_int32

    lib.as_engine_copy_logits_fp32.argtypes = [
        ctypes.c_void_p,
        ctypes.c_int32,
        ctypes.POINTER(ctypes.c_float),
        ctypes.c_int32,
    ]
    lib.as_engine_copy_logits_fp32.restype = ctypes.c_int32

    lib.as_engine_verify_awq_dequant.argtypes = [
        ctypes.c_void_p,
        ctypes.c_int32,
        ctypes.POINTER(ctypes.c_float),
        ctypes.c_int32,
        ctypes.c_int32,
    ]
    lib.as_engine_verify_awq_dequant.restype = ctypes.c_float

    lib.as_engine_verify_awq_proj.argtypes = [
        ctypes.c_void_p,
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.POINTER(ctypes.c_float),
        ctypes.c_int32,
        ctypes.c_int32,
    ]
    lib.as_engine_verify_awq_proj.restype = ctypes.c_float

    lib.as_engine_get_tp_info.argtypes = [ctypes.c_void_p, ctypes.POINTER(AsTpInfo)]
    lib.as_engine_get_tp_info.restype = ctypes.c_int32

    lib.as_engine_verify_tp_parity.argtypes = [
        ctypes.c_void_p,
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_int32),
    ]
    lib.as_engine_verify_tp_parity.restype = ctypes.c_int32

    lib.as_engine_verify_awq_gemm.argtypes = [
        ctypes.c_void_p,
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.POINTER(ctypes.c_float),
        ctypes.POINTER(ctypes.c_float),
    ]
    lib.as_engine_verify_awq_gemm.restype = ctypes.c_int32

    lib.as_engine_get_tp_selftest_info.argtypes = [
        ctypes.c_void_p,
        ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_int32),
    ]
    lib.as_engine_get_tp_selftest_info.restype = ctypes.c_int32

    lib.as_engine_last_step_used_graph.argtypes = [ctypes.c_void_p]
    lib.as_engine_last_step_used_graph.restype = ctypes.c_int32
    lib.as_engine_graph_captures.argtypes = [ctypes.c_void_p]
    lib.as_engine_graph_captures.restype = ctypes.c_int64

    lib.as_engine_test_sample_rows.argtypes = [
        ctypes.POINTER(ctypes.c_uint16),
        ctypes.c_int32,
        ctypes.c_int32,
        ctypes.POINTER(ctypes.c_float),
        ctypes.POINTER(ctypes.c_float),
        ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_uint64),
        ctypes.POINTER(ctypes.c_int32),
        ctypes.POINTER(ctypes.c_int32),
    ]
    lib.as_engine_test_sample_rows.restype = ctypes.c_int32

    lib.as_engine_clear_seq_slot.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_clear_seq_slot.restype = ctypes.c_int32

    lib.as_engine_gpu_mem_used.argtypes = [ctypes.c_void_p]
    lib.as_engine_gpu_mem_used.restype = ctypes.c_int64

    lib.as_ffi_create_tp.argtypes = [
        ctypes.c_char_p,
        ctypes.c_int64,
        ctypes.c_int64,
        ctypes.c_int64,
        ctypes.c_int64,
        ctypes.c_int64,
        ctypes.c_int64,
        ctypes.c_char_p,
    ]
    lib.as_ffi_create_tp.restype = ctypes.c_int64

    lib.as_ffi_get_tp_info.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_get_tp_info.restype = ctypes.c_int64

    lib.as_ffi_clear_seq_slot.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_clear_seq_slot.restype = ctypes.c_int64

    lib.as_ffi_destroy.argtypes = [ctypes.c_int64]
    lib.as_ffi_destroy.restype = None

    lib.as_ffi_reset_step.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_reset_step.restype = None
    lib.as_ffi_add_block_delta.argtypes = [
        ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64,
    ]
    lib.as_ffi_add_block_delta.restype = ctypes.c_int64
    lib.as_ffi_add_token.argtypes = [
        ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64,
    ]
    lib.as_ffi_add_token.restype = ctypes.c_int64
    lib.as_ffi_add_decode_row.argtypes = [
        ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64,
    ]
    lib.as_ffi_add_decode_row.restype = ctypes.c_int64
    lib.as_ffi_add_prefill_seq.argtypes = [
        ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64,
    ]
    lib.as_ffi_add_prefill_seq.restype = ctypes.c_int64
    lib.as_ffi_add_logits_row.argtypes = [
        ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64,
        ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64,
    ]
    lib.as_ffi_add_logits_row.restype = ctypes.c_int64
    lib.as_ffi_launch.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_launch.restype = ctypes.c_int64
    lib.as_ffi_wait.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_wait.restype = ctypes.c_int64
    lib.as_ffi_get_sampled.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_get_sampled.restype = ctypes.c_int64

    return lib


# ============================================================================
# Shared Helpers (Hashing, Cosine, Step Building, Server Lifecycle, Subprocess)
# ============================================================================
def sha256_file(path):
    if not path or not os.path.isfile(path):
        return None
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


def cosine_sim(a, b):
    a64 = np.asarray(a, dtype=np.float64)
    b64 = np.asarray(b, dtype=np.float64)
    na = np.linalg.norm(a64)
    nb = np.linalg.norm(b64)
    if na == 0.0 or nb == 0.0 or not math.isfinite(na) or not math.isfinite(nb):
        return float("nan")
    return float(np.dot(a64, b64) / (na * nb))


def reset_desc(desc, slot, is_pure_decode=0):
    desc.slot = slot
    desc.is_pure_decode = is_pure_decode
    desc.num_tokens = 0
    desc.num_decode_rows = 0
    desc.num_prefill_seqs = 0
    desc.num_logits_rows = 0
    desc.num_block_deltas = 0
    desc.max_kv_len = 0


def desc_add_delta(desc, seq_slot, logical_block, physical_block):
    i = desc.num_block_deltas
    desc.block_deltas[i].seq_slot = seq_slot
    desc.block_deltas[i].logical_block = logical_block
    desc.block_deltas[i].physical_block = physical_block
    desc.num_block_deltas = i + 1
    return i


def desc_add_token(desc, tok_id, pos, seq_slot, prev_out=-1):
    i = desc.num_tokens
    desc.token_ids[i] = tok_id
    desc.token_pos[i] = pos
    desc.token_seq_slot[i] = seq_slot
    desc.token_prev_out[i] = prev_out
    desc.num_tokens = i + 1
    return i


def desc_add_decode(desc, seq_slot, kv_len):
    i = desc.num_decode_rows
    desc.decode_seq_slot[i] = seq_slot
    desc.decode_kv_len[i] = kv_len
    desc.num_decode_rows = i + 1
    if kv_len > desc.max_kv_len:
        desc.max_kv_len = kv_len
    return i


def desc_add_prefill(desc, seq_slot, tok_off, tok_len, kv_len):
    i = desc.num_prefill_seqs
    desc.prefill_seq_slot[i] = seq_slot
    desc.prefill_tok_off[i] = tok_off
    desc.prefill_tok_len[i] = tok_len
    desc.prefill_kv_len[i] = kv_len
    desc.num_prefill_seqs = i + 1
    if kv_len > desc.max_kv_len:
        desc.max_kv_len = kv_len
    return i


def desc_add_logits(desc, tok_idx, temp=0.0, top_p=1.0, top_k=0, seed=42, abs_pos=0):
    i = desc.num_logits_rows
    desc.logits_tok_idx[i] = tok_idx
    desc.sample_temp[i] = temp
    desc.sample_top_p[i] = top_p
    desc.sample_top_k[i] = top_k
    desc.sample_seed[i] = seed
    desc.sample_abs_pos[i] = abs_pos
    desc.num_logits_rows = i + 1
    return i


def verify_tp_parity(lib, eng, num_hidden_rows, num_logits_rows, label=""):
    mm = ctypes.c_int32(-1)
    nf = ctypes.c_int32(-1)
    rc = lib.as_engine_verify_tp_parity(eng, num_hidden_rows, num_logits_rows, ctypes.byref(mm), ctypes.byref(nf))
    assert rc == 0, f"[{label}] as_engine_verify_tp_parity failed with rc={rc}"
    assert mm.value == 0, f"[{label}] TP inter-rank bit mismatch: mismatch_bits={mm.value}"
    assert nf.value == 0, f"[{label}] TP non-finite output detected: nonfinite_count={nf.value}"
    return mm.value, nf.value


def get_selftest_info(lib, eng):
    u64 = ctypes.c_int32(-1)
    dmaq = ctypes.c_int32(-1)
    mfr = ctypes.c_int32(-1)
    rc = lib.as_engine_get_tp_selftest_info(eng, ctypes.byref(u64), ctypes.byref(dmaq), ctypes.byref(mfr))
    assert rc == 0, f"as_engine_get_tp_selftest_info failed with rc={rc}"
    return {"u64_atomic_ok": u64.value, "peer_dma_qualified": dmaq.value, "max_fused_rows": mfr.value}


def get_tp_info(lib, eng):
    info = make_tp_info()
    rc = lib.as_engine_get_tp_info(eng, ctypes.byref(info))
    assert rc == 0, f"as_engine_get_tp_info failed with rc={rc}"
    return info


def copy_logits(lib, eng, row, vocab_size):
    buf = np.zeros(vocab_size, dtype=np.float32)
    rc = lib.as_engine_copy_logits_fp32(
        eng, row, buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), vocab_size
    )
    assert rc == 0, f"as_engine_copy_logits_fp32(row={row}, V={vocab_size}) failed rc={rc}"
    return buf


def prefill_batch(lib, eng, ids_list, seq_slots, block_base, slot=0, emit_logits=True, temp=0.0, top_p=1.0, top_k=0, seed=42):
    desc = lib.as_engine_get_desc_buf(eng, slot).contents
    reset_desc(desc, slot, is_pure_decode=0)
    next_pb = block_base
    blk_map = {}
    off = 0
    for r, (ids, ss) in enumerate(zip(ids_list, seq_slots)):
        nblks = (len(ids) + AS_BLOCK_SIZE - 1) // AS_BLOCK_SIZE
        blk_map[ss] = []
        for lb in range(nblks):
            desc_add_delta(desc, ss, lb, next_pb)
            blk_map[ss].append(next_pb)
            next_pb += 1
        for i, tid in enumerate(ids):
            desc_add_token(desc, int(tid), i, ss, -1)
        desc_add_prefill(desc, ss, off, len(ids), len(ids))
        if emit_logits:
            desc_add_logits(desc, off + len(ids) - 1, temp=temp, top_p=top_p, top_k=top_k, seed=seed + r, abs_pos=len(ids) - 1)
        off += len(ids)
    rc = lib.as_engine_launch_step(eng, slot)
    assert rc == 0, f"prefill launch failed rc={rc}"
    wrc = lib.as_engine_wait_step(eng, slot)
    assert wrc == 0, f"prefill wait failed wrc={wrc}"
    res = lib.as_engine_get_result_buf(eng, slot).contents
    out = [int(res.sampled_tokens[i]) for i in range(res.num_outputs)]
    return out, blk_map, next_pb


def decode_batch(lib, eng, tok_ids, positions, seq_slots, blk_map, next_pb, slot=1, temp=0.0, top_p=1.0, top_k=0, seed=42, prev_outs=None, is_pure_decode=1):
    desc = lib.as_engine_get_desc_buf(eng, slot).contents
    reset_desc(desc, slot, is_pure_decode=is_pure_decode)
    for r, (tid, pos, ss) in enumerate(zip(tok_ids, positions, seq_slots)):
        need_blks = (pos // AS_BLOCK_SIZE) + 1
        while len(blk_map[ss]) < need_blks:
            lb = len(blk_map[ss])
            desc_add_delta(desc, ss, lb, next_pb)
            blk_map[ss].append(next_pb)
            next_pb += 1
        po = prev_outs[r] if prev_outs is not None else -1
        desc_add_token(desc, int(tid), pos, ss, po)
        desc_add_decode(desc, ss, pos + 1)
        desc_add_logits(desc, r, temp=temp, top_p=top_p, top_k=top_k, seed=seed + r, abs_pos=pos)
    rc = lib.as_engine_launch_step(eng, slot)
    assert rc == 0, f"decode launch failed rc={rc}"
    wrc = lib.as_engine_wait_step(eng, slot)
    assert wrc == 0, f"decode wait failed wrc={wrc}"
    res = lib.as_engine_get_result_buf(eng, slot).contents
    out = [int(res.sampled_tokens[i]) for i in range(res.num_outputs)]
    return out, next_pb


def http_req(port, path, payload=None, method="POST", timeout=60):
    url = f"http://127.0.0.1:{port}{path}"
    data = json.dumps(payload).encode("utf-8") if payload is not None else None
    headers = {"Content-Type": "application/json"} if data is not None else {}
    req = urllib.request.Request(url, data=data, method=method, headers=headers)
    try:
        with urllib.request.urlopen(req, timeout=timeout) as resp:
            raw = resp.read().decode("utf-8", errors="replace")
            try:
                return resp.status, json.loads(raw)
            except Exception:
                return resp.status, raw
    except urllib.error.HTTPError as e:
        raw = e.read().decode("utf-8", errors="replace")
        try:
            return e.code, json.loads(raw)
        except Exception:
            return e.code, raw


def start_server(bin_path, model_dir, port, tp=2, extra_args=None, env_extra=None, timeout_s=180):
    cmd = [
        bin_path,
        "--model", model_dir,
        "--tp", str(tp),
        "--port", str(port),
        "--gpu-mem-util-milli", "880",
        "--max-num-seqs", "256",
        "--max-num-batched-tokens", "4096",
        "--max-model-len", "8192",
    ]
    if extra_args:
        cmd.extend(extra_args)
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    t0 = time.perf_counter()
    proc = subprocess.Popen(
        cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        env=env,
        preexec_fn=os.setsid,
    )
    deadline = time.perf_counter() + timeout_s
    while time.perf_counter() < deadline:
        if proc.poll() is not None:
            out = proc.stdout.read() if proc.stdout else ""
            raise RuntimeError(f"Server exited early rc={proc.returncode}:\n{out}")
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=1.0) as r:
                if r.status == 200:
                    return proc, (time.perf_counter() - t0) * 1000.0
        except Exception:
            pass
        time.sleep(0.1)
    stop_server(proc)
    raise RuntimeError(f"Server failed to become healthy on port {port} within {timeout_s}s")


def stop_server(proc):
    if proc is None:
        return ""
    out = ""
    try:
        if proc.poll() is None:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
            try:
                proc.wait(timeout=8)
            except subprocess.TimeoutExpired:
                os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
                proc.wait(timeout=5)
    except Exception:
        try:
            proc.kill()
        except Exception:
            pass
    try:
        if proc.stdout:
            out = proc.stdout.read()
    except Exception:
        pass
    time.sleep(0.5)
    return out


def run_isolated_subtest(subtest_name, args, env_extra=None, expect_rc=0, timeout_s=300):
    """Run a targeted subtest in a clean child Python process with exact env vars."""
    cmd = [
        sys.executable,
        os.path.abspath(__file__),
        "--subtest", subtest_name,
        "--models-dir", args.models_dir,
        "--bin", args.bin,
        "--so", args.so,
        "--port", str(args.port),
    ]
    if args.tp_devices:
        cmd.extend(["--tp-devices", args.tp_devices])
    env = os.environ.copy()
    if env_extra:
        env.update(env_extra)
    t0 = time.perf_counter()
    p = subprocess.run(cmd, env=env, capture_output=True, text=True, timeout=timeout_s)
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    if expect_rc is not None and p.returncode != expect_rc:
        raise AssertionError(
            f"Subtest {subtest_name} failed: expected rc={expect_rc}, got rc={p.returncode}\n"
            f"STDOUT:\n{p.stdout}\nSTDERR:\n{p.stderr}"
        )
    result = None
    for line in reversed(p.stdout.splitlines()):
        if line.startswith("SUBTEST_JSON:"):
            result = json.loads(line[len("SUBTEST_JSON:"):])
            break
    return p.returncode, elapsed_ms, result, p.stdout, p.stderr


def parse_device_ids(csv_str):
    if not csv_str:
        return None
    return [int(x.strip()) for x in csv_str.split(",") if x.strip()]


# ============================================================================
# Suite 1: Smoke (Frozen ABI + Quick TP=2 Parity + /health & /metrics)
# ============================================================================
def suite_smoke(args):
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")

    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, device_ids=parse_device_ids(args.tp_devices))
    minfo = AsModelInfo()
    tpinfo = make_tp_info()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.85, 512, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, "smoke: as_engine_create_ex TP=2 Qwen3-8B failed"
    try:
        assert tpinfo.tp_size == 2 and tpinfo.poisoned == 0
        st_info = get_selftest_info(lib, eng)
        assert st_info["u64_atomic_ok"] == 1 and 1 <= st_info["max_fused_rows"] <= AS_TP_MAX_FUSED_ROWS, f"smoke selftest info: {st_info}"
        assert st_info["peer_dma_qualified"] == (1 if tpinfo.p2p_all_pairs else 0), f"smoke selftest info: {st_info}"
        assert minfo.arch == AS_ARCH_QWEN3 and minfo.quant_mode == AS_QUANT_BF16
        assert minfo.num_kv_blocks >= 64 and minfo.kv_capacity_tokens == minfo.num_kv_blocks * AS_BLOCK_SIZE
        out0, blk_map, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0)
        verify_tp_parity(lib, eng, len(ids), 1, label="smoke_prefill")
        pos = len(ids)
        tok_cur = out0[0]
        gen = [tok_cur]
        for step in range(4):
            slot = (step + 1) & 1
            out_d, next_pb = decode_batch(lib, eng, [tok_cur], [pos], [0], blk_map, next_pb, slot=slot)
            verify_tp_parity(lib, eng, 1, 1, label=f"smoke_decode_{step}")
            tok_cur = out_d[0]
            gen.append(tok_cur)
            pos += 1
        assert "Tokyo" in tok.decode(gen), f"smoke incoherent output: {tok.decode(gen)!r}"
    finally:
        lib.as_engine_destroy(eng)

    proc, ready_ms = start_server(args.bin, mdir, args.port, tp=2)
    try:
        st, hdata = http_req(args.port, "/health", method="GET")
        assert st == 200 and hdata.get("tp_size") == 2 and hdata.get("poisoned") is False, f"Bad /health: {st} {hdata}"
        assert "tp_transport" in hdata and "tp_graph_mode" in hdata and "mb_overlap" in hdata
        st_m, mtxt = http_req(args.port, "/metrics", method="GET")
        assert st_m == 200
        for metric_name in ("alienserve_tp_size", "alienserve_gpu_mem_bytes_total", "alienserve_tp_poisoned"):
            assert metric_name in mtxt, f"Missing metric {metric_name}"
        st_c, cres = http_req(args.port, "/v1/completions", {
            "prompt": "The capital of France is Paris, and the capital of Japan is",
            "max_tokens": 8,
            "temperature": 0.0,
        })
        assert st_c == 200 and "Tokyo" in cres["choices"][0]["text"], f"Bad completion: {st_c} {cres}"
    finally:
        stop_server(proc)

    print(f"[PASS] Gate A smoke: Qwen3-8B TP=2 parity=0 bits, server ready={ready_ms:.0f}ms, /health & /metrics OK")
    return {"ready_ms": round(ready_ms, 1), "sample_text": tok.decode(gen)}


# ============================================================================
# Suite 2 & 3: BF16 Parity (Qwen3-8B & Qwen3-32B), FP32-anchored with a PyTorch BF16 baseline
# ============================================================================
# Oracle design note (Wave-2A): a single PyTorch BF16 run is NOT ground truth. Its own deviation from
# an FP32 forward pass exceeds the spec cosine thresholds on ordinary prompts (e.g. Qwen3-32B
# canonical prompt: PT-BF16 vs FP32 8-step min cos = 0.99917 < 0.9995; Qwen3-8B PT-BF16 SDPA vs
# PT-BF16 eager prefill cos = 0.99943 < 0.9998), and greedy continuations split at FP32 near-ties whose
# margin is below the BF16 logit quantum. Every cosine gate below therefore uses the SAME spec
# thresholds measured against PyTorch FP32 (truth), plus a relative gate requiring the engine to be at
# least as accurate as PyTorch BF16 over an 8-prompt x 9-position panel. Greedy agreement is checked
# on all 32 positions (teacher-forced); a token mismatch is accepted ONLY at a certified tie (FP32
# top-2 margin <= one BF16 ulp at that logit magnitude). PT-BF16 cos / max_abs_diff stay reported.
PARITY_PROMPT = "The capital of France is Paris, and the capital of Japan is"
PARITY_PANEL = [
    PARITY_PROMPT,
    "Explain in one sentence why the sky is blue:",
    "def fibonacci(n):\n    \"\"\"Return the n-th Fibonacci number.\"\"\"\n",
    "The three primary colors of light are",
    "Translate to French: 'The cat sleeps on the warm windowsill.'\nFrench:",
    "In 1969, Neil Armstrong became the first person to",
    "List the first five prime numbers:",
    "Water boils at 100 degrees Celsius at sea level because",
]
PARITY_GREEDY_N = 32
PARITY_PANEL_TF = 8
REF_VERSION = "wave2a-fp32anchored-v1"


def compute_pytorch_reference(mdir, ref_cache_dir=""):
    """PyTorch BF16 + FP32 oracle, computed in an isolated child process.

    The child owns its own CUDA context, so the oracle's context + caching-allocator footprint is fully
    released before the engine under test is created. It also avoids a hard dependency on `accelerate`
    (device_map): BF16 runs on one GPU (Qwen3-32B BF16 = 65.5 GB fits on one 80 GB device) and FP32 runs
    on GPU when it fits, else on CPU (Qwen3-32B FP32 = 131 GB).
    """
    tok = AutoTokenizer.from_pretrained(mdir)
    key = hashlib.sha256(
        json.dumps([REF_VERSION, os.path.realpath(mdir), sha256_file(os.path.join(mdir, "config.json")),
                    sha256_file(os.path.join(mdir, "model.safetensors.index.json")), PARITY_PANEL,
                    PARITY_GREEDY_N, PARITY_PANEL_TF, torch.__version__]).encode()
    ).hexdigest()[:16]
    cache_path = os.path.join(ref_cache_dir, f"ref_{os.path.basename(mdir)}_{key}.npz") if ref_cache_dir else ""
    if cache_path and os.path.isfile(cache_path):
        z = np.load(cache_path)
    else:
        with tempfile.TemporaryDirectory(prefix="as_ptref_") as tmpd:
            out_path = os.path.join(tmpd, "ref.npz")
            cmd = [sys.executable, os.path.abspath(__file__), "--subtest", "pt_ref",
                   "--ref-model", mdir, "--ref-out", out_path]
            p = subprocess.run(cmd, capture_output=True, text=True, timeout=7200)
            if p.returncode != 0:
                raise RuntimeError(f"PyTorch reference child failed rc={p.returncode}:\n{p.stdout[-4000:]}\n{p.stderr[-4000:]}")
            z = dict(np.load(out_path))
            if cache_path:
                os.makedirs(ref_cache_dir, exist_ok=True)
                np.savez(cache_path, **z)
                z = np.load(cache_path)
    ref = {"tok": tok, "panel": []}
    for i, prompt in enumerate(PARITY_PANEL):
        ids = [int(x) for x in z[f"ids{i}"]]
        assert ids == list(tok.encode(prompt)), "PyTorch reference tokenization drift"
        ref["panel"].append({
            "ids": ids,
            "gen": [int(x) for x in z[f"gen{i}"]],
            "bf16": z[f"bf16_{i}"],   # rows: [prefill, after gen[0], after gen[1], ...]
            "fp32": z[f"fp32_{i}"],
        })
    ref["fp32_gen0"] = [int(x) for x in z["fp32_gen0"]]
    ref["fp32_device"] = str(z["fp32_device"])
    return ref


def _pt_ref_worker(mdir, out_path):
    tok = AutoTokenizer.from_pretrained(mdir)
    res = {}
    torch.set_num_threads(max(1, os.cpu_count() or 1))
    # 1. BF16 greedy continuations + teacher-forced BF16 logits (single GPU)
    model = AutoModelForCausalLM.from_pretrained(mdir, dtype=torch.bfloat16)
    n_params = sum(p.numel() for p in model.parameters())
    dev = torch.device("cuda:0")
    model.to(dev).eval()
    gens = []
    with torch.no_grad():
        for i, prompt in enumerate(PARITY_PANEL):
            ids = tok.encode(prompt)
            n_new = PARITY_GREEDY_N if i == 0 else PARITY_PANEL_TF + 1
            gen = model.generate(torch.tensor([ids], device=dev), max_new_tokens=n_new, do_sample=False,
                                 min_new_tokens=n_new, pad_token_id=tok.eos_token_id)[0].tolist()[len(ids):]
            assert len(gen) == n_new
            n_rows = n_new if i == 0 else PARITY_PANEL_TF + 1
            seq = list(ids) + gen[: n_rows - 1]
            lg = model(torch.tensor([seq], device=dev)).logits[0, len(ids) - 1: len(ids) - 1 + n_rows].float().cpu().numpy()
            res[f"ids{i}"] = np.asarray(ids, dtype=np.int64)
            res[f"gen{i}"] = np.asarray(gen, dtype=np.int64)
            res[f"bf16_{i}"] = lg
            gens.append((ids, gen, n_rows))
    del model
    torch.cuda.empty_cache()
    # 2. FP32 truth on the SAME token paths (GPU if it fits with headroom, else CPU)
    free_b, _ = torch.cuda.mem_get_info(0)
    fp32_dev = torch.device("cuda:0") if n_params * 4 < 0.85 * free_b else torch.device("cpu")
    model = AutoModelForCausalLM.from_pretrained(mdir, dtype=torch.float32).to(fp32_dev).eval()
    with torch.no_grad():
        for i, (ids, gen, n_rows) in enumerate(gens):
            seq = list(ids) + gen[: n_rows - 1]
            res[f"fp32_{i}"] = model(torch.tensor([seq], device=fp32_dev)).logits[0, len(ids) - 1: len(ids) - 1 + n_rows].float().cpu().numpy()
        ids0 = gens[0][0]
        g = model.generate(torch.tensor([ids0], device=fp32_dev), max_new_tokens=PARITY_GREEDY_N, do_sample=False,
                           min_new_tokens=PARITY_GREEDY_N, pad_token_id=tok.eos_token_id)[0].tolist()[len(ids0):]
        res["fp32_gen0"] = np.asarray(g, dtype=np.int64)
    res["fp32_device"] = np.asarray(str(fp32_dev))
    np.savez(out_path, **res)


def bf16_ulp(x):
    """One BF16 ulp at magnitude |x| (8-bit significand => 2^(floor(log2|x|) - 7))."""
    ax = abs(float(x))
    if ax == 0.0 or not math.isfinite(ax):
        return 0.0
    return 2.0 ** (math.floor(math.log2(ax)) - 7)


def certified_tie(fp32_row, tok_a, tok_b):
    """True iff the FP32 logits of tok_a and tok_b differ by at most one BF16 ulp (a BF16 engine
    cannot resolve the order), i.e. either greedy choice is numerically legitimate."""
    la, lb = float(fp32_row[tok_a]), float(fp32_row[tok_b])
    return abs(la - lb) <= bf16_ulp(max(abs(la), abs(lb)))


def run_bf16_parity_check(lib, mdir, name, ref, tp_size=2, enable_mb_overlap=1, max_kv_blocks=1024,
                          device_ids=None, check_buckets=False, util=0.88):
    tok = ref["tok"]
    p0 = ref["panel"][0]
    ids, pt_gen, pt_bf16, pt_fp32 = p0["ids"], p0["gen"], p0["bf16"], p0["fp32"]
    cfg = make_tp_config(tp_size=tp_size, transport_mode=AS_TP_TRANSPORT_AUTO,
                         enable_mb_overlap=enable_mb_overlap, device_ids=device_ids)
    minfo = AsModelInfo()
    tpinfo = make_tp_info()
    eng = lib.as_engine_create_ex(mdir.encode(), util, max_kv_blocks, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, f"{name} tp={tp_size} mb={enable_mb_overlap}: create_ex failed"
    try:
        V = minfo.vocab_size
        tp2 = tp_size > 1
        # 1. Canonical prefill
        out0, blk_map, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0)
        if tp2:
            verify_tp_parity(lib, eng, len(ids), 1, label=f"{name}_prefill")
        as_prefill = copy_logits(lib, eng, 0, V)
        assert np.all(np.isfinite(as_prefill)), f"{name}: non-finite prefill logits"
        assert out0[0] == int(np.argmax(as_prefill)), f"{name}: greedy sample != argmax(logits)"
        prefill_cos_fp32 = cosine_sim(as_prefill, pt_fp32[0])
        prefill_cos_bf16 = cosine_sim(as_prefill, pt_bf16[0])
        prefill_maxabs_bf16 = float(np.max(np.abs(as_prefill - pt_bf16[0])))
        assert prefill_cos_fp32 >= 0.9998, f"{name}: prefill cos vs FP32={prefill_cos_fp32:.6f} < 0.9998"
        fp_top = int(np.argmax(pt_fp32[0]))
        assert out0[0] == fp_top or certified_tie(pt_fp32[0], out0[0], fp_top), f"{name}: prefill top1 {out0[0]} != FP32 {fp_top}"

        # 2. Teacher-forced 32-step decode on the PyTorch BF16 greedy path: per-step logits + tokens
        eng_rows = [as_prefill]
        tf_tokens = [out0[0]]
        pos = len(ids)
        for step in range(PARITY_GREEDY_N - 1):
            slot = (step + 1) & 1
            o, next_pb = decode_batch(lib, eng, [pt_gen[step]], [pos], [0], blk_map, next_pb, slot=slot)
            if tp2 and (step < 8 or step == PARITY_GREEDY_N - 2):
                verify_tp_parity(lib, eng, 1, 1, label=f"{name}_tf_step{step}")
            dl = copy_logits(lib, eng, 0, V)
            assert np.all(np.isfinite(dl)), f"{name}: non-finite decode logits at step {step}"
            assert o[0] == int(np.argmax(dl)), f"{name}: greedy sample != argmax(logits) at step {step}"
            eng_rows.append(dl)
            tf_tokens.append(o[0])
            pos += 1
        tf8_cos_fp32 = [cosine_sim(eng_rows[j], pt_fp32[j]) for j in range(1, 9)]
        tf8_cos_bf16 = [cosine_sim(eng_rows[j], pt_bf16[j]) for j in range(1, 9)]
        tf8_pt_cos_fp32 = [cosine_sim(pt_bf16[j], pt_fp32[j]) for j in range(1, 9)]
        tf8_maxabs_bf16 = max(float(np.max(np.abs(eng_rows[j] - pt_bf16[j]))) for j in range(1, 9))
        exact = 0
        ties = []
        for j in range(PARITY_GREEDY_N):
            if tf_tokens[j] == pt_gen[j]:
                exact += 1
                continue
            fp_row = pt_fp32[j]
            margin = abs(float(fp_row[tf_tokens[j]]) - float(fp_row[pt_gen[j]]))
            assert certified_tie(fp_row, tf_tokens[j], pt_gen[j]), (
                f"{name}: greedy position {j}: engine token {tf_tokens[j]} != PyTorch {pt_gen[j]} and NOT a certified "
                f"BF16 tie (FP32 margin={margin:.4f} > ulp={bf16_ulp(fp_row[pt_gen[j]]):.4f})"
            )
            ties.append({"pos": j, "engine": tf_tokens[j], "pytorch": pt_gen[j], "fp32_margin": round(margin, 4),
                         "bf16_ulp": bf16_ulp(fp_row[pt_gen[j]])})

        # 3. Free-running 32-token greedy (fresh seq_slot=1): must equal the TF tokens up to the first
        #    certified tie (determinism of the decode path), report agreement with PyTorch.
        out_g0, blk_map_g, next_pb = prefill_batch(lib, eng, [ids], [1], next_pb, slot=0)
        gen = [out_g0[0]]
        pos = len(ids)
        for step in range(1, PARITY_GREEDY_N):
            slot = step & 1
            out_g, next_pb = decode_batch(lib, eng, [gen[-1]], [pos], [1], blk_map_g, next_pb, slot=slot)
            if tp2 and (step == 1 or step == PARITY_GREEDY_N - 1):
                verify_tp_parity(lib, eng, 1, 1, label=f"{name}_greedy_{step}")
            gen.append(out_g[0])
            pos += 1
        first_div = next((j for j in range(PARITY_GREEDY_N) if gen[j] != pt_gen[j]), PARITY_GREEDY_N)
        assert gen[: first_div + 1] == tf_tokens[: first_div + 1], f"{name}: free-running greedy != teacher-forced tokens"
        if first_div < PARITY_GREEDY_N:
            assert any(t["pos"] == first_div for t in ties), f"{name}: free-running divergence at {first_div} is not a certified tie"
        lib.as_engine_clear_seq_slot(eng, 1)

        # 4. 8-prompt x 9-position accuracy panel vs FP32 (engine vs PyTorch BF16)
        E, P = [], []
        viol_e = viol_p = 0
        for pi, pr in enumerate(ref["panel"]):
            if pi == 0:
                rows = eng_rows[: PARITY_PANEL_TF + 1]
            else:
                ss = 20 + pi
                o_p, bm_p, next_pb = prefill_batch(lib, eng, [pr["ids"]], [ss], next_pb, slot=0)
                rows = [copy_logits(lib, eng, 0, V)]
                pos = len(pr["ids"])
                for step in range(PARITY_PANEL_TF):
                    _, next_pb = decode_batch(lib, eng, [pr["gen"][step]], [pos], [ss], bm_p, next_pb, slot=(step + 1) & 1)
                    rows.append(copy_logits(lib, eng, 0, V))
                    pos += 1
                lib.as_engine_clear_seq_slot(eng, ss)
            for j in range(PARITY_PANEL_TF + 1):
                assert np.all(np.isfinite(rows[j])), f"{name}: non-finite panel logits p{pi} r{j}"
                ce = cosine_sim(rows[j], pr["fp32"][j])
                cp = cosine_sim(pr["bf16"][j], pr["fp32"][j])
                E.append(max(1.0 - ce, 1e-12))
                P.append(max(1.0 - cp, 1e-12))
                thr = 0.9998 if j == 0 else 0.9995
                viol_e += int(ce < thr)
                viol_p += int(cp < thr)
        E = np.asarray(E)
        P = np.asarray(P)
        geo_ratio = float(np.exp(np.mean(np.log(E / P))))
        assert geo_ratio <= 1.0, f"{name}: engine less accurate than PyTorch BF16 vs FP32 (geo-mean error ratio {geo_ratio:.3f} > 1)"
        assert viol_e <= viol_p, (
            f"{name}: engine violates spec cos thresholds vs FP32 on {viol_e} panel rows > PyTorch BF16 {viol_p}"
        )

        # 5. Optional padded bucket checks (B=3 in bucket 4, B=33 in bucket 48): every row must match the
        #    engine's own B=1 logits for the same (prompt, token, position) and its greedy token.
        bucket_res = {}
        if check_buckets:
            ref_row = eng_rows[1]
            for b_sz in (3, 33):
                slots_b = [s + 40 for s in range(b_sz)]
                out_pb, bmap_b, pb_end = prefill_batch(lib, eng, [ids] * b_sz, slots_b, next_pb, slot=0)
                if tp2:
                    verify_tp_parity(lib, eng, b_sz * len(ids), b_sz, label=f"{name}_prefill_B{b_sz}")
                out_db, _ = decode_batch(lib, eng, [pt_gen[0]] * b_sz, [len(ids)] * b_sz, slots_b, bmap_b, pb_end, slot=1)
                if tp2:
                    verify_tp_parity(lib, eng, b_sz, b_sz, label=f"{name}_decode_B{b_sz}")
                assert len(set(out_db)) == 1 and out_db[0] == tf_tokens[1], (
                    f"{name} padded bucket B={b_sz} mismatch: {set(out_db)} vs B=1 token {tf_tokens[1]}"
                )
                cos_first = cosine_sim(copy_logits(lib, eng, 0, V), ref_row)
                cos_last = cosine_sim(copy_logits(lib, eng, b_sz - 1, V), ref_row)
                b_cos = min(cos_first, cos_last)
                assert b_cos >= 0.9995, f"{name} padded bucket B={b_sz} cos vs B=1={b_cos:.6f}"
                bucket_res[f"B{b_sz}_cos_vs_B1"] = round(b_cos, 6)
                bucket_res[f"B{b_sz}_cos_vs_fp32"] = round(cosine_sim(copy_logits(lib, eng, 0, V), pt_fp32[1]), 6)
                for ss in slots_b:
                    lib.as_engine_clear_seq_slot(eng, ss)

        return {
            "prefill_cos_fp32": round(prefill_cos_fp32, 6),
            "prefill_cos_bf16": round(prefill_cos_bf16, 6),
            "prefill_max_abs_diff_bf16": round(prefill_maxabs_bf16, 4),
            "tf8_min_cos_fp32": round(min(tf8_cos_fp32), 6),
            "tf8_min_cos_bf16": round(min(tf8_cos_bf16), 6),
            "tf8_pt_bf16_min_cos_fp32": round(min(tf8_pt_cos_fp32), 6),
            "tf8_max_abs_diff_bf16": round(tf8_maxabs_bf16, 4),
            "greedy_tf_exact_32": exact,
            "greedy_certified_ties": ties,
            "greedy_free_running_match_32": sum(1 for a, b in zip(gen, pt_gen) if a == b),
            "greedy_free_running_first_divergence": first_div,
            "panel_geo_err_ratio_vs_ptbf16": round(geo_ratio, 4),
            "panel_mean_1mcos_engine": float(f"{E.mean():.3e}"),
            "panel_mean_1mcos_ptbf16": float(f"{P.mean():.3e}"),
            "panel_threshold_violations_engine": viol_e,
            "panel_threshold_violations_ptbf16": viol_p,
            "prefill_logits": as_prefill,
            "gen": gen,
            "tf_tokens": tf_tokens,
            "buckets": bucket_res,
            "kv_capacity_tokens": minfo.kv_capacity_tokens,
            "num_kv_blocks": minfo.num_kv_blocks,
        }
    finally:
        lib.as_engine_destroy(eng)


def _strip(res):
    return {k: v for k, v in res.items() if k not in ("prefill_logits", "gen", "tf_tokens")}


def suite_parity_8b(args):
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    ref = compute_pytorch_reference(mdir, args.ref_cache_dir)
    lib = load_cuda_lib(args.so)
    dev_ids = parse_device_ids(args.tp_devices)

    res_tp1 = run_bf16_parity_check(lib, mdir, "Qwen3-8B-TP1", ref, tp_size=1, enable_mb_overlap=0, device_ids=[dev_ids[0]] if dev_ids else None)
    res_mb1 = run_bf16_parity_check(lib, mdir, "Qwen3-8B-TP2-mb1", ref, tp_size=2, enable_mb_overlap=1, device_ids=dev_ids, check_buckets=True)
    res_mb0 = run_bf16_parity_check(lib, mdir, "Qwen3-8B-TP2-mb0", ref, tp_size=2, enable_mb_overlap=0, device_ids=dev_ids)

    # TP=2 vs TP=1: both anchored to FP32 (>= 0.9998 each, asserted above) + identical top-1
    cos_tp2_vs_tp1 = cosine_sim(res_mb1["prefill_logits"], res_tp1["prefill_logits"])
    assert int(np.argmax(res_mb1["prefill_logits"])) == int(np.argmax(res_tp1["prefill_logits"])), "Qwen3-8B TP=2 vs TP=1 top-1 mismatch"
    cos_mb1_vs_mb0 = cosine_sim(res_mb1["prefill_logits"], res_mb0["prefill_logits"])
    assert cos_mb1_vs_mb0 >= 0.9999, f"Qwen3-8B mb=2 on vs off cos={cos_mb1_vs_mb0:.6f}"
    assert res_mb1["gen"] == res_mb0["gen"], "Qwen3-8B mb=2 on vs off greedy mismatch"
    assert res_mb1["tf_tokens"] == res_mb0["tf_tokens"], "Qwen3-8B mb=2 on vs off teacher-forced token mismatch"

    print(
        f"[PASS] Gate A parity_8b: TP2 prefill cos(FP32)={res_mb1['prefill_cos_fp32']:.6f} (PT-BF16 {res_mb1['prefill_cos_bf16']:.6f}, "
        f"max_abs {res_mb1['prefill_max_abs_diff_bf16']}) tf8_min cos(FP32)={res_mb1['tf8_min_cos_fp32']:.6f} "
        f"panel err ratio={res_mb1['panel_geo_err_ratio_vs_ptbf16']} TP1 cos(FP32)={res_tp1['prefill_cos_fp32']:.6f} "
        f"tp2_vs_tp1={cos_tp2_vs_tp1:.6f} mb1_vs_mb0={cos_mb1_vs_mb0:.6f} greedy TF exact={res_mb1['greedy_tf_exact_32']}/32 "
        f"ties={len(res_mb1['greedy_certified_ties'])}"
    )
    return {
        "reference": {"fp32_device": ref["fp32_device"], "pt_bf16_vs_fp32_greedy_match_32": sum(
            1 for a, b in zip(ref["panel"][0]["gen"], ref["fp32_gen0"]) if a == b)},
        "tp1": _strip(res_tp1),
        "tp2_mb1": _strip(res_mb1),
        "tp2_mb0": _strip(res_mb0),
        "tp2_vs_tp1_cos": round(cos_tp2_vs_tp1, 6),
        "mb1_vs_mb0_cos": round(cos_mb1_vs_mb0, 6),
    }


def subtest_b24_min_bucket48(args, model_name="Qwen3-32B"):
    """Runs inside subprocess with ALIEN_SERVE_TEST_MIN_BUCKET=48 to force B=24 into bucket 48 (empty B half)."""
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, model_name)
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_DMA, enable_mb_overlap=1, device_ids=parse_device_ids(args.tp_devices))
    minfo = AsModelInfo()
    tpinfo = make_tp_info()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.88, 1024, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, f"subtest_b24_min_bucket48: create_ex failed for {model_name}"
    try:
        slots = list(range(24))
        out_p, bmap, next_pb = prefill_batch(lib, eng, [ids] * 24, slots, 0, slot=0)
        verify_tp_parity(lib, eng, 24 * len(ids), 24, label="b24_prefill")
        assert len(set(out_p)) == 1
        out_d, _ = decode_batch(lib, eng, [out_p[0]] * 24, [len(ids)] * 24, slots, bmap, next_pb, slot=1)
        verify_tp_parity(lib, eng, 24, 24, label="b24_forced_bucket48")
        info_after = get_tp_info(lib, eng)
        assert info_after.last_step_schedule == AS_TP_SCHED_DMA_MB2, (
            f"Expected AS_TP_SCHED_DMA_MB2 for B=24 forced into bucket 48, got {info_after.last_step_schedule}"
        )
        assert len(set(out_d)) == 1, f"B=24 forced bucket 48 diverged across rows: {set(out_d)}"
        print("SUBTEST_JSON:" + json.dumps({"ok": True, "tok": out_d[0], "sched": info_after.last_step_schedule}))
    finally:
        lib.as_engine_destroy(eng)


def suite_parity_32b(args):
    mdir = os.path.join(args.models_dir, "Qwen3-32B")
    ref = compute_pytorch_reference(mdir, args.ref_cache_dir)
    lib = load_cuda_lib(args.so)
    dev_ids = parse_device_ids(args.tp_devices)

    # 1. TP=1 GQA-8 prefill regression check (Qwen3-32B fits on 80 GB with small KV pool max_kv_blocks=64)
    tok = ref["tok"]
    p0 = ref["panel"][0]
    ids = p0["ids"]
    cfg1 = make_tp_config(tp_size=1, transport_mode=AS_TP_TRANSPORT_AUTO, enable_mb_overlap=0, device_ids=[dev_ids[0]] if dev_ids else None)
    minfo1 = AsModelInfo()
    eng1 = lib.as_engine_create_ex(mdir.encode(), 0.92, 64, 0, ctypes.byref(cfg1), ctypes.byref(minfo1), None)
    assert eng1, "Qwen3-32B TP=1 GQA-8 regression create_ex failed"
    try:
        o1, _, _ = prefill_batch(lib, eng1, [ids], [0], 0, slot=0)
        l_tp1 = copy_logits(lib, eng1, 0, minfo1.vocab_size)
        tp1_gqa8_cos = cosine_sim(l_tp1, p0["fp32"][0])
        tp1_gqa8_cos_bf16 = cosine_sim(l_tp1, p0["bf16"][0])
        assert tp1_gqa8_cos >= 0.9998, f"TP=1 GQA-8 prefill regression cos(FP32)={tp1_gqa8_cos:.6f} < 0.9998"
        assert int(np.argmax(l_tp1)) == int(np.argmax(p0["fp32"][0]))
    finally:
        lib.as_engine_destroy(eng1)

    # 2. TP=2 mb=2 on & off + padded buckets B=3, B=33
    res_mb1 = run_bf16_parity_check(lib, mdir, "Qwen3-32B-TP2-mb1", ref, tp_size=2, enable_mb_overlap=1, max_kv_blocks=1024, device_ids=dev_ids, check_buckets=True)
    res_mb0 = run_bf16_parity_check(lib, mdir, "Qwen3-32B-TP2-mb0", ref, tp_size=2, enable_mb_overlap=0, max_kv_blocks=1024, device_ids=dev_ids)

    cos_mb1_vs_mb0 = cosine_sim(res_mb1["prefill_logits"], res_mb0["prefill_logits"])
    assert cos_mb1_vs_mb0 >= 0.9999, f"Qwen3-32B mb=2 on vs off cos={cos_mb1_vs_mb0:.6f}"
    assert res_mb1["gen"] == res_mb0["gen"], "Qwen3-32B mb=2 on vs off greedy mismatch"
    assert res_mb1["tf_tokens"] == res_mb0["tf_tokens"], "Qwen3-32B mb=2 on vs off teacher-forced token mismatch"

    # 3. B=24 forced into bucket 48 (empty B half!) via ALIEN_SERVE_TEST_MIN_BUCKET=48
    _, _, b24_res, _, _ = run_isolated_subtest(
        "b24_min_bucket48_32b",
        args,
        env_extra={"ALIEN_SERVE_TEST_MIN_BUCKET": "48"},
        expect_rc=0,
    )
    assert b24_res and b24_res.get("ok"), f"B=24 forced bucket 48 failed: {b24_res}"

    # 4. Production KV capacity at the Gate B setting (--gpu-mem-util-milli 900, uncapped pool)
    kv_cap = measure_kv_capacity(lib, mdir, dev_ids, util=0.90)

    print(
        f"[PASS] Gate A parity_32b: TP2 prefill cos(FP32)={res_mb1['prefill_cos_fp32']:.6f} (PT-BF16 {res_mb1['prefill_cos_bf16']:.6f}, "
        f"max_abs {res_mb1['prefill_max_abs_diff_bf16']}) tf8_min cos(FP32)={res_mb1['tf8_min_cos_fp32']:.6f} "
        f"(PT-BF16 itself {res_mb1['tf8_pt_bf16_min_cos_fp32']:.6f}) panel err ratio={res_mb1['panel_geo_err_ratio_vs_ptbf16']} "
        f"tp1_gqa8 cos(FP32)={tp1_gqa8_cos:.6f} mb1_vs_mb0={cos_mb1_vs_mb0:.6f} B=3/33/24->48 OK "
        f"greedy TF exact={res_mb1['greedy_tf_exact_32']}/32 ties={len(res_mb1['greedy_certified_ties'])} KV={kv_cap}"
    )
    return {
        "reference": {"fp32_device": ref["fp32_device"], "pt_bf16_vs_fp32_greedy_match_32": sum(
            1 for a, b in zip(p0["gen"], ref["fp32_gen0"]) if a == b)},
        "tp1_gqa8_prefill_cos_fp32": round(tp1_gqa8_cos, 6),
        "tp1_gqa8_prefill_cos_bf16": round(tp1_gqa8_cos_bf16, 6),
        "tp2_mb1": _strip(res_mb1),
        "tp2_mb0": _strip(res_mb0),
        "mb1_vs_mb0_cos": round(cos_mb1_vs_mb0, 6),
        "b24_forced_bucket48": b24_res,
        "kv_capacity": kv_cap,
    }


def measure_kv_capacity(lib, mdir, dev_ids, util=0.90):
    """Creates the engine with an uncapped KV pool (max_kv_blocks=0) at the Gate B memory setting and
    reports the exact KV capacity; asserts it covers at least one full 8192-token context."""
    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, device_ids=dev_ids)
    minfo = AsModelInfo()
    tpinfo = make_tp_info()
    eng = lib.as_engine_create_ex(mdir.encode(), util, 0, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, f"KV capacity probe create_ex failed for {mdir}"
    try:
        assert minfo.kv_capacity_tokens == minfo.num_kv_blocks * AS_BLOCK_SIZE
        assert minfo.kv_capacity_tokens >= 8192, f"KV capacity {minfo.kv_capacity_tokens} < 8192 tokens"
        return {
            "gpu_mem_util": util,
            "num_kv_blocks": minfo.num_kv_blocks,
            "kv_capacity_tokens": minfo.kv_capacity_tokens,
            "kv_cache_bytes_total": minfo.kv_cache_bytes,
            "weight_bytes_total": minfo.weight_bytes,
            "total_gpu_mem_bytes": tpinfo.total_gpu_mem_bytes,
        }
    finally:
        lib.as_engine_destroy(eng)


# ============================================================================
# Suite 4: Qwen3-32B-AWQ (All 4 Projections Dequant + Marlin V4 GEMM Parity)
# ============================================================================
def dequant_awq_tensor_fp32(mdir, weight_map, prefix):
    shifts = [0, 16, 4, 20, 8, 24, 12, 28]
    with safe_open(os.path.join(mdir, weight_map[prefix + ".qweight"]), framework="pt") as f:
        qw = f.get_tensor(prefix + ".qweight").numpy().astype(np.uint32)
    with safe_open(os.path.join(mdir, weight_map[prefix + ".qzeros"]), framework="pt") as f:
        qz = f.get_tensor(prefix + ".qzeros").numpy().astype(np.uint32)
    with safe_open(os.path.join(mdir, weight_map[prefix + ".scales"]), framework="pt") as f:
        sc = f.get_tensor(prefix + ".scales").to(torch.float32).numpy()

    K, N8 = qw.shape
    N = N8 * 8
    G = qz.shape[0]
    group_size = K // G
    w_q = np.zeros((K, N), dtype=np.int32)
    z_q = np.zeros((G, N), dtype=np.int32)
    for j, sh in enumerate(shifts):
        w_q[:, j::8] = ((qw >> sh) & 0xF).astype(np.int32)
        z_q[:, j::8] = ((qz >> sh) & 0xF).astype(np.int32)
    z_exp = np.repeat(z_q, group_size, axis=0)
    sc_exp = np.repeat(sc, group_size, axis=0)
    # Exact AutoAWQ FP16 scale arithmetic: (q - z) * scale_fp16, transposed to [N, K]
    return np.ascontiguousarray(((w_q - z_exp).astype(np.float32) * sc_exp).T, dtype=np.float32)


def make_patched_model_dir(src_dir, tmp_root, cfg_patch=None, tensor_patch_fn=None):
    dst = os.path.join(tmp_root, f"patched_{random.randint(100000, 999999)}")
    os.makedirs(dst, exist_ok=True)
    for fn in os.listdir(src_dir):
        src_p = os.path.join(src_dir, fn)
        dst_p = os.path.join(dst, fn)
        if fn == "config.json" and cfg_patch is not None:
            cfg = json.load(open(src_p))
            cfg_patch(cfg)
            with open(dst_p, "w") as out_f:
                json.dump(cfg, out_f, indent=2)
        else:
            os.symlink(src_p, dst_p)
    if tensor_patch_fn is not None:
        tensor_patch_fn(src_dir, dst)
    return dst


def suite_awq_32b(args):
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-32B-AWQ")
    weight_map = json.load(open(os.path.join(mdir, "model.safetensors.index.json")))["weight_map"]
    dev_ids = parse_device_ids(args.tp_devices)
    with safe_open(os.path.join(mdir, weight_map["model.layers.0.self_attn.q_proj.scales"]), framework="pt") as f:
        scale_dtype = str(f.get_slice("model.layers.0.self_attn.q_proj.scales").get_dtype())

    # Independent FP16-scale dequant oracle for ALL 4 projections on layer 0
    q_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.self_attn.q_proj")
    k_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.self_attn.k_proj")
    v_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.self_attn.v_proj")
    qkv_ref = np.ascontiguousarray(np.concatenate([q_ref, k_ref, v_ref], axis=0), dtype=np.float32)
    o_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.self_attn.o_proj")
    gate_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.mlp.gate_proj")
    up_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.mlp.up_proj")
    gate_up_ref = np.ascontiguousarray(np.concatenate([gate_ref, up_ref], axis=0), dtype=np.float32)
    down_ref = dequant_awq_tensor_fp32(mdir, weight_map, "model.layers.0.mlp.down_proj")

    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, enable_mb_overlap=1, device_ids=dev_ids)
    minfo = AsModelInfo()
    tpinfo = make_tp_info()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.88, 1024, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, "awq_32b: as_engine_create_ex TP=2 failed"

    proj_errs = {}
    try:
        assert minfo.quant_mode == AS_QUANT_AWQ_INT4
        proj_specs = [
            (0, "qkv", qkv_ref),
            (1, "o", o_ref),
            (2, "gate_up", gate_up_ref),
            (3, "down", down_ref),
        ]
        for pid, pname, arr in proj_specs:
            err = float(
                lib.as_engine_verify_awq_proj(
                    eng, 0, pid, arr.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), arr.shape[0], arr.shape[1]
                )
            )
            assert err == 0.0, f"AWQ proj {pid} ({pname}) dequant err={err} != 0.0"
            proj_errs[pname] = err

        # Marlin V4 / GEMV / dequant+cuBLASLt GEMM parity vs FP32 matmul (production dispatch, ALL ranks,
        # ALL 4 projections, layers 0 and L/2), M = 1, 16, 32, 64, 384 (Marlin upper bound), 385 (cuBLASLt)
        gemm_res = {}
        mid = minfo.num_hidden_layers // 2
        mid_refs = None
        rng_g = np.random.default_rng(20261218)
        for layer in (0, mid):
            if layer == 0:
                refs = [(0, "qkv", qkv_ref), (1, "o", o_ref), (2, "gate_up", gate_up_ref), (3, "down", down_ref)]
            else:
                pre = f"model.layers.{layer}"
                mid_refs = [
                    (0, "qkv", np.concatenate([dequant_awq_tensor_fp32(mdir, weight_map, f"{pre}.self_attn.{x}_proj") for x in ("q", "k", "v")], axis=0)),
                    (1, "o", dequant_awq_tensor_fp32(mdir, weight_map, f"{pre}.self_attn.o_proj")),
                    (2, "gate_up", np.concatenate([dequant_awq_tensor_fp32(mdir, weight_map, f"{pre}.mlp.{x}_proj") for x in ("gate", "up")], axis=0)),
                    (3, "down", dequant_awq_tensor_fp32(mdir, weight_map, f"{pre}.mlp.down_proj")),
                ]
                refs = mid_refs
            for pid, pname, W in refs:
                Nf, Kf = W.shape
                W64 = W.astype(np.float64)
                for m_sz in (1, 16, 32, 64, 384, 385):
                    x = rng_g.standard_normal((m_sz, Kf)).astype(np.float32)
                    # a few massive-activation outlier channels (Qwen-style) on top of N(0, 1)
                    x[:, rng_g.choice(Kf, 4, replace=False)] *= 40.0
                    x_bf = torch.from_numpy(x).to(torch.bfloat16).float().numpy()
                    y = np.zeros((m_sz, Nf), dtype=np.float32)
                    grc = lib.as_engine_verify_awq_gemm(
                        eng, layer, pid, m_sz, np.ascontiguousarray(x_bf).ctypes.data_as(ctypes.POINTER(ctypes.c_float)),
                        y.ctypes.data_as(ctypes.POINTER(ctypes.c_float)))
                    assert grc == 0, f"as_engine_verify_awq_gemm(layer={layer}, {pname}, M={m_sz}) rc={grc}"
                    y_ref = x_bf.astype(np.float64) @ W64.T
                    c = cosine_sim(y.ravel(), y_ref.ravel())
                    rel = float(np.linalg.norm(y - y_ref) / np.linalg.norm(y_ref))
                    assert np.all(np.isfinite(y)) and c >= 0.9999, (
                        f"AWQ GEMM parity vs FP32 matmul < 0.9999: layer={layer} {pname} M={m_sz} cos={c:.6f} rel_l2={rel:.2e}"
                    )
                    gemm_res[f"L{layer}_{pname}_M{m_sz}"] = {"cos": round(c, 7), "rel_l2": float(f"{rel:.3e}")}
        gemm_min_cos = min(v["cos"] for v in gemm_res.values())
        del mid_refs

        # Negative NaN / Inf rejection on as_engine_verify_awq_proj
        o_bad = o_ref.copy()
        o_bad[0, 0] = np.float32("nan")
        rc_nan = float(lib.as_engine_verify_awq_proj(eng, 0, 1, o_bad.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), o_bad.shape[0], o_bad.shape[1]))
        assert rc_nan < 0.0, f"as_engine_verify_awq_proj failed to reject NaN: rc={rc_nan}"
        o_bad[0, 0] = np.float32("inf")
        rc_inf = float(lib.as_engine_verify_awq_proj(eng, 0, 1, o_bad.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), o_bad.shape[0], o_bad.shape[1]))
        assert rc_inf < 0.0, f"as_engine_verify_awq_proj failed to reject Inf: rc={rc_inf}"

        # Marlin V4 GEMM batch parity across M=1, 16, 32, 64 + prefill boundary 384 vs 385 + TP bit-exactness
        tok = AutoTokenizer.from_pretrained(mdir)
        ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
        V = minfo.vocab_size

        # Prefill 64 identical sequences into slots 0..63
        out_p64, bmap64, next_pb = prefill_batch(lib, eng, [ids] * 64, list(range(64)), 0, slot=0)
        verify_tp_parity(lib, eng, 64 * len(ids), 64, label="awq32b_prefill_64")
        t0 = out_p64[0]
        assert "Tokyo" in tok.decode([t0]), f"Qwen3-32B-AWQ incoherent top1: {tok.decode([t0])!r}"

        def run_dec_m(m_sz):
            out_m, _ = decode_batch(
                lib, eng, [t0] * m_sz, [len(ids)] * m_sz, list(range(m_sz)), bmap64, next_pb, slot=1
            )
            verify_tp_parity(lib, eng, m_sz, m_sz, label=f"awq32b_marlin_M{m_sz}")
            logits = copy_logits(lib, eng, 0, V)
            assert np.all(np.isfinite(logits))
            return logits, out_m[0]

        l_m1, t_m1 = run_dec_m(1)
        l_m16, t_m16 = run_dec_m(16)
        l_m32, t_m32 = run_dec_m(32)
        l_m64, t_m64 = run_dec_m(64)

        # End-to-end 64-layer logits across GEMM kernels (GEMV M=1 vs Marlin M=16/32/64) are reported;
        # the spec's >= 0.9999 Marlin V4 parity is asserted per GEMM against an FP32 matmul below
        # (end-to-end cross-kernel cos is bounded by BF16 chaos: plain BF16 Qwen3-32B shows M=1 vs M=8
        # end-to-end cos ~0.9996 with no quantization at all). Top-1 must be identical across M.
        cos16 = cosine_sim(l_m1, l_m16)
        cos32 = cosine_sim(l_m1, l_m32)
        cos64 = cosine_sim(l_m1, l_m64)
        assert t_m1 == t_m16 == t_m32 == t_m64, (
            f"Qwen3-32B-AWQ Marlin V4 top1 mismatch: {(t_m1, t_m16, t_m32, t_m64)}"
        )

        # Prefill 384 (Marlin V4 upper boundary) vs 385 (production dequant-to-BF16 + cuBLASLt)
        for ss in range(64):
            lib.as_engine_clear_seq_slot(eng, ss)

        def run_prefill_toks(total_tokens, check_slice1=False, expect_sched=None):
            desc = lib.as_engine_get_desc_buf(eng, 0).contents
            reset_desc(desc, 0, is_pure_decode=0)
            rem = total_tokens
            half = total_tokens // 2
            slot_i = 80
            off = 0
            blk_cur = 300
            first_logit = False
            slice1_logit = False
            used_slots = []
            while rem > 0:
                chunk = len(ids) if rem >= len(ids) else rem
                cb = (chunk + AS_BLOCK_SIZE - 1) // AS_BLOCK_SIZE
                for lb in range(cb):
                    desc_add_delta(desc, slot_i, lb, blk_cur)
                    blk_cur += 1
                for i in range(chunk):
                    desc_add_token(desc, int(ids[i]), i, slot_i, -1)
                desc_add_prefill(desc, slot_i, off, chunk, chunk)
                if not first_logit:
                    desc_add_logits(desc, off + chunk - 1, temp=0.0, top_p=1.0, top_k=0, seed=42, abs_pos=chunk - 1)
                    first_logit = True
                elif check_slice1 and not slice1_logit and off >= half and chunk == len(ids):
                    desc_add_logits(desc, off + chunk - 1, temp=0.0, top_p=1.0, top_k=0, seed=42, abs_pos=chunk - 1)
                    slice1_logit = True
                used_slots.append(slot_i)
                off += chunk
                rem -= chunk
                slot_i += 1
            if check_slice1:
                assert slice1_logit, f"AWQ prefill M={total_tokens}: failed to place complete prompt inside slice 1 [half={half}..{total_tokens - 1}]"
            assert lib.as_engine_launch_step(eng, 0) == 0
            assert lib.as_engine_wait_step(eng, 0) == 0
            sched_got = get_tp_info(lib, eng).last_step_schedule
            if expect_sched is not None:
                assert sched_got == expect_sched, (
                    f"AWQ prefill M={total_tokens}: expected schedule {expect_sched}, got {sched_got}"
                )
            n_log = 2 if check_slice1 else 1
            verify_tp_parity(lib, eng, total_tokens, n_log, label=f"awq32b_prefill_{total_tokens}")
            lg = copy_logits(lib, eng, 0, V)
            res = lib.as_engine_get_result_buf(eng, 0).contents
            tok_out = int(res.sampled_tokens[0])
            lg_s1 = copy_logits(lib, eng, 1, V) if check_slice1 else None
            tok_s1 = int(res.sampled_tokens[1]) if check_slice1 else None
            for ss in used_slots:
                lib.as_engine_clear_seq_slot(eng, ss)
            if check_slice1:
                return lg, tok_out, lg_s1, tok_s1, sched_got
            return lg, tok_out

        # Independent non-MB2 single-prompt prefill reference (M = len(ids) < 192 -> non-MB2 schedule)
        l_ref_s1, t_ref_s1 = run_prefill_toks(len(ids))
        ref_sched = get_tp_info(lib, eng).last_step_schedule
        assert ref_sched != AS_TP_SCHED_DMA_MB2, f"Single-prompt ref unexpectedly ran MB2 (sched={ref_sched})"
        assert np.all(np.isfinite(l_ref_s1)) and t_ref_s1 == t0, f"Single-prompt ref mismatch: {t_ref_s1} != {t0}"

        l_384, t_384 = run_prefill_toks(384)
        l_385, t_385 = run_prefill_toks(385)
        cos_384_385 = cosine_sim(l_384, l_385)
        assert cos_384_385 >= 0.9995 and t_384 == t_385 == t0, (
            f"AWQ 384 vs 385 mismatch: cos={cos_384_385:.6f} t384={t_384} t385={t_385} t0={t0}"
        )

        # C2 regression: TP=2 MB2 AWQ prefill across the half=127/128 boundary (M = 254, 255, 256, 257).
        # Explicitly verifies AS_TP_SCHED_DMA_MB2 AND compares both slice 0 and a complete prompt wholly in
        # slice 1 [floor(M/2)..M-1] (including odd M=255 and M=257) against the non-MB2 single-prompt ref.
        prefill_mb2_cos = {}
        for m_mb2 in (254, 255, 256, 257):
            l_mb2, t_mb2, l_mb2_s1, t_mb2_s1, sc_mb2 = run_prefill_toks(
                m_mb2, check_slice1=True, expect_sched=AS_TP_SCHED_DMA_MB2
            )
            assert sc_mb2 == AS_TP_SCHED_DMA_MB2
            c_mb2_s0 = cosine_sim(l_mb2, l_ref_s1)
            c_mb2_s1 = cosine_sim(l_mb2_s1, l_ref_s1)
            c_mb2_385 = cosine_sim(l_mb2, l_385)
            assert np.all(np.isfinite(l_mb2)) and c_mb2_s0 >= 0.9995 and c_mb2_385 >= 0.9995 and t_mb2 == t0, (
                f"AWQ TP=2 MB2 prefill M={m_mb2} slice0 mismatch: cos_ref={c_mb2_s0:.6f} cos_385={c_mb2_385:.6f} tok={t_mb2} != {t0}"
            )
            assert np.all(np.isfinite(l_mb2_s1)) and c_mb2_s1 >= 0.9995 and t_mb2_s1 == t_ref_s1 == t0, (
                f"AWQ TP=2 MB2 prefill M={m_mb2} slice1 mismatch vs non-MB2 ref: cos={c_mb2_s1:.6f} tok={t_mb2_s1} != {t_ref_s1}"
            )
            prefill_mb2_cos[f"M{m_mb2}"] = {"s0": round(c_mb2_s0, 6), "s1": round(c_mb2_s1, 6)}

        # Direct FP32 matmul oracle sanity check on dequantized q_proj (non-circular reference)
        rng = np.random.default_rng(1234)
        x_test = rng.standard_normal((16, q_ref.shape[1])).astype(np.float32)
        y_fp32 = x_test @ q_ref.T
        y_bf16 = (
            torch.from_numpy(x_test).to(torch.bfloat16).float().numpy()
            @ torch.from_numpy(q_ref).to(torch.bfloat16).float().numpy().T
        )
        fp32_vs_bf16_cos = cosine_sim(y_fp32.ravel(), y_bf16.ravel())
        assert fp32_vs_bf16_cos >= 0.9999, f"FP32 vs BF16 q_proj matmul cos={fp32_vs_bf16_cos:.6f}"
    finally:
        lib.as_engine_destroy(eng)

    # C1 regression: TP=1 AWQ decode at B = 192, 193, 256 (graphs on & off, capture + cached replay) vs M=1 reference
    tp1_dec_cos = {}
    tp1_dec_logits = {}
    for en_g in (1, 0):
        cfg1 = make_tp_config(tp_size=1, device_ids=[dev_ids[0]] if dev_ids else None)
        minfo1 = AsModelInfo()
        eng1 = lib.as_engine_create_ex(mdir.encode(), 0.88, 1024, en_g, ctypes.byref(cfg1), ctypes.byref(minfo1), None)
        assert eng1, f"awq_32b: TP=1 create_ex(graphs={en_g}) failed"
        try:
            out_p256, bmap256, next_pb256 = prefill_batch(lib, eng1, [ids] * 256, list(range(256)), 0, slot=0)
            t0_1 = out_p256[0]
            caps_before_r1 = lib.as_engine_graph_captures(eng1)
            out_r1, _ = decode_batch(lib, eng1, [t0_1], [len(ids)], [0], bmap256, next_pb256, slot=1)
            assert lib.as_engine_last_step_used_graph(eng1) == en_g, (
                f"AWQ TP=1 decode M=1 graphs={en_g}: last_step_used_graph={lib.as_engine_last_step_used_graph(eng1)}"
            )
            assert lib.as_engine_graph_captures(eng1) - caps_before_r1 == en_g, (
                f"AWQ TP=1 decode M=1 graphs={en_g}: delta_captures={lib.as_engine_graph_captures(eng1) - caps_before_r1} != {en_g}"
            )
            l_r1 = copy_logits(lib, eng1, 0, minfo1.vocab_size)
            assert np.all(np.isfinite(l_r1))
            seen_bkts1 = set()
            for b_sz in (192, 193, 256):
                bkt = 192 if b_sz <= 192 else 256
                for rep in (0, 1):
                    caps_pre = lib.as_engine_graph_captures(eng1)
                    out_b, _ = decode_batch(
                        lib, eng1, [t0_1] * b_sz, [len(ids)] * b_sz, list(range(b_sz)), bmap256, next_pb256, slot=1
                    )
                    used_g = lib.as_engine_last_step_used_graph(eng1)
                    delta_caps = lib.as_engine_graph_captures(eng1) - caps_pre
                    exp_delta = 1 if (en_g == 1 and rep == 0 and bkt not in seen_bkts1) else 0
                    if en_g == 1:
                        seen_bkts1.add(bkt)
                    assert used_g == en_g, (
                        f"AWQ TP=1 decode B={b_sz} rep={rep} graphs={en_g}: last_step_used_graph={used_g} != {en_g}"
                    )
                    assert delta_caps == exp_delta, (
                        f"AWQ TP=1 decode B={b_sz} rep={rep} graphs={en_g}: delta_captures={delta_caps} != {exp_delta}"
                    )
                    l_b = copy_logits(lib, eng1, 0, minfo1.vocab_size)
                    c_b = cosine_sim(l_b, l_r1)
                    c_thr = 0.995 if (bkt if en_g == 1 else b_sz) >= 256 else 0.9990
                    assert np.all(np.isfinite(l_b)) and c_b >= c_thr and out_b[0] == out_r1[0], (
                        f"AWQ TP=1 decode B={b_sz} rep={rep} graphs={en_g} mismatch vs M=1: cos={c_b:.6f} < {c_thr} tok={out_b[0]} != {out_r1[0]}"
                    )
                    if rep == 1:
                        tp1_dec_cos[f"g{en_g}_B{b_sz}"] = round(c_b, 6)
                        tp1_dec_logits[(en_g, b_sz)] = l_b
            for ss in range(256):
                lib.as_engine_clear_seq_slot(eng1, ss)
        finally:
            lib.as_engine_destroy(eng1)
    assert cosine_sim(tp1_dec_logits[(1, 193)], tp1_dec_logits[(1, 256)]) >= 0.9999, "AWQ TP=1 bucket-256 padding mismatch (B=193 vs B=256 graphs=1)"
    assert cosine_sim(tp1_dec_logits[(1, 192)], tp1_dec_logits[(0, 192)]) >= 0.9999 and cosine_sim(tp1_dec_logits[(1, 256)], tp1_dec_logits[(0, 256)]) >= 0.9999, "AWQ TP=1 graphs=1 vs graphs=0 mismatch"

    # C1 regression: TP=2 AWQ decode at B = 192, 193, 256 with --disable-mb-overlap (graphs on & off, capture + replay)
    tp2_nomb_dec_cos = {}
    for en_g in (1, 0):
        cfg_nomb = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, enable_mb_overlap=0, device_ids=dev_ids)
        minfo2 = AsModelInfo()
        tpinfo2 = make_tp_info()
        eng2 = lib.as_engine_create_ex(
            mdir.encode(), 0.88, 1024, en_g, ctypes.byref(cfg_nomb), ctypes.byref(minfo2), ctypes.byref(tpinfo2)
        )
        assert eng2, f"awq_32b: TP=2 mb=0 create_ex(graphs={en_g}) failed"
        try:
            exp_sched = AS_TP_SCHED_DMA_SINGLE if (tpinfo2.p2p_all_pairs and tpinfo2.peer_dma_qualified) else AS_TP_SCHED_HOST_DMA
            exp_graph_large = en_g if exp_sched != AS_TP_SCHED_HOST_DMA else 0
            out_p256, bmap256, next_pb256 = prefill_batch(lib, eng2, [ids] * 256, list(range(256)), 0, slot=0)
            t0_2 = out_p256[0]
            caps_before_r2 = lib.as_engine_graph_captures(eng2)
            out_r2, _ = decode_batch(lib, eng2, [t0_2], [len(ids)], [0], bmap256, next_pb256, slot=1)
            assert get_tp_info(lib, eng2).last_step_schedule == AS_TP_SCHED_FUSED
            assert lib.as_engine_last_step_used_graph(eng2) == en_g
            assert lib.as_engine_graph_captures(eng2) - caps_before_r2 == en_g, (
                f"AWQ TP=2 decode M=1 graphs={en_g}: delta_captures={lib.as_engine_graph_captures(eng2) - caps_before_r2} != {en_g}"
            )
            verify_tp_parity(lib, eng2, 1, 1, label=f"awq32b_nomb_g{en_g}_M1")
            l_r2 = copy_logits(lib, eng2, 0, minfo2.vocab_size)
            assert np.all(np.isfinite(l_r2))
            seen_bkts2 = set()
            for b_sz in (192, 193, 256):
                bkt = 192 if b_sz <= 192 else 256
                for rep in (0, 1):
                    caps_pre2 = lib.as_engine_graph_captures(eng2)
                    out_b2, _ = decode_batch(
                        lib, eng2, [t0_2] * b_sz, [len(ids)] * b_sz, list(range(b_sz)), bmap256, next_pb256, slot=1
                    )
                    sched2 = get_tp_info(lib, eng2).last_step_schedule
                    used_g2 = lib.as_engine_last_step_used_graph(eng2)
                    delta_caps2 = lib.as_engine_graph_captures(eng2) - caps_pre2
                    exp_delta2 = 1 if (exp_graph_large == 1 and rep == 0 and bkt not in seen_bkts2) else 0
                    if exp_graph_large == 1:
                        seen_bkts2.add(bkt)
                    assert sched2 == exp_sched, (
                        f"AWQ TP=2 mb=0 decode B={b_sz} rep={rep} graphs={en_g}: sched={sched2} != {exp_sched}"
                    )
                    assert used_g2 == exp_graph_large, (
                        f"AWQ TP=2 mb=0 decode B={b_sz} rep={rep} graphs={en_g}: last_step_used_graph={used_g2} != {exp_graph_large}"
                    )
                    assert delta_caps2 == exp_delta2, (
                        f"AWQ TP=2 mb=0 decode B={b_sz} rep={rep} graphs={en_g}: delta_captures={delta_caps2} != {exp_delta2}"
                    )
                    verify_tp_parity(lib, eng2, b_sz, b_sz, label=f"awq32b_nomb_g{en_g}_B{b_sz}_r{rep}")
                    l_b2 = copy_logits(lib, eng2, 0, minfo2.vocab_size)
                    c_b2 = cosine_sim(l_b2, l_r2)
                    assert np.all(np.isfinite(l_b2)) and c_b2 >= 0.9990 and out_b2[0] == out_r2[0], (
                        f"AWQ TP=2 mb=0 decode B={b_sz} rep={rep} graphs={en_g} mismatch vs M=1: cos={c_b2:.6f} tok={out_b2[0]} != {out_r2[0]}"
                    )
                    if rep == 1:
                        tp2_nomb_dec_cos[f"g{en_g}_B{b_sz}"] = round(c_b2, 6)
            for ss in range(256):
                lib.as_engine_clear_seq_slot(eng2, ss)
        finally:
            lib.as_engine_destroy(eng2)

    # Production KV capacity at the Gate B setting (--gpu-mem-util-milli 900, uncapped pool)
    kv_cap = measure_kv_capacity(lib, mdir, dev_ids, util=0.90)

    # Negative fail-closed tests: FP8 config, non-F16 AWQ scales, out-of-range AWQ scales (>4096.0)
    with tempfile.TemporaryDirectory(prefix="as_awq_neg_") as tmpd:
        # 1. Reserved FP8 quantization_config -> fail closed
        fp8_dir = make_patched_model_dir(
            mdir,
            tmpd,
            cfg_patch=lambda c: c.__setitem__("quantization_config", {"quant_method": "fp8"}),
        )
        eng_fp8 = lib.as_engine_create_ex(fp8_dir.encode(), 0.5, 64, 0, ctypes.byref(cfg), ctypes.byref(minfo), None)
        assert not eng_fp8, "Expected FP8 quantization_config to fail closed"

        # 2. Non-F16 (F32) AWQ scale tensor -> fail closed
        shard_name = weight_map["model.layers.0.self_attn.q_proj.scales"]

        def patch_f32_scale(src, dst):
            os.unlink(os.path.join(dst, shard_name))
            tensors = {}
            with safe_open(os.path.join(src, shard_name), framework="pt") as f:
                for k in f.keys():
                    t = f.get_tensor(k)
                    if k == "model.layers.0.self_attn.q_proj.scales":
                        t = t.to(torch.float32)
                    tensors[k] = t
            save_safetensors(tensors, os.path.join(dst, shard_name))

        f32_dir = make_patched_model_dir(mdir, tmpd, tensor_patch_fn=patch_f32_scale)
        eng_f32 = lib.as_engine_create_ex(f32_dir.encode(), 0.5, 64, 0, ctypes.byref(cfg), ctypes.byref(minfo), None)
        assert not eng_f32, "Expected non-F16 (F32) AWQ scales to fail closed"

        # 3. Out-of-range AWQ scale (|scale| > 4096.0) -> fail closed
        def patch_oob_scale(src, dst):
            os.unlink(os.path.join(dst, shard_name))
            tensors = {}
            with safe_open(os.path.join(src, shard_name), framework="pt") as f:
                for k in f.keys():
                    t = f.get_tensor(k)
                    if k == "model.layers.0.self_attn.q_proj.scales":
                        t = t.clone()
                        t.view(-1)[0] = torch.tensor(8192.0, dtype=torch.float16)
                    tensors[k] = t
            save_safetensors(tensors, os.path.join(dst, shard_name))

        oob_dir = make_patched_model_dir(mdir, tmpd, tensor_patch_fn=patch_oob_scale)
        eng_oob = lib.as_engine_create_ex(oob_dir.encode(), 0.5, 64, 0, ctypes.byref(cfg), ctypes.byref(minfo), None)
        assert not eng_oob, "Expected out-of-range AWQ scale (>4096.0) to fail closed"

        # 4. BF16 scale that is NOT exactly FP16-representable (sub-FP16-subnormal precision) -> fail closed
        inexact_val = torch.tensor(1.0e-6, dtype=torch.bfloat16)
        assert inexact_val.to(torch.float16).to(torch.bfloat16).item() != inexact_val.item()

        def patch_bf16_inexact_scale(src, dst):
            os.unlink(os.path.join(dst, shard_name))
            tensors = {}
            with safe_open(os.path.join(src, shard_name), framework="pt") as f:
                for k in f.keys():
                    t = f.get_tensor(k)
                    if k == "model.layers.0.self_attn.q_proj.scales":
                        t = t.to(torch.bfloat16).clone()
                        t.view(-1)[0] = inexact_val
                    tensors[k] = t
            save_safetensors(tensors, os.path.join(dst, shard_name))

        inx_dir = make_patched_model_dir(mdir, tmpd, tensor_patch_fn=patch_bf16_inexact_scale)
        eng_inx = lib.as_engine_create_ex(inx_dir.encode(), 0.5, 64, 0, ctypes.byref(cfg), ctypes.byref(minfo), None)
        assert not eng_inx, "Expected non-FP16-exact BF16 AWQ scale to fail closed"

    print(
        f"[PASS] Gate A awq_32b: 4/4 proj exact 0.000000 ({proj_errs}) | "
        f"GEMM vs FP32 min cos={gemm_min_cos:.7f} ({len(gemm_res)} cells) | e2e cos M1vM16={cos16:.6f} M32={cos32:.6f} M64={cos64:.6f} 384v385={cos_384_385:.6f} | "
        f"FP8/F32-scale/OOB-scale/BF16-inexact-scale fail-closed OK (checkpoint scales={scale_dtype})"
    )
    return {
        "proj_max_abs_err": proj_errs,
        "gemm_vs_fp32": gemm_res,
        "gemm_vs_fp32_min_cos": gemm_min_cos,
        "e2e_logits_cos_m1_m16": round(cos16, 6),
        "e2e_logits_cos_m1_m32": round(cos32, 6),
        "e2e_logits_cos_m1_m64": round(cos64, 6),
        "cos_384_385": round(cos_384_385, 6),
        "prefill_mb2_254_257_cos": prefill_mb2_cos,
        "tp1_decode_192_193_256_cos": tp1_dec_cos,
        "tp2_nomb_decode_256_cos": tp2_nomb_dec_cos,
        "fp32_matmul_cos": round(fp32_vs_bf16_cos, 6),
        "neg_fail_closed": ["fp8", "f32_scale", "oob_scale", "bf16_non_fp16_exact_scale"],
        "kv_capacity": kv_cap,
        "scale_dtype": scale_dtype,
    }


# ============================================================================
# Suite 4b (stretch): Llama-3.1-70B-Instruct-AWQ TP=2 smoke
# ============================================================================
def suite_llama70b_smoke(args):
    mdir = os.path.join(args.models_dir, "Llama-3.1-70B-Instruct-AWQ")
    lib = load_cuda_lib(args.so)
    dev_ids = parse_device_ids(args.tp_devices)
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, enable_mb_overlap=1, device_ids=dev_ids)
    minfo = AsModelInfo()
    tpinfo = make_tp_info()
    t0 = time.perf_counter()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.90, 0, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
    create_s = time.perf_counter() - t0
    assert eng, "llama70b_smoke: as_engine_create_ex TP=2 failed"
    try:
        assert minfo.arch == AS_ARCH_LLAMA3 and minfo.quant_mode == AS_QUANT_AWQ_INT4 and tpinfo.tp_size == 2
        assert minfo.kv_capacity_tokens == minfo.num_kv_blocks * AS_BLOCK_SIZE and minfo.kv_capacity_tokens >= 8192
        out0, bmap, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0)
        verify_tp_parity(lib, eng, len(ids), 1, label="llama70b_prefill")
        gen = [out0[0]]
        pos = len(ids)
        scheds = []
        for step in range(8):
            o, next_pb = decode_batch(lib, eng, [gen[-1]], [pos], [0], bmap, next_pb, slot=(step + 1) & 1)
            verify_tp_parity(lib, eng, 1, 1, label=f"llama70b_decode_{step}")
            lg = copy_logits(lib, eng, 0, minfo.vocab_size)
            assert np.all(np.isfinite(lg))
            scheds.append(get_tp_info(lib, eng).last_step_schedule)
            gen.append(o[0])
            pos += 1
        text = tok.decode(gen)
        assert "Tokyo" in text, f"Llama-3.1-70B-AWQ incoherent continuation: {text!r}"
    finally:
        lib.as_engine_destroy(eng)
    print(f"[PASS] Gate A llama70b_smoke (stretch): KV={minfo.num_kv_blocks} blocks ({minfo.kv_capacity_tokens} tokens), "
          f"prefill + 8 decode mismatch_bits=0 nonfinite=0, text={text!r}")
    return {"create_s": round(create_s, 1), "num_kv_blocks": minfo.num_kv_blocks, "kv_capacity_tokens": minfo.kv_capacity_tokens,
            "weight_bytes_total": minfo.weight_bytes, "kv_cache_bytes_total": minfo.kv_cache_bytes,
            "load_ms": round(minfo.load_time_ms), "graph_capture_ms": round(minfo.graph_capture_ms),
            "text": text, "tokens": gen, "decode_schedules": scheds}


# ============================================================================
# Suite 5: Routing, Perturbation, Padding & Sparse Logits-Gen Stress
# ============================================================================
def subtest_routing_matrix(args):
    """Tests AUTO, P2P, HOST, DMA (mb=2 on/off), chunked prefill, padded buckets, eager M=33 dirtying, dup logits."""
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
    dev_ids = parse_device_ids(args.tp_devices)
    verified_cells = []

    # Reference token from AUTO B=1
    ref_tok_prefill = None
    ref_tok_dec1 = None

    matrix = [
        ("AUTO_mb1", AS_TP_TRANSPORT_AUTO, 1, 1, AS_TP_SCHED_FUSED, 48, AS_TP_SCHED_DMA_MB2),
        ("P2P_mb1", AS_TP_TRANSPORT_P2P, 1, 1, AS_TP_SCHED_FUSED, 48, AS_TP_SCHED_DMA_MB2),
        ("HOST_mb0", AS_TP_TRANSPORT_HOST, 0, 1, AS_TP_SCHED_FUSED, 64, AS_TP_SCHED_HOST_DMA),
        ("DMA_mb1", AS_TP_TRANSPORT_DMA, 1, 4, AS_TP_SCHED_DMA_SINGLE, 48, AS_TP_SCHED_DMA_MB2),
        ("DMA_mb0", AS_TP_TRANSPORT_DMA, 0, 4, AS_TP_SCHED_DMA_SINGLE, 48, AS_TP_SCHED_DMA_SINGLE),
    ]

    for label, tmode, mb, b_small, exp_small_sched, b_large, exp_large_sched in matrix:
        cfg = make_tp_config(tp_size=2, transport_mode=tmode, enable_mb_overlap=mb, device_ids=dev_ids)
        minfo = AsModelInfo()
        tpinfo = make_tp_info()
        eng = lib.as_engine_create_ex(mdir.encode(), 0.85, 1024, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
        assert eng, f"routing_matrix {label}: create_ex failed"
        try:
            # 1. Chunked prefill (num_logits_rows == 0)
            out_chunk, bmap_c, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0, emit_logits=False)
            assert len(out_chunk) == 0
            verify_tp_parity(lib, eng, len(ids), 0, label=f"{label}_chunked_zero_logits")
            # Copy logits on row 0 must fail since last_completed_logits_rows == 0
            dummy = np.zeros(minfo.vocab_size, dtype=np.float32)
            rc_zero = lib.as_engine_copy_logits_fp32(eng, 0, dummy.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), minfo.vocab_size)
            assert rc_zero != 0, f"{label}: copy_logits_fp32 should fail after zero-logit chunked prefill"
            lib.as_engine_clear_seq_slot(eng, 0)

            # 2. Small decode bucket
            slots_s = list(range(b_small))
            out_ps, bmap_s, next_pb = prefill_batch(lib, eng, [ids] * b_small, slots_s, 0, slot=0)
            verify_tp_parity(lib, eng, b_small * len(ids), b_small, label=f"{label}_prefill_small")
            if ref_tok_prefill is None:
                ref_tok_prefill = out_ps[0]
            assert all(t == ref_tok_prefill for t in out_ps), f"{label} small prefill mismatch: {set(out_ps)} vs {ref_tok_prefill}"

            out_ds, _ = decode_batch(lib, eng, [ref_tok_prefill] * b_small, [len(ids)] * b_small, slots_s, bmap_s, next_pb, slot=1)
            verify_tp_parity(lib, eng, b_small, b_small, label=f"{label}_decode_small")
            info_s = get_tp_info(lib, eng)
            assert info_s.last_step_schedule == exp_small_sched, (
                f"{label} small B={b_small}: expected sched={exp_small_sched}, got {info_s.last_step_schedule}"
            )
            if ref_tok_dec1 is None:
                ref_tok_dec1 = out_ds[0]
            assert all(t == ref_tok_dec1 for t in out_ds), f"{label} small decode mismatch: {set(out_ds)} vs {ref_tok_dec1}"
            for ss in slots_s:
                lib.as_engine_clear_seq_slot(eng, ss)

            # 3. Large decode bucket
            slots_l = list(range(b_large))
            out_pl, bmap_l, next_pb = prefill_batch(lib, eng, [ids] * b_large, slots_l, 0, slot=0)
            verify_tp_parity(lib, eng, b_large * len(ids), b_large, label=f"{label}_prefill_large")
            out_dl, next_pb = decode_batch(lib, eng, [ref_tok_prefill] * b_large, [len(ids)] * b_large, slots_l, bmap_l, next_pb, slot=1)
            verify_tp_parity(lib, eng, b_large, b_large, label=f"{label}_decode_large")
            info_l = get_tp_info(lib, eng)
            assert info_l.last_step_schedule == exp_large_sched, (
                f"{label} large B={b_large}: expected sched={exp_large_sched}, got {info_l.last_step_schedule}"
            )
            assert all(t == ref_tok_dec1 for t in out_dl), f"{label} large decode mismatch"

            # 4. Eager M=33 (M_eff=48) right after M=64/48 dirties padding rows [33..48)
            if label in ("AUTO_mb1", "HOST_mb0", "DMA_mb1"):
                desc = lib.as_engine_get_desc_buf(eng, 0).contents
                reset_desc(desc, 0, is_pure_decode=0)  # eager path (not pure decode graph)
                for r in range(33):
                    ss = slots_l[r]
                    pos = len(ids) + 1
                    need_b = (pos // AS_BLOCK_SIZE) + 1
                    while len(bmap_l[ss]) < need_b:
                        lb = len(bmap_l[ss])
                        desc_add_delta(desc, ss, lb, next_pb)
                        bmap_l[ss].append(next_pb)
                        next_pb += 1
                    desc_add_token(desc, ref_tok_dec1, pos, ss, -1)
                    desc_add_decode(desc, ss, pos + 1)
                    desc_add_logits(desc, r, temp=0.0, top_p=1.0, top_k=0, seed=42, abs_pos=pos)
                assert lib.as_engine_launch_step(eng, 0) == 0
                assert lib.as_engine_wait_step(eng, 0) == 0
                verify_tp_parity(lib, eng, 33, 33, label=f"{label}_eager_M33_dirty_pad")
                res33 = lib.as_engine_get_result_buf(eng, 0).contents
                toks33 = [int(res33.sampled_tokens[i]) for i in range(33)]
                assert len(set(toks33)) == 1, f"{label} eager M=33 diverged: {set(toks33)}"

            # 5. Duplicate logits_tok_idx with num_logits_rows > num_tokens (num_tokens=1, num_logits_rows=2 in captured decode graph!)
            if label in ("AUTO_mb1", "DMA_mb1"):
                for ss in slots_l:
                    lib.as_engine_clear_seq_slot(eng, ss)
                out_p1, bmap_1, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0)
                desc = lib.as_engine_get_desc_buf(eng, 1).contents
                reset_desc(desc, 1, is_pure_decode=1)
                pos = len(ids)
                if (pos // AS_BLOCK_SIZE) + 1 > len(bmap_1[0]):
                    desc_add_delta(desc, 0, len(bmap_1[0]), next_pb)
                    bmap_1[0].append(next_pb)
                    next_pb += 1
                desc_add_token(desc, out_p1[0], pos, 0, -1)
                desc_add_decode(desc, 0, pos + 1)
                # Two logits rows pointing to the single token index 0!
                desc_add_logits(desc, 0, temp=0.0, top_p=1.0, top_k=0, seed=101, abs_pos=pos)
                desc_add_logits(desc, 0, temp=0.0, top_p=1.0, top_k=0, seed=102, abs_pos=pos)
                assert lib.as_engine_launch_step(eng, 1) == 0
                assert lib.as_engine_wait_step(eng, 1) == 0
                assert lib.as_engine_last_step_used_graph(eng) == 1, (
                    f"{label}_dup_logits_1to2_graph did NOT execute captured decode graph!"
                )
                verify_tp_parity(lib, eng, 1, 2, label=f"{label}_dup_logits_1to2_graph")
                res_dup = lib.as_engine_get_result_buf(eng, 1).contents
                assert res_dup.num_outputs == 2
                assert int(res_dup.sampled_tokens[0]) == int(res_dup.sampled_tokens[1]) == ref_tok_dec1

            verified_cells.append({
                "label": label,
                "small_sched": info_s.last_step_schedule,
                "large_sched": info_l.last_step_schedule,
                "small_transport": info_s.last_step_transport,
                "large_transport": info_l.last_step_transport,
            })
        finally:
            lib.as_engine_destroy(eng)

    print("SUBTEST_JSON:" + json.dumps({"ok": True, "cells": verified_cells}))


def subtest_no_p2p_and_no_dma_qual(args, mode):
    """Verifies forced no-P2P and forced !peer_dma_qualified fail-closed rules."""
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
    dev_ids = parse_device_ids(args.tp_devices)
    minfo = AsModelInfo()
    tpinfo = make_tp_info()

    # Forced P2P and forced DMA MUST BOTH fail closed when !p2p_all_pairs OR !peer_dma_qualified
    for forced_mode, mname in [(AS_TP_TRANSPORT_P2P, "P2P"), (AS_TP_TRANSPORT_DMA, "DMA")]:
        cfg = make_tp_config(tp_size=2, transport_mode=forced_mode, device_ids=dev_ids)
        eng_bad = lib.as_engine_create_ex(mdir.encode(), 0.85, 256, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
        assert not eng_bad, f"mode={mode}: forced {mname} must fail closed!"

    # AUTO must succeed and route to HostFused (small) and StagedHostDMA (large)
    cfg_auto = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, device_ids=dev_ids)
    eng = lib.as_engine_create_ex(mdir.encode(), 0.85, 512, 1, ctypes.byref(cfg_auto), ctypes.byref(minfo), ctypes.byref(tpinfo))
    assert eng, f"mode={mode}: AUTO fallback failed!"
    try:
        st_info = get_selftest_info(lib, eng)
        assert st_info["u64_atomic_ok"] == 1, f"mode={mode}: u64 atomicity self-test not OK: {st_info}"
        assert st_info["peer_dma_qualified"] == 0, f"mode={mode}: expected peer_dma_qualified==0, got {st_info}"
        if mode == "no_p2p":
            assert tpinfo.p2p_all_pairs == 0, f"Expected p2p_all_pairs==0, got {tpinfo.p2p_all_pairs}"
        else:
            assert tpinfo.p2p_all_pairs == 1, f"mode={mode}: expected p2p_all_pairs==1 (only DMA qual forced off), got {tpinfo.p2p_all_pairs}"
            assert tpinfo.mb_overlap_enabled == 0, f"mode={mode}: mb=2 must be disabled without PeerDMA qualification"
        # Small B=1 -> FUSED (HostFused or P2PFused)
        out_p, bmap, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0)
        verify_tp_parity(lib, eng, len(ids), 1, label=f"{mode}_prefill")
        decode_batch(lib, eng, [out_p[0]], [len(ids)], [0], bmap, next_pb, slot=1)
        verify_tp_parity(lib, eng, 1, 1, label=f"{mode}_decode_small")
        info_s = get_tp_info(lib, eng)
        assert info_s.last_step_schedule == AS_TP_SCHED_FUSED
        lib.as_engine_clear_seq_slot(eng, 0)

        # Large B=64 -> StagedHostDMA (AS_TP_SCHED_HOST_DMA)
        slots64 = list(range(64))
        out_p64, bmap64, next_pb = prefill_batch(lib, eng, [ids] * 64, slots64, 0, slot=0)
        decode_batch(lib, eng, [out_p64[0]] * 64, [len(ids)] * 64, slots64, bmap64, next_pb, slot=1)
        verify_tp_parity(lib, eng, 64, 64, label=f"{mode}_decode_large")
        info_l = get_tp_info(lib, eng)
        assert info_l.last_step_schedule == AS_TP_SCHED_HOST_DMA, (
            f"mode={mode}: expected AS_TP_SCHED_HOST_DMA for large B=64, got {info_l.last_step_schedule}"
        )
        print("SUBTEST_JSON:" + json.dumps({"ok": True, "mode": mode, "p2p": tpinfo.p2p_all_pairs, "large_sched": info_l.last_step_schedule}))
    finally:
        lib.as_engine_destroy(eng)


def subtest_logits_gen_boundary(args):
    """Tests seeded next_logits_gen crossing 2^31 and 2^32 with sparse idle rows & mixed greedy/stochastic steps."""
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
    dev_ids = parse_device_ids(args.tp_devices)

    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, enable_mb_overlap=1, device_ids=dev_ids)
    minfo = AsModelInfo()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.85, 512, 1, ctypes.byref(cfg), ctypes.byref(minfo), None)
    assert eng, "subtest_logits_gen_boundary: create_ex failed"
    try:
        out_p, bmap, next_pb = prefill_batch(lib, eng, [ids] * 4, [0, 1, 2, 3], 0, slot=0)
        verify_tp_parity(lib, eng, 4 * len(ids), 4, label="gen_boundary_prefill")
        pos = [len(ids)] * 4
        cur = list(out_p)
        # Step across 10 steps mixing sparse greedy (B=1, B=4), stochastic (temp=0.8), and pipelined prev_out
        for step in range(10):
            slot = (step + 1) & 1
            if step % 3 == 0:
                # Sparse single row (rows 1..3 idle!)
                o, next_pb = decode_batch(lib, eng, [cur[0]], [pos[0]], [0], bmap, next_pb, slot=slot, temp=0.0)
                verify_tp_parity(lib, eng, 1, 1, label=f"gen_boundary_sparse_{step}")
                cur[0] = o[0]
                pos[0] += 1
            elif step % 3 == 1:
                # Stochastic temp > 0 on 2 rows
                o, next_pb = decode_batch(lib, eng, cur[:2], pos[:2], [0, 1], bmap, next_pb, slot=slot, temp=0.8, top_p=0.9, top_k=40, seed=700 + step)
                verify_tp_parity(lib, eng, 2, 2, label=f"gen_boundary_stoch_{step}")
                cur[0], cur[1] = o[0], o[1]
                pos[0] += 1
                pos[1] += 1
            else:
                # Full 4-row greedy step
                o, next_pb = decode_batch(lib, eng, cur, pos, [0, 1, 2, 3], bmap, next_pb, slot=slot, temp=0.0)
                verify_tp_parity(lib, eng, 4, 4, label=f"gen_boundary_full_{step}")
                cur = list(o)
                pos = [p + 1 for p in pos]
        print("SUBTEST_JSON:" + json.dumps({"ok": True, "final_toks": cur}))
    finally:
        lib.as_engine_destroy(eng)


def suite_routing_perturb(args):
    # 1. Full routing matrix under 500 us random GPU spin jitter across all transports
    _, _, r_jitter, _, _ = run_isolated_subtest(
        "routing_matrix",
        args,
        env_extra={"ALIEN_SERVE_TEST_JITTER_US": "500"},
        expect_rc=0,
    )
    assert r_jitter and r_jitter.get("ok"), f"routing_matrix jitter failed: {r_jitter}"

    # 2. Forced no-P2P simulation
    _, _, r_nop2p, _, _ = run_isolated_subtest(
        "no_p2p",
        args,
        env_extra={"ALIEN_SERVE_TEST_FORCE_NO_P2P": "1", "ALIEN_SERVE_TEST_JITTER_US": "250"},
        expect_rc=0,
    )
    assert r_nop2p and r_nop2p.get("ok"), f"no_p2p subtest failed: {r_nop2p}"

    # 3. Forced !peer_dma_qualified simulation
    _, _, r_nodmaq, _, _ = run_isolated_subtest(
        "no_dma_qual",
        args,
        env_extra={"ALIEN_SERVE_TEST_FORCE_NO_DMA_QUAL": "1"},
        expect_rc=0,
    )
    assert r_nodmaq and r_nodmaq.get("ok"), f"no_dma_qual subtest failed: {r_nodmaq}"

    # 4. B=24 forced into bucket 48 on Qwen3-8B under jitter
    _, _, r_b24, _, _ = run_isolated_subtest(
        "b24_min_bucket48_8b",
        args,
        env_extra={"ALIEN_SERVE_TEST_MIN_BUCKET": "48", "ALIEN_SERVE_TEST_JITTER_US": "500"},
        expect_rc=0,
    )
    assert r_b24 and r_b24.get("ok"), f"b24_min_bucket48_8b failed: {r_b24}"

    # 5. Seeded next_logits_gen crossing 2^31 and 2^32 boundaries
    _, _, r_g31, _, _ = run_isolated_subtest(
        "logits_gen_boundary",
        args,
        env_extra={"ALIEN_SERVE_TEST_SEED_LOGITS_GEN": str((1 << 31) - 3)},
        expect_rc=0,
    )
    _, _, r_g32, _, _ = run_isolated_subtest(
        "logits_gen_boundary",
        args,
        env_extra={"ALIEN_SERVE_TEST_SEED_LOGITS_GEN": str((1 << 32) - 3)},
        expect_rc=0,
    )
    assert r_g31 and r_g31.get("ok") and r_g32 and r_g32.get("ok")

    print(
        f"[PASS] Gate A routing_perturb: {len(r_jitter['cells'])} transport/schedule cells bit-exact under 500us jitter, "
        f"no-P2P & no-DMA-qual fail-closed, B=24->48, M=33 dirty-pad, dup 1->2 logits, 2^31 & 2^32 gen crossings OK"
    )
    return {
        "jitter_matrix": r_jitter,
        "no_p2p": r_nop2p,
        "no_dma_qual": r_nodmaq,
        "b24_bucket48_8b": r_b24,
        "gen_2p31": r_g31,
        "gen_2p32": r_g32,
    }


# ============================================================================
# Suite 6: Unified Finite Sampler & Negative ABI / Descriptor Certification
# ============================================================================
def suite_sampler_abi(args):
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("Write one random English word:")
    dev_ids = parse_device_ids(args.tp_devices)
    dev_csv = args.tp_devices.encode() if args.tp_devices else b""

    # 1. CLI fail-closed checks: --tp 4, --port abc, --max-batch xyz MUST exit with code 2; --selftest-broker exits 0
    p_tp4 = subprocess.run([args.bin, "--model", mdir, "--tp", "4"], capture_output=True, text=True, timeout=15)
    assert p_tp4.returncode == 2, f"Expected CLI --tp 4 exit code 2, got {p_tp4.returncode} ({p_tp4.stdout} {p_tp4.stderr})"
    p_bad_port = subprocess.run([args.bin, "--model", mdir, "--port", "abc"], capture_output=True, text=True, timeout=15)
    assert p_bad_port.returncode == 2, f"Expected CLI --port abc exit code 2, got {p_bad_port.returncode}"
    p_bad_flag = subprocess.run([args.bin, "--model", mdir, "--max-batch", "xyz"], capture_output=True, text=True, timeout=15)
    assert p_bad_flag.returncode == 2, f"Expected CLI --max-batch xyz exit code 2, got {p_bad_flag.returncode}"
    p_broker = subprocess.run([args.bin, "--selftest-broker"], capture_output=True, text=True, timeout=15)
    assert p_broker.returncode == 0 and "[selftest-broker PASS]" in p_broker.stdout, (
        f"Expected --selftest-broker PASS, got rc={p_broker.returncode} out={p_broker.stdout!r}"
    )

    # 1b. Adversarial k_sample_rows certification via as_engine_test_sample_rows
    def f32_to_bf16_u16(val):
        arr = np.array([val], dtype=np.float32).view(np.uint32)
        return np.uint16((arr[0] >> 16) & 0xFFFF)

    BF16_NAN  = np.uint16(0x7FC0)
    BF16_PINF = np.uint16(0x7F80)
    BF16_NINF = np.uint16(0xFF80)

    def run_sample_rows(rows_u16, temps, top_ps, top_ks, seeds, abs_pos):
        mat = np.ascontiguousarray(rows_u16, dtype=np.uint16)
        nrows, v = mat.shape
        t_a = np.ascontiguousarray(temps, dtype=np.float32)
        p_a = np.ascontiguousarray(top_ps, dtype=np.float32)
        k_a = np.ascontiguousarray(top_ks, dtype=np.int32)
        s_a = np.ascontiguousarray(seeds, dtype=np.uint64)
        a_a = np.ascontiguousarray(abs_pos, dtype=np.int32)
        out = np.full(nrows, -999, dtype=np.int32)
        rc = lib.as_engine_test_sample_rows(
            mat.ctypes.data_as(ctypes.POINTER(ctypes.c_uint16)),
            nrows, v,
            t_a.ctypes.data_as(ctypes.POINTER(ctypes.c_float)),
            p_a.ctypes.data_as(ctypes.POINTER(ctypes.c_float)),
            k_a.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
            s_a.ctypes.data_as(ctypes.POINTER(ctypes.c_uint64)),
            a_a.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
            out.ctypes.data_as(ctypes.POINTER(ctypes.c_int32)),
        )
        assert rc == 0, f"as_engine_test_sample_rows failed rc={rc}"
        return [int(x) for x in out]

    # (a) all-NaN, all-Inf, zero-mass (all non-finite across greedy & stochastic) -> -1
    r_nonfin = np.array([
        [BF16_NAN] * 16,
        [BF16_PINF, BF16_NINF] * 8,
        [BF16_NAN, BF16_PINF, BF16_NINF, BF16_NAN] * 4,
    ], dtype=np.uint16)
    assert run_sample_rows(r_nonfin, [0.0, 1.0, 0.7], [1.0, 0.9, 0.5], [0, 0, 8], [1, 2, 3], [0, 1, 2]) == [-1, -1, -1]

    # (b) partial-NaN & +Inf/-Inf: skip non-finite, pick only finite surviving token
    row_pnan = np.full(16, BF16_NAN, dtype=np.uint16)
    row_pnan[0] = BF16_PINF
    row_pnan[3] = BF16_NINF
    row_pnan[11] = f32_to_bf16_u16(-5.0)
    assert run_sample_rows(np.tile(row_pnan, (4, 1)), [0.0, 1.0, 1.0, 0.5], [1.0, 1.0, 0.5, 0.9], [0, 0, 4, 1], [10, 20, 30, 40], [1, 2, 3, 4]) == [11, 11, 11, 11]

    # (c) u=0 / zero-weight underflow (L3): -1000.0 has exp == 0.0f and must NEVER be selected over
    # multiple positive-weight tokens on BOTH fast path (V=64) and fallback path (V=512, top_k=0)
    row_uf = np.full(64, f32_to_bf16_u16(-1000.0), dtype=np.uint16)
    pos_fast = {10, 27, 42}
    for idx in pos_fast:
        row_uf[idx] = f32_to_bf16_u16(0.0)
    out_uf = run_sample_rows(np.tile(row_uf, (64, 1)), [0.5] * 64, [1.0] * 64, [0] * 64, list(range(64)), list(range(64)))
    assert set(out_uf).issubset(pos_fast) and len(set(out_uf)) >= 2, (
        f"u=0 underflow fast path failed (selected zero-weight or degenerate): {set(out_uf)}"
    )
    row_uf_fb = np.full(512, f32_to_bf16_u16(-1000.0), dtype=np.uint16)
    pos_fb = {17, 199, 411}
    for idx in pos_fb:
        row_uf_fb[idx] = f32_to_bf16_u16(0.0)
    out_uf_fb = run_sample_rows(np.tile(row_uf_fb, (64, 1)), [0.5] * 64, [1.0] * 64, [0] * 64, [100 + i for i in range(64)], list(range(64)))
    assert set(out_uf_fb).issubset(pos_fb) and len(set(out_uf_fb)) >= 2, (
        f"u=0 underflow fallback path (V=512) failed (selected zero-weight or degenerate): {set(out_uf_fb)}"
    )

    # (d) extreme finite BF16 logits (+2e38, -2e38) across fast path (V=16) and fallback path (V=1024)
    row_ext16 = np.full(16, f32_to_bf16_u16(-2e38), dtype=np.uint16)
    row_ext16[9] = f32_to_bf16_u16(2e38)
    assert run_sample_rows(np.tile(row_ext16, (4, 1)), [0.0, 1.0, 1.0, 100.0], [1.0, 0.9, 0.5, 0.95], [0, 0, 8, 4], [1, 2, 3, 4], [0, 1, 2, 3]) == [9, 9, 9, 9]
    row_ext1k = np.full(1024, f32_to_bf16_u16(-2e38), dtype=np.uint16)
    row_ext1k[777] = f32_to_bf16_u16(2e38)
    assert run_sample_rows(np.tile(row_ext1k, (4, 1)), [0.0, 1.0, 1.0, 100.0], [1.0, 0.9, 0.5, 0.95], [0, 0, 512, 512], [1, 2, 3, 4], [0, 1, 2, 3]) == [777, 777, 777, 777]

    # (e) equal-maxima top_p=0.49 shortest nucleus (MUST keep strictly 1 lowest-ID token, NEVER 2!)
    # Verified on BOTH fast SMEM path (V=16 and V=1024 top_k=16) AND radix fallback (V=1024 top_k=0 and top_k=512)
    row_eq16 = np.full(16, f32_to_bf16_u16(-100.0), dtype=np.uint16)
    row_eq16[4] = f32_to_bf16_u16(0.0)
    row_eq16[9] = f32_to_bf16_u16(0.0)
    out_eq16 = run_sample_rows(np.tile(row_eq16, (32, 1)), [1.0] * 32, [0.49] * 32, [0] * 32, [100 + i for i in range(32)], list(range(32)))
    assert all(x == 4 for x in out_eq16), f"equal-maxima top_p=0.49 fast path failed shortest nucleus: {set(out_eq16)}"

    row_eq1k = np.full(1024, f32_to_bf16_u16(-100.0), dtype=np.uint16)
    row_eq1k[5] = f32_to_bf16_u16(0.0)
    row_eq1k[800] = f32_to_bf16_u16(0.0)
    out_eq1k_k0 = run_sample_rows(np.tile(row_eq1k, (32, 1)), [1.0] * 32, [0.49] * 32, [0] * 32, [200 + i for i in range(32)], list(range(32)))
    assert all(x == 5 for x in out_eq1k_k0), f"equal-maxima top_p=0.49 fallback (top_k=0) failed shortest nucleus: {set(out_eq1k_k0)}"
    out_eq1k_k512 = run_sample_rows(np.tile(row_eq1k, (32, 1)), [1.0] * 32, [0.49] * 32, [512] * 32, [300 + i for i in range(32)], list(range(32)))
    assert all(x == 5 for x in out_eq1k_k512), f"equal-maxima top_p=0.49 fallback (top_k=512) failed shortest nucleus: {set(out_eq1k_k512)}"

    # (f) top_p=0.99995 on [0, -10] (MUST NOT skip top_p; p0 = 1/(1+e^-10) = 0.9999546 >= 0.99995 -> ONLY token 0!)
    row_tp99995_fast = np.array([[f32_to_bf16_u16(0.0), f32_to_bf16_u16(-10.0)]], dtype=np.uint16)
    out_99995_f = run_sample_rows(np.tile(row_tp99995_fast, (32, 1)), [1.0] * 32, [0.99995] * 32, [0] * 32, [400 + i for i in range(32)], list(range(32)))
    assert all(x == 0 for x in out_99995_f), f"top_p=0.99995 fast path failed to filter -10: {set(out_99995_f)}"
    row_tp99995_fb = np.full(1024, f32_to_bf16_u16(-1000.0), dtype=np.uint16)
    row_tp99995_fb[0] = f32_to_bf16_u16(0.0)
    row_tp99995_fb[1] = f32_to_bf16_u16(-10.0)
    out_99995_fb = run_sample_rows(np.tile(row_tp99995_fb, (32, 1)), [1.0] * 32, [0.99995] * 32, [0] * 32, [500 + i for i in range(32)], list(range(32)))
    assert all(x == 0 for x in out_99995_fb), f"top_p=0.99995 fallback failed to filter -10: {set(out_99995_fb)}"

    # (g) top_k == 1, top_k == 256 (fast SMEM path), top_k == 512 (radix fallback), and ascending-ID tie-breaking
    row_tie = np.full(1024, f32_to_bf16_u16(-50.0), dtype=np.uint16)
    for idx in range(600):
        row_tie[idx] = f32_to_bf16_u16(2.0)  # 600 equal ties at indices [0..599]
    assert run_sample_rows(np.array([row_tie]), [1.0], [1.0], [1], [77], [0]) == [0], "top_k==1 ascending-ID tie-break failed"
    # top_k == 256 with exactly 256 high logits (+2.0) in [10..265] and rest (-50.0) -> fast SMEM path (nc_all == 256)
    row_k256 = np.full(1024, f32_to_bf16_u16(-50.0), dtype=np.uint16)
    row_k256[10:266] = f32_to_bf16_u16(2.0)
    out_k256 = run_sample_rows(np.tile(row_k256, (64, 1)), [1.0] * 64, [1.0] * 64, [256] * 64, [600 + i for i in range(64)], list(range(64)))
    assert all(10 <= x < 266 for x in out_k256), f"top_k==256 fast path escaped set: {set(out_k256)}"
    # top_k == 512 on 600 equal ties [0..599] -> radix fallback MUST keep strictly lowest 512 IDs [0..511]!
    out_k512 = run_sample_rows(np.tile(row_tie, (64, 1)), [1.0] * 64, [1.0] * 64, [512] * 64, [700 + i for i in range(64)], list(range(64)))
    assert all(0 <= x < 512 for x in out_k512), f"top_k==512 radix fallback violated ascending-ID tie-break: {max(out_k512)}"
    # top_k == 2 on 8 equal ties [3..10] -> MUST keep strictly {3, 4}
    row_t2 = np.full(32, f32_to_bf16_u16(-50.0), dtype=np.uint16)
    row_t2[3:11] = f32_to_bf16_u16(2.0)
    out_t2 = run_sample_rows(np.tile(row_t2, (64, 1)), [1.0] * 64, [1.0] * 64, [2] * 64, [800 + i for i in range(64)], list(range(64)))
    assert set(out_t2).issubset({3, 4}) and len(set(out_t2)) == 2, f"top_k==2 ascending-ID tie-break failed: {set(out_t2)}"

    # (h) Adversarial multi-level BF16 fallback test (M1): 128 logits at 0.0, 128 at -1e-7,
    # 128 at -2e-7, 1 at -20.0 (V=385 > 256 -> fallback), temp=1.0, top_p=0.5, top_k=0.
    # Exact 16-step bf16_to_ord binary search MUST cut strictly at shortest 192-token nucleus [0..191]
    # (never leaking any token in [192..384], including the 128 tokens at -2e-7)!
    row_ml = np.full(385, f32_to_bf16_u16(-20.0), dtype=np.uint16)
    row_ml[0:128] = f32_to_bf16_u16(0.0)
    row_ml[128:256] = f32_to_bf16_u16(-1e-7)
    row_ml[256:384] = f32_to_bf16_u16(-2e-7)
    out_ml = run_sample_rows(
        np.tile(row_ml, (128, 1)),
        [1.0] * 128, [0.5] * 128, [0] * 128,
        [900 + i for i in range(128)], list(range(128)),
    )
    assert all(0 <= x < 192 for x in out_ml), (
        f"multi-level BF16 fallback leaked outside exact 192-token shortest nucleus: max={max(out_ml)}"
    )
    assert any(x < 128 for x in out_ml) and any(128 <= x < 192 for x in out_ml), (
        f"multi-level BF16 fallback did not draw across both 0.0 and -1e-7 nucleus tiers: {set(out_ml)}"
    )

    # 2. Invalid AsTpConfig struct_size, abi_version, tp_size in {0, 3, 4, 8}, invalid gpu_mem_util
    minfo = AsModelInfo()
    for bad_sz in (0, ctypes.sizeof(AsTpConfig) - 4, ctypes.sizeof(AsTpConfig) + 4):
        c = make_tp_config(tp_size=2, device_ids=dev_ids)
        c.struct_size = bad_sz
        assert not lib.as_engine_create_ex(mdir.encode(), 0.85, 64, 0, ctypes.byref(c), ctypes.byref(minfo), None), (
            f"Expected bad struct_size={bad_sz} to fail closed"
        )
    for bad_ver in (0, 2, 99):
        c = make_tp_config(tp_size=2, device_ids=dev_ids)
        c.abi_version = bad_ver
        assert not lib.as_engine_create_ex(mdir.encode(), 0.85, 64, 0, ctypes.byref(c), ctypes.byref(minfo), None)
    for bad_tp in (0, -1, 3, 4, 8):
        c = make_tp_config(tp_size=bad_tp)
        assert not lib.as_engine_create_ex(mdir.encode(), 0.85, 64, 0, ctypes.byref(c), ctypes.byref(minfo), None), (
            f"Expected tp_size={bad_tp} to fail closed in v1"
        )
    for bad_util in (0.0, -0.5, 1.05, float("nan"), float("inf")):
        c = make_tp_config(tp_size=2, device_ids=dev_ids)
        assert not lib.as_engine_create_ex(mdir.encode(), bad_util, 64, 0, ctypes.byref(c), ctypes.byref(minfo), None), (
            f"Expected gpu_mem_util={bad_util} to fail closed"
        )

    # 3. Raw int64_t FFI overflow BEFORE narrowing (4294967298 == (1<<32)+2 -> narrows to 2 if unchecked!)
    assert lib.as_ffi_create_tp(mdir.encode(), 850, 64, 0, (1 << 32) + 2, 0, -1, dev_csv) == 0, "FFI tp_size int64 overflow accepted!"
    assert lib.as_ffi_create_tp(mdir.encode(), (1 << 32) + 850, 64, 0, 2, 0, -1, dev_csv) == 0, "FFI util_milli int64 overflow accepted!"
    assert lib.as_ffi_create_tp(mdir.encode(), 850, 64, 0, 2, (1 << 32), -1, dev_csv) == 0, "FFI transport int64 overflow accepted!"
    assert lib.as_ffi_create_tp(mdir.encode(), 850, 64, 0, 2, 0, (1 << 32) + 1, dev_csv) == 0, "FFI enable_mb int64 overflow accepted!"

    # 4. RoPE overflow config (rope_theta = 1e-38 -> inv_freq * max_position_emb non-finite -> fail closed)
    with tempfile.TemporaryDirectory(prefix="as_rope_neg_") as tmpd:
        bad_rope_dir = make_patched_model_dir(mdir, tmpd, cfg_patch=lambda c: c.__setitem__("rope_theta", 1e-38))
        c = make_tp_config(tp_size=2, device_ids=dev_ids)
        assert not lib.as_engine_create_ex(bad_rope_dir.encode(), 0.85, 64, 0, ctypes.byref(c), ctypes.byref(minfo), None), (
            "Expected rope_theta=1e-38 overflow to fail closed"
        )

    # 5. Live TP=2 and TP=1 negative descriptor & unified sampler checks
    checked_tps = []
    for tp_sz in (1, 2):
        cfg = make_tp_config(
            tp_size=tp_sz,
            transport_mode=AS_TP_TRANSPORT_AUTO,
            enable_mb_overlap=1 if tp_sz == 2 else 0,
            device_ids=dev_ids[:tp_sz] if dev_ids else None,
        )
        tpinfo = make_tp_info()
        eng = lib.as_engine_create_ex(mdir.encode(), 0.85, 512, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
        assert eng, f"sampler_abi tp={tp_sz}: create_ex failed"
        try:
            V = minfo.vocab_size
            # Baseline valid prefill on seq_slot=0, phys blocks [0..nblks)
            out0, bmap, next_pb = prefill_batch(lib, eng, [ids], [0], 0, slot=0)

            # as_engine_copy_logits_fp32 prefix-length test (vocab_size = 1024 < V)
            prefix_logits = copy_logits(lib, eng, 0, 1024)
            full_logits = copy_logits(lib, eng, 0, V)
            assert np.array_equal(prefix_logits, full_logits[:1024]), "copy_logits_fp32 prefix mismatch"

            # Negative -7: duplicate block delta (seq_slot=1, logical_block=0)
            desc = lib.as_engine_get_desc_buf(eng, 1).contents
            reset_desc(desc, 1, 0)
            desc_add_delta(desc, 1, 0, 100)
            desc_add_delta(desc, 1, 0, 101)
            desc_add_token(desc, int(ids[0]), 0, 1, -1)
            desc_add_prefill(desc, 1, 0, 1, 1)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, 0)
            assert lib.as_engine_launch_step(eng, 1) == -7, "Expected rc=-7 for duplicate block delta"

            # Negative -8: unmapped -1 KV write target (seq_slot=2 has no block delta)
            reset_desc(desc, 1, 0)
            desc_add_token(desc, int(ids[0]), 0, 2, -1)
            desc_add_prefill(desc, 2, 0, 1, 1)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, 0)
            assert lib.as_engine_launch_step(eng, 1) == -8, "Expected rc=-8 for unmapped -1 KV write"

            # Negative -10: prefill/decode span mismatch (token_pos != kv_len - tok_len + j)
            reset_desc(desc, 1, 0)
            desc_add_delta(desc, 3, 0, 110)
            desc_add_token(desc, int(ids[0]), 5, 3, -1)  # pos=5 but kv_len=1, tok_len=1 expects pos=0!
            desc_add_prefill(desc, 3, 0, 1, 1)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, 0)
            assert lib.as_engine_launch_step(eng, 1) == -10, "Expected rc=-10 for prefill pos mismatch"

            # Negative -13: invalid / non-finite / out-of-range sampling params
            for bad_temp, bad_top_p in [(float("nan"), 1.0), (float("inf"), 1.0), (-0.1, 1.0), (1e5, 1.0), (0.5, float("nan")), (0.5, 0.0), (0.5, 1.2)]:
                reset_desc(desc, 1, 1)
                desc_add_token(desc, out0[0], len(ids), 0, -1)
                desc_add_decode(desc, 0, len(ids) + 1)
                desc_add_logits(desc, 0, bad_temp, bad_top_p, 0, 42, len(ids))
                rc13 = lib.as_engine_launch_step(eng, 1)
                assert rc13 == -13, f"Expected rc=-13 for temp={bad_temp}, top_p={bad_top_p}, got {rc13}"

            # Negative -14: invalid token_prev_out index (>= slot_num_outputs of prev slot)
            reset_desc(desc, 1, 1)
            desc_add_token(desc, 0, len(ids), 0, 5)  # prev slot 0 only produced 1 output (idx 0)!
            desc_add_decode(desc, 0, len(ids) + 1)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, len(ids))
            assert lib.as_engine_launch_step(eng, 1) == -14, "Expected rc=-14 for out-of-bounds token_prev_out"

            # Negative -15: live shared-prefix write (map same phys block pb=bmap[0][0] into seq_slot=4 -> phys_ref==2!)
            shared_pb = bmap[0][0]
            reset_desc(desc, 1, 0)
            desc_add_delta(desc, 4, 0, shared_pb)
            desc_add_token(desc, int(ids[0]), 0, 4, -1)  # attempts write into shared_pb with phys_ref==2!
            desc_add_prefill(desc, 4, 0, 1, 1)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, 0)
            assert lib.as_engine_launch_step(eng, 1) == -15, "Expected rc=-15 for shared-prefix KV write (phys_ref > 1)"

            # Clear seq_slot=0 -> phys_ref[shared_pb] drops 1 -> 0, then seq_slot=4 can write into shared_pb cleanly!
            assert lib.as_engine_clear_seq_slot(eng, 0) == 0
            reset_desc(desc, 1, 0)
            desc_add_delta(desc, 4, 0, shared_pb)
            desc_add_token(desc, int(ids[0]), 0, 4, -1)
            desc_add_prefill(desc, 4, 0, 1, 1)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, 0)
            assert lib.as_engine_launch_step(eng, 1) == 0, "Write into released block failed after clear_seq_slot"
            assert lib.as_engine_wait_step(eng, 1) == 0

            # Negative -12: launching into InFlight slot AND clearing active InFlight seq_slot AND copy_logits -2 when InFlight
            # (slot 0 is launched, so the descriptor MUST be written into slot 0's pinned buffer)
            desc = lib.as_engine_get_desc_buf(eng, 0).contents
            reset_desc(desc, 0, 1)
            desc_add_token(desc, int(ids[0]), 1, 4, -1)
            desc_add_decode(desc, 4, 2)
            desc_add_logits(desc, 0, 0.0, 1.0, 0, 42, 1)
            assert lib.as_engine_launch_step(eng, 0) == 0
            # While slot 0 is InFlight:
            rc_relaunch = lib.as_engine_launch_step(eng, 0)
            assert rc_relaunch == -12, f"Expected rc=-12 launching into InFlight slot, got {rc_relaunch}"
            rc_clr_active = lib.as_engine_clear_seq_slot(eng, 4)
            assert rc_clr_active == -12, f"Expected rc=-12 clearing active InFlight seq_slot, got {rc_clr_active}"
            tmp_buf = np.zeros(V, dtype=np.float32)
            rc_copy_inflight = lib.as_engine_copy_logits_fp32(eng, 0, tmp_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V)
            assert rc_copy_inflight == -2, f"Expected rc=-2 calling copy_logits_fp32 while InFlight, got {rc_copy_inflight}"
            assert lib.as_engine_wait_step(eng, 0) == 0

            # Ensure NONE of the validation errors above poisoned the engine!
            assert get_tp_info(lib, eng).poisoned == 0, "Non-poisoning validation error poisoned engine!"

            # Stochastic 2D vocab gather & Philox determinism (verifying rank 0 and rank 1 columns for TP=2)
            lib.as_engine_clear_seq_slot(eng, 4)
            out_s1, bmap_s, next_pb = prefill_batch(lib, eng, [ids], [5], 10, slot=0, temp=1.0, top_p=0.95, top_k=50, seed=98765)
            lib.as_engine_clear_seq_slot(eng, 5)
            out_s2, _, _ = prefill_batch(lib, eng, [ids], [6], 10, slot=0, temp=1.0, top_p=0.95, top_k=50, seed=98765)
            assert out_s1 == out_s2 and 0 <= out_s1[0] < V, f"Stochastic Philox determinism failed: {out_s1} vs {out_s2}"
            # Verify high-temperature sampling can draw from across both shards when unconstrained
            if tp_sz == 2:
                v_half = ((V // 2 + 15) // 16) * 16
                sampled_set = set()
                for sd in range(1, 33):
                    lib.as_engine_clear_seq_slot(eng, 7)
                    o_sd, _, _ = prefill_batch(lib, eng, [ids], [7], 20, slot=0, temp=5.0, top_p=1.0, top_k=0, seed=sd * 17)
                    sampled_set.add(o_sd[0])
                has_r0 = any(t < v_half for t in sampled_set)
                has_r1 = any(t >= v_half for t in sampled_set)
                assert has_r0 and has_r1, f"TP=2 2D stochastic gather missed a vocab shard: r0={has_r0}, r1={has_r1}, samples={sorted(sampled_set)[:10]}"

            checked_tps.append(tp_sz)
        finally:
            lib.as_engine_destroy(eng)

    print(
        f"[PASS] Gate A sampler_abi: TP={checked_tps} negative codes (-7,-8,-10,-12,-13,-14,-15), "
        f"raw int64 FFI overflow, invalid struct_size/util/RoPE, CLI fail-closed exit 2 (--tp 4/--port abc/--max-batch xyz) + --selftest-broker, "
        f"adversarial k_sample_rows (NaN/Inf/all-NaN/u=0/+-2e38/equal-maxima top_p=0.49/top_p=0.99995/top_k=1,256,512/tie-break), "
        f"2D stochastic vocab gather & Philox determinism OK"
    )
    return {"checked_tp_sizes": checked_tps, "cli_tp4_rc": p_tp4.returncode, "adversarial_sampler_ok": True}


# ============================================================================
# Suite 7: Live HTTP/SSE Server Soak (+ Optional compute-sanitizer)
# ============================================================================
async def run_soak_async(port):
    shared_prefix = (
        "Distributed tensor-parallel LLM serving with zero-NCCL collectives and paged KV caching. " * 60
    ).strip()
    prompts = [
        f"[soak-{i}] " + (shared_prefix if i % 3 == 0 else ("Unique context " * ((i % 7) + 1) * 12)) + f" Question {i}: what is {i} + 1?"
        for i in range(64)
    ]

    conn = aiohttp.TCPConnector(limit=64)
    ok_count = 0
    abort_count = 0
    async with aiohttp.ClientSession(connector=conn) as sess:
        # 1. Mixed concurrency c=1..32 with deliberate mid-stream client aborts
        sem = asyncio.Semaphore(32)

        async def do_req(idx, p, abort_early=False):
            nonlocal ok_count, abort_count
            async with sem:
                payload = {
                    "prompt": p,
                    "max_tokens": 32 if not abort_early else 128,
                    "temperature": 0.0 if idx % 2 == 0 else 0.7,
                    "top_p": 0.9,
                    "top_k": 40,
                    "seed": 1000 + idx,
                    "stream": True,
                }
                if abort_early:
                    try:
                        async with sess.post(f"http://127.0.0.1:{port}/v1/completions", json=payload) as resp:
                            assert resp.status == 200
                            chunks_seen = 0
                            async for _ in resp.content.iter_any():
                                chunks_seen += 1
                                if chunks_seen >= 2:
                                    break  # Deliberate client abort mid-stream!
                        abort_count += 1
                    except Exception:
                        abort_count += 1
                    return
                async with sess.post(f"http://127.0.0.1:{port}/v1/completions", json=payload) as resp:
                    assert resp.status == 200, f"Soak req {idx} HTTP {resp.status}"
                    body = (await resp.read()).decode("utf-8", errors="replace")
                    assert "data: [DONE]" in body, f"Soak req {idx} missing [DONE]"
                    ok_count += 1

        tasks = []
        for idx, p in enumerate(prompts):
            tasks.append(do_req(idx, p, abort_early=(idx % 8 == 7)))
        await asyncio.gather(*tasks)

    return ok_count, abort_count


def suite_soak(args):
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    # Tight KV pool (--max-kv-blocks 256) forces Radix eviction + dedup retirement under concurrent aborts!
    proc, ready_ms = start_server(
        args.bin,
        mdir,
        args.port,
        tp=2,
        extra_args=["--max-kv-blocks", "256"],
    )
    server_log = ""
    try:
        ok_count, abort_count = asyncio.run(run_soak_async(args.port))
        # Give retired-slot / retired-unpin sweeps a brief beat to settle
        time.sleep(0.5)
        st_h, hdata = http_req(args.port, "/health", method="GET")
        assert st_h == 200 and hdata.get("poisoned") is False, f"Soak /health failed: {st_h} {hdata}"
        st_m, mtxt = http_req(args.port, "/metrics", method="GET")
        assert st_m == 200
        m = {}
        for line in mtxt.splitlines():
            if line.startswith("alienserve_"):
                k, v = line.split()[:2]
                m[k] = int(v)
        cons = (
            m["alienserve_kv_blocks_free"]
            + m["alienserve_kv_blocks_radix"]
            + m["alienserve_kv_blocks_active_priv"]
            + m["alienserve_kv_blocks_retired"]
        )
        assert cons == m["alienserve_kv_blocks_total"] == 256, f"KV conservation violation: {m}"
        assert m["alienserve_kv_blocks_active_priv"] == 0, f"Leaked active_priv blocks: {m}"
        assert m["alienserve_kv_blocks_retired"] == 0, f"Leaked retired blocks: {m}"
        assert m.get("alienserve_tp_poisoned", 0) == 0, f"Unexpected poison during soak: {m}"
    finally:
        server_log = stop_server(proc)

    assert "rc=-15" not in server_log and " -15" not in server_log, (
        f"False -15 shared-prefix write error detected in server log!\n{server_log[-2000:]}"
    )

    # compute-sanitizer memcheck/racecheck runs as its own suite ("sanitizer"), covering every TP path
    san_res = {"see_suite": "sanitizer"}

    print(
        f"[PASS] Gate A soak: ok={ok_count}/56 (100% HTTP 200), aborts={abort_count}, "
        f"evictions={m.get('alienserve_prefix_cache_evictions_total', 0)}, 256/256 KV conserved, 0 false -15, sanitizer={san_res}"
    )
    return {
        "ready_ms": round(ready_ms, 1),
        "ok_reqs": ok_count,
        "aborted_reqs": abort_count,
        "evictions": m.get("alienserve_prefix_cache_evictions_total", 0),
        "kv_total": m["alienserve_kv_blocks_total"],
        "sanitizer": san_res,
    }


def _tree_rss_gib(pid):
    """Sum of RSS (GiB) of pid and all its descendants (Linux /proc)."""
    total = 0
    try:
        kids = {}
        for d in os.listdir("/proc"):
            if not d.isdigit():
                continue
            try:
                with open(f"/proc/{d}/stat") as f:
                    ppid = int(f.read().rsplit(")", 1)[1].split()[1])
                kids.setdefault(ppid, []).append(int(d))
            except Exception:
                pass
        stack = [pid]
        while stack:
            p = stack.pop()
            try:
                with open(f"/proc/{p}/statm") as f:
                    total += int(f.read().split()[1]) * os.sysconf("SC_PAGE_SIZE")
            except Exception:
                pass
            stack.extend(kids.get(p, []))
    except Exception:
        pass
    return total / (1 << 30)


# Every live kernel that declares shared memory (ptxas `smem` > 0) plus the shared-reduction kernels.
# Note: dead unlaunched `k_gather_final_rmsnorm` is omitted (only `k_gather_final_rmsnorm_ro` is called);
# `k_paged_flash_prefill_gqa8` runs on GQA-8 `Qwen3-32B-AWQ` while `k_paged_flash_prefill_gqa4` runs on GQA-4 `Qwen3-8B`.
RACECHECK_TP1_KERNELS = {
    "k_sample_rows",
    "k_embed_tokens",
    "k_add_rmsnorm",
    "k_detect_shared_prefix",
    "k_gqa_flash_decode_cascade",
}
RACECHECK_KERNELS_BF16 = [
    "k_paged_flash_prefill_gqa4",
    "k_gqa_flash_decode_splitk", "k_gqa_flash_decode_cascade", "k_gqa_flash_decode_reduce",
    "k_tp_ar_add_rmsnorm", "k_add_multi_rmsnorm", "k_add_multi_only", "k_add_rmsnorm", "k_rmsnorm",
    "k_gather_final_rmsnorm_ro", "k_local_argmax_row", "k_reduce_global_argmax",
    "k_sample_rows", "k_qknorm_rope_kv_scatter", "k_tp_embed_tokens", "k_embed_tokens",
    "k_apply_block_deltas", "k_detect_shared_prefix",
    "k_bf16_gemv_tc_1_4", "k_bf16_gemv_tc_1_2", "k_bf16_gemv_tc_2_2", "k_bf16_gemv_tc_64x64",
]
RACECHECK_KERNELS_AWQ_SM80 = [
    "k_paged_flash_prefill_gqa8",
    "k_awq_marlin_outer128_bn64_1", "k_awq_marlin_outer128_2",
    "k_awq_marlin_outer128_bn64_3", "k_awq_marlin_v7_bn64_4",
    "k_awq_marlin_v4_4blk", "k_awq_gemv_m1_hfma2_indep_4", "k_marlin_splitk_reduce",
    "k_awq_dequant_to_bf16",
]
RACECHECK_KERNELS_AWQ_SM90 = [
    "k_paged_flash_prefill_gqa8",
    "k_awq_gemv_m1_hfma2_sm90a_2", "k_awq_gemv_m1_hfma2_indep_2",
    "k_awq_hopper_wgmma_bn64_16", "k_awq_hopper_wgmma_bn64_32",
    "k_awq_hopper_wgmma_bn64_64", "k_awq_hopper_wgmma_bn128_128",
    "k_awq_hopper_wgmma_bn128_128_sk",
    "k_marlin_splitk_reduce",
]
RACECHECK_KERNELS_AWQ = RACECHECK_KERNELS_AWQ_SM80


def _detect_gpu_cc(dev_id=0):
    """Returns (major, minor) compute capability of GPU dev_id via libcuda or nvidia-smi."""
    try:
        cu = ctypes.CDLL("libcuda.so.1")
        if cu.cuInit(0) == 0:
            dev = ctypes.c_int(0)
            maj = ctypes.c_int(0)
            mnr = ctypes.c_int(0)
            if (
                cu.cuDeviceGet(ctypes.byref(dev), int(dev_id)) == 0
                and cu.cuDeviceGetAttribute(ctypes.byref(maj), 75, dev) == 0
                and cu.cuDeviceGetAttribute(ctypes.byref(mnr), 76, dev) == 0
            ):
                return (int(maj.value), int(mnr.value))
    except Exception:
        pass
    try:
        out = subprocess.check_output(
            ["nvidia-smi", "--query-gpu=compute_cap", "--format=csv,noheader", "-i", str(int(dev_id))],
            text=True,
            timeout=5,
        ).strip().splitlines()[0].strip()
        parts = out.split(".")
        return (int(parts[0]), int(parts[1]))
    except Exception:
        return (8, 0)


def _racecheck_kernels_awq(dev_ids=None, hopper_enabled=None, observed_syms=None):
    """Selects exact AWQ racecheck kernel manifest matching production dispatch across ALL ranks.
    Requires non-empty gpu_ids where EVERY rank has strict Hopper cc == (9, 0) (matching is-sm90a? and
    non-short-circuit per-rank agreement in as_host_engine.aln), hopper_enabled not False, and (when live
    audit symbols are provided) observed Hopper kernel launches confirming no SM80 feature-probe fallback."""
    gpu_ids = [0] if dev_ids is None else list(dev_ids)
    if len(gpu_ids) == 0 or not all(_detect_gpu_cc(d) == (9, 0) for d in gpu_ids):
        return RACECHECK_KERNELS_AWQ_SM80
    if hopper_enabled is False:
        return RACECHECK_KERNELS_AWQ_SM80
    if observed_syms is not None:
        if hasattr(observed_syms, "items"):
            active_syms = [sym for sym, cnt in observed_syms.items() if cnt > 0]
        else:
            active_syms = list(observed_syms)
        has_hopper = any(
            sym.startswith("k_awq_hopper_wgmma_")
            or sym.startswith("k_awq_gemv_m1_hfma2_sm90a_")
            for sym in active_syms
        )
        if not has_hopper:
            return RACECHECK_KERNELS_AWQ_SM80
    return RACECHECK_KERNELS_AWQ_SM90
RACECHECK_LAUNCHES = 6

_LAUNCH_AUDIT_SPY_C = r"""
#define _GNU_SOURCE
#include <dlfcn.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

typedef struct { char name[256]; unsigned long count; } Entry;
static Entry g_entries[512];
static int g_n = 0;
static pthread_mutex_t g_mu = PTHREAD_MUTEX_INITIALIZER;

static void record_sym_name(const char* sname) {
    if (!sname) return;
    pthread_mutex_lock(&g_mu);
    for (int i = 0; i < g_n; ++i) {
        if (strcmp(g_entries[i].name, sname) == 0) {
            g_entries[i].count++;
            pthread_mutex_unlock(&g_mu);
            return;
        }
    }
    if (g_n < 512) {
        strncpy(g_entries[g_n].name, sname, sizeof(g_entries[g_n].name) - 1);
        g_entries[g_n].name[sizeof(g_entries[g_n].name) - 1] = '\0';
        g_entries[g_n].count = 1;
        g_n++;
    }
    pthread_mutex_unlock(&g_mu);
}

typedef int (*launch_fn_t)(const void*, unsigned long long, unsigned int, unsigned long long, unsigned int, void**, size_t, void*);
int cudaLaunchKernel(const void* func, unsigned long long g_xy, unsigned int g_z,
                     unsigned long long b_xy, unsigned int b_z, void** args, size_t smem, void* stream) {
    static void* real_next = NULL;
    static void* real_cu12 = NULL;

    Dl_info info;
    int has_info = (dladdr(func, &info) != 0);
    int is_alien = (has_info && info.dli_fname != NULL &&
                    strstr(info.dli_fname, "libalien_serve_cuda") != NULL);

    launch_fn_t fn = NULL;
    if (is_alien) {
        fn = (launch_fn_t)__atomic_load_n(&real_cu12, __ATOMIC_ACQUIRE);
        if (!fn) {
            void* h12 = dlopen("libcudart.so.12", RTLD_LAZY | RTLD_NOLOAD);
            void* sym = h12 ? dlsym(h12, "cudaLaunchKernel") : NULL;
            if (!h12 || !sym) {
                fprintf(stderr, "[launch_spy] FAIL-CLOSED: failed to resolve cudaLaunchKernel from libcudart.so.12 for libalien_serve_cuda launch\n");
                fflush(stderr);
                _exit(98);
            }
            __atomic_store_n(&real_cu12, sym, __ATOMIC_RELEASE);
            fn = (launch_fn_t)sym;
        }
    } else {
        fn = (launch_fn_t)__atomic_load_n(&real_next, __ATOMIC_ACQUIRE);
        if (!fn) {
            void* sym = dlsym(RTLD_NEXT, "cudaLaunchKernel");
            if (!sym) {
                fprintf(stderr, "[launch_spy] FAIL-CLOSED: failed to resolve cudaLaunchKernel via RTLD_NEXT\n");
                fflush(stderr);
                _exit(98);
            }
            __atomic_store_n(&real_next, sym, __ATOMIC_RELEASE);
            fn = (launch_fn_t)sym;
        }
    }

    int rc = fn(func, g_xy, g_z, b_xy, b_z, args, smem, stream);
    if (rc == 0 && has_info && info.dli_sname != NULL) {
        record_sym_name(info.dli_sname);
    }
    return rc;
}

typedef struct { void* fn; char name[128]; } CuFnMap;
static CuFnMap g_cufns[512];
static int g_ncufns = 0;

static void record_cufn(void* fn, const char* name) {
    if (!fn || !name) return;
    pthread_mutex_lock(&g_mu);
    for (int i = 0; i < g_ncufns; ++i) {
        if (g_cufns[i].fn == fn) { pthread_mutex_unlock(&g_mu); return; }
    }
    if (g_ncufns < 512) {
        g_cufns[g_ncufns].fn = fn;
        strncpy(g_cufns[g_ncufns].name, name, sizeof(g_cufns[g_ncufns].name) - 1);
        g_cufns[g_ncufns].name[sizeof(g_cufns[g_ncufns].name) - 1] = '\0';
        g_ncufns++;
    }
    pthread_mutex_unlock(&g_mu);
}

static void record_cufn_launch(void* fn) {
    if (!fn) return;
    pthread_mutex_lock(&g_mu);
    const char* hit = NULL;
    for (int i = 0; i < g_ncufns; ++i) {
        if (g_cufns[i].fn == fn) { hit = g_cufns[i].name; break; }
    }
    pthread_mutex_unlock(&g_mu);
    if (hit) record_sym_name(hit);
}

typedef int (*cu_lib_get_kern_t)(void**, void*, const char*);
typedef int (*cu_launch_t)(void*, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, unsigned, void*, void**, void**);
static cu_lib_get_kern_t g_real_lib_get_kern = NULL;
static cu_launch_t g_real_cu_launch = NULL;

static int spy_cuLibraryGetKernel(void** out, void* lib, const char* name) {
    cu_lib_get_kern_t fn = __atomic_load_n(&g_real_lib_get_kern, __ATOMIC_ACQUIRE);
    if (!fn) return 1;
    int rc = fn(out, lib, name);
    if (rc == 0 && out && *out && name) record_cufn(*out, name);
    return rc;
}

static int spy_cuLaunchKernel(void* f, unsigned gx, unsigned gy, unsigned gz,
                              unsigned bx, unsigned by, unsigned bz, unsigned sm,
                              void* st, void** kp, void** ex) {
    cu_launch_t fn = __atomic_load_n(&g_real_cu_launch, __ATOMIC_ACQUIRE);
    if (!fn) return 1;
    int rc = fn(f, gx, gy, gz, bx, by, bz, sm, st, kp, ex);
    if (rc == 0) record_cufn_launch(f);
    return rc;
}

typedef void* (*dlsym_fn_t)(void*, const char*);
void* dlsym(void* handle, const char* symbol) {
    static dlsym_fn_t real_dlsym = NULL;
    dlsym_fn_t fn = __atomic_load_n(&real_dlsym, __ATOMIC_ACQUIRE);
    if (!fn) {
        fn = (dlsym_fn_t)dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.2.5");
        if (!fn) fn = (dlsym_fn_t)dlvsym(RTLD_NEXT, "dlsym", "GLIBC_2.34");
        __atomic_store_n(&real_dlsym, fn, __ATOMIC_RELEASE);
    }
    void* p = fn ? fn(handle, symbol) : NULL;
    if (p && symbol) {
        if (strcmp(symbol, "cuLibraryGetKernel") == 0) {
            __atomic_store_n(&g_real_lib_get_kern, (cu_lib_get_kern_t)p, __ATOMIC_RELEASE);
            return (void*)spy_cuLibraryGetKernel;
        }
        if (strcmp(symbol, "cuLaunchKernel") == 0) {
            __atomic_store_n(&g_real_cu_launch, (cu_launch_t)p, __ATOMIC_RELEASE);
            return (void*)spy_cuLaunchKernel;
        }
    }
    return p;
}

__attribute__((destructor)) static void dump_launches(void) {
    const char* out_path = getenv("AS_LAUNCH_AUDIT_OUT");
    if (!out_path || !out_path[0]) return;
    FILE* fp = fopen(out_path, "w");
    if (!fp) return;
    fprintf(fp, "{");
    for (int i = 0; i < g_n; ++i) {
        fprintf(fp, "%s\"%s\":%lu", (i > 0) ? "," : "", g_entries[i].name, g_entries[i].count);
    }
    fprintf(fp, "}\n");
    fclose(fp);
}
"""


def _audit_racecheck_launches(args, log_dir, model_engine_pairs):
    """Run one fast non-sanitized launch-count spy per unique (model, engine) pair so every
    racecheck kernel regex is proven to match >= 1 genuine CUDA kernel launch (fails closed on 0)."""
    spy_c = os.path.join(log_dir, "_launch_spy.c")
    spy_so = os.path.join(log_dir, "_launch_spy.so")
    with open(spy_c, "w") as f:
        f.write(_LAUNCH_AUDIT_SPY_C)
    subprocess.run(["cc", "-shared", "-fPIC", "-O2", spy_c, "-ldl", "-lpthread", "-o", spy_so], check=True)
    counts = {}
    for model, engine in sorted(model_engine_pairs):
        out_json = os.path.join(log_dir, f"launch_audit_{model}_{engine}.json")
        if os.path.exists(out_json):
            os.remove(out_json)
        env = os.environ.copy()
        env["AS_RACECHECK_MODEL"] = model
        env["AS_RACECHECK_ENGINES"] = engine
        env["AS_LAUNCH_AUDIT_OUT"] = out_json
        env["LD_PRELOAD"] = (spy_so + ":" + env.get("LD_PRELOAD", "")).rstrip(":")
        cmd = [
            sys.executable, os.path.abspath(__file__),
            "--subtest", "racecheck_step",
            "--models-dir", args.models_dir,
            "--bin", args.bin,
            "--so", args.so,
        ]
        if args.tp_devices:
            cmd += ["--tp-devices", args.tp_devices]
        sp = subprocess.run(cmd, env=env, capture_output=True, text=True)
        combined = (sp.stdout or "") + "\n" + (sp.stderr or "")
        if sp.returncode != 0 or "[launch_spy] FAIL-CLOSED" in combined:
            raise AssertionError(
                f"launch_audit({model}, {engine}) FAIL-CLOSED rc={sp.returncode}\n"
                f"STDOUT:\n{(sp.stdout or '')[-2000:]}\nSTDERR:\n{(sp.stderr or '')[-2000:]}"
            )
        if not os.path.isfile(out_json):
            raise AssertionError(
                f"launch_audit({model}, {engine}) FAIL-CLOSED: missing audit output {out_json}"
            )
        with open(out_json, "r") as jf:
            counts[(model, engine)] = json.load(jf)
    return counts


def run_compute_sanitizer(args, cs_bin, tools=("memcheck", "racecheck")):
    """Runs the sanitizer_step subtest under compute-sanitizer; logs saved to --sanitizer-log-dir."""
    log_dir = args.sanitizer_log_dir or tempfile.mkdtemp(prefix="as_sanitizer_")
    os.makedirs(log_dir, exist_ok=True)
    env = os.environ.copy()
    # Instrumented kernels run 10-100x slower: lift collective/host deadlines so slow-but-correct
    # execution is never misreported as a collective timeout.
    env["ALIEN_SERVE_TP_TIMEOUT_MS"] = "120000"
    env["ALIEN_SERVE_TP_HOST_DEADLINE_MS"] = "600000"
    # The sanitizer expands each cudaGraphLaunch into individually tracked launches with host
    # backpressure: launch each rank's decode graph from its own host thread (device work identical).
    env["ALIEN_SERVE_TEST_THREADED_GRAPH_LAUNCH"] = "1"
    out = {}
    runs = []
    racecheck_pairs = set()
    for tool in tools:
        if tool == "racecheck":
            # racecheck keeps per-access shared-memory state in HOST RAM: an unbounded run grew past 280 GiB
            # (and a graphs-off whole-model run past 64 GiB in 5 min). Shared-memory hazards are per-CTA and
            # transport-independent, so every shared-memory kernel is checked in its own invocation on its
            # first RACECHECK_LAUNCHES launches (all other kernels run uninstrumented).
            for kname in RACECHECK_KERNELS_BF16:
                eng_mode = "tp1" if kname in RACECHECK_TP1_KERNELS else "auto"
                runs.append((tool, ("Qwen3-8B", kname, eng_mode)))
                racecheck_pairs.add(("Qwen3-8B", eng_mode))
            racecheck_pairs.add(("Qwen3-32B-AWQ", "auto"))
        else:
            runs.append((tool, None))
    launch_counts = _audit_racecheck_launches(args, log_dir, racecheck_pairs) if racecheck_pairs else {}
    if "racecheck" in tools:
        awq_devs = parse_device_ids(args.tp_devices) if args.tp_devices else [0, 1]
        awq_syms = launch_counts.get(("Qwen3-32B-AWQ", "auto"))
        for kname in _racecheck_kernels_awq(awq_devs, observed_syms=awq_syms):
            runs.append(("racecheck", ("Qwen3-32B-AWQ", kname, "auto")))
    for tool, rmodel in runs:
        tag = tool if rmodel is None else f"{tool}_{rmodel[0]}_{rmodel[1]}"
        log_path = os.path.join(log_dir, f"sanitizer_{tag}.log")
        cmd = [
            cs_bin, "--tool", tool, "--error-exitcode", "99", "--log-file", log_path,
            "--print-limit", "1000",
        ]
        matched_launches = None
        if tool == "racecheck":
            model_name, kname, eng_mode = rmodel
            sym_map = launch_counts.get((model_name, eng_mode), {})
            exact_pat = f"^{re.escape(kname)}$"
            matched_launches = sum(cnt for sym, cnt in sym_map.items() if re.search(exact_pat, sym))
            assert matched_launches > 0, (
                f"{tag}: FAIL-CLOSED 0 matching CUDA kernel launches for regex={exact_pat} "
                f"under model={model_name} engine={eng_mode}! Observed symbols: {sorted(sym_map.keys())}"
            )
            cmd += ["--racecheck-report", "all", "--kernel-name", f"regex={exact_pat}",
                    "--launch-count", str(RACECHECK_LAUNCHES)]
            env["AS_RACECHECK_MODEL"] = model_name
            env["AS_RACECHECK_ENGINES"] = eng_mode
        cmd += [
            sys.executable, os.path.abspath(__file__),
            "--subtest", "sanitizer_step" if tool != "racecheck" else "racecheck_step",
            "--models-dir", args.models_dir,
            "--bin", args.bin,
            "--so", args.so,
        ]
        if args.tp_devices:
            cmd += ["--tp-devices", args.tp_devices]
        t0 = time.perf_counter()
        peak_rss_gib = [0.0]
        with tempfile.TemporaryFile("w+") as fo:
            proc = subprocess.Popen(cmd, stdout=fo, stderr=subprocess.STDOUT, text=True, env=env, preexec_fn=os.setsid)
            killed = None
            while proc.poll() is None:
                time.sleep(2.0)
                rss = _tree_rss_gib(proc.pid)
                peak_rss_gib[0] = max(peak_rss_gib[0], rss)
                if rss > args.sanitizer_max_rss_gib:
                    killed = f"host RSS {rss:.1f} GiB > {args.sanitizer_max_rss_gib} GiB"
                elif time.perf_counter() - t0 > 7200:
                    killed = "timeout 7200 s"
                if killed:
                    os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
                    proc.wait()
                    break
            fo.seek(0)
            sp_out = fo.read()
        dt = time.perf_counter() - t0
        sp = subprocess.CompletedProcess(cmd, proc.returncode, sp_out, "")
        assert killed is None, f"compute-sanitizer {tag} aborted by watchdog: {killed}"
        with open(log_path + ".stdout", "w") as f:
            f.write(sp.stdout)
            f.write(sp.stderr)
        log_txt = open(log_path).read() if os.path.isfile(log_path) else ""
        if tool == "racecheck":
            low_log = log_txt.lower()
            assert "no kernels were" not in low_log and "0 kernels" not in low_log, (
                f"{tag}: compute-sanitizer reported 0 matching kernels:\n{log_txt[-2000:]}"
            )
        summary = [ln for ln in log_txt.splitlines() if "ERROR SUMMARY" in ln or "RACECHECK SUMMARY" in ln]
        sub = None
        for line in reversed(sp.stdout.splitlines()):
            if line.startswith("SUBTEST_JSON:"):
                sub = json.loads(line[len("SUBTEST_JSON:"):])
                break
        assert sp.returncode == 0 and sub and sub.get("ok"), (
            f"compute-sanitizer --tool {tool} failed rc={sp.returncode}: {summary}\n{log_txt[-4000:]}\n{sp.stdout[-2000:]}\n{sp.stderr[-2000:]}"
        )
        counts = [int(x) for ln in summary for x in re.findall(r"(\d+) (?:errors?|hazards?|warnings?)", ln)]
        assert summary and counts and all(c == 0 for c in counts), f"{tag}: non-zero sanitizer findings {summary}"
        out[tag] = {"summary": summary, "covered": sub["covered"], "elapsed_s": round(dt, 1),
                    "peak_host_rss_gib": round(peak_rss_gib[0], 1), "log": log_path,
                    "matched_launches": matched_launches}
    return out


def suite_sanitizer(args):
    if args.skip_sanitizer:
        print("[SKIP] Gate A sanitizer (--skip-sanitizer)")
        return {"skipped": True}
    cs_bin = shutil.which("compute-sanitizer") or os.path.join(DEFAULT_CUDA_HOME, "bin", "compute-sanitizer")
    assert os.path.isfile(cs_bin), f"compute-sanitizer not found at {cs_bin}"
    res = run_compute_sanitizer(args, cs_bin, tools=tuple(t for t in args.sanitizer_tools.split(",") if t))
    print(f"[PASS] Gate A sanitizer: " + ", ".join(f"{t}: {r['summary']}" for t, r in res.items()))
    return res


def subtest_racecheck_step(args):
    """Bounded racecheck target (shared-memory hazards are per-CTA and transport-independent).
    Graphs disabled (no 14-bucket capture warmup) so every AlienServe kernel with shared memory runs a
    handful of times: BF16 Qwen3-8B (prefill GQA-8 flash, decode split-K/cascade flash, fused AR +
    RMSNorm on P2P and host flags, multi-add RMSNorm, read-only final gather, local/global argmax,
    stochastic sampler tail, StagedHostDMA) and Qwen3-32B-AWQ (Marlin V4 M-tiles 1..4, lop3 GEMV,
    split-K reduce, dequant->BF16 prefill > 384 tokens)."""
    lib = load_cuda_lib(args.so)
    which = os.environ.get("AS_RACECHECK_MODEL", "Qwen3-8B")
    mdir = os.path.join(args.models_dir, which)
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("Hello world, this is a racecheck run")
    covered = []

    def make(tmode, mb):
        cfg = make_tp_config(tp_size=2, transport_mode=tmode, enable_mb_overlap=mb, device_ids=parse_device_ids(args.tp_devices))
        minfo = AsModelInfo()
        eng = lib.as_engine_create_ex(mdir.encode(), 0.70, 256, 0, ctypes.byref(cfg), ctypes.byref(minfo), None)
        assert eng, f"racecheck: create_ex({which}, transport={tmode}) failed"
        return eng

    def run_b(eng, B, label, temp=0.0, plen=None):
        p_ids = ids if plen is None else (ids * (plen // len(ids) + 1))[:plen]
        slots = list(range(B))
        out_p, bmap, next_pb = prefill_batch(lib, eng, [p_ids] * B, slots, 0, slot=0)
        decode_batch(lib, eng, [out_p[0]] * B, [len(p_ids)] * B, slots, bmap, next_pb, slot=1, temp=temp, top_p=0.9, top_k=40, seed=7)
        verify_tp_parity(lib, eng, B, B, label=f"race_{label}")
        for ss in slots:
            assert lib.as_engine_clear_seq_slot(eng, ss) == 0
        covered.append(label)

    engines = os.environ.get("AS_RACECHECK_ENGINES", "auto,host,tp1").split(",")
    if which == "Qwen3-8B" and "auto" in engines:
        eng = make(AS_TP_TRANSPORT_AUTO, 1)
        try:
            run_b(eng, 1, "P2PFused_B1")
            run_b(eng, 24, "P2PFused_B24")
            run_b(eng, 48, "PeerDMA_B48")
            run_b(eng, 2, "stochastic_B2", temp=0.8)
            run_b(eng, 6, "decode_long_ctx600", plen=600)
        finally:
            lib.as_engine_destroy(eng)
    if which == "Qwen3-8B" and "host" in engines:
        eng = make(AS_TP_TRANSPORT_HOST, 0)
        try:
            run_b(eng, 1, "HostFused_B1")
            run_b(eng, 64, "StagedHostDMA_B64")
        finally:
            lib.as_engine_destroy(eng)
    if which == "Qwen3-8B" and "tp1" in engines:
        cfg1 = make_tp_config(tp_size=1, device_ids=[parse_device_ids(args.tp_devices)[0]] if args.tp_devices else None)
        eng = lib.as_engine_create_ex(mdir.encode(), 0.70, 256, 0, ctypes.byref(cfg1), ctypes.byref(AsModelInfo()), None)
        assert eng, "racecheck: TP=1 create failed"
        try:
            # Cascade-eligible shared-prefix batch (B=16, 8 shared prefix blocks = 128 shared tokens,
            # is_pure_decode=2) so TP=1-only kernels k_embed_tokens, k_add_rmsnorm, k_detect_shared_prefix,
            # k_gqa_flash_decode_cascade, and k_sample_rows ALL genuinely launch!
            shared_prefix = (ids * (144 // max(1, len(ids)) + 1))[:144]
            out_lead, bmap, next_pb = prefill_batch(
                lib, eng, [shared_prefix], [0], 0, slot=0, temp=0.8, top_p=0.9, top_k=40
            )
            desc = lib.as_engine_get_desc_buf(eng, 0).contents
            reset_desc(desc, 0, is_pure_decode=0)
            off = 0
            for ss in range(1, 16):
                bmap[ss] = list(bmap[0][:8]) + [next_pb]
                for lb in range(8):
                    desc_add_delta(desc, ss, lb, bmap[0][lb])
                desc_add_delta(desc, ss, 8, next_pb)
                next_pb += 1
                desc_add_token(desc, int(ids[0]), 128, ss, -1)
                desc_add_prefill(desc, ss, off, 1, 129)
                desc_add_logits(desc, off, temp=0.8, top_p=0.9, top_k=40, seed=42 + ss, abs_pos=128)
                off += 1
            assert lib.as_engine_launch_step(eng, 0) == 0
            assert lib.as_engine_wait_step(eng, 0) == 0
            res_f = lib.as_engine_get_result_buf(eng, 0).contents
            dec_toks = [out_lead[0]] + [int(res_f.sampled_tokens[i]) for i in range(15)]
            dec_pos = [144] + [129] * 15
            decode_batch(
                lib, eng, dec_toks, dec_pos, list(range(16)), bmap, next_pb,
                slot=1, temp=0.8, top_p=0.9, top_k=40, seed=7, is_pure_decode=2,
            )
            for ss in range(16):
                assert lib.as_engine_clear_seq_slot(eng, ss) == 0
            covered.append("TP1_cascade_sampler_B16")
        finally:
            lib.as_engine_destroy(eng)
    if which != "Qwen3-8B":
        eng = make(AS_TP_TRANSPORT_AUTO, 1)
        try:
            for B in (1, 16, 32, 48, 64):
                run_b(eng, B, f"AWQ_M{B}")
            run_b(eng, 1, "AWQ_prefill_192", plen=192)
            run_b(eng, 1, "AWQ_prefill_dequant_385", plen=385)
        finally:
            lib.as_engine_destroy(eng)
    print("SUBTEST_JSON:" + json.dumps({"ok": True, "covered": covered, "model": which}))


def subtest_sanitizer_step(args):
    """TP=2 compute-sanitizer target (memcheck & racecheck) covering every TP execution path:
    eager prefill (PeerDMA single), P2PFused decode graph, PeerDMA mb=2 decode graph, PeerDMA
    single-batch decode graph, HostFused decode graph, StagedHostDMA (eager prefill + B=64 decode),
    stochastic sampler tail (2D vocab gather), and as_engine_clear_seq_slot."""
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("Hello world, this is a sanitizer run")
    dev_ids = parse_device_ids(args.tp_devices)
    covered = []

    def make(tmode, mb):
        cfg = make_tp_config(tp_size=2, transport_mode=tmode, enable_mb_overlap=mb, device_ids=dev_ids)
        minfo = AsModelInfo()
        tpinfo = make_tp_info()
        eng = lib.as_engine_create_ex(mdir.encode(), 0.70, 256, 1, ctypes.byref(cfg), ctypes.byref(minfo), ctypes.byref(tpinfo))
        assert eng, f"sanitizer: create_ex(transport={tmode}, mb={mb}) failed"
        return eng, tpinfo

    def expect_sched(eng, sched, label):
        info = get_tp_info(lib, eng)
        assert info.last_step_schedule == sched, f"sanitizer {label}: sched={info.last_step_schedule} != {sched}"
        covered.append(label)

    def run_b(eng, B, slot_base, sched, label, temp=0.0):
        slots = list(range(slot_base, slot_base + B))
        out_p, bmap, next_pb = prefill_batch(lib, eng, [ids] * B, slots, slot_base * 4, slot=0)
        verify_tp_parity(lib, eng, B * len(ids), B, label=f"san_{label}_prefill")
        decode_batch(lib, eng, [out_p[0]] * B, [len(ids)] * B, slots, bmap, next_pb, slot=1, temp=temp, top_p=0.9, top_k=40, seed=4242)
        verify_tp_parity(lib, eng, B, B, label=f"san_{label}")
        if sched is not None:
            expect_sched(eng, sched, label)
        else:
            covered.append(label)
        for ss in slots:
            assert lib.as_engine_clear_seq_slot(eng, ss) == 0
        return out_p

    # Engine A: AUTO, mb=2 enabled -> eager PeerDMA prefill, P2PFused, PeerDMA mb=2, stochastic tail
    eng, tpinfo = make(AS_TP_TRANSPORT_AUTO, 1)
    try:
        assert tpinfo.p2p_all_pairs == 1 and tpinfo.mb_overlap_enabled == 1, "sanitizer: PeerDMA mb=2 not qualified"
        run_b(eng, 1, 0, AS_TP_SCHED_FUSED, "P2PFused_B1")
        covered.append("prefill_PeerDMA_single_eager")
        run_b(eng, 48, 0, AS_TP_SCHED_DMA_MB2, "PeerDMA_mb2_B48")
        run_b(eng, 2, 0, None, "stochastic_sampler_B2", temp=0.8)
        covered.append("clear_seq_slot")
    finally:
        lib.as_engine_destroy(eng)

    # Engine B: forced DMA, mb=0 -> PeerDMA single-batch graph
    eng, _ = make(AS_TP_TRANSPORT_DMA, 0)
    try:
        run_b(eng, 4, 0, AS_TP_SCHED_DMA_SINGLE, "PeerDMA_single_B4")
    finally:
        lib.as_engine_destroy(eng)

    # Engine C: forced HOST -> HostFused graph + StagedHostDMA
    eng, _ = make(AS_TP_TRANSPORT_HOST, 0)
    try:
        run_b(eng, 1, 0, AS_TP_SCHED_FUSED, "HostFused_B1")
        run_b(eng, 64, 0, AS_TP_SCHED_HOST_DMA, "StagedHostDMA_B64")
    finally:
        lib.as_engine_destroy(eng)
    print("SUBTEST_JSON:" + json.dumps({"ok": True, "covered": covered}))


# ============================================================================
# Suite 8: Split Fault-Injection Certification (Collective Timeout + GPU Stall)
# ============================================================================
def subtest_cabi_collective_timeout(args):
    """Direct C-ABI check of collective timeout (-300), permanent poison (-301), and drain < 500 ms."""
    lib = load_cuda_lib(args.so)
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is")
    cfg = make_tp_config(tp_size=2, transport_mode=AS_TP_TRANSPORT_AUTO, timeout_ms=200, device_ids=parse_device_ids(args.tp_devices))
    minfo = AsModelInfo()
    eng = lib.as_engine_create_ex(mdir.encode(), 0.85, 256, 1, ctypes.byref(cfg), ctypes.byref(minfo), None)
    assert eng, "cabi_collective_timeout: create_ex failed"
    try:
        desc = lib.as_engine_get_desc_buf(eng, 0).contents
        reset_desc(desc, 0, 0)
        desc_add_delta(desc, 0, 0, 0)
        for i, tid in enumerate(ids):
            desc_add_token(desc, int(tid), i, 0, -1)
        desc_add_prefill(desc, 0, 0, len(ids), len(ids))
        desc_add_logits(desc, len(ids) - 1, 0.0, 1.0, 0, 42, len(ids) - 1)
        t0 = time.perf_counter()
        lrc = lib.as_engine_launch_step(eng, 0)
        wrc = lib.as_engine_wait_step(eng, 0) if lrc == 0 else lrc
        elapsed_ms = (time.perf_counter() - t0) * 1000.0
        assert wrc == -300, f"Expected collective timeout rc=-300, got lrc={lrc}, wrc={wrc}"
        info = get_tp_info(lib, eng)
        assert info.poisoned == 1, f"Expected poisoned==1 after -300, got {info.poisoned}"
        # Subsequent launch must fail immediately with -301
        rc2 = lib.as_engine_launch_step(eng, 1)
        assert rc2 == -301, f"Expected rc=-301 after poison, got {rc2}"
        # Bounded drain check: timeout (200ms) + drain (<500ms) => well below 1000ms
        assert elapsed_ms < 900.0, f"Collective timeout drain exceeded bound: {elapsed_ms:.1f}ms"
        print("SUBTEST_JSON:" + json.dumps({"ok": True, "wrc": wrc, "rc2": rc2, "elapsed_ms": round(elapsed_ms, 1)}))
    finally:
        lib.as_engine_destroy(eng)


async def run_fault_collective_timeout_http(port):
    """Sends active SSE stream into collective-timeout-armed server and verifies error frame without [DONE] + 503s."""
    t0 = time.perf_counter()
    sse_body = ""
    sse_status = 0
    async with aiohttp.ClientSession() as sess:
        async with sess.post(
            f"http://127.0.0.1:{port}/v1/completions",
            json={"prompt": "Write a long essay about physics:", "max_tokens": 64, "temperature": 0.0, "stream": True},
            timeout=aiohttp.ClientTimeout(total=15),
        ) as resp:
            sse_status = resp.status
            sse_body = (await resp.read()).decode("utf-8", errors="replace")
    drain_ms = (time.perf_counter() - t0) * 1000.0
    return sse_status, sse_body, drain_ms


def suite_fault_injection(args):
    mdir = os.path.join(args.models_dir, "Qwen3-8B")

    # Part 1A: Direct C-ABI collective timeout
    _, _, cabi_res, _, _ = run_isolated_subtest(
        "cabi_collective_timeout",
        args,
        env_extra={
            "ALIEN_SERVE_TP_TIMEOUT_MS": "200",
            "ALIEN_SERVE_TP_HOST_DEADLINE_MS": "1000",
            "ALIEN_SERVE_TEST_STALL_RANK1_MS": "400",
        },
        expect_rc=0,
    )
    assert cabi_res and cabi_res.get("ok"), f"C-ABI collective timeout failed: {cabi_res}"

    # Part 1B: Live server collective timeout
    # ALIEN_SERVE_TP_TIMEOUT_MS=200, ALIEN_SERVE_TP_HOST_DEADLINE_MS=1000, ALIEN_SERVE_TEST_STALL_RANK1_MS=400
    proc1, _ = start_server(
        args.bin,
        mdir,
        args.port,
        tp=2,
        env_extra={
            "ALIEN_SERVE_TP_TIMEOUT_MS": "200",
            "ALIEN_SERVE_TP_HOST_DEADLINE_MS": "1000",
            "ALIEN_SERVE_TEST_STALL_RANK1_MS": "400",
        },
    )
    try:
        sse_status, sse_body, drain_ms = asyncio.run(run_fault_collective_timeout_http(args.port))
        # Drain after 200ms timeout must be strictly < 500ms (total < 900ms including startup jitter)
        assert drain_ms < 900.0, f"Collective timeout drain too slow: {drain_ms:.1f}ms"
        # Server MUST stay alive after collective timeout poison
        assert proc1.poll() is None, f"Server died instead of staying poisoned alive (rc={proc1.returncode})"

        # Active SSE stream: either pre-header HTTP 503 OR HTTP 200 SSE with terminal error frame WITHOUT [DONE]
        if sse_status == 200:
            assert "error" in sse_body.lower(), f"Active SSE missing terminal error frame: {sse_body!r}"
            assert "data: [DONE]" not in sse_body, f"Poisoned SSE must NOT send [DONE]: {sse_body!r}"
        else:
            assert sse_status == 503, f"Expected HTTP 200 (mid-stream error) or 503, got {sse_status}: {sse_body!r}"

        # Lock-free /health MUST immediately return HTTP 503 with poisoned=true
        st_h, hdata = http_req(args.port, "/health", method="GET", timeout=5)
        assert st_h == 503 and isinstance(hdata, dict) and hdata.get("poisoned") is True, (
            f"Expected /health HTTP 503 poisoned=true, got {st_h} {hdata}"
        )

        # Pre-header POST /v1/completions MUST immediately return HTTP 503
        st_pre, pre_body = http_req(
            args.port,
            "/v1/completions",
            {"prompt": "Hello", "max_tokens": 8, "temperature": 0.0, "stream": False},
            timeout=5,
        )
        assert st_pre == 503, f"Expected pre-header HTTP 503 when poisoned, got {st_pre} {pre_body}"
    finally:
        stop_server(proc1)

    # Part 2: Non-collective GPU stall
    # ALIEN_SERVE_TP_TIMEOUT_MS=200, ALIEN_SERVE_TP_HOST_DEADLINE_MS=600, ALIEN_SERVE_TEST_HANG_MS=3000
    # Child server MUST terminate non-zero (_exit(1)) within < 1,500 ms!
    proc2, _ = start_server(
        args.bin,
        mdir,
        args.port + 1,
        tp=2,
        env_extra={
            "ALIEN_SERVE_TP_TIMEOUT_MS": "200",
            "ALIEN_SERVE_TP_HOST_DEADLINE_MS": "600",
            "ALIEN_SERVE_TEST_HANG_MS": "3000",
        },
    )
    # The `_exit(1)` instant is observed directly: the engine prints the FATAL escalation line and
    # flushes stderr immediately before calling _exit(1). Process reaping (proc.poll()) additionally
    # includes the NVIDIA driver's post-exit context/UVM teardown, which is outside the process and
    # costs ~270-300 ms even for an empty 2-GPU CUDA program on this host (~430 ms for a loaded
    # TP=2 engine), so it is reported separately and bounded by its own check.
    fatal_marker = "[AlienServe FATAL] GPU drain exceeded 500 ms"
    line_log = []
    t_fatal = [None]
    t_hang0 = None

    def _reader():
        for line in proc2.stdout:
            now = time.perf_counter()
            line_log.append(line)
            if fatal_marker in line and t_fatal[0] is None:
                t_fatal[0] = now

    reader_t = threading.Thread(target=_reader, daemon=True)
    reader_t.start()
    t_hang0 = time.perf_counter()
    try:
        try:
            http_req(
                args.port + 1,
                "/v1/completions",
                {"prompt": "Trigger hang", "max_tokens": 4, "temperature": 0.0},
                timeout=3,
            )
        except Exception:
            pass
        exit_rc = None
        reap_deadline = t_hang0 + 5.0
        while time.perf_counter() < reap_deadline:
            exit_rc = proc2.poll()
            if exit_rc is not None:
                break
            time.sleep(0.005)
        t_reap = time.perf_counter()
        reader_t.join(timeout=2.0)
        reap_ms = (t_reap - t_hang0) * 1000.0
        assert exit_rc is not None and exit_rc != 0, (
            f"Non-collective GPU stall child did not exit non-zero (rc={exit_rc}, elapsed={reap_ms:.1f}ms)\n"
            + "".join(line_log[-20:])
        )
        assert t_fatal[0] is not None, (
            "Non-collective GPU stall: child exited WITHOUT the host-deadline + bounded-drain _exit(1) escalation\n"
            + "".join(line_log[-20:])
        )
        hang_exit_ms = (t_fatal[0] - t_hang0) * 1000.0
        teardown_ms = (t_reap - t_fatal[0]) * 1000.0
        # Escalation must come from host deadline (600 ms) + bounded drain (500 ms), never earlier
        assert hang_exit_ms >= 600.0 + 500.0 - 20.0, f"_exit(1) fired before host deadline + drain: {hang_exit_ms:.1f}ms"
        assert hang_exit_ms < 1500.0, f"_exit(1) exceeded 1,500 ms bound: {hang_exit_ms:.1f}ms"
        assert teardown_ms < 1000.0, f"Post-_exit(1) driver teardown/reap took {teardown_ms:.1f}ms"
    finally:
        stop_server(proc2)

    print(
        f"[PASS] Gate A fault_injection: "
        f"(1) collective timeout drain={drain_ms:.0f}ms, /health=503 poisoned=true, pre-header=503, SSE err w/o [DONE]; "
        f"(2) non-collective stall _exit({exit_rc}) in {hang_exit_ms:.0f}ms (<1500ms), reaped at {reap_ms:.0f}ms"
    )
    return {
        "collective_timeout": {
            "cabi": cabi_res,
            "http_drain_ms": round(drain_ms, 1),
            "sse_status": sse_status,
            "health_status": st_h,
            "pre_header_status": st_pre,
        },
        "non_collective_stall": {
            "exit_code": exit_rc,
            "exit_ms": round(hang_exit_ms, 1),
            "reap_ms": round(reap_ms, 1),
            "driver_teardown_ms": round(teardown_ms, 1),
        },
    }


# ============================================================================
# Main CLI Dispatcher
# ============================================================================
SUITE_REGISTRY = {
    "smoke": suite_smoke,
    "parity_8b": suite_parity_8b,
    "parity_32b": suite_parity_32b,
    "awq_32b": suite_awq_32b,
    "llama70b_smoke": suite_llama70b_smoke,
    "routing_perturb": suite_routing_perturb,
    "sampler_abi": suite_sampler_abi,
    "soak": suite_soak,
    "fault_injection": suite_fault_injection,
    "sanitizer": suite_sanitizer,
}


def dispatch_subtest(args):
    st = args.subtest
    if st == "routing_matrix":
        subtest_routing_matrix(args)
    elif st == "no_p2p":
        subtest_no_p2p_and_no_dma_qual(args, "no_p2p")
    elif st == "no_dma_qual":
        subtest_no_p2p_and_no_dma_qual(args, "no_dma_qual")
    elif st == "b24_min_bucket48_8b":
        subtest_b24_min_bucket48(args, "Qwen3-8B")
    elif st == "b24_min_bucket48_32b":
        subtest_b24_min_bucket48(args, "Qwen3-32B")
    elif st == "logits_gen_boundary":
        subtest_logits_gen_boundary(args)
    elif st == "cabi_collective_timeout":
        subtest_cabi_collective_timeout(args)
    elif st == "sanitizer_step":
        subtest_sanitizer_step(args)
    elif st == "racecheck_step":
        subtest_racecheck_step(args)
    elif st == "pt_ref":
        _pt_ref_worker(args.ref_model, args.ref_out)
    else:
        raise ValueError(f"Unknown internal subtest: {st}")


def parse_suites(raw_list):
    out = []
    for item in raw_list:
        for part in item.split(","):
            name = part.strip()
            if not name:
                continue
            if name == "all":
                for k in SUITE_REGISTRY:
                    if k not in out:
                        out.append(k)
            else:
                if name not in SUITE_REGISTRY:
                    raise ValueError(f"Unknown suite '{name}'. Valid: {list(SUITE_REGISTRY.keys()) + ['all']}")
                if name not in out:
                    out.append(name)
    return out or ["smoke"]


def main():
    ap = argparse.ArgumentParser(description="AlienServe-Scale Gate A Certification Suite (v6 Section 8.1)")
    ap.add_argument(
        "--suite",
        action="append",
        default=[],
        help="Suite(s) to run: smoke, parity_8b, parity_32b, awq_32b, routing_perturb, sampler_abi, soak, fault_injection, all",
    )
    ap.add_argument("--models-dir", default=os.environ.get("ALIEN_SERVE_MODELS", DEFAULT_MODELS_DIR))
    ap.add_argument("--bin", default=os.environ.get("ALIEN_SERVE_BIN", DEFAULT_BIN))
    ap.add_argument("--so", default=os.environ.get("ALIEN_SERVE_SO", DEFAULT_SO))
    ap.add_argument("--port", type=int, default=18180)
    ap.add_argument("--tp-devices", default="")
    ap.add_argument("--skip-sanitizer", action="store_true")
    ap.add_argument("--sanitizer-log-dir", default="")
    ap.add_argument("--sanitizer-max-rss-gib", type=float, default=64.0)
    ap.add_argument("--sanitizer-tools", default="memcheck,racecheck")
    ap.add_argument("--keep-going", action="store_true", help="Record failing suites as FAIL and continue")
    ap.add_argument("--out", default="")
    ap.add_argument("--subtest", default="", help=argparse.SUPPRESS)
    ap.add_argument("--ref-model", default="", help=argparse.SUPPRESS)
    ap.add_argument("--ref-out", default="", help=argparse.SUPPRESS)
    ap.add_argument("--ref-cache-dir", default="", help="Cache directory for PyTorch BF16/FP32 reference logits")
    args = ap.parse_args()

    if args.subtest:
        dispatch_subtest(args)
        return

    suites = parse_suites(args.suite)
    report = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "bin": args.bin,
        "bin_sha256": sha256_file(args.bin),
        "so": args.so,
        "so_sha256": sha256_file(args.so),
        "models_dir": args.models_dir,
        "suites_requested": suites,
        "results": {},
    }

    print(f"Gate A Certification: suites={suites}")
    print(f"  BIN: {args.bin} (sha256={report['bin_sha256']})")
    print(f"  SO:  {args.so} (sha256={report['so_sha256']})")

    def _save():
        if args.out:
            os.makedirs(os.path.dirname(os.path.abspath(args.out)), exist_ok=True)
            write_compact_json(args.out, report, default=str)

    failed = []
    for name in suites:
        t0 = time.perf_counter()
        try:
            res = SUITE_REGISTRY[name](args)
            status = "PASS"
        except Exception as e:  # noqa: BLE001
            if not args.keep_going:
                raise
            import traceback
            res = {"error": f"{type(e).__name__}: {e}"[:4000], "traceback": traceback.format_exc()[-4000:]}
            status = "FAIL"
            failed.append(name)
            print(f"[FAIL] Gate A {name}: {type(e).__name__}: {str(e)[:2000]}")
        dt = time.perf_counter() - t0
        report["results"][name] = {"status": status, "elapsed_s": round(dt, 2), "details": res}
        _save()

    report["passed_count"] = len(suites) - len(failed)
    report["failed_suites"] = failed
    _save()
    if args.out:
        print(f"Saved Gate A report to {args.out}")
    if failed:
        print(f"\n========== GATE A FAIL: {len(suites) - len(failed)}/{len(suites)} SUITES PASSED (failed: {failed}) ==========")
        sys.exit(1)
    print(f"\n========== GATE A PASS: {len(suites)}/{len(suites)} SUITES PASSED ==========")


if __name__ == "__main__":
    main()
