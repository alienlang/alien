#include <pthread.h>
#include <stdlib.h>
#include <sys/mman.h>
#include "amm_core.h"
#define O(T, F) offsetof(Amm##T, F)
static const size_t abi[] = { sizeof(AmmError), sizeof(AmmPixelFormat), sizeof(AmmContainerFormat),
    O(Limits, struct_size), O(Limits, max_width), O(Limits, max_height), O(Limits, max_pixels), O(Limits, max_bytes),
    O(Limits, max_frames), O(Limits, max_input_bytes), O(Limits, max_output_bytes), O(Limits, auto_orient), sizeof(AmmLimits),
    O(Image, struct_size), O(Image, data), O(Image, len), O(Image, width), O(Image, height), O(Image, channels),
    O(Image, pixel_format), O(Image, orientation), O(Image, orientation_applied), sizeof(AmmImage), sizeof(AmmProbe),
    O(Probe, format), O(Probe, width), O(Probe, height), O(Probe, channels), O(Probe, bit_depth), O(Probe, interlaced),
    O(Probe, progressive), O(Probe, orientation), sizeof(AmmMeta), O(Meta, icc_data), O(Meta, icc_len),
    O(Meta, exif_data), O(Meta, exif_len), O(Meta, xmp_data), O(Meta, xmp_len), MAP_PRIVATE | MAP_ANON, PROT_READ | PROT_WRITE };
int64_t sdkb_abi(int32_t i) { return i >= 0 && (size_t)i < sizeof(abi) / sizeof(*abi) ? (int64_t)abi[i] : -1; }
void sdkb_limits_default(AmmLimits *out) { *out = amm_limits_default(); }
AmmError sdkb_encode(const uint8_t *p, size_t n, uint32_t w, uint32_t h, AmmPixelFormat pf, AmmContainerFormat fmt, uint32_t q,
    const AmmLimits *lim, uint8_t **out, size_t *len) { return amm_encode(p, n, w, h, pf, fmt, (uint8_t)q, lim, out, len); }
typedef struct { pthread_t th; const uint8_t *in; size_t len; int32_t op, barrier, state; AmmError rc; char msg[512]; } Slot;
static Slot slots[4]; static int count, reached, released;
static pthread_mutex_t mu = PTHREAD_MUTEX_INITIALIZER; static pthread_cond_t cv = PTHREAD_COND_INITIALIZER;
void sdkb_sync(int32_t op, int32_t need) { if (pthread_mutex_lock(&mu)) abort();
    if (op == 0) count = reached = released = 0;
    else if (op == 1) reached = 1; else if (op == 3) released = 1; else if (op == 4) ++count;
    if ((op == 1 || op == 3 || op == 4) && pthread_cond_broadcast(&cv)) abort();
    while ((op == 1 && !released) || (op == 2 && !reached) || (op == 4 && count < need)) if (pthread_cond_wait(&cv, &mu)) abort();
    if (pthread_mutex_unlock(&mu)) abort(); }
static void *worker(void *p) { Slot *s = p; uint8_t o = 1;
    s->rc = s->op == 2 ? amm_shutdown() : s->op == 1 ? amm_decode(s->in, s->len, NULL, NULL) : amm_exif_orientation(s->in, s->len, &o);
    sdkb_sync(4, s->barrier); __builtin_strncpy(s->msg, amm_last_error(), sizeof(s->msg) - 1); return NULL;
}
int32_t sdkb_thread(int32_t action, int32_t i, int32_t op, const uint8_t *in, size_t n, int32_t barrier) {
    if (i < 0 || i >= 4) return -1;
    Slot *s = &slots[i]; if (action == 2) return s->state == 1 ? pthread_cancel(s->th) : -1;
    if (action == 1) { if (s->state != 1 || pthread_join(s->th, NULL)) return -1; s->state = 2; return 0; }
    if (s->state == 1 || action != 0) return s->state == 2 && action == 3 ? s->rc : -1;
    *s = (Slot){ .op = op, .in = in, .len = n, .barrier = barrier };
    return (s->state = pthread_create(&s->th, NULL, worker, s) == 0) ? 0 : -1;
}
const char *sdkb_msg(int32_t i) { return i >= 0 && i < 4 && slots[i].state == 2 ? slots[i].msg : ""; }
#ifdef AMM_TESTING
static void hook(void) { sdkb_sync(1, 0); }
int32_t sdkb_hooks(int32_t f) { if (f != -2) { AmmTestHooks h = { f & 1, (f >> 1) & 1, 0, 0, (f >> 2) & 1, (f >> 3) & 1,
    (f & 16) ? hook : NULL, (f & 32) ? hook : NULL }; amm_test_set_hooks(f < 0 ? NULL : &h); } return AMM_PROFILE + 16; }
#else
int32_t sdkb_hooks(int32_t f) { (void)f; return AMM_PROFILE; }
#endif
#if !defined(AMM_TESTING) || AMM_PROFILE < 1
void amm_test_set_fail_meta_slot(int slot) { (void)slot; }
#endif
