/* AMPK Whisper META tail validation (keys 5..16), prompt grammar automaton, and greedy LOGIT_RULES
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 6.1, 7.2, 9.2 and Appendix A.7; ext/ml_mobile/ampk_speech_abi.h).
 * Freestanding C11: zero OS headers, zero libm, zero heap allocations. Cold (-Os). */
#include "ampk_math.h"
#include "ampk_rt_internal.h"

#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif

static int w_fmt(ampk_err *e, const char *msg) { return ampk_set_err(e, AMPK_ERR_FORMAT, msg); }

static inline void u32_sift(uint32_t *a, uint32_t i, uint32_t n) {
    for (uint32_t c; (c = 2u * i + 1u) < n; i = c) {
        if (c + 1u < n && a[c + 1u] > a[c]) c++;
        if (a[i] >= a[c]) break;
        uint32_t t = a[i]; a[i] = a[c]; a[c] = t;
    }
}

static int parse_whisper_key(ampk_whisper_meta *wm, uint32_t key, const uint8_t *p, uint32_t len, ampk_err *e) {
    static const uint8_t k_off[12] = {
        (uint8_t)offsetof(ampk_whisper_meta, eot),        (uint8_t)offsetof(ampk_whisper_meta, sot),
        (uint8_t)offsetof(ampk_whisper_meta, prev),       (uint8_t)offsetof(ampk_whisper_meta, nots),
        (uint8_t)offsetof(ampk_whisper_meta, blank),      (uint8_t)offsetof(ampk_whisper_meta, first_ts),
        0u,                                               (uint8_t)offsetof(ampk_whisper_meta, transcribe),
        (uint8_t)offsetof(ampk_whisper_meta, translate),  0u,
        (uint8_t)offsetof(ampk_whisper_meta, solm),       0u
    };
    static const char *const k_err[12] = {
        "Whisper EOT key must have 1 id",        "Whisper SOT key must have 1 id",
        "Whisper PREV key must have 1 id",       "Whisper NOTS key must have 1 id",
        "Whisper BLANK key must have 1 id",      "Whisper FIRST_TS key must have 1 id",
        NULL,                                    "Whisper TRANSCRIBE key must have 1 id",
        "Whisper TRANSLATE key must have 1 id",  NULL,
        "Whisper SOLM key must have 1 id",       NULL
    };
    if ((len & 3u) != 0u) return w_fmt(e, "Whisper META key misaligned");
    uint32_t cnt = len >> 2, ki = key - AMPK_META_K_WHISPER_EOT;
    uint8_t off = k_off[ki];
    if (off != 0u) {
        if (cnt != 1u) return w_fmt(e, k_err[ki]);
        uint32_t v = ampk_le32(p);
        AMPK_MEMCPY((uint8_t *)wm + off, &v, sizeof(v));
        if (key == AMPK_META_K_WHISPER_SOLM) wm->has_solm = 1u;
        return AMPK_OK;
    }
    if (key == AMPK_META_K_WHISPER_PARAMS) {
        if (cnt != 3u) return w_fmt(e, "Whisper PARAMS key must have 3 values");
        wm->suppress_blank = ampk_le32(p);
        wm->suppress_nst = ampk_le32(p + 4u);
        wm->max_init_ts_ticks = ampk_le32(p + 8u);
        return AMPK_OK;
    }
    int is_lang = (key == AMPK_META_K_WHISPER_LANGUAGES);
    uint32_t max_c = is_lang ? AMPK_WHISPER_MAX_LANGS : AMPK_WHISPER_MAX_SUPPRESS;
    if ((is_lang && cnt < 1u) || cnt > max_c) {
        return w_fmt(e, is_lang ? "Whisper LANGUAGES count invalid" : "Whisper SUPPRESS exceeds cap");
    }
    uint32_t *dst = is_lang ? wm->langs : wm->suppress;
    if (is_lang) wm->lang_count = cnt; else wm->suppress_count = cnt;
    for (uint32_t i = 0u; i < cnt; i++) dst[i] = ampk_le32(p + 4u * i);
    return AMPK_OK;
}

/* Parse and strictly validate Whisper META tail keys 5..16 (Section 9.2). Called during open step 6
 * after TOKENIZER validation so blank's exact single-space byte (" ") is verified against TOKENIZER. */
