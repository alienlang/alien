/* AlienOS Capstone Wave-1 Ring-3 Init Service (dom_id = 2).
 * Spawns blk_drv (40) -> waits until ready -> spawns files (3) (+ probe_caller (9) in multi-caller) ->
 * advances FloorPort (SYS_FLOOR_OP ADVANCE) -> creates "boot.log" in Space 3 (alienpic_logs) via files ->
 * verifies OP_FS_STAT + OP_FS_READ -> prints CAPSTONE_W1_OK and exits cleanly (poweroff 0). */
#include "user_cap_rt.h"

static i64 fs_rpc(u64 page_va, uint16_t op, u16 plen, u64 op_id, u64 *out_page, u64 *out_rdx, u64 *out_rtok) {
    struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    struct cap_ipc_env *env = (struct cap_ipc_env *)(uintptr_t)page_va;
    env->magic = CAP_IPC_MAGIC_LE;
    env->version = 1;
    env->opcode = op;
    env->err_code = 0;
    env->flags = 0;
    env->src_dom_id = (u32)id->dom_id;
    env->reserved2 = 0;
    env->src_dom_gen = id->dom_gen;
    env->cap32_handle = 0;
    env->arg0 = 0;
    env->arg1 = 0;
    env->arg2 = 0;
    env->arg3 = op_id;
    u64 tok = 0;
    i64 sr = cap_sys_send(CAP_EP_FILES, cap_msg_req_env(op, plen, (uint16_t)(op_id & 0x3fffu)), page_va, 0, &tok);
    (void)sys2(SYS_MEM_UNMAP, page_va, 1);
    if (sr != 0) return sr;
    for (;;) {
        u64 rdx = 0, pva = 0, sgen = 0, rtok = 0;
        i64 rep = cap_sys_recv(1, &rdx, &pva, &sgen, &rtok);
        if (rep < 0) continue;
        u32 src_dom = (u32)(rdx >> 32);
        if (rtok == tok && src_dom == DOM_KERNEL) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            return -1;
        }
        if (rtok != tok || src_dom != DOM_FILES) {
            if (pva) (void)sys2(SYS_MEM_UNMAP, pva, 1);
            continue;
        }
        if (!pva) return -1;
        const struct cap_ipc_env *renv = (const struct cap_ipc_env *)(uintptr_t)pva;
        if (renv->magic != CAP_IPC_MAGIC_LE || renv->version != 1 || renv->opcode != op) {
            (void)sys2(SYS_MEM_UNMAP, pva, 1);
            return -1;
        }
        *out_page = pva;
        *out_rdx = rdx;
        *out_rtok = rtok;
        return rep;
    }
}

static inline void init_poll_pause(void) {
    for (int p = 0; p < 512; ++p) __asm__ volatile("pause");
    (void)sys0(SYS_YIELD);
}

static int ident_has_dom(const struct dom_ident_out *id, u32 target_dom_id) {
    for (u32 i = 0; i < id->dep_count && i < 4; ++i)
        if (id->deps[i].dep_dom_id == target_dom_id) return 1;
    return 0;
}

static int ident_dom_ready(const struct dom_ident_out *id, u32 target_dom_id) {
    for (u32 i = 0; i < id->dep_count && i < 4; ++i)
        if (id->deps[i].dep_dom_id == target_dom_id && id->deps[i].dep_ready_ver > 0) return 1;
    return 0;
}

static i64 init_ks_call(u64 cap, u64 op, u64 va, u64 len, u64 *outc) {
    i64 rc = AOS_EAGAIN;
    for (u32 tries = 0; tries < 256u; ++tries) {
        rc = cap_sys_keystore(cap, op, va, len, outc);
        if (rc != AOS_EAGAIN) return rc;
        (void)sys0(SYS_YIELD);
    }
    return rc;
}

