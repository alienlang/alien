//! Independent Rust references using only the standard library.
use std::cmp::Reverse;
use std::collections::{BinaryHeap, HashMap};
use std::net::IpAddr;

const NIL: u32 = u32::MAX;
#[derive(Clone, Copy)]
struct Edge { u: usize, v: usize, w: u32 }
#[derive(Clone, Copy)]
struct Arc { v: usize, w: u32 }
struct Csr { off: Vec<usize>, arcs: Vec<Arc> }
impl Csr {
    fn new(n: usize, edges: &[Edge], dag: bool) -> Self {
        let mut off = vec![0; n + 1];
        for e in edges { if !dag || e.u < e.v { off[e.u + 1] += 1; } }
        for i in 0..n { off[i + 1] += off[i]; }
        let mut next = off.clone();
        let mut arcs = vec![Arc { v: 0, w: 0 }; off[n]];
        for e in edges {
            if !dag || e.u < e.v { arcs[next[e.u]] = Arc { v: e.v, w: e.w }; next[e.u] += 1; }
        }
        Self { off, arcs }
    }
    fn row(&self, u: usize) -> &[Arc] { &self.arcs[self.off[u]..self.off[u + 1]] }
}
fn words(a: impl IntoIterator<Item = u32>) -> Vec<u8> { a.into_iter().flat_map(u32::to_le_bytes).collect() }
fn paths(n: usize, g: &Csr, weighted: bool) -> Vec<u8> {
    let (mut d, mut p) = (vec![NIL; n], vec![NIL; n]); d[0] = 0;
    if weighted {
        let mut q = BinaryHeap::from([Reverse((0, 0))]);
        while let Some(Reverse((dist, u))) = q.pop() {
            if d[u] != dist { continue; }
            for &Arc {v, w} in g.row(u) {
                if dist + w < d[v] { d[v] = dist + w; p[v] = u as u32; q.push(Reverse((d[v], v))); }
            }
        }
    } else {
        let mut q = Vec::with_capacity(n); q.push(0);
        let mut i = 0;
        while i < q.len() {
            let u = q[i]; i += 1;
            for &Arc {v, ..} in g.row(u) {
                if d[v] == NIL { d[v] = d[u] + 1; p[v] = u as u32; q.push(v); }
            }
        }
    }
    words(d.into_iter().chain(p))
}
fn tarjan(n: usize, g: &Csr) -> Vec<u8> {
    let (mut seen, mut low, mut id) = (vec![NIL; n], vec![0; n], vec![NIL; n]);
    let mut active = Vec::with_capacity(n);
    let mut frames = Vec::with_capacity(n);
    let mut clock = 0;
    for start in 0..n {
        if seen[start] != NIL { continue; }
        seen[start] = clock; low[start] = clock; clock += 1;
        active.push(start); frames.push((start, g.off[start]));
        while let Some((u, i)) = frames.last_mut() {
            let vtx = *u;
            if *i < g.off[vtx+1] {
                let v = g.arcs[*i].v; *i += 1;
                if seen[v] == NIL { seen[v] = clock; low[v] = clock; clock += 1; active.push(v); frames.push((v, g.off[v])); }
                else if id[v] == NIL { low[vtx] = low[vtx].min(seen[v]); }
            } else {
                frames.pop();
                if let Some(&(p, _)) = frames.last() { low[p] = low[p].min(low[vtx]); }
                if low[vtx] == seen[vtx] {
                    let mut j = active.len() - 1; let mut lo = active[j];
                    while active[j] != vtx { j -= 1; lo = lo.min(active[j]); }
                    for v in active.drain(j..) { id[v] = lo as u32; }
                }
            }
        }
    }
    words(id)
}
fn topo(n: usize, g: &Csr) -> Vec<u8> {
    let mut d = vec![0; n];
    for e in &g.arcs { d[e.v] += 1; }
    let mut h: BinaryHeap<_> = d.iter().enumerate().filter(|&(_, &x)| x == 0).map(|(u, _)| Reverse(u)).collect();
    let mut order = Vec::with_capacity(n);
    while let Some(Reverse(u)) = h.pop() {
        order.push(u as u32);
        for e in g.row(u) { d[e.v] -= 1; if d[e.v] == 0 { h.push(Reverse(e.v)); } }
    }
    assert_eq!(order.len(), n); words(order)
}
fn mst(n: usize, mut es: Vec<Edge>) -> Vec<u8> {
    es.sort_unstable_by_key(|e| e.w);
    let (mut p, mut size) = ((0..n).collect::<Vec<_>>(), vec![1; n]);
    fn root(p: &mut [usize], mut a: usize) -> usize {
        while p[a] != a { p[a] = p[p[a]]; a = p[a]; } a
    }
    let (mut total, mut count) = (0, n as u32);
    for Edge {u, v, w} in es {
        let (mut a, mut b) = (root(&mut p, u), root(&mut p, v));
        if a == b { continue; }
        if size[a] < size[b] { std::mem::swap(&mut a, &mut b); }
        p[b] = a; size[a] += size[b]; total += w; count -= 1;
        if count == 1 { break; }
    }
    words([total, count])
}
fn flow(n: usize, es: &[Edge]) -> Vec<u8> {
    let mut rows = vec![Vec::new(); n]; let mut a = Vec::with_capacity(es.len() * 2);
    for &Edge {u, v, w} in es {
        rows[u].push(a.len()); rows[v].push(a.len() + 1); a.extend([Arc {v, w}, Arc {v:u, w:0}]);
    }
    let (mut lev, mut cur, mut q, mut path) = (vec![-1; n], vec![0; n], Vec::with_capacity(n), Vec::with_capacity(n));
    let mut total = 0;
    loop {
        lev.fill(-1); lev[0] = 0; q.clear(); q.push(0);
        let mut i = 0;
        while i < q.len() {
            let u = q[i]; i += 1;
            for &j in &rows[u] {
                let Arc {v, w} = a[j];
                if lev[v] < 0 && w > 0 { lev[v] = lev[u] + 1; q.push(v); }
            }
        }
        if lev[n - 1] < 0 { return words([total]); }
        cur.fill(0);
        let mut u = 0;
        loop {
            if u == n - 1 {
                let f = path.iter().map(|&j: &usize| a[j].w).min().unwrap();
                for j in path.drain(..) { a[j].w -= f; a[j ^ 1].w += f; }
                total += f; u = 0;
            } else if cur[u] == rows[u].len() {
                lev[u] = -1;
                let Some(j) = path.pop() else { break; };
                u = a[j ^ 1].v; cur[u] += 1;
            } else {
                let j = rows[u][cur[u]]; let Arc {v, w} = a[j];
                if lev[v] == lev[u] + 1 && w > 0 { path.push(j); u = v; }
                else { cur[u] += 1; }
            }
        }
    }
}
fn graph(work: &str, raw: &[u8]) -> Vec<u8> {
    let lane = |s: &[u8]| u32::from_le_bytes(s[..4].try_into().unwrap());
    let n = lane(raw) as usize;
    let es: Vec<_> = raw[4..].chunks_exact(12).map(|e| Edge {u:lane(e) as usize, v:lane(&e[4..]) as usize, w:lane(&e[8..])}).collect();
    match work {
        "mst" => mst(n, es), "flow" => flow(n, &es), "scc" => tarjan(n, &Csr::new(n, &es, false)),
        "topo" => topo(n, &Csr::new(n, &es, true)), _ => paths(n, &Csr::new(n, &es, false), work == "dijkstra"),
    }
}

