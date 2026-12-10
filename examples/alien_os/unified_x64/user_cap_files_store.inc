/* AlienOS Capstone ring-3 AlienFS service: state, block transport, hashing and canonical encoders.
 * Included only by user_cap_files.c. Parsing, framing, PAD planning, index, quota and access decisions run in the
 * MIR-verified Typed Alien-S leaves of capstone_fs_leaves.aln (declared in the generated capstone_fs_leaves.h). */

#define R3_BASE_LBA 1026u
#define R3_BLOCKS 1022u
#define R3_TOTAL_BYTES ((u64)R3_BLOCKS * 4096ull) /* Region 3: LBA [1026, 2048) in 4 KiB units = 4,186,112 B */
#define AFS_MAX_OBJS 200u                         /* 16 + 120 + 64 live entries */
#define AFS_MAX_META 360u
#define AFS_SP3_META 168u
#define AFS_MAX_SNAPS 4u
#define AFS_SNAP_ENTS 64u
#define AFS_MAX_FLOORS 512u
#define AFS_MAX_BLOBS 512u
#define AFS_BLOB_COMPACT 480u /* > 456 reachable single-leaf CIDs, < 512 T1 blob index */
#define AFS_SP3_WRITE_MAX 4004u
#define AFS_READ_MAX 4020u
#define AFS_SP2_READ_MAX 1384u
#define AFS_CKPT_MAX 32768u
#define AFS_FRAME_MAX (32u + 16384u)
#define AFS_ID_MAX 4503599627370495ull /* 52-bit object / snapshot ID and policy epoch ceiling */
#define AFS_HEAP_BASE (U_HEAP + 16ull * 4096ull)

/* ObjectMeta field offsets (canonical Appendix A.2 layout). */
#define OM_OID 0u
#define OM_CID 8u
#define OM_TYPE 40u
#define OM_CLS 42u
#define OM_SEALED 43u
#define OM_SINKS 44u
#define OM_FOREIGN 45u
#define OM_PEP 46u
#define OM_OWNER 54u
#define OM_SIZE 62u
#define OM_CMS 70u
#define OM_UMS 78u
#define OM_REV 86u
#define OM_LLEN 94u
#define OM_LABEL 96u

struct afs_obj {
    u8 used;
    u8 sid;
    u16 meta_len;
    u32 res;
    u64 oid;
    u8 meta[AFS_MAX_META];
};

struct afs_snap {
    u8 used;
    u8 name_len;
    u16 n;
    u32 res;
    u64 snap_id;
    u64 space_gen;
    u8 root[32];
    u8 name[64];
    u16 mlen[AFS_SNAP_ENTS];
    u8 metas[AFS_SNAP_ENTS][AFS_SP3_META];
};

struct afs_floor {
    u8 used;
    u8 sid;
    u8 cls;
    u8 sinks;
    u8 foreign;
    u8 sealed;
    u16 res;
    u64 oid;
    u64 pep;
};

struct afs_blob {
    u8 used;
    u8 res[3];
    u32 len;
    u64 off;
    u8 cid[32];
};

struct afs_space {
    u8 present;
    u8 name_len;
    u8 min_cls;
    u8 sync_en;
    u8 root_meta;
    u8 root_max_cls;
    u8 remint;
    u8 res0;
    u16 root_ops;
    u16 root_types;
    u16 root_sinks;
    u16 max_snaps;
    u32 chunk;
    u32 max_objs;
    u32 max_ckpt;
    u64 owner;
    u64 gen;
    u64 soq;
    u64 next_oid;
    u64 obj_epoch;
    u64 max_bytes;
    u64 max_snap_bytes;
    u8 name[64];
    u8 prev_root[32];
    u8 root[32];
};

/* Mutable store image; a byte copy (`B`) is taken before each mutation and restored on any clean refusal. */
struct afs_core {
    struct afs_space sp[4];
    struct afs_obj objs[AFS_MAX_OBJS];
    struct afs_snap snaps[AFS_MAX_SNAPS];
    struct afs_floor floors[AFS_MAX_FLOORS];
    struct afs_blob blobs[AFS_MAX_BLOBS];
    u32 blob_n;
    u32 res;
};