static int init_spawn_and_attach_files(int tpm_mode, u64 root_ks_cap, u64 ks_va) {
    u64 t0 = (u64)sys0(SYS_CLOCK_NS);
    i64 fh = AOS_ESTALE;
    while ((fh == AOS_ESTALE || fh == AOS_EBUSY) && (u64)sys0(SYS_CLOCK_NS) - t0 < 4000000000ull) {
        fh = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_FILES);
        if (fh == AOS_ESTALE || fh == AOS_EBUSY) init_poll_pause();
    }
    if (fh < 0) return 4;
    if (!tpm_mode) return 0;

    u8 *mb = (u8 *)(uintptr_t)ks_va;
    u_memset(mb, 0, 32);
    u_p32(mb, 0, DOM_FILES);
    u_p32(mb, 4, KS_OP_MASK_R3);
    u_p32(mb, 8, 0u); /* reusable, non-ONESHOT */
    u_p32(mb, 12, 0u);
    u_memcpy(mb + 16, "AOSKREGION3", 11);
    mb[31] = 1u;
    u64 ks_out = 0;
    if (init_ks_call(root_ks_cap, KS_OP_CAP_MINT, ks_va, 32, &ks_out) != 0 || ks_out != BOOT_OK)
        return 24;
    u64 files_ks_cap = u_g64(mb, 0);

    u64 att_va = U_HEAP + 4096ull;
    if (sys2(SYS_MEM_ALLOC_PAGES, att_va, 1) != 1) return 25;
    u_p64((u8 *)(uintptr_t)(att_va + 72), 0, files_ks_cap);
    u64 rep_va = 0, rdx = 0, rtok = 0;
    i64 rep = fs_rpc(att_va, OP_FS_ATTACH_KEYSTORE, 8u, 99ull, &rep_va, &rdx, &rtok);
    if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
    if (rep < 0 || ((rep >> 16) & 0xffffu) != 0) return 26;

    struct dom_ident_out *id_w = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    t0 = (u64)sys0(SYS_CLOCK_NS);
    while ((u64)sys0(SYS_CLOCK_NS) - t0 < 25000000000ull) {
        if (sys1(SYS_DOM_IDENT, U_HEAP) == 0) {
            if (!ident_has_dom(id_w, DOM_FILES)) return 17;
            if (ident_dom_ready(id_w, DOM_FILES)) return 0;
        }
        init_poll_pause();
    }
    return 17;
}

static int init_ensure_files_alive(int tpm_mode, u64 root_ks_cap, u64 ks_va) {
    if (!tpm_mode) return 0;
    struct dom_ident_out *id_w = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    if (sys1(SYS_DOM_IDENT, U_HEAP) == 0 && ident_dom_ready(id_w, DOM_FILES)) return 0;
    if (!ident_has_dom(id_w, DOM_FILES)) {
        return init_spawn_and_attach_files(tpm_mode, root_ks_cap, ks_va);
    }
    u64 t0 = (u64)sys0(SYS_CLOCK_NS);
    while ((u64)sys0(SYS_CLOCK_NS) - t0 < 25000000000ull) {
        if (sys1(SYS_DOM_IDENT, U_HEAP) == 0) {
            if (!ident_has_dom(id_w, DOM_FILES))
                return init_spawn_and_attach_files(tpm_mode, root_ks_cap, ks_va);
            if (ident_dom_ready(id_w, DOM_FILES)) return 0;
        }
        init_poll_pause();
    }
    return 17;
}

static i64 init_fs_stat_retry(int tpm_mode, u64 root_ks_cap, u64 ks_va, u64 req_va,
                              const char *name, u16 nlen, u64 op_id, u64 *out_page) {
    for (int attempt = 0; attempt < 4; ++attempt) {
        if (init_ensure_files_alive(tpm_mode, root_ks_cap, ks_va) != 0) return -1;
        if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return -1;
        u8 *pl = (u8 *)(uintptr_t)(req_va + 72);
        u_p64(pl, 0, 3ull);
        u_p16(pl, 8, nlen);
        u_p16(pl, 10, 0u);
        u_memcpy(pl + 12, name, nlen);
        u64 rep_va = 0, rdx = 0, rtok = 0;
        i64 rep = fs_rpc(req_va, OP_FS_STAT, (u16)(12u + nlen), op_id + (u64)attempt, &rep_va, &rdx, &rtok);
        if (rep >= 0 && rep_va) {
            *out_page = rep_va;
            return rep;
        }
        if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (!tpm_mode) return -1;
        init_poll_pause();
    }
    return -1;
}

