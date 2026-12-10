#!/usr/bin/env python3
"""NumPy reference for tests/ml/m11_moe_w4_tc_test.aln (zero-repack tensor-core W4 MoE kernels, rt_cuda_moe_w4_tc.h).

  make OUT.safetensors     three seeded cases on the same W4T expert stacks for DSTC_ and the SIMT grouped kernels:
                           a: E 384 (Kimi-wide), D 640 (a 4-group stage tail), I 128, top-8, T 24 (8-token passes)
                           b: E 64, D 1024, I 128, top-8, T 320 with a hot expert and skipped ids (32-token passes)
                           c: E 8, D 512, I 384 (the any-I down kernel), top-2, T 40
  check IN GOT CASE        DSTC_ (tc) vs the SIMT grouped kernels (simt) on the same weights: cosine >= 0.99999 for
                           inter and out, both within 2^-7 / 2^-6 of the output scale of a float64 reference, and a
                           CUDA-Graph replay (graph) bit-identical to the eager tc output
  slice-check GOT...       live layer slices of a real checkpoint (one file per rank): tc vs simt cosine >= 0.99999 for
                           inter and out
Every check prints one line ending in PASS (exit 0) or FAIL (exit 1). Reads only the files it is given.
"""
import json
import struct
import sys

import numpy as np

CASES = {"a": dict(E=384, D=640, I=128, K=8, T=24), "b": dict(E=64, D=1024, I=128, K=8, T=320),
         "c": dict(E=8, D=512, I=384, K=2, T=40), "d": dict(E=128, D=2048, I=256, K=8, T=8)}
DT = {"BF16": ("<u2", 2), "F32": ("<f4", 4), "I32": ("<i4", 4), "U32": ("<u4", 4), "U8": ("u1", 1)}
COS_MIN = 0.99999


def bf16_bits(x):
    u = np.ascontiguousarray(x, dtype=np.float32).view(np.uint32).astype(np.uint64)
    return ((u + 0x7FFF + ((u >> 16) & 1)) >> 16).astype(np.uint16)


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


def load(path, raw=False):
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
        out[name] = bf16_f32(arr) if meta["dtype"] == "BF16" and not raw else arr
    return out


