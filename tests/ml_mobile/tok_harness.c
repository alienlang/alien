/* Freestanding + hosted + wasm32 tokenizer differential & stress harness for test_tokenizer.aln
 * (docs/ALIEN-ML-MOBILE-DESIGN.md, Sections 7.2, 7.8 and 10.2). Uses harness_io.h (zero libc)
 * so the identical harness runs natively (Clang/GCC, UBSan-trap, --wrap zero-alloc), freestanding
 * on AArch64 under qemu-aarch64, and on wasm32 under Node and Bun. */
#include "ampk_rt_internal.h"
#include "harness_io.h"

#if defined(AMPK_HAVE_INTERPOSE)
void ampk_interpose_arm(int on);
uint64_t ampk_interpose_total(uint64_t *out_alloc, uint64_t *out_map, uint64_t *out_thread);
#endif

static uint8_t g_meta[AMPK_META_PREFIX_BYTES];
static uint8_t g_rank_bmp[16384u];
static ampk_trie_node g_trie[32768u];
static uint32_t g_vocab_idx[8192u];
static _Alignas(16) uint8_t g_scratch[AMPK_TOKENIZER_SCRATCH_BYTES];
static int32_t g_out[AMPK_TOKENIZER_INPUT_CAP];
static uint8_t g_big[AMPK_TOKENIZER_INPUT_CAP + 2u];

static uint32_t rd32(const uint8_t *p, size_t *off, size_t n, int *ok) {
    if (*off + 4u > n) { *ok = 0; return 0u; }
    uint32_t v = ampk_le32(p + *off);
    *off += 4u;
    return v;
}

static int setup_model(ampk_model *m, uint32_t fam, uint32_t vocab, uint32_t merges, uint32_t sp_bytes,
                       const uint8_t *tok_sec, uint32_t tok_len, int expect_valid) {
    AMPK_MEMSET(m, 0, sizeof(*m));
    AMPK_MEMSET(g_meta, 0, sizeof(g_meta));
    uint32_t kind = (fam == 4u) ? AMPK_KIND_WHISPER : AMPK_KIND_TEXT;
    uint32_t arch = (fam == 1u) ? AMPK_ARCH_LLAMA : (fam == 2u) ? AMPK_ARCH_QWEN2
                    : (fam == 3u) ? AMPK_ARCH_SMOLLM2 : AMPK_ARCH_WHISPER;
    ampk_store_u32(g_meta + AMPK_M_MODEL_KIND, kind);
    ampk_store_u32(g_meta + AMPK_M_ARCH, arch);
    ampk_store_u32(g_meta + AMPK_M_VOCAB, vocab);
    ampk_store_u32(g_meta + AMPK_M_MERGES, merges);
    ampk_store_u32(g_meta + AMPK_M_SPECIAL_BYTES, sp_bytes);
    m->pi.meta = g_meta;
    ampk_err err = {0, NULL};
    int rc = ampk_validate_tokenizer(&m->pi, tok_sec, tok_len, g_rank_bmp, sizeof(g_rank_bmp),
                                     (uint8_t *)(void *)g_trie, sizeof(g_trie), &m->tok, &err);
    if (!expect_valid) {
        if (rc == AMPK_OK) {
            hx_puts(2, "[FAIL] tok_harness invalid tokenizer unexpectedly passed validation\n");
            return 0;
        }
        return 1;
    }
    if (rc != AMPK_OK) {
        hx_puts(2, "[FAIL] tok_harness validate_tokenizer failed: ");
        hx_puts(2, err.message ? err.message : "");
        hx_puts(2, "\n");
        return 0;
    }
    ampk_tok_build_vocab_idx(&m->tok, (uint8_t *)(void *)g_vocab_idx, sizeof(g_vocab_idx));
    if (fam == 1u && merges > 0u && !m->tok.vocab_idx) {
        hx_puts(2, "[FAIL] tok_harness Family 1 vocab_idx not built (increase g_vocab_idx)\n");
        return 0;
    }
    m->has_tok = 1u;
    m->role_ptr[AMPK_ROLE_TOKENIZER_SCRATCH] = g_scratch;
    m->role_size[AMPK_ROLE_TOKENIZER_SCRATCH] = sizeof(g_scratch);
    return 1;
}

static int check_roundtrip(const ampk_model *m, const uint8_t *text, size_t tlen,
                           const int32_t *toks, int32_t ntok) {
    size_t pos = 0u;
    for (int32_t i = 0; i < ntok; i++) {
        const uint8_t *b = NULL;
        size_t bl = 0u;
        if (ampk_token_bytes(m, toks[i], &b, &bl) != AMPK_OK) return 0;
        if (pos + bl > tlen) return 0;
        for (size_t j = 0; j < bl; j++) {
            if (b[j] != text[pos + j]) return 0;
        }
        pos += bl;
    }
    return pos == tlen;
}

