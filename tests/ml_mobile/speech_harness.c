/* Wave 5 speech (Whisper + Silero VAD v5) hosted white-box bridge for pure-Alien
 * tests/ml_mobile/rt_speech_e2e.aln + rt_speech_diff.aln
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2, 9.3 and 10.2).
 * Provides minimal struct/op bridges and compile-time LP64 _Static_assert pins; all Whisper META
 * validation, grammar/OOB checks, and role hashing live in Pure Alien. */
#include <stddef.h>
#include <stdint.h>

#include "ampk.h"
#include "ampk_kernels.h"
#include "ampk_math.h"
#include "ampk_rt_internal.h"
#include "mlm_mini_env.h"

/* Compile-time LP64 ABI & enum pins verified against rt_speech_e2e.aln, rt_speech_diff.aln & rt_ffi_common.aln. */
_Static_assert(AMPK_OK == 0 && AMPK_ERR_ARG == 1 && AMPK_ERR_FORMAT == 2 && AMPK_ERR_MEMORY == 3 &&
               AMPK_ERR_UNSUPPORTED == 4 && AMPK_ERR_NONFINITE == 5 && AMPK_WEIGHTS_COPY == 0 &&
               AMPK_ENC_NONE == 0u && AMPK_WHISPER_MAX_LANGS == 128u && AMPK_WPG_IN_PREV == 1u &&
               AMPK_WPG_HDR_DONE == 4u && AMPK_WPG_SAMPLED == 5u && sizeof(void *) == 8 && sizeof(size_t) == 8 &&
               sizeof(ampk_xxh64_state) <= 80u && _Alignof(ampk_xxh64_state) <= 8u,
               "speech status, grammar state, and LP64 ABI pin");
_Static_assert(AMPK_OP_RELU == 12 && AMPK_OP_SIGMOID == 13 && AMPK_OP_COPY == 14 && AMPK_OP_CONCAT == 15 &&
               AMPK_OP_REFLECT_PAD == 16 && AMPK_OP_ATTN == 20 && AMPK_OP_STFT_POWER == 23 &&
               AMPK_OP_MEL_LOG == 24 && AMPK_OP_CONV1D == 25 && AMPK_OP_MAGNITUDE == 26 &&
               AMPK_OP_CROSS_KV == 27 && AMPK_OP_LSTM == 29 && AMPK_OPF_BIAS == 4u &&
               AMPK_OPF_CONV_PAD1 == 16u && AMPK_OPF_PAD_ZERO_R == 16u, "speech diff opcodes/flags ABI pin");
_Static_assert(AMPK_M_HEADS == 52u && AMPK_M_KV_HEADS == 56u && AMPK_M_HEAD_DIM == 60u && AMPK_M_VOCAB == 64u &&
               AMPK_M_KV_FORMAT == 76u && AMPK_M_T_SRC == 88u && AMPK_M_AUDIO_WINDOW == 92u &&
               AMPK_M_MEL_BINS == 148u && AMPK_M_FFT_BINS == 152u && AMPK_ROLE_LOGITS_OUT == 4 &&
               AMPK_ROLE_TOKEN_HISTORY == 7 && AMPK_ROLE_ENCODER_KV == 8 && AMPK_ROLE_VAD_STATE == 9 &&
               AMPK_ROLE_LOGIT_MASK == 13, "speech META/role ABI pin");
