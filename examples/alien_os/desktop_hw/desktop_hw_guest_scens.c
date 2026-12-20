/* examples/alien_os/desktop_hw/desktop_hw_guest_scens.c -- Bare-metal KVM Scenarios A..I
 * (state machines, evaluators, vector tables & serial formatters live in freestanding Alien-S leaves). */
#include "desktop_hw_guest_internal.h"

_Static_assert(sizeof(DhwRing3Ctx) == 184u &&
               offsetof(DhwRing3Ctx, exited_clean) == 124u &&
               offsetof(DhwRing3Ctx, faulted) == 128u &&
               offsetof(DhwRing3Ctx, fault_vec) == 132u &&
               offsetof(DhwRing3Ctx, fault_cr2) == 136u &&
               offsetof(DhwRing3Ctx, fault_err) == 144u &&
               offsetof(DhwRing3Ctx, commit_count) == 160u &&
               offsetof(DhwRing3Ctx, app_exit_code) == 168u &&
               offsetof(DhwRing3Ctx, r0_df_nonzero) == 172u &&
               DHW_FB_GPA == 16777216ull && DHW_TPM_CRB_BASE == 4275306496ull &&
               (DHW_PF_WRITE | DHW_PF_USER) == 6u && DHW_VEC_PREEMPT == 32u &&
               DHW_EV_KEY == 1u && DHW_KEY_SYSRQ == 99u &&
               DHW_SCREEN_W == 1280u && DHW_SCREEN_H == 800u &&
               DHW_BLK_VFY_OK == 0 && DHW_BLK_VFY_IO_ERR == 1 &&
               DHW_BLK_VFY_TAMPER == 2 && DHW_BLK_VFY_ROLLBACK == 3 &&
               DHW_BLK_VFY_DIGEST_MISMATCH == 4 && DHW_BLK_STILL_BYTES == 1024u &&
               DHW_STRIP_PIC_APP_1200 == 0 && DHW_STRIP_PIC_APP_1202 == 1 &&
               DHW_STRIP_FILES_APP_1200 == 2 && DHW_STRIP_FILES_APP_1202 == 3 &&
               DHW_STRIP_LAUNCHER_1200 == 4 && DHW_STRIP_PIC_LNCH_1202 == 5 &&
               DHW_STRIP_FILES_LNCH_1202 == 6,
               "Scenario ABI structs and constants must match desktop_hw_guest_scens_leaves.aln");

/* Scenario A: Unlocked 1280x800 desktop scanout with real Ring-3 app commit + byte-exact TCB strip. */
void run_guest_scenario_a(void) {
    uint64_t tw = 0;
    (void)tpm_nv_ensure_wctr(&tw);
    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
    gpu_commit(DHW_TAG_UNLOCKED_A);

    uint64_t vals[6] = {
        r3_commits >= 1u ? 1ull : 0ull, fnv52_strip(), fnv52_full_fb(),
        count_app_nonblack(), mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_COUNT), r3_commits
    };
    serial_emit_fmt(0, 3, vals, 6u);
}

/* Scenario B: VirtIO-Input 400ms quiet-window consent (state machine in freestanding Alien leaf). */
void run_guest_scenario_b(uint32_t quiet_ms) {
    (void)draw_unlocked_desktop_apps();
    dim_app_area();
    draw_consent_overlay(0);
    draw_tcb_strip_preset(DHW_STRIP_CONSENT_1200);
    gpu_commit(DHW_TAG_CONSENT_PEND);

    uint64_t st[40];
    memset(st, 0, sizeof st);
    uint32_t ov_ms = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_CLOCK_MS);
    st[0] = ov_ms;
    st[1] = ov_ms;
    st[7] = quiet_ms;

    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;
    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        uint64_t ev[4] = {ev_type, ev_code, ev_val, ev_ms};
        int64_t act = dhw_aln_scen_b_step((uint8_t *)st, sizeof st, (const uint8_t *)ev, sizeof ev);
        if (act >= 1 && act <= 3) {
            uint64_t rv[2] = {(uint64_t)act, st[6]};
            serial_emit_fmt(0, 4, rv, 2u);
        } else if (act == 4) {
            draw_consent_overlay(1);
            draw_tcb_strip_preset(DHW_STRIP_CONSENT_1200);
            gpu_commit(DHW_TAG_CONSENT_ALLOW);
            uint64_t av[1] = {st[6]};
            serial_emit_fmt(0, 5, av, 1u);
        }
    }

    uint64_t vals[6] = {
        (st[3] >= 1ull && st[4] == 1ull) ? 1ull : 0ull, st[0], st[3], st[4], st[5], fnv52_strip()
    };
    serial_emit_fmt(0, 6, vals, 6u);
}

