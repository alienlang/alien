#!/usr/bin/env python3
"""bench/h2_ws/baseline.py -- Python (stdlib only) arm of the HPACK / HTTP/2 frame / WebSocket benchmark.

Usage: baseline.py hpack - [OUT] | baseline.py h2frames FILE [OUT] | baseline.py ws FILE [OUT]
Same canonical algorithms as driver.aln and baseline.c (see README.md); prints "<signature> ns=<codec ns>" or writes
the full output to OUT. Lookups use dicts holding the newest absolute id; masking XORs whole payloads as integers.
"""
import struct
import sys
import time

HC = [
  0x1ff8, 0x7fffd8, 0xfffffe2, 0xfffffe3, 0xfffffe4, 0xfffffe5, 0xfffffe6, 0xfffffe7, 0xfffffe8, 0xffffea, 0x3ffffffc, 0xfffffe9,
  0xfffffea, 0x3ffffffd, 0xfffffeb, 0xfffffec, 0xfffffed, 0xfffffee, 0xfffffef, 0xffffff0, 0xffffff1, 0xffffff2, 0x3ffffffe, 0xffffff3,
  0xffffff4, 0xffffff5, 0xffffff6, 0xffffff7, 0xffffff8, 0xffffff9, 0xffffffa, 0xffffffb, 0x14, 0x3f8, 0x3f9, 0xffa,
  0x1ff9, 0x15, 0xf8, 0x7fa, 0x3fa, 0x3fb, 0xf9, 0x7fb, 0xfa, 0x16, 0x17, 0x18,
  0x0, 0x1, 0x2, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0x5c, 0xfb,
  0x7ffc, 0x20, 0xffb, 0x3fc, 0x1ffa, 0x21, 0x5d, 0x5e, 0x5f, 0x60, 0x61, 0x62,
  0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 0x6b, 0x6c, 0x6d, 0x6e,
  0x6f, 0x70, 0x71, 0x72, 0xfc, 0x73, 0xfd, 0x1ffb, 0x7fff0, 0x1ffc, 0x3ffc, 0x22,
  0x7ffd, 0x3, 0x23, 0x4, 0x24, 0x5, 0x25, 0x26, 0x27, 0x6, 0x74, 0x75,
  0x28, 0x29, 0x2a, 0x7, 0x2b, 0x76, 0x2c, 0x8, 0x9, 0x2d, 0x77, 0x78,
  0x79, 0x7a, 0x7b, 0x7ffe, 0x7fc, 0x3ffd, 0x1ffd, 0xffffffc, 0xfffe6, 0x3fffd2, 0xfffe7, 0xfffe8,
  0x3fffd3, 0x3fffd4, 0x3fffd5, 0x7fffd9, 0x3fffd6, 0x7fffda, 0x7fffdb, 0x7fffdc, 0x7fffdd, 0x7fffde, 0xffffeb, 0x7fffdf,
  0xffffec, 0xffffed, 0x3fffd7, 0x7fffe0, 0xffffee, 0x7fffe1, 0x7fffe2, 0x7fffe3, 0x7fffe4, 0x1fffdc, 0x3fffd8, 0x7fffe5,
  0x3fffd9, 0x7fffe6, 0x7fffe7, 0xffffef, 0x3fffda, 0x1fffdd, 0xfffe9, 0x3fffdb, 0x3fffdc, 0x7fffe8, 0x7fffe9, 0x1fffde,
  0x7fffea, 0x3fffdd, 0x3fffde, 0xfffff0, 0x1fffdf, 0x3fffdf, 0x7fffeb, 0x7fffec, 0x1fffe0, 0x1fffe1, 0x3fffe0, 0x1fffe2,
  0x7fffed, 0x3fffe1, 0x7fffee, 0x7fffef, 0xfffea, 0x3fffe2, 0x3fffe3, 0x3fffe4, 0x7ffff0, 0x3fffe5, 0x3fffe6, 0x7ffff1,
  0x3ffffe0, 0x3ffffe1, 0xfffeb, 0x7fff1, 0x3fffe7, 0x7ffff2, 0x3fffe8, 0x1ffffec, 0x3ffffe2, 0x3ffffe3, 0x3ffffe4, 0x7ffffde,
  0x7ffffdf, 0x3ffffe5, 0xfffff1, 0x1ffffed, 0x7fff2, 0x1fffe3, 0x3ffffe6, 0x7ffffe0, 0x7ffffe1, 0x3ffffe7, 0x7ffffe2, 0xfffff2,
  0x1fffe4, 0x1fffe5, 0x3ffffe8, 0x3ffffe9, 0xffffffd, 0x7ffffe3, 0x7ffffe4, 0x7ffffe5, 0xfffec, 0xfffff3, 0xfffed, 0x1fffe6,
  0x3fffe9, 0x1fffe7, 0x1fffe8, 0x7ffff3, 0x3fffea, 0x3fffeb, 0x1ffffee, 0x1ffffef, 0xfffff4, 0xfffff5, 0x3ffffea, 0x7ffff4,
  0x3ffffeb, 0x7ffffe6, 0x3ffffec, 0x3ffffed, 0x7ffffe7, 0x7ffffe8, 0x7ffffe9, 0x7ffffea, 0x7ffffeb, 0xffffffe, 0x7ffffec, 0x7ffffed,
  0x7ffffee, 0x7ffffef, 0x7fffff0, 0x3ffffee, 0x3fffffff]
