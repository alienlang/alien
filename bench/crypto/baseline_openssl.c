/* bench/crypto/baseline_openssl.c -- OpenSSL 3.5+ EVP arm for the classical + PQC crypto benchmark suite.
 * Build: gcc -std=c11 -O3 -march=native -Wall -Wextra -Werror baseline_openssl.c -o openssl-arm -lcrypto
 * Usage: openssl-arm verify | openssl-arm <workload>
 * Every workload has the inputs and iteration counts of bench/crypto/alien_arm.aln, and `verify` prints the SHA-256 of its final
 * output, which must be the same in every arm. The timed run differs from `verify` only in the nonces of p256_sign, see below.
 * Timed regions include the same one-time per-workload setup (inputs, keys, reference signature) as Alien.
 * Keys are loaded once, outside the loop, and contexts are reused, as in a program that uses a key more than once. The
 * *_new_key workloads load the key inside the loop. `verify` signs with the deterministic nonce of RFC 6979, so that all arms
 * give the same bytes; the timed run uses OpenSSL's default random nonce, which is faster. */
#define _POSIX_C_SOURCE 200809L
#include <openssl/core_names.h>
#include <openssl/crypto.h>
#include <openssl/ec.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/obj_mac.h>
#include <openssl/param_build.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define MAX_OUT 20000

typedef struct {
  unsigned char b[MAX_OUT];
  size_t n;
} Out;

static void die(const char *what) {
  fprintf(stderr, "openssl-arm: %s failed\n", what);
  ERR_print_errors_fp(stderr);
  exit(1);
}

static void must(int ok, const char *what) {
  if (!ok) die(what);
}

static void gen(unsigned char *p, size_t n, unsigned mul, unsigned add) {
  for (size_t i = 0; i < n; i++) p[i] = (unsigned char)((i * mul + add) & 255);
}

static void put(Out *o, const unsigned char *p, size_t n) {
  must(n <= MAX_OUT, "output size");
  memcpy(o->b, p, n);
  o->n = n;
}

static EVP_MD *g_sha256, *g_sha512, *g_sha3;

static void digest(EVP_MD_CTX *c, const EVP_MD *md, const unsigned char *p, size_t n, unsigned char *out) {
  unsigned int len = 0;
  must(EVP_DigestInit_ex2(c, md, NULL) && EVP_DigestUpdate(c, p, n) && EVP_DigestFinal_ex(c, out, &len), "digest");
}

/* AEAD chain shared by AES-128/256-GCM and ChaCha20-Poly1305: seal pt, open it back, next pt = ciphertext. */
static void aead_loop(const char *alg, int n, const unsigned char *key, const unsigned char *nonce, Out *o) {
  enum { PT = 16384 };
  static unsigned char pt[PT], ct[PT + 16], back[PT];
  unsigned char aad[16];
  int len = 0;
  EVP_CIPHER *ciph = EVP_CIPHER_fetch(NULL, alg, NULL);
  EVP_CIPHER_CTX *enc = EVP_CIPHER_CTX_new(), *dec = EVP_CIPHER_CTX_new();
  must(ciph && enc && dec, "cipher setup");
  gen(pt, PT, 131, 17);
  gen(aad, 16, 37, 3);
  must(EVP_EncryptInit_ex2(enc, ciph, key, nonce, NULL) && EVP_DecryptInit_ex2(dec, ciph, key, nonce, NULL), "init");
  for (int i = 0; i < n; i++) {
    must(EVP_EncryptInit_ex2(enc, NULL, NULL, nonce, NULL), "enc reinit");
    must(EVP_EncryptUpdate(enc, NULL, &len, aad, 16), "enc aad");
    must(EVP_EncryptUpdate(enc, ct, &len, pt, PT) && len == PT, "enc");
    must(EVP_EncryptFinal_ex(enc, ct + PT, &len), "enc final");
    must(EVP_CIPHER_CTX_ctrl(enc, EVP_CTRL_AEAD_GET_TAG, 16, ct + PT), "get tag");
    must(EVP_DecryptInit_ex2(dec, NULL, NULL, nonce, NULL), "dec reinit");
    must(EVP_DecryptUpdate(dec, NULL, &len, aad, 16), "dec aad");
    must(EVP_DecryptUpdate(dec, back, &len, ct, PT) && len == PT, "dec");
    must(EVP_CIPHER_CTX_ctrl(dec, EVP_CTRL_AEAD_SET_TAG, 16, ct + PT), "set tag");
    must(EVP_DecryptFinal_ex(dec, back + PT, &len) > 0, "aead open");
    memcpy(pt, ct, PT);
  }
  put(o, ct, PT + 16);
  EVP_CIPHER_CTX_free(enc);
  EVP_CIPHER_CTX_free(dec);
  EVP_CIPHER_free(ciph);
}

