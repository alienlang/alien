/*
 * tests/touch/test_adversarial_fuzz.c -- Adversarial wire-packet fuzzing,
 * UTF-8/emoji/surrogate edge cases, and nested PRESENT_STACK + LAZY_LIST +
 * TEXT_FIELD stress suite for AlienTouch (C11 core + iOS reconciler).
 */
#include "test_touch_bc_helper.h"
#include "am_ios_reconciler.h"
#include "AMUIKitMockRuntime.h"

static void require(bool ok, const char *msg) {
    g_checks++;
    if (!ok) { fprintf(stderr, "[FAIL] test_adversarial_fuzz: %s\n", msg); exit(EXIT_FAILURE); }
}

static uint8_t *slurp_file(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb"); require(f != NULL, "fopen fixture");
    require(fseek(f, 0, SEEK_END) == 0, "fseek end");
    long n = ftell(f); require(n > 0 && n <= (long)AM_BC_MAX_BYTES, "ftell fixture");
    require(fseek(f, 0, SEEK_SET) == 0, "fseek set");
    uint8_t *buf = (uint8_t *)malloc((size_t)n); require(buf != NULL, "malloc fixture");
    require(fread(buf, 1, (size_t)n, f) == (size_t)n, "fread fixture");
    fclose(f); *out_len = (size_t)n; return buf;
}

static int apply_patch_raw(AmIosHost *host, const uint8_t *buf, uint32_t len, bool *out_nr) {
    AmPatchEnvelope env; memset(&env, 0, sizeof(env));
    env.patch_bytes = buf; env.patch_len = len;
    env.measure_env_gen = am_ios_host_measure_env_gen(host);
    *out_nr = false;
    return am_ios_host_apply_patch(host, &env, out_nr);
}

static int drive_counter_measures(AmApp *app, int rc, AmPatchEnvelope *pe, AmMeasureEnvelope *me) {
    while (rc == AM_STATUS_MEASURE_PENDING) {
        uint8_t mr[AM_AMMR_HDR_SIZE + 12U * 32U];
        uint32_t n = am_rd_u32(me->ammq_bytes + 20); require(n <= 32U, "counter measure batch");
        am_ammr_write_header(mr, sizeof(mr), me->round, me->pending_token, me->measure_env_gen, n);
        size_t pos = AM_AMMQ_HDR_SIZE;
        for (uint32_t i = 0; i < n; ++i) {
            uint32_t rid = am_rd_u32(me->ammq_bytes + pos);
            uint16_t tlen = am_rd_u16(me->ammq_bytes + pos + 18);
            am_wr_u32(mr + AM_AMMR_HDR_SIZE + i * 12U, rid);
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 4, (int32_t)(tlen * 128U));
            am_wr_i32(mr + AM_AMMR_HDR_SIZE + i * 12U + 8, 280);
            pos += 20U + tlen;
        }
        rc = am_app_provide_measures(app, me->pending_token, mr, AM_AMMR_HDR_SIZE + 12U * n, pe, me);
    }
    return rc;
}

static void pw_write_present(AmPw *w, uint8_t depth, const uint32_t *sids, const uint32_t *rids,
                             const uint8_t *kinds, const char **titles) {
    uint32_t tot = 0;
    for (uint8_t i = 0; i < depth; ++i) tot += (uint32_t)strlen(titles[i]);
    am_pw_present_begin(w, depth, tot);
    for (uint8_t i = 0; i < depth; ++i)
        am_pw_present_entry(w, sids[i], rids[i], kinds[i], (const uint8_t *)titles[i], (uint16_t)strlen(titles[i]));
}

