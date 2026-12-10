/* examples/alien_os/desktop_hw/desktop_hw_guest.c -- Bare-metal 1280x800 x86-64 KVM guest desktop */
#include <stddef.h>
#include <stdint.h>

#include "desktop_hw_abi.h"
#include "desktop_hw_font.h"

/* Minimal freestanding memory primitives for -nostdlib builds. */
void *memset(void *dst, int c, size_t n) {
    uint8_t *p = (uint8_t *)dst;
    for (size_t i = 0; i < n; ++i) p[i] = (uint8_t)c;
    return dst;
}

void *memcpy(void *dst, const void *src, size_t n) {
    uint8_t *d = (uint8_t *)dst;
    const uint8_t *s = (const uint8_t *)src;
    for (size_t i = 0; i < n; ++i) d[i] = s[i];
    return dst;
}

static inline void outb(uint16_t port, uint8_t val) {
    __asm__ volatile("outb %0, %1" : : "a"(val), "Nd"(port));
}

static inline uint32_t mmio_r32(uint64_t addr) {
    return *(volatile uint32_t *)(uintptr_t)addr;
}

static inline void mmio_w32(uint64_t addr, uint32_t val) {
    *(volatile uint32_t *)(uintptr_t)addr = val;
}

static void serial_putc(char c) {
    outb(DHW_COM1_PORT, (uint8_t)c);
}

static void serial_puts(const char *s) {
    while (*s) serial_putc(*s++);
}

static void serial_put_u64(uint64_t v) {
    char buf[24];
    int n = 0;
    if (v == 0) {
        serial_putc('0');
        return;
    }
    while (v > 0 && n < 24) {
        buf[n++] = (char)('0' + (v % 10u));
        v /= 10u;
    }
    while (n > 0) serial_putc(buf[--n]);
}

/* ---- Self-contained SHA-256 for guest passphrase authentication ---- */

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