static void w_aes(int n, Out *o) {
  unsigned char k[16], iv[12];
  gen(k, 16, 37, 1);
  gen(iv, 12, 37, 2);
  aead_loop("AES-128-GCM", n, k, iv, o);
}

static void w_aes256(int n, Out *o) {
  unsigned char k[32], iv[12];
  gen(k, 32, 37, 13);
  gen(iv, 12, 37, 14);
  aead_loop("AES-256-GCM", n, k, iv, o);
}

static void w_chacha(int n, Out *o) {
  unsigned char k[32], iv[12];
  gen(k, 32, 37, 4);
  gen(iv, 12, 37, 5);
  aead_loop("ChaCha20-Poly1305", n, k, iv, o);
}

static void hash_loop(const EVP_MD *md, size_t size, int n, Out *o) {
  unsigned char *buf = malloc(size), d[64];
  EVP_MD_CTX *c = EVP_MD_CTX_new();
  int dlen = EVP_MD_get_size(md);
  must(buf && c && dlen > 0 && dlen <= 64, "alloc");
  gen(buf, size, 131, 17);
  for (int i = 0; i < n; i++) digest(c, md, buf, size, d);
  put(o, d, (size_t)dlen);
  EVP_MD_CTX_free(c);
  free(buf);
}

static void w_sha256(int n, Out *o) { hash_loop(g_sha256, 65536, n, o); }
static void w_sha512(int n, Out *o) { hash_loop(g_sha512, 65536, n, o); }
static void w_sha3(int n, Out *o) { hash_loop(g_sha3, 16384, n, o); }

/* 1 in `verify`: deterministic ECDSA nonces. 0 in timed runs: the library default. */
static int g_deterministic;

/* One private key against a chain of peers: the shared secret is the next peer's public key. The private key and its
 * context are set up once; each peer key is loaded in the loop. */
static void w_x25519(int n, Out *o) {
  unsigned char k[32], u[32] = {9};
  gen(k, 32, 37, 1);
  EVP_PKEY *sk = EVP_PKEY_new_raw_private_key(EVP_PKEY_X25519, NULL, k, 32);
  EVP_PKEY_CTX *c = sk ? EVP_PKEY_CTX_new_from_pkey(NULL, sk, NULL) : NULL;
  must(c && EVP_PKEY_derive_init(c) > 0, "x25519 init");
  for (int i = 0; i < n; i++) {
    size_t len = 32;
    EVP_PKEY *pk = EVP_PKEY_new_raw_public_key(EVP_PKEY_X25519, NULL, u, 32);
    must(pk && EVP_PKEY_derive_set_peer_ex(c, pk, 0) > 0 && EVP_PKEY_derive(c, u, &len) > 0 && len == 32, "x25519");
    EVP_PKEY_free(pk);
  }
  put(o, u, 32);
  EVP_PKEY_CTX_free(c);
  EVP_PKEY_free(sk);
}

/* RFC 7748 section 5.2 iteration (k, u) <- (X25519(k, u), k) with a new private key each time. Loading a private key computes
 * its public key, which the output includes, so every arm does both multiplications. */
