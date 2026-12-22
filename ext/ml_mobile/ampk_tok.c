/* AMPK tokenizer validation, Region-1 special-token trie, Family 1/2/3 Unicode pre-tokenizers,
 * bounded-heap byte-level BPE encoder, and token byte decoding (docs/ALIEN-ML-MOBILE-DESIGN.md,
 * Sections 7.1, 7.2, 7.8 and Appendix A.8). Freestanding C11, cold (-Os), zero heap allocations. */
#include "ampk_rt_internal.h"

static __attribute__((noinline)) int tok_err(ampk_err *e, int code, const char *msg) {
    return ampk_set_err(e, code, msg);
}

_Static_assert(sizeof(ampk_trie_node) == 16u, "trie node must be 16 bytes");

/* 16-byte BPE symbol record + 8-byte indexed min-heap entry = exact 24 B/byte TOKENIZER_SCRATCH. */
typedef struct { int32_t tok, prev, next, hpos; } bpe_sym;
typedef struct { uint32_t rank, sym; } bpe_heap_item;

_Static_assert(sizeof(bpe_sym) == 16u, "bpe_sym must be 16 bytes");
_Static_assert(sizeof(bpe_heap_item) == 8u, "bpe_heap_item must be 8 bytes");
_Static_assert((uint64_t)AMPK_TOKENIZER_INPUT_CAP * (sizeof(bpe_sym) + sizeof(bpe_heap_item)) ==
               AMPK_TOKENIZER_SCRATCH_BYTES, "TOKENIZER_SCRATCH exact sizing");

#if defined(__clang__)
#define AMPK_TOK_MINSIZE __attribute__((minsize))
#else
#define AMPK_TOK_MINSIZE
#endif

static inline int bytes_cmp(const uint8_t *a, uint32_t na, const uint8_t *b, uint32_t nb) {
    uint32_t m = na < nb ? na : nb;
    for (uint32_t i = 0; i < m; i++)
        if (a[i] != b[i]) return (a[i] < b[i]) ? -1 : 1;
    return (na < nb) ? -1 : (na > nb ? 1 : 0);
}

static inline const uint8_t *tok_ent(const uint8_t *tab, uint32_t id) { return tab + 12ull * id; }

static inline int tok_cmp_bytes(const uint8_t *tab, const uint8_t *blob, uint32_t id,
                                const uint8_t *p, uint32_t n) {
    const uint8_t *te = tok_ent(tab, id);
    return bytes_cmp(blob + ampk_le32(te), ampk_le32(te + 4u), p, n);
}

/* Build immutable BFS sorted-children trie from validated strictly-sorted special_index in Region 1. */
AMPK_TOK_MINSIZE
static int build_special_trie(const uint8_t *sec, uint64_t tok_off, uint64_t sp_idx_off,
                              uint64_t blob_off, uint32_t specials, uint32_t sp_bytes,
                              uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e) {
    if (specials == 0u) { out->trie = NULL; out->trie_nodes = 0u; return AMPK_OK; }
    uint64_t max_nodes = (uint64_t)sp_bytes + 1ull;
    if (!trie_mem || trie_size < 16ull * max_nodes) return tok_err(e, AMPK_ERR_FORMAT, "trie memory too small");
    ampk_trie_node *nodes = (ampk_trie_node *)(void *)trie_mem;
    const uint8_t *tab = sec + tok_off, *sp_idx = sec + sp_idx_off, *blob = sec + blob_off;
    nodes[0] = (ampk_trie_node){0u, specials, -1, 0u, 0u, {0u, 0u}};
    uint32_t n_nodes = 1u;
    for (uint32_t q = 0u; q < n_nodes; q++) {
        uint32_t lo = nodes[q].first_child, hi = nodes[q].child_count;
        uint32_t depth = (uint32_t)nodes[q].pad[0] | ((uint32_t)nodes[q].pad[1] << 8);
        nodes[q].pad[0] = 0u; nodes[q].pad[1] = 0u;
        if (lo < hi) {
            uint32_t sid0 = ampk_le32(sp_idx + 4ull * lo);
            const uint8_t *te0 = tok_ent(tab, sid0);
            if (ampk_le32(te0 + 4u) == depth) {
                nodes[q].token_id = (int32_t)sid0;
                nodes[q].tok_flags = (uint8_t)ampk_le32(te0 + 8u);
                lo++;
            }
        }
        uint32_t first_c = n_nodes, cnt = 0u;
        while (lo < hi) {
            uint8_t ch = blob[ampk_le32(tok_ent(tab, ampk_le32(sp_idx + 4ull * lo))) + depth];
            uint32_t r = lo + 1u;
            while (r < hi && blob[ampk_le32(tok_ent(tab, ampk_le32(sp_idx + 4ull * r))) + depth] == ch) r++;
            if ((uint64_t)n_nodes >= max_nodes) return tok_err(e, AMPK_ERR_FORMAT, "trie overflow");
            uint32_t nd = depth + 1u;
            nodes[n_nodes++] = (ampk_trie_node){lo, r, -1, ch, 0u, {(uint8_t)(nd & 0xFFu), (uint8_t)(nd >> 8)}};
            cnt++; lo = r;
        }
        nodes[q].first_child = first_c; nodes[q].child_count = cnt;
    }
    out->trie = nodes; out->trie_nodes = n_nodes;
    return AMPK_OK;
}

