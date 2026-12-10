# bench/datalog/datalog_py.py -- Python 3 indexed semi-naive Datalog baseline.
import sys
import time
from collections import defaultdict


def load_fixture(path):
    rows = []
    with open(path, "r") as f:
        for line in f:
            ps = line.split()
            if len(ps) == 2:
                rows.append((ps[0], int(ps[1]), 0))
            elif len(ps) >= 3:
                rows.append((ps[0], int(ps[1]), int(ps[2])))
    return rows


def run_tc(rows, vout):
    edge_by_a = defaultdict(list)
    tc = set()
    delta = []
    for p, a, b in rows:
        if p == "edge":
            if (a, b) not in tc:
                tc.add((a, b))
                delta.append((a, b))
                edge_by_a[a].append(b)
    while delta:
        nd = []
        for x, z in delta:
            ys = edge_by_a.get(z)
            if ys:
                for y in ys:
                    pair = (x, y)
                    if pair not in tc:
                        tc.add(pair)
                        nd.append(pair)
        delta = nd
    if vout:
        with open(vout, "w") as f:
            for a, b in sorted(tc):
                f.write(f"tc {a} {b}\n")
    return len(tc)


def run_andersen(rows, vout):
    load_by_y = defaultdict(list)
    store_by_x = defaultdict(list)
    pts = set()
    assign = set()
    d_pts = []
    d_asg = []
    pts_by_a = defaultdict(list)
    old_asg_by_b = defaultdict(list)

    for p, a, b in rows:
        if p == "alloc":
            if (a, b) not in pts:
                pts.add((a, b))
                d_pts.append((a, b))
                pts_by_a[a].append(b)
        elif p == "base_assign":
            if (a, b) not in assign:
                assign.add((a, b))
                d_asg.append((a, b))
        elif p == "load":
            load_by_y[b].append(a)
        elif p == "store":
            store_by_x[a].append(b)

    while d_pts or d_asg:
        nd_pts = []
        nd_asg = []
        # R3a: Delta[assign](X, Y) x Full[pts](Y, H)
        for x, y in d_asg:
            hs = pts_by_a.get(y)
            if hs:
                for h in hs:
                    pair = (x, h)
                    if pair not in pts:
                        pts.add(pair)
                        nd_pts.append(pair)
        # R3b: Old[assign](X, Y) x Delta[pts](Y, H)
        for y, h in d_pts:
            xs = old_asg_by_b.get(y)
            if xs:
                for x in xs:
                    pair = (x, h)
                    if pair not in pts:
                        pts.add(pair)
                        nd_pts.append(pair)
        # R4: load(X, Y) x Delta[pts](Y, Z)
        for y, z in d_pts:
            xs = load_by_y.get(y)
            if xs:
                for x in xs:
                    pair = (x, z)
                    if pair not in assign:
                        assign.add(pair)
                        nd_asg.append(pair)
        # R5: store(X, Y) x Delta[pts](X, Z)
        for x, z in d_pts:
            ys = store_by_x.get(x)
            if ys:
                for y in ys:
                    pair = (z, y)
                    if pair not in assign:
                        assign.add(pair)
                        nd_asg.append(pair)
        for x, y in d_asg:
            old_asg_by_b[y].append(x)
        for x, h in nd_pts:
            pts_by_a[x].append(h)
        d_pts = nd_pts
        d_asg = nd_asg

    if vout:
        with open(vout, "w") as f:
            for a, b in sorted(assign):
                f.write(f"assign {a} {b}\n")
            for a, b in sorted(pts):
                f.write(f"pts {a} {b}\n")
    return len(pts) + len(assign)


def run_sg(rows, vout):
    up_by_b = defaultdict(list)
    up_by_a = defaultdict(list)
    down_by_a = defaultdict(list)
    sg = set()
    d_sg = []
    nodes = set()
    reach = set()
    d_r = []

    for p, a, b in rows:
        if p == "up":
            up_by_b[b].append(a)
            up_by_a[a].append(b)
        elif p == "down":
            down_by_a[a].append(b)
        elif p == "flat":
            if (a, b) not in sg:
                sg.add((a, b))
                d_sg.append((a, b))
        elif p == "node":
            nodes.add(a)
        elif p == "root":
            if a not in reach:
                reach.add(a)
                d_r.append(a)

    while d_sg:
        nd = []
        for a, b in d_sg:
            xs = up_by_b.get(a)
            ys = down_by_a.get(b)
            if xs and ys:
                for x in xs:
                    for y in ys:
                        pair = (x, y)
                        if pair not in sg:
                            sg.add(pair)
                            nd.append(pair)
        d_sg = nd

    while d_r:
        nd = []
        for x in d_r:
            ys = up_by_a.get(x)
            if ys:
                for y in ys:
                    if y not in reach:
                        reach.add(y)
                        nd.append(y)
        d_r = nd

    unreach = {x for x in nodes if x not in reach}
    sg_u = {(x, y) for (x, y) in sg if x != y and x not in reach and y not in reach}

    if vout:
        with open(vout, "w") as f:
            for a, b in sorted(sg):
                f.write(f"sg {a} {b}\n")
            for a, b in sorted(sg_u):
                f.write(f"sg_unreach {a} {b}\n")
            for a in sorted(unreach):
                f.write(f"unreachable {a}\n")
    return len(sg) + len(sg_u) + len(unreach)


def main():
    if len(sys.argv) < 4:
        sys.stderr.write("usage: datalog_py.py <tc|andersen|sg> <dir> <reps> [vout]\n")
        sys.exit(1)
    wl, d, reps = sys.argv[1], sys.argv[2], max(1, int(sys.argv[3]))
    vout = sys.argv[4] if len(sys.argv) >= 5 else ""
    rows = load_fixture(f"{d}/{wl}.dat")
    t0 = time.perf_counter_ns()
    tups = 0
    for r in range(reps):
        vo = vout if r == reps - 1 else ""
        if wl == "tc":
            tups = run_tc(rows, vo)
        elif wl == "andersen":
            tups = run_andersen(rows, vo)
        else:
            tups = run_sg(rows, vo)
    dt_ns = (time.perf_counter_ns() - t0) // reps
    print(f"RESULT workload={wl} tuples={tups} kernel_ns={dt_ns}")


if __name__ == "__main__":
    main()