static void w_x25519_new(int n, Out *o) {
  unsigned char k[32] = {9}, u[32] = {9}, r[64];
  for (int i = 0; i < n; i++) {
    size_t len = 32, plen = 32;
    EVP_PKEY *sk = EVP_PKEY_new_raw_private_key(EVP_PKEY_X25519, NULL, k, 32);
    EVP_PKEY *pk = EVP_PKEY_new_raw_public_key(EVP_PKEY_X25519, NULL, u, 32);
    EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_pkey(NULL, sk, NULL);
    must(sk && pk && c && EVP_PKEY_derive_init(c) > 0, "x25519 init");
    must(EVP_PKEY_derive_set_peer_ex(c, pk, 0) > 0 && EVP_PKEY_derive(c, r, &len) > 0 && len == 32, "x25519");
    must(EVP_PKEY_get_raw_public_key(sk, r + 32, &plen) && plen == 32, "x25519 public");
    EVP_PKEY_CTX_free(c);
    EVP_PKEY_free(pk);
    EVP_PKEY_free(sk);
    memcpy(u, k, 32);
    memcpy(k, r, 32);
  }
  put(o, r, 64);
}

static EVP_PKEY *ed_key(void) {
  unsigned char seed[32];
  gen(seed, 32, 37, 6);
  EVP_PKEY *k = EVP_PKEY_new_raw_private_key(EVP_PKEY_ED25519, NULL, seed, 32);
  must(k != NULL, "ed25519 key");
  return k;
}

static void w_ed_sign(int n, Out *o) {
  unsigned char msg[64];
  size_t mlen = 64;
  EVP_PKEY *k = ed_key();
  EVP_MD_CTX *c = EVP_MD_CTX_new();
  gen(msg, 64, 37, 7);
  must(c && EVP_DigestSignInit_ex(c, NULL, NULL, NULL, NULL, k, NULL), "ed sign init");
  for (int i = 0; i < n; i++) {
    unsigned char sig[64];
    size_t slen = 64;
    must(EVP_DigestSignInit(c, NULL, NULL, NULL, NULL) && EVP_DigestSign(c, sig, &slen, msg, mlen), "ed sign");
    memcpy(msg, sig, 64);
  }
  put(o, msg, mlen);
  EVP_MD_CTX_free(c);
  EVP_PKEY_free(k);
}

static void w_ed_verify(int n, Out *o) {
  unsigned char msg[64], sig[64];
  size_t slen = 64;
  EVP_PKEY *k = ed_key();
  EVP_MD_CTX *c = EVP_MD_CTX_new();
  gen(msg, 64, 37, 7);
  must(c && EVP_DigestSignInit_ex(c, NULL, NULL, NULL, NULL, k, NULL) && EVP_DigestSign(c, sig, &slen, msg, 64),
       "ed ref sign");
  EVP_MD_CTX_reset(c);
  must(EVP_DigestVerifyInit_ex(c, NULL, NULL, NULL, NULL, k, NULL), "ed verify init");
  for (int i = 0; i < n; i++) {
    must(EVP_DigestVerifyInit(c, NULL, NULL, NULL, NULL) == 1 && EVP_DigestVerify(c, sig, 64, msg, 64) == 1,
         "ed25519 verify");
  }
  put(o, sig, 64);
  EVP_MD_CTX_free(c);
  EVP_PKEY_free(k);
}

