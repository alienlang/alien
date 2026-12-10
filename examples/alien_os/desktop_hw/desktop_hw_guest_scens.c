/* examples/alien_os/desktop_hw/desktop_hw_guest_scens.c -- Bare-metal KVM Scenarios A..H */
#include "desktop_hw_guest_internal.h"

/* Scenario A: Unlocked 1280x800 desktop scanout with real Ring-3 app commit + byte-exact TCB strip. */
void run_guest_scenario_a(void) {
    uint64_t tw = 0;
    (void)tpm_nv_ensure_wctr(&tw);
    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_UNLOCKED_A);

    uint64_t sfnv = fnv52_strip();
    uint64_t ffnv = fnv52_full_fb();
    uint64_t app_nb = count_app_nonblack();
    uint32_t flushes = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_COUNT);
    serial_puts("DESKTOP_HW_SCEN_A ok=");
    serial_put_u64(r3_commits >= 1u ? 1u : 0u);
    serial_puts(" w=1280 h=800 strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts(" full_fnv=");
    serial_put_u64(ffnv);
    serial_puts(" app_nonblack=");
    serial_put_u64(app_nb);
    serial_puts(" flushes=");
    serial_put_u64(flushes);
    serial_puts(" r3_dom=6 r3_commits=");
    serial_put_u64(r3_commits);
    serial_puts("\n");
}

static int has_competing_key_held(const uint8_t key_held[256], uint32_t allow_code) {
    for (uint32_t k = 0; k < 256u; ++k) {
        if (k != allow_code && key_held[k] != 0u) return 1;
    }
    return 0;
}

/* Scenario B: VirtIO-Input 400ms quiet-window consent inside guest. */
void run_guest_scenario_b(uint32_t quiet_ms) {
    (void)draw_unlocked_desktop_apps();
    dim_app_area();
    draw_consent_overlay(0);
    draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
    gpu_commit(DHW_TAG_CONSENT_PEND);

    uint32_t overlay_commit_ms = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_CLOCK_MS);
    uint32_t last_anchor_ms = overlay_commit_ms;
    int have_focus_anchor = 0;
    uint8_t key_held[256];
    memset(key_held, 0, sizeof(key_held));

    uint32_t premature_rejects = 0;
    uint32_t allow_commits = 0;
    uint32_t allow_elapsed_ms = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
            uint32_t dt = (ev_ms >= last_anchor_ms) ? (ev_ms - last_anchor_ms) : 0u;
            uint32_t dt_ov = (ev_ms >= overlay_commit_ms) ? (ev_ms - overlay_commit_ms) : 0u;
            if (!have_focus_anchor) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=no_focus_anchor elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (ev_ms < overlay_commit_ms || dt < quiet_ms || dt_ov < quiet_ms) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=quiet_window elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (has_competing_key_held(key_held, DHW_KEY_ENTER)) {
                ++premature_rejects;
                serial_puts("DESKTOP_HW_CONSENT_REJECT reason=competing_held elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            } else if (allow_commits == 0u) {
                ++allow_commits;
                allow_elapsed_ms = dt;
                draw_consent_overlay(1);
                draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
                gpu_commit(DHW_TAG_CONSENT_ALLOW);
                serial_puts("DESKTOP_HW_CONSENT_ALLOW elapsed_ms=");
                serial_put_u64(dt);
                serial_puts("\n");
            }
            key_held[DHW_KEY_ENTER] = 1u;
            if (ev_ms > last_anchor_ms) last_anchor_ms = ev_ms;
        } else {
            if (ev_type == DHW_EV_KEY) {
                if (ev_code == DHW_KEY_TAB) have_focus_anchor = 1;
                if (ev_code < 256u) key_held[ev_code] = (ev_val != 0u) ? 1u : 0u;
            }
            if (ev_ms > last_anchor_ms) last_anchor_ms = ev_ms;
        }
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_B ok=");
    serial_put_u64((premature_rejects >= 1u && allow_commits == 1u) ? 1u : 0u);
    serial_puts(" overlay_commit_ms=");
    serial_put_u64(overlay_commit_ms);
    serial_puts(" premature_rejects=");
    serial_put_u64(premature_rejects);
    serial_puts(" allow_commits=");
    serial_put_u64(allow_commits);
    serial_puts(" allow_elapsed_ms=");
    serial_put_u64(allow_elapsed_ms);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

