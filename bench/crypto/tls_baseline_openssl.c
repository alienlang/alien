/* bench/crypto/tls_baseline_openssl.c -- OpenSSL 3.5.9 libssl/libcrypto arm for the RFC 8446 TLS 1.3 SansIO,
 * RFC 9001 QUIC 1-RTT packet protection, and Noise rev 34 AESGCM benchmark suite.
 * Build: gcc -std=c11 -O3 -march=native -Wall -Wextra -Werror tls_baseline_openssl.c -o tls-openssl -lssl -lcrypto
 * Usage: tls-openssl version | tls-openssl verify | tls-openssl <workload>
 * The tls13_client_* workloads time the client only: creating the connection, every SSL_do_handshake call and
 * freeing it. Reading the verdict is outside the clock. The server runs between these calls, outside the clock, because the
 * Alien arm has only a minimal server. */
#define _POSIX_C_SOURCE 200809L
#include <openssl/bio.h>
#include <openssl/core_names.h>
#include <openssl/crypto.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/kdf.h>
#include <openssl/params.h>
#include <openssl/sha.h>
#include <openssl/ssl.h>
#include <openssl/x509.h>
#include <openssl/x509v3.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static void die(const char *m) {
  fprintf(stderr, "tls_baseline_openssl: %s failed\n", m);
  ERR_print_errors_fp(stderr);
  exit(1);
}
static void must(int ok, const char *m) { if (!ok) die(m); }

static void gen(unsigned char *p, size_t n, unsigned mul, unsigned add) {
  for (size_t i = 0; i < n; i++) p[i] = (unsigned char)((i * mul + add) & 255);
}

static void sha256_hex(const unsigned char *p, size_t n, char out[65]) {
  unsigned char d[32];
  SHA256(p, n, d);
  for (int i = 0; i < 32; i++) sprintf(out + 2 * i, "%02x", d[i]);
  out[64] = 0;
}

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1000.0 + ts.tv_nsec / 1e6;
}

/* Add extension nid with the given text value to x. */
static void add_ext(X509 *x, X509V3_CTX *ctx, int nid, const char *value) {
  X509_EXTENSION *e = X509V3_EXT_conf_nid(NULL, ctx, nid, value);
  must(e && X509_add_ext(x, e, -1), "add_ext");
  X509_EXTENSION_free(e);
}

/* Set CN in name nm. */
static void set_cn(X509_NAME *nm, const char *cn) {
  must(X509_NAME_add_entry_by_txt(nm, "CN", MBSTRING_ASC, (const unsigned char *)cn, -1, -1, 0), "cn");
}

/* Generate an in-memory Ed25519 X.509v3 cert matching bench/crypto/tls_arm.aln. With root != NULL it is a leaf signed by a new
 * root, which is returned there. Otherwise it is self-signed (the mTLS client certificate). */