fn mask(x: u128, w: u32, p: u32) -> u128 { if p == 0 { 0 } else { x >> (w - p) << (w - p) } }
fn addr(s: &str) -> (u32, u128) {
    match s.parse::<IpAddr>().unwrap() { IpAddr::V4(x) => (32, u32::from(x).into()), IpAddr::V6(x) => (128, x.into()) }
}
fn prefix(s: &str) -> (u32, u128, u32) {
    let (a, p) = s.split_once('/').unwrap(); let (w, x) = addr(a); let p = p.parse().unwrap(); (w, mask(x, w, p), p)
}
fn address_out(out: &mut Vec<u8>, w: u32, x: u128) {
    out.extend(w.to_le_bytes());
    if w == 32 { out.extend((x as u32).to_le_bytes()); out.extend([0; 12]); }
    else { for shift in [96, 64, 32, 0] { out.extend(((x >> shift) as u32).to_le_bytes()); } }
}
fn cidr(s: &str) -> Vec<u8> {
    let (r, qs) = s.split_once("\n\n").unwrap();
    let mut nets: Vec<_> = r.lines().map(prefix).collect();
    let mut table = HashMap::new(); let mut lengths = [vec![], vec![]];
    for (i, &(w, x, p)) in nets.iter().enumerate() {
        table.insert((w, x, p), i as u32 + 1); lengths[(w == 128) as usize].push(p);
    }
    for k in &mut lengths { k.sort_unstable_by_key(|&p| Reverse(p)); k.dedup(); }
    nets.sort_unstable();
    let mut compact = Vec::new();
    for (w, mut x, mut p) in nets {
        let mut keep = true;
        while let Some(&(u, y, k)) = compact.last() {
            if u != w { break; }
            if k <= p && mask(x, w, k) == y { keep = false; break; }
            if k != p || p == 0 || mask(x, w, p - 1) != mask(y, w, p - 1) { break; }
            compact.pop(); p -= 1; x = mask(x, w, p);
        }
        if keep { compact.push((w, x, p)); }
    }
    let mut out = Vec::with_capacity(10400200);
    out.extend((compact.len() as u32).to_le_bytes());
    for (w, x, p) in compact { address_out(&mut out, w, x); out.extend(p.to_le_bytes()); }
    let probes = [prefix("10.32.0.0/16"), prefix("2001:db8::/40")];
    for line in qs.lines() {
        let (w, ip) = addr(line.split_once('/').unwrap().0); let (_, x, p) = prefix(line);
        let f = (w == 128) as usize;
        let hit = lengths[f].iter().find_map(|&k| table.get(&(w, mask(ip, w, k), k))).copied().unwrap_or(0);
        let (_, y, k) = probes[f]; let pmin = p.min(k);
        address_out(&mut out, w, ip); address_out(&mut out, w, x); out.extend(p.to_le_bytes()); out.extend(hit.to_le_bytes());
        out.extend(u32::from(mask(x, w, pmin) == mask(y, w, pmin)).to_le_bytes());
    }
    out
}

