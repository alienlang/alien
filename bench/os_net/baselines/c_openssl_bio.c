/* bench/os_net/baselines/c_openssl_bio.c -- Suite 3 & Suite 4 OpenSSL 3 memory-BIO TLS 1.3 baseline.
 *
 * Compiled with: gcc -O3 -march=native c_openssl_bio.c $(pkg-config --cflags --libs libssl libcrypto)
 * Suite 3 (in-memory-bio):
 *   - Full client+server pair TLS 1.3 handshake (TLS_AES_128_GCM_SHA256, X25519 and X25519MLKEM768
 *     when supported by OpenSSL 3.5+, Ed25519 X.509 cert with SSL_VERIFY_PEER)
 *   - 16 KiB TLS 1.3 record_16k_seal_only (unidirectional SSL_write only; raw BIO drain outside timer)
 *   - 16 KiB TLS 1.3 record_16k_write_read (bidirectional SSL_write + SSL_read encrypt+decrypt)
 * Suite 4 (os-kernel-socket / process-only): /proc/self/smaps Rss & Pss (also probed via smaps_probe).
 */
#define _GNU_SOURCE
#include <openssl/bio.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/ssl.h>
#include <openssl/x509.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define HS_WARMUP   200
#define HS_ITERS    1000
#define REC_WARMUP  200
#define REC_ITERS   2000
#define REC_BYTES   16384

