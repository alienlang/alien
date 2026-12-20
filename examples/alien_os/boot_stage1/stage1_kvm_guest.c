/* examples/alien_os/boot_stage1/stage1_kvm_guest.c
 * Thin bare-metal x86-64 Stage 1 verified boot guest for /dev/kvm (-mno-sse -mno-sse2 -mno-mmx):
 *   - Pure protocol, TPM 2.0 command/response framing, AOSC/Root-3/Root-6 policy, M5c K8/K9
 *     self-tests, salt poisoning, zero-verification, and B.13 handoff/secret-page encoding live in
 *     freestanding Typed Alien-S leaves (stage1_kvm_leaves.aln, verified with --strict-unpriv).
 *   - C retains only COM1 serial I/O, CRB MMIO exchange, stack guard paint, scrub & kernel_entry.
 */
#include <stdint.h>
#include <stddef.h>

/* Compiled freestanding Typed Alien-S leaves (examples/alien_os/boot_stage1/stage1_kvm_leaves.aln) */
extern int64_t s1_aosc_select(const uint8_t *ma, int64_t ma_len, const uint8_t *mb, int64_t mb_len);
extern int64_t s1_secret_page_b13_check(const uint8_t *buf, int64_t buf_len);
extern int64_t s1_be32_at(const uint8_t *buf, int64_t buf_len, int64_t off);
extern int64_t s1_tpm_build_cmd(uint8_t *cmd, int64_t cmd_len, int64_t kind);
extern int64_t s1_guest_tpm_step(const uint8_t *rsp, int64_t rsp_len, uint8_t *st, int64_t st_len,
                                 uint8_t *out, int64_t out_len);
extern int64_t s1_stage_buffers(uint8_t *manifest, int64_t mlen, uint8_t *chunk, int64_t clen);
extern int64_t s1_guest_prep_choice(const uint8_t *win, int64_t wlen,
                                    uint8_t *cargs, int64_t clen, int64_t force_rec);
extern int64_t s1_guest_admit_release(const uint8_t *src, int64_t slen,
                                      uint8_t *dst, int64_t dlen, int64_t nv_floor);
extern int64_t s1_guest_m5_dispatch(const uint8_t *bm, int64_t blen, const uint8_t *win, int64_t wlen,
                                    uint8_t *mut, int64_t mlen);
extern int64_t s1_guest_build_secret_page(uint8_t *sp, int64_t splen,
                                          const uint8_t *rng32, int64_t rlen, int64_t tamper_dup);
extern int64_t s1_guest_build_handoff(uint8_t *h, int64_t hlen, uint8_t *atbl, int64_t alen,
                                      const uint8_t *meta, int64_t mlen);
extern int64_t s1_kernel_audit_handoff(const uint8_t *h, int64_t hlen, const uint8_t *sp, int64_t splen,
                                       uint8_t *out, int64_t olen);
extern int64_t s1_sample_peak_mem(const uint8_t *stk, int64_t slen, uint8_t *h, int64_t hlen, int64_t base_used);
extern int64_t s1_arena_bump(uint8_t *arena, int64_t alen, uint8_t *st, int64_t stlen, int64_t n);
extern int64_t s1_is_zero_u64(const uint8_t *buf, int64_t len);
extern int64_t s1_poison_salt(uint8_t *salt, int64_t len);

/* Assembly primitives (examples/alien_os/boot_stage1/stage1_kvm_entry.S) */
extern uint64_t tpm_retire_buffers(uint64_t crb_data_phys, uint64_t len);
extern void stage1_scrub_and_enter(uint64_t kernel_entry, uint64_t handoff_phys, uint64_t secret_phys,
                                   uint64_t scrub_base, uint64_t scrub_len, uint64_t kernel_sp)
    __attribute__((noreturn));
extern uint8_t __data_start[], __data_end[], __bss_start[], __bss_end[];