static void test_fuzz_malformed_ambc(const uint8_t *vc, size_t cl, const uint8_t *vp, size_t pl) {
    size_t slab_size = am_app_required_bytes();
    size_t max_len = (cl > pl ? cl : pl) + 256U;
    void *slab = malloc(slab_size);
    uint8_t *mut = (uint8_t *)malloc(max_len), *vs = (uint8_t *)malloc(AM_BC_VERIFY_SCRATCH);
    require(slab && mut && vs, "ambc fuzz buffers");
    AmBcView view;
    for (size_t cut = 0; cut < (cl < 96U ? cl : 96U); ++cut)
        require(am_bc_verify(vc, cut, 0x1FU, vs, &view) < 0, "truncated AMBC rejected");
    for (size_t off = 0; off < AM_AMBC_HDR_SIZE; ++off) {
        memcpy(mut, vc, cl); mut[off] ^= 0xFFU;
        if (am_bc_verify(mut, cl, 0U, vs, &view) == AM_OK) {
            AmApp *app = am_app_create_in_buffer(0U, slab, slab_size); require(app != NULL, "slab app");
            (void)am_app_load_bytecode(app, mut, cl); am_app_destroy(app);
        }
        g_checks++;
    }
    uint64_t rng = UINT64_C(0xa1b2c3d4e5f60718);
    for (int i = 0; i < 600; ++i) {
        const uint8_t *seed = (i % 2 == 0) ? vc : vp; size_t sl = (i % 2 == 0) ? cl : pl, cur = sl;
        if (i < 150) {
            cur = (size_t)rand_u32(&rng, 257U);
            for (size_t j = 0; j < cur; ++j) mut[j] = (uint8_t)rand_u32(&rng, 256U);
            if (cur >= 4U && (i % 3 == 0)) am_wr_u32(mut, AM_MAGIC_AMBC);
        } else if (i < 300) {
            cur = (size_t)rand_u32(&rng, (uint32_t)sl); memcpy(mut, seed, cur);
        } else {
            memcpy(mut, seed, cur);
            for (int f = 0, nf = 1 + (int)rand_u32(&rng, 8U); f < nf; ++f) {
                size_t pos = (size_t)rand_u32(&rng, (uint32_t)cur);
                uint8_t mask = (uint8_t)(1U << rand_u32(&rng, 8U));
                mut[pos] ^= mask;
            }
            if (i % 5 == 0 && cur + 16U <= max_len) { memset(mut + cur, 0xAB, 16); cur += 16U; }
        }
        if (am_bc_verify(mut, cur, 0x1FU, vs, &view) == AM_OK && (i % 4 == 0)) {
            AmApp *app = am_app_create_in_buffer(0x1FU, slab, slab_size); require(app != NULL, "fuzz app");
            (void)am_app_load_bytecode(app, mut, cur); am_app_destroy(app);
        }
        g_checks++;
    }
    free(vs); free(mut); free(slab);
    puts("[PASS] 1. malformed AMBC fuzzing (700+ truncated/mutated/random packets)");
}

static void test_fuzz_malformed_ambp(void) {
    uint8_t seed_buf[1024], mut[4096]; AmPw w;
    am_pw_begin(&w, seed_buf, sizeof(seed_buf), false);
    am_pw_create(&w, 1, AM_VIEW_VSTACK); am_pw_create(&w, 2, AM_VIEW_TEXT); am_pw_create(&w, 3, AM_VIEW_TEXT_FIELD);
    am_pw_set_root(&w, 1); am_pw_insert_child(&w, 1, 2, 0); am_pw_insert_child(&w, 1, 3, 1);
    am_pw_set_str(&w, 2, AM_PROP_TEXT, (const uint8_t *)"hello", 5);
    am_pw_set_i32(&w, 3, AM_PROP_FIELD_ID, 11); am_pw_set_i32(&w, 3, AM_PROP_TEXT_REV, 1);
    am_pw_set_str(&w, 3, AM_PROP_TEXT, (const uint8_t *)"edit", 4);
    am_pw_frame(&w, 1, 0, 0, 5120, 10240); am_pw_frame(&w, 2, 0, 0, 5120, 320); am_pw_frame(&w, 3, 0, 320, 5120, 480);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
    require(!w.overflow && w.len > AM_AMBP_HDR_SIZE + 5U, "seed AMBP ok");
    bool has_hello = false;
    for (size_t p = AM_AMBP_HDR_SIZE; p + 5U <= w.len; ++p)
        if (memcmp(seed_buf + p, "hello", 5) == 0) { has_hello = true; break; }
    require(has_hello, "seed AMBP contains hello");

    AmMockUIKit *mock = (AmMockUIKit *)malloc(sizeof(*mock)); require(mock != NULL, "alloc mock");
    am_mock_uikit_init(mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0U, &ops, mock); require(host != NULL, "host");
    bool nr = false;
    for (uint32_t cut = 0; cut < w.len; ++cut) {
        uint32_t before = mock->mutation_calls;
        require(apply_patch_raw(host, seed_buf, cut, &nr) < 0 && !nr && mock->mutation_calls == before, "trunc AMBP 0 muts");
    }
    uint64_t rng = UINT64_C(0x9e3779b97f4a7c15);
    for (int i = 0; i < 600; ++i) {
        size_t cur = w.len;
        if (i < 200) {
            cur = (size_t)rand_u32(&rng, 512U);
            for (size_t j = 0; j < cur; ++j) mut[j] = (uint8_t)rand_u32(&rng, 256U);
            if (cur >= AM_AMBP_HDR_SIZE && (i % 2 == 0)) {
                am_wr_u32(mut, AM_MAGIC_AMBP); am_wr_u16(mut + 4, AM_PROTO_VERSION); am_wr_u16(mut + 6, AMBP_FLAG_FULL_RESET);
                am_wr_u32(mut + 8, 1U); am_wr_u32(mut + 12, 1U); am_wr_u32(mut + 16, 1U + rand_u32(&rng, 16U));
            }
        } else {
            memcpy(mut, seed_buf, cur);
            if (i % 4 == 0) {
                size_t pos = (size_t)rand_u32(&rng, AM_AMBP_HDR_SIZE);
                uint8_t mask = (uint8_t)(1U + rand_u32(&rng, 255U));
                mut[pos] ^= mask;
            } else if (i % 4 == 1) {
                size_t pos = AM_AMBP_HDR_SIZE + (size_t)rand_u32(&rng, (uint32_t)(cur - AM_AMBP_HDR_SIZE));
                uint8_t mask = (uint8_t)(1U + rand_u32(&rng, 255U));
                mut[pos] ^= mask;
            } else if (i % 4 == 2) {
                mut[cur++] = 0x7FU;
            } else {
                bool mutated = false;
                for (size_t p = AM_AMBP_HDR_SIZE; p + 5U <= cur; ++p) {
                    if (memcmp(mut + p, "hello", 5) == 0) {
                        mut[p] = 0xEDU; mut[p + 1] = 0xA0U; mut[p + 2] = 0x80U;
                        mutated = true; break;
                    }
                }
                require(mutated, "targeted UTF-8 mut");
            }
        }
        uint16_t flags = 0; uint32_t ep = 0, seq = 0, opc = 0;
        if (am_ambp_parse_header(mut, cur, &flags, &ep, &seq, &opc) == AM_OK && opc <= AM_MAX_PATCH_OPS) {
            size_t pos = AM_AMBP_HDR_SIZE; AmBpOp op;
            for (uint32_t k = 0; k < opc && am_ambp_next_op(mut, cur, &pos, &op) == AM_OK; ++k) {}
        }
        if (apply_patch_raw(host, mut, (uint32_t)cur, &nr) == AM_OK) {
            am_ios_host_destroy(host); am_mock_uikit_init(mock);
            host = am_ios_host_create(0U, &ops, mock); require(host != NULL, "recreate host");
        }
        g_checks++;
    }
    am_ios_host_destroy(host); free(mock);
    puts("[PASS] 2. malformed AMBP fuzzing (700+ truncated/mutated/random packets)");
}

