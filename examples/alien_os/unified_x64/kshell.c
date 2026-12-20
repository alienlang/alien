/* AlienOS unified x86-64 kernel: COM1 shell. Spawns Ring-3 ELF domains from VirtIO-Blk or the in-memory image,
 * runs them preemptively on every vCPU and reports exits and faults; `sched` and `shoot` are the scheduler
 * fairness and cross-vCPU TLB shootdown experiments over in-memory bench domains. */
#include "kernel.h"

#define PROBE_MAGIC 0x5a5a5a5a5a5a5a5aull
#define BENCH_SPIN 0
#define BENCH_COUNT 1
#define BENCH_PROBE 2

static u64 shared_frame;

static u64 *ctrl(unsigned d, unsigned i) {
    u64 *w = dom_user_word(d, U_CTRL + 8ull * i);
    if (!w) panic("domain control page unmapped");
    return w;
}
static i64 spawn_bench(u64 mode, u32 caps, u32 aff) {
    u64 a[3] = {mode, 0, 0};
    i64 d = dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1, caps, aff, a, -1);
    if (d < 0) panic("cannot spawn the in-memory bench image");
    return d;
}
static void report_cpus(const char *tag) {
    static const char *const kn[8] = {"ticks",    "switches",    "idle",        "tick_cyc",
                                      "syscalls", "sysret_fast", "sysret_slow", "faults"};
    for (unsigned c = 0; c < ncpu; ++c) {
        u64 r[8] = {c, 0, 0, 0, 0, 0, 0, 0};
        i64 faults = kcore_leaf_cpu_report_row(st, ST_LEN, (const u8 *)percpu, sizeof percpu, (u8 *)r, sizeof r);
        u64 vals[8] = {r[0], r[1], r[2], r[4] ? r[3] / r[4] : 0, r[5], r[6], r[7], (u64)faults};
        print(tag);
        kv("cpu", c);
        for (unsigned k = 0; k < 8; ++k) kv(kn[k], vals[k]);
        print("\n");
    }
}
static void reset_all(void) {
    dom_reap_all();
    st_reset();
}

/* Preemptive round robin: domain 0 spins forever on vCPU 0; odd counters share vCPU 0, even ones float. */
static void cmd_sched(const u64 a[8]) {
    if (!kcore_leaf_shell_check_args(4, (const u8 *)a, 64)) {
        print("error: usage: sched <ms 1..60000> <counters 0..15> <quantum_us 50..100000>\n");
        return;
    }
    u64 ms = a[0], ncount = a[1], quantum_us = a[2];
    u32 all = (1u << ncpu) - 1;
    reset_all();
    spawn_bench(BENCH_SPIN, 0, 1);
    for (unsigned i = 1; i <= ncount; ++i) spawn_bench(BENCH_COUNT, 0, (i & 1) ? 1u : all);
    u64 us, cnts[ST_ND], sum[7] = {ncpu, ncount, 0, 0, 0, 0, 0};
    run_domains(ms, quantum_us, &us);
    print("sched cpus=");
    num(ncpu);
    static const char *const sk0[4] = {"doms", "ms", "quantum_us", "lapic_khz"};
    u64 sv0[4] = {ncount + 1, ms, quantum_us, lapic_khz};
    for (unsigned k = 0; k < 4; ++k) kv(sk0[k], sv0[k]);
    print("\n");
    for (unsigned d = 0; d <= ncount; ++d) {
        const u8 *e = st + ST_DOM(d);
        cnts[d] = d ? *ctrl(d, 0) : 0;
        print("dom=");
        num(d);
        print(d ? " kind=count" : " kind=spin");
        static const char *const dk[4] = {"aff", "runs", "preempts", "migr"};
        u64 dv[4] = {g32(e, D_AFF), g64(e, D_RUNS), g64(e, D_PREEMPT), g64(e, D_MIGR)};
        for (unsigned k = 0; k < 4; ++k) kv(dk[k], dv[k]);
        if (d) kv("count", cnts[d]);
        print("\n");
    }
    report_cpus("sched-cpu");
    i64 ok = kcore_leaf_sched_summarize(st, ST_LEN, (const u8 *)cnts, sizeof cnts, (u8 *)sum, sizeof sum);
    static const char *const sk1[8] = {"spin_preempts", "min_count", "total_count", "elapsed_us",
                                       "work_per_ms",   "ticks",     "switches",    "migrations"};
    u64 sv1[8] = {sum[5], sum[1], sum[0], us, us ? sum[0] * 1000 / us : 0, sum[2], sum[3], sum[4]};
    print("sched result=");
    print(ok ? "ok" : "starved");
    for (unsigned k = 0; k < 8; ++k) kv(sk1[k], sv1[k]);
    print("\n");
    reset_all();
}

