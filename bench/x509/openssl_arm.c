#define _POSIX_C_SOURCE 200809L
#include <openssl/bio.h>
#include <openssl/evp.h>
#include <openssl/pem.h>
#include <openssl/x509.h>
#include <openssl/x509v3.h>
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

static char *read_all(const char *path, size_t *out_len) {
  FILE *f = fopen(path, "rb");
  if (!f) return NULL;
  fseek(f, 0, SEEK_END);
  long sz = ftell(f);
  if (sz < 0) { fclose(f); return NULL; }
  fseek(f, 0, SEEK_SET);
  char *buf = (char *)malloc((size_t)sz + 1);
  if (!buf) { fclose(f); return NULL; }
  size_t rd = fread(buf, 1, (size_t)sz, f);
  buf[rd] = '\0';
  fclose(f);
  *out_len = rd;
  return buf;
}

static int64_t asn1_time_to_unix(const ASN1_TIME *t) {
  struct tm tm_val;
  memset(&tm_val, 0, sizeof(tm_val));
  if (ASN1_TIME_to_tm(t, &tm_val) != 1) return -1;
  int64_t y = tm_val.tm_year + 1900;
  int64_t m = tm_val.tm_mon + 1;
  int64_t d = tm_val.tm_mday;
  y -= (m <= 2);
  int64_t era = (y >= 0 ? y : y - 399) / 400;
  int64_t yoe = y - era * 400;
  int64_t doy = (153 * (m + (m > 2 ? -3 : 9)) + 2) / 5 + d - 1;
  int64_t doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
  int64_t days = era * 146097 + doe - 719468;
  return days * 86400 + tm_val.tm_hour * 3600 + tm_val.tm_min * 60 + tm_val.tm_sec;
}

static void free_certs(X509 **certs, int n) {
  for (int i = 0; i < n; i++) X509_free(certs[i]);
}

static X509 *load_cert(const char *path) {
  FILE *f = fopen(path, "rb");
  if (!f) { fprintf(stderr, "open fail %s\n", path); exit(1); }
  X509 *c = PEM_read_X509(f, NULL, NULL, NULL);
  fclose(f);
  if (!c) { fprintf(stderr, "parse fail %s\n", path); exit(1); }
  return c;
}

static int parse_bundle_once(const char *buf, size_t len, FILE *verify_out) {
  BIO *bio = BIO_new_mem_buf(buf, (int)len);
  if (!bio) { fprintf(stderr, "BIO_new_mem_buf failed\n"); exit(1); }
  int count = 0;
  X509 *c;
  while ((c = PEM_read_bio_X509(bio, NULL, NULL, NULL)) != NULL) {
    if (verify_out) {
      unsigned char md[32];
      unsigned int mdlen = 0;
      X509_digest(c, EVP_sha256(), md, &mdlen);
      for (unsigned int i = 0; i < mdlen; i++) fprintf(verify_out, "%02x", md[i]);
      int64_t nb = asn1_time_to_unix(X509_get0_notBefore(c));
      int64_t na = asn1_time_to_unix(X509_get0_notAfter(c));
      int ca = (X509_check_ca(c) > 0) ? 1 : 0;
      fprintf(verify_out, " %lld %lld %d\n", (long long)nb, (long long)na, ca);
    }
    X509_free(c);
    count++;
  }
  BIO_free(bio);
  return count;
}

static int bench_chain(X509 *leaf, X509 *inter, X509 *root, time_t now_ts, int reps) {
  X509_STORE *store = X509_STORE_new();
  STACK_OF(X509) *untrusted = sk_X509_new_null();
  if (!store || !untrusted || X509_STORE_add_cert(store, root) != 1 || sk_X509_push(untrusted, inter) <= 0) {
    fprintf(stderr, "openssl store setup failed\n");
    exit(1);
  }
  int ok = 0;
  for (int i = 0; i < reps; i++) {
    X509_STORE_CTX *ctx = X509_STORE_CTX_new();
    if (!ctx || X509_STORE_CTX_init(ctx, store, leaf, untrusted) != 1) {
      fprintf(stderr, "openssl ctx init failed\n");
      exit(1);
    }
    X509_VERIFY_PARAM *param = X509_STORE_CTX_get0_param(ctx);
    X509_VERIFY_PARAM_set_time(param, now_ts);
    X509_VERIFY_PARAM_set1_host(param, "api.example.com", 0);
    X509_VERIFY_PARAM_set_purpose(param, X509_PURPOSE_SSL_SERVER);
    if (X509_verify_cert(ctx) != 1) {
      fprintf(stderr, "openssl verify failed\n");
      exit(1);
    }
    X509_STORE_CTX_free(ctx);
    ok++;
  }
  sk_X509_free(untrusted);
  X509_STORE_free(store);
  return ok;
}

