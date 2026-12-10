// Deterministic differential fuzzer: Rust exact_markdown::wire::style vs Alien libexact_md_alien.a.
// Usage: diff_fuzz [--seed N] [--cases N] [--max-secs S]
// Phases: fixed reviewer triggers, exhaustive 1/2-byte ASCII, every non-ASCII is_alphanumeric /
// is_whitespace transition boundary, per-general-category samples, structured block soup, and
// random token soup (ASCII + all control bytes + CR/CRLF + Unicode + random scalar values).
// Exits 1 on any mismatch (minimized repro printed) or on a C-boundary contract violation.
use exact_markdown::{wire, Range};
use std::env;
use std::time::Instant;

extern "C" {
    fn alien_lib_init() -> i32;
    fn alien_lib_shutdown() -> i32;
    fn alien_last_error() -> *const std::ffi::c_char;
    fn exact_md_style_wire(
        src_ptr: *const u8,
        src_len: i64,
        has_reveal: bool,
        rev_start: i64,
        rev_end: i64,
        out_buf: *mut u8,
        out_cap: i64,
    ) -> i64;
}

fn last_error() -> String {
    unsafe {
        let p = alien_last_error();
        if p.is_null() {
            String::new()
        } else {
            std::ffi::CStr::from_ptr(p).to_string_lossy().into_owned()
        }
    }
}

fn raw_call(bytes: &[u8], has: bool, rs: i64, re: i64, buf: &mut [u8], cap: i64) -> i64 {
    unsafe {
        exact_md_style_wire(
            if bytes.is_empty() { std::ptr::null() } else { bytes.as_ptr() },
            bytes.len() as i64,
            has,
            rs,
            re,
            if buf.is_empty() { std::ptr::null_mut() } else { buf.as_mut_ptr() },
            cap,
        )
    }
}

fn call_alien(src: &str, reveal: Option<Range>) -> Result<String, String> {
    let bytes = src.as_bytes();
    let (has, rs, re) = match reveal {
        Some(r) => (true, r.start as i64, r.end as i64),
        None => (false, 0, 0),
    };
    let mut cap = (bytes.len() * 4).max(256);
    for _ in 0..3 {
        let mut buf = vec![0u8; cap];
        let w = raw_call(bytes, has, rs, re, &mut buf, cap as i64);
        if w > 0 {
            if w as usize > cap {
                return Err(format!("written {w} > cap {cap}"));
            }
            buf.truncate(w as usize);
            return String::from_utf8(buf).map_err(|e| format!("invalid UTF-8 output: {e}"));
        }
        if w == 0 {
            return Err(format!("rc=0 error: {}", last_error()));
        }
        let need = (-w) as usize;
        if need <= cap {
            return Err(format!("bad -needed {w} for cap {cap}"));
        }
        cap = need;
    }
    Err("too many resize retries".into())
}

fn check(src: &str, reveal: Option<Range>) -> Option<(String, String)> {
    let exp = wire::style(src, reveal);
    match call_alien(src, reveal) {
        Ok(act) if act == exp => None,
        Ok(act) => Some((exp, act)),
        Err(e) => Some((exp, format!("ERROR: {e}"))),
    }
}

fn minimize(src: &str, reveal: Option<Range>) -> (String, Option<Range>) {
    let mut cur = src.to_string();
    let mut rev = reveal;
    if rev.is_some() && check(&cur, None).is_some() {
        rev = None;
    }
    let mut changed = true;
    let mut rounds = 0;
    while changed && rounds < 2000 {
        changed = false;
        rounds += 1;
        let idx: Vec<usize> = cur.char_indices().map(|(i, _)| i).collect();
        for k in 0..idx.len() {
            let a = idx[k];
            let b = if k + 1 < idx.len() { idx[k + 1] } else { cur.len() };
            let cand = format!("{}{}", &cur[..a], &cur[b..]);
            if check(&cand, rev).is_some() {
                cur = cand;
                changed = true;
                break;
            }
        }
    }
    (cur, rev)
}

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        // splitmix64: deterministic for a given seed.
        self.0 = self.0.wrapping_add(0x9E3779B97F4A7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58476D1CE4E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D049BB133111EB);
        z ^ (z >> 31)
    }
    fn below(&mut self, n: usize) -> usize {
        (self.next() % (n as u64)) as usize
    }
    fn pick<'a, T>(&mut self, xs: &'a [T]) -> &'a T {
        &xs[self.below(xs.len())]
    }
}

