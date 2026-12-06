use std::collections::HashMap;
use std::env;
use std::fs;
use std::time::Instant;

fn push_qstr(out: &mut String, s: &str) {
    out.push('"');
    let bytes = s.as_bytes();
    let mut start = 0;
    for (i, &b) in bytes.iter().enumerate() {
        let rep = match b {
            b'\\' => "\\\\",
            b'"' => "\\\"",
            b'\n' => "\\n",
            b'\r' => "\\r",
            b'\t' => "\\t",
            _ => continue,
        };
        if i > start { out.push_str(&s[start..i]); }
        out.push_str(rep);
        start = i + 1;
    }
    if start < bytes.len() { out.push_str(&s[start..]); }
    out.push('"');
}

#[derive(Clone)]
enum Val {
    Null,
    Bool(bool),
    Int(i64),
    Float(f64),
    Str(String),
    Dt(String),
    Seq(Vec<Val>),
    Map(Vec<(String, Val)>),
}

impl Val {
    fn map_get(&self, k: &str) -> Option<&Val> {
        if let Val::Map(kvs) = self {
            for (kk, v) in kvs { if kk == k { return Some(v); } }
        }
        None
    }
    fn map_get_mut(&mut self, k: &str) -> Option<&mut Val> {
        if let Val::Map(kvs) = self {
            for (kk, v) in kvs { if kk == k { return Some(v); } }
        }
        None
    }
    fn map_set(&mut self, k: String, v: Val) {
        if let Val::Map(kvs) = self {
            for (kk, vv) in kvs.iter_mut() { if *kk == k { *vv = v; return; } }
            kvs.push((k, v));
        }
    }
}

fn dump_val(out: &mut String, v: &Val) {
    match v {
        Val::Null => out.push('N'),
        Val::Bool(b) => out.push(if *b { 'T' } else { 'F' }),
        Val::Int(n) => { out.push('I'); out.push_str(&n.to_string()); }
        Val::Float(x) => {
            let sc = x * 1000.0;
            let mi = if sc < 0.0 { (sc - 0.5) as i64 } else { (sc + 0.5) as i64 };
            out.push('D'); out.push_str(&mi.to_string());
        }
        Val::Str(s) => { out.push('S'); push_qstr(out, s); }
        Val::Dt(s) => { out.push('T'); push_qstr(out, s); }
        Val::Seq(xs) => {
            out.push('[');
            for (i, it) in xs.iter().enumerate() { if i > 0 { out.push(','); } dump_val(out, it); }
            out.push(']');
        }
        Val::Map(kvs) => {
            out.push('{');
            for (i, (k, val)) in kvs.iter().enumerate() {
                if i > 0 { out.push(','); }
                push_qstr(out, k); out.push(':'); dump_val(out, val);
            }
            out.push('}');
        }
    }
}

// ---------- YAML ----------

struct YParser<'a> { s: &'a [u8], pos: usize, anchors: HashMap<String, Val> }

