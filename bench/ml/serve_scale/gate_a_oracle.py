#!/usr/bin/env python3
"""
Gate A Certification Suite for AlienServe-Scale (v6 Section 8.1).

Python keeps the command line, report, tokenizer and external PyTorch / transformers /
safetensors oracle, plus the BF16 and AWQ suites whose references are still interleaved
with engine calls. HTTP, process and compute-sanitizer orchestration are pure Alien in
gate_a_http_process.aln. Engine suites that need only token ids -- smoke, Llama, routing,
the sampler and the isolated routing, sanitizer and timeout subtests -- are pure Alien in
gate_a_engine.aln, on the raw frozen C ABI. For those suites this file tokenizes before the engine opens. It
copies the library under test to a private file, hashes that copy, and points every suite
at it, so the report can't name one build while a suite certifies another.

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
import atexit
import ctypes
import hashlib
import json
import math
import os
import random
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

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
    lib = ctypes.CDLL(_library(so_path))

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


# The HTTP and process suites live in gate_a_http_process.aln, and the engine suites that
# need only token ids live in gate_a_engine.aln. This file tokenizes, compiles both programs
# once per run, and turns a failed check into an AssertionError with the program's message,
# so --keep-going records it like any other.
_GATE_ALIEN_BIN = None
_GATE_ENGINE_BIN = None
_GATE_TMP = None
_SO_SNAPSHOT = None

CAPITAL_PROMPT = "The capital of France is Paris, and the capital of Japan is"
# What each isolated subtest needs from the tokenizer: model and prompt. Racecheck takes its
# model from the environment, as it always has.
_SUBTEST_MODELS = {
    "b24_min_bucket48_8b": ("b24_min_bucket48", "Qwen3-8B", CAPITAL_PROMPT),
    "b24_min_bucket48_32b": ("b24_min_bucket48", "Qwen3-32B", CAPITAL_PROMPT),
    "cabi_collective_timeout": ("cabi_collective_timeout", "Qwen3-8B", "The capital of France is"),
    "sanitizer_step": ("sanitizer_step", "Qwen3-8B", "Hello world, this is a sanitizer run"),
}


def _subtest_spec(name):
    if name == "racecheck_step":
        model = os.environ.get("AS_RACECHECK_MODEL", "Qwen3-8B")
        return name, model, "Hello world, this is a racecheck run"
    return _SUBTEST_MODELS.get(name, (name, "Qwen3-8B", CAPITAL_PROMPT))


def _gate_tmp():
    global _GATE_TMP
    if not _GATE_TMP:
        # Resolved, because the engine program looks the library up by path in /proc/self/maps.
        _GATE_TMP = os.path.realpath(tempfile.mkdtemp(prefix="as_gate_aln_"))
        atexit.register(shutil.rmtree, _GATE_TMP, True)
    return _GATE_TMP


def _snapshot_library(path):
    """Copy the library under test to a private file, once, before anything hashes it.

    Suites used to reopen the named path all run long, so a rebuild partway through could
    leave the report hashing one build while later suites certified another, rollback and
    all. The copy is what gets hashed and what the ctypes and Alien suites open. The library
    carries no $ORIGIN rpath, which is what makes a copy safe to load. The first call decides:
    a library that only appears later was never hashed, so it can't be used.
    """
    global _SO_SNAPSHOT
    if _SO_SNAPSHOT is None:
        _SO_SNAPSHOT = ""
        if os.path.isfile(path):
            dst = os.path.join(_gate_tmp(), os.path.basename(path))
            shutil.copyfile(path, dst)
            shutil.copymode(path, dst)
            _SO_SNAPSHOT = dst
    return _SO_SNAPSHOT


def _library(path):
    """The private copy, which every suite has to open. There is no falling back to path."""
    so = _snapshot_library(path)
    if not so:
        raise RuntimeError(f"engine library not found when the gate started: {path}")
    return so


def _alien_compiler():
    repo = Path(__file__).resolve().parents[3]
    compiler = repo / "build" / "alien"
    if not compiler.is_file():
        compiler = Path(DEFAULT_ROOT) / "build" / "alien"
    if not compiler.is_file():
        raise RuntimeError(f"build/alien not found (looked in {repo} and {DEFAULT_ROOT}); "
                           "run make compiler, or set ALIEN_GATE_A_HTTP_BIN and ALIEN_GATE_A_ENGINE_BIN")
    return repo, compiler


def _compile(cmd, what):
    p = subprocess.run(cmd, capture_output=True, text=True)
    if p.returncode != 0:
        raise RuntimeError(f"cannot build {what} (rc={p.returncode}):\n{p.stdout}{p.stderr}")


def _gate_alien_bin():
    """Compile gate_a_http_process.aln once per run, or use $ALIEN_GATE_A_HTTP_BIN."""
    global _GATE_ALIEN_BIN
    if not _GATE_ALIEN_BIN:
        _GATE_ALIEN_BIN = os.environ.get("ALIEN_GATE_A_HTTP_BIN")
    if not _GATE_ALIEN_BIN:
        repo, compiler = _alien_compiler()
        out = os.path.join(_gate_tmp(), "gate_a_http_process")
        _compile([str(compiler), "--acr", "-O2", "--lib-dir", str(repo / "lib"),
                  "--lib-dir", str(repo / "bench" / "ml" / "serve"),
                  "--file", str(Path(__file__).resolve().with_name("gate_a_http_process.aln")),
                  "--bin", out], "gate_a_http_process.aln")
        _GATE_ALIEN_BIN = out
    return _GATE_ALIEN_BIN


def _gate_engine_bin():
    """Compile gate_a_engine.aln once per run, or use $ALIEN_GATE_A_ENGINE_BIN.

    The program opens the library with dlopen, so cc links it, as the train gate links.
    """
    global _GATE_ENGINE_BIN
    if not _GATE_ENGINE_BIN:
        _GATE_ENGINE_BIN = os.environ.get("ALIEN_GATE_A_ENGINE_BIN")
    if not _GATE_ENGINE_BIN:
        repo, compiler = _alien_compiler()
        cc = shutil.which("cc")
        if not cc:
            raise RuntimeError("cc not found, and the engine suites need it to link "
                               "gate_a_engine.aln; or set ALIEN_GATE_A_ENGINE_BIN")
        obj = os.path.join(_gate_tmp(), "gate_a_engine.o")
        out = os.path.join(_gate_tmp(), "gate_a_engine")
        _compile([str(compiler), "-O2", "--lib-dir", str(repo / "lib"),
                  "--lib-dir", str(repo / "bench" / "ml" / "serve"),
                  "--file", str(Path(__file__).resolve().with_name("gate_a_engine.aln")),
                  "--out-obj", obj], "gate_a_engine.aln")
        _compile([cc, "-O2", obj, "-ldl", "-lpthread", "-lm", "-o", out], "gate_a_engine")
        _GATE_ENGINE_BIN = out
    return _GATE_ENGINE_BIN


def _token_ids(args, model, prompt):
    tok = AutoTokenizer.from_pretrained(os.path.join(args.models_dir, model))
    return ",".join(str(int(i)) for i in tok.encode(prompt))


class _Cancelled(BaseException):
    """TERM or INT arrived while a helper ran."""


def _kill_session(sid):
    """Kill what is left in a helper's session. timeout(1) gives its child a group of its own."""
    for name in os.listdir("/proc"):
        try:
            if name.isdigit() and os.getsid(int(name)) == sid:
                os.kill(int(name), signal.SIGKILL)
        except OSError:
            pass