// One or more code points per Unicode general category (incl. combining marks, ZWJ emoji, astral).
const CATEGORY_SAMPLES: &[(&str, &[u32])] = &[
    ("Lu", &[0x41, 0xC4, 0x531, 0x10A0, 0xFF21, 0x1D400, 0x10400]),
    ("Ll", &[0x61, 0xE9, 0x1EBF, 0x561, 0xFF41, 0x1D41A]),
    ("Lt", &[0x1C5, 0x1F88]),
    ("Lm", &[0x2B0, 0x3005, 0xFF70, 0x16F93]),
    ("Lo", &[0x5D0, 0x627, 0x905, 0x4E2D, 0xAC00, 0x10D0, 0x20000, 0x1E800]),
    ("Mn", &[0x301, 0x591, 0x64B, 0x93C, 0x20D0, 0xFE00, 0xE0100, 0x1D167]),
    ("Mc", &[0x903, 0x93E, 0x1D165]),
    ("Me", &[0x488, 0x20DD, 0xA670]),
    ("Nd", &[0x660, 0x966, 0xFF10, 0x1D7CE, 0x1FBF0]),
    ("Nl", &[0x16EE, 0x2160, 0x3007, 0x10140, 0x12400]),
    ("No", &[0xB2, 0xBD, 0x2460, 0x3248, 0x10107, 0x1F100]),
    ("Pc", &[0x203F, 0xFE33, 0xFF3F]),
    ("Pd", &[0x58A, 0x5BE, 0x2010, 0x2014, 0x301C, 0x10EAD]),
    ("Ps", &[0xF3A, 0x2045, 0x3008, 0xFF08, 0xFE59]),
    ("Pe", &[0xF3B, 0x2046, 0x3009, 0xFF09]),
    ("Pi", &[0xAB, 0x2018, 0x201C, 0x2039]),
    ("Pf", &[0xBB, 0x2019, 0x201D, 0x203A]),
    ("Po", &[0xA1, 0xBF, 0x61F, 0x964, 0x2026, 0x3001, 0x3002, 0xFF01, 0x1039F]),
    ("Sm", &[0xB1, 0xD7, 0x2211, 0x2260, 0x1D6C1]),
    ("Sc", &[0x24, 0xA2, 0x20AC, 0xFFE5, 0x1E2FF]),
    ("Sk", &[0x5E, 0xB4, 0x2C2, 0x1FBD, 0xFF3E, 0x1F3FB]),
    ("So", &[0xA6, 0xA9, 0x2122, 0x1F600, 0x1F680, 0x1F9D1]),
    ("Zs", &[0xA0, 0x1680, 0x2000, 0x2007, 0x202F, 0x205F, 0x3000]),
    ("Zl", &[0x2028]),
    ("Zp", &[0x2029]),
    ("Cc", &[0x0, 0x1, 0x9, 0xB, 0xC, 0xD, 0x1F, 0x7F, 0x85, 0x9F]),
    ("Cf", &[0xAD, 0x600, 0x200B, 0x200D, 0x2060, 0xFEFF, 0xE0001]),
    ("Co", &[0xE000, 0xF8FF, 0xF0000, 0x10FFFD]),
    ("Cn", &[0x378, 0x5FF, 0xFDD0, 0xFFFE, 0xFFFF, 0x2FFFE, 0x10FFFF]),
];

const ZWJ_SEQS: &[&str] = &["👩🏽‍💻", "👨‍👩‍👧‍👦", "🏳️‍🌈", "❤️‍🔥", "e\u{0301}\u{0302}", "Z\u{0351}\u{0332}\u{0300}", "🇯🇵"];

const ASCII_TOKENS: &[&str] = &[
    "a", "b", "Z", "0", "9", " ", "  ", "   ", "    ", "\t", "\n", "\n\n", "\r\n", "\r", "\x0b", "\x0c", "#", "##",
    "######", "#######", "# ", ">", "> ", ">>", "-", "- ", "* ", "+ ", "---", "***", "___", "- - -", "1.", "1. ",
    "2) ", "0.", "123456789.", "1234567890.", "[ ] ", "[x] ", "[X] ", "[ ]", "```", "~~~", "````", "```js\n",
    "`", "``", "|", " | ", "|---|", "|:-:|", "| a | b |\n|---|---|\n", "*", "**", "***", "_", "__", "___", "~",
    "~~", "~~~", "[", "]", "(", ")", "![", "](", "](<", ">)", " \"t\")", " 't')", " (t))", "<", ">", "<http://a.b>",
    "<a@b.c>", "http://a.b", "https://ex.com/a_(b)", "https://youtu.be/abc_1", "https://x.com/u/status/12",
    "https://www.youtube.com/watch?v=ab_c", "https://instagram.com/reel/X_1", "https://tiktok.com/@u/video/9",
    "pic.png", "m.mp4", "[^1]", "[^a]: ", "[^1]:", "[^b] ", "\\", "\\*", "\\`", "\\[", "\\\\", "\\_", ".", ",",
    "!", "?", ":", ";", "\"", "'", "/", "\x00", "\x01", "\x1f", "\x7f", "@", "&", "=",
];