fn hex(b: u8) -> u8 { if b.is_ascii_digit() { b - b'0' } else { b.to_ascii_lowercase() - b'a' + 10 } }
fn pct(out: &mut String, x: u8) {
    const H: &[u8] = b"0123456789ABCDEF";
    out.push('%'); out.push(H[(x >> 4) as usize] as char); out.push(H[(x & 15) as usize] as char);
}
fn normal(s: &str) -> String {
    let mut out = String::with_capacity(s.len()); let mut it = s.bytes();
    while let Some(x) = it.next() {
        if x == b'%' {
            let x = 16 * hex(it.next().unwrap()) + hex(it.next().unwrap());
            if x.is_ascii_alphanumeric() || b"-._~".contains(&x) { out.push(x as char); } else { pct(&mut out, x); }
        } else { out.push(x as char); }
    }
    out
}
fn dots(s: &str) -> String {
    assert!(s.starts_with('/'));
    let mut dst = Vec::new();
    for x in s[1..].split('/') { match x { "." => {}, ".." => { dst.pop(); }, _ => dst.push(x) } }
    let mut out = String::from("/"); out.push_str(&dst.join("/")); out
}
fn query(q: &str, out: &mut String) {
    let mut it = q.bytes();
    while let Some(x) = it.next() {
        if x == b'&' || x == b'=' { out.push(x as char); continue; }
        let b = match x { b'%' => 16 * hex(it.next().unwrap()) + hex(it.next().unwrap()), b'+' => b' ', _ => x };
        if b == b' ' { out.push('+'); }
        else if b.is_ascii_alphanumeric() || b"-._*".contains(&b) { out.push(b as char); }
        else { pct(out, b); }
    }
}
fn uri(raw: &str) -> Vec<u8> {
    let mut out = String::with_capacity(raw.len() * 2);
    for line in raw.lines() {
        let (base, r) = line.split_once('\t').unwrap();
        let (scheme, rest) = base.split_once("://").unwrap();
        let i = rest.find('/').unwrap(); let host = rest[..i].to_ascii_lowercase();
        let origin = format!("{}://{}", scheme.to_ascii_lowercase(), host.strip_suffix(":443").unwrap_or(&host));
        let (path, rest) = rest[i..].split_once('?').unwrap(); let path = dots(&normal(path));
        let (q, frag) = rest.split_once('#').unwrap();
        out.push_str(&origin); out.push_str(&path); out.push('?'); out.push_str(&normal(q)); out.push('#'); out.push_str(&normal(frag));
        out.push('\t'); out.push_str(&origin);
        if r.starts_with('?') { out.push_str(&path); out.push_str(r); }
        else {
            let slash = r.find(['?', '#']).unwrap_or(r.len()); let (p, tail) = r.split_at(slash);
            if p.starts_with('/') { out.push_str(&dots(p)); }
            else { let base = &path[..=path.rfind('/').unwrap()]; out.push_str(&dots(&format!("{base}{p}"))); }
            out.push_str(tail);
        }
        out.push('\t'); query(q, &mut out); out.push('\n');
    }
    out.into_bytes()
}
fn main() {
    let args: Vec<_> = std::env::args().collect(); let raw = std::fs::read(&args[2]).unwrap();
    let out = match args[1].as_str() {
        "uri" => uri(std::str::from_utf8(&raw).unwrap()), "cidr" => cidr(std::str::from_utf8(&raw).unwrap()), w => graph(w, &raw),
    };
    if let Some(p) = args.get(3) { std::fs::write(p, &out).unwrap(); }
    println!("{} {}", out.len(), out[out.len() / 2]);
}
