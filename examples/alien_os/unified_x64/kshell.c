/* AlienOS unified x86-64 kernel: COM1 shell. Spawns Ring-3 ELF domains from VirtIO-Blk or the in-memory image,
 * runs them preemptively on every vCPU and reports exits and faults; `sched` and `shoot` are the scheduler
 * fairness and cross-vCPU TLB shootdown experiments over in-memory bench domains. */
#include "kernel.h"

#define PROBE_MAGIC 0x5a5a5a5a5a5a5a5aull
#define BENCH_SPIN 0
#define BENCH_COUNT 1
#define BENCH_PROBE 2

static u64 shared_frame;

static char *word(char **rest) {
    char *s = *rest;
    while (*s == ' ') ++s;
    char *e = s;
    while (*e && *e != ' ') ++e;
    if (*e) *e++ = 0;
    *rest = e;
    return s;
}
static u64 arg(char **rest, u64 dflt) {
    char *w = word(rest);
    if (!*w) return dflt;
    u64 v = 0;
    for (; *w >= '0' && *w <= '9'; ++w) v = v * 10 + (u64)(*w - '0');
    return *w ? ~0ull : v;
}
static int eq(const char *a, const char *b) {
    while (*a && *a == *b) ++a, ++b;
    return *a == *b;
}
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
    for (unsigned c = 0; c < ncpu; ++c) {
        const u8 *pc = st + ST_CPU(c);
        print(tag);
        kv("cpu", c);
        kv("ticks", g64(pc, P_TICKS));
        kv("switches", g64(pc, P_SWITCH));
        kv("idle", g64(pc, P_IDLE));
        kv("tick_cyc", percpu[c].ticks ? percpu[c].tick_cycles / percpu[c].ticks : 0);
        kv("syscalls", percpu[c].syscalls);
        kv("sysret_fast", percpu[c].sysret_fast);
        kv("sysret_slow", percpu[c].sysret_slow);
        kv("faults", percpu[c].faults);
        print("\n");
    }
}
static void reset_all(void) {
    dom_reap_all();
    st_reset();
}

/* Preemptive round robin: domain 0 spins forever on vCPU 0; odd counters share vCPU 0, even ones float. */
static void cmd_sched(u64 ms, u64 ncount, u64 quantum_us) {
    if (ncount > ST_ND - 1 || ms == 0 || ms > 60000 || quantum_us < 50 || quantum_us > 100000) {
        print("error: usage: sched <ms 1..60000> <counters 0..15> <quantum_us 50..100000>\n");
        return;
    }
    u32 all = (1u << ncpu) - 1;
    reset_all();
    spawn_bench(BENCH_SPIN, 0, 1);
    for (unsigned i = 1; i <= ncount; ++i) spawn_bench(BENCH_COUNT, 0, (i & 1) ? 1u : all);
    u64 us;
    run_domains(ms, quantum_us, &us);
    u64 total = 0, minc = ~0ull, ticks = 0, sw = 0, migr = 0;
    print("sched cpus=");
    num(ncpu);
    kv("doms", ncount + 1);
    kv("ms", ms);
    kv("quantum_us", quantum_us);
    kv("lapic_khz", lapic_khz);
    print("\n");
    for (unsigned d = 0; d <= ncount; ++d) {
        const u8 *e = st + ST_DOM(d);
        u64 cnt = d ? *ctrl(d, 0) : 0;
        print("dom=");
        num(d);
        print(d ? " kind=count" : " kind=spin");
        kv("aff", g32(e, D_AFF));
        kv("runs", g64(e, D_RUNS));
        kv("preempts", g64(e, D_PREEMPT));
        kv("migr", g64(e, D_MIGR));
        if (d) kv("count", cnt);
        print("\n");
        migr += g64(e, D_MIGR);
        if (d) {
            total += cnt;
            if (cnt < minc) minc = cnt;
        }
    }
    report_cpus("sched-cpu");
    for (unsigned c = 0; c < ncpu; ++c) {
        ticks += g64(st, ST_CPU(c) + P_TICKS);
        sw += g64(st, ST_CPU(c) + P_SWITCH);
    }
    if (ncount == 0) minc = 0;
    u64 spin_pre = g64(st, ST_DOM(0) + D_PREEMPT);
    int ok = g64(st, ST_DOM(0) + D_RUNS) > 0 && (ncount == 0 || (minc > 0 && spin_pre > 0));
    print("sched result=");
    print(ok ? "ok" : "starved");
    kv("spin_preempts", spin_pre);
    kv("min_count", minc);
    kv("total_count", total);
    kv("elapsed_us", us);
    kv("work_per_ms", us ? total * 1000 / us : 0);
    kv("ticks", ticks);
    kv("switches", sw);
    kv("migrations", migr);
    print("\n");
    reset_all();
}

