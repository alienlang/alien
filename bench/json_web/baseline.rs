//! Rust comparator for bench/json_web: a handwritten std-only JSON parser and serializer for the json and jsonl
//! workloads (no serde). Strings borrow the input unless they hold escapes; floats use std's correctly rounded
//! parse and shortest round-trip Display.
//! Usage: baseline WORK INPUT [VERIFY_FILE]
use std::borrow::Cow;
use std::io::Write;
use std::time::Instant;

enum V<'a> {
    Null,
    Bool(bool),
    Int(i64),
    Dbl(f64),
    Str(Cow<'a, str>),
    Arr(Vec<V<'a>>),
    Obj(Vec<(Cow<'a, str>, V<'a>)>),
}

struct P<'a> {
    b: &'a [u8],
    i: usize,
}

fn fail(why: &str) -> ! {
    eprintln!("json_web rust: {}", why);
    std::process::exit(2)
}

impl<'a> P<'a> {
    fn ws(&mut self) {
        while self.i < self.b.len() && matches!(self.b[self.i], b' ' | b'\n' | b'\t' | b'\r') {
            self.i += 1;
        }
    }

    fn hex4(&self, at: usize) -> u32 {
        if at + 4 > self.b.len() {
            fail("bad \\u escape");
        }
        let mut v = 0u32;
        for &c in &self.b[at..at + 4] {
            let d = match c {
                b'0'..=b'9' => c - b'0',
                b'a'..=b'f' => c - b'a' + 10,
                b'A'..=b'F' => c - b'A' + 10,
                _ => fail("bad \\u escape"),
            };
            v = v << 4 | d as u32;
        }
        v
    }

    /// Parses a string after its opening quote, borrowing the input when it holds no escape.
    fn string(&mut self) -> Cow<'a, str> {
        let start = self.i;
        let mut j = start;
        while j < self.b.len() {
            match self.b[j] {
                b'"' => {
                    let s = std::str::from_utf8(&self.b[start..j]).unwrap_or_else(|_| fail("invalid UTF-8"));
                    self.i = j + 1;
                    return Cow::Borrowed(s);
                }
                b'\\' => break,
                c if c < 0x20 => fail("control character in string"),
                _ => j += 1,
            }
        }
        let mut out: Vec<u8> = self.b[start..j].to_vec();
        loop {
            if j >= self.b.len() {
                fail("unterminated string");
            }
            match self.b[j] {
                b'"' => break,
                b'\\' => {
                    let e = *self.b.get(j + 1).unwrap_or_else(|| fail("bad escape"));
                    j += 2;
                    match e {
                        b'"' => out.push(b'"'),
                        b'\\' => out.push(b'\\'),
                        b'/' => out.push(b'/'),
                        b'b' => out.push(8),
                        b'f' => out.push(12),
                        b'n' => out.push(b'\n'),
                        b'r' => out.push(b'\r'),
                        b't' => out.push(b'\t'),
                        b'u' => {
                            let mut u = self.hex4(j);
                            j += 4;
                            if (0xD800..0xDC00).contains(&u) {
                                if self.b.get(j) != Some(&b'\\') || self.b.get(j + 1) != Some(&b'u') {
                                    fail("lone surrogate");
                                }
                                let l = self.hex4(j + 2);
                                if !(0xDC00..0xE000).contains(&l) {
                                    fail("bad low surrogate");
                                }
                                j += 6;
                                u = 0x10000 + ((u - 0xD800) << 10) + (l - 0xDC00);
                            }
                            let ch = char::from_u32(u).unwrap_or_else(|| fail("lone surrogate"));
                            let mut tmp = [0u8; 4];
                            out.extend_from_slice(ch.encode_utf8(&mut tmp).as_bytes());
                        }
                        _ => fail("bad escape"),
                    }
                }
                c if c < 0x20 => fail("control character in string"),
                c => {
                    out.push(c);
                    j += 1;
                }
            }
        }
        self.i = j + 1;
        Cow::Owned(String::from_utf8(out).unwrap_or_else(|_| fail("invalid UTF-8")))
    }

    fn number(&mut self) -> V<'a> {
        let start = self.i;
        let mut j = start;
        if self.b.get(j) == Some(&b'-') {
            j += 1;
        }
        let d0 = j;
        let mut v: i64 = 0;
        while j < self.b.len() && self.b[j].is_ascii_digit() {
            v = v.wrapping_mul(10).wrapping_add((self.b[j] - b'0') as i64);
            j += 1;
        }
        if j == d0 || (self.b[d0] == b'0' && j - d0 > 1) {
            fail("bad number");
        }
        let float = j < self.b.len() && matches!(self.b[j], b'.' | b'e' | b'E');
        if !float && j - d0 <= 18 {
            self.i = j;
            return V::Int(if d0 > start { -v } else { v });
        }
        while j < self.b.len() && matches!(self.b[j], b'0'..=b'9' | b'.' | b'e' | b'E' | b'+' | b'-') {
            j += 1;
        }
        let text = std::str::from_utf8(&self.b[start..j]).unwrap();
        self.i = j;
        V::Dbl(text.parse::<f64>().unwrap_or_else(|_| fail("bad number")))
    }

    fn value(&mut self, depth: u32) -> V<'a> {
        let c = *self.b.get(self.i).unwrap_or_else(|| fail("unexpected end"));
        match c {
            b'"' => {
                self.i += 1;
                V::Str(self.string())
            }
            b'{' | b'[' => {
                if depth >= 128 {
                    fail("too deep");
                }
                let obj = c == b'{';
                let close = if obj { b'}' } else { b']' };
                self.i += 1;
                self.ws();
                let mut items = Vec::new();
                let mut members = Vec::new();
                if self.b.get(self.i) == Some(&close) {
                    self.i += 1;
                } else {
                    loop {
                        if obj {
                            if self.b.get(self.i) != Some(&b'"') {
                                fail("expected key");
                            }
                            self.i += 1;
                            let k = self.string();
                            self.ws();
                            if self.b.get(self.i) != Some(&b':') {
                                fail("expected colon");
                            }
                            self.i += 1;
                            self.ws();
                            members.push((k, self.value(depth + 1)));
                        } else {
                            items.push(self.value(depth + 1));
                        }
                        self.ws();
                        match self.b.get(self.i) {
                            Some(b',') => {
                                self.i += 1;
                                self.ws();
                            }
                            Some(&x) if x == close => {
                                self.i += 1;
                                break;
                            }
                            _ => fail("expected comma"),
                        }
                    }
                }
                if obj {
                    V::Obj(members)
                } else {
                    V::Arr(items)
                }
            }
            b't' if self.b[self.i..].starts_with(b"true") => {
                self.i += 4;
                V::Bool(true)
            }
            b'f' if self.b[self.i..].starts_with(b"false") => {
                self.i += 5;
                V::Bool(false)
            }
            b'n' if self.b[self.i..].starts_with(b"null") => {
                self.i += 4;
                V::Null
            }
            _ => self.number(),
        }
    }
}

