/* examples/alien_os/desktop_hw/desktop_hw_guest_r3.c -- Ring-3 apps, SHA-256 & 1280x800 rendering */
#include "desktop_hw_guest_internal.h"
#include "desktop_hw_font.h"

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

/* ---- Self-contained SHA-256 for passphrase auth & VirtIO-Blk manifest integrity ---- */
static inline uint32_t rotr32(uint32_t x, unsigned n) {
    return (x >> n) | (x << (32u - n));
}

static const uint32_t sha256_k[64] = {
    0x428a2f98u, 0x71374491u, 0xb5c0fbcfu, 0xe9b5dba5u, 0x3956c25bu, 0x59f111f1u, 0x923f82a4u, 0xab1c5ed5u,
    0xd807aa98u, 0x12835b01u, 0x243185beu, 0x550c7dc3u, 0x72be5d74u, 0x80deb1feu, 0x9bdc06a7u, 0xc19bf174u,
    0xe49b69c1u, 0xefbe4786u, 0x0fc19dc6u, 0x240ca1ccu, 0x2de92c6fu, 0x4a7484aau, 0x5cb0a9dcu, 0x76f988dau,
    0x983e5152u, 0xa831c66du, 0xb00327c8u, 0xbf597fc7u, 0xc6e00bf3u, 0xd5a79147u, 0x06ca6351u, 0x14292967u,
    0x27b70a85u, 0x2e1b2138u, 0x4d2c6dfcu, 0x53380d13u, 0x650a7354u, 0x766a0abbu, 0x81c2c92eu, 0x92722c85u,
    0xa2bfe8a1u, 0xa81a664bu, 0xc24b8b70u, 0xc76c51a3u, 0xd192e819u, 0xd6990624u, 0xf40e3585u, 0x106aa070u,
    0x19a4c116u, 0x1e376c08u, 0x2748774cu, 0x34b0bcb5u, 0x391c0cb3u, 0x4ed8aa4au, 0x5b9cca4fu, 0x682e6ff3u,
    0x748f82eeu, 0x78a5636fu, 0x84c87814u, 0x8cc70208u, 0x90befffau, 0xa4506cebu, 0xbef9a3f7u, 0xc67178f2u
};

