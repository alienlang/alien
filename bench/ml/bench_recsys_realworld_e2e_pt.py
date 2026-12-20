#!/usr/bin/env python3
"""PyTorch GPU/CPU convergence & timing parity baseline for Synthetic Zipfian CTR (DLRM-V2)
and Synthetic Jagged Sequential Ranking (HSTU) E2E validation.

Reads exported .safetensors datasets and initial weights from --workdir so PyTorch
starts from bit-identical weights and consumes the exact same mini-batches as Alien-ML.
Runs 1 untimed warm-up epoch on a separate model+optimizer before timing steady-state epochs.
"""

import argparse
import json
import math
import os
import struct
import time

import torch
import torch.nn as nn
import torch.nn.functional as F


def load_safetensors(path):
    """Minimal zero-dependency .safetensors v1 reader returning (tensors_dict, metadata)."""
    with open(path, "rb") as f:
        hdr_len = struct.unpack("<Q", f.read(8))[0]
        hdr = json.loads(f.read(hdr_len).decode("utf-8"))
        data = f.read()
    meta = hdr.pop("__metadata__", {})
    dtype_map = {
        "F32": torch.float32,
        "F64": torch.float64,
        "I32": torch.int32,
        "I64": torch.int64,
    }
    out = {}
    for name, info in hdr.items():
        s, e = info["data_offsets"]
        dt = dtype_map[info["dtype"]]
        shape = tuple(info["shape"])
        buf = bytearray(data[s:e])
        out[name] = torch.frombuffer(buf, dtype=dt).clone().reshape(shape)
    return out, meta


def compute_roc_auc(probs, labels):
    """Exact tie-averaged ROC-AUC on CPU float64 lists/tensors."""
    p = probs.detach().cpu().to(torch.float64).tolist()
    y = labels.detach().cpu().to(torch.float64).tolist()
    pairs = sorted(zip(p, y), key=lambda kv: kv[0])
    n = len(pairs)
    n_pos = sum(1 for _, lbl in pairs if lbl > 0.5)
    n_neg = n - n_pos
    if n_pos == 0 or n_neg == 0:
        return 0.5
    rank_sum = 0.0
    i = 0
    while i < n:
        j = i + 1
        while j < n and pairs[j][0] == pairs[i][0]:
            j += 1
        avg_rank = 0.5 * (i + 1 + j)
        pos_in_tie = sum(1 for k in range(i, j) if pairs[k][1] > 0.5)
        rank_sum += pos_in_tie * avg_rank
        i = j
    return (rank_sum - 0.5 * n_pos * (n_pos + 1)) / (n_pos * n_neg)


def compute_binary_metrics(logits, labels):
    """Computes LogLoss, Normalized Entropy (NE), and exact ROC-AUC."""
    z = logits.detach().cpu().to(torch.float64)
    y = labels.detach().cpu().to(torch.float64)
    probs = torch.sigmoid(z)
    ll = F.binary_cross_entropy_with_logits(z, y, reduction="mean").item()
    p_bar = float(y.mean().item())
    p_bar = min(max(p_bar, 1e-12), 1.0 - 1e-12)
    base_h = -(p_bar * math.log(p_bar) + (1.0 - p_bar) * math.log(1.0 - p_bar))
    ne = ll / base_h if base_h > 0.0 else 1.0
    auc = compute_roc_auc(probs, y)
    return ll, ne, auc


def compute_ndcg_at_k(logits_2d, labels_2d, k=10):
    """Mean NDCG@k over [N, C] candidate score and binary relevance matrices."""
    sc = logits_2d.detach().cpu().to(torch.float64)
    lb = labels_2d.detach().cpu().to(torch.float64)
    n_queries, n_cands = sc.shape
    kk = min(k, n_cands)
    discounts = [1.0 / math.log2(r + 2.0) for r in range(kk)]
    total = 0.0
    valid = 0
    for q in range(n_queries):
        scores_q = sc[q].tolist()
        labels_q = lb[q].tolist()
        order = sorted(range(n_cands), key=lambda idx: (-scores_q[idx], idx))
        dcg = sum(labels_q[order[r]] * discounts[r] for r in range(kk))
        ideal = sorted(labels_q, reverse=True)
        idcg = sum(ideal[r] * discounts[r] for r in range(kk))
        if idcg > 0.0:
            total += dcg / idcg
            valid += 1
    return total / valid if valid > 0 else 0.0