static void make_ed25519_cert(const unsigned char seed[32], const char *cn, int is_client,
                              EVP_PKEY **out_key, X509 **out_cert, X509 **root) {
  EVP_PKEY *k = EVP_PKEY_new_raw_private_key(EVP_PKEY_ED25519, NULL, seed, 32), *sk = k;
  X509 *x = X509_new();
  must(k && x, "cert alloc");
  must(X509_set_version(x, 2), "ver");
  ASN1_INTEGER_set(X509_get_serialNumber(x), 7);
  X509_gmtime_adj(X509_getm_notBefore(x), -86400);
  X509_gmtime_adj(X509_getm_notAfter(x), 86400 * 365);
  must(X509_set_pubkey(x, k), "pubkey");
  set_cn(X509_get_subject_name(x), cn);
  X509V3_CTX vctx;
  X509V3_set_ctx_nodb(&vctx);
  if (root) {
    unsigned char ca_seed[32];
    gen(ca_seed, 32, 29, 4);
    sk = EVP_PKEY_new_raw_private_key(EVP_PKEY_ED25519, NULL, ca_seed, 32);
    X509 *r = X509_new();
    must(sk && r, "root alloc");
    must(X509_set_version(r, 2), "ver");
    ASN1_INTEGER_set(X509_get_serialNumber(r), 1);
    X509_gmtime_adj(X509_getm_notBefore(r), -86400);
    X509_gmtime_adj(X509_getm_notAfter(r), 86400 * 365);
    set_cn(X509_get_subject_name(r), "Bench Root");
    must(X509_set_issuer_name(r, X509_get_subject_name(r)) && X509_set_pubkey(r, sk), "root");
    X509V3_set_ctx(&vctx, r, r, NULL, NULL, 0);
    add_ext(r, &vctx, NID_basic_constraints, "critical,CA:TRUE");
    add_ext(r, &vctx, NID_key_usage, "critical,keyCertSign");
    must(X509_sign(r, sk, NULL) > 0, "sign root");
    *root = r;
  }
  X509 *issuer = root ? *root : x;
  must(X509_set_issuer_name(x, X509_get_subject_name(issuer)), "issuer");
  X509V3_set_ctx(&vctx, issuer, x, NULL, NULL, 0);
  char san[128];
  snprintf(san, sizeof(san), "DNS:%s", cn);
  add_ext(x, &vctx, NID_basic_constraints, root ? "critical,CA:FALSE" : "critical,CA:TRUE");
  add_ext(x, &vctx, NID_key_usage, root ? "critical,digitalSignature" : "critical,digitalSignature,keyCertSign");
  add_ext(x, &vctx, NID_ext_key_usage, is_client ? "clientAuth" : "serverAuth");
  add_ext(x, &vctx, NID_subject_alt_name, san);
  must(X509_sign(x, sk, NULL) > 0, "sign");
  if (root) EVP_PKEY_free(sk);
  *out_key = k;
  *out_cert = x;
}

static int gck(SSL *s, unsigned char *c, size_t *l) {
  (void)s;
  memcpy(c, "bench-cookie-v1", 15);
  *l = 15;
  return 1;
}
static int vck(SSL *s, const unsigned char *c, size_t l) {
  (void)s;
  return l == 15 && memcmp(c, "bench-cookie-v1", 15) == 0;
}

/* Drive client & server SSL objects over in-memory BIO pairs to completion (including optional SSL_stateless HRR). Returns the
 * milliseconds spent in the client. */
static double drive_hs(SSL *cli, SSL *srv, int hrr) {
  double cli_ms = 0.0;
  int c_done = 0, s_done = 0, st_done = !hrr;
  for (int guard = 0; guard < 64 && (!c_done || !s_done); guard++) {
    if (!c_done) {
      double t = now_ms();
      int r = SSL_do_handshake(cli);
      cli_ms += now_ms() - t;
      if (r == 1) c_done = 1;
      else must(SSL_get_error(cli, r) == SSL_ERROR_WANT_READ || SSL_get_error(cli, r) == SSL_ERROR_WANT_WRITE, "cli hs");
    }
    if (!st_done) {
      int r = SSL_stateless(srv);
      if (r == 1) st_done = 1;
      else must(r == 0, "stateless");
    } else if (!s_done) {
      int r = SSL_do_handshake(srv);
      if (r == 1) s_done = 1;
      else must(SSL_get_error(srv, r) == SSL_ERROR_WANT_READ || SSL_get_error(srv, r) == SSL_ERROR_WANT_WRITE, "srv hs");
    }
  }
  must(c_done && s_done, "hs finish");
  return cli_ms;
}

/* One-direction transport for the record workloads: a write hands over the pointer, and the read copies the record once, as
 * a read from a socket does. The Alien arm copies each record once as well. The pointer stays valid, because every record is
 * read before the next one is written. */