static void sha256_block(uint32_t st[8], const uint8_t blk[64]) {
    uint32_t w[64];
    for (int i = 0; i < 16; ++i) {
        w[i] = ((uint32_t)blk[i * 4] << 24) | ((uint32_t)blk[i * 4 + 1] << 16) |
               ((uint32_t)blk[i * 4 + 2] << 8) | (uint32_t)blk[i * 4 + 3];
    }
    for (int i = 16; i < 64; ++i) {
        uint32_t s0 = rotr32(w[i - 15], 7) ^ rotr32(w[i - 15], 18) ^ (w[i - 15] >> 3);
        uint32_t s1 = rotr32(w[i - 2], 17) ^ rotr32(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = w[i - 16] + s0 + w[i - 7] + s1;
    }
    uint32_t a = st[0], b = st[1], c = st[2], d = st[3];
    uint32_t e = st[4], f = st[5], g = st[6], h = st[7];
    for (int i = 0; i < 64; ++i) {
        uint32_t s1 = rotr32(e, 6) ^ rotr32(e, 11) ^ rotr32(e, 25);
        uint32_t ch = (e & f) ^ ((~e) & g);
        uint32_t t1 = h + s1 + ch + sha256_k[i] + w[i];
        uint32_t s0 = rotr32(a, 2) ^ rotr32(a, 13) ^ rotr32(a, 22);
        uint32_t maj = (a & b) ^ (a & c) ^ (b & c);
        uint32_t t2 = s0 + maj;
        h = g; g = f; f = e; e = d + t1;
        d = c; c = b; b = a; a = t1 + t2;
    }
    st[0] += a; st[1] += b; st[2] += c; st[3] += d;
    st[4] += e; st[5] += f; st[6] += g; st[7] += h;
}

void sha256_bytes(const uint8_t *msg, size_t len, uint8_t out[32]) {
    uint32_t st[8] = {
        0x6a09e667u, 0xbb67ae85u, 0x3c6ef372u, 0xa54ff53au,
        0x510e527fu, 0x9b05688cu, 0x1f83d9abu, 0x5be0cd19u
    };
    uint8_t blk[64];
    size_t pos = 0;
    while (pos + 64u <= len) {
        sha256_block(st, msg + pos);
        pos += 64u;
    }
    size_t rem = len - pos;
    memset(blk, 0, sizeof blk);
    for (size_t i = 0; i < rem; ++i) blk[i] = msg[pos + i];
    blk[rem] = 0x80u;
    if (rem >= 56u) {
        sha256_block(st, blk);
        memset(blk, 0, sizeof blk);
    }
    uint64_t bits = (uint64_t)len * 8ull;
    for (int i = 0; i < 8; ++i) blk[56 + i] = (uint8_t)(bits >> (56 - i * 8));
    sha256_block(st, blk);
    for (int i = 0; i < 8; ++i) {
        out[i * 4] = (uint8_t)(st[i] >> 24);
        out[i * 4 + 1] = (uint8_t)(st[i] >> 16);
        out[i * 4 + 2] = (uint8_t)(st[i] >> 8);
        out[i * 4 + 3] = (uint8_t)st[i];
    }
}

static const uint8_t provisioned_pass_sha256[32] = {
    0xff, 0x1b, 0x01, 0x9a, 0x97, 0xcb, 0xbd, 0x9a,
    0x50, 0x16, 0x8b, 0xaa, 0x65, 0x45, 0xa3, 0x95,
    0x9d, 0x15, 0x8d, 0xd4, 0xd7, 0x6e, 0xf4, 0x18,
    0x51, 0x0a, 0x3b, 0x0f, 0x8f, 0x47, 0xc0, 0xc9
};

int passphrase_matches(const uint8_t *buf, size_t len) {
    uint8_t dig[32];
    sha256_bytes(buf, len, dig);
    uint8_t diff = 0;
    for (int i = 0; i < 32; ++i) diff |= (uint8_t)(dig[i] ^ provisioned_pass_sha256[i]);
    secure_zero(dig, sizeof(dig));
    return diff == 0;
}

/* ---- Freestanding Alien Compositor & Strip Dispatch (1280x800, ZERO C11 TCB pixel loops) ---- */
static inline uint32_t rgba_le(uint8_t r, uint8_t g, uint8_t b) {
    return (uint32_t)r | ((uint32_t)g << 8) | ((uint32_t)b << 16) | (255u << 24);
}

static uint8_t g_tcb_strip_state[5632] __attribute__((aligned(8)));
static int g_tcb_strip_ready = 0;

static size_t cstr_copy_bounded(uint8_t *dst, const char *s, size_t max_len) {
    size_t n = 0;
    if (!s) return 0;
    while (n < max_len && s[n] != '\0') {
        dst[n] = (uint8_t)(unsigned char)s[n];
        ++n;
    }
    return n;
}

static void fill_rect(int x, int y, int w, int h, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    if (w <= 0 || h <= 0) return;
    int64_t args[9] = {
        (int64_t)x, (int64_t)y, (int64_t)w, (int64_t)h,
        (int64_t)(uint64_t)px,
        (int64_t)cx0, (int64_t)cy0, (int64_t)cx1, (int64_t)cy1
    };
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, (uint64_t)(uintptr_t)args, sizeof(args))) {
        return;
    }
    (void)dhw_aln_app_fill_rect((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                (const uint8_t *)args, sizeof(args));
}

static void stroke_rect(int x, int y, int w, int h, int sw, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    if (w <= 0 || h <= 0) return;
    if (sw < 1) sw = 1;
    fill_rect(x, y, w, sw, px, cx0, cy0, cx1, cy1);
    fill_rect(x, y + h - sw, w, sw, px, cx0, cy0, cx1, cy1);
    fill_rect(x, y, sw, h, px, cx0, cy0, cx1, cy1);
    fill_rect(x + w - sw, y, sw, h, px, cx0, cy0, cx1, cy1);
}

static void draw_text(int x, int y, const char *s, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    uint8_t targs[128] __attribute__((aligned(8)));
    memset(targs, 0, sizeof targs);
    size_t slen = cstr_copy_bounded(targs + 64, s, 64u);
    int64_t hdr[8] = {
        (int64_t)x, (int64_t)y, (int64_t)(uint64_t)px,
        (int64_t)cx0, (int64_t)cy0, (int64_t)cx1, (int64_t)cy1,
        (int64_t)slen
    };
    memcpy(targs, hdr, sizeof hdr);
    uint64_t ta_pa = (uint64_t)(uintptr_t)targs;
    uint64_t fn_pa = (uint64_t)(uintptr_t)dhw_font_bits;
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, ta_pa, sizeof(targs)) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, fn_pa, sizeof(dhw_font_bits)) ||
        !dhw_ring0_slices_disjoint(ta_pa, sizeof(targs), fn_pa, sizeof(dhw_font_bits))) {
        return;
    }
    (void)dhw_aln_draw_text_app((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                targs, sizeof(targs),
                                (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits));
}

