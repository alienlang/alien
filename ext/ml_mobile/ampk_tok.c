/* AMPK tokenizer validation, Region-1 special-token trie, Family 1/2/3 Unicode pre-tokenizers, bounded-heap BPE & decode (Sections 7.1, 7.8, A.8). Cold (-Os). */
#include "ampk_rt_internal.h"
#if defined(__clang__)
#pragma clang attribute push (__attribute__((minsize)), apply_to = function)
#endif
static __attribute__((noinline)) int tok_err(ampk_err *e, int code, const char *msg) { return ampk_set_err(e, code, msg); }
#define tok_fmt(e, m) tok_err((e), AMPK_ERR_FORMAT, (m))
#define tok_arg(e, m) tok_err((e), AMPK_ERR_ARG, (m))
typedef struct { int32_t tok, prev, next, hpos; } bpe_sym;
/* Unsigned order is rank first, then original byte order. */
typedef uint64_t bpe_heap_item;
typedef struct { uint32_t lo, hi, d; } tok_rs_frame;
_Static_assert(sizeof(ampk_trie_node) == 16u && sizeof(bpe_sym) == 16u && sizeof(bpe_heap_item) == 8u &&
               (uint64_t)AMPK_TOKENIZER_INPUT_CAP * (sizeof(bpe_sym) + sizeof(bpe_heap_item)) == AMPK_TOKENIZER_SCRATCH_BYTES, "tokenizer layout mismatch");

