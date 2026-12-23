#!/usr/bin/env python3
"""PyTorch 2.17 baseline & real 32L Llama-3.1-8B-Instruct quality/speed oracle for W8A8 SmoothQuant.

Modes:
  --gemm      Benchmark Dense BF16 vs torch._int_mm (+ dequant & torch.compile) across Llama-3 shapes.
  --quality   Build Coding/Math/Factual/2K-Passkey eval spec, record PyTorch BF16 reference logits &
              greedy outputs, and score Alien W8A8 SmoothQuant (and W4A16) Top-1, Top-5, KL, & exact match.
  --serve     Benchmark PyTorch BF16 eager/graph/compile on real 32L Llama-3.1-8B-Instruct prefill
              (S=1024..8192) and high-batch decode (B=1..256 @ S=512).
"""
import argparse
import json
import math
import os
import struct
import sys
import time
from pathlib import Path

import torch
import torch.nn.functional as F

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from _bench_common import write_compact_json

torch.backends.cuda.matmul.allow_tf32 = False
torch.backends.cudnn.allow_tf32 = False


def load_safetensors(path, dev):
    out = {}
    if os.path.isdir(path):
        idx = os.path.join(path, "model.safetensors.index.json")
        path = idx if os.path.isfile(idx) else os.path.join(path, "model.safetensors")
    files = []
    if path.endswith(".index.json"):
        with open(path, "r") as f:
            idx_obj = json.load(f)
        base = os.path.dirname(path)
        seen = set()
        for sname in idx_obj["weight_map"].values():
            if sname not in seen:
                seen.add(sname)
                files.append(os.path.join(base, sname))
    else:
        files.append(path)
    for fp in files:
        with open(fp, "rb") as f:
            (hlen,) = struct.unpack("<Q", f.read(8))
            header = json.loads(f.read(hlen))
            base_off = 8 + hlen
            for name, info in header.items():
                if name == "__metadata__":
                    continue
                b, e = info["data_offsets"]
                f.seek(base_off + b)
                buf = bytearray(f.read(e - b))
                dt = {"BF16": torch.bfloat16, "F32": torch.float32, "F16": torch.float16}[info["dtype"]]
                out[name] = torch.frombuffer(buf, dtype=dt).reshape(info["shape"]).to(dev)
    return out


