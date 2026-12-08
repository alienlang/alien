#!/usr/bin/env python3
"""bench/ml/bench_msl_real_weights_convergence_oss.py
MSL-3: PyTorch baseline for real Llama-3.1-8B-Instruct inference.
Loads real pretrained weights, greedy-generates, benchmarks decode latency.

Usage:
  python3 bench_msl_real_weights_convergence_oss.py --mode pt --ckpt /tmp/llama3_1_8b_ckpt --out-json pt_results.json
  python3 bench_msl_real_weights_convergence_oss.py --mode merge --aln-json aln.json --pt-json pt.json --out-json results.json
"""
import argparse, hashlib, json, math, os, struct, sys, time, statistics

try:
    import torch
    import torch.nn.functional as F
except ImportError:
    torch = None

D, NL, HQ, HKV, DH = 4096, 32, 32, 8, 128
FFN, VOCAB, EPS = 14336, 128256, 1e-5
ROPE_BASE = 500000.0
MAX_SEQ = 2048

def load_safetensors(path):
    """Loads a safetensors file returning {name: tensor}."""
    with open(path, "rb") as f:
        hlen = struct.unpack("<Q", f.read(8))[0]
        header = json.loads(f.read(hlen).decode("utf-8"))
        base = 8 + hlen
        tensors = {}
        for name, meta in header.items():
            if name == "__metadata__":
                continue
            dtype_str = meta["dtype"]
            shape = meta["shape"]
            start, end = meta["data_offsets"]
            f.seek(base + start)
            raw = f.read(end - start)
            dt = {"BF16": torch.bfloat16, "F32": torch.float32,
                  "F16": torch.float16, "I32": torch.int32}.get(dtype_str)
            if dt is None:
                continue
            tensors[name] = torch.frombuffer(bytearray(raw), dtype=dt).reshape(shape)
    return tensors

def load_checkpoint(ckpt_dir, device):
    """Loads Llama-3.1-8B from safetensors shards."""
    index_path = os.path.join(ckpt_dir, "model.safetensors.index.json")
    if os.path.exists(index_path):
        with open(index_path) as f:
            index = json.load(f)
        files = sorted(set(index["weight_map"].values()))
    else:
        files = ["model.safetensors"]
    all_tensors = {}
    for fn in files:
        path = os.path.join(ckpt_dir, fn)
        all_tensors.update(load_safetensors(path))
    # Move to device
    return {k: v.to(device=device, dtype=torch.bfloat16 if v.dtype != torch.int32 else torch.int32)
            for k, v in all_tensors.items()}

