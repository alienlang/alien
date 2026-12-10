// bench/h2_ws/baseline.rs -- Rust (std only) arm of the HPACK / HTTP/2 frame / WebSocket benchmark.
// Usage: baseline hpack - [OUT] | baseline h2frames FILE [OUT] | baseline ws FILE [OUT]
// Same canonical algorithms as driver.aln and baseline.c (see README.md); prints "<signature> ns=<codec ns>" or
// writes the full output to OUT.
use std::io::Write;
use std::time::Instant;

const HC: [u32; 257] = [
    0x1ff8, 0x7fffd8, 0xfffffe2, 0xfffffe3, 0xfffffe4, 0xfffffe5, 0xfffffe6, 0xfffffe7, 0xfffffe8, 0xffffea, 0x3ffffffc, 0xfffffe9, 0xfffffea, 0x3ffffffd, 0xfffffeb, 0xfffffec, 
    0xfffffed, 0xfffffee, 0xfffffef, 0xffffff0, 0xffffff1, 0xffffff2, 0x3ffffffe, 0xffffff3, 0xffffff4, 0xffffff5, 0xffffff6, 0xffffff7, 0xffffff8, 0xffffff9, 0xffffffa, 0xffffffb, 
    0x14, 0x3f8, 0x3f9, 0xffa, 0x1ff9, 0x15, 0xf8, 0x7fa, 0x3fa, 0x3fb, 0xf9, 0x7fb, 0xfa, 0x16, 0x17, 0x18, 
    0x0, 0x1, 0x2, 0x19, 0x1a, 0x1b, 0x1c, 0x1d, 0x1e, 0x1f, 0x5c, 0xfb, 0x7ffc, 0x20, 0xffb, 0x3fc, 
    0x1ffa, 0x21, 0x5d, 0x5e, 0x5f, 0x60, 0x61, 0x62, 0x63, 0x64, 0x65, 0x66, 0x67, 0x68, 0x69, 0x6a, 
    0x6b, 0x6c, 0x6d, 0x6e, 0x6f, 0x70, 0x71, 0x72, 0xfc, 0x73, 0xfd, 0x1ffb, 0x7fff0, 0x1ffc, 0x3ffc, 0x22, 
    0x7ffd, 0x3, 0x23, 0x4, 0x24, 0x5, 0x25, 0x26, 0x27, 0x6, 0x74, 0x75, 0x28, 0x29, 0x2a, 0x7, 
    0x2b, 0x76, 0x2c, 0x8, 0x9, 0x2d, 0x77, 0x78, 0x79, 0x7a, 0x7b, 0x7ffe, 0x7fc, 0x3ffd, 0x1ffd, 0xffffffc, 
    0xfffe6, 0x3fffd2, 0xfffe7, 0xfffe8, 0x3fffd3, 0x3fffd4, 0x3fffd5, 0x7fffd9, 0x3fffd6, 0x7fffda, 0x7fffdb, 0x7fffdc, 0x7fffdd, 0x7fffde, 0xffffeb, 0x7fffdf, 
    0xffffec, 0xffffed, 0x3fffd7, 0x7fffe0, 0xffffee, 0x7fffe1, 0x7fffe2, 0x7fffe3, 0x7fffe4, 0x1fffdc, 0x3fffd8, 0x7fffe5, 0x3fffd9, 0x7fffe6, 0x7fffe7, 0xffffef, 
    0x3fffda, 0x1fffdd, 0xfffe9, 0x3fffdb, 0x3fffdc, 0x7fffe8, 0x7fffe9, 0x1fffde, 0x7fffea, 0x3fffdd, 0x3fffde, 0xfffff0, 0x1fffdf, 0x3fffdf, 0x7fffeb, 0x7fffec, 
    0x1fffe0, 0x1fffe1, 0x3fffe0, 0x1fffe2, 0x7fffed, 0x3fffe1, 0x7fffee, 0x7fffef, 0xfffea, 0x3fffe2, 0x3fffe3, 0x3fffe4, 0x7ffff0, 0x3fffe5, 0x3fffe6, 0x7ffff1, 
    0x3ffffe0, 0x3ffffe1, 0xfffeb, 0x7fff1, 0x3fffe7, 0x7ffff2, 0x3fffe8, 0x1ffffec, 0x3ffffe2, 0x3ffffe3, 0x3ffffe4, 0x7ffffde, 0x7ffffdf, 0x3ffffe5, 0xfffff1, 0x1ffffed, 
    0x7fff2, 0x1fffe3, 0x3ffffe6, 0x7ffffe0, 0x7ffffe1, 0x3ffffe7, 0x7ffffe2, 0xfffff2, 0x1fffe4, 0x1fffe5, 0x3ffffe8, 0x3ffffe9, 0xffffffd, 0x7ffffe3, 0x7ffffe4, 0x7ffffe5, 
    0xfffec, 0xfffff3, 0xfffed, 0x1fffe6, 0x3fffe9, 0x1fffe7, 0x1fffe8, 0x7ffff3, 0x3fffea, 0x3fffeb, 0x1ffffee, 0x1ffffef, 0xfffff4, 0xfffff5, 0x3ffffea, 0x7ffff4, 
    0x3ffffeb, 0x7ffffe6, 0x3ffffec, 0x3ffffed, 0x7ffffe7, 0x7ffffe8, 0x7ffffe9, 0x7ffffea, 0x7ffffeb, 0xffffffe, 0x7ffffec, 0x7ffffed, 0x7ffffee, 0x7ffffef, 0x7fffff0, 0x3ffffee, 
    0x3fffffff];