/* Scenario C: Live SAK trigger -> TPM 2.0 CRB NV + P8 wctr anti-rollback + 100% app blanking + LOCKED strip. */
void run_guest_scenario_c(void) {
    (void)draw_unlocked_desktop_apps();
    draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
    gpu_commit(DHW_TAG_UNLOCKED_A);
    uint64_t pre_nb = count_app_nonblack();

    int sak_seen = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;
    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_SYSRQ && ev_val == 1u) {
            sak_seen = 1;
            break;
        }
    }

    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0, tw0 = 0, tw1 = 0;
    int tpm_wr_rej = 0;
    int lock_ok = (sak_seen && pre_nb > 0ull)
                      ? execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej)
                      : 0;

    uint64_t vals[10] = {
        lock_ok ? 1ull : 0ull, pre_nb, w0, w1, rb, tw0, tw1, tpm_wr_rej ? 1ull : 0ull, blanked, fnv52_strip()
    };
    serial_emit_fmt(0, 7, vals, 10u);
}

/* Scenario D: Start locked (100% blanked), reject wrong/overflow passphrase, unlock & restore apps. */
void run_guest_scenario_d(void) {
    (void)draw_unlocked_desktop_apps();
    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0, tw0 = 0, tw1 = 0;
    int tpm_wr_rej = 0;
    int lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);

    uint64_t st[16];
    uint8_t scr[640];
    memset(st, 0, sizeof st);
    uint32_t r3_commits = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        uint64_t ev[3] = {ev_type, ev_code, ev_val};
        int64_t act = dhw_aln_scen_d_step((uint8_t *)st, sizeof st, (const uint8_t *)ev, sizeof ev,
                                          scr, sizeof scr);
        if (act == 1) {
            uint64_t lv[1] = {st[3]};
            serial_emit_fmt(0, 8, lv, 1u);
        } else if (act == 2 || act == 3) {
            uint64_t rv[2] = {st[3], (act == 3) ? 1ull : 0ull};
            serial_emit_fmt(0, 9, rv, 2u);
        } else if (act == 4) {
            r3_commits = draw_unlocked_desktop_apps();
            draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1202);
            gpu_commit(DHW_TAG_UNLOCKED_D);
        }
    }
    uint64_t unlock_rejects = st[3];
    uint64_t unlocked = st[4];
    secure_zero(st, sizeof st);
    secure_zero(scr, sizeof scr);

    uint64_t post_nb = count_app_nonblack();
    uint64_t vals[6] = {
        (lock_ok && unlock_rejects >= 1ull && unlocked == 1ull && r3_commits >= 1u && post_nb > 0ull) ? 1ull : 0ull,
        unlock_rejects, unlocked, post_nb, r3_commits, fnv52_strip()
    };
    serial_emit_fmt(0, 10, vals, 6u);
}

