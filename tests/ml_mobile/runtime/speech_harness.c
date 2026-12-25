/* Hosted speech ABI pins for rt_speech_e2e.aln and rt_speech_diff.aln. */
#include "ampk_math.h"
#include "mlm_mini_env.h"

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
#define WM(f, off) MLM_FIELD(ampk_whisper_meta, f, off, 4)
_Static_assert(sizeof(ampk_whisper_meta) == 1096 && WM(valid, 0) && WM(vocab, 4) && WM(multilingual, 8) &&
               WM(eot, 12) && WM(sot, 16) && WM(prev, 20) && WM(nots, 24) && WM(blank, 28) && WM(first_ts, 32) &&
               WM(transcribe, 36) && WM(translate, 40) && WM(suppress_blank, 52) && WM(suppress_nst, 56) &&
               WM(max_init_ts_ticks, 60) && WM(lang_count, 64) && WM(langs[0], 72) &&
               MLM_FIELD(ampk_whisper_meta, langs, 72, 512), "ampk_whisper_meta field-offset and width ABI pin");
#undef WM
_Static_assert(sizeof(ampk_sampling) == 48 && offsetof(ampk_sampling, temperature) == 0 &&
               offsetof(ampk_sampling, top_k) == 8 && offsetof(ampk_sampling, top_p) == 16 &&
               offsetof(ampk_sampling, min_p) == 24 && offsetof(ampk_sampling, repetition_penalty) == 32 &&
               offsetof(ampk_sampling, seed) == 40, "ampk_sampling ABI pin");

/* Keep the raw binary32 payload (including signaling NaNs) out of the FFI's f64 conversion path. */
int32_t ampk_wb_sp_cross_attn(const ampk_model *m, const uint32_t *views, uint32_t bits, uint32_t nq);
int32_t ampk_wb_sp_cross_attn(const ampk_model *m, const uint32_t *views, uint32_t bits, uint32_t nq) {
    return ampk_exec_cross_attn(m, views, 0u, ampk_bits_f32(bits), nq);
}