class Llama3Model:
    """Minimal Llama-3.1-8B inference model."""
    def __init__(self, w, device):
        self.w = w
        self.device = device
        self.config = self._detect_config()
        self._build_rope()
        self.kv_cache = None

    def _detect_config(self):
        w = self.w
        emb = w.get("model.embed_tokens.weight", w.get("model.language_model.embed_tokens.weight"))
        vocab, d = emb.shape
        q0 = w.get("model.layers.0.self_attn.q_proj.weight",
                    w.get("model.language_model.layers.0.self_attn.q_proj.weight"))
        k0 = w.get("model.layers.0.self_attn.k_proj.weight",
                    w.get("model.language_model.layers.0.self_attn.k_proj.weight"))
        ffn0 = w.get("model.layers.0.mlp.gate_proj.weight",
                      w.get("model.language_model.layers.0.mlp.gate_proj.weight"))
        hq = q0.shape[0] // (k0.shape[0] // (q0.shape[0] // (q0.shape[0] // 128) if q0.shape[0] > 128 else 1))
        dh = q0.shape[0] // (q0.shape[0] // 128)
        hkv_dim = k0.shape[0]
        hkv = hkv_dim // dh
        hq_count = q0.shape[0] // dh
        nl = 0
        pfx = "model.layers." if "model.layers.0.self_attn.q_proj.weight" in w else "model.language_model.layers."
        while f"{pfx}{nl}.self_attn.q_proj.weight" in w:
            nl += 1
        return {"d": d, "nl": nl, "hq": hq_count, "hkv": hkv, "dh": dh,
                "ffn": ffn0.shape[0], "vocab": vocab, "pfx": pfx}

    def _build_rope(self):
        c = self.config
        half = c["dh"] // 2
        freq = 1.0 / (ROPE_BASE ** (torch.arange(0, half, dtype=torch.float32, device=self.device) / half))
        t = torch.arange(MAX_SEQ, dtype=torch.float32, device=self.device)
        angles = torch.outer(t, freq)
        self.cos_cache = angles.cos().to(torch.bfloat16)
        self.sin_cache = angles.sin().to(torch.bfloat16)

    def _get(self, name):
        return self.w.get(name, self.w.get(name.replace("model.layers.", "model.language_model.layers.").replace("model.embed_tokens", "model.language_model.embed_tokens").replace("model.norm", "model.language_model.norm")))

    def _rope(self, x, pos, sl):
        half = x.shape[-1] // 2
        cos = self.cos_cache[pos:pos+sl].unsqueeze(0).unsqueeze(0)
        sin = self.sin_cache[pos:pos+sl].unsqueeze(0).unsqueeze(0)
        x1, x2 = x[..., :half], x[..., half:]
        return torch.cat([x1 * cos - x2 * sin, x2 * cos + x1 * sin], dim=-1)

    def _layer(self, x, l, pos, sl, mask):
        c = self.config
        pfx = f"{c['pfx']}{l}"
        # Pre-attention RMSNorm
        rn = F.rms_norm(x, (c["d"],), self._get(f"{pfx}.input_layernorm.weight"), eps=1e-5)
        # QKV
        q = F.linear(rn, self._get(f"{pfx}.self_attn.q_proj.weight"))
        k = F.linear(rn, self._get(f"{pfx}.self_attn.k_proj.weight"))
        v = F.linear(rn, self._get(f"{pfx}.self_attn.v_proj.weight"))
        B = x.shape[0]
        q = q.view(B, sl, c["hq"], c["dh"]).transpose(1, 2)
        k = k.view(B, sl, c["hkv"], c["dh"]).transpose(1, 2)
        v = v.view(B, sl, c["hkv"], c["dh"]).transpose(1, 2)
        q = self._rope(q, pos, sl)
        k = self._rope(k, pos, sl)
        # KV cache
        if self.kv_cache is not None:
            kc, vc = self.kv_cache[l]
            kc[:, :, pos:pos+sl] = k
            vc[:, :, pos:pos+sl] = v
            k = kc[:, :, :pos+sl]
            v = vc[:, :, :pos+sl]
        # Attention
        att = F.scaled_dot_product_attention(q, k, v, is_causal=(sl > 1), enable_gqa=True)
        att = att.transpose(1, 2).reshape(B, sl, c["hq"] * c["dh"])
        o = F.linear(att, self._get(f"{pfx}.self_attn.o_proj.weight"))
        x = x + o
        # Pre-MLP RMSNorm
        rn2 = F.rms_norm(x, (c["d"],), self._get(f"{pfx}.post_attention_layernorm.weight"), eps=1e-5)
        gate = F.linear(rn2, self._get(f"{pfx}.mlp.gate_proj.weight"))
        up = F.linear(rn2, self._get(f"{pfx}.mlp.up_proj.weight"))
        x = x + F.linear(F.silu(gate) * up, self._get(f"{pfx}.mlp.down_proj.weight"))
        return x

    def forward(self, tokens, pos=0):
        c = self.config
        emb_w = self._get("model.embed_tokens.weight")
        x = F.embedding(tokens, emb_w)
        sl = tokens.shape[1]
        mask = None
        for l in range(c["nl"]):
            x = self._layer(x, l, pos, sl, mask)
        x = F.rms_norm(x, (c["d"],), self._get("model.norm.weight"), eps=1e-5)
        logits = F.linear(x, self._get("lm_head.weight") if "lm_head.weight" in self.w else emb_w)
        return logits

    def init_kv_cache(self, B, max_len):
        c = self.config
        self.kv_cache = [(torch.zeros(B, c["hkv"], max_len, c["dh"], device=self.device, dtype=torch.bfloat16),
                          torch.zeros(B, c["hkv"], max_len, c["dh"], device=self.device, dtype=torch.bfloat16))
                         for _ in range(c["nl"])]

    def clear_kv_cache(self):
        self.kv_cache = None

