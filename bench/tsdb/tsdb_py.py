#!/usr/bin/env python3
"""Python baseline for bench/tsdb (port of tsdb_c.c): the exp.tsdb_gorilla chunk format (LSB-first Gorilla
delta-of-delta timestamps and XOR values), decode + range aggregate, and the multi-series label query + rate +
1-minute rollup, in pure Python (the codec is bit-serial, so NumPy cannot vectorize it).
Usage: python3 tsdb_py.py <compress|decompress|query> <dir> <reps> [verify-out]"""
import struct
import sys
import time

M64 = (1 << 64) - 1
M32 = 0xFFFFFFFF


def f_of(b):
    return struct.unpack("<d", struct.pack("<Q", b))[0]


def bits_of(x):
    return struct.unpack("<Q", struct.pack("<d", x))[0]


def gorilla_encode(ts, vb):
    n = len(ts)
    out = bytearray(b"TSG1")
    out += struct.pack("<I", n)
    if n == 0:
        return bytes(out)
    out += struct.pack("<qQ", ts[0], vb[0])
    acc = 0
    nb = 0
    pt, pd, pv = ts[0], 0, vb[0]
    pl, ptz = -1, 0
    for i in range(1, n):
        t = ts[i]
        d = (t - pt) & M64
        dd = (d - pd) & M64
        if dd >= 1 << 63:
            dd -= 1 << 64
        # timestamp code
        if dd == 0:
            code, w = 0, 1
        elif -63 <= dd <= 64:
            code, w = 1 | ((dd & 127) << 2), 9
        elif -255 <= dd <= 256:
            code, w = 3 | ((dd & 511) << 3), 12
        elif -2047 <= dd <= 2048:
            code, w = 7 | ((dd & 4095) << 4), 16
        elif -2147483647 <= dd <= 2147483648:
            code, w = 15 | ((dd & M32) << 4), 36
        else:
            code, w = 15 | ((dd & M64) << 36), 100
        acc |= code << nb
        nb += w
        # value code
        x = vb[i] ^ pv
        if x == 0:
            nb += 1
        else:
            lead = 64 - x.bit_length()
            trail = (x & -x).bit_length() - 1
            if pl >= 0 and lead >= pl and trail >= ptz:
                m = 64 - pl - ptz
                acc |= (1 | ((x >> ptz) << 2)) << nb
                nb += 2 + m
            else:
                if lead > 31:
                    lead = 31
                sig = 64 - lead - trail
                acc |= (3 | (lead << 2) | ((sig & 63) << 7) | ((x >> trail) << 13)) << nb
                nb += 13 + sig
                pl, ptz = lead, trail
        if nb >= 64:
            k = nb >> 6
            out += (acc & ((1 << (64 * k)) - 1)).to_bytes(8 * k, "little")
            acc >>= 64 * k
            nb -= 64 * k
        pt, pd, pv = t, d, vb[i]
    if nb > 0:
        out += acc.to_bytes((nb + 7) >> 3, "little")
    return bytes(out)


def sfield(f, w):
    return f - (1 << w) if f > (1 << (w - 1)) else f


