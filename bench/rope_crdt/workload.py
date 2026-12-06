#!/usr/bin/env python3
"""bench/rope_crdt/workload.py -- Python arm of the exp.rope / exp.crdt_rga benchmark (same algorithms as Alien).

Usage: workload.py rope | rga   (prints "ms=<kernel ms> sha256=<digest> ..." like the Alien arm)
"""
import hashlib
import sys
import time

sys.setrecursionlimit(10000)
M32 = 0xFFFFFFFF


def xs(x):
    x ^= (x << 13) & M32
    x ^= x >> 17
    x ^= (x << 5) & M32
    return x & M32


WORDS = ["the ", "quick ", "brown ", "fox ", "jumps\n", "é", "€", "😀", "over ", "lazy ", "dog\n", "\r\n", "λ ",
         "data ", "rope ", "ok\n"]
WORDS = [w.encode() for w in WORDS]
SNIPS = [s.encode() for s in ["a", "hello ", "\n", "é", "€x", "😀\n", "line\r\n", "zz"]]
RSNIPS = ["a", "bc", "é", "😀z", "\n", "xyz"]

# ---------------------------------------------------------------- persistent AVL rope
MAXL, MINL, TGT = 1024, 256, 768


class Leaf:
    __slots__ = ("s", "c", "l")

    def __init__(self, s, c=-1, l=-1):
        self.s = s
        self.c = len(s.decode()) if c < 0 else c
        self.l = s.count(b"\n") if l < 0 else l


class Node:
    __slots__ = ("a", "b", "h", "n", "c", "l")

    def __init__(self, a, b):
        self.a, self.b = a, b
        self.h = 1 + max(ht(a), ht(b))
        self.n = nb(a) + nb(b)
        self.c = a.c + b.c
        self.l = a.l + b.l


EMPTY = Leaf(b"")


def ht(r):
    return 1 if type(r) is Leaf else r.h


def nb(r):
    return len(r.s) if type(r) is Leaf else r.n


def bal(a, b):
    ha, hb = ht(a), ht(b)
    if ha > hb + 1:
        x, y = a.a, a.b
        if ht(x) >= ht(y):
            return Node(x, Node(y, b))
        return Node(Node(x, y.a), Node(y.b, b))
    if hb > ha + 1:
        x, y = b.a, b.b
        if ht(y) >= ht(x):
            return Node(Node(a, x), y)
        return Node(Node(a, x.a), Node(x.b, y))
    return Node(a, b)


def join(a, b):
    if nb(a) == 0:
        return b
    if nb(b) == 0:
        return a
    if ht(a) > ht(b) + 1:
        return bal(a.a, join(a.b, b))
    if ht(b) > ht(a) + 1:
        return bal(join(a, b.a), b.b)
    return Node(a, b)


def last_text(r):
    while type(r) is not Leaf:
        r = r.b
    return r.s


def first_text(r):
    while type(r) is not Leaf:
        r = r.a
    return r.s


def drop_last(r):
    return EMPTY if type(r) is Leaf else join(r.a, drop_last(r.b))


def drop_first(r):
    return EMPTY if type(r) is Leaf else join(drop_first(r.a), r.b)


def back_to_boundary(s, i):
    while 0 < i < len(s) and (s[i] & 0xC0) == 0x80:
        i -= 1
    return i


def build(v, lo, hi):
    if hi - lo == 1:
        return v[lo]
    m = (lo + hi) // 2
    return Node(build(v, lo, m), build(v, m, hi))


def of_str(s):
    if not s:
        return EMPTY
    out, i, n = [], 0, len(s)
    while i < n:
        want = i + TGT
        e = n if want + MINL >= n else back_to_boundary(s, want)
        out.append(Leaf(s[i:e]))
        i = e
    return build(out, 0, len(out))


def leaves_of(s):
    return Leaf(s) if len(s) <= MAXL else of_str(s)


def concat(a, b):
    if nb(a) == 0:
        return b
    if nb(b) == 0:
        return a
    x, y = last_text(a), first_text(b)
    if len(x) >= MINL and len(y) >= MINL:
        return join(a, b)
    return seam(drop_last(a), x + y, drop_first(b))


def seam(a, c, b):
    if len(c) >= MINL or nb(a) == 0 or nb(b) == 0:
        return join(join(a, leaves_of(c)), b)
    return join(join(drop_last(a), leaves_of(last_text(a) + c)), b)


def split_at(r, i):
    if type(r) is Leaf:
        if i <= 0:
            return EMPTY, r
        if i >= len(r.s):
            return r, EMPTY
        return Leaf(r.s[:i]), Leaf(r.s[i:])
    na = nb(r.a)
    if i == na:
        return r.a, r.b
    if i < na:
        p, q = split_at(r.a, i)
        return p, join(q, r.b)
    p, q = split_at(r.b, i - na)
    return join(r.a, p), q


