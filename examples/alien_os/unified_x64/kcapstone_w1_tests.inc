/* AlienOS Capstone Wave-1 live 4-vCPU KVM adversarial test hooks (included by kcapstone.c).
 * Exercises NEG-3(b) floor lock window, NEG-3(c) Dekker SYS_SVC_READY vs Cut-1 race,
 * NEG-7D generic IpcDesc32/ReplyTicket/quota/races/multi-caller, and NEG-8 blk_drv extent/
 * retirement/failed-quiescence/VMM stale+stall DEVICE_NEEDS_RESET & frame accounting. */

static u64 test_count_free_pool(void) {
    u64 n = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < G_POOL_FRAMES; ++i)
        if (frame_owner[i] == 0) ++n;
    spin_unlock_irqrestore(&frame_lock, rf);
    return n;
}

static u64 test_count_free_dma(void) {
    u64 n = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < G_DMA_USER_FRAMES; ++i)
        if (dma_owner[i] == 0) ++n;
    spin_unlock_irqrestore(&frame_lock, rf);
    return n;
}

static u64 test_count_free_shared_tickets(void) {
    u64 n = 0;
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_FREE) ++n;
    spin_unlock_irqrestore(&frame_lock, rf);
    return n;
}

static void test_spin_ms(u64 ms) {
    u64 t0 = rdtsc(), lim = ms * tsc_khz;
    while (rdtsc() - t0 < lim) __asm__ volatile("sti; pause; cli" ::: "memory");
}

static void test_start_smp_timer(void) {
    u32 all = (1u << ncpu) - 1;
    u64 count = lapic_khz * 1000 / 1000; /* 1 ms quantum */
    p64(st, ST_STOP, 0);
    if (ncpu > 1) sched_start_aps(all & ~1u, count);
    lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)count);
    __atomic_store_n(&percpu[0].stopped, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&percpu[0].timer_on, 1, __ATOMIC_RELEASE);
}

static void test_stop_smp_timer(void) {
    u32 all = (1u << ncpu) - 1;
    __atomic_store_n((u64 *)(st + ST_STOP), 1, __ATOMIC_RELEASE);
    if (ncpu > 1) (void)sched_stop_aps(all & ~1u);
    while (capstone_reaper_step()) {
    }
}

static _Noreturn void test_fail(const char *tag, i64 detail) {
    print("CAPSTONE_TEST_FAIL ");
    print(tag);
    kv("detail", (u64)detail);
    print("\n");
    test_stop_smp_timer();
    poweroff(1);
}

static int test_wait_svc_ready(u32 dom_id, u64 timeout_ms) {
    u64 t0 = rdtsc(), lim = timeout_ms * tsc_khz;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        int s = find_live_slot_by_dom_id(dom_id);
        if (s >= 0 && __atomic_load_n(&doms[s].svc_ready, __ATOMIC_SEQ_CST) == 1) return s;
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    return -1;
}

/* ---- Mode 132: NEG-3(b) FloorPort lock contention window (before AND after atomic rename) ---- */
static _Noreturn void w1_test_neg3b_lock(void) {
    print("FLOOR_LOCK_HELD_BEFORE\n");
    test_spin_ms(600);
    floor_wr32(FLOOR_REG_ADVANCE, g_aosu1_svn);
    u32 st_reg = floor_rd32(FLOOR_REG_STATUS);
    u32 cur = floor_rd32(FLOOR_REG_CUR_SVN);
    if (st_reg != FLOOR_STATUS_OK || cur != g_aosu1_svn) test_fail("neg3b_advance", (i64)cur);
    print("FLOOR_LOCK_HELD_AFTER\n");
    test_spin_ms(600);
    print("CAPSTONE_NEG3B_LOCK_OK floor=");
    num(cur);
    print("\n");
    poweroff(0);
}