class DlrmV2Ref(nn.Module):
    """Exact DLRM-V2 reference matching Alien-ML ml.recsys_trainer."""

    def __init__(self, init_t, num_tables, vocab_size, emb_dim):
        super().__init__()
        self.num_tables = num_tables
        self.vocab_size = vocab_size
        self.emb_dim = emb_dim
        self.tbe_tables = nn.Parameter(init_t["tbe.tables"].clone())
        self.register_buffer("tbe_row_acc", torch.zeros(num_tables * vocab_size, dtype=torch.float32))
        self.bot_w = nn.ParameterList()
        self.bot_b = nn.ParameterList()
        i = 0
        while f"dense_arch.{i}.w" in init_t:
            b_t = init_t[f"dense_arch.{i}.b"].clone()
            w_t = init_t[f"dense_arch.{i}.w"].clone().reshape(b_t.shape[0], -1)
            self.bot_w.append(nn.Parameter(w_t))
            self.bot_b.append(nn.Parameter(b_t))
            i += 1
        self.top_w = nn.ParameterList()
        self.top_b = nn.ParameterList()
        i = 0
        while f"over_arch.{i}.w" in init_t:
            b_t = init_t[f"over_arch.{i}.b"].clone()
            w_t = init_t[f"over_arch.{i}.w"].clone().reshape(b_t.shape[0], -1)
            self.top_w.append(nn.Parameter(w_t))
            self.top_b.append(nn.Parameter(b_t))
            i += 1
        n_vecs = num_tables + 1
        tri_i, tri_j = torch.triu_indices(n_vecs, n_vecs, offset=1)
        self.register_buffer("tri_i", tri_i)
        self.register_buffer("tri_j", tri_j)

    def forward(self, dense_x, global_indices):
        # dense_x: [B, in_dim], global_indices: [T, B, bag_len] (int64)
        b = dense_x.shape[0]
        h = dense_x
        for w, bias in zip(self.bot_w, self.bot_b):
            h = F.relu(F.linear(h, w, bias))
        # Sum-pooled TBE: [T, B, bag_len, D] -> [B, T, D]
        emb = self.tbe_tables[global_indices].sum(dim=2).transpose(0, 1).contiguous()
        # Dot-interaction: stack [h, emb_0..emb_{T-1}] -> [B, T+1, D]
        all_vecs = torch.cat([h.unsqueeze(1), emb], dim=1)
        dots = torch.bmm(all_vecs, all_vecs.transpose(1, 2))
        inter = dots[:, self.tri_i, self.tri_j]
        top_in = torch.cat([h, inter], dim=1)
        z = top_in
        n_top = len(self.top_w)
        for idx, (w, bias) in enumerate(zip(self.top_w, self.top_b)):
            z = F.linear(z, w, bias)
            if idx < n_top - 1:
                z = F.relu(z)
        return z.squeeze(-1)


def _train_dlrm_one_epoch(model, opt, dense_params, tr_dense, tr_idx, tr_y,
                          batch_size, n_tr_batches, tbe_lr, max_grad_norm):
    """Runs one DLRM-V2 training epoch and returns mean batch BCE loss."""
    model.train()
    ep_loss = 0.0
    for bi in range(n_tr_batches):
        s = bi * batch_size
        e = s + batch_size
        opt.zero_grad(set_to_none=True)
        if model.tbe_tables.grad is not None:
            model.tbe_tables.grad.zero_()
        logits = model(tr_dense[s:e], tr_idx[bi])
        loss = F.binary_cross_entropy_with_logits(logits, tr_y[s:e], reduction="mean")
        loss.backward()
        torch.nn.utils.clip_grad_norm_(dense_params, max_grad_norm)
        # RowWiseAdagrad on TBE tables
        with torch.no_grad():
            g = model.tbe_tables.grad
            if g is not None:
                active = torch.unique(tr_idx[bi])
                g_act = g[active]
                mean_sq = (g_act * g_act).mean(dim=1)
                model.tbe_row_acc[active] += mean_sq
                denom = torch.sqrt(model.tbe_row_acc[active]) + 1e-8
                model.tbe_tables.data[active] -= tbe_lr * g_act / denom.unsqueeze(1)
        opt.step()
        ep_loss += float(loss.item())
    return ep_loss / n_tr_batches


