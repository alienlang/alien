#!/usr/bin/env python3
"""bench/vision/vision_py.py -- Vectorized Python/NumPy 2048x2048 CV benchmark arm."""
import math
import sys
import time
import numpy as np

W = 2048
H = 2048
NPIX = W * H
PI = 3.141592653589793


def fnv32_u8(arr: np.ndarray) -> int:
    # Fast chunked Python FNV-1a (only run outside timed kernel!).
    h = 2166136261
    for b in arr.tobytes():
        h = ((h ^ b) * 16777619) & 0xFFFFFFFF
    return h


def fnv32_i32(arr: np.ndarray) -> int:
    h = 2166136261
    for v in arr.ravel().tolist():
        h = ((h ^ (v & 0xFFFFFFFF)) * 16777619) & 0xFFFFFFFF
    return h


def make_bench_img() -> np.ndarray:
    # Exact same LCG sequence as Alien/C/Go/Node; generated outside timed loop.
    st = 20261206
    noise = np.empty(NPIX, dtype=np.int16)
    nlist = [0] * NPIX
    for i in range(NPIX):
        st = (st * 1103515245 + 12345) & 2147483647
        nlist[i] = ((st >> 16) % 13) - 6
    noise[:] = nlist
    ys = np.arange(H, dtype=np.int32)[:, None]
    xs = np.arange(W, dtype=np.int32)[None, :]
    xm = xs & 255
    ym = ys & 255
    base = 60 + (((xs + ys) * 110) >> 12)
    base = np.where((xm >= 160) & (xm < 220) & (ym >= 160) & (ym < 220), 25, base)
    base = np.where((xm >= 40) & (xm < 140) & (ym >= 40) & (ym < 140), 220, base)
    out = np.clip(base + noise.reshape(H, W), 0, 255).astype(np.uint8)
    return out


def build_gauss_half(sigma: float):
    r = max(1, math.ceil(3.0 * sigma))
    j = np.arange(r + 1, dtype=np.float64)
    kh = np.exp(-0.5 * (j * j) / (sigma * sigma))
    tot = kh[0] + 2.0 * kh[1:].sum()
    kh /= tot
    return kh, r


def sep_gauss_f64(arr: np.ndarray, sigma: float) -> np.ndarray:
    kh, r = build_gauss_half(sigma)
    p = np.pad(arr, ((0, 0), (r, r)), mode="edge")
    tmp = p[:, r : r + W] * kh[0]
    for j in range(1, r + 1):
        kj = kh[j]
        tmp += kj * p[:, r - j : r - j + W]
        tmp += kj * p[:, r + j : r + j + W]
    p2 = np.pad(tmp, ((r, r), (0, 0)), mode="edge")
    out = p2[r : r + H, :] * kh[0]
    for j in range(1, r + 1):
        kj = kh[j]
        out += kj * p2[r - j : r - j + H, :]
        out += kj * p2[r + j : r + j + H, :]
    return out


def run_gauss(src: np.ndarray) -> np.ndarray:
    out = sep_gauss_f64(src.astype(np.float64), 3.0)
    return np.floor(np.clip(out, 0.0, 255.0) + 0.5).astype(np.uint8)


def run_canny(src: np.ndarray) -> np.ndarray:
    blur = sep_gauss_f64(src.astype(np.float64), 1.4)
    gx = np.zeros((H, W), dtype=np.float64)
    gy = np.zeros((H, W), dtype=np.float64)
    gx[1:-1, 1:-1] = (
        (blur[:-2, 2:] - blur[:-2, :-2])
        + (blur[2:, 2:] - blur[2:, :-2])
        + 2.0 * (blur[1:-1, 2:] - blur[1:-1, :-2])
    )
    gy[1:-1, 1:-1] = (
        (blur[2:, :-2] - blur[:-2, :-2])
        + (blur[2:, 2:] - blur[:-2, 2:])
        + 2.0 * (blur[2:, 1:-1] - blur[:-2, 1:-1])
    )
    m2 = gx * gx + gy * gy
    ax = np.abs(gx)
    ay = np.abs(gy)
    d = np.full((H, W), 3, dtype=np.uint8)
    d[gx * gy > 0.0] = 1
    d[ay >= 2.414213562373095 * ax] = 2
    d[ay <= 0.41421356237309505 * ax] = 0
    v = m2[1:-1, 1:-1]
    dd = d[1:-1, 1:-1]
    n1 = np.where(
        dd == 0, m2[1:-1, :-2],
        np.where(dd == 1, m2[:-2, :-2], np.where(dd == 2, m2[:-2, 1:-1], m2[:-2, 2:])),
    )
    n2 = np.where(
        dd == 0, m2[1:-1, 2:],
        np.where(dd == 1, m2[2:, 2:], np.where(dd == 2, m2[2:, 1:-1], m2[2:, :-2])),
    )
    keep = (v >= 35.0 * 35.0) & (v >= n1) & (v >= n2)
    edges = np.zeros((H, W), dtype=np.uint8)
    inner = edges[1:-1, 1:-1]
    inner[keep] = 128
    inner[keep & (v >= 95.0 * 95.0)] = 255
    flat = edges.ravel().tolist()
    stk = [i for i, val in enumerate(flat) if val == 255]
    offs = (-W - 1, -W, -W + 1, -1, 1, W - 1, W, W + 1)
    while stk:
        idx = stk.pop()
        y = idx // W
        x = idx - y * W
        if x <= 0 or x >= W - 1 or y <= 0 or y >= H - 1:
            continue
        for off in offs:
            nb = idx + off
            if flat[nb] == 128:
                flat[nb] = 255
                stk.append(nb)
    res = np.array(flat, dtype=np.uint8).reshape(H, W)
    res[res == 128] = 0
    return res


