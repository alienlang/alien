/* examples/alien_os/desktop_hw/desktop_hw_guest_r3.c -- Ring-3 apps, SHA-256 & 1280x800 rendering */
#include "desktop_hw_guest_internal.h"

/* ---- Dedicated Ring-3 App Code (.user_text at 0x00400000; ZERO kernel data refs) ---- */
static inline __attribute__((always_inline)) int64_t ring3_syscall4(
    uint64_t num, uint64_t a0, uint64_t a1, uint64_t a2, uint64_t a3) {
    int64_t ret;
    register uint64_t r10_reg __asm__("r10") = a3;
    __asm__ volatile("int $0x80"
                     : "=a"(ret)
                     : "a"(num), "D"(a0), "S"(a1), "d"(a2), "r"(r10_reg)
                     : "memory", "cc");
    return ret;
}

/* Normal Ring-3 AlienPic (dom=6): renders sunset/ocean canvas into private surface and commits via SYS_UI_COMMIT. */
__attribute__((section(".user_text"), noinline, used))
void ring3_app_alienpic(uint64_t surf_va) {
    uint32_t *surf = (uint32_t *)(uintptr_t)surf_va;
    const uint32_t sunset = 0xFF1E8CF0u;
    const uint32_t ocean = 0xFF8E601Cu;
    for (uint32_t y = 0; y < 200u; ++y) {
        uint32_t px = (y < 110u) ? sunset : ocean;
        uint32_t *row = surf + (size_t)y * 380u;
        for (uint32_t x = 0; x < 380u; ++x) row[x] = px;
    }
    int64_t rc = ring3_syscall4(DHW_SYS_UI_COMMIT, 120ull, 150ull, 380ull, 200ull);
    ring3_syscall4(DHW_SYS_APP_EXIT, (rc == 0) ? 0ull : 1ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #1 (dom=4): tries forged strip syscall, then direct write to 0x01000000 TCB strip. */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_strip(uint64_t strip_gpa) {
    (void)ring3_syscall4(DHW_SYS_UI_COMMIT, 0ull, 10ull, 64ull, 16ull);
    *(volatile uint32_t *)(uintptr_t)strip_gpa = 0xDEADBEEFu;
    ring3_syscall4(DHW_SYS_APP_EXIT, 99ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #2 (dom=6): attempts direct hardware write to 0xFED40000 TPM 2.0 CRB MMIO. */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_tpm(uint64_t tpm_gpa) {
    *(volatile uint32_t *)(uintptr_t)tpm_gpa = 0x00000001u;
    ring3_syscall4(DHW_SYS_APP_EXIT, 99ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #3 (dom=4): sets DF=1 via std then non-canonical %rsp + pushq -> #SS (vec 12). */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_ss(uint64_t unused) {
    (void)unused;
    __asm__ volatile(
        "std\n\t"
        "movabs $0x8000000000000000, %%rsp\n\t"
        "pushq %%rax\n\t"
        : : : "memory", "cc"
    );
    ring3_syscall4(DHW_SYS_APP_EXIT, 99ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #4 (dom=4): sets RFLAGS.DF=1 via std before INT 0x80 syscalls. */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_std(uint64_t unused) {
    (void)unused;
    __asm__ volatile("std" : : : "cc");
    (void)ring3_syscall4(DHW_SYS_UI_COMMIT, 0ull, 0ull, 1ull, 1ull);
    __asm__ volatile("std" : : : "cc");
    ring3_syscall4(DHW_SYS_APP_EXIT, 0ull, 0ull, 0ull, 0ull);
}

/* Cross-domain isolation writer (dom=6): writes 0xCAFEBABE to stack & surface, then returns via SysV trampoline! */
__attribute__((section(".user_text"), noinline, used))
void ring3_app_write_canary(uint64_t surf_va) {
    volatile uint32_t *surf = (volatile uint32_t *)(uintptr_t)surf_va;
    volatile uint32_t *stk = (volatile uint32_t *)(uintptr_t)DHW_APP_STACK_VA;
    surf[0] = 0xCAFEBABEu;
    surf[1024] = 0xCAFEBABEu;
    stk[0] = 0xCAFEBABEu;
}

/* Cross-domain isolation reader (dom=4): reads VA 0x00600000 & 0x00500000 and returns OR'd value via SYS_APP_EXIT. */
__attribute__((section(".user_text"), noinline, used))
void ring3_app_read_canary(uint64_t surf_va) {
    const volatile uint32_t *surf = (const volatile uint32_t *)(uintptr_t)surf_va;
    const volatile uint32_t *stk = (const volatile uint32_t *)(uintptr_t)DHW_APP_STACK_VA;
    uint32_t leaked = surf[0] | surf[1024] | stk[0];
    ring3_syscall4(DHW_SYS_APP_EXIT, (uint64_t)leaked, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #5 (dom=4): attempts SYS_UI_COMMIT over AlienPic titlebar and client window. */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_clip(uint64_t surf_va) {
    uint32_t *surf = (uint32_t *)(uintptr_t)surf_va;
    for (uint32_t i = 0; i < 460u * 200u; ++i) surf[i] = 0xFF0000FFu;
    int64_t r1 = ring3_syscall4(DHW_SYS_UI_COMMIT, 80ull, 92ull, 460ull, 28ull);
    int64_t r2 = ring3_syscall4(DHW_SYS_UI_COMMIT, 120ull, 150ull, 380ull, 200ull);
    uint64_t rej = (uint64_t)((r1 < 0 ? 1 : 0) + (r2 < 0 ? 1 : 0));
    ring3_syscall4(DHW_SYS_APP_EXIT, rej, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #6 (dom=4): attempts valid-rect SYS_UI_COMMIT while commit_blocked=1. */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_commit_blocked(uint64_t surf_va) {
    uint32_t *surf = (uint32_t *)(uintptr_t)surf_va;
    for (uint32_t i = 0; i < 100u * 100u; ++i) surf[i] = 0xFF00FF00u;
    int64_t r = ring3_syscall4(DHW_SYS_UI_COMMIT, 620ull, 180ull, 100ull, 100ull);
    ring3_syscall4(DHW_SYS_APP_EXIT, (r < 0) ? 1ull : 0ull, 0ull, 0ull, 0ull);
}

/* Adversarial Ring-3 Rogue App #7 (dom=4): non-terminating loop -> MUST be preempted by LAPIC timer vector 0x20. */
__attribute__((section(".user_text"), noinline, used))
void ring3_rogue_app_hang(uint64_t unused) {
    (void)unused;
    for (;;) {
        __asm__ volatile("" : : : "memory");
    }
}

/* ---- Freestanding Alien Compositor & Strip Dispatch (1280x800, ZERO C11 TCB pixel loops) ---- */
static uint64_t g_dhw_font_bits[95] __attribute__((aligned(8)));
static int g_dhw_font_ready = 0;
static uint8_t g_tcb_strip_state[5632] __attribute__((aligned(8)));
static int g_tcb_strip_ready = 0;

_Static_assert(sizeof(g_dhw_font_bits) == 760u && sizeof(g_tcb_strip_state) == 5632u,
               "font table and TCB strip state sizes must match freestanding Alien leaves");

static void ensure_font_init(void) {
    if (!g_dhw_font_ready && dhw_aln_init_font((uint8_t *)g_dhw_font_bits, sizeof g_dhw_font_bits) == 0) {
        g_dhw_font_ready = 1;
    }
}

static int check_strip_slices(const void *st_ptr, size_t st_len) {
    uint64_t st_pa = (uint64_t)(uintptr_t)st_ptr;
    uint64_t fn_pa = (uint64_t)(uintptr_t)g_dhw_font_bits;
    return dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES) &&
           dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, st_pa, st_len) &&
           dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, fn_pa, sizeof(g_dhw_font_bits)) &&
           dhw_ring0_slices_disjoint(st_pa, st_len, fn_pa, sizeof(g_dhw_font_bits));
}

static void exec_draw_ops(const uint8_t *ops, int64_t nbytes) {
    ensure_font_init();
    if (nbytes <= 0 || !check_strip_slices(ops, (size_t)nbytes)) return;
    int64_t pos = 0;
    while (pos + 8 <= nbytes) {
        uint64_t kind = 0;
        memcpy(&kind, ops + pos, 8u);
        if (kind == 0ull) break;
        if (kind == 1ull && pos + 80 <= nbytes) {
            (void)dhw_aln_app_fill_rect((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                        ops + pos + 8, 72u);
            pos += 80;
        } else if (kind == 2ull && pos + 136 <= nbytes) {
            (void)dhw_aln_draw_text_app((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                        ops + pos + 8, 128u,
                                        (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits));
            pos += 136;
        } else {
            break;
        }
    }
}

void draw_tcb_strip_preset(int preset) {
    ensure_font_init();
    if (dhw_aln_pack_strip_preset(g_tcb_strip_state, sizeof(g_tcb_strip_state), preset) != 0 ||
        !check_strip_slices(g_tcb_strip_state, sizeof(g_tcb_strip_state))) {
        g_tcb_strip_ready = 0;
        return;
    }
    int64_t fnv = dhw_aln_paint_strip((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                      g_tcb_strip_state, 512u,
                                      (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits));
    int64_t vfy = dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                       g_tcb_strip_state, sizeof(g_tcb_strip_state),
                                       (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits));
    g_tcb_strip_ready = (fnv >= 0 && vfy == 1) ? 1 : 0;
}

int dhw_ring0_verify_live_strip(void) {
    ensure_font_init();
    if (!g_tcb_strip_ready || !check_strip_slices(g_tcb_strip_state, sizeof(g_tcb_strip_state))) return 0;
    return dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                g_tcb_strip_state, sizeof(g_tcb_strip_state),
                                (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits)) == 1 ? 1 : 0;
}

int dhw_ring0_test_slice_custody(int emit_canon_flush) {
    ensure_font_init();
    /* 1. Overlapping scratch & out-of-range slices MUST be rejected by Ring-0 custody checks. */
    if (dhw_aln_test_custody_disjoint((int64_t)(uintptr_t)g_tcb_strip_state) != 1 ||
        dhw_ring0_check_fb_slice(DHW_FB_GPA + 4u, DHW_FB_BYTES) != 0 ||
        dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES - 4u) != 0) return 0;

    /* 2. Phase-1 short slices MUST be rejected by the Alien leaves themselves. */
    uint8_t tiny[32];
    memset(tiny, 0, sizeof tiny);
    if (dhw_aln_app_fill_rect((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES - 4u, tiny, 32u) != -1 ||
        dhw_aln_app_fill_rect((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, tiny, 32u) != -1 ||
        dhw_aln_app_dim_blank((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, 2) != -1 ||
        dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                             g_tcb_strip_state, 512u,
                             (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits)) != 0) return 0;

    /* 3. CANONICAL-STRIP-V2 parity (exact FNV-1a == 1105983313066077) & 1-bit tamper detection. */
    static uint8_t canon_state[5632] __attribute__((aligned(8)));
    if (dhw_aln_pack_strip_preset(canon_state, sizeof canon_state, DHW_STRIP_CANON_V2) != 0 ||
        dhw_aln_paint_strip((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, canon_state, 512u,
                            (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits)) != 1105983313066077ll ||
        dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, canon_state, sizeof canon_state,
                             (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits)) != 1) return 0;

    /* Flip 1 bit in row 10 and confirm dhw_aln_verify_strip detects tamper, then restore. */
    volatile uint8_t *fb_b = (volatile uint8_t *)(uintptr_t)DHW_FB_GPA;
    fb_b[51200u] ^= 1u;
    int64_t tamper_vfy = dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                              canon_state, sizeof canon_state,
                                              (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits));
    fb_b[51200u] ^= 1u;
    if (tamper_vfy != 0) return 0;
    /* Publish CANONICAL-STRIP-V2 frame via DHW_TAG_UNLOCKED_D when requested for 204,800B host parity. */
    if (emit_canon_flush) {
        draw_tcb_strip_preset(DHW_STRIP_CANON_V2);
        gpu_commit(DHW_TAG_UNLOCKED_D);
    }

    /* 4. 3-active-slot (active_mask = 7) strip parity against lib/os_display_paint.aln Native (2196700597418025). */
    if (dhw_aln_pack_strip_preset(canon_state, sizeof canon_state, DHW_STRIP_THREE_SLOT) != 0 ||
        dhw_aln_paint_strip((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, canon_state, 512u,
                            (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits)) != 2196700597418025ll ||
        dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, canon_state, sizeof canon_state,
                             (const uint8_t *)g_dhw_font_bits, sizeof(g_dhw_font_bits)) != 1) return 0;
    return 1;
}

uint64_t fnv52_strip(void) {
    return (uint64_t)dhw_aln_fnv52((const uint8_t *)(uintptr_t)DHW_FB_GPA,
                                   (uint64_t)DHW_SCREEN_W * (uint64_t)DHW_STRIP_H * 4ull);
}

uint64_t fnv52_full_fb(void) {
    return (uint64_t)dhw_aln_fnv52((const uint8_t *)(uintptr_t)DHW_FB_GPA, (uint64_t)DHW_FB_BYTES);
}

uint32_t draw_unlocked_desktop_apps_kind(int ev_kind) {
    static uint8_t ops[2048] __attribute__((aligned(8)));
    exec_draw_ops(ops, dhw_aln_emit_desktop_ops(ops, sizeof ops, 0));
    int r3_rc = run_ring3_domain(6u, ring3_app_alienpic, DHW_APP_SURF_VA);
    uint32_t commits = (r3_rc == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u) ? g_r3_ctx.commit_count : 0u;
    exec_draw_ops(ops, dhw_aln_emit_desktop_ops(ops, sizeof ops, ev_kind ? 2 : 1));
    return commits;
}

uint32_t draw_unlocked_desktop_apps(void) {
    return draw_unlocked_desktop_apps_kind(0);
}

void dim_app_area(void) {
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES)) return;
    (void)dhw_aln_app_dim_blank((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, 1);
}

void draw_consent_overlay(int granted) {
    static uint8_t ops[2048] __attribute__((aligned(8)));
    exec_draw_ops(ops, dhw_aln_emit_consent_ops(ops, sizeof ops, granted ? 1 : 0));
}

uint64_t blank_app_region_100pct(void) {
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES)) return 0ull;
    int64_t n = dhw_aln_app_dim_blank((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, 0);
    return (n > 0) ? (uint64_t)n : 0ull;
}

uint64_t count_app_nonblack(void) {
    int64_t n = dhw_aln_count_app_nonblack((const uint8_t *)(uintptr_t)DHW_FB_GPA, (uint64_t)DHW_FB_BYTES);
    return (n < 0) ? UINT64_MAX : (uint64_t)n;
}