/* Memory map & TPM 2.0 CRB MMIO constants (matching stage1_kvm_guest.ld and stage1_kvm_leaves.aln) */
#define S1_SCRUB_BASE     0x050000ULL
#define S1_SCRUB_LEN      0x040000ULL
#define S1_SALT_SCRATCH   0x051000ULL
#define S1_SALT_LEN       0x010000ULL
#define S1_ARENA_BASE     0x061000ULL
#define S1_ARENA_LIMIT    0x081000ULL
#define S1_STACK_BOTTOM   0x081000ULL
#define S1_STACK_TOP      0x08F000ULL
#define ALLOW_KERNEL_SP   0x17F000ULL
#define ALLOW_HANDOFF     0x180000ULL
#define ALLOW_SECRET_PAGE 0x181000ULL
#define CRB_BASE          0xFED40000ULL
#define CRB_CTRL_STS      (CRB_BASE + 0x44ULL)
#define CRB_CTRL_START    (CRB_BASE + 0x4CULL)
#define CRB_DATA_BUF      (CRB_BASE + 0x80ULL)
#define CRB_DATA_LEN      3968ULL

/* VMM boot media layout at 0x200000 (untrusted media; Stage 1 enforces TPM CTR-BOOT NV floor) */
typedef struct {
    uint8_t  mirror_a[128];
    uint8_t  mirror_b[128];
    int64_t  release_admit_args[18]; /* floor_svn slot overwritten with live TPM NV floor */
    uint64_t boot_count;
    uint32_t mode;
    uint32_t force_recovery;
    uint32_t tamper_handoff;
    uint32_t tamper_dup_secret;
    uint32_t m5_test_mode;
    uint8_t  m5_reimage_b[128];
    uint32_t reserved_ignored;       /* hostile media cannot disable TPM floor */
} BootMedia;

typedef struct {
    uint8_t ma[128];
    uint8_t mb[128];
    uint8_t tpm_cmd[512];
    uint8_t tpm_rsp[512];
    uint8_t choice_args[96];
    uint8_t admit_args[144];
    uint8_t allow_tbl[80];
    uint8_t chunk_buf[65536];
    uint8_t manifest_buf[16384];
} S1WorkBufs;

_Static_assert(S1_SCRUB_BASE == 0x050000ULL && S1_SCRUB_LEN == 0x040000ULL &&
               ALLOW_HANDOFF == 0x180000ULL && ALLOW_SECRET_PAGE == 0x181000ULL,
               "SPINE-9 scrub & allowlist addresses must match s1_guest_build_handoff");
_Static_assert(offsetof(BootMedia, mirror_a) == 0U && offsetof(BootMedia, mirror_b) == 128U &&
               offsetof(BootMedia, release_admit_args) == 256U && offsetof(BootMedia, boot_count) == 400U &&
               offsetof(BootMedia, mode) == 408U && offsetof(BootMedia, force_recovery) == 412U &&
               offsetof(BootMedia, tamper_handoff) == 416U && offsetof(BootMedia, tamper_dup_secret) == 420U &&
               offsetof(BootMedia, m5_test_mode) == 424U && offsetof(BootMedia, m5_reimage_b) == 428U,
               "BootMedia ABI offsets must match stage1_kvm_vmm_elf.aln");

/* Low-level COM1 serial output (0x3F8) */
static inline void outb(uint16_t port, uint8_t v) {
    __asm__ volatile("outb %0, %1" : : "a"(v), "Nd"(port));
}
static void serial_puts(const char *s) {
    while (*s) {
        outb(0x3F8, (uint8_t)*s++);
    }
}

/* Kernel-section duplicates of COM1 helpers so .kernel never relies on scrubbed Stage-1 data */
__attribute__((section(".kernel")))
static void k_puts(const char *s) {
    while (*s) {
        outb(0x3F8, (uint8_t)*s++);
    }
}

__attribute__((section(".kernel")))
static void k_put_u64(uint64_t v) {
    char buf[24];
    int n = 0;
    if (v == 0) {
        outb(0x3F8, '0');
        return;
    }
    while (v > 0) {
        buf[n++] = (char)('0' + (v % 10));
        v /= 10;
    }
    while (n > 0) {
        outb(0x3F8, (uint8_t)buf[--n]);
    }
}

/* Instrumented bump allocator inside S1_ARENA_BASE..S1_ARENA_LIMIT (lives in .data @ 0x50000 -> scrubbed!) */
static uint64_t g_arena_st[2] = { 0ULL, 0ULL };