def run_dlrm_parity(workdir, device):
    ds, ds_meta = load_safetensors(os.path.join(workdir, "ctr_dataset.safetensors"))
    init_t, _ = load_safetensors(os.path.join(workdir, "init_dlrm.safetensors"))
    num_tables = int(ds_meta["num_tables"])
    vocab_size = int(ds_meta["vocab_size"])
    bag_len = int(ds_meta["bag_len"])
    emb_dim = int(ds_meta["emb_dim"])
    batch_size = int(ds_meta["batch_size"])
    epochs = int(ds_meta["epochs"])
    lr = float(ds_meta["lr"])
    tbe_lr = float(ds_meta["tbe_lr"])
    wd = float(ds_meta["wd"])
    max_grad_norm = float(ds_meta["max_grad_norm"])

    tr_dense = ds["train_dense"].to(device)
    tr_idx = ds["train_indices"].to(torch.long).to(device)  # [N_batches, T, B, bag_len]
    tr_y = ds["train_labels"].to(device)
    va_dense = ds["val_dense"].to(device)
    va_idx = ds["val_indices"].to(torch.long).to(device)
    va_y = ds["val_labels"].to(device)

    n_tr_batches = tr_idx.shape[0]
    n_va_batches = va_idx.shape[0]

    # 1 untimed warm-up epoch on a separate model+optimizer to eliminate cold cuBLAS/autograd/JIT overhead
    warm_model = DlrmV2Ref(init_t, num_tables, vocab_size, emb_dim).to(device)
    warm_params = list(warm_model.bot_w) + list(warm_model.bot_b) + list(warm_model.top_w) + list(warm_model.top_b)
    warm_opt = torch.optim.AdamW(warm_params, lr=lr, betas=(0.9, 0.999), eps=1e-8, weight_decay=wd)
    _train_dlrm_one_epoch(warm_model, warm_opt, warm_params, tr_dense, tr_idx, tr_y,
                          batch_size, n_tr_batches, tbe_lr, max_grad_norm)
    del warm_model, warm_opt, warm_params
    if device.type == "cuda":
        torch.cuda.synchronize()

    model = DlrmV2Ref(init_t, num_tables, vocab_size, emb_dim).to(device)
    dense_params = list(model.bot_w) + list(model.bot_b) + list(model.top_w) + list(model.top_b)
    opt = torch.optim.AdamW(dense_params, lr=lr, betas=(0.9, 0.999), eps=1e-8, weight_decay=wd)

    def eval_val():
        model.eval()
        logits_all = []
        with torch.no_grad():
            for bi in range(n_va_batches):
                s = bi * batch_size
                e = s + batch_size
                logits_all.append(model(va_dense[s:e], va_idx[bi]))
        return compute_binary_metrics(torch.cat(logits_all, dim=0), va_y)

    init_ll, init_ne, init_auc = eval_val()

    if device.type == "cuda":
        torch.cuda.synchronize()
    t0 = time.perf_counter()
    epoch_losses = []
    for _ep in range(epochs):
        ep_loss = _train_dlrm_one_epoch(model, opt, dense_params, tr_dense, tr_idx, tr_y,
                                        batch_size, n_tr_batches, tbe_lr, max_grad_norm)
        epoch_losses.append(ep_loss)
    if device.type == "cuda":
        torch.cuda.synchronize()
    total_ms = (time.perf_counter() - t0) * 1000.0
    fin_ll, fin_ne, fin_auc = eval_val()
    return {
        "init_val_logloss": init_ll,
        "init_val_ne": init_ne,
        "init_val_auc": init_auc,
        "final_val_logloss": fin_ll,
        "final_val_ne": fin_ne,
        "final_val_auc": fin_auc,
        "epoch_losses": epoch_losses,
        "epoch_wall_ms": total_ms / epochs,
        "total_train_ms": total_ms,
    }


