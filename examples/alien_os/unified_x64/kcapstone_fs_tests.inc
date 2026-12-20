/* AlienOS Capstone ring-3 AlienFS live KVM tests (included by kcapstone.c ONLY under #ifdef CAPSTONE_W1_TESTS so the
 * release unified.elf carries zero test symbols). The kernel drives parked init / alien-pic / display domains
 * against the live Files generation:
 *   Mode 193 (afs_ops):     ticket TTLs, boot.log create, write (4,004 B limit), delete, snapshots (quota, duplicate,
 *                           missing, non-recycled IDs, historical reads), rights/ABI denials with zero disclosure and
 *                           zero store mutation, queued mutation reply A surviving commit B, > 24 objects, legacy list
 *                           CAP_ERR_SIZE and 24 B stateless seek pagination with stale-generation refusal.
 *   Mode 194 (afs_cut):     kills only Files between a completed block write and its flush at every D1 frontier of
 *                           one create (blob, commit, both mirrors), respawns Files and checks fence recovery, atomic
 *                           all-or-nothing visibility and continued writability; then a failed flush latches the
 *                           sticky halt and the kernel store fence (no delivery, no self-recovery) until a fresh
 *                           Files generation recovers.
 *   Mode 195 (afs_compact): natural compaction (no guest knob): fresh-content writes fill the ring and the blob index
 *                           until Files compacts under live writes and snapshots, sector-model cuts across the wrap
 *                           migration, then reads and historical reads through the new interval.
 *   Mode 196 (afs_reboot):  cold-boot replay check of the state left by modes 193 and 195.
 *   Mode 197 (afs_sector):  VMM 512 B volatile/durable sector model: all 256 durable subsets of the unflushed mirror-0
 *                           AOSB block, all-or-nothing recovery and no second submission before a flush.
 *   Mode 198 (afs_sector2): five representative masks at each of the other 11 D1 frontiers plus cuts of the
 *                           recovering generation during Row-2 / Row-3 mirror repair.
 *   Mode 199 (afs_auth):    Section 2.2 kernel authority negatives on one vCPU (descriptor / grant-bit / picker /
 *                           END-bound reply gate, the PLAN / BEGIN / END / RECOVER refusal matrix with device evidence
 *                           driven only through the kernel's request-gate and SYS_BLK_IO hooks, the token-bound device
 *                           gate and orphan drain, pinned-opcode / deadline receive classification, Cut-1
 *                           serialization, backpressure including the eighth moved request, delivery fold, write-down,
 *                           provenance race, writer egress freeze, receive-time delivery recheck, post-END lost
 *                           acknowledgment, sequential delivery versus egress, driver replacement, failed recovery
 *                           flush, unread-request orphans and forged flush evidence).
 *   Mode 200 (afs_picker):  Display picker over an on-disk Space-2 set larger than one page, plus a queued page
 *                           discarded at receive after a Space-2 change.
 *   Mode 207 (afs_picker_live): the normal Wave-2 boot with a test hook that moves the Space-2 epoch at Display's first
 *                           continuation page, so the live Display walker must restart before consent.
 *   Modes 208 / 209 / 210 / 211 (afs_pcut_a / _b / _rec / _verify): durable-only power cuts across separate VM boots
 *                           (cut at a D1 frontier plus blk_drv restart on the torn mirror, cut inside the next boot's
 *                           mirror repair, durable-only third boot with all-or-nothing content). */

static u8 g_afs_rep[4096];

/* Transport-level refusal (the kernel refused the send or the reply never came): 0x10000 + -AOS_* code. */
#define AFS_SEND_ERR(rc) (0x10000u + (u32)(-(rc)))

static int afs_cut_cycle(unsigned init_s, u64 oid, const char *path, u32 len, u32 k, u32 mask, u32 rk, u32 rmask,
                         u32 seed, u32 old_seed, u32 *rcuts);

static u16 afs_strlen(const char *s) {
    u16 n = 0;
    while (s[n]) ++n;
    return n;
}

/* One Files RPC from parked domain src_s; returns the error code (0xffff on transport failure) and copies the reply
 * page into g_afs_rep (payload at +72). */
static u32 afs_call(unsigned src_s, u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *outc, u32 *rlen) {
    u64 pva = 0, oc = 0xffffu;
    u32 err = 0xffffu;
    memset(g_afs_rep, 0, sizeof g_afs_rep);
    i64 rep = w3_rpc_env(src_s, CAP_EP_FILES, DOM_FILES, op, 0, pl, plen, op_id, &pva, &err, &oc, 0, 15000);
    if (rep < 0) return AFS_SEND_ERR(rep);
    if (rlen) *rlen = (u32)(((u64)rep >> 32) & 0xffffu);
    if (outc) *outc = oc;
    if (pva) {
        (void)dom_copy_from_user(src_s, g_afs_rep, pva, sizeof g_afs_rep);
        (void)sys_mem_cap(src_s, SYS_MEM_UNMAP, pva, 1);
    }
    return err;
}

static u16 afs_path_req(u8 *b, u64 sid, const char *path) {
    u16 n = afs_strlen(path);
    p64(b, 0, sid);
    w2_p16(b, 8, n);
    w2_p16(b, 10, 0);
    memcpy(b + 12, path, n);
    return (u16)(12u + n);
}

static u32 afs_create_cls_sinks(unsigned s, const char *path, u32 cls, u32 sinks, const u8 *data, u16 dl, u64 op_id,
                                u64 *oid, u64 *out_oc) {
    static u8 b[20 + 64 + 1024];
    u16 n = afs_strlen(path);
    p64(b, 0, 3ull);
    p32(b, 8, cls);
    p32(b, 12, sinks);
    w2_p16(b, 16, n);
    w2_p16(b, 18, dl);
    memcpy(b + 20, path, n);
    if (dl) memcpy(b + 20 + n, data, dl);
    u64 oc = 0;
    u32 e = afs_call(s, OP_FS_CREATE, b, (u16)(20u + n + dl), op_id, &oc, 0);
    if (out_oc) *out_oc = oc;
    if (e == 0 && oid) *oid = g64(g_afs_rep + 72, 0);
    if (e == 0 && oc != OUTCOME_COMMITTED) return 0xfffeu;
    return e;
}

static u32 afs_create(unsigned s, const char *path, const u8 *data, u16 dl, u64 op_id, u64 *oid) {
    return afs_create_cls_sinks(s, path, 1u, 31u, data, dl, op_id, oid, 0);
}

static u32 afs_write(unsigned s, u64 oid, const u8 *data, u16 dl, u64 op_id, u64 *rev) {
    static u8 b[20 + 4096];
    p64(b, 0, 3ull);
    p64(b, 8, oid);
    w2_p16(b, 16, dl);
    w2_p16(b, 18, 0);
    if (dl) memcpy(b + 20, data, dl);
    u32 e = afs_call(s, OP_FS_WRITE, b, (u16)(20u + dl), op_id, 0, 0);
    if (e == 0 && rev) *rev = g64(g_afs_rep + 72, 0);
    return e;
}

static u32 afs_oid_req(unsigned s, u16 op, u64 a, u64 b2, u64 c3, u16 plen, u64 op_id, u64 *oc, u32 *rl) {
    u8 b[24];
    p64(b, 0, a);
    p64(b, 8, b2);
    p64(b, 16, c3);
    return afs_call(s, op, b, plen, op_id, oc, rl);
}

static u32 afs_snap_create(unsigned s, const char *nm, u64 op_id, u64 *snid) {
    u8 b[12 + 64];
    u16 n = afs_strlen(nm);
    p64(b, 0, 3ull);
    w2_p16(b, 8, n);
    w2_p16(b, 10, 0);
    memcpy(b + 12, nm, n);
    u32 e = afs_call(s, OP_FS_SNAP_CREATE, b, (u16)(12u + n), op_id, 0, 0);
    if (e == 0 && snid) *snid = g64(g_afs_rep + 72, 0);
    return e;
}

/* Reads a Space-3 object by path; returns the error and the data length (data at g_afs_rep + 76). */
static u32 afs_read(unsigned s, const char *path, u64 op_id, u32 *dlen) {
    u8 b[12 + 64];
    u32 e = afs_call(s, OP_FS_READ, b, afs_path_req(b, 3, path), op_id, 0, 0);
    if (dlen) *dlen = e == 0 ? cap_rd_u16(g_afs_rep + 72, 0) : 0;
    return e;
}

static void afs_pattern(u8 *b, u32 n, u32 seed) {
    for (u32 i = 0; i < n; ++i) b[i] = (u8)((i * 7u + seed * 13u + 1u) & 0xffu);
}

/* Current committed store generation via the first 24 B seek page. */
static u64 afs_store_gen(unsigned s) {
    if (afs_oid_req(s, OP_FS_LIST, 3, 0, 0, 24, 9000, 0, 0) != 0) test_fail("afs_gen_list", -1);
    return g64(g_afs_rep + 72, 0);
}

/* Every Files mutator gets the 2,000 ms ticket deadline; reads keep the 500 ms default. */
static void afs_check_ttls(void) {
    static const u16 muts[5] = {OP_FS_CREATE, OP_FS_WRITE, OP_FS_DELETE, OP_FS_SNAP_CREATE, OP_FS_SNAP_DELETE};
    for (u32 i = 0; i < 5; ++i)
        if (cap_ticket_ttl_ns(DOM_FILES, muts[i]) != 2000000000ull) test_fail("afs_ttl_mut", muts[i]);
    if (cap_ticket_ttl_ns(DOM_FILES, OP_FS_READ) != 500000000ull ||
        cap_ticket_ttl_ns(DOM_FILES, OP_FS_SNAP_READ) != 500000000ull)
        test_fail("afs_ttl_read", 0);
}

/* Rights and ABI denials: exact error, zero payload, clean outcome and an unchanged committed store generation. */
static void afs_check_denials(unsigned init_s, unsigned disp_s, unsigned ap_s) {
    u64 g0 = afs_store_gen(init_s), oc = 0;
    u32 rl = 1;
    u8 b[64];
    static const u16 ops[6] = {OP_FS_STAT, OP_FS_READ, OP_FS_LIST, OP_FS_DELETE, OP_FS_SNAP_READ, OP_FS_SNAP_CREATE};
    for (u32 i = 0; i < 6; ++i) {
        u16 n = ops[i] == OP_FS_STAT || ops[i] == OP_FS_READ ? afs_path_req(b, 3, "boot.log") : 0;
        u32 e;
        if (n)
            e = afs_call(disp_s, ops[i], b, n, 9100 + i, &oc, &rl);
        else if (ops[i] == OP_FS_LIST)
            e = afs_oid_req(disp_s, ops[i], 3, 0, 0, 8, 9100 + i, &oc, &rl);
        else if (ops[i] == OP_FS_DELETE)
            e = afs_oid_req(disp_s, ops[i], 3, 1, 0, 16, 9100 + i, &oc, &rl);
        else if (ops[i] == OP_FS_SNAP_READ)
            e = afs_oid_req(disp_s, ops[i], 3, 1, 1, 24, 9100 + i, &oc, &rl);
        else {
            p64(b, 0, 3ull);
            w2_p16(b, 8, 1);
            w2_p16(b, 10, 0);
            b[12] = 'x';
            e = afs_call(disp_s, ops[i], b, 13, 9100 + i, &oc, &rl);
        }
        if (e != CAP_ERR_RIGHTS || rl != 0 || oc != OUTCOME_CLEAN_NONE)
            test_fail("afs_deny_disp", (i64)((i << 16) | e));
    }
    if (afs_write(disp_s, 1, (const u8 *)"x", 1, 9110, 0) != CAP_ERR_RIGHTS) test_fail("afs_deny_disp_wr", 0);
    if (afs_create(disp_s, "d.log", (const u8 *)"x", 1, 9111, 0) != CAP_ERR_RIGHTS) test_fail("afs_deny_disp_cr", 0);
    /* alien-pic holds only a CREATE grant on Space 2: no read, write, delete or snapshot there. */
    u8 w2b[24];
    p64(w2b, 0, 2ull);
    p64(w2b, 8, 1ull);
    w2_p16(w2b, 16, 1);
    w2_p16(w2b, 18, 0);
    w2b[20] = 'x';
    if (afs_call(ap_s, OP_FS_WRITE, w2b, 21, 9112, 0, 0) != CAP_ERR_RIGHTS) test_fail("afs_deny_ap_wr2", 0);
    if (afs_oid_req(ap_s, OP_FS_DELETE, 2, 1, 0, 16, 9113, 0, 0) != CAP_ERR_RIGHTS) test_fail("afs_deny_ap_del2", 0);
    if (afs_oid_req(ap_s, OP_FS_SNAP_READ, 2, 1, 1, 24, 9114, 0, 0) != CAP_ERR_RIGHTS) test_fail("afs_deny_ap_sr2", 0);
    /* Malformed ABI: reserved bytes, zero IDs, wrong lengths and oversize declarations. */
    p64(b, 0, 3ull);
    p64(b, 8, 1ull);
    w2_p16(b, 16, 1);
    w2_p16(b, 18, 7);
    b[20] = 'x';
    if (afs_call(init_s, OP_FS_WRITE, b, 21, 9115, 0, 0) != CAP_ERR_ARG) test_fail("afs_arg_wr_res", 0);
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, 1, 0, 15, 9116, 0, 0) != CAP_ERR_ARG) test_fail("afs_arg_del_len", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 0, 1, 24, 9117, 0, 0) != CAP_ERR_ARG) test_fail("afs_arg_sr_zero", 0);
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 16, 9118, 0, 0) != CAP_ERR_ARG) test_fail("afs_arg_list_len", 0);
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 5, 0, 24, 9119, 0, 0) != CAP_ERR_ARG) test_fail("afs_arg_list_seek", 0);
    if (afs_snap_create(init_s, "", 9120, 0) != CAP_ERR_ARG) test_fail("afs_arg_snap_name", 0);
    static u8 big[4005];
    /* Opus L-1: mutating Files requests with plen > 4024 or missing page are rejected at admission (AOS_EINVAL). */
    if (w1_call_send(init_s, CAP_EP_FILES, ((u64)OP_FS_WRITE) | (4025ull << 32), 0, 0, 0) != AOS_EINVAL)
        test_fail("afs_size_wr_env", 0);
    if (w1_call_send(init_s, CAP_EP_FILES, ((u64)OP_FS_DELETE) | (16ull << 32), 0, 0, 0) != AOS_EINVAL)
        test_fail("afs_del_nopage", 0);
    if (afs_create(init_s, "big.log", big, 1025, 9122, 0) != CAP_ERR_SIZE) test_fail("afs_size_cr", 0);
    if (afs_store_gen(init_s) != g0) test_fail("afs_deny_mutated", (i64)g0);
}

/* Snapshot lifecycle: historical reads of overwritten and deleted objects, quota, duplicates, missing IDs and
 * non-recycled snapshot IDs. Leaves exactly snapshot 1 retained. */
static void afs_check_snapshots(unsigned init_s, unsigned disp_s, unsigned ap_s) {
    u64 oa = 0, ob = 0, oc_id = 0, sn = 0, oc = 0, rev = 0;
    u32 rl = 0, dl = 0;
    static u8 big[4004];
    if (afs_create(init_s, "a.txt", (const u8 *)"AAAA", 4, 9200, &oa) != 0) test_fail("afs_sn_cr_a", 0);
    if (afs_create(init_s, "b.txt", (const u8 *)"BBBB", 4, 9201, &ob) != 0) test_fail("afs_sn_cr_b", 0);
    if (afs_snap_create(init_s, "s1", 9202, &sn) != 0 || sn != 1) test_fail("afs_sn_create1", (i64)sn);
    afs_pattern(big, sizeof big, 3);
    if (afs_write(ap_s, oa, big, sizeof big, 9203, &rev) != 0 || rev != 2) test_fail("afs_wr_4004", (i64)rev);
    if (afs_read(init_s, "a.txt", 9204, &dl) != 0 || dl != 4004 ||
        !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)(big), 4004))
        test_fail("afs_rd_4004", (i64)dl);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 1, oa, 24, 9205, 0, &rl) != 0 || rl != 8 ||
        !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)("AAAA"), 4))
        test_fail("afs_sr_old_a", (i64)rl);
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, ob, 0, 16, 9206, &oc, &rl) != 0 || oc != OUTCOME_COMMITTED || rl != 0)
        test_fail("afs_del_b", (i64)oc);
    u8 b[64];
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "b.txt"), 9207, 0, 0) != CAP_ERR_ENOENT)
        test_fail("afs_stat_deleted", 0);
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, ob, 0, 16, 9208, 0, 0) != CAP_ERR_ENOENT) test_fail("afs_del_twice", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 1, ob, 24, 9209, 0, 0) != 0 ||
        !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)("BBBB"), 4))
        test_fail("afs_sr_deleted_b", 0);
    if (afs_create(init_s, "c.txt", (const u8 *)"CC", 2, 9210, &oc_id) != 0 || oc_id <= ob) test_fail("afs_cr_c", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 1, oc_id, 24, 9211, 0, 0) != CAP_ERR_ENOENT)
        test_fail("afs_sr_new_c", 0);
    if (afs_snap_create(init_s, "s1", 9212, 0) != CAP_ERR_EXIST) test_fail("afs_sn_dup", 0);
    for (u32 i = 2; i <= 4; ++i) {
        char nm[3] = {'s', (char)('0' + i), 0};
        if (afs_snap_create(i == 3 ? ap_s : init_s, nm, 9212 + i, &sn) != 0 || sn != i)
            test_fail("afs_sn_create", (i64)i);
    }
    if (afs_snap_create(init_s, "s5", 9220, 0) != CAP_ERR_QUOTA) test_fail("afs_sn_quota", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_DELETE, 3, 2, 0, 16, 9221, &oc, 0) != 0 || oc != OUTCOME_COMMITTED)
        test_fail("afs_sn_del2", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 2, oa, 24, 9222, 0, 0) != CAP_ERR_ENOENT) test_fail("afs_sr_gone", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_DELETE, 3, 2, 0, 16, 9223, 0, 0) != CAP_ERR_ENOENT) test_fail("afs_sn_del2x", 0);
    /* snap_id == snap_op_seq: the delete consumed sequence 5, so the next create is 6 (never the freed 2). */
    if (afs_snap_create(init_s, "s5", 9224, &sn) != 0 || sn != 6) test_fail("afs_sn_norecycle", (i64)sn);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 99, oa, 24, 9225, &oc, &rl) != CAP_ERR_ENOENT || rl != 0 ||
        oc != OUTCOME_CLEAN_NONE)
        test_fail("afs_sr_unknown", 0);
    if (afs_oid_req(disp_s, OP_FS_SNAP_DELETE, 3, 1, 0, 16, 9226, 0, 0) != CAP_ERR_RIGHTS)
        test_fail("afs_sn_del_rights", 0);
    static const u64 drop[3] = {3, 4, 6};
    for (u32 i = 0; i < 3; ++i)
        if (afs_oid_req(init_s, OP_FS_SNAP_DELETE, 3, drop[i], 0, 16, 9227 + i, 0, 0) != 0)
            test_fail("afs_sn_cleanup", (i64)drop[i]);
}

/* A queued committed mutation reply for caller A is delivered after an unrelated commit B advances sb_seq. */
static void afs_check_reply_survives(unsigned init_s, unsigned ap_s) {
    static u8 pg[4096];
    u64 tx = U_HEAP + 104ull * PG, tok = 0;
    memset(pg, 0, sizeof pg);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = OP_FS_CREATE;
    env->src_dom_id = doms[ap_s].dom_id;
    env->src_dom_gen = doms[ap_s].dom_gen;
    env->arg3 = 9300;
    p64(pg + 72, 0, 3ull);
    p32(pg + 72, 8, 1u);
    p32(pg + 72, 12, 31u);
    w2_p16(pg + 72, 16, 6);
    w2_p16(pg + 72, 18, 2);
    memcpy(pg + 92, "qa.logAA", 8);
    if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, tx, 1) != 1 || !dom_copy_to_user(ap_s, tx, pg, sizeof pg))
        test_fail("afs_ab_page", -1);
    u64 msg = ((u64)OP_FS_CREATE) | ((u64)28 << 32) | ((u64)(9300 & 0x3fff) << 48);
    if (w1_call_send(ap_s, CAP_EP_FILES, msg, tx, 0, &tok) != 0) test_fail("afs_ab_send", -1);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, tx, 1);
    u64 g_before = 0;
    if (afs_create(init_s, "qb.log", (const u8 *)"BB", 2, 9301, 0) != 0) test_fail("afs_ab_commit_b", 0);
    g_before = afs_store_gen(init_s);
    u64 t0 = rdtsc(), lim = 15000ull * tsc_khz;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        u64 rdx = 0, pva = 0, rtok = 0;
        i64 rep = w1_call_recv(ap_s, &rdx, &pva, &rtok);
        if (rep == AOS_EAGAIN) {
            __asm__ volatile("sti; pause; cli" ::: "memory");
            continue;
        }
        if (pva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, pva, 1);
        if (rtok == tok && (u32)(rdx >> 32) == DOM_FILES && ((rep >> 16) & 0xffff) == 0 && g_before >= 2) return;
        test_fail("afs_ab_reply", (rep >> 16) & 0xffff);
    }
    test_fail("afs_ab_timeout", 0);
}

/* > 24 objects up to the exact Space-3 quota, legacy list CAP_ERR_SIZE and complete two-page seek pagination. */
static void afs_check_pagination(unsigned init_s, unsigned ap_s, u32 *out_total) {
    u32 made = 0;
    for (u32 i = 0; i < 64; ++i) {
        char nm[4] = {'p', (char)('0' + i / 10), (char)('0' + i % 10), 0};
        u32 e = afs_create(i & 1 ? ap_s : init_s, nm, (const u8 *)nm, 3, 9400 + i, 0);
        if (e == CAP_ERR_QUOTA) break;
        if (e != 0) test_fail("afs_pg_create", (i64)((i << 16) | e));
        made++;
    }
    if (made < 40) test_fail("afs_pg_made", made);
    if (afs_create(init_s, "zz", (const u8 *)"z", 1, 9480, 0) != CAP_ERR_QUOTA) test_fail("afs_pg_quota", 0);
    if (afs_oid_req(ap_s, OP_FS_LIST, 3, 0, 0, 8, 9481, 0, 0) != CAP_ERR_SIZE) test_fail("afs_pg_legacy_size", 0);
    u64 gen = afs_store_gen(init_s);
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 24, 9482, 0, 0) != 0) test_fail("afs_pg_p1", 0);
    u64 next = g64(g_afs_rep + 72, 8);
    u32 c1 = g32(g_afs_rep + 72, 16);
    if (g64(g_afs_rep + 72, 0) != gen || next == 0 || c1 == 0) test_fail("afs_pg_p1_hdr", (i64)c1);
    if (afs_oid_req(ap_s, OP_FS_LIST, 3, next, gen + 1, 24, 9483, 0, 0) != CAP_ERR_STALE) test_fail("afs_pg_stale", 0);
    if (afs_oid_req(ap_s, OP_FS_LIST, 3, next, gen, 24, 9484, 0, 0) != 0) test_fail("afs_pg_p2", 0);
    u32 c2 = g32(g_afs_rep + 72, 16);
    if (g64(g_afs_rep + 72, 8) != 0 || c2 == 0 || g64(g_afs_rep + 72, 24) <= next) test_fail("afs_pg_p2_hdr", (i64)c2);
    /* Nothing lies strictly above the largest object ID: the seek never wraps back to the first entry. */
    u32 rl = 0;
    if (afs_oid_req(ap_s, OP_FS_LIST, 3, ~0ull, gen, 24, 9485, 0, &rl) != 0 || rl != 24 || g32(g_afs_rep + 72, 16) != 0 ||
        g64(g_afs_rep + 72, 8) != 0)
        test_fail("afs_pg_seek_wrap", (i64)rl);
    *out_total = c1 + c2;
}

/* Boots live V2.1 blk_drv + encrypted files (with minted REGION3 KeystoreCap attached) plus parked init / display /
 * alien-pic domains for unified V2.1 AlienFS live KVM tests. */