def _run_gate_child(argv, stdin_text, timeout_s=None):
    """Run one helper, forwarding cancellation and enforcing its one time limit.

    The helper owns servers and GPU work, so cancellation has to reach it first. Forward
    TERM or INT, give it a minute to clean up, then die by the same signal rather than letting
    --keep-going record a cancelled suite and carry on. However the helper ends, whatever is
    left in its session is killed.
    """
    child = []
    received = []

    def forward(signum, _frame):
        if not received:
            received.append(signum)
            if child:
                raise _Cancelled

    previous = {}
    try:
        for sig in (signal.SIGTERM, signal.SIGINT):
            previous[sig] = signal.signal(sig, forward)
    except ValueError:  # not the main thread; the caller keeps its own handlers
        previous = {}
    try:
        p = subprocess.Popen(argv, stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                             stderr=subprocess.PIPE, text=True, errors="replace",
                             start_new_session=True)
        try:
            try:
                child.append(p)
                if received:
                    raise _Cancelled
                p.stdout_text, p.stderr_text = p.communicate(stdin_text, timeout=timeout_s)
            finally:
                child.clear()  # from here on, a signal is only recorded
        except _Cancelled:
            p.send_signal(received[0])
            try:
                p.wait(timeout=60)
            except subprocess.TimeoutExpired:
                pass
        except subprocess.TimeoutExpired:
            _kill_session(p.pid)
            p.communicate()
            if not received:
                raise AssertionError(f"{os.path.basename(argv[0])} {argv[1] if len(argv) > 1 else ''} "
                                     f"exceeded its {timeout_s} s limit")
        finally:
            # Always, and while signals are still only recorded: checking for one first would leave a gap.
            _kill_session(p.pid)
    finally:
        for sig, handler in previous.items():
            signal.signal(sig, handler)
    if received:
        if _GATE_TMP:
            shutil.rmtree(_GATE_TMP, True)  # dying by signal skips atexit
        signal.signal(received[0], signal.SIG_DFL)
        os.kill(os.getpid(), received[0])
    return p


