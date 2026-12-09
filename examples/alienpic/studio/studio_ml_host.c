/*
 * examples/alienpic/studio/studio_ml_host.c -- Wave 13E Opt-in End-to-End Showcase:
 * Wires AlienTouch (ext/touch/core + am_ios_reconciler) to REAL ext/ml_mobile Wave 1
 * bit-exact AMPK quantization & dot-product kernels (ampk_select_tier -> quant_a8_32
 * + dot_q8_0 + dot_f32) through the opt-in touch.bridge.ml.v1 native effect contract.
 *
 * Strictly opt-in: ext/touch/core has ZERO references to ampk_* symbols (0 B core bloat).
 */
#include "AMUIKitMockRuntime.h"
#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_format.h"
#include "ampk_plan.h"
#include "adsp_abi.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

ADSP_DECLARE_KERNEL(adsp_studio_shutter);
ADSP_DECLARE_KERNEL(adsp_w6_comp_lim);

typedef struct {
    const uint8_t *data;
    size_t len;
} StudioMemReader;

static int studio_read_at(void *ctx, uint64_t off, uint8_t *dst, size_t n, size_t *out_n) {
    const StudioMemReader *m = (const StudioMemReader *)ctx;
    if (off >= m->len) { *out_n = 0u; return 0; }
    size_t avail = m->len - (size_t)off;
    size_t take = (n < avail) ? n : avail;
    memcpy(dst, m->data + off, take);
    *out_n = take;
    return 0;
}

static int studio_size(void *ctx, uint64_t *out_size) {
    const StudioMemReader *m = (const StudioMemReader *)ctx;
    *out_size = (uint64_t)m->len;
    return 0;
}

static void need(bool ok, const char *msg) {
    if (!ok) {
        fprintf(stderr, "FAIL [studio_ml_host]: %s\n", msg);
        exit(1);
    }
}

static size_t read_all(const char *path, uint8_t *buf, size_t cap) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "open studio_app.ambc");
    size_t n = fread(buf, 1, cap, f);
    need(n > 0 && feof(f) && !ferror(f), "read studio_app.ambc");
    need(fclose(f) == 0, "close studio_app.ambc");
    return n;
}

static const char *const WORLD_NAMES[6] = {
    "Europa", "Mars", "Kepler", "Titan", "Enceladus", "Proxima"
};

/* Pack a 32-dim prototype vector into one canonical Q8_0 block (2B f16 scale + 32B int8). */
static void make_q8_0_proto(const float *vec32, uint8_t out_block[34]) {
    float max_abs = 0.0f;
    for (int i = 0; i < 32; ++i) {
        float a = fabsf(vec32[i]);
        if (a > max_abs) max_abs = a;
    }
    float scale = (max_abs > 0.0f) ? (max_abs / 127.0f) : 1.0f;
    uint16_t d16 = ampk_f32_to_f16(scale);
    float d = ampk_f16_to_f32(d16);
    out_block[0] = (uint8_t)(d16 & 0xFFU);
    out_block[1] = (uint8_t)((d16 >> 8U) & 0xFFU);
    for (int i = 0; i < 32; ++i) {
        int q = (d > 0.0f) ? (int)lrintf(vec32[i] / d) : 0;
        if (q < -127) q = -127;
        if (q > 127) q = 127;
        out_block[2 + i] = (uint8_t)(int8_t)q;
    }
}

static int classify_photo_ml_mobile(const ampk_tier *tier, const float photo_feat[32],
                                    float *out_best_q8, float *out_best_f32) {
    uint8_t a8_act[36]; /* 1 A8_32 block (4B f32 scale + 32B int8 = 36B) */
    int qrc = tier->quant_a8_32(photo_feat, 32U, a8_act);
    need(qrc == AMPK_OK, "ampk quant_a8_32 failed");

    int best_idx = 0;
    float best_q8 = -1e30f;
    float best_f32 = -1e30f;
    for (int w = 0; w < 6; ++w) {
        float proto[32];
        for (int i = 0; i < 32; ++i) {
            proto[i] = ((i % 6) == w) ? 1.0f : 0.05f;
        }
        uint8_t q8_blk[34];
        make_q8_0_proto(proto, q8_blk);
        float sq8 = tier->dot_q8_0(q8_blk, a8_act, 1U);
        float sf32 = tier->dot_f32(proto, photo_feat, 32U);
        if (sq8 > best_q8) {
            best_q8 = sq8;
            best_f32 = sf32;
            best_idx = w;
        }
    }
    *out_best_q8 = best_q8;
    *out_best_f32 = best_f32;
    return best_idx;
}