static void test_fuzz_malformed_amev(const uint8_t *bc, size_t bl) {
    AmApp *app = am_app_create(0U);
    require(app != NULL && am_app_load_bytecode(app, bc, bl) == AM_OK, "amev load");
    Ev vp, tap; ev_begin(&vp, 0, 0, 0); ev_viewport(&vp, 16, 320 * 16, 640 * 16, 1U);
    AmPatchEnvelope pe; AmMeasureEnvelope me;
    int rc = drive_counter_measures(app, am_app_step(app, vp.buf, vp.len, &pe, &me), &pe, &me);
    require(rc == AM_STATUS_PATCH_PENDING && am_app_commit(app, pe.pending_token) == AM_OK, "commit boot");

    ev_begin(&tap, 0, 1U, 1U); ev_ui(&tap, AM_EV_TAP, 3U, 1U, 0, 0, 1U);
    for (size_t cut = 0; cut < tap.len; ++cut)
        require(am_app_step(app, tap.buf, cut, &pe, &me) < 0, "truncated AMEV rejected");

    uint8_t mut[512]; uint64_t rng = UINT64_C(0x243f6a8885a308d3);
    for (int i = 0; i < 600; ++i) {
        size_t cur = tap.len;
        if (i < 250) {
            cur = (size_t)rand_u32(&rng, 320U);
            for (size_t j = 0; j < cur; ++j) mut[j] = (uint8_t)rand_u32(&rng, 256U);
            if (cur >= AM_AMEV_HDR_SIZE && (i % 2 == 0)) {
                am_wr_u32(mut, AM_MAGIC_AMEV); am_wr_u16(mut + 4, AM_PROTO_VERSION);
                am_wr_u16(mut + 6, (uint16_t)(rand_u32(&rng, 16U) << 2));
            }
        } else if (i < 450) {
            memcpy(mut, tap.buf, cur);
            if (i % 3 == 0) mut[AM_AMEV_HDR_SIZE] = (uint8_t)(AM_EV_KIND_MAX + 1U + rand_u32(&rng, 200U));
            else if (i % 3 == 1) am_wr_u16(mut + AM_AMEV_HDR_SIZE + 2, (uint16_t)(1U + rand_u32(&rng, 1000U)));
            else { mut[AM_AMEV_HDR_SIZE] = AM_EV_TEXT_CHANGE; am_wr_u16(mut + AM_AMEV_HDR_SIZE + 2, 3U); mut[cur++] = 0xEDU; mut[cur++] = 0xA0U; mut[cur++] = 0x80U; }
        } else {
            memcpy(mut, tap.buf, cur);
            if (i % 4 == 0) am_wr_u16(mut + 4, 2U);
            else if (i % 4 == 1) am_wr_u16(mut + 6, 0x0004U);
            else if (i % 4 == 2) am_wr_u32(mut + 16, AM_MAX_EVENTS_PER_BATCH + 1U);
            else mut[cur++] = 0U;
        }
        AmEvHdr hdr; AmEvRec recs[16]; (void)am_amev_decode(mut, cur, &hdr, recs, 16U);
        rc = am_app_step(app, mut, cur, &pe, &me);
        if (rc == AM_STATUS_MEASURE_PENDING) (void)am_app_abort(app, me.pending_token, AM_ABORT_VALIDATION);
        else if (rc == AM_STATUS_PATCH_PENDING) (void)am_app_abort(app, pe.pending_token, AM_ABORT_VALIDATION);
        else require(rc < 0, "malformed AMEV");
    }
    rc = drive_counter_measures(app, am_app_step(app, tap.buf, tap.len, &pe, &me), &pe, &me);
    require(rc == AM_STATUS_PATCH_PENDING && am_app_commit(app, pe.pending_token) == AM_OK, "tap post-fuzz");
    require(am_app_committed_frame_seq(app) == 2U, "frame seq == 2");
    am_app_destroy(app);
    puts("[PASS] 3. malformed AMEV fuzzing (660+ packets + live app integrity verified)");
}

