#!/usr/bin/env python3
"""bench/pathfind/baseline.py -- CPython 3 reference baseline using stdlib heapq (C-backed)."""
import bisect
import heapq
import math
import os
import struct
import sys
from time import perf_counter_ns

CARD = 93222358
DIAG = 131836323
DDIFF = 38613965
INF = 1 << 59
HMOD = 2147483647
SQRT2 = math.sqrt(2.0)


def octile(x, y, gx, gy):
    dx = x - gx if x > gx else gx - x
    dy = y - gy if y > gy else gy - y
    return dy * CARD + dx * DDIFF if dx < dy else dx * CARD + dy * DDIFF


def recon_grid(par, goal, s, expand):
    xs = []
    ys = []
    cur = goal
    while par[cur] >= 0:
        cy, cx = divmod(cur, s)
        p = par[cur]
        if not expand:
            xs.append(cx - 1)
            ys.append(cy - 1)
        else:
            py0, px0 = divmod(p, s)
            dx = 1 if px0 > cx else (-1 if px0 < cx else 0)
            dy = 1 if py0 > cy else (-1 if py0 < cy else 0)
            adx = cx - px0 if cx > px0 else px0 - cx
            ady = cy - py0 if cy > py0 else py0 - cy
            d = adx if adx > ady else ady
            vx, vy = cx - 1, cy - 1
            for _ in range(d):
                xs.append(vx)
                ys.append(vy)
                vx += dx
                vy += dy
        cur = p
    sy, sx = divmod(cur, s)
    xs.append(sx - 1)
    ys.append(sy - 1)
    xs.reverse()
    ys.reverse()
    ncard = 0
    ndiag = 0
    for i in range(1, len(xs)):
        if xs[i] != xs[i - 1] and ys[i] != ys[i - 1]:
            ndiag += 1
        else:
            ncard += 1
    return ncard + ndiag * SQRT2


def load_grid(d):
    with open(os.path.join(d, "grid.bin"), "rb") as f:
        raw = f.read()
    w, h, q = struct.unpack_from("<III", raw, 0)
    s = w + 2
    pn = s * (h + 2)
    pad = bytearray(b"\x01") * pn
    off = 12
    for y in range(h):
        row_start = (y + 1) * s + 1
        src_start = off + y * w
        pad[row_start : row_start + w] = raw[src_start : src_start + w]
    qoff = 12 + w * h
    vals = struct.unpack_from(f"<{4 * q}I", raw, qoff)
    return w, h, q, s, pn, pad, vals[:q], vals[q : 2 * q], vals[2 * q : 3 * q], vals[3 * q :]


def run_grid_astar(d):
    w, h, q, s, pn, pad, sxs, sys_, gxs, gys = load_grid(d)
    gdist = [0] * pn
    state = [0] * pn
    par = [0] * pn
    found = [False] * q
    costs = [0.0] * q
    dxs = (0, 0, -1, 1, -1, 1, -1, 1)
    dys = (-1, 1, 0, 0, -1, -1, 1, 1)
    doff = (-s, s, -1, 1, -s - 1, -s + 1, s - 1, s + 1)
    creq = (0, 0, 0, 0, 5, 9, 6, 10)
    heappush = heapq.heappush
    heappop = heapq.heappop

    t0 = perf_counter_ns()
    stamp = 2
    for qi in range(q):
        sx, sy, gx, gy = sxs[qi] + 1, sys_[qi] + 1, gxs[qi] + 1, gys[qi] + 1
        sp, gp = sy * s + sx, gy * s + gx
        if pad[sp] or pad[gp]:
            stamp += 2
            continue
        if sp == gp:
            found[qi] = True
            stamp += 2
            continue
        gdist[sp] = 0
        state[sp] = stamp
        par[sp] = -1
        heap = [(octile(sx, sy, gx, gy), sp)]
        ok = False
        closed = stamp + 1
        while heap:
            _, u = heappop(heap)
            if state[u] == closed:
                continue
            if u == gp:
                ok = True
                break
            state[u] = closed
            gu = gdist[u]
            uy, ux = divmod(u, s)
            cm = 0
            for idx in range(8):
                nv = u + doff[idx]
                walk = pad[nv] == 0
                if idx < 4:
                    if not walk:
                        continue
                    cm |= 1 << idx
                    ng = gu + CARD
                else:
                    if not walk or (cm & creq[idx]) != creq[idx]:
                        continue
                    ng = gu + DIAG
                st = state[nv]
                if st == closed or (st == stamp and ng >= gdist[nv]):
                    continue
                gdist[nv] = ng
                state[nv] = stamp
                par[nv] = u
                heappush(heap, (ng + octile(ux + dxs[idx], uy + dys[idx], gx, gy), nv))
        found[qi] = ok
        if ok:
            costs[qi] = recon_grid(par, gp, s, False)
        stamp += 2
    dt = perf_counter_ns() - t0
    hval = 0
    for i in range(q):
        v = (1 + int(costs[i] * 1000000.0 + 0.5)) if found[i] else 0
        hval = (hval * 131 + (v % HMOD)) % HMOD
    print(f"{hval} {dt}")


