"""Standalone Python 3 stdlib benchmark baseline for GIF89a, VP8L lossless WebP, and BMP24/32."""
import hashlib
import os
import struct
import sys
import time

REV8 = bytes(int(f"{i:08b}"[::-1], 2) for i in range(256))


def rev9(sym):
    c = sym + 232
    return ((c & 1) << 8) | REV8[c >> 1]


def decode_gif_all(s, verify):
    n = len(s)
    sw, sh, flags, bg_idx = struct.unpack_from("<HHBB", s, 6)
    gct_n = (2 << (flags & 7)) if (flags & 0x80) else 0
    p = 13
    gct = [b"\x00\x00\x00\x00"] * 256
    for i in range(gct_n):
        gct[i] = bytes((s[p], s[p + 1], s[p + 2], 255))
        p += 3
    bg = gct[bg_idx] if bg_idx < gct_n else b"\x00\x00\x00\x00"
    canvas = bytearray(bg * (sw * sh))
    prev = bytearray(len(canvas))
    hashes = bytearray() if verify else None
    sink = 0
    disposal, trans = 0, -1

    while p < n:
        tag = s[p]
        p += 1
        if tag == 0x3B:
            break
        if tag == 0x21:
            label = s[p]
            p += 1
            if label == 0xF9 and s[p] == 4:
                gf = s[p + 1]
                disposal = (gf >> 2) & 7
                trans = s[p + 4] if (gf & 1) else -1
                p += 6
            else:
                while p < n and s[p] != 0:
                    p += 1 + s[p]
                if p < n:
                    p += 1
                if label == 1:
                    disposal, trans = 0, -1
            continue
        left, top, tw, th, iflags = struct.unpack_from("<HHHHB", s, p)
        p += 9
        pal = gct
        if iflags & 0x80:
            lct_n = 2 << (iflags & 7)
            lct = [b"\x00\x00\x00\x00"] * 256
            for i in range(lct_n):
                lct[i] = bytes((s[p], s[p + 1], s[p + 2], 255))
                p += 3
            pal = lct
        min_bits = s[p]
        p += 1
        chunks = []
        while p < n and s[p] != 0:
            k = s[p]
            chunks.append(s[p + 1 : p + 1 + k])
            p += 1 + k
        if p < n:
            p += 1
        stream = b"".join(chunks)
        clear = 1 << min_bits
        eoi = clear + 1
        width = min_bits + 1
        mask = (1 << width) - 1
        dict_tbl = [bytes((i,)) for i in range(clear)] + [b"", b""]
        out = bytearray()
        bb, bits, bp, slen = 0, 0, 0, len(stream)
        prev_entry = None
        while True:
            while bits < width and bp < slen:
                bb |= stream[bp] << bits
                bits += 8
                bp += 1
            if bits < width:
                break
            code = bb & mask
            bb >>= width
            bits -= width
            if code == clear:
                width = min_bits + 1
                mask = (1 << width) - 1
                del dict_tbl[eoi + 1 :]
                prev_entry = None
                continue
            if code == eoi:
                break
            if code < len(dict_tbl):
                entry = dict_tbl[code]
            else:
                entry = prev_entry + prev_entry[:1]
            out.extend(entry)
            if prev_entry is not None and len(dict_tbl) < 4096:
                dict_tbl.append(prev_entry + entry[:1])
                if width < 12 and len(dict_tbl) == (1 << width):
                    width += 1
                    mask = (1 << width) - 1
            prev_entry = entry

        if disposal == 3:
            prev[:] = canvas
        row_order = (
            range(th)
            if (iflags & 0x40) == 0
            else [
                y
                for st, step in ((0, 8), (4, 8), (2, 4), (1, 2))
                for y in range(st, th, step)
            ]
        )
        idx = 0
        for y in row_order:
            base = ((top + y) * sw + left) * 4
            for x in range(tw):
                c = out[idx]
                idx += 1
                if c != trans:
                    canvas[base + x * 4 : base + x * 4 + 4] = pal[c]
        if verify:
            hashes.extend(hashlib.sha256(canvas).digest())
        else:
            sink += canvas[0] + canvas[-1]
        if disposal == 3:
            canvas[:] = prev
        elif disposal == 2:
            fill = bg * tw
            for y in range(th):
                base = ((top + y) * sw + left) * 4
                canvas[base : base + tw * 4] = fill
        disposal, trans = 0, -1
    return bytes(hashes) if verify else sink