static const char *hand_p;
static int hand_n;
static int hand_write(BIO *b, const char *p, int n) {
  BIO_clear_retry_flags(b);
  hand_p = p;
  hand_n = n;
  return n;
}
static int hand_read(BIO *b, char *p, int n) {
  BIO_clear_retry_flags(b);
  if (hand_n == 0) {
    BIO_set_retry_read(b);
    return -1;
  }
  if (n > hand_n) n = hand_n;
  memcpy(p, hand_p, (size_t)n);
  hand_p += n;
  hand_n -= n;
  return n;
}
static long hand_ctrl(BIO *b, int cmd, long l, void *p) {
  (void)b; (void)l; (void)p;
  return cmd == BIO_CTRL_FLUSH;
}
static BIO *hand_bio(void) {
  static BIO_METHOD *m;
  if (!m) {
    m = BIO_meth_new(BIO_get_new_index() | BIO_TYPE_SOURCE_SINK, "handover");
    must(m && BIO_meth_set_write(m, hand_write) && BIO_meth_set_read(m, hand_read) && BIO_meth_set_ctrl(m, hand_ctrl), "bio meth");
  }
  BIO *b = BIO_new(m);
  must(b != NULL, "bio");
  BIO_set_init(b, 1);
  return b;
}

static double w_tls_hs(int wu, int n, const char *suite, const char *grp, int hrr, int mtls, char hex65[65]) {
  unsigned char sseed[32], cseed[32];
  gen(sseed, 32, 37, 1);
  gen(cseed, 32, 43, 2);
  EVP_PKEY *skey = NULL, *ckey = NULL;
  X509 *scert = NULL, *ccert = NULL, *root = NULL;
  make_ed25519_cert(sseed, "bench.example", 0, &skey, &scert, &root);
  if (mtls) make_ed25519_cert(cseed, "cli.example", 1, &ckey, &ccert, NULL);

  SSL_CTX *sctx = SSL_CTX_new(TLS_server_method());
  SSL_CTX *cctx = SSL_CTX_new(TLS_client_method());
  must(sctx && cctx, "ctxs");
  must(SSL_CTX_set_min_proto_version(sctx, TLS1_3_VERSION) && SSL_CTX_set_max_proto_version(sctx, TLS1_3_VERSION), "sver");
  must(SSL_CTX_set_min_proto_version(cctx, TLS1_3_VERSION) && SSL_CTX_set_max_proto_version(cctx, TLS1_3_VERSION), "cver");
  must(SSL_CTX_set_ciphersuites(sctx, suite) && SSL_CTX_set_ciphersuites(cctx, suite), "suites");
  must(SSL_CTX_set1_groups_list(sctx, grp) && SSL_CTX_set1_groups_list(cctx, grp), "grps");
  must(SSL_CTX_use_certificate(sctx, scert) && SSL_CTX_use_PrivateKey(sctx, skey), "scert");
  SSL_CTX_set_num_tickets(sctx, 0);
  SSL_CTX_set_session_cache_mode(sctx, SSL_SESS_CACHE_OFF);
  SSL_CTX_set_session_cache_mode(cctx, SSL_SESS_CACHE_OFF);
  /* The server sends only the leaf, as in the Alien arm; the client holds the root. */
  SSL_CTX_set_mode(sctx, SSL_MODE_NO_AUTO_CHAIN);
  must(X509_STORE_add_cert(SSL_CTX_get_cert_store(cctx), root), "cstore");
  SSL_CTX_set_verify(cctx, SSL_VERIFY_PEER, NULL);
  /* Without the extra ChangeCipherSpec records and session id, as in the Alien arm. */
  SSL_CTX_clear_options(cctx, SSL_OP_ENABLE_MIDDLEBOX_COMPAT);
  SSL_CTX_clear_options(sctx, SSL_OP_ENABLE_MIDDLEBOX_COMPAT);
  if (hrr) {
    SSL_CTX_set_stateless_cookie_generate_cb(sctx, gck);
    SSL_CTX_set_stateless_cookie_verify_cb(sctx, vck);
  }
  if (mtls) {
    must(SSL_CTX_use_certificate(cctx, ccert) && SSL_CTX_use_PrivateKey(cctx, ckey), "ccert");
    must(X509_STORE_add_cert(SSL_CTX_get_cert_store(sctx), ccert), "sstore");
    SSL_CTX_set_verify(sctx, SSL_VERIFY_PEER | SSL_VERIFY_FAIL_IF_NO_PEER_CERT, NULL);
  }

  unsigned char acc[32] = {0};
  for (int phase = 0; phase < 2; phase++) {
    int count = (phase == 0) ? wu : n;
    double dt = 0.0;
    for (int i = 0; i < count; i++) {
      SSL *srv = SSL_new(sctx);
      BIO *b1 = NULL, *b2 = NULL;
      must(srv && BIO_new_bio_pair(&b1, 65536, &b2, 65536), "pair");
      SSL_set_bio(srv, b2, b2);
      SSL_set_accept_state(srv);
      double t = now_ms();
      SSL *cli = SSL_new(cctx);
      must(cli != NULL, "client");
      SSL_set_bio(cli, b1, b1);
      SSL_set_connect_state(cli);
      must(SSL_set_tlsext_host_name(cli, "bench.example"), "sni");
      must(SSL_set1_host(cli, "bench.example"), "host");
      dt += now_ms() - t;
      dt += drive_hs(cli, srv, hrr);
      must(SSL_get_verify_result(cli) == X509_V_OK, "cli verify");
      if (mtls) must(SSL_get_verify_result(srv) == X509_V_OK, "srv verify");
      size_t fl = SSL_get_finished(cli, acc, 32);
      must(fl >= 32, "fin");
      t = now_ms();
      SSL_free(cli);
      dt += now_ms() - t;
      SSL_free(srv);
    }
    if (phase == 1) {
      sha256_hex(acc, 32, hex65);
      SSL_CTX_free(sctx); SSL_CTX_free(cctx);
      X509_free(scert); X509_free(root); EVP_PKEY_free(skey);
      if (mtls) { X509_free(ccert); EVP_PKEY_free(ckey); }
      return dt;
    }
  }
  return 0.0;
}

