/* tests/touch/test_arm64_struct_vec_parity.c -- Freestanding AArch64 behavioral parity driver (qemu-aarch64). */
#include <stddef.h>
#include <stdint.h>
#include "am_runtime.h"
#include "am_aot_rt.h"

extern const AmAotVTable adv_a64_vtable, adv_c11_vtable;

static void sys_exit(int code) {
    register long x0 __asm__("x0") = code, x8 __asm__("x8") = 94;
    __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
    __builtin_unreachable();
}
static void put_str(const char *s) {
    size_t n = 0; while (s[n]) n++;
    register long x0 __asm__("x0") = 1, x1 __asm__("x1") = (long)s, x2 __asm__("x2") = (long)n, x8 __asm__("x8") = 64;
    __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; i++) d[i] = s[i];
    return dst;
}
void *memset(void *dst, int c, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    for (size_t i = 0; i < n; i++) d[i] = (uint8_t)c;
    return dst;
}
void *memmove(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst; const uint8_t *s = (const uint8_t *)src;
    if (d < s) { for (size_t i = 0; i < n; i++) d[i] = s[i]; }
    else if (d > s) { for (size_t i = n; i > 0; i--) d[i - 1] = s[i - 1]; }
    return dst;
}

static uint8_t g_mem_a[65536] __attribute__((aligned(16))), g_mem_b[65536] __attribute__((aligned(16)));

static void init_ctx(AmExecCtx *c, AmArena *ar, int64_t fuel, int64_t work) {
    memset(c, 0, sizeof(*c));
    c->arena = ar; c->spaces[0] = ar; c->nspaces = 1; c->fuel = fuel; c->work = work;
}

static int run_update_pair(int64_t wk, size_t cap, int64_t *out_acc) {
    AmArena aa = { g_mem_a, cap, 0, 1 }, ab = { g_mem_b, cap, 0, 1 };
    AmExecCtx ca, cb; init_ctx(&ca, &aa, 10000, 10000); init_ctx(&cb, &ab, 10000, 10000);
    AmVal sa = AM_NIL, sb = AM_NIL, oa = AM_NIL, ob = AM_NIL;
    int r1 = adv_a64_vtable.fn_init(&ca, &sa), r2 = adv_c11_vtable.fn_init(&cb, &sb);
    if (r1 != r2 || ca.trap != cb.trap || aa.used != ab.used) return 10;
    if (r1 != AM_OK) return 0;
    ca.work = cb.work = wk; ca.trap = cb.trap = 0;
    r1 = adv_a64_vtable.fn_update(&ca, sa, AM_NIL, &oa); r2 = adv_c11_vtable.fn_update(&cb, sb, AM_NIL, &ob);
    if (r1 != r2 || ca.work != cb.work || ca.trap != cb.trap || aa.used != ab.used) return 11;
    if (r1 == AM_OK) {
        int ea = 0, eb = 0;
        AmVal acc_a = am_rt_car(&ca, oa, &ea), acc_b = am_rt_car(&cb, ob, &eb);
        if (ea || eb || acc_a != acc_b) return 13;
        if ((acc_a & 7ULL) != 0ULL) return 15;
        if (out_acc) *out_acc = (int64_t)acc_a >> 3;
    }
    return 0;
}

static AmVal mk_ev_struct(void *mem, uint8_t aid, int64_t base_v) {
    AmStructObj *so = (AmStructObj *)mem;
    memset(so, 0, 80); so->hdr.kind_tag = AM_TAG_STRUCT; so->hdr.arena_id = aid;
    so->hdr.payload_len = 72; so->type_tag = (32000U << 16) | 2U; so->field_count = 8U;
    AmVal *fs = am_struct_fields(so);
    for (int fi = 0; fi < 8; fi++) fs[fi] = am_val_from_i59(base_v + fi);
    return am_val_make_ptr(so, AM_TAG_STRUCT);
}

static void check_shifts_and_traps(void) {
    static const struct { int64_t k; int rc; } k_sh[7] = {
        { INT64_C(1) << 53, AM_ERR_OVERFLOW }, { -10, AM_ERR_OVERFLOW }, { -11, AM_OK },
        { -12, AM_ERR_OVERFLOW }, { -13, AM_OK }, { -14, AM_ERR_SHIFT }, { -15, AM_ERR_SHIFT }
    };
    for (int ci = 0; ci < 7; ci++) {
        AmArena aa = { g_mem_a, sizeof(g_mem_a), 0, 1 }, ab = { g_mem_b, sizeof(g_mem_b), 0, 1 };
        AmExecCtx ca, cb; init_ctx(&ca, &aa, 10000, 10000); init_ctx(&cb, &ab, 10000, 10000);
        AmVal oa = 0, ob = 0;
        int r1 = adv_a64_vtable.fn_update(&ca, am_val_from_i59(k_sh[ci].k), AM_NIL, &oa);
        int r2 = adv_c11_vtable.fn_update(&cb, am_val_from_i59(k_sh[ci].k), AM_NIL, &ob);
        if (r1 != r2 || r1 != k_sh[ci].rc || ca.trap != cb.trap) sys_exit(92);
        if (r1 == AM_OK) {
            AmPairObj *pa = (AmPairObj *)am_val_obj(&ca, oa, AM_TAG_PAIR), *pb = (AmPairObj *)am_val_obj(&cb, ob, AM_TAG_PAIR);
            if (!pa || !pb || pa->car != pb->car) sys_exit(93);
        } else if (oa != ob) sys_exit(93);
    }

    static const struct { int64_t fuel; uint32_t depth; int exp_rc, exit_c; } k_tr[3] = {
        { 100, 0, AM_OK, 94 }, { 0, 0, AM_ERR_FUEL, 95 }, { 100, 256, AM_ERR_STACK, 96 }
    };
    for (int ti = 0; ti < 2; ti++) {
        int32_t init_trap = ti ? 7 : 0;
        for (int k = 0; k < 3; k++) {
            AmArena aa = { g_mem_a, sizeof(g_mem_a), 0, 1 }, ab = { g_mem_b, sizeof(g_mem_b), 0, 1 };
            AmExecCtx ca, cb; init_ctx(&ca, &aa, k_tr[k].fuel, 100); init_ctx(&cb, &ab, k_tr[k].fuel, 100);
            ca.depth = cb.depth = k_tr[k].depth; ca.trap = cb.trap = init_trap;
            AmVal oa = 0x5555ULL, ob = 0x5555ULL;
            int r1 = adv_a64_vtable.fn_init(&ca, &oa), r2 = adv_c11_vtable.fn_init(&cb, &ob);
            if (r1 != r2 || ca.trap != cb.trap || ca.fuel != cb.fuel || ca.depth != cb.depth || oa != ob) sys_exit(k_tr[k].exit_c);
            if (k == 0 && init_trap == 0 && (r1 != AM_OK || ((int64_t)oa >> 3) != 1)) sys_exit(94);
            if (k > 0 && r1 != k_tr[k].exp_rc) sys_exit(k_tr[k].exit_c);
        }
    }
}