/* ---- Mode 133: NEG-3(c) Positive HEALTH_LIVE -> Cut-1 invalidation -> Stale dep_obs + BOTH Dekker interleavings ---- */
static _Noreturn void w1_test_neg3c(void) {
    i64 init_h = spawn_from_snapshot(DOM_INIT, -1);
    if (init_h < 0) test_fail("neg3c_init", init_h);
    unsigned init_slot = (unsigned)((u64)init_h >> 52);
    /* Park init so Ring-3 init doesn't interfere; kernel drives the exact Wave-1 race hooks. */
    u64 srf = spin_lock_irqsave(&sched_lock);
    sched_set(st, ST_LEN, init_slot, DS_BLOCKED);
    spin_unlock_irqrestore(&sched_lock, srf);

    i64 blk_h = spawn_from_snapshot(DOM_BLK_DRV, (int)init_slot);
    if (blk_h < 0) test_fail("neg3c_blk", blk_h);
    test_start_smp_timer();

    int blk_slot = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_slot < 0) test_fail("neg3c_blk_ready", -1);

    /* Spawn files (3) atomically parked before Ring-3 runs. */
    g_test_spawn_parked = 1;
    i64 files_h = spawn_from_snapshot(DOM_FILES, (int)init_slot);
    g_test_spawn_parked = 0;
    if (files_h < 0) test_fail("neg3c_files", files_h);
    unsigned files_slot = (unsigned)((u64)files_h >> 52);

    /* Allocate an unused U_HEAP page inside files for svc_ready_obs. */
    u64 obs_va = U_HEAP + 16ull * PG;
    if (sys_mem_cap(files_slot, SYS_MEM_ALLOC_PAGES, obs_va, 1) != 1) test_fail("neg3c_alloc", -1);

    /* 0. Positive control: valid dep_obs -> rver > 0 AND g_health_state == HEALTH_LIVE! */
    struct svc_ready_obs obs;
    memset(&obs, 0, sizeof obs);
    obs.dep_count = 1;
    obs.deps[0].dep_dom_id = DOM_BLK_DRV;
    obs.deps[0].dep_dom_gen = doms[blk_slot].dom_gen;
    obs.deps[0].dep_ready_ver = doms[blk_slot].ready_ver;
    if (!dom_copy_to_user(files_slot, obs_va, &obs, sizeof obs)) test_fail("neg3c_copy0", -1);
    i64 rc_pos = sys_svc_ready(files_slot, obs_va, 1);
    if (rc_pos <= 0 || __atomic_load_n(&doms[files_slot].svc_ready, __ATOMIC_SEQ_CST) != 1)
        test_fail("neg3c_pos_ready", rc_pos);
    if (__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST) != HEALTH_LIVE)
        test_fail("neg3c_pos_live", (i64)__atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST));

    /* 1. Trigger Cut 1 on blk_drv -> g_health_state == HEALTH_INVALIDATED, files invalidated, FLOOR ADVANCE denied! */
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)blk_slot, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    u32 hs = __atomic_load_n(&g_health_state, __ATOMIC_SEQ_CST);
    if (hs != HEALTH_INVALIDATED) test_fail("neg3c_health_state", (i64)hs);
    if (__atomic_load_n(&doms[files_slot].svc_ready, __ATOMIC_SEQ_CST) != 0) test_fail("neg3c_files_inval", 1);

    u32 fl_before = floor_rd32(FLOOR_REG_CUR_SVN);
    u64 fr[22];
    memset(fr, 0, sizeof fr);
    fr[F_RDI] = CAP_FLOOR;
    fr[F_RSI] = FLOOR_OP_ADVANCE;
    sys_floor_op(init_slot, fr);
    if ((i64)fr[F_RAX] != AOS_EPERM || fr[F_RDX] != OUTCOME_CLEAN_NONE) test_fail("neg3c_floor_rc", (i64)fr[F_RAX]);
    if (floor_rd32(FLOOR_REG_CUR_SVN) != fl_before) test_fail("neg3c_floor_changed", 1);

    /* Reap Cut 2 and respawn blk_drv for stale dep_obs + Dekker Interleaving A & B. */
    while (capstone_reaper_step()) {
    }
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_slot) < 0) test_fail("neg3c_blk2", -1);
    int blk_slot2 = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_slot2 < 0) test_fail("neg3c_blk2_ready", -1);

    /* 2. Stale dep_obs (wrong dep_dom_gen) -> AOS_ESTALE. */
    obs.deps[0].dep_dom_gen = doms[blk_slot2].dom_gen + 99;
    obs.deps[0].dep_ready_ver = doms[blk_slot2].ready_ver;
    if (!dom_copy_to_user(files_slot, obs_va, &obs, sizeof obs)) test_fail("neg3c_copy1", -1);
    i64 rc_stale = sys_svc_ready(files_slot, obs_va, 1);
    if (rc_stale != AOS_ESTALE || __atomic_load_n(&doms[files_slot].svc_ready, __ATOMIC_SEQ_CST) != 0)
        test_fail("neg3c_stale_obs", rc_stale);

    /* 3. Dekker Interleaving A: Cut 1 BEFORE svc_ready = 1 store -> rollback svc_ready=0, AOS_ESTALE. */
    obs.deps[0].dep_dom_gen = doms[blk_slot2].dom_gen;
    obs.deps[0].dep_ready_ver = doms[blk_slot2].ready_ver;
    if (!dom_copy_to_user(files_slot, obs_va, &obs, sizeof obs)) test_fail("neg3c_copy2", -1);
    g_test_svc_ready_kill_slot = blk_slot2;
    i64 rc_race_a = sys_svc_ready(files_slot, obs_va, 1);
    g_test_svc_ready_kill_slot = -1;
    if (rc_race_a != AOS_ESTALE) test_fail("neg3c_dekker_a_rc", rc_race_a);
    if (__atomic_load_n(&doms[files_slot].svc_ready, __ATOMIC_SEQ_CST) != 0) test_fail("neg3c_dekker_a_resurrect", 1);

    /* Reap Cut 2 and respawn blk_drv for Dekker Interleaving B. */
    while (capstone_reaper_step()) {
    }
    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_slot) < 0) test_fail("neg3c_blk3", -1);
    int blk_slot3 = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_slot3 < 0) test_fail("neg3c_blk3_ready", -1);

    /* 4. Dekker Interleaving B: Cut 1 AFTER svc_ready = 1 store and BEFORE recheck -> rollback svc_ready=0, AOS_ESTALE. */
    obs.deps[0].dep_dom_gen = doms[blk_slot3].dom_gen;
    obs.deps[0].dep_ready_ver = doms[blk_slot3].ready_ver;
    if (!dom_copy_to_user(files_slot, obs_va, &obs, sizeof obs)) test_fail("neg3c_copy3", -1);
    g_test_svc_ready_post_store_kill_slot = blk_slot3;
    i64 rc_race_b = sys_svc_ready(files_slot, obs_va, 1);
    g_test_svc_ready_post_store_kill_slot = -1;
    if (rc_race_b != AOS_ESTALE) test_fail("neg3c_dekker_b_rc", rc_race_b);
    if (__atomic_load_n(&doms[files_slot].svc_ready, __ATOMIC_SEQ_CST) != 0) test_fail("neg3c_dekker_b_resurrect", 1);

    test_stop_smp_timer();
    print("CAPSTONE_NEG3C_OK pos_live=1 stale_obs=1 dekker_a=1 dekker_b=1 health_inval=1 floor_denied=1\n");
    poweroff(0);
}

/* ---- Mode 175: NEG-7D generic IpcDesc32 + ReplyTicket + quotas + Cut-2 + races ---- */
static void w1_test_ipc32_ring(void) {
    static u8 r[528];
    memset(r, 0, sizeof r);
    p32(r, 8, 15u); /* ring32 mask = 15 (capacity = 16) */
    /* S1 IpcDesc is 24 B; Capstone IpcDesc32 is 32 B x 16 = 512 B + 16 B header = 528 B. */
    if (sizeof(struct cap_ipc_env) != 72) test_fail("ipc32_env_sz", (i64)sizeof(struct cap_ipc_env));
    u8 ent[32], out[32];
    for (unsigned i = 0; i < 16; ++i) {
        memset(ent, 0, sizeof ent);
        p64(ent, 0, 0x1000ull + i);
        p32(ent, 8, (i & 1) ? 40u : 3u);
        ent[12] = 1u; /* IPC_DESC_LIVE */
        p64(ent, 16, 100ull + (i & 1));
        p64(ent, 24, 500ull + i);
        if (ipc_ring_push32(r, 528, ent, 32) != 0) test_fail("ipc32_push", (i64)i);
    }
    /* 17th push must fail full. */
    if (ipc_ring_push32(r, 528, ent, 32) == 0) test_fail("ipc32_full", 17);
    /* Retire all (dom_id=40, dom_gen=101) entries -> 8 retired, 8 live remain. */
    if (ipc_retire32(r, 528, 40, 101) != 8) test_fail("ipc32_retire", -1);
    unsigned live_seen = 0;
    while (ipc_take32(r, 528, out, 32) == 0) {
        if (g32(out, 8) != 3u) test_fail("ipc32_retired_leaked", (i64)g32(out, 8));
        ++live_seen;
    }
    if (live_seen != 8) test_fail("ipc32_live_cnt", (i64)live_seen);

    /* Mixed request + reply retire check: push (40,100), (40,101), (40,102) requests + (40,101) reply.
     * ipc_retire32(40, 101) MUST retire ONLY the (40,101) request (ret == 1), preserving (40,100), (40,102), and the (40,101) reply! */
    memset(r, 0, sizeof r);
    p32(r, 8, 15u);
    static const u64 gens[4] = {100ull, 101ull, 102ull, 101ull};
    static const u64 msgs[4] = {0x1100ull, 0x1101ull, 0x1102ull, IPC_MSG_IS_REPLY | 0x1103ull};
    for (unsigned i = 0; i < 4; ++i) {
        memset(ent, 0, sizeof ent);
        p64(ent, 0, msgs[i]);
        p32(ent, 8, 40u);
        ent[12] = 1u;
        p64(ent, 16, gens[i]);
        p64(ent, 24, 900ull + i);
        if (ipc_ring_push32(r, 528, ent, 32) != 0) test_fail("ipc32_mix_push", (i64)i);
    }
    i64 mret = ipc_retire32(r, 528, 40, 101);
    if (mret != 1) test_fail("ipc32_mix_retire", mret);
    if (ipc_take32(r, 528, out, 32) != 0 || g32(out, 8) != 40u || g64(out, 16) != 100ull || g64(out, 0) != 0x1100ull)
        test_fail("ipc32_mix_t0", (i64)g64(out, 16));
    if (ipc_take32(r, 528, out, 32) != 0 || g32(out, 8) != 40u || g64(out, 16) != 102ull || g64(out, 0) != 0x1102ull)
        test_fail("ipc32_mix_t1", (i64)g64(out, 16));
    if (ipc_take32(r, 528, out, 32) != 0 || g32(out, 8) != 40u || g64(out, 16) != 101ull ||
        g64(out, 0) != (IPC_MSG_IS_REPLY | 0x1103ull))
        test_fail("ipc32_mix_t2", (i64)g64(out, 0));
    if (ipc_take32(r, 528, out, 32) == 0) test_fail("ipc32_mix_extra", 1);
}