static void print_stats(const char *name, u64 *a, unsigned n) {
    u64 s[3];
    (void)kcore_leaf_stats_u64((u8 *)a, (i64)(n * sizeof(u64)), (i64)n, (u8 *)s, sizeof s);
    static const char *const suf[4] = {"_cyc_med=", "_ns_med=", "_cyc_min=", "_cyc_mean="};
    u64 v[4] = {s[1], s[1] * 1000000 / tsc_khz, s[0], s[2] / n};
    for (unsigned i = 0; i < 4; ++i) {
        print(" ");
        print(name);
        print(suf[i]);
        num(v[i]);
    }
}
static int wait_faulted(unsigned d, u64 ms) {
    u64 t0 = rdtsc();
    for (;;) {
        if (__atomic_load_n((const u32 *)(st + ST_DOM(d) + D_STATE), __ATOMIC_ACQUIRE) == DS_FAULTED) return 1;
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
        __asm__ volatile("pause");
    }
}
static int wait_count(unsigned d, u64 at_least, u64 ms) {
    u64 t0 = rdtsc();
    while (__atomic_load_n(ctrl(d, 0), __ATOMIC_ACQUIRE) < at_least)
        if (rdtsc() - t0 > ms * tsc_khz) return 0;
    return 1;
}
/* Re-mints every probe's capability to the shared frame, maps it read-only again and restarts the probes. */
static void shoot_arm(unsigned nprobe) {
    spin_lock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d) {
        u8 *caps = caps_all + d * CAPS_DOM;
        if (cap_mint(caps, CAPS_DOM, objs, OBJS_LEN, (i64)(CAP_SHARED | ((u64)OBJ_SHARED << 32)), AOS_R_USE) != 0 ||
            cap_check(caps, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED, AOS_R_USE) != 1)
            panic("shared-frame capability");
        if (!dom_map_shared(d, shared_frame)) panic("map shared frame");
        *ctrl(d, 0) = 0;
        *ctrl(d, 1) = 0;
        doms[d].end = END_NONE;
        dom_ctx_reset(d);
        p32(st, ST_DOM(d) + D_STATE, DS_RUNNABLE);
    }
    spin_unlock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d) kick_cpu(d + 1);
}
/* One revocation: unmap from every probe and bump the object epoch under the scheduler lock, IPI exactly the
 * CPUs running a probe, wait for their acknowledgements, then require a clean fault on every probe's next
 * access. Returns the maximum number of reads after the acknowledgement. */