/* Worst-case 65,536-byte single-piece BPE stress (checking exact merged IDs), 65,537-byte rejection
 * with unchanged outputs, and exact post-error special-token trie immutability (Sections 7.2 & 7.8). */
static int run_stress_64k(ampk_model *m) {
    for (size_t i = 0; i < AMPK_TOKENIZER_INPUT_CAP + 1u; i++) g_big[i] = (uint8_t)'a';
    int32_t n = -777;
    g_out[0] = 0x12345678;
    ampk_err err = {0, NULL};
    if (ampk_tokenize(m, g_big, AMPK_TOKENIZER_INPUT_CAP + 1u, 0u, g_out, AMPK_TOKENIZER_INPUT_CAP, &n, &err) !=
            AMPK_ERR_ARG || n != -777 || g_out[0] != 0x12345678) {
        hx_puts(2, "[FAIL] tok_harness 65537-byte rejection or output-unchanged invariant failed\n");
        return 0;
    }
    /* "a" * 65536 with binary-tree merges a->a2->a4->a8->a16 (id 259) MUST yield exact 4096 x 259. */
    if (ampk_tokenize(m, g_big, AMPK_TOKENIZER_INPUT_CAP, 0u, g_out, AMPK_TOKENIZER_INPUT_CAP, &n, &err) != AMPK_OK ||
        n != 4096) {
        hx_puts(2, "[FAIL] tok_harness 65536-byte a-repeat failed\n");
        return 0;
    }
    for (int32_t i = 0; i < n; i++) {
        if (g_out[i] != 259) { hx_puts(2, "[FAIL] tok_harness 65536-byte a-repeat id mismatch\n"); return 0; }
    }
    /* Alternating "ab" * 32768 with a+b->260, ab+ab->261 MUST yield exact 16384 x 261. */
    for (size_t i = 0; i < AMPK_TOKENIZER_INPUT_CAP; i++) g_big[i] = (uint8_t)((i & 1u) ? 'b' : 'a');
    if (ampk_tokenize(m, g_big, AMPK_TOKENIZER_INPUT_CAP, 0u, g_out, AMPK_TOKENIZER_INPUT_CAP, &n, &err) != AMPK_OK ||
        n != 16384) {
        hx_puts(2, "[FAIL] tok_harness 65536-byte ab-repeat failed\n");
        return 0;
    }
    for (int32_t i = 0; i < n; i++) {
        if (g_out[i] != 261) { hx_puts(2, "[FAIL] tok_harness 65536-byte ab-repeat id mismatch\n"); return 0; }
    }
    /* Tight-cap overflow on multi-piece "a!b" (cap=2 < 3) must NOT write g_out[0..1] or *out_n! */
    static const uint8_t tight[] = "a!b";
    g_out[0] = 0x55AA1122; g_out[1] = 0x33445566; n = -888;
    if (ampk_tokenize(m, tight, 3u, 0u, g_out, 2, &n, &err) != AMPK_ERR_ARG ||
        n != -888 || g_out[0] != 0x55AA1122 || g_out[1] != 0x33445566) {
        hx_puts(2, "[FAIL] tok_harness tight-cap error mutated caller output\n");
        return 0;
    }
    /* Overlapping text and out buffers ("1aa" inside int32_t ov[2]) must fail closed untouched! */
    int32_t ov[2] = {0, 0x11223344};
    uint8_t *ov_b = (uint8_t *)(void *)ov;
    ov_b[0] = (uint8_t)'1'; ov_b[1] = (uint8_t)'a'; ov_b[2] = (uint8_t)'a'; ov_b[3] = 0u;
    int32_t ov0_save = ov[0];
    n = -555;
    if (ampk_tokenize(m, ov_b, 3u, 0u, ov, 2, &n, &err) != AMPK_ERR_ARG ||
        n != -555 || ov[0] != ov0_save || ov[1] != 0x11223344) {
        hx_puts(2, "[FAIL] tok_harness overlapping text/out not rejected cleanly\n");
        return 0;
    }
    /* Post-error special-token probe MUST return exact [273 (<|begin_of_text|>), 'h', 'i']. */
    static const uint8_t sp_probe[] = "<|begin_of_text|>hi";
    if (ampk_tokenize(m, sp_probe, 19u, AMPK_TOK_PARSE_SPECIAL, g_out, 64, &n, &err) != AMPK_OK ||
        n != 3 || g_out[0] != 273 || g_out[1] != 'h' || g_out[2] != 'i') {
        hx_puts(2, "[FAIL] tok_harness post-error trie immutability failed\n");
        return 0;
    }
    return 1;
}

