'use strict';
// Node.js baseline for bench/raft: 3-node Raft cluster committing N entries with full
// RFRP CRC-32 wire encode/decode, quorum ack, commit, apply, and commit-log SHA-256.
const crypto = require('crypto');
const fs = require('fs');

const KIND_NORMAL = 0, KIND_NOOP = 2;
const RPC_VOTE_REQ = 3, RPC_VOTE_RESP = 4, RPC_APPEND_REQ = 5, RPC_APPEND_RESP = 6;

const CRC_TABS = Array.from({ length: 8 }, () => new Uint32Array(256));
for (let i = 0; i < 256; i++) {
  let c = i >>> 0;
  for (let j = 0; j < 8; j++) c = (c >>> 1) ^ ((c & 1) ? 0xedb88320 : 0);
  CRC_TABS[0][i] = c >>> 0;
}
for (let t = 1; t < 8; t++) {
  for (let i = 0; i < 256; i++) {
    const c = CRC_TABS[t - 1][i];
    CRC_TABS[t][i] = (CRC_TABS[0][c & 0xff] ^ (c >>> 8)) >>> 0;
  }
}

function crc32(buf, end) {
  let c = 0xffffffff;
  let i = 0;
  const t0 = CRC_TABS[0], t1 = CRC_TABS[1], t2 = CRC_TABS[2], t3 = CRC_TABS[3];
  const t4 = CRC_TABS[4], t5 = CRC_TABS[5], t6 = CRC_TABS[6], t7 = CRC_TABS[7];
  while (i + 8 <= end) {
    const a = (c ^ buf.readUInt32LE(i)) >>> 0;
    const b = buf.readUInt32LE(i + 4);
    c = (t7[a & 0xff] ^ t6[(a >>> 8) & 0xff] ^ t5[(a >>> 16) & 0xff] ^ t4[a >>> 24] ^
         t3[b & 0xff] ^ t2[(b >>> 8) & 0xff] ^ t1[(b >>> 16) & 0xff] ^ t0[b >>> 24]) >>> 0;
    i += 8;
  }
  while (i < end) c = (t0[(c ^ buf[i++]) & 0xff] ^ (c >>> 8)) >>> 0;
  return (c ^ 0xffffffff) >>> 0;
}

function writeU64(buf, off, v) {
  buf.writeUInt32LE(v >>> 0, off);
  buf.writeUInt32LE(Math.floor(v / 4294967296) >>> 0, off + 4);
}
function readU64(buf, off) {
  return buf.readUInt32LE(off) + buf.readUInt32LE(off + 4) * 4294967296;
}

const wireBuf = Buffer.allocUnsafe(256);

function encodeRpc(r) {
  wireBuf.write('RFRP', 0, 4, 'latin1');
  wireBuf[4] = 1; wireBuf[5] = r.kind; wireBuf.writeUInt16LE(0, 6);
  writeU64(wireBuf, 8, r.from); writeU64(wireBuf, 16, r.to);
  let off = 24;
  if (r.kind === RPC_VOTE_REQ) {
    writeU64(wireBuf, off, r.term); writeU64(wireBuf, off + 8, r.a);
    writeU64(wireBuf, off + 16, r.b); writeU64(wireBuf, off + 24, r.c);
    off += 32;
  } else if (r.kind === RPC_VOTE_RESP) {
    writeU64(wireBuf, off, r.term); wireBuf[off + 8] = r.ok ? 1 : 0; off += 9;
  } else if (r.kind === RPC_APPEND_REQ) {
    writeU64(wireBuf, off, r.term); writeU64(wireBuf, off + 8, r.a);
    writeU64(wireBuf, off + 16, r.b); writeU64(wireBuf, off + 24, r.c);
    writeU64(wireBuf, off + 32, r.d); writeU64(wireBuf, off + 40, r.seq);
    wireBuf.writeUInt32LE(r.entries.length, off + 48); off += 52;
    for (let i = 0; i < r.entries.length; i++) {
      const e = r.entries[i];
      writeU64(wireBuf, off, e.term); writeU64(wireBuf, off + 8, e.index);
      wireBuf[off + 16] = e.kind; wireBuf.writeUInt32LE(e.data.length, off + 17);
      if (e.data.length) e.data.copy(wireBuf, off + 21);
      off += 21 + e.data.length;
    }
  } else if (r.kind === RPC_APPEND_RESP) {
    writeU64(wireBuf, off, r.term); wireBuf[off + 8] = r.ok ? 1 : 0;
    writeU64(wireBuf, off + 9, r.a); writeU64(wireBuf, off + 17, r.b);
    writeU64(wireBuf, off + 25, r.c); writeU64(wireBuf, off + 33, r.seq);
    off += 41;
  }
  wireBuf.writeUInt32LE(crc32(wireBuf, off), off);
  return off + 4;
}