int ampk_whisper_parse_meta(ampk_model *m, const uint8_t *tail, uint64_t tail_len, ampk_err *e) {
    if (!m) return ampk_set_err(e, AMPK_ERR_ARG, "null model");
    AMPK_MEMSET(&m->wm, 0, sizeof(m->wm));
    if (ampk_meta32(&m->pi, AMPK_M_MODEL_KIND) != AMPK_KIND_WHISPER) return AMPK_OK;
    if (!m->has_tok || m->tok.family != 4u) return w_fmt(e, "Whisper model requires family-4 TOKENIZER");
    if (!tail || tail_len < 4u) return w_fmt(e, "Whisper model missing META tail keys");
    uint32_t nrec = ampk_le32(tail), seen = 0u;
    if (nrec > 64u || 4ull + 12ull * nrec > tail_len) return w_fmt(e, "Whisper META tail malformed");
    uint64_t blob_start = 4ull + 12ull * nrec;
    ampk_whisper_meta wm;
    AMPK_MEMSET(&wm, 0, sizeof(wm));

    for (uint32_t i = 0u; i < nrec; i++) {
        const uint8_t *rec = tail + 4ull + 12ull * i;
        uint32_t key = ampk_le32(rec), off = ampk_le32(rec + 4u), len = ampk_le32(rec + 8u);
        if ((uint64_t)off < blob_start || (uint64_t)off > tail_len || (uint64_t)len > tail_len - (uint64_t)off) {
            return w_fmt(e, "Whisper META tail out of bounds");
        }
        if (key < AMPK_META_K_WHISPER_EOT || key > AMPK_META_K_WHISPER_PARAMS) continue;
        if ((seen & (1u << key)) != 0u) return w_fmt(e, "duplicate Whisper META key");
        seen |= (1u << key);
        int rc = parse_whisper_key(&wm, key, tail + off, len, e);
        if (rc != AMPK_OK) return rc;
    }

#define WK_B(k) (1u << AMPK_META_K_WHISPER_##k)
    uint32_t req = WK_B(EOT) | WK_B(SOT) | WK_B(PREV) | WK_B(NOTS) | WK_B(BLANK) | WK_B(FIRST_TS) | WK_B(PARAMS);
    uint32_t multi = WK_B(TRANSCRIBE) | WK_B(TRANSLATE) | WK_B(LANGUAGES);
#undef WK_B
    if ((seen & req) != req) return w_fmt(e, "missing required Whisper META key");
    if ((seen & multi) == multi) wm.multilingual = 1u;
    else if ((seen & multi) != 0u) return w_fmt(e, "partial multilingual Whisper META keys");

    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    wm.vocab = vocab;
    if (!(wm.eot < wm.first_ts && wm.first_ts < vocab)) return w_fmt(e, "Whisper eot/first_ts ordering invalid");
    if (wm.blank >= wm.eot) return w_fmt(e, "Whisper blank token must be a text token");
    const uint8_t *blank_b = NULL;
    size_t blank_len = 0u;
    if (ampk_token_bytes(m, (int32_t)wm.blank, &blank_b, &blank_len) != AMPK_OK ||
        blank_len != 1u || !blank_b || blank_b[0] != 0x20u) {
        return w_fmt(e, "Whisper blank token bytes must be single space");
    }

    /* Collect all named control ids in class order (control, task, language, suppress), validate [eot, first_ts)
     * with class-specific diagnostics, then add {eot, blank, first_ts} for O(N log N) distinctness via heapsort. */
    uint32_t ids[10u + AMPK_WHISPER_MAX_LANGS + AMPK_WHISPER_MAX_SUPPRESS], n = 0u;
    ids[n++] = wm.sot; ids[n++] = wm.prev; ids[n++] = wm.nots;
    if (wm.has_solm) ids[n++] = wm.solm;
    uint32_t n_ctrl = n, n_task = n, n_lang = n;
    if (wm.multilingual) {
        ids[n++] = wm.transcribe; ids[n++] = wm.translate;
        n_task = n;
        AMPK_MEMCPY(ids + n, wm.langs, (size_t)wm.lang_count * sizeof(uint32_t));
        n += wm.lang_count;
        n_lang = n;
    }
    if (wm.suppress_count > 0u) {
        AMPK_MEMCPY(ids + n, wm.suppress, (size_t)wm.suppress_count * sizeof(uint32_t));
        n += wm.suppress_count;
    }
    for (uint32_t i = 0u; i < n; i++) {
        if (ids[i] < wm.eot || ids[i] >= wm.first_ts) {
            const char *msg = (i < n_ctrl) ? "Whisper control id outside [eot, first_ts)"
                            : (i < n_task) ? "Whisper task id outside [eot, first_ts)"
                            : (i < n_lang) ? "Whisper language id outside [eot, first_ts)"
                                           : "Whisper suppress id outside [eot, first_ts)";
            return w_fmt(e, msg);
        }
    }
    if (wm.suppress_blank > 1u || (uint64_t)wm.first_ts + (uint64_t)wm.max_init_ts_ticks >= (uint64_t)vocab) {
        return w_fmt(e, "Whisper logit-rule params out of range");
    }
    if (wm.suppress_nst != 0u) return w_fmt(e, "Whisper non-speech suppression unsupported in v1");
    ids[n++] = wm.eot; ids[n++] = wm.blank; ids[n++] = wm.first_ts;
    for (uint32_t i = n / 2u; i > 0u; i--) u32_sift(ids, i - 1u, n);
    for (uint32_t e_i = n; e_i > 1u; e_i--) {
        uint32_t t = ids[0]; ids[0] = ids[e_i - 1u]; ids[e_i - 1u] = t; u32_sift(ids, 0u, e_i - 1u);
    }
    for (uint32_t i = 1u; i < n; i++) {
        if (ids[i] == ids[i - 1u]) return w_fmt(e, "Whisper named token ids collide");
    }
    wm.valid = 1u;
    m->wm = wm;
    return AMPK_OK;
}