static void afs_v21_boot_svcs(unsigned *out_init, int *out_blk, int *out_files, unsigned *out_disp, unsigned *out_ap) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("v21_afs_blk_spawn", -1);
    test_start_smp_timer();
    int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 5000);
    if (blk_s < 0) test_fail("v21_afs_blk_rdy", blk_s);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("v21_afs_files_spawn", -1);
    int fs_slot = find_live_slot_by_dom_id(DOM_FILES);
    if (fs_slot < 0) test_fail("v21_afs_files_slot", fs_slot);
    u64 fcap = kkeystore_test_mint_files_cap(doms[(unsigned)fs_slot].dom_gen);
    if (fcap == 0ull) test_fail("v21_afs_mint_cap", 0);
    u8 att[8];
    p64(att, 0, fcap);
    u32 aerr = afs_call(init_s, 0x0107u, att, 8u, 99ull, 0, 0);
    if (aerr != 0) test_fail("v21_afs_attach", (i64)aerr);
    int files_s = test_wait_svc_ready(DOM_FILES, 15000);
    if (files_s < 0) test_fail("v21_afs_files_rdy", files_s);
    unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    __atomic_store_n(&doms[disp_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
    doms[disp_s].ready_ver = 1ull;
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    *out_init = init_s;
    *out_blk = blk_s;
    *out_files = files_s;
    *out_disp = disp_s;
    *out_ap = ap_s;
}

/* Spawns a fresh V2.1 DOM_FILES generation, mints+attaches its REGION3 KeystoreCap, and waits for SYS_SVC_READY. */
static int afs_v21_respawn_files(unsigned init_s) {
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("v21_afs_respawn", -1);
    int fs_slot = find_live_slot_by_dom_id(DOM_FILES);
    if (fs_slot < 0) test_fail("v21_afs_respawn_slot", fs_slot);
    u64 fcap = kkeystore_test_mint_files_cap(doms[(unsigned)fs_slot].dom_gen);
    if (fcap == 0ull) test_fail("v21_afs_respawn_cap", 0);
    u8 att[8];
    p64(att, 0, fcap);
    u32 aerr = afs_call(init_s, OP_FS_ATTACH_KEYSTORE, att, 8u, 99ull, 0, 0);
    if (aerr != 0) test_fail("v21_afs_respawn_attach", (i64)aerr);
    int files_s = test_wait_svc_ready(DOM_FILES, 15000);
    if (files_s < 0) test_fail("v21_afs_respawn_rdy", files_s);
    return files_s;
}

/* Live KVM V2.1 unified-AlienFS test: full encrypted OP_FS_CREATE, OP_FS_WRITE (incl. exact 3963 B 1:BLOB,
 * 3964 B AOSKBLB2, and 4004 B boundaries), OP_FS_LIST (8 B + 24 B seek + stale gen), OP_FS_READ,
 * OP_FS_SNAP_CREATE/READ, OP_FS_DELETE, MIR rights/ABI denials, and Section 2.2 tainted-domain enforcement. */
static _Noreturn void afs_v21_test_ops(void) {
    unsigned init_s = 0, disp_s = 0, ap_s = 0;
    int blk_s = -1, files_s = -1;
    afs_v21_boot_svcs(&init_s, &blk_s, &files_s, &disp_s, &ap_s);
    (void)disp_s;
    static u8 pat4004[4004];
    afs_pattern(pat4004, 4004u, 21u);

    u64 oid1 = 0, oid2 = 0, oid3 = 0, rev = 0, snid = 0;
    u32 dl = 0, rl = 0;
    static const char c1[] = "v21-unified-create-payload\n";
    static const char w2[] = "v21-unified-write-v2-secret!";
    static const char s_pre[] = "v21-snap-before-overwrite\n";
    static const char s_post[] = "v21-snap-after-overwrite!!\n";
    static const char tmp_d[] = "ephemeral-v21-blob";
    u8 b[64];

    if (afs_create(init_s, "v21_note.txt", (const u8 *)c1, 27u, 9801, &oid1) != 0 || oid1 != 1ull)
        test_fail("v21_ops_create1", (i64)oid1);
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "v21_note.txt"), 9802, 0, 0) != 0 ||
        g64(g_afs_rep + 72, 0) != 1ull || g64(g_afs_rep + 72, 8) != 27ull || g64(g_afs_rep + 72, 16) != 1ull)
        test_fail("v21_ops_stat1", 0);
    if (afs_read(init_s, "v21_note.txt", 9803, &dl) != 0 || dl != 27u || !mem_eq(g_afs_rep + 76, (const u8 *)c1, 27u))
        test_fail("v21_ops_read1", (i64)dl);

    if (afs_write(init_s, oid1, (const u8 *)w2, 28u, 9804, &rev) != 0 || rev != 2ull)
        test_fail("v21_ops_write1", (i64)rev);
    if (afs_read(init_s, "v21_note.txt", 9805, &dl) != 0 || dl != 28u || !mem_eq(g_afs_rep + 76, (const u8 *)w2, 28u))
        test_fail("v21_ops_read2", (i64)dl);

    if (afs_create(ap_s, "v21_snap_src.txt", (const u8 *)s_pre, 26u, 9806, &oid2) != 0 || oid2 != 2ull)
        test_fail("v21_ops_create2", (i64)oid2);
    if (afs_snap_create(init_s, "v21-snap1", 9807, &snid) != 0 || snid != 1ull)
        test_fail("v21_ops_snap_create", (i64)snid);

    /* Write max 4,004 B payload to oid1 (exercises AOSKBLB2 + afs_blob_check + CRC32C). */
    if (afs_write(init_s, oid1, pat4004, 4004u, 9808, &rev) != 0 || rev != 3ull)
        test_fail("v21_ops_write4004", (i64)rev);
    if (afs_read(init_s, "v21_note.txt", 9809, &dl) != 0 || dl != 4004u || !mem_eq(g_afs_rep + 76, pat4004, 4004u))
        test_fail("v21_ops_read4004", (i64)dl);

    /* Overwrite oid2 after snapshot and confirm live vs historical snapshot divergence. */
    if (afs_write(ap_s, oid2, (const u8 *)s_post, 27u, 9810, &rev) != 0 || rev != 2ull)
        test_fail("v21_ops_write2", (i64)rev);
    if (afs_read(init_s, "v21_snap_src.txt", 9811, &dl) != 0 || dl != 27u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)s_post, 27u))
        test_fail("v21_ops_read_live2", (i64)dl);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, snid, oid2, 24, 9812, 0, 0) != 0 ||
        cap_rd_u16(g_afs_rep + 72, 0) != 26u || !mem_eq(g_afs_rep + 76, (const u8 *)s_pre, 26u))
        test_fail("v21_ops_snap_read", 0);

    /* Create oid3, verify 8 B + 24 B seek OP_FS_LIST + stale gen refusal, then delete oid3. */
    if (afs_create(init_s, "v21_temp.log", (const u8 *)tmp_d, 18u, 9813, &oid3) != 0 || oid3 != 3ull)
        test_fail("v21_ops_create3", (i64)oid3);
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 8, 9814, 0, &rl) != 0 || g32(g_afs_rep + 72, 0) != 3u)
        test_fail("v21_ops_list8", (i64)g32(g_afs_rep + 72, 0));
    u64 gen = afs_store_gen(ap_s);
    if (gen == 0ull || g32(g_afs_rep + 72, 16) != 3u) test_fail("v21_ops_list24", (i64)gen);
    if (afs_oid_req(ap_s, OP_FS_LIST, 3, 1, gen + 1ull, 24, 9815, 0, 0) != CAP_ERR_STALE)
        test_fail("v21_ops_list_stale", 0);
    if (afs_oid_req(ap_s, OP_FS_LIST, 3, 1, gen, 24, 9816, 0, 0) != 0 || g32(g_afs_rep + 72, 16) != 2u ||
        g64(g_afs_rep + 72, 24) != 2ull)
        test_fail("v21_ops_list_seek", (i64)g32(g_afs_rep + 72, 16));
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, oid3, 0, 16, 9817, 0, 0) != 0) test_fail("v21_ops_del3", 0);
    if (afs_read(init_s, "v21_temp.log", 9818, 0) != CAP_ERR_ENOENT) test_fail("v21_ops_del3_gone", 0);
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 8, 9819, 0, 0) != 0 || g32(g_afs_rep + 72, 0) != 2u)
        test_fail("v21_ops_list_after_del", (i64)g32(g_afs_rep + 72, 0));

    /* Rights & ABI denials through MIR leaves afs_label_ok / afs_mutate_ok / afs_visible. */
    static u8 big4005[4005];
    if (afs_create(init_s, "../bad", (const u8 *)"x", 1u, 9820, 0) != CAP_ERR_ARG)
        test_fail("v21_ops_bad_label", 0);
    /* Opus L-1: mutating Files requests with plen > 4024 or missing page are rejected at admission (AOS_EINVAL). */
    if (w1_call_send(init_s, CAP_EP_FILES, ((u64)OP_FS_WRITE) | (4025ull << 32), 0, 0, 0) != AOS_EINVAL)
        test_fail("v21_ops_write_env", 0);
    if (w1_call_send(init_s, CAP_EP_FILES, ((u64)OP_FS_DELETE) | (16ull << 32), 0, 0, 0) != AOS_EINVAL)
        test_fail("v21_ops_del_nopage", 0);
    if (afs_create(init_s, "big.log", big4005, 1025u, 9825, 0) != CAP_ERR_SIZE) test_fail("v21_ops_create_size", 0);
    u8 w2b[24];
    p64(w2b, 0, 2ull);
    p64(w2b, 8, 1ull);
    w2_p16(w2b, 16, 1u);
    w2_p16(w2b, 18, 0u);
    w2b[20] = 'x';
    if (afs_call(ap_s, OP_FS_WRITE, w2b, 21u, 9822, 0, 0) != CAP_ERR_RIGHTS) test_fail("v21_ops_deny_sp2_wr", 0);
    if (afs_call(init_s, OP_FS_READ, b, afs_path_req(b, 2, "sunset.ppm"), 9823, 0, 0) != CAP_ERR_RIGHTS)
        test_fail("v21_ops_deny_sp2_rd", 0);
    if (afs_oid_req(init_s, OP_FS_LIST, 2, 0, 0, 8, 9824, 0, 0) != CAP_ERR_RIGHTS)
        test_fail("v21_ops_deny_sp2_ls", 0);

    /* M1 #5: exact AOSKBLB2 boundary at 3,963 B (zero-gap 1:BLOB) and 3,964 B (minimum canonical AOSKBLB2). */
    static u8 pat3963[3963], pat3964[3964];
    afs_pattern(pat3963, 3963u, 39u);
    afs_pattern(pat3964, 3964u, 64u);
    u64 oid3963 = 0, oid3964 = 0;
    if (afs_create(init_s, "v21_b3963.txt", (const u8 *)"b", 1u, 9826, &oid3963) != 0)
        test_fail("v21_ops_cr3963", 0);
    if (afs_write(init_s, oid3963, pat3963, 3963u, 9827, &rev) != 0 || rev != 2ull)
        test_fail("v21_ops_wr3963", (i64)rev);
    if (afs_read(init_s, "v21_b3963.txt", 9828, &dl) != 0 || dl != 3963u || !mem_eq(g_afs_rep + 76, pat3963, 3963u))
        test_fail("v21_ops_rd3963", (i64)dl);
    if (afs_create(init_s, "v21_b3964.txt", (const u8 *)"c", 1u, 9829, &oid3964) != 0)
        test_fail("v21_ops_cr3964", 0);
    if (afs_write(init_s, oid3964, pat3964, 3964u, 9830, &rev) != 0 || rev != 2ull)
        test_fail("v21_ops_wr3964", (i64)rev);
    if (afs_read(init_s, "v21_b3964.txt", 9831, &dl) != 0 || dl != 3964u || !mem_eq(g_afs_rep + 76, pat3964, 3964u))
        test_fail("v21_ops_rd3964", (i64)dl);

    /* H1: real Section 2.2 tainted-domain enforcement in V2.1 mode (no dom_sinks_ceil=63 fallback!).
     *   (a) hwm=2 writer sends OP_FS_CREATE sid=3 cls=1 sinks=63 -> write-down refused (CAP_ERR_RIGHTS, no mutation).
     *   (b) hwm=1, sinks_ceil=5 writer sends OP_FS_CREATE sid=3 cls=1 sinks=63 -> tightened to sinks=5; reading it
     *       into an untainted domain folds dom_hwm>=1 and dom_sinks_ceil==5 via kernel reply-descriptor folding!
     *   (c) hwm=1, sinks_ceil=0 writer sends OP_FS_CREATE sid=3 cls=1 sinks=63 -> tightened to sinks=0 (never widened
     *       to 63!), so OP_FS_READ/OP_FS_STAT return CAP_ERR_ENOENT (lacks SINK-LOCAL). */
    u32 ap_hwm0 = doms[ap_s].dom_hwm, ap_sk0 = doms[ap_s].dom_sinks_ceil;
    u64 gen_wd = g_afs_store_gen;
    doms[ap_s].dom_hwm = 2u;
    doms[ap_s].dom_sinks_ceil = 63u;
    if (afs_create_cls_sinks(ap_s, "v21_wd_deny.txt", 1u, 63u, (const u8 *)"wd", 2u, 9832, 0, 0) != CAP_ERR_RIGHTS ||
        g_afs_store_gen != gen_wd)
        test_fail("v21_ops_h1_writedown", (i64)g_afs_store_gen);
    if (afs_read(init_s, "v21_wd_deny.txt", 9833, 0) != CAP_ERR_ENOENT) test_fail("v21_ops_h1_wd_gone", 0);

    static const char t5_body[] = "v21-restricted-sinks5!";
    doms[ap_s].dom_hwm = 1u;
    doms[ap_s].dom_sinks_ceil = 5u;
    if (afs_create_cls_sinks(ap_s, "v21_taint5.txt", 1u, 63u, (const u8 *)t5_body, 22u, 9834, 0, 0) != 0)
        test_fail("v21_ops_h1_taint5_cr", 0);
    doms[init_s].dom_hwm = 0u;
    doms[init_s].dom_sinks_ceil = 63u;
    if (afs_read(init_s, "v21_taint5.txt", 9835, &dl) != 0 || dl != 22u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)t5_body, 22u))
        test_fail("v21_ops_h1_taint5_rd", (i64)dl);
    if (doms[init_s].dom_hwm < 1u || doms[init_s].dom_sinks_ceil != 5u)
        test_fail("v21_ops_h1_taint5_fold", (i64)((doms[init_s].dom_hwm << 8) | doms[init_s].dom_sinks_ceil));

    static const char t4_body[] = "v21-nosinklocal-locked";
    doms[ap_s].dom_hwm = 1u;
    doms[ap_s].dom_sinks_ceil = 4u; /* SINK-IPC-LOCAL only (no SINK-LOCAL bit 0): never widened to 31/63! */
    if (afs_create_cls_sinks(ap_s, "v21_taint4.txt", 1u, 63u, (const u8 *)t4_body, 22u, 9836, 0, 0) != 0)
        test_fail("v21_ops_h1_taint4_cr", 0);
    /* With dom_sinks_ceil == 0 (lacks SINK-IPC-LOCAL), kernel cap_egress_allowed itself denies IPC send! */
    doms[ap_s].dom_sinks_ceil = 0u;
    if (afs_create_cls_sinks(ap_s, "v21_taint0.txt", 1u, 63u, (const u8 *)t4_body, 22u, 9837, 0, 0) !=
        AFS_SEND_ERR(AOS_EPERM))
        test_fail("v21_ops_h1_taint0_egress", 0);
    doms[ap_s].dom_hwm = ap_hwm0;
    doms[ap_s].dom_sinks_ceil = ap_sk0;
    if (afs_read(ap_s, "v21_taint4.txt", 9838, 0) != CAP_ERR_ENOENT) test_fail("v21_ops_h1_taint4_rd", 0);
    if (afs_call(ap_s, OP_FS_STAT, b, afs_path_req(b, 3, "v21_taint4.txt"), 9839, 0, 0) != CAP_ERR_ENOENT)
        test_fail("v21_ops_h1_taint4_st", 0);

    test_stop_smp_timer();
    print("CAPSTONE_V21_AFS_OPS_OK create=1 write4004=1 b3963=1 b3964=1 list=1 delete=1 snap=1 rights=1 taint=1\n");
    poweroff(0);
}

/* Cold-reboot verification of encrypted state written by afs_v21_test_ops (incl. 3963/3964 B boundary,
 * persistent restricted taint labels sinks=5 and sinks=0) plus post-reboot encrypted OP_FS_WRITE. */
static _Noreturn void afs_v21_test_reboot(void) {
    unsigned init_s = 0, disp_s = 0, ap_s = 0;
    int blk_s = -1, files_s = -1;
    afs_v21_boot_svcs(&init_s, &blk_s, &files_s, &disp_s, &ap_s);
    (void)disp_s;
    static u8 pat4004[4004], pat3963[3963], pat3964[3964];
    afs_pattern(pat4004, 4004u, 21u);
    afs_pattern(pat3963, 3963u, 39u);
    afs_pattern(pat3964, 3964u, 64u);
    static const char s_pre[] = "v21-snap-before-overwrite\n";
    static const char s_post[] = "v21-snap-after-overwrite!!\n";
    static const char s_rb[] = "v21-post-reboot-write-ok!\n";
    static const char t5_body[] = "v21-restricted-sinks5!";
    u32 dl = 0;
    u64 rev = 0;

    /* H1 cold-reboot persistence: fresh untainted init_s reads v21_taint5.txt and MUST fold hwm>=1, sinks_ceil==5! */
    if (doms[init_s].dom_hwm != 0u || doms[init_s].dom_sinks_ceil != 63u)
        test_fail("v21_rb_init_clean", (i64)doms[init_s].dom_sinks_ceil);
    if (afs_read(init_s, "v21_taint5.txt", 9848, &dl) != 0 || dl != 22u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)t5_body, 22u))
        test_fail("v21_rb_taint5_rd", (i64)dl);
    if (doms[init_s].dom_hwm < 1u || doms[init_s].dom_sinks_ceil != 5u)
        test_fail("v21_rb_taint5_fold", (i64)((doms[init_s].dom_hwm << 8) | doms[init_s].dom_sinks_ceil));
    if (afs_read(ap_s, "v21_taint4.txt", 9849, 0) != CAP_ERR_ENOENT) test_fail("v21_rb_taint4_hidden", 0);

    /* Visible objects = 5 (v21_note, v21_snap_src, v21_b3963, v21_b3964, v21_taint5; v21_taint4 hidden!). */
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 8, 9850, 0, 0) != 0 || g32(g_afs_rep + 72, 0) != 5u)
        test_fail("v21_rb_list8", (i64)g32(g_afs_rep + 72, 0));
    u64 gen = afs_store_gen(init_s);
    if (gen == 0ull || g32(g_afs_rep + 72, 16) != 5u) test_fail("v21_rb_list24", (i64)gen);
    if (afs_read(init_s, "v21_note.txt", 9851, &dl) != 0 || dl != 4004u || !mem_eq(g_afs_rep + 76, pat4004, 4004u))
        test_fail("v21_rb_read4004", (i64)dl);
    if (afs_read(init_s, "v21_b3963.txt", 9857, &dl) != 0 || dl != 3963u || !mem_eq(g_afs_rep + 76, pat3963, 3963u))
        test_fail("v21_rb_read3963", (i64)dl);
    if (afs_read(init_s, "v21_b3964.txt", 9858, &dl) != 0 || dl != 3964u || !mem_eq(g_afs_rep + 76, pat3964, 3964u))
        test_fail("v21_rb_read3964", (i64)dl);
    if (afs_read(init_s, "v21_snap_src.txt", 9852, &dl) != 0 || dl != 27u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)s_post, 27u))
        test_fail("v21_rb_read2", (i64)dl);
    if (afs_read(init_s, "v21_temp.log", 9853, 0) != CAP_ERR_ENOENT) test_fail("v21_rb_del_gone", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 1, 2, 24, 9854, 0, 0) != 0 ||
        cap_rd_u16(g_afs_rep + 72, 0) != 26u || !mem_eq(g_afs_rep + 76, (const u8 *)s_pre, 26u))
        test_fail("v21_rb_snap", 0);
    if (afs_write(ap_s, 2ull, (const u8 *)s_rb, 26u, 9855, &rev) != 0 || rev != 3ull)
        test_fail("v21_rb_write2", (i64)rev);
    if (afs_read(init_s, "v21_snap_src.txt", 9856, &dl) != 0 || dl != 26u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)s_rb, 26u))
        test_fail("v21_rb_read2_post", (i64)dl);

    test_stop_smp_timer();
    print("CAPSTONE_V21_AFS_REBOOT_OK list=5 read4004=1 b3963=1 b3964=1 snap=1 taint=1 post_write=1\n");
    poweroff(0);
}

static _Noreturn void afs_test_ops(void) {
    if (afs_is_v21_tpm_mode()) afs_v21_test_ops();
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    afs_check_ttls();
    u64 oid = 0;
    u8 b[64];
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9001, 0, 0) != CAP_ERR_ENOENT)
        test_fail("afs_boot_stat0", 0);
    u32 ce = afs_create(init_s, "boot.log", (const u8 *)"capstone-w1-boot-ok\n", 20, 9002, &oid);
    if (ce != 0 || oid != 1) test_fail("afs_boot_create", (i64)((oid << 20) | ce));
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9003, 0, 0) != 0 || g64(g_afs_rep, 48) != 1)
        test_fail("afs_boot_stat_diag", (i64)g64(g_afs_rep, 48));
    afs_check_denials(init_s, disp_s, ap_s);
    afs_check_snapshots(init_s, disp_s, ap_s);
    afs_check_reply_survives(init_s, ap_s);
    u32 total = 0;
    afs_check_pagination(init_s, ap_s, &total);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_OPS_OK");
    kv("objs", total);
    kv("files", (u64)files_s);
    print(" write4004=1 delete=1 snapshots=1 rights=1 reply_ab=1 pages=2\n");
    poweroff(0);
}

/* Waits for the Files generation to be fully reaped after a test cut. */
static void afs_wait_files_dead(void) {
    u64 t0 = rdtsc(), lim = 5000ull * tsc_khz;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        u64 rf = spin_lock_irqsave(&sched_lock);
        i64 dying = kcore_leaf_dom_table_op((u8 *)doms, sizeof doms, st, ST_LEN, 4, 0);
        spin_unlock_irqrestore(&sched_lock, rf);
        if (find_live_slot_by_dom_id(DOM_FILES) < 0 &&
            __atomic_load_n(&g_deferred_files_slot, __ATOMIC_ACQUIRE) < 0 && !dying)
            return;
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    test_fail("afs_cut_not_dead", 0);
}

/* A failed flush during publication: issued-indeterminate reply, all three Spaces fenced, nothing delivered by the
 * halted generation, no self-recovery, then recovery by a fresh Files generation. */
static void afs_check_failed_flush(unsigned init_s, int *files_s) {
    u64 oc = 0;
    u8 b[64];
    g_test_files_fail_flush = 5;
    u32 e = afs_create(init_s, "ff.log", (const u8 *)"ffff", 4, 9580, 0);
    g_test_files_fail_flush = 0;
    if (e != CAP_ERR_DEV_FAULT) test_fail("afs_ff_err", (i64)e);
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (!g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) == 0) test_fail("afs_ff_fence", sid);
    /* The kernel store fence (not the guest guard) refuses admission and revoked Files readiness. */
    if (!g_afs_fence || __atomic_load_n(&doms[*files_s].svc_ready, __ATOMIC_SEQ_CST) != 0) test_fail("afs_ff_kfence", 0);
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "okxb"), 9582, &oc, 0) != AFS_SEND_ERR(AOS_EAGAIN))
        test_fail("afs_ff_delivery", 0);
    if (sys_cap32_op((unsigned)*files_s, CAP32_OP_SPACE_MUT_RECOVER, 3, 0) != AOS_EPERM)
        test_fail("afs_ff_selfrecover", 0);
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)*files_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_ff_respawn", 0);
    *files_s = test_wait_svc_ready(DOM_FILES, 5000);
    if (*files_s < 0) test_fail("afs_ff_ready", 0);
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) != 0) test_fail("afs_ff_recover", sid);
    if (afs_create(init_s, "ff2.log", (const u8 *)"ff22", 4, 9583, 0) != 0) test_fail("afs_ff_after", 0);
}

/* Live KVM V2.1 crash-recovery & L2 commit-fault regression through unified v21_publish_state:
 *   4a: crash between superblock write+flush and KS_OP_AOSK_STAGE_ROOT -> RECONCILE recovery to prior committed gen;
 *   4b: crash between KS_OP_AOSK_STAGE_ROOT and KS_OP_AOSK_COMMIT -> RECONCILE recovery to prior committed gen;
 *   L2: fatal KS_OP_AOSK_COMMIT fault -> STORE_FENCE + clean SYS_EXIT releasing tx ownership for respawn + RECONCILE. */
