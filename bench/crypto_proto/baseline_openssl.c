/* bench/crypto_proto/baseline_openssl.c -- OpenSSL 3.5 libcrypto arm (EVP APIs) for Argon2id, Noise_XX_25519_ChaChaPoly_SHA256
 * and age v1 X25519. libcrypto has no Noise or age functions, so this file holds a small driver for each protocol, as the C
 * and Go arms do; all cryptography is done by the library.
 *
 * Keys and contexts: algorithms are fetched and contexts created once, before the clock. A static key is loaded once, before
 * the clock. An ephemeral key is loaded once per handshake or file, which also gives its public key. Transport records set
 * the key once and then only the nonce.
 * Build: gcc -std=c11 -O3 -Wall -Wextra -Werror baseline_openssl.c -o openssl-arm -lcrypto
 * `features` prints "argon2id" if this libcrypto has Argon2id, else "none".
 * Usage: openssl-arm version | features | verify | argon2_p1 | argon2_p4 | noise_hs | noise_tr | age_enc | age_dec */
#define _POSIX_C_SOURCE 200809L
#include <openssl/core_names.h>
#include <openssl/crypto.h>
#include <openssl/err.h>
#include <openssl/evp.h>
#include <openssl/kdf.h>
#include <openssl/params.h>
#include <openssl/thread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

enum { FILE_LEN = 10485760, FRAME = 65512, FRAMES = 160, AGE_CHUNK = 65536 };

static EVP_MD_CTX *md_ctx;
static EVP_MD *sha256_md;
static EVP_MAC_CTX *mac_ctx;
static EVP_CIPHER_CTX *enc_ctx, *dec_ctx;
static EVP_KDF_CTX *argon2_ctx; /* NULL when this libcrypto was built without Argon2id */

static void must(int ok, const char *what) {
  if (ok) return;
  fprintf(stderr, "baseline_openssl: %s failed\n", what);
  ERR_print_errors_fp(stderr);
  exit(1);
}

static double now_ms(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return ts.tv_sec * 1000.0 + ts.tv_nsec / 1e6;
}

/* Fetch every algorithm and create every context once. */
static void setup(void) {
  EVP_MAC *hmac = EVP_MAC_fetch(NULL, "HMAC", NULL);
  EVP_CIPHER *cc = EVP_CIPHER_fetch(NULL, "ChaCha20-Poly1305", NULL);
  OSSL_PARAM mp[2] = {OSSL_PARAM_construct_utf8_string(OSSL_MAC_PARAM_DIGEST, (char *)"SHA256", 0), OSSL_PARAM_construct_end()};
  sha256_md = EVP_MD_fetch(NULL, "SHA256", NULL);
  md_ctx = EVP_MD_CTX_new();
  mac_ctx = EVP_MAC_CTX_new(hmac);
  enc_ctx = EVP_CIPHER_CTX_new();
  dec_ctx = EVP_CIPHER_CTX_new();
  must(hmac && cc && sha256_md && md_ctx && mac_ctx && enc_ctx && dec_ctx, "setup");
  must(EVP_MAC_CTX_set_params(mac_ctx, mp), "hmac digest");
  must(EVP_EncryptInit_ex2(enc_ctx, cc, NULL, NULL, NULL) && EVP_DecryptInit_ex2(dec_ctx, cc, NULL, NULL, NULL), "cipher");
  EVP_MAC_free(hmac);
  EVP_CIPHER_free(cc);
  EVP_KDF *kdf = EVP_KDF_fetch(NULL, "ARGON2ID", NULL);
  if (kdf) must((argon2_ctx = EVP_KDF_CTX_new(kdf)) != NULL, "argon2 ctx");
  EVP_KDF_free(kdf);
}

static void cleanup(void) {
  EVP_KDF_CTX_free(argon2_ctx);
  EVP_CIPHER_CTX_free(dec_ctx);
  EVP_CIPHER_CTX_free(enc_ctx);
  EVP_MAC_CTX_free(mac_ctx);
  EVP_MD_CTX_free(md_ctx);
  EVP_MD_free(sha256_md);
}

