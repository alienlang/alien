/* Structural validation harness for tests/ml_mobile/test_format.aln and tests/run_sanitizers_test.aln. A fixture
 * file is a sequence of records, each holding exactly the parts the validator reads (Section 7.3: open copies
 * them into the slab before validating them):
 *   u32 mode      0: the prefix (step 2), then the TENSORS bytes (step 6) when the prefix is accepted;
 *                 1: the prefix only
 *   u32 wasm32    1 selects the 2^32 file limit
 *   u64 observed  the file size the prefix is checked against
 *   u32 plen      prefix bytes stored, at most 1,152 (a shorter file's prefix is zero padded)
 *   u32 tlen      TENSORS bytes stored
 *   plen prefix bytes, then tlen TENSORS bytes
 * Natively every record is validated twice, its parts first ending where a guard page begins and then starting
 * where one ends, so any read past either end of either part faults; the two verdicts must agree, and a host
 * without guard pages fails. wasm32 has none and uses static buffers. The harness prints one line per record:
 * its index, the status (0 or AMPK_ERR_FORMAT), the rule that rejected it (AMPK_CHK_*) and where. With EXPECTED
 * (the verdict lines without the index, one per record) it compares instead and prints one PASS line, or exits
 * 1 after a FAIL line naming the first differing record. --canary lead|trail reads one byte before or after a
 * guarded buffer and must die on the guard page.
 * Usage: format_harness FIXTURES [EXPECTED] | format_harness --canary lead|trail */
#include "harness_io.h"

#include "ampk_validate.h"

/* The largest TENSORS section the caps admit: header, 16,384 tensor entries and 1,024 span entries. */
#define TENSORS_CAP (AMPK_TENSORS_HEADER + AMPK_TENSOR_ENTRY * AMPK_TENSOR_COUNT_MAX + AMPK_SPAN_ENTRY * AMPK_SPAN_COUNT_MAX)

#if defined(__wasm__)
#define HAVE_GUARDS 0
#else
#define HAVE_GUARDS 1
#endif

static uint8_t g_prefix_static[AMPK_PREFIX_BYTES];
static uint8_t g_tensors_static[TENSORS_CAP];

/* The four part buffers: prefix and TENSORS, each against a trailing and a leading guard. */
typedef struct {
    uint8_t *p_trail, *p_lead, *t_trail, *t_lead;
} parts_bufs;

static int streq(const char *a, const char *b) {
    while (*a && *a == *b) {
        a++;
        b++;
    }
    return *a == *b;
}

/* The verdict text of a record: "status check where". */
static void put_verdict(int fd, int rc, uint32_t check, uint64_t where) {
    hx_put_dec(fd, (uint64_t)rc);
    hx_puts(fd, " ");
    hx_put_dec(fd, check);
    hx_puts(fd, " ");
    hx_put_dec(fd, where);
}

/* Whether the decimal text at *pos (advancing it past one trailing separator) equals v. */
static int take_dec(const char *s, uint64_t n, uint64_t *pos, uint64_t v) {
    uint64_t x = 0, i = *pos;
    if (i >= n || s[i] < '0' || s[i] > '9') return 0;
    while (i < n && s[i] >= '0' && s[i] <= '9') {
        x = x * 10u + (uint64_t)(s[i] - '0');
        i++;
    }
    if (i < n && (s[i] == ' ' || s[i] == '\n')) i++;
    *pos = i;
    return x == v;
}

/* Validate one record's parts placed in pbuf (1,152 bytes, the prefix zero padded) and at t (tlen bytes). */
static int run_parts(const uint8_t *pre, uint32_t plen, const uint8_t *ten, uint32_t tlen, uint32_t mode, int wasm32,
                     uint64_t observed, uint8_t *pbuf, uint8_t *t, ampk_diag *d) {
    ampk_prefix_info pi;
    for (uint32_t i = 0; i < AMPK_PREFIX_BYTES; i++) pbuf[i] = i < plen ? pre[i] : 0;
    int rc = ampk_validate_prefix(pbuf, observed, wasm32, &pi, d);
    if (rc != AMPK_OK || mode == 1) return rc;
    for (uint32_t i = 0; i < tlen; i++) t[i] = ten[i];
    return ampk_validate_tensors(t, tlen, &pi, d);
}

/* Validate a record against the trailing guards and, natively, against the leading guards; -1 when the two
 * placements disagree. */
static int run_record(const uint8_t *pre, uint32_t plen, const uint8_t *ten, uint32_t tlen, uint32_t mode, int wasm32,
                      uint64_t observed, const parts_bufs *b, ampk_diag *d) {
    int rc = run_parts(pre, plen, ten, tlen, mode, wasm32, observed, b->p_trail, b->t_trail + (TENSORS_CAP - tlen), d);
    if (!HAVE_GUARDS) return rc;
    ampk_diag d2;
    int rc2 = run_parts(pre, plen, ten, tlen, mode, wasm32, observed, b->p_lead, b->t_lead, &d2);
    return rc2 == rc && d2.check == d->check && d2.where == d->where ? rc : -1;
}

