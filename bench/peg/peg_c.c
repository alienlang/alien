/* bench/peg/peg_c.c -- C11 -O3 baseline implementing the exact PBC1 Packrat PEG + Warth LR VM.
 * Clean under -Wall -Wextra -Werror and -fsanitize=address,undefined (LSan clean, 0 leaks).
 * Usage: peg_c <workload:json|arith> <fx-dir> <reps> [verify-out-path]
 */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum {
    OP_END = 0, OP_CHAR = 1, OP_LIT = 2, OP_SET = 3, OP_ANY = 4,
    OP_SPAN = 5, OP_SPAN_PLUS = 6, OP_TEST_CHAR = 7, OP_TEST_SET = 8,
    OP_PEEK_CHAR = 9, OP_PEEK_SET = 10, OP_JMP = 11, OP_CHOICE = 12,
    OP_COMMIT = 13, OP_PARTIAL_COMMIT = 14, OP_BACK_COMMIT = 15,
    OP_FAIL_TWICE = 16, OP_FAIL = 17, OP_CUT = 18, OP_CALL = 19,
    OP_MEMO_CALL = 20, OP_RETURN = 21, OP_OPEN_CAP = 22, OP_CLOSE_CAP = 23
};

#define REPLAY_BASE (-1000000001)

typedef struct {
    int32_t *code;
    uint32_t *sets;
    char **lits;
    size_t *lit_lens;
    int32_t *rule_lr;
    char **rule_names;
    char **cap_names;
    int32_t code_len, sets_len, nlits, nrules, ncaps, start_rule;
} Grammar;

typedef struct AstNode {
    const char *rule;
    int32_t start;
    int32_t end;
    int32_t nkids;
    struct AstNode **kids;
} AstNode;

typedef struct {
    int32_t rule_id;
    int32_t start;
    AstNode **kids;
    int32_t nkids;
    int32_t cap;
} Frame;

typedef struct {
    int32_t buf;
    int32_t idx;
    int32_t end;
} WalkFrame;

static void die(const char *msg) {
    fprintf(stderr, "error: %s\n", msg);
    exit(1);
}

static uint8_t *read_all(const char *path, size_t *out_len) {
    FILE *f = fopen(path, "rb");
    if (!f) die(path);
    if (fseek(f, 0, SEEK_END) != 0) die("fseek");
    long sz = ftell(f);
    if (sz < 0) die("ftell");
    rewind(f);
    uint8_t *buf = (uint8_t *)malloc((size_t)sz + 1);
    if (!buf) die("oom");
    if (sz > 0 && fread(buf, 1, (size_t)sz, f) != (size_t)sz) die("fread");
    buf[sz] = 0;
    fclose(f);
    *out_len = (size_t)sz;
    return buf;
}

static uint32_t rd_u32(const uint8_t *p, size_t *off, size_t len) {
    if (*off + 4 > len) die("truncated pbc");
    uint32_t v = (uint32_t)p[*off] | ((uint32_t)p[*off + 1] << 8) |
                 ((uint32_t)p[*off + 2] << 16) | ((uint32_t)p[*off + 3] << 24);
    *off += 4;
    return v;
}

static char *rd_str(const uint8_t *p, size_t *off, size_t len, size_t *slen) {
    uint32_t n = rd_u32(p, off, len);
    if (*off + n > len) die("truncated str");
    char *s = (char *)malloc((size_t)n + 1);
    if (!s) die("oom");
    if (n > 0) memcpy(s, p + *off, n);
    s[n] = 0;
    *off += n;
    if (slen) *slen = n;
    return s;
}

