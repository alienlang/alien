// Differential oracle & benchmark harness comparing Rust exact_markdown::wire::style
// against Alien libexact_md_alien.a via extern "C".
use exact_markdown::{wire, Range};
use std::env;
use std::fs;
use std::path::PathBuf;
use std::time::Instant;

extern "C" {
    fn alien_lib_init() -> i32;
    fn alien_lib_shutdown() -> i32;
    fn alien_last_error() -> *const std::ffi::c_char;
    #[cfg(not(alien_ffi_v1_packed))]
    fn exact_md_style_wire(
        src_ptr: *const u8,
        src_len: i64,
        has_reveal: bool,
        rev_start: i64,
        rev_end: i64,
        out_buf: *mut u8,
        out_cap: i64,
    ) -> i64;
    #[cfg(alien_ffi_v1_packed)]
    fn exact_md_style_wire_v1(
        src_ptr: *const u8,
        src_len: i64,
        rev_start_or_neg1: i64,
        rev_end: i64,
        out_buf: *mut u8,
        out_cap: i64,
    ) -> i64;
}

fn call_alien(src: &str, reveal: Option<Range>) -> String {
    let bytes = src.as_bytes();
    let (has_rev, rs, re) = match reveal {
        Some(r) => (true, r.start as i64, r.end as i64),
        None => (false, -1, 0),
    };
    let mut cap = (bytes.len() * 4).max(4096);
    loop {
        let mut buf = vec![0u8; cap];
        let written = unsafe {
            #[cfg(not(alien_ffi_v1_packed))]
            {
                exact_md_style_wire(
                    bytes.as_ptr(),
                    bytes.len() as i64,
                    has_rev,
                    rs,
                    re,
                    buf.as_mut_ptr(),
                    cap as i64,
                )
            }
            #[cfg(alien_ffi_v1_packed)]
            {
                let _ = has_rev;
                exact_md_style_wire_v1(
                    bytes.as_ptr(),
                    bytes.len() as i64,
                    rs,
                    re,
                    buf.as_mut_ptr(),
                    cap as i64,
                )
            }
        };
        if written >= 0 {
            buf.truncate(written as usize);
            return String::from_utf8(buf).expect("Alien JSON must be valid UTF-8");
        }
        let needed = (-written) as usize;
        assert!(needed > cap, "Alien returned invalid negative size {written}");
        cap = needed;
    }
}

fn diff_case(name: &str, src: &str, reveal: Option<Range>) -> Result<(), String> {
    let expected = wire::style(src, reveal);
    let actual = call_alien(src, reveal);
    if expected != actual {
        let mut diff_pos = 0;
        for (i, (a, b)) in expected.bytes().zip(actual.bytes()).enumerate() {
            if a != b {
                diff_pos = i;
                break;
            }
            diff_pos = i + 1;
        }
        let lo = diff_pos.saturating_sub(40);
        let e_hi = (diff_pos + 80).min(expected.len());
        let a_hi = (diff_pos + 80).min(actual.len());
        return Err(format!(
            "MISMATCH in {name} at byte {diff_pos} (expected len {}, actual len {}):\n  expected: {:?}\n  actual:   {:?}",
            expected.len(),
            actual.len(),
            &expected[lo..e_hi],
            &actual[lo..a_hi]
        ));
    }
    Ok(())
}