/* Validate merge table ordering, rank permutation bitmap, and concat bytes (Appendix A.8). */
AMPK_TOK_MINSIZE
static int validate_merges(const uint8_t *sec, uint64_t tok_off, uint64_t merge_off, uint64_t blob_off,
                           uint32_t vocab, uint32_t merges, uint8_t *rank_bmp, uint64_t rank_bmp_size,
                           ampk_err *e) {
    if (merges == 0u) return AMPK_OK;
    uint64_t bmp_bytes = ((uint64_t)merges + 7u) / 8u;
    if (!rank_bmp || rank_bmp_size < bmp_bytes) return tok_err(e, AMPK_ERR_FORMAT, "rank bitmap too small");
    AMPK_MEMSET(rank_bmp, 0, (size_t)bmp_bytes);
    const uint8_t *tab = sec + tok_off, *blob = sec + blob_off;
    uint64_t prev_key = 0u;
    for (uint32_t i = 0; i < merges; i++) {
        const uint8_t *me = sec + merge_off + 16ull * i;
        uint32_t l = ampk_le32(me), r = ampk_le32(me + 4u);
        uint32_t dst = ampk_le32(me + 8u), rk = ampk_le32(me + 12u);
        if (l >= vocab || r >= vocab || dst >= vocab || rk >= merges)
            return tok_err(e, AMPK_ERR_FORMAT, "merge entry out of range");
        uint64_t key = ((uint64_t)l << 32) | r;
        if (i > 0u && key <= prev_key) return tok_err(e, AMPK_ERR_FORMAT, "merge table not strictly sorted");
        prev_key = key;
        if ((rank_bmp[rk >> 3] >> (rk & 7u)) & 1u) return tok_err(e, AMPK_ERR_FORMAT, "duplicate merge rank");
        rank_bmp[rk >> 3] |= (uint8_t)(1u << (rk & 7u));
        const uint8_t *tl = tok_ent(tab, l), *tr = tok_ent(tab, r), *td = tok_ent(tab, dst);
        if (ampk_le32(tl + 8u) != 0u || ampk_le32(tr + 8u) != 0u || ampk_le32(td + 8u) != 0u)
            return tok_err(e, AMPK_ERR_FORMAT, "merge references special token");
        uint32_t ll = ampk_le32(tl + 4u), rl = ampk_le32(tr + 4u), dl = ampk_le32(td + 4u);
        if (ll == 0u || rl == 0u || dl != ll + rl) return tok_err(e, AMPK_ERR_FORMAT, "merge length mismatch");
        const uint8_t *bl = blob + ampk_le32(tl), *br = blob + ampk_le32(tr), *bd = blob + ampk_le32(td);
        if (bytes_cmp(bd, ll, bl, ll) != 0 || bytes_cmp(bd + ll, rl, br, rl) != 0)
            return tok_err(e, AMPK_ERR_FORMAT, "merge concat mismatch");
    }
    return AMPK_OK;
}

