/* tests/touch/test_ambp_stream.c -- Wave 12C AMBS v2 unit, parity, and AOT-only iOS host gate. */
#include "am_ambp_stream.h"
#include "test_ambs_encode_helper.h"
#include "am_aot_rt.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define MUST(c, code) do { if (!(c)) exit(code); } while (0)

static void emit_parity(void) {
    static uint8_t dst[32768], payload[4096], pkt[4096 + AM_AMBS_HDR_SIZE];
    for (uint32_t i = 0; i < 4096U; ++i) payload[i] = (uint8_t)(i & 0xFFU);
    AmAmbpStreamReader r, ro, rr, rc, rf; uint32_t plen = 0U;
    MUST(am_ambs_reader_init(&r, dst, sizeof(dst)) == AM_OK, 2);
    for (uint16_t i = 0; i < 5U; ++i) {
        MUST(test_ambs_encode_chunk(7U, 42U, i, 5U, i == 0U, 1000U, payload, 4096U, pkt, sizeof(pkt), &plen) == AM_OK, 3);
        MUST(am_ambs_reader_feed(&r, pkt, plen) == AM_OK, 4);
    }
    printf("OK comp=%d ab=%d bytes=%u ops=%u rst=%d\n", am_ambs_reader_is_complete(&r) ? 1 : 0, r.aborted ? 1 : 0, r.dst_used, r.total_ops, r.full_reset ? 1 : 0);
    MUST(test_ambs_encode_chunk(7U, 42U, 0U, 1U, false, 1U, payload, 8U, pkt, sizeof(pkt), &plen) == AM_OK, 5);
    int ab_extra = (am_ambs_reader_feed(&r, pkt, plen) != AM_OK && r.aborted) ? 1 : 0;

    am_ambs_reader_init(&ro, dst, sizeof(dst));
    test_ambs_encode_chunk(7U, 42U, 0U, 3U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen); am_ambs_reader_feed(&ro, pkt, plen);
    test_ambs_encode_chunk(7U, 42U, 2U, 3U, false, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    int ab_ooo = (am_ambs_reader_feed(&ro, pkt, plen) != AM_OK && ro.aborted) ? 1 : 0;

    am_ambs_reader_init(&rr, dst, sizeof(dst));
    test_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen); am_ambs_reader_feed(&rr, pkt, plen);
    test_ambs_encode_chunk(7U, 42U, 1U, 2U, false, 10U, payload, 100U, pkt, sizeof(pkt), &plen); pkt[6] |= AMBS_FLAG_FULL_RESET;
    int ab_rst = (am_ambs_reader_feed(&rr, pkt, plen) != AM_OK && rr.aborted) ? 1 : 0;

    am_ambs_reader_init(&rc, dst, sizeof(dst));
    test_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen); pkt[6] &= (uint8_t)~AMBS_FLAG_CONTINUES;
    int ab_cont = (am_ambs_reader_feed(&rc, pkt, plen) != AM_OK && rc.aborted) ? 1 : 0;
    printf("BAD ooo=%d rst=%d cont=%d extra=%d\n", ab_ooo, ab_rst, ab_cont, ab_extra);

    am_ambs_reader_init(&rf, dst, 64U);
    test_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    int rc_oom = am_ambs_reader_feed(&rf, pkt, plen);
    printf("OOM0 rc=%d st=%u ep=%u sq=%u tot=%u exp=%u rst=%u used=%u ops=%u comp=%u ab=%u\n",
           rc_oom, rf.started, rf.view_epoch, rf.frame_seq, rf.total_chunks, rf.expected_idx,
           rf.full_reset, rf.dst_used, rf.total_ops, rf.complete, rf.aborted);
}

