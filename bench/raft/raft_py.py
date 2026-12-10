# Python 3 stdlib baseline for bench/raft: 3-node Raft cluster committing N entries with full
# RFRP CRC-32 wire encode/decode, quorum ack, commit, apply, and commit-log SHA-256.
import hashlib
import struct
import sys
import time
import zlib

KIND_NORMAL = 0
KIND_NOOP = 2
RPC_VOTE_REQ = 3
RPC_VOTE_RESP = 4
RPC_APPEND_REQ = 5
RPC_APPEND_RESP = 6

PACK_HDR = struct.Struct('<4sBBHQQ')
PACK_VREQ = struct.Struct('<QQQQ')
PACK_VRESP = struct.Struct('<QB')
PACK_AREQ = struct.Struct('<QQQQQQI')
PACK_ARESP = struct.Struct('<QBQQQQ')
PACK_EHDR = struct.Struct('<QQBI')
PACK_U32 = struct.Struct('<I')
PACK_CMD = struct.Struct('<4sIII')
PACK_SHA_HDR = struct.Struct('<QQBI')


def encode_rpc(r):
    kind, frm, to = r[0], r[1], r[2]
    hdr = PACK_HDR.pack(b'RFRP', 1, kind, 0, frm, to)
    if kind == RPC_VOTE_REQ:
        body = hdr + PACK_VREQ.pack(r[3], r[4], r[5], r[6])
    elif kind == RPC_VOTE_RESP:
        body = hdr + PACK_VRESP.pack(r[3], 1 if r[9] else 0)
    elif kind == RPC_APPEND_REQ:
        entries = r[10]
        parts = [hdr, PACK_AREQ.pack(r[3], r[4], r[5], r[6], r[7], r[8], len(entries))]
        for e in entries:
            parts.append(PACK_EHDR.pack(e[0], e[1], e[2], len(e[3])))
            if e[3]:
                parts.append(e[3])
        body = b''.join(parts)
    else:
        body = hdr + PACK_ARESP.pack(r[3], 1 if r[9] else 0, r[4], r[5], r[6], r[8])
    return body + PACK_U32.pack(zlib.crc32(body) & 0xFFFFFFFF)


def decode_rpc(b):
    end = len(b) - 4
    if len(b) < 28 or b[:4] != b'RFRP' or b[4] != 1 or b[6] != 0 or b[7] != 0:
        raise ValueError('bad header')
    if PACK_U32.unpack_from(b, end)[0] != (zlib.crc32(memoryview(b)[:end]) & 0xFFFFFFFF):
        raise ValueError('bad crc32')
    _, _, kind, _, frm, to = PACK_HDR.unpack_from(b, 0)
    if kind == RPC_VOTE_REQ:
        t, a, bb, c = PACK_VREQ.unpack_from(b, 24)
        return (kind, frm, to, t, a, bb, c, 0, 0, False, ())
    if kind == RPC_VOTE_RESP:
        t, ok = PACK_VRESP.unpack_from(b, 24)
        return (kind, frm, to, t, 0, 0, 0, 0, 0, ok == 1, ())
    if kind == RPC_APPEND_REQ:
        t, a, bb, c, d, sq, ecnt = PACK_AREQ.unpack_from(b, 24)
        off = 76
        entries = []
        for _ in range(ecnt):
            et, ei, ek, dl = PACK_EHDR.unpack_from(b, off)
            off += 21
            entries.append((et, ei, ek, b[off:off + dl]))
            off += dl
        return (kind, frm, to, t, a, bb, c, d, sq, False, entries)
    t, ok, a, bb, c, sq = PACK_ARESP.unpack_from(b, 24)
    return (kind, frm, to, t, a, bb, c, 0, sq, ok == 1, ())


class RaftNode:
    __slots__ = (
        'id', 'is_leader', 'current_term', 'voted_for', 'commit_index',
        'applied_index', 'next_index', 'match_index', 'next_seq', 'votes',
        'log', 'applied_cnt', 'h1', 'h2',
    )

    def __init__(self, nid):
        self.id = nid
        self.is_leader = False
        self.current_term = 0
        self.voted_for = 0
        self.commit_index = 0
        self.applied_index = 0
        self.next_index = [0, 0, 0, 0]
        self.match_index = [0, 0, 0, 0]
        self.next_seq = 1
        self.votes = 0
        self.log = []
        self.applied_cnt = 0
        self.h1 = 2166136261
        self.h2 = 2166136261

    def log_term(self, idx):
        if idx == 0:
            return 0
        if idx > len(self.log):
            return -1
        return self.log[idx - 1][0]

    def apply_up_to(self, ci):
        log = self.log
        ai = self.applied_index
        h1, h2 = self.h1, self.h2
        while ai < ci:
            et, ei, ek, ed = log[ai]
            if len(ed) >= 16:
                w0 = PACK_U32.unpack_from(ed, 4)[0]
                w1 = PACK_U32.unpack_from(ed, 12)[0]
            else:
                w0 = 0
                w1 = 0
            h1 = ((h1 ^ (ei ^ (et << 20))) * 16777619) & 0xFFFFFFFF
            h2 = ((h2 ^ (ek ^ w0 ^ w1)) * 16777619) & 0xFFFFFFFF
            ai += 1
        self.applied_cnt += ai - self.applied_index
        self.applied_index = ai
        self.h1, self.h2 = h1, h2

    def on_append(self, req):
        rterm = req[3]
        if rterm < self.current_term:
            return (RPC_APPEND_RESP, self.id, req[1], self.current_term, 0, 0, 0, 0, req[8], False, ())
        if rterm > self.current_term:
            self.current_term = rterm
            self.voted_for = 0
            self.is_leader = False
        pli, plt = req[5], req[6]
        if pli > len(self.log) or self.log_term(pli) != plt:
            return (RPC_APPEND_RESP, self.id, req[1], self.current_term, 0, 0, len(self.log) + 1, 0, req[8], False, ())
        entries = req[10]
        for e in entries:
            ei = e[1]
            if ei <= len(self.log):
                if self.log[ei - 1][0] != e[0]:
                    del self.log[ei - 1:]
                    self.log.append(e)
            else:
                self.log.append(e)
        last_new = pli + len(entries)
        nc = req[7] if req[7] < last_new else last_new
        if nc > self.commit_index:
            self.commit_index = nc
            self.apply_up_to(nc)
        return (RPC_APPEND_RESP, self.id, req[1], self.current_term, last_new, 0, 0, 0, req[8], True, ())

    def on_ack(self, resp):
        if resp[3] != self.current_term or not resp[9]:
            return
        p = resp[1]
        if resp[4] > self.match_index[p]:
            self.match_index[p] = resp[4]
        if self.match_index[p] + 1 > self.next_index[p]:
            self.next_index[p] = self.match_index[p] + 1
        m1, m2, m3 = len(self.log), self.match_index[2], self.match_index[3]
        if (m2 <= m1 <= m3) or (m3 <= m1 <= m2):
            med = m1
        elif (m1 <= m2 <= m3) or (m3 <= m2 <= m1):
            med = m2
        else:
            med = m3
        if med > self.commit_index and self.log_term(med) == self.current_term:
            self.commit_index = med
            self.apply_up_to(med)


