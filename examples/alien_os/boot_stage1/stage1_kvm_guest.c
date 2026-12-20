/* examples/alien_os/boot_stage1/stage1_kvm_guest.c
 * Thin bare-metal x86-64 Stage 1 verified boot guest for /dev/kvm (-mno-sse -mno-sse2 -mno-mmx):
 *   - Pure protocol, TPM 2.0 command/response framing, AOSC/Root-3/Root-6 policy, M5c K8/K9
 *     self-tests, and B.13 handoff/secret-page encoding live in freestanding Typed Alien-S leaves
 *     (examples/alien_os/boot_stage1/stage1_kvm_leaves.aln, verified with --strict-unpriv).
 *   - C retains only COM1 serial I/O, CRB MMIO exchange, arena/stack watermark, scrub & kernel_entry.
 */
#include <stdint.h>
#include <stddef.h>

/* Compiled freestanding Typed Alien-S leaves (examples/alien_os/boot_stage1/stage1_kvm_leaves.aln) */
extern int64_t s1_aosc_select(const uint8_t *ma, int64_t ma_len, const uint8_t *mb, int64_t mb_len);
extern int64_t s1_secret_page_b13_check(const uint8_t *buf, int64_t buf_len);
extern int64_t s1_be32_at(const uint8_t *buf, int64_t buf_len, int64_t off);
extern int64_t s1_tpm_build_cmd(uint8_t *cmd, int64_t cmd_len, int64_t kind);
extern int64_t s1_tpm_check_nv_pub(const uint8_t *rsp, int64_t rsp_len, int64_t rlen);
extern int64_t s1_tpm_parse_nv_read(const uint8_t *rsp, int64_t rsp_len, int64_t rlen);
extern int64_t s1_tpm_parse_rng_pcr(const uint8_t *rsp, int64_t rsp_len, int64_t rlen,
                                    uint8_t *buf32, int64_t b32_len, int64_t mode);
extern int64_t s1_stage_buffers(uint8_t *manifest, int64_t mlen, uint8_t *chunk, int64_t clen);
extern int64_t s1_guest_prep_choice(const uint8_t *win, int64_t wlen,
                                    uint8_t *cargs, int64_t clen, int64_t force_rec);
extern int64_t s1_guest_admit_release(const uint8_t *src, int64_t slen,
                                      uint8_t *dst, int64_t dlen, int64_t nv_floor);
extern int64_t s1_guest_m5_k8_check(const uint8_t *win, int64_t wlen,
                                    const uint8_t *reb, int64_t rlen, uint8_t *mut, int64_t mlen);
extern int64_t s1_guest_m5_k9_check(void);
extern int64_t s1_guest_build_secret_page(uint8_t *sp, int64_t splen,
                                          const uint8_t *rng32, int64_t rlen, int64_t tamper_dup);
extern int64_t s1_guest_build_handoff(uint8_t *h, int64_t hlen, uint8_t *atbl, int64_t alen,
                                      const uint8_t *meta, int64_t mlen);
extern int64_t s1_kernel_audit_handoff(const uint8_t *h, int64_t hlen, const uint8_t *sp, int64_t splen,
                                       uint8_t *out, int64_t olen);
extern int64_t s1_sample_peak_mem(const uint8_t *stk, int64_t slen, uint8_t *h, int64_t hlen, int64_t base_used);
extern int64_t s1_arena_bump(uint8_t *arena, int64_t alen, uint8_t *st, int64_t stlen, int64_t n);

/* Assembly primitives (examples/alien_os/boot_stage1/stage1_kvm_entry.S) */
extern uint64_t tpm_retire_buffers(uint64_t crb_data_phys, uint64_t len);
extern void stage1_scrub_and_enter(uint64_t kernel_entry, uint64_t handoff_phys, uint64_t secret_phys,
                                   uint64_t scrub_base, uint64_t scrub_len, uint64_t kernel_sp)
    __attribute__((noreturn));

extern uint8_t __data_start[], __data_end[], __bss_start[], __bss_end[];

/* Memory map constants (matching stage1_kvm_guest.ld and stage1_kvm_leaves.aln) */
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