/* ---- Cross-vCPU TLB shootdown on capability revocation (one probe domain pinned to each AP) ---- */
static void sort_u64(u64 *a, unsigned n) {
    for (unsigned i = 1; i < n; ++i)
        for (unsigned j = i; j > 0 && a[j - 1] > a[j]; --j) {
            u64 t = a[j];
            a[j] = a[j - 1];
            a[j - 1] = t;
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
    u32 mask = 0;
    for (unsigned c = 0; c < ncpu; ++c) {
        i64 cur = (i64)g64(st, ST_CPU(c) + P_CUR);
        if (cur >= 0 && (u64)cur < nprobe) mask |= 1u << c;
    }
    spin_unlock(&sched_lock);
    u64 t1 = rdtsc();
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, mask, (i64)U_SHARED);
    if (seq < 0 || tlb_wait(mbox, MBOX_LEN, mask, seq, 4000000000ll) < 0) panic("shootdown acknowledgement");
    u64 t2 = rdtsc();
    for (unsigned d = 0; d < nprobe; ++d) ack_cnt[d] = __atomic_load_n(ctrl(d, 0), __ATOMIC_ACQUIRE);
    *full = t2 - t0;
    *ipi = t2 - t1;
    u64 stale = 0;
    for (unsigned d = 0; d < nprobe; ++d) {
        if (!wait_faulted(d, 1000)) panic("probe kept reading a revoked page");
        const u8 *e = st + ST_DOM(d);
        u64 err = g64(e, D_FERR), rip = g64(e, D_FRIP), after = *ctrl(d, 0) - ack_cnt[d];
        if (g32(e, D_FVEC) != 14 || g64(e, D_FCR2) != U_SHARED || (err & 5) != 4 || g32(e, D_FCPU) != d + 1 ||
            rip < U_LO || rip >= U_ELF_HI || *ctrl(d, 1) != PROBE_MAGIC)
            panic("unexpected probe fault record");
        if (cap_check(caps_all + d * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED, AOS_R_USE) != 0)
            panic("capability survived the revocation");
        if (after > stale) stale = after;
    }
    return stale;
}
static void print_stats(const char *name, u64 *a, unsigned n) {
    sort_u64(a, n);
    u64 sum = 0;
    for (unsigned i = 0; i < n; ++i) sum += a[i];
    print(" ");
    print(name);
    print("_cyc_med=");
    num(a[n / 2]);
    print(" ");
    print(name);
    print("_ns_med=");
    num(a[n / 2] * 1000000 / tsc_khz);
    print(" ");
    print(name);
    print("_cyc_min=");
    num(a[0]);
    print(" ");
    print(name);
    print("_cyc_mean=");
    num(sum / n);
}
static void cmd_shoot(u64 iters) {
    static u64 full[512], ipi[512];
    if (ncpu < 2) {
        print("shoot result=skip reason=needs-2-cpus\n");
        return;
    }
    if (iters == 0 || iters > 512) {
        print("error: usage: shoot <iters 1..512>\n");
        return;
    }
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
    print("shoot result=ok");
    kv("cpus", ncpu);
    kv("targets", nprobe);
    kv("iters", iters);
    kv("faults", faults);
    kv("ipis", acks);
    kv("stale_max", stale);
    kv("final_revoked", 1);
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
static void cmd_spawn(char *rest, int disk) {
    u64 a = arg(&rest, ~0ull), b = disk ? arg(&rest, ~0ull) : 0, caps = arg(&rest, 0), aff = arg(&rest, 0);
    u64 av[3] = {arg(&rest, 0), arg(&rest, 0), arg(&rest, 0)}, peer = arg(&rest, 99);
    if (a == ~0ull || b == ~0ull || caps > 255 || aff > 15) {
        print("error: usage: spawn-elf <sector> <len> <caps> <aff> <a0> <a1> <a2> [peer] | spawn-mem <img> ...\n");
        return;
    }
    int pr = peer < ST_ND ? (int)peer : -1;
    if (disk) spawn_print(stage_spawn(a, b, -1, (u32)caps, (u32)aff, av, pr));
    else if (a != 0) print("error: in-memory image index out of range\n");
    else spawn_print(dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1, (u32)caps, (u32)aff, av, pr));
}
static void cmd_run(u64 ms, u64 quantum_us) {
    if (ms == 0 || ms > 120000 || quantum_us < 50 || quantum_us > 100000) {
        print("error: usage: run <ms 1..120000> [quantum_us 50..100000]\n");
        return;
    }
    u64 us, n = 0;
    int to = run_domains(ms, quantum_us, &us);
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
    u32 v0 = g32(st, ST_DOM(0) + D_FVEC), v1 = g32(st, ST_DOM(1) + D_FVEC);
    u32 v2 = g32(st, ST_DOM(2) + D_FVEC), v3 = g32(st, ST_DOM(3) + D_FVEC);
    u64 e0 = g64(st, ST_DOM(0) + D_FERR), e1 = g64(st, ST_DOM(1) + D_FERR);
    u64 e2 = g64(st, ST_DOM(2) + D_FERR), e3 = g64(st, ST_DOM(3) + D_FERR);
    u64 cr2_1 = g64(st, ST_DOM(1) + D_FCR2);
    u16 gdt_limit = (u16)(*ctrl(3, 2) & 0xffffu);
    int all_faulted = !to;
    for (unsigned d = 0; d < 4; ++d)
        all_faulted &= g32(st, ST_DOM(d) + D_STATE) == DS_FAULTED && g32(st, ST_DOM(d) + D_FCPU) == 0;
    int umip_ok = umip == (int)umip_cpuid &&
                  (umip ? (v3 == 13 && e3 == 0 && gdt_limit == 0) : (v3 == 6 && e3 == 0 && gdt_limit != 0));
    u64 dirty = percpu[0].dirty_faults, leaks = __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED);
    int ok = all_faulted && v0 == 6 && e0 == 0 && v1 == 14 && e1 == 4 && cr2_1 == U_SHARED && v2 == 13 && e2 == 0 &&
             umip_ok && dirty == 3 && leaks == 0 && (cr4 & cr4_prot_bits) == cr4_prot_bits;
    print(ok ? "witness ok" : "witness fail");
    kv("cpus", ncpu);
    kv("dirty_traps", dirty);
    kv("flag_leaks", leaks);
    kv("smep", (cr4 >> 20) & 1);
    kv("smap", (cr4 >> 21) & 1);
    kv("umip_cpuid", umip_cpuid);
    kv("umip", (u64)umip);
    kv("umip_gp", (u64)(umip && v3 == 13));
    kv("umip_vec", umip ? (u64)v3 : 0);
    print(" vecs=");
    for (unsigned d = 0; d < 4; ++d) {
        if (d) print(",");
        num(g32(st, ST_DOM(d) + D_FVEC));
    }
    print("\n");
    reset_all();
}