def jps_jump_h(pad, p, dx, goal, s):
    while pad[p] == 0:
        if p == goal:
            return p
        if (pad[p - dx - s] and not pad[p - s]) or (pad[p - dx + s] and not pad[p + s]):
            return p
        p += dx
    return -1


def jps_jump_v(pad, p, ds, goal):
    while pad[p] == 0:
        if p == goal:
            return p
        if (pad[p - ds - 1] and not pad[p - 1]) or (pad[p - ds + 1] and not pad[p + 1]):
            return p
        p += ds
    return -1


def jps_jump_d(pad, p, dx, ds, goal, s):
    while True:
        if p == goal:
            return p
        if not pad[p + dx] and jps_jump_h(pad, p + dx, dx, goal, s) >= 0:
            return p
        if not pad[p + ds] and jps_jump_v(pad, p + ds, ds, goal) >= 0:
            return p
        np = p + dx + ds
        if not pad[np] and not pad[p + dx] and not pad[p + ds]:
            p = np
        else:
            return -1


def jps_bit(dx, dy):
    if dx == 0:
        return 1 if dy < 0 else 2
    if dy == 0:
        return 4 if dx < 0 else 8
    if dy < 0:
        return 16 if dx < 0 else 32
    return 64 if dx < 0 else 128


def jps_mask(pad, u, ux, uy, par_u, s):
    if par_u < 0:
        n, so, w, e = pad[u - s] == 0, pad[u + s] == 0, pad[u - 1] == 0, pad[u + 1] == 0
        m = (1 if n else 0) | (2 if so else 0) | (4 if w else 0) | (8 if e else 0)
        if not pad[u - s - 1] and n and w:
            m |= 16
        if not pad[u - s + 1] and n and e:
            m |= 32
        if not pad[u + s - 1] and so and w:
            m |= 64
        if not pad[u + s + 1] and so and e:
            m |= 128
        return m
    py, px = divmod(par_u, s)
    dx = 1 if ux > px else (-1 if ux < px else 0)
    dy = 1 if uy > py else (-1 if uy < py else 0)
    if dy == 0:
        fwd = pad[u + dx] == 0
        m = jps_bit(dx, 0) if fwd else 0
        if pad[u - dx - s] and not pad[u - s]:
            m |= jps_bit(0, -1)
            if fwd and not pad[u + dx - s]:
                m |= jps_bit(dx, -1)
        if pad[u - dx + s] and not pad[u + s]:
            m |= jps_bit(0, 1)
            if fwd and not pad[u + dx + s]:
                m |= jps_bit(dx, 1)
        return m
    if dx == 0:
        ds = dy * s
        fwd = pad[u + ds] == 0
        m = jps_bit(0, dy) if fwd else 0
        if pad[u - ds - 1] and not pad[u - 1]:
            m |= jps_bit(-1, 0)
            if fwd and not pad[u + ds - 1]:
                m |= jps_bit(-1, dy)
        if pad[u - ds + 1] and not pad[u + 1]:
            m |= jps_bit(1, 0)
            if fwd and not pad[u + ds + 1]:
                m |= jps_bit(1, dy)
        return m
    ds = dy * s
    hok, vok = pad[u + dx] == 0, pad[u + ds] == 0
    m = (jps_bit(dx, 0) if hok else 0) | (jps_bit(0, dy) if vok else 0)
    if hok and vok and not pad[u + dx + ds]:
        m |= jps_bit(dx, dy)
    return m