def encode_gif_single(rgba, w, h):
    n = w * h
    counts = {}
    repr_rgb = {}
    for o in range(0, n * 4, 4):
        r, g, b = rgba[o], rgba[o + 1], rgba[o + 2]
        k = (r >> 4) | (g & 0xF0) | ((b & 0xF0) << 4)
        if k in counts:
            counts[k] += 1
        else:
            counts[k] = 1
            repr_rgb[k] = (r, g, b)
    top = sorted(counts.items(), key=lambda kv: (-kv[1], kv[0]))[:256]
    pal = [repr_rgb[k] for k, _ in top] or [(0, 0, 0)]
    while len(pal) < 256:
        pal.append(pal[-1])
    lut = bytearray(4096)
    for i in range(4096):
        cr, cg, cb = ((i & 15) << 4) + 8, ((i >> 4) & 15) * 16 + 8, ((i >> 8) & 15) * 16 + 8
        best, bd = 0, 1 << 30
        for j, (pr, pg, pb) in enumerate(pal):
            d = (cr - pr) ** 2 + (cg - pg) ** 2 + (cb - pb) ** 2
            if d < bd:
                bd, best = d, j
                if d == 0:
                    break
        lut[i] = best
    for i in range(255, -1, -1):
        pr, pg, pb = pal[i]
        lut[(pr >> 4) | (pg & 0xF0) | ((pb & 0xF0) << 4)] = i
    idx = bytearray(n)
    for i in range(n):
        o = i * 4
        idx[i] = lut[(rgba[o] >> 4) | (rgba[o + 1] & 0xF0) | ((rgba[o + 2] & 0xF0) << 4)]
    lzw = bytearray()
    tab = {}
    bb, bits, width, nxt, pref = 256, 9, 9, 258, idx[0]
    if bits >= 8:
        lzw.append(bb & 255)
        bb >>= 8
        bits -= 8
    for i in range(1, n):
        lit = idx[i]
        key = (pref << 8) | lit
        hit = tab.get(key)
        if hit is not None:
            pref = hit
        else:
            bb |= pref << bits
            bits += width
            while bits >= 8:
                lzw.append(bb & 255)
                bb >>= 8
                bits -= 8
            if nxt == 4096:
                bb |= 256 << bits
                bits += width
                while bits >= 8:
                    lzw.append(bb & 255)
                    bb >>= 8
                    bits -= 8
                width, nxt = 9, 258
                tab.clear()
            else:
                tab[key] = nxt
                if width < 12 and nxt == (1 << width):
                    width += 1
                nxt += 1
            pref = lit
    bb |= pref << bits
    bits += width
    if width < 12 and nxt == (1 << width):
        width += 1
    bb |= 257 << bits
    bits += width
    while bits > 0:
        lzw.append(bb & 255)
        bb >>= 8
        bits -= 8
    out = bytearray(b"GIF89a")
    out.extend(struct.pack("<HHBBB", w, h, 112, 0, 0))
    out.extend(struct.pack("<BHHHHB", 44, 0, 0, w, h, 135))
    for pr, pg, pb in pal:
        out.extend((pr, pg, pb))
    out.append(8)
    for p in range(0, len(lzw), 255):
        blk = lzw[p : p + 255]
        out.append(len(blk))
        out.extend(blk)
    out.extend((0, 59))
    return bytes(out)


def encode_vp8l(rgba, w, h):
    n = w * h
    px = [0] * n
    for i in range(n):
        o = i * 4
        r, g, b, a = rgba[o], rgba[o + 1], rgba[o + 2], rgba[o + 3]
        px[i] = (a << 24) | (((r - g) & 255) << 16) | (g << 8) | ((b - g) & 255)
    first, diff = px[0], 0
    for v in px:
        diff |= v ^ first
    sr = -1 if ((diff >> 16) & 255) else ((first >> 16) & 255)
    sb = -1 if (diff & 255) else (first & 255)
    sa = -1 if ((diff >> 24) & 255) else ((first >> 24) & 255)
    buf = bytearray()
    bb, nb = 0, 0

    def put(val, k):
        nonlocal bb, nb
        bb |= (val & ((1 << k) - 1)) << nb
        nb += k
        while nb >= 8:
            buf.append(bb & 255)
            bb >>= 8
            nb -= 8

    put(0x2F, 8)
    hdr = (w - 1) | ((h - 1) << 14) | ((1 if sa != 255 else 0) << 28)
    put(hdr, 32)
    put(5, 4)
    put(0, 2)
    put(18, 5)
    put(0, 33)
    put(9, 6)
    put(0, 1)
    put(0, 232)
    put((1 << 48) - 1, 48)
    for ch in (sr, sb, sa):
        if ch >= 0:
            if ch < 2:
                put(1 | (ch << 3), 4)
            else:
                put(5 | (ch << 3), 11)
        else:
            put(16, 5)
            put(0, 33)
            put(1, 3)
            put(0, 1)
    put(19, 12)
    i = 0
    while i < n:
        left = n - i
        maxr = 4096 if left > 4096 else left
        a = 0
        if i > 0:
            while a < maxr and px[i + a] == px[i - 1 + a]:
                a += 1
        b = 0
        if i >= w and a < maxr:
            while b < maxr and px[i + b] == px[i - w + b]:
                b += 1
        if a >= 3 or b >= 3:
            run = a if a >= b else b
            v = run - 1
            lg = v.bit_length() - 1 if v > 0 else 0
            extra = 0 if run < 5 else lg - 1
            sym = v if run < 5 else ((lg << 1) | ((v >> extra) & 1))
            put(rev9(256 + sym), 9)
            if extra:
                put(v, extra)
            put(1 if a >= b else 0, 1)
            i += run
        else:
            p = px[i]
            i += 1
            g = (p >> 8) & 255
            if g < 232:
                put(REV8[g], 8)
            else:
                put(rev9(g), 9)
            if sr < 0:
                put(REV8[(p >> 16) & 255], 8)
            if sb < 0:
                put(REV8[p & 255], 8)
            if sa < 0:
                put(REV8[(p >> 24) & 255], 8)
    while nb > 0:
        buf.append(bb & 255)
        bb >>= 8
        nb -= 8
    plen = len(buf)
    pad = plen & 1
    return (
        b"RIFF"
        + struct.pack("<I", plen + pad + 12)
        + b"WEBPVP8L"
        + struct.pack("<I", plen)
        + bytes(buf)
        + (b"\x00" if pad else b"")
    )


