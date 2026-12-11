/* bench/alien_os/aliennet_wl_crypto_c_ref.c -- Matched OpenSSL 3 C11 -O3 baseline for C-WL1..C-WL6. */
#include <openssl/core_names.h>
#include <openssl/evp.h>
#include <openssl/hmac.h>
#include <openssl/param_build.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

static uint64_t now_ns(void) {
  struct timespec ts;
  clock_gettime(CLOCK_MONOTONIC, &ts);
  return (uint64_t)ts.tv_sec * 1000000000ULL + (uint64_t)ts.tv_nsec;
}

static void mk_pat(uint8_t *out, size_t n, int seed) {
  for (size_t i = 0; i < n; i++) out[i] = (uint8_t)((i * 37 + (size_t)seed) & 0xff);
}

static int hex_nib(char c) {
  if (c >= '0' && c <= '9') return c - '0';
  if (c >= 'a' && c <= 'f') return 10 + (c - 'a');
  if (c >= 'A' && c <= 'F') return 10 + (c - 'A');
  return 0;
}

static void unhex(const char *h, uint8_t *out, size_t n) {
  for (size_t i = 0; i < n; i++) out[i] = (uint8_t)((hex_nib(h[2*i]) << 4) | hex_nib(h[2*i+1]));
}

static int64_t bytes_chk(const uint8_t *b, size_t n) {
  int64_t acc = 0;
  for (size_t i = 0; i < n; i++) acc += (int64_t)(i + 1) * (int64_t)b[i];
  return acc;
}

static int cmp_dbl(const void *a, const void *b) {
  double x = *(const double *)a, y = *(const double *)b;
  return (x > y) - (x < y);
}

static double median(double *xs, int n) {
  qsort(xs, (size_t)n, sizeof(double), cmp_dbl);
  return xs[n / 2];
}

static int64_t do_cmac(const uint8_t *k16, const uint8_t *m64) {
  EVP_MAC *mac = EVP_MAC_fetch(NULL, "CMAC", NULL);
  EVP_MAC_CTX *ctx = EVP_MAC_CTX_new(mac);
  OSSL_PARAM params[] = {
    OSSL_PARAM_construct_utf8_string(OSSL_MAC_PARAM_CIPHER, "AES-128-CBC", 0),
    OSSL_PARAM_construct_end()
  };
  uint8_t out[16];
  size_t outl = 0;
  EVP_MAC_init(ctx, k16, 16, params);
  EVP_MAC_update(ctx, m64, 64);
  EVP_MAC_final(ctx, out, &outl, sizeof(out));
  EVP_MAC_CTX_free(ctx);
  EVP_MAC_free(mac);
  return bytes_chk(out, 16);
}

static int64_t do_ccm(const uint8_t *k16, const uint8_t *nc13, const uint8_t *aad16, const uint8_t *pt128) {
  uint8_t ct[136], dec[128];
  int len = 0, flen = 0;
  EVP_CIPHER_CTX *ec = EVP_CIPHER_CTX_new();
  EVP_EncryptInit_ex(ec, EVP_aes_128_ccm(), NULL, NULL, NULL);
  EVP_CIPHER_CTX_ctrl(ec, EVP_CTRL_CCM_SET_IVLEN, 13, NULL);
  EVP_CIPHER_CTX_ctrl(ec, EVP_CTRL_CCM_SET_TAG, 8, NULL);
  EVP_EncryptInit_ex(ec, NULL, NULL, k16, nc13);
  EVP_EncryptUpdate(ec, NULL, &len, NULL, 128);
  EVP_EncryptUpdate(ec, NULL, &len, aad16, 16);
  EVP_EncryptUpdate(ec, ct, &len, pt128, 128);
  EVP_EncryptFinal_ex(ec, ct + len, &flen);
  EVP_CIPHER_CTX_ctrl(ec, EVP_CTRL_CCM_GET_TAG, 8, ct + 128);
  EVP_CIPHER_CTX_free(ec);

  EVP_CIPHER_CTX *dc = EVP_CIPHER_CTX_new();
  EVP_DecryptInit_ex(dc, EVP_aes_128_ccm(), NULL, NULL, NULL);
  EVP_CIPHER_CTX_ctrl(dc, EVP_CTRL_CCM_SET_IVLEN, 13, NULL);
  EVP_CIPHER_CTX_ctrl(dc, EVP_CTRL_CCM_SET_TAG, 8, ct + 128);
  EVP_DecryptInit_ex(dc, NULL, NULL, k16, nc13);
  EVP_DecryptUpdate(dc, NULL, &len, NULL, 128);
  EVP_DecryptUpdate(dc, NULL, &len, aad16, 16);
  if (EVP_DecryptUpdate(dc, dec, &len, ct, 128) <= 0) abort();
  EVP_CIPHER_CTX_free(dc);
  return bytes_chk(ct, 136) + bytes_chk(dec, 128);
}

