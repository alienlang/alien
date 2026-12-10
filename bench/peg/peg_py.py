# bench/peg/peg_py.py -- Python 3 baseline implementing the exact PBC1 Packrat PEG + Warth LR VM.
# Usage: /usr/bin/python3 -I bench/peg/peg_py.py <workload:json|arith> <fx-dir> <reps> [verify-out-path]

import struct
import sys
import time

REPLAY_BASE = -1000000001


def load_grammar(path):
    with open(path, "rb") as f:
        raw = f.read()
    assert raw[:4] == b"PBC1"
    off = 4
    code_len, sets_len, nlits, nrules, ncaps, start_rule = struct.unpack_from("<6I", raw, off)
    off += 24
    code = list(struct.unpack_from(f"<{code_len}i", raw, off))
    off += 4 * code_len
    sets = list(struct.unpack_from(f"<{sets_len}I", raw, off))
    off += 4 * sets_len
    rule_lr = list(struct.unpack_from(f"<{nrules}i", raw, off))
    off += 4 * nrules
    lits = []
    for _ in range(nlits):
        (n,) = struct.unpack_from("<I", raw, off)
        off += 4
        lits.append(raw[off : off + n])
        off += n
    rule_names = []
    for _ in range(nrules):
        (n,) = struct.unpack_from("<I", raw, off)
        off += 4
        rule_names.append(raw[off : off + n].decode("utf-8"))
        off += n
    cap_names = []
    for _ in range(ncaps):
        (n,) = struct.unpack_from("<I", raw, off)
        off += 4
        cap_names.append(raw[off : off + n].decode("utf-8"))
        off += n
    # Precompute 256-entry bool lookup tables per set for idiomatic fast Python bit-testing.
    set_tables = []
    for s in range(0, sets_len, 8):
        tbl = [bool(sets[s + (b >> 5)] & (1 << (b & 31))) for b in range(256)]
        set_tables.append(tbl)
    return code, set_tables, lits, rule_lr, rule_names, cap_names, start_rule


def memo_store2(memo, mask, pos, rule, ep, epos, cs, cc):
    h = ((pos & 67108863) * 1315423) ^ ((rule & 65535) * 65599) ^ ((ep & 1048575) * 265443)
    b = ((h ^ (h >> 11)) & mask) * 12
    p0 = memo[b]
    p1 = memo[b + 6]
    if p0 == pos and memo[b + 1] == rule and memo[b + 2] == ep:
        off = b
    elif p1 == pos and memo[b + 7] == rule and memo[b + 8] == ep:
        off = b + 6
    elif p0 < 0:
        off = b
    elif p1 < 0 or p1 < p0:
        off = b + 6
    else:
        off = b
    memo[off] = pos
    memo[off + 1] = rule
    memo[off + 2] = ep
    memo[off + 3] = epos
    memo[off + 4] = cs
    memo[off + 5] = cc