class LlamaRef:
    def __init__(self, ckpt_dir, dev):
        with open(os.path.join(ckpt_dir, "config.json")) as f:
            cfg = json.load(f)
        self.L = cfg["num_hidden_layers"]
        self.D = cfg["hidden_size"]
        self.H = cfg["num_attention_heads"]
        self.KV = cfg.get("num_key_value_heads", self.H)
        self.HD = self.D // self.H
        self.F = cfg["intermediate_size"]
        self.V = cfg["vocab_size"]
        self.theta = float(cfg.get("rope_theta", 500000.0))
        self.eps = float(cfg.get("rms_norm_eps", 1e-5))
        self.dev = dev
        self.w = load_safetensors(ckpt_dir, dev)

        inv = 1.0 / (self.theta ** (torch.arange(0, self.HD, 2, dtype=torch.float64) / self.HD))
        rs = cfg.get("rope_scaling")
        if rs and rs.get("rope_type", rs.get("type")) == "llama3":
            factor = float(rs.get("factor", 8.0))
            low_f = float(rs.get("low_freq_factor", 1.0))
            high_f = float(rs.get("high_freq_factor", 4.0))
            orig = float(rs.get("original_max_position_embeddings", 8192))
            low_wl, high_wl = orig / low_f, orig / high_f
            wl = 2.0 * math.pi / inv
            inv_s = torch.where(wl > low_wl, inv / factor, inv)
            smooth = (orig / wl - low_f) / (high_f - low_f)
            smoothed = (1.0 - smooth) * (inv / factor) + smooth * inv
            inv = torch.where((wl >= high_wl) & (wl <= low_wl), smoothed, inv_s)
        self.inv_freq = inv.float().to(dev)

    def rope_cs(self, pos):
        f = pos.float().unsqueeze(-1) * self.inv_freq
        emb = torch.cat([f, f], -1)
        return emb.cos().to(torch.bfloat16), emb.sin().to(torch.bfloat16)

    def rms(self, x, wname):
        xf = x.float()
        xf = xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + self.eps)
        return self.w[wname] * xf.to(x.dtype)

    @staticmethod
    def rot(x):
        h = x.shape[-1] // 2
        return torch.cat([-x[..., h:], x[..., :h]], -1)

    def forward_all_logits(self, ids):
        """ids [1, T] -> f32 logits [T, V] via causal SDPA."""
        b, t = ids.shape
        w = self.w
        h = w["model.embed_tokens.weight"][ids]
        pos = torch.arange(t, device=self.dev).unsqueeze(0)
        cos, sin = self.rope_cs(pos)
        cos, sin = cos.unsqueeze(1), sin.unsqueeze(1)
        for l in range(self.L):
            p = f"model.layers.{l}."
            x = self.rms(h, p + "input_layernorm.weight")
            q = F.linear(x, w[p + "self_attn.q_proj.weight"]).view(b, t, self.H, self.HD).transpose(1, 2)
            k = F.linear(x, w[p + "self_attn.k_proj.weight"]).view(b, t, self.KV, self.HD).transpose(1, 2)
            v = F.linear(x, w[p + "self_attn.v_proj.weight"]).view(b, t, self.KV, self.HD).transpose(1, 2)
            q = q * cos + self.rot(q) * sin
            k = k * cos + self.rot(k) * sin
            a = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            a = a.transpose(1, 2).reshape(b, t, self.H * self.HD)
            h = h + F.linear(a, w[p + "self_attn.o_proj.weight"])
            x = self.rms(h, p + "post_attention_layernorm.weight")
            g = F.linear(x, w[p + "mlp.gate_proj.weight"])
            u = F.linear(x, w[p + "mlp.up_proj.weight"])
            h = h + F.linear(F.silu(g) * u, w[p + "mlp.down_proj.weight"])
        x = self.rms(h, "model.norm.weight")
        return F.linear(x[0], w["lm_head.weight"]).float()

    def forward_kv(self, ids, pos, kcache, vcache, mask):
        b, t = ids.shape
        w = self.w
        h = w["model.embed_tokens.weight"][ids]
        cos, sin = self.rope_cs(pos)
        cos, sin = cos.unsqueeze(1), sin.unsqueeze(1)
        for l in range(self.L):
            p = f"model.layers.{l}."
            x = self.rms(h, p + "input_layernorm.weight")
            q = F.linear(x, w[p + "self_attn.q_proj.weight"]).view(b, t, self.H, self.HD).transpose(1, 2)
            k = F.linear(x, w[p + "self_attn.k_proj.weight"]).view(b, t, self.KV, self.HD).transpose(1, 2)
            v = F.linear(x, w[p + "self_attn.v_proj.weight"]).view(b, t, self.KV, self.HD).transpose(1, 2)
            q = q * cos + self.rot(q) * sin
            k = k * cos + self.rot(k) * sin
            if mask is None:
                kcache[l][:, :, :t] = k
                vcache[l][:, :, :t] = v
                kk, vv = k, v
                a = F.scaled_dot_product_attention(q, kk, vv, is_causal=True, enable_gqa=True)
            else:
                kcache[l].index_copy_(2, pos[0], k)
                vcache[l].index_copy_(2, pos[0], v)
                a = F.scaled_dot_product_attention(q, kcache[l], vcache[l], attn_mask=mask, enable_gqa=True)
            a = a.transpose(1, 2).reshape(b, t, self.H * self.HD)
            h = h + F.linear(a, w[p + "self_attn.o_proj.weight"])
            x = self.rms(h, p + "post_attention_layernorm.weight")
            g = F.linear(x, w[p + "mlp.gate_proj.weight"])
            u = F.linear(x, w[p + "mlp.up_proj.weight"])
            h = h + F.linear(F.silu(g) * u, w[p + "mlp.down_proj.weight"])
        x = self.rms(h[:, -1], "model.norm.weight")
        return F.linear(x, w["lm_head.weight"]).float()


