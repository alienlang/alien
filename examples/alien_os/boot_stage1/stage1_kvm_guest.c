/* examples/alien_os/boot_stage1/stage1_kvm_guest.c
 * Bare-metal x86-64 Stage 1 verified boot fixture guest for /dev/kvm (compiled with -mno-sse -mno-sse2 -mno-mmx):
 *   - Calls compiled freestanding Typed Alien-S leaves (stage1_kvm_leaves.aln, verified by alien-ir-verify --strict-unpriv)
 *   - Talks to live TCG libtpms TPM 2.0 over CRB MMIO at 0xFED40000 (GetRandom(32), PCR_Read(12), PCR_Extend(12))
 *   - Retires TPM CRB MMIO data buffer (SPINE-9 n) immediately after secret-bearing GetRandom, on error paths, & pre-handoff
 *   - Measures honest fixture peak working memory (.data + .bss + 64 KiB secret-salt scratch + bump arena + stack watermark)
 *   - Emits canonical Appendix B.13 BootHandoff header (u32 version=1 || u32 total_len) & B.13 Secret Page (u32 count || kind || 32B)
 *   - Poisons 64 KiB secret-salt scratch (0x51000..0x60FFF), then scrubs ALL Stage-1 writable RAM [0x50000, 0x90000) (.data/.bss/scratch/arena/stack)
 *   - Verified kernel_entry (.kernel.entry @ 0x100000) audits scrub_ok, crb_retired, handoff_ok & emits status=OK ONLY if ALL pass!
 */
#include <stdint.h>
#include <stddef.h>

/* Compiled freestanding Typed Alien-S leaves (examples/alien_os/boot_stage1/stage1_kvm_leaves.aln) */
extern int64_t s1_crc32c(const uint8_t *buf, int64_t buf_len, int64_t blen);
extern int64_t s1_aosc_valid(const uint8_t *buf, int64_t buf_len);
extern int64_t s1_aosc_select(const uint8_t *ma, int64_t ma_len, const uint8_t *mb, int64_t mb_len);
extern int64_t s1_ba_slot_bootable(int64_t st, int64_t tr, int64_t ok);
extern int64_t s1_ba_slot_choice(const uint8_t *args, int64_t args_len);
extern int64_t s1_ba_release_admit(const uint8_t *args, int64_t args_len);
extern int64_t s1_handoff_b13_check(const uint8_t *buf, int64_t buf_len);
extern int64_t s1_secret_page_b13_check(const uint8_t *buf, int64_t buf_len);
extern int64_t s1_scrub_allowlist_ok(const uint8_t *tbl, int64_t tbl_len);
extern int64_t s1_m5_recovery_bcb_reset_ok(const uint8_t *buf, int64_t buf_len, int64_t mode, int64_t target);
extern int64_t s1_m5_aospv2_rollover_step(int64_t ver, int64_t cur_gen, int64_t pend_gen, int64_t done_mask, int64_t idx);

/* Assembly primitives (examples/alien_os/boot_stage1/stage1_kvm_entry.S) */
extern uint64_t tpm_retire_buffers(uint64_t crb_data_phys, uint64_t len);
extern void stage1_scrub_and_enter(uint64_t kernel_entry, uint64_t handoff_phys, uint64_t secret_phys,
                                   uint64_t scrub_base, uint64_t scrub_len, uint64_t kernel_sp)
    __attribute__((noreturn));

extern uint8_t __data_start[], __data_end[], __bss_start[], __bss_end[];

/* Memory map constants (matching stage1_kvm_guest.ld) */
#define S1_SCRUB_BASE     0x050000ULL /* Includes .data/.bss + salt scratch + bump arena + Stage-1 stack */
#define S1_SCRUB_LEN      0x040000ULL /* 256 KiB total writable Stage-1 RAM */
#define S1_SALT_SCRATCH   0x051000ULL /* 64 KiB poisoned secret-salt scratch */
#define S1_SALT_LEN       0x010000ULL
#define S1_ARENA_BASE     0x061000ULL /* 128 KiB instrumented bump arena */
#define S1_ARENA_LIMIT    0x081000ULL
#define S1_STACK_BOTTOM   0x081000ULL /* 56 KiB Stage-1 stack */
#define S1_STACK_TOP      0x08F000ULL

#define ALLOW_KERNEL_BASE 0x100000ULL
#define ALLOW_KERNEL_LEN  0x080000ULL
#define ALLOW_KERNEL_SP   0x17F000ULL
#define ALLOW_HANDOFF     0x180000ULL
#define ALLOW_SECRET_PAGE 0x181000ULL
#define ALLOW_INIT_BASE   0x182000ULL
#define ALLOW_INIT_LEN    0x00E000ULL