def sinc_pi(x: float) -> float:
    ax = abs(x)
    if ax < 1e-12:
        return 1.0
    px = PI * ax
    return math.sin(px) / px


def lanczos3(x: float) -> float:
    ax = abs(x)
    return sinc_pi(ax) * sinc_pi(ax / 3.0) if ax < 3.0 else 0.0


def run_lanczos(src: np.ndarray) -> np.ndarray:
    dw, dh = 1024, 1024
    ratio, support, inv_scale = 2.0, 6.0, 0.5
    max_taps = 15
    lefts = np.empty(dw, dtype=np.int32)
    weights = np.zeros((dw, max_taps), dtype=np.float64)
    for i in range(dw):
        center = (i + 0.5) * ratio - 0.5
        left = max(0, min(W - 1, math.floor(center - support)))
        right = max(0, min(W - 1, math.ceil(center + support)))
        cnt = min(max_taps, right - left + 1)
        lefts[i] = left
        ws = np.array([lanczos3(((left + k) - center) * inv_scale) for k in range(cnt)], dtype=np.float64)
        ws /= ws.sum()
        weights[i, :cnt] = ws
    srcf = src.astype(np.float64)
    idx_x = np.clip(lefts[:, None] + np.arange(max_taps)[None, :], 0, W - 1)
    # Vectorized gather + multiply-add across all taps
    tmp = np.zeros((H, dw), dtype=np.float64)
    for k in range(max_taps):
        tmp += srcf[:, idx_x[:, k]] * weights[:, k][None, :]
    out = np.zeros((dh, dw), dtype=np.float64)
    for k in range(max_taps):
        out += tmp[idx_x[:, k], :] * weights[:, k][:, None]
    return np.floor(np.clip(out, 0.0, 255.0) + 0.5).astype(np.uint8)