def run_grid_jps(d):
    w, h, q, s, pn, pad, sxs, sys_, gxs, gys = load_grid(d)
    gdist = [0] * pn
    state = [0] * pn
    par = [0] * pn
    found = [False] * q
    costs = [0.0] * q
    dxs = (0, 0, -1, 1, -1, 1, -1, 1)
    dys = (-1, 1, 0, 0, -1, -1, 1, 1)
    heappush = heapq.heappush
    heappop = heapq.heappop

    t0 = perf_counter_ns()
    stamp = 2
    for qi in range(q):
        sx, sy, gx, gy = sxs[qi] + 1, sys_[qi] + 1, gxs[qi] + 1, gys[qi] + 1
        sp, gp = sy * s + sx, gy * s + gx
        if pad[sp] or pad[gp]:
            stamp += 2
            continue
        if sp == gp:
            found[qi] = True
            stamp += 2
            continue
        gdist[sp] = 0
        state[sp] = stamp
        par[sp] = -1
        heap = [(octile(sx, sy, gx, gy), sp)]
        ok = False
        closed = stamp + 1
        while heap:
            _, u = heappop(heap)
            if state[u] == closed:
                continue
            if u == gp:
                ok = True
                break
            state[u] = closed
            gu = gdist[u]
            uy, ux = divmod(u, s)
            dm = jps_mask(pad, u, ux, uy, par[u], s)
            for idx in range(8):
                if (dm & (1 << idx)) == 0:
                    continue
                dx, dy = dxs[idx], dys[idx]
                if dy == 0:
                    jp = jps_jump_h(pad, u + dx, dx, gp, s)
                elif dx == 0:
                    jp = jps_jump_v(pad, u + dy * s, dy * s, gp)
                else:
                    jp = jps_jump_d(pad, u + dx + dy * s, dx, dy * s, gp, s)
                if jp < 0:
                    continue
                jy, jx = divmod(jp, s)
                adx = jx - ux if jx > ux else ux - jx
                ady = jy - uy if jy > uy else uy - jy
                ng = gu + ((adx + ady) * CARD if (adx == 0 or ady == 0) else adx * DIAG)
                st = state[jp]
                if st == closed or (st == stamp and ng >= gdist[jp]):
                    continue
                gdist[jp] = ng
                state[jp] = stamp
                par[jp] = u
                heappush(heap, (ng + octile(jx, jy, gx, gy), jp))
        found[qi] = ok
        if ok:
            costs[qi] = recon_grid(par, gp, s, True)
        stamp += 2
    dt = perf_counter_ns() - t0
    hval = 0
    for i in range(q):
        v = (1 + int(costs[i] * 1000000.0 + 0.5)) if found[i] else 0
        hval = (hval * 131 + (v % HMOD)) % HMOD
    print(f"{hval} {dt}")


