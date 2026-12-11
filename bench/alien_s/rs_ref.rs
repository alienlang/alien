//! Matched Rust 2021 #![no_std] reference implementations of the 5 canonical bare-metal leaves.
//! Uses idiomatic checked slice reads so bounds-check discipline matches Typed Alien-S.

#![no_std]

use core::convert::TryInto;

#[inline(always)]
fn slice_from_raw<'a>(ptr: *const u8, len: i64) -> &'a [u8] {
    if len <= 0 {
        &[]
    } else {
        unsafe { core::slice::from_raw_parts(ptr, len as usize) }
    }
}

#[inline(always)]
fn load_u64(s: &[u8], i: usize) -> u64 {
    u64::from_le_bytes(s[i..i + 8].try_into().unwrap())
}

#[inline(always)]
fn load_u32(s: &[u8], i: usize) -> u32 {
    u32::from_le_bytes(s[i..i + 4].try_into().unwrap())
}

#[inline(always)]
fn load_u16(s: &[u8], i: usize) -> u16 {
    u16::from_le_bytes(s[i..i + 2].try_into().unwrap())
}

#[no_mangle]
pub extern "C" fn rs_cmp_bytes(
    a_ptr: *const u8,
    a_len: i64,
    b_ptr: *const u8,
    b_len: i64,
) -> i64 {
    let a = slice_from_raw(a_ptr, a_len);
    let b = slice_from_raw(b_ptr, b_len);
    let la = a.len();
    let lb = b.len();
    let lim = if la < lb { la } else { lb };
    let tie = if la < lb {
        -1
    } else if la > lb {
        1
    } else {
        0
    };
    let mut i: usize = 0;

    if lim >= 8 {
        let last = lim - 8;
        while i < last {
            if load_u64(a, i) != load_u64(b, i) {
                break;
            }
            i += 8;
        }
        if i > last {
            i = last;
        }
        let wa = load_u64(a, i);
        let wb = load_u64(b, i);
        let x = wa ^ wb;
        if x != 0 {
            const LOW7: u64 = 0x7f7f_7f7f_7f7f_7f7f;
            let y = ((x & LOW7).wrapping_add(LOW7) | x) & !LOW7;
            let f = y & y.wrapping_neg();
            let m = (f << 1).wrapping_sub(1);
            return if (wa & m) < (wb & m) { -1 } else { 1 };
        }
        return tie;
    }

    if lim >= 4 && load_u32(a, 0) == load_u32(b, 0) {
        i = 4;
    }
    while i < lim {
        let ca = a[i];
        let cb = b[i];
        if ca != cb {
            return if ca < cb { -1 } else { 1 };
        }
        i += 1;
    }
    tie
}

#[no_mangle]
pub extern "C" fn rs_eq_bytes(
    a_ptr: *const u8,
    a_len: i64,
    b_ptr: *const u8,
    b_len: i64,
) -> i64 {
    if a_len != b_len {
        return 0;
    }
    let a = slice_from_raw(a_ptr, a_len);
    let b = slice_from_raw(b_ptr, b_len);
    let n = a.len();
    let mut i: usize = 0;
    if n >= 8 {
        let last = n - 8;
        while i < last {
            if load_u64(a, i) != load_u64(b, i) {
                return 0;
            }
            i += 8;
        }
        return if load_u64(a, last) == load_u64(b, last) {
            1
        } else {
            0
        };
    }
    if n >= 4 {
        return if load_u32(a, 0) == load_u32(b, 0) && load_u32(a, n - 4) == load_u32(b, n - 4) {
            1
        } else {
            0
        };
    }
    if n >= 2 {
        return if load_u16(a, 0) == load_u16(b, 0) && load_u16(a, n - 2) == load_u16(b, n - 2) {
            1
        } else {
            0
        };
    }
    if n == 1 {
        return if a[0] == b[0] { 1 } else { 0 };
    }
    1
}

#[no_mangle]
pub extern "C" fn rs_find_byte(
    bytes_ptr: *const u8,
    bytes_len: i64,
    start: i64,
    target: i64,
) -> i64 {
    let bytes = slice_from_raw(bytes_ptr, bytes_len);
    let n = bytes.len();
    let mut i: usize = if start < 0 { 0 } else { start as usize };
    if (target as u64) > 255 {
        return -1;
    }
    let tgt = target as u8;
    if n >= 8 {
        let last = n - 8;
        const ONES: u64 = 0x0101_0101_0101_0101;
        const HIGHS: u64 = 0x8080_8080_8080_8080;
        let pat = (tgt as u64).wrapping_mul(ONES);
        while i <= last {
            let x = load_u64(bytes, i) ^ pat;
            let hit = x.wrapping_sub(ONES) & !x & HIGHS;
            if hit != 0 {
                return (i + ((hit.trailing_zeros() as usize) >> 3)) as i64;
            }
            i += 8;
        }
    }
    while i < n {
        if bytes[i] == tgt {
            return i as i64;
        }
        i += 1;
    }
    -1
}

#[no_mangle]
pub extern "C" fn rs_scan_dec_exp(s_ptr: *const u8, s_len: i64, pos: i64) -> i64 {
    let s = slice_from_raw(s_ptr, s_len);
    let n = s.len();
    if pos < 0 || (pos as usize) >= n {
        return 0;
    }
    let mut i = pos as usize;
    let ce = s[i];
    if ce != 101 && ce != 69 {
        return 0;
    }
    let mut e_val: i64 = 0;
    let mut e_neg: bool = false;
    i += 1;
    if i < n {
        let ce1 = s[i];
        if ce1 == 45 {
            e_neg = true;
            i += 1;
        } else if ce1 == 43 {
            i += 1;
        }
    }
    while i < n {
        let d = (s[i] as i64 - 48) as u64;
        if d > 9 {
            return if e_neg { -e_val } else { e_val };
        }
        if e_val <= 100_000_000_000_000 {
            e_val = e_val.wrapping_mul(10).wrapping_add(d as i64);
        }
        i += 1;
    }
    if e_neg { -e_val } else { e_val }
}

#[no_mangle]
pub extern "C" fn rs_crc32c_sw(buf_ptr: *const u8, buf_len: i64) -> i64 {
    let buf = slice_from_raw(buf_ptr, buf_len);
    let mut crc: u64 = 0xffff_ffff;
    let mut i: usize = 0;
    while i < buf.len() {
        crc ^= buf[i] as u64;
        let mut k = 0;
        while k < 8 {
            crc = (crc >> 1) ^ (0x82f6_3b78 & 0u64.wrapping_sub(crc & 1));
            k += 1;
        }
        i += 1;
    }
    (crc ^ 0xffff_ffff) as i64
}
