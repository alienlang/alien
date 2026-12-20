/* Wave 5 speech (Whisper + Silero VAD v5) single-op differential, white-box bridge, and AArch64 test harness
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2, 9.3 and 10.2).
 * Built in three modes:
 *   - Default hosted: single-op white-box `diff-ops` tester (using mlm_mini_env.h).
 *   - `-DAMPK_SPEECH_WB_BRIDGE`: minimal white-box getters + LP64 _Static_assert pins linked with
 *     pure-Alien `tests/ml_mobile/rt_speech_e2e.aln` (which owns hosted whisper-e2e, whisper-state, and vad-e2e).
 *   - `-DAMPK_SPEECH_A64_FREESTANDING`: zero-libc AArch64 `hx_main` under qemu-aarch64. */
#if defined(AMPK_SPEECH_WB_BRIDGE)
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_rt_internal.h"

/* Compile-time LP64 ABI & enum pins verified against tests/ml_mobile/rt_speech_e2e.aln & rt_ffi_common.aln. */
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_FORMAT == 2 && AMPK_ERR_MEMORY == 3 &&
               AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_NONFINITE == 5, "ampk status enum ABI pin");
_Static_assert(AMPK_WEIGHTS_COPY == 0 && AMPK_ENC_NONE == 0u && sizeof(void *) == 8 && sizeof(size_t) == 8 &&
               sizeof(ampk_xxh64_state) <= 128, "speech ABI, enc state, and xxh64_state pin");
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

#elif !defined(AMPK_SPEECH_A64_FREESTANDING)

#define _DARWIN_C_SOURCE 1
#define _DEFAULT_SOURCE
#define _POSIX_C_SOURCE 200809L
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"

/* ---- Minimal in-memory ampk_model builder for single-op differential testing ---- */

#include "mlm_mini_env.h"

static void mini_init(mini_env *e) { mini_init_base(e); }
static uint32_t mini_add_ten(mini_env *e, uint32_t dt, uint32_t d0, uint32_t rows,
                             const void *src, uint64_t bytes) {
    return mini_add_ten_raw(e, dt, d0, rows, src, bytes, NULL);
}
static uint32_t mini_add_bview(mini_env *e, uint32_t bid, uint32_t rows, uint32_t stride, uint32_t rb) {
    return mini_add_view(e, bid, rows, stride, rb);
}
static uint32_t mini_add_tview(mini_env *e, uint32_t tid, uint32_t rows, uint32_t rb) {
    return mini_add_view(e, tid | AMPK_VIEW_TENSOR, rows, rb, rb);
}
static void mini_set_op(mini_env *e, uint16_t op, uint16_t fl, uint8_t n_ops, const uint32_t *vs,
                        const uint32_t *ints, float f0, int is_audio) {
    mini_write_op(e, op, fl, n_ops, vs, ints, ampk_f32_bits(f0));
    if (is_audio) { e->m.audio_first_op = 0u; e->m.audio_op_count = 1u; }
    else { e->m.vad_first_op = 0u; e->m.vad_op_count = 1u; }
}
#define read_hex_f32s mini_read_f32s
#define read_hex_u8s mini_read_u8s
#define check_f32_bits mini_check_f32
#define check_u8_exact mini_check_u8