impl<'a> YParser<'a> {
    fn skip_blanks(&mut self) {
        let n = self.s.len();
        while self.pos < n {
            let ls = self.pos;
            while self.pos < n && (self.s[self.pos] == b' ' || self.s[self.pos] == b'\t') { self.pos += 1; }
            if self.pos >= n { return; }
            if self.s[self.pos] == b'#' { while self.pos < n && self.s[self.pos] != b'\n' { self.pos += 1; } }
            if self.pos < n && self.s[self.pos] == b'\n' { self.pos += 1; continue; }
            self.pos = ls;
            return;
        }
    }
    fn indent(&self) -> (usize, usize) {
        let mut i = self.pos;
        while i < self.s.len() && self.s[i] == b' ' { i += 1; }
        (i - self.pos, i)
    }
    fn dquote(&mut self) -> String {
        self.pos += 1;
        let mut out = String::new();
        let mut start = self.pos;
        while self.pos < self.s.len() {
            let c = self.s[self.pos];
            if c == b'"' {
                out.push_str(std::str::from_utf8(&self.s[start..self.pos]).unwrap());
                self.pos += 1;
                return out;
            }
            if c == b'\\' {
                out.push_str(std::str::from_utf8(&self.s[start..self.pos]).unwrap());
                self.pos += 1;
                if self.pos < self.s.len() {
                    let e = self.s[self.pos]; self.pos += 1;
                    match e {
                        b'n' => out.push('\n'),
                        b't' => out.push('\t'),
                        b'r' => out.push('\r'),
                        b'"' => out.push('"'),
                        b'\\' => out.push('\\'),
                        _ => out.push(e as char),
                    }
                }
                start = self.pos;
                continue;
            }
            self.pos += 1;
        }
        out
    }
    fn squote(&mut self) -> String {
        self.pos += 1;
        let mut out = String::new();
        let mut start = self.pos;
        while self.pos < self.s.len() {
            if self.s[self.pos] == b'\'' {
                out.push_str(std::str::from_utf8(&self.s[start..self.pos]).unwrap());
                if self.pos + 1 < self.s.len() && self.s[self.pos + 1] == b'\'' {
                    out.push('\''); self.pos += 2; start = self.pos; continue;
                }
                self.pos += 1;
                return out;
            }
            self.pos += 1;
        }
        out
    }
    fn resolve_scalar(raw: &str) -> Val {
        let t = raw.trim();
        match t {
            "" | "~" | "null" | "Null" | "NULL" => return Val::Null,
            "true" | "True" | "TRUE" => return Val::Bool(true),
            "false" | "False" | "FALSE" => return Val::Bool(false),
            _ => {}
        }
        if let Ok(iv) = t.parse::<i64>() { return Val::Int(iv); }
        if t.contains('.') || t.contains('e') || t.contains('E') {
            if let Ok(fv) = t.parse::<f64>() { if fv.is_finite() { return Val::Float(fv); } }
        }
        Val::Str(t.to_string())
    }
    fn skip_flow_ws(&mut self) {
        while self.pos < self.s.len() && matches!(self.s[self.pos], b' ' | b'\t' | b'\n' | b'\r') { self.pos += 1; }
    }
    fn parse_flow(&mut self) -> Val {
        self.skip_flow_ws();
        if self.pos >= self.s.len() { return Val::Null; }
        match self.s[self.pos] {
            b'[' => {
                self.pos += 1;
                let mut xs = Vec::new();
                loop {
                    self.skip_flow_ws();
                    if self.pos >= self.s.len() || self.s[self.pos] == b']' { if self.pos < self.s.len() { self.pos += 1; } return Val::Seq(xs); }
                    xs.push(self.parse_flow());
                    self.skip_flow_ws();
                    if self.pos < self.s.len() && self.s[self.pos] == b',' { self.pos += 1; }
                }
            }
            b'{' => {
                self.pos += 1;
                let mut m = Val::Map(Vec::new());
                loop {
                    self.skip_flow_ws();
                    if self.pos >= self.s.len() || self.s[self.pos] == b'}' { if self.pos < self.s.len() { self.pos += 1; } return m; }
                    let k = match self.s[self.pos] {
                        b'"' => self.dquote(),
                        b'\'' => self.squote(),
                        _ => {
                            let st = self.pos;
                            while self.pos < self.s.len() && !matches!(self.s[self.pos], b':' | b',' | b'}') { self.pos += 1; }
                            std::str::from_utf8(&self.s[st..self.pos]).unwrap().trim().to_string()
                        }
                    };
                    self.skip_flow_ws();
                    if self.pos < self.s.len() && self.s[self.pos] == b':' { self.pos += 1; }
                    let v = self.parse_flow();
                    m.map_set(k, v);
                    self.skip_flow_ws();
                    if self.pos < self.s.len() && self.s[self.pos] == b',' { self.pos += 1; }
                }
            }
            b'"' => Val::Str(self.dquote()),
            b'\'' => Val::Str(self.squote()),
            _ => {
                let st = self.pos;
                while self.pos < self.s.len() && !matches!(self.s[self.pos], b',' | b']' | b'}' | b'\n') { self.pos += 1; }
                Self::resolve_scalar(std::str::from_utf8(&self.s[st..self.pos]).unwrap())
            }
        }
    }
    fn block_scalar(&mut self, parent_indent: usize, folded: bool) -> String {
        let n = self.s.len();
        while self.pos < n && self.s[self.pos] != b'\n' { self.pos += 1; }
        if self.pos < n { self.pos += 1; }
        let mut cind: Option<usize> = None;
        let mut scan = self.pos;
        while scan < n {
            let ls = scan;
            while scan < n && self.s[scan] == b' ' { scan += 1; }
            if scan >= n { break; }
            if self.s[scan] == b'\n' { scan += 1; continue; }
            if scan - ls > parent_indent { cind = Some(scan - ls); }
            break;
        }
        let cind = match cind { Some(c) => c, None => return String::new() };
        let mut out = String::new();
        let mut pend = 0usize;
        let mut started = false;
        while self.pos < n {
            let ls = self.pos;
            let mut sp = ls;
            while sp < n && self.s[sp] == b' ' { sp += 1; }
            let mut eol = sp;
            while eol < n && self.s[eol] != b'\n' { eol += 1; }
            if sp == eol {
                pend += 1;
                self.pos = if eol < n { eol + 1 } else { eol };
                continue;
            }
            if sp - ls < cind { break; }
            if started {
                if !folded { for _ in 0..=pend { out.push('\n'); } }
                else if pend == 0 { out.push(' '); }
                else { for _ in 0..pend { out.push('\n'); } }
            } else {
                for _ in 0..pend { out.push('\n'); }
                started = true;
            }
            pend = 0;
            out.push_str(std::str::from_utf8(&self.s[ls + cind..eol]).unwrap());
            self.pos = if eol < n { eol + 1 } else { eol };
        }
        if started { out.push('\n'); }
        out
    }
    fn line_has_colon(&self, mut i: usize) -> bool {
        let n = self.s.len();
        while i < n && self.s[i] != b'\n' {
            let c = self.s[i];
            if c == b':' && (i + 1 >= n || matches!(self.s[i + 1], b' ' | b'\t' | b'\n')) { return true; }
            if matches!(c, b'"' | b'\'' | b'[' | b'{') { return false; }
            i += 1;
        }
        false
    }
    fn parse_inline_val(&mut self, parent_indent: usize) -> Val {
        let n = self.s.len();
        let c = self.s[self.pos];
        let v = match c {
            b'|' => return Val::Str(self.block_scalar(parent_indent, false)),
            b'>' => return Val::Str(self.block_scalar(parent_indent, true)),
            b'*' => {
                self.pos += 1;
                let st = self.pos;
                while self.pos < n && !matches!(self.s[self.pos], b' ' | b'\t' | b'\n') { self.pos += 1; }
                let nm = std::str::from_utf8(&self.s[st..self.pos]).unwrap();
                self.anchors.get(nm).cloned().unwrap_or(Val::Null)
            }
            b'[' | b'{' => self.parse_flow(),
            b'"' => Val::Str(self.dquote()),
            b'\'' => Val::Str(self.squote()),
            _ => {
                let st = self.pos;
                while self.pos < n && self.s[self.pos] != b'\n' { self.pos += 1; }
                Self::resolve_scalar(std::str::from_utf8(&self.s[st..self.pos]).unwrap())
            }
        };
        while self.pos < n && self.s[self.pos] != b'\n' { self.pos += 1; }
        if self.pos < n { self.pos += 1; }
        v
    }
    fn parse_seq(&mut self, seq_indent: usize) -> Val {
        let n = self.s.len();
        let mut xs = Vec::new();
        loop {
            self.skip_blanks();
            if self.pos >= n { break; }
            let (ind, at) = self.indent();
            if ind != seq_indent || self.s[at] != b'-' || (at + 1 < n && !matches!(self.s[at + 1], b' ' | b'\n')) { break; }
            let ls = self.pos;
            self.pos = at + 1;
            while self.pos < n && self.s[self.pos] == b' ' { self.pos += 1; }
            if self.pos < n && self.s[self.pos] == b'\n' {
                self.pos += 1;
                xs.push(self.parse_block(seq_indent + 1));
                continue;
            }
            let col = self.pos - ls;
            if self.line_has_colon(self.pos) { xs.push(self.parse_map(col, true)); }
            else { xs.push(self.parse_inline_val(seq_indent)); }
        }
        Val::Seq(xs)
    }
    fn parse_map_entry(&mut self, m: &mut Val, map_indent: usize) {
        let n = self.s.len();
        let st = self.pos;
        while self.pos < n && self.s[self.pos] != b':' && self.s[self.pos] != b'\n' { self.pos += 1; }
        let k = std::str::from_utf8(&self.s[st..self.pos]).unwrap().trim().to_string();
        if self.pos < n && self.s[self.pos] == b':' { self.pos += 1; }
        while self.pos < n && matches!(self.s[self.pos], b' ' | b'\t') { self.pos += 1; }
        let mut anchor = String::new();
        if self.pos < n && self.s[self.pos] == b'&' {
            self.pos += 1;
            let ast = self.pos;
            while self.pos < n && !matches!(self.s[self.pos], b' ' | b'\t' | b'\n') { self.pos += 1; }
            anchor = std::str::from_utf8(&self.s[ast..self.pos]).unwrap().to_string();
            while self.pos < n && matches!(self.s[self.pos], b' ' | b'\t') { self.pos += 1; }
        }
        let val = if self.pos >= n || self.s[self.pos] == b'\n' {
            if self.pos < n { self.pos += 1; }
            self.skip_blanks();
            if self.pos < n {
                let (nind, nat) = self.indent();
                if nind > map_indent { self.parse_block(nind) }
                else if nind == map_indent && self.s[nat] == b'-' && (nat + 1 >= n || matches!(self.s[nat + 1], b' ' | b'\n')) {
                    self.parse_seq(map_indent)
                } else { Val::Null }
            } else { Val::Null }
        } else { self.parse_inline_val(map_indent) };
        if !anchor.is_empty() { self.anchors.insert(anchor, val.clone()); }
        m.map_set(k, val);
    }
    fn parse_map(&mut self, map_indent: usize, first_inline: bool) -> Val {
        let mut m = Val::Map(Vec::new());
        if first_inline { self.parse_map_entry(&mut m, map_indent); }
        loop {
            self.skip_blanks();
            if self.pos >= self.s.len() { break; }
            let (ind, at) = self.indent();
            if ind != map_indent { break; }
            self.pos = at;
            self.parse_map_entry(&mut m, map_indent);
        }
        m
    }
    fn parse_block(&mut self, min_indent: usize) -> Val {
        self.skip_blanks();
        if self.pos >= self.s.len() { return Val::Null; }
        let (ind, at) = self.indent();
        if ind < min_indent { return Val::Null; }
        if self.s[at] == b'-' && (at + 1 >= self.s.len() || matches!(self.s[at + 1], b' ' | b'\n')) {
            self.parse_seq(ind)
        } else { self.parse_map(ind, false) }
    }
}

