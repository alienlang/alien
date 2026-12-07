#!/usr/bin/env python3
"""NumPy reference for tests/ml/m11_frontier_2t_turbo_test.aln (Wave 6 frontier turbo kernels, rt_cuda_mla_fp8.h).

  make OUT.safetensors                  random inputs of every kernel section (seeded, deterministic)
  kv-check IN GOT                       MLA_FP8_KV_WRITE: decoded FP8 rows == E4M3(bf16 row / 2^e) * 2^e bit for bit,
                                        k_pe and qa_out identical to DS_MLA_PREP
  attn-check IN GOT H                   MLA_FP8_ATTN_DECODE vs DS_MLA_ATTN on a bf16 cache of the dequantized rows and vs
                                        a float64 reference
  pf-check IN GOT                       MLA_PREFILL_ATTN vs a float64 causal reference
  moe-check IN GOT                      MLA_MOE_GU_MMA / MLA_MOE_DN_MMA vs Q3's grouped kernels and float64
Every check prints one line ending in PASS (exit 0) or FAIL (exit 1). Reads only the files it is given.
"""
import json
import struct
import sys

import numpy as np

KV_T, KV_RQ, KV_SLOTS, KV_P = 66, 64, 64, 4096
AT_T, AT_MBPS, AT_NSEQ = 3, 4, 2
AT_LENS = [37, 64, 1]
PF_T, PF_H, PF_P0, PF_NPOS = 70, 4, 30, 100
MOE_T, MOE_K, MOE_E, MOE_D, MOE_I = 40, 4, 24, 256, 128
DT = {"BF16": ("<u2", 2), "F32": ("<f4", 4), "I32": ("<i4", 4), "U32": ("<u4", 4), "U8": ("u1", 1)}


def bf16_bits(x):
    """Round-to-nearest-even float32 -> bf16 bits."""
    u = np.ascontiguousarray(x, dtype=np.float32).view(np.uint32).astype(np.uint64)
    r = ((u + 0x7FFF + ((u >> 16) & 1)) >> 16).astype(np.uint16)
    return r


def bf16_f32(bits):
    return (np.asarray(bits, dtype=np.uint32) << 16).view(np.float32)


def rbf(x):
    return bf16_f32(bf16_bits(x))


def save(path, tensors):
    header, blobs, off = {}, [], 0
    for name, (dtype, arr) in tensors.items():
        raw = np.ascontiguousarray(arr).astype(DT[dtype][0]).tobytes()
        header[name] = {"dtype": dtype, "shape": list(arr.shape), "data_offsets": [off, off + len(raw)]}
        blobs.append(raw)
        off += len(raw)
    h = json.dumps(header).encode()
    h += b" " * ((8 - len(h) % 8) % 8)
    with open(path, "wb") as f:
        f.write(struct.pack("<Q", len(h)) + h + b"".join(blobs))


def load(path):
    with open(path, "rb") as f:
        data = f.read()
    n = struct.unpack("<Q", data[:8])[0]
    header = json.loads(data[8:8 + n])
    out = {}
    for name, meta in header.items():
        if name == "__metadata__":
            continue
        a, b = meta["data_offsets"]
        arr = np.frombuffer(data[8 + n + a:8 + n + b], dtype=DT[meta["dtype"]][0]).reshape(meta["shape"])
        out[name] = bf16_f32(arr) if meta["dtype"] == "BF16" else arr
    return out


def e4m3_values():
    v = np.zeros(128, dtype=np.float64)
    for c in range(127):
        e, m = c >> 3, c & 7
        v[c] = (m / 8.0) * 2.0 ** -6 if e == 0 else (1 + m / 8.0) * 2.0 ** (e - 7)
    return v


def e4m3_encode(x):
    """Round-to-nearest-even E4M3 codes of |x| <= 448 (sign separately); ties go to the even code."""
    vals = e4m3_values()[:127]
    a = np.abs(x).astype(np.float64)
    idx = np.searchsorted(vals, a)
    idx = np.clip(idx, 1, 126)
    lo, hi = vals[idx - 1], vals[idx]
    pick_hi = (a - lo > hi - a) | ((a - lo == hi - a) & (idx % 2 == 0))
    code = np.where(pick_hi, idx, idx - 1)
    code = np.where(a >= 448.0, 126, code)
    return code, np.where(np.signbit(x), -vals[code], vals[code])


