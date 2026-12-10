// Rust std-only comparator (-O): RFC 4180 CSV parse/agg/encode, Hinnant RFC 3339 datetime, and general lazy-DFA regex.
use std::collections::{BTreeMap, HashMap};
use std::fmt::Write as FmtWrite;
use std::{env, fs};

/* --- Minimal general Thompson NFA + Lazy DFA + PikeVM regex engine (O(N) ReDoS-immune) --- */

#[derive(Clone)]
enum Inst {
    Byte(u8, usize),
    Class([u8; 256], usize),
    Split(usize, usize),
    Jmp(usize),
    Save(usize, usize),
    Match,
}

#[derive(Clone)]
enum Ast {
    Lit(u8),
    Cls([u8; 256]),
    Cat(Vec<Ast>),
    Alt(Vec<Ast>),
    Grp(usize, Box<Ast>),
    Rep(Box<Ast>, usize, Option<usize>),
}

struct Parser<'a> {
    s: &'a [u8],
    i: usize,
    ng: usize,
}

impl<'a> Parser<'a> {
    fn parse_alt(&mut self) -> Ast {
        let mut alts = vec![self.parse_cat()];
        while self.i < self.s.len() && self.s[self.i] == b'|' {
            self.i += 1;
            alts.push(self.parse_cat());
        }
        if alts.len() == 1 { alts.pop().unwrap() } else { Ast::Alt(alts) }
    }

    fn parse_cat(&mut self) -> Ast {
        let mut items = Vec::new();
        while self.i < self.s.len() && self.s[self.i] != b'|' && self.s[self.i] != b')' {
            let mut atom = self.parse_atom();
            while self.i < self.s.len() {
                match self.s[self.i] {
                    b'*' => { self.i += 1; atom = Ast::Rep(Box::new(atom), 0, None); }
                    b'+' => { self.i += 1; atom = Ast::Rep(Box::new(atom), 1, None); }
                    b'?' => { self.i += 1; atom = Ast::Rep(Box::new(atom), 0, Some(1)); }
                    b'{' => {
                        self.i += 1;
                        let lo = self.parse_num();
                        let hi = if self.s[self.i] == b',' {
                            self.i += 1;
                            if self.s[self.i] == b'}' { None } else { Some(self.parse_num()) }
                        } else {
                            Some(lo)
                        };
                        assert_eq!(self.s[self.i], b'}');
                        self.i += 1;
                        atom = Ast::Rep(Box::new(atom), lo, hi);
                    }
                    _ => break,
                }
            }
            items.push(atom);
        }
        if items.len() == 1 { items.pop().unwrap() } else { Ast::Cat(items) }
    }

    fn parse_num(&mut self) -> usize {
        let mut v = 0;
        while self.i < self.s.len() && self.s[self.i].is_ascii_digit() {
            v = v * 10 + (self.s[self.i] - b'0') as usize;
            self.i += 1;
        }
        v
    }

    fn parse_atom(&mut self) -> Ast {
        match self.s[self.i] {
            b'(' => {
                self.i += 1;
                self.ng += 1;
                let g = self.ng;
                let inner = self.parse_alt();
                assert_eq!(self.s[self.i], b')');
                self.i += 1;
                Ast::Grp(g, Box::new(inner))
            }
            b'[' => {
                self.i += 1;
                let mut tab = [0u8; 256];
                while self.i < self.s.len() && self.s[self.i] != b']' {
                    let lo = self.s[self.i];
                    self.i += 1;
                    if self.i + 1 < self.s.len() && self.s[self.i] == b'-' && self.s[self.i + 1] != b']' {
                        let hi = self.s[self.i + 1];
                        self.i += 2;
                        for c in lo..=hi { tab[c as usize] = 1; }
                    } else {
                        tab[lo as usize] = 1;
                    }
                }
                assert_eq!(self.s[self.i], b']');
                self.i += 1;
                Ast::Cls(tab)
            }
            b'\\' => {
                self.i += 1;
                let c = self.s[self.i];
                self.i += 1;
                Ast::Lit(c)
            }
            c => { self.i += 1; Ast::Lit(c) }
        }
    }
}