/* Scenario C: Live SAK trigger -> TPM 2.0 CRB NV + P8 wctr anti-rollback + 100% app blanking + LOCKED strip. */
void run_guest_scenario_c(void) {
    (void)draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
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
    int lock_ok = 0;
    if (sak_seen && pre_nb > 0ull) {
        lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_C ok=");
    serial_put_u64(lock_ok ? 1u : 0u);
    serial_puts(" pre_nonblack=");
    serial_put_u64(pre_nb);
    serial_puts(" wctr_before=");
    serial_put_u64(w0);
    serial_puts(" wctr_after=");
    serial_put_u64(w1);
    serial_puts(" rollback_rejects=");
    serial_put_u64(rb);
    serial_puts(" tpm_wctr_before=");
    serial_put_u64(tw0);
    serial_puts(" tpm_wctr_after=");
    serial_put_u64(tw1);
    serial_puts(" tpm_nv_wr_rej=");
    serial_put_u64(tpm_wr_rej ? 1u : 0u);
    serial_puts(" blanked_px=");
    serial_put_u64(blanked);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

#define DHW_MAX_UNLOCK_ATTEMPTS 8u

/* Scenario D: Start locked (100% blanked), reject wrong/overflow passphrase, unlock on valid passphrase & restore apps. */
void run_guest_scenario_d(void) {
    (void)draw_unlocked_desktop_apps();
    uint32_t w0 = 0, w1 = 0, rb = 0;
    uint64_t blanked = 0, tw0 = 0, tw1 = 0;
    int tpm_wr_rej = 0;
    int lock_ok = execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);

    uint8_t pass_buf[64];
    size_t pass_len = 0;
    int pass_overflow = 0;
    int locked_out = 0;
    uint32_t unlock_rejects = 0;
    int unlocked = 0;
    uint32_t r3_commits = 0;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_EV_CHAR && ev_val == 1u) {
            if (pass_len < sizeof(pass_buf)) {
                pass_buf[pass_len++] = (uint8_t)(ev_code & 0xFFu);
            } else {
                pass_overflow = 1;
            }
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
            if (!unlocked) {
                if (locked_out || unlock_rejects >= DHW_MAX_UNLOCK_ATTEMPTS) {
                    locked_out = 1;
                    ++unlock_rejects;
                    serial_puts("DESKTOP_HW_UNLOCK_LOCKOUT attempt=");
                    serial_put_u64(unlock_rejects);
                    serial_puts("\n");
                } else if (pass_overflow == 0 && passphrase_matches(pass_buf, pass_len)) {
                    unlocked = 1;
                    r3_commits = draw_unlocked_desktop_apps();
                    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:02");
                    gpu_commit(DHW_TAG_UNLOCKED_D);
                } else {
                    ++unlock_rejects;
                    if (unlock_rejects >= DHW_MAX_UNLOCK_ATTEMPTS) locked_out = 1;
                    serial_puts("DESKTOP_HW_UNLOCK_REJECT attempt=");
                    serial_put_u64(unlock_rejects);
                    if (pass_overflow) serial_puts(" reason=overflow");
                    serial_puts("\n");
                }
            }
            secure_zero(pass_buf, sizeof(pass_buf));
            pass_len = 0;
            pass_overflow = 0;
        }
    }
    secure_zero(pass_buf, sizeof(pass_buf));

    uint64_t post_nb = count_app_nonblack();
    uint64_t sfnv = fnv52_strip();
    int ok = (lock_ok && unlock_rejects >= 1u && unlocked == 1 && r3_commits >= 1u && post_nb > 0ull);
    serial_puts("DESKTOP_HW_SCEN_D ok=");
    serial_put_u64(ok ? 1u : 0u);
    serial_puts(" unlock_rejects=");
    serial_put_u64(unlock_rejects);
    serial_puts(" unlocked=");
    serial_put_u64(unlocked ? 1u : 0u);
    serial_puts(" post_nonblack=");
    serial_put_u64(post_nb);
    serial_puts(" r3_commits=");
    serial_put_u64(r3_commits);
    serial_puts(" strip_fnv=");
    serial_put_u64(sfnv);
    serial_puts("\n");
}