static _Noreturn void afs_v21_test_crash(void) {
    unsigned init_s = 0, disp_s = 0, ap_s = 0;
    int blk_s = -1, files_s = -1;
    afs_v21_boot_svcs(&init_s, &blk_s, &files_s, &disp_s, &ap_s);
    (void)disp_s;
    (void)ap_s;
    static const char v1_d[] = "v21-crash-v1-initial!";
    static const char v2_pre[] = "v21-crash-v2-prestage";
    static const char v2_ok[] = "v21-crash-v2-after4a!";
    static const char v3_stg[] = "v21-crash-v3-staged!!";
    static const char v3_ok[] = "v21-crash-v3-after4b!";
    static const char v4_fail[] = "v21-crash-v4-comfail!";
    static const char v5_fin[] = "v21-crash-v5-final-ok";
    u64 oid = 0, rev = 0;
    u32 dl = 0;
    if (afs_create(init_s, "crash.txt", (const u8 *)v1_d, 21u, 9500, &oid) != 0 || oid != 1ull)
        test_fail("v21_cr_init", (i64)oid);
    u64 g0 = afs_store_gen(init_s);

    /* 4a: crash between superblock write+flush and KS_OP_AOSK_STAGE_ROOT -> clean recovery to prior gen g0 / v1_d. */
    g_test_v21_ks_cut_op = KS_OP_AOSK_STAGE_ROOT;
    u32 e = afs_write(init_s, oid, (const u8 *)v2_pre, 21u, 9501, 0);
    g_test_v21_ks_cut_op = 0u;
    if (e == 0) test_fail("v21_cr4a_acked", 0);
    afs_wait_files_dead();
    if (!g_afs_fence) test_fail("v21_cr4a_fence", 0);
    files_s = afs_v21_respawn_files(init_s);
    if (g_afs_fence || afs_store_gen(init_s) != g0) test_fail("v21_cr4a_gen", (i64)afs_store_gen(init_s));
    if (afs_read(init_s, "crash.txt", 9502, &dl) != 0 || dl != 21u || !mem_eq(g_afs_rep + 76, (const u8 *)v1_d, 21u))
        test_fail("v21_cr4a_read", (i64)dl);
    if (afs_write(init_s, oid, (const u8 *)v2_ok, 21u, 9503, &rev) != 0 || rev != 2ull)
        test_fail("v21_cr4a_postwr", (i64)rev);
    u64 g1 = afs_store_gen(init_s);
    if (g1 != g0 + 1ull) test_fail("v21_cr4a_g1", (i64)g1);

    /* 4b: crash between KS_OP_AOSK_STAGE_ROOT and KS_OP_AOSK_COMMIT -> clean RECONCILE recovery to prior gen g1. */
    g_test_v21_ks_cut_op = KS_OP_AOSK_COMMIT;
    e = afs_write(init_s, oid, (const u8 *)v3_stg, 21u, 9504, 0);
    g_test_v21_ks_cut_op = 0u;
    if (e == 0) test_fail("v21_cr4b_acked", 0);
    afs_wait_files_dead();
    if (!g_afs_fence) test_fail("v21_cr4b_fence", 0);
    files_s = afs_v21_respawn_files(init_s);
    if (g_afs_fence || afs_store_gen(init_s) != g1) test_fail("v21_cr4b_gen", (i64)afs_store_gen(init_s));
    if (afs_read(init_s, "crash.txt", 9505, &dl) != 0 || dl != 21u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)v2_ok, 21u))
        test_fail("v21_cr4b_read", (i64)dl);
    if (afs_write(init_s, oid, (const u8 *)v3_ok, 21u, 9506, &rev) != 0 || rev != 3ull)
        test_fail("v21_cr4b_postwr", (i64)rev);
    u64 g2 = afs_store_gen(init_s);
    if (g2 != g1 + 1ull) test_fail("v21_cr4b_g2", (i64)g2);

    /* L2: fatal KS_OP_AOSK_COMMIT store fault -> CAP32_OP_STORE_FENCE + clean SYS_EXIT releasing tx ownership. */
    g_test_v21_ks_fail_op = KS_OP_AOSK_COMMIT;
    u64 oc = 0;
    u8 wb[20 + 21];
    p64(wb, 0, 3ull);
    p64(wb, 8, oid);
    w2_p16(wb, 16, 21u);
    w2_p16(wb, 18, 0u);
    memcpy(wb + 20, v4_fail, 21u);
    e = afs_call(init_s, OP_FS_WRITE, wb, sizeof wb, 9508, &oc, 0);
    g_test_v21_ks_fail_op = 0u;
    if (e != CAP_ERR_DEV_FAULT || oc != OUTCOME_ISSUED_INDETERMINATE)
        test_fail("v21_l2_err", (i64)((e << 8) | oc));
    afs_wait_files_dead(); /* proves Files exited cleanly instead of staying wedged on an active tx */
    if (!g_afs_fence) test_fail("v21_l2_fence", 0);
    files_s = afs_v21_respawn_files(init_s);
    if (g_afs_fence || afs_store_gen(init_s) != g2) test_fail("v21_l2_recover", (i64)afs_store_gen(init_s));
    if (afs_read(init_s, "crash.txt", 9509, &dl) != 0 || dl != 21u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)v3_ok, 21u))
        test_fail("v21_l2_priord", (i64)dl);
    if (afs_write(init_s, oid, (const u8 *)v5_fin, 21u, 9510, &rev) != 0 || rev != 4ull)
        test_fail("v21_l2_postwr", (i64)rev);
    if (afs_read(init_s, "crash.txt", 9511, &dl) != 0 || dl != 21u ||
        !mem_eq(g_afs_rep + 76, (const u8 *)v5_fin, 21u))
        test_fail("v21_l2_postrd", (i64)dl);

    test_stop_smp_timer();
    print("CAPSTONE_V21_AFS_CRASH_OK pre_stage=1 post_stage_rb=1 commit_fault_l2=1\n");
    poweroff(0);
}

static _Noreturn void afs_test_cut(void) {
    if (afs_is_v21_tpm_mode()) afs_v21_test_crash();
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    u32 present = 0, absent = 0;
    for (u32 k = 1; k <= 12; ++k) {
        char nm[6] = {'c', 'u', 't', (char)('a' + k), 0, 0};
        u64 gen0 = doms[files_s].dom_gen;
        g_test_files_cut_flush = k;
        u32 e = afs_create(init_s, nm, (const u8 *)nm, 4, 9500 + k, 0);
        g_test_files_cut_flush = 0;
        if (e == 0) test_fail("afs_cut_acked", k);
        afs_wait_files_dead();
        if (!g_space_needs_reconcile[3] || (g_space_epoch[3] & 1ull) == 0) test_fail("afs_cut_fence", k);
        if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut_respawn", k);
        files_s = test_wait_svc_ready(DOM_FILES, 5000);
        if (files_s < 0 || doms[files_s].dom_gen <= gen0) test_fail("afs_cut_ready", k);
        if (g_space_needs_reconcile[3] || (g_space_epoch[3] & 1ull) != 0) test_fail("afs_cut_recover", k);
        u32 dl = 0;
        u32 r = afs_read(init_s, nm, 9520 + k, &dl);
        if (r == 0) {
            if (dl != 4 || !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)(nm), 4))
                test_fail("afs_cut_torn_read", k);
            present++;
        } else if (r == CAP_ERR_ENOENT) {
            absent++;
        } else {
            test_fail("afs_cut_read", (i64)((k << 16) | r));
        }
        char cn[6] = {'o', 'k', 'x', (char)('a' + k), 0, 0};
        if (afs_create(init_s, cn, (const u8 *)cn, 4, 9540 + k, 0) != 0) test_fail("afs_cut_after", k);
    }
    for (u32 k = 1; k <= 12; ++k) {
        char cn[6] = {'o', 'k', 'x', (char)('a' + k), 0, 0};
        if (afs_read(init_s, cn, 9560 + k, 0) != 0) test_fail("afs_cut_ctl_lost", k);
    }
    if (present == 0 || absent == 0) test_fail("afs_cut_frontier", (i64)((present << 16) | absent));
    afs_check_failed_flush(init_s, &files_s);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_CUT_OK");
    kv("cuts", 12);
    kv("present", present);
    kv("absent", absent);
    print(" fence=1 recover=1 writable=1 failed_flush_halt=1\n");
    poweroff(0);
}

/* Live KVM V2.1 storage stress regression (M1 #1, #2, #3):
 *   1. bseq cursor wrapping past 254 (140 overwrites = 280+ bseq allocations) with verified readback;
 *   2. freed LBA reuse across GC cycles while snapshot pins both an overwritten blob and a deleted blob alive;
 *   3. V21_MAX_LIVE_BLKS (24) quota -> clean CAP_ERR_QUOTA refusal + exact state rollback (S restored from B). */
static _Noreturn void afs_v21_test_storage_stress(void) {
    unsigned init_s = 0, disp_s = 0, ap_s = 0;
    int blk_s = -1, files_s = -1;
    afs_v21_boot_svcs(&init_s, &blk_s, &files_s, &disp_s, &ap_s);
    (void)disp_s;
    (void)ap_s;
    static u8 pat_a0[300], pat_b0[300], pat_cur[300], pat_q[64];
    afs_pattern(pat_a0, 300u, 101u);
    afs_pattern(pat_b0, 300u, 202u);

    u64 oid_a = 0, oid_b = 0, snid = 0, rev = 0;
    u32 dl = 0;
    if (afs_create(init_s, "pin_a.txt", pat_a0, 300u, 9600, &oid_a) != 0 || oid_a != 1ull)
        test_fail("v21_st_cr_a", (i64)oid_a);
    if (afs_create(init_s, "pin_b.txt", pat_b0, 300u, 9601, &oid_b) != 0 || oid_b != 2ull)
        test_fail("v21_st_cr_b", (i64)oid_b);
    if (afs_snap_create(init_s, "s_pin", 9602, &snid) != 0 || snid != 1ull) test_fail("v21_st_snap", (i64)snid);
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, oid_b, 0, 16, 9603, 0, 0) != 0) test_fail("v21_st_del_b", 0);

    /* 140 overwrites = 280 new bseq allocations (1 blob + 1 ckpt each) -> wraps bseq past 254 -> 1 and reuses
     * freed LBAs across dozens of GC cycles while s_pin keeps pat_a0 and pat_b0 alive. */
    for (u32 i = 0; i < 140u; ++i) {
        afs_pattern(pat_cur, 300u, 1000u + i);
        if (afs_write(init_s, oid_a, pat_cur, 300u, 9610u + i, &rev) != 0 || rev != (u64)(i + 2u))
            test_fail("v21_st_wrap_wr", (i64)i);
        if ((i % 20u) == 19u || i == 139u) {
            if (afs_read(init_s, "pin_a.txt", 9760u + i, &dl) != 0 || dl != 300u ||
                !mem_eq(g_afs_rep + 76, pat_cur, 300u))
                test_fail("v21_st_wrap_rd", (i64)i);
            if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, snid, oid_a, 24, 9780u + i, 0, 0) != 0 ||
                cap_rd_u16(g_afs_rep + 72, 0) != 300u || !mem_eq(g_afs_rep + 76, pat_a0, 300u))
                test_fail("v21_st_snap_a", (i64)i);
            if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, snid, oid_b, 24, 9800u + i, 0, 0) != 0 ||
                cap_rd_u16(g_afs_rep + 72, 0) != 300u || !mem_eq(g_afs_rep + 76, pat_b0, 300u))
                test_fail("v21_st_snap_b", (i64)i);
        }
    }
    if (afs_read(init_s, "pin_b.txt", 9820, 0) != CAP_ERR_ENOENT) test_fail("v21_st_b_gone", 0);

    /* M1 #3: fill remaining live blocks until V21_MAX_LIVE_BLKS (24) returns clean CAP_ERR_QUOTA + rollback. */
    u32 made = 0;
    u64 first_q_oid = 0, last_q_oid = 0;
    for (u32 i = 0; i < 24u; ++i) {
        char nm[8] = {'q', (char)('0' + i / 10u), (char)('0' + i % 10u), '.', 't', 'x', 't', 0};
        afs_pattern(pat_q, 64u, 2000u + i);
        u64 qoid = 0, qoc = 0;
        u32 qe = afs_create_cls_sinks(init_s, nm, 1u, 31u, pat_q, 64u, 9830u + i, &qoid, &qoc);
        if (qe == CAP_ERR_QUOTA) {
            if (qoc != OUTCOME_CLEAN_NONE) test_fail("v21_st_quota_oc", (i64)qoc);
            break;
        }
        if (qe != 0) test_fail("v21_st_quota_cr", (i64)((i << 16) | qe));
        if (made == 0u) first_q_oid = qoid;
        last_q_oid = qoid;
        made++;
    }
    if (made < 15u || made >= 24u) test_fail("v21_st_quota_cnt", (i64)made);
    u64 gen_q = afs_store_gen(init_s);
    u64 ov_oc = 0;
    afs_pattern(pat_q, 64u, 2999u);
    if (afs_create_cls_sinks(init_s, "quota_over.txt", 1u, 31u, pat_q, 64u, 9860, 0, &ov_oc) != CAP_ERR_QUOTA ||
        ov_oc != OUTCOME_CLEAN_NONE || afs_store_gen(init_s) != gen_q)
        test_fail("v21_st_quota_refuse", (i64)ov_oc);
    if (afs_read(init_s, "quota_over.txt", 9861, 0) != CAP_ERR_ENOENT) test_fail("v21_st_quota_rollback", 0);
    if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 8, 9862, 0, 0) != 0 || g32(g_afs_rep + 72, 0) != 1u + made)
        test_fail("v21_st_quota_list", (i64)g32(g_afs_rep + 72, 0));

    /* Delete one object to reclaim a live block slot, then create a new object and confirm rolled-back next_oid. */
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, first_q_oid, 0, 16, 9863, 0, 0) != 0) test_fail("v21_st_quota_del", 0);
    u64 post_oid = 0;
    if (afs_create(init_s, "after_quota.txt", pat_q, 64u, 9864, &post_oid) != 0 || post_oid != last_q_oid + 1ull)
        test_fail("v21_st_quota_after", (i64)post_oid);
    if (afs_read(init_s, "after_quota.txt", 9865, &dl) != 0 || dl != 64u || !mem_eq(g_afs_rep + 76, pat_q, 64u))
        test_fail("v21_st_quota_after_rd", (i64)dl);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, snid, oid_a, 24, 9866, 0, 0) != 0 ||
        cap_rd_u16(g_afs_rep + 72, 0) != 300u || !mem_eq(g_afs_rep + 76, pat_a0, 300u))
        test_fail("v21_st_snap_a_final", 0);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, snid, oid_b, 24, 9867, 0, 0) != 0 ||
        cap_rd_u16(g_afs_rep + 72, 0) != 300u || !mem_eq(g_afs_rep + 76, pat_b0, 300u))
        test_fail("v21_st_snap_b_final", 0);

    test_stop_smp_timer();
    print("CAPSTONE_V21_AFS_STRESS_OK bseq_wrap=140 snap_pin=1 quota_made=");
    num(made);
    print(" quota_rollback=1\n");
    poweroff(0);
}

/* Compaction is triggered naturally (no guest knob): writes of fresh content fill the ring and the blob index until
 * Files compacts; a compaction shows as a second committed store generation within one write. */
static _Noreturn void afs_test_compact(void) {
    if (afs_is_v21_tpm_mode()) afs_v21_test_storage_stress();
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    u64 oid = 0, rev = 0, sn0 = 0, sn = 0;
    static u8 data[600];
    if (afs_snap_create(init_s, "gen0", 9599, &sn0) != 0 || sn0 != 1) test_fail("afs_cmp_snap0", (i64)sn0);
    if (afs_create(init_s, "cmp.log", (const u8 *)"v0", 2, 9600, &oid) != 0) test_fail("afs_cmp_create", 0);
    if (afs_create(init_s, "keep.log", (const u8 *)"keep", 4, 9601, 0) != 0) test_fail("afs_cmp_keep", 0);
    if (afs_snap_create(init_s, "base", 9602, &sn) != 0 || sn != 2) test_fail("afs_cmp_snap", (i64)sn);
    u32 i = 0, compactions = 0, last_i = 0;
    u32 cur_seed = 0, wrap_cuts = 0, rcuts = 0;
    u64 want_rev = 1;
    while (i < 1200u && (compactions == 0 || i < last_i + 160u)) { /* compact, then append across the ring wrap */
        ++i;
        if (compactions > 0 && (i - last_i) % 20u == 0) { /* sector-model cuts across the wrap migration */
            if (afs_cut_cycle(init_s, oid, "cmp.log", sizeof data, 6, 0x0f, 0, 0, i, cur_seed, &rcuts)) {
                cur_seed = i;
                want_rev++;
            }
            wrap_cuts++;
            continue;
        }
        afs_pattern(data, sizeof data, i);
        u64 g0 = g_afs_store_gen;
        if (afs_write(init_s, oid, data, sizeof data, 9610 + i, &rev) != 0 || rev != ++want_rev)
            test_fail("afs_cmp_write", i);
        cur_seed = i;
        if (g_afs_store_gen == g0 + 2) {
            compactions++;
            last_i = i;
        } else if (g_afs_store_gen != g0 + 1) {
            test_fail("afs_cmp_gen", (i64)(g_afs_store_gen - g0));
        }
    }
    if (compactions < 1u || wrap_cuts < 4u) test_fail("afs_cmp_none", i);
    for (u32 k = 1; k <= 3; ++k) { /* writes through the compacted interval */
        ++i;
        afs_pattern(data, sizeof data, i);
        if (afs_write(init_s, oid, data, sizeof data, 9610 + i, &rev) != 0 || rev != ++want_rev)
            test_fail("afs_cmp_post", k);
    }
    (void)last_i;
    afs_pattern(data, sizeof data, 7777); /* fixed final content checked again by the cold-boot replay (mode 196) */
    if (afs_write(init_s, oid, data, sizeof data, 9600 + 1300, &rev) != 0) test_fail("afs_cmp_final", 0);
    u32 dl = 0;
    if (afs_read(init_s, "cmp.log", 9650, &dl) != 0 || dl != sizeof data ||
        !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)(data), dl))
        test_fail("afs_cmp_read", (i64)dl);
    if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, sn, oid, 24, 9651, 0, 0) != 0 ||
        !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)("v0"), 2))
        test_fail("afs_cmp_snap_read", 0);
    if (afs_read(init_s, "keep.log", 9652, &dl) != 0 || dl != 4) test_fail("afs_cmp_keep_read", 0);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_COMPACT_OK");
    kv("writes", i);
    kv("compactions", compactions);
    kv("wrap_cuts", wrap_cuts);
    print(" snap_read=1\n");
    poweroff(0);
}

/* Cold-boot replay check of the state written by modes 193 and 195 (canonical Checkpoint replay after compaction). */
static _Noreturn void afs_test_reboot(void) {
    if (afs_is_v21_tpm_mode()) afs_v21_test_reboot();
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    static u8 data[4004];
    u32 dl = 0, checks = 0;
    if (afs_read(init_s, "a.txt", 9700, &dl) == 0) {
        afs_pattern(data, 4004, 3);
        if (dl != 4004 || !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)(data), 4004))
            test_fail("afs_rb_a", (i64)dl);
        if (afs_read(init_s, "b.txt", 9701, 0) != CAP_ERR_ENOENT) test_fail("afs_rb_b", 0);
        if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 1, 3, 24, 9702, 0, 0) != 0 ||
            !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)("BBBB"), 4))
            test_fail("afs_rb_snap", 0);
        if (afs_oid_req(init_s, OP_FS_LIST, 3, 0, 0, 8, 9703, 0, 0) != CAP_ERR_SIZE) test_fail("afs_rb_list", 0);
        checks++;
    }
    if (afs_read(init_s, "cmp.log", 9710, &dl) == 0) {
        afs_pattern(data, 600, 7777);
        if (dl != 600 || !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)(data), 600))
            test_fail("afs_rb_cmp", (i64)dl);
        /* Generation-0 genesis snapshot (id 1) survived compaction + cold reboot and stays readable as empty:
         * duplicate create of "gen0" returns CAP_ERR_EXIST (proving retention) while reading object 1 in it returns
         * CAP_ERR_ENOENT (proving it is empty). */
        if (afs_snap_create(init_s, "gen0", 9709, 0) != CAP_ERR_EXIST)
            test_fail("afs_rb_cmp_snap0_exist", 0);
        if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 1, 1, 24, 9710, 0, 0) != CAP_ERR_ENOENT)
            test_fail("afs_rb_cmp_snap0", 0);
        if (afs_oid_req(init_s, OP_FS_SNAP_READ, 3, 2, 1, 24, 9711, 0, 0) != 0 ||
            !mem_eq((const u8 *)(g_afs_rep + 76), (const u8 *)("v0"), 2))
            test_fail("afs_rb_cmp_snap", 0);
        if (afs_create(init_s, "post.log", (const u8 *)"post", 4, 9712, 0) != 0) test_fail("afs_rb_post", 0);
        checks++;
    }
    if (checks == 0) test_fail("afs_rb_nothing", 0);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_REBOOT_OK");
    kv("checks", checks);
    print("\n");
    poweroff(0);
}

/* ---- 512 B volatile/durable sector model cuts (VMM --afs-sector-model) ---- */

/* VMM sector-model status: violations (second write before a flush) | applied cuts << 16. */
static u32 afs_cut_port_stat(void) {
    u32 v;
    __asm__ volatile("inl %1, %0" : "=a"(v) : "d"((u16)0x5f0));
    return v;
}

/* Waits until a Files generation is ready (slot), has died (-1) or the deadline passed (-2). */
static int afs_wait_ready_or_dead(u64 timeout_ms) {
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        int s = find_live_slot_by_dom_id(DOM_FILES);
        if (s < 0) return -1;
        if (__atomic_load_n(&doms[s].svc_ready, __ATOMIC_SEQ_CST) == 1) return s;
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    return -2;
}

/* Respawns Files after a cut (optionally cutting the recovering generation at its rk-th flush with only rmask
 * durable) until a generation is ready; counts recovery-time cuts in *rcuts. */
static void afs_recover_after_cut(unsigned init_s, u32 rk, u32 rmask, u32 *rcuts, u32 tag) {
    for (u32 attempt = 0; attempt < 4u; ++attempt) {
        if (rk && attempt == 0) {
            g_test_files_cut_mask = 0x100u | rmask;
            g_test_files_cut_flush = rk;
        }
        if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_sec_respawn", tag);
        int r = afs_wait_ready_or_dead(8000);
        g_test_files_cut_flush = 0;
        g_test_files_cut_mask = 0;
        if (r >= 0) {
            for (unsigned sid = 1; sid <= 3; ++sid)
                if (g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) != 0 || g_afs_fence)
                    test_fail("afs_sec_reopen", tag);
            return;
        }
        if (r == -2) test_fail("afs_sec_ready", tag);
        (*rcuts)++;
        afs_wait_files_dead();
    }
    test_fail("afs_sec_never_ready", tag);
}

/* One sector-model cut of a `len` B rewrite of object `oid` / `path` at Files' k-th flush with only `mask` sectors of
 * the single unflushed block durable, recovery (optionally cut again), then an all-or-nothing content check. Returns
 * 1 when the new content committed, 0 when the old content survived. */
static int afs_cut_cycle(unsigned init_s, u64 oid, const char *path, u32 len, u32 k, u32 mask, u32 rk, u32 rmask,
                         u32 seed, u32 old_seed, u32 *rcuts) {
    static u8 nd[600], od[600];
    u32 tag = (k << 16) | (mask << 8) | (rk << 4) | (seed & 15u);
    afs_pattern(nd, len, seed);
    afs_pattern(od, len, old_seed);
    g_test_files_cut_mask = 0x100u | mask;
    g_test_files_cut_flush = k;
    u32 e = afs_write(init_s, oid, nd, (u16)len, 9800 + (seed & 0x3ffu), 0);
    g_test_files_cut_flush = 0;
    g_test_files_cut_mask = 0;
    if (e == 0) test_fail("afs_sec_acked", tag);
    afs_wait_files_dead();
    if (!g_afs_fence) test_fail("afs_sec_fence", tag);
    afs_recover_after_cut(init_s, rk, rmask, rcuts, tag);
    u32 dl = 0;
    if (afs_read(init_s, path, 9790, &dl) != 0 || dl != len) test_fail("afs_sec_read", tag);
    if (mem_eq((const u8 *)(g_afs_rep + 76), nd, len)) return 1;
    if (mem_eq((const u8 *)(g_afs_rep + 76), od, len)) return 0;
    test_fail("afs_sec_torn", tag);
}

static int afs_sector_cycle(unsigned init_s, u64 oid, u32 k, u32 mask, u32 rk, u32 rmask, u32 seed, u32 old_seed,
                            u32 *rcuts) {
    return afs_cut_cycle(init_s, oid, "sec.log", 64, k, mask, rk, rmask, seed, old_seed, rcuts);
}

/* Boots the core services, checks the VMM sector model is active and creates the 64 B cut target. */
static u64 afs_sector_setup(unsigned *init_s) {
    unsigned disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(init_s, &blk_s, 0, &files_s, &disp_s);
    if (afs_cut_port_stat() == 0xffffffffu) test_fail("afs_sec_no_model", 0);
    static u8 d0[64];
    afs_pattern(d0, 64, 0);
    u64 oid = 0;
    if (afs_create(*init_s, "sec.log", d0, 64, 9780, &oid) != 0) test_fail("afs_sec_create", 0);
    return oid;
}

