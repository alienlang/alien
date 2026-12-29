/* Source-build C boundary. The XCFramework also stages the compiler-emitted leaf declarations. */
#ifndef AM_IOS_LEAF_S_H
#define AM_IOS_LEAF_S_H
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>
#if defined(__BYTE_ORDER__) && defined(__ORDER_LITTLE_ENDIAN__) && __BYTE_ORDER__ != __ORDER_LITTLE_ENDIAN__
#error "am_ios_leaf_s requires a little-endian target"
#endif
/* am_ios_s_index_* open-addressed entry: key 0 is empty, value 0 is missing. */
typedef struct {
  uint32_t key, value;
} AmIosIndexEntry;
#ifdef __cplusplus
extern "C" {
#endif
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility push(hidden)
#endif
/* The reconciler's calls into lib/touch/am_ios_leaf_s.aln. */
int64_t am_ios_s_validate_misc(const uint8_t *buf, int64_t n, int64_t a, int64_t b, int64_t c, int64_t mode);
int64_t am_ios_s_valid_uri(const uint8_t *buf, int64_t n, int64_t mode);
int64_t am_ios_s_dl_op(uint8_t *fifo, int64_t fifo_len, const uint8_t *route, int64_t rl, int64_t *meta, int64_t mode);
/* Continue one patch, turn or event of the host words `w` in frame `f` until it needs C:
 * a request for host_call, or 32 when done. */
int64_t am_ios_s_run(uint32_t *w, int64_t *f);
int64_t am_ios_s_scroll_state(const uint32_t *w, int64_t id, int64_t *out);
/* Native-service parser, from ext/touch/core/am_native_service.als. */
int64_t am_nsv_parse(const uint8_t *id_base, int64_t id_len, const uint8_t *s_base, int64_t s_len,
                     uint8_t *title_base, int64_t title_len, uint8_t *text_base, int64_t text_len,
                     uint8_t *url_base, int64_t url_len, uint8_t *scratch_base, int64_t scratch_len, int64_t *result);
#if defined(__GNUC__) || defined(__clang__)
#pragma GCC visibility pop
#endif
#ifdef __cplusplus
}
#endif
/* Host-owned storage; its layout is not part of the leaf ABI. */
typedef struct {
  bool has_title, has_text, has_url;
  uint8_t title[124]; size_t title_len;
  uint8_t text[7808]; size_t text_len;
  uint8_t url[2056]; size_t url_len;
} AmNativeServiceArgs;
/* Keep the fallback local so this header can precede the protocol enum. */
#pragma push_macro("AM_ERR_DISPATCH_FAILED")
#ifndef AM_ERR_DISPATCH_FAILED
#define AM_ERR_DISPATCH_FAILED (-26)
#endif
static inline int am_validate_native_service_json(const char *id, const uint8_t *s, size_t n, AmNativeServiceArgs *out) {
  if (!id || !s || !out) return AM_ERR_DISPATCH_FAILED;
  int64_t r[4]; uint8_t key[32];
  __builtin_memset(out, 0, sizeof(*out));
  int64_t rc = am_nsv_parse((const uint8_t *)id, __builtin_strlen(id), s, n, out->title, sizeof(out->title),
                            out->text, sizeof(out->text), out->url, sizeof(out->url), key, sizeof(key), r);
  out->title_len = r[0]; out->text_len = r[1]; out->url_len = r[2];
  out->has_title = r[3] & 1; out->has_text = r[3] & 2; out->has_url = r[3] & 4;
  return (int)rc;
}
#pragma pop_macro("AM_ERR_DISPATCH_FAILED")

#endif /* AM_IOS_LEAF_S_H */