fn push_cp(s: &mut String, cp: u32) {
    if let Some(c) = char::from_u32(cp) {
        s.push(c);
    }
}

fn random_scalar(rng: &mut Rng) -> u32 {
    loop {
        let cp = match rng.below(4) {
            0 => rng.below(0x800) as u32,
            1 => rng.below(0x10000) as u32,
            2 => 0x10000 + rng.below(0x20000) as u32,
            _ => rng.below(0x110000) as u32,
        };
        if char::from_u32(cp).is_some() {
            return cp;
        }
    }
}

fn soup(rng: &mut Rng, max_tokens: usize, uni: bool) -> String {
    let n = 1 + rng.below(max_tokens);
    let mut s = String::new();
    for _ in 0..n {
        let r = rng.below(20);
        if uni && r == 0 {
            let cat = rng.pick(CATEGORY_SAMPLES);
            push_cp(&mut s, *rng.pick(cat.1));
        } else if uni && r == 1 {
            s.push_str(rng.pick(ZWJ_SEQS));
        } else if uni && r == 2 {
            push_cp(&mut s, random_scalar(rng));
        } else if r == 3 {
            s.push(char::from(rng.below(128) as u8));
        } else {
            s.push_str(rng.pick(ASCII_TOKENS));
        }
    }
    s
}

fn structured(rng: &mut Rng, uni: bool) -> String {
    let lines = 1 + rng.below(12);
    let mut s = String::new();
    for _ in 0..lines {
        let indent = ["", " ", "  ", "   ", "    ", "\t", "      "][rng.below(7)];
        let prefix = [
            "", "", "# ", "### ", "> ", "> > ", "- ", "* ", "+ ", "1. ", "10) ", "- [ ] ", "- [x] ", "[^n]: ", "```\n",
            "~~~py\n", "| ", "---", "***", "> - ",
        ][rng.below(20)];
        s.push_str(indent);
        s.push_str(prefix);
        s.push_str(&soup(rng, 8, uni));
        s.push_str(["\n", "\n", "\r\n", "\r", "\n\n", ""][rng.below(6)]);
        if rng.below(8) == 0 {
            s.push_str("| a | b |\n|---|:-:|\n| 1 | 2 |\n");
        }
    }
    s
}

fn random_reveal(rng: &mut Rng, src: &str) -> Option<Range> {
    let u = src.encode_utf16().count() as u32;
    match rng.below(6) {
        0 | 1 | 2 => None,
        3 => Some(Range::caret(rng.below(u as usize + 2) as u32)),
        4 => Some(Range::new(rng.below(u as usize + 2) as u32, rng.below(u as usize + 2) as u32)),
        _ => Some(Range::new(0, u.saturating_add(rng.below(3) as u32))),
    }
}

struct Stats {
    cases: usize,
    fails: usize,
    shown: usize,
}

impl Stats {
    fn run(&mut self, phase: &str, src: &str, rev: Option<Range>) {
        self.cases += 1;
        if check(src, rev).is_some() {
            self.fails += 1;
            if self.shown < 25 {
                self.shown += 1;
                let (m, mr) = minimize(src, rev);
                let (e, a) = check(&m, mr).unwrap_or_default();
                println!("[MISMATCH] phase={phase} input={m:?} reveal={mr:?}\n  expected: {e}\n  actual:   {a}");
            }
        }
    }
}

// Every non-ASCII code point where char::is_alphanumeric or char::is_whitespace changes value.
fn transition_points() -> Vec<u32> {
    let mut pts = vec![];
    let mut prev: Option<(bool, bool)> = None;
    for cp in 0x80u32..0x110000 {
        if let Some(c) = char::from_u32(cp) {
            let cur = (c.is_alphanumeric(), c.is_whitespace());
            if prev != Some(cur) {
                if cp > 0x80 {
                    pts.push(cp - 1);
                }
                pts.push(cp);
            }
            prev = Some(cur);
        }
    }
    pts.retain(|&p| char::from_u32(p).is_some());
    pts.dedup();
    pts
}

fn flank_templates(c: char) -> Vec<String> {
    vec![
        format!("{c}_a_{c}"),
        format!("{c}*a*{c}"),
        format!("a{c}**b**{c}a"),
        format!("x_{c}_y"),
        format!("{c}~~a~~{c}"),
        format!("*{c}*"),
        format!("__{c}a__"),
    ]
}

