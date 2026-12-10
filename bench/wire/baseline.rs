// Standalone Rust wire comparison codecs, backed by a preorder tape of decoded values.
use std::{cmp::Ordering, env, fs};

const U: u8 = 0;
const N: u8 = 1;
const B: u8 = 2;
const S: u8 = 3;
const A: u8 = 4;
const M: u8 = 5;
const T: u8 = 6;
const FALSE: u8 = 7;
const TRUE: u8 = 8;
const NIL: u8 = 9;
const F: u8 = 10;
const PB_MSG: u8 = 11;
const PB_PACKED: u8 = 12;
const PB_VAR: u8 = 13;
const PB_ZIG: u8 = 14;
const PB_FIXED: u8 = 15;

#[derive(Clone, Copy, Default)]
struct Node { kind: u8, value: u64, n: u32, off: u32, field: u32 }

struct Reader<'a> { data: &'a [u8], pos: usize, tape: Vec<Node> }
impl<'a> Reader<'a> {
    fn take(&mut self, n: usize) -> &'a [u8] {
        let s = &self.data[self.pos..self.pos.checked_add(n).expect("overflow")];
        self.pos += n;
        s
    }
    fn byte(&mut self) -> u8 { self.take(1)[0] }
    fn word(&mut self, n: usize, le: bool) -> u64 {
        let bytes = self.take(n);
        let mut a = [0; 8];
        if le { a[..n].copy_from_slice(bytes); u64::from_le_bytes(a) }
        else { a[8-n..].copy_from_slice(bytes); u64::from_be_bytes(a) }
    }
    fn varint(&mut self) -> u64 {
        let mut v = 0;
        for i in (0..=63).step_by(7) {
            let b = self.byte();
            assert!(i != 63 || b <= 1, "varint overflow");
            v |= u64::from(b & 127) << i;
            if b < 128 { return v; }
        }
        unreachable!()
    }
    fn add(&mut self, node: Node) -> usize {
        let i = self.tape.len(); self.tape.push(node); i
    }
    fn scalar(&mut self, kind: u8, value: u64) {
        self.add(Node {kind, value, ..Node::default()});
    }
    fn string(&mut self, kind: u8, n: u64, field: u32) {
        let off = self.pos as u32;
        assert!(n <= (self.data.len() - self.pos) as u64, "oversized string");
        let s = self.take(n as usize);
        if kind == S { std::str::from_utf8(s).expect("invalid UTF-8"); }
        self.add(Node {kind, n: n as u32, off, field, ..Node::default()});
    }
    fn protobuf(&mut self, end: usize, level: u8, field: u32) -> u32 {
        let header = self.add(Node {kind: PB_MSG, field, ..Node::default()});
        let mut size = 0;
        while self.pos < end {
            let field = u32::try_from(self.varint()).expect("invalid tag");
            size += vsize(u64::from(field));
            match field & 7 {
                0 => {
                    let raw = self.varint(); size += vsize(raw);
                    let (kind, value) = if (level, field) == (1, 16) {
                        (PB_ZIG, (raw >> 1) ^ 0u64.wrapping_sub(raw & 1))
                    } else { (PB_VAR, raw) };
                    self.add(Node {kind, value, field, ..Node::default()});
                }
                wire @ (1 | 5) => {
                    let n = if wire == 1 { 8 } else { 4 };
                    let value = self.word(n, true);
                    self.add(Node {kind: PB_FIXED, n: n as u32, value, field, ..Node::default()});
                    size += n as u32;
                }
                2 => {
                    let len = u32::try_from(self.varint()).expect("invalid field length");
                    let stop = self.pos + len as usize;
                    assert!(stop <= end, "truncated field");
                    let n = match (level, field) {
                        (0, 10) | (1, 74) => self.protobuf(stop, level+1, field),
                        (1, 50) => {
                            let start = self.add(Node {kind: PB_PACKED, field, ..Node::default()});
                            let mut count = 0;
                            while self.pos < stop {
                                let value = self.varint(); count += vsize(value);
                                self.scalar(PB_VAR, value);
                            }
                            assert_eq!(self.pos, stop, "packed element exceeds boundary");
                            self.tape[start].n = count; count
                        }
                        _ => {
                            let kind = if matches!((level, field), (1, 58) | (2, 10)) { S } else { B };
                            self.string(kind, u64::from(len), field); len
                        }
                    };
                    size += vsize(u64::from(n)) + n;
                }
                _ => panic!("unsupported protobuf wire type"),
            }
        }
        assert_eq!(self.pos, end, "protobuf message overruns boundary");
        self.tape[header].n = size;
        size
    }
    fn container(&mut self, kind: u8, len: Option<u64>, cb: bool) {
        let header = self.add(Node {kind, ..Node::default()});
        let mut count = 0u32;
        let mut prior: Option<&[u8]> = None;
        loop {
            match len {
                Some(n) if u64::from(count) == n => break,
                None if self.data[self.pos] == 255 => { self.pos += 1; break; }
                _ => (),
            }
            let i = self.tape.len(); self.item(cb);
            if kind == M {
                let x = self.tape[i]; assert_eq!(x.kind, S, "expected text key");
                let key = payload(self.data, x);
                if let Some(p) = prior {
                    let order = if cb { p.len().cmp(&key.len()).then_with(|| p.cmp(key)) } else { p.cmp(key) };
                    assert_eq!(order, Ordering::Less, "expected ordered unique keys");
                }
                prior = Some(key);
                self.item(cb);
            }
            count += 1;
        }
        self.tape[header].n = count;
    }
    fn msgpack(&mut self, b: u8) {
        match b {
            0..=127 => self.scalar(U,u64::from(b)),
            224..=255 => self.scalar(N,u64::from(255-b)),
            128..=159 => self.container(if b < 144 {M} else {A},Some(u64::from(b&15)),false),
            160..=191 => self.string(S,u64::from(b&31),0),
            192 => self.scalar(NIL,0),
            194..=195 => self.scalar(FALSE+(b-194),0),
            196..=198 | 217..=219 => {
                let (k, base) = if b < 217 {(B,196)} else {(S,217)};
                let n = self.word(1 << (b-base),false); self.string(k,n,0);
            }
            203 => { let v = self.word(8,false); self.scalar(F,v); }
            204..=207 => { let v = self.word(1 << (b-204),false); self.scalar(U,v); }
            208..=211 => {
                let bits = 8 << (b-208);
                let v = self.word(bits/8,false);
                if v >> (bits-1) == 0 { self.scalar(U,v); }
                else { self.scalar(N,v ^ (u64::MAX >> (64-bits))); }
            }
            220..=223 => {
                let n = self.word(2 << (b&1),false);
                self.container(if b < 222 {A} else {M},Some(n),false);
            }
            _ => panic!("unsupported MessagePack tag"),
        }
    }
    fn item(&mut self, cb: bool) {
        let b = self.byte(); if !cb { self.msgpack(b); return; }
        let (k, ai) = (b>>5,b&31);
        match b {
            244..=246 => { self.scalar(FALSE+(b-244),0); return; }
            251 => { let v = self.word(8,false); self.scalar(F,v); return; }
            _ => (),
        }
        if ai == 31 && matches!(k,A|M) { self.container(k,None,true); return; }
        assert!(ai < 28 && k <= T, "unsupported CBOR head");
        let n = if ai < 24 { u64::from(ai) } else { self.word(1 << (ai-24),false) };
        match k {
            U|N => self.scalar(k,n),
            B|S => self.string(k,n,0),
            A|M => self.container(k,Some(n),true),
            T => { self.scalar(k,n); self.item(true); }
            _ => unreachable!(),
        }
    }
}

