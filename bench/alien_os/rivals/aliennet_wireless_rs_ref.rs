// bench/alien_os/rivals/aliennet_wireless_rs_ref.rs -- Wire-compatible Rust (-C opt-level=3)
// baseline for AlienOS Wireless Networking v3 Section 8.2 benchmarks.
//
// Implements the exact same 6 decision kernel roots (accept & reject, 100k ops)
// and 6 pure sans-I/O wireless codecs (10k ops) with full validation (no shortcuts).

use std::hint::black_box;
use std::time::Instant;

const WL_U32_MAX: i64 = 4_294_967_295;

#[inline(never)]
fn os_wl_wifi_auth_ok(
    auth_mode: i64, akm: i64, sae_h2e_only: i64, sae_status: i64,
    mfpc: i64, mfpr: i64, pairwise: i64, group: i64, mgmt: i64,
    trans_mode: i64, qual_ext: i64, entropy_ok: i64, rfkill: i64, quarantined: i64,
) -> i64 {
    if rfkill != 0 || quarantined != 0 || qual_ext != 1 || entropy_ok != 1 { return 0; }
    if mfpc != 1 || mfpr != 1 || pairwise != 4 || group != 4 || mgmt != 6 { return 0; }
    if trans_mode != 0 { return 0; }
    if auth_mode == 1 { return i64::from(akm == 8 && sae_h2e_only == 1 && sae_status == 126); }
    if auth_mode == 2 { return i64::from(akm == 18 && sae_h2e_only == 0 && sae_status == 0); }
    0
}

#[inline(never)]
#[allow(clippy::too_many_arguments)]
fn os_wl_eapol_rx_ok(
    msg_kind: i64, phase: i64, desc_type: i64, desc_ver: i64, req_bit: i64, err_bit: i64,
    key_info_extra_zero: i64, hdr_len_ok: i64, pairwise: i64, key_ack: i64, key_mic: i64,
    install_bit: i64, secure_bit: i64, enc_kd: i64, attempt_eq: i64, mic_ok: i64,
    rsne_match: i64, anonce_match: i64, kde_valid: i64, has_last_rc: i64,
    rx_hi: i64, rx_lo: i64, last_hi: i64, last_lo: i64,
    ptk_installed: i64, rfkill: i64, quarantined: i64,
) -> i64 {
    if desc_type != 2 || desc_ver != 0 || req_bit != 0 || err_bit != 0 { return 0; }
    if key_info_extra_zero != 1 || hdr_len_ok != 1 || attempt_eq != 1 { return 0; }
    if !(0..=WL_U32_MAX).contains(&rx_hi) || !(0..=WL_U32_MAX).contains(&rx_lo) { return 0; }
    if !(0..=WL_U32_MAX).contains(&last_hi) || !(0..=WL_U32_MAX).contains(&last_lo) { return 0; }
    if rfkill != 0 || quarantined != 0 { return 0; }
    let rc_gt = rx_hi > last_hi || (rx_hi == last_hi && rx_lo > last_lo);
    match msg_kind {
        1 => i64::from(phase == 1 && pairwise == 1 && key_ack == 1 && key_mic == 0
            && install_bit == 0 && secure_bit == 0 && enc_kd == 0),
        2 => i64::from((phase == 2 || phase == 3) && pairwise == 1 && key_ack == 1
            && key_mic == 1 && install_bit == 1 && secure_bit == 1 && enc_kd == 1
            && mic_ok == 1 && rsne_match == 1 && anonce_match == 1 && kde_valid == 1
            && (has_last_rc == 0 || rc_gt)),
        3 => i64::from(phase == 3 && ptk_installed == 1 && pairwise == 0 && key_ack == 1
            && key_mic == 1 && install_bit == 0 && secure_bit == 1 && enc_kd == 1
            && mic_ok == 1 && kde_valid == 1 && has_last_rc == 1 && rc_gt),
        _ => 0,
    }
}

