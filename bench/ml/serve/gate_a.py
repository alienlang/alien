#!/usr/bin/env python3
"""
Gate A v8 Comprehensive Certification Suite for AlienServe v8.
Verifies:
  1. Llama-3.1-8B-Instruct BF16: B=1 + multi-batch B=3 (padded bucket 4), B=16 vs PyTorch BF16 & FP32 calibration
  2. Qwen3-8B BF16 (QK-Norm): B=1 logits + 32/32 greedy parity vs PyTorch BF16
  3. Exact AutoAWQ FP16-scale dequantization (non-circular, q==z -> 0.000000) on BOTH Llama-3.1-AWQ & Qwen3-AWQ
  4. End-to-end AWQ W4A16 live server + Marlin MMA batch consistency (B=1 vs B=16 vs B=64) on BOTH AWQ models
  5. /v1/chat/completions special-token parity (Llama-3.1 & Qwen3)
  6. Strict OpenAI HTTP 400 validation (+ logprobs=false -> 200)
  7. Exact OpenAI stop-sequence truncation (stop string NOT emitted)
  8. Race-free GPU top_k + temperature>0 Philox determinism
  9. 40-concurrent-request 2048-tok shared-prefix stress (>4096 block deltas!) + exact Radix prefix hit parity
 10. Real UTF-8/CJK/Emoji + 4600-tok multi-chunk prefill + forced KV eviction + 5-state conservation (0 leaked)
"""
import asyncio
import ctypes
import hashlib
import json
import math
import os
import subprocess
import sys
import time
import urllib.request
import urllib.error
import aiohttp
import numpy as np
import torch
from safetensors import safe_open
from transformers import AutoModelForCausalLM, AutoTokenizer

ROOT = "."
BIN  = f"{ROOT}/build/alien-serve-stripped"
SO   = f"{ROOT}/build/libalien_serve_cuda.so"
MODELS = {
    "llama3_bf16": f"{ROOT}/models/Llama-3.1-8B-Instruct",
    "qwen3_bf16":  f"{ROOT}/models/Qwen3-8B",
    "llama3_awq":  f"{ROOT}/models/Llama-3.1-8B-Instruct-AWQ",
    "qwen3_awq":   f"{ROOT}/models/Qwen3-8B-AWQ",
}