/* Single transition of the Section 7.2 Whisper prompt grammar automaton.
 * Returns next state in AMPK_WPG_START..AMPK_WPG_AFTER_EOT, or UINT32_MAX if tok is rejected. */
uint32_t ampk_whisper_grammar_step(const ampk_whisper_meta *wm, uint32_t st, int32_t tok,
                                   uint32_t idx, uint32_t *io_hdr_len, int *io_has_nots) {
    if (!wm || !wm->valid || tok < 0) return UINT32_MAX;
    uint32_t t = (uint32_t)tok;
    if (wm->vocab > 0u && t >= wm->vocab) return UINT32_MAX;
    int is_text_or_ts = (t < wm->eot) || (t >= wm->first_ts);
    switch (st) {
        case AMPK_WPG_START:
        case AMPK_WPG_IN_PREV:
            if (st == AMPK_WPG_START && t == wm->prev) return AMPK_WPG_IN_PREV;
            if (t == wm->sot) {
                if (wm->multilingual) return AMPK_WPG_AFTER_SOT;
                if (io_hdr_len) *io_hdr_len = idx + 1u;
                return AMPK_WPG_HDR_DONE;
            }
            return (st == AMPK_WPG_IN_PREV && is_text_or_ts) ? AMPK_WPG_IN_PREV : UINT32_MAX;
        case AMPK_WPG_AFTER_SOT:
            if (wm->multilingual) {
                for (uint32_t i = 0u; i < wm->lang_count; i++) {
                    if (wm->langs[i] == t) return AMPK_WPG_AFTER_LANG;
                }
            }
            return UINT32_MAX;
        case AMPK_WPG_AFTER_LANG:
            if (wm->multilingual && (t == wm->transcribe || t == wm->translate)) {
                if (io_hdr_len) *io_hdr_len = idx + 1u;
                return AMPK_WPG_HDR_DONE;
            }
            return UINT32_MAX;
        case AMPK_WPG_HDR_DONE:
        case AMPK_WPG_SAMPLED:
            if (st == AMPK_WPG_HDR_DONE && t == wm->nots) {
                if (io_hdr_len) *io_hdr_len = idx + 1u;
                if (io_has_nots) *io_has_nots = 1;
                return AMPK_WPG_SAMPLED;
            }
            return (t == wm->eot) ? AMPK_WPG_AFTER_EOT : (is_text_or_ts ? AMPK_WPG_SAMPLED : UINT32_MAX);
        default: return UINT32_MAX;
    }
}