int harness_run(char *buf, size_t len, const char *tier_name, int hostile) {
    (void)tier_name; (void)hostile;
    const uint8_t *p = (const uint8_t *)buf;
    size_t off = 0u;
    int ok = 1;
    uint32_t magic = rd32(p, &off, len, &ok);
    uint32_t n_models = rd32(p, &off, len, &ok);
    if (!ok || magic != 0x544F4B31u || n_models == 0u) {
        hx_puts(2, "[FAIL] tok_harness bad fixture header\n");
        return 2;
    }
#if defined(AMPK_HAVE_INTERPOSE)
    ampk_interpose_arm(1);
#endif
    uint32_t total_cases = 0u;
    int stress_done = 0;
    for (uint32_t mi = 0u; mi < n_models; mi++) {
        uint32_t fam = rd32(p, &off, len, &ok);
        uint32_t vocab = rd32(p, &off, len, &ok);
        uint32_t merges = rd32(p, &off, len, &ok);
        uint32_t sp_bytes = rd32(p, &off, len, &ok);
        uint32_t tok_len = rd32(p, &off, len, &ok);
        uint32_t n_cases = rd32(p, &off, len, &ok);
        if (!ok || off + tok_len > len) { hx_puts(2, "[FAIL] tok_harness truncated model\n"); return 2; }
        const uint8_t *tok_sec = p + off;
        off += tok_len;
        ampk_model m;
        /* n_cases == 0xFFFFFFFFu marks a negative tokenizer-validation fixture (must fail validate). */
        int expect_valid = (n_cases != 0xFFFFFFFFu);
        if (!setup_model(&m, fam, vocab, merges, sp_bytes, tok_sec, tok_len, expect_valid)) return 1;
        if (!expect_valid) continue;
        for (uint32_t ci = 0u; ci < n_cases; ci++) {
            uint32_t flags = rd32(p, &off, len, &ok);
            uint32_t tlen = rd32(p, &off, len, &ok);
            uint32_t cap = rd32(p, &off, len, &ok);
            uint32_t want_rc = rd32(p, &off, len, &ok);
            uint32_t want_n = rd32(p, &off, len, &ok);
            if (!ok || off + tlen + 4ull * want_n > len || cap > AMPK_TOKENIZER_INPUT_CAP) {
                hx_puts(2, "[FAIL] tok_harness truncated case\n");
                return 2;
            }
            const uint8_t *text = p + off;
            off += tlen;
            const uint8_t *want_p = p + off;
            off += 4ull * want_n;
            int32_t got_n = -999;
            if (cap > 0u) g_out[0] = 0x41424344;
            ampk_err err = {0, NULL};
            int rc = ampk_tokenize(&m, tlen > 0u ? text : NULL, tlen, flags,
                                   cap > 0u ? g_out : NULL, (int32_t)cap, &got_n, &err);
            if ((uint32_t)rc != want_rc) {
                hx_puts(2, "[FAIL] tok_harness model "); hx_put_dec(2, mi);
                hx_puts(2, " case "); hx_put_dec(2, ci);
                hx_puts(2, " rc mismatch\n");
                return 1;
            }
            if (rc != AMPK_OK) {
                if (got_n != -999 || (cap > 0u && g_out[0] != 0x41424344)) {
                    hx_puts(2, "[FAIL] tok_harness error case mutated output\n");
                    return 1;
                }
            } else {
                if ((uint32_t)got_n != want_n) { hx_puts(2, "[FAIL] tok_harness count mismatch\n"); return 1; }
                for (uint32_t k = 0u; k < want_n; k++) {
                    int32_t w = (int32_t)ampk_le32(want_p + 4ull * k);
                    if (g_out[k] != w) { hx_puts(2, "[FAIL] tok_harness tok mismatch\n"); return 1; }
                }
                if (!check_roundtrip(&m, text, tlen, g_out, got_n)) {
                    hx_puts(2, "[FAIL] tok_harness roundtrip failed\n");
                    return 1;
                }
            }
            total_cases++;
        }
        if (mi == 0u && !stress_done) {
            if (!run_stress_64k(&m)) return 1;
            stress_done = 1;
        }
    }
    if (off != len) { hx_puts(2, "[FAIL] tok_harness trailing bytes\n"); return 2; }
#if defined(AMPK_HAVE_INTERPOSE)
    ampk_interpose_arm(0);
    uint64_t na = 0, nm = 0, nt = 0;
    if (ampk_interpose_total(&na, &nm, &nt) != 0) {
        hx_puts(2, "[FAIL] tok_harness non-zero hot allocations\n");
        return 1;
    }
    hx_puts(1, "[PASS] tok_harness zero-alloc: ");
#else
    hx_puts(1, "[PASS] tok_harness: ");
#endif
    hx_put_dec(1, n_models); hx_puts(1, " models, ");
    hx_put_dec(1, total_cases); hx_puts(1, " cases + 64 KiB BPE stress bit-exact with ref_tok.aln\n");
    return 0;
}

int hx_main(int argc, char **argv) {
    if (argc != 2) { hx_puts(2, "usage: tok_harness FIXTURE_BIN\n"); return 2; }
    char *buf = NULL;
    long n = hx_read_file(argv[1], &buf);
    if (n <= 0 || !buf) { hx_puts(2, "[FAIL] cannot read fixture\n"); return 2; }
    return harness_run(buf, (size_t)n, "scalar", 0);
}