static void sha256_bytes(const uint8_t *msg, size_t len, uint8_t out[32]) {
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

/* Pre-provisioned SHA-256 digest of the unlock passphrase (no plaintext stored in guest). */
static const uint8_t provisioned_pass_sha256[32] = {
    0xff, 0x1b, 0x01, 0x9a, 0x97, 0xcb, 0xbd, 0x9a,
    0x50, 0x16, 0x8b, 0xaa, 0x65, 0x45, 0xa3, 0x95,
    0x9d, 0x15, 0x8d, 0xd4, 0xd7, 0x6e, 0xf4, 0x18,
    0x51, 0x0a, 0x3b, 0x0f, 0x8f, 0x47, 0xc0, 0xc9
};

static void secure_zero(void *buf, size_t n) {
    volatile uint8_t *p = (volatile uint8_t *)buf;
    for (size_t i = 0; i < n; ++i) p[i] = 0u;
}

static int passphrase_matches(const uint8_t *buf, size_t len) {
    uint8_t dig[32];
    sha256_bytes(buf, len, dig);
    uint8_t diff = 0;
    for (int i = 0; i < 32; ++i) diff |= (uint8_t)(dig[i] ^ provisioned_pass_sha256[i]);
    secure_zero(dig, sizeof(dig));
    return diff == 0;
}

/* ---- Byte-exact lib/os_display_paint.aln RGBA8 renderer (1280x800) ---- */

static inline uint32_t rgba_le(uint8_t r, uint8_t g, uint8_t b) {
    return (uint32_t)r | ((uint32_t)g << 8) | ((uint32_t)b << 16) | (255u << 24);
}

static uint32_t *guest_fb(void) {
    return (uint32_t *)(uintptr_t)DHW_FB_GPA;
}

static void fill_rect(int x, int y, int w, int h, uint32_t px, int cx0, int cy0, int cx1, int cy1) {
    if (w <= 0 || h <= 0) return;
    int x0 = x < cx0 ? cx0 : x;
    int y0 = y < cy0 ? cy0 : y;
    int x1 = (x + w) > cx1 ? cx1 : (x + w);
    int y1 = (y + h) > cy1 ? cy1 : (y + h);
    if (x0 < 0) x0 = 0;
    if (y0 < 0) y0 = 0;
    if (x1 > (int)DHW_SCREEN_W) x1 = (int)DHW_SCREEN_W;
    if (y1 > (int)DHW_SCREEN_H) y1 = (int)DHW_SCREEN_H;
    if (x1 <= x0 || y1 <= y0) return;
    uint32_t *fb = guest_fb();
    for (int py = y0; py < y1; ++py) {
        uint32_t *row = fb + (size_t)py * DHW_SCREEN_W;
        for (int pxx = x0; pxx < x1; ++pxx) row[pxx] = px;
    }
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
    uint32_t *fb = guest_fb();
    for (int i = 0; s[i] != '\0'; ++i) {
        int gx = x + (i << 3);
        if (gx >= cx1) break;
        unsigned char ch = (unsigned char)s[i];
        int idx = (ch >= 32 && ch <= 126) ? (int)(ch - 32) : 31;
        uint64_t packed = dhw_font_bits[idx];
        for (int gy = 0; gy < 16; ++gy) {
            int py = y + gy;
            if (py < cy0 || py >= cy1 || py < 0 || py >= (int)DHW_SCREEN_H) continue;
            int sh = 5 * (7 - (gy >> 1));
            uint64_t b5 = (packed >> sh) & 31ull;
            for (int col = 1; col <= 5; ++col) {
                if ((b5 >> (5 - col)) & 1ull) {
                    int pxx = gx + col;
                    if (pxx >= cx0 && pxx < cx1 && pxx >= 0 && pxx < (int)DHW_SCREEN_W) {
                        fb[(size_t)py * DHW_SCREEN_W + (size_t)pxx] = px;
                    }
                }
            }
        }
    }
}

typedef struct {
    int active;
    const char *kind_tag;
    const char *owner;
} StripSlot;

/* Exact port of lib/os_display_paint.aln draw-strip-into! for 1280x40 TCB top strip. */
static void draw_tcb_strip(int secure, const char *row1, const char *row2,
                           const StripSlot slots[3], const char *clock_str) {
    const int bw = (int)DHW_SCREEN_W;
    const int sh = (int)DHW_STRIP_H;
    const int btn_w = 40;
    const int slot_w = 136;
    const int clock_w = 64;
    const int lx = btn_w;
    const int lx1 = bw - (3 * slot_w + clock_w); /* 808 */
    const int cx = bw - clock_w;                 /* 1216 */

    uint32_t bg = secure ? rgba_le(118, 36, 22) : rgba_le(18, 24, 34);
    uint32_t btn_bg = secure ? rgba_le(168, 58, 32) : rgba_le(40, 90, 156);
    uint32_t r2_fg = secure ? rgba_le(255, 224, 166) : rgba_le(164, 196, 238);

    fill_rect(0, 0, bw, sh, bg, 0, 0, bw, sh);
    fill_rect(0, 0, btn_w, sh, btn_bg, 0, 0, bw, sh);
    draw_text(16, 12, "A", rgba_le(255, 255, 255), 0, 0, bw, sh);
    draw_text(lx + 8, 3, row1, rgba_le(248, 250, 255), lx, 0, lx1, sh);
    draw_text(lx + 8, 21, row2, r2_fg, lx, 0, lx1, sh);

    static const char *slot_glyphs[3] = {"C", "M", "S"};
    const uint32_t slot_bgs[3] = {rgba_le(186, 44, 44), rgba_le(196, 112, 24), rgba_le(34, 118, 168)};
    for (int k = 0; k < 3; ++k) {
        int sx = lx1 + k * slot_w;
        int sx1 = sx + slot_w;
        if (slots[k].active) {
            fill_rect(sx, 2, slot_w - 2, sh - 4, slot_bgs[k], sx, 0, sx1, sh);
            draw_text(sx + 4, 3, slot_glyphs[k], rgba_le(255, 255, 255), sx, 0, sx1, sh);
            draw_text(sx + 20, 3, slots[k].kind_tag, rgba_le(255, 255, 255), sx, 0, sx1, sh);
            draw_text(sx + 4, 21, slots[k].owner, rgba_le(255, 245, 224), sx, 0, sx1, sh);
        } else {
            fill_rect(sx, 2, slot_w - 2, sh - 4, rgba_le(26, 32, 42), sx, 0, sx1, sh);
        }
    }
    draw_text(cx + 4, 12, clock_str, rgba_le(210, 220, 236), cx, 0, bw, sh);
}

/* Exact 52-bit FNV-1a digest matching lib/os_display_paint.aln os-paint-fb-digest-fnv. */
static uint64_t fnv52_strip(void) {
    const uint8_t *px = (const uint8_t *)(uintptr_t)DHW_FB_GPA;
    const size_t n = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H * 4u;
    uint64_t h = 2166136261ull;
    for (size_t i = 0; i < n; ++i) {
        h = ((h ^ (uint64_t)px[i]) * 16777619ull) & 4503599627370495ull;
    }
    return h;
}

/* Render live unlocked desktop app windows in [0, 1280) x [40, 800). */
static void draw_unlocked_desktop_apps(void) {
    const int bw = (int)DHW_SCREEN_W;
    const int bh = (int)DHW_SCREEN_H;
    const int sh = (int)DHW_STRIP_H;
    /* Desktop wallpaper */
    fill_rect(0, sh, bw, bh - sh, rgba_le(24, 36, 52), 0, sh, bw, bh);

    /* Window 1: AlienPic (focused) */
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
    /* Bright orange sunset canvas inside AlienPic */
    fill_rect(120, 150, 380, 200, rgba_le(240, 140, 30), 0, sh, bw, bh);
    fill_rect(120, 260, 380, 90, rgba_le(28, 96, 142), 0, sh, bw, bh);
    draw_text(132, 370, "sunset.ppm  1280x800  EV-L KVM", rgba_le(226, 234, 246), 80, 120, 540, 440);

    /* Window 2: AlienFiles */
    fill_rect(600, 130, 580, 28, rgba_le(58, 64, 76), 0, sh, bw, bh);
    draw_text(608, 136, "S AlienFiles", rgba_le(244, 247, 252), 600, 130, 1180, 158);
    fill_rect(600, 158, 580, 460, rgba_le(22, 30, 42), 0, sh, bw, bh);
    stroke_rect(600, 158, 580, 460, 2, rgba_le(74, 86, 106), 0, sh, bw, bh);
    draw_text(620, 178, "/photos/sunset.ppm      3072 KB", rgba_le(232, 238, 248), 600, 158, 1180, 618);
    draw_text(620, 206, "/docs/manifest.sexp        2 KB", rgba_le(186, 202, 224), 600, 158, 1180, 618);
    draw_text(620, 234, "/keystore/wctr.bin        12 B ", rgba_le(186, 202, 224), 600, 158, 1180, 618);
    fill_rect(620, 280, 540, 2, rgba_le(48, 64, 86), 0, sh, bw, bh);
    draw_text(620, 300, "Bare-Metal KVM VirtIO-GPU 1280x800", rgba_le(118, 214, 162), 600, 158, 1180, 618);
}

/* Dim app area [0, 1280) x [40, 800) to ~35% luminance (90/256), matching os_display_paint.aln. */
static void dim_app_area(void) {
    uint8_t *px = (uint8_t *)(uintptr_t)DHW_FB_GPA;
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H * 4u;
    const size_t end = (size_t)DHW_FB_BYTES;
    for (size_t i = start; i < end; i += 4u) {
        px[i] = (uint8_t)(((unsigned)px[i] * 90u) >> 8);
        px[i + 1] = (uint8_t)(((unsigned)px[i + 1] * 90u) >> 8);
        px[i + 2] = (uint8_t)(((unsigned)px[i + 2] * 90u) >> 8);
        px[i + 3] = 255u;
    }
}

/* Draw layer-3 TCB secure consent overlay card at full luminance. */
static void draw_consent_overlay(int granted) {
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

/* Blank 100% of app region [0, 1280) x [40, 800) to opaque black (0, 0, 0, 255). */
static uint64_t blank_app_region_100pct(void) {
    uint32_t *fb = guest_fb();
    const uint32_t black = rgba_le(0, 0, 0);
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H;
    const size_t total = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    for (size_t i = start; i < total; ++i) fb[i] = black;
    return (uint64_t)(total - start);
}

/* Count non-black pixels in app region [0, 1280) x [40, 800). */
static uint64_t count_app_nonblack(void) {
    const uint32_t *fb = guest_fb();
    const uint32_t black = rgba_le(0, 0, 0);
    const size_t start = (size_t)DHW_SCREEN_W * (size_t)DHW_STRIP_H;
    const size_t total = (size_t)DHW_SCREEN_W * (size_t)DHW_SCREEN_H;
    uint64_t cnt = 0;
    for (size_t i = start; i < total; ++i) {
        if (fb[i] != black) ++cnt;
    }
    return cnt;
}

static int poll_input_event(uint32_t *type, uint32_t *code, uint32_t *val, uint32_t *time_ms) {
    uint32_t st = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_STATUS);
    if ((st & DHW_INP_ST_READY) == 0u) return 0;
    *type = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TYPE);
    *code = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_CODE);
    *val = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_VAL);
    *time_ms = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TIME_MS);
    mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_POP, 1u);
    return 1;
}