/* Build a P-256 EVP_PKEY from the shared 32-byte scalar plus its EC_POINT_mul-derived SEC1 public key. */
static EVP_PKEY *p256_key(void) {
  unsigned char d[32], pub[65];
  gen(d, 32, 37, 8);
  EC_GROUP *g = EC_GROUP_new_by_curve_name(NID_X9_62_prime256v1);
  BIGNUM *bn = BN_bin2bn(d, 32, NULL);
  EC_POINT *pt = g ? EC_POINT_new(g) : NULL;
  must(g && bn && pt && EC_POINT_mul(g, pt, bn, NULL, NULL, NULL), "p256 pub");
  must(EC_POINT_point2oct(g, pt, POINT_CONVERSION_UNCOMPRESSED, pub, 65, NULL) == 65, "p256 oct");
  OSSL_PARAM_BLD *b = OSSL_PARAM_BLD_new();
  must(b && OSSL_PARAM_BLD_push_utf8_string(b, OSSL_PKEY_PARAM_GROUP_NAME, "P-256", 0), "bld");
  must(OSSL_PARAM_BLD_push_BN(b, OSSL_PKEY_PARAM_PRIV_KEY, bn), "bld priv");
  must(OSSL_PARAM_BLD_push_octet_string(b, OSSL_PKEY_PARAM_PUB_KEY, pub, 65), "bld pub");
  OSSL_PARAM *ps = OSSL_PARAM_BLD_to_param(b);
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_name(NULL, "EC", NULL);
  EVP_PKEY *k = NULL;
  must(ps && c && EVP_PKEY_fromdata_init(c) > 0 && EVP_PKEY_fromdata(c, &k, EVP_PKEY_KEYPAIR, ps) > 0, "p256 key");
  EVP_PKEY_CTX_free(c);
  OSSL_PARAM_free(ps);
  OSSL_PARAM_BLD_free(b);
  EC_POINT_free(pt);
  BN_free(bn);
  EC_GROUP_free(g);
  return k;
}

/* ECDSA P-256/SHA-256 signature of msg as DER; returns its length. */
static size_t p256_sign_der(EVP_PKEY_CTX *c, EVP_MD_CTX *mc, const unsigned char *msg, size_t mlen, unsigned char *der) {
  unsigned char dg[32];
  size_t dlen = 80;
  digest(mc, g_sha256, msg, mlen, dg);
  must(EVP_PKEY_sign(c, der, &dlen, dg, 32) > 0, "p256 sign");
  return dlen;
}

static EVP_PKEY_CTX *p256_signer(EVP_PKEY *k, int deterministic) {
  unsigned int nonce_type = 1;
  OSSL_PARAM ps[] = {OSSL_PARAM_construct_uint(OSSL_SIGNATURE_PARAM_NONCE_TYPE, &nonce_type),
                     OSSL_PARAM_construct_utf8_string(OSSL_SIGNATURE_PARAM_DIGEST, "SHA256", 0),
                     OSSL_PARAM_construct_end()};
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_pkey(NULL, k, NULL);
  must(c && EVP_PKEY_sign_init_ex(c, deterministic ? ps : NULL) > 0, "p256 sign init");
  return c;
}

/* Sign chain: the first 64 bytes of each DER signature are the next message. */
static void w_p256_sign(int n, Out *o) {
  unsigned char msg[64], der[80];
  size_t dlen = 0;
  EVP_PKEY *k = p256_key();
  EVP_PKEY_CTX *c = p256_signer(k, g_deterministic);
  EVP_MD_CTX *mc = EVP_MD_CTX_new();
  gen(msg, 64, 37, 7);
  for (int i = 0; i < n; i++) {
    dlen = p256_sign_der(c, mc, msg, 64, der);
    must(dlen >= 64, "p256 sign length");
    memcpy(msg, der, 64);
  }
  put(o, der, dlen);
  EVP_MD_CTX_free(mc);
  EVP_PKEY_CTX_free(c);
  EVP_PKEY_free(k);
}

static void w_p256_verify(int n, Out *o) {
  unsigned char msg[64], dg[32], der[80];
  EVP_PKEY *k = p256_key();
  EVP_PKEY_CTX *c = p256_signer(k, 1);
  EVP_MD_CTX *mc = EVP_MD_CTX_new();
  gen(msg, 64, 37, 7);
  size_t dlen = p256_sign_der(c, mc, msg, 64, der);
  EVP_PKEY_CTX *v = EVP_PKEY_CTX_new_from_pkey(NULL, k, NULL);
  must(v && EVP_PKEY_verify_init(v) > 0, "p256 verify init");
  for (int i = 0; i < n; i++) {
    digest(mc, g_sha256, msg, 64, dg);
    must(EVP_PKEY_verify(v, der, dlen, dg, 32) == 1, "p256 verify");
  }
  put(o, der, dlen);
  EVP_PKEY_CTX_free(v);
  EVP_MD_CTX_free(mc);
  EVP_PKEY_CTX_free(c);
  EVP_PKEY_free(k);
}