const HL: [u8; 257] = [
    13, 23, 28, 28, 28, 28, 28, 28, 28, 24, 30, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 30, 28, 28, 28, 28, 28, 28, 28, 28, 28, 
    6, 10, 10, 12, 13, 6, 8, 11, 10, 10, 8, 11, 8, 6, 6, 6, 5, 5, 5, 6, 6, 6, 6, 6, 6, 6, 7, 8, 15, 6, 12, 10, 
    13, 6, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 7, 8, 7, 8, 13, 19, 13, 14, 6, 
    15, 5, 6, 5, 6, 5, 6, 6, 6, 5, 7, 7, 6, 6, 6, 5, 6, 7, 6, 5, 5, 6, 7, 7, 7, 7, 7, 15, 11, 14, 13, 28, 
    20, 22, 20, 20, 22, 22, 22, 23, 22, 23, 23, 23, 23, 23, 24, 23, 24, 24, 22, 23, 24, 23, 23, 23, 23, 21, 22, 23, 22, 23, 23, 24, 
    22, 21, 20, 22, 22, 23, 23, 21, 23, 22, 22, 24, 21, 22, 23, 23, 21, 21, 22, 21, 23, 22, 23, 23, 20, 22, 22, 22, 23, 22, 22, 23, 
    26, 26, 20, 19, 22, 23, 22, 25, 26, 26, 26, 27, 27, 26, 24, 25, 19, 21, 26, 27, 27, 26, 27, 24, 21, 21, 26, 26, 28, 27, 27, 27, 
    20, 24, 20, 21, 22, 21, 21, 23, 22, 22, 25, 25, 24, 24, 26, 23, 26, 27, 26, 26, 27, 27, 27, 27, 27, 28, 27, 27, 27, 27, 27, 26, 
    30];

fn die(m: &str) -> ! {
    eprintln!("baseline.rs: {}", m);
    std::process::exit(1)
}