/* TPM 2.0 CRB MMIO registers (TCG PC Client PTP @ 0xFED40000) */
#define CRB_BASE          0xFED40000ULL
#define CRB_CTRL_STS      (CRB_BASE + 0x44ULL)
#define CRB_CTRL_START    (CRB_BASE + 0x4CULL)
#define CRB_DATA_BUF      (CRB_BASE + 0x80ULL)
#define CRB_DATA_LEN      3968ULL

/* VMM boot media layout at 0x200000 (untrusted media; Stage 1 enforces TPM CTR-BOOT NV floor) */
typedef struct {
    uint8_t  mirror_a[128];
    uint8_t  mirror_b[128];
    int64_t  release_admit_args[18];  /* floor_svn slot overwritten with live TPM NV floor */
    uint64_t boot_count;
    uint32_t mode;
    uint32_t force_recovery;
    uint32_t tamper_handoff;
    uint32_t tamper_dup_secret;
    uint32_t m5_test_mode;
    uint8_t  m5_reimage_b[128];
    uint32_t reserved_ignored;        /* Untrusted/ignored so hostile media cannot disable TPM floor */
} BootMedia;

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
    while (*s) outb(0x3F8, (uint8_t)*s++);
}

/* Kernel-section duplicates of COM1 helpers so .kernel never relies on scrubbed Stage-1 data */
__attribute__((section(".kernel")))
static void k_puts(const char *s) {
    while (*s) outb(0x3F8, (uint8_t)*s++);
}
__attribute__((section(".kernel")))
static void k_put_u64(uint64_t v) {
    char buf[24];
    int n = 0;
    if (v == 0) { outb(0x3F8, '0'); return; }
    while (v > 0) { buf[n++] = (char)('0' + (v % 10)); v /= 10; }
    while (n > 0) outb(0x3F8, (uint8_t)buf[--n]);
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
static int crb_xchg(const uint8_t *cmd, uint32_t clen, uint8_t *rsp, uint32_t rcap, uint32_t *out_rlen) {
    if (clen < 10 || clen > CRB_DATA_LEN) return -1;
    volatile uint8_t *buf = (volatile uint8_t *)(uintptr_t)CRB_DATA_BUF;
    volatile uint32_t *start = (volatile uint32_t *)(uintptr_t)CRB_CTRL_START;
    volatile uint32_t *sts = (volatile uint32_t *)(uintptr_t)CRB_CTRL_STS;
    for (uint32_t i = 0; i < clen; i++) buf[i] = cmd[i];
    __asm__ volatile("mfence" ::: "memory");
    *start = 1u;
    if (*start != 0u || (*sts & 1u) != 0u) return -2;
    uint8_t hdr[10];
    for (int i = 0; i < 10; i++) hdr[i] = buf[i];
    uint32_t rlen = (uint32_t)s1_be32_at(hdr, 10, 2);
    uint32_t rc = (uint32_t)s1_be32_at(hdr, 10, 6);
    if (rlen < 10 || rlen > rcap || rlen > CRB_DATA_LEN) return -3;
    for (uint32_t i = 0; i < rlen; i++) rsp[i] = buf[i];
    *out_rlen = rlen;
    return rc == 0u ? 0 : (int)rc;
}

static int crb_run_kind(uint8_t *cmd, uint8_t *rsp, int64_t kind, uint32_t *out_rlen) {
    int64_t clen = s1_tpm_build_cmd(cmd, 512, kind);
    return (clen > 0) ? crb_xchg(cmd, (uint32_t)clen, rsp, 512u, out_rlen) : -1;
}

static int stage1_fail(const char *msg, int retire_crb) {
    if (retire_crb) {
        (void)tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN);
    }
    serial_puts(msg);
    return -1;
}

/* Paint low untouched Stage-1 stack bytes with 0xA5 to measure real x86-64 stack high-water mark */
static void paint_stack_guard(void) {
    uint64_t rsp = 0;
    __asm__ volatile("mov %%rsp, %0" : "=r"(rsp));
    volatile uint8_t *p = (volatile uint8_t *)(uintptr_t)S1_STACK_BOTTOM;
    uint64_t end = (rsp > S1_STACK_BOTTOM + 256ULL) ? (rsp - 256ULL) : S1_STACK_BOTTOM;
    for (uint64_t a = S1_STACK_BOTTOM; a < end; a++) p[a - S1_STACK_BOTTOM] = 0xA5u;
}