/* Deterministic keygen for ML-KEM-768 (seed = d||z) or ML-DSA-65 (seed = xi). */
static EVP_PKEY *pq_keygen(const char *alg, const char *param, const unsigned char *seed, size_t slen) {
  OSSL_PARAM ps[] = {OSSL_PARAM_construct_octet_string(param, (void *)seed, slen), OSSL_PARAM_construct_end()};
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_name(NULL, alg, NULL);
  EVP_PKEY *k = NULL;
  must(c && EVP_PKEY_keygen_init(c) > 0 && EVP_PKEY_CTX_set_params(c, ps) > 0 && EVP_PKEY_generate(c, &k) > 0,
       "pq keygen");
  EVP_PKEY_CTX_free(c);
  return k;
}

static EVP_PKEY *kem_key(const unsigned char *d, const unsigned char *z) {
  unsigned char seed[64];
  memcpy(seed, d, 32);
  memcpy(seed + 32, z, 32);
  return pq_keygen("ML-KEM-768", OSSL_PKEY_PARAM_ML_KEM_SEED, seed, 64);
}

static void kem_inputs(unsigned char *d, unsigned char *z, unsigned char *m) {
  gen(d, 32, 37, 9);
  gen(z, 32, 37, 10);
  gen(m, 32, 37, 11);
}

/* Keygen chain on one context: the first 32 bytes of ek are the next d. */
static void w_kem_keygen(int n, Out *o) {
  unsigned char seed[64], m[32], ek[1184];
  kem_inputs(seed, seed + 32, m);
  OSSL_PARAM ps[] = {OSSL_PARAM_construct_octet_string(OSSL_PKEY_PARAM_ML_KEM_SEED, seed, 64), OSSL_PARAM_construct_end()};
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_name(NULL, "ML-KEM-768", NULL);
  must(c && EVP_PKEY_keygen_init(c) > 0, "mlkem keygen init");
  for (int i = 0; i < n; i++) {
    size_t len = sizeof ek;
    EVP_PKEY *k = NULL;
    must(EVP_PKEY_CTX_set_params(c, ps) > 0 && EVP_PKEY_generate(c, &k) > 0, "mlkem keygen");
    must(EVP_PKEY_get_raw_public_key(k, ek, &len) && len == 1184, "mlkem ek");
    EVP_PKEY_free(k);
    memcpy(seed, ek, 32);
  }
  put(o, ek, 1184);
  EVP_PKEY_CTX_free(c);
}

/* Derandomized ML-KEM-768 encapsulation with explicit message m via the OpenSSL `ikme` parameter. */
static void kem_encaps(EVP_PKEY_CTX *c, const unsigned char *m, unsigned char *ct, unsigned char *ss) {
  size_t clen = 1088, slen = 32;
  OSSL_PARAM ps[] = {OSSL_PARAM_construct_octet_string(OSSL_KEM_PARAM_IKME, (void *)m, 32), OSSL_PARAM_construct_end()};
  must(EVP_PKEY_encapsulate_init(c, ps) > 0 && EVP_PKEY_encapsulate(c, ct, &clen, ss, &slen) > 0, "mlkem encaps");
  must(clen == 1088 && slen == 32, "mlkem sizes");
}

static EVP_PKEY_CTX *kem_pub_ctx(EVP_PKEY *k, EVP_PKEY **pub) {
  unsigned char ek[1184];
  size_t len = sizeof ek;
  must(EVP_PKEY_get_raw_public_key(k, ek, &len), "mlkem ek");
  *pub = EVP_PKEY_new_raw_public_key_ex(NULL, "ML-KEM-768", NULL, ek, len);
  EVP_PKEY_CTX *c = *pub ? EVP_PKEY_CTX_new_from_pkey(NULL, *pub, NULL) : NULL;
  must(c != NULL, "mlkem pub ctx");
  return c;
}