def _gate_result(p, what, tag="GATE_JSON:"):
    result = None
    for line in p.stdout_text.removesuffix("\n").split("\n") if p.stdout_text else []:
        if line.startswith(tag):
            result = line[len(tag):]
        else:
            print(line)
    if p.returncode != 0:
        raise AssertionError(p.stderr_text.strip() or f"{what} exited {p.returncode}")
    if result is None:
        raise RuntimeError(f"{what} reported no result:\n{p.stdout_text}{p.stderr_text}")
    return json.loads(result)


def _gate_engine(op, args, model, ids, extra=""):
    """Run one engine operation. Two hours is its one limit, as for the PyTorch reference."""
    argv = [_gate_engine_bin(), op, _library(args.so), args.models_dir, model,
            args.tp_devices, ids, extra]
    return _gate_result(_run_gate_child(argv, "", timeout_s=7200), f"gate_a_engine {op}",
                        "GATE_JSON:" if op in ("smoke", "llama70b_smoke", "sampler_abi") else "SUBTEST_JSON:")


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


def _gate_alien(op, args, **extra):
    """Run one operation of gate_a_http_process.aln and return the result it reports."""
    # Tokenize whatever the operation's engine children need, before any engine opens. A
    # memcheck-only run doesn't touch the AWQ tokenizer, as it didn't before.
    ids = {}
    tools = [t for t in args.sanitizer_tools.split(",") if t]
    if op == "routing_perturb":
        ids["capital"] = _token_ids(args, "Qwen3-8B", CAPITAL_PROMPT)
    elif op == "fault_injection":
        ids["cabi"] = _token_ids(args, "Qwen3-8B", "The capital of France is")
    elif op == "sanitizer":
        if any(t != "racecheck" for t in tools):
            ids["sanitizer"] = _token_ids(args, "Qwen3-8B", "Hello world, this is a sanitizer run")
        if "racecheck" in tools:
            ids["race8"] = _token_ids(args, "Qwen3-8B", "Hello world, this is a racecheck run")
            ids["raceawq"] = _token_ids(args, "Qwen3-32B-AWQ", "Hello world, this is a racecheck run")
    elif op == "subtest":
        _op, model, prompt = _subtest_spec(extra["subtest"]["name"])
        ids["subtest"] = _token_ids(args, model, prompt)
    cfg = {
        "op": op,
        "python": sys.executable,
        "oracle": os.path.abspath(__file__),
        "engine_bin": _gate_engine_bin() if ids else "",
        "ids": ids,
        "models_dir": args.models_dir,
        "bin": args.bin,
        "so": _snapshot_library(args.so),
        "port": args.port,
        "tp_devices": args.tp_devices,
        "skip_sanitizer": args.skip_sanitizer,
        "sanitizer_log_dir": args.sanitizer_log_dir,
        "sanitizer_max_rss_gib": args.sanitizer_max_rss_gib,
        "sanitizer_tools": args.sanitizer_tools,
        "compute_sanitizer": shutil.which("compute-sanitizer") or os.path.join(DEFAULT_CUDA_HOME, "bin", "compute-sanitizer"),
        "page_size": os.sysconf("SC_PAGE_SIZE"),
        "gpu_ccs": {},
    }
    if op == "sanitizer" and not args.skip_sanitizer and "racecheck" in args.sanitizer_tools.split(","):
        devs = parse_device_ids(args.tp_devices) if args.tp_devices else [0, 1]
        cfg["gpu_ccs"] = {str(d): list(_detect_gpu_cc(d)) for d in devs}
    cfg.update(extra)
    return _gate_result(_run_gate_child([_gate_alien_bin()], json.dumps(cfg) + "\n"),
                        f"gate_a_http_process {op}")