static void amst_prep(AmApp *app) {
    am_arena_reset(&app->nursery[0]); app->ctx.fuel = AM_MAX_FUEL_INSTR; app->ctx.work = AM_MAX_WORK_UNITS;
}

static void test_fuzz_malformed_amst(void) {
    AmApp *app = am_app_create(0U); require(app != NULL, "amst app");
    app->ctx.arena = &app->nursery[0]; amst_prep(app);
    static const uint8_t desc[] = { 0, 0, AMST_TAG_VEC, AMST_TAG_UTF8 }, nil_desc[] = { 0, 0, AMST_TAG_NIL };
    int err = 0;
    AmVal elems[2] = { am_rt_mk_str(&app->ctx, (const uint8_t *)"ok", 2U, &err),
                       am_rt_mk_str(&app->ctx, (const uint8_t *)"\xf0\x9f\x9a\x80", 4U, &err) };
    require(err == AM_OK, "mk_str");
    AmVal vec_val = am_rt_mk_vec(&app->ctx, elems, 2U, &err); require(err == AM_OK, "mk_vec");
    uint8_t valid[256], bomb[512], mut[512]; uint32_t valid_len = 0U; AmVal out = AM_NIL;
    require(am_amst_encode(&app->ctx, vec_val, desc, sizeof(desc), valid, sizeof(valid), &valid_len) == AM_OK, "encode");
    amst_prep(app); require(am_amst_decode_amstval(&app->ctx, valid, valid_len, &out) == AM_OK, "decode amstval");
    amst_prep(app); require(am_amst_decode_direct(&app->ctx, valid, valid_len, desc, sizeof(desc), &out) == AM_OK, "decode direct");
    for (uint32_t cut = 0; cut < valid_len; ++cut) {
        amst_prep(app); require(am_amst_decode_amstval(&app->ctx, valid, cut, &out) < 0, "trunc AMST");
    }

    am_wr_u32(bomb, AM_MAGIC_AMST); am_wr_u16(bomb + 4, AM_PROTO_VERSION); am_wr_u16(bomb + 6, 0U);
    am_wr_u64(bomb + 8, am_schema_hash(nil_desc, sizeof(nil_desc))); am_wr_u32(bomb + 16, sizeof(nil_desc));
    memcpy(bomb + 20, nil_desc, sizeof(nil_desc));
    size_t bp = 20U + sizeof(nil_desc);
    for (unsigned d = 0; d < AM_AMST_MAX_DEPTH + 2U; ++d) { bomb[bp++] = AMST_TAG_VEC; am_wr_u32(bomb + bp, 1U); bp += 4U; }
    bomb[bp++] = AMST_TAG_NIL;
    amst_prep(app); require(am_amst_decode_amstval(&app->ctx, bomb, (uint32_t)bp, &out) < 0, "depth bomb");
    bp = 20U + sizeof(nil_desc); bomb[bp++] = AMST_TAG_VEC; am_wr_u32(bomb + bp, AM_AMST_MAX_NODES + 5U); bp += 4U;
    amst_prep(app); require(am_amst_decode_amstval(&app->ctx, bomb, (uint32_t)bp, &out) < 0, "count bomb");

    uint64_t rng = UINT64_C(0x7f4a7c159e3779b9);
    for (int i = 0; i < 600; ++i) {
        uint32_t cur = valid_len;
        if (i < 250) {
            cur = rand_u32(&rng, 256U);
            for (uint32_t j = 0; j < cur; ++j) mut[j] = (uint8_t)rand_u32(&rng, 256U);
            if (cur >= 24U && (i % 2 == 0)) { am_wr_u32(mut, AM_MAGIC_AMST); am_wr_u16(mut + 4, AM_PROTO_VERSION); am_wr_u16(mut + 6, 0U); }
        } else {
            memcpy(mut, valid, cur);
            if (i % 4 == 0) mut[20U + sizeof(desc)] = (uint8_t)(8U + rand_u32(&rng, 240U));
            else if (i % 4 == 1) { mut[cur - 2] = 0xC0U; mut[cur - 1] = 0x80U; }
            else if (i % 4 == 2) mut[cur++] = AMST_TAG_NIL;
            else {
                uint32_t pos = rand_u32(&rng, cur);
                uint8_t mask = (uint8_t)(1U << rand_u32(&rng, 8U));
                mut[pos] ^= mask;
            }
        }
        amst_prep(app); (void)am_amst_decode_amstval(&app->ctx, mut, cur, &out);
        amst_prep(app); (void)am_amst_decode_direct(&app->ctx, mut, cur, desc, sizeof(desc), &out);
        g_checks++;
    }
    am_app_destroy(app);
    puts("[PASS] 4. malformed AMST fuzzing (640+ depth-bomb/mutated/random packets)");
}

