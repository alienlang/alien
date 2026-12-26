/* Host architecture and raw floating-point environment writes for rt_fenv_bracket.aln: the hostile caller environment
 * that the executor must neutralize inside its bracket and restore exactly afterwards (Sections 5.1 and 10.2). */
#include <stdint.h>

int32_t hx_arch(void);
void hx_fenv_set(uint64_t control, uint64_t status);

#if defined(__x86_64__)
/* MXCSR holds both the control and the status bits. */
int32_t hx_arch(void) { return 0; }
void hx_fenv_set(uint64_t control, uint64_t status) {
    uint32_t v = (uint32_t)(control | status);
    __asm__ __volatile__("ldmxcsr %0" ::"m"(v) : "memory");
}
#elif defined(__aarch64__)
int32_t hx_arch(void) { return 1; }
void hx_fenv_set(uint64_t control, uint64_t status) {
    __asm__ __volatile__("msr fpcr, %0\n\tmsr fpsr, %1" ::"r"(control), "r"(status) : "memory");
}
#else
/* Wasm has no caller-visible floating-point registers. */
int32_t hx_arch(void) { return 2; }
void hx_fenv_set(uint64_t control, uint64_t status) { (void)control; (void)status; }
#endif