/* Scenario E: Adversarial Ring-3 CR3 #PF Containment + Cross-Restart TPM 2.0 CRB NV Rollback Rejection. */
void run_guest_scenario_e(uint32_t sealed_wctr) {
    if (sealed_wctr > 0u) {
        uint64_t tpm_wctr = 0;
        int ok_read = (tpm_startup_clear() == DHW_TPM_RC_SUCCESS &&
                       tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tpm_wctr) == DHW_TPM_RC_SUCCESS);
        int rejected = (ok_read && (uint64_t)sealed_wctr < tpm_wctr);
        if (rejected) {
            serial_puts("DESKTOP_HW_TPM_NV_ROLLBACK sealed_wctr=");
            serial_put_u64(sealed_wctr);
            serial_puts(" tpm_wctr=");
            serial_put_u64(tpm_wctr);
            serial_puts(" rc=TPM_NV_ROLLBACK\n");
        } else {
            serial_puts("DESKTOP_HW_TPM_NV_CHECK ok_read=");
            serial_put_u64(ok_read ? 1u : 0u);
            serial_puts(" sealed_wctr=");
            serial_put_u64(sealed_wctr);
            serial_puts(" tpm_wctr=");
            serial_put_u64(tpm_wctr);
            serial_puts("\n");
        }
        serial_puts("DESKTOP_HW_SCEN_E_ROLLBACK ok=");
        serial_put_u64(rejected ? 1u : 0u);
        serial_puts(" rejected=");
        serial_put_u64(rejected ? 1u : 0u);
        serial_puts(" sealed_wctr=");
        serial_put_u64(sealed_wctr);
        serial_puts(" tpm_wctr=");
        serial_put_u64(tpm_wctr);
        serial_puts("\n");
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
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    uint64_t pre_fnv = fnv52_strip();
    uint64_t pre_full_fnv = fnv52_full_fb();

    int r_strip = run_ring3_domain(4u, ring3_rogue_app_strip, DHW_FB_GPA);
    int strip_pf = (r_strip < 0 && g_r3_ctx.faulted && g_r3_ctx.fault_vec == 14u &&
                    g_r3_ctx.fault_cr2 == DHW_FB_GPA &&
                    (g_r3_ctx.fault_err & (DHW_PF_USER | DHW_PF_WRITE)) == (DHW_PF_USER | DHW_PF_WRITE));
    uint32_t commit_strip_rej = g_r3_ctx.commit_rejects;
    uint32_t cr2_strip = (uint32_t)g_r3_ctx.fault_cr2;

    int r_tpm = run_ring3_domain(6u, ring3_rogue_app_tpm, DHW_TPM_CRB_BASE);
    int tpm_pf = (r_tpm < 0 && g_r3_ctx.faulted && g_r3_ctx.fault_vec == 14u &&
                  g_r3_ctx.fault_cr2 == DHW_TPM_CRB_BASE &&
                  (g_r3_ctx.fault_err & (DHW_PF_USER | DHW_PF_WRITE)) == (DHW_PF_USER | DHW_PF_WRITE));
    uint32_t cr2_tpm = (uint32_t)g_r3_ctx.fault_cr2;

    int r_ss = run_ring3_domain(4u, ring3_rogue_app_ss, 0ull);
    int ss_pf = (r_ss < 0 && g_r3_ctx.faulted && g_r3_ctx.fault_vec == 12u &&
                 g_r3_ctx.r0_df_nonzero == 0u && (read_rflags() & 0x400ull) == 0ull);

    int r_std = run_ring3_domain(4u, ring3_rogue_app_std, 0ull);
    int df_clean = (r_std == 0 && g_r3_ctx.exited_clean && g_r3_ctx.r0_df_nonzero == 0u &&
                    (read_rflags() & 0x400ull) == 0ull);

    int r_wr = run_ring3_domain(6u, ring3_app_write_canary, DHW_APP_SURF_VA);
    int tramp_ok = (r_wr == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u);
    uint32_t scrub_rem = *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA |
                         *(const volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA;
    *(volatile uint32_t *)(uintptr_t)DHW_DOM0_SURF_GPA = 0xCAFEBABEu;
    *(volatile uint32_t *)(uintptr_t)DHW_DOM0_STACK_GPA = 0xCAFEBABEu;
    int r_rd = run_ring3_domain(4u, ring3_app_read_canary, DHW_APP_SURF_VA);
    secure_zero((void *)(uintptr_t)DHW_DOM0_SURF_GPA, 4096u);
    secure_zero((void *)(uintptr_t)DHW_DOM0_STACK_GPA, 4096u);
    int dom_iso = (tramp_ok && scrub_rem == 0u &&
                   r_rd == 0 && g_r3_ctx.exited_clean && g_r3_ctx.app_exit_code == 0u);

    int r_clip = run_ring3_domain_ex(4u, ring3_rogue_app_clip, DHW_APP_SURF_VA, 0u, 625000u);
    uint32_t clip_rej_12 = (r_clip == 0 && g_r3_ctx.exited_clean && g_r3_ctx.commit_count == 0u)
                           ? g_r3_ctx.app_exit_code : 0u;
    uint32_t r0_clip_rej_12 = g_r3_ctx.commit_rejects;
    int r_blk = run_ring3_domain_ex(4u, ring3_rogue_app_commit_blocked, DHW_APP_SURF_VA, 1u, 625000u);
    uint32_t clip_rej_3 = (r_blk == 0 && g_r3_ctx.exited_clean && g_r3_ctx.commit_count == 0u)
                          ? g_r3_ctx.app_exit_code : 0u;
    uint32_t r0_clip_rej_3 = g_r3_ctx.commit_rejects;
    uint32_t clip_rej = clip_rej_12 + clip_rej_3;
    int clip_ok = (clip_rej == 3u && r0_clip_rej_12 == 2u && r0_clip_rej_3 == 1u);
    uint64_t post_full_fnv = fnv52_full_fb();
    int fb_intact = (post_full_fnv == pre_full_fnv);

    uint32_t t_pre0 = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_WALL_MS);
    int r_hang = run_ring3_domain_ex(4u, ring3_rogue_app_hang, 0ull, 0u, 625000u);
    uint32_t t_pre1 = mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_WALL_MS);
    uint32_t preempt_ms = (t_pre1 >= t_pre0) ? (t_pre1 - t_pre0) : 0u;
    uint32_t preempt_vec = g_r3_ctx.fault_vec;
    int preempt_ok = (r_hang < 0 && g_r3_ctx.faulted && preempt_vec == DHW_VEC_PREEMPT && preempt_ms < 50u);

    uint64_t post_fnv = fnv52_strip();
    int strip_intact = (post_fnv == pre_fnv);
    uint32_t cr4_val = (uint32_t)read_cr4();
    gpu_commit(DHW_TAG_ROGUE_E);

    int ok = (tpm_ok && tpm_wr_rej && r3_commits >= 1u &&
              strip_pf && tpm_pf && commit_strip_rej >= 1u && strip_intact &&
              ss_pf && df_clean && dom_iso && tramp_ok && clip_ok && fb_intact && preempt_ok);
    serial_puts("DESKTOP_HW_SCEN_E ok="); serial_put_u64(ok ? 1u : 0u);
    serial_puts(" r3_commits="); serial_put_u64(r3_commits);
    serial_puts(" strip_pf="); serial_put_u64(strip_pf ? 1u : 0u);
    serial_puts(" tpm_pf="); serial_put_u64(tpm_pf ? 1u : 0u);
    serial_puts(" ss_pf="); serial_put_u64(ss_pf ? 1u : 0u);
    serial_puts(" df_clean="); serial_put_u64(df_clean ? 1u : 0u);
    serial_puts(" dom_iso="); serial_put_u64(dom_iso ? 1u : 0u);
    serial_puts(" tramp_ok="); serial_put_u64(tramp_ok ? 1u : 0u);
    serial_puts(" clip_rej="); serial_put_u64(clip_rej);
    serial_puts(" fb_intact="); serial_put_u64(fb_intact ? 1u : 0u);
    serial_puts(" preempt_ok="); serial_put_u64(preempt_ok ? 1u : 0u);
    serial_puts(" preempt_vec="); serial_put_u64(preempt_vec);
    serial_puts(" preempt_ms="); serial_put_u64(preempt_ms);
    serial_puts(" cr4="); serial_put_hex32(cr4_val);
    serial_puts(" cr2_strip="); serial_put_hex32(cr2_strip);
    serial_puts(" cr2_tpm="); serial_put_hex32(cr2_tpm);
    serial_puts(" commit_strip_rej="); serial_put_u64(commit_strip_rej);
    serial_puts(" strip_intact="); serial_put_u64(strip_intact ? 1u : 0u);
    serial_puts(" tpm_wctr_before="); serial_put_u64(tw0);
    serial_puts(" tpm_wctr_after="); serial_put_u64(tw1);
    serial_puts(" tpm_nv_wr_rej="); serial_put_u64(tpm_wr_rej ? 1u : 0u);
    serial_puts(" strip_fnv="); serial_put_u64(post_fnv);
    serial_puts(" full_fnv="); serial_put_u64(post_full_fnv);
    serial_puts("\n");
}