struct afs_heap {
    struct afs_core cur;
    struct afs_core bak;
    u8 ckpt[AFS_CKPT_MAX];
    u8 frame[AFS_FRAME_MAX];
    u8 pad[AFS_FRAME_MAX];
};

static struct afs_core *S, *B;
static u8 *G_CKPT, *G_FRAME, *G_PAD;
static u64 g_sb_seq, g_durable_seq, g_ckpt_seq, g_log_start, g_ring_cap, g_ring_head, g_ring_tail;
static u32 g_sb_flags, g_erase_blk, g_key_epoch, g_max_rec_payload, g_prog_unit;
static u8 g_store_uuid[16];
static u32 g_sb_next[2];
static int g_store_halted = 0; /* redundant guest guard; the kernel store fence is the authority */
static u64 g_blk_gen;          /* blk_drv generation pinned at start (SYS_DOM_IDENT dependency) */
static u64 g_sp3_keys[64];
static i64 g_sp3_nkeys;
static u8 g_blk_buf[4096], g_blk_rb[4096];
static u32 g_cache_blk = 0xffffffffu;
static u8 g_cache_buf[4096];
static u8 g_sha_scratch[512];

/* ---- Hashing through the verified leaves ---- */
static void fs_sha256(const u8 *msg, size_t len, u8 out[32]) {
    (void)cap_sha256(msg, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

static void aosb1_leaf_cid(const u8 *data, size_t len, u8 out[32]) {
    (void)cap_aosb1_leaf(data, (i64)len, out, 32, g_sha_scratch, sizeof g_sha_scratch);
}

static u32 fs_crc32c(const u8 *buf, size_t len) { return (u32)cap_crc32c(buf, (i64)len, (i64)len); }

static void empty_trie_cid(u8 out[32]) {
    static const u8 p[6] = {'A', 'O', 'S', 'E', '1', 3};
    fs_sha256(p, 6, out);
}

static void space_root_cid(u64 sid, u64 sgen, const u8 prev[32], const u8 ents[32], u8 out[32]) {
    u8 b[118], fences[32];
    empty_trie_cid(fences);
    u_memcpy(b, "AOSR1", 5);
    b[5] = 2;
    u_p64(b, 6, sid);
    u_p64(b, 14, sgen);
    u_memcpy(b + 22, prev, 32);
    u_memcpy(b + 54, ents, 32);
    u_memcpy(b + 86, fences, 32);
    fs_sha256(b, 118, out);
}

static void meta_hash(const u8 *meta, u16 mlen, u8 out[32]) {
    static u8 buf[6 + AFS_MAX_META];
    u_memcpy(buf, "AOSM1", 5);
    buf[5] = 4;
    u_memcpy(buf + 6, meta, mlen);
    fs_sha256(buf, 6u + mlen, out);
}

/* ---- Block IPC to blk_drv (40) with a bounded demultiplexer for client requests ---- */
struct pend_msg {
    i64 msg;
    u64 rdx, pva, sgen, rtok;
};
#define PEND_CAP 8u
static struct pend_msg g_pend[PEND_CAP];
static u32 g_pend_head, g_pend_n;

static i64 send_env_reply(u64 rtok, u16 op, u16 err, u64 outcome, u64 op_id, u16 plen, const u8 *pl, u64 diag,
                          u64 desc);
static void store_halt(void);

#define BLK_OK 1
#define BLK_FAIL 0     /* submitted (or answered) without positive evidence: never proves non-issue */
#define BLK_REFUSED -1 /* the kernel refused the submission: nothing reached the driver */

/* Queues a client request that arrived during block I/O; on overflow replies CAP_ERR_STATE echoing req.arg3. */
static void blk_pend_client(i64 msg, u64 rdx, u64 pva, u64 sgen, u64 rtok) {
    if (g_pend_n < PEND_CAP) {
        struct pend_msg *p = &g_pend[(g_pend_head + g_pend_n) % PEND_CAP];
        p->msg = msg;
        p->rdx = rdx;
        p->pva = pva;
        p->sgen = sgen;
        p->rtok = rtok;
        g_pend_n++;
        return;
    }
    u64 op_id = pva ? ((const struct cap_ipc_env *)(uintptr_t)pva)->arg3 : 0;
    if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
    (void)send_env_reply(rtok, (u16)(msg & 0xffffu), CAP_ERR_STATE, OUTCOME_CLEAN_NONE, op_id, 0, 0, 0, 0);
}

/* Bounded demultiplexer for one outstanding block request: queues client requests, retires unmatched late
 * completions once, recognizes the kernel synthetic timeout/death completion first (never durability evidence), then
 * validates the driver reply word (opcode, pinned sender generation, committed outcome, raw flag, reserved bits) and
 * page shape. Returns BLK_OK (and the read page in *out_pva) or BLK_FAIL. */
static int blk_wait_reply(u64 tok, u16 op, u64 *out_pva) {
    if (out_pva) *out_pva = 0;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u64 m = (u64)rep;
        u32 src_dom = (u32)(rdx >> 32);
        if ((m & IPC_MSG_IS_REPLY) == 0) {
            blk_pend_client(rep, rdx, pva, sgen, rtok);
            continue;
        }
        if (rtok != tok) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            continue;
        }
        u16 err = (u16)((m >> 16) & 0xffffu);
        if (src_dom == DOM_KERNEL) {
            /* Recognized first: the kernel-synthesized timeout/death/stale-driver completion (exact ticket and
             * opcode, zero page and generation, registered synthetic error, issued-indeterminate outcome, no raw
             * flag) is never data and never durability evidence. Anything else kernel-sourced on this ticket is a
             * protocol violation that fences the store; neither can be a success. */
            u16 sop = (u16)(m & 0xffffu);
            int syn = sop == op && pva == 0 && sgen == 0 && (err == CAP_ERR_DEV_TIMEOUT || err == CAP_ERR_DEV_FAULT) &&
                      ((m >> 32) & 1ull) == 0 && ((m >> 33) & 0xfull) == OUTCOME_ISSUED_INDETERMINATE &&
                      (m & 0x3fffffe000000000ull) == 0;
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            if (!syn) store_halt();
            return BLK_FAIL;
        }
        int raw = (int)((m >> 32) & 1ull);
        u32 outc = (u32)((m >> 33) & 0xfull);
        int want_page = op == OP_BLK_READ_4K;
        int ok = src_dom == DOM_BLK_DRV && sgen == g_blk_gen && (u16)(m & 0xffffu) == op && err == 0 &&
                 outc == OUTCOME_COMMITTED && raw == want_page && (m & 0x3fffffe000000000ull) == 0 &&
                 (want_page ? pva != 0 : pva == 0);
        if (ok && want_page && out_pva) {
            *out_pva = pva;
            return BLK_OK;
        }
        if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
        return ok ? BLK_OK : BLK_FAIL;
    }
}