def bench_gemm(out_json):
    print(f"=== PyTorch {torch.__version__} Standalone GEMM Baseline ===")
    shapes = [(m, n, k) for (n, k) in [(4096, 4096), (14336, 4096), (4096, 14336), (8192, 8192)]
              for m in [16, 64, 256, 1024, 2048, 4096, 8192]]

    rows = []
    for (M, N, K) in shapes:
        a_bf = torch.randn(M, K, dtype=torch.bfloat16, device="cuda")
        b_bf = torch.randn(N, K, dtype=torch.bfloat16, device="cuda")
        a_i8 = torch.randint(-127, 127, (M, K), dtype=torch.int8, device="cuda")
        b_i8 = torch.randint(-127, 127, (N, K), dtype=torch.int8, device="cuda")
        b_i8_t = b_i8.t()
        xs = torch.ones(M, 1, dtype=torch.float32, device="cuda") * 0.01
        ws = torch.ones(1, N, dtype=torch.float32, device="cuda") * 0.01
        for _ in range(5):
            _ = a_bf @ b_bf.t()
            if M > 16:
                c = torch._int_mm(a_i8, b_i8_t)
                _ = (c.float() * xs * ws).to(torch.bfloat16)
        torch.cuda.synchronize()
        iters = 20 if M >= 4096 else (40 if M >= 1024 else 80)
        s, e = torch.cuda.Event(True), torch.cuda.Event(True)
        s.record()
        for _ in range(iters):
            _ = a_bf @ b_bf.t()
        e.record(); torch.cuda.synchronize()
        us_bf = s.elapsed_time(e) * 1e3 / iters

        if M > 16:
            s.record()
            for _ in range(iters):
                c = torch._int_mm(a_i8, b_i8_t)
            e.record(); torch.cuda.synchronize()
            us_raw = s.elapsed_time(e) * 1e3 / iters

            s.record()
            for _ in range(iters):
                c = torch._int_mm(a_i8, b_i8_t)
                _ = (c.float() * xs * ws).to(torch.bfloat16)
            e.record(); torch.cuda.synchronize()
            us_dq = s.elapsed_time(e) * 1e3 / iters
        else:
            us_raw, us_dq = float("nan"), float("nan")

        ops = 2.0 * M * N * K
        tf_bf = ops / (us_bf * 1e6)
        tops_raw = ops / (us_raw * 1e6) if M > 16 else 0.0
        tops_dq = ops / (us_dq * 1e6) if M > 16 else 0.0
        if M > 16:
            print(f"  M={M:4d} N={N:5d} K={K:5d} | PT-BF16 {us_bf:7.1f} us ({tf_bf:5.1f} TF) | "
                  f"PT-_int_mm {us_raw:7.1f} us ({tops_raw:5.1f} TOPS) | PT-_int_mm+dq {us_dq:7.1f} us ({tops_dq:5.1f} TOPS)")
        else:
            print(f"  M={M:4d} N={N:5d} K={K:5d} | PT-BF16 {us_bf:7.1f} us ({tf_bf:5.1f} TF) | PT-_int_mm N/A (requires M>16)")
        rows.append({"M": M, "N": N, "K": K, "pt_bf16_us": us_bf, "pt_bf16_tflops": tf_bf,
                     "pt_int_mm_us": None if M <= 16 else us_raw, "pt_int_mm_tops": None if M <= 16 else tops_raw,
                     "pt_int_mm_dq_us": None if M <= 16 else us_dq, "pt_int_mm_dq_tops": None if M <= 16 else tops_dq})
    if out_json:
        write_compact_json(out_json, rows)


def load_llama3_tokenizer(ckpt_dir):
    sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "llama3"))
    import llama3_tokenize as tok_mod
    return tok_mod.Tok(os.path.join(ckpt_dir, "tokenizer.json"))


def chat_prompt(tok, system_msg, user_msg):
    bos, sh, eh, eot = 128000, 128006, 128007, 128009
    ids = [bos]
    if system_msg:
        ids += [sh] + tok.encode_text("system") + [eh] + tok.encode_text("\n\n" + system_msg) + [eot]
    ids += [sh] + tok.encode_text("user") + [eh] + tok.encode_text("\n\n" + user_msg) + [eot]
    ids += [sh] + tok.encode_text("assistant") + [eh] + tok.encode_text("\n\n")
    return ids