AMPK_TOK_MINSIZE
int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size,
                            uint8_t *rank_bmp, uint64_t rank_bmp_size,
                            uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e) {
    if (sec_size < 32u) return tok_err(e, AMPK_ERR_FORMAT, "tokenizer section truncated");
    uint32_t fam = ampk_le32(sec + 0u), vocab = ampk_le32(sec + 4u);
    uint32_t merges = ampk_le32(sec + 8u), ranges = ampk_le32(sec + 12u);
    uint32_t blob_bytes = ampk_le32(sec + 16u), specials = ampk_le32(sec + 20u);
    uint32_t sp_bytes = ampk_le32(sec + 24u), res = ampk_le32(sec + 28u);
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND), arch = ampk_meta32(pi, AMPK_M_ARCH);
    if (res != 0u || vocab != ampk_meta32(pi, AMPK_M_VOCAB) ||
        merges != ampk_meta32(pi, AMPK_M_MERGES) || sp_bytes != ampk_meta32(pi, AMPK_M_SPECIAL_BYTES) ||
        specials > 1024u)
        return tok_err(e, AMPK_ERR_FORMAT, "tokenizer header mismatch");
    if (kind == AMPK_KIND_TEXT) {
        uint32_t want_fam = (arch == AMPK_ARCH_LLAMA) ? 1u
                            : (arch == AMPK_ARCH_QWEN2 || arch == AMPK_ARCH_QWEN3) ? 2u
                            : (arch == AMPK_ARCH_SMOLLM2) ? 3u : 0u;
        if (want_fam == 0u || fam != want_fam) return tok_err(e, AMPK_ERR_FORMAT, "tokenizer family mismatch");
    } else if (kind == AMPK_KIND_WHISPER) {
        if (fam != 4u || merges != 0u || ranges != 0u) return tok_err(e, AMPK_ERR_FORMAT, "bad whisper tokenizer");
    } else {
        return tok_err(e, AMPK_ERR_FORMAT, "tokenizer forbidden for this model kind");
    }
    uint64_t tok_off = 32u, sp_idx_off = tok_off + 12ull * vocab;
    uint64_t merge_off = sp_idx_off + 4ull * specials, range_off = merge_off + 16ull * merges;
    uint64_t blob_off = range_off + 12ull * ranges;
    if (sec_size != blob_off + blob_bytes) return tok_err(e, AMPK_ERR_FORMAT, "tokenizer exact length mismatch");

    const uint8_t *tab = sec + tok_off, *blob = sec + blob_off;
    uint32_t sp_cnt = 0u, ud_cnt = 0u; uint64_t sp_sum = 0u;
    for (uint32_t b = 0; b < 256u; b++) out->byte_tok[b] = -1;
    for (uint32_t i = 0; i < vocab; i++) {
        const uint8_t *te = tok_ent(tab, i);
        uint32_t toff = ampk_le32(te), tlen = ampk_le32(te + 4u), tfl = ampk_le32(te + 8u);
        if (tfl > 2u || tlen > 256u || toff > blob_bytes || tlen > blob_bytes - toff)
            return tok_err(e, AMPK_ERR_FORMAT, "bad token entry");
        if (tlen == 1u && tfl == 0u && out->byte_tok[blob[toff]] < 0) out->byte_tok[blob[toff]] = (int32_t)i;
        if (tfl >= 1u) {
            if (tlen == 0u) return tok_err(e, AMPK_ERR_FORMAT, "empty special token");
            sp_cnt++; sp_sum += tlen; if (tfl == 2u) ud_cnt++;
        }
    }
    if (sp_cnt != specials || sp_sum != sp_bytes) return tok_err(e, AMPK_ERR_FORMAT, "special count/bytes mismatch");
    if (fam >= 1u && fam <= 3u) {
        if (fam == 3u && out->byte_tok[(uint8_t)'\n'] < 0)
            return tok_err(e, AMPK_ERR_FORMAT, "missing single-byte token");
        uint32_t lo_b = (fam == 3u) ? 0x20u : 0u, hi_b = (fam == 3u) ? 0x7Fu : 256u;
        for (uint32_t b = lo_b; b < hi_b; b++)
            if (out->byte_tok[b] < 0) return tok_err(e, AMPK_ERR_FORMAT, "missing single-byte token");
    }
    const uint8_t *prev_sp = NULL;
    uint32_t prev_sp_len = 0u;
    for (uint32_t i = 0; i < specials; i++) {
        uint32_t sid = ampk_le32(sec + sp_idx_off + 4ull * i);
        if (sid >= vocab) return tok_err(e, AMPK_ERR_FORMAT, "special index out of range");
        const uint8_t *te = tok_ent(tab, sid);
        uint32_t sfl = ampk_le32(te + 8u);
        if (sfl != 1u && sfl != 2u) return tok_err(e, AMPK_ERR_FORMAT, "special index non-special");
        const uint8_t *sp = blob + ampk_le32(te);
        uint32_t slen = ampk_le32(te + 4u);
        if (prev_sp && bytes_cmp(prev_sp, prev_sp_len, sp, slen) >= 0)
            return tok_err(e, AMPK_ERR_FORMAT, "special index not strictly sorted");
        prev_sp = sp; prev_sp_len = slen;
    }
    int rc = validate_merges(sec, tok_off, merge_off, blob_off, vocab, merges, rank_bmp, rank_bmp_size, e);
    if (rc != AMPK_OK) return rc;
    uint32_t prev_last = 0u;
    for (uint32_t i = 0; i < ranges; i++) {
        const uint8_t *re = sec + range_off + 12ull * i;
        uint32_t f = ampk_le32(re), l = ampk_le32(re + 4u), cat = ampk_le32(re + 8u);
        if (f > l || l > 0x10FFFFu || cat < 1u || cat > 3u || (i > 0u && f <= prev_last))
            return tok_err(e, AMPK_ERR_FORMAT, "invalid unicode range");
        prev_last = l;
    }
    rc = build_special_trie(sec, tok_off, sp_idx_off, blob_off, specials, sp_bytes, trie_mem, trie_size, out, e);
    if (rc != AMPK_OK) return rc;
    out->sec = sec; out->sec_size = sec_size; out->family = fam; out->vocab = vocab;
    out->merges = merges; out->ranges = ranges; out->blob_bytes = blob_bytes;
    out->specials = specials; out->special_bytes = sp_bytes;
    out->has_user_defined = (ud_cnt > 0u) ? 1u : 0u;
    out->tok_tab_off = tok_off; out->merge_off = merge_off; out->range_off = range_off; out->blob_off = blob_off;
    return AMPK_OK;
}

int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len) {
    if (!m || !bytes || !len) return AMPK_ERR_ARG;
    if (!m->has_tok) return AMPK_ERR_UNSUPPORTED;
    if (token < 0 || (uint32_t)token >= m->tok.vocab) return AMPK_ERR_ARG;
    const uint8_t *te = tok_ent(m->tok.sec + m->tok.tok_tab_off, (uint32_t)token);
    *bytes = m->tok.sec + m->tok.blob_off + ampk_le32(te);
    *len = (size_t)ampk_le32(te + 4u);
    return AMPK_OK;
}

