/* CAPSTONE-VTPM-V1: Live Virtual TPM 2.0 CRB MMIO Device for kvm_unified.c.
 * Implements PTP CRB transport at G_TPM_CRB_MMIO (0xd0005000, 4 KiB), all 26 CAPSTONE-VTPM-V1
 * commands with SHA-256 / HMAC-SHA256 session verification, single-writer flock(LOCK_EX | LOCK_NB),
 * bounded async host persistence worker with 3-barrier durability (fsync(tmp) -> rename -> fsync(dir)),
 * sticky terminal TPM_DIRSYNC_INDETERMINATE, and non-blocking goIdle/tpmIdle quiescence. */
#ifndef ALIENOS_VMM_TPM_H
#define ALIENOS_VMM_TPM_H

#include <errno.h>
#include <fcntl.h>
#include <libgen.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/random.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>

#include "unified.h"

/* ---- TPM 2.0 Wire Constants (matching lib/os_keystore_tpm_wire.aln) ---- */
#define VTPM_ST_NO_SESSIONS 0x8001u
#define VTPM_ST_SESSIONS 0x8002u

#define VTPM_SU_CLEAR 0x0000u
#define VTPM_SU_STATE 0x0001u

#define VTPM_ALG_AES 0x0006u
#define VTPM_ALG_KEYEDHASH 0x0008u
#define VTPM_ALG_SHA256 0x000Bu
#define VTPM_ALG_NULL 0x0010u
#define VTPM_ALG_ECC 0x0023u
#define VTPM_ALG_CFB 0x0043u
#define VTPM_ECC_NIST_P256 0x0003u

#define VTPM_SE_HMAC 0x00u
#define VTPM_SE_POLICY 0x01u

#define VTPM_RH_OWNER 0x40000001u
#define VTPM_RH_NULL 0x40000007u
#define VTPM_RS_PW 0x40000009u
#define VTPM_RH_LOCKOUT 0x4000000Au
#define VTPM_RH_ENDORSEMENT 0x4000000Bu
#define VTPM_RH_PLATFORM 0x4000000Cu

#define VTPM_RC_SUCCESS 0x00000000u
#define VTPM_RC_INITIALIZE 0x00000100u
#define VTPM_RC_FAILURE 0x00000101u
#define VTPM_RC_SEQUENCE 0x00000103u
#define VTPM_RC_HANDLE 0x0000008Bu
#define VTPM_RC_HANDLE_1 0x0000018Bu
#define VTPM_RC_COMMAND_SIZE 0x00000142u
#define VTPM_RC_COMMAND_CODE 0x00000143u
#define VTPM_RC_AUTH_FAIL 0x0000098Eu
#define VTPM_RC_BAD_AUTH 0x000009A2u
#define VTPM_RC_POLICY_FAIL 0x0000099Du
#define VTPM_RC_POLICY_CC 0x0000099Fu
#define VTPM_RC_NV_DEFINED 0x0000014Cu
#define VTPM_RC_NV_LOCKED 0x00000148u
#define VTPM_RC_NV_UNINITIALIZED 0x0000014Au
#define VTPM_RC_NV_RANGE 0x00000146u
#define VTPM_RC_NV_AUTHORIZATION 0x00000149u
#define VTPM_RC_LOCALITY 0x00000907u
#define VTPM_RC_VALUE 0x00000084u
#define VTPM_RC_SIZE 0x00000095u
#define VTPM_RC_MEMORY 0x00000902u
#define VTPM_RC_PCR_CHANGED 0x00000127u
#define VTPM_RC_REFERENCE_H0 0x00000910u

/* All 26 CAPSTONE-VTPM-V1 Command Codes */
#define VTPM_CC_EVICT_CONTROL 0x00000120u
#define VTPM_CC_NV_UNDEFINE_SPACE 0x00000122u
#define VTPM_CC_NV_DEFINE_SPACE 0x0000012Au
#define VTPM_CC_CREATE_PRIMARY 0x00000131u
#define VTPM_CC_NV_INCREMENT 0x00000134u
#define VTPM_CC_NV_WRITE 0x00000137u
#define VTPM_CC_NV_WRITELOCK 0x00000138u
#define VTPM_CC_STARTUP 0x00000144u
#define VTPM_CC_NV_READ 0x0000014Eu
#define VTPM_CC_POLICY_SECRET 0x00000151u
#define VTPM_CC_CREATE 0x00000153u
#define VTPM_CC_LOAD 0x00000157u
#define VTPM_CC_UNSEAL 0x0000015Eu
#define VTPM_CC_FLUSH_CONTEXT 0x00000165u
#define VTPM_CC_NV_READPUBLIC 0x00000169u
#define VTPM_CC_POLICY_AUTHVALUE 0x0000016Bu
#define VTPM_CC_POLICY_COMMANDCODE 0x0000016Cu
#define VTPM_CC_POLICY_OR 0x00000171u
#define VTPM_CC_READ_PUBLIC 0x00000173u
#define VTPM_CC_START_AUTH_SESSION 0x00000176u
#define VTPM_CC_GET_CAPABILITY 0x0000017Au
#define VTPM_CC_GET_RANDOM 0x0000017Bu
#define VTPM_CC_PCR_READ 0x0000017Eu
#define VTPM_CC_POLICY_PCR 0x0000017Fu
#define VTPM_CC_PCR_EXTEND 0x00000182u
#define VTPM_CC_POLICY_GET_DIGEST 0x00000189u

/* TPMA_NV attribute bits */
#define VTPMA_NV_OWNERWRITE (1u << 1)
#define VTPMA_NV_AUTHWRITE (1u << 2)
#define VTPMA_NV_POLICYWRITE (1u << 3)
#define VTPMA_NV_NT_MASK (0xFu << 4)
#define VTPMA_NV_NT_ORDINARY (0u << 4)
#define VTPMA_NV_NT_COUNTER (1u << 4)
#define VTPMA_NV_WRITELOCKED (1u << 11)
#define VTPMA_NV_WRITEDEFINE (1u << 13)
#define VTPMA_NV_OWNERREAD (1u << 17)
#define VTPMA_NV_AUTHREAD (1u << 18)
#define VTPMA_NV_POLICYREAD (1u << 19)
#define VTPMA_NV_NO_DA (1u << 25)
#define VTPMA_NV_WRITTEN (1u << 29)

/* ---- Big-Endian Wire Helpers ---- */
static inline uint16_t vtpm_be16(const uint8_t *p) { return (uint16_t)(((uint16_t)p[0] << 8) | p[1]); }
static inline uint32_t vtpm_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | p[3];
}
static inline uint64_t vtpm_be64(const uint8_t *p) {
    return ((uint64_t)vtpm_be32(p) << 32) | (uint64_t)vtpm_be32(p + 4);
}
static inline void vtpm_wr16(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v >> 8);
    p[1] = (uint8_t)(v & 0xFFu);
}
static inline void vtpm_wr32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24);
    p[1] = (uint8_t)((v >> 16) & 0xFFu);
    p[2] = (uint8_t)((v >> 8) & 0xFFu);
    p[3] = (uint8_t)(v & 0xFFu);
}
static inline void vtpm_wr64(uint8_t *p, uint64_t v) {
    vtpm_wr32(p, (uint32_t)(v >> 32));
    vtpm_wr32(p + 4, (uint32_t)(v & 0xFFFFFFFFu));
}

/* ---- Self-Contained SHA-256 & HMAC-SHA256 ---- */
typedef struct {
    uint32_t h[8];
    uint64_t bits;
    uint8_t buf[64];
    size_t len;
} vtpm_sha256_ctx;