static const uint8_t k_sd[] = { 0U, 0U, 2U };
static int aot_init(AmExecCtx *c, AmVal *o) { (void)c; *o = am_val_from_i59(42); return AM_OK; }
static int aot_upd(AmExecCtx *c, AmVal s, AmVal e, AmVal *o) { (void)e; int r = AM_OK; *o = am_rt_mk_pair(c, s, AM_NIL, &r); return r; }
static int aot_view(AmExecCtx *c, AmVal s, AmVal *o) {
    (void)s; int r = AM_OK; AmVal a[5] = { am_val_from_i59(AM_VIEW_BOX), am_val_from_i59(1), AM_NIL, AM_NIL, AM_NIL };
    *o = am_rt_mk_vnode(c, a, 5, &r); return r;
}

static void check_header_bitflips(void) {
    static uint8_t dst[512], payload[96], pkt[3][96 + AM_AMBS_HDR_SIZE]; uint32_t plen[3];
    for (uint32_t i = 0; i < 96U; ++i) payload[i] = (uint8_t)(i * 7U);
    for (uint16_t c = 0; c < 3U; ++c)
        MUST(test_ambs_encode_chunk(9U, 77U, c, 3U, c == 0U, 5U, payload, 96U, pkt[c], sizeof(pkt[c]), &plen[c]) == AM_OK, 30);
    for (uint32_t c = 0; c < 3U; ++c)
        for (uint32_t byte = 0; byte < AM_AMBS_HDR_SIZE; ++byte)
            for (uint32_t bit = 0; bit < 8U; ++bit) {
                AmAmbpStreamReader r; MUST(am_ambs_reader_init(&r, dst, sizeof(dst)) == AM_OK, 31);
                int last = AM_OK; uint32_t abort_at = 3U;
                for (uint32_t k = 0; k < 3U; ++k) {
                    uint8_t tmp[96 + AM_AMBS_HDR_SIZE]; memcpy(tmp, pkt[k], plen[k]);
                    if (k == c) tmp[byte] ^= (uint8_t)(1U << bit);
                    last = am_ambs_reader_feed(&r, tmp, plen[k]); MUST(r.dst_used <= r.dst_cap, 32);
                    if (last != AM_OK) { abort_at = k; break; }
                }
                if (last == AM_OK) {
                    /* Only benign header flips: chunk 0 byte 6 bit 0 (FULL_RESET) and bytes 20..23 (total_ops hint). */
                    MUST(((c == 0U && byte == 6U && bit == 0U) || (byte >= 20U && byte < 24U)) &&
                         am_ambs_reader_is_complete(&r) && r.dst_used == 288U, 33);
                    for (uint32_t i = 0; i < 288U; ++i) MUST(dst[i] == payload[i % 96U], 33);
                } else {
                    MUST(!am_ambs_reader_is_complete(&r) && r.aborted != 0U, 33);
                    MUST(abort_at != 0U || (!r.started && !r.view_epoch && !r.frame_seq && !r.total_chunks && !r.full_reset), 34);
                    MUST(r.dst_used == 0U && r.total_ops == 0U, 35);
                }
            }
}

