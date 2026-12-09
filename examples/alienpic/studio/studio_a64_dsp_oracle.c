/* examples/alienpic/studio/studio_a64_dsp_oracle.c -- Freestanding AArch64 NEON
 * differential oracle linked directly against Alien-emitted `studio_delay_fb_a64.o`
 * (`audio_rt.emit_a64/emit-a64-elf`) and executed live under `qemu-aarch64`.
 *
 * Prints all 64 raw IEEE-754 f32 impulse output hex words (`%08x\n`) so the caller
 * verifies 3-way 0-ULP bit-exact parity across C11 UBSan-trap, Wasm32 SIMD128 (Node),
 * and Direct AArch64 NEON (`qemu-aarch64`), AND verifies the exact L=8 binary32
 * in-loop bank crossfade (0.40625, 0.34375, 0.31250, 0.25000) directly on AArch64 NEON. */
#include <stddef.h>
#include <stdint.h>

#include "adsp_abi.h"

extern size_t adsp_studio_delay_fb_slab_bytes(void);
extern int32_t adsp_studio_delay_fb_init(void *slab, uint32_t sample_rate);
extern int32_t adsp_studio_delay_fb_position(const void *slab, uint32_t *out_pos);
extern int32_t adsp_studio_delay_fb_ring_push_n(void *slab, const struct adsp_event *evs, uint32_t n);
extern int32_t adsp_studio_delay_fb_process(void *slab, const float *const *ins, float *const *outs, uint32_t frames);

static void sys_write(int fd, const void *buf, size_t n) {
  register long x0 __asm__("x0") = fd;
  register long x1 __asm__("x1") = (long)buf;
  register long x2 __asm__("x2") = (long)n;
  register long x8 __asm__("x8") = 64;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x8) : "memory");
}

static void sys_exit(int code) {
  register long x0 __asm__("x0") = code;
  register long x8 __asm__("x8") = 94;
  __asm__ volatile("svc #0" : : "r"(x0), "r"(x8));
  __builtin_unreachable();
}

static uint8_t *alloc_mmap(size_t bytes) {
  register long x0 __asm__("x0") = 0;
  register long x1 __asm__("x1") = (long)bytes;
  register long x2 __asm__("x2") = 3;
  register long x3 __asm__("x3") = 0x22;
  register long x4 __asm__("x4") = -1;
  register long x5 __asm__("x5") = 0;
  register long x8 __asm__("x8") = 222;
  __asm__ volatile("svc #0" : "+r"(x0) : "r"(x1), "r"(x2), "r"(x3), "r"(x4), "r"(x5), "r"(x8) : "memory");
  if ((unsigned long)x0 > (unsigned long)-4096L) return NULL;
  return (uint8_t *)x0;
}

static void put_hex8(uint32_t v) {
  char buf[9];
  for (int i = 7; i >= 0; i--) {
    unsigned d = v & 0xFu;
    buf[i] = (char)(d < 10u ? ('0' + d) : ('a' + (d - 10u)));
    v >>= 4;
  }
  buf[8] = '\n';
  sys_write(1, buf, 9u);
}

static uint32_t f32_bits(float f) {
  uint32_t u = 0;
  __builtin_memcpy(&u, &f, 4u);
  return u;
}

static float bits_f32(uint32_t u) {
  float f = 0.0f;
  __builtin_memcpy(&f, &u, 4u);
  return f;
}

static void die(int code) { sys_exit(code); }

void _start(void) {
  size_t sb = adsp_studio_delay_fb_slab_bytes();
  if (sb < 64u || sb > (4u << 20)) die(10);
  uint8_t *slab = alloc_mmap((sb + 4095u) & ~(size_t)4095u);
  if (slab == NULL) die(11);

  float din[64];
  float dout[64];
  const float *dins[1] = { din };
  float *douts[1] = { dout };

  /* 1. Impulse response: dump all 64 IEEE-754 binary32 hex words for 3-way 0-ULP parity. */
  if (adsp_studio_delay_fb_init(slab, 48000u) != ADSP_OK) die(12);
  for (uint32_t i = 0u; i < 64u; i++) {
    din[i] = (i == 0u) ? 1.0f : 0.0f;
    dout[i] = bits_f32(0x7FC00000u);
  }
  if (adsp_studio_delay_fb_process(slab, dins, douts, 64u) != ADSP_OK) die(13);
  for (uint32_t i = 0u; i < 64u; i++) put_hex8(f32_bits(dout[i]));

  /* 2. Exact L=8 binary32 in-loop bank crossfade verification directly on AArch64 NEON. */
  if (adsp_studio_delay_fb_init(slab, 48000u) != ADSP_OK) die(14);
  uint32_t dpos = 0u;
  if (adsp_studio_delay_fb_position(slab, &dpos) != ADSP_OK) die(15);
  struct adsp_event ev[6];
  ev[0].kind = ADSP_EV_BANK; ev[0].flags = ADSP_EV_FLAG_GROUP_HEAD;
  ev[0].target = 0u; ev[0].when = dpos + 4u; ev[0].group = 6u; ev[0].value = 0.0;
  const double coefs[5] = { 0.25, 0.0, 0.0, 0.0, 0.0 };
  for (uint32_t i = 0u; i < 5u; i++) {
    ev[1u + i].kind = ADSP_EV_BANK_COEF; ev[1u + i].flags = ADSP_EV_FLAG_GROUP_MEMBER;
    ev[1u + i].target = i; ev[1u + i].when = dpos + 4u; ev[1u + i].group = 0u; ev[1u + i].value = coefs[i];
  }
  if (adsp_studio_delay_fb_ring_push_n(slab, ev, 6u) != ADSP_OK) die(16);
  for (uint32_t i = 0u; i < 64u; i++) {
    din[i] = (i == 2u || i == 4u || i == 5u || i == 7u) ? 1.0f : 0.0f;
    dout[i] = bits_f32(0x7FC00000u);
  }
  if (adsp_studio_delay_fb_process(slab, dins, douts, 64u) != ADSP_OK) die(17);
  /* Exact binary32 representations of 0.40625, 0.34375, 0.31250, 0.25000. */
  if (f32_bits(dout[6])  != 0x3ED00000u) die(21);
  if (f32_bits(dout[8])  != 0x3EB00000u) die(22);
  if (f32_bits(dout[9])  != 0x3EA00000u) die(23);
  if (f32_bits(dout[11]) != 0x3E800000u) die(24);
  sys_exit(0);
}
