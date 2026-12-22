/*
 * bench/alien_os/rivals/aliennet_wireless_v4_rs_ref.rs -- Wire-compatible Rust (-C opt-level=3) baseline
 * for AlienOS Wireless Networking v4 Section 7 benchmarks.
 */
use std::hint::black_box;
use std::time::Instant;

#[inline(always)] fn rd_u16_le(p: &[u8], o: usize) -> u16 { u16::from_le_bytes([p[o], p[o + 1]]) }
#[inline(always)] fn rd_u32_le(p: &[u8], o: usize) -> u32 { u32::from_le_bytes([p[o], p[o + 1], p[o + 2], p[o + 3]]) }
#[inline(always)] fn rd_u16_be(p: &[u8], o: usize) -> u16 { u16::from_be_bytes([p[o], p[o + 1]]) }
#[inline(always)] fn wr_u16_le(p: &mut [u8], o: usize, v: u16) { p[o..o + 2].copy_from_slice(&v.to_le_bytes()); }
#[inline(always)] fn wr_u32_le(p: &mut [u8], o: usize, v: u32) { p[o..o + 4].copy_from_slice(&v.to_le_bytes()); }
#[inline(always)] fn wr_u64_le(p: &mut [u8], o: usize, v: u64) { p[o..o + 8].copy_from_slice(&v.to_le_bytes()); }
#[inline(always)] fn wr_u16_be(p: &mut [u8], o: usize, v: u16) { p[o..o + 2].copy_from_slice(&v.to_be_bytes()); }

#[derive(Clone, Copy)]
struct BleV4Slot {
    phase: u8,
    active_reasm: bool,
    hci_handle: u16,
    handle_epoch: u16,
    exp_len: u16,
    cur_len: u16,
    cid: u16,
    reasm: [u8; 520],
}
impl BleV4Slot {
    const fn empty() -> Self {
        Self { phase: 0, active_reasm: false, hci_handle: 0, handle_epoch: 0, exp_len: 0, cur_len: 0, cid: 0, reasm: [0; 520] }
    }
}
struct BleV4Pool { gate_flags: u8, slots: [BleV4Slot; 4] }

#[inline(never)]
fn ble_v4_acl_rx_slot(p: &mut BleV4Pool, si: usize, hh: u16, ep: u16, pb: u8, frag: &[u8]) -> i32 {
    if p.gate_flags != 0 || si >= 4 { return -1; }
    let s = &mut p.slots[si];
    if s.phase != 1 || s.hci_handle != hh || s.handle_epoch != ep { return -1; }
    if pb == 2 {
        if s.active_reasm || frag.len() < 4 { return -1; }
        let elen = rd_u16_le(frag, 0) as usize;
        let cid = rd_u16_le(frag, 2);
        let max_sdu = match cid { 4 => 517, 6 => 65, 5 => 48, _ => 0 };
        let plen = frag.len() - 4;
        if max_sdu == 0 || elen == 0 || elen > max_sdu || plen > elen { return -1; }
        s.reasm[..plen].copy_from_slice(&frag[4..]);
        if plen == elen {
            s.active_reasm = false;
            if cid == 4 && plen == 5 && s.reasm[0] == 0x01 && s.reasm[4] == 0x12 { return -1; }
            return plen as i32;
        }
        s.exp_len = elen as u16; s.cur_len = plen as u16; s.cid = cid; s.active_reasm = true;
        0
    } else if pb == 1 {
        if !s.active_reasm || frag.is_empty() { return -1; }
        let clen = s.cur_len as usize;
        let nlen = clen + frag.len();
        if nlen > s.exp_len as usize { return -1; }
        s.reasm[clen..nlen].copy_from_slice(frag);
        s.cur_len = nlen as u16;
        if nlen == s.exp_len as usize {
            s.active_reasm = false;
            if s.cid == 4 && nlen == 5 && s.reasm[0] == 0x01 && s.reasm[4] == 0x12 { return -1; }
            return nlen as i32;
        }
        0
    } else { -1 }
}