static uint8_t *s1_alloc(uint64_t n) {
    uint8_t *arena = (uint8_t *)(uintptr_t)S1_ARENA_BASE;
    int64_t off = s1_arena_bump(arena, (int64_t)(S1_ARENA_LIMIT - S1_ARENA_BASE),
                                (uint8_t *)g_arena_st, sizeof(g_arena_st), (int64_t)n);
    return (off >= 0) ? (arena + (uint64_t)off) : NULL;
}

/* Raw TPM 2.0 CRB MMIO exchange against live VMM libtpms device */
static int crb_run_kind(uint8_t *cmd, uint8_t *rsp, int64_t kind, uint32_t *out_rlen) {
    int64_t clen = s1_tpm_build_cmd(cmd, 512, kind);
    if (clen < 10 || clen > (int64_t)CRB_DATA_LEN) {
        return -1;
    }
    volatile uint8_t *buf = (volatile uint8_t *)(uintptr_t)CRB_DATA_BUF;
    volatile uint32_t *start = (volatile uint32_t *)(uintptr_t)CRB_CTRL_START;
    volatile uint32_t *sts = (volatile uint32_t *)(uintptr_t)CRB_CTRL_STS;
    for (int64_t i = 0; i < clen; i++) {
        buf[i] = cmd[i];
    }
    __asm__ volatile("mfence" ::: "memory");
    *start = 1u;
    if (*start != 0u || (*sts & 1u) != 0u) {
        return -2;
    }
    uint8_t hdr[10];
    for (int i = 0; i < 10; i++) {
        hdr[i] = buf[i];
    }
    uint32_t rlen = (uint32_t)s1_be32_at(hdr, 10, 2);
    uint32_t rc = (uint32_t)s1_be32_at(hdr, 10, 6);
    if (rlen < 10u || rlen > 512u || rlen > CRB_DATA_LEN) {
        return -3;
    }
    for (uint32_t i = 0; i < rlen; i++) {
        rsp[i] = buf[i];
    }
    *out_rlen = rlen;
    return rc == 0u ? 0 : (int)rc;
}

static int stage1_fail(const char *tag, int retire_crb) {
    if (retire_crb) {
        (void)tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN);
    }
    serial_puts("BPK_KVM_STAGE1 status=");
    serial_puts(tag);
    serial_puts("\n");
    return -1;
}

/* Paint low untouched Stage-1 stack bytes with 0xA5 to measure real x86-64 stack high-water mark */
static void paint_stack_guard(void) {
    uint64_t rsp = 0;
    __asm__ volatile("mov %%rsp, %0" : "=r"(rsp));
    volatile uint8_t *p = (volatile uint8_t *)(uintptr_t)S1_STACK_BOTTOM;
    uint64_t end = (rsp > S1_STACK_BOTTOM + 256ULL) ? (rsp - 256ULL) : S1_STACK_BOTTOM;
    for (uint64_t a = S1_STACK_BOTTOM; a < end; a++) {
        p[a - S1_STACK_BOTTOM] = 0xA5u;
    }
}

