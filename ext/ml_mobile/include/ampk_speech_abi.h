/* Shared Wave 5 speech (Whisper + Silero VAD v5) ABI constants and META tail keys (Sections 6.1, 7.2, 9.2, A.7). */
#ifndef AMPK_SPEECH_ABI_H
#define AMPK_SPEECH_ABI_H
#include <stddef.h>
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

#if !defined(__cplusplus)
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__)
_Static_assert(__BYTE_ORDER__ == __ORDER_LITTLE_ENDIAN__, "ampk_whisper_s.als assumes little-endian");
#endif
#define AMPK_WH_FIELD(T, f, o, s) (offsetof(T, f) == (o) && sizeof(((const T *)0)->f) == (s))
_Static_assert(sizeof(ampk_whisper_meta) == 1096u && AMPK_WH_FIELD(ampk_whisper_meta, valid, 0u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, vocab, 4u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, multilingual, 8u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, eot, 12u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, sot, 16u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, prev, 20u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, nots, 24u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, blank, 28u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, first_ts, 32u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, transcribe, 36u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, translate, 40u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, has_solm, 44u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, solm, 48u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, suppress_blank, 52u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, suppress_nst, 56u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, max_init_ts_ticks, 60u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, lang_count, 64u, 4u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, suppress_count, 68u, 4u) && AMPK_WH_FIELD(ampk_whisper_meta, langs, 72u, 512u) &&
               AMPK_WH_FIELD(ampk_whisper_meta, suppress, 584u, 512u) && AMPK_WHISPER_MAX_LANGS == 128u &&
               AMPK_WHISPER_MAX_SUPPRESS == 128u && AMPK_META_K_WHISPER_EOT == 5u &&
               AMPK_META_K_WHISPER_SOT == 6u && AMPK_META_K_WHISPER_PARAMS == 16u && AMPK_WPG_START == 0u && AMPK_WPG_AFTER_EOT == 6u,
               "Whisper ABI pin");
#undef AMPK_WH_FIELD
#endif

/* Mel floor and Stockham STFT geometry used by the runtime. */
#define AMPK_MEL_MIN_BITS 0x2EDBE6FFu
#define AMPK_STFT_N_FFT 400u
#define AMPK_STFT_HOP 160u
#endif /* AMPK_SPEECH_ABI_H */