static u64 shoot_once(unsigned nprobe, u64 *full, u64 *ipi) {
    u64 ack_cnt[MAX_CPUS];
    for (unsigned d = 0; d < nprobe; ++d)
        if (!wait_count(d, 2, 1000)) panic("probe domain did not run");
    u64 t0 = rdtsc();
    spin_lock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d)
        if (tlb_unmap(dom_pt(d), PG, (i64)U_SHARED) != 0) panic("tlb_unmap");
    if (obj_revoke_all(objs, OBJS_LEN, OBJ_SHARED) < 2) panic("obj_revoke_all");
    u32 mask = (u32)kcore_leaf_shoot_cpu_mask(st, ST_LEN, (i64)ncpu, (i64)nprobe);
    spin_unlock(&sched_lock);
    u64 t1 = rdtsc();
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, mask, (i64)U_SHARED);
    if (seq < 0 || tlb_wait(mbox, MBOX_LEN, mask, seq, 4000000000ll) < 0) panic("shootdown acknowledgement");
    u64 t2 = rdtsc();
    for (unsigned d = 0; d < nprobe; ++d) ack_cnt[d] = __atomic_load_n(ctrl(d, 0), __ATOMIC_ACQUIRE);
    *full = t2 - t0;
    *ipi = t2 - t1;
    u64 info[MAX_CPUS][4];
    for (unsigned d = 0; d < nprobe; ++d) {
        if (!wait_faulted(d, 1000)) panic("probe kept reading a revoked page");
        info[d][0] = ack_cnt[d];
        info[d][1] = *ctrl(d, 0);
        info[d][2] = *ctrl(d, 1);
        info[d][3] = (u64)cap_check(caps_all + d * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED, AOS_R_USE);
    }
    i64 stale = kcore_leaf_shoot_check(st, ST_LEN, (const u8 *)info, sizeof info, (i64)nprobe);
    if (stale == -1) panic("unexpected probe fault record");
    if (stale == -2) panic("capability survived the revocation");
    return (u64)stale;
}
static void cmd_shoot(const u64 a[8]) {
    static u64 full[512], ipi[512];
    if (ncpu < 2) {
        print("shoot result=skip reason=needs-2-cpus\n");
        return;
    }
    if (!kcore_leaf_shell_check_args(5, (const u8 *)a, 64)) {
        print("error: usage: shoot <iters 1..512>\n");
        return;
    }
    u64 iters = a[0];
    unsigned nprobe = (unsigned)ncpu - 1;
    u32 apmask = ((1u << ncpu) - 1) & ~1u;
    reset_all();
    if (!shared_frame && !(shared_frame = frame_alloc(0xfd))) panic("shared frame");
    p64((u8 *)(uintptr_t)shared_frame, 0, PROBE_MAGIC);
    for (unsigned d = 0; d < nprobe; ++d) {
        if (spawn_bench(BENCH_PROBE, 0, 1u << (d + 1)) != d) panic("probe domain index");
        p32(st, ST_DOM(d) + D_STATE, DS_FREE);
    }
    p64(mbox, MB_OTHERS, apmask);
    shoot_arm(nprobe);
    sched_start_aps(apmask, lapic_khz);
    u64 stale = 0, faults = 0;
    for (unsigned i = 0; i < iters; ++i) {
        u64 s = shoot_once(nprobe, &full[i], &ipi[i]);
        if (s > stale) stale = s;
        faults += nprobe;
        if (s > 1) panic("stale TLB read after the shootdown acknowledgement");
        if (i + 1 < iters) shoot_arm(nprobe);
    }
    if (!sched_stop_aps(apmask)) panic("an AP did not stop its scheduler");
    for (unsigned d = 0; d < nprobe; ++d)
        if (g32(st, ST_DOM(d) + D_STATE) != DS_FAULTED || g64(dom_pt(d), ((U_SHARED >> 12) & 511) * 8) != 0 ||
            cap_check(caps_all + d * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED, AOS_R_USE) != 0)
            panic("probe re-armed after the final shootdown");
    u64 acks = 0;
    for (unsigned c = 1; c < ncpu; ++c) acks += percpu[c].shoot_ipis;
    static const char *const shk[7] = {"cpus", "targets", "iters", "faults", "ipis", "stale_max", "final_revoked"};
    u64 shv[7] = {ncpu, nprobe, iters, faults, acks, stale, 1};
    print("shoot result=ok");
    for (unsigned k = 0; k < 7; ++k) kv(shk[k], shv[k]);
    print_stats("full", full, (unsigned)iters);
    print_stats("ipi", ipi, (unsigned)iters);
    print("\n");
    reset_all();
}

/* ---- Generic domains: spawn-elf / spawn-mem queue a domain, run executes everything queued ---- */
static void spawn_print(i64 d) {
    if (d >= 0) {
        print("spawn ok dom=");
        num((u64)d);
        kv("pages", doms[d].pages);
        print(" entry=");
        hex(doms[d].entry);
        print("\n");
    } else {
        print("spawn rejected err=");
        snum(d);
        print(" reason=");
        print(spawn_reason(d));
        print("\n");
    }
}
static void cmd_spawn(const u64 a[8], int disk) {
    if (!kcore_leaf_shell_check_args(disk ? 6 : 7, (const u8 *)a, 64)) {
        print("error: usage: spawn-elf <sector> <len> <caps> <aff> <a0> <a1> <a2> [peer] | spawn-mem <img> ...\n");
        return;
    }
    u64 av[3] = {a[4], a[5], a[6]};
    int pr = a[7] < ST_ND ? (int)a[7] : -1;
    if (disk) spawn_print(stage_spawn(a[0], a[1], -1, (u32)a[2], (u32)a[3], av, pr));
    else if (a[0] != 0) print("error: in-memory image index out of range\n");
    else spawn_print(dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1, (u32)a[2], (u32)a[3], av, pr));
}
static void cmd_run(const u64 a[8]) {
    if (!kcore_leaf_shell_check_args(8, (const u8 *)a, 64)) {
        print("error: usage: run <ms 1..120000> [quantum_us 50..100000]\n");
        return;
    }
    u64 us, n = 0;
    int to = run_domains(a[0], a[1], &us);
    for (unsigned d = 0; d < ST_ND; ++d) n += doms[d].used != 0;
    print(to ? "run result=timeout" : "run result=ok");
    kv("doms", n);
    kv("elapsed_us", us);
    print("\n");
    for (unsigned d = 0; d < ST_ND; ++d)
        if (doms[d].used) dom_report(d);
    report_cpus("run-cpu");
    reset_all();
}