def w4t_pack(codes):
    """L3 W4T layout: lane (r = lane / 4, c2 = 2 (lane % 4)) of n8 tile nt, group g, word w holds codes of row
    nt * 8 + r at k = g * 128 + w * 32 + c2 + {0, 8, 16, 24} (nibbles 0-3) and + 1 (nibbles 4-7)."""
    n, k = codes.shape
    out = np.zeros((n // 8, k // 128, 32, 4), dtype=np.uint32)
    koff = [0, 8, 16, 24, 1, 9, 17, 25]
    for lane in range(32):
        r, c2 = lane >> 2, 2 * (lane & 3)
        for w in range(4):
            word = np.zeros((n // 8, k // 128), dtype=np.uint32)
            for j, ko in enumerate(koff):
                cols = np.arange(k // 128) * 128 + w * 32 + c2 + ko
                word |= codes[r::8][:, cols].astype(np.uint32) << (4 * j)
            out[:, :, lane, w] = word
    return out.reshape(-1)


def stack(rng, E, rows, cols, scale):
    codes = rng.integers(0, 16, size=(E, rows, cols), dtype=np.uint8)
    scales = (scale * (0.5 + rng.random((E, rows, cols // 128)))).astype(np.float32)
    packed = np.concatenate([w4t_pack(codes[e]) for e in range(E)])
    return codes, scales, packed


def routing(rng, c, case):
    T, E, K = c["T"], c["E"], c["K"]
    ids = np.zeros((T, K), dtype=np.int32)
    for t in range(T):
        pick = list(rng.choice(E, size=K, replace=False))
        if case == "b" and t % 5 != 4 and 5 not in pick:
            pick[0] = 5                                   # hot expert: ~80% of the tokens
        ids[t] = pick
    if case == "b":
        ids[3, 2] = -1                                    # skipped pairs (other ranks' experts)
        ids[17, 7] = E + 3
    wts = (0.05 + 0.3 * rng.random((T, K))).astype(np.float32)
    return ids, wts


def make(out):
    rng = np.random.default_rng(20261207)
    t = {}
    for case, c in CASES.items():
        E, D, I = c["E"], c["D"], c["I"]
        gc, gs, gp = stack(rng, E, 2 * I, D, 0.02)
        dc, ds, dp = stack(rng, E, D, I, 0.02)
        ids, wts = routing(rng, c, case)
        x = (rng.standard_normal((c["T"], D)) * 0.5).astype(np.float32)
        t.update({f"{case}_gu_codes": ("U8", gc), f"{case}_gu_scales": ("F32", gs), f"{case}_gu_packed": ("U32", gp),
                  f"{case}_dn_codes": ("U8", dc), f"{case}_dn_scales": ("F32", ds), f"{case}_dn_packed": ("U32", dp),
                  f"{case}_ids": ("I32", ids), f"{case}_wts": ("F32", wts), f"{case}_x": ("BF16", bf16_bits(x))})
    for name, E in (("rk", 384), ("rd", 256)):            # routing logits with exact ties
        lg = (rng.standard_normal((64, E)) * 2).astype(np.float32)
        lg[:, 7] = lg[:, 3]
        lg[5, :] = lg[5, 0]
        t[name + "_logits"] = ("F32", lg)
        t[name + "_bias"] = ("F32", (rng.standard_normal(E) * 0.01).astype(np.float32))
    save(out, t)
    print("MOE_TC_MADE " + " ".join(f"{k}:E{c['E']}xD{c['D']}xI{c['I']}xK{c['K']}xT{c['T']}" for k, c in CASES.items()))
    return 0


def cos(a, b):
    a, b = a.astype(np.float64).ravel(), b.astype(np.float64).ravel()
    return float(a @ b / max(np.sqrt((a @ a) * (b @ b)), 1e-300))


def check(inp, got, case):
    c = CASES[case]
    T, E, K, D, I = c["T"], c["E"], c["K"], c["D"], c["I"]
    i, g = load(inp), load(got)
    graw = load(got, raw=True)
    p = case + "_"
    gu = (i[p + "gu_codes"].astype(np.float64) - 8) * np.repeat(i[p + "gu_scales"].astype(np.float64), 128, axis=2)
    dn = (i[p + "dn_codes"].astype(np.float64) - 8) * np.repeat(i[p + "dn_scales"].astype(np.float64), 128, axis=2)
    x, ids, wts = i[p + "x"].astype(np.float64), i[p + "ids"], i[p + "wts"].astype(np.float64)
    inter_ref, out_ref = np.zeros((T * K, I)), np.zeros((T, D))
    live = np.zeros(T * K, dtype=bool)
    for t in range(T):
        for k in range(K):
            e = ids[t, k]
            if e < 0 or e >= E:
                continue
            live[t * K + k] = True
            h = gu[e] @ x[t]
            gt, up = h[:I], h[I:]
            it = rbf((gt / (1 + np.exp(-gt)) * up).astype(np.float32)).astype(np.float64)
            inter_ref[t * K + k] = it
            out_ref[t] += wts[t, k] * (dn[e] @ it)
    it_, is_ = g["inter_tc"].reshape(-1, I)[live], g["inter_simt"].reshape(-1, I)[live]
    ot, os_ = g["out_tc"].reshape(T, D), g["out_simt"].reshape(T, D)
    ci, co = cos(it_, is_), cos(ot, os_)
    mi, mo = float(np.max(np.abs(inter_ref))), float(np.max(np.abs(out_ref)))
    ei, eo = float(np.max(np.abs(it_ - inter_ref[live]))), float(np.max(np.abs(ot - out_ref)))
    same_graph = bool(np.array_equal(graw["out_tc"], graw["out_graph"]))
    bit_i = float(np.mean(it_.view(np.uint32) == is_.view(np.uint32)))
    ok = ci >= COS_MIN and co >= COS_MIN and ei <= 2.0 ** -7 * mi and eo <= 2.0 ** -6 * mo and same_graph
    print(f"case {case} (E {E}, D {D}, I {I}, top-{K}, T {T}, {int(live.sum())} live pairs): cos(tc, simt) inter "
          f"{ci:.9f} out {co:.9f}; inter bit-equal {bit_i:.3f}; |tc-f64| inter {ei:.2e} (scale {mi:.2f}) out "
          f"{eo:.2e} (scale {mo:.2f}); graph == eager {same_graph} {'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def slice_check(*gots):
    """Every rank's slice file: tc vs simt cosine of inter (routed pairs) and out (this rank's partial)."""
    worst = (1.0, 1.0)
    ok = True
    for got in gots:
        g = load(got)
        live = g["ids"].reshape(-1) >= 0
        I = g["inter_tc"].shape[-1]
        it_, is_ = g["inter_tc"].reshape(-1, I)[live], g["inter_simt"].reshape(-1, I)[live]
        ci, co = cos(it_, is_), cos(g["out_tc"], g["out_simt"])
        worst = (min(worst[0], ci), min(worst[1], co))
        ok = ok and ci >= COS_MIN and co >= COS_MIN
        bit = float(np.mean(it_.view(np.uint32) == is_.view(np.uint32)))
        do = float(np.max(np.abs(g["out_tc"].astype(np.float64) - g["out_simt"])))
        print(f"  {got.rsplit('/', 1)[-1]}: {int(live.sum())} pairs, inter {I} wide: cos inter {ci:.9f} (bit-equal "
              f"{bit:.4f}) out {co:.9f}, max|out diff| {do:.2e} (scale {float(np.max(np.abs(g['out_simt']))):.2f})")
    print(f"live layer slice, {len(gots)} rank files: worst cos(tc, simt) inter {worst[0]:.9f} out {worst[1]:.9f} "
          f"{'PASS' if ok else 'FAIL'}")
    return 0 if ok else 1


def main():
    cmd, args = sys.argv[1], sys.argv[2:]
    if cmd == "make":
        return make(args[0])
    if cmd == "check":
        return check(*args)
    if cmd == "slice-check":
        return slice_check(*args)
    print(f"unknown command {cmd} FAIL")
    return 1


if __name__ == "__main__":
    sys.exit(main())