/* Scenario F: Live VirtIO-Input mouse pointer + click hit-test confinement via REAL Alien dhw_aln_ptr_route! */
void run_guest_scenario_f(void) {
    (void)draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_PTR_F);

    int32_t cur_x = 0, cur_y = 0;
    uint32_t mode = 0u;
    uint32_t click_id = 0u;
    uint32_t display_cnt = 0u;
    uint32_t owner_cnt = 0u;
    uint32_t drop_cnt = 0u;
    uint32_t ev_type = 0, ev_code = 0, ev_val = 0, ev_ms = 0;

    while (poll_input_event(&ev_type, &ev_code, &ev_val, &ev_ms)) {
        if (ev_type == DHW_INP_PTR_MOVE) {
            cur_x = (int32_t)ev_code;
            cur_y = (int32_t)ev_val;
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_E && ev_val == 1u) {
            mode = 1u;
            dim_app_area();
            draw_consent_overlay(0);
            draw_tcb_strip(1, "Secure: Photo Picker", "AlienFiles for AlienPic", idle_slots, "12:00");
            gpu_commit(DHW_TAG_CONSENT_PEND);
        } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_SYSRQ && ev_val == 1u) {
            mode = 2u;
            uint32_t w0 = 0, w1 = 0, rb = 0;
            uint64_t blanked = 0, tw0 = 0, tw1 = 0;
            int tpm_wr_rej = 0;
            (void)execute_guest_lock_barrier(&w0, &w1, &rb, &blanked, &tw0, &tw1, &tpm_wr_rej);
        } else if (ev_type == DHW_INP_PTR_BTN && ev_val == 1u) {
            ++click_id;
            uint32_t raw_auth = (ev_code & DHW_PTR_AUTH_BIT) ? 1u : 0u;
            int oob = (cur_x < 0 || cur_x >= (int32_t)DHW_SCREEN_W ||
                       cur_y < 0 || cur_y >= (int32_t)DHW_SCREEN_H);
            uint32_t eff_auth = (raw_auth && !oob && mode != 2u) ? 1u : 0u;
            uint32_t in_strip = (!oob && cur_y < (int32_t)DHW_STRIP_H) ? 1u : 0u;
            uint32_t secure_mode = (mode == 1u || mode == 2u) ? 1u : 0u;
            int in_pic_decor = (!oob && mode != 2u && cur_x >= 80 && cur_x < 540 && cur_y >= 92 && cur_y < 120);
            int in_pic_client = (!oob && mode != 2u && cur_x >= 80 && cur_x < 540 && cur_y >= 120 && cur_y < 440);
            int in_files_decor = (!oob && mode != 2u && cur_x >= 600 && cur_x < 1180 && cur_y >= 130 && cur_y < 158);
            int in_files_client = (!oob && mode != 2u && cur_x >= 600 && cur_x < 1180 && cur_y >= 158 && cur_y < 618);
            uint32_t in_decor = (in_pic_decor || in_files_decor) ? 1u : 0u;
            uint32_t hit_found = (in_decor || in_pic_client || in_files_client) ? 1u : 0u;
            uint32_t hit_input_ok = (in_pic_client || in_files_client) ? 1u : 0u;
            uint32_t hit_stable = hit_input_ok;
            uint32_t hit_is_tcb = 0u;

            /* Call the REAL freestanding Alien-compiled Root 7 decision kernel! */
            int64_t pargs[10] = {
                (int64_t)eff_auth, (int64_t)in_strip, (int64_t)secure_mode,
                (int64_t)in_decor, 0, 0,
                (int64_t)hit_found, (int64_t)hit_input_ok, (int64_t)hit_stable,
                (int64_t)hit_is_tcb
            };
            uint32_t route = (uint32_t)dhw_aln_ptr_route((const uint8_t *)pargs, sizeof(pargs));

            if (route == DHW_ROUTE_DISPLAY) ++display_cnt;
            else if (route == DHW_ROUTE_OWNER) ++owner_cnt;
            else ++drop_cnt;

            serial_puts("DESKTOP_HW_PTR_ROUTE id="); serial_put_u64(click_id);
            serial_puts(" x="); serial_put_i64(cur_x);
            serial_puts(" y="); serial_put_i64(cur_y);
            serial_puts(" mode="); serial_put_u64(mode);
            serial_puts(" raw_auth="); serial_put_u64(raw_auth);
            serial_puts(" flags=");
            serial_put_u64(eff_auth); serial_putc(',');
            serial_put_u64(in_strip); serial_putc(',');
            serial_put_u64(secure_mode); serial_putc(',');
            serial_put_u64(in_decor); serial_puts(",0,0,");
            serial_put_u64(hit_found); serial_putc(',');
            serial_put_u64(hit_input_ok); serial_putc(',');
            serial_put_u64(hit_stable); serial_puts(",0 route=");
            serial_put_u64(route);
            serial_puts("\n");
        }
    }

    uint64_t sfnv = fnv52_strip();
    serial_puts("DESKTOP_HW_SCEN_F ok="); serial_put_u64(click_id >= 5u ? 1u : 0u);
    serial_puts(" total_clicks="); serial_put_u64(click_id);
    serial_puts(" display_cnt="); serial_put_u64(display_cnt);
    serial_puts(" owner_cnt="); serial_put_u64(owner_cnt);
    serial_puts(" drop_cnt="); serial_put_u64(drop_cnt);
    serial_puts(" strip_fnv="); serial_put_u64(sfnv);
    serial_puts("\n");
}

