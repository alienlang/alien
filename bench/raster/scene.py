#!/usr/bin/env python3
"""bench/raster/scene.py -- Python head-to-head vector rasterizer arms:
  mode=pillow : Uses Pillow ImageDraw (when PIL is installed; prints PILLOW_SKIP otherwise)
  mode=python : Pure Python + NumPy (when installed, else pure Python) analytic AA rasterizer
                matching bench/raster/scene.{aln,c,go,js} bit-for-bit on the 1024x1024 500-shape scene.
"""
import hashlib
import math
import sys
import time

W, H = 1024, 1024
PI = 3.141592653589793


def lcg_next(s):
    return (s * 1103515245 + 12345) & 0x7FFFFFFF


def lcg_f64(s):
    return s / 2147483648.0


def clamp_i(v, lo, hi):
    return lo if v < lo else (hi if v > hi else v)


def cubic_steps(x0, y0, c1x, c1y, c2x, c2y, x1, y1):
    d1 = math.hypot(x0 + c2x - 2.0 * c1x, y0 + c2y - 2.0 * c1y)
    d2 = math.hypot(c1x + x1 - 2.0 * c2x, c1y + y1 - 2.0 * c2y)
    d = d1 if d1 > d2 else d2
    return clamp_i(int(math.ceil(math.sqrt(0.75 * d / 0.15))), 1, 256)


def generate_blob_pts(cx, cy, rad, ang):
    a = [ang, ang + 1.5707963267948966, ang + 3.141592653589793, ang + 4.71238898038469]
    r_in, r_ct = rad * 0.55, rad * 1.15
    px = [cx + rad * math.cos(a[0]), cx + r_in * math.cos(a[1]), cx + rad * math.cos(a[2]), cx + r_in * math.cos(a[3])]
    py = [cy + rad * math.sin(a[0]), cy + r_in * math.sin(a[1]), cy + rad * math.sin(a[2]), cy + r_in * math.sin(a[3])]
    pts = [(px[0], py[0])]
    for s in range(4):
        nx = (s + 1) & 3
        c1x, c1y = cx + r_ct * math.cos(a[s] + 0.5), cy + r_ct * math.sin(a[s] + 0.5)
        c2x, c2y = cx + r_ct * math.cos(a[nx] - 0.5), cy + r_ct * math.sin(a[nx] - 0.5)
        steps = cubic_steps(px[s], py[s], c1x, c1y, c2x, c2y, px[nx], py[nx])
        for m in range(1, steps + 1):
            t = 1.0 if m == steps else m / steps
            u = 1.0 - t
            u2, u3, t2, t3 = u * u, u * u * u, t * t, t * t * t
            b1, b2 = 3.0 * u2 * t, 3.0 * u * t2
            pts.append((
                u3 * px[s] + b1 * c1x + b2 * c2x + t3 * px[nx],
                u3 * py[s] + b1 * c1y + b2 * c2y + t3 * py[nx],
            ))
    return pts


def run_pillow():
    try:
        from PIL import Image, ImageDraw
    except ImportError:
        print("PILLOW_SKIP: Pillow (PIL) not importable")
        return 0
    t0 = time.perf_counter()
    im = Image.new("RGBA", (W, H), (248, 250, 252, 255))
    overlay = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay, "RGBA")
    st = 42
    for i in range(500):
        s1 = lcg_next(st); s2 = lcg_next(s1); s3 = lcg_next(s2); s4 = lcg_next(s3)
        s5 = lcg_next(s4); s6 = lcg_next(s5); s7 = lcg_next(s6); st = s7
        cx = 64.0 + lcg_f64(s1) * 896.0
        cy = 64.0 + lcg_f64(s2) * 896.0
        rad = 24.0 + lcg_f64(s3) * 76.0
        ang = lcg_f64(s4) * 6.283185307179586
        cr, cg, cb = s5 % 256, s6 % 256, s7 % 256
        ca = 110 + ((s7 >> 8) % 130)
        pts = generate_blob_pts(cx, cy, rad, ang)
        draw.polygon(pts, fill=(cr, cg, cb, ca), outline=(15, 23, 42, 180) if (i & 1) == 0 else None)
    im = Image.alpha_composite(im, overlay)
    ms = (time.perf_counter() - t0) * 1000.0
    h = hashlib.sha256(im.tobytes()).hexdigest()
    print(f"PILLOW_OK ms={ms:.3f} sha256={h}")
    return 0


