/* bench/alien_os/alienvault_c_ref.c -- Matched C11 -O3 + OpenSSL 3.5.9 Twin for AlienKey Vault Benchmarks.
 *
 * Compiles with: gcc -O3 -march=native -Wall -Wextra -Werror bench/alien_os/alienvault_c_ref.c -lcrypto -o ...
 * Implements exact same-work twins for:
 *   1. roots18_ns   : 18 scalar access/lease/publish/unlock predicates (alternating accept/reject + sink).
 *   2. entry_siv_us : HKDF-SHA256 DEK derivation + RFC 8452 AES-256-GCM-SIV 256 B seal+open + OPENSSL_cleanse.
 *   3. entry_gcm_us : OpenSSL 3.5.9 AES-256-GCM 256 B reference row (separate labeled row).
 *   4. blind_cut_us : Two-phase blind auth cut (Phase 1 Root 12 + Phase 2 SHA-256 stage + Phase 3 Root 17 + audit).
 *   5. argon2id_ms  : OpenSSL 3.5.9 EVP_KDF ARGON2ID (19456 KiB, t=2, p=1, single-threaded).
 * Specification: docs/ALIEN-OS-VAULT-DESIGN.md Section 8 (Wave av-4).
 */

#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include <openssl/core_names.h>
#include <openssl/crypto.h>
#include <openssl/evp.h>
#include <openssl/kdf.h>
#include <openssl/params.h>
#include <openssl/sha.h>

#define VLT_MAX_ID 4503599627370495LL

static volatile uint64_t g_sink = 0;

static inline double now_ns(void) {
    struct timespec ts;
    clock_gettime(CLOCK_MONOTONIC, &ts);
    return (double)ts.tv_sec * 1e9 + (double)ts.tv_nsec;
}

static int cmp_double(const void *a, const void *b) {
    double da = *(const double *)a, db = *(const double *)b;
    return (da < db) ? -1 : (da > db ? 1 : 0);
}

static inline int valid_id(int64_t x) { return x >= 1 && x <= VLT_MAX_ID; }
static inline int valid_ts(int64_t x) { return x >= 0 && x <= VLT_MAX_ID; }
static inline int flag_p(int64_t x) { return x == 0 || x == 1; }
static inline int lease_time_ok(int64_t now_ms, int64_t exp_ms) {
    return valid_id(now_ms) && valid_id(exp_ms) && now_ms <= exp_ms;
}

static int c_lease_live_ok(
    int64_t boot, int64_t lboot, int64_t lep, int64_t llep, int64_t dep, int64_t ldep,
    int64_t pep, int64_t lpep, int64_t active, int64_t adom, int64_t ladom,
    int64_t agen, int64_t lagen, int64_t eid, int64_t leid, int64_t pver, int64_t lpver,
    int64_t lmode, int64_t rmode, int64_t used, int64_t maxu, int64_t now_ms, int64_t exp_ms,
    int64_t dstate, int64_t vstate, int64_t qstate, int64_t fro) {
    return valid_id(boot) && boot == lboot && valid_id(lep) && lep == llep &&
           valid_id(dep) && dep == ldep && valid_id(pep) && pep == lpep &&
           active == 1 && valid_id(adom) && adom == ladom && valid_id(agen) && agen == lagen &&
           valid_id(eid) && eid == leid && valid_id(pver) && pver == lpver &&
           lmode >= 1 && lmode <= 5 && lmode == rmode && used >= 0 && maxu >= 1 && maxu <= 8 &&
           used < maxu && dstate == 1 && vstate == 1 && qstate == 0 && fro == 0 &&
           lease_time_ok(now_ms, exp_ms);
}

__attribute__((noinline))
static int c_blind_browser_ok(int64_t eid, int64_t now_ms, int64_t allow) {
    int live = c_lease_live_ok(1, 1, 2, 2, 3, 3, 4, 4, 1, 13, 13, 5, 5, eid, eid, 1, 1, 1, 1,
                               0, 3, now_ms, 500000, 1, 1, 0, 0);
    return live && allow == 1;
}