/* SHA-256 of a || b. */
static void sha256_2(const uint8_t *a, size_t an, const uint8_t *b, size_t bn, uint8_t out[32]) {
  must(EVP_DigestInit_ex2(md_ctx, sha256_md, NULL) && EVP_DigestUpdate(md_ctx, a, an) && (!bn || EVP_DigestUpdate(md_ctx, b, bn)) &&
           EVP_DigestFinal_ex(md_ctx, out, NULL), "sha256");
}

static void hmac(const uint8_t *key, size_t klen, const uint8_t *msg, size_t mlen, uint8_t out[32]) {
  size_t ol = 0;
  must(EVP_MAC_init(mac_ctx, key, klen, NULL) && (!mlen || EVP_MAC_update(mac_ctx, msg, mlen)) && EVP_MAC_final(mac_ctx, out, &ol, 32) &&
           ol == 32, "hmac");
}

/* HKDF-SHA256 with a 32-byte output. */
static void hkdf32(const uint8_t *salt, size_t slen, const uint8_t *ikm, size_t ilen, const char *info, uint8_t out[32]) {
  static const uint8_t zero[32];
  uint8_t prk[32], msg[64];
  size_t n = strlen(info);
  must(n < sizeof msg, "hkdf info");
  hmac(slen ? salt : zero, slen ? slen : 32, ikm, ilen, prk);
  memcpy(msg, info, n);
  msg[n] = 1;
  hmac(prk, 32, msg, n + 1, out);
}

/* ChaCha20-Poly1305: out = ciphertext || tag. A NULL key keeps the key of the last call. */
static void seal(const uint8_t *key, const uint8_t nonce[12], const uint8_t *ad, size_t adn, const uint8_t *pt, size_t n, uint8_t *out) {
  int len = 0;
  must(EVP_EncryptInit_ex2(enc_ctx, NULL, key, nonce, NULL), "seal init");
  if (adn) must(EVP_EncryptUpdate(enc_ctx, NULL, &len, ad, (int)adn), "seal ad");
  if (n) must(EVP_EncryptUpdate(enc_ctx, out, &len, pt, (int)n) && len == (int)n, "seal");
  must(EVP_EncryptFinal_ex(enc_ctx, out + n, &len) && EVP_CIPHER_CTX_ctrl(enc_ctx, EVP_CTRL_AEAD_GET_TAG, 16, out + n), "seal tag");
}

/* Open ct || tag (n bytes in total) into pt and check the tag. */
static void open_(const uint8_t *key, const uint8_t nonce[12], const uint8_t *ad, size_t adn, const uint8_t *ct, size_t n, uint8_t *pt) {
  int len = 0;
  must(n >= 16, "open length");
  n -= 16;
  must(EVP_DecryptInit_ex2(dec_ctx, NULL, key, nonce, NULL), "open init");
  must(EVP_CIPHER_CTX_ctrl(dec_ctx, EVP_CTRL_AEAD_SET_TAG, 16, (void *)(ct + n)), "open tag");
  if (adn) must(EVP_DecryptUpdate(dec_ctx, NULL, &len, ad, (int)adn), "open ad");
  if (n) must(EVP_DecryptUpdate(dec_ctx, pt, &len, ct, (int)n) && len == (int)n, "open");
  must(EVP_DecryptFinal_ex(dec_ctx, pt + n, &len) > 0, "open verify");
}

/* A loaded X25519 key with its public key and a derivation context. */
typedef struct { EVP_PKEY *key; EVP_PKEY_CTX *ctx; uint8_t pub[32]; } DhKey;

static DhKey dh_load(const uint8_t priv[32]) {
  DhKey k;
  size_t n = 32;
  k.key = EVP_PKEY_new_raw_private_key(EVP_PKEY_X25519, NULL, priv, 32);
  must(k.key && EVP_PKEY_get_raw_public_key(k.key, k.pub, &n) && n == 32, "x25519 key");
  k.ctx = EVP_PKEY_CTX_new_from_pkey(NULL, k.key, NULL);
  must(k.ctx && EVP_PKEY_derive_init(k.ctx) > 0, "x25519 ctx");
  return k;
}