def ins_leaf(r, i, s, cs, ls):
    if type(r) is Leaf:
        t = r.s[:i] + s + r.s[i:]
        return Leaf(t, r.c + cs, r.l + ls) if len(t) <= MAXL else of_str(t)
    na = nb(r.a)
    if i < na:
        x = ins_leaf(r.a, i, s, cs, ls)
        return Node(x, r.b) if ht(x) == ht(r.a) else join(x, r.b)
    x = ins_leaf(r.b, i - na, s, cs, ls)
    return Node(r.a, x) if ht(x) == ht(r.b) else join(r.a, x)


def insert(r, i, s):
    if not s:
        return r
    if nb(r) == 0:
        return of_str(s)
    if len(s) <= MAXL:
        return ins_leaf(r, i, s, len(s.decode()), s.count(b"\n"))
    p, q = split_at(r, i)
    return concat(concat(p, of_str(s)), q)


def del_leaf(r, i, j, fst, lst):
    if type(r) is Leaf:
        m = len(r.s) - (j - i)
        if m > 0 and (fst or lst or m >= MINL):
            cut = r.s[i:j]
            return Leaf(r.s[:i] + r.s[j:], r.c - len(cut.decode()), r.l - cut.count(b"\n"))
        return None
    na = nb(r.a)
    if j <= na:
        x = del_leaf(r.a, i, j, fst, False)
        return None if x is None else Node(x, r.b)
    if i >= na:
        x = del_leaf(r.b, i - na, j - na, False, lst)
        return None if x is None else Node(r.a, x)
    return None


def delete(r, i, j):
    if i == j:
        return r
    f = del_leaf(r, i, j, True, True)
    if f is not None:
        return f
    p, q = split_at(r, i)
    return concat(p, split_at(q, j - i)[1])


def c2b(r, ci):
    acc = 0
    while type(r) is not Leaf:
        if ci < r.a.c:
            r = r.a
        else:
            ci -= r.a.c
            acc += nb(r.a)
            r = r.b
    return acc + len(r.s.decode()[:ci].encode())


def l2b(r, k):
    acc = 0
    while type(r) is not Leaf:
        if k <= r.a.l:
            r = r.a
        else:
            k -= r.a.l
            acc += nb(r.a)
            r = r.b
    p = -1
    for _ in range(k):
        p = r.s.index(b"\n", p + 1)
    return acc + p + 1


def substr(r, i, j, out):
    if i >= j or i >= nb(r) or j <= 0:
        return
    if type(r) is Leaf:
        out.append(r.s[max(i, 0):min(j, len(r.s))])
        return
    na = nb(r.a)
    substr(r.a, i, j, out)
    substr(r.b, i - na, j - na, out)


def line(r, k):
    st = 0 if k == 0 else l2b(r, k)
    en = nb(r) if k == r.l else l2b(r, k + 1)
    out = []
    substr(r, st, en, out)
    return b"".join(out)


def to_bytes(r):
    out = []
    substr(r, 0, nb(r), out)
    return b"".join(out)


def rope_main():
    x, doc = 2463534242, bytearray()
    while True:
        x = xs(x)
        w = WORDS[x % 16]
        if len(doc) + len(w) > 1048576:
            break
        doc += w
    t0 = time.perf_counter()
    r, x, csum, snaps = of_str(bytes(doc)), 88172645, 0, []
    for i in range(100000):
        if i % 10000 == 0:
            snaps.append(r)
        x1 = xs(x); x2 = xs(x1); x3 = xs(x2); x = x3
        op, nc = x1 % 100, r.c
        if op < 45:
            r = insert(r, c2b(r, x2 % (nc + 1)), SNIPS[x3 % 8])
        elif op < 90:
            if nc > 0:
                ci = x2 % nc
                cj = min(nc, ci + 1 + x3 % 8)
                r = delete(r, c2b(r, ci), c2b(r, cj))
        else:
            ln = line(r, x2 % (r.l + 1))
            csum = (csum * 31 + len(ln) + (ln[0] if ln else 0)) & M32
    ms = (time.perf_counter() - t0) * 1000.0
    txt = to_bytes(r)
    print("ms=%.3f sha256=%s checksum=%d snapsum=%d len=%d" % (ms, hashlib.sha256(txt).hexdigest(), csum,
                                                              sum(nb(s) for s in snaps), len(txt)))


# ---------------------------------------------------------------- RGA (blocks of <= 64 elements, chunks of <= 64 blocks)
BMAX, BHALF, CMAX = 64, 32, 64