static void w_kem_encaps(int n, Out *o) {
  unsigned char d[32], z[32], m[32], buf[1088 + 32];
  kem_inputs(d, z, m);
  EVP_PKEY *k = kem_key(d, z), *pub = NULL;
  EVP_PKEY_CTX *c = kem_pub_ctx(k, &pub);
  for (int i = 0; i < n; i++) {
    kem_encaps(c, m, buf, buf + 1088);
    memcpy(m, buf + 1088, 32);
  }
  put(o, buf, sizeof buf);
  EVP_PKEY_CTX_free(c);
  EVP_PKEY_free(pub);
  EVP_PKEY_free(k);
}

/* The same chain with the public key loaded from its bytes for every message. */
static void w_kem_encaps_new(int n, Out *o) {
  unsigned char d[32], z[32], m[32], ek[1184], buf[1088 + 32];
  size_t len = sizeof ek;
  kem_inputs(d, z, m);
  EVP_PKEY *k = kem_key(d, z);
  must(EVP_PKEY_get_raw_public_key(k, ek, &len), "mlkem ek");
  for (int i = 0; i < n; i++) {
    EVP_PKEY *pub = EVP_PKEY_new_raw_public_key_ex(NULL, "ML-KEM-768", NULL, ek, len);
    EVP_PKEY_CTX *c = pub ? EVP_PKEY_CTX_new_from_pkey(NULL, pub, NULL) : NULL;
    must(c != NULL, "mlkem pub ctx");
    kem_encaps(c, m, buf, buf + 1088);
    memcpy(m, buf + 1088, 32);
    EVP_PKEY_CTX_free(c);
    EVP_PKEY_free(pub);
  }
  put(o, buf, sizeof buf);
  EVP_PKEY_free(k);
}

static void w_kem_decaps(int n, Out *o) {
  unsigned char d[32], z[32], m[32], ct[1088], ss[32], got[32];
  kem_inputs(d, z, m);
  EVP_PKEY *k = kem_key(d, z), *pub = NULL;
  EVP_PKEY_CTX *c = kem_pub_ctx(k, &pub);
  kem_encaps(c, m, ct, ss);
  EVP_PKEY_CTX *dc = EVP_PKEY_CTX_new_from_pkey(NULL, k, NULL);
  must(dc && EVP_PKEY_decapsulate_init(dc, NULL) > 0, "mlkem decaps init");
  for (int i = 0; i < n; i++) {
    size_t slen = 32;
    must(EVP_PKEY_decapsulate(dc, got, &slen, ct, 1088) > 0 && slen == 32 && !memcmp(got, ss, 32), "mlkem decaps");
  }
  put(o, ss, 32);
  EVP_PKEY_CTX_free(dc);
  EVP_PKEY_CTX_free(c);
  EVP_PKEY_free(pub);
  EVP_PKEY_free(k);
}

static EVP_PKEY *dsa_key(void) {
  unsigned char xi[32];
  gen(xi, 32, 37, 12);
  return pq_keygen("ML-DSA-65", OSSL_PKEY_PARAM_ML_DSA_SEED, xi, 32);
}

/* ML-DSA-65 key generation chain on one context: the first 32 bytes of the public key are the next seed. */
static void w_dsa_keygen(int n, Out *o) {
  unsigned char xi[32], pk[1952];
  gen(xi, 32, 37, 12);
  OSSL_PARAM ps[] = {OSSL_PARAM_construct_octet_string(OSSL_PKEY_PARAM_ML_DSA_SEED, xi, 32), OSSL_PARAM_construct_end()};
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_name(NULL, "ML-DSA-65", NULL);
  must(c && EVP_PKEY_keygen_init(c) > 0, "mldsa keygen init");
  for (int i = 0; i < n; i++) {
    size_t len = sizeof pk;
    EVP_PKEY *k = NULL;
    must(EVP_PKEY_CTX_set_params(c, ps) > 0 && EVP_PKEY_generate(c, &k) > 0, "mldsa keygen");
    must(EVP_PKEY_get_raw_public_key(k, pk, &len) && len == 1952, "mldsa pk");
    EVP_PKEY_free(k);
    memcpy(xi, pk, 32);
  }
  put(o, pk, 1952);
  EVP_PKEY_CTX_free(c);
}

