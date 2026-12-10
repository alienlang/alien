"""Pure Python fixture decoding and ordered scalar graph kernels."""
import math
import multiprocessing as mp
import struct
import sys
import time

INIT = 2166136261


def mix(h, x):
    return ((h ^ x) * 16777619) & 0xFFFFFFFF


def qmix(h, x, scale):
    return mix(h, int(x * scale + (-0.5 if x < 0 else 0.5)))


def load(path, both):
    with open(path, 'rb') as f:
        data = f.read()
    n, m = struct.unpack_from('<II', data)
    if len(data) != 8 + 8 * m:
        raise ValueError('fixture size mismatch')
    edges = list(struct.iter_unpack('<II', memoryview(data)[8:]))
    off = [0] * (n + 1)
    for u, v in edges:
        off[u + 1] += 1
        if both:
            off[v + 1] += 1
    for u in range(n):
        off[u + 1] += off[u]
    adj = [0] * off[n]
    pos = off[:]
    for u, v in edges:
        adj[pos[u]] = v
        pos[u] += 1
        if both:
            adj[pos[v]] = u
            pos[v] += 1
    return off, adj, None


def ksum(values):
    s = e = 0.0
    for value in values:
        x = value - e
        t = s + x
        e = (t - s) - x
        s = t
    return s


def l1(a, b):
    return ksum(abs(x - y) for x, y in zip(a, b))


def rank_step(off, adj, d, a, norm):
    n = len(d)
    mass = ksum(a[u] for u in range(n) if not d[u])
    b = [(1.0 / n) * ((1.0 - 0.85) + 0.85 * mass)] * n
    for u, x in enumerate(a):
        if d[u]:
            y = 0.85 * x / d[u]
            for p in range(off[u], off[u + 1]):
                b[adj[p]] += y
    if norm:
        s = ksum(b)
        return [x / s for x in b]
    return b


def rank(g):
    off, adj, _ = g
    n = len(off) - 1
    d = [off[u + 1] - off[u] for u in range(n)]
    a = [1.0 / n] * n
    for _ in range(1000):
        b = rank_step(off, adj, d, a, True)
        if l1(a, b) < 1e-10:
            raw = rank_step(off, adj, d, a, False)
            if l1(a, raw) < 1e-10 and abs(ksum(a) - 1.0) < 1e-13:
                h = INIT
                for x in a:
                    h = qmix(h, x, 1e11)
                return h
        a = b
    raise RuntimeError('PageRank did not converge')


def source(g, s):
    off, adj, _ = g
    n = len(off) - 1
    d, sig, dep = [1e200] * n, [0.0] * n, [0.0] * n
    q = [s]
    d[s], sig[s] = 0.0, 1.0
    for u in q:
        dist = d[u] + 1.0
        for p in range(off[u], off[u + 1]):
            v = adj[p]
            if dist < d[v]:
                d[v] = dist
                sig[v] = sig[u]
                q.append(v)
            elif dist == d[v]:
                sig[v] += sig[u]
    for i in range(len(q) - 1, 0, -1):
        u = q[i]
        dist = d[u] + 1.0
        x = 0.0
        for p in range(off[u], off[u + 1]):
            v = adj[p]
            if dist == d[v]:
                x += (sig[u] / sig[v]) * (1.0 + dep[v])
        dep[u] = x
    return dep


# Each worker receives the immutable graph once, not once per source.
worker_graph = None


def init_worker(g):
    global worker_graph
    worker_graph = g


def parallel_source(s):
    return source(worker_graph, s)


def brandes(g, pool):
    n = len(g[0]) - 1
    out = [0.0] * n
    if pool is None:
        for s in range(n):
            for v, x in enumerate(source(g, s)):
                out[v] += x
    else:
        for s in range(0, n, 8):
            for row in pool.map(parallel_source, range(s, min(s + 8, n)), chunksize=1):
                for v, x in enumerate(row):
                    out[v] += x
    h = INIT
    for x in out:
        h = qmix(h, 0.5 * x, 1e5)
    return h