#[inline(never)]
fn os_wl_v4_failover_route_ok(
    failover_enabled: i64, unauth_backup: i64, allow_failover_to_unauth: i64, eff_zone: i64,
    tls_mode: i64, tls_engine_bound: i64, resolver_count: i64, dir_inbound_new: i64,
    route_table_epoch_eq: i64, failover_epoch_eq: i64, old_conns_fenced: i64,
    rfkill: i64, quarantined: i64,
) -> i64 {
    if failover_enabled != 1 || (unauth_backup != 0 && unauth_backup != 1) { return 0; }
    if !(1..=3).contains(&eff_zone) || route_table_epoch_eq != 1 || failover_epoch_eq != 1 { return 0; }
    if old_conns_fenced != 1 || rfkill != 0 || quarantined != 0 { return 0; }
    if unauth_backup == 0 { return 1; }
    i64::from(
        allow_failover_to_unauth == 1 && eff_zone == 3 && (1..=2).contains(&tls_mode)
            && tls_engine_bound == 1 && resolver_count == 0 && dir_inbound_new == 0,
    )
}

const CANON_REF: [u8; 243] = [
    65,79,83,87,76,49,0,2,9,0,1,2,0,1,0,0,0,21,0,101,0,0,0,201,0,0,0,42,0,0,0,0,0,0,0,43,0,0,0,0,0,0,0,135,2,32,2,0,0,0,24,0,104,0,0,0,204,0,0,0,47,0,0,0,0,0,0,0,39,0,0,0,0,0,0,0,161,1,8,1,0,1,0,0,0,1,0,0,0,1,0,0,8,0,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,165,2,1,0,0,0,0,2,0,0,0,1,1,0,1,0,0,0,1,0,0,0,1,1,0,11,65,108,105,101,110,79,83,45,76,97,98,0,0,0,0,1,0,1,0,0,0,2,0,0,0,2,10,0,54,1,154,1,3,16,105,110,116,101,114,110,101,116,46,101,120,97,109,112,108,101,0,0,64,6,0,0,0,0,12,1,0,1,0,2,10,20,0,2,0,0,0,5,0,0,0,1,0,0,0,0,0,0,0,1,0,0,4,0,18,52,0,0
];

struct WlPolicyV2Canon {
    flags: u8, policy_id: u16,
    radio_id: [u32; 2], dev_id: [u32; 2], gpio_id: [u32; 2],
    family: [u16; 2], led_cls: [u16; 2], broker: [u64; 2], qual: [u64; 2], max_scan: [u8; 2],
    fw_radio_id: u32, fw_id: u32, fw_mode: u8, fw_max_bytes: u32, fw_sha: [u8; 32],
    fw_op_cmd: [u32; 2], fw_op_mode: [u8; 2],
    wl_prof_id: u32, wl_radio_id: u32, wl_ifc_id: u8, wl_auth: u8, wl_flags: u8, wl_ssid: &'static [u8],
    ww_apn_id: u32, ww_radio_id: u32, ww_ifc_id: u8, ww_fam: u8, ww_flags: u8,
    ww_mcc: u16, ww_mnc: u16, ww_mnc_dig: u8, ww_apn: &'static [u8], ww_quota: u64,
    v4_flags: u8, max_ble_conns: u8, pri_prio: u8, bkp_prio: u8, pri_ifc: u16, bkp_ifc: u16,
    r_ext_q: [u16; 2], w_ext_auth: u8, w_ext_owe4: u8, w_ext_mdid: u16,
}