class Rga:
    def __init__(self, r):
        self.r, self.clock, self.vc = r, 0, {}
        self.chunks = []          # each chunk: [blocks, vis]; block: [serial, els, vis]; element: [id, key, origin, dead, ch]
        self.bpos, self.where = [], {}
        self.pending, self.prep, self.nvis = {}, {}, 0

    def find(self, eid):
        ser = self.where.get(eid)
        if ser is None:
            return None
        ci, bi = self.bpos[ser]
        for off, e in enumerate(self.chunks[ci][0][bi][1]):
            if e[0] == eid:
                return ci, bi, off
        return None

    def next_blk(self, ci, bi):
        if bi + 1 < len(self.chunks[ci][0]):
            return ci, bi + 1
        if ci + 1 < len(self.chunks):
            return ci + 1, 0
        return None

    def skip(self, ci, bi, off, key):
        cs = self.chunks
        while True:
            els = cs[ci][0][bi][1]
            if off < len(els):
                if els[off][1] > key:
                    off += 1
                    continue
                return ci, bi, off
            nx = self.next_blk(ci, bi)
            if nx is not None and cs[nx[0]][0][nx[1]][1][0][1] > key:
                ci, bi, off = nx[0], nx[1], 1
                continue
            return ci, bi, off

    def cut(self, els, ser, nxt):
        n = len(els)
        k = (n + BHALF - 1) // BHALF
        sz = (n + k - 1) // k
        pieces, i = [], 0
        while i < n:
            piece = els[i:i + sz]
            pieces.append([ser, piece, sum(1 for e in piece if not e[3])])
            i += sz
            ser, nxt = nxt, nxt + 1
        return pieces, ser

    def regroup(self, blks):
        half = CMAX // 2
        return [[blks[i:i + half], sum(b[2] for b in blks[i:i + half])] for i in range(0, len(blks), half)]

    def relayout(self, pieces, nser):
        for b in pieces:
            for e in b[1]:
                self.where[e[0]] = b[0]
        self.bpos = [None] * nser
        for ci, c in enumerate(self.chunks):
            for bi, b in enumerate(c[0]):
                self.bpos[b[0]] = (ci, bi)

    def insert_at(self, ci, bi, off, nw):
        self.nvis += len(nw)
        if not self.chunks:
            pieces, nser = self.cut(list(nw), 0, 1)
            self.chunks = self.regroup(pieces)
            self.relayout(pieces, nser)
            return
        c = self.chunks[ci]
        blk = c[0][bi]
        els = blk[1][:off] + nw + blk[1][off:]
        if len(els) <= BMAX:
            c[0][bi] = [blk[0], els, blk[2] + len(nw)]
            c[1] += len(nw)
            for e in nw:
                self.where[e[0]] = blk[0]
            return
        pieces, nser = self.cut(els, blk[0], len(self.bpos))
        blks = c[0][:bi] + pieces + c[0][bi + 1:]
        mid = [[blks, c[1] + len(nw)]] if len(blks) <= CMAX else self.regroup(blks)
        self.chunks = self.chunks[:ci] + mid + self.chunks[ci + 1:]
        self.relayout(pieces, nser)

    def integrate(self, op, q):
        if op[0] == 1:
            _, r, s, l, o, t = op
            nw, prev = [], o
            for j, ch in enumerate(t):
                eid = (r << 36) | (s + j)
                nw.append([eid, ((l + j) << 24) | r, prev, False, ch])
                prev = eid
            if not self.chunks:
                pos = (0, 0, 0)
            elif q is None:
                pos = self.skip(0, 0, 0, nw[0][1])
            else:
                pos = self.skip(q[0], q[1], q[2] + 1, nw[0][1])
            self.insert_at(pos[0], pos[1], pos[2], nw)
            last, top = s + len(t) - 1, l + len(t) - 1
        else:
            _, r, s, l, x = op
            c = self.chunks[q[0]]
            blk = c[0][q[1]]
            e = blk[1][q[2]]
            if not e[3]:
                els = list(blk[1])
                els[q[2]] = [e[0], e[1], e[2], True, e[4]]
                c[0][q[1]] = [blk[0], els, blk[2] - 1]
                c[1] -= 1
                self.nvis -= 1
            last, top = s, l
        self.vc[r] = last
        self.clock = max(self.clock, top)

    def readiness(self, op):
        # returns "dup", "bad", "wait", or ("ready", position-or-None)
        r, s = op[1], op[2]
        k = len(op[5]) if op[0] == 1 else 1
        have = self.vc.get(r, 0)
        if s + k - 1 <= have:
            return "dup"
        if s <= have:
            return "bad"
        if s > have + 1:
            return "wait"
        dep = op[4]
        if dep == 0:
            return ("ready", None)
        q = self.find(dep)
        if q is None:
            return "wait"
        e = self.chunks[q[0]][0][q[1]][1][q[2]]
        return ("ready", q) if op[3] > (e[1] >> 24) else "bad"

    def trim(self, op):
        if op[0] != 1:
            return op
        _, r, s, l, o, t = op
        have = self.vc.get(r, 0)
        if s <= have < s + len(t) - 1:
            n = have - s + 1
            return (1, r, s + n, l + n, (r << 36) | (s + n - 1), t[n:])
        return op

    def enqueue(self, op):
        units = [op] if op[0] == 2 else [(1, op[1], op[2] + j, op[3] + j, op[4] if j == 0 else (op[1] << 36) | (op[2] + j - 1), ch)
                                          for j, ch in enumerate(op[5])]
        for u in units:
            key = (u[1] << 36) | u[2]
            if key not in self.pending:
                self.pending[key] = u
                self.prep[u[1]] = self.prep.get(u[1], 0) + 1

    def drain(self):
        moved = True
        while moved:
            moved = False
            for r in list(self.prep.keys()):
                while True:
                    s = self.vc.get(r, 0) + 1
                    op = self.pending.get((r << 36) | s)
                    if op is None:
                        break
                    rd = self.readiness(op)
                    if rd == "wait":
                        break
                    del self.pending[(r << 36) | s]
                    self.prep[r] -= 1
                    if self.prep[r] == 0:
                        del self.prep[r]
                    if rd not in ("dup", "bad"):
                        self.integrate(op, rd[1])
                        moved = True
                    if r not in self.prep:
                        break

    def apply(self, op):
        op = self.trim(op)
        rd = self.readiness(op)
        if rd == "wait":
            self.enqueue(op)
        elif rd not in ("dup", "bad"):
            self.integrate(op, rd[1])
            self.drain()

    def vis_pos(self, i):
        for ci, c in enumerate(self.chunks):
            if i >= c[1]:
                i -= c[1]
                continue
            for bi, b in enumerate(c[0]):
                if i >= b[2]:
                    i -= b[2]
                    continue
                for off, e in enumerate(b[1]):
                    if not e[3]:
                        if i == 0:
                            return ci, bi, off
                        i -= 1
        raise IndexError(i)

    def elem(self, p):
        return self.chunks[p[0]][0][p[1]][1][p[2]]

    def local_insert(self, pos, text):
        o = 0 if pos == 0 else self.elem(self.vis_pos(pos - 1))[0]
        op = (1, self.r, self.vc.get(self.r, 0) + 1, self.clock + 1, o, text)
        self.apply(op)
        return op

    def local_delete(self, pos, n):
        ids, (ci, bi, off) = [], self.vis_pos(pos)
        while len(ids) < n:
            els = self.chunks[ci][0][bi][1]
            if off >= len(els):
                ci, bi = self.next_blk(ci, bi)
                off = 0
                continue
            if not els[off][3]:
                ids.append(els[off][0])
            off += 1
        ops = []
        for x in ids:
            op = (2, self.r, self.vc.get(self.r, 0) + 1, self.clock + 1, x)
            self.apply(op)
            ops.append(op)
        return ops

    def text(self):
        return "".join(e[4] for c in self.chunks for b in c[0] for e in b[1] if not e[3])

    def elems(self):
        return sum(len(b[1]) for c in self.chunks for b in c[0])