fn corpus() -> Vec<(&'static str, &'static str, Option<Range>)> {
    vec![
        ("empty", "", None),
        ("blank_lines", "\n\n   \n\t\n", None),
        ("plain_para", "Hello world.\nSecond line.\n\nThird para.", None),
        ("crlf", "Hello\r\nworld\r\n\r\n# Heading\r\n", None),
        ("headings_1_6", "# H1\n## H2\n### H3\n#### H4\n##### H5\n###### H6\n####### NotH7\n   ## Indented\n    ## TooIndented\n#", None),
        ("rules", "---\n***\n___\n - - - \n--\n---a", None),
        ("fenced_backtick", "```rust\nlet x = 1;\n```\n", None),
        ("fenced_tilde_unclosed", "~~~~python\ndef f():\n    pass\n", None),
        ("fenced_reveal_group", "```js\nconst a = 1;\n```\n", Some(Range::new(8, 10))),
        ("quotes_nested", "> level 1\n> > level 2\n>>> level 3\nlazy continuation\n\n> quoted heading\n> # H1", None),
        ("lists_bullets_ordered", "- one\n  * two\n    + three\n1. first\n2) second\n1234567890. too_long", None),
        ("tasks", "- [ ] todo\n- [x] done\n- [X] DONE\n- [ ]no_space\n1. [x] ordered_not_task", None),
        ("list_tabs", "\t- tabbed\n-\t\tindented_code_rule", None),
        ("table_basic", "| a | b |\n|---|---|\n| 1 | 2 |\n| 3 | 4 |\n\nAfter.", None),
        ("table_not_quoted", "> | a | b |\n> |---|---|\n> | 1 | 2 |", None),
        ("footnotes", "See [^b] and [^a] and [^b].\n\n[^a]: First ref second.\n[^c]: Unreferenced.\n[^b]: Second ref first.", None),
        ("footnotes_reveal", "Text [^1] here.\n\n[^1]: Def.", Some(Range::new(5, 9))),
        ("code_spans", "`a` `` `b` `` ` c ` `  ` `` ` `` `unclosed ``two``", None),
        ("emphasis_basic", "*em* **strong** ***both*** _em_ __strong__ ___both___", None),
        ("emphasis_intraword", "foo_bar_baz foo*bar*baz a_b_c *a*b*c*", None),
        ("emphasis_thirds", "***a*** **a*b** *a**b* ___a___", None),
        ("strikethrough", "~~strike~~ ~single~ ~~~triple~~~ ~~nested *em*~~", None),
        ("links_basic", "[label](https://example.com) [t](https://ex.com \"title\") [a](<https://ex.com/a b> 't2')", None),
        ("links_parens_escapes", "[wiki](https://en.wikipedia.org/wiki/Rust_(lang)) [esc](https://ex.com/a\\)b)", None),
        ("links_nested", "[**bold** `code` *em*](https://example.com)", None),
        ("links_multiline_closer", "[label](https://example.com\n\"title\")", None),
        ("images", "Inline ![alt](pic.png) text.\n\n![Lone image](hero.jpg)\n\n![Clip](movie.mp4?t=1)", None),
        ("embeds", "https://youtu.be/dQw4w9WgXcQ\n\nhttps://www.youtube.com/watch?v=abc_123&t=42s\n\nhttps://x.com/user/status/123456\n\nhttps://instagram.com/reel/XYZ_1\n\nhttps://tiktok.com/@user/video/98765\n\n[Watch](<https://youtu.be/abc\\_123>)", None),
        ("autolinks", "<https://example.com/a> <user@example.com> <not a link> <@bad> <bad@>", None),
        ("bare_urls", "Visit https://example.com/foo_(bar). Or (http://a.b/c)! Not xhttps://no.com", None),
        ("escapes", "\\*not em\\* \\`not code\\` \\[not link\\](x) \\\\backslash \\a", None),
        ("astral_utf16", "# 🚀 Title\n\nHello 👩🏽‍💻 **bold 🚀** and *café naïve 日本語* [link](https://ex.com/🚀).", None),
        ("astral_reveal", "🚀 **bold** 🚀", Some(Range::new(3, 5))),
        ("reveal_caret_heading", "# Hello *world*", Some(Range::caret(2))),
        ("reveal_bullet_task_rule", "- item\n\n- [x] task\n\n---", Some(Range::new(0, 25))),
        ("reveal_oob", "short", Some(Range::new(100, 200))),
        ("json_escaping", "[quote](https://ex.com/\"a\"\\b\x07c)", None),
        ("malformed_brackets", "[[[[[[[unclosed [a](unclosed ![img](no_close", None),
        ("malformed_autolinks", "<<<<<a<b>> <http://> <a@b", None),
        ("malformed_backticks", "` `` ``` ```` `````", None),
    ]
}

