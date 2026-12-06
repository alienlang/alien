// Go stdlib baseline for bench/raft: 3-node Raft cluster committing N entries with full
// RFRP CRC-32 wire encode/decode, quorum ack, commit, apply, and commit-log SHA-256.
package main

import (
	"crypto/sha256"
	"encoding/binary"
	"encoding/hex"
	"fmt"
	"hash/crc32"
	"os"
	"sort"
	"strconv"
	"strings"
	"time"
)

const (
	kindNormal    = 0
	kindNoop      = 2
	rpcVoteReq    = 3
	rpcVoteResp   = 4
	rpcAppendReq  = 5
	rpcAppendResp = 6
)

type logEntry struct {
	term  uint64
	index uint64
	kind  byte
	data  []byte
}

type raftRpc struct {
	kind    byte
	from    uint64
	to      uint64
	term    uint64
	a, b, c uint64
	d, seq  uint64
	ok      bool
	entries []logEntry
}

type raftNode struct {
	id           uint64
	isLeader     bool
	currentTerm  uint64
	votedFor     uint64
	commitIndex  uint64
	appliedIndex int
	nextIndex    [4]uint64
	matchIndex   [4]uint64
	nextSeq      uint64
	votes        int
	log          []logEntry
	appliedCnt   uint64
	h1, h2       uint32
}

func newNode(id uint64, capN int) *raftNode {
	return &raftNode{id: id, nextSeq: 1, log: make([]logEntry, 0, capN), h1: 2166136261, h2: 2166136261}
}

func (n *raftNode) logTerm(idx uint64) uint64 {
	if idx == 0 {
		return 0
	}
	if int(idx) > len(n.log) {
		return ^uint64(0)
	}
	return n.log[idx-1].term
}

func (n *raftNode) applyUpTo(ci uint64) {
	for uint64(n.appliedIndex) < ci {
		e := &n.log[n.appliedIndex]
		var w0, w1 uint32
		if len(e.data) >= 8 {
			w0 = binary.LittleEndian.Uint32(e.data[4:8])
		}
		if len(e.data) >= 16 {
			w1 = binary.LittleEndian.Uint32(e.data[12:16])
		}
		n.h1 = (n.h1 ^ (uint32(e.index) ^ (uint32(e.term) << 20))) * 16777619
		n.h2 = (n.h2 ^ (uint32(e.kind) ^ w0 ^ w1)) * 16777619
		n.appliedIndex++
		n.appliedCnt++
	}
}

func encodeRpc(r *raftRpc, buf []byte) []byte {
	buf = buf[:0]
	buf = append(buf, 'R', 'F', 'R', 'P', 1, r.kind, 0, 0)
	buf = binary.LittleEndian.AppendUint64(buf, r.from)
	buf = binary.LittleEndian.AppendUint64(buf, r.to)
	switch r.kind {
	case rpcVoteReq:
		buf = binary.LittleEndian.AppendUint64(buf, r.term)
		buf = binary.LittleEndian.AppendUint64(buf, r.a)
		buf = binary.LittleEndian.AppendUint64(buf, r.b)
		buf = binary.LittleEndian.AppendUint64(buf, r.c)
	case rpcVoteResp:
		buf = binary.LittleEndian.AppendUint64(buf, r.term)
		if r.ok {
			buf = append(buf, 1)
		} else {
			buf = append(buf, 0)
		}
	case rpcAppendReq:
		buf = binary.LittleEndian.AppendUint64(buf, r.term)
		buf = binary.LittleEndian.AppendUint64(buf, r.a)
		buf = binary.LittleEndian.AppendUint64(buf, r.b)
		buf = binary.LittleEndian.AppendUint64(buf, r.c)
		buf = binary.LittleEndian.AppendUint64(buf, r.d)
		buf = binary.LittleEndian.AppendUint64(buf, r.seq)
		buf = binary.LittleEndian.AppendUint32(buf, uint32(len(r.entries)))
		for i := range r.entries {
			e := &r.entries[i]
			buf = binary.LittleEndian.AppendUint64(buf, e.term)
			buf = binary.LittleEndian.AppendUint64(buf, e.index)
			buf = append(buf, e.kind)
			buf = binary.LittleEndian.AppendUint32(buf, uint32(len(e.data)))
			buf = append(buf, e.data...)
		}
	case rpcAppendResp:
		buf = binary.LittleEndian.AppendUint64(buf, r.term)
		if r.ok {
			buf = append(buf, 1)
		} else {
			buf = append(buf, 0)
		}
		buf = binary.LittleEndian.AppendUint64(buf, r.a)
		buf = binary.LittleEndian.AppendUint64(buf, r.b)
		buf = binary.LittleEndian.AppendUint64(buf, r.c)
		buf = binary.LittleEndian.AppendUint64(buf, r.seq)
	}
	c := crc32.ChecksumIEEE(buf)
	buf = binary.LittleEndian.AppendUint32(buf, c)
	return buf
}