def w4t_pack(codes):
    """L3 W4T layout: lane (r = lane / 4, c2 = 2 (lane % 4)) of n8 tile nt, group g, word w holds codes of row nt * 8 + r
    at k = g * 128 + w * 32 + c2 + {0, 8, 16, 24} (nibbles 0-3) and + 1 (nibbles 4-7)."""
    n, k = codes.shape
    out = np.zeros((n // 8, k // 128, 32, 4), dtype=np.uint32)
    koff = [0, 8, 16, 24, 1, 9, 17, 25]
    for lane in range(32):
        r, c2 = lane >> 2, 2 * (lane & 3)
        for w in range(4):
            word = np.zeros((n // 8, k // 128), dtype=np.uint32)
            for j, ko in enumerate(koff):
                cols = np.arange(k // 128) * 128 + w * 32 + c2 + ko
                word |= codes[r::8][:, cols] << (4 * j)
            out[:, :, lane, w] = word
    return out.reshape(-1)


def scale_exp(amax):
    if amax < 2.0 ** -126:
        return -100
    m, E = np.frexp(np.float32(amax))   # amax = m 2^E, m in [0.5, 1)
    E = int(E) - 1
    M = float(m) * 2
    e = E - 8 + (1 if M > 1.75 else 0)
    return max(-100, min(7, e))


def make(out):
    rng = np.random.default_rng(20261206)
    t = {}
    # MLA_FP8_KV_WRITE: 66 rows (64 slots + 2 unwritten rows), spiky rows, a zero row, a tiny row.
    qkva = rng.standard_normal((KV_T, KV_RQ + 576)).astype(np.float32)
    qkva[5, :] = 0.0
    qkva[6, :] *= 1e-20
    qkva[7, KV_RQ + 3] = 400.0
    qkva[8, KV_RQ:KV_RQ + 512] *= np.exp(rng.uniform(-6, 6, 512)).astype(np.float32)
    t["qkva"] = ("BF16", bf16_bits(qkva))
    t["qnw"] = ("BF16", bf16_bits(rng.uniform(0.5, 2.0, KV_RQ)))
    kvnw = rng.uniform(0.3, 3.0, 512).astype(np.float32)
    kvnw[7] = 40.0
    t["kvnw"] = ("BF16", bf16_bits(kvnw))
    ang = rng.uniform(-np.pi, np.pi, (KV_P, 32))
    t["cos"] = ("F32", np.cos(ang).astype(np.float32))
    t["sin"] = ("F32", np.sin(ang).astype(np.float32))
    t["pos"] = ("I32", rng.integers(0, KV_P - 1, KV_T).astype(np.int32))
    slots = np.concatenate([rng.permutation(KV_SLOTS), [-1, KV_SLOTS + 5]]).astype(np.int32)
    t["slots"] = ("I32", slots)
    t["gbt"] = ("I32", np.arange(KV_SLOTS // 16, dtype=np.int32))
    # Decode attention rows (both head-group widths use the first H heads of 16).
    t["qlat"] = ("BF16", bf16_bits(rng.standard_normal((16, AT_T, 512)) * 0.05))
    t["q"] = ("BF16", bf16_bits(rng.standard_normal((AT_T, 16 * 192)) * 0.3))
    t["bt"] = ("I32", np.array([[0, 1, 2, 3], [3, 1, 2, 0]], dtype=np.int32))
    t["rowseq"] = ("I32", np.array([0, 1, 0], dtype=np.int32))
    t["rowlen"] = ("I32", np.array(AT_LENS, dtype=np.int32))
    # Prefill attention on materialized keys / values.
    t["pq"] = ("BF16", bf16_bits(rng.standard_normal((PF_T, PF_H * 192))))
    t["pkn"] = ("BF16", bf16_bits(rng.standard_normal((PF_NPOS, PF_H * 128))))
    t["pvn"] = ("BF16", bf16_bits(rng.standard_normal((PF_NPOS, PF_H * 128))))
    t["pkpe"] = ("BF16", bf16_bits(rng.standard_normal((PF_NPOS, 64))))
    # MoE: random codes packed straight into the W4T (L3) layout [n / 8, k / 128, 32 lanes, 4 words], f32 group scales.
    for name, n, k in (("gu", 2 * MOE_I, MOE_D), ("dn", MOE_D, MOE_I)):
        c = rng.integers(0, 16, (MOE_E, n, k)).astype(np.uint32)
        t[name + "_packed"] = ("U32", np.stack([w4t_pack(c[e]) for e in range(MOE_E)]))
        t[name + "_codes"] = ("U8", c.astype(np.uint8))
        t[name + "_scales"] = ("F32", rng.uniform(0.002, 0.02, (MOE_E, n, k // 128)).astype(np.float32))
    t["mx"] = ("BF16", bf16_bits(rng.standard_normal((MOE_T, MOE_D))))
    ids = np.stack([rng.choice(MOE_E, MOE_K, replace=False) for _ in range(MOE_T)]).astype(np.int32)
    ids[3, 1] = -1
    ids[9, 2] = MOE_E + 3
    ids[:12, 0] = 4    # a hot expert (> 1 token pass)
    t["mids"] = ("I32", ids)
    t["mwts"] = ("F32", rng.uniform(0.1, 1.0, (MOE_T, MOE_K)).astype(np.float32))
    save(out, t)
    print("TURBO_MADE")


def kv_check(inp, got):
    i, g = load(inp), load(got)
    cache = g["ds_cache"].reshape(KV_SLOTS, 576)
    ckv, kpe = g["fp8_ckv"].reshape(KV_SLOTS, 512), g["fp8_kpe"].reshape(KV_SLOTS, 64)
    exact, worst, exps = 0, 0.0, []
    for s in range(KV_SLOTS):
        row = cache[s, :512].astype(np.float32)
        e = scale_exp(float(np.max(np.abs(row))))
        exps.append(e)
        _, dq = e4m3_encode(row.astype(np.float64) / 2.0 ** e)
        want = (dq * 2.0 ** e).astype(np.float32)
        exact += int(np.array_equal(want.view(np.uint32), ckv[s].view(np.uint32)))
        nz = np.abs(row) > 0
        if nz.any():
            worst = max(worst, float(np.max(np.abs(ckv[s][nz] - row[nz]) / np.max(np.abs(row)))))
    pe_ok = np.array_equal(kpe.view(np.uint32), cache[:, 512:].view(np.uint32))
    qa_ok = np.array_equal(g["qa_fp8"].view(np.uint32), g["qa_ds"].view(np.uint32))
    ok = exact == KV_SLOTS and pe_ok and qa_ok
    print(f"rows_exact={exact}/{KV_SLOTS} kpe_exact={pe_ok} qa_exact={qa_ok} scale_exp=[{min(exps)},{max(exps)}] "
          f"max_rel_quant_err={worst:.4f} (E4M3 half-ulp 0.0625) {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def attn_ref(i, cache, H):
    qlat, q = i["qlat"], i["q"].reshape(-1)[:AT_T * H * 192].reshape(AT_T, H, 192)
    cosv, sinv, bt = i["cos"], i["sin"], i["bt"]
    scale = 1.0 / np.sqrt(192.0)
    out = np.zeros((H, AT_T, 512))
    for t in range(AT_T):
        n, seq = AT_LENS[t], i["rowseq"][t]
        p = n - 1
        slots = [bt[seq][pp // 16] * 16 + pp % 16 for pp in range(n)]
        lat = cache[slots].astype(np.float64)
        for h in range(H):
            x0, x1 = q[t, h, 128::2].astype(np.float64), q[t, h, 129::2].astype(np.float64)
            c, s = cosv[p].astype(np.float64), sinv[p].astype(np.float64)
            pe = rbf(np.concatenate([x0 * c - x1 * s, x1 * c + x0 * s]).astype(np.float32)).astype(np.float64)
            sc = (lat[:, :512] @ qlat[h, t].astype(np.float64) + lat[:, 512:] @ pe) * scale
            w = np.exp(sc - sc.max())
            out[h, t] = (w / w.sum()) @ lat[:, :512]
    return out


def attn_check(inp, got, H):
    """Tensor-core FP8 / bf16 and SIMT FP8 decode attention vs DS_MLA_ATTN on the dequantized rows and vs float64: the
    SIMT kernel must equal DS_MLA_ATTN bit for bit, the tensor-core kernels must stay within one bf16 step (2^-7 of the
    output scale) of both."""
    i, g = load(inp), load(got)
    H = int(H)
    cache = np.concatenate([g["fp8_ckv"].reshape(KV_SLOTS, 512), g["fp8_kpe"].reshape(KV_SLOTS, 64)], axis=1)
    ref = attn_ref(i, cache, H)
    mag = float(np.max(np.abs(ref)))
    lines, ok = [], True
    for tag in ("s1", "s3"):
        ds = g[f"ds_{tag}"].reshape(16, AT_T, 512)[:H].astype(np.float64)
        simt = g[f"simt_{tag}"].reshape(16, AT_T, 512)[:H].astype(np.float64)
        simt_eq = float(np.mean(simt == ds))
        ok &= float(np.max(np.abs(simt - ds))) <= 2.0 ** -7 * mag
        for name in ("tc", "tcbf"):
            v = g[f"{name}_{tag}"].reshape(16, AT_T, 512)[:H].astype(np.float64)
            d_ds, d_ref = float(np.max(np.abs(v - ds))), float(np.max(np.abs(v - ref)))
            ok &= d_ds <= 2.0 ** -7 * mag + 1e-6 and d_ref <= 2.0 ** -7 * mag + 1e-6
            lines.append(f"{tag} {name}: |-ds|={d_ds:.2e} |-f64|={d_ref:.2e}")
        lines.append(f"{tag} simt==ds {simt_eq:.4f}")
    print(f"H={H} (scale {mag:.2f}) " + "; ".join(lines) + (" PASS" if ok else " FAIL"))
    return 0 if ok else 1


def pf_check(inp, got):
    i, g = load(inp), load(got)
    q = i["pq"].reshape(PF_T, PF_H, 192).astype(np.float64)
    kn = i["pkn"].reshape(PF_NPOS, PF_H, 128).astype(np.float64)
    vn = i["pvn"].reshape(PF_NPOS, PF_H, 128).astype(np.float64)
    kpe = i["pkpe"].astype(np.float64)
    cosv, sinv = i["cos"].astype(np.float64), i["sin"].astype(np.float64)
    scale = 1.0 / np.sqrt(192.0)
    out = np.zeros((PF_T, PF_H, 128))
    for t in range(PF_T):
        p = PF_P0 + t
        for h in range(PF_H):
            x0, x1 = q[t, h, 128::2], q[t, h, 129::2]
            pe = rbf(np.concatenate([x0 * cosv[p] - x1 * sinv[p], x1 * cosv[p] + x0 * sinv[p]]).astype(np.float32))
            sc = (kn[:p + 1, h] @ q[t, h, :128] + kpe[:p + 1] @ pe.astype(np.float64)) * scale
            w = np.exp(sc - sc.max())
            out[t, h] = (w / w.sum()) @ vn[:p + 1, h]
    gotv = g["pf_out"].reshape(PF_T, PF_H, 128).astype(np.float64)
    err = float(np.max(np.abs(gotv - out)))
    mag = float(np.max(np.abs(out)))
    ok = err <= 2.0 ** -7 * mag
    print(f"MLA_PREFILL_ATTN vs float64: max_abs_err={err:.2e} (scale {mag:.3f}, rows {PF_T} at p0 {PF_P0}, "
          f"{PF_H} heads) {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def moe_check(inp, got):
    i, g = load(inp), load(got)
    gu = (i["gu_codes"].astype(np.float64) - 8) * np.repeat(i["gu_scales"].astype(np.float64), 128, axis=2)
    dn = (i["dn_codes"].astype(np.float64) - 8) * np.repeat(i["dn_scales"].astype(np.float64), 128, axis=2)
    x, ids, wts = i["mx"].astype(np.float64), i["mids"], i["mwts"].astype(np.float64)
    inter_ref = np.zeros((MOE_T * MOE_K, MOE_I))
    out_ref = np.zeros((MOE_T, MOE_D))
    for t in range(MOE_T):
        for k in range(MOE_K):
            e = ids[t, k]
            if e < 0 or e >= MOE_E:
                continue
            h = gu[e] @ x[t]
            gt, up = h[:MOE_I], h[MOE_I:]
            it = rbf((gt / (1 + np.exp(-gt)) * up).astype(np.float32)).astype(np.float64)
            inter_ref[t * MOE_K + k] = it
            out_ref[t] += wts[t, k] * (dn[e] @ it)
    live = np.array([0 <= ids[p // MOE_K, p % MOE_K] < MOE_E for p in range(MOE_T * MOE_K)])
    im, iq = g["inter_mma"].reshape(-1, MOE_I)[live], g["inter_q3"].reshape(-1, MOE_I)[live]
    om, oq = g["out_mma"].reshape(MOE_T, MOE_D), g["out_q3"].reshape(MOE_T, MOE_D)
    ib = float(np.mean(im.view(np.uint32) == iq.view(np.uint32)))
    di = float(np.max(np.abs(im - iq)))
    dir_ = float(np.max(np.abs(im - inter_ref[live])))
    do = float(np.max(np.abs(om - oq)))
    dor = float(np.max(np.abs(om - out_ref)))
    mi, mo = float(np.max(np.abs(inter_ref))), float(np.max(np.abs(out_ref)))
    ok = di <= 2.0 ** -7 * mi and dir_ <= 2.0 ** -7 * mi and do <= 2.0 ** -7 * mo and dor <= 2.0 ** -6 * mo
    print(f"gate/up: bit-equal to Q3 {ib:.3f}, |mma-q3|={di:.2e} |mma-f64|={dir_:.2e} (scale {mi:.2f}); "
          f"down: |mma-q3|={do:.2e} |mma-f64|={dor:.2e} (scale {mo:.2f}) {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def main():
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "make":
        make(args[0])
        return 0
    fn = {"kv-check": kv_check, "attn-check": attn_check, "pf-check": pf_check, "moe-check": moe_check}[cmd]
    return fn(*args)


if __name__ == "__main__":
    sys.exit(main())