/* Mode 197: every one of the 256 durable 512 B sector subsets of the unflushed mirror-0 AOSB target block. */
static _Noreturn void afs_test_sector(void) {
    unsigned init_s = 0;
    u64 oid = afs_sector_setup(&init_s);
    u32 cur = 0, newer = 0, older = 0, rcuts = 0;
    u32 st0 = afs_cut_port_stat();
    for (u32 mask = 0; mask < 256u; ++mask) {
        u32 seed = mask + 1u;
        if (afs_sector_cycle(init_s, oid, 9, mask, 0, 0, seed, cur, &rcuts)) {
            cur = seed;
            newer++;
        } else {
            older++;
        }
    }
    u32 st1 = afs_cut_port_stat();
    if ((st1 & 0xffffu) != 0) test_fail("afs_sec_frontier", st1 & 0xffffu);
    if ((st1 >> 16) - (st0 >> 16) != 256u + rcuts) test_fail("afs_sec_applied", (i64)(st1 >> 16));
    test_stop_smp_timer();
    print("CAPSTONE_AFS_SECTOR_OK");
    kv("subsets", 256);
    kv("new", newer);
    kv("old", older);
    print(" frontier=1\n");
    poweroff(0);
}

/* Mode 198: five representative masks at each of the other 11 D1 frontiers of a rewrite, then cuts of the recovering
 * generation during its Row-2 / Row-3 mirror repair. */
static _Noreturn void afs_test_sector2(void) {
    unsigned init_s = 0;
    u64 oid = afs_sector_setup(&init_s);
    static const u32 masks[5] = {0x00, 0x0f, 0xf0, 0xff, 0x3c};
    u32 cur = 0, seed = 1000, cycles = 0, rcuts = 0;
    for (u32 k = 1; k <= 12; ++k) {
        if (k == 9) continue;
        for (u32 m = 0; m < 5u; ++m, ++seed, ++cycles)
            if (afs_sector_cycle(init_s, oid, k, masks[m], 0, 0, seed, cur, &rcuts)) cur = seed;
    }
    static const u32 tear[2] = {0x01, 0x80};
    for (u32 k = 9; k <= 12; k += 3)
        for (u32 t = 0; t < 2u; ++t)
            for (u32 rk = 2; rk <= 4; ++rk, ++seed, ++cycles)
                if (afs_sector_cycle(init_s, oid, k, tear[t], rk, rk == 3 ? 0xffu : 0x0fu, seed, cur, &rcuts))
                    cur = seed;
    u32 st = afs_cut_port_stat();
    if ((st & 0xffffu) != 0) test_fail("afs_sec2_frontier", st & 0xffffu);
    if (rcuts == 0) test_fail("afs_sec2_no_recovery_cut", 0);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_SECTOR2_OK");
    kv("cycles", cycles);
    kv("recovery_cuts", rcuts);
    print(" frontier=1\n");
    poweroff(0);
}

/* ---- Kernel authority negatives (Section 2.2) ---- */

static u8 g_afs_tpage[4096] __attribute__((aligned(4096))); /* kernel-identity page standing in for a moved reply */

/* Fills g_afs_tpage as a Files reply envelope (opcode, error, outcome, payload) and returns its "physical" address. */
static u64 afs_tpage(u16 op, u16 err, u64 outcome, const u8 *pl, u16 plen) {
    memset(g_afs_tpage, 0, sizeof g_afs_tpage);
    struct cap_ipc_env *env = (struct cap_ipc_env *)g_afs_tpage;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->err_code = err;
    env->arg0 = outcome;
    if (plen) memcpy(g_afs_tpage + 72, pl, plen);
    return (u64)(uintptr_t)g_afs_tpage;
}

/* A synthetic live ticket from requester slot `rs` to the live Files generation. */
static void afs_tticket(struct reply_ticket *t, unsigned rs, int files_s, u16 op, u8 sid) {
    memset(t, 0, sizeof *t);
    t->state = TICKET_LIVE;
    t->opcode = op;
    t->req_dom_id = doms[rs].dom_id;
    t->req_dom_gen = doms[rs].dom_gen;
    t->dst_dom_id = DOM_FILES;
    t->dst_dom_gen = doms[files_s].dom_gen;
    t->afs_sid = sid;
    t->afs_req_digest_ok = 1;
    t->afs_sep = g_space_epoch[sid <= 3 ? sid : 0];
    t->afs_sgen = g_afs_store_gen;
    t->expires_ns = clock_ns() + 5000000000ull;
}

/* Policy-descriptor and success-delivery gate on synthetic Files tickets: class / sink / opcode bounds, the grant's
 * operation and SINK-LOCAL bits (alien-pic holds only CREATE on Space 2), Display-only Space-2 picker, admission-view
 * freshness, the END-bound immutable mutation reply (payload, outcome), the committed-ticket clean-error refusal,
 * the fenced broker-fetch success and the unreserved device write. */
static void afs_check_descriptor_gate(unsigned init_s, unsigned ap_s, unsigned disp_s, int files_s) {
    struct reply_ticket t;
    struct afs_fold fo;
    u64 ok = cap_msg_rep_env(OP_FS_READ, 0, 8, 0), bad_err = cap_msg_rep_env(OP_FS_READ, CAP_ERR_ENOENT, 0, 0);
    static const u8 rep48[48] = {7, 0, 0, 0, 0, 0, 0, 0, 1};
    unsigned fsl = (unsigned)files_s;
    i64 r[20];
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    afs_tticket(&t, init_s, files_s, OP_FS_READ, 3);
    const struct dom *dst = &doms[init_s];
    r[0] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, ok, afs_desc(OP_FS_READ, 1, 0, 31), 0, &fo);
    r[1] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, ok, afs_desc(OP_FS_READ, 2, 0, 31), 0, &fo);
    r[2] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, ok, afs_desc(OP_FS_READ, 1, 0, 63), 0, &fo);
    r[3] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, ok, afs_desc(OP_FS_STAT, 1, 0, 31), 0, &fo);
    r[4] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, ok, 0, 0, &fo);
    r[5] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, bad_err, afs_desc(OP_FS_READ, 1, 0, 31), 0, &fo);
    t.afs_sgen = g_afs_store_gen - 1; /* a commit advanced the store after admission */
    r[6] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, ok, afs_desc(OP_FS_READ, 1, 0, 31), 0, &fo);
    afs_tticket(&t, init_s, files_s, OP_FS_CREATE, 3); /* mutation success without a binding kernel END */
    u64 mok = cap_msg_rep_env(OP_FS_CREATE, 0, 48, 0);
    r[7] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, mok, 0,
                                 afs_tpage(OP_FS_CREATE, 0, OUTCOME_COMMITTED, rep48, 48), &fo);
    t.afs_committed = 1; /* END bound rep48 */
    t.afs_rep_len = 48;
    memcpy(t.afs_rep, rep48, 48);
    r[8] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, mok, 0,
                                 afs_tpage(OP_FS_CREATE, 0, OUTCOME_COMMITTED, rep48, 48), &fo);
    static const u8 forged48[48] = {8, 0, 0, 0, 0, 0, 0, 0, 1};
    r[9] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, mok, 0,
                                 afs_tpage(OP_FS_CREATE, 0, OUTCOME_COMMITTED, forged48, 48), &fo);
    u64 merr = cap_msg_rep_env(OP_FS_CREATE, CAP_ERR_STALE, 0, 0); /* false clean refusal after END */
    r[10] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, merr, 0, afs_tpage(OP_FS_CREATE, CAP_ERR_STALE, 0, 0, 0), &fo);
    r[11] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, cap_msg_rep_env(OP_FS_CREATE, CAP_ERR_DEV_FAULT, 0, 0), 0,
                                  afs_tpage(OP_FS_CREATE, CAP_ERR_DEV_FAULT, OUTCOME_ISSUED_INDETERMINATE, 0, 0), &fo);
    afs_tticket(&t, ap_s, files_s, OP_FS_READ, 2); /* CREATE-only Space-2 grant: no READ reply may be delivered */
    r[12] = afs_reply_gate_locked(fsl, (int)ap_s, &doms[ap_s], &t, ok, afs_desc(OP_FS_READ, 1, 0, 31), 0, &fo);
    afs_tticket(&t, ap_s, files_s, OP_FS_SNAP_READ, 2);
    r[13] = afs_reply_gate_locked(fsl, (int)ap_s, &doms[ap_s], &t, cap_msg_rep_env(OP_FS_SNAP_READ, 0, 8, 0),
                                  afs_desc(OP_FS_SNAP_READ, 1, 0, 31), 0, &fo);
    u64 pk = cap_msg_rep_env(OP_FS_PICKER_LIST, 0, 24, 0);
    afs_tticket(&t, init_s, files_s, OP_FS_PICKER_LIST, 2); /* picker for a non-Display caller */
    r[14] = afs_reply_gate_locked(fsl, (int)init_s, dst, &t, pk, 0, 0, &fo);
    afs_tticket(&t, disp_s, files_s, OP_FS_PICKER_LIST, 3); /* Display picker outside Space 2 */
    r[15] = afs_reply_gate_locked(fsl, (int)disp_s, &doms[disp_s], &t, pk, 0, 0, &fo);
    afs_tticket(&t, disp_s, files_s, OP_FS_PICKER_LIST, 2);
    r[16] = afs_reply_gate_locked(fsl, (int)disp_s, &doms[disp_s], &t, pk, 0, 0, &fo);
    __atomic_store_n(&g_afs_fence, 1, __ATOMIC_RELEASE); /* fenced Files: no broker-fetch success to the kernel */
    r[17] = afs_kernel_reply_gate_locked(fsl, cap_msg_rep_env(OP_FS_BROKER_FETCH, 0, 28, 0));
    r[18] = afs_kernel_reply_gate_locked(fsl, cap_msg_rep_env(OP_FS_BROKER_FETCH, CAP_ERR_STALE, 0, 0));
    __atomic_store_n(&g_afs_fence, 0, __ATOMIC_RELEASE);
    r[19] = afs_request_gate_locked(fsl, &doms[find_live_slot_by_dom_id(DOM_BLK_DRV)], OP_BLK_WRITE_4K, 0, 0, 0, 0);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    static const i64 want[20] = {0,         AOS_EINVAL, AOS_EINVAL, AOS_EINVAL, AOS_EINVAL, AOS_EINVAL, AOS_ESTALE,
                                 AOS_EPERM, 0,          AOS_EPERM,  AOS_EPERM,  0,          AOS_EINVAL, AOS_EINVAL,
                                 AOS_EINVAL, AOS_EINVAL, 0,         AOS_ESTALE, 0,          AOS_EPERM};
    for (u32 i = 0; i < 20; ++i)
        if (r[i] != want[i]) test_fail("afs_auth_gate", (i64)((i << 8) | (u32)(-r[i])));
}

/* Saved AlienFS kernel state, so the reservation matrix can exercise latching transitions on the live kernel. */
struct afs_kstate {
    struct afs_resv resv;
    u8 fence, fclean, poison, rec_unflushed, rec_failed, rec[4];
    u32 cut1, rec_inflight;
    u64 fgen, sgen, rgen, rid, frgen, ep[4], own[4];
    u8 root3[32];
};

static void afs_kstate_save(struct afs_kstate *s) {
    s->resv = g_afs_resv;
    s->fence = g_afs_fence;
    s->fclean = g_afs_frontier_clean;
    s->poison = g_afs_frontier_poison;
    s->fgen = g_afs_fence_gen;
    s->sgen = g_afs_store_gen;
    s->rgen = g_afs_recover_gen;
    s->rid = g_afs_recover_id;
    s->rec_inflight = g_afs_rec_dev_inflight;
    s->rec_unflushed = g_afs_rec_dev_unflushed;
    s->rec_failed = g_afs_rec_dev_failed;
    s->cut1 = g_afs_cut1_mask;
    memcpy(s->root3, g_afs_root3, 32);
    s->frgen = g_afs_frontier_gen;
    for (unsigned i = 0; i < 4; ++i) {
        s->ep[i] = g_space_epoch[i];
        s->own[i] = g_space_mut_owner_gen[i];
        s->rec[i] = g_space_needs_reconcile[i];
    }
}

static void afs_kstate_restore(const struct afs_kstate *s, int files_s) {
    g_afs_resv = s->resv;
    __atomic_store_n(&g_afs_fence, s->fence, __ATOMIC_RELEASE);
    g_afs_frontier_clean = s->fclean;
    g_afs_frontier_poison = s->poison;
    g_afs_fence_gen = s->fgen;
    g_afs_store_gen = s->sgen;
    g_afs_recover_gen = s->rgen;
    g_afs_recover_id = s->rid;
    g_afs_rec_dev_inflight = s->rec_inflight;
    g_afs_rec_dev_unflushed = s->rec_unflushed;
    g_afs_rec_dev_failed = s->rec_failed;
    __atomic_store_n(&g_afs_cut1_mask, s->cut1, __ATOMIC_SEQ_CST);
    memcpy(g_afs_root3, s->root3, 32);
    g_afs_frontier_gen = s->frgen;
    for (unsigned i = 0; i < 4; ++i) {
        g_space_epoch[i] = s->ep[i];
        g_space_mut_owner_gen[i] = s->own[i];
        g_space_needs_reconcile[i] = s->rec[i];
    }
    __atomic_store_n(&doms[files_s].svc_ready, 1, __ATOMIC_SEQ_CST); /* a latch in the matrix revoked readiness */
}

/* A valid SPACE_MUT_PLAN for synthetic ticket slot ti (init create of class 1, sinks 31). */
static void afs_tplan(struct afs_mut_plan *p, const struct reply_ticket *t) {
    memset(p, 0, sizeof *p);
    p->rtok = t->reply_tok;
    p->base_store_gen = g_afs_store_gen;
    p->grant_ver = AFS_POLICY_VERSION;
    p->opcode = t->opcode;
    p->new_cls = 1;
    p->new_sinks = 31;
    p->rep_len = 48;
    p->rep[0] = 9;
    memcpy(p->req_digest, t->afs_req_digest, 32);
    memcpy(p->base_root, g_afs_root3, 32);
    memcpy(p->new_root, g_afs_root3, 32);
    p->new_root[0] ^= 0x5au; /* a create publishes a new Space-3 root */
}

/* A synthetic Files block request (write / flush) to the live driver, admitted through the kernel's own request path:
 * afs_ticket_admit_locked binds the active reservation (or staged recovery) ID, and for a write inside a reservation
 * the commit-time request gate records the issue exactly as SYS_IPC_SEND_MOVE does (frame_lock + permit_lock held).
 * Returns the ticket index. */
static int afs_tdev(int files_s, u16 op, u32 lba) {
    int bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_FREE) {
            struct reply_ticket *t = &g_tickets[i];
            memset(t, 0, sizeof *t);
            t->state = TICKET_LIVE;
            t->opcode = op;
            t->req_dom_id = DOM_FILES;
            t->req_dom_gen = doms[files_s].dom_gen;
            t->dst_dom_id = DOM_BLK_DRV;
            t->dst_dom_gen = doms[bs].dom_gen;
            t->reply_tok = ++g_next_reply_tok;
            t->slot_ep = ++g_ticket_slot_ep[i];
            t->expires_ns = clock_ns() + 5000000000ull;
            u64 msg = op == OP_BLK_FLUSH ? (u64)OP_BLK_FLUSH : cap_msg_blk_raw_req(op, lba);
            if (op == OP_BLK_WRITE_4K && g_afs_resv.active &&
                afs_request_gate_locked((unsigned)files_s, &doms[bs], op, msg, 1, 1, 1) != 0)
                test_fail("afs_tdev_gate", lba);
            afs_ticket_admit_locked(t, (unsigned)files_s, &doms[bs], 0, msg, op);
            return (int)i;
        }
    test_fail("afs_tdev", 0);
}

/* The kernel device hooks kdev runs for ticket ti: the SYS_BLK_IO submission bound to its token (under sched_lock,
 * as kdev holds it) and, when `done` >= 0, the used-ring completion (`done` 1 success, 0 failure). Returns the
 * submission result. */
static i64 afs_tdev_io(int ti, int done) {
    struct reply_ticket *t = &g_tickets[ti];
    u64 bop = t->opcode == OP_BLK_WRITE_4K ? BLK_OP_WRITE : t->opcode == OP_BLK_READ_4K ? BLK_OP_READ : BLK_OP_FLUSH;
    u64 tok = 0, resv = 0;
    int resv_lost = 0;
    u64 srf = spin_lock_irqsave(&sched_lock);
    i64 r = capstone_afs_dev_submit_locked(t->dst_dom_gen, bop, (u64)t->afs_lba * 8ull, t->reply_tok, &tok, &resv,
                                           &resv_lost);
    spin_unlock_irqrestore(&sched_lock, srf);
    if (resv_lost) afs_resv_lost_locked(1);
    if (r == 0 && done >= 0) capstone_afs_dev_complete_locked(tok, resv, bop, t->dst_dom_gen, done, 1);
    return r;
}

/* One durable device write of the active reservation: write completed by the device, then a completed flush. */
static void afs_tdev_durable(int files_s, int *w, int *fl) {
    *w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    *fl = afs_tdev(files_s, OP_BLK_FLUSH, 0);
    if (afs_tdev_io(*w, 1) != 0 || afs_tdev_io(*fl, 1) != 0) test_fail("afs_tdev_durable", 0);
}

/* Installs a synthetic live mutation ticket in a free shared slot and returns its index. */
static int afs_tslot(unsigned rs, int files_s, u16 op, u8 sid) {
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_FREE) {
            afs_tticket(&g_tickets[i], rs, files_s, op, sid);
            g_tickets[i].reply_tok = ++g_next_reply_tok;
            g_tickets[i].slot_ep = ++g_ticket_slot_ep[i];
            g_tickets[i].afs_hwm = (u8)doms[rs].dom_hwm;
            g_tickets[i].afs_fhwm = (u8)doms[rs].dom_fhwm;
            g_tickets[i].afs_sinks = (u8)doms[rs].dom_sinks_ceil;
            static const u8 body[4] = {'r', 'e', 'q', '1'};
            (void)cap_sha256(body, 4, g_tickets[i].afs_req_digest, 32, g_afs_sha_scratch, sizeof g_afs_sha_scratch);
            return (int)i;
        }
    test_fail("afs_tslot", 0);
}

static void afs_tslot_free(int i) {
    g_tickets[i].state = TICKET_FREE;
    g_ticket_slot_ep[i]++;
}

/* SPACE_MUT_PLAN / BEGIN / END / RECOVER refusal matrix on the live kernel (all three locks held, state saved and
 * restored around every latching case): wrong Space or mask, missing grant bit, digest / base generation / base root /
 * successor root / version mismatch, write-down and over-ceiling transitions, short deadline, fence, a pending Cut-1
 * halt, writer NetBroker work, ticketed maintenance BEGIN; END with a wrong mask, no reservation, an issued clean
 * abort, no device submission, a submission still in flight, a completed write never flushed, a failed device write, a
 * wrong successor generation, an expired ticket and the valid bound commit (device evidence only through the kernel's
 * request gate and SYS_BLK_IO hooks); RECOVER without a fence, by the fenced generation, with a missing Space and with
 * an unsettled frontier. Returns the number of checked cases. */
static u32 afs_check_resv_matrix(unsigned init_s, unsigned disp_s, int files_s) {
    struct afs_kstate ks;
    struct afs_mut_plan p;
    unsigned fsl = (unsigned)files_s;
    u32 n = 0;
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    afs_kstate_save(&ks);
    int ti = afs_tslot(init_s, files_s, OP_FS_CREATE, 3);
    struct reply_ticket *t = &g_tickets[ti];
#define AFS_M(cond, tag)                                                                                               \
    do {                                                                                                               \
        if (!(cond)) test_fail("afs_resv_" tag, (i64)n);                                                               \
        ++n;                                                                                                           \
        afs_kstate_restore(&ks, files_s);                                                                              \
        t->afs_resv = 0;                                                                                               \
        t->afs_committed = 0;                                                                                          \
    } while (0)
    afs_tplan(&p, t);
    p.rtok = 0x7fffffffull;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EREVOKED, "rtok");
    afs_tplan(&p, t);
    AFS_M(afs_plan_locked(fsl, 1u << 1, &p) == AOS_EINVAL, "mask");
    t->afs_sid = 1;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EINVAL, "sid");
    t->afs_sid = 3;
    p.opcode = OP_FS_WRITE;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_ESTALE, "opcode");
    afs_tplan(&p, t);
    p.req_digest[0] ^= 1u;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EINVAL, "digest");
    afs_tplan(&p, t);
    p.base_store_gen = g_afs_store_gen + 1;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_ESTALE, "base");
    afs_tplan(&p, t);
    p.grant_ver = AFS_POLICY_VERSION + 1;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_ESTALE, "grant_ver");
    afs_tplan(&p, t);
    p.base_root[0] ^= 1u; /* built on a Space-3 root other than the kernel's committed one */
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_ESTALE, "base_root");
    afs_tplan(&p, t);
    memcpy(p.new_root, p.base_root, 32); /* a create that claims to keep the root */
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EINVAL, "new_root");
    afs_tplan(&p, t);
    p.new_cls = 2; /* above the signed max class 1 */
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EPERM, "over_class");
    afs_tplan(&p, t);
    p.new_cls = (u8)(doms[init_s].dom_hwm ? doms[init_s].dom_hwm - 1 : 0);
    AFS_M(doms[init_s].dom_hwm == 0 || afs_plan_locked(fsl, 1u << 3, &p) == AOS_EPERM, "write_down");
    afs_tplan(&p, t);
    p.new_sinks = 63;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EPERM, "sinks");
    afs_tplan(&p, t);
    u64 exp0 = t->expires_ns;
    t->expires_ns = clock_ns() + 100000000ull;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_ESTALE, "deadline");
    t->expires_ns = exp0;
    __atomic_store_n(&g_afs_fence, 1, __ATOMIC_RELEASE);
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EBUSY, "fence");
    __atomic_or_fetch(&g_afs_cut1_mask, 1u << fsl, __ATOMIC_SEQ_CST); /* Cut 1 raised, Cut 2 not yet run */
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EBUSY, "cut1_halt");
    nb_test_set_tx_owner_locked(0u, DOM_INIT, doms[init_s].dom_gen, 1);
    i64 nb = afs_plan_locked(fsl, 1u << 3, &p);
    nb_test_set_tx_owner_locked(0u, 0, 0, 0);
    AFS_M(nb == AOS_EBUSY, "netbroker");
    AFS_M(afs_begin_locked(fsl, 1u << 3, t->reply_tok) == AOS_EINVAL, "ticketed_begin");
    t->req_dom_id = DOM_DISPLAY; /* no Space-3 grant row */
    t->req_dom_gen = doms[disp_s].dom_gen;
    AFS_M(afs_plan_locked(fsl, 1u << 3, &p) == AOS_EPERM, "grant");
    t->req_dom_id = DOM_INIT;
    t->req_dom_gen = doms[init_s].dom_gen;
    AFS_M(afs_end_locked(fsl, 1u << 3, 0) == AOS_EINVAL, "end_nores"); /* no reservation: Space 3 still even */
    i64 ok = afs_plan_locked(fsl, 1u << 3, &p);
    i64 e1 = afs_end_locked(fsl, CAP32_SPACES_ALL & 14u, 0);
    AFS_M(ok == 0 && e1 == AOS_EINVAL && !g_afs_fence, "end_mask"); /* unreserved Spaces 1-2 are even */
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    AFS_M(ok == 0 && afs_end_locked(fsl, 1u << 3, 0) == 0 && !t->afs_committed && !g_afs_fence, "end_abort");
    int w = -1, fl = -1;