// C-boundary contract checks (fail-closed behaviour of the exported entry point).
fn contract_checks() -> usize {
    let mut bad = 0;
    let sample = "# Hello **world**";
    let exp = wire::style(sample, None);
    let mut tiny = [0u8; 4];
    let rc = raw_call(sample.as_bytes(), false, 0, 0, &mut tiny, 4);
    if rc != -(exp.len() as i64) {
        println!("[CONTRACT] cap=4 expected -{} got {rc}", exp.len());
        bad += 1;
    }
    let mut empty: [u8; 0] = [];
    let rc = raw_call(sample.as_bytes(), false, 0, 0, &mut empty, 0);
    if rc != -(exp.len() as i64) {
        println!("[CONTRACT] NULL out expected -{} got {rc}", exp.len());
        bad += 1;
    }
    let mut big = vec![0u8; 4096];
    for (name, bytes, cap, has, rs, re) in [
        ("negative out_cap", sample.as_bytes(), -1i64, false, 0i64, 0i64),
        ("negative src_len", sample.as_bytes(), 4096, false, 0, 0),
        ("src_len > 256 MiB", sample.as_bytes(), 4096, false, 0, 0),
        ("invalid UTF-8 0xff", &b"[a](http://x/\xff\xfe)"[..], 4096, false, 0, 0),
        ("overlong UTF-8", &b"a\xc0\xafb"[..], 4096, false, 0, 0),
        ("surrogate UTF-8", &b"a\xed\xa0\x80b"[..], 4096, false, 0, 0),
        ("truncated UTF-8", &b"ab\xe2\x82"[..], 4096, false, 0, 0),
        ("above U+10FFFF", &b"\xf4\x90\x80\x80"[..], 4096, false, 0, 0),
        ("negative reveal start", sample.as_bytes(), 4096, true, -1, 3),
        ("reveal end > u32", sample.as_bytes(), 4096, true, 0, 1i64 << 32),
    ] {
        // The length guards fire before any byte is read, so the short buffer is never over-read.
        let len = match name {
            "negative src_len" => -5,
            "src_len > 256 MiB" => 268_435_457,
            _ => bytes.len() as i64,
        };
        let rc = unsafe {
            exact_md_style_wire(bytes.as_ptr(), len, has, rs, re, big.as_mut_ptr(), cap)
        };
        let err = last_error();
        if rc != 0 || err.is_empty() {
            println!("[CONTRACT] {name}: expected rc=0 + alien_last_error, got rc={rc} err={err:?}");
            bad += 1;
        }
    }
    // The library must recover after a fail-closed call.
    if check(sample, None).is_some() {
        println!("[CONTRACT] no recovery after fail-closed calls");
        bad += 1;
    }
    bad
}

fn median_ms<F: FnMut()>(mut f: F) -> f64 {
    let mut v = vec![];
    for _ in 0..3 {
        let t = Instant::now();
        f();
        v.push(t.elapsed().as_secs_f64() * 1e3);
    }
    v.sort_by(|a, b| a.partial_cmp(b).unwrap());
    v[1]
}