/* ---- UTF-8 decode, Unicode category lookup, and Family 1/2/3 pre-tokenizers (Section 7.8) ---- */

static inline int utf8_cont(uint8_t b) { return (b & 0xC0u) == 0x80u; }

static size_t decode_utf8(const uint8_t *s, size_t pos, size_t end, uint32_t *cp) {
    uint8_t b0 = s[pos];
    if (b0 < 0x80u) { *cp = b0; return 1u; }
    if (b0 >= 0xC2u && b0 <= 0xDFu && pos + 1u < end && utf8_cont(s[pos + 1u])) {
        *cp = ((uint32_t)(b0 & 0x1Fu) << 6) | (s[pos + 1u] & 0x3Fu);
        return 2u;
    }
    if (b0 >= 0xE0u && b0 <= 0xEFu && pos + 2u < end && utf8_cont(s[pos + 1u]) && utf8_cont(s[pos + 2u]) &&
        !(b0 == 0xE0u && s[pos + 1u] < 0xA0u) && !(b0 == 0xEDu && s[pos + 1u] >= 0xA0u)) {
        *cp = ((uint32_t)(b0 & 0x0Fu) << 12) | ((uint32_t)(s[pos + 1u] & 0x3Fu) << 6) | (s[pos + 2u] & 0x3Fu);
        return 3u;
    }
    if (b0 >= 0xF0u && b0 <= 0xF4u && pos + 3u < end &&
        utf8_cont(s[pos + 1u]) && utf8_cont(s[pos + 2u]) && utf8_cont(s[pos + 3u]) &&
        !(b0 == 0xF0u && s[pos + 1u] < 0x90u) && !(b0 == 0xF4u && s[pos + 1u] >= 0x90u)) {
        *cp = ((uint32_t)(b0 & 0x07u) << 18) | ((uint32_t)(s[pos + 1u] & 0x3Fu) << 12) |
              ((uint32_t)(s[pos + 2u] & 0x3Fu) << 6) | (s[pos + 3u] & 0x3Fu);
        return 4u;
    }
    *cp = 0xFFFDu;
    return 1u;
}

static uint32_t ucat_of(const ampk_tok_info *tok, uint32_t cp) {
    uint32_t lo = 0u, hi = tok->ranges;
    const uint8_t *base = tok->sec + tok->range_off;
    while (lo < hi) {
        uint32_t mid = lo + ((hi - lo) >> 1);
        const uint8_t *re = base + 12ull * mid;
        if (cp < ampk_le32(re)) hi = mid;
        else if (cp > ampk_le32(re + 4u)) lo = mid + 1u;
        else return ampk_le32(re + 8u);
    }
    return 0u;
}

static inline uint8_t ascii_fold(uint8_t b, int ci) {
    return (ci && b >= 'A' && b <= 'Z') ? (uint8_t)(b + 32u) : b;
}

AMPK_TOK_MINSIZE
static size_t match_contraction(const uint8_t *s, size_t pos, size_t end, int ci) {
    if (pos + 1u >= end || s[pos] != '\'') return pos;
    size_t rem = end - pos;
    /* Unicode case-fold equivalent of 's: U+017F (LATIN SMALL LETTER LONG S, UTF-8 0xC5 0xBF). */
    if (ci && rem >= 3u && s[pos + 1u] == 0xC5u && s[pos + 2u] == 0xBFu) return pos + 3u;
    uint8_t b1 = ascii_fold(s[pos + 1u], ci);
    if (b1 == 's' || b1 == 't' || b1 == 'm' || b1 == 'd') return pos + 2u;
    if (rem >= 3u) {
        uint8_t b2 = ascii_fold(s[pos + 2u], ci);
        if ((b1 == 'r' && b2 == 'e') || (b1 == 'v' && b2 == 'e') || (b1 == 'l' && b2 == 'l')) return pos + 3u;
    }
    return pos;
}

static size_t scan_cat(const ampk_tok_info *tok, const uint8_t *s, size_t pos, size_t end,
                       uint32_t want, size_t max_cnt, size_t cnt) {
    while (pos < end && (max_cnt == 0u || cnt < max_cnt)) {
        uint32_t cp = 0u;
        size_t nb = decode_utf8(s, pos, end, &cp);
        if (ucat_of(tok, cp) != want) break;
        pos += nb; cnt++;
    }
    return pos;
}

