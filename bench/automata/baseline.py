"""Independent CPython reference arm for the fixed-width automata fixtures."""
from array import array
from pathlib import Path
import sys
from time import perf_counter_ns

HALF = 1 << 20
WIDTH = 8
ALPHABET = 16
MASK = (1 << 32) - 1
# int.bit_count was added in Python 3.10; keep older system interpreters usable.
popcount = getattr(int, 'bit_count', lambda x: bin(x).count('1'))


def cursors(freq, tails):
    out = []
    total = 0
    for count in freq:
        out.append(total + count if tails else total)
        total += count
    return out


def induce(s, ty, lms, freq):
    n = len(s)
    order = [-1] * n
    end = cursors(freq, True)
    for p in reversed(lms):
        c = s[p]
        end[c] -= 1
        order[end[c]] = p
    start = cursors(freq, False)
    for i in range(n):
        p = order[i] - 1
        if p >= 0 and not ty[p]:
            c = s[p]
            order[start[c]] = p
            start[c] += 1
    end = cursors(freq, True)
    for i in range(n - 1, -1, -1):
        p = order[i] - 1
        if p >= 0 and ty[p]:
            c = s[p]
            end[c] -= 1
            order[end[c]] = p
    return order


def lms_equal(s, ty, p, q):
    if s[p] != s[q]:
        return False
    p, q = p + 1, q + 1
    while s[p] == s[q] and ty[p] == ty[q]:
        if ty[p] == 2:
            return True
        p, q = p + 1, q + 1
    return False