static void dh_free(DhKey *k) {
  EVP_PKEY_CTX_free(k->ctx);
  EVP_PKEY_free(k->key);
}

/* out = X25519(k, pub). OpenSSL refuses an all-zero result. The peer check is off: it does nothing useful for X25519. */
static void dh(const DhKey *k, const uint8_t pub[32], uint8_t out[32]) {
  size_t n = 32;
  EVP_PKEY *peer = EVP_PKEY_new_raw_public_key(EVP_PKEY_X25519, NULL, pub, 32);
  must(peer && EVP_PKEY_derive_set_peer_ex(k->ctx, peer, 0) > 0 && EVP_PKEY_derive(k->ctx, out, &n) > 0 && n == 32, "x25519");
  EVP_PKEY_free(peer);
}

/* One side of a Noise handshake: chaining key, hash, cipher key and message counter. */
typedef struct { uint8_t ck[32], h[32], k[32]; int has_k; uint64_t n; } Noise;

static void noise_nonce(uint64_t n, uint8_t out[12]) {
  memset(out, 0, 4);
  for (int i = 0; i < 8; i++) out[4 + i] = (uint8_t)(n >> (8 * i));
}

static void mix_hash(Noise *s, const uint8_t *d, size_t n) { sha256_2(s->h, 32, d, n, s->h); }

static void hkdf2(const uint8_t ck[32], const uint8_t *ikm, size_t n, uint8_t o1[32], uint8_t o2[32]) {
  uint8_t tk[32], m[33];
  const uint8_t one = 1;
  hmac(ck, 32, ikm, n, tk);
  hmac(tk, 32, &one, 1, o1);
  memcpy(m, o1, 32);
  m[32] = 2;
  hmac(tk, 32, m, 33, o2);
}

static void mix_dh(Noise *s, const DhKey *k, const uint8_t pub[32]) {
  uint8_t ss[32], ck[32];
  dh(k, pub, ss);
  hkdf2(s->ck, ss, 32, ck, s->k);
  memcpy(s->ck, ck, 32);
  s->has_k = 1;
  s->n = 0;
}

static size_t enc_hash(Noise *s, const uint8_t *pt, size_t n, uint8_t *out) {
  if (s->has_k) {
    uint8_t nonce[12];
    noise_nonce(s->n++, nonce);
    seal(s->k, nonce, s->h, 32, pt, n, out);
    n += 16;
  } else if (n) {
    memcpy(out, pt, n);
  }
  mix_hash(s, out, n);
  return n;
}

static void dec_hash(Noise *s, const uint8_t *ct, size_t n, uint8_t *out) {
  if (s->has_k) {
    uint8_t nonce[12];
    noise_nonce(s->n++, nonce);
    open_(s->k, nonce, s->h, 32, ct, n, out);
  } else if (n) {
    memcpy(out, ct, n);
  }
  mix_hash(s, ct, n);
}

/* Both sides of one Noise_XX handshake with empty payloads. ks and kr are the transport keys of sender and receiver. */
static void noise_xx(const DhKey *is, const DhKey *rs, const uint8_t ie_pr[32], const uint8_t re_pr[32],
                     uint8_t ks[32], uint8_t kr[32], uint8_t h[32]) {
  static const uint8_t proto[] = "Noise_XX_25519_ChaChaPoly_SHA256";
  uint8_t a[48], b[48], c[48], d[48], t[32], k2[32];
  Noise I = {.has_k = 0}, R = {.has_k = 0};
  size_t n;
  memcpy(I.h, proto, 32); memcpy(I.ck, proto, 32); memcpy(R.h, proto, 32); memcpy(R.ck, proto, 32);
  mix_hash(&I, (const uint8_t *)"bench", 5); mix_hash(&R, (const uint8_t *)"bench", 5);
  /* -> e */
  DhKey ie = dh_load(ie_pr);
  mix_hash(&I, ie.pub, 32); n = enc_hash(&I, NULL, 0, a);
  mix_hash(&R, ie.pub, 32); dec_hash(&R, a, n, t);
  /* <- e, ee, s, es */
  DhKey re = dh_load(re_pr);
  mix_hash(&R, re.pub, 32); mix_dh(&R, &re, ie.pub);
  enc_hash(&R, rs->pub, 32, a); mix_dh(&R, rs, ie.pub); n = enc_hash(&R, NULL, 0, b);
  mix_hash(&I, re.pub, 32); mix_dh(&I, &ie, re.pub);
  dec_hash(&I, a, 48, t); mix_dh(&I, &ie, t); dec_hash(&I, b, n, t);
  /* -> s, se */
  enc_hash(&I, is->pub, 32, c); mix_dh(&I, is, re.pub); n = enc_hash(&I, NULL, 0, d);
  dec_hash(&R, c, 48, t); mix_dh(&R, &re, t); dec_hash(&R, d, n, t);
  hkdf2(I.ck, NULL, 0, ks, k2);
  hkdf2(R.ck, NULL, 0, kr, k2);
  memcpy(h, R.h, 32);
  must(!memcmp(I.h, R.h, 32) && !memcmp(ks, kr, 32), "noise parity");
  dh_free(&ie);
  dh_free(&re);
}

