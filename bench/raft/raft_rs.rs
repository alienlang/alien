// Rust -O baseline for bench/raft: 3-node Raft cluster committing N entries with full
// RFRP CRC-32 wire encode/decode, quorum ack, commit, apply, and commit-log SHA-256.
use std::env;
use std::fs;
use std::time::Instant;

const KIND_NORMAL: u8 = 0;
const KIND_NOOP: u8 = 2;
const RPC_VOTE_REQ: u8 = 3;
const RPC_VOTE_RESP: u8 = 4;
const RPC_APPEND_REQ: u8 = 5;
const RPC_APPEND_RESP: u8 = 6;

#[derive(Clone)]
struct LogEntry {
    term: u64,
    index: u64,
    kind: u8,
    data: Vec<u8>,
}

struct RaftNode {
    id: u64,
    is_leader: bool,
    current_term: u64,
    voted_for: u64,
    commit_index: u64,
    applied_index: usize,
    next_index: [u64; 4],
    match_index: [u64; 4],
    next_seq: u64,
    votes: u32,
    log: Vec<LogEntry>,
    applied_cnt: u64,
    h1: u32,
    h2: u32,
}

struct RaftRpc {
    kind: u8,
    from: u64,
    to: u64,
    term: u64,
    a: u64,
    b: u64,
    c: u64,
    d: u64,
    seq: u64,
    ok: bool,
    entries: Vec<LogEntry>,
}

fn make_crc_table() -> [[u32; 256]; 8] {
    let mut tab = [[0u32; 256]; 8];
    for i in 0..256 {
        let mut c = i as u32;
        for _ in 0..8 {
            c = (c >> 1) ^ if (c & 1) != 0 { 0xEDB88320 } else { 0 };
        }
        tab[0][i] = c;
    }
    for t in 1..8 {
        for i in 0..256 {
            let c = tab[t - 1][i];
            tab[t][i] = tab[0][(c & 0xFF) as usize] ^ (c >> 8);
        }
    }
    tab
}

fn crc32(tab: &[[u32; 256]; 8], data: &[u8]) -> u32 {
    let mut c = 0xFFFFFFFFu32;
    let mut i = 0;
    while i + 8 <= data.len() {
        let a = u32::from_le_bytes([data[i], data[i+1], data[i+2], data[i+3]]);
        let b = u32::from_le_bytes([data[i+4], data[i+5], data[i+6], data[i+7]]);
        c ^= a;
        c = tab[7][(c & 0xFF) as usize] ^ tab[6][((c >> 8) & 0xFF) as usize] ^
            tab[5][((c >> 16) & 0xFF) as usize] ^ tab[4][(c >> 24) as usize] ^
            tab[3][(b & 0xFF) as usize] ^ tab[2][((b >> 8) & 0xFF) as usize] ^
            tab[1][((b >> 16) & 0xFF) as usize] ^ tab[0][(b >> 24) as usize];
        i += 8;
    }
    while i < data.len() {
        c = tab[0][((c ^ (data[i] as u32)) & 0xFF) as usize] ^ (c >> 8);
        i += 1;
    }
    c ^ 0xFFFFFFFF
}

struct Sha256 {
    s: [u32; 8],
    bits: u64,
    buf: [u8; 64],
    len: usize,
}

const SHA_K: [u32; 64] = [
    0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
    0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
    0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
    0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
    0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
    0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
    0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
    0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2,
];