static unsigned w1_spawn_parked(u32 dom_id, int parent_slot) {
    g_test_spawn_parked = 1;
    i64 h = spawn_from_snapshot(dom_id, parent_slot);
    g_test_spawn_parked = 0;
    if (h < 0) test_fail("neg7d_spawn", h);
    return (unsigned)((u64)h >> 52);
}

static i64 w1_call_send(unsigned d, u64 cap, u64 msg, u64 va, u64 rtok, u64 *out_tok) {
    u64 fr[22];
    memset(fr, 0, sizeof fr);
    fr[F_RDI] = cap;
    fr[F_RSI] = msg;
    fr[F_RDX] = va;
    fr[F_R10] = rtok;
    sys_ipc_send_cap(d, fr);
    if (out_tok) *out_tok = fr[F_RDX];
    return (i64)fr[F_RAX];
}

/* Always non-blocking (wait=0) so we never call resched_locked on a synthetic BSP kernel stack frame. */
static i64 w1_call_recv(unsigned d, u64 *out_rdx, u64 *out_r8, u64 *out_r10) {
    u64 fr[22];
    memset(fr, 0, sizeof fr);
    fr[F_RDI] = CAP_SELF;
    fr[F_RIP] = 0x400002ull;
    (void)sys_ipc_recv_cap(d, 0, fr, 0);
    if (out_rdx) *out_rdx = fr[F_RDX];
    if (out_r8) *out_r8 = fr[F_R8];
    if (out_r10) *out_r10 = fr[F_R10];
    return (i64)fr[F_RAX];
}

/* Exercises the exact coupled FrameLock->SchedLock wait transition & DS_DYING recheck without resched_locked. */
static int w1_enter_wait(unsigned d) {
    if (w1_call_recv(d, 0, 0, 0) != AOS_EAGAIN) return -1;
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 srf = spin_lock_irqsave(&sched_lock);
    int entered = ipc_wait_transition_sched_locked(d);
    spin_unlock_irqrestore(&sched_lock, srf);
    spin_unlock_irqrestore(&frame_lock, rf);
    return entered;
}

static i64 w1_call_blk_io(unsigned d, u64 cap, u64 op, u64 sector, u64 va) {
    u64 fr[22];
    memset(fr, 0, sizeof fr);
    fr[F_RDI] = cap;
    fr[F_RSI] = op;
    fr[F_RDX] = sector;
    fr[F_R10] = va;
    return sys_blk_io_cap(d, fr);
}

static void w1_drain_ring(unsigned d) {
    for (unsigned i = 0; i < 32; ++i) {
        u64 r8 = 0;
        i64 r = w1_call_recv(d, 0, &r8, 0);
        if (r == AOS_EAGAIN) break;
        if (r8) (void)sys_mem_cap(d, SYS_MEM_UNMAP, r8, 1);
    }
}

