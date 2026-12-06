// bench/datalog/datalog_rs.rs -- Rust -O indexed semi-naive Datalog baseline.
// Exact same open-addressing hash-set + incremental linked-bucket hash indexes as Alien & C.
use std::env;
use std::fs::{self, File};
use std::io::{BufWriter, Write};
use std::time::Instant;

#[inline(always)]
fn hash1(a: i32) -> usize {
    let h = ((a.wrapping_add(1) as u32) as u64).wrapping_mul(2654435761);
    ((h ^ (h >> 16)) & 0x3FFF_FFFF) as usize
}

#[inline(always)]
fn hash2(a: i32, b: i32) -> usize {
    let h0 = ((a.wrapping_add(1) as u32) as u64).wrapping_mul(2654435761);
    let h1 = ((b.wrapping_add(1) as u32) as u64).wrapping_mul(2246822519);
    let h = h0 ^ h1 ^ (h0 >> 15);
    ((h ^ (h >> 16)) & 0x3FFF_FFFF) as usize
}

fn next_pow2(n: usize) -> usize {
    let mut p = 64usize;
    while p < n { p <<= 1; }
    p
}

struct Rel2 {
    data: Vec<(i32, i32)>,
    ht: Vec<u32>,
    mask: usize,
}

impl Rel2 {
    fn new(cap: usize) -> Self {
        let hcap = next_pow2(cap.max(64) * 2);
        Self { data: Vec::with_capacity(cap.max(64)), ht: vec![0; hcap], mask: hcap - 1 }
    }

    fn rehash(&mut self, new_hcap: usize) {
        let mut nht = vec![0u32; new_hcap];
        let mask = new_hcap - 1;
        for (i, &(a, b)) in self.data.iter().enumerate() {
            let mut slot = hash2(a, b) & mask;
            while nht[slot] != 0 { slot = (slot + 1) & mask; }
            nht[slot] = (i + 1) as u32;
        }
        self.ht = nht;
        self.mask = mask;
    }

    #[inline(always)]
    fn contains(&self, a: i32, b: i32) -> bool {
        if self.data.is_empty() { return false; }
        let mask = self.mask;
        let mut slot = hash2(a, b) & mask;
        loop {
            let ent = self.ht[slot];
            if ent == 0 { return false; }
            if self.data[(ent - 1) as usize] == (a, b) { return true; }
            slot = (slot + 1) & mask;
        }
    }

    #[inline(always)]
    fn insert(&mut self, a: i32, b: i32) -> bool {
        let mask = self.mask;
        let mut slot = hash2(a, b) & mask;
        loop {
            let ent = self.ht[slot];
            if ent == 0 { break; }
            if self.data[(ent - 1) as usize] == (a, b) { return false; }
            slot = (slot + 1) & mask;
        }
        self.data.push((a, b));
        if self.data.len() * 10 >= (self.mask + 1) * 6 {
            self.rehash((self.mask + 1) * 2);
        } else {
            self.ht[slot] = self.data.len() as u32;
        }
        true
    }
}

struct Rel1 {
    data: Vec<i32>,
    ht: Vec<u32>,
    mask: usize,
}

impl Rel1 {
    fn new(cap: usize) -> Self {
        let hcap = next_pow2(cap.max(64) * 2);
        Self { data: Vec::with_capacity(cap.max(64)), ht: vec![0; hcap], mask: hcap - 1 }
    }

    fn rehash(&mut self, new_hcap: usize) {
        let mut nht = vec![0u32; new_hcap];
        let mask = new_hcap - 1;
        for (i, &a) in self.data.iter().enumerate() {
            let mut slot = hash1(a) & mask;
            while nht[slot] != 0 { slot = (slot + 1) & mask; }
            nht[slot] = (i + 1) as u32;
        }
        self.ht = nht;
        self.mask = mask;
    }

    #[inline(always)]
    fn contains(&self, a: i32) -> bool {
        if self.data.is_empty() { return false; }
        let mask = self.mask;
        let mut slot = hash1(a) & mask;
        loop {
            let ent = self.ht[slot];
            if ent == 0 { return false; }
            if self.data[(ent - 1) as usize] == a { return true; }
            slot = (slot + 1) & mask;
        }
    }

