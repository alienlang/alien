"""Python/NumPy reference: packed arrays and the same four textidx workloads."""
from pathlib import Path
import sys
from time import perf_counter_ns

import numpy as np

N, Q, M = 500_000, 20_000, 20
OFF = N + Q * M
RANK, SAMPLE = 128, 16


def cursors(counts, ends):
    out = np.empty_like(counts)
    head = 0
    for i, c in enumerate(counts):
        n = head + int(c)
        out[i] = n if ends else head
        head = n
    return out


def lms(s, p):
    return p > 0 and s[p] and not s[p - 1]


def induce(x, s, counts, positions, order):
    sa = np.full(len(x), -1, dtype=np.int32)
    tails = cursors(counts, True)
    for i in reversed(order):
        p = positions[i]
        c = x[p]
        tails[c] -= 1
        sa[tails[c]] = p
    heads = cursors(counts, False)
    for i in range(len(sa)):
        p = int(sa[i]) - 1
        if p >= 0 and not s[p]:
            c = x[p]
            sa[heads[c]] = p
            heads[c] += 1
    tails = cursors(counts, True)
    for i in range(len(sa) - 1, -1, -1):
        p = int(sa[i]) - 1
        if p >= 0 and s[p]:
            c = x[p]
            tails[c] -= 1
            sa[tails[c]] = p
    return sa


def same_lms(x, s, a, b):
    j = 0
    while a + j < len(x) and b + j < len(x) and x[a + j] == x[b + j] and s[a + j] == s[b + j]:
        if j and (lms(s, a + j) or lms(s, b + j)):
            return lms(s, a + j) and lms(s, b + j)
        j += 1
    return False


def sais(x, k):
    n = len(x)
    if n == 1:
        return np.zeros(1, dtype=np.int32)
    s = bytearray(n)
    s[-1] = 1
    for i in range(n - 2, -1, -1):
        a, b = x[i], x[i + 1]
        s[i] = int(a < b or (a == b and s[i + 1]))
    m = sum(bool(lms(s, i)) for i in range(1, n))
    positions = np.empty(m, dtype=np.int32)
    j = 0
    for i in range(1, n):
        if lms(s, i):
            positions[j] = i
            j += 1
    order = np.arange(m, dtype=np.int32)
    counts = np.bincount(x, minlength=k).astype(np.int32)
    sa = induce(x, s, counts, positions, order)
    names = np.zeros(n, dtype=np.int32)
    name = prev = -1
    for lane in sa:
        p = int(lane)
        if lms(s, p):
            if prev < 0 or not same_lms(x, s, prev, p):
                name += 1
            names[p] = name
            prev = p
    reduced = names[positions]
    if name + 1 == m:
        order[reduced] = np.arange(m, dtype=np.int32)
    else:
        order = sais(reduced, name + 1)
    return induce(x, s, counts, positions, order)


def suffix(x):
    mapped = np.zeros(len(x) + 1, dtype=np.int32)
    np.add(np.frombuffer(x, dtype=np.uint8), 1, dtype=np.int32, out=mapped[:-1])
    return sais(mapped, 257)


def kasai(x, sa):
    n = len(x)
    r = np.full(n, -1, dtype=np.int32)
    for i, p in enumerate(sa):
        assert 0 <= p < n and r[p] == -1
        r[p] = i
    a = int(sa[0])
    for lane in sa[1:]:
        b = int(lane)
        assert x[a] < x[b] or (x[a] == x[b] and (a + 1 == n or b + 1 < n and r[a + 1] < r[b + 1]))
        a = b
    lcp = np.zeros(n, dtype=np.int32)
    k = 0
    for i, row in enumerate(r):
        if row == 0:
            k = 0
            continue
        j = int(sa[row - 1])
        while i + k < n and j + k < n and x[i + k] == x[j + k]:
            k += 1
        lcp[row] = k
        if k:
            k -= 1
    return lcp


def mix(h, v):
    return (h * 65599 + int(v)) & 0xFFFFFFFF


def digest(h, buf):
    for v in buf:
        h = mix(h, v)
    return mix(h, len(buf))


def work_sais(x):
    sa = suffix(x)[1:]
    return digest(digest(0, sa), kasai(x, sa))


