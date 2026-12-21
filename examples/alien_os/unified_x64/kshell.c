/* AlienOS unified x86-64 kernel: COM1 shell trampoline. Command parsing, scheduling/shootdown/witness
 * state machines and report formatting live in MIR-verified Typed Alien-S (capstone_kcore{,2,3}_leaves.aln). */
#include "kernel.h"

#define PROBE_MAGIC 0x5a5a5a5a5a5a5a5aull

static u64 shared_frame;

static u64 *ctrl(unsigned d, unsigned i) {
    u64 *w = dom_user_word(d, U_CTRL + 8ull * i);
    if (!w) panic("domain control page unmapped");
    return w;
}
static i64 spawn_bench(u64 mode, u32 aff) {
    u64 a[3] = {mode, 0, 0};
    i64 d = dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1, 0, aff, a, -1);
    if (d < 0) panic("cannot spawn the in-memory bench image");
    return d;
}
static void emit_msg(i64 mid) { emit_fmt(8, &mid, 0, &mid, 8, 0, 0); }
static int wait_probe(unsigned d, int fault_mode) {
    u64 t0 = rdtsc(), lim = 1000ull * tsc_khz;
    for (;;) {
        if (fault_mode ? (__atomic_load_n((const u32 *)(st + ST_DOM(d) + D_STATE), __ATOMIC_ACQUIRE) == DS_FAULTED)
                       : (__atomic_load_n(ctrl(d, 0), __ATOMIC_ACQUIRE) >= 2))
            return 1;
        if (rdtsc() - t0 > lim) return 0;
        __asm__ volatile("pause");
    }
}
static void shoot_arm(unsigned nprobe) {
    u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
    spin_lock(&sched_lock);
    if (kc3_shell_shoot_caps(caps_all, sizeof caps_all, objs, OBJS_LEN, (i64)(0u | (nprobe << 8))) != 0)
        panic("shared-frame capability");
    for (unsigned d = 0; d < nprobe; ++d) {
        if (!dom_map_shared(d, shared_frame)) panic("map shared frame");
        *ctrl(d, 0) = *ctrl(d, 1) = 0;
        (void)kc2_shell_shoot_arm((u8 *)doms, sizeof doms, st, ST_LEN, (i64)d, (i64)hw);
    }
    spin_unlock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d) kick_cpu(d + 1);
}
static u64 shoot_once(unsigned nprobe, u64 *full, u64 *ipi) {
    u64 ack[MAX_CPUS], info[MAX_CPUS][4];
    for (unsigned d = 0; d < nprobe; ++d)
        if (!wait_probe(d, 0)) panic("probe domain did not run");
    u64 t0 = rdtsc();
    spin_lock(&sched_lock);
    for (unsigned d = 0; d < nprobe; ++d)
        if (tlb_unmap(dom_pt(d), PG, (i64)U_SHARED) != 0) panic("tlb_unmap");
    if (kc3_shell_shoot_caps(caps_all, sizeof caps_all, objs, OBJS_LEN, 1) < 2) panic("obj_revoke_all");
    u32 mask = (u32)kcore_leaf_shoot_cpu_mask(st, ST_LEN, (i64)ncpu, (i64)nprobe);
    spin_unlock(&sched_lock);
    u64 t1 = rdtsc();
    i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, mask, (i64)U_SHARED);
    if (seq < 0 || tlb_wait(mbox, MBOX_LEN, mask, seq, 4000000000ll) < 0) panic("shootdown acknowledgement");
    u64 t2 = rdtsc();
    *full = t2 - t0;
    *ipi = t2 - t1;
    for (unsigned d = 0; d < nprobe; ++d) ack[d] = __atomic_load_n(ctrl(d, 0), __ATOMIC_ACQUIRE);
    for (unsigned d = 0; d < nprobe; ++d) {
        if (!wait_probe(d, 1)) panic("probe kept reading a revoked page");
        u64 row[4] = {ack[d], *ctrl(d, 0), *ctrl(d, 1),
                      (u64)cap_check(caps_all + d * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED, AOS_R_USE)};
        memcpy(info[d], row, sizeof row);
    }
    i64 stale = kcore_leaf_shoot_check(st, ST_LEN, (const u8 *)info, sizeof info, (i64)nprobe);
    if (stale < 0) panic(stale == -1 ? "unexpected probe fault record" : "capability survived the revocation");
    return (u64)stale;
}