    #[inline(always)]
    fn insert(&mut self, a: i32) -> bool {
        let mask = self.mask;
        let mut slot = hash1(a) & mask;
        loop {
            let ent = self.ht[slot];
            if ent == 0 { break; }
            if self.data[(ent - 1) as usize] == a { return false; }
            slot = (slot + 1) & mask;
        }
        self.data.push(a);
        if self.data.len() * 10 >= (self.mask + 1) * 6 {
            self.rehash((self.mask + 1) * 2);
        } else {
            self.ht[slot] = self.data.len() as u32;
        }
        true
    }
}

struct Idx2 {
    heads: Vec<i32>,
    mask: usize,
    next: Vec<i32>,
    indexed: usize,
    col: usize,
}

impl Idx2 {
    fn new(col: usize) -> Self {
        Self { heads: Vec::new(), mask: 0, next: Vec::new(), indexed: 0, col }
    }

    fn sync(&mut self, r: &Rel2) {
        if r.data.is_empty() || self.indexed >= r.data.len() { return; }
        let rehash = self.heads.is_empty() || r.data.len() > self.mask + 1;
        if r.data.len() > self.next.len() {
            self.next.resize(next_pow2(r.data.len()), -1);
        }
        if rehash {
            let hcap = next_pow2(r.data.len() * 2);
            self.heads = vec![-1i32; hcap];
            self.mask = hcap - 1;
            self.indexed = 0;
        }
        let mask = self.mask;
        for row in self.indexed..r.data.len() {
            let k = if self.col == 0 { r.data[row].0 } else { r.data[row].1 };
            let b = hash1(k) & mask;
            self.next[row] = self.heads[b];
            self.heads[b] = row as i32;
        }
        self.indexed = r.data.len();
    }
}

struct Row { pred: String, a: i32, b: i32 }

fn load_fixture(path: &str) -> Vec<Row> {
    let txt = fs::read_to_string(path).expect("read fixture");
    let mut rows = Vec::new();
    for line in txt.lines() {
        let mut it = line.split_whitespace();
        if let Some(p) = it.next() {
            if let Some(sa) = it.next() {
                let a: i32 = sa.parse().unwrap();
                let b: i32 = it.next().map(|s| s.parse().unwrap()).unwrap_or(0);
                rows.push(Row { pred: p.to_string(), a, b });
            }
        }
    }
    rows
}

fn run_tc(rows: &[Row], vout: Option<&str>) -> usize {
    let mut edge = Rel2::new(2048);
    let mut tc = Rel2::new(16384);
    let mut edge_c0 = Idx2::new(0);
    for r in rows {
        if r.pred == "edge" { edge.insert(r.a, r.b); tc.insert(r.a, r.b); }
    }
    edge_c0.sync(&edge);
    let mut dstart = 0usize;
    while dstart < tc.data.len() {
        let mut nd = Rel2::new(1024);
        let dend = tc.data.len();
        let mask = edge_c0.mask;
        for r0 in dstart..dend {
            let (x, z) = tc.data[r0];
            let mut er = edge_c0.heads[hash1(z) & mask];
            while er >= 0 {
                let idx = er as usize;
                if edge.data[idx].0 == z {
                    let y = edge.data[idx].1;
                    if !tc.contains(x, y) { nd.insert(x, y); }
                }
                er = edge_c0.next[idx];
            }
        }
        dstart = dend;
        for &(a, b) in &nd.data { tc.insert(a, b); }
    }
    if let Some(vp) = vout {
        tc.data.sort_unstable();
        let mut w = BufWriter::new(File::create(vp).unwrap());
        for &(a, b) in &tc.data { writeln!(w, "tc {} {}", a, b).unwrap(); }
    }
    tc.data.len()
}

