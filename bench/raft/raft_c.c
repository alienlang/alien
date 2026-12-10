/* C11 -O3 baseline for bench/raft: 3-node Raft cluster committing N entries with full
 * RFRP CRC-32 wire encode/decode, quorum ack, commit, apply, and commit-log SHA-256.
 * ASan + UBSan + LSan clean (strict C11, zero external libraries). */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { KIND_NORMAL = 0, KIND_CONF = 1, KIND_NOOP = 2 };
enum { RPC_VOTE_REQ = 3, RPC_VOTE_RESP = 4, RPC_APPEND_REQ = 5, RPC_APPEND_RESP = 6 };
enum { ROLE_FOLLOWER = 0, ROLE_CANDIDATE = 1, ROLE_LEADER = 2 };

typedef struct {
    uint64_t term;
    uint64_t index;
    uint8_t kind;
    uint32_t data_len;
    uint8_t data[16];
} LogEntry;

typedef struct {
    int id;
    int role;
    uint64_t current_term;
    int voted_for;
    uint64_t commit_index;
    uint64_t applied_index;
    uint64_t next_index[4];
    uint64_t match_index[4];
    uint64_t next_seq;
    int votes;
    LogEntry *log;
    size_t log_len;
    size_t log_cap;
    uint64_t applied_cnt;
    uint32_t h1;
    uint32_t h2;
} RaftNode;

typedef struct {
    uint8_t kind;
    uint64_t from;
    uint64_t to;
    uint64_t term;
    uint64_t a; /* candidate_id / leader_id / match_index */
    uint64_t b; /* last_log_index / prev_log_index / conflict_term */
    uint64_t c; /* last_log_term / prev_log_term / conflict_index */
    uint64_t d; /* leader_commit */
    uint64_t seq;
    uint8_t ok;
    uint32_t n_entries;
    LogEntry entry;
} RaftRpc;

static uint32_t crc_tab[8][256];
static int crc_init_done = 0;

static void init_crc32(void) {
    if (crc_init_done) return;
    for (uint32_t i = 0; i < 256; i++) {
        uint32_t c = i;
        for (int j = 0; j < 8; j++) c = (c >> 1) ^ ((c & 1U) ? 0xEDB88320U : 0U);
        crc_tab[0][i] = c;
    }
    for (int t = 1; t < 8; t++) {
        for (uint32_t i = 0; i < 256; i++) {
            uint32_t c = crc_tab[t - 1][i];
            crc_tab[t][i] = crc_tab[0][c & 0xFFU] ^ (c >> 8);
        }
    }
    crc_init_done = 1;
}

static uint32_t calc_crc32(const uint8_t *p, size_t n) {
    uint32_t c = 0xFFFFFFFFU;
    size_t i = 0;
    while (i + 8 <= n) {
        uint32_t a, b;
        memcpy(&a, p + i, 4);
        memcpy(&b, p + i + 4, 4);
        c ^= a;
        c = crc_tab[7][c & 0xFFU] ^ crc_tab[6][(c >> 8) & 0xFFU] ^
            crc_tab[5][(c >> 16) & 0xFFU] ^ crc_tab[4][c >> 24] ^
            crc_tab[3][b & 0xFFU] ^ crc_tab[2][(b >> 8) & 0xFFU] ^
            crc_tab[1][(b >> 16) & 0xFFU] ^ crc_tab[0][b >> 24];
        i += 8;
    }
    for (; i < n; i++) c = crc_tab[0][(c ^ p[i]) & 0xFFU] ^ (c >> 8);
    return c ^ 0xFFFFFFFFU;
}

/* Minimal FIPS 180-4 SHA-256 (streaming). */
typedef struct {
    uint32_t s[8];
    uint64_t bits;
    uint8_t buf[64];
    size_t len;
} Sha256;