#[inline(never)]
#[allow(clippy::too_many_arguments)]
fn os_wl_ble_att_ok(
    op_ok: i64, conn_live: i64, enc_link: i64, sec_gen_eq: i64, db_ver: i64, db_gen_eq: i64,
    svc_ok: i64, char_ok: i64, handle_ok: i64, prop_ok: i64, cccd_ok: i64, req_ok: i64,
    now_ms: i64, exp_ms: i64, lease_ok: i64, key_bits: i64, cid: i64, exp_cid: i64,
    l2cap_ok: i64, pdu_len: i64, mtu_ok: i64, mtu: i64, max_mtu: i64, used: i64,
    delta: i64, quota: i64, prov_cls: i64, cap_cls: i64, sink_mask: i64, rfkill: i64,
    quarantined: i64,
) -> i64 {
    if rfkill != 0 || quarantined != 0 { return 0; }
    if op_ok == 0 || conn_live == 0 || enc_link == 0 || sec_gen_eq == 0 || db_ver == 0 || db_gen_eq == 0 { return 0; }
    if svc_ok == 0 || char_ok == 0 || handle_ok == 0 || prop_ok == 0 || cccd_ok == 0 || req_ok == 0 || lease_ok == 0 { return 0; }
    if now_ms < 0 || exp_ms <= now_ms || key_bits != 16 || cid != exp_cid || cid != 4 { return 0; }
    if l2cap_ok == 0 || mtu_ok == 0 || pdu_len < 1 || pdu_len > mtu || mtu < 23 || mtu > max_mtu { return 0; }
    if used < 0 || delta < 0 || quota < 0 || used + delta > quota { return 0; }
    if !(0..=3).contains(&prov_cls) || !(0..=3).contains(&cap_cls) || prov_cls > cap_cls { return 0; }
    i64::from((sink_mask & 16) != 0)
}

#[inline(never)]
#[allow(clippy::too_many_arguments)]
fn os_wl_wpan_rx_ok(
    sec_lvl: i64, req_lvl: i64, ccm_ok: i64, has_fc: i64, rx_fc: i64, last_fc: i64,
    floor_ok: i64, peer_ok: i64, pan_ok: i64, ep_eq: i64, src_ok: i64, rfkill: i64,
    quarantined: i64,
) -> i64 {
    if rfkill != 0 || quarantined != 0 { return 0; }
    if !(6..=7).contains(&sec_lvl) || sec_lvl != req_lvl { return 0; }
    if ccm_ok == 0 || floor_ok == 0 || peer_ok == 0 || pan_ok == 0 || ep_eq == 0 || src_ok == 0 { return 0; }
    if rx_fc < 0 || rx_fc >= WL_U32_MAX { return 0; }
    if has_fc != 0 && rx_fc <= last_fc { return 0; }
    1
}

#[inline(never)]
#[allow(clippy::too_many_arguments)]
fn os_wl_wwan_pdn_ok(
    apn_ok: i64, fam_ok: i64, reg_state: i64, roaming: i64, roam_cons: i64, plmn_match: i64,
    sim_ok: i64, session_ok: i64, ntb_ok: i64, used: i64, delta: i64, quota: i64,
    mtu: i64, rfkill: i64, quarantined: i64,
) -> i64 {
    if rfkill != 0 || quarantined != 0 { return 0; }
    if apn_ok == 0 || fam_ok == 0 || sim_ok == 0 || session_ok == 0 || ntb_ok == 0 { return 0; }
    if !(1280..=1500).contains(&mtu) { return 0; }
    if used < 0 || delta < 0 || quota < 0 || used + delta > quota { return 0; }
    if reg_state == 3 { return i64::from(roaming == 0); }
    if reg_state == 4 || reg_state == 5 {
        return i64::from(roaming == 1 && roam_cons == 1 && plmn_match == 1);
    }
    0
}

#[inline(never)]
#[allow(clippy::too_many_arguments)]
fn os_wl_tx_emit_ok(
    tx_phase: i64, cmd_class: i64, radio_st: i64, fw_qual: i64, ticket_ok: i64, ep_eq: i64,
    func_eq: i64, sha_ok: i64, link_up: i64, gate_closed: i64, pending_close: i64,
    cred_ok: i64, size_ok: i64, allow_ok: i64, rfkill: i64, quarantined: i64,
) -> i64 {
    if rfkill != 0 || quarantined != 0 || gate_closed != 0 || pending_close != 0 { return 0; }
    if ticket_ok == 0 || ep_eq == 0 || func_eq == 0 || sha_ok == 0 || cred_ok == 0 || size_ok == 0 || allow_ok == 0 { return 0; }
    match tx_phase {
        0 => i64::from(radio_st == 2 && cmd_class == 6),
        1 => i64::from(radio_st == 0 && fw_qual == 1 && (1..=4).contains(&cmd_class)),
        2 => i64::from(radio_st == 0 && fw_qual == 1 && link_up == 1 && cmd_class == 5),
        _ => 0,
    }
}