/* Differential op cases: REFLECT_PAD, RELU, SIGMOID, MAGNITUDE, CONCAT, COPY. */
static int run_diff_elem(FILE *fp, const char *op, mini_env *e) {
    if (strcmp(op, "REFLECT_PAD") == 0) {
        uint32_t n = 0, pl = 0, pr = 0, zr = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %d", &n, &pl, &pr, &zr, &exp_rc) != 5) return 0;
        uint32_t out_n = n + pl + pr;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * n, &p_in), b1 = mini_add_buf(e, 4u * out_n, &p_out);
        if (!read_hex_f32s(fp, (float *)(void *)p_in, n)) return 0;
        float want[1024];
        if (exp_rc == 0 && !read_hex_f32s(fp, want, out_n)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 4u * n, 4u * n),
                          mini_add_bview(e, b1, 1u, 4u * out_n, 4u * out_n)};
        uint32_t ints[6] = {n, pl, pr, 0, 0, 0};
        mini_set_op(e, AMPK_OP_REFLECT_PAD, zr ? AMPK_OPF_PAD_ZERO_R : 0u, 2, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] REFLECT_PAD rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("REFLECT_PAD", (const float *)(const void *)p_out, want, out_n);
    }
    if (strcmp(op, "RELU") == 0 || strcmp(op, "SIGMOID") == 0) {
        uint32_t n = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %d", &n, &exp_rc) != 2) return 0;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * n, &p_in), b1 = mini_add_buf(e, 4u * n, &p_out);
        if (!read_hex_f32s(fp, (float *)(void *)p_in, n)) return 0;
        float want[512];
        if (exp_rc == 0 && !read_hex_f32s(fp, want, n)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 4u * n, 4u * n),
                          mini_add_bview(e, b1, 1u, 4u * n, 4u * n)};
        uint32_t ints[6] = {n, 0, 0, 0, 0, 0};
        uint16_t opc = (op[0] == 'R') ? AMPK_OP_RELU : AMPK_OP_SIGMOID;
        mini_set_op(e, opc, 0, 2, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] %s rc=%d want=%d\n", op, rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits(op, (const float *)(const void *)p_out, want, n);
    }
    if (strcmp(op, "MAGNITUDE") == 0) {
        uint32_t bins = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %d", &bins, &exp_rc) != 2) return 0;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 8u * bins, &p_in), b1 = mini_add_buf(e, 4u * bins, &p_out);
        if (!read_hex_f32s(fp, (float *)(void *)p_in, 2u * bins)) return 0;
        float want[512];
        if (exp_rc == 0 && !read_hex_f32s(fp, want, bins)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 8u * bins, 8u * bins),
                          mini_add_bview(e, b1, 1u, 4u * bins, 4u * bins)};
        uint32_t ints[6] = {bins, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_MAGNITUDE, 0, 2, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] MAGNITUDE rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("MAGNITUDE", (const float *)(const void *)p_out, want, bins);
    }
    if (strcmp(op, "CONCAT") == 0) {
        uint32_t na = 0, nb = 0;
        if (fscanf(fp, "%u %u", &na, &nb) != 2) return 0;
        mini_init(e);
        uint8_t *pa = NULL, *pb = NULL, *po = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * na, &pa), b1 = mini_add_buf(e, 4u * nb, &pb);
        uint32_t b2 = mini_add_buf(e, 4u * (na + nb), &po);
        float want[512];
        if (!read_hex_f32s(fp, (float *)(void *)pa, na) || !read_hex_f32s(fp, (float *)(void *)pb, nb) ||
            !read_hex_f32s(fp, want, na + nb)) return 0;
        uint32_t vs[3] = {mini_add_bview(e, b0, 1u, 4u * na, 4u * na),
                          mini_add_bview(e, b1, 1u, 4u * nb, 4u * nb),
                          mini_add_bview(e, b2, 1u, 4u * (na + nb), 4u * (na + nb))};
        uint32_t ints[6] = {4u * na, 4u * nb, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_CONCAT, 0, 3, vs, ints, 0.0f, 0);
        return ampk_exec_vad_step(&e->m) == AMPK_OK &&
               check_f32_bits("CONCAT", (const float *)(const void *)po, want, na + nb);
    }
    if (strcmp(op, "COPY") == 0) {
        uint32_t n = 0;
        if (fscanf(fp, "%u", &n) != 1) return 0;
        mini_init(e);
        uint8_t *pa = NULL, *po = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * n, &pa), b1 = mini_add_buf(e, 4u * n, &po);
        float want[512];
        if (!read_hex_f32s(fp, (float *)(void *)pa, n) || !read_hex_f32s(fp, want, n)) return 0;
        uint32_t vs[2] = {mini_add_bview(e, b0, 1u, 4u * n, 4u * n),
                          mini_add_bview(e, b1, 1u, 4u * n, 4u * n)};
        uint32_t ints[6] = {4u * n, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_COPY, 0, 2, vs, ints, 0.0f, 0);
        return ampk_exec_vad_step(&e->m) == AMPK_OK &&
               check_f32_bits("COPY", (const float *)(const void *)po, want, n);
    }
    return 0;
}