#[inline(never)]
fn aoswl1_v2_encode_canon(p: &WlPolicyV2Canon, out: &mut [u8]) -> usize {
    if out.len() < 243 { return 0; }
    out[..7].copy_from_slice(b"AOSWL1\0"); out[7] = 2;
    wr_u16_le(out, 8, p.policy_id); out[10] = p.flags;
    wr_u16_le(out, 11, 2);
    let mut off = 13usize;
    for i in 0..2 {
        wr_u32_le(out, off, p.radio_id[i]); off += 4;
        wr_u16_le(out, off, p.family[i]); off += 2;
        wr_u32_le(out, off, p.dev_id[i]); off += 4;
        wr_u32_le(out, off, p.gpio_id[i]); off += 4;
        wr_u64_le(out, off, p.broker[i]); off += 8;
        wr_u64_le(out, off, p.qual[i]); off += 8;
        wr_u16_le(out, off, p.led_cls[i]); off += 2;
        out[off] = p.max_scan[i]; off += 1;
    }
    wr_u16_le(out, off, 1); off += 2;
    wr_u32_le(out, off, p.fw_radio_id); off += 4;
    wr_u32_le(out, off, p.fw_id); off += 4;
    out[off] = p.fw_mode; off += 1;
    wr_u32_le(out, off, p.fw_max_bytes); off += 4;
    out[off..off + 32].copy_from_slice(&p.fw_sha); off += 32;
    out[off] = 2; off += 1;
    for i in 0..2 {
        wr_u32_le(out, off, p.fw_op_cmd[i]); off += 4;
        out[off] = p.fw_op_mode[i]; off += 1;
    }
    wr_u16_le(out, off, 1); off += 2;
    wr_u32_le(out, off, p.wl_prof_id); off += 4;
    wr_u32_le(out, off, p.wl_radio_id); off += 4;
    out[off] = p.wl_ifc_id; out[off + 1] = p.wl_auth; out[off + 2] = p.wl_flags;
    out[off + 3] = p.wl_ssid.len() as u8; off += 4;
    out[off..off + p.wl_ssid.len()].copy_from_slice(p.wl_ssid); off += p.wl_ssid.len();
    wr_u16_le(out, off, 0); off += 2;
    wr_u16_le(out, off, 0); off += 2;
    wr_u16_le(out, off, 1); off += 2;
    wr_u32_le(out, off, p.ww_apn_id); off += 4;
    wr_u32_le(out, off, p.ww_radio_id); off += 4;
    out[off] = p.ww_ifc_id; out[off + 1] = p.ww_fam; out[off + 2] = p.ww_flags; off += 3;
    wr_u16_le(out, off, p.ww_mcc); off += 2;
    wr_u16_le(out, off, p.ww_mnc); off += 2;
    out[off] = p.ww_mnc_dig; out[off + 1] = p.ww_apn.len() as u8; off += 2;
    out[off..off + p.ww_apn.len()].copy_from_slice(p.ww_apn); off += p.ww_apn.len();
    wr_u64_le(out, off, p.ww_quota); off += 8;
    out[off] = p.v4_flags; off += 1;
    out[off] = p.max_ble_conns; off += 1;
    wr_u16_be(out, off, p.pri_ifc); off += 2;
    wr_u16_be(out, off, p.bkp_ifc); off += 2;
    out[off] = p.pri_prio; off += 1;
    out[off] = p.bkp_prio; off += 1;
    wr_u16_be(out, off, 2); off += 2;
    for i in 0..2u16 {
        wr_u16_be(out, off, i); off += 2;
        wr_u16_be(out, off, p.r_ext_q[i as usize]); off += 2;
        wr_u16_be(out, off, 0); off += 2;
    }
    wr_u16_be(out, off, 0); off += 2;
    wr_u16_be(out, off, 1); off += 2;
    wr_u16_be(out, off, 0); off += 2;
    out[off] = p.w_ext_auth; off += 1;
    out[off] = p.w_ext_owe4; off += 1;
    wr_u16_be(out, off, p.w_ext_mdid); off += 2;
    wr_u16_be(out, off, 0); off += 2;
    off
}