#define AFS_TFREE()                                                                                                    \
    do {                                                                                                               \
        if (w >= 0) afs_tslot_free(w);                                                                                 \
        if (fl >= 0) afs_tslot_free(fl);                                                                               \
        w = fl = -1;                                                                                                   \
    } while (0)
    /* Issue is recorded by the IPC request gate itself; END success needs the kernel's own device evidence. */
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    AFS_M(ok == 0 && g_afs_resv.issued && afs_end_locked(fsl, 1u << 3, 0) == AOS_EPERM && g_afs_fence,
          "end_issued_abort");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100); /* sent to the driver, never submitted to the device */
    AFS_M(ok == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1) == AOS_EPERM && g_afs_fence &&
              !t->afs_committed,
          "end_no_device");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    i64 sub = afs_tdev_io(w, -1); /* submitted, used-ring completion not yet observed */
    AFS_M(ok == 0 && sub == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1) == AOS_EPERM && g_afs_fence,
          "end_inflight");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    sub = afs_tdev_io(w, 1); /* completed write, no completed flush after it */
    AFS_M(ok == 0 && sub == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1) == AOS_EPERM && g_afs_fence,
          "end_unflushed");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    sub = afs_tdev_io(w, 0); /* the device failed the write */
    fl = afs_tdev(files_s, OP_BLK_FLUSH, 0);
    i64 sf = afs_tdev_io(fl, 1);
    AFS_M(ok == 0 && sub == 0 && sf == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1) == AOS_EPERM &&
              g_afs_fence,
          "end_dev_failed");
    AFS_TFREE();
    /* Per-ticket completion accounting: an omitted write or omitted flush alongside a valid write/flush pair fails
     * END closed; a second write while dev_unflushed is set is rejected (single-block cut model); an ordinary driver
     * CAP_ERR_OK reply without verified hardware completion evidence for that exact ticket is rejected. */
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    int w2 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1101); /* admitted, never submitted to the device */
    afs_tdev_durable(files_s, &w, &fl);                /* another write + flush completes */
    AFS_M(ok == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1) == AOS_EPERM && g_afs_fence &&
              !t->afs_committed,
          "end_omitted_write");
    afs_tslot_free(w2);
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    int fl2 = afs_tdev(files_s, OP_BLK_FLUSH, 0); /* admitted flush, never submitted */
    afs_tdev_durable(files_s, &w, &fl);
    AFS_M(ok == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1) == AOS_EPERM && g_afs_fence &&
              !t->afs_committed,
          "end_omitted_flush");
    afs_tslot_free(fl2);
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    w2 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1101);
    i64 s1 = afs_tdev_io(w, 1);   /* first write completes, dev_unflushed = 1 */
    i64 s2 = afs_tdev_io(w2, -1); /* second write before flush -> rejected by single-block cut model */
    AFS_M(ok == 0 && s1 == 0 && s2 == AOS_EPERM, "single_block_cut");
    afs_tslot_free(w2);
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    struct afs_fold df;
    int bs_i = find_live_slot_by_dom_id(DOM_BLK_DRV);
    i64 drv_fake = afs_reply_gate_locked((unsigned)bs_i, files_s, &doms[files_s], &g_tickets[w],
                                         cap_msg_blk_rep(OP_BLK_WRITE_4K, CAP_ERR_OK, 0, OUTCOME_COMMITTED), 0, 0, &df);
    AFS_M(ok == 0 && drv_fake == AOS_EPERM, "drv_fake_ok");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    afs_tdev_durable(files_s, &w, &fl);
    AFS_M(ok == 0 && afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 2) == AOS_EPERM && g_afs_fence, "end_gen");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    afs_tdev_durable(files_s, &w, &fl);
    t->expires_ns = 1;
    i64 ee = afs_end_locked(fsl, 1u << 3, g_afs_store_gen + 1);
    t->expires_ns = exp0;
    AFS_M(ok == 0 && ee == AOS_EPERM && g_afs_fence && !t->afs_committed, "end_expired");
    AFS_TFREE();
    ok = afs_plan_locked(fsl, 1u << 3, &p);
    afs_tdev_durable(files_s, &w, &fl);
    u64 sg = g_afs_store_gen;
    i64 ec = afs_end_locked(fsl, 1u << 3, sg + 1);
    int bound = t->afs_committed && t->afs_rep_len == 48 && t->afs_rep[0] == 9 && g_afs_store_gen == sg + 1 &&
                mem_eq(g_afs_root3, p.new_root, 32);
    t->afs_committed = 0;
    AFS_M(ok == 0 && ec == 0 && bound && !g_afs_fence, "end_commit");
    AFS_TFREE();
#undef AFS_TFREE
    AFS_M(afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u) == AOS_EINVAL, "recover_open");
    afs_fence_latch_locked(doms[files_s].dom_gen);
    AFS_M(afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u) == AOS_EPERM, "recover_fenced_gen");
    afs_fence_latch_locked(0);
    g_afs_fence_gen = 0;
    g_afs_frontier_gen = doms[files_s].dom_gen;
    AFS_M(afs_recover_locked(fsl, 1u << 3) == AOS_EINVAL, "recover_partial");
    afs_fence_latch_locked(0);
    g_afs_fence_gen = 0;
    AFS_M(afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u) == AOS_EAGAIN, "recover_frontier");
    afs_fence_latch_locked(0);
    g_afs_fence_gen = 0;
    g_afs_frontier_gen = doms[files_s].dom_gen;
    AFS_M(afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u) == 0 && g_afs_recover_gen == doms[files_s].dom_gen,
          "recover_ok");
    /* Single-block cut model on staged recovery writes: a second write before a completed flush is rejected,
     * SYS_SVC_READY refuses while a recovery write is unflushed, and once a flush completes the next write succeeds. */
    {
        afs_fence_latch_locked(0);
        g_afs_fence_gen = 0;
        g_afs_frontier_gen = doms[files_s].dom_gen;
        i64 rec_ok = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        int rw1 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
        int rw2 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1101);
        int rfl = afs_tdev(files_s, OP_BLK_FLUSH, 0);
        i64 rs1 = afs_tdev_io(rw1, 1); /* completes -> g_afs_rec_dev_unflushed = 1 */
        i64 rs2 = afs_tdev_io(rw2, -1); /* second write before flush -> AOS_EPERM */
        int rdy_unfl = afs_ready_commit_locked(fsl, g_afs_store_gen, g_afs_root3); /* refused while unflushed */
        i64 rsf = afs_tdev_io(rfl, 1); /* flush completes -> clears g_afs_rec_dev_unflushed */
        i64 rs3 = afs_tdev_io(rw2, 1); /* now admitted */
        AFS_M(rec_ok == 0 && rs1 == 0 && rs2 == AOS_EPERM && rdy_unfl == 0 && rsf == 0 && rs3 == 0 &&
                  g_afs_rec_dev_unflushed == 1,
              "recover_single_block_cut");
        afs_tslot_free(rw1);
        afs_tslot_free(rw2);
        afs_tslot_free(rfl);
    }
    /* Repeat SPACE_MUT_RECOVER while a recovery write is in flight MUST fail (AOS_EBUSY) and preserve accounting. */
    {
        afs_fence_latch_locked(0);
        g_afs_fence_gen = 0;
        g_afs_frontier_gen = doms[files_s].dom_gen;
        i64 rec_ok = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        u64 rid0 = g_afs_recover_id;
        int rw1 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1102);
        i64 rs1 = afs_tdev_io(rw1, -1); /* submitted and still in flight */
        i64 rec_rep = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        int rdy_infl = afs_ready_commit_locked(fsl, g_afs_store_gen, g_afs_root3);
        AFS_M(rec_ok == 0 && rs1 == 0 && rec_rep == AOS_EBUSY && g_afs_recover_id == rid0 &&
                  g_afs_rec_dev_inflight == 1 && rdy_infl == 0,
              "recover_repeat_inflight");
        afs_tslot_free(rw1);
    }
    /* Repeat SPACE_MUT_RECOVER while a recovery write is completed-but-unflushed MUST fail (AOS_EBUSY). */
    {
        afs_fence_latch_locked(0);
        g_afs_fence_gen = 0;
        g_afs_frontier_gen = doms[files_s].dom_gen;
        i64 rec_ok = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        u64 rid0 = g_afs_recover_id;
        int rw1 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1103);
        i64 rs1 = afs_tdev_io(rw1, 1); /* completed, unflushed */
        i64 rec_rep = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        AFS_M(rec_ok == 0 && rs1 == 0 && rec_rep == AOS_EBUSY && g_afs_recover_id == rid0 &&
                  g_afs_rec_dev_inflight == 0 && g_afs_rec_dev_unflushed == 1,
              "recover_repeat_unflushed");
        afs_tslot_free(rw1);
    }
    /* Pre-submission abort (reached_dev=0) rolls back inflight cleanly, whereas a device-errored recovery write
     * (reached_dev=1, ok=0) keeps unflushed + failed latched and blocks a second write, repeat RECOVER and READY. */
    {
        afs_fence_latch_locked(0);
        g_afs_fence_gen = 0;
        g_afs_frontier_gen = doms[files_s].dom_gen;
        i64 rec_ok = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        int rw0 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1104);
        i64 rs0 = afs_tdev_io(rw0, -1);
        capstone_afs_dev_complete_locked(g_tickets[rw0].reply_tok, g_afs_recover_id, BLK_OP_WRITE,
                                         g_tickets[rw0].dst_dom_gen, 0, 0); /* never reached device */
        int abort_clean = (g_afs_rec_dev_inflight == 0 && g_afs_rec_dev_unflushed == 0 && g_afs_rec_dev_failed == 0);
        int rw1 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1105);
        int rw2 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1106);
        int rf0 = afs_tdev(files_s, OP_BLK_FLUSH, 0);
        int rw3 = afs_tdev(files_s, OP_BLK_WRITE_4K, 1107);
        i64 rs1 = afs_tdev_io(rw1, 0); /* reached_dev=1, ok=0 (device I/O error) */
        i64 rs2 = afs_tdev_io(rw2, -1); /* second write blocked */
        i64 rec_rep = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        int rdy_err = afs_ready_commit_locked(fsl, g_afs_store_gen, g_afs_root3);
        int err_latched = (g_afs_rec_dev_inflight == 0 && g_afs_rec_dev_unflushed == 1 && g_afs_rec_dev_failed == 1);
        /* Flush clears unflushed only; g_afs_rec_dev_failed alone must continue blocking write, READY, and a fresh-gen
         * RECOVER (cleared g_afs_recover_gen isolates g_afs_rec_dev_failed from the same-gen repeat check). */
        i64 rfs = afs_tdev_io(rf0, 1);
        int only_failed = (g_afs_rec_dev_inflight == 0 && g_afs_rec_dev_unflushed == 0 && g_afs_rec_dev_failed == 1);
        i64 rs3 = afs_tdev_io(rw3, -1);
        int rdy_err2 = afs_ready_commit_locked(fsl, g_afs_store_gen, g_afs_root3);
        g_afs_recover_gen = 0;
        i64 rec_rep2 = afs_recover_locked(fsl, CAP32_SPACES_ALL & 14u);
        AFS_M(rec_ok == 0 && rs0 == 0 && abort_clean && rs1 == 0 && err_latched && rs2 == AOS_EPERM &&
                  rec_rep == AOS_EBUSY && rdy_err == 0 && rfs == 0 && only_failed && rs3 == AOS_EPERM &&
                  rec_rep2 == AOS_EBUSY && rdy_err2 == 0,
              "recover_dev_err_fenced");
        afs_tslot_free(rw0);
        afs_tslot_free(rw1);
        afs_tslot_free(rw2);
        afs_tslot_free(rf0);
        afs_tslot_free(rw3);
    }
#undef AFS_M
    afs_tslot_free(ti);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    return n;
}

/* Device-submission gate of SYS_BLK_IO, bound to the exact Files request token the driver serves: a write without a
 * token or with an unknown one, an unreserved write, a write of another block, a write admitted in an earlier
 * reservation, a second submission of one ticket and an orphan of a dead generation never reach the device; a
 * reserved live write does, once; the driver's own token-less probe read does. An issued orphan whose completion the
 * kernel never observed is not drained by a driver reply (AOS_EAGAIN); once the completion is observed it retires. */
static void afs_check_dev_gate(int files_s) {
    u64 bg = afs_live_blk_gen();
    int bs = find_live_slot_by_dom_id(DOM_BLK_DRV);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    struct afs_kstate ks;
    afs_kstate_save(&ks);
    i64 r[12];
    u64 tk = 0, rv = 0;
    int rl = 0;
    u64 srf = spin_lock_irqsave(&sched_lock);
    r[0] = capstone_afs_dev_submit_locked(bg, BLK_OP_WRITE, 1100ull * 8ull, 0, &tk, &rv, &rl);       /* no token */
    r[1] = capstone_afs_dev_submit_locked(bg, BLK_OP_WRITE, 1100ull * 8ull, 0x7ffff, &tk, &rv, &rl); /* unknown token */
    r[2] = capstone_afs_dev_submit_locked(bg, BLK_OP_READ, 1026ull * 8ull, 0, &tk, &rv, &rl);        /* driver probe */
    spin_unlock_irqrestore(&sched_lock, srf);
    struct reply_ticket *t = 0;
    afs_resv_install_locked(doms[files_s].dom_gen, 14u, -1, 0, -1);
    int old = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100); /* admitted in this reservation ... */
    g_afs_resv.active = 0;
    afs_resv_install_locked(doms[files_s].dom_gen, 14u, -1, 0, -1); /* ... which ended; a new one is active */
    r[3] = afs_tdev_io(old, -1);
    afs_tslot_free(old);
    int tw = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    t = &g_tickets[tw];
    srf = spin_lock_irqsave(&sched_lock);
    r[4] = capstone_afs_dev_submit_locked(bg, BLK_OP_WRITE, 1101ull * 8ull, t->reply_tok, &tk, &rv, &rl); /* other block */
    spin_unlock_irqrestore(&sched_lock, srf);
    r[5] = afs_tdev_io(tw, -1);
    r[6] = afs_tdev_io(tw, -1); /* at most once */
    t->afs_dev_issued = 0;
    t->state = TICKET_ORPHAN;
    r[7] = afs_tdev_io(tw, -1); /* orphans never write */
    afs_tslot_free(tw);
    g_afs_resv.active = 0;
    r[8] = afs_tdev_io(tw = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100), -1); /* no reservation: refused */
    afs_tslot_free(tw);
    /* Expired client reservation at device submit: sets out_resv_lost without taking permit_lock under sched_lock. */
    int cti = afs_tslot(0, files_s, OP_FS_CREATE, 3);
    afs_resv_install_locked(doms[files_s].dom_gen, 1u << 3, cti, g_tickets[cti].reply_tok, 0);
    tw = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100);
    g_tickets[cti].expires_ns = 1;
    srf = spin_lock_irqsave(&sched_lock);
    r[11] = capstone_afs_dev_submit_locked(bg, BLK_OP_WRITE, 1100ull * 8ull, g_tickets[tw].reply_tok, &tk, &rv, &rl);
    spin_unlock_irqrestore(&sched_lock, srf);
    if (rl != 1) test_fail("afs_auth_resv_lost_flag", rl);
    afs_tslot_free(tw);
    afs_tslot_free(cti);
    /* An issued orphan read: the driver reply alone does not drain it; the observed completion does. */
    int rd = -1;
    for (unsigned i = 0; i < REPLY_TICKET_SHARED && rd < 0; ++i)
        if (g_tickets[i].state == TICKET_FREE) rd = (int)i;
    memset(&g_tickets[rd], 0, sizeof g_tickets[rd]);
    g_tickets[rd].state = TICKET_ORPHAN;
    g_tickets[rd].opcode = OP_BLK_READ_4K;
    g_tickets[rd].req_dom_id = DOM_FILES;
    g_tickets[rd].req_dom_gen = doms[files_s].dom_gen;
    g_tickets[rd].dst_dom_id = DOM_BLK_DRV;
    g_tickets[rd].dst_dom_gen = bg;
    g_tickets[rd].afs_lba = 1026;
    g_tickets[rd].reply_tok = ++g_next_reply_tok;
    g_tickets[rd].expires_ns = clock_ns() + 5000000000ull;
    u64 rtok = g_tickets[rd].reply_tok;
    r[9] = afs_tdev_io(rd, -1);
    afs_kstate_restore(&ks, files_s);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    i64 early = w1_call_send((unsigned)bs, 0, cap_msg_blk_rep(OP_BLK_READ_4K, CAP_ERR_OK, 0, OUTCOME_COMMITTED), 0,
                             rtok, 0);
    rf = spin_lock_irqsave(&frame_lock);
    int kept = g_tickets[rd].state == TICKET_ORPHAN;
    capstone_afs_dev_complete_locked(rtok, 0, BLK_OP_READ, bg, 1, 1);
    spin_unlock_irqrestore(&frame_lock, rf);
    r[10] = w1_call_send((unsigned)bs, 0, cap_msg_blk_rep(OP_BLK_READ_4K, CAP_ERR_OK, 0, OUTCOME_COMMITTED), 0, rtok, 0);
    if (early != AOS_EAGAIN || !kept || g_tickets[rd].state != TICKET_FREE) test_fail("afs_auth_orphan_drain", early);
    static const i64 want[12] = {AOS_EPERM, AOS_EPERM, 0,         AOS_EPERM, AOS_EPERM, 0,
                                 AOS_EPERM, AOS_EPERM, AOS_EPERM, 0,         AOS_EREVOKED, AOS_EPERM};
    for (u32 i = 0; i < 12; ++i)
        if (r[i] != want[i]) test_fail("afs_auth_devgate", (i64)((i << 8) | (u32)(-r[i])));
}

/* Receive-time dependency check of driver completions and page-pinned client backpressure: a completion stamped with
 * a driver generation that is no longer live becomes the kernel's page-less DEV_FAULT (a queued stamp alone is not
 * authority), the live generation's is delivered; eight pinned request pages refuse client admission even with no
 * live client ticket, while at the commit-time recheck the sender's own reserved move slot and ring slot are not
 * counted against it, so the eighth moved request still fits after its page was tombstoned. */
static void afs_check_recv_dep(int files_s) {
    u8 desc[32];
    int fti = -1;
    memset(desc, 0, sizeof desc);
    p64(desc, 0, cap_msg_blk_rep(OP_BLK_FLUSH, CAP_ERR_OK, 0, OUTCOME_COMMITTED));
    p32(desc, 8, DOM_BLK_DRV);
    p64(desc, 24, 0x7ffffffull);
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    p64(desc, 16, afs_live_blk_gen());
    u64 live = afs_recv_gate_prov_framelocked((unsigned)files_s, desc, &fti);
    p64(desc, 16, afs_live_blk_gen() + 1000ull);
    u64 stale = afs_recv_gate_prov_framelocked((unsigned)files_s, desc, &fti);
    spin_unlock_irqrestore(&sched_lock, srf);
    struct dom *fd = &doms[files_s];
    u8 saved[16];
    memcpy(saved, fd->move_slot_state, sizeof saved);
    u32 rr = fd->ring_reserved;
    for (unsigned k = 0, n = 0; k < 16 && n < AFS_CLIENT_QUEUE_MAX; ++k)
        if (fd->move_slot_state[k] == MOVE_SLOT_FREE) {
            fd->move_slot_state[k] = MOVE_SLOT_RESERVED;
            n++;
        }
    i64 pinned = afs_client_admit_locked(fd, 0, 0);
    fd->ring_reserved = rr + 1; /* the eighth slot and a ring slot are the sender's own Step-1 reservation */
    i64 eighth = afs_client_admit_locked(fd, 1, 1);
    i64 eighth_pre = afs_client_admit_locked(fd, 1, 0);
    fd->ring_reserved = rr;
    memcpy(fd->move_slot_state, saved, sizeof saved);
    i64 free_ok = afs_client_admit_locked(fd, 0, 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    if (live != 0 || ((stale >> 16) & 0xffffu) != CAP_ERR_DEV_FAULT || ((stale >> 33) & 0xfu) != OUTCOME_ISSUED_INDETERMINATE ||
        pinned != AOS_ENOMEM || eighth != 0 || eighth_pre != AOS_ENOMEM || free_ok != 0)
        test_fail("afs_auth_recv_dep", (i64)(((-pinned) << 16) | ((-eighth) << 8) | (u64)(-free_ok)));
}

/* Receive-time classification by the pinned ticket opcode, ticket deadline and live mutation provenance: a queued
 * read reply whose IPC word names a mutation opcode, or whose ticket deadline passed, is discarded with a clean
 * CAP_ERR_STALE; a committed mutation reply from a halted Files generation or whose caller's live provenance changed
 * after END becomes a non-clean lost acknowledgment. */
static void afs_check_recv_pinned(unsigned init_s, int files_s) {
    int ti = afs_tslot(init_s, files_s, OP_FS_READ, 3);
    u8 desc[32];
    int fti = -1;
    memset(desc, 0, sizeof desc);
    p32(desc, 8, DOM_FILES);
    p64(desc, 16, doms[files_s].dom_gen);
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    struct reply_ticket *t = &g_tickets[ti];
    t->state = TICKET_QUEUED;
    p64(desc, 24, t->reply_tok);
    p64(desc, 0, cap_msg_rep_env(OP_FS_CREATE, 0, 48, 0)); /* word claims a mutation */
    u64 r0 = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
    ti = afs_tslot(init_s, files_s, OP_FS_READ, 3);
    t = &g_tickets[ti];
    t->state = TICKET_QUEUED;
    t->expires_ns = 1; /* the read's deadline passed while queued */
    p64(desc, 24, t->reply_tok);
    p64(desc, 0, cap_msg_rep_env(OP_FS_READ, 0, 8, 0));
    u64 r1 = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
    ti = afs_tslot(init_s, files_s, OP_FS_CREATE, 3);
    t = &g_tickets[ti];
    t->state = TICKET_QUEUED;
    t->afs_committed = 1;
    p64(desc, 24, t->reply_tok);
    p64(desc, 0, cap_msg_rep_env(OP_FS_CREATE, 0, 48, 0));
    __atomic_or_fetch(&g_afs_cut1_mask, 1u << 31, __ATOMIC_SEQ_CST); /* a Cut-1 halt pending */
    u64 r2 = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
    __atomic_and_fetch(&g_afs_cut1_mask, ~(1u << 31), __ATOMIC_SEQ_CST);
    /* Committed mutation reply whose caller's live provenance changed after END -> lost ack, never mapped. */
    ti = afs_tslot(init_s, files_s, OP_FS_CREATE, 3);
    t = &g_tickets[ti];
    t->state = TICKET_QUEUED;
    t->afs_committed = 1;
    u32 saved_hwm = doms[init_s].dom_hwm;
    doms[init_s].dom_hwm = (u32)t->afs_hwm + 1u;
    p64(desc, 24, t->reply_tok);
    p64(desc, 0, cap_msg_rep_env(OP_FS_CREATE, 0, 48, 0));
    u64 r3 = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
    doms[init_s].dom_hwm = saved_hwm;
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    if (((r0 >> 16) & 0xffffu) != CAP_ERR_STALE || (r0 & 0xffffu) != OP_FS_READ || ((r0 >> 33) & 0xfu) != OUTCOME_CLEAN_NONE ||
        ((r1 >> 16) & 0xffffu) != CAP_ERR_STALE || ((r2 >> 16) & 0xffffu) != CAP_ERR_DEV_FAULT ||
        ((r2 >> 33) & 0xfu) != OUTCOME_ISSUED_INDETERMINATE || ((r3 >> 16) & 0xffffu) != CAP_ERR_DEV_FAULT ||
        ((r3 >> 33) & 0xfu) != OUTCOME_ISSUED_INDETERMINATE || fti != -1)
        test_fail("afs_auth_recv_pinned", (i64)(((r0 >> 16) & 0xff) << 16 | ((r1 >> 16) & 0xff) << 8 | ((r3 >> 16) & 0xff)));
}

/* Cut-1 serialization: with a Files Cut-1 halt pending (Cut 2 not yet run) the readiness commit refuses and never
 * clears the halt, the serialized final check used by consent create / mint and the NetBroker consent gate reports
 * the halt, and a store-wide halt refuses a device write even inside a reservation. */
static void afs_check_cut1_serial(int files_s) {
    u8 root[32];
    memset(root, 0, sizeof root);
    struct afs_kstate ks;
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    afs_kstate_save(&ks);
    u64 srf = spin_lock_irqsave(&sched_lock); /* Cut 1 raises its halt under sched_lock */
    afs_cut1_halt((unsigned)files_s, DOM_FILES);
    spin_unlock_irqrestore(&sched_lock, srf);
    g_afs_recover_gen = doms[files_s].dom_gen;
    int ready = afs_ready_commit_locked((unsigned)files_s, g_afs_store_gen, root);
    int still = !capstone_afs_store_open() && g_afs_fence;
    spin_unlock_irqrestore(&permit_lock, prf);
    int serial = capstone_afs_halt_serialized();
    prf = spin_lock_irqsave(&permit_lock);
    afs_kstate_restore(&ks, files_s);
    afs_resv_install_locked(doms[files_s].dom_gen, 14u, -1, 0, -1);
    int w = afs_tdev(files_s, OP_BLK_WRITE_4K, 1100); /* admitted and issued inside the reservation ... */
    int fl = afs_tdev(files_s, OP_BLK_FLUSH, 0);      /* normal flush admitted inside the reservation ... */
    srf = spin_lock_irqsave(&sched_lock);
    afs_cut1_halt((unsigned)files_s, DOM_FILES); /* ... then Files' Cut 1 precedes the device submission */
    spin_unlock_irqrestore(&sched_lock, srf);
    i64 dw = afs_tdev_io(w, -1);
    i64 dfl = afs_tdev_io(fl, -1); /* post-cut non-recovery flush also refused */
    afs_tslot_free(w);
    afs_tslot_free(fl);
    afs_kstate_restore(&ks, files_s);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (ready || !still || !serial || dw != AOS_EPERM || dfl != AOS_EPERM || capstone_afs_halt_serialized())
        test_fail("afs_auth_cut1_serial", (i64)((ready << 8) | (still << 4) | serial));
}

/* Writer freeze: while a ticketed reservation names alien-pic as its writer, its IPC egress to anything but Files is
 * deferred (AOS_EAGAIN) and the NetBroker admission gate reports it reserved; END releases it. */
static void afs_check_writer_freeze(unsigned ap_s, int files_s) {
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    int ti = afs_tslot(ap_s, files_s, OP_FS_CREATE, 3);
    struct afs_mut_plan p;
    afs_tplan(&p, &g_tickets[ti]);
    i64 pr = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
    int frozen = capstone_afs_writer_reserved_locked(ap_s);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    i64 eg = w1_call_send(ap_s, CAP_EP_FILES + 1u, (u64)OP_UI_POLL_GESTURE, 0, 0, 0);
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    i64 en = afs_end_locked((unsigned)files_s, 1u << 3, 0);
    int thawed = !capstone_afs_writer_reserved_locked(ap_s);
    afs_tslot_free(ti);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (pr != 0 || !frozen || eg != AOS_EAGAIN || en != 0 || !thawed)
        test_fail("afs_auth_freeze", (i64)(((-pr) << 24) | ((-eg) << 8) | (u64)frozen));
}

/* Request-digest binding bypass regression: a mutator admitted with plen > 4024 skips sha256 leaving
 * afs_req_digest all-zero; SPACE_MUT_PLAN with an all-zero req_digest MUST fail closed (AOS_EINVAL). */
static void afs_check_digest_plen_bypass(unsigned init_s, int files_s) {
    u64 pg_pa = frame_alloc(KERNEL_TRANSIT);
    if (!pg_pa) test_fail("afs_auth_plen_alloc", 0);
    p64(pa_ptr(pg_pa), 72, 3ull);
    spin_lock(&prov_lock);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    struct afs_kstate ks;
    afs_kstate_save(&ks);
    int ti = -1;
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_FREE) {
            ti = (int)i;
            break;
        }
    if (ti < 0) test_fail("afs_auth_plen_slot", 0);
    struct reply_ticket *t = &g_tickets[ti];
    memset(t, 0, sizeof *t);
    t->state = TICKET_LIVE;
    t->opcode = OP_FS_CREATE;
    t->req_dom_id = doms[init_s].dom_id;
    t->req_dom_gen = doms[init_s].dom_gen;
    t->dst_dom_id = DOM_FILES;
    t->dst_dom_gen = doms[files_s].dom_gen;
    t->reply_tok = ++g_next_reply_tok;
    t->slot_ep = ++g_ticket_slot_ep[ti];
    t->expires_ns = clock_ns() + 5000000000ull;
    u64 bad_msg = cap_msg_req_env(OP_FS_CREATE, 4025u, 1u);
    afs_ticket_admit_locked(t, init_s, &doms[files_s], pg_pa, bad_msg, OP_FS_CREATE);
    struct afs_mut_plan p;
    afs_tplan(&p, t);
    memset(p.req_digest, 0, 32);
    i64 rc = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
    int resv_on = g_afs_resv.active;
    afs_tslot_free(ti);
    afs_kstate_restore(&ks, files_s);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    spin_unlock(&prov_lock);
    rf = spin_lock_irqsave(&frame_lock);
    frame_free_locked(pg_pa);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc != AOS_EINVAL || resv_on) test_fail("afs_auth_plen_digest_bypass", (i64)(((-rc) << 4) | (u64)resv_on));
}