/* Scenario E: Adversarial Ring-3 CR3 #PF Containment + Cross-Restart TPM 2.0 CRB NV Rollback Rejection. */
void run_guest_scenario_e(uint32_t sealed_wctr) {
    if (sealed_wctr > 0u) {
        uint64_t tpm_wctr = 0;
        int ok_read = (tpm_startup_clear() == DHW_TPM_RC_SUCCESS &&
                       tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tpm_wctr) == DHW_TPM_RC_SUCCESS);
        int rejected = (ok_read && (uint64_t)sealed_wctr < tpm_wctr);
        uint64_t rv[3] = {sealed_wctr, tpm_wctr, ok_read ? 1ull : 0ull};
        serial_emit_fmt(1, rejected ? 0 : 1, rv, 3u);
        return;
    }

    uint64_t tw0 = 0, tw1 = 0;
    int tpm_ok = (tpm_nv_ensure_wctr(&tw0) == 0);
    int tpm_wr_rej = 0;
    if (tpm_ok) {
        tpm_wr_rej = (tpm_nv_try_write_u64(DHW_TPM_NV_WCTR_HANDLE, 0ull) == DHW_TPM_RC_NV_AUTHORIZATION);
        if (tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) != DHW_TPM_RC_SUCCESS ||
            tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) != DHW_TPM_RC_SUCCESS ||
            tw1 != tw0 + 1ull) {
            tpm_ok = 0;
        }
    }

    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
    uint64_t pre_fnv = fnv52_strip();
    uint64_t pre_full_fnv = fnv52_full_fb();

    int r_strip = run_ring3_domain(4u, ring3_rogue_app_strip, DHW_FB_GPA);
    uint64_t strip_pf = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_strip, 0, 0);
    uint32_t commit_strip_rej = g_r3_ctx.commit_rejects;
    uint32_t cr2_strip = (uint32_t)g_r3_ctx.fault_cr2;

    int r_tpm = run_ring3_domain(6u, ring3_rogue_app_tpm, DHW_TPM_CRB_BASE);
    uint64_t tpm_pf = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_tpm, 1, 0);
    uint32_t cr2_tpm = (uint32_t)g_r3_ctx.fault_cr2;

    int r_ss = run_ring3_domain(4u, ring3_rogue_app_ss, 0ull);
    uint64_t ss_pf = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_ss, 2, (int64_t)read_rflags());

    int r_std = run_ring3_domain(4u, ring3_rogue_app_std, 0ull);
    uint64_t df_clean = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_std, 3, (int64_t)read_rflags());

    int r_wr = run_ring3_domain(6u, ring3_app_write_canary, DHW_APP_SURF_VA);
    uint64_t tramp_ok = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_wr, 4, 0);
    uint32_t scrub_rem = *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA |
                         *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA;
    *(volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA = 0xCAFEBABEu;
    *(volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA = 0xCAFEBABEu;
    int r_rd = run_ring3_domain(4u, ring3_app_read_canary, DHW_APP_SURF_VA);
    uint64_t rd_ok = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_rd, 4, 0);
    secure_zero((void *)(uintptr_t)DHW_DOM0_SURF_GPA, 4096u);
    secure_zero((void *)(uintptr_t)DHW_DOM0_STACK_GPA, 4096u);

    int r_clip = run_ring3_domain_ex(4u, ring3_rogue_app_clip, DHW_APP_SURF_VA, 0u, 625000u);
    uint64_t clip_rej_12 = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_clip, 5, 0);
    uint32_t r0_clip_rej_12 = g_r3_ctx.commit_rejects;
    int r_blk = run_ring3_domain_ex(4u, ring3_rogue_app_commit_blocked, DHW_APP_SURF_VA, 1u, 625000u);
    uint64_t clip_rej_3 = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_blk, 5, 0);
    uint32_t r0_clip_rej_3 = g_r3_ctx.commit_rejects;
    uint64_t post_full_fnv = fnv52_full_fb();

    uint32_t t_pre0 = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_WALL_MS);
    int r_hang = run_ring3_domain_ex(4u, ring3_rogue_app_hang, 0ull, 0u, 625000u);
    uint32_t t_pre1 = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_WALL_MS);
    uint32_t preempt_ms = (t_pre1 >= t_pre0) ? (t_pre1 - t_pre0) : 0u;
    uint32_t preempt_vec = g_r3_ctx.fault_vec;
    uint64_t preempt_ok = (uint64_t)dhw_aln_scen_e_check_run((const uint8_t *)&g_r3_ctx, sizeof g_r3_ctx, r_hang, 6, preempt_ms);

    uint64_t post_fnv = fnv52_strip();
    uint32_t cr4_val = (uint32_t)read_cr4();
    gpu_commit(DHW_TAG_ROGUE_E);

    uint64_t ein[32] = {
        (uint64_t)tpm_ok, (uint64_t)tpm_wr_rej, tw0, tw1, r3_commits, pre_fnv, pre_full_fnv,
        strip_pf, commit_strip_rej, cr2_strip, tpm_pf, cr2_tpm, ss_pf, df_clean,
        tramp_ok, scrub_rem, rd_ok, clip_rej_12, r0_clip_rej_12, clip_rej_3, r0_clip_rej_3,
        post_full_fnv, preempt_ok, preempt_vec, preempt_ms, post_fnv, cr4_val
    };
    uint64_t eout[23];
    memset(eout, 0, sizeof eout);
    if (dhw_aln_scen_e_eval((const uint8_t *)ein, sizeof ein, (uint8_t *)eout, sizeof eout) < 0) {
        serial_puts("DESKTOP_HW_ERR scen_e_eval_failed\n");
        return;
    }
    serial_emit_fmt(1, 2, eout, 23u);
}

