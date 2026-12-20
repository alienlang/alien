/* examples/alien_os/boot_stage1/stage1_kvm_guest.c
 * Razor-thin bare-metal x86-64 Stage 1 verified boot guest shell (-mno-sse -mno-sse2 -mno-mmx):
 *   - All TPM 2.0 CRB MMIO (mmio-load/put + fence-seq), CRB retirement, protocol/AOSC/Root-3/Root-6
 *     policy, M5c K8/K9, stack-guard painting, peak-memory sampling, salt poisoning, zero-audit,
 *     B.13 handoff/secret-page encoding, and kernel status formatting live in freestanding Typed
 *     Alien-S leaves (stage1_kvm_leaves.aln, --strict-unpriv on x86-64 & AArch64).
 *   - C retains only COM1 port-I/O (0x3F8), %rsp read, halt, and the SPINE-9 scrub trampoline call.
 */
#include <stdint.h>
#include <stddef.h>

extern int64_t s1_aosc_select(const uint8_t *ma, int64_t ma_len, const uint8_t *mb, int64_t mb_len);
extern int64_t s1_secret_page_b13_check(const uint8_t *buf, int64_t buf_len);
extern int64_t s1_crb_retire(uint8_t *crb, int64_t crb_len);
extern int64_t s1_guest_init_workspace(uint8_t *arena, int64_t alen, uint8_t *stk, int64_t slen, int64_t lim);
extern int64_t s1_guest_choice_and_phase0(uint8_t *crb, int64_t clen, uint8_t *arena, int64_t alen,
                                          const uint8_t *bm, int64_t blen);
extern int64_t s1_guest_m5_dispatch(const uint8_t *bm, int64_t blen, const uint8_t *win, int64_t wlen,
                                    uint8_t *mut, int64_t mlen);
extern int64_t s1_guest_phase1_retire(uint8_t *crb, int64_t clen, uint8_t *arena, int64_t alen,
                                      uint8_t *salt, int64_t slen);
extern int64_t s1_guest_build_all_ho(uint8_t *h, int64_t hlen, uint8_t *sp, int64_t splen,
                                     uint8_t *arena, int64_t alen);
extern int64_t s1_kernel_format_status(const uint8_t *h, int64_t hlen, const uint8_t *sp, int64_t splen,
                                       uint8_t *out, int64_t olen);
extern int64_t s1_sample_peak_mem(const uint8_t *stk, int64_t slen, uint8_t *h, int64_t hlen, int64_t base_used);
extern int64_t s1_is_zero_u64(const uint8_t *buf, int64_t len);
extern int64_t s1_copy_u8(uint8_t *dst, int64_t dlen, const uint8_t *src, int64_t slen);
extern int64_t s1_zero_u64(uint8_t *buf, int64_t len);

extern void stage1_scrub_and_enter(uint64_t kentry, uint64_t ho, uint64_t sp,
                                   uint64_t sbase, uint64_t slen, uint64_t ksp) __attribute__((noreturn));
extern uint8_t __data_start[], __data_end[], __bss_start[], __bss_end[];

#define S1_SCRUB_BASE     0x050000ULL
#define S1_SCRUB_LEN      0x040000ULL
#define S1_SALT_SCRATCH   0x051000ULL
#define S1_SALT_LEN       0x010000ULL
#define S1_ARENA_BASE     0x061000ULL
#define S1_ARENA_LEN      0x020000ULL
#define S1_STACK_BOTTOM   0x081000ULL
#define S1_STACK_LEN      0x00E000ULL
#define ALLOW_KERNEL_SP   0x17F000ULL
#define ALLOW_HANDOFF     0x180000ULL
#define ALLOW_SECRET_PAGE 0x181000ULL
#define CRB_BASE          0xFED40000ULL
#define CRB_SIZE          4096ULL
#define CRB_DATA_BUF      (CRB_BASE + 0x80ULL)
#define CRB_DATA_LEN      3968ULL

typedef struct {
    uint8_t  mirror_a[128];
    uint8_t  mirror_b[128];
    int64_t  release_admit_args[18];
    uint64_t boot_count;
    uint32_t mode;
    uint32_t force_recovery;
    uint32_t tamper_handoff;
    uint32_t tamper_dup_secret;
    uint32_t m5_test_mode;
    uint8_t  m5_reimage_b[128];
    uint32_t reserved_ignored;
} BootMedia;

