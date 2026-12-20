/* Wave 5 speech (Whisper + Silero VAD v5) white-box bridge and AArch64 freestanding test harness
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2, 9.3 and 10.2).
 * Built in two modes:
 *   - `-DAMPK_SPEECH_WB_BRIDGE`: minimal white-box getters, mini_env op executors, and LP64 _Static_assert
 *     pins linked with pure-Alien `tests/ml_mobile/rt_speech_e2e.aln` + `rt_speech_diff.aln`.
 *   - `-DAMPK_SPEECH_A64_FREESTANDING`: zero-libc AArch64 `hx_main` under qemu-aarch64. */
#if defined(AMPK_SPEECH_WB_BRIDGE)
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "mlm_mini_env.h"

/* Compile-time LP64 ABI & enum pins verified against rt_speech_e2e.aln, rt_speech_diff.aln & rt_ffi_common.aln. */
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_FORMAT == 2 && AMPK_ERR_MEMORY == 3 &&
               AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_NONFINITE == 5, "ampk status enum ABI pin");
_Static_assert(AMPK_WEIGHTS_COPY == 0 && AMPK_ENC_NONE == 0u && AMPK_WHISPER_MAX_LANGS == 128u &&
               sizeof(void *) == 8 && sizeof(size_t) == 8 && sizeof(ampk_xxh64_state) <= 128,
               "speech ABI, enc state, max langs, and xxh64_state pin");
_Static_assert(AMPK_OP_RELU == 12 && AMPK_OP_SIGMOID == 13 && AMPK_OP_COPY == 14 && AMPK_OP_CONCAT == 15 &&
               AMPK_OP_REFLECT_PAD == 16 && AMPK_OP_ATTN == 20 && AMPK_OP_STFT_POWER == 23 &&
               AMPK_OP_MEL_LOG == 24 && AMPK_OP_CONV1D == 25 && AMPK_OP_MAGNITUDE == 26 &&
               AMPK_OP_CROSS_KV == 27 && AMPK_OP_LSTM == 29 && AMPK_OPF_BIAS == 4u &&
               AMPK_OPF_CONV_PAD1 == 16u && AMPK_OPF_PAD_ZERO_R == 16u, "speech diff opcodes/flags ABI pin");
_Static_assert(AMPK_M_HEADS == 52u && AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_VOCAB == 64u &&
               AMPK_M_KV_FORMAT == 76u && AMPK_M_T_SRC == 88u && AMPK_M_MEL_BINS == 148u &&
               AMPK_M_FFT_BINS == 152u && AMPK_ROLE_LOGITS_OUT == 4 && AMPK_ROLE_TOKEN_HISTORY == 7 &&
               AMPK_ROLE_ENCODER_KV == 8 && AMPK_ROLE_LOGIT_MASK == 13, "speech META/role ABI pin");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8,
               "ampk_err ABI");
_Static_assert(sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32, "ampk_open_opts ABI");
_Static_assert(sizeof(ampk_sampling) == 48 && offsetof(ampk_sampling, temperature) == 0 &&
               offsetof(ampk_sampling, top_k) == 8 && offsetof(ampk_sampling, top_p) == 16 &&
               offsetof(ampk_sampling, min_p) == 24 && offsetof(ampk_sampling, repetition_penalty) == 32 &&
               offsetof(ampk_sampling, seed) == 40, "ampk_sampling ABI");

#ifdef AMPK_HAVE_INTERPOSE
extern void ampk_interpose_arm(int on);
extern uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

static uint64_t wb_hash_bytes(const void *p, size_t n) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, (const uint8_t *)p, n);
    return ampk_xxh64_final(&st);
}

uint32_t ampk_wb_sp_audio_window(const ampk_model *m) {
    return m ? ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW) : 0u;
}

uint32_t ampk_wb_sp_vocab(const ampk_model *m) {
    return m ? ampk_meta32(&m->pi, AMPK_M_VOCAB) : 0u;
}

int ampk_wb_sp_meta_info(const ampk_model *m, int32_t *out9) {
    if (!m || !out9) return 0;
    out9[0] = (int32_t)m->wm.multilingual;
    out9[1] = (int32_t)m->wm.sot;
    out9[2] = (int32_t)m->wm.eot;
    out9[3] = (int32_t)m->wm.prev;
    out9[4] = (int32_t)m->wm.nots;
    out9[5] = (int32_t)m->wm.transcribe;
    out9[6] = (int32_t)m->wm.first_ts;
    out9[7] = (int32_t)m->wm.langs[0];
    out9[8] = (int32_t)m->wm.vocab;
    return 1;
}