const StripSlot idle_slots[3] = {
    {0, "camera", ""},
    {0, "microphone", ""},
    {0, "speaker", ""}
};

static void pack_strip_state(uint8_t state[5632], int secure, const char *row1, const char *row2,
                             const StripSlot slots[3], const char *clock_str) {
    memset(state, 0, 512u);
    uint64_t amask = 0ull;
    uint64_t s_lens[3] = {0ull, 0ull, 0ull};
    for (int k = 0; k < 3; ++k) {
        if (slots && slots[k].active) {
            amask |= (1ull << (unsigned)k);
            s_lens[k] = (uint64_t)cstr_copy_bounded(state + 208 + (size_t)k * 24u, slots[k].owner, 24u);
        }
    }
    uint64_t hdr[8] = {
        secure ? 1ull : 0ull,
        amask,
        (uint64_t)cstr_copy_bounded(state + 64, row1, 64u),
        (uint64_t)cstr_copy_bounded(state + 128, row2, 64u),
        (uint64_t)cstr_copy_bounded(state + 192, clock_str, 16u),
        s_lens[0], s_lens[1], s_lens[2]
    };
    memcpy(state, hdr, sizeof hdr);
}

void draw_tcb_strip(int secure, const char *row1, const char *row2,
                    const StripSlot slots[3], const char *clock_str) {
    pack_strip_state(g_tcb_strip_state, secure, row1, row2, slots, clock_str);
    uint64_t st_pa = (uint64_t)(uintptr_t)g_tcb_strip_state;
    uint64_t fn_pa = (uint64_t)(uintptr_t)dhw_font_bits;
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, st_pa, sizeof(g_tcb_strip_state)) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, fn_pa, sizeof(dhw_font_bits)) ||
        !dhw_ring0_slices_disjoint(st_pa, sizeof(g_tcb_strip_state), fn_pa, sizeof(dhw_font_bits))) {
        g_tcb_strip_ready = 0;
        return;
    }
    int64_t fnv = dhw_aln_paint_strip((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                      g_tcb_strip_state, 512u,
                                      (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits));
    int64_t vfy = dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                       g_tcb_strip_state, sizeof(g_tcb_strip_state),
                                       (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits));
    g_tcb_strip_ready = (fnv >= 0 && vfy == 1) ? 1 : 0;
}

int dhw_ring0_verify_live_strip(void) {
    if (!g_tcb_strip_ready) return 0;
    uint64_t st_pa = (uint64_t)(uintptr_t)g_tcb_strip_state;
    uint64_t fn_pa = (uint64_t)(uintptr_t)dhw_font_bits;
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, st_pa, sizeof(g_tcb_strip_state)) ||
        !dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, fn_pa, sizeof(dhw_font_bits)) ||
        !dhw_ring0_slices_disjoint(st_pa, sizeof(g_tcb_strip_state), fn_pa, sizeof(dhw_font_bits))) {
        return 0;
    }
    return dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                g_tcb_strip_state, sizeof(g_tcb_strip_state),
                                (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits)) == 1 ? 1 : 0;
}