/* TPM 2.0 CRB MMIO registers (TCG PC Client PTP @ 0xFED40000) */
#define CRB_BASE          0xFED40000ULL
#define CRB_CTRL_STS      (CRB_BASE + 0x44ULL)
#define CRB_CTRL_START    (CRB_BASE + 0x4CULL)
#define CRB_DATA_BUF      (CRB_BASE + 0x80ULL)
#define CRB_DATA_LEN      3968ULL

/* VMM boot media layout at 0x200000 */
typedef struct {
    uint8_t  mirror_a[128];
    uint8_t  mirror_b[128];
    int64_t  release_admit_args[18]; /* 144 B packed for s1_ba_release_admit */
    uint64_t boot_count;
    uint32_t mode;                   /* 1=VENDOR, 2=SELF-HOSTED, 3=RECOVERY */
    uint32_t force_recovery;
    uint32_t tamper_handoff;
    uint32_t tamper_dup_secret;
    uint32_t m5_test_mode;           /* 0=normal, 1=K8 M5c recovery BCB-RESET, 2=K9 M5c AOSPV2 rollover */
    uint8_t  m5_reimage_b[128];      /* K8 Slot-B re-image AOSC fixture (flags=4, active=1, Slot B PENDING tries=1) */
    uint32_t reserved_ignored;       /* Untrusted/ignored: Stage 1 unconditionally enforces TPM CTR-BOOT NV floor */
} BootMedia;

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
static uint64_t g_arena_cur = S1_ARENA_BASE;
static uint64_t g_arena_peak = 0;

static uint8_t *s1_alloc(uint64_t n) {
    n = (n + 15ULL) & ~15ULL;
    if (g_arena_cur + n > S1_ARENA_LIMIT) return NULL;
    uint8_t *p = (uint8_t *)(uintptr_t)g_arena_cur;
    g_arena_cur += n;
    uint64_t used = g_arena_cur - S1_ARENA_BASE;
    if (used > g_arena_peak) g_arena_peak = used;
    for (uint64_t i = 0; i < n; i++) p[i] = 0;
    return p;
}

static void wr_le32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFu); p[1] = (uint8_t)((v >> 8) & 0xFFu);
    p[2] = (uint8_t)((v >> 16) & 0xFFu); p[3] = (uint8_t)((v >> 24) & 0xFFu);
}
static void wr_le64(uint8_t *p, uint64_t v) {
    wr_le32(p, (uint32_t)(v & 0xFFFFFFFFULL));
    wr_le32(p + 4, (uint32_t)(v >> 32));
}
static uint32_t rd_le32(const uint8_t *p) {
    return (uint32_t)p[0] | ((uint32_t)p[1] << 8) | ((uint32_t)p[2] << 16) | ((uint32_t)p[3] << 24);
}
static uint64_t rd_le64(const uint8_t *p) {
    return (uint64_t)rd_le32(p) | ((uint64_t)rd_le32(p + 4) << 32);
}
static uint32_t rd_be32(const uint8_t *p) {
    return ((uint32_t)p[0] << 24) | ((uint32_t)p[1] << 16) | ((uint32_t)p[2] << 8) | (uint32_t)p[3];
}
static void wr_be16(uint8_t *p, uint16_t v) { p[0] = (uint8_t)(v >> 8); p[1] = (uint8_t)(v & 0xFFu); }
static void wr_be32(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v >> 24); p[1] = (uint8_t)((v >> 16) & 0xFFu);
    p[2] = (uint8_t)((v >> 8) & 0xFFu); p[3] = (uint8_t)(v & 0xFFu);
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
    uint32_t rlen = rd_be32(hdr + 2);
    uint32_t rc = rd_be32(hdr + 6);
    if (rlen < 10 || rlen > rcap || rlen > CRB_DATA_LEN) return -3;
    for (uint32_t i = 0; i < rlen; i++) rsp[i] = buf[i];
    *out_rlen = rlen;
    return rc == 0u ? 0 : (int)rc;
}

static void fail_retire_and_report(const char *msg) {
    (void)tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN);
    serial_puts(msg);
}

/* Paint low untouched Stage-1 stack bytes with 0xA5 to measure real x86-64 stack high-water mark */
static void paint_stack_guard(void) {
    uint64_t rsp = 0;
    __asm__ volatile("mov %%rsp, %0" : "=r"(rsp));
    volatile uint8_t *p = (volatile uint8_t *)(uintptr_t)S1_STACK_BOTTOM;
    uint64_t end = (rsp > S1_STACK_BOTTOM + 256ULL) ? (rsp - 256ULL) : S1_STACK_BOTTOM;
    for (uint64_t a = S1_STACK_BOTTOM; a < end; a++) p[a - S1_STACK_BOTTOM] = 0xA5u;
}
static uint64_t measure_stack_peak(void) {
    volatile uint8_t *p = (volatile uint8_t *)(uintptr_t)S1_STACK_BOTTOM;
    uint64_t limit = S1_STACK_TOP - S1_STACK_BOTTOM;
    for (uint64_t i = 0; i < limit; i++) {
        if (p[i] != 0xA5u) return S1_STACK_TOP - (S1_STACK_BOTTOM + i);
    }
    return 256ULL;
}