// Super-linear regression guard (R3 #11): Alien time at 256 KiB over 64 KiB must stay below 10x (linear is ~4x,
// quadratic ~16x; the lazy-quote case was 25x before the fix). Outputs are also checked byte for byte.
fn scaling_checks() -> usize {
    let mut bad = 0;
    let pats: [(&str, &str); 6] = [
        ("lazy quote", "> a\n"),
        ("heading+list blocks", "# h\n- a\n"),
        ("emphasis pairs", "*a* "),
        ("one-line openers", "*a"),
        ("list continuation", "- a\n  b\n"),
        ("paragraph lines", "a *b*\n"),
    ];
    for (name, unit) in pats {
        let small = unit.repeat(64 * 1024 / unit.len());
        let big = unit.repeat(256 * 1024 / unit.len());
        if check(&big, None).is_some() {
            println!("[SCALING] {name}: 256 KiB output mismatch");
            bad += 1;
            continue;
        }
        let ts = median_ms(|| {
            let _ = std::hint::black_box(call_alien(&small, None));
        });
        let tb = median_ms(|| {
            let _ = std::hint::black_box(call_alien(&big, None));
        });
        let ratio = tb / ts.max(0.001);
        println!("SCALING {name}: 64 KiB {ts:.1} ms, 256 KiB {tb:.1} ms, x{ratio:.1}");
        if ratio > 10.0 {
            println!("[SCALING] {name}: super-linear growth x{ratio:.1} > 10 for 4x input");
            bad += 1;
        }
    }
    bad
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let mut seed: u64 = 42;
    let mut cases: usize = 100_000;
    let mut max_secs: f64 = 600.0;
    let mut i = 1;
    while i + 1 < args.len() {
        match args[i].as_str() {
            "--seed" => seed = args[i + 1].parse().expect("seed"),
            "--cases" => cases = args[i + 1].parse().expect("cases"),
            "--max-secs" => max_secs = args[i + 1].parse().expect("max-secs"),
            _ => {}
        }
        i += 2;
    }
    assert_eq!(unsafe { alien_lib_init() }, 0, "alien_lib_init failed");
    let t0 = Instant::now();
    let mut st = Stats { cases: 0, fails: 0, shown: 0 };

    // Phase 1: reviewer triggers (R6 #1, #2) and quadratic-shape smoke inputs.
    for src in [
        "\r***", "\x0c___", "\x0b---", "\rhttp://youtu.be/abc", "\x0c![a](b.png)", "\x0b![a](b.png)",
        "\x0bhttp://a.b", "\x0chttp://a.b", "\rhttp://a.b", "ế_a_ế", "Ա_a_Ա", "ა_a_ა", "Ａ_a_Ａ", "²_a_²",
        "؟_a_؟", "־_a_־", "।_a_।", "a\u{0591}_b_\u{0591}a",
    ] {
        st.run("triggers", src, None);
        st.run("triggers", src, Some(Range::new(0, 2)));
    }
    let c1 = st.cases;

    // Phase 2: exhaustive 1- and 2-byte ASCII strings (all control bytes included).
    for a in 0u8..128 {
        st.run("ascii1", &(a as char).to_string(), None);
        for b in 0u8..128 {
            let s: String = [a as char, b as char].iter().collect();
            st.run("ascii2", &s, None);
        }
    }
    let c2 = st.cases;

    // Phase 3: every is_alphanumeric / is_whitespace transition boundary in flanking templates.
    let pts = transition_points();
    for &cp in &pts {
        let c = char::from_u32(cp).unwrap();
        for t in flank_templates(c) {
            st.run("unicode-boundary", &t, None);
        }
    }
    let c3 = st.cases;

    // Phase 4: general-category samples and ZWJ / combining sequences in flanking + block contexts.
    for (_, cps) in CATEGORY_SAMPLES {
        for &cp in *cps {
            if let Some(c) = char::from_u32(cp) {
                for t in flank_templates(c) {
                    st.run("category", &t, None);
                }
                for t in [
                    format!("{c}***"), format!("{c}http://a.b"), format!("{c}![a](b.png)"), format!("[{c}](u{c})"),
                    format!("- {c}\n  {c}"), format!("`{c}`"), format!("<a{c}b>"), format!("x {c}https://a.b/{c} y"),
                ] {
                    st.run("category", &t, None);
                }
            }
        }
    }
    for z in ZWJ_SEQS {
        for t in [format!("{z}_a_{z}"), format!("**{z}**"), format!("# {z} *x*"), format!("[{z}](h)")] {
            st.run("zwj", &t, Some(Range::new(1, 3)));
        }
    }
    let c4 = st.cases;

    // Phase 5: random structured + token soup until the case budget or time limit.
    let mut rng = Rng(seed);
    let mut timed_out = false;
    while st.cases < cases {
        if t0.elapsed().as_secs_f64() > max_secs {
            timed_out = true;
            break;
        }
        let k = rng.below(10);
        let src = match k {
            0 | 1 | 2 => structured(&mut rng, k != 0),
            3 => soup(&mut rng, 6, false),
            4 => soup(&mut rng, 200, true),
            _ => soup(&mut rng, 40, true),
        };
        let rev = random_reveal(&mut rng, &src);
        st.run("random", &src, rev);
    }

    let bad = contract_checks() + scaling_checks();
    println!(
        "FUZZ seed={seed} cases={} (triggers={} ascii={} unicode-boundary={} ({} points) category={} random={}) mismatches={} contract_or_scaling_violations={bad} elapsed={:.1}s{}",
        st.cases,
        c1,
        c2 - c1,
        c3 - c2,
        pts.len(),
        c4 - c3,
        st.cases - c4,
        st.fails,
        t0.elapsed().as_secs_f64(),
        if timed_out { " TIMED_OUT" } else { "" }
    );
    unsafe {
        alien_lib_shutdown();
    }
    if st.fails > 0 || bad > 0 || timed_out {
        std::process::exit(1);
    }
}