static int64_t do_kw(const uint8_t *k32, const uint8_t *pl32) {
  uint8_t w[40], u[32];
  int l1 = 0, l2 = 0;
  EVP_CIPHER_CTX *ec = EVP_CIPHER_CTX_new();
  EVP_CIPHER_CTX_set_flags(ec, EVP_CIPHER_CTX_FLAG_WRAP_ALLOW);
  EVP_EncryptInit_ex(ec, EVP_aes_256_wrap(), NULL, k32, NULL);
  EVP_EncryptUpdate(ec, w, &l1, pl32, 32);
  EVP_EncryptFinal_ex(ec, w + l1, &l2);
  EVP_CIPHER_CTX_free(ec);

  EVP_CIPHER_CTX *dc = EVP_CIPHER_CTX_new();
  EVP_CIPHER_CTX_set_flags(dc, EVP_CIPHER_CTX_FLAG_WRAP_ALLOW);
  EVP_DecryptInit_ex(dc, EVP_aes_256_wrap(), NULL, k32, NULL);
  EVP_DecryptUpdate(dc, u, &l1, w, 40);
  if (EVP_DecryptFinal_ex(dc, u + l1, &l2) <= 0) abort();
  EVP_CIPHER_CTX_free(dc);
  return bytes_chk(w, 40) + bytes_chk(u, 32);
}

static int64_t do_hmac384(const uint8_t *k64, const uint8_t *m64) {
  uint8_t out[48];
  unsigned int outl = 0;
  HMAC(EVP_sha384(), k64, 64, m64, 64, out, &outl);
  return bytes_chk(out, 48);
}

static EVP_PKEY *mk_ec_key(const char *grp, const uint8_t *priv, size_t priv_len,
                           const uint8_t *pub, size_t pub_len) {
  OSSL_PARAM_BLD *bld = OSSL_PARAM_BLD_new();
  OSSL_PARAM_BLD_push_utf8_string(bld, OSSL_PKEY_PARAM_GROUP_NAME, grp, 0);
  BIGNUM *bn = NULL;
  if (priv) {
    bn = BN_bin2bn(priv, (int)priv_len, NULL);
    OSSL_PARAM_BLD_push_BN(bld, OSSL_PKEY_PARAM_PRIV_KEY, bn);
  }
  if (pub) OSSL_PARAM_BLD_push_octet_string(bld, OSSL_PKEY_PARAM_PUB_KEY, pub, pub_len);
  OSSL_PARAM *params = OSSL_PARAM_BLD_to_param(bld);
  EVP_PKEY_CTX *kctx = EVP_PKEY_CTX_new_from_name(NULL, "EC", NULL);
  EVP_PKEY *pk = NULL;
  EVP_PKEY_fromdata_init(kctx);
  EVP_PKEY_fromdata(kctx, &pk, priv ? EVP_PKEY_KEYPAIR : EVP_PKEY_PUBLIC_KEY, params);
  EVP_PKEY_CTX_free(kctx);
  OSSL_PARAM_free(params);
  OSSL_PARAM_BLD_free(bld);
  if (bn) BN_free(bn);
  return pk;
}

static int64_t do_ecdh(const char *grp, const uint8_t *sk, size_t skl, const uint8_t *pk, size_t pkl) {
  EVP_PKEY *priv = mk_ec_key(grp, sk, skl, NULL, 0);
  EVP_PKEY *peer = mk_ec_key(grp, NULL, 0, pk, pkl);
  EVP_PKEY_CTX *dctx = EVP_PKEY_CTX_new(priv, NULL);
  uint8_t ss[64];
  size_t ssl = sizeof(ss);
  EVP_PKEY_derive_init(dctx);
  EVP_PKEY_derive_set_peer(dctx, peer);
  if (EVP_PKEY_derive(dctx, ss, &ssl) <= 0) abort();
  EVP_PKEY_CTX_free(dctx);
  EVP_PKEY_free(peer);
  EVP_PKEY_free(priv);
  return bytes_chk(ss, ssl);
}

