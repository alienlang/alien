/* Shared Wave 5 speech (Whisper + Silero VAD v5) ABI constants and META tail key definitions
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2, 9.3, Appendix A.7). */
#ifndef AMPK_SPEECH_ABI_H
#define AMPK_SPEECH_ABI_H

#include <stdint.h>

/* Appendix A.7 META variable-tail keys (1..2 UTF-8, 3..16 u32[] < vocab; 5..16 Whisper inventory). */
enum {
    AMPK_META_K_MODEL_NAME = 1u,         AMPK_META_K_CHAT_TEMPLATE = 2u,
    AMPK_META_K_EOS_IDS = 3u,            AMPK_META_K_BOS_IDS = 4u,
    AMPK_META_K_WHISPER_EOT = 5u,        AMPK_META_K_WHISPER_SOT = 6u,
    AMPK_META_K_WHISPER_PREV = 7u,       AMPK_META_K_WHISPER_NOTS = 8u,
    AMPK_META_K_WHISPER_BLANK = 9u,      AMPK_META_K_WHISPER_FIRST_TS = 10u,
    AMPK_META_K_WHISPER_SUPPRESS = 11u,  AMPK_META_K_WHISPER_TRANSCRIBE = 12u,
    AMPK_META_K_WHISPER_TRANSLATE = 13u, AMPK_META_K_WHISPER_LANGUAGES = 14u,
    AMPK_META_K_WHISPER_SOLM = 15u,      AMPK_META_K_WHISPER_PARAMS = 16u
};

/* Whisper encoder state machine and prompt grammar automaton states (Section 7.2). */
enum { AMPK_ENC_NONE = 0u, AMPK_ENC_VALID = 1u };
enum {
    AMPK_WPG_START = 0u, AMPK_WPG_IN_PREV = 1u, AMPK_WPG_AFTER_SOT = 2u,
    AMPK_WPG_AFTER_LANG = 3u, AMPK_WPG_HDR_DONE = 4u, AMPK_WPG_SAMPLED = 5u,
    AMPK_WPG_AFTER_EOT = 6u
};

#define AMPK_WHISPER_MAX_LANGS 128u
#define AMPK_WHISPER_MAX_SUPPRESS 128u

/* Parsed and validated Whisper special token inventory (stored in ampk_model). */
typedef struct {
    uint32_t valid, vocab, multilingual, eot, sot, prev, nots, blank, first_ts;
    uint32_t transcribe, translate, has_solm, solm;
    uint32_t suppress_blank, suppress_nst, max_init_ts_ticks, lang_count, suppress_count;
    uint32_t langs[AMPK_WHISPER_MAX_LANGS];
    uint32_t suppress[AMPK_WHISPER_MAX_SUPPRESS];
} ampk_whisper_meta;

/* Exact binary32 log/log10 and mel-floor constants shared bit-for-bit with ref_speech.aln. */
#define AMPK_LOG_SQRT2_MANT 0xB504F3u
#define AMPK_LOG_LN2_HI_BITS 0x3F317200u
#define AMPK_LOG_LN2_LO_BITS 0x35BFBE8Eu
#define AMPK_LOG_C9_BITS 0x3DE38E39u
#define AMPK_LOG_C7_BITS 0x3E124925u
#define AMPK_LOG_C5_BITS 0x3E4CCCCDu
#define AMPK_LOG_C3_BITS 0x3EAAAAABu
#define AMPK_LOG10_E_BITS 0x3EDE5BD9u
#define AMPK_MEL_MIN_BITS 0x2EDBE6FFu

/* 400-point Stockham mixed-radix FFT constants (400 = 5*5*4*4, Section 9.2). */
#define AMPK_STFT_N_FFT 400u
#define AMPK_STFT_HOP 160u
#define AMPK_STFT_BINS 201u

#endif /* AMPK_SPEECH_ABI_H */