def gorilla_decode(c):
    """Decodes a well-formed chunk; c carries 16 zero bytes of padding."""
    if len(c) < 8 or c[0:4] != b"TSG1":
        return None
    n = struct.unpack_from("<I", c, 4)[0]
    if n == 0:
        return [], []
    t0, v0 = struct.unpack_from("<qQ", c, 8)
    ts = [t0]
    vb = [v0]
    s = c[24:]
    fb = int.from_bytes
    p = 0
    t, d, v = t0, 0, v0
    pl, pt = -1, 0
    for _ in range(1, n):
        i = p >> 3
        wd = fb(s[i:i + 16], "little") >> (p & 7)
        if not wd & 1:
            dd = 0
            p += 1
        elif not wd & 2:
            dd = sfield((wd >> 2) & 127, 7)
            p += 9
        elif not wd & 4:
            dd = sfield((wd >> 3) & 511, 9)
            p += 12
        elif not wd & 8:
            dd = sfield((wd >> 4) & 4095, 12)
            p += 16
        else:
            f = (wd >> 4) & M32
            if f == 0:
                dd = (wd >> 36) & M64
                if dd >= 1 << 63:
                    dd -= 1 << 64
                p += 100
            else:
                dd = sfield(f, 32)
                p += 36
        d = (d + dd) & M64
        t = (t + d) & M64
        i = p >> 3
        wv = fb(s[i:i + 16], "little") >> (p & 7)
        if wv & 1:
            if not wv & 2:
                if pl < 0:
                    return None
                l, tz = pl, pt
                p += 2
                wv >>= 2
            else:
                l = (wv >> 2) & 31
                s6 = (wv >> 7) & 63
                sig = 64 if s6 == 0 else s6
                tz = 64 - l - sig
                if tz < 0:
                    return None
                pl, pt = l, tz
                p += 13
                wv >>= 13
            m = 64 - l - tz
            v ^= (wv & ((1 << m) - 1)) << tz
            p += m
        else:
            p += 1
        ts.append(t - (1 << 64) if t >= 1 << 63 else t)
        vb.append(v)
    return ts, vb


def put_f(x):
    return "nan" if x != x else "%016x" % bits_of(x)


def run_compress(d, verify, reps):
    with open(d + "/samples.bin", "rb") as f:
        raw = f.read()
    n = len(raw) // 16
    pairs = list(struct.iter_unpack("<qQ", raw))
    ts = [a for a, _ in pairs]
    vb = [b for _, b in pairs]
    best = None
    chunk = b""
    for _ in range(reps):
        t0 = time.perf_counter_ns()
        chunk = gorilla_encode(ts, vb)
        dt = time.perf_counter_ns() - t0
        best = dt if best is None or dt < best else best
    if verify:
        with open(verify, "wb") as f:
            f.write(chunk)
    else:
        print("n=%d bytes=%d kernel_ns=%d" % (n, len(chunk), best))


def run_decompress(d, verify, reps):
    with open(d + "/chunk.bin", "rb") as f:
        c = f.read() + bytes(16)
    with open(d + "/range.txt") as f:
        lo, hi = (int(x) for x in f.read().split())
    best = None
    out = ""
    for _ in range(reps):
        t0 = time.perf_counter_ns()
        ts, vb = gorilla_decode(c)
        cnt = 0
        sm = 0.0
        mn = mx = 0.0
        have = False
        for t, b in zip(ts, vb):
            if t < lo or t > hi:
                continue
            x = f_of(b)
            cnt += 1
            sm += x
            if x == x:
                if not have or x < mn:
                    mn = x
                if not have or x > mx:
                    mx = x
                have = True
        dt = time.perf_counter_ns() - t0
        best = dt if best is None or dt < best else best
        nan = float("nan")
        out = "n=%d count=%d sum=%s min=%s max=%s\n" % (len(ts), cnt, put_f(sm), put_f(mn if have else nan), put_f(mx if have else nan))
    if verify:
        with open(verify, "w") as f:
            f.write(out)
    else:
        sys.stdout.write("%skernel_ns=%d\n" % (out, best))


def prom_rate(ts, v, a, b, end, win):
    """Prometheus extrapolatedRate over the samples with ts in (end - win, end], per second of window."""
    if b < a + 2:
        return None
    rs = float(end - win)
    re = float(end)
    result = v[b - 1] - v[a]
    last = 0.0
    for i in range(a, b):
        if v[i] < last:
            result += last
        last = v[i]
    first_t = float(ts[a])
    last_t = float(ts[b - 1])
    dstart = (first_t - rs) / 1000.0
    dend = (re - last_t) / 1000.0
    sampled = (last_t - first_t) / 1000.0
    avg = sampled / float(b - a - 1)
    if result > 0.0 and v[a] >= 0.0:
        dzero = sampled * (v[a] / result)
        if dzero < dstart:
            dstart = dzero
    thr = avg * 1.1
    ext = sampled
    ext += dstart if dstart < thr else avg / 2.0
    ext += dend if dend < thr else avg / 2.0
    result = result * (ext / sampled)
    return result / (float(win) / 1000.0)