static uint8_t *read_file_alloc(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    need(f != NULL, "open binary input");
    need(fseek(f, 0, SEEK_END) == 0, "seek end");
    long sz = ftell(f);
    need(sz > 0 && sz <= 16 * 1024 * 1024, "file size bounds");
    need(fseek(f, 0, SEEK_SET) == 0, "seek set");
    uint8_t *buf = (uint8_t *)malloc((size_t)sz);
    need(buf != NULL, "malloc file buffer");
    need(fread(buf, 1, (size_t)sz, f) == (size_t)sz, "read file bytes");
    need(fclose(f) == 0, "close binary input");
    *out_len = (size_t)sz;
    return buf;
}

static bool section_in_bounds(const ampk_section *s, size_t pkg_len) {
    return s != NULL && s->offset <= (uint64_t)pkg_len && s->size <= (uint64_t)pkg_len - s->offset;
}

static void verify_ampk_package_plan(const char *ampk_path) {
    size_t pkg_len = 0;
    uint8_t *pkg = read_file_alloc(ampk_path, &pkg_len);
    need(pkg_len >= AMPK_PREFIX_BYTES, "ampk >= prefix bytes");

    ampk_prefix_info pi;
    ampk_diag diag = {0, 0};
    int rc = ampk_validate_prefix(pkg, (uint64_t)pkg_len, 0, &pi, &diag);
    need(rc == AMPK_OK, "ampk_validate_prefix must accept valid vision package");

    int ti = pi.idx[AMPK_SEC_TENSORS];
    int pli = pi.idx[AMPK_SEC_PLAN];
    int mpi = pi.idx[AMPK_SEC_MEMPLAN];
    need(ti >= 0 && pli >= 0 && mpi >= 0, "ampk has TENSORS, PLAN, MEMPLAN sections");
    need(section_in_bounds(&pi.sec[ti], pkg_len) &&
         section_in_bounds(&pi.sec[pli], pkg_len) &&
         section_in_bounds(&pi.sec[mpi], pkg_len),
         "ampk TENSORS/PLAN/MEMPLAN section bounds within file");

    const uint8_t *ten = pkg + pi.sec[ti].offset;
    uint64_t ten_len = pi.sec[ti].size;
    const uint8_t *pl = pkg + pi.sec[pli].offset;
    uint64_t pl_len = pi.sec[pli].size;
    const uint8_t *mp = pkg + pi.sec[mpi].offset;
    uint64_t mp_len = pi.sec[mpi].size;

    rc = ampk_validate_tensors(ten, ten_len, &pi, &diag);
    need(rc == AMPK_OK, "ampk_validate_tensors must accept valid Q8_0 tensor table");
    rc = ampk_validate_plan(pl, pl_len, mp, mp_len, ten, ten_len, &pi, &diag);
    need(rc == AMPK_OK, "ampk_validate_plan must accept valid IMAGE_ENCODE PLAN+MEMPLAN");

    /* Tamper guard: flip reserved byte in PLAN header -> MUST fail closed with AMPK_ERR_FORMAT! */
    need(AMPK_P_RESERVED < pl_len && pl_len <= (uint64_t)pkg_len, "PLAN header bounds");
    uint8_t *bad_pl = (uint8_t *)malloc((size_t)pl_len);
    need(bad_pl != NULL, "alloc tampered PLAN");
    memcpy(bad_pl, pl, (size_t)pl_len);
    bad_pl[AMPK_P_RESERVED] ^= 0x01U;
    rc = ampk_validate_plan(bad_pl, pl_len, mp, mp_len, ten, ten_len, &pi, &diag);
    need(rc == AMPK_ERR_FORMAT && diag.check == AMPK_CHK_PLAN_HEADER,
         "tampered PLAN must fail closed at AMPK_CHK_PLAN_HEADER");

    free(bad_pl);
    free(pkg);
}