int main(void) {
  uint8_t k16[16], k32[32], k64[64], m64[64], nc13[13], aad16[16], pt128[128], pl32[32];
  uint8_t p256_sk[32], p256_pk[65], p384_sk[48], p384_pk[97];
  mk_pat(k16, 16, 17); mk_pat(k32, 32, 29); mk_pat(k64, 64, 41); mk_pat(m64, 64, 53);
  mk_pat(nc13, 13, 67); mk_pat(aad16, 16, 79); mk_pat(pt128, 128, 89); mk_pat(pl32, 32, 101);
  unhex("c88f01f510d9ac3f70a292daa2316de544e9aab8afe84049c62a9c57862d1433", p256_sk, 32);
  unhex("04d12dfb5289c8d4f81208b70270398c342296970a0bccb74c736fc7554494bf6356fbf3ca366cc23e8157854c13c58d6aac23f046ada30f8353e74f33039872ab", p256_pk, 65);
  unhex("099f3c7034d4a2c699884d73a375a67f7624ef7c6b3c0f160647b67414dce655e35b538041e649ee3faef896783ab194", p384_sk, 48);
  unhex("04e558dbef53eecde3d3fccfc1aea08a89a987475d12fd950d83cfa41732bc509d0d1ac43a0336def96fda41d0774a3571dcfbec7aacf3196472169e838430367f66eebe3c6e70c416dd5f0c68759dd1fff83fa40142209dff5eaad96db9e6386c", p384_pk, 97);

  int64_t chk_cmac = do_cmac(k16, m64);
  int64_t chk_ccm = do_ccm(k16, nc13, aad16, pt128);
  int64_t chk_kw = do_kw(k32, pl32);
  int64_t chk_hmac = do_hmac384(k64, m64);
  int64_t chk_p256 = do_ecdh("prime256v1", p256_sk, 32, p256_pk, 65);
  int64_t chk_p384 = do_ecdh("secp384r1", p384_sk, 48, p384_pk, 97);

  double s[11];
  volatile int64_t sink = 0;
  #define RUN_B(name, iters, expr) do { \
    for (int b = 0; b < 11; b++) { \
      uint64_t t0 = now_ns(); int64_t acc = 0; \
      for (int i = 0; i < (iters); i++) acc += (expr); \
      uint64_t dt = now_ns() - t0; sink += acc; \
      s[b] = (double)dt / (1000.0 * (double)(iters)); \
    } \
    name = median(s, 11); \
  } while (0)

  double us_cmac, us_ccm, us_kw, us_hmac, us_p256, us_p384;
  RUN_B(us_cmac, 500, do_cmac(k16, m64));
  RUN_B(us_ccm, 500, do_ccm(k16, nc13, aad16, pt128));
  RUN_B(us_kw, 500, do_kw(k32, pl32));
  RUN_B(us_hmac, 1000, do_hmac384(k64, m64));
  RUN_B(us_p256, 50, do_ecdh("prime256v1", p256_sk, 32, p256_pk, 65));
  RUN_B(us_p384, 30, do_ecdh("secp384r1", p384_sk, 48, p384_pk, 97));
  (void)sink;

  printf("{\"aes128_cmac_64b_us\":%.2f,\"aes128_cmac_chk\":%lld,"
         "\"aes128_ccm_star_128b_us\":%.2f,\"aes128_ccm_star_chk\":%lld,"
         "\"aes256_kw_32b_us\":%.2f,\"aes256_kw_chk\":%lld,"
         "\"hmac_sha384_64b_us\":%.2f,\"hmac_sha384_chk\":%lld,"
         "\"p256_ecdh_us\":%.2f,\"p256_ecdh_chk\":%lld,"
         "\"p384_ecdh_us\":%.2f,\"p384_ecdh_chk\":%lld}\n",
         us_cmac, (long long)chk_cmac, us_ccm, (long long)chk_ccm,
         us_kw, (long long)chk_kw, us_hmac, (long long)chk_hmac,
         us_p256, (long long)chk_p256, us_p384, (long long)chk_p384);
  return 0;
}