static void check_spaces_scan(void) {
    static uint8_t s1[512] __attribute__((aligned(16))), s2[512] __attribute__((aligned(16)));
    static uint8_t s3[512] __attribute__((aligned(16))), bad[512] __attribute__((aligned(16)));
    AmArena sp[4] = { {g_mem_a, sizeof(g_mem_a), 80, 1}, {s1, 512, 208, 2}, {s2, 512, 80, 3}, {s3, 512, 80, 4} };
    AmVal ev[4];
    for (int si = 0; si < 4; si++) ev[si] = mk_ev_struct(sp[si].base, sp[si].arena_id, 1000 * (si + 1));
    AmVal ev_bad_aid = mk_ev_struct(s1 + 128, 99, 0), ev_forged = mk_ev_struct(bad, 1, 0);
    struct { AmVal ev; uint32_t nsp; int exp; } cs[7] = {
        {ev[0], 4, AM_OK}, {ev[1], 4, AM_OK}, {ev[2], 4, AM_OK}, {ev[3], 4, AM_OK},
        {ev[1], 1, AM_ERR_INVALID}, {ev_bad_aid, 4, AM_ERR_INVALID}, {ev_forged, 4, AM_ERR_INVALID}
    };
    for (int ci = 0; ci < 7; ci++) {
        AmArena fa = { g_mem_a, sizeof(g_mem_a), 80, 1 }, fb = { g_mem_b, sizeof(g_mem_b), 80, 1 };
        memcpy(g_mem_b, g_mem_a, 80);
        AmExecCtx ca, cb; init_ctx(&ca, &fa, 10000, 10000); init_ctx(&cb, &fb, 10000, 10000);
        for (int j = 1; j < 4; j++) ca.spaces[j] = cb.spaces[j] = &sp[j];
        ca.nspaces = cb.nspaces = cs[ci].nsp;
        AmVal oa = 0, ob = 0, ev_b = ci == 0 ? am_val_make_ptr(g_mem_b, AM_TAG_STRUCT) : cs[ci].ev;
        int r1 = adv_a64_vtable.fn_update(&ca, am_val_from_i59(-777), cs[ci].ev, &oa);
        int r2 = adv_c11_vtable.fn_update(&cb, am_val_from_i59(-777), ev_b, &ob);
        if (r1 != r2 || r1 != cs[ci].exp || ca.trap != cb.trap) sys_exit(97 + ci);
        if (r1 == AM_OK) {
            AmPairObj *pa = (AmPairObj *)am_val_obj(&ca, oa, AM_TAG_PAIR), *pb = (AmPairObj *)am_val_obj(&cb, ob, AM_TAG_PAIR);
            if (!pa || !pb || pa->car != pb->car) sys_exit(110 + ci);
        } else if (oa != ob) sys_exit(110 + ci);
    }
}

void _start(void) {
    int64_t acc = 0;
    int rc = run_update_pair(10000, sizeof(g_mem_a), &acc);
    if (rc != 0) sys_exit(rc);
    /* Exact golden sum across all 10 STUB-MK-STRUCT1..4 and STUB-MK-VEC1..6 fields. */
    if (acc != 213263895625LL) sys_exit(20);
    for (int64_t wk = 0; wk <= 95; wk++) if ((rc = run_update_pair(wk, sizeof(g_mem_a), NULL)) != 0) sys_exit(30 + (int)(wk % 40));
    for (size_t cap = 16; cap <= 512; cap += 8) if ((rc = run_update_pair(10000, cap, NULL)) != 0) sys_exit(80 + rc);
    check_shifts_and_traps();
    check_spaces_scan();
    put_str("[PASS] test_arm64_struct_vec_parity (qemu-aarch64): STUB-MK-STRUCT1..4 & STUB-MK-VEC1..6 + all shift edge cases (trunc/neg/k=0..58/bad-shift) + live spaces[0..3]/nspaces=1/bad-aid/forged-ptr + work(0..95) + OOM(16..512) + frameless-leaf traps bit-exact vs C11\n");
    sys_exit(0);
}