#[inline(always)]
fn rd_u16_be(p: &[u8], off: usize) -> u16 { u16::from_be_bytes([p[off], p[off + 1]]) }
#[inline(always)]
fn rd_u32_be(p: &[u8], off: usize) -> u32 { u32::from_be_bytes([p[off], p[off + 1], p[off + 2], p[off + 3]]) }
#[inline(always)]
fn rd_u16_le(p: &[u8], off: usize) -> u16 { u16::from_le_bytes([p[off], p[off + 1]]) }
#[inline(always)]
fn rd_u32_le(p: &[u8], off: usize) -> u32 { u32::from_le_bytes([p[off], p[off + 1], p[off + 2], p[off + 3]]) }

#[inline(never)]
fn wpa3_parse_and_classify(pdu: &[u8]) -> i64 {
    let n = pdu.len();
    if n < 99 { return 0; }
    let ver = pdu[0]; let ptype = pdu[1]; let desc_type = pdu[4];
    let body_len = rd_u16_be(pdu, 2) as usize;
    let ki = rd_u16_be(pdu, 5);
    let key_len = rd_u16_be(pdu, 7);
    let kd_len = rd_u16_be(pdu, 97) as usize;
    if !(1..=3).contains(&ver) || ptype != 3 || desc_type != 2 { return 0; }
    if body_len + 4 != n || kd_len + 99 != n { return 0; }
    if pdu[49..65].iter().any(|&b| b != 0) || pdu[73..81].iter().any(|&b| b != 0) { return 0; }
    let _rc_hi = rd_u32_be(pdu, 9);
    let _rc_lo = rd_u32_be(pdu, 13);
    let pw = (ki >> 3) & 1; let kidx = (ki >> 4) & 3; let inst = (ki >> 6) & 1;
    let ack = (ki >> 7) & 1; let kmic = (ki >> 8) & 1; let sec = (ki >> 9) & 1;
    let ebit = (ki >> 10) & 1; let rbit = (ki >> 11) & 1; let ekd = (ki >> 12) & 1;
    let smk = (ki >> 13) & 1; let resv = (ki >> 14) & 3;
    let extra_zero = kidx == 0 && smk == 0 && resv == 0;
    let ekd_ok = ekd == 0 || (kd_len >= 24 && (kd_len & 7) == 0);
    let klen_ok = if pw == 1 { key_len == 16 } else { key_len == 0 };
    let mut anonce = [0u8; 32]; anonce.copy_from_slice(&pdu[17..49]);
    let mut rsc = [0u8; 8]; rsc.copy_from_slice(&pdu[65..73]);
    let mut mic = [0u8; 16]; mic.copy_from_slice(&pdu[81..97]);
    let mut kd = [0u8; 64]; if kd_len > 64 { return 0; } kd[..kd_len].copy_from_slice(&pdu[99..99 + kd_len]);
    black_box((&anonce, &rsc, &mic, &kd[..kd_len]));
    if !ekd_ok || !klen_ok || !extra_zero || ebit != 0 || rbit != 0 { return 0; }
    if pw == 1 && ack == 1 && kmic == 0 && inst == 0 && sec == 0 && ekd == 0 { return 1; }
    if pw == 1 && ack == 1 && kmic == 1 && inst == 1 && sec == 1 && ekd == 1 { return 2; }
    if pw == 0 && ack == 1 && kmic == 1 && inst == 0 && sec == 1 && ekd == 1 { return 3; }
    0
}

#[derive(Clone, Copy)]
struct BleFrag { pb: u8, len: usize, data: [u8; 32] }