static double w_tls_rec(int wu, int n, int chk, int plen, const char *suite, char hex65[65]) {
  unsigned char sseed[32];
  gen(sseed, 32, 37, 1);
  EVP_PKEY *skey = NULL; X509 *scert = NULL;
  make_ed25519_cert(sseed, "bench.example", 0, &skey, &scert, NULL);
  SSL_CTX *sctx = SSL_CTX_new(TLS_server_method()), *cctx = SSL_CTX_new(TLS_client_method());
  must(sctx && cctx, "ctxs");
  must(SSL_CTX_set_min_proto_version(sctx, TLS1_3_VERSION) && SSL_CTX_set_max_proto_version(sctx, TLS1_3_VERSION), "sver");
  must(SSL_CTX_set_min_proto_version(cctx, TLS1_3_VERSION) && SSL_CTX_set_max_proto_version(cctx, TLS1_3_VERSION), "cver");
  must(SSL_CTX_set_ciphersuites(sctx, suite) && SSL_CTX_set_ciphersuites(cctx, suite), "suites");
  must(SSL_CTX_use_certificate(sctx, scert) && SSL_CTX_use_PrivateKey(sctx, skey), "scert");
  SSL_CTX_set_num_tickets(sctx, 0);
  must(X509_STORE_add_cert(SSL_CTX_get_cert_store(cctx), scert), "cstore");
  SSL_CTX_set_verify(cctx, SSL_VERIFY_PEER, NULL);
  SSL *cli = SSL_new(cctx), *srv = SSL_new(sctx);
  BIO *b1 = NULL, *b2 = NULL;
  must(BIO_new_bio_pair(&b1, 65536, &b2, 65536), "pair");
  SSL_set_bio(cli, b1, b1); SSL_set_bio(srv, b2, b2);
  SSL_set_connect_state(cli); SSL_set_accept_state(srv);
  drive_hs(cli, srv, 0);
  SSL_set0_wbio(cli, hand_bio());
  SSL_set0_rbio(srv, hand_bio());

  static unsigned char buf[16384], rx[16384];
  unsigned char *cur = buf, *nxt = rx;
  gen(cur, (size_t)plen, 131, 17);
  for (int i = 0; i < wu; i++) {
    must(SSL_write(cli, cur, plen) == plen, "SSL_write wu");
    must(SSL_read(srv, nxt, plen) == plen, "SSL_read wu");
    unsigned char *tmp = cur; cur = nxt; nxt = tmp;
  }
  double t0 = now_ms();
  for (int i = 0; i < n; i++) {
    must(SSL_write(cli, cur, plen) == plen, "SSL_write");
    must(SSL_read(srv, nxt, plen) == plen, "SSL_read");
    if (chk) must(memcmp(nxt, cur, (size_t)plen) == 0, "rec pt eq");
    unsigned char *tmp = cur; cur = nxt; nxt = tmp;
  }
  double dt = now_ms() - t0;
  sha256_hex(cur, (size_t)plen, hex65);
  SSL_free(cli); SSL_free(srv);
  SSL_CTX_free(sctx); SSL_CTX_free(cctx);
  X509_free(scert); EVP_PKEY_free(skey);
  return dt;
}