HL = [
  13, 23, 28, 28, 28, 28, 28, 28, 28, 24, 30, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 28,
  6, 10, 10, 12, 13, 6, 8, 11, 10, 10, 8, 11, 8, 6, 6, 6, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 8, 15, 6, 12, 10,
  13, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 8, 7, 8, 13, 19, 13, 14, 6,
  15, 5, 6, 5, 6, 5, 6, 6, 6, 5, 7, 7, 6, 6, 6, 5, 6, 7, 6, 5, 5, 6, 7, 7, 7, 7, 7, 15, 11, 14, 13, 28,
  20, 22, 20, 20, 22, 22, 22, 23, 22, 23, 23, 23, 23, 23, 24, 23, 24, 24, 22, 23, 24, 23, 23, 23, 23, 21, 22, 23, 22, 23, 23, 24,
  22, 21, 20, 22, 22, 23, 23, 21, 23, 22, 22, 24, 21, 22, 23, 23, 21, 21, 22, 21, 23, 22, 23, 23, 20, 22, 22, 22, 23, 22, 22, 23,
  26, 26, 20, 19, 22, 23, 22, 25, 26, 26, 26, 27, 27, 26, 24, 25, 19, 21, 26, 27, 27, 26, 27, 24, 21, 21, 26, 26, 28, 27, 27, 27,
  20, 24, 20, 21, 22, 21, 21, 23, 22, 22, 25, 25, 24, 24, 26, 23, 26, 27, 26, 26, 27, 27, 27, 27, 27, 28, 27, 27, 27, 27, 27, 26,
  30]


def die(m):
    sys.stderr.write("baseline.py: " + m + "\n")
    sys.exit(1)


# ---------------- Huffman ----------------
def huff_len(s):
    return (sum(map(HL.__getitem__, s)) + 7) >> 3


def huff_enc(s):
    acc, nb = 0, 0
    for c in s:
        acc = (acc << HL[c]) | HC[c]
        nb += HL[c]
    pad = (8 - nb % 8) % 8
    acc = (acc << pad) | ((1 << pad) - 1)
    return acc.to_bytes((nb + pad) >> 3, "big")