def prepare_quality_spec(ckpt_dir, out_dir):
    os.makedirs(out_dir, exist_ok=True)
    tok = load_llama3_tokenizer(ckpt_dir)
    sys_msg = "You are a concise, accurate assistant."

    # Build a ~2000-token passkey haystack
    filler = (
        "The alpine observatory records hourly barometric pressure, wind speed, and cloud ceiling "
        "across twelve ridge stations during the winter survey season. Each log entry is archived "
        "in chronological order for seasonal climate calibration. "
    )
    needle = "IMPORTANT RECORD: The secret passkey for vault alpha is 739184. Remember 739184. "
    haystack = (filler * 28) + needle + (filler * 28)
    passkey_user = (
        haystack + "\n\nQuestion: What is the secret passkey for vault alpha mentioned in the text above? "
        "Reply with only the 6-digit number."
    )

    eval_defs = [
        ("factual_capital", "What is the capital of France? Answer in one word.", 16),
        ("factual_science", "What chemical element has atomic number 79 and symbol Au? Answer concisely.", 24),
        ("math_arith", "Compute (17 * 23) + (144 / 12) step by step and state the final integer.", 64),
        ("math_algebra", "Solve for x: 3x + 14 = 50. Show your steps briefly and give the final value.", 48),
        ("coding_py", "Write a short Python function binary_search(arr, target) that returns the index or -1.", 64),
        ("coding_prime", "Write a concise Python function is_prime(n) returning True if n is prime else False.", 64),
        ("passkey_2k", passkey_user, 20),
    ]

    # Diverse SmoothQuant calibration prompts (separate calibration corpus + general chat)
    calib_texts = [
        chat_prompt(tok, sys_msg, "Explain how TCP congestion control works in two short paragraphs."),
        chat_prompt(tok, sys_msg, "Write a Python implementation of merge sort for a list of integers."),
        chat_prompt(tok, sys_msg, "Calculate 38 * 47 and explain the multiplication."),
        chat_prompt(tok, sys_msg, "Summarize the causes and major events of the Industrial Revolution."),
        chat_prompt(tok, sys_msg, (filler * 8) + "Summarize the observatory routine in one sentence."),
        chat_prompt(tok, sys_msg, "Compare hash tables and balanced binary search trees in time complexity."),
    ]

    dev = torch.device("cuda:0")
    m = LlamaRef(ckpt_dir, dev)
    stop_ids = {128001, 128008, 128009}
    prompts_spec = []
    ref_logits_dict = {}

    with torch.no_grad():
        for (pid, user_msg, max_new) in eval_defs:
            pids = chat_prompt(tok, sys_msg, user_msg)
            # Generate greedy reference tokens via PyTorch BF16
            gen = []
            seq = list(pids)
            for _ in range(max_new):
                logits = m.forward_all_logits(torch.tensor([seq], device=dev, dtype=torch.long))
                nxt = int(logits[-1].argmax().item())
                gen.append(nxt)
                seq.append(nxt)
                if nxt in stop_ids:
                    break
            # Record exact teacher-forced logits for all generated positions
            full_ids = torch.tensor([pids + gen[:-1]], device=dev, dtype=torch.long)
            all_logits = m.forward_all_logits(full_ids)
            tf_logits = all_logits[len(pids) - 1:].cpu()  # [len(gen), V]
            ref_logits_dict[pid] = tf_logits
            txt = tok.decode([x for x in gen if x not in stop_ids])
            print(f"  [PT-BF16 ref] {pid:16s} (prompt={len(pids):4d} tok, gen={len(gen):2d} tok): {txt[:90]!r}")
            prompts_spec.append({
                "id": pid,
                "prompt_ids": pids,
                "max_new": max_new,
                "tf_ref_ids": gen,
                "pt_gen_text": txt,
            })

    spec_path = os.path.join(out_dir, "eval_spec.json")
    with open(spec_path, "w") as f:
        json.dump({"prompts": prompts_spec, "calib_prompts": calib_texts}, f)
    torch.save(ref_logits_dict, os.path.join(out_dir, "pt_bf16_ref_logits.pt"))
    print(f"Wrote {spec_path} ({len(prompts_spec)} prompts, {len(calib_texts)} calib prompts)")