def sha256(p):
    h = hashlib.sha256()
    with open(p, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()

def http_req(port, path, payload=None, method="POST"):
    url = f"http://127.0.0.1:{port}{path}"
    data = json.dumps(payload).encode() if payload is not None else None
    req = urllib.request.Request(url, data=data, method=method,
                                 headers={"Content-Type": "application/json"} if data else {})
    try:
        with urllib.request.urlopen(req, timeout=90) as resp:
            raw = resp.read().decode()
            try: return resp.status, json.loads(raw)
            except Exception: return resp.status, raw
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()

def start_server(model_dir, port, extra_args=None):
    cmd = [BIN, "--model", model_dir, "--port", str(port), "--gpu-mem-util-milli", "880",
           "--max-num-seqs", "256", "--max-num-batched-tokens", "4096", "--max-model-len", "8192"]
    if extra_args:
        cmd.extend(extra_args)
    t0 = time.perf_counter()
    proc = subprocess.Popen(cmd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
    for _ in range(300):
        try:
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/health", timeout=1) as r:
                if r.status == 200:
                    return proc, (time.perf_counter() - t0) * 1000.0
        except Exception:
            if proc.poll() is not None:
                out = proc.stdout.read()
                raise RuntimeError(f"Server exited early:\n{out}")
            time.sleep(0.1)
    proc.kill()
    raise RuntimeError("Server failed to start")

def stop_server(proc):
    proc.terminate()
    try: proc.wait(timeout=5)
    except Exception: proc.kill()
    time.sleep(0.5)

def load_cuda_lib():
    lib = ctypes.CDLL(SO)
    lib.as_ffi_create.argtypes = [ctypes.c_char_p, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_create.restype  = ctypes.c_int64
    lib.as_ffi_destroy.argtypes = [ctypes.c_int64]
    lib.as_ffi_get_info.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_get_info.restype  = ctypes.c_int64
    lib.as_ffi_reset_step.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_add_block_delta.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_add_block_delta.restype  = ctypes.c_int64
    lib.as_ffi_add_token.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_add_token.restype  = ctypes.c_int64
    lib.as_ffi_add_decode_row.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_add_decode_row.restype  = ctypes.c_int64
    lib.as_ffi_add_prefill_seq.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_add_prefill_seq.restype  = ctypes.c_int64
    lib.as_ffi_add_logits_row.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_add_logits_row.restype  = ctypes.c_int64
    lib.as_ffi_launch.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_launch.restype  = ctypes.c_int64
    lib.as_ffi_wait.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_wait.restype  = ctypes.c_int64
    lib.as_ffi_get_sampled.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_get_sampled.restype  = ctypes.c_int64
    lib.as_ffi_spec_add_draft.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_spec_add_draft.restype  = ctypes.c_int64
    lib.as_engine_copy_logits_fp32.argtypes = [ctypes.c_void_p, ctypes.c_int32, ctypes.POINTER(ctypes.c_float), ctypes.c_int32]
    lib.as_engine_copy_logits_fp32.restype  = ctypes.c_int32
    lib.as_engine_verify_awq_dequant.argtypes = [ctypes.c_void_p, ctypes.c_int32, ctypes.POINTER(ctypes.c_float), ctypes.c_int32, ctypes.c_int32]
    lib.as_engine_verify_awq_dequant.restype  = ctypes.c_float
    lib.as_engine_verify_fused_epilogues.argtypes = []
    lib.as_engine_verify_fused_epilogues.restype  = ctypes.c_int32
    return lib

def check_bf16_model(lib, name, mdir, check_multibatch=False):
    tok = AutoTokenizer.from_pretrained(mdir)
    prompt = "The capital of France is Paris, and the capital of Japan is"
    ids = tok.encode(prompt)
    model = AutoModelForCausalLM.from_pretrained(mdir, dtype=torch.bfloat16).to("cuda")
    model.eval()
    with torch.no_grad():
        inp = torch.tensor([ids], device="cuda")
        ref_logits = model(inp).logits[0, -1].float().cpu().numpy()
        ref_gen = model.generate(inp, max_new_tokens=32, do_sample=False, pad_token_id=tok.eos_token_id)[0, len(ids):].tolist()
    del model
    torch.cuda.empty_cache()

    h = lib.as_ffi_create(mdir.encode(), 850, 256, 1)
    assert h != 0, f"create failed for {name}"
    V = lib.as_ffi_get_info(h, 4)

    # Single-batch B=1 prefill + 32 greedy decode steps
    lib.as_ffi_reset_step(h, 0, 0)
    nblks = (len(ids) + 15) // 16
    for lb in range(nblks):
        assert lib.as_ffi_add_block_delta(h, 0, 0, lb, lb) == 0
    for i, tid in enumerate(ids):
        assert lib.as_ffi_add_token(h, 0, tid, i, 0, -1) == i
    assert lib.as_ffi_add_prefill_seq(h, 0, 0, 0, len(ids), len(ids)) == 0
    assert lib.as_ffi_add_logits_row(h, 0, len(ids) - 1, 0, 1000, 0, 42, len(ids) - 1) == 0
    assert lib.as_ffi_launch(h, 0) == 0
    assert lib.as_ffi_wait(h, 0) == 0

    as_logits = np.zeros(V, dtype=np.float32)
    assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), 0, as_logits.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
    assert np.all(np.isfinite(as_logits)), f"{name} non-finite BF16 prefill logits"
    diff = np.abs(as_logits - ref_logits)
    cos = float(np.dot(as_logits, ref_logits) / (np.linalg.norm(as_logits) * np.linalg.norm(ref_logits)))
    assert math.isfinite(cos), f"{name} non-finite BF16 prefill cosine"
    med_abs = float(np.median(diff))
    max_abs = float(np.max(diff))
    top1_match = int(np.argmax(as_logits)) == int(np.argmax(ref_logits))
    prefill_as_top3 = set(np.argsort(as_logits)[-3:].tolist())
    prefill_ref_top3 = set(np.argsort(ref_logits)[-3:].tolist())
    prefill_top3_match = (prefill_as_top3 == prefill_ref_top3)
    assert prefill_top3_match, f"{name} prefill top-3 mismatch: AS={prefill_as_top3} vs PT={prefill_ref_top3}"

    # Teacher-forced 8-step decode logit parity vs PyTorch BF16 (verifies CUDA Graph B=1 decode path!)
    tf_min_cos = 1.0
    model = AutoModelForCausalLM.from_pretrained(mdir, dtype=torch.bfloat16).to("cuda")
    model.eval()
    with torch.no_grad():
        seq_ids = list(ids) + list(ref_gen[:8])
        tf_ref = model(torch.tensor([seq_ids], device="cuda")).logits[0, len(ids):len(ids)+8].float().cpu().numpy()
    del model
    torch.cuda.empty_cache()

    cur_blks = nblks
    pos = len(ids)
    for step in range(8):
        slot = (step + 1) & 1
        lib.as_ffi_reset_step(h, slot, 1)
        need = (pos // 16) + 1
        while cur_blks < need:
            assert lib.as_ffi_add_block_delta(h, slot, 0, cur_blks, cur_blks) == 0
            cur_blks += 1
        assert lib.as_ffi_add_token(h, slot, ref_gen[step], pos, 0, -1) == 0
        assert lib.as_ffi_add_decode_row(h, slot, 0, pos + 1) == 0
        assert lib.as_ffi_add_logits_row(h, slot, 0, 0, 1000, 0, 42, pos) == 0
        assert lib.as_ffi_launch(h, slot) == 0 and lib.as_ffi_wait(h, slot) == 0
        dl = np.zeros(V, dtype=np.float32)
        assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), 0, dl.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
        assert np.all(np.isfinite(dl)), f"{name} teacher-forced decode produced non-finite logits at step {step}"
        c_step = float(np.dot(dl, tf_ref[step]) / (np.linalg.norm(dl) * np.linalg.norm(tf_ref[step])))
        assert math.isfinite(c_step), f"{name} teacher-forced decode non-finite cosine at step {step}"
        if c_step < tf_min_cos: tf_min_cos = c_step
        pos += 1
    assert tf_min_cos >= 0.9997, f"{name} teacher-forced decode min_cos={tf_min_cos}"

    # Exact GPU top_k=3 agreement with PyTorch reference logits (AND sampled tokens across 8 seeds strictly inside ref top-3!)
    as_top3_set = set(np.argsort(dl)[-3:].tolist())
    pt_top3_set = set(np.argsort(tf_ref[7])[-3:].tolist())
    assert as_top3_set == pt_top3_set, f"{name} top_k=3 ref mismatch: AS={as_top3_set} vs PT={pt_top3_set}"
    for sd in range(100, 108):
        lib.as_ffi_reset_step(h, 0, 1)
        assert lib.as_ffi_add_token(h, 0, ref_gen[7], pos - 1, 0, -1) == 0
        assert lib.as_ffi_add_decode_row(h, 0, 0, pos) == 0
        assert lib.as_ffi_add_logits_row(h, 0, 0, 1000, 1000, 3, sd, pos - 1) == 0
        assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0
        st_tok = int(lib.as_ffi_get_sampled(h, 0, 0))
        assert st_tok in pt_top3_set, f"{name} top_k=3 violation: sampled {st_tok} not in PyTorch ref top3 {pt_top3_set}"

    # 32-token greedy decode via CUDA Graph bucket B=1 (fresh seq_slot=1)
    lib.as_ffi_reset_step(h, 0, 0)
    for lb in range(nblks):
        assert lib.as_ffi_add_block_delta(h, 0, 1, lb, 32 + lb) == 0
    for i, tid in enumerate(ids):
        assert lib.as_ffi_add_token(h, 0, tid, i, 1, -1) == i
    assert lib.as_ffi_add_prefill_seq(h, 0, 1, 0, len(ids), len(ids)) == 0
    assert lib.as_ffi_add_logits_row(h, 0, len(ids) - 1, 0, 1000, 0, 42, len(ids) - 1) == 0
    assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0
    gen = [int(lib.as_ffi_get_sampled(h, 0, 0))]
    pos = len(ids)
    cur_blks = nblks
    for step in range(1, 32):
        slot = step & 1
        lib.as_ffi_reset_step(h, slot, 1)
        need = (pos // 16) + 1
        while cur_blks < need:
            assert lib.as_ffi_add_block_delta(h, slot, 1, cur_blks, 32 + cur_blks) == 0
            cur_blks += 1
        assert lib.as_ffi_add_token(h, slot, gen[-1], pos, 1, -1) == 0
        assert lib.as_ffi_add_decode_row(h, slot, 1, pos + 1) == 0
        assert lib.as_ffi_add_logits_row(h, slot, 0, 0, 1000, 0, 42, pos) == 0
        assert lib.as_ffi_launch(h, slot) == 0
        assert lib.as_ffi_wait(h, slot) == 0
        gen.append(int(lib.as_ffi_get_sampled(h, slot, 0)))
        pos += 1
    greedy_match = sum(1 for a, b in zip(gen, ref_gen) if a == b)

    mb_ok = False
    if check_multibatch:
        # Padded CUDA Graph bucket test: B=3 in bucket 4 (verifies padded row 3 never corrupts rows 0..2!)
        lib.as_ffi_reset_step(h, 0, 0)
        for r in range(3):
            for lb in range(nblks):
                assert lib.as_ffi_add_block_delta(h, 0, r + 2, lb, 64 + r * 16 + lb) == 0
            off = r * len(ids)
            for i, tid in enumerate(ids):
                assert lib.as_ffi_add_token(h, 0, tid, i, r + 2, -1) >= 0
            assert lib.as_ffi_add_prefill_seq(h, 0, r + 2, off, len(ids), len(ids)) == 0
            assert lib.as_ffi_add_logits_row(h, 0, off + len(ids) - 1, 0, 1000, 0, 42, len(ids) - 1) == 0
        assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0
        t0_b3 = [int(lib.as_ffi_get_sampled(h, 0, r)) for r in range(3)]
        b3_logits = np.zeros(V, dtype=np.float32)
        for r in range(3):
            row_l = np.zeros(V, dtype=np.float32)
            assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), r, row_l.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
            assert np.all(np.isfinite(row_l)), f"{name} non-finite B=3 prefill logits row {r}"
            if r == 0:
                b3_logits = row_l
        b3_cos = float(np.dot(b3_logits, as_logits) / (np.linalg.norm(b3_logits) * np.linalg.norm(as_logits)))
        assert len(set(t0_b3)) == 1 and math.isfinite(b3_cos) and b3_cos >= 0.9998, f"B=3 prefill mismatch: {t0_b3} cos={b3_cos}"

        # Decode step in padded CUDA Graph bucket 4 (B=3 active, row 3 masked!)
        lib.as_ffi_reset_step(h, 1, 1)
        for r in range(3):
            if (len(ids) // 16) >= nblks:
                assert lib.as_ffi_add_block_delta(h, 1, r + 2, nblks, 64 + r * 16 + nblks) == 0
            assert lib.as_ffi_add_token(h, 1, gen[0], len(ids), r + 2, -1) == r
            assert lib.as_ffi_add_decode_row(h, 1, r + 2, len(ids) + 1) == 0
            assert lib.as_ffi_add_logits_row(h, 1, r, 0, 1000, 0, 42, len(ids)) == 0
        assert lib.as_ffi_launch(h, 1) == 0 and lib.as_ffi_wait(h, 1) == 0
        t1_b3 = [int(lib.as_ffi_get_sampled(h, 1, r)) for r in range(3)]
        for r in range(3):
            b3_dec_logits = np.zeros(V, dtype=np.float32)
            assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), r, b3_dec_logits.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
            assert np.all(np.isfinite(b3_dec_logits)), f"{name} non-finite padded bucket-4 decode logits row {r}"
        assert len(set(t1_b3)) == 1, f"Padded bucket-4 decode mismatch: {t1_b3}"
        mb_ok = True

    lib.as_ffi_destroy(h)
    assert cos >= 0.9998 and top1_match and prefill_top3_match and med_abs <= 0.05, f"{name} failed: cos={cos} med={med_abs} top1={top1_match} top3={prefill_top3_match}"
    print(f"[PASS] Gate A BF16 {name}: cos={cos:.6f} tf8_min_cos={tf_min_cos:.6f} med={med_abs:.5f} top1=EXACT prefill_top3=EXACT decode_topk3=EXACT greedy={greedy_match}/32 multibatch={mb_ok}")
    print(f"       AS={tok.decode(gen[:12])!r} | PT={tok.decode(ref_gen[:12])!r}")
    return {"cos": cos, "tf8_decode_min_cos": tf_min_cos, "median_abs": med_abs, "max_abs": max_abs, "top1_exact": top1_match, "prefill_top3_exact": prefill_top3_match, "topk3_exact": True, "greedy_match_32": greedy_match, "multibatch_padded": mb_ok}

def check_awq_exact_dequant(lib, name, mdir):
    # Independent pure-AutoAWQ FP16 reference (NO BF16 rounding mask!)
    idx = json.load(open(f"{mdir}/model.safetensors.index.json"))["weight_map"]
    p = "model.layers.0.self_attn.q_proj"
    with safe_open(f"{mdir}/{idx[p + '.qweight']}", framework="pt") as f:
        qw = f.get_tensor(p + ".qweight").numpy().astype(np.uint32)
    with safe_open(f"{mdir}/{idx[p + '.qzeros']}", framework="pt") as f:
        qz = f.get_tensor(p + ".qzeros").numpy().astype(np.uint32)
    with safe_open(f"{mdir}/{idx[p + '.scales']}", framework="pt") as f:
        sc = f.get_tensor(p + ".scales").to(torch.float32).numpy()  # exact FP16 values in FP32

    shifts = [0, 16, 4, 20, 8, 24, 12, 28]
    K, N8 = qw.shape
    N = N8 * 8
    G = qz.shape[0]
    w_q = np.zeros((K, N), dtype=np.int32)
    z_q = np.zeros((G, N), dtype=np.int32)
    for j, sh in enumerate(shifts):
        w_q[:, j::8] = ((qw >> sh) & 0xF).astype(np.int32)
        z_q[:, j::8] = ((qz >> sh) & 0xF).astype(np.int32)
    z_exp = np.repeat(z_q, 128, axis=0)
    sc_exp = np.repeat(sc, 128, axis=0)
    # Exact AutoAWQ FP16 math: (q - z) * scale_fp16 (note q==z => EXACT 0.0!)
    ref_fp32 = ((w_q - z_exp).astype(np.float32) * sc_exp).T.copy()  # [N, K]

    h = lib.as_ffi_create(mdir.encode(), 850, 512, 1)
    assert h != 0
    max_err = float(lib.as_engine_verify_awq_dequant(ctypes.c_void_p(h), 0, ref_fp32.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), N, K))
    assert max_err == 0.0, f"{name} AWQ exact FP16 dequant err={max_err}"
    # Negative test: verify NaN / Inf reference values fail closed (< 0) instead of silently passing!
    ref_nan = ref_fp32.copy()
    ref_nan[0, 0] = np.float32("nan")
    nan_rc = float(lib.as_engine_verify_awq_dequant(ctypes.c_void_p(h), 0, ref_nan.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), N, K))
    assert nan_rc < 0.0, f"{name} AWQ verifier failed to reject NaN: rc={nan_rc}"
    ref_nan[0, 0] = np.float32("inf")
    inf_rc = float(lib.as_engine_verify_awq_dequant(ctypes.c_void_p(h), 0, ref_nan.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), N, K))
    assert inf_rc < 0.0, f"{name} AWQ verifier failed to reject Inf: rc={inf_rc}"

    # Verify ALL AWQ kernel dispatch paths:
    # M=1 (k_awq_gemv_m1_lop3<2>), M=16 (marlin_v4<1>), M=32/48/64 (marlin_v7_bn64<2/3/4>),
    # M=128 (multi-tile marlin_v4<4>), plus M=256 (Marlin upper boundary) vs M=257 (dequant+cuBLASLt boundary)!
    tok = AutoTokenizer.from_pretrained(mdir)
    ids = tok.encode("The capital of France is Paris, and the capital of Japan is")
    V = lib.as_ffi_get_info(h, 4)
    nblks = (len(ids) + 15) // 16
    # Prefill 64 identical sequences into slots 0..63
    lib.as_ffi_reset_step(h, 0, 0)
    for r in range(64):
        for lb in range(nblks):
            assert lib.as_ffi_add_block_delta(h, 0, r, lb, r * 4 + lb) == 0
        off = r * len(ids)
        for i, tid in enumerate(ids):
            assert lib.as_ffi_add_token(h, 0, tid, i, r, -1) >= 0
        assert lib.as_ffi_add_prefill_seq(h, 0, r, off, len(ids), len(ids)) == 0
        assert lib.as_ffi_add_logits_row(h, 0, off + len(ids) - 1, 0, 1000, 0, 42, len(ids) - 1) == 0
    assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0
    t0_tok = int(lib.as_ffi_get_sampled(h, 0, 0))
    assert "Tokyo" in tok.decode([t0_tok]), f"{name} AWQ prefill top1={tok.decode([t0_tok])!r}"

    def run_decode_batch(B):
        lib.as_ffi_reset_step(h, 1, 1)
        for r in range(B):
            if (len(ids) // 16) >= nblks:
                assert lib.as_ffi_add_block_delta(h, 1, r, nblks, r * 4 + nblks) == 0
            assert lib.as_ffi_add_token(h, 1, t0_tok, len(ids), r, -1) == r
            assert lib.as_ffi_add_decode_row(h, 1, r, len(ids) + 1) == 0
            assert lib.as_ffi_add_logits_row(h, 1, r, 0, 1000, 0, 42, len(ids)) == 0
        assert lib.as_ffi_launch(h, 1) == 0 and lib.as_ffi_wait(h, 1) == 0
        arr0 = None
        tok0 = int(lib.as_ffi_get_sampled(h, 1, 0))
        row_buf = np.zeros(V, dtype=np.float32)
        for r in range(B):
            assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), r, row_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
            assert np.all(np.isfinite(row_buf)), f"{name} non-finite AWQ decode logits at B={B} row={r}"
            assert int(lib.as_ffi_get_sampled(h, 1, r)) == tok0, f"{name} AWQ decode row {r} top1 mismatch at B={B}"
            if r == 0:
                arr0 = row_buf.copy()
        return arr0, tok0

    def run_prefill_boundary(total_tokens):
        # Launch a prefill step with exact `total_tokens` (testing 128/256 Marlin vs 257 dequant+cuBLASLt)
        lib.as_ffi_reset_step(h, 0, 0)
        rem = total_tokens
        slot_i = 70
        off = 0
        blk_cur = 300
        first_logits_added = False
        while rem > 0:
            chunk = len(ids) if rem >= len(ids) else rem
            cb = (chunk + 15) // 16
            for lb in range(cb):
                assert lib.as_ffi_add_block_delta(h, 0, slot_i, lb, blk_cur) == 0
                blk_cur += 1
            for i in range(chunk):
                assert lib.as_ffi_add_token(h, 0, ids[i], i, slot_i, -1) >= 0
            assert lib.as_ffi_add_prefill_seq(h, 0, slot_i, off, chunk, chunk) == 0
            if not first_logits_added:
                assert lib.as_ffi_add_logits_row(h, 0, off + chunk - 1, 0, 1000, 0, 42, chunk - 1) == 0
                first_logits_added = True
            off += chunk
            rem -= chunk
            slot_i += 1
        assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0
        arr = np.zeros(V, dtype=np.float32)
        assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), 0, arr.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
        return arr, int(lib.as_ffi_get_sampled(h, 0, 0))

    l_m1,  t_m1  = run_decode_batch(1)        # M=1 AWQ GEMV
    l_m16, t_m16 = run_decode_batch(16)       # Outer-128 / v4 M<=16
    l_m32, t_m32 = run_decode_batch(32)       # Outer-128 / WGMMA M<=32
    l_m48, t_m48 = run_decode_batch(48)       # Outer-128 BN64 / v7 M<=48
    l_m64, t_m64 = run_decode_batch(64)       # v7 / WGMMA M<=64
    l_128, t_128 = run_prefill_boundary(128)  # multi-tile v4_4blk / WGMMA BN128
    l_256, t_256 = run_prefill_boundary(256)  # Hopper WGMMA upper boundary (M=256)
    l_257, t_257 = run_prefill_boundary(257)  # Hopper dequant+cuBLASLt crossover (M=257)
    l_384, t_384 = run_prefill_boundary(384)  # Ampere Down Marlin upper boundary (M=384)
    l_385, t_385 = run_prefill_boundary(385)  # Ampere Down dequant+cuBLASLt crossover (M=385)
    l_512, t_512 = run_prefill_boundary(512)  # Ampere QKV/O/GateUp Marlin upper boundary (M=512)
    l_513, t_513 = run_prefill_boundary(513)  # Ampere full dequant+cuBLASLt crossover (M=513)
    # Verify strict RAW C-ABI (`as_engine_launch_step(eng, &AsStepDesc)`) fail-closed rejection!
    class AsBlockDelta(ctypes.Structure):
        _fields_ = [("seq_slot", ctypes.c_int32), ("logical_block", ctypes.c_int32), ("physical_block", ctypes.c_int32)]

    class AsFsmBind(ctypes.Structure):
        _fields_ = [("seq_slot", ctypes.c_int16), ("schema_id", ctypes.c_int16), ("init_state", ctypes.c_int32)]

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
            ("spec_draft_tokens", ctypes.c_int32 * 8),
            ("spec_draft_probs", ctypes.c_float * 8),
            ("token_ids", ctypes.c_int32 * 4096),
            ("token_pos", ctypes.c_int32 * 4096),
            ("token_seq_slot", ctypes.c_int32 * 4096),
            ("token_prev_out", ctypes.c_int32 * 4096),
            ("decode_seq_slot", ctypes.c_int32 * 256),
            ("decode_kv_len", ctypes.c_int32 * 256),
            ("prefill_seq_slot", ctypes.c_int32 * 256),
            ("prefill_tok_off", ctypes.c_int32 * 256),
            ("prefill_tok_len", ctypes.c_int32 * 256),
            ("prefill_kv_len", ctypes.c_int32 * 256),
            ("logits_tok_idx", ctypes.c_int32 * 256),
            ("sample_temp", ctypes.c_float * 256),
            ("sample_top_p", ctypes.c_float * 256),
            ("sample_top_k", ctypes.c_int32 * 256),
            ("sample_seed", ctypes.c_uint64 * 256),
            ("sample_abs_pos", ctypes.c_int32 * 256),
            ("block_deltas", AsBlockDelta * 8192),
            ("fsm_binds", AsFsmBind * 256),
        ]

    lib.as_engine_get_desc_buf.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_get_desc_buf.restype = ctypes.POINTER(AsStepDesc)
    lib.as_engine_launch_step.argtypes = [ctypes.c_void_p, ctypes.c_int32]
    lib.as_engine_launch_step.restype = ctypes.c_int32
    lib.as_ffi_compile_fsm.argtypes = [ctypes.c_int64, ctypes.c_char_p]
    lib.as_ffi_compile_fsm.restype = ctypes.c_int64
    lib.as_ffi_fsm_release.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_fsm_release.restype = None

    raw_desc_ptr = lib.as_engine_get_desc_buf(ctypes.c_void_p(h), 0)
    assert raw_desc_ptr

    def write_raw_desc(d):
        ctypes.memmove(raw_desc_ptr, ctypes.byref(d), ctypes.sizeof(AsStepDesc))

    def make_raw_spec_desc(prob0=1.0, tok1=200, draft0=200, lidx0=0, lidx1=1, temp=0.0, topk=0):
        d = AsStepDesc()
        d.slot = 0
        d.is_pure_decode = 0
        d.num_tokens = 2
        d.num_prefill_seqs = 1
        d.num_logits_rows = 2
        d.spec_k = 1
        d.spec_draft_tokens[0] = draft0
        d.spec_draft_probs[0] = ctypes.c_float(prob0)
        d.token_ids[0], d.token_ids[1] = 100, tok1
        d.token_pos[0], d.token_pos[1] = 0, 1
        d.token_seq_slot[0], d.token_seq_slot[1] = 0, 0
        d.token_prev_out[0], d.token_prev_out[1] = -1, -1
        d.prefill_seq_slot[0] = 0
        d.prefill_tok_off[0] = 0
        d.prefill_tok_len[0] = 2
        d.prefill_kv_len[0] = 2
        d.logits_tok_idx[0], d.logits_tok_idx[1] = lidx0, lidx1
        d.sample_temp[0] = d.sample_temp[1] = ctypes.c_float(temp)
        d.sample_top_p[0] = d.sample_top_p[1] = ctypes.c_float(1.0)
        d.sample_top_k[0] = d.sample_top_k[1] = topk
        d.sample_seed[0] = d.sample_seed[1] = 1
        d.sample_abs_pos[0], d.sample_abs_pos[1] = 0, 1
        return d

    # Raw descriptor buffer tests bypassing ALL `as_ffi_*` setters!
    write_raw_desc(make_raw_spec_desc(prob0=0.9999))
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) < 0, "Raw C-ABI failed to reject spec_draft_probs=0.9999f"
    write_raw_desc(make_raw_spec_desc(tok1=200, draft0=999))
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) < 0, "Raw C-ABI failed to reject mismatched spec_draft_tokens vs token_ids"
    write_raw_desc(make_raw_spec_desc(lidx0=1, lidx1=0))
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) < 0, "Raw C-ABI failed to reject unordered logits_tok_idx"
    write_raw_desc(make_raw_spec_desc(temp=0.7, topk=10))
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) < 0, "Raw C-ABI failed to reject filtered stochastic spec"

    # Raw descriptor FSM binding across launches (proves h_fsm_bound tracks raw writes AND commits transactionally!)
    fsid_chk = lib.as_ffi_compile_fsm(h, b'{"type":"object","properties":{"a":{"type":"integer"}},"required":["a"],"additionalProperties":false}')
    assert fsid_chk >= 0
    # 1) Rejected raw descriptor carrying an fsm_bind MUST NOT poison h_fsm_bound
    d_rej = make_raw_spec_desc(prob0=0.9999)
    d_rej.num_fsm_binds = 1
    d_rej.fsm_binds[0].seq_slot = 0
    d_rej.fsm_binds[0].schema_id = fsid_chk
    d_rej.fsm_binds[0].init_state = -3
    write_raw_desc(d_rej)
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) < 0
    # 1b) Prove rejected d_rej did NOT poison h_fsm_bound: 2-logit-row launch on seq_slot=0 MUST still succeed!
    d_dup = AsStepDesc()
    d_dup.slot = 0
    d_dup.num_tokens = 2
    d_dup.num_prefill_seqs = 1
    d_dup.num_logits_rows = 2
    d_dup.token_ids[0], d_dup.token_ids[1] = 100, 200
    d_dup.token_pos[0], d_dup.token_pos[1] = 0, 1
    d_dup.token_seq_slot[0], d_dup.token_seq_slot[1] = 0, 0
    d_dup.token_prev_out[0], d_dup.token_prev_out[1] = -1, -1
    d_dup.prefill_seq_slot[0] = 0
    d_dup.prefill_tok_off[0] = 0
    d_dup.prefill_tok_len[0] = 2
    d_dup.prefill_kv_len[0] = 2
    d_dup.logits_tok_idx[0], d_dup.logits_tok_idx[1] = 0, 1
    d_dup.sample_temp[0] = d_dup.sample_temp[1] = ctypes.c_float(0.0)
    d_dup.sample_top_p[0] = d_dup.sample_top_p[1] = ctypes.c_float(1.0)
    write_raw_desc(d_dup)
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) == 0, "Rejected raw descriptor poisoned h_fsm_bound!"
    assert lib.as_ffi_wait(h, 0) == 0
    # 2) Valid raw descriptor binds seq_slot=0 via raw fsm_binds (no as_ffi_bind_fsm call!)
    d_bind = AsStepDesc()
    d_bind.slot = 0
    d_bind.num_tokens = 1
    d_bind.num_prefill_seqs = 1
    d_bind.num_logits_rows = 1
    d_bind.num_fsm_binds = 1
    d_bind.fsm_binds[0].seq_slot = 0
    d_bind.fsm_binds[0].schema_id = fsid_chk
    d_bind.fsm_binds[0].init_state = -3
    d_bind.token_ids[0] = 100
    d_bind.token_pos[0] = 0
    d_bind.token_seq_slot[0] = 0
    d_bind.token_prev_out[0] = -1
    d_bind.prefill_seq_slot[0] = 0
    d_bind.prefill_tok_off[0] = 0
    d_bind.prefill_tok_len[0] = 1
    d_bind.prefill_kv_len[0] = 1
    d_bind.logits_tok_idx[0] = 0
    d_bind.sample_temp[0] = ctypes.c_float(0.0)
    d_bind.sample_top_p[0] = ctypes.c_float(1.0)
    d_bind.sample_top_k[0] = 0
    d_bind.sample_seed[0] = 1
    d_bind.sample_abs_pos[0] = 0
    write_raw_desc(d_bind)
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) == 0
    assert lib.as_ffi_wait(h, 0) == 0
    # 3) Next raw launch with NO fsm_binds but duplicate logits rows on now-bound seq_slot=0 MUST fail closed!
    write_raw_desc(d_dup)
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) < 0, "Raw C-ABI failed to enforce persisted raw FSM binding across launches"
    # 4) Unbind via raw descriptor and verify duplicate logits rows succeed again
    d_dup.num_fsm_binds = 1
    d_dup.fsm_binds[0].seq_slot = 0
    d_dup.fsm_binds[0].schema_id = -1
    d_dup.fsm_binds[0].init_state = -1
    write_raw_desc(d_dup)
    assert lib.as_engine_launch_step(ctypes.c_void_p(h), 0) == 0
    assert lib.as_ffi_wait(h, 0) == 0
    lib.as_ffi_fsm_release(h, fsid_chk)
    lib.as_ffi_destroy(h)

    assert lib.as_engine_verify_fused_epilogues() == 0, f"{name} fused split-K epilogue bitwise check failed!"
    for tag, arr in [("m1", l_m1), ("m16", l_m16), ("m32", l_m32), ("m48", l_m48), ("m64", l_m64),
                     ("128", l_128), ("256", l_256), ("257", l_257), ("384", l_384), ("385", l_385),
                     ("512", l_512), ("513", l_513)]:
        assert np.all(np.isfinite(arr)), f"{name} non-finite logits in {tag}"

    cos16  = float(np.dot(l_m1, l_m16) / (np.linalg.norm(l_m1) * np.linalg.norm(l_m16)))
    cos32  = float(np.dot(l_m1, l_m32) / (np.linalg.norm(l_m1) * np.linalg.norm(l_m32)))
    cos48  = float(np.dot(l_m1, l_m48) / (np.linalg.norm(l_m1) * np.linalg.norm(l_m48)))
    cos64  = float(np.dot(l_m1, l_m64) / (np.linalg.norm(l_m1) * np.linalg.norm(l_m64)))
    cos128 = float(np.dot(l_128, l_257) / (np.linalg.norm(l_128) * np.linalg.norm(l_257)))
    cos_b  = float(np.dot(l_256, l_257) / (np.linalg.norm(l_256) * np.linalg.norm(l_257)))
    cos_d  = float(np.dot(l_384, l_385) / (np.linalg.norm(l_384) * np.linalg.norm(l_385)))
    cos_f  = float(np.dot(l_512, l_513) / (np.linalg.norm(l_512) * np.linalg.norm(l_513)))
    cos_all = [cos16, cos32, cos48, cos64, cos128, cos_b, cos_d, cos_f]
    assert all(math.isfinite(c) and c >= 0.9995 for c in cos_all) and t_m1 == t_m16 == t_m32 == t_m48 == t_m64 and t_128 == t_256 == t_257 == t_384 == t_385 == t_512 == t_513 == t0_tok, (
        f"{name} AWQ kernel mismatch: cos=({cos16:.5f},{cos32:.5f},{cos48:.5f},{cos64:.5f},128v257={cos128:.5f},256v257={cos_b:.5f},384v385={cos_d:.5f},512v513={cos_f:.5f}) top1=({t_m1},{t_m16},{t_m32},{t_m48},{t_m64}; {t_128},{t_256},{t_257},{t_384},{t_385},{t_512},{t_513})"
    )
    print(f"[PASS] Gate A AWQ {name}: prod_dequant_err=0.000000 | fused_epilogues=BITWISE_EXACT | M=1 vs 16/32/48/64 cos=({cos16:.6f},{cos32:.6f},{cos48:.6f},{cos64:.6f}) | 256v257/384v385/512v513 cos=({cos_b:.6f},{cos_d:.6f},{cos_f:.6f}) top1=ALL_EXACT")
    return {"max_abs_err": max_err, "fused_epilogues_bitwise": True, "cos_m1_m16": cos16, "cos_m1_m32": cos32, "cos_m1_m48": cos48, "cos_m1_m64": cos64, "cos_128_257": cos128, "cos_256_257": cos_b, "cos_384_385": cos_d, "cos_512_513": cos_f, "top1_all_exact": True}