def build_huff(lens, n):
    counts = [0] * 16
    nz, sole = 0, -1
    for i in range(n):
        l = lens[i]
        counts[l] += 1
        if l:
            nz += 1
            sole = i
    if nz == 1:
        return (sole, None)
    first, off = [0] * 16, [0] * 16
    f, o = 0, 0
    for l in range(1, 16):
        first[l], off[l] = f, o
        f = (f + counts[l]) << 1
        o += counts[l]
    lut = [0] * 512
    used = [0] * 16
    for i in range(n):
        l = lens[i]
        if l and l <= 9:
            code = first[l] + used[l]
            used[l] += 1
            rv, c = 0, code
            for _ in range(l):
                rv = (rv << 1) | (c & 1)
                c >>= 1
            val = (i << 4) | l
            step = 1 << l
            for j in range(rv, 512, step):
                lut[j] = val
    return (-1, lut)


def decode_vp8l(s):
    hdr = struct.unpack_from("<I", s, 21)[0]
    w, h = (hdr & 16383) + 1, ((hdr >> 14) & 16383) + 1
    buf = s + b"\x00" * 8
    bp = 25 * 8

    def peek():
        return struct.unpack_from("<I", buf, bp >> 3)[0] >> (bp & 7)

    def rbits(k):
        nonlocal bp
        v = peek() & ((1 << k) - 1)
        bp += k
        return v

    def rsym(tr):
        nonlocal bp
        if tr[0] >= 0:
            return tr[0]
        e = tr[1][peek() & 511]
        bp += e & 15
        return e >> 4

    def rtree(n):
        if rbits(1):
            two, is8 = rbits(1), rbits(1)
            a = rbits(8 if is8 else 1)
            b = rbits(8) if two else a
            lens = [0] * n
            lens[a] = 1
            lens[b] = 1
            return build_huff(lens, n)
        ord19 = (17, 18, 0, 1, 2, 3, 4, 5, 16, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15)
        cnt = rbits(4) + 4
        cl = [0] * 19
        for i in range(cnt):
            cl[ord19[i]] = rbits(3)
        clh = build_huff(cl, 19)
        maxs = 2 + rbits(2 + 2 * rbits(3)) if rbits(1) else n
        lens = [0] * n
        prev, i, t = 8, 0, 0
        while i < n and t < maxs:
            t += 1
            sy = rsym(clh)
            if sy < 16:
                lens[i] = sy
                i += 1
                if sy:
                    prev = sy
            else:
                rep = (3 + rbits(2)) if sy == 16 else ((3 + rbits(3)) if sy == 17 else (11 + rbits(7)))
                fill = prev if sy == 16 else 0
                for _ in range(rep):
                    if i < n:
                        lens[i] = fill
                        i += 1
        return build_huff(lens, n)

    def pref(sy):
        if sy < 4:
            return sy + 1
        b = (sy - 2) >> 1
        return ((2 + (sy & 1)) << b) + rbits(b) + 1

    has_sg = False
    while rbits(1):
        if rbits(2) == 2:
            has_sg = True
    rbits(1)
    rbits(1)
    g_t, r_t, b_t, a_t, d_t = rtree(280), rtree(256), rtree(256), rtree(256), rtree(40)
    np = w * h
    argb = [0] * np
    i = 0
    while i < np:
        gs = rsym(g_t)
        if gs < 256:
            rv, bv, av = rsym(r_t), rsym(b_t), rsym(a_t)
            argb[i] = (av << 24) | (rv << 16) | (gs << 8) | bv
            i += 1
        else:
            ln = pref(gs - 256)
            ds = rsym(d_t)
            code = pref(ds)
            dist = w if code == 1 else (1 if code == 2 else (code - 120 if code > 120 else 1))
            for _ in range(ln):
                argb[i] = argb[i - dist]
                i += 1
    out = bytearray(np * 4)
    for j, v in enumerate(argb):
        gv = (v >> 8) & 255
        o = j * 4
        out[o] = ((v >> 16) + (gv if has_sg else 0)) & 255
        out[o + 1] = gv
        out[o + 2] = (v + (gv if has_sg else 0)) & 255
        out[o + 3] = (v >> 24) & 255
    return bytes(out)