__attribute__((noinline))
static int c_publish_commit_ok(
    int64_t pstate, int64_t boot, int64_t lboot, int64_t lep, int64_t llep, int64_t dep, int64_t ldep,
    int64_t dstate, int64_t vstate, int64_t qstate, int64_t fro, int64_t rev,
    int64_t now_ms, int64_t exp_ms, int64_t adom, int64_t ladom, int64_t agen, int64_t lagen,
    int64_t bgen, int64_t lbgen, int64_t eid, int64_t leid, int64_t pver, int64_t lpver,
    int64_t pep, int64_t lpep, int64_t tdom, int64_t ltdom, int64_t tgen, int64_t ltgen,
    int64_t sep, int64_t lsep, int64_t lmode, int64_t rmode, int64_t tstep_eq) {
    return pstate == 1 && dstate == 1 && vstate == 1 && qstate == 0 && fro == 0 && rev == 0 &&
           lease_time_ok(now_ms, exp_ms) && lmode >= 1 && lmode <= 5 && lmode == rmode &&
           flag_p(tstep_eq) && valid_id(boot) && boot == lboot && valid_id(lep) && lep == llep &&
           valid_id(dep) && dep == ldep && valid_id(adom) && adom == ladom &&
           valid_id(agen) && agen == lagen && valid_id(bgen) && bgen == lbgen &&
           valid_id(eid) && eid == leid && valid_id(pver) && pver == lpver &&
           valid_id(pep) && pep == lpep && valid_id(tdom) && tdom == ltdom &&
           valid_id(tgen) && tgen == ltgen && valid_id(sep) && sep == lsep &&
           (lmode != 3 || tstep_eq == 1);
}

static int hkdf_derive_32(EVP_KDF *hkdf, const uint8_t vmk[32], uint64_t eid, uint8_t out[32]) {
    EVP_KDF_CTX *kctx = EVP_KDF_CTX_new(hkdf);
    if (!kctx) return 0;
    uint8_t info[24];
    memcpy(info, "entry:", 6);
    memcpy(info + 6, &eid, 8);
    memset(info + 14, 0, 10);
    OSSL_PARAM params[5];
    params[0] = OSSL_PARAM_construct_utf8_string(OSSL_KDF_PARAM_DIGEST, "SHA256", 0);
    params[1] = OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_KEY, (void *)vmk, 32);
    params[2] = OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_SALT, (void *)"alien.vault", 11);
    params[3] = OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_INFO, info, sizeof(info));
    params[4] = OSSL_PARAM_construct_end();
    int ok = EVP_KDF_derive(kctx, out, 32, params) == 1;
    EVP_KDF_CTX_free(kctx);
    return ok;
}

static double bench_roots18(int iters) {
    uint64_t acc = 0;
    double t0 = now_ns();
    for (int i = 0; i < iters; i++) {
        int64_t fl = (i & 1) ? 1 : 0;
        int64_t eid = (int64_t)(i + 1);
        int64_t now_ms = (int64_t)(1000 + (i & 1023));
        acc += (uint64_t)valid_id(eid);
        acc += (uint64_t)valid_ts(i);
        acc += (uint64_t)flag_p(fl);
        acc += (uint64_t)c_blind_browser_ok(eid, now_ms, fl);
        acc += (uint64_t)c_publish_commit_ok(1, 1, 1, 2, 2, 3, 3, 1, 1, 0, 0, 1 - fl,
                                             now_ms, 500000, 13, 13, 5, 5, 6, 6, eid, eid,
                                             1, 1, 4, 4, 5, 5, 2, 2, 7, 7, 1, 1, 0);
    }
    double dt = now_ns() - t0;
    g_sink ^= acc;
    return dt / (double)(iters * 5);
}

