/* examples/alienpic/studio/studio_db_v10_parity.c -- Opt-in AlienPic Studio v10
 * native C11 shell smoke & cross-language CRC32C/ADMF wire parity harness
 * linking directly against ext/db_mobile/core/ (adm_core.c, adm_store_posix.c, adm_crc32c_simd.c)
 * plus pure-Alien lib/db_mobile/host_codec_native.aln (host_codec_native.o).
 *
 * Certifies:
 *   1. Native C11 POSIX shell smoke lifecycle (adm_shell_create_with_ops invoking lib_init,
 *      detect_class, free_space, random_bytes, boot_id contract, profile_level, destroy -> lib_shutdown).
 *   2. AlienTouch touch.bridge.db.v1 contract (adm_bridge_validate_store_id &
 *      adm_bridge_emit_hint positive delivery + fail-closed negative rejections).
 *   3. Cross-language Castagnoli CRC32C (RFC 3720 0xE3069283 + AlienPic caption 0xCB3E393E)
 *      and canonical ADMF (.write-failed) binary wire bytes emitted for exact byte-for-byte
 *      comparison against ext/db_mobile/web/admp_codec.mjs. */
#define _POSIX_C_SOURCE 200809L
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "adm_core.h"

static int g_init_calls = 0;
static int g_shutdown_calls = 0;

static int32_t stub_lib_init(void) { g_init_calls++; return ADM_OK; }
static int32_t stub_thread_detach(void) { return ADM_OK; }
static int32_t stub_lib_shutdown(void) { g_shutdown_calls++; return ADM_OK; }
static const char *stub_last_error(void) { return ""; }
static int64_t stub_profile_level(void) { return 3; /* PROFILE_FULL */ }
static int64_t stub_serve_loop(void *ctx) { (void)ctx; return ADM_OK; }

typedef struct {
    int calls;
    char store_id[128];
    char query_tag[128];
    uint64_t gen;
} HintCapture;

static void on_live_hint(void *user_ctx, const char *store_id, const char *query_tag, uint64_t gen) {
    HintCapture *hc = (HintCapture *)user_ctx;
    hc->calls++;
    if (store_id != NULL) {
        size_t n = strlen(store_id);
        if (n >= sizeof(hc->store_id)) n = sizeof(hc->store_id) - 1;
        memcpy(hc->store_id, store_id, n);
        hc->store_id[n] = '\0';
    }
    if (query_tag != NULL) {
        size_t n = strlen(query_tag);
        if (n >= sizeof(hc->query_tag)) n = sizeof(hc->query_tag) - 1;
        memcpy(hc->query_tag, query_tag, n);
        hc->query_tag[n] = '\0';
    }
    hc->gen = gen;
}

static void wr_u16_le(uint8_t *p, uint16_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8) & 0xFFU);
}
static void wr_u32_le(uint8_t *p, uint32_t v) {
    p[0] = (uint8_t)(v & 0xFFU);
    p[1] = (uint8_t)((v >> 8) & 0xFFU);
    p[2] = (uint8_t)((v >> 16) & 0xFFU);
    p[3] = (uint8_t)((v >> 24) & 0xFFU);
}

static int fail(const char *msg, int code) {
    fprintf(stderr, "[FAIL] studio_db_v10_parity: %s (rc=%d)\n", msg, code);
    return 1;
}