/* Verified Kernel Entry (.kernel.entry pinned at 0x100000): runs strictly AFTER stage1_scrub_and_enter! */
__attribute__((section(".kernel.entry"), noreturn))
void kernel_entry(uint64_t handoff_phys, uint64_t secret_phys) {
    /* Emit kernel-entry marker immediately so negative tests prove kernel_entry was never reached */
    k_puts("KERNEL_ENTERED=1 ");
    /* 1. Verify every qword in [S1_SCRUB_BASE, S1_SCRUB_BASE + S1_SCRUB_LEN) (.data/.bss/salt/arena/stack) is 0 */
    const volatile uint64_t *sc = (const volatile uint64_t *)(uintptr_t)S1_SCRUB_BASE;
    uint64_t scrub_ok = 1;
    for (uint64_t i = 0; i < S1_SCRUB_LEN / 8ULL; i++) {
        if (sc[i] != 0ULL) { scrub_ok = 0; break; }
    }
    /* 2. Verify every qword in TPM CRB MMIO buffer 0xFED40080..0xFED40FFF is 0 (SPINE-9 n) */
    const volatile uint64_t *crb = (const volatile uint64_t *)(uintptr_t)CRB_DATA_BUF;
    uint64_t crb_retired = 1;
    for (uint64_t i = 0; i < CRB_DATA_LEN / 8ULL; i++) {
        if (crb[i] != 0ULL) { crb_retired = 0; break; }
    }
    /* 3. Verify canonical Appendix B.13 BootHandoff & Secret Page via compiled Alien leaves */
    uint64_t f[7] = { scrub_ok | (crb_retired << 1), 0, 0, 0, 0, 0, 0 };
    int64_t all_ok = s1_kernel_audit_handoff((const uint8_t *)(uintptr_t)handoff_phys, 80,
                                             (const uint8_t *)(uintptr_t)secret_phys, 40,
                                             (uint8_t *)f, sizeof(f));
    k_puts(all_ok ? "BPK_KVM_STAGE1 status=OK mirror=" : "BPK_KVM_STAGE1 status=FAIL mirror=");
    k_put_u64(f[1]);
    k_puts(" choice=");
    k_put_u64(f[2]);
    k_puts(" peak_mem=");
    k_put_u64(f[3]);
    k_puts(" pcr12_closed=");
    k_put_u64(f[4]);
    k_puts(" crb_retired=");
    k_put_u64(crb_retired);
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

/* Verify CTR-BOOT (0x01400001) via TPM2_NV_ReadPublic and read 64-bit floor via TPM2_NV_Read over CRB MMIO. */
static int64_t guest_read_tpm_nv_floor(uint8_t *tpm_cmd, uint8_t *tpm_rsp) {
    uint32_t prlen = 0, nv_rlen = 0;
    int prc = crb_run_kind(tpm_cmd, tpm_rsp, 1, &prlen);
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL || prc != 0 ||
        s1_tpm_check_nv_pub(tpm_rsp, 512, (int64_t)prlen) != 1) return -1;
    int nv_rc = crb_run_kind(tpm_cmd, tpm_rsp, 2, &nv_rlen);
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL || nv_rc != 0) return -1;
    return s1_tpm_parse_nv_read(tpm_rsp, 512, (int64_t)nv_rlen);
}