/* Live Ring-3 architectural witness on vCPU 0: three domains set RFLAGS.AC|DF and raise #UD, #PF (read of the
 * unmapped shared page) and #GP (CPL-3 HLT), and a fourth runs SGDT. Exactly 3 dirty domain faults with
 * flag_leaks=0 proves the stubs scrub AC and DF before C code runs; umip_vec is 13 (#GP) when CR4.UMIP is set,
 * else SGDT must store the GDTR limit into ctrl[2] and reach #UD (umip_gp=0 umip_vec=0). */
static void cmd_witness(void) {
    static const u64 modes[4] = {10, 11, 12, 13};
    u64 cr4;
    __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
    u64 umip_cpuid = umip_cpuid_bit();
    int umip = (int)((cr4 >> 11) & 1);
    reset_all();
    for (unsigned d = 0; d < 4; ++d)
        if (spawn_bench(modes[d], 0, 1u) != (i64)d) panic("witness domain index");
    u64 us = 0;
    int to = run_domains(2000, 1000, &us);
    u64 dirty = percpu[0].dirty_faults, leaks = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
    u64 meta[8] = {cr4, umip_cpuid, (u64)(*ctrl(3, 2) & 0xffffu), dirty, leaks, cr4_prot_bits, (u64)to, U_SHARED};
    i64 wr = kcore_leaf_witness_check(st, ST_LEN, (const u8 *)meta, sizeof meta);
    static const char *const wk[9] = {"cpus", "dirty_traps", "flag_leaks", "smep",    "smap",
                                      "umip_cpuid", "umip",   "umip_gp",   "umip_vec"};
    u64 wv[9] = {ncpu, dirty, leaks, (cr4 >> 20) & 1, (cr4 >> 21) & 1, umip_cpuid,
                 (u64)umip, (u64)((wr >> 1) & 1), (u64)(wr >> 8)};
    print((wr & 1) ? "witness ok" : "witness fail");
    for (unsigned k = 0; k < 9; ++k) kv(wk[k], wv[k]);
    print(" vecs=");
    for (unsigned d = 0; d < 4; ++d) {
        if (d) print(",");
        num(g32(st, ST_DOM(d) + D_FVEC));
    }
    print("\n");
    reset_all();
}

static void dispatch(char *line) {
    u64 a[8];
    switch (kcore_leaf_shell_parse_line((const u8 *)line, 256, (u8 *)a, sizeof a)) {
    case 0: break;
    case 1: cmd_smp(); break;
    case 2: cmd_prot(); break;
    case 3: cmd_witness(); break;
    case 4: cmd_sched(a); break;
    case 5: cmd_shoot(a); break;
    case 6: cmd_spawn(a, 1); break;
    case 7: cmd_spawn(a, 0); break;
    case 8: cmd_run(a); break;
    case 9: cmd_irqs(); break;
    case 10: cmd_gpuinput(); break;
    case 11:
        print("nmi-test: entering fatal handler\n");
        __asm__ volatile("int $2" ::: "memory");
        panic("NMI handler returned");
    case 12:
        print("halt\n");
        poweroff(0);
    case 13: print("help smp prot witness sched shoot spawn-elf spawn-mem run irqs gpuinput nmi-test halt\n"); break;
    default: print("error: unknown command\n"); break;
    }
}
_Noreturn void shell_loop(void) {
    char line[256];
    for (;;) {
        print("os> ");
        if (uart_readline(line, sizeof line)) dispatch(line);
        else print("error: line too long\n");
    }
}
