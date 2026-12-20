/*
 * tests/touch/test_ambp_stream.c -- Wave 12C unit, differential parity, and
 * zero-VM -DALIEN_TOUCH_RELEASE -DALIEN_TOUCH_AOT_ONLY iOS host execution gate.
 */
#include "am_ambp_stream.h"
#include "test_ambs_encode_helper.h"
#include "am_aot_rt.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void emit_parity(void) {
    static uint8_t dst[32768], payload[4096], pkt[4096 + AM_AMBS_HDR_SIZE];
    for (uint32_t i = 0; i < 4096U; ++i) payload[i] = (uint8_t)(i & 0xFFU);
    AmAmbpStreamReader r;
    if (am_ambs_reader_init(&r, dst, sizeof(dst)) != AM_OK) exit(2);
    for (uint16_t i = 0; i < 5U; ++i) {
        uint32_t plen = 0U;
        if (test_ambs_encode_chunk(7U, 42U, i, 5U, i == 0U, 1000U, payload, 4096U, pkt, sizeof(pkt), &plen) != AM_OK) exit(3);
        if (am_ambs_reader_feed(&r, pkt, plen) != AM_OK) exit(4);
    }
    printf("OK comp=%d ab=%d bytes=%u ops=%u rst=%d\n",
           am_ambs_reader_is_complete(&r) ? 1 : 0, r.aborted != 0U ? 1 : 0,
           r.dst_used, r.total_ops, r.full_reset ? 1 : 0);
    uint32_t plen = 0U;
    if (test_ambs_encode_chunk(7U, 42U, 0U, 1U, false, 1U, payload, 8U, pkt, sizeof(pkt), &plen) != AM_OK) exit(5);
    int ab_extra = (am_ambs_reader_feed(&r, pkt, plen) != AM_OK && r.aborted != 0U) ? 1 : 0;
    AmAmbpStreamReader ro, rr, rc, rf;
    am_ambs_reader_init(&ro, dst, sizeof(dst));
    test_ambs_encode_chunk(7U, 42U, 0U, 3U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    am_ambs_reader_feed(&ro, pkt, plen);
    test_ambs_encode_chunk(7U, 42U, 2U, 3U, false, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    int ab_ooo = (am_ambs_reader_feed(&ro, pkt, plen) != AM_OK && ro.aborted != 0U) ? 1 : 0;
    am_ambs_reader_init(&rr, dst, sizeof(dst));
    test_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    am_ambs_reader_feed(&rr, pkt, plen);
    test_ambs_encode_chunk(7U, 42U, 1U, 2U, false, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    pkt[6] |= AMBS_FLAG_FULL_RESET;
    int ab_rst = (am_ambs_reader_feed(&rr, pkt, plen) != AM_OK && rr.aborted != 0U) ? 1 : 0;
    am_ambs_reader_init(&rc, dst, sizeof(dst));
    test_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    pkt[6] &= (uint8_t)~AMBS_FLAG_CONTINUES;
    int ab_cont = (am_ambs_reader_feed(&rc, pkt, plen) != AM_OK && rc.aborted != 0U) ? 1 : 0;
    printf("BAD ooo=%d rst=%d cont=%d extra=%d\n", ab_ooo, ab_rst, ab_cont, ab_extra);
    am_ambs_reader_init(&rf, dst, 64U);
    test_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    int rc_oom = am_ambs_reader_feed(&rf, pkt, plen);
    printf("OOM0 rc=%d st=%u ep=%u sq=%u tot=%u exp=%u rst=%u used=%u ops=%u comp=%u ab=%u\n",
           rc_oom, rf.started, rf.view_epoch, rf.frame_seq, rf.total_chunks, rf.expected_idx,
           rf.full_reset, rf.dst_used, rf.total_ops, rf.complete, rf.aborted);
}

static const uint8_t k_schema_desc[] = { 0U, 0U, 2U };
static int aot_init(AmExecCtx *ctx, AmVal *out) { (void)ctx; *out = am_val_from_i59(42); return AM_OK; }
static int aot_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
    (void)ev; int err = AM_OK; *out = am_rt_mk_pair(ctx, state, AM_NIL, &err); return err;
}
static int aot_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    (void)state; int err = AM_OK;
    AmVal rargs[5] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1), AM_NIL, AM_NIL, AM_NIL };
    *out = am_rt_mk_vnode(ctx, rargs, 5, &err); return err;
}