def fnv(h, w):
    return ((h ^ w) * 16777619) & M32


def fnv_f(h, x):
    b = 0x7FF8000000000000 if x != x else bits_of(x)
    return fnv(fnv(h, b & M32), b >> 32)


def run_query(d, verify, reps):
    with open(d + "/series.bin", "rb") as f:
        raw = f.read()
    with open(d + "/query.txt") as f:
        q = f.read().split()
    start, end, step, win, bucket = (int(x) for x in q[:5])
    env, hostp = q[5], q[6]
    ns = struct.unpack_from("<I", raw, 0)[0]
    p = 4

    def rd_str():
        nonlocal p
        n = struct.unpack_from("<I", raw, p)[0]
        s = raw[p + 4:p + 4 + n].decode("latin1")
        p += 4 + n
        return s

    ss = []
    for _ in range(ns):
        metric = rd_str()
        nl = struct.unpack_from("<I", raw, p)[0]
        p += 4
        labels = {}
        for _ in range(nl):
            k = rd_str()
            labels[k] = rd_str()
        clen = struct.unpack_from("<I", raw, p)[0]
        chunk = raw[p + 4:p + 4 + clen] + bytes(16)
        p += 4 + clen
        ss.append((metric, labels, chunk))
    best = None
    out = ""
    for _ in range(reps):
        parts = []
        nsel = nrate_all = nbuck_all = 0
        t0 = time.perf_counter_ns()
        for metric, labels, chunk in ss:
            if metric != "http_requests_total":
                continue
            e = labels.get("env")
            h = labels.get("host")
            if e is None or e != env or h is None or not h.startswith(hostp):
                continue
            ts, vb = gorilla_decode(chunk)
            n = len(ts)
            lo, hi = 0, n
            while lo < n and ts[lo] < start - win:
                lo += 1
            while hi > lo and ts[hi - 1] > end:
                hi -= 1
            v = [f_of(b) for b in vb]
            hsh = 2166136261
            nrate = nbuck = 0
            a = b = lo
            t = start
            while t <= end:
                while b < hi and ts[b] <= t:
                    b += 1
                while a < b and ts[a] <= t - win:
                    a += 1
                rv = prom_rate(ts, v, a, b, t, win)
                if rv is not None:
                    hsh = fnv_f(fnv(hsh, t & M32), rv)
                    nrate += 1
                t += step
            k = lo
            while k < hi:
                bt = ts[k] - (ts[k] % bucket)
                sm = 0.0
                mx = v[k]
                cnt = 0
                while k < hi and ts[k] < bt + bucket:
                    sm += v[k]
                    if v[k] > mx:
                        mx = v[k]
                    cnt += 1
                    k += 1
                hsh = fnv_f(fnv_f(fnv(fnv(hsh, bt & M32), cnt & M32), sm / float(cnt)), mx)
                nbuck += 1
            parts.append("S %s %d %d %08x\n" % (h, nrate, nbuck, hsh))
            nsel += 1
            nrate_all += nrate
            nbuck_all += nbuck
        parts.append("T %d %d %d\n" % (nsel, nrate_all, nbuck_all))
        out = "".join(parts)
        dt = time.perf_counter_ns() - t0
        best = dt if best is None or dt < best else best
    if verify:
        with open(verify, "w") as f:
            f.write(out)
    else:
        print("bytes=%d kernel_ns=%d" % (len(out), best))


def main():
    if len(sys.argv) < 4:
        sys.stderr.write("usage: tsdb_py.py compress|decompress|query <dir> <reps> [verify-out]\n")
        sys.exit(2)
    reps = max(1, int(sys.argv[3]))
    verify = sys.argv[4] if len(sys.argv) > 4 else None
    fn = {"compress": run_compress, "decompress": run_decompress, "query": run_query}.get(sys.argv[1])
    if fn is None:
        sys.stderr.write("unknown workload\n")
        sys.exit(2)
    fn(sys.argv[2], verify, reps)


if __name__ == "__main__":
    main()