static inline uint64_t now_ns(void) {
    struct timespec ts;
    if (clock_gettime(CLOCK_MONOTONIC, &ts) != 0) {
        perror("clock_gettime");
        exit(2);
    }
    return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static int cmp_u64(const void *a, const void *b) {
    uint64_t va = *(const uint64_t *)a;
    uint64_t vb = *(const uint64_t *)b;
    return (va < vb) ? -1 : (va > vb ? 1 : 0);
}

static int gen_self_signed_ed25519(EVP_PKEY **out_key, X509 **out_cert) {
    EVP_PKEY_CTX *pctx = EVP_PKEY_CTX_new_id(EVP_PKEY_ED25519, NULL);
    if (!pctx) return -1;
    EVP_PKEY *pkey = NULL;
    if (EVP_PKEY_keygen_init(pctx) <= 0 || EVP_PKEY_keygen(pctx, &pkey) <= 0) {
        EVP_PKEY_CTX_free(pctx);
        return -1;
    }
    EVP_PKEY_CTX_free(pctx);

    X509 *cert = X509_new();
    if (!cert) { EVP_PKEY_free(pkey); return -1; }
    X509_set_version(cert, 2);
    ASN1_INTEGER_set(X509_get_serialNumber(cert), 1);
    X509_gmtime_adj(X509_getm_notBefore(cert), -60);
    X509_gmtime_adj(X509_getm_notAfter(cert), 86400 * 365);
    X509_set_pubkey(cert, pkey);
    X509_NAME *name = X509_get_subject_name(cert);
    X509_NAME_add_entry_by_txt(name, "CN", MBSTRING_ASC, (const unsigned char *)"api.lan", -1, -1, 0);
    X509_set_issuer_name(cert, name);
    if (X509_sign(cert, pkey, NULL) <= 0) {
        X509_free(cert);
        EVP_PKEY_free(pkey);
        return -1;
    }
    *out_key = pkey;
    *out_cert = cert;
    return 0;
}

static int drive_handshake(SSL *cli, SSL *srv) {
    for (int step = 0; step < 32; step++) {
        int c_done = SSL_is_init_finished(cli);
        int s_done = SSL_is_init_finished(srv);
        if (c_done && s_done) return 0;
        if (!c_done) {
            int r = SSL_do_handshake(cli);
            if (r <= 0) {
                int err = SSL_get_error(cli, r);
                if (err != SSL_ERROR_WANT_READ && err != SSL_ERROR_WANT_WRITE) return -1;
            }
        }
        if (!s_done) {
            int r = SSL_do_handshake(srv);
            if (r <= 0) {
                int err = SSL_get_error(srv, r);
                if (err != SSL_ERROR_WANT_READ && err != SSL_ERROR_WANT_WRITE) return -1;
            }
        }
    }
    return (SSL_is_init_finished(cli) && SSL_is_init_finished(srv)) ? 0 : -1;
}

static SSL *make_ssl_pair_end(SSL_CTX *ctx, int is_srv, BIO *bio) {
    SSL *ssl = SSL_new(ctx);
    if (!ssl) return NULL;
    if (is_srv) SSL_set_accept_state(ssl);
    else SSL_set_connect_state(ssl);
    SSL_set_bio(ssl, bio, bio);
    return ssl;
}

static int run_one_handshake(SSL_CTX *cctx, SSL_CTX *sctx) {
    BIO *cbio = NULL, *sbio = NULL;
    if (!BIO_new_bio_pair(&cbio, 65536, &sbio, 65536)) return -1;
    SSL *cli = make_ssl_pair_end(cctx, 0, cbio);
    SSL *srv = make_ssl_pair_end(sctx, 1, sbio);
    if (!cli || !srv) {
        if (cli) SSL_free(cli); else BIO_free(cbio);
        if (srv) SSL_free(srv); else BIO_free(sbio);
        return -1;
    }
    int rc = drive_handshake(cli, srv);
    SSL_free(cli);
    SSL_free(srv);
    return rc;
}

typedef struct {
    int ok;
    double p50_us, p95_us, p99_us;
    double p50_ms, p95_ms, p99_ms;
    double ops_per_sec;
} hs_stats_t;

static int bench_handshake_group(EVP_PKEY *pkey, X509 *cert, const char *group, hs_stats_t *out) {
    memset(out, 0, sizeof(*out));
    SSL_CTX *sctx = SSL_CTX_new(TLS_server_method());
    SSL_CTX *cctx = SSL_CTX_new(TLS_client_method());
    if (!sctx || !cctx) {
        if (sctx) SSL_CTX_free(sctx);
        if (cctx) SSL_CTX_free(cctx);
        return -1;
    }
    SSL_CTX_set_min_proto_version(sctx, TLS1_3_VERSION);
    SSL_CTX_set_max_proto_version(sctx, TLS1_3_VERSION);
    SSL_CTX_set_min_proto_version(cctx, TLS1_3_VERSION);
    SSL_CTX_set_max_proto_version(cctx, TLS1_3_VERSION);
    SSL_CTX_set_ciphersuites(sctx, "TLS_AES_128_GCM_SHA256");
    SSL_CTX_set_ciphersuites(cctx, "TLS_AES_128_GCM_SHA256");
    if (SSL_CTX_set1_groups_list(sctx, group) != 1 ||
        SSL_CTX_set1_groups_list(cctx, group) != 1) {
        SSL_CTX_free(sctx);
        SSL_CTX_free(cctx);
        return 0; /* group unsupported */
    }
    if (SSL_CTX_use_certificate(sctx, cert) <= 0 || SSL_CTX_use_PrivateKey(sctx, pkey) <= 0) {
        SSL_CTX_free(sctx);
        SSL_CTX_free(cctx);
        return -1;
    }
    X509_STORE *store = SSL_CTX_get_cert_store(cctx);
    X509_STORE_add_cert(store, cert);
    SSL_CTX_set_verify(cctx, SSL_VERIFY_PEER, NULL);

    for (int i = 0; i < HS_WARMUP; i++) {
        if (run_one_handshake(cctx, sctx) != 0) {
            SSL_CTX_free(sctx);
            SSL_CTX_free(cctx);
            return -1;
        }
    }
    uint64_t samples[HS_ITERS];
    uint64_t th0 = now_ns();
    for (int i = 0; i < HS_ITERS; i++) {
        uint64_t t0 = now_ns();
        if (run_one_handshake(cctx, sctx) != 0) {
            SSL_CTX_free(sctx);
            SSL_CTX_free(cctx);
            return -1;
        }
        samples[i] = now_ns() - t0;
    }
    uint64_t th1 = now_ns();
    qsort(samples, HS_ITERS, sizeof(uint64_t), cmp_u64);
    double total_s = (double)(th1 - th0) / 1e9;
    out->ok = 1;
    out->p50_us = (double)samples[(size_t)(HS_ITERS * 0.50)] / 1e3;
    out->p95_us = (double)samples[(size_t)(HS_ITERS * 0.95)] / 1e3;
    out->p99_us = (double)samples[(size_t)(HS_ITERS * 0.99)] / 1e3;
    out->p50_ms = out->p50_us / 1e3;
    out->p95_ms = out->p95_us / 1e3;
    out->p99_ms = out->p99_us / 1e3;
    out->ops_per_sec = (double)HS_ITERS / total_s;

    SSL_CTX_free(sctx);
    SSL_CTX_free(cctx);
    return 1;
}

static void read_self_smaps(long *rss_kb, long *pss_kb) {
    *rss_kb = 0;
    *pss_kb = 0;
    FILE *f = fopen("/proc/self/smaps", "r");
    if (!f) return;
    char line[512];
    while (fgets(line, sizeof(line), f)) {
        long kb = 0;
        if (sscanf(line, "Rss: %ld kB", &kb) == 1) *rss_kb += kb;
        else if (sscanf(line, "Pss: %ld kB", &kb) == 1) *pss_kb += kb;
    }
    fclose(f);
}

int main(void) {
    EVP_PKEY *pkey = NULL;
    X509 *cert = NULL;
    if (gen_self_signed_ed25519(&pkey, &cert) != 0) {
        fprintf(stderr, "c_openssl_bio: keygen failed\n");
        return 1;
    }

    /* 1a. Classical X25519 client+server pair handshake */
    hs_stats_t hs_x25519;
    if (bench_handshake_group(pkey, cert, "X25519", &hs_x25519) != 1) {
        fprintf(stderr, "c_openssl_bio: X25519 handshake failed\n");
        return 1;
    }

    /* 1b. Hybrid Post-Quantum X25519MLKEM768 client+server pair handshake (OpenSSL 3.5+) */
    hs_stats_t hs_pq;
    int pq_rc = bench_handshake_group(pkey, cert, "X25519MLKEM768", &hs_pq);
    if (pq_rc < 0) {
        fprintf(stderr, "c_openssl_bio: X25519MLKEM768 handshake failed\n");
        return 1;
    }

    /* Setup TLS 1.3 contexts for 16 KiB record benchmarks */
    SSL_CTX *sctx = SSL_CTX_new(TLS_server_method());
    SSL_CTX *cctx = SSL_CTX_new(TLS_client_method());
    if (!sctx || !cctx) return 1;
    SSL_CTX_set_min_proto_version(sctx, TLS1_3_VERSION);
    SSL_CTX_set_max_proto_version(sctx, TLS1_3_VERSION);
    SSL_CTX_set_min_proto_version(cctx, TLS1_3_VERSION);
    SSL_CTX_set_max_proto_version(cctx, TLS1_3_VERSION);
    SSL_CTX_set_ciphersuites(sctx, "TLS_AES_128_GCM_SHA256");
    SSL_CTX_set_ciphersuites(cctx, "TLS_AES_128_GCM_SHA256");
    SSL_CTX_set1_groups_list(sctx, "X25519");
    SSL_CTX_set1_groups_list(cctx, "X25519");
    if (SSL_CTX_use_certificate(sctx, cert) <= 0 || SSL_CTX_use_PrivateKey(sctx, pkey) <= 0) return 1;
    X509_STORE_add_cert(SSL_CTX_get_cert_store(cctx), cert);
    SSL_CTX_set_verify(cctx, SSL_VERIFY_PEER, NULL);

    uint8_t tx[REC_BYTES], rx[REC_BYTES], drain_buf[REC_BYTES + 256];
    for (int i = 0; i < REC_BYTES; i++) tx[i] = (uint8_t)((i * 17 + 3) & 0xff);

    /* 2a. 16 KiB record_16k_seal_only (unidirectional SSL_write only; raw BIO drain outside timer) */
    BIO *cbio_s = NULL, *sbio_s = NULL;
    BIO_new_bio_pair(&cbio_s, 65536, &sbio_s, 65536);
    SSL *cli_s = make_ssl_pair_end(cctx, 0, cbio_s);
    SSL *srv_s = make_ssl_pair_end(sctx, 1, sbio_s);
    if (drive_handshake(cli_s, srv_s) != 0) return 1;

    for (int i = 0; i < REC_WARMUP; i++) {
        if (SSL_write(cli_s, tx, REC_BYTES) != REC_BYTES) return 1;
        if (BIO_read(sbio_s, drain_buf, sizeof(drain_buf)) <= 0) return 1;
    }
    uint64_t seal_samples[REC_ITERS];
    uint64_t seal_tot_ns = 0;
    for (int i = 0; i < REC_ITERS; i++) {
        uint64_t t0 = now_ns();
        if (SSL_write(cli_s, tx, REC_BYTES) != REC_BYTES) return 1;
        uint64_t dt = now_ns() - t0;
        seal_samples[i] = dt;
        seal_tot_ns += dt;
        /* Drain raw ciphertext from peer BIO outside timed region (zero decryption). */
        if (BIO_read(sbio_s, drain_buf, sizeof(drain_buf)) <= 0) return 1;
    }
    qsort(seal_samples, REC_ITERS, sizeof(uint64_t), cmp_u64);
    double seal_tot_s = (double)seal_tot_ns / 1e9;
    double seal_p50_us = (double)seal_samples[(size_t)(REC_ITERS * 0.50)] / 1000.0;
    double seal_p95_us = (double)seal_samples[(size_t)(REC_ITERS * 0.95)] / 1000.0;
    double seal_p99_us = (double)seal_samples[(size_t)(REC_ITERS * 0.99)] / 1000.0;
    double seal_ops = (double)REC_ITERS / seal_tot_s;
    double seal_mib_s = ((double)REC_ITERS * (double)REC_BYTES) / (1024.0 * 1024.0 * seal_tot_s);
    SSL_free(cli_s);
    SSL_free(srv_s);

    /* 2b. 16 KiB record_16k_write_read (bidirectional SSL_write + SSL_read encrypt+decrypt, plaintext verified) */
    BIO *cbio = NULL, *sbio = NULL;
    BIO_new_bio_pair(&cbio, 65536, &sbio, 65536);
    SSL *cli = make_ssl_pair_end(cctx, 0, cbio);
    SSL *srv = make_ssl_pair_end(sctx, 1, sbio);
    if (drive_handshake(cli, srv) != 0) return 1;

    for (int i = 0; i < REC_WARMUP; i++) {
        if (SSL_write(cli, tx, REC_BYTES) != REC_BYTES) return 1;
        if (SSL_read(srv, rx, REC_BYTES) != REC_BYTES) return 1;
        if (memcmp(rx, tx, REC_BYTES) != 0) return 1;
    }
    uint64_t rec_samples[REC_ITERS];
    uint64_t rec_tot_ns = 0;
    for (int i = 0; i < REC_ITERS; i++) {
        uint64_t t0 = now_ns();
        if (SSL_write(cli, tx, REC_BYTES) != REC_BYTES) return 1;
        if (SSL_read(srv, rx, REC_BYTES) != REC_BYTES) return 1;
        uint64_t dt = now_ns() - t0;
        if (memcmp(rx, tx, REC_BYTES) != 0) return 1;
        rec_samples[i] = dt;
        rec_tot_ns += dt;
    }
    qsort(rec_samples, REC_ITERS, sizeof(uint64_t), cmp_u64);
    double rec_total_s = (double)rec_tot_ns / 1e9;
    double rec_p50_us = (double)rec_samples[(size_t)(REC_ITERS * 0.50)] / 1000.0;
    double rec_p95_us = (double)rec_samples[(size_t)(REC_ITERS * 0.95)] / 1000.0;
    double rec_p99_us = (double)rec_samples[(size_t)(REC_ITERS * 0.99)] / 1000.0;
    double rec_ops = (double)REC_ITERS / rec_total_s;
    double rec_mib_s = ((double)REC_ITERS * (double)REC_BYTES) / (1024.0 * 1024.0 * rec_total_s);

    long rss_kb = 0, pss_kb = 0;
    read_self_smaps(&rss_kb, &pss_kb);

    SSL_free(cli);
    SSL_free(srv);
    SSL_CTX_free(cctx);
    SSL_CTX_free(sctx);
    X509_free(cert);
    EVP_PKEY_free(pkey);

    printf("{\"name\":\"c_openssl3_bio\",\"io_boundary\":\"in-memory-bio\",\"role\":\"standalone-tls-handshake\","
           "\"cipher\":\"TLS_AES_128_GCM_SHA256\",\"verify\":\"X509_Ed25519\",\"scope\":\"client_server_pair\","
           "\"handshake_x25519\":{\"warmup\":%d,\"iters\":%d,\"ok_iters\":%d,"
           "\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,"
           "\"p50_ms\":%.4f,\"p95_ms\":%.4f,\"p99_ms\":%.4f,\"ops_per_sec\":%.1f},",
           HS_WARMUP, HS_ITERS, HS_ITERS,
           hs_x25519.p50_us, hs_x25519.p95_us, hs_x25519.p99_us,
           hs_x25519.p50_ms, hs_x25519.p95_ms, hs_x25519.p99_ms, hs_x25519.ops_per_sec);
    if (hs_pq.ok) {
        printf("\"handshake_x25519mlkem768\":{\"supported\":true,\"warmup\":%d,\"iters\":%d,\"ok_iters\":%d,"
               "\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,"
               "\"p50_ms\":%.4f,\"p95_ms\":%.4f,\"p99_ms\":%.4f,\"ops_per_sec\":%.1f},",
               HS_WARMUP, HS_ITERS, HS_ITERS,
               hs_pq.p50_us, hs_pq.p95_us, hs_pq.p99_us,
               hs_pq.p50_ms, hs_pq.p95_ms, hs_pq.p99_ms, hs_pq.ops_per_sec);
    } else {
        printf("\"handshake_x25519mlkem768\":{\"supported\":false},");
    }
    printf("\"record_16k_seal_only\":{\"warmup\":%d,\"iters\":%d,\"ok_iters\":%d,\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.1f,\"mib_per_sec\":%.2f},"
           "\"record_16k_write_read\":{\"warmup\":%d,\"iters\":%d,\"ok_iters\":%d,\"p50_us\":%.3f,\"p95_us\":%.3f,\"p99_us\":%.3f,\"ops_per_sec\":%.1f,\"mib_per_sec\":%.2f},"
           "\"rss_kb\":%ld,\"pss_kb\":%ld}\n",
           REC_WARMUP, REC_ITERS, REC_ITERS, seal_p50_us, seal_p95_us, seal_p99_us, seal_ops, seal_mib_s,
           REC_WARMUP, REC_ITERS, REC_ITERS, rec_p50_us, rec_p95_us, rec_p99_us, rec_ops, rec_mib_s,
           rss_kb, pss_kb);
    return 0;
}
