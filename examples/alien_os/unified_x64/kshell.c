/* AlienOS unified x86-64 kernel: COM1 shell trampoline. Command parsing, argument validation,
 * scheduling/shootdown/witness state machines and formatting live in MIR-verified Typed Alien-S. */
#include "kernel.h"

#define PROBE_MAGIC 0x5a5a5a5a5a5a5a5aull

static u64 shared_frame;

static u64 *ctrl(unsigned d, unsigned i) {
    u64 *w = dom_user_word(d, U_CTRL + 8ull * i);
    if (!w) panic("domain control page unmapped");
    return w;
}
static i64 shell_cap(u64 op_np) {
    u64 c[4] = {4, op_np, 0, 32};
    return kc4_core_op(caps_all, sizeof caps_all, objs, OBJS_LEN, (u8 *)c, sizeof c);
}
static i64 shell_op(u64 op, void *a, i64 alen, void *b, i64 blen, u64 x, u64 y) {
    u64 c[4] = {op, x, y, 34};
    return kc4_core_op((u8 *)a, alen, (u8 *)b, blen, (u8 *)c, sizeof c);
}

static void run_shell_fsm(i64 cmd, const u64 a[8]) {
    static const char *const sh_err[4] = {"probe domain did not run", "probe kept reading a revoked page",
                                          "unexpected probe fault record", "capability survived the revocation"};
    static u64 full[512], ipi[512];
    u64 ctx[64] = {(u64)cmd, 0, ncpu, lapic_khz};
    u8 buf[520];
    memcpy(ctx + 16, a, 64);
    for (i64 act; (act = kc4_shell_fsm((const u8 *)doms, sizeof doms, st, ST_LEN, (u8 *)ctx, sizeof ctx)) != 0;) {
        if (act == 1)
            emit_fmt(8, &ctx[5], 0, &ctx[5], 8, 0, 0);
        else if (act == 2) {
            dom_reap_all();
            st_reset();
        } else if (act == 3) {
            u64 av[3] = {ctx[5], 0, 0};
            i64 d = dom_spawn(img_bench, (u64)(img_bench_end - img_bench), -1, 0, (u32)ctx[6], av, -1);
            if (d < 0 || (ctx[7] && d != (i64)ctx[7] - 1)) panic("domain index");
        } else if (act == 4)
            ctx[8] = (u64)run_domains(ctx[5], ctx[6], &ctx[13]);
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
        } else if (act == 11) {
            if (!shared_frame && !(shared_frame = frame_alloc(0xfd))) panic("shared frame");
            p64((u8 *)(uintptr_t)shared_frame, 0, PROBE_MAGIC);
        } else if (act == 12) {
            u64 hw = ((xcr0_val & 4) ? AOS_HW_AVX : 0) | (xsave_mode ? AOS_HW_XSAVE : 0);
            spin_lock(&sched_lock);
            if (shell_cap(ctx[5] << 8) != 0) panic("shared-frame capability");
            for (unsigned d = 0; d < ctx[5]; ++d) {
                if (!dom_map_shared(d, shared_frame)) panic("map shared frame");
                *ctrl(d, 0) = *ctrl(d, 1) = 0;
                (void)shell_op(4, doms, sizeof doms, st, ST_LEN, d, hw);
            }
            spin_unlock(&sched_lock);
            for (unsigned d = 0; d < ctx[5]; ++d)
                kick_cpu(d + 1);
        } else if (act == 13) {
            p64(mbox, 24, ctx[5]);
            sched_start_aps((u32)ctx[5], lapic_khz);
        } else if (act == 14) {
            full[ctx[7]] = ctx[5];
            ipi[ctx[7]] = ctx[6];
        } else if (act == 15) {
            unsigned np = (unsigned)ctx[6];
            if (!sched_stop_aps((u32)ctx[5])) panic("an AP did not stop its scheduler");
            i64 acks = shell_op(2, st, ST_LEN, percpu, sizeof percpu, ncpu, np);
            if (acks < 0 || shell_cap(2u | ((u64)np << 8)) != 0) panic("probe re-armed after the final shootdown");
            for (unsigned d = 0; d < np; ++d)
                if (g64(dom_pt(d), ((U_SHARED >> 12) & 511) * 8) != 0)
                    panic("probe re-armed after the final shootdown");
            u64 shv[7] = {ncpu, np, ctx[7], ctx[13], (u64)acks, ctx[12], tsc_khz};
            memcpy(buf, shv, sizeof shv);
            p64(buf, 512, 17);
            i64 sn = kc4_core_op((u8 *)full, (i64)(ctx[7] * 8), (u8 *)ipi, (i64)(ctx[7] * 8), buf, sizeof buf);
            if (sn > 0) uart_write((const char *)buf, (size_t)sn);
        } else if (act == 21) {
            u64 t0 = rdtsc(), lim = 1000ull * tsc_khz;
            unsigned d = (unsigned)ctx[37];
            int fm = (int)ctx[38], ok = 0;
            for (;
                 !(ok = fm ? (__atomic_load_n((const u32 *)(st + ST_DOM(d) + D_STATE), __ATOMIC_ACQUIRE) == DS_FAULTED)
                           : (__atomic_load_n(ctrl(d, 0), __ATOMIC_ACQUIRE) >= 2)) &&
                 rdtsc() - t0 <= lim;)
                __asm__ volatile("pause");
            ctx[36] = (u64)ok;
        } else if (act == 22)
            panic(sh_err[ctx[37] & 3]);
        else if (act == 23)
            ctx[36] = rdtsc();
        else if (act == 24) {
            spin_lock(&sched_lock);
            for (unsigned d = 0; d < ctx[37]; ++d)
                if (tlb_unmap(dom_pt(d), PG, (i64)U_SHARED) != 0) panic("tlb_unmap");
            if (shell_cap(1) < 2) panic("obj_revoke_all");
        } else if (act == 25) {
            spin_unlock(&sched_lock);
            ctx[38] = rdtsc();
            i64 seq = tlb_shoot(mbox, MBOX_LEN, LAPIC, LAPIC_LEN, (i64)ctx[37], (i64)U_SHARED);
            if (seq < 0 || tlb_wait(mbox, MBOX_LEN, (i64)ctx[37], seq, 4000000000ll) < 0)
                panic("shootdown acknowledgement");
            ctx[36] = rdtsc();
        } else if (act == 26)
            ctx[36] = __atomic_load_n(ctrl((unsigned)ctx[37], 0), __ATOMIC_ACQUIRE);
        else if (act == 27) {
            unsigned d = (unsigned)ctx[37];
            u64 row[4] = {0, *ctrl(d, 0), *ctrl(d, 1),
                          (u64)cap_check(caps_all + d * CAPS_DOM, CAPS_DOM, objs, OBJS_LEN, CAP_SHARED, AOS_R_USE)};
            memcpy((u8 *)ctx + ctx[38], row, sizeof row);
        } else
            panic("stale TLB read after the shootdown acknowledgement");
    }
}
_Noreturn void shell_loop(void) {
    char line[256];
    u64 a[8];
    for (;;) {
        print("os> ");
        if (!uart_readline(line, sizeof line)) {
            i64 m = 8;
            emit_fmt(8, &m, 0, &m, 8, 0, 0);
            continue;
        }
        i64 cmd = shell_op(3, line, 256, a, sizeof a, 0, 0);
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
        } else {
            i64 m = cmd == 13 ? 6 : 7;
            emit_fmt(8, &m, 0, &m, 8, 0, 0);
        }
    }
}