static Grammar load_grammar(const char *path) {
    size_t len = 0;
    uint8_t *raw = read_all(path, &len);
    if (len < 28 || memcmp(raw, "PBC1", 4) != 0) die("bad pbc header");
    size_t off = 4;
    Grammar g;
    memset(&g, 0, sizeof(g));
    g.code_len = (int32_t)rd_u32(raw, &off, len);
    g.sets_len = (int32_t)rd_u32(raw, &off, len);
    g.nlits = (int32_t)rd_u32(raw, &off, len);
    g.nrules = (int32_t)rd_u32(raw, &off, len);
    g.ncaps = (int32_t)rd_u32(raw, &off, len);
    g.start_rule = (int32_t)rd_u32(raw, &off, len);
    g.code = (int32_t *)malloc((size_t)(g.code_len > 0 ? g.code_len : 1) * sizeof(int32_t));
    g.sets = (uint32_t *)malloc((size_t)(g.sets_len > 0 ? g.sets_len : 1) * sizeof(uint32_t));
    g.rule_lr = (int32_t *)malloc((size_t)(g.nrules > 0 ? g.nrules : 1) * sizeof(int32_t));
    g.lits = (char **)malloc((size_t)(g.nlits > 0 ? g.nlits : 1) * sizeof(char *));
    g.lit_lens = (size_t *)malloc((size_t)(g.nlits > 0 ? g.nlits : 1) * sizeof(size_t));
    g.rule_names = (char **)malloc((size_t)(g.nrules > 0 ? g.nrules : 1) * sizeof(char *));
    g.cap_names = (char **)malloc((size_t)(g.ncaps > 0 ? g.ncaps : 1) * sizeof(char *));
    for (int32_t i = 0; i < g.code_len; i++) g.code[i] = (int32_t)rd_u32(raw, &off, len);
    for (int32_t i = 0; i < g.sets_len; i++) g.sets[i] = rd_u32(raw, &off, len);
    for (int32_t i = 0; i < g.nrules; i++) g.rule_lr[i] = (int32_t)rd_u32(raw, &off, len);
    for (int32_t i = 0; i < g.nlits; i++) g.lits[i] = rd_str(raw, &off, len, &g.lit_lens[i]);
    for (int32_t i = 0; i < g.nrules; i++) g.rule_names[i] = rd_str(raw, &off, len, NULL);
    for (int32_t i = 0; i < g.ncaps; i++) g.cap_names[i] = rd_str(raw, &off, len, NULL);
    free(raw);
    return g;
}

static void free_grammar(Grammar *g) {
    for (int32_t i = 0; i < g->nlits; i++) free(g->lits[i]);
    for (int32_t i = 0; i < g->nrules; i++) free(g->rule_names[i]);
    for (int32_t i = 0; i < g->ncaps; i++) free(g->cap_names[i]);
    free(g->code); free(g->sets); free(g->rule_lr);
    free(g->lits); free(g->lit_lens); free(g->rule_names); free(g->cap_names);
}

static inline int32_t memo_bucket(int32_t rule, int32_t pos, int32_t ep, int32_t mask) {
    uint64_t h = ((uint64_t)(pos & 67108863) * 1315423ULL) ^
                 ((uint64_t)(rule & 65535) * 65599ULL) ^
                 ((uint64_t)(ep & 1048575) * 265443ULL);
    return (int32_t)(((h ^ (h >> 11)) & (uint64_t)mask) * 12ULL);
}

static inline int32_t memo_probe2(const int32_t *memo, int32_t base, int32_t pos, int32_t rule, int32_t ep) {
    if (memo[base] == pos && memo[base + 1] == rule && memo[base + 2] == ep) return base;
    if (memo[base + 6] == pos && memo[base + 7] == rule && memo[base + 8] == ep) return base + 6;
    return -1;
}

static inline void memo_store2(int32_t *memo, int32_t mask, int32_t pos, int32_t rule, int32_t ep,
                               int32_t epos, int32_t cs, int32_t cc) {
    if (mask < 0) return;
    int32_t b = memo_bucket(rule, pos, ep, mask);
    int32_t off;
    int32_t p0 = memo[b], p1 = memo[b + 6];
    if (p0 == pos && memo[b + 1] == rule && memo[b + 2] == ep) off = b;
    else if (p1 == pos && memo[b + 7] == rule && memo[b + 8] == ep) off = b + 6;
    else if (p0 < 0) off = b;
    else if (p1 < 0 || p1 < p0) off = b + 6;
    else off = b;
    memo[off] = pos; memo[off + 1] = rule; memo[off + 2] = ep;
    memo[off + 3] = epos; memo[off + 4] = cs; memo[off + 5] = cc;
}

