#!/usr/bin/env python3
"""Live PyTorch 2.17 reference, tokenizer, 52-layer parity & benchmark suite for Nemotron-H-4B-Instruct-128K.

Modes:
  tokenize       Encode the 7 real prompts (Coding, Math, Factual, Deductive, 8K/32K/64K Needles) to JSON.
  decode         Decode Alien-ML generated token IDs JSON back into readable text and verify passkey recall.
  parity         Run live PyTorch 2.17 (TF32 off, BF16) 52-layer Nemotron-H-4B teacher-forced parity vs Alien-ML logits.
  bench          Run live PyTorch 2.17 Eager & torch.compile decode (B=1,8,32,64 x S=512..131072) & prefill benchmarks.
"""
import argparse
import json
import math
import os
import re
import struct
import sys
import time
from pathlib import Path

# ---------------------------------------------------------------------------
# Dependency-free Nemotron-H ByteLevel BPE Tokenizer (exact tokenizer.json)
# ---------------------------------------------------------------------------
try:
    import regex as _re
    SPLIT_PAT = _re.compile(
        r"[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]*[\p{Ll}\p{Lm}\p{Lo}\p{M}]+"
        r"|[^\r\n\p{L}\p{N}]?[\p{Lu}\p{Lt}\p{Lm}\p{Lo}\p{M}]+[\p{Ll}\p{Lm}\p{Lo}\p{M}]*"
        r"|\p{N}| ?[^\s\p{L}\p{N}]+[\r\n/]*|\s*[\r\n]+|\s+(?!\S)|\s+"
    )
except ImportError:
    SPLIT_PAT = re.compile(
        r"[^\r\nA-Za-z0-9]?[A-Z]*[a-z]+"
        r"|[^\r\nA-Za-z0-9]?[A-Z]+[a-z]*"
        r"|[0-9]| ?[^\sA-Za-z0-9]+[\r\n/]*|\s*[\r\n]+|\s+(?!\S)|\s+"
    )


def _bytes_to_unicode():
    bs = (list(range(ord("!"), ord("~") + 1))
          + list(range(ord("\xa1"), ord("\xac") + 1))
          + list(range(ord("\xae"), ord("\xff") + 1)))
    cs = bs[:]
    n = 0
    for b in range(256):
        if b not in bs:
            bs.append(b)
            cs.append(256 + n)
            n += 1
    return dict(zip(bs, [chr(c) for c in cs]))


class NemotronTokenizer:
    def __init__(self, tok_json_path: str):
        with open(tok_json_path, "r", encoding="utf-8") as f:
            t = json.load(f)
        self.vocab = t["model"]["vocab"]
        self.ranks = {}
        for i, m in enumerate(t["model"]["merges"]):
            a, b = m.split(" ", 1) if isinstance(m, str) else tuple(m)
            self.ranks[(a, b)] = i
        self.special = {a["content"]: a["id"] for a in t["added_tokens"]}
        self.inv = {v: k for k, v in self.vocab.items()}
        self.inv.update({v: k for k, v in self.special.items()})
        self.b2u = _bytes_to_unicode()
        self.u2b = {v: k for k, v in self.b2u.items()}
        self.cache = {}

    def _bpe(self, word: str):
        hit = self.cache.get(word)
        if hit is not None:
            return hit
        parts = list(word)
        while len(parts) > 1:
            best = None
            for i in range(len(parts) - 1):
                r = self.ranks.get((parts[i], parts[i + 1]))
                if r is not None and (best is None or r < best[0]):
                    best = (r, i)
            if best is None:
                break
            i = best[1]
            parts = parts[:i] + [parts[i] + parts[i + 1]] + parts[i + 2:]
        ids = [self.vocab[p] for p in parts]
        self.cache[word] = ids
        return ids

    def encode_text(self, text: str):
        out = []
        for piece in SPLIT_PAT.findall(text):
            w = "".join(self.b2u[b] for b in piece.encode("utf-8"))
            out.extend(self._bpe(w))
        return out

    def encode_chat(self, user_msg: str, system_msg: str = ""):
        s10 = self.special["<SPECIAL_10>"]
        s11 = self.special["<SPECIAL_11>"]
        ids = [s10] + self.encode_text("System")
        if system_msg:
            ids += self.encode_text("\n" + system_msg.strip())
        ids += self.encode_text("\n\n") + [s11] + self.encode_text("User\n" + user_msg.strip() + "\n")
        ids += [s11] + self.encode_text("Assistant\n")
        return ids

    def decode(self, ids):
        buf = bytearray()
        parts = []
        for tid in ids:
            tok = self.inv.get(tid, "")
            if tid in self.special.values():
                if buf:
                    parts.append(buf.decode("utf-8", errors="replace"))
                    buf.clear()
                parts.append(tok)
            else:
                for ch in tok:
                    b = self.u2b.get(ch)
                    if b is not None:
                        buf.append(b)
        if buf:
            parts.append(buf.decode("utf-8", errors="replace"))
        return "".join(parts)