static const uint32_t SHA_K[64] = {
    0x428a2f98U,0x71374491U,0xb5c0fbcfU,0xe9b5dba5U,0x3956c25bU,0x59f111f1U,0x923f82a4U,0xab1c5ed5U,
    0xd807aa98U,0x12835b01U,0x243185beU,0x550c7dc3U,0x72be5d74U,0x80deb1feU,0x9bdc06a7U,0xc19bf174U,
    0xe49b69c1U,0xefbe4786U,0x0fc19dc6U,0x240ca1ccU,0x2de92c6fU,0x4a7484aaU,0x5cb0a9dcU,0x76f988daU,
    0x983e5152U,0xa831c66dU,0xb00327c8U,0xbf597fc7U,0xc6e00bf3U,0xd5a79147U,0x06ca6351U,0x14292967U,
    0x27b70a85U,0x2e1b2138U,0x4d2c6dfcU,0x53380d13U,0x650a7354U,0x766a0abbU,0x81c2c92eU,0x92722c85U,
    0xa2bfe8a1U,0xa81a664bU,0xc24b8b70U,0xc76c51a3U,0xd192e819U,0xd6990624U,0xf40e3585U,0x106aa070U,
    0x19a4c116U,0x1e376c08U,0x2748774cU,0x34b0bcb5U,0x391c0cb3U,0x4ed8aa4aU,0x5b9cca4fU,0x682e6ff3U,
    0x748f82eeU,0x78a5636fU,0x84c87814U,0x8cc70208U,0x90befffaU,0xa4506cebU,0xbef9a3f7U,0xc67178f2U
};

static inline uint32_t ror32(uint32_t x, unsigned n) { return (x >> n) | (x << (32U - n)); }

static void sha_block(Sha256 *ctx, const uint8_t b[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; i++) {
        w[i] = ((uint32_t)b[i*4] << 24) | ((uint32_t)b[i*4+1] << 16) |
               ((uint32_t)b[i*4+2] << 8) | (uint32_t)b[i*4+3];
    }
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = ror32(w[i-15], 7) ^ ror32(w[i-15], 18) ^ (w[i-15] >> 3);
        uint32_t s1 = ror32(w[i-2], 17) ^ ror32(w[i-2], 19) ^ (w[i-2] >> 10);
        w[i] = w[i-16] + s0 + w[i-7] + s1;
    }
    uint32_t a=ctx->s[0], bb=ctx->s[1], c=ctx->s[2], d=ctx->s[3];
    uint32_t e=ctx->s[4], f=ctx->s[5], g=ctx->s[6], h=ctx->s[7];
    for (int i = 0; i < 64; i++) {
        uint32_t S1 = ror32(e, 6) ^ ror32(e, 11) ^ ror32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + S1 + ch + SHA_K[i] + w[i];
        uint32_t S0 = ror32(a, 2) ^ ror32(a, 13) ^ ror32(a, 22);
        uint32_t maj = (a & bb) ^ (a & c) ^ (bb & c);
        uint32_t t2 = S0 + maj;
        h=g; g=f; f=e; e=d+t1; d=c; c=bb; bb=a; a=t1+t2;
    }
    ctx->s[0]+=a; ctx->s[1]+=bb; ctx->s[2]+=c; ctx->s[3]+=d;
    ctx->s[4]+=e; ctx->s[5]+=f; ctx->s[6]+=g; ctx->s[7]+=h;
}

static void sha_init(Sha256 *ctx) {
    ctx->s[0]=0x6a09e667U; ctx->s[1]=0xbb67ae85U; ctx->s[2]=0x3c6ef372U; ctx->s[3]=0xa54ff53aU;
    ctx->s[4]=0x510e527fU; ctx->s[5]=0x9b05688cU; ctx->s[6]=0x1f83d9abU; ctx->s[7]=0x5be0cd19U;
    ctx->bits = 0; ctx->len = 0;
}

static void sha_update(Sha256 *ctx, const uint8_t *p, size_t n) {
    ctx->bits += (uint64_t)n * 8ULL;
    while (n > 0) {
        size_t take = 64 - ctx->len;
        if (take > n) take = n;
        memcpy(ctx->buf + ctx->len, p, take);
        ctx->len += take; p += take; n -= take;
        if (ctx->len == 64) { sha_block(ctx, ctx->buf); ctx->len = 0; }
    }
}