impl Sha256 {
    fn new() -> Self {
        Self {
            s: [0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19],
            bits: 0, buf: [0u8; 64], len: 0,
        }
    }
    fn block(&mut self, b: [u8; 64]) {
        let mut w = [0u32; 64];
        for i in 0..16 {
            w[i] = u32::from_be_bytes([b[i*4], b[i*4+1], b[i*4+2], b[i*4+3]]);
        }
        for i in 16..64 {
            let s0 = w[i-15].rotate_right(7) ^ w[i-15].rotate_right(18) ^ (w[i-15] >> 3);
            let s1 = w[i-2].rotate_right(17) ^ w[i-2].rotate_right(19) ^ (w[i-2] >> 10);
            w[i] = w[i-16].wrapping_add(s0).wrapping_add(w[i-7]).wrapping_add(s1);
        }
        let [mut a, mut bb, mut c, mut d, mut e, mut f, mut g, mut h] = self.s;
        for i in 0..64 {
            let s1 = e.rotate_right(6) ^ e.rotate_right(11) ^ e.rotate_right(25);
            let ch = (e & f) ^ ((!e) & g);
            let t1 = h.wrapping_add(s1).wrapping_add(ch).wrapping_add(SHA_K[i]).wrapping_add(w[i]);
            let s0 = a.rotate_right(2) ^ a.rotate_right(13) ^ a.rotate_right(22);
            let maj = (a & bb) ^ (a & c) ^ (bb & c);
            let t2 = s0.wrapping_add(maj);
            h = g; g = f; f = e; e = d.wrapping_add(t1);
            d = c; c = bb; bb = a; a = t1.wrapping_add(t2);
        }
        self.s[0] = self.s[0].wrapping_add(a); self.s[1] = self.s[1].wrapping_add(bb);
        self.s[2] = self.s[2].wrapping_add(c); self.s[3] = self.s[3].wrapping_add(d);
        self.s[4] = self.s[4].wrapping_add(e); self.s[5] = self.s[5].wrapping_add(f);
        self.s[6] = self.s[6].wrapping_add(g); self.s[7] = self.s[7].wrapping_add(h);
    }
    fn update(&mut self, mut p: &[u8]) {
        self.bits += (p.len() as u64) * 8;
        while !p.is_empty() {
            let take = (64 - self.len).min(p.len());
            self.buf[self.len..self.len+take].copy_from_slice(&p[..take]);
            self.len += take; p = &p[take..];
            if self.len == 64 { let blk = self.buf; self.block(blk); self.len = 0; }
        }
    }
    fn finish_hex(mut self) -> String {
        let bits = self.bits;
        self.update(&[0x80]);
        while self.len != 56 { self.update(&[0]); }
        self.update(&bits.to_be_bytes());
        let mut out = String::with_capacity(64);
        for w in self.s {
            out.push_str(&format!("{:08x}", w));
        }
        out
    }
}

fn encode_rpc(tab: &[[u32; 256]; 8], r: &RaftRpc, buf: &mut Vec<u8>) {
    buf.clear();
    buf.extend_from_slice(b"RFRP");
    buf.push(1); buf.push(r.kind); buf.extend_from_slice(&0u16.to_le_bytes());
    buf.extend_from_slice(&r.from.to_le_bytes());
    buf.extend_from_slice(&r.to.to_le_bytes());
    match r.kind {
        RPC_VOTE_REQ => {
            buf.extend_from_slice(&r.term.to_le_bytes());
            buf.extend_from_slice(&r.a.to_le_bytes());
            buf.extend_from_slice(&r.b.to_le_bytes());
            buf.extend_from_slice(&r.c.to_le_bytes());
        }
        RPC_VOTE_RESP => {
            buf.extend_from_slice(&r.term.to_le_bytes());
            buf.push(if r.ok { 1 } else { 0 });
        }
        RPC_APPEND_REQ => {
            buf.extend_from_slice(&r.term.to_le_bytes());
            buf.extend_from_slice(&r.a.to_le_bytes());
            buf.extend_from_slice(&r.b.to_le_bytes());
            buf.extend_from_slice(&r.c.to_le_bytes());
            buf.extend_from_slice(&r.d.to_le_bytes());
            buf.extend_from_slice(&r.seq.to_le_bytes());
            buf.extend_from_slice(&(r.entries.len() as u32).to_le_bytes());
            for e in &r.entries {
                buf.extend_from_slice(&e.term.to_le_bytes());
                buf.extend_from_slice(&e.index.to_le_bytes());
                buf.push(e.kind);
                buf.extend_from_slice(&(e.data.len() as u32).to_le_bytes());
                buf.extend_from_slice(&e.data);
            }
        }
        RPC_APPEND_RESP => {
            buf.extend_from_slice(&r.term.to_le_bytes());
            buf.push(if r.ok { 1 } else { 0 });
            buf.extend_from_slice(&r.a.to_le_bytes());
            buf.extend_from_slice(&r.b.to_le_bytes());
            buf.extend_from_slice(&r.c.to_le_bytes());
            buf.extend_from_slice(&r.seq.to_le_bytes());
        }
        _ => panic!("unknown kind"),
    }
    let c = crc32(tab, buf);
    buf.extend_from_slice(&c.to_le_bytes());
}

