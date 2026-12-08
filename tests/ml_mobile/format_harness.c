/* Structural validation harness for tests/ml_mobile/test_format.aln. It reads a fixture file of packages, each
 * a little-endian u32 total length, a u32 stored length and the stored bytes; the package is those bytes
 * followed by zeros up to its total length (the test packages hold zeros after their structural sections, which
 * keeps the fixture file small). It prints one line per package: its index, the status (0 or AMPK_ERR_FORMAT),
 * the rule that rejected it (AMPK_CHK_*) and where. The prefix is validated first (Section 7.3, step 2), then
 * TENSORS (step 6). Usage: format_harness FIXTURES [--wasm32] */
#include "harness_io.h"

#include "ampk_validate.h"

static char *g_buf;

/* One reconstructed package (the test packages stay far below this). */
#define PKG_MAX (16u << 20)
static uint8_t g_pkg[PKG_MAX];

static void put_line(uint64_t idx, int rc, uint32_t check, uint64_t where) {
    hx_put_dec(1, idx);
    hx_puts(1, " ");
    hx_put_dec(1, (uint64_t)rc);
    hx_puts(1, " ");
    hx_put_dec(1, check);
    hx_puts(1, " ");
    hx_put_dec(1, where);
    hx_puts(1, "\n");
}

/* Validate one package of n bytes at p. */
static void run_one(uint64_t idx, const uint8_t *p, uint64_t n, int wasm32) {
    ampk_prefix_info pi;
    ampk_diag d;
    static uint8_t prefix[AMPK_PREFIX_BYTES];
    if (n < AMPK_PREFIX_BYTES) {
        put_line(idx, AMPK_ERR_FORMAT, AMPK_CHK_FILE_SIZE, n);
        return;
    }
    for (uint32_t i = 0; i < AMPK_PREFIX_BYTES; i++) prefix[i] = p[i];
    int rc = ampk_validate_prefix(prefix, n, wasm32, &pi, &d);
    if (rc == AMPK_OK) {
        const ampk_section *ts = &pi.sec[pi.idx[AMPK_SEC_TENSORS]];
        rc = ampk_validate_tensors(p + ts->offset, ts->size, &pi, &d);
    }
    put_line(idx, rc, d.check, d.where);
}

int hx_main(int argc, char **argv) {
    int wasm32 = argc == 3 && argv[2][0] == '-' && argv[2][1] == '-' && argv[2][2] == 'w';
    if (argc < 2 || argc > 3 || (argc == 3 && !wasm32)) {
        hx_puts(2, "usage: format_harness FIXTURES [--wasm32]\n");
        return 2;
    }
    long len = hx_read_file(argv[1], &g_buf);
    if (len < 0) {
        hx_puts(2, "[FAIL] cannot read the fixture file\n");
        return 2;
    }
    const uint8_t *b = (const uint8_t *)g_buf;
    uint64_t pos = 0, idx = 0, size = (uint64_t)len;
    while (pos < size) {
        if (size - pos < 8) {
            hx_puts(2, "[FAIL] truncated fixture header\n");
            return 2;
        }
        uint64_t total = ampk_le32(b + pos), stored = ampk_le32(b + pos + 4);
        pos += 8;
        if (stored > size - pos || stored > total || total > PKG_MAX) {
            hx_puts(2, "[FAIL] malformed fixture record\n");
            return 2;
        }
        for (uint64_t i = 0; i < total; i++) g_pkg[i] = i < stored ? b[pos + i] : 0;
        run_one(idx, g_pkg, total, wasm32);
        pos += stored;
        idx++;
    }
    return 0;
}