fn emit(ast: &Ast, code: &mut Vec<Inst>) {
    match ast {
        Ast::Lit(c) => { let nx = code.len() + 1; code.push(Inst::Byte(*c, nx)); }
        Ast::Cls(t) => { let nx = code.len() + 1; code.push(Inst::Class(*t, nx)); }
        Ast::Cat(xs) => for x in xs { emit(x, code); },
        Ast::Grp(g, x) => {
            let s0 = code.len() + 1;
            code.push(Inst::Save(g * 2, s0));
            emit(x, code);
            let s1 = code.len() + 1;
            code.push(Inst::Save(g * 2 + 1, s1));
        }
        Ast::Alt(xs) => {
            let mut jmps = Vec::new();
            for (idx, x) in xs.iter().enumerate() {
                if idx + 1 < xs.len() {
                    let sp = code.len();
                    code.push(Inst::Split(sp + 1, 0));
                    emit(x, code);
                    let jp = code.len();
                    code.push(Inst::Jmp(0));
                    jmps.push(jp);
                    let next = code.len();
                    code[sp] = Inst::Split(sp + 1, next);
                } else {
                    emit(x, code);
                }
            }
            let end = code.len();
            for jp in jmps { code[jp] = Inst::Jmp(end); }
        }
        Ast::Rep(x, lo, hi) => {
            for _ in 0..*lo { emit(x, code); }
            match hi {
                None => {
                    let start = code.len();
                    code.push(Inst::Split(start + 1, 0));
                    emit(x, code);
                    code.push(Inst::Jmp(start));
                    let end = code.len();
                    code[start] = Inst::Split(start + 1, end);
                }
                Some(h) => {
                    for _ in *lo..*h {
                        let sp = code.len();
                        code.push(Inst::Split(sp + 1, 0));
                        emit(x, code);
                        let end = code.len();
                        code[sp] = Inst::Split(sp + 1, end);
                    }
                }
            }
        }
    }
}

fn rev_ast(ast: &Ast) -> Ast {
    match ast {
        Ast::Cat(xs) => Ast::Cat(xs.iter().rev().map(rev_ast).collect()),
        Ast::Alt(xs) => Ast::Alt(xs.iter().map(rev_ast).collect()),
        Ast::Grp(_, x) => rev_ast(x),
        Ast::Rep(x, lo, hi) => Ast::Rep(Box::new(rev_ast(x)), *lo, *hi),
        other => other.clone(),
    }
}

const RESTART: usize = usize::MAX;

struct LazyDfa {
    code: Vec<Inst>,
    fwd: bool,
    start: usize,
    states: Vec<Vec<usize>>,
    accept: Vec<bool>,
    trans: Vec<[i32; 256]>,
    index: HashMap<(Vec<usize>, bool), usize>,
}

impl LazyDfa {
    fn new(code: Vec<Inst>, fwd: bool) -> Self {
        let mut d = Self {
            code, fwd, start: 0, states: Vec::new(), accept: Vec::new(),
            trans: Vec::new(), index: HashMap::new(),
        };
        let mut seen = vec![0u32; d.code.len()];
        let mut out = Vec::new();
        let mut acc = false;
        d.closure(0, &mut seen, 1, &mut out, &mut acc);
        if fwd && !acc { out.push(RESTART); }
        d.start = d.intern(out, acc);
        d
    }

    fn closure(&self, start_pc: usize, seen: &mut [u32], gen: u32, out: &mut Vec<usize>, acc: &mut bool) {
        let mut stk = vec![start_pc];
        while let Some(pc) = stk.pop() {
            if seen[pc] == gen { continue; }
            seen[pc] = gen;
            match self.code[pc] {
                Inst::Jmp(a) => stk.push(a),
                Inst::Split(a, b) => { stk.push(b); stk.push(a); }
                Inst::Save(_, nx) => stk.push(nx),
                Inst::Match => { *acc = true; if self.fwd { break; } }
                Inst::Byte(_, _) | Inst::Class(_, _) => out.push(pc),
            }
        }
    }

    fn intern(&mut self, key: Vec<usize>, acc: bool) -> usize {
        let k = (key.clone(), acc);
        if let Some(&id) = self.index.get(&k) { return id; }
        let id = self.states.len();
        self.states.push(key);
        self.accept.push(acc);
        self.trans.push([-1; 256]);
        self.index.insert(k, id);
        id
    }