func decodeRpc(b []byte) raftRpc {
	if len(b) < 28 || string(b[:4]) != "RFRP" || b[4] != 1 || b[6] != 0 || b[7] != 0 {
		panic("bad header")
	}
	end := len(b) - 4
	if binary.LittleEndian.Uint32(b[end:]) != crc32.ChecksumIEEE(b[:end]) {
		panic("bad crc32")
	}
	r := raftRpc{kind: b[5], from: binary.LittleEndian.Uint64(b[8:16]), to: binary.LittleEndian.Uint64(b[16:24])}
	switch r.kind {
	case rpcVoteReq:
		r.term = binary.LittleEndian.Uint64(b[24:32])
		r.a = binary.LittleEndian.Uint64(b[32:40])
		r.b = binary.LittleEndian.Uint64(b[40:48])
		r.c = binary.LittleEndian.Uint64(b[48:56])
	case rpcVoteResp:
		r.term = binary.LittleEndian.Uint64(b[24:32])
		r.ok = b[32] == 1
	case rpcAppendReq:
		r.term = binary.LittleEndian.Uint64(b[24:32])
		r.a = binary.LittleEndian.Uint64(b[32:40])
		r.b = binary.LittleEndian.Uint64(b[40:48])
		r.c = binary.LittleEndian.Uint64(b[48:56])
		r.d = binary.LittleEndian.Uint64(b[56:64])
		r.seq = binary.LittleEndian.Uint64(b[64:72])
		ecnt := int(binary.LittleEndian.Uint32(b[72:76]))
		off := 76
		if ecnt > 0 {
			r.entries = make([]logEntry, ecnt)
			for i := 0; i < ecnt; i++ {
				tm := binary.LittleEndian.Uint64(b[off : off+8])
				ix := binary.LittleEndian.Uint64(b[off+8 : off+16])
				ek := b[off+16]
				dl := int(binary.LittleEndian.Uint32(b[off+17 : off+21]))
				cp := make([]byte, dl)
				copy(cp, b[off+21:off+21+dl])
				off += 21 + dl
				r.entries[i] = logEntry{term: tm, index: ix, kind: ek, data: cp}
			}
		}
	case rpcAppendResp:
		r.term = binary.LittleEndian.Uint64(b[24:32])
		r.ok = b[32] == 1
		r.a = binary.LittleEndian.Uint64(b[33:41])
		r.b = binary.LittleEndian.Uint64(b[41:49])
		r.c = binary.LittleEndian.Uint64(b[49:57])
		r.seq = binary.LittleEndian.Uint64(b[57:65])
	}
	return r
}

func (n *raftNode) onAppend(req *raftRpc) raftRpc {
	if req.term < n.currentTerm {
		return raftRpc{kind: rpcAppendResp, from: n.id, to: req.from, term: n.currentTerm, seq: req.seq}
	}
	if req.term > n.currentTerm {
		n.currentTerm = req.term
		n.votedFor = 0
		n.isLeader = false
	}
	if int(req.b) > len(n.log) || n.logTerm(req.b) != req.c {
		return raftRpc{kind: rpcAppendResp, from: n.id, to: req.from, term: n.currentTerm, c: uint64(len(n.log) + 1), seq: req.seq}
	}
	for i := range req.entries {
		e := req.entries[i]
		if int(e.index) <= len(n.log) {
			if n.log[e.index-1].term != e.term {
				n.log = n.log[:e.index-1]
				n.log = append(n.log, e)
			}
		} else {
			n.log = append(n.log, e)
		}
	}
	lastNew := req.b + uint64(len(req.entries))
	nc := req.d
	if lastNew < nc {
		nc = lastNew
	}
	if nc > n.commitIndex {
		n.commitIndex = nc
		n.applyUpTo(nc)
	}
	return raftRpc{kind: rpcAppendResp, from: n.id, to: req.from, term: n.currentTerm, ok: true, a: lastNew, seq: req.seq}
}

func (n *raftNode) onAck(resp *raftRpc) {
	if resp.term != n.currentTerm || !resp.ok {
		return
	}
	p := int(resp.from)
	if resp.a > n.matchIndex[p] {
		n.matchIndex[p] = resp.a
	}
	if n.matchIndex[p]+1 > n.nextIndex[p] {
		n.nextIndex[p] = n.matchIndex[p] + 1
	}
	ms := []uint64{uint64(len(n.log)), n.matchIndex[2], n.matchIndex[3]}
	sort.Slice(ms, func(i, j int) bool { return ms[i] < ms[j] })
	med := ms[1]
	if med > n.commitIndex && n.logTerm(med) == n.currentTerm {
		n.commitIndex = med
		n.applyUpTo(med)
	}
}