static inline int32_t *grow_i32(int32_t *p, int32_t *cap, int32_t need) {
    if (need <= *cap) return p;
    int32_t nc = *cap > 0 ? *cap * 2 : 256;
    while (nc < need) nc *= 2;
    int32_t *np = (int32_t *)realloc(p, (size_t)nc * sizeof(int32_t));
    if (!np) die("oom");
    *cap = nc;
    return np;
}

typedef struct {
    AstNode *pool;
    int32_t used;
    int32_t cap;
    AstNode **kids_pool;
    int32_t kused;
    int32_t kcap;
} AstArena;

static AstNode *arena_new(AstArena *a, const char *rule, int32_t st, int32_t en, AstNode **kids, int32_t nkids) {
    if (a->used >= a->cap) die("node pool overflow");
    AstNode *nd = &a->pool[a->used++];
    nd->rule = rule;
    nd->start = st;
    nd->end = en;
    nd->nkids = nkids;
    if (nkids > 0) {
        if (a->kused + nkids > a->kcap) die("kids pool overflow");
        nd->kids = &a->kids_pool[a->kused];
        memcpy(nd->kids, kids, (size_t)nkids * sizeof(AstNode *));
        a->kused += nkids;
    } else {
        nd->kids = NULL;
    }
    return nd;
}

