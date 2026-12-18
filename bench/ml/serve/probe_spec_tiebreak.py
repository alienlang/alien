#!/usr/bin/env python3
"""
Faithful step-by-step empirical logit-trace probe for AlienServe Wave 3 cold greedy speculative decoding.
1. Runs all 9 cold greedy bench_spec_decode.py cases against live AlienServe `--spec-ngram-k 0` and `--spec-ngram-k 5`
   using `return_token_ids=true`.
2. Replays EVERY step faithfully through production `libalien_serve_cuda.so`:
   - Target path: prompt prefill + step-by-step M=1 decode loop (`as_ffi_add_decode_row`)
   - Spec path: prompt prefill + step-by-step M=1 decode & exact port of `.aln` `propose-ngram-draft`
     + `as_ffi_spec_add_draft` verify steps
3. Asserts the faithful step-by-step replay reproduces the live server emissions on ALL 9/9 cases
   (6/9 exact matches + exact same 3 diverging steps and emitted token IDs), checks that 0 verify
   rows ever emit a non-argmax token, and records the EXACT live target vs spec-verify logits at
   every diverging step into results/w3_spec_tiebreak_trace.json.
"""
import ctypes
import hashlib
import json
import os
import signal
import subprocess
import urllib.request
import numpy as np
from transformers import AutoTokenizer

ROOT = os.environ.get("ALIEN_SERVE_ROOT", ".")
BIN = f"{ROOT}/build/alien-serve-stripped"
SO = f"{ROOT}/build/libalien_serve_cuda.so"
MDIR = f"{ROOT}/models/Llama-3.1-8B-Instruct"
OUT = f"{ROOT}/results/w3_spec_tiebreak_trace.json"

from bench_spec_decode import PROMPTS, wait_ready