func runOnce(n uint64) string {
	n1 := newNode(1, int(n+2))
	n2 := newNode(2, int(n+2))
	n3 := newNode(3, int(n+2))
	buf := make([]byte, 0, 160)
	wireRt := func(r *raftRpc) raftRpc {
		buf = encodeRpc(r, buf)
		return decodeRpc(buf)
	}
	n1.currentTerm = 1
	n1.votedFor = 1
	n1.votes = 1
	for _, p := range []uint64{2, 3} {
		vr := wireRt(&raftRpc{kind: rpcVoteReq, from: 1, to: p, term: 1, a: 1})
		tgt := n2
		if p == 3 {
			tgt = n3
		}
		tgt.currentTerm = vr.term
		tgt.votedFor = vr.a
		rp := wireRt(&raftRpc{kind: rpcVoteResp, from: p, to: 1, term: 1, ok: true})
		if rp.ok && !n1.isLeader {
			n1.votes++
			if n1.votes >= 2 {
				n1.isLeader = true
				n1.log = append(n1.log, logEntry{term: 1, index: 1, kind: kindNoop})
				n1.nextIndex[2], n1.nextIndex[3] = 1, 1
			}
		}
	}
	sq0 := n1.nextSeq
	n1.nextSeq++
	ae2 := wireRt(&raftRpc{kind: rpcAppendReq, from: 1, to: 2, term: 1, a: 1, seq: sq0, entries: []logEntry{n1.log[0]}})
	ae3 := wireRt(&raftRpc{kind: rpcAppendReq, from: 1, to: 3, term: 1, a: 1, seq: sq0, entries: []logEntry{n1.log[0]}})
	r2 := n2.onAppend(&ae2)
	r3 := n3.onAppend(&ae3)
	r2d := wireRt(&r2)
	r3d := wireRt(&r3)
	n1.onAck(&r2d)
	n1.onAck(&r3d)
	for k := uint64(1); k <= n; k++ {
		cmd := make([]byte, 16)
		copy(cmd[0:4], "CMD:")
		binary.LittleEndian.PutUint32(cmd[4:8], uint32(k))
		binary.LittleEndian.PutUint32(cmd[8:12], uint32(k*2654435761))
		binary.LittleEndian.PutUint32(cmd[12:16], uint32((k^3735928559)*2246822519))
		e := logEntry{term: 1, index: k + 1, kind: kindNormal, data: cmd}
		n1.log = append(n1.log, e)
		sq := n1.nextSeq
		n1.nextSeq++
		plt := n1.logTerm(k)
		a2 := wireRt(&raftRpc{kind: rpcAppendReq, from: 1, to: 2, term: 1, a: 1, b: k, c: plt, d: n1.commitIndex, seq: sq, entries: []logEntry{e}})
		a3 := wireRt(&raftRpc{kind: rpcAppendReq, from: 1, to: 3, term: 1, a: 1, b: k, c: plt, d: n1.commitIndex, seq: sq, entries: []logEntry{e}})
		x2 := n2.onAppend(&a2)
		x3 := n3.onAppend(&a3)
		x2d := wireRt(&x2)
		x3d := wireRt(&x3)
		n1.onAck(&x2d)
		n1.onAck(&x3d)
	}
	hb2 := wireRt(&raftRpc{kind: rpcAppendReq, from: 1, to: 2, term: 1, a: 1, b: n + 1, c: 1, d: n1.commitIndex, seq: 999999})
	hb3 := wireRt(&raftRpc{kind: rpcAppendReq, from: 1, to: 3, term: 1, a: 1, b: n + 1, c: 1, d: n1.commitIndex, seq: 999999})
	n2.onAppend(&hb2)
	n3.onAppend(&hb3)
	if n1.appliedCnt != n+1 || n2.appliedCnt != n+1 || n3.appliedCnt != n+1 || n1.h1 != n2.h1 || n1.h1 != n3.h1 || n1.h2 != n2.h2 || n1.h2 != n3.h2 {
		panic("commit mismatch")
	}
	h := sha256.New()
	var rec [37]byte
	for i := range n1.log {
		e := &n1.log[i]
		binary.LittleEndian.PutUint64(rec[0:8], e.index)
		binary.LittleEndian.PutUint64(rec[8:16], e.term)
		rec[16] = e.kind
		binary.LittleEndian.PutUint32(rec[17:21], uint32(len(e.data)))
		copy(rec[21:], e.data)
		h.Write(rec[:21+len(e.data)])
	}
	return fmt.Sprintf("entries=%d committed=%d term=%d h1=%d h2=%d log_sha256=%s\n",
		n, n1.appliedCnt, n1.currentTerm, n1.h1, n1.h2, hex.EncodeToString(h.Sum(nil)))
}

func main() {
	n := uint64(100000)
	reps := 3
	verify := ""
	if len(os.Args) >= 3 {
		if v, err := strconv.ParseUint(os.Args[2], 10, 64); err == nil {
			n = v
		}
	}
	if len(os.Args) >= 4 {
		if v, err := strconv.Atoi(os.Args[3]); err == nil && v > 0 {
			reps = v
		}
	}
	if len(os.Args) >= 5 {
		verify = os.Args[4]
	}
	best := int64(1<<62 - 1)
	var line string
	for r := 0; r < reps; r++ {
		t0 := time.Now()
		line = runOnce(n)
		dt := time.Since(t0).Nanoseconds()
		if dt < best {
			best = dt
		}
	}
	if verify != "" {
		if err := os.WriteFile(verify, []byte(line), 0644); err != nil {
			panic(err)
		}
	} else {
		fmt.Printf("%s kernel_ns=%d\n", strings.TrimRight(line, "\n"), best)
	}
}