fn rd_u32(b: &[u8], o: usize) -> u32 { u32::from_le_bytes([b[o], b[o+1], b[o+2], b[o+3]]) }
fn rd_u64(b: &[u8], o: usize) -> u64 {
    u64::from_le_bytes([b[o], b[o+1], b[o+2], b[o+3], b[o+4], b[o+5], b[o+6], b[o+7]])
}

fn decode_rpc(tab: &[[u32; 256]; 8], b: &[u8]) -> RaftRpc {
    assert!(b.len() >= 28 && &b[0..4] == b"RFRP" && b[4] == 1 && b[6] == 0 && b[7] == 0);
    let end = b.len() - 4;
    assert_eq!(rd_u32(b, end), crc32(tab, &b[..end]));
    let kind = b[5];
    let from = rd_u64(b, 8);
    let to = rd_u64(b, 16);
    match kind {
        RPC_VOTE_REQ => RaftRpc { kind, from, to, term: rd_u64(b, 24), a: rd_u64(b, 32), b: rd_u64(b, 40), c: rd_u64(b, 48), d: 0, seq: 0, ok: false, entries: Vec::new() },
        RPC_VOTE_RESP => RaftRpc { kind, from, to, term: rd_u64(b, 24), a: 0, b: 0, c: 0, d: 0, seq: 0, ok: b[32] == 1, entries: Vec::new() },
        RPC_APPEND_REQ => {
            let ecnt = rd_u32(b, 72) as usize;
            let mut off = 76;
            let mut entries = Vec::with_capacity(ecnt);
            for _ in 0..ecnt {
                let term = rd_u64(b, off); let index = rd_u64(b, off + 8);
                let ek = b[off + 16]; let dl = rd_u32(b, off + 17) as usize;
                let data = b[off+21..off+21+dl].to_vec();
                off += 21 + dl;
                entries.push(LogEntry { term, index, kind: ek, data });
            }
            assert_eq!(off, end);
            RaftRpc { kind, from, to, term: rd_u64(b, 24), a: rd_u64(b, 32), b: rd_u64(b, 40), c: rd_u64(b, 48), d: rd_u64(b, 56), seq: rd_u64(b, 64), ok: false, entries }
        }
        RPC_APPEND_RESP => RaftRpc { kind, from, to, term: rd_u64(b, 24), a: rd_u64(b, 33), b: rd_u64(b, 41), c: rd_u64(b, 49), d: 0, seq: rd_u64(b, 57), ok: b[32] == 1, entries: Vec::new() },
        _ => panic!("unknown kind"),
    }
}