fn vsize(x: u64) -> u32 { (64 - x.leading_zeros()).max(1).div_ceil(7) }
fn putvar(out: &mut Vec<u8>, mut v: u64) {
    while v >= 128 { out.push(v as u8 | 128); v >>= 7; } out.push(v as u8);
}
fn payload(data: &[u8], x: Node) -> &[u8] { &data[x.off as usize..(x.off+x.n) as usize] }
fn head(out: &mut Vec<u8>, cb: bool, k: u8, mut n: u64) {
    let mut p = if n < 256 {0} else if n < 65536 {1} else if n < 1<<32 {2} else {3};
    let b = if cb {
        let base = k << 5;
        if n < 24 { out.push(base | n as u8); return; }
        base | (24 + p)
    } else {
        let fixed = match k {
            U if n < 128 => Some(n as u8),
            N if n < 32 => Some(255 - n as u8),
            S if n < 32 => Some(160 + n as u8),
            A|M if n < 16 => Some(144 - 16*(k-A) + n as u8),
            _ => None,
        };
        if let Some(v) = fixed { out.push(v); return; }
        if k == N {
            p = if n < 128 {0} else if n < 32768 {1} else if n < 1<<31 {2} else {3}; n = !n;
        }
        if matches!(k,A|M) { p = p.max(1); 220 + 2*(k-A) + p - 1 }
        else { [204,208,196,217][k as usize] + p }
    };
    out.push(b);
    out.extend_from_slice(&n.to_be_bytes()[8-(1usize<<p)..]);
}
fn emit_pb(out: &mut Vec<u8>, data: &[u8], tape: &[Node]) {
    for &x in &tape[1..] {
        if x.field != 0 { putvar(out,u64::from(x.field)); }
        match x.kind {
            PB_MSG | PB_PACKED => putvar(out,u64::from(x.n)),
            PB_VAR => putvar(out,x.value),
            PB_ZIG => putvar(out,(x.value<<1) ^ 0u64.wrapping_sub(x.value>>63)),
            PB_FIXED => out.extend_from_slice(&x.value.to_le_bytes()[..x.n as usize]),
            S | B => { putvar(out,u64::from(x.n)); out.extend_from_slice(payload(data,x)); }
            _ => unreachable!(),
        }
    }
}
fn emit(out: &mut Vec<u8>, data: &[u8], tape: &[Node], cb: bool) {
    for &x in tape {
        match x.kind {
            U|N|T => head(out,cb,x.kind,x.value),
            S|B => { head(out,cb,x.kind,u64::from(x.n)); out.extend_from_slice(payload(data,x)); }
            A|M => head(out,cb,x.kind,u64::from(x.n)),
            F => { out.push(if cb {251} else {203}); out.extend_from_slice(&x.value.to_be_bytes()); }
            FALSE|TRUE|NIL => out.push(if cb {244+(x.kind-FALSE)} else {[194,195,192][(x.kind-FALSE) as usize]}),
            _ => unreachable!(),
        }
    }
}
fn main() {
    let args: Vec<String> = env::args().collect();
    assert!((3..=4).contains(&args.len()), "usage: baseline CODEC INPUT [OUTPUT]");
    let data = fs::read(&args[2]).expect("read fixture");
    let mut out = Vec::with_capacity(data.len());
    let mut r = Reader {data: &data, pos: 0, tape: Vec::new()};
    match args[1].as_str() {
        "protobuf" => { r.protobuf(data.len(),0,0); emit_pb(&mut out,&data,&r.tape); }
        "msgpack"|"cbor"|"cbor-det" => {
            let cb = args[1] != "msgpack"; r.item(cb); emit(&mut out,&data,&r.tape,cb);
        }
        _ => panic!("unknown wire workload"),
    }
    assert!(r.pos == data.len() && !out.is_empty(), "invalid payload boundary");
    if let Some(path) = args.get(3) { fs::write(path,out).expect("write result"); }
    else {
        let mut digest = 0u32;
        for i in 0..64 { digest = (digest.wrapping_mul(33) + u32::from(out[i*(out.len()-1)/63])) & 0x7fffffff; }
        println!("{} {}",out.len(),digest);
    }
}