def run_road_bidir(d):
    with open(os.path.join(d, "road.bin"), "rb") as f:
        raw = f.read()
    n, m, qb, qc = struct.unpack_from("<IIII", raw, 0)
    us = struct.unpack_from(f"<{m}I", raw, 16)
    vs = struct.unpack_from(f"<{m}I", raw, 16 + m * 4)
    ws = struct.unpack_from(f"<{m}I", raw, 16 + m * 8)
    srcs = struct.unpack_from(f"<{qb}I", raw, 16 + m * 12)
    dsts = struct.unpack_from(f"<{qb}I", raw, 16 + m * 12 + qc * 4)
    fwd = [[] for _ in range(n)]
    rev = [[] for _ in range(n)]
    for i in range(m):
        u, v, w = us[i], vs[i], ws[i]
        fwd[u].append((v, w))
        rev[v].append((u, w))
    df = [0] * n
    db = [0] * n
    stf = [0] * n
    stb = [0] * n
    parf = [-1] * n
    parb = [-1] * n
    ans = [-1] * qb
    heappush = heapq.heappush
    heappop = heapq.heappop

    t0 = perf_counter_ns()
    stamp = 2
    sink = 0
    for qi in range(qb):
        s, t = srcs[qi], dsts[qi]
        if s == t:
            ans[qi] = 0
            stamp += 2
            continue
        closed = stamp + 1
        df[s] = 0; stf[s] = stamp; parf[s] = -1
        db[t] = 0; stb[t] = stamp; parb[t] = -1
        hf = [(0, s)]
        hb = [(0, t)]
        mu = INF
        mu_u = -1
        mu_v = -1
        while True:
            while hf and stf[hf[0][1]] == closed:
                heappop(hf)
            while hb and stb[hb[0][1]] == closed:
                heappop(hb)
            if not hf or not hb or hf[0][0] + hb[0][0] >= mu:
                break
            if hf[0][0] <= hb[0][0]:
                du, u = heappop(hf)
                stf[u] = closed
                if stb[u] == closed and du + db[u] < mu:
                    mu, mu_u, mu_v = du + db[u], u, u
                for v, w in fwd[u]:
                    nd = du + w
                    if stb[v] == closed and nd + db[v] < mu:
                        mu, mu_u, mu_v = nd + db[v], u, v
                    st = stf[v]
                    if st == closed or (st == stamp and nd >= df[v]):
                        continue
                    df[v] = nd; stf[v] = stamp; parf[v] = u
                    heappush(hf, (nd, v))
            else:
                dv, v = heappop(hb)
                stb[v] = closed
                if stf[v] == closed and df[v] + dv < mu:
                    mu, mu_u, mu_v = df[v] + dv, v, v
                for u, w in rev[v]:
                    nd = dv + w
                    if stf[u] == closed and df[u] + nd < mu:
                        mu, mu_u, mu_v = df[u] + nd, u, v
                    st = stb[u]
                    if st == closed or (st == stamp and nd >= db[u]):
                        continue
                    db[u] = nd; stb[u] = stamp; parb[u] = v
                    heappush(hb, (nd, u))
        if mu_u >= 0:
            path = []
            x = mu_u
            while x >= 0:
                path.append(x)
                x = parf[x]
            path.reverse()
            x = parb[mu_v] if mu_u == mu_v else mu_v
            while x >= 0:
                path.append(x)
                x = parb[x]
            sink += len(path)
            ans[qi] = mu
        stamp += 2
    dt = perf_counter_ns() - t0
    if sink < 0:
        sys.stderr.write(str(sink))
    hval = 0
    for a in ans:
        v = a + 1 if a >= 0 else 0
        hval = (hval * 131 + (v % HMOD)) % HMOD
    print(f"{hval} {dt}")


