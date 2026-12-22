#!/usr/bin/env python3
"""Live PyTorch 2.17 BF16 OpenAI-compatible HTTP/1.1 + SSE baseline server for Workload A comparison.

Serves the exact same HuggingFace Llama-3.1-8B-Instruct safetensors checkpoint on A100 80GB using:
  - Pure PyTorch BF16 weights + F.scaled_dot_product_attention(..., enable_gqa=True)
  - Llama-3.1 RoPE frequency scaling + pre-allocated per-slot BF16 KV cache
  - Dynamic continuous batching loop (batched decode across all active HTTP clients)
  - Pure-stdlib asyncio HTTP/1.1 + chunked SSE streaming (/v1/chat/completions, /health, /v1/models)
"""
import argparse
import asyncio
import glob
import json
import math
import os
import queue
import struct
import sys
import threading
import time

import torch
import torch.nn.functional as F

sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "llama3"))
from llama3_tokenize import Tok  # noqa: E402


def load_safetensors_dir(ckpt_dir, dev):
    weights = {}
    for path in sorted(glob.glob(os.path.join(ckpt_dir, "*.safetensors"))):
        with open(path, "rb") as f:
            hlen = struct.unpack("<Q", f.read(8))[0]
            hdr = json.loads(f.read(hlen).decode("utf-8"))
            base = 8 + hlen
            for name, meta in hdr.items():
                if name == "__metadata__":
                    continue
                off0, off1 = meta["data_offsets"]
                f.seek(base + off0)
                raw = f.read(off1 - off0)
                dt = {"BF16": torch.bfloat16, "F16": torch.float16, "F32": torch.float32}[meta["dtype"]]
                t = torch.frombuffer(bytearray(raw), dtype=dt).reshape(meta["shape"]).to(dev, dtype=torch.bfloat16)
                weights[name] = t
    return weights