static void sha_final_hex(Sha256 *ctx, char hex[65]) {
    uint64_t bits = ctx->bits;
    uint8_t pad = 0x80;
    sha_update(ctx, &pad, 1);
    uint8_t z = 0;
    while (ctx->len != 56) sha_update(ctx, &z, 1);
    uint8_t lenb[8];
    for (int i = 0; i < 8; i++) lenb[i] = (uint8_t)(bits >> (56 - i * 8));
    sha_update(ctx, lenb, 8);
    static const char H[] = "0123456789abcdef";
    for (int i = 0; i < 8; i++) {
        for (int j = 7; j >= 0; j--) hex[i*8 + (7-j)] = H[(ctx->s[i] >> (j*4)) & 0xFU];
    }
    hex[64] = '\0';
}

static inline void put_u16(uint8_t *p, uint16_t v) { p[0]=(uint8_t)v; p[1]=(uint8_t)(v>>8); }
static inline void put_u32(uint8_t *p, uint32_t v) {
    p[0]=(uint8_t)v; p[1]=(uint8_t)(v>>8); p[2]=(uint8_t)(v>>16); p[3]=(uint8_t)(v>>24);
}
static inline void put_u64(uint8_t *p, uint64_t v) { put_u32(p, (uint32_t)v); put_u32(p+4, (uint32_t)(v>>32)); }
static inline uint16_t get_u16(const uint8_t *p) { return (uint16_t)p[0] | ((uint16_t)p[1]<<8); }
static inline uint32_t get_u32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1]<<8) | ((uint32_t)p[2]<<16) | ((uint32_t)p[3]<<24);
}
static inline uint64_t get_u64(const uint8_t *p) { return (uint64_t)get_u32(p) | ((uint64_t)get_u32(p+4)<<32); }

static size_t encode_rpc(const RaftRpc *r, uint8_t *buf) {
    memcpy(buf, "RFRP", 4);
    buf[4] = 1; buf[5] = r->kind; put_u16(buf + 6, 0);
    put_u64(buf + 8, r->from); put_u64(buf + 16, r->to);
    size_t off = 24;
    if (r->kind == RPC_VOTE_REQ) {
        put_u64(buf+off, r->term); put_u64(buf+off+8, r->a);
        put_u64(buf+off+16, r->b); put_u64(buf+off+24, r->c);
        off += 32;
    } else if (r->kind == RPC_VOTE_RESP) {
        put_u64(buf+off, r->term); buf[off+8] = r->ok; off += 9;
    } else if (r->kind == RPC_APPEND_REQ) {
        put_u64(buf+off, r->term); put_u64(buf+off+8, r->a);
        put_u64(buf+off+16, r->b); put_u64(buf+off+24, r->c);
        put_u64(buf+off+32, r->d); put_u64(buf+off+40, r->seq);
        put_u32(buf+off+48, r->n_entries); off += 52;
        if (r->n_entries == 1) {
            put_u64(buf+off, r->entry.term); put_u64(buf+off+8, r->entry.index);
            buf[off+16] = r->entry.kind; put_u32(buf+off+17, r->entry.data_len);
            if (r->entry.data_len) memcpy(buf+off+21, r->entry.data, r->entry.data_len);
            off += 21 + r->entry.data_len;
        }
    } else if (r->kind == RPC_APPEND_RESP) {
        put_u64(buf+off, r->term); buf[off+8] = r->ok;
        put_u64(buf+off+9, r->a); put_u64(buf+off+17, r->b);
        put_u64(buf+off+25, r->c); put_u64(buf+off+33, r->seq);
        off += 41;
    }
    put_u32(buf + off, calc_crc32(buf, off));
    return off + 4;
}