#[inline(never)]
fn ble_256b_frag_and_reasm(pdu: &[u8], cid: u16, mps: usize) -> i64 {
    let plen = pdu.len();
    if cid != 4 || plen == 0 || plen > 517 || mps < 5 || mps > 28 { return 0; }
    let mut frags = [BleFrag { pb: 0, len: 0, data: [0u8; 32] }; 16];
    let total_len = plen + 4;
    let nfrags = (total_len + mps - 1) / mps;
    if nfrags > 16 { return 0; }
    let first_pay = (mps - 4).min(plen);
    frags[0].pb = 0; frags[0].len = 4 + first_pay;
    frags[0].data[0] = (plen & 0xFF) as u8; frags[0].data[1] = ((plen >> 8) & 0xFF) as u8;
    frags[0].data[2] = (cid & 0xFF) as u8; frags[0].data[3] = ((cid >> 8) & 0xFF) as u8;
    frags[0].data[4..4 + first_pay].copy_from_slice(&pdu[..first_pay]);
    let mut off = first_pay;
    for f in frags.iter_mut().take(nfrags).skip(1) {
        let chunk = (plen - off).min(mps);
        f.pb = 1; f.len = chunk;
        f.data[..chunk].copy_from_slice(&pdu[off..off + chunk]);
        off += chunk;
    }
    let mut reasm = [0u8; 520];
    let mut active = false; let mut exp_len = 0usize; let mut cur_len = 0usize;
    let mut att_req_pending = true;
    for f in frags.iter().take(nfrags) {
        if f.pb == 0 {
            if active || f.len < 5 { return 0; }
            let l2_len = rd_u16_le(&f.data, 0) as usize;
            let rcid = rd_u16_le(&f.data, 2);
            if rcid != 4 || l2_len == 0 || l2_len > 517 { return 0; }
            if !att_req_pending || f.data[4] != 0x0B { return 0; }
            att_req_pending = false;
            let pl = f.len - 4;
            if pl > l2_len { return 0; }
            reasm[..pl].copy_from_slice(&f.data[4..4 + pl]);
            exp_len = l2_len; cur_len = pl; active = true;
            if cur_len == exp_len { black_box(&reasm[..cur_len]); return cur_len as i64; }
        } else {
            if !active || f.len == 0 || cur_len + f.len > exp_len { return 0; }
            reasm[cur_len..cur_len + f.len].copy_from_slice(&f.data[..f.len]);
            cur_len += f.len;
            if cur_len == exp_len {
                if cur_len == 5 && reasm[0] == 0x01 && reasm[4] == 0x12 { return 0; }
                black_box(&reasm[..cur_len]);
                return cur_len as i64;
            }
        }
    }
    0
}

#[derive(Clone, Copy)]
struct SixLoSlot {
    used: bool, created_ms: i64, tag: u16, dgram_size: u16,
    peer_ext: [u8; 8], dst_ext: [u8; 8],
    nranges: usize, r_start: [u16; 16], r_end: [u16; 16], covered: u16,
    buf: [u8; 1280],
}
impl SixLoSlot {
    const fn empty() -> Self {
        Self { used: false, created_ms: 0, tag: 0, dgram_size: 0, peer_ext: [0; 8], dst_ext: [0; 8],
               nranges: 0, r_start: [0; 16], r_end: [0; 16], covered: 0, buf: [0; 1280] }
    }
}
#[derive(Clone, Copy)]
struct SixLoTable { slots: [SixLoSlot; 4] }

fn wpan_iphc_decompress_frag1(w: &[u8], dgram_size: u16, out: &mut [u8; 1280]) -> Option<usize> {
    if w.len() < 41 || dgram_size < 48 || dgram_size > 1280 { return None; }
    if w[0] != 0x7E || w[1] != 0x00 || w[34] != 0xF0 { return None; }
    let upay_len = w.len() - 41;
    let plen = 48 + upay_len;
    if plen > dgram_size as usize || (plen < dgram_size as usize && (plen & 7) != 0) { return None; }
    let ip_plen = dgram_size - 40;
    out[0] = 0x60; out[1] = 0; out[2] = 0; out[3] = 0;
    out[4] = (ip_plen >> 8) as u8; out[5] = (ip_plen & 0xFF) as u8;
    out[6] = 17; out[7] = 64;
    out[8..24].copy_from_slice(&w[2..18]);
    out[24..40].copy_from_slice(&w[18..34]);
    out[40..44].copy_from_slice(&w[35..39]);
    out[44] = (ip_plen >> 8) as u8; out[45] = (ip_plen & 0xFF) as u8;
    out[46..48].copy_from_slice(&w[39..41]);
    out[48..48 + upay_len].copy_from_slice(&w[41..]);
    Some(48 + upay_len)
}

fn wpan_validate_completed(pkt: &[u8; 1280], dsize: u16, peer_ip6: &[u8; 16]) -> bool {
    dsize >= 40 && (pkt[0] >> 4) == 6
        && rd_u16_be(pkt, 4) + 40 == dsize
        && &pkt[8..24] == peer_ip6
}