_Static_assert(sizeof(ampk_whisper_meta) == 1096u && offsetof(ampk_whisper_meta, valid) == 0u &&
               offsetof(ampk_whisper_meta, vocab) == 4u && offsetof(ampk_whisper_meta, multilingual) == 8u &&
               offsetof(ampk_whisper_meta, eot) == 12u && offsetof(ampk_whisper_meta, sot) == 16u &&
               offsetof(ampk_whisper_meta, prev) == 20u && offsetof(ampk_whisper_meta, nots) == 24u &&
               offsetof(ampk_whisper_meta, blank) == 28u && offsetof(ampk_whisper_meta, first_ts) == 32u &&
               offsetof(ampk_whisper_meta, transcribe) == 36u && offsetof(ampk_whisper_meta, translate) == 40u &&
               offsetof(ampk_whisper_meta, suppress_blank) == 52u &&
               offsetof(ampk_whisper_meta, suppress_nst) == 56u &&
               offsetof(ampk_whisper_meta, max_init_ts_ticks) == 60u &&
               offsetof(ampk_whisper_meta, lang_count) == 64u && offsetof(ampk_whisper_meta, langs) == 72u &&
               sizeof(((ampk_whisper_meta *)0)->valid) == 4u && sizeof(((ampk_whisper_meta *)0)->vocab) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->multilingual) == 4u && sizeof(((ampk_whisper_meta *)0)->eot) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->sot) == 4u && sizeof(((ampk_whisper_meta *)0)->prev) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->nots) == 4u && sizeof(((ampk_whisper_meta *)0)->blank) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->first_ts) == 4u && sizeof(((ampk_whisper_meta *)0)->transcribe) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->translate) == 4u && sizeof(((ampk_whisper_meta *)0)->suppress_blank) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->suppress_nst) == 4u && sizeof(((ampk_whisper_meta *)0)->max_init_ts_ticks) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->lang_count) == 4u && sizeof(((ampk_whisper_meta *)0)->langs[0]) == 4u &&
               sizeof(((ampk_whisper_meta *)0)->langs) == 512u,
               "ampk_whisper_meta field-offset and width ABI pin");
_Static_assert(sizeof(ampk_err) == 16 && offsetof(ampk_err, code) == 0 && offsetof(ampk_err, message) == 8 &&
               sizeof(ampk_open_opts) == 64 && offsetof(ampk_open_opts, weights) == 0 &&
               offsetof(ampk_open_opts, threads) == 8 && offsetof(ampk_open_opts, memory_ceiling) == 16 &&
               offsetof(ampk_open_opts, disable_avail_check) == 32 && sizeof(ampk_sampling) == 48 &&
               offsetof(ampk_sampling, temperature) == 0 && offsetof(ampk_sampling, top_k) == 8 &&
               offsetof(ampk_sampling, top_p) == 16 && offsetof(ampk_sampling, min_p) == 24 &&
               offsetof(ampk_sampling, repetition_penalty) == 32 && offsetof(ampk_sampling, seed) == 40,
               "ampk_err, ampk_open_opts, and ampk_sampling ABI pin");

void *ampk_wb_sp_wm(ampk_model *m);
void ampk_wb_sp_state(const ampk_model *m, int32_t *out_pos, int32_t *out_st, int32_t *out_enc);
int32_t ampk_wb_sp_exec_op(void *vp, uint32_t is_audio);
int32_t ampk_wb_sp_cross_attn(void *vp, uint32_t v0, uint32_t v1, uint32_t sc_bits, uint32_t nq);

void *ampk_wb_sp_wm(ampk_model *m) { return m ? (void *)&m->wm : NULL; }

void ampk_wb_sp_state(const ampk_model *m, int32_t *out_pos, int32_t *out_st, int32_t *out_enc) {
    if (out_pos) *out_pos = m ? (int32_t)m->committed_pos : -1;
    if (out_st) *out_st = m ? (int32_t)m->state : -1;
    if (out_enc) *out_enc = m ? (int32_t)m->enc_state : -1;
}

int32_t ampk_wb_sp_exec_op(void *vp, uint32_t is_audio) {
    mini_env *e = (mini_env *)vp;
    if (!e || !e->m.plan_sec) return AMPK_ERR_ARG;
    if (is_audio) {
        e->m.audio_first_op = 0u; e->m.audio_op_count = 1u;
        return ampk_exec_audio_encode(&e->m);
    }
    e->m.vad_first_op = 0u; e->m.vad_op_count = 1u;
    return ampk_exec_vad_step(&e->m);
}

int32_t ampk_wb_sp_cross_attn(void *vp, uint32_t v0, uint32_t v1, uint32_t sc_bits, uint32_t nq) {
    mini_env *e = (mini_env *)vp;
    if (!e || !e->m.plan_sec || (uint64_t)v0 >= e->hdr[8] || (uint64_t)v1 >= e->hdr[8]) return AMPK_ERR_ARG;
    uint32_t vca[2] = {v0, v1};
    return ampk_exec_cross_attn(&e->m, vca, 0u, ampk_bits_f32(sc_bits), nq);
}