    fn step(&mut self, sid: usize, b: u8) -> usize {
        let e = self.trans[sid][b as usize];
        if e >= 0 { return e as usize; }
        let mut seen = vec![0u32; self.code.len()];
        let mut out = Vec::new();
        let mut acc = false;
        let leaves = self.states[sid].clone();
        for pc in leaves {
            if pc == RESTART {
                if !acc {
                    self.closure(0, &mut seen, 1, &mut out, &mut acc);
                    if !acc { out.push(RESTART); }
                }
                break;
            }
            match self.code[pc] {
                Inst::Byte(c, nx) if c == b => self.closure(nx, &mut seen, 1, &mut out, &mut acc),
                Inst::Class(ref t, nx) if t[b as usize] != 0 => self.closure(nx, &mut seen, 1, &mut out, &mut acc),
                _ => {}
            }
            if acc && self.fwd { break; }
        }
        let nid = self.intern(out, acc);
        self.trans[sid][b as usize] = nid as i32;
        nid
    }
}

struct Regex {
    fwd_code: Vec<Inst>,
    ng: usize,
    fdfa: LazyDfa,
    rdfa: LazyDfa,
    lit: Vec<u8>,
}

fn extract_lit(ast: &Ast, out: &mut Vec<u8>) {
    match ast {
        Ast::Lit(c) => out.push(*c),
        Ast::Grp(_, x) => extract_lit(x, out),
        Ast::Cat(xs) => {
            for x in xs {
                match x {
                    Ast::Lit(c) => out.push(*c),
                    _ => break,
                }
            }
        }
        _ => {}
    }
}

impl Regex {
    fn compile(pat: &str) -> Self {
        let mut p = Parser { s: pat.as_bytes(), i: 0, ng: 0 };
        let ast = p.parse_alt();
        let mut lit = Vec::new();
        extract_lit(&ast, &mut lit);
        let mut fcode = Vec::new();
        fcode.push(Inst::Save(0, 1));
        emit(&ast, &mut fcode);
        let s1 = fcode.len() + 1;
        fcode.push(Inst::Save(1, s1));
        fcode.push(Inst::Match);
        let mut rcode = Vec::new();
        emit(&rev_ast(&ast), &mut rcode);
        rcode.push(Inst::Match);
        let fdfa = LazyDfa::new(fcode.clone(), true);
        let rdfa = LazyDfa::new(rcode, false);
        Self { fwd_code: fcode, ng: p.ng, fdfa, rdfa, lit }
    }

    fn find_at(&mut self, hay: &[u8], start: usize) -> Option<(usize, usize)> {
        let mut pos = start;
        let mut s = self.fdfa.start;
        let mut last_end: Option<usize> = None;
        if self.fdfa.accept[s] { last_end = Some(pos); }
        while pos < hay.len() {
            if s == self.fdfa.start && !self.lit.is_empty() && last_end.is_none() {
                if let Some(off) = hay[pos..].windows(self.lit.len()).position(|w| w == self.lit.as_slice()) {
                    pos += off;
                } else {
                    return None;
                }
            }
            s = self.fdfa.step(s, hay[pos]);
            pos += 1;
            if self.fdfa.accept[s] { last_end = Some(pos); }
            if self.fdfa.states[s].is_empty() && last_end.is_some() { break; }
        }
        let end = last_end?;
        let mut rs = self.rdfa.start;
        let mut best_st = end;
        if self.rdfa.accept[rs] { best_st = end; }
        let mut rp = end;
        while rp > start {
            rp -= 1;
            rs = self.rdfa.step(rs, hay[rp]);
            if self.rdfa.accept[rs] { best_st = rp; }
            if self.rdfa.states[rs].is_empty() { break; }
        }
        Some((best_st, end))
    }

    fn captures_anchored(&self, hay: &[u8], st: usize, en: usize) -> Vec<usize> {
        let k = (self.ng + 1) * 2;
        let mut cur: Vec<(usize, Vec<usize>)> = Vec::new();
        let mut nxt: Vec<(usize, Vec<usize>)> = Vec::new();
        let mut seen = vec![0u32; self.fwd_code.len()];
        let mut gen = 1u32;
        let add = |pc: usize, slots: Vec<usize>, pos: usize, seen: &mut [u32], gen: u32, list: &mut Vec<(usize, Vec<usize>)>| {
            let mut stk = vec![(pc, slots)];
            while let Some((p, mut sl)) = stk.pop() {
                if seen[p] == gen { continue; }
                seen[p] = gen;
                match self.fwd_code[p] {
                    Inst::Jmp(a) => stk.push((a, sl)),
                    Inst::Split(a, b) => { stk.push((b, sl.clone())); stk.push((a, sl)); }
                    Inst::Save(idx, nx) => { if idx < sl.len() { sl[idx] = pos; } stk.push((nx, sl)); }
                    _ => list.push((p, sl)),
                }
            }
        };
        add(0, vec![usize::MAX; k], st, &mut seen, gen, &mut cur);
        let mut best = vec![usize::MAX; k];
        for pos in st..=en {
            gen += 1;
            nxt.clear();
            let b = if pos < en { Some(hay[pos]) } else { None };
            for (pc, sl) in cur.drain(..) {
                match self.fwd_code[pc] {
                    Inst::Match => { best = sl; break; }
                    Inst::Byte(c, nx) if b == Some(c) => add(nx, sl, pos + 1, &mut seen, gen, &mut nxt),
                    Inst::Class(ref t, nx) if b.map_or(false, |x| t[x as usize] != 0) => add(nx, sl, pos + 1, &mut seen, gen, &mut nxt),
                    _ => {}
                }
            }
            std::mem::swap(&mut cur, &mut nxt);
        }
        best
    }
}