/* FRAMES transport messages: the key is set once, then every message sets its nonce. */
static void noise_tr(const uint8_t ks[32], const uint8_t kr[32], const uint8_t *pt, uint8_t *ct, uint8_t *back) {
  for (uint64_t i = 0; i < FRAMES; i++) {
    uint8_t nonce[12];
    noise_nonce(i, nonce);
    seal(i ? NULL : ks, nonce, NULL, 0, pt, FRAME, ct);
    open_(i ? NULL : kr, nonce, NULL, 0, ct, FRAME + 16, back);
  }
}

/* Base64 without padding; returns the length. */
static size_t b64np(const uint8_t *p, size_t n, char *out) {
  size_t m = (size_t)EVP_EncodeBlock((unsigned char *)out, p, (int)n);
  while (m && out[m - 1] == '=') m--;
  out[m] = 0;
  return m;
}

/* Decode n characters of unpadded base64 into exactly want bytes. */
static void b64np_dec(const char *s, size_t n, uint8_t *out, size_t want) {
  char pad[80];
  uint8_t tmp[64];
  must(n < 72, "b64 length");
  memcpy(pad, s, n);
  size_t m = n;
  while (m % 4) pad[m++] = '=';
  must(EVP_DecodeBlock(tmp, (unsigned char *)pad, (int)m) >= (int)want, "b64");
  memcpy(out, tmp, want);
}

static void age_nonce(uint64_t ctr, int final, uint8_t out[12]) {
  memset(out, 0, 12);
  for (int i = 0; i < 8; i++) out[10 - i] = (uint8_t)(ctr >> (8 * i));
  out[11] = (uint8_t)final;
}

/* Key that wraps the file key: HKDF over the X25519 result with ephemeral || recipient as salt. */
static void age_wrap_key(const DhKey *k, const uint8_t peer[32], const uint8_t eph[32], const uint8_t rec[32], uint8_t out[32]) {
  uint8_t ss[32], salt[64];
  dh(k, peer, ss);
  memcpy(salt, eph, 32);
  memcpy(salt + 32, rec, 32);
  hkdf32(salt, 64, ss, 32, "age-encryption.org/v1/X25519", out);
}

