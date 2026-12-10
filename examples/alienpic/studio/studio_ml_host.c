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
#include "ampk_metal.h"
#include "adsp_abi.h"
#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

ADSP_DECLARE_KERNEL(adsp_studio_shutter);
ADSP_DECLARE_KERNEL(adsp_w6_comp_lim);
ADSP_DECLARE_KERNEL(adsp_w1_biquad8);
ADSP_DECLARE_KERNEL(adsp_studio_delay_fb);
ADSP_DECLARE_KERNEL(adsp_agc2_48k);

/* Track 6 + Wave 2 Track 2/3 handle-table FFI entrypoints (exact signatures from ext/ml_mobile/ampk_ffi.c). */
extern int32_t ampk_ffi_open(const char *path, uint32_t weights_mode, uint32_t max_ctx,
                             uint32_t threads, uint64_t memory_ceiling, uint32_t disable_avail);
extern int32_t ampk_ffi_close(int32_t handle);
extern int32_t ampk_ffi_last_err(void);
extern int32_t ampk_ffi_vocab(int32_t handle);
extern int32_t ampk_ffi_append(int32_t handle, int32_t token);
extern int32_t ampk_ffi_token_len(int32_t handle, int32_t token);
extern int32_t ampk_ffi_token_byte(int32_t handle, int32_t token, int32_t idx);
extern int32_t ampk_ffi_tokenize_utf8(int32_t handle, const char *text, int32_t len, uint32_t flags);
extern int32_t ampk_ffi_tok_out(int32_t handle, int32_t idx);
extern int64_t ampk_ffi_logit_bits(int32_t handle, int32_t idx);
extern int32_t ampk_ffi_reset(int32_t handle, int32_t keep_pos);
extern int32_t ampk_ffi_decode_bits(int32_t handle, uint32_t temp_b, int32_t top_k,
                                    uint32_t top_p_b, uint32_t min_p_b, uint32_t rp_b,
                                    uint32_t seed_lo, uint32_t seed_hi);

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
    need(argc == 6,
         "usage: studio_ml_host STUDIO_APP_AMBC STUDIO_TAGGER_AMPK STUDIO_CAPTIONER_AMPK STUDIO_QWEN3_AMPK STUDIO_SMOLLM2_AMPK");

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

        /* 4e. Wave 2 Track 2+3 ext/ml_mobile/ampk_ffi.c: real byte-level BPE ampk_ffi_tokenize_utf8
         * (Region-1 special tokens + llama-bpe merges), live Llama 3.2 decode, ABA generation isolation,
         * and multi-arch Qwen3 (Q/K HEAD_RMSNORM + NeoX RoPE + qwen2 BPE) live decode. */
        need(ampk_ffi_close(0) == -AMPK_ERR_ARG && ampk_ffi_last_err() == AMPK_ERR_ARG,
             "Track 6 FFI rejects invalid handle 0");
        need(ampk_ffi_close(-1) == -AMPK_ERR_ARG, "Track 6 FFI rejects negative handle");
        int32_t h1 = ampk_ffi_open(argv[3], 0u, 64u, 1u, 64ULL << 20, 0u);
        need(h1 > 0 && ampk_ffi_last_err() == 0, "Track 6 FFI opens studio_captioner.ampk into handle table");
        const char *l_prompt = "<|begin_of_text|>Mars Mars<|eot_id|>";
        int32_t l_ntok = ampk_ffi_tokenize_utf8(h1, l_prompt, (int32_t)strlen(l_prompt), AMPK_TOK_PARSE_SPECIAL);
        need(l_ntok == 4 && ampk_ffi_last_err() == 0, "Llama 3.2 BPE tokenized prompt into exact 4 merged/special tokens");
        int32_t l_toks[4] = {
            ampk_ffi_tok_out(h1, 0), ampk_ffi_tok_out(h1, 1),
            ampk_ffi_tok_out(h1, 2), ampk_ffi_tok_out(h1, 3)
        };
        need(l_toks[0] == 265 && l_toks[1] == 258 && l_toks[2] == 264 && l_toks[3] == 266,
             "Llama 3.2 BPE produced exact [BOS=265, 'Mars'=258, ' Mars'=264, EOS=266]");
        /* Verify byte-exact detokenization of merged token 258 ("Mars"). */
        need(ampk_ffi_token_len(h1, 258) == 4 &&
             ampk_ffi_token_byte(h1, 258, 0) == 'M' && ampk_ffi_token_byte(h1, 258, 1) == 'a' &&
             ampk_ffi_token_byte(h1, 258, 2) == 'r' && ampk_ffi_token_byte(h1, 258, 3) == 's',
             "Llama 3.2 detokenize token 258 == 'Mars'");
        for (int32_t ti = 0; ti < 3; ++ti) {
            need(ampk_ffi_append(h1, l_toks[ti]) == 0, "Llama 3.2 append BPE prompt token");
        }
        need(ampk_ffi_vocab(h1) == 267 && ampk_ffi_last_err() == 0, "Llama 3.2 captioner vocab == 267 after prefill");
        int32_t tok = ampk_ffi_decode_bits(h1, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 42u, 0u);
        int64_t l_logit1 = ampk_ffi_logit_bits(h1, tok);
        need(tok >= 0 && tok < 267 && ampk_ffi_last_err() == 0, "Llama 3.2 step-1 greedy decode valid");
        int32_t l_tok2 = ampk_ffi_decode_bits(h1, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 42u, 0u);
        int64_t l_logit2 = ampk_ffi_logit_bits(h1, l_tok2);
        need(l_tok2 >= 0 && l_tok2 < 267 && ampk_ffi_last_err() == 0, "Llama 3.2 step-2 KV-cached greedy decode valid");
        need(ampk_ffi_vocab(999) == 0 && ampk_ffi_last_err() == AMPK_ERR_ARG,
             "Track 6 FFI vocab rejects unallocated handle and sets last_err");
        need(ampk_ffi_close(h1) == 0 && ampk_ffi_last_err() == 0, "Track 6 FFI close h1");
        int32_t h2 = ampk_ffi_open(argv[3], 0u, 64u, 1u, 64ULL << 20, 0u);
        need(h2 > 0 && h2 != h1 && (h2 & 0x7F) == (h1 & 0x7F),
             "Track 6 FFI reuses slot with incremented generation handle h2");
        need(ampk_ffi_close(h1) == -AMPK_ERR_ARG && ampk_ffi_last_err() == AMPK_ERR_ARG,
             "Track 6 FFI rejects stale ABA handle h1 while h2 is live");
        need(ampk_ffi_append(h2, 265) == 0 && ampk_ffi_append(h2, 258) == 0 && ampk_ffi_append(h2, 264) == 0,
             "Track 6 FFI append identical prompt on h2");
        int32_t tok2 = ampk_ffi_decode_bits(h2, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 42u, 0u);
        need(tok2 == tok, "Track 6 FFI greedy decode deterministic across handle generations");
        need(ampk_ffi_close(h2) == 0, "Track 6 FFI close h2");

        int32_t qtok1_save = -1, qtok2_save = -1, st1_save = -1, st2_save = -1;
        int64_t ql1_save = 0, ql2_save = 0, sl1_save = 0, sl2_save = 0;
        int32_t q_toks[3] = {0, 0, 0}, s_toks[4] = {0, 0, 0, 0}, s_f1_toks[5] = {0, 0, 0, 0, 0};

        /* Multi-arch Qwen3 (Wave 2 Track 3): Q/K HEAD_RMSNORM + NeoX RoPE + qwen2 BPE + USER_DEFINED specials. */
        {
            verify_ampk_package_plan(argv[4]);
            int32_t hq = ampk_ffi_open(argv[4], 0u, 64u, 1u, 64ULL << 20, 0u);
            need(hq > 0 && ampk_ffi_last_err() == 0, "Wave 2 Track 3 FFI opens studio_qwen3.ampk");
            const char *q_prompt = "<|im_start|>Europa<|im_end|>";
            int32_t q_ntok = ampk_ffi_tokenize_utf8(hq, q_prompt, (int32_t)strlen(q_prompt), AMPK_TOK_PARSE_SPECIAL);
            need(q_ntok == 3 && ampk_ffi_last_err() == 0, "Qwen3 BPE tokenized prompt into exact 3 tokens");
            for (int32_t qi = 0; qi < 3; ++qi) q_toks[qi] = ampk_ffi_tok_out(hq, qi);
            need(q_toks[0] == 265 && q_toks[1] == 263 && q_toks[2] == 266,
                 "Qwen3 BPE produced exact [<|im_start|>=265, 'Europa'=263, <|im_end|>=266]");
            need(ampk_ffi_append(hq, 265) == 0 && ampk_ffi_append(hq, 263) == 0, "Qwen3 append tokenized prompt");
            need(ampk_ffi_vocab(hq) == 267 && ampk_ffi_last_err() == 0, "Qwen3 captioner vocab == 267 after prefill");
            int32_t qtok1 = ampk_ffi_decode_bits(hq, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 7u, 0u);
            int64_t ql1 = ampk_ffi_logit_bits(hq, qtok1);
            need(qtok1 >= 0 && qtok1 < 267 && ampk_ffi_last_err() == 0, "Qwen3 pos=2 decode produced valid token in [0, 267)");
            /* Second decode step at nonzero pos=3 exercises NeoX RoPE rotation + Q/K HEAD_RMSNORM KV cache. */
            int32_t qtok2 = ampk_ffi_decode_bits(hq, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 7u, 0u);
            int64_t ql2 = ampk_ffi_logit_bits(hq, qtok2);
            need(qtok2 >= 0 && qtok2 < 267 && ampk_ffi_last_err() == 0, "Qwen3 pos=3 KV-cached decode produced valid token in [0, 267)");
            qtok1_save = qtok1; qtok2_save = qtok2; ql1_save = ql1; ql2_save = ql2;
            need(ampk_ffi_close(hq) == 0, "Qwen3 close handle");
            /* Verify bit-exact determinism across a fresh Qwen3 handle generation. */
            int32_t hq2 = ampk_ffi_open(argv[4], 0u, 64u, 1u, 64ULL << 20, 0u);
            need(hq2 > 0 && ampk_ffi_append(hq2, 265) == 0 && ampk_ffi_append(hq2, 263) == 0, "Qwen3 hq2 prefill");
            need(ampk_ffi_decode_bits(hq2, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 7u, 0u) == qtok1 &&
                 ampk_ffi_decode_bits(hq2, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 7u, 0u) == qtok2,
                 "Qwen3 2-step greedy decode deterministic across handle generations");
            need(ampk_ffi_close(hq2) == 0, "Qwen3 close hq2");
        }

        /* Family-3 SmolLM2 sparse single-byte BPE (c959d478f): both omitted rare bytes 0x04 and
         * 0xF1 (inside valid 4-byte UTF-8 U+40000 = F1 80 80 80) are dropped BEFORE BPE merge,
         * and KV-cached 2-step decode advances state + reproduces exact tokens & logits on reset(2)+append(259). */
        {
            verify_ampk_package_plan(argv[5]);
            int32_t hs = ampk_ffi_open(argv[5], 0u, 64u, 1u, 64ULL << 20, 0u);
            need(hs > 0 && ampk_ffi_last_err() == 0, "SmolLM2 FFI opens studio_smollm2.ampk");
            const char s_prompt[] = "<|im_start|>!\x04!Mars<|im_end|>";
            int32_t s_ntok = ampk_ffi_tokenize_utf8(hs, s_prompt, (int32_t)(sizeof(s_prompt) - 1U),
                                                    AMPK_TOK_PARSE_SPECIAL);
            need(s_ntok == 4 && ampk_ffi_last_err() == 0, "SmolLM2 sparse-byte 0x04 BPE produced exact 4 tokens");
            for (int32_t si = 0; si < 4; ++si) s_toks[si] = ampk_ffi_tok_out(hs, si);
            need(s_toks[0] == 260 && s_toks[1] == 256 && s_toks[2] == 259 && s_toks[3] == 261,
                 "SmolLM2 dropped absent 0x04 before BPE: [<|im_start|>=260, '!!'=256, 'Mars'=259, <|im_end|>=261]");
            /* Second sparse-byte case: U+40000 (UTF-8 0xF1 0x80 0x80 0x80) drops absent 0xF1 while keeping 0x80x3. */
            const char s_f1[] = "<|im_start|>\xF1\x80\x80\x80<|im_end|>";
            int32_t f1_ntok = ampk_ffi_tokenize_utf8(hs, s_f1, (int32_t)(sizeof(s_f1) - 1U),
                                                     AMPK_TOK_PARSE_SPECIAL);
            need(f1_ntok == 5 && ampk_ffi_last_err() == 0, "SmolLM2 sparse-byte 0xF1 dropped leading byte (5 tokens)");
            for (int32_t fi = 0; fi < 5; ++fi) s_f1_toks[fi] = ampk_ffi_tok_out(hs, fi);
            need(s_f1_toks[0] == 260 && s_f1_toks[1] == 0x80 &&
                 s_f1_toks[2] == 0x80 && s_f1_toks[3] == 0x80 &&
                 s_f1_toks[4] == 261,
                 "SmolLM2 dropped absent 0xF1 while retaining 0x80 bytes");
            need(ampk_ffi_token_len(hs, 256) == 2 &&
                 ampk_ffi_token_byte(hs, 256, 0) == '!' && ampk_ffi_token_byte(hs, 256, 1) == '!',
                 "SmolLM2 detokenize token 256 == '!!'");
            need(ampk_ffi_append(hs, 260) == 0 && ampk_ffi_append(hs, 256) == 0 && ampk_ffi_append(hs, 259) == 0,
                 "SmolLM2 append sparse-BPE prompt");
            need(ampk_ffi_vocab(hs) == 262 && ampk_ffi_last_err() == 0, "SmolLM2 vocab == 262");
            int32_t st1 = ampk_ffi_decode_bits(hs, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 19u, 0u);
            int64_t l1 = ampk_ffi_logit_bits(hs, st1);
            need(ampk_ffi_last_err() == 0, "SmolLM2 step-1 logit read ok");
            int32_t st2 = ampk_ffi_decode_bits(hs, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 19u, 0u);
            int64_t l2 = ampk_ffi_logit_bits(hs, st2);
            need(ampk_ffi_last_err() == 0, "SmolLM2 step-2 logit read ok");
            need(st1 >= 0 && st1 < 262 && st2 >= 0 && st2 < 262, "SmolLM2 2-step greedy decode valid");
            /* Exact KV-cache position check after 3 appends + 2 decodes: pos == 5 (5 ok, 6 rejected). */
            need(ampk_ffi_reset(hs, 6) == -AMPK_ERR_ARG && ampk_ffi_reset(hs, 5) == 0,
                 "SmolLM2 2-step decode advanced KV pos from 3 -> 5");
            /* Rewind KV cache to keep_pos=2, re-append token 259 (pos=3) and verify bit-exact 2-step replay! */
            need(ampk_ffi_reset(hs, 2) == 0 && ampk_ffi_append(hs, 259) == 0,
                 "SmolLM2 reset(2) + re-append(259)");
            int32_t r1 = ampk_ffi_decode_bits(hs, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 19u, 0u);
            int64_t rl1 = ampk_ffi_logit_bits(hs, r1);
            need(ampk_ffi_last_err() == 0 && r1 == st1 && rl1 == l1,
                 "SmolLM2 replay step-1 exact token and logit bits");
            int32_t r2 = ampk_ffi_decode_bits(hs, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 19u, 0u);
            int64_t rl2 = ampk_ffi_logit_bits(hs, r2);
            need(ampk_ffi_last_err() == 0 && r2 == st2 && rl2 == l2,
                 "SmolLM2 replay step-2 exact token and logit bits");
            need(ampk_ffi_close(hs) == 0, "SmolLM2 close hs");
            int32_t hs2 = ampk_ffi_open(argv[5], 0u, 64u, 1u, 64ULL << 20, 0u);
            need(hs2 > 0 && ampk_ffi_append(hs2, 260) == 0 && ampk_ffi_append(hs2, 256) == 0 &&
                 ampk_ffi_append(hs2, 259) == 0, "SmolLM2 hs2 prefill");
            need(ampk_ffi_decode_bits(hs2, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 19u, 0u) == st1 &&
                 ampk_ffi_decode_bits(hs2, 0u, 1, 0x3F800000u, 0u, 0x3F800000u, 19u, 0u) == st2,
                 "SmolLM2 2-step decode deterministic across handle generations");
            need(ampk_ffi_close(hs2) == 0, "SmolLM2 close hs2");
            st1_save = st1; st2_save = st2; sl1_save = l1; sl2_save = l2;
        }
        /* Optional golden export for Wave 3 Wasm32 SIMD128 browser-loader bit-exact parity. */
        const char *ml_out = getenv("STUDIO_ML_GOLDEN_OUT");
        if (ml_out != NULL && ml_out[0] != '\0') {
            FILE *mf = fopen(ml_out, "wb");
            need(mf != NULL, "open STUDIO_ML_GOLDEN_OUT");
            fprintf(mf,
                    "{\"llama\":{\"toks\":[%d,%d,%d,%d],\"t1\":%d,\"l1\":\"%08x\",\"t2\":%d,\"l2\":\"%08x\"},"
                    "\"qwen3\":{\"toks\":[%d,%d,%d],\"t1\":%d,\"l1\":\"%08x\",\"t2\":%d,\"l2\":\"%08x\"},"
                    "\"smollm2\":{\"toks\":[%d,%d,%d,%d],\"f1_toks\":[%d,%d,%d,%d,%d],\"t1\":%d,\"l1\":\"%08x\",\"t2\":%d,\"l2\":\"%08x\"}}\n",
                    l_toks[0], l_toks[1], l_toks[2], l_toks[3], tok, (uint32_t)l_logit1, l_tok2, (uint32_t)l_logit2,
                    q_toks[0], q_toks[1], q_toks[2], qtok1_save, (uint32_t)ql1_save, qtok2_save, (uint32_t)ql2_save,
                    s_toks[0], s_toks[1], s_toks[2], s_toks[3],
                    s_f1_toks[0], s_f1_toks[1], s_f1_toks[2], s_f1_toks[3], s_f1_toks[4],
                    st1_save, (uint32_t)sl1_save, st2_save, (uint32_t)sl2_save);
            need(fclose(mf) == 0, "close STUDIO_ML_GOLDEN_OUT");
        }
    }

    /* 4f. audio_rt adsp_w1_biquad8: 8-section stereo TDF-II biquad + unstable-pole reject + 64-frame dual-instance bank crossfade. */
    {
        need(adsp_w1_biquad8_abi_version() == ADSP_ABI_VERSION_V1, "w1_biquad8 ABI v1");
        uint32_t bb = adsp_w1_biquad8_slab_bytes();
        uint32_t ba = adsp_w1_biquad8_slab_align();
        need(bb > 0U && bb <= 524288U && ba >= 8U && (ba & (ba - 1U)) == 0U, "w1_biquad8 slab bounds");
        uint8_t *raw_b = (uint8_t *)calloc(1, (size_t)bb + (size_t)ba);
        need(raw_b != NULL, "alloc w1_biquad8 slab");
        uintptr_t bmask = (uintptr_t)(ba - 1U);
        void *bslab = (void *)(((uintptr_t)raw_b + bmask) & ~bmask);
        need(adsp_w1_biquad8_init(bslab, 48000U) == ADSP_OK, "w1_biquad8 init 48kHz");
        need(adsp_w1_biquad8_prefault(bslab) == ADSP_OK, "w1_biquad8 prefault");
        float bin_l[128], bin_r[128], bout_pre_l[128], bout_pre_r[128];
        float bout_xf_l[128], bout_xf_r[128], bout_post_l[128], bout_post_r[128];
        for (uint32_t i = 0; i < 128U; ++i) {
            bin_l[i] = 0.5f;
            bin_r[i] = -0.5f;
        }
        const float *bins[2] = { bin_l, bin_r };
        float *bouts_pre[2] = { bout_pre_l, bout_pre_r };
        /* Warm up 4 blocks (512 frames) so the 8-section unity-DC lowpass settles at ~0.50. */
        for (int w = 0; w < 4; ++w) {
            need(adsp_w1_biquad8_process(bslab, bins, bouts_pre, 128U) == ADSP_OK, "w1_biquad8 warmup");
        }
        need(fabsf(bout_pre_l[127] - 0.50f) < 0.02f, "w1_biquad8 default bank steady-state == 0.50");
        /* Reject unstable poles (|a2| >= 1.0) fail-closed with ADSP_ERR_UNSTABLE (-5), leaving bank intact. */
        double bad_bank[40];
        for (uint32_t i = 0; i < 40U; ++i) bad_bank[i] = 0.0;
        bad_bank[0] = 1.0; bad_bank[4] = 1.5;
        need(adsp_w1_biquad8_bank_set(bslab, 0U, bad_bank, 40U) == ADSP_ERR_UNSTABLE,
             "w1_biquad8 rejects unstable biquad poles");
        need(adsp_w1_biquad8_process(bslab, bins, bouts_pre, 128U) == ADSP_OK, "w1_biquad8 post-reject block");
        need(fabsf(bout_pre_l[127] - 0.50f) < 0.02f, "w1_biquad8 rejected bank left steady-state unchanged");
        /* Trigger live 64-frame dual-instance bank crossfade at cur_pos + 8 to 0.5x DC gain section 0 ({0.125,0.25,0.125,0,0}). */
        uint32_t cur_pos = 0U;
        need(adsp_w1_biquad8_position(bslab, &cur_pos) == ADSP_OK, "w1_biquad8 query position");
        uint32_t xfade_when = cur_pos + 8U;
        struct adsp_event bq_ev[6];
        bq_ev[0].kind = ADSP_EV_BANK; bq_ev[0].flags = ADSP_EV_FLAG_GROUP_HEAD;
        bq_ev[0].target = 0U; bq_ev[0].when = xfade_when; bq_ev[0].group = 6U; bq_ev[0].value = 0.0;
        const double bqv[5] = { 0.125, 0.25, 0.125, 0.0, 0.0 };
        for (uint32_t i = 0; i < 5U; ++i) {
            bq_ev[1U + i].kind = ADSP_EV_BANK_COEF;
            bq_ev[1U + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
            bq_ev[1U + i].target = i;
            bq_ev[1U + i].when = xfade_when;
            bq_ev[1U + i].group = 0U;
            bq_ev[1U + i].value = bqv[i];
        }
        need(adsp_w1_biquad8_ring_push_n(bslab, bq_ev, 6U) == ADSP_OK, "w1_biquad8 push bank xfade event");
        float *bouts_xf[2] = { bout_xf_l, bout_xf_r };
        float *bouts_post[2] = { bout_post_l, bout_post_r };
        need(adsp_w1_biquad8_process(bslab, bins, bouts_xf, 128U) == ADSP_OK, "w1_biquad8 xfade block 1");
        need(adsp_w1_biquad8_process(bslab, bins, bouts_post, 128U) == ADSP_OK, "w1_biquad8 xfade block 2");
        need(adsp_w1_biquad8_process(bslab, bins, bouts_post, 128U) == ADSP_OK, "w1_biquad8 xfade block 3");
        for (uint32_t i = 0; i < 128U; ++i) {
            need(isfinite(bout_xf_l[i]) && isfinite(bout_xf_r[i]) &&
                 isfinite(bout_post_l[i]) && isfinite(bout_post_r[i]), "w1_biquad8 finite xfade output");
        }
        /* Pre-crossfade frames 0..7 stay at ~0.50; mid-ramp smoothly transitions; post-crossfade settles at ~0.25! */
        need(fabsf(bout_xf_l[7] - 0.50f) < 0.02f, "w1_biquad8 pre-xfade frame 7 == 0.50");
        need(bout_xf_l[40] < bout_xf_l[7] - 0.02f && bout_xf_l[40] > 0.25f,
             "w1_biquad8 mid-xfade frame 40 smoothly between 0.50 and 0.25");
        for (uint32_t i = 8U; i < 72U; ++i) {
            need(fabsf(bout_xf_l[i] - bout_xf_l[i - 1U]) < 0.05f, "w1_biquad8 click-free per-sample step during xfade");
        }
        need(fabsf(bout_post_l[127] - 0.25f) < 0.02f && fabsf(bout_post_r[127] + 0.25f) < 0.02f,
             "w1_biquad8 post-xfade steady-state converged cleanly to +-0.25");
        free(raw_b);
    }

    /* 4g. audio_rt Wave 2 Slice 4b adsp_studio_delay_fb: certified graph-level delayed feedback cycle
     * (NDelayInt delay=4, fb=0.25, in-loop crossfaded biquad default gain=0.5).
     * Analytical impulse response for x[0]=1, x[n>0]=0:
     *   y[0]=1.0, y[4]=0.50, y[8]=0.375, y[12]=0.28125 (zero-delay loop free, exact decay!). */
    {
        need(adsp_studio_delay_fb_abi_version() == ADSP_ABI_VERSION_V1, "studio_delay_fb ABI v1");
        uint32_t db = adsp_studio_delay_fb_slab_bytes();
        uint32_t da = adsp_studio_delay_fb_slab_align();
        need(db > 0U && db <= 262144U && da >= 8U && (da & (da - 1U)) == 0U, "studio_delay_fb slab bounds");
        uint8_t *raw_d = (uint8_t *)calloc(1, (size_t)db + (size_t)da);
        need(raw_d != NULL, "alloc studio_delay_fb slab");
        uintptr_t dmask = (uintptr_t)(da - 1U);
        void *dslab = (void *)(((uintptr_t)raw_d + dmask) & ~dmask);
        need(adsp_studio_delay_fb_init(dslab, 48000U) == ADSP_OK, "studio_delay_fb init 48kHz");
        need(adsp_studio_delay_fb_prefault(dslab) == ADSP_OK, "studio_delay_fb prefault");
        float din[64], dout[64];
        for (uint32_t i = 0; i < 64U; ++i) {
            din[i] = (i == 0U) ? 1.0f : 0.0f;
            dout[i] = NAN;
        }
        const float *dins[1] = { din };
        float *douts[1] = { dout };
        need(adsp_studio_delay_fb_process(dslab, dins, douts, 64U) == ADSP_OK, "studio_delay_fb impulse block");
        for (uint32_t i = 0; i < 64U; ++i) need(isfinite(dout[i]), "studio_delay_fb finite echo output");
        need(fabsf(dout[0] - 1.0f) < 1e-5f, "studio_delay_fb y[0] == 1.0");
        need(fabsf(dout[4] - 0.5f) < 1e-5f, "studio_delay_fb first feedback echo y[4] == 0.50");
        need(fabsf(dout[8] - 0.375f) < 1e-5f, "studio_delay_fb second feedback echo y[8] == 0.375");
        need(fabsf(dout[12] - 0.28125f) < 1e-5f, "studio_delay_fb third feedback echo y[12] == 0.28125");
        for (uint32_t i = 1U; i < 16U; ++i) {
            if ((i & 3U) != 0U) need(fabsf(dout[i]) < 1e-6f, "studio_delay_fb inter-echo frames == 0");
        }
        /* Dump all 64 raw IEEE-754 f32 hex words for bit-exact C11-vs-Wasm32 parity when requested. */
        const char *hex_out = getenv("STUDIO_DFB_HEX_OUT");
        if (hex_out != NULL && hex_out[0] != '\0') {
            FILE *hf = fopen(hex_out, "wb");
            need(hf != NULL, "open STUDIO_DFB_HEX_OUT");
            for (uint32_t i = 0; i < 64U; ++i) {
                uint32_t bits = 0U;
                memcpy(&bits, &dout[i], sizeof(bits));
                fprintf(hf, "%08x\n", bits);
            }
            need(fclose(hf) == 0, "close STUDIO_DFB_HEX_OUT");
        }
        /* Re-init slab cleanly to verify the exact L=8 binary32 in-loop crossfade contract (dpos+4..dpos+11,
         * w = (_pr + 1) / 8, gain 0.50 -> 0.25): four disjoint mod-4 probe impulses at frames 2, 4, 5, 7 echo at
         * frames 6 (w=3/8 -> 0.40625), 8 (w=5/8 -> 0.34375), 9 (w=6/8 -> 0.3125), and 11 (w=8/8 handoff -> 0.25). */
        need(adsp_studio_delay_fb_init(dslab, 48000U) == ADSP_OK, "studio_delay_fb re-init for xfade");
        uint32_t dpos = 0U;
        need(adsp_studio_delay_fb_position(dslab, &dpos) == ADSP_OK, "studio_delay_fb query pos");
        struct adsp_event df_ev[6];
        df_ev[0].kind = ADSP_EV_BANK; df_ev[0].flags = ADSP_EV_FLAG_GROUP_HEAD;
        df_ev[0].target = 0U; df_ev[0].when = dpos + 4U; df_ev[0].group = 6U; df_ev[0].value = 0.0;
        const double dfv[5] = { 0.25, 0.0, 0.0, 0.0, 0.0 };
        for (uint32_t i = 0; i < 5U; ++i) {
            df_ev[1U + i].kind = ADSP_EV_BANK_COEF; df_ev[1U + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
            df_ev[1U + i].target = i; df_ev[1U + i].when = dpos + 4U; df_ev[1U + i].group = 0U; df_ev[1U + i].value = dfv[i];
        }
        need(adsp_studio_delay_fb_ring_push_n(dslab, df_ev, 6U) == ADSP_OK, "studio_delay_fb push in-loop xfade");
        for (uint32_t i = 0; i < 64U; ++i) {
            din[i] = (i == 2U || i == 4U || i == 5U || i == 7U) ? 1.0f : 0.0f;
            dout[i] = NAN;
        }
        need(adsp_studio_delay_fb_process(dslab, dins, douts, 64U) == ADSP_OK, "studio_delay_fb xfade block");
        for (uint32_t i = 0; i < 64U; ++i) need(isfinite(dout[i]), "studio_delay_fb finite xfade output");
        need(fabsf(dout[6] - 0.40625f) < 1e-5f, "studio_delay_fb L=8 fade frame 6 (w=3/8) == 0.40625");
        need(fabsf(dout[8] - 0.34375f) < 1e-5f, "studio_delay_fb L=8 fade frame 8 (w=5/8) == 0.34375");
        need(fabsf(dout[9] - 0.31250f) < 1e-5f, "studio_delay_fb L=8 fade frame 9 (w=6/8) == 0.31250");
        need(fabsf(dout[11] - 0.25000f) < 1e-5f, "studio_delay_fb L=8 exact handoff frame 11 (w=8/8) == 0.25000");
        /* Follow-up block verifies steady-state 0.25 gain persists after retirement. */
        for (uint32_t i = 0; i < 64U; ++i) {
            din[i] = (i == 0U) ? 1.0f : 0.0f;
            dout[i] = NAN;
        }
        need(adsp_studio_delay_fb_process(dslab, dins, douts, 64U) == ADSP_OK, "studio_delay_fb post-handoff block");
        for (uint32_t i = 0; i < 64U; ++i) need(isfinite(dout[i]), "studio_delay_fb finite post-handoff output");
        need(fabsf(dout[0] - 1.0f) < 1e-3f && fabsf(dout[4] - 0.25f) < 1e-3f,
             "studio_delay_fb steady-state post-handoff echo within 1e-3 of 0.25");
        free(raw_d);
    }

    /* 4h. audio_rt Studio v11: live 48 kHz WebRTC AGC2 execution + IEEE-754 hex dump for Wasm32 parity
     * AND ml_mobile Metal qualification table behavioral check. */
    {
        size_t qcnt = 0;
        const ampk_metal_qual_entry *qt = ampk_metal_qual_table(&qcnt);
        need(qt != NULL && qcnt == 0U, "ampk_metal_qual_table returns valid built-in empty qualification table on Linux");

        need(adsp_agc2_48k_abi_version() == ADSP_ABI_VERSION_V1, "agc2_48k ABI v1");
        uint32_t ab = adsp_agc2_48k_slab_bytes();
        uint32_t aa = adsp_agc2_48k_slab_align();
        need(ab > 0U && ab <= 262144U && aa >= 8U && (aa & (aa - 1U)) == 0U, "agc2_48k slab bounds");
        uint8_t *raw_a = (uint8_t *)calloc(1, (size_t)ab + (size_t)aa);
        need(raw_a != NULL, "alloc agc2_48k slab");
        uintptr_t amask = (uintptr_t)(aa - 1U);
        void *aslab = (void *)(((uintptr_t)raw_a + amask) & ~amask);
        need(adsp_agc2_48k_init(aslab, 48000U) == ADSP_OK, "agc2_48k init 48kHz");
        need(adsp_agc2_48k_prefault(aslab) == ADSP_OK, "agc2_48k prefault");
        float ain[480], aprob[480], aout[480];
        for (uint32_t i = 0; i < 480U; ++i) {
            ain[i] = ((i & 3U) == 0U) ? 0.25f : -0.125f;
            aprob[i] = 1.0f;
            aout[i] = NAN;
        }
        const float *ains[2] = { ain, aprob };
        float *aouts[1] = { aout };
        /* AGC2 has 480-frame (10 ms) lookahead latency: block 1 primes state, block 2 outputs normalized audio. */
        need(adsp_agc2_48k_process(aslab, ains, aouts, 480U) == ADSP_OK, "agc2_48k prime block (480 frames)");
        need(adsp_agc2_48k_process(aslab, ains, aouts, 480U) == ADSP_OK, "agc2_48k active block (480 frames)");
        float max_abs = 0.0f;
        for (uint32_t i = 0; i < 480U; ++i) {
            need(isfinite(aout[i]) && fabsf(aout[i]) <= 2.0f, "agc2_48k finite bounded output");
            if (fabsf(aout[i]) > max_abs) max_abs = fabsf(aout[i]);
        }
        need(max_abs > 0.05f, "agc2_48k produces non-silent gain-normalized audio");
        const char *agc2_hex = getenv("STUDIO_AGC2_HEX_OUT");
        if (agc2_hex != NULL && agc2_hex[0] != '\0') {
            FILE *hf = fopen(agc2_hex, "wb");
            need(hf != NULL, "open STUDIO_AGC2_HEX_OUT");
            for (uint32_t i = 0; i < 480U; ++i) {
                uint32_t bits = 0;
                memcpy(&bits, &aout[i], sizeof(bits));
                fprintf(hf, "%08x%s", bits, (i + 1U < 480U) ? " " : "\n");
            }
            need(fclose(hf) == 0, "close STUDIO_AGC2_HEX_OUT");
        }
        free(raw_a);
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
    printf("[PASS] AlienPic Studio v11 E2E (ml_mobile tier=%s + Llama3/Qwen3/SmolLM2 sparse BPE + Metal-qual + audio_rt shutter/comp-lim/biquad8-xfade/delay-fb/agc2-48k): tap -> AM_EFF_NATIVE -> A8_32/Q8_0 dot (%.3f vs f32 %.3f) -> UI updated to 'Mars'\n",
           tier->name, best_q8, best_f32);
    return 0;
}