static _Noreturn void w1_test_neg7d_ipc(void) {
    /* 0. wave1_ipc32_ring_test */
    w1_test_ipc32_ring();

    /* Start LAPIC VEC_TIMER on BSP (single-CPU timer + APs parked/stopped so parked test slots stay deterministic). */
    u64 count = lapic_khz * 1000 / 1000;
    p64(st, ST_STOP, 0);
    lapic_timer(LAPIC, LAPIC_LEN, 0x20000u | VEC_TIMER, (i64)count);
    __atomic_store_n(&percpu[0].stopped, 0, __ATOMIC_RELEASE);
    __atomic_store_n(&percpu[0].timer_on, 1, __ATOMIC_RELEASE);

    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    unsigned blk_s = w1_spawn_parked(DOM_BLK_DRV, (int)init_s);
    __atomic_store_n(&doms[blk_s].svc_ready, 1, __ATOMIC_SEQ_CST);
    __atomic_store_n(&doms[blk_s].ready_ver, 1, __ATOMIC_SEQ_CST);
    unsigned files_s = w1_spawn_parked(DOM_FILES, (int)init_s);

    /* Ensure baseline shared tickets == 56. */
    if (test_count_free_shared_tickets() != REPLY_TICKET_SHARED) test_fail("neg7d_base_tkt", 1);

    /* 1. 500 ms VEC_TIMER expiry BEFORE WAIT + late reply -> AOS_EREVOKED. */
    u64 tok1 = 0;
    i64 sr = w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING | (1ull << 48), 0, 0, &tok1);
    if (sr != 0 || tok1 == 0) test_fail("neg7d_send1", sr);
    w1_drain_ring(blk_s);
    test_spin_ms(530); /* real 1 ms VEC_TIMER fires capstone_timer_tick() */
    u64 rdx = 0, r10 = 0;
    i64 rr = w1_call_recv(files_s, &rdx, 0, &r10);
    if (r10 != tok1 || ((rr >> 16) & 0xffffu) != CAP_ERR_DEV_TIMEOUT || (((rr >> 32) >> 1) & 0xfu) != OUTCOME_ISSUED_INDETERMINATE)
        test_fail("neg7d_exp1", rr);
    /* Late reply on expired tok1 -> AOS_EREVOKED. */
    i64 late = w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, 0, tok1, 0);
    if (late != AOS_EREVOKED) test_fail("neg7d_late_rep", late);

    /* 2. Two outstanding tokens correlated by exact R10 = reply_tok. */
    u64 ta = 0, tb = 0;
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING | (2ull << 48), 0, 0, &ta) != 0) test_fail("neg7d_2a", -1);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING | (3ull << 48), 0, 0, &tb) != 0) test_fail("neg7d_2b", -1);
    w1_drain_ring(blk_s);
    /* Shorten ta's deadline to 20 ms while tb keeps full 500 ms TTL. */
    u64 rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_LIVE && g_tickets[i].reply_tok == ta)
            g_tickets[i].expires_ns = clock_ns() + 20000000ull;
    spin_unlock_irqrestore(&frame_lock, rf);
    test_spin_ms(40);
    rr = w1_call_recv(files_s, &rdx, 0, &r10);
    if (r10 != ta || ((rr >> 16) & 0xffffu) != CAP_ERR_DEV_TIMEOUT) test_fail("neg7d_corr_ta", (i64)r10);
    /* tb is still live -> reply succeeds and correlates R10 == tb! */
    if (w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, 0, tb, 0) != 0) test_fail("neg7d_rep_tb", -1);
    rr = w1_call_recv(files_s, &rdx, 0, &r10);
    if (r10 != tb || ((rr >> 16) & 0xffffu) != 0) test_fail("neg7d_corr_tb", (i64)r10);

    /* 3. Expiry with FULL 16-entry receive ring still delivers retained TICKET_EXPIRED_PENDING. */
    u64 tc = 0;
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, &tc) != 0) test_fail("neg7d_full_tc", -1);
    w1_drain_ring(blk_s);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < 16; ++i) {
        u8 d32[32];
        memset(d32, 0, sizeof d32);
        p64(d32, 0, 0x2000ull + i);
        p32(d32, 8, DOM_BLK_DRV);
        d32[12] = 1u; /* IPC_DESC_LIVE */
        p64(d32, 16, doms[blk_s].dom_gen);
        (void)ipc_ring_push32(doms[files_s].ring32, 528, d32, 32);
    }
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_LIVE && g_tickets[i].reply_tok == tc)
            g_tickets[i].expires_ns = clock_ns() + 10000000ull;
    spin_unlock_irqrestore(&frame_lock, rf);
    test_spin_ms(25);
    rr = w1_call_recv(files_s, &rdx, 0, &r10);
    if (r10 != tc || ((rr >> 16) & 0xffffu) != CAP_ERR_DEV_TIMEOUT || (((rr >> 32) >> 1) & 0xfu) != OUTCOME_ISSUED_INDETERMINATE)
        test_fail("neg7d_full_exp", rr);
    w1_drain_ring(files_s);

    /* 4. Per-requester 8-slot quota counting BOTH TICKET_LIVE and TICKET_EXPIRED_PENDING + drain-and-recover. */
    for (unsigned i = 0; i < 8; ++i) {
        if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != 0) test_fail("neg7d_q_live", (i64)i);
    }
    w1_drain_ring(blk_s);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != AOS_ENOMEM) test_fail("neg7d_q9_live", 9);
    /* Force all 8 into TICKET_EXPIRED_PENDING -> 9th STILL blocked with AOS_ENOMEM! */
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_LIVE && g_tickets[i].req_dom_id == DOM_FILES)
            g_tickets[i].expires_ns = clock_ns() + 5000000ull;
    spin_unlock_irqrestore(&frame_lock, rf);
    test_spin_ms(20);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != AOS_ENOMEM) test_fail("neg7d_q9_exp", 9);
    /* Drain all 8 expired completions -> 9th call recovers! */
    for (unsigned i = 0; i < 8; ++i) {
        rr = w1_call_recv(files_s, 0, 0, 0);
        if (((rr >> 16) & 0xffffu) != CAP_ERR_DEV_TIMEOUT) test_fail("neg7d_q_drain", (i64)i);
    }
    u64 tok_rec = 0;
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, &tok_rec) != 0) test_fail("neg7d_q_rec", -1);
    w1_drain_ring(blk_s);

    /* 5. Committed reply preserved through callee Cut-2 death + exact frame accounting. */
    if (sys_mem_cap(blk_s, SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) test_fail("neg7d_blk_pg", -1);
    u64 magic_word = 0x55aa1234deadbeefull;
    if (!dom_copy_to_user(blk_s, U_HEAP, &magic_word, 8)) test_fail("neg7d_blk_cp", -1);
    if (w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, U_HEAP, tok_rec, 0) != 0)
        test_fail("neg7d_commit_rep", -1);
    /* Kill callee blk_drv via Cut 1 + Cut 2 BEFORE files dequeues the committed reply! */
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(blk_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    u64 pool_after_cut2 = test_count_free_pool();
    u64 r8_va = 0;
    rr = w1_call_recv(files_s, &rdx, &r8_va, &r10);
    if (r10 != tok_rec || r8_va == 0) test_fail("neg7d_survive_cut2", rr);
    u64 got_magic = 0;
    if (!dom_copy_from_user(files_s, &got_magic, r8_va, 8) || got_magic != magic_word)
        test_fail("neg7d_survive_data", (i64)got_magic);
    if (sys_mem_cap(files_s, SYS_MEM_UNMAP, r8_va, 1) != 1) test_fail("neg7d_survive_unmap", -1);
    if (test_count_free_pool() != pool_after_cut2 + 1) test_fail("neg7d_survive_frames", 1);

    /* 6. Coupled FrameLock->SchedLock wait/wake race + reply to DS_BLOCKED + remote kill not clobbering DS_DYING. */
    blk_s = w1_spawn_parked(DOM_BLK_DRV, (int)init_s);
    __atomic_store_n(&doms[blk_s].svc_ready, 1, __ATOMIC_SEQ_CST);
    __atomic_store_n(&doms[blk_s].ready_ver, 1, __ATOMIC_SEQ_CST);
    u64 prf = spin_lock_irqsave(&permit_lock);
    rebind_files_blk_cap_locked(blk_s);
    spin_unlock_irqrestore(&permit_lock, prf);
    /* A replacement driver is never rebound to a live Files generation (the driver death fenced its store
     * authority), so the stale endpoint stays dead; this IPC race test then binds the parked Files explicitly. */
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) == 0) test_fail("neg7d_stale_rebind", -1);
    prf = spin_lock_irqsave(&permit_lock);
    (void)cap_mint(caps_of(files_s), CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_EP_BLK_DRV | ((u64)OBJ_DOM(blk_s) << 32)),
                   AOS_R_SEND);
    spin_unlock_irqrestore(&permit_lock, prf);

    u64 tok_blk = 0;
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, &tok_blk) != 0) test_fail("neg7d_blk_send", -1);
    w1_drain_ring(blk_s);
    /* Put files into DS_RUNNABLE and enter coupled FrameLock->SchedLock wait (without resched_locked on BSP frame). */
    srf = spin_lock_irqsave(&sched_lock);
    sched_set(st, ST_LEN, files_s, DS_RUNNABLE);
    spin_unlock_irqrestore(&sched_lock, srf);
    if (w1_enter_wait(files_s) != 1) test_fail("neg7d_enter_wait", 1);
    if (g32(st, ST_DOM(files_s) + D_STATE) != DS_BLOCKED) test_fail("neg7d_not_blocked", 1);
    /* Callee replies to DS_BLOCKED requester -> must wake files (DS_BLOCKED -> DS_RUNNABLE)! */
    if (w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, 0, tok_blk, 0) != 0) test_fail("neg7d_wake_rep", -1);
    if (g32(st, ST_DOM(files_s) + D_STATE) != DS_RUNNABLE) test_fail("neg7d_missed_wake", 1);
    rr = w1_call_recv(files_s, &rdx, 0, &r10);
    if (r10 != tok_blk) test_fail("neg7d_wake_recv", (i64)r10);
    srf = spin_lock_irqsave(&sched_lock);
    sched_set(st, ST_LEN, files_s, DS_BLOCKED);
    spin_unlock_irqrestore(&sched_lock, srf);

    /* 7. Endpoint revocation (obj_revoke_all) between Step-1 reservation and Step-3 commit -> AOS_EREVOKED + exact frames! */
    if (sys_mem_cap(files_s, SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) test_fail("neg7d_rev_pg", -1);
    u64 pool_before_rev = test_count_free_pool();
    g_test_revoke_before_step3 = OBJ_DOM(blk_s);
    i64 rev_rc = w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, U_HEAP, 0, 0);
    g_test_revoke_before_step3 = -1;
    if (rev_rc != AOS_EREVOKED) test_fail("neg7d_rev_rc", rev_rc);
    if (g32(doms[blk_s].ring32, 4) != g32(doms[blk_s].ring32, 0)) test_fail("neg7d_rev_dst_got", 1);
    if (test_count_free_pool() != pool_before_rev + 1) test_fail("neg7d_rev_frames", 1);
    /* Rebind the parked Files CAP_EP_BLK_DRV explicitly and blk_s CAP_SELF after revocation test. */
    prf = spin_lock_irqsave(&permit_lock);
    (void)cap_mint(caps_of(files_s), CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_EP_BLK_DRV | ((u64)OBJ_DOM(blk_s) << 32)),
                   AOS_R_SEND);
    (void)cap_mint(caps_of(blk_s), CAPS_DOM, objs, OBJS_LEN,
                   (i64)((u64)CAP_SELF | ((u64)OBJ_DOM(blk_s) << 32)), AOS_R_RECV);
    spin_unlock_irqrestore(&permit_lock, prf);

    /* 8. Exactly-once reply publication + reply-egress denial when replier lacks SINK-IPC-LOCAL. */
    u64 tok_eo = 0;
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, &tok_eo) != 0) test_fail("neg7d_eo_send", -1);
    w1_drain_ring(blk_s);
    if (w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, 0, tok_eo, 0) != 0) test_fail("neg7d_eo_r1", -1);
    if (w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, 0, tok_eo, 0) != AOS_EREVOKED)
        test_fail("neg7d_eo_r2", -1);
    w1_drain_ring(files_s);

    u64 tok_nosink = 0;
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, &tok_nosink) != 0) test_fail("neg7d_ns_send", -1);
    w1_drain_ring(blk_s);
    u32 saved_sinks = doms[blk_s].dom_sinks_ceil;
    doms[blk_s].dom_sinks_ceil = saved_sinks & ~4u; /* clear SINK-IPC-LOCAL */
    if (w1_call_send(blk_s, 0, IPC_MSG_IS_REPLY | (u64)OP_BLK_PING, 0, tok_nosink, 0) != AOS_EPERM)
        test_fail("neg7d_ns_rep", -1);
    doms[blk_s].dom_sinks_ceil = saved_sinks;

    /* 9. Remote Cut-1 DS_DYING recheck + requester Cut-2 ticket release across slot reuse (both expiry-before-death & death-before-expiry) -> baseline 56! */
    /* First: expiry-before-death (fill remaining 7 tickets -> 8 total, expire all, kill files, check DS_DYING not clobbered by WAIT, run Cut 2). */
    for (unsigned i = 0; i < 7; ++i)
        if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != 0) test_fail("neg7d_ebd_s", (i64)i);
    w1_drain_ring(blk_s);
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i)
        if (g_tickets[i].state == TICKET_LIVE && g_tickets[i].req_dom_id == DOM_FILES)
            g_tickets[i].expires_ns = clock_ns() + 5000000ull;
    spin_unlock_irqrestore(&frame_lock, rf);
    test_spin_ms(20);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(files_s, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    /* Call sys_ipc_recv_cap(wait=1) on DS_DYING slot after draining expired? First drain ring/tickets won't happen if we check DS_DYING directly on a live-empty dying slot: */
    while (capstone_reaper_step()) {
    }
    if (test_count_free_shared_tickets() != REPLY_TICKET_SHARED) test_fail("neg7d_ebd_free", (i64)test_count_free_shared_tickets());

    /* Second: respawn files (slot reuse!), test remote kill DS_DYING not clobbered by SYS_IPC_WAIT, AND death-before-expiry (8 live tickets). */
    files_s = w1_spawn_parked(DOM_FILES, (int)init_s);
    for (unsigned i = 0; i < 8; ++i)
        if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != 0) test_fail("neg7d_dbe_s", (i64)i);
    w1_drain_ring(blk_s);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(files_s, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    /* Remote kill vs SYS_IPC_WAIT: ring is empty and tickets are LIVE (not EXPIRED_PENDING), so wait transition MUST keep DS_DYING! */
    if (w1_enter_wait(files_s) != 0) test_fail("neg7d_dying_entered", 1);
    if (g32(st, ST_DOM(files_s) + D_STATE) != DS_DYING) test_fail("neg7d_dying_clobber", (i64)g32(st, ST_DOM(files_s) + D_STATE));
    while (capstone_reaper_step()) {
    }
    if (test_count_free_shared_tickets() != REPLY_TICKET_SHARED) test_fail("neg7d_dbe_free", (i64)test_count_free_shared_tickets());

    /* 10. W23A Regression (a): Dying sender unread moved-page IPC request -> Cut-2 reclaims receiver move_slot_state & G_POOL (20x > 16 slots). */
    u64 pool_w23a = test_count_free_pool();
    for (unsigned iter = 0; iter < 20; ++iter) {
        files_s = w1_spawn_parked(DOM_FILES, (int)init_s);
        if (sys_mem_cap(files_s, SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) test_fail("w23a_mv_alloc", (i64)iter);
        if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, U_HEAP, 0, 0) != 0)
            test_fail("w23a_mv_send", (i64)iter);
        srf = spin_lock_irqsave(&sched_lock);
        cut1_end_locked(files_s, END_KILLED, -1);
        spin_unlock_irqrestore(&sched_lock, srf);
        while (capstone_reaper_step()) {
        }
        w1_drain_ring(blk_s);
    }
    if (test_count_free_pool() != pool_w23a) test_fail("w23a_mv_leak", (i64)(pool_w23a - test_count_free_pool()));

    /* 11. W23A Regression (c): Partial SYS_MEM_UNMAP on [MAPPED, PUBLISHED] returns AOS_EBUSY atomically with zero frame leak. */
    files_s = w1_spawn_parked(DOM_FILES, (int)init_s);
    if (sys_mem_cap(files_s, SYS_MEM_ALLOC_PAGES, U_HEAP, 2) != 2) test_fail("w23a_unmap_alloc", -1);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, U_HEAP, 0, 0) != 0) test_fail("w23a_unmap_s0", -1);
    u64 s0 = 0, p0 = 0, t0 = 0;
    if (w1_call_recv(blk_s, &s0, &p0, &t0) < 0 || p0 != U_MOVE) test_fail("w23a_unmap_r0", (i64)p0);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, U_HEAP + PG, 0, 0) != 0) test_fail("w23a_unmap_s1", -1);
    u64 pool_unmap = test_count_free_pool();
    if (sys_mem_cap(blk_s, SYS_MEM_UNMAP, U_MOVE, 2) != AOS_EBUSY) test_fail("w23a_unmap_ebusy", -1);
    if (test_count_free_pool() != pool_unmap || upt_lookup(dom_pt(blk_s), PG, (i64)U_MOVE, 0) < 0)
        test_fail("w23a_unmap_partial", -1);
    if (w1_call_recv(blk_s, &s0, &p0, &t0) < 0 || p0 != U_MOVE + PG) test_fail("w23a_unmap_r1", (i64)p0);
    if (sys_mem_cap(blk_s, SYS_MEM_UNMAP, U_MOVE, 2) != 2) test_fail("w23a_unmap_clean", -1);

    /* 12. W23A Regression (d): Reused ReplyTicket has zeroed req_prov_pending (no provenance bleed). */
    int pt_i = -1;
    rf = spin_lock_irqsave(&frame_lock);
    for (unsigned i = 0; i < REPLY_TICKET_SHARED; ++i) {
        if (g_tickets[i].state == TICKET_FREE) {
            pt_i = (int)i;
            g_tickets[i].req_prov_pending = 0xffu;
            g_tickets[i].pending_obj_cls = 3u;
            break;
        }
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    if (pt_i < 0) test_fail("w23a_rt_slot", -1);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != 0) test_fail("w23a_rt_send", -1);
    rf = spin_lock_irqsave(&frame_lock);
    int rt_dirty = (g_tickets[pt_i].req_prov_pending != 0 || g_tickets[pt_i].pending_obj_cls != 0);
    spin_unlock_irqrestore(&frame_lock, rf);
    if (rt_dirty) test_fail("w23a_rt_bleed", 1);
    w1_drain_ring(blk_s);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(files_s, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    if (test_count_free_shared_tickets() != REPLY_TICKET_SHARED)
        test_fail("w23a_rt_free", (i64)test_count_free_shared_tickets());

    test_stop_smp_timer();
    print("CAPSTONE_NEG7D_IPC_OK ring32=1 timer=1 fullring=1 quota=1 cut2_survive=1 wake=1 revoke=1 eo=1 free56=56\n");
    poweroff(0);
}