// ---------- TOML ----------

struct TParser<'a> { s: &'a [u8], pos: usize }

impl<'a> TParser<'a> {
    fn skip_ws(&mut self) { while self.pos < self.s.len() && matches!(self.s[self.pos], b' ' | b'\t') { self.pos += 1; } }
    fn skip_all(&mut self) {
        let n = self.s.len();
        while self.pos < n {
            match self.s[self.pos] {
                b' ' | b'\t' | b'\n' | b'\r' => self.pos += 1,
                b'#' => { while self.pos < n && self.s[self.pos] != b'\n' { self.pos += 1; } }
                _ => break,
            }
        }
    }
    fn basic_str(&mut self, ml: bool) -> String {
        if ml { self.pos += 3; if self.pos < self.s.len() && self.s[self.pos] == b'\n' { self.pos += 1; } }
        else { self.pos += 1; }
        let mut out = String::new();
        let mut start = self.pos;
        let n = self.s.len();
        while self.pos < n {
            let c = self.s[self.pos];
            if c == b'"' {
                if !ml {
                    out.push_str(std::str::from_utf8(&self.s[start..self.pos]).unwrap());
                    self.pos += 1; return out;
                }
                if self.pos + 2 < n && self.s[self.pos + 1] == b'"' && self.s[self.pos + 2] == b'"' {
                    out.push_str(std::str::from_utf8(&self.s[start..self.pos]).unwrap());
                    self.pos += 3; return out;
                }
            }
            if c == b'\\' {
                out.push_str(std::str::from_utf8(&self.s[start..self.pos]).unwrap());
                self.pos += 1;
                if self.pos < n {
                    let e = self.s[self.pos]; self.pos += 1;
                    match e {
                        b'n' => out.push('\n'),
                        b't' => out.push('\t'),
                        b'r' => out.push('\r'),
                        b'"' => out.push('"'),
                        b'\\' => out.push('\\'),
                        _ => out.push(e as char),
                    }
                }
                start = self.pos;
                continue;
            }
            self.pos += 1;
        }
        out
    }
    fn lit_str(&mut self, ml: bool) -> String {
        let n = self.s.len();
        if ml {
            self.pos += 3;
            if self.pos < n && self.s[self.pos] == b'\n' { self.pos += 1; }
            let st = self.pos;
            while self.pos + 2 < n {
                if self.s[self.pos] == b'\'' && self.s[self.pos + 1] == b'\'' && self.s[self.pos + 2] == b'\'' {
                    let res = std::str::from_utf8(&self.s[st..self.pos]).unwrap().to_string();
                    self.pos += 3;
                    return res;
                }
                self.pos += 1;
            }
            return std::str::from_utf8(&self.s[st..]).unwrap().to_string();
        }
        self.pos += 1;
        let st = self.pos;
        while self.pos < n && self.s[self.pos] != b'\'' { self.pos += 1; }
        let res = std::str::from_utf8(&self.s[st..self.pos]).unwrap().to_string();
        if self.pos < n { self.pos += 1; }
        res
    }
    fn key_path(&mut self) -> Vec<String> {
        let mut p = Vec::new();
        loop {
            self.skip_ws();
            let k = match self.s[self.pos] {
                b'"' => self.basic_str(false),
                b'\'' => self.lit_str(false),
                _ => {
                    let st = self.pos;
                    while self.pos < self.s.len() {
                        let c = self.s[self.pos];
                        if c.is_ascii_alphanumeric() || c == b'_' || c == b'-' { self.pos += 1; } else { break; }
                    }
                    std::str::from_utf8(&self.s[st..self.pos]).unwrap().to_string()
                }
            };
            p.push(k);
            self.skip_ws();
            if self.pos < self.s.len() && self.s[self.pos] == b'.' { self.pos += 1; continue; }
            break;
        }
        p
    }
    fn norm_dt(s: &str) -> String {
        if let Some(dp) = s.find('.') {
            let b = s.as_bytes();
            let mut end = dp + 1;
            while end < b.len() && b[end].is_ascii_digit() { end += 1; }
            let frac = s[dp + 1..end].trim_end_matches('0');
            if frac.is_empty() { format!("{}{}", &s[..dp], &s[end..]) }
            else { format!("{}.{}{}", &s[..dp], frac, &s[end..]) }
        } else { s.to_string() }
    }
    fn parse_val(&mut self) -> Val {
        self.skip_ws();
        let n = self.s.len();
        match self.s[self.pos] {
            b'"' => {
                let ml = self.pos + 2 < n && self.s[self.pos + 1] == b'"' && self.s[self.pos + 2] == b'"';
                Val::Str(self.basic_str(ml))
            }
            b'\'' => {
                let ml = self.pos + 2 < n && self.s[self.pos + 1] == b'\'' && self.s[self.pos + 2] == b'\'';
                Val::Str(self.lit_str(ml))
            }
            b'[' => {
                self.pos += 1;
                let mut xs = Vec::new();
                loop {
                    self.skip_all();
                    if self.pos >= n || self.s[self.pos] == b']' { if self.pos < n { self.pos += 1; } return Val::Seq(xs); }
                    xs.push(self.parse_val());
                    self.skip_all();
                    if self.pos < n && self.s[self.pos] == b',' { self.pos += 1; }
                }
            }
            b'{' => {
                self.pos += 1;
                let mut m = Val::Map(Vec::new());
                loop {
                    self.skip_ws();
                    if self.pos >= n || self.s[self.pos] == b'}' { if self.pos < n { self.pos += 1; } return m; }
                    let kp = self.key_path();
                    self.skip_ws();
                    if self.pos < n && self.s[self.pos] == b'=' { self.pos += 1; }
                    let v = self.parse_val();
                    insert_dotted(&mut m, &kp, v);
                    self.skip_ws();
                    if self.pos < n && self.s[self.pos] == b',' { self.pos += 1; }
                }
            }
            _ => {
                let st = self.pos;
                while self.pos < n && !matches!(self.s[self.pos], b' ' | b'\t' | b'\n' | b'\r' | b',' | b']' | b'}' | b'#') { self.pos += 1; }
                let tok = std::str::from_utf8(&self.s[st..self.pos]).unwrap();
                if tok == "true" { return Val::Bool(true); }
                if tok == "false" { return Val::Bool(false); }
                let tb = tok.as_bytes();
                if (tb.len() >= 10 && tb[4] == b'-' && tb[7] == b'-') || (tb.len() >= 8 && tb[2] == b':' && tb[5] == b':') {
                    return Val::Dt(Self::norm_dt(tok));
                }
                let clean: String = tok.chars().filter(|&c| c != '_').collect();
                if let Some(h) = clean.strip_prefix("0x") { return Val::Int(i64::from_str_radix(h, 16).unwrap()); }
                if let Some(o) = clean.strip_prefix("0o") { return Val::Int(i64::from_str_radix(o, 8).unwrap()); }
                if let Some(b) = clean.strip_prefix("0b") { return Val::Int(i64::from_str_radix(b, 2).unwrap()); }
                if clean.contains('.') || clean.contains('e') || clean.contains('E') {
                    return Val::Float(clean.parse::<f64>().unwrap());
                }
                Val::Int(clean.parse::<i64>().unwrap())
            }
        }
    }
}