// ---------------- Huffman ----------------
fn huff_len(s: &[u8]) -> usize {
    let bits: u64 = s.iter().map(|&b| HL[b as usize] as u64).sum();
    ((bits + 7) >> 3) as usize
}
fn huff_enc(out: &mut Vec<u8>, s: &[u8]) {
    let mut acc: u64 = 0;
    let mut nb: u32 = 0;
    for &b in s {
        acc = (acc << HL[b as usize]) | HC[b as usize] as u64;
        nb += HL[b as usize] as u32;
        while nb >= 8 {
            nb -= 8;
            out.push((acc >> nb) as u8);
        }
    }
    if nb > 0 {
        out.push(((acc << (8 - nb)) as u8) | (0xffu8 >> nb));
    }
}
#[derive(Clone, Copy, Default)]
struct HState { next: u16, sym: u8, flags: u8 } // flags: 1 emit, 2 accept, 4 fail
struct Huff { t: Vec<[HState; 16]> }
fn huff_build() -> Huff {
    let mut tree = vec![[-1i32; 2]; 1024];
    let mut sym = vec![-1i32; 1024];
    let mut nodes = 1usize;
    for s in 0..257 {
        let mut node = 0usize;
        for k in (0..HL[s] as u32).rev() {
            let bit = ((HC[s] >> k) & 1) as usize;
            if tree[node][bit] < 0 { tree[node][bit] = nodes as i32; nodes += 1; }
            node = tree[node][bit] as usize;
        }
        sym[node] = s as i32;
    }
    let mut id = vec![-1i32; 1024];
    let mut n = 0;
    for i in 0..nodes { if sym[i] < 0 { id[i] = n; n += 1; } }
    let mut depth = vec![0u32; 1024];
    let mut ones = vec![false; 1024];
    ones[0] = true;
    for i in 0..nodes {
        for b in 0..2 {
            let c = tree[i][b];
            if c >= 0 { depth[c as usize] = depth[i] + 1; ones[c as usize] = ones[i] && b == 1; }
        }
    }
    let mut t = vec![[HState::default(); 16]; n as usize];
    for i in 0..nodes {
        if sym[i] >= 0 { continue; }
        for nib in 0..16 {
            let mut node = i;
            let (mut flags, mut sy, mut fail) = (0u8, 0u8, false);
            for k in (0..4).rev() {
                let c = tree[node][(nib >> k) & 1];
                if c < 0 { fail = true; break; }
                node = c as usize;
                if sym[node] >= 0 {
                    if sym[node] == 256 { fail = true; break; }
                    sy = sym[node] as u8; flags |= 1; node = 0;
                }
            }
            let st = &mut t[id[i] as usize][nib];
            if fail { *st = HState { next: 0, sym: 0, flags: 4 }; continue; }
            *st = HState { next: id[node] as u16, sym: sy, flags: flags | if ones[node] && depth[node] < 8 { 2 } else { 0 } };
        }
    }
    Huff { t }
}
fn huff_dec(h: &Huff, out: &mut Vec<u8>, s: &[u8]) -> bool {
    let mut state = 0usize;
    let mut accept = true;
    for &c in s {
        let a = h.t[state][(c >> 4) as usize];
        if a.flags & 4 != 0 { return false; }
        if a.flags & 1 != 0 { out.push(a.sym); }
        let b = h.t[a.next as usize][(c & 15) as usize];
        if b.flags & 4 != 0 { return false; }
        if b.flags & 1 != 0 { out.push(b.sym); }
        state = b.next as usize;
        accept = b.flags & 2 != 0;
    }
    accept
}

// ---------------- HPACK tables ----------------
const SN: [&str; 61] = [":authority", ":method", ":method", ":path", ":path", ":scheme", ":scheme", ":status", ":status",
    ":status", ":status", ":status", ":status", ":status", "accept-charset", "accept-encoding", "accept-language",
    "accept-ranges", "accept", "access-control-allow-origin", "age", "allow", "authorization", "cache-control",
    "content-disposition", "content-encoding", "content-language", "content-length", "content-location", "content-range",
    "content-type", "cookie", "date", "etag", "expect", "expires", "from", "host", "if-match", "if-modified-since",
    "if-none-match", "if-range", "if-unmodified-since", "last-modified", "link", "location", "max-forwards",
    "proxy-authenticate", "proxy-authorization", "range", "referer", "refresh", "retry-after", "server", "set-cookie",
    "strict-transport-security", "transfer-encoding", "user-agent", "vary", "via", "www-authenticate"];
const SV: [&str; 16] = ["", "GET", "POST", "/", "/index.html", "http", "https", "200", "204", "206", "304", "400", "404",
    "500", "", "gzip, deflate"];
