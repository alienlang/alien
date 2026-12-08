/* ext/audio_rt/adsp_fp_a64.h -- AArch64 FPCR/FPSR save, clear, and restore wrapper for C11 kernels
 * (docs/ALIEN-AUDIO-DSP-DESIGN.md section 5.7).
 * Clears RMode[23:22], FZ[24], DN[25], AHP[26], FZ16[19], trap enables IOE/DZE/OFE/UFE/IXE/IDE
 * [8,9,10,11,12,15], and FEAT_AFP/FEAT_EBF16 controls FIZ[0], AH[1], NEP[2], EBF[13], preserves every
 * other FPCR bit, skips writing FPCR when unchanged, and restores both FPCR and FPSR on exit. */
#ifndef ALIEN_AUDIO_RT_ADSP_FP_A64_H
#define ALIEN_AUDIO_RT_ADSP_FP_A64_H

#include <stdint.h>

#if defined(__aarch64__)

#define ADSP_A64_FPCR_CLEAR_MASK                                                                  \
  ((1ull << 0) | (1ull << 1) | (1ull << 2) | (1ull << 8) | (1ull << 9) | (1ull << 10) |          \
   (1ull << 11) | (1ull << 12) | (1ull << 13) | (1ull << 15) | (1ull << 19) | (3ull << 22) |     \
   (1ull << 24) | (1ull << 25) | (1ull << 26))

struct adsp_a64_fp_state {
  uint64_t fpcr;
  uint64_t fpsr;
  int fpcr_changed;
};

static inline uint64_t adsp_a64_read_fpcr(void) {
  uint64_t v = 0u;
  __asm__ volatile("mrs %0, fpcr" : "=r"(v) : : "memory");
  return v;
}

static inline void adsp_a64_write_fpcr(uint64_t v) {
  __asm__ volatile("msr fpcr, %0" : : "r"(v) : "memory");
}

static inline uint64_t adsp_a64_read_fpsr(void) {
  uint64_t v = 0u;
  __asm__ volatile("mrs %0, fpsr" : "=r"(v) : : "memory");
  return v;
}

static inline void adsp_a64_write_fpsr(uint64_t v) {
  __asm__ volatile("msr fpsr, %0" : : "r"(v) : "memory");
}

static inline struct adsp_a64_fp_state adsp_a64_fp_enter(void) {
  struct adsp_a64_fp_state s;
  s.fpcr = adsp_a64_read_fpcr();
  s.fpsr = adsp_a64_read_fpsr();
  uint64_t clean = s.fpcr & ~ADSP_A64_FPCR_CLEAR_MASK;
  if (clean != s.fpcr) {
    adsp_a64_write_fpcr(clean);
    s.fpcr_changed = 1;
  } else {
    s.fpcr_changed = 0;
  }
  return s;
}

static inline void adsp_a64_fp_leave(struct adsp_a64_fp_state s) {
  if (s.fpcr_changed) {
    adsp_a64_write_fpcr(s.fpcr);
  }
  adsp_a64_write_fpsr(s.fpsr);
}

#endif
#endif