fn work_regex_scan(input: &[u8], verify: bool) -> Vec<u8> {
    let pats = [
        "X-Trace-Id: [0-9a-f]{16}",
        "(GET|POST|PUT|DELETE) /[a-z0-9/_-]+",
        "[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z",
        "[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}\\.[0-9]{1,3}",
        "[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}",
        "[a-z0-9._+-]+@[a-z0-9.-]+\\.[a-z]{2,}",
    ];
    let mut out = String::with_capacity(if verify { 2097152 } else { 1024 });
    for pat in pats {
        let mut re = Regex::compile(pat);
        let (mut pos, mut cnt, mut s_sum, mut e_sum) = (0usize, 0i64, 0i64, 0i64);
        while let Some((st, en)) = re.find_at(input, pos) {
            cnt += 1;
            s_sum += st as i64;
            e_sum += en as i64;
            if verify { write!(out, "{st}:{en};").unwrap(); }
            pos = en;
        }
        if verify { out.push('|'); }
        writeln!(out, "{cnt}:{s_sum}:{e_sum}").unwrap();
    }
    out.into_bytes()
}

fn work_regex_cap(input: &[u8], verify: bool) -> Vec<u8> {
    let mut re_cap = Regex::compile("(GET|POST|PUT|DELETE) (/[a-z0-9/_-]+) ([0-9]{3})");
    let mut re_rep = Regex::compile("status=([45][0-9]{2})");
    let mut out = Vec::with_capacity(input.len() + 65536);
    let mut hdr = String::with_capacity(if verify { 1048576 } else { 64 });
    let (mut pos, mut cnt, mut chk) = (0usize, 0i64, 0i64);
    while let Some((st, en)) = re_cap.find_at(input, pos) {
        let sl = re_cap.captures_anchored(input, st, en);
        cnt += 1;
        chk += (sl[3] - sl[2]) as i64 + 3 * (sl[5] - sl[4]) as i64 + 7 * (sl[7] - sl[6]) as i64;
        if verify {
            writeln!(hdr, "{}:{},{}:{},{}:{}", sl[2], sl[3], sl[4], sl[5], sl[6], sl[7]).unwrap();
        }
        pos = en;
    }
    writeln!(hdr, "CAP:{cnt}:{chk}").unwrap();
    out.extend_from_slice(hdr.as_bytes());
    let (mut pos, mut last) = (0usize, 0usize);
    while let Some((st, en)) = re_rep.find_at(input, pos) {
        let sl = re_rep.captures_anchored(input, st, en);
        out.extend_from_slice(&input[last..st]);
        out.extend_from_slice(b"ALERT[");
        out.extend_from_slice(&input[sl[2]..sl[3]]);
        out.push(b']');
        last = en;
        pos = en;
    }
    out.extend_from_slice(&input[last..]);
    out
}

fn work_regex_redos(input: &[u8]) -> Vec<u8> {
    let mut re = Regex::compile("(a+)+b");
    let m0 = re.find_at(input, 0).is_some();
    let mut with_b = input.to_vec();
    with_b.push(b'b');
    let m1 = re.find_at(&with_b, 0).is_some();
    format!("{}\n{}\n", if m0 { 1 } else { 0 }, if m1 { 1 } else { 0 }).into_bytes()
}

/* --- CSV --- */

fn write_csv_field(out: &mut Vec<u8>, s: &[u8]) {
    if !s.iter().any(|&c| c == b',' || c == b'"' || c == b'\n' || c == b'\r') {
        out.extend_from_slice(s);
        return;
    }
    out.push(b'"');
    for &c in s {
        if c == b'"' { out.push(b'"'); }
        out.push(c);
    }
    out.push(b'"');
}

