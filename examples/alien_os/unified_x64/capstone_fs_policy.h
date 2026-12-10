/* AlienOS Capstone AlienFS signed policy view check, shared by the kernel and the Files service (after
 * capstone_policy_tables.h). Walks the canonical AOSP1 and AOSBS1 bytes (Appendix A.2 enc_space / enc_grant /
 * enc_sealed) and requires the generated CAP_FS_SPACES, CAP_FS_GRANTS and CAP_FS_SEALED views to be exactly those
 * rows in canonical order, so the kernel and Files enforce the same canonical bytes whose digests AOSU1 signs. */
#ifndef CAPSTONE_FS_POLICY_H
#define CAPSTONE_FS_POLICY_H
#include <stdint.h>

struct cap_fs_rd {
    const uint8_t *p;
    uint64_t n, off;
    int bad;
};

static inline uint64_t cap_fs_rd_le(struct cap_fs_rd *r, uint64_t w) {
    uint64_t v = 0;
    if (r->bad || r->off > r->n || w > r->n - r->off) {
        r->bad = 1;
        return 0;
    }
    for (uint64_t i = 0; i < w; ++i) v |= (uint64_t)r->p[r->off + i] << (8u * i);
    r->off += w;
    return v;
}

/* Consumes a u16-length-prefixed string; returns its start (or 0) and length. */
static inline const uint8_t *cap_fs_rd_str(struct cap_fs_rd *r, uint64_t *len) {
    *len = cap_fs_rd_le(r, 2);
    if (r->bad || *len > r->n - r->off) {
        r->bad = 1;
        return 0;
    }
    const uint8_t *s = r->p + r->off;
    r->off += *len;
    return s;
}

static inline int cap_fs_rd_magic(struct cap_fs_rd *r, const char *m, uint64_t n) {
    if (r->n < n + 1) return 0;
    for (uint64_t i = 0; i < n; ++i)
        if (r->p[i] != (uint8_t)m[i]) return 0;
    if (r->p[n] != 0) return 0;
    r->off = n + 1;
    return 1;
}

/* 1 when the SpacePolicy and AppGrantSpec views equal the canonical AOSP1 bytes, else 0. */
static inline int cap_fs_aosp1_view_ok(void) {
    struct cap_fs_rd r = {CAP_AOSP1_BYTES, sizeof CAP_AOSP1_BYTES, 0, 0};
    if (!cap_fs_rd_magic(&r, "AOSP1", 5) || cap_fs_rd_le(&r, 4) != CAP_FS_SPACES_LEN) return 0;
    for (uint32_t i = 0; i < CAP_FS_SPACES_LEN; ++i) {
        const struct cap_fs_space_row *s = &CAP_FS_SPACES[i];
        uint64_t nl = 0;
        if (cap_fs_rd_le(&r, 8) != s->space_id) return 0;
        (void)cap_fs_rd_str(&r, &nl);
        if (cap_fs_rd_le(&r, 8) != s->owner_dom || cap_fs_rd_le(&r, 1) != s->min_cls || cap_fs_rd_le(&r, 1) != 0 ||
            cap_fs_rd_le(&r, 1) != 0 || cap_fs_rd_le(&r, 8) != s->max_bytes || cap_fs_rd_le(&r, 8) != s->max_snap_bytes ||
            cap_fs_rd_le(&r, 4) != s->max_objs || cap_fs_rd_le(&r, 4) != s->max_ckpt_bytes)
            return 0;
    }
    if (cap_fs_rd_le(&r, 4) != CAP_FS_GRANTS_LEN) return 0;
    for (uint32_t i = 0; i < CAP_FS_GRANTS_LEN; ++i) {
        const struct cap_fs_grant_row *g = &CAP_FS_GRANTS[i];
        uint64_t nl = 0;
        (void)cap_fs_rd_str(&r, &nl);
        if (cap_fs_rd_le(&r, 8) != g->dom_id || cap_fs_rd_le(&r, 1) != 0 || cap_fs_rd_le(&r, 1) != g->cap_kind ||
            cap_fs_rd_le(&r, 8) != g->space_id || cap_fs_rd_le(&r, 2) != g->op_mask ||
            cap_fs_rd_le(&r, 2) != g->type_mask || cap_fs_rd_le(&r, 2) != g->sink_mask ||
            cap_fs_rd_le(&r, 1) != g->meta_mask || cap_fs_rd_le(&r, 1) != g->max_cls || cap_fs_rd_le(&r, 1) != g->flags)
            return 0;
        (void)cap_fs_rd_str(&r, &nl);
        if (nl != 0) return 0;
    }
    return !r.bad && r.off == r.n;
}

/* 1 when the BootSealedSpec view equals the canonical AOSBS1 bytes (label, type bit, class and blob CID), else 0. */
static inline int cap_fs_aosbs1_view_ok(void) {
    struct cap_fs_rd r = {CAP_AOSBS1_BYTES, sizeof CAP_AOSBS1_BYTES, 0, 0};
    if (!cap_fs_rd_magic(&r, "AOSBS1", 6) || cap_fs_rd_le(&r, 4) != CAP_FS_SEALED_LEN) return 0;
    for (uint32_t i = 0; i < CAP_FS_SEALED_LEN; ++i) {
        const struct cap_fs_sealed_row *b = &CAP_FS_SEALED[i];
        uint64_t ll = 0;
        if (cap_fs_rd_le(&r, 8) != b->space_id) return 0;
        const uint8_t *lb = cap_fs_rd_str(&r, &ll);
        if (!lb || ll != b->label_len) return 0;
        for (uint64_t k = 0; k < ll; ++k)
            if (lb[k] != (uint8_t)b->label[k]) return 0;
        if (cap_fs_rd_le(&r, 2) != b->type_bit || cap_fs_rd_le(&r, 1) != b->conf_cls) return 0;
        for (uint32_t k = 0; k < 32; ++k)
            if (cap_fs_rd_le(&r, 1) != b->cid[k]) return 0;
    }
    return !r.bad && r.off == r.n;
}

/* The signed grant row of (dom_id, space_id) with SPACE cap kind, or 0. */
static inline const struct cap_fs_grant_row *cap_fs_grant(uint32_t dom, uint64_t sid) {
    for (uint32_t i = 0; i < CAP_FS_GRANTS_LEN; ++i)
        if (CAP_FS_GRANTS[i].dom_id == dom && CAP_FS_GRANTS[i].space_id == sid && CAP_FS_GRANTS[i].cap_kind == 0)
            return &CAP_FS_GRANTS[i];
    return 0;
}

#endif