static int blk_read_4k(u32 rel_blk, u8 out[4096]) {
    if (rel_blk >= R3_BLOCKS) return 0;
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_READ_4K, R3_BASE_LBA + rel_blk), 0, 0, &tok) != 0)
        return 0;
    u64 pva = 0;
    if (blk_wait_reply(tok, OP_BLK_READ_4K, &pva) != BLK_OK || !pva) return 0;
    u_memcpy(out, (const void *)(uintptr_t)pva, 4096);
    (void)sys2(SYS_MEM_UNMAP, pva, 1);
    return 1;
}

static int blk_write_4k(u32 rel_blk, const u8 in[4096]) {
    if (rel_blk >= R3_BLOCKS) return BLK_FAIL;
    if (rel_blk == g_cache_blk) g_cache_blk = 0xffffffffu;
    u64 tx_va = U_HEAP + 8192ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) return BLK_REFUSED;
    u_memcpy((void *)(uintptr_t)tx_va, in, 4096);
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_WRITE_4K, R3_BASE_LBA + rel_blk), tx_va, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) return BLK_REFUSED;
    return blk_wait_reply(tok, OP_BLK_WRITE_4K, 0);
}

static int blk_flush(void) {
    u64 tok = 0;
    if (cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) != 0) return 0;
    return blk_wait_reply(tok, OP_BLK_FLUSH, 0) == BLK_OK;
}