def rga_main():
    t0 = time.perf_counter()
    reps = [Rga(1), Rga(2), Rga(3)]
    x, cur, prev, edits = 2463534242, [[], [], []], [[], [], []], 0

    def deliver(i):
        nonlocal x
        v = prev[(i + 1) % 3] + prev[(i + 2) % 3]
        for k in range(len(v) - 1, 0, -1):
            x = xs(x)
            j = x % (k + 1)
            v[k], v[j] = v[j], v[k]
        for op in v:
            reps[i].apply(op)

    while edits < 50000:
        for i in range(3):
            for _ in range(25):
                d = reps[i]
                x1 = xs(x); x2 = xs(x1); x3 = xs(x2); x = x3
                n = d.nvis
                if n == 0 or x1 % 100 < 60:
                    cur[i].append(d.local_insert(x2 % (n + 1), RSNIPS[x3 % 6]))
                else:
                    p = x2 % n
                    k = 1 if p + 2 > n else 1 + x3 % 2
                    cur[i].extend(d.local_delete(p, k))
                edits += 1
        for i in range(3):
            deliver(i)
        prev, cur = cur, [[], [], []]
    for i in range(3):
        deliver(i)
    ms = (time.perf_counter() - t0) * 1000.0
    ta = reps[0].text()
    conv = ta == reps[1].text() == reps[2].text()
    elems = reps[0].elems()
    print("ms=%.3f sha256=%s converged=%d chars=%d elems=%d edits=%d" % (
        ms, hashlib.sha256(ta.encode()).hexdigest(), 1 if conv else 0, reps[0].nvis, elems, edits))


if __name__ == "__main__":
    {"rope": rope_main, "rga": rga_main}[sys.argv[1] if len(sys.argv) > 1 else "rope"]()