fn run_andersen(rows: &[Row], vout: Option<&str>) -> usize {
    let mut load_r = Rel2::new(256);
    let mut store_r = Rel2::new(256);
    let mut pts = Rel2::new(16384);
    let mut assign = Rel2::new(8192);
    let mut load_c1 = Idx2::new(1);
    let mut store_c0 = Idx2::new(0);
    let mut pts_c0 = Idx2::new(0);
    let mut assign_c1 = Idx2::new(1);
    for r in rows {
        match r.pred.as_str() {
            "alloc" => { pts.insert(r.a, r.b); }
            "base_assign" => { assign.insert(r.a, r.b); }
            "load" => { load_r.insert(r.a, r.b); }
            "store" => { store_r.insert(r.a, r.b); }
            _ => {}
        }
    }
    load_c1.sync(&load_r);
    store_c0.sync(&store_r);
    let (mut d_pts, mut d_asg) = (0usize, 0usize);
    while d_pts < pts.data.len() || d_asg < assign.data.len() {
        pts_c0.sync(&pts);
        assign_c1.sync(&assign);
        let mut nd_pts = Rel2::new(1024);
        let mut nd_asg = Rel2::new(1024);
        let (e_pts, e_asg) = (pts.data.len(), assign.data.len());
        if d_asg < e_asg && !pts.data.is_empty() {
            let m = pts_c0.mask;
            for r0 in d_asg..e_asg {
                let (x, y) = assign.data[r0];
                let mut r1 = pts_c0.heads[hash1(y) & m];
                while r1 >= 0 {
                    let i1 = r1 as usize;
                    if pts.data[i1].0 == y {
                        let h = pts.data[i1].1;
                        if !pts.contains(x, h) { nd_pts.insert(x, h); }
                    }
                    r1 = pts_c0.next[i1];
                }
            }
        }
        if d_pts < e_pts && d_asg > 0 {
            let m = assign_c1.mask;
            for r0 in d_pts..e_pts {
                let (y, h) = pts.data[r0];
                let mut r1 = assign_c1.heads[hash1(y) & m];
                while r1 >= 0 {
                    let i1 = r1 as usize;
                    if i1 < d_asg && assign.data[i1].1 == y {
                        let x = assign.data[i1].0;
                        if !pts.contains(x, h) { nd_pts.insert(x, h); }
                    }
                    r1 = assign_c1.next[i1];
                }
            }
        }
        if d_pts < e_pts && !load_r.data.is_empty() {
            let m = load_c1.mask;
            for r0 in d_pts..e_pts {
                let (y, z) = pts.data[r0];
                let mut r1 = load_c1.heads[hash1(y) & m];
                while r1 >= 0 {
                    let i1 = r1 as usize;
                    if load_r.data[i1].1 == y {
                        let x = load_r.data[i1].0;
                        if !assign.contains(x, z) { nd_asg.insert(x, z); }
                    }
                    r1 = load_c1.next[i1];
                }
            }
        }
        if d_pts < e_pts && !store_r.data.is_empty() {
            let m = store_c0.mask;
            for r0 in d_pts..e_pts {
                let (x, z) = pts.data[r0];
                let mut r1 = store_c0.heads[hash1(x) & m];
                while r1 >= 0 {
                    let i1 = r1 as usize;
                    if store_r.data[i1].0 == x {
                        let y = store_r.data[i1].1;
                        if !assign.contains(z, y) { nd_asg.insert(z, y); }
                    }
                    r1 = store_c0.next[i1];
                }
            }
        }
        d_pts = e_pts;
        d_asg = e_asg;
        for &(a, b) in &nd_pts.data { pts.insert(a, b); }
        for &(a, b) in &nd_asg.data { assign.insert(a, b); }
    }
    if let Some(vp) = vout {
        assign.data.sort_unstable();
        pts.data.sort_unstable();
        let mut w = BufWriter::new(File::create(vp).unwrap());
        for &(a, b) in &assign.data { writeln!(w, "assign {} {}", a, b).unwrap(); }
        for &(a, b) in &pts.data { writeln!(w, "pts {} {}", a, b).unwrap(); }
    }
    pts.data.len() + assign.data.len()
}