def triangle(g):
    off, adj, _ = g
    n = len(off) - 1
    degree = [off[u + 1] - off[u] for u in range(n)]
    end = [0]
    forward = []
    for u, du in enumerate(degree):
        for p in range(off[u], off[u + 1]):
            v = adj[p]
            dv = degree[v]
            if du < dv or (du == dv and u < v):
                forward.append(v)
        end.append(len(forward))
    seen, cnt = [-1] * n, [0] * n
    for u in range(n):
        for p in range(end[u], end[u + 1]):
            seen[forward[p]] = u
        for p in range(end[u], end[u + 1]):
            v = forward[p]
            for q in range(end[v], end[v + 1]):
                w = forward[q]
                if seen[w] == u:
                    cnt[u] += 1
                    cnt[v] += 1
                    cnt[w] += 1
    h = mix(INIT, sum(cnt) // 3)
    for x in cnt:
        h = mix(h, x)
    return h


def cores(g, h):
    off, adj, _ = g
    n = len(off) - 1
    degree = [off[u + 1] - off[u] for u in range(n)]
    b, pos, vert = [0] * (n + 1), [0] * n, [0] * n
    for d in degree:
        b[d] += 1
    x = 0
    for i in range(n):
        b[i], x = x, x + b[i]
    for u, d in enumerate(degree):
        i = b[d]
        b[d] += 1
        pos[u], vert[i] = i, u
    b[1:] = b[:n]
    b[0] = 0
    for u in vert:
        du = degree[u]
        for p in range(off[u], off[u + 1]):
            v = adj[p]
            dv = degree[v]
            if dv > du:
                j, i = b[dv], pos[v]
                w = vert[j]
                if i != j:
                    vert[i], vert[j], pos[w], pos[v] = w, v, i, j
                b[dv] += 1
                degree[v] -= 1
    for d in degree:
        h = mix(h, d)
    return h


def strengths(g):
    off, _, w = g
    n = len(off) - 1
    if w is None:
        return [float(off[u + 1] - off[u]) for u in range(n)]
    return [plain_sum(w[p] for p in range(off[u], off[u + 1])) for u in range(n)]


def plain_sum(xs):
    # Python 3.12 sum() uses a different float reduction.
    s = 0.0
    for x in xs:
        s += x
    return s


def modularity(g, part):
    off, adj, w = g
    d = strengths(g)
    total = plain_sum(d)
    if not total:
        return 0.0
    vol = [0.0] * len(d)
    internal = 0.0
    for u, c in enumerate(part):
        vol[c] += d[u] / total
        for p in range(off[u], off[u + 1]):
            if part[adj[p]] == c:
                internal += 1.0 if w is None else w[p]
    return internal / total - plain_sum(v * v for v in vol)


def moves(g, part):
    off, adj, w = g
    d = strengths(g)
    total = plain_sum(d)
    vol = [x / total for x in d]
    tmp = [0.0] * len(d)
    for _ in range(100):
        changed = False
        for u in range(len(d)):
            own = part[u]
            du = d[u] / total
            removed = vol[own] - du
            for p in range(off[u], off[u + 1]):
                v = adj[p]
                if u != v:
                    tmp[part[v]] += 1.0 if w is None else w[p]
            best, score = own, tmp[own] / total - du * removed
            tmp[own] = 0.0
            for p in range(off[u], off[u + 1]):
                v = adj[p]
                c = part[v]
                if v == u or c == own or not tmp[c]:
                    continue
                x = tmp[c] / total - du * vol[c]
                tmp[c] = 0.0
                if x > score + 1e-15:
                    best, score = c, x
            if best != own:
                vol[own], part[u], changed = removed, best, True
                vol[best] += du
        if not changed:
            break


def quotient(g, p, k):
    off, adj, w = g
    group = [[] for _ in range(k)]
    for u, c in enumerate(p):
        group[c].append(u)
    new_off, new_adj, new_w = [0], [], []
    idx = [-1] * k
    for members in group:
        start = len(new_adj)
        for u in members:
            for e in range(off[u], off[u + 1]):
                v = p[adj[e]]
                i = idx[v]
                x = 1.0 if w is None else w[e]
                if i >= start:
                    new_w[i] += x
                else:
                    idx[v] = len(new_adj)
                    new_adj.append(v)
                    new_w.append(x)
        new_off.append(len(new_adj))
    return new_off, new_adj, new_w


def communities(root):
    h = cores(root, triangle(root))
    g = root
    k = len(g[0]) - 1
    labels = list(range(k))
    score = modularity(g, labels)
    for level in range(32):
        if not g[1]:
            break
        n = len(g[0]) - 1
        p, seen, count = list(range(n)), [-1] * n, 0
        moves(g, p)
        for u, c in enumerate(p):
            if seen[c] < 0:
                seen[c] = count
                count += 1
            p[u] = seen[c]
        next_labels = [p[c] for c in labels]
        q = modularity(root, next_labels)
        if q < score:
            break
        labels, k, score = next_labels, count, q
        if count >= n or count <= 1 or level == 31:
            break
        g = quotient(g, p, k)
    for c in labels:
        h = mix(h, c)
    return qmix(mix(h, k), score, 1e11)


def measure(run):
    h = run()
    samples = []
    for _ in range(3):
        start = time.perf_counter_ns()
        x = run()
        samples.append((time.perf_counter_ns() - start) / 1e6)
        if x != h or not math.isfinite(samples[-1]):
            raise RuntimeError('unstable checksum or timing')
    print(f'CHECK {h} ' + ' '.join(f'{x:.6f}' for x in samples))


def main():
    kind, file = sys.argv[1:]
    g = load(file, kind != 'rank')
    if kind == 'brandes8':
        with mp.get_context('fork').Pool(8, init_worker, (g,)) as pool:
            measure(lambda: brandes(g, pool))
    else:
        run = {'rank': rank, 'brandes1': lambda g: brandes(g, None), 'communities': communities}[kind]
        measure(lambda: run(g))


if __name__ == '__main__':
    main()