static i64 init_fs_create_retry(int tpm_mode, u64 root_ks_cap, u64 ks_va, u64 req_va,
                                const char *name, u16 nlen, const char *data, u16 dlen,
                                u64 op_id, u64 *out_page) {
    for (int attempt = 0; attempt < 4; ++attempt) {
        if (init_ensure_files_alive(tpm_mode, root_ks_cap, ks_va) != 0) return -1;
        if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return -1;
        u8 *pl = (u8 *)(uintptr_t)(req_va + 72);
        u_p64(pl, 0, 3ull);
        u_p32(pl, 8, 1u);
        u_p32(pl, 12, 31u);
        u_p16(pl, 16, nlen);
        u_p16(pl, 18, dlen);
        u_memcpy(pl + 20, name, nlen);
        u_memcpy(pl + 20 + nlen, data, dlen);
        u64 rep_va = 0, rdx = 0, rtok = 0;
        i64 rep = fs_rpc(req_va, OP_FS_CREATE, (u16)(20u + nlen + dlen), op_id + (u64)attempt,
                         &rep_va, &rdx, &rtok);
        if (rep >= 0 && rep_va) {
            *out_page = rep_va;
            return rep;
        }
        if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (!tpm_mode) return -1;
        init_poll_pause();
    }
    return -1;
}

static i64 init_fs_read_retry(int tpm_mode, u64 root_ks_cap, u64 ks_va, u64 req_va,
                              const char *name, u16 nlen, u64 op_id, u64 *out_page) {
    for (int attempt = 0; attempt < 4; ++attempt) {
        if (init_ensure_files_alive(tpm_mode, root_ks_cap, ks_va) != 0) return -1;
        if (sys2(SYS_MEM_ALLOC_PAGES, req_va, 1) != 1) return -1;
        u8 *pl = (u8 *)(uintptr_t)(req_va + 72);
        u_p64(pl, 0, 3ull);
        u_p16(pl, 8, nlen);
        u_p16(pl, 10, 0u);
        u_memcpy(pl + 12, name, nlen);
        u64 rep_va = 0, rdx = 0, rtok = 0;
        i64 rep = fs_rpc(req_va, OP_FS_READ, (u16)(12u + nlen), op_id + (u64)attempt, &rep_va, &rdx, &rtok);
        if (rep >= 0 && rep_va) {
            *out_page = rep_va;
            return rep;
        }
        if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (!tpm_mode) return -1;
        init_poll_pause();
    }
    return -1;
}

static int init_tpm_advance_svn(u64 root_ks_cap, u64 ks_va, u64 aosu1_svn, int svn_at_target, i64 *fl_out) {
    u8 *kb = (u8 *)(uintptr_t)ks_va;
    u64 outcome = 0;
    if (!svn_at_target) {
        u_p64(kb, 0, aosu1_svn);
        if (init_ks_call(root_ks_cap, KS_OP_COUNTER_ADVANCE, ks_va, 8, &outcome) != 0 ||
            outcome != BOOT_OK || u_g64(kb, 0) != aosu1_svn)
            return 6;
    } else {
        u_memset(kb, 0, 8);
        if (init_ks_call(root_ks_cap, KS_OP_COUNTER_READ, ks_va, 8, &outcome) != 0 ||
            outcome != BOOT_OK || u_g64(kb, 0) != aosu1_svn)
            return 16;
    }
    *fl_out = (i64)aosu1_svn;
    return 0;
}