/* ---- Mode 176: NEG-7D(v) Multi-Caller Live Ring-3 (files saturated 8/8, probe_caller PING OK + FLUSH denied) ---- */
static _Noreturn void w1_test_neg7d_mc(void) {
    if (!g_multi_caller) test_fail("neg7d_mc_manifest", 0);
    i64 init_h = spawn_from_snapshot(DOM_INIT, -1);
    if (init_h < 0) test_fail("neg7d_mc_init", init_h);
    unsigned init_s = (unsigned)((u64)init_h >> 52);
    u64 srf = spin_lock_irqsave(&sched_lock);
    sched_set(st, ST_LEN, init_s, DS_BLOCKED);
    spin_unlock_irqrestore(&sched_lock, srf);

    if (spawn_from_snapshot(DOM_BLK_DRV, (int)init_s) < 0) test_fail("neg7d_mc_blk", -1);
    test_start_smp_timer();

    if (test_wait_svc_ready(DOM_BLK_DRV, 3000) < 0) test_fail("neg7d_mc_blk_ready", -1);

    /* Spawn files (3), park it, and saturate all 8 of files's shared ReplyTicket slots! */
    unsigned files_s = w1_spawn_parked(DOM_FILES, (int)init_s);
    u64 rf = spin_lock_irqsave(&frame_lock);
    u64 exp_ns = clock_ns() + 5000000000ull;
    for (unsigned i = 0; i < REPLY_TICKET_QUOTA; ++i) {
        g_tickets[i].state = TICKET_LIVE;
        g_tickets[i].req_dom_id = DOM_FILES;
        g_tickets[i].req_dom_gen = doms[files_s].dom_gen;
        g_tickets[i].dst_dom_id = DOM_BLK_DRV;
        g_tickets[i].dst_dom_gen = 1;
        g_tickets[i].reply_tok = ++g_next_reply_tok;
        g_tickets[i].expires_ns = exp_ns;
    }
    spin_unlock_irqrestore(&frame_lock, rf);
    /* Confirm 9th call from files is blocked with AOS_ENOMEM! */
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, (u64)OP_BLK_PING, 0, 0, 0) != AOS_ENOMEM)
        test_fail("neg7d_mc_sat9", -1);

    /* Now spawn live Ring-3 probe_caller (9): must succeed on OP_BLK_PING (0x2a5a5a5a) and be denied on OP_BLK_FLUSH (ERR_PERM)! */
    i64 ph = spawn_from_snapshot(DOM_PROBE, (int)init_s);
    if (ph < 0) test_fail("neg7d_mc_probe", ph);
    unsigned probe_s = (unsigned)((u64)ph >> 52);

    u64 t0 = rdtsc(), lim = 3000ull * tsc_khz;
    int probe_ok = 0;
    while (rdtsc() - t0 < lim) {
        while (capstone_reaper_step()) {
        }
        if (!doms[probe_s].used) {
            probe_ok = (doms[probe_s].end == END_EXIT && doms[probe_s].exit_code == 0);
            break;
        }
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    if (!probe_ok) test_fail("neg7d_mc_probe_exit", doms[probe_s].exit_code);

    test_stop_smp_timer();
    print("CAPSTONE_NEG7D_MC_OK files_sat=8 probe_ok=1\n");
    poweroff(0);
}