/* Scenario F: Live VirtIO-Input mouse pointer + click hit-test confinement via REAL Alien dhw_aln_ptr_route! */
void run_guest_scenario_f(void) {
    (void)draw_unlocked_desktop_apps();
    draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
    gpu_commit(DHW_TAG_PTR_F);

    uint64_t st[8];
    int64_t pargs[10];
    memset(st, 0, sizeof st);
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        uint64_t ev[3] = {ev_type, ev_code, ev_val};
        int64_t act = dhw_aln_scen_f_step((uint8_t *)st, sizeof st, (const uint8_t *)ev, sizeof ev,
                                          (uint8_t *)pargs, sizeof pargs);
        if (act == 1) {
            dim_app_area();
            draw_consent_overlay(0);
            draw_tcb_strip_preset(DHW_STRIP_CONSENT_1200);
            gpu_commit(DHW_TAG_CONSENT_PEND);
        } else if (act == 2) {
            uint32_t w0 = 0, w1 = 0, rb = 0;
            uint64_t blanked = 0, tw0 = 0, tw1 = 0;
            int tpm_wr_rej = 0;
            (void)execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);
        } else if (act == 3) {
            uint64_t route = (uint64_t)dhw_aln_ptr_route((const uint8_t *)pargs, sizeof pargs);
            uint64_t rec[3] = {999ull, route, 0ull};
            (void)dhw_aln_scen_f_step((uint8_t *)st, sizeof st, (const uint8_t *)rec, sizeof rec,
                                      (uint8_t *)pargs, sizeof pargs);
            uint64_t rv[16] = {
                st[3], st[0], st[1], st[2], st[7],
                (uint64_t)pargs[0], (uint64_t)pargs[1], (uint64_t)pargs[2], (uint64_t)pargs[3], (uint64_t)pargs[4],
                (uint64_t)pargs[5], (uint64_t)pargs[6], (uint64_t)pargs[7], (uint64_t)pargs[8], (uint64_t)pargs[9],
                route
            };
            serial_emit_fmt(1, 3, rv, 16u);
        }
    }

    uint64_t vals[6] = {st[3] >= 5ull ? 1ull : 0ull, st[3], st[4], st[5], st[6], fnv52_strip()};
    serial_emit_fmt(1, 4, vals, 6u);
}

