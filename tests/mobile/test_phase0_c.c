/*
 * tests/mobile/test_phase0_c.c -- Phase 0 frozen contract tests & golden vectors.
 * Verifies header layouts, UB-free I_MOB math, portable 61-bit AmVal fixnums,
 * UTF-8 + embedded-NUL validation, SHA-256 / HMAC-SHA256 RFC vectors, and
 * emits a deterministic manifest of protocol constants for cross-check with
 * lib/exp/mobile/proto_ids.aln.
 */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <assert.h>
#include "../../ext/mobile/core/am_aot_rt.h"

static void test_i_mob_math(void) {
    int64_t r = 0;

    /* Boundaries */
    assert(am_i_mob_in_range(AM_I_MOB_MIN));
    assert(am_i_mob_in_range(AM_I_MOB_MAX));
    assert(!am_i_mob_in_range(AM_I_MOB_MIN - 1));
    assert(!am_i_mob_in_range(AM_I_MOB_MAX + 1));

    /* Add / sub */
    assert(am_mob_add(AM_I_MOB_MAX, 0, &r) && r == AM_I_MOB_MAX);
    assert(!am_mob_add(AM_I_MOB_MAX, 1, &r));
    assert(!am_mob_sub(AM_I_MOB_MIN, 1, &r));
    assert(am_mob_sub(AM_I_MOB_MIN, 0, &r) && r == AM_I_MOB_MIN);

    /* Sign-aware mul boundaries from EXP-MOBILE §2.2 */
    assert(am_mob_mul(AM_I_MOB_MIN, 1, &r) && r == AM_I_MOB_MIN);
    assert(am_mob_mul(-(INT64_C(1) << 57), 2, &r) && r == AM_I_MOB_MIN);
    assert(!am_mob_mul(AM_I_MOB_MIN, -1, &r));
    assert(!am_mob_mul(AM_I_MOB_MAX, 2, &r));
    assert(am_mob_mul(0, AM_I_MOB_MIN, &r) && r == 0);

    /* Div / mod */
    assert(am_mob_div_trunc(10, 0, &r) == AM_ERR_DIV_ZERO);
    assert(am_mob_div_trunc(AM_I_MOB_MIN, -1, &r) == AM_ERR_OVERFLOW);
    assert(am_mob_div_trunc(-7, 2, &r) == 0 && r == -3);
    assert(am_mob_mod_trunc(AM_I_MOB_MIN, -1, &r) == 0 && r == 0);
    assert(am_mob_mod_trunc(10, 0, &r) == AM_ERR_DIV_ZERO);
    assert(am_mob_mod_trunc(-7, 2, &r) == 0 && r == -1);

    /* Shifts */
    assert(am_mob_shl(1, 58, &r) == AM_ERR_OVERFLOW);
    assert(am_mob_shl(-1, 58, &r) == 0 && r == AM_I_MOB_MIN);
    assert(am_mob_shl(1, 57, &r) == 0 && r == (INT64_C(1) << 57));
    assert(am_mob_shl(1, -1, &r) == AM_ERR_SHIFT);
    assert(am_mob_shl(1, 59, &r) == AM_ERR_SHIFT);

    assert(am_mob_shr_arith(-1, 1, &r) == 0 && r == -1);
    assert(am_mob_shr_arith(-3, 1, &r) == 0 && r == -2);
    assert(am_mob_shr_arith(AM_I_MOB_MIN, 58, &r) == 0 && r == -1);
    assert(am_mob_shr_arith(AM_I_MOB_MAX, 58, &r) == 0 && r == 0);

    assert(am_mob_shr_log(-1, 1, &r) == 0 && r == AM_I_MOB_MAX);
    assert(am_mob_shr_log(-1, 0, &r) == 0 && r == -1);
    assert(am_mob_shr_log(-1, 58, &r) == 0 && r == 1);

    /* 64x64->128 muldiv floor */
    assert(am_muldiv_floor_u64(UINT64_C(1) << 40, UINT64_C(1) << 40, UINT64_C(1) << 30)
           == (UINT64_C(1) << 50));
    assert(am_muldiv_floor_u64(UINT64_C(1000000000000), UINT64_C(999999999999),
                               UINT64_C(1000000000000)) == UINT64_C(999999999999));
}