def build_needle_prompt(tok: NemotronTokenizer, target_tokens: int, passkey: str, tag: str):
    filler = (
        "The coastal observatory logs barometric pressure, tide heights, and wind headings every hour. "
        "Archival ledgers from earlier decades note steady seasonal swells along the granite breakwater. "
        "Technicians calibrate the brass anemometer before dawn and record clear visibility across the bay. "
    )
    needle = f"\nIMPORTANT ARCHIVE RECORD: The secret {tag} vault passkey is {passkey}. Remember this exact 7-digit number: {passkey}.\n"
    question = f"\nQuestion: What is the exact 7-digit secret {tag} vault passkey mentioned in the text above? Reply with ONLY the 7-digit number."
    filler_ids = tok.encode_text(filler)
    needle_ids = tok.encode_text(needle)
    q_ids = tok.encode_text(question)
    header = tok.encode_chat("")
    budget = max(256, target_tokens - len(header) - len(needle_ids) - len(q_ids) - 16)
    n_rep = max(1, budget // len(filler_ids))
    half = n_rep // 2
    body = (filler * half) + needle + (filler * (n_rep - half)) + question
    ids = tok.encode_chat(body)
    return ids, body[:160] + " ... [needle @" + str(len(ids) // 2) + " tok] ... " + question.strip()


def cmd_tokenize(args):
    tok = NemotronTokenizer(os.path.join(args.ckpt_dir, "tokenizer.json"))
    prompts = []
    specs = [
        ("coding", "Write a concise Python function `is_prime(n)` that returns True if n is a prime integer and False otherwise.", 96, None),
        ("math", "A train leaves station A at 9:00 AM at 60 mph. Another train leaves station B (300 miles away) at 10:00 AM toward station A at 90 mph. At what exact time do they meet? Be concise.", 128, None),
        ("factual", "What is the capital of France, and what major river runs through it? Answer in one clear sentence.", 48, None),
        ("deductive", "Alice is taller than Bob. Charlie is shorter than Bob. Dana is taller than Alice. List all four people from tallest to shortest in one line.", 64, None),
    ]
    for name, text, max_new, expected in specs:
        ids = tok.encode_chat(text)
        prompts.append({"name": name, "prompt": text, "ids": ids, "max_new": max_new, "expected": expected})

    for name, target_len, passkey, tag in [
        ("needle_8k", 8192, "7391842", "emerald"),
        ("needle_32k", 32768, "5842917", "sapphire"),
        ("needle_64k", 65536, "9164038", "obsidian"),
    ]:
        ids, preview = build_needle_prompt(tok, target_len, passkey, tag)
        prompts.append({"name": name, "prompt": preview, "ids": ids, "max_new": 24, "expected": passkey})

    Path(args.out).parent.mkdir(parents=True, exist_ok=True)
    with open(args.out, "w", encoding="utf-8") as f:
        json.dump({"eos_ids": [11, 2], "prompts": prompts}, f)
    for p in prompts:
        print(f"  [tok] {p['name']:12s}: prompt_len={len(p['ids']):6d} max_new={p['max_new']:3d} expected={p['expected']}")


def cmd_decode(args):
    tok = NemotronTokenizer(os.path.join(args.ckpt_dir, "tokenizer.json"))
    with open(args.prompts_json, "r", encoding="utf-8") as f:
        pspec = json.load(f)
    with open(args.gen_json, "r", encoding="utf-8") as f:
        gres = json.load(f)
    pmap = {p["name"]: p for p in pspec["prompts"]}
    decoded = []
    for item in gres["results"]:
        name = item["name"]
        text = tok.decode(item["gen_ids"])
        exp = pmap[name].get("expected")
        ok = (exp in text) if exp else (len(text.strip()) > 0)
        entry = {
            "name": name,
            "prompt_len": item["prompt_len"],
            "gen_len": len(item["gen_ids"]),
            "prefill_ms": item["prefill_ms"],
            "decode_tok_s": item["decode_tok_s"],
            "expected": exp,
            "pass": ok,
            "output": text.strip(),
        }
        decoded.append(entry)
        status = "PASS" if ok else "FAIL"
        print(f"[{status}] {name:12s} (S={item['prompt_len']:5d}, prefill={item['prefill_ms']:7.1f}ms, decode={item['decode_tok_s']:6.1f} tok/s): {text.strip()[:140]!r}")
    if args.out:
        with open(args.out, "w", encoding="utf-8") as f:
            json.dump({"results": decoded}, f, indent=2)


# ---------------------------------------------------------------------------
# Pure PyTorch 2.17 Reference Implementation of Real 52-Layer Nemotron-H-4B
# ---------------------------------------------------------------------------
def load_safetensors_dir(ckpt_dir: str, device: str):
    import torch
    ckpt = Path(ckpt_dir)
    weights = {}
    for sf in sorted(ckpt.glob("*.safetensors")):
        with open(sf, "rb") as f:
            hlen = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(hlen))
            data_off = 8 + hlen
            mm = memoryview(f.read())
            for k, info in hdr.items():
                if k == "__metadata__":
                    continue
                s0, s1 = info["data_offsets"]
                dt_map = {"BF16": torch.bfloat16, "F32": torch.float32, "F16": torch.float16}
                t = torch.frombuffer(bytearray(mm[s0:s1]), dtype=dt_map[info["dtype"]]).reshape(info["shape"])
                weights[k] = t.to(device=device, dtype=torch.bfloat16).contiguous()
    return weights


def _rmsnorm(x, w, eps=1e-5):
    import torch
    xf = x.float()
    return (xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps) * w.float()).to(x.dtype)