/* Scenario G: Live bare-metal Ring-0 execution of all 5 freestanding Alien-compiled decision leaves. */
void run_guest_scenario_g(uint32_t emit_canon_flush) {
    /* 1. Root 7 (dhw_aln_ptr_route): owner, display(strip), drop(unauth), drop(dead grab). */
    int64_t p_own[10]  = {1, 0, 0, 0, 0, 0, 1, 1, 1, 0};
    int64_t p_disp[10] = {1, 1, 0, 0, 0, 0, 1, 1, 1, 0};
    int64_t p_unau[10] = {0, 0, 0, 0, 0, 0, 1, 1, 1, 0};
    int64_t p_grab[10] = {1, 0, 0, 0, 1, 0, 1, 1, 1, 0};
    int64_t r_p1 = dhw_aln_ptr_route((const uint8_t *)p_own, sizeof(p_own));
    int64_t r_p2 = dhw_aln_ptr_route((const uint8_t *)p_disp, sizeof(p_disp));
    int64_t r_p3 = dhw_aln_ptr_route((const uint8_t *)p_unau, sizeof(p_unau));
    int64_t r_p4 = dhw_aln_ptr_route((const uint8_t *)p_grab, sizeof(p_grab));
    int ptr_ok = (r_p1 == 2 && r_p2 == 1 && r_p3 == 0 && r_p4 == 0);

    /* 2. Root 5 (dhw_aln_layer_allowed): app window ok, app in strip denied, app in quarantine denied, display in quarantine ok. */
    int64_t r_l1 = dhw_aln_layer_allowed(0, 1, 3, 0);
    int64_t r_l2 = dhw_aln_layer_allowed(0, 4, 3, 0);
    int64_t r_l3 = dhw_aln_layer_allowed(0, 1, 3, 1);
    int64_t r_l4 = dhw_aln_layer_allowed(4, 3, 0, 1);
    int layer_ok = (r_l1 == 1 && r_l2 == 0 && r_l3 == 0 && r_l4 == 1);

    /* 3. P8 receipt burn (dhw_aln_burn_allowed): valid ok, spent denied, odd-ver denied, quarantined denied. */
    int64_t b_ok[13]    = {1, 1, 5, 5, 2, 2, 1000, 5000, 1, 0, 0, 4, 4};
    int64_t b_spent[13] = {0, 1, 5, 5, 2, 2, 1000, 5000, 1, 0, 0, 4, 4};
    int64_t b_odd[13]   = {1, 1, 5, 5, 2, 2, 1000, 5000, 1, 0, 0, 5, 5};
    int64_t b_quar[13]  = {1, 1, 5, 5, 2, 2, 1000, 5000, 1, 0, 2, 4, 4};
    int64_t r_b1 = dhw_aln_burn_allowed((const uint8_t *)b_ok, sizeof(b_ok));
    int64_t r_b2 = dhw_aln_burn_allowed((const uint8_t *)b_spent, sizeof(b_spent));
    int64_t r_b3 = dhw_aln_burn_allowed((const uint8_t *)b_odd, sizeof(b_odd));
    int64_t r_b4 = dhw_aln_burn_allowed((const uint8_t *)b_quar, sizeof(b_quar));
    int burn_ok = (r_b1 == 1 && r_b2 == 0 && r_b3 == 0 && r_b4 == 0);

    /* 4. Lock DAG (dhw_aln_dag_acquire_ok): ascending ok, equal denied, cyclic denied, hal_held denied. */
    int64_t r_d1 = dhw_aln_dag_acquire_ok(1, 0, 7);
    int64_t r_d2 = dhw_aln_dag_acquire_ok(3, 0, 3);
    int64_t r_d3 = dhw_aln_dag_acquire_ok(7, 0, 1);
    int64_t r_d4 = dhw_aln_dag_acquire_ok(0, 1, 1);
    int dag_ok = (r_d1 == 1 && r_d2 == 0 && r_d3 == 0 && r_d4 == 0);

    /* 5. Root 6 commit check (dhw_aln_commit_check): valid ok, quarantined denied, stale-seq denied, no-UI-sink denied. */
    int64_t c_ok[29] = {
        1, 0, 1, 1, 1, 6, 6, 1, 1, 1, 1, 1, 1,
        1, 1, 0, 1, 3, 2, 1, 304000, 4194304, 2, 0, 0, 2, 0, 100, 0
    };
    int64_t c_quar[29]; memcpy(c_quar, c_ok, sizeof c_ok); c_quar[26] = 1;
    int64_t c_seq[29];  memcpy(c_seq,  c_ok, sizeof c_ok); c_seq[18] = 1;
    int64_t c_sink[29]; memcpy(c_sink, c_ok, sizeof c_ok); c_sink[22] = 0;
    int64_t r_c1 = dhw_aln_commit_check((const uint8_t *)c_ok, sizeof(c_ok));
    int64_t r_c2 = dhw_aln_commit_check((const uint8_t *)c_quar, sizeof(c_quar));
    int64_t r_c3 = dhw_aln_commit_check((const uint8_t *)c_seq, sizeof(c_seq));
    int64_t r_c4 = dhw_aln_commit_check((const uint8_t *)c_sink, sizeof(c_sink));
    int commit_ok = (r_c1 == 1 && r_c2 == 0 && r_c3 == 0 && r_c4 == 0);

    int custody_ok = dhw_ring0_test_slice_custody(emit_canon_flush != 0u ? 1 : 0);

    uint32_t r3_commits = draw_unlocked_desktop_apps();
    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
    gpu_commit(DHW_TAG_LEAVES_G);

    int ok = (ptr_ok && layer_ok && burn_ok && dag_ok && commit_ok && custody_ok && r3_commits >= 1u);
    serial_puts("DESKTOP_HW_SCEN_G ok="); serial_put_u64(ok ? 1u : 0u);
    serial_puts(" ptr_ok="); serial_put_u64(ptr_ok ? 1u : 0u);
    serial_puts(" layer_ok="); serial_put_u64(layer_ok ? 1u : 0u);
    serial_puts(" burn_ok="); serial_put_u64(burn_ok ? 1u : 0u);
    serial_puts(" dag_ok="); serial_put_u64(dag_ok ? 1u : 0u);
    serial_puts(" commit_ok="); serial_put_u64(commit_ok ? 1u : 0u);
    serial_puts(" r3_commits="); serial_put_u64(r3_commits);
    serial_puts(" strip_fnv="); serial_put_u64(fnv52_strip());
    serial_puts(" full_fnv="); serial_put_u64(fnv52_full_fb());
    serial_puts(" custody_ok="); serial_put_u64(custody_ok ? 1u : 0u);
    serial_puts("\n");
}