static void gpu_commit(uint32_t tag) {
    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_TAG, tag);
}

static const StripSlot idle_slots[3] = {
    {0, "camera", ""},
    {0, "microphone", ""},
    {0, "speaker", ""}
};

/* Scenario A: Unlocked 1280x800 desktop scanout with byte-exact TCB strip + live app windows. */
static void run_guest_scenario_a(void) {
    draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_UNLOCKED_A);

    uint64_t sfnv = fnv52_strip();
    uint64_t app_nb = count_app_nonblack();
    uint32_t flushes = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_COUNT);
    serial_puts("DESKTOP_HW_SCEN_A ok=1 w=1280 h=800 strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts(" app_nonblack=");
    serial_put_u64(app_nb);
    serial_puts(" flushes=");
    serial_put_u64(flushes);
    serial_puts("\n");
}

static int has_competing_key_held(const uint8_t key_held[256], uint32_t allow_code) {
    for (uint32_t k = 0; k < 256u; ++k) {
        if (k != allow_code && key_held[k] != 0u) return 1;
    }
    return 0;
}

/* Scenario B: VirtIO-Input 400ms quiet-window consent inside guest (reject premature/unfocused Enter, commit post-400ms). */
static void run_guest_scenario_b(uint32_t quiet_ms) {
    draw_unlocked_desktop_apps();
    dim_app_area();
    draw_consent_overlay(0);
    draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
    gpu_commit(DHW_TAG_CONSENT_PEND);

    uint32_t overlay_commit_ms = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_CLOCK_MS);
    uint32_t last_anchor_ms = overlay_commit_ms;
    int have_focus_anchor = 0;
    uint8_t key_held[256];
    memset(key_held, 0, sizeof(key_held));

    uint32_t premature_rejects = 0;
    uint32_t allow_commits = 0;
    uint32_t allow_elapsed_ms = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
            uint32_t dt = (ev_ms >= last_anchor_ms) ? (ev_ms - last_anchor_ms) : 0u;
            uint32_t dt_ov = (ev_ms >= overlay_commit_ms) ? (ev_ms - overlay_commit_ms) : 0u;
            if (!have_focus_anchor) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=no_focus_anchor elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (ev_ms < overlay_commit_ms || dt < quiet_ms || dt_ov < quiet_ms) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=quiet_window elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (has_competing_key_held(key_held, DHW_KEY_ENTER)) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=competing_held elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (allow_commits == 0u) {
                ++allow_commits;
                allow_elapsed_ms = dt;
                draw_consent_overlay(1);
                draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
                gpu_commit(DHW_TAG_CONSENT_ALLOW);
                serial_puts("DESKTOP_HW_CONSENT_ALLOW elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            }
            key_held[DHW_KEY_ENTER] = 1u;
            if (ev_ms > last_anchor_ms) last_anchor_ms = ev_ms;
        } else {
            if (ev_type == DHW_EV_KEY) {
                if (ev_code == DHW_KEY_TAB) have_focus_anchor = 1;
                if (ev_code < 256u) key_held[ev_code] = (ev_val != 0u) ? 1u : 0u;
            }
            if (ev_ms > last_anchor_ms) last_anchor_ms = ev_ms;
        }
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_B ok=");
    serial_put_u64((premature_rejects >= 1u && allow_commits == 1u) ? 1u : 0u);
    serial_puts(" overlay_commit_ms=");
    serial_put_u64(overlay_commit_ms);
    serial_puts(" premature_rejects=");
    serial_put_u64(premature_rejects);
    serial_puts(" allow_commits=");
    serial_put_u64(allow_commits);
    serial_puts(" allow_elapsed_ms=");
    serial_put_u64(allow_elapsed_ms);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

/* Execute live P8 lock fence + wctr anti-rollback + 100% app-region blanking inside guest. */
static int execute_guest_lock_barrier(uint32_t *wctr_before_out, uint32_t *wctr_after_out,
                                      uint32_t *rb_rejects_out, uint64_t *blanked_out) {
    uint32_t w0 = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_WCTR_CUR);
    *wctr_before_out = w0;

    /* Anti-rollback verification inside guest: stale wctr (equal and less) MUST be rejected. */
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0);
    uint32_t st_eq = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    if (w0 > 0u) {
        mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0 - 1u);
    } else {
        mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, 0u);
    }
    uint32_t st_lt = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);

    /* Monotonic forward seal: w0 + 1 MUST succeed. */
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_SEAL_WCTR, w0 + 1u);
    uint32_t st_ok = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_STATUS);
    uint32_t w1 = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_WCTR_CUR);
    uint32_t rb = mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_ROLLBACK_CNT);

    /* Blank 100% of [0, 1280) x [40, 800) and latch LOCKED TCB strip. */
    uint64_t blanked = blank_app_region_100pct();
    draw_tcb_strip(1, "Secure: Unlock", "AlienOS Display for AlienOS Display", idle_slots, "12:01");
    mmio_w32(DHW_KS_MMIO_BASE + DHW_KS_REG_LOCK_ACK, w1);
    gpu_commit(DHW_TAG_LOCKED_C);

    *wctr_after_out = w1;
    *rb_rejects_out = rb;
    *blanked_out = blanked;

    return (st_eq == DHW_KS_ERR_ROLLBACK && st_lt == DHW_KS_ERR_ROLLBACK &&
            st_ok == DHW_KS_OK && w1 == w0 + 1u && rb >= 2u &&
            blanked == (uint64_t)DHW_APP_PIXELS && count_app_nonblack() == 0ull);
}