/* Verified Kernel Entry (.kernel.entry pinned at 0x100000): runs strictly AFTER stage1_scrub_and_enter! */
__attribute__((section(".kernel.entry"), noreturn))
void kernel_entry(uint64_t handoff_phys, uint64_t secret_phys) {
    /* Emit kernel-entry marker IMMEDIATELY upon entry so negative tests prove kernel_entry was never reached */
    k_puts("KERNEL_ENTERED=1 ");
    /* 1. Verify EVERY qword in [S1_SCRUB_BASE, S1_SCRUB_BASE + S1_SCRUB_LEN) (.data/.bss/salt/arena/stack) is 0x00! */
    const volatile uint64_t *sc = (const volatile uint64_t *)(uintptr_t)S1_SCRUB_BASE;
    uint64_t scrub_ok = 1;
    for (uint64_t i = 0; i < S1_SCRUB_LEN / 8ULL; i++) {
        if (sc[i] != 0ULL) { scrub_ok = 0; break; }
    }
    /* 2. Verify EVERY qword in TPM CRB MMIO buffer 0xFED40080..0xFED40FFF is 0x00! */
    const volatile uint64_t *crb = (const volatile uint64_t *)(uintptr_t)CRB_DATA_BUF;
    uint64_t crb_retired = 1;
    for (uint64_t i = 0; i < CRB_DATA_LEN / 8ULL; i++) {
        if (crb[i] != 0ULL) { crb_retired = 0; break; }
    }
    /* 3. Verify canonical Appendix B.13 BootHandoff & Appendix B.13 Secret Page via compiled Alien leaves! */
    const uint8_t *h = (const uint8_t *)(uintptr_t)handoff_phys;
    const uint8_t *sp = (const uint8_t *)(uintptr_t)secret_phys;
    uint32_t hlen = rd_le32(h + 4);
    int64_t hchk = (hlen == 80u) ? s1_handoff_b13_check(h, 80) : 0;
    int64_t schk = s1_secret_page_b13_check(sp, 40);
    uint64_t handoff_ok = (hchk == 1 && schk == 1) ? 1ULL : 0ULL;

    uint64_t choice = rd_le64(h + 8);
    uint64_t peak_mem = rd_le64(h + 48);
    uint64_t flags = rd_le64(h + 56);
    uint64_t mirror = rd_le64(h + 64);
    uint64_t m5_tag = rd_le64(h + 72);
    uint64_t pcr12_closed = (flags & 1ULL) ? 1ULL : 0ULL;
    uint64_t all_ok = (scrub_ok && crb_retired && handoff_ok && pcr12_closed && peak_mem >= 131072ULL && peak_mem <= 458752ULL);

    k_puts(all_ok ? "BPK_KVM_STAGE1 status=OK mirror=" : "BPK_KVM_STAGE1 status=FAIL mirror=");
    k_put_u64(mirror);
    k_puts(" choice=");
    k_put_u64(choice);
    k_puts(" peak_mem=");
    k_put_u64(peak_mem);
    k_puts(" pcr12_closed=");
    k_put_u64(pcr12_closed);
    k_puts(" crb_retired=");
    k_put_u64(crb_retired);
    k_puts(" scrub_ok=");
    k_put_u64(scrub_ok);
    k_puts(" handoff_ok=");
    k_put_u64(handoff_ok);
    if (m5_tag == 1ULL) k_puts(" m5_k8_ok=1");
    else if (m5_tag == 2ULL) k_puts(" m5_k9_ok=1");
    k_puts("\n");

    for (;;) __asm__ volatile("hlt");
}

/* Unconditionally verify CTR-BOOT (0x01400001) metadata via TPM2_NV_ReadPublic and read its 64-bit monotonic
 * floor via TPM2_NV_Read over CRB MMIO (0xFED40000), validating complete response framing & CRB retirement. */