/* V2.1 sys_blk_io_cap concurrent flush/write guard: while a flush is in flight, a duplicate BLK_OP_FLUSH
 * MUST return AOS_EBUSY without clearing g_blk_inflight_r3_flush, and a concurrent BLK_OP_WRITE MUST
 * return AOS_EBUSY without touching g_blk_inflight_r3_write or invalidating an already-written LBA. */
static void afs_v21_check_blk_inflight_guard(unsigned blk_s) {
    u64 f_fl[22], f_wr[22];
    memset(f_fl, 0, sizeof f_fl);
    memset(f_wr, 0, sizeof f_wr);
    f_fl[F_RDI] = CAP_BLK;
    f_fl[F_RSI] = BLK_OP_FLUSH;
    f_wr[F_RDI] = CAP_BLK;
    f_wr[F_RSI] = BLK_OP_WRITE;
    f_wr[F_RDX] = 8208ull + 10ull * 8ull;
    f_wr[F_R10] = U_DMA;
    u64 rf = spin_lock_irqsave(&frame_lock);
    int saved_fl = g_blk_inflight_r3_flush;
    int saved_wr = g_blk_inflight_r3_write;
    g_blk_inflight_r3_flush = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    u32 inf_before = kkeystore_r3_inflight_count();
    i64 rc_fl = sys_blk_io_cap(blk_s, f_fl);
    int fl_after_dup = g_blk_inflight_r3_flush;
    i64 rc_wr = sys_blk_io_cap(blk_s, f_wr);
    int wr_after_dup = g_blk_inflight_r3_write;
    u32 inf_after = kkeystore_r3_inflight_count();
    rf = spin_lock_irqsave(&frame_lock);
    g_blk_inflight_r3_flush = saved_fl;
    g_blk_inflight_r3_write = saved_wr;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rc_fl != AOS_EBUSY || fl_after_dup != 1 || rc_wr != AOS_EBUSY || wr_after_dup != saved_wr ||
        inf_after != inf_before)
        test_fail("v21_blk_inflight_guard",
                  (i64)(((-rc_fl) << 16) | ((-rc_wr) << 8) | ((u64)(fl_after_dup & 1) << 1) | (u64)(wr_after_dup & 1)));
}

/* Sends one Files request envelope from parked slot s without waiting; returns the send result and the token. */
static i64 afs_send_req(unsigned s, u16 op, const u8 *pl, u16 plen, u64 op_id, u64 *tok) {
    static u8 pg[4096];
    u64 tx = U_HEAP + 104ull * PG;
    memset(pg, 0, sizeof pg);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->src_dom_id = doms[s].dom_id;
    env->src_dom_gen = doms[s].dom_gen;
    env->arg3 = op_id;
    memcpy(pg + 72, pl, plen);
    (void)sys_mem_cap(s, SYS_MEM_UNMAP, tx, 1);
    if (sys_mem_cap(s, SYS_MEM_ALLOC_PAGES, tx, 1) != 1 || !dom_copy_to_user(s, tx, pg, sizeof pg)) return -1;
    i64 r = w1_call_send(s, CAP_EP_FILES, cap_msg_req_env(op, plen, (u16)(op_id & 0x3fffu)), tx, 0, tok);
    (void)sys_mem_cap(s, SYS_MEM_UNMAP, tx, 1);
    return r;
}

/* Waits until Files' reply for `tok` is enqueued to its caller (ticket TICKET_QUEUED). */
static void afs_wait_queued(u64 tok, const char *tag) {
    u64 t0 = rdtsc(), lim = 15000ull * tsc_khz;
    while (rdtsc() - t0 < lim) {
        u64 rf = spin_lock_irqsave(&frame_lock);
        int q = 0;
        for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) q |= g_tickets[i].state == TICKET_QUEUED && g_tickets[i].reply_tok == tok;
        spin_unlock_irqrestore(&frame_lock, rf);
        if (q) return;
        while (capstone_reaper_step()) {
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    test_fail(tag, 0);
}

/* Receives the reply for `tok` on slot s (non-blocking poll); returns the reply word, sender and page. */
static i64 afs_recv_tok(unsigned s, u64 tok, u32 *src, u64 *pva) {
    u64 t0 = rdtsc(), lim = 15000ull * tsc_khz;
    while (rdtsc() - t0 < lim) {
        u64 rdx = 0, pv = 0, rt = 0;
        i64 rep = w1_call_recv(s, &rdx, &pv, &rt);
        if (rep == AOS_EAGAIN) {
            __asm__ volatile("sti; pause; cli" ::: "memory");
            continue;
        }
        if (rt != tok) {
            if (pv) (void)sys_mem_cap(s, SYS_MEM_UNMAP, pv, 1);
            continue;
        }
        *src = (u32)(rdx >> 32);
        *pva = pv;
        return rep;
    }
    test_fail("afs_recv_tok", 0);
}

/* Delivery is rechecked at receive: a read reply queued before an unrelated commit is discarded unmapped with a clean
 * CAP_ERR_STALE; a committed mutation reply whose ticket expires while queued becomes a non-clean lost acknowledgment
 * (no page, issued-indeterminate) while the commit stands. */
static void afs_check_queued_delivery(unsigned init_s, unsigned ap_s) {
    u8 b[64];
    u64 tok = 0, pva = 0;
    u32 src = 0;
    if (afs_send_req(ap_s, OP_FS_READ, b, afs_path_req(b, 3, "boot.log"), 9930, &tok) != 0) test_fail("afs_qd_send", 0);
    afs_wait_queued(tok, "afs_qd_queued");
    if (afs_create(init_s, "qd.log", (const u8 *)"qd", 2, 9931, 0) != 0) test_fail("afs_qd_commit", 0);
    i64 rep = afs_recv_tok(ap_s, tok, &src, &pva);
    if (pva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, pva, 1);
    if (src != DOM_KERNEL || pva || ((rep >> 16) & 0xffff) != CAP_ERR_STALE || ((rep >> 33) & 0xf) != OUTCOME_CLEAN_NONE)
        test_fail("afs_qd_stale", (rep >> 16) & 0xffff);
    u64 g0 = g_afs_store_gen;
    static u8 cb[32];
    p64(cb, 0, 3ull);
    p32(cb, 8, 1u);
    p32(cb, 12, 31u);
    w2_p16(cb, 16, 6);
    w2_p16(cb, 18, 2);
    memcpy(cb + 20, "qe.logQE", 8);
    if (afs_send_req(ap_s, OP_FS_CREATE, cb, 28, 9932, &tok) != 0) test_fail("afs_qd_send2", 0);
    afs_wait_queued(tok, "afs_qd_queued2");
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i)
        if (g_tickets[i].state == TICKET_QUEUED && g_tickets[i].reply_tok == tok) g_tickets[i].expires_ns = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    rep = afs_recv_tok(ap_s, tok, &src, &pva);
    if (pva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, pva, 1);
    if (src != DOM_KERNEL || pva || ((rep >> 16) & 0xffff) != CAP_ERR_DEV_TIMEOUT ||
        ((rep >> 33) & 0xf) != OUTCOME_ISSUED_INDETERMINATE || g_afs_store_gen != g0 + 1)
        test_fail("afs_qd_lostack", (rep >> 16) & 0xffff);
    u32 dl = 0;
    if (afs_read(init_s, "qe.log", 9933, &dl) != 0 || dl != 2) test_fail("afs_qd_commit_stands", (i64)dl);
}

/* Delivery versus egress on the recipient's provenance (sequential, one vCPU): the checked fold of a read reply is
 * applied when the caller receives it, never at enqueue. A sensitive reply (object without SINK-IPC) discarded as
 * clean stale at receipt leaves the caller's egress untouched; a queued sensitive reply does not yet narrow it; once
 * received and mapped, the same IPC egress is refused. */
static void afs_check_delivery_vs_egress(unsigned init_s, unsigned ap_s) {
    static u8 cb[40];
    p64(cb, 0, 3ull);
    p32(cb, 8, 1u);
    p32(cb, 12, 27u); /* no SINK-IPC (bit 2) */
    w2_p16(cb, 16, 8);
    w2_p16(cb, 18, 2);
    memcpy(cb + 20, "sens.logSS", 10);
    if (afs_call(init_s, OP_FS_CREATE, cb, 30, 9940, 0, 0) != 0) test_fail("afs_ve_create", 0);
    u8 b[64], s2[64];
    u64 tok = 0, pva = 0;
    u32 src = 0;
    if (afs_send_req(ap_s, OP_FS_READ, b, afs_path_req(b, 3, "sens.log"), 9941, &tok) != 0) test_fail("afs_ve_st", 0);
    afs_wait_queued(tok, "afs_ve_st_q");
    if (afs_create(init_s, "ve2.log", (const u8 *)"v", 1, 9945, 0) != 0) test_fail("afs_ve_commit", 0);
    i64 rep = afs_recv_tok(ap_s, tok, &src, &pva);
    if (pva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, pva, 1);
    if (src != DOM_KERNEL || pva || ((rep >> 16) & 0xffff) != CAP_ERR_STALE || (doms[ap_s].dom_sinks_ceil & 4u) == 0)
        test_fail("afs_ve_stale_taint", (i64)doms[ap_s].dom_sinks_ceil);
    if (afs_call(ap_s, OP_FS_STAT, s2, afs_path_req(s2, 3, "boot.log"), 9942, 0, 0) != 0) test_fail("afs_ve_pub_egress", 0);
    if (afs_send_req(ap_s, OP_FS_READ, b, afs_path_req(b, 3, "sens.log"), 9943, &tok) != 0) test_fail("afs_ve_sens", 0);
    afs_wait_queued(tok, "afs_ve_sens_q");
    if ((doms[ap_s].dom_sinks_ceil & 4u) == 0) test_fail("afs_ve_enqueue_fold", (i64)doms[ap_s].dom_sinks_ceil);
    rep = afs_recv_tok(ap_s, tok, &src, &pva);
    u8 got[80];
    int mapped = pva && dom_copy_from_user(ap_s, got, pva, sizeof got);
    if (pva) (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, pva, 1);
    if (src != DOM_FILES || ((rep >> 16) & 0xffff) != 0 || !mapped || !mem_eq(got + 76, (const u8 *)"SS", 2))
        test_fail("afs_ve_sens_read", (rep >> 16) & 0xffff);
    u32 e = afs_call(ap_s, OP_FS_STAT, s2, afs_path_req(s2, 3, "boot.log"), 9944, 0, 0);
    if (e != AFS_SEND_ERR(AOS_EPERM) || (doms[ap_s].dom_sinks_ceil & 4u) != 0) test_fail("afs_ve_sens_egress", (i64)e);
}

/* Client admission backpressure: at most eight queued client pages per Files generation. */
static void afs_check_backpressure(unsigned init_s, int files_s) {
    int idx[8];
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (u32 i = 0, k = 0; i < REPLY_TICKET_SHARED && k < 8; ++i)
        if (g_tickets[i].state == TICKET_FREE) {
            memset(&g_tickets[i], 0, sizeof g_tickets[i]);
            g_tickets[i].state = TICKET_LIVE;
            g_tickets[i].req_dom_id = DOM_ALIEN_PIC;
            g_tickets[i].dst_dom_id = DOM_FILES;
            g_tickets[i].dst_dom_gen = doms[files_s].dom_gen;
            g_tickets[i].reply_tok = ++g_next_reply_tok;
            g_tickets[i].expires_ns = clock_ns() + 5000000000ull;
            idx[k++] = (int)i;
        }
    spin_unlock_irqrestore(&frame_lock, rf);
    u8 b[64];
    u32 e = afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9900, 0, 0);
    rf = spin_lock_irqsave(&frame_lock);
    for (u32 k = 0; k < 8; ++k) {
        g_tickets[idx[k]].state = TICKET_FREE;
        g_ticket_slot_ep[idx[k]]++;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (e != AFS_SEND_ERR(AOS_ENOMEM)) test_fail("afs_auth_backpressure", (i64)e);
}

/* Delivery fold: a read of a class-1, sinks-31 object raises the recipient's class high-water mark and narrows its
 * sink ceiling before the page is mapped. */
static void afs_check_fold(unsigned init_s) {
    u32 dl = 0;
    if (afs_read(init_s, "boot.log", 9901, &dl) != 0 || dl != 20) test_fail("afs_auth_fold_read", (i64)dl);
    if (doms[init_s].dom_hwm < 1 || (doms[init_s].dom_sinks_ceil & ~31u) != 0)
        test_fail("afs_auth_fold", (i64)((doms[init_s].dom_hwm << 8) | doms[init_s].dom_sinks_ceil));
}

/* Writer provenance: a class-2 writer cannot write down into class <= 1 (Root 14 with kernel-captured provenance),
 * and a provenance change racing publication is refused at BEGIN before any media issue. */
static void afs_check_writer_prov(unsigned ap_s) {
    u64 g0 = g_afs_store_gen;
    u32 saved = doms[ap_s].dom_hwm;
    doms[ap_s].dom_hwm = 2;
    u32 e = afs_create(ap_s, "wd.log", (const u8 *)"x", 1, 9902, 0);
    doms[ap_s].dom_hwm = saved;
    if (e != CAP_ERR_RIGHTS || g_afs_store_gen != g0) test_fail("afs_auth_writedown", (i64)e);
    g_test_afs_bump_writer = 1;
    e = afs_create(ap_s, "race.log", (const u8 *)"x", 1, 9903, 0);
    g_test_afs_bump_writer = 0;
    doms[ap_s].dom_hwm = saved;
    if (e != CAP_ERR_STALE || g_afs_store_gen != g0) test_fail("afs_auth_prov_race", (i64)e);
    if (afs_create(ap_s, "race.log", (const u8 *)"x", 1, 9904, 0) != 0) test_fail("afs_auth_prov_after", 0);
}

/* Post-END expiry: the commit stands but the reply is a non-clean lost acknowledgment, never a clean refusal. */
static void afs_check_lost_ack(unsigned init_s) {
    u64 oc = 0, g0 = g_afs_store_gen;
    g_test_afs_expire_after_end = 1;
    static u8 b[20 + 16];
    p64(b, 0, 3ull);
    p32(b, 8, 1u);
    p32(b, 12, 31u);
    w2_p16(b, 16, 8);
    w2_p16(b, 18, 2);
    memcpy(b + 20, "lost.logLA", 10);
    u32 e = afs_call(init_s, OP_FS_CREATE, b, 30, 9905, &oc, 0);
    g_test_afs_expire_after_end = 0;
    if (e == 0 || oc != OUTCOME_ISSUED_INDETERMINATE || g_afs_store_gen != g0 + 1) test_fail("afs_auth_lostack", (i64)e);
    u32 dl = 0;
    if (afs_read(init_s, "lost.log", 9906, &dl) != 0 || dl != 2) test_fail("afs_auth_lostack_commit", (i64)dl);
}

/* Driver replacement fences the store and revokes the live Files generation (no stale rebind); only a replacement
 * Files generation recovers. A failed recovery flush leaves the store fenced with every Space closed. */
static int afs_check_driver_replacement(unsigned init_s, int files_s) {
    int blk_s = find_live_slot_by_dom_id(DOM_BLK_DRV);
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)blk_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    if (capstone_afs_store_open()) test_fail("afs_auth_drv_cut1", 0); /* halted at Cut 1 */
    while (capstone_reaper_step()) {
    }
    u8 b[64];
    if (!g_afs_fence || doms[files_s].svc_ready != 0 || capstone_afs_store_open()) test_fail("afs_auth_drv_fence", 0);
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9910, 0, 0) != AFS_SEND_ERR(AOS_EAGAIN))
        test_fail("afs_auth_drv_admit", 0);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_SNAPSHOT_SPACE_EPOCH, 2, 0) != AOS_EAGAIN) test_fail("afs_auth_drv_ep", 0);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("afs_auth_drv_respawn", 0);
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("afs_auth_drv_ready", 0);
    if (g_afs_fence_gen != doms[files_s].dom_gen || !g_afs_fence) test_fail("afs_auth_drv_unhalt", 0);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)files_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    afs_wait_files_dead();
    g_test_files_fail_flush = 1; /* the replacement's recovery flush fails: it must stay fenced */
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_auth_rf_spawn", 0);
    int r = afs_wait_ready_or_dead(5000);
    g_test_files_fail_flush = 0;
    if (r != -1) test_fail("afs_auth_rf_ready", r);
    afs_wait_files_dead();
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (!g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) == 0 || !g_afs_fence)
            test_fail("afs_auth_rf_open", sid);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_auth_rec_spawn", 0);
    int fs = test_wait_svc_ready(DOM_FILES, 5000);
    if (fs < 0 || g_afs_fence || g_afs_frontier_gen != doms[fs].dom_gen) test_fail("afs_auth_rec", 0);
    return fs;
}


/* Parks / unparks the live driver (one vCPU: the harness owns the CPU while it runs) so a request stays unread. */
static void afs_park_blk(unsigned blk_s, int park) {
    u64 srf = spin_lock_irqsave(&sched_lock);
    if (park) {
        doms[blk_s].ipc_wait = 0;
        sched_set(st, ST_LEN, blk_s, DS_BLOCKED);
    } else if (g32(st, ST_DOM(blk_s) + D_STATE) == DS_BLOCKED) {
        sched_wake(st, ST_LEN, blk_s);
        for (unsigned c = 0; c < ncpu; ++c) kick_cpu(c);
    }
    spin_unlock_irqrestore(&sched_lock, srf);
}

/* Device frontier after a Files death: a block request the driver never dequeued is retired with its ring entry and
 * never becomes an orphan that would poison recovery; a forged driver flush completion without the kernel's used-ring
 * evidence never settles the frontier; the replacement settles it on a real flush and becomes ready. */
static int afs_check_frontier(unsigned init_s, int files_s) {
    unsigned blk_s = (unsigned)find_live_slot_by_dom_id(DOM_BLK_DRV);
    afs_park_blk(blk_s, 1);
    u64 tok = 0;
    if (w1_call_send((unsigned)files_s, CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_READ_4K, 1026u), 0, 0, &tok) != 0)
        test_fail("afs_fr_send", 0);
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)files_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    if (capstone_afs_store_open()) test_fail("afs_fr_cut1_fence", 0); /* halted at Cut 1, before any reaping */
    afs_wait_files_dead();
    if (afs_count_tickets(TICKET_ORPHAN, DOM_FILES, DOM_BLK_DRV, 0) != 0 || g_afs_frontier_poison)
        test_fail("afs_fr_unread_orphan", 0);
    unsigned pf = w1_spawn_parked(DOM_FILES, (int)init_s);
    if (w1_call_send(pf, CAP_EP_BLK_DRV, (u64)OP_BLK_FLUSH, 0, 0, &tok) != 0) test_fail("afs_fr_rflush", 0);
    if (w1_call_send(blk_s, 0, cap_msg_blk_rep(OP_BLK_FLUSH, CAP_ERR_OK, 0, OUTCOME_COMMITTED), 0, tok, 0) != AOS_EPERM)
        test_fail("afs_fr_forge", 0);
    if (g_afs_frontier_gen == doms[pf].dom_gen) test_fail("afs_fr_forged_settled", 0);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(pf, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    afs_wait_files_dead();
    afs_park_blk(blk_s, 0);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_fr_respawn", 0);
    int fs = test_wait_svc_ready(DOM_FILES, 8000);
    if (fs < 0 || g_afs_fence || g_afs_frontier_gen != doms[fs].dom_gen) test_fail("afs_fr_recover", fs);
    return fs;
}

/* Sends a raw malformed OP_FS_ATTACH_KEYSTORE envelope from init_s to Files during bootstrap (L5 regression). */
static u32 afs_v21_send_bad_attach(unsigned init_s, u16 err_code, u16 flags, u8 tail_byte, u64 ks_cap, u64 op_id) {
    static u8 pg[4096];
    u64 tx_va = U_HEAP + 102ull * PG;
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sys_mem_cap(init_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) test_fail("v21_l5_alloc", -1);
    memset(pg, 0, sizeof pg);
    struct cap_ipc_env *env = (struct cap_ipc_env *)pg;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1u;
    env->opcode = OP_FS_ATTACH_KEYSTORE;
    env->err_code = err_code;
    env->flags = flags;
    env->src_dom_id = doms[init_s].dom_id;
    env->src_dom_gen = doms[init_s].dom_gen;
    env->arg3 = op_id;
    p64(pg + 72, 0, ks_cap);
    pg[80] = tail_byte;
    if (!dom_copy_to_user(init_s, tx_va, pg, sizeof pg)) test_fail("v21_l5_copy", -1);
    u64 msg = ((u64)OP_FS_ATTACH_KEYSTORE) | (8ull << 32) | ((op_id & 0x3fffu) << 48);
    u64 tok = 0;
    i64 sr = w1_call_send(init_s, CAP_EP_FILES, msg, tx_va, 0, &tok);
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) return AFS_SEND_ERR(sr);
    u64 t0 = rdtsc(), lim = 5000ull * tsc_khz;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        u64 rdx = 0, pva = 0, rtok = 0;
        i64 rep = w1_call_recv(init_s, &rdx, &pva, &rtok);
        if (rep == AOS_EAGAIN) {
            __asm__ volatile("sti; pause; cli" ::: "memory");
            continue;
        }
        if (pva) (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, pva, 1);
        if (rtok == tok) return (u32)((rep >> 16) & 0xffffu);
    }
    test_fail("v21_l5_timeout", (i64)op_id);
}

/* Neon H1 + Opus L-1 regression: local IPC from sender with dom_sinks_ceil = 5 returns AOS_EAGAIN when
 * recipient is a frozen writer with dom_sinks_ceil = 31, and narrows recipient's dom_sinks_ceil to <= 5
 * once unfrozen; also verifies mutating Files requests with missing page or plen > 4024 fail AOS_EINVAL. */
