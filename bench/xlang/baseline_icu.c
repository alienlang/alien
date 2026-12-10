/* C comparator for the Unicode workloads through ICU's C API (normalization works on UTF-16, so the UTF-8
 * conversions are part of each call; case mapping and the character break iterator read UTF-8 directly). */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unicode/ubrk.h>
#include <unicode/ucasemap.h>
#include <unicode/unorm2.h>
#include <unicode/ustring.h>
#include <unicode/utext.h>

static void check(UErrorCode e, const char *what) {
  if (U_FAILURE(e)) {
    fprintf(stderr, "%s: %s\n", what, u_errorName(e));
    exit(1);
  }
}

static char *read_all(const char *path, size_t *n) {
  FILE *f = fopen(path, "rb");
  if (!f || fseek(f, 0, SEEK_END) != 0) exit(1);
  long len = ftell(f);
  char *buf = malloc((size_t)len + 1);
  if (len < 0 || !buf || fseek(f, 0, SEEK_SET) != 0 || fread(buf, 1, (size_t)len, f) != (size_t)len) exit(1);
  fclose(f);
  *n = (size_t)len;
  return buf;
}

/* Quick check first, as ICU recommends, then a full normalization of text that is not already normalized. */
static char *normalize(const UNormalizer2 *nz, const char *in, int32_t n, int32_t *out_len) {
  UErrorCode e = U_ZERO_ERROR;
  int32_t cap = n + 16, n16 = 0;
  UChar *u16 = malloc(sizeof(UChar) * (size_t)cap);
  u_strFromUTF8(u16, cap, &n16, in, n, &e);
  check(e, "u_strFromUTF8");
  char *out = malloc((size_t)n * 3 + 16);
  if (unorm2_isNormalized(nz, u16, n16, &e)) {
    memcpy(out, in, (size_t)n);
    *out_len = n;
  } else {
    int32_t cap2 = n16 * 4 + 16;
    UChar *o16 = malloc(sizeof(UChar) * (size_t)cap2);
    int32_t m = unorm2_normalize(nz, u16, n16, o16, cap2, &e);
    check(e, "unorm2_normalize");
    u_strToUTF8(out, n * 3 + 16, out_len, o16, m, &e);
    free(o16);
  }
  check(e, "normalize");
  free(u16);
  return out;
}

/* Count clusters; the untimed verification also writes every cluster's byte length. */
static char *graphemes(const char *in, int32_t n, int verify, int32_t *out_len) {
  UErrorCode e = U_ZERO_ERROR;
  UText *ut = utext_openUTF8(NULL, in, n, &e);
  UBreakIterator *bi = ubrk_open(UBRK_CHARACTER, "", NULL, 0, &e);
  ubrk_setUText(bi, ut, &e);
  check(e, "ubrk_open");
  char *lens = malloc((size_t)n + 1);
  int32_t count = 0, prev = ubrk_first(bi), b;
  while ((b = ubrk_next(bi)) != UBRK_DONE) {
    if (verify) lens[count] = (char)(b - prev);
    prev = b;
    count++;
  }
  ubrk_close(bi);
  utext_close(ut);
  char *out = malloc((size_t)n + 32);
  int head = snprintf(out, 32, "%d\n", count);
  if (verify) memcpy(out + head, lens, (size_t)count);
  *out_len = head + (verify ? count : 0);
  free(lens);
  return out;
}

int main(int argc, char **argv) {
  if (argc == 2 && !strcmp(argv[1], "--version")) {
    printf("ICU %s\n", U_ICU_VERSION);
    return 0;
  }
  if (argc < 3) return 2;
  const char *work = argv[1];
  size_t size;
  char *in = read_all(argv[2], &size);
  int32_t n = (int32_t)size, out_len = 0;
  UErrorCode e = U_ZERO_ERROR;
  char *out;
  if (!strcmp(work, "nfc") || !strcmp(work, "nfc-from-nfd")) {
    out = normalize(unorm2_getNFCInstance(&e), in, n, &out_len);
  } else if (!strcmp(work, "nfd")) {
    out = normalize(unorm2_getNFDInstance(&e), in, n, &out_len);
  } else if (!strcmp(work, "casefold") || !strcmp(work, "upper")) {
    UCaseMap *cm = ucasemap_open("", U_FOLD_CASE_DEFAULT, &e);
    check(e, "ucasemap_open");
    out = malloc((size_t)n * 3 + 16);
    out_len = strcmp(work, "upper") ? ucasemap_utf8FoldCase(cm, out, n * 3 + 16, in, n, &e)
                                    : ucasemap_utf8ToUpper(cm, out, n * 3 + 16, in, n, &e);
    ucasemap_close(cm);
  } else if (!strcmp(work, "graphemes")) {
    out = graphemes(in, n, argc > 3, &out_len);
  } else {
    fprintf(stderr, "unknown benchmark: %s\n", work);
    return 2;
  }
  check(e, work);
  if (argc > 3) {
    FILE *f = fopen(argv[3], "wb");
    if (!f || fwrite(out, 1, (size_t)out_len, f) != (size_t)out_len || fclose(f) != 0) return 1;
  } else {
    printf("%d:", out_len);
    for (int i = 0; i < 64; i++) printf("%02x", (unsigned char)out[(long)i * (out_len - 1) / 63]);
    printf(" 0\n");
  }
  free(in);
  free(out);
  return 0;
}