fn work_csv(input: &[u8]) -> Vec<u8> {
    let mut arena = Vec::with_capacity(input.len());
    let mut fields: Vec<(usize, usize)> = Vec::with_capacity(800_008);
    let mut row_off: Vec<usize> = Vec::with_capacity(100_002);
    let mut pos = 0;
    let mut ncols = 0;
    while pos < input.len() {
        row_off.push(fields.len());
        let mut w = 0;
        loop {
            let start = arena.len();
            if pos < input.len() && input[pos] == b'"' {
                pos += 1;
                loop {
                    let c = input[pos];
                    pos += 1;
                    if c == b'"' {
                        if pos < input.len() && input[pos] == b'"' { arena.push(b'"'); pos += 1; }
                        else { break; }
                    } else { arena.push(c); }
                }
            } else {
                let s0 = pos;
                while pos < input.len() && input[pos] != b',' && input[pos] != b'\n' && input[pos] != b'\r' {
                    assert_ne!(input[pos], b'"');
                    pos += 1;
                }
                arena.extend_from_slice(&input[s0..pos]);
            }
            fields.push((start, arena.len() - start));
            w += 1;
            if pos >= input.len() { break; }
            let sep = input[pos];
            pos += 1;
            if sep == b',' { continue; }
            if sep == b'\r' && pos < input.len() && input[pos] == b'\n' { pos += 1; }
            break;
        }
        if row_off.len() == 1 { ncols = w; } else { assert_eq!(w, ncols); }
    }
    let mut col_region = usize::MAX;
    let mut col_amount = usize::MAX;
    for c in 0..ncols {
        let (off, len) = fields[c];
        match &arena[off..off + len] {
            b"region" => col_region = c,
            b"amount" => col_amount = c,
            _ => {}
        }
    }
    let (mut count, mut sum, mut mn, mut mx) = (0i64, 0i64, i64::MAX, i64::MIN);
    let mut hist: BTreeMap<&[u8], i64> = BTreeMap::new();
    for &ro in &row_off[1..] {
        let (ao, al) = fields[ro + col_amount];
        if al > 0 {
            let v: i64 = std::str::from_utf8(&arena[ao..ao + al]).unwrap().parse().unwrap();
            sum += v;
            if v < mn { mn = v; }
            if v > mx { mx = v; }
            count += 1;
        }
        let (ro2, rl2) = fields[ro + col_region];
        *hist.entry(&arena[ro2..ro2 + rl2]).or_insert(0) += 1;
    }
    let mut out = Vec::with_capacity(input.len() + 1024);
    let mut hdr = format!("COUNT={count} SUM={sum} MIN={mn} MAX={mx}\n");
    for (k, v) in hist {
        writeln!(hdr, "{}={v}", std::str::from_utf8(k).unwrap()).unwrap();
    }
    out.extend_from_slice(hdr.as_bytes());
    for &ro in &row_off {
        for c in 0..ncols {
            if c > 0 { out.push(b','); }
            let (off, len) = fields[ro + c];
            write_csv_field(&mut out, &arena[off..off + len]);
        }
        out.push(b'\n');
    }
    out
}

/* --- Datetime --- */

fn leap_y(y: i64) -> bool { (y & 3) == 0 && (y % 100 != 0 || y % 400 == 0) }

fn mdays(y: i64, m: i64) -> i64 {
    const TBL: [i64; 13] = [0, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31];
    if m == 2 && leap_y(y) { 29 } else { TBL[m as usize] }
}