int main(int argc, char **argv) {
  if (argc < 3) return 2;
  const char *dir = argv[1];
  const char *action = argv[2];
  char p[1024];

  snprintf(p, sizeof(p), "%s/ca-bundle.crt", dir);
  size_t blen = 0;
  char *bundle = read_all(p, &blen);
  snprintf(p, sizeof(p), "%s/now.txt", dir);
  size_t nlen = 0;
  char *now_s = read_all(p, &nlen);
  if (!bundle || !now_s) { fprintf(stderr, "cannot read bench inputs in %s\n", dir); free(bundle); free(now_s); return 1; }
  time_t now_ts = (time_t)atoll(now_s);
  free(now_s);

  snprintf(p, sizeof(p), "%s/ed_root.pem", dir); X509 *edR = load_cert(p);
  snprintf(p, sizeof(p), "%s/ed_inter.pem", dir); X509 *edI = load_cert(p);
  snprintf(p, sizeof(p), "%s/ed_leaf.pem", dir); X509 *edL = load_cert(p);
  snprintf(p, sizeof(p), "%s/ec_root.pem", dir); X509 *ecR = load_cert(p);
  snprintf(p, sizeof(p), "%s/ec_inter.pem", dir); X509 *ecI = load_cert(p);
  snprintf(p, sizeof(p), "%s/ec_leaf.pem", dir); X509 *ecL = load_cert(p);
  snprintf(p, sizeof(p), "%s/rsa_root.pem", dir); X509 *rsR = load_cert(p);
  snprintf(p, sizeof(p), "%s/rsa_inter.pem", dir); X509 *rsI = load_cert(p);
  snprintf(p, sizeof(p), "%s/rsa_leaf.pem", dir); X509 *rsL = load_cert(p);
  X509 *all_certs[9] = {edR, edI, edL, ecR, ecI, ecL, rsR, rsI, rsL};

  if (strcmp(action, "verify") == 0) {
    snprintf(p, sizeof(p), "%s/openssl.verify", dir);
    FILE *vf = fopen(p, "wb");
    if (!vf) { fprintf(stderr, "cannot write %s\n", p); free_certs(all_certs, 9); free(bundle); return 1; }
    parse_bundle_once(bundle, blen, vf);
    int cEd = bench_chain(edL, edI, edR, now_ts, 10);
    int cEc = bench_chain(ecL, ecI, ecR, now_ts, 10);
    int cRs = bench_chain(rsL, rsI, rsR, now_ts, 10);
    fprintf(vf, "ed=%d ec=%d rsa=%d\n", cEd, cEc, cRs);
    fclose(vf);
    free_certs(all_certs, 9);
    free(bundle);
    return 0;
  }

  uint64_t t0 = now_ns();
  for (int i = 0; i < 20; i++) parse_bundle_once(bundle, blen, NULL);
  uint64_t t1 = now_ns();
  int cEd = bench_chain(edL, edI, edR, now_ts, 1000);
  uint64_t t2 = now_ns();
  int cEc = bench_chain(ecL, ecI, ecR, now_ts, 1000);
  uint64_t t3 = now_ns();
  int cRs = bench_chain(rsL, rsI, rsR, now_ts, 1000);
  uint64_t t4 = now_ns();
  free_certs(all_certs, 9);
  free(bundle);
  if (cEd != 1000 || cEc != 1000 || cRs != 1000) return 1;

  printf("%.6f %.6f %.6f %.6f\n",
         (double)(t1 - t0) / 20e6,
         (double)(t2 - t1) / 1e6,
         (double)(t3 - t2) / 1e6,
         (double)(t4 - t3) / 1e6);
  return 0;
}