fn wpan_ingest_frag(tbl: &mut SixLoTable, peer_ext: &[u8; 8], peer_ip6: &[u8; 16], dst_ext: &[u8; 8], f: &[u8], now_ms: i64, done: &mut [u8; 1280]) -> i64 {
    for s in tbl.slots.iter_mut() {
        if s.used && now_ms > s.created_ms + 10_000 { s.used = false; }
    }
    if f.len() < 4 { return -1; }
    let disp = f[0] & 0xF8;
    let dsize = (((f[0] & 7) as u16) << 8) | (f[1] as u16);
    let dtag = rd_u16_be(f, 2);
    if dsize == 0 || dsize > 1280 { return -1; }
    let mut idx = None;
    for (i, s) in tbl.slots.iter().enumerate() {
        if s.used && s.tag == dtag && s.dgram_size == dsize && &s.peer_ext == peer_ext && &s.dst_ext == dst_ext {
            idx = Some(i); break;
        }
    }
    if disp == 0xC0 {
        if idx.is_some() { return -1; }
        let slot_i = tbl.slots.iter().position(|s| !s.used);
        let slot_i = match slot_i { Some(i) => i, None => return -1 };
        let s = &mut tbl.slots[slot_i];
        let plen = match wpan_iphc_decompress_frag1(&f[4..], dsize, &mut s.buf) {
            Some(p) if p <= dsize as usize => p,
            _ => return -1,
        };
        s.used = true; s.tag = dtag; s.dgram_size = dsize; s.created_ms = now_ms;
        s.peer_ext = *peer_ext; s.dst_ext = *dst_ext;
        s.nranges = 1; s.r_start[0] = 0; s.r_end[0] = plen as u16; s.covered = plen as u16;
        if s.covered == dsize {
            if !wpan_validate_completed(&s.buf, dsize, peer_ip6) { return -1; }
            done[..dsize as usize].copy_from_slice(&s.buf[..dsize as usize]); s.used = false; return dsize as i64;
        }
        0
    } else if disp == 0xE0 {
        let slot_i = match idx { Some(i) if f.len() >= 5 => i, _ => return -1 };
        let s = &mut tbl.slots[slot_i];
        let start = (f[4] as u16) * 8;
        let clen = (f.len() - 5) as u16;
        let end = start + clen;
        if clen == 0 || end > dsize || s.nranges >= 16 { return -1; }
        for i in 0..s.nranges {
            if start < s.r_end[i] && s.r_start[i] < end { return -1; }
        }
        s.buf[start as usize..end as usize].copy_from_slice(&f[5..]);
        s.r_start[s.nranges] = start; s.r_end[s.nranges] = end; s.nranges += 1;
        s.covered += clen;
        if s.covered == dsize {
            if !wpan_validate_completed(&s.buf, dsize, peer_ip6) { return -1; }
            done[..dsize as usize].copy_from_slice(&s.buf[..dsize as usize]); s.used = false; return dsize as i64;
        }
        0
    } else { -1 }
}

#[inline(never)]
fn wpan_run_12frags(tbl: &mut SixLoTable, peer_ext: &[u8; 8], peer_ip6: &[u8; 16], dst_ext: &[u8; 8], frags: &[[u8; 128]; 12], flens: &[usize; 12]) -> i64 {
    let mut out = [0u8; 1280];
    for i in 0..12 {
        let r = wpan_ingest_frag(tbl, peer_ext, peer_ip6, dst_ext, &frags[i][..flens[i]], 1000, &mut out);
        if r < 0 { return 0; }
        if r > 0 { black_box(&out[..r as usize]); return r; }
    }
    0
}