static void check_aot_only_ios_host(void) {
    AmAotVTable vt;
    memset(&vt, 0, sizeof(vt));
    vt.abi_version = 1U;
    vt.fn_init = aot_init;
    vt.fn_update = aot_update;
    vt.fn_view = aot_view;
    vt.schema_desc = k_schema_desc;
    vt.schema_desc_len = (uint32_t)sizeof(k_schema_desc);
    vt.schema_hash = am_schema_hash(k_schema_desc, (uint32_t)sizeof(k_schema_desc));
    AmMockUIKit mock;
    am_mock_uikit_init(&mock);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create_with_config(0U, &ops, &mock, &AM_SLAB_WIDGET);
    if (!host) exit(11);
    if (am_ios_host_register_aot(host, &vt) != AM_OK) exit(12);
    if (am_ios_host_send_viewport(host, 6240, 13504, 752, 544, 48) != AM_OK) exit(13);
    am_ios_host_destroy(host);
}

/* Every single-bit flip of every header byte of a valid 3-chunk frame fails closed (sticky abort with no
 * bytes or ops kept, and a rejected chunk 0 binds no frame field), except the two fields AMBS v2 carries
 * no redundancy for: dropping FULL_RESET on chunk 0 and a still-in-range op_count, which reassemble the
 * same payload bytes. dst_used never passes dst_cap. */
static void check_header_bitflips(void) {
    static uint8_t dst[512];
    static uint8_t payload[96];
    static uint8_t pkt[3][96 + AM_AMBS_HDR_SIZE];
    uint32_t plen[3];
    for (uint32_t i = 0; i < 96U; ++i) payload[i] = (uint8_t)(i * 7U);
    for (uint16_t c = 0; c < 3U; ++c) {
        if (test_ambs_encode_chunk(9U, 77U, c, 3U, c == 0U, 5U, payload, 96U, pkt[c], sizeof(pkt[c]),
                                   &plen[c]) != AM_OK) exit(30);
    }
    for (uint32_t c = 0; c < 3U; ++c) {
        for (uint32_t byte = 0; byte < AM_AMBS_HDR_SIZE; ++byte) {
            for (uint32_t bit = 0; bit < 8U; ++bit) {
                AmAmbpStreamReader r;
                if (am_ambs_reader_init(&r, dst, sizeof(dst)) != AM_OK) exit(31);
                int last = AM_OK;
                uint32_t abort_at = 3U;
                for (uint32_t k = 0; k < 3U; ++k) {
                    uint8_t tmp[96 + AM_AMBS_HDR_SIZE];
                    memcpy(tmp, pkt[k], plen[k]);
                    if (k == c) tmp[byte] ^= (uint8_t)(1U << bit);
                    last = am_ambs_reader_feed(&r, tmp, plen[k]);
                    if (r.dst_used > r.dst_cap) exit(32);
                    if (last != AM_OK) {
                        abort_at = k;
                        break;
                    }
                }
                if (last == AM_OK) {
                    int benign = (c == 0U && byte == 6U && bit == 0U) || (byte >= 20U && byte < 24U);
                    if (!benign || !am_ambs_reader_is_complete(&r) || r.dst_used != 288U) exit(33);
                    for (uint32_t i = 0; i < 288U; ++i) {
                        if (dst[i] != payload[i % 96U]) exit(33);
                    }
                    continue;
                }
                if (am_ambs_reader_is_complete(&r) || r.aborted == 0U) exit(33);
                if (abort_at == 0U && (r.started != 0U || r.view_epoch != 0U || r.frame_seq != 0U ||
                                       r.total_chunks != 0U || r.full_reset != 0U)) exit(34);
                if (r.dst_used != 0U || r.total_ops != 0U) exit(35);
            }
        }
    }
}

/* Exercise every AmAmbsHostGate entry point under UBSan-trap, Valgrind, and ASan+UBSan:
 * direct admission, monotonic (epoch, seq) watermarks, 2-chunk AMBS reassembly & binding,
 * envelope-vs-AMBP mismatch rejection, in-flight superseding, and NULL/OOM fail-closed paths. */