static const uint32_t vtpm_sha256_k[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

static inline uint32_t vtpm_rotr32(uint32_t x, unsigned n) { return (x >> n) | (x << (32u - n)); }

static void vtpm_sha256_block(vtpm_sha256_ctx *c, const uint8_t b[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; i++) w[i] = vtpm_be32(b + i * 4);
    for (int i = 16; i < 64; i++) {
        uint32_t s0 = vtpm_rotr32(w[i - 15], 7) ^ vtpm_rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = vtpm_rotr32(w[i - 2], 17) ^ vtpm_rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = c->h[0], b0 = c->h[1], c0 = c->h[2], d = c->h[3];
    uint32_t e = c->h[4], f = c->h[5], g = c->h[6], h = c->h[7];
    for (int i = 0; i < 64; i++) {
        uint32_t S1 = vtpm_rotr32(e, 6) ^ vtpm_rotr32(e, 11) ^ vtpm_rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + S1 + ch + vtpm_sha256_k[i] + w[i];
        uint32_t S0 = vtpm_rotr32(a, 2) ^ vtpm_rotr32(a, 13) ^ vtpm_rotr32(a, 22);
        uint32_t maj = (a & b0) ^ (a & c0) ^ (b0 & c0);
        uint32_t t2 = S0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c0; c0 = b0; b0 = a; a = t1 + t2;
    }
    c->h[0] += a; c->h[1] += b0; c->h[2] += c0; c->h[3] += d;
    c->h[4] += e; c->h[5] += f; c->h[6] += g; c->h[7] += h;
}

static void vtpm_sha256_init(vtpm_sha256_ctx *c) {
    c->h[0] = 0x6a09e667u; c->h[1] = 0xbb67ae85u; c->h[2] = 0x3c6ef372u; c->h[3] = 0xa54ff53au;
    c->h[4] = 0x510e527fu; c->h[5] = 0x9b05688cu; c->h[6] = 0x1f83d9abu; c->h[7] = 0x5be0cd19u;
    c->bits = 0;
    c->len = 0;
}

static void vtpm_sha256_update(vtpm_sha256_ctx *c, const void *data, size_t n) {
    const uint8_t *p = (const uint8_t *)data;
    c->bits += (uint64_t)n * 8u;
    while (n > 0) {
        size_t take = 64u - c->len;
        if (take > n) take = n;
        memcpy(c->buf + c->len, p, take);
        c->len += take;
        p += take;
        n -= take;
        if (c->len == 64u) {
            vtpm_sha256_block(c, c->buf);
            c->len = 0;
        }
    }
}

static void vtpm_sha256_final(vtpm_sha256_ctx *c, uint8_t out[32]) {
    uint64_t bits = c->bits;
    uint8_t pad = 0x80u;
    vtpm_sha256_update(c, &pad, 1);
    uint8_t zero = 0;
    while (c->len != 56u) vtpm_sha256_update(c, &zero, 1);
    uint8_t lenb[8];
    vtpm_wr64(lenb, bits);
    vtpm_sha256_update(c, lenb, 8);
    for (int i = 0; i < 8; i++) vtpm_wr32(out + i * 4, c->h[i]);
}

static void vtpm_sha256(const void *data, size_t n, uint8_t out[32]) {
    vtpm_sha256_ctx c;
    vtpm_sha256_init(&c);
    vtpm_sha256_update(&c, data, n);
    vtpm_sha256_final(&c, out);
}

static void vtpm_hmac_sha256(const uint8_t *key, size_t klen, const uint8_t *msg, size_t mlen, uint8_t out[32]) {
    uint8_t kblk[64];
    memset(kblk, 0, sizeof kblk);
    if (klen > 64u) vtpm_sha256(key, klen, kblk);
    else if (klen > 0) memcpy(kblk, key, klen);
    uint8_t ipad[64], opad[64];
    for (int i = 0; i < 64; i++) {
        ipad[i] = kblk[i] ^ 0x36u;
        opad[i] = kblk[i] ^ 0x5cu;
    }
    uint8_t inner[32];
    vtpm_sha256_ctx c;
    vtpm_sha256_init(&c);
    vtpm_sha256_update(&c, ipad, 64);
    if (mlen > 0) vtpm_sha256_update(&c, msg, mlen);
    vtpm_sha256_final(&c, inner);
    vtpm_sha256_init(&c);
    vtpm_sha256_update(&c, opad, 64);
    vtpm_sha256_update(&c, inner, 32);
    vtpm_sha256_final(&c, out);
}

static int vtpm_ct_eq(const uint8_t *a, const uint8_t *b, size_t n) {
    uint8_t d = 0;
    for (size_t i = 0; i < n; i++) d |= (uint8_t)(a[i] ^ b[i]);
    return d == 0;
}

/* ---- Persistent & Volatile vTPM State ---- */
#define VTPM_MAX_PERSIST_OBJ 8
#define VTPM_MAX_NV 16
#define VTPM_MAX_TRANS_OBJ 8
#define VTPM_MAX_SESSIONS 8
#define VTPM_MAX_PUB_LEN 256
#define VTPM_MAX_SENS_LEN 128
#define VTPM_MAX_NV_DATA 256
#define VTPM_FILE_MAGIC "AOSVTPM1"

typedef struct {
    uint32_t used;
    uint32_t handle;
    uint32_t parent_handle;
    uint16_t alg_type;
    uint16_t name_alg;
    uint32_t obj_attrs;
    uint32_t pub_len;
    uint32_t sens_len;
    uint32_t policy_len;
    uint8_t auth_policy[32];
    uint8_t pub_area[VTPM_MAX_PUB_LEN];
    uint8_t name[34]; /* u16(SHA256) || sha256(pub_area) */
    uint8_t sens_data[VTPM_MAX_SENS_LEN];
} vtpm_obj_t;

typedef struct {
    uint32_t used;
    uint32_t handle;
    uint16_t name_alg;
    uint16_t data_size;
    uint32_t attrs;
    uint32_t policy_len;
    uint8_t auth_policy[32];
    uint8_t data[VTPM_MAX_NV_DATA];
    uint64_t counter_val;
} vtpm_nv_t;

typedef struct {
    char magic[8];
    uint32_t version;
    uint32_t reserved;
    uint64_t durable_seq;
    uint64_t nv_counter_base;
    uint64_t rng_ctr;
    vtpm_obj_t persist_objs[VTPM_MAX_PERSIST_OBJ];
    vtpm_nv_t nvs[VTPM_MAX_NV];
} vtpm_nv_state_t;

typedef struct {
    int used;
    uint32_t handle;
    uint8_t session_type; /* VTPM_SE_HMAC or VTPM_SE_POLICY */
    uint8_t nonce_tpm[32];
    uint8_t nonce_caller[32];
    uint8_t policy_digest[32];
    uint32_t policy_cc;
    int policy_cc_set;
    int policy_auth_value;
    int pcr_checked;
    uint32_t pcr_update_ctr_snap;
    uint8_t pcr_sel_mask[3];
    uint8_t pcr_dig_snap[32];
} vtpm_session_t;

typedef struct {
    int present;
    char path[512];
    char lock_path[528];
    char tmp_path[528];
    char dir_path[512];
    int lock_fd;
    int dir_fd;

    /* Deterministic test seed vs host getrandom(2) */
    int has_seed;
    uint8_t seed[32];

    /* Test-only fault injection flags */
    int inject_timeout;
    int inject_tamper;
    int inject_dirsync_fail;
    int inject_stall_ms;

    /* Host synchronization */
    pthread_mutex_t lock;
    pthread_cond_t cond;
    pthread_t worker;
    int worker_running;
    int worker_stop;
    int worker_busy;

    /* Confirmed durable state vs working state */
    vtpm_nv_state_t durable_nv;
    uint64_t durable_seq;
    uint64_t live_rng_ctr;
    int dirsync_indeterminate;

    /* Volatile TPM state */
    int started;
    uint32_t pcr_update_ctr;
    uint8_t pcrs[24][32];
    vtpm_obj_t trans_objs[VTPM_MAX_TRANS_OBJ];
    vtpm_session_t sessions[VTPM_MAX_SESSIONS];

    /* CRB registers */
    uint32_t loc_assigned;
    uint32_t cmd_ready;
    uint32_t tpm_sts;
    uint32_t tpm_idle;
    uint32_t ctrl_start;
    uint32_t go_idle_req;
    uint64_t reset_gen;
    uint8_t data_buf[TPM_CRB_DATA_BUFFER_SIZE];

    /* Pending worker request */
    int req_pending;
    uint64_t req_gen;
    uint32_t req_len;
    uint8_t req_buf[TPM_CRB_DATA_BUFFER_SIZE];
} vtpm_dev_t;

static vtpm_dev_t g_vtpm;

/* ---- RNG helper (host getrandom or deterministic --tpm-seed; fails closed on error) ---- */
static int vtpm_get_random_bytes(vtpm_dev_t *t, vtpm_nv_state_t *nv, uint8_t *out, size_t n) {
    (void)nv;
    if (t->has_seed) {
        size_t off = 0;
        while (off < n) {
            uint64_t ctr = __atomic_fetch_add(&t->live_rng_ctr, 1u, __ATOMIC_RELAXED);
            uint8_t in[40], dig[32];
            memcpy(in, t->seed, 32);
            vtpm_wr64(in + 32, ctr);
            vtpm_sha256(in, sizeof in, dig);
            size_t take = n - off;
            if (take > 32u) take = 32u;
            memcpy(out + off, dig, take);
            off += take;
        }
        return 0;
    }
    size_t off = 0;
    while (off < n) {
        ssize_t r = getrandom(out + off, n - off, 0);
        if (r > 0) off += (size_t)r;
        else if (r < 0 && errno == EINTR) continue;
        else return -1;
    }
    return 0;
}

/* ---- Name & Public Area Helpers ---- */
static void vtpm_compute_obj_name(vtpm_obj_t *o) {
    vtpm_wr16(o->name, VTPM_ALG_SHA256);
    vtpm_sha256(o->pub_area, o->pub_len, o->name + 2);
}

static size_t vtpm_encode_nv_public(const vtpm_nv_t *nv, uint8_t *out) {
    size_t p = 0;
    vtpm_wr32(out + p, nv->handle); p += 4;
    vtpm_wr16(out + p, nv->name_alg); p += 2;
    vtpm_wr32(out + p, nv->attrs); p += 4;
    vtpm_wr16(out + p, (uint16_t)nv->policy_len); p += 2;
    if (nv->policy_len > 0) {
        memcpy(out + p, nv->auth_policy, nv->policy_len);
        p += nv->policy_len;
    }
    vtpm_wr16(out + p, nv->data_size); p += 2;
    return p;
}

static void vtpm_compute_nv_name(const vtpm_nv_t *nv, uint8_t name_out[34]) {
    uint8_t pub[128];
    size_t plen = vtpm_encode_nv_public(nv, pub);
    vtpm_wr16(name_out, VTPM_ALG_SHA256);
    vtpm_sha256(pub, plen, name_out + 2);
}

static vtpm_obj_t *vtpm_find_obj(vtpm_dev_t *t, vtpm_nv_state_t *nv, uint32_t handle) {
    if ((handle >> 24) == 0x81u) {
        for (int i = 0; i < VTPM_MAX_PERSIST_OBJ; i++)
            if (nv->persist_objs[i].used && nv->persist_objs[i].handle == handle) return &nv->persist_objs[i];
    } else if ((handle >> 24) == 0x80u) {
        for (int i = 0; i < VTPM_MAX_TRANS_OBJ; i++)
            if (t->trans_objs[i].used && t->trans_objs[i].handle == handle) return &t->trans_objs[i];
    }
    return NULL;
}

static vtpm_nv_t *vtpm_find_nv(vtpm_nv_state_t *nv, uint32_t handle) {
    for (int i = 0; i < VTPM_MAX_NV; i++)
        if (nv->nvs[i].used && nv->nvs[i].handle == handle) return &nv->nvs[i];
    return NULL;
}

static vtpm_session_t *vtpm_find_session(vtpm_dev_t *t, uint32_t handle) {
    for (int i = 0; i < VTPM_MAX_SESSIONS; i++)
        if (t->sessions[i].used && t->sessions[i].handle == handle) return &t->sessions[i];
    return NULL;
}

static size_t vtpm_handle_name(vtpm_dev_t *t, vtpm_nv_state_t *nv, uint32_t h, uint8_t out[34]) {
    uint8_t ht = (uint8_t)(h >> 24);
    if (ht == 0x40u || ht == 0x00u) {
        vtpm_wr32(out, h);
        return 4;
    }
    if (ht == 0x01u) {
        vtpm_nv_t *n = vtpm_find_nv(nv, h);
        if (n) {
            vtpm_compute_nv_name(n, out);
            return 34;
        }
    }
    if (ht == 0x80u || ht == 0x81u) {
        vtpm_obj_t *o = vtpm_find_obj(t, nv, h);
        if (o) {
            memcpy(out, o->name, 34);
            return 34;
        }
    }
    vtpm_wr32(out, h);
    return 4;
}

/* ---- Atomic 3-Barrier Persistence ---- */
static int vtpm_persist_nv(vtpm_dev_t *t, const vtpm_nv_state_t *nv) {
    if (t->dirsync_indeterminate) return -1;

    /* Barrier 1: write temp file + fsync(tmp_fd) (L-7: O_EXCL | O_NOFOLLOW after unlink). */
    (void)unlink(t->tmp_path);
    int fd = open(t->tmp_path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW, 0600);
    if (fd < 0) return -1;
    const uint8_t *p = (const uint8_t *)nv;
    size_t rem = sizeof(*nv);
    while (rem > 0) {
        ssize_t w = write(fd, p, rem);
        if (w < 0) {
            if (errno == EINTR) continue;
            close(fd);
            return -1;
        }
        p += (size_t)w;
        rem -= (size_t)w;
    }
    if (fsync(fd) != 0) {
        close(fd);
        return -1;
    }
    if (close(fd) != 0) return -1;

    /* Barrier 2: atomic rename(tmp, path) */
    if (rename(t->tmp_path, t->path) != 0) return -1;

    /* Barrier 3: fsync(parent_dir_fd) (fault-injectable via --inject-tpm-dirsync-fail) */
    if (t->inject_dirsync_fail || fsync(t->dir_fd) != 0) {
        t->dirsync_indeterminate = 1;
        return -1;
    }
    return 0;
}

/* ---- Response Builders ---- */
static uint32_t vtpm_build_err(uint8_t *rsp, uint32_t rc) {
    vtpm_wr16(rsp, VTPM_ST_NO_SESSIONS);
    vtpm_wr32(rsp + 2, 10u);
    vtpm_wr32(rsp + 6, rc);
    return 10u;
}

static uint32_t vtpm_build_rsp(vtpm_dev_t *t, vtpm_nv_state_t *nv, uint8_t *rsp, uint32_t cc,
                               int has_sess, vtpm_session_t *sess, uint8_t sess_attrs,
                               const uint8_t *handles, size_t hlen,
                               const uint8_t *params, size_t plen) {
    if (!has_sess) {
        uint32_t total = (uint32_t)(10u + hlen + plen);
        vtpm_wr16(rsp, VTPM_ST_NO_SESSIONS);
        vtpm_wr32(rsp + 2, total);
        vtpm_wr32(rsp + 6, VTPM_RC_SUCCESS);
        if (hlen > 0) memcpy(rsp + 10, handles, hlen);
        if (plen > 0) memcpy(rsp + 10 + hlen, params, plen);
        return total;
    }
    /* Session response: tag(2) size(4) rc(4) handles(hlen) paramSize(4) params(plen) nonceTPM(2+N) attrs(1) hmac(2+M) */
    size_t pos = 10;
    if (hlen > 0) {
        memcpy(rsp + pos, handles, hlen);
        pos += hlen;
    }
    vtpm_wr32(rsp + pos, (uint32_t)plen);
    pos += 4;
    if (plen > 0) {
        memcpy(rsp + pos, params, plen);
        pos += plen;
    }
    if (sess != NULL) {
        /* Refresh nonceTPM (fail closed if host CSPRNG fails). */
        if (vtpm_get_random_bytes(t, nv, sess->nonce_tpm, 32) != 0)
            return vtpm_build_err(rsp, VTPM_RC_FAILURE);
        vtpm_wr16(rsp + pos, 32u); pos += 2;
        memcpy(rsp + pos, sess->nonce_tpm, 32); pos += 32;
        rsp[pos++] = sess_attrs;
        /* rpHash = SHA256(u32_be(0) || u32_be(cc) || params) */
        uint8_t rph[32], hdr[8];
        vtpm_wr32(hdr, 0u);
        vtpm_wr32(hdr + 4, cc);
        vtpm_sha256_ctx sc;
        vtpm_sha256_init(&sc);
        vtpm_sha256_update(&sc, hdr, 8);
        if (plen > 0) vtpm_sha256_update(&sc, params, plen);
        vtpm_sha256_final(&sc, rph);
        /* rsp_hmac = HMAC_SHA256("", rpHash || nonceTPM || nonceCaller || u8(attrs)) */
        uint8_t msg[32 + 32 + 32 + 1], hmac[32];
        memcpy(msg, rph, 32);
        memcpy(msg + 32, sess->nonce_tpm, 32);
        memcpy(msg + 64, sess->nonce_caller, 32);
        msg[96] = sess_attrs;
        vtpm_hmac_sha256(NULL, 0, msg, sizeof msg, hmac);
        if (t->inject_tamper) hmac[0] ^= 0xFFu;
        vtpm_wr16(rsp + pos, 32u); pos += 2;
        memcpy(rsp + pos, hmac, 32); pos += 32;
        if (!(sess_attrs & 1u)) sess->used = 0; /* flush session if continueSession == 0 */
    } else {
        /* TPM_RS_PW response auth: empty nonce, attrs, empty hmac */
        vtpm_wr16(rsp + pos, 0u); pos += 2;
        rsp[pos++] = sess_attrs;
        vtpm_wr16(rsp + pos, 0u); pos += 2;
    }
    vtpm_wr16(rsp, VTPM_ST_SESSIONS);
    vtpm_wr32(rsp + 2, (uint32_t)pos);
    vtpm_wr32(rsp + 6, VTPM_RC_SUCCESS);
    return (uint32_t)pos;
}

/* Verify PolicyPCR freshness (pcrUpdateCounter + current PCR digest match). */
static int vtpm_check_policy_pcr(const vtpm_dev_t *t, const vtpm_session_t *sess) {
    if (!sess->pcr_checked) return 1;
    if (sess->pcr_update_ctr_snap != t->pcr_update_ctr) return 0;
    vtpm_sha256_ctx psc;
    vtpm_sha256_init(&psc);
    for (int idx = 0; idx < 24; idx++) {
        if (sess->pcr_sel_mask[idx / 8] & (1u << (idx % 8)))
            vtpm_sha256_update(&psc, t->pcrs[idx], 32);
    }
    uint8_t cur_pcr_dig[32];
    vtpm_sha256_final(&psc, cur_pcr_dig);
    return vtpm_ct_eq(cur_pcr_dig, sess->pcr_dig_snap, 32);
}

/* ---- Command Execution Engine (All 26 Commands) ---- */
static uint32_t vtpm_exec_cmd(vtpm_dev_t *t, vtpm_nv_state_t *nv, const uint8_t *cmd, uint32_t cmd_len,
                              uint8_t *rsp, int *mutated_nv) {
    *mutated_nv = 0;
    if (cmd_len < 10u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
    uint16_t tag = vtpm_be16(cmd);
    uint32_t sz = vtpm_be32(cmd + 2);
    uint32_t cc = vtpm_be32(cmd + 6);
    if (sz != cmd_len || (tag != VTPM_ST_NO_SESSIONS && tag != VTPM_ST_SESSIONS))
        return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);

    /* Determine number of command handles */
    int nhandles = 0;
    switch (cc) {
    case VTPM_CC_STARTUP:
    case VTPM_CC_GET_CAPABILITY:
    case VTPM_CC_GET_RANDOM:
    case VTPM_CC_PCR_READ:
    case VTPM_CC_FLUSH_CONTEXT:
        nhandles = 0; break;
    case VTPM_CC_CREATE_PRIMARY:
    case VTPM_CC_CREATE:
    case VTPM_CC_LOAD:
    case VTPM_CC_READ_PUBLIC:
    case VTPM_CC_UNSEAL:
    case VTPM_CC_NV_DEFINE_SPACE:
    case VTPM_CC_NV_READPUBLIC:
    case VTPM_CC_PCR_EXTEND:
    case VTPM_CC_POLICY_PCR:
    case VTPM_CC_POLICY_AUTHVALUE:
    case VTPM_CC_POLICY_COMMANDCODE:
    case VTPM_CC_POLICY_OR:
    case VTPM_CC_POLICY_GET_DIGEST:
        nhandles = 1; break;
    case VTPM_CC_START_AUTH_SESSION:
    case VTPM_CC_EVICT_CONTROL:
    case VTPM_CC_NV_UNDEFINE_SPACE:
    case VTPM_CC_NV_READ:
    case VTPM_CC_NV_WRITE:
    case VTPM_CC_NV_INCREMENT:
    case VTPM_CC_NV_WRITELOCK:
    case VTPM_CC_POLICY_SECRET:
        nhandles = 2; break;
    default:
        return vtpm_build_err(rsp, VTPM_RC_COMMAND_CODE);
    }

    size_t pos = 10u;
    if (pos + (size_t)nhandles * 4u > cmd_len) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
    uint32_t h[2] = {0, 0};
    for (int i = 0; i < nhandles; i++) {
        h[i] = vtpm_be32(cmd + pos);
        pos += 4u;
    }

    /* Parse optional authorization area */
    int has_sess = (tag == VTPM_ST_SESSIONS);
    vtpm_session_t *sess = NULL;
    uint32_t auth_handle = 0;
    uint8_t sess_attrs = 0;
    uint8_t cmd_hmac[32];
    uint16_t cmd_hmac_len = 0;
    uint8_t cmd_nonce[32];
    uint16_t cmd_nonce_len = 0;

    if (has_sess) {
        if (pos + 4u > cmd_len) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t auth_sz = vtpm_be32(cmd + pos);
        pos += 4u;
        if (auth_sz < 9u || pos + auth_sz > cmd_len) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        size_t ap = pos;
        auth_handle = vtpm_be32(cmd + ap); ap += 4u;
        cmd_nonce_len = vtpm_be16(cmd + ap); ap += 2u;
        if (cmd_nonce_len > 32u || ap + cmd_nonce_len + 3u > pos + auth_sz)
            return vtpm_build_err(rsp, VTPM_RC_SIZE);
        if (cmd_nonce_len > 0) memcpy(cmd_nonce, cmd + ap, cmd_nonce_len);
        ap += cmd_nonce_len;
        sess_attrs = cmd[ap++];
        cmd_hmac_len = vtpm_be16(cmd + ap); ap += 2u;
        if (cmd_hmac_len > 32u || ap + cmd_hmac_len > pos + auth_sz)
            return vtpm_build_err(rsp, VTPM_RC_SIZE);
        if (cmd_hmac_len > 0) memcpy(cmd_hmac, cmd + ap, cmd_hmac_len);
        pos += auth_sz;
    }

    const uint8_t *params = cmd + pos;
    size_t plen = cmd_len - pos;

    /* Verify authorization session:
     * Security boundary per docs/ALIEN-OS-CAPSTONE-V21-DESIGN.md Section 2.2:
     *   - G_TPM_CRB_MMIO (0xd0005000) is identity-mapped strictly in Ring-0 kernel page tables
     *     (NEVER mapped into any Ring-3 CR3; enforced by NEG-12), so only Ring-0 TCB accesses CRB.
     *   - Owner hierarchy authValue is empty (0 bytes) within this trusted-VMM profile; password
     *     sessions (VTPM_RS_PW) MUST carry a 0-byte password (non-empty bogus auth fails closed),
     *     and TPM_H_SEED unseal / TPM_H_CTR_SVN increment additionally enforce TPM_SE_POLICY SHA-256 digests. */
    if (has_sess && auth_handle == VTPM_RS_PW) {
        if (cmd_hmac_len != 0u) return vtpm_build_err(rsp, VTPM_RC_AUTH_FAIL);
    }
    if (has_sess && auth_handle != VTPM_RS_PW) {
        sess = vtpm_find_session(t, auth_handle);
        if (!sess) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (cmd_nonce_len > 0) {
            memset(sess->nonce_caller, 0, 32);
            memcpy(sess->nonce_caller, cmd_nonce, cmd_nonce_len);
        }
        if (sess->session_type == VTPM_SE_HMAC) {
            if (cmd_hmac_len != 32u) return vtpm_build_err(rsp, VTPM_RC_AUTH_FAIL);
            uint8_t cph[32], cc_be[4];
            vtpm_wr32(cc_be, cc);
            vtpm_sha256_ctx sc;
            vtpm_sha256_init(&sc);
            vtpm_sha256_update(&sc, cc_be, 4);
            for (int i = 0; i < nhandles; i++) {
                uint8_t hname[34];
                size_t hn = vtpm_handle_name(t, nv, h[i], hname);
                vtpm_sha256_update(&sc, hname, hn);
            }
            if (plen > 0) vtpm_sha256_update(&sc, params, plen);
            vtpm_sha256_final(&sc, cph);
            uint8_t msg[32 + 32 + 32 + 1], exp_hmac[32];
            memcpy(msg, cph, 32);
            memcpy(msg + 32, sess->nonce_caller, 32);
            memcpy(msg + 64, sess->nonce_tpm, 32);
            msg[96] = sess_attrs;
            vtpm_hmac_sha256(NULL, 0, msg, sizeof msg, exp_hmac);
            if (!vtpm_ct_eq(exp_hmac, cmd_hmac, 32)) return vtpm_build_err(rsp, VTPM_RC_BAD_AUTH);
        }
    }

    /* Require Startup before non-Startup commands */
    if (cc != VTPM_CC_STARTUP && !t->started) return vtpm_build_err(rsp, VTPM_RC_INITIALIZE);

    /* Reject NV / persistent commands cleanly when terminal TPM_DIRSYNC_INDETERMINATE is latched
     * so stale durable_nv is NEVER served as settlement evidence (V2.1 §2.2 R4-02 / R8-01). */
    if (t->dirsync_indeterminate &&
        (cc == VTPM_CC_NV_READ || cc == VTPM_CC_NV_WRITE || cc == VTPM_CC_NV_INCREMENT ||
         cc == VTPM_CC_NV_WRITELOCK || cc == VTPM_CC_NV_DEFINE_SPACE || cc == VTPM_CC_NV_UNDEFINE_SPACE ||
         cc == VTPM_CC_NV_READPUBLIC || cc == VTPM_CC_EVICT_CONTROL)) {
        return vtpm_build_err(rsp, VTPM_RC_FAILURE);
    }

    /* ---- Dispatch all 26 commands ---- */
    switch (cc) {
    case VTPM_CC_STARTUP: {
        if (plen < 2u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        /* C1 / H-1: Reject duplicate TPM2_Startup once started (never wipe PCRs post-Startup). */
        if (t->started != 0) return vtpm_build_err(rsp, VTPM_RC_INITIALIZE);
        uint16_t su = vtpm_be16(params);
        /* Reject SU_STATE when no saved state exists (VTPM_RC_INITIALIZE). */
        if (su == VTPM_SU_STATE) return vtpm_build_err(rsp, VTPM_RC_INITIALIZE);
        if (su != VTPM_SU_CLEAR) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        memset(t->pcrs, 0, sizeof t->pcrs);
        memset(t->trans_objs, 0, sizeof t->trans_objs);
        memset(t->sessions, 0, sizeof t->sessions);
        t->pcr_update_ctr = 1u;
        t->started = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_GET_CAPABILITY: {
        if (plen < 12u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t cap = vtpm_be32(params);
        uint32_t prop = vtpm_be32(params + 4);
        uint32_t cnt = vtpm_be32(params + 8);
        uint8_t out[256];
        size_t op = 0;
        out[op++] = 0; /* moreData = NO */
        vtpm_wr32(out + op, cap); op += 4;
        if (cap == 1u) { /* TPM_CAP_HANDLES */
            uint32_t found[32];
            uint32_t nf = 0;
            uint8_t ht = (uint8_t)(prop >> 24);
            if (ht == 0x81u) {
                for (int i = 0; i < VTPM_MAX_PERSIST_OBJ && nf < cnt && nf < 32; i++)
                    if (nv->persist_objs[i].used && nv->persist_objs[i].handle >= prop)
                        found[nf++] = nv->persist_objs[i].handle;
            } else if (ht == 0x01u) {
                for (int i = 0; i < VTPM_MAX_NV && nf < cnt && nf < 32; i++)
                    if (nv->nvs[i].used && nv->nvs[i].handle >= prop)
                        found[nf++] = nv->nvs[i].handle;
            }
            vtpm_wr32(out + op, nf); op += 4;
            for (uint32_t i = 0; i < nf; i++) { vtpm_wr32(out + op, found[i]); op += 4; }
        } else {
            vtpm_wr32(out + op, 1u); op += 4;
            vtpm_wr32(out + op, prop); op += 4;
            vtpm_wr32(out + op, 0u); op += 4;
        }
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, op);
    }

    case VTPM_CC_GET_RANDOM: {
        if (plen < 2u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint16_t req = vtpm_be16(params);
        if (req > 64u) req = 64u;
        uint8_t out[66];
        vtpm_wr16(out, req);
        if (req > 0 && vtpm_get_random_bytes(t, nv, out + 2, req) != 0)
            return vtpm_build_err(rsp, VTPM_RC_FAILURE);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, (size_t)req + 2u);
    }

    case VTPM_CC_START_AUTH_SESSION: {
        if (plen < 6u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        size_t p = 0;
        uint16_t nc_len = vtpm_be16(params + p); p += 2;
        if (nc_len > 32u || p + nc_len + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        const uint8_t *nc = params + p; p += nc_len;
        uint16_t salt_len = vtpm_be16(params + p); p += 2;
        if (p + salt_len + 1u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        p += salt_len;
        uint8_t stype = params[p++];
        if (stype != VTPM_SE_HMAC && stype != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        int slot = -1;
        for (int i = 0; i < VTPM_MAX_SESSIONS; i++) if (!t->sessions[i].used) { slot = i; break; }
        if (slot < 0) return vtpm_build_err(rsp, VTPM_RC_MEMORY);
        vtpm_session_t *s = &t->sessions[slot];
        memset(s, 0, sizeof *s);
        s->used = 1;
        s->session_type = stype;
        s->handle = (stype == VTPM_SE_HMAC ? 0x02000000u : 0x03000000u) + (uint32_t)slot;
        if (nc_len > 0) memcpy(s->nonce_caller, nc, nc_len);
        if (vtpm_get_random_bytes(t, nv, s->nonce_tpm, 32) != 0) {
            s->used = 0;
            return vtpm_build_err(rsp, VTPM_RC_FAILURE);
        }
        uint8_t hb[4], pb[34];
        vtpm_wr32(hb, s->handle);
        vtpm_wr16(pb, 32u);
        memcpy(pb + 2, s->nonce_tpm, 32);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, hb, 4, pb, 34);
    }

    case VTPM_CC_FLUSH_CONTEXT: {
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t fh = vtpm_be32(params);
        vtpm_session_t *fs = vtpm_find_session(t, fh);
        if (fs) { fs->used = 0; return vtpm_build_rsp(t, nv, rsp, cc, 0, NULL, 0, NULL, 0, NULL, 0); }
        if ((fh >> 24) == 0x80u) {
            vtpm_obj_t *fo = vtpm_find_obj(t, nv, fh);
            if (fo) { fo->used = 0; return vtpm_build_rsp(t, nv, rsp, cc, 0, NULL, 0, NULL, 0, NULL, 0); }
        }
        return vtpm_build_err(rsp, VTPM_RC_HANDLE);
    }

    case VTPM_CC_POLICY_PCR: {
        vtpm_session_t *ps = vtpm_find_session(t, h[0]);
        if (!ps || ps->session_type != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (plen < 6u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        size_t p = 0;
        uint16_t dlen = vtpm_be16(params + p); p += 2;
        if (p + dlen + 4u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        const uint8_t *exp_dig = params + p; p += dlen;
        const uint8_t *sel_ptr = params + p;
        size_t sel_len = plen - p;
        uint32_t sel_cnt = vtpm_be32(sel_ptr);
        if (sel_cnt != 1u || sel_len < 10u) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        uint8_t bmsz = sel_ptr[6];
        if (bmsz < 3u || sel_len < 7u + bmsz) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        /* Compute actual PCR digest over selected PCRs */
        vtpm_sha256_ctx sc;
        vtpm_sha256_init(&sc);
        for (int idx = 0; idx < 24; idx++) {
            if (sel_ptr[7 + (idx / 8)] & (1u << (idx % 8)))
                vtpm_sha256_update(&sc, t->pcrs[idx], 32);
        }
        uint8_t cur_dig[32];
        vtpm_sha256_final(&sc, cur_dig);
        if (dlen > 0 && (dlen != 32u || !vtpm_ct_eq(cur_dig, exp_dig, 32)))
            return vtpm_build_err(rsp, VTPM_RC_VALUE);
        /* Snapshot PCR update counter & selection for enforcement at TPM2_Unseal. */
        ps->pcr_checked = 1;
        ps->pcr_update_ctr_snap = t->pcr_update_ctr;
        memcpy(ps->pcr_sel_mask, sel_ptr + 7, 3);
        memcpy(ps->pcr_dig_snap, cur_dig, 32);
        /* policyDigest = SHA256(oldDigest || u32_be(TPM_CC_PolicyPCR) || pcrs_sel || cur_dig) */
        uint8_t cc_be[4];
        vtpm_wr32(cc_be, VTPM_CC_POLICY_PCR);
        vtpm_sha256_init(&sc);
        vtpm_sha256_update(&sc, ps->policy_digest, 32);
        vtpm_sha256_update(&sc, cc_be, 4);
        vtpm_sha256_update(&sc, sel_ptr, sel_len);
        vtpm_sha256_update(&sc, cur_dig, 32);
        vtpm_sha256_final(&sc, ps->policy_digest);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_POLICY_SECRET: {
        vtpm_session_t *ps = vtpm_find_session(t, h[1]);
        if (!ps || ps->session_type != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        uint8_t cc_be[4], hname[34];
        vtpm_wr32(cc_be, VTPM_CC_POLICY_SECRET);
        size_t hn = vtpm_handle_name(t, nv, h[0], hname);
        vtpm_sha256_ctx sc;
        vtpm_sha256_init(&sc);
        vtpm_sha256_update(&sc, ps->policy_digest, 32);
        vtpm_sha256_update(&sc, cc_be, 4);
        vtpm_sha256_update(&sc, hname, hn);
        vtpm_sha256_final(&sc, ps->policy_digest);
        /* Return empty timeout (2B) + null ticket (tag 0x8023, hierarchy 0x40000007, 2B empty digest) */
        uint8_t out[10];
        vtpm_wr16(out, 0u);
        vtpm_wr16(out + 2, 0x8023u);
        vtpm_wr32(out + 4, VTPM_RH_NULL);
        vtpm_wr16(out + 8, 0u);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, sizeof out);
    }

    case VTPM_CC_POLICY_AUTHVALUE: {
        vtpm_session_t *ps = vtpm_find_session(t, h[0]);
        if (!ps || ps->session_type != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        ps->policy_auth_value = 1;
        uint8_t cc_be[4];
        vtpm_wr32(cc_be, VTPM_CC_POLICY_AUTHVALUE);
        vtpm_sha256_ctx sc;
        vtpm_sha256_init(&sc);
        vtpm_sha256_update(&sc, ps->policy_digest, 32);
        vtpm_sha256_update(&sc, cc_be, 4);
        vtpm_sha256_final(&sc, ps->policy_digest);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_POLICY_COMMANDCODE: {
        vtpm_session_t *ps = vtpm_find_session(t, h[0]);
        if (!ps || ps->session_type != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t code = vtpm_be32(params);
        ps->policy_cc = code;
        ps->policy_cc_set = 1;
        uint8_t cc_be[4], code_be[4];
        vtpm_wr32(cc_be, VTPM_CC_POLICY_COMMANDCODE);
        vtpm_wr32(code_be, code);
        vtpm_sha256_ctx sc;
        vtpm_sha256_init(&sc);
        vtpm_sha256_update(&sc, ps->policy_digest, 32);
        vtpm_sha256_update(&sc, cc_be, 4);
        vtpm_sha256_update(&sc, code_be, 4);
        vtpm_sha256_final(&sc, ps->policy_digest);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_POLICY_OR: {
        vtpm_session_t *ps = vtpm_find_session(t, h[0]);
        if (!ps || ps->session_type != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t cnt = vtpm_be32(params);
        size_t p = 4u;
        int matched = 0;
        vtpm_sha256_ctx sc;
        vtpm_sha256_init(&sc);
        uint8_t zeros[32], cc_be[4];
        memset(zeros, 0, 32);
        vtpm_wr32(cc_be, VTPM_CC_POLICY_OR);
        vtpm_sha256_update(&sc, zeros, 32);
        vtpm_sha256_update(&sc, cc_be, 4);
        for (uint32_t i = 0; i < cnt; i++) {
            if (p + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
            uint16_t dl = vtpm_be16(params + p); p += 2u;
            if (p + dl > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
            if (dl == 32u && vtpm_ct_eq(params + p, ps->policy_digest, 32)) matched = 1;
            vtpm_sha256_update(&sc, params + p, dl);
            p += dl;
        }
        if (!matched) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        vtpm_sha256_final(&sc, ps->policy_digest);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_POLICY_GET_DIGEST: {
        vtpm_session_t *ps = vtpm_find_session(t, h[0]);
        if (!ps || ps->session_type != VTPM_SE_POLICY) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        uint8_t out[34];
        vtpm_wr16(out, 32u);
        memcpy(out + 2, ps->policy_digest, 32);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, 34);
    }

    case VTPM_CC_CREATE_PRIMARY: {
        size_t p = 0;
        if (p + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        uint16_t sens_len = vtpm_be16(params + p); p += 2u;
        if (p + sens_len + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        p += sens_len;
        uint16_t pub_len = vtpm_be16(params + p); p += 2u;
        if (pub_len < 12u || pub_len > VTPM_MAX_PUB_LEN || p + pub_len > plen)
            return vtpm_build_err(rsp, VTPM_RC_SIZE);
        int slot = -1;
        for (int i = 0; i < VTPM_MAX_TRANS_OBJ; i++) if (!t->trans_objs[i].used) { slot = i; break; }
        if (slot < 0) return vtpm_build_err(rsp, VTPM_RC_MEMORY);
        vtpm_obj_t *o = &t->trans_objs[slot];
        memset(o, 0, sizeof *o);
        o->used = 1;
        o->handle = 0x80000000u + (uint32_t)slot;
        o->parent_handle = h[0];
        o->pub_len = pub_len;
        memcpy(o->pub_area, params + p, pub_len);
        o->alg_type = vtpm_be16(o->pub_area);
        o->name_alg = vtpm_be16(o->pub_area + 2);
        o->obj_attrs = vtpm_be32(o->pub_area + 4);
        uint16_t pol_len = vtpm_be16(o->pub_area + 8);
        if (pol_len <= 32u && 10u + pol_len <= pub_len) {
            o->policy_len = pol_len;
            memcpy(o->auth_policy, o->pub_area + 10, pol_len);
        }
        vtpm_compute_obj_name(o);
        uint8_t hb[4], out[512];
        vtpm_wr32(hb, o->handle);
        size_t op = 0;
        vtpm_wr16(out + op, (uint16_t)o->pub_len); op += 2;
        memcpy(out + op, o->pub_area, o->pub_len); op += o->pub_len;
        vtpm_wr16(out + op, 0u); op += 2; /* creationData */
        vtpm_wr16(out + op, 32u); op += 2;
        memset(out + op, 0, 32); op += 32; /* creationHash */
        vtpm_wr16(out + op, 0x8021u); op += 2; /* creationTicket */
        vtpm_wr32(out + op, h[0]); op += 4;
        vtpm_wr16(out + op, 0u); op += 2;
        vtpm_wr16(out + op, 34u); op += 2;
        memcpy(out + op, o->name, 34); op += 34;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, hb, 4, out, op);
    }

    case VTPM_CC_CREATE: {
        vtpm_obj_t *parent = vtpm_find_obj(t, nv, h[0]);
        if (!parent) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        size_t p = 0;
        if (p + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        uint16_t sens_in_len = vtpm_be16(params + p); p += 2u;
        if (p + sens_in_len + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        /* Extract TPMS_SENSITIVE_CREATE: userAuth(2B) || data(2B) */
        const uint8_t *sp = params + p;
        uint8_t secret_data[VTPM_MAX_SENS_LEN];
        uint16_t secret_len = 0;
        if (sens_in_len >= 4u) {
            uint16_t ua_len = vtpm_be16(sp);
            if (2u + ua_len + 2u <= sens_in_len) {
                uint16_t d_len = vtpm_be16(sp + 2u + ua_len);
                if (d_len <= VTPM_MAX_SENS_LEN && 4u + ua_len + d_len <= sens_in_len) {
                    secret_len = d_len;
                    memcpy(secret_data, sp + 4u + ua_len, d_len);
                }
            }
        }
        p += sens_in_len;
        uint16_t pub_len = vtpm_be16(params + p); p += 2u;
        if (pub_len < 12u || pub_len > VTPM_MAX_PUB_LEN || p + pub_len > plen)
            return vtpm_build_err(rsp, VTPM_RC_SIZE);
        const uint8_t *pub_ptr = params + p;
        /* Encode outPrivate as simple wrapped blob: "VPRV" || u16(secret_len) || secret_data */
        uint8_t out[512];
        size_t op = 0;
        uint16_t priv_len = (uint16_t)(6u + secret_len);
        vtpm_wr16(out + op, priv_len); op += 2;
        memcpy(out + op, "VPRV", 4); op += 4;
        vtpm_wr16(out + op, secret_len); op += 2;
        if (secret_len > 0) { memcpy(out + op, secret_data, secret_len); op += secret_len; }
        vtpm_wr16(out + op, pub_len); op += 2;
        memcpy(out + op, pub_ptr, pub_len); op += pub_len;
        vtpm_wr16(out + op, 0u); op += 2; /* creationData */
        vtpm_wr16(out + op, 32u); op += 2;
        memset(out + op, 0, 32); op += 32; /* creationHash */
        vtpm_wr16(out + op, 0x8021u); op += 2;
        vtpm_wr32(out + op, VTPM_RH_OWNER); op += 4;
        vtpm_wr16(out + op, 0u); op += 2;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, op);
    }

    case VTPM_CC_LOAD: {
        vtpm_obj_t *parent = vtpm_find_obj(t, nv, h[0]);
        if (!parent) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        size_t p = 0;
        if (p + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        uint16_t priv_len = vtpm_be16(params + p); p += 2u;
        if (priv_len < 6u || p + priv_len + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        const uint8_t *priv_ptr = params + p; p += priv_len;
        if (memcmp(priv_ptr, "VPRV", 4) != 0) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        uint16_t secret_len = vtpm_be16(priv_ptr + 4);
        if (secret_len > VTPM_MAX_SENS_LEN || 6u + secret_len != priv_len)
            return vtpm_build_err(rsp, VTPM_RC_VALUE);
        uint16_t pub_len = vtpm_be16(params + p); p += 2u;
        if (pub_len < 12u || pub_len > VTPM_MAX_PUB_LEN || p + pub_len > plen)
            return vtpm_build_err(rsp, VTPM_RC_SIZE);
        int slot = -1;
        for (int i = 0; i < VTPM_MAX_TRANS_OBJ; i++) if (!t->trans_objs[i].used) { slot = i; break; }
        if (slot < 0) return vtpm_build_err(rsp, VTPM_RC_MEMORY);
        vtpm_obj_t *o = &t->trans_objs[slot];
        memset(o, 0, sizeof *o);
        o->used = 1;
        o->handle = 0x80000000u + (uint32_t)slot;
        o->parent_handle = h[0];
        o->pub_len = pub_len;
        memcpy(o->pub_area, params + p, pub_len);
        o->alg_type = vtpm_be16(o->pub_area);
        o->name_alg = vtpm_be16(o->pub_area + 2);
        o->obj_attrs = vtpm_be32(o->pub_area + 4);
        uint16_t pol_len = vtpm_be16(o->pub_area + 8);
        if (pol_len <= 32u && 10u + pol_len <= pub_len) {
            o->policy_len = pol_len;
            memcpy(o->auth_policy, o->pub_area + 10, pol_len);
        }
        o->sens_len = secret_len;
        if (secret_len > 0) memcpy(o->sens_data, priv_ptr + 6, secret_len);
        vtpm_compute_obj_name(o);
        uint8_t hb[4], out[36];
        vtpm_wr32(hb, o->handle);
        vtpm_wr16(out, 34u);
        memcpy(out + 2, o->name, 34);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, hb, 4, out, 36);
    }

    case VTPM_CC_READ_PUBLIC: {
        vtpm_obj_t *o = vtpm_find_obj(t, nv, h[0]);
        if (!o) return vtpm_build_err(rsp, VTPM_RC_HANDLE_1);
        uint8_t out[512];
        size_t op = 0;
        vtpm_wr16(out + op, (uint16_t)o->pub_len); op += 2;
        memcpy(out + op, o->pub_area, o->pub_len); op += o->pub_len;
        vtpm_wr16(out + op, 34u); op += 2;
        memcpy(out + op, o->name, 34); op += 34;
        vtpm_wr16(out + op, 34u); op += 2;
        memcpy(out + op, o->name, 34); op += 34;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, op);
    }

    case VTPM_CC_UNSEAL: {
        vtpm_obj_t *o = vtpm_find_obj(t, nv, h[0]);
        if (!o) return vtpm_build_err(rsp, VTPM_RC_HANDLE_1);
        if (o->policy_len > 0) {
            if (!sess || sess->session_type != VTPM_SE_POLICY)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
            if (sess->policy_cc_set && sess->policy_cc != VTPM_CC_UNSEAL)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_CC);
            if (!vtpm_check_policy_pcr(t, sess))
                return vtpm_build_err(rsp, VTPM_RC_PCR_CHANGED);
            if (o->policy_len != 32u || !vtpm_ct_eq(sess->policy_digest, o->auth_policy, 32))
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
        }
        uint8_t out[VTPM_MAX_SENS_LEN + 2];
        vtpm_wr16(out, (uint16_t)o->sens_len);
        if (o->sens_len > 0) memcpy(out + 2, o->sens_data, o->sens_len);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, (size_t)o->sens_len + 2u);
    }

    case VTPM_CC_EVICT_CONTROL: {
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        /* H4: Require valid owner authorization handle + session and 0x81xxxxxx persistent range. */
        if (h[0] != VTPM_RH_OWNER) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (!has_sess) return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        uint32_t pers_h = vtpm_be32(params);
        if ((pers_h >> 24) != 0x81u) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if ((h[1] >> 24) == 0x81u) {
            /* Evict persistent handle (Neon L2: persistentHandle parameter must match objectHandle). */
            if (pers_h != h[1]) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
            vtpm_obj_t *po = vtpm_find_obj(t, nv, h[1]);
            if (!po) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
            memset(po, 0, sizeof *po);
            *mutated_nv = 1;
            return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
        }
        /* Persist transient handle */
        vtpm_obj_t *to = vtpm_find_obj(t, nv, h[1]);
        if (!to) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (vtpm_find_obj(t, nv, pers_h)) return vtpm_build_err(rsp, VTPM_RC_NV_DEFINED);
        int slot = -1;
        for (int i = 0; i < VTPM_MAX_PERSIST_OBJ; i++) if (!nv->persist_objs[i].used) { slot = i; break; }
        if (slot < 0) return vtpm_build_err(rsp, VTPM_RC_MEMORY);
        nv->persist_objs[slot] = *to;
        nv->persist_objs[slot].handle = pers_h;
        *mutated_nv = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_NV_DEFINE_SPACE: {
        if (h[0] != VTPM_RH_OWNER) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (!has_sess) return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        size_t p = 0;
        if (p + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        uint16_t auth_len = vtpm_be16(params + p); p += 2u;
        if (p + auth_len + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        p += auth_len;
        uint16_t pub_len = vtpm_be16(params + p); p += 2u;
        if (pub_len < 14u || p + pub_len > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        const uint8_t *pp = params + p;
        uint32_t nv_h = vtpm_be32(pp);
        uint16_t nalg = vtpm_be16(pp + 4);
        uint32_t attrs = vtpm_be32(pp + 6);
        uint16_t pol_len = vtpm_be16(pp + 10);
        if (pol_len > 32u || 12u + pol_len + 2u > pub_len) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        uint16_t dsz = vtpm_be16(pp + 12u + pol_len);
        if (dsz > VTPM_MAX_NV_DATA) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        if (vtpm_find_nv(nv, nv_h)) return vtpm_build_err(rsp, VTPM_RC_NV_DEFINED);
        int slot = -1;
        for (int i = 0; i < VTPM_MAX_NV; i++) if (!nv->nvs[i].used) { slot = i; break; }
        if (slot < 0) return vtpm_build_err(rsp, VTPM_RC_MEMORY);
        vtpm_nv_t *n = &nv->nvs[slot];
        memset(n, 0, sizeof *n);
        n->used = 1;
        n->handle = nv_h;
        n->name_alg = nalg;
        n->attrs = attrs & ~(VTPMA_NV_WRITTEN | VTPMA_NV_WRITELOCKED);
        n->policy_len = pol_len;
        if (pol_len > 0) memcpy(n->auth_policy, pp + 12, pol_len);
        n->data_size = dsz;
        *mutated_nv = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_NV_UNDEFINE_SPACE: {
        /* H4: Require valid owner authorization handle + session. */
        if (h[0] != VTPM_RH_OWNER) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (!has_sess) return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        vtpm_nv_t *n = vtpm_find_nv(nv, h[1]);
        if (!n) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        memset(n, 0, sizeof *n);
        *mutated_nv = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_NV_READPUBLIC: {
        vtpm_nv_t *n = vtpm_find_nv(nv, h[0]);
        if (!n) return vtpm_build_err(rsp, VTPM_RC_HANDLE_1);
        uint8_t pub[128], name[34], out[200];
        size_t pub_len = vtpm_encode_nv_public(n, pub);
        vtpm_compute_nv_name(n, name);
        size_t op = 0;
        vtpm_wr16(out + op, (uint16_t)pub_len); op += 2;
        memcpy(out + op, pub, pub_len); op += pub_len;
        vtpm_wr16(out + op, 34u); op += 2;
        memcpy(out + op, name, 34); op += 34;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, op);
    }

    case VTPM_CC_NV_READ: {
        vtpm_nv_t *n = vtpm_find_nv(nv, h[1]);
        if (!n) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (!has_sess) return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        if ((n->attrs & VTPMA_NV_OWNERREAD) && h[0] == VTPM_RH_OWNER) {
            /* Authorized via owner hierarchy session. */
        } else if ((n->attrs & VTPMA_NV_AUTHREAD) && h[0] == n->handle) {
            /* Authorized via index auth session. */
        } else if (n->attrs & VTPMA_NV_POLICYREAD) {
            if (!sess || sess->session_type != VTPM_SE_POLICY)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
            if (sess->policy_cc_set && sess->policy_cc != VTPM_CC_NV_READ)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_CC);
            if (!vtpm_check_policy_pcr(t, sess))
                return vtpm_build_err(rsp, VTPM_RC_PCR_CHANGED);
            if (n->policy_len != 32u || !vtpm_ct_eq(sess->policy_digest, n->auth_policy, 32))
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
        } else {
            return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        }
        if (!(n->attrs & VTPMA_NV_WRITTEN)) return vtpm_build_err(rsp, VTPM_RC_NV_UNINITIALIZED);
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint16_t sz_r = vtpm_be16(params);
        uint16_t off = vtpm_be16(params + 2);
        if ((uint32_t)off + (uint32_t)sz_r > n->data_size) return vtpm_build_err(rsp, VTPM_RC_NV_RANGE);
        uint8_t out[VTPM_MAX_NV_DATA + 2];
        vtpm_wr16(out, sz_r);
        if ((n->attrs & VTPMA_NV_NT_MASK) == VTPMA_NV_NT_COUNTER && sz_r == 8u && off == 0u) {
            vtpm_wr64(out + 2, n->counter_val);
        } else {
            memcpy(out + 2, n->data + off, sz_r);
        }
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, (size_t)sz_r + 2u);
    }

    case VTPM_CC_NV_WRITE: {
        vtpm_nv_t *n = vtpm_find_nv(nv, h[1]);
        if (!n) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (n->attrs & VTPMA_NV_WRITELOCKED) return vtpm_build_err(rsp, VTPM_RC_NV_LOCKED);
        if ((n->attrs & VTPMA_NV_NT_MASK) == VTPMA_NV_NT_COUNTER)
            return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        /* H4: Enforce session/auth handle and OWNERWRITE/AUTHWRITE/POLICYWRITE attributes. */
        if (!has_sess) return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        if ((n->attrs & VTPMA_NV_OWNERWRITE) && h[0] == VTPM_RH_OWNER) {
            /* Authorized via owner hierarchy session. */
        } else if ((n->attrs & VTPMA_NV_AUTHWRITE) && h[0] == n->handle) {
            /* Authorized via index auth session. */
        } else if (n->attrs & VTPMA_NV_POLICYWRITE) {
            if (!sess || sess->session_type != VTPM_SE_POLICY)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
            if (sess->policy_cc_set && sess->policy_cc != VTPM_CC_NV_WRITE)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_CC);
            if (!vtpm_check_policy_pcr(t, sess))
                return vtpm_build_err(rsp, VTPM_RC_PCR_CHANGED);
            if (n->policy_len != 32u || !vtpm_ct_eq(sess->policy_digest, n->auth_policy, 32))
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
        } else {
            return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        }
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint16_t dlen = vtpm_be16(params);
        if (2u + dlen + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
        uint16_t off = vtpm_be16(params + 2u + dlen);
        if ((uint32_t)off + (uint32_t)dlen > n->data_size) return vtpm_build_err(rsp, VTPM_RC_NV_RANGE);
        memcpy(n->data + off, params + 2u, dlen);
        n->attrs |= VTPMA_NV_WRITTEN;
        *mutated_nv = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_NV_INCREMENT: {
        vtpm_nv_t *n = vtpm_find_nv(nv, h[1]);
        if (!n) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if ((n->attrs & VTPMA_NV_NT_MASK) != VTPMA_NV_NT_COUNTER)
            return vtpm_build_err(rsp, VTPM_RC_VALUE);
        if (n->attrs & VTPMA_NV_WRITELOCKED) return vtpm_build_err(rsp, VTPM_RC_NV_LOCKED);
        if (!has_sess) return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        if ((n->attrs & VTPMA_NV_OWNERWRITE) && h[0] == VTPM_RH_OWNER) {
            /* Authorized via owner hierarchy session. */
        } else if ((n->attrs & VTPMA_NV_AUTHWRITE) && h[0] == n->handle) {
            /* Authorized via index auth session. */
        } else if (n->attrs & VTPMA_NV_POLICYWRITE) {
            if (!sess || sess->session_type != VTPM_SE_POLICY)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
            if (sess->policy_cc_set && sess->policy_cc != VTPM_CC_NV_INCREMENT)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_CC);
            if (!vtpm_check_policy_pcr(t, sess))
                return vtpm_build_err(rsp, VTPM_RC_PCR_CHANGED);
            if (n->policy_len != 32u || !vtpm_ct_eq(sess->policy_digest, n->auth_policy, 32))
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
        } else {
            return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        }
        if (!(n->attrs & VTPMA_NV_WRITTEN)) {
            nv->nv_counter_base++;
            n->counter_val = nv->nv_counter_base;
            n->attrs |= VTPMA_NV_WRITTEN;
        } else {
            n->counter_val++;
        }
        vtpm_wr64(n->data, n->counter_val);
        *mutated_nv = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_NV_WRITELOCK: {
        vtpm_nv_t *n = vtpm_find_nv(nv, h[1]);
        if (!n) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (!has_sess || !(n->attrs & VTPMA_NV_WRITEDEFINE))
            return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        if ((n->attrs & VTPMA_NV_OWNERWRITE) && h[0] == VTPM_RH_OWNER) {
            /* Authorized via owner hierarchy session. */
        } else if ((n->attrs & VTPMA_NV_AUTHWRITE) && h[0] == n->handle) {
            /* Authorized via index auth session. */
        } else if (n->attrs & VTPMA_NV_POLICYWRITE) {
            if (!sess || sess->session_type != VTPM_SE_POLICY)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
            if (sess->policy_cc_set && sess->policy_cc != VTPM_CC_NV_WRITELOCK)
                return vtpm_build_err(rsp, VTPM_RC_POLICY_CC);
            if (!vtpm_check_policy_pcr(t, sess))
                return vtpm_build_err(rsp, VTPM_RC_PCR_CHANGED);
            if (n->policy_len != 32u || !vtpm_ct_eq(sess->policy_digest, n->auth_policy, 32))
                return vtpm_build_err(rsp, VTPM_RC_POLICY_FAIL);
        } else {
            return vtpm_build_err(rsp, VTPM_RC_NV_AUTHORIZATION);
        }
        n->attrs |= VTPMA_NV_WRITELOCKED;
        *mutated_nv = 1;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_PCR_EXTEND: {
        uint32_t pcr_idx = h[0];
        if (pcr_idx >= 24u) return vtpm_build_err(rsp, VTPM_RC_HANDLE);
        if (plen < 4u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t cnt = vtpm_be32(params);
        size_t p = 4u;
        for (uint32_t i = 0; i < cnt; i++) {
            if (p + 2u > plen) return vtpm_build_err(rsp, VTPM_RC_SIZE);
            uint16_t alg = vtpm_be16(params + p); p += 2u;
            if (alg != VTPM_ALG_SHA256 || p + 32u > plen) return vtpm_build_err(rsp, VTPM_RC_VALUE);
            uint8_t cat[64];
            memcpy(cat, t->pcrs[pcr_idx], 32);
            memcpy(cat + 32, params + p, 32);
            vtpm_sha256(cat, 64, t->pcrs[pcr_idx]);
            p += 32u;
        }
        if (cnt > 0) t->pcr_update_ctr++;
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, NULL, 0);
    }

    case VTPM_CC_PCR_READ: {
        if (plen < 10u) return vtpm_build_err(rsp, VTPM_RC_COMMAND_SIZE);
        uint32_t sel_cnt = vtpm_be32(params);
        if (sel_cnt != 1u) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        uint8_t bmsz = params[6];
        if (bmsz < 3u || bmsz > 4u || plen < 7u + (size_t)bmsz) return vtpm_build_err(rsp, VTPM_RC_VALUE);
        uint8_t out[1024];
        size_t op = 0;
        vtpm_wr32(out + op, t->pcr_update_ctr); op += 4; /* pcrUpdateCounter */
        /* Echo TPML_PCR_SELECTION */
        memcpy(out + op, params, 7u + bmsz); op += 7u + bmsz;
        size_t cnt_pos = op;
        op += 4;
        uint32_t ndig = 0;
        for (int idx = 0; idx < 24; idx++) {
            if (params[7 + (idx / 8)] & (1u << (idx % 8))) {
                if (op + 34u > sizeof out) return vtpm_build_err(rsp, VTPM_RC_SIZE);
                vtpm_wr16(out + op, 32u); op += 2;
                memcpy(out + op, t->pcrs[idx], 32); op += 32;
                ndig++;
            }
        }
        vtpm_wr32(out + cnt_pos, ndig);
        return vtpm_build_rsp(t, nv, rsp, cc, has_sess, sess, sess_attrs, NULL, 0, out, op);
    }

    default:
        return vtpm_build_err(rsp, VTPM_RC_COMMAND_CODE);
    }
}

/* ---- Async Host Persistence Worker Thread ---- */
static inline uint64_t vtpm_mono_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static void *vtpm_worker_main(void *arg) {
    vtpm_dev_t *t = (vtpm_dev_t *)arg;
    int did_work = 0;
    pthread_mutex_lock(&t->lock);
    while (!__atomic_load_n(&t->worker_stop, __ATOMIC_ACQUIRE)) {
        if (!__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
            if (did_work) {
                /* Brief bounded adaptive spin (<= 250 us) right after completing a command so
                 * back-to-back NV writes avoid Linux futex wakeup latency; sleeps at 0% CPU once idle. */
                did_work = 0;
                pthread_mutex_unlock(&t->lock);
                uint64_t deadline = vtpm_mono_ns() + 250000ull;
                while (!__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE) &&
                       !__atomic_load_n(&t->worker_stop, __ATOMIC_ACQUIRE)) {
                    for (int sp = 0; sp < 32; sp++) __asm__ volatile("pause");
                    if (vtpm_mono_ns() >= deadline) break;
                }
                pthread_mutex_lock(&t->lock);
                continue;
            }
            pthread_cond_wait(&t->cond, &t->lock);
            continue;
        }
        uint8_t local_cmd[TPM_CRB_DATA_BUFFER_SIZE];
        uint32_t local_len = t->req_len;
        uint64_t worker_gen = t->req_gen;
        memcpy(local_cmd, t->req_buf, local_len);
        __atomic_store_n(&t->req_pending, 0, __ATOMIC_RELEASE);
        t->worker_busy = 1;
        vtpm_nv_state_t work_nv = t->durable_nv;
        int stall_ms = t->inject_stall_ms;
        pthread_mutex_unlock(&t->lock);

        if (stall_ms > 0) {
            struct timespec ts;
            ts.tv_sec = stall_ms / 1000;
            ts.tv_nsec = (long)(stall_ms % 1000) * 1000000L;
            nanosleep(&ts, NULL);
        }

        uint8_t local_rsp[TPM_CRB_DATA_BUFFER_SIZE];
        int mutated_nv = 0;
        /* Neon M1: snapshot sessions before executing mutating command so persist failure rolls back cleanly. */
        vtpm_session_t sess_snap[VTPM_MAX_SESSIONS];
        memcpy(sess_snap, t->sessions, sizeof sess_snap);
        uint32_t rsp_len = vtpm_exec_cmd(t, &work_nv, local_cmd, local_len, local_rsp, &mutated_nv);

        int persist_ok = 1;
        if (mutated_nv) {
            work_nv.durable_seq++;
            work_nv.rng_ctr = __atomic_load_n(&t->live_rng_ctr, __ATOMIC_RELAXED);
            if (vtpm_persist_nv(t, &work_nv) != 0) {
                persist_ok = 0;
                memcpy(t->sessions, sess_snap, sizeof t->sessions);
                rsp_len = vtpm_build_err(local_rsp, VTPM_RC_FAILURE);
            }
        }
        memset(sess_snap, 0, sizeof sess_snap);
        if (rsp_len > sizeof t->data_buf) {
            rsp_len = vtpm_build_err(local_rsp, VTPM_RC_FAILURE);
        }

        pthread_mutex_lock(&t->lock);
        /* Separate confirmed durable-state publication from command-response publication (R8-01) */
        if (mutated_nv && persist_ok) {
            t->durable_nv = work_nv;
            t->durable_seq = work_nv.durable_seq;
        }
        if (worker_gen == t->reset_gen && !t->go_idle_req) {
            memset(t->data_buf, 0, sizeof t->data_buf);
            memcpy(t->data_buf, local_rsp, rsp_len);
            __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
        } else {
            /* Neon M1: never clobber data_buf/ctrl_start when worker_gen != reset_gen. */
            if (worker_gen == t->reset_gen) {
                memset(t->data_buf, 0, sizeof t->data_buf);
                __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
            }
            if (t->go_idle_req) {
                t->tpm_idle = 1u;
                t->cmd_ready = 0u;
                t->go_idle_req = 0u;
            }
        }
        memset(local_cmd, 0, sizeof local_cmd);
        memset(local_rsp, 0, sizeof local_rsp);
        t->worker_busy = 0;
        did_work = 1;
    }
    pthread_mutex_unlock(&t->lock);
    return NULL;
}

/* ---- Initialization & Teardown ---- */
static int vtpm_init(vtpm_dev_t *t, const char *path) {
    /* M1: Preserve pre-configured inject flags & seed before spawning worker thread. */
    int inj_to = t->inject_timeout, inj_ta = t->inject_tamper;
    int inj_ds = t->inject_dirsync_fail, inj_st = t->inject_stall_ms;
    int h_seed = t->has_seed;
    uint8_t s_buf[32];
    memcpy(s_buf, t->seed, 32);
    memset(t, 0, sizeof *t);
    t->inject_timeout = inj_to;
    t->inject_tamper = inj_ta;
    t->inject_dirsync_fail = inj_ds;
    t->inject_stall_ms = inj_st;
    t->has_seed = h_seed;
    memcpy(t->seed, s_buf, 32);
    t->lock_fd = -1;
    t->dir_fd = -1;
    if (!path || !path[0] || strlen(path) >= sizeof(t->path) - 16) return -1;
    snprintf(t->path, sizeof t->path, "%s", path);
    snprintf(t->lock_path, sizeof t->lock_path, "%s.lock", path);
    snprintf(t->tmp_path, sizeof t->tmp_path, "%s.tmp", path);

    char dir_copy[512];
    snprintf(dir_copy, sizeof dir_copy, "%s", path);
    char *d = dirname(dir_copy);
    snprintf(t->dir_path, sizeof t->dir_path, "%s", d ? d : ".");

    t->lock_fd = open(t->lock_path, O_RDWR | O_CREAT | O_NOFOLLOW, 0600);
    if (t->lock_fd < 0) return -1;
    if (flock(t->lock_fd, LOCK_EX | LOCK_NB) != 0) {
        close(t->lock_fd);
        t->lock_fd = -1;
        return -1;
    }
    t->dir_fd = open(t->dir_path, O_RDONLY | O_DIRECTORY);
    if (t->dir_fd < 0) {
        close(t->lock_fd);
        t->lock_fd = -1;
        return -1;
    }

    /* Load existing state file if present and validate all persisted field bounds before publishing. */
    int fd = open(t->path, O_RDONLY | O_NOFOLLOW);
    if (fd >= 0) {
        ssize_t n = read(fd, &t->durable_nv, sizeof t->durable_nv);
        close(fd);
        int valid = (n == (ssize_t)sizeof(t->durable_nv) &&
                     memcmp(t->durable_nv.magic, VTPM_FILE_MAGIC, 8) == 0 &&
                     t->durable_nv.version == 1u);
        for (int i = 0; valid && i < VTPM_MAX_PERSIST_OBJ; i++) {
            const vtpm_obj_t *po = &t->durable_nv.persist_objs[i];
            if (po->used && (po->pub_len > VTPM_MAX_PUB_LEN || po->sens_len > VTPM_MAX_SENS_LEN ||
                             po->policy_len > 32u))
                valid = 0;
        }
        for (int i = 0; valid && i < VTPM_MAX_NV; i++) {
            const vtpm_nv_t *pnv = &t->durable_nv.nvs[i];
            if (pnv->used && (pnv->data_size > VTPM_MAX_NV_DATA || pnv->policy_len > 32u))
                valid = 0;
        }
        if (!valid) {
            memset(&t->durable_nv, 0, sizeof t->durable_nv);
            close(t->dir_fd);
            close(t->lock_fd);
            return -1;
        }
        t->durable_seq = t->durable_nv.durable_seq;
        t->live_rng_ctr = t->durable_nv.rng_ctr ? t->durable_nv.rng_ctr : 1u;
    } else if (errno == ENOENT) {
        memcpy(t->durable_nv.magic, VTPM_FILE_MAGIC, 8);
        t->durable_nv.version = 1u;
        t->durable_nv.durable_seq = 0;
        t->durable_nv.nv_counter_base = 0;
        t->durable_nv.rng_ctr = 1;
        t->live_rng_ctr = 1;
    } else {
        close(t->dir_fd);
        close(t->lock_fd);
        return -1;
    }
    t->pcr_update_ctr = 1u;

    pthread_mutex_init(&t->lock, NULL);
    pthread_cond_init(&t->cond, NULL);
    t->tpm_idle = 1u;
    t->present = 1;
    if (pthread_create(&t->worker, NULL, vtpm_worker_main, t) != 0) {
        t->present = 0;
        close(t->dir_fd);
        close(t->lock_fd);
        return -1;
    }
    t->worker_running = 1;
    return 0;
}

static void vtpm_shutdown(vtpm_dev_t *t) {
    if (!t->present) return;
    if (t->worker_running) {
        pthread_mutex_lock(&t->lock);
        __atomic_store_n(&t->worker_stop, 1, __ATOMIC_RELEASE);
        pthread_cond_signal(&t->cond);
        pthread_mutex_unlock(&t->lock);
        pthread_join(t->worker, NULL);
        t->worker_running = 0;
    }
    pthread_cond_destroy(&t->cond);
    pthread_mutex_destroy(&t->lock);
    if (t->dir_fd >= 0) close(t->dir_fd);
    if (t->lock_fd >= 0) close(t->lock_fd);
    t->dir_fd = -1;
    t->lock_fd = -1;
    t->present = 0;
}

/* True ONLY for the 6 CAPSTONE-VTPM-V1 commands that mutate persistent NV state and require the
 * bounded async 3-barrier host persistence worker (fsync(tmp) -> rename -> fsync(dir)). */
static inline int vtpm_cc_may_mutate_nv(uint32_t cc) {
    return cc == VTPM_CC_EVICT_CONTROL || cc == VTPM_CC_NV_DEFINE_SPACE || cc == VTPM_CC_NV_UNDEFINE_SPACE ||
           cc == VTPM_CC_NV_WRITE || cc == VTPM_CC_NV_INCREMENT || cc == VTPM_CC_NV_WRITELOCK;
}

/* ---- PTP CRB MMIO Handler (0xd0005000..0xd0005FFF) ---- */
static int vtpm_mmio(vtpm_dev_t *t, uint64_t off, int is_write, uint8_t *data, uint32_t len) {
    if (!t->present || off >= G_TPM_CRB_SIZE) return -1;

    /* Lock-free atomic read for CTRL_START polling to avoid mutex contention with the async worker. */
    if (!is_write && off == TPM_CRB_CTRL_START_0 && len == 4u) {
        uint32_t val = __atomic_load_n(&t->ctrl_start, __ATOMIC_ACQUIRE);
        memcpy(data, &val, 4);
        return 0;
    }

    pthread_mutex_lock(&t->lock);

    /* Control registers: strictly aligned 32-bit accesses only */
    if (off < TPM_CRB_DATA_BUFFER_0) {
        if (len != 4u || (off & 3u) != 0) {
            t->tpm_sts = 1u;
            if (!is_write) memset(data, 0, len);
            pthread_mutex_unlock(&t->lock);
            return 0;
        }
        uint32_t val = 0;
        if (is_write) memcpy(&val, data, 4);
        switch (off) {
        case TPM_LOC_STATE_0:
            if (!is_write) val = 0x81u | (t->loc_assigned ? 0x02u : 0u);
            break;
        case TPM_LOC_CTRL_0:
            if (is_write) {
                if (val & 1u) t->loc_assigned = 1u;
                if (val & 2u) t->loc_assigned = 0u;
            }
            break;
        case TPM_CRB_CTRL_REQ_0:
            if (is_write) {
                if (val & 1u) { /* cmdReady: Neon M1 - never clear go_idle_req or ready while worker busy/queued */
                    if (!t->worker_busy && !__atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
                        t->cmd_ready = 1u;
                        t->tpm_idle = 0u;
                        t->tpm_sts = 0u;
                        t->go_idle_req = 0u;
                    }
                }
                if (val & 2u) { /* goIdle: strictly non-blocking! */
                    t->reset_gen++;
                    t->go_idle_req = 1u;
                    t->cmd_ready = 0u;
                    memset(t->data_buf, 0, sizeof t->data_buf);
                    __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                    if (!t->worker_busy) {
                        /* M5: Cancel any unstarted queued command so it never executes or persists. */
                        __atomic_store_n(&t->req_pending, 0, __ATOMIC_RELEASE);
                        memset(t->req_buf, 0, sizeof t->req_buf);
                        t->tpm_idle = 1u;
                        t->go_idle_req = 0u;
                    } else {
                        pthread_cond_signal(&t->cond);
                    }
                }
            } else {
                val = (t->cmd_ready ? 1u : 0u) | (t->go_idle_req ? 2u : 0u);
            }
            break;
        case TPM_CRB_CTRL_STS_0:
            if (!is_write) val = (t->tpm_sts ? 1u : 0u) | (t->tpm_idle ? 2u : 0u);
            break;
        case TPM_CRB_CTRL_START_0:
            if (is_write) {
                if (val & 1u) {
                    if (t->worker_busy || __atomic_load_n(&t->req_pending, __ATOMIC_ACQUIRE)) {
                        /* Neon M1: reject overlapping CTRL_START while worker is busy or request queued. */
                        t->tpm_sts = 1u;
                    } else if (!t->loc_assigned || !t->cmd_ready) {
                        t->tpm_sts = 1u;
                        memset(t->data_buf, 0, sizeof t->data_buf);
                        vtpm_build_err(t->data_buf, VTPM_RC_LOCALITY);
                        __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                    } else {
                        uint32_t wire_len = vtpm_be32(t->data_buf + 2);
                        if (wire_len < 10u || wire_len > TPM_CRB_DATA_BUFFER_SIZE) {
                            t->tpm_sts = 1u;
                            memset(t->data_buf, 0, sizeof t->data_buf);
                            vtpm_build_err(t->data_buf, VTPM_RC_COMMAND_SIZE);
                            __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                        } else if (t->inject_timeout) {
                            __atomic_store_n(&t->ctrl_start, 1u, __ATOMIC_RELEASE); /* Leave stuck for timeout test */
                        } else if (t->inject_stall_ms == 0 && !t->worker_busy && !t->req_pending &&
                                   !vtpm_cc_may_mutate_nv(vtpm_be32(t->data_buf + 6))) {
                            /* Fast-path non-mutating in-memory TPM commands inline under t->lock (zero
                             * pthread wakeup/poll overhead; all 6 mutating NV commands & stall/timeout
                             * fault injections remain strictly on the async host persistence worker). */
                            uint8_t local_rsp[TPM_CRB_DATA_BUFFER_SIZE];
                            int mutated_nv = 0;
                            uint32_t rsp_len = vtpm_exec_cmd(t, &t->durable_nv, t->data_buf, wire_len,
                                                             local_rsp, &mutated_nv);
                            if (mutated_nv || rsp_len > sizeof t->data_buf)
                                rsp_len = vtpm_build_err(local_rsp, VTPM_RC_FAILURE);
                            memset(t->data_buf, 0, sizeof t->data_buf);
                            memcpy(t->data_buf, local_rsp, rsp_len);
                            memset(local_rsp, 0, sizeof local_rsp);
                            __atomic_store_n(&t->ctrl_start, 0u, __ATOMIC_RELEASE);
                        } else {
                            __atomic_store_n(&t->ctrl_start, 1u, __ATOMIC_RELEASE);
                            t->req_len = wire_len;
                            t->req_gen = t->reset_gen;
                            memcpy(t->req_buf, t->data_buf, wire_len);
                            __atomic_store_n(&t->req_pending, 1, __ATOMIC_RELEASE);
                            pthread_cond_signal(&t->cond);
                        }
                    }
                }
            } else {
                val = __atomic_load_n(&t->ctrl_start, __ATOMIC_ACQUIRE);
            }
            break;
        case TPM_CRB_CTRL_CMD_SIZE_0:
            if (!is_write) val = TPM_CRB_DATA_BUFFER_SIZE;
            break;
        case TPM_CRB_CTRL_CMD_LADDR_0:
            if (!is_write) val = (uint32_t)(G_TPM_CRB_MMIO + TPM_CRB_DATA_BUFFER_0);
            break;
        case TPM_CRB_CTRL_CMD_HADDR_0:
            if (!is_write) val = 0u;
            break;
        case TPM_CRB_CTRL_RSP_SIZE_0:
            if (!is_write) val = TPM_CRB_DATA_BUFFER_SIZE;
            break;
        case TPM_CRB_CTRL_RSP_ADDR_0:
            if (!is_write) val = (uint32_t)(G_TPM_CRB_MMIO + TPM_CRB_DATA_BUFFER_0);
            break;
        case (TPM_CRB_CTRL_RSP_ADDR_0 + 4u):
            if (!is_write) val = 0u;
            break;
        default:
            if (!is_write) val = 0u;
            break;
        }
        if (!is_write) memcpy(data, &val, 4);
        pthread_mutex_unlock(&t->lock);
        return 0;
    }

    /* DATA_BUFFER (0x80..0xFFF): aligned 32-bit or 64-bit transfers within bounds */
    uint64_t boff = off - TPM_CRB_DATA_BUFFER_0;
    int ok4 = (len == 4u && (boff & 3u) == 0 && boff + 4u <= TPM_CRB_DATA_BUFFER_SIZE);
    int ok8 = (len == 8u && (boff & 7u) == 0 && boff + 8u <= TPM_CRB_DATA_BUFFER_SIZE);
    if (!ok4 && !ok8) {
        t->tpm_sts = 1u;
        if (!is_write) memset(data, 0, len);
        pthread_mutex_unlock(&t->lock);
        return 0;
    }
    if (is_write) memcpy(t->data_buf + boff, data, len);
    else memcpy(data, t->data_buf + boff, len);
    pthread_mutex_unlock(&t->lock);
    return 0;
}

#endif