static void afs_check_ipc_sinks_ceil(unsigned ap_s, unsigned disp_s) {
    u32 ap_sk0 = doms[ap_s].dom_sinks_ceil, ap_hwm0 = doms[ap_s].dom_hwm, ap_fhwm0 = doms[ap_s].dom_fhwm;
    u32 dp_sk0 = doms[disp_s].dom_sinks_ceil, dp_hwm0 = doms[disp_s].dom_hwm, dp_fhwm0 = doms[disp_s].dom_fhwm;

    doms[ap_s].dom_hwm = 0u;
    doms[ap_s].dom_fhwm = 0u;
    doms[ap_s].dom_sinks_ceil = 5u;
    doms[disp_s].dom_hwm = 0u;
    doms[disp_s].dom_fhwm = 0u;
    doms[disp_s].dom_sinks_ceil = 31u;

    /* (a) While disp_s is a frozen writer (dom_sinks_ceil = 31), local IPC from sender (sinks = 5) -> AOS_EAGAIN! */
    u64 rf = spin_lock_irqsave(&frame_lock);
    struct afs_resv saved_resv = g_afs_resv;
    memset(&g_afs_resv, 0, sizeof g_afs_resv);
    g_afs_resv.active = 1u;
    g_afs_resv.t_idx = -1;
    g_afs_resv.writer_slot = (int)disp_s;
    g_afs_resv.writer_gen = doms[disp_s].dom_gen;
    spin_unlock_irqrestore(&frame_lock, rf);

    i64 frozen_rc = w1_call_send(ap_s, CAP_EP_DISPLAY, (u64)OP_UI_POLL_GESTURE, 0, 0, 0);

    rf = spin_lock_irqsave(&frame_lock);
    g_afs_resv = saved_resv;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (frozen_rc != AOS_EAGAIN) test_fail("h1_ipc_frozen_sinks", frozen_rc);
    if (doms[disp_s].dom_sinks_ceil != 31u) test_fail("h1_ipc_frozen_mut", (i64)doms[disp_s].dom_sinks_ceil);

    /* (b) Once unfrozen, local IPC from sender (sinks = 5) succeeds AND narrows disp_s dom_sinks_ceil to 5! */
    u64 tok = 0;
    i64 ok_rc = w1_call_send(ap_s, CAP_EP_DISPLAY, (u64)OP_UI_POLL_GESTURE, 0, 0, &tok);
    if (ok_rc != 0 || doms[disp_s].dom_sinks_ceil != 5u)
        test_fail("h1_ipc_narrow_sinks", (i64)(((-ok_rc) << 16) | doms[disp_s].dom_sinks_ceil));

    /* Drain the message from disp_s and release its ticket cleanly. */
    u64 rdx = 0, pva = 0, rtok = 0;
    (void)w1_call_recv(disp_s, &rdx, &pva, &rtok);
    if (pva) (void)sys_mem_cap(disp_s, SYS_MEM_UNMAP, pva, 1);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_CAP; ++i) {
        if (g_tickets[i].state == TICKET_LIVE && g_tickets[i].reply_tok == tok) {
            g_tickets[i].state = TICKET_FREE;
            g_ticket_slot_ep[i]++;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);

    /* (c) Opus L-1: mutating Files requests with missing page OR plen > 4024 rejected at admission (AOS_EINVAL). */
    u64 tx_va = U_HEAP + 106ull * PG;
    if (sys_mem_cap(ap_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) test_fail("l1_alloc", -1);
    i64 w_nopg = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_WRITE) | (24ull << 32), 0, 0, 0);
    i64 d_nopg = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_DELETE) | (16ull << 32), 0, 0, 0);
    i64 w_big = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_WRITE) | (4025ull << 32), tx_va, 0, 0);
    i64 d_big = w1_call_send(ap_s, CAP_EP_FILES, ((u64)OP_FS_DELETE) | (4025ull << 32), tx_va, 0, 0);
    (void)sys_mem_cap(ap_s, SYS_MEM_UNMAP, tx_va, 1);

    doms[ap_s].dom_hwm = ap_hwm0;
    doms[ap_s].dom_fhwm = ap_fhwm0;
    doms[ap_s].dom_sinks_ceil = ap_sk0;
    doms[disp_s].dom_hwm = dp_hwm0;
    doms[disp_s].dom_fhwm = dp_fhwm0;
    doms[disp_s].dom_sinks_ceil = dp_sk0;

    if (w_nopg != AOS_EINVAL || d_nopg != AOS_EINVAL || w_big != AOS_EINVAL || d_big != AOS_EINVAL)
        test_fail("l1_mut_admit", (i64)(((-w_nopg) << 24) | ((-d_nopg) << 16) | ((-w_big) << 8) | (-d_big)));
}

/* Section 2.2 keystore-gate branches the direct no-reservation and fenced checks cannot reach (writer authority, durable
 * reservation evidence, staged-recovery evidence, GENESIS under another generation's recovery, an unlatched Cut-1 halt),
 * driven from a saved and restored kernel AlienFS snapshot. Returns a mask of failed expectations (0 = all held). */
static u32 afs_v21_ks_gate_branches(unsigned fs) {
    struct afs_kstate ks;
    u64 gen = doms[fs].dom_gen;
    u32 bad = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 prf = spin_lock_irqsave(&permit_lock);
    afs_kstate_save(&ks);
    memset(&g_afs_resv, 0, sizeof g_afs_resv);
    g_afs_resv.t_idx = -1;
    g_afs_resv.writer_slot = -1;
    g_afs_resv.active = 1;
    g_afs_resv.files_gen = gen;
    g_afs_resv.writes_admitted = 1;
    g_afs_resv.flushes_admitted = 1;
    g_afs_frontier_clean = 1;
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_RESERVE) != 0) bad |= 1u;
    if (afs_keystore_gate(fs, KS_OP_AOSK_STAGE_ROOT) != AOS_EPERM) bad |= 2u; /* write admitted, not completed */
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_resv.dev_writes_ok = 1;
    g_afs_resv.dev_flushes_ok = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_COMMIT) != 0) bad |= 4u; /* durable evidence: admitted */
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_resv.dev_unflushed = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_STAGE_ROOT) != AOS_EPERM) bad |= 8u; /* completed write, no later flush */
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_resv.dev_unflushed = 0;
    g_afs_resv.rtok = 0x525ull; /* ticketed reservation whose ticket is gone */
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_COMMIT) != AOS_EPERM || !g_afs_resv.canceled) bad |= 16u;
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_resv.rtok = 0;
    g_afs_resv.canceled = 0;
    g_afs_frontier_clean = 0; /* a Files generation died: the device frontier is unsettled for this one */
    g_afs_frontier_gen = 0;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_RESERVE) != AOS_EPERM) bad |= 2048u;
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_frontier_clean = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    memset(&g_afs_resv, 0, sizeof g_afs_resv);
    g_afs_resv.t_idx = -1;
    g_afs_resv.writer_slot = -1;
    __atomic_store_n(&g_afs_fence, 1, __ATOMIC_RELEASE);
    g_afs_fence_gen = 0;
    g_afs_recover_gen = gen;
    g_afs_rec_dev_inflight = 1;
    g_afs_rec_dev_unflushed = 0;
    g_afs_rec_dev_failed = 0;
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_RESERVE) != 0) bad |= 32u; /* this generation's staged recovery */
    if (afs_keystore_gate(fs, KS_OP_AOSK_STAGE_ROOT) != AOS_EPERM) bad |= 64u; /* recovery write in flight */
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_rec_dev_inflight = 0;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_COMMIT) != 0) bad |= 128u; /* idle and flushed: admitted */
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_rec_dev_failed = 1;
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_COMMIT) != AOS_EPERM) bad |= 256u; /* failed recovery write */
    rf = spin_lock_irqsave(&frame_lock);
    g_afs_rec_dev_failed = 0;
    g_afs_recover_gen = gen + 1ull; /* the fence stages another generation's recovery */
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_GENESIS) != AOS_EPERM) bad |= 512u;
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    __atomic_store_n(&g_afs_fence, 0, __ATOMIC_RELEASE);
    g_afs_recover_gen = 0;
    __atomic_or_fetch(&g_afs_cut1_mask, 1u << 31, __ATOMIC_SEQ_CST); /* an unlatched Cut-1 halt */
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (afs_keystore_gate(fs, KS_OP_AOSK_UNSEAL_BLOCK) != AOS_EPERM) bad |= 1024u;
    rf = spin_lock_irqsave(&frame_lock);
    prf = spin_lock_irqsave(&permit_lock);
    afs_kstate_restore(&ks, (int)fs);
    spin_unlock_irqrestore(&permit_lock, prf);
    spin_unlock_irqrestore(&frame_lock, rf);
    return bad;
}

/* Live KVM V2.1 Section 2.2 kernel information-flow authority & L5 attach-envelope regression. */
static _Noreturn void afs_v21_test_auth(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("v21_auth_blk_spawn", -1);
    test_start_smp_timer();
    int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 5000);
    if (blk_s < 0) test_fail("v21_auth_blk_rdy", blk_s);
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("v21_auth_files_spawn", -1);
    int fs_slot = find_live_slot_by_dom_id(DOM_FILES);
    if (fs_slot < 0) test_fail("v21_auth_files_slot", fs_slot);
    u64 fcap = kkeystore_test_mint_files_cap(doms[(unsigned)fs_slot].dom_gen);
    if (fcap == 0ull) test_fail("v21_auth_mint_cap", 0);

    /* L5: reject malformed OP_FS_ATTACH_KEYSTORE envelopes (err_code!=0, flags!=0, nonzero tail, zero cap),
     * and verify a 16-byte OP_FS_DELETE (sharing opcode 0x0107u) is refused before Files becomes ready. */
    if (afs_v21_send_bad_attach(init_s, 1u, 0u, 0u, fcap, 9901) != CAP_ERR_ARG) test_fail("v21_l5_errcode", 0);
    if (afs_v21_send_bad_attach(init_s, 0u, 1u, 0u, fcap, 9902) != CAP_ERR_ARG) test_fail("v21_l5_flags", 0);
    if (afs_v21_send_bad_attach(init_s, 0u, 0u, 0x55u, fcap, 9903) != CAP_ERR_ARG) test_fail("v21_l5_tail", 0);
    if (afs_v21_send_bad_attach(init_s, 0u, 0u, 0u, 0ull, 9904) != CAP_ERR_ARG) test_fail("v21_l5_zerocap", 0);
    if (afs_oid_req(init_s, OP_FS_DELETE, 3, 1, 0, 16, 9900, 0, 0) != AFS_SEND_ERR(AOS_EAGAIN))
        test_fail("v21_l5_preready_del", 0);

    /* Now send the clean valid OP_FS_ATTACH_KEYSTORE and confirm a second attach before ready is refused. */
    u8 att[8];
    p64(att, 0, fcap);
    if (afs_call(init_s, OP_FS_ATTACH_KEYSTORE, att, 8u, 9905, 0, 0) != 0) test_fail("v21_auth_attach_ok", 0);
    if (__atomic_load_n(&doms[(unsigned)fs_slot].svc_ready, __ATOMIC_SEQ_CST) == 0 &&
        afs_call(init_s, OP_FS_ATTACH_KEYSTORE, att, 8u, 9907, 0, 0) != AFS_SEND_ERR(AOS_EAGAIN))
        test_fail("v21_l5_double_attach", 0);
    int files_s = test_wait_svc_ready(DOM_FILES, 15000);
    if (files_s < 0) test_fail("v21_auth_files_rdy", files_s);
    unsigned disp_s = w1_spawn_parked(DOM_DISPLAY, (int)init_s);
    __atomic_store_n(&doms[disp_s].svc_ready, 1u, __ATOMIC_SEQ_CST);
    doms[disp_s].ready_ver = 1ull;
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);

    if (afs_create(init_s, "boot.log", (const u8 *)"capstone-w1-boot-ok\n", 20u, 9906, 0) != 0)
        test_fail("v21_auth_boot", 0);

    /* 1. All 20 kernel reply-descriptor / grant-bit / picker / END-bound / unreserved-write gate assertions! */
    afs_check_descriptor_gate(init_s, ap_s, disp_s, files_s);

    /* 2. Direct kernel SPACE_MUT_PLAN enforcement in V2.1 mode: write-down, sink widening, bad digest, stale gen. */
    {
        u32 ap_hwm0 = doms[ap_s].dom_hwm, ap_sk0 = doms[ap_s].dom_sinks_ceil;
        struct afs_mut_plan p;
        int ti = -1;
        u64 rf = spin_lock_irqsave(&frame_lock);
        for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
            if (g_tickets[i].state == TICKET_FREE) {
                ti = (int)i;
                afs_tticket(&g_tickets[i], ap_s, files_s, OP_FS_CREATE, 3);
                g_tickets[i].reply_tok = 0xfeedface0001ull;
                g_tickets[i].afs_req_digest[0] = 0x42u;
                break;
            }
        spin_unlock_irqrestore(&frame_lock, rf);
        if (ti < 0) test_fail("v21_auth_plan_ti", 0);

        /* (a) Write-down: dom_hwm=2, plan tries new_cls=1 -> AOS_EPERM. */
        doms[ap_s].dom_hwm = 2u;
        doms[ap_s].dom_sinks_ceil = 31u;
        g_tickets[ti].afs_hwm = 2u;
        g_tickets[ti].afs_sinks = 31u;
        afs_tplan(&p, &g_tickets[ti]);
        p.new_cls = 1u;
        p.new_sinks = 5u;
        spin_lock(&prov_lock);
        rf = spin_lock_irqsave(&frame_lock);
        u64 prf = spin_lock_irqsave(&permit_lock);
        i64 rc_wd = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        /* (b) Unlawful sink widening: dom_hwm=1, dom_sinks_ceil=5, plan tries new_sinks=31 -> AOS_EPERM. */
        doms[ap_s].dom_hwm = 1u;
        doms[ap_s].dom_sinks_ceil = 5u;
        g_tickets[ti].afs_hwm = 1u;
        g_tickets[ti].afs_sinks = 5u;
        afs_tplan(&p, &g_tickets[ti]);
        p.new_cls = 1u;
        p.new_sinks = 31u;
        i64 rc_sk = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        /* (c) Zero sink ceiling: dom_sinks_ceil=0, plan tries new_sinks=1 -> AOS_EPERM (never widened!). */
        doms[ap_s].dom_sinks_ceil = 0u;
        g_tickets[ti].afs_sinks = 0u;
        p.new_sinks = 1u;
        i64 rc_sk0 = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        /* (d) Bad request digest -> AOS_EINVAL. */
        doms[ap_s].dom_sinks_ceil = 5u;
        g_tickets[ti].afs_sinks = 5u;
        p.new_sinks = 5u;
        p.req_digest[0] ^= 1u;
        i64 rc_dg = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        /* (e) Stale base_store_gen -> AOS_ESTALE. */
        p.req_digest[0] ^= 1u;
        p.base_store_gen = g_afs_store_gen - 1ull;
        i64 rc_sg = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        /* (f) Opus L-2: already-committed or already-reserved ticket -> AOS_ESTALE! */
        p.base_store_gen = g_afs_store_gen;
        g_tickets[ti].afs_committed = 1u;
        i64 rc_cm = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        g_tickets[ti].afs_committed = 0u;
        g_tickets[ti].afs_resv = 1u;
        i64 rc_rv = afs_plan_locked((unsigned)files_s, 1u << 3, &p);
        g_tickets[ti].afs_resv = 0u;
        g_tickets[ti].state = TICKET_FREE;
        g_ticket_slot_ep[ti]++;
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        doms[ap_s].dom_hwm = ap_hwm0;
        doms[ap_s].dom_sinks_ceil = ap_sk0;
        if (rc_wd != AOS_EPERM || rc_sk != AOS_EPERM || rc_sk0 != AOS_EPERM || rc_dg != AOS_EINVAL ||
            rc_sg != AOS_ESTALE || rc_cm != AOS_ESTALE || rc_rv != AOS_ESTALE)
            test_fail("v21_auth_plan",
                      (i64)(((-rc_wd) << 24) | ((-rc_sk) << 16) | ((-rc_sk0) << 12) | ((-rc_dg) << 8) | (-rc_sg)));
    }

    /* 2b. Neon H1 local IPC sink-ceiling confinement + Opus L-1 admission checks! */
    afs_check_ipc_sinks_ceil(ap_s, disp_s);

    /* 2c. Opus L-4: verify OP_FS_ATTACH_KEYSTORE reply sets fo->queue = 1 and receive-time fence check rejects fenced Files! */
    {
        spin_lock(&prov_lock);
        u64 rf = spin_lock_irqsave(&frame_lock);
        u64 prf = spin_lock_irqsave(&permit_lock);
        u64 saved_rver = doms[files_s].ready_ver;
        u32 saved_srdy = __atomic_load_n(&doms[files_s].svc_ready, __ATOMIC_SEQ_CST);
        u64 saved_fgen = g_afs_fence_gen;
        u64 saved_ks_att = g_afs_ks_attach_gen;
        doms[files_s].ready_ver = 0;
        __atomic_store_n(&doms[files_s].svc_ready, 0u, __ATOMIC_SEQ_CST);
        g_afs_ks_attach_gen = 0;
        int ti = -1;
        for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
            if (g_tickets[i].state == TICKET_FREE) { ti = (int)i; break; }
        int l4_ok = 0;
        if (ti >= 0) {
            afs_tticket(&g_tickets[ti], init_s, files_s, OP_FS_ATTACH_KEYSTORE, 0);
            g_tickets[ti].reply_tok = 0xfeedface0004ull;
            g_tickets[ti].afs_attach = 1;
            struct afs_fold fo = {0};
            u64 rep_msg = cap_msg_rep_env(OP_FS_ATTACH_KEYSTORE, 0, 0, 0);
            i64 grc = afs_reply_gate_locked((unsigned)files_s, (int)init_s, &doms[init_s],
                                            &g_tickets[ti], rep_msg, 0, 0, &fo);
            if (grc == 0 && fo.queue == 1 && fo.is_attach == 1 && fo.ks_attached_gen == doms[files_s].dom_gen) {
                g_tickets[ti].state = TICKET_QUEUED;
                g_tickets[ti].afs_attach = 1;
                u8 desc[32];
                memset(desc, 0, sizeof desc);
                p64(desc, 0, rep_msg);
                p32(desc, 8, DOM_FILES);
                p64(desc, 16, doms[files_s].dom_gen);
                p64(desc, 24, g_tickets[ti].reply_tok);
                g_afs_fence_gen = doms[files_s].dom_gen;
                u64 srf = spin_lock_irqsave(&sched_lock);
                int fti = -1;
                u64 syn = afs_recv_gate_prov_framelocked(init_s, desc, &fti);
                spin_unlock_irqrestore(&sched_lock, srf);
                if (syn != 0 && ((syn >> 16) & 0xffffu) == CAP_ERR_STALE) l4_ok = 1;
            }
            g_tickets[ti].state = TICKET_FREE;
            g_ticket_slot_ep[ti]++;
        }
        g_afs_ks_attach_gen = saved_ks_att;
        g_afs_fence_gen = saved_fgen;
        doms[files_s].ready_ver = saved_rver;
        __atomic_store_n(&doms[files_s].svc_ready, saved_srdy, __ATOMIC_SEQ_CST);
        spin_unlock_irqrestore(&permit_lock, prf);
        spin_unlock_irqrestore(&frame_lock, rf);
        spin_unlock(&prov_lock);
        if (!l4_ok) test_fail("v21_auth_l4_attach_queue", 0);
    }

    /* 3. Live writer provenance fold, write-down and provenance-race checks in V2.1 mode. */
    afs_check_digest_plen_bypass(init_s, files_s);
    afs_v21_check_blk_inflight_guard((unsigned)blk_s);
    afs_check_fold(init_s);
    afs_check_writer_prov(ap_s);

    /* 3b. Section 2.2 kernel keystore gate: mutating AOSK ops require an active reservation and durable writes. */
    if (afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_RESERVE) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_STAGE_ROOT) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_COMMIT) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_ABORT) != 0)
        test_fail("v21_auth_ks_noresv", 0);
    u32 ksb = afs_v21_ks_gate_branches((unsigned)files_s);
    if (ksb != 0u) test_fail("v21_auth_ks_branches", (i64)ksb);

    /* 4. Live CAP32_OP_STORE_FENCE latching: fences all 3 spaces, revokes svc_ready, refuses clients & self-recover,
     *    then replacement DOM_FILES recovers cleanly and accepts encrypted writes. */
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_STORE_FENCE, 0, 0) != 0) test_fail("v21_auth_fence_op", 0);
    if (afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_RESERVE) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_SEAL_BLOCK) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_UNSEAL_BLOCK) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_STAGE_ROOT) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_COMMIT) != AOS_EPERM ||
        afs_keystore_gate((unsigned)files_s, KS_OP_AOSK_ABORT) != 0)
        test_fail("v21_auth_ks_fenced", 0);
    if (!g_afs_fence || __atomic_load_n(&doms[files_s].svc_ready, __ATOMIC_SEQ_CST) != 0)
        test_fail("v21_auth_fence_latch", 0);
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (!g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) == 0) test_fail("v21_auth_fence_sp", sid);
    u8 b[64];
    if (afs_call(init_s, OP_FS_STAT, b, afs_path_req(b, 3, "boot.log"), 9920, 0, 0) != AFS_SEND_ERR(AOS_EAGAIN))
        test_fail("v21_auth_fence_admit", 0);
    if (sys_cap32_op((unsigned)files_s, CAP32_OP_SPACE_MUT_RECOVER, CAP32_SPACES_ALL, 0) != AOS_EPERM)
        test_fail("v21_auth_fence_selfrec", 0);
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)files_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    afs_wait_files_dead();
    files_s = afs_v21_respawn_files(init_s);
    if (g_afs_fence) test_fail("v21_auth_fence_clear", 0);
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) != 0) test_fail("v21_auth_fence_open", sid);
    if (afs_create(init_s, "after_fence.txt", (const u8 *)"ok", 2u, 9921, 0) != 0) test_fail("v21_auth_after", 0);

    test_stop_smp_timer();
    print("CAPSTONE_V21_AFS_AUTH_OK l5=4 gate=20 plan=4 fold=1 writedown=1 prov_race=1 store_fence=1\n");
    poweroff(0);
}

/* Mode 199: kernel authority negatives -- forged / stale / unbound deliveries, the PLAN / BEGIN / END / RECOVER
 * refusal matrix, the device-submission gate, client backpressure, delivery fold, write-down, writer provenance race,
 * writer egress freeze, receive-time delivery recheck, post-END lost acknowledgment, delivery versus egress, driver
 * replacement, failed recovery flush and the device frontier after a Files death. */
static _Noreturn void afs_test_auth(void) {
    if (afs_is_v21_tpm_mode()) afs_v21_test_auth();
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    if (afs_create(init_s, "boot.log", (const u8 *)"capstone-w1-boot-ok\n", 20, 9890, 0) != 0) test_fail("afs_auth_boot", 0);
    afs_check_descriptor_gate(init_s, ap_s, disp_s, files_s);
    u32 matrix = afs_check_resv_matrix(init_s, disp_s, files_s);
    afs_check_digest_plen_bypass(init_s, files_s);
    afs_check_dev_gate(files_s);
    afs_check_recv_dep(files_s);
    afs_check_recv_pinned(init_s, files_s);
    afs_check_cut1_serial(files_s);
    afs_check_backpressure(init_s, files_s);
    afs_check_fold(init_s);
    afs_check_writer_prov(ap_s);
    afs_check_ipc_sinks_ceil(ap_s, disp_s);
    afs_check_writer_freeze(ap_s, files_s);
    afs_check_queued_delivery(init_s, ap_s);
    afs_check_lost_ack(init_s);
    afs_check_delivery_vs_egress(init_s, ap_s);
    files_s = afs_check_driver_replacement(init_s, files_s);
    files_s = afs_check_frontier(init_s, files_s);
    u32 ea = afs_create(init_s, "after.log", (const u8 *)"ok", 2, 9920, 0);
    if (ea != 0) test_fail("afs_auth_after", (i64)ea);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_AUTH_OK gate=20");
    kv("matrix", matrix);
    print(" devgate=1 recv_pinned=1 cut1_serial=1 backpressure=1 fold=1 writedown=1 prov_race=1 freeze=1 queued=1");
    print(" lost_ack=1 egress=1");
    print(" drv_fence=1 failed_recovery_flush=1 frontier=1\n");
    poweroff(0);
}

/* Mode 200: the Display-only picker over an on-disk Space-2 set larger than one page (afs_picker image): legacy 8 B
 * form refuses with CAP_ERR_SIZE, the 24 B seek form walks ascending pages under one stable even epoch, and a stale
 * epoch, a malformed continuation and a non-Display caller are refused. */