/* Deterministic (rnd = 0^32) pure ML-DSA-65 signature with empty context. */
static size_t dsa_sign(EVP_PKEY_CTX *c, EVP_SIGNATURE *alg, const unsigned char *msg, size_t mlen, unsigned char *sig) {
  int det = 1;
  size_t slen = 3309;
  OSSL_PARAM ps[] = {OSSL_PARAM_construct_int(OSSL_SIGNATURE_PARAM_DETERMINISTIC, &det), OSSL_PARAM_construct_end()};
  must(EVP_PKEY_sign_message_init(c, alg, ps) > 0 && EVP_PKEY_sign(c, sig, &slen, msg, mlen) > 0, "mldsa sign");
  return slen;
}

static void w_dsa_sign(int n, Out *o) {
  static unsigned char msg[3309], sig[3309];
  size_t mlen = 64;
  EVP_PKEY *k = dsa_key();
  EVP_SIGNATURE *alg = EVP_SIGNATURE_fetch(NULL, "ML-DSA-65", NULL);
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_pkey(NULL, k, NULL);
  must(alg != NULL && c != NULL, "mldsa fetch");
  gen(msg, 64, 37, 7);
  for (int i = 0; i < n; i++) {
    mlen = dsa_sign(c, alg, msg, mlen, sig);
    memcpy(msg, sig, mlen);
  }
  put(o, msg, mlen);
  EVP_PKEY_CTX_free(c);
  EVP_SIGNATURE_free(alg);
  EVP_PKEY_free(k);
}

static void w_dsa_verify(int n, Out *o) {
  static unsigned char msg[64], sig[3309];
  EVP_PKEY *k = dsa_key();
  EVP_SIGNATURE *alg = EVP_SIGNATURE_fetch(NULL, "ML-DSA-65", NULL);
  must(alg != NULL, "mldsa fetch");
  gen(msg, 64, 37, 7);
  EVP_PKEY_CTX *c = EVP_PKEY_CTX_new_from_pkey(NULL, k, NULL);
  must(c != NULL, "mldsa verify ctx");
  size_t slen = dsa_sign(c, alg, msg, 64, sig);
  for (int i = 0; i < n; i++) {
    must(EVP_PKEY_verify_message_init(c, alg, NULL) > 0 && EVP_PKEY_verify(c, sig, slen, msg, 64) == 1,
         "mldsa verify");
  }
  put(o, sig, slen);
  EVP_PKEY_CTX_free(c);
  EVP_SIGNATURE_free(alg);
  EVP_PKEY_free(k);
}

/* The same check with the public key loaded from its bytes for every signature. */
static void w_dsa_verify_new(int n, Out *o) {
  static unsigned char msg[64], sig[3309], pk[1952];
  size_t plen = sizeof pk;
  EVP_PKEY *k = dsa_key();
  EVP_SIGNATURE *alg = EVP_SIGNATURE_fetch(NULL, "ML-DSA-65", NULL);
  EVP_PKEY_CTX *sc = EVP_PKEY_CTX_new_from_pkey(NULL, k, NULL);
  must(alg && sc && EVP_PKEY_get_raw_public_key(k, pk, &plen), "mldsa setup");
  gen(msg, 64, 37, 7);
  size_t slen = dsa_sign(sc, alg, msg, 64, sig);
  for (int i = 0; i < n; i++) {
    EVP_PKEY *pub = EVP_PKEY_new_raw_public_key_ex(NULL, "ML-DSA-65", NULL, pk, plen);
    EVP_PKEY_CTX *c = pub ? EVP_PKEY_CTX_new_from_pkey(NULL, pub, NULL) : NULL;
    must(c && EVP_PKEY_verify_message_init(c, alg, NULL) > 0 && EVP_PKEY_verify(c, sig, slen, msg, 64) == 1, "mldsa verify");
    EVP_PKEY_CTX_free(c);
    EVP_PKEY_free(pub);
  }
  put(o, sig, slen);
  EVP_PKEY_CTX_free(sc);
  EVP_SIGNATURE_free(alg);
  EVP_PKEY_free(k);
}