static double bench_aead_256(EVP_KDF *hkdf, EVP_CIPHER *cipher, int is_siv, int iters) {
    uint8_t vmk[32], dek[32], nonce[12], aad[38], pt[256], ct[288], out[288], tag[16];
    memset(vmk, 0x42, sizeof(vmk));
    memset(nonce, 0x11, sizeof(nonce));
    memset(aad, 0x33, sizeof(aad));
    memset(pt, 0x61, sizeof(pt));
    EVP_CIPHER_CTX *ec = EVP_CIPHER_CTX_new();
    EVP_CIPHER_CTX *dc = EVP_CIPHER_CTX_new();
    uint64_t acc = 0;
    double t0 = now_ns();
    for (int i = 0; i < iters; i++) {
        nonce[0] = (uint8_t)(i & 255);
        hkdf_derive_32(hkdf, vmk, (uint64_t)(i + 1), dek);
        int l1 = 0, l2 = 0;
        EVP_EncryptInit_ex2(ec, cipher, dek, nonce, NULL);
        EVP_EncryptUpdate(ec, NULL, &l1, aad, (int)sizeof(aad));
        EVP_EncryptUpdate(ec, ct, &l1, pt, (int)sizeof(pt));
        EVP_EncryptFinal_ex(ec, ct + l1, &l2);
        OSSL_PARAM tp[2] = {
            OSSL_PARAM_construct_octet_string(OSSL_CIPHER_PARAM_AEAD_TAG, tag, 16),
            OSSL_PARAM_construct_end()
        };
        EVP_CIPHER_CTX_get_params(ec, tp);
        EVP_DecryptInit_ex2(dc, cipher, dek, nonce, NULL);
        EVP_CIPHER_CTX_set_params(dc, tp);
        EVP_DecryptUpdate(dc, NULL, &l1, aad, (int)sizeof(aad));
        EVP_DecryptUpdate(dc, out, &l1, ct, (int)sizeof(pt));
        int ok = EVP_DecryptFinal_ex(dc, out + l1, &l2);
        OPENSSL_cleanse(dek, sizeof(dek));
        acc += (uint64_t)(ok + out[0] + is_siv);
    }
    double dt = now_ns() - t0;
    EVP_CIPHER_CTX_free(ec);
    EVP_CIPHER_CTX_free(dc);
    g_sink ^= acc;
    return (dt / (double)iters) / 1000.0;
}

static double bench_blind_cut(int iters) {
    uint8_t secret[32], dig[32], audit_head[32];
    memset(secret, 0x55, sizeof(secret));
    memset(audit_head, 0x00, sizeof(audit_head));
    uint64_t acc = 0;
    double t0 = now_ns();
    for (int i = 0; i < iters; i++) {
        int ok1 = c_blind_browser_ok((int64_t)(i + 1), 1000, 1);
        secret[0] = (uint8_t)(i & 255);
        SHA256(secret, sizeof(secret), dig);
        int ok3 = c_publish_commit_ok(1, 1, 1, 2, 2, 3, 3, 1, 1, 0, 0, 0,
                                      1000, 5000, 13, 13, 5, 5, 6, 6, 10, 10,
                                      1, 1, 4, 4, 5, 5, 2, 2, 7, 7, 1, 1, 0);
        uint8_t abuf[64];
        memcpy(abuf, audit_head, 32);
        memcpy(abuf + 32, dig, 32);
        SHA256(abuf, 64, audit_head);
        acc += (uint64_t)(ok1 & ok3) + audit_head[0];
    }
    double dt = now_ns() - t0;
    g_sink ^= acc;
    return (dt / (double)iters) / 1000.0;
}