impl RaftNode {
    fn new(id: u64, cap: usize) -> Self {
        Self {
            id, is_leader: false, current_term: 0, voted_for: 0, commit_index: 0, applied_index: 0,
            next_index: [0; 4], match_index: [0; 4], next_seq: 1, votes: 0,
            log: Vec::with_capacity(cap), applied_cnt: 0, h1: 2166136261, h2: 2166136261,
        }
    }
    fn log_term(&self, idx: u64) -> u64 {
        if idx == 0 { 0 } else if idx as usize > self.log.len() { u64::MAX } else { self.log[idx as usize - 1].term }
    }
    fn apply_up_to(&mut self, ci: u64) {
        while (self.applied_index as u64) < ci {
            let e = &self.log[self.applied_index];
            let w0 = if e.data.len() >= 8 { rd_u32(&e.data, 4) } else { 0 };
            let w1 = if e.data.len() >= 16 { rd_u32(&e.data, 12) } else { 0 };
            self.h1 = (self.h1 ^ ((e.index as u32) ^ ((e.term as u32) << 20))).wrapping_mul(16777619);
            self.h2 = (self.h2 ^ ((e.kind as u32) ^ w0 ^ w1)).wrapping_mul(16777619);
            self.applied_index += 1;
            self.applied_cnt += 1;
        }
    }
    fn on_append(&mut self, req: &RaftRpc) -> RaftRpc {
        if req.term < self.current_term {
            return RaftRpc { kind: RPC_APPEND_RESP, from: self.id, to: req.from, term: self.current_term, a: 0, b: 0, c: 0, d: 0, seq: req.seq, ok: false, entries: Vec::new() };
        }
        if req.term > self.current_term { self.current_term = req.term; self.voted_for = 0; self.is_leader = false; }
        if req.b as usize > self.log.len() || self.log_term(req.b) != req.c {
            return RaftRpc { kind: RPC_APPEND_RESP, from: self.id, to: req.from, term: self.current_term, a: 0, b: 0, c: self.log.len() as u64 + 1, d: 0, seq: req.seq, ok: false, entries: Vec::new() };
        }
        for e in &req.entries {
            if e.index as usize <= self.log.len() {
                if self.log[e.index as usize - 1].term != e.term {
                    self.log.truncate(e.index as usize - 1);
                    self.log.push(e.clone());
                }
            } else {
                self.log.push(e.clone());
            }
        }
        let last_new = req.b + req.entries.len() as u64;
        let nc = req.d.min(last_new);
        if nc > self.commit_index { self.commit_index = nc; self.apply_up_to(nc); }
        RaftRpc { kind: RPC_APPEND_RESP, from: self.id, to: req.from, term: self.current_term, a: last_new, b: 0, c: 0, d: 0, seq: req.seq, ok: true, entries: Vec::new() }
    }
    fn on_ack(&mut self, resp: &RaftRpc) {
        if resp.term != self.current_term || !resp.ok { return; }
        let p = resp.from as usize;
        if resp.a > self.match_index[p] { self.match_index[p] = resp.a; }
        if self.match_index[p] + 1 > self.next_index[p] { self.next_index[p] = self.match_index[p] + 1; }
        let mut ms = [self.log.len() as u64, self.match_index[2], self.match_index[3]];
        ms.sort_unstable();
        let med = ms[1];
        if med > self.commit_index && self.log_term(med) == self.current_term {
            self.commit_index = med;
            self.apply_up_to(med);
        }
    }
}

fn wire_rt(tab: &[[u32; 256]; 8], rpc: &RaftRpc, buf: &mut Vec<u8>) -> RaftRpc {
    encode_rpc(tab, rpc, buf);
    decode_rpc(tab, buf)
}