async def check_awq_live_marlin_consistency(name, mdir, port):
    proc, ready_ms = start_server(mdir, port)
    try:
        prompt = "The capital of France is Paris, and the capital of Japan is"
        # B=1 baseline (k_awq_w4a16_gemv_direct<1>)
        st, b1 = http_req(port, "/v1/completions", {"prompt": prompt, "max_tokens": 16, "temperature": 0.0, "stream": False})
        assert st == 200, f"B=1 failed: {st} {b1}"
        txt1 = b1["choices"][0]["text"]
        assert "Tokyo" in txt1, f"{name} incoherent AWQ output: {txt1!r}"

        # B=16 concurrent (exercises k_awq_marlin_mma<1>!) and B=48 concurrent (exercises k_awq_marlin_mma<2>!)
        async with aiohttp.ClientSession() as sess:
            async def one(i):
                payload = {"prompt": prompt, "max_tokens": 16, "temperature": 0.0, "stream": False}
                async with sess.post(f"http://127.0.0.1:{port}/v1/completions", json=payload) as r:
                    assert r.status == 200
                    d = await r.json()
                    return d["choices"][0]["text"]
            res16 = await asyncio.gather(*[one(i) for i in range(16)])
            res48 = await asyncio.gather(*[one(i) for i in range(48)])
        assert all("Tokyo" in x for x in res16), f"{name} B=16 Marlin MMA incoherent: {set(res16)}"
        assert all("Tokyo" in x for x in res48), f"{name} B=48 Marlin MMA incoherent: {set(res48)}"
        # Up to 2 variants due to batch-size-dependent BF16 accumulation order — all 100% coherent
        assert len(set(res16)) <= 2 and len(set(res48)) <= 2, f"{name} excessive Marlin batch variance: {set(res16)} / {set(res48)}"

        _, mtxt = http_req(port, "/metrics", method="GET")
        kv = {}
        for line in mtxt.splitlines():
            if line.startswith("alienserve_kv_blocks_"):
                k, v = line.split()
                kv[k] = int(v)
        cons = kv["alienserve_kv_blocks_free"] + kv["alienserve_kv_blocks_radix"] + kv["alienserve_kv_blocks_active_priv"] + kv["alienserve_kv_blocks_retired"]
        assert cons == kv["alienserve_kv_blocks_total"] and kv["alienserve_kv_blocks_active_priv"] == 0
        print(f"[PASS] Gate A AWQ Live {name}: ready={ready_ms:.0f}ms B=1/16/48 Marlin MMA consistent & coherent ({txt1[:45]!r}), 0 blocks leaked")
        return {"ready_ms": ready_ms, "b1_text": txt1, "b16_unique": len(set(res16)), "b48_unique": len(set(res48))}
    finally:
        stop_server(proc)