_Static_assert(S1_SCRUB_BASE == 0x050000ULL && S1_SCRUB_LEN == 0x040000ULL &&
               ALLOW_HANDOFF == 0x180000ULL && ALLOW_SECRET_PAGE == 0x181000ULL &&
               sizeof(BootMedia) <= 1024U &&
               offsetof(BootMedia, mirror_a) == 0U && offsetof(BootMedia, mirror_b) == 128U &&
               offsetof(BootMedia, release_admit_args) == 256U && offsetof(BootMedia, boot_count) == 400U &&
               offsetof(BootMedia, mode) == 408U && offsetof(BootMedia, force_recovery) == 412U &&
               offsetof(BootMedia, tamper_handoff) == 416U && offsetof(BootMedia, tamper_dup_secret) == 420U &&
               offsetof(BootMedia, m5_test_mode) == 424U && offsetof(BootMedia, m5_reimage_b) == 428U,
               "BootMedia and SPINE-9 ABI constants must match stage1_kvm_leaves.aln");

static inline void outb(uint16_t port, uint8_t v) {
    __asm__ volatile("outb %0, %1" : : "a"(v), "Nd"(port));
}

__attribute__((section(".kernel")))
static void k_put_bytes(const uint8_t *p, int64_t n) {
    for (int64_t i = 0; i < n; i++) {
        outb(0x3F8, p[i]);
    }
}

/* Verified Kernel Entry (.kernel.entry pinned at 0x100000): runs strictly AFTER stage1_scrub_and_enter! */
__attribute__((section(".kernel.entry"), noreturn))
void kernel_entry(uint64_t handoff_phys, uint64_t secret_phys) {
    k_put_bytes((const uint8_t *)"KERNEL_ENTERED=1 ", 17);
    uint64_t scrub_ok = (uint64_t)s1_is_zero_u64((const uint8_t *)(uintptr_t)S1_SCRUB_BASE, (int64_t)S1_SCRUB_LEN);
    uint64_t crb_ret = (uint64_t)s1_is_zero_u64((const uint8_t *)(uintptr_t)CRB_DATA_BUF, (int64_t)CRB_DATA_LEN);
    uint64_t out[32];
    out[0] = scrub_ok | (crb_ret << 1);
    int64_t n = s1_kernel_format_status((const uint8_t *)(uintptr_t)handoff_phys, 80,
                                        (const uint8_t *)(uintptr_t)secret_phys, 40,
                                        (uint8_t *)out, (int64_t)sizeof(out));
    k_put_bytes((const uint8_t *)out, n);
    for (;;) {
        __asm__ volatile("hlt");
    }
}

static void stage1_fail(const char *tag, int retire_crb) {
    if (retire_crb) {
        (void)s1_crb_retire((uint8_t *)(uintptr_t)CRB_BASE, (int64_t)CRB_SIZE);
    }
    for (const char *p = "BPK_KVM_STAGE1 status="; *p; p++) {
        outb(0x3F8, (uint8_t)*p);
    }
    for (; *tag; tag++) {
        outb(0x3F8, (uint8_t)*tag);
    }
    outb(0x3F8, '\n');
}

static void fail_code(int64_t rc, int retire_crb) {
    static const char *const tags[18] = {
        "NV_READ_FAIL", "NV_READ_FAIL", "TPM_RNG_FAIL", "TPM_RNG_ZERO",
        "TPM_PCR_READ_FAIL", "TPM_PCR12_CLOSE_FAIL", "TPM_PCR_VERIFY_FAIL",
        "PCR12_NOT_CLOSED", "DENY_ROLLBACK", "CRB_RETIRE_FAIL", "HALT",
        "M5_ROLL_NEG_FAIL", "M5_ROLL_CUT_FAIL", "M5_ROLL_DONE_FAIL", "M5_REC_FAIL",
        "M5_BAD_MODE_CHOICE_ACCEPTED", "ALLOWLIST_OVERLAP", "HANDOFF_INVALID"
    };
    int64_t idx = -rc;
    stage1_fail((idx >= 1 && idx <= 17) ? tags[idx] : tags[0], retire_crb);
}