/* age v1 file for one X25519 recipient; returns its length. */
static size_t age_encrypt(const uint8_t rec[32], const uint8_t *pt, size_t n, const uint8_t fk[16], const uint8_t eph_pr[32],
                          const uint8_t pn[16], uint8_t *out) {
  static const uint8_t zn[12];
  uint8_t wk[32], wrapped[32], mk[32], mac[32], pk[32], nonce[12];
  char e64[64], w64[64], m64[64];
  DhKey eph = dh_load(eph_pr);
  age_wrap_key(&eph, rec, eph.pub, rec, wk);
  seal(wk, zn, NULL, 0, fk, 16, wrapped);
  b64np(eph.pub, 32, e64);
  b64np(wrapped, 32, w64);
  size_t hl = (size_t)sprintf((char *)out, "age-encryption.org/v1\n-> X25519 %s\n%s\n---", e64, w64);
  hkdf32(NULL, 0, fk, 16, "header", mk);
  hmac(mk, 32, out, hl, mac);
  b64np(mac, 32, m64);
  size_t pos = hl + (size_t)sprintf((char *)out + hl, " %s\n", m64);
  memcpy(out + pos, pn, 16);
  pos += 16;
  hkdf32(pn, 16, fk, 16, "payload", pk);
  for (size_t off = 0, i = 0;; i++) {
    size_t take = n - off > AGE_CHUNK ? AGE_CHUNK : n - off;
    int fin = off + take == n;
    age_nonce(i, fin, nonce);
    seal(i ? NULL : pk, nonce, NULL, 0, pt + off, take, out + pos);
    pos += take + 16;
    off += take;
    if (fin) break;
  }
  dh_free(&eph);
  return pos;
}

/* Next line of the header after p, whose first bytes must be prefix; returns its rest and length. */
static const char *header_line(const char **p, const char *end, const char *prefix, size_t *n) {
  const char *s = *p, *nl = memchr(s, '\n', (size_t)(end - s));
  size_t k = strlen(prefix);
  must(nl && (size_t)(nl - s) >= k && !memcmp(s, prefix, k), "age header");
  *p = nl + 1;
  *n = (size_t)(nl - s) - k;
  return s + k;
}

static size_t age_decrypt(const DhKey *id, const uint8_t *ct, size_t n, uint8_t *out) {
  static const uint8_t zn[12];
  const char *p = (const char *)ct, *end = p + (n < 256 ? n : 256), *s;
  uint8_t eph[32], wrapped[32], mac[32], want[32], wk[32], fk[16], mk[32], pk[32], nonce[12];
  size_t l, outn = 0;
  header_line(&p, end, "age-encryption.org/v1", &l);
  s = header_line(&p, end, "-> X25519 ", &l); b64np_dec(s, l, eph, 32);
  s = header_line(&p, end, "", &l); b64np_dec(s, l, wrapped, 32);
  size_t hl = (size_t)(p - (const char *)ct) + 3;
  s = header_line(&p, end, "--- ", &l); b64np_dec(s, l, mac, 32);
  age_wrap_key(id, eph, eph, id->pub, wk);
  open_(wk, zn, NULL, 0, wrapped, 32, fk);
  hkdf32(NULL, 0, fk, 16, "header", mk);
  hmac(mk, 32, ct, hl, want);
  must(CRYPTO_memcmp(mac, want, 32) == 0, "age mac");
  size_t pos = (size_t)(p - (const char *)ct);
  must(n >= pos + 32, "age length");
  hkdf32(ct + pos, 16, fk, 16, "payload", pk);
  pos += 16;
  for (uint64_t i = 0; pos < n; i++) {
    size_t take = n - pos > AGE_CHUNK + 16 ? AGE_CHUNK + 16 : n - pos;
    age_nonce(i, pos + take == n, nonce);
    open_(i ? NULL : pk, nonce, NULL, 0, ct + pos, take, out + outn);
    outn += take - 16;
    pos += take;
  }
  return outn;
}

/* Allow Argon2id to use n threads. Called before the clock. */
static void allow_threads(uint32_t n) { must(OSSL_set_max_threads(NULL, n), "argon2 threads"); }

/* Argon2id with one pass over 64 MiB; p lanes on p threads. */
static void argon2id(uint32_t lanes, uint8_t out[32]) {
  uint32_t iter = 1, mem = 65536, threads = lanes;
  OSSL_PARAM p[7] = {
    OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_PASSWORD, (void *)"correct horse battery staple", 28),
    OSSL_PARAM_construct_octet_string(OSSL_KDF_PARAM_SALT, (void *)"0123456789abcdef", 16),
    OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_ITER, &iter),
    OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_ARGON2_LANES, &lanes),
    OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_THREADS, &threads),
    OSSL_PARAM_construct_uint32(OSSL_KDF_PARAM_ARGON2_MEMCOST, &mem),
    OSSL_PARAM_construct_end()
  };
  must(argon2_ctx && EVP_KDF_derive(argon2_ctx, out, 32, p) > 0, "argon2id");
}