static AstNode *run_vm_and_build(const Grammar *g, const uint8_t *inp, int32_t n, AstArena *arena) {
    int32_t nb = 4;
    int32_t want = n >> 2;
    if (want < 16) want = 16;
    if (want > 32768) want = 32768;
    while (nb < want) nb <<= 1;
    int32_t mask = nb - 1;
    int32_t *memo = (int32_t *)malloc((size_t)nb * 12 * sizeof(int32_t));
    if (!memo) die("oom");
    memset(memo, 0xff, (size_t)nb * 12 * sizeof(int32_t));

    int32_t stk_cap = 6144, cap_cap = 65536, mcap_cap = 65536, lr_cap = 256;
    int32_t *stk = (int32_t *)malloc((size_t)stk_cap * sizeof(int32_t));
    int32_t *cap = (int32_t *)malloc((size_t)cap_cap * sizeof(int32_t));
    int32_t *mcap = (int32_t *)malloc((size_t)mcap_cap * sizeof(int32_t));
    int32_t *lr = (int32_t *)malloc((size_t)lr_cap * sizeof(int32_t));
    if (!stk || !cap || !mcap || !lr) die("oom");

    const int32_t *code = g->code;
    const uint32_t *sets = g->sets;
    const int32_t *rlr = g->rule_lr;
    int32_t pc = 0, pos = 0, sp = 0, clen = 0, mlen = 0, lr_sp = 0, lr_ep = 0;
    int32_t end_pos = -1;

    for (;;) {
        int32_t op = code[pc];
        switch (op) {
        case OP_END:
            end_pos = pos;
            goto done;
        case OP_CHAR:
            if (pos < n && inp[pos] == (uint8_t)code[pc + 1]) { pos++; pc += 3; continue; }
            goto fail;
        case OP_LIT: {
            int32_t lid = code[pc + 1];
            size_t ll = g->lit_lens[lid];
            if ((size_t)(n - pos) >= ll && memcmp(inp + pos, g->lits[lid], ll) == 0) {
                pos += (int32_t)ll; pc += 3; continue;
            }
            goto fail;
        }
        case OP_SET: {
            int32_t base = code[pc + 1] << 3;
            if (pos < n) {
                uint8_t b = inp[pos];
                if ((sets[base + (b >> 5)] & (1u << (b & 31))) != 0) { pos++; pc += 3; continue; }
            }
            goto fail;
        }
        case OP_ANY:
            if (pos < n) { pos++; pc += 3; continue; }
            goto fail;
        case OP_SPAN: {
            int32_t base = code[pc + 1] << 3;
            while (pos < n) {
                uint8_t b = inp[pos];
                if ((sets[base + (b >> 5)] & (1u << (b & 31))) == 0) break;
                pos++;
            }
            pc += 3; continue;
        }
        case OP_SPAN_PLUS: {
            int32_t base = code[pc + 1] << 3;
            int32_t p0 = pos;
            while (pos < n) {
                uint8_t b = inp[pos];
                if ((sets[base + (b >> 5)] & (1u << (b & 31))) == 0) break;
                pos++;
            }
            if (pos > p0) { pc += 3; continue; }
            goto fail;
        }
        case OP_TEST_CHAR:
            if (pos < n && inp[pos] == (uint8_t)code[pc + 1]) { pos++; pc += 3; }
            else pc = code[pc + 2];
            continue;
        case OP_TEST_SET: {
            int32_t base = code[pc + 1] << 3;
            if (pos < n && (sets[base + (inp[pos] >> 5)] & (1u << (inp[pos] & 31))) != 0) { pos++; pc += 3; }
            else pc = code[pc + 2];
            continue;
        }
        case OP_PEEK_CHAR:
            if (pos < n && inp[pos] == (uint8_t)code[pc + 1]) pc += 3;
            else pc = code[pc + 2];
            continue;
        case OP_PEEK_SET: {
            int32_t base = code[pc + 1] << 3;
            if (pos < n && (sets[base + (inp[pos] >> 5)] & (1u << (inp[pos] & 31))) != 0) pc += 3;
            else pc = code[pc + 2];
            continue;
        }
        case OP_JMP:
            pc = code[pc + 1]; continue;
        case OP_CHOICE:
            stk = grow_i32(stk, &stk_cap, sp + 6);
            stk[sp] = code[pc + 2]; stk[sp + 1] = code[pc + 1];
            stk[sp + 2] = pos; stk[sp + 3] = clen; stk[sp + 4] = 0; stk[sp + 5] = 0;
            sp += 6; pc += 3; continue;
        case OP_COMMIT:
            sp -= 6; pc = code[pc + 1]; continue;
        case OP_PARTIAL_COMMIT:
            if (pos <= stk[sp - 4]) { sp -= 6; pc += 3; }
            else { stk[sp - 4] = pos; stk[sp - 3] = clen; pc = code[pc + 1]; }
            continue;
        case OP_BACK_COMMIT:
            sp -= 6; pos = stk[sp + 2]; clen = stk[sp + 3]; pc = code[pc + 1]; continue;
        case OP_FAIL_TWICE:
            sp -= 6; pos = stk[sp + 2]; clen = stk[sp + 3]; goto fail;
        case OP_FAIL:
            goto fail;
        case OP_CUT:
            if (sp >= 6 && stk[sp - 6] == 0) stk[sp - 5] = -1;
            pc += 3; continue;
        case OP_CALL:
            stk = grow_i32(stk, &stk_cap, sp + 6);
            stk[sp] = 4; stk[sp + 1] = pc + 3; stk[sp + 2] = code[pc + 1];
            stk[sp + 3] = pos; stk[sp + 4] = clen; stk[sp + 5] = 0;
            sp += 6; pc = code[pc + 2]; continue;
        case OP_MEMO_CALL: {
            int32_t rid = code[pc + 1], tpc = code[pc + 2];
            if (rlr[rid] == 0) {
                int32_t b = memo_bucket(rid, pos, 0, mask);
                int32_t hit = memo_probe2(memo, b, pos, rid, 0);
                if (hit >= 0) {
                    int32_t ep = memo[hit + 3];
                    if (ep < 0) goto fail;
                    int32_t cc = memo[hit + 5];
                    if (cc > 0) {
                        cap = grow_i32(cap, &cap_cap, clen + 2);
                        cap[clen] = memo[hit + 4]; cap[clen + 1] = REPLAY_BASE - cc;
                        clen += 2;
                    }
                    pos = ep; pc += 3; continue;
                }
                stk = grow_i32(stk, &stk_cap, sp + 6);
                stk[sp] = 5; stk[sp + 1] = pc + 3; stk[sp + 2] = rid;
                stk[sp + 3] = pos; stk[sp + 4] = clen; stk[sp + 5] = 0;
                sp += 6; pc = tpc; continue;
            }
            int32_t scc = rlr[rid];
            int32_t found = -1, pep = 0;
            for (int32_t idx = lr_sp - 8; idx >= 0; idx -= 8) {
                if (lr[idx + 1] < pos) break;
                if (lr[idx + 1] == pos && lr[idx] == rid) { found = idx; break; }
                if (pep == 0 && lr[idx + 1] == pos && rlr[lr[idx]] == scc) pep = lr[idx + 6];
            }
            if (found >= 0) {
                lr[found + 2] = 1;
                int32_t send = lr[found + 3];
                if (send < 0) goto fail;
                int32_t sc = lr[found + 5];
                if (sc > 0) {
                    cap = grow_i32(cap, &cap_cap, clen + 2);
                    cap[clen] = lr[found + 4]; cap[clen + 1] = REPLAY_BASE - sc;
                    clen += 2;
                }
                pos = send; pc += 3; continue;
            }
            int32_t hit = memo_probe2(memo, memo_bucket(rid, pos, pep, mask), pos, rid, pep);
            if (hit >= 0) {
                int32_t ep = memo[hit + 3];
                if (ep < 0) goto fail;
                int32_t cc = memo[hit + 5];
                if (cc > 0) {
                    cap = grow_i32(cap, &cap_cap, clen + 2);
                    cap[clen] = memo[hit + 4]; cap[clen + 1] = REPLAY_BASE - cc;
                    clen += 2;
                }
                pos = ep; pc += 3; continue;
            }
            int32_t cep = ++lr_ep;
            lr = grow_i32(lr, &lr_cap, lr_sp + 8);
            lr[lr_sp] = rid; lr[lr_sp + 1] = pos; lr[lr_sp + 2] = 0;
            lr[lr_sp + 3] = -1; lr[lr_sp + 4] = 0; lr[lr_sp + 5] = 0;
            lr[lr_sp + 6] = cep; lr[lr_sp + 7] = tpc;
            stk = grow_i32(stk, &stk_cap, sp + 6);
            stk[sp] = 6; stk[sp + 1] = pc + 3; stk[sp + 2] = rid;
            stk[sp + 3] = pos; stk[sp + 4] = clen; stk[sp + 5] = lr_sp;
            sp += 6; lr_sp += 8; pc = tpc; continue;
        }
        case OP_RETURN: {
            if (sp < 6) { end_pos = pos; goto done; }
            sp -= 6;
            int32_t tag = stk[sp], rpc = stk[sp + 1];
            if (tag == 4) { pc = rpc; continue; }
            if (tag == 5) {
                int32_t rid = stk[sp + 2], spos = stk[sp + 3], scap = stk[sp + 4];
                int32_t lanes = clen - scap;
                if (lanes == 0) {
                    memo_store2(memo, mask, spos, rid, 0, pos, 0, 0);
                } else if (lanes == 2 && cap[scap + 1] <= REPLAY_BASE) {
                    memo_store2(memo, mask, spos, rid, 0, pos, cap[scap], REPLAY_BASE - cap[scap + 1]);
                } else {
                    mcap = grow_i32(mcap, &mcap_cap, mlen + lanes);
                    memcpy(mcap + mlen, cap + scap, (size_t)lanes * sizeof(int32_t));
                    int32_t cs = mlen, cc = lanes >> 1;
                    mlen += lanes;
                    memo_store2(memo, mask, spos, rid, 0, pos, cs, cc);
                    cap[scap] = cs; cap[scap + 1] = REPLAY_BASE - cc;
                    clen = scap + 2;
                }
                pc = rpc; continue;
            }
            int32_t rid = stk[sp + 2], spos = stk[sp + 3], scap = stk[sp + 4], lidx = stk[sp + 5];
            int32_t scc = rlr[rid];
            if (lr[lidx + 2] != 0) {
                if (pos > lr[lidx + 3]) {
                    int32_t lanes = clen - scap;
                    int32_t cs = 0, cc = lanes >> 1;
                    if (lanes == 2 && cap[scap + 1] <= REPLAY_BASE) {
                        cs = cap[scap]; cc = REPLAY_BASE - cap[scap + 1];
                    } else if (lanes > 0) {
                        mcap = grow_i32(mcap, &mcap_cap, mlen + lanes);
                        memcpy(mcap + mlen, cap + scap, (size_t)lanes * sizeof(int32_t));
                        cs = mlen; mlen += lanes;
                    }
                    int32_t nep = ++lr_ep;
                    lr[lidx + 3] = pos; lr[lidx + 4] = cs; lr[lidx + 5] = cc; lr[lidx + 6] = nep;
                    sp += 6; pos = spos; clen = scap; pc = lr[lidx + 7]; continue;
                }
                int32_t sep = 0;
                for (int32_t i = lidx - 8; i >= 0; i -= 8) {
                    if (lr[i + 1] < spos) break;
                    if (lr[i + 1] == spos && rlr[lr[i]] == scc) { sep = lr[i + 6]; break; }
                }
                int32_t send = lr[lidx + 3], ss = lr[lidx + 4], sc = lr[lidx + 5];
                lr_sp = lidx;
                memo_store2(memo, mask, spos, rid, sep, send, ss, sc);
                clen = scap;
                if (sc > 0) {
                    cap = grow_i32(cap, &cap_cap, clen + 2);
                    cap[clen] = ss; cap[clen + 1] = REPLAY_BASE - sc;
                    clen += 2;
                }
                pos = send; pc = rpc; continue;
            }
            int32_t sep = 0;
            for (int32_t i = lidx - 8; i >= 0; i -= 8) {
                if (lr[i + 1] < spos) break;
                if (lr[i + 1] == spos && rlr[lr[i]] == scc) { sep = lr[i + 6]; break; }
            }
            lr_sp = lidx;
            int32_t lanes = clen - scap;
            if (lanes == 0) {
                memo_store2(memo, mask, spos, rid, sep, pos, 0, 0);
            } else if (lanes == 2 && cap[scap + 1] <= REPLAY_BASE) {
                memo_store2(memo, mask, spos, rid, sep, pos, cap[scap], REPLAY_BASE - cap[scap + 1]);
            } else {
                mcap = grow_i32(mcap, &mcap_cap, mlen + lanes);
                memcpy(mcap + mlen, cap + scap, (size_t)lanes * sizeof(int32_t));
                int32_t cs = mlen, cc = lanes >> 1;
                mlen += lanes;
                memo_store2(memo, mask, spos, rid, sep, pos, cs, cc);
                cap[scap] = cs; cap[scap + 1] = REPLAY_BASE - cc;
                clen = scap + 2;
            }
            pc = rpc; continue;
        }
        case OP_OPEN_CAP:
            cap = grow_i32(cap, &cap_cap, clen + 2);
            cap[clen] = pos; cap[clen + 1] = code[pc + 1]; clen += 2; pc += 3; continue;
        case OP_CLOSE_CAP:
            cap = grow_i32(cap, &cap_cap, clen + 2);
            cap[clen] = pos; cap[clen + 1] = -1 - code[pc + 1]; clen += 2; pc += 3; continue;
        default:
            die("unknown opcode");
        }
    fail:
        for (;;) {
            if (sp < 6) { end_pos = -1; goto done; }
            sp -= 6;
            int32_t tag = stk[sp];
            if (tag <= 3) {
                int32_t fpc = stk[sp + 1];
                pos = stk[sp + 2]; clen = stk[sp + 3];
                if (fpc >= 0) { pc = fpc; break; }
            } else if (tag == 4) {
                clen = stk[sp + 4];
            } else if (tag == 5) {
                memo_store2(memo, mask, stk[sp + 3], stk[sp + 2], 0, -1, 0, 0);
                clen = stk[sp + 4];
            } else {
                int32_t rpc = stk[sp + 1], rid = stk[sp + 2], spos = stk[sp + 3], scap = stk[sp + 4], lidx = stk[sp + 5];
                int32_t scc = rlr[rid], sep = 0;
                for (int32_t i = lidx - 8; i >= 0; i -= 8) {
                    if (lr[i + 1] < spos) break;
                    if (lr[i + 1] == spos && rlr[lr[i]] == scc) { sep = lr[i + 6]; break; }
                }
                int32_t send = lr[lidx + 3];
                if (lr[lidx + 2] != 0 && send >= 0) {
                    int32_t ss = lr[lidx + 4], sc = lr[lidx + 5];
                    lr_sp = lidx;
                    memo_store2(memo, mask, spos, rid, sep, send, ss, sc);
                    clen = scap;
                    if (sc > 0) {
                        cap = grow_i32(cap, &cap_cap, clen + 2);
                        cap[clen] = ss; cap[clen + 1] = REPLAY_BASE - sc;
                        clen += 2;
                    }
                    pos = send; pc = rpc; break;
                }
                lr_sp = lidx;
                memo_store2(memo, mask, spos, rid, sep, -1, 0, 0);
                clen = scap;
            }
        }
    }

done:
    if (end_pos != n) die("parse mismatch");

    /* Iterative capture-DAG -> AST materialization (O(1) C stack). */
    int32_t wcap = 1024, wsp = 0;
    WalkFrame *wstk = (WalkFrame *)malloc((size_t)wcap * sizeof(WalkFrame));
    int32_t fcap = 1024, fsp = 0;
    Frame *fstk = (Frame *)malloc((size_t)fcap * sizeof(Frame));
    AstNode **roots = NULL;
    int32_t nroots = 0, rcap = 0;
    int32_t wbuf = 0, widx = 0, wend = clen;

    for (;;) {
        if (widx >= wend) {
            if (wsp == 0) break;
            wsp--;
            wbuf = wstk[wsp].buf; widx = wstk[wsp].idx; wend = wstk[wsp].end;
            continue;
        }
        const int32_t *src = wbuf == 0 ? cap : mcap;
        int32_t a = src[widx], b = src[widx + 1];
        widx += 2;
        if (b <= REPLAY_BASE) {
            int32_t rlanes = (REPLAY_BASE - b) << 1;
            if (widx < wend) {
                if (wsp >= wcap) { wcap *= 2; wstk = (WalkFrame *)realloc(wstk, (size_t)wcap * sizeof(WalkFrame)); }
                wstk[wsp].buf = wbuf; wstk[wsp].idx = widx; wstk[wsp].end = wend; wsp++;
            }
            wbuf = 1; widx = a; wend = a + rlanes;
        } else if (b >= 0) {
            if (fsp >= fcap) { fcap *= 2; fstk = (Frame *)realloc(fstk, (size_t)fcap * sizeof(Frame)); }
            fstk[fsp].rule_id = b; fstk[fsp].start = a;
            fstk[fsp].kids = NULL; fstk[fsp].nkids = 0; fstk[fsp].cap = 0;
            fsp++;
        } else if (fsp > 0) {
            fsp--;
            Frame *fr = &fstk[fsp];
            AstNode *nd = arena_new(arena, g->cap_names[fr->rule_id], fr->start, a, fr->kids, fr->nkids);
            free(fr->kids);
            if (fsp == 0) {
                if (nroots >= rcap) { rcap = rcap ? rcap * 2 : 16; roots = (AstNode **)realloc(roots, (size_t)rcap * sizeof(AstNode *)); }
                roots[nroots++] = nd;
            } else {
                Frame *pfr = &fstk[fsp - 1];
                if (pfr->nkids >= pfr->cap) {
                    pfr->cap = pfr->cap ? pfr->cap * 2 : 4;
                    pfr->kids = (AstNode **)realloc(pfr->kids, (size_t)pfr->cap * sizeof(AstNode *));
                }
                pfr->kids[pfr->nkids++] = nd;
            }
        }
    }

    AstNode *root = NULL;
    const char *sname = g->rule_names[g->start_rule];
    if (nroots == 1 && strcmp(roots[0]->rule, sname) == 0 && roots[0]->start == 0 && roots[0]->end == n) {
        root = roots[0];
    } else {
        root = arena_new(arena, sname, 0, n, roots, nroots);
    }
    for (int32_t i = 0; i < fsp; i++) free(fstk[i].kids);
    free(roots); free(fstk); free(wstk);
    free(memo); free(stk); free(cap); free(mcap); free(lr);
    return root;
}