def run_isolated_subtest(subtest_name, args, env_extra=None, expect_rc=0, timeout_s=300):
    """Run a targeted subtest in a clean child Python process with exact env vars."""
    r = _gate_alien("subtest", args, subtest={
        "name": subtest_name, "env": env_extra or {},
        "expect_rc": -1 if expect_rc is None else expect_rc, "timeout_s": timeout_s})
    return r["rc"], r["elapsed_ms"], r["result"], r["stdout"], r["stderr"]


def parse_device_ids(csv_str):
    if not csv_str:
        return None
    return [int(x.strip()) for x in csv_str.split(",") if x.strip()]


# ============================================================================
# Suite 1: Smoke (Frozen ABI + Quick TP=2 Parity + /health & /metrics)
# ============================================================================
def suite_smoke(args):
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = ",".join(str(int(i)) for i in tok.encode(CAPITAL_PROMPT))
    gen = _gate_engine("smoke", args, "Qwen3-8B", ids)["tokens"]
    assert "Tokyo" in tok.decode(gen), f"smoke incoherent output: {tok.decode(gen)!r}"
    return _gate_alien("smoke_http", args, sample_text=tok.decode(gen))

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
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = ",".join(str(int(i)) for i in tok.encode(CAPITAL_PROMPT))
    r = _gate_engine("llama70b_smoke", args, "Llama-3.1-70B-Instruct-AWQ", ids)
    text = tok.decode(r["tokens"])
    assert "Tokyo" in text, f"Llama-3.1-70B-AWQ incoherent continuation: {text!r}"
    print(f"[PASS] Gate A llama70b_smoke (stretch): KV={r['num_kv_blocks']} blocks ({r['kv_capacity_tokens']} tokens), "
          f"prefill + 8 decode mismatch_bits=0 nonfinite=0, text={text!r}")
    return {"create_s": r["create_s"], "num_kv_blocks": r["num_kv_blocks"],
            "kv_capacity_tokens": r["kv_capacity_tokens"],
            "weight_bytes_total": r["weight_bytes_total"], "kv_cache_bytes_total": r["kv_cache_bytes_total"],
            "load_ms": r["load_ms"], "graph_capture_ms": r["graph_capture_ms"],
            "text": text, "tokens": r["tokens"], "decode_schedules": r["decode_schedules"]}


# ============================================================================
# Suite 5: Routing, Perturbation, Padding & Sparse Logits-Gen Stress
# ============================================================================
def suite_routing_perturb(args):
    # Every cell runs in its own engine child with a forced transport.
    # gate_a_http_process.aln launches them and checks what they report.
    return _gate_alien("routing_perturb", args)