/* RFC 8446 HKDF-Expand-Label with SHA-256 and an empty context; label is given with its "tls13 " prefix. */
static void expand_label(const unsigned char secret[32], const char *label, unsigned char *out, size_t n) {
  unsigned char info[64];
  size_t ll = strlen(label);
  info[0] = (unsigned char)(n >> 8); info[1] = (unsigned char)n; info[2] = (unsigned char)ll;
  memcpy(info + 3, label, ll);
  info[3 + ll] = 0;
  EVP_KDF *kdf = EVP_KDF_fetch(NULL, "HKDF", NULL);
  EVP_KDF_CTX *kc = EVP_KDF_CTX_new(kdf);
  int mode = EVP_KDF_HKDF_MODE_EXPAND_ONLY;
  OSSL_PARAM p[5] = {
    OSSL_PARAM_construct_int(OSSL_KDF_PARAM_MODE, &mode),
    OSSL_PARAM_construct_utf8_string(OSSL_KDF_PARAM_DIGEST, (char *)"SHA256", 0),
    OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_KEY, (void *)secret, 32),
    OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_INFO, info, ll + 4),
    OSSL_PARAM_construct_end()
  };
  must(kc && EVP_KDF_derive(kc, out, n, p) > 0, "hkdf");
  EVP_KDF_CTX_free(kc);
  EVP_KDF_free(kdf);
}

/* The key and IV come from the same traffic secret as in the Alien arm (RFC 9001 Section 5.1), so both arms produce the same
 * packets. Each ciphertext is the next plaintext; the digest covers the last ciphertext, its tag and the 5-byte mask. */
