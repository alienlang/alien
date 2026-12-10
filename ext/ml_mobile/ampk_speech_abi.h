/* Shared Wave 5 speech (Whisper + Silero VAD v5) ABI constants and META tail key definitions
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2 and 9.3, Appendix A.7).
 * Shared by lib/ml_mobile/ref_speech.aln, lib/ml_mobile/packer_speech.aln, ext/ml_mobile/ampk_ops_speech.c,
 * ext/ml_mobile/ampk_open.c, ext/ml_mobile/ampk_run.c and ext/ml_mobile/ampk_wasm.c. */
#ifndef AMPK_SPEECH_ABI_H
#define AMPK_SPEECH_ABI_H

#include <stdint.h>

/* Appendix A.7 META variable-tail keys (keys 1..2 UTF-8, keys 3..16 u32[] with every element < vocab).
 * Keys 3..4 are shared text/generic EOS/BOS ids; keys 5..16 define the Whisper special-token inventory
 * and pinned whisper.cpp greedy logit-rule defaults (Section 9.2). */
enum {
    AMPK_META_K_MODEL_NAME = 1u,
    AMPK_META_K_CHAT_TEMPLATE = 2u,
    AMPK_META_K_EOS_IDS = 3u,
    AMPK_META_K_BOS_IDS = 4u,
    AMPK_META_K_WHISPER_EOT = 5u,          /* [1]: end_of_text (control class) */
    AMPK_META_K_WHISPER_SOT = 6u,          /* [1]: start_of_transcript (control class) */
    AMPK_META_K_WHISPER_PREV = 7u,         /* [1]: start_of_prev (control class) */
    AMPK_META_K_WHISPER_NOTS = 8u,         /* [1]: no_timestamps (control class) */
    AMPK_META_K_WHISPER_BLANK = 9u,        /* [1]: blank text token (TOKENIZER bytes == " ") */
    AMPK_META_K_WHISPER_FIRST_TS = 10u,    /* [1]: first_timestamp (eot < first_ts < vocab) */
    AMPK_META_K_WHISPER_SUPPRESS = 11u,    /* [N]: additional suppressed control ids in [eot, first_ts) */
    AMPK_META_K_WHISPER_TRANSCRIBE = 12u,  /* [1]: multilingual transcribe task (control class) */
    AMPK_META_K_WHISPER_TRANSLATE = 13u,   /* [1]: multilingual translate task (control class) */
    AMPK_META_K_WHISPER_LANGUAGES = 14u,   /* [N >= 1]: multilingual language ids in [eot, first_ts) */
    AMPK_META_K_WHISPER_SOLM = 15u,        /* [1]: optional start_of_lm (control class) */
    AMPK_META_K_WHISPER_PARAMS = 16u       /* [3]: [suppress_blank_01, suppress_nst_01, max_initial_ts_ticks] */
};

/* Whisper greedy logit-rule parameters (META key 16, Section 9.2): the packer records whisper.cpp's defaults
 * suppress_blank = 1, suppress_nst = 0 (non-speech suppression is unsupported in v1 and rejected at open) and
 * max_initial_ts = 1.0 s = 50 ticks of 0.02 s (0 turns the first-timestamp cap off, as in whisper.cpp). */

/* Whisper encoder state machine (Section 7.2). */
enum {
    AMPK_ENC_NONE = 0u,
    AMPK_ENC_VALID = 1u
};

/* Whisper prompt grammar automaton states (Section 7.2):
 *   [startofprev prev*] startoftranscript [language task] [notimestamps] sampled* [endoftext]
 * All states are a pure function of TOKEN_HISTORY[0..committed_pos-1]. */
enum {
    AMPK_WPG_START = 0u,       /* empty history: expects PREV or SOT */
    AMPK_WPG_IN_PREV = 1u,     /* saw PREV: expects prev text/ts token or SOT */
    AMPK_WPG_AFTER_SOT = 2u,   /* multilingual only: saw SOT, expects language token */
    AMPK_WPG_AFTER_LANG = 3u,  /* multilingual only: saw SOT + lang, expects transcribe/translate */
    AMPK_WPG_HDR_DONE = 4u,    /* complete header before optional NOTS or first sampled token */
    AMPK_WPG_SAMPLED = 5u,     /* inside sampled* (after NOTS or after first sampled token) */
    AMPK_WPG_AFTER_EOT = 6u    /* saw end_of_text: no further tokens permitted */
};

/* Maximum Whisper special-id array sizes parsed at open into Region 0 (Section 9.2). */
#define AMPK_WHISPER_MAX_LANGS 128u
#define AMPK_WHISPER_MAX_SUPPRESS 128u