static int decode_rpc(const uint8_t *buf, size_t n, RaftRpc *r) {
    if (n < 28 || memcmp(buf, "RFRP", 4) != 0 || buf[4] != 1 || get_u16(buf+6) != 0) return -1;
    size_t end = n - 4;
    if (get_u32(buf + end) != calc_crc32(buf, end)) return -1;
    memset(r, 0, sizeof(*r));
    r->kind = buf[5]; r->from = get_u64(buf+8); r->to = get_u64(buf+16);
    if (r->from == 0 || r->to == 0) return -1;
    if (r->kind == RPC_VOTE_REQ) {
        if (end != 56) return -1;
        r->term = get_u64(buf+24); r->a = get_u64(buf+32); r->b = get_u64(buf+40); r->c = get_u64(buf+48);
    } else if (r->kind == RPC_VOTE_RESP) {
        if (end != 33 || buf[32] > 1) return -1;
        r->term = get_u64(buf+24); r->ok = buf[32];
    } else if (r->kind == RPC_APPEND_REQ) {
        if (end < 76) return -1;
        r->term = get_u64(buf+24); r->a = get_u64(buf+32); r->b = get_u64(buf+40);
        r->c = get_u64(buf+48); r->d = get_u64(buf+56); r->seq = get_u64(buf+64);
        r->n_entries = get_u32(buf+72);
        size_t off = 76;
        if (r->n_entries == 1) {
            if (off + 21 > end) return -1;
            r->entry.term = get_u64(buf+off); r->entry.index = get_u64(buf+off+8);
            r->entry.kind = buf[off+16]; r->entry.data_len = get_u32(buf+off+17);
            if (r->entry.data_len > 16 || off + 21 + r->entry.data_len != end) return -1;
            if (r->entry.data_len) memcpy(r->entry.data, buf+off+21, r->entry.data_len);
        } else if (r->n_entries != 0 || off != end) return -1;
    } else if (r->kind == RPC_APPEND_RESP) {
        if (end != 65 || buf[32] > 1) return -1;
        r->term = get_u64(buf+24); r->ok = buf[32];
        r->a = get_u64(buf+33); r->b = get_u64(buf+41); r->c = get_u64(buf+49); r->seq = get_u64(buf+57);
    } else return -1;
    return 0;
}

static void node_init(RaftNode *nd, int id, size_t cap) {
    memset(nd, 0, sizeof(*nd));
    nd->id = id; nd->next_seq = 1; nd->h1 = 2166136261U; nd->h2 = 2166136261U;
    nd->log = (LogEntry *)malloc(cap * sizeof(LogEntry));
    if (!nd->log) exit(2);
    nd->log_cap = cap;
}

static void node_free(RaftNode *nd) { free(nd->log); nd->log = NULL; }

static void node_append(RaftNode *nd, const LogEntry *e) {
    if (nd->log_len == nd->log_cap) {
        nd->log_cap = nd->log_cap ? nd->log_cap * 2 : 1024;
        LogEntry *p = (LogEntry *)realloc(nd->log, nd->log_cap * sizeof(LogEntry));
        if (!p) exit(2);
        nd->log = p;
    }
    nd->log[nd->log_len++] = *e;
}

static uint64_t log_term(const RaftNode *nd, uint64_t idx) {
    if (idx == 0) return 0;
    if (idx > nd->log_len) return UINT64_MAX;
    return nd->log[idx - 1].term;
}

static void apply_up_to(RaftNode *nd, uint64_t new_ci) {
    while (nd->applied_index < new_ci) {
        const LogEntry *e = &nd->log[nd->applied_index];
        uint32_t w0 = (e->data_len >= 8) ? get_u32(e->data + 4) : 0U;
        uint32_t w1 = (e->data_len >= 16) ? get_u32(e->data + 12) : 0U;
        nd->h1 = (uint32_t)((nd->h1 ^ ((uint32_t)e->index ^ ((uint32_t)e->term << 20))) * 16777619U);
        nd->h2 = (uint32_t)((nd->h2 ^ ((uint32_t)e->kind ^ w0 ^ w1)) * 16777619U);
        nd->applied_index++;
        nd->applied_cnt++;
    }
}

static RaftRpc wire_rt(const RaftRpc *in) {
    uint8_t wire[160];
    size_t sz = encode_rpc(in, wire);
    RaftRpc out;
    if (decode_rpc(wire, sz, &out) != 0) { fprintf(stderr, "wire decode error\n"); exit(3); }
    return out;
}