fn sval(i: usize) -> &'static [u8] { if i < 16 { SV[i].as_bytes() } else { b"" } }
fn fnv(s: &[u8]) -> u64 {
    let mut h: u64 = 1469598103934665603;
    for &b in s { h ^= b as u64; h = h.wrapping_mul(1099511628211); }
    h
}
fn pair_hash(nh: u64, vh: u64) -> u64 { (nh ^ vh.wrapping_mul(0x9e3779b97f4a7c15)).wrapping_mul(1099511628211) }

#[derive(Default, Clone)]
struct Entry { name: Vec<u8>, value: Vec<u8>, nh: u64, ph: u64, id: u64, nnext: u64, pnext: u64 }
struct Table { e: Vec<Entry>, inserted: u64, count: usize, size: usize, cap: usize, nb: [u64; 256], pb: [u64; 256] }
impl Table {
    fn new() -> Table { Table { e: vec![Entry::default(); 256], inserted: 0, count: 0, size: 0, cap: 4096, nb: [0; 256], pb: [0; 256] } }
    fn get(&self, d: usize) -> &Entry { &self.e[((self.inserted - d as u64) & 255) as usize] }
    fn evict(&mut self, target: usize) {
        while self.size > target && self.count > 0 {
            let slot = ((self.inserted - self.count as u64 + 1) & 255) as usize;
            let o = &mut self.e[slot];
            self.size -= o.name.len() + o.value.len() + 32;
            o.name = Vec::new(); o.value = Vec::new();
            self.count -= 1;
        }
    }
    fn insert(&mut self, n: &[u8], v: &[u8], nh: u64, vh: u64) {
        let sz = n.len() + v.len() + 32;
        if sz > self.cap { self.evict(0); return; }
        self.evict(self.cap - sz);
        self.inserted += 1;
        let id = self.inserted;
        let ph = pair_hash(nh, vh);
        let e = Entry { name: n.to_vec(), value: v.to_vec(), nh, ph, id, nnext: self.nb[(nh & 255) as usize], pnext: self.pb[(ph & 255) as usize] };
        self.nb[(nh & 255) as usize] = id;
        self.pb[(ph & 255) as usize] = id;
        self.e[(id & 255) as usize] = e;
        self.count += 1;
        self.size += sz;
    }
    fn live(&self, id: u64) -> Option<&Entry> {
        if id == 0 || id + self.count as u64 <= self.inserted { return None; }
        let e = &self.e[(id & 255) as usize];
        if e.id == id { Some(e) } else { None }
    }
}
struct Statics { nl: [usize; 61], nh: [u64; 61], vh: [u64; 61], first: [i32; 256] }
fn statics() -> Statics {
    let mut s = Statics { nl: [0; 61], nh: [0; 61], vh: [0; 61], first: [-1; 256] };
    for i in 0..61 { s.nl[i] = SN[i].len(); s.nh[i] = fnv(SN[i].as_bytes()); s.vh[i] = fnv(sval(i)); }
    for i in 0..61 {
        if i > 0 && s.nh[i] == s.nh[i - 1] { continue; }
        let mut b = (s.nh[i] & 255) as usize;
        while s.first[b] >= 0 { b = (b + 1) & 255; }
        s.first[b] = i as i32;
    }
    s
}
fn lookup(st: &Statics, t: &Table, n: &[u8], v: &[u8], nh: u64, vh: u64) -> (usize, usize) {
    let mut nx = 0usize;
    let mut b = (nh & 255) as usize;
    while st.first[b] >= 0 {
        let i = st.first[b] as usize;
        if st.nh[i] == nh && SN[i].as_bytes() == n {
            nx = i + 1;
            let mut j = i;
            while j < 61 && st.nh[j] == nh {
                if st.vh[j] == vh && sval(j) == v { return (j + 1, nx); }
                j += 1;
            }
            break;
        }
        b = (b + 1) & 255;
    }
    let ph = pair_hash(nh, vh);
    let mut e = t.live(t.pb[(ph & 255) as usize]);
    while let Some(x) = e {
        if x.ph == ph && x.name == n && x.value == v { return (62 + (t.inserted - x.id) as usize, nx); }
        e = t.live(x.pnext);
    }
    if nx == 0 {
        let mut e = t.live(t.nb[(nh & 255) as usize]);
        while let Some(x) = e {
            if x.nh == nh && x.name == n { return (0, 62 + (t.inserted - x.id) as usize); }
            e = t.live(x.nnext);
        }
    }
    (0, nx)
}
fn push_int(b: &mut Vec<u8>, flags: u8, n: u32, mut v: u64) {
    let mx = (1u64 << n) - 1;
    if v < mx { b.push(flags | v as u8); return; }
    b.push(flags | mx as u8);
    v -= mx;
    while v >= 128 { b.push((v & 127) as u8 | 128); v >>= 7; }
    b.push(v as u8);
}
fn push_str(b: &mut Vec<u8>, s: &[u8]) {
    let hl = huff_len(s);
    if hl < s.len() { push_int(b, 128, 7, hl as u64); huff_enc(b, s); } else { push_int(b, 0, 7, s.len() as u64); b.extend_from_slice(s); }
}
fn encode(st: &Statics, t: &mut Table, b: &mut Vec<u8>, fs: &[(&[u8], &[u8], bool)]) {
    for &(n, v, never) in fs {
        let (nh, vh) = (fnv(n), fnv(v));
        let (ex, nx) = lookup(st, t, n, v, nh, vh);
        if never {
            push_int(b, 16, 4, nx as u64); if nx == 0 { push_str(b, n); } push_str(b, v);
        } else if ex > 0 {
            push_int(b, 128, 7, ex as u64);
        } else if n.len() + v.len() + 32 > t.cap {
            push_int(b, 0, 4, nx as u64); if nx == 0 { push_str(b, n); } push_str(b, v);
        } else {
            push_int(b, 64, 6, nx as u64); if nx == 0 { push_str(b, n); } push_str(b, v);
            t.insert(n, v, nh, vh);
        }
    }
}
fn read_int(s: &[u8], p: &mut usize, n: u32) -> Option<u64> {
    let mx = (1u64 << n) - 1;
    let mut v = s[*p] as u64 & mx;
    *p += 1;
    if v < mx { return Some(v); }
    let mut sh = 0;
    for _ in 0..5 {
        if *p >= s.len() { return None; }
        let c = s[*p];
        *p += 1;
        v += ((c & 127) as u64) << sh;
        if v > 0x7fffffff { return None; }
        if c < 128 { return Some(v); }
        sh += 7;
    }
    None
}
fn read_str(h: &Huff, s: &[u8], p: &mut usize) -> Option<Vec<u8>> {
    if *p >= s.len() { return None; }
    let huff = s[*p] >= 128;
    let n = read_int(s, p, 7)? as usize;
    if n > s.len() - *p { return None; }
    let raw = &s[*p..*p + n];
    *p += n;
    if !huff { return Some(raw.to_vec()); }
    let mut out = Vec::with_capacity(n * 2);
    if huff_dec(h, &mut out, raw) { Some(out) } else { None }
}
fn decode(h: &Huff, t: &mut Table, s: &[u8], fields: &mut usize, bytes: &mut usize) -> bool {
    let mut p = 0;
    while p < s.len() {
        let c = s[p];
        if c >= 128 {
            let ix = match read_int(s, &mut p, 7) { Some(x) if x > 0 => x as usize, _ => return false };
            let (nl, vl) = if ix <= 61 { (SN[ix - 1].len(), sval(ix - 1).len()) } else {
                if ix - 62 >= t.count { return false; }
                let e = t.get(ix - 62); (e.name.len(), e.value.len())
            };
            *fields += 1; *bytes += nl + vl;
        } else if (32..64).contains(&c) {
            let v = match read_int(s, &mut p, 5) { Some(x) if x <= 4096 => x as usize, _ => return false };
            t.cap = v; t.evict(v);
        } else {
            let ix = match read_int(s, &mut p, if c >= 64 { 6 } else { 4 }) { Some(x) => x as usize, None => return false };
            let name: Vec<u8> = if ix == 0 { match read_str(h, s, &mut p) { Some(x) => x, None => return false } }
                else if ix <= 61 { SN[ix - 1].as_bytes().to_vec() }
                else { if ix - 62 >= t.count { return false; } t.get(ix - 62).name.clone() };
            let value = match read_str(h, s, &mut p) { Some(x) => x, None => return false };
            *fields += 1; *bytes += name.len() + value.len();
            if c >= 64 { t.insert(&name, &value, 0, 0); }
        }
    }
    true
}
fn hex8(o: &mut String, v: u32) { for i in (0..8).rev() { o.push(b"0123456789abcdef"[((v >> (i * 4)) & 15) as usize] as char); } }
fn run_hpack(out: Option<&str>) {
    let h = huff_build();
    let st = statics();
    let (mut enc, mut dec) = (Table::new(), Table::new());
    let (mut blocks, mut blk) = (Vec::new(), Vec::new());
    let (mut encb, mut fields, mut bytes) = (0usize, 0usize, 0usize);
    let t0 = Instant::now();
    for i in 0u32..50000 {
        let post = i & 3 == 0;
        let path = format!("/v1/users/{}/orders?page={}", i % 1000, i % 7);
        let mut auth = String::from("Bearer "); hex8(&mut auth, (i / 100).wrapping_mul(2654435761)); hex8(&mut auth, (i / 100).wrapping_mul(40503));
        let mut rid = String::new(); hex8(&mut rid, i.wrapping_mul(2246822519)); hex8(&mut rid, i.wrapping_mul(3266489917));
        let mut cookie = String::from("session="); hex8(&mut cookie, (i / 1000).wrapping_mul(668265263)); cookie.push_str("; theme=dark");
        let clen = format!("{}", 100 + i % 900);
        let fs: [(&[u8], &[u8], bool); 13] = [
            (b":method", if post { b"POST" } else { b"GET" }, false), (b":scheme", b"https", false),
            (b":authority", b"api.example.com", false), (b":path", path.as_bytes(), false),
            (b"user-agent", b"example-client/2.4.1 (linux; x86_64)", false), (b"accept", b"application/json", false),
            (b"accept-encoding", b"gzip, deflate, br", false), (b"accept-language", b"en-US,en;q=0.9", false),
            (b"authorization", auth.as_bytes(), true), (b"x-request-id", rid.as_bytes(), false), (b"cookie", cookie.as_bytes(), false),
            (b"content-type", b"application/json", false), (b"content-length", clen.as_bytes(), false)];
        blk.clear();
        encode(&st, &mut enc, &mut blk, &fs[..if post { 13 } else { 11 }]);
        encb += blk.len();
        if out.is_some() { blocks.extend_from_slice(&blk); }
        if !decode(&h, &mut dec, &blk, &mut fields, &mut bytes) { die("hpack decode failed"); }
    }
    let dt = t0.elapsed().as_nanos();
    match out {
        Some(p) => std::fs::write(p, &blocks).unwrap_or_else(|_| die("write")),
        None => println!("hpack 50000 {} {} {} ns={}", encb, fields, bytes, dt),
    }
}