fn insert_dotted(mut cur: &mut Val, path: &[String], v: Val) {
    for seg in &path[..path.len() - 1] {
        if cur.map_get(seg).is_none() { cur.map_set(seg.clone(), Val::Map(Vec::new())); }
        cur = cur.map_get_mut(seg).unwrap();
    }
    cur.map_set(path[path.len() - 1].clone(), v);
}

fn nav_table<'a>(mut t: &'a mut Val, path: &[String]) -> &'a mut Val {
    for seg in path {
        if t.map_get(seg).is_none() { t.map_set(seg.clone(), Val::Map(Vec::new())); }
        let nxt = t.map_get_mut(seg).unwrap();
        t = match nxt {
            Val::Seq(xs) => xs.last_mut().unwrap(),
            other => other,
        };
    }
    t
}

fn parse_toml_rs(src: &[u8]) -> Val {
    let mut p = TParser { s: src, pos: 0 };
    let mut root = Val::Map(Vec::new());
    let mut cur_path: Vec<String> = Vec::new();
    loop {
        p.skip_all();
        if p.pos >= p.s.len() { break; }
        if p.s[p.pos] == b'[' {
            let aot = p.pos + 1 < p.s.len() && p.s[p.pos + 1] == b'[';
            p.pos += if aot { 2 } else { 1 };
            let hp = p.key_path();
            p.skip_ws();
            p.pos += if aot { 2 } else { 1 };
            let parent = nav_table(&mut root, &hp[..hp.len() - 1]);
            let last = &hp[hp.len() - 1];
            if aot {
                if parent.map_get(last).is_none() { parent.map_set(last.clone(), Val::Seq(Vec::new())); }
                if let Some(Val::Seq(xs)) = parent.map_get_mut(last) { xs.push(Val::Map(Vec::new())); }
            } else if parent.map_get(last).is_none() {
                parent.map_set(last.clone(), Val::Map(Vec::new()));
            }
            cur_path = hp;
            continue;
        }
        let kp = p.key_path();
        p.skip_ws();
        if p.pos < p.s.len() && p.s[p.pos] == b'=' { p.pos += 1; }
        let v = p.parse_val();
        let cur = nav_table(&mut root, &cur_path);
        insert_dotted(cur, &kp, v);
    }
    root
}

// ---------- XML 1.0 + Namespaces ----------

struct XAttr { uri: String, local: String, val: String }
enum XChild { Text(String), Elem(XElem) }
struct XElem { uri: String, local: String, attrs: Vec<XAttr>, children: Vec<XChild> }

struct XParser<'a> { src: &'a str, s: &'a [u8], pos: usize, ns: Vec<(String, String)> }