static void key32(uint8_t out[32], int seed) { for (int i = 0; i < 32; i++) out[i] = (uint8_t)(i * 37 + seed); }

static uint8_t *alloc(size_t n) {
  uint8_t *p = calloc(1, n);
  must(p != NULL, "alloc");
  return p;
}

static void put(const char *name, const uint8_t *p) {
  printf("%s=", name);
  for (int i = 0; i < 32; i++) printf("%02x", p[i]);
  printf("\n");
}

int main(int argc, char **argv) {
  const char *act = argc > 1 ? argv[1] : "verify";
  int all = !strcmp(act, "verify");
  if (!strcmp(act, "version")) {
    printf("%s\n", OpenSSL_version(OPENSSL_VERSION_STRING));
    return 0;
  }
  setup();
  if (!strcmp(act, "features")) {
    printf("%s\n", argon2_ctx ? "argon2id" : "none");
    cleanup();
    return 0;
  }
  uint8_t out[32], out2[32], ks[32], kr[32], h[32], k[7][32];
  double t0, dt = -1.0;
  for (int i = 0; i < 7; i++) key32(k[i], (int[]){1, 2, 3, 4, 10, 11, 12}[i]);
  uint8_t pn[32];
  key32(pn, 13);
  if (all || !strcmp(act, "argon2_p1") || !strcmp(act, "argon2_p4")) {
    allow_threads(4);
    t0 = now_ms();
    argon2id(!strcmp(act, "argon2_p4") ? 4 : 1, out);
    dt = now_ms() - t0;
    if (all) {
      argon2id(4, out2);
      put("argon2_p1", out);
      put("argon2_p4", out2);
    }
  }
  DhKey is = dh_load(k[0]), rs = dh_load(k[1]), id = dh_load(k[4]);
  if (all || !strcmp(act, "noise_hs") || !strcmp(act, "noise_tr")) {
    int n = all ? 10 : !strcmp(act, "noise_hs") ? 1000 : 1;
    t0 = now_ms();
    for (int i = 0; i < n; i++) noise_xx(&is, &rs, k[2], k[3], ks, kr, h);
    dt = now_ms() - t0;
    if (all) put("noise_hs", h);
  }
  uint8_t *file = NULL, *ct = NULL, *pt = NULL;
  if (all || !strcmp(act, "noise_tr") || !strncmp(act, "age_", 4)) {
    file = alloc(FILE_LEN);
    ct = alloc(FILE_LEN + 65536);
    pt = alloc(FILE_LEN);
    for (size_t i = 0; i < FILE_LEN; i++) file[i] = (uint8_t)(i * 131 + 17);
  }
  if (all || !strcmp(act, "noise_tr")) {
    t0 = now_ms();
    noise_tr(ks, kr, file, ct, pt);
    dt = now_ms() - t0;
    if (all) {
      sha256_2(ct, FRAME + 16, pt, FRAME, out);
      put("noise_tr", out);
    }
  }
  if (all || !strcmp(act, "age_enc") || !strcmp(act, "age_dec")) {
    t0 = now_ms();
    size_t n = age_encrypt(id.pub, file, FILE_LEN, k[6], k[5], pn, ct);
    dt = now_ms() - t0;
    if (all) {
      sha256_2(ct, n, NULL, 0, out);
      put("age_enc", out);
    }
    if (strcmp(act, "age_enc")) {
      t0 = now_ms();
      size_t m = age_decrypt(&id, ct, n, pt);
      dt = now_ms() - t0;
      must(m == FILE_LEN, "age length");
      if (all) {
        sha256_2(pt, m, NULL, 0, out);
        put("age_dec", out);
      }
    }
  }
  if (!all) {
    must(dt >= 0, "known action");
    printf("%.3f\n", dt);
  }
  free(file);
  free(ct);
  free(pt);
  dh_free(&is);
  dh_free(&rs);
  dh_free(&id);
  cleanup();
  return 0;
}