def run_road_ch(d):
    with open(os.path.join(d, "road.bin"), "rb") as f:
        rraw = f.read()
    with open(os.path.join(d, "ch.bin"), "rb") as f:
        craw = f.read()
    _, m_orig, _, qc = struct.unpack_from("<IIII", rraw, 0)
    srcs = struct.unpack_from(f"<{qc}I", rraw, 16 + m_orig * 12)
    dsts = struct.unpack_from(f"<{qc}I", rraw, 16 + m_orig * 12 + qc * 4)
    n, fm, rm = struct.unpack_from("<III", craw, 0)
    off = 12
    foff = struct.unpack_from(f"<{n + 1}I", craw, off); off += (n + 1) * 4
    fto = struct.unpack_from(f"<{fm}I", craw, off); off += fm * 4
    fw = struct.unpack_from(f"<{fm}I", craw, off); off += fm * 4
    fmid = struct.unpack_from(f"<{fm}i", craw, off); off += fm * 4
    roff = struct.unpack_from(f"<{n + 1}I", craw, off); off += (n + 1) * 4
    rto = struct.unpack_from(f"<{rm}I", craw, off); off += rm * 4
    rw = struct.unpack_from(f"<{rm}I", craw, off); off += rm * 4
    rmid = struct.unpack_from(f"<{rm}i", craw, off)

    df = [0] * n
    db = [0] * n
    stf = [0] * n
    stb = [0] * n
    parf = [-1] * n
    parb = [-1] * n
    edf = [-1] * n
    edb = [-1] * n
    ans = [-1] * qc
    heappush = heapq.heappush
    heappop = heapq.heappop
    bisect_left = bisect.bisect_left

    t0 = perf_counter_ns()
    stamp = 2
    sink = 0
    for qi in range(qc):
        s, t = srcs[qi], dsts[qi]
        if s == t:
            ans[qi] = 0
            stamp += 2
            continue
        closed = stamp + 1
        df[s] = 0; stf[s] = stamp; parf[s] = -1; edf[s] = -1
        db[t] = 0; stb[t] = stamp; parb[t] = -1; edb[t] = -1
        hf = [(0, s)]
        hb = [(0, t)]
        mu = INF
        meet = -1
        turn = True
        while True:
            fok = bool(hf) and hf[0][0] < mu
            bok = bool(hb) and hb[0][0] < mu
            if not fok and not bok:
                break
            if fok and (not bok or turn):
                _, u = heappop(hf)
                turn = False
                if stf[u] == closed:
                    continue
                stf[u] = closed
                du = df[u]
                if stb[u] >= stamp and du + db[u] < mu:
                    mu, meet = du + db[u], u
                stalled = False
                for ei in range(roff[u], roff[u + 1]):
                    x = rto[ei]
                    if stf[x] >= stamp and df[x] + rw[ei] < du:
                        stalled = True
                        break
                if stalled:
                    continue
                for ei in range(foff[u], foff[u + 1]):
                    v = fto[ei]
                    nd = du + fw[ei]
                    if nd >= mu or stf[v] == closed or (stf[v] == stamp and nd >= df[v]):
                        continue
                    df[v] = nd; stf[v] = stamp; parf[v] = u; edf[v] = ei
                    heappush(hf, (nd, v))
            else:
                _, v = heappop(hb)
                turn = True
                if stb[v] == closed:
                    continue
                stb[v] = closed
                dv = db[v]
                if stf[v] >= stamp and df[v] + dv < mu:
                    mu, meet = df[v] + dv, v
                stalled = False
                for ei in range(foff[v], foff[v + 1]):
                    y = fto[ei]
                    if stb[y] >= stamp and db[y] + fw[ei] < dv:
                        stalled = True
                        break
                if stalled:
                    continue
                for ei in range(roff[v], roff[v + 1]):
                    u = rto[ei]
                    nd = dv + rw[ei]
                    if nd >= mu or stb[u] == closed or (stb[u] == stamp and nd >= db[u]):
                        continue
                    db[u] = nd; stb[u] = stamp; parb[u] = v; edb[u] = ei
                    heappush(hb, (nd, u))
        if meet >= 0:
            tmp = []
            c = meet
            while parb[c] >= 0:
                tmp.append((c, parb[c], edb[c], 1))
                c = parb[c]
            stk = tmp[::-1]
            c = meet
            while parf[c] >= 0:
                stk.append((parf[c], c, edf[c], 0))
                c = parf[c]
            path = [s]
            while stk and len(path) <= n:
                a, b, eid, is_rev = stk.pop()
                mid = rmid[eid] if is_rev else fmid[eid]
                if mid < 0:
                    path.append(b)
                else:
                    e1 = bisect_left(rto, a, roff[mid], roff[mid + 1])
                    e2 = bisect_left(fto, b, foff[mid], foff[mid + 1])
                    stk.append((mid, b, e2, 0))
                    stk.append((a, mid, e1, 1))
            sink += len(path)
            ans[qi] = mu
        stamp += 2
    dt = perf_counter_ns() - t0
    if sink < 0:
        sys.stderr.write(str(sink))
    hval = 0
    for a in ans:
        v = a + 1 if a >= 0 else 0
        hval = (hval * 131 + (v % HMOD)) % HMOD
    print(f"{hval} {dt}")


if __name__ == "__main__":
    w, d = sys.argv[1], sys.argv[2]
    if w == "grid_astar":
        run_grid_astar(d)
    elif w == "grid_jps":
        run_grid_jps(d)
    elif w == "road_bidir":
        run_road_bidir(d)
    elif w == "road_ch":
        run_road_ch(d)
    else:
        sys.exit(2)