def run_cc_harris(src: np.ndarray):
    hist = np.bincount(src.ravel(), minlength=256).astype(np.float64)
    w0 = np.cumsum(hist)
    w1 = float(NPIX) - w0
    m0 = np.cumsum(hist * np.arange(256, dtype=np.float64))
    tot = m0[-1]
    valid = (w0 > 0) & (w1 > 0)
    vb = np.full(256, -1.0)
    vb[valid] = w0[valid] * w1[valid] * ((m0[valid] / w0[valid] - (tot - m0[valid]) / w1[valid]) ** 2)
    otsu = int(np.argmax(vb))

    mask = (src > otsu).ravel().tolist()
    labels = [0] * NPIX
    parent = [0] * (NPIX // 2 + 16)
    next_id = 1
    for y in range(H):
        row = y * W
        for x in range(W):
            idx = row + x
            if not mask[idx]:
                continue
            ll = labels[idx - 1] if x > 0 else 0
            lu = labels[idx - W] if y > 0 else 0
            lul = labels[idx - W - 1] if (y > 0 and x > 0) else 0
            lur = labels[idx - W + 1] if (y > 0 and x + 1 < W) else 0
            base = ll or lu or lul or lur
            if base == 0:
                labels[idx] = next_id
                parent[next_id] = next_id
                next_id += 1
            else:
                for nb in (lu, lul, lur):
                    if nb and nb != base:
                        a, b = base, nb
                        while a != b:
                            pa, pb = parent[a], parent[b]
                            if pa == a and pb == b:
                                if a < b:
                                    parent[b] = a
                                else:
                                    parent[a] = b
                                break
                            if pa != a:
                                gpa = parent[pa]
                                parent[a] = gpa
                                a = gpa
                            else:
                                gpb = parent[pb]
                                parent[b] = gpb
                                b = gpb
                labels[idx] = base
    remap = [0] * next_id
    cnt = 0
    for i in range(1, next_id):
        if parent[i] == i:
            cnt += 1
            remap[i] = cnt
        else:
            remap[i] = remap[parent[i]]
    for i in range(NPIX):
        l = labels[i]
        if l:
            labels[i] = remap[l]
    lh = fnv32_i32(np.array(labels, dtype=np.int32))

    pad = np.pad(src.astype(np.float64), 1, mode="edge")
    sc = 4.901960784313726e-4
    ix = ((pad[:-2, 2:] - pad[:-2, :-2]) + (pad[2:, 2:] - pad[2:, :-2]) + 2.0 * (pad[1:-1, 2:] - pad[1:-1, :-2])) * sc
    iy = ((pad[2:, :-2] - pad[:-2, :-2]) + (pad[2:, 2:] - pad[:-2, 2:]) + 2.0 * (pad[2:, 1:-1] - pad[:-2, 1:-1])) * sc
    sxx = sep_gauss_f64(ix * ix, 1.5)
    syy = sep_gauss_f64(iy * iy, 1.5)
    sxy = sep_gauss_f64(ix * iy, 1.5)
    rmap = (sxx * syy - sxy * sxy) - 0.04 * (sxx + syy) ** 2
    v = rmap[1:-1, 1:-1]
    keep = (
        (v > 1e-4)
        & (v > rmap[:-2, :-2]) & (v > rmap[:-2, 1:-1]) & (v > rmap[:-2, 2:])
        & (v > rmap[1:-1, :-2]) & (v >= rmap[1:-1, 2:])
        & (v >= rmap[2:, :-2]) & (v >= rmap[2:, 1:-1]) & (v >= rmap[2:, 2:])
    )
    ys, xs = np.nonzero(keep)
    ys = ys + 1
    xs = xs + 1
    vals = rmap[ys, xs]
    cs = sorted(zip((-vals).tolist(), ys.tolist(), xs.tolist()))[:100000]
    k = min(len(cs), 100)
    ch = lh
    for i in range(k):
        ch = ((ch ^ cs[i][2]) * 16777619) & 0xFFFFFFFF
        ch = ((ch ^ cs[i][1]) * 16777619) & 0xFFFFFFFF
    return cnt, len(cs), ch


def main():
    wl = sys.argv[1] if len(sys.argv) > 1 else "all"
    reps = max(1, int(sys.argv[2])) if len(sys.argv) > 2 else 1
    src = make_bench_img()
    if wl in ("all", "gauss"):
        dst = run_gauss(src)
        t0 = time.perf_counter()
        for _ in range(reps):
            dst = run_gauss(src)
        ms = (time.perf_counter() - t0) * 1e3 / reps
        print(f"WL=gauss MS={ms:.4f} HASH={fnv32_u8(dst):08x} SUM={int(dst.sum())}")
    if wl in ("all", "canny"):
        dst = run_canny(src)
        t0 = time.perf_counter()
        for _ in range(reps):
            dst = run_canny(src)
        ms = (time.perf_counter() - t0) * 1e3 / reps
        print(f"WL=canny MS={ms:.4f} HASH={fnv32_u8(dst):08x} EDGES={int((dst == 255).sum())}")
    if wl in ("all", "lanczos"):
        dst = run_lanczos(src)
        t0 = time.perf_counter()
        for _ in range(reps):
            dst = run_lanczos(src)
        ms = (time.perf_counter() - t0) * 1e3 / reps
        print(f"WL=lanczos MS={ms:.4f} HASH={fnv32_u8(dst):08x} SUM={int(dst.sum())}")
    if wl in ("all", "cc_harris"):
        cc, nc, h = run_cc_harris(src)
        t0 = time.perf_counter()
        for _ in range(reps):
            cc, nc, h = run_cc_harris(src)
        ms = (time.perf_counter() - t0) * 1e3 / reps
        print(f"WL=cc_harris MS={ms:.4f} HASH={h:08x} CC={cc} CORNERS={nc}")


if __name__ == "__main__":
    main()