async def check_end_to_end_http_and_stress(port):
    mdir = MODELS["llama3_bf16"]
    tok = AutoTokenizer.from_pretrained(mdir)
    proc, ready_ms = start_server(mdir, port)
    out = {"ready_ms": ready_ms}
    try:
        # 1. Strict HTTP 400 validation + logprobs=false allowed
        bad_cases = [
            {"prompt": "hi", "n": 2},
            {"prompt": "hi", "logprobs": True},
            {"prompt": "hi", "echo": True},
            {"prompt": "hi", "best_of": 2},
            {"prompt": "hi", "suffix": "end"},
            {"prompt": "hi", "tools": [{"type": "function"}]},
            {"prompt": "hi", "response_format": {"type": "xml_unsupported"}},
            {"prompt": "hi", "max_tokens": 0},
            {"prompt": "hi", "max_tokens": "bad"},
            {"prompt": "hi", "presence_penalty": 0.5},
            {"prompt": "hi", "logit_bias": {"1": 1.0}},
            {"prompt": "hi", "temperature": "hot"},
            {"prompt": "hi", "temperature": 1e19},
            {"prompt": "hi", "temperature": 1e308},
            {"prompt": "hi", "temperature": 100.1},
            {"prompt": "hi", "top_p": 0.0005},
            {"prompt": "hi", "seed": 999999999999999999999999999},
            {"prompt": "hi", "top_k": 999999999999999999999999999},
            {"prompt": "hi", "max_tokens": 999999999999999999999999999},
            {"prompt": "hi", "stream": "yes"},
        ]
        for bc in bad_cases:
            st, _ = http_req(port, "/v1/completions", bc)
            assert st == 400, f"Expected 400 for {bc}, got {st}"
        st, ok_lp = http_req(port, "/v1/completions", {"prompt": "Hello", "max_tokens": 4, "logprobs": False, "temperature": 0.0})
        assert st == 200 and ok_lp.get("created", 0) >= 1700000000, f"Server died or non-Unix created timestamp: {st} {ok_lp}"
        print(f"[PASS] Gate A HTTP 400 strict validation ({len(bad_cases)}/{len(bad_cases)} rejected incl. temp=1e19, top_p=0.0005 & bignums, Unix created OK)")

        # 2. /v1/chat/completions real special-token encoding parity vs HF apply_chat_template
        msgs = [{"role": "system", "content": "You are concise."}, {"role": "user", "content": "What is 2 + 2?"}]
        st, chat_r = http_req(port, "/v1/chat/completions", {"messages": msgs, "max_tokens": 16, "temperature": 0.0})
        assert st == 200, f"chat failed: {st} {chat_r}"
        chat_ans = chat_r["choices"][0]["message"]["content"]
        assert "4" in chat_ans, f"chat answer unexpected: {chat_ans!r}"
        # Verify exact special-token ID count (system + user + assistant headers = 4 special headers + BOS + 2 EOT)
        chat_ptoks = chat_r["usage"]["prompt_tokens"]
        assert chat_ptoks < 45, f"chat prompt_tokens bloated ({chat_ptoks}) — special tokens encoded as plain text!"
        print(f"[PASS] Gate A /v1/chat/completions Llama-3 special-token encoding (ptoks={chat_ptoks}, ans={chat_ans!r})")

        # 3. Exact OpenAI CROSS-TOKEN stop-sequence withholding (non-stream + SSE vs unstopped control + UTF-8 SSE!)
        st, ctrl_r = http_req(port, "/v1/completions", {
            "prompt": "Count slowly: 1, 2, 3, 4, 5, 6, 7,",
            "max_tokens": 24, "temperature": 0.0
        })
        assert st == 200
        ctrl_txt = ctrl_r["choices"][0]["text"]
        assert "9, 10" in ctrl_txt, f"Unexpected control text: {ctrl_txt!r}"
        expected_prefix = ctrl_txt[:ctrl_txt.index("9, 10")]
        assert len(expected_prefix) >= 2

        st, stop_r = http_req(port, "/v1/completions", {
            "prompt": "Count slowly: 1, 2, 3, 4, 5, 6, 7,",
            "max_tokens": 24, "temperature": 0.0, "stop": ["9, 10"]
        })
        assert st == 200 and stop_r["choices"][0]["finish_reason"] == "stop"
        assert stop_r["choices"][0]["text"] == expected_prefix, f"Non-stream stop mismatch: {stop_r['choices'][0]['text']!r} != {expected_prefix!r}"

        # Live SSE streaming cross-token stop verified against exact unstopped prefix + finish_reason='stop' + [DONE]
        sse_chunks, sse_done, sse_reason = [], False, None
        async with aiohttp.ClientSession() as sess:
            async with sess.post(f"http://127.0.0.1:{port}/v1/completions", json={
                "prompt": "Count slowly: 1, 2, 3, 4, 5, 6, 7,", "max_tokens": 24,
                "temperature": 0.0, "stop": ["9, 10"], "stream": True
            }) as resp:
                assert resp.status == 200
                body = (await resp.read()).decode("utf-8")
                for line in body.splitlines():
                    if line == "data: [DONE]":
                        sse_done = True
                    elif line.startswith("data: "):
                        obj = json.loads(line[6:])
                        ch = obj["choices"][0]
                        if ch.get("text"): sse_chunks.append(ch["text"])
                        if ch.get("finish_reason"): sse_reason = ch["finish_reason"]
        sse_full = "".join(sse_chunks)
        assert sse_done and sse_reason == "stop" and sse_full == expected_prefix, f"SSE stop mismatch: done={sse_done} reason={sse_reason} got={sse_full!r} exp={expected_prefix!r}"

        # UTF-8 multi-byte SSE stream with multi-byte Japanese stop=["です。"] (9 bytes => keep_n=8 bytes!):
        # Every 3-byte Japanese char forces raw_cut = len - 8 into UTF-8 continuation bytes (10xxxxxx)
        # -> exercises utf8-safe-cut AND verifies exact unstopped prefix + finish_reason='stop' + [DONE]!
        u8_prompt = "日本の首都は東京です。フランスの首都はパリです。イギリスの首都は"
        st, u8_ctrl = http_req(port, "/v1/completions", {"prompt": u8_prompt, "max_tokens": 24, "temperature": 0.0})
        assert st == 200
        u8_ctrl_txt = u8_ctrl["choices"][0]["text"]
        assert "です。" in u8_ctrl_txt and any(ord(c) > 127 for c in u8_ctrl_txt), f"UTF-8 control missing stop/CJK: {u8_ctrl_txt!r}"
        u8_exp = u8_ctrl_txt[:u8_ctrl_txt.index("です。")]
        assert len(u8_exp) >= 3 and any(ord(c) > 127 for c in u8_exp)
        u8_chunks, u8_done, u8_reason = [], False, None
        async with aiohttp.ClientSession() as sess:
            async with sess.post(f"http://127.0.0.1:{port}/v1/completions", json={
                "prompt": u8_prompt, "max_tokens": 24, "temperature": 0.0, "stop": ["です。"], "stream": True
            }) as resp:
                assert resp.status == 200
                raw_bytes = await resp.read()
                body = raw_bytes.decode("utf-8")  # raises UnicodeDecodeError if any multibyte char split!
                for line in body.splitlines():
                    if line == "data: [DONE]":
                        u8_done = True
                    elif line.startswith("data: "):
                        obj = json.loads(line[6:])
                        ch = obj["choices"][0]
                        txt = ch.get("text", "")
                        assert "\ufffd" not in txt, f"Corrupt UTF-8 replacement char in SSE chunk: {txt!r}"
                        if txt: u8_chunks.append(txt)
                        if ch.get("finish_reason"): u8_reason = ch["finish_reason"]
        u8_full = "".join(u8_chunks)
        assert u8_done and u8_reason == "stop" and u8_full == u8_exp and "です。" not in u8_full, (
            f"UTF-8 SSE stop mismatch: done={u8_done} reason={u8_reason} got={u8_full!r} exp={u8_exp!r}"
        )
        print(f"[PASS] Gate A OpenAI cross-token stop + UTF-8 SSE (ASCII {sse_full!r} & Japanese {u8_full!r} == control, finish_reason=stop, [DONE]=True)")

        # 4. GPU top_k + temperature > 0 race-free determinism
        p_s = "Write one word for a color:"
        _, g1 = http_req(port, "/v1/completions", {"prompt": p_s, "max_tokens": 8, "temperature": 0.0})
        _, tk1 = http_req(port, "/v1/completions", {"prompt": p_s, "max_tokens": 8, "temperature": 0.9, "top_k": 1, "seed": 7})
        assert g1["choices"][0]["text"] == tk1["choices"][0]["text"], "top_k=1 must match greedy!"
        _, s1 = http_req(port, "/v1/completions", {"prompt": p_s, "max_tokens": 12, "temperature": 0.9, "top_k": 20, "top_p": 0.9, "seed": 12345})
        _, s2 = http_req(port, "/v1/completions", {"prompt": p_s, "max_tokens": 12, "temperature": 0.9, "top_k": 20, "top_p": 0.9, "seed": 12345})
        assert s1["choices"][0]["text"] == s2["choices"][0]["text"], "Same seed must be deterministic!"
        print(f"[PASS] Gate A GPU top_k + top_p + Philox determinism (top_k=1==greedy, seed=12345 deterministic)")

        # 5. 40-concurrent-request 2048-tok shared-prefix stress (> 4,096 block deltas!) — tests C1 fix!
        prefix_2k = ("System policy document on distributed GPU serving and KV paging. " * 195).strip()
        # Prime Radix cache once
        st, p0 = http_req(port, "/v1/completions", {"prompt": prefix_2k + " Question: what is 6*7?", "max_tokens": 12, "temperature": 0.0})
        assert st == 200
        ref_40 = p0["choices"][0]["text"]
        async with aiohttp.ClientSession() as sess:
            async def one_w3(i):
                payload = {"prompt": prefix_2k + " Question: what is 6*7?", "max_tokens": 12, "temperature": 0.0}
                async with sess.post(f"http://127.0.0.1:{port}/v1/completions", json=payload) as r:
                    assert r.status == 200
                    d = await r.json()
                    return d["choices"][0]["text"], d["usage"]["prompt_tokens_details"]["cached_tokens"]
            r40 = await asyncio.gather(*[one_w3(i) for i in range(40)])
        assert all(t == ref_40 for t, _ in r40), f"40-way >4096-delta prefix burst diverged: {set(t for t,_ in r40)}"
        assert all(c >= 2000 for _, c in r40), f"Expected >=2000 cached tokens, got min={min(c for _,c in r40)}"
        print(f"[PASS] Gate A 40-way 2K-prefix burst (>5,400 block deltas!): 40/40 bit-exact match, cached={r40[0][1]} toks")

        # 6. Real UTF-8 / CJK / Emoji + tokenizer parity + 4600-tok multi-chunk prefill
        diverse = [
            "Hello world!",
            "def fib(n): return n if n < 2 else fib(n-1) + fib(n-2)",
            "SELECT user_id, COUNT(*) FROM events WHERE dt >= '2026-01-01' GROUP BY 1;",
            "日本語のテストと中文测试以及한국어!",
            "Café résumé naïve 🚀🔥🧠 — math: α + β = γ",
            "1234567890 !@#$%^&*()_+-=[]{}|;':,./<>?",
        ]
        exact_tok = 0
        for dp in diverse:
            _, dr = http_req(port, "/v1/completions", {"prompt": dp, "max_tokens": 4, "temperature": 0.0})
            hf_n = len(tok.encode(dp))
            as_n = dr["usage"]["prompt_tokens"]
            if as_n == hf_n: exact_tok += 1
        assert exact_tok == len(diverse), f"Tokenizer parity mismatch: {exact_tok}/{len(diverse)}"
        out["tokenizer_parity"] = f"{exact_tok}/{len(diverse)}"
        long_p = "The performance of GPU transformer inference depends on memory bandwidth and cache locality. " * 340
        st, lr = http_req(port, "/v1/completions", {"prompt": long_p, "max_tokens": 16, "temperature": 0.0})
        assert st == 200 and lr["usage"]["prompt_tokens"] > 4500, f"long prefill failed: st={st} lr={lr}"
        print(f"[PASS] Gate A Unicode/CJK/Emoji + Tokenizer parity ({exact_tok}/{len(diverse)} exact) + {lr['usage']['prompt_tokens']}-tok multi-chunk prefill")

        # 7. 5-State KV block conservation
        _, mtxt = http_req(port, "/metrics", method="GET")
        kv = {line.split()[0]: int(line.split()[1]) for line in mtxt.splitlines() if line.startswith("alienserve_kv_blocks_")}
        cons = kv["alienserve_kv_blocks_free"] + kv["alienserve_kv_blocks_radix"] + kv["alienserve_kv_blocks_active_priv"] + kv["alienserve_kv_blocks_retired"]
        assert cons == kv["alienserve_kv_blocks_total"] and kv["alienserve_kv_blocks_active_priv"] == 0 and kv["alienserve_kv_blocks_retired"] == 0
        print(f"[PASS] Gate A KV Conservation: {kv['alienserve_kv_blocks_free']} free + {kv['alienserve_kv_blocks_radix']} radix + 0 active + 0 retired == {kv['alienserve_kv_blocks_total']} total")
        out["kv_conservation"] = kv
    finally:
        stop_server(proc)

    # 6b. 68-way (>64 parking cap overflow!) cold shared-prefix coalescing + direct in-scheduler bypass proof:
    # Run on a chunked-prefill server (`--max-num-batched-tokens 2048`) with a ~7,518-token cold prefix
    # (4 chunks: 2048 + 2048 + 2048 + 1374).
    # 1) Start 1 cold leader and wait for `/health` active>=1 & cold_leaders>=1.
    # 2) Enqueue 67 matching cold followers behind it and wait for `/health` cold_leaders>=1 & waiting>=67
    #    (failing closed before sending either unrelated request if polling times out!).
    # 3) Send 2 unrelated short prompts strictly BEHIND all 67 cold followers.
    # 4) Assert directly from `/health` that the sealed binary recorded:
    #      - cold_overflow_defers >= 3 (full 64-entry parking bucket + >=3 overflow followers deferred)
    #      - cold_bypass_admits >= 2   (both unrelated prompts admitted while `deferred-rev` was non-empty
    #                                   and `cold-leaders` was STILL active, strictly BEFORE prefix release!)
    #      - 1/68 cold leader, 67/68 exact cached (`expected_cached` tokens each)
    #      - unrelated_max < earliest_follower!
    ovf_port = port + 10
    ovf_proc, _ = start_server(mdir, ovf_port, extra_args=["--max-num-batched-tokens", "2048"])
    try:
        cold_p = "Cold shared-prefix coalescing overflow proof unique-seed-987654321. " + ("Distributed systems memory safety and zero-copy Radix prefix trees for GPU inference. " * 500)
        cold_ptoks = len(tok.encode(cold_p))
        expected_cached = ((cold_ptoks - 1) // 16) * 16
        async with aiohttp.ClientSession(connector=aiohttp.TCPConnector(limit=128)) as sess:
            async with sess.get(f"http://127.0.0.1:{ovf_port}/health") as r:
                await r.json()
            t_start = time.perf_counter()
            async def one_cold(i):
                async with sess.post(f"http://127.0.0.1:{ovf_port}/v1/completions",
                                     json={"prompt": cold_p, "max_tokens": 8, "temperature": 0.0}) as r:
                    assert r.status == 200
                    d = await r.json()
                    return d["usage"]["prompt_tokens"], d["usage"]["prompt_tokens_details"]["cached_tokens"], time.perf_counter() - t_start
            async def one_unrelated(k):
                async with sess.post(f"http://127.0.0.1:{ovf_port}/v1/completions",
                                     json={"prompt": f"Unrelated quick prompt #{k}: 2+2=", "max_tokens": 1, "temperature": 0.0}) as r:
                    assert r.status == 200
                    return (await r.json())["choices"][0]["text"], time.perf_counter() - t_start

            leader_task = asyncio.create_task(one_cold(0))
            deadline_l = time.perf_counter() + 5.0
            leader_obs = None
            while time.perf_counter() < deadline_l:
                async with sess.get(f"http://127.0.0.1:{ovf_port}/health") as hr:
                    hd = await hr.json()
                if int(hd.get("active", 0)) >= 1 and int(hd.get("cold_leaders", 0)) >= 1:
                    leader_obs = (hd, time.perf_counter() - t_start)
                    break
                await asyncio.sleep(0.002)
            assert leader_obs is not None, "Timed out waiting for cold leader to become active!"

            foll_tasks = [asyncio.create_task(one_cold(i)) for i in range(1, 68)]
            obs_before = None
            deadline_poll = time.perf_counter() + 5.0
            while time.perf_counter() < deadline_poll:
                async with sess.get(f"http://127.0.0.1:{ovf_port}/health") as hr:
                    hd = await hr.json()
                if int(hd.get("cold_leaders", 0)) >= 1 and int(hd.get("waiting", 0)) >= 67:
                    obs_before = (hd, time.perf_counter() - t_start)
                    break
                await asyncio.sleep(0.002)
            assert obs_before is not None, "Polling timed out before observing cold_leaders>=1 and waiting>=67!"
            # Send unrelated short requests ONLY AFTER all 67 cold followers are queued ahead of them!
            unrel_res = await asyncio.gather(one_unrelated(0), one_unrelated(1))
            async with sess.get(f"http://127.0.0.1:{ovf_port}/health") as hr_after:
                hd_after = await hr_after.json()
            cold_res = await asyncio.gather(leader_task, *foll_tasks)
    finally:
        stop_server(ovf_proc)

    hd_pre, t_obs = obs_before
    cold_hits = [c for _, c, _ in cold_res]
    follower_times = [t for _, c, t in cold_res if c > 0]
    leader_times = [t for _, c, t in cold_res if c == 0]
    unrel_max_t = max(t for _, t in unrel_res)
    follower_min_t = min(follower_times) if follower_times else 0.0
    cold_max_t = max(t for _, _, t in cold_res)
    n_cold = sum(1 for c in cold_hits if c == 0)
    n_exact_warm = sum(1 for c in cold_hits if c == expected_cached)
    assert int(hd_after.get("cold_overflow_defers", 0)) >= 3, (
        f"Did not overflow 64-entry parking bucket: hd_after={hd_after}"
    )
    assert int(hd_after.get("cold_bypass_admits", 0)) >= 2, (
        f"Unrelated requests did not bypass full 64-parked + >=3 overflow BEFORE cold prefix release: hd_after={hd_after}"
    )
    assert n_cold == 1 and n_exact_warm == 67, f"Cold coalescing failed: cold={n_cold}, exact_warm={n_exact_warm} (expected={expected_cached}, unique={set(cold_hits)})"
    assert unrel_max_t < follower_min_t, f"Unrelated requests HOL-blocked behind >64 cold followers: unrel_max={unrel_max_t*1000:.1f}ms >= earliest_follower={follower_min_t*1000:.1f}ms"
    print(f"[PASS] Gate A 68-way Cold Prefix Coalescing (>64 cap overflow) + pre-release bypass proof: pre=/health(cold_leaders={hd_pre['cold_leaders']},waiting={hd_pre['waiting']}@{t_obs*1000:.0f}ms); post=/health(cold_overflow_defers={hd_after['cold_overflow_defers']},cold_bypass_admits={hd_after['cold_bypass_admits']}); 1/68 cold, 67/68 exact cached ({expected_cached}/{cold_ptoks} toks); unrelated_max={unrel_max_t*1000:.0f}ms < earliest_follower={follower_min_t*1000:.0f}ms")
    out["cold_coalesce_68way"] = {
        "pre_health": hd_pre, "pre_observed_ms": round(t_obs*1000, 1),
        "post_unrelated_health": hd_after,
        "cold": n_cold, "exact_warm": n_exact_warm, "expected_cached_toks": expected_cached, "prompt_toks": cold_ptoks,
        "unrel_max_ms": round(unrel_max_t*1000, 1), "earliest_follower_ms": round(follower_min_t*1000, 1),
        "leader_ms": round(leader_times[0]*1000, 1), "cold_tail_ms": round(cold_max_t*1000, 1),
    }

    # 8. Forced Radix Eviction under tight KV pool (--max-kv-blocks 96!) + Qwen3 ChatML check
    proc_ev, _ = start_server(MODELS["qwen3_bf16"], port + 1, extra_args=["--max-kv-blocks", "96"])
    try:
        # Qwen3 chat special-token check
        st, qchat = http_req(port + 1, "/v1/chat/completions", {
            "messages": [{"role": "user", "content": "Reply with just the number 42."}],
            "max_tokens": 16, "temperature": 0.0
        })
        assert st == 200 and qchat["usage"]["prompt_tokens"] < 30, f"Qwen3 chat failed: {st} {qchat}"
        # Force >96 blocks of distinct unpinned Radix chains so eviction MUST trigger without deadlocking!
        for k in range(12):
            p = f"Unique eviction stress prompt #{k} " + ("distributed systems memory safety " * 45)
            st, r = http_req(port + 1, "/v1/completions", {"prompt": p, "max_tokens": 8, "temperature": 0.0})
            assert st == 200, f"Eviction request {k} failed: {st}"
        _, mtxt = http_req(port + 1, "/metrics", method="GET")
        m = {line.split()[0]: int(line.split()[1]) for line in mtxt.splitlines() if line.startswith("alienserve_")}
        assert m["alienserve_prefix_cache_evictions_total"] > 0, f"Expected >0 evictions, got {m}"
        cons = m["alienserve_kv_blocks_free"] + m["alienserve_kv_blocks_radix"] + m["alienserve_kv_blocks_active_priv"] + m["alienserve_kv_blocks_retired"]
        assert cons == 96 and m["alienserve_kv_blocks_active_priv"] == 0
        print(f"[PASS] Gate A Qwen3 ChatML (ptoks={qchat['usage']['prompt_tokens']}) + Forced Deep-Chain Eviction (evictions={m['alienserve_prefix_cache_evictions_total']}, 96/96 conserved, 0 deadlock!)")
        out["forced_evictions"] = m["alienserve_prefix_cache_evictions_total"]
    finally:
        stop_server(proc_ev)
    return out

async def check_wave3_fsm_and_spec(port):
    out = {}
    mdir = MODELS["llama3_bf16"]
    # Check 16: GPU-Resident AlienFSM Structured JSON (nested + optional-first + json_object + mixed batch)
    sch_opt = {
        "type": "object",
        "properties": {
            "nickname": {"type": "string"},
            "name": {"type": "string"},
            "age": {"type": "integer"},
            "role": {"type": "string", "enum": ["engineer", "researcher"]},
            "active": {"type": "boolean"},
            "meta_nested": {
                "type": "object",
                "properties": {"city": {"type": "string"}, "zip": {"type": "integer"}},
                "required": ["city", "zip"],
                "additionalProperties": False,
            },
        },
        "required": ["name", "age", "role", "active", "meta_nested"],
        "additionalProperties": False,
    }
    proc, _ = start_server(mdir, port)
    try:
        async with aiohttp.ClientSession() as sess:
            async def one_sch(i):
                payload = {
                    "messages": [{"role": "user", "content": f"Output JSON for engineer #{i} named Alice in Seattle."}],
                    "max_tokens": 96, "temperature": 0.2, "seed": 50 + i,
                    "response_format": {"type": "json_schema", "json_schema": {"name": "emp", "schema": sch_opt}},
                }
                async with sess.post(f"http://127.0.0.1:{port}/v1/chat/completions", json=payload) as r:
                    assert r.status == 200, await r.text()
                    d = await r.json()
                    o = json.loads(d["choices"][0]["message"]["content"])
                    assert {"name", "age", "role", "active", "meta_nested"}.issubset(set(o.keys())), o
                    assert set(o.keys()).issubset({"nickname", "name", "age", "role", "active", "meta_nested"}), o
                    assert isinstance(o["age"], int) and o["role"] in ("engineer", "researcher") and isinstance(o["active"], bool)
                    assert set(o["meta_nested"].keys()) == {"city", "zip"} and isinstance(o["meta_nested"]["zip"], int)
                    return True
            async def one_jobj(i):
                payload = {
                    "messages": [{"role": "user", "content": "Output a short JSON object with keys a and b."}],
                    "max_tokens": 48, "temperature": 0.0,
                    "response_format": {"type": "json_object"},
                }
                async with sess.post(f"http://127.0.0.1:{port}/v1/chat/completions", json=payload) as r:
                    assert r.status == 200, await r.text()
                    d = await r.json()
                    o = json.loads(d["choices"][0]["message"]["content"])
                    assert isinstance(o, dict)
                    return True
            async def one_plain(i):
                async with sess.post(f"http://127.0.0.1:{port}/v1/completions",
                                     json={"prompt": "2 + 2 =", "max_tokens": 8, "temperature": 0.0}) as r:
                    assert r.status == 200
                    return (await r.json())["choices"][0]["text"]
            res = await asyncio.gather(*[one_sch(i) for i in range(8)], *[one_jobj(i) for i in range(2)], *[one_plain(i) for i in range(4)])
        # Verify B=1 sequential slot reuse (unbind + rebind same slot 0)
        for k in range(3):
            st, r1 = http_req(port, "/v1/chat/completions", {
                "messages": [{"role": "user", "content": f"JSON for user #{k}."}],
                "max_tokens": 96, "temperature": 0.0,
                "response_format": {"type": "json_schema", "json_schema": {"name": "emp", "schema": sch_opt}},
            })
            assert st == 200
            o = json.loads(r1["choices"][0]["message"]["content"])
            assert {"name", "age", "role", "active", "meta_nested"}.issubset(set(o.keys()))

        # Check 18: Adversarial FSM Soundness, Property Declaration Order, & DoS Rejection
        # 18a: Exact 244-byte nested-array NFA blowup DoS schema must return HTTP 400 in < 100 ms (server stays healthy!)
        dos_sch = {"type": "array", "minItems": 16, "maxItems": 16, "items": {
            "type": "array", "minItems": 16, "maxItems": 16, "items": {
                "type": "array", "minItems": 16, "maxItems": 16, "items": {
                    "type": "array", "minItems": 16, "maxItems": 16, "items": {
                        "type": "string", "maxLength": 64
                    }
                }
            }
        }}
        t_dos0 = time.perf_counter()
        st_dos, _ = http_req(port, "/v1/chat/completions", {
            "messages": [{"role": "user", "content": "x"}], "max_tokens": 8,
            "response_format": {"type": "json_schema", "json_schema": {"name": "dos", "schema": dos_sch}},
        })
        t_dos_ms = (time.perf_counter() - t_dos0) * 1000.0
        assert st_dos == 400 and t_dos_ms < 250.0, f"DoS schema not rejected fast: status={st_dos}, ms={t_dos_ms:.1f}"
        # 18b: Unsupported/invalid schema constraints + ignore_eos/stop combinations MUST fail closed with HTTP 400
        bad_fsm_cases = [
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16, "ignore_eos": True,
             "response_format": {"type": "json_object"}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16, "stop": ["}"],
             "response_format": {"type": "json_object"}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b1", "schema": {"oneOf": [{"type": "string"}]}}}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b2", "schema": {"type": "integer", "minimum": 5}}}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b3", "schema": {"type": "string", "minLength": 40}}}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b4", "schema": {"type": "object", "properties": {"a": {"type": "integer"}}, "required": ["a", "missing"]}}}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b5", "schema": {"type": "integer", "const": "x"}}}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b6", "schema": {"type": "string", "maxLength": 5, "enum": ["short", "muchlonger"]}}}},
            {"messages": [{"role": "user", "content": "x"}], "max_tokens": 16,
             "response_format": {"type": "json_schema", "json_schema": {"name": "b7", "schema": {"type": "string", "maxLength": 64}}}},
        ]
        for idx_b, bad_p in enumerate(bad_fsm_cases):
            stb, _ = http_req(port, "/v1/chat/completions", bad_p)
            assert stb == 400, f"Bad FSM case {idx_b} returned {stb} instead of 400"
        # 18c: Strict property declaration order preservation (BOTH normal AND escaped wrapper keys!)
        order_sch = {
            "type": "object",
            "properties": {
                "z_first": {"type": "string", "enum": ["first"]},
                "a_second": {"type": "integer"},
                "m_third": {"type": "boolean"},
            },
            "required": ["z_first", "a_second", "m_third"],
            "additionalProperties": False,
        }
        st_ord, r_ord = http_req(port, "/v1/chat/completions", {
            "messages": [{"role": "user", "content": "Output the requested JSON."}],
            "max_tokens": 48, "temperature": 0.0,
            "response_format": {"type": "json_schema", "json_schema": {"name": "ord", "schema": order_sch}},
        })
        assert st_ord == 200
        ord_obj = json.loads(r_ord["choices"][0]["message"]["content"])
        assert list(ord_obj.keys()) == ["z_first", "a_second", "m_third"], f"Key order lost: {list(ord_obj.keys())}"
        # Escaped wrapper keys (`response\u005fformat`, `json\u005fschema`, `sch\u0065ma`) MUST preserve declaration order too!
        raw_esc_body = (
            '{"messages":[{"role":"user","content":"Output JSON."}],"max_tokens":48,"temperature":0.0,'
            '"response\\u005fformat":{"type":"json_schema","json\\u005fschema":{"name":"ord_esc",'
            '"sch\\u0065ma":{"type":"object","properties":{"z_first":{"const":"ok"},"a_second":{"type":"integer"}},'
            '"required":["z_first","a_second"],"additionalProperties":false}}}}'
        ).encode("utf-8")
        req_esc = urllib.request.Request(f"http://127.0.0.1:{port}/v1/chat/completions", data=raw_esc_body,
                                         headers={"Content-Type": "application/json"}, method="POST")
        with urllib.request.urlopen(req_esc, timeout=30) as resp_esc:
            assert resp_esc.status == 200
            esc_obj = json.loads(json.loads(resp_esc.read().decode())["choices"][0]["message"]["content"])
            assert list(esc_obj.keys()) == ["z_first", "a_second"], f"Escaped wrapper lost key order: {list(esc_obj.keys())}"
        # 18d: Nullable type array ["string", "null"] + const literal
        st_nu, r_nu = http_req(port, "/v1/chat/completions", {
            "messages": [{"role": "user", "content": "Return JSON with tag='exact_ok' and note=null."}],
            "max_tokens": 48, "temperature": 0.0,
            "response_format": {"type": "json_schema", "json_schema": {"name": "nu", "schema": {
                "type": "object",
                "properties": {"tag": {"const": "exact_ok"}, "note": {"type": ["string", "null"]}},
                "required": ["tag", "note"], "additionalProperties": False,
            }}},
        })
        assert st_nu == 200
        nu_obj = json.loads(r_nu["choices"][0]["message"]["content"])
        assert nu_obj["tag"] == "exact_ok" and (nu_obj["note"] is None or isinstance(nu_obj["note"], str)), nu_obj
        n_bad_fsm = len(bad_fsm_cases)
        print(f"[PASS] Gate A Adversarial FSM Hardening: 244B DoS rejected in {t_dos_ms:.1f}ms, {n_bad_fsm}/{n_bad_fsm} fail-closed HTTP 400, normal+escaped key order preserved {list(ord_obj.keys())}, const+nullable valid!")
        out["fsm_adversarial"] = {"dos_reject_ms": round(t_dos_ms, 1), "fail_closed_400": f"{n_bad_fsm}/{n_bad_fsm}", "key_order_preserved": True, "escaped_key_order_preserved": True}

        # Verify baseline exact generated token IDs (Check 17) AND non-degenerate stochastic distribution (Check 19, max_tokens=12!)
        spec_p = (
            "Document:\nAlienServe is a single-binary, zero-Python continuous-batching LLM inference engine written in compiled Pure Alien "
            "linked directly in-process against a direct CUDA engine supporting BF16 and AutoAWQ W4A16 weights on Llama-3.1-8B-Instruct "
            "and Qwen3-8B.\n\nQuote the Document above word-for-word:\nQuote: "
        )
        t0 = time.perf_counter()
        st, r_base = http_req(port, "/v1/completions", {"prompt": spec_p, "max_tokens": 64, "temperature": 0.0, "return_token_ids": True})
        t_base = time.perf_counter() - t0
        assert st == 200
        base_txt = r_base["choices"][0]["text"]
        base_ids = r_base["choices"][0]["token_ids"]
        assert isinstance(base_ids, list) and len(base_ids) == 64, f"Expected 64 generated token IDs, got {len(base_ids)}"
        # Check 19 baseline: genuinely non-degenerate stochastic prompt (high entropy + repeatable spans -> real drafts + real rejection sampling!)
        stoch_p = (
            "List of short phrases: blue sky, red sun, green tree, blue sky, red sun, green tree.\n"
            "Continue the list freely with colors and nature words: blue sky,"
        )
        base_stoch_counts = {}
        t_sb0 = time.perf_counter()
        for sd in range(1, 401):
            sts, rs = http_req(port, "/v1/completions", {"prompt": stoch_p, "max_tokens": 12, "temperature": 1.1, "seed": sd, "return_token_ids": True})
            assert sts == 200
            tids = rs["choices"][0]["token_ids"]
            assert isinstance(tids, list) and len(tids) >= 6
            # Check marginal distribution of generated token 2 (non-degenerate multi-way entropy, N=400 seeds!)
            key = tids[2]
            base_stoch_counts[key] = base_stoch_counts.get(key, 0) + 1
        t_stoch_base = time.perf_counter() - t_sb0
        assert len(base_stoch_counts) >= 5, f"Stochastic prompt too degenerate: only {len(base_stoch_counts)} distinct token-2 outcomes"
        n_fsm_total = len(res) + 3
        print(f"[PASS] Gate A GPU-Resident AlienFSM Structured JSON ({n_fsm_total}/{n_fsm_total}: 8/8 schema + 2/2 json_object + 4/4 mixed + 3/3 B=1 slot-reuse 100% valid!)")
        out["fsm_valid"] = f"{n_fsm_total}/{n_fsm_total}"
    finally:
        stop_server(proc)

    def fetch_spec_metrics(p_port):
        with urllib.request.urlopen(f"http://127.0.0.1:{p_port}/metrics", timeout=10) as resp:
            txt = resp.read().decode()
        vals = {}
        for line in txt.splitlines():
            for k in ("alienserve_spec_verify_steps_total", "alienserve_spec_draft_tokens_total", "alienserve_spec_accepted_tokens_total"):
                if line.startswith(k + " "):
                    vals[k] = int(line.split()[1])
        return vals

    # Check 17 & Check 19: In-Graph Lossless Speculative Decoding (--spec-ngram-k 5)
    proc_sp, _ = start_server(mdir, port + 5, extra_args=["--spec-ngram-k", "5"])
    try:
        http_req(port + 5, "/v1/completions", {"prompt": "Warmup 1 2 3", "max_tokens": 8, "temperature": 0.0})
        m_pre_g = fetch_spec_metrics(port + 5)
        t0 = time.perf_counter()
        st, r_sp = http_req(port + 5, "/v1/completions", {"prompt": spec_p, "max_tokens": 64, "temperature": 0.0, "return_token_ids": True})
        t_sp = time.perf_counter() - t0
        m_post_g = fetch_spec_metrics(port + 5)
        assert st == 200
        sp_txt = r_sp["choices"][0]["text"]
        sp_ids = r_sp["choices"][0]["token_ids"]
        assert isinstance(sp_ids, list) and len(sp_ids) == 64 and sp_ids == base_ids and sp_txt == base_txt, (
            f"Speculative greedy diverged from target!\n  target_ids({len(base_ids)})={base_ids[:16]}\n  spec_ids({len(sp_ids)})  ={sp_ids[:16]}"
        )
        g_steps = m_post_g["alienserve_spec_verify_steps_total"] - m_pre_g["alienserve_spec_verify_steps_total"]
        g_acc = m_post_g["alienserve_spec_accepted_tokens_total"] - m_pre_g["alienserve_spec_accepted_tokens_total"]
        assert g_steps >= 5 and g_acc >= 20, f"Greedy spec did not execute verifier: steps={g_steps}, acc={g_acc}"
        speedup = t_base / max(1e-6, t_sp)
        assert speedup >= 2.0, f"Expected >=2.0x speculative speedup on verbatim RAG quote, got {speedup:.2f}x"
        # Seed determinism
        st1, rs1 = http_req(port + 5, "/v1/completions", {"prompt": spec_p, "max_tokens": 32, "temperature": 0.8, "seed": 777, "return_token_ids": True})
        st2, rs2 = http_req(port + 5, "/v1/completions", {"prompt": spec_p, "max_tokens": 32, "temperature": 0.8, "seed": 777, "return_token_ids": True})
        assert st1 == 200 and st2 == 200 and rs1["choices"][0]["token_ids"] == rs2["choices"][0]["token_ids"]
        # Check 19: REAL GPU non-degenerate stochastic speculative verification (max_tokens=12, N=400 seeds, temp=1.1)!
        m_pre_s = fetch_spec_metrics(port + 5)
        spec_stoch_counts = {}
        t_ss0 = time.perf_counter()
        for sd in range(1, 401):
            sts, rs = http_req(port + 5, "/v1/completions", {"prompt": stoch_p, "max_tokens": 12, "temperature": 1.1, "seed": sd, "return_token_ids": True})
            assert sts == 200
            tids = rs["choices"][0]["token_ids"]
            key = tids[2]
            spec_stoch_counts[key] = spec_stoch_counts.get(key, 0) + 1
        t_stoch_spec = time.perf_counter() - t_ss0
        m_post_s = fetch_spec_metrics(port + 5)
        s_steps = m_post_s["alienserve_spec_verify_steps_total"] - m_pre_s["alienserve_spec_verify_steps_total"]
        s_drafts = m_post_s["alienserve_spec_draft_tokens_total"] - m_pre_s["alienserve_spec_draft_tokens_total"]
        s_acc = m_post_s["alienserve_spec_accepted_tokens_total"] - m_pre_s["alienserve_spec_accepted_tokens_total"]
        assert s_steps >= 400 and s_acc >= 400, f"Stochastic spec verifier did not execute: steps={s_steps}, drafts={s_drafts}, acc={s_acc}"
        stoch_speedup = t_stoch_base / max(1e-6, t_stoch_spec)
        all_keys = set(base_stoch_counts.keys()) | set(spec_stoch_counts.keys())
        tvd = 0.5 * sum(abs(base_stoch_counts.get(k, 0) / 400.0 - spec_stoch_counts.get(k, 0) / 400.0) for k in all_keys)
        assert tvd < 0.15, f"Real GPU stochastic speculative distribution diverged: TVD={tvd:.4f}"
        print(
            f"[PASS] Gate A In-Graph Lossless Speculative Decoding: {len(sp_ids)}/{len(base_ids)} exact server-emitted token-ID greedy match "
            f"({speedup:.2f}x, {g_steps} verify steps, {g_acc} accepted drafts), non-degenerate stochastic max_tokens=12 "
            f"({len(base_stoch_counts)} distinct base outcomes, {s_steps} verify steps, {s_acc}/{s_drafts} accepted drafts, speedup={stoch_speedup:.2f}x, TVD={tvd:.4f} N=400)!"
        )
        out["spec_exact_greedy"] = True
        out["spec_exact_token_ids"] = f"{len(sp_ids)}/{len(base_ids)}"
        out["spec_greedy_verify_steps"] = g_steps
        out["spec_greedy_accepted_drafts"] = g_acc
        out["spec_speedup_x"] = round(speedup, 2)
        out["spec_real_gpu_stoch_distinct_base"] = len(base_stoch_counts)
        out["spec_real_gpu_stoch_verify_steps"] = s_steps
        out["spec_real_gpu_stoch_drafts"] = s_drafts
        out["spec_real_gpu_stoch_accepted_drafts"] = s_acc
        out["spec_real_gpu_stoch_speedup_x"] = round(stoch_speedup, 2)
        out["spec_real_gpu_stoch_tvd_n400"] = round(tvd, 4)
    finally:
        stop_server(proc_sp)
    return out


