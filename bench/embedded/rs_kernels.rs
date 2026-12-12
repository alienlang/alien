// Matched Rust no_std baseline for examples/wasm_embedded/{dsp_signal,interlock_fsm,crc8_frame,power_budget}.aln.
// Compiled with rustc -O --crate-type=lib --emit=obj -C panic=abort -C opt-level=3.
#![no_std]

#[inline(always)]
fn pack5(ind: i64, sens: i64, therm: i64, flt: i64, tok: i64) -> i64 {
    (ind & 1) | ((sens & 1) << 1) | ((therm & 1) << 2) | ((flt & 1) << 3) | ((tok & 1) << 4)
}

#[no_mangle]
pub extern "C" fn rs_dsp_ring_fold(seed: i64, count: i64) -> i64 {
    let mut acc = seed;
    let mut i = 0i64;
    while i < count {
        let v = (i.wrapping_mul(37).wrapping_add(13)) & 1023;
        acc = (acc.wrapping_mul(31).wrapping_add(v)) & 1073741823;
        i += 1;
    }
    acc
}

#[no_mangle]
pub extern "C" fn rs_interlock_step(st: i64, act: i64) -> i64 {
    let ind = st & 1;
    let sens = (st >> 1) & 1;
    let therm = (st >> 2) & 1;
    let flt = (st >> 3) & 1;
    let tok = (st >> 4) & 1;
    if act == 0 {
        return if flt != 0 { pack5(ind, sens, therm, flt, tok) } else { pack5(1, sens, therm, flt, tok) };
    }
    if act == 1 { return pack5(0, 0, therm, flt, tok); }
    if act == 2 {
        if flt != 0 || therm != 0 || ind == 0 { return pack5(ind, 0, therm, flt, tok); }
        if tok != 0 { return pack5(ind, 1, therm, flt, 0); }
        return pack5(ind, 0, therm, flt, tok);
    }
    if act == 3 {
        return if flt != 0 || therm != 0 || ind == 0 {
            pack5(ind, 0, therm, flt, tok)
        } else {
            pack5(ind, 1, therm, flt, tok)
        };
    }
    if act == 4 { return pack5(ind, 0, therm, flt, tok); }
    if act == 5 {
        return if flt != 0 || therm != 0 { pack5(ind, sens, therm, flt, 0) } else { pack5(ind, sens, therm, flt, 1) };
    }
    if act == 6 { return pack5(ind, 0, 1, flt, 0); }
    if act == 7 { return pack5(0, 0, therm, 1, 0); }
    if act == 8 { return pack5(ind, 0, 0, 0, 0); }
    pack5(ind, 0, therm, flt, 0)
}

#[inline(always)]
fn rs_crc8_step(crc: i64, byte_val: i64) -> i64 {
    let mut c = (crc ^ (byte_val & 255)) & 255;
    let mut i = 0;
    while i < 8 {
        let sh = (c << 1) & 255;
        c = if (c & 128) != 0 { sh ^ 7 } else { sh };
        i += 1;
    }
    c
}

#[no_mangle]
pub extern "C" fn rs_frame_pack_hdr(msg_type: i64, seq: i64, plen: i64) -> i64 {
    let b0 = msg_type & 255;
    let b1 = seq & 255;
    let b2 = plen & 255;
    let crc = rs_crc8_step(rs_crc8_step(rs_crc8_step(0, b0), b1), b2);
    b0 | (b1 << 8) | (b2 << 16) | (crc << 24)
}

#[no_mangle]
pub extern "C" fn rs_frame_verify_hdr(hdr: i64) -> i64 {
    let b0 = hdr & 255;
    let b1 = (hdr >> 8) & 255;
    let b2 = (hdr >> 16) & 255;
    let got = (hdr >> 24) & 255;
    let want = rs_crc8_step(rs_crc8_step(rs_crc8_step(0, b0), b1), b2);
    if got == want { 1 } else { 0 }
}

#[no_mangle]
pub extern "C" fn rs_power_duty_limit(temp_c: i64, peak_mw: i64) -> i64 {
    let td = if temp_c >= 85 { 0 } else if temp_c <= 55 { 1000 } else { (85 - temp_c) * 33 };
    let pd = if peak_mw >= 3000 { 0 } else if peak_mw <= 1000 { 1000 } else { (3000 - peak_mw) >> 1 };
    if td < pd { td } else { pd }
}

#[no_mangle]
pub extern "C" fn rs_power_budget_admit(used_mw: i64, req_mw: i64, cap_mw: i64) -> i64 {
    if used_mw < 0 || req_mw < 0 || cap_mw < 0 { return 0; }
    if used_mw > cap_mw { return 0; }
    if req_mw <= (cap_mw - used_mw) { 1 } else { 0 }
}