/* Parsed and validated Whisper special token inventory (stored in ampk_model). */
typedef struct {
    uint32_t valid;
    uint32_t vocab;
    uint32_t multilingual;
    uint32_t eot;
    uint32_t sot;
    uint32_t prev;
    uint32_t nots;
    uint32_t blank;
    uint32_t first_ts;
    uint32_t transcribe;
    uint32_t translate;
    uint32_t has_solm;
    uint32_t solm;
    uint32_t suppress_blank;
    uint32_t suppress_nst;
    uint32_t max_init_ts_ticks;
    uint32_t lang_count;
    uint32_t suppress_count;
    uint32_t langs[AMPK_WHISPER_MAX_LANGS];
    uint32_t suppress[AMPK_WHISPER_MAX_SUPPRESS];
} ampk_whisper_meta;

/* Exact binary32 log(x) and log10(x) constants shared bit-for-bit with lib/ml_mobile/ref_speech.aln:
 * Range reduction: m in [sqrt(0.5), sqrt(2)), t = (f - 1) / (f + 1), t2 = t * t,
 * ln(f) = (2 * t) * (1 + t2*(1/3 + t2*(1/5 + t2*(1/7 + t2*(1/9))))),
 * ln(x) = ((e * ln2_hi) + ln(f)) + (e * ln2_lo), log10(x) = ln(x) * log10_e. */
#define AMPK_LOG_SQRT2_MANT 0xB504F3u
#define AMPK_LOG_LN2_HI_BITS 0x3F317200u   /* 0.693145751953125f */
#define AMPK_LOG_LN2_LO_BITS 0x35BFBE8Eu   /* 1.428606765330187e-6f */
#define AMPK_LOG_C9_BITS 0x3DE38E39u       /* 1/9 */
#define AMPK_LOG_C7_BITS 0x3E124925u       /* 1/7 */
#define AMPK_LOG_C5_BITS 0x3E4CCCCDu       /* 1/5 */
#define AMPK_LOG_C3_BITS 0x3EAAAAABu       /* 1/3 */
#define AMPK_LOG10_E_BITS 0x3EDE5BD9u      /* 1/ln(10) */
#define AMPK_MEL_MIN_BITS 0x2EDBE6FFu      /* 1e-10f */

/* 400-point Stockham mixed-radix FFT constants (400 = 5 * 5 * 4 * 4, Section 9.2):
 * Stage 1: radix 5, m = 1, q = 80; Stage 2: radix 5, m = 5, q = 16;
 * Stage 3: radix 4, m = 25, q = 4; Stage 4: radix 4, m = 100, q = 1.
 * Packed twiddle tensor (optional STFT_POWER operand v[3], shape [400, 2] F32):
 *   row 0[k] = f32(cos(-2*pi*k/400)), row 1[k] = f32(sin(-2*pi*k/400)) for k = 0..399. */
#define AMPK_STFT_N_FFT 400u
#define AMPK_STFT_HOP 160u
#define AMPK_STFT_BINS 201u

/* CONV1D weight tensor layout [d0 = c_in * k_w, d1 = c_out]:
 * For output frame t in [0, out_len), output channel o in [0, c_out):
 *   y[t, o] = sum_{k=0..k_w-1} sum_{c=0..c_in-1} w[o, k * c_in + c] * x[t * stride + k - pad, c] (+ bias[o])
 * where pad = 1 with AMPK_OPF_CONV_PAD1 (rows outside [0, in_len) read as zero) and 0 otherwise, so
 * out_len = (in_len + 2 * pad - k_w) / stride + 1. Every input row is checked finite before the op runs.
 * Accumulated in 8-partial order (Section 5.5) over index e = k * c_in + c in [0, k_w * c_in).
 *
 * Whisper front end (whisper.cpp log_mel_spectrogram): REFLECT_PAD(audio_window, 200, pad_r) with
 * AMPK_OPF_PAD_ZERO_R (reflect 200 samples on the left, zeros on the right), STFT_POWER and MEL_LOG over exactly
 * 2 * T_src frames, then CONV1D(k 3, stride 1, PAD1) -> 2 * T_src and CONV1D(k 3, stride 2, PAD1) -> T_src. */

/* LSTM weight tensor layout [d0 = in_dim + hid, d1 = 4 * hid] (and optional bias [4 * hid, 1] when AMPK_OPF_BIAS):
 * Gate order: rows [0..hid-1] = i (input), [hid..2*hid-1] = f (forget), [2*hid..3*hid-1] = g (cell),
 * [3*hid..4*hid-1] = o (output). Concatenated input vector u = [x[0..in_dim-1], h_prev[0..hid-1]].
 * VAD_STATE / VAD_STAGE view layout: [h[0..hid-1], c[0..hid-1]] (8 * hid bytes).
 * Update: c_new[j] = sigmoid(f_j) * c_prev[j] + sigmoid(i_j) * tanh(g_j);
 *         h_new[j] = sigmoid(o_j) * tanh(c_new[j]). */

#endif /* AMPK_SPEECH_ABI_H */