static void check_gate_and_overlap(void) {
    static uint8_t gdst[256], bp[64], c0[128], c1[128], buf[256];
    uint8_t expect[64]; uint32_t oe = 0, os = 0, ol = 0, l0 = 0, l1 = 0, plen = 0; const uint8_t *ob = NULL;
    AmAmbsHostGate g; AmPw w; AmAmbpStreamReader r;
    MUST(am_ambs_gate_init(NULL, gdst, sizeof(gdst)) == AM_ERR_INVALID && am_ambs_gate_init(&g, NULL, sizeof(gdst)) == AM_ERR_INVALID &&
         am_ambs_gate_init(&g, NULL, 0U) == AM_OK && am_ambs_gate_init(&g, gdst, sizeof(gdst)) == AM_OK, 40);
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 3U, 10U);
    MUST(am_ambs_gate_admit_direct(&g, bp, w.len, &oe, &os) == AM_OK && oe == 3U && os == 10U &&
         am_ambs_gate_commit_direct(&g, 3U, 10U) == AM_OK &&
         am_ambs_gate_admit_direct(&g, bp, w.len, &oe, &os) == AM_ERR_RELOAD_SEQ &&
         am_ambs_gate_commit_direct(&g, 3U, 10U) == AM_ERR_RELOAD_SEQ, 44);
    am_pw_begin(&w, bp, sizeof(bp), false); am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 4U, 1U);
    MUST(test_ambs_encode_chunk(4U, 1U, 0U, 2U, true, 0U, bp, w.len / 2U, c0, sizeof(c0), &l0) == AM_OK &&
         test_ambs_encode_chunk(4U, 1U, 1U, 2U, false, 0U, bp + w.len / 2U, w.len - w.len / 2U, c1, sizeof(c1), &l1) == AM_OK, 45);
    MUST(am_ambs_gate_feed_chunk(&g, c0, l0, &ob, &ol, &oe, &os) == AM_STATUS_PATCH_PENDING &&
         am_ambs_gate_commit_ambs(&g, 4U, 1U) == AM_ERR_RELOAD_SEQ &&
         am_ambs_gate_feed_chunk(&g, c1, l1, &ob, &ol, &oe, &os) == AM_OK &&
         ob == gdst && ol == w.len && oe == 4U && os == 1U &&
         am_ambs_gate_commit_ambs(&g, 4U, 1U) == AM_OK && am_ambs_gate_commit_ambs(&g, 4U, 1U) == AM_ERR_RELOAD_SEQ, 48);
    MUST(test_ambs_encode_chunk(5U, 1U, 0U, 1U, true, 0U, bp, w.len, c0, sizeof(c0), &l0) == AM_OK &&
         am_ambs_gate_feed_chunk(&g, c0, l0, &ob, &ol, &oe, &os) == AM_ERR_INVALID, 49);

    for (uint32_t i = 0; i < 64U; ++i) expect[i] = (uint8_t)(0xA5U ^ (i * 13U));
    MUST(test_ambs_encode_chunk(11U, 3U, 0U, 1U, true, 1U, expect, 64U, buf, sizeof(buf), &plen) == AM_OK &&
         am_ambs_reader_init(&r, buf, sizeof(buf)) == AM_OK && am_ambs_reader_feed(&r, buf, plen) == AM_OK &&
         am_ambs_reader_is_complete(&r) && r.dst_used == 64U && memcmp(buf, expect, 64U) == 0, 53);
    MUST(test_ambs_encode_chunk(11U, 4U, 0U, 1U, true, 1U, expect, 64U, buf, sizeof(buf), &plen) == AM_OK &&
         am_ambs_reader_init(&r, buf + 32U, sizeof(buf) - 32U) == AM_OK && am_ambs_reader_feed(&r, buf, plen) == AM_OK &&
         am_ambs_reader_is_complete(&r) && r.dst_used == 64U && memcmp(buf + 32U, expect, 64U) == 0, 57);
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--parity") == 0) { emit_parity(); return 0; }
    check_header_bitflips();
    check_gate_and_overlap();
    AmAotVTable vt = { .abi_version = 1U, .fn_init = aot_init, .fn_update = aot_upd, .fn_view = aot_view,
                       .schema_desc = k_sd, .schema_desc_len = sizeof(k_sd), .schema_hash = am_schema_hash(k_sd, sizeof(k_sd)) };
    AmMockUIKit mock; am_mock_uikit_init(&mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create_with_config(0U, &ops, &mock, &AM_SLAB_WIDGET);
    MUST(host && am_ios_host_register_aot(host, &vt) == AM_OK && am_ios_host_send_viewport(host, 6240, 13504, 752, 544, 48) == AM_OK, 13);
    am_ios_host_destroy(host);
    puts("[PASS] C11 am_ambp_stream + AmAmbsHostGate + zero-VM AOT-only iOS reconciler turn");
    return 0;
}