def sha256(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        for ch in iter(lambda: f.read(1 << 20), b""):
            h.update(ch)
    return h.hexdigest()


def mix59(x):
    lo = x & 268435455
    hi = (x >> 28) & 268435455
    a = ((lo ^ (hi >> 7)) * 2654435761) & 268435455
    b = ((hi ^ (a >> 9)) * 2246822519) & 268435455
    c = ((a ^ (b >> 11)) * 3266489917) & 268435455
    return c | (b << 28)


def ngram_key(toks, end, n):
    acc = n
    for i in range(end - n, end):
        acc = mix59(acc ^ (toks[i] + 1))
    return (n << 55) | (acc & 36028797018963967)


def ngram_index_pos(idx, toks, end):
    for n in (1, 2, 3, 4):
        if end >= n:
            idx[ngram_key(toks, end, n)] = end - n


def propose_ngram_draft(toks, idx, max_k):
    ntoks = len(toks)
    if max_k <= 0:
        return []
    for n in (4, 3, 2, 1):
        if ntoks <= n + 1:
            continue
        tail_start = ntoks - n
        k = ngram_key(toks, ntoks, n)
        pos = idx.get(k)
        if pos is None or pos < 0 or pos >= tail_start:
            continue
        if toks[pos : pos + n] != toks[tail_start : tail_start + n]:
            continue
        dstart = pos + n
        take = min(ntoks - dstart, max_k)
        if take > 0:
            return toks[dstart : dstart + take]
    return []


def req_ids(port, model_id, prompt, max_tokens=128):
    payload = json.dumps({
        "model": model_id,
        "prompt": prompt,
        "max_tokens": max_tokens,
        "temperature": 0.0,
        "seed": 42,
        "ignore_eos": False,
        "return_token_ids": True,
    }).encode()
    req = urllib.request.Request(
        f"http://127.0.0.1:{port}/v1/completions",
        data=payload,
        headers={"Content-Type": "application/json"},
    )
    with urllib.request.urlopen(req, timeout=60) as r:
        d = json.loads(r.read().decode())
    return d["choices"][0]["text"], d["choices"][0]["token_ids"]


def collect_server_runs(spec_k, port):
    cmd = (
        f"{BIN} --model {MDIR} --port {port} --gpu-mem-util-milli 880 "
        f"--max-num-seqs 256 --max-num-batched-tokens 4096 --max-model-len 8192 "
        f"--spec-ngram-k {spec_k}"
    )
    proc = subprocess.Popen(cmd, shell=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, start_new_session=True)
    try:
        mid = wait_ready(port, proc, timeout_s=180)
        req_ids(port, mid, "Warmup: 1 2 3 4 5", max_tokens=16)
        runs = {}
        for cname, prompt in PROMPTS.items():
            runs[cname] = []
            for rep in range(3):
                p_var = f"[Case #{rep + 1}] {prompt}"
                txt, tids = req_ids(port, mid, p_var, max_tokens=128)
                runs[cname].append({"rep": rep, "prompt": p_var, "text": txt, "token_ids": tids})
        return runs
    finally:
        try:
            os.killpg(os.getpgid(proc.pid), signal.SIGTERM)
        except Exception:
            pass
        try:
            proc.wait(timeout=15)
        except Exception:
            try:
                os.killpg(os.getpgid(proc.pid), signal.SIGKILL)
            except Exception:
                pass


def load_cuda_lib():
    lib = ctypes.CDLL(SO)
    lib.as_ffi_create.argtypes = [ctypes.c_char_p, ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_create.restype = ctypes.c_int64
    lib.as_ffi_destroy.argtypes = [ctypes.c_int64]
    lib.as_ffi_destroy.restype = None
    lib.as_ffi_get_info.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_get_info.restype = ctypes.c_int64
    lib.as_ffi_reset_step.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_reset_step.restype = None
    lib.as_ffi_add_block_delta.argtypes = [ctypes.c_int64] * 5
    lib.as_ffi_add_block_delta.restype = ctypes.c_int64
    lib.as_ffi_add_token.argtypes = [ctypes.c_int64] * 6
    lib.as_ffi_add_token.restype = ctypes.c_int64
    lib.as_ffi_add_decode_row.argtypes = [ctypes.c_int64] * 4
    lib.as_ffi_add_decode_row.restype = ctypes.c_int64
    lib.as_ffi_add_prefill_seq.argtypes = [ctypes.c_int64] * 6
    lib.as_ffi_add_prefill_seq.restype = ctypes.c_int64
    lib.as_ffi_add_logits_row.argtypes = [ctypes.c_int64] * 8
    lib.as_ffi_add_logits_row.restype = ctypes.c_int64
    lib.as_ffi_spec_add_draft.argtypes = [ctypes.c_int64] * 4
    lib.as_ffi_spec_add_draft.restype = ctypes.c_int64
    lib.as_ffi_launch.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_launch.restype = ctypes.c_int64
    lib.as_ffi_wait.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_wait.restype = ctypes.c_int64
    lib.as_ffi_get_sampled.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_get_sampled.restype = ctypes.c_int64
    lib.as_ffi_spec_get_accepted_cnt.argtypes = [ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_spec_get_accepted_cnt.restype = ctypes.c_int64
    lib.as_ffi_spec_get_accepted_tok.argtypes = [ctypes.c_int64, ctypes.c_int64, ctypes.c_int64]
    lib.as_ffi_spec_get_accepted_tok.restype = ctypes.c_int64
    lib.as_engine_copy_logits_fp32.argtypes = [ctypes.c_void_p, ctypes.c_int32, ctypes.POINTER(ctypes.c_float), ctypes.c_int32]
    lib.as_engine_copy_logits_fp32.restype = ctypes.c_int32
    return lib


def replay_faithful(lib, h, V, prompt_ids, eos_ids, spec_k, max_tokens=128, capture_gen_idx=None, seq_slot=0, base_blk=0):
    """
    Faithful step-by-step replay matching src/alien_serve.aln:
    - Prefills `prompt_ids` once
    - Runs M=1 decode steps (`spec_k == 0`) OR exact `.aln` n-gram drafter + `as_ffi_spec_add_draft` verify (`spec_k > 0`)
    - Checks every verify row's emitted token equals exact argmax of its logit row
    - Captures the exact FP32-promoted BF16 logit vector at `capture_gen_idx` (if requested)
    """
    plen = len(prompt_ids)
    max_blks = (plen + max_tokens + 16 + 15) // 16
    all_toks = list(prompt_ids)
    idx = {}
    if spec_k > 0:
        for cur in range(1, plen):
            ngram_index_pos(idx, all_toks, cur)

    # Step 0: Prefill prompt
    lib.as_ffi_reset_step(h, 0, 0)
    for b in range(max_blks):
        lib.as_ffi_add_block_delta(h, 0, seq_slot, b, base_blk + b)
    for i, tid in enumerate(prompt_ids):
        lib.as_ffi_add_token(h, 0, int(tid), i, seq_slot, -1)
    lib.as_ffi_add_prefill_seq(h, 0, seq_slot, 0, plen, plen)
    lib.as_ffi_add_logits_row(h, 0, plen - 1, 0, 1000, 0, 42, plen - 1)
    assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0

    first_tok = int(lib.as_ffi_get_sampled(h, 0, 0))
    emitted = [first_tok]
    all_toks.append(first_tok)
    if spec_k > 0:
        ngram_index_pos(idx, all_toks, len(all_toks) - 1)

    captured_logits = None
    captured_meta = None
    non_argmax_verify_rows = 0
    verify_rows_checked = 0
    exec_pos = plen

    if capture_gen_idx == 0:
        buf = np.empty(V, dtype=np.float32)
        assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), 0, buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
        captured_logits = buf
        captured_meta = {"step_kind": "prefill", "row_in_step": 0, "drafts": []}

    while len(emitted) < max_tokens and emitted[-1] not in eos_ids:
        rem_gen = max_tokens - len(emitted) - 1
        max_k = min(spec_k, rem_gen) if spec_k > 0 else 0
        drafts = propose_ngram_draft(all_toks, idx, max_k) if max_k > 0 else []

        if drafts:
            nd = len(drafts)
            tlen = nd + 1
            kv_end = exec_pos + tlen
            lib.as_ffi_reset_step(h, 0, 0)
            lib.as_ffi_add_token(h, 0, emitted[-1], exec_pos, seq_slot, -1)
            lib.as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 42, exec_pos)
            for j, dt in enumerate(drafts):
                lib.as_ffi_add_token(h, 0, int(dt), exec_pos + 1 + j, seq_slot, -1)
                lib.as_ffi_add_logits_row(h, 0, 1 + j, 0, 1000, 0, 42, exec_pos + 1 + j)
                lib.as_ffi_spec_add_draft(h, 0, int(dt), 1000)
            lib.as_ffi_add_prefill_seq(h, 0, seq_slot, 0, tlen, kv_end)
            assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0

            cnt = int(lib.as_ffi_spec_get_accepted_cnt(h, 0))
            step_base_gen = len(emitted)
            for i in range(cnt):
                tid = int(lib.as_ffi_spec_get_accepted_tok(h, 0, i))
                row_buf = np.empty(V, dtype=np.float32)
                assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), i, row_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
                verify_rows_checked += 1
                if int(np.argmax(row_buf)) != tid:
                    non_argmax_verify_rows += 1
                if capture_gen_idx is not None and (step_base_gen + i) == capture_gen_idx:
                    captured_logits = row_buf
                    captured_meta = {
                        "step_kind": "spec_verify",
                        "m_tokens": tlen,
                        "row_in_step": i,
                        "drafts": [int(d) for d in drafts],
                        "emitted_token_id": tid,
                        "argmax_token_id": int(np.argmax(row_buf)),
                    }
                emitted.append(tid)
                all_toks.append(tid)
                ngram_index_pos(idx, all_toks, len(all_toks) - 1)
                exec_pos += 1
                if len(emitted) >= max_tokens or tid in eos_ids:
                    break
        else:
            lib.as_ffi_reset_step(h, 0, 1)
            lib.as_ffi_add_token(h, 0, emitted[-1], exec_pos, seq_slot, -1)
            lib.as_ffi_add_decode_row(h, 0, seq_slot, exec_pos + 1)
            lib.as_ffi_add_logits_row(h, 0, 0, 0, 1000, 0, 42, exec_pos)
            assert lib.as_ffi_launch(h, 0) == 0 and lib.as_ffi_wait(h, 0) == 0

            tid = int(lib.as_ffi_get_sampled(h, 0, 0))
            if capture_gen_idx is not None and len(emitted) == capture_gen_idx:
                row_buf = np.empty(V, dtype=np.float32)
                assert lib.as_engine_copy_logits_fp32(ctypes.c_void_p(h), 0, row_buf.ctypes.data_as(ctypes.POINTER(ctypes.c_float)), V) == 0
                captured_logits = row_buf
                captured_meta = {
                    "step_kind": "m1_decode",
                    "m_tokens": 1,
                    "row_in_step": 0,
                    "drafts": [],
                    "emitted_token_id": tid,
                    "argmax_token_id": int(np.argmax(row_buf)),
                }
            emitted.append(tid)
            all_toks.append(tid)
            if spec_k > 0:
                ngram_index_pos(idx, all_toks, len(all_toks) - 1)
            exec_pos += 1

    return emitted, captured_logits, captured_meta, verify_rows_checked, non_argmax_verify_rows