int dhw_ring0_test_slice_custody(int emit_canon_flush) {
    uint64_t st_pa = (uint64_t)(uintptr_t)g_tcb_strip_state;
    /* 1. Overlapping scratch & out-of-range slices MUST be rejected by Ring-0 custody checks. */
    if (dhw_ring0_slices_disjoint(st_pa, 5632u, st_pa + 512u, 5120u) != 0) return 0;
    if (dhw_ring0_slices_disjoint(DHW_FB_GPA, DHW_FB_BYTES, DHW_FB_GPA + 4096u, 5632u) != 0) return 0;
    if (dhw_ring0_slices_disjoint(DHW_RAM_SIZE - 16u, 32u, DHW_FB_GPA, DHW_FB_BYTES) != 0) return 0;
    if (dhw_ring0_check_fb_slice(DHW_FB_GPA + 4u, DHW_FB_BYTES) != 0) return 0;
    if (dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES - 4u) != 0) return 0;

    /* 2. Phase-1 short slices MUST be rejected by the Alien leaves themselves. */
    uint8_t tiny[32];
    memset(tiny, 0, sizeof tiny);
    if (dhw_aln_app_fill_rect((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES - 4u, tiny, 32u) != -1) return 0;
    if (dhw_aln_app_fill_rect((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, tiny, 32u) != -1) return 0;
    if (dhw_aln_app_dim_blank((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, 2) != -1) return 0;
    if (dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                             g_tcb_strip_state, 512u,
                             (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits)) != 0) return 0;

    /* 3. CANONICAL-STRIP-V2 parity (exact FNV-1a == 1105983313066077) & 1-bit tamper detection. */
    static uint8_t canon_state[5632] __attribute__((aligned(8)));
    const StripSlot canon_slots[3] = {
        {1, "camera", "AlienPic"},
        {0, "microphone", ""},
        {0, "speaker", ""}
    };
    pack_strip_state(canon_state, 0, "Keys: AlienPic", "app", canon_slots, "12:00");
    int64_t canon_fnv = dhw_aln_paint_strip((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                            canon_state, 512u,
                                            (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits));
    if (canon_fnv != 1105983313066077ll) return 0;
    if (dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                             canon_state, sizeof(canon_state),
                             (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits)) != 1) return 0;
    /* Flip 1 bit in row 10 and confirm dhw_aln_verify_strip detects tamper, then restore. */
    volatile uint8_t *fb_b = (volatile uint8_t *)(uintptr_t)DHW_FB_GPA;
    fb_b[51200u] ^= 1u;
    int64_t tamper_vfy = dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                              canon_state, sizeof(canon_state),
                                              (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits));
    fb_b[51200u] ^= 1u;
    if (tamper_vfy != 0) return 0;
    /* Publish CANONICAL-STRIP-V2 frame via DHW_TAG_UNLOCKED_D when requested for 204,800B host parity. */
    if (emit_canon_flush) {
        draw_tcb_strip(0, "Keys: AlienPic", "app", canon_slots, "12:00");
        gpu_commit(DHW_TAG_UNLOCKED_D);
    }

    /* 4. 3-active-slot (active_mask = 7) strip parity against lib/os_display_paint.aln Native (2196700597418025). */
    const StripSlot slots3[3] = {
        {1, "camera", "AlienPic"},
        {1, "microphone", "AlienFiles"},
        {1, "speaker", "AlienTerm"}
    };
    pack_strip_state(canon_state, 0, "Keys: AlienPic", "app", slots3, "12:00");
    int64_t fnv3 = dhw_aln_paint_strip((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                                       canon_state, 512u,
                                       (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits));
    if (fnv3 != 2196700597418025ll) return 0;
    if (dhw_aln_verify_strip((const uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES,
                             canon_state, sizeof(canon_state),
                             (const uint8_t *)dhw_font_bits, sizeof(dhw_font_bits)) != 1) return 0;
    return 1;
}

uint64_t fnv52_strip(void) {
    const uint8_t *px = (const uint8_t *)(uintptr_t)DHW_FB_GPA;
    const size_t n = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H * 4u;
    uint64_t h = 2166136261ull;
    for (size_t i = 0; i < n; ++i) {
        h = ((h ^ (uint64_t)px[i]) * 16777619ull) & 4503599627370495ull;
    }
    return h;
}

uint64_t fnv52_full_fb(void) {
    const uint8_t *px = (const uint8_t *)(uintptr_t)DHW_FB_GPA;
    uint64_t h = 2166136261ull;
    for (size_t i = 0; i < (size_t)DHW_FB_BYTES; ++i) {
        h = ((h ^ (uint64_t)px[i]) * 16777619ull) & 4503599627370495ull;
    }
    return h;
}

uint32_t draw_unlocked_desktop_apps_labeled(const char *ev_label) {
    const int bw = (int)DHW_SCREEN_W;
    const int bh = (int)DHW_SCREEN_H;
    const int sh = (int)DHW_STRIP_H;
    fill_rect(0, sh, bw, bh - sh, rgba_le(24, 36, 52), 0, sh, bw, bh);

    fill_rect(80, 92, 460, 28, rgba_le(38, 78, 134), 0, sh, bw, bh);
    draw_text(88, 98, "A AlienPic", rgba_le(244, 247, 252), 80, 92, 540, 120);
    fill_rect(456, 94, 24, 24, rgba_le(76, 86, 102), 0, sh, bw, bh);
    draw_text(464, 98, "_", rgba_le(244, 247, 252), 0, sh, bw, bh);
    fill_rect(484, 94, 24, 24, rgba_le(76, 86, 102), 0, sh, bw, bh);
    draw_text(492, 98, "#", rgba_le(244, 247, 252), 0, sh, bw, bh);
    fill_rect(512, 94, 24, 24, rgba_le(180, 56, 64), 0, sh, bw, bh);
    draw_text(520, 98, "X", rgba_le(244, 247, 252), 0, sh, bw, bh);
    fill_rect(80, 120, 460, 320, rgba_le(18, 28, 40), 0, sh, bw, bh);
    stroke_rect(80, 120, 460, 320, 2, rgba_le(58, 112, 184), 0, sh, bw, bh);

    int r3_rc = run_ring3_domain(6u, ring3_app_alienpic, DHW_APP_SURF_VA);
    uint32_t commits = (r3_rc == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u) ? g_r3_ctx.commit_count : 0u;
    draw_text(132, 370, ev_label, rgba_le(226, 234, 246), 80, 120, 540, 440);

    fill_rect(600, 130, 580, 28, rgba_le(58, 64, 76), 0, sh, bw, bh);
    draw_text(608, 136, "S AlienFiles", rgba_le(244, 247, 252), 600, 130, 1180, 158);
    fill_rect(600, 158, 580, 460, rgba_le(22, 30, 42), 0, sh, bw, bh);
    stroke_rect(600, 158, 580, 460, 2, rgba_le(74, 86, 106), 0, sh, bw, bh);
    draw_text(620, 178, "/photos/sunset.ppm      3072 KB", rgba_le(232, 238, 248), 600, 158, 1180, 618);
    draw_text(620, 206, "/docs/manifest.sexp        2 KB", rgba_le(186, 202, 224), 600, 158, 1180, 618);
    draw_text(620, 234, "/keystore/tpm_nv.bin      12 B ", rgba_le(186, 202, 224), 600, 158, 1180, 618);
    fill_rect(620, 280, 540, 2, rgba_le(48, 64, 86), 0, sh, bw, bh);
    draw_text(620, 300, "Bare-Metal KVM Ring-3 + TPM2 CRB", rgba_le(118, 214, 162), 600, 158, 1180, 618);
    return commits;
}

uint32_t draw_unlocked_desktop_apps(void) {
    return draw_unlocked_desktop_apps_labeled("sunset.ppm  1280x800  EV-L KVM");
}

void dim_app_area(void) {
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES)) return;
    (void)dhw_aln_app_dim_blank((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, 1);
}

void draw_consent_overlay(int granted) {
    const int bw = (int)DHW_SCREEN_W;
    const int bh = (int)DHW_SCREEN_H;
    const int sh = (int)DHW_STRIP_H;
    const int ox = 360, oy = 220, ow = 560, oh = 200;
    const int btn_y = oy + oh - 40;
    fill_rect(ox, oy, ow, oh, rgba_le(28, 34, 46), 0, sh, bw, bh);
    stroke_rect(ox, oy, ow, oh, 2, rgba_le(224, 166, 56), 0, sh, bw, bh);
    fill_rect(ox, oy, ow, 30, rgba_le(154, 62, 34), 0, sh, bw, bh);
    draw_text(ox + 12, oy + 7, "EXPORT sunset.ppm -> 10.42.0.1:4242 UDP", rgba_le(255, 255, 255), 0, sh, bw, bh);
    draw_text(ox + 12, oy + 44,
              granted ? "Consent COMMITTED (EV-L quiet window OK)" : "Hardware-latched consent (EV-L 400ms quiet)",
              granted ? rgba_le(120, 240, 164) : rgba_le(232, 238, 248), 0, sh, bw, bh);
    fill_rect(ox + 16, btn_y, 120, 28, granted ? rgba_le(32, 184, 96) : rgba_le(48, 134, 78), 0, sh, bw, bh);
    draw_text(ox + 28, btn_y + 6, granted ? "GRANTED" : "ALLOW", rgba_le(255, 255, 255), 0, sh, bw, bh);
    fill_rect(ox + ow - 136, btn_y, 120, 28, rgba_le(96, 102, 114), 0, sh, bw, bh);
    draw_text(ox + ow - 124, btn_y + 6, "DENY", rgba_le(255, 255, 255), 0, sh, bw, bh);
}

uint64_t blank_app_region_100pct(void) {
    if (!dhw_ring0_check_fb_slice(DHW_FB_GPA, DHW_FB_BYTES)) return 0ull;
    int64_t n = dhw_aln_app_dim_blank((uint8_t *)(uintptr_t)DHW_FB_GPA, DHW_FB_BYTES, 0);
    return (n > 0) ? (uint64_t)n : 0ull;
}

uint64_t count_app_nonblack(void) {
    const uint32_t *fb = (const uint32_t *)(uintptr_t)DHW_FB_GPA;
    const uint32_t black = rgba_le(0, 0, 0);
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H;
    const size_t total = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    uint64_t cnt = 0;
    for (size_t i = start; i < total; ++i) {
        if (fb[i] != black) ++cnt;
    }
    return cnt;
}