def decode_bmp(s):
    off = struct.unpack_from("<I", s, 10)[0]
    w, rh = struct.unpack_from("<ii", s, 18)
    top = rh < 0
    h = -rh if top else rh
    bpp = struct.unpack_from("<H", s, 28)[0]
    stride = ((bpp * w + 31) >> 5) << 2
    out = bytearray(w * h * 4)
    for y in range(h):
        sp = off + (y if top else h - 1 - y) * stride
        dp = y * w * 4
        if bpp == 24:
            row = s[sp : sp + w * 3]
            out[dp : dp + w * 4 : 4] = row[2::3]
            out[dp + 1 : dp + w * 4 : 4] = row[1::3]
            out[dp + 2 : dp + w * 4 : 4] = row[0::3]
            out[dp + 3 : dp + w * 4 : 4] = b"\xff" * w
        else:
            row = s[sp : sp + w * 4]
            out[dp : dp + w * 4 : 4] = row[2::4]
            out[dp + 1 : dp + w * 4 : 4] = row[1::4]
            out[dp + 2 : dp + w * 4 : 4] = row[0::4]
            out[dp + 3 : dp + w * 4 : 4] = row[3::4]
    return bytes(out)


def main():
    d, wl, mode = sys.argv[1], sys.argv[2], sys.argv[3]
    verify = mode == "verify"
    outp = os.path.join(d, f"python-{wl}.out")
    if wl == "gif-dec-60":
        raw = open(os.path.join(d, "anim60_512.gif"), "rb").read()
        if verify:
            open(outp, "wb").write(decode_gif_all(raw, True))
        else:
            t0 = time.perf_counter_ns()
            s = decode_gif_all(raw, False)
            dt = time.perf_counter_ns() - t0
            if s < 0:
                sys.stderr.write("0")
            print(f"{dt / 1e6:.3f}")
    elif wl == "gif-enc-512":
        raw = open(os.path.join(d, "raw_512.rgba"), "rb").read()
        if verify:
            open(outp, "wb").write(encode_gif_single(raw, 512, 512))
        else:
            t0 = time.perf_counter_ns()
            b = encode_gif_single(raw, 512, 512)
            dt = time.perf_counter_ns() - t0
            if not b:
                sys.stderr.write("0")
            print(f"{dt / 1e6:.3f}")
    elif wl == "vp8l-enc-512":
        raw = open(os.path.join(d, "raw_512.rgba"), "rb").read()
        if verify:
            open(outp, "wb").write(encode_vp8l(raw, 512, 512))
        else:
            t0 = time.perf_counter_ns()
            b = encode_vp8l(raw, 512, 512)
            dt = time.perf_counter_ns() - t0
            if not b:
                sys.stderr.write("0")
            print(f"{dt / 1e6:.3f}")
    elif wl == "vp8l-dec-1024":
        raw = open(os.path.join(d, "img_1024.webp"), "rb").read()
        if verify:
            open(outp, "wb").write(decode_vp8l(raw))
        else:
            t0 = time.perf_counter_ns()
            b = decode_vp8l(raw)
            dt = time.perf_counter_ns() - t0
            if not b:
                sys.stderr.write("0")
            print(f"{dt / 1e6:.3f}")
    elif wl == "bmp-dec-1024":
        b24 = open(os.path.join(d, "img_1024.bmp24"), "rb").read()
        b32 = open(os.path.join(d, "img_1024.bmp32"), "rb").read()
        if verify:
            open(outp, "wb").write(decode_bmp(b24) + decode_bmp(b32))
        else:
            decode_bmp(b24)
            t0 = time.perf_counter_ns()
            r1, r2 = decode_bmp(b24), decode_bmp(b32)
            dt = time.perf_counter_ns() - t0
            if not r1 or not r2:
                sys.stderr.write("0")
            print(f"{dt / 1e6:.3f}")
    else:
        sys.exit(2)


if __name__ == "__main__":
    main()