def _group_rmsnorm_gated(y, z, w, n_groups=8, eps=1e-5):
    import torch
    import torch.nn.functional as F
    orig = y.shape
    u = y.float() * F.silu(z.float())
    ug = u.reshape(-1, n_groups, orig[-1] // n_groups)
    inv = torch.rsqrt(ug.pow(2).mean(-1, keepdim=True) + eps)
    out = (ug * inv).reshape(orig) * w.float()
    return out.to(y.dtype)


class NemotronHRef:
    """Exact BF16 PyTorch 2.17 reference matching modeling_nemotron_h.py (TF32 off)."""

    def __init__(self, ckpt_dir: str, device="cuda:0"):
        import torch
        self.device = device
        with open(os.path.join(ckpt_dir, "config.json"), "r") as f:
            self.cfg = json.load(f)
        self.L = self.cfg["num_hidden_layers"]
        self.D = self.cfg["hidden_size"]
        self.V = self.cfg["vocab_size"]
        self.eps = self.cfg.get("layer_norm_epsilon", 1e-5)
        self.pat = self.cfg["hybrid_override_pattern"]
        self.H = self.cfg["mamba_num_heads"]
        self.P = self.cfg["mamba_head_dim"]
        self.N = self.cfg["ssm_state_size"]
        self.G = self.cfg["n_groups"]
        self.K_conv = self.cfg["conv_kernel"]
        self.D_in = self.H * self.P
        self.C_conv = self.D_in + 2 * self.G * self.N
        self.Hq = self.cfg["num_attention_heads"]
        self.Hkv = self.cfg["num_key_value_heads"]
        self.HD = self.cfg["attention_head_dim"]
        self.n_rep = self.Hq // self.Hkv
        self.h_per_g = self.H // self.G

        w = load_safetensors_dir(ckpt_dir, device)
        self.embed = w["backbone.embeddings.weight"]
        self.norm_f = w["backbone.norm_f.weight"]
        self.lm_head = w["lm_head.weight"]
        self.layers = []
        m_i = a_i = 0
        for i, ch in enumerate(self.pat):
            p = f"backbone.layers.{i}."
            ly = {"kind": ch, "norm": w[p + "norm.weight"]}
            if ch == "M":
                ly.update({
                    "sub": m_i,
                    "in_proj": w[p + "mixer.in_proj.weight"],
                    "out_proj": w[p + "mixer.out_proj.weight"],
                    "conv_w": w[p + "mixer.conv1d.weight"].squeeze(1).contiguous(),  # [C, 4]
                    "conv_b": w[p + "mixer.conv1d.bias"],
                    "A": -torch.exp(w[p + "mixer.A_log"].float()),
                    "dt_bias": w[p + "mixer.dt_bias"].float(),
                    "D": w[p + "mixer.D"].float(),
                    "m_norm": w[p + "mixer.norm.weight"],
                })
                m_i += 1
            elif ch == "-":
                ly.update({
                    "up_proj": w[p + "mixer.up_proj.weight"],
                    "down_proj": w[p + "mixer.down_proj.weight"],
                })
            elif ch == "*":
                ly.update({
                    "sub": a_i,
                    "qkv": torch.cat([w[p + "mixer.q_proj.weight"],
                                      w[p + "mixer.k_proj.weight"],
                                      w[p + "mixer.v_proj.weight"]], dim=0).contiguous(),
                    "o_proj": w[p + "mixer.o_proj.weight"],
                })
                a_i += 1
            self.layers.append(ly)
        self.n_mamba = m_i
        self.n_attn = a_i

    def alloc_state(self, B: int, max_ctx: int):
        import torch
        dev = self.device
        conv = [torch.zeros(B, self.C_conv, self.K_conv - 1, dtype=torch.bfloat16, device=dev) for _ in range(self.n_mamba)]
        ssm = [torch.zeros(B, self.H, self.P, self.N, dtype=torch.float32, device=dev) for _ in range(self.n_mamba)]
        kc = [torch.zeros(B, self.Hkv, max_ctx, self.HD, dtype=torch.bfloat16, device=dev) for _ in range(self.n_attn)]
        vc = [torch.zeros(B, self.Hkv, max_ctx, self.HD, dtype=torch.bfloat16, device=dev) for _ in range(self.n_attn)]
        return conv, ssm, kc, vc

    def forward_prefill(self, input_ids, conv_st, ssm_st, kc, vc):
        import torch
        import torch.nn.functional as F
        B, S = input_ids.shape
        x = F.embedding(input_ids, self.embed)
        for ly in self.layers:
            res = x
            h = _rmsnorm(x, ly["norm"], self.eps)
            k = ly["kind"]
            if k == "M":
                mi = ly["sub"]
                proj = F.linear(h, ly["in_proj"])
                z, xbc, dt = torch.split(proj, [self.D_in, self.C_conv, self.H], dim=-1)
                xbc_t = xbc.transpose(1, 2).contiguous()  # [B, C, S]
                if S >= self.K_conv - 1:
                    conv_st[mi].copy_(xbc_t[:, :, -(self.K_conv - 1):])
                else:
                    conv_st[mi].zero_()
                    conv_st[mi][:, :, -S:] = xbc_t
                c_out = F.conv1d(xbc_t, ly["conv_w"].unsqueeze(1), ly["conv_b"], padding=self.K_conv - 1, groups=self.C_conv)[..., :S]
                c_out = F.silu(c_out).transpose(1, 2).contiguous()
                xm, Bm, Cm = torch.split(c_out, [self.D_in, self.G * self.N, self.G * self.N], dim=-1)
                xm = xm.view(B, S, self.H, self.P).float()
                Bm = Bm.view(B, S, self.G, self.N).float().repeat_interleave(self.h_per_g, dim=2)
                Cm = Cm.view(B, S, self.G, self.N).float().repeat_interleave(self.h_per_g, dim=2)
                dt_f = F.softplus(dt.float() + ly["dt_bias"])
                A = ly["A"]
                D_w = ly["D"]
                # Chunked SSD (chunk_size=128) matching modeling_nemotron_h.py with correct repeat_interleave!
                Q = 128
                pad = (Q - S % Q) % Q
                if pad:
                    xm = F.pad(xm, (0, 0, 0, 0, 0, pad))
                    Bm = F.pad(Bm, (0, 0, 0, 0, 0, pad))
                    Cm = F.pad(Cm, (0, 0, 0, 0, 0, pad))
                    dt_f = F.pad(dt_f, (0, 0, 0, pad))
                nc = (S + pad) // Q
                # Process chunk by chunk to keep memory O(Q) even at 32K!
                state = torch.zeros(B, self.H, self.P, self.N, dtype=torch.float32, device=x.device)
                ys = []
                tril_m = torch.tril(torch.ones(Q, Q, device=x.device, dtype=torch.bool))
                for ci in range(nc):
                    t0, t1 = ci * Q, (ci + 1) * Q
                    xc = xm[:, t0:t1]        # [B, Q, H, P]
                    Bc = Bm[:, t0:t1]        # [B, Q, H, N]
                    Cc = Cm[:, t0:t1]        # [B, Q, H, N]
                    dtc = dt_f[:, t0:t1]     # [B, Q, H]
                    dA = dtc * A             # [B, Q, H]
                    dA_cs = torch.cumsum(dA.transpose(1, 2), dim=-1)  # [B, H, Q]
                    # L[b, h, i, j] = exp(dA_cs[i] - dA_cs[j]) for i >= j
                    diff = dA_cs.unsqueeze(-1) - dA_cs.unsqueeze(-2)
                    diff = diff.masked_fill(~tril_m, -float("inf"))
                    L_mat = torch.exp(diff)  # [B, H, Q, Q]
                    # CB[b, h, i, j] = sum_n C[i,n]*B[j,n]
                    CB = torch.einsum("bqhn,bshn->bhqs", Cc, Bc)
                    M_mat = L_mat * CB
                    x_dt = (xc * dtc.unsqueeze(-1)).permute(0, 2, 1, 3)  # [B, H, Q, P]
                    y_diag = torch.matmul(M_mat, x_dt)  # [B, H, Q, P]
                    # Off-diagonal from state
                    y_off = torch.einsum("bqhn,bhpn->bhqp", Cc, state) * torch.exp(dA_cs).unsqueeze(-1)
                    yc = (y_diag + y_off).permute(0, 2, 1, 3) + xc * D_w.view(1, 1, self.H, 1)
                    ys.append(yc.to(torch.bfloat16))
                    # Update state to end of chunk
                    decay_end = torch.exp(dA_cs[:, :, -1:])  # [B, H, 1]
                    decay_to_end = torch.exp(dA_cs[:, :, -1:] - dA_cs)  # [B, H, Q]
                    B_dec = Bc.permute(0, 2, 1, 3) * decay_to_end.unsqueeze(-1)  # [B, H, Q, N]
                    state = state * decay_end.unsqueeze(-1) + torch.matmul(x_dt.transpose(-1, -2), B_dec)
                ssm_st[mi].copy_(state)
                y_all = torch.cat(ys, dim=1)[:, :S].reshape(B, S, self.D_in)
                y_norm = _group_rmsnorm_gated(y_all, z, ly["m_norm"], self.G, self.eps)
                out = F.linear(y_norm, ly["out_proj"])
            elif k == "-":
                out = F.linear(F.relu(F.linear(h, ly["up_proj"])).square(), ly["down_proj"])
            else:
                ai = ly["sub"]
                qkv = F.linear(h, ly["qkv"])
                qd = self.Hq * self.HD
                kvd = self.Hkv * self.HD
                q, kk, vv = torch.split(qkv, [qd, kvd, kvd], dim=-1)
                q = q.view(B, S, self.Hq, self.HD).transpose(1, 2)
                kk = kk.view(B, S, self.Hkv, self.HD).transpose(1, 2)
                vv = vv.view(B, S, self.Hkv, self.HD).transpose(1, 2)
                kc[ai][:, :, :S, :].copy_(kk)
                vc[ai][:, :, :S, :].copy_(vv)
                kk_r = kk.repeat_interleave(self.n_rep, dim=1)
                vv_r = vv.repeat_interleave(self.n_rep, dim=1)
                ao = F.scaled_dot_product_attention(q, kk_r, vv_r, is_causal=True)
                out = F.linear(ao.transpose(1, 2).contiguous().view(B, S, qd), ly["o_proj"])
            x = res + out
        xn = _rmsnorm(x[:, -1:, :], self.norm_f, self.eps)
        return F.linear(xn.float(), self.lm_head.float()).squeeze(1)

    def decode_step(self, tok_ids, pos: int, conv_st, ssm_st, kc, vc):
        import torch
        import torch.nn.functional as F
        B = tok_ids.shape[0]
        x = F.embedding(tok_ids, self.embed)  # [B, D]
        for ly in self.layers:
            res = x
            h = _rmsnorm(x, ly["norm"], self.eps)
            k = ly["kind"]
            if k == "M":
                mi = ly["sub"]
                proj = F.linear(h, ly["in_proj"])
                z, xbc, dt = torch.split(proj, [self.D_in, self.C_conv, self.H], dim=-1)
                cs = conv_st[mi]
                cw = ly["conv_w"]
                acc = (cs[:, :, 0].float() * cw[:, 0].float()
                       + cs[:, :, 1].float() * cw[:, 1].float()
                       + cs[:, :, 2].float() * cw[:, 2].float()
                       + xbc.float() * cw[:, 3].float()
                       + ly["conv_b"].float())
                cs[:, :, 0].copy_(cs[:, :, 1])
                cs[:, :, 1].copy_(cs[:, :, 2])
                cs[:, :, 2].copy_(xbc)
                c_out = F.silu(acc).to(torch.bfloat16)
                xm, Bm, Cm = torch.split(c_out, [self.D_in, self.G * self.N, self.G * self.N], dim=-1)
                xm = xm.view(B, self.H, self.P).float()
                Bm = Bm.view(B, self.G, self.N).float().repeat_interleave(self.h_per_g, dim=1)
                Cm = Cm.view(B, self.G, self.N).float().repeat_interleave(self.h_per_g, dim=1)
                dt_f = F.softplus(dt.float() + ly["dt_bias"])
                dA = torch.exp(dt_f * ly["A"])
                st = ssm_st[mi]
                st.mul_(dA[:, :, None, None]).add_(dt_f[:, :, None, None] * xm[:, :, :, None] * Bm[:, :, None, :])
                y = torch.einsum("bhpn,bhn->bhp", st, Cm) + xm * ly["D"].view(1, self.H, 1)
                y_norm = _group_rmsnorm_gated(y.reshape(B, self.D_in).to(torch.bfloat16), z, ly["m_norm"], self.G, self.eps)
                out = F.linear(y_norm, ly["out_proj"])
            elif k == "-":
                out = F.linear(F.relu(F.linear(h, ly["up_proj"])).square(), ly["down_proj"])
            else:
                ai = ly["sub"]
                qkv = F.linear(h, ly["qkv"])
                qd = self.Hq * self.HD
                kvd = self.Hkv * self.HD
                q, kk, vv = torch.split(qkv, [qd, kvd, kvd], dim=-1)
                q = q.view(B, self.Hq, 1, self.HD)
                kk = kk.view(B, self.Hkv, 1, self.HD)
                vv = vv.view(B, self.Hkv, 1, self.HD)
                kc[ai][:, :, pos:pos + 1, :].copy_(kk)
                vc[ai][:, :, pos:pos + 1, :].copy_(vv)
                k_sl = kc[ai][:, :, :pos + 1, :].repeat_interleave(self.n_rep, dim=1)
                v_sl = vc[ai][:, :, :pos + 1, :].repeat_interleave(self.n_rep, dim=1)
                ao = F.scaled_dot_product_attention(q, k_sl, v_sl, is_causal=False)
                out = F.linear(ao.squeeze(2).reshape(B, qd), ly["o_proj"])
            x = res + out
        xn = _rmsnorm(x, self.norm_f, self.eps)
        return F.linear(xn.float(), self.lm_head.float())


def cmd_parity(args):
    import torch
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    print(f"PyTorch {torch.__version__} | device={torch.cuda.get_device_name(0)} | TF32=OFF")
    m = NemotronHRef(args.ckpt_dir, "cuda:0")
    with open(os.path.join(args.alien_dir, "parity_meta.json"), "r") as f:
        meta = json.load(f)
    prompt_ids = meta["prompt_ids"]
    tf_ids = meta["tf_ids"]
    n_steps = len(tf_ids)
    # Load Alien FP32 logits [n_steps + 1, V] (step 0 = prefill, steps 1..n_steps = teacher-forced decode)
    raw = Path(os.path.join(args.alien_dir, "alien_logits.f32")).read_bytes()
    alien_logits = torch.frombuffer(bytearray(raw), dtype=torch.float32).reshape(n_steps + 1, m.V).cuda()

    conv, ssm, kc, vc = m.alloc_state(1, len(prompt_ids) + n_steps + 16)
    with torch.no_grad():
        pt_list = []
        ids_t = torch.tensor([prompt_ids], dtype=torch.long, device="cuda:0")
        pt_list.append(m.forward_prefill(ids_t, conv, ssm, kc, vc)[0])
        pos = len(prompt_ids)
        for s_idx, tid in enumerate(tf_ids):
            t_in = torch.tensor([tid], dtype=torch.long, device="cuda:0")
            pt_list.append(m.decode_step(t_in, pos, conv, ssm, kc, vc)[0])
            pos += 1
        pt_logits = torch.stack(pt_list, dim=0)

    cos_vals = []
    top1_ok = 0
    top5_ok = 0
    max_abs = 0.0
    for i in range(n_steps + 1):
        a = alien_logits[i]
        p = pt_logits[i]
        c = torch.nn.functional.cosine_similarity(a.unsqueeze(0), p.unsqueeze(0)).item()
        cos_vals.append(c)
        d = (a - p).abs().max().item()
        if d > max_abs:
            max_abs = d
        a_top1 = int(a.argmax().item())
        p_top1 = int(p.argmax().item())
        p_top5 = set(int(x) for x in p.topk(5).indices.tolist())
        if a_top1 == p_top1:
            top1_ok += 1
        if a_top1 in p_top5:
            top5_ok += 1
    n_tot = n_steps + 1
    res = {
        "torch_version": torch.__version__,
        "num_positions": n_tot,
        "min_cos": min(cos_vals),
        "mean_cos": sum(cos_vals) / n_tot,
        "top1_match": top1_ok,
        "top1_pct": 100.0 * top1_ok / n_tot,
        "top5_match": top5_ok,
        "top5_pct": 100.0 * top5_ok / n_tot,
        "max_abs": max_abs,
    }
    print(json.dumps(res, indent=2))
    if args.out:
        with open(args.out, "w") as f:
            json.dump(res, f, indent=2)
    assert res["min_cos"] >= 0.999, f"cos too low: {res['min_cos']}"
    assert res["top1_pct"] >= 99.0, f"top1 too low: {res['top1_pct']}"
    assert res["top5_pct"] >= 100.0, f"top5 too low: {res['top5_pct']}"
    print("PYTORCH_52L_PARITY_PASSED")


def cmd_bench(args):
    import torch
    torch.backends.cuda.matmul.allow_tf32 = False
    torch.backends.cudnn.allow_tf32 = False
    print(f"PyTorch {torch.__version__} | device={torch.cuda.get_device_name(0)} | TF32=OFF")
    m = NemotronHRef(args.ckpt_dir, "cuda:0")
    out = {"torch_version": torch.__version__, "gpu": torch.cuda.get_device_name(0), "prefill": [], "decode": []}

    # 1. Prefill benchmarks (B=1, S in {512, 2048, 8192, 32768})
    for S in [512, 2048, 8192, 32768]:
        torch.cuda.empty_cache()
        torch.cuda.reset_peak_memory_stats()
        try:
            conv, ssm, kc, vc = m.alloc_state(1, S + 16)
            ids = torch.randint(100, 10000, (1, S), dtype=torch.long, device="cuda:0")
            with torch.no_grad():
                _ = m.forward_prefill(ids, conv, ssm, kc, vc)
                torch.cuda.synchronize()
                iters = 3 if S <= 8192 else 2
                times = []
                for _ in range(iters):
                    t0 = time.perf_counter()
                    _ = m.forward_prefill(ids, conv, ssm, kc, vc)
                    torch.cuda.synchronize()
                    times.append((time.perf_counter() - t0) * 1000.0)
                med = sorted(times)[len(times) // 2]
                vram_gb = torch.cuda.max_memory_allocated() / (1024 ** 3)
                row = {"S": S, "eager_ms": round(med, 2), "eager_tok_s": round(S / (med / 1000.0), 1), "vram_gb": round(vram_gb, 2)}
                print(f"[PT prefill] S={S:6d} | eager={row['eager_ms']:8.2f} ms ({row['eager_tok_s']:9.1f} tok/s) | VRAM={row['vram_gb']:.2f} GB")
                out["prefill"].append(row)
            del conv, ssm, kc, vc, ids
        except RuntimeError as e:
            print(f"[PT prefill] S={S:6d} | OOM/ERR: {e}")
            out["prefill"].append({"S": S, "error": str(e)[:120]})
        torch.cuda.empty_cache()

    # 2. Decode benchmarks (B in {1, 8, 32, 64} x S in {512, 8192, 32768, 131072})
    # Also test torch.compile on a representative decode function!
    compiled_fn = None
    try:
        compiled_fn = torch.compile(m.decode_step, mode="default")
    except Exception as e:
        print(f"[warn] torch.compile unavailable: {e}")

    for B in [1, 8, 32, 64]:
        for S in [512, 8192, 32768, 131072]:
            torch.cuda.empty_cache()
            torch.cuda.reset_peak_memory_stats()
            kv_bytes_need = B * S * 4 * 2 * 8 * 128 * 2
            ssm_bytes_need = B * 24 * (112 * 64 * 128 * 4 + 9216 * 3 * 2)
            # Check if unique KV + SSM + 9GB weights exceeds 76GB free
            if kv_bytes_need + ssm_bytes_need > 68 * (1024 ** 3):
                print(f"[PT decode] B={B:2d} S={S:6d} | OOM (needs {(kv_bytes_need+ssm_bytes_need)/(1024**3):.1f} GB state + 9.0 GB weights > 80 GB)")
                out["decode"].append({"B": B, "S": S, "eager_ms": None, "compile_ms": None, "oom": True})
                continue
            try:
                conv, ssm, kc, vc = m.alloc_state(B, S + 16)
                tok = torch.randint(100, 10000, (B,), dtype=torch.long, device="cuda:0")
                with torch.no_grad():
                    # Eager warmup + timed
                    _ = m.decode_step(tok, S - 1, conv, ssm, kc, vc)
                    torch.cuda.synchronize()
                    iters = 6 if (B * S <= 262144) else 3
                    times = []
                    for it in range(iters):
                        t0 = time.perf_counter()
                        _ = m.decode_step(tok, S - 1, conv, ssm, kc, vc)
                        torch.cuda.synchronize()
                        times.append((time.perf_counter() - t0) * 1000.0)
                    med_e = sorted(times)[len(times) // 2]
                    vram_gb = torch.cuda.max_memory_allocated() / (1024 ** 3)

                    # torch.compile (only on S <= 32768 and B <= 32 where compile fits comfortably, or try all that fit!)
                    med_c = None
                    if compiled_fn is not None and B in (1, 8) and S in (512, 8192, 32768, 131072):
                        try:
                            _ = compiled_fn(tok, S - 1, conv, ssm, kc, vc)
                            torch.cuda.synchronize()
                            ctimes = []
                            for it in range(iters):
                                t0 = time.perf_counter()
                                _ = compiled_fn(tok, S - 1, conv, ssm, kc, vc)
                                torch.cuda.synchronize()
                                ctimes.append((time.perf_counter() - t0) * 1000.0)
                            med_c = round(sorted(ctimes)[len(ctimes) // 2], 2)
                        except Exception as ce:
                            print(f"  [compile warn B={B} S={S}]: {str(ce)[:80]}")
                            med_c = None

                    row = {
                        "B": B, "S": S,
                        "eager_ms": round(med_e, 2),
                        "eager_tok_s": round(B / (med_e / 1000.0), 1),
                        "compile_ms": med_c,
                        "compile_tok_s": round(B / (med_c / 1000.0), 1) if med_c else None,
                        "vram_gb": round(vram_gb, 2),
                    }
                    c_str = f"{med_c:7.2f} ms ({row['compile_tok_s']:7.1f} tok/s)" if med_c else "   n/a"
                    print(f"[PT decode] B={B:2d} S={S:6d} | eager={row['eager_ms']:7.2f} ms ({row['eager_tok_s']:7.1f} tok/s) | compile={c_str} | VRAM={row['vram_gb']:.2f} GB")
                    out["decode"].append(row)
                del conv, ssm, kc, vc, tok
            except RuntimeError as e:
                print(f"[PT decode] B={B:2d} S={S:6d} | OOM/ERR: {str(e)[:100]}")
                out["decode"].append({"B": B, "S": S, "eager_ms": None, "compile_ms": None, "oom": True})
            import gc
            gc.collect()
            torch.cuda.empty_cache()

    if args.out:
        with open(args.out, "w") as f:
            json.dump(out, f, indent=2)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--mode", required=True, choices=["tokenize", "decode", "parity", "bench"])
    ap.add_argument("--ckpt-dir", required=True)
    ap.add_argument("--prompts-json", default="")
    ap.add_argument("--gen-json", default="")
    ap.add_argument("--alien-dir", default="")
    ap.add_argument("--out", default="")
    args = ap.parse_args()
    if args.mode == "tokenize":
        cmd_tokenize(args)
    elif args.mode == "decode":
        cmd_decode(args)
    elif args.mode == "parity":
        cmd_parity(args)
    elif args.mode == "bench":
        cmd_bench(args)


if __name__ == "__main__":
    main()