// ---------------- HTTP/2 frames ----------------
fn be32(p: &[u8]) -> u32 { u32::from_be_bytes([p[0], p[1], p[2], p[3]]) }
fn frame_hdr(b: &mut Vec<u8>, len: u32, ty: u8, fl: u8, sid: u32) {
    b.extend_from_slice(&[(len >> 16) as u8, (len >> 8) as u8, len as u8, ty, fl]);
    b.extend_from_slice(&(sid & 0x7fffffff).to_be_bytes());
}
fn window_update(b: &mut Vec<u8>, sid: u32, inc: u32) { frame_hdr(b, 4, 8, 0, sid); b.extend_from_slice(&(inc & 0x7fffffff).to_be_bytes()); }
fn run_h2(input: &str, out: Option<&str>) {
    let s = std::fs::read(input).unwrap_or_else(|_| die("read input"));
    let (mut recv, mut pend, mut send) = ([65535i64; 256], [0i64; 256], [65535i64; 256]);
    let (mut crecv, mut cpend, mut csend) = (65535i64, 0i64, 65535i64);
    let (mut frames, mut emitted, mut data) = (0usize, 0usize, 0usize);
    let mut o: Vec<u8> = Vec::new();
    const RESP: [u8; 5] = [136, 15, 13, 1, b'0'];
    let t0 = Instant::now();
    let mut p = 0usize;
    while p < s.len() {
        if s.len() - p < 9 { die("truncated"); }
        let len = (s[p] as usize) << 16 | (s[p + 1] as usize) << 8 | s[p + 2] as usize;
        let (ty, fl, sid) = (s[p + 3], s[p + 4], be32(&s[p + 5..]) & 0x7fffffff);
        if len > 16384 { die("frame too large"); }
        if s.len() - p - 9 < len { die("truncated"); }
        let pl = &s[p + 9..p + 9 + len];
        match ty {
            0 => {
                if sid == 0 { die("DATA on stream 0"); }
                let mut dl = len;
                if fl & 8 != 0 { if len == 0 || pl[0] as usize >= len { die("bad padding"); } dl = len - 1 - pl[0] as usize; }
                let k = (sid >> 1) as usize;
                crecv -= len as i64; recv[k] -= len as i64;
                if crecv < 0 || recv[k] < 0 { die("flow control"); }
                cpend += len as i64; pend[k] += len as i64;
                if cpend >= 32768 { window_update(&mut o, 0, cpend as u32); crecv += cpend; cpend = 0; emitted += 1; }
                if pend[k] >= 32768 { window_update(&mut o, sid, pend[k] as u32); recv[k] += pend[k]; pend[k] = 0; emitted += 1; }
                data += dl;
            }
            1 => {
                if sid == 0 { die("HEADERS on stream 0"); }
                let hdr = (if fl & 8 != 0 { 1 } else { 0 }) + (if fl & 32 != 0 { 5 } else { 0 });
                if len < hdr { die("short HEADERS"); }
                let pad = if fl & 8 != 0 { pl[0] as usize } else { 0 };
                if hdr + pad > len { die("bad padding"); }
                frame_hdr(&mut o, 5, 1, 4, sid); o.extend_from_slice(&RESP); emitted += 1;
            }
            2 => if sid == 0 || len != 5 || (be32(pl) & 0x7fffffff) == sid { die("bad PRIORITY"); },
            3 => if sid == 0 || len != 4 { die("bad RST_STREAM"); },
            4 => {
                if sid != 0 { die("SETTINGS on a stream"); }
                if fl & 1 != 0 { if len != 0 { die("SETTINGS ACK with payload"); } }
                else {
                    if len % 6 != 0 { die("SETTINGS length"); }
                    for q in (0..len).step_by(6) {
                        let id = (pl[q] as u16) << 8 | pl[q + 1] as u16;
                        let v = be32(&pl[q + 2..]);
                        if (id == 2 && v > 1) || (id == 4 && v > 0x7fffffff) || (id == 5 && !(16384..=16777215).contains(&v)) { die("bad setting"); }
                    }
                    frame_hdr(&mut o, 0, 4, 1, 0); emitted += 1;
                }
            }
            6 => {
                if sid != 0 || len != 8 { die("bad PING"); }
                if fl & 1 == 0 { frame_hdr(&mut o, 8, 6, 1, 0); o.extend_from_slice(pl); emitted += 1; }
            }
            7 => if sid != 0 || len < 8 { die("bad GOAWAY"); },
            8 => {
                if len != 4 { die("bad WINDOW_UPDATE"); }
                let inc = (be32(pl) & 0x7fffffff) as i64;
                if inc == 0 { die("zero increment"); }
                if sid == 0 { csend += inc; if csend > 0x7fffffff { die("overflow"); } }
                else { let k = (sid >> 1) as usize; send[k] += inc; if send[k] > 0x7fffffff { die("overflow"); } }
            }
            9 => if sid == 0 { die("CONTINUATION on stream 0"); },
            _ => {}
        }
        frames += 1;
        p += 9 + len;
    }
    let dt = t0.elapsed().as_nanos();
    match out {
        Some(path) => std::fs::write(path, &o).unwrap_or_else(|_| die("write")),
        None => println!("h2 {} {} {} {} ns={}", frames, emitted, o.len(), data, dt),
    }
}