function decodeRpc(len) {
  const end = len - 4;
  if (len < 28 || wireBuf[0] !== 82 || wireBuf[1] !== 70 || wireBuf[2] !== 82 || wireBuf[3] !== 80 ||
      wireBuf[4] !== 1 || wireBuf[6] !== 0 || wireBuf[7] !== 0) throw new Error('bad header');
  if (wireBuf.readUInt32LE(end) !== crc32(wireBuf, end)) throw new Error('bad crc32');
  const kind = wireBuf[5], from = readU64(wireBuf, 8), to = readU64(wireBuf, 16);
  if (kind === RPC_VOTE_REQ) {
    return { kind, from, to, term: readU64(wireBuf, 24), a: readU64(wireBuf, 32), b: readU64(wireBuf, 40), c: readU64(wireBuf, 48), d: 0, seq: 0, ok: false, entries: [] };
  }
  if (kind === RPC_VOTE_RESP) {
    return { kind, from, to, term: readU64(wireBuf, 24), a: 0, b: 0, c: 0, d: 0, seq: 0, ok: wireBuf[32] === 1, entries: [] };
  }
  if (kind === RPC_APPEND_REQ) {
    const ecnt = wireBuf.readUInt32LE(72);
    let off = 76;
    const entries = new Array(ecnt);
    for (let i = 0; i < ecnt; i++) {
      const term = readU64(wireBuf, off), index = readU64(wireBuf, off + 8);
      const ek = wireBuf[off + 16], dl = wireBuf.readUInt32LE(off + 17);
      const data = dl ? Buffer.from(wireBuf.subarray(off + 21, off + 21 + dl)) : Buffer.alloc(0);
      off += 21 + dl;
      entries[i] = { term, index, kind: ek, data };
    }
    return { kind, from, to, term: readU64(wireBuf, 24), a: readU64(wireBuf, 32), b: readU64(wireBuf, 40), c: readU64(wireBuf, 48), d: readU64(wireBuf, 56), seq: readU64(wireBuf, 64), ok: false, entries };
  }
  return { kind, from, to, term: readU64(wireBuf, 24), ok: wireBuf[32] === 1, a: readU64(wireBuf, 33), b: readU64(wireBuf, 41), c: readU64(wireBuf, 49), d: 0, seq: readU64(wireBuf, 57), entries: [] };
}

function wireRt(r) { return decodeRpc(encodeRpc(r)); }