static void test_amval_fixnum(void) {
    static const int64_t cases[] = {
        0, 1, -1, 42, -42, 32767, -32768,
        AM_Q4_COORD_MIN, AM_Q4_COORD_MAX,
        AM_I_MOB_MIN, AM_I_MOB_MAX, AM_I_MOB_MIN + 1, AM_I_MOB_MAX - 1
    };
    for (size_t i = 0; i < sizeof(cases) / sizeof(cases[0]); ++i) {
        AmVal v = am_val_from_i59(cases[i]);
        assert(am_val_is_fixnum(v));
        assert(am_val_to_i59(v) == cases[i]);
    }
    assert(am_val_is_nil(AM_NIL));
    assert(am_val_is_bool(AM_TRUE) && am_val_is_bool(AM_FALSE));
    assert(!am_val_truthy(AM_NIL) && !am_val_truthy(AM_FALSE) && am_val_truthy(AM_TRUE));
    assert(am_val_truthy(am_val_from_i59(0)));
}

static void test_utf8_and_crypto(void) {
    /* Embedded NUL and 4-byte emoji */
    const uint8_t s_nul[] = { 'a', 0x00, 'b', 0xF0, 0x9F, 0x9A, 0x80 };
    assert(am_utf8_valid(s_nul, sizeof(s_nul)));
    assert(am_utf8_codepoints(s_nul, sizeof(s_nul)) == 4);
    assert(am_utf8_truncate_len(s_nul, sizeof(s_nul), 5) == 3);
    assert(am_utf8_truncate_len(s_nul, sizeof(s_nul), 7) == 7);

    /* Invalid overlong & surrogate UTF-8 */
    const uint8_t bad_overlong[] = { 0xC0, 0xAF };
    const uint8_t bad_surr[] = { 0xED, 0xA0, 0x80 };
    const uint8_t bad_trunc[] = { 0xF0, 0x9F, 0x9A };
    assert(!am_utf8_valid(bad_overlong, sizeof(bad_overlong)));
    assert(!am_utf8_valid(bad_surr, sizeof(bad_surr)));
    assert(!am_utf8_valid(bad_trunc, sizeof(bad_trunc)));

    /* NIST SHA-256("abc") = ba7816bf 8f01cfea 414140de 5dae2223 b00361a3 96177a9c b410ff61 f20015ad */
    uint8_t digest[32];
    const uint8_t abc[3] = { 'a', 'b', 'c' };
    const uint8_t exp_sha[32] = {
        0xba, 0x78, 0x16, 0xbf, 0x8f, 0x01, 0xcf, 0xea,
        0x41, 0x41, 0x40, 0xde, 0x5d, 0xae, 0x22, 0x23,
        0xb0, 0x03, 0x61, 0xa3, 0x96, 0x17, 0x7a, 0x9c,
        0xb4, 0x10, 0xff, 0x61, 0xf2, 0x00, 0x15, 0xad
    };
    am_sha256(abc, 3, digest);
    assert(am_ct_memeq(digest, exp_sha, 32));

    /* RFC 4231 Test Case 2: HMAC-SHA256("Jefe", "what do ya want for nothing?") */
    const uint8_t key[] = "Jefe";
    const uint8_t msg[] = "what do ya want for nothing?";
    const uint8_t exp_hmac[32] = {
        0x5b, 0xdc, 0xc1, 0x46, 0xbf, 0x60, 0x75, 0x4e,
        0x6a, 0x04, 0x24, 0x26, 0x08, 0x95, 0x75, 0xc7,
        0x5a, 0x00, 0x3f, 0x08, 0x9d, 0x27, 0x39, 0x83,
        0x9d, 0xec, 0x58, 0xb9, 0x64, 0xec, 0x38, 0x43
    };
    am_hmac_sha256(key, 4, msg, 28, digest);
    assert(am_ct_memeq(digest, exp_hmac, 32));
}