def build_rope_tables(cfg, max_ctx, dev):
    hd = cfg.get("head_dim", cfg["hidden_size"] // cfg["num_attention_heads"])
    theta = float(cfg.get("rope_theta", 500000.0))
    inv_freq = 1.0 / (theta ** (torch.arange(0, hd, 2, dtype=torch.float32, device=dev) / hd))
    rs = cfg.get("rope_scaling") or {}
    if rs.get("rope_type") == "llama3":
        factor = float(rs.get("factor", 8.0))
        low_f = float(rs.get("low_freq_factor", 1.0))
        high_f = float(rs.get("high_freq_factor", 4.0))
        orig = float(rs.get("original_max_position_embeddings", 8192.0))
        wavelen = 2.0 * math.pi / inv_freq
        low_w = orig / low_f
        high_w = orig / high_f
        scaled = torch.where(wavelen > low_w, inv_freq / factor, inv_freq)
        smooth = (orig / wavelen - low_f) / (high_f - low_f)
        mid = (1.0 - smooth) * (inv_freq / factor) + smooth * inv_freq
        inv_freq = torch.where((wavelen >= high_w) & (wavelen <= low_w), mid, scaled)
    pos = torch.arange(max_ctx, dtype=torch.float32, device=dev)
    freqs = torch.outer(pos, inv_freq)
    cos = torch.cat([freqs.cos(), freqs.cos()], dim=-1).to(torch.bfloat16)
    sin = torch.cat([freqs.sin(), freqs.sin()], dim=-1).to(torch.bfloat16)
    return cos, sin


def rms_norm(x, w, eps):
    xf = x.float()
    return (xf * torch.rsqrt(xf.pow(2).mean(-1, keepdim=True) + eps)).to(torch.bfloat16) * w


def apply_rope(x, cos, sin):
    # x: [B, H, T, D], cos/sin: [B, 1, T, D]
    half = x.shape[-1] // 2
    x1, x2 = x[..., :half], x[..., half:]
    return x * cos + torch.cat([-x2, x1], dim=-1) * sin


class PtLlamaEngine:
    def __init__(self, ckpt_dir, max_seqs=64, max_ctx=1024):
        self.dev = torch.device("cuda:0")
        self.cfg = json.load(open(os.path.join(ckpt_dir, "config.json"), encoding="utf-8"))
        self.tok = Tok(os.path.join(ckpt_dir, "tokenizer.json"))
        self.eos_ids = {self.tok.special.get("<|eot_id|>", 128009), self.tok.special.get("<|end_of_text|>", 128001)}
        self.nl = int(self.cfg["num_hidden_layers"])
        self.dim = int(self.cfg["hidden_size"])
        self.nh = int(self.cfg["num_attention_heads"])
        self.nkv = int(self.cfg["num_key_value_heads"])
        self.hd = int(self.cfg.get("head_dim", self.dim // self.nh))
        self.eps = float(self.cfg.get("rms_norm_eps", 1e-5))
        self.max_seqs = max_seqs
        self.max_ctx = max_ctx

        t0 = time.perf_counter()
        w = load_safetensors_dir(ckpt_dir, self.dev)
        self.embed = w["model.embed_tokens.weight"]
        self.fnorm = w["model.norm.weight"]
        self.lm_head = self.embed if self.cfg.get("tie_word_embeddings") else w["lm_head.weight"]
        self.layers = []
        for l in range(self.nl):
            p = f"model.layers.{l}."
            self.layers.append({
                "in_norm": w[p + "input_layernorm.weight"],
                "post_norm": w[p + "post_attention_layernorm.weight"],
                "wq": w[p + "self_attn.q_proj.weight"],
                "wk": w[p + "self_attn.k_proj.weight"],
                "wv": w[p + "self_attn.v_proj.weight"],
                "wo": w[p + "self_attn.o_proj.weight"],
                "wg": w[p + "mlp.gate_proj.weight"],
                "wu": w[p + "mlp.up_proj.weight"],
                "wd": w[p + "mlp.down_proj.weight"],
            })
        del w
        self.cos, self.sin = build_rope_tables(self.cfg, max_ctx, self.dev)
        self.k_cache = [
            torch.zeros((max_seqs, self.nkv, max_ctx, self.hd), dtype=torch.bfloat16, device=self.dev)
            for _ in range(self.nl)
        ]
        self.v_cache = [
            torch.zeros((max_seqs, self.nkv, max_ctx, self.hd), dtype=torch.bfloat16, device=self.dev)
            for _ in range(self.nl)
        ]
        torch.cuda.synchronize()
        self.load_ms = (time.perf_counter() - t0) * 1000.0

    @torch.inference_mode()
    def prefill_one(self, slot, prompt_ids):
        tlen = len(prompt_ids)
        ids = torch.tensor([prompt_ids], dtype=torch.long, device=self.dev)
        h = F.embedding(ids, self.embed)
        c = self.cos[:tlen].unsqueeze(0).unsqueeze(0)
        s = self.sin[:tlen].unsqueeze(0).unsqueeze(0)
        for l, ly in enumerate(self.layers):
            xn = rms_norm(h, ly["in_norm"], self.eps)
            q = F.linear(xn, ly["wq"]).view(1, tlen, self.nh, self.hd).transpose(1, 2)
            k = F.linear(xn, ly["wk"]).view(1, tlen, self.nkv, self.hd).transpose(1, 2)
            v = F.linear(xn, ly["wv"]).view(1, tlen, self.nkv, self.hd).transpose(1, 2)
            q = apply_rope(q, c, s)
            k = apply_rope(k, c, s)
            self.k_cache[l][slot, :, :tlen, :] = k[0]
            self.v_cache[l][slot, :, :tlen, :] = v[0]
            att = F.scaled_dot_product_attention(q, k, v, is_causal=True, enable_gqa=True)
            att = att.transpose(1, 2).contiguous().view(1, tlen, self.nh * self.hd)
            h = h + F.linear(att, ly["wo"])
            xn2 = rms_norm(h, ly["post_norm"], self.eps)
            h = h + F.linear(F.silu(F.linear(xn2, ly["wg"])) * F.linear(xn2, ly["wu"]), ly["wd"])
        xl = rms_norm(h[:, -1:, :], self.fnorm, self.eps)
        logits = F.linear(xl, self.lm_head)
        return int(logits.argmax(dim=-1).item())

    @torch.inference_mode()
    def decode_batch(self, slots, last_toks, pos_list):
        b = len(slots)
        s_idx = torch.tensor(slots, dtype=torch.long, device=self.dev)
        p_idx = torch.tensor(pos_list, dtype=torch.long, device=self.dev)
        max_len = max(pos_list) + 1
        ids = torch.tensor(last_toks, dtype=torch.long, device=self.dev).unsqueeze(1)
        h = F.embedding(ids, self.embed)
        c = self.cos[p_idx].unsqueeze(1).unsqueeze(1)
        s = self.sin[p_idx].unsqueeze(1).unsqueeze(1)
        # Per-row causal mask over [0, max_len)
        ar = torch.arange(max_len, device=self.dev).unsqueeze(0)
        attn_mask = (ar <= p_idx.unsqueeze(1)).unsqueeze(1).unsqueeze(2)  # [B, 1, 1, max_len]
        for l, ly in enumerate(self.layers):
            xn = rms_norm(h, ly["in_norm"], self.eps)
            q = F.linear(xn, ly["wq"]).view(b, 1, self.nh, self.hd).transpose(1, 2)
            k = F.linear(xn, ly["wk"]).view(b, 1, self.nkv, self.hd).transpose(1, 2)
            v = F.linear(xn, ly["wv"]).view(b, 1, self.nkv, self.hd).transpose(1, 2)
            q = apply_rope(q, c, s)
            k = apply_rope(k, c, s)
            self.k_cache[l][s_idx, :, p_idx, :] = k[:, :, 0, :]
            self.v_cache[l][s_idx, :, p_idx, :] = v[:, :, 0, :]
            kc = self.k_cache[l][s_idx, :, :max_len, :]
            vc = self.v_cache[l][s_idx, :, :max_len, :]
            att = F.scaled_dot_product_attention(q, kc, vc, attn_mask=attn_mask, enable_gqa=True)
            att = att.transpose(1, 2).contiguous().view(b, 1, self.nh * self.hd)
            h = h + F.linear(att, ly["wo"])
            xn2 = rms_norm(h, ly["post_norm"], self.eps)
            h = h + F.linear(F.silu(F.linear(xn2, ly["wg"])) * F.linear(xn2, ly["wu"]), ly["wd"])
        xl = rms_norm(h, self.fnorm, self.eps)
        logits = F.linear(xl, self.lm_head).squeeze(1)
        return logits.argmax(dim=-1).tolist()


def encode_messages(tok, messages):
    sh = tok.special["<|start_header_id|>"]
    eh = tok.special["<|end_header_id|>"]
    eot = tok.special["<|eot_id|>"]
    out = [tok.special["<|begin_of_text|>"]]
    for m in messages:
        out.append(sh)
        out.extend(tok.encode_text(m["role"]))
        out.append(eh)
        out.extend(tok.encode_text("\n\n" + m["content"]))
        out.append(eot)
    out.append(sh)
    out.extend(tok.encode_text("assistant"))
    out.append(eh)
    out.extend(tok.encode_text("\n\n"))
    return out


class SchedulerThread(threading.Thread):
    def __init__(self, engine, loop):
        super().__init__(daemon=True)
        self.eng = engine
        self.loop = loop
        self.inbox = queue.Queue()
        self.stop_ev = threading.Event()

    def submit(self, req_obj):
        self.inbox.put(req_obj)

    def run(self):
        free_slots = list(range(self.eng.max_seqs))
        active = []
        waiting = []
        while not self.stop_ev.is_set():
            if not active and not waiting:
                try:
                    item = self.inbox.get(timeout=0.05)
                    waiting.append(item)
                except queue.Empty:
                    continue
            while True:
                try:
                    waiting.append(self.inbox.get_nowait())
                except queue.Empty:
                    break
            # Admit waiting requests while slots exist (prefill immediately -> stream token 1)
            admitted = 0
            while waiting and free_slots and admitted < 8:
                req = waiting.pop(0)
                slot = free_slots.pop(0)
                tk = self.eng.prefill_one(slot, req["prompt"])
                req["slot"] = slot
                req["pos"] = len(req["prompt"])
                req["last_tok"] = tk
                req["gen"] = 1
                eos = (not req.get("ignore_eos", False)) and (tk in self.eng.eos_ids)
                if not eos:
                    self.loop.call_soon_threadsafe(req["q"].put_nowait, ("tok", tk))
                if eos or req["gen"] >= req["max_tokens"]:
                    reason = "stop" if eos else "length"
                    self.loop.call_soon_threadsafe(req["q"].put_nowait, ("done", reason, len(req["prompt"]), req["gen"]))
                    free_slots.append(slot)
                else:
                    active.append(req)
                admitted += 1

            if active:
                slots = [r["slot"] for r in active]
                lasts = [r["last_tok"] for r in active]
                poss = [r["pos"] for r in active]
                toks = self.eng.decode_batch(slots, lasts, poss)
                next_active = []
                for r, tk in zip(active, toks):
                    r["pos"] += 1
                    r["last_tok"] = tk
                    r["gen"] += 1
                    eos = (not r.get("ignore_eos", False)) and (tk in self.eng.eos_ids)
                    if not eos:
                        self.loop.call_soon_threadsafe(r["q"].put_nowait, ("tok", tk))
                    if eos or r["gen"] >= r["max_tokens"]:
                        reason = "stop" if eos else "length"
                        self.loop.call_soon_threadsafe(r["q"].put_nowait, ("done", reason, len(r["prompt"]), r["gen"]))
                        free_slots.append(r["slot"])
                    else:
                        next_active.append(r)
                active = next_active


async def write_chunk(writer, text):
    data = text.encode("utf-8")
    writer.write(f"{len(data):x}\r\n".encode("ascii") + data + b"\r\n")
    await writer.drain()


async def handle_client(reader, writer, sched, tok, model_id):
    try:
        req_line = await asyncio.wait_for(reader.readline(), timeout=30.0)
        if not req_line:
            return
        parts = req_line.decode("utf-8", errors="replace").strip().split(" ")
        method, path = parts[0], parts[1] if len(parts) > 1 else "/"
        headers = {}
        while True:
            hl = await asyncio.wait_for(reader.readline(), timeout=30.0)
            if hl in (b"\r\n", b"\n", b""):
                break
            k, _, v = hl.decode("utf-8", errors="replace").partition(":")
            headers[k.strip().lower()] = v.strip()
        cl = int(headers.get("content-length", "0"))
        body = await asyncio.wait_for(reader.readexactly(cl), timeout=30.0) if cl > 0 else b""

        if method == "GET" and path == "/health":
            b = json.dumps({"status": "ok", "model": model_id}).encode("utf-8")
            writer.write(f"HTTP/1.1 200 OK\r\nContent-Type: application/json\r\nContent-Length: {len(b)}\r\nConnection: close\r\n\r\n".encode() + b)
            await writer.drain()
            return
        if method == "POST" and path == "/v1/chat/completions":
            obj = json.loads(body.decode("utf-8"))
            prompt = encode_messages(tok, obj["messages"])
            max_toks = int(obj.get("max_tokens", 128))
            ignore_eos = bool(obj.get("ignore_eos", False))
            q = asyncio.Queue()
            sched.submit({"prompt": prompt, "max_tokens": max_toks, "ignore_eos": ignore_eos, "q": q})
            writer.write(
                b"HTTP/1.1 200 OK\r\nContent-Type: text/event-stream; charset=utf-8\r\n"
                b"Transfer-Encoding: chunked\r\nCache-Control: no-cache\r\nConnection: close\r\n\r\n"
            )
            await writer.drain()
            cid = f"chatcmpl-pt-{int(time.time() * 1000)}"
            created = int(time.time())
            first = True
            while True:
                ev = await q.get()
                if ev[0] == "tok":
                    txt = tok.decode([ev[1]])
                    delta = {"role": "assistant", "content": txt} if first else {"content": txt}
                    first = False
                    chunk = {"id": cid, "object": "chat.completion.chunk", "created": created,
                             "model": model_id, "choices": [{"index": 0, "delta": delta, "finish_reason": None}]}
                    await write_chunk(writer, "data: " + json.dumps(chunk, separators=(",", ":")) + "\n\n")
                else:
                    _, reason, ptoks, ctoks = ev
                    chunk = {"id": cid, "object": "chat.completion.chunk", "created": created,
                             "model": model_id, "choices": [{"index": 0, "delta": {}, "finish_reason": reason}],
                             "usage": {"prompt_tokens": ptoks, "completion_tokens": ctoks,
                                       "total_tokens": ptoks + ctoks, "cached_tokens": 0}}
                    await write_chunk(writer, "data: " + json.dumps(chunk, separators=(",", ":")) + "\n\n")
                    await write_chunk(writer, "data: [DONE]\n\n")
                    writer.write(b"0\r\n\r\n")
                    await writer.drain()
                    return
        b = b'{"error":"not found"}'
        writer.write(f"HTTP/1.1 404 Not Found\r\nContent-Length: {len(b)}\r\nConnection: close\r\n\r\n".encode() + b)
        await writer.drain()
    except Exception:
        pass
    finally:
        writer.close()
        try:
            await writer.wait_closed()
        except Exception:
            pass


async def run_server(args):
    eng = PtLlamaEngine(args.ckpt_dir, max_seqs=args.max_seqs, max_ctx=args.max_ctx)
    loop = asyncio.get_running_loop()
    sched = SchedulerThread(eng, loop)
    sched.start()
    srv = await asyncio.start_server(
        lambda r, w: handle_client(r, w, sched, eng.tok, args.model_name),
        "127.0.0.1",
        args.port,
    )
    port = srv.sockets[0].getsockname()[1]
    print(f"PT_SERVE_READY port={port} load_ms={eng.load_ms:.1f}", flush=True)
    if args.ready_file:
        with open(args.ready_file, "w", encoding="utf-8") as f:
            f.write(f"{port}\n")
    async with srv:
        while True:
            if args.stop_file and os.path.exists(args.stop_file):
                break
            await asyncio.sleep(0.1)
    sched.stop_ev.set()


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--ckpt-dir", required=True)
    ap.add_argument("--port", type=int, default=0)
    ap.add_argument("--model-name", default="Llama-3.1-8B-Instruct")
    ap.add_argument("--max-seqs", type=int, default=64)
    ap.add_argument("--max-ctx", type=int, default=1024)
    ap.add_argument("--ready-file", default="")
    ap.add_argument("--stop-file", default="")
    args = ap.parse_args()
    asyncio.run(run_server(args))


if __name__ == "__main__":
    main()
