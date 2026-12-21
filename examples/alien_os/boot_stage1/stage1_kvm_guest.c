/* examples/alien_os/boot_stage1/stage1_kvm_guest.c
 * Razor-thin bare-metal x86-64 Stage 1 verified boot guest shell (-mno-sse -mno-sse2 -mno-mmx):
 * all TPM 2.0 CRB MMIO, AOSC/Root-3/Root-6/M5c K8/K9 policy, B.13 handoff, peak-memory sampling,
 * zero-audit, and 8-step boot orchestration live in stage1_kvm_leaves.aln (--strict-unpriv).
 */
#include <stddef.h>
#include <stdint.h>

extern int64_t s1_guest_step(uint8_t *arena, int64_t alen, int64_t prev_rc);
extern int64_t s1_guest_op(uint8_t *a, int64_t al, uint8_t *b, int64_t bl, uint8_t *c, int64_t cl);
extern void stage1_scrub_and_enter(uint64_t kentry, uint64_t ho, uint64_t sp, uint64_t sbase,
                                   uint64_t slen, uint64_t ksp) __attribute__((noreturn));
extern uint8_t __data_start[], __data_end[], __bss_start[], __bss_end[];

#define S1_SCRUB_BASE 0x050000ULL
#define S1_SCRUB_LEN 0x040000ULL
#define S1_ARENA_BASE 0x061000ULL
#define S1_ARENA_LEN 0x020000ULL
#define S1_STACK_BOTTOM 0x081000ULL
#define ALLOW_HANDOFF 0x180000ULL
#define ALLOW_SECRET_PAGE 0x181000ULL
#define CRB_BASE 0xFED40000ULL

typedef struct {
  uint8_t mirror_a[128], mirror_b[128];
  int64_t release_admit_args[18];
  uint64_t boot_count;
  uint32_t mode, force_recovery, tamper_handoff, tamper_dup_secret, m5_test_mode;
  uint8_t m5_reimage_b[128];
  uint32_t reserved_ignored;
} BootMedia;

_Static_assert(S1_SCRUB_BASE == 0x050000ULL && S1_SCRUB_LEN == 0x040000ULL &&
                   ALLOW_HANDOFF == 0x180000ULL && ALLOW_SECRET_PAGE == 0x181000ULL &&
                   sizeof(BootMedia) == 560U && offsetof(BootMedia, mirror_a) == 0U &&
                   offsetof(BootMedia, mirror_b) == 128U &&
                   offsetof(BootMedia, release_admit_args) == 256U &&
                   offsetof(BootMedia, boot_count) == 400U && offsetof(BootMedia, mode) == 408U &&
                   offsetof(BootMedia, force_recovery) == 412U &&
                   offsetof(BootMedia, tamper_handoff) == 416U &&
                   offsetof(BootMedia, tamper_dup_secret) == 420U &&
                   offsetof(BootMedia, m5_test_mode) == 424U &&
                   offsetof(BootMedia, m5_reimage_b) == 428U,
               "BootMedia and SPINE-9 ABI constants must match stage1_kvm_leaves.aln");

static inline void outb(uint16_t port, uint8_t v) {
  __asm__ volatile("outb %0, %1" : : "a"(v), "Nd"(port));
}

__attribute__((section(".kernel.entry"), noreturn)) void kernel_entry(uint64_t handoff_phys,
                                                                      uint64_t secret_phys) {
  uint8_t d[1] = {0};
  uint64_t out[32] = {
      (uint64_t)s1_guest_op((uint8_t *)(uintptr_t)S1_SCRUB_BASE, S1_SCRUB_LEN, d, 0, d, 0) |
      ((uint64_t)s1_guest_op((uint8_t *)(uintptr_t)(CRB_BASE + 0x80ULL), 3968, d, 0, d, 0) << 1)};
  int64_t n = s1_guest_op((uint8_t *)(uintptr_t)handoff_phys, 80, (uint8_t *)(uintptr_t)secret_phys,
                          40, (uint8_t *)out, sizeof(out));
  for (int64_t i = 0; i < n; i++)
    outb(0x3F8, ((const uint8_t *)out)[i]);
  for (;;)
    __asm__ volatile("hlt");
}

void stage1_main(uint64_t media_phys) {
  uint64_t rsp = 0;
  __asm__ volatile("mov %%rsp, %0" : "=r"(rsp));
  uint8_t *arena = (uint8_t *)(uintptr_t)S1_ARENA_BASE;
  uint64_t *ctl = (uint64_t *)(arena + 83904U), *d = (uint64_t *)(arena + 83952U);
  ctl[0] = 0ULL;
  ctl[1] = (rsp > S1_STACK_BOTTOM + 512ULL) ? (rsp - 512ULL - S1_STACK_BOTTOM) : 0ULL;
  ctl[2] = (uint64_t)(uintptr_t)kernel_entry;
  ctl[3] = ((uint64_t)(uintptr_t)__data_end - (uint64_t)(uintptr_t)__data_start) +
           ((uint64_t)(uintptr_t)__bss_end - (uint64_t)(uintptr_t)__bss_start);
  ctl[5] = media_phys;
  for (int64_t rc = 0;;) {
    int64_t act = s1_guest_step(arena, S1_ARENA_LEN, rc);
    if (act == 0)
      stage1_scrub_and_enter((uint64_t)(uintptr_t)kernel_entry, ALLOW_HANDOFF, ALLOW_SECRET_PAGE,
                             S1_SCRUB_BASE, S1_SCRUB_LEN, 0x17F000ULL);
    if (act < 0) {
      int64_t code = -act;
      if (code & 65536)
        (void)s1_guest_op((uint8_t *)(uintptr_t)CRB_BASE, 4096, arena, 0, arena, 1);
      for (int64_t i = 0; i < (code & 65535); i++)
        outb(0x3F8, arena[i]);
      return;
    }
    if (act != 1)
      return;
    rc = s1_guest_op((uint8_t *)(uintptr_t)d[0], (int64_t)d[1], (uint8_t *)(uintptr_t)d[2],
                     (int64_t)d[3], (uint8_t *)(uintptr_t)d[4], (int64_t)d[5]);
  }
}