class RaftNode {
  constructor(id) {
    this.id = id; this.isLeader = false; this.currentTerm = 0; this.votedFor = 0;
    this.commitIndex = 0; this.appliedIndex = 0; this.nextIndex = [0, 0, 0, 0]; this.matchIndex = [0, 0, 0, 0];
    this.nextSeq = 1; this.votes = 0; this.log = []; this.appliedCnt = 0;
    this.h1 = 2166136261 >>> 0; this.h2 = 2166136261 >>> 0;
  }
  logTerm(idx) { return idx === 0 ? 0 : (idx > this.log.length ? -1 : this.log[idx - 1].term); }
  applyUpTo(ci) {
    while (this.appliedIndex < ci) {
      const e = this.log[this.appliedIndex++];
      const w0 = e.data.length >= 8 ? e.data.readUInt32LE(4) : 0;
      const w1 = e.data.length >= 16 ? e.data.readUInt32LE(12) : 0;
      this.h1 = Math.imul((this.h1 ^ ((e.index >>> 0) ^ ((e.term << 20) >>> 0))) >>> 0, 16777619) >>> 0;
      this.h2 = Math.imul((this.h2 ^ (e.kind ^ w0 ^ w1)) >>> 0, 16777619) >>> 0;
      this.appliedCnt++;
    }
  }
  onAppend(req) {
    if (req.term < this.currentTerm) {
      return { kind: RPC_APPEND_RESP, from: this.id, to: req.from, term: this.currentTerm, ok: false, a: 0, b: 0, c: 0, d: 0, seq: req.seq, entries: [] };
    }
    if (req.term > this.currentTerm) { this.currentTerm = req.term; this.votedFor = 0; this.isLeader = false; }
    if (req.b > this.log.length || this.logTerm(req.b) !== req.c) {
      return { kind: RPC_APPEND_RESP, from: this.id, to: req.from, term: this.currentTerm, ok: false, a: 0, b: 0, c: this.log.length + 1, d: 0, seq: req.seq, entries: [] };
    }
    for (let i = 0; i < req.entries.length; i++) {
      const e = req.entries[i];
      if (e.index <= this.log.length) {
        if (this.log[e.index - 1].term !== e.term) { this.log.length = e.index - 1; this.log.push(e); }
      } else this.log.push(e);
    }
    const lastNew = req.b + req.entries.length;
    const nc = req.d < lastNew ? req.d : lastNew;
    if (nc > this.commitIndex) { this.commitIndex = nc; this.applyUpTo(nc); }
    return { kind: RPC_APPEND_RESP, from: this.id, to: req.from, term: this.currentTerm, ok: true, a: lastNew, b: 0, c: 0, d: 0, seq: req.seq, entries: [] };
  }
  onAck(resp) {
    if (resp.term !== this.currentTerm || !resp.ok) return;
    const p = resp.from;
    if (resp.a > this.matchIndex[p]) this.matchIndex[p] = resp.a;
    if (this.matchIndex[p] + 1 > this.nextIndex[p]) this.nextIndex[p] = this.matchIndex[p] + 1;
    const m1 = this.log.length, m2 = this.matchIndex[2], m3 = this.matchIndex[3];
    const med = (m1 >= m2 && m1 <= m3) || (m1 <= m2 && m1 >= m3) ? m1
              : ((m2 >= m1 && m2 <= m3) || (m2 <= m1 && m2 >= m3) ? m2 : m3);
    if (med > this.commitIndex && this.logTerm(med) === this.currentTerm) {
      this.commitIndex = med;
      this.applyUpTo(med);
    }
  }
}