fn parse(b: &[u8]) -> V<'_> {
    let mut p = P { b, i: 0 };
    p.ws();
    let v = p.value(0);
    p.ws();
    if p.i != b.len() {
        fail("trailing characters");
    }
    v
}

fn put_str(o: &mut Vec<u8>, s: &str) {
    o.push(b'"');
    let b = s.as_bytes();
    let mut run = 0;
    for (i, &c) in b.iter().enumerate() {
        if c >= 0x20 && c != b'"' && c != b'\\' {
            continue;
        }
        o.extend_from_slice(&b[run..i]);
        run = i + 1;
        match c {
            b'"' => o.extend_from_slice(b"\\\""),
            b'\\' => o.extend_from_slice(b"\\\\"),
            b'\n' => o.extend_from_slice(b"\\n"),
            b'\r' => o.extend_from_slice(b"\\r"),
            b'\t' => o.extend_from_slice(b"\\t"),
            8 => o.extend_from_slice(b"\\b"),
            12 => o.extend_from_slice(b"\\f"),
            _ => {
                write!(o, "\\u{:04x}", c).unwrap();
            }
        }
    }
    o.extend_from_slice(&b[run..]);
    o.push(b'"');
}

fn emit(o: &mut Vec<u8>, v: &V) {
    match v {
        V::Null => o.extend_from_slice(b"null"),
        V::Bool(true) => o.extend_from_slice(b"true"),
        V::Bool(false) => o.extend_from_slice(b"false"),
        V::Int(i) => write!(o, "{}", i).unwrap(),
        V::Dbl(d) => write!(o, "{}", d).unwrap(),
        V::Str(s) => put_str(o, s),
        V::Arr(xs) => {
            o.push(b'[');
            for (i, x) in xs.iter().enumerate() {
                if i > 0 {
                    o.push(b',');
                }
                emit(o, x);
            }
            o.push(b']');
        }
        V::Obj(ms) => {
            o.push(b'{');
            for (i, (k, x)) in ms.iter().enumerate() {
                if i > 0 {
                    o.push(b',');
                }
                put_str(o, k);
                o.push(b':');
                emit(o, x);
            }
            o.push(b'}');
        }
    }
}

fn member<'v, 'a>(v: &'v V<'a>, key: &str) -> Option<&'v V<'a>> {
    match v {
        V::Obj(ms) => ms.iter().find(|(k, _)| k == key).map(|(_, x)| x),
        _ => None,
    }
}

/// Keeps warnings, errors, server failures and requests slower than 950 ms.
fn keep_log(r: &V) -> bool {
    let level = matches!(member(r, "level"), Some(V::Str(s)) if s == "warn" || s == "error");
    let status = matches!(member(r, "http").and_then(|h| member(h, "status")), Some(V::Int(s)) if *s >= 500);
    let slow = matches!(member(r, "latency_ms"), Some(V::Dbl(d)) if *d >= 950.0);
    level || status || slow
}

fn run(work: &str, input: &[u8]) -> Vec<u8> {
    let mut out = Vec::with_capacity(input.len());
    match work {
        "json" | "sjson" => emit(&mut out, &parse(input)),
        "jsonl" => {
            for line in input.split(|&c| c == b'\n') {
                if line.is_empty() {
                    continue;
                }
                let v = parse(line);
                if keep_log(&v) {
                    emit(&mut out, &v);
                    out.push(b'\n');
                }
            }
        }
        _ => fail("workload not implemented by the Rust arm"),
    }
    out
}

fn signature(b: &[u8]) -> u64 {
    let n = b.len();
    if n == 0 {
        return 0;
    }
    (0..64).fold(0u64, |acc, i| (acc * 33 + b[i * (n - 1) / 63] as u64) % 2147483648)
}

fn main() {
    let args: Vec<String> = std::env::args().collect();
    if args.len() < 3 {
        fail("usage: baseline WORK INPUT [VERIFY_FILE]");
    }
    let input = std::fs::read(&args[2]).unwrap_or_else(|_| fail("cannot read input"));
    let t0 = Instant::now();
    let out = run(&args[1], &input);
    let ns = t0.elapsed().as_nanos();
    if args.len() > 3 {
        std::fs::write(&args[3], &out).unwrap_or_else(|_| fail("cannot write verification file"));
    } else {
        println!("{}:{} {}", out.len(), signature(&out), ns);
    }
}