/* Differential cases: STFT_POWER (n=3 static AND n=4 packed twiddles), MEL_LOG, CONV1D, LSTM. */
static int run_diff_dsp(FILE *fp, const char *op, mini_env *e) {
    if (strcmp(op, "STFT_POWER") == 0) {
        uint32_t n_frames = 0, n_ops = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %d", &n_frames, &n_ops, &exp_rc) != 3) return 0;
        uint32_t need = (n_frames - 1u) * 160u + 400u;
        mini_init(e);
        w_u32(e->meta + AMPK_M_FFT_BINS, 201u);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * need, &p_in);
        uint32_t b1 = mini_add_buf(e, 4u * 201u * n_frames, &p_out);
        float hann[400], tw[800], want[2048];
        if (!read_hex_f32s(fp, (float *)(void *)p_in, need) || !read_hex_f32s(fp, hann, 400u)) return 0;
        if (n_ops == 4u && !read_hex_f32s(fp, tw, 800u)) return 0;
        if (exp_rc == 0 && !read_hex_f32s(fp, want, n_frames * 201u)) return 0;
        uint32_t th = mini_add_ten(e, AMPK_DT_F32, 400u, 1u, hann, sizeof(hann));
        uint32_t vs[4] = {mini_add_bview(e, b0, 1u, 4u * need, 4u * need),
                          mini_add_tview(e, th, 1u, 4u * 400u),
                          mini_add_bview(e, b1, n_frames, 4u * 201u, 4u * 201u), 0u};
        if (n_ops == 4u) {
            uint32_t ttw = mini_add_ten(e, AMPK_DT_F32, 400u, 2u, tw, sizeof(tw));
            vs[3] = mini_add_tview(e, ttw, 2u, 4u * 400u);
        }
        uint32_t ints[6] = {n_frames, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_STFT_POWER, 0, (uint8_t)n_ops, vs, ints, 0.0f, 1);
        int rc = ampk_exec_audio_encode(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] STFT_POWER(n=%u) rc=%d want=%d\n", n_ops, rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("STFT_POWER", (const float *)(const void *)p_out, want, n_frames * 201u);
    }
    if (strcmp(op, "MEL_LOG") == 0) {
        uint32_t nf = 0, fft = 0, mel = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %d", &nf, &fft, &mel, &exp_rc) != 4) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_FFT_BINS, fft);
        w_u32(e->meta + AMPK_M_MEL_BINS, mel);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * nf * fft, &p_in), b1 = mini_add_buf(e, 4u * nf * mel, &p_out);
        float *mw = (float *)malloc((size_t)fft * mel * 4u);
        float *want = (float *)malloc((size_t)nf * mel * 4u);
        if (!mw || !want) { free(mw); free(want); return 0; }
        int rd_ok = read_hex_f32s(fp, (float *)(void *)p_in, nf * fft) && read_hex_f32s(fp, mw, fft * mel) &&
                    (exp_rc != 0 || read_hex_f32s(fp, want, nf * mel));
        uint32_t tm = mini_add_ten(e, AMPK_DT_F32, fft, mel, mw, 4ull * fft * mel);
        uint32_t vs[3] = {mini_add_bview(e, b0, nf, 4u * fft, 4u * fft),
                          mini_add_tview(e, tm, mel, 4u * fft),
                          mini_add_bview(e, b1, nf, 4u * mel, 4u * mel)};
        uint32_t ints[6] = {nf, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_MEL_LOG, 0, 3, vs, ints, 0.0f, 1);
        int rc = rd_ok ? ampk_exec_audio_encode(&e->m) : -1;
        int ok = rd_ok && (rc == exp_rc) &&
                 (exp_rc != 0 || check_f32_bits("MEL_LOG", (const float *)(const void *)p_out, want, nf * mel));
        if (rd_ok && rc != exp_rc) fprintf(stderr, "[FAIL] MEL_LOG rc=%d want=%d\n", rc, exp_rc);
        free(mw); free(want);
        return ok;
    }
    if (strcmp(op, "CONV1D") == 0) {
        uint32_t ci = 0, co = 0, kw = 0, st = 0, il = 0, ol = 0, has_b = 0, pad = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %u %u %d", &ci, &co, &kw, &st, &il, &ol, &has_b, &pad, &exp_rc) != 9) return 0;
        mini_init(e);
        uint8_t *p_in = NULL, *p_out = NULL;
        uint32_t b0 = mini_add_buf(e, 4u * il * ci, &p_in), b1 = mini_add_buf(e, 4u * ol * co, &p_out);
        float w[2048], bias[256], want[2048];
        if (!read_hex_f32s(fp, (float *)(void *)p_in, il * ci) || !read_hex_f32s(fp, w, co * kw * ci)) return 0;
        if (has_b && !read_hex_f32s(fp, bias, co)) return 0;
        if (exp_rc == 0 && !read_hex_f32s(fp, want, ol * co)) return 0;
        uint32_t tw = mini_add_ten(e, AMPK_DT_F32, ci * kw, co, w, 4ull * co * kw * ci);
        uint32_t vs[4] = {mini_add_bview(e, b0, il, 4u * ci, 4u * ci),
                          mini_add_tview(e, tw, co, 4u * ci * kw),
                          mini_add_bview(e, b1, ol, 4u * co, 4u * co), 0u};
        if (has_b) {
            uint32_t tb = mini_add_ten(e, AMPK_DT_F32, co, 1u, bias, 4ull * co);
            vs[3] = mini_add_tview(e, tb, 1u, 4u * co);
        }
        uint32_t ints[6] = {ci, co, kw, st, il, ol};
        uint16_t cfl = (uint16_t)((has_b ? AMPK_OPF_BIAS : 0u) | (pad ? AMPK_OPF_CONV_PAD1 : 0u));
        mini_set_op(e, AMPK_OP_CONV1D, cfl, has_b ? 4u : 3u, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] CONV1D rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_f32_bits("CONV1D", (const float *)(const void *)p_out, want, ol * co);
    }
    if (strcmp(op, "LSTM") == 0) {
        uint32_t id = 0, hid = 0, has_b = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %d", &id, &hid, &has_b, &exp_rc) != 4) return 0;
        mini_init(e);
        uint8_t *px = NULL, *psi = NULL, *ph = NULL, *pso = NULL;
        uint32_t bx = mini_add_buf(e, 4u * id, &px), bsi = mini_add_buf(e, 8u * hid, &psi);
        uint32_t bh = mini_add_buf(e, 4u * hid, &ph), bso = mini_add_buf(e, 8u * hid, &pso);
        float w[4096], bias[256], want_h[64], want_c[64];
        if (!read_hex_f32s(fp, (float *)(void *)px, id) || !read_hex_f32s(fp, (float *)(void *)psi, 2u * hid) ||
            !read_hex_f32s(fp, w, 4u * hid * (id + hid))) return 0;
        if (has_b && !read_hex_f32s(fp, bias, 4u * hid)) return 0;
        if (exp_rc == 0 && (!read_hex_f32s(fp, want_h, hid) || !read_hex_f32s(fp, want_c, hid))) return 0;
        uint32_t tw = mini_add_ten(e, AMPK_DT_F32, id + hid, 4u * hid, w, 4ull * 4u * hid * (id + hid));
        uint32_t vs[6] = {mini_add_bview(e, bx, 1u, 4u * id, 4u * id),
                          mini_add_bview(e, bsi, 1u, 8u * hid, 8u * hid),
                          mini_add_tview(e, tw, 4u * hid, 4u * (id + hid)),
                          mini_add_bview(e, bh, 1u, 4u * hid, 4u * hid),
                          mini_add_bview(e, bso, 1u, 8u * hid, 8u * hid), 0u};
        if (has_b) {
            uint32_t tb = mini_add_ten(e, AMPK_DT_F32, 4u * hid, 1u, bias, 4ull * 4u * hid);
            vs[5] = mini_add_tview(e, tb, 1u, 4u * 4u * hid);
        }
        uint32_t ints[6] = {id, hid, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_LSTM, has_b ? AMPK_OPF_BIAS : 0u, has_b ? 6u : 5u, vs, ints, 0.0f, 0);
        int rc = ampk_exec_vad_step(&e->m);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] LSTM rc=%d want=%d\n", rc, exp_rc); return 0; }
        if (exp_rc != 0) return 1;
        return check_f32_bits("LSTM.h", (const float *)(const void *)ph, want_h, hid) &&
               check_f32_bits("LSTM.stage_h", (const float *)(const void *)pso, want_h, hid) &&
               check_f32_bits("LSTM.stage_c", ((const float *)(const void *)pso) + hid, want_c, hid);
    }
    return 0;
}