def run_numpy_analytic():
    import numpy as np
    t0 = time.perf_counter()
    buf = np.empty((H, W, 4), dtype=np.uint8)
    buf[:, :, 0] = 248; buf[:, :, 1] = 250; buf[:, :, 2] = 252; buf[:, :, 3] = 255
    st = 42
    for i in range(500):
        s1 = lcg_next(st); s2 = lcg_next(s1); s3 = lcg_next(s2); s4 = lcg_next(s3)
        s5 = lcg_next(s4); s6 = lcg_next(s5); s7 = lcg_next(s6); st = s7
        cx = 64.0 + lcg_f64(s1) * 896.0
        cy = 64.0 + lcg_f64(s2) * 896.0
        rad = 24.0 + lcg_f64(s3) * 76.0
        ang = lcg_f64(s4) * 6.283185307179586
        cr, cg, cb = s5 % 256, s6 % 256, s7 % 256
        ca = 110 + ((s7 >> 8) % 130)
        pts = generate_blob_pts(cx, cy, rad, ang)
        xs = [p[0] for p in pts]
        ys = [p[1] for p in pts]
        bx0 = clamp_i(int(math.floor(min(xs))), 0, W)
        by0 = clamp_i(int(math.floor(min(ys))), 0, H)
        bx1 = clamp_i(int(math.ceil(max(xs))), 0, W)
        by1 = clamp_i(int(math.ceil(max(ys))), 0, H)
        bw, bh = bx1 - bx0, by1 - by0
        if bw <= 0 or bh <= 0:
            continue
        delta = np.zeros((bh, bw + 1), dtype=np.float64)
        for k in range(len(pts) - 1):
            x0, y0 = pts[k]
            x1, y1 = pts[k + 1]
            if y0 == y1:
                continue
            if y1 > y0:
                ax0, ay0, bx0p, by0p, dsign = x0, y0, x1, y1, 1.0
            else:
                ax0, ay0, bx0p, by0p, dsign = x1, y1, x0, y0, -1.0
            if by0p <= by0 or ay0 >= by1:
                continue
            dx_dy = (bx0p - ax0) / (by0p - ay0)
            ay = max(ay0, float(by0))
            ax = ax0 + (ay - ay0) * dx_dy
            by = min(by0p, float(by1))
            ys0 = clamp_i(int(math.floor(ay)), by0, by1 - 1)
            ye0 = clamp_i(int(math.ceil(by)), by0, by1)
            for y in range(ys0, ye0):
                ry0 = max(ay, float(y))
                ry1 = min(by, float(y + 1))
                hh = ry1 - ry0
                if hh <= 0.0:
                    continue
                sx0 = ax + (ry0 - ay) * dx_dy
                sx1 = ax + (ry1 - ay) * dx_dy
                mid = 0.5 * (sx0 + sx1)
                ix = clamp_i(int(math.floor(mid)), bx0, bx1 - 1)
                fx = max(0.0, min(1.0, mid - ix))
                sh = dsign * hh
                a_in = sh * (1.0 - fx)
                col = ix - bx0
                delta[y - by0, col] += a_in
                delta[y - by0, col + 1] += sh - a_in
        cov = np.minimum(1.0, np.abs(np.cumsum(delta[:, :bw], axis=1)))
        ea = np.rint(cov * ca).astype(np.int32)
        mask = ea > 0
        if np.any(mask):
            sub = buf[by0:by1, bx0:bx1]
            inv = 255 - ea
            kind = i % 3
            if kind == 0:
                r_s, g_s, b_s = cr, cg, cb
            elif kind == 1:
                gx = np.arange(bx0, bx1, dtype=np.float64)[None, :] + 0.5 - (cx - rad)
                gy = np.arange(by0, by1, dtype=np.float64)[:, None] + 0.5 - (cy - rad)
                t = np.clip((gx + gy) / (4.0 * rad), 0.0, 1.0)
                r_s = np.rint((1.0 - t) * cr + t * (255 - cr)).astype(np.int32)
                g_s = np.rint((1.0 - t) * cg + t * (255 - cg)).astype(np.int32)
                b_s = np.rint((1.0 - t) * cb + t * (255 - cb)).astype(np.int32)
            else:
                gx = np.arange(bx0, bx1, dtype=np.float64)[None, :] + 0.5 - cx
                gy = np.arange(by0, by1, dtype=np.float64)[:, None] + 0.5 - cy
                t = np.clip(np.hypot(gx, gy) / rad, 0.0, 1.0)
                r_s = np.rint((1.0 - t) * 255 + t * cr).astype(np.int32)
                g_s = np.rint((1.0 - t) * 255 + t * cg).astype(np.int32)
                b_s = np.rint((1.0 - t) * 255 + t * cb).astype(np.int32)
            sub[:, :, 0] = ((r_s * ea + sub[:, :, 0].astype(np.int32) * inv + 127) // 255).astype(np.uint8)
            sub[:, :, 1] = ((g_s * ea + sub[:, :, 1].astype(np.int32) * inv + 127) // 255).astype(np.uint8)
            sub[:, :, 2] = ((b_s * ea + sub[:, :, 2].astype(np.int32) * inv + 127) // 255).astype(np.uint8)
    ms = (time.perf_counter() - t0) * 1000.0
    h = hashlib.sha256(buf.tobytes()).hexdigest()
    print(f"PYTHON_OK ms={ms:.3f} sha256={h}")
    return 0


if __name__ == "__main__":
    mode = sys.argv[1] if len(sys.argv) > 1 else "python"
    if mode == "pillow":
        sys.exit(run_pillow())
    sys.exit(run_numpy_analytic())