class Index:
    symbols = tuple(bytes([i]) for i in range(256))

    def __init__(self, x, sa):
        n = len(sa)
        bwt = bytearray(n)
        hist = np.zeros(257, dtype=np.int32)
        hist[0] = 1
        self.primary = 0
        for i, lane in enumerate(sa):
            p = int(lane)
            if p:
                b = x[p - 1]
                bwt[i] = b
                hist[b + 1] += 1
            else:
                self.primary = i
        self.bwt = bytes(bwt)
        self.start = cursors(hist, False)
        self.lane = np.full(256, -1, dtype=np.int32)
        present = np.flatnonzero(hist[1:])
        self.width = len(present)
        self.lane[present] = np.arange(self.width, dtype=np.int32)
        self.cp = np.zeros((n // RANK + 1, self.width), dtype=np.int32)
        running = np.zeros(self.width, dtype=np.int32)
        self.bits = np.zeros((n + 31) // 32, dtype=np.uint32)
        self.before = np.zeros(len(self.bits), dtype=np.int32)
        self.pos = np.zeros(1 + len(x) // SAMPLE, dtype=np.int32)
        j = 0
        for i, lane in enumerate(sa):
            if i != self.primary:
                running[self.lane[bwt[i]]] += 1
            if (i + 1) % RANK == 0:
                self.cp[(i + 1) // RANK] = running
            if i % 32 == 0:
                self.before[i // 32] = j
            if int(lane) % SAMPLE == 0:
                self.bits[i // 32] |= np.uint32(1 << (i % 32))
                self.pos[j] = lane
                j += 1

    def occ(self, c, end):
        block = end // RANK
        base = block * RANK
        return (int(self.cp[block, self.lane[c]]) + self.bwt.count(self.symbols[c], base, end)
                - (c == 0 and base <= self.primary < end))

    def interval(self, q):
        lo, hi = 0, len(self.bwt)
        for c in reversed(q):
            if lo == hi:
                break
            if self.lane[c] < 0:
                return 0, 0
            first = int(self.start[c + 1])
            lo, hi = first + self.occ(c, lo), first + self.occ(c, hi)
        return lo, hi

    def restore(self, row):
        steps = 0
        while True:
            block, offset = divmod(row, 32)
            w, bit = int(self.bits[block]), 1 << offset
            if w & bit:
                return self.pos[int(self.before[block]) + (w & (bit - 1)).bit_count()] + steps
            c = self.bwt[row]
            row = int(self.start[c + 1]) + self.occ(c, row)
            steps += 1


def sift(v, root, n):
    while 2 * root + 1 < n:
        j = 2 * root + 1
        if j + 1 < n and v[j + 1] > v[j]:
            j += 1
        if v[root] >= v[j]:
            break
        v[root], v[j] = v[j], v[root]
        root = j


def sort_positions(v):
    for i in range(len(v) // 2 - 1, -1, -1):
        sift(v, i, len(v))
    for i in range(len(v) - 1, 0, -1):
        v[0], v[i] = v[i], v[0]
        sift(v, 0, i)


def work_fm(x, queries):
    f = Index(x, suffix(x))
    h = 0
    for i in range(Q):
        q = queries[i * M:(i + 1) * M]
        lo, hi = f.interval(q)
        h = mix(h, hi - lo)
        lo, hi = f.interval(q)
        out = np.fromiter((f.restore(j) for j in range(lo, hi)), count=hi - lo, dtype=np.int32)
        sort_positions(out)
        h = digest(h, out)
    return h


def work_myers(x, p):
    # Python's integers propagate carries over their native limbs in C.
    m = len(p)
    mask, top = (1 << m) - 1, 1 << (m - 1)
    peq = [0] * 256
    for i, b in enumerate(p):
        peq[b] |= 1 << i
    vp, vn = mask, 0
    score = m
    scores = np.empty(len(x) + 1, dtype=np.int32)
    scores[0] = score
    for i, b in enumerate(x):
        e = peq[b]
        v = e | vn
        d0 = ((((e & vp) + vp) & mask) ^ vp) | e
        hp, hn = vn | (mask ^ (d0 | vp)), d0 & vp
        ph, mh = (hp << 1) & mask, (hn << 1) & mask
        vp, vn = mh | (mask ^ (v | ph)), ph & v
        score += bool(hp & top) - bool(hn & top)
        scores[i + 1] = score
    best = int(scores.min())
    ends = np.flatnonzero(scores <= 4).astype(np.int32)
    return digest(digest(mix(0, best), ends), scores[ends])


def main():
    _, work, path = sys.argv
    blob = Path(path).read_bytes()
    assert len(blob) == OFF + 48 + 128
    x = memoryview(blob)[:N]
    queries = memoryview(blob)[N:OFF]
    p48, p128 = memoryview(blob)[OFF:OFF + 48], memoryview(blob)[OFF + 48:]
    jobs = {"sais": lambda: work_sais(x), "fm": lambda: work_fm(x, queries),
            "myers48": lambda: work_myers(x, p48), "myers128": lambda: work_myers(x, p128)}
    t = perf_counter_ns()
    checksum = jobs[work]()
    print(f"CHECK {checksum} {perf_counter_ns() - t}")


if __name__ == "__main__":
    main()