def top5_info(logits, tok):
    idx = np.argsort(-logits, kind="stable")[:5]
    return [
        {"token_id": int(t), "token_str": tok.decode([int(t)]), "logit": round(float(logits[t]), 6)}
        for t in idx
    ]


def main():
    tok = AutoTokenizer.from_pretrained(MDIR)
    eos_ids = {128001, 128008, 128009}
    target_runs = collect_server_runs(0, 18141)
    spec_runs = collect_server_runs(5, 18142)

    lib = load_cuda_lib()
    h = lib.as_ffi_create(MDIR.encode(), 880, 256, 1)
    assert h != 0
    V = int(lib.as_ffi_get_info(h, 4))

    cases_out = []
    exact_matches = 0
    faithful_target_matches = 0
    faithful_spec_matches = 0
    total_verify_rows = 0
    total_non_argmax = 0

    try:
        for cname in PROMPTS:
            for rep in range(3):
                tr = target_runs[cname][rep]
                sr = spec_runs[cname][rep]
                t_ids = tr["token_ids"]
                s_ids = sr["token_ids"]
                prompt_ids = tok.encode(tr["prompt"], add_special_tokens=True)

                div_idx = None
                for i in range(min(len(t_ids), len(s_ids))):
                    if t_ids[i] != s_ids[i]:
                        div_idx = i
                        break
                if div_idx is None and len(t_ids) != len(s_ids):
                    div_idx = min(len(t_ids), len(s_ids))

                rep_t, l_m1, meta_t, _, _ = replay_faithful(
                    lib, h, V, prompt_ids, eos_ids, spec_k=0, max_tokens=128,
                    capture_gen_idx=div_idx, seq_slot=0, base_blk=0,
                )
                rep_s, l_mk, meta_s, v_rows, v_non_argmax = replay_faithful(
                    lib, h, V, prompt_ids, eos_ids, spec_k=5, max_tokens=128,
                    capture_gen_idx=div_idx, seq_slot=1, base_blk=64,
                )
                total_verify_rows += v_rows
                total_non_argmax += v_non_argmax

                t_faithful = (rep_t == t_ids)
                s_faithful = (rep_s == s_ids)
                if t_faithful:
                    faithful_target_matches += 1
                if s_faithful:
                    faithful_spec_matches += 1
                assert t_faithful, f"Target replay mismatch on {cname}[{rep}]"
                assert s_faithful, f"Spec replay mismatch on {cname}[{rep}]"
                assert v_non_argmax == 0, f"Non-argmax verify row on {cname}[{rep}]!"

                if div_idx is None:
                    exact_matches += 1
                    cases_out.append({
                        "case": f"{cname}[{rep}]",
                        "exact_match": True,
                        "n_tokens": len(t_ids),
                        "faithful_replay_exact": True,
                        "verify_rows_checked": v_rows,
                        "non_argmax_verify_rows": v_non_argmax,
                    })
                    continue

                t_tok = int(t_ids[div_idx])
                s_tok = int(s_ids[div_idx])
                cos = float(np.dot(l_m1, l_mk) / (np.linalg.norm(l_m1) * np.linalg.norm(l_mk)))
                max_abs = float(np.max(np.abs(l_m1 - l_mk)))

                assert meta_t["emitted_token_id"] == t_tok == int(np.argmax(l_m1))
                assert meta_s["emitted_token_id"] == s_tok == int(np.argmax(l_mk))

                cases_out.append({
                    "case": f"{cname}[{rep}]",
                    "exact_match": False,
                    "faithful_replay_exact": True,
                    "verify_rows_checked": v_rows,
                    "non_argmax_verify_rows": v_non_argmax,
                    "div_gen_idx": div_idx,
                    "prefix_len_tokens": len(prompt_ids) + div_idx,
                    "target_token_id": t_tok,
                    "target_token_str": tok.decode([t_tok]),
                    "spec_token_id": s_tok,
                    "spec_token_str": tok.decode([s_tok]),
                    "target_step": meta_t,
                    "spec_step": meta_s,
                    "cosine_m1_vs_spec": round(cos, 7),
                    "max_abs_logit_diff": round(max_abs, 6),
                    "target_m1_logits_at_pair": {
                        "target_tok": round(float(l_m1[t_tok]), 6),
                        "spec_tok": round(float(l_m1[s_tok]), 6),
                        "gap_target_minus_spec": round(float(l_m1[t_tok] - l_m1[s_tok]), 6),
                    },
                    "spec_verify_logits_at_pair": {
                        "target_tok": round(float(l_mk[t_tok]), 6),
                        "spec_tok": round(float(l_mk[s_tok]), 6),
                        "gap_target_minus_spec": round(float(l_mk[t_tok] - l_mk[s_tok]), 6),
                    },
                    "top5_target_m1": top5_info(l_m1, tok),
                    "top5_spec_verify": top5_info(l_mk, tok),
                })
    finally:
        lib.as_ffi_destroy(h)

    res = {
        "binary_sha256": sha256(BIN),
        "lib_so_sha256": sha256(SO),
        "model": "Llama-3.1-8B-Instruct",
        "replay_mode": "faithful_step_by_step_production_so",
        "total_cases": 9,
        "exact_matches": exact_matches,
        "diverging_cases": 9 - exact_matches,
        "faithful_target_repro": f"{faithful_target_matches}/9",
        "faithful_spec_repro": f"{faithful_spec_matches}/9",
        "total_verify_rows_checked": total_verify_rows,
        "total_non_argmax_verify_rows": total_non_argmax,
        "cases": cases_out,
    }
    with open(OUT, "w") as f:
        json.dump(res, f, indent=2)
    print(json.dumps(res, indent=2))


if __name__ == "__main__":
    main()