static double bench_argon2id(EVP_KDF *a2) {
    uint8_t out[32], salt[16];
    memset(salt, 0x77, sizeof(salt));
    uint32_t mem = 19456, iter = 2, lanes = 1, threads = 1;
    OSSL_PARAM params[7];
    params[0] = OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_PASSWORD, (void *)"Correct-Horse-42!", 17);
    params[1] = OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_SALT, salt, sizeof(salt));
    params[2] = OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_ARGON2_MEMCOST, &mem);
    params[3] = OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_ITER, &iter);
    params[4] = OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_ARGON2_LANES, &lanes);
    params[5] = OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_THREADS, &threads);
    params[6] = OSSL_PARAM_construct_end();
    EVP_KDF_CTX *ctx = EVP_KDF_CTX_new(a2);
    double t0 = now_ns();
    int ok = EVP_KDF_derive(ctx, out, sizeof(out), params);
    double dt_ms = (now_ns() - t0) / 1e6;
    EVP_KDF_CTX_free(ctx);
    g_sink ^= (uint64_t)(ok + out[0]);
    return dt_ms;
}

int main(int argc, char **argv) {
    const char *mode = (argc > 1) ? argv[1] : "all";
    EVP_KDF *hkdf = EVP_KDF_fetch(NULL, "HKDF", NULL);
    EVP_KDF *a2 = EVP_KDF_fetch(NULL, "ARGON2ID", NULL);
    EVP_CIPHER *siv = EVP_CIPHER_fetch(NULL, "AES-256-GCM-SIV", NULL);
    EVP_CIPHER *gcm = EVP_CIPHER_fetch(NULL, "AES-256-GCM", NULL);
    if (!hkdf || !a2 || !siv || !gcm) {
        fprintf(stderr, "OpenSSL 3.5 missing HKDF/ARGON2ID/AES-256-GCM-SIV/GCM\n");
        return 2;
    }

    if (strcmp(mode, "roots") == 0) {
        double s[11];
        bench_roots18(10000);
        for (int i = 0; i < 11; i++) s[i] = bench_roots18(50000);
        qsort(s, 11, sizeof(double), cmp_double);
        printf("{\"p50\":%.3f,\"p95\":%.3f,\"p99\":%.3f}\n", s[5], s[10], s[10]);
    } else if (strcmp(mode, "siv") == 0) {
        double s[11];
        bench_aead_256(hkdf, siv, 1, 100);
        for (int i = 0; i < 11; i++) s[i] = bench_aead_256(hkdf, siv, 1, 500);
        qsort(s, 11, sizeof(double), cmp_double);
        printf("{\"p50\":%.3f,\"p95\":%.3f,\"p99\":%.3f}\n", s[5], s[10], s[10]);
    } else if (strcmp(mode, "gcm") == 0) {
        double s[11];
        bench_aead_256(hkdf, gcm, 0, 100);
        for (int i = 0; i < 11; i++) s[i] = bench_aead_256(hkdf, gcm, 0, 500);
        qsort(s, 11, sizeof(double), cmp_double);
        printf("{\"p50\":%.3f,\"p95\":%.3f,\"p99\":%.3f}\n", s[5], s[10], s[10]);
    } else if (strcmp(mode, "blind") == 0) {
        double s[11];
        bench_blind_cut(2000);
        for (int i = 0; i < 11; i++) s[i] = bench_blind_cut(10000);
        qsort(s, 11, sizeof(double), cmp_double);
        printf("{\"p50\":%.3f,\"p95\":%.3f,\"p99\":%.3f}\n", s[5], s[10], s[10]);
    } else if (strcmp(mode, "argon2") == 0) {
        double s[7];
        bench_argon2id(a2);
        for (int i = 0; i < 7; i++) s[i] = bench_argon2id(a2);
        qsort(s, 7, sizeof(double), cmp_double);
        printf("{\"p50\":%.3f,\"p95\":%.3f,\"p99\":%.3f}\n", s[3], s[6], s[6]);
    } else {
        fprintf(stderr, "unknown mode: %s\n", mode);
        return 1;
    }

    EVP_CIPHER_free(gcm);
    EVP_CIPHER_free(siv);
    EVP_KDF_free(a2);
    EVP_KDF_free(hkdf);
    return 0;
}
