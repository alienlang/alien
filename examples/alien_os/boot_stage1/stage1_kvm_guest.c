/* examples/alien_os/boot_stage1/stage1_kvm_guest.c
 * Compile-time BootMedia & SPINE-9 ABI lock for bare-metal x86-64 Stage 1 verified boot guest:
 * all TPM 2.0 CRB MMIO, AOSC/Root-3/Root-6/M5c K8/K9 policy, B.13 handoff, peak-memory sampling,
 * zero-audit, 8-step boot orchestration, kernel_entry, and stage1_main live in Pure Alien
 * (stage1_kvm_leaves.aln, --strict-unpriv + 0-SIMD guest shell).
 */
#include <stddef.h>
#include <stdint.h>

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

typedef int stage1_kvm_guest_abi_lock_t;