/* Scenario G: Live bare-metal Ring-0 execution of all 5 freestanding Alien-compiled decision leaves. */
void run_guest_scenario_g(uint32_t emit_canon_flush) {
    int64_t vec[29];
    uint64_t gok[5] = {1, 1, 1, 1, 1};
    for (int64_t g = 0; g < 5; ++g) {
        for (int64_t i = 0; i < 4; ++i) {
            int64_t exp = dhw_aln_scen_g_vec((uint8_t *)vec, sizeof vec, g, i);
            int64_t got = (g == 0) ? dhw_aln_ptr_route((const uint8_t *)vec, 80u)
                        : (g == 1) ? dhw_aln_layer_allowed(vec[0], vec[1], vec[2], vec[3])
                        : (g == 2) ? dhw_aln_burn_allowed((const uint8_t *)vec, 104u)
                        : (g == 3) ? dhw_aln_dag_acquire_ok(vec[0], vec[1], vec[2])
                                   : dhw_aln_commit_check((const uint8_t *)vec, 232u);
            if (got != exp) gok[g] = 0;
        }
    }
    int custody_ok = dhw_ring0_test_slice_custody(emit_canon_flush != 0u ? 1 : 0);
    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
    gpu_commit(DHW_TAG_LEAVES_G);

    uint64_t ok = (gok[0] && gok[1] && gok[2] && gok[3] && gok[4] && custody_ok && r3_commits >= 1u) ? 1ull : 0ull;
    uint64_t vals[10] = {
        ok, gok[0], gok[1], gok[2], gok[3], gok[4], r3_commits,
        fnv52_strip(), fnv52_full_fb(), custody_ok ? 1ull : 0ull
    };
    serial_emit_fmt(2, 0, vals, 10u);
}

/* Scenario H: VirtIO-Blk persistent storage bound to TPM 2.0 CRB NV epoch + tamper/rollback fail-closed. */
void run_guest_scenario_h(uint32_t blk_op) {
    if (blk_op == DHW_BLK_OP_WRITE) {
        uint64_t nv_ep = 0;
        uint32_t writes = 0, flushes = 0;
        int rc = blk_write_persisted_still(&nv_ep, &writes, &flushes);
        uint32_t r3_commits = draw_unlocked_desktop_apps();
        draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
        gpu_commit(DHW_TAG_BLK_H);
        uint64_t vals[6] = {
            (rc == 0 && nv_ep >= 2ull && writes >= 3u && flushes >= 1u && r3_commits >= 1u) ? 1ull : 0ull,
            nv_ep, writes, flushes, fnv52_strip(), fnv52_full_fb()
        };
        serial_emit_fmt(2, 1, vals, 6u);
        return;
    }
    if (blk_op == DHW_BLK_OP_ROLLBACK_BUMP) {
        uint64_t tw0 = 0, tw1 = 0;
        uint64_t ok = (tpm_nv_ensure_wctr(&tw0) == 0 &&
                       tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) == DHW_TPM_RC_SUCCESS &&
                       tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) == DHW_TPM_RC_SUCCESS &&
                       tw1 == tw0 + 1ull) ? 1ull : 0ull;
        uint64_t vals[3] = {ok, tw0, tw1};
        serial_emit_fmt(2, 2, vals, 3u);
        return;
    }
    /* Default: DHW_BLK_OP_VERIFY (cold reboot verification or adversarial tamper/rollback check). */
    uint64_t nv_ep = 0, tpm_ep = 0;
    uint32_t plen = 0;
    int vrc = blk_verify_persisted_still(&nv_ep, &tpm_ep, &plen);
    if (vrc == DHW_BLK_VFY_OK) {
        uint32_t r3_commits = draw_unlocked_desktop_apps();
        draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
        gpu_commit(DHW_TAG_BLK_H);
        uint64_t vals[6] = {nv_ep, tpm_ep, plen, r3_commits, fnv52_strip(), fnv52_full_fb()};
        serial_emit_fmt(2, 3, vals, 6u);
    } else {
        uint64_t vals[3] = {(uint64_t)vrc, nv_ep, tpm_ep};
        serial_emit_fmt(2, 4, vals, 3u);
    }
}

static void scen_i_do_lock(uint64_t st[28], uint32_t sak_gen, uint32_t interactive_flags) {
    if ((interactive_flags & DHW_IFLAG_SPIN_ON_SAK) != 0u) {
        /* Deliberate spinning guest for VMM 500 ms lock watchdog test. */
        for (;;) __asm__ volatile("pause" : : : "memory");
    }
    /* Unconditional lock teardown: reset all focus/routing/window/passphrase locals. */
    (void)dhw_aln_scen_i_lock((uint8_t *)st, 224u, (int64_t)sak_gen);
    (void)blank_app_region_100pct();
    draw_tcb_strip_preset(DHW_STRIP_LOCKED_1201);
    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LOCK_GEN, sak_gen);
    gpu_commit(DHW_TAG_LOCKED_C);
}