static void reset_all(void) {
    dom_reap_all();
    st_reset();
}
static void run_shell_fsm(i64 cmd, const u64 a[8]) {
    static u64 full[512], ipi[512];
    if (cmd == 5 && ncpu < 2) {
        emit_msg(1);
        return;
    }
    if (cmd >= 4 && cmd <= 8 && !kcore_leaf_shell_check_args(cmd, (const u8 *)a, 64)) {
        emit_msg(cmd == 4 ? 0 : cmd == 5 ? 2 : cmd == 8 ? 5 : 3);
        return;
    }
    u64 ctx[64] = {(u64)cmd, 0, ncpu, lapic_khz};
    u8 buf[512];
    memcpy(ctx + 16, a, 64);
    for (;;) {
        i64 act = cmd == 5 ? kc3_shell_shoot_step(st, ST_LEN, mbox, MBOX_LEN, (u8 *)ctx, sizeof ctx)
                           : kc3_shell_step((const u8 *)doms, sizeof doms, (u8 *)ctx, sizeof ctx);
        if (act == 0) break;
        if (cmd == 5) {
            if (act == 1) reset_all();
            else if (act == 2) {
                if (!shared_frame && !(shared_frame = frame_alloc(0xfd))) panic("shared frame");
                p64((u8 *)(uintptr_t)shared_frame, 0, PROBE_MAGIC);
            } else if (act == 3) {
                if (spawn_bench(2, (u32)ctx[6]) != (i64)ctx[5]) panic("probe domain index");
            } else if (act == 4) shoot_arm((unsigned)ctx[5]);
            else if (act == 5) sched_start_aps((u32)ctx[5], lapic_khz);
            else if (act == 6) ctx[8] = shoot_once((unsigned)ctx[5], &full[ctx[6]], &ipi[ctx[6]]);
            else if (act == 7) {
                unsigned np = (unsigned)ctx[6];
                if (!sched_stop_aps((u32)ctx[5])) panic("an AP did not stop its scheduler");
                i64 acks = kc2_shoot_verify_final(st, ST_LEN, (const u8 *)percpu, sizeof percpu, (i64)ncpu, (i64)np);
                if (acks < 0 || kc3_shell_shoot_caps(caps_all, sizeof caps_all, objs, OBJS_LEN, (i64)(2u | (np << 8))) != 0)
                    panic("probe re-armed after the final shootdown");
                for (unsigned d = 0; d < np; ++d)
                    if (g64(dom_pt(d), ((U_SHARED >> 12) & 511) * 8) != 0) panic("probe re-armed after the final shootdown");
                u64 shv[7] = {ncpu, np, ctx[7], ctx[13], (u64)acks, ctx[12], tsc_khz};
                memcpy(buf, shv, sizeof shv);
                i64 sn = kc2_fmt_shoot((u8 *)full, (i64)(ctx[7] * 8), (u8 *)ipi, (i64)(ctx[7] * 8), buf, sizeof buf);
                if (sn > 0) uart_write((const char *)buf, (size_t)sn);
            } else panic("stale TLB read after the shootdown acknowledgement");
            continue;
        }
        if (act == 1) emit_msg((i64)ctx[5]);
        else if (act == 2) reset_all();
        else if (act == 3) {
            if (spawn_bench(ctx[5], (u32)ctx[6]) != (i64)ctx[7] - 1 && ctx[7]) panic("witness domain index");
        } else if (act == 4) ctx[8] = (u64)run_domains(ctx[5], ctx[6], &ctx[13]);
        else if (act == 5) emit_fmt(4, st, ST_LEN, ctx + 24, 128, ctx + 40, 48);
        else if (act == 6) ctx[8] = *ctrl((unsigned)ctx[5], (unsigned)ctx[6]);
        else if (act == 7) {
            for (unsigned c = 0; c < ncpu; ++c) {
                u64 ct = c | (ctx[5] << 8);
                emit_fmt(6, st, ST_LEN, percpu, sizeof percpu, &ct, 8);
            }
        } else if (act == 8) {
            u64 av[3] = {a[4], a[5], a[6]};
            int pr = a[7] < ST_ND ? (int)a[7] : -1;
            i64 d = ctx[5] ? stage_spawn(a[0], a[1], -1, (u32)a[2], (u32)a[3], av, pr)
                           : dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1, (u32)a[2], (u32)a[3], av, pr);
            emit_fmt(5, doms, sizeof doms, &d, 8, 0, 0);
        } else if (act == 9) {
            emit_fmt(0, percpu, sizeof percpu, ctx + 40, 56, 0, 0);
            for (unsigned d = 0; d < ST_ND; ++d)
                if (doms[d].used) dom_report(d);
        } else if (act == 10) {
            u64 cr4;
            __asm__ volatile("mov %%cr4, %0" : "=r"(cr4));
            u64 meta[9] = {cr4, umip_cpuid_bit(), (u64)(*ctrl(3, 2) & 0xffffu), percpu[0].dirty_faults,
                           __atomic_load_n(&flag_leaks, __ATOMIC_RELAXED), cr4_prot_bits, ctx[8], U_SHARED, ncpu};
            emit_fmt(7, st, ST_LEN, meta, sizeof meta, 0, 0);
        }
    }
}

_Noreturn void shell_loop(void) {
    char line[256];
    u64 a[8];
    for (;;) {
        print("os> ");
        if (!uart_readline(line, sizeof line)) {
            emit_msg(8);
            continue;
        }
        i64 cmd = kcore_leaf_shell_parse_line((const u8 *)line, 256, (u8 *)a, sizeof a);
        if (cmd == 0) continue;
        if (cmd == 1) cmd_smp();
        else if (cmd == 2) cmd_prot();
        else if (cmd >= 3 && cmd <= 8) run_shell_fsm(cmd, a);
        else if (cmd == 9) cmd_irqs();
        else if (cmd == 10) cmd_gpuinput();
        else if (cmd == 11) {
            print("nmi-test: entering fatal handler\n");
            __asm__ volatile("int $2" ::: "memory");
            panic("NMI handler returned");
        } else if (cmd == 12) {
            print("halt\n");
            poweroff(0);
        } else emit_msg(cmd == 13 ? 6 : 7);
    }
}