/* Recovery flush before any media inspection: the kernel admits it only after the previous generation's issued
 * device work has drained (AOS_EAGAIN until then) and settles the frontier on this exact verified completion. */
static int blk_flush_recovery(void) {
    u64 t0 = (u64)sys0(SYS_CLOCK_NS);
    for (;;) {
        u64 tok = 0;
        i64 sr = cap_sys_send(CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok);
        if (sr == 0) return blk_wait_reply(tok, OP_BLK_FLUSH, 0) == BLK_OK;
        if (sr != AOS_EAGAIN || (u64)sys0(SYS_CLOCK_NS) - t0 > 3000000000ull) return 0;
        (void)sys0(SYS_YIELD);
    }
}

/* Deviation D1 order: full 4 KiB 0x00 -> flush -> full 0xFF -> flush -> target image -> flush -> exact readback.
 * At most one submitted 4 KiB write sits on the device frontier before its own completed flush. */
static int blk_twophase_write_verify(u32 rel_blk, const u8 data[4096]) {
    u_memset(g_blk_rb, 0x00, 4096);
    int w = blk_write_4k(rel_blk, g_blk_rb);
    if (w != BLK_OK) return w; /* BLK_REFUSED: nothing of this block reached the driver */
    if (!blk_flush()) return BLK_FAIL;
    u_memset(g_blk_rb, 0xff, 4096);
    if (blk_write_4k(rel_blk, g_blk_rb) != BLK_OK || !blk_flush()) return BLK_FAIL;
    if (blk_write_4k(rel_blk, data) != BLK_OK || !blk_flush()) return BLK_FAIL;
    if (!blk_read_4k(rel_blk, g_blk_rb)) return BLK_FAIL;
    return u_memeq(data, g_blk_rb, 4096) ? BLK_OK : BLK_FAIL;
}

static int log_read_bytes(u64 off, u8 *dst, size_t n) {
    size_t got = 0;
    if (off > R3_TOTAL_BYTES || n > R3_TOTAL_BYTES - off) return 0;
    while (got < n) {
        u32 blk = (u32)((off + got) / 4096ull);
        u32 boff = (u32)((off + got) & 4095ull);
        if (blk != g_cache_blk) {
            if (!blk_read_4k(blk, g_cache_buf)) {
                g_cache_blk = 0xffffffffu;
                return 0;
            }
            g_cache_blk = blk;
        }
        size_t take = 4096u - boff;
        if (take > n - got) take = n - got;
        u_memcpy(dst + got, g_cache_buf + boff, take);
        got += take;
    }
    return 1;
}

/* ---- Object, floor, snapshot and blob tables ---- */
static struct afs_obj *obj_by_id(u64 sid, u64 oid) {
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        if (S->objs[i].used && S->objs[i].sid == sid && S->objs[i].oid == oid) return &S->objs[i];
    return 0;
}

static struct afs_obj *obj_by_label(u64 sid, const u8 *path, u16 plen) {
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
        struct afs_obj *o = &S->objs[i];
        if (o->used && o->sid == sid && u_g16(o->meta, OM_LLEN) == plen && u_memeq(o->meta + OM_LABEL, path, plen))
            return o;
    }
    return 0;
}

static struct afs_obj *obj_free_slot(void) {
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        if (!S->objs[i].used) return &S->objs[i];
    return 0;
}

static u32 space_obj_count(u64 sid) {
    u32 n = 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        if (S->objs[i].used && S->objs[i].sid == sid) n++;
    return n;
}

static struct afs_floor *floor_get(u64 sid, u64 oid) {
    for (u32 i = 0; i < AFS_MAX_FLOORS; ++i)
        if (S->floors[i].used && S->floors[i].sid == sid && S->floors[i].oid == oid) return &S->floors[i];
    return 0;
}