def run_vm(g, inp):
    code, set_tables, lits, rule_lr, rule_names, cap_names, start_rule = g
    n = len(inp)
    nb = 4
    want = min(32768, max(16, n >> 2))
    while nb < want:
        nb <<= 1
    mask = nb - 1
    memo = [-1] * (nb * 12)
    stk = []
    cap = []
    mcap = []
    lr = []
    pc = 0
    pos = 0
    lr_ep = 0

    while True:
        failed = False
        op = code[pc]
        if op == 0:
            break
        elif op == 1:
            if pos < n and inp[pos] == code[pc + 1]:
                pos += 1
                pc += 3
            else:
                failed = True
        elif op == 2:
            lit = lits[code[pc + 1]]
            if inp.startswith(lit, pos):
                pos += len(lit)
                pc += 3
            else:
                failed = True
        elif op == 3:
            if pos < n and set_tables[code[pc + 1]][inp[pos]]:
                pos += 1
                pc += 3
            else:
                failed = True
        elif op == 4:
            if pos < n:
                pos += 1
                pc += 3
            else:
                failed = True
        elif op == 5:
            tbl = set_tables[code[pc + 1]]
            while pos < n and tbl[inp[pos]]:
                pos += 1
            pc += 3
        elif op == 6:
            tbl = set_tables[code[pc + 1]]
            p0 = pos
            while pos < n and tbl[inp[pos]]:
                pos += 1
            if pos > p0:
                pc += 3
            else:
                failed = True
        elif op == 7:
            if pos < n and inp[pos] == code[pc + 1]:
                pos += 1
                pc += 3
            else:
                pc = code[pc + 2]
        elif op == 8:
            if pos < n and set_tables[code[pc + 1]][inp[pos]]:
                pos += 1
                pc += 3
            else:
                pc = code[pc + 2]
        elif op == 9:
            if pos < n and inp[pos] == code[pc + 1]:
                pc += 3
            else:
                pc = code[pc + 2]
        elif op == 10:
            if pos < n and set_tables[code[pc + 1]][inp[pos]]:
                pc += 3
            else:
                pc = code[pc + 2]
        elif op == 11:
            pc = code[pc + 1]
        elif op == 12:
            stk.extend((code[pc + 2], code[pc + 1], pos, len(cap), 0, 0))
            pc += 3
        elif op == 13:
            del stk[-6:]
            pc = code[pc + 1]
        elif op == 14:
            if pos <= stk[-4]:
                del stk[-6:]
                pc += 3
            else:
                stk[-4] = pos
                stk[-3] = len(cap)
                pc = code[pc + 1]
        elif op == 15:
            pos = stk[-4]
            del cap[stk[-3] :]
            del stk[-6:]
            pc = code[pc + 1]
        elif op == 16:
            pos = stk[-4]
            del cap[stk[-3] :]
            del stk[-6:]
            failed = True
        elif op == 17:
            failed = True
        elif op == 18:
            if len(stk) >= 6 and stk[-6] == 0:
                stk[-5] = -1
            pc += 3
        elif op == 19:
            stk.extend((4, pc + 3, code[pc + 1], pos, len(cap), 0))
            pc = code[pc + 2]
        elif op == 20:
            rid = code[pc + 1]
            tpc = code[pc + 2]
            if rule_lr[rid] == 0:
                h = ((pos & 67108863) * 1315423) ^ ((rid & 65535) * 65599)
                b = ((h ^ (h >> 11)) & mask) * 12
                hit = -1
                if memo[b] == pos and memo[b + 1] == rid and memo[b + 2] == 0:
                    hit = b
                elif memo[b + 6] == pos and memo[b + 7] == rid and memo[b + 8] == 0:
                    hit = b + 6
                if hit >= 0:
                    ep = memo[hit + 3]
                    if ep < 0:
                        failed = True
                    else:
                        cc = memo[hit + 5]
                        if cc > 0:
                            cap.append(memo[hit + 4])
                            cap.append(REPLAY_BASE - cc)
                        pos = ep
                        pc += 3
                else:
                    stk.extend((5, pc + 3, rid, pos, len(cap), 0))
                    pc = tpc
            else:
                scc = rule_lr[rid]
                found = -1
                pep = 0
                for idx in range(len(lr) - 8, -1, -8):
                    if lr[idx + 1] < pos:
                        break
                    if lr[idx + 1] == pos and lr[idx] == rid:
                        found = idx
                        break
                    if pep == 0 and lr[idx + 1] == pos and rule_lr[lr[idx]] == scc:
                        pep = lr[idx + 6]
                if found >= 0:
                    lr[found + 2] = 1
                    send = lr[found + 3]
                    if send < 0:
                        failed = True
                    else:
                        sc = lr[found + 5]
                        if sc > 0:
                            cap.append(lr[found + 4])
                            cap.append(REPLAY_BASE - sc)
                        pos = send
                        pc += 3
                else:
                    h = ((pos & 67108863) * 1315423) ^ ((rid & 65535) * 65599) ^ ((pep & 1048575) * 265443)
                    b = ((h ^ (h >> 11)) & mask) * 12
                    hit = -1
                    if memo[b] == pos and memo[b + 1] == rid and memo[b + 2] == pep:
                        hit = b
                    elif memo[b + 6] == pos and memo[b + 7] == rid and memo[b + 8] == pep:
                        hit = b + 6
                    if hit >= 0:
                        ep = memo[hit + 3]
                        if ep < 0:
                            failed = True
                        else:
                            cc = memo[hit + 5]
                            if cc > 0:
                                cap.append(memo[hit + 4])
                                cap.append(REPLAY_BASE - cc)
                            pos = ep
                            pc += 3
                    else:
                        lr_ep += 1
                        cep = lr_ep
                        lidx = len(lr)
                        lr.extend((rid, pos, 0, -1, 0, 0, cep, tpc))
                        stk.extend((6, pc + 3, rid, pos, len(cap), lidx))
                        pc = tpc
        elif op == 21:
            if len(stk) < 6:
                break
            tag, rpc, rid, spos, scap, lidx = stk[-6:]
            del stk[-6:]
            if tag == 4:
                pc = rpc
            elif tag == 5:
                lanes = len(cap) - scap
                if lanes == 0:
                    memo_store2(memo, mask, spos, rid, 0, pos, 0, 0)
                elif lanes == 2 and cap[scap + 1] <= REPLAY_BASE:
                    memo_store2(memo, mask, spos, rid, 0, pos, cap[scap], REPLAY_BASE - cap[scap + 1])
                else:
                    cs = len(mcap)
                    cc = lanes >> 1
                    mcap.extend(cap[scap:])
                    memo_store2(memo, mask, spos, rid, 0, pos, cs, cc)
                    cap[scap:] = [cs, REPLAY_BASE - cc]
                pc = rpc
            else:
                scc = rule_lr[rid]
                if lr[lidx + 2] != 0:
                    if pos > lr[lidx + 3]:
                        lanes = len(cap) - scap
                        if lanes == 2 and cap[scap + 1] <= REPLAY_BASE:
                            cs, cc = cap[scap], REPLAY_BASE - cap[scap + 1]
                        elif lanes > 0:
                            cs, cc = len(mcap), lanes >> 1
                            mcap.extend(cap[scap:])
                        else:
                            cs, cc = 0, 0
                        lr_ep += 1
                        lr[lidx + 3] = pos
                        lr[lidx + 4] = cs
                        lr[lidx + 5] = cc
                        lr[lidx + 6] = lr_ep
                        stk.extend((6, rpc, rid, spos, scap, lidx))
                        pos = spos
                        del cap[scap:]
                        pc = lr[lidx + 7]
                    else:
                        sep = 0
                        for k in range(lidx - 8, -1, -8):
                            if lr[k + 1] < spos:
                                break
                            if lr[k + 1] == spos and rule_lr[lr[k]] == scc:
                                sep = lr[k + 6]
                                break
                        send, ss, sc = lr[lidx + 3], lr[lidx + 4], lr[lidx + 5]
                        del lr[lidx:]
                        memo_store2(memo, mask, spos, rid, sep, send, ss, sc)
                        del cap[scap:]
                        if sc > 0:
                            cap.append(ss)
                            cap.append(REPLAY_BASE - sc)
                        pos = send
                        pc = rpc
                else:
                    sep = 0
                    for k in range(lidx - 8, -1, -8):
                        if lr[k + 1] < spos:
                            break
                        if lr[k + 1] == spos and rule_lr[lr[k]] == scc:
                            sep = lr[k + 6]
                            break
                    del lr[lidx:]
                    lanes = len(cap) - scap
                    if lanes == 0:
                        memo_store2(memo, mask, spos, rid, sep, pos, 0, 0)
                    elif lanes == 2 and cap[scap + 1] <= REPLAY_BASE:
                        memo_store2(memo, mask, spos, rid, sep, pos, cap[scap], REPLAY_BASE - cap[scap + 1])
                    else:
                        cs = len(mcap)
                        cc = lanes >> 1
                        mcap.extend(cap[scap:])
                        memo_store2(memo, mask, spos, rid, sep, pos, cs, cc)
                        cap[scap:] = [cs, REPLAY_BASE - cc]
                    pc = rpc
        elif op == 22:
            cap.append(pos)
            cap.append(code[pc + 1])
            pc += 3
        elif op == 23:
            cap.append(pos)
            cap.append(-1 - code[pc + 1])
            pc += 3

        if failed:
            while True:
                if len(stk) < 6:
                    raise RuntimeError("parse failed")
                tag, a1, a2, a3, a4, a5 = stk[-6:]
                del stk[-6:]
                if tag <= 3:
                    pos = a2
                    del cap[a3:]
                    if a1 >= 0:
                        pc = a1
                        break
                elif tag == 4:
                    del cap[a4:]
                elif tag == 5:
                    memo_store2(memo, mask, a3, a2, 0, -1, 0, 0)
                    del cap[a4:]
                else:
                    lidx = a5
                    scc = rule_lr[a2]
                    sep = 0
                    for k in range(lidx - 8, -1, -8):
                        if lr[k + 1] < a3:
                            break
                        if lr[k + 1] == a3 and rule_lr[lr[k]] == scc:
                            sep = lr[k + 6]
                            break
                    send = lr[lidx + 3]
                    if lr[lidx + 2] != 0 and send >= 0:
                        ss, sc = lr[lidx + 4], lr[lidx + 5]
                        del lr[lidx:]
                        memo_store2(memo, mask, a3, a2, sep, send, ss, sc)
                        del cap[a4:]
                        if sc > 0:
                            cap.append(ss)
                            cap.append(REPLAY_BASE - sc)
                        pos = send
                        pc = a1
                        break
                    del lr[lidx:]
                    memo_store2(memo, mask, a3, a2, sep, -1, 0, 0)
                    del cap[a4:]

    assert pos == n
    wstk = []
    frames = []
    roots = []
    wbuf, widx, wend = 0, 0, len(cap)
    ncnt = 0
    while True:
        if widx >= wend:
            if not wstk:
                break
            wbuf, widx, wend = wstk.pop()
            continue
        src = cap if wbuf == 0 else mcap
        a = src[widx]
        b = src[widx + 1]
        widx += 2
        if b <= REPLAY_BASE:
            rlanes = (REPLAY_BASE - b) << 1
            if widx < wend:
                wstk.append((wbuf, widx, wend))
            wbuf, widx, wend = 1, a, a + rlanes
        elif b >= 0:
            frames.append((b, a, []))
            ncnt += 1
        elif frames:
            rid, st, kids = frames.pop()
            txt = inp[st:a].decode("utf-8") if not kids else ""
            nd = (cap_names[rid], st, a, txt, kids)
            if frames:
                frames[-1][2].append(nd)
            else:
                roots.append(nd)
    sname = rule_names[start_rule]
    if len(roots) == 1 and roots[0][0] == sname and roots[0][1] == 0 and roots[0][2] == n:
        root = roots[0]
    else:
        ncnt += 1
        root = (sname, 0, n, inp.decode("utf-8") if not roots else "", roots)
    return root, ncnt


def write_canon(path, root):
    wl = [root]
    with open(path, "w", encoding="utf-8") as f:
        while wl:
            rule, st, en, txt, kids = wl.pop()
            f.write(f"{rule}:{st}:{en}:{len(kids)}:{txt}\n")
            for c in reversed(kids):
                wl.append(c)


def main():
    wl = sys.argv[1]
    d = sys.argv[2]
    reps = max(1, int(sys.argv[3]))
    vout = sys.argv[4] if len(sys.argv) >= 5 else ""
    is_json = wl == "json"
    g = load_grammar(f"{d}/{'json.pegbc' if is_json else 'arith.pegbc'}")
    with open(f"{d}/{'json_2m.json' if is_json else 'arith_500k.txt'}", "rb") as f:
        inp = f.read()
    best_ns = 1 << 62
    last = None
    for _ in range(reps):
        t0 = time.perf_counter_ns()
        last = run_vm(g, inp)
        dt = time.perf_counter_ns() - t0
        if dt < best_ns:
            best_ns = dt
    if vout:
        write_canon(vout, last[0])
    print(f"RESULT arm=python wl={wl} bytes={len(inp)} nodes={last[1]} kernel_ns={best_ns}")


if __name__ == "__main__":
    main()