def sais(s, alphabet):
    n = len(s)
    if n == 1:
        return [0]
    ty = bytearray(n)
    ty[-1] = 1
    for i in range(n - 2, -1, -1):
        nxt = ty[i + 1]
        ty[i] = (s[i] < s[i + 1]) or (s[i] == s[i + 1] and nxt != 0)
        if not ty[i] and nxt:
            ty[i + 1] = 2
    freq = [0] * alphabet
    lms = []
    for i, c in enumerate(s):
        freq[c] += 1
        if ty[i] == 2:
            lms.append(i)
    order = induce(s, ty, lms, freq)
    rank = [0] * ((n + 1) // 2)
    classes = 0
    prev = -1
    for p in order:
        if ty[p] == 2:
            if prev < 0 or not lms_equal(s, ty, prev, p):
                classes += 1
            rank[p >> 1] = classes - 1
            prev = p
    reduced = [rank[p >> 1] for p in lms]
    if len(reduced) == classes:
        seed = [0] * classes
        for i, c in enumerate(reduced):
            seed[c] = lms[i]
    else:
        seed = [lms[i] for i in sais(reduced, classes)]
    return induce(s, ty, seed, freq)


def suffixes(s):
    return sais([b + 1 for b in s] + [0], 257)


def kasai(s, sa):
    n = len(s)
    inv = [0] * (n + 1)
    for i, p in enumerate(sa):
        inv[p] = i
    lcp = [0] * (n + 1)
    h = 0
    for i, r in enumerate(inv[:-1]):
        j = sa[r - 1]
        while i + h < n and j + h < n and s[i + h] == s[j + h]:
            h += 1
        lcp[r] = h
        h -= h > 0
    return lcp


def run_sa(s):
    t = perf_counter_ns()
    sa = suffixes(s)
    lcp = kasai(s, sa)
    dt = perf_counter_ns() - t
    h = 0
    for a, b in zip(sa, lcp):
        h = (((h * 65599 + a) & MASK) * 65599 + b) & MASK
    return h, dt


def fm_build(s):
    counts = [0] * ALPHABET
    ranks = array('Q', [0]) * ((len(s) // 32 + 1) * ALPHABET)
    for p, a in enumerate(suffixes(s)):
        off = p & 31
        block = (p >> 5) * ALPHABET
        if not off:
            for b, count in enumerate(counts):
                ranks[block + b] = count << 32
        if a:
            b = s[a - 1] - 97
            ranks[block + b] |= 1 << off
            counts[b] += 1
    return ranks, [x + 1 for x in cursors(counts, False)]


def run_fm(s, keys):
    ranks, base = fm_build(s)
    h = 0
    t = perf_counter_ns()
    for i in range(0, len(keys), WIDTH):
        lo, hi = 0, len(s) + 1
        for b in reversed(keys[i:i + WIDTH]):
            c = b - 97
            lr, hr = ranks[(lo >> 5) * ALPHABET + c], ranks[(hi >> 5) * ALPHABET + c]
            lo = base[c] + (lr >> 32) + popcount(lr & ((1 << (lo & 31)) - 1))
            hi = base[c] + (hr >> 32) + popcount(hr & ((1 << (hi & 31)) - 1))
            if lo == hi:
                break
        h = (h * 65599 + hi - lo) & MASK
    return h, perf_counter_ns() - t


def ac_build(patterns):
    arcs = [[0] * ALPHABET]
    fail, output = [0], [[]]
    for i in range(0, len(patterns), WIDTH):
        u = 0
        for ch in patterns[i:i + WIDTH]:
            b = ch - 97
            if arcs[u][b] == 0:
                arcs[u][b] = len(arcs)
                arcs.append([0] * ALPHABET)
                fail.append(0)
                output.append([])
            u = arcs[u][b]
        output[u].append(i // WIDTH)
    queue = [0]
    for u in queue:
        row, fallback = arcs[u], arcs[fail[u]]
        for c, v in enumerate(row):
            if v:
                fail[v] = fallback[c] if u else 0
                queue.append(v)
            else:
                row[c] = fallback[c]
    return arcs, output


def run_ac(s, patterns):
    arcs, output = ac_build(patterns)
    u, hits = 0, []
    t = perf_counter_ns()
    for i, b in enumerate(s, 1):
        u = arcs[u][b - 97]
        for id_ in output[u]:
            hits.append((i - WIDTH, i, id_))
    dt = perf_counter_ns() - t
    h = 0
    for start, end, id_ in hits:
        h = (((((h * 65599 + start) & MASK) * 65599 + end) & MASK) * 65599 + id_) & MASK
    return h, dt


def build_filter(words):
    # Of three disjoint query chunks, at least one survives two edits unchanged.
    # Equal-length strings allow at most one insertion/deletion pair, so the shift is at most one.
    segments = ((0, 2, (0, 1)), (2, 3, (1, 2, 3)), (5, 3, (4, 5)))
    out = []
    for start, count, slots in segments:
        table = {}
        for i, word in enumerate(words):
            for off in slots:
                table.setdefault(word[off:off + count], []).append(i)
        out.append((start, count, table))
    return out


def distance(word, eq):
    # Complete Myers row update for every byte in a surviving candidate.
    pos, neg, score = 255, 0, WIDTH
    for ch in word:
        e = eq[ch]
        xv = e | neg
        xh = (((e & pos) + pos) ^ pos) | e
        ph, mh = neg | ~(xh | pos), pos & xh
        score += ((ph >> 7) & 1) - ((mh >> 7) & 1)
        ph = (ph << 1) | 1
        pos, neg = ((mh << 1) | ~(xv | ph)) & 255, ph & xv & 255
    return score


def run_fst(keys, queries):
    words = [keys[i:i + WIDTH] for i in range(0, len(keys), WIDTH)]
    index = build_filter(words)
    h = 0
    t = perf_counter_ns()
    for i in range(0, len(queries), WIDTH):
        q = queries[i:i + WIDTH]
        ids = set()
        for start, count, table in index:
            ids.update(table.get(q[start:start + count], ()))
        eq = [0] * 256
        for j, b in enumerate(q):
            eq[b] |= 1 << j
        for id_ in sorted(ids):
            d = distance(words[id_], eq)
            if d <= 2:
                h = (((h * 65599 + id_) & MASK) * 65599 + d) & MASK
        h = (h * 65599 + MASK) & MASK
    return h, perf_counter_ns() - t


def main(work, dir_):
    root = Path(dir_)
    read = lambda file: (root / file).read_bytes()
    if work == 'sa':
        result = run_sa(read('text.bin')[:HALF])
    elif work == 'fm':
        result = run_fm(read('text.bin')[:HALF], read('exact.bin'))
    elif work == 'ac':
        result = run_ac(read('text.bin'), read('patterns.bin'))
    elif work == 'fst':
        result = run_fst(read('words.bin'), read('fuzzy.bin'))
    else:
        raise ValueError('unknown workload')
    print(*result)


if __name__ == '__main__':
    main(*sys.argv[1:])