impl<'a> XParser<'a> {
    fn skip_ws(&mut self) { while self.pos < self.s.len() && matches!(self.s[self.pos], b' ' | b'\t' | b'\n' | b'\r') { self.pos += 1; } }
    fn name_end(&self) -> usize {
        let mut i = self.pos;
        while i < self.s.len() {
            let c = self.s[i];
            if c.is_ascii_alphanumeric() || matches!(c, b'_' | b'-' | b'.' | b':') { i += 1; } else { break; }
        }
        i
    }
    fn decode_ref(&mut self, out: &mut String) {
        let i = self.pos + 1;
        let rem = &self.s[i..];
        if rem.starts_with(b"amp;") { out.push('&'); self.pos = i + 4; return; }
        if rem.starts_with(b"lt;") { out.push('<'); self.pos = i + 3; return; }
        if rem.starts_with(b"gt;") { out.push('>'); self.pos = i + 3; return; }
        if rem.starts_with(b"quot;") { out.push('"'); self.pos = i + 5; return; }
        if rem.starts_with(b"apos;") { out.push('\''); self.pos = i + 5; return; }
        if rem.starts_with(b"#") {
            let mut j = i + 1;
            let hex = j < self.s.len() && self.s[j] == b'x';
            if hex { j += 1; }
            let st = j;
            while j < self.s.len() && self.s[j] != b';' { j += 1; }
            let num = std::str::from_utf8(&self.s[st..j]).unwrap();
            let cp = u32::from_str_radix(num, if hex { 16 } else { 10 }).unwrap();
            if let Some(ch) = char::from_u32(cp) { out.push(ch); }
            self.pos = if j < self.s.len() { j + 1 } else { j };
            return;
        }
        out.push('&'); self.pos += 1;
    }
    fn read_attr_val(&mut self) -> String {
        let q = self.s[self.pos]; self.pos += 1;
        let st = self.pos;
        let mut i = st;
        while i < self.s.len() && self.s[i] != q && !matches!(self.s[i], b'&' | b'\r' | b'\n' | b'\t') { i += 1; }
        if i < self.s.len() && self.s[i] == q {
            self.pos = i + 1;
            return std::str::from_utf8(&self.s[st..i]).unwrap().to_string();
        }
        let mut out = String::new();
        self.pos = st;
        let mut run = st;
        while self.pos < self.s.len() && self.s[self.pos] != q {
            let c = self.s[self.pos];
            if c == b'&' {
                out.push_str(std::str::from_utf8(&self.s[run..self.pos]).unwrap());
                self.decode_ref(&mut out);
                run = self.pos;
            } else if matches!(c, b'\r' | b'\n' | b'\t') {
                out.push_str(std::str::from_utf8(&self.s[run..self.pos]).unwrap());
                out.push(' ');
                if c == b'\r' && self.pos + 1 < self.s.len() && self.s[self.pos + 1] == b'\n' { self.pos += 2; } else { self.pos += 1; }
                run = self.pos;
            } else { self.pos += 1; }
        }
        out.push_str(std::str::from_utf8(&self.s[run..self.pos]).unwrap());
        if self.pos < self.s.len() { self.pos += 1; }
        out
    }
    fn lookup_ns(&self, pfx: &str) -> String {
        for (k, u) in self.ns.iter().rev() { if k == pfx { return u.clone(); } }
        String::new()
    }
    fn add_text(children: &mut Vec<XChild>, s: &str) {
        if s.is_empty() { return; }
        if let Some(XChild::Text(prev)) = children.last_mut() { prev.push_str(s); }
        else { children.push(XChild::Text(s.to_string())); }
    }
    fn parse_elem(&mut self) -> XElem {
        self.pos += 1;
        let ns_st = self.pos;
        let ns_en = self.name_end();
        self.pos = ns_en;
        let raw_name = std::str::from_utf8(&self.s[ns_st..ns_en]).unwrap();
        let saved_ns = self.ns.len();
        let mut raw_attrs = Vec::new();
        loop {
            self.skip_ws();
            if self.pos >= self.s.len() || matches!(self.s[self.pos], b'>' | b'/') { break; }
            let ks = self.pos; let ke = self.name_end(); self.pos = ke;
            let k = std::str::from_utf8(&self.s[ks..ke]).unwrap();
            self.skip_ws();
            if self.pos < self.s.len() && self.s[self.pos] == b'=' { self.pos += 1; }
            self.skip_ws();
            let v = self.read_attr_val();
            if k == "xmlns" { self.ns.push((String::new(), v)); }
            else if let Some(pfx) = k.strip_prefix("xmlns:") { self.ns.push((pfx.to_string(), v)); }
            else { raw_attrs.push((k, v)); }
        }
        let (uri, local) = if let Some(ci) = raw_name.find(':') {
            (self.lookup_ns(&raw_name[..ci]), raw_name[ci + 1..].to_string())
        } else { (self.lookup_ns(""), raw_name.to_string()) };
        let mut attrs = Vec::with_capacity(raw_attrs.len());
        for (k, v) in raw_attrs {
            let (au, al) = if let Some(ci) = k.find(':') {
                (self.lookup_ns(&k[..ci]), k[ci + 1..].to_string())
            } else { (String::new(), k.to_string()) };
            attrs.push(XAttr { uri: au, local: al, val: v });
        }
        let mut children = Vec::new();
        if self.pos + 1 < self.s.len() && self.s[self.pos] == b'/' && self.s[self.pos + 1] == b'>' {
            self.pos += 2;
            self.ns.truncate(saved_ns);
            return XElem { uri, local, attrs, children };
        }
        if self.pos < self.s.len() && self.s[self.pos] == b'>' { self.pos += 1; }
        let n = self.s.len();
        while self.pos < n {
            if self.s[self.pos] == b'<' {
                let rem = &self.s[self.pos..];
                if rem.starts_with(b"</") {
                    while self.pos < n && self.s[self.pos] != b'>' { self.pos += 1; }
                    if self.pos < n { self.pos += 1; }
                    break;
                }
                if rem.starts_with(b"<!--") {
                    let srem = &self.src[self.pos + 4..];
                    if let Some(e) = srem.find("-->") { self.pos = self.pos + 4 + e + 3; } else { self.pos = n; }
                    continue;
                }
                if rem.starts_with(b"<![CDATA[") {
                    let cs = self.pos + 9;
                    let srem = &self.src[cs..];
                    if let Some(e) = srem.find("]]>") {
                        Self::add_text(&mut children, &srem[..e]);
                        self.pos = cs + e + 3;
                    } else { self.pos = n; }
                    continue;
                }
                children.push(XChild::Elem(self.parse_elem()));
            } else {
                let st = self.pos;
                let mut i = st;
                while i < n && !matches!(self.s[i], b'<' | b'&' | b'\r') { i += 1; }
                if i < n && self.s[i] == b'<' {
                    Self::add_text(&mut children, std::str::from_utf8(&self.s[st..i]).unwrap());
                    self.pos = i;
                } else {
                    let mut out = String::new();
                    let mut run = st;
                    while self.pos < n && self.s[self.pos] != b'<' {
                        let c = self.s[self.pos];
                        if c == b'&' {
                            out.push_str(std::str::from_utf8(&self.s[run..self.pos]).unwrap());
                            self.decode_ref(&mut out);
                            run = self.pos;
                        } else if c == b'\r' {
                            out.push_str(std::str::from_utf8(&self.s[run..self.pos]).unwrap());
                            out.push('\n');
                            if self.pos + 1 < n && self.s[self.pos + 1] == b'\n' { self.pos += 2; } else { self.pos += 1; }
                            run = self.pos;
                        } else { self.pos += 1; }
                    }
                    out.push_str(std::str::from_utf8(&self.s[run..self.pos]).unwrap());
                    Self::add_text(&mut children, &out);
                }
            }
        }
        self.ns.truncate(saved_ns);
        XElem { uri, local, attrs, children }
    }
}