#[inline(never)]
fn wwan_ntb_deframe(ntb: &[u8], is32: bool, session_id: u8, dgram_copy: &mut [[u8; 1500]; 4]) -> i64 {
    let rx_len = ntb.len();
    let hdr_len = if is32 { 16 } else { 12 };
    if rx_len < hdr_len || rx_len > 16384 { return 0; }
    let want_nth = if is32 { 0x686D636Eu32 } else { 0x484D434Eu32 };
    if rd_u32_le(ntb, 0) != want_nth || rd_u16_le(ntb, 4) as usize != hdr_len { return 0; }
    let block_len = if is32 { rd_u32_le(ntb, 8) as usize } else { rd_u16_le(ntb, 8) as usize };
    let mut ndp_idx = if is32 { rd_u32_le(ntb, 12) as usize } else { rd_u16_le(ntb, 10) as usize };
    if block_len < hdr_len || block_len > rx_len || block_len > 16384 { return 0; }

    let mut reg_s = [0usize; 40]; let mut reg_e = [0usize; 40];
    let mut nreg = 1usize; reg_s[0] = 0; reg_e[0] = hdr_len;
    let mut ndp_cnt = 0usize; let mut dgram_cnt = 0usize;
    let want_ndp = (if is32 { 0x00737069u32 } else { 0x00535049u32 }) | ((session_id as u32) << 24);
    let (min_ndp, ndp_hdr, stride) = if is32 { (32usize, 16usize, 8usize) } else { (16usize, 8usize, 4usize) };

    while ndp_idx != 0 {
        if ndp_cnt >= 4 || (ndp_idx & 3) != 0 || ndp_idx < hdr_len || ndp_idx + min_ndp > block_len { return 0; }
        if rd_u32_le(ntb, ndp_idx) != want_ndp { return 0; }
        let ndp_len = rd_u16_le(ntb, ndp_idx + 4) as usize;
        let next_ndp = if is32 { rd_u32_le(ntb, ndp_idx + 8) as usize } else { rd_u16_le(ntb, ndp_idx + 6) as usize };
        if ndp_len < min_ndp || (ndp_len & (stride - 1)) != 0 || ndp_idx + ndp_len > block_len { return 0; }
        for i in 0..nreg { if ndp_idx < reg_e[i] && reg_s[i] < ndp_idx + ndp_len { return 0; } }
        reg_s[nreg] = ndp_idx; reg_e[nreg] = ndp_idx + ndp_len; nreg += 1;
        let mut pos = ndp_idx + ndp_hdr; let end = ndp_idx + ndp_len;
        let mut saw_term = false;
        while pos + stride <= end {
            let off = if is32 { rd_u32_le(ntb, pos) as usize } else { rd_u16_le(ntb, pos) as usize };
            let dlen = if is32 { rd_u32_le(ntb, pos + 4) as usize } else { rd_u16_le(ntb, pos + 2) as usize };
            if off == 0 && dlen == 0 { saw_term = true; break; }
            if off == 0 || dlen == 0 || dgram_cnt >= 32 || dlen > 1500 { return 0; }
            if off < hdr_len || off.saturating_add(dlen) > block_len || (off & 3) != 0 { return 0; }
            if (ntb[off] >> 4) != 6 { return 0; }
            for i in 0..nreg { if off < reg_e[i] && reg_s[i] < off + dlen { return 0; } }
            reg_s[nreg] = off; reg_e[nreg] = off + dlen; nreg += 1;
            if dgram_cnt < 4 { dgram_copy[dgram_cnt][..dlen].copy_from_slice(&ntb[off..off + dlen]); }
            dgram_cnt += 1; pos += stride;
        }
        if !saw_term { return 0; }
        ndp_cnt += 1; ndp_idx = next_ndp;
    }
    black_box(&dgram_copy);
    dgram_cnt as i64
}

fn pct(sorted: &[f64], p: usize) -> f64 {
    let idx = ((sorted.len() * p) / 100).min(sorted.len() - 1);
    sorted[idx]
}

fn run_bench<F: FnMut() -> i64>(id: &str, iters: usize, mut f: F, comma: bool) {
    let mut wsum = 0i64;
    for _ in 0..1000 { wsum += f(); }
    black_box(wsum);
    let mut samples = [0.0f64; 100];
    let mut chk = 0i64;
    for s in samples.iter_mut() {
        let t0 = Instant::now();
        let mut c = 0i64;
        for _ in 0..iters { c += f(); }
        let dt = t0.elapsed().as_nanos() as f64;
        *s = dt / (iters as f64);
        chk += c;
    }
    samples.sort_by(|a, b| a.partial_cmp(b).unwrap());
    println!(
        "    {{\"id\":\"{}\",\"batch_mean_p50_ns\":{:.2},\"batch_mean_p99_ns\":{:.2},\"batch_mean_min_ns\":{:.2},\"batch_mean_max_ns\":{:.2},\"checksum\":{}}}{}",
        id, pct(&samples, 50), pct(&samples, 99), samples[0], samples[99], chk,
        if comma { "," } else { "" }
    );
}

