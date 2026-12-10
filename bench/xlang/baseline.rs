// Rust std-only comparator: scalar Base64 and materialized CSV.
use std::{env, fmt::Write, fs};

const ALPHABET: &[u8; 64] = b"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";

fn base64(input: &[u8]) -> Vec<u8> {
    let mut encoded = Vec::with_capacity(input.len().div_ceil(3) * 4);
    for q in input.chunks(3) {
        let a = q[0] as usize;
        let b = *q.get(1).unwrap_or(&0) as usize;
        let c = *q.get(2).unwrap_or(&0) as usize;
        encoded.extend_from_slice(&[
            ALPHABET[a >> 2],
            ALPHABET[(a & 3) << 4 | b >> 4],
            if q.len() > 1 { ALPHABET[(b & 15) << 2 | c >> 6] } else { b'=' },
            if q.len() > 2 { ALPHABET[c & 63] } else { b'=' },
        ]);
    }
    let mut inverse = [0; 256];
    for (i, c) in ALPHABET.iter().enumerate() {
        inverse[*c as usize] = i as u8;
    }
    let mut decoded = Vec::with_capacity(input.len());
    for q in encoded.chunks_exact(4) {
        let [a, b, c, d] = [q[0], q[1], q[2], q[3]].map(|x| inverse[x as usize]);
        decoded.push(a << 2 | b >> 4);
        if q[2] != b'=' { decoded.push(b << 4 | c >> 2); }
        if q[3] != b'=' { decoded.push(c << 6 | d); }
    }
    assert!(decoded == input, "base64 roundtrip mismatch");
    encoded
}

fn csv_field(input: &[u8], pos: &mut usize, cells: &mut Vec<u8>) {
    if input.get(*pos) == Some(&b'"') {
        *pos += 1;
        loop {
            let c = input[*pos];
            *pos += 1;
            if c == b'"' {
                if input.get(*pos) != Some(&b'"') { break; }
                *pos += 1;
            }
            cells.push(c);
        }
    } else {
        while let Some(&c) = input.get(*pos) {
            if matches!(c, b',' | b'\n') { break; }
            assert!(c != b'"', "unexpected CSV quote");
            cells.push(c);
            *pos += 1;
        }
    }
    cells.push(31);
}

fn csv_rows(input: &[u8], verify: bool) -> Vec<u8> {
    let (mut pos, mut count) = (0, 0);
    let mut cells = Vec::with_capacity(input.len());
    let mut packed = Vec::new();
    while pos < input.len() {
        let start = cells.len();
        loop {
            csv_field(input, &mut pos, &mut cells);
            let delim = input[pos];
            pos += 1;
            if delim == b'\n' { break; }
            assert!(delim == b',', "invalid CSV delimiter");
        }
        if verify || count % 128 == 0 {
            packed.extend_from_slice(&cells[start..]);
            packed.push(30);
        }
        count += 1;
    }
    let mut result = format!("{count}\n").into_bytes();
    result.extend(packed);
    result
}

fn main() {
    let mut args = env::args().skip(1);
    let work = args.next().expect("workload");
    let input = fs::read(args.next().expect("input")).expect("read input");
    let file = args.next();
    let out = match work.as_str() {
        "base64" => base64(&input),
        "csv" => csv_rows(&input, file.is_some()),
        "upper" => String::from_utf8(input).expect("UTF-8 input").to_uppercase().into_bytes(),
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