fn parse_xml_rs(src: &str) -> XElem {
    let mut p = XParser { src, s: src.as_bytes(), pos: 0, ns: Vec::new() };
    loop {
        p.skip_ws();
        let rem = &p.s[p.pos..];
        if rem.starts_with(b"<?") {
            let srem = &p.src[p.pos + 2..];
            p.pos = srem.find("?>").map(|e| p.pos + 2 + e + 2).unwrap_or(p.s.len());
        } else if rem.starts_with(b"<!--") {
            let srem = &p.src[p.pos + 4..];
            p.pos = srem.find("-->").map(|e| p.pos + 4 + e + 3).unwrap_or(p.s.len());
        } else { break; }
    }
    p.parse_elem()
}

fn dump_xml_name(out: &mut String, uri: &str, local: &str) {
    if !uri.is_empty() { out.push('{'); out.push_str(uri); out.push('}'); }
    out.push_str(local);
}

fn dump_xml_elem(out: &mut String, el: &XElem) {
    out.push_str("E:");
    dump_xml_name(out, &el.uri, &el.local);
    for a in &el.attrs {
        out.push(' '); dump_xml_name(out, &a.uri, &a.local); out.push('='); push_qstr(out, &a.val);
    }
    out.push('\n');
    for ch in &el.children {
        match ch {
            XChild::Text(t) => { out.push_str("T:"); push_qstr(out, t); out.push('\n'); }
            XChild::Elem(c) => dump_xml_elem(out, c),
        }
    }
    out.push_str("/E\n");
}

fn xml_text_len(el: &XElem) -> usize {
    el.children.iter().map(|c| match c { XChild::Text(t) => t.len(), XChild::Elem(e) => xml_text_len(e) }).sum()
}

fn xml_elem_count(el: &XElem) -> usize {
    el.children.iter().filter(|c| matches!(c, XChild::Elem(_))).count()
}

// ---------- Markdown ----------

fn esc_html(out: &mut String, s: &str) {
    let b = s.as_bytes();
    let mut st = 0;
    for (i, &c) in b.iter().enumerate() {
        let rep = match c {
            b'&' => "&amp;", b'<' => "&lt;", b'>' => "&gt;", b'"' => "&quot;", b'\'' => "&#39;",
            _ => continue,
        };
        if i > st { out.push_str(&s[st..i]); }
        out.push_str(rep);
        st = i + 1;
    }
    if st < b.len() { out.push_str(&s[st..]); }
}

fn split_url_title(body: &str) -> (&str, &str) {
    let t = body.trim();
    if let Some(sp) = t.find(' ') {
        let u = &t[..sp];
        let rest = t[sp + 1..].trim();
        if rest.len() >= 2 && rest.starts_with('"') && rest.ends_with('"') {
            return (u, &rest[1..rest.len() - 1]);
        }
        return (u, "");
    }
    (t, "")
}