static int guest_read_tpm_nv_floor(uint8_t *tpm_cmd, uint8_t *tpm_rsp, uint64_t *floor_out) {
    /* 1. TPM2_NV_ReadPublic(0x01400001): prove NV index is a written 8-byte TPM_NT_COUNTER before reading. */
    for (int i = 0; i < 14; i++) tpm_cmd[i] = 0;
    wr_be16(tpm_cmd + 0, 0x8001u);        /* TPM_ST_NO_SESSIONS */
    wr_be32(tpm_cmd + 2, 14u);
    wr_be32(tpm_cmd + 6, 0x00000169u);    /* TPM_CC_NV_ReadPublic */
    wr_be32(tpm_cmd + 10, 0x01400001u);   /* CTR-BOOT NV index */
    uint32_t prlen = 0;
    int prc = crb_xchg(tpm_cmd, 14u, tpm_rsp, 512u, &prlen);
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL) return -1;
    if (prc != 0 || prlen < 26u) return -1;
    uint16_t ptag = (uint16_t)(((uint16_t)tpm_rsp[0] << 8) | tpm_rsp[1]);
    uint32_t psize = rd_be32(tpm_rsp + 2);
    uint32_t pcode = rd_be32(tpm_rsp + 6);
    uint16_t pub_sz = (uint16_t)(((uint16_t)tpm_rsp[10] << 8) | tpm_rsp[11]);
    if (ptag != 0x8001u || psize != prlen || pcode != 0u || pub_sz < 14u || (uint32_t)pub_sz + 12u > prlen) return -1;
    uint32_t idx = rd_be32(tpm_rsp + 12);
    uint32_t attrs = rd_be32(tpm_rsp + 18);
    uint16_t pol_sz = (uint16_t)(((uint16_t)tpm_rsp[22] << 8) | tpm_rsp[23]);
    if (idx != 0x01400001u || (attrs & 0xF0u) != 0x10u || (attrs & (1u << 29)) == 0u) return -1;
    if ((uint32_t)pol_sz + 14u != (uint32_t)pub_sz) return -1;
    uint16_t data_sz = (uint16_t)(((uint16_t)tpm_rsp[24u + pol_sz] << 8) | tpm_rsp[25u + pol_sz]);
    if (data_sz != 8u) return -1;
    uint32_t name_off = 12u + (uint32_t)pub_sz;
    if (name_off + 2u > prlen) return -1;
    uint16_t name_sz = (uint16_t)(((uint16_t)tpm_rsp[name_off] << 8) | tpm_rsp[name_off + 1u]);
    if (name_sz < 2u || name_off + 2u + (uint32_t)name_sz != prlen) return -1;

    /* 2. TPM2_NV_Read(0x01400001, size=8, offset=0) under TPM_ST_SESSIONS PWAP auth; validate exact 29-byte frame. */
    for (int i = 0; i < 35; i++) tpm_cmd[i] = 0;
    wr_be16(tpm_cmd + 0, 0x8002u);        /* TPM_ST_SESSIONS */
    wr_be32(tpm_cmd + 2, 35u);
    wr_be32(tpm_cmd + 6, 0x0000014Eu);    /* TPM_CC_NV_Read */
    wr_be32(tpm_cmd + 10, 0x40000001u);   /* TPM_RH_OWNER */
    wr_be32(tpm_cmd + 14, 0x01400001u);   /* CTR-BOOT NV index */
    wr_be32(tpm_cmd + 18, 9u);            /* authSize */
    wr_be32(tpm_cmd + 22, 0x40000009u);   /* TPM_RS_PW */
    wr_be16(tpm_cmd + 31, 8u);            /* size = 8 */
    wr_be16(tpm_cmd + 33, 0u);            /* offset = 0 */
    uint32_t nv_rlen = 0;
    int nv_rc = crb_xchg(tpm_cmd, 35u, tpm_rsp, 512u, &nv_rlen);
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL) return -1;
    if (nv_rc != 0 || nv_rlen != 29u) return -1;
    uint16_t rtag = (uint16_t)(((uint16_t)tpm_rsp[0] << 8) | tpm_rsp[1]);
    uint32_t rsize = rd_be32(tpm_rsp + 2);
    uint32_t rcode = rd_be32(tpm_rsp + 6);
    uint32_t param_sz = rd_be32(tpm_rsp + 10);
    uint16_t buf_sz = (uint16_t)(((uint16_t)tpm_rsp[14] << 8) | tpm_rsp[15]);
    uint16_t tr_nonce = (uint16_t)(((uint16_t)tpm_rsp[24] << 8) | tpm_rsp[25]);
    uint16_t tr_hmac = (uint16_t)(((uint16_t)tpm_rsp[27] << 8) | tpm_rsp[28]);
    if (rtag != 0x8002u || rsize != 29u || rcode != 0u || param_sz != 10u || buf_sz != 8u ||
        tr_nonce != 0u || (tpm_rsp[26] & (uint8_t)~1u) != 0u || tr_hmac != 0u) return -1;
    uint64_t nv_floor = 0;
    for (int i = 0; i < 8; i++) nv_floor = (nv_floor << 8) | tpm_rsp[16 + i];
    if (nv_floor > 0x7FFFFFFFFFFFFFFFULL) return -1; /* reject > INT64_MAX to prevent signed wrap */
    *floor_out = nv_floor;
    return 0;
}