void ampk_wb_sp_state(const ampk_model *m, int32_t *out_pos, int32_t *out_st, int32_t *out_enc) {
    if (out_pos) *out_pos = m ? (int32_t)m->committed_pos : -1;
    if (out_st) *out_st = m ? (int32_t)m->state : -1;
    if (out_enc) *out_enc = m ? (int32_t)m->enc_state : -1;
}

void ampk_wb_sp_hashes(const ampk_model *m, uint64_t *out_kv, uint64_t *out_mk, uint64_t *out_ekv, uint64_t *out_vad) {
    if (out_kv) *out_kv = m ? ampk_test_model_kv_hash(m) : 0u;
    if (out_mk) {
        const uint8_t *mk = m ? m->role_ptr[AMPK_ROLE_LOGIT_MASK] : NULL;
        uint32_t voc = m ? ampk_meta32(&m->pi, AMPK_M_VOCAB) : 0u;
        *out_mk = mk ? wb_hash_bytes(mk, (size_t)((voc + 7u) / 8u)) : 0u;
    }
    if (out_ekv) {
        const uint8_t *ekv = m ? m->role_ptr[AMPK_ROLE_ENCODER_KV] : NULL;
        *out_ekv = (ekv && m->role_size[AMPK_ROLE_ENCODER_KV] > 0u)
                       ? wb_hash_bytes(ekv, (size_t)m->role_size[AMPK_ROLE_ENCODER_KV])
                       : 0u;
    }
    if (out_vad) {
        const uint8_t *vs = m ? m->role_ptr[AMPK_ROLE_VAD_STATE] : NULL;
        *out_vad = (vs && m->role_size[AMPK_ROLE_VAD_STATE] > 0u)
                       ? wb_hash_bytes(vs, (size_t)m->role_size[AMPK_ROLE_VAD_STATE])
                       : 0u;
    }
}

int ampk_wb_sp_grammar_oob_ok(const ampk_model *m) {
    if (!m || m->wm.vocab == 0u) return 0;
    uint32_t hl = 0u;
    int hn = 0;
    int32_t prev_t = (int32_t)m->wm.prev;
    int32_t oob_tok = (int32_t)m->wm.vocab;
    int32_t max_tok = 2147483647;
    if (ampk_whisper_grammar_step(&m->wm, AMPK_WPG_IN_PREV, oob_tok, 1u, &hl, &hn) != UINT32_MAX ||
        ampk_whisper_grammar_step(&m->wm, AMPK_WPG_HDR_DONE, oob_tok, 1u, &hl, &hn) != UINT32_MAX ||
        ampk_whisper_grammar_step(&m->wm, AMPK_WPG_SAMPLED, max_tok, 2u, &hl, &hn) != UINT32_MAX) {
        return 0;
    }
    int32_t oob_seq[2] = {prev_t, oob_tok};
    if (ampk_whisper_grammar_state(&m->wm, oob_seq, 2u, &hl, &hn) != UINT32_MAX ||
        ampk_whisper_grammar_accept(&m->wm, &prev_t, 1u, &oob_tok, 1u) != 0) {
        return 0;
    }
    return 1;
}

int ampk_wb_sp_interpose_enabled(void) {
#ifdef AMPK_HAVE_INTERPOSE
    return 1;
#else
    return 0;
#endif
}

void ampk_wb_sp_interpose_arm(int on) {
#ifdef AMPK_HAVE_INTERPOSE
    ampk_interpose_arm(on);
#else
    (void)on;
#endif
}

uint64_t ampk_wb_sp_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread) {
#ifdef AMPK_HAVE_INTERPOSE
    return ampk_interpose_total(out_alloc, out_map, out_thread);
#else
    if (out_alloc) *out_alloc = 0u;
    if (out_map) *out_map = 0u;
    if (out_thread) *out_thread = 0u;
    return 0u;
#endif
}

int32_t ampk_wb_sp_exec_op(void *vp, uint32_t is_audio, uint32_t op, uint32_t fl, uint32_t n_ops,
                           const uint32_t *vs, const uint32_t *ints, uint32_t f0_bits) {
    mini_env *e = (mini_env *)vp;
    if (op > AMPK_OP_MAX || fl > 0xFFFFu || n_ops > AMPK_OP_SLOTS ||
        !mini_write_op(e, (uint16_t)op, (uint16_t)fl, (uint8_t)n_ops, vs, ints, f0_bits)) {
        return AMPK_ERR_ARG;
    }
    if (is_audio) {
        e->m.audio_first_op = 0u; e->m.audio_op_count = 1u;
        return ampk_exec_audio_encode(&e->m);
    }
    e->m.vad_first_op = 0u; e->m.vad_op_count = 1u;
    return ampk_exec_vad_step(&e->m);
}