/* Scenario C: Live SAK trigger -> P8 wctr anti-rollback + 100% app blanking + LOCKED strip. */
static void run_guest_scenario_c(void) {
    draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_UNLOCKED_A);
    uint64_t pre_nb = count_app_nonblack();

    int sak_seen = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;
    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_SYSRQ && ev_val == 1u) {
            sak_seen = 1;
            break;
        }
    }

    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0;
    int lock_ok = 0;
    if (sak_seen && pre_nb > 0ull) {
        lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked);
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_C ok=");
    serial_put_u64(lock_ok ? 1u : 0u);
    serial_puts(" pre_nonblack=");
    serial_put_u64(pre_nb);
    serial_puts(" wctr_before=");
    serial_put_u64(w0);
    serial_puts(" wctr_after=");
    serial_put_u64(w1);
    serial_puts(" rollback_rejects=");
    serial_put_u64(rb);
    serial_puts(" blanked_px=");
    serial_put_u64(blanked);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

#define DHW_MAX_UNLOCK_ATTEMPTS 8u

/* Scenario D: Start locked (100% blanked), reject wrong/overflow passphrase, unlock on valid passphrase & restore apps. */
static void run_guest_scenario_d(void) {
    draw_unlocked_desktop_apps();
    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0;
    int lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked);

    uint8_t pass_buf[64];
    size_t pass_len = 0;
    int pass_overflow = 0;
    int locked_out = 0;
    uint32_t unlock_rejects = 0;
    int unlocked = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_CHAR && ev_val == 1u) {
            if (pass_len < sizeof(pass_buf)) {
                pass_buf[pass_len++] = (uint8_t)(ev_code & 0xFFu);
            } else {
                pass_overflow = 1;
            }
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
            if (!unlocked) {
                if (locked_out || unlock_rejects >= DHW_MAX_UNLOCK_ATTEMPTS) {
                    locked_out = 1;
                    ++unlock_rejects;
                    serial_puts("DESKTOP_HW_UNLOCK_LOCKOUT attempt=");
                    serial_put_u64(unlock_rejects);
                    serial_puts("\n");
                } else if (pass_overflow == 0 && passphrase_matches(pass_buf, pass_len)) {
                    unlocked = 1;
                    draw_unlocked_desktop_apps();
                    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:02");
                    gpu_commit(DHW_TAG_UNLOCKED_D);
                } else {
                    ++unlock_rejects;
                    if (unlock_rejects >= DHW_MAX_UNLOCK_ATTEMPTS) locked_out = 1;
                    serial_puts("DESKTOP_HW_UNLOCK_REJECT attempt=");
                    serial_put_u64(unlock_rejects);
                    if (pass_overflow) serial_puts(" reason=overflow");
                    serial_puts("\n");
                }
            }
            secure_zero(pass_buf, sizeof(pass_buf));
            pass_len = 0;
            pass_overflow = 0;
        }
    }
    secure_zero(pass_buf, sizeof(pass_buf));

    uint64_t post_nb = count_app_nonblack();
    uint64_t sfnv = fnv52_strip();
    int ok = (lock_ok && unlock_rejects >= 1u && unlocked == 1 && post_nb > 0ull);
    serial_puts("DESKTOP_HW_SCEN_D ok=");
    serial_put_u64(ok ? 1u : 0u);
    serial_puts(" unlock_rejects=");
    serial_put_u64(unlock_rejects);
    serial_puts(" unlocked=");
    serial_put_u64(unlocked ? 1u : 0u);
    serial_puts(" post_nonblack=");
    serial_put_u64(post_nb);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