static uint32_t wpg_run(const ampk_whisper_meta *wm, uint32_t st, const int32_t *toks, uint32_t base,
                        uint32_t len, uint32_t *io_hdr_len, int *io_has_nots) {
    for (uint32_t i = 0u; i < len && st != UINT32_MAX; i++) {
        st = ampk_whisper_grammar_step(wm, st, toks[i], base + i, io_hdr_len, io_has_nots);
    }
    return st;
}

/* Recompute Whisper prompt grammar state purely from hist[0..len-1] (Section 7.2). */
uint32_t ampk_whisper_grammar_state(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t len,
                                    uint32_t *out_hdr_len, int *out_has_nots) {
    uint32_t hdr_len = 0u, st = UINT32_MAX;
    int has_nots = 0;
    if (wm && wm->valid && (len == 0u || hist)) {
        st = wpg_run(wm, AMPK_WPG_START, hist, 0u, len, &hdr_len, &has_nots);
    }
    if (out_hdr_len) *out_hdr_len = hdr_len;
    if (out_has_nots) *out_has_nots = has_nots;
    return st;
}

/* Return 1 iff appending add[0..n_add-1] after hist[0..cur_len-1] satisfies the prompt grammar. */
int ampk_whisper_grammar_accept(const ampk_whisper_meta *wm, const int32_t *hist, uint32_t cur_len,
                                const int32_t *add, uint32_t n_add) {
    if (!wm || !wm->valid || (n_add > 0u && !add)) return 0;
    uint32_t hdr_len = 0u;
    int has_nots = 0;
    uint32_t st = ampk_whisper_grammar_state(wm, hist, cur_len, &hdr_len, &has_nots);
    return wpg_run(wm, st, add, cur_len, n_add, &hdr_len, &has_nots) != UINT32_MAX;
}

static inline void mask_clr(uint8_t *mask, uint32_t id) { mask[id >> 3] &= (uint8_t)~(1u << (id & 7u)); }
static inline int mask_get(const uint8_t *mask, uint32_t id) { return (int)((mask[id >> 3] >> (id & 7u)) & 1u); }

/* Set (val != 0) or clear (val == 0) bit range [lo, hi) in mask via byte-level memset. */
static void mask_fill_range(uint8_t *mask, uint32_t lo, uint32_t hi, int val) {
    if (lo >= hi) return;
    uint32_t b0 = lo >> 3, b1 = hi >> 3;
    uint8_t fill = val ? 0xFFu : 0x00u;
    uint8_t m0 = (uint8_t)(0xFFu << (lo & 7u)), m1 = (uint8_t)((1u << (hi & 7u)) - 1u);
    if (b0 == b1) { m0 &= m1; m1 = 0u; }
    mask[b0] = (uint8_t)((mask[b0] & (uint8_t)~m0) | (fill & m0));
    if (b0 + 1u < b1) AMPK_MEMSET(mask + b0 + 1u, (int)fill, (size_t)(b1 - b0 - 1u));
    if (m1 != 0u) mask[b1] = (uint8_t)((mask[b1] & (uint8_t)~m1) | (fill & m1));
}

/* Vectorized 0-ULP check that every logit in [0, vocab) is finite. */
static int logits_all_finite(const float *logits, uint32_t vocab) {
    uint32_t id = 0u;
#if defined(AMPK_HAVE_V4)
    ampk_v4u exp_m = ampk_v4u_splat(0x7F800000u), bad = ampk_v4u_splat(0u);
    for (; id + 4u <= vocab; id += 4u) {
        bad = ampk_v4u_or(bad, ampk_v4u_eq(ampk_v4u_and(ampk_v4f_bits(ampk_v4f_ld(logits + id)), exp_m), exp_m));
    }
    if (__builtin_expect(ampk_v4u_any(bad), 0)) return 0;
#endif
    for (; id < vocab; id++) if (!ampk_is_finite(logits[id])) return 0;
    return 1;
}

static float wr_fmax_acc(float mv, int *has, float v) {
    if (!*has) { *has = 1; return v; }
    return ampk_fmax(mv, v);
}