@torch.inference_mode()
def run_pt(args):
    device = torch.device("cuda:0")
    print(f"PyTorch {torch.__version__}, {torch.cuda.get_device_name()}", file=sys.stderr)
    t0 = time.time()
    w = load_checkpoint(args.ckpt, device)
    load_ms = (time.time() - t0) * 1000
    print(f"  Loaded in {load_ms:.1f} ms ({len(w)} tensors)", file=sys.stderr)
    model = Llama3Model(w, device)
    c = model.config
    print(f"  Config: {c['nl']}L D={c['d']} Hq={c['hq']} Hkv={c['hkv']} FFN={c['ffn']} V={c['vocab']}", file=sys.stderr)

    # Greedy generation
    # Use the same prompt: "The key insight behind attention mechanisms is"
    # Tokenize manually with known Llama-3 token IDs
    prompt_ids = [791, 1401, 20616, 4920, 6666, 21702, 374]  # approximate
    prompt = torch.tensor([prompt_ids], device=device, dtype=torch.long)
    model.init_kv_cache(1, MAX_SEQ)
    logits = model.forward(prompt, pos=0)
    gen_tokens = prompt_ids[:]
    pos = len(prompt_ids)
    for _ in range(64):
        next_tok = logits[:, -1].argmax(dim=-1).item()
        gen_tokens.append(next_tok)
        if next_tok == 128009:
            break
        inp = torch.tensor([[next_tok]], device=device, dtype=torch.long)
        logits = model.forward(inp, pos=pos)
        pos += 1
    model.clear_kv_cache()
    print(f"  Generated {len(gen_tokens)} tokens", file=sys.stderr)

    # Decode benchmarks
    results = {"load_ms": round(load_ms, 2), "gen_tokens": gen_tokens}
    for B in [1, 8, 32]:
        reps = []
        for trial in range(3):
            model.init_kv_cache(B, MAX_SEQ)
            # Prefill with random tokens
            prompt_len = 512
            fake_prompt = torch.randint(0, c["vocab"], (B, prompt_len), device=device)
            with torch.cuda.amp.autocast(dtype=torch.bfloat16):
                _ = model.forward(fake_prompt, pos=0)
            # Warmup decode
            for w_step in range(3):
                inp = torch.randint(0, c["vocab"], (B, 1), device=device)
                with torch.cuda.amp.autocast(dtype=torch.bfloat16):
                    _ = model.forward(inp, pos=prompt_len + w_step)
            torch.cuda.synchronize()
            # Timed decode
            steps = 10
            t0 = time.time()
            for s in range(steps):
                inp = torch.randint(0, c["vocab"], (B, 1), device=device)
                with torch.cuda.amp.autocast(dtype=torch.bfloat16):
                    _ = model.forward(inp, pos=prompt_len + 3 + s)
            torch.cuda.synchronize()
            ms = (time.time() - t0) * 1000 / steps
            reps.append(round(ms, 2))
            model.clear_kv_cache()
        med = statistics.median(reps)
        tps = B * 1000 / med
        print(f"  Decode B={B} S=512: {med:.2f} ms/step ({tps:.1f} tok/s)", file=sys.stderr)
        results[f"decode_b{B}"] = {"median_ms": round(med, 2), "reps_ms": reps}

    results["active_handles"] = 0
    if args.out_json:
        with open(args.out_json, "w") as f:
            json.dump(results, f, indent=2)
        print(f"Wrote {args.out_json}", file=sys.stderr)

def merge(args):
    with open(args.aln_json) as f:
        aln = json.load(f)
    with open(args.pt_json) as f:
        pt = json.load(f)
    # Build comparison
    cells = []
    for key in ["decode_b1", "decode_b8", "decode_b32"]:
        a_ms = aln[key]["median_ms"]
        p_ms = pt[key]["median_ms"]
        speedup = round(p_ms / a_ms, 2) if a_ms > 0 else 0
        cells.append({"cell": key, "alien_ms": a_ms, "pt_ms": p_ms,
                       "speedup": speedup, "winner": "alien" if a_ms < p_ms else "pt"})
    result = {"framework_comparison": cells,
              "alien_gen_tokens": aln.get("gen_tokens", []),
              "pt_gen_tokens": pt.get("gen_tokens", [])}
    with open(args.out_json, "w") as f:
        json.dump(result, f, indent=2)
    print(f"Wrote {args.out_json}", file=sys.stderr)
    for c in cells:
        print(f"  {c['cell']}: alien={c['alien_ms']}ms pt={c['pt_ms']}ms speedup={c['speedup']}x winner={c['winner']}", file=sys.stderr)

if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("--mode", default="pt")
    p.add_argument("--ckpt", default="/tmp/llama3_1_8b_ckpt")
    p.add_argument("--out-json", default="")
    p.add_argument("--aln-json", default="")
    p.add_argument("--pt-json", default="")
    args = p.parse_args()
    if args.mode == "merge":
        merge(args)
    else:
        run_pt(args)