/* tighten-floor: monotone class/foreign/sealed/epoch maximum and sink intersection over every PUT. */
static int floor_tighten(u64 sid, const u8 *meta) {
    u64 oid = u_g64(meta, OM_OID);
    struct afs_floor *f = floor_get(sid, oid);
    if (!f) {
        for (u32 i = 0; i < AFS_MAX_FLOORS && !f; ++i)
            if (!S->floors[i].used) f = &S->floors[i];
        if (!f) return 0;
        f->used = 1;
        f->sid = (u8)sid;
        f->oid = oid;
        f->cls = meta[OM_CLS];
        f->sinks = meta[OM_SINKS];
        f->foreign = meta[OM_FOREIGN];
        f->sealed = meta[OM_SEALED];
        f->pep = u_g64(meta, OM_PEP);
        return 1;
    }
    if (meta[OM_CLS] > f->cls) f->cls = meta[OM_CLS];
    f->sinks &= meta[OM_SINKS];
    if (meta[OM_FOREIGN]) f->foreign = 1;
    if (meta[OM_SEALED]) f->sealed = 1;
    if (u_g64(meta, OM_PEP) > f->pep) f->pep = u_g64(meta, OM_PEP);
    return 1;
}

/* PolicyFloor dominance of a live PUT (2:COMMIT weakens-PolicyFloor rule). */
static int floor_admits(u64 sid, const u8 *meta) {
    struct afs_floor *f = floor_get(sid, u_g64(meta, OM_OID));
    if (!f) return 1;
    if (meta[OM_CLS] < f->cls || (meta[OM_SINKS] & f->sinks) != meta[OM_SINKS] || meta[OM_FOREIGN] < f->foreign)
        return 0;
    if (f->sealed && !meta[OM_SEALED]) return 0;
    return u_g64(meta, OM_PEP) >= f->pep;
}

static int oid_in_snaps(u64 sid, u64 oid) {
    if (sid != 3) return 0;
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s) {
        if (!S->snaps[s].used) continue;
        for (u32 k = 0; k < S->snaps[s].n; ++k)
            if (u_g64(S->snaps[s].metas[k], OM_OID) == oid) return 1;
    }
    return 0;
}

static void floor_prune(u64 sid) {
    for (u32 i = 0; i < AFS_MAX_FLOORS; ++i) {
        struct afs_floor *f = &S->floors[i];
        if (f->used && f->sid == sid && !obj_by_id(sid, f->oid) && !oid_in_snaps(sid, f->oid)) f->used = 0;
    }
}

static struct afs_snap *snap_by_id(u64 snap_id) {
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
        if (S->snaps[s].used && S->snaps[s].snap_id == snap_id) return &S->snaps[s];
    return 0;
}

static struct afs_snap *snap_by_name(const u8 *nm, u32 nl) {
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s)
        if (S->snaps[s].used && S->snaps[s].name_len == nl && u_memeq(S->snaps[s].name, nm, nl)) return &S->snaps[s];
    return 0;
}

static u32 snap_count(void) {
    u32 n = 0;
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s) n += S->snaps[s].used ? 1u : 0u;
    return n;
}

static struct afs_blob *blob_find(const u8 cid[32]) {
    for (u32 i = 0; i < S->blob_n; ++i)
        if (S->blobs[i].used && u_memeq(S->blobs[i].cid, cid, 32)) return &S->blobs[i];
    return 0;
}

static int blob_index(const u8 cid[32], u64 off, u32 len) {
    struct afs_blob *b = blob_find(cid);
    if (!b) {
        if (S->blob_n >= AFS_MAX_BLOBS) return 0;
        b = &S->blobs[S->blob_n++];
    }
    b->used = 1;
    b->off = off;
    b->len = len;
    u_memcpy(b->cid, cid, 32);
    return 1;
}

/* Reads a whole-object leaf chunk by CID from its indexed log location (or V2.1 encrypted AOSKBLK1 block) and
 * re-verifies the CID before delivery. */