fn run_once(tab: &[[u32; 256]; 8], n: u64) -> String {
    let cap = (n + 2) as usize;
    let mut n1 = RaftNode::new(1, cap);
    let mut n2 = RaftNode::new(2, cap);
    let mut n3 = RaftNode::new(3, cap);
    let mut buf = Vec::with_capacity(160);
    n1.current_term = 1; n1.voted_for = 1; n1.votes = 1;
    for p in 2..=3u64 {
        let vr = wire_rt(tab, &RaftRpc { kind: RPC_VOTE_REQ, from: 1, to: p, term: 1, a: 1, b: 0, c: 0, d: 0, seq: 0, ok: false, entries: Vec::new() }, &mut buf);
        let target = if p == 2 { &mut n2 } else { &mut n3 };
        target.current_term = vr.term; target.voted_for = vr.a;
        let rp = wire_rt(tab, &RaftRpc { kind: RPC_VOTE_RESP, from: p, to: 1, term: 1, a: 0, b: 0, c: 0, d: 0, seq: 0, ok: true, entries: Vec::new() }, &mut buf);
        if rp.ok && !n1.is_leader {
            n1.votes += 1;
            if n1.votes >= 2 {
                n1.is_leader = true;
                n1.log.push(LogEntry { term: 1, index: 1, kind: KIND_NOOP, data: Vec::new() });
                n1.next_index[2] = 1; n1.next_index[3] = 1;
            }
        }
    }
    let sq0 = n1.next_seq; n1.next_seq += 1;
    let noop = n1.log[0].clone();
    let ae2 = wire_rt(tab, &RaftRpc { kind: RPC_APPEND_REQ, from: 1, to: 2, term: 1, a: 1, b: 0, c: 0, d: 0, seq: sq0, ok: false, entries: vec![noop.clone()] }, &mut buf);
    let ae3 = wire_rt(tab, &RaftRpc { kind: RPC_APPEND_REQ, from: 1, to: 3, term: 1, a: 1, b: 0, c: 0, d: 0, seq: sq0, ok: false, entries: vec![noop] }, &mut buf);
    let r2 = wire_rt(tab, &n2.on_append(&ae2), &mut buf);
    let r3 = wire_rt(tab, &n3.on_append(&ae3), &mut buf);
    n1.on_ack(&r2); n1.on_ack(&r3);
    for k in 1..=n {
        let mut cmd = Vec::with_capacity(16);
        cmd.extend_from_slice(b"CMD:");
        cmd.extend_from_slice(&(k as u32).to_le_bytes());
        cmd.extend_from_slice(&((k.wrapping_mul(2654435761)) as u32).to_le_bytes());
        cmd.extend_from_slice(&(((k ^ 3735928559).wrapping_mul(2246822519)) as u32).to_le_bytes());
        let e = LogEntry { term: 1, index: k + 1, kind: KIND_NORMAL, data: cmd };
        n1.log.push(e.clone());
        let sq = n1.next_seq; n1.next_seq += 1;
        let plt = n1.log_term(k);
        let ae2 = wire_rt(tab, &RaftRpc { kind: RPC_APPEND_REQ, from: 1, to: 2, term: 1, a: 1, b: k, c: plt, d: n1.commit_index, seq: sq, ok: false, entries: vec![e.clone()] }, &mut buf);
        let ae3 = wire_rt(tab, &RaftRpc { kind: RPC_APPEND_REQ, from: 1, to: 3, term: 1, a: 1, b: k, c: plt, d: n1.commit_index, seq: sq, ok: false, entries: vec![e] }, &mut buf);
        let r2 = wire_rt(tab, &n2.on_append(&ae2), &mut buf);
        let r3 = wire_rt(tab, &n3.on_append(&ae3), &mut buf);
        n1.on_ack(&r2); n1.on_ack(&r3);
    }
    let hb2 = wire_rt(tab, &RaftRpc { kind: RPC_APPEND_REQ, from: 1, to: 2, term: 1, a: 1, b: n + 1, c: 1, d: n1.commit_index, seq: 999999, ok: false, entries: Vec::new() }, &mut buf);
    let hb3 = wire_rt(tab, &RaftRpc { kind: RPC_APPEND_REQ, from: 1, to: 3, term: 1, a: 1, b: n + 1, c: 1, d: n1.commit_index, seq: 999999, ok: false, entries: Vec::new() }, &mut buf);
    let _ = n2.on_append(&hb2);
    let _ = n3.on_append(&hb3);
    assert!(n1.applied_cnt == n + 1 && n2.applied_cnt == n + 1 && n3.applied_cnt == n + 1);
    assert!(n1.h1 == n2.h1 && n1.h1 == n3.h1 && n1.h2 == n2.h2 && n1.h2 == n3.h2);
    let mut sha = Sha256::new();
    for e in &n1.log {
        sha.update(&e.index.to_le_bytes());
        sha.update(&e.term.to_le_bytes());
        sha.update(&[e.kind]);
        sha.update(&(e.data.len() as u32).to_le_bytes());
        sha.update(&e.data);
    }
    format!("entries={} committed={} term={} h1={} h2={} log_sha256={}\n",
            n, n1.applied_cnt, n1.current_term, n1.h1, n1.h2, sha.finish_hex())
}

fn main() {
    let tab = make_crc_table();
    let args: Vec<String> = env::args().collect();
    let n: u64 = args.get(2).and_then(|s| s.parse().ok()).unwrap_or(100000);
    let reps: usize = args.get(3).and_then(|s| s.parse().ok()).unwrap_or(3).max(1);
    let verify = args.get(4).map(|s| s.as_str()).unwrap_or("");
    let mut best = u128::MAX;
    let mut line = String::new();
    for _ in 0..reps {
        let t0 = Instant::now();
        line = run_once(&tab, n);
        let dt = t0.elapsed().as_nanos();
        if dt < best { best = dt; }
    }
    if !verify.is_empty() {
        fs::write(verify, &line).expect("write verify");
    } else {
        println!("{} kernel_ns={}", line.trim_end(), best);
    }
}