static RaftRpc step_follower_append(RaftNode *f, const RaftRpc *req) {
    RaftRpc resp;
    memset(&resp, 0, sizeof(resp));
    resp.kind = RPC_APPEND_RESP; resp.from = (uint64_t)f->id; resp.to = req->from; resp.seq = req->seq;
    if (req->term < f->current_term) { resp.term = f->current_term; resp.ok = 0; return resp; }
    if (req->term > f->current_term) { f->current_term = req->term; f->voted_for = 0; f->role = ROLE_FOLLOWER; }
    resp.term = f->current_term;
    if (req->b > f->log_len || log_term(f, req->b) != req->c) {
        resp.ok = 0; resp.c = f->log_len + 1; return resp;
    }
    if (req->n_entries == 1) {
        uint64_t idx = req->entry.index;
        if (idx <= f->log_len) {
            if (f->log[idx - 1].term != req->entry.term) { f->log_len = (size_t)(idx - 1); node_append(f, &req->entry); }
        } else {
            node_append(f, &req->entry);
        }
    }
    uint64_t last_new = req->b + req->n_entries;
    uint64_t nc = (req->d < last_new) ? req->d : last_new;
    if (nc > f->commit_index) { f->commit_index = nc; apply_up_to(f, nc); }
    resp.ok = 1; resp.a = last_new;
    return resp;
}

static void step_leader_ack(RaftNode *l, const RaftRpc *resp) {
    if (resp->term != l->current_term || !resp->ok) return;
    int p = (int)resp->from;
    if (resp->a > l->match_index[p]) l->match_index[p] = resp->a;
    if (l->match_index[p] + 1 > l->next_index[p]) l->next_index[p] = l->match_index[p] + 1;
    uint64_t m1 = l->log_len, m2 = l->match_index[2], m3 = l->match_index[3];
    uint64_t med = (m1 >= m2 && m1 <= m3) || (m1 <= m2 && m1 >= m3) ? m1
                 : ((m2 >= m1 && m2 <= m3) || (m2 <= m1 && m2 >= m3) ? m2 : m3);
    if (med > l->commit_index && log_term(l, med) == l->current_term) {
        l->commit_index = med;
        apply_up_to(l, med);
    }
}

