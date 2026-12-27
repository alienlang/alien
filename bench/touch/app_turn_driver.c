/* bench/touch/app_turn_driver.c -- Timed app-only turn driver for the native
 * codegen benchmark, in bytecode and C11 AOT builds.
 *
 * It does exactly what the Swift and Kotlin drivers beside it do: read the
 * shared ATSC script, boot the module, then step and commit every turn in
 * order, requiring each one to succeed. Sample requests are skipped, because
 * sampling rows for a trace is parity work. Nothing is serialized and no
 * oracle code is linked, so the rows time the app and its engine rather than
 * our test harness. The parity oracle still verifies the same script once,
 * untimed, before any of this is measured.
 *
 * Usage: driver <script.atsc> [app.ambc] */
#include <stddef.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "app_host_common.h"

#ifdef AM_TURN_DRIVER_AOT
extern const AmAotVTable app_vtable;
#endif

static uint8_t *slurp(const char *path, size_t *len) {
    FILE *f = fopen(path, "rb");
    if (f == NULL) return NULL;
    if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return NULL; }
    long n = ftell(f);
    if (n < 0 || fseek(f, 0, SEEK_SET) != 0) { fclose(f); return NULL; }
    uint8_t *b = (uint8_t *)malloc((size_t)n + 1U);
    if (b == NULL || fread(b, 1, (size_t)n, f) != (size_t)n) { free(b); fclose(f); return NULL; }
    fclose(f);
    *len = (size_t)n;
    return b;
}

/* One turn through the shared step, then acknowledge its effects. */
static bool run_turn(AmApp *app, const uint8_t *body, size_t n) {
    const uint8_t *ef = NULL;
    uint32_t ef_len = 0;
    return app_run_turn(app, body, n, NULL, NULL) &&
           am_app_read_effects(app, &ef, &ef_len) == AM_OK &&
           (ef_len == 0 || am_app_ack_effects(app) == AM_OK);
}

int main(int argc, char **argv) {
    if (argc < 2) return 2;
    size_t len = 0;
    uint8_t *sc = slurp(argv[1], &len);
    if (sc == NULL || len < 8 || memcmp(sc, "ATSC", 4) != 0) { free(sc); return 1; }
    AmApp *app = am_app_create_with_config_profile(AM_PROFILE_UI_V1, 63U, &AM_SLAB_MAX);
    if (app == NULL) { free(sc); return 1; }
    bool ok = false;
    uint8_t *bc = NULL;
#ifdef AM_TURN_DRIVER_AOT
    ok = am_app_register_aot(app, &app_vtable) == AM_OK;
#else
    size_t bc_len = 0;
    bc = argc >= 3 ? slurp(argv[2], &bc_len) : NULL;
    ok = bc != NULL && am_app_load_bytecode(app, bc, bc_len) == AM_OK;
#endif
    size_t pos = 8;
    for (uint32_t turn = 0, count = ok ? am_rd_u32(sc + 4) : 0; ok && turn < count; ++turn) {
        if (len - pos < 5 || sc[pos] != 1) { ok = false; break; }
        uint32_t blen = am_rd_u32(sc + pos + 1);
        pos += 5;
        if (blen > len - pos) { ok = false; break; }
        ok = run_turn(app, sc + pos, blen);
        pos += blen;
        /* Skip the sample requests the parity trace asks for. */
        if (ok && len - pos < 4) ok = false;
        uint32_t lists = ok ? am_rd_u32(sc + pos) : 0;
        pos += ok ? 4 : 0;
        for (uint32_t i = 0; ok && i < lists; ++i) {
            if (len - pos < 8) { ok = false; break; }
            uint32_t rows = am_rd_u32(sc + pos + 4);
            pos += 8;
            if (rows > (len - pos) / 4U) ok = false;
            else pos += 4U * rows;
        }
    }
    am_app_destroy(app);
    free(bc);
    free(sc);
    return ok ? 0 : 1;
}