fn main() {
    let mut m3 = [0u8; 123];
    m3[0] = 2; m3[1] = 3; m3[3] = 119; m3[4] = 2;
    let ki: u16 = (1 << 3) | (1 << 6) | (1 << 7) | (1 << 8) | (1 << 9) | (1 << 12);
    m3[5] = (ki >> 8) as u8; m3[6] = (ki & 0xFF) as u8;
    m3[8] = 16; m3[16] = 2;
    m3[17..49].fill(165); m3[81..97].fill(90); m3[98] = 24; m3[99..123].fill(119);

    let mut pdu256 = [66u8; 256]; pdu256[0] = 0x0B;

    let peer_ext = [17u8; 8]; let dst_ext = [34u8; 8];
    let mut src16 = [0u8; 16]; src16[0] = 0xFE; src16[1] = 0x80; src16[15] = 1;
    let mut dst16 = [0u8; 16]; dst16[0] = 0xFE; dst16[1] = 0x80; dst16[15] = 2;
    let mut wfrags = [[0u8; 128]; 12]; let mut wflens = [0usize; 12];
    wfrags[0][0] = 0xC0 | ((1280 >> 8) as u8 & 7); wfrags[0][1] = (1280 & 0xFF) as u8;
    wfrags[0][3] = 104; wfrags[0][4] = 126; wfrags[0][5] = 0;
    wfrags[0][6..22].copy_from_slice(&src16); wfrags[0][22..38].copy_from_slice(&dst16);
    wfrags[0][38] = 240;
    wfrags[0][39] = (5683 >> 8) as u8; wfrags[0][40] = (5683 & 0xFF) as u8;
    wfrags[0][41] = (5683 >> 8) as u8; wfrags[0][42] = (5683 & 0xFF) as u8;
    wfrags[0][43] = (4660 >> 8) as u8; wfrags[0][44] = (4660 & 0xFF) as u8;
    wfrags[0][45..101].fill(85); wflens[0] = 101;
    for k in 0..10 {
        let off = 104 + k * 112;
        wfrags[k + 1][0] = 0xE0 | ((1280 >> 8) as u8 & 7); wfrags[k + 1][1] = (1280 & 0xFF) as u8;
        wfrags[k + 1][3] = 104; wfrags[k + 1][4] = (off >> 3) as u8;
        wfrags[k + 1][5..117].fill(86); wflens[k + 1] = 117;
    }
    wfrags[11][0] = 0xE0 | ((1280 >> 8) as u8 & 7); wfrags[11][1] = (1280 & 0xFF) as u8;
    wfrags[11][3] = 104; wfrags[11][4] = (1224 >> 3) as u8;
    wfrags[11][5..61].fill(87); wflens[11] = 61;

    let mut tbl1 = SixLoTable { slots: [SixLoSlot::empty(); 4] };
    let mut tbl4 = tbl1;
    let mut dgram_copy = [[0u8; 1500]; 4];
    let mut dummy = [0u8; 1280];
    for s in 0..3u8 {
        let mut p = [0u8; 101]; p.copy_from_slice(&wfrags[0][..101]); p[3] = 101 + s;
        wpan_ingest_frag(&mut tbl4, &peer_ext, &src16, &dst_ext, &p, 1000, &mut dummy);
    }

    let mut ntb16 = vec![0u8; 6040];
    ntb16[0..4].copy_from_slice(b"NCMH"); ntb16[4] = 12; ntb16[8] = (6040 & 0xFF) as u8; ntb16[9] = (6040 >> 8) as u8; ntb16[10] = 12;
    ntb16[12..16].copy_from_slice(b"IPS\0"); ntb16[16] = 28;
    for d in 0..4 {
        let off = 40 + d * 1500;
        ntb16[20 + d * 4] = (off & 0xFF) as u8; ntb16[21 + d * 4] = (off >> 8) as u8;
        ntb16[22 + d * 4] = (1500 & 0xFF) as u8; ntb16[23 + d * 4] = (1500 >> 8) as u8;
        ntb16[off] = 0x60; ntb16[off + 1..off + 1500].fill(42);
    }

    let mut ntb32 = vec![0u8; 6072];
    ntb32[0..4].copy_from_slice(b"ncmh"); ntb32[4] = 16; ntb32[8] = (6072 & 0xFF) as u8; ntb32[9] = (6072 >> 8) as u8; ntb32[12] = 16;
    ntb32[16..20].copy_from_slice(b"ips\0"); ntb32[20] = 56;
    for d in 0..4 {
        let off = 72 + d * 1500;
        ntb32[32 + d * 8] = (off & 0xFF) as u8; ntb32[33 + d * 8] = (off >> 8) as u8;
        ntb32[36 + d * 8] = (1500 & 0xFF) as u8; ntb32[37 + d * 8] = (1500 >> 8) as u8;
        ntb32[off] = 0x60; ntb32[off + 1..off + 1500].fill(42);
    }

    println!("{{\n  \"lang\": \"rust_o3\",\n  \"decision_kernel\": [");
    run_bench("os_wl_wifi_auth_ok_accept", 1000, || os_wl_wifi_auth_ok(black_box(1),8,1,126,1,1,4,4,6,0,1,1,0,0), true);
    run_bench("os_wl_wifi_auth_ok_reject", 1000, || os_wl_wifi_auth_ok(black_box(1),8,0,126,1,1,4,4,6,0,1,1,0,0), true);
    run_bench("os_wl_eapol_rx_ok_accept", 1000, || os_wl_eapol_rx_ok(black_box(2),2,2,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,2,0,1,0,0,0), true);
    run_bench("os_wl_eapol_rx_ok_reject", 1000, || os_wl_eapol_rx_ok(black_box(2),2,2,0,0,0,1,1,1,1,1,1,1,1,1,1,1,1,1,1,0,1,0,1,0,0,0), true);
    run_bench("os_wl_ble_att_ok_accept", 1000, || os_wl_ble_att_ok(black_box(1),1,1,1,1,1,1,1,1,1,1,1,1000,60000,1,16,4,4,1,31,1,247,247,1024,256,1048576,1,1,16,0,0), true);
    run_bench("os_wl_ble_att_ok_reject", 1000, || os_wl_ble_att_ok(black_box(1),1,1,1,1,1,1,1,1,1,1,1,1000,60000,1,16,4,4,1,31,1,247,247,1024,256,1048576,2,1,16,0,0), true);
    run_bench("os_wl_wpan_rx_ok_accept", 1000, || os_wl_wpan_rx_ok(black_box(7),7,1,1,100,99,1,1,1,1,1,0,0), true);
    run_bench("os_wl_wpan_rx_ok_reject", 1000, || os_wl_wpan_rx_ok(black_box(7),7,1,1,99,99,1,1,1,1,1,0,0), true);
    run_bench("os_wl_wwan_pdn_ok_accept", 1000, || os_wl_wwan_pdn_ok(black_box(1),1,3,0,0,0,1,1,1,4096,1500,1048576,1500,0,0), true);
    run_bench("os_wl_wwan_pdn_ok_reject", 1000, || os_wl_wwan_pdn_ok(black_box(1),1,4,1,0,0,1,1,1,4096,1500,1048576,1500,0,0), true);
    run_bench("os_wl_tx_emit_ok_accept", 1000, || os_wl_tx_emit_ok(black_box(2),5,0,1,1,1,1,1,1,0,0,1,1,1,0,0), true);
    run_bench("os_wl_tx_emit_ok_reject", 1000, || os_wl_tx_emit_ok(black_box(2),5,0,1,1,1,1,1,0,0,0,1,1,1,0,0), false);
    println!("  ],\n  \"codecs\": [");
    run_bench("wpa3_eapol_m3_parse_and_classify", 100, || wpa3_parse_and_classify(black_box(&m3)), true);
    run_bench("ble_gatt_256b_fragment_and_reasm", 100, || ble_256b_frag_and_reasm(black_box(&pdu256), 4, 27), true);
    run_bench("wpan_iphc_1280b_decompress_and_12frag_reasm_1slot", 100, || wpan_run_12frags(&mut tbl1, &peer_ext, &src16, &dst_ext, &wfrags, &wflens), true);
    run_bench("wpan_iphc_1280b_decompress_and_12frag_reasm_4slots", 100, || wpan_run_12frags(&mut tbl4, &peer_ext, &src16, &dst_ext, &wfrags, &wflens), true);
    run_bench("wwan_ntb16_1500b_4dgram_deframe", 100, || wwan_ntb_deframe(black_box(&ntb16), false, 0, &mut dgram_copy), true);
    run_bench("wwan_ntb32_1500b_4dgram_deframe", 100, || wwan_ntb_deframe(black_box(&ntb32), true, 0, &mut dgram_copy), false);
    println!("  ]\n}}");
}