def huff_build():
    tree, sym = [[-1, -1] for _ in range(1024)], [-1] * 1024
    nodes = 1
    for s in range(257):
        node = 0
        for k in range(HL[s] - 1, -1, -1):
            bit = (HC[s] >> k) & 1
            if tree[node][bit] < 0:
                tree[node][bit] = nodes
                nodes += 1
            node = tree[node][bit]
        sym[node] = s
    ids, n = [-1] * 1024, 0
    for i in range(nodes):
        if sym[i] < 0:
            ids[i] = n
            n += 1
    depth, ones = [0] * 1024, [False] * 1024
    ones[0] = True
    for i in range(nodes):
        for b in (0, 1):
            c = tree[i][b]
            if c >= 0:
                depth[c] = depth[i] + 1
                ones[c] = ones[i] and b == 1
    # per (state, octet): (next state, emitted octets, accept) or None on failure, two nibbles at a time
    nib = [[None] * 16 for _ in range(n)]
    for i in range(nodes):
        if sym[i] >= 0:
            continue
        for x in range(16):
            node, out, fail = i, b"", False
            for k in (3, 2, 1, 0):
                c = tree[node][(x >> k) & 1]
                if c < 0:
                    fail = True
                    break
                node = c
                if sym[node] >= 0:
                    if sym[node] == 256:
                        fail = True
                        break
                    out += bytes((sym[node],))
                    node = 0
            if not fail:
                nib[ids[i]][x] = (ids[node], out, ones[node] and depth[node] < 8)
    table = []
    for st in range(n):
        row = []
        for c in range(256):
            a = nib[st][c >> 4]
            if a is None:
                row.append(None)
                continue
            b = nib[a[0]][c & 15]
            row.append(None if b is None else (b[0], a[1] + b[1], b[2]))
        table.append(row)
    return table


HT = None


def huff_dec(s):
    state, accept, out = 0, True, []
    for c in s:
        e = HT[state][c]
        if e is None:
            return None
        state, o, accept = e
        out.append(o)
    return b"".join(out) if accept else None


# ---------------- HPACK tables ----------------
SN = [b":authority", b":method", b":method", b":path", b":path", b":scheme", b":scheme", b":status", b":status",
      b":status", b":status", b":status", b":status", b":status", b"accept-charset", b"accept-encoding",
      b"accept-language", b"accept-ranges", b"accept", b"access-control-allow-origin", b"age", b"allow",
      b"authorization", b"cache-control", b"content-disposition", b"content-encoding", b"content-language",
      b"content-length", b"content-location", b"content-range", b"content-type", b"cookie", b"date", b"etag",
      b"expect", b"expires", b"from", b"host", b"if-match", b"if-modified-since", b"if-none-match", b"if-range",
      b"if-unmodified-since", b"last-modified", b"link", b"location", b"max-forwards", b"proxy-authenticate",
      b"proxy-authorization", b"range", b"referer", b"refresh", b"retry-after", b"server", b"set-cookie",
      b"strict-transport-security", b"transfer-encoding", b"user-agent", b"vary", b"via", b"www-authenticate"]
SV = [b"", b"GET", b"POST", b"/", b"/index.html", b"http", b"https", b"200", b"204", b"206", b"304", b"400", b"404",
      b"500", b"", b"gzip, deflate"] + [b""] * 45
SNAME, SPAIR = {}, {}
for _i in range(60, -1, -1):
    SNAME[SN[_i]] = _i + 1
    SPAIR[(SN[_i], SV[_i])] = _i + 1


class Table:
    def __init__(self):
        self.names, self.values = [None] * 256, [None] * 256
        self.inserted = self.count = self.size = 0
        self.cap = 4096
        self.by_name, self.by_pair = {}, {}

    def evict(self, target, indexed):
        while self.size > target and self.count > 0:
            i = self.inserted - self.count + 1
            slot = i & 255
            n, v = self.names[slot], self.values[slot]
            self.size -= len(n) + len(v) + 32
            self.count -= 1
            if indexed:
                if self.by_name.get(n) == i:
                    del self.by_name[n]
                if self.by_pair.get((n, v)) == i:
                    del self.by_pair[(n, v)]
            self.names[slot] = self.values[slot] = None

    def insert(self, n, v, indexed):
        sz = len(n) + len(v) + 32
        if sz > self.cap:
            self.evict(0, indexed)
            return
        self.evict(self.cap - sz, indexed)
        self.inserted += 1
        i = self.inserted
        self.names[i & 255], self.values[i & 255] = n, v
        self.count += 1
        self.size += sz
        if indexed:
            self.by_name[n] = i
            self.by_pair[(n, v)] = i