int32_t ampk_wb_sp_cross_attn(void *vp, uint32_t v0, uint32_t v1, uint32_t sc_bits, uint32_t nq) {
    mini_env *e = (mini_env *)vp;
    if (!e || v0 >= e->n_view || v1 >= e->n_view) return AMPK_ERR_ARG;
    uint32_t vca[2] = {v0, v1};
    return ampk_exec_cross_attn(&e->m, vca, 0u, ampk_bits_f32(sc_bits), nq);
}

int32_t ampk_wb_sp_set_wm(void *vp, const uint32_t *f14, const uint32_t *langs) {
    mini_env *e = (mini_env *)vp;
    if (!e || !f14 || f14[12] < 1u || f14[12] > 65536u || f14[13] > AMPK_WHISPER_MAX_LANGS ||
        (f14[13] > 0u && !langs)) return 0;
    uint32_t multi = f14[0], eot = f14[1], sot = f14[2], prev = f14[3], nots = f14[4], blank = f14[5];
    uint32_t fts = f14[6], tr = f14[7], tl = f14[8], mit = f14[11], v = f14[12], nl = f14[13];
    if (!(eot < fts && fts < v) || blank >= v || sot < eot || sot >= fts || prev < eot || prev >= fts ||
        nots < eot || nots >= fts || (uint64_t)fts + (uint64_t)mit >= (uint64_t)v) return 0;
    if (multi && (tr < eot || tr >= fts || tl < eot || tl >= fts)) return 0;
    for (uint32_t i = 0u; i < nl; i++) {
        if (langs[i] < eot || langs[i] >= fts) return 0;
    }
    ampk_whisper_meta *wm = &e->m.wm;
    memset(wm, 0, sizeof(*wm));
    wm->valid = 1u; wm->multilingual = multi; wm->eot = eot; wm->sot = sot;
    wm->prev = prev; wm->nots = nots; wm->blank = blank; wm->first_ts = fts;
    wm->transcribe = tr; wm->translate = tl; wm->suppress_blank = f14[9];
    wm->suppress_nst = f14[10]; wm->max_init_ts_ticks = mit; wm->vocab = v;
    wm->lang_count = nl;
    for (uint32_t i = 0u; i < nl; i++) wm->langs[i] = langs[i];
    return 1;
}

int32_t ampk_wb_sp_logit_rules(void *vp, uint32_t hlen) {
    mini_env *e = (mini_env *)vp;
    return e ? ampk_exec_logit_rules(&e->m, hlen) : AMPK_ERR_ARG;
}

int32_t ampk_wb_sp_grammar(void *vp, const int32_t *hist, uint32_t hlen,
                           uint32_t *out_st, int32_t *out_nots, int32_t *out_acc) {
    mini_env *e = (mini_env *)vp;
    if (!e || (hlen > 0u && !hist) || !out_st || !out_nots || !out_acc) return 0;
    uint32_t hdr_len = 0u;
    int has_nots = 0;
    uint32_t st = ampk_whisper_grammar_state(&e->m.wm, hist, hlen, &hdr_len, &has_nots);
    *out_st = st;
    *out_nots = has_nots;
    *out_acc = ampk_whisper_grammar_accept(&e->m.wm, hist, 0u, hist, hlen);
    return (st != UINT32_MAX) ? 1 : 0;
}

#else /* AMPK_SPEECH_A64_FREESTANDING */

#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "harness_io.h"
#include "mlm_a64_slab.h"

static float g_a64_pcm[4096];

static void fill_det_pcm(float *dst, uint32_t n, uint32_t seed) {
    uint32_t s = seed;
    for (uint32_t i = 0u; i < n; i++) {
        s = s * 1664525u + 1013904223u;
        int32_t v = (int32_t)((s >> 16) & 1023u) - 512;
        dst[i] = (float)v * 0.00125f;
    }
}

static uint64_t hash_bytes(const void *p, size_t n) {
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    ampk_xxh64_update(&st, (const uint8_t *)p, n);
    return ampk_xxh64_final(&st);
}

static uint64_t hash_f32s(const float *p, uint32_t n) {
    return hash_bytes(p, (size_t)n * 4u);
}

static uint64_t whisper_mask_hash(const ampk_model *m) {
    const uint8_t *mk = m->role_ptr[AMPK_ROLE_LOGIT_MASK];
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    return mk ? hash_bytes(mk, (size_t)((vocab + 7u) / 8u)) : 0u;
}