#[inline(never)]
fn aoswl1_v2_decode_and_validate(w: &[u8]) -> i64 {
    let n = w.len();
    if n < 13 || n > 65536 || &w[..7] != b"AOSWL1\0" || w[7] != 2 { return 0; }
    let pid = rd_u16_le(w, 8);
    let flags = w[10];
    if pid == 0 || (flags & !1) != 0 { return 0; }
    let nr = rd_u16_le(w, 11) as usize;
    if nr == 0 || nr > 8 { return 0; }
    let mut off = 13usize;
    let mut seen_rids = [0u32; 8];
    for i in 0..nr {
        if off + 33 > n { return 0; }
        let rid = rd_u32_le(w, off);
        let fam = rd_u16_le(w, off + 4);
        let did = rd_u32_le(w, off + 6);
        let gid = rd_u32_le(w, off + 10);
        if rid == 0 || did == 0 || gid == 0 || !(21..=24).contains(&fam) { return 0; }
        if rd_u32_le(w, off + 18) > 1048575 || rd_u32_le(w, off + 26) > 1048575 { return 0; }
        if seen_rids[..i].contains(&rid) { return 0; }
        seen_rids[i] = rid;
        off += 33;
    }
    if off + 2 > n { return 0; }
    let nf = rd_u16_le(w, off) as usize; off += 2;
    for _ in 0..nf {
        if off + 46 > n { return 0; }
        if rd_u32_le(w, off) == 0 || rd_u32_le(w, off + 9) == 0 { return 0; }
        let nops = w[off + 45] as usize;
        off += 46;
        if off + nops * 5 > n { return 0; }
        off += nops * 5;
    }
    if off + 2 > n { return 0; }
    let nw = rd_u16_le(w, off) as usize; off += 2;
    for _ in 0..nw {
        if off + 12 > n { return 0; }
        let slen = w[off + 11] as usize;
        if slen == 0 || slen > 32 || off + 12 + slen > n { return 0; }
        off += 12 + slen;
    }
    if off + 4 > n { return 0; }
    let nb = rd_u16_le(w, off) as usize; off += 2;
    let np = rd_u16_le(w, off) as usize; off += 2;
    if nb != 0 || np != 0 { return 0; }
    if off + 2 > n { return 0; }
    let nww = rd_u16_le(w, off) as usize; off += 2;
    for _ in 0..nww {
        if off + 17 > n { return 0; }
        let alen = w[off + 16] as usize;
        if alen == 0 || alen > 63 || off + 17 + alen + 8 > n { return 0; }
        if rd_u32_le(w, off + 17 + alen + 4) > 1048575 { return 0; }
        off += 17 + alen + 8;
    }
    if off + 10 > n { return 0; }
    let vf = w[off]; let mbc = w[off + 1];
    let pifc = rd_u16_be(w, off + 2); let bifc = rd_u16_be(w, off + 4);
    let ppr = w[off + 6]; let bpr = w[off + 7];
    let nre = rd_u16_be(w, off + 8) as usize;
    if (vf & 0xF0) != 0 || !(1..=4).contains(&mbc) || nre != nr { return 0; }
    if (vf & 4) != 0 && (pifc == 0 || bifc == 0 || pifc == bifc || ppr >= bpr) { return 0; }
    off += 10;
    for i in 0..nre {
        if off + 6 > n { return 0; }
        if rd_u16_be(w, off) as usize != i || rd_u16_be(w, off + 4) != 0 { return 0; }
        if (rd_u16_be(w, off + 2) & 0xFFF0) != 0 { return 0; }
        off += 6;
    }
    if off + 2 > n { return 0; }
    if rd_u16_be(w, off) as usize != nb { return 0; }
    off += 2;
    if off + 2 > n { return 0; }
    let nwe = rd_u16_be(w, off) as usize; off += 2;
    if nwe != nw { return 0; }
    for i in 0..nwe {
        if off + 8 > n { return 0; }
        if rd_u16_be(w, off) as usize != i || rd_u16_be(w, off + 6) != 0 { return 0; }
        off += 8;
    }
    if off == n { n as i64 } else { 0 }
}