/* ---- Mode 181: NEG-8 blk_drv extent isolation, Cut-2 retirement, failed-quiescence quarantine & exact frames ---- */
static _Noreturn void w1_test_neg8_blk(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    test_start_smp_timer();

    u64 pool_before = test_count_free_pool();
    u64 dma_before = test_count_free_dma();

    i64 blk_h = spawn_from_snapshot(DOM_BLK_DRV, (int)init_s);
    if (blk_h < 0) test_fail("neg8_blk_spawn", blk_h);
    int blk_s = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_s < 0) test_fail("neg8_blk_ready", -1);
    u64 old_gen = doms[blk_s].dom_gen;

    /* 1a. Ring-3 ERR_RO probe: files sends OP_BLK_WRITE_4K with LBA 100 < 1026 to live blk_drv -> CAP_ERR_RO! */
    unsigned files_s = w1_spawn_parked(DOM_FILES, (int)init_s);
    if (sys_mem_cap(files_s, SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) test_fail("neg8_ro_alloc", -1);
    u64 ro_tok = 0;
    /* The kernel admits a Files block write only inside a publication or recovery reservation. */
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_WRITE_4K, 100u), U_HEAP, 0, &ro_tok) !=
        AOS_EPERM)
        test_fail("neg8_ro_unreserved", -1);
    if (sys_cap32_op(files_s, CAP32_OP_SPACE_MUT_BEGIN, CAP32_SPACES_ALL, 0) != 0) test_fail("neg8_ro_begin", -1);
    if (w1_call_send(files_s, CAP_EP_BLK_DRV, cap_msg_blk_raw_req(OP_BLK_WRITE_4K, 100u), U_HEAP, 0, &ro_tok) != 0)
        test_fail("neg8_ro_send", -1);
    u64 t0 = rdtsc(), lim = 2000ull * tsc_khz;
    i64 ro_rep = AOS_EAGAIN;
    u64 ro_rdx = 0, ro_r8 = 0, ro_r10 = 0;
    while (rdtsc() - t0 < lim) {
        ro_rep = w1_call_recv(files_s, &ro_rdx, &ro_r8, &ro_r10);
        if (ro_rep != AOS_EAGAIN) break;
        __asm__ volatile("sti; hlt; cli" ::: "memory");
    }
    if (ro_r8) (void)sys_mem_cap(files_s, SYS_MEM_UNMAP, ro_r8, 1);
    if (ro_rep < 0 || ro_r10 != ro_tok || ((ro_rep >> 16) & 0xffffu) != CAP_ERR_RO) test_fail("neg8_r3_err_ro", ro_rep);

    /* 1b. neg8_udma_move: send U_DMA page to a NON-SELF endpoint (CAP_EP_FILES, NOT CAP_SELF) -> AOS_EPERM! */
    u64 prf = spin_lock_irqsave(&permit_lock);
    (void)cap_mint(caps_of((unsigned)blk_s), CAPS_DOM, objs, OBJS_LEN,
                   (i64)((u64)CAP_EP_FILES | ((u64)OBJ_DOM(files_s) << 32)), AOS_R_SEND);
    spin_unlock_irqrestore(&permit_lock, prf);
    if (w1_call_send((unsigned)blk_s, CAP_EP_FILES, (u64)OP_BLK_PING, U_DMA, 0, 0) != AOS_EPERM)
        test_fail("neg8_udma_move", 1);

    /* Kill & reap files_s so pool_before/dma_before measures blk_drv exact frame reclamation cleanly. */
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(files_s, END_KILLED, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }

    /* 1c. Park blk_s and test Region-3 extent through sys_blk_io_cap (positive + negative read & write + upper bound). */
    srf = spin_lock_irqsave(&sched_lock);
    sched_set(st, ST_LEN, (unsigned)blk_s, DS_BLOCKED);
    spin_unlock_irqrestore(&sched_lock, srf);
    test_spin_ms(20);
    if (capstone_dma_quarantined()) test_fail("neg8_pre_quar", 1);
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_READ, 8208, U_DMA) != 0) test_fail("neg8_pos_rd", 1);
    t0 = rdtsc();
    for (;;) {
        i64 st_io = w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_STATUS, 0, 0);
        if (st_io == 1) break;
        if (st_io != AOS_EAGAIN || rdtsc() - t0 > lim) test_fail("neg8_pos_st", st_io);
        __asm__ volatile("sti; pause; cli" ::: "memory");
    }
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_WRITE, 0, U_DMA) != AOS_EPERM) test_fail("neg8_wr_sec0", 1);
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_WRITE, 8200, U_DMA) != AOS_EPERM) test_fail("neg8_wr_sec8200", 1);
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_WRITE, 16384, U_DMA) != AOS_EPERM) test_fail("neg8_wr_sec16384", 1);
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_READ, 0, U_DMA) != AOS_EPERM) test_fail("neg8_rd_sec0", 1);
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_READ, 8200, U_DMA) != AOS_EPERM) test_fail("neg8_rd_sec8200", 1);
    if (w1_call_blk_io((unsigned)blk_s, CAP_BLK, BLK_OP_READ, 16384, U_DMA) != AOS_EPERM) test_fail("neg8_rd_sec16384", 1);

    i64 dma_pa = upt_lookup(dom_pt((unsigned)blk_s), PG, (i64)U_DMA, 1);
    if (dma_pa < 0) test_fail("neg8_dma_pa", dma_pa);

    /* 2. Actual blk_drv Cut-2 retirement vs BLK_OP_READ/WRITE/FLUSH/BLK_OP_INIT/SYS_IRQ_REG/ACK + exact frame reclaim! */
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)blk_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    /* Post-close ops with old_gen must fail AOS_ESTALE! */
    if (capstone_blk_io((unsigned)blk_s, old_gen, BLK_OP_READ, 8208, (u64)dma_pa, 0) != AOS_ESTALE) test_fail("neg8_post_rd", 1);
    if (capstone_blk_io((unsigned)blk_s, old_gen, BLK_OP_WRITE, 8208, (u64)dma_pa, 0) != AOS_ESTALE) test_fail("neg8_post_wr", 1);
    if (capstone_blk_io((unsigned)blk_s, old_gen, BLK_OP_FLUSH, 0, 0, 0) != AOS_ESTALE) test_fail("neg8_post_fl", 1);
    if (capstone_blk_init(old_gen) != AOS_ESTALE) test_fail("neg8_post_init", 1);
    if (capstone_blk_irq_gate(0, (unsigned)blk_s, old_gen, 0) != AOS_ESTALE) test_fail("neg8_post_irqreg", 1);
    if (capstone_blk_irq_gate(0, (unsigned)blk_s, old_gen, 1) != AOS_ESTALE) test_fail("neg8_post_irqack", 1);
    /* Exact G_POOL + G_DMA_USER frame reclamation! */
    if (test_count_free_pool() != pool_before) test_fail("neg8_pool_leak", (i64)(pool_before - test_count_free_pool()));
    if (test_count_free_dma() != dma_before) test_fail("neg8_dma_leak", (i64)(dma_before - test_count_free_dma()));

    /* 3. Respawn blk_drv (new_gen, blk_up == 1) and verify old_gen STILL fails AOS_ESTALE independently of !blk_up! */
    blk_h = spawn_from_snapshot(DOM_BLK_DRV, (int)init_s);
    if (blk_h < 0) test_fail("neg8_respawn", blk_h);
    blk_s = test_wait_svc_ready(DOM_BLK_DRV, 3000);
    if (blk_s < 0) test_fail("neg8_respawn_ready", -1);
    u64 new_gen = doms[blk_s].dom_gen;
    if (new_gen <= old_gen) test_fail("neg8_gen_mono", (i64)new_gen);
    if (capstone_blk_io((unsigned)blk_s, old_gen, BLK_OP_READ, 8208, (u64)dma_pa, 0) != AOS_ESTALE)
        test_fail("neg8_live_old_rd", 1);
    if (capstone_blk_io((unsigned)blk_s, old_gen, BLK_OP_WRITE, 8208, (u64)dma_pa, 0) != AOS_ESTALE)
        test_fail("neg8_live_old_wr", 1);

    /* 4. Failed-quiescence blk_drv fault -> Cut 2 STILL closes blk_up=0, latches DMA_QUARANTINED=1, pins frames! */
    u64 dma_live = test_count_free_dma();
    __atomic_add_fetch(&doms[blk_s].active_syscalls, 1, __ATOMIC_SEQ_CST);
    srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked((unsigned)blk_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    if (!doms[blk_s].quarantined || !capstone_dma_quarantined()) test_fail("neg8_fq_quar", 1);
    if (test_count_free_dma() != dma_live) test_fail("neg8_fq_pinned", 1);
    if (capstone_blk_init(new_gen + 1) != AOS_EPERM) test_fail("neg8_fq_reinit", 1);
    if (capstone_blk_io((unsigned)blk_s, new_gen, BLK_OP_READ, 8208, (u64)dma_pa, 0) != AOS_EPERM) test_fail("neg8_fq_rd", 1);

    test_stop_smp_timer();
    print("CAPSTONE_NEG8_BLK_OK extent=1 r3_ro=1 retire=1 live_old_gen=1 frames=1 fq_quarantine=1\n");
    poweroff(0);
}