# ============================================================================
# Suite 6: Unified Finite Sampler & Negative ABI / Descriptor Certification
# ============================================================================
def suite_sampler_abi(args):
    mdir = os.path.join(args.models_dir, "Qwen3-8B")
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = ",".join(str(int(i)) for i in tok.encode("Write one random English word:"))
    # CLI fail-closed checks first, as before, then the engine suite. The RoPE directory is
    # prepared here because patching a checkpoint is the safetensors boundary's job.
    cli = _gate_alien("sampler_cli", args)
    with tempfile.TemporaryDirectory(prefix="as_rope_neg_") as tmpd:
        bad_rope_dir = make_patched_model_dir(mdir, tmpd, cfg_patch=lambda c: c.__setitem__("rope_theta", 1e-38))
        r = _gate_engine("sampler_abi", args, "Qwen3-8B", ids, bad_rope_dir)
    assert r["checked_tp_sizes"] == [1, 2] and r["adversarial_sampler_ok"] is True, f"incomplete sampler suite: {r}"
    return {"checked_tp_sizes": r["checked_tp_sizes"], "cli_tp4_rc": cli["cli_tp4_rc"],
            "adversarial_sampler_ok": True}


# ============================================================================
# Suite 7: Live HTTP/SSE Server Soak (+ Optional compute-sanitizer)
# ============================================================================
def suite_soak(args):
    return _gate_alien("soak", args)


def suite_sanitizer(args):
    # Handle the skip here, before anything compiles: a skipped suite needs no toolchain.
    if args.skip_sanitizer:
        print("[SKIP] Gate A sanitizer (--skip-sanitizer)")
        return {"skipped": True}
    return _gate_alien("sanitizer", args)


def suite_fault_injection(args):
    return _gate_alien("fault_injection", args)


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
    if args.subtest == "pt_ref":
        _pt_ref_worker(args.ref_model, args.ref_out)
        return
    known = {"routing_matrix", "no_p2p", "no_dma_qual", "logits_gen_boundary"} | set(_SUBTEST_MODELS) | {"racecheck_step"}
    if args.subtest not in known:
        raise ValueError(f"Unknown internal subtest: {args.subtest}")
    op, model, prompt = _subtest_spec(args.subtest)
    extra = os.environ.get("AS_RACECHECK_ENGINES", "auto,host,tp1") if op == "racecheck_step" else ""
    result = _gate_engine(op, args, model, _token_ids(args, model, prompt), extra)
    # Key order follows the Alien encoder's alphabetical objects, as the reports already do.
    print("SUBTEST_JSON:" + json.dumps(result))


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
    if args.subtest != "pt_ref":  # the reference worker never opens the library
        _snapshot_library(args.so)

    if args.subtest:
        dispatch_subtest(args)
        return

    suites = parse_suites(args.suite)
    report = {
        "timestamp_utc": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
        "bin": args.bin,
        "bin_sha256": sha256_file(args.bin),
        "so": args.so,
        "so_sha256": sha256_file(_SO_SNAPSHOT) if _SO_SNAPSHOT else None,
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

    alien_suites = {"smoke", "parity_32b", "routing_perturb", "sampler_abi", "soak",
                    "fault_injection"} | (set() if args.skip_sanitizer else {"sanitizer"})
    engine_suites = {"smoke", "parity_32b", "llama70b_smoke", "routing_perturb", "sampler_abi",
                     "fault_injection"} | (set() if args.skip_sanitizer else {"sanitizer"})
    setup_errors = {}
    for needed, build in ((alien_suites, _gate_alien_bin), (engine_suites, _gate_engine_bin)):
        if set(suites) & needed:
            try:
                build()  # before timing, but a failure belongs to the affected suites
            except Exception as e:  # noqa: BLE001
                for name in set(suites) & needed:
                    setup_errors.setdefault(name, e)
    failed = []
    for name in suites:
        t0 = time.perf_counter()
        try:
            if name in setup_errors:
                raise setup_errors[name]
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