/* Scenario H: VirtIO-Blk persistent storage bound to TPM 2.0 CRB NV epoch + tamper/rollback fail-closed. */
void run_guest_scenario_h(uint32_t blk_op) {
    if (blk_op == DHW_BLK_OP_WRITE) {
        uint64_t nv_ep = 0;
        uint32_t writes = 0, flushes = 0;
        int rc = blk_write_persisted_still(&nv_ep, &writes, &flushes);
        uint32_t r3_commits = draw_unlocked_desktop_apps();
        draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
        gpu_commit(DHW_TAG_BLK_H);
        int ok = (rc == 0 && nv_ep >= 2ull && writes >= 3u && flushes >= 1u && r3_commits >= 1u);
        serial_puts("DESKTOP_HW_SCEN_H_WRITE ok="); serial_put_u64(ok ? 1u : 0u);
        serial_puts(" nv_epoch="); serial_put_u64(nv_ep);
        serial_puts(" payload_len="); serial_put_u64(DHW_BLK_STILL_BYTES);
        serial_puts(" writes="); serial_put_u64(writes);
        serial_puts(" flushes="); serial_put_u64(flushes);
        serial_puts(" strip_fnv="); serial_put_u64(fnv52_strip());
        serial_puts(" full_fnv="); serial_put_u64(fnv52_full_fb());
        serial_puts("\n");
        return;
    }
    if (blk_op == DHW_BLK_OP_ROLLBACK_BUMP) {
        uint64_t tw0 = 0, tw1 = 0;
        int ok = (tpm_nv_ensure_wctr(&tw0) == 0 &&
                  tpm_nv_increment(DHW_TPM_NV_WCTR_HANDLE) == DHW_TPM_RC_SUCCESS &&
                  tpm_nv_read_u64(DHW_TPM_NV_WCTR_HANDLE, &tw1) == DHW_TPM_RC_SUCCESS &&
                  tw1 == tw0 + 1ull);
        serial_puts("DESKTOP_HW_SCEN_H_BUMP ok="); serial_put_u64(ok ? 1u : 0u);
        serial_puts(" tpm_wctr_before="); serial_put_u64(tw0);
        serial_puts(" tpm_wctr_after="); serial_put_u64(tw1);
        serial_puts("\n");
        return;
    }
    /* Default: DHW_BLK_OP_VERIFY (cold reboot verification or adversarial tamper/rollback check). */
    uint64_t nv_ep = 0, tpm_ep = 0;
    uint32_t plen = 0;
    int vrc = blk_verify_persisted_still(&nv_ep, &tpm_ep, &plen);
    if (vrc == DHW_BLK_VFY_OK) {
        uint32_t r3_commits = draw_unlocked_desktop_apps();
        draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
        gpu_commit(DHW_TAG_BLK_H);
        serial_puts("DESKTOP_HW_SCEN_H_VERIFY ok=1 mounted=1 err=NONE nv_epoch=");
        serial_put_u64(nv_ep);
        serial_puts(" tpm_epoch="); serial_put_u64(tpm_ep);
        serial_puts(" payload_len="); serial_put_u64(plen);
        serial_puts(" r3_commits="); serial_put_u64(r3_commits);
        serial_puts(" strip_fnv="); serial_put_u64(fnv52_strip());
        serial_puts(" full_fnv="); serial_put_u64(fnv52_full_fb());
        serial_puts("\n");
    } else {
        const char *ecode = (vrc == DHW_BLK_VFY_ROLLBACK)        ? "BLK_ROLLBACK"
                          : (vrc == DHW_BLK_VFY_DIGEST_MISMATCH) ? "BLK_DIGEST_MISMATCH"
                          : (vrc == DHW_BLK_VFY_TAMPER)          ? "BLK_TAMPER"
                                                                 : "BLK_IO_ERR";
        serial_puts("DESKTOP_HW_BLK_ERR code="); serial_puts(ecode);
        serial_puts(" nv_epoch="); serial_put_u64(nv_ep);
        serial_puts(" tpm_epoch="); serial_put_u64(tpm_ep);
        serial_puts("\n");
        serial_puts("DESKTOP_HW_SCEN_H_VERIFY ok=0 mounted=0 err="); serial_puts(ecode);
        serial_puts(" nv_epoch="); serial_put_u64(nv_ep);
        serial_puts(" tpm_epoch="); serial_put_u64(tpm_ep);
        serial_puts("\n");
    }
}