static void test_lazy_and_wire(void) {
    /* Zero-height & deep offset coverage */
    int64_t s_phys = am_lazy_phys_surface_q4(16);
    assert(s_phys == INT64_C(67108864));
    assert(am_lazy_max_rows(16, 16) == 256);
    assert(am_lazy_max_rows(128, 65536) == 64);
    assert(am_lazy_worst_vis_rows(1000, 0, 16) == 0);
    assert(am_lazy_worst_vis_rows(257, 512 * 16, 2 * 16) == 257);
    assert(am_lazy_is_viewport_covered(INT64_C(1) << 27, INT64_C(16) << 24, 0, 0, s_phys, 0, 0));
    /* Out-of-range restore offset rejected */
    assert(!am_lazy_is_viewport_covered(1600, 1600, 160, 0, s_phys, 0, 160));
    assert(am_lazy_is_viewport_covered(0, 1600, 160, 0, s_phys, 0, 160));

    /* LE wire roundtrip + BC instruction packing */
    uint8_t buf[16];
    am_wr_u32(buf, AM_MAGIC_AMBP);
    assert(buf[0] == 'A' && buf[1] == 'M' && buf[2] == 'B' && buf[3] == 'P');
    assert(am_rd_u32(buf) == AM_MAGIC_AMBP);
    am_wr_i64(buf, AM_I_MOB_MIN);
    assert(am_rd_i64(buf) == AM_I_MOB_MIN);

    uint32_t w = am_bc_enc_call(AM_OP_CALL, 63, 12, 4095);
    assert(am_bc_op(w) == AM_OP_CALL);
    assert(am_bc_call_dst(w) == 63);
    assert(am_bc_call_base(w) == 12);
    assert(am_bc_call_fn(w) == 4095);
}

int main(int argc, char **argv) {
    if (argc > 1 && strcmp(argv[1], "--dump-ids") == 0) {
        printf("AM_OK=%d\n", AM_OK);
        printf("AM_ERR_RELOAD_SEQ=%d\n", AM_ERR_RELOAD_SEQ);
        printf("AM_I_MOB_MIN=%lld\n", (long long)AM_I_MOB_MIN);
        printf("AM_I_MOB_MAX=%lld\n", (long long)AM_I_MOB_MAX);
        printf("AM_MAGIC_AMBP=%u\n", AM_MAGIC_AMBP);
        printf("AM_MAGIC_AMEV=%u\n", AM_MAGIC_AMEV);
        printf("AM_MAGIC_AMEF=%u\n", AM_MAGIC_AMEF);
        printf("AM_MAGIC_AMMQ=%u\n", AM_MAGIC_AMMQ);
        printf("AM_MAGIC_AMMR=%u\n", AM_MAGIC_AMMR);
        printf("AM_MAGIC_AMST=%u\n", AM_MAGIC_AMST);
        printf("AM_MAGIC_AMBC=%u\n", AM_MAGIC_AMBC);
        printf("AM_AMBP_HDR_SIZE=%u\n", AM_AMBP_HDR_SIZE);
        printf("AM_AMEV_REC_HDR_SIZE=%u\n", AM_AMEV_REC_HDR_SIZE);
        printf("AM_AMMQ_HDR_SIZE=%u\n", AM_AMMQ_HDR_SIZE);
        printf("AM_AMBC_HDR_SIZE=%u\n", AM_AMBC_HDR_SIZE);
        printf("AM_BP_SCROLL_RESTORE=%d\n", AM_BP_SCROLL_RESTORE);
        printf("AM_PROP_SCROLL_CONTENT_H=%d\n", AM_PROP_SCROLL_CONTENT_H);
        printf("AM_PROP_TEST_ID=%d\n", AM_PROP_TEST_ID);
        printf("AM_OP_COUNT=%d\n", AM_OP_COUNT);
        printf("AM_MAX_PRESENT_DEPTH=%u\n", AM_MAX_PRESENT_DEPTH);
        return 0;
    }
    test_i_mob_math();
    test_amval_fixnum();
    test_utf8_and_crypto();
    test_lazy_and_wire();
    printf("[PASS] Phase 0 C11 contracts, I_MOB math, AmVal, UTF-8, SHA-256/HMAC, LazyList math\n");
    return 0;
}