static void dispatch(char *line) {
    char *rest = line;
    const char *cmd = word(&rest);
    if (!*cmd) return;
    if (eq(cmd, "smp")) cmd_smp();
    else if (eq(cmd, "prot")) cmd_prot();
    else if (eq(cmd, "witness")) cmd_witness();
    else if (eq(cmd, "sched")) {
        u64 ms = arg(&rest, 200), n = arg(&rest, 6), q = arg(&rest, 1000);
        cmd_sched(ms, n, q);
    } else if (eq(cmd, "shoot")) cmd_shoot(arg(&rest, 32));
    else if (eq(cmd, "spawn-elf")) cmd_spawn(rest, 1);
    else if (eq(cmd, "spawn-mem")) cmd_spawn(rest, 0);
    else if (eq(cmd, "run")) {
        u64 ms = arg(&rest, 5000);
        cmd_run(ms, arg(&rest, 1000));
    } else if (eq(cmd, "irqs")) cmd_irqs();
    else if (eq(cmd, "gpuinput")) cmd_gpuinput();
    else if (eq(cmd, "nmi-test")) {
        print("nmi-test: entering fatal handler\n");
        __asm__ volatile("int $2" ::: "memory");
        panic("NMI handler returned");
    } else if (eq(cmd, "halt")) {
        print("halt\n");
        poweroff(0);
    } else if (eq(cmd, "help")) print("help smp prot witness sched shoot spawn-elf spawn-mem run irqs gpuinput nmi-test halt\n");
    else print("error: unknown command\n");
}
_Noreturn void shell_loop(void) {
    char line[256];
    for (;;) {
        print("os> ");
        if (uart_readline(line, sizeof line)) dispatch(line);
        else print("error: line too long\n");
    }
}