def push_int(out, flags, n, v):
    mx = (1 << n) - 1
    if v < mx:
        out.append(flags | v)
        return
    out.append(flags | mx)
    v -= mx
    while v >= 128:
        out.append((v & 127) | 128)
        v >>= 7
    out.append(v)


def push_str(out, s):
    h = huff_len(s)
    if h < len(s):
        push_int(out, 128, 7, h)
        out += huff_enc(s)
    else:
        push_int(out, 0, 7, len(s))
        out += s


def encode(t, fs):
    out = bytearray()
    for n, v, never in fs:
        ex = SPAIR.get((n, v), 0)
        nx = SNAME.get(n, 0)
        if not ex:
            i = t.by_pair.get((n, v))
            if i is not None:
                ex = 62 + t.inserted - i
        if not nx:
            i = t.by_name.get(n)
            if i is not None:
                nx = 62 + t.inserted - i
        if never:
            push_int(out, 16, 4, nx)
            if not nx:
                push_str(out, n)
            push_str(out, v)
        elif ex:
            push_int(out, 128, 7, ex)
        elif len(n) + len(v) + 32 > t.cap:
            push_int(out, 0, 4, nx)
            if not nx:
                push_str(out, n)
            push_str(out, v)
        else:
            push_int(out, 64, 6, nx)
            if not nx:
                push_str(out, n)
            push_str(out, v)
            t.insert(n, v, True)
    return bytes(out)


def read_int(s, p, n):
    mx = (1 << n) - 1
    v = s[p] & mx
    p += 1
    if v < mx:
        return v, p
    sh = 0
    for _ in range(5):
        if p >= len(s):
            return -1, p
        c = s[p]
        p += 1
        v += (c & 127) << sh
        if v > 0x7FFFFFFF:
            return -1, p
        if c < 128:
            return v, p
        sh += 7
    return -1, p


def read_str(s, p):
    if p >= len(s):
        return None, p
    huff = s[p] >= 128
    n, p = read_int(s, p, 7)
    if n < 0 or n > len(s) - p:
        return None, p
    raw = s[p:p + n]
    return (huff_dec(raw) if huff else raw), p + n


def decode(t, s, st):
    p = 0
    while p < len(s):
        c = s[p]
        if c >= 128:
            ix, p = read_int(s, p, 7)
            if ix <= 0:
                return False
            if ix <= 61:
                n, v = SN[ix - 1], SV[ix - 1]
            else:
                if ix - 62 >= t.count:
                    return False
                slot = (t.inserted - (ix - 62)) & 255
                n, v = t.names[slot], t.values[slot]
            st[0] += 1
            st[1] += len(n) + len(v)
        elif 32 <= c < 64:
            v, p = read_int(s, p, 5)
            if v < 0 or v > 4096:
                return False
            t.cap = v
            t.evict(v, False)
        else:
            ix, p = read_int(s, p, 6 if c >= 64 else 4)
            if ix < 0:
                return False
            if ix == 0:
                name, p = read_str(s, p)
                if name is None:
                    return False
            elif ix <= 61:
                name = SN[ix - 1]
            else:
                if ix - 62 >= t.count:
                    return False
                name = t.names[(t.inserted - (ix - 62)) & 255]
            value, p = read_str(s, p)
            if value is None:
                return False
            st[0] += 1
            st[1] += len(name) + len(value)
            if c >= 64:
                t.insert(name, value, False)
    return True


def hex8(v):
    return b"%08x" % (v & 0xFFFFFFFF)