// ---------------- WebSocket ----------------
fn mask_copy(dst: &mut [u8], src: &[u8], key: [u8; 4]) {
    let k32 = u32::from_le_bytes(key) as u64;
    let k64 = k32 << 32 | k32;
    let n = src.len();
    let mut i = 0;
    while i + 8 <= n {
        let w = u64::from_le_bytes(src[i..i + 8].try_into().unwrap()) ^ k64;
        dst[i..i + 8].copy_from_slice(&w.to_le_bytes());
        i += 8;
    }
    while i < n { dst[i] = src[i] ^ key[i & 3]; i += 1; }
}
fn run_ws(input: &str, out: Option<&str>) {
    let inp = std::fs::read(input).unwrap_or_else(|_| die("read input"));
    if inp.len() != 67108864 { die("ws.bin must be 64 MiB"); }
    const F: usize = 1048576;
    const FL: usize = F + 14;
    let mut wire = vec![0u8; 64 * FL];
    let mut plain = vec![0u8; inp.len()];
    let t0 = Instant::now();
    for k in 0..64usize {
        let w = &mut wire[k * FL..(k + 1) * FL];
        let kv = (k as u32).wrapping_mul(2654435761).wrapping_add(12345);
        let key = kv.to_le_bytes();
        w[0] = 0x82; w[1] = 0xff;
        w[2..10].copy_from_slice(&(F as u64).to_be_bytes());
        w[10..14].copy_from_slice(&key);
        let (hdr, body) = w.split_at_mut(14);
        let _ = hdr;
        mask_copy(body, &inp[k * F..(k + 1) * F], key);
    }
    let mut off = 0usize;
    for k in 0..64usize {
        let w = &wire[k * FL..(k + 1) * FL];
        let (b0, b1) = (w[0], w[1]);
        if b0 & 0x70 != 0 || b0 & 0x0f != 2 || b0 & 0x80 == 0 || b1 & 0x80 == 0 { die("bad frame header"); }
        let l7 = (b1 & 127) as usize;
        let (len, hl) = if l7 < 126 { (l7, 2) } else if l7 == 126 {
            let v = (w[2] as usize) << 8 | w[3] as usize; if v < 126 { die("non-minimal"); } (v, 4)
        } else {
            let v = u64::from_be_bytes(w[2..10].try_into().unwrap());
            if v >> 63 != 0 { die("msb"); } if v < 65536 { die("non-minimal"); } if v > F as u64 { die("too big"); } (v as usize, 10)
        };
        let key = [w[hl], w[hl + 1], w[hl + 2], w[hl + 3]];
        mask_copy(&mut plain[off..off + len], &w[hl + 4..hl + 4 + len], key);
        off += len;
    }
    let ok = off == inp.len() && plain == inp;
    let dt = t0.elapsed().as_nanos();
    match out {
        Some(path) => std::fs::write(path, &wire).unwrap_or_else(|_| die("write")),
        None => println!("ws 64 {} {} {} ns={}", wire.len(), off, ok as u8, dt),
    }
}

fn main() {
    let a: Vec<String> = std::env::args().collect();
    if a.len() < 3 { die("usage: baseline hpack|h2frames|ws FILE|- [OUT]"); }
    let out = a.get(3).map(|s| s.as_str());
    match a[1].as_str() {
        "hpack" => run_hpack(out),
        "h2frames" => run_h2(&a[2], out),
        "ws" => run_ws(&a[2], out),
        _ => die("unknown workload"),
    }
    std::io::stdout().flush().ok();
}