static _Noreturn void afs_test_picker(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    if (afs_oid_req(disp_s, OP_FS_PICKER_LIST, 2, 0, 0, 8, 9950, 0, 0) != CAP_ERR_SIZE) test_fail("afs_pk_legacy", 0);
    u64 after = 0, epoch = 0, last = 0;
    u32 total = 0, pages = 0;
    do {
        u32 rl = 0;
        if (afs_oid_req(disp_s, OP_FS_PICKER_LIST, 2, after, epoch, 24, 9951 + pages, 0, &rl) != 0) test_fail("afs_pk_page", pages);
        const u8 *pl = g_afs_rep + 72;
        u64 ep = g64(pl, 0), next = g64(pl, 8);
        u32 cnt = g32(pl, 16);
        if (pages == 0) epoch = ep;
        if (ep != epoch || (ep & 1ull) != 0 || cnt == 0) test_fail("afs_pk_epoch", pages);
        for (u32 i = 0, off = 24; i < cnt; ++i) {
            u64 oid = g64(pl, off);
            if (oid <= last) test_fail("afs_pk_order", (i64)oid);
            last = oid;
            off += 68u + cap_rd_u16(pl, off + 32);
        }
        total += cnt;
        pages++;
        after = next;
    } while (after != 0 && pages < 8);
    if (total != 70 || pages < 2) test_fail("afs_pk_total", (i64)((pages << 16) | total));
    if (afs_oid_req(disp_s, OP_FS_PICKER_LIST, 2, 5, epoch + 2, 24, 9970, 0, 0) != CAP_ERR_STALE) test_fail("afs_pk_stale", 0);
    if (afs_oid_req(disp_s, OP_FS_PICKER_LIST, 2, 5, 0, 24, 9971, 0, 0) != CAP_ERR_ARG) test_fail("afs_pk_arg", 0);
    if (afs_oid_req(init_s, OP_FS_PICKER_LIST, 2, 0, 0, 24, 9972, 0, 0) != CAP_ERR_PERM) test_fail("afs_pk_perm", 0);
    /* A picker page queued before a Space-2 dependency change is discarded unmapped at receive (clean STALE). */
    u8 pq[24];
    p64(pq, 0, 2ull);
    p64(pq, 8, 0);
    p64(pq, 16, 0);
    u64 tok = 0, pva = 0;
    u32 src = 0;
    if (afs_send_req(disp_s, OP_FS_PICKER_LIST, pq, 24, 9973, &tok) != 0) test_fail("afs_pk_qsend", 0);
    afs_wait_queued(tok, "afs_pk_queued");
    u64 prf = spin_lock_irqsave(&permit_lock);
    g_space_epoch[2] += 2;
    spin_unlock_irqrestore(&permit_lock, prf);
    i64 rep = afs_recv_tok(disp_s, tok, &src, &pva);
    if (src != DOM_KERNEL || pva || ((rep >> 16) & 0xffff) != CAP_ERR_STALE) test_fail("afs_pk_queued_stale", 0);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_PICKER_OK");
    kv("objs", total);
    kv("pages", pages);
    print(" legacy_size=1 stale=1\n");
    poweroff(0);
}


/* ---- Durable-only power cuts across separate VM boots (afs_pcut_*, VMM --afs-sector-model) ---- */

/* Modes 208 / 209, first boot: creates pcut.log (seed 0), rewrites it (seed 1) and cuts power at Files' k-th flush
 * with only `mask` sectors of the unflushed block durable (208: mirror-0 zero pass fully durable, 209: half of the
 * mirror-1 zero pass). The driver is then restarted on that torn mirror (its readiness probe never depends on the
 * bytes it reads) and the VM powers off, leaving the durable-only image for the next boot. */
static _Noreturn void afs_test_pcut(u32 k, u32 mask) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    if (afs_cut_port_stat() == 0xffffffffu) test_fail("afs_pc_no_model", 0);
    static u8 d[64];
    afs_pattern(d, 64, 0);
    u64 oid = 0;
    if (afs_create(init_s, "pcut.log", d, 64, 9990, &oid) != 0) test_fail("afs_pc_create", 0);
    afs_pattern(d, 64, 1);
    g_test_files_cut_mask = 0x100u | mask;
    g_test_files_cut_flush = k;
    u32 e = afs_write(init_s, oid, d, 64, 9991, 0);
    g_test_files_cut_flush = 0;
    g_test_files_cut_mask = 0;
    if (e == 0) test_fail("afs_pc_acked", k);
    afs_wait_files_dead();
    blk_s = find_live_slot_by_dom_id(DOM_BLK_DRV);
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)blk_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("afs_pc_blk_respawn", 0);
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("afs_pc_blk_ready_torn", 0);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_PCUT1_OK");
    kv("k", k);
    kv("mask", mask);
    print(" blk_respawn=1\n");
    poweroff(0);
}

/* Mode 210, second boot on the durable-only image: the driver cold-boots on the torn mirror, then the recovering Files
 * generation is cut at its third flush (recovery flush, repair zero pass, cut at the repair 0xFF pass with half of
 * it durable) and the VM powers off again. */
static _Noreturn void afs_test_pcut_rec(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("afs_pr_blk_spawn", 0);
    test_start_smp_timer();
    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("afs_pr_blk_cold_ready", 0);
    if (afs_cut_port_stat() == 0xffffffffu) test_fail("afs_pr_no_model", 0);
    g_test_files_cut_mask = 0x100u | 0x0fu;
    g_test_files_cut_flush = 3;
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_pr_files_spawn", 0);
    int r = afs_wait_ready_or_dead(8000);
    g_test_files_cut_flush = 0;
    g_test_files_cut_mask = 0;
    if (r != -1) test_fail("afs_pr_not_in_repair", r);
    afs_wait_files_dead();
    test_stop_smp_timer();
    print("CAPSTONE_AFS_PCUT2_OK repair_cut=1\n");
    poweroff(0);
}

/* Mode 211, third boot with a fresh frontier: Files repairs and becomes ready with every Space open, pcut.log is
 * all-or-nothing (seed 0 or seed 1, reported), and the store stays writable. */
static _Noreturn void afs_test_pcut_verify(void) {
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    for (unsigned sid = 1; sid <= 3; ++sid)
        if (g_space_needs_reconcile[sid] || (g_space_epoch[sid] & 1ull) != 0 || g_afs_fence) test_fail("afs_pv_open", sid);
    static u8 d0[64], d1[64];
    afs_pattern(d0, 64, 0);
    afs_pattern(d1, 64, 1);
    u32 dl = 0;
    if (afs_read(init_s, "pcut.log", 9995, &dl) != 0 || dl != 64) test_fail("afs_pv_read", (i64)dl);
    int is_new = mem_eq((const u8 *)(g_afs_rep + 76), d1, 64);
    if (!is_new && !mem_eq((const u8 *)(g_afs_rep + 76), d0, 64)) test_fail("afs_pv_torn", 0);
    if (afs_create(init_s, "pcut2.log", (const u8 *)"ok", 2, 9996, 0) != 0) test_fail("afs_pv_writable", 0);
    test_stop_smp_timer();
    print("CAPSTONE_AFS_PCUT_OK content=");
    print(is_new ? "new" : "old");
    print("\n");
    poweroff(0);
}

/* Waits until domain slot `s` is genuinely parked (under sched_lock: not DS_RUNNING, not DS_RUNNABLE, and not
 * currently executing as P_CUR on any CPU) so its saved context can be armed safely. Fails closed on timeout. */
static void afs_wait_slot_idle(int s) {
    u64 t0 = rdtsc(), lim = 500ull * tsc_khz;
    while (1) {
        u64 srf = spin_lock_irqsave(&sched_lock);
        u32 stv = __atomic_load_n((u32 *)(st + ST_DOM((unsigned)s) + D_STATE), __ATOMIC_ACQUIRE);
        int on_cpu = 0;
        for (unsigned c = 0; c < ncpu; ++c)
            if ((i64)g64(st, ST_CPU(c) + P_CUR) == (i64)s) on_cpu = 1;
        spin_unlock_irqrestore(&sched_lock, srf);
        if (stv != DS_RUNNING && stv != DS_RUNNABLE && !on_cpu) return;
        if (rdtsc() - t0 >= lim) test_fail("afs_cut1_smp_park_to", (i64)(((u64)stv << 8) | (u64)on_cpu));
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
}

/* Arms the deterministic 2-vCPU publication-window handshake: `files_s` stays parked until the syscall enters
 * afs_test_cut1_pause_wait() AFTER passing every early halt check and BEFORE acquiring the final sched_lock. */
static void afs_arm_cut1_handshake(int files_s) {
    afs_wait_slot_idle(files_s);
    __atomic_store_n(&g_test_afs_cut1_entered, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&g_test_afs_cut1_slot, files_s, __ATOMIC_RELEASE);
    __atomic_store_n(&g_test_afs_cut1_pause, 1, __ATOMIC_RELEASE);
}

/* Mode 212 (afs_cut1_smp): deterministic two-vCPU handshake regression exercising concurrent Files Cut-1 (#PF on
 * vCPU 1) against ALL FOUR publication windows on CPU 0:
 *   1. CAP32_OP_TICKET_CREATE (early permit_lock check passed -> paused -> Cut-1 -> final sched_lock refuses);
 *   2. CAP32_OP_MINT (early permit_lock check passed -> paused -> Cut-1 -> final sched_lock refuses);
 *   3. NetBroker Step C consent burn + NET_SLOT_TX_ARMED (Step A+B passed -> paused -> Cut-1 -> Step C refuses);
 *   4. Files reply receive delivery / upt_map (real reply dequeued -> paused -> Cut-1 -> final sched_lock discards);
 *   plus NIC TX posting refusal (NET_OP_TX_IDX -> AOS_ESTALE) for an armed V1 consent frame after Cut-1.
 * Proves 100% deterministically that every path reached its exact publication window with zero post-Cut-1 leak. */
static _Noreturn void afs_test_cut1_smp(void) {
    if (ncpu < 2) test_fail("afs_cut1_smp_ncpu", (i64)ncpu);
    unsigned init_s = 0, disp_s = 0;
    int blk_s = -1, files_s = -1;
    w3_boot_core_svcs(&init_s, &blk_s, 0, &files_s, &disp_s);
    unsigned ap_s = w1_spawn_parked(DOM_ALIEN_PIC, (int)init_s);
    u64 disp_va = U_HEAP + 96ull * PG;
    if (sys_mem_cap(disp_s, SYS_MEM_ALLOC_PAGES, disp_va, 1) != 1) test_fail("afs_cut1_smp_alloc", 0);

    static const u8 test_payload[16] = "AFS_CUT1_STEPC!";
    u8 test_cid[32];
    u8 cid_scratch[512];
    if (cap_aosb1_leaf(test_payload, 16, test_cid, 32, cid_scratch, sizeof cid_scratch) != 0)
        test_fail("afs_cut1_smp_cid", 0);

    /* 1. 2-vCPU Cut-1 vs CAP32_OP_TICKET_CREATE (deterministic handshake inside publication window). */
    struct consent_ticket_req req;
    memset(&req, 0, sizeof req);
    req.req_dom_id = DOM_ALIEN_PIC;
    req.owner_dom_id = DOM_FILES;
    req.req_dom_gen = doms[ap_s].dom_gen;
    req.space_id = 2;
    req.obj_id = 1;
    req.obj_ver = 1;
    req.obj_meta_epoch = 1;
    req.sink = 16;
    req.dest_ip = 0x0a2a0001u;
    req.dest_port = 4242u;
    req.proto = 17u;
    req.ev_m_gen = g_ev_m_gen;
    req.presented_egress_epoch = g_live_egress_epoch;
    req.picker_space_epoch = g_space_epoch[2];
    req.expiry_ms = (clock_ns() / 1000000ull) + 3000ull;
    memcpy(req.photo_cid, test_cid, 32);
    if (!dom_copy_to_user(disp_s, disp_va, &req, sizeof req)) test_fail("afs_cut1_smp_copy1", 0);

    unsigned armed0 = 0;
    for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i)
        if (g_consent_tickets[i].state == CTICKET_ARMED) armed0++;

    afs_arm_cut1_handshake(files_s);
    i64 rc_create = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, disp_va, 0);
    int ent1 = __atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
    int clr1 = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
    __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
    unsigned armed1 = 0;
    for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i)
        if (g_consent_tickets[i].state == CTICKET_ARMED) armed1++;
    if (rc_create != AOS_EAGAIN || ent1 != 1 || !clr1 || armed1 != armed0)
        test_fail("afs_cut1_smp_create", (i64)(((-rc_create) << 8) | ((u64)ent1 << 4) | (u64)clr1));

    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut1_smp_respawn1", 0);
    files_s = test_wait_svc_ready(DOM_FILES, 8000);
    if (files_s < 0) test_fail("afs_cut1_smp_ready1", files_s);

    /* 2. 2-vCPU Cut-1 vs CAP32_OP_MINT (deterministic handshake inside publication window). */
    req.picker_space_epoch = g_space_epoch[2];
    req.presented_egress_epoch = g_live_egress_epoch;
    req.ev_m_gen = g_ev_m_gen;
    req.expiry_ms = (clock_ns() / 1000000ull) + 3000ull;
    if (!dom_copy_to_user(disp_s, disp_va, &req, sizeof req)) test_fail("afs_cut1_smp_copy2", 0);
    i64 tid = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, disp_va, 0);
    if (tid <= 0) test_fail("afs_cut1_smp_arm", tid);

    u64 f_va = U_HEAP + 1024ull; /* Files already mapped U_HEAP at startup */
    struct cap32_mint_req mreq;
    memset(&mreq, 0, sizeof mreq);
    mreq.ticket_id = (u64)tid;
    mreq.dst_dom_id = DOM_ALIEN_PIC;
    mreq.dst_dom_gen = doms[ap_s].dom_gen;
    mreq.space_id = 2;
    mreq.obj_id = 1;
    mreq.obj_ver = 1;
    mreq.obj_meta_epoch = 1;
    mreq.expiry_ms = req.expiry_ms;
    mreq.sink = 16;
    mreq.dest_ip = 0x0a2a0001u;
    memcpy(mreq.photo_cid, test_cid, 32);
    if (!dom_copy_to_user((unsigned)files_s, f_va, &mreq, sizeof mreq)) test_fail("afs_cut1_smp_mcopy", 0);

    afs_arm_cut1_handshake(files_s);
    i64 rc_mint = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0);
    int ent2 = __atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
    int clr2 = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
    __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
    int still_armed = 0;
    for (unsigned i = 0; i < CONSENT_TICKET_CAP; ++i)
        if (g_consent_tickets[i].ticket_id == (u64)tid && g_consent_tickets[i].state == CTICKET_ARMED) still_armed = 1;
    if (rc_mint != AOS_EAGAIN || ent2 != 1 || !clr2 || !still_armed)
        test_fail("afs_cut1_smp_mint", (i64)(((-rc_mint) << 8) | ((u64)ent2 << 4) | ((u64)clr2 << 1) | (u64)still_armed));

    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut1_smp_respawn2", 0);
    files_s = test_wait_svc_ready(DOM_FILES, 8000);
    if (files_s < 0) test_fail("afs_cut1_smp_ready2", files_s);

    /* 3. 2-vCPU Cut-1 vs NetBroker Step C consent burn + NET_SLOT_TX_ARMED (deterministic handshake). */
    req.picker_space_epoch = g_space_epoch[2];
    req.presented_egress_epoch = g_live_egress_epoch;
    req.ev_m_gen = g_ev_m_gen;
    req.expiry_ms = (clock_ns() / 1000000ull) + 3000ull;
    if (!dom_copy_to_user(disp_s, disp_va, &req, sizeof req)) test_fail("afs_cut1_smp_copy3", 0);
    i64 tid3 = sys_cap32_op(disp_s, CAP32_OP_TICKET_CREATE, disp_va, 0);
    if (tid3 <= 0) test_fail("afs_cut1_smp_arm3", tid3);
    mreq.ticket_id = (u64)tid3;
    mreq.expiry_ms = req.expiry_ms;
    if (!dom_copy_to_user((unsigned)files_s, f_va, &mreq, sizeof mreq)) test_fail("afs_cut1_smp_mcopy3", 0);
    i64 h_cap32 = sys_cap32_op((unsigned)files_s, CAP32_OP_MINT, f_va, 0);
    if (h_cap32 <= 0) test_fail("afs_cut1_smp_mint3", h_cap32);

    afs_arm_cut1_handshake(files_s);
    int sc_rc = nb_test_consent_stepc_cut1_race(ap_s, (u64)h_cap32, test_payload, test_cid);
    int ent3 = __atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
    int clr3 = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
    __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
    (void)sys_cap32_op(init_s, CAP32_OP_REVOKE, (u64)h_cap32, 0);
    if (sc_rc != 1 || ent3 != 1 || !clr3)
        test_fail("afs_cut1_smp_stepc", (i64)(((u64)(sc_rc & 0xff) << 8) | ((u64)ent3 << 4) | (u64)clr3));

    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut1_smp_respawn3", 0);
    files_s = test_wait_svc_ready(DOM_FILES, 8000);
    if (files_s < 0) test_fail("afs_cut1_smp_ready3", files_s);

    /* 4a. Live Files reply delivery: prove sched_lock is held continuously across gate -> upt_map -> fold with zero
     * unlock/relock gap (identical g_test_sched_lock_seq and held_bits == 7). */
    u64 tx_va = U_HEAP + 102ull * PG;
    static u8 rpg[4096];
    memset(rpg, 0, sizeof rpg);
    struct cap_ipc_env *renv = (struct cap_ipc_env *)rpg;
    renv->magic = CAP_IPC_MAGIC_LE;
    renv->version = 1;
    renv->opcode = OP_FS_LIST;
    renv->src_dom_id = doms[init_s].dom_id;
    renv->src_dom_gen = doms[init_s].dom_gen;
    renv->arg3 = 9954ull;
    p64(rpg + 72, 0, 3ull);
    p64(rpg + 72, 8, 0ull);
    p64(rpg + 72, 16, 0ull);
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sys_mem_cap(init_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) test_fail("afs_cut1_smp_ralloc0", 0);
    if (!dom_copy_to_user(init_s, tx_va, rpg, sizeof rpg)) test_fail("afs_cut1_smp_rcopy0", 0);
    u64 rmsg0 = ((u64)OP_FS_LIST) | (24ull << 32) | ((9954ull & 0x3fffu) << 48);
    u64 send_tok0 = 0;
    i64 sr0 = w1_call_send(init_s, CAP_EP_FILES, rmsg0, tx_va, 0, &send_tok0);
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sr0 != 0) test_fail("afs_cut1_smp_rsend0", sr0);
    u64 wt0 = rdtsc();
    while (g32(doms[init_s].ring32, 4) == g32(doms[init_s].ring32, 0) && rdtsc() - wt0 < 5000ull * tsc_khz) {
        while (capstone_reaper_step()) {
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    if (g32(doms[init_s].ring32, 4) == g32(doms[init_s].ring32, 0)) test_fail("afs_cut1_smp_rwait0", 0);
    afs_wait_slot_idle(files_s);
    g_test_recv_held_bits = 0;
    g_test_recv_seq_gate = 0;
    g_test_recv_seq_map = 1;
    g_test_recv_seq_fold = 2;
    __atomic_store_n(&g_test_recv_ser_slot, files_s, __ATOMIC_RELEASE);
    u64 rdx0 = 0, pva0 = 0, rtok0 = 0;
    i64 rep0 = w1_call_recv(init_s, &rdx0, &pva0, &rtok0);
    if (pva0) (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, pva0, 1);
    int rser_fired = (__atomic_load_n(&g_test_recv_ser_slot, __ATOMIC_ACQUIRE) < 0);
    u64 seq_after = __atomic_load_n(&g_test_sched_lock_seq, __ATOMIC_ACQUIRE);
    int seq_unbroken = (g_test_recv_seq_gate == g_test_recv_seq_map &&
                        g_test_recv_seq_gate == g_test_recv_seq_fold && seq_after > g_test_recv_seq_fold);
    if (((rep0 >> 16) & 0xffffu) != 0 || pva0 == 0 || rtok0 != send_tok0 || !rser_fired ||
        g_test_recv_held_bits != 0x1fu || !seq_unbroken)
        test_fail("afs_cut1_smp_recv_ser",
                  (i64)(((u64)g_test_recv_held_bits << 8) | ((u64)seq_unbroken << 1) | (pva0 ? 1u : 0u)));
    /* Files was kicked onto vCPU 1 while sched_lock was held; confirm its Cut-1 completes right after unlock. */
    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut1_smp_respawn4a", 0);
    files_s = test_wait_svc_ready(DOM_FILES, 8000);
    if (files_s < 0) test_fail("afs_cut1_smp_ready4a", files_s);

    /* 4b. 2-vCPU Cut-1 vs Files reply receive delivery / upt_map (deterministic handshake right before sched_lock). */
    renv->arg3 = 9955ull;
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sys_mem_cap(init_s, SYS_MEM_ALLOC_PAGES, tx_va, 1) != 1) test_fail("afs_cut1_smp_ralloc", 0);
    if (!dom_copy_to_user(init_s, tx_va, rpg, sizeof rpg)) test_fail("afs_cut1_smp_rcopy", 0);
    u64 rmsg = ((u64)OP_FS_LIST) | (24ull << 32) | ((9955ull & 0x3fffu) << 48);
    u64 send_tok = 0;
    i64 sr = w1_call_send(init_s, CAP_EP_FILES, rmsg, tx_va, 0, &send_tok);
    (void)sys_mem_cap(init_s, SYS_MEM_UNMAP, tx_va, 1);
    if (sr != 0) test_fail("afs_cut1_smp_rsend", sr);
    /* Wait until Files has queued its reply into init_s's ring32 (not yet received) and returned to idle. */
    wt0 = rdtsc();
    while (g32(doms[init_s].ring32, 4) == g32(doms[init_s].ring32, 0) && rdtsc() - wt0 < 5000ull * tsc_khz) {
        while (capstone_reaper_step()) {
        }
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    if (g32(doms[init_s].ring32, 4) == g32(doms[init_s].ring32, 0)) test_fail("afs_cut1_smp_rwait", 0);

    afs_arm_cut1_handshake(files_s);
    u64 rdx = 0, pva = 0, rtok = 0;
    i64 rep = w1_call_recv(init_s, &rdx, &pva, &rtok);
    int ent4 = __atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
    int clr4 = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
    __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
    u32 rerr = (u32)((rep >> 16) & 0xffffu);
    u64 routc = (rep >> 33) & 0xfu;
    if (ent4 != 1 || !clr4 || pva != 0 || rtok != send_tok || (u32)(rdx >> 32) != DOM_KERNEL ||
        rerr != CAP_ERR_STALE || routc != OUTCOME_CLEAN_NONE || doms[init_s].move_slots != 0)
        test_fail("afs_cut1_smp_recv", (i64)(((u64)rerr << 16) | ((u64)ent4 << 8) | ((u64)clr4 << 4) | (pva ? 1u : 0u)));

    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut1_smp_respawn4", 0);
    files_s = test_wait_svc_ready(DOM_FILES, 8000);
    if (files_s < 0) test_fail("afs_cut1_smp_ready4", files_s);

    /* 5. 2-vCPU Cut-1 vs NIC TX posting (NET_OP_TX_IDX) from a live unhalted store: handshake fires right before
     * sched_lock around the final halt check + NIC TX posting -> AOS_ESTALE with zero NIC TX descriptors posted. */
    if (!capstone_afs_store_open()) test_fail("afs_cut1_smp_tx_open", 0);
    afs_arm_cut1_handshake(files_s);
    int tx_rc = nb_test_consent_tx_cut1_check();
    int ent5 = __atomic_load_n(&g_test_afs_cut1_entered, __ATOMIC_ACQUIRE);
    int clr5 = (__atomic_load_n(&g_test_afs_cut1_pause, __ATOMIC_ACQUIRE) == 0);
    __atomic_store_n(&g_test_afs_cut1_pause, 0, __ATOMIC_RELEASE);
    if (tx_rc != 1 || ent5 != 1 || !clr5)
        test_fail("afs_cut1_smp_tx_post", (i64)(((u64)(tx_rc & 0xff) << 8) | ((u64)ent5 << 4) | (u64)clr5));

    afs_wait_files_dead();
    if (spawn_from_snapshot(DOM_FILES, (int)init_s) < 0) test_fail("afs_cut1_smp_respawn5", 0);
    files_s = test_wait_svc_ready(DOM_FILES, 8000);
    if (files_s < 0) test_fail("afs_cut1_smp_ready5", files_s);

    test_stop_smp_timer();
    print("CAPSTONE_AFS_CUT1_SMP_OK create=1 mint=1 step_c=1 recv=1 tx_post=1");
    kv("ncpu", ncpu);
    print("\n");
    poweroff(0);
}

static _Noreturn void capstone_run_afs_test(u64 mode) {
    if (mode == 193) afs_test_ops();
    if (mode == 194) afs_test_cut();
    if (mode == 195) afs_test_compact();
    if (mode == 196) afs_test_reboot();
    if (mode == 197) afs_test_sector();
    if (mode == 198) afs_test_sector2();
    if (mode == 199) afs_test_auth();
    if (mode == 200) afs_test_picker();
    if (mode == 208) afs_test_pcut(7, 0xffu);
    if (mode == 209) afs_test_pcut(10, 0x0fu);
    if (mode == 210) afs_test_pcut_rec();
    if (mode == 211) afs_test_pcut_verify();
    if (mode == 212) afs_test_cut1_smp();
    test_fail("unknown_afs_mode", (i64)mode);
}