int main(int argc, char **argv) {
    if (argc < 2 || argv[1] == NULL || argv[1][0] == '\0') {
        return fail("usage: studio_db_v10_parity <scratch_dir>", 2);
    }
    const char *root_dir = argv[1];

    /* 1. Native C11 shell smoke lifecycle + host queries. */
    AdmConfig cfg;
    memset(&cfg, 0, sizeof(cfg));
    cfg.root_dir = root_dir;
    cfg.container_dir = root_dir;
    cfg.process_budget_bytes = 8U * 1024U * 1024U;
    cfg.max_open_slots = 4U;

    AdmEngineOps ops;
    ops.lib_init = stub_lib_init;
    ops.thread_detach = stub_thread_detach;
    ops.lib_shutdown = stub_lib_shutdown;
    ops.last_error = stub_last_error;
    ops.profile_level = stub_profile_level;
    ops.serve_loop = stub_serve_loop;

    AdmShell *shell = NULL;
    int32_t rc = adm_shell_create_with_ops(&cfg, &ops, &shell);
    if (rc != ADM_OK || shell == NULL) return fail("adm_shell_create_with_ops", rc);
    if (g_init_calls != 1) return fail("expected lib_init called once", g_init_calls);

    int32_t dur_cls = -1;
    rc = adm_shell_detect_class(shell, &dur_cls);
    if (rc != ADM_OK || dur_cls < 0 || dur_cls > 2) return fail("adm_shell_detect_class", rc);

    uint64_t free_b = UINT64_MAX;
    rc = adm_shell_free_space(shell, &free_b);
    if (rc != ADM_OK) return fail("adm_shell_free_space", rc);
    (void)free_b;

    uint8_t rnd[32];
    memset(rnd, 0, sizeof(rnd));
    rc = adm_shell_random_bytes(rnd, sizeof(rnd));
    if (rc != ADM_OK) return fail("adm_shell_random_bytes", rc);
    int all_zero = 1;
    for (size_t i = 0; i < sizeof(rnd); i++) {
        if (rnd[i] != 0) all_zero = 0;
    }
    if (all_zero) return fail("adm_shell_random_bytes returned all zero", -1);

    char boot_id[160];
    memset(boot_id, 0x5A, sizeof(boot_id));
    int32_t boot_known = -1;
    rc = adm_shell_boot_id(shell, boot_id, sizeof(boot_id), &boot_known);
    if (rc != ADM_OK || (boot_known != 0 && boot_known != 1)) return fail("adm_shell_boot_id", rc);
    size_t blen = strnlen(boot_id, sizeof(boot_id));
    if (blen >= sizeof(boot_id)) return fail("boot_id not NUL-terminated", -1);
    if (boot_known == 1 && (blen == 0 || blen > 128U)) return fail("boot_known==1 invalid length", (int)blen);
    if (boot_known == 0 && blen != 0) return fail("boot_known==0 expected empty boot_id", (int)blen);

    if (adm_db_profile_level(shell) != 3) return fail("adm_db_profile_level != 3", adm_db_profile_level(shell));

    /* 2. AlienTouch touch.bridge.db.v1 hint contract (positive + fail-closed negative). */
    HintCapture hc;
    memset(&hc, 0, sizeof(hc));
    if (adm_bridge_validate_store_id("alienpic_photos") != ADM_OK) return fail("valid store_id rejected", -1);
    if (adm_bridge_validate_store_id("") == ADM_OK) return fail("empty store_id accepted", -1);
    if (adm_bridge_validate_store_id("../escape") == ADM_OK) return fail("traversal store_id accepted", -1);
    if (adm_bridge_validate_store_id(NULL) == ADM_OK) return fail("NULL store_id accepted", -1);

    rc = adm_bridge_emit_hint("alienpic_photos", "feed_search", 42ULL, on_live_hint, &hc);
    if (rc != ADM_OK || hc.calls != 1 || strcmp(hc.store_id, "alienpic_photos") != 0 ||
        strcmp(hc.query_tag, "feed_search") != 0 || hc.gen != 42ULL) {
        return fail("positive adm_bridge_emit_hint mismatch", rc);
    }
    if (adm_bridge_emit_hint("../escape", "feed_search", 43ULL, on_live_hint, &hc) == ADM_OK || hc.calls != 1) {
        return fail("bad store_id must not invoke hint callback", -1);
    }
    if (adm_bridge_emit_hint("alienpic_photos", "", 44ULL, on_live_hint, &hc) == ADM_OK || hc.calls != 1) {
        return fail("empty query_tag must not invoke hint callback", -1);
    }
    if (adm_bridge_emit_hint("alienpic_photos", NULL, 45ULL, on_live_hint, &hc) == ADM_OK || hc.calls != 1) {
        return fail("NULL query_tag must not invoke hint callback", -1);
    }

    /* 3. Castagnoli CRC32C RFC 3720 check vector + AlienPic metadata digest + canonical ADMF wire fixture. */
    const char *rfc_vec = "123456789";
    uint32_t rfc_crc = adm_crc32c((const uint8_t *)rfc_vec, 9U);
    if (rfc_crc != 0xE3069283U) return fail("RFC 3720 CRC32C mismatch", (int)rfc_crc);

    const char *ap_rec = "alienpic:mars:photo_1:olympus_mons";
    uint32_t ap_crc = adm_crc32c((const uint8_t *)ap_rec, strlen(ap_rec));
    if (ap_crc != 0xCB3E393EU) return fail("AlienPic caption CRC32C mismatch", (int)ap_crc);

    /* Canonical ADMF (.write-failed) binary wire record built via native adm_crc32c for byte-exact Web comparison. */
    const char *ed_id = "0123456789abcdef";
    const char *enc_name = "alienpic_photos-v10";
    const char *b_id = "boot-studio-v10";
    uint16_t nl = (uint16_t)strlen(enc_name);
    uint16_t bl = (uint16_t)strlen(b_id);
    size_t body_len = 32U + (size_t)nl + (size_t)bl;
    uint8_t admf[256];
    memcpy(admf, "ADMF", 4U);
    wr_u32_le(admf + 4U, 1U);
    admf[8] = 1U; admf[9] = 0U; admf[10] = 0U; admf[11] = 0U;
    wr_u16_le(admf + 12U, nl);
    wr_u16_le(admf + 14U, bl);
    memcpy(admf + 16U, ed_id, 16U);
    memcpy(admf + 32U, enc_name, nl);
    memcpy(admf + 32U + nl, b_id, bl);
    wr_u32_le(admf + body_len, adm_crc32c(admf, body_len));

    rc = adm_shell_destroy(shell);
    if (rc != ADM_OK) return fail("adm_shell_destroy", rc);
    if (g_shutdown_calls != 1) return fail("expected lib_shutdown called once", g_shutdown_calls);

    printf("CRC32C_RFC=%08x\nCRC32C_AP=%08x\nADMF_HEX=", rfc_crc, ap_crc);
    for (size_t i = 0; i < body_len + 4U; i++) printf("%02x", admf[i]);
    printf("\n");
    return 0;
}