static double w_quic_1rtt(int wu, int n, int chk, int plen, int do_hp, char hex65[65]) {
  unsigned char sec[32], key[16], iv[12], nonce[12], hp_key[16], sample[16], hp_out[16];
  const unsigned char hdr[12] = "1RTT-HDR-12B";
  static unsigned char pt[16384], ct[16400 + 5], back[16384];
  gen(sec, 32, 37, 9);
  expand_label(sec, "tls13 quic key", key, 16);
  expand_label(sec, "tls13 quic iv", iv, 12);
  gen(hp_key, 16, 41, 3); gen(sample, 16, 17, 5);
  EVP_CIPHER *gcm = EVP_CIPHER_fetch(NULL, "AES-128-GCM", NULL);
  EVP_CIPHER *ecb = EVP_CIPHER_fetch(NULL, "AES-128-ECB", NULL);
  EVP_CIPHER_CTX *enc = EVP_CIPHER_CTX_new(), *dec = EVP_CIPHER_CTX_new(), *hp = EVP_CIPHER_CTX_new();
  must(gcm && ecb && enc && dec && hp, "quic ctx");
  must(EVP_EncryptInit_ex2(enc, gcm, key, iv, NULL) && EVP_DecryptInit_ex2(dec, gcm, key, iv, NULL), "gcm init");
  must(EVP_EncryptInit_ex2(hp, ecb, hp_key, NULL, NULL) && EVP_CIPHER_CTX_set_padding(hp, 0), "hp init");
  int len = 0;
  double dt = 0.0;
  for (int phase = 0; phase < 2; phase++) {
    int count = (phase == 0) ? wu : n;
    gen(pt, (size_t)plen, 131, 17);
    double t0 = (phase == 1) ? now_ms() : 0.0;
    for (int i = 0; i < count; i++) {
      memcpy(nonce, iv, 12);
      uint64_t pn = (uint64_t)i;
      for (int j = 0; j < 8; j++) nonce[11 - j] ^= (unsigned char)((pn >> (j * 8)) & 255);
      must(EVP_EncryptInit_ex2(enc, NULL, NULL, nonce, NULL), "q enc reinit");
      must(EVP_EncryptUpdate(enc, NULL, &len, hdr, 12), "q enc aad");
      must(EVP_EncryptUpdate(enc, ct, &len, pt, plen) && len == plen, "q enc");
      must(EVP_EncryptFinal_ex(enc, ct + plen, &len), "q enc fin");
      must(EVP_CIPHER_CTX_ctrl(enc, EVP_CTRL_AEAD_GET_TAG, 16, ct + plen), "q tag");
      if (do_hp) must(EVP_EncryptUpdate(hp, hp_out, &len, sample, 16) && len == 16, "q hp");
      must(EVP_DecryptInit_ex2(dec, NULL, NULL, nonce, NULL), "q dec reinit");
      must(EVP_DecryptUpdate(dec, NULL, &len, hdr, 12), "q dec aad");
      must(EVP_DecryptUpdate(dec, back, &len, ct, plen) && len == plen, "q dec");
      must(EVP_CIPHER_CTX_ctrl(dec, EVP_CTRL_AEAD_SET_TAG, 16, ct + plen), "q set tag");
      must(EVP_DecryptFinal_ex(dec, back + plen, &len) > 0, "q open");
      if (phase == 1 && chk) must(memcmp(back, pt, (size_t)plen) == 0, "q pt eq");
      memcpy(pt, ct, (size_t)plen);
    }
    if (phase == 1) dt = now_ms() - t0;
  }
  if (do_hp) memcpy(ct + plen + 16, hp_out, 5);
  sha256_hex(ct, (size_t)plen + 16 + (do_hp ? 5 : 0), hex65);
  EVP_CIPHER_CTX_free(enc); EVP_CIPHER_CTX_free(dec); EVP_CIPHER_CTX_free(hp);
  EVP_CIPHER_free(gcm); EVP_CIPHER_free(ecb);
  return dt;
}