/* Verified Kernel Entry (.kernel.entry pinned at 0x100000): runs strictly AFTER stage1_scrub_and_enter! */
__attribute__((section(".kernel.entry"), noreturn))
void kernel_entry(uint64_t handoff_phys, uint64_t secret_phys) {
    /* Step 1: emit kernel entry marker from .kernel section (never relies on scrubbed Stage-1 RAM). */
    k_puts("KERNEL_ENTERED=1 ");
    /* Step 2: SPINE-9 (m)/(n) volatile zero-audit of Stage-1 writable RAM and TPM CRB MMIO buffer. */
    uint64_t scrub_ok = (uint64_t)s1_is_zero_u64((const uint8_t *)(uintptr_t)S1_SCRUB_BASE, (int64_t)S1_SCRUB_LEN);
    uint64_t crb_ret = (uint64_t)s1_is_zero_u64((const uint8_t *)(uintptr_t)CRB_DATA_BUF, (int64_t)CRB_DATA_LEN);
    /* Step 3: audit BootHandoff and Appendix B.13 Secret Page before halting cleanly. */
    uint64_t f[7] = { scrub_ok | (crb_ret << 1), 0, 0, 0, 0, 0, 0 };
    int64_t ok = s1_kernel_audit_handoff((const uint8_t *)(uintptr_t)handoff_phys, 80,
                                         (const uint8_t *)(uintptr_t)secret_phys, 40, (uint8_t *)f, sizeof(f));
    k_puts(ok ? "BPK_KVM_STAGE1 status=OK" : "BPK_KVM_STAGE1 status=FAIL");
    k_puts(" mirror=");
    k_put_u64(f[1]);
    k_puts(" choice=");
    k_put_u64(f[2]);
    k_puts(" peak_mem=");
    k_put_u64(f[3]);
    k_puts(" pcr12_closed=");
    k_put_u64(f[4]);
    k_puts(" crb_retired=");
    k_put_u64(crb_ret);
    k_puts(" scrub_ok=");
    k_put_u64(scrub_ok);
    k_puts(" handoff_ok=");
    k_put_u64(f[5]);
    if (f[6] == 1ULL) {
        k_puts(" m5_k8_ok=1");
    } else if (f[6] == 2ULL) {
        k_puts(" m5_k9_ok=1");
    }
    k_puts("\n");
    for (;;) {
        __asm__ volatile("hlt");
    }
}

static int run_tpm_phase(S1WorkBufs *wb, uint64_t tst[4], uint8_t tout[72]) {
    for (;;) {
        int64_t act = s1_guest_tpm_step(wb->tpm_rsp, 512, (uint8_t *)tst, 32, tout, 72);
        if (act == 0) {
            return 0;
        }
        if (act < 0) {
            const char *tag = (act == -2) ? "TPM_RNG_FAIL" :
                              (act == -3) ? "TPM_RNG_ZERO" :
                              (act == -4) ? "TPM_PCR_READ_FAIL" :
                              (act == -5) ? "TPM_PCR12_CLOSE_FAIL" :
                              (act == -6) ? "TPM_PCR_VERIFY_FAIL" :
                              (act == -7) ? "PCR12_NOT_CLOSED" : "NV_READ_FAIL";
            return stage1_fail(tag, 1);
        }
        uint32_t rlen = 0;
        int rc = crb_run_kind(wb->tpm_cmd, wb->tpm_rsp, act & 255LL, &rlen);
        uint64_t rok = ((act >> 8) != 0) ? tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) : 1ULL;
        tst[1] = (uint64_t)rlen;
        tst[2] = (uint64_t)(int64_t)rc;
        tst[3] = rok;
    }
}