static int blob_read(const u8 cid[32], u64 want_len, u8 *out, u32 cap) {
    if (g_v21_mode) return v21_blob_read(cid, want_len, out, cap);
    u8 got[32];
    if (want_len == 0) {
        aosb1_leaf_cid(out, 0, got);
        return u_memeq(got, cid, 32);
    }
    struct afs_blob *b = blob_find(cid);
    if (!b || b->len != want_len || want_len > cap) return 0;
    if (!log_read_bytes(b->off, out, b->len)) return 0;
    aosb1_leaf_cid(out, b->len, got);
    return u_memeq(got, cid, 32);
}

/* ---- Entries root: radix-16 trie over u64_be(obj_id) of sha256("AOSM1\x04" || meta) ---- */
static u64 g_rx_oid[AFS_MAX_OBJS + 1];
static u8 g_rx_hash[AFS_MAX_OBJS + 1][32];
static u8 g_rx_buf[17][8 + 16 * 32];

static void radix16(u32 lo, u32 cnt, int depth, u8 out[32]) {
    if (cnt == 0u) {
        empty_trie_cid(out);
        return;
    }
    if (cnt == 1u || depth >= 16) {
        u_memcpy(out, g_rx_hash[lo], 32);
        return;
    }
    u8 *buf = g_rx_buf[depth];
    u_memcpy(buf, "AOSN1", 5);
    buf[5] = 6u;
    u16 bmap = 0;
    u32 nchild = 0, pos = lo, end = lo + cnt;
    for (u32 nib = 0; nib < 16u; ++nib) {
        u32 start = pos;
        while (pos < end && (u32)((g_rx_oid[pos] >> ((15 - depth) * 4)) & 0xfu) == nib) ++pos;
        if (pos > start) {
            bmap |= (u16)(1u << nib);
            radix16(start, pos - start, depth + 1, buf + 8 + nchild * 32);
            nchild++;
        }
    }
    u_p16(buf, 6, bmap);
    fs_sha256(buf, 8 + (size_t)nchild * 32, out);
}

/* Computes the entries root of Space sid with candidate `cand` (replacing or adding cand's obj_id) and without
 * `del_oid` (0 = none). Entries are sorted ascending by obj_id before hashing. */
static void entries_root(u64 sid, const u8 *cand, u16 cand_len, u64 del_oid, u8 out[32]) {
    u32 n = 0;
    u64 cand_oid = cand ? u_g64(cand, OM_OID) : 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
        struct afs_obj *o = &S->objs[i];
        if (!o->used || o->sid != sid || o->oid == del_oid || (cand && o->oid == cand_oid)) continue;
        g_rx_oid[n] = o->oid;
        meta_hash(o->meta, o->meta_len, g_rx_hash[n]);
        n++;
    }
    if (cand) {
        g_rx_oid[n] = cand_oid;
        meta_hash(cand, cand_len, g_rx_hash[n]);
        n++;
    }
    for (u32 i = 1; i < n; ++i) {
        u64 k = g_rx_oid[i];
        u8 h[32];
        u_memcpy(h, g_rx_hash[i], 32);
        u32 j = i;
        while (j > 0 && g_rx_oid[j - 1] > k) {
            g_rx_oid[j] = g_rx_oid[j - 1];
            u_memcpy(g_rx_hash[j], g_rx_hash[j - 1], 32);
            --j;
        }
        g_rx_oid[j] = k;
        u_memcpy(g_rx_hash[j], h, 32);
    }
    radix16(0, n, 0, out);
}