void guest_main(void) {
    const DhwBootInfo *bi = (const DhwBootInfo *)(uintptr_t)DHW_BOOTINFO_GPA;
    if (bi->magic != DHW_BOOTINFO_MAGIC) {
        serial_puts("DESKTOP_HW_ERR bad_bootinfo_magic\n");
        return;
    }
    if (mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_MAGIC) != DHW_VIRTIO_MAGIC ||
        mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_DEVICE_ID) != DHW_VIRTIO_DEV_GPU ||
        mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_MAGIC) != DHW_VIRTIO_MAGIC ||
        mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_DEVICE_ID) != DHW_VIRTIO_DEV_INPUT ||
        mmio_r32(DHW_KS_MMIO_BASE + DHW_KS_REG_MAGIC) != DHW_KS_MAGIC) {
        serial_puts("DESKTOP_HW_ERR device_probe_failed\n");
        return;
    }

    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FB_GPA, (uint32_t)DHW_FB_GPA);
    serial_puts("DESKTOP_HW_BOOT mode=1280x800 scenario=");
    serial_put_u64(bi->scenario);
    serial_puts("\n");

    uint32_t qms = bi->quiet_window_ms ? bi->quiet_window_ms : 400u;
    switch (bi->scenario) {
    case DHW_SCEN_A:
        run_guest_scenario_a();
        break;
    case DHW_SCEN_B:
        run_guest_scenario_b(qms);
        break;
    case DHW_SCEN_C:
        run_guest_scenario_c();
        break;
    case DHW_SCEN_D:
        run_guest_scenario_d();
        break;
    default:
        serial_puts("DESKTOP_HW_ERR unknown_scenario\n");
        return;
    }
    serial_puts("DESKTOP_HW_OK\n");
}