static void run_once(uint64_t n, char *out_line, size_t out_cap) {
    RaftNode nodes[4];
    for (int i = 1; i <= 3; i++) node_init(&nodes[i], i, (size_t)(n + 2));
    /* Election: node 1 starts term 1, wire-encodes VoteReq/VoteResp, appends noop. */
    nodes[1].current_term = 1; nodes[1].role = ROLE_CANDIDATE; nodes[1].voted_for = 1; nodes[1].votes = 1;
    for (int p = 2; p <= 3; p++) {
        RaftRpc vr = { RPC_VOTE_REQ, 1, (uint64_t)p, 1, 1, 0, 0, 0, 0, 0, 0, {0} };
        RaftRpc vr_d = wire_rt(&vr);
        nodes[p].current_term = vr_d.term; nodes[p].voted_for = (int)vr_d.a;
        RaftRpc rp = { RPC_VOTE_RESP, (uint64_t)p, 1, 1, 0, 0, 0, 0, 0, 1, 0, {0} };
        RaftRpc rp_d = wire_rt(&rp);
        if (rp_d.ok && nodes[1].role == ROLE_CANDIDATE) {
            nodes[1].votes++;
            if (nodes[1].votes >= 2) {
                nodes[1].role = ROLE_LEADER;
                LogEntry noop = { 1, 1, KIND_NOOP, 0, {0} };
                node_append(&nodes[1], &noop);
                nodes[1].next_index[2] = 1; nodes[1].next_index[3] = 1;
            }
        }
    }
    /* Replicate noop index 1 */
    uint64_t seq = nodes[1].next_seq++;
    for (int p = 2; p <= 3; p++) {
        RaftRpc ae = { RPC_APPEND_REQ, 1, (uint64_t)p, 1, 1, 0, 0, 0, seq, 0, 1, nodes[1].log[0] };
        RaftRpc ae_d = wire_rt(&ae);
        RaftRpc resp = step_follower_append(&nodes[p], &ae_d);
        RaftRpc resp_d = wire_rt(&resp);
        step_leader_ack(&nodes[1], &resp_d);
    }
    /* Commit loop k = 1..n */
    for (uint64_t k = 1; k <= n; k++) {
        LogEntry e;
        e.term = 1; e.index = k + 1; e.kind = KIND_NORMAL; e.data_len = 16;
        memcpy(e.data, "CMD:", 4);
        put_u32(e.data + 4, (uint32_t)k);
        put_u32(e.data + 8, (uint32_t)(k * 2654435761ULL));
        put_u32(e.data + 12, (uint32_t)((k ^ 3735928559ULL) * 2246822519ULL));
        node_append(&nodes[1], &e);
        uint64_t sq = nodes[1].next_seq++;
        uint64_t pli = k;
        uint64_t plt = log_term(&nodes[1], pli);
        RaftRpc ae2 = { RPC_APPEND_REQ, 1, 2, 1, 1, pli, plt, nodes[1].commit_index, sq, 0, 1, e };
        RaftRpc ae3 = { RPC_APPEND_REQ, 1, 3, 1, 1, pli, plt, nodes[1].commit_index, sq, 0, 1, e };
        RaftRpc ae2_d = wire_rt(&ae2), ae3_d = wire_rt(&ae3);
        RaftRpc r2 = step_follower_append(&nodes[2], &ae2_d);
        RaftRpc r3 = step_follower_append(&nodes[3], &ae3_d);
        RaftRpc r2_d = wire_rt(&r2), r3_d = wire_rt(&r3);
        step_leader_ack(&nodes[1], &r2_d);
        step_leader_ack(&nodes[1], &r3_d);
    }
    /* Final heartbeat flush */
    for (int p = 2; p <= 3; p++) {
        RaftRpc hb = { RPC_APPEND_REQ, 1, (uint64_t)p, 1, 1, n + 1, 1, nodes[1].commit_index, 999999, 0, 0, {0} };
        RaftRpc hb_d = wire_rt(&hb);
        (void)step_follower_append(&nodes[p], &hb_d);
    }
    if (nodes[1].applied_cnt != n + 1 || nodes[2].applied_cnt != n + 1 || nodes[3].applied_cnt != n + 1 ||
        nodes[1].h1 != nodes[2].h1 || nodes[1].h1 != nodes[3].h1 ||
        nodes[1].h2 != nodes[2].h2 || nodes[1].h2 != nodes[3].h2) {
        fprintf(stderr, "commit mismatch\n"); exit(4);
    }
    Sha256 sha; sha_init(&sha);
    uint8_t rec[37];
    for (uint64_t i = 0; i < n + 1; i++) {
        const LogEntry *e = &nodes[1].log[i];
        put_u64(rec, e->index); put_u64(rec + 8, e->term);
        rec[16] = e->kind; put_u32(rec + 17, e->data_len);
        if (e->data_len) memcpy(rec + 21, e->data, e->data_len);
        sha_update(&sha, rec, 21 + e->data_len);
    }
    char hex[65]; sha_final_hex(&sha, hex);
    snprintf(out_line, out_cap, "entries=%llu committed=%llu term=%llu h1=%u h2=%u log_sha256=%s\n",
             (unsigned long long)n, (unsigned long long)nodes[1].applied_cnt,
             (unsigned long long)nodes[1].current_term, nodes[1].h1, nodes[1].h2, hex);
    for (int i = 1; i <= 3; i++) node_free(&nodes[i]);
}

static uint64_t now_ns(void) {
    struct timespec ts; clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

int main(int argc, char **argv) {
    init_crc32();
    uint64_t n = (argc >= 3) ? strtoull(argv[2], NULL, 10) : 100000ULL;
    int reps = (argc >= 4) ? atoi(argv[3]) : 3;
    if (reps < 1) reps = 1;
    const char *verify = (argc >= 5) ? argv[4] : "";
    char line[256];
    uint64_t best = UINT64_MAX;
    for (int r = 0; r < reps; r++) {
        uint64_t t0 = now_ns();
        run_once(n, line, sizeof(line));
        uint64_t dt = now_ns() - t0;
        if (dt < best) best = dt;
    }
    if (verify[0] != '\0') {
        FILE *fp = fopen(verify, "wb");
        if (!fp) return 1;
        fputs(line, fp);
        fclose(fp);
    } else {
        size_t len = strlen(line);
        if (len > 0 && line[len - 1] == '\n') line[len - 1] = '\0';
        printf("%s kernel_ns=%llu\n", line, (unsigned long long)best);
    }
    return 0;
}