int main(int argc, char **argv) {
    need(argc == 3, "usage: studio_ml_host STUDIO_APP_AMBC STUDIO_TAGGER_AMPK");

    /* 0. Validate real AMPK v1 PLAN + MEMPLAN + TENSORS before executing any ML kernel! */
    verify_ampk_package_plan(argv[2]);

    /* 1. Select best bit-exact ext/ml_mobile CPU tier (DotProd/NEON on ARM64, Scalar on x86-64). */
    const ampk_tier *tier = ampk_select_tier(ampk_cpu_detect());
    need(tier != NULL && tier->quant_a8_32 != NULL &&
         tier->dot_q8_0 != NULL && tier->dot_f32 != NULL, "select ml_mobile tier");

    /* 2. Boot AlienPic Studio UI inside AMUIKitMockRuntime with AM_CAP_NATIVE enabled. */
    uint8_t bc[16384];
    size_t bc_len = read_all(argv[1], bc, sizeof(bc));
    AmMockUIKit m;
    am_mock_uikit_init(&m);
    AMUIKitOps ops = am_mock_uikit_ops();
    AmIosHost *h = am_ios_host_create_with_config_profile(
        AM_PROFILE_UI_V1, AM_CAP_NATIVE, &ops, &m, &AM_SLAB_WIDGET);
    need(h != NULL, "create studio host");
    need(am_ios_host_load_bytecode(h, bc, bc_len) == AM_OK, "load studio_app.ambc");
    need(am_ios_host_send_viewport(h, 390 * 16, 844 * 16, 0, 0, 16) == AM_OK, "mount studio viewport");

    const AmMockView *root = am_mock_uikit_find(&m, m.root_id);
    need(root != NULL && root->child_count == 2U, "studio tree mounted");
    uint32_t label_id = root->children[0];
    uint32_t btn_id = root->children[1];
    const AmMockView *lbl0 = am_mock_uikit_find(&m, label_id);
    need(lbl0 != NULL && lbl0->text_len == 29U &&
         memcmp(lbl0->text, "AlienPic Studio Tag: Untagged", 29) == 0, "initial Untagged label");

    /* 3. User taps "Auto-Tag Photo (ml_mobile)" -> app emits AM_EFF_NATIVE (kind=6). */
    const AmMockView *btn = am_mock_uikit_find(&m, btn_id);
    need(btn != NULL, "button node");
    need(am_ios_host_send_tap(h, btn_id, btn->tap_handler_id, btn->tap_view_epoch, 100U) == AM_OK, "tap auto-tag");

    const uint8_t *ef_buf = NULL;
    uint32_t ef_len = 0U;
    need(am_ios_host_read_effects(h, &ef_buf, &ef_len) == AM_OK && ef_len >= AM_AMEF_HDR_SIZE + 8U, "read AMEF");
    uint32_t code_epoch = 0U, ef_count = 0U;
    need(am_amef_parse_header(ef_buf, ef_len, &code_epoch, &ef_count) == AM_OK && ef_count == 1U, "1 native effect");
    /* Parse canonical 8-byte AMEF record header (id:u32, kind:u8, reserved:u8, payload_len:u16)
     * and verify the AM_EFF_NATIVE service prefix == "touch.bridge.ml.v1\n". */
    const uint8_t *rec = ef_buf + AM_AMEF_HDR_SIZE;
    uint32_t eff_id = (uint32_t)rec[0] | ((uint32_t)rec[1] << 8U) |
                      ((uint32_t)rec[2] << 16U) | ((uint32_t)rec[3] << 24U);
    uint8_t eff_kind = rec[4];
    uint16_t pay_len = (uint16_t)((uint16_t)rec[6] | ((uint16_t)rec[7] << 8U));
    need(eff_kind == AM_EFF_NATIVE, "effect kind == AM_EFF_NATIVE");
    need(pay_len <= ef_len - (AM_AMEF_HDR_SIZE + 8U), "AMEF record payload in bounds");
    const uint8_t *pay = rec + 8U;
    const char *want_svc = "touch.bridge.ml.v1\n";
    size_t want_svc_len = strlen(want_svc);
    need(pay_len >= want_svc_len && memcmp(pay, want_svc, want_svc_len) == 0,
         "AM_EFF_NATIVE routes to touch.bridge.ml.v1");
    need(am_ios_host_ack_effects(h) == AM_OK, "ack AMEF");

    /* 4. Dispatch touch.bridge.ml.v1 through REAL ext/ml_mobile Q8_0/A8_32 kernels! */
    float mars_photo[32];
    for (int i = 0; i < 32; ++i) mars_photo[i] = ((i % 6) == 1) ? 0.95f : 0.05f;
    float best_q8 = 0.0f, best_f32 = 0.0f;
    int top_world = classify_photo_ml_mobile(tier, mars_photo, &best_q8, &best_f32);
    need(top_world == 1, "Mars photo classified as world 1 (Mars)");
    need(fabsf(best_q8 - best_f32) < 0.15f, "Q8_0/A8_32 matches f32 reference within quantization error");

    /* Also verify Europa classification for non-trivial discrimination. */
    float europa_photo[32];
    for (int i = 0; i < 32; ++i) europa_photo[i] = ((i % 6) == 0) ? 0.92f : 0.04f;
    float eq8 = 0.0f, ef32 = 0.0f;
    need(classify_photo_ml_mobile(tier, europa_photo, &eq8, &ef32) == 0, "Europa photo classified as world 0");

    /* 4b. Dispatch touch.bridge.audio.v1 through REAL audio_rt freestanding C11 DSP kernel! */
    {
        need(adsp_studio_shutter_abi_version() == ADSP_ABI_VERSION_V1, "audio_rt ABI v1");
        uint32_t sbytes = adsp_studio_shutter_slab_bytes();
        uint32_t salign = adsp_studio_shutter_slab_align();
        need(sbytes > 0U && sbytes <= 65536U && salign >= 8U && (salign & (salign - 1U)) == 0U,
             "audio_rt slab bounds valid");
        uint8_t *raw_slab = (uint8_t *)calloc(1, (size_t)sbytes + (size_t)salign);
        need(raw_slab != NULL, "alloc audio_rt slab");
        uintptr_t mask = (uintptr_t)(salign - 1U);
        void *slab = (void *)(((uintptr_t)raw_slab + mask) & ~mask);
        need(adsp_studio_shutter_init(slab, 48000U) == ADSP_OK, "audio_rt init 48kHz");
        need(adsp_studio_shutter_prefault(slab) == ADSP_OK, "audio_rt prefault");
        need(adsp_studio_shutter_param_set(slab, 0U, 0.75) == ADSP_OK, "audio_rt gain_a=0.75");
        need(adsp_studio_shutter_param_set(slab, 1U, 0.25) == ADSP_OK, "audio_rt gain_b=0.25");
        float in_l0[128], in_r0[128], in_l1[128], in_r1[128], out_l[128], out_r[128];
        for (uint32_t i = 0; i < 128U; ++i) {
            in_l0[i] = 0.8f; in_r0[i] = 0.4f;
            in_l1[i] = 0.4f; in_r1[i] = 0.8f;
        }
        const float *ins[4] = { in_l0, in_r0, in_l1, in_r1 };
        float *outs[2] = { out_l, out_r };
        need(adsp_studio_shutter_process(slab, ins, outs, 128U) == ADSP_OK, "audio_rt 128-frame process");
        /* Expected: L = 0.75*0.8 + 0.25*0.4 = 0.70, R = 0.75*0.4 + 0.25*0.8 = 0.50 */
        need(fabsf(out_l[0] - 0.70f) < 1e-5f && fabsf(out_l[127] - 0.70f) < 1e-5f, "audio_rt L exact");
        need(fabsf(out_r[0] - 0.50f) < 1e-5f && fabsf(out_r[127] - 0.50f) < 1e-5f, "audio_rt R exact");
        free(raw_slab);
    }

    /* 4c. Wave 2 audio_rt adsp_w6_comp_lim: stereo 32-frame lookahead compressor + brickwall limiter. */
    {
        need(adsp_w6_comp_lim_abi_version() == ADSP_ABI_VERSION_V1, "w6_comp_lim ABI v1");
        uint32_t lb = adsp_w6_comp_lim_slab_bytes();
        uint32_t la = adsp_w6_comp_lim_slab_align();
        need(lb > 0U && lb <= 262144U && la >= 8U && (la & (la - 1U)) == 0U, "w6_comp_lim slab bounds");
        uint8_t *raw_l = (uint8_t *)calloc(1, (size_t)lb + (size_t)la);
        need(raw_l != NULL, "alloc w6_comp_lim slab");
        uintptr_t lmask = (uintptr_t)(la - 1U);
        void *lslab = (void *)(((uintptr_t)raw_l + lmask) & ~lmask);
        need(adsp_w6_comp_lim_init(lslab, 48000U) == ADSP_OK, "w6_comp_lim init 48kHz");
        need(adsp_w6_comp_lim_prefault(lslab) == ADSP_OK, "w6_comp_lim prefault");
        float hot_l[128], hot_r[128], lim_l[128], lim_r[128];
        for (uint32_t i = 0; i < 128U; ++i) {
            hot_l[i] = 2.0f; /* +6 dBFS peak burst */
            hot_r[i] = -2.0f;
        }
        const float *lins[2] = { hot_l, hot_r };
        float *louts[2] = { lim_l, lim_r };
        need(adsp_w6_comp_lim_process(lslab, lins, louts, 128U) == ADSP_OK, "w6_comp_lim block 1");
        need(adsp_w6_comp_lim_process(lslab, lins, louts, 128U) == ADSP_OK, "w6_comp_lim block 2");
        float max_abs = 0.0f;
        for (uint32_t i = 0; i < 128U; ++i) {
            need(isfinite(lim_l[i]) && isfinite(lim_r[i]), "w6_comp_lim finite output");
            float a = fabsf(lim_l[i]);
            float b = fabsf(lim_r[i]);
            if (a > max_abs) max_abs = a;
            if (b > max_abs) max_abs = b;
        }
        need(max_abs > 0.05f && max_abs <= 1.01f, "w6_comp_lim brickwall clamped +6 dB peak <= 1.01");
        free(raw_l);
    }

    /* 4d. Track 5 ext/ml_mobile/ampk.h streaming XXH64 hash & tamper-rejection verification. */
    if (argc >= 3) {
        FILE *af = fopen(argv[2], "rb");
        need(af != NULL, "open studio_tagger.ampk for Track 5 ampk_verify_hash");
        need(fseek(af, 0, SEEK_END) == 0, "fseek ampk");
        long alen = ftell(af);
        need(alen > 64 && alen < (4L << 20), "ampk length bounds");
        rewind(af);
        uint8_t *abuf = (uint8_t *)malloc((size_t)alen);
        need(abuf != NULL && fread(abuf, 1, (size_t)alen, af) == (size_t)alen, "read ampk");
        fclose(af);
        StudioMemReader mr = { abuf, (size_t)alen };
        ampk_reader rd = { studio_read_at, NULL, studio_size, &mr };
        ampk_err aerr = { 0, NULL };
        need(ampk_verify_hash(&rd, &aerr) == AMPK_OK, "Track 5 ampk_verify_hash passes on intact package");
        abuf[(size_t)alen - 1U] ^= 0x01U; /* flip 1 bit at tail */
        need(ampk_verify_hash(&rd, &aerr) != AMPK_OK, "Track 5 ampk_verify_hash rejects 1-bit tamper");
        free(abuf);
    }

    /* 5. Deliver classification result back into AlienTouch State via AM_EV_EFFECT_RESULT! */
    const char *tag = WORLD_NAMES[top_world];
    need(am_ios_host_send_effect_result(h, eff_id, AM_OK, code_epoch,
                                        (const uint8_t *)tag, (uint16_t)strlen(tag), 102U) == AM_OK,
         "deliver AM_EV_EFFECT_RESULT");
    const AmMockView *lbl1 = am_mock_uikit_find(&m, label_id);
    need(lbl1 != NULL && lbl1->text_len == 25U &&
         memcmp(lbl1->text, "AlienPic Studio Tag: Mars", 25) == 0,
         "AlienTouch UI updated atomically to Mars");

    am_ios_host_destroy(h);
    printf("[PASS] AlienPic Studio v5 E2E (ml_mobile tier=%s + Track5 ampk_verify_hash + audio_rt shutter + W2 adsp_w6_comp_lim): tap -> AM_EFF_NATIVE -> A8_32/Q8_0 dot (%.3f vs f32 %.3f) -> UI updated to 'Mars'\n",
           tier->name, best_q8, best_f32);
    return 0;
}
