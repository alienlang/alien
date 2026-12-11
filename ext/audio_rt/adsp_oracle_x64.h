/* ext/audio_rt/adsp_oracle_x64.h -- x86-64 host oracle CPUID/XCR0 usable-FMA probe and MXCSR
 * save/clear/restore wrapper (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.7 and 7.2). */
#ifndef ALIEN_AUDIO_RT_ADSP_ORACLE_X64_H
#define ALIEN_AUDIO_RT_ADSP_ORACLE_X64_H

#include <stdint.h>

#if defined(__x86_64__)

/* Standard IEEE binary32/64 MXCSR control state: round to nearest even, FTZ=0, DAZ=0, all traps masked. */
#define ADSP_X64_MXCSR_CTRL_MASK 0xFFC0u
#define ADSP_X64_MXCSR_STICKY_MASK 0x003Fu
#define ADSP_X64_MXCSR_IEEE_DEFAULT 0x1F80u

/* Note: call adsp_x64_fp_enter()/adsp_x64_fp_leave() around an external (non-inlined) kernel
 * invocation or compile with -frounding-math; the volatile asm + cc/memory clobber prevents
 * code motion across calls and memory accesses. */
static inline uint32_t adsp_x64_get_mxcsr(void) {
  uint32_t m = 0u;
  __asm__ volatile("stmxcsr %0" : "=m"(m) : : "cc", "memory");
  return m;
}

static inline void adsp_x64_set_mxcsr(uint32_t m) {
  __asm__ volatile("ldmxcsr %0" : : "m"(m) : "cc", "memory");
}

/* Enter canonical IEEE FP environment; returns saved MXCSR to pass to adsp_x64_fp_leave(). */
static inline uint32_t adsp_x64_fp_enter(void) {
  uint32_t saved = adsp_x64_get_mxcsr();
  if ((saved & ADSP_X64_MXCSR_CTRL_MASK) != ADSP_X64_MXCSR_IEEE_DEFAULT) {
    adsp_x64_set_mxcsr(ADSP_X64_MXCSR_IEEE_DEFAULT);
  }
  return saved;
}

static inline void adsp_x64_fp_leave(uint32_t saved) {
  adsp_x64_set_mxcsr(saved);
}

/* Usable-FMA probe matching src/xa_comp_mod_tramp.aln: CPUID leaf 1 ECX bits FMA (12), OSXSAVE (27),
 * AVX (28) all set (0x18001000) AND XCR0 bits XMM (1) + YMM (2) enabled ((xcr0 & 6) == 6). */
static inline int adsp_x64_has_usable_fma(void) {
  uint32_t eax = 0u, ebx = 0u, ecx = 0u, edx = 0u;
  __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(0u), "c"(0u));
  if (eax < 1u) return 0;
  __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(1u), "c"(0u));
  const uint32_t need = (1u << 12) | (1u << 27) | (1u << 28);
  if ((ecx & need) != need) return 0;
  uint32_t xlo = 0u, xhi = 0u;
  __asm__ volatile("xgetbv" : "=a"(xlo), "=d"(xhi) : "c"(0u));
  return (xlo & 6u) == 6u;
}

/* Baseline-SSE2 usable AVX2+FMA admission probe (docs/ALIEN-AUDIO-DSP-PHASE2-DESIGN.md section 2.1):
 * verifies cpuid(0).eax >= 7, leaf 1 ECX AVX(28)|FMA(12)|OSXSAVE(27), xgetbv(0) & 6 == 6,
 * and leaf 7 subleaf 0 EBX[5] (AVX2). */
static inline int adsp_x64_has_usable_avx2_fma(void) {
  uint32_t eax = 0u, ebx = 0u, ecx = 0u, edx = 0u;
  __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(0u), "c"(0u));
  if (eax < 7u) return 0;
  __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(1u), "c"(0u));
  const uint32_t need1 = (1u << 12) | (1u << 27) | (1u << 28);
  if ((ecx & need1) != need1) return 0;
  uint32_t xlo = 0u, xhi = 0u;
  __asm__ volatile(".byte 0x0f, 0x01, 0xd0" : "=a"(xlo), "=d"(xhi) : "c"(0u));
  if ((xlo & 6u) != 6u) return 0;
  __asm__ volatile("cpuid" : "=a"(eax), "=b"(ebx), "=c"(ecx), "=d"(edx) : "a"(7u), "c"(0u));
  return (ebx & (1u << 5)) != 0u;
}

#endif
#endif