fn run_sg(rows: &[Row], vout: Option<&str>) -> usize {
    let mut up = Rel2::new(2048);
    let mut down = Rel2::new(2048);
    let mut sg = Rel2::new(16384);
    let mut sg_unreach = Rel2::new(8192);
    let mut node = Rel1::new(1024);
    let mut reach = Rel1::new(512);
    let mut unreach = Rel1::new(512);
    let mut up_c1 = Idx2::new(1);
    let mut up_c0 = Idx2::new(0);
    let mut down_c0 = Idx2::new(0);
    for r in rows {
        match r.pred.as_str() {
            "up" => { up.insert(r.a, r.b); }
            "down" => { down.insert(r.a, r.b); }
            "flat" => { sg.insert(r.a, r.b); }
            "node" => { node.insert(r.a); }
            "root" => { reach.insert(r.a); }
            _ => {}
        }
    }
    up_c1.sync(&up);
    up_c0.sync(&up);
    down_c0.sync(&down);

    let mut d_sg = 0usize;
    while d_sg < sg.data.len() {
        let mut nd = Rel2::new(1024);
        let e_sg = sg.data.len();
        let (m_up, m_dn) = (up_c1.mask, down_c0.mask);
        for r0 in d_sg..e_sg {
            let (a, b) = sg.data[r0];
            let mut ru = up_c1.heads[hash1(a) & m_up];
            while ru >= 0 {
                let iu = ru as usize;
                if up.data[iu].1 == a {
                    let x = up.data[iu].0;
                    let mut rd = down_c0.heads[hash1(b) & m_dn];
                    while rd >= 0 {
                        let id = rd as usize;
                        if down.data[id].0 == b {
                            let y = down.data[id].1;
                            if !sg.contains(x, y) { nd.insert(x, y); }
                        }
                        rd = down_c0.next[id];
                    }
                }
                ru = up_c1.next[iu];
            }
        }
        d_sg = e_sg;
        for &(a, b) in &nd.data { sg.insert(a, b); }
    }

    let mut d_r = 0usize;
    while d_r < reach.data.len() {
        let mut nd = Rel1::new(128);
        let e_r = reach.data.len();
        let m_up = up_c0.mask;
        for i in d_r..e_r {
            let x = reach.data[i];
            let mut ru = up_c0.heads[hash1(x) & m_up];
            while ru >= 0 {
                let iu = ru as usize;
                if up.data[iu].0 == x {
                    let y = up.data[iu].1;
                    if !reach.contains(y) { nd.insert(y); }
                }
                ru = up_c0.next[iu];
            }
        }
        d_r = e_r;
        for &v in &nd.data { reach.insert(v); }
    }

    for &x in &node.data {
        if !reach.contains(x) { unreach.insert(x); }
    }
    for &(x, y) in &sg.data {
        if x != y && !reach.contains(x) && !reach.contains(y) {
            sg_unreach.insert(x, y);
        }
    }
    if let Some(vp) = vout {
        sg.data.sort_unstable();
        sg_unreach.data.sort_unstable();
        unreach.data.sort_unstable();
        let mut w = BufWriter::new(File::create(vp).unwrap());
        for &(a, b) in &sg.data { writeln!(w, "sg {} {}", a, b).unwrap(); }
        for &(a, b) in &sg_unreach.data { writeln!(w, "sg_unreach {} {}", a, b).unwrap(); }
        for &a in &unreach.data { writeln!(w, "unreachable {}", a).unwrap(); }
    }
    sg.data.len() + sg_unreach.data.len() + unreach.data.len()
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 4 {
        eprintln!("usage: datalog_rs <tc|andersen|sg> <dir> <reps> [vout]");
        std::process::exit(1);
    }
    let wl = &args[1];
    let dir = &args[2];
    let reps: usize = args[3].parse().unwrap_or(1).max(1);
    let vout = args.get(4).map(|s| s.as_str());
    let rows = load_fixture(&format!("{}/{}.dat", dir, wl));

    let t0 = Instant::now();
    let mut tups = 0usize;
    for r in 0..reps {
        let vo = if r + 1 == reps { vout } else { None };
        tups = match wl.as_str() {
            "tc" => run_tc(&rows, vo),
            "andersen" => run_andersen(&rows, vo),
            _ => run_sg(&rows, vo),
        };
    }
    let dt_ns = t0.elapsed().as_nanos() / (reps as u128);
    println!("RESULT workload={} tuples={} kernel_ns={}", wl, tups, dt_ns);
}