fn render_inline(out: &mut String, s: &str, refs: &HashMap<String, (String, String)>) {
    let b = s.as_bytes();
    let n = b.len();
    let mut i = 0;
    while i < n {
        let c = b[i];
        if c == b'\\' && i + 1 < n && b[i + 1].is_ascii_punctuation() {
            esc_html(out, &s[i + 1..i + 2]); i += 2; continue;
        }
        if c == b'&' {
            if i + 2 < n && b[i + 1] == b'#' {
                let hex = matches!(b[i + 2], b'x' | b'X');
                let mut j = i + if hex { 3 } else { 2 };
                let st = j;
                while j < n && b[j] != b';' && j - st < 8 { j += 1; }
                if j < n && b[j] == b';' && j > st {
                    if let Ok(cp) = u32::from_str_radix(&s[st..j], if hex { 16 } else { 10 }) {
                        if let Some(ch) = char::from_u32(cp) {
                            let mut tmp = [0u8; 4];
                            esc_html(out, ch.encode_utf8(&mut tmp));
                            i = j + 1; continue;
                        }
                    }
                }
            } else if let Some(semi) = s[i + 1..n.min(i + 16)].find(';') {
                let nm = &s[i + 1..i + 1 + semi];
                let rep = match nm {
                    "amp" | "AMP" => Some("&amp;"), "lt" | "LT" => Some("&lt;"), "gt" | "GT" => Some("&gt;"),
                    "quot" | "QUOT" => Some("&quot;"), "mdash" => Some("\u{2014}"), "ndash" => Some("\u{2013}"),
                    _ => None,
                };
                if let Some(r) = rep { out.push_str(r); i = i + 2 + semi; continue; }
            }
            out.push_str("&amp;"); i += 1; continue;
        }
        if c == b'`' {
            if let Some(end) = s[i + 1..].find('`') {
                out.push_str("<code>"); esc_html(out, &s[i + 1..i + 1 + end]); out.push_str("</code>");
                i = i + 2 + end; continue;
            }
        }
        if c == b'*' && i + 1 < n && b[i + 1] == b'*' {
            if let Some(end) = s[i + 2..].find("**") {
                out.push_str("<strong>"); render_inline(out, &s[i + 2..i + 2 + end], refs); out.push_str("</strong>");
                i = i + 4 + end; continue;
            }
        }
        if c == b'*' {
            if let Some(end) = s[i + 1..].find('*') {
                out.push_str("<em>"); render_inline(out, &s[i + 1..i + 1 + end], refs); out.push_str("</em>");
                i = i + 2 + end; continue;
            }
        }
        if c == b'~' && i + 1 < n && b[i + 1] == b'~' {
            if let Some(end) = s[i + 2..].find("~~") {
                out.push_str("<del>"); render_inline(out, &s[i + 2..i + 2 + end], refs); out.push_str("</del>");
                i = i + 4 + end; continue;
            }
        }
        if c == b'<' {
            if s[i + 1..].starts_with("https://") || s[i + 1..].starts_with("http://") {
                if let Some(gt) = s[i + 1..].find('>') {
                    let u = &s[i + 1..i + 1 + gt];
                    out.push_str("<a href=\""); esc_html(out, u); out.push_str("\">"); esc_html(out, u); out.push_str("</a>");
                    i = i + 2 + gt; continue;
                }
            }
            out.push_str("&lt;"); i += 1; continue;
        }
        if c == b'!' && i + 1 < n && b[i + 1] == b'[' {
            if let Some(rb) = s[i + 2..].find(']') {
                let after = i + 2 + rb + 1;
                if after < n && b[after] == b'(' {
                    if let Some(rp) = s[after + 1..].find(')') {
                        let (u, t) = split_url_title(&s[after + 1..after + 1 + rp]);
                        out.push_str("<img src=\""); esc_html(out, u);
                        out.push_str("\" alt=\""); esc_html(out, &s[i + 2..i + 2 + rb]); out.push('"');
                        if !t.is_empty() { out.push_str(" title=\""); esc_html(out, t); out.push('"'); }
                        out.push_str(" />");
                        i = after + 2 + rp; continue;
                    }
                }
            }
        }
        if c == b'[' {
            if let Some(rb) = s[i + 1..].find(']') {
                let lbl = &s[i + 1..i + 1 + rb];
                let after = i + 2 + rb;
                if after < n && b[after] == b'(' {
                    if let Some(rp) = s[after + 1..].find(')') {
                        let (u, t) = split_url_title(&s[after + 1..after + 1 + rp]);
                        out.push_str("<a href=\""); esc_html(out, u); out.push('"');
                        if !t.is_empty() { out.push_str(" title=\""); esc_html(out, t); out.push('"'); }
                        out.push('>'); render_inline(out, lbl, refs); out.push_str("</a>");
                        i = after + 2 + rp; continue;
                    }
                } else if after < n && b[after] == b'[' {
                    if let Some(rb2) = s[after + 1..].find(']') {
                        let rk = s[after + 1..after + 1 + rb2].trim().to_ascii_lowercase();
                        if let Some((u, t)) = refs.get(&rk) {
                            out.push_str("<a href=\""); esc_html(out, u); out.push('"');
                            if !t.is_empty() { out.push_str(" title=\""); esc_html(out, t); out.push('"'); }
                            out.push('>'); render_inline(out, lbl, refs); out.push_str("</a>");
                            i = after + 2 + rb2; continue;
                        }
                    }
                }
            }
        }
        let mut j = i + 1;
        while j < n && !matches!(b[j], b'\\' | b'&' | b'`' | b'*' | b'~' | b'<' | b'>' | b'"' | b'\'' | b'!' | b'[') { j += 1; }
        esc_html(out, &s[i..j]);
        i = j;
    }
}

fn split_pipe_row(line: &str) -> Vec<&str> {
    let mut t = line.trim();
    if let Some(r) = t.strip_prefix('|') { t = r; }
    if let Some(r) = t.strip_suffix('|') { t = r; }
    t.split('|').map(|c| c.trim()).collect()
}

fn render_markdown_rs(src: &str) -> String {
    let mut refs: HashMap<String, (String, String)> = HashMap::new();
    let mut lines: Vec<&str> = Vec::with_capacity(32768);
    for ln in src.split('\n') {
        if ln.starts_with('[') {
            if let Some(ci) = ln.find("]: ") {
                let k = ln[1..ci].trim().to_ascii_lowercase();
                let (u, t) = split_url_title(&ln[ci + 3..]);
                refs.insert(k, (u.to_string(), t.to_string()));
                continue;
            }
        }
        lines.push(ln);
    }
    if lines.last() == Some(&"") { lines.pop(); }
    let mut out = String::with_capacity(src.len() * 2);
    let mut i = 0;
    let n = lines.len();
    while i < n {
        let ln = lines[i];
        let tr = ln.trim();
        if tr.is_empty() { i += 1; continue; }
        if tr == "---" { out.push_str("<hr />\n"); i += 1; continue; }
        if tr.starts_with('#') {
            let lvl = tr.bytes().take_while(|&b| b == b'#').count();
            if (1..=6).contains(&lvl) && (lvl == tr.len() || tr.as_bytes()[lvl] == b' ') {
                out.push_str("<h"); out.push((b'0' + lvl as u8) as char); out.push('>');
                render_inline(&mut out, tr[lvl..].trim(), &refs);
                out.push_str("</h"); out.push((b'0' + lvl as u8) as char); out.push_str(">\n");
                i += 1; continue;
            }
        }
        if let Some(rest) = tr.strip_prefix("```") {
            let lang = rest.trim();
            out.push_str("<pre><code");
            if !lang.is_empty() { out.push_str(" class=\"language-"); esc_html(&mut out, lang); out.push('"'); }
            out.push('>');
            i += 1;
            while i < n && lines[i].trim() != "```" { esc_html(&mut out, lines[i]); out.push('\n'); i += 1; }
            if i < n { i += 1; }
            out.push_str("</code></pre>\n");
            continue;
        }
        if let Some(rest) = tr.strip_prefix("> ") {
            out.push_str("<blockquote>\n<p>"); render_inline(&mut out, rest, &refs); out.push_str("</p>\n</blockquote>\n");
            i += 1; continue;
        }
        if tr.starts_with('|') && i + 1 < n && lines[i + 1].trim().starts_with('|') {
            let hdr = split_pipe_row(tr);
            let dels = split_pipe_row(lines[i + 1]);
            let aligns: Vec<&str> = dels.iter().map(|d| {
                match (d.starts_with(':'), d.ends_with(':')) {
                    (true, true) => " align=\"center\"",
                    (true, false) => " align=\"left\"",
                    (false, true) => " align=\"right\"",
                    _ => "",
                }
            }).collect();
            out.push_str("<table>\n<thead>\n<tr>\n");
            for (k, c) in hdr.iter().enumerate() {
                out.push_str("<th"); if k < aligns.len() { out.push_str(aligns[k]); } out.push('>');
                render_inline(&mut out, c, &refs); out.push_str("</th>\n");
            }
            out.push_str("</tr>\n</thead>\n<tbody>\n");
            i += 2;
            while i < n && lines[i].trim().starts_with('|') {
                let cells = split_pipe_row(lines[i]);
                out.push_str("<tr>\n");
                for (k, &al) in aligns.iter().enumerate() {
                    out.push_str("<td"); out.push_str(al); out.push('>');
                    if k < cells.len() { render_inline(&mut out, cells[k], &refs); }
                    out.push_str("</td>\n");
                }
                out.push_str("</tr>\n");
                i += 1;
            }
            out.push_str("</tbody>\n</table>\n");
            continue;
        }
        if ln.starts_with("- ") {
            out.push_str("<ul>\n");
            while i < n && lines[i].starts_with("- ") {
                let mut it = &lines[i][2..];
                let cb = if let Some(r) = it.strip_prefix("[x] ").or_else(|| it.strip_prefix("[X] ")) {
                    it = r; "<input type=\"checkbox\" checked=\"\" disabled=\"\" /> "
                } else if let Some(r) = it.strip_prefix("[ ] ") {
                    it = r; "<input type=\"checkbox\" disabled=\"\" /> "
                } else { "" };
                out.push_str("<li>"); out.push_str(cb); render_inline(&mut out, it, &refs);
                i += 1;
                if i < n && lines[i].starts_with("  - ") {
                    out.push_str("\n<ul>\n");
                    while i < n && lines[i].starts_with("  - ") {
                        out.push_str("<li>"); render_inline(&mut out, &lines[i][4..], &refs); out.push_str("</li>\n");
                        i += 1;
                    }
                    out.push_str("</ul>\n");
                }
                out.push_str("</li>\n");
            }
            out.push_str("</ul>\n");
            continue;
        }
        out.push_str("<p>");
        let mut first = true;
        while i < n && !lines[i].trim().is_empty() {
            if !first { out.push('\n'); }
            render_inline(&mut out, lines[i].trim(), &refs);
            first = false; i += 1;
        }
        out.push_str("</p>\n");
    }
    out
}