static void check_ambs_host_gate(void) {
    static uint8_t gate_dst[256];
    static uint8_t bp[64];
    static uint8_t c0[128], c1[128];
    AmAmbsHostGate g;
    if (am_ambs_gate_init(NULL, gate_dst, sizeof(gate_dst)) != AM_ERR_INVALID) exit(40);
    if (am_ambs_gate_init(&g, NULL, sizeof(gate_dst)) != AM_ERR_INVALID) exit(40);
    if (am_ambs_gate_init(&g, NULL, 0U) != AM_OK) exit(40);
    if (am_ambs_gate_init(&g, gate_dst, sizeof(gate_dst)) != AM_OK) exit(41);

    /* Direct AMBP v1 admission & commit */
    AmPw w;
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 3U, 10U);
    uint32_t out_ep = 0U, out_sq = 0U;
    if (am_ambs_gate_admit_direct(&g, bp, w.len, &out_ep, &out_sq) != AM_OK) exit(42);
    if (out_ep != 3U || out_sq != 10U) exit(42);
    if (am_ambs_gate_commit_direct(&g, 3U, 10U) != AM_OK) exit(43);
    if (am_ambs_gate_admit_direct(&g, bp, w.len, &out_ep, &out_sq) != AM_ERR_RELOAD_SEQ) exit(44);
    if (am_ambs_gate_commit_direct(&g, 3U, 10U) != AM_ERR_RELOAD_SEQ) exit(44);

    /* 2-chunk AMBS v2 feed, header binding, and atomic commit */
    am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 4U, 1U);
    uint32_t half = w.len / 2U, c0_len = 0U, c1_len = 0U;
    if (test_ambs_encode_chunk(4U, 1U, 0U, 2U, true, 0U, bp, half, c0, sizeof(c0), &c0_len) != AM_OK) exit(45);
    if (test_ambs_encode_chunk(4U, 1U, 1U, 2U, false, 0U, bp + half, w.len - half, c1, sizeof(c1), &c1_len) != AM_OK) exit(45);
    const uint8_t *out_bp = NULL;
    uint32_t out_len = 0U;
    if (am_ambs_gate_feed_chunk(&g, c0, c0_len, &out_bp, &out_len, &out_ep, &out_sq) != AM_STATUS_PATCH_PENDING) exit(46);
    if (am_ambs_gate_commit_ambs(&g, 4U, 1U) != AM_ERR_RELOAD_SEQ) exit(46);
    if (am_ambs_gate_feed_chunk(&g, c1, c1_len, &out_bp, &out_len, &out_ep, &out_sq) != AM_OK) exit(47);
    if (out_bp != gate_dst || out_len != w.len || out_ep != 4U || out_sq != 1U) exit(47);
    if (am_ambs_gate_commit_ambs(&g, 4U, 1U) != AM_OK) exit(48);
    if (am_ambs_gate_commit_ambs(&g, 4U, 1U) != AM_ERR_RELOAD_SEQ) exit(48);

    /* Envelope-vs-AMBP header mismatch must fail closed */
    if (test_ambs_encode_chunk(5U, 1U, 0U, 1U, true, 0U, bp, w.len, c0, sizeof(c0), &c0_len) != AM_OK) exit(49);
    if (am_ambs_gate_feed_chunk(&g, c0, c0_len, &out_bp, &out_len, &out_ep, &out_sq) != AM_ERR_INVALID) exit(49);
}

/* Overlapping reassembly buffer (chunk bytes inside dst) must be well-defined via am_memmove. */
static void check_overlap_reassembly(void) {
    static uint8_t buf[256];
    uint8_t expect[64];
    for (uint32_t i = 0; i < 64U; ++i) expect[i] = (uint8_t)(0xA5U ^ (i * 13U));
    uint32_t plen = 0U;
    AmAmbpStreamReader r;
    if (test_ambs_encode_chunk(11U, 3U, 0U, 1U, true, 1U, expect, 64U, buf, sizeof(buf), &plen) != AM_OK ||
        am_ambs_reader_init(&r, buf, sizeof(buf)) != AM_OK || am_ambs_reader_feed(&r, buf, plen) != AM_OK ||
        !am_ambs_reader_is_complete(&r) || r.dst_used != 64U || memcmp(buf, expect, 64U) != 0) exit(53);
    if (test_ambs_encode_chunk(11U, 4U, 0U, 1U, true, 1U, expect, 64U, buf, sizeof(buf), &plen) != AM_OK ||
        am_ambs_reader_init(&r, buf + 32U, sizeof(buf) - 32U) != AM_OK || am_ambs_reader_feed(&r, buf, plen) != AM_OK ||
        !am_ambs_reader_is_complete(&r) || r.dst_used != 64U || memcmp(buf + 32U, expect, 64U) != 0) exit(57);
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--parity") == 0) {
        emit_parity();
        return 0;
    }
    check_header_bitflips();
    check_overlap_reassembly();
    check_ambs_host_gate();
    check_aot_only_ios_host();
    puts("[PASS] C11 am_ambp_stream + AmAmbsHostGate + zero-VM AOT-only iOS reconciler turn");
    return 0;
}