/* Compute next pre-tokenizer piece end offset (> pos) for Family 1 (Llama3), 2 (Qwen2/3), or 3 (SmolLM2). */
static size_t next_piece_end(const ampk_tok_info *tok, const uint8_t *s, size_t pos, size_t end) {
    int f3 = (tok->family == 3u);
    size_t ce = match_contraction(s, pos, end, !f3);
    if (ce > pos) return ce;
    uint32_t cp0 = 0u, cp1 = 0u;
    size_t p1 = pos + decode_utf8(s, pos, end, &cp0);
    uint32_t cat0 = ucat_of(tok, cp0);
    if (cat0 == 1u) return scan_cat(tok, s, p1, end, 1u, 0u, 1u);
    if (p1 < end) {
        (void)decode_utf8(s, p1, end, &cp1);
        if (ucat_of(tok, cp1) == 1u && (f3 ? (cp0 == ' ') : (cp0 != '\r' && cp0 != '\n' && cat0 != 2u)))
            return scan_cat(tok, s, p1, end, 1u, 0u, 0u);
    }
    if (cat0 == 2u) return scan_cat(tok, s, p1, end, 2u, (tok->family == 1u) ? 3u : 1u, 1u);
    if ((cp0 == ' ' && p1 < end && ucat_of(tok, cp1) == 0u) || cat0 == 0u) {
        size_t p = scan_cat(tok, s, p1, end, 0u, 0u, 0u);
        if (!f3) while (p < end && (s[p] == '\r' || s[p] == '\n')) p++;
        return p;
    }
    size_t p = pos, prev_ws = pos, last_nl = pos;
    uint32_t stop_cat = 3u;
    while (p < end) {
        uint32_t cp = 0u;
        size_t nb = decode_utf8(s, p, end, &cp);
        uint32_t c = ucat_of(tok, cp);
        if (c != 3u) { stop_cat = c; break; }
        prev_ws = p; p += nb;
        if (cp == '\n' || cp == '\r') last_nl = p;
    }
    if (!f3 && last_nl > pos) return last_nl;
    /* Family 3 (SmolLM2) splits digits before GPT-2, so whitespace ending before a digit sees end-of-segment. */
    if (p == end || (f3 && stop_cat == 2u)) return p;
    return (prev_ws > pos) ? prev_ws : ((p > pos) ? p : (pos + 1u));
}

/* ---- Special-token trie longest-match walk & binary-search merge lookup ---- */

AMPK_TOK_MINSIZE
static int trie_longest_match(const ampk_tok_info *tok, const uint8_t *s, size_t pos, size_t end,
                              int parse_sp, int32_t *out_tok, size_t *out_len) {
    if (!tok->trie || tok->trie_nodes == 0u) return 0;
    const ampk_trie_node *nodes = tok->trie;
    uint32_t u = 0u;
    int32_t best_tok = -1;
    size_t best_len = 0u, limit = (end - pos < 256u) ? (end - pos) : 256u;
    for (size_t step = 0u; step < limit; step++) {
        uint8_t ch = s[pos + step];
        uint32_t lo = nodes[u].first_child, hi = lo + nodes[u].child_count, found = UINT32_MAX;
        while (lo < hi) {
            uint32_t mid = lo + ((hi - lo) >> 1);
            uint8_t eb = nodes[mid].edge_byte;
            if (ch < eb) hi = mid;
            else if (ch > eb) lo = mid + 1u;
            else { found = mid; break; }
        }
        if (found == UINT32_MAX) break;
        u = found;
        if (nodes[u].token_id >= 0 && (parse_sp || nodes[u].tok_flags == 2u)) {
            best_tok = nodes[u].token_id; best_len = step + 1u;
        }
    }
    if (best_tok < 0) return 0;
    *out_tok = best_tok; *out_len = best_len;
    return 1;
}

static int find_merge(const ampk_tok_info *tok, int32_t left, int32_t right,
                      int32_t *out_dst, uint32_t *out_rank) {
    if (left < 0 || right < 0) return 0;
    uint32_t lo = 0u, hi = tok->merges;
    uint64_t key = ((uint64_t)(uint32_t)left << 32) | (uint32_t)right;
    const uint8_t *base = tok->sec + tok->merge_off;
    while (lo < hi) {
        uint32_t mid = lo + ((hi - lo) >> 1);
        const uint8_t *me = base + 16ull * mid;
        uint64_t mk = ((uint64_t)ampk_le32(me) << 32) | ampk_le32(me + 4u);
        if (key < mk) hi = mid;
        else if (key > mk) lo = mid + 1u;
        else { *out_dst = (int32_t)ampk_le32(me + 8u); *out_rank = ampk_le32(me + 12u); return 1; }
    }
    return 0;
}

/* ---- Indexed min-heap for O(L log L) leftmost-first BPE inside TOKENIZER_SCRATCH ---- */

static inline int heap_less(bpe_heap_item a, bpe_heap_item b) {
    return (a.rank < b.rank) || (a.rank == b.rank && a.sym < b.sym);
}

static inline void heap_swap(bpe_sym *syms, bpe_heap_item *h, uint32_t a, uint32_t b) {
    bpe_heap_item tmp = h[a]; h[a] = h[b]; h[b] = tmp;
    syms[h[a].sym].hpos = (int32_t)a; syms[h[b].sym].hpos = (int32_t)b;
}

static void heap_sift_up(bpe_sym *syms, bpe_heap_item *h, uint32_t p) {
    while (p > 0u) {
        uint32_t par = (p - 1u) >> 1;
        if (!heap_less(h[p], h[par])) break;
        heap_swap(syms, h, p, par);
        p = par;
    }
}