function runOnce(n) {
  const n1 = new RaftNode(1), n2 = new RaftNode(2), n3 = new RaftNode(3);
  n1.currentTerm = 1; n1.votedFor = 1; n1.votes = 1;
  for (const p of [2, 3]) {
    const vr = wireRt({ kind: RPC_VOTE_REQ, from: 1, to: p, term: 1, a: 1, b: 0, c: 0, d: 0, seq: 0, ok: false, entries: [] });
    const tgt = p === 2 ? n2 : n3;
    tgt.currentTerm = vr.term; tgt.votedFor = vr.a;
    const rp = wireRt({ kind: RPC_VOTE_RESP, from: p, to: 1, term: 1, a: 0, b: 0, c: 0, d: 0, seq: 0, ok: true, entries: [] });
    if (rp.ok && !n1.isLeader) {
      n1.votes++;
      if (n1.votes >= 2) {
        n1.isLeader = true;
        n1.log.push({ term: 1, index: 1, kind: KIND_NOOP, data: Buffer.alloc(0) });
        n1.nextIndex[2] = 1; n1.nextIndex[3] = 1;
      }
    }
  }
  const sq0 = n1.nextSeq++;
  const ae2 = wireRt({ kind: RPC_APPEND_REQ, from: 1, to: 2, term: 1, a: 1, b: 0, c: 0, d: 0, seq: sq0, ok: false, entries: [n1.log[0]] });
  const ae3 = wireRt({ kind: RPC_APPEND_REQ, from: 1, to: 3, term: 1, a: 1, b: 0, c: 0, d: 0, seq: sq0, ok: false, entries: [n1.log[0]] });
  n1.onAck(wireRt(n2.onAppend(ae2)));
  n1.onAck(wireRt(n3.onAppend(ae3)));
  for (let k = 1; k <= n; k++) {
    const cmd = Buffer.allocUnsafe(16);
    cmd.write('CMD:', 0, 4, 'latin1');
    cmd.writeUInt32LE(k >>> 0, 4);
    cmd.writeUInt32LE(Math.imul(k, 2654435761) >>> 0, 8);
    cmd.writeUInt32LE(Math.imul((k ^ 3735928559) >>> 0, 2246822519) >>> 0, 12);
    const e = { term: 1, index: k + 1, kind: KIND_NORMAL, data: cmd };
    n1.log.push(e);
    const sq = n1.nextSeq++;
    const plt = n1.logTerm(k);
    const a2 = wireRt({ kind: RPC_APPEND_REQ, from: 1, to: 2, term: 1, a: 1, b: k, c: plt, d: n1.commitIndex, seq: sq, ok: false, entries: [e] });
    const a3 = wireRt({ kind: RPC_APPEND_REQ, from: 1, to: 3, term: 1, a: 1, b: k, c: plt, d: n1.commitIndex, seq: sq, ok: false, entries: [e] });
    n1.onAck(wireRt(n2.onAppend(a2)));
    n1.onAck(wireRt(n3.onAppend(a3)));
  }
  const hb2 = wireRt({ kind: RPC_APPEND_REQ, from: 1, to: 2, term: 1, a: 1, b: n + 1, c: 1, d: n1.commitIndex, seq: 999999, ok: false, entries: [] });
  const hb3 = wireRt({ kind: RPC_APPEND_REQ, from: 1, to: 3, term: 1, a: 1, b: n + 1, c: 1, d: n1.commitIndex, seq: 999999, ok: false, entries: [] });
  n2.onAppend(hb2); n3.onAppend(hb3);
  if (n1.appliedCnt !== n + 1 || n2.appliedCnt !== n + 1 || n3.appliedCnt !== n + 1 ||
      n1.h1 !== n2.h1 || n1.h1 !== n3.h1 || n1.h2 !== n2.h2 || n1.h2 !== n3.h2) {
    throw new Error('commit mismatch');
  }
  const h = crypto.createHash('sha256');
  const rec = Buffer.allocUnsafe(37);
  for (let i = 0; i < n1.log.length; i++) {
    const e = n1.log[i];
    writeU64(rec, 0, e.index); writeU64(rec, 8, e.term);
    rec[16] = e.kind; rec.writeUInt32LE(e.data.length, 17);
    if (e.data.length) e.data.copy(rec, 21);
    h.update(rec.subarray(0, 21 + e.data.length));
  }
  return `entries=${n} committed=${n1.appliedCnt} term=${n1.currentTerm} h1=${n1.h1} h2=${n1.h2} log_sha256=${h.digest('hex')}\n`;
}

const n = parseInt(process.argv[3] || '100000', 10);
const reps = Math.max(1, parseInt(process.argv[4] || '3', 10));
const verify = process.argv[5] || '';
let best = Number.MAX_SAFE_INTEGER, line = '';
for (let r = 0; r < reps; r++) {
  const t0 = process.hrtime.bigint();
  line = runOnce(n);
  const dt = Number(process.hrtime.bigint() - t0);
  if (dt < best) best = dt;
}
if (verify) fs.writeFileSync(verify, line);
else console.log(`${line.trimEnd()} kernel_ns=${best}`);