def run_hpack(out):
    global HT
    HT = huff_build()
    enc, dec, parts, st, encb = Table(), Table(), [], [0, 0], 0
    t0 = time.perf_counter_ns()
    for i in range(50000):
        post = (i & 3) == 0
        h, k = i // 100, i // 1000
        fs = [(b":method", b"POST" if post else b"GET", False), (b":scheme", b"https", False),
              (b":authority", b"api.example.com", False),
              (b":path", b"/v1/users/%d/orders?page=%d" % (i % 1000, i % 7), False),
              (b"user-agent", b"example-client/2.4.1 (linux; x86_64)", False), (b"accept", b"application/json", False),
              (b"accept-encoding", b"gzip, deflate, br", False), (b"accept-language", b"en-US,en;q=0.9", False),
              (b"authorization", b"Bearer " + hex8(h * 2654435761) + hex8(h * 40503), True),
              (b"x-request-id", hex8(i * 2246822519) + hex8(i * 3266489917), False),
              (b"cookie", b"session=" + hex8(k * 668265263) + b"; theme=dark", False)]
        if post:
            fs += [(b"content-type", b"application/json", False), (b"content-length", b"%d" % (100 + i % 900), False)]
        blk = encode(enc, fs)
        encb += len(blk)
        if out:
            parts.append(blk)
        if not decode(dec, blk, st):
            die("hpack decode failed")
    dt = time.perf_counter_ns() - t0
    if out:
        with open(out, "wb") as f:
            f.write(b"".join(parts))
    else:
        print("hpack 50000 %d %d %d ns=%d" % (encb, st[0], st[1], dt))


# ---------------- HTTP/2 frames ----------------
def run_h2(inp, out):
    with open(inp, "rb") as f:
        s = f.read()
    n = len(s)
    recv, pend, send = [65535] * 256, [0] * 256, [65535] * 256
    crecv, cpend, csend = 65535, 0, 65535
    frames = emitted = data = 0
    o = bytearray()
    pack_hdr, u32 = struct.Struct(">BHBBI"), struct.Struct(">I")
    resp = bytes([136, 15, 13, 1, 48])
    t0 = time.perf_counter_ns()
    p = 0
    while p < n:
        if n - p < 9:
            die("truncated")
        ln = (s[p] << 16) | (s[p + 1] << 8) | s[p + 2]
        ty, fl = s[p + 3], s[p + 4]
        sid = u32.unpack_from(s, p + 5)[0] & 0x7FFFFFFF
        if ln > 16384:
            die("frame too large")
        if n - p - 9 < ln:
            die("truncated")
        q = p + 9
        if ty == 0:
            if sid == 0:
                die("DATA on stream 0")
            dl = ln
            if fl & 8:
                if ln == 0 or s[q] >= ln:
                    die("bad padding")
                dl = ln - 1 - s[q]
            k = sid >> 1
            crecv -= ln
            recv[k] -= ln
            if crecv < 0 or recv[k] < 0:
                die("flow control")
            cpend += ln
            pend[k] += ln
            if cpend >= 32768:
                o += pack_hdr.pack(0, 4, 8, 0, 0) + u32.pack(cpend)
                crecv += cpend
                cpend = 0
                emitted += 1
            if pend[k] >= 32768:
                o += pack_hdr.pack(0, 4, 8, 0, sid) + u32.pack(pend[k])
                recv[k] += pend[k]
                pend[k] = 0
                emitted += 1
            data += dl
        elif ty == 1:
            if sid == 0:
                die("HEADERS on stream 0")
            h = (1 if fl & 8 else 0) + (5 if fl & 32 else 0)
            if ln < h or h + (s[q] if fl & 8 else 0) > ln:
                die("bad HEADERS padding")
            o += pack_hdr.pack(0, 5, 1, 4, sid) + resp
            emitted += 1
        elif ty == 2:
            if sid == 0 or ln != 5 or (u32.unpack_from(s, q)[0] & 0x7FFFFFFF) == sid:
                die("bad PRIORITY")
        elif ty == 3:
            if sid == 0 or ln != 4:
                die("bad RST_STREAM")
        elif ty == 4:
            if sid != 0:
                die("SETTINGS on a stream")
            if fl & 1:
                if ln:
                    die("SETTINGS ACK with payload")
            else:
                if ln % 6:
                    die("SETTINGS length")
                for x in range(q, q + ln, 6):
                    i, v = struct.unpack_from(">HI", s, x)
                    if (i == 2 and v > 1) or (i == 4 and v > 0x7FFFFFFF) or (i == 5 and not 16384 <= v <= 16777215):
                        die("bad setting")
                o += pack_hdr.pack(0, 0, 4, 1, 0)
                emitted += 1
        elif ty == 6:
            if sid != 0 or ln != 8:
                die("bad PING")
            if not fl & 1:
                o += pack_hdr.pack(0, 8, 6, 1, 0) + s[q:q + 8]
                emitted += 1
        elif ty == 7:
            if sid != 0 or ln < 8:
                die("bad GOAWAY")
        elif ty == 8:
            if ln != 4:
                die("bad WINDOW_UPDATE")
            inc = u32.unpack_from(s, q)[0] & 0x7FFFFFFF
            if inc == 0:
                die("zero increment")
            if sid == 0:
                csend += inc
                if csend > 0x7FFFFFFF:
                    die("overflow")
            else:
                send[sid >> 1] += inc
                if send[sid >> 1] > 0x7FFFFFFF:
                    die("overflow")
        elif ty == 9:
            if sid == 0:
                die("CONTINUATION on stream 0")
        frames += 1
        p = q + ln
    dt = time.perf_counter_ns() - t0
    if out:
        with open(out, "wb") as f:
            f.write(o)
    else:
        print("h2 %d %d %d %d ns=%d" % (frames, emitted, len(o), data, dt))