static void test_utf8_emoji_surrogate_edges(void) {
    static const uint8_t v0[] = {0}, v1[] = {0}, v2[] = {'a',0,0x7F}, v3[] = {0xC2,0x80,0xDF,0xBF};
    static const uint8_t v4[] = {0xE0,0xA0,0x80,0xED,0x9F,0xBF,0xEE,0x80,0x80,0xEF,0xBF,0xBF};
    static const uint8_t v5[] = {0xF0,0x90,0x80,0x80,0xF0,0x9F,0x98,0x80,0xF4,0x8F,0xBF,0xBF};
    static const uint8_t v6[] = {0xF0,0x9F,0x91,0xA8,0xE2,0x80,0x8D,0xF0,0x9F,0x91,0xA9,0xE2,0x80,0x8D,
                                 0xF0,0x9F,0x91,0xA7,0xE2,0x80,0x8D,0xF0,0x9F,0x91,0xA6};
    const struct { const uint8_t *b; size_t n; uint32_t cps; } valids[7] = {
        {v0,0,0}, {v1,1,1}, {v2,3,3}, {v3,4,2}, {v4,12,4}, {v5,12,3}, {v6,25,7}
    };
    for (size_t i = 0; i < 7U; ++i) {
        require(am_utf8_valid(valids[i].b, valids[i].n), "valid UTF-8");
        require(am_utf8_codepoints(valids[i].b, valids[i].n) == valids[i].cps, "cps");
    }
    static const struct { const uint8_t b[8]; size_t n; } inv[26] = {
        {{0x80},1}, {{0xBF},1}, {{0xC0,0x80},2}, {{0xC1,0xBF},2}, {{0xC2},1}, {{0xC2,0x41},2},
        {{0xE0,0x80,0x80},3}, {{0xE0,0x9F,0xBF},3}, {{0xE0,0xA0},2}, {{0xED,0xA0,0x80},3},
        {{0xED,0xAD,0xBF},3}, {{0xED,0xAE,0x80},3}, {{0xED,0xAF,0xBF},3}, {{0xED,0xB0,0x80},3},
        {{0xED,0xBF,0xBF},3}, {{0xED,0xA0,0xBD,0xED,0xB8,0x80},6}, {{0xF0,0x80,0x80,0x80},4},
        {{0xF0,0x8F,0xBF,0xBF},4}, {{0xF0,0x9F,0x98},3}, {{0xF4,0x90,0x80,0x80},4},
        {{0xF5,0x80,0x80,0x80},4}, {{0xF8,0x88,0x80,0x80,0x80},5}, {{0xFE},1}, {{0xFF},1},
        {{'a',0xED,0xA0,0x80,'z'},5}, {{'a',0,0xC0,0x80},4}
    };
    for (size_t i = 0; i < 26U; ++i) {
        require(!am_utf8_valid(inv[i].b, inv[i].n), "invalid UTF-8");
        uint8_t ev[128]; AmEvRec r, out; AmEvHdr hdr; memset(&r, 0, sizeof(r));
        r.kind = AM_EV_TEXT_CHANGE; r.target_node_id = 1U; r.handler_id = 1U; r.str = inv[i].b; r.str_len = (uint16_t)inv[i].n;
        int h = am_amev_write_header(ev, sizeof(ev), 0, 1, 1, 1), rr = am_amev_write_record(ev + h, sizeof(ev) - (size_t)h, &r);
        require(h > 0 && rr > 0 && am_amev_decode(ev, (size_t)(h + rr), &hdr, &out, 1U) < 0, "AMEV bad UTF-8");
    }
    puts("[PASS] 5. UTF-8 / emoji / ZWJ / embedded NUL / surrogate / overlong edge cases");
}