/* Differential cases: FULL_ATTN, CROSS_KV_ATTN (F16 & Q8_0), LOGIT_RULES, GRAMMAR. */
static int run_diff_attn_whisper(FILE *fp, const char *op, mini_env *e) {
    if (strcmp(op, "FULL_ATTN") == 0) {
        uint32_t tsrc = 0, heads = 0, kvh = 0, hd = 0; unsigned int sc_u = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %x %d", &tsrc, &heads, &kvh, &hd, &sc_u, &exp_rc) != 6) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_T_SRC, tsrc); w_u32(e->meta + AMPK_M_HEADS, heads);
        w_u32(e->meta + AMPK_M_KV_HEADS, kvh); w_u32(e->meta + AMPK_M_HEAD_DIM, hd);
        uint32_t qrb = 4u * heads * hd, kvrb = 4u * kvh * hd;
        uint8_t *pq = NULL, *pk = NULL, *pv = NULL, *po = NULL;
        uint32_t bq = mini_add_buf(e, tsrc * qrb, &pq), bk = mini_add_buf(e, tsrc * kvrb, &pk);
        uint32_t bv = mini_add_buf(e, tsrc * kvrb, &pv), bo = mini_add_buf(e, tsrc * qrb, &po);
        float *want = (float *)malloc((size_t)tsrc * qrb);
        if (!want) return 0;
        int ok = read_hex_f32s(fp, (float *)(void *)pq, tsrc * heads * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pk, tsrc * kvh * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pv, tsrc * kvh * hd) &&
                 (exp_rc != 0 || read_hex_f32s(fp, want, tsrc * heads * hd));
        uint32_t vs[4] = {mini_add_bview(e, bq, tsrc, qrb, qrb), mini_add_bview(e, bk, tsrc, kvrb, kvrb),
                          mini_add_bview(e, bv, tsrc, kvrb, kvrb), mini_add_bview(e, bo, tsrc, qrb, qrb)};
        uint32_t ints[6] = {0u, 1u, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_ATTN, 0, 4, vs, ints, ampk_bits_f32(sc_u), 1);
        int rc = ok ? ampk_exec_audio_encode(&e->m) : -1;
        if (ok && rc != exp_rc) fprintf(stderr, "[FAIL] FULL_ATTN rc=%d want=%d\n", rc, exp_rc);
        ok = ok && rc == exp_rc &&
             (exp_rc != 0 || check_f32_bits("FULL_ATTN", (const float *)(const void *)po, want, tsrc * heads * hd));
        free(want);
        return ok;
    }
    if (strcmp(op, "CROSS_KV_ATTN") == 0) {
        uint32_t nq = 0, tsrc = 0, heads = 0, kvh = 0, hd = 0, kv_fmt = 0; unsigned int sc_u = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %x", &nq, &tsrc, &heads, &kvh, &hd, &kv_fmt, &sc_u) != 7) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_T_SRC, tsrc); w_u32(e->meta + AMPK_M_HEADS, heads);
        w_u32(e->meta + AMPK_M_KV_HEADS, kvh); w_u32(e->meta + AMPK_M_HEAD_DIM, hd);
        w_u32(e->meta + AMPK_M_KV_FORMAT, kv_fmt);
        /* lay.kv_row_bytes stays 0: CROSS_ATTN must address ENCODER_KV with its own row stride. */
        uint32_t row_b = (kv_fmt == AMPK_DT_F16) ? (2u * hd) : (34u * (hd / 32u));
        uint32_t ekv_sz = 2u * kvh * tsrc * row_b;
        uint32_t qrb = 4u * heads * hd, kvrb = 4u * kvh * hd;
        uint8_t *pk = NULL, *pv = NULL, *pq = NULL, *po = NULL, *pekv = NULL;
        uint32_t bk = mini_add_buf(e, tsrc * kvrb, &pk), bv = mini_add_buf(e, tsrc * kvrb, &pv);
        uint32_t bq = mini_add_buf(e, nq * qrb, &pq), bo = mini_add_buf(e, nq * qrb, &po);
        mini_add_buf(e, ekv_sz, &pekv);
        e->m.role_ptr[AMPK_ROLE_ENCODER_KV] = pekv;
        e->m.role_size[AMPK_ROLE_ENCODER_KV] = ekv_sz;
        uint8_t *want_kv = (uint8_t *)malloc(ekv_sz);
        float *want_o = (float *)malloc((size_t)nq * qrb);
        if (!want_kv || !want_o) { free(want_kv); free(want_o); return 0; }
        int ok = read_hex_f32s(fp, (float *)(void *)pk, tsrc * kvh * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pv, tsrc * kvh * hd) &&
                 read_hex_f32s(fp, (float *)(void *)pq, nq * heads * hd) &&
                 read_hex_u8s(fp, want_kv, ekv_sz) &&
                 read_hex_f32s(fp, want_o, nq * heads * hd);
        uint32_t vkv[2] = {mini_add_bview(e, bk, tsrc, kvrb, kvrb), mini_add_bview(e, bv, tsrc, kvrb, kvrb)};
        uint32_t vca[2] = {mini_add_bview(e, bq, nq, qrb, qrb), mini_add_bview(e, bo, nq, qrb, qrb)};
        uint32_t ints[6] = {0u, 0, 0, 0, 0, 0};
        mini_set_op(e, AMPK_OP_CROSS_KV, 0, 2, vkv, ints, 0.0f, 1);
        ok = ok && ampk_exec_audio_encode(&e->m) == AMPK_OK &&
             check_u8_exact("CROSS_KV", pekv, want_kv, ekv_sz) &&
             ampk_exec_cross_attn(&e->m, vca, 0u, ampk_bits_f32(sc_u), nq) == AMPK_OK &&
             check_f32_bits("CROSS_ATTN", (const float *)(const void *)po, want_o, nq * heads * hd);
        free(want_kv); free(want_o);
        return ok;
    }
    if (strcmp(op, "LOGIT_RULES") == 0) {
        uint32_t vocab = 0, multi = 0, eot = 0, sot = 0, prev = 0, nots = 0, blank = 0, fts = 0;
        uint32_t tr = 0, tl = 0, sb = 0, sn = 0, mit = 0, nlang = 0, hlen = 0; int exp_rc = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %u %u %u %u %u %u %u %u %u %d",
                   &vocab, &multi, &eot, &sot, &prev, &nots, &blank, &fts,
                   &tr, &tl, &sb, &sn, &mit, &nlang, &hlen, &exp_rc) != 16) return 0;
        mini_init(e);
        w_u32(e->meta + AMPK_M_VOCAB, vocab);
        ampk_whisper_meta *wm = &e->m.wm;
        wm->valid = 1u; wm->multilingual = multi; wm->eot = eot; wm->sot = sot;
        wm->prev = prev; wm->nots = nots; wm->blank = blank; wm->first_ts = fts;
        wm->transcribe = tr; wm->translate = tl; wm->suppress_blank = sb;
        wm->suppress_nst = sn; wm->max_init_ts_ticks = mit; wm->lang_count = nlang;
        for (uint32_t i = 0u; i < nlang; i++) {
            if (fscanf(fp, "%u", &wm->langs[i]) != 1) return 0;
        }
        float logits[512]; int32_t hist[64]; uint8_t mask[64], want[64];
        for (uint32_t i = 0u; i < hlen; i++) {
            if (fscanf(fp, "%d", &hist[i]) != 1) return 0;
        }
        if (!read_hex_f32s(fp, logits, vocab)) return 0;
        uint32_t mb = (vocab + 7u) / 8u;
        if (exp_rc == 0 && !read_hex_u8s(fp, want, mb)) return 0;
        e->m.role_ptr[AMPK_ROLE_LOGITS_OUT] = (uint8_t *)(void *)logits;
        e->m.role_ptr[AMPK_ROLE_TOKEN_HISTORY] = (uint8_t *)(void *)hist;
        e->m.role_ptr[AMPK_ROLE_LOGIT_MASK] = mask;
        int rc = ampk_exec_logit_rules(&e->m, hlen);
        if (rc != exp_rc) { fprintf(stderr, "[FAIL] LOGIT_RULES rc=%d want=%d\n", rc, exp_rc); return 0; }
        return exp_rc != 0 || check_u8_exact("LOGIT_RULES", mask, want, mb);
    }
    if (strcmp(op, "GRAMMAR") == 0) {
        uint32_t vocab = 0, multi = 0, eot = 0, sot = 0, prev = 0, nots = 0, blank = 0, fts = 0;
        uint32_t tr = 0, tl = 0, nlang = 0, hlen = 0; int exp_ok = 0, exp_st = 0, exp_nots = 0;
        if (fscanf(fp, "%u %u %u %u %u %u %u %u %u %u %u %u %d %d %d",
                   &vocab, &multi, &eot, &sot, &prev, &nots, &blank, &fts,
                   &tr, &tl, &nlang, &hlen, &exp_ok, &exp_st, &exp_nots) != 15) return 0;
        ampk_whisper_meta wm;
        memset(&wm, 0, sizeof(wm));
        wm.valid = 1u; wm.multilingual = multi; wm.eot = eot; wm.sot = sot;
        wm.prev = prev; wm.nots = nots; wm.blank = blank; wm.first_ts = fts;
        wm.transcribe = tr; wm.translate = tl; wm.lang_count = nlang;
        for (uint32_t i = 0u; i < nlang; i++) {
            if (fscanf(fp, "%u", &wm.langs[i]) != 1) return 0;
        }
        int32_t hist[64];
        for (uint32_t i = 0u; i < hlen; i++) {
            if (fscanf(fp, "%d", &hist[i]) != 1) return 0;
        }
        uint32_t hdr_len = 0u; int has_nots = 0;
        uint32_t st = ampk_whisper_grammar_state(&wm, hist, hlen, &hdr_len, &has_nots);
        int ok_got = (st != UINT32_MAX) ? 1 : 0;
        int acc_got = ampk_whisper_grammar_accept(&wm, hist, 0u, hist, hlen);
        if (ok_got != exp_ok || acc_got != exp_ok ||
            (exp_ok && ((int)st != exp_st || has_nots != exp_nots))) {
            fprintf(stderr, "[FAIL] GRAMMAR got ok=%d st=%u nots=%d want ok=%d st=%d nots=%d\n",
                    ok_got, st, has_nots, exp_ok, exp_st, exp_nots);
            return 0;
        }
        return 1;
    }
    return 0;
}