# ---------------- WebSocket ----------------
def mask(payload, key):
    n = len(payload)
    k = int.from_bytes((key * ((n >> 2) + 1))[:n], "little")
    return (int.from_bytes(payload, "little") ^ k).to_bytes(n, "little")


def run_ws(inp, out):
    with open(inp, "rb") as f:
        data = f.read()
    if len(data) != 67108864:
        die("ws.bin must be 64 MiB")
    F = 1048576
    t0 = time.perf_counter_ns()
    wire = []
    for k in range(64):
        key = struct.pack("<I", (k * 2654435761 + 12345) & 0xFFFFFFFF)
        wire.append(bytes((0x82, 0xFF)) + struct.pack(">Q", F) + key + mask(data[k * F:(k + 1) * F], key))
    plain, off = [], 0
    for w in wire:
        b0, b1 = w[0], w[1]
        if b0 & 0x70 or b0 & 0x0F != 2 or not b0 & 0x80 or not b1 & 0x80:
            die("bad frame header")
        l7 = b1 & 127
        if l7 < 126:
            ln, hl = l7, 2
        elif l7 == 126:
            ln, hl = struct.unpack_from(">H", w, 2)[0], 4
            if ln < 126:
                die("non-minimal")
        else:
            ln, hl = struct.unpack_from(">Q", w, 2)[0], 10
            if ln >> 63 or ln < 65536 or ln > F:
                die("bad 64-bit length")
        plain.append(mask(w[hl + 4:hl + 4 + ln], w[hl:hl + 4]))
        off += ln
    ok = 1 if off == len(data) and b"".join(plain) == data else 0
    dt = time.perf_counter_ns() - t0
    if out:
        with open(out, "wb") as f:
            for w in wire:
                f.write(w)
    else:
        print("ws 64 %d %d %d ns=%d" % (sum(map(len, wire)), off, ok, dt))


def main():
    if len(sys.argv) < 3:
        die("usage: baseline.py hpack|h2frames|ws FILE|- [OUT]")
    wk, inp = sys.argv[1], sys.argv[2]
    out = sys.argv[3] if len(sys.argv) > 3 else None
    if wk == "hpack":
        run_hpack(out)
    elif wk == "h2frames":
        run_h2(inp, out)
    elif wk == "ws":
        run_ws(inp, out)
    else:
        die("unknown workload")


if __name__ == "__main__":
    main()