/* Bit-exact max of finite logits[id] over eligible ids in [lo, hi). Returns 1 iff any eligible. */
static int max_elig_range(const float *logits, const uint8_t *mask, uint32_t lo, uint32_t hi, float *out_max) {
    uint32_t id = lo;
    float mv = 0.0f;
    int has = 0;
#if defined(AMPK_HAVE_V4)
    ampk_v4f vm0 = ampk_v4f_splat(-FLT_MAX), vm1 = vm0;
    ampk_v4u sgn = ampk_v4u_splat(0x80000000u);
    int has_v = 0;
#endif
    while (id < hi) {
        if ((id & 7u) == 0u && id + 8u <= hi) {
            uint8_t mb = mask[id >> 3];
            if (mb == 0x00u) { id += 8u; continue; }
#if defined(AMPK_HAVE_V4)
            if (mb == 0xFFu) {
                vm0 = ampk_v4f_fmax_finite(vm0, ampk_v4f_ld(logits + id), sgn);
                vm1 = ampk_v4f_fmax_finite(vm1, ampk_v4f_ld(logits + id + 4u), sgn);
                has_v = 1; id += 8u; continue;
            }
#endif
        }
        if (mask_get(mask, id)) mv = wr_fmax_acc(mv, &has, logits[id]);
        id++;
    }
#if defined(AMPK_HAVE_V4)
    if (has_v) {
        float lanes[4];
        ampk_v4f_st(lanes, ampk_v4f_fmax_finite(vm0, vm1, sgn));
        for (uint32_t j = 0u; j < 4u; j++) mv = wr_fmax_acc(mv, &has, lanes[j]);
    }
#endif
    *out_max = mv;
    return has;
}

/* Exact 8-partial sum of expdiff(logits[id], max_ts) over contiguous eligible [ts_lo, ts_hi). */
static float sum_ts_expdiff(const float *logits, uint32_t ts_lo, uint32_t ts_hi, float max_ts) {
    float tmp[64], p[8] = {0.0f};
#if defined(AMPK_HAVE_V4)
    ampk_v4f p0 = ampk_v4f_splat(0.0f), p1 = p0;
#endif
    for (uint32_t pos = ts_lo, cnt; pos < ts_hi; pos += cnt) {
        cnt = (ts_hi - pos > 64u) ? 64u : (ts_hi - pos);
        AMPK_MEMCPY(tmp, logits + pos, (size_t)cnt * sizeof(float));
        ampk_expdiff_row_f32(tmp, max_ts, cnt);
#if defined(AMPK_HAVE_V4)
        uint32_t pad = cnt;
        while ((pad & 7u) != 0u) tmp[pad++] = 0.0f;
        for (uint32_t k = 0u; k < pad; k += 8u) {
            p0 = ampk_v4f_add(p0, ampk_v4f_ld(tmp + k));
            p1 = ampk_v4f_add(p1, ampk_v4f_ld(tmp + k + 4u));
        }
#else
        for (uint32_t k = 0u; k < cnt; k++) p[k & 7u] += tmp[k];
#endif
    }
#if defined(AMPK_HAVE_V4)
    ampk_v4f_st(p, p0); ampk_v4f_st(p + 4, p1);
#endif
    return ((p[0] + p[1]) + (p[2] + p[3])) + ((p[4] + p[5]) + (p[6] + p[7]));
}

/* Apply whisper.cpp's greedy timestamp rules (whisper_process_logits) when timestamps are enabled
 * (has_nots == 0): timestamp pairing, the max_initial_ts cap at the first sampled position (ticks 0 turns it
 * off; text stays eligible there), monotonicity masking only ids below the last sampled timestamp > first_ts
 * (so the same timestamp may repeat), then the binary32 timestamp logsumexp versus best-text comparison. */