static void test_nested_present_lazy_textfield_stress(void) {
    AmMockUIKit *mock = (AmMockUIKit *)malloc(sizeof(*mock)); require(mock != NULL, "mock");
    am_mock_uikit_init(mock); AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *host = am_ios_host_create(0U, &ops, mock); require(host != NULL, "host");
    uint8_t *pbuf = (uint8_t *)malloc(65536); require(pbuf != NULL, "pbuf");
    const uint32_t total = 200000U; const int32_t item_h = 640, list_w = 5120, list_h = 2560;
    const int64_t content_h = (int64_t)total * (int64_t)item_h;
    uint32_t epoch = 0, next_id = 100U; bool nr = false; AmPw w;
    static const char *titles[8] = { "Nav0", "Sheet1-\xf0\x9f\x94\xa5", "Alert2", "Nav3", "Sheet4", "Alert5", "Nav6", "Sheet7-\xe6\xb0\xb4" };
    static const uint32_t depth_seq[5] = { 1, 4, 8, 3, 0 };

    for (int cycle = 0; cycle < 4; ++cycle) {
        epoch++; uint32_t seq = 1U, root = next_id++, mlist = next_id++, mtf = next_id++, rows[4];
        for (int k = 0; k < 4; ++k) rows[k] = next_id++;
        am_pw_begin(&w, pbuf, 65536, false);
        am_pw_create(&w, root, AM_VIEW_VSTACK); am_pw_create(&w, mlist, AM_VIEW_LAZY_LIST); am_pw_create(&w, mtf, AM_VIEW_TEXT_FIELD);
        for (int k = 0; k < 4; ++k) am_pw_create(&w, rows[k], AM_VIEW_TEXT);
        am_pw_set_root(&w, root); pw_write_present(&w, 0, NULL, NULL, NULL, NULL);
        am_pw_insert_child(&w, root, mlist, 0); am_pw_insert_child(&w, root, mtf, 1);
        for (int k = 0; k < 4; ++k) am_pw_insert_child(&w, mlist, rows[k], (uint32_t)k);
        am_pw_set_i32(&w, mtf, AM_PROP_FIELD_ID, 500); am_pw_set_i32(&w, mtf, AM_PROP_TEXT_REV, 1);
        am_pw_set_str(&w, mtf, AM_PROP_TEXT, (const uint8_t *)"main-\xf0\x9f\x9a\x80", 9);
        am_pw_frame(&w, root, 0, 0, list_w, list_h + 480); am_pw_frame(&w, mlist, 0, 0, list_w, list_h);
        am_pw_frame(&w, mtf, 0, list_h, list_w, 480);
        for (int k = 0; k < 4; ++k) am_pw_frame(&w, rows[k], 0, k * item_h, list_w, item_h);
        am_pw_list_window(&w, mlist, 10U, total, 0, 4, item_h, content_h, 0, 0, 0, 0);
        am_pw_finish(&w, AMBP_FLAG_FULL_RESET, epoch, seq);
        require(!w.overflow && apply_patch_raw(host, pbuf, w.len, &nr) == AM_OK && !nr && am_ios_host_live_count(host) == 7U, "stress boot");

        uint32_t mroots[8], mtfs[8], sids[8], cur = 0; uint8_t mkinds[8];
        for (size_t s = 0; s < 5U; ++s) {
            seq++; uint32_t tgt = depth_seq[s]; am_pw_begin(&w, pbuf, 65536, false);
            if (tgt > cur) {
                for (uint32_t d = cur; d < tgt; ++d) {
                    mroots[d] = next_id++; mtfs[d] = next_id++; sids[d] = 1000U + d; mkinds[d] = (uint8_t)(AM_PRES_NAV + (d % 3U));
                    am_pw_create(&w, mroots[d], AM_VIEW_VSTACK); am_pw_create(&w, mtfs[d], AM_VIEW_TEXT_FIELD);
                    am_pw_insert_child(&w, mroots[d], mtfs[d], 0); am_pw_set_i32(&w, mtfs[d], AM_PROP_FIELD_ID, (int32_t)(600U + d));
                    am_pw_set_i32(&w, mtfs[d], AM_PROP_TEXT_REV, 1);
                    am_pw_set_str(&w, mtfs[d], AM_PROP_TEXT, (const uint8_t *)titles[d], (uint16_t)strlen(titles[d]));
                    am_pw_frame(&w, mroots[d], 0, 0, list_w, 1600); am_pw_frame(&w, mtfs[d], 0, 0, list_w, 480);
                }
                pw_write_present(&w, (uint8_t)tgt, sids, mroots, mkinds, titles);
            } else {
                pw_write_present(&w, (uint8_t)tgt, sids, mroots, mkinds, titles);
                for (uint32_t d = tgt; d < cur; ++d) {
                    am_pw_remove_child(&w, mroots[d], mtfs[d]); am_pw_destroy(&w, mtfs[d]); am_pw_destroy(&w, mroots[d]);
                }
            }
            cur = tgt;
            uint32_t first = (uint32_t)((s + 1U) * 30000U); int64_t orig = (int64_t)first * (int64_t)item_h;
            am_pw_list_window(&w, mlist, 10U, total, first, first + 4U, item_h, content_h, orig, orig, (uint32_t)(s + 1U), (uint32_t)(s + 1U));
            if (s % 2 == 0) {
                am_pw_set_i32(&w, mtf, AM_PROP_TEXT_REV, (int32_t)(s * 2U + 3U));
                am_pw_set_str(&w, mtf, AM_PROP_TEXT, (const uint8_t *)"rev-first-\xf0\x9f\x8e\x89", 14);
            } else {
                am_pw_set_str(&w, mtf, AM_PROP_TEXT, (const uint8_t *)"txt-first-\xe6\x97\xa5\xe6\x9c\xac", 16);
                am_pw_set_i32(&w, mtf, AM_PROP_TEXT_REV, (int32_t)(s * 2U + 3U));
            }
            am_pw_finish(&w, 0, epoch, seq);
            require(!w.overflow && apply_patch_raw(host, pbuf, w.len, &nr) == AM_OK && !nr && am_ios_host_live_count(host) == 7U + cur * 2U, "stress step");
        }
        require(am_ios_host_live_count(host) == 7U, "all 8 modals destroyed");
    }
    free(pbuf); am_ios_host_destroy(host); free(mock);
    puts("[PASS] 6. nested PRESENT_STACK (depth 0..8) + LAZY_LIST deep rebase + TEXT_FIELD stress");
}