static double w_noise_aesgcm_10m(int wu, int n, int chk, char hex65[65]) {
  enum { CHUNK = 16384 };
  unsigned char key[32], nonce[12] = {0};
  static unsigned char pt[CHUNK], ct[CHUNK + 16], back[CHUNK];
  gen(key, 32, 37, 21);
  gen(pt, CHUNK, 131, 17);
  EVP_CIPHER *gcm = EVP_CIPHER_fetch(NULL, "AES-256-GCM", NULL);
  EVP_CIPHER_CTX *enc = EVP_CIPHER_CTX_new(), *dec = EVP_CIPHER_CTX_new();
  must(gcm && enc && dec, "noise ctx");
  must(EVP_EncryptInit_ex2(enc, gcm, key, nonce, NULL) && EVP_DecryptInit_ex2(dec, gcm, key, nonce, NULL), "n init");
  int len = 0;
  uint64_t ctr = 0;
  for (int i = 0; i < wu * 640; i++, ctr++) {
    for (int j = 0; j < 8; j++) nonce[11 - j] = (unsigned char)((ctr >> (j * 8)) & 255);
    must(EVP_EncryptInit_ex2(enc, NULL, NULL, nonce, NULL), "n enc wu");
    must(EVP_EncryptUpdate(enc, ct, &len, pt, CHUNK) && len == CHUNK, "n enc");
    must(EVP_EncryptFinal_ex(enc, ct + CHUNK, &len), "n enc fin");
    must(EVP_CIPHER_CTX_ctrl(enc, EVP_CTRL_AEAD_GET_TAG, 16, ct + CHUNK), "n get tag");
    must(EVP_DecryptInit_ex2(dec, NULL, NULL, nonce, NULL), "n dec wu");
    must(EVP_DecryptUpdate(dec, back, &len, ct, CHUNK) && len == CHUNK, "n dec");
    must(EVP_CIPHER_CTX_ctrl(dec, EVP_CTRL_AEAD_SET_TAG, 16, ct + CHUNK), "n set tag");
    must(EVP_DecryptFinal_ex(dec, back + CHUNK, &len) > 0, "n open");
  }
  double t0 = now_ms();
  int total = n * 640;
  for (int i = 0; i < total; i++, ctr++) {
    for (int j = 0; j < 8; j++) nonce[11 - j] = (unsigned char)((ctr >> (j * 8)) & 255);
    must(EVP_EncryptInit_ex2(enc, NULL, NULL, nonce, NULL), "n enc reinit");
    must(EVP_EncryptUpdate(enc, ct, &len, pt, CHUNK) && len == CHUNK, "n enc");
    must(EVP_EncryptFinal_ex(enc, ct + CHUNK, &len), "n enc fin");
    must(EVP_CIPHER_CTX_ctrl(enc, EVP_CTRL_AEAD_GET_TAG, 16, ct + CHUNK), "n get tag");
    must(EVP_DecryptInit_ex2(dec, NULL, NULL, nonce, NULL), "n dec reinit");
    must(EVP_DecryptUpdate(dec, back, &len, ct, CHUNK) && len == CHUNK, "n dec");
    must(EVP_CIPHER_CTX_ctrl(dec, EVP_CTRL_AEAD_SET_TAG, 16, ct + CHUNK), "n set tag");
    must(EVP_DecryptFinal_ex(dec, back + CHUNK, &len) > 0, "n open");
    if (chk) must(memcmp(back, pt, CHUNK) == 0, "n pt eq");
  }
  double dt = now_ms() - t0;
  sha256_hex(ct, CHUNK + 16, hex65);
  EVP_CIPHER_CTX_free(enc); EVP_CIPHER_CTX_free(dec); EVP_CIPHER_free(gcm);
  return dt;
}

static int iters_of(const char *w) {
  if (strcmp(w, "tls13_client_x25519_aes128") == 0) return 200;
  if (strcmp(w, "tls13_client_pq_aes256") == 0) return 200;
  if (strcmp(w, "tls13_client_hrr_cookie") == 0) return 200;
  if (strcmp(w, "tls13_client_mtls_pq") == 0) return 200;
  if (strcmp(w, "tls13_rec_aes128gcm_16k") == 0) return 20000;
  if (strcmp(w, "tls13_rec_aes128gcm_1200b") == 0) return 50000;
  if (strcmp(w, "tls13_rec_aes256gcm_16k") == 0) return 20000;
  if (strcmp(w, "tls13_rec_chacha20_16k") == 0) return 10000;
  if (strcmp(w, "quic_1rtt_1200b") == 0) return 50000;
  if (strcmp(w, "quic_1rtt_16k") == 0) return 20000;
  if (strcmp(w, "noise_xx_aesgcm_10m") == 0) return 20;
  die("unknown workload");
  return 0;
}