static int build_whisper_hdr(const ampk_model *m, int use_prev, int use_nots, int32_t *out) {
    int k = 0;
    if (use_prev) {
        out[k++] = (int32_t)m->wm.prev;
        out[k++] = 1;
        out[k++] = 2;
    }
    out[k++] = (int32_t)m->wm.sot;
    if (m->wm.multilingual) {
        out[k++] = (int32_t)m->wm.langs[0];
        out[k++] = (int32_t)m->wm.transcribe;
    }
    if (use_nots) out[k++] = (int32_t)m->wm.nots;
    return k;
}

int hx_main(int argc, char **argv) {
    if (argc != 4) { hx_puts(2, "usage: speech_a64 <whisper|vad> <pkg> <tier>\n"); return 2; }
    const ampk_tier *tier = ampk_find_tier(argv[3]);
    if (!tier) { hx_puts(2, "[FAIL] unknown tier\n"); return 1; }
    ampk_model *m = a64_open_pkg(argv[2], tier);
    if (!m) { hx_puts(2, "[FAIL] a64 open\n"); return 1; }
    ampk_err e = {0, NULL};
    if (argv[1][0] == 'w') {
        uint32_t aw = ampk_meta32(&m->pi, AMPK_M_AUDIO_WINDOW);
        if (aw > 4096u) { hx_puts(2, "[FAIL] aw > 4096\n"); return 1; }
        fill_det_pcm(g_a64_pcm, aw, 0x13579BDFu);
        if (ampk_audio_encode(m, g_a64_pcm, (int32_t)aw, &e) != AMPK_OK) { hx_puts(2, "[FAIL] enc\n"); return 1; }
        int32_t hdr[8];
        int nh = build_whisper_hdr(m, 0, 0, hdr);
        if (ampk_prefill(m, hdr, nh, &e) != AMPK_OK) { hx_puts(2, "[FAIL] prefill\n"); return 1; }
        int32_t vocab = 0;
        const float *lg = ampk_logits(m, &vocab);
        uint64_t h_lg = hash_f32s(lg, (uint32_t)vocab);
        uint64_t h_kv = ampk_test_model_kv_hash(m);
        uint64_t h_mk = whisper_mask_hash(m);
        ampk_sampling gr = {0.0, 0, 1.0, 0.0, 1.0, 0u};
        int32_t dec[4];
        for (int i = 0; i < 4; i++) {
            if (ampk_decode(m, &gr, &dec[i], &e) != AMPK_OK) { hx_puts(2, "[FAIL] dec\n"); return 1; }
        }
        hx_puts(1, "[PASS] a64-whisper sig="); a64_hex64(h_lg); hx_puts(1, ":");
        a64_hex64(h_kv); hx_puts(1, ":"); a64_hex64(h_mk); hx_puts(1, ":");
        a64_i32(dec[0]); hx_puts(1, ","); a64_i32(dec[1]); hx_puts(1, ",");
        a64_i32(dec[2]); hx_puts(1, ","); a64_i32(dec[3]); hx_puts(1, "\n");
        return 0;
    }
    ampk_xxh64_state st;
    ampk_xxh64_init(&st);
    for (uint32_t i = 0u; i < 100u; i++) {
        fill_det_pcm(g_a64_pcm, 512u, 0x9E3779B9u + i * 7919u);
        float prob = -1.0f;
        if (ampk_vad_step(m, g_a64_pcm, &prob, &e) != AMPK_OK) { hx_puts(2, "[FAIL] vad\n"); return 1; }
        uint32_t bits = ampk_f32_bits(prob);
        ampk_xxh64_update(&st, (const uint8_t *)&bits, 4u);
    }
    uint64_t h1 = ampk_xxh64_final(&st);
    if (ampk_vad_reset(m, &e) != AMPK_OK) { hx_puts(2, "[FAIL] vad reset\n"); return 1; }
    ampk_xxh64_init(&st);
    for (uint32_t i = 0u; i < 100u; i++) {
        fill_det_pcm(g_a64_pcm, 512u, 0x9E3779B9u + i * 7919u);
        float prob = -1.0f;
        if (ampk_vad_step(m, g_a64_pcm, &prob, &e) != AMPK_OK) { hx_puts(2, "[FAIL] vad2\n"); return 1; }
        uint32_t bits = ampk_f32_bits(prob);
        ampk_xxh64_update(&st, (const uint8_t *)&bits, 4u);
    }
    if (ampk_xxh64_final(&st) != h1) { hx_puts(2, "[FAIL] vad repeat\n"); return 1; }
    hx_puts(1, "[PASS] a64-vad sig="); a64_hex64(h1); hx_puts(1, "\n");
    return 0;
}
#endif