/* ---- Mode 182: NEG-8 VMM --inject-stale-blk-worker (stale completion discarded with zero RAM writes) ---- */
static _Noreturn void w1_test_neg8_stale(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    unsigned blk_s = w1_spawn_parked(DOM_BLK_DRV, (int)init_s);
    u64 gen = doms[blk_s].dom_gen;
    if (capstone_blk_init(gen) != 0) test_fail("neg8_stale_init", -1);
    if (sys_dma_cap(blk_s, CAP_DMA, U_DMA) != 0) test_fail("neg8_stale_dma", -1);
    i64 dma_pa = upt_lookup(dom_pt(blk_s), PG, (i64)U_DMA, 1);
    if (dma_pa < 0) test_fail("neg8_stale_pa", dma_pa);
    memset(pa_ptr((u64)dma_pa), 0xa5, PG);

    /* Submit Region-3 read (sector 8208): VMM blk_thread pauses until reset_gen changes! */
    if (capstone_blk_io(blk_s, gen, BLK_OP_READ, 8208, (u64)dma_pa, 0) != 0) test_fail("neg8_stale_rd", -1);
    test_spin_ms(30);
    if (capstone_blk_reset_sync(500) != 0) test_fail("neg8_stale_reset", -1);
    test_spin_ms(50);

    const u8 *p = pa_ptr((u64)dma_pa);
    for (unsigned i = 0; i < PG; ++i)
        if (p[i] != 0xa5u) test_fail("neg8_stale_corrupt", (i64)i);
    print("CAPSTONE_NEG8_STALE_OK canary_intact=1\n");
    poweroff(0);
}

