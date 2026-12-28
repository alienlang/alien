/* Shared Wave 5 speech (Whisper + Silero VAD v5) ABI constants and META tail keys (Sections 6.1, 7.2, 9.2, A.7). */
#ifndef AMPK_SPEECH_ABI_H
#define AMPK_SPEECH_ABI_H
#include <stdint.h>

/* Appendix A.7 META variable-tail bounds pinned by the Whisper parser. */
enum {
    AMPK_META_K_WHISPER_EOT = 5u,
    AMPK_META_K_WHISPER_PARAMS = 16u
};
enum { AMPK_ENC_NONE = 0u, AMPK_ENC_VALID = 1u };
enum {
    AMPK_WPG_START = 0u, AMPK_WPG_IN_PREV = 1u,
    AMPK_WPG_HDR_DONE = 4u, AMPK_WPG_SAMPLED = 5u, AMPK_WPG_AFTER_EOT = 6u
};

#define AMPK_WHISPER_MAX_LANGS 128u
#define AMPK_WHISPER_MAX_SUPPRESS 128u

typedef struct {
    uint32_t valid, vocab, multilingual, eot, sot, prev, nots, blank, first_ts, transcribe, translate, has_solm, solm;
    uint32_t suppress_blank, suppress_nst, max_init_ts_ticks, lang_count, suppress_count;
    uint32_t langs[AMPK_WHISPER_MAX_LANGS], suppress[AMPK_WHISPER_MAX_SUPPRESS];
} ampk_whisper_meta;

/* Mel floor and Stockham STFT geometry used by the runtime. */
#define AMPK_MEL_MIN_BITS 0x2EDBE6FFu
#define AMPK_STFT_N_FFT 400u
#define AMPK_STFT_HOP 160u
#endif /* AMPK_SPEECH_ABI_H */