static inline const uint8_t *tok_ent(const uint8_t *tab, uint32_t id) { return tab + 12ull * id; }
static inline void u32_swap(uint32_t *a, uint32_t *b) { uint32_t t = *a; *a = *b; *b = t; }
static inline int bytes_cmp(const uint8_t *a, uint32_t na, const uint8_t *b, uint32_t nb) {
    uint32_t m = na < nb ? na : nb;
    for (uint32_t i = 0; i < m; i++) if (a[i] != b[i]) return a[i] < b[i] ? -1 : 1;
    return na < nb ? -1 : (na > nb ? 1 : 0);
}
static inline int tok_cmp_bytes(const uint8_t *tab, const uint8_t *blob, uint32_t id, const uint8_t *p, uint32_t n) {
    const uint8_t *te = tok_ent(tab, id); return bytes_cmp(blob + ampk_le32(te), ampk_le32(te + 4u), p, n);
}
static inline uint8_t sp_byte(const uint8_t *tab, const uint8_t *sp_idx, const uint8_t *blob, uint32_t i, uint32_t d) {
    return blob[ampk_le32(tok_ent(tab, ampk_le32(sp_idx + 4ull * i))) + d];
}
/* Build immutable BFS sorted-children trie from strictly-sorted special_index in Region 1. */
static int build_special_trie(const uint8_t *sec, uint64_t tok_off, uint64_t sp_idx_off, uint64_t blob_off, uint32_t specials,
                              uint32_t sp_bytes, uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e) {
    if (!specials) { out->trie = NULL; out->trie_nodes = 0u; return AMPK_OK; }
    uint64_t max_nodes = (uint64_t)sp_bytes + 1ull;
    if (!trie_mem || trie_size < 16ull * max_nodes) return tok_fmt(e, "trie memory too small");
    ampk_trie_node *nodes = (ampk_trie_node *)(void *)trie_mem; uint32_t n_nodes = 1u;
    const uint8_t *tab = sec + tok_off, *sp_idx = sec + sp_idx_off, *blob = sec + blob_off;
    nodes[0] = (ampk_trie_node){0u, specials, -1, 0u, 0u, {0u, 0u}};
    for (uint32_t q = 0u; q < n_nodes; q++) {
        uint32_t lo = nodes[q].first_child, hi = nodes[q].child_count, depth = (uint32_t)nodes[q].pad[0] | ((uint32_t)nodes[q].pad[1] << 8);
        nodes[q].pad[0] = nodes[q].pad[1] = 0u;
        if (lo < hi) {
            uint32_t sid0 = ampk_le32(sp_idx + 4ull * lo); const uint8_t *te0 = tok_ent(tab, sid0);
            if (ampk_le32(te0 + 4u) == depth) { nodes[q].token_id = (int32_t)sid0; nodes[q].tok_flags = (uint8_t)ampk_le32(te0 + 8u); lo++; }
        }
        uint32_t first_c = n_nodes, cnt = 0u;
        for (; lo < hi; cnt++) {
            uint8_t ch = sp_byte(tab, sp_idx, blob, lo, depth); uint32_t r = lo + 1u, nd = depth + 1u;
            while (r < hi && sp_byte(tab, sp_idx, blob, r, depth) == ch) r++;
            if ((uint64_t)n_nodes >= max_nodes) return tok_fmt(e, "trie overflow");
            nodes[n_nodes++] = (ampk_trie_node){lo, r, -1, ch, 0u, {(uint8_t)(nd & 0xFFu), (uint8_t)(nd >> 8)}}; lo = r;
        }
        nodes[q].first_child = first_c; nodes[q].child_count = cnt;
    }
    out->trie = nodes; out->trie_nodes = n_nodes; return AMPK_OK;
}
static int validate_merges(const uint8_t *sec, uint64_t tok_off, uint64_t merge_off, uint64_t blob_off, uint32_t vocab, uint32_t merges, uint8_t *rank_bmp, uint64_t rank_bmp_size, ampk_err *e) {
    if (!merges) return AMPK_OK;
    uint64_t bmp_bytes = ((uint64_t)merges + 7u) / 8u, prev_key = 0u;
    if (!rank_bmp || rank_bmp_size < bmp_bytes) return tok_fmt(e, "rank bitmap too small");
    AMPK_MEMSET(rank_bmp, 0, (size_t)bmp_bytes); const uint8_t *tab = sec + tok_off, *blob = sec + blob_off;
    for (uint32_t i = 0; i < merges; i++) {
        const uint8_t *me = sec + merge_off + 16ull * i;
        uint32_t l = ampk_le32(me), r = ampk_le32(me + 4u), dst = ampk_le32(me + 8u), rk = ampk_le32(me + 12u);
        if (l >= vocab || r >= vocab || dst >= vocab || rk >= merges) return tok_fmt(e, "merge entry out of range");
        uint64_t key = ((uint64_t)l << 32) | r; if (i > 0u && key <= prev_key) return tok_fmt(e, "merge table not strictly sorted");
        prev_key = key; if ((rank_bmp[rk >> 3] >> (rk & 7u)) & 1u) return tok_fmt(e, "duplicate merge rank");
        rank_bmp[rk >> 3] |= (uint8_t)(1u << (rk & 7u));
        const uint8_t *tl = tok_ent(tab, l), *tr = tok_ent(tab, r), *td = tok_ent(tab, dst);
        if (ampk_le32(tl + 8u) | ampk_le32(tr + 8u) | ampk_le32(td + 8u)) return tok_fmt(e, "merge references special token");
        uint32_t ll = ampk_le32(tl + 4u), rl = ampk_le32(tr + 4u), dl = ampk_le32(td + 4u);
        if (!ll || !rl || dl != ll + rl) return tok_fmt(e, "merge length mismatch");
        const uint8_t *bl = blob + ampk_le32(tl), *br = blob + ampk_le32(tr), *bd = blob + ampk_le32(td);
        if (bytes_cmp(bd, ll, bl, ll) != 0 || bytes_cmp(bd + ll, rl, br, rl) != 0) return tok_fmt(e, "merge concat mismatch");
    }
    return AMPK_OK;
}
int ampk_validate_tokenizer(const ampk_prefix_info *pi, const uint8_t *sec, uint64_t sec_size, uint8_t *rank_bmp, uint64_t rank_bmp_size,
                            uint8_t *trie_mem, uint64_t trie_size, ampk_tok_info *out, ampk_err *e) {
    if (sec_size < 32u) return tok_fmt(e, "tokenizer section truncated");
    uint32_t fam = ampk_le32(sec), vocab = ampk_le32(sec + 4u), merges = ampk_le32(sec + 8u), ranges = ampk_le32(sec + 12u);
    uint32_t blob_bytes = ampk_le32(sec + 16u), specials = ampk_le32(sec + 20u), sp_bytes = ampk_le32(sec + 24u), res = ampk_le32(sec + 28u);
    uint32_t kind = ampk_meta32(pi, AMPK_M_MODEL_KIND), arch = ampk_meta32(pi, AMPK_M_ARCH);
    if (res || vocab != ampk_meta32(pi, AMPK_M_VOCAB) || merges != ampk_meta32(pi, AMPK_M_MERGES) ||
        sp_bytes != ampk_meta32(pi, AMPK_M_SPECIAL_BYTES) || specials > 1024u) return tok_fmt(e, "tokenizer header mismatch");
    if (kind == AMPK_KIND_TEXT) {
        uint32_t wf = (arch == AMPK_ARCH_LLAMA) ? 1u : (arch == AMPK_ARCH_QWEN2 || arch == AMPK_ARCH_QWEN3) ? 2u : (arch == AMPK_ARCH_SMOLLM2) ? 3u : 0u;
        if (!wf || fam != wf) return tok_fmt(e, "tokenizer family mismatch");
    } else if (kind == AMPK_KIND_WHISPER) { if (fam != 4u || merges || ranges) return tok_fmt(e, "bad whisper tokenizer"); }
    else return tok_fmt(e, "tokenizer forbidden for this model kind");
    uint64_t tok_off = 32u, sp_idx_off = tok_off + 12ull * vocab, merge_off = sp_idx_off + 4ull * specials, range_off = merge_off + 16ull * merges, blob_off = range_off + 12ull * ranges;
    if (sec_size != blob_off + blob_bytes) return tok_fmt(e, "tokenizer exact length mismatch");
    const uint8_t *tab = sec + tok_off, *blob = sec + blob_off, *prev_sp = NULL;
    uint32_t sp_cnt = 0u, ud_cnt = 0u, prev_sp_len = 0u, prev_last = 0u; uint64_t sp_sum = 0u; int rc;
    for (uint32_t b = 0; b < 256u; b++) out->byte_tok[b] = -1;
    for (uint32_t i = 0; i < vocab; i++) {
        const uint8_t *te = tok_ent(tab, i); uint32_t toff = ampk_le32(te), tlen = ampk_le32(te + 4u), tfl = ampk_le32(te + 8u);
        if (tfl > 2u || tlen > 256u || toff > blob_bytes || tlen > blob_bytes - toff) return tok_fmt(e, "bad token entry");
        if (tlen == 1u && !tfl && out->byte_tok[blob[toff]] < 0) out->byte_tok[blob[toff]] = (int32_t)i;
        if (tfl >= 1u) { if (!tlen) return tok_fmt(e, "empty special token"); sp_cnt++; sp_sum += tlen; if (tfl == 2u) ud_cnt++; }
    }
    if (sp_cnt != specials || sp_sum != sp_bytes) return tok_fmt(e, "special count/bytes mismatch");
    if (fam >= 1u && fam <= 3u) {
        if (fam == 3u && out->byte_tok[(uint8_t)'\n'] < 0) return tok_fmt(e, "missing single-byte token");
        for (uint32_t b = (fam == 3u ? 0x20u : 0u), hi_b = (fam == 3u ? 0x7Fu : 256u); b < hi_b; b++) if (out->byte_tok[b] < 0) return tok_fmt(e, "missing single-byte token");
    }
    for (uint32_t i = 0; i < specials; i++) {
        uint32_t sid = ampk_le32(sec + sp_idx_off + 4ull * i); if (sid >= vocab) return tok_fmt(e, "special index out of range");
        const uint8_t *te = tok_ent(tab, sid), *sp = blob + ampk_le32(te); uint32_t sfl = ampk_le32(te + 8u), slen = ampk_le32(te + 4u);
        if (sfl != 1u && sfl != 2u) return tok_fmt(e, "special index non-special");
        if (prev_sp && bytes_cmp(prev_sp, prev_sp_len, sp, slen) >= 0) return tok_fmt(e, "special index not strictly sorted");
        prev_sp = sp; prev_sp_len = slen;
    }
    if ((rc = validate_merges(sec, tok_off, merge_off, blob_off, vocab, merges, rank_bmp, rank_bmp_size, e)) != AMPK_OK) return rc;
    for (uint32_t i = 0; i < ranges; i++) {
        const uint8_t *re = sec + range_off + 12ull * i; uint32_t f = ampk_le32(re), l = ampk_le32(re + 4u), cat = ampk_le32(re + 8u);
        if (f > l || l > 0x10FFFFu || cat < 1u || cat > 3u || (i > 0u && f <= prev_last)) return tok_fmt(e, "invalid unicode range");
        prev_last = l;
    }
    if ((rc = build_special_trie(sec, tok_off, sp_idx_off, blob_off, specials, sp_bytes, trie_mem, trie_size, out, e)) != AMPK_OK) return rc;
    out->sec = sec; out->sec_size = sec_size; out->family = fam; out->vocab = vocab; out->merges = merges; out->ranges = ranges;
    out->blob_bytes = blob_bytes; out->specials = specials; out->special_bytes = sp_bytes; out->has_user_defined = ud_cnt > 0u;
    out->tok_tab_off = tok_off; out->merge_off = merge_off; out->range_off = range_off; out->blob_off = blob_off; return AMPK_OK;
}
int ampk_token_bytes(const ampk_model *m, int32_t token, const uint8_t **bytes, size_t *len) {
    if (!m || !bytes || !len) return AMPK_ERR_ARG;
    if (!m->has_tok) return AMPK_ERR_UNSUPPORTED;
    if (token < 0 || (uint32_t)token >= m->tok.vocab) return AMPK_ERR_ARG;
    const uint8_t *te = tok_ent(m->tok.sec + m->tok.tok_tab_off, (uint32_t)token);
    *bytes = m->tok.sec + m->tok.blob_off + ampk_le32(te); *len = (size_t)ampk_le32(te + 4u); return AMPK_OK;
}
/* Section 7.8. The pre-tokenizer receives only the current literal and validated Unicode ranges. */
AMPK_INTERNAL int64_t ampk_view_piece(const uint8_t *s_base, int64_t s_len, const uint8_t *r_base,
                                      int64_t r_len, int64_t family);