static void apply_timestamp_rules(const ampk_whisper_meta *wm, const float *logits, uint32_t vocab,
                                  const int32_t *sampled, uint32_t s_len, uint32_t last_ts, uint8_t *mask) {
    uint32_t ts_lo = wm->first_ts, ts_hi = vocab, text_lo = 0u;
    if (s_len >= 1u && (uint32_t)sampled[s_len - 1u] >= wm->first_ts) {
        if (s_len < 2u || (uint32_t)sampled[s_len - 2u] >= wm->first_ts) {
            mask_fill_range(mask, wm->first_ts, vocab, 0);
            ts_lo = ts_hi;
        } else {
            mask_fill_range(mask, 0u, wm->eot, 0);
            text_lo = wm->eot;
        }
    }
    if (s_len == 0u && wm->max_init_ts_ticks > 0u) {
        uint32_t cap = wm->first_ts + wm->max_init_ts_ticks + 1u;
        mask_fill_range(mask, cap, vocab, 0);
        if (cap < ts_hi) ts_hi = cap;
    }
    if (last_ts > wm->first_ts) {
        uint32_t hi_clr = last_ts < vocab ? last_ts : vocab;
        mask_fill_range(mask, wm->first_ts, hi_clr, 0);
        if (hi_clr > ts_lo) ts_lo = hi_clr;
    }
    float max_text = 0.0f, max_ts = 0.0f;
    if (ts_lo >= ts_hi || !max_elig_range(logits, mask, text_lo, wm->eot + 1u, &max_text) ||
        !max_elig_range(logits, mask, ts_lo, ts_hi, &max_ts)) {
        return;
    }
    if (max_ts + ampk_log_f32(sum_ts_expdiff(logits, ts_lo, ts_hi, max_ts)) > max_text) {
        mask_fill_range(mask, 0u, wm->first_ts, 0);
    }
}

/* Op 22: LOGIT_RULES. Computes whisper.cpp greedy eligibility bitset in LOGIT_MASK over
 * LOGITS_OUT and TOKEN_HISTORY[0..total_len-1]. Writes all-zeros when header is incomplete. */
int ampk_exec_logit_rules(ampk_model *m, uint32_t total_len) {
    if (!m || !m->wm.valid) return AMPK_ERR_UNSUPPORTED;
    if (m->wm.suppress_nst != 0u) return AMPK_ERR_FORMAT; /* rejected at open; non-speech suppression is not v1 */
    uint32_t vocab = ampk_meta32(&m->pi, AMPK_M_VOCAB);
    const float *logits = (const float *)(const void *)m->role_ptr[AMPK_ROLE_LOGITS_OUT];
    const int32_t *hist = (const int32_t *)(const void *)m->role_ptr[AMPK_ROLE_TOKEN_HISTORY];
    uint8_t *mask = m->role_ptr[AMPK_ROLE_LOGIT_MASK];
    if (!logits || !hist || !mask) return AMPK_ERR_BACKEND;
    if (!logits_all_finite(logits, vocab)) return AMPK_ERR_NONFINITE;
    uint32_t mask_bytes = (vocab + 7u) / 8u, hdr_len = 0u, last_ts = 0u, st;
    int has_nots = 0;
    if (m->wpg_tent.valid && m->wpg_tent.len == total_len) {
        st = m->wpg_tent.st; hdr_len = m->wpg_tent.hdr_len;
        has_nots = m->wpg_tent.has_nots; last_ts = m->wpg_tent.last_ts;
    } else {
        st = ampk_whisper_grammar_state(&m->wm, hist, total_len, &hdr_len, &has_nots);
        if (st == AMPK_WPG_HDR_DONE || st == AMPK_WPG_SAMPLED) {
            for (uint32_t i = total_len; i > hdr_len; i--) {
                uint32_t t = (uint32_t)hist[i - 1u];
                if (t > m->wm.first_ts) { last_ts = t; break; }
            }
        }
    }
    if (st != AMPK_WPG_HDR_DONE && st != AMPK_WPG_SAMPLED) {
        AMPK_MEMSET(mask, 0, mask_bytes);
        return AMPK_OK;
    }

    /* Eligible set starts as [0, eot] (suppressing control tokens in (eot, first_ts)) plus [first_ts, vocab). */
    AMPK_MEMSET(mask, 0, mask_bytes);
    mask_fill_range(mask, 0u, m->wm.eot + 1u, 1);

    uint32_t s_len = total_len - hdr_len;
    if (m->wm.suppress_blank && s_len == 0u) {
        mask_clr(mask, m->wm.blank);
        mask_clr(mask, m->wm.eot);
    }
    if (has_nots) return AMPK_OK;
    mask_fill_range(mask, m->wm.first_ts, vocab, 1);
    apply_timestamp_rules(&m->wm, logits, vocab, hist + hdr_len, s_len, last_ts, mask);
    return AMPK_OK;
}

#if defined(__clang__)
#pragma clang attribute pop
#endif