def score_quality(ckpt_dir, out_dir, tag):
    tok = load_llama3_tokenizer(ckpt_dir)
    with open(os.path.join(out_dir, "eval_spec.json")) as f:
        spec = json.load(f)
    ref_logits = torch.load(os.path.join(out_dir, "pt_bf16_ref_logits.pt"), weights_only=True)
    with open(os.path.join(out_dir, f"alien_{tag}_gen.json")) as f:
        gen_data = json.load(f)
    alien_tf = load_safetensors(os.path.join(out_dir, f"alien_{tag}_tf.safetensors"), torch.device("cpu"))
    gen_by_id = {r["id"]: r for r in gen_data["results"]}
    stop_ids = {128001, 128008, 128009}

    tot_tok = 0
    tot_top1 = 0
    tot_top5 = 0
    tot_kl = 0.0
    exact_matches = 0
    per_prompt = []

    print(f"\n=== Real 32L Llama-3.1-8B-Instruct Quality Parity: Alien {tag.upper()} vs PyTorch BF16 ===")
    for p in spec["prompts"]:
        pid = p["id"]
        r_log = ref_logits[pid].float()
        a_log = alien_tf[f"{pid}.tf_logits"].float()
        n = min(r_log.shape[0], a_log.shape[0])
        r_log, a_log = r_log[:n], a_log[:n]
        r_top1 = r_log.argmax(-1)
        a_top1 = a_log.argmax(-1)
        a_top5 = a_log.topk(5, dim=-1).indices
        t1 = int((a_top1 == r_top1).sum().item())
        t5 = int((a_top5 == r_top1.unsqueeze(-1)).any(dim=-1).sum().item())
        p_ref = F.softmax(r_log, dim=-1)
        log_p_ref = F.log_softmax(r_log, dim=-1)
        log_p_a = F.log_softmax(a_log, dim=-1)
        kl = float((p_ref * (log_p_ref - log_p_a)).sum(dim=-1).mean().item())

        tot_tok += n
        tot_top1 += t1
        tot_top5 += t5
        tot_kl += kl * n

        a_ids = gen_by_id[pid]["gen_ids"]
        r_ids = p["tf_ref_ids"]
        exact = (a_ids == r_ids)
        if exact:
            exact_matches += 1
        a_txt = tok.decode([x for x in a_ids if x not in stop_ids])
        print(f"  {pid:16s} | n={n:2d} | Top-1 {100.0*t1/n:5.1f}% | Top-5 {100.0*t5/n:5.1f}% | KL {kl:.5f} | exact={exact}")
        print(f"    PT-BF16: {p['pt_gen_text'][:100]!r}")
        print(f"    {tag.upper():7s}: {a_txt[:100]!r}")
        per_prompt.append({"id": pid, "n": n, "top1": 100.0*t1/n, "top5": 100.0*t5/n, "kl": kl,
                           "exact": exact, "pt_text": p["pt_gen_text"], "alien_text": a_txt})

    agg_top1 = 100.0 * tot_top1 / tot_tok
    agg_top5 = 100.0 * tot_top5 / tot_tok
    agg_kl = tot_kl / tot_tok
    print(f"  AGGREGATE ({tag.upper()}, {tot_tok} TF tokens): Top-1={agg_top1:.2f}%, Top-5={agg_top5:.2f}%, "
          f"KL={agg_kl:.5f}, exact_greedy={exact_matches}/{len(spec['prompts'])}")
    summary = {"tag": tag, "tokens": tot_tok, "top1_pct": agg_top1, "top5_pct": agg_top5,
               "mean_kl": agg_kl, "exact_greedy": exact_matches, "num_prompts": len(spec["prompts"]),
               "prompts": per_prompt}
    write_compact_json(os.path.join(out_dir, f"quality_{tag}.json"), summary)