/* Read one byte before (lead) or after (trail) a guarded buffer; returning means the guard did not fault. */
static int canary(const char *which) {
    int lead = streq(which, "lead");
    if (!lead && !streq(which, "trail")) {
        hx_puts(2, "usage: format_harness --canary lead|trail\n");
        return 2;
    }
    volatile uint8_t *p = lead ? hx_guarded_lead(64) : hx_guarded(64);
    if (p == 0) {
        hx_puts(2, "[FAIL] format harness canary: no guard page\n");
        return 2;
    }
    uint8_t x = lead ? p[-1] : p[64];
    hx_puts(2, "[FAIL] format harness canary: the guard page did not fault\n");
    return 1 + (x & 0);
}

/* The guarded part buffers; 0 when a native platform cannot provide one. */
static int part_buffers(parts_bufs *b) {
    b->p_trail = hx_guarded(AMPK_PREFIX_BYTES);
    b->p_lead = hx_guarded_lead(AMPK_PREFIX_BYTES);
    b->t_trail = hx_guarded(TENSORS_CAP);
    b->t_lead = hx_guarded_lead(TENSORS_CAP);
    if (b->p_trail && b->p_lead && b->t_trail && b->t_lead) return 1;
    if (HAVE_GUARDS) return 0;
    b->p_trail = b->p_lead = g_prefix_static;
    b->t_trail = b->t_lead = g_tensors_static;
    return 1;
}

int hx_main(int argc, char **argv) {
    if (argc == 3 && streq(argv[1], "--canary")) return canary(argv[2]);
    if (argc < 2 || argc > 3) {
        hx_puts(2, "usage: format_harness FIXTURES [EXPECTED] | format_harness --canary lead|trail\n");
        return 2;
    }
    char *buf, *exp = 0;
    long len = hx_read_file(argv[1], &buf);
    if (len < 0) {
        hx_puts(2, "[FAIL] cannot read the fixture file\n");
        return 2;
    }
    /* hx_read_file keeps one static buffer, so the fixture moves to its own guarded copy before EXPECTED is read. */
    uint8_t *fix = hx_guarded((size_t)len);
    parts_bufs b;
    if ((fix == 0 && (HAVE_GUARDS || argc == 3)) || !part_buffers(&b)) {
        hx_puts(2, "[FAIL] format harness: guard pages unavailable\n");
        return 2;
    }
    if (fix == 0) fix = (uint8_t *)buf;
    else for (long i = 0; i < len; i++) fix[i] = (uint8_t)buf[i];
    long elen = 0;
    if (argc == 3 && (elen = hx_read_file(argv[2], &exp)) < 0) {
        hx_puts(2, "[FAIL] cannot read the expected verdicts\n");
        return 2;
    }
    uint64_t pos = 0, idx = 0, size = (uint64_t)len, epos = 0;
    while (pos < size) {
        if (size - pos < 24) {
            hx_puts(2, "[FAIL] truncated fixture record\n");
            return 2;
        }
        uint32_t mode = ampk_le32(fix + pos), wasm32 = ampk_le32(fix + pos + 4);
        uint64_t observed = ampk_le64(fix + pos + 8);
        uint32_t plen = ampk_le32(fix + pos + 16), tlen = ampk_le32(fix + pos + 20);
        pos += 24;
        if (mode > 1 || wasm32 > 1 || plen > AMPK_PREFIX_BYTES || tlen > TENSORS_CAP || plen > size - pos ||
            tlen > size - pos - plen) {
            hx_puts(2, "[FAIL] malformed fixture record\n");
            return 2;
        }
        ampk_diag d;
        int rc = run_record(fix + pos, plen, fix + pos + plen, tlen, mode, (int)wasm32, observed, &b, &d);
        if (rc < 0) {
            hx_puts(2, "[FAIL] format harness: the verdict depends on where the parts lie, record ");
            hx_put_dec(2, idx);
            hx_puts(2, "\n");
            return 2;
        }
        pos += (uint64_t)plen + tlen;
        if (exp == 0) {
            hx_put_dec(1, idx);
            hx_puts(1, " ");
            put_verdict(1, rc, d.check, d.where);
            hx_puts(1, "\n");
        } else if (!take_dec(exp, (uint64_t)elen, &epos, (uint64_t)rc) || !take_dec(exp, (uint64_t)elen, &epos, d.check) ||
                   !take_dec(exp, (uint64_t)elen, &epos, d.where)) {
            hx_puts(2, "[FAIL] format harness: record ");
            hx_put_dec(2, idx);
            hx_puts(2, " gave ");
            put_verdict(2, rc, d.check, d.where);
            hx_puts(2, ", unlike the expected verdict\n");
            return 1;
        }
        idx++;
    }
    if (exp == 0) return 0;
    if (epos != (uint64_t)elen) {
        hx_puts(2, "[FAIL] format harness: more expected verdicts than records\n");
        return 2;
    }
    hx_puts(1, "[PASS] format harness: ");
    hx_put_dec(1, idx);
    hx_puts(1, " records, every verdict as expected\n");
    return 0;
}