typedef struct {
  const char *name;
  int iters;
  void (*run)(int, Out *);
} Workload;

/* Ordered workload table; iteration counts match bench/crypto/alien_arm.aln `iters`. */
static const Workload W[] = {
    {"aes128gcm_16k", 20000, w_aes},     {"aes256gcm_16k", 20000, w_aes256},
    {"chacha20poly1305_16k", 10000, w_chacha},
    {"sha256_64k", 10000, w_sha256},     {"sha512_64k", 10000, w_sha512},
    {"sha3_256_16k", 2000, w_sha3},
    {"x25519", 1000, w_x25519},          {"ed25519_sign", 1000, w_ed_sign},
    {"ed25519_verify", 1000, w_ed_verify}, {"p256_sign", 1000, w_p256_sign},
    {"p256_verify", 1000, w_p256_verify}, {"mlkem768_keygen", 1000, w_kem_keygen},
    {"mlkem768_encaps", 1000, w_kem_encaps}, {"mlkem768_decaps", 1000, w_kem_decaps},
    {"mldsa65_keygen", 300, w_dsa_keygen}, {"mldsa65_sign", 100, w_dsa_sign},
    {"mldsa65_verify", 3000, w_dsa_verify},
    {"x25519_new_key", 1000, w_x25519_new}, {"mlkem768_encaps_new_key", 1000, w_kem_encaps_new},
    {"mldsa65_verify_new_key", 3000, w_dsa_verify_new},
};

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (double)ts.tv_sec * 1e3 + (double)ts.tv_nsec / 1e6;
}

/* Print " cpus=<list>": the CPUs this process may use, read back from the kernel. Some containers accept a taskset request and
 * ignore it, so the runner compares this with the CPU it asked for. */
static void print_cpus(void) {
  char line[4096];
  FILE *f = fopen("/proc/self/status", "r");
  while (f && fgets(line, sizeof line, f))
    if (!strncmp(line, "Cpus_allowed_list:", 18)) printf(" cpus=%s", line + 18 + strspn(line + 18, " \t"));
  if (f) fclose(f);
}

int main(int argc, char **argv) {
  static Out o;
  const size_t nw = sizeof W / sizeof W[0];
  if (argc != 2) {
    fprintf(stderr, "usage: %s version|verify|<workload>\n", argv[0]);
    return 2;
  }
  g_sha256 = EVP_MD_fetch(NULL, "SHA2-256", NULL);
  g_sha512 = EVP_MD_fetch(NULL, "SHA2-512", NULL);
  g_sha3 = EVP_MD_fetch(NULL, "SHA3-256", NULL);
  must(g_sha256 && g_sha512 && g_sha3, "md fetch");
  if (!strcmp(argv[1], "version")) {
    printf("%s\n", OpenSSL_version(OPENSSL_VERSION));
    return 0;
  }
  if (!strcmp(argv[1], "verify")) {
    EVP_MD_CTX *c = EVP_MD_CTX_new();
    g_deterministic = 1;
    for (size_t i = 0; i < nw; i++) {
      unsigned char d[32];
      W[i].run(W[i].iters, &o);
      digest(c, g_sha256, o.b, o.n, d);
      printf("%s/%d=", W[i].name, W[i].iters);
      for (int j = 0; j < 32; j++) printf("%02x", d[j]);
      printf("\n");
    }
    EVP_MD_CTX_free(c);
    return 0;
  }
  for (size_t i = 0; i < nw; i++) {
    if (strcmp(argv[1], W[i].name)) continue;
    W[i].run(W[i].iters < 10 ? 1 : W[i].iters / 10, &o);
    double t0 = now_ms();
    W[i].run(W[i].iters, &o);
    printf("%.6f", now_ms() - t0);
    print_cpus();
    return 0;
  }
  fprintf(stderr, "unknown workload: %s\n", argv[1]);
  return 2;
}