static double run_w(const char *w, int wu, int n, int chk, char hex65[65]) {
  if (strcmp(w, "tls13_client_x25519_aes128") == 0) return w_tls_hs(wu, n, "TLS_AES_128_GCM_SHA256", "X25519", 0, 0, hex65);
  if (strcmp(w, "tls13_client_pq_aes256") == 0) return w_tls_hs(wu, n, "TLS_AES_256_GCM_SHA384", "X25519MLKEM768", 0, 0, hex65);
  if (strcmp(w, "tls13_client_hrr_cookie") == 0) return w_tls_hs(wu, n, "TLS_AES_128_GCM_SHA256", "X25519", 1, 0, hex65);
  if (strcmp(w, "tls13_client_mtls_pq") == 0) return w_tls_hs(wu, n, "TLS_AES_256_GCM_SHA384", "X25519MLKEM768", 0, 1, hex65);
  if (strcmp(w, "tls13_rec_aes128gcm_16k") == 0) return w_tls_rec(wu, n, chk, 16384, "TLS_AES_128_GCM_SHA256", hex65);
  if (strcmp(w, "tls13_rec_aes128gcm_1200b") == 0) return w_tls_rec(wu, n, chk, 1200, "TLS_AES_128_GCM_SHA256", hex65);
  if (strcmp(w, "tls13_rec_aes256gcm_16k") == 0) return w_tls_rec(wu, n, chk, 16384, "TLS_AES_256_GCM_SHA384", hex65);
  if (strcmp(w, "tls13_rec_chacha20_16k") == 0) return w_tls_rec(wu, n, chk, 16384, "TLS_CHACHA20_POLY1305_SHA256", hex65);
  if (strcmp(w, "quic_1rtt_1200b") == 0) return w_quic_1rtt(wu, n, chk, 1200, 1, hex65);
  if (strcmp(w, "quic_1rtt_16k") == 0) return w_quic_1rtt(wu, n, chk, 16384, 0, hex65);
  if (strcmp(w, "noise_xx_aesgcm_10m") == 0) return w_noise_aesgcm_10m(wu, n, chk, hex65);
  die("unknown workload");
  return 0.0;
}

/* Print " cpus=<list>" (see print_cpus in baseline_openssl.c). */
static void print_cpus(void) {
  char line[4096];
  FILE *f = fopen("/proc/self/status", "r");
  while (f && fgets(line, sizeof line, f))
    if (!strncmp(line, "Cpus_allowed_list:", 18)) printf(" cpus=%s", line + 18 + strspn(line + 18, " \t"));
  if (f) fclose(f);
}

int main(int argc, char **argv) {
  if (argc != 2) die("usage: tls-openssl version|verify|<workload>");
  if (strcmp(argv[1], "version") == 0) {
    printf("%s\n", OpenSSL_version(OPENSSL_VERSION_STRING));
    return 0;
  }
  static const char *ws[11] = {
    "tls13_client_x25519_aes128", "tls13_client_pq_aes256", "tls13_client_hrr_cookie", "tls13_client_mtls_pq",
    "tls13_rec_aes128gcm_16k", "tls13_rec_aes128gcm_1200b", "tls13_rec_aes256gcm_16k", "tls13_rec_chacha20_16k",
    "quic_1rtt_1200b", "quic_1rtt_16k", "noise_xx_aesgcm_10m"
  };
  char hx[65];
  if (strcmp(argv[1], "verify") == 0) {
    for (int i = 0; i < 11; i++) {
      int n = iters_of(ws[i]);
      int vn = n > 50 ? 10 : n;
      run_w(ws[i], 0, vn, 1, hx);
      printf("%s/%d of %d=%s\n", ws[i], vn, n, hx);
    }
    return 0;
  }
  int n = iters_of(argv[1]);
  int wu = n / 10;
  if (wu < 1) wu = 1;
  double dt = run_w(argv[1], wu, n, 0, hx);
  printf("%.3f", dt);
  print_cpus();
  return 0;
}