static void scen_i_flush(uint32_t ev_seq, uint32_t acked_sak, uint32_t tag) {
    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LAST_EV_SEQ, ev_seq);
    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_SAK_GEN, acked_sak);
    gpu_commit(tag);
}

/* Scenario I: Trusted-VMM interactive fixture loop with generation-bound atomic CLAIM and priority SAK latch. */
void run_guest_scenario_i(uint32_t interactive_flags) {
    uint64_t st[28];
    uint8_t scr[640];
    memset(st, 0, sizeof st);
    st[2] = 6ull; /* focus_dom = 6 (AlienPic) */

    /* Poll SAK latch BEFORE emitting the initial unlocked frame. */
    uint32_t boot_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_SAK_LATCH);
    if (boot_sak != 0u) {
        scen_i_do_lock(st, boot_sak, interactive_flags);
    } else {
        /* Initial unlocked desktop frame (labeled EV-F KVM fixture). */
        (void)draw_unlocked_desktop_apps_kind(1);
        draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1200);
        scen_i_flush(0u, 0u, DHW_TAG_UNLOCKED_A);
    }

    for (;;) {
        /* 1. Priority SAK latch check BEFORE claiming any ordinary FIFO event or timer redraw. */
        uint32_t pre_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_SAK_LATCH);
        if (pre_sak != (uint32_t)st[0]) {
            scen_i_do_lock(st, pre_sak, interactive_flags);
            continue;
        }
        /* 1b. Timer-driven ordinary redraw with NO claimed input event (ev_seq == 0). */
        if (mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_TIMER_TICK) != 0u) {
            uint64_t tev[6] = {998ull, 0, 0, 0, 0, 0};
            if (dhw_aln_scen_i_step((uint8_t *)st, sizeof st, (const uint8_t *)tev, sizeof tev,
                                    scr, sizeof scr) == 1) {
                draw_tcb_strip_preset((int)st[26]);
                scen_i_flush(0u, (uint32_t)st[0], DHW_TAG_UNLOCKED_A);
            }
            continue;
        }
        /* 2. Atomic single-exit CLAIM into claimed_ev latch. */
        mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_CLAIM, 1u);
        if ((mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_STATUS) & DHW_INP_ST_CLAIMED) == 0u) {
            __asm__ volatile("pause" : : : "memory");
            continue;
        }
        uint32_t ev_type = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TYPE);
        uint32_t ev_code = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_CODE);
        uint32_t ev_val = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_VAL);
        (void)mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TIME_MS);
        uint32_t ev_seq = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_SEQ);
        uint32_t ev_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_SAK_GEN);
        uint32_t post_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_SAK_LATCH);
        uint64_t ev[6] = {ev_type, ev_code, ev_val, ev_seq, ev_sak, post_sak};
        int64_t act = dhw_aln_scen_i_step((uint8_t *)st, sizeof st, (const uint8_t *)ev, sizeof ev,
                                          scr, sizeof scr);
        if (act == 2) {
            mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_ROUTE_COMMIT, ev_sak);
        } else if (act == 3) {
            (void)draw_unlocked_desktop_apps_kind(1);
            draw_tcb_strip_preset(DHW_STRIP_PIC_APP_1202);
            scen_i_flush(ev_seq, (uint32_t)st[0], DHW_TAG_UNLOCKED_D);
        } else if (act == 4) {
            int64_t route = dhw_aln_ptr_route((const uint8_t *)&st[16], 80u);
            uint64_t rev[6] = {999ull, (uint64_t)route, 0, 0, 0, 0};
            if (dhw_aln_scen_i_step((uint8_t *)st, sizeof st, (const uint8_t *)rev, sizeof rev,
                                    scr, sizeof scr) == 1) {
                draw_tcb_strip_preset((int)st[26]);
                scen_i_flush(ev_seq, (uint32_t)st[0], DHW_TAG_PTR_F);
            }
        }
    }
}
