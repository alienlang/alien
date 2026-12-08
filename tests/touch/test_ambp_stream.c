/*
 * tests/touch/test_ambp_stream.c -- Wave 12C unit, differential parity, and
 * zero-VM -DALIEN_TOUCH_RELEASE -DALIEN_TOUCH_AOT_ONLY iOS host execution gate.
 */
#include "am_ambp_stream.h"
#include "am_aot_rt.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static void emit_parity(void) {
    printf("CNT %u %u %u %u %u\n",
           am_ambs_chunk_count(0U, 1024U),
           am_ambs_chunk_count(1024U, 1024U),
           am_ambs_chunk_count(1025U, 1024U),
           am_ambs_chunk_count(65536U, 1024U),
           am_ambs_chunk_count(65537U, 1024U));

    static uint8_t dst[32768];
    static uint8_t payload[4096];
    static uint8_t pkt[4096 + AM_AMBS_HDR_SIZE];
    for (uint32_t i = 0; i < 4096U; ++i) payload[i] = (uint8_t)(i & 0xFFU);

    AmAmbpStreamReader r;
    if (am_ambs_reader_init(&r, dst, sizeof(dst)) != AM_OK) exit(2);
    for (uint16_t i = 0; i < 5U; ++i) {
        uint32_t plen = 0U;
        if (am_ambs_encode_chunk(7U, 42U, i, 5U, i == 0U, 1000U,
                                 payload, 4096U, pkt, sizeof(pkt), &plen) != AM_OK) exit(3);
        if (am_ambs_reader_feed(&r, pkt, plen) != AM_OK) exit(4);
    }
    printf("OK comp=%d ab=%d bytes=%u ops=%u rst=%d\n",
           am_ambs_reader_is_complete(&r) ? 1 : 0,
           am_ambs_reader_is_aborted(&r) ? 1 : 0,
           r.dst_used, r.total_ops, r.full_reset ? 1 : 0);

    /* Extra post-complete chunk -> sticky abort */
    uint32_t plen = 0U;
    if (am_ambs_encode_chunk(7U, 42U, 0U, 1U, false, 1U, payload, 8U, pkt, sizeof(pkt), &plen) != AM_OK) exit(5);
    int rc_extra = am_ambs_reader_feed(&r, pkt, plen);
    int ab_extra = (rc_extra != AM_OK && am_ambs_reader_is_aborted(&r)) ? 1 : 0;

    /* Out-of-order chunk 2 before chunk 1 */
    AmAmbpStreamReader ro;
    am_ambs_reader_init(&ro, dst, sizeof(dst));
    am_ambs_encode_chunk(7U, 42U, 0U, 3U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    am_ambs_reader_feed(&ro, pkt, plen);
    am_ambs_encode_chunk(7U, 42U, 2U, 3U, false, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    int ab_ooo = (am_ambs_reader_feed(&ro, pkt, plen) != AM_OK && am_ambs_reader_is_aborted(&ro)) ? 1 : 0;

    /* FULL_RESET on chunk 1 (tampered flags) */
    AmAmbpStreamReader rr;
    am_ambs_reader_init(&rr, dst, sizeof(dst));
    am_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    am_ambs_reader_feed(&rr, pkt, plen);
    am_ambs_encode_chunk(7U, 42U, 1U, 2U, false, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    pkt[6] |= AMBS_FLAG_FULL_RESET;
    int ab_rst = (am_ambs_reader_feed(&rr, pkt, plen) != AM_OK && am_ambs_reader_is_aborted(&rr)) ? 1 : 0;

    /* Missing CONTINUES on chunk 0 of 2 */
    AmAmbpStreamReader rc;
    am_ambs_reader_init(&rc, dst, sizeof(dst));
    am_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    pkt[6] &= (uint8_t)~AMBS_FLAG_CONTINUES;
    int ab_cont = (am_ambs_reader_feed(&rc, pkt, plen) != AM_OK && am_ambs_reader_is_aborted(&rc)) ? 1 : 0;

    printf("BAD ooo=%d rst=%d cont=%d extra=%d\n", ab_ooo, ab_rst, ab_cont, ab_extra);

    /* Chunk 0 larger than the reassembly buffer: the abort is atomic, so no frame field binds. */
    AmAmbpStreamReader rf;
    am_ambs_reader_init(&rf, dst, 64U);
    am_ambs_encode_chunk(7U, 42U, 0U, 2U, true, 10U, payload, 100U, pkt, sizeof(pkt), &plen);
    int rc_oom = am_ambs_reader_feed(&rf, pkt, plen);
    printf("OOM0 rc=%d st=%u ep=%u sq=%u tot=%u exp=%u rst=%u used=%u ops=%u comp=%u ab=%u\n",
           rc_oom, rf.started, rf.view_epoch, rf.frame_seq, rf.total_chunks, rf.expected_idx,
           rf.full_reset, rf.dst_used, rf.total_ops, rf.complete, rf.aborted);

    static const AmAotLineEntry entries[4] = {
        {1U, 0U,  0U, 4U, 10U},
        {1U, 32U, 0U, 8U, 14U},
        {1U, 96U, 0U, 2U, 21U},
        {2U, 16U, 1U, 1U, 55U}
    };
    static const char *const files[2] = {"app.aln", "view.aln"};
    AmAotLineMap lm = {entries, 4U, files, 2U};
    const AmAotLineEntry *q[4] = {
        am_aot_lookup_line(&lm, 1U, 48U),
        am_aot_lookup_line(&lm, 1U, 96U),
        am_aot_lookup_line(&lm, 2U, 8U),
        am_aot_lookup_line(&lm, 2U, 100U)
    };
    printf("LM");
    for (int i = 0; i < 4; ++i) {
        if (q[i] == NULL) printf(" none");
        else printf(" %u:%u:%u", q[i]->file_idx, q[i]->line, q[i]->col);
    }
    putchar('\n');
}

/* Minimal AOT module verifying zero-VM -DALIEN_TOUCH_RELEASE -DALIEN_TOUCH_AOT_ONLY boot & turn! */
static const uint8_t k_schema_desc[] = { 0U, 0U, 2U }; /* 0 user types, root = SD_I59 */

static int aot_init(AmExecCtx *ctx, AmVal *out) {
    (void)ctx;
    *out = am_val_from_i59(42);
    return AM_OK;
}

static int aot_update(AmExecCtx *ctx, AmVal state, AmVal ev, AmVal *out) {
    (void)ev;
    int err = AM_OK;
    *out = am_rt_mk_pair(ctx, state, AM_NIL, &err);
    return err;
}

static int aot_view(AmExecCtx *ctx, AmVal state, AmVal *out) {
    (void)state;
    int err = AM_OK;
    AmVal rargs[5] = {
        am_val_from_i59(AM_VIEW_BOX),
        am_val_from_i59(1),
        AM_NIL,
        AM_NIL,
        AM_NIL
    };
    *out = am_rt_mk_vnode(ctx, rargs, 5, &err);
    return err;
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
        if (am_ambs_encode_chunk(9U, 77U, c, 3U, c == 0U, 5U, payload, 96U, pkt[c], sizeof(pkt[c]),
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
                if (am_ambs_reader_is_complete(&r) || !am_ambs_reader_is_aborted(&r)) exit(33);
                if (abort_at == 0U && (r.started != 0U || r.view_epoch != 0U || r.frame_seq != 0U ||
                                       r.total_chunks != 0U || r.full_reset != 0U)) exit(34);
                if (r.dst_used != 0U || r.total_ops != 0U) exit(35);
            }
        }
    }
}

int main(int argc, char **argv) {
    if (argc >= 2 && strcmp(argv[1], "--parity") == 0) {
        emit_parity();
        return 0;
    }
    check_header_bitflips();
    check_aot_only_ios_host();
    puts("[PASS] C11 am_ambp_stream + zero-VM AOT-only iOS reconciler turn");
    return 0;
}