static int stage1_run(uint64_t media_phys) {
    paint_stack_guard();
    const BootMedia *bm = (const BootMedia *)(uintptr_t)media_phys;
    S1WorkBufs *wb = (S1WorkBufs *)s1_alloc(sizeof(S1WorkBufs));
    if (!wb) {
        return stage1_fail("OOM", 1);
    }
    for (int i = 0; i < 128; i++) {
        wb->ma[i] = bm->mirror_a[i];
        wb->mb[i] = bm->mirror_b[i];
    }
    if (s1_stage_buffers(wb->manifest_buf, 16384, wb->chunk_buf, 65536) != 1) {
        return stage1_fail("STAGE_CRC_FAIL", 1);
    }
    int64_t mirror = s1_aosc_select(wb->ma, 128, wb->mb, 128);
    if (mirror <= 0) {
        return stage1_fail(mirror < 0 ? "CONFLICT mirror=0" : "RECOVERY mirror=0", 1);
    }
    const uint8_t *win = (mirror == 1) ? wb->ma : wb->mb;
    int64_t choice = s1_guest_prep_choice(win, 128, wb->choice_args, 88, (int64_t)bm->force_recovery);
    if (choice < 0 || choice > 3) {
        return stage1_fail("HALT", 1);
    }

    /* Phase 0: Verify CTR-BOOT (0x01400001) via TPM2_NV_ReadPublic and read 64-bit floor via TPM2_NV_Read. */
    uint64_t tst[4] = { 0ULL, 0ULL, 0ULL, 0ULL };
    uint64_t tout[9] = {0};
    if (run_tpm_phase(wb, tst, (uint8_t *)tout) != 0) {
        return -1;
    }
    if (s1_guest_admit_release((const uint8_t *)bm->release_admit_args, 144,
                               wb->admit_args, 144, (int64_t)tout[8]) != 1) {
        return stage1_fail("DENY_ROLLBACK", 1);
    }

    uint8_t m5_mut[128];
    int64_t m5_rc = s1_guest_m5_dispatch((const uint8_t *)bm, (int64_t)sizeof(*bm), win, 128, m5_mut, 128);
    if (m5_rc < 0 || (bm->m5_test_mode == 1u && choice != 2)) {
        const char *m5_msg = (m5_rc == -1) ? "M5_ROLL_NEG_FAIL" :
                             (m5_rc == -2) ? "M5_ROLL_CUT_FAIL" :
                             (m5_rc == -3) ? "M5_ROLL_DONE_FAIL" : "M5_REC_FAIL";
        return stage1_fail(m5_msg, 1);
    }
    uint64_t m5_tag = (uint64_t)m5_rc;

    /* Phase 1: Live TCG libtpms TPM 2.0 CRB MMIO: GetRandom(32) + immediate retire, PCR_Read(12), PCR_Extend(12). */
    if (run_tpm_phase(wb, tst, (uint8_t *)tout) != 0) {
        return -1;
    }

    /* Poison 64 KiB Stage-1 secret-salt scratch pages & retire TPM CRB MMIO data buffer. */
    (void)s1_poison_salt((uint8_t *)(uintptr_t)S1_SALT_SCRATCH, (int64_t)S1_SALT_LEN);
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL) {
        return stage1_fail("CRB_RETIRE_FAIL", 0);
    }

    /* Build & verify Appendix B.13 Secret Page, BootHandoff, and SPINE-9 (m) scrub allowlist. */
    uint8_t *sp = (uint8_t *)(uintptr_t)ALLOW_SECRET_PAGE;
    uint8_t *h = (uint8_t *)(uintptr_t)ALLOW_HANDOFF;
    for (int i = 0; i < 256; i++) {
        h[i] = 0u;
    }
    int64_t sp_len = s1_guest_build_secret_page(sp, 4096, (const uint8_t *)tout, 32, (int64_t)bm->tamper_dup_secret);
    uint64_t hmeta[8] = {
        (uint64_t)choice, (uint64_t)bm->mode, bm->boot_count, (uint64_t)(uintptr_t)kernel_entry,
        (uint64_t)mirror, m5_tag, (uint64_t)bm->tamper_handoff, (uint64_t)bm->m5_test_mode
    };
    int64_t ho_rc = s1_guest_build_handoff(h, 80, wb->allow_tbl, 80, (const uint8_t *)hmeta, sizeof(hmeta));
    if (ho_rc == -1) {
        return stage1_fail("M5_BAD_MODE_CHOICE_ACCEPTED", 1);
    }
    if (ho_rc == -2) {
        return stage1_fail("ALLOWLIST_OVERLAP", 0);
    }
    if (ho_rc != 0 || sp_len < 40 || s1_secret_page_b13_check(sp, sp_len) != 1) {
        return stage1_fail("HANDOFF_INVALID", 0);
    }

    /* Sample honest peak working memory & scrub ALL writable Stage-1 RAM before entering kernel. */
    uint64_t base_used = ((uint64_t)(uintptr_t)__data_end - (uint64_t)(uintptr_t)__data_start) +
                         ((uint64_t)(uintptr_t)__bss_end - (uint64_t)(uintptr_t)__bss_start) +
                         S1_SALT_LEN + g_arena_st[1];
    if (s1_sample_peak_mem((const uint8_t *)(uintptr_t)S1_STACK_BOTTOM,
                           (int64_t)(S1_STACK_TOP - S1_STACK_BOTTOM), h, 80, (int64_t)base_used) != 1) {
        return stage1_fail("OVER_BUDGET", 0);
    }
    stage1_scrub_and_enter((uint64_t)(uintptr_t)kernel_entry, ALLOW_HANDOFF, ALLOW_SECRET_PAGE,
                           S1_SCRUB_BASE, S1_SCRUB_LEN, ALLOW_KERNEL_SP);
}

void stage1_main(uint64_t media_phys) {
    (void)stage1_run(media_phys);
}
