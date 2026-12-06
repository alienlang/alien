//! Optional Rust in-memory reference decoders for exp_xlang.
use std::{env, fs, io::Read};

const LIMIT: usize = 64 << 20;

fn decode(work: &str, wire: &[u8]) -> Vec<u8> {
    if work.starts_with("zstd-") {
        let size = zstd::zstd_safe::get_frame_content_size(wire)
            .expect("valid Zstandard frame header")
            .expect("declared Zstandard content size");
        assert!(size <= LIMIT as u64, "Zstandard fixture exceeds limit");
        return zstd::bulk::decompress(wire, size as usize).expect("Zstandard decode");
    }
    assert!(work.starts_with("lz4") && wire.len() >= 15 && wire[4] & 8 != 0);
    let size = u64::from_le_bytes(wire[6..14].try_into().unwrap());
    assert!(size <= LIMIT as u64, "LZ4 fixture exceeds limit");
    let mut dst = Vec::with_capacity(size as usize + 1);
    lz4_flex::frame::FrameDecoder::new(wire)
        .take(size + 1)
        .read_to_end(&mut dst)
        .expect("LZ4 decode");
    assert_eq!(dst.len(), size as usize);
    dst
}

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    if args.len() == 1 && args[0] == "--version" {
        println!("zstd 0.13.3; lz4_flex 0.14.2");
        return;
    }
    assert!((2..=3).contains(&args.len()), "codec reference: WORK INPUT [VERIFY]");
    let wire = fs::read(&args[1]).expect("read fixture");
    let dst = decode(&args[0], &wire);
    if let Some(out) = args.get(2) {
        fs::write(out, &dst).expect("write oracle output");
    } else {
        assert!(!dst.is_empty());
        print!("{}:", dst.len());
        for i in 0..64 {
            print!("{:02x}", dst[i * (dst.len() - 1) / 63]);
        }
        println!(" 0");
    }
}