static int stage1_run(uint64_t media_phys) {
    paint_stack_guard();
    const BootMedia *bm = (const BootMedia *)(uintptr_t)media_phys;

    uint8_t *ma = s1_alloc(128);
    uint8_t *mb = s1_alloc(128);
    uint8_t *tpm_cmd = s1_alloc(512);
    uint8_t *tpm_rsp = s1_alloc(512);
    uint8_t *choice_args = s1_alloc(88);
    uint8_t *admit_args = s1_alloc(144);
    uint8_t *allow_tbl = s1_alloc(80);
    uint8_t *chunk_buf = s1_alloc(65536);
    uint8_t *manifest_buf = s1_alloc(16384);
    if (!ma || !mb || !tpm_cmd || !tpm_rsp || !choice_args || !admit_args || !allow_tbl || !chunk_buf || !manifest_buf) {
        return stage1_fail("BPK_KVM_STAGE1 status=OOM\n", 1);
    }
    for (int i = 0; i < 128; i++) {
        ma[i] = bm->mirror_a[i];
        mb[i] = bm->mirror_b[i];
    }
    if (s1_stage_buffers(manifest_buf, 16384, chunk_buf, 65536) != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=STAGE_CRC_FAIL\n", 1);
    }

    int64_t mirror = s1_aosc_select(ma, 128, mb, 128);
    if (mirror < 0) {
        return stage1_fail("BPK_KVM_STAGE1 status=CONFLICT mirror=0\n", 1);
    }
    if (mirror == 0) {
        return stage1_fail("BPK_KVM_STAGE1 status=RECOVERY mirror=0\n", 1);
    }
    const uint8_t *win = (mirror == 1) ? ma : mb;

    int64_t choice = s1_guest_prep_choice(win, 128, choice_args, 88, (int64_t)bm->force_recovery);
    if (choice < 0 || choice > 3) {
        return stage1_fail("BPK_KVM_STAGE1 status=HALT\n", 1);
    }

    int64_t nv_floor = guest_read_tpm_nv_floor(tpm_cmd, tpm_rsp);
    if (nv_floor < 0) {
        return stage1_fail("BPK_KVM_STAGE1 status=NV_READ_FAIL\n", 1);
    }
    if (s1_guest_admit_release((const uint8_t *)bm->release_admit_args, 144, admit_args, 144, nv_floor) != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=DENY_ROLLBACK\n", 1);
    }

    uint64_t m5_done_tag = 0ULL;
    if (bm->m5_test_mode == 1u) {
        uint8_t *reb = s1_alloc(128);
        uint8_t *mut = s1_alloc(128);
        if (!reb || !mut) {
            return stage1_fail("BPK_KVM_STAGE1 status=OOM\n", 1);
        }
        for (int i = 0; i < 128; i++) {
            reb[i] = bm->m5_reimage_b[i];
        }
        if (choice != 2 || s1_guest_m5_k8_check(win, 128, reb, 128, mut, 128) != 1) {
            return stage1_fail("BPK_KVM_STAGE1 status=M5_REC_FAIL\n", 1);
        }
        m5_done_tag = 1ULL;
    } else if (bm->m5_test_mode == 2u) {
        int64_t k9 = s1_guest_m5_k9_check();
        if (k9 != 0) {
            return stage1_fail(k9 == -1 ? "BPK_KVM_STAGE1 status=M5_ROLL_NEG_FAIL\n" :
                               k9 == -2 ? "BPK_KVM_STAGE1 status=M5_ROLL_CUT_FAIL\n" :
                                          "BPK_KVM_STAGE1 status=M5_ROLL_DONE_FAIL\n", 1);
        }
        m5_done_tag = 2ULL;
    }

    /* Live TCG libtpms TPM 2.0 CRB MMIO: GetRandom(32) + immediate retire, PCR_Read(12), PCR_Extend(12) */
    uint32_t rlen = 0;
    uint8_t rng32[32];
    uint8_t pcr12_before[32];
    if (crb_run_kind(tpm_cmd, tpm_rsp, 3, &rlen) != 0 || rlen < 44u) {
        return stage1_fail("BPK_KVM_STAGE1 status=TPM_RNG_FAIL\n", 1);
    }
    /* SPINE-9 (n): immediately retire CRB data buffer after secret-bearing GetRandom response! */
    int64_t rng_ok = s1_tpm_parse_rng_pcr(tpm_rsp, 512, (int64_t)rlen, rng32, 32, 1);
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL || rng_ok != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=TPM_RNG_ZERO\n", 1);
    }
    if (crb_run_kind(tpm_cmd, tpm_rsp, 4, &rlen) != 0 ||
        s1_tpm_parse_rng_pcr(tpm_rsp, 512, (int64_t)rlen, pcr12_before, 32, 2) != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=TPM_PCR_READ_FAIL\n", 1);
    }
    if (crb_run_kind(tpm_cmd, tpm_rsp, 5, &rlen) != 0) {
        return stage1_fail("BPK_KVM_STAGE1 status=TPM_PCR12_CLOSE_FAIL\n", 1);
    }
    if (crb_run_kind(tpm_cmd, tpm_rsp, 4, &rlen) != 0 || rlen < 62u) {
        return stage1_fail("BPK_KVM_STAGE1 status=TPM_PCR_VERIFY_FAIL\n", 1);
    }
    if (s1_tpm_parse_rng_pcr(tpm_rsp, 512, (int64_t)rlen, pcr12_before, 32, 3) != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=PCR12_NOT_CLOSED\n", 1);
    }

    /* Poison 64 KiB Stage-1 secret-salt scratch pages & retire TPM CRB MMIO data buffer */
    volatile uint64_t *salt_pg = (volatile uint64_t *)(uintptr_t)S1_SALT_SCRATCH;
    for (uint64_t i = 0; i < S1_SALT_LEN / 8ULL; i++) {
        salt_pg[i] = 0xDEADBEEFCAFEBABEULL;
    }
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL) {
        return stage1_fail("BPK_KVM_STAGE1 status=CRB_RETIRE_FAIL\n", 0);
    }

    /* Build & verify Appendix B.13 Secret Page, BootHandoff, and SPINE-9 (m) scrub allowlist */
    uint8_t *sp = (uint8_t *)(uintptr_t)ALLOW_SECRET_PAGE;
    uint8_t *h = (uint8_t *)(uintptr_t)ALLOW_HANDOFF;
    for (int i = 0; i < 256; i++) {
        h[i] = 0u;
    }
    int64_t sp_len = s1_guest_build_secret_page(sp, 4096, rng32, 32, (int64_t)bm->tamper_dup_secret);
    uint64_t hmeta[8] = {
        (uint64_t)choice, (uint64_t)bm->mode, bm->boot_count, (uint64_t)(uintptr_t)kernel_entry,
        (uint64_t)mirror, m5_done_tag, (uint64_t)bm->tamper_handoff, (uint64_t)bm->m5_test_mode
    };
    int64_t ho_rc = s1_guest_build_handoff(h, 80, allow_tbl, 80, (const uint8_t *)hmeta, sizeof(hmeta));
    if (ho_rc == -1) {
        return stage1_fail("BPK_KVM_STAGE1 status=M5_BAD_MODE_CHOICE_ACCEPTED\n", 1);
    }
    if (ho_rc == -2) {
        return stage1_fail("BPK_KVM_STAGE1 status=ALLOWLIST_OVERLAP\n", 0);
    }
    if (ho_rc != 0 || sp_len < 40 || s1_secret_page_b13_check(sp, sp_len) != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=HANDOFF_INVALID\n", 0);
    }

    /* Sample honest peak working memory & scrub ALL writable Stage-1 RAM [0x50000, 0x90000) */
    uint64_t base_used = ((uint64_t)(uintptr_t)__data_end - (uint64_t)(uintptr_t)__data_start) +
                         ((uint64_t)(uintptr_t)__bss_end - (uint64_t)(uintptr_t)__bss_start) +
                         S1_SALT_LEN + g_arena_st[1];
    if (s1_sample_peak_mem((const uint8_t *)(uintptr_t)S1_STACK_BOTTOM,
                           (int64_t)(S1_STACK_TOP - S1_STACK_BOTTOM), h, 80, (int64_t)base_used) != 1) {
        return stage1_fail("BPK_KVM_STAGE1 status=OVER_BUDGET\n", 0);
    }
    stage1_scrub_and_enter((uint64_t)(uintptr_t)kernel_entry, ALLOW_HANDOFF, ALLOW_SECRET_PAGE,
                           S1_SCRUB_BASE, S1_SCRUB_LEN, ALLOW_KERNEL_SP);
}

void stage1_main(uint64_t media_phys) {
    (void)stage1_run(media_phys);
}