def wire_rt(r):
    return decode_rpc(encode_rpc(r))


def run_once(n):
    n1, n2, n3 = RaftNode(1), RaftNode(2), RaftNode(3)
    n1.current_term = 1
    n1.voted_for = 1
    n1.votes = 1
    for p in (2, 3):
        vr = wire_rt((RPC_VOTE_REQ, 1, p, 1, 1, 0, 0, 0, 0, False, ()))
        tgt = n2 if p == 2 else n3
        tgt.current_term = vr[3]
        tgt.voted_for = vr[4]
        rp = wire_rt((RPC_VOTE_RESP, p, 1, 1, 0, 0, 0, 0, 0, True, ()))
        if rp[9] and not n1.is_leader:
            n1.votes += 1
            if n1.votes >= 2:
                n1.is_leader = True
                n1.log.append((1, 1, KIND_NOOP, b''))
                n1.next_index[2] = 1
                n1.next_index[3] = 1
    sq0 = n1.next_seq
    n1.next_seq += 1
    ae2 = wire_rt((RPC_APPEND_REQ, 1, 2, 1, 1, 0, 0, 0, sq0, False, (n1.log[0],)))
    ae3 = wire_rt((RPC_APPEND_REQ, 1, 3, 1, 1, 0, 0, 0, sq0, False, (n1.log[0],)))
    n1.on_ack(wire_rt(n2.on_append(ae2)))
    n1.on_ack(wire_rt(n3.on_append(ae3)))
    pack_cmd = PACK_CMD.pack
    for k in range(1, n + 1):
        cmd = pack_cmd(b'CMD:', k, (k * 2654435761) & 0xFFFFFFFF, ((k ^ 3735928559) * 2246822519) & 0xFFFFFFFF)
        e = (1, k + 1, KIND_NORMAL, cmd)
        n1.log.append(e)
        sq = n1.next_seq
        n1.next_seq += 1
        plt = n1.log_term(k)
        ci = n1.commit_index
        a2 = wire_rt((RPC_APPEND_REQ, 1, 2, 1, 1, k, plt, ci, sq, False, (e,)))
        a3 = wire_rt((RPC_APPEND_REQ, 1, 3, 1, 1, k, plt, ci, sq, False, (e,)))
        n1.on_ack(wire_rt(n2.on_append(a2)))
        n1.on_ack(wire_rt(n3.on_append(a3)))
    hb2 = wire_rt((RPC_APPEND_REQ, 1, 2, 1, 1, n + 1, 1, n1.commit_index, 999999, False, ()))
    hb3 = wire_rt((RPC_APPEND_REQ, 1, 3, 1, 1, n + 1, 1, n1.commit_index, 999999, False, ()))
    n2.on_append(hb2)
    n3.on_append(hb3)
    assert n1.applied_cnt == n + 1 and n2.applied_cnt == n + 1 and n3.applied_cnt == n + 1
    assert n1.h1 == n2.h1 == n3.h1 and n1.h2 == n2.h2 == n3.h2
    h = hashlib.sha256()
    pack_sha = PACK_SHA_HDR.pack
    for et, ei, ek, ed in n1.log:
        h.update(pack_sha(ei, et, ek, len(ed)))
        if ed:
            h.update(ed)
    return f'entries={n} committed={n1.applied_cnt} term={n1.current_term} h1={n1.h1} h2={n1.h2} log_sha256={h.hexdigest()}\n'


def main():
    n = int(sys.argv[2]) if len(sys.argv) >= 3 else 100000
    reps = max(1, int(sys.argv[3])) if len(sys.argv) >= 4 else 3
    verify = sys.argv[4] if len(sys.argv) >= 5 else ''
    best = 1 << 62
    line = ''
    for _ in range(reps):
        t0 = time.monotonic_ns()
        line = run_once(n)
        dt = time.monotonic_ns() - t0
        if dt < best:
            best = dt
    if verify:
        with open(verify, 'w') as fp:
            fp.write(line)
    else:
        print(f'{line.rstrip()} kernel_ns={best}')


if __name__ == '__main__':
    main()