fn text_sample(s: &str) -> String {
    let b = s.as_bytes();
    let n = b.len();
    let hex = b"0123456789abcdef";
    let mut out = String::with_capacity(140);
    for k in 0..64 {
        if n == 0 { break; }
        let c = b[(k * n) / 64];
        out.push(hex[(c >> 4) as usize] as char);
        out.push(hex[(c & 15) as usize] as char);
    }
    out.push(':'); out.push_str(&n.to_string());
    out
}

fn main() {
    let args: Vec<String> = env::args().collect();
    if args.len() < 3 { eprintln!("usage: rust-base WORKLOAD INPUT [VERIFY_OUT]"); std::process::exit(2); }
    let work = &args[1];
    let raw = fs::read(&args[2]).unwrap();
    let verify = args.get(3).map(|s| s.as_str()).unwrap_or("");
    match work.as_str() {
        "yaml" => {
            let t0 = Instant::now();
            let mut yp = YParser { s: &raw, pos: 0, anchors: HashMap::new() };
            let doc = yp.parse_block(0);
            let dt = t0.elapsed().as_micros();
            let svcs = match doc.map_get("services") { Some(Val::Seq(xs)) => xs, _ => panic!("no services") };
            let mut acc = 0i64;
            for it in svcs.iter().step_by(32) {
                let nl = match it.map_get("name") { Some(Val::Str(s)) => s.len() as i64, _ => 0 };
                let rp = match it.map_get("replicas") { Some(Val::Int(n)) => *n, _ => 0 };
                let dl = match it.map_get("deploy_script") { Some(Val::Str(s)) => s.len() as i64, _ => 0 };
                acc += nl + rp + dl;
            }
            if !verify.is_empty() { let mut out = String::with_capacity(raw.len()); dump_val(&mut out, &doc); fs::write(verify, out).unwrap(); }
            println!("yaml:{}:{} {}", svcs.len(), acc, dt);
        }
        "toml" => {
            let t0 = Instant::now();
            let doc = parse_toml_rs(&raw);
            let dt = t0.elapsed().as_micros();
            let pkgs = match doc.map_get("packages") { Some(Val::Seq(xs)) => xs, _ => panic!("no packages") };
            let mut acc = 0i64;
            for it in pkgs.iter().step_by(32) {
                let nl = match it.map_get("name") { Some(Val::Str(s)) => s.len() as i64, _ => 0 };
                let nt = match it.map_get("notes") { Some(Val::Str(s)) => s.len() as i64, _ => 0 };
                let mi = match it.map_get("max_items") { Some(Val::Int(n)) => n % 10000, _ => 0 };
                acc += nl + nt + mi;
            }
            if !verify.is_empty() { let mut out = String::with_capacity(raw.len()); dump_val(&mut out, &doc); fs::write(verify, out).unwrap(); }
            println!("toml:{}:{} {}", pkgs.len(), acc, dt);
        }
        "xml" => {
            let s = std::str::from_utf8(&raw).unwrap();
            let t0 = Instant::now();
            let root = parse_xml_rs(s);
            let dt = t0.elapsed().as_micros();
            let kids: Vec<&XElem> = root.children.iter().filter_map(|c| match c { XChild::Elem(e) => Some(e), _ => None }).collect();
            let mut acc = 0usize;
            for el in kids.iter().step_by(32) { acc += el.attrs.len() + xml_elem_count(el) + xml_text_len(el); }
            if !verify.is_empty() { let mut out = String::with_capacity(raw.len()); dump_xml_elem(&mut out, &root); fs::write(verify, out).unwrap(); }
            println!("xml:{}:{} {}", kids.len(), acc, dt);
        }
        "markdown" => {
            let s = std::str::from_utf8(&raw).unwrap();
            let t0 = Instant::now();
            let html = render_markdown_rs(s);
            let dt = t0.elapsed().as_micros();
            if !verify.is_empty() { fs::write(verify, &html).unwrap(); }
            println!("{} {}", text_sample(&html), dt);
        }
        _ => { eprintln!("unknown workload: {}", work); std::process::exit(2); }
    }
}
