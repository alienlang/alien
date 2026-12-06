// bench/browser/baseline_browser.rs -- Self-contained Rust (-C opt-level=3) competitive browser baseline
use std::process::Command;
use std::time::Instant;

#[derive(Clone)]
struct Card { x: i32, y: i32, w: i32, h: i32, title: String }

fn parse_cards(s: &str) -> Vec<Card> {
    let b = s.as_bytes();
    let n = b.len();
    let mut out = Vec::with_capacity(200);
    let mut i = 0;
    while i + 4 < n {
        if b[i] == b'<' && b[i+1] == b'h' && b[i+2] == b'3' && b[i+3] == b'>' {
            let mut j = i + 4;
            while j < n && b[j] != b'<' { j += 1; }
            out.push(Card { x: 0, y: 0, w: 0, h: 0, title: s[i+4..j].to_string() });
            i = j;
        } else {
            i += 1;
        }
    }
    out
}

fn layout_grid(cs: &mut [Card], vw: i32) {
    let (pad, gap) = (16, 8);
    let inner = vw - 2 * pad;
    let cols = (inner / 228).max(1);
    let cw = (inner - (cols - 1) * gap) / cols;
    let ch = 72;
    for (idx, c) in cs.iter_mut().enumerate() {
        let col = (idx as i32) % cols;
        let row = (idx as i32) / cols;
        c.x = pad + col * (cw + gap);
        c.y = 80 + row * (ch + gap);
        c.w = cw;
        c.h = ch;
    }
}

fn fill_rect(buf: &mut [u8], w: i32, h: i32, cx0: i32, cy0: i32, cx1: i32, cy1: i32,
             rx0: i32, ry0: i32, rx1: i32, ry1: i32, rgba: u32) {
    let x0 = rx0.max(cx0).max(0);
    let y0 = ry0.max(cy0).max(0);
    let x1 = rx1.min(cx1).min(w);
    let y1 = ry1.min(cy1).min(h);
    if x0 >= x1 || y0 >= y1 { return; }
    let px = [(rgba >> 24) as u8, (rgba >> 16) as u8, (rgba >> 8) as u8, (rgba & 255) as u8];
    for y in y0..y1 {
        let row = &mut buf[((y * w + x0) as usize * 4)..((y * w + x1) as usize * 4)];
        for chunk in row.chunks_exact_mut(4) { chunk.copy_from_slice(&px); }
    }
}

fn tile_hashes(cs: &[Card]) -> [u32; 15] {
    let mut out = [0u32; 15];
    for ty in 0..3 {
        for tx in 0..5 {
            let (x0, y0, x1, y1) = (tx * 256, ty * 256, tx * 256 + 256, ty * 256 + 256);
            let mut h: u32 = 2166136261;
            for c in cs {
                if c.x < x1 && c.x + c.w > x0 && c.y < y1 && c.y + c.h > y0 {
                    h = (h ^ (c.x as u32)).wrapping_mul(16777619);
                    h = (h ^ (c.y as u32)).wrapping_mul(16777619);
                    for &by in c.title.as_bytes() { h = (h ^ (by as u32)).wrapping_mul(16777619); }
                }
            }
            out[(ty * 5 + tx) as usize] = h;
        }
    }
    out
}

fn paint_region(buf: &mut [u8], cx0: i32, cy0: i32, cx1: i32, cy1: i32, cs: &[Card]) {
    fill_rect(buf, 1280, 720, cx0, cy0, cx1, cy1, 0, 0, 1280, 720, 0x0e1116ff);
    for c in cs {
        let (x0, y0, x1, y1) = (c.x, c.y, c.x + c.w, c.y + c.h);
        if x1 <= cx0 || x0 >= cx1 || y1 <= cy0 || y0 >= cy1 { continue; }
        fill_rect(buf, 1280, 720, cx0, cy0, cx1, cy1, x0, y0, x1, y1, 0x161b22ff);
        fill_rect(buf, 1280, 720, cx0, cy0, cx1, cy1, x0, y0, x1, y0 + 1, 0x30363dff);
        fill_rect(buf, 1280, 720, cx0, cy0, cx1, cy1, x0, y1 - 1, x1, y1, 0x30363dff);
        fill_rect(buf, 1280, 720, cx0, cy0, cx1, cy1, x0 + 10, y0 + 14, x0 + 90, y0 + 24, 0xe6edf3ff);
    }
}

fn main() {
    let mut html = String::from("<!doctype html><html><head><title>Bench 200</title><style>body{background:#0e1116;color:#e6edf3;padding:16px}.card{background:#161b22;padding:10px;border-radius:6px}</style></head><body><h1>Benchmark Corpus</h1><div class=\"grid\">");
    for i in 0..200 {
        html.push_str(&format!("<div class=\"card\"><h3>Card #{}</h3><p>Deterministic Q4 grid layout and capability audit.</p></div>", i));
    }
    html.push_str("</div></body></html>");

    let mut sink: u64 = 0;
    let t0 = Instant::now();
    let mut cards = Vec::new();
    for _ in 0..200 { cards = parse_cards(&html); sink += cards.len() as u64; }
    let d_parse = t0.elapsed().as_nanos() / 200_000;

    let t1 = Instant::now();
    for _ in 0..2000 { layout_grid(&mut cards, 1280); sink += cards[199].y as u64; }
    let d_lay = t1.elapsed().as_nanos() / 2000;

    let mut buf = vec![0u8; 1280 * 720 * 4];
    let mut th0 = [0u32; 15];
    let t2 = Instant::now();
    for _ in 0..40 {
        th0 = tile_hashes(&cards);
        paint_region(&mut buf, 0, 0, 1280, 720, &cards);
        sink += th0[0] as u64;
    }
    let d_paint = t2.elapsed().as_nanos() / 40_000;

    cards[0].title = String::from("Card #0*");
    let th1 = tile_hashes(&cards);
    let t3 = Instant::now();
    for _ in 0..200 {
        for ty in 0..3 {
            for tx in 0..5 {
                if th0[(ty * 5 + tx) as usize] != th1[(ty * 5 + tx) as usize] {
                    paint_region(&mut buf, tx * 256, ty * 256, tx * 256 + 256, ty * 256 + 256, &cards);
                }
            }
        }
    }
    let d_dirty = t3.elapsed().as_nanos() / 200_000;

    let t4 = Instant::now();
    for _ in 0..20 {
        let st = Command::new("/bin/true").status().unwrap();
        sink += st.code().unwrap_or(0) as u64;
    }
    let d_proc = t4.elapsed().as_nanos() / 20_000;

    let t5 = Instant::now();
    for _ in 0..10000 {
        let mut s = 0i64;
        for i in 0..100 { s += i; }
        let out = format!("sum={}", s);
        sink += out.len() as u64;
    }
    let d_react = t5.elapsed().as_nanos() / 10000;

    println!("Rust-O3: parse={} us | layout={} ns | paint720p={} us | dirtyTile={} us | tabProc={} us | reactive={} ns (sink={})",
             d_parse, d_lay, d_paint, d_dirty, d_proc, d_react, sink);
}
