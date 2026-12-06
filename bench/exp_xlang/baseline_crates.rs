// Rust comparator for the Unicode workloads through the unicode-normalization and unicode-segmentation crates.
// The harness compiles the crates with plain rustc from a local directory of their unpacked sources.
use std::fmt::Write;
use std::{env, fs};
use unicode_normalization::{is_nfc_quick, IsNormalized, UnicodeNormalization};
use unicode_segmentation::UnicodeSegmentation;

// Quick check first (the crate's fast path for text that is already NFC), then a full composition.
fn nfc(s: &str) -> Vec<u8> {
    if is_nfc_quick(s.chars()) == IsNormalized::Yes {
        s.as_bytes().to_vec()
    } else {
        s.nfc().collect::<String>().into_bytes()
    }
}

// Count clusters; the untimed verification also writes every cluster's byte length.
fn graphemes(s: &str, verify: bool) -> Vec<u8> {
    if !verify {
        return format!("{}\n", s.graphemes(true).count()).into_bytes();
    }
    let lens: Vec<u8> = s.graphemes(true).map(|g| g.len() as u8).collect();
    let mut out = format!("{}\n", lens.len()).into_bytes();
    out.extend_from_slice(&lens);
    out
}

fn main() {
    let mut args = env::args().skip(1);
    let work = args.next().expect("workload");
    let input = String::from_utf8(fs::read(args.next().expect("input")).expect("read input")).expect("UTF-8 input");
    let file = args.next();
    let out = match work.as_str() {
        "nfc" | "nfc-from-nfd" => nfc(&input),
        "nfd" => input.nfd().collect::<String>().into_bytes(),
        "graphemes" => graphemes(&input, file.is_some()),
        _ => panic!("unknown benchmark: {work}"),
    };
    if let Some(file) = file {
        fs::write(file, out).expect("write verification output");
    } else {
        let mut hex = String::with_capacity(128);
        for i in 0..64 {
            write!(hex, "{:02x}", out[i * (out.len() - 1) / 63]).unwrap();
        }
        println!("{}:{hex} 0", out.len());
    }
}