static void write_canon_ast(const char *path, const AstNode *root, const uint8_t *inp) {
    FILE *f = fopen(path, "wb");
    if (!f) die(path);
    int32_t wcap = 4096, wsp = 0;
    const AstNode **wl = (const AstNode **)malloc((size_t)wcap * sizeof(AstNode *));
    wl[wsp++] = root;
    while (wsp > 0) {
        const AstNode *nd = wl[--wsp];
        fprintf(f, "%s:%d:%d:%d:", nd->rule, nd->start, nd->end, nd->nkids);
        if (nd->nkids == 0 && nd->end > nd->start) {
            fwrite(inp + nd->start, 1, (size_t)(nd->end - nd->start), f);
        }
        fputc('\n', f);
        if (wsp + nd->nkids > wcap) {
            while (wsp + nd->nkids > wcap) wcap *= 2;
            wl = (const AstNode **)realloc(wl, (size_t)wcap * sizeof(AstNode *));
        }
        for (int32_t i = nd->nkids - 1; i >= 0; i--) wl[wsp++] = nd->kids[i];
    }
    free(wl);
    fclose(f);
}

static uint64_t now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    if (argc < 4) die("usage: peg_c <json|arith> <fx-dir> <reps> [verify-out]");
    const char *wl = argv[1];
    const char *dir = argv[2];
    int reps = atoi(argv[3]);
    if (reps < 1) reps = 1;
    const char *vout = argc >= 5 ? argv[4] : NULL;

    char pbc_path[1024], inp_path[1024];
    int is_json = strcmp(wl, "json") == 0;
    snprintf(pbc_path, sizeof(pbc_path), "%s/%s", dir, is_json ? "json.pegbc" : "arith.pegbc");
    snprintf(inp_path, sizeof(inp_path), "%s/%s", dir, is_json ? "json_2m.json" : "arith_500k.txt");

    Grammar g = load_grammar(pbc_path);
    size_t inp_len = 0;
    uint8_t *inp = read_all(inp_path, &inp_len);

    AstArena arena;
    arena.cap = 1000000;
    arena.kcap = 1000000;
    arena.pool = (AstNode *)malloc((size_t)arena.cap * sizeof(AstNode));
    arena.kids_pool = (AstNode **)malloc((size_t)arena.kcap * sizeof(AstNode *));
    if (!arena.pool || !arena.kids_pool) die("oom");

    uint64_t best_ns = UINT64_MAX;
    AstNode *last = NULL;
    for (int r = 0; r < reps; r++) {
        arena.used = 0;
        arena.kused = 0;
        uint64_t t0 = now_ns();
        last = run_vm_and_build(&g, inp, (int32_t)inp_len, &arena);
        uint64_t dt = now_ns() - t0;
        if (dt < best_ns) best_ns = dt;
    }

    if (vout && vout[0] != 0) write_canon_ast(vout, last, inp);
    printf("RESULT arm=c wl=%s bytes=%zu nodes=%d kernel_ns=%llu\n",
           wl, inp_len, arena.used, (unsigned long long)best_ns);

    free(arena.pool);
    free(arena.kids_pool);
    free(inp);
    free_grammar(&g);
    return 0;
}