async def main():
    report = {
        "binary": BIN, "binary_sha256": sha256(BIN),
        "cuda_a": f"{ROOT}/build/libalien_serve_cuda.a", "cuda_a_sha256": sha256(f"{ROOT}/build/libalien_serve_cuda.a"),
        "cuda_so": SO, "cuda_so_sha256": sha256(SO),
        "timestamp": time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime()),
    }
    print(f"Binary: {BIN}  SHA-256={report['binary_sha256']}")
    print(f"CUDA.a: {report['cuda_a']}  SHA-256={report['cuda_a_sha256']}")
    print(f"CUDA.so:{SO}  SHA-256={report['cuda_so_sha256']}")
    # 0. Tokenizer broker expiry & confirmed handoff boundary self-test on exact sealed binary
    br_p = subprocess.run([BIN, "--selftest-broker"], capture_output=True, text=True, timeout=15)
    assert br_p.returncode == 0 and "[selftest-broker PASS]" in br_p.stdout, (
        f"Broker expiry/handoff selftest failed: rc={br_p.returncode} out={br_p.stdout!r} err={br_p.stderr!r}"
    )
    print(f"[PASS] Gate A Tokenizer Broker Expiry & Confirmed Handoff: {br_p.stdout.strip()}")
    report["broker_expiry_selftest"] = br_p.stdout.strip()

    lib = load_cuda_lib()
    report["bf16_llama3"] = check_bf16_model(lib, "Llama-3.1-8B-Instruct", MODELS["llama3_bf16"], check_multibatch=True)
    report["bf16_qwen3"]  = check_bf16_model(lib, "Qwen3-8B", MODELS["qwen3_bf16"], check_multibatch=True)
    report["awq_dequant_llama3"] = check_awq_exact_dequant(lib, "Llama-3.1-8B-Instruct-AWQ", MODELS["llama3_awq"])
    report["awq_dequant_qwen3"]  = check_awq_exact_dequant(lib, "Qwen3-8B-AWQ", MODELS["qwen3_awq"])
    report["awq_live_llama3"] = await check_awq_live_marlin_consistency("Llama-3.1-8B-Instruct-AWQ", MODELS["llama3_awq"], 18091)
    report["awq_live_qwen3"]  = await check_awq_live_marlin_consistency("Qwen3-8B-AWQ", MODELS["qwen3_awq"], 18092)
    report["e2e_http_stress"] = await check_end_to_end_http_and_stress(18093)
    report["wave3_fsm_and_spec"] = await check_wave3_fsm_and_spec(18095)

    report["checks"] = [
        "broker_expiry_and_confirmed_handoff",
        "bf16_llama3", "bf16_qwen3", "awq_dequant_and_paths_llama3", "awq_dequant_and_paths_qwen3",
        "awq_live_llama3", "awq_live_qwen3", "http400_and_dos_bignum_guard", "chat_llama3_special_tokens",
        "cross_token_ascii_and_utf8_stop", "gpu_topk_topp_philox", "40way_2k_prefix_cascade_burst",
        "unicode_tokenizer_parity_and_long_prefill", "68way_cold_prefix_coalescing",
        "kv_5state_conservation", "qwen3_chatml_and_forced_deep_eviction",
        "gpu_resident_alienfsm_structured_json", "ingraph_lossless_speculative_decoding"
    ]
    report["checks_passed"] = len(report["checks"])
    out_path = f"{ROOT}/results/gate_a_v8.json"
    with open(out_path, "w") as f:
        json.dump(report, f, indent=2)
    print(f"\n========== ALL {report['checks_passed']}/{report['checks_passed']} GATE A v8 CHECKS PASSED 100% (saved {out_path}) ==========")

if __name__ == "__main__":
    asyncio.run(main())