static void heap_sift_down(bpe_sym *syms, bpe_heap_item *h, uint32_t p, uint32_t hsz) {
    for (;;) {
        uint32_t l = (p << 1) + 1u, r = l + 1u, best = p;
        if (l < hsz && heap_less(h[l], h[best])) best = l;
        if (r < hsz && heap_less(h[r], h[best])) best = r;
        if (best == p) break;
        heap_swap(syms, h, p, best); p = best;
    }
}

static void heap_fix(bpe_sym *syms, bpe_heap_item *h, uint32_t hsz, uint32_t p) {
    heap_sift_up(syms, h, p);
    heap_sift_down(syms, h, (uint32_t)syms[h[p].sym].hpos, hsz);
}

static void heap_put(bpe_sym *syms, bpe_heap_item *h, uint32_t *hsz, uint32_t sym, uint32_t rank) {
    int32_t hp = syms[sym].hpos;
    if (hp >= 0) {
        h[hp].rank = rank; heap_fix(syms, h, *hsz, (uint32_t)hp);
    } else {
        uint32_t p = (*hsz)++;
        h[p] = (bpe_heap_item){rank, sym}; syms[sym].hpos = (int32_t)p;
        heap_sift_up(syms, h, p);
    }
}

static void heap_del(bpe_sym *syms, bpe_heap_item *h, uint32_t *hsz, uint32_t sym) {
    int32_t hp = syms[sym].hpos;
    if (hp < 0) return;
    uint32_t last = --(*hsz), p = (uint32_t)hp;
    if (p != last) heap_swap(syms, h, p, last);
    syms[sym].hpos = -1;
    if (p < *hsz) heap_fix(syms, h, *hsz, p);
}

AMPK_TOK_MINSIZE
static void bpe_refresh(const ampk_tok_info *tok, bpe_sym *syms, bpe_heap_item *h, uint32_t *hsz, int32_t a) {
    if (a < 0) return;
    int32_t b = syms[a].next, dst = 0; uint32_t rk = 0u;
    if (b >= 0 && find_merge(tok, syms[a].tok, syms[b].tok, &dst, &rk)) heap_put(syms, h, hsz, (uint32_t)a, rk);
    else heap_del(syms, h, hsz, (uint32_t)a);
}

/* Radix key for ordinary token ID at byte depth d: 0 = end-of-token, 1..256 = byte + 1. */
AMPK_TOK_MINSIZE
static __attribute__((noinline)) uint32_t tok_radix_key(const uint8_t *tab, const uint8_t *blob,
                                                        uint32_t id, uint32_t d) {
    const uint8_t *e = tok_ent(tab, id);
    return (d < ampk_le32(e + 4u)) ? ((uint32_t)blob[ampk_le32(e) + d] + 1u) : 0u;
}

typedef struct { uint32_t lo, hi, d; } tok_rs_frame;

/* Build immutable sorted ordinary-token index in Region 1 (4*vocab B max 1 MiB) using in-place
 * binary-midpoint MSD radix partitioning: O(total key bytes + V) deterministic worst-case time,
 * zero extra allocation, bounded stack depth <= floor(log2(V)) + 1 <= 19 for V <= 262,144, and
 * single-pass O(D) min-ID placement at duplicate-byte runs so lower-bound lookup returns lowest ID. */
AMPK_TOK_MINSIZE
void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz) {
    if (!tok) return;
    tok->vocab_idx = NULL; tok->vocab_idx_len = 0u;
    if (!buf || tok->family != 1u || tok->merges == 0u || tok->vocab == 0u) return;
    uint64_t need = ampk_tok_vocab_idx_bytes(AMPK_ARCH_LLAMA, tok->vocab, tok->merges);
    if (need == 0u || buf_sz < need) return;
    uint32_t *arr = (uint32_t *)(void *)buf, n = 0u;
    const uint8_t *tab = tok->sec + tok->tok_tab_off, *blob = tok->sec + tok->blob_off;
    for (uint32_t id = 0u; id < tok->vocab; id++)
        if (ampk_le32(tok_ent(tab, id) + 8u) == 0u) arr[n++] = id;
    tok_rs_frame stk[32];
    uint32_t sp = 0u, lo = 0u, hi = n, d = 0u;
    for (;;) {
        while (hi - lo > 1u) {
            uint32_t min_k = tok_radix_key(tab, blob, arr[lo], d), max_k = min_k;
            for (uint32_t i = lo + 1u; i < hi; i++) {
                uint32_t k = tok_radix_key(tab, blob, arr[i], d);
                if (k < min_k) min_k = k;
                if (k > max_k) max_k = k;
            }
            if (min_k == max_k) {
                if (min_k == 0u) {
                    uint32_t best = lo;
                    for (uint32_t i = lo + 1u; i < hi; i++)
                        if (arr[i] < arr[best]) best = i;
                    uint32_t tmp = arr[lo]; arr[lo] = arr[best]; arr[best] = tmp;
                    break;
                }
                d++;
                continue;
            }
            uint32_t mid = min_k + ((max_k - min_k) >> 1), i = lo, j = hi;
            while (i < j) {
                if (tok_radix_key(tab, blob, arr[i], d) <= mid) i++;
                else { j--; uint32_t tmp = arr[i]; arr[i] = arr[j]; arr[j] = tmp; }
            }
            /* Defer the larger half on stk[] and continue on the smaller half so active length halves
             * on every push (sp <= floor(log2(n)) <= 31 for all uint32_t n). */
            uint32_t lsz = i - lo, rsz = hi - i;
            if (lsz >= rsz) {
                if (lsz > 1u) stk[sp++] = (tok_rs_frame){lo, i, d};
                lo = i;
            } else {
                if (rsz > 1u) stk[sp++] = (tok_rs_frame){i, hi, d};
                hi = i;
            }
        }
        if (sp == 0u) break;
        lo = stk[--sp].lo; hi = stk[sp].hi; d = stk[sp].d;
    }
    tok->vocab_idx = arr; tok->vocab_idx_len = n;
}

