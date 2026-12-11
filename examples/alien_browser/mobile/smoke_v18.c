/* examples/alien_browser/mobile/smoke_v18.c -- Native AOT C smoke test for AlienBrowser V18 Mobile Engine.
 * Links directly against `mobile_v18_engine.o` (`--lib --out-obj --caps none --strict-types`, zero WebView).
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

extern int64_t ab_mobile_v18_rrect_hit(int64_t bw, int64_t bh, int64_t tl, int64_t tr,
                                       int64_t br, int64_t bl, int64_t px, int64_t py);
extern int64_t ab_mobile_v18_clip_depth_hit(int64_t depth);
extern int64_t ab_mobile_v18_composed_reach(int64_t blur, int64_t spread, int64_t ox,
                                            int64_t oy, int64_t dpr_q4);
extern int64_t ab_mobile_v18_scroll_reuse(int64_t old_sy, int64_t new_sy, int64_t dpr_q4,
                                          int64_t bh, int64_t has_ov);
extern int64_t ab_mobile_v18_bidi_strip_len(void);
extern int64_t ab_mobile_v18_rp_ok(int64_t mode);
extern int64_t ab_mobile_v18_eval_calc(int64_t vw, int64_t vh, int64_t ref_px);

static int fails = 0;
static void check_eq(const char *name, int64_t got, int64_t want) {
    if (got != want) {
        fprintf(stderr, "[FAIL] %s: got=%lld want=%lld\n", name, (long long)got, (long long)want);
        fails++;
    } else {
        printf("[PASS] %s (%lld)\n", name, (long long)got);
    }
}

int main(void) {
    /* 1. Circular border-radius Q16 SDF: center inside, corner (1,1) clipped outside r=24 */
    check_eq("rrect_center_inside", ab_mobile_v18_rrect_hit(100, 100, 24, 24, 24, 24, 50, 50), 1);
    check_eq("rrect_corner_clipped", ab_mobile_v18_rrect_hit(100, 100, 24, 24, 24, 24, 1, 1), 0);

    /* 2. Ancestor clip stack fail-closed at depth > 8 (#85) */
    check_eq("clip_depth_8_ok", ab_mobile_v18_clip_depth_hit(8), 1);
    check_eq("clip_depth_9_clipped_out", ab_mobile_v18_clip_depth_hit(9), 0);

    /* 3. DPR-scaled composed blur/shadow reach (#89): <= 96 passes, > 96 fails closed (-1) */
    check_eq("reach_2x_legal", ab_mobile_v18_composed_reach(8, 4, 2, 0, 32), 60);
    check_eq("reach_3x_overflow", ab_mobile_v18_composed_reach(12, 4, 4, 0, 48), -1);

    /* 4. Integral-row scroll shift reuse (#89): 2x DPR exact shift reuses; fractional 1.5x or overlay rejects */
    check_eq("scroll_reuse_2x_integral", ab_mobile_v18_scroll_reuse(0, 10, 32, 800, 0), 780);
    check_eq("scroll_reuse_1_5x_nonintegral", ab_mobile_v18_scroll_reuse(0, 1, 24, 800, 0), 0);
    check_eq("scroll_reuse_overlay_blocked", ab_mobile_v18_scroll_reuse(0, 10, 32, 800, 1), 0);

    /* 5. Chrome Bidi_Control stripping removes U+202E/U+202C Trojan Source controls (#86) */
    check_eq("chrome_bidi_strip_len", ab_mobile_v18_bidi_strip_len(), 15);

    /* 6. WebAuthn V18 exact-host non-IP RP-ID + PSL + HTTPS + top-level enforcement (#82) */
    check_eq("webauthn_rp_exact_ok", ab_mobile_v18_rp_ok(0), 1);
    check_eq("webauthn_rp_github_io_denied", ab_mobile_v18_rp_ok(1), 0);
    check_eq("webauthn_rp_http_denied", ab_mobile_v18_rp_ok(2), 0);
    check_eq("webauthn_rp_ip_denied", ab_mobile_v18_rp_ok(3), 0);
    check_eq("webauthn_rp_iframe_denied", ab_mobile_v18_rp_ok(4), 0);

    /* 7. V17 CSS calc parity */
    check_eq("v17_calc_parity", ab_mobile_v18_eval_calc(390, 844, 390), 358);

    if (fails > 0) {
        fprintf(stderr, "smoke_v18 FAILED (%d failures)\n", fails);
        return 1;
    }
    printf("smoke_v18 PASS (16/16 checks)\n");
    return 0;
}