static int cmd_diff_ops(const char *path) {
    FILE *fp = fopen(path, "r");
    if (!fp) { fprintf(stderr, "[FAIL] cannot open %s\n", path); return 1; }
    int count = 0;
    if (fscanf(fp, "COUNT %d", &count) != 1 || count <= 0) { fclose(fp); return 1; }
    mini_env *env = (mini_env *)malloc(sizeof(mini_env));
    if (!env) { fclose(fp); return 1; }
    for (int i = 0; i < count; i++) {
        char op[32];
        if (fscanf(fp, "%31s", op) != 1) {
            fprintf(stderr, "[FAIL] speech diff-ops truncated at case %d/%d\n", i, count);
            free(env); fclose(fp);
            return 1;
        }
        int ok = 0;
        if (strcmp(op, "REFLECT_PAD") == 0 || strcmp(op, "RELU") == 0 || strcmp(op, "SIGMOID") == 0 ||
            strcmp(op, "MAGNITUDE") == 0 || strcmp(op, "CONCAT") == 0 || strcmp(op, "COPY") == 0) {
            ok = run_diff_elem(fp, op, env);
        } else if (strcmp(op, "STFT_POWER") == 0 || strcmp(op, "MEL_LOG") == 0 ||
                   strcmp(op, "CONV1D") == 0 || strcmp(op, "LSTM") == 0) {
            ok = run_diff_dsp(fp, op, env);
        } else {
            ok = run_diff_attn_whisper(fp, op, env);
        }
        if (!ok) {
            fprintf(stderr, "[FAIL] diff-ops failed at case %d (%s)\n", i, op);
            free(env); fclose(fp);
            return 1;
        }
    }
    free(env); fclose(fp);
    printf("[PASS] speech diff-ops: %d cases bit-exact with ref_speech.aln\n", count);
    return 0;
}

int main(int argc, char **argv) {
    if (argc == 3 && strcmp(argv[1], "diff-ops") == 0) return cmd_diff_ops(argv[2]);
    fprintf(stderr, "usage: speech_harness diff-ops <vectors.txt>\n");
    return 2;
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