fn main() {
    let mut pool = BleV4Pool { gate_flags: 0, slots: [BleV4Slot::empty(); 4] };
    for s in 0..4 {
        pool.slots[s].phase = 1;
        pool.slots[s].hci_handle = 100 + s as u16;
        pool.slots[s].handle_epoch = 1;
    }
    let mut frags = [[[0u8; 32]; 10]; 4];
    let mut flens = [0usize; 10];
    for s in 0..4 {
        let mut frame = [65u8 + s as u8; 260];
        frame[0] = 0; frame[1] = 1; frame[2] = 4; frame[3] = 0; frame[4] = 11;
        for k in 0..10 {
            let off = k * 27;
            let len = (260 - off).min(27);
            flens[k] = len;
            frags[s][k][..len].copy_from_slice(&frame[off..off + len]);
        }
    }
    let mut acc = 0i64;
    for _ in 0..1000 {
        for k in 0..10 {
            let pb = if k == 0 { 2 } else { 1 };
            for s in 0..4 {
                let r = ble_v4_acl_rx_slot(&mut pool, s, 100 + s as u16, 1, pb, &frags[s][k][..flens[k]]);
                if r == 256 { acc += pool.slots[s].reasm[0] as i64 + pool.slots[s].reasm[255] as i64; }
            }
        }
    }
    let t0 = Instant::now();
    let mut c_ble = 0i64;
    for _ in 0..10000 {
        for k in 0..10 {
            let pb = if k == 0 { 2 } else { 1 };
            for s in 0..4 {
                let r = ble_v4_acl_rx_slot(&mut pool, s, 100 + s as u16, 1, pb, &frags[s][k][..flens[k]]);
                if r == 256 { c_ble += pool.slots[s].reasm[0] as i64 + pool.slots[s].reasm[255] as i64; }
            }
        }
    }
    let ble_ns = t0.elapsed().as_nanos() as f64 / 10000.0;

    for n in (1..=1000i64).rev() { acc += os_wl_v4_failover_route_ok(1,1,1,3,black_box(1+(n&1)),1,0,0,1,1,1,0,0); }
    let t2 = Instant::now();
    let mut c_r5a = 0i64;
    for n in (1..=100000i64).rev() { c_r5a += os_wl_v4_failover_route_ok(1,1,1,3,black_box(1+(n&1)),1,0,0,1,1,1,0,0); }
    let r5a_ns = t2.elapsed().as_nanos() as f64 / 100000.0;
    let t4 = Instant::now();
    let mut c_r5r = 0i64;
    for n in (1..=100000i64).rev() { c_r5r += os_wl_v4_failover_route_ok(1,1,1,2,black_box(1+(n&1)),1,0,0,1,1,1,0,0); }
    let r5r_ns = t4.elapsed().as_nanos() as f64 / 100000.0;

    let p = WlPolicyV2Canon {
        flags: 1, policy_id: 9, radio_id: [1, 2], dev_id: [101, 104], gpio_id: [201, 204],
        family: [21, 24], led_cls: [647, 417], broker: [42, 47], qual: [43, 39], max_scan: [32, 8],
        fw_radio_id: 1, fw_id: 1, fw_mode: 1, fw_max_bytes: 524288, fw_sha: [165; 32],
        fw_op_cmd: [1, 2], fw_op_mode: [0, 1],
        wl_prof_id: 1, wl_radio_id: 1, wl_ifc_id: 1, wl_auth: 1, wl_flags: 0, wl_ssid: b"AlienOS-Lab",
        ww_apn_id: 1, ww_radio_id: 2, ww_ifc_id: 2, ww_fam: 10, ww_flags: 0,
        ww_mcc: 310, ww_mnc: 410, ww_mnc_dig: 3, ww_apn: b"internet.example", ww_quota: 104857600,
        v4_flags: 12, max_ble_conns: 1, pri_prio: 10, bkp_prio: 20, pri_ifc: 1, bkp_ifc: 2,
        r_ext_q: [5, 0], w_ext_auth: 4, w_ext_owe4: 0, w_ext_mdid: 4660,
    };
    let mut wire = [0u8; 300];
    let wl0 = aoswl1_v2_encode_canon(&p, &mut wire);
    assert!(wl0 == 243 && wire[..243] == CANON_REF, "Rust AOSWL1 v2 wire mismatch");
    for _ in 0..500 {
        let wl = aoswl1_v2_encode_canon(black_box(&p), &mut wire);
        acc += aoswl1_v2_decode_and_validate(black_box(&wire[..wl]));
    }
    let t6 = Instant::now();
    let mut c_v2 = 0i64;
    for _ in 0..5000 {
        let wl = aoswl1_v2_encode_canon(black_box(&p), &mut wire);
        c_v2 += aoswl1_v2_decode_and_validate(black_box(&wire[..wl]));
    }
    let v2_ns = t6.elapsed().as_nanos() as f64 / 5000.0;
    black_box(acc);
    println!("{{\"ble_4slot_40frag_ns\":{:.2},\"ble_checksum\":{},\"wl4_r5_accept_ns\":{:.2},\"wl4_r5_accept_chk\":{},\"wl4_r5_reject_ns\":{:.2},\"wl4_r5_reject_chk\":{},\"aoswl1_v2_codec_validate_ns\":{:.2},\"aoswl1_v2_checksum\":{}}}",
             ble_ns, c_ble, r5a_ns, c_r5a, r5r_ns, c_r5r, v2_ns, c_v2);
}