i64 user_main(u64 dom_id, u64 mode, u64 aosu1_svn) {
    (void)dom_id;
    int multi_caller = (mode == 1ull);
    int wave2_mode = (mode >= 2ull);
    int wave3_mode = (mode >= 3ull);
    int neg_probe_mode = (mode == 4ull);
    int tpm_mode = (sys1(SYS_CAP_INSPECT, CAP_KEYSTORE) >= 0);
    if (sys2(SYS_MEM_ALLOC_PAGES, U_HEAP, 1) != 1) return 1;
    if (sys1(SYS_DOM_IDENT, U_HEAP) != 0) return 2;

    /* 1. Spawn blk_drv (40) (and nic_drv (46) in Wave-3 mode). */
    if (sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_BLK_DRV) < 0) return 3;
    if (wave3_mode) {
        if (sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_NIC_DRV) < 0) return 3;
    }

    /* 2. Spawn files (3) (and in V2.1 TPM mode mint+attach REGION3 KeystoreCap & wait ready). */
    u64 root_ks_cap = ((u64)1ull << 32) | 0ull;
    u64 ks_va = U_HEAP + 8192ull;
    if (tpm_mode) {
        if (sys2(SYS_MEM_ALLOC_PAGES, ks_va, 1) != 1) return 23;
    }
    int f_rc = init_spawn_and_attach_files(tpm_mode, root_ks_cap, ks_va);
    if (f_rc != 0) return f_rc;

    if (multi_caller) {
        i64 ph = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_PROBE);
        if (ph < 0) return 5;
    }

    struct dom_ident_out *id_w = (struct dom_ident_out *)(uintptr_t)U_HEAP;
    u64 t0 = 0;
    if (wave2_mode) {
        t0 = (u64)sys0(SYS_CLOCK_NS);
        i64 dh = AOS_ESTALE;
        while (dh == AOS_ESTALE && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
            dh = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_DISPLAY);
            if (dh == AOS_ESTALE) (void)sys0(SYS_YIELD);
        }
        if (dh < 0) return 5;
        if (tpm_mode) {
            t0 = (u64)sys0(SYS_CLOCK_NS);
            while ((u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
                if (sys1(SYS_DOM_IDENT, U_HEAP) == 0 && ident_dom_ready(id_w, DOM_DISPLAY) &&
                    (!wave3_mode || ident_dom_ready(id_w, DOM_NIC_DRV)))
                    break;
                init_poll_pause();
            }
            if (sys1(SYS_DOM_IDENT, U_HEAP) != 0 || !ident_dom_ready(id_w, DOM_DISPLAY) ||
                (wave3_mode && !ident_dom_ready(id_w, DOM_NIC_DRV)))
                return 5;
        }
    }

    /* 3. Read current anti-rollback SVN (in V2.1 TPM mode, separate SVN advance from FS provisioning
     * so TPM_H_CTR_SVN only advances AFTER filesystem provisioning completes!). */
    u64 outcome = 0;
    i64 fl = 0;
    int is_reboot = 0;
    int tpm_svn_at_target = 0;
    if (tpm_mode) {
        u8 *kb = (u8 *)(uintptr_t)ks_va;
        u_memset(kb, 0, 8);
        if (init_ks_call(root_ks_cap, KS_OP_COUNTER_READ, ks_va, 8, &outcome) != 0 || outcome != BOOT_OK)
            return 6;
        u64 cur_svn = u_g64(kb, 0);
        tpm_svn_at_target = (cur_svn == aosu1_svn);
        fl = (i64)cur_svn;
    } else {
        i64 cur_fl = cap_sys_floor(CAP_FLOOR, FLOOR_OP_READ, &outcome);
        if (cur_fl < 0 || outcome != OUTCOME_CLEAN_NONE) return 6;
        fl = cur_fl;
        is_reboot = ((u64)cur_fl == aosu1_svn);
        if (!is_reboot) {
            fl = AOS_EPERM;
            t0 = (u64)sys0(SYS_CLOCK_NS);
            while ((u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
                if (sys1(SYS_DOM_IDENT, U_HEAP) == 0 && !ident_has_dom(id_w, DOM_FILES)) return 17;
                fl = cap_sys_floor(CAP_FLOOR, FLOOR_OP_ADVANCE, &outcome);
                if (fl >= 0 && outcome == OUTCOME_COMMITTED) break;
                (void)sys0(SYS_YIELD);
            }
            if (fl < 0 || outcome != OUTCOME_COMMITTED) return 6;
        } else {
            struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
            t0 = (u64)sys0(SYS_CLOCK_NS);
            while ((u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
                if (sys1(SYS_DOM_IDENT, U_HEAP) == 0) {
                    if (!ident_has_dom(id, DOM_FILES)) return 17;
                    if (id->dep_count >= 1 && id->deps[0].dep_ready_ver > 0) break;
                }
                (void)sys0(SYS_YIELD);
            }
            if (id->dep_count < 1 || id->deps[0].dep_ready_ver == 0) return 17;
            i64 adv = cap_sys_floor(CAP_FLOOR, FLOOR_OP_ADVANCE, &outcome);
            if (adv != AOS_EPERM || outcome != OUTCOME_CLEAN_NONE) return 15;
            fl = cap_sys_floor(CAP_FLOOR, FLOOR_OP_READ, &outcome);
            if (fl != (i64)aosu1_svn || outcome != OUTCOME_CLEAN_NONE) return 16;
        }
    }

    if (wave2_mode) {
        /* Probe actual Region-3 export.log existence independently of SVN counter state. */
        int fs_had_export = 0;
        if (wave3_mode && tpm_mode) {
            u64 st_va = 0;
            i64 srep = init_fs_stat_retry(tpm_mode, root_ks_cap, ks_va, U_HEAP + 4096ull,
                                          "export.log", 10u, 290ull, &st_va);
            if (st_va) (void)sys2(SYS_MEM_UNMAP, st_va, 1);
            if (srep >= 0 && ((srep >> 16) & 0xffffu) == 0) fs_had_export = 1;
        }
        /* 4. Spawn alien-pic (6) (and alien-ai (13) in neg-probe mode) once files & display are ready. */
        if (neg_probe_mode) {
            if (sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_ALIEN_AI) < 0) return 19;
        }
        t0 = (u64)sys0(SYS_CLOCK_NS);
        i64 ah = AOS_ESTALE;
        while (ah == AOS_ESTALE && (u64)sys0(SYS_CLOCK_NS) - t0 < 2000000000ull) {
            ah = sys2(SYS_DOMAIN_SPAWN_CERT, CAP_SPAWN, DOM_ALIEN_PIC);
            if (ah == AOS_ESTALE) (void)sys0(SYS_YIELD);
        }
        if (ah < 0) return 20;

        struct dom_ident_out *id = (struct dom_ident_out *)(uintptr_t)U_HEAP;
        t0 = (u64)sys0(SYS_CLOCK_NS);
        while ((u64)sys0(SYS_CLOCK_NS) - t0 < 10000000000ull) {
            if (sys1(SYS_DOM_IDENT, U_HEAP) == 0) {
                if (tpm_mode && !ident_has_dom(id, DOM_FILES)) {
                    int rc_r = init_ensure_files_alive(tpm_mode, root_ks_cap, ks_va);
                    if (rc_r != 0) return rc_r;
                    continue;
                }
                if (!ident_has_dom(id, DOM_ALIEN_PIC)) {
                    if (id->res != 1u) return 22;
                    if (wave3_mode && tpm_mode) {
                        /* Verify encrypted Region-3 export.log (and export2.log when export.log pre-existed). */
                        static const char exp_data[] = "capstone-w3-export-ok\n";
                        u64 req_va = U_HEAP + 4096ull;
                        u64 rep_va = 0;
                        i64 rep = init_fs_read_retry(tpm_mode, root_ks_cap, ks_va, req_va,
                                                     "export.log", 10u, 301ull, &rep_va);
                        if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) {
                            if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
                            return 28;
                        }
                        uint16_t dlen = u_g16((const u8 *)(uintptr_t)(rep_va + 72), 0);
                        int ok1 = (dlen == 22u) && u_memeq((const u8 *)(uintptr_t)(rep_va + 76), exp_data, 22);
                        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
                        if (!ok1) return 29;
                        if (fs_had_export) {
                            rep_va = 0;
                            rep = init_fs_read_retry(tpm_mode, root_ks_cap, ks_va, req_va,
                                                     "export2.log", 11u, 310ull, &rep_va);
                            if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) {
                                if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
                                return 30;
                            }
                            dlen = u_g16((const u8 *)(uintptr_t)(rep_va + 72), 0);
                            int ok2 = (dlen == 22u) && u_memeq((const u8 *)(uintptr_t)(rep_va + 76), exp_data, 22);
                            (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
                            if (!ok2) return 31;
                        }
                        int adv_rc = init_tpm_advance_svn(root_ks_cap, ks_va, aosu1_svn, tpm_svn_at_target, &fl);
                        if (adv_rc != 0) return adv_rc;
                        struct line ln = {.n = 0};
                        l_str(&ln, "CAPSTONE_V21_R3_OK");
                        l_kv(&ln, "floor", fl);
                        l_kv(&ln, "reboot", fs_had_export);
                        l_str(&ln, " export_log=ok");
                        l_end(&ln);
                    } else if (tpm_mode) {
                        int adv_rc = init_tpm_advance_svn(root_ks_cap, ks_va, aosu1_svn, tpm_svn_at_target, &fl);
                        if (adv_rc != 0) return adv_rc;
                    }
                    return 0;
                }
            }
            init_poll_pause();
        }
        return 21;
    }

    /* 4. Check Space 3 "boot.log": create on fresh boot, MUST already exist on cold reboot (hard fail if ENOENT). */
    u64 req_va = U_HEAP + 4096ull;
    static const char path_s[] = "boot.log";
    static const char data_s[] = "capstone-w1-boot-ok\n";
    u64 rep_va = 0;
    u64 created_oid = 0, stat_sz = 0, space3_objs = 0;
    int fs_had_boot_log = 0;

    i64 rep = init_fs_stat_retry(tpm_mode, root_ks_cap, ks_va, req_va, path_s, 8u, 100ull, &rep_va);
    if (rep < 0 || !rep_va) return 7;
    u32 stat_err = (u32)((rep >> 16) & 0xffffu);
    if (stat_err == 0) {
        const struct cap_ipc_env *senv = (const struct cap_ipc_env *)(uintptr_t)rep_va;
        space3_objs = senv->arg1;
        created_oid = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 0);
        stat_sz = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 8);
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (created_oid != 1ull || stat_sz != 20ull) return 11;
        fs_had_boot_log = 1;
    } else if (stat_err == CAP_ERR_ENOENT) {
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (tpm_mode ? tpm_svn_at_target : is_reboot)
            return 18; /* HARD FAILURE on cold reboot: boot.log MUST persist across reboot! */
        rep_va = 0;
        rep = init_fs_create_retry(tpm_mode, root_ks_cap, ks_va, req_va,
                                   path_s, 8u, data_s, 20u, 110ull, &rep_va);
        if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) {
            if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
            return 8;
        }
        created_oid = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 0);
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);

        /* 5. Verify OP_FS_STAT on newly created Space 3 "boot.log" and read real space3_objs count. */
        rep_va = 0;
        rep = init_fs_stat_retry(tpm_mode, root_ks_cap, ks_va, req_va, path_s, 8u, 120ull, &rep_va);
        if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) {
            if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
            return 10;
        }
        const struct cap_ipc_env *senv = (const struct cap_ipc_env *)(uintptr_t)rep_va;
        space3_objs = senv->arg1;
        u64 stat_oid = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 0);
        stat_sz = u_g64((const u8 *)(uintptr_t)(rep_va + 72), 8);
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        if (stat_oid != created_oid || stat_sz != 20ull) return 11;
    } else {
        (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        return 8;
    }

    /* 6. Verify OP_FS_READ on Space 3 "boot.log". */
    rep_va = 0;
    rep = init_fs_read_retry(tpm_mode, root_ks_cap, ks_va, req_va, path_s, 8u, 130ull, &rep_va);
    if (rep < 0 || ((rep >> 16) & 0xffffu) != 0 || !rep_va) {
        if (rep_va) (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
        return 13;
    }
    uint16_t dlen = u_g16((const u8 *)(uintptr_t)(rep_va + 72), 0);
    int data_ok = (dlen == 20u) && u_memeq((const u8 *)(uintptr_t)(rep_va + 76), data_s, 20);
    (void)sys2(SYS_MEM_UNMAP, rep_va, 1);
    if (!data_ok) return 14;

    /* 7. In V2.1 TPM mode, advance TPM_H_CTR_SVN ONLY AFTER filesystem provisioning succeeded! */
    if (tpm_mode) {
        int adv_rc = init_tpm_advance_svn(root_ks_cap, ks_va, aosu1_svn, tpm_svn_at_target, &fl);
        if (adv_rc != 0) return adv_rc;
        is_reboot = fs_had_boot_log;
    }

    if (multi_caller) {
        u64 tw = (u64)sys0(SYS_CLOCK_NS);
        while ((u64)sys0(SYS_CLOCK_NS) - tw < 50000000ull) (void)sys0(SYS_YIELD);
    }

    struct line ln = {.n = 0};
    l_str(&ln, "CAPSTONE_W1_OK");
    l_kv(&ln, "floor", fl);
    l_kv(&ln, "space3_objs", (i64)space3_objs);
    l_kv(&ln, "oid", (i64)created_oid);
    l_kv(&ln, "bytes", (i64)stat_sz);
    l_kv(&ln, "reboot", is_reboot);
    l_end(&ln);
    return 0;
}