/* ---- Special-token trie longest-match walk & binary-search merge lookup ---- */
static int trie_longest_match(const ampk_tok_info *tok, const uint8_t *s, size_t pos, size_t end, int parse_sp, int32_t *out_tok, size_t *out_len) {
    if (!tok->trie || !tok->trie_nodes) return 0;
    const ampk_trie_node *nodes = tok->trie; uint32_t u = 0u; int32_t best_tok = -1;
    size_t best_len = 0u, limit = (end - pos < 256u) ? (end - pos) : 256u;
    for (size_t step = 0u; step < limit; step++) {
        uint8_t ch = s[pos + step]; uint32_t lo = nodes[u].first_child, hi = lo + nodes[u].child_count, found = UINT32_MAX;
        while (lo < hi) { uint32_t mid = lo + ((hi - lo) >> 1); uint8_t eb = nodes[mid].edge_byte; if (ch < eb) hi = mid; else if (ch > eb) lo = mid + 1u; else { found = mid; break; } }
        if (found == UINT32_MAX) break;
        u = found; if (nodes[u].token_id >= 0 && (parse_sp || nodes[u].tok_flags == 2u)) { best_tok = nodes[u].token_id; best_len = step + 1u; }
    }
    if (best_tok < 0) return 0;
    *out_tok = best_tok; *out_len = best_len; return 1;
}
static const uint8_t *find_merge(const ampk_tok_info *tok, uint32_t left, uint32_t right) {
    const uint8_t *base = tok->sec + tok->merge_off;
    uint64_t key = ((uint64_t)left << 32) | right;
    for (uint32_t lo = 0u, hi = tok->merges; lo < hi;) {
        uint32_t mid = lo + ((hi - lo) >> 1);
        const uint8_t *me = base + 16ull * mid;
        uint64_t mk = ((uint64_t)ampk_le32(me) << 32) | ampk_le32(me + 4u);
        if (key == mk) return me;
        if (key < mk) hi = mid;
        else lo = mid + 1u;
    }
    return NULL;
}
/* ---- Indexed min-heap for O(L log L) leftmost-first BPE inside TOKENIZER_SCRATCH ---- */
static void heap_set(bpe_sym *syms, bpe_heap_item *h, uint32_t p, uint64_t key) {
    h[p] = key;
    syms[(uint32_t)key].hpos = (int32_t)p;
}
/* Move the hole, updating each displaced symbol's inverse index only once. */
static void heap_fill(bpe_sym *syms, bpe_heap_item *h, uint32_t n, uint32_t p, uint64_t key) {
    while (p && key < h[(p - 1) / 2]) {
        heap_set(syms, h, p, h[(p - 1) / 2]);
        p = (p - 1) / 2;
    }
    while (2 * p + 1 < n) {
        uint32_t child = 2 * p + 1;
        if (child + 1 < n && h[child + 1] < h[child]) child++;
        if (key <= h[child]) break;
        heap_set(syms, h, p, h[child]);
        p = child;
    }
    heap_set(syms, h, p, key);
}
static void heap_del(bpe_sym *syms, bpe_heap_item *h, uint32_t *hsz, uint32_t sym) {
    int32_t hp = syms[sym].hpos;
    if (hp < 0) return;
    syms[sym].hpos = -1;
    uint32_t last = --(*hsz);
    if ((uint32_t)hp < last) heap_fill(syms, h, last, hp, h[last]);
}
static void bpe_refresh(const ampk_tok_info *tok, bpe_sym *syms, bpe_heap_item *h, uint32_t *hsz, int32_t a) {
    if (a < 0) return;
    int32_t b = syms[a].next;
    const uint8_t *entry = b >= 0 ? find_merge(tok, syms[a].tok, syms[b].tok) : NULL;
    if (entry) {
        uint32_t pos = syms[a].hpos < 0 ? (*hsz)++ : (uint32_t)syms[a].hpos;
        heap_fill(syms, h, *hsz, pos, ((uint64_t)ampk_le32(entry + 12u) << 32) | (uint32_t)a);
    } else heap_del(syms, h, hsz, (uint32_t)a);
}
static __attribute__((noinline)) uint32_t tok_radix_key(const uint8_t *tab, const uint8_t *blob, uint32_t id, uint32_t d) {
    const uint8_t *e = tok_ent(tab, id); return (d < ampk_le32(e + 4u)) ? ((uint32_t)blob[ampk_le32(e) + d] + 1u) : 0u;
}
/* Build sorted ordinary-token index in Region 1 via bounded-stack in-place MSD radix sort (O(key bytes + V)). */
void ampk_tok_build_vocab_idx(ampk_tok_info *tok, uint8_t *buf, uint64_t buf_sz) {
    if (!tok) return;
    tok->vocab_idx = NULL; tok->vocab_idx_len = 0u;
    if (!buf || tok->family != 1u || !tok->merges || !tok->vocab) return;
    uint64_t need = ampk_tok_vocab_idx_bytes(AMPK_ARCH_LLAMA, tok->vocab, tok->merges); if (!need || buf_sz < need) return;
    uint32_t *arr = (uint32_t *)(void *)buf, n = 0u; const uint8_t *tab = tok->sec + tok->tok_tab_off, *blob = tok->sec + tok->blob_off;
    for (uint32_t id = 0u; id < tok->vocab; id++) if (!ampk_le32(tok_ent(tab, id) + 8u)) arr[n++] = id;
    tok_rs_frame stk[32];
    for (uint32_t sp = 0u, lo = 0u, hi = n, d = 0u;;) {
        while (hi - lo > 1u) {
            uint32_t mn = tok_radix_key(tab, blob, arr[lo], d), mx = mn;
            for (uint32_t i = lo + 1u; i < hi; i++) { uint32_t k = tok_radix_key(tab, blob, arr[i], d); if (k < mn) mn = k; if (k > mx) mx = k; }
            if (mn == mx) {
                if (!mn) { uint32_t best = lo; for (uint32_t i = lo + 1u; i < hi; i++) if (arr[i] < arr[best]) best = i; u32_swap(&arr[lo], &arr[best]); break; }
                d++; continue;
            }
            uint32_t mid = mn + ((mx - mn) >> 1), i = lo, j = hi;
            while (i < j) { if (tok_radix_key(tab, blob, arr[i], d) <= mid) i++; else u32_swap(&arr[i], &arr[--j]); }
            uint32_t lsz = i - lo, rsz = hi - i; /* defer larger half -> sp <= 31 */
            if (lsz >= rsz) { if (lsz > 1u) stk[sp++] = (tok_rs_frame){lo, i, d}; lo = i; }
            else { if (rsz > 1u) stk[sp++] = (tok_rs_frame){i, hi, d}; hi = i; }
        }
        if (!sp) break;
        lo = stk[--sp].lo; hi = stk[sp].hi; d = stk[sp].d;
    }
    tok->vocab_idx = arr; tok->vocab_idx_len = n;
}
static int32_t find_whole_vocab_tok(const ampk_tok_info *tok, const uint8_t *p, size_t n) {
    if (!tok->vocab_idx || !tok->vocab_idx_len || n > 256u) return -1;
    const uint8_t *tab = tok->sec + tok->tok_tab_off, *blob = tok->sec + tok->blob_off; uint32_t lo = 0u, hi = tok->vocab_idx_len;
    while (lo < hi) { uint32_t mid = lo + ((hi - lo) >> 1); if (tok_cmp_bytes(tab, blob, tok->vocab_idx[mid], p, (uint32_t)n) < 0) lo = mid + 1u; else hi = mid; }
    return (lo < tok->vocab_idx_len && tok_cmp_bytes(tab, blob, tok->vocab_idx[lo], p, (uint32_t)n) == 0) ? (int32_t)tok->vocab_idx[lo] : -1;
}
static inline int emit_tok(int32_t *out, int32_t cap, int32_t *out_cnt, int32_t id) {
    if (*out_cnt >= cap) return AMPK_ERR_ARG;
    if (out) out[*out_cnt] = id;
    (*out_cnt)++; return AMPK_OK;
}
static int encode_bpe_piece(const ampk_tok_info *tok, uint8_t *scratch, const uint8_t *piece, size_t plen, int32_t *out, int32_t cap, int32_t *out_cnt) {
    if (!plen) return AMPK_OK;
    if (tok->family == 1u && tok->vocab_idx && plen <= 256u) { int32_t hit = find_whole_vocab_tok(tok, piece, plen); if (hit >= 0) return emit_tok(out, cap, out_cnt, hit); }
    if (plen == 1u || !tok->merges) {
        for (size_t i = 0u; i < plen; i++) { int32_t id = tok->byte_tok[piece[i]]; if (id >= 0 && emit_tok(out, cap, out_cnt, id) != AMPK_OK) return AMPK_ERR_ARG; }
        return AMPK_OK;
    }
    bpe_sym *syms = (bpe_sym *)(void *)scratch; bpe_heap_item *heap = (bpe_heap_item *)(void *)(scratch + (size_t)AMPK_TOKENIZER_INPUT_CAP * sizeof(bpe_sym));
    uint32_t hsz = 0u; size_t sym_n = 0u;
    for (size_t i = 0u; i < plen; i++) {
        int32_t id = tok->byte_tok[piece[i]]; if (id < 0) continue;
        syms[sym_n] = (bpe_sym){id, sym_n ? (int32_t)(sym_n - 1u) : -1, -1, -1}; if (sym_n > 0u) syms[sym_n - 1u].next = (int32_t)sym_n; sym_n++;
    }
    if (!sym_n) return AMPK_OK;
    for (size_t i = 0u; i + 1u < sym_n; i++) bpe_refresh(tok, syms, heap, &hsz, (int32_t)i);
    while (hsz > 0u) {
        uint32_t i = (uint32_t)heap[0];
        heap_del(syms, heap, &hsz, i);
        int32_t j = syms[i].next;
        if (j < 0) continue;
        heap_del(syms, heap, &hsz, (uint32_t)j);
        const uint8_t *entry = find_merge(tok, syms[i].tok, syms[j].tok);
        if (!entry) continue;
        syms[i].tok = (int32_t)ampk_le32(entry + 8u);
        int32_t k = syms[j].next;
        syms[i].next = k;
        if (k >= 0) syms[k].prev = (int32_t)i;
        bpe_refresh(tok, syms, heap, &hsz, syms[i].prev);
        bpe_refresh(tok, syms, heap, &hsz, (int32_t)i);
    }
    for (int32_t cur = 0; cur >= 0; cur = syms[cur].next) if (emit_tok(out, cap, out_cnt, syms[cur].tok) != AMPK_OK) return AMPK_ERR_ARG;
    return AMPK_OK;
}
static int encode_literal_span(const ampk_tok_info *tok, uint8_t *scratch, const uint8_t *s,
                               size_t start, size_t end, int32_t *out, int32_t cap, int32_t *out_cnt) {
    for (size_t pos = start, nxt; pos < end; pos = nxt) {
        int64_t n = ampk_view_piece(s + pos, end - pos, tok->sec + tok->range_off, 12ll * tok->ranges, tok->family);
        if (n <= 0 || (uint64_t)n > end - pos) return AMPK_ERR_ARG;
        nxt = pos + (size_t)n;
        int rc = encode_bpe_piece(tok, scratch, s + pos, (size_t)n, out, cap, out_cnt);
        if (rc != AMPK_OK) return rc;
    }
    return AMPK_OK;
}
static int tokenize_pass(const ampk_tok_info *tok, uint8_t *scratch, const uint8_t *text, size_t len, int parse_sp, int32_t *out, int32_t cap, int32_t *out_cnt) {
    int32_t cnt = 0; int rc = AMPK_OK;
    if (!parse_sp && !tok->has_user_defined) rc = encode_literal_span(tok, scratch, text, 0u, len, out, cap, &cnt);
    else for (size_t lit = 0u, pos = 0u;;) {
        if (pos >= len) { if (len > lit) rc = encode_literal_span(tok, scratch, text, lit, len, out, cap, &cnt); break; }
        int32_t sp_tok = -1; size_t sp_len = 0u;
        if (!trie_longest_match(tok, text, pos, len, parse_sp, &sp_tok, &sp_len)) { pos++; continue; }
        if (pos > lit && (rc = encode_literal_span(tok, scratch, text, lit, pos, out, cap, &cnt)) != AMPK_OK) return rc;
        if (emit_tok(out, cap, &cnt, sp_tok) != AMPK_OK) return AMPK_ERR_ARG;
        lit = pos += sp_len;
    }
    if (rc == AMPK_OK) *out_cnt = cnt;
    return rc;
}
int ampk_tokenize(ampk_model *m, const uint8_t *text, size_t len, uint32_t flags, int32_t *out, int32_t cap, int32_t *out_n, ampk_err *e) {
    if (!m || !out_n) return tok_arg(e, "null model or out_n");
    if ((flags & ~AMPK_TOK_PARSE_SPECIAL) != 0u) return tok_arg(e, "unknown tokenize flags");
    if (len > 0u && !text) return tok_arg(e, "null text");
    if (cap < 0 || (cap > 0 && !out)) return tok_arg(e, "invalid output buffer");
    if (!m->has_tok || !m->tok.family || m->tok.family > 3u || !m->tok.ranges) return tok_err(e, AMPK_ERR_UNSUPPORTED, "model lacks an encoding tokenizer");
    if (len > AMPK_TOKENIZER_INPUT_CAP) return tok_arg(e, "tokenize input exceeds 65536 bytes");
    if (len > 0u && cap > 0) {
        if ((size_t)cap > SIZE_MAX / sizeof(int32_t) || (size_t)cap > UINTPTR_MAX / sizeof(int32_t)) return tok_arg(e, "tokenize output capacity overflow");
        uintptr_t ts = (uintptr_t)text, te = ts + len, os = (uintptr_t)out, oe = os + (size_t)cap * sizeof(int32_t);
        if (te < ts || oe < os || (ts < oe && os < te)) return tok_arg(e, "tokenize text and out buffers overlap");
    }
    uint8_t *scratch = m->role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH];
    if (!scratch || m->role_size[AMPK_ROLE_TOKENIZER_SCRATCH] < AMPK_TOKENIZER_SCRATCH_BYTES) return tok_err(e, AMPK_ERR_BACKEND, "tokenizer scratch unavailable");
    if (!len) { *out_n = 0; return AMPK_OK; }
    int parse_sp = ((flags & AMPK_TOK_PARSE_SPECIAL) != 0u) && (m->tok.specials > 0u); int32_t cnt = 0;
    if (((size_t)cap < len && tokenize_pass(&m->tok, scratch, text, len, parse_sp, NULL, cap, &cnt) != AMPK_OK) ||
        tokenize_pass(&m->tok, scratch, text, len, parse_sp, out, cap, &cnt) != AMPK_OK) return tok_arg(e, "tokenize output buffer too small");
    *out_n = cnt; return AMPK_OK;
}
#if defined(__clang__)
#pragma clang attribute pop
#endif