/* ---- Canonical encoders (Appendix A.2) ---- */
static size_t enc_space_hdr(const struct afs_space *sp, u64 sid, u64 used, u64 snap_bytes, u8 *o) {
    size_t p = 0;
    u_p64(o, p, sid);
    p += 8;
    u_p16(o, p, sp->name_len);
    p += 2;
    u_memcpy(o + p, sp->name, sp->name_len);
    p += sp->name_len;
    u_p64(o, p, sp->owner);
    p += 8;
    o[p++] = sp->min_cls;
    u_p32(o, p, sp->chunk);
    p += 4;
    u_p64(o, p, sp->gen);
    u_p64(o, p + 8, sp->soq);
    u_p64(o, p + 16, sp->next_oid);
    u_p64(o, p + 24, sp->obj_epoch);
    u_p32(o, p + 32, 0u); /* space_key_gen */
    p += 36;
    o[p++] = 0; /* op_revoked */
    o[p++] = 0; /* encrypted */
    o[p++] = sp->sync_en;
    o[p++] = 0;           /* sync_ceiling */
    o[p++] = sp->sync_en; /* ever_synced */
    u_p16(o, p, sp->root_ops);
    u_p16(o, p + 2, sp->root_types);
    u_p16(o, p + 4, sp->root_sinks);
    p += 6;
    o[p++] = sp->root_meta;
    o[p++] = sp->root_max_cls;
    o[p++] = sp->remint;
    u_memcpy(o + p, sp->prev_root, 32);
    u_memcpy(o + p + 32, sp->root, 32);
    p += 64;
    u_p64(o, p, sp->max_bytes);
    u_p64(o, p + 8, used);
    u_p64(o, p + 16, sp->max_snap_bytes);
    u_p64(o, p + 24, snap_bytes);
    u_p32(o, p + 32, sp->max_objs);
    u_p16(o, p + 36, sp->max_snaps);
    u_p32(o, p + 38, sp->max_ckpt);
    return p + 42;
}

static size_t enc_snapshot(const struct afs_snap *sn, u8 *o) {
    size_t p = 0;
    u_p64(o, p, sn->snap_id);
    p += 8;
    u_p16(o, p, sn->name_len);
    p += 2;
    u_memcpy(o + p, sn->name, sn->name_len);
    p += sn->name_len;
    u_p64(o, p, sn->space_gen);
    p += 8;
    u_memcpy(o + p, sn->root, 32);
    p += 32;
    u_p32(o, p, sn->n);
    p += 4;
    for (u32 k = 0; k < sn->n; ++k) {
        u_memcpy(o + p, sn->metas[k], sn->mlen[k]);
        p += sn->mlen[k];
    }
    return p;
}

static size_t snapshot_len(const struct afs_snap *sn) {
    size_t p = 54u + sn->name_len;
    for (u32 k = 0; k < sn->n; ++k) p += sn->mlen[k];
    return p;
}

static u64 space_used_bytes(u64 sid) {
    u64 u = 0;
    for (u32 i = 0; i < AFS_MAX_OBJS; ++i)
        if (S->objs[i].used && S->objs[i].sid == sid) u += u_g64(S->objs[i].meta, OM_SIZE);
    return u;
}

/* os-fs-snap-delta-bytes: snapshot record bytes plus payload of snapshot entries whose CID differs from the live
 * entry at the same obj_id, deduplicated by CID across snapshots. */
static u64 space_snap_bytes(u64 sid) {
    static u8 seen[AFS_MAX_SNAPS * AFS_SNAP_ENTS][32];
    u32 nseen = 0;
    u64 acc = 0;
    if (sid != 3) return 0;
    for (u32 s = 0; s < AFS_MAX_SNAPS; ++s) {
        const struct afs_snap *sn = &S->snaps[s];
        if (!sn->used) continue;
        acc += snapshot_len(sn);
        for (u32 k = 0; k < sn->n; ++k) {
            const u8 *m = sn->metas[k];
            struct afs_obj *lv = obj_by_id(sid, u_g64(m, OM_OID));
            if (lv && u_memeq(lv->meta + OM_CID, m + OM_CID, 32)) continue;
            int dup = 0;
            for (u32 q = 0; q < nseen && !dup; ++q) dup = u_memeq(seen[q], m + OM_CID, 32);
            if (dup) continue;
            u_memcpy(seen[nseen++], m + OM_CID, 32);
            acc += u_g64(m, OM_SIZE);
        }
    }
    return acc;
}