// JSON string literal for dump files (reuses the reference crate's own escaper).
fn jstr(s: &str) -> String {
    let mut out = String::new();
    wire::json_string(&mut out, s);
    out
}

fn median(xs: &mut Vec<f64>) -> f64 {
    xs.sort_by(|a, b| a.partial_cmp(b).unwrap());
    let n = xs.len();
    if n == 0 {
        0.0
    } else if n % 2 == 1 {
        xs[n / 2]
    } else {
        (xs[n / 2 - 1] + xs[n / 2]) / 2.0
    }
}

fn main() {
    let args: Vec<String> = env::args().collect();
    let mut docs_dir: Option<PathBuf> = None;
    let mut dump_dir: Option<PathBuf> = None;
    let mut expect_docs: Option<usize> = None;
    let mut bench_iters: usize = 5;
    let mut i = 1;
    while i < args.len() {
        if args[i] == "--docs-dir" && i + 1 < args.len() {
            docs_dir = Some(PathBuf::from(&args[i + 1]));
            i += 2;
        } else if args[i] == "--dump-expected" && i + 1 < args.len() {
            dump_dir = Some(PathBuf::from(&args[i + 1]));
            i += 2;
        } else if args[i] == "--expect-docs" && i + 1 < args.len() {
            expect_docs = Some(args[i + 1].parse().expect("--expect-docs N"));
            i += 2;
        } else if args[i] == "--iters" && i + 1 < args.len() {
            bench_iters = args[i + 1].parse::<usize>().unwrap_or(5).max(1);
            i += 2;
        } else {
            eprintln!("[FAIL] unknown or incomplete argument: {}", args[i]);
            std::process::exit(2);
        }
    }
    if let Some(d) = &dump_dir {
        fs::create_dir_all(d).expect("create --dump-expected dir");
    }

    let init_rc = unsafe { alien_lib_init() };
    assert_eq!(init_rc, 0, "alien_lib_init failed: {init_rc}");

    // Test -needed buffer-too-small protocol explicitly.
    {
        let sample = "# Hello **world**";
        let expected = wire::style(sample, None);
        let mut tiny = [0u8; 4];
        let rc = unsafe {
            #[cfg(not(alien_ffi_v1_packed))]
            {
                exact_md_style_wire(
                    sample.as_ptr(),
                    sample.len() as i64,
                    false,
                    0,
                    0,
                    tiny.as_mut_ptr(),
                    4,
                )
            }
            #[cfg(alien_ffi_v1_packed)]
            {
                exact_md_style_wire_v1(
                    sample.as_ptr(),
                    sample.len() as i64,
                    -1,
                    0,
                    tiny.as_mut_ptr(),
                    4,
                )
            }
        };
        assert_eq!(
            rc,
            -(expected.len() as i64),
            "expected -needed = -{}, got {rc} (alien_last_error={:?})",
            expected.len(),
            unsafe {
                let p = alien_last_error();
                if p.is_null() { "" } else { std::ffi::CStr::from_ptr(p).to_str().unwrap_or("<utf8>") }
            }
        );
    }

    let cases = corpus();
    let mut pass = 0usize;
    let mut fail = 0usize;
    for (name, src, rev) in &cases {
        match diff_case(name, src, *rev) {
            Ok(()) => pass += 1,
            Err(e) => {
                eprintln!("[FAIL] {e}");
                fail += 1;
            }
        }
    }
    println!("CORPUS_PASS={pass} CORPUS_FAIL={fail}");
    if let Some(d) = &dump_dir {
        let mut out = String::new();
        for (name, src, rev) in &cases {
            let rev_s = match rev {
                Some(r) => format!("[{},{}]", r.start, r.end),
                None => "null".to_string(),
            };
            out.push_str(&format!(
                "{{\"name\":{},\"src\":{},\"rev\":{},\"exp\":{}}}\n",
                jstr(name),
                jstr(src),
                rev_s,
                jstr(&wire::style(src, *rev))
            ));
        }
        fs::write(d.join("corpus.jsonl"), out).expect("write corpus.jsonl");
    }

    let mut doc_pass = 0usize;
    let mut doc_fail = 0usize;
    let mut doc_count = 0usize;
    let mut rust_list: Vec<f64> = vec![];
    let mut alien_list: Vec<f64> = vec![];
    let mut ratios: Vec<f64> = vec![];

    if let Some(dir) = docs_dir {
        if !dir.is_dir() {
            eprintln!("[FAIL] --docs-dir {} is not a directory", dir.display());
            std::process::exit(1);
        }
        let mut entries: Vec<PathBuf> = fs::read_dir(&dir)
            .unwrap()
            .filter_map(|e| e.ok().map(|e| e.path()))
            .filter(|p| p.extension().and_then(|s| s.to_str()) == Some("md"))
            .collect();
        entries.sort();
        for path in entries {
            doc_count += 1;
            let name = path.file_name().unwrap().to_string_lossy().to_string();
            let src = fs::read_to_string(&path).unwrap();
            if let Some(d) = &dump_dir {
                fs::write(d.join(format!("{name}.json")), wire::style(&src, None)).expect("write expected doc json");
            }
            match diff_case(&name, &src, None) {
                Ok(()) => {
                    doc_pass += 1;
                    // Every document gets the same iteration count; Rust and Alien runs alternate so host
                    // load drifts hit both sides, and the per-document time is the median iteration.
                    let mut rs: Vec<f64> = vec![];
                    let mut al: Vec<f64> = vec![];
                    for _ in 0..bench_iters {
                        let t0 = Instant::now();
                        let _ = std::hint::black_box(wire::style(&src, None));
                        rs.push(t0.elapsed().as_secs_f64() * 1e6);
                        let t1 = Instant::now();
                        let _ = std::hint::black_box(call_alien(&src, None));
                        al.push(t1.elapsed().as_secs_f64() * 1e6);
                    }
                    let rust_us = median(&mut rs);
                    let alien_us = median(&mut al);
                    let ratio = if rust_us > 0.0 { alien_us / rust_us } else { 0.0 };
                    rust_list.push(rust_us);
                    alien_list.push(alien_us);
                    ratios.push(ratio);
                    println!(
                        "DOC {name} bytes={} rust_us={:.1} alien_us={:.1} ratio={:.2}x",
                        src.len(),
                        rust_us,
                        alien_us,
                        ratio
                    );
                }
                Err(e) => {
                    eprintln!("[FAIL] {e}");
                    doc_fail += 1;
                }
            }
        }
    }

    let n = rust_list.len() as f64;
    let mean_rust = if n > 0.0 { rust_list.iter().sum::<f64>() / n } else { 0.0 };
    let mean_alien = if n > 0.0 { alien_list.iter().sum::<f64>() / n } else { 0.0 };
    let mean_ratio = if n > 0.0 { ratios.iter().sum::<f64>() / n } else { 0.0 };
    let median_ratio = median(&mut ratios.clone());
    let slower = ratios.iter().filter(|r| **r > 1.0).count();
    println!(
        "DOCS_PASS={doc_pass} DOCS_FAIL={doc_fail} MEAN_RUST_US={mean_rust:.1} MEAN_ALIEN_US={mean_alien:.1} RATIO_OF_MEANS={:.2}x MEAN_RATIO={mean_ratio:.2}x MEDIAN_RATIO={median_ratio:.2}x ALIEN_SLOWER_DOCS={slower}/{} ITERS={bench_iters}",
        if mean_rust > 0.0 { mean_alien / mean_rust } else { 0.0 },
        ratios.len()
    );
    let mut docs_bad = false;
    if let Some(want) = expect_docs {
        if doc_count != want || doc_pass != want {
            eprintln!("[FAIL] expected {want} documents to pass, found {doc_count} documents with {doc_pass} passing");
            docs_bad = true;
        }
    }

    unsafe {
        alien_lib_shutdown();
    }

    if fail > 0 || doc_fail > 0 || docs_bad {
        std::process::exit(1);
    }
}