fn days_from_civil(mut y: i64, m: i64, d: i64) -> i64 {
    if m <= 2 { y -= 1; }
    let era = y.div_euclid(400);
    let yoe = y - era * 400;
    let doy = (153 * (m + if m > 2 { -3 } else { 9 }) + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146097 + doe - 719468
}

fn civil_from_days(z: i64) -> (i64, i64, i64) {
    let z = z + 719468;
    let era = z.div_euclid(146097);
    let doe = z - era * 146097;
    let yoe = (doe - doe / 1460 + doe / 36524 - doe / 146096) / 365;
    let y = yoe + era * 400;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = mp + if mp < 10 { 3 } else { -9 };
    (y + if m <= 2 { 1 } else { 0 }, m, d)
}

fn parse2(s: &[u8]) -> i64 {
    let a = s[0].wrapping_sub(b'0');
    let b = s[1].wrapping_sub(b'0');
    assert!(a <= 9 && b <= 9);
    (a as i64) * 10 + (b as i64)
}

fn parse4(s: &[u8]) -> i64 { parse2(s) * 100 + parse2(&s[2..]) }

fn put2(out: &mut Vec<u8>, v: i64) {
    out.push(b'0' + (v / 10) as u8);
    out.push(b'0' + (v % 10) as u8);
}

fn put4(out: &mut Vec<u8>, v: i64) {
    put2(out, v / 100);
    put2(out, v % 100);
}

fn work_datetime(input: &[u8]) -> Vec<u8> {
    let mut out = Vec::with_capacity(9_000_000);
    for line in input.split(|&b| b == b'\n') {
        if line.is_empty() { continue; }
        let len = line.len();
        assert!(len >= 20 && line[4] == b'-' && line[7] == b'-' && line[13] == b':' && line[16] == b':');
        let y = parse4(&line[0..4]);
        let m = parse2(&line[5..7]);
        let d = parse2(&line[8..10]);
        let hr = parse2(&line[11..13]);
        let mi = parse2(&line[14..16]);
        let sc = parse2(&line[17..19]);
        let (tend, off) = if line[len - 1] == b'Z' || line[len - 1] == b'z' {
            (len - 1, 0i64)
        } else {
            let te = len - 6;
            let o = parse2(&line[te + 1..te + 3]) * 3600 + parse2(&line[te + 4..te + 6]) * 60;
            (te, if line[te] == b'-' { -o } else { o })
        };
        if tend > 19 {
            assert_eq!(line[19], b'.');
            assert!(line[20..tend].iter().all(|c| c.is_ascii_digit()));
        }
        let days = days_from_civil(y, m, d);
        let epoch = days * 86400 + hr * 3600 + mi * 60 + sc - off;
        let (y1, m1, d1) = civil_from_days(days + 17);
        let idx = y1 * 12 + (m1 - 1) + 5;
        let y2 = idx / 12;
        let m2 = idx % 12 + 1;
        let d2 = d1.min(mdays(y2, m2));
        let days2 = days_from_civil(y2, m2, d2);
        let dow = (days2 + 4).rem_euclid(7);
        let doy = days2 - days_from_civil(y2, 1, 1) + 1;
        let local = epoch + 3661 - 18000;
        let ldays = local.div_euclid(86400);
        let lsec = local - ldays * 86400;
        let (ly, lm, ld) = civil_from_days(ldays);

        put4(&mut out, ly); out.push(b'-'); put2(&mut out, lm); out.push(b'-'); put2(&mut out, ld);
        out.push(b'T'); put2(&mut out, lsec / 3600); out.push(b':'); put2(&mut out, (lsec / 60) % 60);
        out.push(b':'); put2(&mut out, lsec % 60);
        out.extend_from_slice(b"-05:00 ");
        put4(&mut out, y2); out.push(b'-'); put2(&mut out, m2); out.push(b'-'); put2(&mut out, d2);
        out.push(b' '); out.push(b'0' + dow as u8); out.push(b' ');
        if doy >= 100 {
            out.push(b'0' + (doy / 100) as u8);
            out.push(b'0' + ((doy / 10) % 10) as u8);
            out.push(b'0' + (doy % 10) as u8);
        } else if doy >= 10 {
            out.push(b'0' + (doy / 10) as u8);
            out.push(b'0' + (doy % 10) as u8);
        } else {
            out.push(b'0' + doy as u8);
        }
        out.push(b'\n');
    }
    out
}

fn main() {
    let mut args = env::args().skip(1);
    let work = args.next().expect("work");
    let input = fs::read(args.next().expect("input")).expect("read");
    let verify_path = args.next();
    let verify = verify_path.is_some();
    let out = match work.as_str() {
        "regex-scan" => work_regex_scan(&input, verify),
        "regex-cap" => work_regex_cap(&input, verify),
        "regex-redos" => work_regex_redos(&input),
        "csv" => work_csv(&input),
        "datetime" => work_datetime(&input),
        _ => panic!("unknown work: {work}"),
    };
    if let Some(path) = verify_path {
        fs::write(path, out).expect("write verify");
    } else {
        let mut hex = String::with_capacity(128);
        for i in 0..64 {
            let idx = if out.len() == 1 { 0 } else { i * (out.len() - 1) / 63 };
            write!(hex, "{:02x}", out[idx]).unwrap();
        }
        println!("{}:{hex}", out.len());
    }
}