def bench_serve(ckpt_dir, out_json, steps, warmup):
    dev = torch.device("cuda:0")
    m = LlamaRef(ckpt_dir, dev)
    pre_rows = []
    dec_rows = []
    print(f"=== PyTorch {torch.__version__} Real 32L Llama-3.1-8B-Instruct Prefill & Decode ===")
    with torch.no_grad():
        # Long Prefill S = 1024, 2048, 4096, 8192
        for sl in [1024, 2048, 4096, 8192]:
            smax = sl + 16
            kc = [torch.zeros(1, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
            vc = [torch.zeros(1, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
            ids = torch.randint(0, m.V, (1, sl), device=dev)
            pos = torch.arange(sl, device=dev).unsqueeze(0)
            _ = m.forward_kv(ids, pos, kc, vc, None).argmax(-1).tolist()
            torch.cuda.synchronize()
            iters = 3 if sl >= 4096 else 5
            t0 = time.perf_counter()
            for _ in range(iters):
                _ = m.forward_kv(ids, pos, kc, vc, None).argmax(-1).tolist()
            torch.cuda.synchronize()
            ms = (time.perf_counter() - t0) * 1e3 / iters
            toks = sl / (ms / 1e3)
            free, total = torch.cuda.mem_get_info()
            peak = (total - free) / (1024 ** 3)
            print(f"  [pt-bf16] Prefill S={sl:4d} | TTFT {ms:7.2f} ms | {toks:8.1f} tok/s | peak {peak:.2f} GiB")
            pre_rows.append({"engine": "pt-bf16", "S": sl, "ttft_ms": ms, "prefill_tok_s": toks, "peak_gib": peak})
            del kc, vc
            torch.cuda.empty_cache()

        # High-Batch Decode B = 1, 16, 32, 64, 128, 256 @ S = 512 (CUDA Graph!)
        sl = 512
        for b in [1, 16, 32, 64, 128, 256]:
            smax = sl + steps + warmup + 2
            try:
                kc = [torch.zeros(b, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
                vc = [torch.zeros(b, m.KV, smax, m.HD, dtype=torch.bfloat16, device=dev) for _ in range(m.L)]
                tok = torch.randint(0, m.V, (b, 1), device=dev)
                pos_t = torch.full((b, 1), sl, device=dev, dtype=torch.long)
                mask = torch.full((b, 1, 1, smax), float("-inf"), device=dev, dtype=torch.bfloat16)
                mask[..., :sl + 1] = 0

                def step_fn():
                    return m.forward_kv(tok, pos_t, kc, vc, mask).argmax(-1)

                st = torch.cuda.Stream()
                st.wait_stream(torch.cuda.current_stream())
                with torch.cuda.stream(st):
                    for _ in range(2):
                        step_fn()
                torch.cuda.current_stream().wait_stream(st)
                g = torch.cuda.CUDAGraph()
                with torch.cuda.graph(g):
                    out_s = step_fn()
                for _ in range(warmup):
                    g.replay()
                    _ = out_s.tolist()
                torch.cuda.synchronize()
                t0 = time.perf_counter()
                for _ in range(steps):
                    g.replay()
                    _ = out_s.tolist()
                torch.cuda.synchronize()
                dec_s = time.perf_counter() - t0
                tpot = (dec_s * 1e3) / steps
                toks = (b * steps) / dec_s
                free, total = torch.cuda.mem_get_info()
                peak = (total - free) / (1024 ** 3)
                print(f"  [pt-bf16-graph] Decode B={b:3d} S={sl} | {toks:8.1f} tok/s | TPOT {tpot:6.2f} ms | peak {peak:.2f} GiB")
                dec_rows.append({"engine": "pt-bf16-graph", "B": b, "S": sl, "tok_s": toks, "tpot_ms": tpot, "peak_gib": peak})
                del g, out_s, kc, vc, mask
                torch.cuda.empty_cache()
            except torch.cuda.OutOfMemoryError:
                print(f"  [pt-bf16-graph] Decode B={b:3d} S={sl} | OOM")
                dec_rows.append({"engine": "pt-bf16-graph", "B": b, "S": sl, "status": "oom"})
                torch.cuda.empty_cache()

    if out_json:
        write_compact_json(out_json, {"prefill": pre_rows, "decode": dec_rows})


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ckpt", default="/tmp/llama3_1_8b_ckpt")
    ap.add_argument("--gemm", action="store_true")
    ap.add_argument("--prepare-quality", action="store_true")
    ap.add_argument("--score-quality", default="")
    ap.add_argument("--serve", action="store_true")
    ap.add_argument("--out-dir", default="/tmp/wave5_results/w8a8_eval")
    ap.add_argument("--json", default="")
    ap.add_argument("--steps", type=int, default=32)
    ap.add_argument("--warmup", type=int, default=6)
    args = ap.parse_args()
    if args.gemm:
        bench_gemm(args.json)
    if args.prepare_quality:
        prepare_quality_spec(args.ckpt, args.out_dir)
    if args.score_quality:
        score_quality(args.ckpt, args.out_dir, args.score_quality)
    if args.serve:
        bench_serve(args.ckpt, args.json, args.steps, args.warmup)


if __name__ == "__main__":
    main()
