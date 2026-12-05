// Regenerates the exact_md.aln Unicode tables from the host rustc's own char predicates.
// Line 1: alnum-range-tbl hex literal (sorted non-ASCII char::is_alphanumeric ranges, 6+6 hex digits each).
// Line 2: non-ASCII char::is_whitespace code points (must equal unicode-ws-p in exact_md.aln).
// run_poc.aln compiles this with rustc and fails if exact_md.aln is out of sync.
fn main() {
    let mut ranges: Vec<(u32, u32)> = vec![];
    let mut ws = vec![];
    for cp in 0x80u32..0x110000 {
        if let Some(c) = char::from_u32(cp) {
            if c.is_whitespace() {
                ws.push(cp.to_string());
            }
            if c.is_alphanumeric() {
                if let Some(l) = ranges.last_mut() {
                    if l.1 + 1 == cp {
                        l.1 = cp;
                        continue;
                    }
                }
                ranges.push((cp, cp));
            }
        }
    }
    let mut s = String::new();
    for (a, b) in &ranges {
        s.push_str(&format!("{a:06x}{b:06x}"));
    }
    println!("{s}");
    println!("{}", ws.join(","));
}