class HstuSeqRankerRef(nn.Module):
    """Exact 1-layer causal HSTU sequential ranker matching Alien-ML GPU HSTU trainer."""

    def __init__(self, init_t, num_heads, head_dim):
        super().__init__()
        self.num_heads = num_heads
        self.head_dim = head_dim
        self.scale = 1.0 / math.sqrt(head_dim)
        self.emb = nn.Parameter(init_t["hstu.emb"].clone())
        self.wq = nn.Parameter(init_t["hstu.wq"].clone())
        self.wk = nn.Parameter(init_t["hstu.wk"].clone())
        self.wv = nn.Parameter(init_t["hstu.wv"].clone())
        self.wu = nn.Parameter(init_t["hstu.wu"].clone())
        self.w_out = nn.Parameter(init_t["hstu.w_out"].clone())
        self.b_out = nn.Parameter(init_t["hstu.b_out"].clone())

    def forward(self, hist_ids, seq_lens, cand_ids):
        # hist_ids: [B, S], seq_lens: [B], cand_ids: [B, C]
        b, s = hist_ids.shape
        d = self.num_heads * self.head_dim
        x = self.emb[hist_ids]  # [B, S, D]
        q = (x @ self.wq).view(b, s, self.num_heads, self.head_dim).transpose(1, 2)
        k = (x @ self.wk).view(b, s, self.num_heads, self.head_dim).transpose(1, 2)
        v = (x @ self.wv).view(b, s, self.num_heads, self.head_dim).transpose(1, 2)
        u = F.silu(x @ self.wu)  # [B, S, D]
        # Causal pointwise SiLU attention with 1/S normalization (norm_mode=0)
        scores = F.silu(torch.matmul(q, k.transpose(-2, -1)) * self.scale) / float(s)
        causal = torch.tril(torch.ones(s, s, device=x.device, dtype=x.dtype))
        # Mask out positions >= seq_len per user
        pos = torch.arange(s, device=x.device).unsqueeze(0)  # [1, S]
        valid = (pos < seq_lens.unsqueeze(1)).to(x.dtype)  # [B, S]
        mask = causal.unsqueeze(0) * valid.unsqueeze(2) * valid.unsqueeze(1)  # [B, S, S]
        scores = scores * mask.unsqueeze(1)
        attn = torch.matmul(scores, v).transpose(1, 2).contiguous().view(b, s, d)
        h = u * attn  # [B, S, D]
        # Pool last valid token per user
        last_idx = (seq_lens - 1).clamp(min=0).view(b, 1, 1).expand(b, 1, d)
        user_vec = h.gather(1, last_idx).squeeze(1)  # [B, D]
        user_proj = user_vec @ self.w_out  # [B, D]
        cand_emb = self.emb[cand_ids]  # [B, C, D]
        logits = torch.bmm(cand_emb, user_proj.unsqueeze(2)).squeeze(2) + self.b_out  # [B, C]
        return logits


def _train_hstu_one_epoch(model, opt, tr_hist, tr_sl, tr_cand, tr_y, batch_size, n_tr_batches):
    """Runs one HSTU training epoch and returns mean batch BCE loss."""
    model.train()
    ep_loss = 0.0
    for bi in range(n_tr_batches):
        s = bi * batch_size
        e = s + batch_size
        opt.zero_grad(set_to_none=True)
        logits = model(tr_hist[s:e], tr_sl[s:e], tr_cand[s:e])
        loss = F.binary_cross_entropy_with_logits(logits, tr_y[s:e], reduction="mean")
        loss.backward()
        opt.step()
        ep_loss += float(loss.item())
    return ep_loss / n_tr_batches