/* Encodes hdr || u32(body_len) || plain_space_body for one Space; returns bytes written or 0 on overflow. */
static size_t enc_space_ckpt(u64 sid, u8 *o, size_t cap) {
    const struct afs_space *sp = &S->sp[sid];
    u64 used = space_used_bytes(sid), sb = space_snap_bytes(sid);
    static u8 hdr[256];
    size_t hl = enc_space_hdr(sp, sid, used, sb, hdr);
    size_t p = 0;
    if (cap < 2 * hl + 4) return 0;
    u_memcpy(o, hdr, hl);
    p = hl + 4;
    size_t b0 = p;
    u_memcpy(o + p, hdr, hl);
    p += hl;
    /* entries sorted ascending by obj_id */
    u32 n = 0;
    u64 last = 0;
    if (p + 4 > cap) return 0;
    size_t cpos = p;
    p += 4;
    for (;;) {
        struct afs_obj *best = 0;
        for (u32 i = 0; i < AFS_MAX_OBJS; ++i) {
            struct afs_obj *ob = &S->objs[i];
            if (ob->used && ob->sid == sid && ob->oid > last && (!best || ob->oid < best->oid)) best = ob;
        }
        if (!best) break;
        if (p + best->meta_len > cap) return 0;
        u_memcpy(o + p, best->meta, best->meta_len);
        p += best->meta_len;
        last = best->oid;
        n++;
    }
    u_p32(o, cpos, n);
    n = 0;
    last = 0;
    if (p + 4 > cap) return 0;
    cpos = p;
    p += 4;
    for (;;) {
        struct afs_floor *best = 0;
        for (u32 i = 0; i < AFS_MAX_FLOORS; ++i) {
            struct afs_floor *f = &S->floors[i];
            if (f->used && f->sid == sid && f->oid > last && (!best || f->oid < best->oid)) best = f;
        }
        if (!best) break;
        if (p + 20 > cap) return 0;
        u_p64(o, p, best->oid);
        o[p + 8] = best->cls;
        o[p + 9] = best->sinks;
        o[p + 10] = best->foreign;
        o[p + 11] = best->sealed;
        u_p64(o, p + 12, best->pep);
        p += 20;
        last = best->oid;
        n++;
    }
    u_p32(o, cpos, n);
    n = 0;
    last = 0;
    if (p + 4 > cap) return 0;
    cpos = p;
    p += 4;
    for (;;) {
        struct afs_snap *best = 0;
        for (u32 s = 0; sid == 3 && s < AFS_MAX_SNAPS; ++s) {
            struct afs_snap *sn = &S->snaps[s];
            if (sn->used && sn->snap_id > last && (!best || sn->snap_id < best->snap_id)) best = sn;
        }
        if (!best) break;
        if (p + snapshot_len(best) > cap) return 0;
        p += enc_snapshot(best, o + p);
        last = best->snap_id;
        n++;
    }
    u_p32(o, cpos, n);
    if (p + 8 > cap) return 0;
    u_p32(o, p, 0u);     /* fences */
    u_p32(o, p + 4, 0u); /* sync peers */
    p += 8;
    u_p32(o, hl, (u32)(p - b0));
    return p;
}

/* os-fs-space-ordinary-bytes for the current Space state (no security fences, no AEAD overhead). */
static u64 space_ordinary_bytes(u64 sid) {
    size_t n = enc_space_ckpt(sid, G_CKPT, AFS_CKPT_MAX);
    return n ? (u64)n : ~0ull;
}

static size_t enc_checkpoint(u8 *o, size_t cap) {
    size_t p = 0;
    if (cap < 16) return 0;
    u_p64(o, 0, 4ull); /* next_space_id */
    u_p32(o, 8, 0u);   /* wiped_spaces */
    u_p32(o, 12, 3u);  /* space_count */
    p = 16;
    for (u64 sid = 1; sid <= 3; ++sid) {
        size_t n = enc_space_ckpt(sid, o + p, cap - p);
        if (!n) return 0;
        p += n;
    }
    return p;
}