void stage1_main(uint64_t media_phys) {
    /* Paint untouched stack [S1_STACK_BOTTOM, rsp - 512) with 0xA5 (512 B guard clears the leaf frame). */
    uint64_t rsp = 0;
    __asm__ volatile("mov %%rsp, %0" : "=r"(rsp));
    uint64_t lim = (rsp > S1_STACK_BOTTOM + 512ULL) ? (rsp - 512ULL - S1_STACK_BOTTOM) : 0ULL;
    uint8_t *crb = (uint8_t *)(uintptr_t)CRB_BASE;
    uint8_t *arena = (uint8_t *)(uintptr_t)S1_ARENA_BASE;
    uint8_t *stk = (uint8_t *)(uintptr_t)S1_STACK_BOTTOM;
    uint64_t *meta = (uint64_t *)(arena + 1136U);

    int64_t arena_peak = s1_guest_init_workspace(arena, (int64_t)S1_ARENA_LEN,
                                                 stk, (int64_t)S1_STACK_LEN, (int64_t)lim);
    if (arena_peak < 0) {
        stage1_fail(arena_peak == -1 ? "OOM" : "STAGE_CRC_FAIL", 1);
        return;
    }
    /* Snapshot guest-writable BootMedia into private Stage-1 RAM once before any validation (no TOCTOU). */
    uint8_t *bm_buf = arena + 83328U;
    (void)s1_copy_u8(bm_buf, (int64_t)sizeof(BootMedia),
                     (const uint8_t *)(uintptr_t)media_phys, (int64_t)sizeof(BootMedia));
    const BootMedia *bm = (const BootMedia *)bm_buf;

    int64_t mirror = s1_aosc_select(bm->mirror_a, 128, bm->mirror_b, 128);
    if (mirror <= 0) {
        stage1_fail(mirror < 0 ? "CONFLICT mirror=0" : "RECOVERY mirror=0", 1);
        return;
    }
    meta[0] = (uint64_t)mirror;
    int64_t trc = s1_guest_choice_and_phase0(crb, (int64_t)CRB_SIZE, arena, (int64_t)S1_ARENA_LEN,
                                             bm_buf, (int64_t)sizeof(*bm));
    if (trc != 0) {
        fail_code(trc, 0);
        return;
    }
    const uint8_t *win = (mirror == 1) ? bm->mirror_a : bm->mirror_b;
    int64_t m5_rc = s1_guest_m5_dispatch(bm_buf, (int64_t)sizeof(*bm), win, 128, arena + 1200U, 128);
    if (m5_rc < 0 || (bm->m5_test_mode == 1u && meta[1] != 2ULL)) {
        fail_code((m5_rc >= -3 && m5_rc <= -1) ? (m5_rc - 10) : -14, 1);
        return;
    }
    trc = s1_guest_phase1_retire(crb, (int64_t)CRB_SIZE, arena, (int64_t)S1_ARENA_LEN,
                                 (uint8_t *)(uintptr_t)S1_SALT_SCRATCH, (int64_t)S1_SALT_LEN);
    if (trc != 0) {
        fail_code(trc, 0);
        return;
    }

    uint8_t *sp = (uint8_t *)(uintptr_t)ALLOW_SECRET_PAGE;
    uint8_t *h = (uint8_t *)(uintptr_t)ALLOW_HANDOFF;
    (void)s1_zero_u64(h, 256);
    meta[2] = (uint64_t)m5_rc;
    meta[4] = (uint64_t)(uintptr_t)kernel_entry;
    meta[5] = bm->boot_count;
    meta[6] = (uint64_t)bm->mode | (((uint64_t)(bm->tamper_handoff != 0u)) << 32) |
              (((uint64_t)(bm->tamper_dup_secret != 0u)) << 33);
    meta[7] = (uint64_t)bm->m5_test_mode;
    int64_t ho_rc = s1_guest_build_all_ho(h, 80, sp, 4096, arena, (int64_t)S1_ARENA_LEN);
    if (ho_rc != 0 || (int64_t)meta[3] < 40 || s1_secret_page_b13_check(sp, (int64_t)meta[3]) != 1) {
        fail_code(ho_rc == -1 ? -15 : (ho_rc == -2 ? -16 : -17), ho_rc == -1);
        return;
    }
    uint64_t base_used = ((uint64_t)(uintptr_t)__data_end - (uint64_t)(uintptr_t)__data_start) +
                         ((uint64_t)(uintptr_t)__bss_end - (uint64_t)(uintptr_t)__bss_start) +
                         S1_SALT_LEN + (uint64_t)arena_peak + (uint64_t)sizeof(BootMedia);
    if (s1_sample_peak_mem(stk, (int64_t)S1_STACK_LEN, h, 80, (int64_t)base_used) != 1) {
        stage1_fail("OVER_BUDGET", 0);
        return;
    }
    stage1_scrub_and_enter((uint64_t)(uintptr_t)kernel_entry, ALLOW_HANDOFF, ALLOW_SECRET_PAGE,
                           S1_SCRUB_BASE, S1_SCRUB_LEN, ALLOW_KERNEL_SP);
}