def run_hstu_parity(workdir, device):
    ds, ds_meta = load_safetensors(os.path.join(workdir, "hstu_dataset.safetensors"))
    init_t, _ = load_safetensors(os.path.join(workdir, "init_hstu.safetensors"))
    num_heads = int(ds_meta["num_heads"])
    head_dim = int(ds_meta["head_dim"])
    batch_size = int(ds_meta["batch_size"])
    epochs = int(ds_meta["epochs"])
    lr = float(ds_meta["lr"])
    wd = float(ds_meta.get("wd", 1e-3))

    tr_hist = ds["train_hist"].to(torch.long).to(device)
    tr_sl = ds["train_seq_lens"].to(torch.long).to(device)
    tr_cand = ds["train_cand"].to(torch.long).to(device)
    tr_y = ds["train_labels"].to(device)
    va_hist = ds["val_hist"].to(torch.long).to(device)
    va_sl = ds["val_seq_lens"].to(torch.long).to(device)
    va_cand = ds["val_cand"].to(torch.long).to(device)
    va_y = ds["val_labels"].to(device)

    n_tr = tr_hist.shape[0]
    n_va = va_hist.shape[0]
    n_tr_batches = n_tr // batch_size
    n_va_batches = n_va // batch_size

    # 1 untimed warm-up epoch on a separate model+optimizer to eliminate cold cuBLAS/autograd/JIT overhead
    warm_model = HstuSeqRankerRef(init_t, num_heads, head_dim).to(device)
    warm_opt = torch.optim.AdamW(warm_model.parameters(), lr=lr, betas=(0.9, 0.999), eps=1e-8, weight_decay=wd)
    _train_hstu_one_epoch(warm_model, warm_opt, tr_hist, tr_sl, tr_cand, tr_y, batch_size, n_tr_batches)
    del warm_model, warm_opt
    if device.type == "cuda":
        torch.cuda.synchronize()

    model = HstuSeqRankerRef(init_t, num_heads, head_dim).to(device)
    opt = torch.optim.AdamW(model.parameters(), lr=lr, betas=(0.9, 0.999), eps=1e-8, weight_decay=wd)

    def eval_val():
        model.eval()
        logits_all = []
        with torch.no_grad():
            for bi in range(n_va_batches):
                s = bi * batch_size
                e = s + batch_size
                logits_all.append(model(va_hist[s:e], va_sl[s:e], va_cand[s:e]))
        z = torch.cat(logits_all, dim=0)
        ll, ne, auc = compute_binary_metrics(z.reshape(-1), va_y.reshape(-1))
        ndcg10 = compute_ndcg_at_k(z, va_y, k=10)
        return ll, ne, auc, ndcg10

    init_ll, init_ne, init_auc, init_ndcg = eval_val()

    if device.type == "cuda":
        torch.cuda.synchronize()
    t0 = time.perf_counter()
    epoch_losses = []
    for _ep in range(epochs):
        ep_loss = _train_hstu_one_epoch(model, opt, tr_hist, tr_sl, tr_cand, tr_y, batch_size, n_tr_batches)
        epoch_losses.append(ep_loss)
    if device.type == "cuda":
        torch.cuda.synchronize()
    total_ms = (time.perf_counter() - t0) * 1000.0
    fin_ll, fin_ne, fin_auc, fin_ndcg = eval_val()
    return {
        "init_val_logloss": init_ll,
        "init_val_ne": init_ne,
        "init_val_auc": init_auc,
        "init_val_ndcg10": init_ndcg,
        "final_val_logloss": fin_ll,
        "final_val_ne": fin_ne,
        "final_val_auc": fin_auc,
        "final_val_ndcg10": fin_ndcg,
        "epoch_losses": epoch_losses,
        "epoch_wall_ms": total_ms / epochs,
        "total_train_ms": total_ms,
    }


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--workdir", required=True)
    ap.add_argument("--device", default="cuda")
    ap.add_argument("--out-json", default="")
    args = ap.parse_args()
    if args.device == "cuda":
        if not torch.cuda.is_available():
            raise SystemExit("ERROR: --device cuda requested but torch.cuda.is_available() is False")
        dev = torch.device("cuda")
    elif args.device == "cpu":
        dev = torch.device("cpu")
    else:
        raise SystemExit(f"ERROR: unsupported --device {args.device!r}")
    torch.manual_seed(0)
    gpu_name = "cpu"
    cc = "cpu"
    cuda_ver = str(torch.version.cuda or "none")
    if args.device == "cuda":
        props = torch.cuda.get_device_properties(0)
        gpu_name = props.name
        cc = f"sm_{props.major}{props.minor}"
    res = {
        "device": str(dev),
        "gpu": gpu_name,
        "compute_capability": cc,
        "cuda_version": cuda_ver,
        "torch_version": torch.__version__.split("+")[0],
        "dlrm": run_dlrm_parity(args.workdir, dev),
        "hstu": run_hstu_parity(args.workdir, dev),
    }
    txt = json.dumps(res, indent=2)
    if args.out_json:
        with open(args.out_json, "w") as f:
            f.write(txt + "\n")
    print(txt)


if __name__ == "__main__":
    main()