/* ---- Mode 183: NEG-8 VMM --inject-blk-stall-ms 700 (DEVICE_NEEDS_RESET -> DMA_QUARANTINED & unacked DMA pinned) ---- */
static _Noreturn void w1_test_neg8_stall(void) {
    unsigned init_s = w1_spawn_parked(DOM_INIT, -1);
    u64 pool_before = test_count_free_pool();
    u64 dma_before = test_count_free_dma();

    unsigned blk_s = w1_spawn_parked(DOM_BLK_DRV, (int)init_s);
    u64 gen = doms[blk_s].dom_gen;
    if (capstone_blk_init(gen) != 0) test_fail("neg8_stall_init", -1);
    if (capstone_blk_irq_gate(0, blk_s, gen, 0) != 0) test_fail("neg8_stall_irq", -1);
    if (sys_dma_cap(blk_s, CAP_DMA, U_DMA) != 0) test_fail("neg8_stall_dma", -1);
    i64 dma_pa = upt_lookup(dom_pt(blk_s), PG, (i64)U_DMA, 1);
    if (dma_pa < 0) test_fail("neg8_stall_pa", dma_pa);

    /* Submit Region-3 read (sector 8208): VMM blk_thread stalls 700 ms (> 500 ms reset drain deadline)! */
    if (capstone_blk_io(blk_s, gen, BLK_OP_READ, 8208, (u64)dma_pa, 0) != 0) test_fail("neg8_stall_rd", -1);
    test_spin_ms(30);

    /* Trigger Cut 1 + Cut 2: capstone_blk_reset_sync(500) hits VMM 500 ms timeout -> DEVICE_NEEDS_RESET + config IRQ ->
     * guest latches DMA_QUARANTINED = 1 and as_destroy_capstone(blk_s, dma_reset_acked = 0) reclaims G_POOL while pinning G_DMA_USER! */
    u64 srf = spin_lock_irqsave(&sched_lock);
    cut1_end_locked(blk_s, END_FAULT, -1);
    spin_unlock_irqrestore(&sched_lock, srf);
    while (capstone_reaper_step()) {
    }
    test_spin_ms(250); /* let stalled host worker finish cleanly before VM poweroff */

    if (test_count_free_pool() != pool_before) test_fail("neg8_stall_pool", (i64)(pool_before - test_count_free_pool()));
    int quar = capstone_dma_quarantined();
    int nr = capstone_blk_saw_needs_reset();
    int ci = capstone_blk_saw_cfg_irq();
    if (quar) {
        if (!nr) test_fail("neg8_stall_no_needs_reset", 0);
        if (!ci) test_fail("neg8_stall_no_cfg_irq", 0);
        if (test_count_free_dma() != dma_before - 1)
            test_fail("neg8_stall_dma_pin", (i64)(dma_before - test_count_free_dma()));
        print("CAPSTONE_NEG8_STALL_OK quarantined=1 needs_reset=1 cfg_irq=1 pool_reclaimed=1 dma_pinned=1\n");
    } else {
        if (nr || ci) test_fail("neg8_ctrl_spurious_reset", (i64)(nr | (ci << 1)));
        if (test_count_free_dma() != dma_before)
            test_fail("neg8_ctrl_dma_leak", (i64)(dma_before - test_count_free_dma()));
        print("CAPSTONE_NEG8_STALL_OK quarantined=0 needs_reset=0 cfg_irq=0 pool_reclaimed=1 dma_reclaimed=1\n");
    }
    poweroff(0);
}

static _Noreturn void capstone_run_w1_test(u64 mode) {
    if (mode == 132) w1_test_neg3b_lock();
    if (mode == 133) w1_test_neg3c();
    if (mode == 175) w1_test_neg7d_ipc();
    if (mode == 176) w1_test_neg7d_mc();
    if (mode == 181) w1_test_neg8_blk();
    if (mode == 182) w1_test_neg8_stale();
    if (mode == 183) w1_test_neg8_stall();
    test_fail("unknown_mode", (i64)mode);
}