static void test_writers_decoders_tiers_and_rollover(const uint8_t *counter, size_t len) {
    uint8_t canary[40], ev[AM_AMEV_HDR_SIZE + AM_AMEV_REC_HDR_SIZE] = {0}, bp[64];
    for (uint32_t cap = 0; cap < AM_AMBP_HDR_SIZE; ++cap) {
        memset(canary, 0xA5, sizeof(canary)); AmPw pw;
        am_pw_begin(&pw, canary, cap, false); am_pw_create(&pw, 1, AM_VIEW_TEXT); am_pw_finish(&pw, AMBP_FLAG_FULL_RESET, 1, 1);
        require(pw.overflow && pw.ops == 0U, "short AMBP");
        for (size_t i = 0; i < sizeof(canary); ++i) require(canary[i] == 0xA5, "AMBP canary");
    }
    for (uint32_t cap = 0; cap < AM_AMEF_HDR_SIZE; ++cap) {
        memset(canary, 0xA5, sizeof(canary)); AmEfWriter ew; am_amef_begin(&ew, canary, cap);
        require(am_amef_add(&ew, 1, AM_EFF_LOG, NULL, 0) == AM_ERR_EFFECT_CAP, "short AMEF");
        am_amef_finish(&ew, 1);
        for (size_t i = 0; i < sizeof(canary); ++i) require(canary[i] == 0xA5, "AMEF canary");
    }
    require(am_amev_write_header(ev, sizeof(ev), 0, 0, 0, 1) > 0, "AMEV hdr"); ev[AM_AMEV_HDR_SIZE] = AM_EV_TAP;
    AmEvHdr eh; AmEvRec er;
    require(am_amev_decode(ev, sizeof(ev), &eh, NULL, 1) == AM_ERR_INVALID
            && am_amev_decode(ev, sizeof(ev) - 1, &eh, &er, 1) == AM_ERR_INVALID
            && am_amev_decode(ev, sizeof(ev), &eh, &er, 1) == AM_OK, "AMEV decode bounds");

    AmPw w; am_pw_begin(&w, bp, sizeof(bp), false);
    am_pw_create(&w, 0, AM_VIEW_TEXT); am_pw_bind(&w, 1, AM_EV_KIND_MAX + 1, 7); am_pw_unset(&w, 1, UINT16_MAX);
    am_pw_finish(&w, AMBP_FLAG_FULL_RESET, 1, 1);
    const size_t offs[3] = { AM_AMBP_HDR_SIZE, AM_AMBP_HDR_SIZE + 6U, AM_AMBP_HDR_SIZE + 16U };
    for (size_t i = 0; i < 3U; ++i) { size_t p = offs[i]; AmBpOp op; require(am_ambp_next_op(bp, w.len, &p, &op) == AM_ERR_INVALID && p == offs[i], "bad op"); }
    am_wr_u32(bp + 16, AM_MAX_PATCH_OPS); uint16_t fl; uint32_t ep, sq, cnt;
    require(am_ambp_parse_header(bp, w.len, &fl, &ep, &sq, &cnt) == AM_ERR_INVALID, "op count overflow");

    const AmSlabConfig *tiers[2] = { &AM_SLAB_COMPACT, &AM_SLAB_FEED };
    uint8_t *mut = (uint8_t *)malloc(len); require(mut != NULL, "mut");
    for (size_t i = 0; i < 2U; ++i) {
        AmApp *app = am_app_create_with_config(0, tiers[i]); require(app != NULL, "small slab");
        for (size_t cut = 0; cut < len; ++cut) require(am_app_load_bytecode(app, counter, cut) == AM_ERR_VERIFY, "trunc AMBC");
        const uint32_t caps[2] = { tiers[i]->bc_max_consts, tiers[i]->bc_max_strs };
        for (uint32_t p = 0; p < 2U; ++p) {
            memcpy(mut, counter, len); am_wr_u32(mut + 24 + 4 * p, caps[p] + 1U); bc_rehash(mut, len);
            require(am_app_load_bytecode(app, mut, len) == AM_ERR_VERIFY, "oversized pool");
        }
        require(am_app_load_bytecode(app, counter, len) == AM_OK, "slot clean");
        am_app_destroy(app);

        enum { CH = 257 };
        app = am_app_create_with_config(0, tiers[i]); require(app != NULL, "rollover slab");
        uint8_t *old = app->tree_buf[app->tree_active], *cand = app->tree_buf[1U - app->tree_active];
        AmTreeHdr *h = am_tree_hdr(old); memset(h, 0, 64U + sizeof(AmTNode));
        h->cap = app->cfg.tree_snapshot_bytes; h->main_root = 1; h->node_count = 1; h->next_node_id = AM_ROLLOVER_LIMIT;
        am_tree_nodes(old)->kind = AM_VIEW_VSTACK; am_tree_nodes(old)->node_id = 1;
        memcpy(cand, old, 64U + sizeof(AmTNode)); am_tree_hdr(cand)->node_count += CH;
        AmTNode *ns = am_tree_nodes(cand); memset(ns + 1, 0, CH * sizeof(AmTNode));
        ns[0].first_child = 1; ns[0].child_count = CH;
        for (uint32_t j = 1; j <= CH; ++j) { ns[j].kind = AM_VIEW_BOX; ns[j].parent = 1; ns[j].key = j; }
        app->has_tree = true; app->committed_view_epoch = 1; app->committed_frame_seq = 1; app->next_view_epoch = 2;
        am_turn_begin(app, AM_TK_STEP);
        int plen = am_reconcile_emit(app);
        require(plen > 0 && app->turn.is_full_reset && am_ambp_parse_header(app->patch_buf, (size_t)plen, &fl, &ep, &sq, &cnt) == AM_OK
                && fl == AMBP_FLAG_FULL_RESET && ep == 2 && sq == 1, "wide rollover");
        for (uint32_t j = 0; j <= CH; ++j) require(ns[j].node_id == j + 1U, "dense IDs");
        am_turn_rollback(app); am_app_destroy(app);
    }
    free(mut);
}

int main(int argc, char **argv) {
    require(argc == 3, "usage: test_adversarial_fuzz COUNTER.ambc PULSE_FEED.ambc");
    size_t cl = 0, pl = 0;
    uint8_t *counter = slurp_file(argv[1], &cl), *pulse = slurp_file(argv[2], &pl);
    test_writers_decoders_tiers_and_rollover(counter, cl);
    test_fuzz_malformed_ambc(counter, cl, pulse, pl);
    test_fuzz_malformed_ambp();
    test_fuzz_malformed_amev(counter, cl);
    test_fuzz_malformed_amst();
    test_utf8_emoji_surrogate_edges();
    test_nested_present_lazy_textfield_stress();
    free(pulse); free(counter);
    printf("[PASS] AlienTouch C11 adversarial fuzz suite: %llu checks, 0 failures\n", (unsigned long long)g_checks);
    return 0;
}