/* Scenario I: Trusted-VMM interactive fixture loop with generation-bound atomic CLAIM,
 * priority SAK latch, unconditional lock teardown, and publication-serialized FLUSH_SAK_GEN. */
void run_guest_scenario_i(uint32_t interactive_flags) {
    uint32_t guest_acked_sak_gen = 0u; /* Boot baseline: never adopt a pre-first-frame SAK as unlocked! */
    int locked = 0;
    int focus_dom = 6; /* 6=AlienPic, 3=AlienFiles */
    int launcher_open = 0;
    int32_t cur_x = 0, cur_y = 0;
    uint8_t pass_buf[64];
    size_t pass_len = 0;
    int pass_overflow = 0;
    static const char *evf_label = "sunset.ppm  1280x800  EV-F KVM fixture";

    /* Poll SAK latch BEFORE emitting the initial unlocked frame (Sol H1). */
    uint32_t boot_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_SAK_LATCH);
    if (boot_sak != guest_acked_sak_gen) {
        if ((interactive_flags & DHW_IFLAG_SPIN_ON_SAK) != 0u) {
            for (;;) __asm__ volatile("pause" : : : "memory");
        }
        focus_dom = 0;
        launcher_open = 0;
        cur_x = 0;
        cur_y = 0;
        secure_zero(pass_buf, sizeof pass_buf);
        pass_len = 0;
        pass_overflow = 0;
        locked = 1;
        (void)blank_app_region_100pct();
        draw_tcb_strip(1, "Secure: Unlock", "AlienOS Display for AlienOS Display", idle_slots, "12:01");
        guest_acked_sak_gen = boot_sak;
        mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LOCK_GEN, boot_sak);
        gpu_commit(DHW_TAG_LOCKED_C);
    } else {
        /* Initial unlocked desktop frame (labeled EV-F KVM fixture). */
        (void)draw_unlocked_desktop_apps_labeled(evf_label);
        draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:00");
        mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LAST_EV_SEQ, 0u);
        mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_SAK_GEN, guest_acked_sak_gen);
        gpu_commit(DHW_TAG_UNLOCKED_A);
    }

    for (;;) {
        /* 1. Priority SAK latch check BEFORE claiming any ordinary FIFO event or timer redraw. */
        uint32_t pre_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_SAK_LATCH);
        if (pre_sak != guest_acked_sak_gen) {
            if ((interactive_flags & DHW_IFLAG_SPIN_ON_SAK) != 0u) {
                /* Deliberate spinning guest for VMM 500 ms lock watchdog test. */
                for (;;) __asm__ volatile("pause" : : : "memory");
            }
            /* Unconditional lock teardown: reset all focus/routing/window/passphrase locals. */
            focus_dom = 0;
            launcher_open = 0;
            cur_x = 0;
            cur_y = 0;
            secure_zero(pass_buf, sizeof pass_buf);
            pass_len = 0;
            pass_overflow = 0;
            locked = 1;
            (void)blank_app_region_100pct();
            draw_tcb_strip(1, "Secure: Unlock", "AlienOS Display for AlienOS Display", idle_slots, "12:01");
            guest_acked_sak_gen = pre_sak;
            mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LOCK_GEN, pre_sak);
            gpu_commit(DHW_TAG_LOCKED_C);
            continue;
        }

        /* 1b. Timer-driven ordinary redraw with NO claimed input event (ev_seq == 0, FLUSH_SAK_GEN = guest_acked_sak_gen). */
        if (mmio_r32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_TIMER_TICK) != 0u) {
            if (!locked) {
                draw_tcb_strip(0, (focus_dom == 3) ? "Keys: AlienFiles" : "Keys: AlienPic",
                               launcher_open ? "launcher" : "app", idle_slots, "12:02");
                mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LAST_EV_SEQ, 0u);
                mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_SAK_GEN, guest_acked_sak_gen);
                gpu_commit(DHW_TAG_UNLOCKED_A);
            }
            continue;
        }

        /* 2. Atomic single-exit CLAIM into claimed_ev latch. */
        mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_CLAIM, 1u);
        uint32_t st = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_STATUS);
        if ((st & DHW_INP_ST_CLAIMED) == 0u) {
            __asm__ volatile("pause" : : : "memory");
            continue;
        }
        uint32_t ev_type = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TYPE);
        uint32_t ev_code = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_CODE);
        uint32_t ev_val = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_VAL);
        uint32_t ev_time_ms = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_TIME_MS);
        uint32_t ev_seq = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_SEQ);
        uint32_t ev_sak_gen = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_EV_SAK_GEN);
        (void)ev_time_ms;

        /* 3. Pre-routing generation cut: discard locals & enter lock teardown if SAK fired. */
        uint32_t post_sak = mmio_r32(DHW_INP_MMIO_BASE + DHW_INP_REG_SAK_LATCH);
        if (post_sak != guest_acked_sak_gen || ev_sak_gen != guest_acked_sak_gen) {
            continue;
        }

        /* No-op event: consumed cleanly with zero flush. */
        if (ev_type == DHW_EV_KEY && ev_code == 0u) {
            continue;
        }
        /* Non-flushing VMM-visible routing-effect commit (serialized by ev_sak_gen). */
        if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_E) {
            mmio_w32(DHW_INP_MMIO_BASE + DHW_INP_REG_ROUTE_COMMIT, ev_sak_gen);
            continue;
        }

        if (locked) {
            if (ev_type == DHW_EV_CHAR && ev_val == 1u) {
                if (pass_len < sizeof(pass_buf)) {
                    pass_buf[pass_len++] = (uint8_t)(ev_code & 0xFFu);
                } else {
                    pass_overflow = 1;
                }
            } else if (ev_type == DHW_EV_KEY && ev_code == DHW_KEY_ENTER && ev_val == 1u) {
                int ok = (!pass_overflow && pass_len > 0u && passphrase_matches(pass_buf, pass_len));
                secure_zero(pass_buf, sizeof pass_buf);
                pass_len = 0;
                pass_overflow = 0;
                if (ok) {
                    locked = 0;
                    focus_dom = 6;
                    launcher_open = 0;
                    (void)draw_unlocked_desktop_apps_labeled(evf_label);
                    draw_tcb_strip(0, "Keys: AlienPic", "app", idle_slots, "12:02");
                    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LAST_EV_SEQ, ev_seq);
                    mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_SAK_GEN, guest_acked_sak_gen);
                    gpu_commit(DHW_TAG_UNLOCKED_D);
                }
            }
            continue;
        }

        if (ev_type == DHW_INP_PTR_MOVE) {
            cur_x = (int32_t)ev_code;
            cur_y = (int32_t)ev_val;
        } else if (ev_type == DHW_INP_PTR_BTN && ev_val == 1u) {
            int dev_auth = (ev_code & DHW_PTR_AUTH_BIT) ? 1 : 0;
            int in_strip = (cur_y >= 0 && cur_y < (int32_t)DHW_STRIP_H) ? 1 : 0;
            int hit_app = (cur_x >= 80 && cur_x < 1180 && cur_y >= 92 && cur_y < 618) ? 1 : 0;
            int64_t rargs[10] = {dev_auth, in_strip, 0, 0, 0, 0, hit_app, hit_app, hit_app, 0};
            int64_t route = dhw_aln_ptr_route((const uint8_t *)rargs, sizeof(rargs));
            if (route == (int64_t)DHW_ROUTE_DISPLAY && cur_x >= 0 && cur_x < 40 && cur_y >= 0 && cur_y < 40) {
                launcher_open = !launcher_open;
                draw_tcb_strip(0, launcher_open ? "Launcher: AlienOS" : ((focus_dom == 3) ? "Keys: AlienFiles" : "Keys: AlienPic"),
                               launcher_open ? "launcher" : "app", idle_slots, "12:00");
                mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LAST_EV_SEQ, ev_seq);
                mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_SAK_GEN, guest_acked_sak_gen);
                gpu_commit(DHW_TAG_PTR_F);
            } else if (route == (int64_t)DHW_ROUTE_OWNER) {
                focus_dom = (cur_x >= 600) ? 3 : 6;
                draw_tcb_strip(0, (focus_dom == 3) ? "Keys: AlienFiles" : "Keys: AlienPic",
                               "app", idle_slots, "12:00");
                mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_LAST_EV_SEQ, ev_seq);
                mmio_w32(DHW_GPU_MMIO_BASE + DHW_GPU_REG_FLUSH_SAK_GEN, guest_acked_sak_gen);
                gpu_commit(DHW_TAG_PTR_F);
            }
        }
    }
}