/* O(log V) lower-bound binary search for whole piece in ordinary vocabulary (returns lowest matching ID). */
AMPK_TOK_MINSIZE
static int32_t find_whole_vocab_tok(const ampk_tok_info *tok, const uint8_t *p, size_t n) {
    if (!tok->vocab_idx || tok->vocab_idx_len == 0u || n > 256u) return -1;
    const uint8_t *tab = tok->sec + tok->tok_tab_off, *blob = tok->sec + tok->blob_off;
    uint32_t lo = 0u, hi = tok->vocab_idx_len;
    while (lo < hi) {
        uint32_t mid = lo + ((hi - lo) >> 1);
        if (tok_cmp_bytes(tab, blob, tok->vocab_idx[mid], p, (uint32_t)n) < 0) lo = mid + 1u;
        else hi = mid;
    }
    if (lo >= tok->vocab_idx_len) return -1;
    uint32_t id = tok->vocab_idx[lo];
    return tok_cmp_bytes(tab, blob, id, p, (uint32_t)n) == 0 ? (int32_t)id : -1;
}

static inline int emit_tok(int32_t *out, int32_t cap, int32_t *out_cnt, int32_t id) {
    if (*out_cnt >= cap) return AMPK_ERR_ARG;
    if (out) out[*out_cnt] = id;
    (*out_cnt)++;
    return AMPK_OK;
}

static int encode_bpe_piece(const ampk_tok_info *tok, uint8_t *scratch, const uint8_t *piece, size_t plen,
                            int32_t *out, int32_t cap, int32_t *out_cnt) {
    if (plen == 0u) return AMPK_OK;
    if (tok->family == 1u && tok->vocab_idx && plen <= 256u) {
        int32_t hit = find_whole_vocab_tok(tok, piece, plen);
        if (hit >= 0) return emit_tok(out, cap, out_cnt, hit);
    }
    if (plen == 1u || tok->merges == 0u) {
        for (size_t i = 0u; i < plen; i++) {
            int32_t id = tok->byte_tok[piece[i]];
            if (id >= 0 && emit_tok(out, cap, out_cnt, id) != AMPK_OK) return AMPK_ERR_ARG;
        }
        return AMPK_OK;
    }
    bpe_sym *syms = (bpe_sym *)(void *)scratch;
    bpe_heap_item *heap = (bpe_heap_item *)(void *)(scratch + (size_t)AMPK_TOKENIZER_INPUT_CAP * sizeof(bpe_sym));
    uint32_t hsz = 0u;
    size_t sym_n = 0u;
    for (size_t i = 0u; i < plen; i++) {
        int32_t id = tok->byte_tok[piece[i]];
        if (id < 0) continue;
        syms[sym_n] = (bpe_sym){id, (sym_n == 0u) ? -1 : (int32_t)(sym_n - 1u), -1, -1};
        if (sym_n > 0u) syms[sym_n - 1u].next = (int32_t)sym_n;
        sym_n++;
    }
    if (sym_n == 0u) return AMPK_OK;
    for (size_t i = 0u; i + 1u < sym_n; i++) bpe_refresh(tok, syms, heap, &hsz, (int32_t)i);
    while (hsz > 0u) {
        uint32_t i = heap[0].sym;
        heap_del(syms, heap, &hsz, i);
        int32_t j = syms[i].next, dst = 0; uint32_t rk = 0u;
        if (j < 0) continue;
        heap_del(syms, heap, &hsz, (uint32_t)j);
        if (!find_merge(tok, syms[i].tok, syms[j].tok, &dst, &rk)) continue;
        syms[i].tok = dst;
        int32_t k = syms[j].next, p = syms[i].prev;
        syms[i].next = k;
        if (k >= 0) syms[k].prev = (int32_t)i;
        syms[j].tok = -1;
        bpe_refresh(tok, syms, heap, &hsz, p);
        bpe_refresh(tok, syms, heap, &hsz, (int32_t)i);
    }
    for (int32_t cur = 0; cur >= 0; cur = syms[cur].next)
        if (emit_tok(out, cap, out_cnt, syms[cur].tok) != AMPK_OK) return AMPK_ERR_ARG;
    return AMPK_OK;
}