void stage1_main(uint64_t media_phys) {
    paint_stack_guard();
    const BootMedia *bm = (const BootMedia *)(uintptr_t)media_phys;

    /* Allocate Stage-1 working buffers from instrumented bump arena (incl. 64 KiB chunk + 16 KiB manifest staging) */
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
        fail_retire_and_report("BPK_KVM_STAGE1 status=OOM\n");
        return;
    }
    for (int i = 0; i < 128; i++) { ma[i] = bm->mirror_a[i]; mb[i] = bm->mirror_b[i]; }
    for (int i = 0; i < 16384; i++) manifest_buf[i] = (uint8_t)(i & 0xFF);
    for (int i = 0; i < 65536; i++) chunk_buf[i] = (uint8_t)((i * 131) & 0xFF);
    if (s1_crc32c(manifest_buf, 16384, 16384) < 0 || s1_crc32c(chunk_buf, 65536, 65536) < 0) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=STAGE_CRC_FAIL\n");
        return;
    }

    /* Step 1: Dual-mirror AOSC selection via compiled Alien Typed-S leaf s1_aosc_select */
    int64_t mirror = s1_aosc_select(ma, 128, mb, 128);
    if (mirror < 0) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=CONFLICT mirror=0\n");
        return;
    }
    if (mirror == 0) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=RECOVERY mirror=0\n");
        return;
    }
    const uint8_t *win = (mirror == 1) ? ma : mb;

    /* Step 2: Formal Root 6 slot choice via compiled Alien leaf s1_ba_slot_choice */
    int64_t cvals[11] = {
        (int64_t)bm->force_recovery, (int64_t)win[24],
        (int64_t)win[25], (int64_t)win[26], 1,
        (int64_t)win[27], (int64_t)win[28], 1,
        0, 1, 1
    };
    for (int i = 0; i < 11; i++) wr_le64(choice_args + i * 8, (uint64_t)cvals[i]);
    int64_t choice = s1_ba_slot_choice(choice_args, 88);
    if (choice < 0 || choice > 3) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=HALT\n");
        return;
    }

    /* Step 3: Formal Root 3 release admission via compiled Alien leaf s1_ba_release_admit.
     * Unconditionally verifies & reads CTR-BOOT (0x01400001) over CRB MMIO (0xFED40000), ignoring untrusted
     * BootMedia floor_svn and any reserved/flag fields so hostile media can never disable or lower the TPM floor. */
    for (int i = 0; i < 18; i++) wr_le64(admit_args + i * 8, (uint64_t)bm->release_admit_args[i]);
    uint64_t nv_floor = 0;
    if (guest_read_tpm_nv_floor(tpm_cmd, tpm_rsp, &nv_floor) != 0) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=NV_READ_FAIL\n");
        return;
    }
    wr_le64(admit_args + 10 * 8, nv_floor);
    if (s1_ba_release_admit(admit_args, 144) != 1) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=DENY_ROLLBACK\n");
        return;
    }

    /* Step 3b (Wave M7 K8/K9): Exercise compiled Typed Alien-S M5c leaves + strict negatives inside bare-metal Stage 1 */
    uint64_t m5_done_tag = 0ULL;
    if (bm->m5_test_mode == 1u) {
        /* K8: MODE-RECOVERY(3) BCB-RESET(flags=4) PENDING(1) tries=1 on BOTH Slot A (win) & Slot B (m5_reimage_b),
         * plus isolated single-field CRC-valid negatives (flags!=4, tries!=1, st!=1, mode!=3, wrong target, target>=2)! */
        uint8_t *reb = s1_alloc(128);
        uint8_t *mut = s1_alloc(128);
        if (!reb || !mut) { fail_retire_and_report("BPK_KVM_STAGE1 status=OOM\n"); return; }
        for (int i = 0; i < 128; i++) reb[i] = bm->m5_reimage_b[i];
        int single_neg_ok = 1;
        /* (a) Isolated flags=0 with PENDING tries=1 & valid CRC */
        for (int i = 0; i < 128; i++) mut[i] = win[i];
        mut[6] = 0u; mut[7] = 0u; wr_le32(mut + 124, (uint32_t)s1_crc32c(mut, 128, 124));
        if (s1_aosc_valid(mut, 128) != 0 || s1_m5_recovery_bcb_reset_ok(mut, 128, 3, 0) != 0) single_neg_ok = 0;
        /* (b) Isolated tries=2 with flags=4 PENDING & valid CRC */
        for (int i = 0; i < 128; i++) mut[i] = win[i];
        mut[26] = 2u; wr_le32(mut + 124, (uint32_t)s1_crc32c(mut, 128, 124));
        if (s1_aosc_valid(mut, 128) != 0 || s1_m5_recovery_bcb_reset_ok(mut, 128, 3, 0) != 0) single_neg_ok = 0;
        /* (c) Isolated state=2(GOOD) with flags=4 tries=1 & valid CRC */
        for (int i = 0; i < 128; i++) mut[i] = win[i];
        mut[25] = 2u; wr_le32(mut + 124, (uint32_t)s1_crc32c(mut, 128, 124));
        if (s1_aosc_valid(mut, 128) != 0 || s1_m5_recovery_bcb_reset_ok(mut, 128, 3, 0) != 0) single_neg_ok = 0;
        if (!single_neg_ok || choice != 2 ||
            s1_m5_recovery_bcb_reset_ok(win, 128, 3, 0) != 1 ||
            s1_m5_recovery_bcb_reset_ok(reb, 128, 3, 1) != 1 ||
            s1_m5_recovery_bcb_reset_ok(win, 128, 1, 0) != 0 ||
            s1_m5_recovery_bcb_reset_ok(win, 128, 3, 1) != 0 ||
            s1_m5_recovery_bcb_reset_ok(win, 128, 3, 2) != 0) {
            fail_retire_and_report("BPK_KVM_STAGE1 status=M5_REC_FAIL\n");
            return;
        }
        m5_done_tag = 1ULL;
    } else if (bm->m5_test_mode == 2u) {
        /* K9: Pure AOSPV2 rollover bitmap leaf: AOSPV1 -> -2, ALL 7 bounds guards -> -1 (incl. BA-MAX-ID & mask=-1),
         * sparse bit 13 -> exact 8192, idempotent repeat, & full 19-index convergence -> 524287 (0x7FFFF)! */
        if (s1_m5_aospv2_rollover_step(1, 1, 2, 0, 0) != -2 ||
            s1_m5_aospv2_rollover_step(2, 0, 1, 0, 0) != -1 ||
            s1_m5_aospv2_rollover_step(2, 4503599627370495LL, 4503599627370496LL, 0, 0) != -1 ||
            s1_m5_aospv2_rollover_step(2, 1, 3, 0, 0) != -1 ||
            s1_m5_aospv2_rollover_step(2, 1, 2, -1, 0) != -1 ||
            s1_m5_aospv2_rollover_step(2, 1, 2, 524288, 0) != -1 ||
            s1_m5_aospv2_rollover_step(2, 1, 2, 0, -1) != -1 ||
            s1_m5_aospv2_rollover_step(2, 1, 2, 0, 19) != -1 ||
            s1_m5_aospv2_rollover_step(2, 1, 2, 0, 13) != 8192) {
            fail_retire_and_report("BPK_KVM_STAGE1 status=M5_ROLL_NEG_FAIL\n");
            return;
        }
        int64_t mask = 0;
        for (int64_t k = 0; k < 9; k++) mask = s1_m5_aospv2_rollover_step(2, 1, 2, mask, k);
        int64_t dup_m = s1_m5_aospv2_rollover_step(2, 1, 2, mask, 8);
        if (dup_m != mask || mask != 511) {
            fail_retire_and_report("BPK_KVM_STAGE1 status=M5_ROLL_CUT_FAIL\n");
            return;
        }
        for (int64_t k = 9; k < 19; k++) mask = s1_m5_aospv2_rollover_step(2, 1, 2, mask, k);
        if (mask != 524287) {
            fail_retire_and_report("BPK_KVM_STAGE1 status=M5_ROLL_DONE_FAIL\n");
            return;
        }
        m5_done_tag = 2ULL;
    }

    /* Step 4: Live TCG libtpms TPM 2.0 CRB MMIO (0xFED40000): GetRandom(32) + immediate retire, PCR_Read(12), PCR_Extend(12) */
    uint32_t rlen = 0;
    wr_be16(tpm_cmd + 0, 0x8001u); wr_be32(tpm_cmd + 2, 12u); wr_be32(tpm_cmd + 6, 0x0000017Bu); wr_be16(tpm_cmd + 10, 32u);
    if (crb_xchg(tpm_cmd, 12u, tpm_rsp, 512u, &rlen) != 0 || rlen < 44u) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=TPM_RNG_FAIL\n");
        return;
    }
    uint8_t rng32[32];
    uint8_t rng_or = 0;
    for (int i = 0; i < 32; i++) { rng32[i] = tpm_rsp[12 + i]; rng_or |= rng32[i]; }
    /* SPINE-9 (n): immediately retire CRB data buffer after secret-bearing GetRandom response! */
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL || rng_or == 0u) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=TPM_RNG_ZERO\n");
        return;
    }

    /* TPM2_PCR_Read(SHA-256 PCR 12) */
    wr_be16(tpm_cmd + 0, 0x8001u); wr_be32(tpm_cmd + 2, 20u); wr_be32(tpm_cmd + 6, 0x0000017Eu);
    wr_be32(tpm_cmd + 10, 1u); wr_be16(tpm_cmd + 14, 0x000Bu); tpm_cmd[16] = 3u;
    tpm_cmd[17] = 0x00u; tpm_cmd[18] = 0x10u; tpm_cmd[19] = 0x00u;
    if (crb_xchg(tpm_cmd, 20u, tpm_rsp, 512u, &rlen) != 0 || rlen < 62u) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=TPM_PCR_READ_FAIL\n");
        return;
    }
    uint8_t pcr12_before[32];
    for (int i = 0; i < 32; i++) pcr12_before[i] = tpm_rsp[rlen - 32u + (uint32_t)i];

    /* TPM2_PCR_Extend(PCR 12, close digest) */
    wr_be16(tpm_cmd + 0, 0x8002u); wr_be32(tpm_cmd + 2, 65u); wr_be32(tpm_cmd + 6, 0x00000182u);
    wr_be32(tpm_cmd + 10, 12u); wr_be32(tpm_cmd + 14, 9u);
    wr_be32(tpm_cmd + 18, 0x40000009u); wr_be16(tpm_cmd + 22, 0u); tpm_cmd[24] = 0u; wr_be16(tpm_cmd + 25, 0u);
    wr_be32(tpm_cmd + 27, 1u); wr_be16(tpm_cmd + 31, 0x000Bu);
    for (int i = 0; i < 32; i++) tpm_cmd[33 + i] = (uint8_t)(0xA1u ^ (uint8_t)i);
    if (crb_xchg(tpm_cmd, 65u, tpm_rsp, 512u, &rlen) != 0) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=TPM_PCR12_CLOSE_FAIL\n");
        return;
    }

    /* Re-read PCR 12 and prove it changed from 0x00..00 -> closed */
    wr_be16(tpm_cmd + 0, 0x8001u); wr_be32(tpm_cmd + 2, 20u); wr_be32(tpm_cmd + 6, 0x0000017Eu);
    wr_be32(tpm_cmd + 10, 1u); wr_be16(tpm_cmd + 14, 0x000Bu); tpm_cmd[16] = 3u;
    tpm_cmd[17] = 0x00u; tpm_cmd[18] = 0x10u; tpm_cmd[19] = 0x00u;
    if (crb_xchg(tpm_cmd, 20u, tpm_rsp, 512u, &rlen) != 0 || rlen < 62u) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=TPM_PCR_VERIFY_FAIL\n");
        return;
    }
    int pcr12_changed = 0;
    for (int i = 0; i < 32; i++) {
        if (tpm_rsp[rlen - 32u + (uint32_t)i] != pcr12_before[i]) pcr12_changed = 1;
    }
    if (!pcr12_changed) {
        fail_retire_and_report("BPK_KVM_STAGE1 status=PCR12_NOT_CLOSED\n");
        return;
    }

    /* Step 5: Poison 64 KiB Stage-1 secret-salt scratch pages (0x51000..0x60FFF) so kernel_entry proves real scrubbing! */
    volatile uint64_t *salt_pg = (volatile uint64_t *)(uintptr_t)S1_SALT_SCRATCH;
    for (uint64_t i = 0; i < S1_SALT_LEN / 8ULL; i++) salt_pg[i] = 0xDEADBEEFCAFEBABEULL;

    /* Step 6: SPINE-9 (n) Retire TPM 2.0 CRB MMIO data buffer (0xFED40080..0xFED40FFF -> 0x00) */
    if (tpm_retire_buffers(CRB_DATA_BUF, CRB_DATA_LEN) != 1ULL) {
        serial_puts("BPK_KVM_STAGE1 status=CRB_RETIRE_FAIL\n");
        return;
    }

    /* Step 7: Populate canonical Appendix B.13 secret_page (0x181000) & BootHandoff header + fixture prefix (0x180000) */
    uint8_t *sp = (uint8_t *)(uintptr_t)ALLOW_SECRET_PAGE;
    for (int i = 0; i < 4096; i++) sp[i] = 0u;
    int64_t sp_len = 40;
    if (bm->tamper_dup_secret) {
        /* Negative test: duplicate kinds [1, 1] MUST be rejected by strictly-ascending s1_secret_page_b13_check! */
        wr_le32(sp + 0, 2u);
        wr_le32(sp + 4, 1u);
        wr_le32(sp + 40, 1u);
        for (int i = 0; i < 32; i++) { sp[8 + i] = rng32[i]; sp[44 + i] = rng32[i]; }
        sp_len = 76;
    } else {
        wr_le32(sp + 0, 1u); /* count = 1 */
        wr_le32(sp + 4, 1u); /* kind = 1 (CDI_auth) */
        for (int i = 0; i < 32; i++) sp[8 + i] = rng32[i];
    }

    /* B.13 BootHandoff 8-byte wire header + KVM fixture scalar prefix */
    uint8_t *h = (uint8_t *)(uintptr_t)ALLOW_HANDOFF;
    for (int i = 0; i < 256; i++) h[i] = 0u;
    wr_le32(h + 0, bm->tamper_handoff ? 99u : 1u); /* canonical B.13 version == 1 */
    wr_le32(h + 4, 80u);                           /* canonical B.13 total_len == 80 */
    wr_le64(h + 8, (uint64_t)choice);
    wr_le64(h + 16, (uint64_t)bm->mode);
    wr_le64(h + 24, bm->boot_count);
    wr_le64(h + 32, (uint64_t)(uintptr_t)kernel_entry);
    wr_le64(h + 40, ALLOW_SECRET_PAGE);
    wr_le64(h + 48, 131072ULL); /* placeholder for pre-sample validation check */
    wr_le64(h + 56, 3ULL); /* bit 0 = pcr12_closed, bit 1 = crb_retired */
    wr_le64(h + 64, (uint64_t)mirror);
    wr_le64(h + 72, m5_done_tag);
    /* In K8, also prove s1_handoff_b13_check rejects mismatched (mode=3, choice=0) before passing real choice=2! */
    if (bm->m5_test_mode == 1u) {
        wr_le64(h + 8, 0ULL);
        if (s1_handoff_b13_check(h, 80) != 0) {
            fail_retire_and_report("BPK_KVM_STAGE1 status=M5_BAD_MODE_CHOICE_ACCEPTED\n");
            return;
        }
        wr_le64(h + 8, (uint64_t)choice);
    }

    /* Validate SPINE-9 (m) scrub vs allowlist disjointness, B.13 header/fixture & B.13 Secret Page BEFORE sampling stack watermark */
    wr_le64(allow_tbl + 0,  S1_SCRUB_BASE);      wr_le64(allow_tbl + 8,  S1_SCRUB_LEN);
    wr_le64(allow_tbl + 16, ALLOW_KERNEL_BASE);  wr_le64(allow_tbl + 24, ALLOW_KERNEL_LEN);
    wr_le64(allow_tbl + 32, ALLOW_INIT_BASE);    wr_le64(allow_tbl + 40, ALLOW_INIT_LEN);
    wr_le64(allow_tbl + 48, ALLOW_HANDOFF);      wr_le64(allow_tbl + 56, 4096ULL);
    wr_le64(allow_tbl + 64, ALLOW_SECRET_PAGE);  wr_le64(allow_tbl + 72, 4096ULL);
    if (s1_scrub_allowlist_ok(allow_tbl, 80) != 1) {
        serial_puts("BPK_KVM_STAGE1 status=ALLOWLIST_OVERLAP\n");
        return;
    }
    if (s1_handoff_b13_check(h, 80) != 1 || s1_secret_page_b13_check(sp, sp_len) != 1) {
        serial_puts("BPK_KVM_STAGE1 status=HANDOFF_INVALID\n");
        return;
    }

    /* Step 8: Sample honest complete fixture peak working memory AFTER all allocations and leaf validation calls */
    uint64_t data_sz = (uint64_t)(uintptr_t)__data_end - (uint64_t)(uintptr_t)__data_start;
    uint64_t bss_sz  = (uint64_t)(uintptr_t)__bss_end  - (uint64_t)(uintptr_t)__bss_start;
    uint64_t stack_peak = measure_stack_peak();
    uint64_t peak_working_mem = data_sz + bss_sz + S1_SALT_LEN + g_arena_peak + stack_peak;
    wr_le64(h + 48, peak_working_mem);
    if (peak_working_mem > 458752ULL) {
        serial_puts("BPK_KVM_STAGE1 status=OVER_BUDGET\n");
        return;
    }

    /* Step 9: SPINE-9 (m) Scrub ALL writable Stage-1 RAM [0x50000, 0x90000) (.data/.bss/salt/arena/stack) & enter kernel */
    stage1_scrub_and_enter((uint64_t)(uintptr_t)kernel_entry, ALLOW_HANDOFF, ALLOW_SECRET_PAGE,
                           S1_SCRUB_BASE, S1_SCRUB_LEN, ALLOW_KERNEL_SP);
}