AMPK_TOK_MINSIZE
static int encode_literal_span(const ampk_tok_info *tok, uint8_t *scratch, const uint8_t *s,
                               size_t start, size_t end, int32_t *out, int32_t cap, int32_t *out_cnt) {
    for (size_t pos = start; pos < end;) {
        size_t nxt = next_piece_end(tok, s, pos, end);
        if (nxt <= pos || nxt > end) nxt = pos + 1u;
        int rc = encode_bpe_piece(tok, scratch, s + pos, nxt - pos, out, cap, out_cnt);
        if (rc != AMPK_OK) return rc;
        pos = nxt;
    }
    return AMPK_OK;
}

/* Execute one tokenization pass (when out == NULL, validates count <= cap without touching caller output). */
AMPK_TOK_MINSIZE
static int tokenize_pass(const ampk_tok_info *tok, uint8_t *scratch, const uint8_t *text, size_t len,
                         int parse_sp, int32_t *out, int32_t cap, int32_t *out_cnt) {
    int32_t cnt = 0;
    int rc = AMPK_OK;
    if (!parse_sp && !tok->has_user_defined) {
        rc = encode_literal_span(tok, scratch, text, 0u, len, out, cap, &cnt);
    } else {
        size_t lit = 0u, pos = 0u;
        while (pos < len) {
            int32_t sp_tok = -1; size_t sp_len = 0u;
            if (!trie_longest_match(tok, text, pos, len, parse_sp, &sp_tok, &sp_len)) { pos++; continue; }
            if (pos > lit) {
                rc = encode_literal_span(tok, scratch, text, lit, pos, out, cap, &cnt);
                if (rc != AMPK_OK) return rc;
            }
            if (emit_tok(out, cap, &cnt, sp_tok) != AMPK_OK) return AMPK_ERR_ARG;
            pos += sp_len;
            lit = pos;
        }
        if (len > lit) rc = encode_literal_span(tok, scratch, text, lit, len, out, cap, &cnt);
    }
    if (rc == AMPK_OK) *out_cnt = cnt;
    return rc;
}

AMPK_TOK_MINSIZE
int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags,
                  int32_t *out, int32_t cap, int32_t *out_n, ampk_err *e) {
    if (!m || !out_n) return tok_err(e, AMPK_ERR_ARG, "null model or out_n");
    if ((flags & ~AMPK_TOK_PARSE_SPECIAL) != 0u) return tok_err(e, AMPK_ERR_ARG, "unknown tokenize flags");
    if (len > 0u && !text) return tok_err(e, AMPK_ERR_ARG, "null text");
    if (cap < 0 || (cap > 0 && !out)) return tok_err(e, AMPK_ERR_ARG, "invalid output buffer");
    if (!m->has_tok || m->tok.family == 4u || m->tok.family == 0u || m->tok.family > 3u || m->tok.ranges == 0u)
        return tok_err(e, AMPK_ERR_UNSUPPORTED, "model lacks an encoding tokenizer");
    if (len > AMPK_TOKENIZER_INPUT_CAP) return tok_err(e, AMPK_ERR_ARG, "tokenize input exceeds 65536 bytes");
    if (len > 0u && cap > 0) {
        if ((size_t)cap > SIZE_MAX / sizeof(int32_t) || (size_t)cap > UINTPTR_MAX / sizeof(int32_t))
            return tok_err(e, AMPK_ERR_ARG, "tokenize output capacity overflow");
        uintptr_t ts = (uintptr_t)text, te = ts + len;
        uintptr_t os = (uintptr_t)out, oe = os + (size_t)cap * sizeof(int32_t);
        if (te < ts || oe < os || (ts < oe && os < te))
            return tok_err(e, AMPK_ERR_ARG, "tokenize text and out buffers overlap");
    }
    uint8_t *scratch = m->role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH];
    if (!scratch || m->role_size[AMPK_ROLE_TOKENIZER_SCRATCH] < AMPK_TOKENIZER_SCRATCH_BYTES)
        return tok_err(e, AMPK_ERR_BACKEND, "tokenizer scratch unavailable");
    if (len == 0u) { *out_n = 0; return AMPK_OK; }
    int parse_sp = ((flags & AMPK_TOK_PARSE_SPECIAL) != 0u) && (m->tok.specials > 0u);
    int32_t cnt = 0;
    /* Section 7.2: output parameters are written only on success. When cap < len (so overflow is possible),
     * verify count <= cap in a dry-run pass before writing any byte of out[]. */
    if ((size_t)cap < len) {
        int drc = tokenize_pass(&m->tok, scratch, text, len, parse_sp, NULL, cap, &cnt);
        if (drc != AMPK_OK) return tok_err(e, drc, "tokenize output buffer too small");
    }
    int rc = tokenize_pass(&m->tok, scratch, text, len, parse_sp, out, cap, &cnt);
    if (rc != AMPK_OK) return tok_err(e, rc, "tokenize output buffer too small");
    *out_n = cnt;
    return AMPK_OK;
}
